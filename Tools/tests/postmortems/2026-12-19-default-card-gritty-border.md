# Post-mortem: Default card gritty border
Date: 2026-12-19. Runs: 10 (budget 3), 1 wasted. Ledger: Tools/tests/emote-card-redesign.md

## Runs (from the queue's history)
  run 1 qd77b emotefit classic2 | why first | answers: Does Classic's new game-art border draw, clear of the close button, emotes and drain line? | forever DONE pass=5 fail=0 skip=0
  run 2 qe24d emotefit classic2 | why next-build | answers: Does the three-part rim draw like the minimap's, clear of the emote box and drain line? | forever DONE pass=5 fail=0 skip=0  WASTED (user-redo)
  run 3 qff5e emotefit classic2 | why user-redo | answers: Is the rim's color like the minimap ring's, its pale line subtle? | forever DONE pass=6 fail=0 skip=0

  run 4 qd74d emotefit classic2 | corner fix | forever DONE pass=6
  run 5 q982f emotefit classic2 | mock C border | forever DONE pass=6
  run 6 q9456 emotefit backs | the user asked to see four backgrounds in game | forever DONE pass=12
  run 7 q9c45 emotefit backs | backgrounds built into the card | forever DONE pass=8 (q48a3 pulled before running: either client)
  run 8 q9541 emotefit backs | new ask: the reply tray gritty too, built from mocks | forever DONE pass=28
  run 9 q729d emotefit backs | new ask: the timer as a slim cast bar; pad check added after queueing | forever DONE pass=42 fail=1 (pad type nil)
  run 10 qe396 emotefit backs | new ask: each toast's tray in its card's color, built from mocks | forever DONE pass=42 fail=1 (pad type nil again)

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->
- Run 2 (qe24d): the strip drew silver-white and dimmed both bands. I opened the shots and called it a match by shape; I never compared its colors with the minimap ring in the same shot. The user saw it.

- Background mocks boosted each texture's contrast, which SetVertexColor can't do; the user picked C from a picture the game could not draw.
- q48a3: a gamepad test queued without --client, so Retail could have been asked to run it.
- The pad check added for run 9 failed in runs 9 and 10 alike, right after the gamepad UI was turned on and reloaded; its cause is still not known.

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->
- Sampling the rim and the minimap ring in one screenshot (done on run 3: band 6f5335 vs 6c5234).
- Composing the sheet's cross-section offline with the layers' blend modes: it reproduced the silver strip from run 2 and picked the new colors before run 3.

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->
- Tools/offline/emotelooks.lua: "the band is bronze, not silver" and "the pale line is two faint copies" pin the user's call.
- No kit change: a general offline color check needs the style lab to draw added and greyed textures from the game's sheets, which is its own piece of work.

- Mocks now drawn with multiply only (scratchpad plain()); no repo mock tool exists to carry that rule.
- Memory retail-no-gamepad: gamepad tests are queued with --client forever.
- Tools/offline/emotelooks.lua pins each look's background; the rim line above now reads "the rim is bronze".

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: user-redo
