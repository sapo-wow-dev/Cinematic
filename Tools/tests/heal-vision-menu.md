# Heal Vision menu: test ledger
Goal: the redesigned Heal Vision page (Tools/heal-vision-menu-mock.src.html) with Critical glow, Count heals on the way
and You always shown.
Code: Visions/HealVisionFrames.lua, Visions/HealVisionPage.lua, Core.lua, UI/Why.lua. Offline: Tools/offline/healglow.lua, healpage.lua. Probe: Dev/HealPlatesTest.lua `healglow`.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Can secret health light our own texture through a curve, in fights? | forever | YES | rule forever.secret-health.drives-visuals |
| Q2 | Does it still show while its parent pulses, and with the member's frame at 0 (SetIgnoreParentAlpha)? | forever | YES (run 2: three off tiles dark, one and two points, pulsing or not; the lit one shows with its frame at 0). Run 1: the outline meant to be OFF was lit too (shots 152049, 152051), though its verdicts passed: they only checked that the call was taken | run 2 shots 161756, 161758 |
| Q3 | Way A: does UnitHealthPercent's usePredicted add heals being cast? (The docs don't say what "predicted" means) | forever | NO: 82.8% with and without it, a 552 heal on the way (1978/2389) | run 1 shot 152147 |
| Q4 | Way B: the heal calculator with its overflow at the line: is `clamped` "health + heals on the way > line"? Overflow under 1 taken? | forever | PARTLY: overflow 0.35 kept, clamped off with no heal coming and on during the cast. That heal went past 100%, so a line under 100% isn't proven | run 1; run 2 with a heal that doesn't fill you |
| Q5 | Does SetAlphaFromBoolean take a secret boolean AND a secret alpha at once (way C)? | forever | YES, in a fight (way C hid the 90 and 100% cells during the cast) | run 1 shot 152147 |
| Q6 | Does UNIT_HEAL_PREDICTION come for your own cast? | forever | YES, 2 for one cast | run 1 |
| Q7 | Cost of each way, and garbage | forever | curve 2.1 us, way A 1.6, way B 3.6; no garbage | run 1 |
| Q8 | Can the glow be made on a member's frame, in a fight too, nothing blocked, and does it follow the health? | both | YES (read predicted: unpredicted was a change behind at times) | run 10 qad37 |
| Q10 | Can the glow be told from the game's own? | forever | A red outline can't: the threat outline (aggroHighlight) is the same shape, orange-red, on you in the same shot | run 1 shot 152147 |
| Q9 | You always shown: UnitIsUnit(unit, "player") readable | both | YES, used by InRange today | code |

| Q11 | Does the built page look and work as the mock: every view in sight, nothing covered, its own controls, the picture held while scrolling? | both | YES | run 4 q5fc4, run 6 qd0a0 |
| Q12 | EvaluateColorValueFromBoolean with a secret boolean and a secret number in a fight, its answer taken by SetAlpha? | both | retail YES; forever: not seen with a heal coming | run 8 |

## Plan tree
- Q3 yes: one word changed in Update (`false` to the setting), fades smoothly. Q3 no, Q4 + Q5 yes: way C, a member past
  the line with heals on the way goes straight to its hidden opacity (no fade range). Both no: the switch is dropped.
