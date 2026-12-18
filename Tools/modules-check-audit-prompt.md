# Audit prompt: the modules check runs for hours (Tools/offline/modules.lua)

Paste this into a fresh session in C:\dev\Cinematic. Read AGENTS.md and the memory index first.
Rules that apply: never assume (only checked facts; guesses go in a "not known" list), no runaway
checks (several offline checks = Tools/offline/many.py, three at a time, 3 GB each, never a loop),
report before long runs (partial report first, my OK before any run over ~5 min), a "Performance:"
line in every change reply, nothing committed or pushed until I say so. Never start a second copy
of a check that is already running.

## The problem

`Tools/offline/modules.lua` is the check that leaves each part out (Visions, Cameras, Style,
Atmosphere, Quality of Life) and proves the rest of the addon still works. It runs for hours, and I
am tired of it blocking every commit that touches a page. I want it fast, trustworthy and never
silent.

## What happened (checked facts, 2026-12-18)

- I started `python -I Tools/offline/run.py Tools/offline/modules.lua` with no arguments (the
  documented way, line 1-22 of the file). It was moved to the background after the 25-minute tool
  limit and printed NOTHING for over 40 minutes. Its output file stayed empty. It was never seen to
  finish.
- With no arguments the file is an orchestrator (line 205 on): for each of 7 parts in ORDER
  (visions, cameras, style, atmosphere, qol, both, all) x 2 tocs (Cinematic.toc, CinematicDev.toc)
  x 2 clients (forever, retail) x 3 phases (on, off, back) it starts a child with `io.popen` and
  `lua5.1` (or $CINE_LUA). That is 7 x 2 x 2 x 3 = 84 child runs, one after another, each loading
  the whole addon in the stand-in.
- `lua5.1` is NOT on this PC's PATH (`which lua5.1` finds nothing; CINE_LUA is empty). Offline
  checks here run through `Tools/offline/run.py` with lupa instead. NOT KNOWN: what the orchestrator's
  `io.popen` does in that case (fails at once? hangs? runs a different Lua?).
- Running it through `many.py --clients modules` fails at once: `modules.lua:900: bad argument #1
  to 'format' (string expected, got nil)`, because it needs its phase/client/toc/file/part arguments
  and many.py gives only a client.
- The orchestrator prints a child's output only when that child ends (`io.write(out)` after
  `pipe:read("*a")`), so a slow or stuck child shows nothing, and it has no time limit and no
  memory limit (run.py's 3 GB limit applies to the orchestrator, not obviously to children).
- Other checks that touch the same parts finish in seconds (atmospherelooksgatematrix 4 s,
  inertatmospherematrix 7 s, unloadedtab 11 s, tintpages 4 s). `memory/test-steps` notes say a few
  checks take 13 minutes; this one is far past that.
- The file is 902 lines. Its SPECS list names pages per part (e.g. atmosphere pages include
  "Tint Style"); the Tint page just gained "Tint Time" and "Tint Zones" (not in that list yet:
  NOT KNOWN whether the check should name them).

## What I want, in this order

1. **Find out where the time goes, with a measurement, not a guess.** Run ONE child by hand through
   run.py with a time limit (for example the atmosphere part, on, forever, Cinematic.toc: phase
   `on`, a temp file, part `atmosphere`; look at how line 216 builds the command) and time each
   stage (loading, the "every frame's events and update and every Why tab once" sweep, the
   per-part page checks). Report the seconds per child and per phase before running anything bigger.
   Check Tools/perf and `Tools/offline/README.md` for an existing timing helper first.
2. **Say why the orchestrator was silent.** Reproduce with the smallest case (one part, one phase)
   how `io.popen("lua5.1 ...")` behaves here. If the children never started, the 40 minutes were
   spent in something else; find what.
3. **Fix the shape, not just the speed.** Candidates (pick by what step 1 shows, say the saving of
   each): drive the 84 runs from many.py (three at a time, per-run limit, memory guard) instead of
   one sequential `io.popen` loop; run each child through run.py, not `lua5.1`; print each child's
   result the moment it ends; one phase chain per (part, toc, client) as its own unit so a failure
   names it; drop duplicate work (both tocs x both clients x 7 parts, is each combination needed
   for each phase? Decide from what each phase checks, line 221 on); share the load between the
   `on`, `off` and `back` phases instead of reloading the addon three times; a `--quick` set (one
   toc, one client) for work-in-progress and the full set for /checkup only (the rule: while
   working run only what a change can affect; the wide sweep waits for /checkup).
4. **Make it never silent and never endless.** A per-child time limit, a progress line per child as
   it starts and ends, a total time at the end, and a clear "STUCK: <part phase client toc>" line
   instead of nothing.
5. **Keep it honest.** The rewrite must still FAIL on everything it failed on before. Prove that:
   before you change anything, record what the current checks catch (break a part on purpose, such
   as a Style file calling an Atmosphere global at load, or a page that doesn't go with its part,
   and confirm the check says so); after the change the same breaks must still fail. Add those
   breaks as permanent test cases (a deliberate-failure list), per "each round adds or tightens a
   test".
6. **Update the part lists for what changed.** The Tint's pages are now Tint, Tint Time, Tint
   Zones, Tint Style (commit pending). Check SPECS for atmosphere (`pages`, `staysWithAtmosphere`,
   and the same names in Tools/offline/modules.lua's twin lists: grep "Tint Style" in
   Tools/offline and Dev/LoadPartsTest.lua) and say which need the two new pages. Don't edit
   Dev/LoadPartsTest.lua's in-game expectations without telling me.

## Report back with

- seconds per child and the total, before and after (measured), and the biggest single cost;
- what the orchestrator did on this PC with no `lua5.1` (checked, not guessed);
- the list of deliberate breaks and that each still fails;
- what runs by default now, what runs only at /checkup, and the command for each;
- a "Not known" list for anything you could not check.

Do not run the full 84 children until you have the per-child time and I have said OK for the total.
