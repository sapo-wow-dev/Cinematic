# Boat / zeppelin cards: test ledger

Goal: a card when your boat or zeppelin comes in, naming where it goes.
Code: none yet (probe: Dev/BoatProbeTest.lua, /cine debug boatprobe). The card
would sit with the other moment cards (Visions/CardMoments.lua).

## Questions

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the API have a transport arrival event or schedule? | forever | NO event or function by that name in the API list (only UnitOnTaxi); hidden signals: Q4-Q6 | Tools/engine/api/forever.txt |
| Q2 | Does your position read outdoors (to know the dock)? | forever | YES | rule forever.unit.unitposition-axes |
| Q3 | Does it read on a moving deck, and can "aboard" be told? | forever | YES: the place moves 6+ yd/s faster than your own speed for 3 s, also while walking about | runs 1 and 4, rule forever.transport.ship-reads |
| Q4 | Do dock masters or crew say or yell anything as it comes in? | forever | NO on this boat (none all ride; 23 s watched before sighting); zeppelins untested | run 1 |
| Q5 | Do crew NPCs' plates appear as it comes in (names, npc ids, how early)? | forever | NO early warning: one new plate (Sadi 260359) 3 s after sighting, walking up to it | run 1 |
| Q6 | Any other event, vignette or map point around the arrival? | forever | NO (nothing but mouse and movement events before sighting; 0 vignettes, 0 area points) | run 1 |
| Q7 | Is the crossing a loading screen, and what reads after it? | forever | YES; reads are junk until LOADING_SCREEN_DISABLED, then fine | run 1 |
| Q8 | Do two platforms of one tower differ enough in position? | forever | open: needs positions from both (a later ride, or the dock table) | |
| Q9 | A line with three stops, or a harbor with several boats: is each boat known from its berth? | forever | open (asked 2026-12-20). Design: a dock is a berth position, a line is an ordered list of stops. A shared berth: tell by the track after leaving | route data, or rides |
| Q10 | Deeprun Tram: does position read inside it? | forever | open: it is inside an instance | a tram ride |

Route data (the game's TaxiPathNode table, build 1.60.1.71542, downloaded by
the user 2026-12-20): 14 paths have nodes with a wait, so every dock and its
position is there, on both maps. Path 11391 is run 1's ride, its two stops
20-25 yd from where we stood.
- Q8 likely yes: the two berths at Grom'gol, Orgrimmar and Undercity are 50-60
  yd apart (not tried in game).
- Q9: one three-stop line (11167). Auberdine has 4 paths on 3 berths, Menethil
  3 paths on 2: some old paths may be unused (295 against 11167). Not checked.
- Not in it: port names, and the Deeprun Tram.

Other addons (ForeverTransport, BoatTimers; read for method only, nothing
copied): no game signal either. They watch your position move while you don't,
from a list of docks, and count down from one seen departure on a fixed cycle,
shared between players by addon messages.

## Plan (still planning, 2026-12-20: nothing built)

Asked for by the user: departure and arrival cards, and a ride timer (the time
left until you dock, like the flight line, Visions/FlightLine.lua).

- Ride timer: from the second ride on a route (the first one times the
  crossing). It has to carry across the loading screen. Agreed: looks and acts
  like the flight line (same place choice, only at the start and end or on
  mouseover, same time formats).
- Dock countdown (agreed): "in 1:20" while it's away, "leaves in 1:00" while
  it's in, from one seen departure until the server restarts. Needs each
  route's loop time (not measured). Agreed: sits in the
  same place as the ride timer.
- Sharing (agreed): that sighting (route and departure time only) goes to
  guild and party, with its own switch. Older than the server restart: ignored;
  your own ride wins. Cinematic's first addon messages.
