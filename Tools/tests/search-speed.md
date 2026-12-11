# Settings search speed: test ledger
Goal: the main settings search shows matches at once while the settings pages not made yet are made, makes them faster while it waits, and no page's build freezes a frame (2026-12-11: "calm" showed "Searching..." 9.0 s, 560 frames, 3.1 s of work, nothing shown; Nameplate Quick, Nameplate Auras, Cast Bar Style 108-151 ms in one frame).
Code: Options.lua (lazyPages: PageBuildStep, GuardBuild, Run, ns.MakeLazyPagesSoon's rush; CreateSearch's partial index), Style/Studio/Studio.lua (StyleEditorPage, Body:Draw); offline Tools/offline/lazysearch.lua; in game Dev/SearchSpeedTest.lua (/cine debug searchspeed, hands off).

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Matches shown at once while pages are made? | forever | YES: frame 2, "Searching 67 more pages..." under them (shot) | run 3 (q8474) |
| Q2 | Frames and seconds till every page is made (was 560 / 9.0 s) | forever | 180 frames, 6.10 s with a screenshot taken meanwhile; 2.8 s of work | run 3 (q8474) |
| Q3 | Same matches at the end, best Calm Timer? | forever | YES: 8 matches, best Calm Timer | run 3 (q8474) |
| Q4 | Does SetText fire the box's OnTextChanged? | forever | YES, on the next frame (frame 1), not at once | run 3 (q8474) |
| Q5 | Any page's frame still over 40 ms? Which part of it? | forever | Run 3: Nameplate Quick 116.8, Nameplate Auras 119.1, Cast Bar Style 93.8, Nameplate Style 89.8 ms, each from the editor's tool bar to its first row. Run 4 (stops and marks there): Quick 9.5, Auras 3.8, Cast Bar 8.2 ms, FIXED; Nameplate Style 94.0 ms in its part cards (Studio.lua:499 to 857); new: Self Text Style 120 ms (its start to SelfTextPage.lua:774), Tooltip Style 84, Bubble Style 40, Action Style 32 ms (the look panel, StylePages.lua's footer to its first box) | runs 3, 4 (qa8f3); run 5 marks those three |
| Q6 | Seconds till every page is made, the shot aside | forever | 4.60 s with a 2.8 s screenshot in it (shot and pacing), 177 frames, 2.2 s of work | run 4 (qa8f3) |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-11 | qe876 | none | test-bug: read ns.mainSearchBox before the page that makes it was made (nil for good), its wait had no time limit: hung 7 min, the user stopped it. Fixed: read as it waits, every wait time-limited |
| 2 | 2026-12-11 | qa073, q3982 | none | test-bug: qa073 set the text in the box hidden behind the search icon; q3982 opened it with the icon's click but read the state the same frame (OnTextChanged runs a frame later, Q4). Fixed: OnTextChanged counted, state read 0.4 s later |
| 3 | 2026-12-11 | q8474 | Q1-Q4, Q5 partly | the made lines counted from an index the log's batch trim had moved (14 of 101 found); the seconds bar failed on a screenshot's time. Fixed: lines by time, seconds logged, frames judged |
| 4 | 2026-12-11 | qa8f3 | Q5 for the editor (3 pages fixed), Q6; 6 PASS 1 FAIL, 0 errors | new-question: three other pages over 40 ms (Self Text, Tooltip, Bubble/Action Style) the test only named, not placed (it logged stretches for its four named pages only). Fixed: marks and stops in those three, the stretch logged for every page over 40 ms |
| 5 | 2026-12-11 | q0c42 | Q1-Q3 again (frame 2, 8 matches, Calm Timer); 112 pages (other sessions added some), 246 frames, 3.8 s of work, 7.9 s with a 2.7 s shot | Q5 open: 8 pages 46-158 ms. Self Text Style 158.5 ms after its marks (player model to SelfTextPage.lua:781, unmarked); the editor's "a part card to part cards and title" 32-42 ms (after the card loop); Cooldown Manager / Personal Style options "amount" / "size" 46-48 ms. Frame times swing between runs (Nameplate Quick 9.5 then 46.5 ms): a fixed 40 ms per-page bar is noisy. Post-mortem: Tools/tests/postmortems/2026-12-11-search-performance.md |

## Reevaluation before run 4
- Broke: three runs lost to the test, none to the fix: a value read before the page that makes it (qe876), the player's path skipped (qa073: the box hidden behind its icon), a same-frame read of a next-frame event (q3982). Each now has its guard in the test (read as it waits, the icon's own click, OnTextChanged counted). Lesson: read how the player reaches the control (the page bar's OpenSearch) before writing the test, and never read an event's result in the same frame.
- Unknown: which part of the Style editor's stretch from its tool bar to its first row takes the 90-120 ms in game (offline it's quick: the stand-in's frames cost nothing). Run 4 puts timing marks through it (body made, status, part picker, part cards, first row) and a stop between each, so its made lines name the slowest stretch and show whether the stops split it.
- Covers: Q5 only; Q1-Q4 are proven and stay as checks in the same run (no extra step).
