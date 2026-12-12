"""Toolkit: the extensions of coding agents (Claude Code and Codex), per project.

It reads where each agent keeps its MCP servers, skills, plugins, hooks,
subagents and instruction files, and switches them on or off with the agent's
own mechanism. Nothing is ever deleted. Every change is first a Plan (the new
text of each file it touches, shown as a diff), a copy of every touched file is
kept before writing, and `undo` puts the last change back.

The home folder comes from HOTCOFFEE_HOME (default: the real one). When that
variable is set, writing anywhere outside it is refused: that is how the tests
and previews stay away from the real ~/.claude and ~/.codex.

Only the Python standard library is used.
"""
import copy
import difflib
import json
import os
import re
import shutil
import time
import tomllib
from pathlib import Path

RICE_ID = "hotcoffee"
REPO = Path(__file__).resolve().parent.parent
KINDS = ["mcp", "skill", "plugin", "hook", "agent", "doc"]
SCOPE_WORDS = {"user": "everywhere", "project": "this project", "local": "only this machine"}
SECRET_NAME = re.compile(r"key|token|secret|passw|auth|credential", re.I)
SECRET_VALUE = re.compile(r"^(sk-|ghp_|gho_|github_pat_|xox[abp]-|AKIA|eyJ)|^[A-Za-z0-9+/_=-]{32,}$")


class ToolkitError(Exception):
    """Something the user should read, in plain words."""


# ---------- where things are ----------

def home():
    return Path(os.environ.get("HOTCOFFEE_HOME") or Path.home())


def state_dir():
    base = os.environ.get("XDG_STATE_HOME")
    return (Path(base) if base else home() / ".local/state") / RICE_ID


def config_dir():
    base = os.environ.get("XDG_CONFIG_HOME")
    return (Path(base) if base else home() / ".config") / RICE_ID


def backup_dir():
    return state_dir() / "toolkit-backups"


def preset_dirs():
    return [("yours", config_dir() / "presets"), ("built in", REPO / "presets" / "toolkit")]


def guard(path):
    """With HOTCOFFEE_HOME set (tests, previews) nothing outside it may be written."""
    if not os.environ.get("HOTCOFFEE_HOME"):
        return
    path = Path(os.path.abspath(path))
    for root in (home(), state_dir(), config_dir()):
        if path.is_relative_to(Path(os.path.abspath(root))):
            return
    raise ToolkitError(f"refusing to write outside HOTCOFFEE_HOME: {path}")


def project_path(project):
    if not project:
        return None
    return Path(os.path.abspath(os.path.expanduser(str(project))))


def display(path, project=None):
    path = str(path)
    if project and path.startswith(str(project) + "/"):
        return path[len(str(project)) + 1:]
    if path.startswith(str(home()) + "/"):
        return "~" + path[len(str(home())):]
    return path


class Paths:
    """Every file the two agents read, for one home and one (optional) project."""

    def __init__(self, project=None):
        h, p = home(), project_path(project)
        self.home, self.project = h, p
        self.claude_json = h / ".claude.json"
        self.claude_user = h / ".claude/settings.json"
        self.claude_project = p / ".claude/settings.json" if p else None
        self.claude_local = p / ".claude/settings.local.json" if p else None
        self.mcp_json = p / ".mcp.json" if p else None
        self.codex_user = h / ".codex/config.toml"
        self.codex_project = p / ".codex/config.toml" if p else None

    def claude_layers(self):
        """Settings files, weakest first: (scope, path)."""
        layers = [("user", self.claude_user)]
        if self.project:
            layers += [("project", self.claude_project), ("local", self.claude_local)]
        return layers

    def claude_target(self):
        """Where a personal on/off for this view is written."""
        return self.claude_local if self.project else self.claude_user


# ---------- reading ----------

def read_text(path):
    try:
        return Path(path).read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return None


def parse_json(text, path=""):
    if text is None or not text.strip():
        return {}
    try:
        data = json.loads(text)
    except ValueError as error:
        raise ToolkitError(f"{path} is not valid JSON ({error}); fix it by hand first") from None
    if not isinstance(data, dict):
        raise ToolkitError(f"{path} does not hold a JSON object")
    return data


def load_json(path):
    """For looking only: a broken or missing file reads as empty."""
    try:
        return parse_json(read_text(path), path)
    except ToolkitError:
        return {}


def load_toml(path):
    text = read_text(path)
    if not text:
        return {}
    try:
        return tomllib.loads(text)
    except tomllib.TOMLDecodeError:
        return {}


def dump_json(data, like=None):
    """JSON in the shape the file already has (indent, final newline)."""
    indent = 2
    if like:
        found = re.search(r"\n([ \t]+)\S", like)
        if found:
            indent = "\t" if found.group(1).startswith("\t") else len(found.group(1))
    text = json.dumps(data, indent=indent, ensure_ascii=False)
    return text + ("\n" if like is None or like.endswith("\n") else "")


def frontmatter(text):
    """The `key: value` lines between the leading --- marks, and the rest."""
    meta = {}
    if not text or not text.startswith("---"):
        return meta, text or ""
    lines = text.split("\n")
    end = next((i for i in range(1, len(lines)) if lines[i].strip() == "---"), None)
    if end is None:
        return meta, text
    key = None
    for line in lines[1:end]:
        found = re.match(r"^([A-Za-z_][\w-]*):\s*(.*)$", line)
        if found:
            key, value = found.group(1), found.group(2).strip()
            meta[key] = "" if value in (">", "|", ">-", "|-") else value.strip("\"'")
        elif key and line.startswith((" ", "\t")) and line.strip():
            meta[key] = (meta[key] + " " + line.strip()).strip()   # a folded value
    return meta, "\n".join(lines[end + 1:])


def one_line(text, limit=140):
    text = " ".join((text or "").split())
    return text if len(text) <= limit else text[:limit - 1].rstrip() + "…"


def first_lines(body, count=10):
    lines = [line.rstrip() for line in (body or "").strip().split("\n")]
    return "\n".join(lines[:count])


def tokens(text):
    return len(text or "") // 4   # a rough rule of thumb, not a tokenizer


# ---------- masking: names are shown, values never ----------

def mask_arg(arg):
    arg = str(arg)
    name, eq, value = arg.partition("=")
    if eq and SECRET_NAME.search(name):
        return name + "=••••"
    if SECRET_VALUE.search(arg):
        return "••••"
    if re.match(r"^[a-z][a-z0-9+.-]*://", arg):
        return mask_url(arg)
    return arg


def mask_url(url):
    url = re.sub(r"//[^/@\s]+@", "//••••@", str(url))        # user:password@
    return re.sub(r"([?&][^=&#\s]+)=[^&#\s]*", r"\1=••••", url)  # ?key=value


