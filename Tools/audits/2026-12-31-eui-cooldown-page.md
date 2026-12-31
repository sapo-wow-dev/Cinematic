# Cooldown Manager page with EllesmereUI (fix card)
Fix: with EllesmereUI's cooldown manager, a bar couldn't be brought back to the rest, and Follow a row > None hid the bars in fights
Found by: v2.1.84's code audit 2026-12-31 (B348, B349)
Code: Frames.lua: SetRowLeader; Style/CooldownPage.lua: Join, ShowRow's choices; Support/EllesmereUI.lua: FOLLOW_WHILE_UNSET
Clients: both
Base: 0b7294a0

## Before / after
- Before: Own > a bar's chip wrote it EllesmereUI's ticks of now as its own, so the page still said Mixed. None on Essential Cooldowns wrote no ticks (hidden in fights, B346 again); None twice, or after following another row, went back to following. The menu didn't list EllesmereUI's row.
- After: a bar brought in has nothing saved, as the rest, and follows EllesmereUI's row. None starts from that row's ticks, rule and opacity, and stays None. The Follow a row menu lists EllesmereUI's row.

## Who relies on the old behavior
- Players: none by intent. A row's saved ticks are never overwritten by None: only the unset ones are filled in.
- Other features: UI/ShowRow.lua's SetAlways, SetWhen, SetNever, SetTicks and CopyRow call SetRowLeader(key, nil) and write the ticks themselves, before (kept: filled only where unset) or after (they win). The totem timers' row isn't in FOLLOW_WHILE_UNSET: as before.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
EllesmereUI's row (default, off, Always, a rule); None once, twice, after following the player frame, EllesmereUI's row picked again; Utility's own (ticks, Always, a rule, following) with Essential's own or not; client.
Test: Tools/offline/euicdfollowmatrix.lua forever
Test: Tools/offline/euicdfollowmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-cd-follow | does=once | * | * |
| eui-cd-follow | does=twice | * | * |
| eui-cd-follow | does=other | * | * |
| eui-cd-choices | client=forever | 4 without it | 5 with it |
| eui-cd-choices | client=retail | 4 without it | 5 with it |
| eui-cd-join | essential=unset | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only EllesmereUI cooldown manager users, on the Cooldown Manager page. Not seen in game.
