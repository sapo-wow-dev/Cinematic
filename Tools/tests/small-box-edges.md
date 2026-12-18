# Small box edge lines: test ledger
Goal: the four edge lines of the small rounded boxes (soft buttons, pills, chips) draw whole and 1 px thick in game; the Now pill on Time of day has no top or bottom line.
Code: Style/StyleThemes.lua (SmallBoxLines), Style/TintStyle.lua (nowPill), Dev/PillEdgeTest.lua (`/cine debug pilledge`)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Do the lines exist, shown, with a size? | forever | yes, all four on every box, 1.2 px thick (UI scale 0.64) | qace9 |
| Q2 | Exactly 1 px thick, buttons and Zones tiles whole? | forever | yes after PixelUtil + ARTWORK layer; shots clean | q8c2b |
| Q3 | Why does the Now pill still draw no top/bottom line? | forever | open: not a negative width at dress (q786c, 60x16 first, still missing) | q786c |

## Runs
| Run | Date | Command | Answered | Still open |
|-----|------|---------|----------|------------|
| 1 qace9 | 2026-12-18 | pilledge | Q1 | Q2, Q3 |
| 2 q8c2b | 2026-12-18 | pilledge | Q2 | Q3 |
| 3 q786c | 2026-12-18 | pilledge | width-at-dress is not Q3's cause | Q3 |

## Reevaluation before run 4
- Broke: three guesses at the pill (corner anchors, PixelUtil, frame anchors, a width before the dress) each changed code without a measurement that could tell them apart; only the lines' size/position was ever measured, never why they don't draw.
- Unknown: the pill lines' draw layer, alpha, rect and anchors in game, and whether they draw at all when red and 4 px thick (if they do, size or colour was the matter; if not, something covers or hides them).
- **Covers:** step `pill` logs every line's layer, alpha, rect and anchors and shoots the pill with the top line red and the bottom blue, 4 px thick; that one run separates "line absent" from "line covered" from "line too thin".

| 4 qe9c8 | 2026-12-18 | pilledge pill | red/blue 4 px lines draw at the pill's edges: not covered | which thickness draws |
| 5 qb9dc | 2026-12-18 | pilledge pill | 1.0, 1.0 a.7, 1.02 px: not drawn (rows read plain fill); 1.5 and 2.0 px: one solid gold row | the fix itself |
Labs (Menu Lab, offline stand-in) draw geometry, not screen pixels: they cannot judge snapping. Tools/edgeshot.py reads the saved png at each logged EDGE| line.
| 6 q071e | 2026-12-18 | pilledge | 1.5 px lines: every named box's four lines drawn (edgeshot.py: 0 missing); the pill's sides came out ~2 px, uneven | even thickness |

## Reevaluation before run 7
- Broke: three runs went on thickness guesses; a snapped line of about one pixel is 0, 1 or 2 rows by position, so no fixed thickness is even.
- Unknown: whether the same lines drawn off the pixel grid (ThemeNoSnap, as the corners' art is) show on every box, joined to the corners, none missing or doubled.
- **Covers:** pilledge's EDGE| rects against the saved pngs (Tools/edgeshot.py) for all 73 named boxes, plus my zoom of the pill and the buttons.
