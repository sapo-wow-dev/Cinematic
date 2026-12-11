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
- qcab2 (run 3): vitals range emote scroll cost, after those fixes.
