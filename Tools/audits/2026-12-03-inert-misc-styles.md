# Style pages: on but the game's costs nothing (fix card)
Fix: tooltip, quest tracker, Interface Recolor, damage meter, XP bar, swing timer, dividers, minimap and Studio list still hooked, heard events, ticked or walked frames with every look the game's
Found by: audit 2026-12-03 (Tools/inert-plan.md, the user's rule)
Code: Style/TooltipStyle.lua, QuestTrackerStyle.lua, InterfaceRecolor.lua, DamageMeterStyle.lua, XpBarStyle.lua, SwingTimerStyle.lua, ActionBarStyle.lua (SetDividers), MinimapStyle.lua (PEW), Studio/Controls.lua (list)
Clients: both (swing: forever)
Base: HEAD (7d4356bf)

## Before / after
- Before: with the page on and theme "game" (or tooltip/minimap at the game's look) each page still hooked, heard its events, walked its frames each refresh; the meter ticked each second; the Studio list heard every mouse click while closed.
- After: no hook, event, ticker or walk until a look isn't the game's; a look turned back puts back once and stops. Looks of ours unchanged; fewer repeat walks in the changed state.

## Who relies on the old behavior
- Players: none see a change at the game's look (the tooltip bar's default 8 is the game's height, GameTooltip.xml).
- Other features: InterfaceRecolor's pass no longer refreshes Raid/XP/DM/Swing with no theme set (each refreshes itself).
- Other addons: none found.
- Tests that encode it: stylehooksrestmatrix what=tooltip page=on (work=3).

## States (the matrix)
what (tooltip, tracker, recolor, meter, xp, swing, dividers, minimap) x state off / game / changed / back, client; Studio list never / open / closed.
Test: Tools/offline/inertmiscstylematrix.lua forever
Test: Tools/offline/inertmiscstylematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| inert-misc-styles | what=tooltip state=off | * | * |
| inert-misc-styles | what=tooltip state=game | * | * |
| inert-misc-styles | what=tooltip state=back | * | * |
| inert-misc-styles | what=tracker state=off | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=tracker state=game | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=recolor state=off | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=recolor state=game | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=meter state=off | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=meter state=game | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=xp state=off | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=xp state=game | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | client=forever what=swing state=off | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | client=forever what=swing state=game | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=tracker state=back | * | hooks=some events=0 tickers=0 work=0 |
| inert-misc-styles | what=recolor state=back | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=recolor state=changed | * | hooks=none events=2 tickers=0 work=12 |
| inert-misc-styles | what=meter state=back | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | what=meter state=changed | * | hooks=none events=2 tickers=1 work=9 |
| inert-misc-styles | what=xp state=back | * | hooks=some events=0 tickers=0 work=0 |
| inert-misc-styles | what=xp state=changed | * | hooks=some events=6 tickers=0 work=3 |
| inert-misc-styles | client=forever what=swing state=back | * | hooks=none events=0 tickers=0 work=0 |
| inert-misc-styles | client=forever what=swing state=changed | * | hooks=none events=1 tickers=0 work=3 |
| inert-misc-styles | what=dividers state=off | * | hooks=none work=0 |
| inert-misc-styles | what=dividers state=game | * | hooks=none work=0 |
| inert-misc-styles | what=dividers state=back | * | hooks=some work=0 |
| inert-misc-styles | what=minimap state=off | * | hooks=none work=0 |
| inert-misc-styles | what=minimap state=game | * | hooks=none work=0 |
| inert-misc-styles | what=minimap state=back | * | hooks=none work=0 |
| studio-list-clicks | list=closed | * | clicks=none |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/stylehooksrestmatrix.lua | what=tooltip page=on | work=3 | work=0 (the game's look isn't dressed) | the user, 2026-12-03 |

## Risk
low-medium: each page now hooks only once a look is ours; a setting changed without ns.BumpSettings() stays unseen until the next bump or settings open. Real frames (meter pool, tracker rebuilds) are in-game only.
