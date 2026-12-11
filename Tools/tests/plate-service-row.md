# Nameplates: Service NPCs row (2026-12-11)

A unit row under Friendly NPCs on Nameplates > Friendly: friendly and neutral
NPCs whose title fits a kind ticked in the row's own Kinds (plateService<kind>,
mirrored from Names > Friendly NPCs, the user chose own ticks) keep their
whole plate up. Offline: Tools/offline/plateservicerow.lua. In game:
`npctitle place 9` (Dev/NpcTitleTest.lua step "service row").

## Runs

- qe018: only step 1 ran. The step key "service row" was split by the game at
  its space. Fixed in Tools/testqueue.py (a key with a space goes as its
  number; selftest pins it).
- qb2d3: PASS 3/3 (Goldshire smithy): 5 of 5 titled NPCs' plates up, 2 of 2
  guards down, all 5 down with the row off.
- q8432 (own Kinds built since): SKIP, wasted. Step 1 took Ready in an open
  field; the only plate was a boar.

- qc90d: PASS 4/4 (Goldshire smithy, step 1 waited for a titled plate). Row
  on: 6/6 titled up, 2/2 guards down. Own Kinds (plate Vendors and Repair
  off, Names' on): 4/4 vendors down while Names still took them, 5/5
  trainers and the blacksmith up. Row off: 0/8 up. Shots match.
  Seen: <Traveling Ranged Weapon Salesman> fits no kind (Other) on either
  page: "salesman" isn't among the Vendors words.

## Reevaluation before run 4

Broke: q8432's step 1 trusted the player's Ready with nothing near; qe018's
spaced key. Both are test faults, not the feature's. Step 1 now waits until a
titled NPC's plate is up (plates on for the wait) and has no Ready button; a
neutral mob no longer counts as an untitled friendly NPC.
Unknown: whether unticking Vendors and Repair on the plate row only (Names'
ticked) drops vendors' plates in game and keeps trainers'. Offline says yes.
Covers: row on (titled up, guards down), own Kinds (vendors down, trainers
up, Names' row still takes vendors), row off (all down), one screenshot each.
