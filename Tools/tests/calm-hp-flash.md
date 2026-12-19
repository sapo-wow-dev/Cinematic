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

## Run 9 (queued, drink): the player's new fact
2026-12-19, Papyrus: it happens with high HP and mana about 50-70%, drinking or eating. No run had drunk anything.
Only Cinematic enabled also shows it (their third log), so another addon is not needed for it.

| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q11 | While drinking with full health and part mana, does the player frame hide and come back? | forever | open |
| Q12 | What do the Frame log and our ease do during a drink? | forever | open |

## Reevaluation before run 9
- Broke: every run started from a fight and watched health coming back; the player sees it while drinking, a state never tried.
- Unknown: whether it shows during a drink here; which value moves it (mana share 0.85, health link); whether eating differs from drinking.
- Covers: drink step = Q11 by 18 shots with HP and mana bars, Q12 by the ease moves, events and copy log. It can't cover his class, frFR or screen.

## Reevaluation before run 7
- Broke: every run started from a fight and watched health after the Calm Timer; the player sees it far from the Calm Timer, while drinking or eating with health often high and mana 50-70%.
- Unknown: does the frame hide and come back while drinking (Q11)? what do the Frame log and our ease do then (Q12)? does eating differ from drinking? which value moves it (mana share 0.85, health link)? does it need a mage, frFR or 1920x1080? what triggers it on his screen (Q4, Q5 still open)?
- Covers: drink step = Q11 by 18 shots with HP and mana bars, Q12 by the ease moves, events and copy log, and the 0.85 share and health link are set as his. It can't cover eating alone, his class, language or screen.

## Run 7 result (qa617, drink, level 6 mage)
DONE 1 pass, 0 errors. 18 shots opened: frame up at mana 268 and 294, fading at 331, hidden from full mana to the
end; no come-back seen. NOT the player's state: the click came 4 s before the Calm Timer ended and mana was 74%,
so after it ended mana was already over the 85% share. Q11, Q12 still open. Fix: wait for the Calm Timer to end
before asking, and ask for mana under half.

## Run 8 result (q6947, drink from 36% mana, level 7 mage)
DONE 1 pass, 0 errors. 18 shots opened. Frame up from mana 129 through 327, dimming as it reached 360, then hidden
to the end; it never came back, no dip seen. The Calm Timer ended 4 s in (the player fought to spend mana), while
mana was low: our fade ran 1 -> 0 with the game's curve over it, and the shot that by timing falls in that second
shows the frame fully up. Q11: not reproduced here (shots ~1.6 s apart, a 0.5 s dip can fall between). Q12: ease
moves 1.5 s on each drink tick; Frame log lines "fight no, calm none, curve yes, share yes". Not tried: eating,
the player's class level, frFR, 1920x1080. Stop testing here until the player sends a Frame log from a release
with the context lines.

## Run 9 by the queue (queued): a long drink on a high-level character
The user, 2026-12-19: retry on a high-level player where drinking takes longer; could be a timing issue.
Q13: during a long drink (health full, mana part), does the player frame hide and come back? forever, open.
Q14: does any plain low write to the frame's alpha end up last (not written over by the curve)? forever, open.

## Reevaluation before run 10
- Broke: the two drinks were level 6-7, a few seconds long, and watched by 18 shots about 1.6 s apart.
- Unknown: whether a long drink shows it; a dip between two shots; eating with health under full; his class,
  language and screen; what starts it on his screen.
- Covers: up to 60 s of drinking = Q13 by the shots, Q14 by a hook on every SetAlpha of the frame. It can't see a
  dip that only the game's curve draws (its value is secret) unless a shot falls in it; nor his language or screen.

## Run 9 result (q3fd5, drink, level 43 druid)
DONE 1 pass, 0 errors. 38 shots, player frame and bars of every one opened. NOT the player's state: mana was 92% at
the first shot and 94-100% in caster form until the last two (79-81%), and the druid shifted to cat form three times.
In cat form (energy) the frame came up while energy was low and hid at full energy, each time: that follows the 85%
share, not the report. No shot had the frame hidden with the resource low, apart from fades already moving.
Q13 still open. Q14: no plain write under 0.5 was ever seen left standing (plain 104, secret 3424 writes).
Test fix: the blue bar reads mana (power type 0) in any form; the prompt says no forms, click only under half.
The test cannot check "under half" itself (the game keeps the number secret).

## Run 10 result (qcd4b, drink, level 43 druid, caster form)
DONE 1 pass, 0 errors. 38 shots over 60 s, player frame and bars of every one opened. Health full. Frame up from
mana 1298 (56%) through 1956 (85%), dimming at 2116 (91%), hidden from 2276 (98%) to the end: one fade out as mana
passed the 85% share, no come-back. No plain write under 0.5 seen left standing (plain 22, secret 850).
Q13: not reproduced. Only about 6 s of this drink were under the share, so a longer stretch (start near empty) is
still untried, as are eating with health under full, his class, language and screen.

## Run 11 result (q90e6, watch, the Frame log's event lines)
DONE 9 pass, 0 errors. The panel shot: event rows fit, in order (Target dropped, Fight ended, Calm Timer started,
targeted, dropped, Calm Timer ended (30 s), then the opacity lines). 0 flashes. Ended 39 s after it started while the
line said 30 s: the sampler has the cause turning to "fall" a few seconds in, which started the timer over with no line
(what set off the "fall" is not known). Fixed after the run: a "Calm Timer restarted (...)" line, repeats kept as one
(offline whychanges section 15, both clients; not seen in game). The six calm-end shots were timed for the first end,
so they all show the frame up before the real one; the fade out itself is covered by the sampler only.

## Run 12 result (q8b35, sip, level 7 mage)
DONE 4 pass, 0 errors. Spells 430 / 433 read "Drink" / "Food" and the buffs carry those names and ids: the Frame log
shows Started and Stopped drinking and eating. Both shots opened: "Calm Timer ended early, back to full (20 s)" cut
off at the panel's edge. Fixed: event rows wrap.

## Reevaluation before run 13
- Broke: event lines were assumed to fit one row; only a short Calm Timer line had been seen in game.
- Unknown: whether a wrapped row lays out right in game (offline stand-ins have no text layout). Player flash: not
  reproduced, waiting on the player's Frame log.
- Covers: longlines makes the longest lines and reads IsTruncated, with a shot. Translations are not covered (none
  made until a release).

## Run 13 result (q1899, longlines)
DONE 1 pass, 0 errors. The three longest Calm Timer lines wrap onto two lines, none cut off; the shot opened, no
overlap. Player flash (Q13): still not reproduced; next is the player's Frame log from a release with these lines.
