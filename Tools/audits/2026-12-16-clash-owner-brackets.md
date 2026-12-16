# Conflicts: the clash finder names addons again (fix card, B67)
Fix: the game writes stack lines as "[Interface/AddOns/X/File.lua]:50:". The reading since v2.1.51 kept the closing bracket on the file name, so the finder's own hook lines were counted as Cinematic's code and no other addon was ever named or handed a frame. Conflicts.lua OwnerOf and the new Who changes it log read the bracketed form.
Found by: a player's report (B67), commit 30071362
Code: Conflicts.lua: OwnerOf (ns.ClashOwnerOf)
Clients: both
Base: 30071362^

## Before / after
- Before: with the game's bracketed stack lines (file=brackets) or a quoted string form (file=string), the hook's own lines were taken for Cinematic's, so a plain addon caller (theirs, the game then theirs, a library in their folder then theirs) named no one.
- After: the hook's lines are passed over in both forms; the first addon folder left names the caller. Same answers as before for the bare form and for ours-then-theirs.

## Who relies on the old behavior
- Players: rows already saved in db.clashesFound stay; only new findings change, and now an addon that fights the fade is named and followed, as the Conflicts page says.
- Tests that encode it: Tools/offline/addonclash.lua and clashownermatrix.lua now use the game's stack form (changed in the same commit, the user's OK in its message).

## States (the matrix)
Hook lines (none, the wrappers, the wrappers while profiling), the callers, / or \ paths, the file forms (bare, brackets, string). Client both.
Test: Tools/offline/clashownermatrix.lua forever
Test: Tools/offline/clashownermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clash-owner | hook=profiling file=brackets | nil | * |
| clash-owner | hook=profiling file=string | nil | * |
| clash-owner | hook=wrappers file=brackets | nil | * |
| clash-owner | hook=wrappers file=string | nil | * |

## Risk
low: a name is found where none was before; a frame an addon fights over goes to Theirs after two findings (as designed). Cost unchanged: one gmatch over the stack, at most 12 listened calls per flagged frame.
