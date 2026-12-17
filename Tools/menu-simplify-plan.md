# Simpler main menu: plan (2026-12-17, nothing built)

Mock: Tools/menu-simplify-mock.html (five views). Review it, then we decide the open questions at the bottom.

## What is wrong today (read from Options.lua)
- The left list (Interface, Camera, Atmosphere, Visions, Help, Dev) and the tab row on the Cinematic page (Interface, Camera, Atmosphere, Visions, Style, Settings) say the same thing twice.
- Settings holds six unrelated tabs: CineMode (fading), Exit CineMode, General, Profiles, Keybinds, Unloaded.
- Exit CineMode is eleven boxes plus "Use a Show in row instead" (exitByRow) plus a row. Two ways to say one thing.
- Profiles tab = profile cards + "Customize" (the welcome window's per-part panel, ns.CustomizePanel). The welcome window now picks the setup, so the cards and Customize fight it.
- Style hub = a second tree of every look (Style General's Pages gallery + each look).

## Proposal
1. **Overview page** (new, the page "Cinematic" opens on). One card for CineMode (on/off, Start in CineMode, Use Cinematic layout), then a tile per area (Interface, Camera, Atmosphere, Visions) listing its features as rows with an On/Off switch and "Open". Same switches the pages already have (ns.PageOn keys), no new settings.
2. **Tab row on the Cinematic page goes.** The left list is the navigation; Overview is its first line. Left list: Overview, Interface, Camera, Atmosphere, Visions, Settings, Help & Community, Dev.
3. **Settings** (own line, was a tab): General, Keybinds, Profiles (small), Unloaded (only while a part is left out). Fading sliders (fade times, Calm Timer, opacity while hidden) move onto the Overview CineMode card's "Fading" fold.
4. **Exit CineMode tab removed. CineMode is one Show in row** option, like every other "Show in" row: the combat/places/group/moving/windows choices become the row's, so there is one place that says when CineMode is on.
5. **Customize removed. One switch: "Use Cinematic layout"** (the welcome window's Layout: Default / Cinematic = Cinema's interface; off = the lite Between-fights UI). Profiles page: the active profile, a switch of profile, Save as, Share, and "Run the welcome window again". No part cards.
6. **Style hidden for now:** the Style hub line and Style General page go. Open question 2 is whether the per-feature "Style" tabs stay.

## Existing players (rule: no update changes their settings)
- Nothing is deleted or reset. Every key stays (stayInCombat, offIn*, offWhileMoving, movingStillAfter, revealAtNPCs, stayWithWindows, exitByRow, cineExitAlways...).
- Exit CineMode (item 4) is the risky one: players with the boxes ticked must see the same behaviour. Plan: the row is built FROM their boxes on first open (a migration, with a Dev test that old boxes and the new row give the same exit answer in a fixed table of states), and the old keys keep being read until it ran. Needs its own declared step and an offline matrix, run on old and new code.
- Hiding Style hides pages, not settings; a look chosen stays applied. Style stays loaded (names need it).
- Profiles: built-in and saved profiles stay; only the page changes. Customize's parts stay reachable from the welcome window.

## Performance
Menu only, no per-frame work. The Overview is one lazy page, made on first show (lazyPages), its rows read live switches once per Refresh (about 25 table reads) and reuse the pooled row widgets. The removed tab row and Exit tab make less at login, not more. No new OnUpdate. To measure: first-open time of Overview vs today's Interface tab (Tools/perf).

## Build order (one commit, one test run, no phases)
Overview page + left list; move Settings to its own line; fading card; Exit-as-Show-in-row with migration and matrix; Profiles slimming + Cinematic layout switch; hide Style; Menu Lab states for every page on forever, retail, gamepad; search (UI/Find.lua) pointing old names at new places; update Dev tests that open "Exit CineMode", Customize and the Settings tabs (ExitRowTest, ProfilePartsTest, KeybindSwitchTest, FindTabsTest).

## Open questions
1. Is "Settings" its own left-list line (proposed) or a gear button on the Overview?
2. Style: hide only the hub (feature pages keep their Style tab), or hide every Style tab too?
3. Exit CineMode: migrate to one row (proposed), or keep the boxes under the row's "Advanced" for now?
4. Overview rows: switch only (proposed), or also a one-line "what it does"?
5. Does "Cinematic layout" also appear in the CineMode card (proposed), or only in Settings > Profiles?
