# Flight time estimate: test ledger
Goal: every route's flight time known before the first flight, from an estimate fitted on our own measured times (never another addon's table, see memory no-unlicensed-data).
Code: Dev/FlightNodesTest.lua (the dump), Tools/offline/flightnodes.lua (offline check of the test). The fit and the shipped table are not built yet.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the game give a flight time? | forever | NO: no API, TaxiFrame and FlightMap never read one | game source, 2026-12-18 |
| Q2 | Do C_TaxiMap.GetAllTaxiNodes positions turn into world yards (GetWorldPosFromMapPos) on the flight map's id (GetTaxiMapID)? | forever | YES: 18 of 18, taxi map 1463 (Eastern Kingdoms) | q1a70 |
| Q3 | Are the new API's node names the same text as TaxiNodeName (a saved route is keyed by it)? | forever | YES: 18 agree, 0 differ | q1a70 |
| Q4 | Does GetNumRoutes / TaxiGetNodeSlot list the hops of every route from the current node? | forever | NO: REACHABLE ones yes (1 to 2 hops), 9 of 17 DISTANT ones 0 hops, among them flown routes (Menethil 342.8 s, Farholde Keep 244.4 s) | q1a70 |
| Q5 | Can nodes on a continent be read from any flight master of it (all nodes, not only the ones from here)? | forever | YES from one master: all 18 nodes incl. unreachable. Another master of the same continent: not tested | q1a70 |
| Q6 | Is the same read there on a second continent (second taxi map id)? | forever | open: needs its own run at a Kalimdor flight master (the user asked for one continent per test) | run 2 |
| Q7 | How well does straight-line yards over one speed predict a route's time? | forever | on 31 Eastern Kingdoms routes: speed 22.7 yd/s (median), error median 9%, 75th 23%, worst 57%. Five pairs differ 22 to 34% by direction (Darkshire > Stormwind 87.8 s, Stormwind > Darkshire 116.6 s, one hop each way): cause not known | offline fit on q1a70's nodes and the 42 measured routes |

| Q8 | Why does a route take 22 to 34% longer one way? | forever | A LONGER PATH at the same speed. Stormwind to Darkshire flown and traced (q9435): path 3486 yd against 2423 straight (1.44), cruise 30.5 yd/s (GetUnitSpeed 30.3), 0.0 s below 3 yd/s at both ends, 116.3 s traced against 117.2 s by our marks. Back, 87.8 s at 30.3 yd/s is about 2660 yd (1.10): inferred, that direction not traced. Why the two ways' paths differ: not known | q9435 |

| Q9 | Is the estimate built (straight hop yards x 1.27 / 30.3, Forever only, nothing saved, cards show only timed flights) and does it run in game: made at the pick, drives the time left, error against our timed routes? | forever | built; offline: flightestimate 29 pass, flightestimatetest 11 pass. In game: open | run 3 (flightestimate) |
| Q10 | Do the game's own path tables give the time? (user, 2026-12-20; TaxiPath + TaxiPathNode from wago.tools, Blizzard's data) | forever | YES: 39 of 42 timed routes within 2% (29 direct: median 0.4%, worst 1.2%; multi-hop with the corner through a stop cut at 150 yd, picked on these flights). The 3 misses are multi-hop where the stops were guessed as the shortest chain | offline, flightlengths.lua |
| Q11 | Are the hops the map lists for a multi-hop route the ones flown, so the card's time holds? | forever | hops YES (Lakeshire>Ironforge via Stormwind, 357.2 s flown); the table said 325.1 (-9%): the corner cut was wrong, not the hops. Rule changed to cut only the retraced stretch: 42 of 43 within 3%, this flight +1% (offline). The card: YES (q91f3, shot: "Westfall · about 5 min" on Ironforge>Sentinel Hill, estimate 279.4, flew 273.8, +2%; a route the rule was tuned on, so an untuned multi-hop route is still unchecked) | qec69, q91f3, flightlengths |

