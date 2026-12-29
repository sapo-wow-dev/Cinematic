# Settings Undo: a Mouseover group's first key (fix card)
Fix: undoing a later edit left a group's first Hide/show key bound to nothing
Found by: release review v2.1.81
Code: UI/Undo.lua: EditsPartOf, BindingEdit; Options.lua: Bind; UI/ShowMouse.lua: the Hide/show key's keep
Clients: both
Base: 526ca76f

## Before / after
- Before: a group gets a key id as its first key is set. The id was no part of that step, so the next edit's step held it: Undo of that
  edit took the id away. The key stayed bound, to no group. An earlier edit undone and redone did the same.
- After: the id is part of the key's step, and stays as the key is undone (a group with an id and no key, as after a right-click). Redo
  makes sure of it before the key.

## Who relies on the old behavior
- Players: none; Undo on every page is new in v2.1.81.
- Other features: the Pin row and the scene keys bind through the same function: no id to make, nothing changes for them.
- Other addons: none.
- Tests that encode it: none (undo.lua's keys pass as they were).

## States (the matrix)
The groups (the defaults, or the player's own copy); what's done on the page: the key alone, another setting before or after, the group
renamed first, undone and redone.
Test: Tools/offline/undohoverkeymatrix.lua forever
Test: Tools/offline/undohoverkeymatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| undo-hover-key | walk=key, other, undo | dead key | works |
| undo-hover-key | groups=own walk=name, redo | dead key, named | works, named |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only Undo and Redo after a group's first key. Not proven offline: the game's own key list.
Cost: one compare of the settings a key set on a settings page (what a click there costs already).
