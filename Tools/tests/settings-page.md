# Cinematic > Settings, one page: test ledger
Goal: CineMode's settings, Profile, Keybinds and the rest on one page of cards, as the mock Tools/settings-one-page-mock.src.html.
Code: UI/SettingsPage.lua, Options.lua (CreateRevealPanel), Core.lua (exitByRow), Migrations.lua (cinePageV1).
Test: Dev/KeybindSwitchTest.lua (onepage, profiles, lines), Dev/ExitRowTest.lua. Offline: Tools/offline/settingspage.lua, exitrow.lua, cinepagematrix.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every setting reachable, every control writes its setting? | both | yes | offline settingspage |
| Q2 | Players' settings kept (tab switches, the rule in place of the boxes)? | both | yes | offline cinepagematrix, 115 saves |
| Q3 | Real layout: nothing cut or colliding on any line, view, More? | both | yes, both clients (24 shots seen) | runs 1, 3 |
| Q4 | Rule editor opens from + Your own rule, over the window; closed blank leaves nothing? | both | yes | runs 1, 3 lines |
| Q5 | A rule and the switches both take CineMode off? | both | the rule yes, both clients; both live side by side yes | run 2 |
| Q6 | Links to Keybinds and Profiles land on their views? | both | yes, once the OnHide hook asks a frame later | run 3 profiles, back |
| Q7 | The window shut and opened keeps Settings; the Overview's Settings line opens it; another page, then Cinematic: the Overview? | both | yes | run 3 back |
| Q8 | Cinematic layout's switch (2026-12-28) writes the same settings as the welcome window's, both ways? | forever | yes | offline settingspage |
| Q9 | In game: does Edit Mode follow that switch on and off, and is the line clear? | forever | yes, 14 things looked at, none collide (2 shots seen) | run 4 |

## Plan tree
Q3 no -> move the part the log names, checked in the Menu Lab, then lines again. Q4 no -> the row's own target (OwnRow, UI/SettingsPage.lua).
Q5 no -> Core.lua's ns.ExitRowOn. Q6 no -> ns.ShowKeybindsTab / ShowProfilesTab.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-25 | keybindswitch (q65bd) | Forever 26 of 26. Retail 10, 6 FAIL: Profile and Settings links ended on the Overview | Retail's lines: the Overview redesign's new OnHide hook (Options.lua, another session, landed the same evening) picks tab 1 when our own page is hidden and shown again as a link opens it |
| 2 | 2026-12-25 | exitrow (q55ba) | 8 of 8 on both | |
| 3 | 2026-12-25 | keybindswitch (q36a6) | 31 of 31 on both; all open questions. Its shots showed "< Cinematic" over "< Settings" on a first link: fixed in UI/SettingsPage.lua (Show calls canvas.PlaceBack), proven offline (settingskit) | |
| 4 | 2026-12-28 | welcomewin settingsrow (qca76) | 8 of 8 on Forever: Q9. Edit Mode went to Retail Inspired and back to Modern, no reload asked for | ElvUI was on and draws its own bars, so the shots do not show the bars move |
