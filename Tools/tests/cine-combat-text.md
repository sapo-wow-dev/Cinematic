# CineMode and combat text: test ledger
Goal: say whether CineMode flips the game's combat text and Damage Meter settings (support case 2026-12-17)
Code: Effects.lua:616 (COMBAT_TEXT_CVARS), Effects.lua:898, Core.lua ApplyCVarSet, Style/SelfTextStyle.lua:1200, Dev/CineCombatTextTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does CineMode write damageMeterEnabled? | forever | NO: 0 before, in, after; the frame only fades (alpha 0 / 1) | q8337, q5486, q0c9f |
| Q2 | Hide combat text (its page on) turns enableFloatingCombatText 0 in CineMode? | forever | open: stayed 1 in q5486, q0c9f | run 3 |
| Q3 | With Text on You on, does it flip? | forever | 1 throughout, no flip | q0c9f |

## Runs
| Run | Date | Command | Answered | Still open, and why |
|-----|------|---------|----------|---------------------|
| q8337 | 2026-12-17 | cinetext | Q1 | Q2: set with CineMode already on (test) |
| q5486 | 2026-12-17 | cinetext | Q1 | Q2: Quality of life page off, ns.Setting false (setup) |
| q0c9f | 2026-12-17 | cinetext | Q1, Q3 | Q2: no gate logged, cause unknown |

## Reevaluation before run 4
- Broke: that hideCombatText + its page + CineMode on is enough to write the setting.
- Unknown: Setting() value at that moment; the user's cvarsLeftAlone (Game Settings "Keep yours") for these settings; whether a set holds or ever took hold; the Calm Timer / lingering; the CineMode state the code sees.
- Covers: run 4's "why" lines log every one of these per cvar in CineMode, so the log names the gate that stopped the write.

## Run 4 (qae30) result
Setting("hideCombatText") = false with handleQuality=true, hideCombatText=true, CineMode on, no lingering, not in a fight, not suspended; leftAlone nil, no holder. So the write was never asked: ns.Setting (Core.lua:2238) says false. Other gates there: the part left out (LEFT_OUT, "qol"; Modules.lua:425 OFF_FOR_NEW), Allow outside CineMode (not: lastCinematic true), FeatureHeld.
Run 5 logs: qol loaded, loadQoL, Setting/PageSetting of handleQuality, xpLeft, reloadButton, hideCombatText.

## Run 5 (q7ecf) result
Q2 ANSWERED: qol loaded=false, loadQoL=false on this character: ns.Setting(hideCombatText)=false (Core.lua:2241, LEFT_OUT via ns.ModuleLeftOut("qol"), Modules.lua:425 OFF_FOR_NEW: Quality of Life is off for new installs). So Hide combat text writes nothing here, and Cinematic never wrote the Damage Meter setting. Text on You on (default Show in Always): game text held at 1 throughout, no flip.
Open: Text on You with its Show in row not Always: the page holds the game's text on only while the row shows (SelfTextStyle.lua:209), a path that follows CineMode with QoL left out. Run 6 step "row" tests it (selfTextAlways=false, player's own text 0).

## Run 6 (q4893) result
Row step: Show in row not Always, text 0 to start: row not shown in CineMode or out, no hold, no flip. The row shown case not reached.
Player's log (2026-12-17, v2.1.63, Forever): Hide combat text + Text on You + Quality of Life all on; held list shows enableFloatingCombatText=0 in CineMode; 8 "changed outside the addon (its page holds it): put back to 1" at 15:09:56-15:10:08 and again at 16:19:09-16:19:30. Bug list B87.

## Reevaluation before run 7
- Broke: that the test character could ever run Hide combat text: Quality of Life is not loaded there (loadQoL=false), so runs 1-6 never touched the player's path.
- Unknown: with Quality of Life loaded, Hide combat text and Text on You on: what the text setting does in CineMode with no writer; with an outside writer of 0 (another addon, the game's options), in CineMode and out: does it end where it was, how many put-backs; who writes the first 0 in the player's log (not testable here: their addons, EnhanceQoL, Leatrix Plus).
- Covers: step load (turns loadQoL on for the run, Reload, undo at the end) and step twohold (quiet 12 s, 8 outside writes of 0, in and out of CineMode; verdicts: stays put, back to what it was). Does not cover the player's other addons.

## Run 7 (q494f) result
Quality of Life loaded (one Reload), Hide combat text + Text on You both on, out of a fight: in CineMode the text setting goes 0 and stays 0 (0 changes in 12 s, Hide wins over Text on You's hold); out of CineMode it is 1 and stays 1. Outside writes of 0 (8, once a second): in CineMode they change nothing (already 0); out of CineMode the setting reads 1 again within 0.5 s every time. Our two features do not fight each other here. Test gap: the "put-back" lines were not counted (0), though the value came back each time: the log line count in ns.db.log missed them; the player's bursts (8 in 12 s) therefore need an outside writer of 0 that repeats. Who: not known. EnhanceQoL 13.30.2 (same version as the player's) only lists floatingCombatTextCombatDamage_v2/Healing_v2 as game options (Init.lua:956), no write of enableFloatingCombatText found.
Open: who writes the 0 in the player's log. Not testable here (their addons, settings).
