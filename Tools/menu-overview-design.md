# Overview page: design (2026-12-17)

Part of Tools/menu-simplify-plan.md. This session builds ONLY the Overview page. The Cinematic page's tab row stays as it is.

## Where it hooks in
- New file `UI/OverviewPage.lua`: `ns.CreateOverviewPage(kit)`, made like GameSettingsPage.lua (kit.CreateScrollPage(true), body in `MakeBody` through `ns.LazyPageBody`, `kit.RegisterSubpage(canvas, "Overview", L["Overview"])`). The body is made the first time the page shows.
- `Options.lua`: `menu.order` gets "Overview" first (the left list's first line under Cinematic); the page is made with the other pages (one call, next to CreateGameSettingsPage's); one helper next to `ns.OpenCineModeOverview`: `ns.OpenCineModeSettings` (Cinematic page, Settings tab) for the Fading link.
- Both TOCs list the file after GameSettingsPage.lua.

## What it shows (no saved key is new)
- **CineMode card:** status + Off/On = the banner's big switch (`Cinematic_ToggleCineMode`, state `ns.IsCineModeOn()`); "Start in CineMode" = `db.fadeUI`, the key the Settings tab's box uses; a "Fading, Calm Timer and more »" link to the Settings tab (the sliders stay where they are: moving them is the Settings session's).
- **Tiles** (Interface, Camera, Atmosphere, Visions): the tile's heading holds the hub's General switch (the master the rows sit under, so a held row has its reason in view) and "Open »" (`ns.OpenOptions(hub)`). A row = icon + name (a click opens that page) + Off/On. Rows read `ns.HubCardPages(hub)` (the states the Interface/Camera/... tabs already read) and flip with `ns.FlipPageSwitch(name)`, as those tabs' Off/On do. A held row (its hub's General is off) is greyed, its click does nothing, its tooltip says why (`ns.HeldSwitchLine`).
- Rows by page id, taken only if this client has the page: Interface = HUD:units, HUD:party, HUD:bars, HUD:buffs, Nameplates, Combat Text Style; Camera = Shoulder Cam, Skyriding Cam, Scenes, Triggers; Atmosphere = Tint, Letterbox, Weather, Screen Effects, Audio. Visions = one line, "N of M on" and the names of those on.
- Left out on purpose: "Use Cinematic layout" (plan question 4 not answered; the user places new controls).

## Cost
Built once on first show (about 25 rows of a few frames, pooled; nothing made again). Repainted on show, on a click and when the options' Refresh runs while the page is visible: four HubCardPages walks (about 100 small tables). One 0.5 s tick while shown repaints only the CineMode card (no table, no garbage unless the state changed), as the banner does.
