"""Claude Code. Its hooks run a command on lifecycle events and pass JSON on stdin."""
import html
import json
import re
import os
import shutil
import time
from pathlib import Path

NAME = "claude-code"
LABEL = "Claude"
PROCESS_NAMES = ["claude"]
BINARY = "claude"


def launch(prompt="", resume=""):
    """The command that starts a session (https://code.claude.com/docs/en/cli-reference):
    `claude "query"` opens with a first prompt, `claude --resume <id>` picks a session up again."""
    return [BINARY] + (["--resume", resume] if resume else []) + ([prompt] if prompt else [])

SETTINGS = Path.home() / ".claude" / "settings.json"
EVENTS = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "PostToolUseFailure",
          "SubagentStart", "SubagentStop",
          "PermissionRequest", "PermissionDenied", "Notification", "Stop", "StopFailure", "PreCompact", "SessionEnd"]
TOOL_EVENTS = ("PreToolUse", "PostToolUse", "PostToolUseFailure", "PermissionRequest", "PermissionDenied")
MARK = "agent emit --agent claude-code"   # how we recognise our own hook entries
ASK = "agent ask --agent claude-code"     # the one hook that waits: Allow / Deny from the desktop
ASK_SECONDS = 300
NO_DESKTOP_ANSWER = ("AskUserQuestion", "ExitPlanMode")   # these need a real answer typed in the terminal
FAILURES = {"rate_limit": "Usage limit reached", "server_error": "The model's servers had a problem",
            "authentication_failed": "Signed out: log in again", "billing_error": "Billing problem",
            "account_on_hold": "Account on hold", "max_output_tokens": "The answer got too long",
            "model_not_found": "That model is not available"}


def one_line(text, limit=160):
    text = " ".join(str(text or "").split())
    return text if len(text) <= limit else text[:limit - 1] + "…"


def describe_tool(name, tool_input):
    """A short human line for a tool call."""
    tool_input = tool_input or {}
    home = str(Path.home())
    for key in ("command", "file_path", "path", "pattern", "url", "query", "description", "prompt"):
        if tool_input.get(key):
            value = tool_input[key]
            if isinstance(value, list):
                value = " ".join(str(v) for v in value)
            return one_line(str(value).replace(home, "~"))
    return ""


def read_prompt(text):
    """What was asked, and where it came from: (words, origin, parent, parent_name).

    A Claude project thread running on this machine gets its requests wrapped
    in markup. Show the person's own words, and remember which project the
    thread belongs to: the project's coordinator is its parent."""
    text = str(text or "")
    if "<wake " not in text and "<coordinator-relay>" not in text and "<project_claude_message" not in text:
        return one_line(text), "", "", ""
    asked = re.search(r'<message[^>]*trigger="true"[^>]*>(.*?)</message>', text, re.S)
    if not asked:
        asked = re.search(r"<cited[^>]*>(.*?)</cited>", text, re.S) or re.search(r"<note>(.*?)</note>", text, re.S)
    words = html.unescape(asked.group(1)) if asked else re.sub(r"<[^>]+>", " ", text)
    project = re.search(r'<project id="(chan_\w+)"', text) or re.search(r"\(id: `(chan_\w+)`\)", text)
    named = re.search(r'Project: "([^"\n]{1,80})" \(id:', text)
    return one_line(words), "thread", project.group(1) if project else "", named.group(1) if named else ""


