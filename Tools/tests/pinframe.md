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
