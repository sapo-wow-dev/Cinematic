# Error messages: Interface row + hide specific errors

Feature ledger line 2026-12-11 (Tools/features/requests.md).

## Known before any run (game source, Forever export)

- UIErrorsFrame (Blizzard_UIErrorsFrame/Mainline) shows UI_ERROR_MESSAGE (red), UI_INFO_MESSAGE
  (yellow: quest "5/8", Discovered) and SYSMSG lines, all on the one frame. Today's
  hideErrorsInCombat/OutOfCombat set the frame's alpha (Effects.lua), so they hide the yellow
  lines too.
- TryDisplayMessage drops a type in BLACK_LISTED_MESSAGE_TYPES before AddMessage AND before its
  sound/voice (GetGameMessageInfo -> soundKitID, voiceID). SetMessageTypeEnabled(type, enabled)
  writes that table.
- Forever (Camelot/UIErrorsFrameOverrides.lua) replaces the list with one type
  (SPELL_FAILED_ANOTHER_IN_PROGRESS); Mainline hides cooldown and out-of-power types. Retail: no
  export here, its list not checked.
- EllesmereUIQoL, ControllerForever and DaylightUI_QoL already flip types with it (installed on
  Forever).

## Questions for run 1 (errortypes, hands off)

1. How many types, the highest id, how many have a text, the cost to list them once.
2. The game's hidden list as it is at runtime on this client.
3. From our code, does SetMessageTypeEnabled(type, false) stop the line before AddMessage, and does
   putting it back work? Taint on the key after.

Plan tree: few types (< ~300) and cheap (< ~2 ms) = a full searchable list on the advanced page;
many or costly = "recently seen" + a short common list, full list built only on search. Switch fails
= fall back to hiding by words in an AddMessage hook (no sound control).

## Runs
| run | id | answers | result |
|---|---|---|---|
| 1 | qe8b4 (Forever, druid 38) | 1-3 | 5/5 PASS, 0 errors. 1253 types (1202 with a text), 2.0 ms + 227 KB to list once; Forever's hidden list = 280 only; SetMessageTypeEnabled from our code stops the line before AddMessage, put back clean, key stays secure. Rules forever.uierrors.message-type-switch / -count. |
| 2 | qcba2 (Forever, mage 6, Stormwind) | 4-6 | 14/14 PASS, 0 errors. Loaded before the blank fix (checkup finding B): not covered. Shots found two things the checks passed: what the search found was under the window's bottom (the search moved up, the step now checks the first match shows), and the off card said Menus & Info is off (switchLabel). The search cost read 0.0 ms: measured wrong, the step calls it straight now. |
| 3 | q817d (Forever, mage 6, Stormwind) | 7, 8 outside CineMode, 9 | 18/18 PASS, 0 errors, 5 shots looked at. 17 texts with a blank, each matched to itself. Reading the spell texts 34.45 ms (the walk over _G), a line against all 0.008 ms, a search 4.3 ms, the lines laid out 1.2 ms. "and in CineMode" was a FALSE pass: the kit had turned CineMode off (cineAllowed not set). Fixed in the step; that state is covered offline only (errortext.lua, 96 states). After it: the page and the matcher share one walk. |
| 4 | q12b0 (Forever, mage 6, Stormwind) | 10, 11 | 14/14 PASS, 0 errors, 5 shots looked at. Menus & Info off: the errors show outside CineMode and in it (its log line says CineMode true), back on hides them. The three tabs drawn right, the off card reads "Error Messages is off". A search 4.0 ms. |

Plan tree outcome: too many to show whole (1253, texts repeat) = a short common list + errors
recently seen + a search over the full list built on first search only.

## Built (2026-12-11, UI/ErrorText.lua)

Type 57 (ERR_SPELL_FAILED_S, text "%s") settled from the sim's recordings, no run: "Can't do that
while moving" x8, "Target needs to be in front of you." x3 and "Interrupted" x1 all came as 57. So
the kind can't tell them apart; their words (SPELL_FAILED_* globals) do. With one hidden, the kind is
off and the others are handed back to TryDisplayMessage. Rule forever.uierrors.spell-failed-shared.

