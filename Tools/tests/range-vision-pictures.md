# Range Vision pictures and ripple: test ledger

2026-12-12, the user: "some of the under you icons for range vision look a
little cheap", "also this ripple looks a bit cheap". Built: Under you's and
Nameplate's Look tiles draw the look as it is in game (RangeLooks.lua's
ns.MakeRangeLookScene), small icons cropped or made for 18 px, the ripple
three thin glowing rings (Media/make_range_art.py's wave art). Kit step
pictures in Dev/RangeHintTest.lua.

Offline: rangelooks.lua (scenes' pieces, three rings, rhythm), the look
snapshot (only the ripple's lines changed), Range Vision lab (ripple: no
findings), Menu Lab (Forever, retail, gamepad, deDE, ruRU: no new findings).

## Runs

- Run 1 (rangehint pictures). Unknown: do March's, Halo's and the plate
  looks' real game art look right in the scenes (offline has stand-ins); do
  the ripple's new textures load, and how does it look on the real character?
  Result qf45f: skipped, nothing checked. A test bug: the step asked for
  ns.rangePlaceOpen before opening the page that makes it (the dry run had
  opened it already). Fixed: asked after, a fail that names what's missing;
  dry-run again with the page not made.
- Run 2 (same step, same questions).

  Result qa519: 11 pass, 0 fail, 0 errors. All 8 shots looked at. The ripple:
  three thin rings flat round the feet, its art loaded. Tiles and the two
  small icons right. Fixed after, from the shots: March's arrows a speck (64 px
  art, thin band: each art its own size now), Halo's additive art in a black
  box on its swatch, the game's bold corner white (tinted as in game). Not seen
  in game since: those three.
