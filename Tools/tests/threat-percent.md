# Threat percent on the target frame: test ledger
Goal: a Threat percent row in the Target (and Focus) unit frame parts that turns on the game's threat number (threatShowNumeric), apart from the aggro glow.
Code: Frames.lua (FRAMES.ThreatNumbers, ns.ApplyUnitFrameParts, ns.UnitPartsWhy), Core.lua (ns.UNIT_PARTS, defaults), Options.lua (ns.UnitPartLabels, ns.UnitPartRow, ns.CopyTargetParts), Style/StyleOverrides.lua, GameSettingsPage.lua. No migration: the new key starts unticked.
Offline: threatpercentmatrix.lua (192 states each client), threatpercentkit.lua (the in-game test on a stand-in), threatcopykit.lua (the probe).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What draws the number, and when? | forever | UnitFrame_UpdateThreatIndicator: threat warning on, target alive, not "minus", threat not 0; looked at every 0.5 s and on UNIT_THREAT_SITUATION_UPDATE | source: Mainline/UnitFrame.lua 1007-1056, TargetFrame.lua 489-495 |
| Q2 | Which frames? | forever | target, focus and boss frames (showThreat), all from the one setting | source: TargetFrame.lua 38, 972, 1021, 1229; TargetFrame.xml 596 |
| Q3 | Default, per account or character? | forever | 0, account | Tools/engine/api/forever-cvars.txt 1630 |
| Q4 | Does our SetCVar leave the game's kept copy (cvarValueCache) tainted? | forever | NO, clean at once and 1.5 s later; no new field on TargetFrame | run 1, rule forever.cvar.threat-number |
| Q5 | If so, does ClearCache after the write clean it? | forever | not needed (Q4) | run 1 |
| Q6 | Is the setting stopped in fights (secure flag)? | forever | not flagged; a write in a fight itself not tried, and the plan makes none | run 1 |
| Q7 | Where does the tab sit on the user's look? | forever | on top of the name strip, left of the portrait, clear of the name (game look). Cinematic's own shapes: not seen yet | run 1 shot 100426 |
| Q8 | Are the threat numbers secret? | forever | docs: generally not for you against a non-boss; a boss may be. Tainted code comparing a secret errors | source: SecretPredicatesDocumentation.lua; not tested |
| Q9 | Does the row turn the setting on and give yours back? | forever | YES, from off to on and back | run 3 step 1 |
| Q10 | In combat only: is the number up in a fight, hidden out of one, the glow apart? | forever | YES for what we do: hidden out of a fight, let be in one, the glow off apart. The game itself had no number up (Q14) | run 2 steps 1, 3 |
| Q11 | The row ticked or unticked in a fight: does the setting follow, nothing blocked (Q6)? | forever | YES, at once both ways, blocked +0 | run 3 step 3 |
| Q12 | Is the row clear of its neighbors on its page, and its line on Game Settings? | forever | YES, both | run 2 shots 102658, 102704 |
| Q13 | Is the number clear of the name, portrait and level on Cinematic's shapes (Q7)? | forever | YES: game, round, square, Slate, Codex | run 2 shots 102904 to 102919 |
| Q14 | Why was no number up in run 2's fight (setting on, glow up, not hidden by us)? | forever | The game's own rule: while the mob is on you it shows UnitThreatPercentageOfLead and hides a 0; alone on a mob the lead is 0 (tanking true, raw 255, lead 0). The row's tooltip says so | UnitFrame.lua 1031-1052; run 3 step 3 |

## Plan tree
Q4 clean -> write it through ns.ApplyCVarSet as any setting. Q4 tainted, Q5 clean -> the same, plus ClearCache after each write. Both tainted -> written, but the number comes at the next /reload (ns.ReloadOrAsk), as the copy starts empty then.
Q6 flagged -> secure = true on the set (waits for the fight's end).
Run 2: Q11 blocked -> secure = true on ns.threatNumberCVars (the write waits for the fight's end). Q13 over the name on a shape -> move or leave it, the user's call (the tab is the game's). All yes -> done; Q8 stays docs only (needs a boss).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | /cine debug bartaint 6 (q8c32) | Q4-Q7, 3/3 | Cinematic's own frame shapes: the character wore the game's look |
| 2 | 2026-12-12 | /cine debug threatpercent (q83c4) | Q10 Q12 Q13; 11 pass, 3 fail | Q9 Q11: the test never set the user's own setting off first. Q14: the three FAILs took "no number" as ours without asking the game whether it had one. Both fixed |
| 3 | 2026-12-12 | /cine debug threatpercent 1 3 (q84f1) | Q9 Q11 Q14; 13 pass, 0 fail | Not seen: a real number up with the row on (needs someone else on the mob; the user's own first screenshot shows the game drawing it with the setting on), a boss's (Q8) |
