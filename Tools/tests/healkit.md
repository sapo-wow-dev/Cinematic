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
| Q4 | Does Heal Vision stand aside, and come back with the game's frames kept? | forever | Changed 2026-12-17: the default is now Both (fades HealKit's frames); Theirs stands aside. Offline healkit.lua, healkitvision.lua |
| Q8 | Does Heal Vision fade HealKit's party cells by health (rule "health", cell faded on screen), content part left alone? | forever | YES for the rule and the shots (q26d0, qfd56; 051218 up, 051242 faded). Content alpha reads secret: not proven by value |
| Q9 | Do the cooldown icons stay hidden now that their row is never let be (noBackoff)? | forever | YES, 6 icons, most 0.00, no let-be line (q9689, 072543). Before: q26d0/qfd56 FAILED: 5 of 6 icons at 1.00 after "set at more than 30 a second: let be for 5 s" (commit 3043dcef) |
| Q5 | Do the party frames hide and come back in a fight, nothing blocked? | forever | YES (q6eb1, 154218) |
| Q6 | What do PartyFrame and CompactRaidFrameContainer read (shown, visible, alpha, filtered) while HealKit hides them by roleset? | forever | PartyFrame: shown true, visible false, alpha 1, filtered true. CompactRaidFrameContainer: shown false, visible false, alpha 1, filtered true. Neither was being faded by us then (solo, not in a group) (q6eb1) |
| Q7 | Does any other Cinematic feature read differently with HealKit loaded (addon kit)? | forever | NO: of 622 probes only its Conflicts row, the Heal Vision stand-aside and PartyFrame not visible differ, all declared (q75f2) |

Q13 (2026-12-19, a player on v2.1.67, HealKit 1.27.0, "HealKit frames no longer fading"; their log has HealKitParty and HealKitPets at 1.00 after every Calm Timer): with the Party frames row at its defaults, do they fade solo (also with 1.27's portraits), stay up grouped, and fade with Grouped unticked? Step `cine`. Offline healkitkit: yes to all.

Q15 (2026-12-23, a player on HealKit: "an NPC or player targeted brings up my player frame, my party frame stays hidden"): with the Party frames row at its defaults and an enemy targeted out of a fight, does HealKitParty stay faded (no Tar enemy tick), and come up once Tar enemy is ticked on that row? Step `target` (rehearsed offline in healkitkit: yes to both). Tar friendly is the same code path (IsFriendlyShowOn) and isn't run.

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
| 3 | 2026-12-17 | healkit x3 (qfd1e, q26d0, qfd56) | Q8; Q3 regressed (back-off) | Q9: icons let be by 3043dcef |

## Reevaluation before run 4
- Broke: I assumed the icon fail (5 of 6 icons at alpha 1 while their row says hidden) was a test or our fade bug. Runs 2 and 3 read the log: commit 3043dcef lets go of an addon frame set more than 30 times a second for 5 s ("healkitCooldowns's frame (unnamed) set at more than 30 a second: let be"); HealKit sets the icons every frame by design. Run 1's two other fails were test bugs (cell alpha reads secret in game).
- Unknown: Q9 only: do the icons stay hidden (alpha 0, no "let be" line) now that their row has noBackoff? Not known and not tested: a real raid, raid pets, other players' frames; whether content's alpha is untouched (reads secret).
- Covers: this run answers Q9 (the cooldown icons step plus the log's "let be" grep). The not-tested items need a group and can't be had in this run; the rest of the test stays as it passed in q26d0/qfd56.
| 4 | 2026-12-17 | healkit (q9689, Forever) | Q9 (47 pass, 0 fail, 0 errors) | none |
| 5 | 2026-12-18 | healkit solo hovergroup back (q816d, q218d, Forever) | Q10 (B92): HealKitAnchor added by hand is dropped with a line naming row:party (both runs); a Hover Group of Party frames + minimap comes up with the mouse on HealKitParty1 (q218d: minimap 1.00, 4 pass, 0 errors). q816d failed only because the Two versions card was on screen; the step now answers it (Both, put back) | none |
| 6 | 2026-12-18 | healkit solo hovergroup back (q60bf, Forever) | Q11 (B92 picker): HeldMemberRow("HealKitAnchor") = party (pass); the hover and the drop line again pass. 1 fail was a test bug: UIParent holds every faded frame, so it is no negative control | the negative control with WorldFrame |

## Reevaluation before run 7
- Broke: I used UIParent as "a frame that holds no row"; it holds all of them, so HeldMemberRow gave a row. Not a code fault: the picker lists UIParent's children, never UIParent.
- Unknown: whether a frame that holds no row gets nil (WorldFrame). Not known: the picker's click itself (the menu wiring) is read from code, not run.
- Covers: this run answers the negative control only; everything else passed in q218d and q60bf.
| 7 | 2026-12-18 | healkit solo hovergroup back (qec3c, Forever) | Q12: HeldMemberRow("WorldFrame") is nil, the rest as before (6 pass, 0 fail, 0 errors) | none |
| 8 | 2026-12-19 | healkit solo cine back (qc88c, Forever, HealKit 1.27.0) | Q13: YES to all (9 pass, 0 fail, 0 errors; 3 shots opened): solo faded, grouped up, Grouped unticked faded, portraits faded | The player's own case: whether they were grouped, or their Party frames row's ticks (their log doesn't say) |
| 9 | 2026-12-20 | healkit solo page back (q9f20, Forever) | Q14: the Party tab with HealKit and raid-style party frames (the game's answer stood in) reads In use by HealKit / Not in use, and fits (3 pass, 0 errors; shot 082023 opened). Offline partytagmatrix, 8 cells | the other stand-in addons' tags: registered, not run |
| 10 | 2026-12-23 | healkit solo target back (qb153, Forever 71619, The Hall of Thanes, a dungeon) | nothing: CineMode stood off in the instance, HealKitParty at 1 with Tar enemy unticked and ticked | Q15: the step now skips in an instance and checks CineMode came on (test bug) |
