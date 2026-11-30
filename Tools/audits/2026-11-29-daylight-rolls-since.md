# DaylightUI: players who already have the Loot roll row keep DaylightUI's window (fix card)
Fix: 9343955's once-only update set the Loot roll window row to Ours for every install from before, but the row shipped in v2.1.35 and v2.1.36 at Theirs: players who ran those would see their roll window switch to Roll Vision's on this update
Found by: release review 2026-11-29 (v2.1.37, the merged release-fixes-v2.1.36 branch)
Code: Migrations.lua: the daylightRollsOursV1 step, ns.RunMigrations (ranSinceRollsRow)
Clients: both
Base: 3626e3a

## Before / after
- Before: a player on v2.1.35 or v2.1.36 with DaylightUI's Skins on and no pick on the row has DaylightUI's roll
  window; after updating, Roll Vision's window plays and DaylightUI's is held hidden, unasked.
- After: the update runs only for installs from v2.1.34 or older (no nearbyEnemiesOffV1 mark, which v2.1.35 first
  saved, read before this load's steps). Those who ran v2.1.35 or v2.1.36 keep the row's default (Theirs). From
  v2.1.34 or older, fresh installs and picks made: unchanged.

## Who relies on the old behavior
(`python -I Tools/audit.py refs conflictPicks DaylightUI:rolls nearbyEnemiesOffV1 daylightRollsOursV1`)
- Players: those on v2.1.35/v2.1.36 with DaylightUI's roll window and no pick: keep what they have now.
- Other features: the Addon Conflicts page and login window (Conflicts.lua): the row stays unpicked for them, as
  in v2.1.35/36. nearbyEnemiesOffV1's own step: untouched (only read).
- Other addons: Support/DaylightUI.lua's row.
- Tests that encode it: Tools/offline/dlrollsmatrix.lua (a new install value, since; existing cells unchanged),
  card 2026-11-26-daylight-rolls-update.md (its cells unchanged).

## States (the matrix)
Fresh install, from v2.1.34 or older, or ran v2.1.35/36; the row unpicked, Theirs or Ours; DaylightUI's roll window
on or off; Roll Vision's window on or off; the client.
Test: Tools/offline/dlrollsmatrix.lua forever
Test: Tools/offline/dlrollsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| dl-rolls-update | install=since pick=none their=on rollWindow=on | rv=plays pick=ours | rv=aside pick=theirs |
| dl-rolls-update | install=since pick=none their=off rollWindow=on | rv=plays pick=ours | rv=plays pick=theirs |
| dl-rolls-update | install=since pick=none their=on rollWindow=off | rv=off pick=ours | rv=off pick=theirs |
| dl-rolls-update | install=since pick=none their=off rollWindow=off | rv=off pick=ours | rv=off pick=theirs |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one saved pick, only skipped. A v2.1.34-or-older player whose saved file somehow has nearbyEnemiesOffV1 (none
known: it was new in v2.1.35) would keep Theirs. Not proven offline: the real saved file of a v2.1.35 player (the
user's own runs: upgrade-check).
