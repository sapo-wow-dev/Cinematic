# Auctioneers' names: test ledger

Goal: an auctioneer's name or title shows with Service NPCs' Bankers and
auctioneers ticked, as a banker's does (a French player, 2026-12-11).
Code: Plates/PlateGuild.lua (NPCTitle, TitleKinds, PlateServiceMatch), Effects.lua (PlateAlphasOnce)

## Questions

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does an auctioneer have a title line (tooltip line 2), or is the word only in its name? | forever | NO title: line 2 is "Level 50", the word is in the name | qf223 |
| Q2 | With the player's ticks, does Service NPCs match it and show anything? | forever | NO: match false, name level 0, nothing on the shot | qf223 |
| Q3 | Does counting the name's own Bank word (name shown, as quest givers) bring it up? | forever | YES: name level 1, "Auctioneer Tolon" on the shot | qf223 |

Known from code: Other titles is ticked too, so any title at all would match.
A wrong French word can't be the cause by itself: only no title can.

## Plan tree

Q1 no title: match by the name's words, name shown; Q3 proves it in the same run.
Q1 has a title: Q2's match, row level and plate lines say which gate drops it.

## Runs

- qf223 (2026-12-11, Darnassus, enUS): PASS 1/1, 0 errors. Q1-Q3 answered; the
  player's problem reproduced, the trial (a stand-in in the test) brings it up.

## The fix (2026-12-11, uncommitted)

PlateGuild.lua's PlateAuctioneer: an NPC known to have no title whose name has
the auctioneer word (L["auctioneer"], the English one too in every language)
counts as Bankers and auctioneers, in the Names row (its name shown), the
Nameplates row and the Name Style row. Not the kind's other words: "bank" is in
surnames (Rybrad Coldbank). The name is read once a unit, no garbage per ask.
Offline: Tools/offline/auctioneernames.lua (both clients, every language).
itIT and ptBR words are the usual ones: no list of names to check them by.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q4 | Names row ticked: the name up, no bar? | forever | YES: name level 1, body 0 | q54bf |
| Q5 | Unticked: nothing? | forever | YES: name and body 0 | q54bf |
| Q6 | Nameplates row ticked: the whole plate up? | forever | YES: body 1 | q54bf |
| Q7 | Name Style's Bankers and auctioneers row takes it? | forever | YES: kind Bank | q54bf |

- q54bf (2026-12-11, Darnassus, enUS): PASS 5/5, 0 errors. All three rows on the
  built fix; a Darnassus Sentinel (no title) down throughout. Done in 2 runs.
  Not seen in game: a French client (offline only).
