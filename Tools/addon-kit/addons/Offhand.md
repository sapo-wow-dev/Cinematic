# Offhand (Dual-Screen and Multi-Monitor UI)

Version read: 2.1.5 (release beta.51) (_retail_ only here; other clients have tocs), latest addon release as of 2026-12-16 (GitHub N4UX-GIT/Offhand-DualMonitor v2.1.5-beta.51; v2.1.9-beta.8 is its Companion app), 2026-12-16 (code read, not yet proven by a run).

## What it is
Lets a player span the WoW window across two monitors: the game stays on the "Mainhand" screen, maps, bags, chat and other panels go to the "Offhand" workspace screen. A separate Companion app (or FancyZones / manual) makes the window cover both monitors; the addon then places things.
- UIParent stays the WHOLE spanned window (both monitors); the addon sets UIParent's scale (Core/Viewport.lua:937).
- WorldFrame is moved to the Mainhand rectangle only: BOTTOMLEFT/TOPRIGHT of m.gameLeft/gameBottom/gameRight/gameTop (Core/Viewport.lua:1341-1343). Reset puts it back on UIParent (:1365).
- `OffhandMainhandFrame` (Core/MainhandGeometry.lua:113): a frame on UIParent, BACKGROUND, no mouse, set to the Mainhand rectangle (:113-196). `Offhand.API.GetMainhandFrame()` / `GetMainhandRect()` / `RegisterGeometryCallback(owner, fn)` / `GetGeometryRevision()` (:177-205) are its public calls. Rect is the whole UIParent when not spanned (`isSpanned` false, :46-60).
- Its own cutscene fix: while a Blizzard cinematic or movie plays it fits CinematicFrame, MovieFrame, SubtitlesFrame and the legacy black bars to the Mainhand rectangle (Core/CinematicPresentation.lua:100-200).

## How a player starts it
- `/offhand`, `/oh` (Core/Init.lua:2103-2105). First run: setup wizard `OffhandSetupWizardFrame` (UI/Wizard.lua:235), first launch `OffhandFirstLaunchFrame` (UI/Onboarding.lua:565). Saved: `OffhandDB`, `OffhandCharDB`; `db.enabled` is false by default (Core/Config.lua:12).
- The span itself is made OUTSIDE the game (Companion app, FancyZones, manual window drag); an addon cannot resize the window (README). A test cannot make it by code.

## What each part needs before it shows
- Mainhand rectangle smaller than UIParent: needs `db.enabled`, `metrics.isSpanned` and valid topology (MainhandGeometry.lua:46-60). With one monitor it equals UIParent.

## Set up for a test
- by code: nothing found yet that fakes a span. The rect can be faked by anchoring a stand-in to UIParent and reading it through our own seam (an offline/sim test), not by Offhand.
- by hand: a real two-monitor span (the user has not said they have one).
- out of reach: the Companion's window placement.

## Surprises
- WorldFrame is anchored to UIParent corners by Offhand on every Apply and Reset (Viewport.lua:1335-1366). Anything else that moves WorldFrame (Cinematic's "Draw the world between the bars", Atmosphere/Letterbox.lua PlaceWorld, anchors to the SCREEN `nil` and SetAllPoints when off) fights it.
- It keeps `rawMouseEnable` on while spanned and restores it (README).

## Cinematic's side (2026-12-16)
- Support/Offhand.lua: `ns.GameScreen()` gives `OffhandMainhandFrame` and its width/height while spanned (kept from `RegisterGeometryCallback`, nothing read per frame). Effects.lua `ns.FitWorldCover` / `ns.CoverSize` / `ns.CoverRatio` use it: every cover, the letterbox bars and the edges.
- "Draw the world between the bars" leaves WorldFrame alone while spanned (Letterbox.lua PlaceWorld).
- Proven offline only: Tools/offline/offhandscreen.lua (stand-in of the three API calls, both clients, with and without). NOT run on a real two-monitor span: needs a player with one.
- Not known: that the callback's `rect.width/height` are in UIParent units on a real span (read from MainhandGeometry.lua:46-60, where they come from `gameRight - gameLeft`), and mixed-height monitors.
