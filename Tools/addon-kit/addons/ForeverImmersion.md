# ForeverImmersion

Version read: v1.12.1 (_forever_, the latest on CurseForge, project 1702985, 2026-12-06), 2026-12-10 (code read, not yet proven by a run). WoW Forever only (toc 16001; also lists 120100/120105).

## What it is
A UI fader: it fades the game's HUD while you walk the world and brings each part back by situation (fight, target, mounted, resting, idle, hurt, bags, spellbook, hotkey, instance, casting, moving). The same job as CineMode's HUD fading, on the same game frames.
- Its built-in elements and the game frames each fades (ForeverImmersion.lua:32-45): action bars (MainActionBar, MultiBar*, StanceBar, PetActionBar, PossessActionBar, ExtraActionBarFrame...), micro menu and bags, MinimapCluster, PlayerFrame + PetFrame, TargetFrame + FocusFrame + TargetFrameToT, PartyFrame + CompactRaidFrame*, BuffFrame + DebuffFrame, ObjectiveTrackerFrame, chat (ChatFrame1, its tab, GeneralDockManager, chat buttons, every ChatFrameNEditBox), XP/rep bar, cast bar, DurabilityFrame + VehicleSeatIndicator + TalkingHeadFrame.
- Custom elements by frame name, two on a new install: `DamageMeter` and `PersonalResourceDisplayFrame` (:104). Players add more with `/fi pick`.
- When MinimapCluster has faded to 0 it also Hide()s the Minimap, and Show()s it again as the cluster comes back (:403-411), unless `minimapBlips`.
- "World rows" (:771-777, :974-1050): names over heads (15 UnitName* CVars) and health bars (nameplateShowAll/Enemies/FriendlyPlayers/FriendlyNpcs, and it scales nameplateMin/Max/Selected/NotSelectedAlpha mid-fade). Ticked in every column on a new install, so they only change when a player unticks them.
- Hide chat bubbles (`hideBubbles`, off by default, :91): sets chatBubbles / chatBubblesParty to 0.
- Its only named frame: `ForeverImmersionEditor` (/fi edit's on-screen editor, :2368), a window.

## How it fades (why it fights us)
- One OnUpdate fader (:562) steps every managed frame to its target alpha and remembers what it last set (`lastSet`).
- If a game frame's alpha differs from what it last set, it writes its own back at once (:459-463, "Blizzard reset it... put ours back"). Another addon's frame added as custom is yielded instead (:454-458), but game frames never are. So any other writer on those frames (CineMode) and it trade alpha every frame: flicker.
- Defaults (:64-77): idle shows minimap, party, tracker, chat, zone text; fades the rest. Two-stage fade (dim to 0.3 for 5 s, then 0).

- Proven in game, run qd5bc (2026-12-10, Forever, it alone with Cinematic, CineMode on, idle): in 6 s MinimapCluster made 25 alpha turns (0-1) and BuffFrame 39 (0-0.8): the flicker. ObjectiveTrackerFrame and MainActionBar sat at 0 (both want 0), ChatFrame1 at 1 (no turns). With our HUD's Enable Page off: 0 turns. With its fading off (/fi toggle): 0 turns, and CineMode took all five to 0. PlayerFrame wasn't watched (not known why; the test now logs it).

- Support/ForeverImmersion.lua proven, runs q9fc6, qe594, qdff2 (2026-12-10, Forever): without the yield 21 turns; Theirs 0 and none of its frames ours; its fading off 0; Ours 14 parts ticked, after the reload 0, back to Theirs our ticks gone and 0 (after the keep-alpha fix: q9fc6 had 3, one blink each). PlayerFrame's alpha reads secret on every read on Forever. On Ours, a single rise now and then is CineMode's own (qdff2: BuffFrame up by Cinematic, mouse not on it).

## How a player starts it
- No installer: on at login (`enabled` true, :81). Settings: Options > AddOns > ForeverImmersion, or `/fi`.
- `/fi toggle` turns all fading on or off (:3030); `/fi edit`, `/fi pick`, `/fi elements`, `/fi profile <name>`.
- Each element has "Don't fade" (`leaveAlone[key]`, :108, :2060): "never faded (another addon handles it)".
- Saved: the live settings are the character's (`FI_DBC`, :1080-1096), profiles account-wide in `FI_DB.profiles`.

## Set up for a test
- by code: it's on by default. Off -> `SlashCmdList.FOREVERIMMERSION("toggle")` (flips `FI_DBC.enabled` and applies it). The recipe turns it on this way and back off after.
- by code: fading off for a step -> the same toggle.
- by hand: nothing, out of combat with no target (the idle column).

## Surprises
- Hides the Minimap itself, not only the alpha: our minimap logic and the Nearby Dots sweep see "the minimap is hidden" (seen in a player's /cine log, 2026-12-10).
- Its chat edit box keeps the game's alpha as a ceiling (:425).
