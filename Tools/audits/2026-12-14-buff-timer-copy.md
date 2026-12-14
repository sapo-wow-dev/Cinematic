# Buffs: a copied buff timer says its own buff's time (fix card)
Fix: with Just the new one and Close the gaps, a new buff's icon showed another buff's time (Rejuvenation with 82 m) for up to 5 seconds, or its own timer ran behind
Found by: player case (the author, 2026-12-14)
Code: Frames.lua: ns.MirrorBuffs (Copy, TimeFromEnd, FollowTimer)
Clients: both
Base: ddaf26ee

## Before / after
- Before: the copy took the game's timer text when the aura changed. The game sets an icon's picture and end time at once but its text only on the icon's next update, so a buff that took over an icon (the one a buff before it left) showed the last buff's time. The copy was then only refreshed when the frames pass woke up, up to 5 s later.
- After: a buff new to an icon gets its time worked out from its end time; from then on the copy follows the game's own text every frame (so another addon's timer format is kept).

## Who relies on the old behavior
- Players: nobody wants a wrong time. The copies' look, place, color and format are as before.
- Other features: ns.MirrorBuffs' callers (ShowOnlyNewBuffs); the Shoulder Cam's self-frame copies have their own code.
- Other addons: none (the game's buff icons are only read).
- Tests that encode it: fightbuffs, bufffadesecret, framesdirty: all pass unchanged.

## States (the matrix)
Update order of the frame (6 orders: the pass, the copies' holder, the icons) x the pass's delay (0-3 frames) x what changed (a buff takes an icon, one leaves, a refresh, a rate of 2, an addon's own format, a fight with secret times) x client.
Test: Tools/offline/bufftimercopy.lua forever
Test: Tools/offline/bufftimercopy.lua retail
A check per drawn frame (52,735) rolled up into cells; the old code fails 43 of its 55 cells on Forever (the buff taking an icon, a refresh lagging a few frames, an addon's format, a fight's secret times, text set every pass).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bufftimer | case=takes-icon | wrong | ok |
| bufftimer | case=refresh | wrong | ok |
| bufftimer | case=own-format | wrong | ok |
| bufftimer | case=secret-fight | wrong | ok |
| bufftimer | case=cost | wrong | ok |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players see the right time instead of a wrong one; the text is set about once a second. Pinned: every update order, both clients, secret times in a fight, another addon's format. In game (q5537, Forever, Thorns): 369 looks, none wrong. Not seen in game: the stale moment itself (offline only).
