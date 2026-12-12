# HotCoffee: rules for working on this repo

## Everything works from the keyboard (standing requirement)

The owner wants to use HotCoffee without touching the mouse. Every window,
panel, list, button, switch and picker must be reachable and usable from the
keyboard alone:

- Tab / Shift + Tab move between controls; the focused one shows a clear
  outline (the retro focus ring); Enter or Space presses it.
- Arrow keys move inside lists, grids and filmstrips; Enter uses the item.
- Windows with tabs switch them with Ctrl + Tab / Ctrl + Shift + Tab (and
  Ctrl + PgUp / PgDn); Esc closes or goes back one step.
- Every window or overlay takes keyboard focus as it opens, so keys work at once.
- A new feature is not done until it is usable this way; check it in the
  nested preview by driving it with keys only.

## Other rules

- Retro look: flat fills, ink outlines, hard shadows, no rounding.
- Never `pkill -f`; never switch the lock screen on for the owner.
- Tests use HOTCOFFEE_HOME / XDG sandbox folders, never the real ~/.claude or ~/.codex.
- After changing hypr/modules/binds.lua, regenerate the README key tables
  (`hotcoffee keys --markdown`); tests/test_keys.py fails otherwise.
