# Polestartrackerdock (Polestar Tracker Dock)

Version read: v1.0.9 (_forever_ only), 2026-12-17, code read, not yet proven by a run. Latest not known: no GitHub repo in its toc; CurseForge page https://www.curseforge.com/wow/addons/polestar-tracker-dock (from the player). Needs Polestar (Dependencies). Optional: EllesmereUI, EllesmereUIQuestTracker, Questie, DaylightUI, FlareUI. Saved: PolestartrackerdockDB, PolestartrackerdockCharDB.

## What it is
Adds a "Quests | Polestar" tab strip to the WoW Forever quest tracker; the Polestar tab shows Polestar's guide in place of the tracker. Polestar's own release notes say the dock is "built in" in a newer Polestar (setting `ui.trackerDock`); then this addon turns itself off (`Skin.NativeDockAvailable`, Integration.lua:12). Polestar 0.5.0.3 does not have it, so the standalone one is live.

## Frames (named)
PolestartrackerdockTabs (the strip, Integration.lua:331 Surface), PolestartrackerdockContent (holds Polestar's guide, :335), PolestartrackerdockNativeAnchor (1 px anchor, :312), PolestarTrackerDockWhileHereToast (WhileHere.lua:44), PolestartrackerdockPane (Guide.lua:40, Shared host), PolestartrackerdockDaylight{Tabs,Content}, PolestartrackerdockFlare{Tabs,Content}. Parented to UIParent, not to the tracker.

## How a player starts it
Nothing: it docks by itself once the tracker exists. `/psdock` (Integration.lua:636) picks the Polestar tab (`/psdock quests` the other). Off when Polestar has the native dock.

## What it does to the tracker (code read, Integration.lua)
- Select (:218): tab Polestar = `active`; writes 0 to the tracker's alpha (and its background textures), shows the holder.
- Hook on the tracker's SetAlpha (:371): keeps the alpha asked for in `desiredAlpha`, writes 0 straight back while active (the `writing` flag stops its own writes).
- OnUpdate every 0.2 s (:596-635): paints the strip and holder with `desiredAlpha`.
- So the dock's content is as visible as the LAST alpha anything asked of the tracker, ours included.

## Reported (player, 2026-12-17)
EllesmereUI Quest Tracker visibility "Always" + Polestar tab: shows while the tracker is moused over, then stays hidden (only an objective's tooltip shows); /cine why says guide and dock should be shown. "Never": works.

## Not known yet
- Which of our writes the dock keeps as desiredAlpha, and whether our fade skips a write because the tracker reads 0 while docked (the cause is a hypothesis, not a finding).
- Whether `/cine why` reads the holder or the tracker.
- Frame decisions for the 7 named frames (none made).

## Ready recipe (Dev/PolestartrackerdockSupportTest.lua)
make: EllesmereUIQuestTracker.DB().visibility = "always" (kept, put back), then `/psdock polestar`. Test: /cine debug polestartrackerdock (solo for Polestar + dock + EllesmereUIQuestTracker; hides and shows the Quest tracker row 3 times reading the tracker, the content and the strip each time).

## Proven by runs (2026-12-17, Forever, Polestar + dock + EllesmereUI tracker alone)
- qc530 (before the fix): the dock's content and tab strip hid with the Quest tracker row and stayed at 0 after it was shown, 3 of 3 cycles; the tracker on the Quests tab stayed at 0 too. Cause (read from the fields): our fade took the dock's forced 0 on EUI_CustomQuestTracker as the tracker's own alpha (Frames.lua TakeOwnAlpha, every pass), so ours times 0 stayed 0, and the dock paints its content with the last alpha asked of the tracker. 8 pass / 8 fail.
- q14d0 (after the fix: ns.IgnoreOwnAlpha, Support/Polestartrackerdock.lua): 16 pass / 0 fail, 0 errors. Content and strip hide and come back 3 of 3; the Quests tab's tracker hides and comes back. Offline: Tools/offline/dockignore.lua.
- NOT proven: the Daylight and Flare hosts; the real mouse hover (the test forces the row); Polestar's newer built-in dock.
