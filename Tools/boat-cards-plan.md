# Boat, zeppelin and tram cards: plan (2026-12-20, nothing built)

Ledger of facts and runs: Tools/tests/boat-cards.md. Rule: a timer is shown
only when it can be trusted, and it says how sure it is. Unknown beats wrong.

## What we know (tested, Forever, one line: Steamwheedle <-> Powderfuse)
- No event, vignette, yell or nameplate says a boat is coming or leaving.
- Aboard and departure are told by position. Crossing about 72 s, dock wait
  about 63 s, loop 271.0 / 271.2 s: a fixed loop (two rides, 4 crossings each).
- Loading screen starts 34-42 s after leaving (same direction within 0.3 s).
- GetServerTime() gives the same clock to everyone. GUILD addon messages come
  back to the sender; a whisper to yourself does not.
- Run 4: aboard = place moves 6+ yd/s faster than your own speed for 3 s. It
  holds while walking the deck, first true 6.4 s after leaving, and stays off
  in travel form along a dock and off a fall. The boat reaches about 40 yd/s.
  The vehicle calls read false aboard; no area points; no tooltips on boats.
- Not tested: zeppelins, the tram, other docks, party, YELL, a message
  reaching another player, the phase after a restart, how far a prediction
  drifts over hours.

## Layers (each one fails safe: it drops to "unknown", never shows a guess)

### 1. Am I aboard (one tested rule, then a confirm)
- Position moves 6+ yd/s faster than GetUnitSpeed for 3 s (run 4). The speed
  rule (over 25 yd/s) is dropped: 25 s late.
- Confirm: the start was at a dock in the table; a loading screen about
  34-42 s later, or the arrival subzone.
- Out: UnitOnTaxi, IsFalling, IsFlying. A jump, secret read or combat drops
  that sample only, never the ride.
- The boat slows below the rule a few seconds before it stops: once aboard,
  the ride ends on standing still, not on the rule going false.

### 2. Which line (never from one clue)
- Dock table: the berth positions (about 19 points, from the route data, the
  user decides whether to ship them). Origin must be within a few yards.
- Shared berths (Auberdine 295 and 11167, tower pairs 50-60 yd): tell by the
  track after leaving and confirm by the destination zone name and berth.
- Three-stop line (11167): an ordered list of stops, each leg its own timer.
- A ride that starts at no dock is ignored, never guessed.
- Run 4: no boat tooltips and no map points at this dock.

### 3. Exact times
- Departure = the sample before the first move (error 0.5 s or less), kept as
  a server time. Also keep the arrival: departure = arrival - the leg's trip.
- Grade each sighting: exact (stood still first and saw it leave), by arrival
  (moved at departure but stopped at the berth), shared (told by someone).

### 4. The timer
- Per route: leg A to B, leg B to A, dock waits, loop. Ours are measured; the
  rest are learned in game (the first departure gives the phase, the second
  gives the loop) or measured by us, never copied from another addon.
- Re-anchor on EVERY sighting: a 0.2 s loop error is 60 s after a day.
- Prediction age shown: an old one says "about"; past a limit it is hidden.

### 5. Self-check and restarts
- A departure more than 3 s from the prediction means the schedule moved
  (restart, or a bad share): drop that route's timer, learn again.
- Also drop on a restart message (a locale-safe check, secret-safe), and
  ignore shared times older than the newest drop.
- No hard-coded maintenance day.

### 6. Sharing (off by default, one General switch)
- Sent: route id, departure server time, grade, version. Nothing else.
- Guild and party first. YELL, friends, Battle.net: only after a probe.
- Receive: reject wrong prefix, wrong version, an unknown route, a time in the
  future, or one more than a day old, an oversized or odd payload; rate-limit
  per sender and per route; own exact sighting beats shared; two shares that
  disagree: the newer one, and a sighting by us settles it.

### 7. What the player sees
- Departure card, arrival card, ride timer, dock countdown (the agreed look,
  like the flight cards). Marked "about" for shared or old, hidden when unknown.

### 8. Situations the build must survive
In combat or dead on deck, logging in or out aboard, /reload mid-crossing
(state kept with server times), disconnect, a summon, a loading screen (reads
nil), two boats in sight, a flight over the boat, an alt on the same account,
zones without any dock (no polling at all).

### 9. Performance
Sampling only inside a zone with a known dock, or aboard; 1 s at a dock, 0.5 s
while a ride starts or ends; no allocation per sample (reused tables); nothing
runs elsewhere. Measure with Tools/perf before it ships.

## Tests (each earns its run; the whole probe is one run)
1. Offline first (Tools/offline): a boat simulator with walking on deck, a
   loading screen, secret reads, a restart shifting the phase, bad and
   malicious messages, drift, two boats. Must pass before any run.
2. Probe runs 1-4: done.
3. Prediction soak: save a departure, predict an hour later, ride, compare.
4. A zeppelin ride and the tram; another dock with shared berths.
5. A message reaching someone else (a second player, or an alt).
6. The confirm run of the built feature (full).

## Decisions (settled 2026-12-20, build OK'd)
- Ship the dock points from the game's route data (Visions/DockData.lua).
- Zeppelins are in the first release, after one zeppelin ride in the test.
  The tram is not (not in the route tables).
- "Boat departure" and "Boat arrival" start OFF, after the flight rows:
  existing players see no change. Sharing is off by default too.
