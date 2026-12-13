# Bug list

One row per bug. Started 2026-12-12 from the commit history, the 10 Discord threads saved in
Tools/discord-inbox that were read (2026-11-23 to 2026-12-05), Tools/errors/known.lua and Tools/checkups.md.
**Not in it yet:** the player cases behind the 164 `*-reply.md` drafts in the repo root, and anything only in Discord or CurseForge, so most of what new players reported.

Order: 1 crash, freeze, lost settings · 2 errors, blocked actions · 3 UI stuck hidden or up · 4 looks.
Players = how many reported it, as far as we know. No player names: this file is public with the repo.
State = open, or fixed with its commit ("uncommitted" while it has none) until a release has it.

Kept by /checkup, /release and /support through `python -I Tools/bugs.py` (its first lines list the commands), not by hand.

## Open

| # | P | State | Bug | Client | Players | What we know | Next |
|---|---|---|---|---|---|---|---|
| B1 | 1 | open | Opening the Minimap settings page with the gamepad UI on froze the game 14 to 19 s (first open) | Forever | 0 (our tests, 2026-12-10) | `script-limit-minimap-page`. 86 ms with the gamepad UI off; the cause is not known. An earlier 15 s settings freeze, reported by a player, was fixed in v2.1.36 | Find why that page only; Tools/tests/script-limit-minimap.md |
| B20 | 1 | fixed 4ff0d999 | Logging out with CineMode on left its nameplate settings in the game, so they stayed on after removing Cinematic | both | 0 (found in our code, 2026-12-12) | The held settings went back only at the next login. Fixed for every held setting: card Tools/audits/2026-12-12-logout-lets-go.md. Offline only; that a setting written at logout is saved is proven on Forever, not on retail | Ships with the next release; one logout on retail |
| B2 | 2 | fixed f32fd53e | Glow on quest objects: 36 blocked actions in a fight, gamepad UI on | Forever | 1 (2026-12-12, v2.1.54) | `softtarget-held-in-fight`. Fixed in the working tree: offline, and its settings in game out of a fight (q1fb5) | The next release |
| B3 | 2 | fixed f32fd53e | Gamepad UI on: Hide object icons hid nothing, and the player's own soft targeting settings were lost | Forever | 0 (the offline gamepad mode, 2026-12-12) | `gamepad-laid-setting-yours-lost`. Fixed in the working tree, checked in game (q1fb5) | The next release |
| B4 | 2 | open | Action bars' own calls blocked as ours in a fight, until a /reload | Forever | 0 (the dev copy, 2026-11-24) | `bar-calls-blocked-tainted`. Cause not known; the dev copy logs the next one | Look for it in players' /cine log |
| B21 | 2 | fixed 23dad23f | Logging out in the middle of a Shoulder Cam calibration left chat bubbles, Keep Character Centered and the motion sickness option as the run had them | both | 0 (found in our code, 2026-12-12) | Put back only at the next login. Card Tools/audits/2026-12-12-cvar-put-back.md; 3ea5a3b7 keeps one refused setting from losing the rest. Offline only | Ships with the next release |
| B41 | 2 | fixed 51d61153 | The first fall damage after a /reload (or a login) doesn't bring your health up | Forever; retail where health is secret | 1 (2026-12-13, the author, dev) | Frames.lua vitalsWatcher: the first UNIT_HEALTH after a load counted as a max health change, so a fall's was passed over. Since v2.1.52 (492e605c) | Confirmed in game (hrtest 12 13, q21a5). Commit |
| B42 | 2 | fixed d4883ca3 | Unticking a Follow HUD box (Frames follow you, or a frame's) while standing still: the frames stay slid over up to a second, or till you move the camera | both | 0 | Run q8ceb 2026-12-13. The tick didn't wake the resting Shoulder Cam driver, and a rest timer the game runs early was dropped, so no look came (seen in q34a1) | Fixed and confirmed in game (q34a1), uncommitted |
| B46 | 2 | fixed 893bec7a | In CineMode the game's nameplate keys could only say Turned Off, and left your nameplates setting as it was | Forever | 1 (2026-12-13, the author, v2.1.55) | CineMode puts the game's plates back on a frame after a key turns them off, so each press found them on (Core.lua, since v2.1.55) | - |
| B23 | 3 | fixed 735f9a88 | Frames faded up to 1.5 seconds before the stay time you set, after your mouse left them | both | 0 (our tests, 2026-12-12) | The time counted from the last check with the mouse on the frame (Frames.lua). Times seen in game on retail (q6ba2), not on Forever. Cards Tools/audits/2026-12-12-hover-leave-all-up.md | Ships with the next release |
| B26 | 3 | fixed 7f3d3b93 | A raid-style party or raid frame CineMode hides shows for a moment (0.15 s to a few seconds) while you're out of a fight, when that member starts or ends one | both | 1 (2026-12-12, v2.1.55 or so) | Proven in game (qbe9b, retail): the game sets the frame's alpha back around a member's fight (CompactUnitFrame.lua:1518); ours waits for the next whole frames pass (Frames.lua ns.FramesWatch drops ownAlpha frames), 0.13-0.23 s in a fight, up to 4.2 s out of one | Send party-frame-flash-reply.md once it's released |
| B27 | 3 | fixed 0652bc55 | Switching to Blank Slate from a profile that fades left the chat's button strip and the personal resource display's power and class bars hidden until a /reload | both | 0 (our tests, 2026-12-12) | The frames' pass rests with nothing fading, and only it put those back; since v2.1.40. Card Tools/audits/2026-12-12-frames-rest-let-go.md. Offline only | Ships with the next release |
| B28 | 3 | fixed b234bbcc | A look switched off (Personal Resource, unit frames, quest tracker) left its shine, its lines or a darker yellow on the bars and section headers until a /reload | both | 0 (our tests, 2026-12-12) | Those textures are the bar's own, not the skin's (Style/PersonalStyle.lua, UnitStyle.lua UndressSkin, QuestTrackerStyle.lua). Offline only. Card Tools/audits/2026-12-12-style-off-leftovers.md | Ships with the next release |
| B29 | 3 | fixed 932d8a3c | In CineMode, Duel Vision never found a duel near you with Emote Vision off | both | 0 (found in our code, 2026-12-12) | It needs both players' nameplates and only kept them on if something else had, since 2026-11-17. Card Tools/audits/2026-12-12-duel-plates-hold.md | Ships with the next release |
| B34 | 3 | open | With BlizzThreatPlates-Forever, the name of each player's target stays above their head in CineMode while their nameplate is hidden | Forever | 1 (2026-12-12, v2.1.55), who confirmed the cause: the names went with its option off | From both addons' code (1.4.17.7), not seen in game: its Target of Target text, on by default for enemies and friendly players, sits on a frame of its own on the plate (plate.btpTargetNameFront, TargetNames.lua:219), beside plate.UnitFrame, the only frame ns.SetPlateAlpha (Effects.lua) fades without a Support file. Support/ThreatPlates.lua is for TidyPlates_ThreatPlates. Its quest icon, threat numbers and replacement bars (Gradient, Jundies and ATD styles) are on the plate the same way, so likely stay up too | A small Support file fading plate.btpTargetNameFront with ns.SetPlateFrameAlpha. It is made the first time a unit on that plate has a target, so after our fade: cover that, and test it. The other parts need /addon-support |
| B35 | 3 | fixed 2dc6692b | Player Frame snaps off instead of fading when health reaches its Keep up share out of fights | Forever (secret health); retail wherever health is secret | 1 (2026-12-13, version ?) | Secret health: the game's curve sets the alpha and it is a step (UI/PersonalResources.lua CurveAt, range 0), no fade time. Fade to gives it a slope, but only for a share under 99%: FadeRange returns nil for < 100% (the Calm Timer column's default), so there Fade to does nothing. From the code, not run in game | Done with a hidden status bar's clamp (ns.BeginSecretEase), confirmed in game (hrtest, 5 runs). Commit; the player to confirm |
| B36 | 3 | open | With Leatrix Plus's Enhance XP bar on, the XP and reputation bars don't fade, and no row turns its bar on or off | Forever (client not said; seen on Forever here, 1.60.42) | 1 (2026-12-13, v2.1.55) | Support/LeatrixPlus.lua has nothing for its XP bar: the option came with Leatrix Plus 1.60.41-forever (2026-12-09), after our support (2026-11-12). It's an unnamed frame on UIParent, found by its rows' parts; stays at 1.00 in CineMode (q0d82) | Put its bar on a row, rerun /cine debug leatrix |
| B37 | 3 | open | Minimap buttons Leatrix Plus makes for other addons don't hide well | Forever (likely, not said) | 1 (2026-12-13, v2.1.55) | Not known. They are LibDBIcon10_LeaPlusCustomIcon_<button>, which the Addon buttons row takes (Frames.lua IsAddonMapButton, TameIconFade); both hid them on 1.60.42 (q0d82). Not tested: beside a map that hides in CineMode. Seen: in its button bag they stand at full while the bag still fades in | Rerun with the Minimap row hidden; the player's /cine log |
| B38 | 3 | open | A player can't remove "my character nameplate" from the screen since the last version | not known | 1 (2026-12-13, version not given) | Not known what they see: their name over their head or the personal resource display. Offline, both are handled the same in v2.1.53, v2.1.54 and v2.1.55. Comment may be cut off | Their /cine log and which of the two it is |
| B39 | 3 | fixed 92d72260 | With Leatrix Plus's square minimap, the blue quest area outline can stay on screen while the map is faded | Forever | 0 (the user's screenshot, 2026-12-13, not confirmed to be this) | Its post-hook on Minimap:SetMaskTexture puts its square mask back over our blank one (UI/NodeSweep.lua:989), proven offline: Tools/offline/leatrixmask.lua | Ships with the next release; see it in game with Leatrix Plus on |
| B43 | 3 | fixed 5d1a8b25 | The welcome window's Cinematic layout switch turned Auto-hide UI on (its switch still drawn off) and unticked Exit CineMode's dungeons, raids, PvP and groups | both | 1 (2026-12-13, the author) | Since the layout started writing a UI Auto Fade choice (2026-12-09): the choice put its whole group back to its defaults. Card Tools/audits/2026-12-13-welcome-layout-autohide.md | Ships with the next release |
| B44 | 3 | open | EnhanceQoL's own chat window stays up in CineMode, and loading EQOLChatLinkReceiver on Find frames is refused with a message naming the Chat menu button row, which can't hide it | not known (the window is in EnhanceQoL's retail, Forever and BCC betas) | 1 (2026-12-13, version not given) | No support for it: the optional chat window came with EnhanceQoL 13.30.0-beta5 (2026-12-11, its changelog). 13.29.0-forever has no EQOLChatLinkReceiver. The refusal (FrameGuess.lua AdoptFoundFrame, Frames.lua HeldBuiltIn/HeldRowMessage) means the game's chat menu button sits inside that frame. Its code not read: the repository isn't public, the beta not installed here | Install the 13.30.0 beta, then /addon-support: its windows on the Chat window row (as Support/Chattynator.lua) |
| B47 | 3 | fixed 07c846a1 | Chat Cam turns round and round looking for an NPC it can't see, and can stay zoomed in with no one talking | both | 0 | Camera/ChatCam.lua looked again after every turn; now one turn per speaker | Ships with the next release |
| B48 | 3 | fixed 3183d190 | A camera waiting for a set moment (standing still, the Calm Timer's end) now and then doesn't start till something else happens | both | 0 | The game can answer a timer a hair early; that answer was dropped and no other was asked | Ships with the next release |
| B49 | 3 | fixed 51ac8120 | The Personal Resource Display's power bars fade out and back as a fight starts or ends while your power is under their Keep up share | Forever | 0 | Frames.lua personalPower.Levels took the game's curve only once their own fade had ended at 0. Found reading the code, checkup 2026-12-13 | Ships with the next release |
| B52 | 3 | fixed 4ef05204 | With the settings open, a link, favorite or search result to a page opens its icon's first tab instead | both | 0 (our sweep, 2026-12-13) | Since v2.1.52; card Tools/audits/2026-12-13-page-by-name.md | Ships with the next release |
| B53 | 3 | fixed 547c4276 | Skyriding Cam's page shows every tab's slider names on top of each other | retail | 0 (our sweep, 2026-12-13) | In v2.1.46 to v2.1.55; card Tools/audits/2026-12-13-skyride-tab-names.md | Ships with the next release |
| B5 | 4 | fixed e4c42c4a | Unit frames with a portrait shape: the name and bars up to 16 too low beside the portrait, a dark box showing under it | Forever | 1 (2026-11-23, v2.1.27); still in v2.1.55 | A bar height the game keeps secret counted as 0 (Style/UnitStyle.lua FitBars). Fixed 2026-12-12, in the next release: card Tools/audits/2026-12-12-unit-rows-secret-height.md | Run qa444 passed; ships with the next release; reply: unit-frame-bars-low-reply.md |
| B6 | 4 | open | Suspected, same kind of read: a slab theme's (Slate, Obsidian, Carbon) name drops out of the health bar when its height is secret | ? | 0 | Style/UnitStyle.lua SlabOn says no for a height it can't read. From the code only | Check with the next unit frame work |
| B7 | 4 | fixed bafd7f55 | The Why window says Personal resource bar (and retail's Cine Mana Bar) is NOT ON SCREEN while it shows | both | 1 (in the 2026-11-25 picture, not what they reported) | Those rows' frames are stand-ins with no size. Fixed 2026-12-12, in the next release: card Tools/audits/2026-12-12-why-power-bar.md | Run qa444 passed; ships with the next release |
| B22 | 4 | fixed 9f55c167 | A shared profile edited by hand, with a broken reach or stay time in a Hover Group, gave an error each time the mouse was on that group | both | 0 (the checkup, 2026-12-12) | ns.ProfileTableShaped (Profiles/Profiles.lua) didn't check the two numbers. Card Tools/audits/2026-12-12-import-group-numbers.md | Ships with the next release |
| B24 | 4 | fixed 79d61293 | With the Nameplates page off, names ticked on the Names page never showed | both | 1 (the user, 2026-12-12) | The Nameplates page's pass drew them. Card Tools/audits/2026-12-12-names-without-nameplates.md; players set up that way keep it as it was until they turn the Names page on or press Show | Ships with the next release |
| B30 | 4 | fixed 1ac56ed3 | Clicking Turn on Personal Resource Display in a fight gave a blocked action | both | 0 (found in our code, 2026-12-12) | The off card's button wrote nameplateShowSelf with no look for a fight (Options.lua). Tools/offline/offcardfight.lua | Ships with the next release |
| B31 | 4 | fixed 84f568f3 | Searching the settings found two pages each named Letterbox, Weather and Tint | both | 0 (our tests, 2026-12-12) | The Style pages had the features' names | Ships with the next release |
| B40 | 4 | open | Leatrix Plus's minimap header stays up as an empty strip in its Glass theme | Forever | 0 (our test, 2026-12-13) | IsHeaderBar (Support/LeatrixPlus.lua) asks for a background texture its Glass theme doesn't have | Tell the header by its edge and height |
| B45 | 4 | open | Messages send players to 'the HUD page', but no icon in the menu has that name: the row is on its own page (Chat, Unit Frames, Action Bars...) | both | 1 (2026-12-13, version not given) | Frames.lua HeldRowMessage (2149-2150) and TellFollowedRow (18043); the HUD page's sections have been icons of their own since 2026-11-16 (Options.lua HUD_ICONS). Same words in some Support notes (CooldownManagerCentered, EllesmereUI) | Name the row's own page in the message |
| B50 | 4 | fixed 92d72260 | An addon that changes the minimap's shape while CineMode hides it leaves the minimap blank once it's back | retail | 0 | UI/NodeSweep.lua's mask hook blanked it, and nothing on retail puts a mask back. Found by the B39 card's matrix, never seen in game | Ships with the next release |
| B8 | - | open | The flight time and well rested bars sometimes show, sometimes don't | ? | 1 (2026-11-27) | Probably as designed: progress-bars-reply.md (2026-11-28) says when each shows. Not known if it was posted or if it helped | Check the thread |
| B9 | - | open | PRD set to hide when full but stays up | Forever | 1 (2026-11-25, v2.1.34) | Not a bug: the Personal health bar's Show in row has Open world ticked (so do Cities, Grouped, Instances), which shows it whatever its health; their own Why window says so. The line they quoted is listed under "Not showing it now" | Reply: prd-hide-when-full-reply.md |

## Fix shipped, not confirmed by the player in the saved threads

| # | Bug | Client | Reported | Fixed in |
|---|---|---|---|---|
| B10 | "Addon crashes" on closing the settings or the minimap button's menu (SetPreferredGamepadInteractTarget forbidden), gamepad UI | Forever | 2026-11-30, again 2026-12-05 on v2.1.41 | v2.1.42, popups v2.1.43 |
| B11 | Player or NPC names under enemy nameplates | Forever | 2026-11-28 | v2.1.39 |
| B12 | Chat comes up for messages in another tab | Forever | 2026-11-23 | v2.1.28 |
| B13 | Gamepad XIV: two hotbars and chats at once; settings froze about 15 s | Forever | 2026-11-25 and 26 | v2.1.36 |
| B14 | A new area's name in big plain white text | ? | 2026-11-25 | v2.1.35 (likely: the New zone card's look, 9200ce00) |

## Suspected, seen only by us

From the checkups; none has a player report tied to it here.

- B15: A Debuff Padding change makes a new measuring nameplate each time and never frees it (8f59f2a2).
- B16: A setting another addon keeps writing has no limit on our writing it back (Core.lua WriteBackCine).
- B17: ActionBar Auras: its squares may flash faintly as one of several hidden bars returns.
- B18: Dungeon enemy nameplates (new in v2.1.55): not checked in a raid, in a fight or on retail.
- B19: Loot rolls: not checked with a real roll or in a group.
- B25: With Nameplates on, turning the Names page off doesn't take names off the plates (Effects.lua NameKeptHere never asks handleNames)
- B32: Range Vision stays quiet for a target if the game's first range answer is none, until something else makes it check
- B33: Range Vision's Camera breathes: the camera stays a little further out after a /reload while the target is out of range
- B51: With an extra action button up in a fight, the cast bar and cooldowns can drop onto the action bars till the fight ends (Cinematic layout)

## Closed

Newest first: confirmed gone, shipped with no player waiting, or not a bug.

| # | Bug | Client | Why | Date |
|---|---|---|---|---|

## Where bugs have clustered

Player-facing commits that read like fixes, sorted by words in their subjects: 678 since 2026-10-06. It's a
rough count: some are improvements, and one commit can count in two areas.

| Area | All | Since 2026-11-28 |
|---|---|---|
| Nameplates | 115 | 47 |
| Cameras other than Shoulder Cam | 88 | 31 |
| Minimap | 54 | 21 |
| Unit, party and raid frames | 54 | 11 |
| Cards | 52 | 34 |
| Chat | 51 | 9 |
| Settings window | 48 | 27 |
| Shoulder Cam | 44 | 27 |
| Profiles and saved settings | 41 | 14 |
| Other addons | 35 | 10 |
