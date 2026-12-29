# Game Settings: Undo of Use ours and Keep yours (fix card)
Fix: undone on a setting you had changed yourself, Cinematic's value stood in place of yours
Found by: release review v2.1.81
Code: GameSettingsPage.lua: PickAll; Core.lua: ns.PutBackYourChange
Clients: both
Base: 526ca76f

## Before / after
- Before: a row "Changed by you" while Cinematic uses it. Undo knew only kept or not, so it picked Use ours: after Use ours nothing came
  back, after Keep yours your value was written over.
- After: your value stands again, "Changed by you", as before the click; the Cooldown Manager's and the personal resource's own mark too.

## Who relies on the old behavior
- Players: none; Undo on this page is new in v2.1.81.
- Other features: "Use ours for all" and "Keep yours for all" are the same step, row by row.
- Other addons: none.
- Tests that encode it: none (gamesettingsedit.lua, undo.lua pass as they were).

## States (the matrix)
How the setting stood (ours in use, changed by you, kept as yours), the button, undone or undone and redone. Each: the game's value, kept
or not, and what goes back as Cinematic lets go.
Test: Tools/offline/undopicksmatrix.lua forever
Test: Tools/offline/undopicksmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| undo-picks | before=changed after=undo | 0, then 5 | 5, then 5 |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one button's Undo, on rows changed by you. Not proven offline: the Cooldown Manager's and personal resource's switches (their mark is
put back; the stand-in has no profile that wants them on).
Cost: a click.
