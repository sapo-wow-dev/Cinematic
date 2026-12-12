# Range Vision (was Range Hint): many looks (try them all, keep what lands)

2026-12-02, the user: "this should be a vision. it has some graphics that some
normal users might not want loaded in". Now Range Vision in the Visions hub
(Combat band, dev copy only, red X): Visions/RangeHint.lua and
Visions/RangeLooks.lua in ns.Module("visions") (Load Visions off: none of it
loads), one switch handleRangeHint under Enable Visions (showInRange gone),
its own Show in row "range:vision" (In combat ticked) on its page instead of
the Interface HUD row, tabs Vision / Look (Range Hint Style, in the Style hub's
Visions band). Setting keys kept (rangeHint*, rangeLook*).

Status: building 2026-12-02 (the user: "build a bunch of different options and
see which ones land"). Dev copy only, as Range Hint itself (dev-only since
2026-11-25). Ledger: Tools/features/requests.md (range line), tests
Tools/tests/range-trail.md. Mockups: this session (trail + ripple, two halves,
five ideas, mobs you can hit, five edges).

## Where (the user picked, 2026-12-02)

Range Hint icon > Settings tab: folder tabs by where the look shows, each tab
a switch (ns.TabContainer, "tabOn:Range Hint/looks:<n>"), a tick per look
inside, any mix on at once:

| Tab | Looks (setting) | Default |
|---|---|---|
| Under you | ~~Mark (rangeLookMark)~~ | removed 2026-12-05 |
| | Spell icon (rangeLookSpell) | off |
| | Trail (rangeLookTrail): dots or chevrons (arc removed 2026-12-05) | chevrons, 1 mark |
| | Reticle (rangeLookReticle) | off |
| | Ripple (rangeLookRippleYou): a choice since 2026-12-05, was a tick | off |
| Nameplate | Lock-on brackets (rangeLookBrackets) | off |
| | ~~Name warms up, Hanging dots, Dotted underline, Dim the nameplate, Ripple on the nameplate~~ | removed |

Removed 2026-12-03, the user: "D is the only nameplate feature I like ... keep
the corner option and remove the rest". The nameplate ripple first started 80
px wide over the bar; sized round the plate (the round ring art stretched flat)
it read as a fat-ended ellipse, "visually this looks terrible". A saved pick of
one of the four is brackets now (Migrations.lua, ns.RangePlateLooksTrim). Don't
bring them back without the user asking.
| Screen edge | Vignette (rangeLookVignette, new 2026-12-05) | off |
| | Letterbox squeeze (rangeLookLetterbox) | off |
| | ~~Warm edge, Focus pull, Top edge, One edge flash~~ | removed 2026-12-05 |
| Camera | Camera breathes (rangeLookBreathe) | off |
| | Camera leans (rangeLookLean) | off |
| Click | Line list (rangeLookClick: None, Tracer, Bolt, Lightning) | None |
| | Click ring (rangeLookClickRing) | off |

Trimmed 2026-12-05 (the user's notes): Under you lost Mark ("if a player
wants they can use trail of chevron and style it to have 1") and Arc of dots;
its default is Trail of chevrons with Most marks 1 (3 since 2026-12-12); Ripple is one of its
choices, rings pulsing under you while out of range (the gap shorter the
closer you are) and one more coming in. Screen edge: one soft vignette and
the letterbox ("these all look bad"). Click: the line a list, only Tracer,
Bolt and Lightning; Lightning rebuilt (a leader, three strokes, forks; it
"looks a bit fake"). Saved picks moved by Migrations.lua's
ns.RangeLooksTrim. Don't bring the removed looks back without the user asking.

Footprints: dropped (the user). Center dot tint, sound: not in.

## How

- Steps: RangeHint's 10/s check also asks every attack on your bars with a
  range at or past your main spell's: steps = how many don't reach (cap 4).
  0 = in range. ns.RangeHint.State().steps / .stepsMax.
- Visions/RangeLooks.lua (dev copy, CinematicDev.toc) draws every look from that
  state, its own OnUpdate only while a look is on and there's a target.
- Nameplate looks: our frames anchored only to the target's plate
  (rule forever.plate.line-end-not-ours: anything on a plate may only depend
  on that plate). No plate, or a forbidden one: nameplate looks skip.
  Name warms up: our own copy of the name (font and text read, rule
  forever.plate.name-restricted) laid over the game's, tinted.
  Dim: a dark veil over the plate, never the plate's own alpha (CineMode owns it).
  Ripple: round the plate's bar (the mob's feet can't be found from the plate).
- Screen edge: one full-screen overlay (ns.AddOverlay: stays when CineMode
  hides the UI). Focus pull reuses Textures\Focus (Haze's art).
- Camera: breathes = CameraZoomOut / CameraZoomIn one step back on the way in;
  leans = the game's enemy focus strengths eased up while out of range, down
  in range (as Shoulder Cam's Turn to your target; skipped while that's on).
- Color: every look takes the mark's color (Range Hint Style's Color by).

## Not in this build (say so)

- Per-look sizes/strengths on Range Hint Style: after we know which land.
- Camera looks in a fight: untested; the test run says.

## Test

Offline: Tools/offline/rangehint.lua grows a looks check (steps from stand-in
answers, each look's frames shown/hidden). In game: Dev/RangeHintTest.lua step
"looks2": every look on in turn with stand-in steps 3, 2, 1, 0, a shot each,
on a targeted mob (one action), hands off after.
