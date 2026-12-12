# Windows clear of the bars: one rule, one sweep (plan, 2026-12-10)

## Why
Windows that come up near the bottom of the screen keep landing on the action
bars, and each case has been patched on its own:
- 427c61f3: game roll frames over moved bars (the game counts only bars in
  their Edit Mode default spot).
- 86c21d91: a bar moved to the top or a side lifted the rolls off screen.
- e9aeb66d: Roll Vision's panel (Popup location Down) hung under the game's
  frames over unmoved bars (Papyrus, Discord, v2.1.49).
- Still open: Roll Vision with Popup location Right / Left sits top-level with
  the game's frames and is taller (272 vs ~60), so it reaches the bars
  (Visions/RollWindow.lua RollsTop, BesideShift). Read from code, unproven.
Only the roll holder knows where the bars are (QoL/CenterPanels.lua
BottomBarsTop, Across). Nothing checks the end result, so every new mode or bar
layout brings the bug back.

## Goal
Every Cinematic window that places ITSELF (not dragged/dropped by the player)
ends clear of the bottom action bars and on screen, in every mode, bar layout
and client; and a check that fails when a new one doesn't.

## Parts
1. **Survey** every self-placed window near the bottom. Known so far:
   - Roll Vision (Visions/RollWindow.lua Place): Down, Right, Left; Separate
     window only before it's dropped; the welcome demo (ns.rollDemoSpot) apart.
   - The game's roll holder (QoL/CenterPanels.lua PlaceRolls): already lifted.
   - Emote Vision card (Visions/EmoteVision.lua: default Y 260, or above the
     speech box via ns.SpeechBehindSpot).
   - Quest Talk bubble and list (Visions/QuestTalk.lua: NO_NPC_Y 0.66,
     questTalkListY 0.46, Home()).
   - Time of day title (Visions/TimeOfDay.lua: TOP on UIParent BOTTOM + y).
   - Cards / letterbox, Text on You, swing timer, cast bars: check, likely
     placed by their own Edit Mode or letterbox rules; list them either way.
   Grep for SetPoint on UIParent BOTTOM/BOTTOMLEFT and on game frames, plus
   every `Place`/`Home`/`Spot` function. Record each as: file, function, mode,
   player-placed or not, can it reach the bars (yes / no / why).
