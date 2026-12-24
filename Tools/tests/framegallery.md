# Frame gallery: test ledger
Goal: a picture of each game frame Tools/uncovered.py skips as a "window" by strata or hidden + toplevel alone, so the user can decide fade, leave or ask.
Code: Dev/FrameGalleryTest.lua, Tools/uncovered.py (the finder fix comes after the pictures)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | What does each of the 11 HUD-like skipped frames look like on screen? | forever | DONE: Stopwatch = small 00:00:00 box; TimerTracker = big countdown numbers mid-screen; the rest draw nothing without a real event (DeadlyDebuff, StreamingIcon alpha 0, PlayerChoice timer load-on-demand) or are forbidden (PingFrame) | 2026-12-24 triage (Stopwatch missed) |
| Q2 | Which ones show without a real event, which need one? | forever | Show alone: Stopwatch, TimerTracker (own event). Need a real event: UIWidgetCenter (empty black panel), DeadlyDebuff, PlayerChoice timer, TicketStatus (top right box, pushes buffs down), StreamingIcon, StackSplit (no size). Forbidden: PingFrame. EventToast, GamepadRadial not tried | same |

## Plan tree
Each frame seen: fade it (new row, /feature ledger line), leave it (uncovered-ok.txt with why), or ask for the real event in a later run.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-24 | qeb43 | Q1/Q2 for steps 1-7 | test-bug: countdown ran into shots, PingFrame forbidden stopped the run |
| 2 | 2026-12-24 | q08c8 steps 3-11 | Q1/Q2 rest | none |
