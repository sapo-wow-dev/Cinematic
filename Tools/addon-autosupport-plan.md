# Addon auto-support: frame census, mouseover scan, fight ledger, fade methods — plan

Status: plan only, 2026-12-18. Nothing built, no `.lua` changed. Asked for by the user:
addon support is too slow to do by hand and may not always be possible, so (1) revisit
the addon section, (2) a tool that finds every frame, hidden or not, with a mouseover
scan, (3) conflict detection for frame hiding, (4) options to override how a frame is
held (in the tick, reactive, and so on).

How this plan was made: I read the code named in section 1 (marked **read**). Things I
did not read are in section 1.3 and must be read first when building. Things nobody has
proven are in section 9 ("Not known"); none is used as a cause or as a fact below.

---

## 0. The aim in one paragraph

Today a new addon costs a session of hand work: scan its code, write a `Support/<Addon>.lua`,
write its recipe, run the kit in game. 56 Support files exist. The aim is that **most addons
need no hand work**: the game is asked what frames exist (a census), each frame's owner is
worked out by the game's own evidence, a *frame map* for the addon is generated and checked,
and a player can run the same scan on their own PC. Cinematic then watches who else writes to
the frames it holds (a fight ledger, wider than alpha), and the player can pick *how* a frame
is held (method), separately from *who wins* (Theirs / Ours / Both, which already exists).
Hand-written code stays only where a feature needs logic (chat, quest tracker, plates).

---

## 1. What exists today (so we extend it, not rebuild it)

### 1.1 Read

| Piece | Where | What it does today | Gap for this plan |
|---|---|---|---|
| Frame guesser | `FrameGuess.lua` (1146 lines) | `ns.GuessFrames`, `ns.FindFoundFrames`, `ns.FindNamedFrames`, `ns.FrameAddon`, `ns.NewAddons`, `ns.ExplainGuess`, `ns.StartSmartFind`. Owner of frames put straight on UIParent via a `CreateFrame` hook + call stack; guesses the Standard Frames row by name words or by sitting over a hidden game frame. | Only UIParent children (made after it loads), only shown frames. A stack string per frame made. No hidden frames, no regions, no hover. |
| Addon rows | `AddonSupport.lua` `ns.ADDON_FRAMES` (names, patterns, `match`, `hookAlpha`, `noBackoff`, `follows`, `shownByDefault`) | The data a support file gives: which frames, how to treat them. | Hand-written per addon. |
| Frame links | `UI/FrameLinks.lua`, `ns.ClaimLinkPart` | Support files claim an addon's frame as a part of a game frame group (chat). | Hand-written claims. Built 2026-11-09, memory says untested in game then. |
| Alpha put-back count | `Frames.lua` `ReapplyIfChanged` (CLASH_PUTBACKS = 6 in CLASH_WINDOW = 10 s) | Counts our put-backs per frame, calls `ns.OnFrameFought`. | **Alpha only.** The code comment says "a frame shown again and again isn't counted". |
| Clash finder | `Conflicts.lua` ~276-450 | After a fought frame is flagged, hooks its `SetAlpha` for 15 s, reads up to 12 call stacks, names the first non-ours non-game addon folder seen twice. Saves in `db.clashesFound`, makes a Conflicts row (Theirs / Ours), one chat line. | Alpha only. Needs a stack (secret stacks → no name). Named frames only (`entry.name`). |
| Addon fight meter | `Conflicts.lua` ~452-570 | Frames on Addons > Loaded rows counted while they set their own alpha against the fade; `Auto` picks Both → follow at once → back off above 30 sets/s. Owner = the row's addon, no stack. | Rows only. Alpha only. |
| Methods that exist as code but not as a choice | `Frames.lua`: `HookOwnAlpha`/`OnOwnSetAlpha` (reactive), the frames pass + `ReapplyIfChanged` (tick), `entry.backoff`, `noBackoff`, `cinematicFadeEnd`, `ns.ownAlphaIgnored`, `ns.FollowOwnAlpha`, `ns.HookGameTile`; `FadeDetached.lua` (parts that ignore parent alpha); `Conflicts.lua` `Hold`/`Release` (alpha 0, mouse and keys off, re-zero on SetAlpha/OnShow) | The engine already has most "methods". They are picked by support files or by the fight meter, never by the player. | Not exposed. No single name for each. |
| Addon kit | `Tools/addon-kit/` (touchpoints 448, 615 probes, rulewalk, misses, diff.py), `Dev/AddonKit*.lua` | Per addon: baseline vs solo run, undeclared difference = FAIL. | Judges *our* features against an addon. Does not discover the addon's frames. |
| Static scanner | `.claude/skills/addon-support/scan_addon.py` (507 lines) + `Tools/offline/addon-frames/*.txt` (24 addons) | Reads an addon's Lua text for frames, hooks, fade traps. | Text-only: dynamic names, runtime-built frames and hidden-until-hover frames are invisible to it. |

