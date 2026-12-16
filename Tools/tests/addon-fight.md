# Addon fight meter: test ledger
Goal: the frames on the Addons > Loaded rows are counted while their addon sets the alpha against CineMode's fade; a frame that keeps doing it is followed at once, a row on Addons > Conflicts picks Both (Auto) / Ours / Theirs, the dot's tooltip says the numbers.
Code: Conflicts.lua (ns.NoteAddonFight, ns.AddonFightLines, ns.ForgetAddonFight), Frames.lua (hooks), UI/GridRows.lua (dotInfo), Options.lua (spec), Core.lua (db.addonFights). Test: Dev/AddonFightTest.lua (/cine debug addonfight), offline Tools/offline/addonfights.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | The scan makes a row's frame an entry with addonKey, faded by CineMode, and the stand-in's alpha sets are counted (polled, then hooked)? | forever | YES: scan made the entry, faded, 7 counted, followed at once | q326f step 1 |
| Q2 | A row appears on Conflicts at the 6th, saved, Both, not asked at login? | forever | YES: row saved, Both, not asked | q326f step 1 |
| Q3 | Theirs yields the frame, Both fades it again, no flashes while followed? | forever | YES: Theirs yielded, Both faded again, 0 flips | q326f step 2 |
| Q4 | A frame set every drawn frame is let be (back-off), Ours never? | forever | YES | q326f step 2 |
| Q5 | The dot's hover shows the usual line plus the fight lines (HookScript after the kit Tooltip's OnEnter)? | forever | YES: usual line + 3 fight lines | q326f step 3 (a real hover) |
| Q6 | The row on Addons > Conflicts is drawn, its three buttons work, nothing covers it? | forever | YES: drawn, Both lit, clicks Theirs/Ours/Both took, no overlaps | q38af step 5 |
| Q7 | The dot says "(after a /reload)" when the page isn't made, and the row comes back after the reload? | forever | OPEN: the page was already made in q38af (reload step skipped); why it was made isn't known | q38af step 4 |

## Plan tree
Q5 no (the lines don't show): move the lines into the kit Tooltip call (a function text) instead of a HookScript. Q1 no: log where it stopped (scan, key, fade) and fix there. Everything yes: confirm run is this one; mark steps proven.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-16 | /cine debug addonfight | Q1-Q5 | not covered: the Conflicts page itself (the row drawn with its three buttons) was never opened or shot |
| 2 | 2026-12-16 | /cine debug addonfight | Q6 (qfb3e cancelled by the user, requeued as q38af) | Q7: the page existed already, so the reload step skipped |

## Reevaluation before run 4
- Broke: the plan for Q7 (the page not made, so "(after a /reload)" and the reload step). The page was made at login with Cinematic alone, so the reload step skipped and the hint's path never ran. Why it was made isn't known.
- Unknown: why the Conflicts page was made at login (a saved clash or fight, a conflict row from another file, or an addon on its list); whether the new Auto label shows on the page's button and tooltip in game; whether the new footnote line shows and fits; whether "(after a /reload)" shows when the page is not made (can't be forced in a session where it was made).
- Covers: step 1 now logs the page's state, every conflict row and every saved clash or fight before anything is added (answers why it was made); step 5 checks the three button words (Theirs / Ours / Auto) and shoots the page with the new footnote; the hint's path stays open: it needs a session where the page isn't made, which this run can't make, so it stays an offline-only claim for now.
