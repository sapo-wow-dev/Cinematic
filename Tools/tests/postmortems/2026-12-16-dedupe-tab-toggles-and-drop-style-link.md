# Post-mortem: Dedupe tab toggles and drop style link
Date: 2026-12-16. Runs: 6 (budget 3), 3 wasted. Ledger: (none)

## Runs (from the queue's history)
  run 1 q61d4 foldertabs 2 | why first | answers: Do the HUD sub-tabs (Unit frames, Cast bar, Highlight), Cameras' General tab and the other HUD pages show only the tab's switch with no in-page twin and no style palette, and does the layout look right in the shots? | forever DONE pass=7 fail=0 skip=0
  run 2 q686e foldertabs 2 | why next-build | answers: After the Raid fix, does every HUD section and Cameras show only the tab's switch, no heading twin, no palette, and do the shots look right? | forever DONE pass=18 fail=0 skip=0
  run 3 q861d rangehint 20 24 29 | why next-build | answers: After removing the Range Vision palettes, do the Alerts rows lay out clear (no gap, no overlap) and do the look pages and Click's When still work? | retail CUT-OFF  WASTED (cut-off)
  run 4 q4ea4 rangehint 20 24 29 | why user-redo | answers: After removing the Range Vision palettes, do the Alerts rows lay out clear (no gap, no overlap) and do the look pages and Click's When still work? | forever DONE pass=126 fail=8 skip=0  WASTED (test-bug)
  run 5 qe106 rangehint 20 24 | why test-bug | answers: Does Camera's look popup open again in the rows step, do the Trail page and the picker headings pass now, with the palettes gone? | forever DONE pass=123 fail=3 skip=0  WASTED (test-bug)
  run 6 q1328 rangehint 24 | why test-bug | answers: Does the Trail's style page show when opened first, and if not, why (made, on screen, picked)? | forever DONE pass=62 fail=0 skip=0

## What went wrong
- Run 1 (q61d4) was not wasted but incomplete: its shots showed the Raid heading toggle still up on Party & Raid. The scan and the kit test read only the switch key a tab made by `ns.FolderTabs` carries; a page tab (`ns.PageTabs`, its switch is its page's) carried none, so the Raid tab counted as having no switch and its twin went unseen. Found by opening the shots, fixed before run 2.
- Run 3 (q861d, wasted): queued with no `--client`; the retail game took it first and a `/reload` cut it off, so nothing ran. The user plays Forever mainly.
- Run 4 (q4ea4, wasted): 8 fails, none from the palette removal. Trail (3): the first look's page is built the first time it is shown, and the test read it after a fixed 0.6 s sleep; before, the palette click had built it. The heading check (1) still expected 5 headings when Range Vision has 7 places. Camera's look popup (4 with its knock-on checks) did not open once and passed in run 5: no cause found.
- Run 5 (qe106, wasted): Trail still failed. My wait skipped itself because the look's `made` object already existed from an earlier step; the check had to be "shown", not "made".
- Run 6 (q1328): clean, 62 pass.

## What would have caught it before the run
- Run 1: a scan that counts a page tab's switch too (done as `ns.TabSwitchKey`), and opening the shots before reporting (done; that is how it was caught).
- Run 3: a queue warning when `--client` is left out.
- Runs 4 and 5: reading `ns.OpenRangeLookStyle` (Style/RangeHintStyle.lua) before removing its only caller: it opens the page lazily, so any test calling it cold needs to wait for "shown", not for a fixed sleep or for "made". The stand-in has no layout, so offline could not show it.

## Changes made because of it
- `Tools/testqueue.py:1306`: `add` now prints a note when neither `--client` nor `--needs` names a client (the selftest passes).
- `Options.lua:6697`: `ns.TabSwitchKey(tab)` reads the one key a folder tab's switch flips, for FolderTabs tabs and page tabs alike; `Tools/offline/tabswitchdupes.lua` and `Dev/FolderTabSwitchTest.lua` use it, and the scan fails with the Raid fix switched off (8 findings).
- `Dev/RangeHintTest.lua:2932`: lookstyles waits up to 5 s for the look's page and editor to be shown, and logs made / on screen / picked if not.
- `Dev/RangeHintTest.lua:3040`: the picker heading check counts `#ns.RANGE_PLACES`, not a fixed 5.
- Not made: Camera's look popup failing once (run 4) has no cause; it would need another run to repeat it or a log line in the popup's open path.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: test-bug