- Share switch (agreed): ONE switch on the General tab, "Share data with other
  Cinematic players", off by default; its tooltip says what is sent. Later
  sharing features get their own switch under it (and a What's new line). A
  line under the countdown setting points to it. No switch in Card Vision.
- Rows (agreed): Cards page, "Places and travel", after the flight rows: "Boat
  departure" (ride timer and dock countdown switches inside) and "Boat
  arrival". Zeppelins use the same two, with their own words. Forever only.
- To measure before building: is each route a fixed loop, and its time (one
  boat there and back twice); guild and party addon messages on Forever; a
  zeppelin ride. Deeprun Tram: not covered so far.

## Plan tree

- Which line: a table of dock positions (ours, from our own rides), Q2.
- Q4 yes -> card on the line's text (needs: speaker, how early: in run 1).
- Q4 no, Q5 yes -> card as the crew's plate appears (needs: plates on, how far: run 1).
- Both no, Q6 yes -> use that event.
- All no -> no arrival warning from the game. Left: a timetable learned from
  your own rides (transports loop; needs timings over several rides and a
  restart check), or cards only for boarding and arriving (Q3, Q7).
- Q3 yes -> "Sailing to ..." card on boarding, whatever Q4-Q6 say.

## Built (2026-12-20)
Visions/BoatRide.lua (+ DockData.lua), rows "Boat departure" / "Boat arrival" (off to start), General's Share data switch (off), timer and countdown on FlightLine.lua. Offline: Tools/offline/boatride.lua. In game: /cine debug boatcards (run 5): the built cards on a boat and a zeppelin. Still not testable alone: a sighting reaching another player, the schedule after a restart.

## Run 5 (q6269, boatcards)
Wasted by the test: Card Vision was off on the profile and the test never turned it on, so no card or line could show. What it did prove: path 11391 told from the Steamwheedle berth, departure exact, crossing saved (76 s). The dock wait had no way to give up, and boats and zeppelins shared one test. Fixed: "cards" set by the test and checked before boarding, the wait gives up after 20 s with what it saw, zeppelins are their own test (/cine debug zeppelincards).

## Run 6 (q579b, boatcards): 9 pass 0 fail, no errors
Departure card, arrival card and dock countdown seen in shots ("Steamwheedle Port leaves in 0:17" at Powderfuse, the boat noticed gone about 2 s after that). The ride timer passed its check but had faded before its shot: the flight line's 8 s start was nearly used up by the ~6 s it takes to notice a ship. Fixed (ns.BoatLate), not yet seen in game. Walking as it left: crossing not saved (by design) and the arrival card read 1:09 for a ~72 s crossing; it now shows the known crossing then. The Card Vision shot missed the two boat rows; the test now opens at them. Open: the fixed ride timer, the rows' look, zeppelins (zeppelincards), a sighting reaching another player, after a restart.

## Reevaluation before run 7
- Broke: nothing in the plan. Run 5 was the test's fault (Card Vision off); run 6 showed two faults in the build (ride timer's start used up before it's noticed; arrival time wrong when walking as it left).
- Unknown: (1) the ride timer visible at the start and again near the end, on screen; (2) the two rows' look on Card Vision; (3) the arrival card's time when you walk as it leaves; (4) zeppelins (their own test); (5) a sighting reaching another player, the schedule after a restart (not testable alone).
- Covers: the boat step with walking on deck covers 1 and 3, the menu step 2. 4 and 5 are not this run.

## Runs

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 4 | 2026-12-20 | boatprobe (q18aa): fast + aboard | 12 pass 0 fail, no errors. Aboard = your place moves 6+ yd/s faster than your own speed for 3 s (rule A): held walking the deck, first held 6.4 s after leaving, stayed off along the dock in a fast form (10 yd/s, longest 0.3 s) and off a 1.3 s fall. Rule B (over 25 yd/s) is worse: 25 s late, 4.8 s longest. The boat reached ~40 yd/s. Crossing 71.5 s, loading screen +34.3 s, 10 s long. UnitInVehicle, UnitHasVehicleUI, UnitControllingVehicle all false aboard; no area points; plates only after the loading screen | zeppelin, tram, other docks, a message reaching another player, phase after a restart. Guild roster zone never read ("not in the roster list" every time, cause not looked into; the plan does not rest on it) |
| 3 | 2026-12-20 | boatprobe (qadd0): loop with live counter | 6 pass 0 fail, no errors. Crossings 73.5/71.3/73.2/71.4 s, dock waits 62.9/63.3/63.4 s, loop 271.0 and 271.2 s (same as run 2 to within 0.3 s, so the loop is the same across rides). First run's 'busted' was the box with no progress | a message reaching another player; a zeppelin; the tram; phase after a server restart |
| 2 | 2026-12-20 | boatprobe (q1c67): messages + loop | Steamwheedle<->Powderfuse, 4 crossings: 73.3/71.5/73.5/71.7 s (+- 0.2 s same direction), dock waits 63.4/62.9/62.9 s, departures 135-136 s apart (server time 1797805130, 266, 401, 537), loop 271 s. GUILD addon message sent and came back; WHISPER to self does not echo. The user reported the loop step 'busted' (crossed 4 times): the run ended at the 4th arrival, but the box gave no progress | a message reaching another player; a zeppelin; the tram; why the user saw it as busted (box now says to stay through the 4th arrival) |
| 1 | 2026-12-20 | boatprobe (qed4f) | Q3-Q7 (one boat: Powderfuse Port to Steamwheedle Port; stayed at the dock 60+ s) | Q8 and zeppelins: one ride covers one boat |

## Run 2 findings (q1c67, 2026-12-20)
- A crossing is about 72 s and a dock wait about 63 s on this line (my '3 minutes' guess was wrong). Same direction repeats within 0.2 s; the two directions differ by ~2 s. Departures are 135-136 s apart, loop 271 s: a fixed loop, so one seen departure gives all the next ones.
- Loading screen 34-42 s after leaving, 8-14 s long; the console prints 'World transfer pending' and a new connection at it (no clock of the server).
- The two ends read: (1,-6935.7,-4946.2) Steamwheedle and (0,-8233.2,-5795.3) Powderfuse when stopped.
- Addon messages: GUILD goes out and returns to you on Forever; a whisper to yourself does not come back. PARTY untested (not grouped).
- The console shows no server uptime or restart time; none found in the rules or Blizzard's exported UI code.
- Not shown yet: whether the phase is tied to the server restart (needs two rides across a restart), zeppelins, the tram.

## Dock data (2026-12-20)
`python -I Tools/dock-data.py TaxiPath.<build>.csv TaxiPathNode.<build>.csv` writes `Visions/DockData.lua` (`ns.BOAT_DOCKS`, Forever only, not in the TOC yet: nothing reads it): 14 paths, 29 berths, 1.5 KB, positions and waits only. Steamwheedle (1,-6933,-4951) and Powderfuse (0,-8232,-5801) agree with where run 3 stood (-6932..-6936,-4941..-4952 and -8227..-8236,-5798..-5803). Path 303 (Feathermoon ferry) has three waits (30/60/30 s, first and last at the same berth); 436 has one berth; 295 and 11167 share the Menethil berth, 11167 adds a stop at (0,-1103,-555).
Completeness check (2026-12-20): of 327 paths in the table, exactly the 14 with a wait also carry node flag 2 and no other path does; 12 of the 14 have arrival/departure events (not 295 and 436). The other paths with no flight-master ends (9669, 10538, 10641, 11078, 11350, 11520, 11669, 12030) are single-map, short or very long flights with flag 0 and no wait (quest or story flights); 312 and 314 cross to map 30 (a battleground) with flag 0. So no berth is missing from the data. Lines read from the positions (by memory of the world, not the game): Booty Bay-Ratchet 241, Grom'gol-Orgrimmar 285, Menethil-Theramore 292, Rut'theran-Auberdine 293, Menethil-Auberdine 295, Grom'gol-Undercity 301, Orgrimmar-Undercity 302, Feathermoon ferry 303, Steamwheedle-Powderfuse 11391, Dalaran-Valanaar 11398, Stormwind-Auberdine 11616. Unplaced: 436 (one berth at (0,3133,-3434)), 11457 (to map 2991), 11167 (a Menethil-Auberdine line with a stop). Auberdine has 3 berths for 4 paths, as the plan said. Not in any table: the Deeprun Tram.

## Reevaluation before run 4
- Broke: "aboard = your place moves while GetUnitSpeed is 0" only holds standing still; walking on deck breaks it. The user's point: a transport is faster than a player on a mount, so speed alone may work. Run 3 settled the loop (271 s) and guild messages; the rest of the plan (Tools/boat-cards-plan.md) rests on an aboard rule that was never tested walking.
- Unknown: (1) does "place moves 6 yd/s faster than your own speed for 3 s" (rule A) or "place moves over 25 yd/s for 3 s" (rule B) hold while walking about on a moving deck, and how many seconds after leaving; (2) do both stay off a mount or travel form along the dock and off a fall; (3) UnitInVehicle, UnitHasVehicleUI, UnitControllingVehicle on a dock and aboard; (4) dropped: the user says boats have no tooltips; (5) the area points around a dock; (6) the guild roster zone for you mid-crossing; (7) facing changes aboard, and how many plates show aboard.
- Covers: steps fast (rules on a mount and a fall: 1, 2), aboard (1, 3, 5, 6, 7 on one crossing: still, walking, after the loading screen, with the time rule A and B first hold). It cannot cover: a zeppelin or the tram (one boat per run), a message reaching another player, the phase after a restart, other docks.

## Dock card (the user, 2026-12-20)
Asked for while run 7 (q29c7) was going: a Boat dock row (off by default), a
card as you come to a dock. The user read "Powderfuse Port · arrives in 0:20"
at Steamwheedle as the place they were: the countdown now says "Boat to X ·
here in / leaves in". Offline: boatride ALL PASS (it caught a dock card
popping right after the arrival card). Still to see in game: the dock card,
the new words, everything run 7 was for.

