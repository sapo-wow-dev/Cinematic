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
- The split mostly didn't take: ns.OpenOptions calls ns.StartPageRun, which
  sets ns.pageRun = nil while CinematicDB.pageTimesOn is off, so the probe's
  table was gone before the page's OnShow. Only the second Minimap open split:
  OnShow 25 ms (look 12, refresh 13, fit 0), outside it 293 ms.
- So, a hint, not proof: the time is outside the page's own OnShow.

## Next probe (not queued: past the run budget, handed back)
- Set CinematicDB.pageTimesOn for the step (OpenOptions' own page run then
  fills look/refresh/fit), and time OpenOptions' parts around the Settings
  window and the HUD tab switch with debugprofilestop.
- The same first open with the gamepad UI OFF: if it's fast, the game's
  gamepad navigation over the page's new frames is the cost (every page here
  ran 0.2-1.5 s a call with it on).
