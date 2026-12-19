# Player health after the Calm Timer: test ledger
Goal: no half-second hidden-then-back of the player frame's health after the Calm Timer (a player's report, 2026-12-18, CineMode on).
Code: Frames.lua (ApplyAlpha, DrawSecretCurve, the pass), Dev/CalmHpTest.lua (`/cine debug calmhp`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the frame go hidden and come back after the Calm Timer, hurt (Life Tap)? | forever | no flash seen; alpha secret all along, so not readable | q9c32/qf263 (qf263: 5698 frames) |
| Q2 | ...at full health? | forever | no: faded out in 1.4 s, then only the game's curve (draws 0), plain-0 writes 4-5, none up again; shots show it hidden | q532e, q93ba |
| Q3 | Does the frame's alpha read plain once our fade ran? | forever | no, secret always (rule forever.alpha.secret-sticks) | q532e |
| Q4 | Why did the fade start 3.4 s after the Calm Timer's early end in q93ba (it started at once in q532e)? | forever | open, not looked into | q93ba |
| Q5 | The user's case: health state, class, other addons | forever | open: asked, not answered | |

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 q9c32 | 2026-12-18 | calmhp | nothing: pre-wait sat 3 min, skipped (test's fault) | all |
| 2 qf263 | 2026-12-18 | calmhp | Q1 | Q2: the test never hurt-free |
| 3 q532e | 2026-12-18 | calmhp | Q2, Q3 (false FAIL on a plain-0 read: test's fault, fixed) | Q5 |
| 4 q93ba | 2026-12-18 | calmhp | Q2 again, Q4 raised | Q5 |
| 5 q7130 | 2026-12-18 | calmhp, LOW health (the player's case: killing mobs) | Q6: no dip. Six shots 1.5 s before to 6.6 s after the end: portrait and bars fully up in all (679-709 / 1253); 4206 frames, the last write at every sample was the curve's secret one. FAIL was the test's (counted plain writes the curve overwrote in the same call, 37); fixed to count samples whose last write is plain part-way. Not re-run | Q5 (player's class/addons/settings), Q4 |
Note: the Why window and its Frame log were open during q7130 and show in every shot; the plain-0 write every ~0.5 s while faded (+31.3 .. +37.9) is ApplyAlpha writing 0 then DrawSecretCurve in the same call (Frames.lua:560, :2878): nothing draws between them in the game's own client.

## Run 6 (qbba8, regen, the player's settings, Low health)
- Frame faded out at the Calm Timer's end (5 s) and stayed hidden; no errors.
- The ease (our fade of the game's curve) restarted on every UNIT_HEALTH tick: 7 moves, 6 pairs ~0.5 s apart (the half second the player describes?). Alpha reads secret: NOT proven visible.
- Q7: the regen step FAILs on moves, not on anything seen. Q8 (open): does it show on screen? Run 7 (qb92d) takes up to 12 shots, labelled ease moving/still, plus a test-owned HP bar at the top of the screen (fed the secret health) so HP is in every shot (the user, 2026-12-18).
- Player's second log (papyrus 2.txt): no player-frame lines; still unexplained. Q4 (3.4 s fade delay, q93ba) still open.

## Run 8 (queued, regen): the Frame log with context (UI/WhyChanges.lua, built 2026-12-18)
- Why: the player's Frame log showed only that Cinematic wrote to his frame, with no fight/Calm Timer state and the 1 s merge hiding a half-second dip. The build puts the fight flag, Calm Timer (cause, seconds), our fade / target / curve / ease / share on each line (start -> end) and the burst timing (writes, bursts, longest gap, last write secret) in Copy log and the row tooltip. This only gives data; it is NOT a fix and the player's flash cause is NOT known.
- The step opens the Frame log on the player frame at the watch start (`ns.ShowChanges`), logs `ns.WhyCopyText()` ("copy log:" lines), and checks (a) each line's fight/calm start and end agree with the sampler's own history within 0.15 s, (b) each rise of the sampler's fade to 1.00 has a plain 100% line within 0.5 s (said, not failed, when there is no rise).
- Q9: is the Frame log's context TRUE (agrees with the sampler)? Q10: what do the lines say around the ease moves (writes, bursts, gaps)? Offline: Tools/offline/whychanges.lua checks 14 (forever and retail).

- q3297 (Forever, regen, 5/0/0, errors +0): Q9 YES: 11 Frame log lines with a context, 0 disagree with the sampler's fight/calm history; the plain 100% line appeared where the sampler's fade rose to 1.00 (during the fight, -6.2 s). Q10: after the Calm Timer the log shows 9 "set its opacity" lines ~2 s apart, each "2 writes, last write secret", fade 0.00, curve yes, ease 0 or 1 (the 1.5 s moves, 5 pairs ~0.5 s apart); the 58-write burst at the Calm Timer end had 2 bursts, longest gap 0.37 s. 12 shots opened: player frame hidden in all, HP bar and panel drawn. No flash seen (0). The player's flash cause is still NOT known; the log just carries the data now.
