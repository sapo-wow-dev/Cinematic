# What of the game's own UI work the replay bench plays

2026-12-02, session "Simulator: bench first". The question behind it (the
user, after about 8 Stormwind runs for one turning-lag bug): "why is it so
hard to save that data in a simulation and make fixes based on that."

The list below is made by a tool, not by reading: `Tools/sim/coverage.lua`
plays every recording and lists every hook Cinematic sets (hooksecurefunc and
HookScript), on what, where in our code, and how often it ran in each
recording (with how often the recording had the game make the call). A hook
on the game's work that never ran anywhere is something the bench can't
answer questions about. Run it again after a new recording or a new hook:

```
python -I Tools/offline/run.py Tools/sim/coverage.lua            # every Forever recording, ~1 min
python -I Tools/offline/run.py Tools/sim/coverage.lua --all      # Cinematic's own hooks too
```

How the bench plays the game's UI: it doesn't run Blizzard's Lua. The game's
frames are stand-ins (Tools/sim/blizzard/forever.lua's map, or the
recording's), and what Blizzard's code did to them comes from the recording:
shown changes, status bar values and colors, alpha, positions, and calls to
the game functions and frame methods Cinematic hooks
(Tools/sim/recorder/SimCore.lua `HOOKED_FUNCTIONS`, `HOOKED_METHODS`,
`HOOKED_BAR_METHODS`). So a gap is one of: the recorder didn't write it, the
stand-in didn't do what the game does with it, or no recording held the
situation.

## Fixed in this session

| Gap | What the game does | Bench before | Now |
|---|---|---|---|
| OnShow / OnHide never ran | A frame's OnShow runs as it comes into view (shown, with every parent shown), OnHide as it goes, the frame first, then its shown children (engine; the order and parent cases probed by `/cine debug simhere`'s first step) | Show and Hide only set a flag: Cinematic's ~160 OnShow/OnHide hooks and its own frames' scripts never ran | `Tools/sim/blizzard/scripts.lua`. The tooltip's OnShow hooks (Core.lua, Camera.lua, TeleportVision...) went from 0 to 24 and 48 runs in the two fight minutes |
| IsVisible ignored the parents | Visible = shown up the whole parent chain | IsVisible was IsShown | scripts.lua |
| Movement keys not written | Core.lua hooks MoveForward/Backward, Strafe, MoveAndSteer, TurnLeft/Right Stop, Start/StopAutoRun, ToggleRun; the tooltip's GameTooltip_SetDefaultAnchor | Not in HOOKED_FUNCTIONS: walking or strafing set nothing off on the bench | Added; `Tools/offline/simcoverage.lua` now fails when a game function Cinematic hooks isn't written |
| Keys the test pressed for you | simcalturn turns the camera with MoveViewLeft/RightStart | Written as Cinematic's own calls and left out: the turning minute ran none of Cinematic's MoveView hooks (0 runs) | `Core.asPlayer` writes them as the game's |
| The tooltip over a unit | `GameTooltip:SetUnit` (Core.lua's hook) | Not a written method: 0 runs in every recording, though cities are full of it | `SetUnit` in HOOKED_METHODS |
| Frames Cinematic hooks but doesn't fade | The cast bars (player, target, focus: Blizzard's CastingBarMixin shows them with SetShown on a cast's events, fills them with SetValue each frame, and fades them out with an animation group), extra action / zone ability buttons, the XP bars, the tooltip's health bar, UIErrorsFrame | Not mapped: no stand-in, no shown changes, their OnShow/OnEvent/OnUpdate hooks (Frames.lua 16708-16710, QuestItemButton.lua 660, XpLeft.lua, TooltipParts.lua 1551) never ran | `Core.EXTRA_ROOTS` maps them in every new recording. The fade-out's alpha is the animation's, in C: not written |

Already done elsewhere: the nameplate layout pass (SetUnit -> ApplyFrameOptions
-> UpdateAnchors, Blizzard_NamePlateBase.lua) by "Simulator: camera turning
and plate churn"; the game's standing-still garbage by "Simulator: match the
game's standing-still numbers".

## Still not played (by size of what it would answer)

Each line: the hook (where we set it), why it never runs, and what would fix it.

1. **The recordings older than these changes** hold none of the above: every
   recording made before 2026-12-02 23:00. `ask.py` says so per question. A
   `simhere` run in each situation replaces them.
2. **Chat typing**: the edit boxes' OnTextChanged, OnTabPressed, OnArrowPressed,
   OnEnterPressed... (UI/Chat.lua, SlashComplete.lua). No recording types.
   Worth a recording only for a typing question.
3. **NPC windows**: QuestFrame and GossipFrame SetPoint/SetAlpha (Visions/QuestTalk.lua
   2903-2904), C_GossipInfo selects (Camera/QuestCam.lua 1168), AcceptQuest and
   the quest steps (QuestCam.lua 1165). No recording talks to an NPC. A
   `simhere` at a quest giver would cover it if the minute includes the talk
   (that needs hands: say so in the queue note).
4. **Objects the bench doesn't have at all** (the stand-in's catch-all stub,
   "absent" in the report): C_ChatInfo.PerformEmote (Camera.lua 1611),
   TalkingHeadFrame:PlayCurrent (TalkingHeads.lua 65), EventToastManagerFrame:DisplayToast
   (CardMoments.lua 149), the Settings list's CreateCategories (Options.lua 3204),
   C_Container.SortBags (HunterAmmo.lua 132), the talent/inspect frames
   (TalentCalc.lua, TalentLink.lua), PetFrame's UpdateHappiness (Frames.lua 9341).
   Each needs a stand-in only when a question is about it.