- Q6 no: refresh on the group's cast events instead, or on the 0.5 s pass.
- Q8 no in a fight: made at the scan out of fights, a member joining mid-fight gets it after.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | healglow (qfa2d, Forever, druid 43) | Q3 no, Q5, Q6, Q7 | Q2 off state (verdict checked the call, not the look), Q4 under 100% (heal filled the druid), Q8 (test bug: an ask whose check was already true) |
| 2 | 2026-12-25 | hvpreview (q54d8, Forever, mage 7, solo in Stormwind) | Q11 mostly: every view in sight, nothing covered, all rules, 0.11 ms a tick | 10 FAILs, one real bug: every control greyed out of CineMode (ns.Setting where the page needs ns.PageSetting); offline ran with CineMode's gate open |
| 3 | 2026-12-25 | healglow glow heal members (q3ec0, same mage) | Q2 YES | Q4, Q8, Q12: no group and no heal on this character, both steps skipped by the user |
| 4 | 2026-12-25 | hvpreview page views clicks plates (q5fc4, same mage) | Q11 YES: 44 pass, 0 fail, 8 shots match the mock | Q4, Q8, Q12: a healer in a group |
| 6 | 2026-12-25 | hvpreview page views clicks plates (qd0a0, retail, shaman 90, Silvermoon) | Q11 on retail YES: 44 pass, 0 fail | the rest: run 7, a follower dungeon |
| 7 | 2026-12-25 | healglow glow heal members (q7cae, retail, shaman 90, Windrunner Spire) | 15 pass, 0 errors. Q2, Q12 YES; You always shown YES; Q8 part: the tank lit in shot 170118 (pixels = our wash), NOT lit in 170106 at about 87% under a 95% line | Q4: at full health at every cast, so no heal mattered; Q8's dark shot: late, or missed? Run 8, step track |
| 8 | 2026-12-25 | healglow track (qb5de, retail, Windrunner Spire) | Q4 YES: at about 89% with a small heal coming past 90%, hidden (170920, 170921); at 86% with one that falls short, shown (170922, 170923). Q8: no unit hidden in 173 health events, but the glow was lit over a full bar in 170917 | Cause (inferred): we read unpredicted health, the game's bar reads predicted. Fixed: usePredicted true. Run 9 confirms, both clients |
| 9 | 2026-12-25 | healglow track (q1d84, both) | retail: 12 shots, everyone above 90%, no glow in any, a full bar never lit | The other half (lit at once on a hit): nobody fell under 90%. Forever: skipped, a druid alone; the step should have waited. Run 10: line at 97%, waits for a group |
| 10 | 2026-12-25 | healglow track (qad37, retail) | Q8 retail YES: line 97%, 12 shots, every member under it lit (three members), no full bar lit; shot 172901: you at about 94% with a heal coming, hidden and lit, as meant | Forever, next line |
| 10 | 2026-12-25 | healglow track (qad37, forever, druid 43, Stormwind Stockade, a group of 2) | Q8 forever YES: 12 shots against the health number: dark at 3258/3355 (97.1%), lit at 3226 (96.2%) and in all 6 shots from there | No heal came, so Q4 on Forever rests on run 1 (your own heal) and offline |
- Run 2 (built 2026-12-25): the feature itself. Q2: off tile lit again -> its curve line says what the curve answers: a wrong
  answer means one more point on the curve, a right one means the drawing (pulse), and the fourth tile (no pulse) tells.
  Q12 no -> SetAlphaFromBoolean on the frame, as run 1 proved.

## Reevaluation before run 4
- Broke: the offline page test never held Heal Vision to CineMode, as it is for this player; it does now (healpage.lua).
- Unknown: the page's controls clicked in game (Q11); a heal that doesn't fill you (Q4), the glow on real member frames in
  a fight (Q8), the alpha made from two secrets in a fight (Q12).
- Covers: run 4 is hvpreview page, views, clicks, plates (hands off): all of Q11. Q4, Q8, Q12 need a healer in a group:
  healglow heal, members, apart, when the user has one.

## Reevaluation before run 7
- Broke: nothing new; the user asked for a retail follower dungeon (2026-12-25), where the group, the fight and the hurt
  members are all at hand. Run 5 (Forever, a healer in a group) still waits.
- Unknown: on retail (the page itself passed in run 6), the glow's off state (Q2), a heal on the way (Q4, Q6), the glow on real member
  frames in a fight (Q8), the alpha from two secrets (Q12), all in an instance, where more is secret.
- Covers: run 6 is hvpreview page views clicks plates (Q11), run 7 healglow glow heal members (the rest). Not covered:
  nameplates there (locked by the game in dungeons, a rule already), a real raid.

## Reevaluation before run 8
- Broke: "glows up" counts shown frames, and lit is a secret alpha, so run 7's PASS could not see the tank's missing glow;
  and the heal step took a cast at full health, where every way gives the same picture.
- Unknown: does the glow follow each health change in a retail fight, or are some missed (a unit hidden in the event)?
  Does a heal on the way hide a hurt member before it lands (Q4)?
- Covers: step track answers both: 12 shots a second apart, read against the game's own bars (health and the heal
  coming), with each member's last health change and the events whose unit was hidden. Not covered: Forever in a group.

## Reevaluation before run 10
- Broke: the 90% line was rarely crossed, so a fight of 12 shots could show only the dark half; and the step skipped
  with no group up instead of waiting for one.
- Unknown: does the glow light at once on a hit, now with predicted health? Is the glow made and right on Forever's group
  frames in a fight, and does the heal answer work there with two secrets?
- Covers: step track on both clients with the line at 97%, which most hits cross. Nothing else is open for this feature.
