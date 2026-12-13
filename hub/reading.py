"""The reading corner: how far you are in each book, pages read each day
(for the daily reading goal in the Quest log), comics unpacked for the
built-in reader, and AO3 works saved as files to read offline.

Progress lives in reading.json in the state folder:
  {"books": {path: {"page", "pages", "furthest", "updated", "done"}},
   "days": {"YYYY-MM-DD": pages}, "goals": ["YYYY-MM-DD", ...]}
Only forward reading counts towards the day: going back and reading a page
again does not. PDFs read in Zathura count too (its own history is read).
"""
import hashlib
import html
import json
import re
import sqlite3
import subprocess
import time
import urllib.parse
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

IMAGES = (".jpg", ".jpeg", ".png", ".webp", ".gif", ".avif")
TEXT_PAGE = 1800            # letters on one "page" of a text (an AO3 work)


def day(now):
    return time.strftime("%Y-%m-%d", time.localtime(now))


# ---------- progress ----------

def load(state_dir):
    try:
        data = json.loads((Path(state_dir) / "reading.json").read_text())
    except (OSError, ValueError):
        data = {}
    data.setdefault("books", {})
    data.setdefault("days", {})
    data.setdefault("goals", [])
    return data


def save(state_dir, data):
    path = Path(state_dir) / "reading.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    data["days"] = dict(sorted(data["days"].items())[-120:])
    data["goals"] = data["goals"][-120:]
    path.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n")


def record(data, path, page, pages, goal, now=None):
    """You are on `page` of `pages` (1-based). Returns what this earned:
    {"goal": True} the first time today's goal is reached, {"done": True}
    when a book is finished for the first time."""
    now = now or time.time()
    book = data["books"].setdefault(str(path), {"page": 0, "pages": 0, "furthest": 0, "done": 0})
    page, pages = max(0, int(page)), max(0, int(pages))
    gained = max(0, page - book.get("furthest", 0)) if book.get("furthest") else 0
    book.update(page=page, pages=pages or book.get("pages", 0), updated=int(now),
                furthest=max(book.get("furthest", 0), page))
    today = day(now)
    data["days"][today] = data["days"].get(today, 0) + gained
    out = {}
    if goal and data["days"][today] >= goal and today not in data["goals"]:
        data["goals"].append(today)
        out["goal"] = True
    if book["pages"] and page >= book["pages"] and not book.get("done"):
        book["done"] = int(now)
        out["done"] = True
    return out


def today_pages(data, now=None):
    return data["days"].get(day(now or time.time()), 0)


def goal_streak(data, now=None):
    """Days in a row the goal was reached, up to today (or yesterday)."""
    have = set(data["goals"])
    t = now or time.time()
    if day(t) not in have:
        t -= 86400
    n = 0
    while day(t) in have:
        n += 1
        t -= 86400
    return n


# ---------- Zathura's history: PDFs read there count too ----------

def zathura_pages(db_path):
    """{file: page (1-based)} from Zathura's bookmarks.sqlite."""
    try:
        con = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        try:
            rows = con.execute("SELECT file, page FROM fileinfo").fetchall()
        finally:
            con.close()
    except sqlite3.Error:
        return {}
    return {f: int(p) + 1 for f, p in rows if f}


def pdf_pages(path):
    try:
        out = subprocess.run(["pdfinfo", str(path)], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.SubprocessError):
        return 0
    m = re.search(r"^Pages:\s+(\d+)", out, re.M)
    return int(m.group(1)) if m else 0


# ---------- comics ----------

def natural(name):
    return [int(t) if t.isdigit() else t.lower() for t in re.split(r"(\d+)", name)]


def comic_cache(cache_root, path):
    p = Path(path)
    st = p.stat()
    key = hashlib.sha1(f"{p.resolve()}:{st.st_size}:{int(st.st_mtime)}".encode()).hexdigest()[:16]
    return Path(cache_root) / key


def comic_pages(path, cache_root):
    """The pages of a comic (cbz, cbr, cb7, or a folder of pictures), unpacked once."""
    p = Path(path)
    if p.is_dir():
        return [str(f) for f in sorted(p.iterdir(), key=lambda f: natural(f.name)) if f.suffix.lower() in IMAGES]
    folder = comic_cache(cache_root, p)
    done = folder / ".done"
    if not done.exists():
        folder.mkdir(parents=True, exist_ok=True)
        if zipfile.is_zipfile(p):
            with zipfile.ZipFile(p) as z:
                names = sorted((n for n in z.namelist() if Path(n).suffix.lower() in IMAGES), key=natural)
                for i, name in enumerate(names):
                    target = folder / f"{i:05d}_{Path(name).name}"
                    target.write_bytes(z.read(name))
        else:   # rar, 7z: libarchive's bsdtar reads them
            subprocess.run(["bsdtar", "-xf", str(p), "-C", str(folder)], capture_output=True, timeout=120)
        done.touch()
    found = [f for f in folder.rglob("*") if f.suffix.lower() in IMAGES]
    return [str(f) for f in sorted(found, key=lambda f: natural(str(f.relative_to(folder))))]


# ---------- AO3 ----------

AGENT = "Mozilla/5.0 (X11; Linux x86_64) HotCoffee-reader"


def ao3_work(url):
    """The work number in an AO3 link (works/123 or works/123/chapters/456)."""
    m = re.search(r"archiveofourown\.org/(?:collections/[^/]+/)?works/(\d+)", url or "")
    return m.group(1) if m else (url.strip() if (url or "").strip().isdigit() else None)


