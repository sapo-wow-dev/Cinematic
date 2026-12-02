# Combat Text Style: PLAYER_SWING tells your swings' lines (fix card)
Fix: under My actions every line is one grey, so a spell's hit (yours or a stranger's) could take your swing's line and your swing was left out; and a line went to the oldest waiting hit, not the one in its own instant
Found by: audit 2026-12-01 (signals review), proven by run q6dce
Code: Style/CombatTextStyle.lua: MatchLine, GiveLine, OnSwing, swingMark.ToLines, ResolveDeferred, OnLine, SWING_HOLD (TakeLine), OnSwing's lineless credit, Claim (claimByCast), OnHit's miss; PLAYER_SWING wiring
Clients: both (PLAYER_SWING seen on Forever; a client without it: as before)
Base: dbc2bce^

## Before / after
- Before: a stranger's spell landing just after your swing's line took it (newest line within 0.15 s), and your swing landing later found none: left out. A line went to the oldest hit waiting (Thorns 0.13 s old took a Moonfire tick's line in its instant, q6dce 5.520).
- After: PLAYER_SWING fires for each swing of yours in the frame of that swing's line (6 of 6, q6dce). A line in a PLAYER_SWING's frame (before or after it) is a swing's: only a swing takes it. A line first goes to a hit landed in its own instant; if none, it waits till its frame ends (so a PLAYER_SWING later in the frame can claim it) and then goes to the newest hit of the last 0.15 s, else the oldest up to 1.5 s (the late-line card). Filters that color kinds apart (MSBT's): their colors decide, PLAYER_SWING not used. A swing's line is kept 1.5 s (was 1 s): run q0add, a swing landed 1.03 s after its PLAYER_SWING, its line gone, each later swing a line short (14.478 left out); fixed before commit. Misses come with no line under My actions (runs q408d: a swing's DODGE, its PLAYER_SWING with no line; q02f0 16.971: a proc's (Wound) MISS in its cast's frame). So a PLAYER_SWING whose frame ends with no line leaves a swing line of its own (only a swing or a swing's miss takes it), and a miss in the frame of a cast of yours is that ability's, yours by the cast, taking no line (q02f0: it took the swing's line and the swing landing 0.43 s later was left out). Audit finding 2 (misses steal lines) is settled this way. Also checked by Tools/offline/combattextreplay.lua: the four recorded fights replayed, every hit on your target yours.

## Who relies on the old behavior
(`python -I Tools/audit.py refs TakeLine OnLine CombatTextLines MELEE_HOLD`, read every hit.)
- Players: nothing saved.
- Other features: OnOwnHit (heals on you take lines through TakeLine: unchanged), ResolveOff and ResolveGroup read `lines` (swing lines now sit in SWING_LINES under My actions too: a weapon proc or group spell can't take a swing's line).
- Other addons: none.
- Tests that encode it: linekinds.lua (OnLine with hits in the line's instant: unchanged), combattextabilitymatrix.lua, linecolors.lua, totemhit.lua: their HEAD versions pass on the new code, both clients.

## States (the matrix)
PLAYER_SWING before or after its line in a frame or none, a spell's hit (yours or a stranger's) near a swing's line, hits waiting from earlier frames, the client.
Test: Tools/offline/combattextpairmatrix.lua forever
Test: Tools/offline/combattextpairmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| combat-text-pair | seq=strangerSpellOnSwingLine | mine=1 out=1 drawn=s | mine=1 out=1 drawn=w |
| combat-text-pair | seq=slowSwings | mine=1 out=1 drawn=w | mine=2 out=0 drawn=w,w |
| combat-text-pair | seq=procMissThenSwing | mine=1 out=1 drawn=s | mine=2 out=0 drawn=s,w |
| combat-text-pair | seq=swingDodgedNoLine | mine=0 out=1 drawn=none | mine=1 out=0 drawn=w |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: a line no hit of its instant took is decided one frame later (the frame loop resolves it first, so no hit is dropped meanwhile: pinned spellLateHitch, burstAfterHitch, strangerThenYoursHitch unchanged). A PLAYER_SWING with no line leaves a swing line for 1.5 s: a stranger's swing on your target in that time, with your own swing's result never showing, could take it. A stranger's miss in the exact frame of a cast of yours shows as your ability's miss (pinned the safe side: strangerMissNoCast, strangerDodge left out). A swing whose PLAYER_SWING never came (a client or form without it) takes lines as before. Not proven offline: off-hand and ranged swings (swingType 1, 2), a hunter's Auto Shot.
