# Nameplate Style > Parts: every part shows on the preview

Date: 2026-12-27. Nothing built. The user: build AFTER the release.
Line numbers are from 2026-12-27: find the names again first.

## The problem

The user, on Nameplate Style > Parts: "how do i get debuffs to show?" (screenshot: Debuffs on and pointed at,
no debuffs on the plate). Read in the code, not reproduced in game:

- The screenshot is retail: no Level box, Class icon or Soft target icon rows (`MAKE.parts` shows those on Forever only).
- `StageWants` (Plates/PlatePage.lua:776) asks for debuffs always, and for the part pointed at. But only the copy of the
  game's plate draws states, and `ns.MakeGamePlate` (Plates/PlateCopy.lua:181) gives nil on retail.
- Retail's drawn plate (Plates/PlateRowLook.lua, `MakePlateRowLookPreview`) has a name, a health bar and a cast bar only.
  So Debuffs, Buffs, Crowd control, Raid marker and Elite mark can never show there, and their switches seem to do nothing.
- On Forever all of them but Debuffs show only while pointed at: nothing says so.

## Decisions

- The user suggested the group finder eye on each part. Proposed instead, and in this plan: no eyes. The eye fades the
  window and plays a demo on the real screen everywhere else; here it would mean something else, 11 times.
- No new setting, no new words, no migration.

## Before building (one action by the user)

Retail's own UI code isn't exported here (no `_retail_/BlizzardInterfaceCode`). Ask the user to run
`exportInterfaceFiles code` in retail's console (needs `-console`, as on Forever), then check every game call
PlateCopy.lua makes against it: `Build`, `ApplyOptions`, `Cast`, `SetGamePlateUnit`, `SetGamePlateLevel`,
`SetGamePlateStates`, `Auras`. That settles most of step 2 without a game run.

## What to build (all at once, one commit)

### 1. Parts shows every part that's on (both clients)

`StageWants`, only while `P.view.t == "parts"`: states = casting, debuffs, buffs, crowd, marker. A part switched off is
already faded by the preview (`PartOver` in `holder.Refresh`), so its switch visibly adds and removes it.

Pointing at a row still works, and matters for the parts that can't share the plate:

| Pointed at | Change | Why |
|---|---|---|
| Elite mark | elite on, marker off | the game hides the elite mark under a raid marker |
| Can't interrupt | locked on, casting off | as today: the icon hides, the shield shows |
| Class icon | a player's plate, as today | on players only |
| Soft target icon | quest on, as today | |

Every other view keeps today's states (a part's own page: casting, debuffs and that part).
Check that the marker, crowd control and buffs don't overlap on the 140 px stage, and that the plate stays the same size
as rows are pointed at (`FitPlate` measures what's shown).

### 2. Retail previews use the game's plate

Take out the `ns.isRetail` line in `ns.MakeGamePlate`. Already there: `GamePlateReady` keeps the drawn plate if the build
fails, and logs why once. NOT covered by it: a call that fails later, in `SetGamePlateUnit` / `SetGamePlateStates`. Those
must fall back to the drawn plate too, never raise an error.

Known about retail (Tools/tests/plate-preview-match.md, Q1): the template makes clean in an addon, but at 0x0. Its layout,
the pretend cast and the aura icons are proven on Forever only.

Likely differences to settle from the export: the level frame (players only on retail), `NamePlateScriptBaseMixin`,
`UpdateControlAnchors`, the loss of control slot, the friendly player plate, and `SetExplicitValues`.

What else gets the copy on retail, each to look at:

| Where | What changes |
|---|---|
| Style/CombatTextMenu.lua:696, Style/CombatTextPage.lua:58 | the plate the numbers fly over: its size and place |
| Style/GeneralStyle.lua:93 | General's plate preview |
| Plates/PlateStagePicker.lua:107 | parts can be clicked on the plate; dragging must stay Forever only (`CanMove`) |
| Plates/PlatePageMore.lua:703 | Themes: retail keeps its list of names (pictures are not part of this) |
| Plates/PlateLayout.lua:433 | the measuring plate: must not be built on retail, which has no Layout |
| Plates/PlateQuickPage.lua:80, 872 | reads sizes off the preview's copy: values written on retail must not change |
| Plates/PlateRowLook.lua `SizeCopy`, `FitPlate` | Width and Height on the copy |
| Options.lua:11742, 12047 | `gameCapable` has its own retail check |
| Support/FlareUI.lua:216 | finds our preview plate by `gamePlate` |

If the export or the run shows the copy can't work on retail: draw the five missing parts on the drawn plate instead
(places from the export), and leave `MakeGamePlate` as it is.

### What stays as it is

Buffs, debuffs and crowd control follow the game's own aura options (`UpdateShownState`): turned off there, they stay off
the preview, as on the real plate. "Shows on" in each part is where that's changed.

## Tests

Offline, both clients:
- New: Parts asks for all five states; each switch off hides its frame and on brings it back; pointing at Elite mark and
  Can't interrupt swaps and leaving swaps back; other views' states are the same as before (old code against new).
- New: on retail a copy that fails in Build, Unit or States leaves the drawn plate up with no error.
- Extend `gameplate.lua` and `ctpreviewplatematrix.lua` for retail. Rerun `platepage.lua`, `platestagepicker.lua`,
  `platequick.lua`, `platefitsizematrix.lua`, `platelayoutmatrix.lua`, `combattextpage.lua`, `stylewalk.lua`.
  An expectation that "retail has no game plate" changes on purpose: get the user's OK, as the audit kit asks.
- `Tools/style-lab/build.py --menu forever`, `--menu retail`, then `--menu-changed`.

In game, one run per client: extend `/cine debug platestyle` (Dev/PlateStylePageTest.lua), no new test.
- views: a shot of Parts with everything on, one per part off, one pointing at Elite mark, one at Can't interrupt.
- It reads each part's frame: shown, a size over 0, inside the stage.
- Retail adds shots of Combat Text and General, and the log's "game plate copy not used" line must be absent.
Open every shot. Record the answers in Tools/tests/plate-is-the-menu.md, and the retail recipe as an engine rule.

## Performance

- Real nameplates: nothing.
- Parts: the same one draw per hover or click, with three more aura rows' icons (8 in all), from the game's own pool.
- While a preview is open: the pretend cast's per-frame check (Forever has it today, retail gains it), and the sample
  auras made again every 4 s (8 small tables). Nothing while it's closed.
- Retail builds one plate per preview, the first time it shows. Measure that with the test's cost step.

## Done when

On both clients, opening Parts shows debuffs, buffs, crowd control and a marker with their switches on, each switch adds or
removes its part, and Elite mark and Can't interrupt show when pointed at. A What's new line: ask the whats-new skill.
