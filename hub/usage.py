"""Tokens, context and time: what the agents used.

Agents write a transcript file as they go. When a request finishes, the hub
reads only what was added to that file since last time and keeps:

    per session   tokens in / out, cached tokens, context used now, model
    per day       the same sums, split per agent and per project (usage.json)

A count is a dict with these keys:
    in           new input tokens (not served from the cache)
    out          output tokens
    cache_read   input tokens that were re-read from the prompt cache
    cache_write  input tokens that were written to the prompt cache
    cost         estimated US dollars at API list prices, when the model's price is known
"""
import json
import os
import re
import time
from pathlib import Path

MAX_READ = 6_000_000        # never read more than this much of a transcript in one go
KEEP_DAYS = 90
COUNT_KEYS = ("in", "out", "cache_read", "cache_write")
NEARLY_FULL = 0.85          # "context almost full" from here on

# US dollars per million tokens: (input, cache write 5 min, cache write 1 hour, cache read, output).
# Claude: https://platform.claude.com/docs/en/about-claude/pricing, read on 2026-12-08.
# These are API list prices. On a subscription you do not pay per token, so the
# desktop always calls the result an estimate "at API prices".
PRICES_AS_OF = "2026-12-08"
CLAUDE_PRICES = {
    "claude-fable-5-2": (8, 10, 16, 0.20, 40),
    "claude-mythos-5-2": (8, 10, 16, 0.20, 40),
    "claude-fable-5-1": (10, 12.50, 20, 0.25, 50),
    "claude-mythos-5-1": (10, 12.50, 20, 0.25, 50),
    "claude-fable-5": (10, 12.50, 20, 1, 50),
    "claude-mythos-5": (10, 12.50, 20, 1, 50),
    "claude-opus-5-5": (4, 5, 8, 0.20, 20),
    "claude-opus-5": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-8": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-7": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-6": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-5": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-1": (15, 18.75, 30, 1.50, 75),
    "claude-opus-4": (15, 18.75, 30, 1.50, 75),
    "claude-sonnet-5-5": (2, 2.50, 4, 0.10, 10),
    "claude-sonnet-5": (2, 2.50, 4, 0.20, 10),
    "claude-sonnet-4-6": (3, 3.75, 6, 0.30, 15),
    "claude-sonnet-4-5": (3, 3.75, 6, 0.30, 15),
    "claude-sonnet-4": (3, 3.75, 6, 0.30, 15),
    "claude-haiku-5-5": (0.10, 0.125, 0.20, 0.01, 0.50),      # prompts up to 100,000 tokens
    "claude-haiku-4-5": (1, 1.25, 2, 0.10, 5),
}
HAIKU_55_LONG = (0.50, 0.625, 1, 0.05, 2.50)                  # prompts over 100,000 tokens
# OpenAI: https://developers.openai.com/api/docs/pricing (standard tier), read on 2026-12-08: (input, cached input, output)
OPENAI_PRICES = {
    "gpt-5.5": (5, 0.50, 30), "gpt-5.4-mini": (0.75, 0.075, 4.50), "gpt-5.4-nano": (0.20, 0.02, 1.25),
    "gpt-5.4": (2.50, 0.25, 15), "gpt-5.3-codex": (1.75, 0.175, 14), "gpt-5.2": (1.75, 0.175, 14),
    "gpt-5.1": (1.25, 0.125, 10), "gpt-5-mini": (0.25, 0.025, 2), "gpt-5-nano": (0.05, 0.005, 0.40),
    "gpt-5": (1.25, 0.125, 10),
}

# Context windows, from https://platform.claude.com/docs/en/about-claude/models/overview (2026-12-08)
WINDOW_200K = ("claude-opus-4-5", "claude-sonnet-4-5", "claude-haiku-4-5", "claude-opus-4-1")
WINDOW_1M = ("claude-fable-5", "claude-mythos-5", "claude-opus-5", "claude-opus-4-8", "claude-opus-4-7", "claude-opus-4-6",
             "claude-sonnet-5", "claude-sonnet-4-6", "claude-haiku-5-5")


def empty():
    return {"in": 0, "out": 0, "cache_read": 0, "cache_write": 0, "cost": 0.0}


def add(total, part):
    for key in COUNT_KEYS:
        total[key] = total.get(key, 0) + part.get(key, 0)
    total["cost"] = round(total.get("cost", 0) + (part.get("cost") or 0), 6)
    return total


def _longest(table, model):
    """The entry for a model id: its exact name, or the name followed by a date or a
    "[1m]" mark. A sibling we have no price for (gpt-5-pro, a newer version) gets no guess."""
    names = [name for name in table if re.fullmatch(r"(-\d{4}[\d-]*|-latest)?(\[.*\])?", model[len(name):])
             and model.startswith(name)]
    return table[max(names, key=len)] if names else None


