"""One adapter per agent.

An adapter turns whatever its agent reports into generic events (see
hub/store.py). To support a new agent, add a module here with:

    NAME            id used on the command line, e.g. "claude-code"
    LABEL           name shown on the desktop, e.g. "Claude"
    PROCESS_NAMES   words that identify the agent's process, e.g. ["claude"]
    translate(raw)  takes the agent's own JSON payload, returns a generic event or None
    install()       optional: wire the agent's hooks to `<cli> agent emit --agent NAME`
    uninstall()     optional: undo install()
"""
from . import claude_code, codex, generic

ADAPTERS = {module.NAME: module for module in (claude_code, codex, generic)}
