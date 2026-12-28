# Craft Vision (Dev/CraftVision.lua, test `craftcast`)

| run | what | result |
|---|---|---|
| q6394 | probe: craft events | wasted (test bug: waited on an instant cast) |
| q28ab | probe: craft events | 5/5 pass: CRAFT_BEGIN, START with length, SUCCEEDED + STOP, recipe known |
| q949f | Craft Vision built | ran the OLD test (1 of 1 step): the game was not reloaded after the build, so none of it was tested |
| qd71c | same, after a /reload | ran the old test again (1 of 1 step): my edit of Dev/CraftCastProbeTest.lua never applied (a Python replace matched nothing and I didn't check). WASTED (test-bug, mine) |
| q0c59 | the test edit now in the file (checked: luacheck, grep) | 17/17 pass. Shots: Alchemy, Jewelcrafting, Engineering, Tailoring good; hands spot right on a 3440x1440 screen (50% across, 57% down on the torso); Enchanting circle too low (77% vs feet at 66%); Cooking weak; Blacksmithing not seen (no strike caught, mount in the way); Inscription glyphs there but tiny and far from the hands. Real craft (Bolt of Linen Cloth): CRAFT_BEGIN, Tailoring read (parent 197), drew up to 26 |
| next | fixes: Cooking brighter, Enchanting circle to the feet and bigger glyphs, Inscription bigger and closer, Blacksmithing strike window longer + a second shot, Engineering a second shot | queued |
| q0a5a | the fixes, looks only | 10/10 pass. Shots: Cooking (glow, steam, embers), Blacksmithing (second shot: burst and sparks), Enchanting (circle at the feet) and Engineering (rings, ticks) read well; Inscription showed ONE glyph only: 11 of the 22 rune cells are dim (mean 3-7 against 22-53) |
| next | Inscription (and Enchanting) draw only the 11 bright glyphs, brightest first | queued |
| qf2a8 | bright glyphs only | 10/10 pass. One bright gold glyph blob left of the character; a zoom showed 3 glyphs (0-2) piled on top of each other (they were born 0.55 s apart on a narrow arc, size 0.16 of the screen), none of the later ones born yet at the shot |
| next | Inscription: a wider arc (0.2), glyphs born every 0.35 s, size 0.12 | queued |
| next (run 9) | Leatherworking and First Aid looks, per-client look lists, Show for ticks, Craft Vision page (Visions > World): steps `looks` (this client's looks, a shot each), `page` (opens, a shot, a tick each), `craft` (one real craft: a Linen Bandage if you have First Aid, else anything) | queued below |
| q7d61 (run 11) | newer game textures in nine looks (spirals, soft stars, ribbons, gold dust from three sheets), `looks` only | 10/10 pass, 0 errors. Pool peak 29 of 64. Shots: Alchemy, Enchanting, Tailoring, Leatherworking, First Aid read well; Engineering's squashed spiral hardly showed; the dust strip was too tall (specks up the building) |
| qcff9 (run 12) | Engineering spiral unsquashed, dust uses the middle 40% of its strip, `looks` only | 10/10 pass, 0 errors. Engineering's spiral shows in the dial; the dust is embers round the character. Still untested: other clients, a real First Aid or Leatherworking craft, an interrupted craft, zoom |

- Result (qd20d, 2/2 pass): nothing reads the animation. A model's calls naming one are CreateAnimationGroup, FreezeAnimation, GetAnimationGroups (nil), HasAnimation, PlayAnimKit, SetAnimation, SetSequence, SetSequenceTime, StopAnimKit, StopAnimating: no getter; no global either. The model beside the player stayed idle (it does not mirror). The real character (First Aid, from behind, weapon on its back) raised both arms with the hands together in front of the chest, then stood idle after.

- Result (q7b31, 6/6 pass): in the front view 78 raises both fists to the chest with elbows out, but the face is wide open (a shout) and the body is squashed shorter: an emote, not a craft. The effect sits on the hands. 73 was not tried; from behind it looked alike.

- Result (q5002, 6/6 pass): no model; the picture was blank at rest and the look about 60 px across in a 555 px card.

- Result (q53a9, 6/6 pass): the look scaled 1.7 times, alone, no icon: inside the card, on the glow, a third of the card wide; at rest a blank glow.

- Result (q1998, 12 pass, 4 fail): the page step passed: two columns fit (Leatherworking, eye, switch, divider), hide cast bar off by default. The craft step got a Disenchant cast (no CRAFT_BEGIN): setup waste.

- Result (q6ebe, 9/9 pass): a real Bolt of Linen Cloth craft: Tailoring look, drew up to 26; with Hide cast bar on, the bar was at alpha 0 while the look showed and back at 1 after. 0 errors.

- Result (q1022, 15/15 pass, 0 errors): alchemy fog green and soft, weaker, reads as fog; cooking 11 pieces but only a faint warm glow and a few embers at the world size; leatherworking 33 pieces: the seam of stitches and the ring and flash show, but the stitches read as arrows or comets (the streak texture has a bright head, and the craft was mirrored so they pointed down-right) and the tan dust is barely visible.

- Result (q0cae, 15/15 pass, 0 errors): leatherworking 37 pieces: the stitches now read as thread dashes along the wobbly seam, the needle glint and the thump ring show, a warm dust haze is there but faint; cooking 12 pieces: two tall golden columns off to each side of the character, reading as light beams more than heat.

- Result (q313c, 15/15 pass, 0 errors): cooking is one warm glowing haze over the character's torso, no beams (a little strong: it reads as the body glowing as much as heat); tailoring's ribbons and stitch line now sit at the shoulders and hands.

- Result (qf04d, looks, 0 errors): the base look by quality now shows mid-craft. Rare: the spiral with a few blue sparkles, hardly changed. Legendary: brighter, the green leans yellow, about eight orange motes scattered round the character; no ring. A quiet step up, as the mock. Only alchemy seen; finishing and other looks not opened.

- Result (qf8cf, 28/28 pass, 0 errors): a real Bolt of Linen Cloth craft had its item quality at the first frame (1, the made item's 1), so GetRecipeOutputItemData works at CRAFT_BEGIN on Forever (only a common item tried). But the quality shots at 3 and 5 showed the FINISH, not the base: an earlier demo's timer ended the next demo early (bug in CraftVisionDemo, mine, pre-existing, hidden before because each look ended with a 1.5 s sleep). Common mid-craft was fine: no extras.

## Result of runs 71-73 (`held`)

Run 73 (qad30): 9/9 pass, 0 errors. The camera stayed in front after a craft (zoom 4.20 held), a second craft kept the same script (no new swing, no zoom change), a standing jump was seen by the JumpOrAscendStart hook (IsFalling true, no PLAYER_STARTED_MOVING) and the script went to its ending: zoom 5.91 then 9.00 three seconds later, the window back. Shots opened: in front, and behind and out after the jump. Runs 71 and 72 were cut short by test bugs (an unseen prompt; a stale jump check).

## Far-out crafts (`farcam`, 2026-12-27)
A player's two clips: the camera swings to the front but runs in past 4.2 yards, into first person from far out (and stays there for the rest of the craft), to about 1.5 yards from mid range. Our runs all began near 8 yards.
Idea (offline only so far): the game keeps an ask going for its yards / the zoom speed set as it was asked, at whatever speed is set since. The script zoomer asks at 0.4, then raises the speed to 45. A scratch copy of the camera simulator with that rule: 28 and 39 yd end at 0.00 by about 1.25 s, 15 yd near 1, 8 yd at 3.1 to 4.2; asked every frame (as with the Shoulder Cam's height on) all end at 4.20 to 4.22. The stock simulator lands every one, so it can't show it.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| F1 | Does an ask at 0.4 run past its yard once the speed is raised to 45? | forever | Not here: all four 1 yd asks landed in one frame, nothing left to run on. OPEN for an ask that glides (q2a1d and qf433 each had one 1 yd ask glide, others alike landed at once) | q86e8 |
| F2 | Does the craft camera from 8, 15 and 38 yd run past 4.2, asked 10 times a second? | forever | NO in this run: 4.20 from all three | q86e8 |
| F3 | Does it land from all three asked every frame? | forever | YES: 4.22, 4.20, 4.22. Safe, but not shown to cure the player's case | q86e8 |
| F4 | Does the way back out land too? | forever | YES, within 0.02 yd | q86e8 |
| F5 | What makes the game glide an ask instead of landing it at once? | forever | open: not size or speed alone. Known overshoots: running (q9012), mouse held (q4561) | - |

Run q86e8 (2026-12-27): 18/18 pass, 0 errors, both shots right. Not reproduced here; the player's cause is not proven. Next: their `/cine debug zoomtrace` and `/cine log` right after it happens (asks against movement).

### The safeguard and the every-frame zoom (2026-12-27, card Tools/audits/2026-12-27-zoom-too-close.md)
Built: a script's, quest or chat camera's zoom in that runs in over half a yard past its goal is brought back out (ZoomGuard.lua CatchZoomIn, WatchZoomIn); scripts ask their zoom every frame. The `farcam` step now shoves the camera in on purpose.
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| G1 | Left alone from 15 and 38 yd, does it still stop at 4.2 with no false catch? | forever | YES: held 4.21, no catch. But the zoom itself came short: see G6 | qcb4b |
| G2 | Shoved to about a yard mid path, as it settles and after it stopped: does the game bring it back to 4.2? | forever | YES: 4.19 / 4.20 / 4.18 (mid and end within a tenth of a second or two, after: about a second) | qcb4b |
| G3 | Does your own scroll after it stay? | forever | YES: 4.20 to 2.70, stayed | qcb4b |
| G4 | The quest cam's zoom shoved: back to its goal? | forever | YES: 1.00 back to 5.00 | qcb4b |
| G5 | What does one zoom ask of ours cost? | forever | 0.011 ms (100 in 1.118 ms), our hooks included | qcb4b |
| G6 | Asked every frame, do all the yards arrive? | forever | NO: 154 asks from 38 yd landed 1.93 short of 35.70 asked: a stop of ~0.5 s at 6.1, 4.2 only at 2.6 s, and the way back ended at 36.58 for 37.98. No rounding rule fits every zoom (exact, float32 cut, double cut tried): why is open. Fixed by asking again for what went missing (StepZoom, ZOOM_CHECK) | qcb4b |
| G7 | With that: no stop on the way, there by about 1.6 s, back where it began, still caught when shoved? | forever | NO: from 38 yd one of two swings stood still 0.49 s at 5.9 (4.2 at 2.42 s) and both ways back ended short (36.46 and 36.87 for 37.98); from 15 yd right both ways, still caught when shoved | q7deb |
| G8 | How does the loss go? | forever | A share of what's asked, 6 to 8 in a hundred at full speed (0.22 and 0.26 yd in a tenth of a second at 31 to 35 yd/s), from 15 yd about as much in all (0.73 of 11.5). The re-ask gave up over 0.17 to 0.19 a tenth: the fast stretch was left out | q7deb |
| G9 | With up to 15 in a hundred asked again (taken back if it was only late): no stop in or out, back where it began? | forever | YES, 20 of 20: from 38 yd twice 4.20 and 4.21 after 1.38 s, never standing still, back at 37.97 both times (began 37.98, 37.97); from 15 yd 4.23 and back at 14.94; shoved to 0.86 it was at 4.19 within a tenth of a second or two. About 1.3 to 1.7 yd of each 34 were lost and asked again | qdc1b |

### Reevaluation before run 4 of the zoom fix (after q86e8, qcb4b, q7deb)
- Broke: q7deb's re-ask was right in the simulator only because its loss was a fixed fiftieth an ask; the game loses a share. q7deb also ran before the release audit's three fixes (saved view, Cinematic off mid-scene, scroll past a quest zoom's goal), which are offline only.
- Unknown: does the game's loss stay within 15 in a hundred the whole way, in and out, from 38 yd; does the safeguard still catch a shove on the final code.
- Covers: `farcam` answers both, and now watches the way back too, with the zoom and what was asked each tenth of a second, so a miss shows where. Not covered: why the game loses yards, retail, the player's own case (not reproduced).


## Reevaluation before run 80
- Broke: nothing in game (run 79, `show`, 7 of 7, its shots right). The user (2026-12-24): `/cine debug craftsreal` should be the same show as `/cine debug crafts`, but each beat waits for a real craft.
- Built: the recording uses the show's beats: all ten professions on any client (Inscription and Jewelcrafting too), the title card instead of the plain line, and each beat's skill-up, x3 or three items on the real craft. A finished craft moves on, a cancelled one repeats, the last ends it. The old plain text and its "Epic | 1 of n" words are gone. Offline: craftvision.lua ALL PASS both clients.
- Unknown: a real craft (linen bandages) playing Alchemy's look with its title card, the card fading with the real finish, and its moving on to Blacksmithing.
- Covers: `record` (one real craft: the first look, the card, the move to step 2). Not covered: the extras on a real craft (offline only), a cancelled craft in game.

## Reevaluation before run 79
- Broke: run 78 (q1b58) passed 7 of 7, 0 errors, and its four shots showed the title card right (icon in a round box, name in gold, top centre; the camera in front; Inscription's runes, Jewelcrafting's sparkles). But three of the shots were taken before the finish: no "Skill up +1", no x3, no item row. The step's wait took the caption's text being set as its being up; the caption fades in with the finish. Test bug, mine.
- Built: the show's state also gives the caption's alpha; the step waits for it, then a second more, so the +1, the count and the three items are in.
- Unknown: the three finishes as drawn under the card (the +1 rising, x3, three items) on the real screen.
- Covers: `show` again, the same four shots.

## Reevaluation before run 78
- Broke: nothing in game (run 77 passed 20 of 20). The user (2026-12-24) asked for the demo command to show off Inscription and Jewelcrafting, a nicer profession text, and the skill-up, several items and x3, to post on Discord. Mock: Tools/craft-demo-title-mock.html, A (icon beside the name).
- Built: `/cine debug crafts` is a self-playing show (no crafting): ten beats in the page's order, any client; a title card (the profession's icon in a round box, its name large in gold, a caption under it for the beat); Blacksmithing, Tailoring and First Aid carry a skill-up, Jewelcrafting and Leatherworking x3, Inscription and Cooking three items. The old real-craft recording is `/cine debug craftsreal`. Offline: craftvision.lua ALL PASS both clients (six show checks).
- Unknown: how the card looks on the real screen (size, the round icon box, the caption's place and colour, the fade); that the camera in front and the edge play under each beat as in a real craft; Inscription and Jewelcrafting's looks and finishes on Forever.
- Covers: new step `show` (a shot of Alchemy's card, then Blacksmithing's skill-up, Jewelcrafting's x3, Inscription's three items). Not covered: retail, the whole ten-beat run by eye (the user records it).

## Reevaluation before run 77
- Broke: nothing in game. The user asked (2026-12-24, /perf) that Craft Vision does nothing while off and only answers events while on. Found: its craft, cast and skill-up events (ten) were listened to even with the page off, so every player cast reached the handler for nothing.
- Built: the events listen only while the page switch is on (events.Sync: on the page switch, at login, and in the loop's once-a-second check; never dropped while a craft shows). Offline: craftvision.lua ALL PASS both clients (all ten listened to on, none after turning it off again).
- Unknown: that a real craft still starts after the page is turned on in the real menu (the switch callback and the 1 s check are the only ways the events come back).
- Covers: `craft` (the step sets the page on, then crafts; the events must be back in time).

## Reevaluation before run 76
- Broke: the user (2026-12-24): in several crafts in a row the screen edge fades out and in after each one; it should stay up through all of them. Cause: each craft is its own run, Stop() hid the edge and the next run ramped it in from nothing.
- Built: the edge is one thing across crafts (Edge.Run / Stop / Drive): up with the first, kept through the finish and between crafts, let go 1.5 s after the last (0.3 s after a cancelled one), 0.8 s out. Offline: a check of two crafts in a row (lowest alpha 1.00 of 1.00), held after the craft, gone after the last.
- Unknown: the real gap between two queued crafts in game (the 1.5 s hold is a guess from the finish length); the swell timing across crafts. The run is a single craft: it can only show the edge still comes in and is gone after it.
- Covers: `craft` (one craft; the edge gone 14 s after it). Two crafts in a row are offline only.

## Reevaluation before run 75
- Broke: run 74 (qa2be) passed 39 of 40, 0 errors. The one FAIL: "put back after the craft (zoom 4.2, was 7.8)". Stay until you move is on by default and holds the camera after a craft by design; the craft step never turned it off. Test setup, mine.
- Built: the craft step sets craftVisionStay false (the held step checks the hold). No game code changed.
- Unknown: nothing new; the page shots (General, + More, the list, a frame added) and the mid-craft shot (cast bar gone, camera in front) all read right.
- Covers: `craft` only (page passed).

## Reevaluation before run 74
- Broke: nothing found in game. The user asked for Craft Vision's menu like Tint's and the frame hider (plans Tools/craft-vision-menu-v3-plan.md, Tools/frame-hider-plan.md). Run 73 (qad30) passed 9 of 9 on the old settings.
- Built: Focused Crafting is split into Camera, Stay until you move and Screen edge (craftVisionCamera / Stay / Edge, all on); the cast bar and profession window it hid are the frame hider's list for "craft" (Visions/FrameHider.lua: alpha 0, put back only if still 0, a search, Pick with mouse); Strength is one slider in General (craftVisionStrength); + More folds Camera, Stay, Edge, Each craft differs, Show every profession. Offline: craftvision.lua ALL PASS both clients (the Focus checks now read the new keys; Stay off added), framehider.lua ALL PASS both clients. Menu Lab 0 new on both clients, the upgrade check keeps its 28 other-session FAILs.
- Unknown: the page as drawn in game (General card, the list opening under Hidden while crafting, + More); that the hider hides the real cast bar and profession window in a real craft and puts them back; the search listing real frames (Bags and the rest) and Add through the box; Stay greyed while Camera is off by a real click. Pick with mouse (needs a click on a frame, not self-running) is not in this run.
- Covers: `page` (opens, shots with More and the list open, a frame added and reset, the Stay click) and `craft` (one real craft: the look, the swing, the bar and window hidden then back).

## Reevaluation before run 73
- Broke: run 72 (q7a53, `held`) passed 7 of 7 verdicts, then the jump wait never ended (user skipped it). The second craft kept the same camera: no new swing, zoom 3.17 before and after, front 1, held again after it; shot opened (run 71's, same camera). Test bug: the jump's check included `moved`, set true by the user's walking at the start, so it read as already true and waited for a change that never came. A jump sent no PLAYER_STARTED_MOVING line (the logger was on).
- Built: the jump wait starts from a fresh count (hook count and moved reset right before it). No game-code change.
- Unknown: that the jump puts it back (hook seen, held false, zoom back out); the jump hook count.
- Covers: the `held` step alone (the crafts again: the step is one run).

## Reevaluation before run 72
- Broke: run 71 (qf049, `held`) passed 3 of 3 verdicts, then the user skipped the step: they did not see the prompt for the second craft (no cast event after the first shot). The hold itself worked (held, script still in its steps, zoom 3.19 vs 7.97, shot opened: camera in front). Test bug: the three actions were asked one at a time.
- Built: the first prompt now names all three actions (craft, a second craft, one jump); the later waits keep their own prompts. No game-code change.
- Unknown: the same as before for the second craft and the jump. One sign seen in run 71: a jump logged jumps=1 (the JumpOrAscendStart hook) with IsFalling true and no PLAYER_STARTED_MOVING line.
- Covers: the `held` step alone.

## Reevaluation before run 71
- Broke: nothing found in game. The user: the camera zooms out after every craft, jarring with Enchanting (one craft, then the next). Cause read in code: the front script's When it ends is a Put back that zooms out, and it ran as each craft's last frame went.
- Built: after a craft the camera stays in front (the sway stopped, a wait of an hour in its place) until you move (the script's Walk rule) or jump (a hook on JumpOrAscendStart); the next craft carries the sway on from there, no new swing. Offline: 9 new checks on both clients. The old check "put back once, when the craft's last frame is gone" changed to "the camera stays": the user asked for this behavior (2026-12-24).
- Unknown: whether a standing jump calls JumpOrAscendStart or sends PLAYER_STARTED_MOVING (the step logs the hook, the event and IsFalling); whether the real script tick accepts the hold steps (CameraScriptPlaySteps with no trigger) and still ends it on a walk; the look of the camera at rest in front.
- Covers: the new `held` step alone: two real casts then one jump.

## Result of run 70 (qf43b)

4 pass, 1 fail, 0 errors. A real Disenchant: LOOT_READY had the slot (Strange Dust x2) with autoloot on, Craft Vision read it (1 kind, x2), the finish shows the icon and "x2" (shot opened). The fail was the test's own verdict: it counted the 3 "You receive item" chat lines from before the cast (the player's gloves) as loot. Fixed to count only "receive loot" lines after the cast starts; no game-code change, so no new run.

## Reevaluation before run 70
- Broke: run 69 (q81b4, `disenchant`) passed 4 of 5; the loot verdict failed (0 kinds). Craft Vision started on the cast and ended fine. But LOOT_OPENED never fired this time (LOOT_READY, then LOOT_CLOSED; autoloot took it, the chat line "Lesser Nether Essence" came 0.19 s after the cast ended). Run 68's window did open (Vision Dust).
- Built: the loot is read from the slots at LOOT_READY or LOOT_OPENED when it has any, else from the chat line (itemID from the link, "x3" for a stack); one way per Disenchant, never both. 11 more offline checks, both clients.
- Unknown: whether LOOT_READY has slots when autoloot is on (the probe now logs the slot count at READY too).
- Also fixed (test bug in run 69): the step's wait ended on another cast of yours 0.1 s in, so its shot came a second before the Disenchant and showed nothing. It now waits for spell 13262 only (a filter).
- Covers: the `disenchant` step alone.

## Reevaluation before run 69
- Broke: nothing. Run 68 (q1c04) answered the question: a Disenchant sends no CRAFT_BEGIN and no crafted result; the cast (spell 13262, 3 s), then LOOT_OPENED 0.27 s after its end (Vision Dust x1).
- Built: Craft Vision starts on the Disenchant cast (the Enchanting look, its tick and the page switch) and reads the loot window's slots into the finish's items. 16 new offline checks pass on both clients.
- Unknown: whether the look, the finish and the loot items read well in the game on a real Disenchant; a Disenchant with several materials or a stack (the probe saw one dust); retail.
- Covers: the `disenchant` step alone, now with three real verdicts (it started, the loot was read as the slots, it ended) and one shot of the finish.

## Reevaluation before run 68
- Broke: nothing; this is a question. The user asked if Craft Vision works for Disenchant (a good source of several items). Run 25 (q1998) showed a Disenchant cast sends no `TRADE_SKILL_CRAFT_BEGIN`, so it never starts.
- Built: a probe step `disenchant`: it logs every cast, trade skill and loot event for one real Disenchant, with the fields of each result and the time of each. No Craft Vision change.
- Unknown: whether a Disenchant sends `TRADE_SKILL_ITEM_CRAFTED_RESULT` or only loot; what its cast events carry (the spell id); when each arrives.
- Covers: the `disenchant` step alone. Its two verdicts only say it was captured; the findings are in the log lines.

## Reevaluation before run 67
- Broke: nothing; this is new. A craft can make several of an item, or different items, and the finish showed one icon.
- Built: a count ("x3", mock A) at the item's bottom-right and different items side by side (mock D), read from `TRADE_SKILL_ITEM_CRAFTED_RESULT` (quantity, first-craft rewards skipped; max 3 kinds). The 15 new offline checks pass on both clients.
- Unknown: how the count and the extra icons read in the game, with the ring and the +1 together; whether the probe's real results carry what I read (not run: it needs a real extra).
- Covers: the new `multi` step alone: x3 at quality 1 and 5, three items with a +1 at quality 1 and 5, four shots, pool at most 64, nothing left over.

## Reevaluation before run 66
- Broke: run 65 (q0ee6, skillup) passed 6/6, but the two shots showed the +1 dim and gray, not gold: it was drawn with the faded strength `s`, which falls during the finish.
- Built: the +1 now uses the finish's own strength. Position and timing are as the mock (beside the item, floating up).
- Unknown: whether it now reads gold and clear in the game.
- Covers: the `skillup` step alone, its two shots.

## Reevaluation before run 65
- Broke: nothing known; run 64 (q2f9e, Focused Crafting on by default) is queued and not yet run. The user: "A, floats up" (the +1 of a skill-up, mock Tools/craft-vision-skillup-mock.html).
- Built: CraftVision listens for CHAT_MSG_SKILL ("Your skill in X has increased to N"); during a real craft it sets run.up (the new rank minus the last seen, one for the first line) and the finish floats a gold +N up beside the item after half a second, with a glint (a font string on the canvas). Offline: nine new checks pass on both clients, luacheck clean.
- Unknown: how the +1 looks in the game (font size and place); what retail sends for the line; whether the line arrives before or after the craft ends in the game.
- Covers: the new `skillup` step alone (a +1 set on a demo at quality 1 and 5: waits half a second, shows, no leftover on the next demo; two shots).

## Reevaluation before run 64
- Broke: nothing in run 63 (qf3a9, 14/14, the page loads from Visions/CraftVision.lua). The user: "focused crafting on by default".
- Built: DEFAULTS.craftVisionFocus is true (the page switch craftVision stays off); the offline default check and the page step's verdict now expect on; the guide says so; the upgrade declaration for the new key is added. Offline craftvision passes on both clients, Menu Lab 0 new, the upgrade check keeps its 28 other-session FAILs.
- Unknown: whether the page shows the Focused Crafting switch on in the game with the default.
- Covers: the `page` step alone, its default verdict and its shots.

## Reevaluation before run 63
- Broke: nothing in run 62 (q0d40, 14/14). The user: "unless we are missing something, let's get it ready to ship".
- Built: Craft Vision moved from Dev/ to Visions/CraftVision.lua and is listed in Cinematic.toc (and CinematicDev.toc, same place); its page is no longer dev-only or WIP; the Why window has its line; the Era-safe event registration (pcall); a What's new entry, a guide section, the upgrade declarations and the ledger line. Offline craftvision passes on both clients, the player TOC loads it on both (CreateCraftVisionPanel, 10 looks), Menu Lab 0 new, check.lua 0 problems, upgrade check back to its 28 other-session FAILs.
- Unknown: whether the game loads it from the new path and the page still opens (the dev copy's TOC points at Visions\CraftVision.lua now); Classic Era is unchecked.
- Covers: the `page` step alone: the page opens, the tick and eye counts, one profession open with skipped items, an eye playing a look in the picture.

## Reevaluation before run 62
- Broke: nothing in run 61 (q9604, 16/16). The user's two shots of the Craft Vision page (the First Aid and Tailoring options, the General card): "hide the finish ring option, it should always be on", "some Show for sections don't make sense: get rid of that and have a skipped items list", "remove the screen edge demo button".
- Built: the page's options are Strength, Height and Skipped items only; the Finish ring switch, the Show for switches and the Screen edge demo buttons are gone, and the finish is always on. The offline craftvision, Menu Lab (both clients) and testkit pass; the upgrade check has the same 28 FAILs as before, none about Craft Vision.
- Unknown: how the page lays out in the game now (the open profession's card is two rows shorter, the General card one row).
- Covers: the `page` step: the page opens, a shot of the whole list, a profession opened with two skipped items (middle and bottom shots), the tick and eye counts, and that the finish ring has no switch.

## Reevaluation before run 61
- Broke: nothing in run 60 (q9d1d, 16/16). The user picked from Tools/craft-vision-redo2-mock.html and Tools/craft-vision-hammer-mock.html: Leatherworking's hammer with the embers blown outward by each beat, Inscription C (the arc, then every glyph drops and becomes a seal), Jewelcrafting A (glints with an empty oval round the character).
- Built: those three looks. Offline craftvision passes on both clients (the hammer's limit is now 40 pieces, was 24); the lab finds 0 new on both clients (the seal was cut from 3.6x its pixels to under 2x, jewelcrafting to 12 glints, so its pool is no longer near full).
- Unknown: how the hammer reads over the real character: the dust, and whether the embers visibly blow outward. Inscription and Jewelcrafting are retail only, so Forever cannot show them; they are checked offline and in the lab only.
- Covers: the `looks` step: Leatherworking now has two mid-craft shots (the second 0.2 s after the first, to catch a beat), the finish shot, a piece-count verdict (at most 64) and every look ends.

## Reevaluation before run 60
- Broke: nothing in run 59 (qc992, 6/6, the rings sit on the character from the front). The user's shot of Engineering (the dials with a bright spiral on the character's chest and head) and "Build A" from the mock Tools/craft-vision-engineering-mock.html.
- Built: Engineering without the spiral, the glow behind it and the flashes in the middle: the two dials stay, and the weld flashes now fly off the outer dial's rim. The lab finds 0 new on both clients; offline craftvision passes.
- Unknown: how it reads over the real character in the game, with the two dials alone.
- Covers: the `looks` step: every look's shots, Engineering twice mid-craft and at its finish, a piece-count verdict for each look (at most 64), and every look ends.

## Reevaluation before run 59
- Broke: run 58 (q5031, 6/6 pass) again shot before the craft drew: the step's wait ended on a cast start at 22:37:16, but Craft Vision drew from a later craft (its samples began about 8 s after), so both shots show the profession window and no rings. What it did show, in the log: with the camera in front (front 1.00) the offset cvar eased from 1.85 to 0.93 and the row's spot, the live shift and the hands stayed equal to the unit (-168, then -192). A test miss (mine): the wait was on a cast event, not on Craft Vision drawing.
- Built: the `spot` and `spotfront` steps wait for Craft Vision itself to be running (its state), not for a cast event, before anything is shot.
- Unknown: whether the spot sits on the character with the camera in front, which only the shots show.
- Covers: the `spotfront` step alone: the wait for Craft Vision to draw, the front share reaching 0.95, two shots at the front hold with the red mark at the drawn hands, and the verdicts that the front was reached and the hands sit at the row's spot.

## Reevaluation before run 58
- Broke: run 57 (q7eac, 8/8 pass) did not show the front view. Its mid-craft shot has the camera behind the character, the early shot came before the craft drew, and the "held" verdict was met at the shoulder spot whatever the camera did. What it did show: the offset cvar stayed 1.85 until about 4 s, and the row's spot, the live shift and the hands were equal to the unit throughout (-167; -192 once the camera put back). A test miss (mine): no check that the swing reached the front.
- Built: Craft Vision's state now reports `front` (how far round the camera is); `spotfront` logs it per sample, waits for it to reach 0.95 (6 s limit) before its two shots, takes the held place only then, and has a verdict that the camera reached the front.
- Unknown: whether the spot sits on the character with the camera in front; whether the swing runs with the Shoulder Cam on in the test's setup.
- Covers: the `spotfront` step alone: the front share, the offset and the spot logged through the craft, two shots at the front hold with the red mark at the drawn hands, and verdicts that the front was reached and the hands sit at the row's spot there.

## Reevaluation before run 57
- Broke: nothing in run 56 (q0c51, 6/6). The user's shot of a real craft: the character stands left of center with the camera in front (the Focused Crafting swing) and the rings sit on the middle of the screen, off the character. Craft Vision zeroed the shoulder shift in front (`1 - front`); the step that passed (qb72f) had Focus off, so the front view was never run with the row on.
- Built: the shift now applies in front too (the game's offset is the camera's sideways: same side from the front, from the code, not yet measured). New step `spotfront`: the `spot` step with Focus on, a log every 0.5 s through the swing (offset cvar, ShoulderYouShift, the row's spot, hands), shots at 0.6 s and 2 s, verdicts that the held hands sit off the usual place at the row's spot.
- Unknown: whether the offset stays on during the swing or eases out; whether the spot sits on the character from the front (the scale at 4.2 yards).
- Covers: the `spotfront` step: the offset and the spot logged through the swing and the front hold, two shots with the red mark at the drawn hands against the blue usual place, and verdicts on the hands' place at the hold.

## Reevaluation before run 56
- Broke: nothing; run 55 (qb72f) passed. The user asked for the recording mode as a command, not a page button, and one demo per profession instead of five qualities.
- Built: `/cine debug crafts` arms it (again to stop); one step per look, all at Epic; the page's dev row is gone. The `record` step now starts it through the real command.
- Unknown: whether the command is heard in game with the arming line shown; how the Epic label reads on screen.
- Covers: the `record` step: the command arms one step for each look, a real craft plays the first look at Epic with its words on the screen, then the step moves on and stopping ends it.

## Reevaluation before run 55
- Broke: run 54 (q8116, 1 pass / 2 fail): with `shoulderCamAlways` set the offset was still 0.000000 and the row off. Always counts only while the Shoulder Cam's row has no rule, and nothing is written till its notice is answered; the step did neither (RangeHintTest's follow step does both, and waits for a real slide).
- Built: the step now lifts the row's rule for its run, answers the notice, sets outsideCineCameras, and waits up to 8 s for the body's slide to exceed 5 units before asking for the craft.
- Unknown: whether the spot lands on the hands over the shoulder in the game; how far it is off if not.
- Covers: the same `spot` step, with the slide and the row logged before the craft, the shots early and mid-craft, and a verdict that the hands moved off the usual place.

## Reevaluation before run 54
- Broke: run 53 (q6ec1, 1 pass / 2 fail): the offset was -0.17 and the row followed when read 3 s after the demo began, but the craft came 12 s later and the Shoulder Cam demo lasts about 5 s (it swaps sides at 2.2 s and eases out at 5.2 s), so during the craft the spot was 0.
- Built: the step holds the Shoulder Cam on with `shoulderCamAlways`, as the follow steps in RangeHintTest do, instead of its demo.
- Unknown: whether the spot lands on the hands over the shoulder in the game; how far it is off if not.
- Covers: the same `spot` step: the offset and the row logged before the craft, the shots early and mid-craft, and a verdict that the hands moved off the usual place.

## Reevaluation before run 53
- Broke: run 52 (q6a0b, 2 pass / 2 fail): the red and blue marks sat on the same spot and the character was centered in the first shot; the row never read as following. The offset cvar was 0 at the start in Ironforge, so the Shoulder Cam was paused by its own Show in row, a state the step did not set up. The second shot showed the front swing working (the camera in front, the swing turns the offset off).
- Built: the step now holds the Shoulder Cam on with its demo, wherever you are, turns Focused Crafting off (the swing is its own camera), logs the offset and the row, and stops the demo after.
- Unknown: whether the spot lands on the hands over the shoulder in the game; how far it is off if not.
- Covers: the same `spot` step, with the offset and the row logged before the craft, the shots early and mid-craft, and a verdict that the hands moved off the usual place.

## Reevaluation before run 52
- Broke: nothing in run 51 (q37d9, 6/6): a real craft played the first recorded look at Common with its name on screen and moved to step 2. The user then asked whether the animations account for the shoulder cam offset; they did not (a fixed spot at 50% across, 57% down).
- Built: a Craft Vision row on the Follow HUD tab (tick, Up/down, Left/right) that moves the hands round where you stand (`ns.ShoulderCraftSpot`), behind you only; the front swing keeps the usual place.
- Unknown: where the player sits on screen from the front with the offset on, and whether the computed spot lands on the hands behind you in the game (offline it moves by the spot).
- Covers: the new `spot` step crafts one item with the row on and the Focused Crafting swing, with a blue mark at the usual place and a red one where it draws, a shot behind you and one from the front, and verdicts on the shift and the return to the middle.

## Reevaluation before run 51
- Broke: nothing in run 50 (q12fc, 17/17): the eight edge shots were gentle and told the professions apart. The user then asked for a way to record a video of every look at every quality, by crafting linen bandages.
- Built: a recording mode (page row "Record every look", `ns.CraftVisionRecord`): each real craft plays the next look at the next quality, Common to Legendary, with its name, quality and step on the screen; a cancelled craft repeats its step.
- Unknown: whether the real craft event path takes the recorded look and quality in game (offline it does on both clients); whether the name reads well on a video.
- Covers: the new `record` step crafts one item with recording on and checks the first look, the first quality, the words on the screen and the move to step two, with a shot of the name.

## Reevaluation before run 50
- Broke: nothing in run 49 (q4863, 17/17): with colors twice as bright the seven professions read as their own color (green, red, violet, blue, plum, brown, orange), but alchemy, blacksmithing and tailoring wash a large part of the screen, which is not the gentle edge the user asked for.
- Built: colors at 0.7 of that (1.4 times the first run's), sizes back by 0.03; the motions stay the slow swells.
- Unknown: whether this middle still tells the professions apart without a wash; whether the swells now feel gentle (for the user's eyes on the demo buttons).
- Covers: the `edges` step answers the tint and wash question with a shot per profession; the feel of the motion is for the user to judge on the page's demo buttons, as a still shot cannot show it.

## Reevaluation before run 49
- Broke: nothing in run 48 (q4926, 17/17: every profession's edge up, darkest piece 0.65-0.84), but the shots read as a faint corner darkening, too pale to tell the professions apart on the dark blue Ironforge scene. The user then said the blacksmith edge's sudden bright change is too jarring and every edge should be gentle.
- Built: the edge colors twice as bright and the size 0.03 larger; every motion is now a slow swell of a few percent (the blacksmith's hammer pulse, the engineering tick, the cooking flicker and the enchanting shimmer are gone).
- Unknown: whether the brighter tints tell the professions apart without washing the screen (qb956's tint B did); whether any edge still reads as a sudden change in motion, which a shot cannot show.
- Covers: the `edges` step answers the tint question with one shot per profession of this client; the motion question is for the user's own eyes through the page's "This one" and "All" buttons, since a still shot cannot show it.

## Reevaluation before run 48
- Broke: run 47 (qffb0): still no edge in the demo (0.00, no shot). Cause: the first Draw runs at k = 0 and hid the holder frame, and a hidden frame's OnUpdate never runs again, so the demo's own clock stopped. (A real craft is driven by Update, which is why it worked.) The offline harness cannot show this: it calls the demo's tick directly and its stub frames do not stop an OnUpdate when hidden.
- Built: Draw only ever shows the holder; the craft's Stop hides it.
- Unknown: whether the tints read as colors in the shots.
- Covers: `edges` only.

## Reevaluation before run 47
- Broke: run 46 (qb8f8, 43/51): the real craft passed (the edge came in to 0.95, gone after; bar, window and swing as before), but all 8 demo edges read 0.00 and the shot shows none. Cause: the demo starts the look's own demo, whose Begin calls Stop, and my new Stop ended the edge demo with it. The offline harness never ticked the demo's frame, so its "ends by itself" check passed for the wrong reason.
- Built: Stop only hides a craft's edge, not a running demo's (Edge.Stop). The harness now ticks the demo (ns.CraftEdgeTick), and a new check pins that the edge is still up two seconds in.
- Unknown: whether the tints read as colors in the shots (not seen yet).
- Covers: `edges` only (the craft step passed in run 46).

## Reevaluation before run 46
- Broke: nothing in the runs; qb956 (11/11) showed the five demo edges clearly. The user asked for one setting, Focused Crafting, with a screen edge of its own for each profession (Tools/craft-focus-mock.html, "One edge per profession").
- Built: `craftVisionFocus` (off by default; one switch on the General card) replaces the cast bar and window ticks and the swing tick (login turns it on if either hide tick was on, then drops the old keys). A real craft with it on: the camera swing, the cast bar and window at alpha 0, and Edge.Draw each frame, a vignette per profession (own color, size and per-side darkness that moves). The dev demo now plays one profession's edge ("This one") or each in turn ("All").
- Unknown: whether the dark tints (plum, green, violet, amber, ember, blue, brown) read as a color at all in the game, since vertex color on the vignette texture was a heavy wash before; whether the per-side motion (the hammer pulse, the fog bottom) can be seen in a shot.
- Covers: `edges` (one shot per profession of this client), `craft` (the edge seen during a real craft, gone after, with the hiding and the swing), `page` (off by default). Not covered: motion beyond a shot, retail, Classic Era, CineMode on.

## Reevaluation before run 43
- Broke: nothing in the run; run 42 (q4e53, 16/16) passed and its alchemy shot shows the flat spiral. The user chose path A of the swing-to-front mock: while you craft, the camera turns round to face you and zooms in.
- Built: `craftVisionFront` (on by default; a switch on the page's General card). A real craft plays a camera script of ours (turn 180, 8 lower and in to 4.2 yd together over 1.4 s, then a slow sway; its When it ends puts it all back over 1.4 s). The looks move to a lower, bigger spot as the camera comes round (FRONT_HY 0.6, FRONT_K 1.5: ESTIMATES). Offline: craftvision.lua 12 new checks; camera-sim scenario at 30 and 144 fps (179 degrees round, back to the start).
- Unknown: whether the hands sit where FRONT_HY and FRONT_K put them from the front at 4.2 yd (the shot at 2.2 s of the craft shows it); whether the game's camera follows the script as the sim's stand-in does (turn, zoom and tilt back to where they began); a craft with a house or wall behind you.
- Covers: `craft` (one real craft: the script seen, the zoom in, the zoom back, a shot with the camera in front). Not covered: retail, Classic Era, mounted or in a fight (offline only).

## Reevaluation before run 42
- Broke: nothing in the run; run 41 (qd9c8, 16/16) passed and its shots show the four clear-center looks. The user: the alchemy rotating ring should rotate flat on the floor. In the shot the flattened spiral reads as a tall, wobbling ellipse: SetRotation turns the already-squashed box.
- Built: Stamp takes a `flat` flag: the picture is turned through the texture coordinates (a square window of the crop turned by the angle) and the box is squashed after, so the alchemy spirals lie flat and spin on the floor. Only those two spirals use it. Mock: Tools/craft-vision-clear-center-mock.html, "Alchemy, the turning swirl" (before and now).
- Unknown: whether the turned texture coordinates draw a clean flat spiral in the game (a turned window reads a little of the sheet round the crop; checked in the mock only).
- Covers: `looks` (the alchemy mid-craft and finishing shots). Not covered: motion (a shot is one moment), retail, Classic Era.

## Reevaluation before run 41
- Broke: nothing; run 40 (qcff6) passed (the open options read right). The user saw the animations layering over the player and their crafting hands, picked Tailoring B, Alchemy A, Enchanting A, and after redrawing Leatherworking, the workshop (Tools/craft-vision-clear-center-mock.html).
- Built: four looks with nothing over the hands. Tailoring: ribbons and stitches circle at hip height. Alchemy: the two spirals lie flat in the fog (0.2 and 0.12 of the screen, so the game art stays sharp: the lab flagged bigger as soft), bubbles from the fog's edges. Enchanting: the floor circle, a ring of 5 runes at chest height, 6 motes, no spirals. Leatherworking: a warm pool that beats like a hammer, embers at both sides, nothing sewn. The finish is unchanged. The offline leatherworking check changed (the seam grows -> light and steady, 24 pieces or fewer), the user's pick, and the user OK'd the changed check on 2026-12-23.
- Unknown: how the four read over the real character in the game (they were only mocked on a stand-in scene).
- Covers: `looks` (a mid-craft and a finishing shot of each look; leatherworking's second shot dropped, it had no thump any more). Not covered: retail, Classic Era.

## Reevaluation before run 40
- Broke: nothing; run 39 (q0d14, 27/27) passed: the learned list read right on Forever (raw Tailoring 197, Enchanting 333, Cooking 185), a craft's item and type were known at the start (Trade goods), the list, Show all, the open and close and the eye hidden until pointed at all passed. Its shots showed the list and General but never the open profession's options (below the fold).
- Built: nothing new in the page; the test scrolls (Scroll hook) and takes the shots lower, with a type off and two items skipped so those lists draw.
- Unknown: how the open options (strength, height, finish ring, Show for, Skipped items) look in the game.
- Covers: `page` only. Not covered: retail, Classic Era, a filter in a real craft.

## Reevaluation before run 39
- Broke: nothing; run 38 (qf04d) passed (rare and legendary read as a quiet step up). The user, after Tools/craft-vision-menu-v2-mock.html: "Build it" (the page in Moments, only the professions you have learned and a Show all row, Cooking and First Aid last, no Vary row, the eye only on mouse-over, each profession's own options (strength, height, finish ring, kinds of item to show it for, single items to skip) open under the list on a click; Hide cast bar under General).
- Built: craftVisionStrength_<look>, craftVisionNudge_<look>, craftVisionFinish_<look> (read once at Begin into run), db.craftVisionFilter[look] (types off, items skipped; decided at CRAFT_BEGIN from the recipe's output item: C_Item.GetItemInfoInstant class and subclass), Learned() (GetProfessions + GetProfessionInfo skill line, or skill lines by name), craftVisionShowAll. Skipped items are added from the last craft or a pasted link or number; shift-click is not built (it would hook a game function).
- Unknown: does the learned list read right on Forever (GetProfessionInfo's skill line against our ids, cooking and first aid included); are the item's class and subclass known at CRAFT_BEGIN (a real craft); how the page's list, the open options and the General card lay out in the game (shots); the eyes hidden until pointed at.
- Covers: `page` (learned count, Show all, nothing open until a click, a click opens the options, a second closes them, shots with Show all and a profession open) and `craft` (the item and its type known at the start). Not covered: retail, Classic Era, the skip list's add and remove in the game, a filter turned on in a real craft.

## Reevaluation before run 38
- Broke: run 37 (qf8cf) quality shots at 3 and 5 did not show the base look: CraftVisionDemo's timer from the demo before ended the next one (fixed: a demo's timer only ends its own run; offline check added, it fails on the old code).
- Built: nothing new for the look (no ring since run 37; motes 0, 2, 4, 7, 8, tint 0 to 14%).
- Unknown: how the base reads at rare and legendary in the game (never seen yet).
- Covers: `looks` (the same three mid-craft shots, now mid-craft). Not covered: the `craft` step (settled: quality known at the start), retail, Classic Era.

## Reevaluation before run 37
- Broke: nothing; run 36 (q313c, 15/15) passed: cooking is one haze (a little strong), tailoring now at the shoulders and hands. The user, after Tools/craft-vision-quality-base-mock.html: "Build D" (the base look by item quality, a quiet blend), and OK'd loosening the finish-off check (exactly 3 pieces fewer became 3 or more, since the finish now draws the profession piece too).
- Built: run.q, the quality of the recipe's output item read at CRAFT_BEGIN (C_TradeSkillUI.GetRecipeOutputItemData(spell).itemID, then C_Item.GetItemQualityByID); the base look drawn 0 to 22% stronger and 0 to 12% wider, tinted 0 to 13% toward the quality colour (Stamp mixes it), then 2 to 8 motes and a slow flare for legendary, drawn last so a full pool cuts them and never the look or its finish; they leave 0.4 s into the finish. The demo sets run.q from its sample quality.
- Changed after the user saw D: no halo ring (it read as the finish's ring arriving early); motes 0, 2, 4, 7, 8 and the tint 0 to 14% instead.
- Unknown: whether GetRecipeOutputItemData gives the item at CRAFT_BEGIN on Forever (the whole feature depends on it; nil = the base stays as today); how subtle D reads in the game's additive drawing.
- Covers: `looks` (a mid-craft shot of the first look at quality 1, 3 and 5, a verdict that legendary draws more) and `craft` (the quality known at the first frame against the made item's). Not covered: retail, Classic Era.

## Reevaluation before run 36
- Broke: nothing; run 35 (q0cae, 15/15) passed: the stitches read as thread, the dust is a faint haze. Cooking read as two light beams either side of the character. The user: fix cooking, and tailoring feels a bit high (checked in the q0cae shot: its ribbons rose to above the head and its stitch line sat at head height).
- Built: cooking's puffs gathered over the pan (spread 0.3 to 0.17 of the screen), stretched less (squash 3.2 to 2), wider (0.15 to 0.25), rising 0.24 not 0.3. Tailoring: the ribbons start 0.05 lower and rise 0.17 (was 0.26), the stitch line 0.06 lower (at the hands), the flourish and its last stitch lower by the same. Lab: 0 new, 12 findings; offline ALL PASS on both clients.
- Unknown: whether cooking reads as heat over the pan and not as a beam; whether tailoring now sits at the hands.
- Covers: `looks` (cooking, tailoring, and the finishing shots). Not covered: retail, Classic Era.

## Reevaluation before run 35
- Broke: nothing; run 34 (q1022, 15/15) passed, but the shots showed cooking too faint, the leatherworking stitches reading as comets and the dust barely visible.
- Built: `Textures/CraftStitch` (a plain twisted dash of thread, the same at both ends) for the stitches; cooking back up (8 puffs at 0.75, glow 0.35); the dust bigger, brighter and one step warmer (8 puffs at 1.4, first offset 0.07 so they don't pile on the thump); the first try at 2.1 blew out to a white blob in the lab, so it is 1.4. Offline: leatherworking peaks 53, cooking 44 (12 pieces mid-craft), all within 64. Lab: 0 new, 12 findings.
- Unknown: whether the dust now reads on the game's background without washing out; whether the stitches read as thread at the world size.
- Covers: `looks` (leatherworking shot twice, cooking and alchemy once). Not covered: retail, Classic Era.

## Reevaluation before run 34
- Broke: nothing; run 33 (qd2d0, 15/15) passed, the engineering dials turn and read as dials. The user, after Tools/craft-vision-three-looks-mock.html: Alchemy's fog "weaker still", Cooking "C1 softer still", Leatherworking L3 with dust A and the wobbly seam W4 (angles limited), "Build all three".
- Built: Alchemy's fog 1.3 to 0.6 and its glow 0.5 to 0.25 (same green). Cooking: seven tall faint warm puffs (CraftFog, squash 3.2) rising off the fire, a dim glow, three embers; the heat ring, sizzle and steam are gone (peak 11 pieces in the craft). Leatherworking: 13 stitches (CraftStreak) sewn along a sine seam with scatter, a needle glint on the curve, a flare when the thread pulls tight, a thump (ring, flash), five scraps and tan dust puffs (CraftFog) every fourth stitch; its finish uses the same dust. Lab: 0 new findings (the cooking starburst ones are gone; baselines re-saved at 12). Offline: leatherworking peaks 49, cooking 43, alchemy 52, all within 64 with the finish.
- Unknown: how the dust reads in the game's additive drawing (faint in the mock at first); whether a mirrored craft (the per-craft flip turns the stitches the other way) still reads as thread.
- Covers: `looks` (leatherworking now shot twice, 1.6 s and 0.5 s later, to catch a thump and its dust; cooking and alchemy once, plus the finishing shots). Not covered: retail, Classic Era.

## Reevaluation before run 33
- Broke: nothing; run 32 (q3074, 15/15) passed, the alchemy fog carpet reads as fog. The user asked what Engineering's rings were and wanted two rings turning against each other the whole time.
- Built: `Textures/CraftDial0` and `CraftDial1` (arcs, gaps, ticks and a notch, uneven so a turn shows), face on, one turning each way for the whole Engineering craft; its finish clicks the same two dials round. The dial ticks (16 stars) are gone: the dials carry them (engineering peak 34 of 64).
- Unknown: do the dial textures load and read as dials in the game, and does the turning read at the world size.
- Covers: `looks` (engineering shot twice, plus its finishing shot). Not covered: retail, Classic Era.

## Reevaluation before run 32
- Broke: nothing; run 31 (qdcb1, 15/15) passed, the five qualities read apart. The user, after the fog mock: D3 (the carpet) for Alchemy instead of its rings.
- Built: Alchemy's four rings are now a low carpet of fog (our smooth CraftFog0/1 textures) round the feet with a breathing green glow; the bubbles trimmed (12 to 8, 16 to 10 in its finish) so it stays under the pool (alchemy peak 52 of 64).
- Unknown: how the carpet reads in the game's additive drawing (the mock's blend is kinder), and whether the fog textures load.
- Covers: `looks` (alchemy's look and its finishing shot, plus the quality ladder, which is alchemy too). Not covered: retail, Classic Era.

## Reevaluation before run 31
- Broke: nothing; run 30 (q93a0, 10/10) passed, the blacksmith shockwave and sideways leatherworking read wide. The user: the finish should show the item's quality, more rings and effects the higher it is (mock craft-vision-quality-mock.html), "Build it".
- Built: `Finish()` with five steps (rings 1/2/2/3/4, flare, turning rays, orbiting motes, twinkles, ground ring, shockwave, embers, pulsing halo; finish length 2.0/2.2/2.6/3.0/3.6 s). The offline check pins that each quality draws more at 0.6 s, lasts longer and stays in the pool.
- Unknown: how the five steps read on the game's real (additive) background; pieces at legendary in the game.
- Covers: `looks` (a shot of each quality, 0.9 s after the end, plus each look's finishing shot as an epic). Not covered: a real craft at each quality, retail, Classic Era.

## Reevaluation before run 30
- Broke: nothing; run 29 (q9c7f, 10/10): the mask texture made the icons round and clean. The user: blacksmithing and leatherworking draw a vertical column (sparks and dust going up); a shockwave for blacksmithing.
- Fixed: blacksmithing is a shockwave (flash, two rings round the hands, a flat ground ring, sparks thrown outward all round); leatherworking's punch puffs dust out sideways along the seam with a small ring (and its finish too); nothing rises.
- Unknown: do both read as wide, not tall, in the game.
- Covers: `looks` (both looks' shots, blacksmithing twice, and the finishing shots).

## Reevaluation before run 29
- Broke: run 28 (qb0d2): `SetMask` with our circle file scrambled the icon into a striped square (user's screenshot). Our mistake: the one-call SetMask is not the way for a file we made; the mask texture object is.
- Fixed: `CreateMaskTexture` + `AddMaskTexture` with CLAMPTOBLACKADDITIVE, anchored to the icon.
- Unknown: does the icon show right and round now. Not covered: retail, Classic Era.
- Covers: `looks` only (finishing shots).

## Reevaluation before run 28
- Broke: nothing; run 27 (qd753, 28/28) passed. The user: the item icons need to be circular.
- Built: `Textures/CraftCircle.tga` (our mask) and `SetMask` on the icon texture; the lab clips it round.
- Unknown: does `SetMask` take our file on Forever (the icon shows round, not blank or square). Not covered: retail, Classic Era.
- Covers: `looks` only (the finishing shots show the icon).

## Reevaluation before run 27
- Broke: nothing. Run 26 (q6ebe, 9/9) passed. The user asked for variance, a better finish, a Cooking look and sharper art; the Craft Vision lab (build.py --craft, 02f69195) showed ping4, star4 and starburst (128 px) drawn up to 8 times their size.
- Built (in the lab first: 18 findings in the baseline, none of them the old three; cooking pool peak 52 of 64): our own sharp ring, glow, flare and spark tail (Textures/Craft*.tga), each craft differs (seed, speed, mirror, colour turn; `craftVisionVary`), a finish where the made item rises with a flare, a quality ring and a flourish per profession (`TRADE_SKILL_ITEM_CRAFTED_RESULT`: itemID, then C_Item icon and quality), Cooking with a heat ring, sizzle and steam.
- Unknown: do our four textures load and read right in the game (ring thin, glow smooth, flare, streak turned along its way); does the crafted-result payload give itemID (a bare table, keys unknown: the step logs them); does an icon from C_Item.GetItemIconByID show in the finish; does the finish read well in the world and the page's picture.
- Covers: `looks` (each look's shot, plus one finishing shot), `page` (an eye plays Alchemy in the picture, a finishing shot, the new Look rows), `craft` (one real craft: the item read and its icon shown, the cast bar hidden). Not covered: retail, Classic Era, a crit or multicraft, the Look card below the fold.

## Reevaluation before run 26
- Broke: the craft step of run 25 (q1998): the cast was Disenchant (no TRADE_SKILL_CRAFT_BEGIN), so Craft Vision never started and the cast bar check did not run. The page step passed 7/7: the two columns fit (Leatherworking, eyes, switches, divider), 0 errors.
- Fix: the prompt now says not Disenchant, not gathering.
- Unknown: does the bar go to alpha 0 during a real craft and come back.
- Covers: step `craft` only. Not covered: the Look card below the fold, retail.

## Reevaluation before run 25
- Broke: nothing. Run 24 (q53a9, 6/6) showed the scaled look alone, fine. Since: the profession list is two columns, and a new Look row "Hide cast bar" (`craftVisionHideCast`, off by default) hides your cast bar while a real craft shows.
- Unknown: do the two columns fit (names, eye, switch in a 276 px cell, the divider); does the bar go to alpha 0 during a real craft and come back after.
- Covers: steps `page` (a shot of the new list; default verdict) and `craft` (one real craft, with the option on: bar alpha during and after). Not covered: the Look card below the fold (no shot of it), retail.

## Reevaluation before run 24
- Broke: nothing. Run 23 (q5002, 6/6) showed the picture with no character: blank at rest and the look about 60 px across in a 555 px card. The user chose scale up plus the profession's icon in the middle.
- Update before q53a9 ran: the user saw the icon in a screenshot (its dark square showed behind the look) and said "no icon", so the icon is out again; q53a9 now tests the scaled look alone.
- Unknown: does the look at 1.7 times read well in the card and stay inside it (clipped), alone.
- Covers: step `page` of craftcast on Forever: its two shots (page, Alchemy playing). Not covered: other looks, retail.

## Reevaluation before run 23
- Broke: nothing. After run 22 (78 is a shout face, 133 a pole hold, nothing fits) the user chose to drop the character model from the picture: the look now plays alone in the middle of the picture (0.5 down) on the soft glow.
- Unknown: does the look read well on its own in the picture, sized and centered, without a body to sit on.
- Covers: step `page` of craftcast on Forever: its two shots (page, Alchemy playing). Not covered: other looks in the picture, retail.

## Reevaluation before run 22
- Broke: nothing in the code. The user chose to try id 78 (nearest by eye to the real craft pose, run 21) in place of 133, which reads as a pole hold.
- Unknown: does 78 look like crafting in the front view; does it hold or loop; is the effect on the hands at 0.4 (chest-high hands may need it higher).
- Covers: step `page` of craftcast on Forever: its two shots (page, Alchemy playing). Not covered: other professions, retail; 73 is the fallback.

## Reevaluation before run 21
- Broke: nothing. Run 20 settled that the animation can't be read, so the id must be matched by eye.
- Unknown: which id, if any, is that raised both-arms, hands-together-at-chest pose seen from behind (pose 133 is hands at the belly).
- Covers: step `animsback`: every id of run 15 (288 of 341), 24 to a shot, facing away like the real shots. Not covered: the 53 ids past 1144, other professions' crafting poses (only First Aid seen).

- Result (q0591, 1/1 pass; 288 of 341 ids shot, the log says 341): all 12 shots opened. No id is clearly the raised both-arms, hands-together-at-chest pose: a still from behind can't separate it. Nearest by look: 73 and 78 (elbows out, hands forward at the chest), then 518/520 and 508-514 (arms slightly forward). A load error of Dev/SupportLabTest.lua (another session's untracked file, written 13:06 as the test loaded) is not ours; luacheck passes on it now.

## Reevaluation before run 20
- Broke: nothing in the build. The user saw the picture's pose look like a fishing cast: pose 133 was picked from stills by eye (no id is named in the repo), and the held staff raised across the face points to a hold-a-pole stance.
- Unknown: does a model (or the game) say which animation your character plays; what it reads before and while crafting; what the real character does while crafting (shots to match against the ids of runs 15 and 16).
- Covers: step `liveanim` of craftcast on Forever, with one real craft: the model's method names with Anim/Sequence/Motion in them, each read-only one called idle, four times during the craft, and after; four shots of the character crafting. Not covered: each profession (one craft, whatever the user has), retail.

## Reevaluation before run 19
- Broke: nothing. Run 18 (qb115, 2/2) settled it: PlayerModel has no UndressSlot; a DressUpModel with UndressSlot(16) drops the staff and keeps pose 133, also when done after the pose (cells 4, 5, 6, 8; cell 7 Undress() strips all, so not that). The page's model is now a DressUpModel that strips 16/17/18 one second after SetUnit and on show; effect spot at 0.4.
- Unknown: does the page's picture show no staff in the front view with pose 133; does the effect sit on the hands at 0.4; does the model still load in the picture as a DressUpModel.
- Covers: step `page` of craftcast on Forever: its two shots (page, Alchemy playing). Not covered: retail, a character with no weapon, the item coming back after a gear change.

## Reevaluation before run 18
- Broke: run 17 (q4ace) passed 6/6 but the shot shows pose 133 raising the equipped weapon up across the face and out of the picture. Effect spot moved 0.5 to 0.4 from the shot's measure (not yet seen in game).
- Unknown: whether a model of you can drop its held items (PlayerModel or DressUpModel; UndressSlot 16/17/18, Undress), and whether that holds after the pose is set.
- Covers: step `items`: 8 models in pose 133, each a different way, the methods each has logged, three shots. Not covered: retail; whether the picture then looks right (the build follows), the 0.4 spot.

## Reevaluation before run 17
- Broke: nothing. Run 16 found no clear crafting motion; the user picked 133 (hands together at the belly, a hold). The picture's model now faces us (SetFacing 0) and holds 133 while a look plays, then goes back to 0; the effect spot in the picture moves to 0.5 down (hy), a guess for the front view.
- Unknown: does the effect sit on the hands in the front view; does the pose start with the look and end with it.
- Covers: step `page` of craftcast on Forever: its shot of Alchemy playing shows the pose and the effect against the hands. Not covered: the pose going back to standing at the end (a follow-up shot if the first looks right), retail.

## Reevaluation before run 16
- Broke: run 15 (q1e9d) settled the API (SetFacing(0) faces us; SetAnimation and HasAnimation exist; 341 ids of 0-1500, 288 shot) but a still shot can't tell which id is the crafting pose: poses with the hands in front looked alike. A crafting pose is motion.
- Unknown: of 24 shortlisted ids (hands working in front of the body, or a directed cast), which is a crafting motion (hammering, mixing, sewing) and whether it loops by itself; the 53 ids past 1144 were not shot (the list has none that looked like it matters).
- Covers: step `poses`: the same 24 models shot six times 0.6 s apart, so each id's motion over 3.6 s can be read, and whether it loops. Not covered: retail; a per-profession pose (a follow-up if one id suits only one).

- Result (q9ef5, 1/1 pass): shots 3-6 are near identical, so almost every id holds one pose after it settles (shots 1-2 were still blending). Only 119 drifts a little. 133/134 (hands together at the belly), 114/115 (hunched, hands together) and 138 (hands at the face) read as hands working in front; none is a hammer swing or a stir. No id is a clear crafting loop.

## Reevaluation before run 15
- Broke: nothing. The page is built (run 14); the user then asked for the picture's character to face us and do the crafting emote, and no run has tried either.
- Unknown: does `SetFacing(0)` face us on Forever; does a model of you have `HasAnimation` / `SetAnimation`; which animation ids exist and play on it; which one is the crafting pose (read from shots, nothing in the repo names one).
- Covers: step `anims` of craftcast on Forever answers all four: the verdicts the first two, the log lists every id, and up to 12 shots of 24 models (id on each, facing 0) show the third and fourth. Not covered: retail, whether a pose loops or stops after one play (read from a second look at a shot's pose, a follow-up if the pose is one-shot).

## Reevaluation before run 14
- Broke: run 13 passed its counts but the page looked nothing like the mock (a plain tick list: no picture, no cards, no icons, no switches). The test only counted eyes and ticks, so it could not see that. The page is rebuilt to the mock.
- Unknown: does the page read like the mock (picture of your character from behind, rounded Professions and Look cards, icons, switches, eyes); does an eye's click play the look inside the picture with the settings still showing; does the effect sit at the character's hands in the model; does Stop end it.
- Covers: step `page` of craftcast on Forever: two shots (the page, and the page with Alchemy playing) answer the first three, and the verdicts count the draw and the stop. Not covered: retail, the effect against the model's hands on other races.

## Reevaluation before run 13
- Broke: nothing broke. Runs 11 and 12 settled the textures; this run is the page rebuilt (one profession list with an eye each, and a Finish ring tick), which no run has seen.
- Unknown: does the page build in game with an eye per profession this client has and a Finish ring tick; does an eye play its look with the settings faded and the notice up; does Stop end it; does Finish ring off drop the ring (offline says 3 pieces fewer).
- Covers: step `page` of craftcast on Forever answers the first (eyes counted by ShowMe, the tick by default) and its shot shows the layout. The eye playing and Stop need a click; offline covers the ring, so the in-game eye click is left for the user to try, not asked of this run.

## Reevaluation before run 10
- Run 9 (q6797) 19/19: Leatherworking (awl holes growing left to right, a ring at the feet) and First Aid (white loops, red crosses, glints) read well in shots; Tailoring's real craft picked Tailoring, 26 pieces, profession 197/2948; the page opened and its 8 ticks are on by default.
- Broke: my page step shot the page with the switch OFF, so it showed only "Craft Vision is off / Turn on Craft Vision": none of its controls was seen.
- Unknown: do the Look picker, Test and Stop, the 8 ticks and the Strength and Height boxes show whole, with nothing over them, in the game's own menu.
- Covers: run 10 is the `page` step alone with the switch set on first. Not covered: First Aid and Leatherworking from a real craft (the user had Tailoring), an interrupted craft, retail, zoom scaling, the weld flash.

## Reevaluation before run 8
- Broke: nothing; the glyphs were right, the layout piled them up and the shot came before the arc filled.
- Unknown: do the glyphs spread along the arc at the shot (about 4-5 lit); Engineering's weld flash; an interrupted craft; retail; zoom.
- Covers: run 8 answers the first. The rest stay open as before.

## Reevaluation before run 7
- Broke: nothing in the plan; the rune sheet's dim cells were the Inscription cause, found by measuring the sheet.
- Unknown: do Inscription's three-plus glyphs now all show in a shot; Engineering's weld flash (two shots caught none); an interrupted real craft; retail; zoom scaling.
- Covers: run 7 answers the first (Inscription shot). Not covered: the weld flash (a flash at random beats; seen in the mock only), an interrupted craft (needs a real action), retail, zoom.

## Reevaluation before run 6
- Broke: nothing in the plan. Runs 4 and 5 were my test edit not applying (a silent replace); run 5 settled the pipeline and showed five looks need their sizes and places tuned.
- Unknown: do the four fixed looks (Cooking, Enchanting, Inscription, Blacksmithing) read well in a shot; Engineering's weld flash; an interrupted real craft; retail; zoom scaling of the hands spot.
- Covers: run 6's `looks` step answers the first two (shots, a second one for Blacksmithing and Engineering). Not covered: an interrupted real craft (a real action to cancel; left for the next test with a user step), retail, zoom. Looks only; the craft step is the same as run 5's.

## Reevaluation before run 4
- Broke: q949f loaded the test and TOC from the /reload before the build, so Dev/CraftVision.lua and the new `looks` step weren't there. The run came back 5/5 from the old step. Nothing about Craft Vision itself is settled.
- Unknown: do the eight looks draw on screen on Forever and look right (shots); does a real craft start Craft Vision with the right look and end it; does `C_TradeSkillUI.GetProfessionInfoByRecipeID` read the profession on Forever (the look's key); how the effect sits against the real hands (the fixed spot); retail; an interrupted real craft.
- Covers: run 4 (after a /reload) answers the first three: step `looks` (eight shots, draw counts) and step `craft` (Craft Vision's look and drawn count, the profession read). Not covered: retail, an interrupted real craft, the fixed spot against the hands (read from the shots by eye).
