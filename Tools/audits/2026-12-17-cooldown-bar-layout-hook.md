# Cooldown bars: each bar's Layout hook places its own bar (fix card)
Fix: a target change lays the Essential, Utility and tracked buffs bars out one after another in a frame, and each of the three Layout hooks ran Close the gaps over all three bars: 9 bar walks, 0.4 to 1.3 ms a hook (the worst frames of a 30 s recording, 2026-12-17). Perf only: for anyone with Close the gaps on.
Found by: /perf 2026-12-17 (forever recording 13:01; Tools/perf/ledger.md)
Code: Frames.lua: LaidOutFn/HookBars (the hook, one per bar), ns.CenterCooldownIcons(only), Collect (shownIn.barOf), EachCooldownIcon(visit, all, onlyBar).
Clients: both (the code is shared; the bars exist on retail and Forever)
Base: 5fed90e9

## Before / after
- Before: any bar's Layout took every bar's icons and placed all three bars again, then put back or dropped the goals of icons that no bar kept.
- After: a bar's Layout takes that bar's icons only, places that bar, and puts back or drops only that bar's icons. The full pass is unchanged for everything else (the ready pass each second at rest, a buff icon shown, the Close the gaps switch, Edit Mode). Three hooks in a frame do 3 bar walks, not 9.
- Player-visible: nothing in the states the game produces (an icon leaves a bar only inside that bar's own Layout). Pinned below: the cells where one bar changes and ANOTHER bar's Layout fires now leave the changed bar as it was until its own Layout or the next ready pass.

## Who relies on the old behavior
(`python -I Tools/audit.py refs CenterCooldownIcons EachCooldownIcon`)
- Players: anyone with Close the gaps on (Essential and Utility bars: on by default; tracked buffs). The full pass still runs at every ready pass (Frames.lua UpdateReadyOnly, each second at rest and when a target changed), so a bar never waits longer than that.
- Other features: UpdateReadyOnly (calls the full pass), the buff icons' OnShow hook (full pass, unchanged), ns.UncenterCooldownIcons, ns.SlideCooldownIcons (read the same goals), ns.ReportCenteredIcons (reads `hooked`, unchanged).
- Other addons: none in Support/ (EllesmereUI's cooldown manager is handled by ns.FeatureYieldedTo before any placing, unchanged).
- Tests that encode it: Tools/offline/cooldowngrid.lua (the ready loops: places and alphas the same every tick, old vs new), centerbar.lua, cdmmissing.lua; Dev/CdmGridTest.lua, Dev/CdmBothTest.lua (in game; they call EachCooldownIcon with two arguments, unchanged).

## States (the matrix)
Which bar's Layout fires (Essential, Utility, tracked buffs, or all three in turn) x what changed since the last full pass (nothing, an icon left the Utility bar, an icon left the Essential bar). 12 cells. Both clients run the same code, so the matrix runs on the retail stand-in.
Test: Tools/offline/cdmbarlayoutmatrix.lua

## Meant to change
Only the cells where the bar that changed is not the bar whose Layout fired. The game runs a bar's own Layout whenever an icon leaves it (RefreshLayout), so these cells are unreachable in play; if one is reached the bar is placed by the next ready pass.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| cdm-bar-layout-hook | fire=essential change=utility-drop | E:20,140,60,100 U:20,100,60 B:0,40,80,120 | E:20,140,60,100 U:20,140,100 B:0,40,80,120 |
| cdm-bar-layout-hook | fire=buffs change=utility-drop | E:20,140,60,100 U:20,100,60 B:0,40,80,120 | E:20,140,60,100 U:20,140,100 B:0,40,80,120 |
| cdm-bar-layout-hook | fire=utility change=essential-drop | E:20,100,60 U:20,140,60,100 B:0,40,80,120 | E:20,140,100 U:20,140,60,100 B:0,40,80,120 |
| cdm-bar-layout-hook | fire=buffs change=essential-drop | E:20,100,60 U:20,140,60,100 B:0,40,80,120 | E:20,140,100 U:20,140,60,100 B:0,40,80,120 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low to medium: a player with Close the gaps on sees the same places in every state the game produces; the full pass at each ready pass (a second at rest, every target change) covers anything a bar's own Layout missed. Not proven offline: the real Layout call order among the three viewers, EllesmereUI's manager (yielded to before placing), and the game's real cost (Dev/PerfTest.lua step cdmlayouts, `/cine debug perf`, in game: old a full pass per hook against new, same icon places, at least 30% cheaper).
