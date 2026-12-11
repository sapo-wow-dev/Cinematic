# PRD Keep up at login (prdlogin)

Report (user, 2026-12-11, WoW Forever, warlock): right after a login, out of
combat, the PRD's mana bar stayed up in CineMode. Its rows: In combat Always,
In Calm Timer < 100%, Out of combat Off (unlinked), Fade to Off, Wait at pull on.

## Questions
1. At login, is the Calm Timer window open (ns.AfterFightCause not nil)? Which cause?
   - "resurrect": PLAYER_ALIVE (or UNGHOST) fired at login while alive, so
     resurrectRecovering stays on till health AND mana are full (Frames.lua ~6970).
   - "health" / "fall" / "lifetap": a stamp from the vitals watcher at login.
   - nil: the Calm Timer isn't it; the reasons per frame say what is.
2. Does a /reload do the same as a fresh login? (setup step's "load 0 back" is the /reload.)

## Plan tree
- cause resurrect -> PLAYER_ALIVE counts only after a death seen this session
  (PLAYER_DEAD, or dead/ghost at login); test: the same run's trace + an offline check.
- cause health/fall/lifetap -> which event stamped it, from the trace; fix that stamp at login.
- nil but kept up -> the reasons lines name the rule; fix from there.

## Runs
- q4a39 (2026-12-11, Forever, level 14 warlock, Ironforge): FAIL, reproduced. Fresh login:
  PLAYER_LOGIN, PLAYER_ENTERING_WORLD(true,false), PLAYER_ALIVE at +0.0, alive -> cause "resurrect";
  CinematicPersonalResource and CinematicPersonalPower kept up (In Calm Timer < 100%) through +30 s.
  +1.5 s UNIT_HEALTH (max 648 -> 828) stamped "fall" too. Three /reloads: no PLAYER_ALIVE, cause nil,
  bars faded by +3 s. Answers Q1 (resurrect, plus a fall stamp) and Q2 (reload doesn't do it).
  Rule forever.events.player-alive-at-login.
  Fix: resurrect only after a death seen (PLAYER_DEAD or dead at PLAYER_ENTERING_WORLD); no fall stamp on a
  UNIT_HEALTH whose max changed (or the first after a load). Offline: Tools/offline/loginresurrect.lua.
- q492d (2026-12-11, same place, with the fix): fresh login still fires PLAYER_ALIVE at +0.0 (alive), now
  calm cause nil throughout; UNIT_HEALTH at +1.8 (max 648 -> 828) stamped nothing; no PRD frame kept up;
  CineMode on: all three PRD frames alpha 0, shot WoWScrnShot_121126_125619 shows no bar. Fixed.
  Its second verdict FAILed on a test bug (Cause() returns text, compared with nil): fixed in the test.

## Open (in game only): the camera moment "You come back to life" (card 2026-12-11-alive-moment-login.md)
Camera/CustomTriggers.lua now counts the moment only after a death seen (PLAYER_DEAD, or dead/ghost at
PLAYER_ENTERING_WORLD), as Frames.lua's resurrect watcher does. Offline: Tools/offline/alivemomentmatrix.lua.
- Q3 (open): a login or /reload as a ghost: does UnitIsDeadOrGhost read true at PLAYER_ENTERING_WORLD (both
  clients)? Both this and Frames.lua rely on it; never tested.
- Q4 (open): does PLAYER_UNGHOST ever come without a death (a login as a ghost before PLAYER_ENTERING_WORLD)?
