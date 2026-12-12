"""Session state, kept in one JSON file that the shell watches.

A generic event is a dict:
    agent    which agent sent it, e.g. "claude-code"
    session  the agent's own session id
    kind     start | prompt | tool | needs | resume | done | idle | end
             (resume: working again, nothing new to show)
    cwd      working folder (optional)
    detail   one line of human text (optional)
    tool     tool name for kind "tool" or "needs" (optional)
    pid      process id of the agent, used to notice crashed sessions (optional)

States shown on the desktop: working, needs (needs you), done, idle.
"""
import fcntl
import json
import os
import subprocess
import time
from contextlib import contextmanager
from pathlib import Path

from . import usage

MAX_EVENTS = 150
MAX_HELPERS = 12
MAX_STEPS = 60               # steps kept with a finished request, for the history
MAX_RESULT = 1500
STALE_SECONDS = 12 * 3600  # sessions without a pid are dropped after this long

STATE_OF_KIND = {"start": "idle", "prompt": "working", "tool": "working",
                 "needs": "needs", "resume": "working", "fail": "working", "done": "done", "idle": "idle",
                 "error": "error"}
LOST_SECONDS = 15 * 60       # how long a crashed session stays on show


def project_of(cwd):
    """Name and root of the project a folder belongs to (its git repo, if any)."""
    if not cwd:
        return "", ""
    path = Path(cwd)
    for folder in [path, *path.parents]:
        if (folder / ".git").exists():
            return folder.name, str(folder)
    return path.name, str(path)


def git_branch(root):
    try:
        head = (Path(root) / ".git" / "HEAD").read_text().strip()
        return head.rsplit("/", 1)[-1] if head.startswith("ref:") else head[:8]
    except OSError:
        return ""


def alive(pid):
    return bool(pid) and Path(f"/proc/{pid}").exists()


HUES = 8


def identity(sessions, agent, place):
    """A colour for a new session: (hue, tone).

    Every agent gets its own hue so neighbours never look alike. Sessions of
    the same agent on the same project (threads, helpers) are one family: they
    share the hue, and each takes the next free tone of it."""
    def family(s):
        return s["agent"], s.get("parent") or s.get("root") or s.get("cwd", "")
    kin = [s for s in sessions if family(s) == (agent, place)]
    if kin:
        taken = {s.get("tone", 0) for s in kin}
        return kin[0].get("hue", 0), next(t for t in range(len(kin) + 1) if t not in taken)
    used = {s.get("hue", 0) for s in sessions}
    free = [h for h in range(HUES) if h not in used]
    return (free[0] if free else len(sessions) % HUES), 0


