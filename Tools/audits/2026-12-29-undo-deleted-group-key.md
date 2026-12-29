# Settings Undo: a deleted Mouseover group's key (fix card)
Fix: Undo of a deleted group, or of the page's Reset, brought the group back without its Hide/show key (B314)
Found by: release review v2.1.81
Code: UI/Undo.lua: EditForgets, PutLost, Look, Replay; Frames.lua: ForgetHoverKey
Clients: both
Base: 240b794e

## Before / after
- Before: deleting a group unbinds its key. That was no part of the step, so Undo gave the group back with no key.
- After: the keys go with the step. Undo binds them again, unless the key was bound to something else since. Redo unbinds them.
  In a fight, where the game refuses key changes, the step stays and chat says so.

## Who relies on the old behavior
- Players: none; Undo on every page is new in v2.1.81.
- Other features: a profile switch also forgets groups' keys: it makes no step, and the keys noted are dropped.
- Other addons: none.
- Tests that encode it: none (undo.lua and groupkey.lua pass as they were).

## States (the matrix)
The groups (the defaults, or the player's own copy); a key set, then the group deleted or the page reset; undone, redone, undone twice;
the key bound to something else in between.
Test: Tools/offline/undohoverkeymatrix.lua forever
Test: Tools/offline/undohoverkeymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| undo-hover-key | walk=key, delete, undo | no key | works |
| undo-hover-key | walk=key, reset, undo | no key | works |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Undo and Redo after a delete or a reset. Not proven offline: the game's own key list, and Undo pressed in a fight.
Cost: one GetBindingKey a group deleted on a settings page.