def mcp_detail(spec):
    """What a server runs or connects to. Values of env and headers stay out."""
    spec = spec if isinstance(spec, dict) else {}
    detail = {"transport": spec.get("type") or ("http" if spec.get("url") else "stdio")}
    if spec.get("command"):
        detail["command"] = str(spec["command"])
        detail["args"] = [mask_arg(a) for a in spec.get("args") or []]
    if spec.get("url"):
        detail["url"] = mask_url(spec["url"])
    names = list((spec.get("env") or {}).keys()) + list(spec.get("env_vars") or [])
    if spec.get("bearer_token_env_var"):
        names.append(spec["bearer_token_env_var"])
    names += list((spec.get("env_http_headers") or {}).values())
    # ${NAME} references anywhere in the entry are variables it needs too
    names += re.findall(r"\$\{([A-Za-z_][A-Za-z0-9_]*)", json.dumps(spec))
    detail["env"] = sorted(set(str(n) for n in names))
    detail["headers"] = sorted((spec.get("headers") or spec.get("http_headers") or {}).keys())
    return detail


PROGRAMS = {"npx": "Node.js", "node": "Node.js", "npm": "Node.js", "uvx": "uv", "uv": "uv",
            "docker": "Docker", "bunx": "Bun", "bun": "Bun", "deno": "Deno"}


def needs_of(command):
    """Programs a command needs that are not installed here, by their everyday name."""
    if not command or "/" in str(command) or shutil.which(str(command)):
        return []
    return [PROGRAMS.get(str(command), str(command))]


# ---------- small TOML edits (no TOML writer in the standard library) ----------
# Lines are changed in place and the result is parsed again: if it does not say
# exactly what was meant, the edit is refused.

HEADER = re.compile(r"^\s*(\[\[?)\s*(.+?)\s*\]\]?\s*(#.*)?$")


def toml_key(part):
    return part if re.fullmatch(r"[A-Za-z0-9_-]+", part) else json.dumps(part)


def header_path(inner):
    """`a."b.c".d` -> ["a", "b.c", "d"], using the real parser for the quoting."""
    try:
        node = tomllib.loads(f"[{inner}]\n")
    except tomllib.TOMLDecodeError:
        return None
    path = []
    while isinstance(node, dict) and len(node) == 1:
        key = next(iter(node))
        path.append(key)
        node = node[key]
    return path


def toml_tables(lines):
    """[(first line, one past last line, path, is_array)] for every header."""
    found = []
    for index, line in enumerate(lines):
        match = HEADER.match(line)
        if match:
            path = header_path(match.group(2))
            if path:
                found.append([index, len(lines), path, match.group(1) == "[["])
    for a, b in zip(found, found[1:]):
        a[1] = b[0]
    return found


def toml_checked(old_text, new_text, change, path):
    """Parse both and make sure the only difference is `change(old)`."""
    try:
        before = tomllib.loads(old_text) if old_text.strip() else {}
        after = tomllib.loads(new_text)
    except tomllib.TOMLDecodeError as error:
        raise ToolkitError(f"{path}: cannot edit this file safely ({error})") from None
    expected = copy.deepcopy(before)
    change(expected)
    if after != expected:
        raise ToolkitError(f"{path}: this file is written in a way HotCoffee cannot edit safely; change it by hand")
    return new_text


def toml_set(text, table, key, value, path="config.toml", create=False):
    """Set `key = true/false` inside [table], or take the line out (value None)."""
    text = text or ""
    lines = text.split("\n")
    span = next((t for t in toml_tables(lines) if t[2] == table and not t[3]), None)
    rendered = None if value is None else f"{key} = {'true' if value else 'false'}"
    if span is None:
        if value is None:
            return text
        if not create:
            raise ToolkitError(f"{path}: [{'.'.join(table)}] is not written as its own table; change it by hand")
        head = text if text.endswith("\n") or not text else text + "\n"
        new = head + ("\n" if head.strip() else "") + f"[{'.'.join(toml_key(p) for p in table)}]\n{rendered}\n"
    else:
        start, end = span[0], span[1]
        at = next((i for i in range(start + 1, end) if re.match(rf"^\s*{re.escape(key)}\s*=", lines[i])), None)
        if at is not None and value is None:
            del lines[at]
            end -= 1
            if create and not any(l.strip() for l in lines[start + 1:end]):   # a table we made is empty again: take it out
                del lines[start:end]
                if start > 0 and not lines[start - 1].strip() and (start == len(lines) or not lines[start].strip()):
                    del lines[start - 1]
        elif at is not None:
            lines[at] = rendered
        elif value is not None:
            lines.insert(start + 1, rendered)
        new = "\n".join(lines)

    def change(data):
        node = data
        for part in table:
            node = node.setdefault(part, {})
        if value is None:
            node.pop(key, None)
            walk = [data]
            for part in table:
                walk.append(walk[-1][part])
            for index in range(len(table) if create else 0, 0, -1):      # and the table this left empty
                if walk[index]:
                    break
                del walk[index - 1][table[index - 1]]
        else:
            node[key] = value
    return toml_checked(text, new, change, path)


def toml_skill_off(text, skill_md, path="config.toml"):
    """Codex switches a skill off with a [[skills.config]] entry: add one."""
    text = text or ""
    head = text if text.endswith("\n") or not text else text + "\n"
    new = head + ("\n" if head.strip() else "") + f"[[skills.config]]\npath = {json.dumps(str(skill_md))}\nenabled = false\n"

    def change(data):
        data.setdefault("skills", {}).setdefault("config", []).append({"path": str(skill_md), "enabled": False})
    return toml_checked(text, new, change, path)


def skill_rule_hits(entry, skill_md, name):
    if "path" in entry:
        return str(entry["path"]) in (str(skill_md), os.path.realpath(skill_md))
    return "name" in entry and entry["name"] == name


def toml_skill_on(text, skill_md, name, path="config.toml"):
    """Take out the [[skills.config]] entries that switch this skill off."""
    text = text or ""
    lines = text.split("\n")
    drop = []
    for start, end, table, is_array in toml_tables(lines):
        if not is_array or table != ["skills", "config"]:
            continue
        try:
            entry = tomllib.loads("\n".join(lines[start + 1:end]))
        except tomllib.TOMLDecodeError:
            continue
        if entry.get("enabled") is False and skill_rule_hits(entry, skill_md, name):
            while end > start + 1 and not lines[end - 1].strip():
                end -= 1                       # keep the blank line that separates tables
            drop.append((start, end))
    for start, end in reversed(drop):
        del lines[start:end]
        if start > 0 and start < len(lines) and not lines[start - 1].strip() and not lines[start].strip():
            del lines[start]
    new = "\n".join(lines)

    def change(data):
        rules = data.get("skills", {}).get("config", [])
        kept = [r for r in rules if not (r.get("enabled") is False and skill_rule_hits(r, skill_md, name))]
        if "skills" in data and "config" in data["skills"]:
            if kept:
                data["skills"]["config"] = kept
            else:
                del data["skills"]["config"]
                if not data["skills"]:
                    del data["skills"]
    return toml_checked(text, new, change, path)