## Plan tree
DECIDED 2026-12-18 (user): a fixed path factor, 1.27, speed 30.3 yd/s; a route with no hops listed has no estimate; learned times win. Built in Camera.lua (ns.EstimateFlightSeconds, ns.NoteFlightEstimate, KnownFlightTime). Estimate error is in-sample (the 25 routes the factor came from): median 12%, worst 22%; Kalimdor and other masters not measured.
Old plan: Q2 yes and Q4 yes -> fit speed and a path factor offline on the measured routes (42 on Forever), report the error per route; ship only if close. Q2 no -> try the taxi map spots (TaxiNodePosition) as the distance. Q3 no -> key the shipped table by node id and join by slot. Q4 no for far routes -> assume one hop where the log lacks hops, the fit's outliers show the multi-hop ones.
Measured routes from other flight masters than the one stood at have no hops in the log: the fit treats them as direct and flags outliers.

2026-12-20 (user: "build it, with about N min on the card"): Camera/FlightData.lua (Tools/flight-data.py) replaces the 1.27 factor wherever every hop has a path length; the departure card says that time (ns.FlightCardTime), the flight line still only a timed one; the straight line stays as the camera's fallback.
Q11 yes -> done. Q11 no -> the log has the hops, the estimate and the time: fit which chain was flown offline.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-18 | flightnodes (q1a70) | Q2 Q3 Q4 Q5 | Q6: step 2 (another continent) was reported by the user as a trip in one test: split, one continent per run. Q4's FAIL was my test's expectation (hops for every route), not the game |
| 2 | 2026-12-18 | flighttrace | Q8 | (one flight, Stormwind to Darkshire, the slow direction: 116.6 s against 87.8 s back). Its four possible answers: path/straight well over 1 = longer path; cruise well under the other flights' 20 to 24 yd/s = speed; below 3 yd/s for seconds at an end = waiting; elapsed against the position's own start and stop = our marks. A second flight the other way is NOT asked: one trace decides which of the four it is. |
| 2 | 2026-12-18 | flighttrace (q9435) | Q8 | nothing. Test bug: it read Cinematic's route and start at takeoff, before the tick set them (route nil in its lines): fix by reading them a second after takeoff |
| 3 | 2026-12-18 | flightestimate (q2cdd) | Q9 | 7 pass, 0 fail, 0 errors. Taxi map read at Darkshire (a different master than Stormwind): 7 estimates, 3 compared (+16%, +4%, +2%). Flew Darkshire to Lakeshire on the estimate alone: made at the pick (61.0 s), time left 58.4 matched, no estimate on the card, landed 60.5 s (+1%), time saved. Open: Kalimdor (Q6); accuracy only on 3 routes at one master; Frequent Flier |
| 5 | 2026-12-20 | flightestimate full (qec69) | Q11 hops | the card: the test turned CineMode off, where no card shows (test bug, fixed: it flies with CineMode on and logs every route's stops) |
| 6 | 2026-12-20 | flightestimate full (q91f3) | Q11 | 10 pass, 0 fail, 0 errors, at Ironforge. 4 routes compared: median 0%, worst 2%. Card seen. Left: an untuned multi-hop route, Horde, Frequent Flier |

## Reevaluation before run 4
- Broke: nothing in the plan. Run 1 asked for two continents in one test and the user split it: one continent per run, so Kalimdor was always going to be its own run.
- Unknown: Q6 only: do Kalimdor nodes read in world yards the same way (map id, hops listed, names), so the Eastern Kingdoms path factor 1.27 can be checked there. Not asked here: Frequent Flier, Retail, Classic Era (the estimate is Forever only).
- Covers: the flightnodes step dumps every node of the Kalimdor map with world yards, routes with hops and our measured times (if any); the fit script then gives the factor on Kalimdor routes. It cannot say whether another continent's factor differs until fitted offline.
| 4 | 2026-12-18 | flightnodes (q8d06) | Q6 | 7 pass, 0 fail, 0 errors, at Auberdine (Kalimdor, taxi map 1464): 19 nodes, all with world yards (continent 1), names agree 19/19, 9 of 18 routes list no hops (most DISTANT), 2 of ours measured. Same reads as Eastern Kingdoms. Not known: the factor beyond 2 routes |