class Store:
    def __init__(self, state_dir):
        self.dir = Path(state_dir)
        self.path = self.dir / "agents.json"
        self.totals = usage.Totals(self.dir)

    @contextmanager
    def locked(self):
        self.dir.mkdir(parents=True, exist_ok=True)
        with open(self.dir / "agents.lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            try:
                data = json.loads(self.path.read_text())
            except (OSError, ValueError):
                data = {}
            data.setdefault("sessions", [])
            yield data
            data["updated"] = time.time()
            self.path.write_text(json.dumps(data, indent=1) + "\n")

    def read(self):
        try:
            return json.loads(self.path.read_text())
        except (OSError, ValueError):
            return {"sessions": []}

    @staticmethod
    def prune(data):
        """Drop sessions that are gone. One that died in the middle of something
        stays for a while as "lost", so it does not just vanish."""
        now = time.time()
        keep, changed = [], False
        for s in data["sessions"]:
            if s.get("host"):                      # reported from another machine: we cannot see its process
                if now - s.get("updated", 0) < STALE_SECONDS:
                    keep.append(s)
            elif s.get("pid"):
                if alive(s["pid"]):
                    keep.append(s)
                elif s["state"] in ("working", "needs"):
                    s.update(state="lost", since=now, detail="Stopped without finishing", tool="")
                    s.pop("request", None)
                    keep.append(s)
                    changed = True
                elif s["state"] == "lost" and now - s.get("since", 0) < LOST_SECONDS:
                    keep.append(s)
            elif now - s.get("updated", 0) < STALE_SECONDS:
                keep.append(s)
        changed = changed or len(keep) != len(data["sessions"])
        data["sessions"] = keep
        return changed

    def apply(self, event):
        """Fold one generic event into the state. Returns (session, state_changed)."""
        now = time.time()
        key = f"{event['agent']}:{event['session']}"
        self.log(now, event)
        with self.locked() as data:
            self.prune(data)
            sessions = data["sessions"]
            current = next((s for s in sessions if s["key"] == key), None)

            if event["kind"] == "end":
                if current:
                    sessions.remove(current)
                    current["state"] = "ended"
                return current, True

            if current is None:
                name, root = project_of(event.get("cwd"))
                hue, tone = identity(sessions, event["agent"], root or event.get("cwd", ""))
                current = {
                    "key": key, "agent": event["agent"], "session": event["session"],
                    "cwd": event.get("cwd", ""), "project": name, "root": root,
                    "branch": git_branch(root) if root else "",
                    "state": "idle", "detail": "", "tool": "", "prompt": "",
                    "started": now, "since": now, "updated": now,
                    "tools": 0, "prompts": 0, "pid": event.get("pid") or 0,
                    "window": "", "model": "", "origin": "", "hue": hue, "tone": tone, "parent": "", "parent_name": "", "helpers": [], "events": [],
                }
                sessions.append(current)

            if event.get("transcript") and event["kind"] != "helper" and current.get("transcript") != event["transcript"]:
                # where the agent writes its transcript; tokens are counted from this point on
                current["transcript"] = event["transcript"]
                current.pop("usage_mark", None)
                usage.measure(current)

            if event["kind"] == "helper":
                current["updated"] = now
                self.fold_helper(current, event, now)
                if event.get("helper_state") == "done" and event.get("transcript"):
                    # what the helper used counts for its main agent
                    self.totals.record(now, current["agent"], current["project"], usage.measure(current, event["transcript"]))
                return current, False

            before = current["state"]
            if event["kind"] == "resume" and before != "needs":
                # A tool's after-hook can land after Stop (hooks run side by side): it must not
                # turn a finished agent back to "working". Resume only ends a wait for you.
                return current, False
            current["state"] = STATE_OF_KIND.get(event["kind"], before)
            if current["state"] != before:
                current["since"] = now
            current["updated"] = now
            if event.get("model"):
                current["model"] = event["model"]
            if event.get("origin"):
                current["origin"] = event["origin"]   # e.g. "thread": a Claude project thread
            if event.get("parent") and not current.get("parent"):
                # it turned out to be a thread of a project: it joins that project's colour family
                others = [s for s in sessions if s is not current]
                current["hue"], current["tone"] = identity(others, current["agent"], event["parent"])
            for field in ("parent", "parent_name"):       # the project (its coordinator) a thread belongs to
                if event.get(field):
                    current[field] = event[field]
            if event["kind"] != "needs":
                current.pop("request", None)              # whatever it asked has been settled
            if event["kind"] == "resume":
                return current, current["state"] != before
            if event["kind"] == "fail":
                current["fails"] = current.get("fails", 0) + 1
            current["detail"] = event.get("detail") or ""
            current["tool"] = event.get("tool") or ""
            if event.get("pid"):
                current["pid"] = event["pid"]
            if event.get("cwd") and event["cwd"] != current["cwd"]:
                current["cwd"] = event["cwd"]
            if event["kind"] == "prompt":
                # a new request: helpers that already finished leave the table
                current["helpers"] = [h for h in current.get("helpers", []) if h["state"] != "done"]
                current["prompts"] += 1
                current["prompt"] = event.get("detail") or ""
                current["asked"] = {"t": now, "tools": current["tools"],
                                    "usage": {k: (current.get("usage") or {}).get(k, 0) for k in (*usage.COUNT_KEYS, "cost")}}
                current["fails"] = 0
            if event["kind"] == "tool":
                current["tools"] += 1
            if event["kind"] in ("done", "error"):
                # Tokens are counted here, when a request ends, and never on every tool call
                spent = usage.measure(current)
                asked = current.pop("asked", None)
                took = round(now - asked["t"]) if asked else 0
                self.totals.record(now, current["agent"], current["project"], spent, took, 1 if asked else 0)
                if asked:
                    before_usage = asked.get("usage") or usage.empty()
                    tokens = {k: current["usage"].get(k, 0) - before_usage.get(k, 0) for k in (*usage.COUNT_KEYS, "cost")}
                    tokens["cost"] = round(max(0, tokens["cost"]), 4)
                    said = [{"kind": e["kind"], "tool": e.get("tool", ""), "detail": (e.get("detail") or "")[:120]}
                            for e in current["events"] if e["t"] >= asked["t"] and e["kind"] in ("tool", "needs")][-MAX_STEPS:]
                    self.remember({"t": now, "agent": current["agent"], "project": current["project"], "origin": current.get("origin", ""),
                                   "prompt": current["prompt"], "took": took, "steps": current["tools"] - asked["tools"],
                                   "outcome": event["kind"], "result": (event.get("result") or event.get("detail") or "")[:MAX_RESULT],
                                   "hue": current.get("hue", 0), "tone": current.get("tone", 0),
                                   # enough to pick the conversation up again later
                                   "session": current["session"], "cwd": current["cwd"], "model": current["usage"].get("model", ""),
                                   "tokens": tokens, "priced": current["usage"].get("priced", False), "events": said})
            if event.get("host"):
                current["host"] = event["host"]
            if current["root"]:
                current["branch"] = git_branch(current["root"])

            text = event.get("detail") or ""
            if event.get("tool"):
                text = f"{event['tool']}  {text}".strip()
            current["events"].append({"t": now, "kind": event["kind"], "text": text[:200],
                                      "tool": event.get("tool") or "", "detail": (event.get("detail") or "")[:200]})
            del current["events"][:-MAX_EVENTS]

            return current, current["state"] != before

    @staticmethod
    def fold_helper(session, event, now):
        """A helper the agent started inside this session (a subagent)."""
        helpers = session.setdefault("helpers", [])
        helper = next((h for h in helpers if h["id"] == event.get("helper")), None)
        what = event.get("helper_state")
        if helper is None:
            if what == "done":
                return  # an internal helper we never saw start
            # the agent's own description of the job, if it just handed one out
            task = session.get("detail", "") if (session.get("tool") or "").lower() in ("task", "agent") else ""
            helper = {"id": event.get("helper"), "type": event.get("helper_type") or "helper", "task": task,
                      "state": "working", "tool": "", "detail": "", "steps": 0, "started": now, "updated": now}
            helpers.append(helper)
            del helpers[:-MAX_HELPERS]
        helper["updated"] = now
        if what == "tool":
            helper.update(state="working", tool=event.get("tool") or "", detail=(event.get("detail") or "")[:200])
            helper["steps"] += 1
        elif what == "done":
            helper.update(state="done", tool="", detail=(event.get("detail") or "")[:200])

    def remember(self, entry):
        """One line per finished request: what was asked, how long it took, how it ended."""
        try:
            self.dir.mkdir(parents=True, exist_ok=True)
            with (self.dir / "history.jsonl").open("a") as out:
                out.write(json.dumps(entry) + "\n")
        except OSError:
            pass

    def history(self, since=0, limit=60, until=None, query=""):
        try:
            lines = (self.dir / "history.jsonl").read_text().splitlines()[-3000:]
        except OSError:
            return []
        entries = []
        for line in lines:
            try:
                entry = json.loads(line)
            except ValueError:
                continue
            if entry.get("t", 0) < since or (until and entry.get("t", 0) >= until):
                continue
            words = " ".join(str(entry.get(k, "")) for k in ("prompt", "project", "agent", "result")).lower()
            if all(word in words for word in query.lower().split()):
                entries.append(entry)
        return entries[-limit:]

    def set_request(self, key, request):
        """Attach (or with None, remove) the question a session is waiting on. Returns False if it is gone."""
        with self.locked() as data:
            for s in data["sessions"]:
                if s["key"] == key:
                    if request is None:
                        s.pop("request", None)
                    else:
                        s["request"] = request
                    return True
        return False

    def log(self, now, event):
        """Every event, one JSON line each: the raw material for history views."""
        try:
            self.dir.mkdir(parents=True, exist_ok=True)
            history = self.dir / "events.jsonl"
            if history.exists() and history.stat().st_size > 2_000_000:
                history.replace(self.dir / "events.old.jsonl")
            with history.open("a") as out:
                out.write(json.dumps({"t": round(now, 2), **event}) + "\n")
        except OSError:
            pass

    def set_window(self, key, address):
        with self.locked() as data:
            for s in data["sessions"]:
                if s["key"] == key:
                    s["window"] = address


# ---------- finding the agent's process and window ----------

def ancestors(pid):
    """Process ids from pid upwards to init."""
    chain = []
    while pid and pid > 1:
        chain.append(pid)
        try:
            with open(f"/proc/{pid}/stat") as stat:
                pid = int(stat.read().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            break
    return chain


def find_agent_pid(names):
    """Nearest ancestor of this process whose command mentions one of names."""
    for pid in ancestors(os.getppid()):
        try:
            with open(f"/proc/{pid}/cmdline", "rb") as raw:
                argv = raw.read().decode(errors="replace").split("\0")
        except OSError:
            continue
        words = " ".join(os.path.basename(a) for a in argv[:2])
        if any(name in words for name in names):
            return pid
    return 0


def find_window(pid):
    """Address of the Hyprland window (usually a terminal) the process runs in."""
    if not pid or not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return ""
    try:
        out = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=2).stdout
        by_pid = {c["pid"]: c["address"] for c in json.loads(out)}
    except (OSError, ValueError, subprocess.SubprocessError):
        return ""
    for ancestor in ancestors(pid):
        if ancestor in by_pid:
            return by_pid[ancestor]
    return ""
