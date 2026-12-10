# Minimap sweep: the quest widths built ahead only while the sweep is on, and whole after a first ask (fix card)
Fix: after login a dot's first ask found the quest widths partly built and nothing went on till the next quest or group event (dots not matched meanwhile, 3163c4d6); after one ask the build ahead ran on every quest, group and zone event even with the sweep off
Found by: audit 2026-12-09 (checkup, UI/NodeSweep.lua:2623 and :2686)
Code: UI/NodeSweep.lua: cursor.QuestWidths, WarmStep, WarmQuestWidths (SweepWanted)
Clients: both
Base: 2fabe168

## Before / after
- Before: the first dot asked after login measured 3 texts and stopped; the rest waited for an event. With Nearby Dots or the Minimap page off after one ask, every quest/group/zone event still measured the quest texts (a tooltip drawn each, ~0.4 ms).
- After: a partial build goes on by itself a second later, a few texts a frame, out of fights. Nothing is built ahead while the sweep's settings are off.

## Who relies on the old behavior
(`python -I Tools/audit.py refs WarmQuestWidths QuestWidths DotQuestWidthsNow minimapNodesByCursor`.)
- Players: none saved.
- Other features: the sweep's quest dots only (cursor.QuestDot); /cine debug dotname reads them whole (DotQuestWidths, ungated).
- Other addons: none.
- Tests that encode it: Tools/offline/dotquest.lua (its build-ahead checks ran with UI Manager off, a new install's: setup changed, below).

## States (the matrix)
The sweep's settings on or off x a dot's ask, or the log changing.
Test: Tools/offline/questwarmmatrix.lua forever
Test: Tools/offline/questwarmmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| quest-warm-gates | sweep=on then=ask | 3 measured | 8 measured |
| quest-warm-gates | sweep=off then=event | 8 measured | 0 measured |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/dotquest.lua | its setup (every build-ahead check) | the sweep's settings as a new install (UI Manager off) | UI Manager, Minimap page and Nearby Dots on; outcomes unchanged, 41 PASS | "Yes, OK the setup change" (the user, 2026-12-10) |

## Risk
low: the settings read is a few table looks per event. The build ahead after an ask is the same few-a-frame build as after an event. Not proven in game.
