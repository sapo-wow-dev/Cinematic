-- Known errors and don'ts: every error traced to its root, and the rule for
-- our code that keeps it from coming back. Format and workflow: README.md.
-- Check after editing: python -I Tools/errors/errors.py selftest
return {
  -- Our settings pages ----------------------------------------------------
  {
    id = "greyunless-no-refresh",
    status = "fixed",
    title = "Range Vision's page stopped: its speaker button went through GreyUnless with no Refresh (Options.lua)",
    match = { all = { "Options.lua", "attempt to call a nil value", "in function 'RefreshOptions'" } },
    why = {
      call = "refresh(self) in GreyUnless (Options.lua), refresh nil",
      caller = "the settings page's refresh of every control, as it opens or a setting changes",
      path = "Range Vision opened -> Refresh of each control -> the Sound row's speaker, a plain Button given to GreyUnless without a Refresh of its own -> nil called (x2, run q6433, 2026-12-12 12:00:09)",
      rule = "GreyUnless wraps control.Refresh: a control without one must be given one first",
      pattern = "a bare CreateFrame button handed to GreyUnless or put in controls without a Refresh",
    },
    dont = "Give every control a Refresh (an empty one will do) before GreyUnless or controls.",
    fix = "2026-12-12: the speaker has an empty Refresh. The offline stand-in (Tools/offline/wow.lua) answered any missing Refresh itself, so no offline test could see it: it answers nil now. Tools/offline/rangesound.lua refreshes the whole page.",
    seen = { "2026-12-12" },
    example = [[Interface/AddOns/CinematicDev/Options.lua:964: attempt to call a nil value
[Interface/AddOns/CinematicDev/Options.lua]:964: in function 'Refresh'
[Interface/AddOns/CinematicDev/Options.lua]:1030: in function <Interface/AddOns/CinematicDev/Options.lua:1018>
[Interface/AddOns/CinematicDev/Options.lua]:1130: in function <Interface/AddOns/CinematicDev/Options.lua:1100>
[Interface/AddOns/CinematicDev/Options.lua]:25727: in function 'RefreshOptions']],
    source = "test queue q6433, /cine debug rangehint sound, Forever, 2026-12-12 12:00:09",
  },
  {
    id = "clicks-walk-region-entry",
    status = "fixed",
    title = "Click-through walk threw on a faded texture: FindClicks called GetChildren on a region (Frames.lua)",
    match = { all = { "Frames.lua:2586", "attempt to call a nil value", "Frames.lua:2578" } },
    why = {
      call = "frame:GetChildren() in FindClicks (Frames.lua), the frame a Texture",
      caller = "ns.UpdateEntryClicks, from the frames pass and the fade steps",
      path = "click-through widened from the bars to every faded group -> a managed entry whose frame is a Texture or FontString (CompactPartyFrameMember1AggroHighlight, raid names) -> walked for children -> no GetChildren; the throw inside UpdateFadingFrames left a hole in the fading list, and the next step threw 'entry is nil' (Frames.lua:18212)",
      rule = "an entry's frame can be a region: anything walked for children or clicks needs GetChildren first",
      pattern = "entry.frame:GetChildren() or frame:GetChildren() on a managed entry without checking it has one",
    },
    dont = "Check entry.frame.GetChildren (a region has none) before walking an entry; never let a throw leave tickTables.fading half-emptied.",
    fix = "2026-12-17: UpdateEntryClicks skips an entry with no GetChildren; FindClicks skips a frame with none. Offline Tools/offline/clickthrough.lua has a Texture entry. Game q5e10 named the Texture.",
    seen = { "2026-12-17" },
    example = [[Interface/AddOns/CinematicDev/Frames.lua:2586: attempt to call a nil value
[CinematicDev/Frames.lua]:2586: in function <CinematicDev/Frames.lua:2578>
[CinematicDev/Frames.lua]:2644: in function '?'
[CinematicDev/Frames.lua]:17986: in function <CinematicDev/Frames.lua:17118>]],
    source = "test queue q7b19, /cine debug clickthrough, Forever, 2026-12-17 16:24",
  },
  {
    id = "demoeye-rowenter-no-self",
    status = "fixed",
    title = "Hovering the eye on Damage Vision's page: GameTooltip:SetOwner got nil (Visions/DamagePage.lua)",
    match = { all = { "DamagePage.lua", "Usage: GameTooltip:SetOwner(region", "in function 'RowEnter'", "DemoEye.lua" } },
    why = {
      call = "GameTooltip:SetOwner(self) in eye:RowEnter, self nil",
      caller = "the eye's OnEnter in UI/DemoEye.lua, which calls self.RowEnter() with nothing",
      path = "Damage Vision's page open -> the mouse onto the eye of its picture -> OnEnter -> RowEnter() -> SetOwner(nil). Its click passed the eye, so only the hover failed",
      rule = "RowEnter and RowLeave are plain functions their row sets (one pair can serve a row and its eye), not methods: no self comes",
      pattern = "function eye:RowEnter(), a method given where a plain function is called",
    },
    dont = "Write eye.RowEnter = function() and use the eye by name, never function eye:RowEnter().",
    check = { pattern = [=[function\s+[\w.]+:Row(Enter|Leave)\(]=] },
    fix = "2026-12-25: a plain function that names the eye, as on the other pages. Tools/offline/damagepage.lua hovers the eye now (it only clicked it before).",
    seen = { "2026-12-25" },
    example = [[Interface/AddOns/CinematicDev/Visions/DamagePage.lua:203: Usage: GameTooltip:SetOwner(region)
[C]: in function 'SetOwner'
[CinematicDev/Visions/DamagePage.lua]:203: in function 'RowEnter'
[CinematicDev/UI/DemoEye.lua]:205: in function <CinematicDev/UI/DemoEye.lua:204>]],
    source = "the user's screenshot, 2026-12-25 17:37:22",
  },
  -- Our dev tools ---------------------------------------------------------
  {
    id = "radial-forced-fight-blocked",
    status = "fixed",
    title = "Interface action failed on the bags key in a fight, after the radial probe forced the gamepad menu open (Forever)",
    match = { all = { "Blizzard_GamepadSmartNavigation/SecureHelper.lua", "FrameShown", "OPENALLBAGS" } },
    why = {
      call = "SmartNavigationSecureHelper's invoke of FrameControlsManager.FrameShown, refused under the combat restriction",
      caller = "the player's bags key (OPENALLBAGS) in Dev/RadialProbeTest.lua's fight step, after GamepadRadial:Show() from addon code",
      path = "bags key -> ContainerFrame_OnShow -> ContainerFrame.OpenBag -> FrameShown -> SetAttribute refused as ours (x3, run q9221, 2026-12-20 09:44). No Cinematic line in the stack; the forced menu is the only thing that run did to the gamepad frames (likely, not shown field by field)",
      rule = "a gamepad menu shown from addon code leaves taint behind till a /reload",
      pattern = "showing one of the game's secure-driven frames from our code",
    },
    dont = "Never ship GamepadRadial:Show() from addon code.",
    fix = "2026-12-20: nothing shipped does it; only the dev probe, whose Reload step clears the taint",
    check = { pattern = [[GamepadRadial\.Show\b]], allow = { "Dev/RadialProbeTest.lua" } },
    seen = { "2026-12-20" },
    example = [[09:44:24 (no event): Interface action failed line, (in combat)
[C]: in function 'DisplayInterfaceActionBlockedMessage'
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:19: in function <...Ons/Blizzard_GamepadSmartNavigation/SecureHelper.lua:17>
[C]: in function 'SetAttribute'
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:182: in function 'FrameShown'
[Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua]:814: in function 'ContainerFrame_OnShow'
[Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua]:2211: in function 'ToggleAllBags'
[OPENALLBAGS]:1: in function <[string "OPENALLBAGS"]:1>]],
    source = "test queue q9221, /cine debug radialprobe, Forever, 2026-12-20",
  },
  {
    id = "radial-hide-interact-target-forbidden",
    status = "fixed",
    title = "SetPreferredGamepadInteractTarget() forbidden when our test hid the game's gamepad menu (Forever)",
    match = { all = { "SetPreferredGamepadInteractTarget", "GamepadRadial.lua]:572" } },
    why = {
      call = "MainActionBarFrame UpdateInteractIcons -> SetPreferredGamepadInteractTarget, refused: the call chain started in our code",
      caller = "Dev/MenuWheelPadTest.lua's compare step ended with GamepadRadial:Hide() from the kit's coroutine (resume)",
      path = "Hide -> OnHide (GamepadRadial.lua:572) -> DeactivateBindingGroup -> InputBindingManager RemoveSet -> UpdateInteractIcons (x1, run qe3c7, 2026-12-20 17:14:36). The game's close code runs under the taint of the addon call that hid it",
      rule = "a gamepad menu shown or hidden from addon code leaves taint (rule forever.gamepad.radial-forced-from-addon)",
      pattern = "hiding one of the game's secure-driven frames from our code",
    },
    dont = "Never call GamepadRadial:Hide() from addon code; let the Reload end a forced menu.",
    fix = "2026-12-20: the compare step no longer hides it; the Reload at its end clears it",
    check = { pattern = [[GamepadRadial:Hide\(]], allow = { "Dev/RadialProbeTest.lua" } },
    seen = { "2026-12-20" },
    example = [[17:14:36.26 forbidden: CinematicDev: SetPreferredGamepadInteractTarget() (out of combat)
[Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'
[Blizzard_GamepadSharedUtility/InputBindingStack/InputBindingManager.lua]:190: in function 'RemoveSet'
[Blizzard_Gamepad/UI/Radials/GamepadRadial.lua]:572: in function <...GamepadRadial.lua:567>
[CinematicDev/Dev/TestKit.lua]:1817: in function 'Resume']],
    source = "test queue qe3c7, /cine debug wheelpad, Forever, 2026-12-20",
  },
  {
    id = "freelook-probe-fight-binding",
    status = "fixed",
    title = "Blocked in a fight: the free look probe changed a mouse button's job while turning (CursorDriverTest.lua StopLook)",
    match = { all = { "CursorDriverTest.lua", "in function 'pcall'" } },
    why = {
      call = "SetMouselookOverrideBinding(\"BUTTON3\", ...) in a fight: ADDON_ACTION_BLOCKED, named UNKNOWN() from the put back and resume() from the step's coroutine, pcall ok",
      caller = "Dev/CursorDriverTest.lua ButtonJob and StopLook (/cine debug freelook step 3 and its put back)",
      path = "the probe asked whether a fight blocks it: set, cleared, then cleared again by the step's end and by the put back, still in the fight (x4, run q3ca7, 2026-12-12 19:09:07 and 19:09:16). The step's three show only the kit's resume, so simprobe-fight-secure-write claims them: they were these",
      rule = "the buttons' jobs while turning can't be changed in a fight (rule forever.mouselook.override-binding-fight)",
      pattern = "a clean-up run in a fight that calls a protected function whether or not there's anything to undo",
    },
    dont = "Never call SetMouselookOverrideBinding under InCombatLockdown; judge a protected call by the blocked count, never by pcall's ok.",
    fix = "2026-12-12: the fight step no longer calls it and StopLook asks InCombatLockdown first. Tools/offline/freelookkit.lua counts calls in a fight (none)",
    engine = { "forever.mouselook.override-binding-fight" },
    seen = { "2026-12-12" },
    example = [[19:09:16.41 BLOCKED: ADDON_ACTION_BLOCKED: UNKNOWN()
  CinematicDev: UNKNOWN() (in combat)
      [C]: ?
      [C]: in function 'pcall'
      [CinematicDev/Dev/CursorDriverTest.lua]:172: in function <...terface/AddOns/CinematicDev/Dev/CursorDriverTest.lua:171>]],
    source = "test queue q3ca7, /cine debug freelook, Forever, 2026-12-12 19:09:16",
  },
  {
    id = "freelook-test-character-window-taint",
    status = "fixed",
    title = "The Mouse Look test opened the character window from our code: its status bars' secret compare errored (TextStatusBar.lua:110)",
    match = { all = { "TextStatusBar.lua:110", "attempt to compare a secret number value", "tainted by 'CinematicDev'" } },
    why = {
      call = "ToggleCharacter(\"PaperDollFrame\") from Dev/CursorDriverTest.lua (step mlwindow)",
      caller = "Dev/CursorDriverTest.lua mlwindow, /cine debug freelook",
      path = "the window shown from addon code runs its health/mana status bars tainted by CinematicDev; ShowStatusBarText -> UpdateTextString -> UpdateTextStringWithValues compares the secret value (x2, run q4550, 2026-12-16 07:00:45). No Cinematic line in the stack",
      rule = "a game window opened from addon code runs tainted; its compares on secret values error (rule forever.taint.character-window-from-addon)",
      pattern = "a test opening a game window for a player's action by calling the game's toggle itself",
    },
    dont = "Never open the character window (or another game window that shows unit values) from our code; to stand in for a window, open our own settings (ns.OpenOptions).",
    -- (Allowed: the Menu wheel's, which only runs where the game's micro button has
    -- no click of its own (Forever's has one, q4ce5); MouseWordsTest's, another test
    -- that needs the character window itself. The reload restore's was TAINTING
    -- (q4ce5: our open, then the player's own key errors until /reload, B115): taken out
    -- 2026-12-21, so QoL/Reload.lua is no longer allowed to call it.)
    check = { pattern = [[ToggleCharacter\(]],
      allow = { "QoL/MenuWheel.lua", "Dev/MouseWordsTest.lua" } },
    fix = "2026-12-16: mlwindow opens our settings window instead. Mouse Look itself opens no window",
    engine = { "forever.taint.character-window-from-addon" },
    -- (2026-12-26, q8ab2: back x2, from Dev/ThemesTwoTest.lua's panels step; taken out, and testqueue.py add now runs this check.)
    -- (2026-12-20, run q9221: the same error from /cine debug radialprobe, whose picks on the forced gamepad
    -- menu open the character window from addon code on purpose. Dev probe only; its Reload step cleared it.)
    seen = { "2026-12-16", "2026-12-20" },
    example = [[...face/AddOns/Blizzard_TextStatusBar/TextStatusBar.lua:110: attempt to compare a secret number value (execution tainted by 'CinematicDev')
      [C]: ?
      [Blizzard_TextStatusBar/TextStatusBar.lua]:110: in function 'UpdateTextStringWithValues'
      [Blizzard_TextStatusBar/TextStatusBar.lua]:89: in function 'UpdateTextString'
      [Blizzard_TextStatusBar/TextStatusBar.lua]:261: in function 'ShowStatusBarText']],
    source = "test queue q4550, /cine debug freelook, Forever, 2026-12-16 07:00:45",
  },
  {
    id = "game-window-open-from-our-code",
    status = "fixed",
    title = "The player's character key errors (TextStatusBar.lua:110, tainted by 'Cinematic') after our reload restore opened the character window",
    match = { all = { "TextStatusBar.lua:110", "attempt to compare a secret number value (execution tainted by 'Cinematic')" } },
    why = {
      call = "ShowStatusBarText -> UpdateTextString -> UpdateTextStringWithValues compares the player's secret health (CharacterFrame OnShow, Camelot/CharacterFrame.lua:729), run from the player's own TOGGLECHARACTER0 key",
      caller = "QoL/Reload.lua WINDOWS, the CharacterFrame entry (ToggleCharacter(\"PaperDollFrame\") 0.5 s after a reload)",
      path = "Keep windows open across a reload (reloadKeepWindows, Quality of life): our open left PlayerFrame.healthbar.lockShow and CharacterFrame fields ours until the next /reload, so the player's own key ran the OnShow tainted (q4ce5, B115)",
      rule = "a game window opened from addon code leaves the fields its OnShow wrote ours; a later compare on a secret value errors (rule forever.taint.character-window-from-addon). Only the character window does it of the windows we open: q1e62 and q055d found the others (World Map, talents, Communities, Collections, Achievements, Macros, AddOn list, Inspect, bags) leave no shared field ours",
      pattern = "our code opening a game window the game's own key or button would open, from a restore, a timer or an event",
    },
    dont = "Don't open a game window from our code unless a test has shown it leaves no shared field ours (/cine debug bartaint winscan, winother, winkey); the files below are the ones that did. A new window or a new file: run that test for it first, then add the file here with its queue id.",
    -- (Allowed, each with the run that showed it clean on Forever: Options.lua, our settings
    -- window (q0ea6); QoL/Reload.lua, the restore's windows (q1e62, q055d; the character window is
    -- out of it); QoL/TalentCalc.lua, talents by a plain ShowUIPanel (qfce7; Inspect is not: talents-opened-by-us);
    -- QoL/MenuWheel.lua, the Game Menu (q0ea6). Retail's windows were not run.)
    check = { pattern = [=[(?<![\w"'.:])(ToggleWorldMap|ToggleQuestLog|ToggleSpellBook|ToggleFriendsFrame|ToggleAchievementFrame|ToggleCollectionsJournal|ToggleEncounterJournal|ToggleTalentFrame|TogglePlayerSpellsFrame|PVEFrame_ToggleFrame|ToggleGameMenu|InspectUnit|ShowUIPanel)\s*[(,]]=],
      allow = { "Options.lua", "QoL/Reload.lua", "QoL/TalentCalc.lua", "QoL/MenuWheel.lua", "Dev/" } },
    fix = "2026-12-21, e3d922f7: the character window is out of the restore's list (B115); a9332d67: the test that opens every other one and found them clean",
    engine = { "forever.taint.character-window-from-addon" },
    seen = { "2026-12-21" },
    example = [[52x Blizzard_TextStatusBar/TextStatusBar.lua:110: attempt to compare a secret number value (execution tainted by 'Cinematic')
      [Blizzard_TextStatusBar/TextStatusBar.lua]:110: in function 'UpdateTextStringWithValues'
      [Blizzard_TextStatusBar/TextStatusBar.lua]:89: in function 'UpdateTextString'
      [Blizzard_TextStatusBar/TextStatusBar.lua]:261: in function 'ShowStatusBarText'
      [Blizzard_UIPanels_Game/Camelot/CharacterFrame.lua]:729: in function <...ns/Blizzard_UIPanels_Game/Camelot/CharacterFrame.lua:710>]],
    note = "Forever. The player's report had no Cinematic line in the stack: the taint is carried by the window's fields.",
    source = "support case 2026-12-21 (B115), test queue q4ce5, q1e62, q055d",
  },
  {
    id = "buffwatch-secret-update-list",
    status = "fixed",
    title = "The dev copy's buff watcher walked a secret list of updated buffs (BuffFadeTest.lua, caught: a buffwatch line, not an error)",
    match = { all = { "BuffFadeTest.lua", "bad argument #1 to 'pairs' (table expected, got secret)" } },
    why = {
      call = "pairs(info.updatedAuraInstanceIDs), the list secret",
      caller = "Dev/BuffFadeTest.lua's UNIT_AURA watcher, in its pcall (7 \"unreadable\" lines, no error window)",
      path = "another's buff being watched -> a fight -> UNIT_AURA with its update list secret",
      rule = "in a fight UNIT_AURA's lists can be secret (this log, WoW Forever, 2026-12-14): pairs refuses one",
      pattern = "one list of the event asked issecretvalue (addedAuras), the other not",
    },
    dont = "Ask issecretvalue of every field of UNIT_AURA's info before pairs, a test or an index.",
    fix = "2026-12-14: the update list and each ID in it asked first. Tools/offline/bufffadesecret.lua 3",
    seen = { "2026-12-14" },
    example = [[buffwatch: unreadable: Interface/AddOns/CinematicDev/Dev/BuffFadeTest.lua:542: bad argument #1 to 'pairs' (table expected, got secret)]],
    source = "the dev copy's log, 2026-12-14 05:54 (WoW Forever)",
  },
  {
    id = "buffwatch-secret-timer-text",
    status = "fixed",
    title = "The dev copy's buff watcher compared the game's secret buff timer text (BuffFadeTest.lua Read)",
    match = {
      all = { "BuffFadeTest.lua", "a secret string value" },
    },
    why = {
      call = "text == nil or text == \"\" in BuffFadeTest.lua Read(text), text a secret string (x572, every frame)",
      caller = "the buff watcher's per-frame Watch() in Dev/BuffFadeTest.lua, through ns.ForEachBuffIcon (Frames.lua)",
      path = "another's buff came (UNIT_AURA added, not yours) -> Watch reads each buff icon's game timer (Duration:GetText) for 10 s and logs it as \"buffwatch\" lines",
      rule = "in a fight the game's buff timer text reads back secret (this error, WoW Forever, 2026-12-09); comparing a secret, == included, errors in tainted code. Only the GetText call was in a pcall; the compare after it wasn't",
      pattern = "a read made safe with pcall, its answer then compared outside it: pcall only catches the read, not what we do with a secret it hands back",
    },
    dont = "Before comparing or joining a game text or picture read off a frame (GetText, GetTexture, an aura's icon), ask issecretvalue and log \"secret\"; in BuffFadeTest.lua use its Read / Same helpers.",
    check = { pattern = [[function Read\(text\)\s*return \(text == nil]] },
    fix = "2026-12-09: BuffFadeTest.lua has one Read (secret first, then \"-\" or the text) and Same (never compares a secret) for both of its watchers; the icon picture compares go through Same. Tools/offline/bufffadesecret.lua: a buff whose timer text is secret, then whose picture is too (failed on the old Read)",
    seen = { "2026-12-09" },
    example = [[Interface/AddOns/CinematicDev/Dev/BuffFadeTest.lua:479: attempt to compare local 'text' (a secret string value, while execution tainted by 'CinematicDev')
[CinematicDev/Dev/BuffFadeTest.lua]:479: in function <CinematicDev/Dev/BuffFadeTest.lua:479>
[CinematicDev/Dev/BuffFadeTest.lua]:503: in function 'fn'
[CinematicDev/Frames.lua]:7587: in function 'ForEachBuffIcon'
[CinematicDev/Dev/BuffFadeTest.lua]:488: in function <CinematicDev/Dev/BuffFadeTest.lua:480>]],
    source = "the dev copy's error window, 2026-12-09 (WoW Forever)",
  },
  {
    id = "raidstylepage-own-raid-frame-secrets",
    status = "fixed",
    title = "The Raid Frames page test's own raid frame ran the game's range and health checks (CompactUnitFrame.lua 1049, 1205)",
    -- (Its 1205 maxHealth errors read the same as test-global-swap-taint's: told apart by the 1049 beside them.)
    match = { all = { "CompactUnitFrame.lua", "local 'checkedRange' (a secret boolean value", "tainted by 'CinematicDev'" } },
    why = {
      call = "checkedRange and not inRange in CompactUnitFrame_UpdateInRange (1049); maxHealth <= 0 on a health change (1205)",
      caller = "/cine debug raidstylepage, step real: CompactUnitFrame_SetUnit on a frame the test made from CompactUnitFrameTemplate",
      path = "the test's SetUnit -> CompactUnitFrame_UpdateAll -> UpdateInRange errors; SetUnit had registered its events, so each health change after it errors again",
      rule = "UnitInRange and health are secret to code an addon started, out of a fight and solo too (both clients, 2026-12-25)",
      pattern = "a whole setup function of the game's called from our code, on a frame of ours: every check in it runs as ours",
    },
    dont = "Never call CompactUnitFrame_SetUnit, _SetUpFrame or _UpdateAll from our code. For a stand-in: DefaultCompactUnitFrameSetup with no unit, then CompactUnitFrame_UpdateHealthColor and _UpdateName, its events and scripts off.",
    fix = "2026-12-25: Dev/RaidStylePageTest.lua DressReal makes only those three calls, and the frame hears nothing. The player copy never calls them (Style/RaidStyle.lua hooks them only)",
    seen = { "2026-12-25" },
    example = [[...ddOns/Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1049: attempt to perform boolean test on local 'checkedRange' (a secret boolean value, while execution tainted by 'CinematicDev')]],
    source = "test queue q9dce, retail 15:50 and Forever 15:57, 2026-12-25",
  },
  {
    id = "gametextmove-place-table-taints",
    status = "fixed",
    title = "Blizzard_CombatText errors on a secret lowestMessage after our probe wrote CombatText.textLocations",
    match = {
      all = { "CombatText.lua:364", "lowestMessage", "tainted by 'CinematicDev'" },
    },
    why = {
      call = "CombatTextMixin:AddMessage compares lowestMessage (the new text's GetBottom, secret) at CombatText.lua:364",
      caller = "the game's CombatText OnEvent (CombatText.lua:293) for each message about you, a self-heal here",
      path = "/cine debug gametextmove step move wrote CombatText.textLocations.startX and endX (-114, the Shoulder Cam slide) -> each AddMessage after it ran tainted by CinematicDev -> the secret compare errored and the text never showed (x8, queue q8506, Forever 2026-12-09 09:02:25)",
      rule = "engine rule forever.combattext.place-table-taints: writing the game's combat text place table taints its AddMessage",
      pattern = "any write to CombatText's fields (textLocations, its scroll function, offsets) or to its texts' places",
    },
    dont = "Don't write CombatText's fields or move its texts: to place the game's text elsewhere, hide its frame and copy its messages (Style/SelfTextStyle.lua).",
    fix = "2026-12-09: a dev probe only, it ran once to answer the question; no feature writes the table. Cleared by the /reload at the end of the step.",
    seen = { "2026-12-09" },
    example = [[Lua Error: ...ace/AddOns/Blizzard_CombatText/Shared/CombatText.lua:364: attempt to compare local 'lowestMessage' (a secret number value, while execution tainted by 'CinematicDev') | [C]: ? | [Interface/AddOns/Blizzard_CombatText/Shared/CombatText.lua]:364: in function <...ace/AddOns/Blizzard_CombatText/Shared/CombatText.lua:335> | [C]: in function 'AddMessage']],
    source = "test queue q8506, /cine debug gametextmove step move, Forever, 2026-12-09 09:02:25",
  },
  {
    id = "sweep-menu-backdrop-style-left-out",
    status = "fixed",
    title = "attempt to call a nil value: the settings sweep called ns.MenuTestBackdrop with Style left out",
    match = {
      all = { "Sweep.lua", "attempt to call a nil value" },
    },
    why = {
      call = "ns.MenuTestBackdrop(\"sweep\", ...) at the sweep's start and stop (Dev/Sweep.lua)",
      caller = "the settings sweep, run from the test queue",
      path = "Style left out (Load Style off, Modules.lua) -> Style/PageShots.lua's ns.Module(\"style\") body never runs -> ns.MenuTestBackdrop nil -> the sweep's Finish called it (x2, test queue after q49ef, Forever 2026-12-06 20:06:32)",
      rule = "a function a part's file makes (ns.Module) is nil while that part is left out",
      pattern = "a file outside a part (Dev/, Core, UI) calling a function one of the part's files makes, without a nil check",
    },
    dont = "Don't call a Style, Visions, Camera, Atmosphere or QoL file's ns function from outside that part unguarded: check it's there first.",
    fix = "2026-12-06: both sweep calls guarded (if ns.MenuTestBackdrop then).",
    seen = { "2026-12-06" },
    example = [[Lua Error: Interface/AddOns/CinematicDev/Dev/Sweep.lua:1075: attempt to call a nil value | [CinematicDev/Dev/Sweep.lua]:1075 | [CinematicDev/Diagnostics.lua]:619: in function 'Guard']],
    source = "test queue, settings sweep after q49ef, Forever, 2026-12-06 20:06:32",
  },
  {
    id = "simcalturn-probe-getpoint-on-plate",
    status = "fixed",
    title = "Can't measure restricted regions: /cine debug simcalturn's frame-read probe read GetPoint off its own text on a nameplate",
    match = {
      all = { "Can't measure restricted regions", "FontString:GetPoint()", "SimCalibrateTest.lua" },
    },
    why = {
      call = "p.fs:GetPoint(1), the \"frame\" read kind of the call-cost measure (Dev/SimCalibrateTest.lua KINDS)",
      caller = "the test's driver OnUpdate, once a probe a frame for 8 half-second pairs",
      path = "simcalturn step costs -> Costs -> MeasureKind(frame) -> driver OnUpdate -> KINDS frame call -> GetPoint on a FontString the test made on plate.UnitFrame (x168; the safety stopped after 5 in 3 s and CineMode stayed off for the turning minute)",
      rule = "engine rule forever.plate.region-restricted: any region under a nameplate, an addon's own too, can't be measured",
      pattern = "a measuring read (GetPoint, GetRect, GetLeft, GetScaledRect...) on anything parented to a plate",
    },
    dont = "Don't read points or sizes off anything on a plate, even our own regions there: read off a frame of ours on UIParent.",
    fix = "2026-12-02: the frame read is timed on a text of the test's own on UIParent; the minute fails when CineMode was off for an error.",
    seen = { "2026-12-02" },
    example = [[Lua Error: FontString:GetPoint(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: FontString:GetPoint(). | Lua Taint: CinematicDev | [C]: in function 'GetPoint' | [Interface/AddOns/CinematicDev/Dev/SimCalibrateTest.lua]:519: in function 'call']],
    source = "test queue q6f36, simcalturn step costs, Forever, 2026-12-02 20:00:55",
  },
  {
    id = "test-box-on-reload-popup-blocked",
    status = "fixed",
    title = "Blocked in a fight: the test box's Fit resized it while it hung on the Reload popup",
    match = {
      any = { "in function 'Fit'", "Frame:SetSize()" },
      all = { "CinematicDev" },
    },
    why = {
      call = "box:SetSize in ns.PadTestBox's box.Fit (Frames.lua), from its OnUpdate each time the countdown line changed (about once a second)",
      caller = "the test kit's box (Dev/TestKit.lua prompts), placed under a shown StaticPopup by box.Place",
      path = "kit asks Reload -> StaticPopup with our secure Reload cover (QoL/Reload.lua) -> box anchored TOP to that popup's BOTTOM -> a fight starts -> the anchor family is locked -> every Fit blocked (x71, addon kit run q1eb0, 2026-11-30)",
      rule = "a frame anchored to a frame whose family has a protected one is locked with it in combat (memory protected-anchor-lock)",
      pattern = "any frame of ours anchored to a StaticPopup (or any frame a secure cover sits on) and then moved or resized",
    },
    dont = "Don't anchor our frames to the game's popups: read where the popup is and anchor to UIParent at that spot.",
    fix = "2026-11-30: box.Place reads the lowest popup's bottom and anchors the box to UIParent there, re-placed when that spot changes. 2026-12-01 (back x13, run qeb3b): the kit's big-button holder (Dev/TestKit.lua BigHolder, carrying the secure Reload button) was anchored TOP to the box's BOTTOM, a protected family again; it is now placed at the box's bottom against UIParent, moved out of fights only",
    seen = { "2026-11-30", "2026-12-01" },
    example = [[13:29:42 x1  blocked  (CinematicDev)
  CinematicDev: Frame:SetSize() (in combat)
      [C]: in function 'SetSize'
      [CinematicDev/Frames.lua]:9768: in function 'Fit']],
  },
  {
    id = "combat-log-quick-button-taint",
    status = "fixed",
    title = "A test switched the Combat Log's filter from addon code and tainted the game's combat log",
    match = {
      any = { "ClearEventFilters()", "AddEventFilter()", "GetCurrentEntryInfo()", "GetCurrentEventInfo()",
        "Blizzard_CombatLogProcessor.lua:280" },
    },
    why = {
      call = "Blizzard_CombatLog_QuickButton_OnClick(i) in Dev/CombatTextSpellsTest.lua's filter step",
      caller = "the ctspells kit test, switching to \"What happened to me?\" and back",
      path = "addon calls the quick button's function -> C_CombatLog.ApplyFilterSettings from tainted code -> ClearEventFilters / AddEventFilter forbidden -> the processor's state tainted -> every later line: GetCurrentEntryInfo forbidden, GenerateMessage 'sub' got nil (x600, run qeb3b, 2026-12-01), till /reload",
      rule = "Combat Log filter functions called by an addon run its C_CombatLog filter calls tainted (engine rule)",
      pattern = "any of our code calling Blizzard_CombatLog_* functions that apply filters",
    },
    dont = "Never call Blizzard_CombatLog_QuickButton_OnClick or other filter-applying Combat Log functions; read the filter tables, and ask the player to click.",
    engine = { "forever.combatlog.quick-button-call-taints" },
    fix = "2026-12-01: the step only reads the filter and asks the player to click \"What happened to me?\" (and back) when not on it",
    seen = { "2026-12-01" },
    example = [[15:42:04 forbidden x300  CinematicDev: GetCurrentEntryInfo() (out of combat)
15:42:04 error x300  ...d_CombatLogProcessor/Blizzard_CombatLogProcessor.lua:280: bad argument #1 to 'sub' (string expected, got nil)
15:42:18 forbidden x3  CinematicDev: ClearEventFilters() (out of combat)]],
  },
  {
    id = "recorder-secret-unit-key",
    status = "fixed",
    title = "The recorder used a secret unit argument as a table key (retail, a dungeon fight)",
    match = {
      all = { "cannot be indexed with secret keys" },
      any = { "CinematicRecorder", "SimCore.lua" },
    },
    why = {
      call = "seen[unit] in SimCore.lua LookUnit, unit a secret string",
      caller = "Recorder.lua OnEvent: an event's first argument taken as the unit to look at, then SimCore's plate tokens and settings watch the same way",
      path = "recording dungeon-pull on retail (2026-12-01 07:45): an event in the fight sent its unit argument secret",
      rule = "on retail an event's unit argument can be secret, type() still \"string\" (rule retail.events.secret-unit-arg)",
      pattern = "type(x) == \"string\" as the only check before using an event's argument as a table key",
    },
    dont = "Check an event's argument with Core.Plain (a string and not secret) before using it as a key; a secret one is recorded as \"?\" and not looked at.",
    fix = "2026-12-01: Core.Plain in SimCore.lua (LookUnit, plate tokens, the settings watch) and Recorder.lua (the unit to look at, held settings)",
    engine = { "retail.events.secret-unit-arg" },
    seen = { "2026-12-01" },
    example = [[Interface/AddOns/CinematicRecorder/SimCore.lua:253: attempted to index a table that cannot be indexed with secret keys
[Interface/AddOns/CinematicRecorder/SimCore.lua]:253: in function 'LookUnit'
[Interface/AddOns/CinematicRecorder/Recorder.lua]:160: in function 'onEvent']],
  },
  {
    id = "simprobe-fight-secure-write",
    status = "fixed",
    title = "Blocked in a fight: the simulation probe wrote a secure setting on purpose (stack: only the kit's resume)",
    match = {
      all = { "resume()" },
      any = { "TestKit.lua]:1122", "in function 'resume'" },
      none = { "SetCVar", "GamepadXIVSupportTest.lua", "InputDeviceInterfaceStyle" },
    },
    why = {
      call = "SetCVar(\"nameplateMaxDistance\", <the value it had>) in a fight: ADDON_ACTION_BLOCKED, pcall ok",
      caller = "Dev/SimProbeTest.lua FightWrites (simprobe step 7), run inside the kit's step coroutine, so the stack shows only [C] resume < Dev/TestKit.lua Resume",
      path = "the probe asked whether the console's secure flag is what a fight blocks: one flagged and three unflagged settings written in a fight (simprobe run 2, q4678, 2026-12-01 05:52:27)",
      rule = "a setting with the console's secure flag can't be written in a fight, even with its own value (rule forever.cvar.secure-flag)",
      pattern = "a probe writing a secure setting in a fight to see it blocked, kept in the test after its answer was known",
    },
    dont = "A probe that triggers a block on purpose drops that write once the answer is in a rule (r:Proven or removed), so a full run blocks nothing; and the kit's blocked line names the test and step, read it: this stack alone can't say which test it was.",
    fix = "2026-12-01: nameplateMaxDistance taken out of FIGHT_WRITES (its answer in rule forever.cvar.secure-flag); the unflagged three stay (they block nothing) and run only in a full run",
    engine = { "forever.cvar.secure-flag" },
    seen = { "2026-12-01" },
    example = [[05:52:27.25 BLOCKED: ADDON_ACTION_BLOCKED: resume()
  CinematicDev: resume() (in combat)
      [C]: in function 'resume'
      [CinematicDev/Dev/TestKit.lua]:1122: in function 'Resume'
      [CinematicDev/Dev/TestKit.lua]:1021: in function <CinematicDev/Dev/TestKit.lua:1021>]],
  },
  {
    id = "plate-aura-icons-scaled-measure",
    status = "fixed",
    title = "Can't measure restricted regions in a plate aura list's layout on showing, tainted by Nameplate Quick's Crowd control Center (PlateLayout.lua AuraLook)",
    match = {
      -- (The deverror line has no stack: the message and our taint alone.)
      all = { "Can't measure restricted regions", "Frame:GetScaledRect()", "Lua Taint: Cinematic" },
    },
    why = {
      call = "AuraLook: kid:SetScale(1.4) on the plate's crowd control icons (and the debuffs' at the game's scale), kid:ClearAllPoints/SetPoint, and list:Layout() from our code to put them back",
      caller = "the RefreshList hook (hooksecurefunc on each plate's AurasFrame) and ns.RefreshPlateAuraLooks (Nameplate Quick's page refresh), new 2026-12-02, not committed",
      path = "OnNamePlateAdded -> NamePlateBase SetUnit -> OnUnitSet -> AurasFrame UpdateShownState -> list SetShown -> BaseLayoutMixin:OnShow -> GridLayout Layout -> ResizeLayout -> GetExtents -> GetScaledRect on an icon that still had our scale (only RefreshList sets it again; a pooled plate's new unit shows the list first). Plus our own list:Layout() on real plates when Center went off (step 9's x7)",
      rule = "A real plate's regions can't be measured by tainted code (engine rule: plates restricted, in and out of fights); a frame's scale set by addon code leaves the game's own later measuring of it tainted",
      pattern = "any SetScale (or our own Layout call) on a frame inside a game LayoutFrame on a nameplate; the game measures its children when it lays them out",
    },
    dont = "Don't SetScale the game's aura icons or call a real plate's list Layout from addon code: grow what's drawn inside the icon (its textures, cooldown and count frames re-anchored past its edges) and leave the frame the game's size.",
    fix = "2026-12-02, same session, before any commit: Grow re-anchors the icon's insides 5 out each side (140%), no SetScale; the put-back leaves real plates to the game's next refresh (copies still laid out at once). Not proven yet: platematch 8 counts every error in a 10 s fight; whether our SetPoint on the icons alone is let through is not known.",
    seen = { "2026-12-02" },
    example = [[Lua Error: Frame:GetScaledRect(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: Frame:GetScaledRect().
Lua Taint: CinematicDev
[C]: in function 'GetScaledRect'
[Interface/AddOns/Blizzard_SharedXMLBase/FrameUtil.lua]:216: in function 'GetUnscaledFrameRect'
[Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua]:456: in function <Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua:455>
[Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua]:508: in function 'Layout'
[Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua]:575: in function 'Layout'
[Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua]:14: in function <Interface/AddOns/Blizzard_SharedXML/LayoutFrame.lua:12>]],
    source = "test queue q213b, platematch step 8 layoutfight, Forever, 2026-12-02 09:07:44 (and 09:19:49 in the game's console)",
  },
  {
    id = "minimap-ping-callback-forbidden",
    status = "fixed",
    title = "Forbidden at load: Frames.lua registered MINIMAP_PING with RegisterEventCallback",
    match = {
      any = { "Frames.lua]:9400: in main chunk" },
      all = { "forbidden", "CinematicDev" },
    },
    why = {
      call = "pingWatcher:RegisterEventCallback(\"MINIMAP_PING\", fn) in a pcall at load",
      caller = "Frames.lua minimap Reveal on pings, added 2026-11-30 because RegisterEvent(\"MINIMAP_PING\") errors \"unknown event\" on Forever 71139 (pingtip run 1)",
      path = "load -> Frames.lua main chunk -> RegisterEventCallback -> ADDON_ACTION_FORBIDDEN (UNKNOWN(), out of combat); the pcall doesn't stop the forbidden report",
      rule = "MINIMAP_PING is a callback event with SecretPayloads + HasRestrictions; RegisterEventCallback for it is forbidden to addons on Forever (engine rule forever.minimap.ping-event-closed)",
      pattern = "any RegisterEventCallback / RegisterUnitEventCallback from addon code for a restricted event; a pcall hides errors, not forbidden reports",
    },
    dont = "Don't take MINIMAP_PING on Forever by any way but a plain pcall'd RegisterEvent; your own pings come from hooksecurefunc(Minimap, \"PingLocation\").",
    fix = "2026-11-30, same session, before any commit: the RegisterEventCallback branch removed; ns.pingWatchHow says \"event\" or \"none\"",
    seen = { "2026-11-30" },
    example = [[07:18:29 x1  forbidden  (CinematicDev)
  CinematicDev: UNKNOWN() (out of combat)
      [C]: in function 'pcall'
      [CinematicDev/Frames.lua]:9400: in main chunk]],
  },
  {
    id = "solo-split-companion",
    status = "fixed",
    title = "Another addon errors at load because our solo (addon kit) kept it but not its companion addon (Questie without QuestieDB)",
    match = {
      any = { "attempt to index global 'LibQuestieDB'", "QuestieInit.lua:428: attempt to call a nil value" },
    },
    why = {
      call = "Questie's files index the global LibQuestieDB at load; it's made by the QuestieDB addon, so with QuestieDB off it's nil",
      caller = "/cine debug solo (Dev/AddonTest.lua ns.SoloAddons), from the addon kit's solo step: Guidelime's target kept Questie (Guidelime uses it) but only required dependencies and libraries came with it",
      path = "addon kit target Guidelime -> solo keeps Guidelime + Questie -> QuestieDB (only an OptionalDep in Questie's TOC) turned off -> /reload -> Questie loads without it: 7 errors every reload; after solo off the list read stale (GetAddOnInfo's reason) so the split outlived it",
      rule = "an addon's companion addons (QuestieDB, EllesmereUI's modules) are separate entries, often only OptionalDeps; GetAddOnInfo's DISABLED reason stays stale till the next login (engine rule forever.addons.enable-no-character)",
      pattern = "any tool that turns addons on or off by the dependency list alone, or reads on/off from GetAddOnInfo's reason",
    },
    dont = "Don't keep an addon in solo without its own parts (folders starting with its name), and don't read on/off from GetAddOnInfo's reason: use GetAddOnEnableState. Every solo and solo off checks the list after the reload (ns.SoloCheck).",
    fix = "2026-11-25: solo keeps a kept addon's own parts; on/off read from the enable state; after every solo reload ns.SoloCheck says SPLIT (a kept addon loaded, a part of it that solo turned off still off) and kept addons' load errors, after solo off NOT BACK (an addon not as it was); the addon kit's probes step fails on either. Tools/offline/addontestsmarts.lua",
    seen = { "2026-11-25" },
    example = [[error: Interface/AddOns/Questie/Database/QuestieDB.lua:130: attempt to index global 'LibQuestieDB' (a nil value)
[Questie/Database/QuestieDB.lua]:130: in main chunk
error: Interface/AddOns/Questie/Modules/QuestieInit.lua:428: attempt to call a nil value
[Questie/Modules/QuestieInit.lua]:428: in function 'OnAddonLoaded']],
    source = "the dev error window, 2026-11-25 (addon kit run for Guidelime, then every reload after)",
  },
  {
    id = "gamepad-ui-cvar-blocked",
    status = "fixed",
    title = "A test turning the gamepad UI on (or back off) by its CVar: ADDON_ACTION_BLOCKED, out of a fight too (Forever)",
    match = {
      all = { "SetCVar" },
      any = { "GamepadXIVSupportTest.lua", "InputDeviceInterfaceStyle" },
    },
    why = {
      call = "SetCVar(\"InputDeviceInterfaceStyle\", ...) from addon code: protected, so ADDON_ACTION_BLOCKED (resume() when inside a test's coroutine, UNKNOWN() from its put back)",
      caller = "Gamepad XIV's ready recipe (Dev/GamepadXIVSupportTest.lua make and putBack), copying what the game's Enable Gamepad UI box does (Blizzard_SettingsDefinitions_Shared/Gamepad.lua:280-286)",
      path = "the recipe saw the gamepad UI off -> SetCVar from our code -> blocked; its putBack setting it back -> blocked again",
      rule = "the gamepad UI's CVar (InputDeviceInterfaceStyle) can only be set by the game's own settings (engine rule forever.gamepad.interface-style-protected)",
      pattern = "any of our code (tests, recipes, features) setting InputDeviceInterfaceStyle",
    },
    dont = "Don't set InputDeviceInterfaceStyle from our code: a test offers the kit's secure Turn on / Turn off button (/console from the player's click works, rule forever.gamepad.interface-style-console-click), or asks for the game's Enable Gamepad UI box.",
    check = { pattern = [[SetCVar\W[^)]*InputDeviceInterfaceStyle]] },
    fix = "2026-11-25: the recipe no longer sets it; its guide's first lines ask for the box (Escape, Options, Gamepad, Enable Gamepad UI)",
    engine = { "forever.gamepad.interface-style-protected" },
    seen = { "2026-11-25" },
    example = [[BLOCKED: ADDON_ACTION_BLOCKED: resume()
by [C]: in function 'resume' < [CinematicDev/Dev/TestKit.lua]:1082: in function 'Resume'
BLOCKED: ADDON_ACTION_BLOCKED: UNKNOWN()
by [C]: in function 'SetCVar' < [Blizzard_SharedXMLBase/CvarUtil.lua]:13 < ...[CinematicDev/Dev/GamepadXIVSupportTest.lua]:133]],
    source = "test queue run q6ff9 (gamepadxiv) and the first addon kit try for GamepadXIV, 2026-11-25",
  },
  {
    id = "studio-tip-not-words",
    status = "fixed",
    title = "Hovering a choice on a Style editor page: SetText's bad argument #1 in C.Tip (a tip that isn't words)",
    match = {
      all = { "SetText" },
      any = { "Style/Studio/Controls.lua" },
    },
    why = {
      call = "GameTooltip:SetText(shown, ...) with shown not a string",
      caller = "C.Tip's OnEnter (Style/Studio/Controls.lua), from a choice button (C.Segments: o.tip or o[3]) or a row's label (prop.tip)",
      path = "a choice list's third slot or a prop's tip holding something other than words -> C.Tip -> SetText errors",
      rule = "GameTooltip:SetText takes words first; anything else is a Lua error",
      pattern = "a tooltip fed from a list slot that can hold other things (a color, a flag)",
    },
    dont = "Don't hand C.Tip anything but words or a function giving words; a list's third slot is a tip only when it's a string.",
    check = { pattern = [[Tip\(b, o\.tip or o\[3\]\)]] },
    fix = "2026-11-25: C.Segments takes o[3] as a tip only when it's words (or a function); C.Tip shows words only and logs any other value with its button's words (studio: a tip that isn't words), so the list that sent it is named next time",
    seen = { "2026-11-25" },
    example = [[deverror: error: ...erface/AddOns/CinematicDev/Style/Studio/Controls.lua:64: bad argument #1 to 'SetText' (Usage: self:SetText(text [, color, alpha, wrap]))
[C]: in function 'SetText'
[CinematicDev/Style/Studio/Controls.lua]:64: in function <...erface/AddOns/CinematicDev/Style/Studio/Controls.lua:60>]],
    source = "the user, Forever, 17:47:35 2026-11-25, hovering choices on the Names page (reported by the Names page session)",
  },
  {
    id = "quest-details-gamepad-open",
    status = "fixed",
    title = "A search result clicked with the gamepad UI on: blocked lines, and more after it (Forever)",
    match = {
      all = { "QuestMapFrame_ShowQuestDetails", "QuestSearch.lua" },
    },
    why = {
      call = "SmartNavigation EnsureIsSecure in SelectButton / ActivateBinding (SmartNavigation.lua:84), later SetPreferredGamepadInteractTarget() forbidden",
      caller = "UI/QuestSearch.lua RowClick > OpenQuest > QuestMapFrame_OpenToQuestDetails",
      path = "our result list opened the quest by calling the game's function from the row's own OnClick",
      rule = "with the gamepad UI on, opening quest details moves the controller onto the map (WorldMapMixin:FocusDetails), which only secure code may do; under addon code it is blocked and the taint stays in the gamepad bindings",
      pattern = "calling a game function that opens a window or panel from an addon's own click, never tried with the gamepad UI on",
    },
    dont = "Don't call QuestMapFrame_OpenToQuestDetails (or show the map) from our code with the gamepad UI on: put a secure button over the control that clicks the game's own button.",
    fix = "2026-12-19: OpenQuest returns with the gamepad UI on; under the mouse a SecureActionButton (type click) over the row clicks the tracker block's HeaderButton, or QuestLogMicroButton with no block. Tools/offline/questsearch.lua section 8; /cine debug questpad",
    seen = { "2026-12-19" },
    example = [[
Interface action failed line, (out of combat)
[C]: in function 'DisplayInterfaceActionBlockedMessage'
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:84: in function <.../Blizzard_GamepadSmartNavigation/SmartNavigation.lua:74>
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:277: in function 'ActivateBinding'
[Blizzard_WorldMap/Blizzard_WorldMap.lua]:620: in function 'FocusDetails'
[Blizzard_WorldMap/Blizzard_WorldMap.lua]:536: in function 'OnOpenQuestDetails'
[Blizzard_UIPanels_Game/Mainline/QuestMapFrame.lua]:1112: in function 'QuestMapFrame_ShowQuestDetails'
[Blizzard_UIPanels_Game/Mainline/QuestMapFrame.lua]:1182: in function 'open'
[CinematicDev/UI/QuestSearch.lua]:278: in function <CinematicDev/UI/QuestSearch.lua:275>
]],
  },

  -- Menus -----------------------------------------------------------------
  {
    id = "menu-row-smartnav-fight",
    status = "fixed",
    title = "A menu opened in a fight: one blocked line per title/divider row our code added (Forever, gamepad mode on or off)",
    match = {
      all = { "SmartNavigation_MarkFrameIgnored", "SetSecureValue" },
      any = { "MenuTemplates.lua" },
    },
    why = {
      call = "SetAttribute(\"setkeyvalue\") from SmartNavigation_MarkFrameIgnored -> SecureHelper:SetSecureValue; its validate (issecure() or no combat restriction) fails, so DisplayInterfaceActionBlockedMessage",
      caller = "Emote Vision's Menu.ModifyMenu hook on MENU_UNIT_TARGET (AddSection: root:CreateDivider + root:CreateTitle(\"Emote\")); x2 = the divider + the title",
      path = "right-clicking the target frame in a fight opens the game's unit menu; our hook adds the Emote section; the game runs each row's initializer, and the title/divider initializers we created run under our taint",
      rule = "Forever's Blizzard_Menu (MenuTemplates CreateTitle/CreateDivider/CreateSpacer) always marks those rows, gamepad mode on or off (Blizzard_GamepadSmartNavigation always loads; most other game gamepad calls are behind InputUtil.IsGamepadUIEnabled(), these are not), with SmartNavigation_MarkFrameIgnored; from insecure code that goes through SetAttribute, refused in combat. Buttons only read SmartNavigation, so they're fine",
      pattern = "any root:CreateTitle / CreateDivider / CreateSpacer from our code (27 places, our own dropdowns too) on a menu that can open in a fight",
    },
    dont = "Don't call root:CreateTitle / CreateDivider / CreateSpacer: use ns.MenuTitle(root, text) / ns.MenuDivider(root) (Skin.lua), which build the same row with our own initializer and mark it only out of a fight.",
    check = { pattern = [[:Create(Title|Divider|Spacer)\(]], allow = { "Skin.lua" } },
    fix = "2026-11-23: ns.MenuTitle / ns.MenuDivider (Skin.lua); every call site moved. With SmartNavigation_MarkFrameIgnored (Forever) the row is root:CreateFrame() + our initializer (MenuVariants font string / divider, mark skipped in a fight); else the game's own row (retail unchanged). Tools/offline/menurows.lua",
    engine = { "forever.menu.title-divider-smartnav-combat" },
    seen = { "2026-11-23" },
    example = [[blocked (no event): Interface action failed line, (in combat)
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:156: in function 'SetSecureValue'
[Blizzard_GamepadSmartNavigation/Utility.lua]:50: in function 'SmartNavigation_MarkFrameIgnored'
[Blizzard_Menu/MenuTemplates.lua]:299: in function 'initializer'
[Blizzard_Menu/Menu.lua]:1034: in function <Blizzard_Menu/Menu.lua:1031>
[Blizzard_UnitPopupShared/UnitPopupShared.lua]:109: in function <.../AddOns/Blizzard_UnitPopupShared/UnitPopupShared.lua:22>
[Blizzard_UnitFrame/Mainline/TargetFrame.lua]:674: in function <...e/AddOns/Blizzard_UnitFrame/Mainline/TargetFrame.lua:624>]],
    source = "pasted 2026-11-23 (right-click target frame in a fight, Forever)",
  },
  -- Settings window -------------------------------------------------------
  {
    id = "test-close-settings-in-fight",
    status = "fixed",
    title = "A test closing Settings with HideUIPanel in a fight: one blocked line",
    match = {
      all = { "HideUIPanel", "DisplayInterfaceActionBlockedMessage", "UIParentPanelManager" },
    },
    why = {
      call = "HideUIPanel(SettingsPanel) -> UIParentPanelManager -> DisplayInterfaceActionBlockedMessage",
      caller = "a kit test's step closing the settings window after looking at a page (Dev/DotNameTest.lua:528, :544)",
      path = "a mob pulled the character mid-step (level 4, Dun Morogh); the step's close ran in combat lockdown",
      rule = "HideUIPanel on the settings window from addon code is blocked in combat lockdown",
      pattern = "17 Dev tests closed Settings with HideUIPanel(SettingsPanel), each blocked if a fight started",
    },
    dont = "Don't close the settings window with HideUIPanel from a test: use ns.TestKit.CloseSettings() (hides it directly in a fight where it isn't protected, as the settings key does).",
    check = { pattern = [[HideUIPanel\(SettingsPanel\)]], allow = { "Dev/TestKit.lua" } },
    fix = "2026-12-01: Kit.CloseSettings (Dev/TestKit.lua); every Dev test's HideUIPanel(SettingsPanel) moved to it",
    seen = { "2026-12-01" },
    example = [[blocked (no event): Interface action failed line, (in combat)
[C]: in function 'DisplayInterfaceActionBlockedMessage'
[Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua]:856: in function <...>
[Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua]:920: in function <...>
[C]: in function 'HideUIPanel']],
    source = "/cine debug dotname, queue q51cc, 2026-12-01",
  },
  {
    id = "settings-pick-in-fight-gamepad",
    status = "accepted",
    title = "Settings opened from our code in a fight: one blocked line per list row (gamepad UI)",
    match = {
      all = { "SmartNavigation", "SetSecureValue" },
      any = { "PickSettingsCategory", "OpenOptions", "OpenSettingsCategory" },
    },
    why = {
      call = "SetAttribute via SmartNavigation_SetCustomCursorAnchorPointForFrame -> SetSecureValue, blocked in combat",
      caller = "ns.PickSettingsCategory's fight branch (SettingsPanel:Show + SelectCategory), from ns.OpenOptions / the settings key",
      path = "players want the settings to open in fights (user decision 2026-11-20); OpenToCategory's ShowUIPanel is blocked then, so the panel is shown and the page picked directly",
      rule = "SelectCategory redraws the left list; every row's Init sets the gamepad cursor anchor with SetAttribute, blocked in combat under our taint",
      pattern = "opening Settings from addon code in a fight; and (2026-11-22) quieting it by a flag that only one caller set",
    },
    dont = "Don't open or pick a Settings page from our code in a fight except through ns.PickSettingsCategory, which marks the fight so the blocks stay out of the dev box; never quiet a known block by a flag a caller must remember to set: match its stack.",
    check = { pattern = [[:SelectCategory\(]], allow = { "Options.lua", "Dev/" } },
    fix = "accepted: the yellow lines are harmless (gamepad cursor not set on those rows). 2026-11-22: ns.QuietSettingsBlock also matches the stack itself (PickSettingsCategory + SetSecureValue), and PickSettingsCategory sets the fight flag for every caller",
    engine = { "forever.settings.smartnavigation-setsecurevalue-combat" },
    seen = { "2026-11-20", "2026-11-22" },
    example = [[blocked (no event): Interface action failed line, (in combat)
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:156: in function 'SetSecureValue'
[Blizzard_GamepadSmartNavigation/Utility.lua]:180: in function 'SmartNavigation_SetCustomCursorAnchorPointForFrame'
[Blizzard_Settings_Shared/Blizzard_CategoryList.lua]:106: in function 'Init'
[CinematicDev/Options.lua]:20578: in function 'PickSettingsCategory'
[CinematicDev/Options.lua]:20607: in function 'OpenOptions']],
    source = "memory: settings-open-gamepad-blocked-line",
  },
  {
    id = "settings-open-focus-line",
    status = "accepted",
    title = "One \"Interface action failed\" line when our code opens Settings (gamepad focus, no event)",
    match = { all = { "EnterFocusGroup" } },
    why = {
      call = "DisplayInterfaceActionBlockedMessage from SmartNavigation:EnterFocusGroup's EnsureIsSecure",
      caller = "Settings.OpenToCategory from ns.PickSettingsCategory (any open from our code)",
      path = "the settings key, /cine, the minimap button and Reload.lua's restore all open Settings from addon code",
      rule = "ActivateCategory -> FocusContainer -> EnterFocusGroup needs secure execution; only when not IsInFocusGroup(), so intermittent; no ADDON_ACTION_BLOCKED event; printed once a session",
      pattern = "opening Settings from addon code (unavoidable for a settings key)",
    },
    dont = "Don't trace blocked lines with event watchers alone: hook DisplayInterfaceActionBlockedMessage + chat AddMessage with debugstack (Dev/ErrorWindow.lua does).",
    fix = "accepted 2026-11-18: harmless, gamepad focus just isn't put on the page",
    engine = { "forever.settings.smartnavigation-blocked-line" },
    seen = { "2026-11-18", "2026-11-19", "2026-12-06" }, -- (q836d favstars bandlist: x4 with the gamepad UI off, 0 in q1a26 with the same opens)
    example = [[blocked (no event): Interface action failed line, (out of combat)
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:84: in function 'EnterFocusGroup'
[Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua]:900: in function 'FocusContainer']],
    source = "memory: settings-open-gamepad-blocked-line",
  },
  {
    id = "gamepad-menu-from-our-click",
    status = "fixed",
    title = "Forever gamepad UI: the minimap button's menu (MenuUtil) closed by a click off it, SetPreferredGamepadInteractTarget forbidden, then the game's own keys too till /reload",
    match = {
      all = { "SetPreferredGamepadInteractTarget" },
      any = { "Blizzard_Menu/Menu.lua" },
    },
    why = {
      call = "SetPreferredGamepadInteractTarget in GamepadMainActionBarFrame:UpdateInteractIcons (MainActionBarFrame.lua:373), on every gamepad binding stack change",
      caller = "the game's InputBindingManager (RemoveSet / AddBindingSet > CheckCoreBindingActive), from Menu.lua:69 GLOBAL_MOUSE_DOWN closing our menu, later from OPENCHAT / TOGGLEGAMEMENU",
      path = "MinimapButton.lua ShowMenu > ns.ContextMenu > MenuUtil.CreateContextMenu from our click: the menu's gamepad binding group is made under our taint; its close and every later binding change then run tainted",
      rule = "a Blizzard_Menu opened from addon code with Forever's gamepad UI on leaves the gamepad binding system blamed on the addon till /reload; a plain addon frame touches no binding set",
      pattern = "MenuUtil / ns.ContextMenu opened from our code outside Settings with the gamepad UI on",
    },
    dont = "With the gamepad UI on, don't open the game's menu system from a click of ours out in the world; use a plain frame (MinimapButton.lua ShowPadMenu). C_Timer.After(0, BlizzardFn) is NOT a clean route (qd4ff: ToggleGameMenu from a timer, 3 forbidden).",
    fix = "2026-12-05: with InputUtil.IsGamepadUIEnabled(), the minimap button's left-click menu is our own small window (CineMode box, Why button), closed by a click off it; /cine debug padclose menu pins it. The player's Settings blocks (OpenOptions from the right-click, the close, Escape, chat) came after the menu's in the same session: on the fixed menu that whole way is clean (padclose settings, run qb8ae 10/10, 0 blocked), so no Settings change",
    engine = { "forever.gamepad.menuutil-from-addon-taints-bindings" },
    seen = { "2026-11-30", "2026-12-05" },
    example = [[ADDON_ACTION_FORBIDDEN: SetPreferredGamepadInteractTarget()
[Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'
[Blizzard_GamepadSharedUtility/InputBindingStack/InputBindingManager.lua]:190: in function 'RemoveSet'
[Blizzard_Menu/Menu.lua]:69: in function <Blizzard_Menu/Menu.lua:60>]],
    source = "Discord bugs thread 2026-11-30 / 2026-12-05 (v2.1.36, v2.1.41); test queue qd4ff",
  },
  {
    id = "gamepad-menu-in-settings-line",
    status = "fixed",
    title = "Forever gamepad UI: every menu of ours opened in Settings (\"Reset...\", \"...\", dropdowns) prints the \"Interface action failed\" line, no event",
    match = {
      all = { "Blizzard_GamepadSmartNavigation/SmartNavigation.lua", "FrameControlsManager.lua" },
      any = { "HandlePanelOpen", "SuspendCursor", "SetActiveFrame" },
    },
    why = {
      call = "SmartNavigation EnsureIsSecure (SmartNavigation.lua:74-84: issecure() else DisplayInterfaceActionBlockedMessage) in SetActiveFrame (:905) and SuspendCursor; no ADDON_ACTION event",
      caller = "our click: Options.lua MakePageBar's more:OnClick > ns.ContextMenu (Skin.lua) > MenuUtil.CreateContextMenu; the same for every ns.ContextMenu / ns.MenuDropdown menu of ours",
      path = "Menu.lua:1848 OnShow triggers MenuProxy.OnShow under our taint; FrameControlsManager.lua:248 (gamepad UI on) suspends Settings, SuspendCursor, then FrameShown(menu) > FocusFrame > EnableNavigation > HandlePanelOpen > SetActiveFrame: each checks issecure() and prints the line (x3 per open from a real Reset... click, x7 in q97e3)",
      rule = "forever.gamepad.menu-in-settings-suspendcursor-line: a Blizzard_Menu opened from addon code with the gamepad UI on is never secure for SmartNavigation; inside Settings the bindings stay the game's (q97e3: 0 events, open and close clean), so only the line, and the controller isn't put on the menu",
      pattern = "MenuUtil menus (ns.ContextMenu, ns.MenuDropdown) opened from our code with InputUtil.IsGamepadUIEnabled()",
    },
    dont = "Don't open the game's menus yourself: right-click menus through ns.ContextMenu, dropdowns through ns.MenuDropdown (or ns.PadDropdown on one made by hand). With the gamepad UI on they open in our own window (Skin.lua ns.OpenPadMenu), never MenuUtil.",
    check = { pattern = [[MenuUtil\.Create\w*ContextMenu\(|MenuUtil\.CreateButtonMenu\(|CreateFrame[(,] *"DropdownButton"]], allow = { "Skin.lua", "UI/ChatCopy.lua", "Dev/", "Tools/" } },
    fix = "2026-12-10 (the user chose it over accepting the line): with InputUtil.IsGamepadUIEnabled(), ns.ContextMenu and every ns.MenuDropdown / ns.PadDropdown dropdown run their generator on a stand-in description and draw it in our window CinematicPadMenu, handed to the controller with FrameShown out of fights; the game's menu never opens. Tools/offline/padmenu.lua (every page's dropdowns and the page bar's menu, click answers as the game's); /cine debug padclose drop in game",
    engine = { "forever.gamepad.menu-in-settings-suspendcursor-line" },
    seen = { "2026-12-05", "2026-12-10" },
    example = [[blocked (no event): Interface action failed line, (out of combat)
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:84: in function <.../Blizzard_GamepadSmartNavigation/SmartNavigation.lua:74>
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:905: in function 'SetActiveFrame'
[Blizzard_GamepadSmartNavigation/SmartNavigation.lua]:1768: in function 'func'
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:182: in function 'HandlePanelOpen'
[Blizzard_GamepadSharedUtility/FrameControlsManager.lua]:21: in function <...izzard_GamepadSharedUtility/FrameControlsManager.lua:16>
[Blizzard_GamepadSharedUtility/FrameControlsManager.lua]:264: in function <...izzard_GamepadSharedUtility/FrameControlsManager.lua:248>]],
    source = "the user, Forever, 12:25 2026-12-10, clicking \"Reset...\" at the Cinematic page's top right (x3); test queue q97e3 (padclose drop)",
  },
  {
    id = "gamepad-popup-from-our-code",
    status = "fixed",
    title = "Forever gamepad UI: a popup of ours (StaticPopup) closed with its button, SetPreferredGamepadInteractTarget forbidden, the game's bindings blamed on Cinematic till /reload",
    match = {
      all = { "SetPreferredGamepadInteractTarget" },
      any = { "StaticPopupGamepad.lua", "StaticPopup_OnHide", "HandlePopupHide" },
      -- (A test's popup: gamepad-popup-from-test-code.)
      none = { "/Dev/" },
    },
    why = {
      call = "SetPreferredGamepadInteractTarget in GamepadMainActionBarFrame:UpdateInteractIcons (MainActionBarFrame.lua:373)",
      caller = "StaticPopup_OnClick > Hide > StaticPopup_OnHide > StaticPopupGamepad.lua:260 HandlePopupHide > FrameControlsManager FrameHidden (the last shown frame gone) > DeactivateBindingGroup > RemoveSet",
      path = "StaticPopup_Show of our StaticPopupDialogs entry (any of ours: the Reload ask, Turn off, the shoulder notice...) with the gamepad UI on; the click reads our dialog's fields, so the close runs tainted",
      rule = "with Forever's gamepad UI on, the game's popups shown with an addon's dialog put the popup bindings on the gamepad stack; their close is blamed on the addon, and currentCoreBindingActive stays tainted till /reload. Show is clean; a plain addon frame is clean",
      pattern = "StaticPopup_Show from our code with the gamepad UI on",
    },
    dont = "Don't call StaticPopup_Show / _Hide / _Visible for our popups: ns.ShowPopup / ns.HidePopup / ns.PopupVisible (QoL/Reload.lua), our own window with the gamepad UI on.",
    check = { pattern = [[StaticPopup_(Show|Hide|Visible)\(]], allow = { "QoL/Reload.lua", "Dev/", "Tools/" } },
    fix = "2026-12-05: ns.ShowPopup shows our own window (CinematicPadPopup) reading the same StaticPopupDialogs entry when InputUtil.IsGamepadUIEnabled(), the game's popup otherwise; every call of ours moved to it; Tools/offline/reload.lua pins it offline, /cine debug padclose popup in game",
    engine = { "forever.gamepad.staticpopup-from-addon-taints-bindings" },
    seen = { "2026-12-05" },
    example = [[ADDON_ACTION_FORBIDDEN: SetPreferredGamepadInteractTarget()
[Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'
[Blizzard_GamepadSharedUtility/InputBindingStack/InputBindingManager.lua]:190: in function 'RemoveSet'
[Blizzard_StaticPopup/StaticPopupGamepad.lua]:260: in function <...e/AddOns/Blizzard_StaticPopup/StaticPopupGamepad.lua:226>
[Blizzard_StaticPopup/StaticPopup.lua]:663: in function 'StaticPopup_OnHide']],
    source = "test queue q97e3 (padclose popup), found asking where else the minimap menu's error could happen",
  },
  {
    id = "gamepad-popup-from-test-code",
    status = "fixed",
    title = "Forever gamepad UI: a test's own StaticPopup closed from the test kit, SetPreferredGamepadInteractTarget forbidden, then every later binding change of that session too",
    match = {
      all = { "SetPreferredGamepadInteractTarget", "/Dev/" },
      any = { "StaticPopupGamepad.lua", "StaticPopup_OnHide", "HandlePopupHide" },
    },
    why = {
      call = "SetPreferredGamepadInteractTarget in GamepadMainActionBarFrame:UpdateInteractIcons (MainActionBarFrame.lua:373)",
      caller = "Dev/KitCheckTest.lua step popupbox: StaticPopup_Hide(\"CINEMATIC_KITCHECK_POPUP\") from the kit's coroutine (TestKit.lua Resume) > StaticPopup_OnHide > FrameControlsManager FrameHidden > DeactivateBindingGroup > RemoveSet",
      path = "the step showed the game's popup itself (StaticPopup_Show) to check the test box sits under it, with Forever's gamepad UI on: the popup's bindings went on the gamepad stack from our code",
      rule = "forever.gamepad.staticpopup-from-addon-taints-bindings: the game's popup shown by an addon, with the gamepad UI on, has its close blamed on the addon and leaves currentCoreBindingActive tainted till /reload (gamepad-bindings-blamed-after-taint: the next tests' Settings opens and the spellbook's focus, same session)",
      pattern = "a Dev/ test calling StaticPopup_Show: gamepad-popup-from-our-code's fix moved the addon to ns.ShowPopup, but its check let Dev/ through, so the tests kept the game's popup",
    },
    dont = "In a test, show popups with ns.ShowPopup / ns.HidePopup / ns.PopupVisible, as the addon does. A test that needs the game's own popup (its placement, its reload) declares gamepad = false and marks the line -- dont-ok: gamepad-popup-from-test-code.",
    check = { pattern = [[StaticPopup_Show\(]], allow = { "QoL/Reload.lua", "Tools/" } },
    fix = "2026-12-10: KitCheckTest popupbox and ReloadCoverTest show through ns.ShowPopup (our window with the gamepad UI on, the game's otherwise); reloadpaths, resetpopup and profileparts need the game's own popup: gamepad = false, their lines dont-ok. Proven: kitcheck popupbox with the gamepad UI on (q8d2f): our window CinematicPadPopup, the box 10 px under it, 0 blocked, 0 forbidden (qa549 had run with it off, proving nothing)",
    engine = { "forever.gamepad.staticpopup-from-addon-taints-bindings" },
    seen = { "2026-12-10" },
    example = [[forbidden: CinematicDev: SetPreferredGamepadInteractTarget() (out of combat) [in kitcheck step 6/8 popupbox]
[Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'
[Blizzard_GamepadSharedUtility/InputBindingStack/InputBindingManager.lua]:190: in function 'RemoveSet'
[Blizzard_GamepadSharedUtility/InputBindingStack/BindingSetFactory.lua]:254: in function 'DeactivateBindingGroup'
[Blizzard_StaticPopup/StaticPopup.lua]:663: in function 'StaticPopup_OnHide'
[Blizzard_StaticPopup_Game/GameDialog.lua]:767: in function <AddOns/Blizzard_StaticPopup_Game/GameDialog.lua:766>
[CinematicDev/Dev/TestKit.lua]:1507: in function 'Resume']],
    source = "test queue run 2026-12-10 15:29 (Forever), kitcheck step 6 popupbox; claimed by the queue's error sweep",
  },
  {
    id = "gamepad-bindings-blamed-after-taint",
    status = "fixed",
    title = "Forever gamepad UI: the game's own binding changes (Settings opening, the spellbook's focus) forbidden SetPreferredGamepadInteractTarget, blamed on Cinematic, after an earlier taint that session",
    match = {
      all = { "SetPreferredGamepadInteractTarget" },
      any = { "function 'ActivateBindingGroup'", "SetUIFocusState" },
      none = { "StaticPopup_OnHide", "StaticPopupGamepad.lua", "HandlePopupHide", "Blizzard_Menu/Menu.lua" },
    },
    why = {
      call = "SetPreferredGamepadInteractTarget in GamepadMainActionBarFrame:UpdateInteractIcons (MainActionBarFrame.lua:373), on every binding stack change",
      caller = "none of its own: SettingsPanel:Open > ActivateBindingGroup (a test's Settings open), or FrameControlsManager SetUIFocusState > DeactivateBindingGroup (the spellbook's focus, game code only)",
      path = "earlier in the same session something of ours put the game's bindings on the gamepad stack (2026-12-10: kitcheck's popup, gamepad-popup-from-test-code, 37 s and 82 s before, no /reload between)",
      rule = "forever.gamepad.staticpopup-from-addon-taints-bindings: currentCoreBindingActive stays tainted till /reload, so every later stack change is blamed on the addon, whoever makes it",
      pattern = "a first taint of the gamepad binding stack (the game's popup or menu opened from our code with the gamepad UI on); these are its echoes",
    },
    dont = "Don't fix these where they show: find the session's FIRST SetPreferredGamepadInteractTarget forbidden (its stack names our popup or menu) and fix that one; a /reload clears these.",
    fix = "2026-12-10: nothing of their own; the first taint fixed (gamepad-popup-from-test-code). Seen again = look for an earlier taint in that session",
    engine = { "forever.gamepad.staticpopup-from-addon-taints-bindings" },
    seen = { "2026-12-10" },
    example = [[forbidden: CinematicDev: SetPreferredGamepadInteractTarget() (out of combat) [in selftextpage step 10/16 page]
[Blizzard_GamepadActionBars/MainActionBarFrame.lua]:373: in function 'UpdateInteractIcons'
[Blizzard_GamepadSharedUtility/InputBindingStack/InputBindingManager.lua]:164: in function 'AddBindingSet'
[Blizzard_GamepadSharedUtility/InputBindingStack/BindingSetFactory.lua]:247: in function 'ActivateBindingGroup'
[Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua]:307: in function 'Open'
[Blizzard_Settings_Shared/Blizzard_SettingsPanel.lua]:314: in function 'OpenToCategory'
[CinematicDev/Dev/TestKit.lua]:1507: in function 'Resume']],
    source = "test queue run 2026-12-10 15:29-15:30 (Forever): selftextpage step page, then bookgroup (FrameControlsManager SetUIFocusState), after kitcheck's popup",
  },
  {
    id = "secreterror-test-on-purpose",
    status = "accepted",
    title = "The secreterror test's own ERROR line, \"(error text kept secret by the game)\", made on purpose",
    match = {
      all = { "kept secret by the game", "test stack" },
    },
    why = {
      call = "ns.ReportError(secret text, \"test stack...\") in Dev/SecretErrorTest.lua step 3 report",
      caller = "the test itself: it hands the error catcher a secret string made from your (secret) mana",
      path = "step 3 checks a secret error is logged under the plain stand-in line, so it makes one; the queue's error sweep reads every ERROR line and claimed it",
      rule = "an error text can be secret on Forever (another addon's, relayed); the catcher must log a stand-in, never read it",
      pattern = "a test that writes an error line on purpose to check how it's logged",
    },
    dont = "Don't take this line out of the test: it's what step 3 checks. A real secret error has a real stack, never \"test stack\".",
    fix = "accepted 2026-12-10: on purpose; known by its stack (\"test stack: /cine debug secreterror, on purpose\"), so the sweep skips it",
    seen = { "2026-12-10" },
    example = [[ERROR: (error text kept secret by the game)
test stack: /cine debug secreterror, on purpose]],
    source = "test queue run 2026-12-10 15:24 (Forever), secreterror step 3; claimed by the queue's error sweep",
  },
  {
    id = "bufframe-secret-expiration-tainted",
    status = "open",
    title = "Forever gamepad UI: the game's buff frame errors on secret aura times \"while execution tainted by CinematicDev\" (BuffFrame.lua 1234/1338/912), hundreds a minute till /reload, SetPreferredGamepadInteractTarget forbidden with it",
    match = {
      all = { "Blizzard_BuffFrame/BuffFrame.lua" },
      any = { "tainted by 'Cinematic", "tainted by Cinematic" },
    },
    why = {
      call = "arithmetic and compares on a secret expirationTime / auraInstanceID in the game's own code: CalculateTimeLeft (:1234, each button's OnUpdate), UpdateExpirationTime (:1338, from the UNIT_AURA handler :338 > :353 > :681 > :214), the gamepad aura tooltip's timer (:912)",
      caller = "not known yet: no Cinematic frame in any stack. The UNIT_AURA path errors at :1338 after UpdatePlayerBuffs' own arithmetic on the same time ran clean, so the taint starts partway through the update, from a slot an addon wrote that the update reads (issecurevariable rule: a slot written by addon code taints every read of it)",
      path = "not known yet. q6737: first error in the same instant as a safety stop (ns.Suspend > RestoreEverything), 7 s into the session, Warsong Gulch, raid group, CineMode on. qb2ea: after Settings opened and a MenuUtil menu shown by our code (blocked lines, a forbidden), at a fight's start. Ruled out alone, solo out of a fight in Darnassus (q3494, 0 slots, 0 errors): our pad menu opened and shut, a safety stop and resume. Ruled out by reading: CVarCallbackRegistry's cache (cached only when issecure()), the gamepad setup (secureexecuterange)",
      rule = "not known yet: which slot. Dev/PadCloseTest.lua ns.BuffTaintCatch scans every slot the buff frame, its buttons and footer, the CVar copy, SmartNavigation, FrameControlsManager, InputBindingManager and the globals the buff code reads, on the session's first such error, into /cine log bufftaint lines",
      pattern = "not known yet",
    },
    dont = "Don't patch the buff frame or quiet these errors: read the session's bufftaint lines (the slot and who wrote it), then fix the write of ours.",
    seen = { "2026-12-05", "2026-12-16" },
    example = [[Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua:1338: attempt to compare field 'expirationTime' (a secret number value, while execution tainted by 'CinematicDev')
Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua:1234: attempt to perform arithmetic on local 'expirationTime' (a secret number value, while execution tainted by 'CinematicDev')
[Blizzard_BuffFrame/BuffFrame.lua]:1234: in function 'CalculateTimeLeft'
[Blizzard_BuffFrame/BuffFrame.lua]:1272: in function <Blizzard_BuffFrame/BuffFrame.lua:1243>]],
    source = "test queue runs qb2ea (2026-12-05 22:29, favorites) and q6737 (2026-12-16 03:59, uncoveredcheck in Warsong Gulch); probe q3494",
  },
  {
    id = "script-limit-minimap-page",
    status = "open",
    title = "Forever: \"insecure scripts exceeded execution limit for addon CinematicDev\" at Diagnostics.lua:-1, x21, in one 19 s frame as the Minimap settings page opened",
    match = {
      all = { "insecure scripts exceeded execution limit" },
    },
    why = {
      call = "the game's time limit for addon scripts in one frame: once over it, each of our scripts that runs is stopped with this error (21 that frame)",
      caller = "the stopped ones are our update loops: every ns.SetOnUpdate loop runs in Diagnostics.lua's Protect wrapper, hence \"Diagnostics.lua:-1\"; the frame's time went before them, in the kit's ns.OpenOptions(\"Minimap\") (stylelinks step 3, right after Tooltips; its verdict came after, so that call finished)",
      path = "stylelinks step 3 forward opens each settings page; Minimap's open was one 19437 ms frame (wiggle freeze line, 15:28:42), the other pages 1-1.3 s each in that session",
      rule = "not known yet: offline the same open (gamepad UI on) is 1.2M Lua instructions with no loop, so the time is in game calls. Ruled out: the Dot names list's tooltip name measures (q2778: 294 measures, 10 ms of a 19399 ms first open). Reproduced twice (q2778 19.4 s, q529a 14.0 s), first open only (later ones 0.3-0.8 s); a later open's split (q529a) had 25 ms in the page's OnShow and 293 ms outside it. With the gamepad UI OFF (q1cb2, dotname firstopen, the session's first Minimap open): 86 ms (103 to the next frame), the page's own OnShow 49 ms (Dot names list 27). So the 14-19 s is the gamepad UI's work in our call, not our code: the game's gamepad navigation (rule forever.gamepad.opentocategory-bounces-back: it re-picks the line after every OpenToCategory) over the page's frames, which part of it not yet measured",
      pattern = "a settings page opened from our code with Forever's gamepad UI on; why Minimap's first open costs 14-19 s there when other pages cost 0.2-1.5 s is not known yet (its frame count? the Dot names list's rows?); Tools/tests/script-limit-minimap.md has the runs",
    },
    dont = "Don't read the file in this error as the cause: it's whichever loop of ours ran after the frame's time was spent. Look for the long frame (wiggle freeze / profiler) before it.",
    seen = { "2026-12-10" },
    example = [[Interface/AddOns/CinematicDev/Diagnostics.lua:-1: insecure scripts exceeded execution limit for addon CinematicDev]],
    source = "test queue run 2026-12-10 15:28 (Forever), stylelinks step 3 forward; claimed by the queue's error sweep",
  },
  {
    id = "settings-list-tainted-escape-options",
    status = "fixed",
    title = "Escape > Options in a fight: every settings row blocked (left list tainted by an earlier open of ours)",
    match = {
      -- (Rows: SmartNavigation_SetButtonFrame; left list lines:
      -- SetCustomCursorAnchorPointForFrame. The game's open comes from the
      -- Game Menu; 2026-11-22's stack had only the second, and matched nothing.)
      all = { "SmartNavigation", "SetSecureValue" },
      any = { "SmartNavigation_SetButtonFrame", "GameMenuFrame" },
      none = { "PickSettingsCategory", "OpenOptions", "OpenSettingsCategory" },
    },
    why = {
      call = "SetSecureValue from every settings row's SmartNavigation_SetButtonFrame and list line's SetCustomCursorAnchorPointForFrame (1756 lines)",
      caller = "none in the stack: the game's own Escape > Options; ours came earlier in the session",
      path = "our SelectCategory of an AddOns-tab page switched the list's category set (Game -> AddOns) and rebuilt it under our taint; out of a fight that's now OpenToCategory (clean), but IN a fight ns.PickSettingsCategory still calls SelectCategory (players want settings in fights, 2026-11-20)",
      rule = "SetCategorySet + CreateCategories from addon code leave the list's fields written by us till /reload; the game's later rebuild reads them tainted",
      pattern = "calling SettingsPanel:SelectCategory from our code, in or out of a fight",
    },
    dont = "Don't call SettingsPanel:SelectCategory from our code; pick pages with Settings.OpenToCategory, only in ns.PickSettingsCategory. In a fight with the gamepad UI, open the window with no pick and pick once the fight ends.",
    check = { pattern = [[Settings\.OpenToCategory\(]], allow = { "Options.lua", "Dev/" } },
    fix = "2026-11-20: ns.PickSettingsCategory = OpenToCategory out of combat (/cine debug taintopen 7 PASS). 2026-11-22 /cine debug fightopen step 3 FAIL: an in-fight open of ours, then Escape > Options in a new fight = dev box +1756 (players: yellow line once a session, the game prints it once). 2026-11-22 user picked: with the gamepad UI, ns.OpenOptions in a fight = panel:Show() with no pick, our page picked by OpenToCategory at PLAYER_REGEN_ENABLED if still open (Tools/offline/quietblock.lua); /cine debug fightopen 4/4 PASS in game 2026-11-22: Escape > Options in a later fight 0 blocked, Card Vision picked after the fight",
    engine = { "forever.settings.addon-categoryset-taints-list", "forever.settings.show-in-fight-no-pick-clean" },
    seen = { "2026-11-20", "2026-11-22" },
    example = [[blocked (no event): Interface action failed line, (in combat)
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:156: in function 'SetSecureValue'
[Blizzard_GamepadSmartNavigation/Utility.lua]:120: in function 'SmartNavigation_SetButtonFrame']],
    source = "memory: settings-open-gamepad-blocked-line",
  },
  {
    id = "settings-social-oauth",
    status = "accepted",
    title = "Settings > Social: \"has been blocked\" popup for IsUserOAuthed after our code opened Settings",
    match = { all = { "IsUserOAuthed" } },
    why = {
      call = "IsUserOAuthed() in Blizzard_SettingsDefinitions_Frame/Social.lua",
      caller = "none in the stack; any earlier Settings open from our code this session",
      path = "opening Settings from code writes the category list's current category tainted",
      rule = "every later page change reads it first, so the taint lasts till /reload",
      pattern = "opening Settings from addon code (unavoidable for a settings key)",
    },
    dont = "Don't re-investigate: no taint-free open exists (timers, hooks, secure-call helpers, nil all keep the taint).",
    fix = "accepted 2026-11-11: harmless, Social's rows blank that session",
    engine = { "forever.settings.open-from-code-taints-social" },
    seen = { "2026-11-11" },
    example = [[forbidden: CinematicDev: IsUserOAuthed() (out of combat)
[Blizzard_SettingsDefinitions_Frame/Social.lua]:40: in function <...>]],
    source = "memory: settings-open-taint",
  },
  {
    id = "settings-close-game-menu",
    status = "fixed",
    title = "Closing Settings from our code: blocked popup (ToggleGameMenu)",
    match = { all = { "ToggleGameMenu" } },
    why = {
      call = "ToggleGameMenu, protected for addons",
      caller = "our SettingsPanel:Close() (Toggle settings key)",
      path = "the key closes the window it opened",
      rule = "Close() without true goes back to the Game Menu (TransitionBackOpeningPanel -> ToggleGameMenu)",
      pattern = "SettingsPanel:Close() with no argument",
    },
    dont = "Always close Settings from our code with SettingsPanel:Close(true).",
    check = { pattern = [[SettingsPanel:Close\(\s*\)]] },
    fix = "2026-11-06: Close(true)",
    seen = { "2026-11-06" },
    example = [[blocked: CinematicDev: ToggleGameMenu() (out of combat)]],
    source = "memory: settings-close-game-menu",
  },

  -- Blocked game functions ------------------------------------------------
  {
    id = "quit-from-addon",
    status = "fixed",
    title = "Quit/Logout from our popup button: forbidden",
    match = { any = { "Quit()", "ForceQuit()", "Logout()" }, all = { "forbidden" } },
    why = {
      call = "Quit (OnAccept of our popup)",
      caller = "CINEMATIC_WORLD_TEXT_RESTART's Exit game button",
      path = "a setting that needs a restart offered to quit for the player",
      rule = "Quit, ForceQuit and Logout are the game's alone; addon code calling them is forbidden",
      pattern = "a popup button wired to a game exit function",
    },
    dont = "Never call Quit, ForceQuit or Logout; tell the player to restart instead.",
    check = { pattern = [[(?<![\w.:])(Quit|ForceQuit|Logout)\(]] },
    fix = "2026-11-10: the popup has only a Close button",
    seen = { "2026-11-10" },
    example = [[forbidden: CinematicDev: OnAccept() Quit() (out of combat)]],
    source = "memory: quit-forbidden",
  },
  {
    id = "reloadui-blocked-forever",
    status = "fixed",
    title = "ReloadUI from our code: blocked on Forever (UNKNOWN() via C_UI.Reload)",
    match = { any = { "C_UI.Reload", "ReloadUI" } },
    why = {
      call = "C_UI.Reload (ADDON_ACTION_BLOCKED UNKNOWN())",
      caller = "ReloadUI() in our code, from a timer or a plain button's OnClick",
      path = "settings that need a reload reloaded for the player",
      rule = "Forever blocks ReloadUI from addon code, even from a click; a secure /reload macro button works",
      pattern = "calling ReloadUI directly",
    },
    dont = "Never call ReloadUI directly: ns.Reload(), a cineReload popup button, or ns.ReloadOrAsk(text).",
    check = { pattern = [[(?<![\w.:])ReloadUI\(]], allow = { "QoL/Reload.lua", "Dev/" } },
    fix = "2026-11-20: QoL/Reload.lua (secure macro cover on Forever)",
    engine = { "forever.reloadui.blocked" },
    seen = { "2026-11-20" },
    example = [[blocked: CinematicDev: UNKNOWN() (out of combat)
[C]: in function 'C_UI.Reload']],
    source = "memory: reload-blocked-forever",
  },
  {
    id = "setuivisibility-in-fight",
    status = "fixed",
    title = "Hiding the UI in a fight: SetUIVisibility blocked",
    match = { all = { "SetUIVisibility" } },
    why = {
      call = "SetUIVisibility, blocked in combat for addons",
      caller = "HideUI.lua (CineShot key)",
      path = "CineShot hides the UI for a screenshot",
      rule = "a key binding doesn't make it safe; a blocked show can leave the UI hidden",
      pattern = "SetUIVisibility with no InCombatLockdown() check",
    },
    dont = "Never call SetUIVisibility in a fight: refuse it, and wait for PLAYER_REGEN_ENABLED to bring the UI back.",
    fix = "HideUI.lua refuses in fights, BringBack waits for the fight's end",
    seen = { "2026-11" },
    example = [[blocked: CinematicDev: action SetUIVisibility() (in combat)]],
    source = "memory: setuivisibility-blocked",
  },

  -- Safety notes ------------------------------------------------------------
  {
    id = "tooltip-player-unit-secret-note",
    status = "accepted",
    title = "safety note: Tooltip player unit, a secret value was skipped (said once a session, not an error)",
    match = { all = { "Tooltip player unit", "a secret value was skipped" } },
    why = {
      call = "ns.NoteSecretSkip(\"Tooltip player unit\") in IsPlayerUnit (UI/TooltipParts.lua:382), Diagnostics.lua:666 logs it under 'safety'",
      caller = "a tooltip on a unit whose GUID is secret (a fight on Forever), the tooltip parts' player check",
      path = "a tooltip whose unit has a secret GUID (any mob in a dungeon) -> UnitIsPlayer a plain no -> the check took the secret GUID as no and said so once, a false alarm for a mob; since 2027-01-02 (B363) only when UnitPlayerControlled can't be read either (q99bd, bartaint bagfight, 2026-12-23 14:01, x1: the tooltip of a bag item hovered in a fight; no Cinematic line in the dev box)",
      rule = "a secret GUID can't be tostring'd and searched; skipping it is the designed answer, and the once-a-session line is the insurance that shows a quiet feature (Diagnostics.lua:661)",
      pattern = "a ns.NoteSecretSkip line counted as a dev error by the kit",
    },
    dont = "Don't fix this line by removing the note: it is how a silent skip shows. Not an error of the feature under test.",
    fix = "accepted 2026-12-23: a designed once-a-session note, nothing is broken; the kit lists it as NEW only because no entry named it. Since 2027-01-02 these notes stay in the log but are kept out of the dev error box (ns.Log's quiet argument; Tools/offline/errorsource.lua): seen there again = the quieting broke",
    seen = { "2026-12-23", "2027-01-02" },
    example = [[safety x1: Tooltip player unit: a secret value was skipped (said once a session) | at nil | (no Cinematic line: ?)]],
    source = "test queue q99bd, /cine debug bartaint bagfight, Forever, 2026-12-23 14:01",
  },
  {
    id = "player-by-guid-only",
    status = "fixed",
    title = "B363: a unit whose ID the game hides was taken as no player (an enemy player in the Hostile NPCs color)",
    match = { all = { "B363", "hidden ID", "not a player" } },
    why = {
      call = "no error: UnitGUID gives a secret value, skipped, and the answer falls to 'not a player'",
      caller = "PlateKinds.Unit, ColourBy, TintUnit, PaintGameFriend (PlateParts.lua), PlateKind (Effects.lua), IsPlayer (PlateGuild.lua), IsPlayerUnit (TooltipParts.lua)",
      path = "a plate or tooltip of a player in a battleground -> their GUID secret -> the GUID test fails -> colored, sorted and cut as an NPC",
      rule = "forever.plate.names-in-battleground: enemy plates' GUID secret 18 of 18, friends' 124 of 877; UnitIsPlayer, UnitPlayerControlled and UnitReaction stay readable; UnitIsPlayer says no for a friend just buffed (forever.unit.unitisplayer-false)",
      pattern = "guid:find(\"^Player%-\") as the whole test for a player, a secret guid going down the 'no' path",
    },
    dont = "Ask ns.IsPlayerUnit(unit): true, false, or nil when the game won't say. Only a GUID with no unit (a combat log's, a chat line's) is read by its text.",
    -- (The lines there on 2027-01-02, read one by one, are in baseline.txt: they need the GUID itself, or ask another way too.)
    check = { pattern = [=[["']\^Player|==\s*["']Player-["']]=], allow = { "Dev/" }, baseline = true },
    fix = "2027-01-02: one shared check, ns.IsPlayerUnit (Core.lua), in all seven places. Tools/offline/playerunitmatrix.lua: 168 cells, both clients.",
    seen = { "2027-01-02" },
    example = [[B363: a plate with a hidden ID colored as not a player]],
    source = "the user, 2027-01-02, from the tooltip's secret note; shown offline, not seen in game",
  },
  -- Taint -------------------------------------------------------------------
  {
    id = "bag-globals-taint",
    status = "fixed",
    title = "Bag item right-click forbidden (UseContainerItem) after we wrote a bag global",
    match = { all = { "UseContainerItem" } },
    why = {
      call = "UseContainerItem, protected on Forever",
      caller = "none in the stack: the game's own click; CombineBags.lua had written ENDING_BAG_INDEX",
      path = "widening the combined backpack to profession bags",
      rule = "the game reads that global in its click path; written by us it taints every bag click till /reload",
      pattern = "writing a Blizzard global or replacing a method on a game frame",
    },
    dont = "Never write Blizzard globals or replace methods on game frames; only hooksecurefunc.",
    check = { pattern = [[(?<![\w.])ENDING_BAG_INDEX\s*=(?!=)]] },
    fix = "2026-11-10: CombineBags removed",
    seen = { "2026-11-10" },
    example = [[forbidden: CinematicDev: UseContainerItem() (out of combat)]],
    source = "memory: combine-bags-taint",
  },
  {
    id = "test-global-swap-taint",
    status = "fixed",
    title = "CompactUnitFrame errors on secret health after a test swapped the game's unit functions",
    match = { all = { "CompactUnitFrame", "tainted by CinematicDev" }, any = { "maxHealth", "UpdateHealPrediction" } },
    why = {
      call = "CompactUnitFrame_UpdateHealPrediction compares secret maxHealth under our taint (x1322)",
      caller = "none in the stack: the game's raid/party frame update; Dev/PvpCardTest.lua had set _G.UnitExists, UnitGUID, UnitIsPlayer, UnitCanAttack, UnitIsUnit, IsInInstance for one call and put them back",
      path = "a test pretending a duel by making the game's unit reads say your target is an enemy player",
      rule = "a global written by addon code stays tainted till /reload, even written back to the same function; every game frame calling it then runs tainted and secret values error",
      pattern = "writing a Blizzard global for a moment (pretend/stub in a game test)",
    },
    dont = "Never write a game global from in-game code, not even for a moment: hand pretend reads in as an argument (ns.CardPvpFight(reads)). Stubbing globals is for the offline stand-in only.",
    check = { pattern = [[_G(\.(Unit\w+|IsInInstance|GetInstanceInfo|C_\w+)|\[\w+\])\s*=(?!=)]], allow = { "Tools/" } },
    fix = "2026-11-23: CombatVision.lua's PvP check takes a reads table; the test hands it pretend ones",
    seen = { "2026-11-23" },
    example = [[error (Blizzard_UnitFrame, tainted by CinematicDev)
...ddOns/Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1205: attempt to compare local 'maxHealth' (a secret number value, while execution tainted by 'CinematicDev')
[Blizzard_UnitFrame/Shared/CompactUnitFrame.lua]:1205: in function 'CompactUnitFrame_UpdateHealPrediction']],
    source = "/cine debug pvpcard run 3",
  },
  {
    id = "edit-mode-refresh-taints",
    status = "fixed",
    title = "Edit Mode errors on secret values after our code refreshed its layouts",
    match = { any = { "UpdateLayoutInfo", "ForceTaint_Strong" } },
    why = {
      call = "CompactUnitFrame_UpdateHealthColor compares a secret number (RefreshPartyFrames)",
      caller = "EditModeManagerFrame:UpdateLayoutInfo from our code",
      path = "making Edit Mode re-read a layout we saved",
      rule = "the manager's layout data turns insecure; its party refresh then touches secrets",
      pattern = "calling Edit Mode's manager methods from our code",
    },
    dont = "Never refresh Edit Mode's layout list from our code; a new layout waits for /reload.",
    check = { pattern = [[UpdateLayoutInfo\(]] },
    fix = "2026-10-22: reload prompt kept (ns.RegenerateLayout)",
    seen = { "2026-10-22" },
    example = [[Blizzard_UnitFrame/CompactUnitFrame.lua:400: attempt to compare (a secret number value, while execution tainted by ForceTaint_Strong)]],
    source = "memory: edit-mode-refresh-taints",
  },
  {
    id = "game-unit-template-copy",
    status = "fixed",
    title = "Unit frame made from a game template errors on secret health (Forever)",
    match = { all = { "secret", "Blizzard_UnitFrame/UnitFrame.lua" } },
    why = {
      call = "compares on secret maxHealth/currValue in UnitFrame.lua / TextStatusBar.lua",
      caller = "CreateFrame(..., \"TargetFrameTemplate\") + OnLoad(\"player\") (the self-target stand-in)",
      path = "copying the game's look by using its template",
      rule = "a game template's code runs tainted by us, and tainted code can't compare secrets",
      pattern = "building our frames from the game's unit frame templates",
    },
    dont = "Never make our frames from game unit frame templates; draw our own (atlases + StatusBar:SetValue, no compares).",
    check = { pattern = [["(Target|Focus|Player|Party|Boss|Arena)FrameTemplate"]], allow = { "Dev/" } },
    fix = "2026-11-20: the stand-in draws its own frame",
    seen = { "2026-11-20" },
    example = [[Interface/AddOns/Blizzard_UnitFrame/UnitFrame.lua:250: attempt to compare local 'maxHealth' (a secret number value, while execution tainted by 'CinematicDev')]],
    source = "memory: template-copy-taints",
  },
  {
    id = "game-nameplate-template-events",
    status = "fixed",
    title = "A nameplate made from the game's template errors on every target change (Forever)",
    match = { all = { "UnitWidgetSet", "CompactUnitFrame.lua" } },
    why = {
      call = "UnitWidgetSet(frame.unit) with frame.unit nil, in CompactUnitFrame_UpdateWidgetSet (CompactUnitFrame.lua:1557), from CompactUnitFrame_OnEvent's PLAYER_TARGET_CHANGED / PLAYER_SOFT_ENEMY_CHANGED / PLAYER_SOFT_FRIEND_CHANGED branch (:83) via NamePlateUnitFrameMixin:OnEvent (Blizzard_NamePlateUnitFrame.lua:108)",
      caller = "our own CreateFrame(\"Button\", nil, parent, \"NamePlateUnitFrameTemplate\") copies (the plate preview's game plate; /cine debug platematch run 1's hidden A/B copies)",
      path = "building the preview's plate from the game's own template so it matches a real plate",
      rule = "the template's OnLoad registers the plate's events, and a copy never gets a unit (the mixin has no SetUnit): every target, soft-target or mouse-click target change runs the unit code on nil (engine rule forever.plate.unitframe-template-copy)",
      pattern = "a game unit-frame template made and left with the events its OnLoad registered",
    },
    dont = "Never leave a frame made from a game nameplate or compact unit frame template with its events: UnregisterAllEvents and OnEvent nil on it and every child right after CreateFrame (Plates/PlateCopy.lua Quiet), keeping only the OnUpdate you play on purpose.",
    check = { pattern = [["(Base)?NamePlateUnitFrameTemplate"|"CompactUnitFrameTemplate"]], allow = { "Plates/PlateCopy.lua", "Dev/" } },
    fix = "2026-11-23: Plates/PlateCopy.lua Build quiets the copy and its children at once (the cast bar keeps its OnUpdate); offline proof Tools/offline/platecopyevents.lua",
    seen = { "2026-11-23" },
    example = [[...ddOns/Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1557: bad argument #1 to 'UnitWidgetSet' (Usage: local uiWidgetSet = UnitWidgetSet(unit)) [Blizzard_UnitFrame/Shared/CompactUnitFrame.lua]:83: in function 'CompactUnitFrame_OnEvent' [Blizzard_NamePlates/Blizzard_NamePlateUnitFrame.lua]:108 [C]: in function 'CameraOrSelectOrMoveStop']],
    source = "Tools/engine/rules forever.plate.unitframe-template-copy; Tools/tests/plate-preview-match.md",
  },
  {
    id = "secure-anchor-insecure",
    status = "fixed",
    title = "A secure frame anchored to an insecure one: SetPoint refused (Forever)",
    match = { all = { "Cannot anchor protected frames to regions" } },
    why = {
      call = "SetPoint on a SecureActionButtonTemplate button",
      caller = "the reload cover over StaticPopup buttons (QoL/Reload.lua)",
      path = "putting a secure button over a game frame's button",
      rule = "Forever refuses anchoring a protected frame to an insecure region",
      pattern = "SetPoint of a secure overlay onto the frame it covers",
    },
    dont = "Never anchor a secure overlay to the frame it covers: place it by screen rect from UIParent (re-place from a ticker).",
    fix = "2026-11-20: placed by screen rect (/cine debug reloadcover 4/4)",
    seen = { "2026-11-20" },
    example = [[Action[SetPoint] failed because[Cannot anchor protected frames to regions]: attempted from: CinematicDev]],
    source = "memory: secure-anchor-insecure-forever",
  },
  {
    id = "drunkcam-secret-chat-line",
    status = "fixed",
    title = "The dev copy's drunk-level listener compared a secret chat line (DrunkCamTest.lua DrunkLevel)",
    match = { all = { "DrunkCamTest.lua", "a secret string value" } },
    why = {
      call = "msg == text in DrunkLevel(msg), msg a secret string",
      caller = "the CHAT_MSG_SYSTEM / CHAT_MSG_TEXT_EMOTE OnEvent listener in Dev/DrunkCamTest.lua, always registered",
      path = "the listener hears every system and emote line, not only drunk ones; one arrived secret and the compare errored",
      rule = "chat event text can be secret; comparing, find or lower on it errors in tainted code. type(msg) == \"string\" is true for a secret string, so it doesn't guard",
      pattern = "an always-on chat listener that tests its text before asking issecretvalue",
    },
    dont = "In any CHAT_MSG listener, ask issecretvalue(text) before comparing, find, lower or joining it; type() is no guard.",
    fix = "2026-12-16: DrunkLevel returns nil for a secret line and the recent-lines log writes (secret); the listener now registers only while the test runs (each step on, last step and putBack off), so it no longer reads every system line of every session. ShoulderCamTest's two CHAT_MSG_SAY watchers ask issecretvalue(guid) before guid == me. Tools/offline/drunksecretchat.lua",
    seen = { "2026-12-16", "2026-12-23" },
    example = [[Interface/AddOns/CinematicDev/Dev/DrunkCamTest.lua:253: attempt to compare local 'msg' (a secret string value, while execution tainted by 'CinematicDev')
[CinematicDev/Dev/DrunkCamTest.lua]:253: in function <CinematicDev/Dev/DrunkCamTest.lua:249>
[CinematicDev/Dev/DrunkCamTest.lua]:272: in function <CinematicDev/Dev/DrunkCamTest.lua:269>]],
    source = "the dev copy's error window, 2026-12-16 04:01 (WoW Forever)",
  },
  {
    id = "chat-send-secret",
    status = "accepted",
    title = "SendChatMessage with a secret number in the text",
    match = { all = { "Secret values are only allowed during untainted execution", "SendChatMessage" } },
    why = {
      call = "SendChatMessage",
      caller = "a chat line built from UnitPower/UnitHealth",
      path = "a mana or health message for the party",
      rule = "chat refuses secret values from tainted code; Forever's mana is secret out of combat too",
      pattern = "putting a unit's power or health into a chat or ping message",
    },
    dont = "Never send secret numbers in chat or pings; fixed text only.",
    fix = "accepted: no feature sends them",
    engine = { "forever.sendchatmessage.secret-arg" },
    seen = { "2026-11-13" },
    example = [[bad argument #1 to 'SendChatMessage' (Secret values are only allowed during untainted execution for this argument)]],
    source = "memory: chat-secret-blocked",
  },
  {
    id = "debugstack-secret",
    status = "fixed",
    title = "Reading debugstack() inside a hook on the game's secret work: \"attempt to index local 'stack' (a secret string value)\"",
    match = {
      all = { "a secret string value" },
      any = { "local 'stack'", "debugstack" },
    },
    why = {
      call = "stack:gmatch / :find / :gsub on what debugstack() returned",
      caller = "FadeDetached.lua Caller(), from our hook on the shared SetIgnoreParentAlpha",
      path = "the game's CompactUnitFrame_UpdateInRange (secret in-range) -> BetterBlizzFrames' party range alpha hook (forever/BetterBlizzFrames.lua:2777) -> frame.background:SetIgnoreParentAlpha(true) -> our hook -> debugstack() is a secret string",
      rule = "debugstack() itself comes back secret when called from inside the game's secret work, ours or another addon's hook on it (engine rule forever.debugstack.secret-in-hook)",
      pattern = "any debugstack() read with string methods: hooks, error handlers, CVar watchers",
    },
    dont = "Never read debugstack() straight: use ns.Stack(level + 1, ...) (Checks.lua), \"\" when the game won't say. Modules.lua (loads before Checks.lua) checks issecretvalue itself.",
    fix = "2026-11-29: Check.Stack / ns.Stack in Checks.lua; every shipped debugstack read moved to it. Tools/offline/gryphons.lua: a secret call stack. 2026-12-01: back in the dev copy's replay recorder (Tools/sim/recorder/SimCore.lua OwnCall, new since, its own loader without ns.Stack): it checks issecretvalue now; a secret stack is caller not said, the call left out and counted (Tools/offline/simcalibrate.lua: a call with a secret stack). 2026-12-13: in the dev copy's side-by-side test (Dev/ShoulderCamTest.lua Trace, hooks on the target frame's parts, test queue q0022): both its reads go through ns.Stack",
    engine = { "forever.debugstack.secret-in-hook" },
    seen = { "2026-11-20", "2026-11-28", "2026-12-01", "2026-12-13" },
    example = [[Interface/AddOns/Cinematic/FadeDetached.lua:66: attempt to index local 'stack' (a secret string value, while execution tainted by 'Cinematic')
[Interface/AddOns/Cinematic/FadeDetached.lua]:254: in function <Interface/AddOns/Cinematic/FadeDetached.lua:251>
[C]: in function 'SetIgnoreParentAlpha'
[Interface/AddOns/BetterBlizzFrames/forever/BetterBlizzFrames.lua]:2777: in function <...dOns/BetterBlizzFrames/forever/BetterBlizzFrames.lua:2770>]],
    source = "a player's comment, 2026-11-28 (WoW Forever, BetterBlizzFrames)",
  },

  -- Calls and drawing ----------------------------------------------------------
  {
    id = "shoulder-talk-close-global-gone",
    status = "fixed",
    title = "attempt to call a nil value: the Shoulder Cam's held close called the global CloseBankFrame, gone on WoW Forever",
    match = {
      all = { "ShoulderCam.lua", "attempt to call a nil value" },
      any = { "CloseBankFrame", "ClosePetStables", "HeldClose" },
    },
    why = {
      call = "CloseBankFrame() in GAME_TALK's BankFrame entry (Camera/ShoulderCam.lua), a global the client doesn't have",
      caller = "gameEsc.HeldClose, from a cover's OnClick over the bank's X (LeftButton) or Escape's PostClick, through ns.ShoulderTalkClose's held close",
      path = "Shoulder Cam + talk turn on -> bank open -> the bank's X (covered) clicked -> held close through the glide back -> CloseNow -> the entry's close -> global CloseBankFrame nil (x3, a player, 2026-12-07 15:03)",
      rule = "WoW Forever's mainline UI moved the bank and stable closes into namespaces: only C_Bank.CloseBankFrame and C_StableInfo.ClosePetStables (its own BankFrameTemplates.lua / Blizzard_StableUI.lua call those; no global shim in the export)",
      pattern = "calling a game API by its old global name in code that runs on every client, with no lookup of where this client keeps it",
    },
    dont = "Don't call CloseBankFrame or ClosePetStables (or any game call that moved into a C_ namespace) by the bare global: look it up namespace first, global as fallback, and skip when neither is a function.",
    check = { pattern = [[(?<![.\w"])(CloseBankFrame|ClosePetStables)\s*\(]] },
    fix = "2026-12-07: GAME_TALK keeps each close call's name and namespace; GAME_TALK.Call looks it up (namespace, else global) and a window with neither is left to the game's Escape. Test: Tools/offline/shouldertalkclose.lua. Every other call checked the same day: Tools/engine/globals.py against Forever's globals (simprobe engine, q63e7): 0 missing.",
    seen = { "2026-12-07" },
    example = [[Interface/AddOns/Cinematic/Camera/ShoulderCam.lua:1213: attempt to call a nil value | [C]: in function 'CloseBankFrame' | [Interface/AddOns/Cinematic/Camera/ShoulderCam.lua]:1322: in function 'HeldClose']],
    source = "player report (pasted), 2026-12-07 15:03:19",
  },
  {
    id = "range-click-test-plate-center",
    status = "fixed",
    title = "Can't measure restricted regions: Range Vision's Click tab Test read the target's nameplate's center",
    match = {
      all = { "Can't measure restricted regions", "GetCenter()", "RangeLooks.lua" },
    },
    why = {
      call = "plate:GetCenter() on C_NamePlate.GetNamePlateForUnit(\"target\") (Visions/RangeLooks.lua ClickTest)",
      caller = "the Click tab's Test button on the Range Vision page, clicked by the kit test's sections step",
      path = "Test OnClick -> ns.RangeLooks.ClickTest -> the target's nameplate shown -> GetCenter to start the pretend click there (x2; the Test drew nothing)",
      rule = "engine rule forever.plate.region-restricted: any region under a nameplate, the plate itself too, can't be measured",
      pattern = "a measuring read (GetCenter, GetPoint, GetRect, GetLeft, GetScaledRect...) on a nameplate or anything parented to one",
    },
    dont = "Don't read where a nameplate is to place something of ours: anchor to it, or use a spot of our own on UIParent. The place of any frame that may not be ours: ns.FrameRect(frame) (nil when it refuses), or a pcall.",
    -- (The lines there on 2027-01-02 are in Tools/errors/baseline.txt: only a new one stops a commit.)
    check = { pattern = [[\b(?:frame|child|part|region|object|window|button|focus|parent|place|plate|bar|kid|other|relative|popup|tip|tooltip):Get(?:Rect|ScaledRect|BoundsRect|Center|Left|Right|Top|Bottom|Point)\(]], unless = "pcall", allow = { "Dev/" }, baseline = true },
    fix = "2026-12-03: the Test plays its click at a fixed spot up and to the right of you (UIParent), never the plate.",
    seen = { "2026-12-03" },
    example = [[Lua Error: NamePlate2:GetCenter(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: NamePlate2:GetCenter(). | Lua Taint: CinematicDev | [C]: ? | [C]: in function 'GetCenter' | [CinematicDev/Visions/RangeLooks.lua]:1502: in function 'ClickTest']],
    source = "test queue q9c83, rangehint step 13 sections, Forever, 2026-12-03 06:53:33",
  },
  {
    id = "pin-hover-mouseover-refused",
    status = "fixed",
    title = "Can't measure restricted regions: the pin asked every managed frame whether the mouse is on it (Frames.lua)",
    match = { all = { "Can't measure restricted regions", "Frame:IsMouseOver()", "Frames.lua" } },
    why = {
      call = "frame:IsMouseOver() in Under (Frames.lua), a managed frame; which one the log didn't say",
      caller = "the pin click or key (ns.PinFrameUnderMouse), the mouse on no managed frame the game names",
      path = "Ctrl+Right click over the world or a gap -> PinPick -> Smallest(Under) asks every managed frame -> one refuses -> nothing pinned (x1)",
      rule = "engine rule forever.plate.region-restricted: a region on a nameplate can't be measured, and the restriction passes through an anchor; that this frame hung on one is a guess",
      pattern = "IsMouseOver (a measuring read) unguarded on frames that aren't ours",
    },
    dont = "Ask ns.MouseOver(frame, ...) for a frame that isn't ours, never frame:IsMouseOver() bare.",
    check = { pattern = [[\b(?:frame|child|part|region|object|window|button|focus|parent|place|plate|bar|kid|other|relative|popup|tip|tooltip):IsMouseOver\(]], unless = "pcall", allow = { "Dev/" } },
    fix = "2027-01-02 (B356): ns.MouseOver skips a frame that refuses and logs its name once (\"mouse check: ...\"); the pin and ns.IsEntryHovered use it. Offline pinframe.lua has a refusing frame in each. Then (B357) the frame picker and Inspect use it too, and RowPeek.lua guards GetRect and GetPoint.",
    seen = { "2027-01-01" },
    example = [[Frame:IsMouseOver(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: Frame:IsMouseOver().
Lua Taint: Cinematic
[C]: ?
[C]: in function 'IsMouseOver'
[Cinematic/Frames.lua]:5001: in function 'inside'
[Cinematic/Frames.lua]:4978: in function <Cinematic/Frames.lua:4974>
[Cinematic/Frames.lua]:5012: in function 'PinPick'
[Cinematic/Frames.lua]:5235: in function 'PinFrameUnderMouse']],
    source = "a player's /cine log, v2.1.85, Forever, 2027-01-01",
  },
  {
    id = "quest-light-own-point",
    status = "fixed",
    title = "Can't measure restricted regions: Quest Vision's light read its own point under a nameplate",
    match = { all = { "Can't measure restricted regions", "Frame:GetPoint()", "QuestGlow.lua" } },
    why = {
      call = "glow.light:GetPoint() in GlowOn (Visions/QuestGlow.lua), our own frame under the glow, which is parented to the object's nameplate",
      caller = "ours, never released: written and found 2026-12-25",
      path = "an object lights up -> GlowOn asks whether the light has a place yet -> error each check, 5 in 3 s, so Cinematic stopped for the session",
      rule = "engine rule forever.plate.region-restricted",
      pattern = "a measuring read (GetCenter, GetPoint, GetRect...) on anything parented to a nameplate, our own frames too",
    },
    dont = "Don't read a frame under a nameplate to know whether it's placed: keep that in a field of ours.",
    fix = "2026-12-25: glow.placed holds the look it was placed for. Offline questobjectkinds.lua refuses the read as the game does.",
    seen = { "2026-12-25" },
    example = [[Frame:GetPoint(): Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: Frame:GetPoint().
Lua Taint: CinematicDev
[C]: in function 'GetPoint'
[CinematicDev/Visions/QuestGlow.lua]:531: in function <CinematicDev/Visions/QuestGlow.lua:529>]],
    source = "test queue q4053, questpage step objects, Forever, 2026-12-25 19:12:35",
  },
  {
    id = "timer-game-function-callback",
    status = "fixed",
    title = "C_Timer.After refuses a game function as its callback (Forever)",
    match = { all = { "Usage: C_Timer.After(seconds, callback)" } },
    why = {
      call = "C_Timer.After(0, Screenshot)",
      caller = "CineShot's key",
      path = "taking the shot a frame later",
      rule = "Forever's timer refused the game's own function as a callback (reason not read)",
      pattern = "passing a game API function straight to a timer",
    },
    dont = "Pass timers a function of ours (function() Screenshot() end), never a game function.",
    check = { pattern = [[C_Timer\.(After|NewTimer|NewTicker)\([^,]+,\s*(Screenshot|ReloadUI|ToggleFrame|ShowUIPanel|HideUIPanel)\s*\)]] },
    fix = "2026-11-06: wrapped",
    seen = { "2026-11-06" },
    example = [[bad argument #2 to '?' (Usage: C_Timer.After(seconds, callback))]],
    source = "memory: timer-game-function-callback",
  },
  {
    id = "tooltip-settext-wrap-as-alpha",
    status = "fixed",
    title = "GameTooltip:SetText bad argument #5: wrap passed where the alpha goes",
    match = { all = { "bad argument #5 to 'SetText'" } },
    why = {
      call = "GameTooltip:SetText(tip, 1, 1, 1, true)",
      caller = "UI/CooldownGrid.lua, the Missing choice's tip (new 2026-11-25)",
      path = "hovering a choice in the Cooldown Manager grid's pop-up",
      rule = "SetText takes text, r, g, b, alpha, wrap: the 5th must be a number",
      pattern = "r, g, b then true, with no alpha",
    },
    dont = "Always pass the alpha before wrap: GameTooltip:SetText(text, 1, 1, 1, 1, true), as everywhere else in the addon.",
    check = { pattern = [[:SetText\([^,()]+, *[0-9.]+, *[0-9.]+, *[0-9.]+, *true\)]] },
    fix = "2026-11-25: alpha 1 before wrap",
    seen = { "2026-11-25" },
    example = [[UI/CooldownGrid.lua:1557: bad argument #5 to 'SetText' (outside of expected range -3.402823e+38 to 3.402823e+38 - Usage: self:SetText(text [, color, alpha, wrap]))]],
    source = "player-less: dev copy, CDM DoT reminder session",
  },
  {
    id = "settexture-filter-crash",
    status = "fixed",
    title = "Game crash (ACCESS_VIOLATION) from SetTexture with a filter mode (retail)",
    match = { all = { "ACCESS_VIOLATION" }, none = { "could not be \"executed\"" } }, -- (that one: crash-editbox-regions-moved)
    note = "a crash report (Errors/*.txt), not a Lua error; its Lua stack lands on random later calls",
    why = {
      call = "Texture:SetTexture(art, nil, nil, \"TRILINEAR\")",
      caller = "PlateCastStyle.lua's preview, while Options built its pages",
      path = "a smoother icon",
      rule = "retail crashed natively on the filter argument",
      pattern = "passing a filter mode (4th argument) to SetTexture",
    },
    dont = "Never pass a filter mode (TRILINEAR, LINEAR, NEAREST) to SetTexture; wrap modes (CLAMP, REPEAT) are fine and used widely. A crash with a random stack = suspect an earlier native call, bisect by last edits.",
    check = { pattern = [[SetTexture\([^)]*"(TRILINEAR|LINEAR|NEAREST)"]] },
    fix = "2026-10-29: plain SetTexture",
    seen = { "2026-10-29" },
    example = [[ERROR #132 (0x85100084) Fatal exception! ACCESS_VIOLATION]],
    source = "memory: settexture-filter-crash",
  },
  {
    id = "points-count-secret",
    status = "fixed",
    title = "'for' limit must be a number: a loop over another addon's GetNumPoints in a fight (Forever)",
    match = { all = { "'for' limit must be a number" } },
    why = {
      call = "for i = 1, frame:GetNumPoints() do, with a secret count",
      caller = "Support/EllesmereUI.lua's IsAnchoredTo, from the chat scanner FindChat (each scan tick)",
      path = "it reads the anchors of every unnamed UIParent child to find EllesmereUI's chat parts, in fights too",
      rule = "on WoW Forever another addon's frame can give a secret GetNumPoints in a fight; a for loop can't take a secret limit",
      pattern = "looping over a raw GetNumPoints() count; it errored every tick, so the safety check stopped Cinematic for the session",
    },
    dont = "Never read frame:GetNumPoints() directly (a loop limit, a compare, tonumber, a format): use ns.NumPoints(frame) (0 when the count is secret or refused).",
    check = { pattern = [[:GetNumPoints\(\)]], allow = { "Dev/", "Tools/" } },
    fix = "2026-11-22: ns.NumPoints (Core.lua) in every such loop (issue #7); then every other raw read too (compares, tonumber, debug prints), and the check widened from loops to any :GetNumPoints() call",
    engine = { "forever.frame.numpoints-secret-in-fight" },
    seen = { "2026-11-22" },
    example = [[Interface/AddOns/Cinematic/Support/EllesmereUI.lua:704: 'for' limit must be a number
[Cinematic/Support/EllesmereUI.lua]:704: in function <Cinematic/Support/EllesmereUI.lua:703>
[Cinematic/Support/EllesmereUI.lua]:758: in function '?']],
    source = "GitHub issue #7 (EllesmereUI 9.9.1, Forever)",
  },
  {
    id = "region-refuses-tainted-code",
    status = "fixed",
    title = "calling '?' on bad self (forbidden object from tainted code) on a part that isn't IsForbidden (Forever fight)",
    match = { all = { "on bad self", "Attempt to access forbidden object" } },
    -- (2026-12-15, a player's /cine log: Forever v2.1.59, a PvP match, out of a fight, FadeDetached.lua:58
    -- IsIgnoringParentAlpha past ns.Reachable, 15 errors, Cinematic stopped itself. ns.Reachable asked
    -- CanBeAccessedInContext in fights only (InCombatLockdown()), but a PvP match, an encounter and a Mythic+
    -- run limit addons with no fight on: run qc879 forced each on out of a fight and 15780 of 103726 parts
    -- refused, CanBeAccessedInContext false on exactly those, Map none. ns.Reachable now asks whenever
    -- Combat, Encounter, ChallengeMode or PvPMatch is active (C_RestrictedActions, read once a change).
    -- Tools/offline/reachrestricted.lua.)
    why = {
      call = "region:GetParent() (and IsShown, GetText before d88eb23; IsIgnoringParentAlpha 2026-12-15)",
      caller = "FadeDetached.lua's Detached, from Walk / ns.SyncDetached while fading a root",
      path = "fading the UI walks every part under a faded frame (EllesmereUI's chat dock here) to find the detached ones",
      rule = "in a fight on WoW Forever, and in any time an addon restriction is on (PvP match, encounter, Mythic+ run, with no InCombatLockdown), a region can say IsForbidden() false and still refuse tainted code",
      pattern = "trusting IsForbidden() alone before calling methods on other addons' or the game's parts; or asking nothing at all of a frame the game hands us (UIParent's children, ns.MouseFocus: any frame can be under the mouse)",
    },
    dont = "Never guard with IsForbidden() alone, nor call a method on the frame under the mouse (or a parent of it) unasked: use ns.Reachable(frame) (Checks.lua) at each step, which also skips a frame that refuses our code in a fight (CanBeAccessedInContext() false). Only its name wanted: ns.FrameName(frame).",
    check = { pattern = [[:IsForbidden\(\)|\bfocus:Get(Parent|Name|DebugName)\(]], allow = { "Checks.lua", "Dev/", "Tools/", "Libs/" } },
    fix = "2026-11-22: ns.Reachable (Checks.lua: not forbidden, a secret answer counts as forbidden, and in a fight CanBeAccessedInContext() asked once per frame, kept till the fight ends; a GetParent probe where a client has no such check) in place of every IsForbidden() guard, 144 in 48 files (issue #7). Earlier: d88eb23 for IsShown/GetText in Frames.lua",
    engine = { "forever.frame.not-forbidden-still-refuses" },
    -- (2026-12-01, out of a fight: Support/DaylightUI.lua's new scan of UIParent's children called GetName with
    -- no guard at all, so the IsForbidden check above never saw it; fixed with ns.Reachable first. 8 other
    -- UIParent:GetChildren() walks have no ns.Reachable in their first lines: to review.)
    -- (2026-12-14, out of a fight, pinging in a dungeon: ShoulderCam.lua's FrameInFront walked up from the frame
    -- under the mouse with no guard, so the swap of IsForbidden() guards had passed it by. The game's
    -- PingListenerFrame (Blizzard_PingUI.xml: forbidden="true", setAllPoints, FULLSCREEN) is up while the ping key is
    -- held; "Can't ping this." came 0.02 s after the error. The log doesn't name the frame. Every walk and name read
    -- from ns.MouseFocus outside Dev/ now asks ns.Reachable or goes through ns.FrameName; the check looks for
    -- focus:GetParent / GetName / GetDebugName. Tools/offline/selffront.lua 3b.)
    seen = { "2026-11-11", "2026-11-22", "2026-12-01", "2026-12-14", "2026-12-15" },
    example = [[Interface/AddOns/Cinematic/FadeDetached.lua:155: calling '?' on bad self (Attempt to access forbidden object from code tainted by an AddOn - Usage: local parent = self:GetParent())
[C]: in function '?'
[Cinematic/FadeDetached.lua]:155: in function <Cinematic/FadeDetached.lua:154>]],
    source = "GitHub issue #7 (EllesmereUI 9.9.1, Forever)",
  },
  {
    id = "taintlog-hook-nil-call",
    status = "accepted",
    title = "\"attempt to call a nil value\" at [C] in a function we hook, while taintLog is on",
    match = { all = { "attempt to call a nil value", "[C]: in function 'UpdateHappiness'" }, any = {} },
    note = "only counts with /console taintLog 2 on; seen on UpdateHappiness, SetUnit, CheckLevel. Ask whether taintLog is on",
    why = {
      call = "a hooksecurefunc'd game function",
      caller = "none of ours in the stack",
      path = "taintLog 2 was on to trace a taint",
      rule = "with taintLog 2 hooked functions can error at [C]; gone with taintLog 0",
      pattern = "none in our code",
    },
    dont = "Don't rewrite hooks for these: ask whether taintLog is on first.",
    fix = "accepted 2026-10-20",
    seen = { "2026-10-20" },
    example = [[attempt to call a nil value
[C]: in function 'UpdateHappiness']],
    source = "memory: taintlog-hook-errors",
  },

  -- Lua 5.1 ------------------------------------------------------------------
  {
    id = "lua-local-cap",
    status = "fixed",
    title = "A file won't load: more than 200 local variables in its main chunk",
    match = { all = { "more than 200 local variables" } },
    note = "knock-on errors follow (Frames.lua not loading = Core/Options error on ns.PLACE_SHOW nil)",
    why = {
      call = "loading the file (Lua 5.1)",
      caller = "a new top-level local in a file at the cap (Frames.lua, Camera.lua, Camera/CameraScripts.lua: its ns.Module wrapper, so the game says 'function at line 30', not 'main function')",
      path = "adding a helper",
      rule = "Lua allows 200 live locals per main chunk; luacheck doesn't check it",
      pattern = "adding top-level locals to a big file",
    },
    dont = "Add no top-level local to a big file: put helpers in a do block or on a table. Checked by the offline load (pre-commit).",
    fix = "v1.8.26; the pre-commit offline check loads every file in Lua 5.1. 2026-12-11: Tools/local-room.py (the early warning, /prerelease) measured only the main chunk, so files in an ns.Module wrapper showed ~195 spare at the cap; now measured inside the wrapper too, and the 4 full files (CameraScripts, PlateParts, RangeLooks, Options) given 23-29 spare",
    seen = { "2026-10-14", "2026-10-15", "2026-10-20", "2026-12-11" },
    example = [[Frames.lua:9000: main function has more than 200 local variables]],
    source = "memory: lua-local-cap",
  },
  {
    id = "lua51-ambiguous-call",
    status = "fixed",
    title = "A file won't load: ambiguous syntax (a line starting with \"(\")",
    match = { all = { "ambiguous syntax" } },
    why = {
      call = "loading the file (Lua 5.1)",
      caller = "an assignment right above a (function() ... end)() block",
      path = "adding a line above such a block",
      rule = "Lua 5.1 reads a line starting with ( after an expression as a call; newer Lua (and luacheck) allow it",
      pattern = "a statement ending in an expression right before a (-led line",
    },
    dont = "Never put an assignment or call right before a line starting with (; end it with ; or move it. Checked by the offline load (pre-commit).",
    fix = "2026-10-19; the pre-commit offline check loads every file in Lua 5.1",
    seen = { "2026-10-19" },
    example = [[Frames.lua:120: ambiguous syntax (function call x new statement) near '(']],
    source = "memory: lua51-ambiguous-call",
  },
  {
    id = "lua-multireturn-arg",
    status = "fixed",
    title = "A call's second return value lands in the next argument (next(f()), tonumber(f()))",
    match = { any = { "invalid key to 'next'", "bad argument #2 to 'tonumber'" } },
    why = {
      call = "next(t, k) / tonumber(v, base) given a function's results straight in",
      caller = "Dev/ShelfTest.lua's everyswitch step: next(row.Switches()); earlier PlateParts' tonumber(ns.NameLookValue(...))",
      path = "checking a returned table is empty (or a returned value is a number) in one expression",
      rule = "in Lua a call as the last argument expands to all its returns: row.Switches() gives mine, undo, so undo went in as next's key (not a key of mine: error); a second return went in as tonumber's base",
      pattern = "a function call passed as the last argument to next or tonumber, where the callee returns more than one value; luacheck can't see return counts",
    },
    dont = "Never pass a call straight into next( or tonumber(: put its result in a local first, or wrap it, next((f())) / tonumber((f())). The check covers next(; tonumber( calls are too many to flag, so keep helpers fed to it single-return (return (f())).",
    check = { pattern = [[\bnext\(\s*[A-Za-z_][A-Za-z0-9_.:]*\([^()]*\)\s*\)]] },
    fix = "2026-11-22: ShelfTest keeps Switches()'s first in a local; the other next(f()) lines wrapped; this check stops new ones at commit",
    engine = { "all.lua.tonumber-multireturn" },
    seen = { "2026-11-14", "2026-11-22" },
    example = [[invalid key to 'next'
[C]: in function 'next'
[CinematicDev/Dev/ShelfTest.lua]:954: in function <CinematicDev/Dev/ShelfTest.lua:952>]],
    source = "memory: lua-multireturn-traps",
  },
  {
    id = "load-half-written-end",
    status = "fixed",
    title = "Visions/CardsPage.lua didn't load: 'end' expected, a function's end cut off in a mid-rewrite save",
    match = { all = { "CardsPage.lua", "'end' expected (to close 'function' at line 946) near 'local'" } },
    why = {
      call = "the game compiling Visions/CardsPage.lua as it loaded",
      caller = "a session rewriting the page: SpotName lost its end in a cut of a line range",
      path = "the file stayed saved that way between two edits; the game loaded that copy at 14:45:38 on 2026-12-21",
      rule = "a file that doesn't compile loads none of itself: its page and ns functions are missing for the whole session",
      pattern = "a block cut or moved by line numbers, saved before it's compiled",
    },
    dont = "After moving or cutting blocks of a file the game loads, compile it (luacheck) at once, in the same step.",
    fix = "2026-12-21: the end restored, SpotName then removed as unused; luacheck clean and compiles",
    seen = { "2026-12-21" },
    example = [[CardsPage.lua:956: 'end' expected (to close 'function' at line 946) near 'local']],
    source = "another session's report, the game at 14:45:38",
  },
  {
    id = "lua-local-before-defined",
    status = "fixed",
    title = "attempt to call a nil value: a local function called above its own local line",
    match = { all = { "attempt to call a nil value" }, any = { "in function 'Columns'" } },
    why = {
      call = "Columns() inside grid.SubLine (UI/CooldownGrid.lua), drawing the CDM page's Buffs tab",
      caller = "grid.SubLine, written above `local function Columns` in a mid-edit copy of the file the game loaded at login",
      path = "a parallel session adding the Missing reminder's sub line saved the file half-done; the game read it before the next save moved SubLine under Columns",
      rule = "Lua binds a name at compile time: read above its `local` line it's a global (nil), even if the local exists by the time the code runs",
      pattern = "a function using a local helper declared further down the file; luacheck (W113) catches it unless the name is also a known global",
    },
    dont = "Never call a local above its `local` line: declare it first (or `local X` up top, assigned later). Checked at commit by luacheck plus Tools/errors/forwardlocal.py for names that are also globals; a line that means the real global gets -- dont-ok: lua-local-before-defined.",
    fix = "2026-11-23: CooldownGrid.lua already saved with SubLine under Columns; repo scanned, no other cases (4 deliberate global reads marked); forwardlocal.py in the pre-commit hook",
    seen = { "2026-11-23" },
    example = [[Interface/AddOns/CinematicDev/UI/CooldownGrid.lua:629: attempt to call a nil value
[C]: in function 'Columns'
[CinematicDev/UI/CooldownGrid.lua]:629: in function 'SubLine'
[CinematicDev/UI/CooldownGrid.lua]:2313: in function <CinematicDev/UI/CooldownGrid.lua:1973>
[CinematicDev/Options.lua]:16847: in function <CinematicDev/Options.lua:16799>]],
  },
  {
    id = "lua-table-before-made",
    status = "fixed",
    title = "attempt to perform indexed assignment on field 'plates': a function put on one of our tables above the line that makes it",
    match = { all = {}, any = { "attempt to perform indexed assignment on field 'plates'", "attempt to index field 'plates' (a nil value)" } },
    why = {
      call = "function ns.plates.EnemiesForcedHere() at Effects.lua:210, run as the file loads, with ns.plates still nil",
      caller = "Effects.lua's main chunk: ns.plates = { ... } comes some 650 lines further down",
      path = "a parallel session adding dungeon enemy plates saved the file half-done; the game loaded that copy at 10:49:52. The file stopped at line 210, so everything below it was never made (ns.CoverWorld, ns.UpdatePlates...), and every other file calling those errored in turn: WeatherFX, Focus, Letterbox, Tint, LowHealth, ManaVision, BreathVision, DeathVision, Modules, Core, Profiler",
      rule = "a file's lines run top to bottom as it loads: a field set on a nil table errors, and nothing below that line runs",
      pattern = "`function ns.X.Y()` or `ns.X.Y =` at the left edge above that file's own `ns.X = {`; luacheck can't see it",
    },
    dont = "Never put a field or function on ns.X above the line that makes ns.X. Checked at commit by Tools/errors/forwardlocal.py. Many nil calls at once: look for the earliest error \"in main chunk\", the rest follow from it.",
    fix = "2026-12-12: the function is ns.EnemyPlatesForcedHere, on ns itself (Effects.lua, saved by that session at 10:50:29); forwardlocal.py checks tables too, with its own selftest",
    seen = { "2026-12-12" },
    example = [[Interface/AddOns/CinematicDev/Effects.lua:210: attempt to perform indexed assignment on field 'plates' (a nil value)
[C]: ?
[CinematicDev/Effects.lua]:210: in main chunk]],
    source = "pasted by the user, 2026-12-12 10:49:52 (CinematicDev)",
  },

  -- Rule editor ----------------------------------------------------------------
  {
    id = "rule-editor-optional-callback",
    status = "fixed",
    title = "Rule editor: attempt to call a nil value in SetText as you type (a target without SetText)",
    match = { all = { "attempt to call a nil value", "GridRows.lua" }, any = { "in function 'SetText'", "in function 'ResetToGrid'" } },
    why = {
      call = "target.SetText(box:GetText()) in the editor's Changed() (UI/GridRows.lua), from the box's OnTextChanged with userInput",
      caller = "ns.OpenRuleEditor's target table: Dev/AtmosphereTest.lua's stand-in Haze row had label, Text and Close but no SetText (patched by its session a minute later)",
      path = "the editor's comment listed SetText and ResetToGrid as fields every target has, and called them unchecked; any caller that leaves one out (rows that save only on Close, a test stand-in) errors on the first key typed, or on Reset to grid",
      rule = "Lua: calling a missing table field is calling nil; the game's trace names it as \"[C]: in function '<field>'\"",
      pattern = "a callback table handed to a shared window, its optional fields called without a check",
    },
    dont = "Don't call a rule editor target's SetText / ResetToGrid unchecked: `if target and target.SetText then`. Only label, Text and Close are needed.",
    check = { pattern = [[^(?!.*target\.(SetText|ResetToGrid) then).*\btarget\.(SetText|ResetToGrid)\(]] },
    fix = "2026-11-23: GridRows.lua calls SetText and ResetToGrid only when there; header comment says only label, Text and Close are needed. Tools/offline/ruleeditortarget.lua",
    seen = { "2026-11-23" },
    example = [[Interface/AddOns/CinematicDev/UI/GridRows.lua:404: attempt to call a nil value
[C]: in function 'SetText'
[CinematicDev/UI/GridRows.lua]:404: in function <CinematicDev/UI/GridRows.lua:403>
[CinematicDev/UI/GridRows.lua]:409: in function <CinematicDev/UI/GridRows.lua:407>]],
    source = "pasted 2026-11-23 (Atmosphere test, Haze row's editor)",
  },
  {
    id = "grid-edit-tip-ticks-as-why",
    status = "fixed",
    title = "Grid row's edit button tip: bad argument to format (string expected, got table) on hover with a rule",
    match = { all = { "GridRows.lua", "string expected, got table" } },
    why = {
      call = "L[\"Can't: %s. Open the rule to change it.\"]:format(why) in the edit button's OnEnter (UI/GridRows.lua ns.GridRow)",
      caller = "ns.GridRow's edit button OnEnter, on a row with rule.grid and a rule set (\"Back to the dropdowns\" tip)",
      path = "local _, why = ns.ReadGridRule(text, rule.grid) took the second answer as why not; ReadGridRule gives (always, ticked) when the rule reads and (nil, why) when not, so every hover on an enabled button (enabled only when the rule reads) formatted the ticked table",
      rule = "Lua: string.format's %s takes strings and numbers only; a table is an error (offline 5.1 says #1 to 'format', the game '?')",
      pattern = "a two-way return (value, extra) or (nil, why) read as `local _, why =` without checking the first is nil",
    },
    dont = "Don't read ns.ReadGridRule's second answer as why not unless its first is nil: `local isAlways, why = ...; if isAlways ~= nil then why = nil end`.",
    check = { pattern = [[local\s+_\s*,\s*\w+\s*=\s*ns\.ReadGridRule\(]] },
    fix = "2026-12-06: the tip keeps why only when the rule doesn't read. Tools/offline/gridedittip.lua hovers the real button, both clients",
    seen = { "2026-12-06" },
    example = [[17:05:04 x1  error  (CinematicDev)
  Interface/AddOns/CinematicDev/UI/GridRows.lua:639: bad argument #1 to '?' (string expected, got table)
      [C]: ?
      [C]: in function '?'
      [CinematicDev/UI/GridRows.lua]:639: in function <CinematicDev/UI/GridRows.lua:620>]],
    source = "pasted 2026-12-06",
  },

  -- Reload ---------------------------------------------------------------------
  {
    id = "reload-restore-in-fight",
    status = "fixed",
    title = "A reload in a fight: the bags (and windows) reopened from our code got a blocked line (Forever, gamepad off too)",
    match = { all = { "SecureHelper.lua", "Reload.lua" }, any = { "OpenBackpack", "OpenAllBags", "ShowUIPanel", "FrameShown" } },
    why = {
      call = "SmartNavigationSecureHelper's \"invoke\" of GamepadFrameControlsManagerMixin.FrameShown (SecureHelper:WrapFunction); its validate IsSecureOrOutOfCombatRestriction (issecure() or not C_RestrictedActions.IsAddOnRestrictionActive(Combat)) fails, so DisplayInterfaceActionBlockedMessage",
      caller = "QoL/Reload.lua Restore -> Try(\"bags\", OpenAllBags), 0.5 s after PLAYER_ENTERING_WORLD (isReload)",
      path = "Keep windows open across a reload: the player reloaded in a fight (or the fight was still on 0.5 s after), so the restore ran under the combat restriction; OpenAllBags -> OpenBackpack -> ContainerFrame_OnShow fires EventRegistry ContainerFrame.OpenBag, which FrameControlsManager turns into FrameShown under our taint",
      rule = "Forever's Blizzard_GamepadSharedUtility FrameControlsManager hears every bag opened (ContainerFrame.OpenBag) and every UI panel (UIParentPanelManager.ShowUIPanel), gamepad mode on or off (Init, not behind IsGamepadUIEnabled); FrameShown goes through SecureHelper, refused from addon code under the combat restriction: one line, no event",
      pattern = "our code opening bags or ShowUIPanel windows with no fight check (a restore, a timer, an event)",
    },
    dont = "Don't open bags or UI panels from our code in a fight: wait for PLAYER_REGEN_ENABLED (and C_RestrictedActions combat restriction off), as Reload.lua's FightLocked / afterFight does.",
    check = { pattern = [[(?<![\w"'.:])(OpenAllBags|OpenBackpack|ToggleAllBags|ToggleBackpack|OpenBag|ToggleBag)\b(?!["'])]], allow = { "QoL/Reload.lua", "Dev/" } },
    fix = "2026-11-23: Reload.lua Restore checks FightLocked() (combat restriction or InCombatLockdown); in a fight the windows, bags and game settings page wait for PLAYER_REGEN_ENABLED (afterFight), Cinematic's settings page opens at once (ns.OpenOptions' own fight path). Tools/offline/reload.lua",
    engine = { "forever.bags-panels.smartnav-frameshown-combat" },
    seen = { "2026-11-23" },
    example = [[blocked (no event)  (Blizzard_GamepadSmartNavigation)
  Interface action failed line, (in combat)
[C]: in function 'DisplayInterfaceActionBlockedMessage'
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:124: in function <...Ons/Blizzard_GamepadSmartNavigation/SecureHelper.lua:47>
[C]: in function 'SetAttribute'
[Blizzard_GamepadSmartNavigation/SecureHelper.lua]:182: in function 'FrameShown'
[Blizzard_GamepadSharedUtility/FrameControlsManager.lua]:218: in function <...izzard_GamepadSharedUtility/FrameControlsManager.lua:217>
[Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua]:814: in function 'ContainerFrame_OnShow'
[Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua]:384: in function 'OpenBackpack'
[C]: in function 'pcall'
[CinematicDev/QoL/Reload.lua]:77: in function <CinematicDev/QoL/Reload.lua:76>
[CinematicDev/QoL/Reload.lua]:104: in function <CinematicDev/QoL/Reload.lua:84>]],
    source = "pasted 2026-11-23 (after a /reload in a fight, Forever)",
  },

  -- Action bars --------------------------------------------------------------
  {
    id = "bar-calls-blocked-tainted",
    status = "open",
    title = "Every action bar's own calls blocked as CinematicDev's in a fight: the spellbook's grid (18:48), then slot changes (Forever)",
    match = { all = { "Blizzard_ActionBar/Shared/ActionBar.lua" }, any = { "UpdateShownButtons", "SetShowGrid", "UpdateVisibility", "UpdateFrameStrata" }, none = { "UpdateBottomActionBarPositions" } },
    why = {
      call = "the bars' protected calls from Blizzard's own code: SetFrameStrata, buttons' and containers' SetShown, HideBase/ShowBase, and Edit Mode's SetPoint/SetScale of MultiBarLeft/Right, all blocked as an addon's in a fight",
      caller = "unknown: no Cinematic frame in any stack. 18:48 = the spellbook micro button's own click (MainMenuBarMicroButtons.lua:957) > TogglePlayerSpellsFrame > ShowUIPanel's center branch (UIParentPanelManager.lua:294) > SetUIPanel > Show > PlayerSpellsFrame OnShow > MultiActionBar_ShowAllGrids, already tainted at the first bar's SetFrameStrata. 18:50/18:53 = ACTIONBAR_SLOT_CHANGED > UpdateAction > MultiBarBottomLeft:UpdateShownButtons, an event handler that starts clean: a field it reads on that bar was ours then",
      path = "unknown: something earlier in that session (18:25 login, a fight from 18:47:47, Ghost Wolf, the auto-run camera) left a value the window manager, the micro button or the bar reads written by our code; a /reload cleared it",
      rule = "a read of a tainted value taints the rest of the run, and a field written in a tainted run stays tainted (each later read taints again) till a /reload",
      pattern = "unknown. Ruled out by /cine debug bartaint, each with 0 fields of ours and 0 bar calls blocked (control proves the scan sees ours): a fresh session; the spellbook opened by its key or out of a fight; from the Menu Wheel in a fight (its first load too); the wheel's Game Menu slot (CloseAllWindows/HideUIPanel/ShowUIPanel from our code), window manager slots checked by name",
    },
    dont = "Not known yet. The dev copy logs the next one as it happens: Dev/BarTaintCatch.lua scans the first blocked bar call of a session and writes every tainted field with its writer under the bartaint category of /cine log. Read those lines first.",
    fix = "open 2026-11-24: diagnosis only. Dev/BarTaintCatch.lua (auto scan, Tools/offline/bartaintcatch.lua), Dev/BarTaintTest.lua (/cine debug bartaint).",
    -- (A way to make it, 2026-12-20, run q9221: /cine debug radialprobe forced GamepadRadial open and its picks
    -- opened the spellbook and character window from addon code; at the next fight 48 bar calls blocked, bartaint
    -- naming PlayerSpellsFrame.tabSystem.selectedTabID and SpellBookFrame.PagedSpellsFrame.frames. A /reload
    -- cleared it. Not shown to be the cause of 2026-11-24.)
    seen = { "2026-11-24", "2026-12-20" },
    example = [[blocked  (Blizzard_ActionBar)
  CinematicDev: MultiBarBottomLeft:SetFrameStrata() (in combat)
[C]: in function 'SetFrameStrata'
[Blizzard_ActionBar/Shared/ActionBar.lua]:199: in function 'UpdateFrameStrata'
[Blizzard_ActionBar/Shared/ActionBar.lua]:169: in function 'SetShowGrid'
[Blizzard_ActionBar/Shared/MultiActionBars.lua]:108: in function 'MultiActionBar_ShowAllGrids'
[Blizzard_PlayerSpells/Blizzard_PlayerSpellsFrame.lua]:53: in function <...Blizzard_PlayerSpells/Blizzard_PlayerSpellsFrame.lua:42>]],
    source = "pasted 2026-11-24 18:48-18:53 (Forever, a fight, spellbook not opened by hand)",
  },

  {
    id = "talents-opened-by-us",
    status = "fixed",
    title = "Action bars vanish in a fight till a /reload, after one of our buttons opened the talents window (Forever)",
    match = { all = { "Blizzard_EditMode/Shared/EditModeManager.lua", "UpdateBottomActionBarPositions" }, any = { "MainActionBar:SetPointBase", "MultiBarBottomLeft", "MultiBarBottomRight", "StanceBar" } },
    why = {
      call = "MainActionBar:SetPointBase(), then MultiBarBottomRight, MultiBarBottomLeft and StanceBar's ClearAllPointsBase and SetPointBase, blocked as ours in a fight",
      caller = "the game's own layout pass: PetActionBar:Update > Hide on a target change with no pet, or the stance bar's update",
      path = "PlayerSpellsUtil.OpenToClassTalentsTab (TalentCalc.lua) or SetInspecting/InspectUnit (TalentLink.lua) from our click wrote the window's tab or inspected unit; its OnShow read them, then showed every bar's grid, which laid the bars out: MainActionBar.snappedToFrame became ours",
      rule = "a field written from our code taints the run that reads it, and what that run writes; ShowUIPanel hands the show to the game's own code, so it stays clean",
      pattern = "calling a game window's own tab, unit or toggle functions from our code, instead of a plain ShowUIPanel",
    },
    dont = "Open the talents window with ShowUIPanel(PlayerSpellsFrame) only. Never PlayerSpellsUtil's openers, SetTab, SetInspecting or InspectUnit from our code.",
    check = { pattern = [=[PlayerSpellsUtil\.(Open|Toggle)|\bSetInspecting\s*,|:SetInspecting\(|\bInspectUnit\s*[,(]]=], allow = { "Dev/" } },
    fix = "2026-12-31: TalentCalc.lua's way back is a plain ShowUIPanel; TalentLink.lua is gone. /cine debug bartaint snapload snaptalents snapclean (q5919 before: 210 blocked; qfce7 after: 0, the bars laid out 7 times in the fight).",
    seen = { "2026-12-31" },
    example = [[blocked  (Blizzard_EditMode)
  Cinematic: MainActionBar:SetPointBase() (in combat)
[Blizzard_EditMode/Shared/EditModeManager.lua]:313: in function 'SetToLayoutAnchor'
[Blizzard_EditMode/Shared/EditModeManager.lua]:712: in function 'UpdateBottomActionBarPositions'
[Blizzard_EditMode/Shared/EditModeManager.lua]:595: in function 'UpdateActionBarLayout'
[Blizzard_ActionBar/Shared/ActionBar.lua]:373: in function 'UpdateVisibility']],
    source = "issue 9, v2.1.82 (Forever, a druid)",
  },

  -- Style Studio --------------------------------------------------------------
  {
    id = "studio-stage-at-load",
    status = "fixed",
    title = "Every reload: a card's preview reads ns.db before it exists (CombatVision.lua:321, ZoneCard.lua), from Style Studio's page made at load",
    match = { any = { "CombatVision.lua:321: attempt to index field 'db'", "ZoneCard.lua:%d+: attempt to index field 'db'" } },
    why = {
      call = "Setup reads ns.db.cardThirdX for the lower-third place; ns.db is nil",
      caller = "Style Studio's Host:ShowStage (Style/Studio/Studio.lua) refreshing the Cards page's preview",
      path = "ADDON_LOADED > Locales.lua's language callbacks > Options.lua makes every page > CreateCardStylesPanel > Studio's StyleEditorPage > its first Redraw > ShowStage > preview:Refresh > ns.PlayCard, all before Core.lua sets ns.db = CinematicDB",
      rule = "the options pages are made at load, before ns.db; a page's controls may lay out then, but nothing that reads settings or plays may run until the page shows",
      pattern = "any page's draw at build time that reaches a preview, a card or a setting read",
    },
    dont = "Don't play or refresh a preview while its page is made: draw the stage only when the host shows (its OnShow redraws).",
    fix = "2026-11-25: Host:ShowStage draws the stage only when the host IsVisible (Style/Studio/Studio.lua). Found by testqueue.py's queue-wide error sweep. Seen again in the 12:47-13:04 queue runs: now also at the root, the card preview's own Refresh (Visions/CardsPage.lua) and ShowStage return while ns.db is nil, so no path that reaches the preview at load can play a card.",
    seen = { "2026-11-25", "2026-11-25 12:47-13:04 (reloads)" },
    example = [[caught: ...terface/AddOns/CinematicDev/Visions/CombatVision.lua:321: attempt to index field 'db' (a nil value) [in test queue, between tests]
[CinematicDev/Visions/CombatVision.lua]:1042: in function 'PlayCard'
[CinematicDev/Visions/CardsPage.lua]:351: in function <CinematicDev/Visions/CardsPage.lua:315>
[CinematicDev/Style/Studio/Studio.lua]:471: in function 'ShowStage'
[CinematicDev/Style/Studio/Studio.lua]:769: in function 'StyleEditorPage'
[CinematicDev/Visions/CardsPage.lua]:1841: in function 'CreateCardStylesPanel']],
    source = "the dev error window and the saved log, 2026-11-25 12:31-12:41 (every reload of the test queue)",
  },

  {
    id = "studio-footer-anchor-loop",
    status = "fixed",
    title = "Nameplate Style's editor: its tool bar anchored under the settings while they still hung under it (Studio.lua:912, SetPoint dependent region)",
    match = { all = { "Studio.lua:", "Cannot anchor to a region dependent on it", "StyleEditorPage" } },
    why = {
      call = "bar:SetPoint(TOPLEFT, host.body, BOTTOMLEFT) in ns.StyleEditorPage's f.pickers block",
      caller = "ns.StyleEditorPage for the nameplate editor (f.pickers: Undo/Redo moved under the settings, the mock 2026-11-25)",
      path = "host.body was placed under bar a line before; bar then anchored to body before body let go of bar -> a loop -> the game refuses it, the page's editor never finishes (every 'its editor shows' failed)",
      rule = "a frame can't anchor to one that hangs (directly or not) on it: clear the other's points first",
      pattern = "swapping which of two frames hangs under the other",
    },
    dont = "Don't anchor A to B while B is still anchored to A: ClearAllPoints and re-place B first.",
    fix = "2026-11-25: the body re-placed on the holder first, then the bar under it (Style/Studio/Studio.lua).",
    seen = { "2026-11-25" },
    example = [[Studio.lua:912: Action[SetPoint] failed because[Cannot anchor to a region dependent on it]: attempted from: Frame:SetPoint.
[CinematicDev/Style/Studio/Studio.lua]:912: in function 'StyleEditorPage']],
    source = "test queue qb32c (/cine debug stylestudio mockplates), Forever, 2026-11-25 19:37",
  },
  {
    id = "studio-list-atlas-usage",
    status = "fixed",
    title = "Nameplate Style's Theme list: an option's atlas was true (a yes/no), SetAtlas refused it (Controls.lua Fill)",
    match = { all = { "SetAtlas", "Controls.lua" } },
    why = {
      call = "row.sample:SetAtlas(o.atlas) in the Studio list's Fill (and the closed picker's, the tiles')",
      caller = "the Theme tiles/list (Style/Studio/Frames/Nameplates.lua): entry.atlas from ns.StyleTexturePath's second return",
      path = "StyleTexturePath gives (path, isAtlas, ...): isAtlas (true) stored as the atlas name -> SetAtlas(true) -> Usage error each time the list drew",
      rule = "a multi-return's second value isn't the first's kind: read what each return is",
      pattern = "taking a flag return for the value it flags",
    },
    dont = "Don't store StyleTexturePath's second return as an atlas name: the path is the name when it's true.",
    fix = "2026-11-26: the Theme options take the path as their atlas when it's one; Controls.lua's SetSample sets an atlas only when it's a name the game has, else the file, else a plain swatch.",
    seen = { "2026-11-26" },
    example = [==[Texture:SetAtlas(): Usage: ("atlasName"[, useAtlasSize, filterMode, resetTexCoords, wrapModeHorizontal, wrapModeVertical])
[CinematicDev/Style/Studio/Controls.lua]:353: in function 'Fill']==],
    source = "the user's /cine log, 2026-11-26 07:52",
  },
  {
    id = "studio-panel-anchor-loop",
    status = "fixed",
    title = "Nameplate Style's tabs: the framed panel's bottom hung from the settings column, which hangs from the panel (Studio.lua:1071, SetPoint dependent region)",
    match = { all = { "Studio.lua:", "Cannot anchor to a region dependent on it", "Relative: [SettingsPanel" } },
    why = {
      call = "panel:SetPoint(BOTTOM, holder, BOTTOM) in ns.StyleEditorPage's Redraw (C_Timer)",
      caller = "host:Redraw on the Nameplate Style tabs (mockChrome), to make the panel reach the settings' last row",
      path = "panel top <- mock title <- page title <- stack <- preview spot <- holder: the holder hangs from the panel, so the panel can't hang from it; the game refused it on every redraw (6 in 3 s, safety stop)",
      rule = "a frame can't anchor to one that hangs (directly or not) on it",
      pattern = "making a container reach its content by anchoring the container to the content",
    },
    dont = "Don't anchor the tabs' panel to anything on the page: size the page (content:SetHeight) and let the panel follow its bottom.",
    fix = "2026-11-25: the panel follows the page's bottom only; the page grows to the column's bottom (Reach, twice), and ContentDepth skips the panel (depthSkip) so the page can shrink again.",
    seen = { "2026-11-25" },
    example = [==[Studio.lua:1071: Action[SetPoint] failed because[Cannot anchor to a region dependent on it]: attempted from: Frame:SetPoint. | Relative: [SettingsPanel.Container.SettingsCanvas...]==],
    source = "test queue q892b (/cine debug stylestudio mockplates), Forever, 2026-11-25 21:07",
  },

  -- Chat --------------------------------------------------------------------
  {
    id = "slash-leftout-unnamed-call",
    status = "fixed",
    title = "A slash command of a left-out part errors \"attempt to call a nil value\" (no field named) instead of saying it isn't loaded",
    match = { all = { "Slash.lua:", "attempt to call a nil value" } },
    why = {
      call = "ns.ToggleDamageReport(...) (Slash.lua's /cine report) with Visions left out: the function isn't there",
      caller = "HandleSlash's left-out guard, LeftOutField (Slash.lua)",
      path = "Forever's message named no field (\"attempt to call a nil value\"), so the guard's field match found nothing and the error was raised as a real one",
      rule = "Lua 5.1 doesn't always name what it tried to call: \"field 'X'\", \"field '?'\" or nothing at all",
      pattern = "any check that reads the field name out of a Lua error message",
    },
    dont = "Don't rely on the error text naming the field: back it with what the code itself saw (the ns names the command read and found nothing).",
    fix = "2026-12-02: LeftOutField takes an unnamed call of nothing as left out when the command read an ns name ns hasn't (nsMisses). Tools/offline/auditsettings.lua check 2: both ways.",
    seen = { "2026-12-02" },
    example = [[Interface/AddOns/CinematicDev/Slash.lua:448: attempt to call a nil value
[CinematicDev/Slash.lua]:2253: in function 'ToggleDamageReport'
[CinematicDev/Slash.lua]:448: in function <CinematicDev/Slash.lua:323>]],
  },
  {
    id = "speech-edges-ipairs-nil",
    status = "fixed",
    title = "The lines from behind you: arithmetic on a nil chat window edge (Speech.lua:351) while ChatFrame1 has no place yet",
    match = { all = { "Speech.lua:", "attempt to perform arithmetic on local" },
      any = { "local 'left'", "local 'right'", "local 'top'" } },
    why = {
      call = "Edges(ChatFrame1) multiplies the window's GetLeft/GetRight/GetTop by the scale",
      caller = "PlaceSpot (UI/Speech.lua), as the speech-behind holder is made or placed (ns.SpeechBehindSpot, a bubble line, Emote Vision's card asking where it sits)",
      path = "ChatFrame1 with no place yet (moved or let go by a HUD switch flip, in the gating test's HUD step) -> GetLeft() nil -> the check, an ipairs over { left, right, top }, stops at the first nil and passes -> left * scale errors",
      rule = "ipairs stops at the first nil: a table of maybe-nil values can't be checked with it",
      pattern = "any `for _, v in ipairs({ a, b, c })` used to test that a, b and c are all set",
    },
    dont = "Don't check several maybe-nil values with ipairs over a table of them: test each one.",
    fix = "2026-11-25: Edges tests each edge itself (UI/Speech.lua). Tools/offline/speechedges.lua: each edge nil in turn, a spot and no error.",
    seen = { "2026-11-25" },
    example = [[Lua Error: Interface/AddOns/CinematicDev/UI/Speech.lua:351: attempt to perform arithmetic on local 'left' (a nil value)
[Interface/AddOns/CinematicDev/UI/Speech.lua]:351: in function <Interface/AddOns/CinematicDev/UI/Speech.lua:343>
[Interface/AddOns/CinematicDev/UI/Speech.lua]:375: in function <Interface/AddOns/CinematicDev/UI/Speech.lua:357>]],
    source = "the game's console, 2026-11-25 12:43 (Forever, /cine debug gating run 4, step 2 hud)",
  },
  {
    id = "link-icon-anchor-fontstring",
    status = "fixed",
    title = "A Style palette anchored to a checkbox's text: GetFrameLevel on a font string (StylePages.lua:361)",
    match = { all = { "StylePages.lua:", "attempt to call a nil value" }, any = { "GetFrameLevel", "StyleIcon" } },
    why = {
      call = "button:SetFrameLevel(anchor:GetFrameLevel()) in LinkIcon (Style/StylePages.lua), from ns.StyleIcon",
      caller = "Range Look's palettes by each in-range tick (Options.lua Palette, its anchor cb.Text)",
      path = "the Range Vision page built -> a palette per tick anchored to the tick's text -> a FontString has no GetFrameLevel -> attempt to call a nil value (x2, run q2b27, 2026-12-02)",
      rule = "only frames have frame levels; regions (font strings, textures) don't",
      pattern = "any helper taking an anchor and calling a frame-only method (GetFrameLevel, SetFrameLevel, GetFrameStrata) on it",
    },
    dont = "Don't call frame-only methods on an anchor that may be a region: take its frame (GetParent) when it has no GetFrameLevel.",
    fix = "2026-12-02: LinkIcon takes the level from the anchor when it's a frame, else from the anchor's parent, else from the button's parent.",
    seen = { "2026-12-02" },
    example = [[AddOns/CinematicDev/Style/StylePages.lua:361: attempt to call a nil value
[C]: in function 'GetFrameLevel'
[CinematicDev/Style/StylePages.lua]:361: in function <CinematicDev/Style/StylePages.lua:357>
[CinematicDev/Style/StylePages.lua]:389: in function 'StyleIcon'
[CinematicDev/Options.lua]:17735: in function 'Palette']],
    source = "the test queue's error scan, 2026-12-02 12:42 (Forever, run q2b27)",
  },
  {
    id = "unit-style-tab-names-shadowed",
    status = "fixed",
    title = "Unit Style's Frames rows: preview.TAB_NAMES on the panel's preview frame (UnitStyle.lua:4533)",
    match = { all = { "UnitStyle.lua:", "attempt to index a nil value" }, any = { "CreateUnitStylePanel" } },
    why = {
      call = "L[preview.TAB_NAMES[id]] in ns.CreateUnitStylePanel's Frames rows (Style/UnitStyle.lua, uncommitted work)",
      caller = "Options.lua building the Style panels at login (Locales.lua's queued builders)",
      path = "login -> Options builds the panels -> CreateUnitStylePanel -> its own `local preview` (the preview frame, line 4282) shadows the file's preview table -> .TAB_NAMES is nil -> indexed (x2, runs q8666 and q7e89, 2026-12-03)",
      rule = "a local named like a file-level table hides it for the rest of the function",
      pattern = "reading the file-level preview table (UNITS, TAB_NAMES) inside CreateUnitStylePanel, below its local preview",
    },
    dont = "Don't read the file's preview table inside CreateUnitStylePanel: its local preview is the frame. Take what you need from FRAMES (or before the local).",
    fix = "2026-12-03: the Frames rows take each tab's name from FRAMES as they list the ids.",
    seen = { "2026-12-03" },
    example = [[AddOns/CinematicDev/Style/UnitStyle.lua:4533: attempt to index a nil value
[C]: ?
[CinematicDev/Style/UnitStyle.lua]:4533: in function 'CreateUnitStylePanel'
[CinematicDev/Options.lua]:23864: in function 'fn'
[CinematicDev/Locales/Locales.lua]:76: in function <CinematicDev/Locales/Locales.lua:59>]],
    source = "the test queue's error scan, 2026-12-03 16:49 and 17:09 (Forever, runs q8666, q7e89)",
  },
  {
    id = "tooltip-settext-empty-fontstring",
    status = "fixed",
    title = "The CineMode page's banner tooltip: SetText got nil, read back off a title not painted yet (Options.lua:5408)",
    match = { all = { "bad argument #1 to 'SetText'", "Options.lua:" }, any = { "Options.lua:5405", "BannerTip" } },
    why = {
      call = "GameTooltip:SetText(banner.title:GetText(), ...) in the banner's BannerTip (Options.lua), its OnEnter",
      caller = "the mouse over the CineMode page's banner (or its big switch) as the page first opened",
      path = "first open of the CineMode page -> lazyPages makes its body while the canvas is shown -> the banner is made shown, so its OnShow (PaintBanner, which sets the title) doesn't run -> the first paint waits for the half-second tick -> hovered before it: title empty -> GetText() nil -> SetText(nil) (x1, 2026-12-05 11:47:26)",
      rule = "engine rule all.fontstring.empty-text-nil: an empty font string's GetText() is nil, and a tooltip's SetText refuses nil; a frame made while its parent shows gets no OnShow",
      pattern = "a tooltip whose words are read back off a font string (x:GetText()) with no `or \"\"`, when that string is filled later (OnShow, a tick, a refresh)",
    },
    dont = "Don't read a tooltip's words back off a font string: take them from the state that filled it, or add `or \"\"`. Paint a lazily made frame once as it's made, not only on OnShow.",
    check = { pattern = [[Tooltip:(SetText|AddLine)\([^,()]*:GetText\(\)\s*,]] },
    fix = "2026-12-05: BannerTip takes its title from ns.lastCinematic, as PaintBanner does; PaintBanner also runs once as the banner is made. The five other tooltips that read a label back (Options.lua, UI/GridRows.lua) got `or \"\"`. Tools/offline/bannertip.lua",
    seen = { "2026-12-05" },
    example = [[11:47:26 x1  error  (CinematicDev)
  Interface/AddOns/CinematicDev/Options.lua:5408: bad argument #1 to 'SetText' (Usage: self:SetText(text [, color, alpha, wrap]))
      [C]: ?
      [C]: in function 'SetText'
      [CinematicDev/Options.lua]:5408: in function <CinematicDev/Options.lua:5405>]],
    source = "pasted by the user, 2026-12-05 11:47:26 (CinematicDev)",
  },
  {
    id = "fight-ledger-forbidden-onshow",
    status = "fixed",
    title = "Flagging a fought addon frame hooked its OnShow, which the frame refuses (Conflicts.lua)",
    match = { all = { "cannot replace a forbidden script handler", "Conflicts.lua", "in function 'NoteAddonFight'" } },
    why = {
      call = "frame:HookScript(\"OnShow\") in Ledger (Conflicts.lua), through ns.TimedHookScript",
      caller = "ns.NoteAddonFight flagging ControllerForeverProcAlerts, from our SetAlpha hook (Frames.lua)",
      path = "ControllerForever redraws its proc alerts -> SetAlpha -> our hook -> 6th time: FlagFight -> Ledger -> HookScript refused (x1 per load; 14:30:41 and 14:35:13)",
      rule = "a frame can refuse a new script handler; why this one does is not known",
      pattern = "HookScript / SetScript on another addon's frame, found by name, without pcall",
    },
    dont = "Don't hook a script on another addon's frame outside a pcall.",
    fix = "2026-12-19: Ledger's HookScript is in a pcall; that frame's shows aren't counted. Tools/offline/methods.lua. Not yet seen clean in game.",
    seen = { "2026-12-19" },
    example = [[error: Frame:HookScript(): Cannot assign script handler for 'onshow' (cannot replace a forbidden script handler)
[CinematicDev/Modules.lua]:185: in function 'TimedHookScript'
[CinematicDev/Conflicts.lua]:565: in function <CinematicDev/Conflicts.lua:561>
[CinematicDev/Conflicts.lua]:719: in function <CinematicDev/Conflicts.lua:710>
[CinematicDev/Conflicts.lua]:766: in function 'NoteAddonFight']],
    source = "test queue q603d, Forever, 2026-12-19 14:30:41",
  },
  {
    id = "runbinding-forbidden",
    status = "fixed",
    title = "A dev test ran a key binding with RunBinding: forbidden to addons (Dev/CVarTraceTest.lua)",
    match = { all = { "RunBinding()" } },
    why = {
      call = "RunBinding(\"ALLNAMEPLATES\") (Dev/CVarTraceTest.lua, step platekey)",
      caller = "the test's timer, to press the all nameplates key by itself",
      path = "step 6 -> C_Timer.After(0, RunKey) -> RunBinding -> refused, the key's code never ran (x1, run q7ac0, 2026-12-12 10:04:41)",
      rule = "engine rule forever.keys.runbinding-forbidden: RunBinding is the game's own only",
      pattern = "any RunBinding call of ours",
    },
    dont = "Don't call RunBinding. Run the action's own lines when they call nothing protected, or ask for the real key.",
    check = { pattern = [[^[^-]*\bRunBinding\(]] },
    fix = "2026-12-12: the test runs the key's own lines (Settings.GetValue / SetValue). Dev copy only, never in a release.",
    seen = { "2026-12-12" },
    example = [[ADDON_ACTION_FORBIDDEN: RunBinding()
by [tail call]: ? < [C]: in function 'RunBinding' < [cvartrace key]:1: in main chunk]],
    source = "queue run q7ac0, 2026-12-12 10:04:41 (Forever, CinematicDev)",
  },
  {
    id = "softtarget-held-in-fight",
    status = "fixed",
    title = "Glow on quest objects wrote SoftTargetInteract each second in a fight, gamepad UI on (Visions/QuestGlow.lua)",
    match = { all = { "in function 'SetCVar'", "Visions/QuestGlow.lua" } },
    why = {
      call = "SetCVar(\"SoftTargetInteract\", \"3\") in KeepHeld (Visions/QuestGlow.lua)",
      caller = "the glow's own loop: FeatureLoop -> Update -> KeepHeld, once a second",
      path = "Glow on quest objects on, a quest nearby -> SoftTargetInteract held at 3 -> the gamepad UI lays its temporary value over it (1; 0 as a fight starts) -> it never reads back 3 -> written again each second, in fights too -> blocked each time (x36 in their error, 2026-12-12)",
      rule = "SoftTargetInteract and SoftTargetInteractRange are protected in fights like the nameplate settings, and a temporary value hides what SetCVar stores",
      pattern = "deciding which settings a fight protects by the name nameplate (and UnitName) alone; writing a setting back again and again with no look at whether the write took",
    },
    dont = "Don't take nameplate and UnitName settings for the only ones a fight protects: SoftTarget ones are too. And don't keep writing one back that doesn't read back.",
    check = { pattern = [[find\("\^nameplate"\)(?!.*\^SoftTarget).*(InCombatLockdown|\^UnitName)]], allow = { "Dev/" } },
    fix = "2026-12-12: KeepHeld leaves the protected ones for after the fight (ns.CVarFightStops), and the ones the gamepad UI lays its own value over alone (ns.PadLays; gamepad-laid-setting-yours-lost). Core.lua's SecureCVar (the Game Settings page) and RestoreSavedCVars (a /reload in a fight) count SoftTarget settings too: yours were dropped there. Tools/offline/softtargetfight.lua",
    engine = { "forever.softtarget.cvars-protected-combat", "forever.gamepad.softtarget-temp", "forever.cvar.secure-flag" },
    seen = { "2026-12-12" },
    example = [[36x [ADDON_ACTION_BLOCKED] AddOn 'Cinematic' tried to call the protected function 'UNKNOWN()'.
[C]: in function 'SetCVar'
[Blizzard_SharedXMLBase/CvarUtil.lua]:13: in function <Blizzard_SharedXMLBase/CvarUtil.lua:9>
[C]: in function 'SetCVar'
[Cinematic/Visions/QuestGlow.lua]:626: in function <Cinematic/Visions/QuestGlow.lua:616>
[Cinematic/Visions/QuestGlow.lua]:674: in function <Cinematic/Visions/QuestGlow.lua:663>]],
    source = "a player's error and /cine log, pasted 2026-12-12 (Forever, v2.1.54, gamepad UI)",
  },
  {
    id = "gamepad-laid-setting-yours-lost",
    status = "fixed",
    title = "Gamepad UI on: a held setting it lays its own value over never showed, and the player's own was lost (no error line)",
    match = { all = { "gamepadcvarsmatrix", "lost SoftTarget" } },
    why = {
      call = "GetCVar read as the player's own value, then SetCVar of ours, on a setting with the gamepad UI's temporary value over it",
      caller = "ns.ApplyCVarSet (Quest soft targeting, Object icons hidden, Fishing reel), MultiQuestFix's SoftOn, the Shoulder Cam's SoftHold and calibration",
      path = "gamepad UI on -> GetCVar gives the game's temporary value -> saved as yours -> ours stored under it, never showing -> letting go, the temporary value reads the same as the saved one -> nothing written, ours left stored; else the game's value written over yours",
      rule = "with the gamepad UI on, Blizzard_Gamepad/Core.lua lays temporary values over 29 settings: GetCVar reads those, SetCVar stores under them",
      pattern = "saving, holding or putting back one of Core.lua's PAD_LAID settings by GetCVar and SetCVar with no look at ns.PadLays",
    },
    dont = "Don't save, hold or put back a PAD_LAID setting (Core.lua) by hand: use ns.CVarSet, or ask ns.PadLays first; to change what shows there, ns.LayPadTemp. Tools/padcheck.py flags a new use.",
    fix = "2026-12-12: while the gamepad UI is on, sets don't write those settings nor save yours; putting one back always writes; Hide object icons and the calibration lay a temporary value of their own. Tools/offline/gamepadcvarsmatrix.lua, softtargetfight.lua",
    engine = { "forever.gamepad.softtarget-temp", "forever.gamepad.keeps-centered" },
    seen = { "2026-12-12" },
    example = [[FAIL gamepad-cvars | set=Quest_soft_targeting ui=gamepad when=calm: blocked 0, lost SoftTargetInteract SoftTargetNameplateInteract
(Tools/offline/gamepadcvarsmatrix.lua)]],
    note = "Players who used these with the gamepad UI on before the fix may have SoftTargetInteract at 3 stored, seen once they turn it off: not repaired, we can't tell it from their own pick.",
    source = "found offline by the gamepad mode, 2026-12-12 (Tools/gamepad-kit.md)",
  },
  {
    id = "number-box-reads-inherit",
    status = "fixed",
    title = "Number box on a Style page that inherits: arithmetic on a string value (Options.lua Now())",
    match = { all = { "Options.lua:703", "attempt to perform arithmetic on a string value" } },
    why = {
      call = "(value or 0) * scale in a number box's Now(), value being the string \"inherit\"",
      caller = "rows.Slider (StylePages.lua) -> line:Box with K(key), the Name Style Max size row (function format)",
      path = "a function format skips rows.Slide (the bar), so the row is a number box; a name row's own setting starts as \"inherit\" and the box read it raw",
      rule = "none of the game's: our tabbed panels hand a setting on as \"inherit\"; only panel.resolved gives the number",
      pattern = "a number box or bar reading a field's raw value on a panel whose settings inherit, with no fallback to panel.resolved",
    },
    dont = "Don't give a number box a panel field's raw get(): wrap it so a non-number falls back to panel.resolved(key), as rows.Slider does.",
    fix = "2026-12-15: rows.Slider wraps the field for its box, a non-number value read from panel.resolved.",
    seen = { "2026-12-15" },
    example = [[Interface/AddOns/CinematicDev/Options.lua:703: attempt to perform arithmetic on a string value
[CinematicDev/Options.lua]:771: in function <CinematicDev/Options.lua:770>
[CinematicDev/Style/StylePages.lua]:4168: in function 'Refresh']],
    source = "a pasted error, 2026-12-15 (Name Style Max size, uncommitted)",
  },
  {
    id = "chat-edit-box-secret-text",
    status = "fixed",
    title = "Typed-emote note read a chat edit box's secret text (Camera.lua OnTextChanged), x80, the error guard stopped Cinematic",
    match = { all = { "Camera/Camera.lua", "attempt to index a secret string value" } },
    why = {
      call = "self:GetText():match(...) in the OnTextChanged hook on ChatFrameNEditBox",
      caller = "the game's edit box, on every text change",
      path = "in a battleground -> Guild & Communities (J) opened -> the edit box text read secret -> match indexed it, 5 errors in 3 sec -> the guard stopped Cinematic until /reload",
      rule = "a secret string can't be indexed or matched; ask issecretvalue first (what makes this text secret is not known)",
      pattern = "a GetText() on a game edit box matched without issecretvalue",
    },
    dont = "Ask issecretvalue of any text read from a game frame before matching, indexing or joining it.",
    fix = "2026-12-16: the hook skips a secret text. Tools/offline/typedemotesecret.lua 4 (fails on the old code)",
    seen = { "2026-12-16", "2026-12-23" },
    example = [[ERROR: Interface/AddOns/Cinematic/Camera/Camera.lua:1658: attempt to index a secret string value (execution tainted by 'Cinematic')]],
    source = "a player log, v2.1.59, Forever, 2026-12-16 10:09:45 (bug B72)",
  },
  {
    id = "frame-name-secret",
    status = "fixed",
    title = "A detached part with a secret name stopped Cinematic (FadeDetached's log line)",
    match = { all = { "compare local 'name' (a secret string value", "FadeDetached.lua" } },
    why = {
      call = "name ~= \"\" in FadeDetached.lua NameOf, name the secret answer of GetDebugName",
      caller = "Take's log line for a part another addon detached",
      path = "a player with MiniAuras and EllesmereUI, in play; five in 3 s stop the addon",
      rule = "a frame's GetName and GetDebugName can answer secret (rule forever.frame.name-secret)",
      pattern = "a name read off a frame that isn't ours, compared, keyed or searched with no secret check; one shared guard existed (ns.FrameName) and copies went without",
    },
    dont = "Read a name off a frame that isn't ours with ns.Name or ns.DebugName (Checks.lua); secretlint.py counts the ones that don't.",
    fix = "2026-12-20: 7504e428 (the crash), 1b0d1558 (the shared reader), f81ddb19 and c485c41e (the other reads)",
    engine = { "forever.frame.name-secret" },
    seen = { "2026-12-19" },
    example = [[Interface/AddOns/Cinematic/FadeDetached.lua:68: attempt to compare local 'name' (a secret string value, while execution tainted by 'Cinematic')]],
    source = "a player log, v2.1.67, Forever, 2026-12-19 21:47:48 (bug B103)",
  },
  {
    id = "rollcard-look-switch-parts-missing",
    status = "fixed",
    title = "Ticking Classic in Roll Vision's Style tab threw, and the preview's update loop was turned off",
    match = { all = { "RollWindow.lua", "a nil value" }, any = { "field 'qborder'", "field 'cast'" } },
    why = {
      call = "card.qborder:SetAtlas in FillCard and card.cast.style in BarColor, both nil",
      caller = "the settings page drawing its preview again (Options.lua's refresh of its controls) right after rollLook changed",
      path = "the card read the chosen style live, but its parts are only made by StyleCard, which waits for RefreshRollStyle's styleVersion; the page redraws its preview before that",
      rule = "a settings control's click refreshes the page's controls before (and apart from) the setting's own Changed",
      pattern = "parts made under one setting's value at styling time, used under its value read again at fill time; the offline check and the kit test both called RefreshRollStyle after every change, so neither saw the player's order",
    },
    dont = "Don't trust a styled-version number alone when a fill reads the look live: what decides which parts exist must itself force the restyle (FillCard's dressedClassic).",
    fix = "2026-12-21: FillCard bumps styleVersion when Classic differs from what cards were dressed in; Tools/offline/rolllooks.lua 'switched to ... live'",
    seen = { "2026-12-21" },
    example = [[Interface/AddOns/CinematicDev/Visions/RollWindow.lua:1158: attempt to index field 'qborder' (a nil value)]],
    source = "the user's log, Forever, 2026-12-21 11:01:20",
  },
  {
    id = "createframe-minimap-unknown-type",
    status = "fixed",
    title = "Unable to create frame type: Minimap (an addon can't make a second minimap)",
    match = { all = { "Unable to create frame type: Minimap" } },
    why = {
      call = "CreateFrame(\"Minimap\", ...) from Dev/SecondMapTest.lua, three times (one per step)",
      caller = "the probe for a second minimap (run q1f2c), in a pcall",
      path = "the call raises \"Unknown frame type 'Minimap'\" for us, and the game also writes its own console error, which pcall doesn't stop",
      rule = "Minimap is a frame type only the game's XML can make: there is one minimap (forever.minimap.no-second-minimap)",
      pattern = "asking the game again for something it already refused",
    },
    dont = "Don't CreateFrame(\"Minimap\"). Nor a <Minimap> in addon XML: same refusal at load.",
    fix = "2026-12-21: the probe's second-minimap steps are gone (answered). Seen again 13:25 from the probe's XML try (Dev/SecondMap.xml:4), gone since: the file and its .toc line removed, the XML refusal settled",
    check = { pattern = [=[CreateFrame\(\s*["']Minimap["']]=] },
    seen = { "2026-12-21" },
    example = [[Unable to create frame type: Minimap]],
    source = "test queue q1f2c, Forever 71542, 2026-12-21 13:01",
  },
  {
    id = "toc-file-not-written-yet",
    status = "fixed",
    title = "CinematicDev.toc lists a file the game could not load (Style/PersonalPage.lua, Visions/RangeMarks.lua: being written)",
    match = { all = { "Error loading" }, any = { "Style/PersonalPage.lua", "Visions/RangeMarks.lua", "Visions/QuestPage.lua", "Dev/EuiAddonMenuTest.lua" } },
    why = {
      call = "the game's own .toc loader, no Lua line and no syntax error in Logs/FrameXML.log",
      caller = "ours: the .toc line was in before the file could be read. Most likely the file was not written yet (a session building the page), not shown directly",
      path = "one /reload at 13:05 while the page was being built; the file on disk at 13:08 compiles. RangeMarks.lua the same: retail load at 13:46:53, the file not on disk yet just after, there and clean minutes later. QuestPage.lua too: 16:23:24, .toc saved 16:20:57, the file there and clean at 16:25. EuiAddonMenuTest.lua is another case: Forever started 18:25:45, the file made 18:26:38.02 and its .toc line 18:26:38.08, the load failed 18:26:41.40 with both on disk (the .toc line was read, so the file was there by then); it compiles",
      rule = "a .toc line whose file is missing gives 'Error loading <file>' alone; a syntax error also names the line. A file made while the game runs can fail the same way though it's on disk: likely the game's list of files is older than the file (not proven, nor whether a /reload is enough; a restart is the safe way)",
      pattern = "a new file's .toc line written before the file, or a new file added while the game is starting or running",
    },
    dont = "Don't take the .toc line out: the page's session needs it.",
    fix = "2026-12-25: nothing to change, the file is there now. Write a new file first, its .toc line after. Still failing with the file on disk: restart the game",
    seen = { "2026-12-25" },
    example = [[Interface/AddOns/CinematicDev/CinematicDev.toc:299 Error loading Interface/AddOns/CinematicDev/Style/PersonalPage.lua]],
    source = "test queue q5aee, Forever 71619, 2026-12-25 13:05",
  },
  -- Game code ------------------------------------------------------------
  {
    id = "privateaurasui-container-not-initialized",
    status = "fixed",
    title = "Blizzard_PrivateAurasUI: a container anchor's Update / ParseAllAuras runs before its tables exist (no Cinematic line in the stack)",
    match = { all = { "Blizzard_PrivateAurasUI.lua" }, any = { "field 'containerSettings' (a nil value)", "field 'debuffs' (a nil value)" } },
    why = {
      call = "PrivateAuraAnchorContainerMixin: ClearPriorityTables (line 408, self.debuffs nil) and CheckUpdateBuff/Debuff/DispelIndicatorFrames (617/636/667, self.containerSettings nil), from PrivateAuraUnitWatcher:Clean's anchor:Update() and ParseAllAuras",
      caller = "ours, indirectly (found 2026-12-23): Frames.lua's Forever raid aura stand-ins hold raidFramesDisplayBuffs / Debuffs at 0 while the Buffs / Debuffs rows are faded in a group (CineMode on), and the 1 was only written back at PLAYER_LOGOUT (ns.LetGoForLogout). That write in the middle of the teardown makes the game rebuild its raid frames and leaves private aura anchors without a parent. No Cinematic frame is in the stacks. The logout write as the trigger is the likely cause, not shown by a direct probe",
      path = "seen on every load after a /reload in a group since 2026-12-16 (q19da, q2594, q2e1c: about 1 s and again 6-20 s after a /reload); runs qdd2a / qddf7 (2026-12-23): the errors follow the setting being 0 at the reload (ON as it comes 3 to 5 errors; sets let go a second before: 0; CineMode off with the sets forced on: 3), not a part of ours, not CineMode, not a fight",
      rule = "Blizzard's watcher puts an anchor in watcher.anchors BEFORE anchor:OnAnchorAdded fills containerSettings and the priority tables (PrivateAuraUnitWatcher:AddAnchor, line 1293); an anchor there without them errors in Update. ROOT FOUND 2026-12-16 in the game's own error reports (Forever/Errors/2026-12-16_10.19.51, 10.20.20, 10.21.25_Error_29988.txt, build 71427): at load, PrivateAuraInit.lua:29 (main chunk, 'anchors may have been added before this file was loaded') > AddPrivateAnchor > AddAnchor > OnAnchorAdded (Blizzard_PrivateAurasUI.lua:370) > CreateAndInitFromMixin(InboundContainerFrameMixin, self.parent) > Init:304 rawget(containerFrame, 0) with containerFrame nil: an already existing container anchor from C_UnitAurasPrivate.GetPrivateAuraAnchors() has no parent. OnAnchorAdded stops there, the anchor stays in watcher.anchors without containerSettings and priority tables, and every later Clean/ParseAllAuras/Update of that watcher errors (408, 617, 636, 667). No Cinematic frame in any of those stacks. What made the anchor parentless (2026-12-23): the game's raid frames rebuilt during the logout by our write-back of raidFramesDisplayBuffs (engine rule forever.privateauras.api-closed-and-reload-teardown)",
      pattern = "a setting of the game's raid frames held at 0 by our code across a /reload and written back only at PLAYER_LOGOUT; any write to a raid frame CVar during the logout teardown has the same shape",
    },
    dont = "Don't hide or wrap Blizzard_PrivateAurasUI from our code to quiet it. Don't write raidFrames* CVars at PLAYER_LOGOUT: let them go at the reload call (ns.RaidAuraReload, hook on C_UI.Reload). Don't treat a Buffs setting saved as 0 as the player's own value: it was left by a past exit.",
    fix = "fixed 2026-12-23 (card Tools/audits/2026-12-23-frames-raid-aura-reload.md): ns.RaidAuraReload, a hook on C_UI.Reload in Frames.lua, lets the aura stand-ins go at the reload call, out of a fight, so the setting is 1 before the logout begins; the group watch stays off for the rest (auraStandIns.reloading). Runs q32cc and qf423 (privateauras cv1..cv5): 0 errors in all 4 arms and Buffs 1 at every login from a clean start. A player whose Buffs was left at 0 by an old exit turns Display Buffs back on in the raid frame options. Not yet logged: a typed /reload by the player. Older notes: run qb008 (2026-12-16) first saw the errors only in the session after a typed /reload.",
    oldfix = "Run qb008 (privateauras, 2026-12-16 10:43-10:45, Forever, party of 5, one addon loaded: CinematicDev). Run qb008 (privateauras, 2026-12-16 10:43-10:45, Forever, party of 5, one addon loaded: CinematicDev): the errors came in the session that began at the typed /reload before the run (408 x2, 617 x1) and NOT in the three 30 s watches after the Reload-button reloads (as is, Cinematic alone, parts left out: 0, 0, 0). So they are not shown to depend on another addon or on our parts; what differs in the first session is NOT known (a typed /reload vs the macro, a group change, a fight at login: none tested). /cine debug privateauras (Dev/PrivateAurasTest.lua, offline Tools/offline/privateauras.lua) reloads in a party as is, with every other addon off, and with Cinematic's parts left out, counting these errors in each",
    seen = { "2026-12-16", "2026-12-23" },
    example = [[.../Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua:617: attempt to index field 'containerSettings' (a nil value)
[Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua]:617: in function 'CheckUpdateBuffFrames'
[Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua]:690: in function 'Update'
[Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua]:1272: in function <.../Blizzard_PrivateAurasUI/Blizzard_PrivateAurasUI.lua:1258>]],
    source = "test queue q2e1c / q2594 / q19da, Forever, 2026-12-16 10:20-10:27",
  },
  {
    id = "crash-editbox-regions-moved",
    status = "fixed",
    title = "The game crashes at /reload (ACCESS_VIOLATION, memory could not be \"executed\") after the Emote Vision page was opened",
    match = { all = { "ACCESS_VIOLATION", "could not be \"executed\"" } },
    why = {
      call = "the game's own teardown of the UI at a /reload: a UI region already deleted is deleted again (both dumps)",
      caller = "ours: Rounded(box) in Visions/EmotePage.lua gave every texture of an edit box's GetRegions() to a hidden frame (2026-12-25, never released)",
      path = "the page opened (its search and Campfire names boxes made), then /reload: the crash about 0.5 s in, after the settings were saved",
      rule = "engine rule all.editbox.regions-stay; likely the text cursor's texture, not shown directly",
      pattern = "region:SetParent on anything from an EditBox's GetRegions()",
    },
    dont = "Don't move an edit box's regions to hide them: SetAlpha(0) on its named pieces.",
    -- (By the name the loop over GetRegions() gives them, on any kind of frame: a line of text can't say which kind.
    -- The offline frames check the kind, but only on the pages they draw.)
    check = { pattern = [=[\bregions?\w*(\[[^\]]*\])?:SetParent\(|GetRegions\(.*:SetParent\(]=] },
    fix = "2026-12-25: the art is seen through (ns.OnMenuSkin), nothing moved; the offline frames (Tools/style-lab/frames.lua) error on such a SetParent. Run qd89c opened the page, then a clean /reload on Forever and retail.",
    seen = { "2026-12-25" },
    example = [[ACCESS_VIOLATION - The instruction at "0x000001d3050b2aa8" referenced memory at "0x000001d3050b2aa8".
The memory could not be "executed".]],
    source = "_forever_/Errors/2026-12-25_16.26.43_Crash_36840.txt, _retail_/Errors/2026-12-25_16.45.19_Crash_33736.txt; found by the session \"WoW crash addon investigation\"",
  },
  {
    id = "themeart-test-party-updateart-taint",
    status = "fixed",
    title = "The theme art test called the game's party redraw and set its bars' values from our code: the game's health checks errored",
    match = { all = { "attempt to compare local", "a secret number value, while execution tainted by 'CinematicDev'" },
      any = { "PartyMemberFrame.lua:774", "UnitFrame.lua:814" } },
    why = {
      call = "frame:UpdateArt() on PartyFrame.MemberFrame1-4, and SetMinMaxValues / SetValue on their health and power bars",
      caller = "Dev/ThemeArtTest.lua step party, /cine debug themeart 7",
      path = "UpdateArt -> UnitFrame_SetUnit -> UnitFrameHealthBar_Update, run from our code: it compares secret health (UnitFrame.lua:814), and leaves the frame's max health tainted, so the frame's own OnUpdate errors after (PartyMemberFrame.lua:774, x12). SetValue runs the bar's own text update from our code (TextStatusBar.lua:110, x9)",
      rule = "a unit frame's own update called from addon code runs tainted; its compares on secret health error",
      pattern = "a test calling a game unit frame's own method, or setting its bars' values, to stand in for an event",
    },
    dont = "Never call a game unit frame's own update or set its bars' values: make only the change to the look the test is about (SetAtlas, SetPoint).",
    check = { pattern = [[:UpdateArt\(]] },
    fix = "2026-12-25: the step makes only the redraw's two changes to the look (the health art's atlas, the power bar's place)",
    seen = { "2026-12-25" },
    example = [[...Ons/Blizzard_UnitFrame/Mainline/PartyMemberFrame.lua:774: attempt to compare local 'unitHPMax' (a secret number value, while execution tainted by 'CinematicDev')]],
    source = "test queue qaa03, /cine debug themeart 7, Forever, 2026-12-25 23:30:54",
  },
  {
    id = "themegameart-missing-piece",
    status = "fixed",
    title = "Hearthside's wood sign was drawn without asking whether the client has it: the unit frames were left half dressed",
    match = { all = { "ThemeGameArt.lua", "attempt to index local 'piece' (a nil value)" } },
    why = {
      call = "ns.GameArt(\"sign\") gave nil in Dress",
      caller = "ns.DressGameArtSign, from DressTimber (Style/UnitStyle.lua)",
      path = "On a 1920x1200 screen the game uses its small art sheets, laid out their own way; the pieces' places were kept for the big ones, so the sign was turned down, and only the frame and thin pieces were asked for before drawing",
      rule = "forever.atlas.two-sheet-sizes",
      pattern = "a game art piece drawn without its own check, or by coordinates measured on one sheet",
    },
    dont = "Never keep a sheet's coordinates, nor draw a piece without ns.GameArt answering for that piece.",
    fix = "2026-12-26: places worked out inside the atlas's own box (ns.GameArt); no sign: the planks. Checked in Tools/offline/themegameart.lua (both sheet sizes, and the sign missing)",
    seen = { "2026-12-26" },
    example = [[Interface/AddOns/CinematicDev/Style/ThemeGameArt.lua:92: attempt to index local 'piece' (a nil value)]],
    source = "test queue q6ce0, /cine debug themeart 7, Forever, 2026-12-26 09:14:19",
  },
  {
    id = "overviewpage-half-saved",
    status = "fixed",
    title = "A /reload landed between two saves: OverviewPage.lua read UI/InterfaceDemos.lua's table before that file was in the .toc",
    match = { all = { "OverviewPage.lua:180", "bad argument #1 to 'pairs'" } },
    why = {
      call = "pairs(ns.INTERFACE_DEMOS), nil",
      caller = "OverviewPage.lua's main chunk, at load",
      path = "OverviewPage.lua saved 15:37 with the new read, InterfaceDemos.lua and the .toc lines 15:38, the game's /reload 15:38:35 in between -> the file stopped partway -> ns.AreaChoice never made -> Options.lua:1454 called nil for each area page. Gone at the next /reload (15:39:24)",
      rule = "several sessions edit the checkout the game loads from: every save can be the one a /reload takes",
      pattern = "a file saved with a read of a new file's table before the new file and its .toc line are saved",
    },
    dont = "Save a new file and its .toc lines first, the code that reads it last.",
    fix = "2026-12-26: nothing to change, both .toc files list InterfaceDemos.lua ahead of OverviewPage.lua; both load whole offline on both clients",
    seen = { "2026-12-26" },
    example = [[Interface/AddOns/CinematicDev/UI/OverviewPage.lua:180: bad argument #1 to 'pairs' (table expected, got nil)
Interface/AddOns/CinematicDev/Options.lua:1454: attempt to call a nil value]],
    source = "test queue q5469, Forever, 2026-12-26 15:38:35",
  },
  {
    id = "themestwopanels-half-saved",
    status = "fixed",
    title = "A /reload right after a new file was made: ThemesTwoHonor.lua read ns.ThemesTwoPanels, not loaded (Themes 2.0, dev copy)",
    match = { all = { "ThemesTwoHonor.lua", "attempt to index field 'ThemesTwoPanels'" } },
    why = {
      call = "ns.ThemesTwoPanels.Wear(wearing), nil",
      caller = "BarLater in Dev/ThemesTwoHonor.lua, from Wear as the Themes 2.0 page dresses the frames",
      path = "Dev/ThemesTwoPanels.lua made at 19:14:55, the game's /reload at 19:15:23, the game running since 17:30: the new file wasn't loaded, the code that reads it was",
      rule = "several sessions edit the checkout the game loads from; a file made while the game runs can be missing at the next /reload (a restart is the safe way)",
      pattern = "a file saved with a read of a new file's table before the game has the new file",
    },
    dont = "Don't guard the read with an 'if': the file is always there in a whole copy.",
    fix = "2026-12-26: nothing to change, CinematicDev.toc lists ThemesTwoPanels.lua ahead of ThemesTwoHonor.lua; themestwo.lua passes offline. Seen again after a restart: open it again",
    seen = { "2026-12-26" },
    example = [[Interface/AddOns/CinematicDev/Dev/ThemesTwoHonor.lua:772: attempt to index field 'ThemesTwoPanels' (a nil value)]],
    source = "test queue qfdda, Forever, 2026-12-26 19:15:23",
  },
  {
    id = "rangehint-test-texture-effectivealpha",
    status = "fixed",
    title = "Range Vision's test asked a texture for GetEffectiveAlpha, which only frames have (dev copy)",
    match = { all = { "RangeHintTest.lua", "GetEffectiveAlpha" } },
    why = {
      call = "shape:GetEffectiveAlpha(), nil on a texture",
      caller = "the ticker in step twoicons, Dev/RangeHintTest.lua",
      path = "the target dropped -> the ticker read the fading icon's texture every 0.02 s -> 42 errors till it was cancelled",
      rule = "a texture has GetAlpha and IsVisible, no GetEffectiveAlpha: ask the frame it's on",
      pattern = "GetEffectiveAlpha on a texture or a text",
    },
    dont = "Don't pcall it: read the holder frame's.",
    fix = "2026-12-28: the test reads RangeHintParts.holder's",
    seen = { "2026-12-28" },
    example = [[Interface/AddOns/CinematicDev/Dev/RangeHintTest.lua:5844: attempt to call a nil value
[C]: in function 'GetEffectiveAlpha']],
    source = "test queue q65c2, Forever, 2026-12-28 10:35:21",
  },
  {
    id = "name-settings-written-in-fight",
    status = "fixed",
    title = "Retail: the Options search box or Nameplates page opened in a fight in CineMode, a row of blocked actions (Core.lua, the page's Sync)",
    match = { all = { "[C]: ?", "in function 'SetCVar'", "CvarUtil.lua]:13" }, none = { "InputDeviceInterfaceStyle", "QuestGlow.lua" } },
    why = {
      call = "SetCVar on a UnitName* setting in a fight: the write takes, and the game blocks a row of its own calls inside it, named after us (UNKNOWN())",
      caller = "Park and Unpark in Core.lua (the game's Nameplates page or search open: yours in place, then ours again)",
      path = "CineMode on, in a fight, a click into the Options search box -> Sync -> each held name setting written, again as it closes -> 45 blocked in 4 s",
      rule = "retail.cvar.unitname-fight-blocked: on Retail these aren't flagged secure, yet each write in a fight sets off blocked actions",
      pattern = "taking the game's secure flag (FightStops) as the whole answer to whether a setting can be written in a fight",
    },
    dont = "Don't write a UnitName* setting in a fight on Retail: ask ns.CVarFightWaits, and do it at PLAYER_REGEN_ENABLED. (ns.CVarFightStops only says whether the write takes: for a logout's give-back.)",
    fix = "2026-12-29: Sync and WriteBackCine ask ns.CVarFightWaits, the names go back once the fight is over. Tools/offline/panelresetmatrix.lua retail (41 such writes before, 0 after)",
    engine = { "retail.cvar.unitname-fight-blocked", "forever.cvar.secure-flag" },
    seen = { "2026-12-29" },
    example = [[blocked: CinematicDev: UNKNOWN() (in combat)
      [C]: ?
      [C]: ?
      [C]: ?
      [C]: in function 'SetCVar'
      [Blizzard_SharedXMLBase/CvarUtil.lua]:13: in function <Blizzard_SharedXMLBase/CvarUtil.lua:9>]],
    source = "the user, Retail, 2026-12-29 13:26:10; in v2.1.77 since abee065c (the search), the page's own since 2026-12-12",
  },
  {
    id = "kept-answer-time-unset-no-frames",
    status = "fixed",
    title = "Every frame page off: an error a few seconds after login, and CineMode stops (Frames.lua, LookEntries)",
    match = { all = { "Frames.lua", "field 'lookListAt' (a nil value)" } },
    why = {
      call = "now - tickTables.lookListAt, lookListAt nil: the list was never made",
      caller = "tickTables.LookEntries (Frames.lua), from ns.CalmLook before a frames pass, out of fights",
      path = "every frame page off -> no frame ever held, so ns.managedVersion never set -> the kept list's version, unset too, equals it -> the list taken as kept -> its time read -> 5 errors in 3 s, the safety stop",
      rule = "nil == nil is true in Lua: two versions that were never set look like the same version",
      pattern = "a kept answer's check, kept.version == version and now - kept.at < n, with no start value for kept.at",
    },
    dont = "Give a kept answer's time a start value (-math.huge), or ask that it's there first; never take equal versions as proof it was made.",
    fix = "2027-01-02, 408a8621: lookListAt asked first. Tools/offline/everythingoff.lua plays with every frame page off; calmlookmatrix.lua has a no-frames case",
    seen = { "2027-01-02" },
    example = [[Interface/AddOns/Cinematic/Frames.lua:18129: attempt to perform arithmetic on field 'lookListAt' (a nil value)
[Cinematic/Frames.lua]:18129: in function <Cinematic/Frames.lua:18127>
[Cinematic/Frames.lua]:18153: in function 'FightLook'
[Cinematic/Frames.lua]:18229: in function <Cinematic/Frames.lua:18228>]],
    source = "a player, Retail, v2.1.85 (GitHub issue 10, B355); since v2.1.81 (28dc116c)",
  },
}
