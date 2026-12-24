# ForeverFaces (Forever 3D Portraits)

Version read: 1.0.13 (forever; latest on CurseForge, uploaded 2026-12-07), 2026-12-24

## What it is
Puts a 3D model of the unit in place of the flat portrait on the game's unit frames
(player, pet, target, focus and their targets). Nothing else on screen: no frames
of its own but a settings window.

## How a player starts it
- On by default (`ForeverFacesDB.enabled ~= false`); `/ff` or `/foreverfaces` opens its
  window (ForeverFacesWindow, UI.lua:384). A minimap button, `minimapShow`.
- Saved table `ForeverFacesDB` (keys `enabled`, `minimapShow`, `welcomed`).

## What each part needs before it shows
- The 3D model: a unit on the frame and the addon on. Built the first time a portrait
  texture is set, as `PlayerModel` children of the portrait texture's parent
  (Portraits.lua Build: `host = texture:GetParent()`, so PlayerFrame.PlayerFrameContainer
  for the player). Unnamed, with unnamed `back`, `cover`, `shade` and `ring` frames beside it.

## Set up for a test
- by code: nothing to set; `ready()` is a shown PlayerModel under the player portrait's
  parent and `ForeverFacesDB.enabled ~= false` (Dev/ForeverFacesSupportTest.lua).
- by hand: if its portraits are off, `/ff` and turn them on.
- out of reach: its code is in its private table.

## Surprises
- It hooks the game's flat portrait texture (SetAlpha, SetVertexColor, Show/Hide,
  SetTexture/SetAtlas) and keeps it at alpha 0 while a model shows: a SetAlpha(0) on the
  flat texture on every fade step is its, not ours (proven q980f).
- It writes no alpha to the model during a fade: our SetAlpha steps on PlayerFrame never
  reached the model, so the face stayed up round a faded frame (proven q14bc, q5c00,
  q980f: bars gone, both faces up). The fix works on the real addon (q1f61, 2026-12-24, level 10
  Paladin, ForeverFaces alone): the player's face written 0.83 down to 0 with the frame and gone
  in the shot, the target's face to 0.05 (the frame's own floor) and gone, both back up with
  their frames; 4 of 4 models in the unit frames followed. A PlayerModel doesn't take its parents' alpha (engine
  rule forever.playermodel.ignores-parent-alpha).
- Every alpha on PlayerFrame, its container, the model and the flat portrait reads as a
  secret in Forever; only what is written (a SetAlpha argument) is readable (proven q5c00).
- The page's scan lists nothing for it: no named frame draws its models. Handled by
  PortraitModels.lua, which finds models in the game's unit frames and writes the frame's
  alpha onto them (not by name).