## Run 7 (qed92, boatcards): 15 pass 0 fail, no errors
All shots read. Seen: the share switch, the three rows, the dock card ("Boat
to Powderfuse Port / Riverglades · here in 0:51", once, not again after
landing), departure card, ride timer at the start and near the end, arrival
card (1:16, saved 76.1 s), countdown "Boat to Steamwheedle Port · leaves in
0:55". The dock card's time came from a sighting saved on an earlier ride and
the boat left within a few seconds of it. The user died on the way; cards and
line carried on. Not covered: walking as it leaves (departure was exact, so
they stood still). Open: that, zeppelins, a sighting reaching another player,
after a restart. To consider: "Riverglades · here in" can read as Riverglades.

## After run 7 (the user, 2026-12-20)
- Rows on for new installs and resets; a player from before keeps them off
  (boatCardsOnNewV1, share codes before 20261222, Auto-Hide UI off). Sharing
  stays off.
- "All the text is too much": the line by the bar is the time alone.
- The bar drains while the boat waits at the dock, fills while it comes.
- The ride timer stayed on screen after getting off (walking off kept the ride
  going): the line now ends when the crossing's time is up, the ride ends by
  the far berth unless something carries you, and no dock card or countdown
  until you're 300 yd away.
Offline: boatride ALL PASS, cardsondefault ALL PASS. upgrade-check: boat rows
stay off for players from before; NEW ON lines and UPDATE boatCardsOnNewV1
need the user's OK in upgrade-declared.txt at commit.

