# Welcome: the Cinematic layout no longer changes the nameplates' or your cast bar's look (fix card)
Fix: the welcome window's Cinematic layout picked the Cinematic themes of the nameplates and your cast bar and turned their Style pages on; it does neither now
Found by: the user 2026-12-13 ("our cinematic layout turns on nameplate cinematic theme right?", "lets disable that", and asked about the cast bar: "Yes, stop it too")
Code: Profiles/Welcome.lua: OldLooksOff (was ApplyPlateTheme, ApplyCastTheme), LayoutPagesOff (LayoutPagesOn gone), SET.layout
Clients: both (the nameplates only on forever)
Base: 04a8aa7f

## Before / after
- Before: layout on picked both Cinematic themes and turned the Nameplates (Forever) and Unit Frames Style pages on (marked if they were off); off put The game's back while unedited.
- After: layout on leaves all of it alone. What an old version's window marked stays until the layout goes off, then The game's, as before. Unmarked, it may be your own pick: it stays. Cinema's frames (which nameplates show when) still go with the layout.

## Who relies on the old behavior
- Players: the layout on from the window. Updating changes nothing; only flipping the switch does. Whoever had a page on before the layout has no mark for it: that Cinematic theme now stays with the layout off.
- Other features: none but this window reads the mark.
- Other addons: none.
- Tests that encode it: below.

## States (the matrix)
The looks (off, yours, an old window's, those edited, ones marked on another profile) x Enable Style as the layout goes on x as it goes off, both clients.
Test: Tools/offline/welcomestylepagesmatrix.lua forever
Test: Tools/offline/welcomestylepagesmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| welcome-style-pages | look=off | * | * |
| welcome-style-pages | look=yours | * | * |
| welcome-style-pages | look=otherprofile | * | * |
| welcome-style-pages | look=windowedit | * | * |

look=window (an old version's window dressed them) must not change.

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/welcomeforever.lua | layout: nameplates' theme | Cinematic on, The game's off | left alone | user 2026-12-13: "lets disable that" |
| Tools/offline/welcomeforever.lua | layout: your cast bar's theme | Cinematic on, The game's off | left alone | user 2026-12-13: "Yes, stop it too" |
| Tools/offline/welcomestylepagesmatrix.lua | both pages with the layout on | on | left alone | both |
| Dev/WelcomeWinTest.lua | steps platetheme, casttheme | Cinematic with the layout on | left alone | both |

## Risk
low: settings no longer written. Not run in game.
