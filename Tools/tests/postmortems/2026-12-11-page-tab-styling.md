# Post-mortem: Page tab styling
Date: 2026-12-11. Runs: 5 (budget 3), 1 wasted. Ledger: Tools/tests/plate-style-page.md

## Runs (from the queue's history)
  run 1 q4133 stylestudio lookc | why first | answers: Are Show, Icons and Style folder tabs on every Nameplate Style tab in game? Is the page free of its own solid ground (no mockSolid), the game's window showing as on other pages (shot without backing)? Do the look tabs stay pills and the stage, cards and settings still fit with the background gone? | forever DONE pass=97 fail=1 skip=0
  run 2 q082c stylestudio lookc | why new-question | answers: Does Default's editor show, just later than 3 s, or not at all? If not, which Style editor is showing instead, and is Default's made but hidden, or not look C? | forever STOPPED pass=0 fail=1 skip=0  WASTED (stopped)
  run 3 q6d7b stylestudio lookc | why test-bug | answers: Which frame hides Default's editor (built, look C, not visible after 6 s in q082c): its first hidden parent and what it is | forever DONE pass=97 fail=1 skip=0
  run 4 qd36d stylestudio lookc | why new-question | answers: L10: after ns.OpenOptions('Nameplate Style'), which page and tile does the hub show instead of Default, was the window open before, and what does the player see (shot)? | forever DONE pass=97 fail=1 skip=0
  run 5 qacfa stylestudio lookc | why next-build | answers: L10: with the fix, does ns.OpenOptions('Nameplate Style') from a closed window show Default's editor in look C, and do the other four tabs still pass? | forever DONE pass=122 fail=0 skip=0

## What went wrong
- q4133 (run 1) did its job (the tab and background fix proven) but turned up Default's editor missing; its verdict said only "editor shows: FAIL", nothing on what was on screen instead. Runs 2-4 were spent getting that picture.
- q082c (run 2) WASTED: the new probe called h:IsShown() on a Style editor host, which is a plain table (Style/Studio/Studio.lua: its frame is h.holder). Lua error at the first line of the probe.
- q6d7b and qd36d (runs 3, 4) each answered one layer (hidden parent = Default's page canvas; then: the window was closed, the hub shows Nameplates > Show). One probe logging all of it would have needed one run, not three.
- The cause (another session's 61dadea3 / 7e096bd8: the left list line's OnShow opening the icon's first tab over a page asked for by name) wasn't reproducible offline: the stand-in fires no OnShow for the line frame, so the offline open showed Default.

## What would have caught it before the run
- The editor-missing verdict logging what IS showing (the hub's tile, the window's state before the open, the hidden parent) from the start: one run instead of three.
- Reading what a host is (Style/Studio/Studio.lua ~1271: a table with IsVisible delegating to holder) before writing h:IsShown().
- An offline check that runs the left list line's OnShow after an open by name, in the same moment: it fails on 61dadea3 as shown by turning the fix off (3 FAIL).

## Changes made because of it
- Dev/StyleStudioTest.lua:885-944 (lookc): any tab whose editor doesn't show now logs the wait, the window's state before the open, each Style editor host's frame (shown, visible, look C) with its first hidden parent named, the hub's tile on the page's canvas and every visible page beside it, and takes a shot with no backing. A miss on any tab is diagnosed in the same run.
- Tools/offline/hublasttab.lua:14 and :119: a clock for the stand-in's GetTime (always 0 before) and a check that a page opened by name keeps that page when its left list line's OnShow runs in the same moment, and a later OnShow still opens the first tab. Catches this bug class offline (proven: fails with the fix off).

## Cause
cause: missed-state
