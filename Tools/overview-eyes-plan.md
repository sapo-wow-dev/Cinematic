# Eyes on the settings rows: plan

Mock: Tools/overview-eyes-mock.html. Nothing built. Date: 2026-12-18.

Goal: a row that can show what it does gets the welcome window's eye. Click it,
the real screen plays the demo for a few seconds (ns.ShowMe). A row with nothing
to show stays plain: no dead eye.

## How it works (one mechanism, every row)

- One table, row key -> demo key (ShowMe's DEMOS key). A row gets an eye only if
  ns.ShowMeAvailable(demo) says yes, as Welcome.lua's Row does (line ~2960). So
  Visions left out, or a client without Edit Mode, drops the eye by itself.
- The eye button (Welcome.lua's local PlayButton, ~2877) moves to a shared file
  (UI/DemoEye.lua) and Welcome uses it from there. One eye, one name ("the eye").
- It reads ns.ShowMeRunning / ns.ShowMeBlocked for its state: ready, playing,
  greyed. Blocked reason shown in the row's own tooltip/band, not a tooltip of its own.
- Where it shows: Overview rows first, then each feature page's header row.

## Row by row

Exists today (just wire it):

| Row | Demo key | Note |
|---|---|---|
| Shoulder Cam | shoulder | ask-once experimental-camera question stays |
| Auto Cams | camera | |
| Tint | tint | 17 s, the longest; Stop works |
| Letterbox | bars | |
| Audio | audio | 14 s |
| Heal / Damage / Vitals / Roll Vision | heal, damage, vitals, roll | |
| Teleport, Emote, Duel, Death, Card Vision | tele, emote, duel, deathVision, cards | on the Visions list below the scroll |
| Cooldown Manager | cooldowns | greyed unless a level shows the Cooldown Manager |
| Nameplates | plates | |
| Combat Text | combatText | |
| Chat Bubbles | bubbles | |
| Auto-hide UI (header) | fadeUI | |
| Cinematic layout | layout | only where the game has Edit Mode |

Exists, but the row is a choice for you:

| Row | Candidates | Pick? |
|---|---|---|
| Unit Frames | mouseover (a faded frame comes back; greyed unless a level fades frames) or unitStyle (a theme on your real frames) | mouseover fits the row (fading); unitStyle fits its Style tab. Your call. |
| Screen Effects | cameraLook (effects while a camera plays) | maybe |

Would need a NEW demo (not built, size not estimated):

| Row | Idea |
|---|---|
| Personal Resources | bars held back at a fight's start, drained after |
| Party & Raid | the made-up party of Heal Vision, fading at rest |
| Action Bars | bars fading and returning (fadeUI shows the whole UI, not just them) |
| Buffs & Debuffs | none thought of |

Stays plain (no good demo):

- Gamepad Frames: needs the gamepad UI on.
- Weather: its demo was dropped 2026-11-20, it drew nothing without rain or snow in the zone.
- Graphics Boost: it changes game settings; a demo would flip them.
- Range Vision: needs an enemy in range (the offline Range Vision lab covers the looks).
- Quest Vision: no demo exists.

## Open questions (your call)

1. DECIDED 2026-12-18 (user): the eye goes before the icon, like the welcome window.
   A row with none keeps the gap (the name lines up with its card's other names).
2. DECIDED 2026-12-18 (user): fade like the welcome window, with its Stop notice.
   The Settings window fades for demos marked fade=true (the demo gets the window to
   fade, as ns.ShowMe(demo, window, true) does for the welcome). While any demo plays,
   the notice shows at the top of the screen: "Playing <name>", its one line, and Stop
   (Welcome.lua's UpdateNotice, ~688). That notice is built inside the welcome file and
   only shows while the welcome window is shown (`window:IsShown()`): it moves to the
   shared DemoEye file too, shown for whichever window started the demo. Not a child
   of UIParent (the Fading UI demo fades all of that).
3. DECIDED 2026-12-18 (user): Unit Frames = mouseover (greyed with its reason unless
   a level fades your frames). Screen Effects: still open, yes or no.
4. New demos (Personal Resources, Party & Raid, Action Bars): later, one at a time, or not at all.
5. Gamepad UI: a click on an eye with the gamepad menu not known; the welcome window
   has FrameShown/FrameHidden handling, Settings has its own. Not checked.

## Tests

- Offline kit: for every row with a demo key, the eye exists iff ShowMeAvailable;
  none on rows without one; greyed when ShowMeBlocked; no eye left behind when
  Visions are left out. Menu Lab (build.py --menu-all) for the layout: eye column
  does not overlap the name or the control, every page, both placements.
- In game (one kit test, test-gamepad-mode gate set): click each eye, wait its seconds,
  check ns.ShowMeRunning false after and settings unchanged (the demos promise
  "your settings untouched"; the test compares a snapshot).
- Review every screenshot of the Menu Lab and the run.

## Performance

- Eyes are built once, when a page first opens (a button + 2 textures + 2 flipbook
  groups each; about 15 on the Overview). No OnUpdate.
- State is read when a demo starts or stops and when the mouse enters a row
  (ShowMeRunning/ShowMeBlocked are table reads and one check, no tooltip API).
- The flipbook plays only while pointed at or running. Nothing per frame while settings are closed.

## Existing players

No setting changes: no new saved key. The eye only plays demos, which already
leave your settings as they are. A row's eye is not listed in What's new until
the release; new English text (row tooltips) falls back to English until then.

## Changed 2026-12-18 (the user: "when a person mouseovers the row, the eye replaces the icon")
The eye no longer sits before the icon. It is hidden at rest and takes the icon's place (18 px, the icon's) while the mouse is on the row, or while its demo plays; the icon is back when the mouse leaves and no demo plays. A click on the eye plays the demo; a click anywhere else on the row opens the page. The room kept before the icons is gone. No hover on a gamepad: no eyes there. Tests: Tools/offline/overview.lua (the hover block), Dev/OverviewPageTest.lua step eyes (qcf24).
