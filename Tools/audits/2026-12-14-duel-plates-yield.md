# Nameplates: Duel Vision stops fighting another addon over friendly players' plates (fix card)
Fix: with friendly players' plates on for Duel Vision alone, an addon that kept switching them off had them written back on each time, without end if it came slower than 5 times in 10 seconds
Found by: the bench, looking for B58's cause (Tools/tests/cinemode-return-hitch.md Q7), 2026-12-14
Code: Effects.lua: ns.DuelPlatesRefused, ns.UpdatePlates (duels.needsPlates, aloneBody, alonePlayers); Core.lua: WriteBackCine
Clients: both
Base: a88f0af2

## Before / after
- Before: since 932d8a3c (v2.1.56) Duel Vision holds friendly players' plates and bars on itself. The write-back's limit (LOOP_MAX 5 in LOOP_TIME 10 s) stops only a quick fight, and only till CineMode next turns on.
- After: where nothing but Duel Vision wants the setting, the sixth switch-off in a session is the last: Duel Vision asks for neither setting till the next /reload. Other switch-offs, and settings something else wants too, are as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs DuelPlatesRefused needsPlates WriteBackCine LOOP_MAX`.)
- Players: one with such an addon and Emote Vision off no longer has every duel found after the sixth time, only those by plates something else has on.
- Other features: Emote Vision, a targeted friend, markers over friends: each still holds its own.
- Tests that encode it: duelplateholdmatrix, heldcvarwho, owncvarslogin.

## States (the matrix)
Duel Vision and Emote Vision on or off, the setting switched off (the plates, or their bars), the addon looking every 1, 3 or 15 seconds, over 200 s.
Test: Tools/offline/duelplateyieldmatrix.lua forever
Test: Tools/offline/duelplateyieldmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| duel-plates-yield | duel=on emote=off over=plates every=3 | often, ours | few, theirs |
| duel-plates-yield | duel=on emote=off over=plates every=15 | often, ours | few, theirs |
| duel-plates-yield | duel=on over=bars every=3 | often, ours | few, theirs |
| duel-plates-yield | duel=on over=bars every=15 | often, ours | few, theirs |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs only as another addon changes one of the two settings.
Not proven: that this is what B58's player had; in game with a real addon.
Left as it was: the same slow fight with Emote Vision on (v2.1.55 had it too).
