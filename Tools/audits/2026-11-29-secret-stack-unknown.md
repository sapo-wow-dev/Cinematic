# Music and settings pages: a call stack the game won't show counts as unknown (fix card)
Fix: since be73dc9, ns.Stack gives "" for a secret call stack; the music watch took that "" for someone else's write (yours), and the settings page build took it for "no C code in between" and could stop there
Found by: release review 2026-11-29 (v2.1.37, commit be73dc9)
Code: Atmosphere/Music.lua: TraceMusicWrite, MusicSwitchedByPlayer; Options.lua: ns.PageBuildStep
Clients: both
Base: d656471

## Before / after
- Before: a music write made from inside a hook on the game's secret work (stack unreadable): Cinematic took it as your own switch and gave that back at logout, and forgot the music volume it had set itself. A settings page made ahead could stop (yield) at a spot it couldn't check, risking "attempt to yield across a C-call boundary".
- After: an unreadable stack isn't taken as yours: the music Cinematic gives back and the volume it knows stay as they were. The page build doesn't stop there (as with C code in between); it stops at the next spot it can check.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PageBuildStep MusicSwitchedByPlayer TraceMusicWrite musicKeep.own`)
- Players: nothing saved changes; savedCVars.Sound_EnableMusic is only no longer overwritten on an unknown write.
- Other features: the lazy settings pages (made ahead a few ms a frame); the music keep (deaths, cameras).
- Other addons: none.
- Tests that encode it: Tools/offline/gamepadpages.lua calls ns.PageBuildStep(true) (readable stack: unchanged); card 2026-11-25-atmosphere-idle-cost.md (Idle: untouched). No ledger or engine rule.

## States (the matrix)
The setting written (music on/off, music volume) and who wrote it (Cinematic, someone else, a secret stack), with the music held. The page build's stop isn't reachable offline (its job is local to Options.lua): a one-line change, `stack == ""` added to its "can't stop here" test.
Test: Tools/offline/musicstackmatrix.lua forever
Test: Tools/offline/musicstackmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| music-stack | setting=enable writer=secret | giveBack=0 own=0.3 | giveBack=1 own=0.3 |
| music-stack | setting=volume writer=secret | giveBack=1 own=nil | giveBack=1 own=0.3 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: needs a music write or a page build step from inside the game's secret work, rare. Pinned offline: every writer/setting cell, both clients. Not proven offline: ns.PageBuildStep with a secret stack (in game it skips that stop, as for C code: at worst a page takes a frame longer to make ahead).
