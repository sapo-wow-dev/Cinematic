# On but unchanged costs nothing: probe, audit, plan

Draft 2026-12-03, waiting for the user's OK. The user's request (2026-12-03): "if I have styling on but
everything defaulted to game, that should have no effect on performance. I want this mentality applied
everywhere."

## The rule

Today's gate is the page switch: **page off = no cost** (2026-11-25, `perfgatesmatrix`,
`stylehooksmatrix`, `quietloopsmatrix`, `loopsoff`). The new layer:

> **On but unchanged = off.** A page whose switch is on, but whose every setting is at the game's
> (Style: every look "game" or "general" with General at "game"; other pages: every tick off, every
> row empty or "Always"), costs exactly what the part left out costs. That means no hooks, no events,
> no loops, no tickers, no per-plate or per-tooltip work, and no garbage.

The working name is **inert** (page on, nothing changed). Hooks can't be taken off, so every feature
follows one pattern:

1. **One cached answer per page:** `ns.PageChanges(page)`. It is true when anything under the page
   differs from the game's. It is rebuilt only when a setting is written, a profile loads or a theme is
   picked (`ns.Signal("SettingsChanged")`). It is never worked out per call, so reading it costs one
   table lookup.
2. **Install on first need.** Hooks, events, loops and tickers are set the first time
   `PageChanges` turns true, never at login.
3. **Rest after.** Once `PageChanges` goes false again, the page puts back what it had changed, once.
   Its hooks then return on their first line (`if not live then return end`), and its events and
   loops are unregistered.

## The probe

`Tools/sim/inert.py` (built 2026-12-03) drives `Tools/sim/inert.lua`. It plays one recording on the
replay bench three ways:

- **leftout:** the part left out. This is the floor.
- **off:** the master switch off.
- **inert:** every page and tab switch on, and nothing changed (Style keeps its defaults with theme
  "game"; the other hubs have the ticks under their pages off).

