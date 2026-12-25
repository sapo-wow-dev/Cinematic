# v2.1.74: the matrix cells that changed since v2.1.73 on purpose (declaration only: no code fix)
Fix: none. The release's matrices compare this release's new pages and settings with v2.1.73, where they weren't there yet.
Found by: release v2.1.74 (prerelease, "audit matrices vs v2.1.73"); the user 2026-12-25, "OK, all of them".
Code: none
Clients: both
Base: v2.1.73

## Before / after
- The nameplates' tabs are one Style page (ac50a0ed): its preview, its search results ("aura" finds the Buffs/Debuffs page now) and Forever's raises are there.
- Its picture of a plate is smaller since the page's larger text (c497b79c).
- Teleport Vision's portal shows on every Hearthstone and teleport, with no scene playing (34a13444).
- Follow while moving keeps its hold in a fight (1414ee9f).
- A kind of nameplate's own values and Yours are new (ac50a0ed), each profile's own.

## Who relies on the old behavior
- Players: the changes above are what they see; each was flagged in the release review.
- Other features: none known.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| findrank-top | query=aura | * | Buffs/Debuffs [Buffs/debuffs] (page) |
| findrank-top | query=auras | * | Buffs/Debuffs [Buffs/debuffs] (page) |
| teleport-cast-end | client=forever | never shown | * |
| teleport-cast-end | client=retail | never shown | * |
| plate-marks-raise-forever | client=forever | Nameplate Layout | Nameplate Style |
| inert-atmosphere | part=teleport state=picked cine=on | * | cost=timer seen=portal=shown bar=faded |
| lazypage-fail | page=Nameplate Marks | no page | * |
| plate-fit-size | page=style | no preview | * |
| plate-fit-size | page=look | no preview | * |
| plate-fit-size-retail | page=style | no preview | no game plate |
| move-follow-stop | paused=no event=fightstep | let go | held |
| plate-own-profile | what=a kind's height | none | 1.5 |
| plate-own-profile | what=yours on=A again | none | 2 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/movefollowstopmatrix.lua | a fight, a step in it | let go | held | the user 2026-12-25 |
| Tools/offline/platefitsizematrix.lua | the Style page's plate | scale 1.66, 1.31 | 1.17, 0.92 | the user 2026-12-25 |
| Tools/offline/findrankmatrix.lua | hide tooltip; zone card; rep | Tooltips [Cursor Hide]; Zone [Card Settings]; Repeats: [Emote Vision Settings] | Show or hide tooltips [CineMode]; Zone [Card Vision]; Reputation [Card Vision] | the user 2026-12-25 |
| Tools/offline/stylestudiocolorskit.lua | the Colors table's step | run | retired with the table (ac50a0ed) | the user 2026-12-25 |

## Risk
low: declarations and tests only.