## Run 9 (qda68, forever, 2026-12-20)
13 pass, 0 fail, 0 errors, 7 screenshots read. Rounded times (dock card "here in
1 min", line "1 min" and "<1 min"), no line or countdown after stepping off.
The ship was away at the dock, so the draining bar was not seen in game
(offline only). Run 8 (q6380) was cut off by a /reload.

After run 9 (the user): no time on arrival cards, boat or flight ("once you
land you stop tracking the flight"). Flight times are rounded like the boats'
("<1 min"). Both after the run: not seen in game.

## Reevaluation before run 10
- Broke: nothing in the plan. Runs 7 to 9 were the user's changes to the built cards, and run 8 was cut off by a /reload.
- Unknown: (1) is a zeppelin noticed as a ride; (2) is its line told at a tower, where two lines' berths are 51 to 60 yd apart (DockData.lua: Orgrimmar, Undercity, Grom'gol); (3) is the platform within 60 yd of the berth, so the dock card shows; (4) departure and arrival cards through its loading screen; (5) no crossing time is known for any zeppelin, so ride timer and countdown need both legs first: proven on the boat (runs 7 and 9), the same code, not asked again here; (6) a sighting reaching another player, the schedule after a restart (not testable alone); (7) the draining bar in game (offline only).
- Covers: /cine debug zeppelincards, one ride, covers 1 to 4, and logs the yards to each berth at the dock and at boarding, so a NO on 2 or 3 can be fixed from this log. It covers one line of three. Not 5 to 7.

## Run 10 (q8dca, forever, 2026-12-20): zeppelin, Orgrimmar to Undercity
8 pass, 1 fail, 2 skip, 0 errors, 4 screenshots read.
- A zeppelin is noticed, told from 302/1 (boarding spot 5 yd from the berth,
  285/2 52 yd), departure "Flying to Undercity", arrival card, crossing 131 s.
- Dock card WRONG: between the docks (285/2 30 yd, 302/1 37 yd) it said
  Grom'gol; the zeppelin boarded was Undercity's.
- FAIL "no dock card again after landing (2)": most likely not after landing
  but the second card from walking to the other dock (the test counts all dock
  cards and does not log when the second came).
- Arrival card named "Tirisfal Glades" (no subzone there), departure
  "Undercity": use our port name when the game gives no subzone.
- Proposed, waiting for the user: one dock card per tower naming both
  destinations; countdown only when clearly at one dock.

Built after run 10 (the user: "Build it"): at a tower (two lines' berths within
100 yd) one card names both; 10 s on, with times for both, the two docks' cards
take turns (two rounds); 2 s within 15 yd of a berth shows that dock's card and
allows the countdown. Arrival without a subzone uses our port name. Offline:
boatride. In game: /cine debug zeppelindocks (on foot): are the boarding spots
within 15 yd of the berths? One is known (302/1, 5 yd). Turns not in game: no
loop is known for any zeppelin yet.

## Run 11 (q000a, forever, 2026-12-20): Orgrimmar tower on foot
3 pass, 0 fail, 0 errors. Coming up: "Zeppelins to Grom'gol · Undercity". Stood
at 302/1 (10 yd): "Undercity ... here in 4 min". At 285/2 (11 yd): "Grom'gol".
So 15 yd works at Orgrimmar, with 4-5 yd to spare. Grom'gol and Undercity
towers not measured.

After run 11 (built, offline only): off a ride, the tower's other dock shows its
card and countdown (the dock landed at stays quiet). A new last step in
zeppelincards checks it in game.

## Run 12 (q8225, forever, 2026-12-20): zeppelin, Orgrimmar to Grom'gol
9 pass, 0 fail, 3 skip, 0 errors, 4 screenshots read. Departure, line told
(285/2 6 yd), arrival "Grom'gol Base Camp", nothing after stepping off. The
other-dock step was NOT answered: the user stood 16 yd from the dock they landed
at (285/1, quiet by design), 46-48 yd from the Undercity one (301/1), then
skipped and reported "this test needs to start in UC" (meaning asked). The
prompt did not say which dock or where it is.

## The user's route maps (2026-12-20, after run 12)
The user: at Grom'gol the Undercity zeppelin has its own spot. Their maps show
Menethil -> Southshore -> Auberdine -> Menethil (path 11167), so LINES names
11167 and no longer 295 (Q9; from the map, not seen in game). Every boat and
zeppelin on the maps is in DockData; the tram is not. 11398 (Dalaran City -
Zephras Isle) and 11457 (Mulgore - Zephras Isle): the user says they're called
airships (not seen in game), so both are kind "airship" ("Airship to").

## Reevaluation before run 13
- Broke: run 12's walk step said "the other zeppelin's spot" without saying which or where, so it was skipped.
- Unknown: (1) does the other dock show its card after a ride; (2) do the turn-taking tower cards show (needs both loops known); (3) Southshore on the three-stop boat (a boat ride, not this run); (4) the draining bar in game.
- Covers: zeppelincards covers 1, the step now naming the zeppelin to walk to. Not 2 to 4.

## Run 13 (qc211, forever, 2026-12-20): zeppelin, Orgrimmar to Undercity
13 pass, 0 fail, 1 skip (no countdown: dock not seen yet), 0 errors, 7
screenshots read. After landing, walked to 301/2 (5 yd): "Zeppelin to /
Grom'gol / Stranglethorn Vale". Q: the other dock shows its card after a ride:
YES. Seen: a port name learned on arrival ("Grom'gol Base Camp", tower card)
beats our LINES name and has no zone line, so the same place reads two ways.
Still unseen in game: turn-taking cards, draining bar, Southshore, airships.
