"""GitHub, read-only, through the signed-in `gh` command (no token is stored).

`sync()` asks GitHub once for: who you are, your contribution calendar, your
recent repositories ("worlds"), and open things that wait on you (review
requests, assigned issues, your open pull requests: they become quests).
A pull request of yours that got merged, or an issue that got closed, gives
XP once. The first sync only remembers what is already done: no XP for the past.
"""
import json
import os
import shutil
import subprocess
import time
import urllib.request
from pathlib import Path

QUERY = """
query {
  viewer { login name avatarUrl
    contributionsCollection { contributionCalendar { totalContributions
      weeks { contributionDays { date contributionCount } } } }
    repositories(first: 8, orderBy: {field: PUSHED_AT, direction: DESC}, ownerAffiliations: [OWNER]) {
      nodes { name nameWithOwner description stargazerCount pushedAt url isPrivate
              primaryLanguage { name color }
              issues(states: OPEN) { totalCount } pullRequests(states: OPEN) { totalCount } } } }
  review:   search(query: "is:open is:pr review-requested:@me archived:false", type: ISSUE, first: 15) { nodes { ...item } }
  assigned: search(query: "is:open assignee:@me archived:false", type: ISSUE, first: 15) { nodes { ...item } }
  mine:     search(query: "is:open is:pr author:@me archived:false", type: ISSUE, first: 15) { nodes { ...item } }
  merged:   search(query: "is:pr author:@me is:merged sort:updated-desc", type: ISSUE, first: 30) { nodes { ...item } }
  closed:   search(query: "is:issue is:closed involves:@me sort:updated-desc", type: ISSUE, first: 30) { nodes { ...item } }
}
fragment item on SearchResultItem {
  ... on PullRequest { id title url number updatedAt repository { nameWithOwner } }
  ... on Issue       { id title url number updatedAt repository { nameWithOwner } }
}
"""


def available():
    return shutil.which("gh") is not None


def gh_env():
    """gh keeps its sign-in under the config folder: find it even when XDG_CONFIG_HOME points elsewhere."""
    env = dict(os.environ)
    if "GH_CONFIG_DIR" not in env:
        here = Path(env.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "gh"
        if not here.exists() and (Path.home() / ".config/gh").exists():
            env["GH_CONFIG_DIR"] = str(Path.home() / ".config/gh")
    return env


def ask():
    out = subprocess.run(["gh", "api", "graphql", "-f", "query=" + QUERY],
                         capture_output=True, text=True, timeout=40, env=gh_env())
    if out.returncode != 0:
        raise RuntimeError(out.stderr.strip().splitlines()[-1] if out.stderr.strip() else "gh failed")
    return json.loads(out.stdout)["data"]


def streak(days):
    """Days in a row with at least one contribution, up to today (or yesterday)."""
    counts = [d["contributionCount"] for d in days]
    if counts and counts[-1] == 0:
        counts = counts[:-1]            # today is not over yet
    n = 0
    for c in reversed(counts):
        if c == 0:
            break
        n += 1
    return n


def sync(state_dir, award):
    """Fetch, write github.json, and award XP for newly merged PRs and closed issues."""
    state_dir = Path(state_dir)
    state_dir.mkdir(parents=True, exist_ok=True)
    path = state_dir / "github.json"
    try:
        old = json.loads(path.read_text())
    except (OSError, ValueError):
        old = {}
    data = ask()
    v = data["viewer"]
    days = [d for w in v["contributionsCollection"]["contributionCalendar"]["weeks"] for d in w["contributionDays"]]

    def items(key, kind):
        return [{"id": n["id"], "kind": kind, "title": n["title"], "url": n["url"], "number": n["number"],
                 "repo": n["repository"]["nameWithOwner"], "updated": n["updatedAt"]}
                for n in data[key]["nodes"] if n]

    # Quests: what waits on you. A PR both yours and assigned to you shows once.
    quests, seen_ids = [], set()
    for key, kind in (("review", "review"), ("assigned", "assigned"), ("mine", "pr")):
        for it in items(key, kind):
            if it["id"] not in seen_ids:
                seen_ids.add(it["id"])
                quests.append(it)

    finished = items("merged", "merged") + items("closed", "closed")
    known = set(old.get("finished", []))
    first = "finished" not in old
    if not first:
        for it in finished:
            if it["id"] not in known:
                if it["kind"] == "merged":
                    award("pr_merged", f"Merged: {it['title']} ({it['repo']} #{it['number']})")
                else:
                    award("issue_closed", f"Closed: {it['title']} ({it['repo']} #{it['number']})")
    known |= {it["id"] for it in finished}

    avatar = state_dir / "github-avatar.png"
    if v.get("avatarUrl") and (not avatar.exists() or time.time() - avatar.stat().st_mtime > 7 * 86400):
        try:
            req = urllib.request.Request(v["avatarUrl"] + "&s=128", headers={"User-Agent": "hotcoffee"})
            avatar.write_bytes(urllib.request.urlopen(req, timeout=20).read())
        except OSError:
            pass

    out = {
        "synced": time.time(), "error": "",
        "login": v["login"], "name": v.get("name") or v["login"],
        "avatar": str(avatar) if avatar.exists() else "",
        "contributions": v["contributionsCollection"]["contributionCalendar"]["totalContributions"],
        "streak": streak(days),
        "days": [{"date": d["date"], "n": d["contributionCount"]} for d in days[-84:]],   # 12 weeks
        "worlds": [{"name": r["name"], "full": r["nameWithOwner"], "description": r.get("description") or "",
                    "stars": r["stargazerCount"], "pushed": r["pushedAt"], "url": r["url"], "private": r["isPrivate"],
                    "language": (r.get("primaryLanguage") or {}).get("name", ""),
                    "color": (r.get("primaryLanguage") or {}).get("color") or "",
                    "issues": r["issues"]["totalCount"], "prs": r["pullRequests"]["totalCount"]}
                   for r in v["repositories"]["nodes"]],
        "quests": quests,
        "finished": sorted(known)[-500:],
    }
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(out, indent=1))
    tmp.replace(path)
    return out


def fail(state_dir, message):
    """Keep what we had, and say why it did not update."""
    path = Path(state_dir) / "github.json"
    try:
        old = json.loads(path.read_text())
    except (OSError, ValueError):
        old = {}
    old["error"] = message
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(old, indent=1))
