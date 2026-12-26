# The music demos (the Audio row's eye, the shelf's Music) and your music volume (fix card)
Fix: with Pause when moving on, a demo played while you walked left the game's music volume at or near 0, for good
Found by: the checkup, 2026-12-26 (v2.1.74 to 2cc59e6c). OK'd by the user 2026-12-26: "Fix all"
Code: Atmosphere/Music.lua: ns.UpdateMusic; AtmosphereDemos.lua begin/stop; Profiles/ShowMe.lua StartMusicDemo/StopMusicDemo
Clients: both
Base: a7982f2ad338636016aa39660db76a524814ab65

## Before / after
- Before: CineMode's music went on beside the demo: it took the demo's fade for the volume you'd set, and kept it.
- After: CineMode's music waits while a demo has the music; your volume is what it was.

## Who relies on the old behavior
- Players: none.
- Other features: the death song, the fight's mute and scene music wait the seconds a demo lasts; a fight ends a demo anyway.
- Tests that encode it: atmospheredemos, musichooksmatrix, musicstackmatrix, musicvolume: unchanged.

## States (the matrix)
Which demo, your music on or off, the Audio page on or off, CineMode, the demo stopped or run to its end, walking or not.
Test: Tools/offline/musicdemomatrix.lua forever
Test: Tools/offline/musicdemomatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| music-demo-forever | demo=atmoAudio music=off page=on ends=itself walking=yes | * | music=0 volume=0.40 kept=0.40 |
| music-demo-retail | demo=atmoAudio music=off page=on ends=itself walking=yes | * | music=0 volume=0.40 kept=0.40 |
| music-demo-forever | demo=atmoAudio music=on page=on ends=stopped walking=yes | * | music=1 volume=0.40 kept=0.40 |
| music-demo-retail | demo=atmoAudio music=on page=on ends=stopped walking=yes | * | music=1 volume=0.40 kept=0.40 |
| music-demo-forever | demo=audio music=off page=on ends=itself walking=yes | * | music=0 volume=0.40 kept=0.40 |
| music-demo-retail | demo=audio music=off page=on ends=itself walking=yes | * | music=0 volume=0.40 kept=0.40 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only while a demo plays. The game's own slider snap while a demo fades isn't in the offline copy.
