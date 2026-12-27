# Roll Vision takes over the game's roll window: test ledger
Goal: need / greed / pass on Roll Vision's own cards, the game's roll frames out of sight (asked 2026-12-27, Papyrus, Discord)
Code: Visions/RollButtons.lua, Visions/RollWindow.lua, Visions/RollPage.lua; tests Tools/offline/rolltakeover.lua, Dev/RollLookTest.lua (step takeover), Dev/RollSpotTest.lua (step takeover, the probe)
Setting: rollTakeOver, off by default (the user, 2026-12-27: "an option so i can play around with it")

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | May an addon call RollOnLoot / ConfirmLootRoll and read the roll? | forever | YES out of a fight, nothing blocked (made-up roll). In a fight: not run | run 1, q4670 |
| Q2 | Can the game's roll frames be put out of sight and brought back with nothing blocked? | forever | YES, all four, not protected (out of a fight) | run 1, q4670 |
| Q3 | Is the item in the loot history as the game asks you? | forever | YES in 4 of 4 real rolls (15 to 18): one unfinished drop at START_LOOT_ROLL each time; on roll 18, a boss drop, the history named the item and showed everyone still choosing | log 2026-12-16-forever-log-9b4948c9 |
| Q4 | Which history drop belongs to which roll? | forever | no shared number documented (START_LOOT_ROLL's lootHandle: meaning not known). By item link; two of the same item up at once need care | source: LootDocumentation.lua, LootHistoryDocumentation.lua |
| Q5 | Bind on pickup confirm | forever | the game's own CONFIRM_LOOT_ROLL popup, shown off its own event, not by the roll frames | source: GameDialogDefs.lua:71, EventImplementation.lua:240 |
| Q6 | Gamepad UI | forever | the game lists rolls in its own controller list; leave that alone | rule forever.gamepad.roll-list |
| Q7 | A real roll picked on our card | both | open: needs a group and a drop | after the build |
| Q8 | Q1 and Q2 on Retail | retail | open | after the build |
| Q9 | Do the buttons, their art and the name fit on both looks, and does the page's row fit? | forever | open | run 2 |

## Plan tree
Q1 yes -> buttons on our cards. Q1 no -> not possible, keep the panels beside the game's frames. Q2 no -> buttons only, the game's frames stay.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-27 | rollspot takeover (q4670) | Q1, Q2: 9 pass, nothing blocked | Q7: no real roll solo; Q8: Forever only |
| 2 | 2026-12-27 | rolllook takeover | q6f18, 25 pass: buttons, art, a press and the page's row right on both looks. Shots showed two flaws, fixed: Classic's name box 4 px under the dice, no time bar in the page's picture | Q7: no real roll solo; Q8: Forever only |
| 3 | 2026-12-27 | rolllook takeover | q2ac8, 28 pass, 2 fail: box clear, picture's time bar there. The 2 fails: the test read GetNumLines, which counts cut lines too; the shot shows two lines. It also showed a real flaw: Classic's long name a line too low | run 2's samples had only short names |
| 4 | 2026-12-27 | rolllook takeover | qcb7c, 30 pass, 0 fail, no errors: a long name's two lines sit inside the name box on both looks (24 of 33 high). Q9 answered | Q7: needs a group and a real drop; Q8: needs Retail |

## Reevaluation before run 4
- Broke: the samples in run 2 had only short names, and run 3's check read GetNumLines, which counts cut lines too; its shot showed two lines, but a line too low on the Classic card.
- Unknown: does a long name now sit inside Classic's name box, from the top? Does a real group roll work, in a fight too (Q7)? Does it work on Retail (Q8)?
- Covers: the takeover step answers the long name on both looks (measured, and shot). Not Q7: it needs a group and a real drop. Not Q8: it needs the Retail client. Offline has no text layout, so it can't answer the first.
