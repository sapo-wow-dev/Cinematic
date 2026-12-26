# Action Bars' look: one addon dresses the buttons (fix card)
Fix: FlareUI's button frames and ours were drawn together; Masque switched ours off even with none of the game's buttons.
Found by: a look at how other skinning addons guard themselves, 2026-12-26; the user: "build all four, including the masque change"
Code: Style/ActionBarStyle.lua: ActionBarsSkinnedBy, RefreshActionBarStyle, Dress; Style/ActionBarPage.lua: the note; Support/FlareUI.lua: a conflict row
Clients: both
Base: b39bd657

## Before / after
- Before: two frames on each button with FlareUI's action bars on; no look of ours with Masque loaded for other addons' buttons; ours left on when another addon took the buttons over.
- After: FlareUI's frames or ours, by its Addon Conflicts row (Theirs unless picked), and always FlareUI's while it has built bars of its own, which ours can't reach; ours stays off only while Masque skins the game's buttons; ours comes off when it's taken over.

## Who relies on the old behavior
- Players: with Masque and none of the game's bars in it, and a look picked on Action Bars: that look now shows (the user's OK above). With FlareUI's bars on: ours goes until they pick Ours
- Other features: Style Studio's Action Bars note, the Action Bars page's note, cooldown shape
- Other addons: Masque, FlareUI, Dominos
- Tests that encode it: actionpage's Masque check, through its own stand-in

## States (the matrix)
The addon and its state, FlareUI's row, the page (our look, off, the game's look), ours on the buttons first or not.
Test: Tools/offline/barsskinnedmatrix.lua forever
Test: Tools/offline/barsskinnedmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| bars-skinned-by | skin=alone before=no page=on | game | ours |
| bars-skinned-by | skin=barsOff before=no page=on | game | ours |
| bars-skinned-by | skin=alone before=yes page=off | ours | game |
| bars-skinned-by | skin=alone before=yes page=game | ours | game |
| bars-skinned-by | skin=barsOff before=yes page=off | ours | game |
| bars-skinned-by | skin=barsOff before=yes page=game | ours | game |
| bars-skinned-by | skin=bars before=yes | ours | game |
| bars-skinned-by | skin=dominos before=yes | ours | game |
| bars-skinned-by | skin=flare page=on pick=ours | both | ours |
| bars-skinned-by | skin=flare page=on pick=unset | both | flare |
| bars-skinned-by | skin=flare page=on pick=theirs | both | flare |
| bars-skinned-by | skin=flareOwn page=on | both | flare |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: players with Masque loaded see their picked look appear. Seen in game on Forever (run q2223): FlareUI's own bars, Masque's group on, off and on. Not seen: FlareUI's frames on the game's own buttons. Masque's group switched on or off mid-session is taken up at the next refresh.
