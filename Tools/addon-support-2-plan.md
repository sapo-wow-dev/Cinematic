# Addon Support 2.0 ("Support Lab"): one button that learns an addon

Status: plan + mock, 2026-12-23. Nothing built, no `.lua` changed. Mock:
[addon-support-2-mock.html](addon-support-2-mock.html). Dev only at first (CinematicDev.toc, not the player TOC).

Asked for: a tool so good that adding addon support by hand stops. A person hits one
button, it adds support by several methods at the same time. Proven by redoing the
addons we already support and seeing how close it gets, then filling the gaps. The page
has to be obvious. Design: Apple.

## 0. In one paragraph

Today `/addon-support` is a session of hand work: scan, read code, write `Support/<Addon>.lua`,
write a recipe, run the kit. 2.0 turns it into a pipeline with **one button (Learn)**. Eight
**clues** look at the addon at once (its code, the live screen, names, the mouse, look-alikes,
its own settings, clashes, a trial run). They vote per frame. Sure frames are added by
themselves; unsure ones become one-tap questions; the kit then proves the result. The same
button runs **backwards on addons we already support** (hide our hand-written file, Learn,
compare): that is the test, and every gap becomes a pinned case and a better clue.

## 1. What we already have (2.0 reuses all of it, builds none twice)

| Piece | Where | Role in 2.0 |
|---|---|---|
| Static scanner | `.claude/skills/addon-support/scan_addon.py`, `Tools/addon-check.py` | clue **Code** |
| Frame census (hidden frames, owner, anchors, hover recorder) | `FrameCensus.lua` | clue **Screen**, **Mouse** |
| Frame guesser (sits over a hidden game frame, name words) | `FrameGuess.lua` (`ns.GuessRowFor`) | clue **Names**, **Screen** |
| Frame maps (support as data, out-of-date check) | `FrameMaps.lua`, `Tools/census/census.py` | the **output format** |
| Scan frames page (list, tick, RowPeek outline) | `UI/FrameScan.lua`, `UI/RowPeek.lua` | the seed of the result list |
| Fight ledger + Methods (Auto suggests) | `Conflicts.lua` | clue **Conflicts** |
| Addon kit (baseline vs solo, 615 probes, NOT COVERED) | `Tools/addon-kit/`, `Dev/AddonKit*.lua` | clue **Proof** |
| Ready recipes + per-addon notes | `Dev/*SupportTest.lua`, `Tools/addon-kit/addons/*.md` (35) | tells Learn how to start an addon |
| Answers to check against | 56 `Support/*.lua`, `Tools/offline/addon-frames/*.txt` (26), kit baselines and runs, `misses/` | the **truth set** for the backtest |

The Dec 18 plan (`addon-autosupport-plan.md`) built the parts. What it lacks, and 2.0 adds:
(1) a single entry that runs them together, (2) a way to **combine** their answers,
(3) a **score against what we know is right**, (4) a page a stranger can use.

## 2. The pipeline

```
 pick addon ─► Learn ─┬─ Code ──────┐
                      ├─ Screen ────┤
                      ├─ Names ─────┤
                      ├─ Mouse ─────┼─► votes per frame ─► verdict ─► draft map ─► Proof ─► Add support
                      ├─ Look-alike ┤        (Fuse)         sure / ask / leave      (kit)
                      ├─ Settings ──┤
                      └─ Conflicts ─┘
```

### 2.1 The clues (each one answers: "what is this frame, and what should happen to it?")

| Clue | Reads | Says | Exists? |
|---|---|---|---|
| **Code** | the addon's Lua/XML text, every client's copy | names and patterns, SetAlpha hooks that turn the mouse off, strata, CVars it sets, libs | scan_addon.py (text only) |
| **Screen** | `EnumerateFrames`, owner, parent chain, anchors, size, shown or not | frames that draw, who made them | FrameCensus |
| **Names** | name words, "sits over a hidden game frame" | which Standard Frames row it stands in for | FrameGuess |
| **Mouse** | hover recorder | frames that only show under the mouse, their holder | FrameCensus hover |
| **Look-alike** | fingerprint of the addon (libs, frame-name shapes, dependencies) vs the 56 we support | "built like Bartender4: bars", reuses that file's decisions | **new** |
| **Settings** | the addon's saved table (visibility, mouseover, combat fade) | "it fades itself": follow its alpha, not fight it | **new** (reads the table; changes nothing) |
| **Conflicts** | CVars it sets, features of its own that do what ours does | candidate Conflicts rows | scan section 5 + ledger |
| **Proof** | applies the draft for the session and runs the kit | hide / stay hidden / come back, mouse while hidden, every frame covered | kit (needs a "draft" source) |