def toml_value(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, list):
        return "[" + ", ".join(toml_value(v) for v in value) + "]"
    return json.dumps(str(value), ensure_ascii=False)


def toml_add_mcp(text, name, spec, path="config.toml"):
    """Append a new [mcp_servers.<name>] table (only when there is none yet)."""
    text = text or ""
    entry = {}
    if spec.get("command"):
        entry["command"] = spec["command"]
        if spec.get("args"):
            entry["args"] = [str(a) for a in spec["args"]]
    elif spec.get("url"):
        entry["url"] = spec["url"]
    block = [f"[mcp_servers.{toml_key(name)}]"] + [f"{k} = {toml_value(v)}" for k, v in entry.items()]
    env = {k: str(v) for k, v in (spec.get("env") or {}).items()}
    if env:
        entry["env"] = env
        block += ["", f"[mcp_servers.{toml_key(name)}.env]"] + [f"{toml_key(k)} = {toml_value(v)}" for k, v in env.items()]
    head = text if text.endswith("\n") or not text else text + "\n"
    new = head + ("\n" if head.strip() else "") + "\n".join(block) + "\n"

    def change(data):
        data.setdefault("mcp_servers", {})[name] = entry
    return toml_checked(text, new, change, path)


# ---------- a change: planned, shown, applied, undone ----------

class Plan:
    """The new text of every file one change touches. Nothing is written until apply()."""

    def __init__(self, label, project=None, kind="change"):
        self.label, self.project, self.kind = label, project_path(project), kind
        self.files = {}      # path -> new text, or None to take the file away (undo only)
        self.links = {}      # path -> link target
        self.notes = []
        self.undoes = None

    def text(self, path):
        path = str(path)
        return self.files[path] if path in self.files else read_text(path)

    def write(self, path, text):
        self.files[str(path)] = text

    def remove(self, path):
        self.files[str(path)] = None

    def link(self, path, target):
        self.links[str(path)] = str(target)

    def edit_json(self, path, change):
        old = self.text(path)
        data = parse_json(old, display(path, self.project))
        change(data)
        self.write(path, dump_json(data, old))

    def changes(self):
        out = []
        for path, new in self.files.items():
            there = os.path.lexists(path)
            old = (read_text(path) if os.path.isfile(path) else "a link") if there else None
            if old == new or (not there and new is None):
                continue
            action = "create" if old is None else "remove" if new is None else "change"
            diff = list(difflib.unified_diff((old or "").splitlines(), (new or "").splitlines(), lineterm="", n=2))[2:]
            lines = [{"k": "@" if d.startswith("@@") else d[:1] if d[:1] in "+-" else " ",
                      "s": "" if d.startswith("@@") else d[1:]} for d in diff]
            out.append({"path": path, "display": display(path, self.project), "action": action, "lines": lines,
                        "added": sum(1 for l in lines if l["k"] == "+"), "removed": sum(1 for l in lines if l["k"] == "-")})
        for path, target in self.links.items():
            if os.path.lexists(path):
                continue
            out.append({"path": path, "display": display(path, self.project), "action": "link",
                        "lines": [{"k": "+", "s": f"a link to {target}"}], "added": 1, "removed": 0})
        return out

    def to_json(self):
        changes = self.changes()
        return {"label": self.label, "kind": self.kind, "changes": changes, "notes": self.notes, "empty": not changes}

    def render(self):
        """The plan as plain text, for the terminal."""
        changes = self.changes()
        if not changes:
            return f"{self.label}: nothing to change.\n" + "".join(f"note: {n}\n" for n in self.notes)
        out = [self.label]
        verbs = {"create": "will create", "change": "will change", "remove": "will remove", "link": "will add"}
        for change in changes:
            out.append(f"\nThis {verbs[change['action']]} {change['display']}:")
            out += ["  ..." if l["k"] == "@" else f"  {l['k']} {l['s']}" for l in change["lines"][1:]]
        out += [f"\nnote: {n}" for n in self.notes]
        return "\n".join(out) + "\n"

    def apply(self):
        """Keep a copy of every touched file, then write. Returns the backup's id."""
        changes = self.changes()
        if not changes:
            return None
        for change in changes:
            guard(change["path"])
        root = backup_dir()
        guard(root)
        root.mkdir(parents=True, exist_ok=True)
        stamp = time.strftime("%Y%m%d-%H%M%S")
        number = 0
        while (root / f"{stamp}-{number:02d}").exists():
            number += 1
        folder = root / f"{stamp}-{number:02d}"
        folder.mkdir()
        manifest = {"id": folder.name, "time": int(time.time()), "label": self.label, "kind": self.kind,
                    "project": str(self.project) if self.project else None, "undone": False, "files": []}
        for index, change in enumerate(changes):
            path = change["path"]
            existed = os.path.isfile(path)
            if existed:
                shutil.copy2(path, folder / str(index))   # follows a link: the content is what matters
            manifest["files"].append({"path": path, "existed": bool(existed), "copy": str(index) if existed else None,
                                      "link": change["action"] == "link"})
        (folder / "manifest.json").write_text(json.dumps(manifest, indent=1))
        for change in changes:
            path = Path(change["path"])
            if change["action"] == "link":
                path.parent.mkdir(parents=True, exist_ok=True)
                os.symlink(self.links[str(path)], path)
            elif change["action"] == "remove":
                path.unlink()
                tidy(path.parent, self.project)
            else:
                write_file(path, self.files[str(path)])
        if self.undoes:
            mark_undone(self.undoes)
        return folder.name


def tidy(folder, project):
    """After an undo took a file away, drop the folders left empty (never the project or home itself)."""
    for _ in range(3):
        if folder in (project, home()) or not folder.is_dir() or any(folder.iterdir()):
            return
        folder.rmdir()
        folder = folder.parent


def write_file(path, text):
    """Write through a temporary file so a crash never leaves half a config."""
    path = Path(os.path.realpath(path))   # a linked config stays a link
    guard(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + ".hotcoffee-tmp")
    temp.write_text(text, encoding="utf-8")
    if path.exists():
        shutil.copymode(path, temp)
    os.replace(temp, path)


