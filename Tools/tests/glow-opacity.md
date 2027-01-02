# A glowing button keeps its Opacity (B360): test ledger
Goal: with Action Bar Style's Opacity under 100%, a button another addon detaches from its bar while it glows (Glowing Bars) is at that same Opacity once the glow is over, however often.
Code: FadeDetached.lua (ns.DetachedWriting, ns.OwnAlpha), Style/ActionBarStyle.lua (KeepOpacity, SetOpacity), and the same guard in Frames.lua (unit frame parts), Conflicts.lua, Style/Class/ClassKit.lua, Style/MinimapStyle.lua. Test: Dev/DetachedFadeTest.lua step opacity; offline Tools/offline/glowopacity.lua.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the Opacity go on again each glow? | both | YES before the fix: 0.64 0.51 0.41 0.33 0.26 0.21, or 0 at once with our look refreshed in the glow | glowopacity.lua on the old code (23 fail) |
| Q2 | Is it gone with the fix, in every order? | both | YES offline, 41 checks | glowopacity.lua |
| Q3 | The same on the game's real ActionButton1, its bar hidden by its row's key? | forever | YES: 0 while hidden, 0.80 after each of 4 glows, 0 errors | run 1 (q92e2) |
| Q4 | Is this what the player has (Opacity under 100%)? | forever | open | their /cine log |

## Plan tree
Q3 yes: done. Q3 no: the step's lines say which write came last; fix by it. Not covered: Glowing Bars itself (not installed; a stand-in addon makes its two calls), a fight, Retail.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q92e2) | 2027-01-02 | /cine debug detached opacity (Forever 71619, druid 46) | Q3 | Q4: only the player can say |
