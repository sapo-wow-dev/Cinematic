# Head sway (the game's head movement settings)

A player's wish (CurseForge, 2026-12-11): head tracking / head sway as in
DynamicCam. Test: `/cine debug headsway` (Dev/ShoulderCamTest.lua).

DynamicCam (MIT, read 2026-12-11): its Head Tracking only sets the eight
test_cameraHeadMovement* CVars, no camera movement of its own; its Dead Zone
option says it needs a /reload to come into effect.

## Runs

- qf975 (Forever, steps 1-2): dance, strength 2 = no change in the bubble's move
  (0.0006 off and on, spread 0.0005); run by eye "Looked the same" (user wasn't
  told what to watch).
- qf711 (Forever, step 2): run at the strongest, told to watch ground and
  horizon: "Looked the same". Rule forever.camera.head-movement-no-sway.
- q6901 (Forever, steps 3-4): strongest, then a reload, then measure.

## Reevaluation before run 4
- Broke: the plan assumed the settings take effect live, as other test_camera
  settings do; DynamicCam's note says at least one needs a /reload.
- Unknown: Q3 does it work on Forever after a reload (q6901); Q4 does it work on
  retail at all, live or after a reload (this run); whether DynamicCam's
  players see sway on retail.
- Covers: steps 1-2 answer live on retail, steps 3-4 after a reload on retail;
  q6901 answers the reload on Forever. Neither can say how sway would feel with
  our own bob: that's a build question, not this probe's.
- q6901 (Forever, steps 3-4): TEST BUG. After the reload every head setting was
  back at its default: the game doesn't keep test_camera settings over a
  reload. Step 4 set only the strength live; dance 0.0013 a frame (Stormwind,
  not comparable with qf975's Elwynn), run by eye "Not sure". Fixed: step 3
  leaves a flag, the settings are written at this addon's ADDON_LOADED (as
  DynamicCam does), step 4 logs what load wrote.
- qa6f5 (Forever, steps 3-4): written at ADDON_LOADED, the values held (strength
  2 read back). Dance 0.0010 a frame, x range 0.20 (Elwynn, as qf975's off
  0.0005-0.0007, x 0.04-0.13); run by eye "Yes, it swayed". So: works only when
  written at load. Rule forever.camera.head-movement-at-load.

## Built (2026-12-11)