def window_of(model):
    """Size of the model's context window in tokens, or 0 when we do not know it."""
    model = (model or "").lower()
    if "[1m]" in model:
        return 1_000_000
    # a dated id such as claude-opus-4-20250514 is the first of its line
    if model.startswith(("claude-opus-4-2", "claude-sonnet-4-2")) or model in ("claude-opus-4", "claude-sonnet-4"):
        return 200_000
    if model.startswith(WINDOW_200K):
        return 200_000
    if model.startswith(WINDOW_1M):
        return 1_000_000
    return 0


def price(model, count, write_1h=0):
    """Estimated dollars for one count, or None when the model has no known price.
    write_1h: how many of the cache_write tokens were written with the one-hour lifetime."""
    model = (model or "").lower()
    million = 1_000_000
    if model.startswith("claude-"):
        rates = _longest(CLAUDE_PRICES, model)
        if not rates:
            return None
        if model.startswith("claude-haiku-5-5") and count["in"] + count["cache_read"] + count["cache_write"] > 100_000:
            rates = HAIKU_55_LONG
        short = max(0, count["cache_write"] - write_1h)
        return (count["in"] * rates[0] + short * rates[1] + min(write_1h, count["cache_write"]) * rates[2]
                + count["cache_read"] * rates[3] + count["out"] * rates[4]) / million
    if model.startswith("gpt-"):
        rates = _longest(OPENAI_PRICES, model)
        if not rates:
            return None
        return (count["in"] * rates[0] + count["cache_read"] * rates[1] + count["out"] * rates[2]) / million
    return None


def _tail(path, start):
    """Whole lines of a file from byte `start` on: (lines, where the last whole line ends).
    A file that shrank (rewritten) is read from its beginning; a huge gap is cut to its last part."""
    try:
        size = os.path.getsize(path)
    except OSError:
        return [], start
    if start > size:
        start = 0
    skipped = size - start > MAX_READ
    if skipped:
        start = size - MAX_READ
    try:
        with open(path, "rb") as raw:
            raw.seek(start)
            data = raw.read()
    except OSError:
        return [], start
    end = data.rfind(b"\n") + 1            # a line still being written waits for next time
    lines = data[:end].split(b"\n")
    if skipped:
        lines = lines[1:]                  # we landed in the middle of a line
    return lines, start + end


def read_claude(path, mark, whole=False):
    """Claude Code transcript (JSONL). Each assistant line carries message.usage and
    message.model; one answer is written as several lines with the same message id
    and the same usage, so it is counted once.

    mark: byte offset we read up to last time (None: start counting from here on).
    Returns (count, context, model, mark)."""
    if mark is None and not whole:
        try:
            return empty(), 0, "", os.path.getsize(path)
        except OSError:
            return empty(), 0, "", 0
    lines, mark = _tail(path, mark or 0)
    answers, order = {}, []
    for line in lines:
        if b'"usage"' not in line:
            continue
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        message = entry.get("message") if isinstance(entry, dict) else None
        if entry.get("type") != "assistant" or not isinstance(message, dict) or not isinstance(message.get("usage"), dict):
            continue
        if entry.get("isSidechain") and not whole:
            continue                        # a helper's talk; helpers have their own file
        model = message.get("model") or ""
        if model.startswith("<"):           # "<synthetic>": a message the tool wrote itself
            continue
        ident = message.get("id") or entry.get("uuid") or len(order)
        if ident not in answers:
            order.append(ident)
        answers[ident] = (message["usage"], model)
    count, context, model = empty(), 0, ""
    for ident in order:
        usage, model = answers[ident]
        number = lambda key: int(usage.get(key) or 0)
        one = {"in": number("input_tokens"), "out": number("output_tokens"),
               "cache_read": number("cache_read_input_tokens"), "cache_write": number("cache_creation_input_tokens")}
        detail = usage.get("cache_creation") if isinstance(usage.get("cache_creation"), dict) else {}
        cost = price(model, one, int(detail.get("ephemeral_1h_input_tokens") or 0))
        one["cost"] = cost or 0
        add(count, one)
        context = one["in"] + one["cache_read"] + one["cache_write"]     # the input side of the last answer
    return count, context, model, mark


