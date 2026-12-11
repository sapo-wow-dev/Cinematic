# Party and raid frames: a part detached or re-set by another addon while hidden stays hidden (fix card)
Fix: a grey box was left where a hidden party frame was, with BetterBlizzFrames' solid party background on (two players)
Found by: player case (Papyrus, then a second player, 2026-12-11)
Code: Frames.lua: FadeLooseParts (now in a do block with its part hooks), ns.LoosePartDetached; FadeDetached.lua: OnIgnore
Clients: both
Base: HEAD

## Before / after
- Before: with BetterBlizzFrames' "Change Party Frame Alpha" and its solid background on (both its defaults), a party frame Cinematic hid could leave its background up as a grey box. Our list of a party or raid frame's parts that ignore its alpha was made once, at its first fade: a background BetterBlizzFrames detached after that (a member who joined while the row was hidden) was never in it. And one in it that BetterBlizzFrames set back to 1 at a range update stayed at 1 until our next write; back up, its own alpha was lost (put back to what it had at the fade).
- After: a part detached inside a hidden party or raid frame joins its list and hides at once; a listed part another addon sets while hidden keeps that as its own alpha, with the fade put back on top at once, and gets it back when the frame comes back.

## Who relies on the old behavior
(`python -I Tools/audit.py refs FadeLooseParts looseParts cinematicAlpha LoosePartDetached`, every hit read.)
- Players: nobody wants the box; no setting, default or built-in profile reads these.
- Other features: FadeLooseParts' callers (SetEntryAlpha for raidplayers/raidpets, the let-go at Frames.lua's entry removal) unchanged in what they pass. part.cinematicAlpha keeps its meaning (FadeDetached.lua's Detached() skips such parts, as before). Effects.lua's plate cinematicAlpha is on plate unit frames, a separate thing. Heal Vision's raid outline (raidoutlinematrix) unchanged: PASS.
- Other addons: BetterBlizzFrames (the case). Any addon that sets a raid tile part's alpha while hidden now has it held hidden; its value is kept and handed back.
- Tests that encode it: none pinned the old order. Dev/DetachedFadeTest.lua bbfhide (q874c) proves it on retail.

## States (the matrix)
When the part is detached (before the tile fades, after, never), what the addon writes while faded (nothing, 1, 0.5), the tile's fade (hidden 0, dimmed 0.5), the client.
Test: Tools/offline/looseparttilematrix.lua forever
Test: Tools/offline/looseparttilematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| loose-part-late-detach | detach=after write=none fade=hide | hidden=1.00 back=1.00 | hidden=0.00 back=1.00 |
| loose-part-late-detach | detach=after write=none fade=dim | hidden=1.00 back=1.00 | hidden=0.50 back=1.00 |
| loose-part-late-detach | detach=after write=one fade=hide | hidden=1.00 back=1.00 | hidden=0.00 back=1.00 |
| loose-part-late-detach | detach=after write=one fade=dim | hidden=1.00 back=1.00 | hidden=0.50 back=1.00 |
| loose-part-late-detach | detach=after write=half fade=hide | hidden=0.50 back=0.50 | hidden=0.00 back=0.50 |
| loose-part-late-detach | detach=after write=half fade=dim | hidden=0.50 back=0.50 | hidden=0.25 back=0.50 |
| loose-part-late-detach | detach=before write=one fade=hide | hidden=1.00 back=1.00 | hidden=0.00 back=1.00 |
| loose-part-late-detach | detach=before write=one fade=dim | hidden=1.00 back=1.00 | hidden=0.50 back=1.00 |
| loose-part-late-detach | detach=before write=half fade=hide | hidden=0.50 back=1.00 | hidden=0.00 back=0.50 |
| loose-part-late-detach | detach=before write=half fade=dim | hidden=0.50 back=1.00 | hidden=0.25 back=0.50 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only party/raid frames' parts that ignore the frame's alpha while the frame is hidden or dimmed by Cinematic. Cost: one SetAlpha (and SetAlphaFromBoolean) hook per such part, idle while its frame is up; FadeDetached's shared SetIgnoreParentAlpha hook does one next() when no tile is faded, up to three parent lookups when one is. Proven on retail in game (q874c: each background taken into the list at once, no box in the shots, 0 errors). Not proven in game on Forever (dropped by the user: same code, no client branch; Forever's secret alpha reads as 1 in Own()). Not offline: SetAlphaFromBoolean on a part (hooked the same way as SetAlpha).
