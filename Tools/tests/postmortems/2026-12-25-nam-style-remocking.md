# Post-mortem: Nam style remocking
Date: 2026-12-25. Runs: 5 (budget 3), 3 wasted. Ledger: Tools/tests/namestylepage.md

## Runs (from the queue's history)
  run 1 q506a namestylepage  | why next-build | answers: do all views fit in the game's real letters; is a name on the stage its true pixel size; does Cinematic put a real service NPC's icon in front with the name not moved; does Cancel leave the game's class colors; what does the page cost | forever DONE pass=17 fail=1 skip=1  WASTED (test-bug)
  run 2 qffa1 namestylepage views live gameclass | why test-bug | answers: does Cinematic put a real service NPC's icon in front of the name, with the name down on the plate's edge; can a plate's text be measured here; are all row lines drawn; does Cancel leave the class colors | forever DONE pass=8 fail=1 skip=0  WASTED (test-bug)
  run 3 q67e9 namestylepage live gameclass | why test-bug | answers: does Cinematic put a real service NPC's icon in front of the name; do the brackets match the page; does the page open the first time after Settings was closed on it | forever DONE pass=9 fail=0 skip=0
  run 4 qf1ef namestylepage views live gameclass | why confirm | answers: does the page fit and work on retail in real letters; the icon in front of a real service NPC on retail, the name not moving | retail DONE pass=6 fail=0 skip=1  WASTED (setup)
  run 5 q89c8 namestylepage live | why setup | answers: is NPC Names None the reason no name showed; does the icon sit in front of a real service NPC on retail, the name not moving | retail DONE pass=3 fail=0 skip=0

## What went wrong
- q506a: the NPC step waited 180 s for our names with CineMode off, where the game's full plates stand in their place.
- qffa1: the step took a player's companion ("Other titles"), a kind with no icon, so Cinematic had none to show. The run still paid: it showed two real bugs (a page opened on Show from a closed window; Brackets said Never while names had < >).
- qf1ef: on retail the game's NPC Names was None (the user's choice), and Respect Blizzard's box keeps ours down with it.

## What would have caught it before the run
- Both setup misses: reading what other names tests set first (NamesAloneTest sets CineMode and every Respect box), and the retail config-cache.wtf, where the four UnitName settings were 0.
- The companion: asking the icon table which kinds have an icon.

## Changes made because of it
- Dev/TestSteps.lua, Steps.ServiceNames: one call sets all of it (rows, kinds, Respect box, CineMode) and logs the game's NPC Names. Dev/NameStylePageTest.lua uses it.
- Dev/NameStylePageTest.lua, serviceName need: only a kind with an icon, and its waiting line counts plates, kinds, names and titles.
- Tools/offline/hublasttab.lua and Tools/offline/namethemepick.lua pin the two bugs offline.

## Cause
cause: test-bug
