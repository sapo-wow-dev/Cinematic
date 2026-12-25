# Post-mortem: Mock: Personal Resources Style, one page
Date: 2026-12-25. Runs: 4 (budget 3), 3 wasted. Ledger: Tools/tests/personalstylepage.md

## Runs (from the queue's history)
  run 1 qbbaf personalstylepage views controls live cost | why new-question | answers: Do real letters fit and does the stage look like the real display on retail; do the real bars follow and go back | retail DONE pass=17 fail=0 skip=0  WASTED (setup)
  run 2 q6acf personalstylepage views controls live cost | why setup | answers: Do real letters fit and does the stage look like the real display; do the real bars follow and go back | forever DONE pass=17 fail=0 skip=0  WASTED (setup)
  run 3 qeff8 personalstylepage form | why setup | answers: Does the game let the second mana bar be dressed in a form, and does ours stay after it hangs it anew | forever DONE pass=10 fail=0 skip=0  WASTED (setup)
  run 4 qed54 personalstylepage views | why setup | answers: Do real letters fit and does the stage look like the real display on retail | retail DONE pass=3 fail=0 skip=0

## What went wrong
- q9fd3 (taken off, not in the list): the whole test was queued with --class DRUID for one step's sake; the user was on a mage, so "Run all" did nothing.
- qbbaf: the game's Personal Resource Display was off on that character. Its "Turn on" card covered the page in every shot, yet the page's checks passed: they read IsVisible. The real bars' checks were good.
- q6acf and qeff8 are q9fd3 split in two. The history marks them wasted because the next add said "setup"; both answered all they were queued for.

## What would have caught it before the run
- Reading the queue entry as the player: any class can run four of the five steps.
- Running the rehearsal with the game's option off, as a new character has it; ns.GAME_OPTION_PAGES lists the page.

## Changes made because of it
- Dev/PersonalStylePageTest.lua (KeepYours, Open): the display turned on for the run and off after; a covered page fails.
- Tools/offline/personalpage.lua: the rehearsal starts with the display off; "kit ... covered" must fail.
- .claude/skills/test/SKILL.md, "A menu change": seen, not only shown; --class holds every step.

## Cause
cause: setup
