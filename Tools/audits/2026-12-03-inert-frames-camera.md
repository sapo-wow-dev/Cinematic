# Frames and cameras: on but unchanged costs nothing (fix card)
Fix: with nothing picked that could fade a frame or start a camera, the frames' pass, scan and wake events, the camera director, the seat and quest-click watches, the cooldown numbers loop, the notch refit and the detached-parts hook kept working for nothing
Found by: audit 2026-12-03 (Tools/inert-plan.md, the user: "on but unchanged = no effect on performance")
Code: Frames.lua: ns.FramesPassWanted, ns.AnyRowFades, ns.FramesWakeEvents, ns.FadedEntryCount, ns.HoverProbe, SyncSwitches, cooldown numbers' Update/Wanted; Core.lua: the update tick's frame scan and frames pass; Camera/Director.lua: ns.AnyCameraWanted, ns.SyncDirector, ns.SetDirectorRunning, ns.DirectorRunning, ns.WakeDirector, ns.DirectorSettingsChanged, ns.DirectorStartedByHand, ns.DirectorNoteEmote, Decide; Camera/Camera.lua: ns.HookCameraInput (tooltip OnShow, seat watcher), the emote setters (cast, fishing, seat, emote, sit key); Camera/QuestCam.lua: passWatcher, clickWatcher, SyncClickWatches; Effects.lua: ns.notchWatch; FadeDetached.lua: OnIgnore, ns.SyncDetached
Clients: both
Base: da04082d2e661a91826bcf074e175c91050040a9

## Before / after
- Before: every row of the HUD set to Always (nothing fades), the frames' pass still ran 2-8 times a second, the scan every 5 s, 29 wake events heard. Enable Cameras off, the director still looked every frame and decided 4-30 times a second on 20 events. Each right-click made a table, each tooltip a closure; every CVar written (20 a second in a camera script) refit the world covers; every SetIgnoreParentAlpha in the game read the call stack; the cooldown numbers loop went over every icon twice a second with every row "untouched".
- After: the same screens, nothing faded or moved differently. With no row able to fade a frame, every frame is let go once (its own alpha back, as with the HUD's switch off) and the pass, scan and wake events rest till something could fade one (a row changed, Ultra immersive, dead, a frame's key, a hidden unit frame part, a profile preview). Enable Cameras off, or on with nothing under it picked (every trigger's rows ticked off or with no camera, music or CineMode; Shoulder Cam, login zoom and Skyriding Cam off): the director sleeps (one last decision first, the standing-still timer then afresh), hearing only dying and coming back; it wakes for a camera started by hand (key, wheel, Test button, a script played) or an emote (sitting, a seat), and sleeps again once that's over. The quest click watches are unregistered with neither the Scenes page nor Quest talk on. The seat watch stays (a seat sits you down for the campfire card and the rules' "sitting", cameras or not). The covers refit only for a scale or notch CVar with one shown. The stack is read only while a frame of ours can be faded. The numbers loop runs only with a row not "untouched". The probe returns at once with nothing faded.

## Who relies on the old behavior
- Players: the fresh install (HUD off till a profile) and every built-in profile have fading rows: they keep the pass as before. Only a player with every row Always (or Enable Cameras off) gets the rest.
- Other features: ns.IsSitting (Campfire card, the rules' "sitting") is kept by the scene's bookkeeping (moving or turning ends an emote): the director stays awake while an emote is on, so it ends as before. ns.scene.dead (the frames' pass) is decided on PLAYER_DEAD/ALIVE/UNGHOST while asleep. ns.DirectorRunning (ActiveEvent, PerDecision, the script watcher) now says false while asleep, so they work it out per frame as with the director off (their designed fallback). ns.activeCam, the music's ns.CameraMode and ns.stillSince read no scene with cameras off (each is nil/unused there: CameraOffBesidesRows, TriggerRowNow). The Cooldown Manager page's ring/stacks tab switches are still synced while the frames rest (ns.FramesPassWanted asks SyncSwitches on each settings change).
- Other addons: frames let go while resting get their own alpha back (as page off); a part another addon detaches while resting is "not ours" with no name read.
- Tests that encode it: perfgatesmatrix, quietloopsmatrix, loopsoff, cameraloopsmatrix, idletick, fightsfades, combatshownhold, scriptwatchermatrix, hovermatrix, detachedreleasematrix, gryphons, notchgap (run as they are: see the session report).

## States (the matrix)
The rows (a fading profile / every row Always with the Swing timer's fades off), CineMode on/off, Ultra immersive on/off; Enable Cameras on / on with nothing picked / on with one trigger (Flight) / off; nothing picked with a camera started by hand / ended; Quest talk (with Quest Vision) on/off; the Cooldown Manager page on/off and its numbers untouched/game; a CVar written (uiScale / a camera speed) with a cover shown/hidden; the frames resting or awake. Each split into what's seen (never changes) and what it costs.
Test: Tools/offline/inertframesmatrix.lua forever
Test: Tools/offline/inertframesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| frames-cost | rows=always cine=on immersive=off | pass=yes held=yes woken=yes probe=walked | pass=no held=no woken=no probe=skipped |
| frames-cost | rows=always cine=off immersive=off | pass=yes held=yes woken=yes probe=walked | pass=no held=no woken=no probe=skipped |
| frames-cost | rows=fading cine=off immersive=off | pass=yes held=yes woken=yes probe=walked | pass=yes held=yes woken=yes probe=skipped |
| director | cameras=off what=cost | loop=on events=on dead=on | loop=off events=off dead=on |
| director | cameras=none what=cost | loop=on events=on dead=on | loop=off events=off dead=on |
| director-hand | hand=none | loop=on events=on dead=on | loop=off events=off dead=on |
| director-hand | hand=ended | loop=on events=on dead=on | loop=off events=off dead=on |
| cooldown-numbers | page=on numbers=untouched | looked | idle |
| world-click | cameras=off questTalk=off | seat=noted quest=noted | seat=noted quest=idle |
| notch-refit | cvar=cameraYawMoveSpeed what=cost | refit | idle |
| notch-refit | cvar=uiScale cover=hidden what=cost | refit | idle |
| detached-hook | frames=resting | stack read | skipped |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: who could notice is only a player with every HUD row Always, or Enable Cameras off. Pinned: every frames-seen cell (faded or up) is unchanged in CineMode and out, with Ultra immersive; the director's camera stays nil; covers shown after a CVar are fitted.
Not proven offline (in-game run): the hand-start hooks (Cinematic_StartCam, ns.CameraTestStart, ns.PlayCameraScript: the stand-in's hooksecurefunc does nothing; the matrix wakes it with ns.WakeDirector), an emote waking it and moving ending it, a ground fly-by with nothing picked; the Core tick's rest and wake (the matrix runs ns.FramesPassWanted and the pass itself, not the tick); the scan pausing; the death fade waking it (ns.scene.dead); a frame's key (Keybinds page) waking it; a part our own code detaches while resting then faded later (counted "not ours"); the notch CVar's real name on a Mac (filtered by "scale"/"notch" in the name, plus NOTCHED_DISPLAY_MODE_CHANGED); hover holds noted by the next timed pass rather than the probe (up to 0.5 s later) with nothing faded.