2. **One shared rule**: move BottomBarsTop/Across out of CenterPanels into a
   shared helper (e.g. ns.BottomBarsTop(left, right) in Core or Frames, loaded
   by both modules, works with loadQoL off: see memory module-stand-ins-trap).
   Add ns.KeepAboveBars(frame, opts): after a window places itself, if its
   bottom is under the bars' top (bars under it only, as Across), move it up so
   its bottom is ROLLS_LIFT (15) over them; never past the screen's top (then
   leave it, as today). Not for a spot the player dropped. The roll holder's
   lift keeps its own path (it moves the game's frames, ours follow) but uses
   the shared bar math; ns.RollPanelBottom answers for Down, Right and Left.
3. **One offline sweep** (Tools/offline/, matrix kit Tools/offline/matrix.lua):
   every window from part 1 x its modes x bar layouts (default, moved low,
   top, side, three bottom rows, stance/pet bar) x Drag windows on/off x
   both clients. Each cell: the window's rect vs the bars' rects and the
   screen. FAIL on overlap or off screen. Pins for today's outcomes; the
   cells that change are declared in a fix card (/audit).
4. **One in-game run**: extend Dev/RollSpotTest.lua (reuse, don't add a new
   test file) with a step per window that can be shown hands off, measuring
   its rect against BarsTop(); fold in ledger Q9 (bars at top/side in game)
   and Q10 (the lifted rolls vs the extra action button, encounter bar,
   talking head). Queue it once, Forever; retail if a retail client is up.

## Rules for the session
- Performance line in every change: the rule runs per placing (show, layout),
  never per frame; no tables or strings per call.
- One fix card per behavior change (Tools/audits/), matrix diff vs base clean
  except declared cells; ledger Tools/tests/roll-spot.md updated.
- No phases: build all, one offline sweep, one in-game run, one commit.
- Other sessions edit main in place: commit only your files via a temp index
  (memory commit-temp-index).

## Survey (2026-12-10, built in this session)
"Reach": can the window, placed by Cinematic itself, end on the bottom action
bars (top ~90-140 UI units on a 768-tall UI, ~180 with three rows)?
"Rule": what keeps it clear now. Every row below placed per show or layout
unless noted; the shared rule (AddonSupport.lua ns.BottomBarsTop,
ns.BarsLift, ns.KeepAboveBars) runs per placing, never per frame.

| Window | File: placer | Spot (self-placed) | Player places it? | Reach before | Rule now |
|---|---|---|---|---|---|
| Game's roll holder | QoL/CenterPanels.lua PlaceRolls (SetPoint hook) | game's spot; Drag windows or Roll Vision on: where dropped, else 0.25 W, 0.12 down (was 0.26 / 0.32 till 2026-12-11) | panelSpots.GroupLootContainer | yes (fixed 427c61f3, 86c21d91, e9aeb66d) | ns.BottomBarsTop (bars under it and under Roll Vision's panels); no bars under: the screen's bottom |
| Roll Vision, Down | Visions/RollWindow.lua Place / RollsTop | 8 under the game's roll frames | no (drags the rolls) | yes (e9aeb66d fixed it, Drag windows off) | ns.RollPanelBottom -> PlaceRolls lift; QoL left out: ns.KeepAboveBars(window) |
| Roll Vision, Right / Left | same, BesideShift | beside the game's frames, tops level, 272 tall | no | YES (sweep: over 37, over 71 with stance/pet) | ns.RollPanelBottom now answers (bottom, left, right) |
| Roll Vision, Separate never dropped | same, OwnSpot nil | as Down | rollSpot once dropped | yes (sweep: over 105 with three rows) | as Down |
| Roll Vision, Separate dropped / welcome demo | OwnSpot / ns.rollDemoSpot | the player's / beside the welcome window | yes | player's | not touched (player's spot) |
| Roll Vision, bars at top/side | PlaceRolls | game's spot 35, panel hanging under | - | YES: off the screen's bottom (clamped onto the game's rolls) | floor = the screen's bottom with no bars under |
| Speech-from-behind box + sinking lines | UI/Speech.lua PlaceSpot, OnUpdate | right of the main chat (+12, chat top +30), else middle at 170; lines sink to SINK_FLOOR 10 | speechBehindX/Y | YES: lines sank over the bars (over 46) | box: ns.BarsLift; sink floor: bars' top + 15 (worked out in PlaceSpot, read per frame) |
| Emote Vision card | Visions/EmoteVision.lua Place | above the speech box (default) or own Y 260 | emoteVisionX/Y ("own") | only through the speech box | rides the speech box (kept clear); own spot is the player's |
| Quest Talk bubble + card below | Visions/QuestTalk.lua Place (Home / Opposite) | quest window's top left, or 0.66 H; card 12 under | questTalkBubbleSpot | possible (tall card under a mid-screen home) | KeepClear: ns.KeepAboveBars(bubble, nil, card), not dragged, not over a head |
| Quest Talk list, own spot | QuestTalk.lua PlacePanel | TOP at questTalkListY 0.46 H, content tall | questTalkSpot | yes when taller than ~210 | KeepClear: ns.KeepAboveBars(panel), not dragged |
| Quest Talk over a head | QuestTalk.lua Place (plate) | over the NPC's plate | no | only with the NPC low | not touched (follows the plate) |
| Time of day title | Visions/TimeOfDay.lua PlaceTimeTitle | under the zone text (upper screen) | no | no | none needed |
| Extra quest item button | Visions/QuestItemButton.lua Place | beside the game's bottom stack | no | no (rides the game's stack) | none needed |
| Range Vision hint | Visions/RangeHint.lua | 0.40 H | rangeHintX/Y | no | none needed |
| Damage Vision | Visions/DamageVision.lua | on the damage meter | damageVisionX/Y | only with the meter on the bars | not touched (follows the meter) |
| Cards, lower third | Visions/CombatVision.lua Setup | cardThirdY 0.22 H (~169) | Edit Mode mover | borderline with three rows | NOT changed: open question for the user |
| Cards, subtitle style | same | 0.16 H (~123) | offsets | yes, by design (subtitles) | NOT changed: open question for the user |
| Cards, own bottom bar (no letterbox) | same | the screen's bottom | - | yes, by design | NOT changed: open question for the user |
| Chat Cam subtitles | Camera/ChatCamSubtitles.lua Place | the screen's bottom (UI faded in Ultra) | no | yes if bars stay shown | NOT changed: by design, off by default |
| Flight line, bottom | Visions/FlightLine.lua Place | 0.012 H | cardDepartureLinePlace = bottom | yes, player's pick | NOT changed: the player picked bottom |
| Campfire button | QoL/Campfire.lua | under the cursor | no | yes if the cursor's on the bars | NOT changed: under the cursor by design |
| Game cast bar pushed down | Style/PersonalMana.lua PlaceCastBar | 6 under our mana bar | Edit Mode | small | NOT changed (follow-up) |
| Shoulder Cam frames, manual Height | Camera/ShoulderCam.lua | the player's slider | yes | player's | its tilt drop is floored by its own drive.tilt.BarsTop (not merged: follow-up) |
| Text on You | Style/SelfTextStyle.lua | mid-screen + selfTextHeight | yes | only with a big negative Height | not touched (player's slider) |
| Swing timers, cast bars | Profiles/Layouts.lua presets | Edit Mode layouts | Edit Mode | no (layout presets) | none needed |

Sweep: Tools/offline/windowsclearbars.lua (both clients, qol and noqol).

## Left alone: where each lands (2026-12-10, worked from the code)
Bars' tops in UI units, as the sweep's stand-ins: two rows 104, stance/pet
138, three rows 152 (the user's own setup, run qca50: 134). UI height 768 =
UI scale 1 at 16:9; 1080 = the style lab's.

| Window | Its bottom | UI 1080 | UI 768 |
|---|---|---|---|
| Card, subtitle style (CombatVision.lua 335) | 0.16 H, across the middle, its line under it | the sweep: over 7 with three rows | the sweep: over 9 (two rows, stance), 57 (three rows). FIXED: lifted by ns.BarsLift (fix card 2026-12-10-subtitle-cards-clear-bars.md) |
| Card, lower third (cardThirdY 0.22, x 0.07 W) | 0.22 H, from the left | 238: clear | 169: clear of three rows by 17 (and lifted over a chat it lands on) |
| Card, own bottom bar (place bottom, no letterbox up) | the screen's bottom, bar 54 tall at size 36 | over the main bar, by design | same |
| Chat Cam subtitles (ChatCamSubtitles.lua Place) | at least 12 up, in the bottom bar | over the main bar if the bars show | same |
| Flight line, bottom (FlightLine.lua LOW) | 0.012 H, or the letterbox bar's middle | 13: over the main bar if the bars show | 9: same |
| Campfire button | under the cursor | no spot of its own | - |
| Cast bar pushed down (PersonalMana.lua PlaceCastBar) | 6 under our mana bar, only where the two overlap | depends on where the player's resource display sits | - |

Not known: whether the action bars show while each of these plays (the
flight line shows only with the UI faded, FlightLine.lua header; Chat Cam's
Ultra and the cards depend on CineMode and its Show in rows).
