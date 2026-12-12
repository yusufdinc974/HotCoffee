"""Codex CLI. Its hooks use the same shape as Claude Code's: a command per
lifecycle event, with JSON on stdin. They live in ~/.codex/hooks.json, and
Codex asks you to trust new hooks once (run /hooks inside Codex)."""
import json
import os
import shutil
import time
from pathlib import Path

from .claude_code import answer, describe_tool, one_line   # Codex takes the same Allow / Deny reply

NAME = "codex"
LABEL = "Codex"
PROCESS_NAMES = ["codex"]
BINARY = "codex"


def launch(prompt="", resume=""):
    """`codex [PROMPT]` opens with a first prompt, `codex resume <SESSION_ID>` picks a session up again."""
    return [BINARY] + (["resume", resume] if resume else []) + ([prompt] if prompt else [])

HOOKS = Path(os.environ.get("CODEX_HOME", Path.home() / ".codex")) / "hooks.json"
EVENTS = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PermissionRequest",
          "Stop", "Interrupt", "PreCompact", "SessionEnd"]
TOOL_EVENTS = ("PreToolUse", "PostToolUse", "PermissionRequest")
MARK = "agent emit --agent codex"
ASK = "agent ask --agent codex"     # the one hook that waits: Allow / Deny from the desktop
ASK_SECONDS = 300


def translate(raw):
    name = raw.get("hook_event_name", "")
    event = {"session": raw.get("session_id", ""), "cwd": raw.get("cwd", ""), "model": raw.get("model") or ""}
    if not event["session"]:
        return None
    if raw.get("transcript_path"):
        event["transcript"] = raw["transcript_path"]     # Codex's session file; the hub reads its token totals when a request ends
    tool = raw.get("tool_name", "")
    tool_input = raw.get("tool_input") or {}

    if name == "SessionStart":
        event.update(kind="start", detail="Session started")
    elif name == "UserPromptSubmit":
        event.update(kind="prompt", detail=one_line(raw.get("prompt")))
    elif name == "PreToolUse":
        event.update(kind="tool", tool=tool, detail=describe_tool(tool, tool_input))
    elif name == "PostToolUse":
        event.update(kind="resume")
    elif name == "PermissionRequest":
        event.update(kind="needs", tool=tool, detail=describe_tool(tool, tool_input))
    elif name == "Stop":
        event.update(kind="done", detail=one_line(raw.get("last_assistant_message")) or "Finished",
                     result=str(raw.get("last_assistant_message") or "").strip()[:1500])
    elif name == "Interrupt":
        event.update(kind="done", detail="Interrupted")
    elif name == "PreCompact":
        event.update(kind="tool", tool="Compact", detail="Compacting the conversation")
    elif name == "SessionEnd":
        event.update(kind="end")
    else:
        return None
    return event


def _load():
    try:
        return json.loads(HOOKS.read_text())
    except (OSError, ValueError):
        return {}


def _without_ours(config):
    hooks = config.get("hooks", {})
    for event in list(hooks):
        groups = []
        for group in hooks[event]:
            kept = [h for h in group.get("hooks", []) if MARK not in h.get("command", "") and ASK not in h.get("command", "")]
            if kept:
                groups.append({**group, "hooks": kept})
        if groups:
            hooks[event] = groups
        else:
            del hooks[event]
    return config


def _save(config):
    HOOKS.parent.mkdir(parents=True, exist_ok=True)
    if HOOKS.exists():
        shutil.copy2(HOOKS, HOOKS.with_name(f"hooks.json.bak-{time.strftime('%Y%m%d-%H%M%S')}"))
    HOOKS.write_text(json.dumps(config, indent=2) + "\n")


def install(cli):
    config = _without_ours(_load())
    hooks = config.setdefault("hooks", {})
    command = f"{cli} {MARK}"
    for event in EVENTS:
        group = {"hooks": [{"type": "command", "command": command, "timeout": 3}]}
        if event in TOOL_EVENTS:
            group["matcher"] = "*"
        hooks.setdefault(event, []).append(group)
    hooks.setdefault("PermissionRequest", []).append(
        {"matcher": "*", "hooks": [{"type": "command", "command": f"{cli} {ASK}", "timeout": ASK_SECONDS + 30}]})
    _save(config)
    return f"{HOOKS} (open Codex and run /hooks once to trust them)"


def uninstall():
    _save(_without_ours(_load()))
    return str(HOOKS)
