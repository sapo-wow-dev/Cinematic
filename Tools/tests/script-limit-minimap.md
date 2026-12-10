# Script limit on the Minimap page's first open (Forever)

known.lua `script-limit-minimap-page` (open). "insecure scripts exceeded
execution limit for addon CinematicDev" at Diagnostics.lua:-1: the game stops
our update loops (each runs in Diagnostics.lua's ns.SetOnUpdate wrapper) once
one frame's script time is spent. The time went in ns.OpenOptions("Minimap").

## Runs
- queue run 2026-12-10 15:28 (stylelinks step 3): one 19437 ms frame, x21.
- q2778 (stylelinks cost, gamepad UI on): reproduced. First Minimap open call
  19399 ms, x50 stopped loops; the Dot names list's 294 name measures 10 ms of
  it (tooltip suspect ruled out). Second Minimap open 384 ms, third 843 ms.
  Every other page 254-1501 ms a call (slow too, not frozen). MakeLazyPages
  3953 ms. Offline (gamepad UI on) the same open: 1.2M Lua instructions, no loop.

## Reevaluation before run 4
- Broke: the guess that the time was the Dot names list's tooltip measures
  (q2778: 10 ms of 19399). The probe timed the whole open, not its parts, so it
  couldn't say where the rest went.
- Unknown: Is the 19 s in the page's OnShow (look = ApplyMenuSkin, refresh =
  the controls' Refresh, fit = FitContentHeight) or outside it (OpenOptions'
  own work: the Settings window, the HUD tab switch, the game's gamepad
  navigation on newly shown frames)? If refresh, which controls are slowest?
  Is it only the first show of the page (q2778 says yes: 384 ms after)?
- Covers: stylelinks cost again, now with ns.pageRun set per open: look,
  refresh (with the slowest controls), fit, and what's outside the OnShow, for
  the same page order. It answers where the 19 s is; the fix follows from it.

## Run 4: q529a (stylelinks cost, split)
- Reproduced: first Minimap open call 13959 ms (294 name measures, 9 ms); no
  script-limit error this time (under the game's limit). Later opens 318 and
  639 ms; other pages 162-897 ms.
- The split mostly didn't take. (Corrected after: ns.OpenOptions does NOT call
  ns.StartPageRun, only the hub tiles and PageShown's own run do; so on those
  opens the page's PageShown OnShow didn't run inside the call at all.) Only
  the second Minimap open split: OnShow 25 ms (look 12, refresh 13, fit 0),
  outside it 293 ms.
- So, a hint, not proof: the time is outside the page's own OnShow. The
  stylelinks session found the same window's gamepad navigation re-picks the
  old line after every OpenToCategory with the gamepad UI on (engine rule
  forever.gamepad.opentocategory-bounces-back): the suspect now.

## Run 6: dotname firstopen (gamepad UI off)
- Asks: is the first Minimap open slow with the gamepad UI OFF too? Tooltips,
  then Minimap twice, timed, with CinematicDB.pageTimesOn on for the step (the
  page's own look/refresh/fit lines logged). Fast = the gamepad UI's work is
  the cost; slow = ours or the Settings window's. Must be the session's first
  Minimap open (a stylelinks run before it in the same session spoils it).
- Result q1cb2 (gamepad UI off, visit 1, none counted before): Tooltips 41 ms
  a call (70 to the next frame), Minimap 86 ms (103), Minimap again 0 ms (13).
  The page's own split: show 49 ms (look 0.4, refresh 31.6; slowest the Dot
  names list 27.4). PASS.
- So: with the gamepad UI on, the same open is 150-200 times slower (13959 and
  19399 ms), every other page 3-20 times (0.2-1.5 s against 41 ms). The cost
  is the gamepad UI's work inside our open, not our code.
- Still unknown: which part of the gamepad UI's work (the navigation's
  re-pick after OpenToCategory, its walk over the page's new frames) and why
  Minimap's is so much bigger than the other pages' (its frame count, the Dot
  names list's ~98 rows?). The fix depends on it: building fewer frames, or
  opening the page another way with the gamepad UI on.

## Next probe (not queued: past the run budget, handed back)
- Set CinematicDB.pageTimesOn for the step (OpenOptions' own page run then
  fills look/refresh/fit), and time OpenOptions' parts around the Settings
  window and the HUD tab switch with debugprofilestop.
- The same first open with the gamepad UI OFF: if it's fast, the game's
  gamepad navigation over the page's new frames is the cost (every page here
  ran 0.2-1.5 s a call with it on).
