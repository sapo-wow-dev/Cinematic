# Distance unit: yards or meters, everywhere in Cinematic

Date: 2026-12-27. BUILT the same day (passed offline and in game, q57b4; ledger Tools/tests/distance-unit.md). The user: build AFTER the release (v2.1.77 went out that day).
Line numbers are from 2026-12-27: find the names again first.

## The wish

The user, on Range Vision's Distance look ("30-35 yd"): an option to show meters, or detect it by language.

By language is already there: all yard texts are translated in all 9 tables ("m" in de/fr/es/it/pt/ru/ko, 码 / 碼 in
zh), the number the same, not converted. Missing: meters while Cinematic is in English.

## Decisions

- The user chose the whole addon, not only Range Vision ("B plan it", read as this; the plan went back to them so and
  they said to plan it).
- Proposed in that plan, not objected to:
  - Same number, "m" for "yd" (30 yd -> 30 m), as our translations do. Converted (27-32 m) wouldn't match the range on
    the game's spell tooltips.
  - Yards by default. No Auto: the row shows only while Cinematic is in English; other languages have their own unit.
  - The row: Settings page > More, right under Language. Label "Distance unit", choices "Yards" / "Meters".
  - Account-wide, outside the profiles, as `CinematicDB.language` is. It asks for a reload.

## Build

1. `Locales/meters.lua` (new, in both .toc files after `Locales\zhTW.lua`): `ns.METERS = function(L) ... end`, about 60
   `L["%d yd"] = "%d m"` lines ("yards" -> "meters", "%d yards" -> "%d m", "yd/s" -> "m/s", "1 yard" -> "1 meter").
   A function, so its strings go in no table unless Meters is on. Changelog.lua's old entries stay in yards.
2. `Locales/Locales.lua`, the ADDON_LOADED handler, after the language's strings: with no `strings` (English) and
   `CinematicDB.distanceUnit == "meters"`, call it with a setter that does `rawset(ns.L, ...)`. Then `ns.METERS = nil`.
   It must be before the `onLanguage` loop: that's what translates the texts files made as they ran.
3. DONE 2026-12-27 (bug B242, not in v2.1.77): `Camera/AutoCamsPage.lua`'s yards and seconds are functions now, so they
   follow the language and will follow Meters. Check: `Tools/offline/autocamslang.lua`.
4. `UI/SettingsPage.lua`: a line under Language (:393), modeled on `LanguageButton` (:196), shown only while
   Cinematic is in English. `ns.LANGUAGES` is gone by then, so Locales.lua keeps a flag (step 2: no `strings`).
   nil = yards, so no migration.
5. `Options.lua`: a popup of its own next to CINEMATIC_LANGUAGE_RELOAD (:17565): "Distances change after a reload.
   Reload now?"
6. `UI/Find.lua` SYNONYMS (:45): "meters", "metres" and "yards" find the row. `UI/RuleCatalog.lua`'s search words
   ("yards", "yards close"): add "meters".

Not touched: support logs, /cine debug prints, saved values (always yards), the game's own tooltips, Range Vision's files
(`RangeYards.lua` looks its texts up when shown).

## Check first

- `Style/Studio/Frames/FloatingText.lua:87` and `Style/Studio/Frames/RangeLooks.lua:291` also read a yard text before the
  language is set. Not known: whether the page translates its lists again. If not, those whole lists are English in every
  language: a bug of its own.
- `Camera/Shots.lua:44` reads early too, but its OnLanguage translates `fmt` again: fine.

## Performance

Yards: one check at login. Meters: one pass over ~60 texts at login. Nothing during play.

## Tests

- Offline, new `Tools/offline/distanceunit.lua`: English + yards, English + meters, deDE, zhCN. FAILS when
  - a text with yd / yard / yards looked up by a player file has no meters line (a new text can't be missed);
  - a meters line's text isn't in the code any more, or its % formats differ;
  - a yard text is read before the language is set and stays English. How: a `__newindex` on ns that puts a logging
    `__index` on `ns.L` as Locales.lua makes it (as `Tools/offline/locale_english.lua` does); 6 s a run.
  - German or Chinese change with the setting, or show the row.
- `Tools/style-lab/build.py --menu forever` and `--menu retail` (at once), then `--menu-changed`: the new row and texts.
- `Tools/addon-kit/rulewalk.py`, if RuleCatalog's words change.
- `locale_tables.py --new`: the row's own texts wait for the release's translations.
- In game, Forever, ONE self-running kit test (`ns.TestKit.Define`): the row is there, Range Vision's Distance look and an
  Auto Cams zoom slider say "m", then the setting is put back. It crosses a /reload: read how Dev/ReloadPathsTest.lua does it.

## When it's built

- What's new: likely an entry (whats-new skill).
- The ledger line in `Tools/features/requests.md`, B242 (`Tools/bugs.py fixed`), and `distance-meters-reply.md`.
