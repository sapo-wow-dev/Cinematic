# Gamepad kit

Started 2026-12-12, after a third report from one gamepad player. Most tests ran with WoW Forever's gamepad UI off,
and the offline stand-in was always keyboard and mouse, out of fights, with nothing protected, so bugs that needed the
gamepad UI reached players first.

## What's in it

| Piece | What it does | When |
|---|---|---|
| `Tools/offline/gamepadmode.lua` | The gamepad UI for any offline test: the game's temporary settings, the settings it protects, fights. Its top says how to use it. Needs `Tools/engine/api/forever-cvars.txt` (kept on this PC) | A test of anything that reads or writes a game setting |
| `Tools/offline/gamepadcvarsmatrix.lua` | Every setting Cinematic holds, gamepad UI on and off, taken and let go in and out of fights: nothing blocked, yours back. A new `ns.CVarSet` is in it by itself | After a change to Core.lua's holds, and in the release checks |
| `Tools/offline/softtargetfight.lua` | Glow on quest objects and Hide object icons, played through | The same |
| `Tools/padcheck.py` | Each file of ours that names a setting the gamepad UI lays its own value over has a line in `Tools/offline/gamepad-ledger.txt` saying what it does there. Also compares our list with the game's exported code | Every commit (pre-commit hook) |

## The causes so far

1. **The game's own value over a setting we hold.** Ask `ns.PadLays(cvar)`; use `ns.CVarSet`, which does it for you;
   to change what shows, `ns.LayPadTemp`. Known errors: `softtarget-held-in-fight`, `gamepad-laid-setting-yours-lost`.
   Covered by this kit.
2. **The game's menus, popups and Settings opened from our code** upset its gamepad code. Known errors: `gamepad-menu-*`,
   `gamepad-popup-*`, `settings-open-focus-line`. Not covered offline: the stand-in has no taint. The known errors' own
   commit checks cover the patterns we've met.
3. **Gamepad addons that replace the game's bars and chat** (Gamepad XIV, Controller Forever): `/addon-support`.
4. **Not known:** the Minimap settings page's 14 to 19 s first open (`script-limit-minimap-page`).

## Not built

An in-game gamepad run before each release: every menu, popup and settings page opened and closed with the gamepad UI
on, anything blocked listed. It's what would find cause 2.