Head sway tab on the Shoulder Cam page (Forever), its switch and eight
sliders, written at Core's ADDON_LOADED (ns.ApplyHeadSwayAtLoad), a Reload to
apply line once changed. Offline Tools/offline/headsway.lua ALL PASS (38),
shoulderpage both clients ALL PASS, check.lua clean, Menu Lab: no new
Shoulder Cam findings. In game: headsway steps 5-6 (tab, reload, applied).
Open: Q1 does Strength above 2 sway more; Q2 does 0 written live turn it off.
- qe0fe (Forever, steps 5-6): the feature PASSES: every control on the tab,
  no overlaps, reload owed, shot reviewed (WoWScrnShot_121126_100946: tab,
  eight sliders, Reload to apply); after the reload all eight written from the
  tab (Strength 4), no reload owed. Then TEST BUG: Trial's log line formatted
  a nil value (the feature's own run passes none). Fixed.

## Reevaluation before run 7
- Broke: nothing in the feature; the test's log line assumed every trial sets
  a value.
- Unknown: Q1 does Strength 4 sway more than 2 (the dance read); Q2 does 0
  written live turn it off without a reload; Q4 retail (q4292, still queued).
- Covers: steps 5-6 again answer Q1 and Q2 (step 5 must run first: the stopped
  run put the settings back, and a reload resets the game's values). Q4 is
  q4292's. How it feels is the user's, by playing with the tab.
- q5f46 (Forever, steps 5-6): DONE 6/6, 0 errors. Tab as qe0fe (shot
  WoWScrnShot_121126_101152 reviewed: same layout); all eight written at load;
  dance at Strength 4 = 0.0029 a frame, x 0.115 (Q1: yes, more than 2's
  0.0010); 0 written live = 0.0005, x 0.033 (Q2: off at once, no reload).
  New question: once loaded on, do live raises take effect too (the sliders
  could then apply as dragged)? Untested.
- qd360 (Forever, steps 7-8): DONE 1/1, 0 errors. Loaded at Strength 1: as
  loaded 0.0011, 4 live 0.0008 / 0.0010, 1 live 0.0002 (spread 0.0012); 4 at
  load was 0.0029 (q5f46). Q6: a live raise does not take effect; the tab's
  Reload to apply stays. (A live drop to 0 does, q5f46.)
- q24dd (Forever, steps backsetup + backon, Elwynn): DONE 1/1, 0 errors. Loaded
  at 4: as loaded 0.0012 a frame (x 0.141); 0 live 0.0002 / 0.0006 (x 0.023 /
  0.125); 4 written back live 0.0003 (x 0.015). Q7: once 0 is written live,
  writing the loaded value back does NOT turn sway on again; only a reload
  does. So a Show in row could only turn it off till the next reload. (The
  as-loaded read was under q5f46's 0.0029 at 4, but still 2-4 times off's.)
- Redesign built (2026-12-11, the user picked no Show in row): the switch, an
  always-there reload line under it, then Sway / Fine tuning / Smoothing.
  Offline headsway.lua ALL PASS (sections, line grey/gold, button only when
  owed, no Show in row); Menu Lab Shoulder Cam clean (forever, deDE, ruRU,
  gamepad, retail; ruRU's two findings on other tabs are there at HEAD too).
- qf26b (Forever, step tab): DONE 3/3, 0 errors: every control, the reload
  line, its button and the three headers found, no overlaps, reload owed.
  Shot WoWScrnShot_121126_104813 reviewed: the layout as planned.
- Box removed (2026-12-11, the user: "why the top head sway toggle button?"):
  the tab's own switch (right-click) is its on/off, off to start (Core.lua
  DEFAULTS), headSway no longer read; LazyPageDefaults rewritten (lazyaudit
  --write). Offline headsway.lua ALL PASS, sweep forever 0 new FAIL, Menu Lab
  clean.
- q2edf (Forever, step tab): DONE 7/7, 0 errors: the line follows the tab's
  switch off and on (FlipSettingKey, the right-click's path), no box, no
  overlaps, reload owed (loaded as 5 1 0.3 ...). Shot
  WoWScrnShot_121126_112402 reviewed: tab opens on the gold reload line, then
  Sway / Fine tuning / Smoothing, no box.
- Review (2026-12-11): stays under the Shoulder Cam page's switch (the user:
  "makes sense there"). Fixed: written only once our Shoulder Cam notice is
  accepted, with the game's experimental warning quieted before the first
  write (it ran later, at ApplyShoulderCam); DynamicCam about to load, the
  tab's line says its Head Tracking is used. Engine rules
  forever.camera.smoothing-cvars-standing and walking-cvars-no-steady note their head movement was
  written live. Offline headsway.lua ALL PASS (+4 checks), shoulderpage ALL
  PASS, luacheck clean. Not in game: whether these writes alone ever raised
  the game's warning (the runs all had the notice accepted).
- q4292 (retail, all steps, Eversong Woods, read 2026-12-12): Q4 yes. Written at
  load, the dance read 0.0021 a frame, y 0.085 (off 0.0009 / 0.0003), run by eye
  "Yes, it swayed". Live: dance no clear change, run by eye "More sway with it
  on" but stopped before the end: not settled, kept as needing a reload. 0
  errors. Its 5 FAILs: no Head Sway tab on retail then (tab, reloadask), and
  nothing loaded from its settings (applied, liveraise, backon). TEST BUG:
  applied passed "dance read" on a bubble that never moved (0.0000 twice: no
  dance); it fails now.

## Retail (2026-12-12, the user: "Yes, add to retail")

The two retail gates gone; retail's LazyPageDefaults rewritten (lazyaudit
--write: without it the page's switch didn't gate Head Sway at load, caught by
headsway.lua retail). Offline headsway.lua takes a client, run for both.

## Reevaluation before the retail tab run
- Broke: nothing in the feature; the tab didn't exist on retail.
- Unknown: do the tab, its sliders, the reload ask and the write at load from
  the saved settings work on retail.
- Covers: steps tab, applied, reloadask. Not how it feels.
- qe403 (retail, steps tab, applied, reloadask, Eversong Woods, 2026-12-12): DONE
  18/18, 0 errors. Every control on the tab, no overlaps; all eight written at
  load from the settings; dance at Strength 4 = 0.0021 a frame, x 0.141; 0
  written live = 0.0004, x 0.021 (off at once, as on Forever); the reload line,
  dot, "in use" and our one Reload box as on Forever. Its 4 shots
  (WoWScrnShot_121226_070045 to 070117) reviewed: layout as Forever's. Nothing
  open for retail but live raises, kept as needing a reload.

## Head Sway by zone (2026-12-16, a player's wish: off while housing; session "Sway show-in by zone name")
- q553e, qa945 (Forever, step partial): STOPPED at the second "Say it again" prompt,
  cause not in the log. Their first bubble only: Strength 0.01 live read 0.0008 / 0.0002
  a frame against 0.0018 / 0.0011 as loaded.
- q2998 (Forever, steps backsetup + partial, Elwynn): DONE 1/1, 0 errors. Loaded at 4: 0.0035
  a frame (x 0.144); Strength 0.01 written live 0.0003 (x 0.017); Strength 4 written back
  live 0.0038 (x 0.177); Standing 0 live 0.0003; Standing back live 0.0014 (0.29 of loaded:
  not settled, single read, loaded reads varied 0.0011-0.0035 across runs); 0 live 0.0005
  (off ref). Q1 yes: a tiny NONZERO Strength live turns sway off and the loaded value
  written back turns it fully on again. Only 0 is one-way (q24dd). So a zone rule can go off
  and on with no reload by writing 0.01 and the loaded value. Not tested: retail, the real
  zone change (loading screen), other knobs. Single run.

## Reevaluation before run 4
- Broke: nothing; runs 1-2 (q553e, qa945) stopped at the second "Say it again" prompt, q2998 ran to the end.
- Unknown: does 0.01 live / loaded value back work on retail; does a real zone change keep the written value.
- Covers: Probe A (steps backsetup + partial on retail) covers the first; the second is the step hearth (Forever: 0.01 written, a hearth or portal, settings read back, bubble as left and with 4 written back). Run 4 is hearth on Forever; Probe A is still to queue.
- q4322 (Forever, steps backsetup + hearth, Darnassus to Lakeshire by hearthstone, 1 world load): DONE 1/1,
  0 errors. Loaded at 4, Strength 0.01 written live, then the hearth: all eight head settings read
  back the same after the loading screen (Strength still 0.01). Dance: as left 0.0007 a frame (off),
  4 written back 0.0048 (on; q2998: off 0.0003, on 0.0038). So a loading screen keeps a live write
  and the loaded value written back after it turns sway on. One run, Forever, hearth only (not a
  house, not retail).
- q3a98 (RETAIL, steps backsetup + hearth + partial, Eversong Woods to Silvermoon by hearth): DONE 2/2, 0 errors.
  TEST/QUEUE BUG: steps run in the test file's order, not the order queued, so partial (step 11) ran BEFORE
  hearth (step 12); partial ends with 0 written live, one-way, so the hearth result is void (as left 0.0010,
  4 back 0.0005, no clear difference: sway was already dead). Settings read back unchanged across the
  loading screen (none changed), which is the only part of hearth that stands.
  partial on retail: loaded 0.0012 a frame, 0.01 live 0.0003 (off, = off ref 0.0003), 4 written back 0.0007
  (0.41 of the way: not settled, retail's loaded level is only 4x off and its same-setting spread was 0.0012
  in q4292), Standing 0 live 0.0000 (off), Standing back 0.0012 (on). So on retail the 0.01 off is clear;
  the write back is unsettled. Next: retail `backsetup hearth` alone (hearth's own 4-written-back trial is
  the back-on read).
- q0496 (RETAIL, steps backsetup + hearth, Eversong Woods to Silvermoon by hearth): DONE 1/1, 0 errors. All eight
  settings unchanged after the loading screen. Dance: as left (0.01) 0.0005 a frame (off), 4 written back
  0.0003 (still off; Forever q4322 read 0.0048 there). With q3a98's 0.0007 (partway), two retail reads of
  the write-back both stayed near off (loaded was 0.0012, off 0.0003; retail is noisy). So on RETAIL, 0.01
  turns sway off and a loading screen keeps it, but writing the loaded value back does NOT clearly turn
  it on again: off-only till a reload on retail, on again on Forever. No retail "loaded" trial in this run,
  so sway being on at the start rests on q3a98's 0.0012.
