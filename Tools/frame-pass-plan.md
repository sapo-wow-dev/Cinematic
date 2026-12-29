# Frames pass: fewer whole passes (build plan)

Status 2026-12-29: changes 1 and 2 built, not committed, passed in game on Forever (q6243). **Change 3 left out by its own rule**: the
combat list worked out for the stamp alone is 8 of 76 recomputes in three replays (11%, under a quarter), and moved an answer
0 times. Seen on the way, not built: 39 of the 76 were only the kept list's age, and moved an answer 0 times too.
Cards: Tools/audits/2026-12-29-fewer-frames-passes.md, -secret-fade-steps.md. Test ledger: Tools/tests/fewer-frames-passes.md.
Code: `ns.UpdateFrames`, `ns.UpdateFadingFrames`, `tickTables.DirtyWalk`, `tickTables.FightLook` (Frames.lua); the pass's timing in
OnUpdate (Core.lua).

## What the numbers say

**The pass already works out only what changed** (`tickTables.DirtyWalk`, 2026-12-03). So the first idea, "add a dirty set", is
already built. Three recordings, 120 s each, normal, Forever:

| | 12-28 15:36 | 12-29 07:42 | 12-29 08:29 |
|---|---|---|---|
| Passes | 237 | 205 | 241 |
| A pass, average / worst (ms) | 5.98 / 13.69 | 4.26 / 12.42 | 6.36 / 13.52 |
| A cheap step (`UpdateFadingFrames`), average (ms) | 0.31 | 0.25 | 0.77 |
| Passes that walked every frame | 67 | 54 | 59 |
| Passes held whole by "PlayerFrame (faded under secret health or power)" | 0 | 34 | 75 |
| Passes woken by power, health or cooldown events | 41 | 41 | 56 |

Two facts set the order:

1. **Walking fewer frames saves little.** Measured on 12-03 (run qc59c): a frame left standing saves ~1.9 us, 11% of a pass for 92 frames.
   The rest of a pass is setup, mouse, combat list and fades. So the gain is in running **fewer passes**.
2. **Each of the 12 slowest ticks at 08:29 also worked the combat list out afresh** (2.2 to 4.0 ms of 11 to 14).

