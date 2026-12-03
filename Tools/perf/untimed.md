# Untimed entry points (Tools/perf/untimed.py)

Sites the game runs our code from: 3479. Timed / untimed by heat:

- hot: 644 timed, 57 untimed
- some: 457 timed, 17 untimed
- cold: 67 timed, 2237 untimed

| heat | state | site | what runs it | handler |
|---|---|---|---|---|
| hot | untimed | Camera/ShoulderCalibrate.lua:639 | host OnShow | `Refresh` |
| hot | untimed | Camera/ShoulderCam.lua:1276 | frame OnHide | `function(self)` |
| hot | untimed | Camera/ShoulderCam.lua:1567 | piece OnHide | `TipAway` |
| hot | untimed | Camera/ShoulderCam.lua:2763 | menu OnHide | `function()` |
| hot | untimed | Camera/ShoulderCam.lua:3489 | aim.offWaiter events: PLAYER_REGEN_ENABLED | `function(self)` |
| hot | untimed | Camera/ShoulderCam.lua:3981 | WorldFrame OnSizeChanged | `function()` |
| hot | untimed | Camera/ShoulderCam.lua:4608 | editMode OnShow | `Wake` |
| hot | untimed | Conflicts.lua:64 | frame OnShow | `function(self)` |
| hot | untimed | Conflicts.lua:543 | window OnHide | `function()` |
| hot | untimed | Diagnostics.lua:919 | scroll OnSizeChanged | `function(_, width) box:SetWidth(width) end` |
| hot | untimed | Options.lua:132 | watch events: MODIFIER_STATE_CHANGED | `function(_, _, key)` |
| hot | untimed | Options.lua:1804 | ns.pageRunWatch OnUpdate | `function(self)` |
| hot | untimed | Options.lua:2956 | foldWatch events: PLAYER_REGEN_ENABLED | `function(self)` |
| hot | untimed | Options.lua:4387 | optionWatch events: CVAR_UPDATE | `function(_, _, name)` |
| hot | untimed | Options.lua:9734 | watch events: MODIFIER_STATE_CHANGED | `function()` |
| hot | untimed | Options.lua:18066 | test OnUpdate | `function(self)` |
| hot | untimed | Options.lua:18636 | cvarWatch events: CVAR_UPDATE | `function(_, _, name)` |
| hot | untimed | Options.lua:21840 | openAfterFight events: PLAYER_REGEN_ENABLED | `function(self)` |
| hot | untimed | Options.lua:21847 | pickAfterFight events: PLAYER_REGEN_ENABLED | `function(self)` |
| hot | untimed | Options.lua:21867 | fightOpened events: PLAYER_REGEN_ENABLED | `function(self)` |
| hot | untimed | Profiler.lua:406 | watcher events: PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED | `function(_, event)` |
| hot | untimed | Profiles/Welcome.lua:1525 | row events: PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED | `function() C_Timer.After(0.1, Recheck) end` |
| hot | untimed | QoL/AddonListAll.lua:36 | list OnShow | `Shown` |
| hot | untimed | QoL/CenterPanels.lua:399 | frame OnHide | `Closed` |
| hot | untimed | QoL/CenterPanels.lua:671 | frame OnSizeChanged | `function()` |
| hot | untimed | QoL/IconBrowser.lua:431 | slider OnValueChanged | `function(_, value) ScrollTo(value) end` |
| hot | untimed | QoL/MarkerWheel.lua:591 | wheel OnShow | `function()` |
| hot | untimed | QoL/MenuWheel.lua:535 | wheel OnShow | `function()` |
| hot | untimed | QoL/MenuWheel.lua:545 | wheel OnHide | `function()` |
| hot | untimed | QoL/Reload.lua:293 | cover events: PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED | `function(self, event)` |
| hot | untimed | QoL/TalentCalc.lua:1162 | frame.talented OnShow | `function(self)` |
| hot | untimed | QoL/TalentCalc.lua:1294 | frame OnShow | `function()` |
| hot | untimed | QoL/TalentCalc.lua:1298 | frame OnHide | `function()` |
| hot | untimed | QoL/TalentCalc.lua:1304 | frame OnSizeChanged | `function()` |
| hot | untimed | QoL/TalentCalc.lua:1408 | frame OnHide | `RememberTalentsRect` |
| hot | untimed | QoL/TalentCalc.lua:1409 | frame OnShow | `function()` |
| hot | untimed | QoL/TalentLink.lua:217 | InspectPaperDollFrame OnShow | `function()` |
| hot | untimed | QoL/TalentLink.lua:271 | frame OnShow | `ShowBackButton` |
| hot | untimed | QoL/TalentLink.lua:272 | frame OnHide | `function()` |
| hot | untimed | Skin.lua:177 | frame OnShow | `Snap` |
| hot | untimed | Skin.lua:363 | frame OnShow | `Place` |
| hot | untimed | Skin.lua:420 | frame OnShow | `function() ns.ApplyMenuSkin() end` |
| hot | untimed | Skin.lua:713 | scroll OnShow | `function(self) FitBar(self) end` |
| hot | untimed | Style/CombatTextSpells.lua:439 | pop OnShow | `function() Focus(name) end` |
| hot | untimed | UI/ChatCopy.lua:278 | window OnShow | `function() PlayWindowSound("IG_CHARACTER_INFO_OPEN") end` |
| hot | untimed | UI/ChatCopy.lua:279 | window OnHide | `function() PlayWindowSound("IG_CHARACTER_INFO_CLOSE") end` |
| hot | untimed | UI/ChatCopy.lua:298 | scroll OnSizeChanged | `function(_, width) box:SetWidth(width) end` |
| hot | untimed | UI/Favorites.lua:411 | star OnShow | `PaintStar` |
| hot | untimed | UI/Favorites.lua:510 | self OnUpdate | `function()` |
| hot | untimed | UI/Find.lua:660 | bar OnValueChanged | `function(_, value)` |
| hot | untimed | UI/Find.lua:739 | window OnHide | `function() window.index = nil end` |
| hot | untimed | UI/FrameLinks.lua:657 | anchor OnHide | `function()` |
| hot | untimed | UI/HideUI.lua:49 | UIParent OnShow | `Restore` |
| hot | untimed | UI/WhyPanel.lua:1344 | window OnHide | `function() window:StopMovingOrSizing() end` |
| hot | untimed | Visions/CombatSoundRules.lua:397 | slider OnValueChanged | `function(_, value) onChange(value) end` |
| hot | untimed | Visions/EmoteVision.lua:1003 | button events: PLAYER_REGEN_DISABLED | `function(self)` |
| hot | untimed | Visions/EmoteVision.lua:3554 | f.bar OnValueChanged | `function(_, value)` |
| some | untimed | Atmosphere/Letterbox.lua:133 | EventRegistry "CinematicFrame.CinematicStarting" | `function()` |
| some | untimed | Atmosphere/TeleportVision.lua:465 | bar events: (events set elsewhere) | `UpdateCastBar` |
| some | untimed | Core.lua:6408 | events "EditMode.Enter" | `function()` |
| some | untimed | Core.lua:6413 | events "EditMode.Exit" | `function()` |
| some | untimed | FrameGuess.lua:879 | group OnPlay | `OnFadePlay` |
| some | untimed | Frames.lua:17793 | group OnPlay | `BarFade` |
| some | untimed | Skin.lua:269 | button OnDisable | `function() bg:SetAlpha(0.5) end` |
| some | untimed | Skin.lua:270 | button OnEnable | `function()` |
| some | untimed | Style/PersonalMana.lua:246 | EventRegistry "EditMode.Enter" | `PlaceCastBar` |
| some | untimed | Style/PersonalMana.lua:247 | EventRegistry "EditMode.Exit" | `function() C_Timer.After(0, PlaceCastBar) end` |
| some | untimed | Style/SelfTextStyle.lua:569 | frame events: (events set elsewhere) | `DrewFor` |
| some | untimed | Support/Spoken.lua:156 | Spoken event | `Relabel` |
| some | untimed | UI/Find.lua:710 | box OnArrowPressed | `function(_, key)` |
| some | untimed | Visions/DamageVision.lua:957 | anim OnFinished | `function()` |
| some | untimed | Visions/QuestGlow.lua:782 | watch events: (events set elsewhere) | `function(_, event, arg1, arg2)` |
| some | untimed | Visions/RollWindow.lua:650 | card.fadeOut OnFinished | `function(self)` |
| some | untimed | Visions/RollWindow.lua:1523 | window.fadeOut OnFinished | `function() Close() end` |
