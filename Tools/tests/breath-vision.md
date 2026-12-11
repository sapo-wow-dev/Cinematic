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
