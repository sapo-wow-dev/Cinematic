# Settings: a page whose build the game stops partway is put back, not left half made (fix card)
Fix: a settings page made on first need whose build was stopped partway (an error, or the game's "script ran too long") stayed half made for the session: its icons and tabs threw errors, its ns calls read locals never set
Found by: player case (a GamepadXIV player, 2026-11-29: panel nil at Options.lua:9401 then). First fixed on claude/intelligent-shannon-s17fim (3a63ccfc), never merged; redone here on today's lazyPages (made in steps, a2c3027f; off the gamepad UI's watch, 69e122db)
Code: Options.lua: lazyPages.Run, Snapshot, Close, PutBack, Add (Make, FirstShow); the Make callers that go on into the page's locals (CineMode's ns.Show*Tab, ns.ShowSceneRow, HUD's sections and icons, Nameplates' icons, Nameplate Style's tabs, Advanced Frames' parts); UI/FrameLinks.lua ShowPart; Style/GeneralStyle.lua PickTab / Pick
Clients: both
Base: c88608e6

## Before / after
- Before: the game stops a page's build partway (seen with the gamepad UI on, the settings open). The page shows what got made, its icons and tabs throw Lua errors on every click (HUD: "attempt to index upvalue 'panel'", Nameplates: "attempt to call upvalue 'ShowTab'"), and the ns calls it set point into the half-made body. Opening it again does nothing new: it counts as made.
- After: what the build made is put back: the ns functions it set or changed are as before it, the frames it added are hidden, and a line on the page says "This page couldn't finish loading: the game stopped it partway. Type /reload to load it again." Its icons, tabs and outward calls (ns.OpenFramesSection, ns.ShowSceneRow, ns.Show*Tab...) do nothing. It isn't made again that session (its settings, search rows and hooks are half registered already). Make now says whether the page is usable (true / false; before: nothing).
- A page made in full: unchanged (every stop=none cell). A page made while another's build is open (opened while one is made ahead, or made from inside another's build) keeps its ns functions if the other then fails: the other's put back skips them.

## Who relies on the old behavior
(`python -I Tools/audit.py refs lazySettingsPages LazyPageBody MakeLazyPages`, every hit read.)
- Players: nobody relies on a half-made page; the only visible change on a made page is none.
- Other features: every Make caller ignored its return (it returned nothing): the ones that go on into the page's locals now stop on false. PlateLayoutPage's __index (Make then rawget) and ns.MakeStyleGeneralPage's callers (Interface Recolor, Style Overrides, inside their own builds) are left as they are: they read nothing that throws. ns.MakeLazyPages / MakeLazyPagesSoon ignore the return, as before.
- Other addons: none (Support/: 0 hits).
- Tests that encode it: lazysearch.lua, lazytabs.lua, lazytabsmatrix.lua, lazylinksmatrix.lua, lazyaudit.lua, lazymemory.lua make pages in full (stop=none: unchanged). Dev/GamepadXIVSupportTest.lua times waiting.Make (return ignored). Tools/tests/page-cost.md: the cost per build (see Risk).

## States (the matrix)
The page (HUD, Nameplates, Nameplate Style: each with icons or tabs that read the body's locals), how it's made (opened: at once from its OnShow; ahead: a few ms a frame through the stepper, then opened), its build stopped partway or not (ns.PageBuildStep raising on its 30th call in that build), another page (Cooldown Manager, which sets three ns functions) made while the build is open or not. Each cell a fresh load. Outcome: opening it, its icons / tabs and the HUD's ns.OpenFramesSection, the /reload note, the ns functions the build set (set / back / half), the other page's ns functions (kept / undone).
Test: Tools/offline/lazypagefailmatrix.lua forever
Test: Tools/offline/lazypagefailmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| lazypage-fail | stop=partway other=none | * | open=ok picks=ok note=yes calls=back other=- |
| lazypage-fail | stop=partway other=during | * | open=ok picks=ok note=yes calls=back other=kept |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: only a build that stops partway takes the new path (a player with the gamepad UI on and the settings open saw it; lazyPages.OffNav since makes that rare). A page made in full gets the same frames and calls; its build now also walks ns twice at its start (~3,900 keys; 3.6 ms a copy offline under lupa, less in game) and its canvas once, into a reused table (no garbage after the first build). Offline: the stop is a raise from ns.PageBuildStep, which is where the game's "script ran too long" lands most often (the widget makers), but the game can stop a build at any line, inside a C call too. Not proven offline: the note's place and look on the real page, a real "script ran too long" (the in-game test).
