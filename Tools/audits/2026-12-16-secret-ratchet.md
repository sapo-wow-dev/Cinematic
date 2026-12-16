# Secret ratchet (Group D of Tools/secret-guard-review.md): measured before it was kept
Tool: Tools/offline/secretlint.py (+ secretlint-baseline.txt). Source lint only, under a second, no game cost, no addon code changed.

## What it flags
- handler: an event handler `function(self|_, event|_, unit, ...)` whose unit argument (named unit, unitTarget, unitID, token, plateUnit) is used as a table key, in `==` / `~=` or as `unit:method` within 40 lines, before any line that names it in issecretvalue / Known / Readable / Plain / Secret / NoteSecretSkip. A type() check is no guard.
- store: `t.field = x:GetText()` / `:GetAlpha()` with no secret check in the next 4 lines.

## Measured (2026-12-16)
- Recall, handler rule, on the code before the Group B guards (5532a8fa): 8 of the 11 Group B handlers (Effects nearFrame, Frames durability and pet, PlateGuild, PlateParts counter, PlateParts healthWatch, QuestGlow, HealVisionFrames). Missed: the PlateParts main watcher (its unit use is past line 40), QuestMobs tokenWatcher (the unit goes through `token = unit`) and EmoteVision (a named function, not an inline handler). Of the Group C sites it sees only PlateCastStyle (the rest hand the unit to a game call, which the rule does not model).
- Recall, store rule: not measured on a known finding (the castGUID, Bubbles and Chat.lua stores are not `x = fs:GetText()` lines). It is a pattern guard for new code, not a proven catch.
- Current tree, handler rule: 2 hits, both unguarded `unit ~= "player"` / `unit == "player"` on an unfiltered event (UI/CooldownRing.lua:857, UI/Tracking.lua:97): real, same shape as the Frames durability fix, not yet guarded (new findings, no setting or behavior changed here). Store rule: 3 hits; QoL/WheelsPage.lua x2 are our own EditBox text (false positives, never secret); Style/SelfTextStyle.lua `hidden.was = frame:GetAlpha()` is a game frame's alpha (whether it can be secret is NOT KNOWN).
- False positives: 2 of 5 current hits (WheelsPage). Baseline = the 5 hits; counts only go down.

## Tests
- `--selftest`: seven handler cases (key, `==`, `:find`, type-check-only: flagged; issecretvalue first, Known first, a plain call: not flagged) and three store cases.
- A temp copy with a new unguarded handler file: exit 1, FAIL line naming it.

## Not built
Recall for aliasing and named handlers; a regex cannot see them. Follow-ups, not started: guard the two handler hits (own fix card), classify SelfTextStyle.
