# Profiles: Combat Text Style's texts' own looks, and cast bars and spells with Style left out (fix card)
Fix: a Combat Text text's own look (a school's color, a miss's word, font, place, motion) was in no profile: one's stayed on as another was loaded. With Style left out, the nameplates' own cast bar settings and spells' own looks were left behind the same way
Found by: audit 2026-12-13 (the row looks card's extras)
Code: Style/CombatTextTexts.lua: ns.CombatTextOwnDefault (was ns.CombatTextSpellDefault, inside Style's code); Style/PlateCastStyle.lua: BAR_KEYS, OWN_KEY and ns.CastPlateDefault above Style's code; Core.lua: ns.MarkRowDefault; Profiles/Profiles.lua: OwnLookSetting (was OwnPlateSetting), LookChanges (was PlateChanges), ns.ResetAddon; Migrations.lua: ns.TextLooksIntoProfiles (new), LiveIntoProfiles (shared with ns.RowLooksIntoProfiles)
Clients: both
Base: 9cbacb8d

## Before / after
- Before: a text's own look stayed on when you switched profile, and a change there changed it everywhere. Reset profile left it on, exports and backups left it out, an older code's was skipped, "(changed)" missed it. With Style left out (from its page), the same for the nameplates' own cast bar settings and spells' own looks, whose helpers ran only with Style loaded.
- After: they're the profile's, as every other setting, Style loaded or not. At the update each profile, reset point and backup gets the texts' looks in use, so whatever is loaded next looks as it did; from then on each keeps its own. Spells' were each profile's already: the update leaves them alone. "(changed)" counts spells' own settings too. Reset Settings drops spells' own settings from the built-ins with the rest of the looks (it kept them, with their spell list gone).

## Who relies on the old behavior
(`python -I Tools/audit.py refs CombatTextSpellDefault CastPlateDefault OwnPlateSetting PlateChanges ct_`, every hit read.)
- Players: the text looks they have now stay on every profile (the update). Reset profile takes them off now, unless a reset point has them. A built-in with one says "(changed)". A code shared before this brings none; yours no longer stay on it. With Style left out, a profile switch now loads that profile's cast bar and spells' settings.
- Other features: MarkRowDefault's other callers: /cine find finds these settings now; the update steps on ct_ keys (Migrations.lua) rename or drop old keys before this one runs, and read no default.
- Other addons: none.
- Tests that encode it: Tools/offline/combattextspells.lua C1 ("any other ct_ key isn't": ct_spellFire_R not a profile setting). Changed, below.

## States (the matrix)
Profiles: Style loaded or left out (from its page, its defaults kept), which setting (a miss's word, a school's color, a miss's font, a spell's size, the nameplates' cast bar width, All texts' size as the neighbor that works), set or not, and switching, export, an older code, backup, Reset profile, "(changed)", Reset Settings.
The update: Style loaded or left out, which setting (a word, a color, a spell's), one in use or none, one lying in the copy, and what's loaded after it: a profile used, a built-in never used, one under its old name, your own, a reset point, a backup, a deleted profile. No text's cell may change there.
Test: Tools/offline/ctprofilematrix.lua forever
Test: Tools/offline/ctprofilematrix.lua retail
Test: Tools/offline/ctupdatematrix.lua forever
Test: Tools/offline/ctupdatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| ct-cast-profiles | own=set path=carry | mine | none |
| ct-cast-profiles | own=set path=reset | mine | none |
| ct-cast-profiles | own=set path=lost | none | mine |
| ct-cast-profiles | own=set path=export | none | mine |
| ct-cast-profiles | own=set path=backup | none | mine |
| ct-cast-profiles | own=set path=oldstring | none skipped=1 | mine skipped=0 |
| ct-cast-profiles | own=set path=changed | changed=no | changed=yes |
| ct-cast-profiles | setting=spell own=set path=resetsettings | kept=true | kept=false |
| ct-update | style=out setting=spell look=none saved=stale | look=none own=kept | look=stale own=kept |
| ct-update | style=out setting=spell look=set saved=clean | look=mine own=kept | look=none own=kept |
| ct-update | style=out setting=spell look=set load=unused | look=mine own=lost | look=none own=lost |
| ct-update | style=out setting=spell look=set saved=stale | look=mine own=kept | look=stale own=kept |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/combattextspells.lua | C1 | any other ct_ key isn't kept with profiles (ct_spellFire_R) | a text's own setting is (ct_spellFire_R); a spell's unknown setting still isn't | the user, 2026-12-16 |

## Risk
medium: every profile switch, for players with a text's own look set; the update is pinned for each place a profile loads from. Not checked in game.
