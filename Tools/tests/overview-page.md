# Overview page: test ledger
Goal: Cinematic > Overview, the first line under Cinematic: a CineMode card and a tile each for Interface, Camera, Atmosphere, Visions; rows reuse the page switches (no new saved key)
Code: UI/OverviewPage.lua, Options.lua (menu.order, ns.OpenCineModeSettings). Test: Dev/OverviewPageTest.lua (`/cine debug overview`, gamepad = false); offline Tools/offline/overview.lua; Menu Lab `--menu` state only=overview

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Rows flip the same switch as their page, nothing else saved? | both | YES offline (overview.lua); in game NOT RUN | 2026-12-17 |
| Q2 | Menu Lab layout clean (forever, retail, gamepad, deDE, frFR, ruRU, zhCN, esES)? | both | YES, 0 findings, shots reviewed; --menu-all 0 new | 2026-12-17 |
| Q3 | The kit test in game? | forever | NOT RUN | |
