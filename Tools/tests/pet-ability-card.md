# Pet ability card: test ledger
Goal: a card when your pet (a hunter's beast, a warlock's demon) learns a new ability or rank.
Code: planned in Visions/Cards.lua (the row) and Visions/CardMoments.lua (the event). Probe Dev/PetLearnProbeTest.lua,
offline Tools/offline/petlearnprobe.lua

Decided (the user, 2026-12-26): an option for each moment, on its own:
- You learn one: a hunter picks up an ability off a tamed beast (Q5). Hunters only.
- Your pet learns one: Beast Training (Q6) or a warlock's grimoire (Q3).
So the build must tell the two apart: what comes in Q5 against Q6, not only that something was learned.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the game's "learned" wordings exist (ERR_LEARN_SPELL_S, ERR_LEARN_ABILITY_S, the ERR_PET_LEARN_ ones)? | forever | YES, all five | q0b1a |
| Q2 | Does the pet's spellbook read plain: name, rank, spell ID, icon? | forever | YES, stances and commands listed among the spells | q0b1a |
| Q3 | What comes as a demon learns from a grimoire: a chat line (which wording), an event, only a book change? | forever | "Your pet has learned a new spell: Fire Shield (Rank 1)." (ERR_PET_LEARN_SPELL_S), plain; the book has it 0.1 s later, not in the line's handler | q0b1a, rule forever.pet.learned-line |
| Q4 | What does a plain pet swap look like, and could it be taken for learning (a book that fills late)? | forever | UNIT_PET + SPELLS_CHANGED, a new pet GUID, no learned line: not taken for learning | q0b1a |
| Q5 | What comes as a hunter learns an ability off a tamed beast? | forever | not tested here; second hand: "You have learned a new spell: [Charge].", no rank (a tester's report in OneForAll's notes) | needs a hunter of 10+ |
| Q6 | What comes as a hunter teaches a pet with Beast Training? | forever | open; the game's code opens the trainer window for it (Enum.TrainerType.Pet, Blizzard_TrainerUI) | needs a hunter of 10+ |
| Q7 | Does a new beast list abilities the hunter hasn't learned yet? | forever | second hand: yes (OneForAll's notes), so its book alone can't say "learned" | needs a hunter of 10+ |
| Q8 | Retail: anything to learn? | retail | not looked at in game; the wish fits the old training system, so the card is planned for Forever only | - |

## Plan tree
- Q3 a line: the card goes by the line, its name looked up in the pet's book for the icon and rank. Same path as Q5.
- Q3 no line, the book changes: the card goes by the book, only for a pet out over 5 s and not a hunter's fresh tame
  (Q4 gives the wait, Q7 the reason).
- Q3 neither: the grimoire's own cast (UNIT_SPELLCAST_SUCCEEDED, recorded in step 2), its spell giving the name.
- Q2 secret: the line's own name only, no icon.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q0b1a) | 2026-12-26 | /cine debug petlearn (warlock 16, Stormwind) | Q1-Q4, 3 pass, 0 errors | Q5-Q7: no hunter of 10+; asked Nicki for the chat line in the draft reply |

## Build (the user, 2026-12-26: "Build it"; built, not committed)
- Goes by the chat line. A PET wording = "your pet learns one". ERR_LEARN_SPELL_S / ERR_LEARN_ABILITY_S on a hunter
  with that name in the pet's book = "you learn one" (Q5's wording is second hand; one of the hunter's own spells from a
  trainer isn't in the pet's book). Rank cut off the name for the look-up.
- Icon from the pet's book, read 0.2 s after the line (Q3).
- Forever only. On for new installs, off for players from before (as the boat cards, Migrations.lua).
- Cost: up to four pattern matches per system chat line, only with the card on and a warlock or hunter; nothing per frame.
- Code: Visions/CardMoments.lua (Pet ability), Cards.lua, CardsPage.lua; keys cardPetAbilityOn, cardPetAbilityYou,
  cardPetAbilityPet; petCardOnNewV1 in Migrations.lua; share codes from before 20270116 get it off.
- Offline: Tools/offline/petabilitycard.lua (27 checks; the hunter's lines are stand-ins, Q5-Q7 still open).
- Game: /cine debug cardevents petability (run 2): Q9 does the card draw in the bar with its icon and whose line; Q10 do
  both ticks show, click and write; Q11 does the tick off give no card.

## Run 2 (q41da, 2026-12-26, warlock 16, Stormwind): 13 pass, 3 fail, 0 errors
- Q9 yes: both cards in the top bar, name, whose line, icon. Shots: the icon was half off the left edge (every left
  card with an icon). Fixed in CombatVision.lua; carddrawmatrix.lua now checks icons (1480 cells failed before).
- Q10: the ticks write, but weren't on the page: no card's Options showed since af6a975e (never placed, so never
  measured). Fixed in CardsPage.lua; cardoptionsplaced.lua fails on the old code, passes now.
- Q11 yes: tick off, no card.
- Run 3 answers: Q12 do the Options of Zone, Duel, Flight by boat and Pet ability show, clear; Q13 is the icon whole.

## Run 3 (q17b6, 2026-12-26, warlock 16, Stormwind): 24 pass, 0 fail, 0 errors
- Q12 yes: the Options of Zone, Duel, Boat departure and Pet ability show, nothing over them. Q13 yes: icons whole (8 px in).
- Seen in the shots, not by a verdict: Zone's "Not again within" value ran past the card ("10 s" as "1("). Fixed in
  CardsPage.lua (the stack's own trailing); cardoptionsplaced.lua and the game step now check it.

## Reevaluation before run 4
- Broke: the plan took the page's Options part as already working. It had never shown in game, so each run uncovered
  what the one before had hidden: first the part itself, then a slider value cut off inside it. The step only failed on
  overlaps and cut words, not on a value running past its card.
- Unknown: Q14 is Zone's "Not again within" value inside its card in the game's own font? Q5-Q7 what does a hunter's chat
  line say on learning from a beast and at Beast Training?
- Covers: Q14, by step petability's new verdict and Zone's shot. Q5-Q7 can't be: they need a hunter of level 10 or more
  (Nicki is asked for a screenshot in the draft reply).

## Run 4 (q2da2, 2026-12-26, Forever): 25 pass, 0 fail, 0 errors
- Q14 yes: Zone's "Not again within" value ends 18 px inside the card. Only Q5-Q7 (a real hunter) are open.
