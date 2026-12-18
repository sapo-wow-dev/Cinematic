# Overview page: test ledger
Goal: Cinematic > Overview, the first line under Cinematic: a CineMode card and a tile each for Interface, Camera, Atmosphere, Visions; rows reuse the page switches (no new saved key). Since 2026-12-18 a row whose page has a demo has the demo eye before its icon (Tools/overview-eyes-plan.md, Tools/screen-effects-demo-plan.md)
Code: UI/OverviewPage.lua, UI/DemoEye.lua (the eye + the notice), Profiles/ShowMe.lua (DEMOS.screenEffects), Options.lua (menu.order, ns.OpenCineModeSettings). Test: Dev/OverviewPageTest.lua (`/cine debug overview`, gamepad = false); offline Tools/offline/overview.lua; Menu Lab `--menu` state only=cinemode

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Rows flip the same switch as their page, nothing else saved? | both | YES offline (overview.lua); in game NOT RUN | 2026-12-17 |
| Q2 | Menu Lab layout clean (forever, retail, gamepad, deDE, frFR, ruRU, zhCN, esES)? | both | YES, 0 findings, shots reviewed; --menu-all 0 new | 2026-12-17 |
| Q3 | The kit test in game? | forever | NOT RUN | |
| Q4 | An eye on exactly the rows with a demo this client has (19 on Forever), none elsewhere; a click is ns.ShowMe(demo, Settings window, forced, nil, fade all); blocked eye plays nothing; Stop, the page hiding and the end clear it; no setting changes; the vignette demo plays and is blocked with the page, the vignette or its strength off? | both | YES offline (overview.lua forever 205, retail 204 pass; welcomeforever, welcomeaftermatrix, welcomeframesmatrix, welcomefadelayoutmatrix, shelfswitches, atmopreview, auditsettings pass) | 2026-12-18 |
| Q5 | The eye's place before the icon, every name in line, nothing cut? | forever | YES: Menu Lab 0 findings; in game (q4e33 shot) the green eyes sit before the icons, rows without one keep the gap, names in line, nothing cut | 2026-12-18 |
| Q6 | In game: the eye plays the vignette with the real Settings window faded (SetAlpha on SettingsPanel, mouse off), the Stop notice up, Stop and closing the settings mid-demo both bring the window back? | forever | YES, q4e33: 10 pass, 0 errors; window faded to 0.30, "Playing Vignette" + Stop up, edges dark in the shot, Stop and closing both restore 1.00. qd039 first failed: ShowMe.lua MouseOff called GetBackdrop on a game frame without it (fixed, offline overview.lua pins it) | 2026-12-18 |
| Q7 | Not run, not known: retail, gamepad UI, other languages' fit of the eye room, the eyes of the other 18 demos in game, the welcome window's eye after moving it to UI/DemoEye.lua (offline only) | | NOT RUN | 2026-12-18 |
