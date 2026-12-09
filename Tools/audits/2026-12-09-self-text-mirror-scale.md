# Text on You: a mirrored text cut mid-pop no longer comes back popped (fix card)
Fix: with motion The game's and a look of ours (Size not 1, or our font or edge), a crit pops by scale; cut mid-pop (At most, the board cleared) its text went back to the pool at the popped scale, and the next message on it showed that big
Found by: audit 2026-12-09
Code: Style/SelfTextStyle.lua: Show (the mirror's scale)
Clients: both
Base: c596ff50

## Before / after
- Before: a mirrored crit at our look pops by SetTextScale (MirrorStep). Retired before its pop ends (At most texts
  reached, the board cleared when the setting changes), the text kept that scale; Show's mirror path set it back only
  for the game's exact look, and the mirror's board has no other place that sets scale. The next hit drawn on that
  text showed up to twice its size for its whole life.
- After: Show sets a mirror's text back to scale 1 (either look) when it isn't already, and keeps that known, so a
  text reused at 1 isn't set again.

## Who relies on the old behavior
(`python -I Tools/audit.py refs SetTextScale atScale MirrorStep`, read every hit.)
- Players: only with motion The game's and Size not 1, or a font or edge of ours, crits on, and At most reached or a
  setting changed mid-crit. Nobody relies on the stale size.
- Other features: the screen's and the preview's boards (Update) still ask the scale afresh for each new text
  (atScale nil); unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/selftextstyle.lua section 18 ("Size 2 uses our font at 60", "and pops by
  scale": unchanged); Tools/offline/selftextmirrormatrix.lua (no prior text: unchanged).

## States (the matrix)
selftextmirrormatrix.lua's states (what the game's new text gives, motion, Size, a hit or a crit), each after a crit
on the mirror's board cut mid-pop by At most 1: that crit at Size 1 (the game's font calls) or Size 2 (ours, popped by
scale). 80 cells a client. Outcome: where the next message is drawn, its scale 0.5 s on, unread and dropped counts.
Test: Tools/offline/selftextmirrorscalematrix.lua forever
Test: Tools/offline/selftextmirrorscalematrix.lua retail
Test: Tools/offline/selftextmirrormatrix.lua forever
Test: Tools/offline/selftextmirrormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| selftext-mirror-scale | read=read motion=game size=2 msg=hit prior=lookcrit | mirror scale=1.80 unread=+0 dropped=+0 | mirror scale=1.00 unread=+0 dropped=+0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one more cheap call (SetTextScale(1)) per mirrored message only when its text isn't at 1, nothing per frame.
Only players on a look of ours with The game's motion could see the old size. Not proven offline: the game's own
SetTextScale on a reused FontString (the stand-in records the value). Ledger question Q9 in
Tools/tests/self-text-mirror.md.
