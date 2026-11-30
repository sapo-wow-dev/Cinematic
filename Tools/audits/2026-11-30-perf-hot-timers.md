# Profiler timers on hot code that had none (fix card)
Fix: every-frame loops, frequent events and hooks with no timer: their cost was only in "not timed" (and in the game's figure)
Found by: audit 2026-11-28 (profiler audit C2-C9)
Code: Camera/CameraScripts.lua, Camera/ShoulderCam.lua, UI/CooldownStacks.lua, Frames.lua, Style/RaidStyle.lua, Plates/PlateParts.lua, Core.lua, Camera/Director.lua, Style/PersonalMana.lua, Style/PersonalManaCost.lua, Visions/CardMoments.lua, Visions/HealVisionFrames.lua, FadeDetached.lua
Clients: both
Base: HEAD

## Before / after (rows of a CPU recording; players see nothing)
New labels, each on the handler as it was (ns.Profiled passes its values through):
- "Camera script watcher" (every frame with Enable Cameras on), "Shoulder Cam poller", "Shoulder Cam follower".
- "Cooldown stacks" (each look, not each frame's count; same as the drain ring) and "Cooldown stacks events".
- Frames.lua: "Cooldown keybinds" (each look), "Cooldown numbers", "Unit frame parts events" (its UNIT_TARGET and
  others), "Unit frame parts loop". No new local (the chunk is at Lua's 200-locals limit): the keybinds' timed
  look is a field on its watcher.
- "Raid frame dress" (RaidStyle's Dress, every path: the five CompactUnitFrame_* hooks and each refresh's members),
  "Raid health color" (its health SetValue hook).
- PlateParts: "Plate parts easer", "Plate marks When check", "Plate parts mouseover watch" (not Effects.lua's
  "Plate mouseover watch"), "Plate parts events".
- "Camera speed watch" (Core.lua), "Camera director guard" (Director's every-frame look before a step),
  "Personal mana events", "Personal mana cost events", "Card moments events", "Heal Vision loop",
  "Heal Vision plates tick".
- FadeDetached.lua (loads before Profiler.lua): "Detached part SetAlpha hook", "Detached part SetAlphaFromBoolean
  hook" (made as the first part is taken), "SetIgnoreParentAlpha hook" (every widget kind's: a wrapper made at the
  first call while recording; not recording, one ns.profiling check).
- Not recording: each costs one ns.profiling check (the wrapper's first line).

## Who relies on the old behavior
- Players: none (the same functions run, values passed through).
- Other features: ns.FeatureLoop / ns.SetOnUpdate get a wrapper instead of the function (as for the timers already
  there: CooldownFlash, Vitals); their breakers name the loop by its caller's line (unchanged).
- Tests that encode it: Tools/offline/newtimers.lua: its checks unchanged; 26 added (old code: 26 fail).

## States (the matrix)
No kit matrix: what changes is which code a label times, not an outcome a cell reads. The check is
Tools/offline/newtimers.lua forever/retail (each label once in its file and in the addon, made at most once at
load; the SetIgnoreParentAlpha hook timed only while recording; not recording, a wrapper runs its function once,
values through, nothing recorded), Tools/offline/check.lua (the addon loads on both clients: no 200-locals break).

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| none (see States) | | | |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: one check a call while not recording; SetIgnoreParentAlpha is hooked on every widget kind, so its check runs
on every such call in the UI (as the hook's own first line did). In game: the next normal run should show these
rows and a smaller "not timed" (ledger).
