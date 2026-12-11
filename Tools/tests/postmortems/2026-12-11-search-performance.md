# Post-mortem: Search performance
Date: 2026-12-11. Runs: 5 (budget 3), 2 wasted. Ledger: Tools/tests/search-speed.md

## Runs (from the queue's history)
  run 1 qa073 searchspeed  | why test-bug | answers: in game: are matches shown at once while pages are made; how many seconds/frames till every page is made (was 9.0 s / 560); does any page's frame still pass 40 ms (Nameplate Quick, Nameplate Auras, Cast Bar Style were 108-151 ms) | forever DONE pass=4 fail=3 skip=0  WASTED (test-bug)
  run 2 q3982 searchspeed  | why test-bug | answers: in game: are matches shown at once while pages are made; how many seconds/frames till every page is made (was 9.0 s / 560); does any page's frame still pass 40 ms (Nameplate Quick, Nameplate Auras, Cast Bar Style were 108-151 ms) | forever DONE pass=2 fail=1 skip=0  WASTED (test-bug)
  run 3 q8474 searchspeed  | why test-bug | answers: does SetText fire the box's OnTextChanged (now or a frame later); then: matches at once while pages are made, seconds/frames till all made (was 9.0 s / 560), any page frame over 40 ms | forever DONE pass=7 fail=1 skip=0
  run 4 qa8f3 searchspeed  | why new-question | answers: Q5: which stretch of the Style editor's first build takes the 90-120 ms frame on Nameplate Quick/Auras/Style and Cast Bar Style, and do the new stops bring every page's frame under 40 ms; Q1-Q3 checked again | forever DONE pass=6 fail=1 skip=0
  run 5 q0c42 searchspeed  | why new-question | answers: Q5: do the new stops bring Nameplate Style, Self Text Style, Tooltip/Bubble/Action Style under 40 ms, and if not which marked stretch (a single game call such as the player model can't be split) | forever DONE pass=6 fail=1 skip=0

## What went wrong
- qe876 (replaced, not in the history above): the test read ns.mainSearchBox before the page that makes it was made, so nil for good, in a wait with no time limit: 7 minutes until the user asked.
- qa073 (wasted): SetText on the main search box while it was hidden behind its search icon: no search started; the test then called "never started" "finished in 0 s".
- q3982 (wasted): the box opened with the icon's click, but its state read the same frame as SetText: OnTextChanged runs a frame later.
- q8474: the made lines were picked from a log index the log's batch trim had moved (14 of 101 found), and a seconds bar failed on a screenshot's time.
- qa8f3, q0c42: real new questions (where each page's long frame goes), but each run only placed the pages it already named; q0c42 also showed the frame times swing a lot between runs (Nameplate Quick 9.5 ms in qa8f3, 46.5 ms in q0c42; pages 101 then 112 as other sessions added some), so a fixed 40 ms bar per page is noisy.

## What would have caught it before the run
- qe876, qa073: reading how the player reaches the box (Options.lua's MakePageBar: the box hidden till OpenSearch) before writing the test; the offline stand-in fired OnTextChanged by hand, so it never showed either.
- q3982: no rule said when OnTextChanged runs after SetText; a probe counting it in run 1 would have settled it.
- q8474: the kit's log reading by index; reading by time from the start.
- qa8f3/q0c42: logging every slow page's where (not just the named ones) from the first measuring run.

## Changes made because of it
- Dev/TestKit.lua:1325 `Run:Type(box, text, label)`: types into an edit box, FAILs at once if it's hidden ("open it as the player does first"), and comes back only once its OnTextChanged has run (2 s at most, else a FAIL). Not yet used in a run (new).
- Tools/engine/rules/ui-frames.lua rule `forever.editbox.settext-ontextchanged-next-frame`: SetText's OnTextChanged on the next frame, nothing on a hidden box (proof q8474, q3982, qa073).
- Dev/SearchSpeedTest.lua: every wait time-limited; the box opened by the icon's own handler; done = searching seen then not; made lines read by time; the where of every page over 40 ms logged; seconds logged, not judged.
- Options.lua ns.PageBuildMark + the made line's "slowest marked stretch": the next slow page names its own stretch in one run.

## Cause
cause: test-bug (runs 1-3), new-question (runs 4-5)
