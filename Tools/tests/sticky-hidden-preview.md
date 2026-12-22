# Sticky preview held for a hidden preview (Papyrus, 2026-12-19)

Range Look Style with a look other than Spell icon picked hides its preview but
not its spot; scrolled, the sticky pin held an empty dark card (unfolded) or a
"Preview" bar (folded). Fix: StylePages.lua UpdateSticky holds only a preview
that IsShown(). Test: `stylestudio stickyhidden` (Dev/StyleStudioTest.lua).

## Runs
- q917b: skipped, the step asked for the lazy look picker before opening the page.
- qfd4a: 2 PASS, but nothing showed the page had scrolled past the spot (empty pass).
- q05e3: FAIL, the picker was nil 0.5 s after the open (the lazy body isn't always built by then).

## Reevaluation before run 4
- Broke: I assumed the lazy page body was built a fixed 0.5 s after OpenOptions; it isn't always, and the first pass proved nothing about scrolling.
- Unknown: (1) does the page scroll past the hidden preview's spot (the step now logs scroll, range and the spot's height over the view)? (2) with that, is nothing held, folded and unfolded? (3) is a shown preview (Spell icon) still held as before (the existing `sticky` step covers it, not run here)?
- Covers: run 4 is the one step, `stickyhidden`, now waiting up to 3 s for the picker; it answers 1 and 2. Question 3 is the existing `sticky` step, queued after it if 1 and 2 pass.

## Later runs
- q3afc (stickyhidden, run 4): 4 PASS; the page scrolled 229 of 230 and 237 of 238, the hidden preview's spot 127 and 135 above the view, nothing held, folded and unfolded.
- q2298 (sticky, run 5): 109 PASS, 1 FAIL, Name Style "back on its page".
- q4b75 (sticky, run 6): the same FAIL with the parts printed: scale 1, pin off, top 0.0 off its spot, parent not the page's home. The preview is back on the tab frame it was adopted onto (Lift's pin.back; Drop puts it there). A test assumption (parent == home), not the IsShown change. DevPinBack now accepts pin.back too; not rerun.

## Reevaluation before run 7
- Broke: I took "parent == home" as the test of "back on its page"; a page that adopts its preview onto a tab frame (Name Style's Look tab) puts it back on that frame, so the check failed with the preview in its place (top 0.0 off its spot).
- Unknown: does `sticky` pass in full (110 of 110) with DevPinBack accepting pin.back? Nothing else is open: stickyhidden settled the hidden-preview fix (q3afc), and q2298/q4b75 showed every other page held and dropped.
- Covers: run 7 is the `sticky` step alone, which answers it; no other question is waiting on a run.
