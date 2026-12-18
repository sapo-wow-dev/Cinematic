# Left list: a mark where the open section ends

Mock: Tools/left-list-section-end-mock.html (open in a browser; five looks, two lists). Nothing built.

## Ask
A subtle border after the last line of the section you are in (Camera: Shoulder Cam, Auto Cams) so you see where it stops and Atmosphere starts.

## Where it lives
Options.lua, the left-list painter: `menu.PaintArrows` runs `menu.PaintGuides(button, category, ours, shown)` on every line it draws. Guides today are textures kept on each line (`button.cineGuides`, `menu.GuideBar`): the spine, ticks, elbow. The new mark is one more kept texture on a line (`button.cineEnd`), same pattern as `button.cineElbow`.

## What it does
- The mark goes at the bottom edge of the LAST DRAWN line of a top-level group: the last child, or if that child is open, its last child, and so on (`lastDrawn` in the mock). Not under the group's own line, not under a folded line's hidden kids.
- Default: only the group the shown page is in (the user said "the section you are in"). Option in the mock for every open group.
- Look A (recommended): a 1 px gold hairline from the spine's x to the right edge, alpha 0.38 fading to 0. Same gold as the guides, so it reads as part of them. B turns the spine into the rule with the rounded foot (reuses `ListElbow`). C adds a very faint band behind the group. D is a flat short rule.
- Nothing is drawn for a folded group, a group with no page shown inside it (default), Cinematic's own top line, or lines of other addons.

## Work
1. In `PaintArrows`, once per paint (not per line): find the top group on the path to `shown` (walk `GetParentCategory` until the parent is Cinematic's root), then its last drawn line by walking `GetSubcategories` while `IsExpanded()`. Keep as `menu.endLine`.
2. In `PaintGuides`: if `category == menu.endLine`, make or reuse `button.cineEnd` (1 texture, gradient via `SetGradient`), place it on the line's bottom edge, at least one screen pixel thick like `GuideBar`. Else hide it. Reused buttons must hide it (the list pools lines).
3. Look as a Style choice? Not now: one look, no setting, nothing saved. If the user picks B/C/D after the mock, same code with other textures.

## Tests
- Offline: extend the Menu Lab (`build.py --menu-all`) left-list drawing, or the existing guides check in Tools/offline, with: mark under Auto Cams with Camera open and Auto Cams shown; under the nested last line when the last child is open; none when the group is folded; none on a pooled line reused for another page; one mark only (not one per group) in "only mine".
- In game (Forever, CineMode on): one self-running /cine debug test that opens Camera, shows Auto Cams, checks `button.cineEnd` is shown on the Auto Cams line only, folds Camera, checks it is hidden, one shot opened and reviewed.

## Performance
Per paint (every 0.15 s while Settings is open, and after clicks): one walk of at most ~20 categories, no tables if done with a loop and upvalues; per line one comparison. One texture per pooled line, made once, kept; no per-frame code, no game API beyond calls the painter already makes. Hidden when the Settings window is closed (the painter only runs while it shows).

## Existing players
No new saved keys, no setting changes. Not a What's new entry (a visual touch on an existing list).

## Not known
- Whether the game's pooled lines clip a texture drawn on the bottom edge (the guides already draw to height+1, so likely fine: to check in the offline drawing and the in-game shot).
- How it looks at the other UI scales and on the gamepad list (the gamepad's list is separate, `ns.PadRescan`): to check before building.
