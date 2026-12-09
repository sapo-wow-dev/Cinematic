# Text on You: a message the mirror can't use is drawn, not lost (fix card)
Fix: with motion The game's, a message whose start couldn't be worked out (secret values, no CombatTextFont) was drawn by no one while the game's own text is hidden; and a message the game dropped (its 20 up) was dropped for every motion, not only The game's
Found by: audit 2026-12-09
Code: Style/SelfTextStyle.lua: Show (the mirror's branch), Draw
Clients: both
Base: a7d9970f

Two findings in one card: both are what Draw and Show do with a message the mirror can't use (the game's new
text read, then its start, then which board), on one matrix.

## Before / after
1. Unread start (MirrorStart nil: the game's spacing or offset secret, its startY secret, no CombatTextFont for the twin)
   - Before: the text went back to the pool, counted (stats.mirrorUnread), and nothing drew it. The game's own text is
     at alpha 0 while ours draw (HideGame): that hit, heal or alert was gone from the screen.
   - After: still counted; drawn on the screen's board with the worked-out "game" motion (GameStart/GameAt), as a
     message with no new text to read ("none") already is.
2. The game drew none (TheirNew "dropped": its 20 up)
   - Before: dropped whatever the kind's motion. A kind on Up, Down, Arc or Pop (ours, not the game's) lost the
     message too, though ours has its own At most.
   - After: dropped only when the kind's motion is The game's (mirrored: the game drew none, so none of ours); any
     other motion draws it on the screen's board.

## Who relies on the old behavior
(`python -I Tools/audit.py refs mirrorUnread SelfTextMirrorBoard mirrored TheirNew`, read every hit.)
- Players: motion The game's is the default (2026-12-09); on Forever qf469/q7dd4 read every value plain (17
  mirrored, 0 unread), so case 1 is a fallback, seen only if a value turns secret or the font is missing. Case 2:
  only players with a kind on another motion while the game has 20 texts up.
- Other features: stats.mirrored (Dev/SelfTextStyleTest.lua step 6) still counts only texts on the mirror's board
  (Draw now checks the text is a mirror's); stats.mirrorUnread counted as before; stats.dropped no longer counts case
  2's non-game motions (read by the page's chips as a count, no expectation of it).
- Other addons: none (Support/: 0 hits).
- Tests that encode it: Tools/offline/selftextstyle.lua section 18 ("20 up, the game drops the new one, so do we":
  motion The game's, unchanged; "none to read, the worked-out motion draws it": unchanged).
  Tools/tests/self-text-mirror.md: q7dd4's "0 unread" unchanged. Dev/SelfTextStyleTest.lua step 6: unread must be 0
  (unchanged).

## States (the matrix)
What the game's new text gives (read, secret spacing, no CombatTextFont, no list, dropped), the look's motion (The
game's, Up), Size (1: the game's font calls; 2: ours), a hit or a crit. 40 cells a client. Outcome: where it's drawn
(mirror, screen, nothing), its scale 0.5 s on, the unread and dropped counts it added.
Test: Tools/offline/selftextmirrormatrix.lua forever
Test: Tools/offline/selftextmirrormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| selftext-mirror | read=secret motion=game | nothing unread=+1 dropped=+0 | screen scale=1.00 unread=+1 dropped=+0 |
| selftext-mirror | read=nofont motion=game | nothing unread=+1 dropped=+0 | screen scale=1.00 unread=+1 dropped=+0 |
| selftext-mirror | read=dropped motion=up | nothing unread=+0 dropped=+1 | screen scale=1.00 unread=+0 dropped=+0 |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only when the mirror can't be used (no case seen in game: q7dd4 0 unread), or a kind on another motion with the
game's 20 up. The drawn fallback is the worked-out motion every preview and "none" message already uses. Cost: none
per frame; one extra Part read per message (MotionOf), the fallback a second Show only when unread.
Not proven offline: a real secret value or missing CombatTextFont in game (none seen); the worked-out motion's place
beside the game's (q8677: 52.5 drop measured, others not). Ledger question added to Tools/tests/self-text-mirror.md.
