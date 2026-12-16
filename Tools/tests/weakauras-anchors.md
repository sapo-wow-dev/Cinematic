# WeakAuras / ForeverAuras: which auras the rows hide (/cine debug waanchor)

Player report (2026-12-16, bug list B73): imported auras "won't hide though it says hidden"; the Inspect
tooltip read "@ForeverAuras HIDDEN" with the auras up. Forever, ForeverAuras alone.

## Settled (runs)
- q6853 (Forever): with the Find frames "@ForeverAuras" row hidden, 17 of 21 shown Screen-anchored auras and the
  Unit Frame one stayed up (chain via WeakAurasFrame). The row's frames are the unnamed ones on UIParent
  (UIParent-anchored auras: in the fade list).
- No row hid WeakAurasFrame on ForeverAuras: the WeakAuras rows are gated on the addon WeakAuras (Frames.lua:3812).
- Fix built 2026-12-16: Support/WeakAuras.lua rows foreverauras, foreveraurasMouse, foreveraurasPRD.

## Reevaluation before run 4
- Broke: run 1 and 2 assumed the addon was the WeakAuras folder (the test and the gate); run 2 and 3 assumed an
  always-true custom status trigger shows the test icons (it never did: "shown false"), so their PASS lines on the
  icons said nothing. Only the counts of the player's own shown auras were real.
- Unknown: (1) does the new foreverauras row hide the player's Screen-anchored auras? (2) do test icons show with a
  FRAME_UPDATE trigger, and which anchors does each row reach? (3) does the "@ForeverAuras" row keep hiding
  UIParent-anchored auras against an addon's own SetAlpha(1)? (4) the Wago aura's own anchor (not read).
- Covers: step make (2), step named (1), step row (2, 3). (4) is not covered: the imported aura is not marked.

## Runs
- run 4 qde60 (Forever, ForeverAuras alone): the new foreverauras row hid WeakAurasFrame (alpha 0) and the
  player-style auras: Screen 21 shown, 0 up (17 up before); Unit Frame 0 up. PROVEN. The 5 test icons still never
  showed (FRAME_UPDATE custom trigger too), so their PASS lines mean nothing, nor the SetAlpha(1) check: open.
  Next run only if the icons are made to show (e.g. a real aura copied, not a custom trigger).