### 1.2 Evidence the manual way hurts (from memory, not re-verified)
`addon-kit` backfill: 26 supported addons are not installed here, so they cannot be run;
DaylightUI's retail copy is old; the kit needs an installed copy of each addon to run at all.
Support depends on the author's PC having the addon. A player-side scan removes that dependence.

### 1.3 Not read yet — read these first when building
`ns.FindFoundFrames`, `ns.FindNamedFrames`, `ns.StartSmartFind` bodies (FrameGuess 641-812,
1114+); `UI/FrameLinks.lua` claim API; the Addons hub pages in `Options.lua` (Addon Support,
Conflicts, Frames) and `Why.lua`; `scan_addon.py` sections; `Tools/offline/addon-frames/*.txt`
format; `Tools/addon-kit/diff.py` "NOT COVERED" logic (that is already a coverage check, so the
profile check below should reuse it).

---

## 2. Rules this plan keeps (user rules in memory)

- **Existing players keep their settings.** Every new key defaults to today's behavior; the
  new method `Auto` = what runs now. No migration is planned. If a part turns out to change
  behavior for anyone (for example a frame that is now found and faded), it is listed in the
  change's "existing players" line and, if it changes what they see, gated off by default.
- **Performance first.** Cost per part is in section 7, and measured with `Tools/perf` /
  `Tools/sim` before a commit.
- **Build all, one test run, one commit.** No "phase 1 / phase 2" asks. Section 8 lists the
  parts and the single run.
- **One name per thing.** Existing names win: Theirs / Ours / Both, Addons > General /
  Conflicts / Frames, Standard Frames rows, Advanced Frames. New names are proposals marked (new).
- **Gate with `ns.AddonUp`**; no addon code runs with the addon unloaded.
- **Tests set the addon up themselves**, are self-running (`ns.TestKit.Define`), gamepad
  true/false set, CineMode ON, every screenshot reviewed, replay recordings offline first.
- **No unlicensed data.** Generated frame maps are derived from the player's own installed
  copy of an addon, and hold frame names and roles only, never another addon's code or art.

---

## 3. Part A — Frame Census (finds every frame, hidden or not)

### 3.1 What it records, per frame
name or debug name, object type, shown / visible, alpha (secret-safe), effective alpha,
scale, size, strata and level, parent chain (names or debug names up to UIParent), anchors
(point, relativeTo, relativePoint), mouse enabled, keyboard enabled, `IsIgnoringParentAlpha`
(secret-safe, as FadeDetached does), which scripts are set (OnShow, OnHide, OnEnter, OnUpdate,
OnEvent — presence only, by `HasScript` / `GetScript`, never called), `ns.Reachable` result
(protected / forbidden frames are listed as "refuses addon code", never touched), number of
regions and which are textures / fontstrings, and the **owner** (below).

### 3.2 How every frame is found (hidden ones too)
1. **`EnumerateFrames()` walk** — the game's own list, hidden frames included. Done in
   slices under a millisecond budget per frame (as `FadeDetached` does with `BUDGET_MS`), so a
   30 000-frame UI never costs one long frame. Not on every login: on demand, and once on a
   first-run "learn" if the player turns it on.
2. **Regions** by `GetRegions()` for the frames of interest (an addon's own frames, not the
   whole game), to see textures that carry the look.
3. **Named globals** by `_G` walk, to catch frames `EnumerateFrames` order-misses (checked by
   the test, section 9 unknown 1).
4. **Static scan** (`scan_addon.py`) merged as a second column: frames the text says exist
   that the census did not see (not yet created, or created only in some state) — the "might
   be hidden-until-X" list.

