# FlareUI: a bar it hides while CineMode holds it doesn't flash as CineMode lets go (fix card)
Fix: FlareUI reads our 0, finds the bar already hidden and writes nothing, so we kept the full alpha it wanted before (B300).
Found by: release audit v2.1.80
Code: Support/FlareUI.lua: AfterFader (SettledDown)
Clients: both (FlareUI itself is Forever's only)
Base: 21aee042

## Before / after
- Before: a bar on FlareUI's own Show (out of fights, say) that turned to hidden under CineMode came up full, up to 1 s, as CineMode let go.
- After: it stays hidden.

## Who relies on the old behavior
- Players: FlareUI's only. Nothing saved.
- Other features: ns.SetOwnAlpha, right after ns.SyncFrameAlpha, as Arrived does.
- Other addons: members with their own apply, the damage meter and bars whose buttons another addon took (FlareUI_FadeAlpha) are left out: FlareUI keeps their value itself.
- Tests that encode it: flaresyncmatrix, flaresyncreal, flareclickmatrix, flarehover (kept).

## States (the matrix)
FlareUI's real fader (the installed copy): its speed; it wants the bar hidden or shown while we hold it at 0.
Test: Tools/offline/flaresyncreal.lua forever
Test: Tools/offline/flaresyncreal.lua retail

## Meant to change
Only these cells may change.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| flare-held-hide | wants=hidden | own 1.0, up to 1.0 as we let go, then 1.0 | own 0.0, up to 0.0 as we let go, then 1.0 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one walk over its few groups on each of its condition checks (5 to 20 a second, only while its loop runs), no garbage. Needs FlareUI installed to run the test (SKIP without).
