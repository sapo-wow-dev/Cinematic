# Conflicts: the clash finder doesn't blame an addon for our own SetAlpha (fix card)
Fix: the clash finder named the first non-Cinematic, non-Blizzard_ folder anywhere in the SetAlpha stack, so when our own code (a Show/OnShow hook putting the fade back) was the caller, the addon whose Show set it off further down was blamed
Found by: audit 2026-12-10 (checkup)
Code: Conflicts.lua: OwnerOf (ns.ClashOwnerOf), read by OnListenedAlpha
Clients: both
Base: a918ded0

## Before / after
- Before: addon X shows a frame CineMode fades; our Show hook sets its alpha back; the listening hook's stack has our Frames.lua line above X's: X was named. Twice named, the frame went to Theirs for good (saved in db.clashesFound), a chat line blamed X, CineMode stopped fading it.
- After: the hook's own lines (Checks.lua Stack, Conflicts.lua OnListenedAlpha, Profiler.lua's ns.Profiled wrapper and Run, Modules.lua's TimedHook wrapper) and lines with no folder are passed over, then Blizzard_ folders; the first folder left names the caller, and if it's ours (Cinematic, CinematicDev...) no one is named. An addon calling SetAlpha itself is still named as before.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ClashOwnerOf OwnerOf clashesFound`, read every hit.)
- Players: rows already saved in db.clashesFound stay (nothing forgets them); only new findings change.
- Other features: OnListenedAlpha is the only caller; Found/ClashRow unchanged.
- Other addons: an addon whose frame our hook puts back is no longer blamed for it.
- Tests that encode it: Tools/offline/addonclash.lua "owner: their folder" (OURS .. GAME .. THEM named OtherFader): changed, the user's OK below. Engine rule forever.playerframe.setalpha-hook-names-caller's rule text: reworded, same OK. Dev/AddonClashTest.lua's stand-in addon calls SetAlpha itself (named, unchanged).

## States (the matrix)
Our hook's lines above the callers (none, the wrappers, the wrappers while recording), the callers (theirs; the game then theirs; ours then theirs; ours, the game, theirs; the game, ours, theirs; a CinematicDev file then theirs; ours only; the game only; a library in another addon's folder; an empty/secret stack), / or \ paths. Client both.
Test: Tools/offline/clashownermatrix.lua forever
Test: Tools/offline/clashownermatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| clash-owner | callers=oursThenTheirs | OtherFader | nil |
| clash-owner | callers=oursThenGameThenTheirs | OtherFader | nil |
| clash-owner | callers=gameThenOursThenTheirs | OtherFader | nil |
| clash-owner | callers=devThenTheirs | OtherFader | nil |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/addonclash.lua | owner: their folder (now "owner: ours above the game and theirs names no one") | OtherFader | nil | the user 2026-12-10: "Yes, change it" |
| Tools/engine/rules/ui-frames.lua | forever.playerframe.setalpha-hook-names-caller: rule text | reads the first folder that isn't Cinematic's or a Blizzard_ one | passes over the hook's own lines and Blizzard_; ours first names no one | the user 2026-12-10: "Yes, change it" |

## Risk
low: an addon that calls SetAlpha through one of our functions (rare) is no longer named; a real fight where our code sits between two of their calls still names them on their own calls (NAMED_TWICE out of LISTEN_CALLS 12). Cost: one gmatch over the stack (two captures a folder line, at most ~20 lines), as before; at most 12 listened calls per flagged frame per session, never in play otherwise. Not proven offline: real debugstack lines in game (the matrix's hook lines are built from the code's files and the stand-in's format; rule forever.playerframe.setalpha-hook-names-caller says the folder path shows); retail's stack not tested.
