# Roll Vision: the Popup location of settings saved before its new default (fix card)
Fix: switching to, resetting to, restoring or importing a profile saved while Popup location's default was Down (under the rolls) moved Roll Vision's panels to Right
Found by: checkup 2026-12-11 (56aefde9's default change)
Code: Migrations.lua: ns.RollPlaceOld, ns.RollPlaceOldForOld (the rollPlaceOldV1 step); Profiles/Share.lua: defaultsSince 20261212, ns.ReadSharedProfile
Clients: both
Base: 4d3bd9ac

## Before / after
- Before: 56aefde9 made Right the default Popup location. The live settings kept theirs, but a saved profile, reset point, backup, deleted profile or shared code from before, which left Down out because it was the default, came back as Right. So did live settings from before v2.0.87, which had no Popup location.
- After: those come back Down, as they were. A place picked always stays. A new install, a profile picked fresh, a Reset with no reset point, and one saved or shared after the update with none get Right.

## Who relies on the old behavior
(`python -I Tools/audit.py refs rollPlace defaultsSince`, read.)
- Players: none on a release: 56aefde9 isn't released. The developer's own saved copies with no Popup location, saved since it, become Down once (can't be told from older ones).
- Other features: Profiles.lua Load (switch, Reset, restore, import, a character's own profile), Options.lua's Popup location dropdown and its Customize ticks, RollWindow.lua RollPlace: all read the value, unchanged. The older conversion of rollSeparate and rollBeside (MigrateRollQuality, Migrations.lua:128) runs first, and only on the live settings and saved profiles: reset points, backups and codes with those ticks get what they said here.
- "(changed)" on the Profiles page: compares the live settings with the profile's base, so a built-in left untouched with Down reads (changed), as it does since 56aefde9 and as the other kept defaults do (Vertical offset, the Cards rows). It's true: a Reset would move the panels to Right. Not changed here.
- Other addons: none.
- Tests that encode it: none (Tools/offline/sharecardtabsmatrix.lua and shareolddefaultsmatrix.lua write their own defaultsSince and don't read Popup location; run, unchanged).

## States (the matrix)
saved: none, each place, the two older ticks. path: the live settings, a new install, a saved profile, a built-in's saved copy, a character's own at login, a reset point then Reset, a backup, a deleted profile, a code from v2.1.52, an undated code, a code made now, a profile saved after the update, one picked fresh, a Reset with no reset point.
Test: Tools/offline/rollplacedefaultmatrix.lua forever
Test: Tools/offline/rollplacedefaultmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| roll-place-default | saved=none path=live | right | down |
| roll-place-default | saved=none path=profile | right | down |
| roll-place-default | saved=none path=builtin | right | down |
| roll-place-default | saved=none path=character | right | down |
| roll-place-default | saved=none path=point | right | down |
| roll-place-default | saved=none path=backup | right | down |
| roll-place-default | saved=none path=deleted | right | down |
| roll-place-default | saved=none path=code2152 | right | down |
| roll-place-default | saved=none path=codeold | right | down |
| roll-place-default | saved=tickapart path=point | right | separate |
| roll-place-default | saved=tickapart path=backup | right | separate |
| roll-place-default | saved=tickapart path=deleted | right | separate |
| roll-place-default | saved=tickapart path=code2152 | right | separate |
| roll-place-default | saved=tickapart path=codeold | right | separate |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: runs once on saved data, writes one setting only where there is none. 98 cells pinned, both clients.
Not proven offline: the game's own login with a real saved file (the matrix runs the real steps, switch, Reset, restore and import on pretend saved settings).
