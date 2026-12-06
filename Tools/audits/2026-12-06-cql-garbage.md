# Rules: the elite words and the cast check make no garbage (fix card)
Fix: with a rule naming elite11, elite28 or elite40, each look (four a second) asked the game for a new list of plates; ns.CastingRuleOn lowered and searched every rule's text each frame of a cast
Found by: audit 2026-12-06 (CQL: how the Show in rows' words are checked)
Code: Frames.lua: ElitesNear (EliteUnits: PlateParts.lua's kept ns.plateMarkCheck.units), ns.CastingRuleOn (castNamed, kept per text)
Clients: both
Base: 17015527

## Before / after
- Before: ElitesNear walked C_NamePlate.GetNamePlates() (a new table each look); CastingRuleOn ran text:lower() and two finds on each rule each frame you cast.
- After: ElitesNear walks the plate units the plate marks already keep from NAME_PLATE_UNIT_ADDED / REMOVED (put right from the game's list at each loading screen); CastingRuleOn finds a rule's cast word once per text. Same answers.
- ns.perfOld.elitePlates, ns.perfOld.castRule: as before.

## Who relies on the old behavior
- Players: none see a change.
- Other features: Core.lua's fade (a cast a rule names counts as a fight) reads CastingRuleOn: same answers.
- Other addons: none.
- Tests that encode it: none; garbagecut.lua (16) is new.

## States (the matrix)
No answer changes: the event-facts matrix's cells stay as they are, and garbagecut.lua (16) checks the same answers old and new, and the garbage and the lowering gone.
Test: Tools/offline/eventfactsmatrix.lua forever

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the kept units are the same set the plate marks walk (tested 2026-12-04, garbagecut (15)). A rule's text edited is a new text, searched once.
