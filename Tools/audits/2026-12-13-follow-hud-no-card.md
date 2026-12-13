# Follow HUD, welcome window and shared profiles: the changes since v2.1.55 that had no card (fix card)
Fix: nothing new; declares what 227c09ad, b8adafea, d4883ca3, 7f6bcc86 and 9f55c167 changed, so the next change on these cells is seen
Found by: checkup 2026-12-13
Code: Camera/ShoulderCam.lua (the Follow HUD), Profiles/Welcome.lua (the Shoulder Cam switch), Profiles/ShareCheck.lua (a shared pick's record)
Clients: both
Base: v2.1.55

## Before / after
- share-shape (9f55c167): a shared profile's record of which tabs its HUD pick turned on was taken; now left out.
- own-stop, own-stop-cast, player-stop (227c09ad): one wide frame held every following frame back, or the frames slid under your player frame; now each slides as far as it can beside it, 4 short of it. The cast bar is over from its first frame, where it slid from the middle before.
- welcome-frames (7f6bcc86, b8adafea): the welcome window's Shoulder Cam switch swapped Cinema's frames for the ones with the Personal Resource Display; now it only moves the camera.
- shoulder-floor (d4883ca3): the pet and stance bars on screen raise how low the frames may go to their top (145), as the action bars do.
- power-bars-dip (2dc6692b): your power crossing the Keep up share, the power bars snapped up or out; now they fade, as the player frame does.

## Who relies on the old behavior
- Players: told in those commits' subjects. Others: checked then.
- Tests that encode it: the four below, already as it is now.

## States (the matrix)
As each test lists them. (share-shape runs from its own card, the rest of its changed cells are declared there.)
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail
Test: Tools/offline/welcomeframesmatrix.lua forever
Test: Tools/offline/welcomeframesmatrix.lua retail
Test: Tools/offline/shoulderfloormatrix.lua forever
Test: Tools/offline/shoulderfloormatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| share-shape | value=hud-entry-rowok | taken | left out |
| share-shape | value=hud-picksonly | taken | left out |
| share-shape | value=hud-good | taken | left out |
| player-stop | mine=faded | swing timer all the way, the row 180, the alerts 180; yours gone, the row 180; garbage none | swing timer 4 short, the row 180, the alerts 180; yours gone, the row 180; garbage none |
| player-stop | mine=addon | swing timer all the way, the row 180, the alerts 180; yours gone, the row 180; garbage none | swing timer 4 short, the row 180, the alerts 180; yours gone, the row 180; garbage none |
| player-stop | mine=unsaid up | swing timer all the way, the row 180, the alerts 180; yours gone, the row 180; garbage none | swing timer 4 short, the row 180, the alerts 180; yours gone, the row 180; garbage none |
| player-stop | mine=shown | swing timer all the way, the row 180, the alerts 180; yours gone, the row 180; garbage none | swing timer 4 short, the row 180, the alerts 180; yours gone, the row 180; garbage none |
| player-stop | mine=unsaid game | swing timer all the way, the row 180, the alerts 180; yours gone, the row 180; garbage none | swing timer 4 short, the row 180, the alerts 180; yours gone, the row 180; garbage none |
| own-stop | layout=modern | 200 200 200 200; nearest -296 | 200 200 100 200; nearest 4 |
| own-stop | layout=chain | 200 200; nearest -233 | 113 113; nearest 54 |
| own-stop | layout=chain cast | 200 200; nearest -283 | 113 113; nearest 4 |
| own-stop | layout=chain gone | 200 200; nearest -233 | 163 163; nearest 4 |
| own-stop | layout=chain other | 200 200; nearest -233 | 163 163; nearest 4 |
| own-stop | layout=stack | 200 200; nearest -233 | 163 169; nearest 4 |
| own-stop | layout=beside | 200 200 200; nearest -158 | 153 169 175; nearest 4 |
| own-stop | layout=beside near | 200 200; nearest -158 | 153 153; nearest 2 |
| own-stop | layout=beside hidden | 200 200; nearest -158 | 153 169; nearest 4 |
| own-stop | layout=rows | 200 200 200; nearest -158 | 153 200 200; nearest 4 |
| own-stop | layout=over | 200 200; nearest -158 | 153 200; nearest 4 |
| own-stop-cast | side=right layout=modern cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 200, the others moved 0 |
| own-stop-cast | side=right layout=beside hidden cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 153, the others moved 31 |
| own-stop-cast | layout=beside hidden cast=first | the bar at 200, the others moved 0 | the bar at 153, the others moved 31 |
| own-stop-cast | layout=beside hidden cast=later | the bar at 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | layout=dropped cast=later | the bar at 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | layout=dropped cast=first | the bar at 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | layout=hidden higher cast=later | the bar at 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | layout=hidden higher cast=first | the bar at 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | side=right layout=hidden higher cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | side=right layout=dropped cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | side=right layout=stack alone cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 163, the others moved 31 |
| own-stop-cast | side=right layout=stack cast=none | the bar glides -0 to 200, the others moved 0 | the bar at 163, the others moved 31 |
| own-stop-cast | layout=stack cast=first | the bar at 200, the others moved 0 | the bar at 163, the others moved 0 |
| own-stop-cast | layout=stack cast=later | the bar at 200, the others moved 0 | the bar at 163, the others moved 0 |
| own-stop-cast | layout=stack alone cast=first | the bar at 200, the others moved 0 | the bar at 163, the others moved 0 |
| own-stop-cast | layout=stack alone cast=later | the bar at 200, the others moved 0 | the bar at 163, the others moved 0 |
| own-stop-cast | side=left layout=modern cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 200, the others moved 0 |
| own-stop-cast | side=left layout=beside hidden cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 153, the others moved 31 |
| own-stop-cast | side=left layout=hidden higher cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | side=left layout=dropped cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 153, the others moved 0 |
| own-stop-cast | side=left layout=stack cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 163, the others moved 31 |
| own-stop-cast | side=left layout=stack alone cast=none | the bar glides 0 to 200, the others moved 0 | the bar at 163, the others moved 31 |
| welcome-frames | frames=pure shoulder=off | pure > prd > standard | pure > pure > standard |
| welcome-frames | frames=prd shoulder=off | pure > prd > standard | pure > pure > standard |
| welcome-frames | frames=pure shoulder=on | prd > pure > standard | pure > pure > standard |
| welcome-frames | frames=prd shoulder=on | prd > pure > standard | pure > pure > standard |
| welcome-frames | frames=standard shoulder=off | cinelayout > cinelayoutprd > standard | cinelayout > cinelayout > standard |
| welcome-frames | frames=cinelayout shoulder=off | cinelayout > cinelayoutprd > standard | cinelayout > cinelayout > standard |
| welcome-frames | frames=cinelayoutprd shoulder=off | cinelayout > cinelayoutprd > standard | cinelayout > cinelayout > standard |
| welcome-frames | frames=cinelayoutprd shoulder=on | cinelayoutprd > cinelayout > standard | cinelayout > cinelayout > standard |
| welcome-frames | frames=standard shoulder=on | cinelayoutprd > cinelayout > standard | cinelayout > cinelayout > standard |
| welcome-frames | frames=cinelayout shoulder=on | cinelayoutprd > cinelayout > standard | cinelayout > cinelayout > standard |
| shoulder-floor | gamebars=shown addon=none vehicle=off small=stance | floor=60 room=190 | floor=145 room=105 |
| shoulder-floor | gamebars=shown addon=none vehicle=off small=pet | floor=60 room=190 | floor=145 room=105 |
| shoulder-floor | vehicle=on small=stance | floor=130 room=120 | floor=145 room=105 |
| shoulder-floor | vehicle=on small=pet | floor=130 room=120 | floor=145 room=105 |
| shoulder-floor | addon=ellesmere vehicle=off small=pet | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=flareui vehicle=off small=stance | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=bartender vehicle=off small=stance | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=flareui vehicle=off small=pet | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=elvui vehicle=off small=pet | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=bartender vehicle=off small=pet | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=ellesmere vehicle=off small=stance | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | addon=elvui vehicle=off small=stance | floor=100 room=150 | floor=145 room=105 |
| shoulder-floor | gamebars=hidden addon=none vehicle=off small=pet | floor=0 room=250 | floor=145 room=105 |
| shoulder-floor | gamebars=hidden addon=none vehicle=off small=stance | floor=0 room=250 | floor=145 room=105 |
| power-bars-dip | power=over move=power-crosses | comes up at once | comes up |
| power-bars-dip | power=under move=power-crosses | goes out at once | goes out |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Dev/StyleGameOffTest.lua | the Cinematic layout switch: Nameplates and Unit Frames Style pages | turned on | left off | the user, 2026-12-13 ("Yes, update them") |

## Risk
low: tests only.
