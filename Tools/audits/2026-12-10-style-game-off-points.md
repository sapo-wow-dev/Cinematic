# Profiles: Style pages kept on in reset points and backups from before (fix card)
Fix: a Style Interface page dressed in a reset point, a backup or a deleted profile saved before 2026-12-10 came back Off after a Reset or a restore, its look gone
Found by: checkup 2026-12-10
Code: Migrations.lua: ns.StyleGameOffForOld (the styleGameOffCopiesV1 step)
Clients: both
Base: 7910e727^

## Before / after
- Before: since the Interface pages (Unit Frames, Personal Resources, Raid Frames, Action Bars, Cooldown Manager, Nameplates, Chat Bubbles, Tooltips, Minimap) start Off (952d39f4), a reset point or a backup saved before the update, which left those switches out because On was the default then, read Off. Reset profile, Restore a backup or bring back a deleted profile, and a page you had dressed there came back Off, its look not drawn.
- After: the update writes On into reset points and backups from before too (as it already did for saved profiles), by the old defaults. A Reset or a restore brings the page back On with its look; one at the game's look is still turned Off by the load's settle.

## Who relies on the old behavior
(`python -I Tools/audit.py refs StyleGameOffForOld profileResetPoints`, read.)
- Players: their reset points and backups from before the update. The update step (styleGameOffCopiesV1) runs once; its first run is the one that now pins these, before any backup or reset point is written by the new version (backups at login come 10 seconds after the steps). 952d39f4 is not released: only the developer's own saved settings ran the step already, and theirs stay as they are.
- Other features: Reset profile (Profiles.lua ns.ResetProfile, ns.ResetBase), a page's Reset (Options.lua ResetPage reads ns.ResetBase: with the switch skipped, as page switches stay), Restore backup and Restore deleted (Backups.lua, through ns.AddSharedProfile: Load then the settle).
- Other addons: none.
- Tests that encode it: Tools/offline/shoulderheightdefault.lua (its reset point and backup must not get Vertical offset: unchanged, checked; three new checks for the Style switch there). The earlier card's line "Reset points and backups: not pinned" (Tools/audits/2026-12-10-interface-style-game-off.md) is what this changes for the Style switches only; Shoulder Cam's Vertical offset keeps not pinning them (the user's call, f810ece5).

## States (the matrix)
The page (all ten), its look (the game's, or one setting of its own changed), and the path: the earlier seven, plus a reset point from before then Reset (a profile of your own, and Cinema, a built-in), a backup from before restored, a deleted profile from before restored.
Test: Tools/offline/stylegameoffmatrix.lua forever
Test: Tools/offline/stylegameoffmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| style-game-off | look=changed path=point | switch=off dressed=no | switch=on dressed=yes |
| style-game-off | look=changed path=pointbuiltin | switch=off dressed=no | switch=on dressed=yes |
| style-game-off | look=changed path=backup | switch=off dressed=no | switch=on dressed=yes |
| style-game-off | look=changed path=deleted | switch=off dressed=no | switch=on dressed=yes |

(Combat Text Style, off to start before too, is not pinned: its cells stay Off.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only players with a reset point or a backup saved before the update who Reset or restore one; they get back the page they dressed. A page left at the game's look there still goes Off on load (pinned: look=game cells). Pinned offline: 220 cells, both clients.
Not proven offline: a real saved file's reset point and backups through the login's step order (shoulderheightdefault.lua runs the real steps on a pretend saved file, not the game).
