# Frame hider: plan (nothing built)

Status: plan + mock, 2026-12-24 (Tools/frame-hider-mock.html, 5 views). Asked by the user.
No `.lua` changed.

## The wish

A general "hide these frames while X" tool. A list of frames per feature, starting
with the Cast bar and the Profession window. Players add more with a search, or
take some off. Reusable by other Visions.

## What is there today

- Craft Vision hides the cast bar and the profession window by hand
  (`Visions/CraftVision.lua`: `CAST_BARS`, `WINDOWS`, `HideCastBars`, `ShowCastBars`).
  The window goes to alpha 0, not Hide (a Hide closes the trade skill).
- Camera's Fishing hides the cast bar its own way (`Camera/Camera.lua` ~574,
  `hideFishingCastBar`). Two hand-made copies of one idea.
- Custom frames (`db.extraFrames`) and Find frames (`FrameGuess.lua`, the Addons page
  search) already list and find frames by name. Those fade a frame by a row's rules
  (CineMode, Show in). They do not hide it "while a feature runs".
- `ns.ReapplyCastBar` (Frames.lua ~779) puts a bar back to its CineMode fade after a vision lets go.

So this is not a second Custom frames: it is "a feature holds these frames hidden while
its moment runs", with the list edited by the player.

## Design

One service, `ns.FrameHider`, in its own file (`UI/FrameHider.lua`, Visions module).

- **Owners and sets.** A feature owns a set: `ns.FrameHider.Hold(owner)` at the start of
  its moment, `Release(owner)` at the end. The set is `db.hiderSets[owner]` = list of
  frame keys. A missing set = the starting list from the code (Craft Vision: Cast bar,
  Profession window), so existing players get it with no migration and no change in what
  they see.
- **Keys.** A key is a friendly name that stands for one or more globals
  (`Cast bar` = `PlayerCastingBarFrame`, `CastingBarFrame`, `GamepadPlayerCastingBarFrame`;
  `Profession window` = `ProfessionsFrame`, `TradeSkillFrame`, `CraftFrame`), or a raw
  global name for anything else. Friendly names come from the Standard Frames rows, a
  short list of game windows, and found frames.
- **How it hides.** Alpha 0, never Hide (Hide closes windows). Per frame it remembers the
  alpha it found and puts back only if the alpha is still 0 (as Craft Vision does now).
  A count per frame across owners: two features holding the same frame, it comes back after
  the last one lets go.
- **Fade rows.** A held frame that a row fades (cast bar) is put back through that row
  (`ns.ReapplyCastBar` for the bar; a general `ns.ReapplyFrame(frame)` for the rest).
- **Search.** Reuses Find frames' scan. Order: on screen now, game windows, other addons.
  Pick with mouse reuses the hover lookup (`ns.MouseFocus`): settings close, the frame
  under the mouse is outlined and named, click adds, Escape cancels.
- **Reuse.** Craft Vision and Fishing call it first (the two hand copies go away).
  Any Vision after that is Hold/Release plus a tab.

## Where it goes (the user picks)

- **A** (mock 1, 2, 3): a **Hidden frames** tab on each vision's page, plus
  **B** (mock 5): one **Hidden frames** list on the Visions hub, one card per vision.
  Recommended: A and B together; the data is one place, the hub only lists and opens.
- Or only A, or only B.

## What it touches

Craft Vision (calls it instead of its own hide code), Camera's Fishing bar, Frames.lua
(the put-back hook), Options (the tab and the hub list), `Core.lua` defaults
(`hiderSets`), a What's new entry (new tab, new control). Nothing changes for a player who
does not open the tab: the default lists equal what is hidden today.

## Clients

Forever and retail both. Frame names differ: the key lists carry the retail and Forever
globals side by side (as `CAST_BARS` does). A global that does not exist is skipped.

## Risks and unknowns (to prove, not assume)

- A frame at alpha 0 still takes clicks. Fine for the cast bar; a big window held
  hidden can block clicks behind it. The vision's moment is short, but not checked per frame.
- Protected frames in a fight: whether alpha on every frame in the search list takes in a
  fight is not checked. Plan: the hold refuses a frame whose SetAlpha is blocked, says so
  once, and skips it.
- A frame whose own code sets its alpha every frame (the game's cast bar does) needs the
  per-frame re-hold Craft Vision has in `Update`. The service does it from one frame,
  only while a hold is active.
- Frame the player adds that the game rebuilds (a new global each time) would not stay held.

## Performance

Idle: nothing runs, no frame, no hook. Hold: one small frame with an OnUpdate that
re-sets alpha 0 on the held frames only, and only while a hold is active (Craft Vision
already does this per frame for 2 frames). Per hold: one table lookup per frame key, no
garbage after the lists are built. Search: one scan of named frames when the popup opens,
not per keystroke (a filter over the kept list).

## Test

- Offline `Tools/offline/framehider.lua`: hold/release, two owners on one frame, put
  back only if still 0, a missing global skipped, defaults with no saved set, a Reset.
- One kit test (extend Craft Vision's `Dev/CraftCastProbeTest.lua`): craft with a third
  frame added (Bags open), shot during the hold, shot after: back.
- Existing: `Tools/offline/craftvision.lua` stays green with Craft Vision on the service.

## Size

Medium (a session): the service, the tab, the hub list, moving Craft Vision and Fishing.
