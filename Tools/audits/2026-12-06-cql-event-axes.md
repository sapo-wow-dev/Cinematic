# Rules: the value words read after their event, not each working out (fix card)
Fix: with a rule naming aura:, form:, subzone:, instance:, spec:, mount:, class:, race:, targetid: or window:, the rule facts read that axis from the game on every full working out (up to 10 a second), and made a string per true value plus a joined, sorted signature each time
Found by: audit 2026-12-06 (CQL: how the Show in rows' words are checked)
Code: RuleAxes.lua: the axes' events/unitEvents, the axes' event watch, ns.AxisWords, ns.AxisTest (a new value named reads its axis again)
Clients: both
Base: 17015527

## Before / after
- Before: every axis a rule names read each full working out; facts.axisSig made again each time.
- After: an axis with events read once, then after one of them or a loading screen, and on each working out for 0.5 s after; when a rule names a value it hadn't; or when no rule named it last time. aura: your UNIT_AURA and a fight's edges (in a fight, where the game won't say, it holds as before); form: UPDATE_SHAPESHIFT_FORM(S); subzone: the three ZONE_CHANGED events; instance: a new area; spec: spec and talent changes; mount: PLAYER_MOUNT_DISPLAY_CHANGED; class: and race: a loading screen only; targetid: PLAYER_TARGET_CHANGED; window: the interaction windows' show and hide. zone: (the map can change floors with no event we know) and camera: (ours) stay read each working out. facts.axisSig made again only when a set changed. The events don't cut the facts' hold short: UNIT_AURA comes many times a second in a fight.
- ns.perfOld.eventWords: every axis read each working out, as before; ns.perfOld.axisSets as before.

## Who relies on the old behavior
- Players: rules with value words (Show in rows' Edit rules, triggers' Only if).
- Other features: Frames.lua's ns.FramesWatch wakes the frames pass on a changed axisSig: still a string, still changes with any value.
- Other addons: none.
- Tests that encode it: Tools/offline/valuewords.lua changed its stubbed answers with no event (expectation change, below); garbagecut.lua (8) (the two sets an axis, last time's set, the same sig as fresh sets): passes unchanged.

## States (the matrix)
The states: the game's answer off or on as the cell starts, then nothing new or the answer flipped with its event (class: and race: never flip). A rule names the value in every cell.
Test: Tools/offline/eventfactsmatrix.lua forever
Test: Tools/offline/eventfactsmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| event-facts-aura | word=aura | * | * |
| event-facts-form | word=form | * | * |
| event-facts-subzone | word=subzone | * | * |
| event-facts-instance | word=instance | * | * |
| event-facts-spec | word=spec | * | * |
| event-facts-mount | word=mount | * | * |
| event-facts-classaxis | word=classaxis | * | * |
| event-facts-race | word=race | * | * |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| Tools/offline/valuewords.lua | every check (Facts() sends the axes' events) | a stubbed answer changed with no event read at the next look | the game's events sent with each look | user, 2026-12-06: "Yes, OK both" |

## Risk
low-medium: a value changing with no listed event would read its old answer until one comes. Not proven offline: a subzone changing inside a building (ZONE_CHANGED_INDOORS), an aura on Forever after a fight (its reads error in one, engine rule forever.auras.fight-apis-error, held), a mount swapped while mounted. For the test skill's run: a rule naming an aura and a subzone, buff and walk.
