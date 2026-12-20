# Frame scan: a secret frame name is left alone (fix card)
Fix: the frame scan compared and searched frame names that can be secret, which errors (five stop the addon).
Found by: audit 2026-12-20 (Tools/audits/2026-12-19-secret-names.md, N1-N3)
Code: Frames.lua: AddFrame, ScanTopLevelFrames, ScanAddonFrames
Clients: both
Base: b15ca7ae

## Before / after
- Before: a frame on screen with a secret name errored the scan, again every few seconds.
- After: that frame is left as its addon or the game drew it; the scan goes on to the rest.

## Who relies on the old behavior
- Players: none; a plain name takes the same path as before.
- Other features: AddFrame's callers get false for a secret name, as for any frame left alone.
- Other addons: a row's `match` function (unnamed frames) is not asked about a secret-named frame.
- Tests that encode it: scanlistmatrix.lua, scantopmatrix.lua (unchanged).

## States (the matrix)
site (top-level look, row pattern, row function, row name list) x name (wanted, other, secret, none).
Test: Tools/offline/secretscanmatrix.lua forever
Test: Tools/offline/secretscanmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| secret-scan | name=secret | error | left |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a frame whose name is secret behaves differently, and it errored before. Not proven offline: a
secret name used as a table key (the stand-in accepts it), and which real frames answer secret.
