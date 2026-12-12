# Range Vision beacon's turn: test ledger

Goal: Beacon's Circle, Diamond and Arrow (and Halo's ring) move without a
glitch at the far end of each loop.
Code: Visions/RangeLooks.lua (YouArt.OutAndBack, BeaconMotion, HaloMotion).

2026-12-12, the user, of Beacon: Circle: "glitches out a bit as it gets to
the largest size". The pulse was one Scale on the game's BOUNCE looping.
Known before: a BOUNCE Translation jumps for a frame as it turns (the
nameplate marks, Plates/PlateParts.lua's BOB_TIME, seen in a capture). Built:
two moves in turn (out, then its inverse), REPEAT, as the game's own proc glow
pulses (SpellActivationOverlay.xml, the Forever export).

Offline: rangelooks.lua (each motion closes, no BOUNCE in the file),
rangerowskit.lua (the step dry-run), Range Vision lab (a move on BOUNCE is
a finding now; beacon and halo: none).

## Questions

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does a BOUNCE Scale glitch at its turn too (row A)? | forever | yes, seen by the user | q9ed5 |
| Q2 | Is the out-and-back pair clean, at both ends (row B)? | forever | yes, no glitch seen | q9ed5 |

Row A clean and row B clean: BOUNCE isn't the cause; run 1's per-frame
progress and the live look's redraws (DrawBeacon's SetSize and SetPoint while
the pulse plays) are next. Row B glitches: each frame's size worked out in
code, as the nameplate marks do.

## Runs

- Run 1 (rangehint beaconturn): Q1, Q2. Result q9ed5: 2 pass, 0 fail, 0
  errors. The user: row A glitches, not row B. The progress the game reports
  is smooth for both (row A 0.999, 1.000, 0.998 over the turn), so the jump is
  in the drawing: a progress log can't catch it, only eyes or a capture.
  Settled.
