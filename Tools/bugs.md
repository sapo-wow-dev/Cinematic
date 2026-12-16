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
| B4 | 2 | open | Action bars' own calls blocked as ours in a fight, until a /reload | Forever | 0 (the dev copy, 2026-11-24) | `bar-calls-blocked-tainted`. Cause not known; the dev copy logs the next one | Look for it in players' /cine log |
| B65 | 2 | fixed uncommitted | Lua error spam (9x) at FadeDetached.lua:58, IsIgnoringParentAlpha on bad self (forbidden object from tainted code), after an update | forever | 1 (2026-12-15, v2.1.59) | ns.Reachable (Checks.lua) asked CanBeAccessedInContext in fights only; a PvP match, encounter or M+ run refuse parts with no fight (run qc879: 15780 of 103726) | Fix in Checks.lua uncommitted; confirm run qafa1, then commit |
| B67 | 2 | fixed 30071362 | Addon clash finder never names the addon in game: stack lines come as [Interface/AddOns/X/File.lua]:N, so our own hook lines were read as Cinematic's code and no clash was ever found or handed over | forever, retail | 0 reports; found by the Who changes it run q56a1 (2026-12-15) | Conflicts.lua OwnerOf: the file name kept the closing bracket, so HOOK_FILES never matched (audit c0a46289, v2.1.51 to v2.1.59); fixed uncommitted, pinned offline with the game's real stack form | queue addonclash 1 2 3 in game to prove it names a stand-in again |
| B68 | 2 | open | Game freezes completely and an addon error shows when someone invites you to a party, controller (gamepad UI) in use | unknown (controller, likely Forever) | 1 (2026-12-16, version unknown) | not known: no Cinematic code handles the invite popup; the closest known loop is a blocked-action popup in the gamepad UI (B10, forever.settings.gamepad-close-freeze), unconfirmed | ask the player for /cine log; check whether Cinematic is named in the error |
| B72 | 2 | fixed 339cb8b3 | In a battleground, opening Guild & Communities (J) stopped Cinematic until a /reload: the typed-emote check indexed a secret chat edit-box text, 80 errors | not said (likely Forever) | 1 (2026-12-16, the user, trying to reproduce) | Camera.lua:1658 (v2.1.59) read the chat edit box text on every keystroke and matched it; the text was secret, 5 errors in 3 s and the error guard stopped Cinematic. Fixed 339cb8b3. The user assumes the log (10:09:45) was the J press: the log has no line for J, so it's an assumption; what made the text secret isn't known | Confirm after the next release: the user opens J in a battleground and types in chat |
| B73 | 2 | fixed cfe36e1a | ForeverAuras auras stay up in CineMode: the Find frames @ForeverAuras row only reaches auras anchored to UIParent; the default Screen anchor sits under WeakAurasFrame, which no row hides on ForeverAuras (the WeakAuras row is gated on the addon WeakAuras) | forever (ForeverAuras), retail (anchors) | 1 (2026-12-16, version not known) | q6853 (Forever, ForeverAuras alone): @ForeverAuras row hidden left 17 of 21 shown Screen-anchored auras and the Unit Frame one up (chain via WeakAurasFrame); UIParent-anchored are in the fade list. Inspect says @ForeverAuras HIDDEN meanwhile. Fix: add ForeverAuras to the WeakAuras rows (Support/WeakAuras.lua + Frames.lua:3812) | fix OK from the user, then rerun with a showing icon test |
| B34 | 3 | fixed c028f01e | With BlizzThreatPlates-Forever, the name of each player's target stays above their head in CineMode while their nameplate is hidden | Forever | 1 (2026-12-12, v2.1.55), who confirmed the cause: the names went with its option off | From both addons' code (1.4.17.7), not seen in game: its Target of Target text, on by default for enemies and friendly players, sits on a frame of its own on the plate (plate.btpTargetNameFront, TargetNames.lua:219), beside plate.UnitFrame, the only frame ns.SetPlateAlpha (Effects.lua) fades without a Support file. Support/ThreatPlates.lua is for TidyPlates_ThreatPlates. Its quest icon, threat numbers and replacement bars (Gradient, Jundies and ATD styles) are on the plate the same way, so likely stay up too | A small Support file fading plate.btpTargetNameFront with ns.SetPlateFrameAlpha. It is made the first time a unit on that plate has a target, so after our fade: cover that, and test it. The other parts need /addon-support |
| B37 | 3 | open | Minimap buttons Leatrix Plus makes for other addons don't hide well | Forever (likely, not said) | 1 (2026-12-13, v2.1.55) | Not known. They are LibDBIcon10_LeaPlusCustomIcon_<button>, which the Addon buttons row takes (Frames.lua IsAddonMapButton, TameIconFade); both hid them on 1.60.42 (q0d82). Not tested: beside a map that hides in CineMode. Seen: in its button bag they stand at full while the bag still fades in | Rerun with the Minimap row hidden; the player's /cine log |
| B38 | 3 | open | A player can't remove "my character nameplate" from the screen since the last version | not known | 1 (2026-12-13, version not given) | Not known what they see: their name over their head or the personal resource display. Offline, both are handled the same in v2.1.53, v2.1.54 and v2.1.55. Comment may be cut off | Their /cine log and which of the two it is |
| B44 | 3 | fixed 3645535d | EnhanceQoL's own chat window stays up in CineMode, and loading EQOLChatLinkReceiver on Find frames is refused with a message naming the Chat menu button row, which can't hide it | not known (the window is in EnhanceQoL's retail, Forever and BCC betas) | 1 (2026-12-13, version not given) | No support for it: the optional chat window came with EnhanceQoL 13.30.0-beta5 (2026-12-11, its changelog). 13.29.0-forever has no EQOLChatLinkReceiver. The refusal (FrameGuess.lua AdoptFoundFrame, Frames.lua HeldBuiltIn/HeldRowMessage) means the game's chat menu button sits inside that frame. Its code not read: the repository isn't public, the beta not installed here | Install the 13.30.0 beta, then /addon-support: its windows on the Chat window row (as Support/Chattynator.lua) |
| B60 | 3 | open | With DaylightUI, the minimap fades away even on Always, and the Cooldown Manager doesn't come up in fights | not said | 1 (2026-12-14, version not said) | not known for this player. Our setup (DaylightUI 2.8.4, runs q367c and qc987): Always and forced keep the map up; DaylightUI's own fade on its info panel takes it down past both; cooldowns hidden in fights with In combat unticked (our default) and up with it ticked before the fight | The player's /cine log, /cine why and DaylightUI's Fade page (Info Panel Visible); their In combat tick for the cooldown rows |
| B63 | 3 | open | Teleport Vision doesn't play on a real Hearthstone cast, but the page's Test button works | unknown | 2 (2026-12-15, version unknown; 2026-12-15, version unknown (2 players, one profile-dependent)) | lead only, not tested: real casts need cast.scene = ns.IsDepartEvent() (Camera.lua:2123, Hearth/Teleport row camera not none; with Cameras left out TriggerSetting is a stand-in that says no, Modules.lua:212); the Test button skips that (TeleportVision.lua:124). Page doesn't say it depends on the Hearth camera | ask for /cine log; test a real cast with the Hearth row on none and Load Cameras off; if confirmed, let the vision play without the camera or say so on its page |
| B64 | 3 | open | Quest progress card (kill count, e.g. 7/10 slain): the top bar comes down with no text and the game's yellow line is hidden too | not said (CineMode on) | 1 (2026-12-15, version not given) | not known: Visions/CardMoments.lua QuestLine/Take hides the game's line once its card is up; tests (cardevents) show the card with text, a real kill isn't covered | ask the player for /cine log; check the card's text in a real kill |
| B66 | 3 | open | Action bars disappear in fights, with SimpleSpellEfficiency 0.3.0-beta on | Forever | 1 (2026-12-15, v2.1.59) | Their log (506 lines, newest kept): 499 blocked calls, all named SimpleSpellEfficiency, none ours: 220 ButtonContainerN and 219 ButtonN SetShown on MultiBarBottomRight, and 12 each of SetPointBase and ClearAllPointsBase on MultiBarBottomRight and MultiBarBottomLeft, plus 12 MainActionBar SetPointBase (no blocked MainActionBar ClearAllPointsBase). They are the game's own UpdateBottomActionBarPositions (EditModeManager.lua:649) refused in combat; the name is the game's taint attribution, how the taint got there is NOT known. No fade or position line, so whether the bars faded, moved or stayed hidden is NOT known. Code reads: nothing in SimpleSpellEfficiency writes or shows a bar (one spot runs game code: Alt-key OnEnter, Tooltip.lua:731-738); v2.1.53-v2.1.59 write no bar, v2.1.56 added hooks on the bottom stack (Profiles/Layouts.lua:1318-1391, Forever); 6 of their 14 addons read, none touches bar alpha or position (WeakAuras and 7 others not read; WeakAuras auras are not blocked from calling bar methods). One 17 s fight here with Cinematic + that addon: 0 blocked, no bar moved (q18ae). Not reproduced | Ask the player: do the bars fade out or vanish until combat ends, any bar set to Out of Combat in Edit Mode, and do fights still vanish with SimpleSpellEfficiency, then WeakAuras, turned off. In game: Cinematic Edit Mode layout on + taint scan through a fight |
| B69 | 3 | fixed 08ce87b9 | Sleeping bag card stuck on Well-Rested 0/3 in Ghost Wolf: Ghost Wolf (2645) learned as the Resting aura after Unroll Bag | forever | 1 (2026-12-16, unknown) | Visions/SleepingBag.lua Learn(): takes any new buff within 5 s of Unroll Bag, saved forever in sleepBagRestingID; reproduced offline Tools/offline/sleepbagwolf.lua | validate/heal the learned ID (skip shapeshift buffs, unlearn if it outlasts the bag) |
| B70 | 3 | fixed 074e28b3 | The Hunter page (and the Druid page, same code) shows no Enable Page switch at the top | forever | 1 (2026-12-15, version unknown) | Options.lua:12394 and :12436 make a PageSwitch but no PageIntro, so the page has no ? and MakeHeaderSwitch (Options.lua:1290) never draws the switch; Tools/offline/pageswitchline.lua can't see them (class-gated) | Add a PageIntro to both pages, and make pageswitchline.lua check them as a hunter and a druid |
| B71 | 3 | fixed 2fdf95c5 | Community chat lines never pop up in CineMode: the Chat page lists Community channels with an Always tick, but only CHAT_MSG_CHANNEL is watched, and community lines arrive as CHAT_MSG_COMMUNITIES_CHANNEL | forever | 1 (2026-12-16, version unknown) | UI/Chat.lua:142 CHAT_PEEK_EVENTS and :1318/:1334 only handle CHAT_MSG_CHANNEL; no COMMUNITIES anywhere in the repo; not yet run in game | Add the event to the filter and the Channels row; test with ns.ChatTestFilter and a real community line |
| B74 | 3 | open | Bags bar, XP/reputation bar and addon frames (Zygor guide window, LayerSwap bar) stay up in CineMode | forever (by the look) | 1 (2026-12-16, version not given) | not known: rows xp, rep, bags, micro exist (Frames.lua:3201-3253); Zygor and LayerSwap have no Support file; Zygor not installed here | ask for /cine log and /cine why on the bars |
| B75 | 3 | open | On Forever, the minimap's blue quest areas and the ? of quests not followed are gone with Cinematic on (EnhanceQoL, Leatrix Plus, OpenMap installed) | Forever | 1 (2026-12-16, v2.1.59) | not reproduced with the three addons (qf1f4). Cinematic hides areas+icons only while the map is faded full size (NodeSweep.lua:994, Frames.lua:2675); it never changes quest watches. Forever draws a minimap area only for the SUPER-TRACKED quest (Tools/tests/quest-area-reveal.md Q1/Q7, 2026-12-05 build), watching alone draws nothing; the player's screenshot shows several areas, so his build may differ. EnhanceQoL 'Only show quests in the current zone' (Settings/QuestZoneFilter.lua:72) removes off-zone watches, and removing a watch cleared super tracking (ledger run 6); not known if he has it on or what 'not following' means | Player: map faded or up, what 'not following' means (tracker or main quest), EQoL zone filter ticked?, /cine debug minimap |
| B6 | 4 | open | Suspected, same kind of read: a slab theme's (Slate, Obsidian, Carbon) name drops out of the health bar when its height is secret | ? | 0 | Style/UnitStyle.lua SlabOn says no for a height it can't read. From the code only | Check with the next unit frame work |
| B45 | 4 | fixed 3645535d | Messages send players to 'the HUD page', but no icon in the menu has that name: the row is on its own page (Chat, Unit Frames, Action Bars...) | both | 1 (2026-12-13, version not given) | Frames.lua HeldRowMessage (2149-2150) and TellFollowedRow (18043); the HUD page's sections have been icons of their own since 2026-11-16 (Options.lua HUD_ICONS). Same words in some Support notes (CooldownManagerCentered, EllesmereUI) | Name the row's own page in the message |
| B54 | 4 | fixed e8ecd21a | Card Vision: a card's small line (Discovered, over the name) looks pixelated when it's very big, while the name stays sharp | not said (Forever by the look of it); the code is the same on both | 1 (2026-12-13, version not given) | Not proven in game. The name over 120 is set at 120 and grown with SetTextScale (CombatVision.lua:356); the small lines have no such step (448-450, 478-479), so over 120 SetNameFont grows them with SetTextHeight (PlateParts.lua:782), since 40c4b0eb, v2.1.45 | Compare both ways at 150-300 in one shot, then give the small lines the name's step |
| B61 | 4 | open | When DaylightUI fades its info panel itself, the minimap goes but the coordinates, calendar and tracking button stay up, floating (Minimap rows on Always or forced) | Forever | 0 (our test, 2026-12-14) | likely: those parts ignore the map's alpha while their rows are ours to fade (Frames.lua AddFrame, DetachWhileFading for minimap* groups), so DaylightUI's fade doesn't reach them | Decide whether they should follow DaylightUI's panel |
| B8 | - | open | The flight time and well rested bars sometimes show, sometimes don't | ? | 1 (2026-11-27) | Probably as designed: progress-bars-reply.md (2026-11-28) says when each shows. Not known if it was posted or if it helped | Check the thread |
| B9 | - | open | PRD set to hide when full but stays up | Forever | 1 (2026-11-25, v2.1.34) | Not a bug: the Personal health bar's Show in row has Open world ticked (so do Cities, Grouped, Instances), which shows it whatever its health; their own Why window says so. The line they quoted is listed under "Not showing it now" | Reply: prd-hide-when-full-reply.md |

## Fix shipped, not confirmed by the player in the saved threads

| # | Bug | Client | Reported | Fixed in |
|---|---|---|---|---|
| B36 | With Leatrix Plus's Enhance XP bar on, the XP and reputation bars don't fade, and no row turns its bar on or off | Forever (client not said; seen on Forever here, 1.60.42) | 1 (2026-12-13, v2.1.55) | v2.1.59 (cd874077) |
| B62 | Lua error: arithmetic on a secret number in the own SetAlpha hook (Frames.lua, math.abs(alpha - entry.applied)); entry.applied can hold a secret alpha stored by an earlier hook call | unknown | 1 (2026-12-14, version unknown) | v2.1.58 (f5b6d6be) |
| B59 | Just the new one with Close the gaps: a new buff's icon shows another buff's time (Rejuvenation with 82 m), for up to 5 seconds, or its own lags behind | both | 1 (2026-12-14, the author) | v2.1.57 (4163acb5) |
| B58 | Big frame drops every 15 seconds or so in v2.1.56, gone on going back to an older version | not said | 1 (2026-12-14, v2.1.56) | v2.1.57 (26f646d5) |
| B56 | Follow HUD with Vertical offset down to the action bars: every frame that follows dips 2 to 4 pixels in a fight and eases back, over and over | both | 1 (2026-12-13, the author, dev) | v2.1.56 (b815dc07) |
| B57 | Just the new one: a buff gained in a fight doesn't show when the cast drops a druid form (Rejuvenation), and short ones go before they run out | Forever | 1 (2026-12-13, the author) | v2.1.56 (576477cc) |
| B55 | Follow HUD: standing still, the cast bar, swing timers and Cooldown Manager rows jump to the game's place for one frame each time the game lays its stack out | both | 1 (2026-12-13, the author, dev) | v2.1.56 (cbe0d185) |
| B24 | With the Nameplates page off, names ticked on the Names page never showed | both | 1 (the user, 2026-12-12) | v2.1.56 (79d61293) |
| B7 | The Why window says Personal resource bar (and retail's Cine Mana Bar) is NOT ON SCREEN while it shows | both | 1 (in the 2026-11-25 picture, not what they reported) | v2.1.56 (bafd7f55) |
| B5 | Unit frames with a portrait shape: the name and bars up to 16 too low beside the portrait, a dark box showing under it | Forever | 1 (2026-11-23, v2.1.27); still in v2.1.55 | v2.1.56 (e4c42c4a) |
| B43 | The welcome window's Cinematic layout switch turned Auto-hide UI on (its switch still drawn off) and unticked Exit CineMode's dungeons, raids, PvP and groups | both | 1 (2026-12-13, the author) | v2.1.56 (5d1a8b25) |
| B35 | Player Frame snaps off instead of fading when health reaches its Keep up share out of fights | Forever (secret health); retail wherever health is secret | 1 (2026-12-13, version ?) | v2.1.56 (2dc6692b) |
| B26 | A raid-style party or raid frame CineMode hides shows for a moment (0.15 s to a few seconds) while you're out of a fight, when that member starts or ends one | both | 1 (2026-12-12, v2.1.55 or so) | v2.1.56 (7f3d3b93) |
| B46 | In CineMode the game's nameplate keys could only say Turned Off, and left your nameplates setting as it was | Forever | 1 (2026-12-13, the author, v2.1.55) | v2.1.56 (893bec7a) |
| B41 | The first fall damage after a /reload (or a login) doesn't bring your health up | Forever; retail where health is secret | 1 (2026-12-13, the author, dev) | v2.1.56 (51d61153) |
| B2 | Glow on quest objects: 36 blocked actions in a fight, gamepad UI on | Forever | 1 (2026-12-12, v2.1.54) | v2.1.56 (f32fd53e) |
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
| B40 | Leatrix Plus's minimap header stays up as an empty strip in its Glass theme | Forever | Fixed in v2.1.59 (cd874077), no player reported it | 2026-12-15 |
| B50 | An addon that changes the minimap's shape while CineMode hides it leaves the minimap blank once it's back | retail | Fixed in v2.1.56 (92d72260), no player reported it | 2026-12-13 |
| B31 | Searching the settings found two pages each named Letterbox, Weather and Tint | both | Fixed in v2.1.56 (84f568f3), no player reported it | 2026-12-13 |
| B30 | Clicking Turn on Personal Resource Display in a fight gave a blocked action | both | Fixed in v2.1.56 (1ac56ed3), no player reported it | 2026-12-13 |
| B22 | A shared profile edited by hand, with a broken reach or stay time in a Hover Group, gave an error each time the mouse was on that group | both | Fixed in v2.1.56 (9f55c167), no player reported it | 2026-12-13 |
| B53 | Skyriding Cam's page shows every tab's slider names on top of each other | retail | Fixed in v2.1.56 (547c4276), no player reported it | 2026-12-13 |
| B52 | With the settings open, a link, favorite or search result to a page opens its icon's first tab instead | both | Fixed in v2.1.56 (4ef05204), no player reported it | 2026-12-13 |
| B49 | The Personal Resource Display's power bars fade out and back as a fight starts or ends while your power is under their Keep up share | Forever | Fixed in v2.1.56 (51ac8120), no player reported it | 2026-12-13 |
| B48 | A camera waiting for a set moment (standing still, the Calm Timer's end) now and then doesn't start till something else happens | both | Fixed in v2.1.56 (3183d190), no player reported it | 2026-12-13 |
| B47 | Chat Cam turns round and round looking for an NPC it can't see, and can stay zoomed in with no one talking | both | Fixed in v2.1.56 (07c846a1), no player reported it | 2026-12-13 |
| B39 | With Leatrix Plus's square minimap, the blue quest area outline can stay on screen while the map is faded | Forever | Fixed in v2.1.56 (92d72260), no player reported it | 2026-12-13 |
| B29 | In CineMode, Duel Vision never found a duel near you with Emote Vision off | both | Fixed in v2.1.56 (932d8a3c), no player reported it | 2026-12-13 |
| B28 | A look switched off (Personal Resource, unit frames, quest tracker) left its shine, its lines or a darker yellow on the bars and section headers until a /reload | both | Fixed in v2.1.56 (b234bbcc), no player reported it | 2026-12-13 |
| B27 | Switching to Blank Slate from a profile that fades left the chat's button strip and the personal resource display's power and class bars hidden until a /reload | both | Fixed in v2.1.56 (0652bc55), no player reported it | 2026-12-13 |
| B23 | Frames faded up to 1.5 seconds before the stay time you set, after your mouse left them | both | Fixed in v2.1.56 (735f9a88), no player reported it | 2026-12-13 |
| B42 | Unticking a Follow HUD box (Frames follow you, or a frame's) while standing still: the frames stay slid over up to a second, or till you move the camera | both | Fixed in v2.1.56 (d4883ca3), no player reported it | 2026-12-13 |
| B21 | Logging out in the middle of a Shoulder Cam calibration left chat bubbles, Keep Character Centered and the motion sickness option as the run had them | both | Fixed in v2.1.56 (23dad23f), no player reported it | 2026-12-13 |
| B3 | Gamepad UI on: Hide object icons hid nothing, and the player's own soft targeting settings were lost | Forever | Fixed in v2.1.56 (f32fd53e), no player reported it | 2026-12-13 |
| B20 | Logging out with CineMode on left its nameplate settings in the game, so they stayed on after removing Cinematic | both | Fixed in v2.1.56 (4ff0d999), no player reported it | 2026-12-13 |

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
