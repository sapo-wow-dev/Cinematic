# /cine find <id>: lands on its control, test ledger
Goal: every id /cine find takes opens its page from wherever the player sits, picks every tab and box holding it, scrolls
it into sight (inner lists too) and glows it.
Code: Options.lua (ShowMatch, BuildSearchIndex's keyWalk, ns.FindSetting), Style/StylePages.lua (rows.Look tabs),
Style/TintStyle.lua, UI/PersonalResources.lua, Style/Studio/Studio.lua (search markers), Dev/FindTabsTest.lua,
Tools/offline/findcheck.lua (offline: `all`, `@<page>`, `@close`, `@pad`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Look box tab ids (Bar / Size / Border) land in sight? | forever | Size was hidden (q4297); fixed: YES | q17b2 prdlook |
| Q2 | The Bar tab's last rows (prdBack) whole in sight? | forever | was cut at the box's edge (q4297); YES | q17b2, q9791 shots |
| Q3 | Why did prdBack stop on the Style tab's overview on the user's game? | forever | gamepad UI on + window shut: the game's first line shows before ours, the Cinematic page hides and puts the Style hub away (canvas.HideHubIn). Reproduced offline (@pad); fixed by one reopen: YES | q9791 shot |
| Q4 | From the Style hub, another line, the window shut (gamepad off)? | forever | YES | q17b2 hub |
| Q5 | Kinds the offline sweep found: PRD/Unit Frames icon rows, Tint tabs, Nameplate Style drawers, editor markers, tabOn ids? | forever | YES | q17b2 kinds |
| Q6 | Page and part switches (showInHighlight, handleNames)? | forever | YES (q1773, shots: Highlight tab picked, Names tab glows) | q1773 |
| Q7 | Inner scroll doesn't push a short tab's first rows out of sight? | forever | Inner list YES (q1773, q930d); but the PAGE scroll put Power height at the top, the box's tabs out of sight (shots 214836, 215008): now placed by the box's top, offline ok | run 6 |
| Q9 | Combat Text words (ct_*_Word, no default) land on their own box, not a word search? | forever | offline ok (gate takes ids under a page switch) | rest step |
| Q10 | gamepadPressButtons opens the button list (closed under its +)? | forever | offline ok (list.openSection) | rest step |
| Q11 | The Settings sub-tabs' switches (tabOn:CineMode/settings:N, tabOn:Keybinds:N) glow their tab? | forever | offline ok (PickHost opens what holds it) | rest step |
| Q8 | A Look slider's bar, not just its title, in sight (gamepad on, from a shut window)? | forever | NO in q930d (bar under the footer; title-only span); span now title + bar, offline ok | run 6 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-10 | q4297 findtabs prdlook (parent session) | the breaks: Size tab hidden, prdBack cut | Q3: gamepad UI off in the test |
| 2 | 2026-12-10 | q9791 findtabspad | Q3 YES (shot); 1 FAIL = the new cut check too strict (3 px, slider whole) | Q7 seen in the shot |
| 3 | 2026-12-10 | q17b2 findtabs full | Q1, Q2, Q4, Q5: 22 pass | Q6 (2 probes FAIL), off step FAIL (test order), Q7 in shots |
| 4 | 2026-12-10 | q1773 findtabs prdlook kinds off | Q6 YES, off step passes: 16/16 | Q7's page-scroll half seen in the prdPowerHeight shot |
| 8 | 2026-12-10 | q8a24 findtabs rest | Q10 YES, Q11 YES (shots: list open, Exit CineMode and Keybinds > Cameras tabs open): 3 pass | Q9: FAIL = setup, Combat Text Style off on this character (combatTextStyle false), the page was its off card. The step now sets it on (r:Set, put back) |
| 7 | 2026-12-10 | q184d findtabspad shut | Q7, Q8 YES in the log and shots: 3/3 (first find from shut settled after 7.4 s) | none |
| 6 | 2026-12-10 | qc9a0 findtabspad shut | Q7 YES (shot: box tabs in sight), Q8 YES in the shot (title + bar glowing, whole) | 1 FAIL = test-bug: the fixed 1.5 s wait checked mid-scroll (gamepad reopen); the test now waits for ns.findSettledAt. Also explains run 5's odd measure |
| 5 | 2026-12-10 | q930d findtabspad shut | Q3 again (2 pass); 1 FAIL: Q8, prdBack's bar under the footer | not known: why its first try measured the title 330 px under the list (43..59 vs 390..864) while the shot shows it at the list's foot |

## Reevaluation before run 4
- Broke: the test's own new cut check counted a frame's 3 px of slack as cut (q9791), and the off step relied on the
  step before it finding its slider (q17b2); the code's misses were the two probes (Q6) and the inner scroll's
  push to the top (Q7), seen in the shots
- Unknown: do showInHighlight and handleNames land in game (Q6)? does prdPowerHeight show the Size tab from its top,
  with the gamepad UI off and on (Q7)? does the off step pass on its own?
- **Covers:** q1773 findtabs prdlook kinds off answers Q6, Q7 (gamepad off) and the off step; findtabspad shut answers
  Q7 with the gamepad UI on. Every other id is checked offline first (findcheck all), so no run is spent finding breaks

## Reevaluation before run 7
- Broke: runs 5 and 6 failed on the test's own fixed wait (now it waits for ns.findSettledAt). The code's last misses,
  found offline: ct_*_Word (no default, word search), gamepadPressButtons (list closed), the Settings sub-tabs'
  switches (Settings tab left shut).
- Unknown: do those three land in game the way they land offline (Q9, Q10, Q11)?
- **Covers:** findtabs rest (4 finds, gamepad off) answers Q9-Q11. The full offline sweep: 1450 ok and 292 hidden
  (the same 292 as before, each one needing another setting on), so no run is spent looking for breaks.
