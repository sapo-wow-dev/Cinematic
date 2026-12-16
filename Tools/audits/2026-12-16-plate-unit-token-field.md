# Quest glow and Total RP 3: read the plate's unit from its frame too (fix card)
Fix: on Forever, plates have no namePlateUnitToken (secret probe q6b2f, nil 98 of 98), so Quest glow's lock and soft-plate hide, and Total RP 3's line hiding, saw no unit and did nothing.
Found by: review Tools/token-field-review.md (2026-12-16)
Code: Visions/QuestGlow.lua: LockedPlate, UpdateHiddenSoftPlate (UnitOf moved above them); Support/TotalRP3.lua: UpdateNamePlateSubText hook
Clients: forever (retail has the field: reads unchanged, not known if retail lacks it)
Base: HEAD before this commit

## Before / after
- Before (Forever): the glow's 2 s / 5 yd lock was never found, so the glow followed each soft-target pick; the soft plate was not refreshed by the glow's own hold; with TRP3 and the title/guild ticks on, TRP3's own two lines showed with ours.
- After: unit from namePlateUnitToken, else UnitFrame.unit. Plates that had the field read the same value as before.

## Who relies on the old behavior
- Players: Forever players with Quest object glow on (the lock now works as designed, nothing saved changes), TRP3 users with the Names ticks (off by default).
- Other features: Effects asks ns.SoftPlateHidden itself (unchanged).
- Tests that encode it: trp3support.lua checks 1-33 unchanged; softtargetfight, softtargetheldkit pass.

## States (the matrix)
Dimension: plate shape (field set / frame unit only), by client. Test: Tools/offline/questglowunitof.lua forever|retail, Tools/offline/trp3support.lua check 32b.
Before: the frame-only cells FAIL (LockedPlate nil, no refresh; 32b lines stay shown). After: all PASS; field-set cells PASS both.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| questglowunitof | shape=frame-only | nil / no refresh | plate found / refreshed |
| trp3support 32b | shape=frame-only | lines shown | lines hidden |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: Forever plates only, same value source order as 44 other sites; not seen in game (offline only). trp3support checks 17/18 fail in this checkout with and without this change (not from it; not looked into).
