# Game nameplate settings held: test ledger
Goal: the game's own nameplate settings (size, aura kinds, scale, padding, cast highlights, aggro display, information, stacking, simplified) picked on Nameplate Style's tabs, held only while picked and their tab is on, yours given back at logout and /cine stop, your change in the game's Options winning for good.
Code: Style/PlateHealthStyle.lua (ns.GAME_PLATE_SETTINGS, ns.GamePlateStyleChoices), Style/Studio/Recipes.lua (R.GameTick, R.GameNumber), Plates/PlateQuickPage.lua (Auras tab, Quick Parts info rows), Style/Studio/Frames/Nameplates.lua (Size, Layout Stacking), Style/Studio/Frames/CombatBand.lua (Cast Bars), Options.lua (Smart aggro rows), Core.lua (logout, stop, onPlayerChange)
Test: /cine debug plategameholds (in Dev/StyleStudioTest.lua)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does C_CVar.SetCVarBitfield fire CVAR_UPDATE, with the setting's name? | forever | YES, name and encoded value; the outside change turned ours to The game's | rule forever.cvar.bitfield-update (q43fd) |
| Q2 | Is a setting given back at PLAYER_LOGOUT saved by the game (loaded as yours next time)? | forever | YES (size 3 loaded, 5 held before) | rule forever.cvar.logout-write-saved (q43fd) |
| Q3 | Does the game rewrite these settings at login (would turn ours to The game's)? | forever | NO: ours still picked, held again | q43fd step 4 |
| Q4 | Is NameplatesOverrides loaded when our menu reads it; is our style list Forever's four? | forever | YES: 1 Default, 0 Large, 2 Block, 4 Cast Focus | rule forever.settings.nameplate-style-menu (q43fd) |
| Q5 | The game's own row names (UNIT_NAMEPLATES_*) exist on Forever? | forever | YES; the cast highlights' were cut and Layout's said nothing of stacking/simplify: ours there | q43fd step 1, shots |
| Q6 | Each tab's new rows drawn, inside the page, over nothing? | forever | YES on every tab (Cast Bars and Layout after the renames; Smart scrolled into view). Smart's first choice now says the game's value too, after this run: text only | q43fd, qa68c step 5 + shots |
| Q7 | Which of these settings are fight-locked (secure) and account-wide? | forever | Size, AuraScale, DebuffPadding, SimplifiedTypes, Style: account,secure; the other tick settings: account only | Tools/engine/api/forever-cvars.txt (2026-11-30) |
| Q8 | An addon's SetCVar fires CVAR_UPDATE | forever | yes | rule forever.cvar.cvar-update-on-change |

## Plan tree
Q1 yes: the event catches your change at once; no: the second way catches it at the next settings change, login, fight end or loading screen (both built). Q2 no: the logout give-back doesn't save; then the login sweep (savedCVars, savedCVarBits) must put yours back at the next login, a change to Core's RestoreSavedCVars. Q3 yes: ignore changes in the first seconds after login. Q4 no: the list falls back to six; read the menu at the menu's open only, or load order fix. Q6 fails: fix layout from the shots.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q43fd) | 2026-12-11 | /cine debug plategameholds | Q1-Q5; Q6 for Default, Quick, Auras | Q6 Cast Bars and Layout (renamed after the shots), Smart (out of view: the test didn't scroll) |
| 2 (qa68c) | 2026-12-11 | /cine debug plategameholds (rows only) | Q6: 51 pass, 0 fail, shots reviewed | none |
