# HealKit support: test ledger
Goal: HealKit's party and raid frames fade with the rows of the game frames they replace, its extras have a row each, and Heal Vision stands aside on group frames (a player's comment, Forever, 2026-12-12).
Code: Support/HealKit.lua, its line in Conflicts.lua's ADDONS; Dev/HealKitSupportTest.lua (the ready recipe and `/cine debug healkit`); offline: Tools/offline/healkit.lua (the support on the real pass, `without` = HealKit not on), Tools/offline/healkitkit.lua (the test itself). Forever only: not installed on retail.
Notes on the addon: Tools/addon-kit/addons/HealKit.md

## Questions
| # | Question | Client | Answer |
|---|----------|--------|--------|
| Q1 | Is each holder picked up by its row? | forever | YES, all ten (q6eb1) |
| Q2 | Does each stay hidden by its row and come back, its buttons with it? | forever | YES for party, party pets and Quick Buff, seen on screen (154049, 154052). The other seven: their alpha went to 0 and back, but their state drivers had already hidden them again, so not seen (q6eb1) |
| Q3 | Are its cooldown icons found by their fields, and stay hidden while it sets their alpha every frame? | forever | YES, 6 icons, most 0.00 over 2 s (q6eb1, 154109) |
| Q4 | Does Heal Vision stand aside, and come back with the game's frames kept? | forever | YES (q6eb1) |
| Q5 | Do the party frames hide and come back in a fight, nothing blocked? | forever | YES (q6eb1, 154218) |
| Q6 | What do PartyFrame and CompactRaidFrameContainer read (shown, visible, alpha, filtered) while HealKit hides them by roleset? | forever | PartyFrame: shown true, visible false, alpha 1, filtered true. CompactRaidFrameContainer: shown false, visible false, alpha 1, filtered true. Neither was being faded by us then (solo, not in a group) (q6eb1) |
| Q7 | Does any other Cinematic feature read differently with HealKit loaded (addon kit)? | forever | NO: of 622 probes only its Conflicts row, the Heal Vision stand-aside and PartyFrame not visible differ, all declared (q75f2) |

Left as they are by choice (the user, 2026-12-12): its ready check, resurrection and summon marks ignore their frame's alpha and stay visible.
Not covered by these runs: a real raid, raid pets, and other players' frames. Its target, target's target, focus and tank frames were only checked by their alpha, not seen fading with someone in them.

## Plan tree
- Q1 no: the holder is made later than its login; look again when it's made.
- Q2 or Q5 no: log who set the alpha, then follow it.
- Q3 no: read the icon's fields in the log before changing the match.
- Q6: only a difference that matters gets declared or fixed.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-12 | healkit (q6eb1, Forever 71346, druid 39, Stormwind then Elwynn) | Q1, Q3-Q6, Q2 for what shows solo (44 pass, 0 errors, 0 blocked; 4 shots opened) | Q7: the addon kit's run (q75f2), same trip |
| 2 | 2026-12-12 | addonkit HealKit (q75f2, run as one with q2bf6, Forever 71346, Elwynn) | Q7; every HealKit frame on screen covered (rows: 23 pass, 0 fail, 6 can't tell; 0 errors; 9 shots looked at) | none. Can't tell: target, focus and tank frames had nobody in them; its cooldown icons need a cast first (run 1 has them) |
