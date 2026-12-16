# Polestar support (Support/Polestar.lua, Dev/PolestarSupportTest.lua)

Kit test: the addon kit, `addonkit Polestar` (Forever only). Own test: /cine debug polestar (not run yet).

## Open questions
- Q1: do the guide, arrow, target list and buttons hide, stay hidden and come back by their rows? Q2: which frames on screen are NOT COVERED? Q3: does Polestar's own opacity / idle fade undo ours (own test, not run)?
- Q4: why do PlayerFrame / PlayerBottomManagedFrameContainer alpha read "secret" in the baseline stage and 1 with Polestar loaded (the same swing on PetFrame, TotemFrame, AlternatePowerBar)?

## Runs
- q1960 (Forever, 10/1/20): Q1 yes for the guide, arrow, target list (the item, hearth, target, rare, bag buttons weren't shown: "comes back" can't tell); launcher and travel button not made. Q2: one, the XP-bar mark (a child under the game's XP bar). Fixed: left alone in Support/Polestar.lua.
- q78ca (Forever, 11/0/20): launcher made (the recipe turns ui.launcher on), 28 pass / 0 fail / 7 can't tell, 0 errors. Q2 closed. Diff: 3 FAIL, PlayerFrame alpha secret then, 1 now.
- q2a99 (Forever, 11/0/20): same rows result; the same 3 FAILs, the same swing on Pet/Totem/AlternatePower. The state line has no health or power, so it can't say why. Precedent: Tools/tests/addon-clash.md q0df4 says PlayerFrame's alpha reads secret from a health curve (not checked against this run).

- q219b (Forever, 11/0/20): rows the same (28/0/7). The new state line: health secret/432 and power secret/405 in BOTH stages, so it cannot say whether the character's health differed: current health reads secret. The 3 PlayerFrame FAILs repeat (3 runs of 3). Q4 still open; next discriminator not built: the same kit for an addon that doesn't touch the player frame, to see if the swing is the kit's or Polestar's.

## Reevaluation before run 4
- Broke: the state line didn't say the character's health and power, so runs 2 and 3 could not tell a Polestar change from a character state change. The same FAILs repeated, so rerunning without more data settles nothing.
- Unknown: Q4 whether health or power differ between the baseline stage and the Polestar stage (and so whether Polestar changes anything on PlayerFrame); Q3 and the 7 "can't tell" rows (buttons not on screen, travel button) stay open and are not this run's.
- Covers: the state line (Dev/TestKit.lua, now logs health and power per step and in the context line) answers Q4 from run 4's log: stage 1 vs stage 2 lines. It does not answer Q3 (needs Dev/PolestarSupportTest.lua's own test) or the buttons (need an item / target / rare on the step).

- qe7e8 (Questie as the comparison, Forever, 14/1/20): Q4a answered, with the swing reversed: Questie's diff shows the same 3 FAILs the other way round (PlayerFrame alpha 1 at the baseline, secret now). So the PlayerFrame alpha flips between kit stages for an addon that doesn't touch it: the kit stages or the character's state, not Polestar. Not known: which of the two. The one Questie FAIL was its ready step: "no quest tracked (is your quest log empty?)": the character had no quest in the log, so its tracker rows never ran (setup, not the support). Requeued at the user's request ("requee that questie test part").

- qe067 (Questie again, Forever, 14/0/20): 0 FAIL, no PlayerFrame swing, tracker rows 10 pass. So the swing is not fixed to a stage or an addon: Polestar 3 runs secret-then-1, Questie once 1-then-secret, Questie again none. It varies from run to run. Not known what sets it (the character's health/mana state read secret in both stages, so the log can't say).

## Reevaluation before run 5
- Broke: run 4's state line reads health and power as secret in both stages, so it can't tell whether the character's state differed; three runs repeat the same 3 FAILs on Polestar alone, and no run shows whether another addon gets them too.
- Unknown: Q4a does the same kit for an addon that doesn't touch the player frame (Questie, clean at q7fb4 2026-11-25) show the same PlayerFrame alpha secret then / 1 now? If yes it is the kit stages or the character, not Polestar; if no, it points at Polestar and the next step is probes inside Polestar's stage (what sets PlayerFrame alpha there). Still unknown and not this run's: Q3 and the 7 "can't tell" rows.
- Covers: Questie's kit run answers Q4a from its own diff (the same two probes, 0 or 3 FAIL). It cannot say why if the swing repeats; it overwrites the saved baseline, so a Polestar rerun follows only if it differs.