Replays (3 recorded minutes, today's code and saved settings): of 73 passes woken by those three events, 46 moved no frame's target
(power 29 of 48, cooldowns 10 of 14, health 7 of 11). Cast start, stop and channel start: 45 of 48.

## The changes

All built together, one test run, one commit. Each has its own old-way flag in `ns.perfOld`.

### 1. A player frame fading out under secret health goes on in the cheap steps (`perfOld.secretFade`)

- Now: `entry.manaSecret` turns `tickTables.fadeOnly` off, so every step of that fade is a whole pass.
- Then: the pass that starts the fade stays whole (it calls `ns.BeginSecretEase`). The steps carry it on. `ns.SetEntryAlpha` already draws
  the higher of our fade and the game's curve on the way.
- The step must also do what the pass does as the fade reaches 0: `settingAlpha`, `curveDrawn = true`, `ns.DrawSecretCurve`.
- Only fades out are concerned: `manaSecret` is set only with a target of 0.
- Whole pass as now: the game refused the curve (`ns.secretEaseOff`), a layout change, a preview, the death fade, immersive.

### 2. Power, health and cooldown events ask a small look first, out of fights too (`perfOld.calmLook`)

- Now: out of a fight each of these events runs a whole pass at once. In a settled fight `tickTables.FightLook` already asks first.
- Then: `UNIT_POWER_UPDATE`, `UNIT_HEALTH` and `SPELL_UPDATE_COOLDOWN` run that look on the next tick. The pass runs in the same tick if
  an answer moved. Several events in one tick: one look.
- Only with every frame settled in CineMode. Otherwise the pass runs, as now.
- The look must also cover what only counts out of fights: Keep up's Out of combat and In Calm Timer columns, `end: recovering` and
  `end: pet recovering` (the pass sets those times, so a skipped pass must not lose them).
- **Casts stay as they are.** Nearly all change nothing, but they pace the fade in on a cast at an enemy and set its end times.
- **`MINIMAP_UPDATE_TRACKING` stays as it is** (18 passes at 08:29). No replay has it, so how many change anything isn't known.
  The build adds a recording count, "frames pass woken, nothing moved: <event>", to settle it later.

### 3. The combat list worked out in the frame after, where nothing shows late (`perfOld.listLater`)

- Now: if the kept list is out of date, the pass works it out itself, on top of its own work.
- Then, when **only the rule facts' stamp** moved: the pass uses the kept list, `tickRest` works out the new one in the next frame, and wakes
  the pass if an answer moved.
- At once, as now: a fight, the Calm Timer, your target, a cast, gamepad mode, a setting, the spellbook, the XP bar's peek, no list yet.
- This moves work to another frame and doesn't remove any. It lowers the worst frames, not the average.
- **Not known: how often the stamp alone is the reason.** Count it in the replays first. Under a quarter of the recomputes: leave this change out.

### Left out

- **Buff peeks walking every frame** (13 to 21 passes a recording). Safe by the code, since only the buff frames go by those inputs and they
  are always walked. But it saves ~0.2 ms a pass by the 12-03 figure.
- **Chat always walked** (36 of 89 always-walked frames): ~0.07 ms a pass. It has a trap: `chatButtonsAlpha` is collected in the walk, so the
  button columns would jump to full.
- **The whole walk every 2 s:** the safety net for a missed change. It stays.
- **Rewriting or splitting `ns.UpdateFrames`:** no speed gain, and every quirk in it would need proving again.

## Expected

Upper estimates: passes avoided x (a pass less a cheap step or a look), from each recording's own averages. Change 2 counts 60% of its passes.

| | 12-28 15:36 | 12-29 07:42 | 12-29 08:29 |
|---|---|---|---|
| Change 1 | 0 | 136 ms | 419 ms |
| Change 2 | ~140 ms | ~95 ms | ~200 ms |
| Of all pass time | ~10% | ~26% | ~40% |
| A frame | ~0.02 ms | ~0.02 ms | ~0.075 ms |

At 08:29 all of Cinematic was 1.55 ms a frame, so this is about 5% of the average there. What it's for is long frames: ~110 of
241 passes gone. 445 frames were over 5 ms, and passes can't be the cause of more than 241 of them.

## Old against new

### Offline

`Tools/offline/framesdirty.lua` already plays the same minute through old and new code and compares every frame's alpha. Run today: ALL PASS
(1373 of 1373 and 807 of 807 the same). Extend it, don't start another:

- **Modes:** `old` (all three flags on), `new`, and each change alone.
- **What is compared**, per frame: our alpha, its own alpha, its target, clicks on or off, the hidden floor, `curveDrawn`, whether its secret
  fade is on. Also the chat button columns and the resource bars' levels.
- **How:** by time, not by pass number, since the new code runs fewer passes.
  - Targets: the same on the same tick (change 3: one tick later at most).
  - Alphas while fading: within 3 frames, as `unitpartsfade.lua` allows (the old pass ran every other tick).
  - Everything settled: exactly the same.
- **Skipped passes:** after each look that says "nothing", the old pass is run in a copy process at that moment. It must move nothing.
- **Cost:** whole passes, looks and list recomputes counted, old and new. New must have fewer passes, or the check fails.

States to cover:

| Change | States |
|---|---|
| 1 | health secret, power secret, both; fade out from full and from halfway; hurt again, healed to full, mouse on it, target taken, a fight starting, each mid-fade; the game refusing the curve; the stand-in bars; an addon's player frame |
| 2 | each event with an answer that moves and one that doesn't; several in one tick; in the Calm Timer, out of it, as it ends; each Keep up column; pet; a cooldown ending; an event while a frame fades |
| 3 | each reason alone, and the stamp together with each of the others; a rule word flipping and flipping back within a tick |

**Broken on purpose, each must FAIL:** the step leaves out `curveDrawn`; the look always says "nothing"; the look drops the recovering time;
the later list never wakes the pass; a target change treated as a stamp change.

Existing checks to run with it, through `many.py`: `secretease`, `fadecheap`, `unitpartsfade`, `fightpassmatrix`, `passwake`, `combatshownhold`,
`keepupwalkmatrix`, `tickrestmatrix`, `factslookmatrix`, `heldwords`, `powerbardipmatrix`, `modules`. The matrices for both clients. The new
modes and scenarios are separate processes, so they go through `many.py` too, three at a time.

### In the game

One run on Forever, extending `/cine debug perf`, old and new in one session with `Steps.AB`. Out of a fight, CineMode on, gamepad mode set:

1. The player frame faded out by the test, repeatedly, old and new: passes, ms, the longest frame.
2. The three events' handler called with nothing changed, old and new: passes and ms.
3. Every frame's alpha read at the end of each half: the same.

Secret health only comes up in real play, and the bench can't prove the game accepts the curve in the steps. So the test must check that the
player frame really was under it, and say "not proven" if not. Before it's queued: the setup checked on disk against the saved settings.

After that, one normal `/cine profiler 120`. The line "PlayerFrame (faded under secret health or power)" must be gone.

## Risks

| Risk | Guard |
|---|---|
| 1: the player frame blinks or stays hidden when you're hurt | the secret states above, `secretease`, the in-game check |
| 2: a frame comes up late, because the look doesn't ask something the pass reads | the old pass run after every "nothing"; the 5 s safety pass stays |
| 3: a row shows a tick late | the stamp alone only; everything you do yourself stays at once |

Medium risk overall: change 1 touches your own frame while hurt, the most visible of the three. Any change can be dropped alone.

## Build order

1. Count the reasons for each list recompute in the replays (decides change 3).
2. Extend `framesdirty.lua` and see it pass on today's code, with each broken version failing.
3. The changes, each with its fix card in `Tools/audits/`.
4. All checks, then the one game run, then the ledger and one commit.
