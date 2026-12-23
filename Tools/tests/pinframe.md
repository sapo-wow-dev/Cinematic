# Pin the frame under the mouse (/cine debug pinframe)

Feature: Keybinds > Frames tab key that keeps the frame under the mouse and its group up, one ripple.
Runs: q9ed7 (logic 13/13, ripple not in any shot), qbf77 (ripple seen as a thin gray box, a stray one),
qa261 (rounded ring seen; a stray ring where the parked Minimap sits, rings round every clock and button).

## Reevaluation before run 4
- Broke: the ripple was judged by "frame shown and playing", not by looking at what it draws and where; the
  first two looks (tooltip border, then every follower frame) were never checked against the mock before
  queueing, and the real Minimap frame sits parked away from the visible minimap.
- Unknown: (1) is it one clean ring round the minimap cluster with the nested frames left out; (2) do bar 1 and
  its group's rings read well at the real 0.6 s (the slowed 3 s run is busier than the real one).
- Covers: step 1 (shot, ripples logged by name and place) answers 1; steps 2 and 3 shots show the bars and the
  real key. 2 at the real speed can't be shot (0.6 s), so the offline check and the user's own look settle it.

## Reevaluation before run 7
- Broke: the pin took the key groups holding the row, not the Mouseover group the mouse shows. The offline test used a
  made-up key group, and runs 4-6 listed the bags, micro menu and XP bar rings on the user's profile without comparing
  them with what hovering bar 1 shows; I called it "as designed".
- Unknown: does a press on bar 1 keep up exactly the user's Mouseover group (on their Forever profile and layout).
- Covers: step 2 logs the Mouseover group of bar 1 and what the press keeps, with verdicts for nothing extra and nothing
  missing; the offline check replays the user's saved groups (the same comparison) before the run.

## Reevaluation before run 10
- Broke: runs 8-9 put the pin row on Hover Groups, then it was undone; run 8's slots read empty because nothing read
  them, and its shot of Keybinds missed the row (below the fold). The row's own text was never read in a shot first.
- Unknown: the Hover Group's own key (new): chip on a shut card, row on an open one, the id made only on the first key,
  a press hiding then showing the group on the user's profile (Forever, their groups).
- Covers: step groupkey: shot of the shut cards, shot of the open card (overlap check), a real binding (F10, put back),
  the press and press again with the bar's alpha, then the key, the id and any copy put back. Offline groupkey.lua
  checks the id rules, the press, delete, the copy and the seeding before the run.

## Reevaluation before run 13
- Broke: runs 10-12 took "the first visible key slot" for card 1's. A card keeps its open state, so the slot was another
  card's (Cooldowns): its id (1) stayed on the user's group, the next run's click shut the card, and the clean-up only
  looked at one group. Run 11's press did nothing and the log couldn't say why.
- Unknown: why a press of the card's key (h2) left the bar up with the window shut (run 11).
- Covers: the slot is chosen by its card (groupIndex 1), the card reopened if shut; the step clears an unused leftover id,
  clears every id it made on any group, verdicts that F10 and the ids are back; logs the ids and frameForce around the press.

## Reevaluation before run 16
- Broke: run 15's new step fold skipped: it tried F11, which the user has on Hide cursor. I never read the user's
  bindings before choosing a test key (run 10 had the same slip with F10).
- Unknown: whether the fold moves a copy's key to its Hover Group with real bindings, and how Keybinds > Frames reads with
  the copy gone.
- Covers: the step picks the first free of four Alt-Ctrl-Shift keys (GetBindingAction empty) and skips if none; the fold
  runs in a swapped sandbox, so the user's groups are never read; offline groupkey.lua already passes every case.

## Reevaluation before run 19
- Broke: run 18's tipkey step assumed the game takes a key on an action the XML no longer has; it doesn't
  (SetBinding on CINEMATIC_SHOWTOOLTIPS read back empty once the binding was gone from Bindings.xml). I'd removed the
  binding without checking that a saved key on it would survive.
- Unknown: whether a key on the old tooltip action reads back and moves to the one tooltip key (with the action kept in
  Bindings.xml as the same toggle).
- Covers: the action is back in Bindings.xml as an alias; the step binds a free key to it, verifies it reads back,
  runs the move, verifies the key is on CINEMATIC_TOGGLETOOLTIPS, puts it back. The page shot of run 18 is already seen.

## Reevaluation before run 20
- Broke: nothing in the last runs; a report from play: the pin key did nothing in the gaps between quests, on the main
  chat window, on custom frames, and on the camera wheel on the screen.
- Unknown: whether the chat window fails on its own focus or only in its empty parts; whether a custom frame under the
  real cursor (no mouse focus) is found by its rectangle and held up by its own key; whether the wheel eases to clear.
- Covers: new step `reach`: the quest tracker and chat picked on the frame and in a gap (no focus), a test frame added
  as /cine add does and put under the real cursor (faded, pinned, let go, put back), and the wheel on the screen
  (pinned to clear, let go to rest, put back). Offline checks already pass both clients.

## Mouse buttons as the pin key (support case, 2026-12-23)
Goal: can a mouse button be the pin key (Discord asked for Ctrl+Left click)? Steps ctrlclick, midclick, button4, button5.
Run 1 qef49: SetBinding('CTRL-BUTTON1') takes and reads back; test-bug: MINIMAP_PING is no frame event on Forever.
Run 2 q795b, run 3 qa343 (Forever 71619): a real Ctrl+Left click on the minimap (mouse on MinimapCluster) ran Cinematic_PinFrame 0 times and the minimap's OnClick 0 times.

## Reevaluation before run 4
- Broke: that the override binding would run on a real click; the press never reached it over a frame (cause not proven: the UI taking the click first is likely).
- Unknown: do BUTTON3, BUTTON4, BUTTON5 reach the binding over a frame (the Keybinds page already lets players bind them)? Does Ctrl+Left click work over the open world (not needed: the pin key is for frames)?
- Covers: steps midclick, button4, button5 answer the first, one press each, Skip step for a missing button. The world case is left out on purpose.

Run 4 qc84a (Forever 71619): BUTTON3, BUTTON4, BUTTON5 override bindings read back; one real press each with the mouse on MinimapCluster ran Cinematic_PinFrame 0 times each (no positive control in the run: the real F9 key was proven in q16e7). Answer: no mouse button reaches the pin key over the minimap.