def backups():
    """Past changes, newest first."""
    found = []
    try:
        folders = sorted(backup_dir().iterdir(), reverse=True)
    except OSError:
        return found
    for folder in folders:
        try:
            manifest = json.loads((folder / "manifest.json").read_text())
        except (OSError, ValueError):
            continue
        manifest["folder"] = str(folder)
        found.append(manifest)
    return found


def mark_undone(backup_id):
    path = backup_dir() / backup_id / "manifest.json"
    manifest = json.loads(path.read_text())
    manifest["undone"] = True
    path.write_text(json.dumps(manifest, indent=1))


def last_change():
    return next((b for b in backups() if b.get("kind") != "undo" and not b.get("undone")), None)


def plan_undo():
    """Put back what the last change replaced. (The undo keeps a backup too.)"""
    last = last_change()
    if not last:
        raise ToolkitError("Nothing to undo.")
    plan = Plan("Undo: " + last["label"], last.get("project"), kind="undo")
    plan.undoes = last["id"]
    for entry in last["files"]:
        if entry["existed"]:
            plan.write(entry["path"], read_text(Path(last["folder"]) / entry["copy"]))
        elif os.path.lexists(entry["path"]):
            plan.remove(entry["path"])     # a file or link the change itself made
    return plan


# ---------- the list ----------

def new_item(kind, scope, name, desc="", file=None, key=None):
    return {"id": f"{kind}:{scope}:{key or name}", "kind": kind, "name": name, "desc": one_line(desc),
            "scope": scope, "scope_label": SCOPE_WORDS[scope], "file": file,
            "claude": {"has": False, "on": False, "can": False, "why": ""},
            "codex": {"has": False, "on": False, "can": False, "why": ""},
            "detail": {}, "needs": [], "link": None, "_": {}}


