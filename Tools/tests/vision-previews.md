# Vision page previews (Vitals, Roll, Quest, Range, Emote, Damage, Duel)

Built 2026-12-11 (session "Visions behavior previews: 7 main tabs"), after Heal Vision's
(8b4e7e08, ledger heal-vision-preview.md). The user approved all seven and
asked for them in one go. Not Card Vision (the user: "Drop the preview"),
not Death or Teleport (their pages are all look).

Code: the shared frame at the end of Visions/HealVisionFrames.lua
(ns.MakeVisionPreview, ns.AttachVisionPreview, ns.RegisterVisionPreview);
each Vision's scene in its own file; the page hookups where each page is made.
Test: /cine debug vispreview (Dev/HealAurasTest.lua), one step per Vision
plus scroll and cost, every step hands off and opens its own page.

## Questions
- Does each preview show at the top of its page's main tab, overlapping nothing, the rows under it?
- Does each scene follow its Vision's real rules for the settings set (per Vision, in its Rules)?
- Is each watched row the page's own, and does pointing at it light its part and change the words?
- Scrolled: held under the path bar, back after, the page as long as before?
- Cost per tick (under 0.2 ms, bytes made)?

## Offline (before run 1)
- luacheck: 0 warnings in 1269 files. kit-names: no clash.
- Each helper ran its Rules on the offline stand-in (forever + retail): 0 FAIL (Vitals/Emote/Damage
  needed GetAlpha/GetMinMaxValues stand-ins that keep values). rangeplaces.lua 31 PASS after the When refactor.
- Offline check.lua: 509 "Vitals theme ... after a Reset" problems, NOT from this work: HEAD alone 0,
  HEAD + this work's Vitals files 0, HEAD + other sessions' uncommitted files (Core, Frames, Changelog,
  LazyPageDefaults, esES, GeneralStyle, StylePages, VisionsStyle, ShoulderCam) 509.