def read_codex(path, mark, whole=False):
    """Codex session file (JSONL). Its format is not a documented, stable interface,
    so this is best effort: it looks for the running totals Codex writes
    (payload.type "token_count" with info.total_token_usage) and takes the newest.

    mark: the totals we saw last time (None: start counting from here on).
    Returns (count, context, model, mark, window)."""
    fresh = {} if mark is None else mark       # nothing written yet: a new session, counted from zero
    try:
        size = os.path.getsize(path)
    except OSError:
        return empty(), 0, "", fresh, 0
    lines, _ = _tail(path, max(0, size - 400_000))
    total, last, window, model = None, {}, 0, ""
    for line in reversed(lines):
        if b"token_count" not in line and b"token_usage" not in line:
            continue
        try:
            entry = json.loads(line)
        except ValueError:
            continue
        payload = entry.get("payload") if isinstance(entry, dict) and isinstance(entry.get("payload"), dict) else entry
        info = payload.get("info") if isinstance(payload, dict) else None
        if isinstance(info, dict) and isinstance(info.get("total_token_usage"), dict):
            total = info["total_token_usage"]
            last = info.get("last_token_usage") if isinstance(info.get("last_token_usage"), dict) else {}
            window = int(info.get("model_context_window") or 0)
            break
    if total is None:
        return empty(), 0, "", fresh, 0
    number = lambda source, key: int(source.get(key) or 0)
    cached = number(total, "cached_input_tokens")
    seen = {"in": max(0, number(total, "input_tokens") - cached), "out": number(total, "output_tokens"),
            "cache_read": cached, "cache_write": 0}
    if mark is None and not whole:
        return empty(), number(last, "input_tokens"), model, seen, window
    before = mark if isinstance(mark, dict) else {}
    count = empty()
    for key in COUNT_KEYS:
        count[key] = max(0, seen[key] - int(before.get(key) or 0))
    return count, number(last, "input_tokens"), model, seen, window


READERS = {"claude-code": read_claude, "codex": read_codex}


def measure(session, helper_transcript=""):
    """Read what the session's transcript gained and fold it into session["usage"].
    Returns the count that was added (all zero when there was nothing new)."""
    reader = READERS.get(session.get("agent"))
    usage = session.setdefault("usage", {**empty(), "context": 0, "window": 0, "model": ""})
    if not reader:
        return empty()
    if helper_transcript:
        # a helper that just finished: its whole file is new to us, and it says nothing about our own context
        found = reader(helper_transcript, None, whole=True)
        count, model = found[0], found[2] or usage.get("model") or session.get("model", "")
    else:
        path = session.get("transcript")
        if not path:
            return empty()
        found = reader(path, session.get("usage_mark"))
        count, context, model, session["usage_mark"] = found[:4]
        model = model or usage.get("model") or session.get("model", "")
        if context:
            usage["context"] = context
        usage["model"] = model
        window = (found[4] if len(found) > 4 else 0) or window_of(model) or usage.get("window", 0)
        if window and usage["context"] > window:      # more than fits: it must be running with the larger window
            window = 1_000_000 if usage["context"] <= 1_000_000 else 0
        usage["window"] = window
    if not count.get("cost"):
        count["cost"] = price(model, count) or 0
    usage["priced"] = price(model, empty()) is not None
    add(usage, count)
    return count


def nearly_full(session):
    usage = session.get("usage") or {}
    return bool(usage.get("window")) and usage.get("context", 0) >= NEARLY_FULL * usage["window"]


# ---------- daily totals ----------

def day_of(t):
    return time.strftime("%Y-%m-%d", time.localtime(t))


class Totals:
    """usage.json in the state folder: one entry per day, split per agent and per project."""

    def __init__(self, state_dir):
        self.path = Path(state_dir) / "usage.json"

    def read(self):
        try:
            data = json.loads(self.path.read_text())
        except (OSError, ValueError):
            data = {}
        if not isinstance(data.get("days"), dict):
            data["days"] = {}
        return data

    def record(self, now, agent, project, count=None, took=0, requests=0):
        """Add tokens (and, when a request finished, its time) to the day `now` falls on."""
        count = count or empty()
        if not (any(count.get(k) for k in COUNT_KEYS) or took or requests):
            return
        data = self.read()
        day = data["days"].setdefault(day_of(now), {})
        for bucket in (day, day.setdefault("agents", {}).setdefault(agent or "agent", {}),
                       day.setdefault("projects", {}).setdefault(project or "no project", {})):
            add(bucket, count)
            bucket["took"] = bucket.get("took", 0) + took
            bucket["requests"] = bucket.get("requests", 0) + requests
        for old in sorted(data["days"])[:-KEEP_DAYS]:
            del data["days"][old]
        data["prices_as_of"] = PRICES_AS_OF
        try:
            scratch = self.path.with_suffix(".tmp")
            scratch.write_text(json.dumps(data, indent=1) + "\n")
            scratch.replace(self.path)          # the desktop never sees a half-written file
        except OSError:
            pass

    def last_days(self, days=14, now=None):
        """The last `days` days, oldest first, with empty days filled in."""
        now = now or time.time()
        known = self.read()["days"]
        start = time.localtime(now)
        out = []
        for back in range(days - 1, -1, -1):
            # noon of that calendar day, so a clock change never skips or repeats a day
            stamp = time.mktime((start.tm_year, start.tm_mon, start.tm_mday - back, 12, 0, 0, 0, 0, -1))
            name = day_of(stamp)
            out.append({"day": name, **{**empty(), "took": 0, "requests": 0, "agents": {}, "projects": {}, **known.get(name, {})}})
        return out
