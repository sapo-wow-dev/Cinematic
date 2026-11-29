# Visions: Emote Vision's card stays where you drag it, whatever the Look tab's switch says (fix card)
Fix: with Style > General's Enable Style off, or Emote Vision's Look tab Enable Page off, dragging the card (Move, Edit Mode) saved its spot but the card went straight back above the speech lines
Found by: player case ("I'm trying to move the emote vision window but it keeps snapping back")
Code: Visions/EmoteVision.lua: ns.EmoteOpt (TAB), ns.CreateEmoteVisionStylePanel (switch tip, X/Y/Move/Reset); Style/Studio/Frames/Visions.lua: emote Position part; Locales/esES.lua
Clients: both
Base: e0ca906

## Before / after
- Before: ns.EmoteOpt put emoteVisionSpot, emoteVisionX and emoteVisionY under emoteStyle with the card's look,
  face and size. Either switch off (emoteStyle sits under styleGeneral since 6964dea7's audit, card
  2026-11-25-style-page-gate.md), Place() read the default spot "speech": the card snapped back above the speech
  lines on drop, and after every /reload, though the drag was saved. The Look page's X, Y, Move and Reset, and
  the Style Studio's Sits / Left/right / Down/up, greyed with the switch.
- After: where the card sits always comes from the saved settings. Its look, face and size still follow the
  switches (off: the defaults), as before. The switch's tooltip no longer promises the default spot; the Look page's
  X, Y, Move and Reset and the Studio's Sits, Left/right and Down/up are not greyed by it (Studio: free, as its Move
  button already was; options page: pageSwitch = false, as Cards' always-on controls). Edit Mode's right-click
  and the page's Reset still write the defaults: back above speech.

## Who relies on the old behavior
(`python -I Tools/audit.py refs emoteVisionSpot emoteVisionX emoteVisionY EmoteOpt`, every hit read.)
- Players: anyone with Enable Style or the Look tab off who had moved the card while it was on: their saved spot
  now applies (it was what they set; turning the switch on did the same before). Nobody else sees a change.
- Other features: Place() is the only reader of the three keys through ns.EmoteOpt. Edit Mode's cover reset, the
  Look page's Reset and Own(), OnDragStop write the db directly: unchanged. Dev/Sweep.lua's SETS_OTHERS
  (X/Y set Spot) still true. Dev/EmoteFitTest.lua stubs ns.EmoteOpt wholesale: unaffected.
- Other addons: none (no Support/ hit).
- Tests that encode it: Tools/offline/stylepagegatematrix.lua's emoteLook reads emoteVisionScale (still gated:
  unchanged). gateleftoutmatrix.lua, Dev/GatingTest.lua: page keys only, not these settings. 2026-11-25-style-page-gate.md
  said the switch turned off "size and spot": this card narrows it to size. No ledger or engine rule.
  Controls with pageSwitch = false are not greyed with Emote Vision or Enable Visions off either (as Cards').

## States (the matrix)
Enable Style on/off; the Look tab's Enable Page on/off; each setting ns.EmoteOpt reads from that tab (Spot, X, Y,
Scale, Look, Portrait), saved to something not its default. Outcome: the card gets "yours" or "default".
Test: Tools/offline/emotespotmatrix.lua forever
Test: Tools/offline/emotespotmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| emote-spot-switch | enableStyle=off key=emoteVisionSpot | default | yours |
| emote-spot-switch | enableStyle=off key=emoteVisionX | default | yours |
| emote-spot-switch | enableStyle=off key=emoteVisionY | default | yours |
| emote-spot-switch | page=off key=emoteVisionSpot | default | yours |
| emote-spot-switch | page=off key=emoteVisionX | default | yours |
| emote-spot-switch | page=off key=emoteVisionY | default | yours |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with Enable Style or the Look tab off who moved the card; Look, Portrait and Scale pinned
unchanged in all four switch states, both clients. Not proven offline (in game, Forever): Place() putting the card
at the saved X/Y after a drag and a /reload with each switch off; Edit Mode's right-click putting it back above
the speech lines; the Look page's X/Y/Move/Reset and the Studio's Position rows not greyed with the switch off.
