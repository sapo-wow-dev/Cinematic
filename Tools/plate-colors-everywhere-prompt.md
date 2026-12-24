# Plan: Nameplate Style colors work in and out of CineMode by default

Paste this into a fresh session. It asks for a plan only. Change nothing until
the user says OK.

## The case

A player set Nameplate Style's Colors so players' names show in their class
color (`plateKindColor_friendlyPlayers` = class, the name's Color = "Same as
the bar"). In a fight the names go back to the game's default blue. They come
back once CineMode returns after the Calm Timer. The player expected class
colors to hold everywhere.

## What is known (checked in code, not in game)

- `Plates/PlateIcons.lua` `Wanted("KindColors", cinematic)` gates Default's
  colors by the Nameplate Style "Show in" row (`platemark:show`), the same row
  as Smart's marks. The header comment (line 5) says: "Outside CineMode only a
  row's Always counts; in it, the rest of the row too."
- Line ~63: `if not cinematic then return false end`, after the Always check
  (`ns.AlwaysTickOn`). `cinematic` is "CineMode is on now"; fights turn it off.
- `ns.PlateKindColoursWanted(cinematic)` is read in `ns.UpdatePlateParts`
  (`Plates/PlateParts.lua` ~5105), eased at the CineMode fade times.
- The row's Always is `targetArrowAlways`, default false. Its tooltip:
  "Shows everywhere, in and out of CineMode, so the other columns don't matter."
- `ns.TargetMarksShowRow` (PlateIcons.lua ~238) says "When the marks and their
  colors show on the plates." Nothing warns that fights turn the colors off.

## Not known (find out, do not guess)

- The row's default ticks. No default was found, and with nothing ticked the
  code would show the colors nowhere, even in CineMode. That does not match the
  player's report, so find where the default lives, or what the player ticked.
- Whether the same gate also hides the Colors' other users: the Quick theme,
  the bar color, the border, and Smart's marks (they share the row).
- What happens in the Calm Timer after a fight, and when plates are forced or
  forbidden (dungeons, retail).
- Both clients: WoW Forever and retail.

## Goal

Colors from Nameplate Style's Colors part (Default's colors) show in and out
of CineMode on new installs and after Reset. They are not tied to the Show in
row's CineMode ticks. The Show in row keeps governing Smart's marks.

## Hard rules for the plan

- **Existing players keep their settings.** No update changes a current
  player's settings or saved profiles unless migrated on purpose. Say for
  every case whether it changes for existing players. A change that does
  needs a migration (Migrations.lua) or a new default for fresh installs
  only, and the release notes must declare it.
- **Performance.** `UpdatePlateParts` runs every frame the plates update. Say
  how often the new code runs, what it allocates, and which APIs it calls.
  Prefer the cheaper design. State the cost in the plan and measure it with
  Tools/sim or Tools/perf if it could add up.
- **One name per thing**, American English, short tooltips, label
  capitalization. If the row or tooltip words change, keep every client and
  translation in step (no translations until release).
- Where a setting goes in the menu: ask before moving anything.
- Plate look level out of CineMode stays as the user decided (memory:
  plate-look-level-outside-cinemode). Read it before designing.
- Tests: a self-running `/cine debug` kit test (ns.TestKit.Define) that
  covers default settings, class colors set, then plate color read in
  CineMode, in a fight, in the Calm Timer, and out of CineMode, with the
  gamepad flag set. Run offline checks first (Tools/offline). Queue it with
  Tools/testqueue.py. Do not ask whether to write it.
- No phases: plan the whole change, one test run, one commit.

## What to hand back

1. Where the row's default ticks come from, and why the player sees colors in
   CineMode.
2. Two or three designs (for example: Default's colors ignore the row; or the
   row gets a default Always for the colors only; or a separate switch), each
   with who it changes among existing players, the cost per frame, and the
   files it touches.
3. A recommendation, the migration or default plan, the tests, and the What's
   new entry if it is a player-facing feature.
4. A draft reply to the player.
5. Questions for the user, if any, first.

Stop there. Nothing is built until the user says so.
