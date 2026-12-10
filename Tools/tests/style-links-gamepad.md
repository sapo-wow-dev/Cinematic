# Style links with Forever's gamepad UI on

`/cine debug stylelinks` (Dev/StyleLinksTest.lua): each Style page's gear back to its
settings page, each settings page's palette to its Style page.

## Runs
- q225b (2026-12-10, gamepad UI on): 40 pass, 41 fail. 39 FAILs: after the click the window
  still on its Cinematic line, no page up. Tables fixed (Nameplates' palette to Nameplate Quick;
  Nameplate Layout and Quick gears). Commit 5f5676e6.
- qab3d (openprobe): the game runs OpenToCategory and SelectCategory of the asked line, yet the
  line reads Cinematic after; 2 of 9 opens landed; next frame and window-shut-first: none.
- q1b74 (openprobe + SetCurrentCategory stacks): the bounce is the gamepad's SmartNavigation
  selecting the old line's button, its OnSmartNavSelect (Blizzard_CategoryList.lua:196, via
  SecureHelper.lua:214) picking Cinematic again. Engine rule
  forever.gamepad.opentocategory-bounces-back, commit 51dcd5af.

## Reevaluation before run 4
- Broke: I assumed the open path was ours (tables, PageOnScreen); it was the game's gamepad
  navigation undoing OpenToCategory, which only showed once the list's SetCurrentCategory was
  hooked with stacks (SelectCategory's own hook misses a callback the game captured at load).
- Unknown: Does the line's own click (after the bounce) land every link: gears (step back,
  offcard) and palettes (step forward)? Does it leave the left list untainted (no new tainted
  field in SettingsPanel.CategoryList)? Which links are left out (a line with lines under it, a
  line not on screen) and are there any? Why did 2 of 9 OpenToCategory opens stick? Does Escape >
  Options in a later fight stay clean after these clicks?
- Covers: back/offcard/forward answer "lands" and log each click's outcome (ns.lastLinePick:
  landed, clicked, or left and why); taint answers the left list's fields before and after four
  links. Not covered: the 2-of-9 question (not needed once the repair lands) and the later
  fight's Escape > Options (a fight run, 20+ min: only if the taint step finds a new field).
- qfd49 (run 4, Options.lua PickSettingsCategory: the line's own OnClick after a bounce): every link
  landed (27/27 gears, 15/15 palettes, taint step's 4), but blocked +377 (CategoryList.lua:251
  OnSelectionChanged > SmartNavigation:SelectButton refused under our taint, ~8 a link) and the
  left list 373 -> 376 tainted fields. Taken out again (Options.lua back as HEAD). The log's
  "its open landed" lines were the SECOND open of each link (MarkLine, then OpenOptions) writing
  over the first's "bounced, clicked": a per-call outcome must be kept as a list, not one field.

## Where it stands
Any page pick from our code with the gamepad UI on meets the gamepad navigation: from the game's
own (secure) open it bounces back to the old line; from our click it's refused with blocked lines
and list taint. No clean way found. Open: a way that leaves the gamepad navigation untouched.
