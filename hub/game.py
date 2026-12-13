"""The game layer: XP, levels with silly titles, a streak, badges, quests.

Everything is earned from real things that happened on this machine: an
agent finished a request, you answered one of its questions, you ticked off
a quest. Nothing is invented. The state lives in game.json next to the
agent state; the shell only reads it.
"""
import json
import os
import time
from contextlib import contextmanager
from pathlib import Path

TITLES = [t.strip() for t in (Path(__file__).with_name("titles.txt")).read_text().splitlines() if t.strip()]

XP = {"agent_done": 10, "call": 5, "quest": 20, "streak": 5, "pr_merged": 15, "issue_closed": 10, "meeting": 10, "focus": 8, "read_goal": 15, "book_done": 25}

# Badges: (id, name, what earns it). Checked after every event.
BADGES = [
    ("first-done",   "First blood",      "An agent finished its first request"),
    ("ten-done",     "Shift manager",    "10 requests finished by agents"),
    ("hundred-done", "Middle management", "100 requests finished by agents"),
    ("first-call",   "The decider",      "Answered an agent's question from the desktop"),
    ("fifty-calls",  "Rubber stamp",     "Answered 50 questions"),
    ("first-quest",  "Did a thing",      "Finished your first quest"),
    ("ten-quests",   "Checkbox enjoyer", "Finished 10 quests"),
    ("streak-3",     "Three in a row",   "Busy 3 days in a row"),
    ("streak-7",     "Week warrior",     "Busy 7 days in a row"),
    ("night-owl",    "Night owl",        "Something got done between 1 and 4 at night"),
    ("early-bird",   "Early bird",       "Something got done between 5 and 7 in the morning"),
    ("first-merge",  "Shipped it",       "A pull request of yours got merged"),
    ("ten-merges",   "Merge train",      "10 pull requests merged"),
    ("bug-squasher", "Bug squasher",     "10 issues closed"),
    ("first-meeting", "Could have been an email", "Sat through your first meeting"),
    ("ten-meetings", "Calendar Tetris",  "10 meetings done"),
    ("first-focus",  "One tomato",       "Finished your first focus round"),
    ("fifty-focus",  "Tomato farmer",    "50 focus rounds finished"),
    ("first-book",   "The end",          "Finished your first book in the reading corner"),
    ("ten-goals",    "Bookworm",         "Reached the daily reading goal 10 times"),
    ("party-of-3",   "Party of three",   "Three agents working at the same time"),
]


def level_of(xp):
    """Level n starts at 50 * n * (n - 1) / 2 XP: 0, 50, 150, 300, 500, ..."""
    n = 1
    while 25 * (n + 1) * n <= xp and n < len(TITLES):
        n += 1
    return n


def start_of(n):
    return 25 * n * (n - 1)


def day(t):
    return time.strftime("%Y-%m-%d", time.localtime(t))


