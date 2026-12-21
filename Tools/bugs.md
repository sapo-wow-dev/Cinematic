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
| B88 | 2 | open | Game client crashes on loading screens (teleport, entering an instance) and stops with Cinematic disabled | unknown | 1 (2026-12-17, version unknown) | not known. Forever, 2 runs (q83e0 same-city hearth with a camera script turning, q862d world-change hearth): client survived, 0 errors, speeds untouched; the loading-screen handler CameraScripts.lua:3116 not shown to crash (ledger Tools/tests/loading-screen-crash.md) | waiting for the player: client, version, newest Errors file, /cine log; nothing more until then |
| B106 | 2 | fixed uncommitted | Cinematic layout: action bar 2 drawn on top of bar 1 (bar 3 looks small beside them) | forever | 1 (2026-12-20, version not given) | proven (qd3a8): Profiles/Layouts.lua DESIGN hangs bar 2 from bar 3's top and keeps the base layout's Icon Size; bar 3 at 50% puts bar 2 over bar 1 by 44 of 45. Anchoring bar 2 to bar 1's top: no overlap at 100 and 50% | existing layouts need Regenerate. Workaround: bar 3 Icon Size as bar 1 |
| B37 | 3 | open | Minimap buttons Leatrix Plus makes for other addons don't hide well | Forever (likely, not said) | 1 (2026-12-13, v2.1.55) | Not known. They are LibDBIcon10_LeaPlusCustomIcon_<button>, which the Addon buttons row takes (Frames.lua IsAddonMapButton, TameIconFade); both hid them on 1.60.42 (q0d82). Not tested: beside a map that hides in CineMode. Seen: in its button bag they stand at full while the bag still fades in | Rerun with the Minimap row hidden; the player's /cine log |
| B38 | 3 | open | A player can't remove "my character nameplate" from the screen since the last version | not known | 1 (2026-12-13, version not given) | Not known what they see: their name over their head or the personal resource display. Offline, both are handled the same in v2.1.53, v2.1.54 and v2.1.55. Comment may be cut off | Their /cine log and which of the two it is |
| B60 | 3 | open | With DaylightUI, the minimap fades away even on Always, and the Cooldown Manager doesn't come up in fights | not said | 1 (2026-12-14, version not said) | not known for this player. Our setup (DaylightUI 2.8.4, runs q367c and qc987): Always and forced keep the map up; DaylightUI's own fade on its info panel takes it down past both; cooldowns hidden in fights with In combat unticked (our default) and up with it ticked before the fight | The player's /cine log, /cine why and DaylightUI's Fade page (Info Panel Visible); their In combat tick for the cooldown rows |
| B63 | 3 | open | Teleport Vision doesn't play on a real Hearthstone cast, but the page's Test button works | unknown | 2 (2026-12-15, version unknown; 2026-12-15, version unknown (2 players, one profile-dependent)) | lead only, not tested: real casts need cast.scene = ns.IsDepartEvent() (Camera.lua:2123, Hearth/Teleport row camera not none; with Cameras left out TriggerSetting is a stand-in that says no, Modules.lua:212); the Test button skips that (TeleportVision.lua:124). Page doesn't say it depends on the Hearth camera | ask for /cine log; test a real cast with the Hearth row on none and Load Cameras off; if confirmed, let the vision play without the camera or say so on its page |
| B64 | 3 | open | Quest progress card (kill count, e.g. 7/10 slain): the top bar comes down with no text and the game's yellow line is hidden too | not said (CineMode on) | 1 (2026-12-15, version not given) | not known: Visions/CardMoments.lua QuestLine/Take hides the game's line once its card is up; tests (cardevents) show the card with text, a real kill isn't covered | ask the player for /cine log; check the card's text in a real kill |
| B66 | 3 | open | Action bars disappear in fights, with SimpleSpellEfficiency 0.3.0-beta on | Forever | 1 (2026-12-15, v2.1.59) | Their log (506 lines, newest kept): 499 blocked calls, all named SimpleSpellEfficiency, none ours: 220 ButtonContainerN and 219 ButtonN SetShown on MultiBarBottomRight, and 12 each of SetPointBase and ClearAllPointsBase on MultiBarBottomRight and MultiBarBottomLeft, plus 12 MainActionBar SetPointBase (no blocked MainActionBar ClearAllPointsBase). They are the game's own UpdateBottomActionBarPositions (EditModeManager.lua:649) refused in combat; the name is the game's taint attribution, how the taint got there is NOT known. No fade or position line, so whether the bars faded, moved or stayed hidden is NOT known. Code reads: nothing in SimpleSpellEfficiency writes or shows a bar (one spot runs game code: Alt-key OnEnter, Tooltip.lua:731-738); v2.1.53-v2.1.59 write no bar, v2.1.56 added hooks on the bottom stack (Profiles/Layouts.lua:1318-1391, Forever); 6 of their 14 addons read, none touches bar alpha or position (WeakAuras and 7 others not read; WeakAuras auras are not blocked from calling bar methods). One 17 s fight here with Cinematic + that addon: 0 blocked, no bar moved (q18ae). Not reproduced | Ask the player: do the bars fade out or vanish until combat ends, any bar set to Out of Combat in Edit Mode, and do fights still vanish with SimpleSpellEfficiency, then WeakAuras, turned off. In game: Cinematic Edit Mode layout on + taint scan through a fight |
| B74 | 3 | open | Bags bar, XP/reputation bar and addon frames (Zygor guide window, LayerSwap bar) stay up in CineMode | forever (by the look) | 1 (2026-12-16, version not given) | not known: rows xp, rep, bags, micro exist (Frames.lua:3201-3253); Zygor and LayerSwap have no Support file; Zygor not installed here | ask for /cine log and /cine why on the bars |
| B76 | 3 | open | Names over players and NPCs show only far away and vanish within about 30 m; stops with the addon off, even with CineMode off | not said | 1 (2026-12-16, v2.1.59) | not known; a plate within the game's plate range takes the head name away, so something keeps the name off it (Heal Vision plates, a Names row, plate distance, the 28 yd sight check). Respect Blizzard is not it: it is new in v2.1.60 | the player updates to v2.1.60 (many name and plate changes, none named for this); if it stays, their /cine log, then /cine find healVisionPlatesShow and graphicsPlusPlateDistanceOn |
| B78 | 3 | open | Quest tracker does not come up only on mouseover: it shows every time, even when toggled in the mouseover setup (report vague, client unknown) | unknown | 1 (2026-12-17, version unknown) | not known: the tracker's hover reach is Frames.lua:2909, but no log yet | ask the player for /cine log and the hover group steps |
| B87 | 3 | open | Game combat text (enableFloatingCombatText) is put back to 1 in bursts of 7-8 in 12 s with Hide combat text and Text on You on; something outside writes 0 repeatedly | forever | 1 (2026-12-17, v2.1.63) | Not reproduced. Run q494f (Quality of Life loaded, both on): stable, 0 in CineMode and 1 out, our two sets do not fight; an outside write of 0 is put back within 0.5 s. Player log (v2.1.63): 8 put-backs at 15:09:56 and 16:19:09, writer of the 0: not known (not EnhanceQoL's option list). Damage Meter setting: never written by us (7 runs) | ask the player which addons or game options touch combat text; /cine debug cvars trace names the writer; then decide if Text on You should give up after N put-backs like the other addons' loop guard (Core.lua LOOP_MAX) |
| B94 | 3 | open | An ElvUI party frame does not fade out in CineMode (the Party frames row, ElvUF_Party); player did not say what they set | unknown (tested on forever) | 1 (2026-12-18, version unknown) | not known. Tested solo on forever with ElvUI's sample party frames (Dev/ElvUIPartyTest.lua, runs qd582 and qe991): ElvUF_Party fades with the Party frames row as it comes, stays up when ticked, comes back with CineMode off. Not tested: a real party member, the player's setup. | ask for /cine log and /cine why; /cine find row:party in case the row is ticked |
| B99 | 3 | open | A black box in the middle of the screen keeps coming up; which frame it is isn't known | not known | 1 (2026-12-19, version not given) | not known: comment only, no client, version or screenshot | ask for a screenshot and /cine log |
| B104 | 3 | open | HealKit's party and pet frames stay up in CineMode (the rest of the UI fades) | forever | 1 (2026-12-19, v2.1.67) | not known: their log has HealKitParty and HealKitPets at 1.00 after each Calm Timer (HealKit 1.27.0). Here (qc88c) they fade solo, stay up grouped (Grouped ticked by default, Frames.lua PLACE_SHOW_DEFAULTS) and fade with it unticked. Their Show in rows aren't in the log | Ask whether they were grouped; /cine why on a HealKit frame while it's stuck up |
| B108 | 3 | open | Wheel Zoom: Camera speed 5 looks no faster than Off on a long zoom, far slower than DynamicCam | retail | 1 (2026-12-20, version not known) | Camera speed only sped the game's own ease, unseen at 1 yard a notch. Built for the next release: quick notches also reach farther (run qadc6, Forever). Wheel Zoom is still unarmed while CineMode is off and Cameras is set to CineMode, the new-install default. | reply drafted, not posted; ask for /cine log if it still looks the same |
| B105 | 3 | fixed 8b2d5fa1 | Sitting by a campfire, the Camp Benefits bar flashes in and out | forever | 1 (2026-12-19, version not given) | likely, not confirmed in game: each renewal of the buff while still seated reopens the bar for 5 s (QoL/Campfire.lua UNIT_AURA 'gained', Visions/SleepingBag.lua CAMP_BENEFITS sets gotAt again); offline sim shows the flashing | in-game run by a Welcoming Campfire logging the buff's end changes and each fade, then fire CAMP_BENEFITS once per sit |
| B6 | 4 | open | Suspected, same kind of read: a slab theme's (Slate, Obsidian, Carbon) name drops out of the health bar when its height is secret | ? | 0 | Style/UnitStyle.lua SlabOn says no for a height it can't read. From the code only | Check with the next unit frame work |
| B61 | 4 | open | When DaylightUI fades its info panel itself, the minimap goes but the coordinates, calendar and tracking button stay up, floating (Minimap rows on Always or forced) | Forever | 0 (our test, 2026-12-14) | likely: those parts ignore the map's alpha while their rows are ours to fade (Frames.lua AddFrame, DetachWhileFading for minimap* groups), so DaylightUI's fade doesn't reach them | Decide whether they should follow DaylightUI's panel |
| B90 | 4 | open | FlareUI 7.3.13's health bar click menu errors 'compare alpha (a secret number value)' at ResourceBars.lua:2968, thousands per session (WoW Forever); we only ever write plain alphas to FlareUI_Resource_health | forever | 1 (2026-12-18, v2.1.64) | FlareUI's own: Visibility.lua UnitApplier (Missing Health) sets the holder alpha from UnitHealthPercent curve = secret; its 7.3.13 ResourceBars.lua:2966-2968 AddClickMenu Sync then does 'alpha > 0' on GetEffectiveAlpha. Our writes are plain. Not ours | none on our side; tell the player/FlareUI author |
| B8 | - | open | The flight time and well rested bars sometimes show, sometimes don't | ? | 1 (2026-11-27) | Probably as designed: progress-bars-reply.md (2026-11-28) says when each shows. Not known if it was posted or if it helped | Check the thread |
| B9 | - | open | PRD set to hide when full but stays up | Forever | 1 (2026-11-25, v2.1.34) | Not a bug: the Personal health bar's Show in row has Open world ticked (so do Cities, Grouped, Instances), which shows it whatever its health; their own Why window says so. The line they quoted is listed under "Not showing it now" | Reply: prd-hide-when-full-reply.md |

## Fix shipped, not confirmed by the player in the saved threads

| # | Bug | Client | Reported | Fixed in |
|---|---|---|---|---|
| B101 | DungeonJournal's extra quest tracker windows (ForeverDungeonJournalQuestTracker2, 3...) stay up in CineMode while the first one is hidden | forever | 1 (2026-12-19, version unknown) | v2.1.68 (124fd078) |
| B102 | The player frame disappears as your health fills, then comes back a few seconds later because mana is still under its Keep up share (secret health and mana) | Forever | 1 (2026-12-19, version not said) | v2.1.68 (ce8abc2f) |
| B100 | With EllesmereUI's unit frames set to 3D portraits, the portraits stay drawn while CineMode fades the frames | forever | 1 (2026-12-19, version unknown) | v2.1.68 (e42a3666) |
| B68 | Game freezes completely and an addon error shows when someone invites you to a party, controller (gamepad UI) in use | forever | 1 (2026-12-16, version unknown; 2026-12-19 the same player sent their log, v2.1.66) | v2.1.68 (eb2a147b) |
| B103 | CineMode stops at login or in play with 'compare local name (a secret string value)' when another addon's part with a secret name ignores its frame's alpha | Forever | 1 (2026-12-19, v2.1.67) | v2.1.68 (7504e428) |
| B95 | With Offhand's two-monitor span, some effects still reach the second monitor (v2.1.61 put the letterbox, tint and CoverWorld effects on the game screen) | retail | 1 (2026-12-18, version not given) | v2.1.67 (6fdd4398) |
| B92 | A HealKit player's Hover Group held the frame HealKitAnchor (added by hand): since v2.1.56 it is dropped at login (it holds the Party frames row's frames) and can't be added again, so the group stopped reaching HealKit's frames; nothing says to use the Party frames row instead | forever | 1 (2026-12-18, version unknown) | v2.1.67 (c588bb2f) |
| B89 | Wheel Zoom: Extra each notch changes nothing for normal scrolling (it only adds when over 1.2 yd is still to glide; at the defaults 1 yd and 0.15 s that takes about 3 notches inside 0.15 s, and with Glide 0 never) | all | 1 (2026-12-17, v2.1.64; 2026-12-18, v2.1.65) | v2.1.67 (eb60064b) |
| B91 | Range Vision (and other Vision previews): pointing at a choice in an open dropdown or look popup lights the row under the popup, so the preview shows that row instead of the look pointed at | forever, retail | 1 (2026-12-18, unknown) | v2.1.67 (0ada9be9) |
| B97 | Gamepad: after the grab button on an Emote Vision card, the card takes Y and A from the game (view buffs LB+RB+Y does nothing; A in an open view goes to the card); a D-pad grab button takes LB+RB+D-pad while any card is up | forever | 1 (2026-12-19, version unknown) | v2.1.67 (f2020e54) |
| B93 | After the click-through change, a faded action bar or frame takes no clicks while it fades in under the mouse (1.5 s by default), so the first 3-4 clicks on a spell do nothing | forever, retail | 1 (2026-12-18, version not said, likely v2.1.64 or newer) | v2.1.67 (64a6b22c) |
| B96 | On WoW Forever, Nearby Dots never brings the minimap up for ore or herbs: the faded minimap is parked off screen at every fade, and the dot sweep refuses to start while it is parked | forever | 1 (2026-12-18, v2.1.66) | v2.1.67 (2f87f045) |
| B83 | With EllesmereUI's bag bar (or micro menu) end caps on, the cap (gryphon) stays on screen when Cinematic fades the bag bar | Forever | 1 (2026-12-17, version not said) | v2.1.64 (b9c3a864) |
| B80 | With EllesmereUI's quest tracker on Mouseover, hovering a quest brings its pop-up card up and the whole tracker fades (the mouse sits on EUI's click overlay, outside the tracker), so it flickers while you keep the mouse on it | Forever | 1 (2026-12-17, version not said) | v2.1.64 (d8b74a8d) |
| B84 | With FlareUI's Nameplates module on (WoW Forever), CineMode no longer hides or changes its plates or names: Cinematic fades the game's unit frame, which FlareUI keeps hidden under its own plate | forever | 1 (2026-12-17, version not given) | v2.1.64 (ead9f5d3) |
| B79 | A hitch of about 100 ms every 5 s: one step of the frames scan (the top level frames part, Frames.lua:2299) takes 100 to 107 ms, 24 times in 120 s (a 5-10 ms addon frames step comes with each), 386 managed frames, 113 addons; 5-6 ms worst on the dev machine's recordings | forever | 1 (2026-12-17, v2.1.61) | v2.1.63 (02ad929c) |
| B75 | On Forever, the minimap's blue quest areas and the ? of quests not followed are gone with Cinematic on (EnhanceQoL, Leatrix Plus, OpenMap installed) | Forever | 1 (2026-12-16, v2.1.59) | v2.1.61 (5a76e9bb) |
| B77 | CPU spikes: 88 frames of ~41 ms (worst 71 ms) in 120 s, in a city, CineMode, the frame fade step re-applies thousands of detached parts (SetEntryAlpha ~5.4 ms each, 8 in a frame) | forever | 1 (2026-12-17, v2.1.59) | v2.1.61 (3cf57be4) |
| B54 | Card Vision: a card's small line (Discovered, over the name) looks pixelated when it's very big, while the name stays sharp | not said (Forever by the look of it); the code is the same on both | 1 (2026-12-13, version not given) | v2.1.60 (e8ecd21a) |
| B45 | Messages send players to 'the HUD page', but no icon in the menu has that name: the row is on its own page (Chat, Unit Frames, Action Bars...) | both | 1 (2026-12-13, version not given) | v2.1.60 (3645535d) |
| B71 | Community chat lines never pop up in CineMode: the Chat page lists Community channels with an Always tick, but only CHAT_MSG_CHANNEL is watched, and community lines arrive as CHAT_MSG_COMMUNITIES_CHANNEL | forever | 1 (2026-12-16, version unknown) | v2.1.60 (2fdf95c5) |
| B70 | The Hunter page (and the Druid page, same code) shows no Enable Page switch at the top | forever | 1 (2026-12-15, version unknown) | v2.1.60 (074e28b3) |
| B69 | Sleeping bag card stuck on Well-Rested 0/3 in Ghost Wolf: Ghost Wolf (2645) learned as the Resting aura after Unroll Bag | forever | 1 (2026-12-16, unknown) | v2.1.60 (08ce87b9) |
| B44 | EnhanceQoL's own chat window stays up in CineMode, and loading EQOLChatLinkReceiver on Find frames is refused with a message naming the Chat menu button row, which can't hide it | not known (the window is in EnhanceQoL's retail, Forever and BCC betas) | 1 (2026-12-13, version not given) | v2.1.60 (3645535d) |
| B34 | With BlizzThreatPlates-Forever, the name of each player's target stays above their head in CineMode while their nameplate is hidden | Forever | 1 (2026-12-12, v2.1.55), who confirmed the cause: the names went with its option off | v2.1.60 (c028f01e) |
| B73 | ForeverAuras auras stay up in CineMode: the Find frames @ForeverAuras row only reaches auras anchored to UIParent; the default Screen anchor sits under WeakAurasFrame, which no row hides on ForeverAuras (the WeakAuras row is gated on the addon WeakAuras) | forever (ForeverAuras), retail (anchors) | 1 (2026-12-16, version not known) | v2.1.60 (cfe36e1a) |
| B72 | In a battleground, opening Guild & Communities (J) stopped Cinematic until a /reload: the typed-emote check indexed a secret chat edit-box text, 80 errors | not said (likely Forever) | 1 (2026-12-16, the user, trying to reproduce) | v2.1.60 (339cb8b3) |
| B65 | Lua error spam (9x) at FadeDetached.lua:58, IsIgnoringParentAlpha on bad self (forbidden object from tainted code), after an update | forever | 1 (2026-12-15, v2.1.59) | v2.1.60 (66e81d03) |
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
| B98 | Gamepad UI: viewing your buffs (LB+RB+Y) in CineMode leaves the buffs faded, so you can't see what you're picking; a mouseover would show them | forever | Fixed in v2.1.67 (02804f3a), no player reported it | 2026-12-19 |
| B82 | With FlareUI's quest tracker on Mouseover (WoW Forever), resting the mouse on a quest line fades the whole tracker under it (the mouse sits on FlareUI's click button, outside the tracker) | Forever | Fixed in v2.1.64 (26efbe4e), no player reported it | 2026-12-17 |
| B81 | With Questie's tracker on Mouseover (WoW Forever), resting the mouse on a quest title fades the whole tracker under it (the mouse sits on Questie's click button, outside the tracker) | Forever | Fixed in v2.1.64 (d8b74a8d), no player reported it | 2026-12-17 |
| B86 | Overview page (325e8c4b, unreleased) hid the hub tabs, so Off / CineMode / Always (the Allow outside CineMode ticks outsideCine*) can't be set from the menu for any page: Letterbox, Tint, Effects, Nameplates, Audio, Cameras, Shoulder/Skyriding Cam, every Vision | all | Fixed in v2.1.64 (62fda9bf), no player reported it | 2026-12-17 |
| B85 | A player's screen brightens when a fight starts and dims after it; cause not known (CineMode's tint stays in fights by default, stayInCombat on) | not said | not a bug: the player's In combat box under Exit CineMode is ticked (stayInCombat=false in their /cine log), so a fight ends CineMode and its tint and vignette fade | 2026-12-17 |
| B67 | Addon clash finder never names the addon in game: stack lines come as [Interface/AddOns/X/File.lua]:N, so our own hook lines were read as Cinematic's code and no clash was ever found or handed over | forever, retail | Fixed in v2.1.60 (30071362), no player reported it | 2026-12-16 |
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
