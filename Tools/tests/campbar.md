# Camp Benefits bar flashing: test ledger
Goal: the bar fills while you sit by a fire and shows once, not in and out (B105).
Code: QoL/Campfire.lua, Visions/SleepingBag.lua, Visions/Cards.lua; test Dev/CampBarTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Seated by a Welcoming Campfire, does Camp Benefits' end move later again and again? How often? | forever | open | run 1 step 3 |
| Q2 | How many times does the bar fade in while seated, and what is true at each (wanted, put away for a card, resting, cards up)? | forever | open | run 1 step 3 |
| Q3 | Offline: a renewal every 10 s reopens the bar each time | - | yes | camptimer probe 2026-12-20 |
| Q5 | B105 back on v2.1.72: seated the player's way (sit key or /sit, mouse turning), does ns.IsResting flip false within 3 s of Camp Benefits arriving, and which call or facing change clears it? | forever | NOT reproduced on the dev character (run 6): 0 flips in 190 s; cause on the player's side still unknown | player log 2026-12-24; run 6 (q23cf) |
| Q6 | An addon's auto /thank 3 s after Camp Benefits comes (the player's idea): does Camera.lua's OnEmote then make IsResting false while seated, and does the card (does the game keep you seated: not asked, it needs a 60 s renewal; run is ~85 s) close and reopen (CAMP_BENEFITS_DONE then CAMP_BENEFITS again)? | forever | YES (run 7): DoEmote THANK 3 s after the gain -> IsResting false 0.2 s later, CAMP_BENEFITS_DONE 0.4 s after that. Whether the game keeps the character seated: not known | player idea 2026-12-24; run 7 (q9c7a) |
| Q7 | The user stayed seated after a /thank and kept the Welcoming Campfire buff (screenshot, 58 s left). Does that buff (1289723) stay near 60 s while seated, also after a /thank, and run down once you stand? Then it can say 'still seated' within seconds | forever | ANSWERED (run q1e40): the buff is spell 1229739 (not 1289723). It is NOT renewed within a minute: it counts down from 60 (instance 71), through a /thank, and is gone within 0.3 s of standing (jump). So it is on only while seated at the fire, and the game keeps you seated after /thank | user 2026-12-24; run q1e40 |
| Q8 | B303: /sit with the cursor never on the fire: does the Welcoming Campfire buff alone start the bar, once, nearly full as Camp Benefits comes? | forever | YES, started by the buff alone and once; nearly full as it comes: not seen, neither buff came (offline yes: camptimer.lua cases 10-16) | run q23c3 |

## Plan tree
- Q8 no buff signal -> read the UNIT_AURA log lines (CAMPFIRE_SEATED); bar early or late -> the buff's logged end gives the offset.
- Renewals move the end and the bar reopens with each: fire CAMP_BENEFITS once per sit (Campfire.lua).
- Fades with "put away true" or a card up: the card row is the cause; fix the line's place in the row.
- Fades with "resting false" or "since" restarting: the resting read flickers; fix the timer's restart.
- One fade only in 200 s: not reproduced; ask the reporter for /cine log and their version.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-20 | qceb9 | No buff came: one fade in at 9 s, gone at 100 s (the 90 s give-up), no flashing, no errors | Q1, Q2 with the buff: the user says it only comes with no rested XP; the test did not check that (now it stops at setup) |
| 2 | 2026-12-20 | q1c40 | GetXPExhaustion() reads on Forever (11698); no debuff with rested XP. Stopped at setup as meant | Q1, Q2, Q4: needs a character with no rested XP |
| 3 | 2026-12-20 | qa4a7 (campdebuff) | Level 1, no rested XP: Camp Benefits at 60 s, with the debuff Boosted Rest (1229451, 3600 s); rested XP then 20 | Q4 half: whether a sit with Boosted Rest on (and rested XP there) gives it again. Q1: end times were not logged after arrival |

## Run 4 (q0e34, campbar, 2026-12-20): 6 pass, 1 skip, no errors
- No rested XP at the start. At 60 s: Boosted Rest and rested XP 20, NO Camp Benefits.
  The bar filled to 98%, waited, went at 90 s (one fade in).