def fetch(url, timeout=60):
    """A page from AO3 (which can be slow). Some networks, Turkish ones among
    them, cut TLS connections by the site's name; HTTP/3 runs over QUIC, which
    they let through, so that is tried next, the way a browser does it."""
    req = urllib.request.Request(url, headers={"User-Agent": AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.read()
    except urllib.error.HTTPError:
        raise
    except OSError as first:
        got = fetch_http3(url, timeout)
        if got is None:
            raise first
        code, data = got
        if code >= 400:
            raise urllib.error.HTTPError(url, code, "over HTTP/3", None, None)
        return data


def curl_has_http3():
    try:
        out = subprocess.run(["curl", "--version"], capture_output=True, text=True, timeout=5).stdout
    except (OSError, subprocess.SubprocessError):
        return False
    return "HTTP3" in out


def fetch_http3(url, timeout=60):
    """(status, body) over HTTP/3 with curl, or None when that does not work either."""
    if not curl_has_http3():
        return None
    try:
        done = subprocess.run(["curl", "--http3-only", "-sSL", "--max-time", str(timeout), "-A", AGENT,
                               "-w", "\n%{http_code}", url], capture_output=True, timeout=timeout + 5)
    except (OSError, subprocess.SubprocessError):
        return None
    body, _, code = done.stdout.rpartition(b"\n")
    if done.returncode != 0 or not code.strip().isdigit() or int(code) == 0:
        return None
    return int(code), body


def ao3_download_link(page_html):
    m = re.search(r'href="(/downloads/\d+/[^"]+?\.html[^"]*)"', page_html)
    return html.unescape(m.group(1)) if m else None


def ao3_title(page_html):
    m = re.search(r'<h2 class="title heading">\s*(.*?)\s*</h2>', page_html, re.S)
    return re.sub(r"<[^>]+>", "", html.unescape(m.group(1))).strip() if m else ""


def safe_name(title):
    name = re.sub(r"[^\w\s.-]", "", title, flags=re.U).strip()
    return re.sub(r"\s+", " ", name)[:80] or "work"


def ao3_save(url, folder):
    """Save an AO3 work as one HTML file in `folder`; returns its path."""
    work = ao3_work(url)
    if not work:
        raise ValueError("That is not an AO3 work link.")
    page = fetch(f"https://archiveofourown.org/works/{work}?view_adult=true").decode("utf-8", "replace")
    link = ao3_download_link(page)
    if not link:
        raise ValueError("AO3 did not offer a download for that work (it may need you to log in).")
    data = fetch("https://archiveofourown.org" + urllib.parse.quote(link, safe="/?=&%"))
    title = ao3_title(page) or f"AO3 {work}"
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{safe_name(title)} (AO3 {work}).html"
    path.write_bytes(data)
    return path


# ---------- text works (AO3's HTML download) for the built-in reader ----------

KEEP = {"p", "br", "em", "i", "strong", "b", "u", "s", "h1", "h2", "h3", "h4", "hr", "blockquote", "ul", "ol", "li", "center"}


def simplify(fragment):
    """Only the tags Qt's rich text draws well, without attributes."""
    def tag(m):
        slash, name = m.group(1), m.group(2).lower()
        return f"<{slash}{name}>" if name in KEEP else ""
    out = re.sub(r"<(script|style)[^>]*>.*?</\1>", "", fragment, flags=re.S | re.I)
    out = re.sub(r"<(/?)([a-zA-Z0-9]+)[^>]*?/?>", tag, out)
    return re.sub(r"\n\s*\n+", "\n", out).strip()


def plain_length(fragment):
    return len(html.unescape(re.sub(r"<[^>]+>", "", fragment)))


def chapters(text):
    """AO3's HTML download as [{"title", "html", "start", "length"}]. Its chapters sit in
    <div id="chapters">, each after an <h2 class="heading">; any other HTML is one chapter."""
    region = re.search(r'<div id="chapters"[^>]*>(.*?)(?:<div id="afterword"|</body>|$)', text, re.S)
    if not region:
        region = re.search(r"<body[^>]*>(.*?)(?:</body>|$)", text, re.S | re.I)
    region = region.group(1) if region else text
    parts = re.split(r'<h2 class="heading">', region)
    out = []
    if len(parts) > 1:
        for part in parts[1:]:
            title, _, body = part.partition("</h2>")
            out.append({"title": html.unescape(re.sub(r"<[^>]+>", "", title)).strip(), "html": simplify(body)})
    else:
        out.append({"title": "", "html": simplify(region)})
    start = 0
    for c in out:
        c["start"], c["length"] = start, plain_length(c["html"])
        start += c["length"]
    return out


def text_pages(chs):
    total = sum(c["length"] for c in chs)
    return max(1, -(-total // TEXT_PAGE))


def info(path):
    """Metadata the shelf shows for an AO3 file: the title and author from its header."""
    try:
        head = Path(path).read_text(errors="replace")[:60000]   # long tag lists push the title down
    except OSError:
        return {}
    title = re.search(r"<h1>(.*?)</h1>", head, re.S)
    author = re.search(r'<div class="byline">by (.*?)</div>', head, re.S)
    clean = lambda s: re.sub(r"<[^>]+>", "", html.unescape(s)).strip()
    return {"title": clean(title.group(1)) if title else "", "author": clean(author.group(1)) if author else ""}
