# Nameplate Style's Default tab, rebuilt: plan + test ledger
Goal: the page players see first shows the game's own nameplate (as the Look panels and Combat Text now do), with
the theme pick and Customize up front instead of a wall of theme tiles and a button at the bottom.
Code: Options.lua (the Default tab: the 4-plate preview ~12640-12990, Plate theme + Customize ~13002-13040),
Plates/PlateCopy.lua, Plates/PlateThemes.lua (ns.MakePartThemeStrip, ns.PlateThemeList), Plates/PlateRowLook.lua.
Builds on: Tools/tests/plate-preview-match.md (the game plate copy, proven on Forever 2026-11-23).

## What's there today (user, 2026-11-23: "I don't like how we show all the themes and the customize button is
## hidden at the bottom")
- A hand-drawn preview: four small drawn plates (Hostile, Neutral, Friendly, Player) dressed as the picked Smart
  Style row (the grid's Look buttons and plate clicks pick it; a grid row hovered lights its plate), all four always
  casting the same yellow bar, health moving, the row's opacity and width moved to.
- Under it, every plate theme as a tile (16+, ns.MakePartThemeStrip), a note on the pick, then Customize (opens the
  Default row's Look panel).

## The plan
1. The preview on the game's plate. Four ns.MakeGamePlate copies, one per unit kind, closer together and a bit
   larger, each dressed by the real-plate code for the picked row (ns.StylePlateBar with the row's look, the name
   look, the cast style), the row's mark (target arrow) on each. Kept from today: Pick(id) / Hover(id) / a plate
   clicked opens its row, the row's colors where it paints the bar / name / border, its opacity and width (Forever:
   the width the client takes), the gentle health movement (the bar's value). Retail and a failed build: today's
   drawn plates (as the other previews).
2. One State dropdown under the four (the same list as the Look panel's: Target, Focus, Casting, Can't interrupt,
   Marker, Elite, Aggro, Debuffs), on all four at once; starts with Casting. Kept with the Look panels' pick.
3. Plate theme, under the preview, one row (user's pick, 2026-11-23): a Theme dropdown (each entry its name and its
   bar swatch, the current one ticked; Follow General first) and Customize beside it, then the one-line note. The
   tile grid goes from this page. Pointing at an entry shows it on the preview before you pick (the "Preview: not
   saved" way the Look panel does: entry:SetOnEnter / SetOnLeave), the pick on click.
4. Name Style has the same tile wall for name themes (Options.lua ~11915): same change there? The user's call
   (asked after this lands).

## Tests
- Offline: Tools/offline/gameplate.lua grows a case for the 4-plate preview (four copies, dressed through the real
  code, Pick/Hover, the State dropdown on all four, retail and failure keep the drawn plates); a check that the
  theme dropdown lists every theme (ns.PlateThemeList) and picking one sets plateTheme and refreshes; the page
  builds in tools/offline lazyaudit and modules.
- In game: extend /cine debug platematch (kit) with a step that opens Nameplate Style (ns.OpenOptions) in its
  states (page switch on and off; Style loaded): the four game plates shown, each state through the dropdown (one
  shot per state, preview on screen), the Theme dropdown and Customize visible near the top with r:Overlaps on
  both, a theme picked through the dropdown and seen on the preview (shot), Customize opens the Look panel; a grid
  row's Look button picks its row on the preview. Hands off. The earlier steps stay proven.

## Built (2026-11-23, uncommitted)
- Options.lua: the Default tab's preview draws four ns.MakeGamePlate copies when all four build (else the drawn
  plates), dressed by ns.DressGamePlateForRow; click / hover / opacity / width / health kept; a State list at its
  bottom-left (250 tall where the game's plates can stand in). Theme list (ns.MakePlateThemeDropdown) and Customize
  on one row under the preview, the note under them; the tiles only without the dropdown template.
- PlateThemes.lua: PlateThemeNow/Bar/Extras take a theme key (a preview's pointed-at theme); MakePlateThemeDropdown.
- PlateHealthStyle.lua: ns.StylePlateBar(plate, look, theme): a preview plate can carry that theme.
- PlateRowLook.lua: ns.MakePlateStateDropdown (shared with the Look panel preview), ns.PlatePreviewStates,
  ns.TogglePlatePreviewState, ns.DressGamePlateForRow.
- Offline: Tools/offline/gameplate.lua (the page built: four game plates dressed through the real code, State list,
  a theme pointed at not saved, the Theme list's 20 entries, a pick saved and the plates refreshed, the row of
  Theme + Customize) and Tools/offline/platematch.lua (the new stylepage step). Style demos, lazyaudit both
  clients, platecopyevents: pass.

## Run 1 (handed over 2026-11-23): `/cine debug platematch`, the stylepage step new, hands off

## Crowd control and timers (2026-11-23, user: a Forest Spider's plate showed a root, 10, right of the level box)
- That's the game's CrowdControlListFrame (auras C_Spell.IsSpellCrowdControl; enemy NPCs, per the aura display
  CVar; NPCs never show the loss of control slot). The preview hid it (debuffs only). Added: a "Crowd control"
  state (a root in that row), and every fake aura now has a duration and a time left (the game counts down auras of
  a minute or less), renewed before running out. Offline checks: each list filled on its own, timed, renewed.

## What else the game's plate draws that the preview doesn't (audit of Forever's code, 2026-11-23)
From the game's own option lists (NamePlateConstantsDocumentation) and Blizzard_NamePlates / CompactUnitFrame:
| Part | Game's option / trigger | Preview now |
|---|---|---|
| Health text: % and/or value on the bar | Info display: Current Health Percent / Value (healthBar LeftText/RightText) | no |
| Cast target name beside the spell | Cast bar display: Spell Target (CastTargetNameText) | no (pretend cast has none) |
| Important cast glow | Cast bar display: Highlight Important Casts (ImportantCastIndicator) | no |
| "You're its target" glow on the cast | Cast bar display: Highlight When Cast Target (CastTargetIndicator) | no |
| Channel, interrupted ("Interrupted"), failed casts | cast bar's own states | no (cast and can't-interrupt only) |
| Rare, rare elite, world boss marks | Info display: Rarity Icon (star, silver, gold) | elite only |
| Threat: progressive glow, flash, or health bar in threat color | Threat display: Progressive / Flash / Health Bar Color | the red glow only |
| Grey bar for a mob tapped by others | CompactUnitFrame tap-denied | no |
| Skull for a much higher level / boss | level box highLevelTexture | no |
| Smaller "simplified" plates (minions, minor mobs, friendly players/NPCs) | Simplified types | no |
| Interact / quest icon over the plate (your soft target) | SoftTargetFrame icon (the game's cursor icon; Forever's quest "!") | no |
| Off-screen arrow icon | behindCameraIcon | no (hidden on purpose) |
| Shields and incoming heals on the bar | heal prediction / absorb pieces | no (hidden on purpose) |
| PvP marks (flag carrier...) | PvP classification, battlegrounds only | no |
| Widgets (progress bars some NPCs carry) | WidgetContainer | no |
| Plate style (Modern, Thin, Block, Health/Cast focus, Legacy, Classic) | nameplateStyle | YES, by itself (laid out from the live options) |

## The batch, built (2026-11-23, user: "add the batch"), uncommitted
All through the game's own code (read in the Forever export), each as your game settings show it:
- Health text: the copy's bar has a real-looking total (2400); the game's own UpdateTextDisplay shows percent and/or
  value as your Info display setting says. No state: always as a real plate.
- Cast: Channeling (SimulateCast channel, draining as the bar's OnUpdate runs a channel), Interrupted (cast, then
  the bar's own HandleInterruptOrSpellFailed 1.2 s in, every 3.5 s), Important cast and Casting at you (the cast's
  own flags: the glows and your name as its target, as your cast bar settings show them).
- Rank: Elite, Rare, Rare elite, Boss (one at a time; the game's marks as your Rarity icon setting shows them; a
  boss: the skull in the level box).
- Threat: Aggro and Pulling threat (explicit threat 3 / 1, the game's own pieces: the glow with Progressive, the
  flash with Flash, the bar in the threat color with Health Bar Color; enemies only, as the game).
- Tapped (the game's grey), Quest giver (the soft target's quest icon, as your soft target icon settings show it).
- The State list grouped: Selected, Cast, Rank, Threat, More; either/or sets kept one at a time; cast details turn
  Casting on, Casting off takes them off.
- Test: each state checked against what your settings say should show (a part your settings hide counts right
  when it's absent); the preview and page steps lost their proven mark (their code changed); compare stays proven.
- Offline: gameplate.lua checks every new part (each game call, the threat colors, the either/or sets, the
  interrupted loop on pretend time); platematch.lua runs the test with the plates' update loops driven.

## Run 11 (2026-11-23 08:10): 66 pass, 4 fail
- Fails: "Casting at you" glow never on (the cast bar's highlightWhenCastTarget flag unset: its setter reads the
  unit; now set from your setting) and Tapped (the grey was there, 0.8999 read as a float: the test now compares
  with a tolerance), each on both previews.
- The user: the page's lower plates sat on the State list (now placed by their bottoms, clear of it), and the crowd
  control row overlapped the level box (the game places it right of the box in its layout; laid out before the
  box showed: UpdateControlAnchors again when the box is shown; rule forever.plate.crowd-control-row).
- Shots: every state right but Interrupted (shot after the game's fade: the test now times it to the next cut).
  Aggro, Pulling threat and Quest giver show nothing with your threat and soft target icon settings: right.

## Run 12 (2026-11-23 08:21): 70 pass, 0 fail
- Every state on both previews as your settings draw it, the cast glows, the tapped grey, Interrupted caught in
  its shot, the crowd control row right of the level box. The user: the page's upper row's debuffs cut off at its
  top. Fixed: the page preview 300 tall (was 250), rows 104 apart; the test now checks the debuff row's top inside
  the preview on both previews (offline: skipped, no real layout).
- Run 13 (2026-11-23): 71/1. The 300 never took: the shared fitter (StylePages.lua FitPreview) sizes every
  preview to the screen's shape, ~201 tall on a 3440x1440 screen, so the upper row's debuffs ran 32 over the top
  (the new check caught it). The user also asked for the State list outside the preview. Fixed: FitPreview keeps a
  preview's minHeight (230 here); the State list on its own row under the preview; the plates lower (LOW 10) and
  not zoomed by the fitter (noAutoFit in game mode). The test checks the State list sits under the preview.
- Run 14 (2026-11-23): 72/0, the debuffs inside; the user: the right column's crowd control icons cut off at the
  preview's right edge (a plate's CC sits right of its level box, ~180 past the frame's middle vs ~104 left of it),
  and "this test testing everything is costing me a lot of time". Fixed: the columns centered on a plate's whole
  width (GAME_W 290, SHIFT 38); a CC-inside check for plates 2 and 4. Proven and left out of a plain run: the
  preview and page steps, the page's off pass, theme hover, Customize and 17 of its 19 states (debuffs and crowd
  control stay: they reach past the plate). Offline platematch now runs a plain pass too.
- Run 15 (2026-11-23): the user, before reading it: "make the previewer just one big plate but add the dropdown
  for unit back ... the same previewer in both here and the style panel". Built: the page's preview holds the
  Look panel's previewer (ns.MakePlateRowLookPreview, all points on the preview): one game plate, scale up to 1.6
  (fits its debuffs under the top and its whole width, CC included, 38 right of its frame's middle), its own Unit
  and State lists and Scene pill; the four plates, the State row under the preview and the backdrop button gone
  on Forever (retail keeps the drawn plates). The previewer takes holder.kind (the grid's picked row),
  hoverTheme (the Theme list's pointed-at theme), gameScale and gameShift. The test: each unit with casting,
  debuffs and crowd control checked inside the preview, the lists covering nothing, the theme on the previewer.
- Run 16 (2026-11-23): 14/0, plain run ~17 s. The page preview 606 x 201, the plate at 1.6; all four units'
  debuffs (top 742 of 761) and crowd control (right 1811 of 1887) inside; the Unit and State lists cover nothing;
  the theme hover on the previewer with its "Preview: not saved". Shots clean. Only fix: the step's title.
- Full run (2026-11-23): `/cine debug platematch full`, 81/0/0, 53 shots, no errors. Every step and state on the
  page's previewer as your settings draw it (interrupted, marker, boss shots looked at); the compare step too.
- After it, the user: "its not really centered". The plate sat 38 left for its crowd control icon; centered on
  its bar now (as the game's), the scale kept so the icon (180 right of the middle) still fits. Plain run to confirm.
- Run 17 (2026-11-23): 14/0, centered on its bar; committed bdc70d4. Then the user: "center this better" (the
  plate sat low, the room over it empty) and, on the Look panel, "give more space" (its debuffs touched the top).
  Fixed: the page's plate body (cast bar to name, 0-58.3) in the middle of the room over its lists, scale to fit
  its debuffs (to 89.1) under the top, minHeight 240 so 1.6 still fits on an ultrawide; the Look panel's previewer
  18 over its debuffs (height plateLift + 89 + 18; was the frame's 85 + 6).
- Run 18 (2026-11-23): `platematch 2 4`, 53/0. The Look panel's debuffs 18 under its top. The page's plate was
  centered on cast bar to name, so with debuffs on they filled the top (4 from it) and left a gap under the cast.
  Fixed: centered on what it shows, to its debuffs' top when they're on (it moves as Debuffs is ticked; the
  previewer's own State list now redraws the page, holder.onStates), scale fit for debuffs, minHeight 210.
- Run 19 (2026-11-23): 14/0, the preview 607 x 210 at 1.6; debuffs 13 under the top on every unit; shots: centered
  with debuffs on (debuffs to cast bar) and with Casting only (name to cast bar).

## Questions
| # | Question | Answer | From |
|---|----------|--------|------|
| Q1 | Several game plate copies at once: any cost or clash (four from one template, each Quiet)? | open (one per preview so far) | run |
| Q2 | Can a dropdown entry's hover drive the preview (the Look panel's "not saved" preview)? | YES: menu entries take SetOnEnter / SetOnLeave (Blizzard_Menu/Menu.lua:758, MenuTemplates.lua:341) | game source, Forever export |
| Q3 | Layout tab: an arrow nudge, the options left open, a fight: do movement and casting keys reach the game in it (the key frame hidden on PLAYER_REGEN_DISABLED), and do the arrows nudge again after? Does a held arrow still repeat-nudge? | open | Tools/audits/2026-11-25-plate-layout-fight-keys.md |
| Q4 | A layout saved, Nameplate Style off, /reload, then Nameplate Style on: do live plates take the layout within a second (and let go within a second when turned off)? | open | Tools/audits/2026-11-25-plate-layout-switch-back.md |
| Q5 | Cast bars tab: pointing at Look from's "Its own look" (not clicked): the preview stays as saved and plateCastStarted_PLATE stays unset? | open | Tools/audits/2026-11-25-style-editor-hover.md |
| Q6 | Reset > Everything in Style with a unit frame and a raid group on Its own look: both follow Default on screen right after, the next Reset counts 0 for them, Undo gives their look back? | open | Tools/audits/2026-11-25-style-reset-own.md |
| Q7 | A change on Nameplate Style, then a profile switch with the page open: the footer's Undo/Redo words gone at once, and nothing to undo? | open | Tools/audits/2026-11-25-style-undo-profile.md |
| Q8 | Name Style's Reset menu (and Range Hint's page): its last row reads "Everything on this page (N)", no "This frame" or "Everything in Style"; picked with a Tooltips look changed, the Tooltips look stays? | open | Tools/audits/2026-11-26-style-reset-scope.md |

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|

## Look C (2026-12-11): every tab's stage across the page, part cards, settings card; Smart rows as cards
Code: Style/StyleThemes.lua (ns.LOOK_C, ns.RoundBox), Style/Studio/Studio.lua (part cards, lookC box, one column
<700), Style/Studio/Editor.lua (ValueText, PartSummary), Plates/PlateRowLook.lua (ns.LookCStage, ShowKind),
Plates/PlateQuickPage.lua, Plates/PlateLayoutPage.lua, Style/PlateCastStyle.lua, Options.lua (Default tab, Smart
rows/drawers, pill FolderTabs), Style/StylePages.lua.
Offline: Menu Lab forever/retail/gamepad/deDE/ruRU/zhCN: 0 new findings on these tabs vs main (PageShots now reads
scaled frames in page units). Not on the stand-in: real sizes, the game plate copy, the sticky pin.

| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| L1 | Each tab's stage across the page, 274 tall, the plate's bar inside it? | forever | YES (382-386 of 426 wide, 274 on all 5) | run qb86d |
| L2 | Part cards and the settings card under the stage, over nothing, inside the page, names whole? | forever | YES on Default/Quick/Auras/Cast Bars; Layout keeps its Part list (no cards, by design) | run qb86d |
| L3 | The stage held at the top when scrolled (sticky) on each tab? | forever | YES since qcb51 (TryPin): every tab pinned at once; Layout and Cast Bars held at 0.5 under the path line, the rest never pass the top. Before: NO: never held (Auras, Layout, Cast Bars scrolled 107-339; trace only "release"). From the code: since 42e35940 (2026-12-05, icon row gone) the hub's corner over the view is ~6 px tall, CornerScale < 0.1, so no Style page holds. Numbers logged next run | run qb86d |
| L4 | Default popped out: the plate inside the window? | forever | YES | run qb86d |
| L5 | Colors lines move the stage to their kind? Not your kill: no sample (known, stays put) | forever | offline yes, tapped stays | offline run |
| L6 | Smart: rows rounded cards, one gold; a row's drawer opens rounded, its editor in look C inside it, names whole? | forever | YES, but the drawer's settings card 7 px past its right edge (shot): margin 14 -> 4 in a drawer, checked next run | run qb86d |
| L7 | Each tab holds still (no shake)? | forever | YES | run qb86d |
| L8 | The Nameplate Style tabs as pills under Interface > Nameplates > Style (the row of looks)? | forever | YES on all five | qe06e, qcb51 |
mockplates (the side-preview checks) skips under look C: lookc replaces it.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qb86d | 2026-12-11 | stylestudio lookc | L1 L2 L4 L5 L6 L7 | L3 sticky: never held, a design call (where to hold it now the icon row is gone); test fixed: Layout's Part list, drawer card edge, sticky numbers |
| qd1fb | 2026-12-11 | stylestudio lookc | L6 drawer card inside (862 in 863); Layout Part list | L3: Default held at 0.5 over the page's view; Quick/Auras/Layout/Cast Bars had NO pin (the other session's StylePages PinSpot work, changed again mid-run). The page also now sits under Interface > Nameplates > Style with square folder tabs (another session's move): pills not applied there. The "no pin" line now FAILs |
| qe06e | 2026-12-11 | stylestudio lookc | L8 pills under Interface > Nameplates > Style: YES on all five | L3: Quick/Auras/Layout/Cast Bars still no pin after a 1 s wait (Default has one). q7377 (sticky session, 0 fail) logs "no preview showing" for a page without a pin, never fails: these tabs unproven there too |

## Reevaluation before run 4
- Broke: "the pin is made a frame after show" (the sticky session's word) didn't hold here: no pin a second later, on 4 of 5 tabs, opened by ns.OpenOptions under Interface > Nameplates > Style; Default got one the same way.
- Unknown: which of PinParts' needs fails (stackSpot, a ScrollFrame above it, a hubSearch hub above that, visible at its OnShow); whether a fresh OnShow makes the pin (then: OnShow never fired as shown, the tab switch); whether it then holds under the path line at 0.5, nothing over it, back after; whether anything differs when opened from the Style hub instead.
- Covers: run 4's lookc logs every PinParts need per tab, shows the preview again and logs if a pin came; if one did, the scroll check runs on it (held, under the path line, shot). Not covered: the Style hub route (OpenOptions picks the page's hub itself).
| q073c | 2026-12-11 | stylestudio lookc | L3 cause: Quick/Auras/Layout/Cast Bars have every PinParts need (stackSpot, ScrollFrame, hubSearch hub, visible, shown) but no pin until the preview is hidden and shown: its OnShow hook never ran as the tab came up. Shown again: pinned; Layout and Cast Bars held at 0.5 under the path line (top 613, view 617, shots). Auras's FAIL was the test (range 61, stage still in view): now "held once past the top" | the OnShow gap: the sticky session's StylePages.lua fix |
| qcb51 | 2026-12-11 | stylestudio lookc | all: 112 pass 0 fail; pins made at once (no probe lines), Layout/Cast Bars held under the path line; shots reviewed | none |

## Page tab styling session (2026-12-11): Nameplates' first row folder tabs, no backing; Default's editor missing
L9: Show, Icons and Style folder tabs, only the looks row pills; no solid ground under the page (mockSolid gone): YES on Quick, Auras, Layout, Cast Bars (q4133, shots reviewed; committed 9ec7c16e, 5c4761dc).
L10: Default's editor missing after ns.OpenOptions("Nameplate Style") (passed in qcb51 09:32): open.

| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q4133 | 2026-12-11 | stylestudio lookc | L9 YES on 4 tabs | L10: Default "its editor shows" FAIL, no detail logged |
| q082c | 2026-12-11 | stylestudio lookc | L10: not slowness (none after 6 s); page made, Studio frame, LOOK_C all true | crashed in the probe: a host is a table (h.holder is the frame), h:IsShown nil. Wasted (test-bug) |
| q6d7b | 2026-12-11 | stylestudio lookc | L10: the plates host's holder shown, not visible; first hidden parent 4 up, a 665x560 frame with .content (Default's page canvas) | which page shows instead; offline the hub picks Default's canvas after Layout, Nameplates or Quick (scratch run): not reproduced there |

## Reevaluation before run 4 (Page tab styling session)
- Broke: "ns.OpenOptions(page) shows that page" didn't hold in game for "Nameplate Style" (Default): its canvas stays hidden, though offline the hub's current tile is Default's after the same calls.
- Unknown: which hub tile and canvas are current right after the open in game, and the settings window's state before it (shown or not, which category); whether HubTab's "already on that page at another tab" skip is what keeps it; what the player sees (no shot of that moment yet); whether any player path hits it (links, search) or only the test's by-name open.
- Covers: run 4 logs, before and right after the open, SettingsPanel shown, ns.HubTileShowing on Default's canvas, and each Nameplates-area canvas's IsVisible with its tile name, then one shot with no backing of what's on screen. Not covered: why the game and the stand-in differ, if the log shows a plain wrong tile, a code read follows.
| qd36d | 2026-12-11 | stylestudio lookc | L10 cause: window closed before; after ns.OpenOptions("Nameplate Style") the Nameplates canvas shows at its Show tab (shot), Default's canvas hidden. Code: OpenOptions' HubTab picks Default, then ns.OpenSettingsCategory shows the left-list line, whose OnShow (menu.HubLine) runs ns.OpenFirstTabs (61dadea3 10:35, 7e096bd8 11:10): the icon's first tab over the page asked for. The stand-in fires no OnShow there: why offline showed Default | fix (OK pending): the line's OnShow keeps the page OpenOptions asked for |
| qacfa | 2026-12-11 | stylestudio lookc | L10 fixed: Default's editor shows after 0.3 s from a closed window (HubTab keeps the asked page, menu.HubLine's OnShow picks it); 122 pass 0 fail; all 12 shots reviewed | none |

## Header row, Quick switch, equal gaps, clipped part cards (2026-12-16, Nameplate style page improvements)
Built: no title row or switch over the stage on the five tabs (a 12 px spacer); Quick has no switch of its own (it shared Default's handlePlateStyle); no Backdrop button on Quick and Auras; per-page lift so every stage sits the same under the pills; part cards clipped at the settings card's line.
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| q841f | 2026-12-16 | stylestudio lookc | 267/0: header row, toggle and Backdrop gone on all tabs (shots) | gaps look uneven; card junction bad (user's crop) |
| q1558 | 2026-12-16 | stylestudio lookc | gap check measured the wrong object (page frame): wasted, test-bug | gaps |
| qe1f8 | 2026-12-16 | stylestudio lookc | gaps from the pills: Default 22, Quick/Auras/Layout 17, Cast Bars 29 | fix built: lifts 5 and 12 |

## Reevaluation before run 4
- Broke: "the part cards' patches (cover + side lines) end clean on the settings card's line" didn't hold: the user's crop shows a 1 px jog in a tab's right edge, a notch where the next tab's left edge stops 3 px short of the line, and a doubled line in the gaps.
- Unknown: whether the clipped cards (box child cut by a clip frame 1 under the tab's bottom, gap strips, legs on their own frame) give straight edges at the user's UI scale; whether the picked tab and the first/last legs still join the card; whether the gap lifts (5, 12) make all five gaps 17.
- Covers: lookc's gap check (all five within 4 of the first tab's) and the new tabs-square check cover the gaps and the structure; the edges themselves only a shot read pixel by pixel (the junction cropped from the Cast Bars, Default and Quick shots). Not covered: other UI scales (one run, the user's).
| q29ae | 2026-12-16 | stylestudio lookc | clipped cards: sides straight, no jog/notch/doubled line (Cast Bars crop); gaps 19/17/17/17/29 | sides ~1.5 px short; Cast lift not applied (stack hangs from its switch) |
| qd3bc | 2026-12-16 | stylestudio lookc | 272/0, gaps 17/17/17/17/16 | line hidden under the tabs (clip 2 under) |
| q2ed8 | 2026-12-16 | stylestudio lookc | 272/0; Cast Bars crop: line continuous under Colors/Spell name, sides meet it | picked tab's right edge ends ~3 px above the line (Bar card) |

## Reevaluation before run 7
- Broke: "the picked tab's sides run down to the settings card's line" didn't hold: its fill patch was full width, so it painted over the tab's own side lines for its last 13 units and they ended ~2 px above the line (user's crop, Cast Bars "Bar"). Also "the first/last tab's side is one line": the leg sat 1 in from the edge, beside the tab's own side, a line 2 thick for ~24 px (user's second crop, right edge).
- Unknown: whether the picked tab in the clip, its patch 1 in from each side and the leg on the edge give a corner joined to the line and a single side line, at the user's UI scale; whether the legFill still covers the settings card's rounded corner under the first/last tab with the leg moved 1 out.
- Covers: lookc's tabs-square check now tests the picked card in the clip, patch inset, leg on the edge; the pixels only a shot read (Cast Bars picked corner, the last tab's right edge, Default and Quick junctions cropped). Not covered: other UI scales.
| q03cf | 2026-12-16 | stylestudio lookc | 272/0; picked corner nearly joined (one corner pixel missing at the line); right tab: edge at 2193 + leg at 2194 doubled above the line, left: leg 1 off the card edge, doubled below it | leg on the card's own column, only below the line; picked tab stubs |
| qc098 | 2026-12-16 | stylestudio lookc | 272/0; picked corner joined (stubs, 2 px tick under the line); leg at the card frame's column, 1 outside its drawn edge: doubled 10 px below the line on both sides | leg 1 in from the card frame |
| q133f | 2026-12-16 | stylestudio lookc | 272/0; left edge single line; right: leg 2 wide beside a brighter overlap with the card's own edge at rows 13-21 under the line; picked corner joined, stub tick ~3 px under the line | leg 20 tall overlaps the card edge; stub 2 low |

## Reevaluation before run 10
- Broke: "the legs end where the card's own side starts": the 20 tall leg overlapped the card's straight edge for its last 8 rows (a brighter bar), and the picked tab's stubs poked ~3 px under the line.
- Unknown: whether a 13 tall leg still covers the card's corner curve (radius 10) with no notch; whether stubs 2 higher end on the line; the 1 px step where the last tab's side meets the card's side (the tab's edge column vs the card's), UI scale dependent.
- Covers: lookc's tabs-square check (unchanged structure) and shots of Cast Bars, Default, Quick, Layout, Auras read pixel by pixel at both edges and the picked corner. Not covered: other UI scales.
| q8622 | 2026-12-16 | stylestudio lookc | 272/0; Cast Bars crops: picked corner joined, no tick; left edge one line; right edge one line, no bright overlap, a 1 px step at the line | the 1 px step at the last tab (scale dependent) |
| q8622 follow-up | 2026-12-16 | stylestudio lookc | queued: junction px log (card, tabs, legs, tab-card difference) | the numbers |
| qaf6f | 2026-12-16 | stylestudio lookc | 272/0; junction px: first tab left = card left and last tab right = card right on all 5 pages (tab-card 0.0 px); legs 1.2 px wide, 1.2 px in (1 unit = 1.2 px here) | the 1 px step is the edge art, not the frames |
| q10ed | 2026-12-16 | stylestudio lookc | 272/0; right edge: tab side and card side in the same pixel columns (2192-2193) on Cast Bars (pixels), Default/Quick/Auras crops one line; a 1-2 px nub of the line past the side at the line row | tuned at one UI scale (1 unit = 1.2 px) |

## Junction at any UI scale (2026-12-16, the user's shot at another scale)
Built: tab boxes use corner 10 like the settings card (the art's edge sits at a fixed share of the corner, so 8 vs 10 put the edges in different pixel columns); the leg is the card's own side strip of the Round art, anchored to the card's side (19.5 tall from 4 above its top, opaque edge color); an unclipped fill strip under the picked tab covers the card's top edge; the first/last tab's base line stops 0.47 units short of the side; lookc logs `edge band px` and a verdict that tab and card edge columns match.
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| q8780 | 2026-12-16 | stylestudio lookc | 277/0; edge band px tab = card on Default, Quick, Auras, Cast Bars; faint line gone; side column 1480 on all, but 2 px gaps at both ends of a 13 tall leg (pixels) | gaps |
| q8eaf | 2026-12-16 | stylestudio lookc | 277/0; leg 19.5 tall: side unbroken left and right on all four pages (pixels) | a 1 px nub of the top line past the last tab's side |
| q08fb | 2026-12-16 | stylestudio lookc | 277/0 (log no longer readable; pixels only): base line inset; nub still in the Quick crop | legLine inset untested |

## Reevaluation before run 4 (junction at any UI scale)
- Broke: "the last tab's top line ends on its side's column" didn't hold: the baseLine inset alone left a 1 px nub at the line row, so another piece (legLine, carried to the frame's side) sticks out; and q08fb's log was gone when read, so its verdicts are unread.
- Unknown: is the nub gone with legLine inset 0.47 units (Quick, Default, Auras, Cast Bars, right end and the left end of a non-picked first tab)? do the edge band verdicts still pass? any other UI scale (not testable here)?
- Covers: this run's pixels at both ends on four pages and its log, read the same turn it ends; other scales are not covered.
| qd731 | 2026-12-16 | stylestudio lookc | 277/0, edge band tab = card on all four pages; side column unbroken both sides (pixels, Default, Quick, Auras, Cast Bars); the top line now ends inside the side's band (column 2194 = 56, 2195 = background) | right side steps 52 to 55 at the line; other UI scales not seen |

## Reevaluation before run 13
- Broke: "the card's top line ends inside the last tab's side": after q08fb a 1 px nub of the line was still visible past the last tab's right side in the Quick crop. The junction fix (776522d6) then inset the first and last tab's top line by 0.47 units, as the base line already was; not run in game yet.
- Unknown: whether that inset removes the nub on Quick, Default, Auras and Cast Bars; whether it leaves a 1 px gap in the line at the tab's side instead; the junction at other UI scales; the middle tabs' stubs (hand-tuned); the brightness step 52 to 55 at the right side.
- Covers: the lookc run (same step as q08fb) with shots of the four pages read pixel by pixel at the first and last tab's sides and the line row. Not covered: other UI scales, the middle stubs.
| q73c9 | 2026-12-16 | stylestudio lookc | 278/0; left side clean; right side: the top line still 1 px into the column past the side on Default, Quick, Auras, Cast Bars (Quick: side col 2193, stub col 2194 on the line row) | right inset 1 unit (RIP) built |
| q19da | 2026-12-16 | stylestudio lookc | invalid: run in a fight (combat true, lockdown true, The Hall of Thanes, party): the options window would not open, Default and Quick editors NOT showing after 6 s (2 fails, 165 pass), Auras/Cast Bars shots not the page; no pixels read | rerun out of combat, outside the dungeon |
| q4ac5 | 2026-12-16 | stylestudio lookc | 281/0, no combat; right side: the line row ends in the side column (2193), col 2194 38 as on the rows above, no stub on Default, Quick, Auras, Cast Bars; left clean | tuned at one UI scale |