- Second sit, Boosted Rest on: nothing in 75 s; the bar came and filled again (one fade in).
- Q4: rested XP isn't what stops Camp Benefits here (none at the start, still none came).
  Why it came in run 3 and not here: unknown.
- Once a sit: not proven in game (no grant or renewal to ignore); camptimer.lua pins it.
- Open: a sit that gives only Boosted Rest, or nothing, still shows the Camp Benefits bar.

## Run 5 (q304e, campbar, 2026-12-20): 6 pass, 2 skipped by the user
- Q1 YES: seated, Camp Benefits renews every 60 s (+60.1, +60.0 s, same instance). This is
  the bug's cause, seen in game.
- Once a sit PROVEN in game: came at 60 s, then 2 renewals: the bar once, one signal.
- With Boosted Rest on, a sit shows no bar (+487.9 s; the addon's log 11:06:03).
- Not seen: the bar filling on Boosted Rest ALONE (Camp Benefits came the same moment).
  It can't be forced; camptimer.lua pins it.
- "card doesnt show" / "seems broken": step 4 waited on the fire's card, which comes once a
  minute (shown 11:02:19, the next hovers were inside it). Steps 4-5 cut; 100 s now.

## Changed after run 4 (2026-12-20, the user's OK)
- The bar fills and goes as Boosted Rest arrives, as with Camp Benefits; with Boosted Rest
  already on, a sit starts no bar (SleepingBag.lua). camptimer.lua cases 6-8 (3 failed
  before). Not yet seen in game.

## Reevaluation before run 4
- Broke: "the buff only comes with no rested XP" was taken as fact and made campbar stop
  early; run 3 (campdebuff) then could not tell a renewal (no end times after arrival),
  never put the bar on screen, and 90 s held one grant at most.
- Unknown: Q1 does the game renew it while you sit, how often; Q4 does a sit with
  Boosted Rest and rested XP give it again; does the fixed bar come once a sit; does the
  next sit bring it back.
- Covers: one campbar run (campdebuff folded in and removed). Steps 2-3 (200 s seated:
  ends, rested XP, Boosted Rest, bar, signals) answer Q1, Q4 and once a sit; steps 4-5
  the next sit. If the buff never renews, once a sit stays unproven in game (SKIP) and
  rests on camptimer.lua.
- Offline: passed with the buff on or not, no renewals, a stand mid-watch, already sitting,
  and fails on a bar that comes twice.

## Fixed 2026-12-20 (8b2d5fa1)
- Once a sit: the bar closes after its 5 s full and ignores renewals (SleepingBag.lua);
  CAMP_BENEFITS not signaled again till up or moving (Campfire.lua). The fading line no longer
  redraws as "Well-Rested 0/3". Pinned by Tools/offline/camptimer.lua cases 3-5 (failed before).
- The queued run now confirms it in game, and still answers Q1 and Q4.

## Found by run 1
- The user's report, not yet probed: Camp Benefits is only given with no rested XP. If so, the timer
  fills, waits at 98% and goes at 90 s for anyone with rested XP, a buff that never comes.
- Q4 (open): is that true, and does GetXPExhaustion() say it?

## Run 6 (q23cf, campbar setup probe-sit probe-watch, 2026-12-24): 4 pass, no errors of ours
- Sat with the sit key or /sit, turned the camera, CineMode on. Camp Benefits came at +62.9 s, renewed at +127.9 s (+65 s).
- IsResting never flipped (0 flips in 190 s); no emote, jump or sit-key call logged. CAMP_BENEFITS once; DONE once at +182.9 s (the two-minute cap, not a stand-up).
- So the player's 2-3 s DONE 'stood up' is not made by sitting this way here. Still open: what differs in their game (another addon's emote call, facing change, how they sit). Next: a one-line log at CAMP_BENEFITS_DONE in the player copy (last emote, facing, moving), needs the user's OK.

## Run 7 (q9c7a, campbar setup probe-sit thank-watch, 2026-12-24): 3 pass
- Camp Benefits already on (3594 s left): the renewal at +71.5 s moved its end +81 s and fired CAMP_BENEFITS.
- /thank (DoEmote THANK, none) at +74.7 s: OnEmote cleared emoteEvent, IsResting false at +74.9 s, DONE at +75.1 s. Same 2-3 s shape as the player's log (B105).
- Not answered: does the game keep you seated after /thank (needs a 60 s renewal, or eyes on the character). Fix idea: don't clear the sit on an emote that doesn't stand you; needs that answer.