class Collector:
    def __init__(self, paths):
        self.p = paths
        self.items = {}
        self.layers = [(scope, path, load_json(path)) for scope, path in paths.claude_layers()]
        self.claude_json = load_json(paths.claude_json)
        self.codex = load_toml(paths.codex_user)
        self.codex_local = load_toml(paths.codex_project) if paths.project else {}

    def show(self, path):
        return display(path, self.p.project)

    def item(self, kind, scope, name, desc="", file=None, key=None):
        ident = f"{kind}:{scope}:{key or name}"
        if ident not in self.items:
            self.items[ident] = new_item(kind, scope, name, desc, self.show(file) if file else None, key)
        item = self.items[ident]
        if desc and not item["desc"]:
            item["desc"] = one_line(desc)
        return item

    def setting(self, key, default=None):
        """A single-value setting: the strongest file that sets it wins."""
        value = default
        for _, _, data in self.layers:
            if key in data:
                value = data[key]
        return value

    def merged(self, *keys):
        """A list setting: the files add up."""
        out = []
        for _, _, data in self.layers:
            node = data
            for key in keys:
                node = node.get(key, {}) if isinstance(node, dict) else {}
            if isinstance(node, list):
                out += node
        return out

    def override(self, table, name, default=None):
        """One key of a map setting such as enabledPlugins: the strongest file that has it wins."""
        value = default
        for _, _, data in self.layers:
            node = data.get(table)
            if isinstance(node, dict) and name in node:
                value = node[name]
        return value

    # --- MCP servers ---
    def mcp(self):
        p = self.p
        project_entry = (self.claude_json.get("projects") or {}).get(str(p.project), {}) if p.project else {}
        off_here = project_entry.get("disabledMcpServers") or []
        sources = [("user", p.claude_json, self.claude_json.get("mcpServers") or {})]
        if p.project:
            sources.append(("local", p.claude_json, project_entry.get("mcpServers") or {}))
            sources.append(("project", p.mcp_json, load_json(p.mcp_json).get("mcpServers") or {}))
        for scope, path, servers in sources:
            for name, spec in servers.items():
                detail = mcp_detail(spec)
                item = self.item("mcp", scope, name, describe_mcp(detail), path)
                item["detail"] = detail
                item["needs"] = needs_of(detail.get("command"))
                side = item["claude"]
                side["has"] = True
                if scope == "project":
                    side["on"] = name not in self.merged("disabledMcpjsonServers")
                    side["can"] = True
                    approved = self.setting("enableAllProjectMcpServers") or name in self.merged("enabledMcpjsonServers")
                    if side["on"] and not approved:
                        side["note"] = "Claude asks once before it uses a project's server."
                elif p.project:
                    side["on"] = name not in off_here
                    side["can"] = True
                else:
                    side["on"] = True
                    side["why"] = "Claude Code switches its own servers off per project: pick a project."
        for scope, path, config in (("user", p.codex_user, self.codex), ("project", p.codex_project, self.codex_local)):
            servers = config.get("mcp_servers") or {}
            lines = (read_text(path) or "").split("\n") if servers else []
            tables = toml_tables(lines)
            for name, spec in servers.items():
                if not isinstance(spec, dict):
                    continue
                detail = mcp_detail(spec)
                item = self.item("mcp", scope, name, describe_mcp(detail), path)
                if not item["detail"]:
                    item["detail"] = detail
                    item["needs"] = needs_of(detail.get("command"))
                side = item["codex"]
                side.update(has=True, on=spec.get("enabled", True) is not False)
                side["can"] = any(t[2] == ["mcp_servers", name] and not t[3] for t in tables)
                if not side["can"]:
                    side["why"] = "Written in a compact form in config.toml; change it by hand."
                elif scope == "user" and p.project:
                    side["note"] = "For Codex this counts in every project."
                item["_"]["codex_file"] = str(path)
        for item in self.items.values():
            if item["kind"] != "mcp":
                continue
            if not item["claude"]["has"]:
                item["claude"]["why"] = "Not set up for Claude Code."
            if not item["codex"]["has"]:
                item["codex"]["why"] = "Not set up for Codex."

    # --- skills ---
    def skills(self):
        p = self.p
        places = [("user", "claude", p.home / ".claude/skills"), ("user", "codex", p.home / ".agents/skills")]
        if p.project:
            places += [("project", "claude", p.project / ".claude/skills"), ("project", "codex", p.project / ".agents/skills")]
        rules = (self.codex.get("skills") or {}).get("config") or []
        for scope, agent, folder in places:
            try:
                entries = sorted(e for e in folder.iterdir() if (e / "SKILL.md").is_file())
            except OSError:
                continue
            for entry in entries:
                skill_md = entry / "SKILL.md"
                text = read_text(skill_md) or ""
                meta, body = frontmatter(text)
                name = meta.get("name") or entry.name
                item = self.item("skill", scope, name, meta.get("description") or "", entry, key=entry.name)
                item["detail"].setdefault("first_lines", first_lines(body))
                item["detail"].setdefault("tokens", tokens(text))
                item["detail"].setdefault("files", {})[agent] = self.show(entry)
                item["_"][agent + "_dir"] = str(entry)
                side = item[agent]
                side.update(has=True, can=True)
                if agent == "claude":
                    side["on"] = self.override("skillOverrides", name, "on") != "off"
                else:
                    on = True
                    for rule in rules:
                        if isinstance(rule, dict) and skill_rule_hits(rule, skill_md, name):
                            on = rule.get("enabled", True) is not False
                    side["on"] = on
                    if p.project:
                        side["note"] = "Codex keeps this switch in ~/.codex/config.toml."
        for item in self.items.values():
            if item["kind"] != "skill":
                continue
            dirs = item["_"]
            both = "claude_dir" in dirs and "codex_dir" in dirs
            if both and os.path.realpath(dirs["claude_dir"]) == os.path.realpath(dirs["codex_dir"]):
                item["detail"]["shared"] = True     # one copy, used by both
            for agent, other, label in (("claude", "codex", "Claude Code"), ("codex", "claude", "Codex")):
                if not item[agent]["has"]:
                    item[agent]["why"] = f"Not in {label}'s skills folder yet. Link it to use it in both."
                    item["link"] = {"to": agent, "label": f"Use in {label} too"}

    # --- plugins ---
    def plugins(self):
        p = self.p
        installed = load_json(p.home / ".claude/plugins/installed_plugins.json").get("plugins") or {}
        names = set(installed) if isinstance(installed, dict) else set()
        for _, _, data in self.layers:
            if isinstance(data.get("enabledPlugins"), dict):
                names |= set(data["enabledPlugins"])
        for name in sorted(names):
            desc = ""
            records = installed.get(name) if isinstance(installed, dict) else None
            if isinstance(records, list) and records and isinstance(records[0], dict):
                manifest = load_json(Path(str(records[0].get("installPath", ""))) / ".claude-plugin/plugin.json")
                desc = manifest.get("description", "")
            plugin, _, market = name.partition("@")
            item = self.item("plugin", "user", plugin, desc or (f"From {market}" if market else ""), p.claude_user, key=name)
            item["detail"]["marketplace"] = market
            item["claude"].update(has=True, can=True, on=self.override("enabledPlugins", name, True) is not False)
        plugins = self.codex.get("plugins") or {}
        lines = (read_text(p.codex_user) or "").split("\n") if plugins else []
        tables = toml_tables(lines)
        for name, spec in plugins.items():
            if name == "_default" or not isinstance(spec, dict):
                continue
            plugin, _, market = name.partition("@")
            item = self.item("plugin", "user", plugin, f"From {market}" if market else "", p.codex_user, key=name)
            item["detail"]["marketplace"] = market
            side = item["codex"]
            side.update(has=True, on=spec.get("enabled", True) is not False)
            side["can"] = any(t[2] == ["plugins", name] and not t[3] for t in tables)
            if not side["can"]:
                side["why"] = "Written in a compact form in config.toml; change it by hand."
            elif p.project:
                side["note"] = "For Codex this counts in every project."
        for item in self.items.values():
            if item["kind"] == "plugin":
                for agent, label in (("claude", "Claude Code"), ("codex", "Codex")):
                    if not item[agent]["has"]:
                        item[agent]["why"] = f"Not installed in {label}."

    # --- hooks ---
    def hooks(self):
        p = self.p
        claude_all = self.setting("disableAllHooks") is not True
        features = self.codex.get("features") or {}
        codex_all = features.get("hooks", features.get("codex_hooks", True)) is not False
        sources = [("claude", scope, path, data.get("hooks")) for scope, path, data in self.layers]
        sources.append(("codex", "user", p.home / ".codex/hooks.json", load_json(p.home / ".codex/hooks.json").get("hooks")))
        if p.project:
            path = p.project / ".codex/hooks.json"
            sources.append(("codex", "project", path, load_json(path).get("hooks")))
        seen = {"claude": 0, "codex": 0}
        for agent, scope, path, events in sources:
            if not isinstance(events, dict):
                continue
            for event, groups in events.items():
                for gi, group in enumerate(groups if isinstance(groups, list) else []):
                    handlers = group.get("hooks") if isinstance(group, dict) else None
                    for hi, handler in enumerate(handlers if isinstance(handlers, list) else []):
                        if not isinstance(handler, dict):
                            continue
                        matcher = group.get("matcher") or ""
                        command = handler.get("command") or handler.get("url") or handler.get("prompt") or ""
                        name = event + (f" · {matcher}" if matcher and matcher != "*" else "")
                        item = self.item("hook", scope, name, describe_hook(command), path, key=f"{agent}:{event}:{gi}:{hi}")
                        item["detail"] = {"event": event, "matcher": matcher, "type": handler.get("type", "command"),
                                          "command": command, "agent": agent}
                        seen[agent] += 1
                        other = "codex" if agent == "claude" else "claude"
                        item[agent].update(has=True, on=claude_all if agent == "claude" else codex_all)
                        item[agent]["why"] = ("Claude Code has no switch for one hook. Use “All hooks”, or take the hook out by hand."
                                              if agent == "claude" else
                                              "One hook is switched in Codex itself with /hooks. “All hooks” works from here.")
                        item[other]["why"] = "This hook belongs to " + ("Claude Code." if agent == "claude" else "Codex.")
        if seen["claude"] or seen["codex"]:
            item = self.item("hook", "project" if p.project else "user", "All hooks",
                             "The master switch: every hook of an agent, on or off at once.", key="all")
            item["id"] = "hook:all"
            self.items["hook:all"] = self.items.pop(f"hook:{item['scope']}:all")
            item["detail"] = {"master": True, "counts": seen}
            item["claude"].update(has=True, can=True, on=claude_all)
            item["codex"].update(has=True, can=True, on=codex_all)
            item["codex"]["note"] = "For Codex this counts in every project."

    # --- subagents ---
    def agents(self):
        p = self.p
        denied = self.merged("permissions", "deny")
        places = [("user", p.home / ".claude/agents")] + ([("project", p.project / ".claude/agents")] if p.project else [])
        for scope, folder in places:
            for path in sorted(folder.rglob("*.md")) if folder.is_dir() else []:
                text = read_text(path) or ""
                meta, body = frontmatter(text)
                if not meta.get("name"):
                    continue
                item = self.item("agent", scope, meta["name"], meta.get("description") or "", path)
                item["detail"] = {"first_lines": first_lines(body), "tokens": tokens(text),
                                  "tools": meta.get("tools", ""), "model": meta.get("model", "")}
                item["claude"].update(has=True, can=True, on=f"Agent({meta['name']})" not in denied)
                item["codex"]["why"] = "Codex has no subagent files like these."

    # --- instruction files ---
    def docs(self):
        p = self.p
        excluded = self.merged("claudeMdExcludes")
        files = [("claude", "user", p.home / ".claude/CLAUDE.md"), ("codex", "user", p.home / ".codex/AGENTS.md")]
        if p.project:
            files += [("claude", "project", p.project / "CLAUDE.md"), ("claude", "project", p.project / ".claude/CLAUDE.md"),
                      ("claude", "local", p.project / "CLAUDE.local.md"), ("codex", "project", p.project / "AGENTS.md")]
        has_claude_md = bool(p.project) and any((p.project / n).is_file() for n in ("CLAUDE.md", ".claude/CLAUDE.md", "CLAUDE.local.md"))
        for agent, scope, path in files:
            text = read_text(path)
            if text is None:
                continue
            shown = self.show(path)
            heading = next((l.lstrip("# ").strip() for l in text.split("\n") if l.strip() and not l.startswith("<!--")), "")
            size = tokens(text)
            item = self.item("doc", scope, path.name, f"about {size:,} tokens · {heading}" if heading else f"about {size:,} tokens",
                             path, key=shown)
            item["detail"] = {"tokens": size, "chars": len(text), "first_lines": first_lines(text, 12)}
            item["_"]["path"] = str(path)
            if agent == "claude":
                item["claude"].update(has=True, can=True, on=str(path) not in excluded)
                item["codex"]["why"] = "Codex reads AGENTS.md, not CLAUDE.md."
            else:
                item["codex"].update(has=True, on=True)
                item["codex"]["why"] = "Codex always reads AGENTS.md: it has no switch for it."
                if scope == "project" and not has_claude_md:
                    item["claude"].update(has=True, on=True)
                    item["claude"]["why"] = "Claude Code reads AGENTS.md when there is no CLAUDE.md: it has no switch for it."
                else:
                    item["claude"]["why"] = ("Claude Code reads CLAUDE.md here, so it skips AGENTS.md." if scope == "project"
                                             else "Claude Code reads its own ~/.claude/CLAUDE.md.")


