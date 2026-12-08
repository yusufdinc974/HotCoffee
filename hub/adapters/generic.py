"""Any agent or script. The payload is already a generic event:

    echo '{"session": "build-1", "kind": "tool", "detail": "compiling"}' | <cli> agent emit --agent generic

or, without JSON:

    <cli> agent emit --agent my-bot --session s1 --kind needs --detail "Approve deploy?"
"""
NAME = "generic"
LABEL = "Agent"
PROCESS_NAMES = []


def translate(raw):
    if not raw.get("session") or not raw.get("kind"):
        return None
    return raw
