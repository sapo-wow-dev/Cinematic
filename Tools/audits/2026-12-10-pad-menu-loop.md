# Gamepad menu: the window's loop under the addon's error net (fix card)
Fix: the gamepad menu window's close-with-its-owner loop was a raw SetScript("OnUpdate"): an error in it (an owner frame gone wrong) went out to the game every frame the window showed, unlogged by the addon's error net and unseen by the profiler
Found by: checkup 2026-12-10 (Skin.lua:1021, from 1be1eda2; the impact scan's "OnUpdate in Skin.lua: 0 -> 1")
Code: Skin.lua: the pad menu window's OnUpdate (Make)
Clients: both (the window opens with WoW Forever's gamepad UI on; the test forces it on both)
Base: 0c19f11a

## Before / after
- Before: the window closed when its owner hid; an error in the check reached the game's error frame each frame while open.
- After: the same close; an error is caught and logged once by the addon's net (ns.SetOnUpdate), and the loop shows in the profiler.

## Who relies on the old behavior
(`python -I Tools/audit.py refs PadMenuWindow CinematicPadMenu OpenPadMenu`.)
- Players: none saved.
- Other features: every Cinematic menu and dropdown with the gamepad UI on (Skin.lua OpenPadMenu); Close, OnHide unchanged.
- Other addons: none.
- Tests that encode it: Tools/offline/padmenu.lua (open, click, Escape, paging: unchanged).

## States (the matrix)
The owner shown, hidden, or broken (its IsVisible errors).
Test: Tools/offline/padmenuloopmatrix.lua forever
Test: Tools/offline/padmenuloopmatrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| pad-menu-loop | owner=broken | open, an error out | open |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the same check each frame while open; the net's wrapper adds a pcall-free call layer (Diagnostics.lua Protect). Cost: the profiler's label per loop, nothing while closed.
