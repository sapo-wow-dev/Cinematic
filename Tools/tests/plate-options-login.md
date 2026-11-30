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

## Plan tree
Q1 FAIL -> fix the hold let-go (playerWins path). Q2 FAIL -> the caller line names the code to fix. Q3 FAIL -> EnsurePlateRows must not override an option the player switched off since (remember it as theirs, like GiveBackOwnCVars). All three come from the same run.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-11-29 | cvartrace untick (q6e32) | Q1, Q2, Q3 | Q4: no plate addon loaded; Q5: reload only |
| 2 | 2026-11-29 | cvartrace, on the kit now (qfdbf) | fix check: 7 PASS 0 FAIL, errors +0; A (an other addon's write leaves your unticked options off) PASS after 1bfd22f; 3 options unticked (the rest were off already) | B not judged (no Enemies row ticked here); Q4, Q5 as before |
