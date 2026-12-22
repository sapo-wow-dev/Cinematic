# Pathlab (PathLab: Precision Pathfinding)

Version read: v2.17.0 (_forever_ only; CurseForge project 1829435, main file 2.17.0 dated Dec 21 2026 = latest), 2026-12-21 (code read; frames and recipe proven by run qb8be, 2026-12-21). Not installed in Retail / Classic Era here, and the addon is Forever-only. Not on GitHub, so latest_version.py exits 4: check the CurseForge page by hand. OptionalDeps: EllesmereUI, TomTom. Saved: `PathlabOptions` (account), `PathlabSaved` (per character: water, fall, aquatic, panelHidden).

## What it is
Draws the fastest walking / riding route to a goal (a map pin, a quest, a guide step, a service) on the world map and the minimap, with a direction arrow and a services panel. Parts a player sees:
- Route line on the world map (`worldLayer`, child of the map canvas, Lines.lua:483) and on the minimap (`minimapLayer`, child of Minimap, Lines.lua:709). They ride on the map and the Minimap frame, so they follow those frames' alpha.
- Services panel: a small bar of icons (repair, inn, trainer, flight master, auction, bank, mail) with a handle button; unnamed `UIParent` child (Services.lua:609, bar :620, handle :630). The "PathLab icon" the arrow can sit on is this panel's handle (`arrowPlace = "icon"`, Services.lua:228).
- Free arrow: unnamed `UIParent` frame, draggable, 48x48 (Arrow.lua:264), only when `arrowPlace = "free"`.
- Status box ("text" and "time to goal"): unnamed `UIParent` frame (Status.lua:135), shown when enabled and `text` or `eta` is on (Status.lua:23).
- Windows (left alone): setup wizard (Setup.lua:269, ButtonFrameTemplate), new-feature window, copy sheet `PathlabCopySheet` (Lines.lua:887), the options page in the game's Settings.
- Helpers, not on screen: a mouse catcher over the Minimap (Pathlab.lua:3613, only takes the mouse while the click key is held), an icon catcher at TOOLTIP strata (MapIcons.lua:97).

## How a player starts it
- `/pathlab` opens its options; `/pathlab setup` the wizard; `/pathlab help`, `clear`, `steps`, `services`, `pin`, `way <...>`, `report`, a service word (Pathlab.lua:3379).
- First login: `Setup.open` runs after `OPEN_DELAY_SECONDS` when `PathlabOptions.setupForm < SETUP_FORM` (Setup.lua:59, :364-:386). Closing the wizard writes `setupForm`/`featureForm` (Setup.lua:317). A new-feature window opens the same way when `featureForm` is behind.
- Click a map spot with the click key (Shift by default) to set a goal; a quest, TomTom waypoint, OpenMap pin or leveling guide (RestedXP, Guidelime, Polestar) also sets one.

## What each part needs before it shows
- Services panel: option `panel` (default true), `enabled` (default true) (Services.lua:754). Panel hides itself when `panelHidden` kinds are all off. No goal needed (unproven).
- Minimap line: `minimap` (default true) and a goal, Minimap visible (Lines.lua:705). World map line: `world` (default true), the world map open.
- Status box: `text` (default true) or `eta` (default false) and a goal (Status.lua:23).
- Free arrow: `arrowPlace = "free"` (default "icon") and a goal.
- Setup wizard: `setupForm` behind (a fresh install).

## Set up for a test
- by code: `PathlabOptions.<key> = value` then the option is read live (`Options.get`, Options.lua:117). `Options.set` lives in the private addon table, so the saved value only takes after something redraws (a reload is certain). `/pathlab services` toggles `panel`, `/pathlab steps` toggles `steps` (Pathlab.lua:3395-3414); `/pathlab setup` opens the wizard. `SlashCmdList.PATHLABROUTE(msg)` is a global call.
- goal by code: `C_Map.SetUserWaypoint(...)` then `/pathlab pin` sets the goal from the map pin (Pathlab.lua:3408). `/pathlab clear` drops it.
- by hand: none known yet.
- out of reach: `addon.Pathlab`, `addon.Options`, `addon.Services` (private table `...`): no global handle. Its frames are all unnamed, so we reach them only through `ns.AddScanner` or by their parent.

## Surprises
- All frames but the copy sheet are unnamed; nothing for `names`.
- Its own mover: with EllesmereUI loaded it registers unlock elements for its frames (Mover.lua:49), so EllesmereUI may place them.
- `SetAlpha` hooks: none. Own alpha work only in MapIcons.lua, Band.lua, Pathlab.lua (not read yet).
- Hooks `TakeTaxiNode` with hooksecurefunc (Rides.lua:999). No CVars set.
- Services panel and status box: `EnableMouse(false)` on the panel frame, true on its bar (Services.lua:614, :621), so hover is on the bar, not the frame.
- Combat: creating the MapIcons catcher is skipped in combat (MapIcons.lua).

## Proven by runs (2026-12-21)
- qb8be (Forever, alone with Cinematic): the recipe (setupForm and featureForm 1, arrowPlace "free", eta true, `/pathlab services` twice, a map pin 0.06 east, `/pathlab pin`) brings up the bar, the status box and the free arrow within 2 s.
- How its frames read: a color texture's GetVertexColor gives 1 1 1 1 and a file texture's GetTexture a number (-171476), so frames are told by shape: arrow = 0 children, Texture + FontString, 48x48, movable, mouse on; status box = 0 children, 3 Textures + FontString (12 pt), movable, mouse on; bar = 1 Texture, mouse off, movable, a child bar with mouse on and 3+ children.
- Its frames carry fields written by Pathlab (the bar and its buttons), so the "unnamed frames of an addon" group (extra:@Pathlab) can take them before their row does (FrameGuess.lua now leaves frames a row matches).
- qfc11, qa8c9, q5609, q802b: each of the three frames sits in its own row (addon:pathlabPanel, addon:pathlabStatus, addon:pathlabArrow) and hides, stays hidden through `/pathlab services` redraws and comes back (13 pass in the kit, 16 in the pathlab test). Screenshots (q802b) show the bar beside the quest tracker, the status box ("ETA 41s", or the minimap's coordinates while it is hidden) under the minimap, and the free arrow (cyan arrow, distance under it) at top center of the screen.
- The mouse is off on the bar frame itself, hidden or not; on the status box and arrow it reads false while faded in the pathlab test.
- Kit camera-hook FAILs (CameraZoomIn/Out, SetView, ResetView) are the kit's baseline stage, not PathLab (it hooks only TakeTaxiNode); the same pattern showed for EnhanceQoLObjectiveTracker.
- Not proven: hover on the faded bar (the bar's frame takes no mouse).
- The guide's click key for a goal is Shift + left-click on the world map (a plain right-click zooms the map out).