It then lists everything **off** and **inert** add over the floor: hooks set, events kept, loops run,
tickers left, jobs (counted runs and KB a second; the bench's clock only ranks them), and the game's
functions read. PASS means nothing is added.

```
python -I Tools/sim/inert.py --hub style,visions,atmosphere,cameras --scenario calibrate-city-forever,calibrate-quest-forever --case off --ref HEAD --save Tools/audits/inert-<date>-forever.txt
```

- `--ref HEAD` runs the addon as last committed, for a checkout another session is mid-edit in.
- The bench patch is small: `bench.lua` now remembers where each event was registered (`_simRegAt`).
- The first full run is saved in `Tools/audits/inert-2026-12-03-forever.txt` (retail:
  `-retail.txt`).

### First run (Forever, recorded city and questing minutes, bench numbers)

| hub | off adds | inert adds | biggest inert cost |
|---|---|---|---|
| Style | 96 events, 18 hooks | 98 events, 33 hooks; quest minute 27 → 63 KB/s | unit frame dress (11 KB/s, `UnitStyle.lua:2641` timer), combat text, tooltip bar hook |
| Visions | 213 events, 10 hooks | 233 events; city 12 → **1396 KB/s** | Heal Vision plates tick (`HealVisionFrames.lua:1404`, 664 KB/s): a tick turned off widened it, see below |
| Atmosphere | 4 events, 7 hooks | about +2.5 KB/s | update tick steps (tint, music) |
| Cameras | 170 events, 69 hooks | city 11 → 25 KB/s | update tick `IsCameraOffHere`, custom triggers ticker, scripts loop, director |

Retail (recorded city minute) gives the same pattern:
- Style off: 103 events, 18 hooks.
- Style inert: 105 events, 32 hooks, 9.5 → 13.8 KB/s.
- Visions inert: 11.8 → 18 KB/s. The 1396 KB/s Heal Vision figure is Forever's only.
- Cameras inert: 11 → 24.5 KB/s.

**Every hub fails both cases.** So even "page off = no cost" holds only for the work the old matrices
looked at. Registrations and hooks still cost a call each time they fire.

The Heal Vision figure needs a careful look before any fix. "Ticks off" may have switched off a tick
that narrows it (for example group members only), which would make it busier, not quieter. So the
probe's "inert" for Visions needs a real definition per page (step 1 below).

## The audit (5 read-only passes, cross-checked with the probe)

Costs are estimates from the code unless the probe measured them. They are ranked by what they cost in
play.

### Every hub: the shared machinery

1. **Frames pass with every HUD row at Always** (`Frames.lua` `ns.UpdateFrames`, Core.lua:4736).
   - Today it walks about 170 entries 2 times a second outside CineMode (1.6 to 3 ms each), and runs
     a full pass on each of 30 wake events in CineMode. The ledger measured 7.8 passes a second in
     fights.
   - The 5 s frame scan also hooks frames: cast bars, SetAlpha, detached parts.
   - Nothing asks "does any row fade anything?".
   - Fix: a cached `ns.AnyRowFades()` that gates the pass, the scan, `GroupHandled` and the wake
     events.
2. **Camera director with every trigger off** (Director.lua:164, :206).
   - Today: a guard every frame, a decision 4 to 30 times a second, and 20 wake events.
   - Fix: `ns.AnyCameraWanted()` that stops it.
3. **CVAR_UPDATE refit** (Effects.lua:6239). It refits the world covers and adds a `C_Timer.After` on
   every CVar write in the game (about 20 a second while a camera script runs). Fix: filter by the
   CVar's name.
4. **FadeDetached** `SetIgnoreParentAlpha` hook on 13 widget kinds (FadeDetached.lua:300). It reads a
   debugstack per call even with nothing faded.

### Style (the user's example)

The game's look is also a **fresh install**: `styleGeneral`, `tooltipStyle`, `minimapStyle`,
`irStyle` and the cast bar pages all default to on. So these costs are paid by default.

1. **Plate cast bars** (PlateCastStyle.lua:1414, :927, :1392).
   - Every plate's cast bar gets 5 hooks and a per-frame OnUpdate.
   - Every cast event runs a full Apply (about 40 `StyleLook` reads and about 25 widget writes).
   - Every color the game sets makes a garbage table.
   - `state.on` is always true.
2. **Unit frames** (UnitStyle.lua:2654 → :2641, :2924).
   - An all-game bar counts as "plain", so every color the game sets queues a full `DressFrame`
     0.2 s later. With a target of target shown that is about 5 dresses a second.
   - Each target change runs 12 dresses.
   - Measured on the questing minute: 11 KB/s plus 6 KB/s from the timer.
   - It also **writes** to the game's frames at the game's look: `DressBarText` (:1062) caps the bar
     numbers' size, and `SoftenForecast` (:1670) sets an alpha.
3. **Raid frames** (RaidStyle.lua:218, :335).
   - The health SetValue hook runs on every member's health change (`gsub` + 2 `StyleOn`).
   - A full Dress runs on every compact frame update, with 6 `{key=}` tables from `RecolorOf`.
   - It writes `SetDrawLayer` on the game's fill.
4. **Combat Text Style** (CombatTextStyle.lua:101, :2546, :1923, :2678).
   - `On()` ignores "By = game", so OnHit and OnLine run for every hit on 40 plates and every log
     line.
   - KeepLog forces filtered combat-log events on.
   - The 2 s loop rewrites 6 CVar sets. With "game" it writes the game's numbers **on** over the
     player's own setting. This is a behavior question and needs the user's OK.
5. **Quest tracker** (QuestTrackerStyle.lua:415, :340). Every tracker redraw walks it 7 deep, with 2
   closures and 2 tables per frame. It does this **with the page off too**: `Plan()` is nil but the
   walk still runs.
6. **Tooltips** (TooltipStyle.lua:387, :265).
   - About 3 Applys per tooltip shown, each with a region table and pcall closures.
   - The bar hook makes `{r,g,b}` per set.
   - `tooltipBarHeight = 8` is set on the game's bar. It is not checked whether that is the game's
     height.
7. **Interface Recolor, Damage meter, XP bar, Swing timer** (InterfaceRecolor.lua:641,
   DamageMeterStyle.lua:219/223, XpBarStyle.lua:300/323, SwingTimerStyle.lua:117).
   - Full walks on every ADDON_LOADED and a 1 s ticker forever.
   - `SetFontObject` on the game's texts on every show.
   - All of this **with the pages off too**. They do nothing while `styleTheme` is "game".
8. **Plate health and layout** (PlateHealthStyle.lua:465, PlateLayout.lua:1318).
   - 5 to 8 game reads per plate added before deciding there is nothing to do.
   - A permanent `RefreshList` hook on every aura frame, with Style off too.
   - Measured: 1 to 1.4 KB/s each in the city.
9. **Smaller ones:**
   - Personal resource bar hooks: a `{r,g,b}` per set.
   - `PersonalManaCost`: 9 events, its Trace string built before the check, with `manaAfterCast`
     off.
   - `UnitAuraLift` keeps running after the shape goes back to game.
   - Self Text's 2 s loop.
   - The Bubbles 0.5 s loop.
   - The Action Bar `UpdateDividers` hook, page off too.
   - MirrorTimerStyle acting on the parked breath bar.

**Defaults that are not the game's look**, so "page on at defaults" isn't inert for them:
`bubblesEdge` "thin", `rollBarTexture` "flat", `questItemOutline` 1, `combatText*By` and `selfTextBy`
"ours", `plateNameFarStep` 0.8 (holds the game's plate scale CVars), target marks (arrow, purple),
`bubblesOffTop`, `chatPeek`, `tooltipFadeTime`/`tooltipFullAfter`, `plateHideTipHint`.

### Visions and Atmosphere

1. **Quest Talk follower loop** (QuestTalk.lua:2711): every frame while the page is on, even with no
   talk open.
2. **Heal Vision** (HealVisionFrames.lua:827, :312): 5 unit events for every unit and the
   CompactUnitFrame hooks, page off too. Its plate tick also needs the probe finding checked.
3. **Quest log reread on every cast** (QuestMobs.lua:634, QuestItemButton.lua:599): no gate, so every
   cast after a bag or quest update rereads the whole log.
4. **Kill streak CLEU** (CardMoments.lua:1341): about 28 compares per log event before
   `CardOn("streak")`, page off too.
5. **Emote Vision** (EmoteVision.lua:2734): with no moments ticked it still reads auras, scans after
   fights (80 pcalls) and builds roster tables.
6. **Teleport Vision** (TeleportVision.lua:329, :430): an every-frame loop with no cast, and a closure
   per cast with the page off.
7. **Mouseover and plate events** (CardMoments:1331, QuestMobs:711, EmoteVision Spotted): 3 files on
   about 33 events a second in a city, whatever their pages say.
8. **Tint at strength 0 or "none"** (Tint.lua:1073, :1002): a full pass 5 times a second, plus a table
   every second. Death Vision's pass runs under it (:1092).
9. **Vitals with the edges off** (LowHealth.lua:2212): a full Update on every health event.
10. **Music** (Core tick, Music.lua:752): a full `UpdateMusic` 5 times a second with every music row
    empty.
11. **Combat Vision near-boss OnUpdate** (CombatVision.lua:1279): every frame in any instance, page off
    too.

### UI and Camera

- **CooldownMissing** 0.25 s ticker, page **off** too (CooldownMissing.lua:508).
- **Cooldown numbers loop** with every row "untouched" (Frames.lua:11465).
- **Tooltip Show hooks:** Chat.lua:1467, TooltipParts.lua:1483 (a `hiddenBars` table per tooltip, page
  off too), Camera.lua:1430 (a closure per tooltip).
- **ChatCopy AddMessage hook** with `chatHistory` off.
- **Bubbles CVars** loop with every kind shown.
- **Seat watcher**: a table per right-click (Camera.lua:1497).
- **QuestCam** `GLOBAL_MOUSE_DOWN`.
- **`HoverProbe`** with nothing faded.
- **`SyncSwitches`**: a table every pass.

## The plan

One build, one test run, one commit, as the user's rules ask. Every fix gets an audit card and a
matrix cell, since some change behavior (the audit skill).

1. **Define "inert" per page, as data.** Each page declares its game values once:
   `ns.GamePage(switch, { key = gameValue, ... })`.
   - Most Style pages can take their `DEFAULTS` plus "general" → General.
   - The defaults listed above that aren't the game's get their real game value.
   - Visions and Atmosphere pages name their ticks and rows.
   - `inert.lua` reads this table instead of guessing ("ticks off"). That fixes the Heal Vision false
     lead and makes the probe exact.
2. **`ns.PageChanges(switch)`** in StylePages.lua/Core.lua. It is cached per switch, rebuilt on
   `SettingsChanged`, profile load and theme pick, and cost is one lookup.
   `ns.StyleOn(key)` stays as it is. A new `ns.StyleLive(key)` = `StyleOn and PageChanges` is what the
   runtime code asks. The pages and previews keep asking `StyleOn`.
3. **Shared machinery first** (it pays in every hub): `ns.AnyRowFades()` for the frames pass, scan,
   `GroupHandled` and wake events; `ns.AnyCameraWanted()` for the director; the CVAR_UPDATE name
   filter; the FadeDetached `Caller` skip.
4. **Style, in the audit's order:** plate cast bars, unit frames (`later.styled` set only when a view
   changes something; no `DressBarText`/`SoftenForecast` writes at the game's look), raid frames,
   combat text (`On()` asks `By`), quest tracker, tooltips, recolor/meter/XP/swing, plate health and
   layout, the smaller ones. Each follows the install, rest and put-back pattern.
5. **Visions, Atmosphere, UI:** the top items above, each gated on its own tick or row instead of the
   page.
6. **Garbage on the way:** `{r,g,b}` per set, `{key=}` per Recolor, closures per tooltip, the
   `SyncSwitches` table. Fill in place or hoist.
7. **Tests:**
   - `inert.py` joins `Tools/prerelease.py`'s offline list, with every hub, both cases, both clients,
     PASS required.
   - A new `inertmatrix.lua` (audit kit) pins, per page: inert, then one value changed (it works),
     then back to game (it rests after one put-back).
   - The old page-off matrices stay.
8. **One in-game confirmation:** a `/cine debug perf` step (Dev/PerfTest.lua), "inert". Before the fix
   it records the game's profiler ms a frame and garbage with every Style page off. It then records
   them again with every Style page on at the game's look, the settings put back after. The two must
   match within noise.

**Questions for the user before building:**
- Combat Text Style with "By = game": should "game" mean let go (the player's own CVar setting stands),
  instead of writing the game's numbers on?
- Should the not-game defaults listed above stay as they are (pages on at defaults keep their small
  cost), or become the game's?

**Performance of the plan itself:**
- `PageChanges` is worked out only on a settings write: about 8400 keys walked at most, a few ms, never
  per frame.
- Every runtime check it adds is one table lookup.
- Expected saving at the game's look:
  - every Style hook and event above;
  - the frames pass with no row fading (1.6–3 ms a pass, 2 to 8 a second);
  - the director's decisions;
  - on the bench's questing minute, Style alone goes from 63 back to about 27 KB/s.

## As built (2026-12-03)

Decisions taken (the questions above went unanswered when the build began):
- Combat Text Style with every "By" the game's lets go: no CVar written, the player's own setting
  stands.
- Defaults that aren't the game's stay as they are: Combat Text and Text on You default to "ours", so
  on a fresh setup they're live; emote moments and Bubbles Style likewise.

What changed from the plan:
- Step 1 and 2 became one shared kept answer, `ns.SettingsGate(compute)` (Core.lua), not a
  `ns.GamePage` table: each part asks its own "is anything of mine changed or picked?", worked out
  again only after `ns.BumpSettings()` (a profile, a page, a theme, a test) or while the settings
  window or Style Studio is open, and once as it closes. Every hot-path check is one stamp compare.
- Settings written outside the menu (a `/run CinematicDB.x = y`) are seen at the next bump or
  `/reload`; the player workaround always ends with `/reload`. Tests that set `ns.db` by hand call
  `ns.BumpSettings()` (combattext*, scriptwatchermatrix).
- The probe (`inert.lua`) saves what a fresh install writes first (the migrations' done-flags, not the
  profile picked): without them step 30's Combat Text tree move took `combatTextHealBy` away as an
  old `combatTextHeal...` key, and combat text read "ours". A page is a switch over others that's on
  by default (Shoulder Cam, off by default, is a feature). Cameras' "nothing picked" turns every
  scene row off through the page's own setter.

Cards (each with its matrix, `python -I Tools/audit.py card <card>`):
`Tools/audits/2026-12-03-inert-{frames-camera,plate-styles,unit-styles,combat-text,misc-styles,ui,visions,atmosphere}.md`.

The probe at the end, KB a second on the replay bench (left out -> off -> on with nothing changed):

| Hub | City (Forever) | Questing (Forever) | City (retail) |
|---|---|---|---|
| Style | 6.72 -> 6.85 -> 7.25 | 9.80 -> 9.89 -> 9.88 | 6.58 -> 6.64 -> 6.65 |
| Visions | 6.50 -> 6.85 -> 6.92 | 9.71 -> 9.89 -> 9.88 | 6.40 -> 6.64 -> 6.65 |
| Atmosphere | 6.78 -> 6.85 -> 6.92 | 9.79 -> 9.89 -> 9.88 | 6.64 -> 6.64 -> 6.65 |
| Cameras | 6.58 -> 6.85 -> 6.92 | 9.13 -> 9.89 -> 9.88 | 6.56 -> 6.64 -> 6.65 |

(The first run's floors were higher, 12 and 27: its saved files lacked the done-flags, so every
migration ran in every case. Style inert on the questing minute was 63 then.)

Left: events and hooks still registered that return at once or are rare (666 rows over all cases;
`inert.py` lists them), and four tickers or loops in `Tools/sim/inert-known.txt`, each with its why.
Prerelease runs `inert.py --gate` on each client's city minute: FAIL over 1 KB/s above the floor, or
a loop or ticker that file doesn't list.