Offline: Tools/offline/errortext.lua (both clients): old boxes carried over in 32 states, hide / put
back beside another addon, the page. The menu lab draws the page.

## Questions for run 2 (errortypes keys hide, row, page; hands off)

4. Are the game's own words for those spell errors there, and is one hidden with the others once each?
5. Does the row hide and show the real frame in CineMode, and the page's switch outside it?
6. Does the page open with nothing overlapping; the search's cost?

Not covered by run 2: a real cast's error in a fight, and retail.

## Release checkup findings (2026-12-11)

- B, fixed: an error with a blank in its text ("Missing reagent: %s") never matched once filled in.
  Now each line is matched exactly first, then to the closest of the game's texts with blanks
  (ErrorText.TextOf); texts that are only blanks match nothing and aren't listed. errortext.lua part 2b;
  run 2's hide step fills in a real one. Not known: which of those texts the game sends as type 57.
- A, fixed, the user's decision 2026-12-11: Error Messages is an Interface icon with its own switch
  (handleErrors), not a tab under Menus & Info. With the HUD or Menus & Info off no row is in charge, so
  Hide all error text outside CineMode counts in CineMode too. errortext.lua: 96 carry-over states
  (handleFrames and showInInterface each off, live and saved copy, CineMode, fight), errorcardmatrix a hud
  dim. Blank Slate leaves the page on, else its players' carried over choice would be switched off.
- Another addon flipping the shared kind after us, fixed: the words in use are worked out again in the
  SetMessageTypeEnabled hook. errortext.lua, both orders, off before us or not: 4 fail on the old code.
- DaylightUI (read in its code, both clients, not run): Error text in Daylight UI style is on by default,
  claims every LE_GAME_ERR_ type by writing BLACK_LISTED_MESSAGE_TYPES straight (no SetMessageTypeEnabled,
  so no hook of ours fires) and draws them on DaylightUIErrorText. Our lists and row don't reach that text.
  The page says so (ErrorText.DrawnByDaylight, ns.AddonUp) and greys the lines unticked.
- Texts that differ only in the kind of blank are one line now. Not known whether the game has any.

## Questions for run 3 (errortypes keys hide, row, page; hands off)

7. A spell error text with a blank, filled in: hidden, the others shown? What do reading and matching cost?
8. Menus & Info off: does the page's switch hide the text in and out of CineMode?
9. The page under its own icon: opens, the first search match in view, its off card with the right name?

Not covered: a real cast's error in a fight, retail, DaylightUI.

After the second read (2026-12-11): deleted profiles' backups are carried over too, and the spell texts
are read as a hidden error with a blank is applied (ticked, profile picked, or the first pass after
login), not at the first error. Both failed in errortext.lua before. The read's cost: run 3 logs it.

## A changed again, the user's decision 2026-12-11 (after run 3)

Error Messages is the Menus & Info icon's third tab, beside its Show in row (the row's details on its own
page, as the other frames have them). The HUD or Menus & Info off: the tab is off with it and the errors
show, also for players whose old boxes hid them; the user accepted that. errortext.lua (96 states) and
errorcardmatrix.lua (hud=off pins) expect it. This replaces "A, fixed" above and its own icon.

## Reevaluation before run 4

- Broke: the place of the page. Run 3 proved it as an icon of its own; the user then made it a tab, so what
  Menus & Info's switch does to it is the opposite of what run 3 asked. And run 3's CineMode half of that
  question was a false pass (the kit had turned CineMode off).
- Unknown: do the errors show in game with Menus & Info off, outside CineMode and in it, and hide again with
  it back on? Are the three tabs and the tab's off card drawn right by the game? (A real cast's error in a
  fight, retail and DaylightUI stay untested: each needs another place or client.)
- Covers: the row step answers the first (its log has CineMode and the alpha, so a fail names its cause), the
  page step's shots the second. Hiding one error, blanks and costs are settled by runs 1-3 and left out.

## Questions for run 4 (errortypes keys row, page; hands off)

10. Menus & Info off: the errors show, in and out of CineMode; back on, hidden again?
11. The page as the third tab: drawn right beside Show and Show Advanced, its off card right?
