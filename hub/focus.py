"""Focus timer (Pomodoro): rounds of work with short breaks between them and
a long break after every few rounds. Pure functions over a small state dict,
so the rules can be tested without a clock; `hotcoffee focus` keeps the
state in focus.json and does what each change means (focus mode, do not
disturb, XP and the quest's tomato count).

state = {phase: idle | work | short | long, until, length, paused (seconds
left while paused, else 0), round (work rounds in this set), ready (the
phase Start begins next), quest (id or 0), day, today_rounds, today_minutes}
"""
import time

PHASES = ("work", "short", "long")
NAMES = {"work": "Focus", "short": "Short break", "long": "Long break", "idle": "Ready"}


def clamp(value, low, high, fallback):
    try:
        return max(low, min(high, int(value)))
    except (TypeError, ValueError):
        return fallback


def config(settings):
    f = (settings or {}).get("focus", {})
    return {
        "work": clamp(f.get("work"), 1, 180, 25),
        "short": clamp(f.get("short"), 1, 60, 5),
        "long": clamp(f.get("long"), 1, 90, 15),
        "rounds": clamp(f.get("rounds"), 1, 12, 4),
        "auto_break": f.get("auto_break", True),    # a break starts by itself when a round ends
        "auto_work": f.get("auto_work", False),     # the next round starts by itself after a break
        "dnd": f.get("dnd", True),                  # do not disturb while you work
        "mode": f.get("mode", True),                # focus mode (thin bar, dimmed windows) while you work
        "sound": f.get("sound", True),
    }


def day(now):
    return time.strftime("%Y-%m-%d", time.localtime(now))


def blank(now=0):
    return {"phase": "idle", "until": 0, "length": 0, "paused": 0, "round": 0, "ready": "work",
            "quest": 0, "day": day(now), "today_rounds": 0, "today_minutes": 0}


def fresh_day(state, now):
    """A new day starts the day's count again (and the set of rounds)."""
    if state.get("day") != day(now):
        state = dict(state, day=day(now), today_rounds=0, today_minutes=0)
        if state["phase"] == "idle":
            state["round"] = 0
            state["ready"] = "work"
    return state


def start(state, cfg, now, phase=None, minutes=None, quest=None):
    state = fresh_day(dict(blank(now), **state), now)
    phase = phase or state.get("ready") or "work"
    length = int((minutes or cfg[phase]) * 60)
    state.update(phase=phase, until=now + length, length=length, paused=0)
    if quest is not None:
        state["quest"] = int(quest or 0)
    return state


def remaining(state, now):
    if state["phase"] == "idle":
        return 0
    if state.get("paused"):
        return int(state["paused"])
    return max(0, int(round(state["until"] - now)))


def pause(state, now):
    if state["phase"] == "idle" or state.get("paused"):
        return state
    return dict(state, paused=max(1, remaining(state, now)))


def resume(state, now):
    if not state.get("paused"):
        return state
    return dict(state, until=now + state["paused"], paused=0)


def add_minutes(state, now, minutes):
    if state["phase"] == "idle":
        return state
    extra = int(minutes * 60)
    if state.get("paused"):
        return dict(state, paused=state["paused"] + extra, length=state["length"] + extra)
    return dict(state, until=state["until"] + extra, length=state["length"] + extra)


def after(state, cfg):
    """The phase that follows the current one (round already counted)."""
    if state["phase"] == "work":
        return "long" if state["round"] % cfg["rounds"] == 0 else "short"
    return "work"


def finish(state, cfg, now, credit=True):
    """The current phase is over: count a work round, then begin (or get ready for) the next.
    Returns (state, finished_work) where finished_work says a round of work was earned."""
    state = fresh_day(state, now)
    done = state["phase"]
    earned = done == "work" and credit
    if earned:
        state = dict(state, round=state["round"] + 1, today_rounds=state["today_rounds"] + 1,
                     today_minutes=state["today_minutes"] + round(state["length"] / 60))
    elif done == "work":                            # skipped: no tomato, but still a break
        state = dict(state, round=state["round"] + 1)
    nxt = after(state, cfg)
    if done == "long":
        state["round"] = 0
    go = cfg["auto_break"] if done == "work" else cfg["auto_work"]
    if go:
        return start(state, cfg, now, nxt), earned
    return dict(state, phase="idle", until=0, length=0, paused=0, ready=nxt), earned


def tick(state, cfg, now):
    """Called every so often: ends the phase whose time is up. A round that ended long
    ago (the laptop was asleep or off) earns nothing and starts no break."""
    if state["phase"] != "idle" and not state.get("paused") and now >= state["until"]:
        if now - state["until"] > 600:
            return dict(stop(state, now), round=state["round"]), False
        return finish(state, cfg, now)
    return fresh_day(state, now), False


def stop(state, now):
    return dict(fresh_day(state, now), phase="idle", until=0, length=0, paused=0, ready="work", round=0)


def view(state, cfg, now):
    """What the shell shows."""
    left = remaining(state, now)
    return dict(state, left=left, name=NAMES.get(state["phase"], "Ready"), rounds=cfg["rounds"],
                running=state["phase"] != "idle" and not state.get("paused"),
                next_name=NAMES.get(state.get("ready", "work")))