- Menu Lab forever: all 7 pages drawn, no findings on them (32 new elsewhere, other sessions' pages).

## Runs
- qb077 (run 1): 285 pass, 3 fail, 0 errors/blocked. Settled: every rules check of all 7 (Roll grid,
  Quest ticks vs ns.QuestMobsShow, Range When x place vs ns.RangeWhenShows, Emote order/cap, Damage place
  and Count from, Duel cc/instants/result), every watched row is the page's own, placement, pin held/back on
  6 pages, cost of Roll 0.118, Quest 0.041, Emote 0.020, Damage 0.026, Duel 0.014 ms.
  FAIL: vitals 0.248 ms and range 0.226 ms a tick; vitals page 60 px shorter after the pin (484 vs 545).
  Shots caught what checks passed: Emote's stage empty (no card drawn); Vitals shows no edges at 64%;
  Damage on Forever is behind "The game's Damage Meter is off" gate, the held card under the gate box;
  Duel's cc icon blank; Quest/Range units are tiny blocks; Roll cards too small to read; Roll makes
  1220 bytes a tick (FillCard at each pick).
  Fixes (round 2, sent to the builders): each with a check that would have caught it (card visible and
  inside the stage, an edge visible at 64%, the preview following the page's gate, the cc texture set).
- Round 2 findings (checked offline): Emote's paused card sat at its fade-in's 0 alpha (shot 102750);
  why the pointed card's whole area was missing in 102753 is not known (logged next run). Vitals at
  64% is faint by the real rule (level 0.014), and ThemeLook zeroes edges with the page off: the test
  now sets lowHealth on. Duel's cc "blank" is the real cooldown swipe over the sheep (zoomed shot), kept.
  Roll's garbage: Gradient's two CreateColor per FillCard (~1.4 KB each on Forever): fixed in the real
  window too. Menu Lab caught Gradient's SetRGBA on its stand-in colour: guarded.
- q682c (run 2): 235 pass, 9 fail, 1 skip. Settled: every cost under 0.2 ms (Vitals 0.088, Roll 0.056
  with 1 byte a tick, Range 0.078, Quest 0.017, Emote 0.023, Damage 0.010, Duel 0.014); Damage hidden
  behind the meter-off card (SKIP with the reason); Roll cards readable at 0.8; Quest/Range portraits
  read as units (shots 105501, 105509). Fails: 2 test bugs of mine (Rules in a pcall, r:Sleep can't
  yield across it, so Vitals' and Emote's rules stopped midway; Range's first watched part is a When
  pill since another session's place-card redesign), 1 wrong expectation (Vitals edge alpha at 64%:
  level 0.014, alpha 0 is the real rule), 1 real bug (Emote's card shown, 300x102, no rect: never
  anchored after its layout), Vitals page 60 px shorter after the pin again (probe didn't run: the pcall).
- qcab2 (run 3): vitals range emote scroll cost: 152 pass, 4 fail, 0 errors/blocked. Settled: Vitals edges
  (40% in a fight alpha 0.165, 16% alpha 0.85); the rules run to the end now; Range's watched rows are the
  page's own; costs again: Vitals 0.121, Roll 0.055 (1 B a tick), Quest 0.017, Range 0.081, Emote 0.018
  (0 B), Damage 0.014 (9 B), Duel 0.015 ms; the in-step Vitals hold/release on the pin's scroll keeps its
  length (81 = 81). Fails: Range "pointing at Plate" (test: its words with nothing pointed at already tell
  of the Nameplate, its first part on, so "words changed" can't hold; the words are right); Emote's card
  still shown 300x102 with no rect, twice (real, cause not known); the scroll step's Vitals length, 484.44
  vs 537.79 (test: before read from the page canvas's scroll, after from the pin's own).

## Reevaluation before run 4
Broke: nothing in the game; 0 errors, 0 blocked in all 3 runs. Two test checks were wrong (pointing words,
  scroll source), fixed. The Emote card has no rect on screen: real, its cause not known.
Unknown: why the Emote card (and likely its holder) has no rect: its points, its parents and the holder's
  rect are logged now, and Paint puts both back where they go when the card has none, counted ("guard
  fired N"). Whether Vitals' length holds measured on the pin's own scroll, once steady.
- q737f (run 4): range emote scroll: 110 pass, 1 fail, 0 errors/blocked. Settled: Range pointing at Plate
  passes; Emote's card on the stage with a rect (shots 111404, 111407 show it); the pin's scroll is the
  page canvas's on every page. Shots caught what checks passed: Range's stage drew nothing at all (111356,
  111359), where run 3 drew its units (105953). The guard count was cut off the fields line. Vitals:
  545.41 before (steady), 457.17 after, same scroll; the held shot shows blank space under its last rows.
- Note: commit 99995329 (11:07, another session) holds this work except Range's parts.

## Reevaluation before run 5
Broke: Range's stage empty in run 4 (drawn in run 3); Emote's card had no rect in runs 2-3, fine in 4.
  Same kind (a stage part with no spot on screen), moving between runs; cause not known.
Unknown: why a stage part loses its spot; whether setting its points again brings it back (the base now
  does so at each settings read, counted: "stage fixes N"); which Vitals length is the page's (before and
  after, what's lowest, logged).
Covers: every preview step (each now checks every stage part shown has a spot on screen, 3 levels down)
  and scroll; no cost (passed twice).

- qfe9a (run 5): all 7 steps and scroll: 261 pass, 4 fail, 1 skip (Damage: meter off), 0 errors/blocked.
  Settled: stage parts with no spot on screen happen on every page as it opens (Vitals 2, Quest 1, Range 1,
  Emote 1), and setting their points again puts them back: Range, Quest, Emote, Vitals drew (shots 112255,
  112246, 112306, 112225). Roll's (38 parts) and Duel's (10) did not come back and their stages show empty
  (112238, 112319): their parts hang from the stage, the others' from the preview, so the stage itself had
  no spot. Range's stage.1.1.8 (3 levels down) had none: what it is, not known. Vitals' length: its content
  634 tall before and after; only the scroll range moved (545.76, 451.07, against a 553 view), stale as the
  page opens, so the held shot's blank space under the rows is that stale range (owner: the page's scroll
  kit, not this work; a follow-up).
  Changes: Mend sets the stage itself first (SetAllPoints(preview), counted); the test checks the stage
  itself and judges the page's length by its scroll child's height, logging range and view height.

## Reevaluation before run 6
Broke: Roll's and Duel's previews empty (the stage with no spot), Range's one deep part.
Unknown: why stage frames lose their spot as a page opens (the Mend is a repair, not the cause).
Covers: roll range duel scroll.

- qf22c (run 6): roll range duel scroll: 148 pass, 1 fail, 0 errors/blocked. Settled: Roll and Duel drawn
  (shots 112701, 112718); no stage part needed setting again this run (0 fixes, against every page in
  run 5: comes and goes, cause not known); every page's length kept (content height). Fail: Range's
  stage.1.1.8 = the spell icon's holder, one point and no size (sized as it draws, so unsized with that
  look off): sized 140x40 as the live mark. Shot 112704 caught Roll's Rare card lit at the board's foot,
  its title only: the board now slides up to show the card pointed at whole, checked.

## Reevaluation before run 7
Broke: nothing new; Range's sizeless holder and Roll's cut-off lit card, both fixed offline.
Unknown: why stage parts lose their spot on some page opens (the repair holds it; not the cause).
Covers: roll (Rare's card whole on the stage, its own check) and range (every stage part placed). The last
  run, the user's OK: "one more run, then commit".

- q2919 (run 7, last): roll range: 76 pass, 0 fail, 0 errors/blocked. Settled: Rare's card pointed at,
  whole on the stage (shot 113345: the board slid up, the card lit); Range's every stage part placed
  (113350, 113353). Shots reviewed: all 4.
Left open (not this work's to fix here): why stage parts lose their spot on some page opens (Mend holds
  them, counted); the Vitals page's scroll range stale as it opens (blank space past its rows).

Covers (run 4): range emote scroll (no cost: all 7 passed twice; no vitals step: its edges passed, and the
  scroll step measures its length). Only what qcab2 failed, plus the steps they sit in.
