# Gamepad Settings close: test ledger
Goal: find why a v2.1.36 player (Discord 2026-11-29, Raki) got ADDON_ACTION_FORBIDDEN "Cinematic ... SetPreferredGamepadInteractTarget()" closing Settings (Forever, gamepad UI, BugGrabber)
Code: Dev/PadCloseTest.lua (/cine debug padclose), Dev/BlockedLineTest.lua (taint scan, roots arg)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Closing the game's own page with the controller blocked? | forever | NO, 0 events | run qd5a6 step 2 |
| Q2 | Our page opened by our code, nothing clicked, closed with the controller blocked? | forever | NO, 0 events | run qd5a6 step 4 |
| Q3 | Our page, a checkbox clicked twice, closed with the controller blocked? | forever | NO, 0 events | run qd5a6 step 6 |
| Q4 | Does Cinematic taint the gamepad UI's tables (SmartNavigation, GamepadSharedUtility, GamepadMainActionBarFrame)? | forever | NO tainted field there in any scan; taint only in SettingsPanel (CategoryList 25, currentLayout ~1600, Container ~55) | run qd5a6 |
| Q5 | Ticking Enable Gamepad UI reloads the UI? | forever | YES (rule forever.gamepad.interface-style-reloads-ui) | run qae8f |
| Q6 | What differs in the player's case (other addons, how they opened/closed, BugGrabber)? | forever | the minimap button's game menu (MenuUtil): its close by a click off blocks, and the game blames us for every binding change after, Settings included, till /reload | run qd4ff |
| Q7 | Our own small menu with the gamepad UI on: clean? | forever | YES, binding stack untouched, 0 blocked | run q5653 |
| Q8 | On the fixed menu, the player's whole way (menu, right-click to Settings, controller close)? | forever | clean, 0 blocked, bindings the game's | run qb8ae |
| Q9 | A game menu (MenuUtil) opened from our code inside our Settings page, closed by a click off? | forever | no event, bindings the game's, but 7 "Interface action failed" chat lines on its open (SmartNavigation SuspendCursor) | run q97e3 |
| Q10 | A StaticPopup of ours out in the world, OK clicked? | forever | NO: SetPreferredGamepadInteractTarget forbidden on the close, core binding flag tainted till /reload. Fixed: ns.ShowPopup, our own window with the gamepad UI on | run q97e3 |
| Q11 | The menu wheel's Game Menu slot (ShowUIPanel(GameMenuFrame) from our button), Escape? | forever | clean, 0 blocked | run q97e3 |
| Q12 | The fixed popup (ns.ShowPopup, the Reload ask with its secure cover), Later clicked? | forever | YES: our window shown and closed, 0 blocked both ways, bindings the game's, cover on and gone | run q3b4c |
| Q13 | Q9 from a real click on one of our menus? | forever | YES, the line (x3 from "Reset...", the user 2026-12-10). Fixed: with the gamepad UI on our menus open in our own window (Skin.lua ns.OpenPadMenu): Reset... clicked, blocked +0, bindings the game's, controller on it and back on Settings | run qcb40 |
| Q14 | A dropdown of ours, opened as its click does (SetMenuOpen), in our window clean? | forever | YES: Tooltips page's Mouseover dropdown in our window (3 entries), controller on it and back on Settings, blocked +0, bindings the game's | run qb652 |

Setup tested: CinematicDev alone, no BugGrabber, level 6 mage, Stormwind, out of combat, build 71139.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qff37 | 2026-11-29 | padclose | nothing | test's fault: never checked the gamepad UI was on first |
| qae8f | 2026-11-29 | padclose | Q5 | test's fault: the game's own reload on ticking the gamepad UI cut it off (now r:SaveResume first) |
| qd5a6 | 2026-11-29 | padclose | Q1-Q4 | Q6: the player's setup isn't known yet |
| qd4ff | 2026-12-05 | padclose start timer menu after | Q6; C_Timer.After(0, ToggleGameMenu) not clean | step menu's wait got stuck (skipped), after skipped |
| q5653 | 2026-12-05 | padclose start menu | Q7 | - |
| qb8ae | 2026-12-05 | padclose start settings | Q8 | - |
| q97e3 | 2026-12-05 | padclose start drop reload3 popup reload4 wheel | Q9-Q11 | Q12: the fix came after it |
| q29ff | 2026-12-05 | padclose start popup | nothing | test's fault: our window opened under the test box (the box only moved for the game's popups); skipped |
| qafa3 | 2026-12-05 | padclose start popup | where the window was (under the box) | same; Frames.lua box now moves for it |
| q3b4c | 2026-12-05 | padclose start popup | Q12 | - |
| qcb40 | 2026-12-10 | padclose start drop | Q13 | Q14: no dropdown on the Cinematic page; step padmenudrop finds one, hands off |
| qb652 | 2026-12-10 | padclose start padmenudrop | Q14 | - |
