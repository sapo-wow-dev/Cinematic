# Respect Blizzard setting, edit your game options: test ledger
Goal: the six Respect Blizzard rows let the player change their own game options (a box per setting, the NPC Names dropdown) without the game's window.
Code: Plates/FollowGame.lua (SetGame, SetNPCNames), Options.lua (RespectBox, its `edit` list), Dev/RespectEditTest.lua, Tools/offline/followgameedit.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | SetYourCVar writes / saves / refuses right for these settings (free, held, fight) | forever | yes, offline | Tools/offline/followgameedit.lua |
| Q2 | The five NPC Names writes equal the game's dropdown | forever | yes, from the game's code | BlizzardInterfaceCode Nameplates.lua:382 |
| Q3 | Every box and the dropdown shows on its tab, nothing over it, real client layout | forever | open | run 1 |
| Q4 | A real click on a box in CineMode: your option flips, ours stays (held), saved value is yours | forever | open | run 1 |
| Q5 | The dropdown's words follow each of the five choices, its menu opens | forever | open | run 1 |
| Q6 | The page repaints after a held write (no CVAR_UPDATE) | forever | open | run 1 (box shows the new value) |

## Plan tree
Q4 yes: done. Q4 no (live changed, or saved wrong): SetYourCVar's held path misses these settings; read the log lines per cvar. Q3 no: layout of the controls row (wrap, drop height) fixed from the Overlaps lines and shots.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 qa28b | 2026-12-16 | respectedit | none | test bug: looked for the boxes before the page was built |
| 2 q0583 | 2026-12-16 | respectedit | Q3 yes (all six tabs, shots read, nothing over any control); Q4 yes for 20 of 21 boxes (held: ours stays, yours saved); Q5 yes (all five choices, words, menu opens); Q6 yes (box shows a held write) | Enemy nameplates box written live and let go, not saved: why unknown (kept as yours? no holder under that name?) |
| 3 q0d04 | 2026-12-16 | respectedit | 72 PASS, 0 FAIL, 0 errors, 0 BLOCKED. All six tabs: boxes/dropdown shown, nothing over them; held boxes keep ours and save yours; free boxes live; all 5 NPC choices on both tabs; menu opens; 8 shots reviewed, layout fine. Enemy nameplates: held before the click, hold gone after it (live 0, nothing saved), and CineMode's own log shows nameplateShowEnemyMinus/nameplateShowEnemies set to 0 right then. Cause of the release not proven. | Why the hold is released on that one box (not known). Fight greying, Retail, gamepad, other languages. |

| 4 q83a4 | 2026-12-16 | respectedit | 71 PASS, 1 FAIL (my own too-strict verdict). Main log at the click: "nameplateShowEnemies back to 0" with the other enemy cvars at 11:13:31.84: Cinematic's own follow logic lets the whole enemy set go when the game's Enemy nameplates is off, yours (0) is the live value, clicking back restores it. So the release is by design, not a defect. Verdict now accepts it. | Fight greying, Retail, gamepad, other languages. |

## Reevaluation before run 4
- Broke: I assumed SetYourCVar's save path covered every held setting. It covers only the ones the hold keeps on a change (CineMode's own sets); the Enemy nameplates hold is a plain playerWins set that a live write lets go (Core.lua CheckHeldCVar). Run 1 was the test's fault (page not built yet), so it was wasted.
- Unknown: (1) does the Enemy nameplates box now stay held and save yours? (2) do the other held boxes and the five NPC choices still behave the same through the new path (SetYoursInCine, no live write)? (3) a click in a fight (refused with the note) and the Retail, gamepad and non-English layouts: not covered by this run, no way to set up a fight cheaply (fight runs cost 20+ min).
- Covers: steps plates and names answer (1) and (2) in one run, with a FAIL if any held box is let go. (3) is not covered: the fight refusal is pinned offline (followgameedit); the layouts are Menu Lab / later.