Rules: a clue only **reads**. Nothing is written to another addon's frame, never `Show()` on it (RowPeek rule).
All clues run in sliced passes (1.5 ms/frame like the census); nothing runs unless the button is pressed.

### 2.2 Fuse (how votes become a verdict)

Per frame, each clue gives `row?`, `action?` (row / follow own alpha / leave alone / hover-by-rect /
no secret alpha) and a weight. Verdict = the action with the most weight, and

- **Sure** (green): two or more clues agree and none objects → added without asking.
- **Ask** (amber): clues disagree, or only one spoke → one tap question, with the frame outlined on screen.
- **Leave** (grey): window, settings panel, helper, tooltip (the same decisions we write in the "left alone" lists).

Weights start equal and are **fitted from the backtest** (section 3), per kind of frame, so the
tool learns which clue to trust for bars versus plates versus chat. Fitting is an offline Python
step (`Tools/supportlab/fit.py`), its result a small data table in the repo, reviewed like code.

### 2.3 Output

One thing only: a **frame map** (`FrameMaps.lua` format) plus a short list of **recipes** for
what a map can't say. A recipe is a named, tested piece of logic taken from what hand files do
today: `hoverByRect`, `noSecretAlpha`, `followOwnAlpha`, `fadeWithRow`, `leaveAlone`, `partyStandIn`,
`questTracker`, `chatPart`. Learn picks recipes by clue, never writes new Lua. A frame needing logic
no recipe covers is flagged **Needs a person** and listed in the result with what's known;
that is the honest edge (ElvUI, EllesmereUI, chat, quest dialogs stay hand-written at first).

The game can't write files. The page keeps the draft in `CinematicDB.supportLab`; `Tools/supportlab/write.py`
turns it into `Support/<Addon>.lua` / a map, in the house style, plus both TOCs and the guide lists.
Dev only: **Try** applies the draft to this session (not saved).

## 3. The test: redo what we already did

**Rebuild** = for an addon we support: hide our hand-written support for it (a dev switch,
`ns.SupportLabPretend[addon]`, read where `ns.ADDON_FRAMES` rows and `WhenAddonLoads` setups
are registered), run Learn, compare with the hand file.

Per frame the compare gives one of: **Same** (same action and row) · **Missed** (hand has it, auto
doesn't) · **Differs** (found, other row or action) · **Extra** (auto has it, hand file doesn't).
Score = Same / (Same + Missed + Differs), shown as a ring. **Extra is not a penalty:** each one goes
to a person, because it is either a false find or a bug in our hand support (FishFry's loot lines
were this kind). Traps count too: hover-by-rect, no-secret-alpha, follow-own-alpha are scored like frames.

