# Shoulder Cam: a lost form read with the form's buff on keeps your size (fix card)
Fix: a druid in Cat Form was sized as their caster form for ~6 s when the game's form read went to none with no model change (run q0c16)
Found by: perf run q0c16, 2026-12-02 (shoulder: "form: 1 -> nil, waiting for the model", then "no model event in 0.4 s, going by form nil"; Cat Form casts failing "You are in shapeshift form" meanwhile); the user: "Build the fix"
Code: Camera/ShoulderCam.lua: ModelForm, ModelSwapped, FormBuffOn (FORM_BUFF, formHeld)
Clients: both
Base: HEAD

## Before / after
- Before: when the form read changed and no model change came within SWAP_WAIT (0.4 s), the Shoulder Cam went by the
  read: a read of no form while still in Cat Form sized you as your caster form (offset 1.70 for the cat's 0.92: you
  further aside) till the read came back.
- After: then, if the form you were in still has its buff on (Cat Form, bear, dire bear, Ghost Wolf, named plainly by
  the game), your size stays that form's till the read comes back, the buff goes or the model changes. A real change
  is as before: every one seen (runs qbd4c, q10ba) came with the model's change within 0.2 s, which goes by the read at
  once. A form not in the list, or a buff answer not plain, as before.

## Who relies on the old behavior
- Players: druids and shamans in those forms; nothing else changes.
- Other features: ns.ShoulderModelKey / ns.ShoulderModelScale (the calibration page, the debug commands) show the held
  form while held.
- Other addons: none.
- Tests that encode it: Tools/offline/shoulderformread.lua (its old checks unchanged: new checks added),
  Tools/offline/shoulderghostwolf.lua (unchanged, passes).

## States (the matrix)
Form read and buff: in a form with its buff; read lost with the buff on (held, and 5 s on); the read back; a real
leave (the buff gone); held then a model change; the buff not readable plainly. Both clients. The new checks fail on
the code before (2 of them: the held ones) and pass after. The driver and follow matrices, unchanged.
Test: Tools/offline/shoulderdrivematrix.lua forever
Test: Tools/offline/shoulderdrivematrix.lua retail
Test: Tools/offline/shoulderfollowmatrix.lua forever
Test: Tools/offline/shoulderfollowmatrix.lua retail

## Meant to change
None of the matrices' cells (the form read is checked in shoulderformread.lua's new checks).
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none (checks added, none changed) | | | | |

## Risk
low: druids and shamans in those four forms. A real leave with no model change at all and the old form's buff still
on (none seen) would keep the form's size till the buff goes. Not proven offline: the game naming the buff plainly
on Forever (the formhold test's first verdict checks it in game); why the read was lost in q0c16 (not known: four runs
since didn't bring it back).
