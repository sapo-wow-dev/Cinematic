# Welcome: the Shoulder Cam swaps Cinema's frames to Cinema's twin (fix card)
Fix: with the welcome window's Cinematic layout on and Cinema's own UI Auto Fade picked (Almost always, or its Shoulder Cam twin), flipping the Shoulder Cam wrote the layout switch's twin, which has no Ultra responsive nameplates: Cinema's Smart Style rows went unticked
Found by: checkup 2026-12-09 (Tools/checkups.md, 9ec7bfbb..df77aa38)
Code: Profiles/Welcome.lua: ApplyFrames
Clients: both (Forever and retail: the layout row shows on both since 0f5e0d82)
Base: 43cdb6b2

## Before / after
- Before: a player on Cinema's frames (or the Shoulder Cam profile's) opens the welcome window, the Cinematic layout reads on, they flip the Shoulder Cam: Smart Style's rows (target arrow, Normal NPC fade...) go unticked and Customize's UI Auto Fade card says Custom.
- After: the flip swaps Cinema's Almost always and its Shoulder Cam twin (pure <-> prd), its Smart Style rows kept; the switch's own frames still swap with their own twin.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ApplyFrames FramesCine cinelayoutprd`, every hit read.)
- Players: only those with Cinema's or the Shoulder Cam profile's frames who flip the Shoulder Cam in the welcome window with the layout on. Nothing saved depends on the old swap.
- Other features: FramesCine reads all four parts as the layout on (unchanged); Customize's frames card.
- Other addons: none.
- Tests that encode it: Tools/offline/welcomeforever.lua's layout case (the switch's own twins and "Cinema's picked before, switched on keeps it": unchanged). No ledger, no engine rule.

## States (the matrix)
The frames picked before (pure, prd, cinelayout, cinelayoutprd, standard) x the Shoulder Cam before (off, on); each cell the frames after the layout on, the Shoulder Cam flip, the layout off; both clients.
Test: Tools/offline/welcomeframesmatrix.lua forever
Test: Tools/offline/welcomeframesmatrix.lua retail

## Meant to change
Only these cells may change; any other changed cell fails `audit.py diff`. Cell = the pairs a cell must have.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-frames | frames=pure shoulder=off | pure > cinelayoutprd > standard | pure > prd > standard |
| welcome-frames | frames=pure shoulder=on | cinelayoutprd > cinelayout > standard | prd > pure > standard |
| welcome-frames | frames=prd shoulder=off | cinelayout > cinelayoutprd > standard | pure > prd > standard |
| welcome-frames | frames=prd shoulder=on | prd > cinelayout > standard | prd > pure > standard |

## Expectations changed
Existing checks, ledger answers or rules whose expectation this fix changes (`audit.py oldtests`, the guard).
Each needs the user's OK before the commit, quoted here.
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only the welcome window, one click, players on Cinema's frames. Cost: unchanged (one choice's writes per flip). Not proven offline: the real window's refresh of the nameplates after the swap (the welcome-window ledger's layout step covers the switch's own twins).
