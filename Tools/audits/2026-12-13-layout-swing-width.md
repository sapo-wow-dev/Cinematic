# Cinematic layout: the swing timers narrow again, in the game's stack (fix card)
Fix: on WoW Forever the Cinematic layout's weapon swing timers came out 426 wide, the game's width; till 2.1.55 ours had them 213
Found by: the user 2026-12-13: "the previous cinematic layout reduced the width of weapon swing timer and we undid that. can we fix that"
Code: Profiles/Layouts.lua: DESIGN, Untouched, ApplyDesign
Clients: forever (retail makes no layout)
Base: 63cd4386

## Before / after
- Before: 38c40d20 (never released) took out the swing timers' rows to leave their place to the game (the user: "dont touch PRD, swing timer. cast bar"). Their width sat in the same rows and went with them; its commit, card and ledger don't mention it.
- After: three rows with the width alone, no place: the game still stacks them, 213 wide. Only for a timer in the game's place at the game's width: one the player moved, or gave a width of their own, on the layout ours is made on stays theirs.

## Who relies on the old behavior
- Players: none on 2.1.55 (theirs is narrow already). A layout already made stays as it is till Regenerate.
- Other features: LooksOurs (known as ours) counts rows with a place only: the same 18. The lift (ns.LayoutStack) reads the timers' width as it is, and the game places the stack again as it changes one (EditModeSwingTimerSystemMixin:UpdateFramePositions): a narrower one reaches fewer bars. The Follow HUD reads each frame's rect.
- Other addons: none.
- Tests that encode it: welcomeforever.lua wants no swing timer row at all (below). barsonlykit.lua wants their place left to the game: still so.

## States (the matrix)
The layout it's made on (Modern, Classic, yours: untouched, main hand 100 wide, moved, taller, no timers in it) x made new, a login with ours there (wide, or a 2.1.55 copy), Regenerate on each.
Test: Tools/offline/layoutswingmatrix.lua

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| layout-swing | how=new | * | * |
| layout-swing | how=again | * | * |
| layout-swing | how=again-old | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/welcomeforever.lua | layout: what it lists | 19 rows, no swing timers | 22: the swing timers too, their width alone, no place | the user 2026-12-13: "Yes, width only" |

## Risk
low: only as a layout is made or regenerated. In game (qb0ec): the width kept, all three timers still in the stack, the stack 10 over the bars. Not seen: a narrow timer drawn in a fight.