5. **Edit Mode** (ShoulderCam.lua 4551, Layouts.lua 1182) and **the game's
   Settings** (CVars written through C_CVar.SetCVar by the player): never
   opened in a recording; the bench writes settings itself.
6. **The minimap's zoom and pings** (UI/NodeSweep.lua 766-845, Frames.lua 9435)
   and **the gamepad bar** (Frames.lua 10102): not recorded; the bench plays
   mouse and keyboard.
7. **WorldFrame OnSizeChanged** (ShoulderCam.lua 3936): a window resize; not
   played.
8. **Code never reached** (`unset` lines, ~470): hooks in features the
   recordings' settings leave off or addons not loaded (Support/), set only
   when a page opens. `--toc CinematicDev.toc` and saved settings reach more.
9. **Widget sets, raid markers and NPC titles in recordings before
   2026-12-03 06:00**: from then on, the recorder writes them:
   - each unit's `raidTarget` and `tipLine2` (its tooltip's line 2, once per GUID)
   - once a second, the four widget sets UI/Tracking.lua walks, the prey
     quest and the prey widget types (`"widgets"` facts, SimCore.lua LookWidgets)

   The bench plays them (`GetRaidTargetIndex`, `C_TooltipInfo.GetUnit`,
   `C_UIWidgetManager`, `Bench:WidgetEnum`). An older recording has none of
   them: no marks, no titles, no sets. On here-1203-0524 that leaves "frames
   pass: death and minimap" at 0 on the bench, against the game's 5.07 KB a
   call.
   - q4ba5 timed that part call by call: all of it is the prey hunt check's
     walk of 58 widgets, 19.4 KB a forced call, once a second.
   - On here-1203-0629, which has the sets, the bench makes 7.00 KB a call
     against the game's 6.63 (held by simgarbage).
10. **GameTooltip shown, in recordings before 2026-12-03**: the recorder noted
   a show under a call it took for Cinematic's own and didn't write it (fixed
   in SimCore.lua's ShownCheck, held by simcalibrate). here-1203-0524 has 6
   "hidden" lines and no "shown" one, so UpdateTooltip and the tooltip fade
   never run on the bench there. On here-1203-0629: 0.152 against the game's
   0.265 a call (held).
11. **Plates refresh step on here-1203-0524**: a third of the game's. That
   recording has no NPC titles, and the titled NPCs' service kinds are part of
   the step: 0.021 KB a call there, 0.031 on here-1203-0629, which has titles.
   - The bench's `LEVEL` was nil until 2026-12-03, so every untitled NPC read
     "<Level 90>" (0.271 a call).
   - here-1203-0629's header kept only the game's top 30 rows, so its own game
     number is known only as under 0.096. simhere keeps every row from now on.

## What the bench still can't count

- Blizzard's own UI Lua: what our calls set off in it (a SetPoint into a
  layout chain) isn't run, except the plate layout pass. The game's work for
  our calls is estimated per call kind from `Tools/sim/callcost.lua`
  (measured in the game by simcalturn).
- Animations (alpha fades, the cast bar's fade-out): in C, not written.
- The camera and your position: played from snapshots, not simulated.

## Ask the bench first

```
python -I Tools/sim/ask.py "is Cinematic slower turning in a crowd since HEAD~3?"
```

It picks the recordings that hold the situation, says what it can't answer
(from this file) and which recording is missing (with the queue command for
`/cine debug simhere`), then runs compare.py and garbage.lua. Checks:
`python -I Tools/offline/simask.py`, `python -I Tools/offline/run.py Tools/offline/simcoverage.lua`.
