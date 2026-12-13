# Welcome: the Cinematic layout leaves Auto-hide UI and Exit CineMode's places alone (fix card)
Fix: the welcome window's Cinematic layout switch no longer turns Auto-hide UI on, nor unticks Exit CineMode's dungeons, raids, PvP, battlegrounds, party and raid group
Found by: the user 2026-12-13 ("cinematic layout seems to apply autohide UI"; the fix: "Yes, build it")
Code: Profiles/Profiles.lua: ns.ApplyPart, ns.SlotPartMatches (keep); Profiles/Welcome.lua: FRAMES_KEEP, FramesCine, ApplyFrames, SET.fade
Clients: both
Base: 4cc9b500

## Before / after
- Before: the layout, on or off, wrote a whole UI Auto Fade choice, so every setting any of its choices sets went to its default: fadeUI on (the switch still drawn off), the six places unticked. With Auto-hide UI off the window didn't know its own frames: the layout off left them behind, and retail's switch read off at the next opening.
- After: those seven are never written by the layout or by Auto-hide UI's rewrite of its frames, nor asked about when the window reads whether its frames are on.

## Who relies on the old behavior
- Players: nobody on purpose. A saved setting isn't changed: one turned on by this stays on till switched off (no telling it from a pick).
- Other features: Customize's UI Auto Fade choices pass no keep: as before.
- Other addons: none.
- Tests that encode it: none.

## States (the matrix)
Fourteen orders of the two switches and a reopening x the places ticked or not, both clients.
Test: Tools/offline/welcomefadelayoutmatrix.lua forever
Test: Tools/offline/welcomefadelayoutmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-fade-layout | solo=on | * | * |
| welcome-fade-layout | clicks=FL | * | * |
| welcome-fade-layout | clicks=FLO | * | * |
| welcome-fade-layout | clicks=FLL | * | * |
| welcome-fade-layout | clicks=FLOL | * | * |
| welcome-fade-layout | clicks=FLF | * | * |
| welcome-fade-layout | clicks=FLFL | * | * |
| welcome-fade-layout | clicks=LFO | * | * |
| welcome-fade-layout | clicks=LFL | * | * |
| welcome-fade-layout | clicks=LFOL | * | * |

## Expectations changed
None.

## Risk
low: seven settings no longer written. In game: welcomewin fadealone.
