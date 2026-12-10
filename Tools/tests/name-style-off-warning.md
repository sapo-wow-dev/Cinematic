# Name Style off warning: test ledger
Goal: turning names' look off (Name Style, the Names icon's switch, Enable Style) by a click asks first; the Name Style page says what's missing while names aren't styled.
Code: Options.lua (AskNamesOff, ns.NamesOffWouldUnstyle, ns.NameStyleOffNote, ns.RefillOverview); Core.lua ns.NameStyleOn (read only)

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Every click path (box, header switch, hub card Off, icon right-click) asks; Keep keeps, Turn off turns off; no ask when names aren't styled, on turning on, or on a set without a click | both | YES | Tools/offline/namesoffwarning.lua, forever + retail, 26 PASS |
| Q2 | The popup shows in game, readable, its buttons Turn off / Keep and they work when clicked | forever | YES | runs qb8f7, q033b |
| Q3 | What's missing shows where the player looks: Name Style or Enable Style off = the page's off card (it covers the page body), with the new line; the Names icon off = the page's note, visible, overlapping nothing; both gone on again | forever | YES | runs q2497 (card), q033b (note) |

## Plan tree
Q2/Q3 yes -> commit (whats-new first). Q2 no (no popup frame / button not found) -> the Fields line says which button field the client uses; fix Button(). Q3 overlap -> the hits list names what; move the note. No other game fact needed: logic is offline-proven.
Not covered: the gamepad UI's popup (ns.ShowPopup's pad popup, same text and buttons), retail look.

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 (q1c78) | 2026-12-10 | namesoffwarn full | Q2 in part: the popup shows on the click, readable (shot 143459), the switch stays on while it asks; the note hidden while styled | Keep / Turn off never clicked: ns.PopupVisible gave the game dialog's NAME (StaticPopup_Visible returns name, frame; `a and b(x) or nil` kept the first). Test bug, wasted. Fixed in QoL/Reload.lua (returns the frame, as the gamepad popup's) and the offline stand-ins made to return name, frame like the game. |
| 2 (qb8f7) | 2026-12-10 | namesoffwarn full | Q2 YES: popup shows, Keep keeps, Turn off turns off, on again asks nothing (17 PASS, 0 errors). Step 1 marked proven. | Q3 NOT as built: shot 143907 shows the page's off card ("Names is off") in place of the page, so the note sat hidden under it; the verdict used IsShown, not IsVisible (test fix). Change: the off card itself says what's missing (OFF_CARD_LINES); the note kept for the one case the page shows unstyled (Names icon off, not over this page). Step 2 now sets all three switches itself (it leaned on step 1's). |
| 4 (q033b) | 2026-12-10 | namesoffwarn full | ALL: 23 PASS, 0 errors. Popup + Keep (144430), off card line (144436), the note with the Names icon off visible and clear under the Names tab row (144441), gone on again (144445). Open's retry fired once ("CineMode" shown first) and recovered. | nothing |
| 3 (q2497) | 2026-12-10 | namesoffwarn | Q3 off card YES: "Names is off" card visible with the new line (shot 144255); on again no card | Q3 note: step 3's Open, right after step 2 closed the window, showed the Cinematic page (shot 144259), so the note was never on screen. Test bug: Open now checks ns.ShownOptionsPage() and opens again (3 tries), failing loudly. |

## Reevaluation before run 4
- Broke: the plan assumed the page's body shows when names are unstyled; the page's off card covers it when its own switch or Enable Style is off (run 2). Then the test assumed ns.OpenOptions always lands on the page (run 3); right after closing it didn't.
- Unknown: (1) the note visible and clear on the Name Style page with the Names icon off; (2) that the whole thing still holds end to end in one full run before the commit (popup, Keep, Turn off, off card line, note). Nothing else: the logic is offline-proven on both clients; the gamepad popup and retail's look stay untested (not asked).
- Covers: run 4 is `full`: step 1 (popup, Keep), step 2 (Turn off, off card line, on again), step 3 (note with the Names icon off, r:Overlaps, IsVisible, page checked shown). It can't cover the gamepad UI (gamepad = false) or retail.
