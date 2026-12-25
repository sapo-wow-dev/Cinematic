# CineMode settings, one card: plan (nothing built)

Status: plan + mock, 2026-12-25. Mock: `Tools/cinemode-one-page-mock.html` (built by `cinemode-one-page-mock-build.py` from
the `.src.html`). No `.lua` changed. The user asked for the whole card, with no switches on the Settings and CineMode tabs.
Line numbers are from the working tree on that day.

## The ask

The CineMode settings page is convoluted. Redo it as one card like Craft Vision's. Think Apple.

## What is wrong today (read in the code)

- 9 controls for about 4 decisions: three fade sliders, three controls for the Calm Timer.
- **The tab switches barely work.** Of the settings on the CineMode tab only `hiddenAlpha` asks its switch (`Frames.lua:18451`).
  Fades, the Calm Timer, Start in CineMode and Cast fade are read straight from `ns.db`. So are all the Exit CineMode boxes.
- **Exit CineMode has two systems:** 12 boxes, or a Show in row that replaces them (`exitByRow`).
- **Three settings with no control** still count: `revealOnCast`, `revealOnDrag`, `returnDelay` (15 sec).
- The Calm Timer's tooltip says CineMode "comes back" after it. By default CineMode stays on in fights, and the timer is how
  long the combat frames stay up.

## The page

Cinematic > Settings > CineMode. Tabs: CineMode, General, Profiles, Keybinds, and Unloaded only while a part is left out.
The tabs and the picture stay put, the card scrolls. One line open at a time. Explanations are tooltips.

| Line | On it | Under `>` |
|---|---|---|
| Start in CineMode | Switch | - |
| Fade speed | Quick, Normal, Slow; "Custom" when the numbers match none | Fade in, Fade out, In a fight, Start with your cast |
| Opacity while hidden | Slider | - |
| After a fight | Slider, 0 = "Right away" | End early when healthy (no `>` at 0) |
| Turns off in | What's on, in words; "Nothing" | 12 switches in two columns, the two Moving sliders while Moving is on, + Your own rule |

- **Start with your cast** hides while Turns off in > Fights is on: it does nothing then, as today's greying says.
- **Casting** and **Dragging something** join the 12 only for a player who has them on, so they can be turned off. Nobody else
  sees them.
