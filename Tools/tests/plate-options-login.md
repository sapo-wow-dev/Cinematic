# Plate options at login: test ledger
Goal: a game Nameplates option the player unticks stays off after logging back in (support case 2026-11-29)
Code: Effects.lua (SetOwnValue, GiveBackOwnCVars, login rewrite, EnsurePlateRows, FORCED_PLATE_CVARS), Core.lua (held CVars), AddonSupport.lua:671, Support/Plater.lua:95
Test: /cine debug cvartrace untick (Dev/CVarTraceTest.lua)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Unticked while CineMode holds plates on: does it stay off once CineMode lets go? | forever | YES, all 4 stay off | run 1 pre lines |
| Q2 | Does anything switch an unticked option back on across a reload (no plate addons)? | forever | NO, all 4 stay off; only UnitNameInteractiveNPC rewritten (ours, by design) | run 1 |
| Q3 | Does an other plate addon's write (EnsurePlateRows) switch unticked options back on? | forever | YES: Enemies, FriendlyNPCs, FriendlyPlayers back to 1 (rows ticked) | run 1 FAIL line |
| Q4 | Do EllesmereUINameplates / Platynator write plate settings at login? | forever | open: neither loaded in run 1 | needs a run with one on |
| Q5 | A real logout to character select (not a reload) | forever | open: run 1 used a reload | |
| Q6 | The game's "all nameplates" key, once, in CineMode with both plate settings held: both off, staying off? (support 2026-12-12, player log v2.1.53: enemy then friendly players' plates 1 -> 0 in one second) | forever | YES, both 0 in the same second and still off 5 s later; the game says "All Nameplates Turned Off" on screen | q47e9, rule forever.binding.all-nameplates |
| Q7 | Does the log name the key for both, enemy plates first (a6b02da6)? | forever | YES: by "ALLNAMEPLATES":12 and :13 (a key binding, /run or other code run as text) | q47e9 |
| Q8 | Do friendly players' plates, and so their names, go with it, the game's own names staying off? | forever | Plates: YES with the setting off (friendplates q4f92, a friendly target cleared). In q47e9 no player was near, so not seen after the key itself, nor in a group | q4f92 |
| Q9 | A later change with the hold gone: no log line? | forever | NONE for either (a known gap) | q47e9 |
| Q10 | What brings them back: CineMode off and on? | forever | Enemy plates YES, friendly players' NO (the Group members or Friends rows keep their hold on out of CineMode, so it's never taken again). Alone, with the Friends rows ticked; a real group offline only | q47e9, platekeykit.lua |

## Plan tree
Q1 FAIL -> fix the hold let-go (playerWins path). Q2 FAIL -> the caller line names the code to fix. Q3 FAIL -> EnsurePlateRows must not override an option the player switched off since (remember it as theirs, like GiveBackOwnCVars). All three come from the same run. Q6 no -> the key isn't what the player's log shows: next reason is another addon. Q6 yes -> it fits, not proof it was pressed; only a log from a build with a6b02da6 names the writer. Q7 no -> fix WhoWroteCVar from the line it gave. Q9/Q10 as offline -> two gaps to put to the user (log later changes; the friendly players' hold never taken again).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-11-29 | cvartrace untick (q6e32) | Q1, Q2, Q3 | Q4: no plate addon loaded; Q5: reload only |
| 2 | 2026-11-29 | cvartrace, on the kit now (qfdbf) | fix check: 7 PASS 0 FAIL, errors +0; A (an other addon's write leaves your unticked options off) PASS after 1bfd22f; 3 options unticked (the rest were off already) | B not judged (no Enemies row ticked here); Q4, Q5 as before |
| 3 | 2026-12-12 | cvartrace 6 (q47e9): 8 PASS, 0 FAIL, 1 SKIP, errors +0 | Q6, Q7, Q9, Q10 | Q8 after the key: no friendly player near (empty beach); the plate half is proven by q4f92 |