def describe_mcp(detail):
    if detail.get("url"):
        return "Connects to " + re.sub(r"^[a-z]+://", "", detail["url"]).split("/")[0]
    if detail.get("command"):
        return "Runs " + " ".join([detail["command"]] + detail.get("args", []))
    return ""


def describe_hook(command):
    if f"{RICE_ID} agent" in command:
        return "HotCoffee: tells the desktop what this agent is doing"
    return "Runs " + command if command else ""


def collect(project=None):
    paths = Paths(project)
    collector = Collector(paths)
    for step in (collector.mcp, collector.skills, collector.plugins, collector.hooks, collector.agents, collector.docs):
        step()
    order = {kind: index for index, kind in enumerate(KINDS)}
    scopes = {"project": 0, "local": 1, "user": 2}
    items = sorted(collector.items.values(),
                   key=lambda i: (order[i["kind"]], i["id"] != "hook:all", scopes[i["scope"]], i["name"].lower()))
    return paths, items


def listing(project=None):
    """Everything the panel shows for one project (or for everywhere)."""
    paths, items = collect(project)
    public = [{k: v for k, v in item.items() if k != "_"} for item in items]
    return {
        "project": {"path": str(paths.project), "name": paths.project.name, "short": display(paths.project)} if paths.project else None,
        "items": public,
        "counts": {kind: sum(1 for i in public if i["kind"] == kind) for kind in KINDS},
        "agents": {"claude": {"found": (paths.home / ".claude").is_dir() or paths.claude_json.is_file()},
                   "codex": {"found": (paths.home / ".codex").is_dir()}},
        "undo": (last_change() or {}).get("label"),
    }


def find_item(project, item_id):
    paths, items = collect(project)
    item = next((i for i in items if i["id"] == item_id), None)
    if not item:
        near = [i["id"] for i in items if item_id.lower() in i["id"].lower()]
        raise ToolkitError(f"No item “{item_id}” here." + (f" Did you mean: {', '.join(near[:5])}?" if near else ""))
    return paths, item


# ---------- switching ----------

def drop(data, key, value):
    """Take `value` out of the list at data[key]; forget the key when it empties."""
    if isinstance(data.get(key), list) and value in data[key]:
        data[key] = [v for v in data[key] if v != value]
        if not data[key]:
            del data[key]


def add(data, key, value):
    if value not in data.setdefault(key, []):
        data[key].append(value)


def has_value(path, value, *keys):
    node = load_json(path)
    for key in keys:
        node = node.get(key, {}) if isinstance(node, dict) else {}
    return isinstance(node, list) and value in node


def plan_set(item_id, agent, on, project=None):
    """Switch one item on or off for claude, codex or both."""
    paths, item = find_item(project, item_id)
    agents = ["claude", "codex"] if agent == "both" else [agent]
    word = "on" if on else "off"
    who = {"claude": "Claude Code", "codex": "Codex", "both": "Claude Code and Codex"}[agent]
    plan = Plan(f"Switch {item['name']} {word} for {who}", project)
    for name in agents:
        side = item[name]
        if not side["has"] or not side["can"]:
            reason = side["why"] or "nothing to switch"
            if agent != "both":
                raise ToolkitError(f"{item['name']}: {reason}")
            plan.notes.append(f"{'Claude Code' if name == 'claude' else 'Codex'}: {reason}")
            continue
        (set_claude if name == "claude" else set_codex)(plan, paths, item, on)
        if side.get("note"):
            plan.notes.append(side["note"])
    return plan


