# Bars through a fight (B66): test ledger
Goal: see in game whether SimpleSpellEfficiency 0.3.0-beta + Cinematic block calls / move or hide the action bars in one fight (bug B66, Tools/bugs.md). No cause assumed.
Code: Dev/BarsFightTest.lua (/cine debug barsfight), Dev/BarTaintCatch.lua, UI/WhyChanges.lua, Diagnostics.lua ~800

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | In one short fight with SSE loaded, which ADDON_ACTION_BLOCKED/FORBIDDEN fire (addon, action, count)? | forever | open | run 1 |
| Q2 | Do MainActionBar, MainMenuBar, MultiBar*, StanceBar, PetActionBar, BottomManagedFrameContainer lose a position, hide, or change alpha/position before / pull / during / after? | forever | open | run 1 |
| Q3 | What does the "Who changes it" log say about MainActionBar? | forever | open | run 1 |
| Q4 | Does Dev/BarTaintCatch fire, and what is tainted? | forever | open | run 1 |
| Q5 | Is SSE enabled on any character? | forever | NO on disk: "SimpleSpellEfficiency: disabled" in every Sapo-* AddOns.txt (checked 2026-12-16); the test sets the list to Cinematic + SSE with ns.SoloAddons (as q56a1 had: "addons 2") and one Reload | disk |
| Q6 | Is a Cinematic-only comparison wanted? | forever | NOT queued: costs a reload + second fight; ask the user | task |

## Known before (no test needed)
- q56a1 (whychanges, same two-addon list, 1 fight 23 s): hooks clean, 0 blocked. One fight; not enough to conclude.
- B66 log: 499 blocked, all SSE, 12x MainActionBar:SetPointBase(); read from the player's log only, never seen here.
- Unit frames' SetPoint blocked in combat on protected frames (rule retail.unitframes.setpoint-blocked-in-combat); bars' SetPoint in combat is expected to be blocked for addons.

## Plan tree
Q1 none, Q2 nothing moved -> one fight didn't show it: not a cause; ask the user for the player's other addons/longer fight. Q1 blocked by SSE + a bar moved/hid -> read who changes it (Q3) and the taint scan (Q4), then the Cinematic-only run (user's OK). Q1 blocked and nothing moved -> blocks alone aren't the vanishing.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 q78f7 | 2026-12-16 | barsfight full | Q5 setup works (solo to Cinematic + SSE, one Reload, SSE 0.3.0-beta loaded). Seen before the fight: MainActionBar shown true, alpha 0.0 (CineMode fade), 1 point, BOTTOM of UIParent -141,42, protected | test bug: MainMenuBar does not exist on Forever (nil global); Read() returned no `shown`, the join errored at BEFORE, run stopped before the fight. Fixed (a missing frame reads "missing"). Left the addon list set (soloAddons on, step 3 never ran): /cine debug solo off or the next run's step 3 |
| 2 q18ae | 2026-12-16 | barsfight full | Q1: 0 blocked/forbidden calls from anyone in one 17 s fight (Mage lvl 6, Elwynn, only CinematicDev + SSE 0.3.0-beta loaded). Q2: no bar lost its position or got hidden; MainMenuBar does not exist on Forever; MainActionBar etc. alpha 0 -> 1 by CineMode's fade before the pull, 1.0 at pull/end/after; positions identical before/pull/end/after. Q3: "No one is fighting over it", one line, Cinematic faded it to 99%. Q4: BarTaintCatch did not fire (nothing blocked). Shot: bars visible after the fight | NOT shown: B66 itself did not reproduce; SSE's blocks need whatever the player has that this run lacked (their 14 addons, a longer or bigger fight, a level-6 mage's few spells vs their class/spec, SSE settings). |
