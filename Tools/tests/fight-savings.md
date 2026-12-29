# Fight savings, 2026-12-28: test ledger
Goal: 0.2 to 0.3 ms a frame less of our work in fights, nothing a player sees changes
Code: Frames.lua (EachCooldownIcon, the ready flash, tickTables.FightLook), Core.lua (fightLong), Effects.lua (ns.plates.MarkNameRow), Visions/RangeHint.lua (Yards.kept)
Cards: Tools/audits/2026-12-28-cooldown-icon-walk.md, -range-spells-kept.md, -name-row-fade.md, -fight-frames-pass.md

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does each fix show the same as the old code, state by state? | both | yes: 384 cells over both clients, 0 changed since f51b2fc9 | Tools/offline/cdmwalkmatrix, rangekeptmatrix, namerowfadematrix, fightpassmatrix |
| Q2 | Does the game's own list of a bar's icons give the same shown icons in a real fight? | forever | yes: 4 icons, 2 compares | run 1 (qb413) |
| Q3 | Does the fight look miss anything the whole pass finds, with secret health and power? | forever | no: nothing in 5 checks with the old timer off (0 new windows kept it) | run 2 (q6cf6) |
| Q4 | What does each save: a walk, a range scan (ms, KB), passes a second? | forever | walk 0.075 -> 0.061 ms; range scan 0.15 -> 0.09 ms, 7.0 -> 0.6 KB; run 2: walk 0.097 -> 0.059 ms, scan 0.13 -> 0.09 ms; passes 2.53 -> 0.86 a second, passes and looks together 0.0718 -> 0.0524 ms a frame | run 1, run 2 |
| Q5 | All of us, ms a frame in a fight, old against new? | forever | 0.441 -> 0.382 after the repair (run 1, before it: 0.276 -> 0.323, dearer). 0.06 ms, not the 0.2 to 0.3 hoped for; one fight, 6 windows each | run 2 |
| Q6 | Which frame keeps the old timer, if any still does? | forever | none, on this setup | run 2 |

## Plan tree
Q2 no: the log names the icons that differ; the old search back for that bar kind (it stays for a bar with no list). Q3 misses: the log names the frames; each gets its line in tickTables.FightLook, or its old timer (ns.framesFightShort). Q4 the short timer kept in every new window: which entry's secret curve does it (Q3's log), fix 4 then saves nothing for that setup, say so. Q5 not lower with Q4 lower: the windows' spread; the parts' figures go in the ledger. All good: Tools/perf/ledger.md, the commit.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-28 | /cine debug perf cine fightsavings (qb413) | Q2; Q4 but the passes. No errors | Q3 to Q5: the old timer stayed on in all 6 new windows (a swing bar shown only in use, on by default, or secret health), so the look came on top. Knowable before: the offline check pinned that case as "as before" and never asked how common it is. Fixed: the look asks swing bars and draws the curve itself; where the pass is still needed, no look for 5 s |
| 2 | 2026-12-28 | /cine debug perf cine fightsavings (q6cf6) | Q3 to Q6. 8 PASS, no errors | nothing. The name fade fix has no timing of its own (proven offline only) |

Found offline after run 1 (fadecheap): in a fight, a minimap back up within 0.5 s of shrinking stayed small up to 5 s with fix 4. It books its own wake now (ns.SetEntryAlpha). It failed once before run 1 too and was put down to an edit under way; the swing bar's old timer then hid it.

Open, for the next fight run (not worth one alone; card 2026-12-29-fight-look-gaps): does the game ever set a held power bar back up in a real fight, and is it down again within half a second? Offline yes (fight-powerbar).
