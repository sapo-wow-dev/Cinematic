# Follow HUD: everyone who has Cinematic keeps what they had (fix card)
Fix: with the Shoulder Cam off, the update turned Frames follow you off in existing players' settings; turning the Shoulder Cam on later, their frames stayed put
Found by: the user at the v2.1.56 release, 2026-12-13 ("make sure no existing users settings are changed")
Code: Migrations.lua: ns.FollowHudKeep, ns.FollowHudKeepForImport; Profiles/Profiles.lua: ns.ProfileChanged (IdleKept)
Clients: both
Base: 7e3f3a7a

## Before / after
- Before (b8adafea, never released): only those with the Shoulder Cam on kept it; off, the new default, off, was written over theirs.
- After: theirs as it was, the Shoulder Cam on or off. One last here before the setting came gets on, as v2.1.55 would have given. New installs: off, as before.

## Who relies on the old behavior
- Players: none, never released. The author's own saves ran the old update: theirs stays off where it was written.
- The Profiles page's "(changed)": a built-in nobody changed would have said so with the kept values; they don't count while the Shoulder Cam is off (checked in followhudkeep.lua).
- Other features: ns.FollowTextKeep runs after and unticks the Text on You row for everyone keeping the slide, so combat text stays where it was. The layout's lift and the rest ask for the Shoulder Cam on too: nothing with it off.
- Tests that encode it: followhudkeep.lua, changed below.

## States (the matrix)
Where it's kept (live, the other input's copy, saved profile, reset point, backup, deleted profile's backup, older shared code) x the Shoulder Cam on or off there x the value as saved.
Test: Tools/offline/followkeepmatrix.lua forever
Test: Tools/offline/followkeepmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| follow-keep | cam=off frames=unset | stay put | slide |
| follow-keep | cam=on frames=unset kept=live | stay put | slide |
| follow-keep | cam=off frames=on kept=live | stay put | slide |
| follow-keep | cam=off frames=on kept=other-input | stay put | slide |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/followhudkeep.lua | Shoulder Cam off: Frames follow you, every kept copy | the new default, off | as it was | the user 2026-12-13, "Keep their saved value" |

## Risk
low: the once-only update only, and it writes less than before. Not seen in game.
