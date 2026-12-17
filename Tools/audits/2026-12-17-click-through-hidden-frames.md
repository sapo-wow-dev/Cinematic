# Frames: hidden or fading-in frames take no clicks, every group (fix card)
Fix: In CineMode a frame hidden by CineMode, or by a Mouseover group turned Off (the Quest tracker's, 2026-12-17), still took clicks; only the action bars let them through, and only at alpha 0.
Found by: player case (the user, 2026-12-17: "if i disable a mouseover group i can still click it in cinemode")
Code: Frames.lua: ns.UpdateEntryClicks, ClicksWanted, FindClicks, ns.QueueClicksWalk, CLICK_SKIP, CLICKS_WALKS; SetEntryAlpha and the frames pass call it unchanged
Clients: both
Base: d48f7a14

## Before / after
- Before: only the action bars (bars, sidebars) stopped taking clicks, and got them back the moment alpha passed 0. Every other hidden frame (Quest tracker, Buffs, Player, Target, Party, Chat, Cooldowns, cast bar...) was clickable while invisible, and a frame fading in was clickable at 5%.
- After: hidden (alpha 0), fading in (under the alpha it fades to) and fading out to hidden take no clicks, in every group but the left-out ones; the frame takes them again once it has arrived at its target, or is at full alpha. Hover still brings frames up (worked out from the cursor's place, not mouse events).

## Who relies on the old behavior
(`python -I Tools/audit.py refs UpdateEntryClicks CLICK_GROUPS EntryClicksBack`, read every hit: Frames.lua, Dev/PerfTest.lua, Tools/offline/clickswalkmatrix.lua, the 2026-12-10 and 2026-12-11 cards.)
- Players: nothing saved changes (no new key, no migration). What they see: a hidden frame no longer clickable, e.g. the Quest tracker with its Mouseover group Off, the buffs, the chat window, the unit frames out of a fight. A player who clicked an invisible frame on purpose (right-click the hidden player frame to open its menu) loses that until it is up.
- Other features: hover reveal (cursor box probe, not frame events: unchanged); Opacity while hidden keeps its clicks (hiddenFloor); Edit Mode keeps them; a fight's start gives them all back (protected), the first pass after it takes them off again.
- Other addons: addon frames in managed groups ("addon:..." rows) are walked the same way; an addon frame that turns its own clicks off stays as it set it (only ones taking clicks are turned off and given back).
- Tests that encode it: Tools/offline/clickswalkmatrix.lua (the walk cap 2 -> 6, see below); Dev/PerfTest.lua clickswalk (now times every faded group); audits 2026-12-10-hidden-alpha-tab-switch and 2026-12-11-cf-follow-keeps-alpha (read: they pin alpha, not clicks).

## States (the matrix)
Dimensions: group (15 groups tried, 9 left out), alpha vs target (hidden, fading out, fading in, nearly there, arrived, full, a share of 0.5), Opacity while hidden floor, Edit Mode, fight, secret-curve entry, region entry (Texture/text), a child made later, a child the game turned off itself, many hidden at once (the walk cap).
Test: Tools/offline/clickthroughmatrix.lua forever
Test: Tools/offline/clickthroughmatrix.lua retail
(140 cells: group x fade x Opacity while hidden x Edit Mode. The walk cap, regions, fights and the timer are in Tools/offline/clickthrough.lua, 117 plain checks on each client; it is no matrix, so no Test: line.)
In game: Dev/ClickThroughTest.lua (/cine debug clickthrough), q9020 passed 6 of 6, Forever 2026-12-17.

## Meant to change
Every hidden or fading-in frame in a walked group, in CineMode or with its row Off: clicks off. Left out on purpose and unchanged: prd, prdpower, prdmana (no clicks of their own), waypoint, gamepadreticle, minimap and its header (hundreds of pins, own sweep), the raid tiles (fade by their parts), frames drawn from the secret curve, region entries (Textures, text).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| click-through | fade=hidden faint=no editmode=off | clicks on | clicks off |
| click-through | fade=fadingout faint=no editmode=off | clicks on | clicks off |
| click-through | fade=fadingin faint=no editmode=off | clicks on | clicks off |

(19 cells per client: the bars and sidebars were already off at 0, so hidden changes for the other 5 groups, and fading in and out for all 7.)

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/clickswalkmatrix.lua | "faded: every button's clicks off after 9 passes, N bars walked a frame" and the layout-change walk bound | at most 2 bars walked a frame | at most 6 (CLICKS_WALKS; 2 left 25 of 45 hidden frames unwalked 15 s after CineMode came on, q4d24) | OK'd by the user 2026-12-17 ("Yes, OK'd") |

## Risk
medium: more frames pass through the walk (132 faded frames, 668 taking clicks; 1.66 ms and 5.84 KB one pass, q22f6; the 6-per-frame cap costs up to about 1.8 ms in a frame, not measured in game). Pinned offline: every state above, plus a Texture entry and 20 frames hidden at once. In game only: fights (offline only), Edit Mode (offline only), the unit frames and chat on a different character, a quest block nested deeper than one level made under a hidden tracker (found only by its parent's child count). Not covered: nameplates, Vision widgets, cards and tooltips were not audited.
