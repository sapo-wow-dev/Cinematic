# Range Vision: out of the dev copy (2026-12-12, the user OKd it, with one What's new entry)

The user: "no longer dev only", "i dont want this on the default cine welcome
page or anything for now", "user will be able to see it in the menu and turn it
on", and every offline menu test, bug test and kit that must know it's released
gets checked, updated and added to.

Tried first: a pretend player copy (Cinematic.toc plus its four files) loads
clean offline on Forever and retail, Range Vision off, and turns on with no
error. Missing there, as expected: its key and its slot in the Visions list.
Not tried: its pages opened in the player copy.

## 1. Ship it

| File | Change |
|---|---|
| Cinematic.toc | Add Visions\RangeHint.lua, Visions\RangeLooks.lua, Style\RangeHintStyle.lua, Style\Studio\Frames\RangeLooks.lua, in CinematicDev.toc's order |
| .pkgmeta | Drop the four files and the 119 RangeArt pictures from ignore (2 MB more on disk, before zip) |
| Options.lua 4921, 4949 | Drop dev = true (the red X and "dev only") on Range Vision and Range Hint Style |
| Options.lua 25226 | The Toggle Range Vision key: drop ns.isDev, keep "Visions loaded" |
| QoL/MarkerWheel.lua 74, 144 | Drop ns.isDev on its Visions entry and its key's name. notWelcome = true stays |
| Bindings.xml 106-111 | Drop the do-not-package marks round its key |
| Camera/ShoulderCam.lua RowShown | Drop ns.isDev on Range Vision's row under Frames follow you (found while building: players would have missed it) |
| Comments | "dev copy only" where it's no longer true (Options, MarkerWheel, Migrations, Welcome, Core) |

## 2. Stays as it is

- Off in every profile, handleRangeHint = false. No built-in profile turns it on.
- Not on the welcome page (notWelcome), tour or shelf.
- A player whose Visions are left out (closing the welcome page with none on
  does that) has to click Load Visions on Visions > General first, as for every
  Vision.

## 3. Existing players

- Nothing of theirs changes: off, and they have none of its settings.
- A style theme picked before it came: ns.RangeThemeFill gives its colors once
  (fix card 2026-12-12-range-vision-theme.md).
- Tools/upgrade-declared.txt: under v2.1.55, declare what the upgrade check now
  reports for it. The old "isn't in the player copy" reasons are for v2.1.54: left.
- From this release on, a changed default or setting of its needs a migration.

## 4. Tests and kits

### Would fail, or say the opposite of what's true

| Check | Now | Change |
|---|---|---|
| Tools/offline/rangehintplayer.lua | Passes only if players have nothing of it | Turn round: the player copy has its files, pictures, pages, key and list entry; off at first login; not on the welcome page; no red X. Both clients |
| Tools/check-toc.py | Fails if a RangeArt picture would ship | Turn round: fails if a RangeArt picture the code can ask for is missing or left out. Its names are built from parts, so the general picture check can't see them |
| Tools/offline/rangehintrowsmatrix.lua | Its rule (no old HUD row anywhere) still holds | Words only |

### Skip it, or know it as dev-only

| Check | Change |
|---|---|
| Dev/GatingTest.lua:50, Dev/LoadPartsTest.lua:35 | Drop the ns.isDev condition |
| Tools/offline/modules.lua | Its two pages now expected in both copies; comment |
| Tools/offline/stylebacklinks.lua, Dev/HealAurasTest.lua | Comment only |
| Tools/prerelease.py dev_only_files | Read from the two load lists, so a Range Vision change makes the in-game run stale by itself. Nothing to change |
| Tools/bugs.md:52 | Drop "Range Vision (dev copy only) is left out"; its open points become bug lines |
| Tools/errors/known.lua, Tools/features/requests.md | "dev copy" words; the two players who asked (Discipline, stiltzkiin) marked as shipping in this version |
| Memories | Range Vision's "dev copy" notes |

### New

1. Player copy smoke, offline, both clients: load Cinematic.toc, open Range
   Vision and its Style page, every tab and popup, turn it on and off, no error.
   Found by prerelease.py by itself.
2. Welcome: the new player's start and closing the page leave it off; on, it
   keeps Visions loaded.
3. /cine prerelease smoke: turn it on, each look drawn once, off again, nothing
   left on screen and the game's settings back.
4. Menu Lab on the player copy (CINE_TOC): Range pages, Forever, retail, gamepad
   UI and every language with a baseline, then --menu-all on the dev copy. The
   Range baselines are not in git yet: commit them.

### Run as they are

All range*.lua and range matrices (both clients), clicklanding, platelayout, the
Range Vision lab, cvarcheck, padcheck, gamepadcvarsmatrix, loadparts, gatingtest,
lookfeature, upgrade check, luacheck, then prerelease.py. One at a time.

## 5. Words

- Languages: 8 strings missing in Spanish, 9 in German, the two counted; the
  others are done with them in the release step.
- Website: docs/guides/visions.html ("Ten visions" is eleven), reference/settings
  and reference/keybinds; README's Visions list.
- Commit subject for players: what it is, that it's off, where to turn it on.
- What's new entry: one (the user: yes).

## 6. In game

Most is proven on Forever; retail's release step passed 15 of 15 (q590a).

| Open | Client | Plan |
|---|---|---|
| Dying with an enemy targeted: all gone, back once alive | Forever | Not asked for: a "rangedead" log line writes itself when you die |
| The click's landing with Shoulder Cam on and Frames follow you off | Forever | The same run |
| The row popups with Forever's gamepad UI: can the cursor reach them? | Forever | The same run, if the gamepad UI can be on; else ship as not checked |
| Too far and Goes off in a fight | retail | Done: both work, q01b3. A dungeon, raid or PvP not tried |
| A spell with a least range (Charge); a hunter's feign death | both | Offline only: neither character has them |
| A far target showing only its name | Forever | Cause not known, no proof it's Range Vision. A watch logs it in play |
| Classic clients (Era, MoP and the rest the .toc lists) | | Never run there. The code treats them as Forever |

## 7. Performance

Off: it draws nothing; the cost is loading about 7,250 lines, and its settings
pages are built when opened. Measure with loadcost.lua, player copy before and after. On:
its range checks are event driven while standing still; re-run perf rangesplit
only if loadcost or the code read turns something up.

## 8. Order

1. Sections 1, 3 and 4, English only, in one go.
2. Offline checks, then Menu Lab, every changed page looked at.
3. The one in-game run on Forever.
4. Commit only these files. Frames.lua, Options.lua, Core.lua and others hold
   another session's unfinished names work: that lands first or is kept apart.
5. /checkup, then /release, both typed by the user: languages, docs, What's new.

Back out: sections 1's lines go back; nobody's settings are touched.