class Game:
    def __init__(self, state_dir):
        self.path = Path(state_dir) / "game.json"

    def blank(self):
        return {"xp": 0, "counts": {}, "badges": {}, "days": [], "events": [], "quests": [], "next_id": 1}

    def read(self):
        try:
            data = json.loads(self.path.read_text())
        except (OSError, ValueError):
            data = self.blank()
        for k, v in self.blank().items():
            data.setdefault(k, v)
        return data

    @contextmanager
    def locked(self):
        import fcntl
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with open(self.path.with_suffix(".lock"), "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            data = self.read()
            yield data
            self.finish(data)
            tmp = self.path.with_suffix(".tmp")
            tmp.write_text(json.dumps(data, indent=1))
            os.replace(tmp, self.path)

    # ---------- earning ----------
    def award(self, kind, text, extra=None):
        """Something real happened. Adds XP, a line in the log, the day to the streak, and badges."""
        now = time.time()
        with self.locked() as data:
            self._award(data, kind, text, now, extra or {})

    def _award(self, data, kind, text, now, extra):
        gained = XP.get(kind, 0)
        data["counts"][kind] = data["counts"].get(kind, 0) + 1
        today = day(now)
        if today not in data["days"]:
            data["days"].append(today)
            data["days"] = data["days"][-60:]
            if len(data["days"]) > 1:                       # a new busy day keeps the streak going
                gained += XP["streak"]
        data["xp"] += gained
        data["events"].append({"t": now, "kind": kind, "text": text, "xp": gained})
        data["events"] = data["events"][-200:]
        hour = time.localtime(now).tm_hour
        if 1 <= hour < 4:
            self._badge(data, "night-owl", now)
        if 5 <= hour < 7:
            self._badge(data, "early-bird", now)
        if extra.get("working", 0) >= 3:
            self._badge(data, "party-of-3", now)

    def _badge(self, data, badge, now):
        if badge not in data["badges"]:
            data["badges"][badge] = now
            name = next(b[1] for b in BADGES if b[0] == badge)
            data["events"].append({"t": now, "kind": "badge", "text": "Badge: " + name, "xp": 0})

    # ---------- quests ----------
    def add_quest(self, text, source="todo"):
        with self.locked() as data:
            q = {"id": data["next_id"], "text": text.strip(), "source": source, "created": time.time(), "done": 0}
            data["next_id"] += 1
            data["quests"].append(q)
            return q

    def finish_quest(self, qid):
        now = time.time()
        with self.locked() as data:
            q = next((q for q in data["quests"] if q["id"] == qid and not q["done"]), None)
            if not q:
                return None
            q["done"] = now
            self._award(data, "quest", "Quest done: " + q["text"], now, {})
            return q

    def drop_quest(self, qid):
        with self.locked() as data:
            data["quests"] = [q for q in data["quests"] if q["id"] != qid]

    # ---------- what the shell shows ----------
    def finish(self, data):
        """Derived fields, written with the state so the shell has nothing to compute."""
        now = time.time()
        c = data["counts"]
        if c.get("agent_done", 0) >= 1: self._badge(data, "first-done", now)
        if c.get("agent_done", 0) >= 10: self._badge(data, "ten-done", now)
        if c.get("agent_done", 0) >= 100: self._badge(data, "hundred-done", now)
        if c.get("call", 0) >= 1: self._badge(data, "first-call", now)
        if c.get("call", 0) >= 50: self._badge(data, "fifty-calls", now)
        if c.get("quest", 0) >= 1: self._badge(data, "first-quest", now)
        if c.get("quest", 0) >= 10: self._badge(data, "ten-quests", now)
        if c.get("pr_merged", 0) >= 1: self._badge(data, "first-merge", now)
        if c.get("pr_merged", 0) >= 10: self._badge(data, "ten-merges", now)
        if c.get("issue_closed", 0) >= 10: self._badge(data, "bug-squasher", now)
        if c.get("meeting", 0) >= 1: self._badge(data, "first-meeting", now)
        if c.get("meeting", 0) >= 10: self._badge(data, "ten-meetings", now)
        if c.get("focus", 0) >= 1: self._badge(data, "first-focus", now)
        if c.get("focus", 0) >= 50: self._badge(data, "fifty-focus", now)
        if c.get("book_done", 0) >= 1: self._badge(data, "first-book", now)
        if c.get("read_goal", 0) >= 10: self._badge(data, "ten-goals", now)
        streak = self.streak(data["days"], now)
        if streak >= 3: self._badge(data, "streak-3", now)
        if streak >= 7: self._badge(data, "streak-7", now)

        n = level_of(data["xp"])
        midnight = time.mktime(time.localtime(now)[:3] + (0, 0, 0, 0, 0, -1))
        todays = [e for e in data["events"] if e["t"] >= midnight]
        # old finished quests leave the list after a day
        data["quests"] = [q for q in data["quests"] if not q["done"] or now - q["done"] < 86400]
        data["view"] = {
            "level": n, "title": TITLES[n - 1], "next_title": TITLES[n] if n < len(TITLES) else "",
            "level_start": start_of(n), "level_end": start_of(n + 1), "streak": streak,
            "today": {"xp": sum(e["xp"] for e in todays),
                      "agent_done": sum(1 for e in todays if e["kind"] == "agent_done"),
                      "call": sum(1 for e in todays if e["kind"] == "call"),
                      "quest": sum(1 for e in todays if e["kind"] == "quest"),
                      "focus": sum(1 for e in todays if e["kind"] == "focus"),
                      "github": sum(1 for e in todays if e["kind"] in ("pr_merged", "issue_closed"))},
            "badges": [{"id": b[0], "name": b[1], "hint": b[2], "got": data["badges"].get(b[0], 0)} for b in BADGES],
        }

    @staticmethod
    def streak(days, now):
        """Busy days in a row, up to today (or yesterday: today is not over yet)."""
        have = set(days)
        t = now if day(now) in have else now - 86400
        n = 0
        while day(t) in have:
            n += 1
            t -= 86400
        return n
