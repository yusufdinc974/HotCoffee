#!/usr/bin/env python3
"""Made-up data for trying the Usage and History panels: demo_state.py <state dir> <work dir>

Writes two weeks of usage.json and history.jsonl into the state dir, and in the
work dir three small git projects plus transcripts for three pretend sessions.
With the command line tool as a third argument (demo_state.py <state> <work>
hotcoffee) it also reports those sessions through `hotcoffee agent emit`, the
way the agents' hooks would. Everything here is invented; nothing is read from
a real agent.
"""
import json
import random
import subprocess
import sys
import time
from pathlib import Path

state, work = Path(sys.argv[1]), Path(sys.argv[2])
state.mkdir(parents=True, exist_ok=True)
random.seed(7)
now = time.time()
PROJECTS = ["coffee-shop", "blog-engine", "pixel-garden"]

for name in PROJECTS:
    repo = work / "projects" / name
    if not (repo / ".git").exists():
        repo.mkdir(parents=True, exist_ok=True)
        (repo / "README.md").write_text(f"# {name}\n")
        for command in (["init", "-q", "-b", "main"], ["add", "-A"],
                        ["-c", "user.name=Demo", "-c", "user.email=demo@example.invalid", "commit", "-q", "-m", "Start"]):
            subprocess.run(["git", "-C", str(repo)] + command, check=True)


def count(scale, price):
    tokens_in, out = int(random.uniform(20, 60) * scale), int(random.uniform(40, 110) * scale)
    read, write = int(random.uniform(900, 2600) * scale), int(random.uniform(60, 200) * scale)
    return {"in": tokens_in, "out": out, "cache_read": read, "cache_write": write,
            "cost": round((tokens_in * price[0] + write * price[1] + read * price[2] + out * price[3]) / 1e6, 4)}


def add(total, part, took, requests):
    for key, value in part.items():
        total[key] = round(total.get(key, 0) + value, 4)
    total["took"] = total.get("took", 0) + took
    total["requests"] = total.get("requests", 0) + requests


# ---------- two weeks of totals ----------
days = {}
shape = [0.5, 0.9, 0, 0.3, 1.2, 1.0, 0.7, 0.15, 0, 1.4, 0.8, 1.1, 0.6, 0.75]      # oldest first; two days off
for back, busy in zip(range(13, -1, -1), shape):
    if not busy:
        continue
    day = days.setdefault(time.strftime("%Y-%m-%d", time.localtime(now - back * 86400)), {"agents": {}, "projects": {}})
    for agent, share, price in (("claude-code", 1.0, (8, 10, 0.2, 40)), ("codex", 0.45, (1.75, 0, 0.175, 14))):
        if agent == "codex" and back % 3 == 1:
            continue
        for project in random.sample(PROJECTS, 2):
            part = count(1000 * busy * share, price)
            took, requests = int(random.uniform(900, 3200) * busy * share), random.randint(2, 6)
            for bucket in (day, day["agents"].setdefault(agent, {}), day["projects"].setdefault(project, {})):
                add(bucket, part, took, requests)
(state / "usage.json").write_text(json.dumps({"days": days, "prices_as_of": "2026-12-08"}, indent=1) + "\n")

