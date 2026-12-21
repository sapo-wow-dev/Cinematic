# Action Zoom: plan (2026-12-21, built)

As built: the pause counts from the last scroll; Action has its own Camera speed
(wheelZoomActionSpeed, the move takes 0.6 / speed seconds); a stop turned off is
wheelZoomSkip<Stop>.

The user's wish: the wheel moves between set distances, one per scroll, and the next
one waits about 1.5 s, so you can't zoom all the way by accident.
Mock: Tools/action-zoom-mock.html. (The first mock, a tick box and rows of sliders,
was turned down: "think apple".)

## Page (Shoulder Cam > Wheel tab)
- Two cards on top, Smooth and Action, each with its moving picture. Only the picked
  one's settings show (hidden, not greyed).
- Action: a line from your character out, a dot per stop. Drag a middle dot to set
  its distance (in game the real camera goes there as you drag), click a dot to
  turn it off or on. Then Pause (Short 0.8 / Normal 1.5 / Long 2.5) and Camera speed.
- Smooth: today's settings; Extra each notch shows only with Faster on.
- No explaining text on the page.

## Behavior
- A scroll goes to the next stop in that direction, from wherever the camera is.
- More notches the same way are ignored until the pause ends; the other way acts at
  once.
- Motion: the Wheel Zoom dolly. Action has no Glide of its own (zoomKeys.DRIVE).
- Smooth is the default: nothing changes for anyone who doesn't pick Action.
- Needs what Wheel Zoom needs (Shoulder Cam applying, DynamicCam not zooming).
  Mouse wheel only.

## Code
- Core.lua: ns.DEFAULTS (style, stops, pause); zoomKeys.Notch picks a stop.
- Camera/ShoulderCam.lua: BuildShoulderWheelZoomTab. New controls: the cards, the
  stop line (drag and click), the three-way Pause.
- No migration (new keys).
- Cost: a few compares and one GetTime a notch; the move costs what the dolly does.
  The page's pictures animate only while the tab shows.

## Test
- Tools/offline/wheelzoom.lua: stops, the pause, turning back, a stop switched off.
- Kit test: lands on each stop on both clients; drag and click on the line, shots.
- Untested: the dolly in a fight and on retail.

## The Pause row (2026-12-21, built, passed in game run q086b)
The user: "short needs to be shorter. we also need a box to the right that shows the
value as well as allows us to override."
- Short 0.3 s (was 0.8). Normal 1.5 and Long 2.5 stay, the default stays 1.5.
- A box right of Long shows the seconds; type over it. Enter or clicking away saves,
  Escape puts it back, a comma counts as a point, kept to 0.1 - 5 s. A value that is
  no preset lights no tile.
- The pause counts from the last scroll (each ignored notch starts it again), so a
  long flick can't move two stops with a short pause. (As built: from the first notch.)
- Core.lua: ActionNotch sets actUntil on an ignored notch too.
- Camera/ShoulderCam.lua: BuildWheelZoomAction, one EditBox (InputBoxTemplate,
  ns.SkinEditBox) on the pause row; Short's value.
- No migration: unreleased. Cost: nothing new per frame; one GetTime per notch.
- Test: wheelzoom.lua (a flick longer than the pause, a 0.3 pause releasing),
  shoulderpage.lua (typed, clamped, junk, tiles), then one kit run of actionzoom.
