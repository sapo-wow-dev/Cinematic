# HUD sections: Show in off lets go of the action bars, micro menu, bags, XP bars and quest timer too (fix card)
Fix: the fade groups bars, sidebars and questtimer were in no section (no row has them as its key or in its groups), so ns.GroupHandled always said yes for them, whatever their section's Show in switch said
Found by: the frames' resting fix, 2026-12-12 (card 2026-12-12-frames-rest-now-and-then.md, its last line)
Code: Frames.lua: ns.SHARED_GROUPS, ns.ShowInSectionOn, GroupHandled, AddFrame, SyncSwitches, ns.FrameGroupForced, ns.FadeWithRow
Clients: both
Base: 9a3934f2

## Before / after
- Before: with Action Bars' Show in switch off, CineMode still faded every action bar but the totem bar (the stance, pet and possess bars, the extra action button too). With Menus & Info's off, still the micro menu, bags, the XP and rep bars and retail's queue eye. With the Quest Tracker's off, still Forever's quest timer.
- After: each is let go with its section, as every other frame of a section that's off. On: as before.
- Frame keys: the bags (or any row of the bars group) hidden by their key had the whole group handled, so the action bars faded with their section, or the whole HUD, off. Now only the row whose key it is.

## Who relies on the old behavior
(`python -I Tools/audit.py refs ShowInSectionOn GroupHandled showInBars showInInterface showInQuests questtimer`.)
- Players: one with Action Bars' or Menus & Info's Show in switch off sees those frames stay up in CineMode from now on, as the switch says. All are on by default; no built-in profile turns one off.
- Other features: "bars" is shared by two sections, so a frame goes by the row that names it, else by the group's section (ns.SHARED_GROUPS). The XP and rep bars' slots are the Gamepad page's rows' in Forever's gamepad mode: still faded there with Menus & Info's off, picked up and let go as the mode changes. RemoveFrame works the nesting out again itself.
- Other addons: Support files add their bars to these groups by row (Bartender4, ElvUI, EllesmereUI, DaylightUI, FlareUI, ShamanPower, Controller Forever): each goes with its row's section. ns.FadeWithRow has the sections worked out again, as they may have been asked before the addon loaded.
- Tests that encode it: none. Tools/offline/durabilitysectionmatrix.lua's neighbor "micro" is a row key, not a fade group: it passed while the micro menu really stayed handled. Left as it is (unchanged outcome); the real frame is pinned here.

## States (the matrix)
Each frame (the rowed and rowless ones of the shared groups, other addons' added late, neighbors in groups that had a section), which section is off, the HUD's switch, CineMode, gamepad mode (on, off, changing with the switch already off), a row of the shared group hidden by its key, client. Outcome: the frame's alpha after real passes.
Test: Tools/offline/sectiongatematrix.lua forever
Test: Tools/offline/sectiongatematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| section-gate | frame=MainActionBar off=bars hud=on cine=on | gone | up |
| section-gate | frame=MainMenuBarVehicleLeaveButton off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBarBottomLeft off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBarBottomRight off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBar5 off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBar6 off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBar7 off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBarLeft off=bars hud=on cine=on | gone | up |
| section-gate | frame=MultiBarRight off=bars hud=on cine=on | gone | up |
| section-gate | frame=StanceBar off=bars hud=on cine=on | gone | up |
| section-gate | frame=PetActionBar off=bars hud=on cine=on | gone | up |
| section-gate | frame=ExtraActionBarFrame off=bars hud=on cine=on | gone | up |
| section-gate | frame=ZoneAbilityFrame off=bars hud=on cine=on | gone | up |
| section-gate | frame=PossessActionBar off=bars hud=on cine=on | gone | up |
| section-gate | frame=TestAddonBar off=bars hud=on cine=on | gone | up |
| section-gate | frame=TestAddonPossess off=bars hud=on cine=on | gone | up |
| section-gate | frame=MicroMenuContainer off=interface hud=on cine=on | gone | up |
| section-gate | frame=BagsBar off=interface hud=on cine=on | gone | up |
| section-gate | frame=CinematicStatusSlot1 off=interface hud=on cine=on | gone | up |
| section-gate | frame=CinematicStatusSlot2 off=interface hud=on cine=on | gone | up |
| section-gate | frame=TestAddonMicro off=interface hud=on cine=on | gone | up |
| section-gate | client=forever frame=QuestTimerFrame off=quests hud=on cine=on | gone | up |
| section-gate | client=retail frame=QueueStatusButton off=interface hud=on cine=on | gone | up |
| section-gate-pad | frame=BagsBar section=off | gone | up |
| section-gate-pad | frame=CinematicStatusSlot1 pad=off section=off | gone | up |
| section-gate-pad | frame=CinematicStatusSlot1 pad=turnedOff section=off | gone | up |
| section-gate-pad | client=retail frame=CinematicStatusSlot1 pad=on section=off | gone | up |
| section-gate-pad | client=retail frame=CinematicStatusSlot1 pad=turnedOn section=off | gone | up |
| section-gate-pad | frame=CinematicStatusSlot2 pad=off section=off | gone | up |
| section-gate-pad | frame=CinematicStatusSlot2 pad=turnedOff section=off | gone | up |
| section-gate-pad | client=retail frame=CinematicStatusSlot2 pad=on section=off | gone | up |
| section-gate-pad | client=retail frame=CinematicStatusSlot2 pad=turnedOn section=off | gone | up |
| section-gate-key | frame=MainActionBar off=bars cine=on | gone | up |
| section-gate-key | frame=MultiBarRight off=bars cine=on | gone | up |
| section-gate-key | frame=PossessActionBar off=bars cine=on | gone | up |
| section-gate-key | frame=MicroMenuContainer off=interface cine=on | gone | up |
| section-gate-key | frame=MainActionBar off=hud cine=on | gone | up |
| section-gate-key | frame=PossessActionBar off=hud cine=on | gone | up |
| section-gate-key | frame=MicroMenuContainer off=hud cine=on | gone | up |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
medium: nothing changes with the switches on (the default), but a player who had Action Bars' or Menus & Info's off gets those frames back in CineMode, which is what the switch says.
Performance: no work added to a pass with the switches on but one compare (SyncSwitches); with Menus & Info's off, one IsShown more a pass (retail: one GetCVarBool). The sections are worked out once, and once more after an addon's rows are added: three small tables. A frame let go is no longer walked by the pass.
Not proven offline: the real bars in game (protected frames let go in a fight: only their alpha and clicks are put back, as for any section).
Retail's queue eye has no row: it goes with Menus & Info, as it sits by the micro menu (the user, 2026-12-12: "yes, move it to Menus & Info for retail"). Its hover row is still action bar 1's.
Not fixed here: TotemFrame's row (Totem bar) is in Action Bars, but its fade group, player, is let go by Unit Frames' switch. A frame hidden by its key still has the rest of its group handled in the groups of one section (the pet frame's key with Unit Frames' off: the player frame).