def set_claude(plan, paths, item, on):
    kind, name, target = item["kind"], item["name"], paths.claude_target()
    files = [path for _, path in paths.claude_layers()]
    visible = files if not paths.project else files[1:]    # a project view leaves the user file alone where it can

    if kind == "mcp" and item["scope"] == "project":
        if on:
            for path in files:
                if has_value(path, name, "disabledMcpjsonServers"):
                    plan.edit_json(path, lambda d: drop(d, "disabledMcpjsonServers", name))
            approved = any(load_json(p).get("enableAllProjectMcpServers") or has_value(p, name, "enabledMcpjsonServers") for p in files)
            if not approved:
                plan.edit_json(target, lambda d: add(d, "enabledMcpjsonServers", name))
        else:
            def off(data):
                drop(data, "enabledMcpjsonServers", name)
                add(data, "disabledMcpjsonServers", name)
            plan.edit_json(target, off)
    elif kind == "mcp":
        key = str(paths.project)

        def change(data):
            entry = data.setdefault("projects", {}).setdefault(key, {})
            (drop if on else add)(entry, "disabledMcpServers", name)
        plan.edit_json(paths.claude_json, change)
    elif kind == "skill":
        if on:
            for path in visible:
                if (load_json(path).get("skillOverrides") or {}).get(name) == "off":
                    plan.edit_json(path, lambda d: unset_in(d, "skillOverrides", name))
            if paths.project and (load_json(paths.claude_user).get("skillOverrides") or {}).get(name) == "off":
                plan.edit_json(target, lambda d: d.setdefault("skillOverrides", {}).__setitem__(name, "on"))
        else:
            plan.edit_json(target, lambda d: d.setdefault("skillOverrides", {}).__setitem__(name, "off"))
    elif kind == "plugin":
        key = item["id"].split(":", 2)[2]
        plan.edit_json(target, lambda d: d.setdefault("enabledPlugins", {}).__setitem__(key, bool(on)))
    elif kind == "agent":
        rule = f"Agent({name})"
        if on:
            for path in files:
                if has_value(path, rule, "permissions", "deny"):
                    plan.edit_json(path, lambda d: (drop(d.get("permissions", {}), "deny", rule), prune(d, "permissions")))
        else:
            plan.edit_json(target, lambda d: add(d.setdefault("permissions", {}), "deny", rule))
    elif kind == "doc":
        rule = item["_"]["path"]
        if on:
            for path in files:
                if has_value(path, rule, "claudeMdExcludes"):
                    plan.edit_json(path, lambda d: drop(d, "claudeMdExcludes", rule))
        else:
            plan.edit_json(target, lambda d: add(d, "claudeMdExcludes", rule))
    elif item["id"] == "hook:all":
        if on:
            for path in visible:
                if load_json(path).get("disableAllHooks") is True:
                    plan.edit_json(path, lambda d: d.pop("disableAllHooks", None))
            if paths.project and load_json(paths.claude_user).get("disableAllHooks") is True:
                plan.edit_json(target, lambda d: d.__setitem__("disableAllHooks", False))
        else:
            plan.edit_json(target, lambda d: d.__setitem__("disableAllHooks", True))


def unset_in(data, table, name):
    data.get(table, {}).pop(name, None)
    prune(data, table)


def prune(data, key):
    if key in data and not data[key]:
        del data[key]


def set_codex(plan, paths, item, on):
    kind = item["kind"]
    user = paths.codex_user
    shown = display(user, paths.project)
    if kind == "mcp":
        path = Path(item["_"]["codex_file"])
        plan.write(path, toml_set(plan.text(path), ["mcp_servers", item["name"]], "enabled", None if on else False,
                                  display(path, paths.project)))
    elif kind == "plugin":
        key = item["id"].split(":", 2)[2]
        plan.write(user, toml_set(plan.text(user), ["plugins", key], "enabled", bool(on), shown))
    elif kind == "skill":
        skill_md = Path(item["_"]["codex_dir"]) / "SKILL.md"
        text = plan.text(user)
        plan.write(user, toml_skill_on(text, skill_md, item["name"], shown) if on else toml_skill_off(text, skill_md, shown))
    elif item["id"] == "hook:all":
        text = plan.text(user) or ""
        if on and "codex_hooks" in (load_toml(user).get("features") or {}):
            text = toml_set(text, ["features"], "codex_hooks", None, shown)    # the old name of the same switch
        plan.write(user, toml_set(text, ["features"], "hooks", None if on else False, shown, create=True))


def plan_link(item_id, project=None):
    """Write once, use in both: link a skill into the other agent's skills folder."""
    paths, item = find_item(project, item_id)
    if item["kind"] != "skill" or not item["link"]:
        raise ToolkitError(f"{item['name']} is already in both agents' folders." if item["kind"] == "skill"
                           else "Only skills can be linked.")
    to = item["link"]["to"]
    source = Path(item["_"]["codex_dir" if to == "claude" else "claude_dir"])
    base = paths.project if item["scope"] == "project" else paths.home
    folder = base / (".claude/skills" if to == "claude" else ".agents/skills")
    target = folder / source.name
    label = "Claude Code" if to == "claude" else "Codex"
    plan = Plan(f"Use the skill {item['name']} in {label} too", project)
    plan.link(target, os.path.relpath(source, folder))
    plan.notes.append("One copy on disk: edit it once and both agents see the change.")
    return plan


# ---------- presets ----------

def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "preset"


def presets(project=None):
    found = {}
    for source, folder in reversed(preset_dirs()):      # the user's own win over built-in ones
        for path in sorted(folder.glob("*.json")) if folder.is_dir() else []:
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            if isinstance(data, dict):
                data.setdefault("id", path.stem)
                data["source"], data["file"] = source, str(path)
                found[data["id"]] = data
    project = project_path(project)
    return [preset_summary(p, project) for p in sorted(found.values(), key=lambda p: (p["source"] != "built in", p.get("order", 50), p["id"]))]


def preset_summary(preset, project=None):
    needs = []
    for name, spec in (preset.get("mcp") or {}).items():
        for program in needs_of(spec.get("command")):
            if program not in [n["label"] for n in needs]:
                needs.append({"label": program, "for": name})
    for extra in preset.get("requires") or []:
        if not shutil.which(extra.get("command", "")) and extra.get("label") not in [n["label"] for n in needs]:
            needs.append({"label": extra.get("label", extra.get("command")), "for": extra.get("for", "")})
    snippet = preset.get("instructions") or {}
    return {
        "id": preset["id"], "name": preset.get("name", preset["id"]), "description": preset.get("description", ""),
        "icon": preset.get("icon", "kit"), "source": preset.get("source", ""),
        "mcp": [{"name": n, **mcp_detail(s)} for n, s in (preset.get("mcp") or {}).items()],
        "skills": [{"name": s.get("name", ""), "description": s.get("description", "")} for s in preset.get("skills") or []],
        "instructions": {"title": snippet.get("title", ""), "files": snippet.get("files") or ["CLAUDE.md", "AGENTS.md"],
                         "text": snippet.get("text", ""), "tokens": tokens(snippet.get("text", ""))} if snippet.get("text") else None,
        "needs": needs,
        "fits": bool(project) and any((project / mark).exists() for mark in preset.get("detect") or []),
    }


def load_preset(preset_id):
    for _, folder in preset_dirs():
        path = folder / f"{preset_id}.json"
        if path.is_file():
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
            except ValueError as error:
                raise ToolkitError(f"{path} is not valid JSON ({error})") from None
            data.setdefault("id", preset_id)
            return data
    raise ToolkitError(f"No preset “{preset_id}”. Try: {', '.join(p['id'] for p in presets())}")


def snippet_block(preset_id, title, text):
    return f"<!-- {RICE_ID}:{preset_id} -->\n## {title}\n\n{text.strip()}\n<!-- /{RICE_ID}:{preset_id} -->\n"