## Run q1e40 (campbar setup probe-sit campaura, 2026-12-24)
- Welcoming Campfire buff = 1229739 (dur 60). Seated: 59.7 -> 39.9 s over 20 s, same instance, through the /thank (IsResting false from 16.9 s). Jump: instance gone at once.
- So the buff is a true 'seated at the fire' read, and the game does NOT stand you on /thank. The test's verdict 'near 60 (renewed)' was a wrong assumption of mine (it is not refreshed inside a minute).
- Open: is it present across the minute boundary (when Camp Benefits arrives and it cycles)? Dec run q304e saw it on after 300 s seated, so it comes back; the gap, if any, is unmeasured.

## Reevaluation before run 7
- Broke: I took the December spell ID (1289723) for the Welcoming Campfire buff and the buff as renewed inside a minute: it is 1229739 today and counts down from 60 (runs qbd59, qa135 read 'off' for that reason; q7d01's dump found it; q1e40 measured it). Also a stand check on IsResting after the /thank had made it false.
- Unknown: is the buff on at the moment Camp Benefits arrives (the minute boundary), and does the built fix keep the card up through a /thank with no second CAMP_BENEFITS.
- Covers: one thank-watch run (sit, /thank 3 s after the gain, 20 s on), now with verdicts for DONE 0 and CAMP_BENEFITS at most 1 and a log of the buff turning on/off. Offline camptimer case 9 pins the logic and fails without the buff read.

## Run qbf96 (campbar setup probe-sit thank-watch, 2026-12-24): 5 pass, the fix holds
- Welcoming Campfire buff: on 4 s after sitting, off at the minute as Camp Benefits arrives (SeatedAtCampfire still true: the 8 s grace), back 4.9 s later.
- /thank 3 s after the gain: IsResting false (the bug), CAMP_BENEFITS_DONE 0, CAMP_BENEFITS 1. Run qbe96 (buff read without the grace) had failed with DONE 1.
- Offline camptimer case 9 pins it (gap at the minute, early stand closes at once).

## Back on v2.1.73 (player log 2026-12-24): a third cause, Offhand's two monitors
- "Doesn't fade, just pops up, then disappears", within seconds of sitting: before any buff, so not the /thank cause.
- The line sat at UIParent's top. With Offhand spanning two monitors and the game's one lower, that is off the game screen: Offhand's rescue (Core/SeamRedirect.lua, every 2 s) centers it on the game screen, our Place (every 0.5 s) takes it out again.
- Reproduced offline: 10 pops in 20 s with the game monitor lower, none with the tops level.
- Fix: the line goes by ns.GameScreen / ns.CoverSize (SleepingBag.lua). Pinned by Tools/offline/offhandscreen.lua (8 checks failed before).
- Open: the player's monitor heights (asked in the reply); not seen in game with the real Offhand.

## B303 (Discord 2026-12-28): /sit without hovering the fire, no bar
- Cause: the watch started only on CAMPFIRE_REST (the cursor on the fire while standing), never sent once seated. Every
  earlier run hovered the fire, so none saw it. Reproduced offline.
- Fix: the Welcoming Campfire buff arriving (CAMPFIRE_SEATED, Campfire.lua) starts it too, from the buff's own minute.
- Known already, not asked again: the buff is on 1-4 s after sitting, gone within 0.3 s of standing (q1e40).
- Run q23c3 (campbar setup nohover, 2026-12-29): 4 pass, 1 skip, no errors. CAMPFIRE_REST 0; the buff came 6.2 s after /sit,
  the bar 1 s later, one fade in; the shot shows it about 30% full 18 s on. The buff's return at the minute (signal
  number 2) did not bring a second bar.
- Not seen in game: the bar filling as Camp Benefits comes after a no-hover sit (6750 rested XP, no grant in 81 s). It
  goes by the buff's own end, which run qbf96 saw fall as Camp Benefits arrives.
