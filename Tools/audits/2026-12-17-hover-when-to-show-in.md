# Hover Groups: the When button became the group's Show in row (fix card)
Fix: A group's "Any time / Only out of combat / Only in combat" button is replaced by the Show in row every page has (Always, Fights and Places dropdowns, a CQL rule).
Found by: the user, 2026-12-17 ("the anytime is an old relic", "modern show in row with the dropdowns and the cql option")
Code: Frames.lua: ns.HoverGroupWorks, ns.HoverGroupRowKey, ns.CarryHoverWhen, the frames pass (groupOn), ns.IsCineShowOn, ns.RuleFactsFor; Migrations.lua; UI/Why.lua; Options.lua (the page)
Clients: both
Base: HEAD while it's staged

## Before / after
- Before: group.when nil / "calm" / "combat", read by the pass as `group.when ~= offWhen`.
- After: the same answers from the group's row "hover:<id>": "calm" = rule "not combat", "combat" = rule "combat", nil = Always. The rule reads the fight alone (ns.RuleFactsFor "hover:"), as the old When did (not the Calm Timer). Raid Frame Manager's default (was when = "calm") is ns.RULE_DEFAULTS "not combat".

## Who relies on the old behavior
- Players: every saved group with a when: live settings, each saved profile and each reset point are migrated once (Migrations.lua hoverWhenV1) to the exact rule; a group still carrying a when (a shared string from an old version, profiles saved later) is carried the first time it is asked (ns.CarryHoverWhen). A copy of the groups that has the Raid Frame Manager with no when (Any time) gets an empty rule so the new default does not apply to it.
- Other features: Why window text (UI/Why.lua), the debug prints, CopyHoverGroups.
- Other addons: none.
- Tests that encode it: hoverstaymatrix (when="combat" now a rule).

## States (the matrix)
when none/calm/combat x fighting / out of combat x migrated / carried; every profile shape.
Test: Tools/offline/hoverwhenmatrix.lua forever
Test: Tools/offline/hoverwhenmatrix.lua retail

## Meant to change
No cell changes: the new answer must equal the old for every when and fight state.
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: pinned offline in every cell. Not proven offline: the page drawn in game (Menu Lab only) and the Calm Timer between fights (the old test did not read it either).