### 3.3 Owner without a stack per frame (cheap)
`FrameGuess` today captures a call stack string per UIParent child made — garbage per frame.
Proposed instead, if unknown 1 proves true (`EnumerateFrames` returns frames in creation order):
at each `ADDON_LOADED` Cinematic creates **one tiny marker frame**. One later walk assigns every
frame between marker *k-1* and marker *k* to addon *k* (its files all ran before its
`ADDON_LOADED`). That is ~100 frames made at login, no stacks, no hook on `CreateFrame`.
Other evidence, in this order, used to confirm or when order is not provable:
1. marker order (above);
2. the global's taint owner (`issecurevariable(_G, name)` — what `FrameGuess` already relies on for named frames);
3. parent chain to a frame whose owner is known;
4. fields written on the frame (`FrameGuess` already reads these);
5. library embedding (a frame made by an embedded lib is the *loading* addon's, say so);
6. the existing stack capture, kept only as the fallback while a clash is being named.
Each frame gets `owner` + `how` (which evidence) + `sure` (true / false). A guess is shown as a guess.

### 3.4 Output
- **In game (dev):** `CinematicDB.censusLog`, one line per frame, a header with client, build,
  addons loaded and their versions (the kit's log style, so `diff.py` can read it).
- **In game (player):** a result list on Addons > Frames (section 6): frames grouped by owner
  addon, with state (shown / hidden / hover-only), size, and what Cinematic would do with it.
- **Offline:** `Tools/census/census.py` parses the log, merges the static scan, writes the
  frame map (section 4).

---

## 4. Part B — Frame map (generated support data; replaces most hand files)

A frame map is plain data per addon (no code), a new data file format read by one shared loader:

```
addon = "SomeAddon"            -- folder
version = "3.2.1"              -- census was taken on this
frames = {
  { name = "SomeAddonPlayerFrame", row = "player", how = "follow", sure = true },
  { match = "^SomeAddonBar%d+$",  row = "mainbar", method = "reactive" },
  { name = "SomeAddonTracker",    row = "quests",  link = "quest tracker" },
}
```

- Fields reuse `ns.ADDON_FRAMES`: `names`, `patterns`, `match`, `hookAlpha`, `noBackoff`,
  `follows`, `shownByDefault` — so the loader is a thin generator into the table that exists.
- `method` is Part E's new field; absent = `Auto`.
- Generated by `census.py` from the census + the row guesser (`NAME_WORDS`, "sits over a hidden
  game frame"), then **reviewed by a person** (a diff of the map, same as a Support file's
  review). `sure = false` lines are marked and not enabled until accepted.
- **Staleness:** the map stores the addon's version and the frame names it expects. At login,
  with the addon loaded, a cheap check counts how many expected names still exist. Under a set
  share (proposal: more than a quarter missing) one line is logged and a "map is out of date"
  note is shown on the addon's row. This is the early warning that replaces a player report.
- **Migration of existing Support files:** each is classified Data (names / patterns / rows only),
  Mixed (data + code), Logic (code). Data files become maps, 1 to 1, and **the kit baseline must
  show zero difference** before and after (the proof existing players' behavior did not change).
  Mixed files split: the data part to a map, the code stays. 56 files exist; about 11 are over
  200 lines (ElvUI, EllesmereUI, DaylightUI, Questie\*, FlareUI, ControllerForever…) and are
  likely Logic or Mixed. The rest I expect to be mostly data, **to be classified file by file
  (not yet done)**.

---

## 5. Part C — Mouseover scan (frames that only exist on hover)

### 5.1 The limit
The game gives no "frame at this screen point" call, only what is under the **real cursor**
(`GetMouseFoci`, already used in `Core.lua`/`Frames.lua`; exact behavior on Forever and Retail
to be probed, unknown 3). So the scan cannot move the cursor itself.

### 5.2 Three ways, all wanted
1. **Hover recorder (passive, always the base).** While a scan is on (off by default, zero cost
   off), a 0.1 s ticker reads the foci and, for each frame under the cursor, records: its
   chain to UIParent, owner, and the **before / after diff of the census set** (frames that
   became shown, alpha changed, or were created within 0.5 s of entering). A frame that
   appears only on hover is tagged `hover-reveal`. These are the ones that fight the fade.
2. **Guided tour (player-friendly).** An on-screen overlay lists the spots to hover, from the
   census (every mouse-enabled shown frame of the chosen addon, ordered by position), draws a
   box on the next one, ticks it when the cursor has been over it. About a minute per addon.
   Gamepad: no cursor, so the tour is not offered; the census still works.
3. **Automated sweep (dev only, optional).** The Claude desktop app can move the real mouse over
   the game window (computer-use). A dev test would hover a grid and over each census frame
   while the recorder runs. Fragile (needs the window front and a known resolution) and the
   memory rule is "one real action max", so it is **not in the plan unless you ask** (question 4).

### 5.3 What the scan outputs
`hover-reveal` frames get `reveal = "hover"` in the frame map and a note on the row. Also the
parent holder that receives the mouse (the frame whose `OnEnter` shows the others), so a fade
of the holder's alpha doesn't kill mouse reveal (Cinematic already has hover-row logic; the
scan names the holders it needs).

---

## 6. Part D — Fight ledger (conflict detection beyond alpha)

### 6.1 What counts as a fight
A **property** of a **frame** written by a **writer other than Cinematic** while Cinematic holds
it, repeatedly. Properties (new = not counted today):

| Property | Today | New |
|---|---|---|
| alpha | counted (put-backs, SetAlpha hook) | kept, folded in |
| shown (Show / Hide / SetShown) | not counted ("a frame shown again and again isn't counted") | **new** — hook Show/Hide only on held frames |
| position (SetPoint / ClearAllPoints) | no | **new**, for frames we move (Style, plates, Minimap) |
| parent (SetParent) | no | **new**, held frames only |
| scale | no | **new**, held frames only |
| mouse / keyboard enabled | no (Hold sets them) | **new**, for held frames |
| ignore-parent-alpha | `FadeDetached` tracks | folded in, same record |

### 6.2 How it is detected (cheap, in order)
1. **Own-write guard.** Our writes set a flag (as `applying` / `entry.settingAlpha` do now), so
   any hook call without the flag is foreign. No stack read.
2. **Count and rate**, on the entry (numbers, no tables): foreign writes total, last minute,
   per-second peak — as `NoteAddonFight` does now. Flag at the same thresholds.
3. **Oscillation test**: our put-back followed by a foreign write within one frame, N times =
   *ping-pong* (visible flicker). A single late write = *late write* (only a wrong first frame).
   A write on `OnShow` = *show-time write*. The kind decides the suggested method (6.4).
4. **Who**: the row's addon when the frame belongs to a row (no stack); otherwise the existing
   bounded stack listen (15 s, 12 calls), and now also the **census owner** as a hint when the
   stack is secret. Result `who` + `how` + `sure`, like the owner in Part A.
5. **Dependents** (static, from the census, no hooks): frames anchored to or parented under a
   held frame by another addon. Held frame goes away → they move or vanish. Listed as
   "depends on this frame", with a one-click "hold these too" (a follow).

### 6.3 Where it shows
- The existing **Addons > Conflicts** page: a row per fought frame (the clash/fight rows
  already there), now with **what was fought** (alpha / shown / position…), **rate**, **who**,
  **how sure**, and the suggested method.
- The Loaded row's dot tooltip (`ns.AddonFightLines`) gets the same numbers.
- `/cine why` (Why window) lists "fought by …" for a frame.
- One chat line the first time, as now (not repeated).
- The log, so the kit and support reports can quote it.

### 6.4 Cost
No new per-frame work for frames we don't hold. A held frame gets hooks only for the properties
we write on it (a frame we only fade gets the alpha hook, as now). Show / Hide hooks exist only
on held frames. See section 7.

---

## 7. Part E — Methods (override *how* a frame is held)

The existing Theirs / Ours / Both is **who wins**. A **Method** (new word, Advanced) is **how
Ours is enforced**, per frame or per addon row. They are separate; a method is only shown
when the pick is Ours or Both.

| Method (new names, to confirm) | What it does | Engine piece that exists | Cost | When it fits |
|---|---|---|---|---|
| **Auto** (default) | What runs today: the pass, hook only if the row says `hookAlpha`, back off above 30 sets/s, the fight meter promotes. | all of it | as now | everyone |
| **On the tick** | Check in the frames pass only (`ReapplyIfChanged`, every pass / the timer). No hook on their frame. | the pass | lowest; flicker possible for 1 pass | frames they set rarely |
| **Reactive** | Hook `SetAlpha` (and `SetAlphaFromBoolean`); ours straight after theirs. | `HookOwnAlpha` / `OnOwnSetAlpha` | a hook call per their write (`Own SetAlpha hook` in the profiler) | frames they set often |
| **Reactive + show** | The above plus `OnShow` / `Show` re-assert, for addons that show a frame again. | `Conflicts.lua` Hold hooks (`OnShow`) | + one hook per Show | Show-time flashes |
| **Wrap parent** | Leave the frame alone; fade the **holder above it** (alpha multiplies down), so their `SetAlpha` on the child changes nothing visible. | holders / `FadeRelative`, `MarkChatHolders`-style walk | one write on the holder, no hook on the child | an addon that sets alpha constantly (EllesmereUI target change) and the holder is ours to fade |
| **Relative** | Follow their alpha, scale ours by it (`cinematicFadeEnd` / `FadeRelative`), so nothing snaps between. | `cinematicFadeEnd`, `FadeRelative` | as Reactive | their own fades (ElvUI range fade) |
| **Hold** | Alpha 0, mouse and keys off, re-zero on their `SetAlpha` / `OnShow`; released with its own alpha back. | `Conflicts.lua` `Hold` / `Release` | a hook, only while held | an addon's duplicate of something we draw (AFK screen) |
| **Leave alone** | Same as Theirs for this frame only. | `ns.AddFrameYield`, `leftAlone` | none | frames a player wants untouched |

Rules:
- **Auto picks the method from the fight kind** (6.2 step 3): ping-pong → Reactive; show-time
  write → Reactive + show; their own fade → Relative; constant sets with a holder → Wrap parent;
  late write → On the tick. The pick is logged with its reason (so the player and I can see
  *why*). A fixed pick by the player always wins over Auto.
- A method that cannot work on a frame (a protected frame in a fight, a secret-alpha frame an
  addon hooks — `ns.NO_SECRET_ALPHA`, memory "secret-alpha-addon-hooks") is shown greyed with
  the reason, not silently skipped (rule: hide unclickable → here, say why in the tooltip, to
  confirm in question 3).
- Saved account-wide next to `db.conflictPicks`, key `db.frameMethods[<frame or row>]`. Absent =
  Auto. No existing key changes.
- Memory rules for the menu: ask where it goes (question 2), short tooltips, American English,
  labels capitalized as the grids do, a **Default** that resets, right-click toggle where rows
  already have it.

---

## 8. Part F — Player self-serve ("Scan my addons")

On **Addons > Frames** (the Advanced Frames page), a **Scan frames** button (new):
1. Runs Part A on the addons the player picks (or all loaded).
2. Lists each addon's frames with the generated map's guess, `sure` / guess, and a checkbox.
3. Optionally offers the tour (Part C).
4. Accepted lines go in the player's account (`db.addonFrames` / the existing added-frames
   store), **not** in the shipped files. "Share this map" exports it (the profile export
   window exists: `UI/ShareWindow.lua`), so players can pass maps to each other.
5. A map in the player's account is the lowest priority: shipped Support files and shipped
   maps win, so a stale personal map never overrides a reviewed one.

This is what makes support survive "I can't always do it": the author is no longer the only
person who can add an addon.

---

## 8b. Part H — Hover a row to reveal its frame (the parked feature, worked in)

**What exists:** branch `parked/hover-row-reveal` (0f9bebc7 on 6ef806f6; reverted from main by
08f29d77 at your request, "a lot of stuff I want to do with this"). **read** `UI/RowPeek.lua`
(230 lines) from the branch. The mouse on a row of a frames table (Unit Frames, Standard Frames,
Gamepad, Chat) keeps that row's frames up with a pulsing gold outline; a hidden frame with no
unit gets a dimmer ghost with "Nothing to show now"; nothing is saved. Pieces: a 0.1 s poll only
while a registered row is on screen, `ns.peekFrames` (one more entry in the frames pass's
tracking chain, `Frames.lua`), one register line in `UI/GridRows.lua`, `Place` / `Unplaced` /
`HasPlace` (a hidden frame at its default anchor gets no ghost), up to 4 pooled outlines
anchored TO the game's frame (allowed in a fight). Tests: `Tools/offline/rowpeek.lua`,
`/cine debug rowpeek`. Mockup `Tools/hover-reveal-mockup.html` is on the branch only (the revert took it off main).
Settled by runs: steps player and ghost, 12 of 12 on Forever 2026-12-16. Not done: part rows
under "+", names and plates, gamepad focus, the real mouse path, the default-anchor fix in game.

**Why it belongs here:** it is the same question this plan asks everywhere, "which frame is this
row, and where is it, hidden or not?". Three of this plan's pages are lists of frames the player
cannot picture from a name (`EllesmereUIChatBG1`):

| Where | Hover a row and… | Needs from RowPeek |
|---|---|---|
| **Addons > Frames, scan results** (Part F) | the frame is outlined on screen. A hidden one gets a ghost where it would be; a **Hover** frame gets a ghost labelled "Appears when the mouse is over …"; a frame not turned on yet gets the outline in a different colour ("Not on yet") | frames **by reference**, not only by name (unnamed frames from the census) |
| **Addons > Conflicts, fight rows** (Part D) | the fought frame is outlined; its **dependents** (anchored to it) get a second, dimmer outline; "Used by another addon" rows outline the group | several frames with two looks |
| **Method dropdown** (Part E) | optional: hovering a method shows nothing new; the **Try** button holds the frame with that method for 5 s so you see the flicker stop (not saved) | a timed hold, below |
| **Hover tour** (Part C) | the box the tour asks you to point at is drawn by the same outline code, instead of a second implementation | the outline pool |

**What changes in RowPeek to serve them (all in the same file, no second system):**
1. **Registry takes a source, not only a frame-name list:** `{ frames = {names} }` as today, or
   `{ refs = function() return {frame, …} end }` for census frames (unnamed, other addons').
   `ns.peekFrames` stays name-keyed for the frames pass; a new weak table `peekRefs` keyed by frame.
2. **Keep-up is only for frames Cinematic manages.** The pass can keep a *managed* frame up
   (that is today's behavior). It must **not** force-show another addon's frame: that can taint,
   fight their code, or be protected. So for a found-not-managed, a hover-only or a hidden
   foreign frame the row gives the **outline / ghost only** and says why in the label
   ("Not turned on", "Appears on hover", "Nothing to show now"). Never `Show()` on their frame.
3. **Looks:** gold pulsing (shown, managed), dimmer ghost (hidden or no unit), blue-ish
   "not on yet" (shown, found, not ticked), thin dashed "uses this frame" (dependents). Colors
   from the existing theme, not new art.
4. **Place logic reused by the census:** `Place`, `Unplaced`, `HasPlace` become the census's
   `placed` field (one definition, `ns.PeekPlace` exported), so "ghost where it would be"
   and "this frame has no real place yet" mean the same in both.
5. **More than 4 frames:** a group row (an addon with 22 frames) outlines up to MAX_OUTLINES in
   the order of the list, and says "+N more"; hovering a single frame row outlines that one.
6. **Gamepad:** no mouse, so no hover. The row gets a **Show** focus action (the gamepad focus
   on the row = the peek), which is the "gamepad focus" item the parked branch lists as not done.
7. **Not saved, nothing at idle:** same rules as now: the poll runs only while a registered row
   is on screen; zero when the settings are closed.

**The parked feature's own open items stay with it** (part rows under "+", names and plates, the
real mouse path, the default-anchor ghost in game). They are not blockers for this plan, but
Part H's tests include the default-anchor fix, since census frames hit it more often.

**How the branch comes in:** the game loads only `C:\dev\Cinematic` (junction), so the branch is
merged (not copied by hand) into the same work, keeping its commits' tests. It touches `Frames.lua`
(the tracking chain, one `or ns.peekFrames`) — a file under heavy parallel edit; the rebase is
done once, at the start of the build, and `Frames.lua`'s change stays one line.

**Cost (Part H adds to RowPeek's):** nothing at idle. While a scan or conflicts row is hovered:
the same 0.1 s poll (one `IsMouseOver` per registered row; Part F's list can have ~100 rows, so
rows register **only while their group is open**, and the poll stops when none is on screen), up
to 4 outlines moved, no garbage after the pool is made. Measured with `Tools/perf` before commit.

---

## 9. Part G — Dev workflow and tests

### 9.1 `/addon-support` skill changes
Phase 1 becomes: run census (+ tour if hover frames expected) → generate map → *diff vs the
shipped map* → report. Phase 2: review the map, write Mixed/Logic code only for what a map
can't say. Phase 3: the kit as now. The skill's scan step cites the census first, static scan second.

### 9.2 Offline (no game)
- `Tools/offline/census.lua`: the census on the stand-in game with fake addons (frames made
  between fake `ADDON_LOADED` markers), proving the marker owner logic, hidden frames, regions,
  `Reachable` skipping, secret alpha, budget slicing, and that **nothing is written to a frame**
  (the census must be read-only: a frame's state before = after).
- `Tools/offline/fightledger.lua`: every property × every writer kind × rate (single, ping-pong,
  show-time, burst) → the right kind, who and method; the own-write guard never counts ours;
  secret values handled.
- `Tools/offline/methods.lua`: every method × held frame × a scripted fighting addon →
  no visible flash (the visible alpha sequence has no step above the faded value), release
  restores the addon's own alpha, Auto's pick table.
- `Tools/offline/framemap.lua`: loader → the same `ns.ADDON_FRAMES` rows as the hand file made
  (**1-to-1 per migrated file**; this is the "existing players" proof), stale-check thresholds.
- Extend `Tools/addon-kit/diff.py`: a baseline diff of the migrated files must be empty.
- Replay recordings offline (rule) before the in-game run.
- Perf: `Tools/sim` / `Tools/perf` for the census slice, the ledger hook, the held-frame
  hooks — in ms, not %.

- `Tools/offline/rowpeek.lua` (exists on the branch) extended: refs-based rows, "never Show()
  on a foreign frame" (a mutant that does must FAIL), ghost on a default-anchored frame,
  dependents' second look, `+N more`, poll stops with no row on screen, the pool never grows
  past 4.

### 9.3 In game: ONE self-running test (`ns.TestKit.Define`)
Sets itself up (kit recipes for the installed addons: Ellesmere, Daylight, Flare, ElvUI, Glass,
Questie on Forever; DaylightUI on Retail). Steps, no player action beyond what the kit allows:
1. Census with no addons (baseline) and per addon solo; hidden counts; owner `sure` rate.
2. **Order proof** (unknown 1) and `GetMouseFoci` shape (unknown 3), logged as probes.
3. A planted fighting stand-in frame per kind (ping-pong, show-time write, late write, own-fade),
   each method applied, visible alpha sampled each frame, shots reviewed.
4. Real fight on a real addon where one exists (EllesmereUI target change) with Auto, then each method.
5. The hover recorder with one real mouse move (the one allowed real action) over a hover-reveal
   frame; if no cursor (gamepad) the test marks it, never silently passes.
6. Errors after the test listed with owners (rule); setup states gamepad true / false, CineMode on.

Preflight (rule): check each addon's setup on disk first; real player path, not a fake; no
guessed skip reasons.

---

## 10. Performance (weighed before coding; measured before commit)

| Part | How often | Garbage | Costly API | Choice |
|---|---|---|---|---|
| Marker frames (owner) | once per addon load, ~100 at login | 100 small frames, kept | `CreateFrame` | replaces a `CreateFrame` hook + a stack string per frame; **cheaper than today** (to measure) |
| Census walk | on demand only (button / dev) | per-frame record table (only during a scan, freed after) | `EnumerateFrames`, `GetRegions` | slice under ~1.5 ms a frame like `FadeDetached`; nothing at idle |
| Hover recorder | 10 Hz, only while a scan is on | none steady (one reused table) | `GetMouseFoci` | off by default, auto-off after 5 min idle |
| Fight ledger | per foreign write on **held** frames only | none (numbers on the entry) | hook call | an unheld frame is never hooked; stack read stays bounded to the existing 15 s / 12 calls |
| Show / position / scale hooks | per foreign write, held frames only | none | hook | added only for a property we actually write on that frame |
| Method engine | per their write (Reactive), per pass (Tick) | none | `SetAlpha` | Auto starts as now; no new work for anyone who does nothing |
| Stale check | once at login per mapped addon | none | `_G` reads | a name list, no walk |

The cost goes in the reply line "Performance:" for the commit, with the numbers the tools give.

---

## 11. Risks and honest limits

- **Taint / forbidden / secret**: some frames refuse addon code in a fight or return secret
  values. The census marks them, never touches them (rule: `ns.Reachable`). A secret stack →
  `who` = unknown, never guessed.
- **Owner by marker order depends on an unproven engine fact** (unknown 1). If false, fallback 2-6
  above; the plan still works with a lower `sure` rate.
- **A generated map can be wrong.** Hence review, `sure`, and "player maps are lowest priority".
- **Hover scan needs a real cursor.** Not on gamepad. Said on the page, not hidden.
- **Hooking more properties can itself cause taint or loops** on frames other addons hook
  (known trap: AceHook `HookScript`, secret alpha hooks). Every new hook goes through
  `ns.TimedHook`, skips frames in `ns.NO_SECRET_ALPHA`, and has the own-write guard.
- **Scope**: this is large. Parts A–F are built together by the "no phases" rule, but if one
  part's unknown fails (order, foci) that part degrades to its fallback, the others ship.
- **Not a reason to drop hand support**: ElvUI / Ellesmere / Daylight stay Logic files. The
  gain is the long tail.

---

## 12. Not known (to be settled by the one test run, never used as fact before)

1. Whether `EnumerateFrames()` returns frames in creation order on Forever and Retail (marker
   owner method depends on it).
2. Whether frames created by an addon's *later* lazy code (not at load) can be owned by markers
   at all (they cannot: fallback 2-6 only).
3. What `GetMouseFoci()` returns on each client (a list top-first? includes non-mouse-enabled
   regions?) and whether it works under the gamepad UI.
4. How many frames a real UI has with the player's addon set (the census budget numbers).
5. Whether Show / SetPoint hooks on the held frames of EllesmereUI / ElvUI create taint or loops.
6. Whether a holder's alpha always reaches the child on those addons (Wrap parent) — some parts
   use `SetIgnoreParentAlpha` (FadeDetached handles it; the combination is untested).
7. Whether `issecurevariable(_G, name)` names the right owner for frames made by libraries
   embedded in another addon (`FrameGuess` itself notes it can name another addon).

---

## 13. Decisions needed from you (before any build)

1. **Reading of "override by tick, reactive etc."** I took it as the *Method* table in Part E:
   how a held frame is enforced, picked per frame or addon row, with Auto choosing from the
   fight kind. If you meant something else (for example when a *rule* is evaluated, not how a
   frame is held), say so.
2. **Where it lives**: Method as an Advanced dropdown on each Addons > Conflicts row (my
   suggestion), or on Addons > Frames, or both? (Rule: ask where settings go.)
3. **Methods that cannot work on a frame**: greyed with the reason (my suggestion) or hidden?
4. **Automated mouse sweep with computer-use (dev only)**: in or out? My lean: out until the
   passive recorder and the tour show a gap.
5. **Player self-serve (Part F)**: ship in the same release, or dev-only first? It is the part
   that solves "I can't always support"; but it adds a player-facing page and a share format.
6. **Data-only Support files → maps**: convert all that classify as Data (proved zero-diff by
   the kit), or only new addons from now on? Converting costs one careful pass but halves the
   hand-written surface.

7. **Bringing the parked hover-reveal back (Part H).** You reverted it from main to revisit it.
   Working it in means merging `parked/hover-row-reveal` and extending it as above. OK to merge
   it as the base, with its look and behavior kept as they were for the Unit Frames table? Is
   there anything you wanted to change in it that I should do at the same time?
8. **Try button (hold a frame with the chosen method for 5 s)**: in, or leave Method as a dropdown only?

Once these are settled, the next artifacts are a mock of Addons > Frames (Scan frames,
result list, Method dropdown on a Conflicts row) in the repo's mock style, then the build.

---

## 14. Built (2026-12-18), and where it differs from the plan

Built, in the working tree, not committed (one commit for all, by the "no phases" rule):

| Part | Files | Offline test |
|---|---|---|
| A census | `FrameCensus.lua` (markers at ADDON_LOADED, sliced `EnumerateFrames` walk, owner by order checked against the game's word, hidden frames, anchors, dependents, read-only) | `Tools/offline/census.lua` (both clients) |
| B frame maps | `FrameMaps.lua` (`ns.AddFrameMap` = a Support file's rows from data, your ticked frames in `db.frameMaps`, out-of-date check), `Tools/census/census.py` (log to map, `--selftest`), `FrameGuess.lua` exports `ns.GuessSpots` / `ns.GuessRowFor`, `ns.CensusDump` | `framemaps.lua`, `census.py --selftest` |
| C hover | the recorder in `FrameCensus.lua` (`ns.CensusHover`), the Hover scan button | `census.lua` (hover reveal) |
| D ledger, E methods | `Conflicts.lua`: `ns.FRAME_METHODS`, `ns.FrameMethod*`, `ns.SetFrameMethod`, `ns.FightKind`, `ns.FightFacts`, OnShow ledger; `Frames.lua` one inert-hook line (`entry.methodTick`); Conflicts page rows: facts line + Method dropdown | `methods.lua` |
| F Scan frames | `UI/FrameScan.lua`, glue in `Options.lua` (a 5th part on the Advanced Frames page: `Addon Scan Frames`) | `hubcards.lua`, Menu Lab (lists the part; its body isn't drawn by the lab) |
| H hover-reveal | `UI/RowPeek.lua`: `ns.PeekRegisterRefs`, `ns.PeekForget`, looks (gold / blue / dim), 6 outlines, never shows another addon's frame | `rowpeek.lua`, `framemaps.lua` |
| G test | `Dev/CensusTest.lua` (`/cine debug census`: census, mouse foci, the page, the Conflicts column); stand-in gets `EnumerateFrames` | |

**Differences from the plan (said plainly):**
- **Auto only suggests.** To keep "existing players unchanged", Auto is what ran before; the row says "Suggested: Reactive" from the ledger's kind and never switches by itself.
- **Methods built: Auto, On the tick, Reactive, Reactive + show, Hold (clash rows), Leave alone.** **Not built: Wrap parent, Relative.** Relative would behave as Reactive already does (Frames.lua takes the addon's alpha as the new base); Wrap parent needs the engine to fade a holder in place of the frame, which I judged too risky to add unmeasured.
- **Ledger kinds from existing counters plus one new one (shows).** Not built yet: position / parent / scale / mouse as fought properties, and the last-minute sparkline (the page says the count).
- **Scan frames list is read-only text for "fades with"** (the row guess); no dropdown to change it there. A turned-on frame's row is changed on the Loaded tab as any added frame's.
- **Hover scan has no guided tour overlay;** a status line counts spots seen and hover-only frames found.
- **Maps shipped: none.** The loader and generator exist; maps come from running the census on an installed addon. No Support file was converted (decision 6 left at "new addons from now on").
- **Try button (decision 8): not built.**
- **Not run in game:** everything above. The in-game test is queued for the census, the mouse, the page and the Conflicts column. Methods and the ledger are offline only.

**Run qe171 (2026-12-18, Forever, 2 addons): the marker order was wrong** (unknown 1 answered: 0 of 12 named frames agreed). Frames an addon makes after its load (nearly all of a UI) land in the bucket of the last marker, so all of Cinematic's 2,678 frames were listed as ProcDoc's. The census now takes the owner from `ns.FrameOwner` (who made it, its global's writer, named after it), and for an unnamed frame inside another frame, from that frame; the marker bucket is only counted as a note (`orderAgree`). `EnumerateFrames`, `GetMouseFoci` and the 162 ms / 17,426-frame cost are confirmed. The outline failure was the test's own pick (a hidden game frame with no place on screen gets no outline, by design); the test now picks a placed frame.