## Reevaluation before run 6
- Broke: runs 2-4 repeated the swing on Polestar, but the Questie pair shows it comes and goes (reversed once, absent once), so three repeats on Polestar did not prove it was Polestar's.
- Unknown: Q4b does a Polestar run now (fresh baseline from the Questie run's character state) pass with 0 FAIL, as Questie's second run did? Q3 and the 7 "can't tell" rows stay open and are not this run's.
- Covers: a Polestar kit run answers Q4b from its diff. If it passes, the swing was run noise and Polestar's kit run is clean (then --update for the baseline). If it FAILs again, the swing sticks to Polestar's runs and needs probes in its stage.

- q1ef2 (Polestar, Forever, 10/1/20): rows 28/0/7 again, 0 errors. NOT COVERED: PolestarClassToast and its 8 buttons (a heads-up card up at the start; fixed: left alone in Support/Polestar.lua) and the XP-bar mark again (alpha 0.80, so just made: this run's recipe opened the guide seconds before the check, before our frames pass told us of it; fix: the recipe runs ns.BuildManagedList after its setup). The 3 PlayerFrame alpha FAILs again (secret then 1): Polestar 4 of 4 runs, Questie 1 of 2 (reversed). Not known what sets them.

## Reevaluation before run 7
- Broke: run 6 showed two coverage gaps nothing earlier could (a toast up on the character's level; the mark made after the guide was opened late), and the PlayerFrame swing still appears on Polestar every time.
- Unknown: Q2b are the toast and the XP mark covered now; Q4c is the PlayerFrame swing Polestar's (4 of 4 runs, one Questie reversed) or the stages': nothing in the log says what sets it, health and power read secret. Not this run's: Q3, the 7 "can't tell" rows.
- Covers: a Polestar kit run answers Q2b from its NOT COVERED list; Q4c only repeats the diff (its cause needs probes inside the stage, not built: this run cannot answer it).

- q03c4 (Polestar, Forever, 10/1/20, a level 25 shaman): rows 27/0/7, 0 errors, the toast covered. One NOT COVERED left: text "+1 level", 593x14 on the XP bar: NOT the guide mark but Polestar's quest reward overlay (QoL/QuestXP.lua, QuestXP.frame, made under the bar). The first fix named only XPMark.frame. Fixed: both frames are told to us. PlayerFrame swing again (5 of 5 on Polestar). Cause of the swing not known. (Also: a load crash I caused mid-way, ns.LeaveAlone called at load before Frames.lua defines it; fixed by calling it in WhenAddonLoads.)

## Reevaluation before run 8
- Broke: the mark fix covered one of two frames on the XP bar; I read the first run's text as the only one.
- Unknown: Q2c is every frame on screen covered now (the "+1 level" overlay); Q4c still the PlayerFrame swing (not this run's: it only repeats). Not this run's: Q3, the 7 "can't tell" rows.
- Covers: the kit's NOT COVERED list answers Q2c. It cannot answer Q4c.

- qe227 (Polestar, Forever, 12/0/20): rows 28/0/7, every frame on screen covered (the "+1 level" overlay included), 0 errors. Q2c closed. Left: the 3 PlayerFrame alpha FAILs (secret then 1), 6 of 6 Polestar runs; Questie 1 of 2, reversed. Possible but NOT checked: the baseline stage runs with health below full (alpha secret = our health curve at work) and health has recovered by the Polestar stage; it fits the runs that swing one way and one that swung the other, and the state line can't tell (health reads secret).

## Reevaluation before run 9 (own test, first time)
- Broke: nothing new; the kit rows are settled (28/0/7, every frame covered). The own test Dev/PolestarSupportTest.lua has never run, so Q3 (does Polestar's own opacity / idle fade / alpha repaint undo our fade of the guide window) and the arrow-with-guide-hidden and button-by-row checks have no answer.
- Unknown: Q3; whether the arrow stays up with the guide hidden; whether each button that is up hides by its row (buttons are likely none on screen: the test logs that). Not this run's: the PlayerFrame swing (Q4), the combat fade, the 7 "can't tell" button rows.
- Covers: the test's verdicts answer Q3 and the arrow checks from its log. It cannot answer the swing or the button rows that aren't up.
- Performance: dev-only test code; it runs once, a few Set calls and GetAlpha reads per step, no per-frame work.

- q3f73 (own test, Forever): DONE 0 pass / 1 fail / 2 skip, 0 errors. NOT a result about the support: "Polestar isn't loaded". The addon list was CinematicDev, ForeverAuras, OpenMap, TrinketMenu: I queued the test without its solo step, so Polestar was off (the kit's own runs turn it on by solo). Q3, the arrow and the buttons are still unanswered. My miss: no preflight of the addon list before queueing.

## Reevaluation before run 10
- Broke: queued `polestar` alone, no solo step, so no addon was up. Fix: queue it with its solo step (`/cine debug solo Polestar`, steps solo ... back).
- Unknown: unchanged (Q3, arrow with guide hidden, buttons by row). Not this run's: the swing, combat fade, the 7 button rows.
- Covers: with Polestar loaded the test's verdicts answer Q3 and the arrow; buttons likely "none up".

- qd38d (own test, Polestar alone, Forever, level 9 paladin): 13 pass / 1 fail, 0 errors. Q3 CLOSED: with the guide row hiding, Polestar's own opacity 0.6 + idle fade 0.5 and an ApplyAlpha repaint leave it at 0; with the row shown its own opacity counts (0.30 = 0.6 x 0.5). Arrow: up with the guide hidden (1), its row hides it (0), its own arrow opacity 0.5 shows through. Launcher hides by its row (0.008). FAIL: PolestarTargetAnchor reads 0.55 at 2.5 s after plsTargets "hide", though the kit's plsTargets row passed (q1960..qe227). Cause not known (a fade still running, a Polestar dock follow (GF.DockFollow) setting its alpha, or the anchor's row not covering it as the guide/target state differs): no sample over time exists.

## Reevaluation before run 10
- Broke: one check (the target anchor hides by its row) failed at one reading, with no reading over time or of its parent, so it can't tell a fade still running from a hold-up.
- Unknown: Q5 does PolestarTargetAnchor reach 0 by its row, and when; who holds it. Not this run's: the swing, combat fade, the 7 button rows.
- Covers: the buttons step now logs alpha / effective / faded / parent alpha four times over 2.4 s, then judges at 5 s. It answers Q5 if the anchor drops (slow fade) or stays (hold-up); the log names the parent.
- Performance: dev-only, a few alpha reads per sample.

- q3322 (own test, Polestar alone, Forever, level 9 paladin): 14 pass / 0 fail, 0 errors. Q5 closed: PolestarTargetAnchor holds alpha 1 for ~1.8 s after its row says hide, is at 0.57 at 2.4 s and 0 at 5 s (parent UIParent alpha 1, so nothing above it held it): a delayed fade, not a hold-up. qd38d's FAIL was the test judging at 2.5 s. Not known: why the anchor starts later than the launcher (0.008 at 2.5 s in qd38d). Own test now fully green: Q3, arrow, launcher, target list.

## Reevaluation before run 11 (PlayerFrame swing, Q4)
- Broke: nothing in the kit judge; six kit runs give only "secret then 1", with health unreadable, so the cause of the swing was never tried from inside. I will NOT change diff.py or declare it with ns.AddonKitExpect.
- Unknown: Q4d in ONE run, is PlayerFrame / PlayerBottomManagedFrameContainer's alpha secret without Polestar and 1 with it, and WHO sets it in each state (SetAlpha / SetAlphaFromBoolean callers, our own trace); does the health percent call read at all (UnitHealthPercent). Not this run's: combat fade, the 7 button rows.
- Covers: two new steps swing0 (before solo, Polestar absent) and swing1 (after setup) log, per 6 s, the alpha secret/number of both frames each second, the SetAlpha / SetAlphaFromBoolean callers (debugstack) and ns.StartAlphaTrace("PlayerFrame"). If both states read the same, the swing is the kit's stage or the character, not Polestar; if the callers differ, they are named. If health isn't readable, the swing's health cause stays "not known" and the next option is a run started at full health (user's call).
- Performance: dev-only, 2 hooks per frame installed once, at most 14 lines per state.

- q1594 (own test, Forever, level 9 paladin, 14 pass / 0 fail, 0 errors): the swing REPRODUCES INSIDE ONE RUN: PlayerFrame and PlayerBottomManagedFrameContainer alpha secret all 6 s without Polestar (list = CinematicDev only), 1 all 6 s with it (11 Polestar addons). No SetAlpha / SetAlphaFromBoolean call on either frame in either window, no alpha-trace line: the value was set before the probe (at login), and sits. UnitHealthPercent("player") call ok but value secret in both. So health can't be read; the callers can't be named from a hook set after login. Frames.lua:17741: our own entry draws the secret curve (curveDrawn) when manaSecret, target 0 and alpha 0: that is where a secret alpha on PlayerFrame comes from (code read, not yet seen in a log for it).

## Reevaluation before run 12
- Broke: hooks installed after the login can't see who set the alpha; q1594 settled when (login), not who.
- Unknown: Q4e does our entry for PlayerFrame say curveDrawn / manaSecret in the state without Polestar and not with it (our own fields, plain numbers)? Not this run's: combat fade, the 7 button rows.
- Covers: swing0 / swing1 now also log our entry's alpha, applied, base, curveDrawn, manaSecret. If curveDrawn is true only without Polestar, our curve draws it and the question becomes why the row's target differs by stage (next step, not built). If both read the same while the frame alpha differs, someone other than our curve sets it.
- Performance: dev-only, one loop over ns.managed per state.

- qdebd (own test, Forever, 14/0, 0 errors): the swing again in one run (secret alpha without Polestar, 1 with it), and our own entry for PlayerFrame says: without Polestar alpha 1, applied 1, curveDrawn nil, manaSecret false (our curve is NOT drawing it); with Polestar alpha 1, applied SECRET, curveDrawn nil, manaSecret false. So the secret frame alpha without Polestar is not from our curve path (Frames.lua:17741) and it is our `applied` that reads secret in the stage where the frame reads 1: the reverse of the frame. Not known: who sets the secret alpha in the baseline stage (set before any hook could see it, nothing sets it in the following 6 s), and why our `applied` reads secret with Polestar. Health unreadable (UnitHealthPercent secret in both). Settled: not Polestar calling SetAlpha on these frames (no call in either window), not our curve. Open, needs the user's call: treat the 3 PlayerFrame FAILs as a stage artefact in diff.py / ns.AddonKitExpect (NOT done), or probe at login (a hook installed in Cinematic's own load path), or a run started at full health.

## Reevaluation before run 13 (user chose "Probe at login")
- Broke: hooks set by a step come after the login sets the alpha. Nothing has named who sets PlayerFrame's alpha at login.
- Unknown: Q4f who calls SetAlpha / SetAlphaFromBoolean on PlayerFrame / PlayerBottomManagedFrameContainer during login, without Polestar and with it (value secret or a number, caller stack, time). Not this run's: combat fade, the 7 button rows.
- Covers: Dev/PolestarSupportTest.lua now hooks both frames as the file loads (dev copy only) and keeps the first 24 calls; swing0 (baseline login) and swing1 (login after the solo reload) print them. If the file loads after the call that sets it, the log says "0 calls kept" and the next move is an earlier-loading hook (toc order) — then I'd say so, not guess.
- Performance: dev-only, 2 hooks per frame, 24 string builds at login, then a counter check.

- q864b (own test, Forever, 14/0, 0 errors, login probe): WHO sets it, baseline login (Polestar not loaded): OUR OWN code. The first 24 calls on PlayerFrame are Frames.lua:503 SetAlpha(0) (SetFrameAlpha, :544) at the very start, then SetAlpha(secret) from UI/PersonalResources.lua:727 (the secret health/power ease's Draw, via pcall in TryDraw) every ~0.03-0.05 s from 14419.30 to 14420.09 (all 24 kept, still going). With Polestar (login after the solo reload): 0 calls kept; frame alpha 1; our entry's `applied` reads secret. So the baseline stage's secret alpha is our health ease running (it samples the game's health state: Catch/Sample, PersonalResources.lua:700-720), and in the Polestar stage the ease is not drawing it. Settled: not Polestar, not the game; Polestar plays no part in setting it (no call from it in either stage). NOT known: why the ease runs at the baseline login and not the other (character health below full at that login is the fit but health is secret: not checked), and whether the Polestar stage's hook was in place (the same code installed it; 0 calls kept is read as "no calls", not proven). The 3 PlayerFrame FAILs therefore are our ease's state at each stage, not an addon's effect. Treating them (declare, or a kit step that waits for the ease) is the user's call: diff.py and ns.AddonKitExpect untouched.

## Reevaluation before run 14 (user: "Declare, then update")
- Broke: the saved addon kit run was overwritten by the own-test runs, so diff.py has no baseline stage to judge; the declaration (Support/Polestar.lua, ns.AddonKitExpect for frame.player PlayerFrame.alpha, touch.PlayerFrame alpha, touch.PlayerBottomManagedFrameContainer alpha) is new and untested.
- Unknown: Q6 with the 3 declared, does the kit run for Polestar come out 0 FAIL (rows 28/0/7 as before, every frame covered, 0 errors)?
- Covers: the kit's diff answers it; if another field swings, it names it. After a clean diff: addon-check.py --update, Polestar.md run ids. diff.py itself untouched.
- Performance: three table rows at load (Forever, dev copy reads the strings).

- qa43b (addon kit, Polestar, Forever): 645 probes, 3 differ as declared, 0 FAIL; rows 28/0/7; 0 errors. Q6 closed. addon-check.py --update run: Polestar-forever.txt baseline saved. Notes updated (Polestar.md). Open, not proven: 7 button rows, combat fade.