- An opened line that runs past the edge moves to the top of the scroll (the card kit's `spec.opened`).
- **Picture:** the lake scene with a small UI. CineMode / In a fight / Off fade it at the player's own times. The eye plays a
  whole fight, the wait after it cut to about 2 sec. In a fight shows the player, target, action bar and minimap, the frames
  that are up in fights by default; with Turns off in > Fights on, all of it.

## How the controls map to today's settings

No setting is renamed, so shared codes, `/cine find` ids and the profile parts keep working.

| Control | Settings |
|---|---|
| Fade speed | Writes `fadeInTime`, `fadeOutTime`, `combatFadeInTime`. Compared within 0.05, as sliders save fractions |
| Quick / Normal / Slow | 0.5, 0.5, 0.1 / 1.5, 1.5, 0.2 (the defaults) / 3, 3, 0.5. Decided |
| After a fight | `calmTime` |
| End early when healthy | `calmEndsAtFull`. `calmFullAfter` and `calmEndsAtFullPet` lose their controls; saved values still count |
| The 12 switches | `stayInCombat` and `stayWithWindows` (stored the other way round), the eight `offIn*`, `revealAtNPCs`, `offWhileMoving` |
| Your own rule | The `cine:exit` row, its Always `cineExitAlways`, and `exitByRow` = the rule counts |

**`exitByRow` changes meaning: from "instead of the boxes" to "as well as the switches".** The checks that skip the boxes go
(`Core.lua:3139`, `3147`, `3151`, `3384`, `3843`, `3869`, `3982`); `ns.ExitRowOn` (`3143`) stays as it is.

- **+ Your own rule** opens the rule editor on the same row as today and sets `exitByRow` once the rule says something. Cancel
  or an empty rule leaves it off. The line then shows the rule; its x turns `exitByRow` off.
- The editor's target is local to `UI/GridRows.lua` (`Target`, used at `:657`). It needs a small way in, not a copy.

## Existing players: the same on screen

One step in `Migrations.lua` (`cinePageV1`), over the live settings, saved profiles, reset points, backups, deleted profiles'
backups and older shared codes. Same shape as `ns.EffectPagesForOld` (`Migrations.lua:9592`), with each profile's own base.

| They have | What happens |
|---|---|
| The Show in row in use (`exitByRow` on) | Boxes count for nothing today. All 12 written off, so only their rule counts. Boxes they had ticked underneath are lost: they weren't doing anything |
| The boxes in use, old ticks on the row | Nothing written. `exitByRow` stays off, so the row still doesn't count |
| CineMode tab or Settings tab switched off | `hiddenAlpha` written to 0, as they see it. Rows with their own opacity keep it |
| Settings tab switched off | General's own switch written off too: Minimap Glow Helper asks it (`MinimapButton.lua:62`) |
| Exit CineMode tab switched off | Nothing: its boxes never asked it |
| Their own fade numbers | Nothing: shows "Custom" |
| Pet or healthy seconds changed | Nothing: still count |

- Then `tabOn:CineMode:settings`, `tabOn:CineMode/settings:1` and `:2` are cleared from every store.
- **The trap: tab switches are saved by number.** With Exit CineMode gone General becomes tab 2 and would read Exit's old
  switch. General gets `switchId = 3` (`ns.PageTabsBelow` has it), so its key stays `tabOn:CineMode/settings:3`.
- Older shared codes: `ns.CinePageForImport` in `Profiles/Share.lua`, with the next `defaultsSince` date free at build time
  (20270101 is taken).
- Players on an older version who import a new code with both a rule and switches on get only the rule. Accepted.

## Work, in this order

1. **The card inside a tab.** `ns.CardPage` was made for a whole page: its picture is pinned to the page's canvas
   (`PinTop`, `Options.lua:2033`) and its page switch is needed (`P.On`). The Cinematic page's tabs sit in the part that
   scrolls. So the CineMode tab gets its own small scroll page under the tabs, as the hubs shown in this page have
   (`canvas.hubHolder`), and `spec.key` becomes optional (none = always on). No framed box round this tab: the card is the
   box. **Prove this first**, with the card empty; the rest depends on it.
2. **Core:** `exitByRow` as above. The Why window: "Exit CineMode: %s is ticked" (`ns.CineOffReason`, `Core.lua:4016` on) takes
   the new names, and "(Back into CineMode after)" goes from its waiting line, as no control has that name.
3. **Migration and Share.lua**, with the matrix below, before any control writes the new meaning.
4. **The page**, in a new file `UI/CineModePage.lua` (both `.toc` files; always loaded). A two-column switch list goes in
   `UI/CardKit.lua` as a part. The old controls go from `Options.lua:8362-8600`, the hidden ones too.
5. **What hangs on the old page:**
   - Every setting stays recorded for Reset page, those with no control too. The section names "Exit CineMode" and "Allow
     outside CineMode" stay in the records: the profile parts look settings up by them (`ProfileModules.lua:264-267`, `782`).
   - Tabs used by number: `subHosts[3..6]`, `SubPick(4..6)`, `searchFormerPage` (`Options.lua:8329-8630`).
   - No switch on the Settings tab: the `ns.TabContainer` call at `Options.lua:8650` goes. `noSwitch` on the CineMode tab.
   - Search and `/cine find`: the old names find the new lines ("Calm Timer", "Exit CineMode", "Combat fade in time").
     `ns.OpenSettingByKey("calmTime")` opens After a fight (`UI/WhyPanel.lua:1625`), an `offIn*` key opens Turns off in.
   - `LazyPageDefaults.lua` rebuilt by its tool.
6. **Words:** `docs/guides/cinemode.html`, `cameras.html`, `flight-cam.html`, What's new. Translations at the release. The
   Calm Timer keeps its name elsewhere (rules, Why window, camera pages); After a fight's tooltip names it.

`Options.lua`, `Core.lua`, `Migrations.lua`, `LazyPageDefaults.lua`, `Share.lua` and `UI/CardKit.lua` hold other uncommitted
work today. Start once that is committed.

## Performance

- In play: the checks for `exitByRow` go, one table read fewer in each of seven places. No new per-frame work, event or garbage.
- One case costs more: a player with a rule **and** switches has both looked at. The row's look is today's, once a tick.
- The page is built when first opened. The picture is drawn on a change; it loops only while a fade or its eye plays, and
  stops when the page hides.
- The migration runs once ever, with one base per saved profile.
- Measure: the page's build time and memory before and after, in the Menu Lab.

## Tests

- **Offline matrix, old code against new (`cinepagematrix.lua`, both clients).** Saves: boxes or row in use x each box x the
  three tab switches x opacity 0 / 30%. Asked in each: is CineMode on in a city, dungeon, raid, battleground, PvP, party, raid
  group, fight, just after one, moving, with a window, with an NPC. Also the opacity drawn and the Glow Helper. Must be 0
  changed. The same through a saved profile, a reset point, a backup and an old shared code.
- **Offline page test (`cinepage.lua`):** every control writes its setting and shows it; the presets and "Custom"; the rule
  added, cancelled, removed; Casting and Dragging shown only when on; General keeps its own switch.
- **Existing tests whose expectation changes, each needing the user's OK:** `exitrow.lua` (boxes set aside, greying),
  `hiddenalphatabmatrix.lua` and `hiddenalphalinkmatrix.lua` (the tab's switch), `Dev/ExitRowTest.lua`,
  `Dev/FindTabsTest.lua:382`, `Dev/KeybindSwitchTest.lua:91`. `exitrowtick.lua` and `calmhealthymatrix.lua` must pass
  unchanged. `combatshownhold.lua` and `rulewalk.lua` set `exitByRow` or the row too: run both.
- **Before the commit:** `Tools/upgrade-check.py`; `build.py --menu forever` and `--menu retail`, then `--menu-changed`;
  `Tools/addon-kit/rulewalk.py`; luacheck.
- **One game run per client**, hands off, every view with a shot beside the mock: the card, each line opened, a rule in use,
  "Custom". Plus the real UI: Fade speed Slow fades a frame over 3 sec, and Turns off in > The open world takes CineMode off
  and lets it back.

## For the user to decide

- **The 15 sec wait** after a game window closes (`returnDelay`) still has no control. The plan leaves it as it is.

## Decided

- Quick is 0.5, 0.5, 0.1 sec and Slow 3, 3, 0.5 (fade in, fade out, in a fight). The user, 2026-12-25.
- Building waits until the other uncommitted work in the shared files is committed (the user, 2026-12-25).
- No switches on the Settings and CineMode tabs (the user, 2026-12-25). An exception to "every tab is a container". General
  keeps its switch.
- The switch at the page's top stays a pause until it's flipped back or a reload. Start in CineMode is the lasting one.
