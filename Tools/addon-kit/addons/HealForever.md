# HealForever

Version read: 1.0.28 (_forever_ only, toc 16001), 2026-12-23. Latest NOT confirmed: its toc names github.com/powhitehorn/WoWAddons, which GitHub answers 404 for (private or gone); a CurseForge/Wago search found no page under this exact name. Code read only; nothing here is proven by a run yet.

## What it is
Party and raid frames for healing on WoW Forever, built from ForeverUI's frame engine (the same source as ForeverUI's "Party & Raid Frames" and TankForever). Click-cast any spell on any frame, incoming heals, HoTs, dispels. It steps aside entirely (prints once, builds nothing) when ForeverUI, ForeverUIApp or ForeverUICore is loaded (Standalone.lua ForeverUIPresent).

## Frames (all by name; Layout.lua unless noted; `<role>` is `healer` for this build)
- `HealForeverAnchor<role>`: the movable holder on UIParent, parent of every header below. Dark "Drag to move" backing only while unlocked (Layout.lua:760-783).
- `HealForeverPartyHeader<role>`: secure group header for the party (child buttons `<header>UnitButton1..`, template HealForeverUnitButtonTemplate; Frames.lua:1158). Layout.lua:1258.
- `HealForeverRaidGroup<role><1-8>`: one header per raid group (Layout.lua:1267).
- `HealForeverPartyPets<role>`: pet header (Layout.lua:1275); pet buttons unnamed.
- `HealForeverChrome<role>`: border shell on UIParent (Layout.lua:236), EnableMouse(false), draws, no clicks.
- `HealForeverMoveHandle<role>`: only for moving it.
- `HealForeverFocusAnchor` / `HealForeverFocusHeader` / `HealForeverFocusUnit` / `HealForeverFocusClear`: focus group (Focus.lua).
- `HealForeverPanelAnchor<n>` / `HealForeverPanelHeader<n>` / `HealForeverPanel<n>Unit<i>`: extra panels (tanks, healers, a group, a class, names, targets), off until added (Panels.lua).
- `HealForeverBuffWatchAnchor`, `HealForeverBuffWatch<i>`: buff buttons, off by default (`showBuffWatch = false`, BuffWatch.lua:22).
- `HealForeverLooseList`, `HealForeverLooseSlot<i>`: "loose players" list; a visibility driver `[combat] show; hide` (Loose.lua:70).
- `HealForeverTargetDebuffs` (Target.lua:238), `HealForeverAlert` (threat line, Threat.lua:57), `HealForeverOnYou` ("it's on you" alarm, OnYou.lua:115).
- Wheel buttons (Bindings.lua:483), `HealForeverMinimapButton` on Minimap (Minimap.lua:77).
- Windows: `HealForeverOptions`, `HealForeverKeyCapture`, `ForeverUIGridSize`, `ForeverUIOpenOverlay`.
- Unnamed on screen: HoT containers (GameHots.lua, game aura containers), Swiftmend dot (Swiftmend.lua), role/threat/range parts inside each button.

## How a player starts it
- Nothing: it boots at PLAYER_LOGIN once the character name is readable (Standalone.lua Boot). One chat line the first time (`metAuthor`).
- `/hf` or `/healforever` opens its settings (Standalone.lua:303-308; HandleSlash "" = bindings page, `layout`, `auras`, `grids heal|all|status`). Minimap button too.
- Solo shows your own frame; role grid state "always"/"group"/"off" per role (`ns.SetGridState`; `/hf grids heal`).

## Hides the game's frames
- `hideBlizzardParty` / `hideBlizzardRaid` default true (Frames.lua:177-178). It does NOT Hide() or re-parent: `Stash` sets alpha 0, turns the mouse off and unregisters events on `PartyFrame`, `CompactPartyFrame`, `PartyMemberFrame1-4` and `CompactRaidFrameContainer` (Layout.lua:1685, 1775-1803). A sweep every 0.1 s puts alpha back to 0 (`KeepStashedFaded`, Layout.lua:1651).
  - This is a fight with our fade: a Party/Raid frames row fade that sets those game frames' alpha is undone within 0.1 s (and any "fade in" of them is cancelled). Same shape as Frames Forever's pet frame (see Support/FramesForever.lua: FollowOwnAlpha).
- Turning the option off needs a /reload. With the controller on and raid-style party frames in Edit Mode, the party frames stay (PadNeedsBlizzardParty).

## Fade and mouse
- No SetAlpha hook on the game; its own range fade (`rangeAlpha` 0.4, `fadeRange`) and `healthAlpha` go on each button's health bar, border and power parts (Frames.lua:303-313), never on a header or the anchor: our fade on the anchor / headers multiplies, nothing fights it. (Code read; not proven by a value.)
- Buttons are secure and keep the mouse while faded.
- Loose slot: a hidden-by-driver secure button with a mouse-motion-only face (Loose.lua:197-201); chrome and some option parts EnableMouse(false): none are hover targets of ours.

## Set up for a test
- Settings table: `HealForeverDB.characters["<Name> - <Realm>"]` (the key may carry a suffix: `FUI.UniqueCharacterKey`; the live one is what `/hf` edits), private `ns` is out of reach. Value changes by code don't apply live (APPLY handlers sit in the private `ns.SETTING_APPLY`): use the real setting then `/reload`.
- Solo: the healer grid shows you at login; `soloAllGrids`/GridState "always" is the default for the locked role.
- Raid, raid pets, focus group, panels, Loose list (needs a fight) need real people or a fight: out of reach by code.
- Surprise: with ForeverUI loaded it builds nothing: a test in "solo" mode with only HealForever is fine.

## Proven (run qe845, forever, 2026-12-23, v1.0.28)
- Addon kit: 669 probes, 0 FAIL. Only its Conflicts row, the Heal Vision stand-aside, and PartyFrame / CompactPartyFrame alpha 1 -> 0 differ (declared). CompactRaidFrameContainer reads alpha 0 with it and without it while solo (no raid), so not declared.
- Its rows (border, focus, buffs, loose list, target debuffs, party, raid players): 16 pass, 0 fail, 5 can't tell (the ones that need people or a fight).
- Ready recipe: sets itself up in about 13 s; a party is fine, a raid hides the party header.
- Not proven: a raid, raid pets, focus group, panels, the loose list, Heal Vision by value.
