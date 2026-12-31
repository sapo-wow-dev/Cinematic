# Class themes: hidden parts as your target's class changes (fix card)
Fix: a unit frame part you hid could flash for a frame, and a frame no longer worn kept the hidden check awake
Found by: release review (v2.1.82's, 2026-12-30)
Code: Frames.lua: ns.LetGoClassParts, ns.HideClassParts, ns.ApplyUnitFrameParts; Style/Class/ClassFrames.lua: HideAgain, Wears
Clients: both
Base: c30b1389

## Before / after
- Before: the new class's frame drew the part till the next frame's pass; the old frame's part counted as hidden for good.
- After: hidden at once; the old frame's let go.

## Who relies on the old behavior
- Players: a part with a rule about the new target can fade in, as the game's own does.
- Other features: FramesPassWanted and the tick's mouse watch ask ns.AnyUnitPartHidden: they rest again. The Hover groups' owner and part are claimed as a pass does.
- Other addons: none found.
- Tests that encode it: none: parthold, heldparts*, unitparts* and ticklookmatrix run as they were.

## States (the matrix)
The portrait's row, and what goes on: a class not worn yet, one worn before, Class off.
Test: Tools/offline/themestwo.lua forever release
Test: Tools/offline/themestwo.lua retail release

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| class-parts-swap | portrait=hidden then=new-class | * | worn hidden, new hidden, old let go, nothing held after |
| class-parts-swap | portrait=hidden then=class-worn-before | * | worn hidden, new hidden, old let go, nothing held after |
| class-parts-swap | portrait=hidden then=class-off | * | worn hidden, new gone, old let go, nothing held after |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: the pass is shared by everyone who hides unit frame parts; it only notes what it hid. Only our own regions get an alpha. Not run in game.
Cost: one table write a part a pass, two small tables a frame once; about 15 lookups as the class changes. It lets the frames' pass rest again.
