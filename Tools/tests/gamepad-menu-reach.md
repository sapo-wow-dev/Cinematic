# Gamepad cursor on our settings pages: test ledger
Goal: find what makes navigating our settings with the controller "rough" (user, 2026-12-18), as a list, before any fix.
Code: Dev/PadReachTest.lua (`/cine debug padreach`), Tools/offline/padreach.lua (offline run)

## What the game does (read from Blizzard_GamepadSmartNavigation, 2026-12-18)
- The cursor stands only on "buttons" the game found in the Settings window: a Button or EditBox, or a frame with
  OnMouseDown / OnMouseUp, or one marked focusable; not marked ignored (Utility.lua SmartNavigation_CanFocusFrame).
  A Slider that has only OnValueChanged is none of these.
- The list is made when a panel opens and refreshed on frame creation hooks (RefreshButtonGroups); a page whose
  controls show or hide later may not be looked at again.
- A push goes to the nearest valid button within 45 degrees of the direction (no wrapping unless the panel asks, no
  diagonals). Valid = visible and, inside a scroll frame, its centre in view. Below the fold: the right stick scrolls.
- Navigate is secure: our code can't press for the user. So the test reads the game's own list and rebuilds its map.

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Which controls on our pages (any page, shown or not) can the focus rule never reach? | forever | 334 Sliders of 10852 that act (114 pages): 140 our value sliders, 114 page scroll bars, 80 other; no other kind | qf7ec static; rule forever.gamepad.slider-not-focusable |
| Q2 | On the pages a player lands on, is any control on screen missing from the cursor's list (stale list)? | forever | Cameras and Standard Frames: none. Cinematic's main page: 113 listed on the first read, 0 of the same 113 listed on the second (after three other pages). Cause not known | qf7ec browse |
| Q3 | Any dead ends or buttons no path from the cursor's first spot reaches? | forever | Cameras (29 controls) and Standard Frames (44): none. Cinematic's page: not judged (cursor was on the left list). Only 2 pages judged | qf7ec browse |
| Q4 | How much of a page sits below the scroll view, and is the right stick the only way there? | forever | open: 0 below the view on the 2 pages judged; our pages' own scroll frames are not in the group's scroll frames (only the category list's) | qf7ec browse |
| Q5 | Is Settings a SmartNavigation panel with the controller, and what are its groups? | forever | yes: main group 14 buttons + the category list's scroll frame; one focus subgroup, key Container (the page area); no grid, no wrapping | qf7ec; rule forever.gamepad.settings-subgroup-container |

## Plan tree
Q1 many Sliders -> fix: mark each focusable (SmartNavigation_MarkFrameFocusable) or give it an OnMouseDown; need: how the
cursor then changes a value (a Slider needs left/right to change it: not known, next run).
Q2 stale -> ask the game for RefreshButtonGroups after our page/tab changes (risk: taint, see the blocked-line rules).
Q3 dead ends -> layout/anchors, or navigation overrides (SmartNavigation_AddJumpNavigationOverride, taint risk in combat only).
Q4 below the fold -> only the right stick: consider a visible hint or jump overrides.
Not covered by this run (named, not known): changing a value with the controller, Escape/back from a tab, the left list's own
navigation, Retail (no gamepad UI of its own).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| qf7ec | 2026-12-18 | padreach (gamepad switched on by the kit, reload) | Q1, Q5, part of Q2/Q3 | Q2's cause, Q3/Q4 on more pages: the user visited 4 reads only (3 distinct pages); the first read of a page happened with the cursor on the left list, so its map wasn't judged. Test changed: not judged then, a page that comes up mid-read is read, labels from searchLabel, static totals by kind |
| qcea1 | 2026-12-18 | padreach (run 2, after the - and + on our value sliders) | Q1: 209 sliders reached by - and +, 117 page scroll bars left to the right stick, 8 still unfocusable (vertical list bars: the icon browser's, the frame picker's); Q4: our pages' scroll frames are known to the cursor's group; Cinematic page (cursor inside): 94 controls, no dead ends | the - and + overlap and click checks never ran: the user read one page, none with sliders. Fixed since: vertical bars get an up/down in the ends they give up (Skin.lua, IconBrowser.lua, Options.lua frame picker); the static line now says orientation, size, shown and parent for what is still unfocusable |
| q5939 | 2026-12-18 | padreach (run 3, vertical bars fixed) | Q1: static 0 the cursor can't focus (113 pages), 229 sliders reached by - and +, 116 scroll bars by the right stick; the 8 vertical bars are fixed. CineMode main page, cursor inside: 98 controls, 0 dead ends, 0 unreached. Effects: clean. | FAIL: on Shoulder Cam 12 of 18 - and + buttons covered the slider above and its value text (rows sit 23 px apart; shot 112521); Letterbox: 13 controls list out of date, 0 buttons the cursor stands on, page's scroll frame not known (same stale list as CineMode's second visit in qf7ec). The click check passed (1 -> 1.1 -> 1). The test counted a slider with its - and + and the TopScrollBar as not listed (its own bug), fixed. |
| qe03e | 2026-12-18 | padreach (run 4, - and + moved left of the slider) | Static: 0 can't focus. CineMode, Visions General, Help read: all clean. | NOTHING ABOUT THE - AND +: the 3 pages read had no sliders, and the test passed (its only browse verdict was 'pages read >= 1'). The Menu Lab in its gamepad state showed the left-of-slider placement still collided (21 pages, then 71 findings with the buttons above or left). |
| q0218 | 2026-12-18 | padreach (run 5, - and + on the slider ends; hands-off sliders step) | Shoulder Cam, in game: the - sits on each slider's left end and the + on its right, clear of every label and value (shot 120019 reviewed); Menu Lab gamepad: 0 findings from the buttons. | The hands-off step showed only 1 page of 8: ns.OpenOptions went back to the Cinematic Overview for the other 7 under the gamepad UI (shots 120023-120046; the known bounce), so 7 pages were never checked in game and the step counted them as shown (its bug, fixed: it now logs a page that did not change and counts only a slider page). The 2 'covers' on Shoulder Cam were a slider half scrolled out (past the edge of the view), not an overlap: filtered. Stale cursor list: CineMode read 98 of 98 'never listed' and the same 2 s later; the cursor stood on 0 buttons; a page of 12 stale too. |
| offline | 2026-12-18 | padreach.lua forever | the code runs, the rule stand-in flags a Slider, not a Button; dead end and stale found in a hand-made map | the real rule, real positions |

| qb016 | 2026-12-18 | padreach (run 6, stale-list probe) | 16 pass, 0 fail, errors +0, blocked +0. The - and + checked in game on 4 pages (Shoulder Cam 9 sliders, Letterbox 1, Weather 6, Audio 2): clear of every label and value, greyed with the slider (shots 120713, 120724, 120728, 120732 reviewed). | The stale list did NOT reproduce (the page read had 0 out of date), so the RefreshButtonGroups probe never ran: question open. Counted '7 pages shown' wrongly: the Buffs/Debuffs shot was the Cinematic Overview (the open went back, not caught); the 'CineMode' page the browse read was the Overview too. The user was asked to click Done again (25 s). Whether the open bounces varies (7 of 8 in q0218, 1 of 8 here). |

| q7081 | 2026-12-18 | padreach (run 7, hands-off stale step) | 12 pass, 1 fail, errors +0, blocked +0. SmartNavigation:RefreshButtonGroups() called from our code, out of combat, on the Cinematic Overview: returned ok (no error, no blocked line) and the cursor's list went from 60 buttons before to 133 after. Shoulder Cam: 9 sliders with - and +, 0 cover anything (shot 121320). | Every open after Shoulder Cam went back to the Overview (7 pages not counted, the 5 stale pages not read), so the test's own 'pages read: 0' FAILED, loud as built; whether a second visit goes stale is still not read. One error from Visions/EmoteVision.lua:4948 at load (12:13:02, before the test): the file was being edited by another session (its line 4948 in the installed copy is no longer the line that ran; the file was committed since, aa354e21). |

## Reevaluation before run 4
- Broke: I put the - and + above the slider's right end without checking the row spacing: the Menu's compact rows are 23 px apart, so 18-px buttons 2 px above the slider covered the slider above and its value text (run 2 never showed it: no slider page was read; run 3 did). Also the test flagged things it should have excused.
- Unknown: (1) whether the - and + left of the slider, 16x14 inside its height, cover anything on Shoulder Cam, Camera Settings, Nameplates, Tint (long labels may run under them); (2) whether a list "out of date" (Letterbox, CineMode's second visit) fixes itself after 2 s or stays; why it goes stale; (3) the real hooksecurefunc grey-out of the buttons with a disabled slider; (4) whether the controller's confirm unfolds Cinematic's lines in the left list (not tried, the user asked); (5) changing a value with the controller end to end (the click is tested, not the press).
- Covers: browse answers 1 and 2 (the overlap verdict on each slider page; the stale page is logged twice, the second after 2 s) and 3 only if a slider is greyed on a page read (not planned: not answered). 4 and 5 cannot be answered by this run: the game's Navigate is secure, the test cannot press for the user; they stay with the user's own use after this run.

## Audit after run 4 (2026-12-18, the user: "feels like we are getting nowhere")
- Wrong: (1) the test passed without testing the new work (verdict "pages read >= 1"); (2) it needed the user to walk to slider pages, the hard thing; (3) I never ran the Menu Lab (gamepad state) before queueing, which finds these overlaps in 25 s; (4) three placements guessed in a row (above, left, left with room).
- Changed: the buttons now sit on the slider's own two ends (nothing else can be under them; Menu Lab gamepad state: 0 findings from them, shots of Shoulder Cam and Buffs & Debuffs reviewed); new hands-off step `sliders` opens 8 slider pages itself (ns.OpenOptions, as AtmosphereTest does), checks the buttons clear of the page (not counting their own slider) and FAILS if fewer than 3 slider pages were shown; browse stays for what only a controller can show.
- Still unknown: whether ns.OpenOptions shows those pages with the gamepad UI on (a blocked line is possible, see settings-open-gamepad-blocked-line); the thumb is hidden at the two ends of the track (looks only); a stale cursor list (Letterbox in q5939, read again after 2 s now); a click's real press; the left list's unfold with a controller; what the user finds rough (asked).

## Reevaluation before run 5
- Broke: runs 2 and 4 left the slider pages to the user's walk and passed with none read; run 3's overlap was knowable offline (Menu Lab) and I skipped it.
- Unknown: whether the in-game buttons on the ends clear the page on the 8 slider pages (hands-off step); whether ns.OpenOptions works under the gamepad UI; the stale list after 2 s.
- Covers: the sliders step answers the first two on its own, with no walking; browse answers the third if the user happens to land on such a page. It fails loud if no slider page was shown.

## Reevaluation before run 6
- Broke: I trusted ns.OpenOptions to show 8 pages under the gamepad UI (it bounces: the parked gamepad-links-bounce); the step called any visible page "shown".
- Found in the game's source (checked, not guessed): SmartNavigation rescans a window's buttons only as a frame is CREATED in it (SetupFrameHooks, CreateFrame hook > UpdateParent > RefreshButtonGroups, SmartNavigation.lua:260); the game's own panels (WorldMap, Transmog, CatalogShop) call SmartNavigation:RefreshButtonGroups() when their content changes. Showing a page or tab already made triggers no rescan. WrapFunction lets an addon call it out of combat through the secure bridge. The log shows the list stale after our page changes (q5939 Letterbox, CineMode, q0218 CineMode and others), still stale 2 s later. NOT YET KNOWN: that calling RefreshButtonGroups mends it.
- Unknown: (1) does SmartNavigation:RefreshButtonGroups() called from the addon, out of combat, mend a stale list (the probe now calls it once on a stale page and reads again; both reads in the log); (2) does the call give a blocked line or error (errors +/blocked + in the log); (3) the 7 slider pages stay unchecked in game (Menu Lab covers layout: 0 findings).
- Covers: the browse step's own stale read answers 1 and 2 with no walking (the stale page is hands-off reproducible: the first read after the sliders step); if it mends, the next change (not this run) refreshes on each page/tab show for the gamepad UI, with its own cost note.

## Reevaluation before run 7 (the user: "why do i keep needing to navigate in the test? getting tired of it")
- Broke: the browse step needed the user (a walk and a Done click) in runs 2, 4, 5 and 6; the page check in `sliders` compared the page on screen with the last one, not with the page asked for.
- Changed: browse is gone; `stale` step is hands-off: shows Letterbox, Weather, Shoulder Cam, Letterbox, Weather by our open call (second visits are where it went stale), reads each as the cursor sees it (a page that is not the one asked for is logged with what is on screen and not read), then calls RefreshButtonGroups once on the page on screen and logs the cursor's button count before and after, with any error. `sliders` counts a page only if it is the page asked for ("Buffs & Debuffs" now, was "Buffs/Debuffs").
- Unknown: whether the stale list shows up this time (it did in q0218 and q5939 but not qb016); if not, the before/after call still tells whether the call errors or adds buttons; the left list's unfold by controller (not tested, no probe).
- Covers: no step needs the user. A page that did not open is shown in the log, never counted.

## Reevaluation before run 8 (the fix built: the user "Build it")
- Found (q7081): SmartNavigation:RefreshButtonGroups() from our code, out of combat: ok, no error, no blocked line; the cursor's list 60 -> 133.
- Built: ns.PadRescan (Skin.lua): asked by a page shown again (Options.lua lazy-page OnShow, not on its first show, OffNav's frame already did), a FolderTabs click, a PageTabsBelow pick, a hub icon pick. One call 0.2 s after the last ask, only with the gamepad UI on, the Settings window open, out of combat; pcall'd. Offline `padrescan` (15): ten asks = one call; none with it off / in combat / closed / no SmartNavigation; an erroring call caught; a page's first show asks none, its second one.
- New hands-off step `rescan`: the page on screen has its show script run 5 times, then: calls made = 1, the list not shorter, and the page read again as the cursor sees it. The stale step's one direct call now logs its cost in ms.
- Unknown: the call's cost in game (logged in the stale step, ms); whether the rescan on show mends the stale page the user met (a page made, hidden, shown again) - the pages that open here decide what the run can read; the left list's unfold with a controller (not built).
