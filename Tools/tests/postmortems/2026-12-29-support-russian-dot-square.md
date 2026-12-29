# Post-mortem: Support: square on the Flight departure card in Russian (B310)
Date: 2026-12-29. Runs: 3 (budget 3), 0 wasted. Ledger: Tools/tests/cyrillic.md. Fix: 8cc830e1.

## Runs (from the queue's history)
  run 1 qec48 cyrillic signs | why first | answers: Q13: the Russian font has no middle dot | forever DONE pass=2 fail=0
  run 2 qd932 cyrillic toruRU signs | why next-build | answers: Q14: the fixed card draws a bullet | forever DONE pass=3 fail=0
  run 3 q153c cyrillic toruRU signs | why next-build | answers: Q15, Q16: every sign in every font, and the box check sees the dot | forever DONE pass=9 fail=0

## What went wrong
- The dot was on the zone card since 2026-11-01 and the flight card since 2026-11-02. A player found it, 8 weeks later.
- Players reported Russian squares twice before (2026-12-06, 2026-12-22). Each time the cause was fixed and a check was made for
  that cause only: a font with no Russian letters, then a letter cut in half. Neither asked what else can draw a square.

## Why each check missed it
- /cine debug cyrillic, "boxed" (Dev/CyrillicTest.lua, Measure): swaps the line for "шшшш" and "гггг" and compares widths. It
  proves the font has Russian letters. The line's own signs are never looked at, so "0 boxed" on 5,146 lines said nothing of them.
- The same test walks the settings pages (and the screen, once): it never fires a card.
- Its shots: the dot was on some pages, nobody looked for a square that small, and the log said 0 boxed.
- utf8lint and the labs' UTF-8 watch (B134): byte cuts only. "·" is a whole, valid letter.
- Menu Lab: draws with stand-in fonts in a browser, which borrows a missing sign from another font. It can't show a square.
- No Russian game client here (Q6, open since 2026-12-06). It wasn't needed: the English client draws the same Russian font.

## What would have caught it before the player
- Measuring each sign we draw in each alphabet's font, once, beside a sign no font has. The signs step does it in 2 seconds.

## Changes made because of it
- Engine rule forever.font.russian-no-middle-dot; the signs step; Tools/offline/russiandot.lua; utf8lint's dot rule.

- After it (run q153c): every sign we draw is measured per font (Tools/offline/signs-measured.txt); signlint.py refuses, at each
  commit, one not on it or that its font lacks; the cyrillic test checks each line's own signs, and every card's words.
- What that found at once: Chinese players had a box for "»" and "›" (links to a page, favorites' names, two translations).

## Still open
- Traditional Chinese: its font file (blei00d.TTF) isn't on the Forever client here, so its signs aren't measured or refused.
- Retail's own copies of the fonts: not measured.

## Cause
cause: missed-state
