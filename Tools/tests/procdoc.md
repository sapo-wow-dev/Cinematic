# ProcDoc support: test ledger
Goal: ProcDoc's proc alerts (unnamed pieces and the game's in-fight copies in ProcDocAuraContainer) fade and come back with one Addons row, and its code doesn't hurt the game's own Cooldown Viewer.
Code: Support/ProcDoc.lua. Tests: Dev/ProcDocSupportTest.lua (/cine debug procdocsupport), the addon kit (`addonkit ProcDoc`). Notes: Tools/addon-kit/addons/ProcDoc.md.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Our scan holds ProcDoc's unnamed alert pieces and the row hides and shows them? | forever | YES: 10 pass, 0 fail | q40e8 |
| Q2 | ProcDocAuraContainer is held by the row, and SetAlpha works on it with the combat lockdown on? | forever | YES: at the lock and 3 s in | qe210 |
| Q3 | Which state makes Cooldown Viewer errors tainted by 'ProcDoc' fire at ProcDoc's logout setup (PLAYER_LOGOUT -> CDM.Setup)? | forever | OPEN: seen once, qd7a5 (08:29:05.28, a reload 19 s after a pull); not at the other reloads | qd7a5 |
| Q4 | Does ProcDoc's logout setup, called by hand, throw out of a fight, in one, or 18 s after? | forever | NO: pcall true, ProcDoc_LastError nil, 0 errors, in all three states (its script may wrap its own errors, so nil is only what it reports) | qda7a |
| Q5 | What was different at the qd7a5 logout (HealKit solo reload, 08:29:05.28) that the three hand calls don't have? | forever | OPEN: not reproduced; the real PLAYER_LOGOUT order (other addons' logout work, the solo reload's addon list change) isn't covered | qda7a |
| Q6 | Does a real reload out of a fight, 18+ s after a pull, raise the Cooldown Viewer errors, and does ProcDoc's setup change anything? | forever | NO errors (the log's ProcDoc-tainted count is still the 3 from qd7a5); trace has 132 lines and none starting "setup:", so TrackWanted and UnhideRows changed nothing | q0943 |

## Plan tree
Q4 throws out of a fight: it is the setup's own calls (TrackWanted / UnhideRows) whatever the state; log what they change. Throws only in or after a fight: the Cooldown Viewer's cooldown values are secret then, and any tainted refresh of it breaks; nothing for us to fix, tell the user it is ProcDoc's. Throws nowhere: the trigger was the reload itself (the solo reload's other work); look at the order at that logout.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-18 | addonkit ProcDoc (q40e8) | Q1 | Q2: the aura container wasn't made |
| 2 | 2026-12-18 | procdocsupport (qd7a5) | | Q2: measured before the lock |
| 3 | 2026-12-18 | procdocsupport (qe210) | Q2 | Q3 |
| 4 | 2026-12-18 | procdocsupport (qda7a) | Q4 | Q3, Q5: not reproduced |
| 5 | 2026-12-18 | procdocsupport (q0943) | Q6 | Q3, Q5: a real reload after a fight, trace on: 0 errors, no "setup:" trace line (it changed nothing) |

## Reevaluation before run 4
- Broke: the guess that the three Cooldown Viewer errors came from the fight in qd7a5. Their time (08:29:05.28) is the same millisecond as the logout lines, the fight had ended by 08:29:03 ("fight false"), and ProcDoc's PLAYER_LOGOUT script (cdmFrame, CDM.Setup) is its only code at logout.
- Unknown: whether CDM.Setup throws at all by hand; in which state (out of a fight, in one, 18 s after); whether `TrackWanted` or `UnhideRows` changed anything (ProcDoc's trace is off); why the other reloads in the same session raised none; why a cooldown value was secret out of a fight.
- Covers: three calls of its script by hand in one run, each logging pcall, ProcDoc_LastError and the kit's per-step error count: out of a fight, at the lock and 3 s into one, and 18 s after. It doesn't turn its trace on, so what the setup changed stays unknown, and it can't say why the value was secret; those wait for this run's answer.

## Reevaluation before run 5
- Broke: the plan that calling its logout script by hand would show it: it raised nothing in three states (qda7a), so the trigger isn't the script's calls alone.
- Unknown: whether a real PLAYER_LOGOUT raises the Cooldown Viewer errors again (once in qd7a5, not at the other reloads); what ProcDoc's setup changed at a logout (its trace was off); whether the errors need the reload to come after a fight; why a cooldown value was secret.
- Covers: ProcDoc's trace on, the fight and the hand calls as before, then a real reload (the kit's Reload button) with the trace on, and its lines about setup and the Cooldown Manager logged after. Answers Q3 and Q5 if the errors come again with the trace saying what the setup did. If they don't come, that is itself the answer that they need something else at that logout (the HealKit solo list change) and this can't force it.