# ---------- finished requests ----------
REQUESTS = [
    ("claude-code", "coffee-shop", "Add a loyalty card page to the menu app",
     "Added the loyalty card page.\n\nIt lives at /loyalty and shows your stamps as little cups: ten stamps make a free drink. "
     "The stamp count is stored with the account, and I added tests for the tenth-stamp case.\n\nOne thing to decide: "
     "whether stamps expire. Right now they never do.",
     [("Read", "src/menu/routes.py"), ("Grep", "loyalty"), ("Edit", "src/menu/loyalty.py"), ("Edit", "src/menu/templates/loyalty.html"),
      ("Bash", "pytest tests/test_loyalty.py"), ("Edit", "docs/loyalty.md")]),
    ("codex", "pixel-garden", "Why do the flowers flicker when the window resizes?",
     "The flicker came from redrawing every sprite on each resize event. The canvas now redraws once per frame.",
     [("shell", "rg resize src"), ("apply_patch", "src/render/canvas.ts"), ("shell", "npm test")]),
    ("claude-code", "blog-engine", "Write the docs for the new theme format",
     "Wrote docs/themes.md: the file layout, every colour key with an example, and how to test a theme locally.",
     [("Read", "themes/default.json"), ("Glob", "themes/*.json"), ("Write", "docs/themes.md")]),
    ("claude-code", "coffee-shop", "Fix the failing checkout test",
     "The test expected prices in cents; the cart returned euros. Fixed the cart, all 48 tests pass.",
     [("Bash", "pytest"), ("Read", "src/cart.py"), ("Edit", "src/cart.py"), ("Bash", "pytest")]),
    ("codex", "blog-engine", "Update the RSS feed to include full posts",
     "The feed now carries the whole post body, with images as absolute links.",
     [("shell", "cat feed.py"), ("apply_patch", "feed.py")]),
    ("claude-code", "pixel-garden", "Add a watering can tool", "Usage limit reached", [("Read", "src/tools/index.ts")]),
    ("claude-code", "blog-engine", "Search the docs for broken links and fix them",
     "Found 7 broken links in docs/, fixed 6. The last one points to a page that no longer exists anywhere: docs/old-api.md.",
     [("Bash", "python tools/linkcheck.py docs"), ("Edit", "docs/setup.md"), ("Edit", "docs/themes.md"), ("Edit", "docs/faq.md")]),
    ("claude-code", "coffee-shop", "Make the opening hours editable from the admin page",
     "Opening hours can now be edited per weekday in the admin page, with a preview of how the front page will show them.",
     [("Read", "src/admin/views.py"), ("Edit", "src/admin/views.py"), ("Edit", "src/admin/hours.html"), ("Bash", "pytest tests/admin")]),
]
ago = [14 * 60, 52 * 60, 2.4 * 3600, 4.1 * 3600, 5.5 * 3600, 26 * 3600, 28.5 * 3600, 4 * 86400 + 3600]
midnight = time.mktime(time.localtime(now)[:3] + (0, 0, 0, 0, 0, -1))
lines = []
for index, ((agent, project, prompt, result, steps), back) in enumerate(zip(REQUESTS, ago)):
    t = now - back
    if index < 5 and t < midnight + 60:          # the first five are "today", even just after midnight
        t = midnight + 60 + (5 - index) * 30
    failed = result == "Usage limit reached"
    price = (8, 10, 0.2, 40) if agent == "claude-code" else (1.75, 0, 0.175, 14)
    lines.append({"t": t, "agent": agent, "project": project, "origin": "", "prompt": prompt,
                  "took": random.randint(70, 1500), "steps": len(steps), "outcome": "error" if failed else "done",
                  "result": result, "hue": 1 if agent == "claude-code" else 2, "tone": index % 2,
                  "session": f"demo-{index:04d}-4c1d-9a7e-0f5b2c3d4e5f", "cwd": str(work / "projects" / project),
                  "model": "claude-fable-5-2" if agent == "claude-code" else "gpt-5.3-codex",
                  "tokens": count(60, price), "priced": True,
                  "events": [{"kind": "tool", "tool": tool, "detail": detail} for tool, detail in steps]})
with (state / "history.jsonl").open("w") as out:
    for line in sorted(lines, key=lambda entry: entry["t"]):
        out.write(json.dumps(line) + "\n")

# ---------- three sessions, as their hooks would report them ----------
transcripts = work / "transcripts"
transcripts.mkdir(parents=True, exist_ok=True)


def claude_lines(model, context, turns=4):
    for turn in range(turns):
        share = (turn + 1) / turns
        yield {"type": "assistant", "isSidechain": False, "uuid": f"u{turn}", "message": {
            "id": f"msg_{turn}", "model": model, "role": "assistant",
            "usage": {"input_tokens": 40 + turn, "output_tokens": 900 + 310 * turn,
                      "cache_read_input_tokens": int(context * share * 0.96), "cache_creation_input_tokens": int(context * share * 0.04),
                      "cache_creation": {"ephemeral_5m_input_tokens": 0, "ephemeral_1h_input_tokens": int(context * share * 0.04)}}}}


def codex_lines(context):
    yield {"type": "event_msg", "payload": {"type": "token_count", "info": {
        "total_token_usage": {"input_tokens": 512_000, "cached_input_tokens": 430_000, "output_tokens": 9_400},
        "last_token_usage": {"input_tokens": context}, "model_context_window": 272_000}}}


SESSIONS = [
    ("claude-code", "s-shop", "coffee-shop", "Add gift cards to the checkout", list(claude_lines("claude-sonnet-4-5", 83_000)),
     ("Edit", {"file_path": "src/checkout/giftcard.py"})),
    ("claude-code", "s-blog", "blog-engine", "Move every post to the new theme format", list(claude_lines("claude-haiku-4-5", 183_000, 6)), None),
    ("codex", "s-garden", "pixel-garden", "Draw the seasons: snow in winter, petals in spring", list(codex_lines(121_000)),
     ("shell", {"command": "npm run build"})),
]
CLI = sys.argv[3] if len(sys.argv) > 3 else ""       # without it, only the files are written


def report(agent, base, event, **more):
    subprocess.run([CLI, "agent", "emit", "--agent", agent], input=json.dumps({**base, "hook_event_name": event, **more}), text=True)


for agent, session, project, prompt, entries, tool in SESSIONS if CLI else []:
    path = transcripts / f"{session}.jsonl"
    path.unlink(missing_ok=True)
    base = {"session_id": session, "cwd": str(work / "projects" / project), "transcript_path": str(path)}
    report(agent, base, "SessionStart")
    report(agent, base, "UserPromptSubmit", prompt=prompt)
    with path.open("a") as out:
        for entry in entries:
            out.write(json.dumps(entry) + "\n")
    report(agent, base, "Stop", last_assistant_message="Done with the first part.")
    if tool:
        report(agent, base, "UserPromptSubmit", prompt=prompt)
        report(agent, base, "PreToolUse", tool_name=tool[0], tool_input=tool[1])