def translate(raw):
    name = raw.get("hook_event_name", "")
    event = {"session": raw.get("session_id", ""), "cwd": raw.get("cwd", "")}
    if not event["session"]:
        return None
    if raw.get("transcript_path"):
        event["transcript"] = raw["transcript_path"]     # only the path travels; the hub reads it when a request ends

    # A helper (subagent) inside the session: it gets its own small entry and
    # leaves the main agent's story alone.
    helper = raw.get("agent_id") or ""
    if name == "SubagentStart":
        event.update(kind="helper", helper=helper, helper_type=raw.get("agent_type") or "", helper_state="start")
        return event if helper else None
    if name == "SubagentStop":
        event.update(kind="helper", helper=helper, helper_type=raw.get("agent_type") or "", helper_state="done",
                     detail=one_line(raw.get("last_assistant_message")), transcript=raw.get("agent_transcript_path") or "")
        return event if helper else None
    if helper and name == "PreToolUse":
        event.update(kind="helper", helper=helper, helper_type=raw.get("agent_type") or "", helper_state="tool",
                     tool=raw.get("tool_name", ""), detail=describe_tool(raw.get("tool_name"), raw.get("tool_input")))
        return event
    if helper and name not in ("PermissionRequest", "Notification"):
        return None

    if name == "SessionStart":
        event.update(kind="start", detail="Session started", model=raw.get("model") or "")
    elif name == "UserPromptSubmit":
        asked, origin, parent, parent_name = read_prompt(raw.get("prompt"))
        event.update(kind="prompt", detail=asked, origin=origin, parent=parent, parent_name=parent_name)
    elif name == "PreToolUse":
        event.update(kind="tool", tool=raw.get("tool_name", ""),
                     detail=describe_tool(raw.get("tool_name"), raw.get("tool_input")))
    elif name in ("PostToolUse", "PermissionDenied"):
        event.update(kind="resume")  # back to work, e.g. after you answered a permission request
    elif name == "PostToolUseFailure":
        if raw.get("is_interrupt"):
            event.update(kind="resume")
        else:
            event.update(kind="fail", tool=raw.get("tool_name", ""), detail=one_line(raw.get("error")))
    elif name == "PermissionRequest":
        event.update(kind="needs", tool=raw.get("tool_name", ""),
                     detail=describe_tool(raw.get("tool_name"), raw.get("tool_input")))
    elif name == "Notification":
        kind = raw.get("notification_type", "")
        if kind == "idle_prompt":
            return None  # it already finished; "done" was reported by Stop
        if kind in ("permission_prompt", "elicitation_dialog", "elicitation_url_dialog", "agent_needs_input") or not kind:
            event.update(kind="needs", detail=one_line(raw.get("message")))
        else:
            return None
    elif name == "Stop":
        event.update(kind="done", detail=one_line(raw.get("last_assistant_message")) or "Finished",
                     result=str(raw.get("last_assistant_message") or "").strip()[:1500])
    elif name == "StopFailure":
        event.update(kind="error", tool=raw.get("error") or "",
                     detail=FAILURES.get(raw.get("error")) or one_line(raw.get("last_assistant_message")) or "Stopped with an error")
    elif name == "PreCompact":
        event.update(kind="tool", tool="Compact", detail="Compacting the conversation")
    elif name == "SessionEnd":
        event.update(kind="end")
    else:
        return None
    return event


# ---------- wiring the hooks ----------

def _load():
    try:
        return json.loads(SETTINGS.read_text())
    except (OSError, ValueError):
        return {}


def _without_ours(settings):
    hooks = settings.get("hooks", {})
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
    if not hooks:
        settings.pop("hooks", None)
    return settings


def _save(settings):
    SETTINGS.parent.mkdir(parents=True, exist_ok=True)
    if SETTINGS.exists():
        shutil.copy2(SETTINGS, SETTINGS.with_name(f"settings.json.bak-{time.strftime('%Y%m%d-%H%M%S')}"))
    SETTINGS.write_text(json.dumps(settings, indent=2) + "\n")


def install(cli):
    settings = _without_ours(_load())
    hooks = settings.setdefault("hooks", {})
    command = f"{cli} {MARK}"
    for event in EVENTS:
        # async: reporting to the desktop must never slow the agent down
        group = {"hooks": [{"type": "command", "command": command, "timeout": 5, "async": True}]}
        if event in TOOL_EVENTS:
            group["matcher"] = "*"
        hooks.setdefault(event, []).append(group)
    # This one is not async: it waits for Allow / Deny from the desktop, and gives up
    # (so the normal question appears in the terminal) as soon as you look at the terminal.
    hooks.setdefault("PermissionRequest", []).append(
        {"matcher": "*", "hooks": [{"type": "command", "command": f"{cli} {ASK}", "timeout": ASK_SECONDS + 30}]})
    _save(settings)
    return str(SETTINGS)


def uninstall():
    _save(_without_ours(_load()))
    return str(SETTINGS)


def answer(behavior):
    """What the waiting hook prints so the agent carries on (allow) or stops (deny)."""
    decision = {"behavior": behavior}
    if behavior == "deny":
        decision["message"] = "Denied from the desktop."
    return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": decision}}
