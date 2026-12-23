# FishFry (Forever client only, v2.1.9, read 2026-12-23; addon kit run q8ff7 clean)

Latest on CurseForge "FishFry - Fishing Forever" = 2.1.9 (Dec 9, 2026). No GitHub/Wago link, so latest_version.py says CAN'T TELL: check the CurseForge files page.
Saved table: `FishFryDB` (root); the addon's working table is `FishFry.db` (FishFry/Core.lua:542, :1167). Global `FishFry` (Runtime.lua:1). `FishFry.UI` is the UI module.

## What it is
Fishing + fish-cooking guide for Forever. A player sees:
- an action bar HUD (`FishFryActionBar`, UI.lua:15039): round buttons for lure, consumables, cook, campfire, gear swap, sessions; flyouts open from them;
- a cast timer line/ring on it (`FishFryCastTimer`, `FishFryCastTimerRing`, UI.lua:8725);
- loot floaters above the bar (`FishFryLootFloaters`, UI.lua:9240);
- a Guide window (`FishFryGuide`, UI.lua:16150): guide, journal, wiki, options tabs;
- a minimap button (`FishFryMinimapButton`, UI.lua:22359);
- an old HUD panel (`FishFryHUD`, UI.lua:15977), off by default (`hudShown = false`, Core.lua:41).

## How a player starts it
No installer. Works at login. Bar shows with a fishing pole equipped, or per visibility mode. Only slash command is the dev one (`/fficondev`, IconDevGallery.lua:219). Key bindings (Bindings.xml) include Open Guide, Show/Hide HUD.

## What each frame needs before it shows
- ActionBar: `FishFry.db.barShown` (true by default); `UI:ShouldShowBar()` (UI.lua:7778): true when `db.bar.visibilityMode == "FORCED_ON"`, or a fishing pole is equipped, or the in-session override `UI.__ffHardHUDVisibility`. Default mode is AUTO_COLLAPSE: without a pole it shows only as a small collapsed button (42x42).
- Guide: `FishFry.UI:ShowGuide("guide")` (UI.lua:21477). Creates the window on first call.
- Loot floaters: only during loot (host starts hidden, UI.lua:9246).
- Cast timer: only while a fishing channel runs.
- Minimap button: `db.minimap.shown` (true by default).
- Not in combat: HUD visibility changes are refused in combat (UI.lua:7824).

## How a test can get each (PROVEN by run q8ff7, 2026-12-23: ready recipe makes the bar and Guide show; both rows hide, stay hidden, come back)
- Bar: `FishFry.UI:SetBarVisibilityMode("FORCED_ON")` then `FishFry.UI:RefreshBar()` (UI.lua:7750, :15530). r:Keep the old `db.bar.visibilityMode` and `db.bar.forceShown`, put back after.
- Guide: `FishFry.UI:ShowGuide("guide")`, put back with `FishFry.UI.guide:Hide()`.
- Cast timer, loot floaters, flyouts: need a real cast or loot (user action: cast a pole near water). Flyouts: a click on a bar button.
- Private addon table: none; all reachable through the global `FishFry`.

## What it does by itself that can surprise a test
- It calls `bar:Show()` / `bar:Hide()` on every RefreshBar (UI.lua:7977, :7981): it owns the bar's shown state, we only fade alpha.
- Idle collapse (`HUDIdleCollapse`, opt-in, 0 = off) collapses the bar by itself.
- Keybind proxy buttons are 1x1, alpha 0, mouse off (UI.lua:6925): not for the player's eye, leave alone.
- It layers the bag frames above its fullscreen Guide (UI/Visibility.lua:75-116): touches `ContainerFrame*` strata and level.
- Sets CVar `autoLootDefault` (UI.lua:6200): clashes with our loot features if any.
- It has no SetAlpha hook and no own fade; it never sets alpha on the bar itself (only on child icons and tooltips).

## Proven by runs (2026-12-23)
- q8ff7: addon kit, 668 probes, 0 differ, 0 FAIL; both rows pass; every frame on screen covered.
- qe716: its hover tooltip cards (FishFry.Widgets.tooltip, FishFry.SnapshotUI.frame; unnamed, TOOLTIP strata, made on first hover) were NOT COVERED: now left alone by a scan step.
- Loot lines "comes back" reads CAN'T TELL while no loot happened: the addon keeps the host hidden itself (UI.lua:9246). Needs a real loot to prove.
- Not covered by any run: cast timer, flyouts, drag ghost (UI/Sessions.lua:548, local table, not reachable).
