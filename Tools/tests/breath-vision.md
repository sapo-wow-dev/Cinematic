# Breath Vision: test ledger

Vitals Vision's Breath tabs (Atmosphere/BreathVision.lua): dark water edges and
the game's water art (screen effect 234, recoloured) closing in as your breath
runs out under water, the game's breath bar hidden meanwhile.

## Runs

- q8597 (manavision breath, Forever): probe of the breath timer. 5 pass.
  Rule forever.mirrortimer.breath-readable.
- qbd99 (screenfx, retail): the three water effects, for the user to pick.
  Still queued; not needed for Forever.
- qc27e (screenfx try=1, Forever): 123, 175, 234 drawn off retail. 175 and
  234 whole, 123 faint.
- q99f8 (screenfx try=1 color=, Forever): 233 and 234 in blue. 234 all blue
  (the user's pick); 233 missing-file green. Rule forever.screeneffect.files.

## Reevaluation before run 4

- Broke: nothing broke. Runs 2 and 3 were new questions from the user's own
  picks (does Forever have the art; can it be recoloured), each settled in
  one run. Run 4 is the first run of the built feature.
- Unknown:
  - Do the Vitals Vision and Vitals Style Breath tabs build in game, their
    controls clear of each other? (Menu Lab drew them offline with no findings.)
  - Does the page's Test draw the edges and effect 234's water on Forever,
    through Breath Vision's own drawer (not the screenfx test's)?
  - On a real dive: is it shown from the START event's numbers, the breath
    left worked out right, the game's bar hidden at once (the bar may be
    made after our event handler: the loop hides it the next frame)?
  - Coming up: the bar's alpha put back at the STOP (a pooled frame)?
  - In a fight: are the timer's numbers secret? (Not covered: a fight run
    costs 20+ minutes; Breath Vision leaves a secret timer alone, nothing
    shown, so the worst case is no edges in a fight.)
  - Water breathing (a pause?), Fatigue, retail, Classic Era: not covered.
- Covers: breathpages answers the first; breathtest the second; dive the
  third and fourth (one real action: dive, come up). The fight and the
  others are left out on purpose, as said.

## Run 4: q5e92 (built, first in game)

14 pass, errors +0. Tabs clear, Test drew edges and water, a real dive
hid the bar and put it back. Shot: at full the bright blue water covered
most of the screen and hid the dark edges (the water's frame drew over
them). The user: tone it down, and make it creep in, more urgent near
drowning.

## Run 5: the three stages

Toned down (water 0.45, wash 0.04, darker colours, edges over the water)
and the creep: a hint from 70% left, closing in to Full, urgent under
20% (edges surging on a quickening beat, the screen darkening). Asks:
does each stage read in game (shots at 60%, 35%, 12% of a real dive and
3 s, 6 s, 10.5 s of the Test)?

Result qef97: 18 pass, errors +0, but the shots show it far too faint:
no rim at 60%, faint corners at 35%, a slight dim at 12%; navy edges
lost against dark water, the water art nearly gone (out of a fight the
strength was 0.8 x 0.7). Test bug: the Test's urgent verdict read a
finished test (fixed sleeps drifted with the shots): now timed by the
test's own clock and needs it shown.

## Run 6: retuned

Out of a fight at full strength (Calm 1), Reach 40%, near-black edges,
water 0.7 between the two runs' blues, hint 30% reach / 50% dark,
darkening 0.7, the surge 40%. Asks: does each stage read now, the
urgent stretch clearly urgent, without the first run's blue glare?

Result qf3fa: 15 pass, errors +0. The Test (on land, new defaults) reads
in three stages: faint corners at 3 s, dark edges with blue at 6 s, the
screen near black at 10.5 s. The dive still looked faint: it drew with
the first build's Reach 30% and Strength out of combat 70%, kept in the
saved settings (CinematicDev.lua) since run 4 and read while the Style
tab is on (the Test step leaves it off, so read the defaults). Not known:
what wrote them to the saved settings.

## Run 7: the dive at the defaults (reevaluation)

Seven runs: probe 1-3, build 4, look 5-7. Runs 5 and 6 each found a look
problem in the shots (too faint, then old saved values); the checks all
passed both times, so the shots are what decide this feature. Run 7 sets
every look setting to its default for the dive and logs the look in use.
Next if it's faint again: the user's eye, not another retune run.

## Reevaluation before run 7
- Broke: the look was judged from numbers and checks, which passed every
  time; only the shots showed it too bright (4), too faint (5), and the
  dive at old saved values (6). The test set the stage thresholds to the
  defaults but not the look, so the user's saved Reach 30% / calm 70%
  from the first build drew the dive.
- Unknown: does each stage read underwater at the default look (faint rim
  at 60%, closing in at 35%, urgent and dark at 12%)? What wrote the
  first build's values into the saved settings (not tested here)? Fights,
  water breathing, retail, Classic Era: left out, as in run 4.
- Covers: the dive step alone answers the first (every look setting at
  its default, logged, a shot at each stage). The saved-settings question
  is for the code, not a run; the others are left out on purpose.

Result q2027: 9 pass, errors +0, the look in use at its defaults
(strength 0.8 x calm 1, reach 0.4). Shots: at 60% bright water, only a
light dim at the edges (the hint); at 35% the corners and top close in
dark; at 12% the whole screen dark blue, edges in. Reads as a creep.
