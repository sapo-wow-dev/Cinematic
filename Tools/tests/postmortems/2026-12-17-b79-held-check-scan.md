# Post-mortem: B79, a 100 ms hitch every 5 s from the frames scan (support case, player stutter)
Date: 2026-12-17. Runs: 0 in game (a support case: recording + code reading + offline bench). Ledger: none (Tools/bugs.md B79)
Fix: 02ad929c (Frames.lua ScanTopLevelFrames), bench Tools/offline/heldcheckbench.lua, bug list a5fd179a.

## Runs (from the queue's history)
  none: the player's own /cine profiler 120 recording (v2.1.61, Forever, 386 managed frames, 113 other addons) was the only measurement.
  It showed 48 frames over 5 ms, all in Update tick > BuildManagedListStep: 24 top level frames steps of 100-107 ms
  and 24 addon frames steps of 5-10 ms, one round every 5.05 s. Nothing else of ours went over 5 ms but one 8.8 ms event.

## What went wrong
- The bug: ScanTopLevelFrames (Frames.lua) ran ns.HeldBuiltIn for EVERY added frame (ns.db.extraFrames) on EVERY scan
  round, even ones already managed. HeldBuiltIn loops all managed entries and walks each one's parents
  (O(added x managed x depth)). With ~12 added frames x 386 managed that is about 28,000 game calls a round
  (offline bench: 27,828), about 100 ms. The loop came in with 6aa0540a on 2026-11-09, inside a large bundled commit
  titled "Minimap Style: a new Style page..." (a one-line reason in a mixed commit: nobody reviewing that commit would look
  at it), and ran unchanged for 38 days.
- Why none of our perf checks saw it (all checked, none could):
  - Tools/offline/simgarbage.lua ROUND ("top level frames" 8.578) measures KB of garbage a round, not ms. The stand-in
    game has no added frames and UIParent's other children are stood in (its own comment, "SimCore.lua Core.TopLevel").
    Garbage held, time was never held.
  - Dev/PerfTest.lua "partsplit" (BuildManagedListStep part by part) logs ms a part, but its only Verdict is "the round
    finished" (r:Verdict(done == true, ...)): a 100 ms part passes. It runs in the user's own game, where the added-frame
    count is small and not recorded in the log line (it logs `managed` only elsewhere, PerfTest.lua:1469).
  - The user's own saved recordings (Tools/perf/reports, 33 files with BuildManagedListStep): the step is 1 frame of
    5-6 ms at worst, under the 5 ms "scan step" counter and the 16 ms line. So the slow case simply isn't the user's setup.
  - Tools/perf/ledger.md rows 42 and 49 looked at the update tick as a whole and called the scan "the half of Cinematic's
    cost" in garbage terms; no row asks "what scales with managed size".
- Why the player's stutter went unseen: the profiler wraps nothing unless ns.profiling is on (Profiler.lua:374-379,
  ns.Profiled returns fn directly), so outside a recording nothing times a step. The slow-calls list (Profiler.lua:64,
  SLOW_MS = 8) and the "scan step over 5 ms" count (Frames.lua:2268; the slow-calls list itself came in 33826b29) exist, but only inside a
  recording the player chooses to run. Nothing writes a line to /cine log when one step goes over 16 ms in normal play.
  The player had to guess to run /cine profiler 120 (they asked Sapo if they should), and Cinematic's own log had no
  sign of the problem.
- Support process (this conversation), what cost time:
  - First answer: the reply asked the player for a version and /cine log. Reasonable with no log, but the two-command
    ask was the "back and forth" the user dislikes.
  - First hypothesis, after the recording: "UIParent has a huge child count" (from the 80 KB/s garbage and the 100 ms).
    It was a guess presented as the likely cause and put into the draft reply (a question to the player about
    `UIParent:GetNumChildren()`). The recording itself contradicted it: the addon frames step walks the same
    UIParent child list with similar per-child work and costs only 5-10 ms. Only re-reading ScanTopLevelFrames
    (not just the first loop) found the second loop, the extras one, with HeldBuiltIn inside.
  - A wrong unit: "on my machine the same step costs 8.6 ms" came from simgarbage's ROUND table, which is KB, not ms.
    It went into the first draft reply and into the B79 row of Tools/bugs.md ("8.6 ms on the dev machine").
    The user's recordings show 5-6 ms worst. Needs a correction in the bug row (this session did not edit it).
  - The draft reply asked two questions the user did not want to send; it was rewritten with none.
  - Two intermediate steps hit the 200-locals cap in Frames.lua (load.lua:86) and the offline stand-in's UIPanelWindows
    answering "stub" for any name (so every added frame looked like a window and was skipped): both cost bench runs.

## What would have caught it before the run
- On the first pass of the recording: it named ONE step (BuildManagedListStep) every 5.05 s, 24 times, at a constant
  100-107 ms. A constant cost with a fixed period is a per-round loop, not data-dependent noise. The right first move
  was to list every loop in that step's parts for work that scales with a count the player can raise (managed frames,
  added frames, UIParent children) and read each in full, before forming a hypothesis. That is what found HeldBuiltIn.
- At commit time on 2026-11-09: a loop that calls a function which itself loops every managed entry, inside a per-round
  scan, is a visible shape (nested loop over ns.managed). A bench scaling added frames x managed would have shown it.
- In the field: a one-time log line when a single tick step exceeds 16 ms would have put it in every /cine log the day it
  first happened for any player (the first support report would have been an error-style line, not a mystery stutter).

