# Buffs/debuffs: a debuff the aura change doesn't name brings the debuffs up (fix card)
Fix: out of a fight, a new debuff the game's aura change didn't name (a full aura refresh, or no update info) never brought the debuffs up
Found by: player case (the user, Hunter's Mark on a druid, Forever, 2026-12-03)
Code: Frames.lua: the UNIT_AURA (peeks) watcher, out-of-fight branch
Clients: both
Base: d72e5e8e^

## Before / after
- Before: out of a fight, a debuff brought the debuffs up only when the aura change named it (addedAuras, or an
  updated aura refreshed to full time). Told in a full refresh: nothing came up. Told with no update info: only a buff
  peek, which leaves the debuffs faded by design. Your debuff count going up was used only in fights.
- After: out of a fight, off a flight path, an unnamed change that raised your debuff count starts a debuff peek
  (and the "until gone" hold) if a debuff that counts (not ignored, not long) is on you. Named changes are as before.
  (As landed, d72e5e8e applied this to named changes too; the next card tightens it to unnamed ones, so an ignored
  debuff that is named never peeks.)

## Who relies on the old behavior
(`python -I Tools/audit.py refs StartDebuffPeek debuffPeekUntilGone gainedDebuff isFullUpdate`, every hit read.)
- Players: the old comment "the full refresh at login or zoning don't count". Login: the count before is unknown
  (nil), so no gain and no peek, as before; the PLAYER_ENTERING_WORLD hold covers debuffs already on you. Zoning:
  debuffs you keep don't raise the count; one gained at the zone line now comes up (meant: a new debuff).
- Other features: buff peeks unchanged (a no-info change still starts its buff peek, EitherHold). Flight paths and
  landing quiet return before this branch: unchanged (taxi=on cells). Fights take their own branch: unchanged.
- Other addons: none (no Support/ hits).
- Tests that encode it: Dev/BuffPeekDebuffTest.lua (stand-in peeks and a real debuff; untouched paths),
  Dev/Prerelease.lua (StartDebuffPeek directly), Tools/offline/debuffpeek.lua (new with d72e5e8e). Engine rule
  forever secrets-combat (UNIT_AURA payload plain out of combat): consistent.

## States (the matrix)
How the change is told (named / full refresh / no info), the debuff (counting / ignored / long), another counting
one already on you or not, gained or lost, in a fight or out, on a flight path or not, "Only after combat" (no fight
lately), "Keep them up until the debuff is gone". 576 cells.
Test: Tools/offline/debuffpeekmatrix.lua forever
Test: Tools/offline/debuffpeekmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| debuffpeek-change | how=full kind=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=full kind=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |
| debuffpeek-change | how=noinfo kind=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=noinfo kind=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |
| debuffpeek-change | how=full other=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=full other=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |
| debuffpeek-change | how=noinfo other=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=noinfo other=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |

| debuffpeek-change | how=named kind=ignored other=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=named kind=ignored other=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |
| debuffpeek-change | how=named kind=long other=counting change=gain fight=out taxi=off after=off gone=on | peek=no held=no | peek=yes held=yes |
| debuffpeek-change | how=named kind=long other=counting change=gain fight=out taxi=off after=off gone=off | peek=no held=no | peek=yes held=no |

The how=named rows: d72e5e8e also peeked for a named ignored or long debuff beside a counting one (it didn't ask
whether the change named its debuffs). Not meant: undone by the next card,
Tools/audits/2026-12-04-debuff-peek-named-ignored.md. (This card was written after d72e5e8e landed, in the /audit
the user asked for, 2026-12-04.)

The other=counting rows with kind=ignored or kind=long: an ignored or long debuff told without a name beside one that
counts also brings them up (only the count is known). The user's call, 2026-12-04: "Bring them up (Recommended)"
over scanning every aura change out of fights to tell them apart.

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: players with a debuff told in a full refresh or without update info, out of fights; such a debuff now brings the
debuffs up for the peek's time (and held with "until gone"). Pinned: every named change, losses, fights, flight
paths, "Only after combat", both clients (576 cells each). Not proven offline: which way the game actually tells
Hunter's Mark (the in-game peekdebuffs test logs it when a hunter marks you), and whether zoning sends a full
refresh with a debuff gained at the zone line.
