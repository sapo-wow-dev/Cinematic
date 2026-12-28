# Daylight Polestar

Version read: 1.1.13 (Forever, interface 16001 and 16002), 2026-12-28, the installed copy. Proven by runs qfad2, q8a5c and q0d85.

## What it is
A DaylightUI plugin: Polestar's guide window on DaylightUI's quest tracker, above or below the quest list.
- The box `DaylightPolestarGuide`: header, tab column on its left edge, the guide inside (Tracker.lua:440).
- The target flyout: a tab and a sliding panel with Polestar's buttons. No names, on UIParent (Tracker.lua:1289, 1330).
- `DaylightPolestarFlyoutHint`: a one-time hint card (Tracker.lua:2283).

## How a player starts it
Nothing: it docks the guide by itself. Needs DaylightUI and Polestar; DaylightUI_Quests for the tracker.
`/valixx` opens its welcome window, `/dui` DaylightUI's options (Daylight Polestar in the list).

## What each part needs before it shows
- the box: its "show" setting on, DaylightUI_Quests' tracker up, Polestar's guide on (Tracker.lua ns.Refresh)
- the guide inside: docked only out of combat (Guide.lua, adapter:Dock)

## Set up for a test
- by code: Polestar's recipe (Dev/PolestarSupportTest.lua) opens a guide; the box follows by itself
- folders it needs ticked: DaylightUI_Quests, Polestar_Guides, and Polestar_Guides_Alliance / _Horde (on demand); run q3b12 had none of them: no guide, no box
- its settings: `DaylightUI:GetModule("DaylightPolestar").db`, reread every 0.2 s; `show` off puts the guide back in Polestar's own window. Never `DaylightUI:Set` (see DaylightUI.md, Surprises)
- the flyout shows only while Polestar's `qol.buttonDock` is on and it has a button to put in it
- the flyout tab: no name; the UIParent child Button of 17 x 34 with `.icon`

## Surprises
- The guide window's parent changes: PolestarGuideFrame > unnamed content > unnamed scroll frame > body > the box.
  Undocked, it goes back to its old parent.
- Its fade is DaylightUI's: area "Quests.tracker.polestar", with the quest tracker's fade settings (Tracker.lua:549).
  While it eases it writes the box's alpha every frame, over 30 a second: the row needs `noBackoff` (q8a5c the bug, q0d85 the fix).
- The flyout tab and panel copy the box's alpha each frame (Tracker.lua:1829, 1858): the tab hides and comes back with it (q8a5c).
- It refreshes every 0.2 s.
