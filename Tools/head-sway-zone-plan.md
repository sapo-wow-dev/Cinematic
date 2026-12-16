# Head Sway by zone: plan (2026-12-16) - PARKED by the user 2026-12-16, nothing built

Why parked: on retail (where housing is) 0.01 live turns sway off and a hearth keeps it, but writing the loaded value back did not clearly turn it on (q3a98, q0496), so a rule would be off-only until a reload there. Works both ways on Forever (q2998, q4322). Fallback reply to the player: "house" in the Shoulder Cam's Show in. Real house entry never tested.

A player (Discord, 2026-12-14): turn Head Sway off automatically while housing
on retail, so the camera doesn't sway while placing objects. Sapo's idea: a CQL
rule, so it can be controlled by zone name. Session "Sway show-in by zone name".

## What we know

- **Live on/off works** (rule `forever.camera.head-strength-tiny-live`, run q2998,
  Forever): loaded on at Strength 4, writing `test_cameraHeadMovementStrength`
  0.01 live took sway to off level (0.0003 vs 0.0035 loaded, off ref 0.0005);
  writing 4 back live took it fully on again (0.0038). Only a write of **0** is
  one-way (q24dd). So a rule writes 0.01 for off and the loaded value for on:
  no reload, no per-frame work.
- It has to be **loaded on** first (written at ADDON_LOADED, as today): a rule
  can only switch off and on again what a reload put on. A rule can't turn sway
  on in a session where it loaded off.
- CQL already has `zone:<uiMapID>` (a zone and what it holds) and
  `subzone:"name"` (RuleAxes.lua), with ZONE_CHANGED* events. The Shoulder Cam's
  own row is `shoulder:cam` (default "not indoors or instance"), read with
  ns.RuleFactsNow + ns.RuleShows.
- Why not a plain "Show in" row for sway: it was dropped on 2026-12-11 because
  off was one-way. That reason is gone for off/on writes of 0.01 and the loaded
  value (Forever, one run).

## Not known (the probes answer them)

1. **Retail**: does 0.01 live turn sway off and the loaded value back on? (An
   earlier retail run called live raises "not settled": q4292.) Probe A.
2. Does a **real zone change** (loading screen, e.g. into a house) keep or reset
   the written values? The game resets them at /reload; a map change is untested.
   Probe B, in the build's test, asked where the player is (no trips).
3. Is the Standing Strength knob usable too? Not needed: Strength 0.01 is enough.
   Dropped.
4. Whether the housing zone's name/map is a stable `zone:` id on retail: read
   in game when built (the rule editor's "Here" fill-ins).

## Design (to confirm)

- A CQL row on the Head Sway tab: "Turn off in" ... a rule, default empty (no
  rule: nothing changes for anyone, the saved settings stay as they are).
  Placement and its label are the user's call (ask-where-settings-go): options
  (a) a row under the tab's switch, (b) inside the Shoulder Cam's own rule.
- State: when the rule is true, write 0.01; when false, write the loaded value
  (`ns.HeadSwayLoadedValue("headSwayStrength")`); only when loaded "on" and the
  strength is not 0 itself. Re-evaluated on the rule's events (zone, subzone,
  loading screens), never per frame. A change of the strength slider while
  "off by rule" is kept for the next on.
- DynamicCam up, or loaded off: nothing written, as now.
- The tab's reload line is unchanged: a rule never owes a reload.

## Cost

One CQL read per zone event (ns.RuleShows is cached per facts stamp) and at most
one SetCVar when the answer flips. No tables, no per-frame work, and no cost
with an empty rule (no zone axis is read until a rule names it).

## Tests

- Probe A (retail, one run, no code): `headsway backsetup partial` on retail.
  Reads: loaded, 0.01 live, 4 back, off ref. Pass = the same off/on as q2998.
- Offline (Tools/offline/headsway.lua): rule true writes 0.01 once, false writes
  the loaded value once, flipping twice = two writes, empty rule = none, loaded
  off / DynamicCam = none, strength 0 = none; both clients.
- In game (after the build): a zone-rule step that sets `zone:`/`subzone:` for
  where the player stands, checks the CVar flips and the dance reads off then
  on (Probe B), ONE real action; asks where the player is first.
- Existing players: no setting changes, no migration (a new key, default empty).
