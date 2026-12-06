# Russian text as boxes: test ledger
Goal: Cinematic in Russian shows Russian letters, never boxes (support case 2026-12-06).
Code: Options.lua ns.FolderTabs; Style previews; Dev/CyrillicTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does Cinematic's own Russian text box on an English client? | forever enUS | YES: 291 lines on 71 pages, mostly folder tabs | run q6f1a |
| Q2 | Why do folder tabs box? | forever enUS | a Button with no font objects of its own, given the label by SetFontString, left it on FRIZQT__.TTF (object nil) | run q6f1a, q16c5 step tabs (old way boxed) |
| Q3 | Does giving the button its normal/highlight/disabled font fix it? | forever enUS | YES: FRIZQT___CYR.TTF, picked tab stays white through a highlight | run q16c5 |
| Q4 | What else boxes? | forever enUS | Style previews that copy a font by file path: Card Vision, Quest Talk, chat bubbles, unit/raid frame names, Roll window, name themes, plate cast bar (76 lines, 87 with Marcellus) | run q16c5 shots |
| Q5 | Do live game frames box Russian names/chat on an English client with Style on? | forever enUS | open: no Russian names here | not reachable on this account |
| Q6 | Does any of it happen on a Russian (ruRU) client? | forever ruRU | open: no ruRU client installed | - |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q6f1a | 2026-12-06 | cyrillic | Q1 | Q2 cause (no A/B yet) |
| q16c5 | 2026-12-06 | cyrillic | Q2, Q3, Q4 | Q5, Q6: no Russian names or ruRU client here |
| q6557 | 2026-12-06 | cyrillic | previews on families: 7 still boxed | why families failed: probe next |
| q010b | 2026-12-06 | probe | a FontString given SetFont(file) never draws Russian again, even with a family; families alone draw it | - |
| q6968 | 2026-12-06 | cyrillic | 0 boxed; 7 stale (same words set again keep the old alphabet) | - |
| q2084 | 2026-12-06 | platematch namesize | plate name size kept after the SetTextHeight change: 23/23 | - |
| q28a9 | 2026-12-06 | cyrillic | 0 boxed, 0 stale on 136 pages, both passes, and the screen | plate name helper drew Russian at 20 for 14 and 34 |
| q23da | 2026-12-06 | cyrillic 3 | nothing: step 3 alone left Cinematic in English | the Fail line now says to queue step 1 too |
| qc8d5 | 2026-12-06 | cyrillic 1 3 | plate helper fixed: 8 of 8 cases draw Russian at their size; fonts step proven | Q5, Q6 |
