# Frame log: plan (2026-12-16, nothing built)

Ask: a log like "Who changes it", but for all frames, not one row.
Mock: Tools/frame-log/mock.html (open in a browser; lines arrive by themselves).

## What it is
The "Who changes it" panel (UI/WhyChanges.lua) gets a second mode, **All frames**, opened by a
**Frame log** button in the Why window's footer. Same docked panel, same look, same line
format (time, frame, who, what, x count), same who colors (Cinematic gold, the game white,
other addons pink, unknown grey).
- A switch on top: `All frames` | `Just "<row>"` (today's log, unchanged).
- Verdict on top: frames changed, fights, refused calls, across everything recorded.
- Chips: Who (counts) and What (fade / show / move / size / parent). "Only fights and refused".
- Click a line: the nearest addon files of the call, plus "Open its Who changes it" (jumps to
  that frame's row log) and "Show me where it is" (the Why window's existing button).
- Pause, Clear, Copy log (same text format, with a Frame column).

## What "all" means
Every frame the Why window lists (ns.managed, about 116 rows): not every frame in the game,
which no addon can hook cheaply. A frame outside the list: "Pick a frame on screen" gets an
"Add to log" button (up to the cap). Not measured yet: how many real frames the 116 rows hold.

## Performance (AGENTS.md)
- Never opened: nothing new. Hooks are put on only the first time All frames is opened (hooks can't
  come off; shut or never opened, each is one table read, as the current log's are).
- Opened, per change: the compare (state table read) each call; only a real change reads
  the stack (one string, ~5 us measured for the single-row log, q56a1).
- ONE shared stack budget for all frames (STACKS_MAX 40/s, as now), not per row: the cost
  cannot grow with the frame count. Over it: "N changes came too fast to read" shown.
- Moves off by default (SetPoint is the game's loudest call and GetPoint a pcall each).
  Hooked on only when "Record moves" is ticked.
- Memory: one ring of LINES_MAX_ALL = 200 lines, one table per new line (a burst
  merges into one line within 1 s), per-frame state is one table made once.
- Redraw 4x/s only if the version changed, as now; at most ~14 row frames drawn (reused).
- Hook cap HOOK_MAX (start 300 frames) so the worst case is bounded.
- To measure before commit: Tools/perf with All frames open in a fight (ms per second,
  garbage per second), and a Dev check that hooks are not added twice.

## BUILT 2026-12-16 (uncommitted), differs from the text below in two places
- The fight watch needs NO hooks: Conflicts.lua's always-on finder (put-backs counted in
  Frames.lua, ns.OnFrameFought) already finds fade fights from login and names the addon.
  It now calls ns.NoteFight (found, named, or not named) -> one Recent line, kind "fight".
  Refused calls call NoteRefused at the 1st/10th/100th/1000th (integer compare only).
  A fight is noted once per frame per session (the finder's own `judged` rule); no "ended" line.
- Frame log hooks: fade/show/hide/scale/parent on up to 300 frames, only when opened.
- Offline: Tools/offline/whychanges.lua sections 11-12 (both clients pass). In game: step `all`
  of /cine debug whychanges, not run yet.

## Fight lines on Recent: always on from login (user, 2026-12-16: "show right away")
The fight lines are there when you first open the Why window, so recording starts at login,
not when a panel opens. To keep that cheap, a separate light "fight watch":
- Hooks only SetAlpha, Show, Hide, SetShown (not move, size, parent) on the frames of
  ns.managed, put on once, after login settles.
- A call costs a compare against the value Cinematic last set on that frame. Only a change
  that differs from ours, soon after ours (FIGHT_WINDOW), reads the stack to name who; the
  same 40/s shared budget. A normal game fade never reads a stack.
- A fight (FIGHT_UNDOS in FIGHT_WINDOW, as now) and a refused batch each write one
  ns.WhyMoment line (kind "fight"); the end line when quiet for 30 s. Merge as Recent does.
- The full frame log (all kinds, who for every change) stays opt-in: it adds hooks on
  open, as above. The watch's hooks are shared with it (one hook per frame and method).
- Cost to MEASURE before commit (not known): hooked-call count per second in a busy
  fight with ~116 rows' frames, and the garbage at login. Tools/perf in a fight run.
- Existing players: no setting added, no saved value changed. On by default, so the
  release notes must say Recent now lists frame fights.

## Code
1. UI/WhyChanges.lua: `w` becomes a recorder with a set of frames; All mode = FramesOf over
   every row (one hook per frame, state per frame carries its row title). Lines get `frame`
   (row title). AddLine merge key gains the frame. Judge (fights) already keys per kind per
   state: moves to per state, so fights are found for any frame; marks (ChangeMarks) already work.
2. Line(): one more field (row.frame), same two-line row, frame name before the who.
3. UI/WhyPanel.lua: the footer button, calls ns.ShowChanges(nil, true, "all").
4. Nothing saved: no setting, no profile, no migration. Existing players' settings are untouched.
5. Words: L[] strings added; translations at release, not before.

## Tests (same kit test, no new one)
- Dev/WhyChangesTest.lua: an `all` step: open All, make a stand-in addon undo CineMode's fade
  on one frame and hide another, check both lines, the who, the verdict counts, the cap and
  the stack budget. Gamepad flag set as the other steps do.
- Tools/offline/whychanges.lua: pretend refused calls on two rows; All verdict and chips.
- Menu Lab / shot of the panel in both modes (review every shot).
- Not covered until run in game: real cost in a fight, retail.

## Not known
- How many real frames the rows hold (hook count).
- Whether a busy UI (a raid, a fight) trips the stack budget often.

## Decisions for you
1. Footer button "Frame log" next to Copy report: ok? (Or a tab?)
2. Moves off by default: ok?
3. Allow adding a picked frame outside the list?
