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
| B42 | 2 | fixed d4883ca3 | Unticking a Follow HUD box (Frames follow you, or a frame's) while standing still: the frames stay slid over up to a second, or till you move the camera | both | 0 | Run q8ceb 2026-12-13. The tick didn't wake the resting Shoulder Cam driver, and a rest timer the game runs early was dropped, so no look came (seen in q34a1) | Fixed and confirmed in game (q34a1), uncommitted |
| B23 | 3 | fixed 735f9a88 | Frames faded up to 1.5 seconds before the stay time you set, after your mouse left them | both | 0 (our tests, 2026-12-12) | The time counted from the last check with the mouse on the frame (Frames.lua). Times seen in game on retail (q6ba2), not on Forever. Cards Tools/audits/2026-12-12-hover-leave-all-up.md | Ships with the next release |
| B26 | 3 | fixed 7f3d3b93 | A raid-style party or raid frame CineMode hides shows for a moment (0.15 s to a few seconds) while you're out of a fight, when that member starts or ends one | both | 1 (2026-12-12, v2.1.55 or so) | Proven in game (qbe9b, retail): the game sets the frame's alpha back around a member's fight (CompactUnitFrame.lua:1518); ours waits for the next whole frames pass (Frames.lua ns.FramesWatch drops ownAlpha frames), 0.13-0.23 s in a fight, up to 4.2 s out of one | Send party-frame-flash-reply.md once it's released |
| B27 | 3 | fixed 0652bc55 | Switching to Blank Slate from a profile that fades left the chat's button strip and the personal resource display's power and class bars hidden until a /reload | both | 0 (our tests, 2026-12-12) | The frames' pass rests with nothing fading, and only it put those back; since v2.1.40. Card Tools/audits/2026-12-12-frames-rest-let-go.md. Offline only | Ships with the next release |
| B28 | 3 | fixed b234bbcc | A look switched off (Personal Resource, unit frames, quest tracker) left its shine, its lines or a darker yellow on the bars and section headers until a /reload | both | 0 (our tests, 2026-12-12) | Those textures are the bar's own, not the skin's (Style/PersonalStyle.lua, UnitStyle.lua UndressSkin, QuestTrackerStyle.lua). Offline only. Card Tools/audits/2026-12-12-style-off-leftovers.md | Ships with the next release |
| B29 | 3 | fixed 932d8a3c | In CineMode, Duel Vision never found a duel near you with Emote Vision off | both | 0 (found in our code, 2026-12-12) | It needs both players' nameplates and only kept them on if something else had, since 2026-11-17. Card Tools/audits/2026-12-12-duel-plates-hold.md | Ships with the next release |
| B5 | 4 | fixed e4c42c4a | Unit frames with a portrait shape: the name and bars up to 16 too low beside the portrait, a dark box showing under it | Forever | 1 (2026-11-23, v2.1.27); still in v2.1.55 | A bar height the game keeps secret counted as 0 (Style/UnitStyle.lua FitBars). Fixed 2026-12-12, in the next release: card Tools/audits/2026-12-12-unit-rows-secret-height.md | Run qa444 passed; ships with the next release; reply: unit-frame-bars-low-reply.md |
| B6 | 4 | open | Suspected, same kind of read: a slab theme's (Slate, Obsidian, Carbon) name drops out of the health bar when its height is secret | ? | 0 | Style/UnitStyle.lua SlabOn says no for a height it can't read. From the code only | Check with the next unit frame work |
| B7 | 4 | fixed bafd7f55 | The Why window says Personal resource bar (and retail's Cine Mana Bar) is NOT ON SCREEN while it shows | both | 1 (in the 2026-11-25 picture, not what they reported) | Those rows' frames are stand-ins with no size. Fixed 2026-12-12, in the next release: card Tools/audits/2026-12-12-why-power-bar.md | Run qa444 passed; ships with the next release |
| B22 | 4 | fixed 9f55c167 | A shared profile edited by hand, with a broken reach or stay time in a Hover Group, gave an error each time the mouse was on that group | both | 0 (the checkup, 2026-12-12) | ns.ProfileTableShaped (Profiles/Profiles.lua) didn't check the two numbers. Card Tools/audits/2026-12-12-import-group-numbers.md | Ships with the next release |
| B24 | 4 | fixed 79d61293 | With the Nameplates page off, names ticked on the Names page never showed | both | 1 (the user, 2026-12-12) | The Nameplates page's pass drew them. Card Tools/audits/2026-12-12-names-without-nameplates.md; players set up that way keep it as it was until they turn the Names page on or press Show | Ships with the next release |
| B30 | 4 | fixed 1ac56ed3 | Clicking Turn on Personal Resource Display in a fight gave a blocked action | both | 0 (found in our code, 2026-12-12) | The off card's button wrote nameplateShowSelf with no look for a fight (Options.lua). Tools/offline/offcardfight.lua | Ships with the next release |
| B31 | 4 | fixed 84f568f3 | Searching the settings found two pages each named Letterbox, Weather and Tint | both | 0 (our tests, 2026-12-12) | The Style pages had the features' names | Ships with the next release |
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