Every Missed / Differs gets a **cause** (which clue should have seen it, and why it didn't) and is pinned
as a case, the way `misses/` works: it must FAIL now and pass after the clue is fixed. So each round the
score can only rise, and the gap list is the to-do list. This is the loop the user described.

Honest limits:
- Rebuild needs the addon **installed** (its frames). 26 of the supported addons aren't installed here;
  they can only be tested from the static Code clue and old census logs. They fill in as addons are installed
  (`backfill.md`). The scoreboard shows "Not installed" for them, never a fake score.
- The truth set is what a person decided, so it includes our past mistakes. Extra and Differs are reviewed, not assumed wrong.
- Frames an addon only makes in a state (dungeon, vehicle) need that state; the addon's ready recipe gets there when it can.

Offline first (no game): the Code clue and saved census logs run through Fuse against the 26
`addon-frames` lists in seconds (`Tools/supportlab/backtest.py`), so weights are fitted before any game run.
The in-game run is ONE self-running test (`ns.TestKit.Define`): for each installed supported addon,
Rebuild, record, restore. Queue it once; read the log; fix; again.

## 4. The page: Addons > Support Lab (dev)

Design rules for this page (user rules + "think Apple"):

- **One primary action per screen.** Home: Learn. Result: Add support. Nothing competes.
- **No sentences.** State shows in the control (ring, dots, pills). Explanations are hover tooltips. A
  sentence on the page means the layout failed.
- **Generous space, one accent** (the menu's gold, only on the primary button and the ring). Everything else
  is quiet greys; green / amber / grey are the only other colors, and always with a shape or word, never color alone.
- **Rounded everywhere** (`ns.RoundBox` on cards and buttons, not per list row; one shared highlight).
- **Honest to the game:** drawn at the settings window's width, with the game's font, rings from the existing
  ring art, no blur, no SF font, no emoji, no shadows the game can't draw.
- **Progressive:** three screens in a line (Pick → Learning → Result), a back chevron, no tabs on Home.

Screens (all in the mock):
1. **Pick**: segmented *Add support | Test*; search; addons as rounded rows with a state pill; Learn on the row;
   **Learn all new** at the bottom.
2. **Learning**: one ring; the eight clues light up as they finish, each with its count.
3. **Result**: the ring says how sure (Sure / Ask / Leave as three numbers); frames grouped; each shows its row,
   which clues agreed (eight tiny dots) and a confidence bar; the mouse on a row outlines the frame on screen (RowPeek);
   **Try** and **Add support** at the bottom.
4. **Ask**: one frame at a time, outlined on screen, with the clues' disagreement as chips and three answers:
   its own row · fade with a game row · leave alone. An answer is remembered as a vote with a heavy weight (and later fits the weights).
5. **Test (scoreboard)**: every supported addon with its score ring, "Not installed" greyed, **Rebuild all**.
6. **Compare**: hand vs auto, side by side per frame: Same / Missed / Differs / Extra; gaps with their cause; **Pin gaps as tests**.
7. **Proof**: the kit's stages as a stepper (baseline, addon alone, rows, every frame covered, hover), one verdict.

Where it lives: a new part on the Addons hub next to Scan frames (which becomes Learn's "advanced" view, kept).
Per the "ask where settings go" rule this is **question 2 below**.

## 5. Build list (one build, one test run, one commit, per the no-phases rule)

| # | What | Files (proposed) | Offline test |
|---|---|---|---|
| 1 | Corpus: classify the 56 Support files (data / mixed / logic) and turn the data ones into the truth set | `Tools/supportlab/corpus.py`, `truth/*.txt` | each truth file reproduces its Support file's rows |
| 2 | Clue interface + Code, Names, Screen, Mouse adapters over what exists | `SupportLab/Clues.lua` | clue output on saved census logs |
| 3 | Look-alike and Settings clues | `SupportLab/LookAlike.lua`, `SettingsClue.lua` | fingerprint of each supported addon finds its nearest family |
| 4 | Fuse + verdicts + recipes | `SupportLab/Fuse.lua`, `Recipes.lua` | fixture cases, mutants (as rulewalk `--selftest`) |
| 5 | Backtest (offline) and fit | `Tools/supportlab/backtest.py`, `fit.py` | score table in a baseline file, FAIL on a drop |
| 6 | Rebuild (in game) + compare + gap pinning | `Dev/SupportLabTest.lua`, `Tools/supportlab/gaps.py` | `misses/`-style cases |
| 7 | The page | `UI/SupportLab.lua`, Menu Lab entry | Menu Lab shots, hubcards |
| 8 | Writer (draft → Support file) | `Tools/supportlab/write.py` | writes FishFry's file; diff against hand file is empty or explained |
| 9 | `/addon-support` skill becomes: Learn first, human only on Ask / Needs a person | `.claude/skills/addon-support/SKILL.md` | |

Order inside the one build is by dependency only; nothing ships in halves.

## 6. Performance

| Part | How often | Garbage | Costly API | Choice |
|---|---|---|---|---|
| Learn | on a button press, never at login | records per frame during a run, freed after | `EnumerateFrames`, `GetRegions`, `GetMouseFoci` | the census's slices (1.5 ms/frame; 162 ms total for 17k frames measured Dec 18) |
| Look-alike | once per Learn | a fingerprint table | none (names only) | compared against a small shipped table, not the files |
| Settings clue | once per Learn | none | `_G` reads of the addon's saved table | read-only, bounded depth |
| Page | while open | pooled rows, as FrameScan | none | pool, no frames made past the first fill |
| Rebuild | dev test only | n/a | n/a | dev only, not in the player TOC |

Nothing runs for a player. To measure before commit: Learn on the heaviest UI (EllesmereUI) with `Tools/perf`.

## 7. Rules this keeps

Existing players keep their settings (dev only: no saved key they have changes). One name per thing (Theirs / Ours / Both,
Standard Frames rows, Addons hub; **new names are marked**: Support Lab, Clues, Learn, Rebuild, Sure / Ask / Leave).
Gate with `ns.AddonUp`. Tests set addons up themselves (ready recipes), self-running, CineMode on, gamepad set, every screenshot opened.
No unlicensed data: maps hold frame names and roles only. No translations until release. American English.

## 8. Not known (settled by the first run, never used as fact before)

1. How many of the 56 Support files are pure data (step 1 measures it; the Dec 18 plan only guessed).
2. Whether Look-alike fingerprints separate families (Ace3 bar addons vs suites) on the 35 notes we have.
3. How much the Settings clue can read: addons keep their saved tables in many shapes.
4. Whether Rebuild's "pretend unsupported" switch can cover every registration path (`FadeWithRows`, `AddConflict`, yields, link claims).
5. The score a first Learn gets. The mock's numbers are samples, not results.

## 9. Decisions needed from you

1. **Name**: Support Lab (matches Menu Lab, CDM lab, Range Vision lab). OK?
2. **Where**: a new part on the Addons hub next to Scan frames (my suggestion; Scan frames stays as the advanced view), or replace Scan frames?
3. **First scope**: bars, trackers, meters, plates, unit-frame stand-ins as pure map + recipes; chat, quest dialogs and whole-UI suites stay "Needs a person" at first. Or aim at suites from the start?
4. **Writer**: dev draft in saved variables + `write.py` makes the file (my suggestion, the game can't write files), or only a report you paste from?
5. **Ask answers** feed the weights (the tool learns from you), or stay one-off?
6. **Mock look**: Apple-quiet inside what the game can draw (this mock). Say if you want it bolder or closer to today's menu.

## 10. Built so far (2026-12-23), said plainly

Offline only, in `Tools/supportlab/`, nothing in the game or the TOCs yet:

- `corpus.py`: classifies the 59 Support files by block nesting. 10 DATA, 5 MIXED, 44 mostly code, 191 named frames in the truth.
  **Unknown 1 answered, with a caveat:** most of the code in those files is not frame mapping (plate CVars, quest logic, chat, scanners),
  so "pure data" is rare today and Learn's job is the frame rows and traps, not whole files.
- `backtest.py` + `backtest-baseline.txt`: Code clue (frames the addon's own files name) and Names clue (window / row words), one vote,
  compared with Support + the `addon-frames` lists. First honest run: **22 installed addons scored, mean 69%** (best: Glass, HealKit,
  ForeverImmersion 100; worst: DaylightUI 27, WhisperMessenger 0). The window words were tuned on this same set, so 69% is a
  development score, not a held-out one. `--update` saves the baseline; a plain run FAILs on any drop.
- Known gaps it shows: frames built at runtime (DaylightUI's names are made from strings) are invisible to Code, so they need the
  in-game Screen clue; rows aren't compared yet (same reason); 37 supported addons aren't installed here.

Not built: the in-game clues and Fuse in Lua, Look-alike, Settings, Rebuild, the page, the writer, the skill change (plan section 5, steps 2-4 and 6-9).

## 11. Reaudit after eight in-game runs (2026-12-23)

Said plainly: what the plan promised, what runs 1 to 8 showed, what to change.

### 11.1 Where it stands (run 8, the nine supported addons plus EllesmereUI)

Hand-written frames the tool should reproduce: 64. Reproduced (Same) 8, Asked 14, Missed 42. 36 of the Missed are
EllesmereUI, a whole-UI suite the plan itself said stays hand-written (section 2.3). Without it: 27 frames,
**Same 8 (30%), Asked 13 (48%), Missed 6 (22%)**. Polestar 60%, FishFry 50%, HealForever 20%, the rest 0%.
The offline backtest says 69%: it measures something else (does the verdict on a frame name match), on the set the
window words were tuned on. The two numbers must not be read as one.

### 11.2 What is wrong with the plan as built

1. **Only four clues have ever voted.** In every gap line the voters are Code, Names, Screen and the late Size clue.
   Look-alike (family is empty for every loaded addon), Mouse, Settings and Conflicts never appear in a non-Same line
   (Settings gave one trap line, on Glass). The "eight clues in a ring" is today a four-clue tool plus three decorations.
2. **The hard gap is not a missing clue, it is frames that do not exist yet.** 12 of the 14 Asks read `seen: no frame`:
   made later by the addon (a quest tracked, a group joined). Screen, Size and Mouse need a live frame, so the only voter is
   Code, one vote, which can never reach Sure. The Ask screen then outlines nothing, because there is nothing to outline.
   Slash-command "waking" would not make them (checked in the source) and has side effects: not built.
3. **Weights are still equal; fit.py was never built.** Section 2.2 promised weights fitted from the backtest. That is the
   cheapest big step left and it needs no game run.
4. **The Rebuild test is circular in two places.** It compares against hand support that is still live (plan 3 said hide it
   first), and Extras are now cleared by asking the live follow list (`ns.IsFaded`). So Rebuild can no longer find a real
   Extra, a bug in our hand support, which section 3 listed as one of its jobs. It is fine for a new addon, where nothing is followed.
5. **The score punishes the right answer.** An Ask whose suggested row equals the hand row scores 0, like a miss. Code-only
   Asks carry no suggested row at all, so they cannot be right.
6. **Never run in game:** Proof (the kit stage), the writer path (Add support to `write.py`), Retail, and a held-out addon.
   The first new addon learned (FreeGridBars) gives Own row to FGBEditBar, FGBMenu and FGBOverlay, which look like windows;
   nobody has checked them. Every number above is on addons we already know.
7. **The loop is too slow for logic.** Eight runs, two wasted, each for a clue change. The census records are not kept, so a
   clue change cannot be replayed offline (the rule: replay recordings before a rerun).
8. **Page vs mock:** the mock's confidence bars, clue dots and row choices are not built; the Ask card prints a code sentence.

### 11.3 What to do, in order (no new in-game run until 1 and 2 are done)

1. **Replay harness.** The test saves each addon's named census records (a few hundred lines, not the 4000) to the log;
   `Tools/supportlab/replay.py` feeds them to `SL.Learn` offline (lupa, as the other offline checks). Every clue change is then
   scored in seconds. Replaces the loop of runs for logic.
2. **fit.py on the corpus.** Learn, from the 191 named truth frames and the Support files, which name shapes (suffix words,
   numbered, template, XML vs Lua, made through a wrapper) mean "handle", "leave" or a row. A frame with only a Code vote and a
   confident shape becomes Sure, with the row suggested. Held-out check: fit on half the addons, score the other half (the first
   honest score, since the window words were tuned on all of them).
3. **Change the score.** Same, Right ask (suggested row equals hand row), Wrong ask, Missed. Suites (EllesmereUI, ElvUI)
   shown as Needs a person, outside the score. Hide hand support during Rebuild as plan 3 said, or label the Extras column "not comparable" while it is live.
4. **Cut the dead clues from the page and the claim** until they speak: Look-alike needs the library fingerprint on addons
   that have one (it found no family for any loaded addon, so check it offline first); Mouse and Conflicts stay as data, off the headline.
5. **One held-out in-game run:** Learn three addons we do not support (FreeGridBars, QuestieDB and one more), you judge each
   Sure and Ask by eye, and Proof and the writer run on one of them. This is the only number that says whether the tool is useful.
6. Then the page work (confidence, suggested row on the Ask card) and a Retail run.

### 11.4 Stop rule

Run 9 only after steps 1 to 3, or if a run is needed for the page. Post-mortem (`testqueue.py postmortem`) is due at run 9.
If the held-out run (step 5) shows most Sure frames wrong, the plan changes from "adds support by itself" to "drafts the file for a
person to check", which the writer already supports.

### 11.5 Steps 1 to 3, built (2026-12-23)

1. **Replay harness, built.** The in-game test now writes one `SLREC|` line per candidate frame (shown, size, anchor, row guess,
   parent chain, refuses, hover, and two answers only the game has: our support follows it, our support leaves it alone).
   `SL.Learn` takes `opts.records` and skips the census; `Tools/supportlab/replay.py` reads the saved log, runs
   `Tools/offline/supportlabreplay.lua` and prints each addon's score; `--check` fails unless the replay equals the game's own
   score. Offline test covers Learn from records. **It needs one recording run** (run 9) before it has data.
2. **fit.py, built, and the answer is no.** On the 843 frames our hand support decided (22 addons: 27 handled, 816 left alone),
   a held-out name-shape model (leave one addon out) flags at best 26% handled at its strictest cut, 5 to 10% at looser ones.
   Name words alone cannot tell the frames we handle from the many we leave alone. The base rate is 3%: a code-only Ask is
   rightly an Ask, and "its code creates it" is a weak vote. Not built into the engine; `fit.py` stays as the held-out measure
   (`rules + Shape` 48% right, worse than the rules' 65% on the frames they decide). Consequence for the claim: **Sure frames on
   name evidence alone are mostly wrong** (the rules' Sure is 14 right, 141 wrong against our own decisions), so Sure needs a
   live signal (Screen, Size, Mouse), which only the replay can now test.
3. **Score changed.** Asks whose suggested row matches the hand row are counted (`right`, shown as "Asked 14 (5 right)"); suites
   (EllesmereUI, ElvUI, DaylightUI) show "Needs a person" and are outside the score. Hiding hand support during Rebuild is not
   done: the Extras column stays "not comparable" until it is.

Next: run 9 records. Then clue changes are tried on the replay first, in this order: (a) is a frame that is a piece of another addon
frame (parent chain inside the addon) a leave? (b) does Sure need Screen or Size to agree with Code?, measured on the replay's frames
against the hand decisions.

### 11.6 Run 9 read, and the first thing the replay settled (2026-12-23)

The replay of run 9's recorded frames equals the game's own scores for all 11 addons (`replay.py --check`). Clue changes are now tried
offline in seconds. (Two bugs found on the way: the saved log lives in `CinematicDev.lua`, and escaped quotes cut lines short.)

Verdicts against what our hand support decided, suites out (`replay.py --table`, 11 addons, run 9):

| Evidence | Hand handles | Hand leaves | Nobody decided |
|---|---|---|---|
| Ask on the code alone | 14 | 81 | 27 |
| Ask on names alone | 0 | 14 | 0 |
| Ask with a size | 2 | 0 | 10 |
| Sure with names + size | 3 | 0 | 10 |
| Sure with code + size | 3 | 2 | 0 |
| Leave (code) | 1 | 52 | 12 |

So a code-only Ask is wrong 85% of the time, and 95 of them is not a question list a person will answer. **Changed:** a frame only the
code names, with no live vote (screen, size, mouse, a person) now waits as "not seen yet" (`counts.later`) instead of Asked: Asks fell
from 169 to 14 on the replay, and the 2 hand-handled frames left in Ask are both size-backed. The score is unchanged (an Ask scored 0
anyway); the 14 hand frames become Missed, "named in the code, not on screen". The page shows "(n not seen yet)" under the counts.
Sure with live evidence is 7 right, 7 wrong, 10 undecided: not yet good enough to add by itself (see 11.4).

### 11.7 Sure rules, run 10
Piece / inside-a-game-window / name-prefix votes: Sure frames were 7 hand-handled, 1 hand-left (a suite frame), 0 undecided on two recordings. Replay equals the game. Open: a held-out judgement on FreeGridBars' three asks, the writer path and Proof in game, Retail.
