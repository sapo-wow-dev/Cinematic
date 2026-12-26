# Visions: every page's live preview hides with its off card; Emote's Camp Benefits band lights its card (fix card)
Fix: only Damage Vision's preview hid with its page's off card (the rest sat over "<Vision> is off" when held at the page's top); Emote Vision's Camp Benefits band, listed once the game has Camp Benefits, was never watched
Found by: checkup 2026-12-11 (8e048f13..b8ef32a2)
Code: Visions/HealVisionFrames.lua: ns.RegisterVisionPreview (PreviewGated, FollowGates); Visions/DamageVision.lua: its own hook dropped (its Gated kept); Visions/EmoteVision.lua: MomentsGrid's Rebuild (heads.OnBand), the page's watch
Clients: both
Base: afa4a1ac

## Before / after
- Before: with Emote, Vitals, Quest, Roll or Duel Vision off, the page's off card came up but the live preview stayed shown, on top of it when pinned under the path bar. On Emote Vision, pointing at the Camp Benefits band (shown once you have Camp Benefits) kept the preview cycling instead of showing the Camp Benefits card.
- After: each preview hides while its page's off card is up (Damage still also with the game's Damage Meter off) and shows again with the page on; the Camp Benefits band lights its own card.

## Who relies on the old behavior
- Players: unreleased (the previews came in 99995329, after v2.1.51).
- Other features: Dev/HealAurasTest.lua's /cine debug vispreview reads ns.visionPreviews (entries unchanged; Damage's Gated kept). Heal Vision's preview isn't registered here: unchanged. Range Vision's (dev-only) registers too: gated the same way.
- Other addons: none.
- Tests that encode it: Tools/offline/healpreviewloopmatrix.lua (Heal's tick): unchanged.

## States (the matrix)
The preview (Damage, Emote, Vitals, Quest, Roll, Duel), its page's switch on/off, the switches painted; Emote's Camp Benefits there or not, the page refreshed; client.
(Its matrix, visionpreviewgatematrix.lua, was deleted with the old preview framework, 2026-12-25: each Vision's picture is its page's own now. No Test lines.)

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| vision-preview-gate | page=off | shown | hidden |
| emote-band-watch | camp=yes | not watched | watched, shown |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a preview hidden only while its page reads off (the off card's own rule); one hook, ~8 entries a paint, no garbage. Not proven offline: the pinned preview's place after it shows again (StylePopout's pin), and the hover in game; for the vision-previews ledger.
