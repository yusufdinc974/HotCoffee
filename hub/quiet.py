"""Quiet hours: do not disturb between two times of day.

The shell does the switching (shell/services/Notifs.qml); this mirrors its
rule so `hotcoffee dnd` can say what is planned. Keep the two in step.
"""
import re
from datetime import datetime

DAYS = ("daily", "weekdays", "weekends")


def minutes(text):
    """'22:30' -> 1350; anything else -> None."""
    m = re.fullmatch(r"(\d{1,2}):(\d{2})", str(text or "").strip())
    if not m or int(m[1]) > 23 or int(m[2]) > 59:
        return None
    return int(m[1]) * 60 + int(m[2])


def clock(text):
    """A time typed as 22, 22:00 or 7:5 written the way settings keep it, or None."""
    text = str(text).strip()
    if re.fullmatch(r"\d{1,2}", text):
        text += ":00"
    found = minutes(text)
    return None if found is None else f"{found // 60:02d}:{found % 60:02d}"


def day_ok(days, weekday):
    """weekday as Python counts it: Monday 0 ... Sunday 6."""
    if days == "weekdays":
        return weekday < 5
    if days == "weekends":
        return weekday >= 5
    return True


def plan(notifications):
    n = notifications or {}
    return {"on": bool(n.get("plan", False)), "from": n.get("from", "22:00"),
            "to": n.get("to", "07:00"), "days": n.get("days", "daily")}


def in_plan(notifications, now=None):
    p = plan(notifications)
    if not p["on"]:
        return False
    start, end = minutes(p["from"]), minutes(p["to"])
    if start is None or end is None or start == end:
        return False
    now = now or datetime.now()
    m, d = now.hour * 60 + now.minute, now.weekday()
    if start < end:
        return start <= m < end and day_ok(p["days"], d)
    if m >= start:
        return day_ok(p["days"], d)
    if m < end:                       # after midnight: the night began yesterday
        return day_ok(p["days"], (d - 1) % 7)
    return False


def describe(notifications, now=None):
    p = plan(notifications)
    if not p["on"]:
        return "no quiet hours"
    days = {"daily": "every day", "weekdays": "Monday to Friday", "weekends": "Saturday and Sunday"}.get(p["days"], p["days"])
    where = "inside them now" if in_plan(notifications, now) else "outside them now"
    return f"quiet {p['from']} to {p['to']}, {days} ({where})"