def plan_preset(preset_id, project):
    """Everything a preset brings to a project, as one change."""
    project = project_path(project)
    if not project or not project.is_dir():
        raise ToolkitError("Pick a project first: a preset is applied to one project.")
    preset = load_preset(preset_id)
    plan = Plan(f"Apply the preset “{preset.get('name', preset_id)}” to {project.name}", project)
    paths = Paths(project)

    servers = preset.get("mcp") or {}
    if servers:
        present = load_json(paths.mcp_json).get("mcpServers") or {}
        fresh = {n: s for n, s in servers.items() if n not in present}
        if fresh:
            plan.edit_json(paths.mcp_json, lambda d: d.setdefault("mcpServers", {}).update(copy.deepcopy(fresh)))
        codex_has = load_toml(paths.codex_project).get("mcp_servers") or {}
        text = plan.text(paths.codex_project)
        for name, spec in servers.items():
            if name in present:
                plan.notes.append(f"{name} is already in .mcp.json: left as it is.")
            if name not in codex_has:
                text = toml_add_mcp(text, name, spec, ".codex/config.toml")
        if text != plan.text(paths.codex_project):
            plan.write(paths.codex_project, text)
            plan.notes.append("Codex reads .codex/config.toml once you trust the project in Codex.")
        for need in preset_summary(preset)["needs"]:
            plan.notes.append(f"Needs {need['label']}, which is not installed here: "
                              f"{need['for'] or 'the server'} will not start until it is.")

    for skill in preset.get("skills") or []:
        name = slug(skill.get("name", "skill"))
        folder = project / ".claude/skills" / name
        if not (folder / "SKILL.md").exists():
            body = f"---\nname: {name}\ndescription: {one_line(skill.get('description', ''), 400)}\n---\n\n{skill.get('body', '').strip()}\n"
            plan.write(folder / "SKILL.md", body)
        twin = project / ".agents/skills" / name
        if not os.path.lexists(twin):
            plan.link(twin, os.path.relpath(folder, twin.parent))

    snippet = preset.get("instructions") or {}
    if snippet.get("text"):
        block = snippet_block(preset["id"], snippet.get("title", preset.get("name", preset_id)), snippet["text"])
        marked = re.compile(rf"<!-- {RICE_ID}:{re.escape(preset['id'])} -->.*?<!-- /{RICE_ID}:{re.escape(preset['id'])} -->\n?", re.S)
        for name in snippet.get("files") or ["CLAUDE.md", "AGENTS.md"]:
            path = project / name
            old = plan.text(path) or ""
            if marked.search(old):
                new = marked.sub(lambda _: block, old, count=1)      # applying twice does not pile up
            else:
                new = old + ("" if not old or old.endswith("\n") else "\n") + ("\n" if old.strip() else "") + block
            plan.write(path, new)
    return plan


def plan_save_preset(name, project):
    """Save what this project has (its .mcp.json servers, its skills, its HotCoffee snippets) as your own preset."""
    project = project_path(project)
    if not project or not project.is_dir():
        raise ToolkitError("Pick a project first.")
    paths = Paths(project)
    preset = {"id": slug(name), "name": name, "description": f"Saved from {project.name}", "icon": "kit"}
    servers = copy.deepcopy(load_json(paths.mcp_json).get("mcpServers") or {})
    for spec in servers.values():      # secrets do not travel: a value becomes a ${NAME} reference
        for table in ("env", "headers"):
            if isinstance(spec.get(table), dict):
                spec[table] = {k: v if str(v).startswith("${") else "${" + re.sub(r"\W", "_", k).upper() + "}"
                               for k, v in spec[table].items()}
        if "args" in spec:
            spec["args"] = [mask_arg(a) for a in spec["args"]]
    if servers:
        preset["mcp"] = servers
    skills = []
    folder = project / ".claude/skills"
    for entry in sorted(folder.iterdir()) if folder.is_dir() else []:
        text = read_text(entry / "SKILL.md")
        if text:
            meta, body = frontmatter(text)
            skills.append({"name": meta.get("name") or entry.name, "description": meta.get("description", ""), "body": body.strip()})
    if skills:
        preset["skills"] = skills
    blocks = re.findall(rf"<!-- {RICE_ID}:[^>]+ -->\n(.*?)<!-- /{RICE_ID}:[^>]+ -->", read_text(project / "CLAUDE.md") or "", re.S)
    if blocks:
        text = "\n\n".join(b.strip() for b in blocks)
        title = re.match(r"## (.+)\n", text)
        preset["instructions"] = {"title": title.group(1) if title else name,
                                  "text": text[title.end():].strip() if title else text, "files": ["CLAUDE.md", "AGENTS.md"]}
    if len(preset) == 4:
        raise ToolkitError(f"{project.name} has no project MCP servers, skills or snippets to save yet.")
    plan = Plan(f"Save {project.name}'s toolkit as the preset “{name}”", project)
    plan.write(config_dir() / "presets" / f"{preset['id']}.json", json.dumps(preset, indent=2, ensure_ascii=False) + "\n")
    return plan


# ---------- the project picker ----------

def known_projects(roots=None, limit=14):
    """Git repositories under the usual folders, plus where agents are running now."""
    found = {}
    h = home()
    for root in roots or ["~", "~/projects", "~/code", "~/dev", "~/src"]:
        root = Path(str(root).replace("~", str(h), 1)) if str(root).startswith("~") else Path(root)
        try:
            level = [d for d in sorted(root.iterdir()) if d.is_dir() and not d.is_symlink() and not d.name.startswith(".")]
        except OSError:
            continue
        for folder in level:
            if (folder / ".git").exists():
                found.setdefault(str(folder), "project")
                continue
            try:
                for inner in sorted(folder.iterdir()):
                    if inner.is_dir() and not inner.name.startswith(".") and (inner / ".git").exists():
                        found.setdefault(str(inner), "project")
            except OSError:
                pass
    try:
        sessions = json.loads((state_dir() / "agents.json").read_text()).get("sessions", {})
        for session in sessions.values() if isinstance(sessions, dict) else sessions:
            place = session.get("root") or session.get("cwd")
            if place and os.path.isdir(place) and (not os.environ.get("HOTCOFFEE_HOME") or str(place).startswith(str(h))):
                found[str(place)] = "agent"
    except (OSError, ValueError, AttributeError):
        pass

    def touched(path):
        try:
            return max(os.stat(os.path.join(path, name)).st_mtime for name in (".git", ".") if os.path.exists(os.path.join(path, name)))
        except (OSError, ValueError):
            return 0
    ranked = sorted(found, key=lambda path: (found[path] != "agent", -touched(path)))[:limit]
    return [{"name": os.path.basename(path), "path": path, "short": display(path), "agent": found[path] == "agent"} for path in ranked]