## Changes made because of it
- Frames.lua ScanTopLevelFrames (about lines 1638-1670): the held look runs only when ns.managedVersion changed since
  that frame's last look (ns.heldLookAt cache, on ns for the 200-locals cap); ns.perfOld.heldCheck is the old way.
- Tools/offline/heldcheckbench.lua: 12 added x 386 managed, old 27828 -> new 36 game calls a steady round, same managed
  list, changed list looks again, a frame that comes to hold a managed frame is dropped, garbage 0.05 KB a round.
- Not made (recommended below): the scan-wide scaling bench, the field alarm, the PerfTest verdict on ms,
  the support skill line, the B79 row's "8.6 ms" correction.

## Prevention, ranked by effort saved (recommend, not built)
1. Field alarm (cheap, biggest): Core.lua OnUpdate's tick step runner (the `Step(ns.BuildManagedListStep)` call,
   Core.lua:6693-6704) times each step with debugprofilestop (two calls a step, no garbage, a scan step runs about
   once a 12 frames) and, when one takes over 16 ms, writes ONE Log("cpu", "slow step: <part> <ms> ms, <managed> managed,
   <extras> added") per session per part name, also counted in the /cine log summary. Check: an offline test that stubs
   debugprofilestop and runs a step 30 ms: exactly one line, a second 30 ms: none, no table made in steady state
   (the garbage bench style used in heldcheckbench.lua). Cost to build: small (one local, one table keyed by part).
   Saves: the next 100 ms step arrives in the first /cine log, no recording needed, no round trip with the player.
2. Scan-wide scaling bench (medium): extend Tools/offline/heldcheckbench.lua into scanscaling.lua: build the stand-in with
   N added frames, M managed, K UIParent children, and for each BuildManagedListStep part print game calls a round at
   (N, M, K) and (2N, 2M, 2K); FAIL a part whose calls grow faster than linearly in M, or at all with N/K in a steady round
   once its cache is warm. Record the 2026-12-17 numbers as the baseline in the file header (the ratchet style of
   simgarbage's ROUND table, but in calls, which the offline stand-in can count and the garbage table cannot). Cost to build:
   medium (the stand-in already has CreateFrame and the Counted wrapper from heldcheckbench). Saves: every future scan loop
   is caught at the commit that writes it, not 38 days later by a player.
3. /support skill line (cheap): in .claude/skills/support/SKILL.md step 3 ("Find the cause") add: a recording that names
   one step at a constant period and constant cost is a per-round loop: read that step's every loop in full and list what
   each scales with before naming a cause; and "never put a number from simgarbage's ROUND table in a reply: it is KB".
   Check: the skill's own text; no code. Saves: the wrong first hypothesis and the unit slip (this case's lost time).
4. PerfTest verdict on ms (cheap): Dev/PerfTest.lua partsplit (about line 1658) fails when any part's ms in a round is over
   16 ms, and logs the added-frame count (#ns.db.extraFrames keys) and the managed count in the same line, so a recorded
   run can be compared across setups. Check: the next /cine debug perf run prints the counts and a verdict. Saves: nothing
   alone on the user's small setup (it would still pass), so only worth it with item 2's synthetic counts. Not recommended
   by itself.
5. Scan-wide audit (one-time, medium): read every loop reached from BuildManagedListStep once and write the table in
   Tools/audits/: scanners (Support/*.lua), ScanTopLevelFrames, ScanAddonFrames, FindIssueReporter, FindBarArt,
   StartTotemTimers, RefreshDetached, FindMinimapHeader, RecomputeNesting. Already seen in this session:
   - ScanTopLevelFrames, extras loop: per added frame x per managed frame: NOW cached (this fix).
   - ScanTopLevelFrames, UIParent:GetChildren loop (only while a meter/swing row is handled): per UIParent child,
     builds a table each round ({ UIParent:GetChildren() }): not cached, garbage a round.
   - ScanAddonFrames: per known loaded addon with match/patterns, its own UIParent:GetChildren() walk, per child
     Reachable + GetName + pattern finds: not cached; the 5-10 ms "addon frames" step in the player's recording
     (24 rounds) is this, and is NOT changed by the fix.
   - RecomputeNesting: all managed entries x parents, only when the managed count changed or every 6th round:
     bounded by design (Frames.lua:2255-2257).
   - ns.RefreshDetached, FindBarArt, StartTotemTimers, FindIssueReporter, FindMinimapHeader, the Support scanners:
     NOT read in this post-mortem.
   Saves: the second-biggest known step (addon frames) and the unread ones; best done with item 2 so the audit is a test.

## Not verified
- That the fix removes the player's stutter: only the offline bench (calls, not ms) has run; no in-game run, and the
  cause (about 12 added frames) is inferred from the arithmetic and garbage, not read from the player's saved settings.
- That the 100 ms step IS the stutter the player feels every 1-1.5 s: the recording has a hitch every 5.05 s and
  nothing every 1-1.5 s. The recording does not say if they felt the stutter while it ran.
- The user's own added-frame count (his Forever saved variables were not found by path here, only Classic Era copies),
  so "why the user never saw it" rests on his recordings' 5-6 ms worst step, not on his extras count.
- Whether other addons' frames the player added through the Find frames page or EllesmereUI's hider are what fill
  extraFrames: not read.
- The first draft reply's claim "on my own game the same step takes about 9 ms" and B79's "8.6 ms on the dev machine"
  are wrong in unit (KB); the user's recordings say 5-6 ms.

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause: other (a per-round loop whose cost scales with a count no check varied; found by a player's recording)
