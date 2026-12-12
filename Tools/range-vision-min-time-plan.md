# Range Vision: a least time up, per row (2026-12-12, BUILT; in-game steps: rangehint keep, keepzoom)

The user: the camera and edge effects "can be quick jarring if you happen to
target an enemy right before you cross the range threshold"; a setting per row
to keep the animation X seconds, "maybe default to 1.5".

Today (offline bench, crossed 0.3 s after targeting): the camera goes out
1.5 yd, then back in 0.3 s later; the letterbox and the lean turn round after
0.3 s too. While out and While in have no least time. Coming in, Going out and
the two presses have a fixed 1.5 s (ARRIVE_HOLD).

## What it does

- One number a row: `rangePlaceKeep<Place>`, 1.5 to start with, 0 to 5 s.
  Not Click's (its Length and Speed are its style's).
- While out / While in: once up, it stays up at least that long, counted from
  when it came up. Up longer than that already: it goes as you cross, as today.
- Coming in, Going out, Press out, Press in: how long they show (the fixed
  1.5 s today). Never under 0.5 s there: at 0 they'd never show.

## Rules (each a case in the offline check)

1. Counted from when it was really up: its When says so AND its Show in row
   says here. A row on In combat, the enemy targeted before the fight and the
   range crossed, then the fight starts: nothing comes up in range.
2. No live enemy (cleared, dead, a friend): gone at once, as today
   (state.foe, the master gate).
3. Another enemy targeted: Camera and Edge finish their time (tabbing from a
   far enemy to a near one gives the same jolt, 0.3 s on the bench); Under
   you, Self highlight and Nameplate go at once, they'd say the new enemy is
   out of range.
4. Its When or spell changed, its look set to None, its page switched off, or the Test or Edit Mode: no time
   carried over.
5. Back out again during the time: it just stays up, its count not restarted.
6. While kept, its looks hold the last step they had (want), not 0.
7. The arrival (ripple's ring, reticle's lock, halo's and plate's flash) plays
   as the look goes, not at the crossing: Draw reads `reaches`, so it would
   flash with the look still up, and the reticle's is cancelled while its
   target is over 0.
8. The spell icon with a Show after (rangeHintDelay): never first shown during
   the kept time. (Its least time counts from the crossing out, not from when
   the Show after lets it up.)
9. No answer from the game: gone, as ever.

## Where

- Visions/RangeHint.lua: the defaults; WhenShows (shared with the preview)
  keeps it; CheckPlace gives it here / changed and times its end (one
  C_Timer.After with HoldOver, as the arrive hold); OnPress and PressOver use
  the row's time; the target change; Motion (8). Tick's "here changed" branch
  runs a Check, for (1). ARRIVE_HOLD stays as the default's number, the tests
  read it.
- Visions/RangeLooks.lua: Draw's arrival (7); the preview's Answer, arrival
  and press hold, and Seek clears the new fields.
- Options.lua: "Show for at least" slider under the When popup's buttons (not
  Click's). RecordKey on the page's content, not only the popup's pane, or
  Reset page misses it; a search stand-in; the popup stays open as it's dragged.

## Cost

Nothing per frame. A compare or two per place at a check that runs anyway, one
timer per kept crossing, no table or closure. The camera and edge draw no more
than now: they rest while held still.

## Test

- Offline: rangeplaces.lua gets each rule above, with the camera's zoom calls
  counted; rangepress.lua (its time per row); rangeresetmatrix.lua (the new
  keys); rangelookssnap.lua with the time at 0 = today's drawing, unchanged;
  rangerowskit.lua dry run; Menu Lab for the popup in every language.
- In game, one short step in rangehint on stand-in answers (RH.Fake): camera
  breathes and the letterbox, crossed at 0.3 s: up 1.5 s, then one move back.
  A shot of the popup.
- Size: medium, one session, one commit. No migration: dev copy only.
