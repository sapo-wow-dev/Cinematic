# v2.1.68: the matrix cells that changed since v2.1.67 on purpose (declaration only: no code fix)
Fix: none. The release's matrices compare the two new fix cards' tests with v2.1.67, where the features they pin weren't there yet.
Found by: release v2.1.68 (prerelease, "audit matrices vs v2.1.67"); the user 2026-12-19, "Declare, ship now".
Code: none
Clients: both
Base: v2.1.67

## Before / after
- EllesmereUI 3D portraits now follow their frame's alpha (e42a3666); before, the face kept EllesmereUI's own value.
- Health and mana both secret: the frame goes by the higher of the two (ce8abc2f); before, by health alone.

## Who relies on the old behavior
- Players: the changes above are what they see; each is flagged in the release review.
- Other features: none known.

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| eui-portrait | theirs=1 | 1 | * |
| eui-portrait | theirs=half | 0.5 | * |
| eui-portrait | theirs=secret | secret | * |
| threshold-clamp | clamp=taken spec=both | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: declarations only.
