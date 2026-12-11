# totalRP3

Version read: 3.5.7 (_forever_; its toc also lists retail), 2026-12-10 (code read; proven on Forever by runs qfcfe, q3dce, q291c)

Proven in game (Forever, 3.5.7):
- The ready recipe works: toolbar up by itself, the target bar after you
  target yourself (qfcfe, q3dce, q291c).
- trp3Toolbar and trp3TargetBar rows hide, stay hidden and come back; 19
  frames on screen covered (qfcfe). Its glance bar hides with the target bar
  (it's parented to it): q291c, 0 TRP3 frames drawn over the bar's spot.
- What the kit sees differ with it loaded, declared in Support/TotalRP3.lua:
  its post-hook on SetItemRef, and the game's target frame up (the recipe's
  target).
- Its register in a crowd: 0 of 25 friendly players in Stormwind known; your
  own id ("Name" with no realm on Forever) not known either (q3dce). A real
  yes not seen yet.

## What it is
Roleplay profiles: your character's roleplay name, look and story, shared with other players who run it (or another roleplay addon).
- Its toolbar `TRP3_ToolbarFrame`: buttons for your in/out of character status, profile and more; a plain frame on UIParent (Modules/Toolbar/ToolbarFrame.xml:9).
- Its target bar `TRP3_TargetFrame`: a strip of buttons over your target when it's a roleplayer or you (Modules/TargetFrame/TargetFrame.lua:12). Its "at first glance" slots `TRP3_GlanceBar` sit on it (its parent by default, Modules/Register/Main/RegisterGlance.lua:855, :882).
- Its nameplate module: on friendly players' plates, their roleplay name, title and an [OOC] mark (red text, or a red dot `Interface\COMMON\Indicator-Red`) in front of the name for players out of character (Modules/NamePlates/NamePlatesShared.lua:34-53).
- Its roleplay tooltip on players (`TRP3_CharacterTooltip`), its main window, a minimap button (LibDBIcon), a world map button.

## How a player starts it
- Nothing to set up: a profile for your character is there from the first login. `/trp3` (Core/Slash.lua:35), the minimap button or the toolbar open its main window.

## What each part needs before it shows
- Toolbar: its Visibility option, Always show by default (Modules/Toolbar/Toolbar.lua:183); hidden in pet battles (a `[petbattle]` state driver, ToolbarFrame.lua:14).
- Target bar: a target that's you or a roleplayer it knows, and its `target_use` option (1 = always, by default) (TargetFrame.lua:253, :359).
- A player counted as a roleplayer (by Cinematic's TRP3 players row, as by its own plates): its register knows them (`TRP3_API.register.isUnitIDKnown`) and their profile isn't its default one (`TRP3_API.profile.isDefaultProfile`: an id ending "*") (NamePlatesCore.lua:194-196).
- It learns who's a roleplayer by asking each player as their nameplate comes (NAME_PLATE_UNIT_ADDED, NamePlatesCore.lua:454 -> RequestUnitProfile :617; no alpha or shown check): strangers only under ~35 yd (closer = sooner, 0.4 s per yd), friends, group and guild after 3 s at any range (NamePlatesRequestQueue.lua:73-87, :176); only with its active query option on (on by default).

## Set up for a test
- by code: its toolbar's Visibility to Always show (`TRP3_API.configuration.setValue(TRP3_ToolbarConfigKeys.Visibility, TRP3_ToolbarVisibilityOption.AlwaysShow)`), put back after (Dev/TotalRP3SupportTest.lua).
- by hand: target yourself (F1) for its target bar.
- out of reach: another player's profile (the TRP3 players row's test makes a nearby friendly player a stand-in roleplayer by GUID, `ns.trp3PlayerStandIn`).
- `TRP3_API.RegisterCallback(TRP3_Addon, "REGISTER_DATA_UPDATED", fn)`: its register got new data (Core/Events.lua:117, Core/Player.lua:431).

## Surprises
- It keeps a plate name's color, alpha too, and puts it back as its plate data changes: handled in Plates/PlateParts.lua (`TRP3_originalColor`).
- Frame names start with `TRP3_`, not its folder name (Tools/addon-check.py's EXTRA_PREFIXES).
