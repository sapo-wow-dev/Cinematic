# Post-mortem: the first letter of a Russian name became a box (B134)

Reported 2026-12-22 by a player on v2.1.69. Fixed in ccc8436a (next release).

## What happened

The campfire card showed "□есть" and "□ечь" instead of "Сесть" and "Лечь".
`word:sub(1, 1):upper() .. word:sub(2)` cuts text by byte. A Cyrillic letter is
2 bytes, so the first byte alone is not a character: the game draws a box.
Two sites: `Visions/EmoteVision.lua` (`EmoteName`, a Russian client's slash
command) and `Options.lua` (`RowName`, a row label).

## How long, and why it wasn't caught

- The Options.lua site dates from 2026-11-01 (a4008470), the EmoteVision one
  at least from the 2026-11-15 file split: 5+ weeks live. Russian has shipped
  all that time (`ruRU.lua`).
- Every test and every offline lab runs on an English client. A string
  function that is right for ASCII passes every one of them.
- No check looks at how text is cut or cased. The card checks (width, cut
  names) measure size, not whether a character is whole.
- We take no player's saved data from other languages into the tests: the one
  Russian-only input here is the game's own command word, which no stand-in set.
- The player found it and wrote the fix. We had no way to find it ourselves.

## Root cause

A byte-level string operation (`sub`, `upper`, `lower`, `len`) used on text that
can come from the game's language, not from our own English source. Nothing in
the repo said which text that is, so each author (me included) wrote the
English-safe line.

## Plan

1. **Done:** `ns.UpperFirst` (Core.lua), the two sites, `Tools/offline/upperfirst.lua`,
   a Russian case in the Emote Vision lab.
2. **A lint, like stepslint** (`Tools/offline/utf8lint.py`, in prerelease):
   flag `:sub(1, n)`, `:upper()`, `:lower()`, `#text` and `string.format("%-Ns")`
   on a line that touches a game or translated string (`L[...]`, a command, a
   unit or addon name, a label). Baseline the reviewed hits, like secretlint. A new hit
   fails the commit until it uses `ns.UpperFirst` / a whole-character cut or is
   marked `-- utf8: ascii` with the reason.
3. **Audit the existing hits once.** About 387 `:upper()/:lower()` and 38 short
   `:sub` calls in shipped code. Most are tokens and keys (fine); the list
   gets the ones on translated text fixed, the rest baselined.
4. **A non-Latin pass in the labs:** the Menu Lab and Emote lab each get a
   Russian (and one CJK) case with the language's own strings (from `ruRU.lua`),
   and a check that no output contains a lone byte (>= 0x80 not part of a valid
   UTF-8 sequence). One `ns.Utf8Valid(text)` check in the shared card checks.
5. **A UTF-8 rule in the engine rules + audit kit:** "text from the game or a
   translation is never cut, cased or measured by byte"; /audit's fix card asks it.
6. **A real Russian client run once per release:** `/cine debug` test that
   walks the card kinds with `GetLocale` faked is not enough (fonts); the
   release asks the user for one ruRU shot of the campfire card and the
   options page (the font swap, [[cyrillic-font-swap]] already exists).

## Built 2026-12-22 (steps 1 to 4, commit 0b7e7a5d)

- **Helpers** (Core.lua): `ns.UpperFirst`, `ns.Utf8Cut(text, n)`, `ns.Utf8Left(text, n)`, `ns.Utf8Broken(text)`.
  Test: Tools/offline/upperfirst.lua.
- **Labs** (Tools/style-lab): `F.Utf8Watch()` wraps string.sub/upper/lower and notes a sub that cuts a whole
  text into half a letter (with file:line), and upper/lower on broken text. Both labs read the notes into
  findings; the Menu Lab also checks every shown text for half letters, the card checks (Dev/EmoteCardChecks.lua,
  also the in-game test) every card text. Proof: `EMOTE_OLD_UPPER=1 ... build.py forever --emote classic2`
  brings the old capital back and the lab reports 2 findings. Run the Menu Lab with `lang=ruRU` and `lang=zhCN`.
- **Found by the labs on their first run:** Style/PageShots.lua cut text by byte (it repaired the cut by hand).
- **Lint** (Tools/offline/utf8lint.py, in pre-commit): ratchet, baseline 3 hits.
- **Audit:** about 35 byte cuts of player-visible or stored text moved to whole letters (theme and camera names,
  copy names, cooldown names, Find results, Share, logs); 17 safe ones marked `-- utf8: ascii (why)`.
- **Rule:** engine rule `all.lua.string-bytes-not-letters`; /audit's card step names it.

**Note on the cause:** the old code's cut-and-rejoin is lossless in plain Lua (the bytes come back the same), so
the box must come from what the game does with the half letter (its upper() or its drawing): not known. So the labs flag the cut itself and don't model the game's result.

**Open (not decided):** UI/RuleEditor.lua cuts text at `GetCursorPosition()` (lines 626, 704, 797). Whether the
game counts letters or bytes there is not tested: with Cyrillic in the rule box the text would split wrong.
Baselined, needs one in-game probe.

## What I need from you

- Steps 1 to 4 are built. Step 5 (a Russian-client screenshot at release) still waits on your answer below.
- Step 6 costs you one Russian game launch per release: yes or no?
