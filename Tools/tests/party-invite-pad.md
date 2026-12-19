# Controller freeze on the party menu: test ledger
Goal: find why a v2.1.66 player (2026-12-19, Forever, gamepad UI, Controller Forever 3.9.75) freezes opening a player's menu to invite, with SetPreferredGamepadInteractTarget forbidden and blamed on Cinematic (B68)
Code: Dev/PadPartyTest.lua (/cine debug padparty); Support/ControllerForever.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Which controller value turns an addon's first, whose, after which game call, with Controller Forever and their settings? | forever | open: not reproduced in runs 2, 3 | run 1 |
| Q2 | Is it already so after a login, or only after play (walk/zoom, unit menu, spellbook, map)? | forever | open: not reproduced in runs 2, 3 | run 1 steps 2, 3 |
| Q3 | Does Controller Forever's own taint record name it? | forever | open: not reproduced in runs 2, 3 | run 1 |

Known before: the block means the gamepad binding state is an addon's (rules
forever.gamepad.staticpopup-from-addon-taints-bindings, menuutil-from-addon-taints-bindings,
quest-details-secure-click; our popups and menus were moved off those paths in v2.1.42/43).
Their first block: closing the spellbook, after nothing logged but the walk camera and zoom keys.

## Plan tree
Q1 names a call of ours -> fix that call; rerun this test. Names Controller Forever's write on a hook of
ours running -> read that hook pair. Nothing turns -> not reproduced: ask the player for
ControllerForeverDB.taintOriginLog (their SavedVariables), and try their CF settings.

Not covered: an invite popup from another player (needs a second player); their CF settings and Edit
Mode layouts; their other 30 addons.

## Reevaluation before run 4
- Broke: runs 1-3 tested windows around the report, not the report itself: nobody was invited or inspected.
- Unknown: does inspecting then inviting another player turn a controller value an addon's? Does the block show at the next radial menu? Is it their Controller Forever setup or another addon?
- Covers: inspect, invite, radial after it answer the first two in one step; their setup can't be answered without them.

## Reevaluation before run 7
- Broke: no run required the menu to carry our own Emote rows (only another player's has them), and runs 4-6 asked for a real invite that was never done.
- Unknown: does opening and moving through another player's menu with our Emote rows turn a controller value an addon's? Does it block at the next radial menu? Is the invite itself needed?
- Covers: the menu with our rows, then the radial, answers the first two; the invite only matters if nothing turns.

## Lead for run 7 (the user's guess)
Our Emote rows are added into the game's player menu with the gamepad UI on (Visions/EmoteVision.lua
AddSection; emoteVision is on in their settings). Only another player's menu gets them; no run is known to
have had one. Known rule: menu calls from an addon taint the gamepad bindings.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (qb24c) | 2026-12-19 | padparty | Q2 half: after a login with Controller Forever and their settings, no gamepad slot is an addon's; its taint record is empty | Q1, Q2 after play, Q3: Done was clicked 2 sec after the ask, no action done. Now each action is watched for |
| 2 (q5ee9) | 2026-12-19 | padparty | radial, spellbook, map, player menu after a login: nothing blocked, no slot an addon's | Q1-Q3 with the walk camera: it never ran (camera none). Run 3 requires it first, adds settings |
| 3 (q3700) | 2026-12-19 | padparty | walk camera with zoom keys, then radial, player menu, map, spellbook, settings: nothing blocked, no slot an addon's, CF's record empty | Not reproduced. Open: their CF settings and Edit Mode layouts, other addons, a real invite popup |
| 4 (qba8f) | 2026-12-19 | padparty | nothing: Done anyway clicked 1 sec after the ask | Inspect and invite still untried; the two new /cine log lines (Diagnostics.lua) unchecked in game |
| 5 (q14c2) | 2026-12-19 | padparty | nothing: Done anyway clicked 4 sec after the ask | the same as run 4. A Lua error at Conflicts.lua:565 (another session has it) |
| (14:45, and q6293) | 2026-12-19 | padparty | REPRODUCED with our Emote rows on another player menu: blocked at the menu open, focus.focusedFrame then bindings.currentCoreBindingActive turned CinematicDev, SetPreferredGamepadInteractTarget forbidden | the user chose to remove the menu section; the next run (q47c3) checks it is clean |

Closed 2026-12-19: the user confirmed by hand that it works with the menu section removed. The clean run (q47c3) was set aside before it finished, so no log shows it.
