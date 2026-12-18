# Frame census, Scan frames, methods: test ledger

Plan: Tools/addon-autosupport-plan.md (section 14 = what was built). Test: `/cine debug census`
(Dev/CensusTest.lua). Offline: census.lua, framemaps.lua, methods.lua, rowpeek.lua, census.py --selftest.

## Questions the first run answers (plan section 12)
- Q1 `EnumerateFrames` creation order: step `census` logs "order check: N of M agree". 95% or more = trusted.
- Q3 `GetMouseFoci` shape on this client: step `mouse` logs type, count, first entry.
- Q4 how many frames a real UI has with this addon set: step `census` logs frames read of scanned.
- Q5/Q6/Q7 (Show hooks taint, Wrap parent, library owners): not probed by this run (Wrap parent not built).
- The Scan frames page draws (shot), a hovered row outlines its frame (shot, outline asked as the poll asks).
- The Conflicts page's Method column (only if the account has a fight or clash row).

## Runs
- Q1: not run.

## Runs so far
- qe171: 12 pass 1 fail. Marker-order owner wrong (0 of 12); the outline test picked a hidden game frame.
- q0de7: stopped, ns.CensusDump lost in the owner rewrite.
- q11ef: 11 pass, but a taint error at RowPeek 134 (SetPoint anchoring to a frame that refuses); the list showed 58 unnamed ids.

## Reevaluation before run 4
Broke: the owner method (first build trusted an unproven order), a function deleted by a block rewrite (offline test never called it), an outline anchored without a guard.
Unknown: that a placed row's hover outlines its frame in game (this account's list had no placed frame); the Conflicts Method column (no fight or clash row on the account); GetMouseFoci returns 0 entries with the mouse idle (hover scan not exercised with a real move).
Covers: this run answers the taint fix (no error on the Scan page) and the list; it can't answer the placed-frame outline or the Method column on this account, so those stay offline-only and are named in the report.
