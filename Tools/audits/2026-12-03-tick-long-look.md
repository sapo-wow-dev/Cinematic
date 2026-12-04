# Update tick: out of CineMode, its sleep looks once a second, woken by events (fix card)
Fix: asleep out of CineMode with nothing mouse-watched, the update tick's look (ns.Pace) ran 10 times a second (idleTick.CINE) though its wait is a second (idleTick.OFF), only to catch what has no event; it now waits the whole second and those wake it
Found by: rest-loop review 2026-12-03 (reststill run qa976: "Core.lua timer" 9.7 runs/s out of CineMode)
Code: Core.lua: idleTick.Sleep, ns.WakeTickLook, idleTick.TooltipWake, idleTick.HookChatTyping; Camera/ChatCam.lua: Heard; Profiles/ShowMe.lua: ns.ShowMe, StartFade, the mouseover demo; Frames.lua: ns.ApplyUnitFrameParts; Camera/CameraTests.lua: the flight test
Clients: both
Base: HEAD

## Before / after
- Before: standing still out of CineMode, the tick's sleep asked ns.Pace every 0.1 s: a flight, death, a modifier key, chat typing, a tooltip with the Tooltips page on, Chat Cam's Ultra immersive, a Show me demo or preview, a unit frame part newly hidden were found within 0.1 s.
- After: it looks once, at its wait's end (1 s). Its events wake it at once as before (fights, death, PLAYER_CONTROL_LOST for a flight, MODIFIER_STATE_CHANGED, moving, settings). The rest wake it at once by ns.WakeTickLook: the game's ActivateChat (Forever ChatFrameUtil.ActivateChat and its old name ChatEdit_ActivateChat), GameTooltip OnShow / SetUnit with the Tooltips page on, a Chat Cam conversation starting, Show me's demos, a unit frame part hidden where none was, the flight camera test. In CineMode: unchanged (the mouse's pace, 0.06 s). ns.perfOld.offLook: 0.1 s as before.

## Who relies on the old behavior
- Players: none see a difference: each found thing still holds the full pace at once (sooner than 0.1 s).
- Other features: ns.Pace's other callers (camera director, Effects.lua) unchanged and still wake the tick themselves; the tick's own wait (OFF) unchanged, so CineMode starting is found as before.
- Other addons: an addon focusing a chat box without ActivateChat (EditBox:SetFocus alone) isn't seen till the wait's end (a second); ns.IsChatActive reads ACTIVE_CHAT_EDIT_BOX, which only ActivateChat sets, so it wasn't counted before either.
- Tests that encode it: tickrestmatrix (the replay bench), tickwakematrix, idletick.

## States (the matrix)
tick-look: CineMode on/off, new or ns.perfOld.offLook: looks in one asleep second. tick-look-wake: CineMode on/off, Tooltips page on/off, each probe.
Test: Tools/offline/ticklookmatrix.lua forever
Test: Tools/offline/ticklookmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| tick-look | cine=off pace=new | ten a second, woken at its wait | one look, woken at its wait |
| tick-look-wake | cine=off tooltips=on probe=chat | asleep | awake |
| tick-look-wake | cine=off tooltips=off probe=chat | asleep | awake |
| tick-look-wake | cine=off tooltips=on probe=chat-old-name | asleep | awake |
| tick-look-wake | cine=off tooltips=off probe=chat-old-name | asleep | awake |
| tick-look-wake | cine=off tooltips=on probe=tooltip-shown | asleep | awake |
| tick-look-wake | cine=off tooltips=on probe=tooltip-unit | asleep | awake |
| tick-look-wake | cine=off tooltips=on probe=showme | asleep | awake |
| tick-look-wake | cine=off tooltips=off probe=showme | asleep | awake |
| tick-look-wake | cine=off tooltips=on probe=unit-part | asleep | awake |
| tick-look-wake | cine=off tooltips=off probe=unit-part | asleep | awake |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: a missed source waits at most a second (the tick's own wait, unchanged), as CineMode starting always did. Not known: retail's chat activation name (no retail UI export; both names hooked where they exist). Performance: out of CineMode at rest, ~1 sleep timer a second instead of ~10 (each an ns.Pace); a tooltip show / SetUnit, a chat activation, a demo start: one compare when the tick's awake, no garbage.
