# Settings, one page: plan (nothing built)

Status: plan + mock, 2026-12-25. Mock: `Tools/settings-one-page-mock.src.html` (opens as it is). No `.lua` changed.
The CineMode card is planned in `Tools/cinemode-one-page-plan.md`: its settings map, migration, `exitByRow` change and matrix
hold as written. This file has the rest of the page, and what changes in that plan. Line numbers: the working tree that day.

## The ask

The Settings tab like the new pages (Craft Vision's), think Apple, and simpler.

## Decided (the user, 2026-12-25)

- No picture on this page.
- The Customize panel goes from the Profile page.
- Regenerate moves into the page's Reset... menu.
- From the CineMode plan: Quick and Slow's numbers, no switches on the Settings and CineMode tabs, building waits for the
  other uncommitted work in the shared files.

## The page

Cinematic > Settings, no inner tabs. One line open at a time.

| Place | Lines |
|---|---|
| Card 1 | Start in CineMode; Fading (> three times, Opacity while hidden, Start with your cast); After a fight; Turns off in |
| Card 2 | Profile > and Keybinds >, each its own view with "< Settings"; Left out (> a Load each), only while a part is |
| + More | Minimap button (> Glow while a Vision works, In the game's addon list); Language; Menu look; Solid background; Suggest /cine commands; Share boat times (Forever) |

- **Profile:** a list: click switches, a check on the active one, `...` opens today's right-click menu. The descriptions are
  tooltips. Under it New profile, Import, Backups; then Only for this character. "(changed)" stays, small, by the name.
- **Keybinds:** Toggle CineMode, Hide the UI, Take a CineShot, Open settings, Pin a frame; the rest under + More, which says how
  many there are set. One key a row, `+` for a second. Then the key groups: name, frames, key, x.
- **Turn keys back on** shows over the keys only while some are off (as today). **Back to their Show in rows** shows by the
  key groups only while a key holds a frame shown or hidden.

## What changes in the CineMode plan

- Its step 1 shrinks: no picture to pin, so no scroll page inside the tab. The cards sit in the page's own scroll. Still needed:
  `ns.CardPage` without a page switch (`spec.key` optional; `P.On`, `UI/CardKit.lua:113`).
- Opacity while hidden is under Fading, not a line of its own.
- General is no tab any more, so `switchId = 3` isn't needed. Its old switch (`tabOn:CineMode/settings:3`) is asked by one thing,
  Minimap Glow Helper (`MinimapButton.lua:62`): off is written into `minimapHelper` as off, then the key is cleared with the others. The other
  General settings are read straight from the saved ones, so their switch never did anything.

## Customize: what goes, and where it is instead

| Customize's part | Where else |
|---|---|
| Theme | Themes page (`Style Themes`) |
| Visions, Camera, Look, Sound, Chat, UI Auto Fade, Hover Groups | Each one's own page; the ready-made mixes stay in the built-in profiles |
| Layout | Forever: the welcome window's Cinematic layout switch (`/cine welcome`). Others: the game's Edit Mode |
| Regenerate | Moves to the page's Reset... menu (below) |

- **Regenerate** is an entry in the Reset... menu (`canvas.pageBar`'s `more`, `Options.lua:7970`), over Reset ADDON. There only
  while a layout of ours is in Edit Mode (`ns.LayoutMakeable` and `ns.LayoutState`), asked as the menu opens. It runs the
  panel's own steps (`Welcome.lua:1757`): `ns.RegenerateLayout`, then back to the profile's layout if this isn't it.
- `ns.CustomizePanel` itself stays: Classic Era's welcome window uses it (`Welcome.lua:2012`). Only `Options.lua:24460` goes.
- No setting is removed and nobody's values change: the panel only wrote settings the pages also have.
- A choice there on a built-in profile started "My setup". Changing a setting on its page doesn't go through that code: what a
  built-in then does (it shows "(changed)") is today's behavior and stays.

## Work, in this order

1. `UI/CardKit.lua`: `spec.key` optional; a key button as a line's control; a line that opens a view ("< Settings").
2. The CineMode plan's steps 2 and 3 (Core, migration, Share.lua) with its matrix, plus the General switch above.
3. `UI/SettingsPage.lua` (both `.toc` files, always loaded): the page, then the Profile and Keybinds views. Each view is made the
   first time it opens, as those tabs are now. The key capture (`Bind`, `CreateKeybindButton`), the profile menu and the popups are
   used as they are, not copied.
4. Out of `Options.lua`: the inner tabs (`8325-8380`), the CineMode controls (`8362-8600`), `CreatePanel`'s (`3575`),
   `MakeUnloadedTab`, the bodies of `MakeProfilesTab` and `MakeKeybindsTab`.
5. What leads here keeps working: `ns.ShowProfilesTab`, `ShowKeybindsTab`, `ShowUnloadedTab`, `ns.OpenOptions("Profiles" /
   "Keybinds")`, favorites, search and `/cine find` by the old names, Reset page (every key still recorded, under the section
   names the profile parts look up).
6. Docs, What's new, `LazyPageDefaults.lua` by its tool. Translations at the release.

## Performance

Nothing new runs in play. The page is made when opened, a view the first time it's picked. The Customize panel (a 360 px list,
its demo listeners and two fight events) is no longer made on the Profiles tab. No picture, so no loop at all on this page.
Measure the page's build time and memory before and after in the Menu Lab.

## Tests

- The CineMode plan's matrix and page test, plus: General's old switch off / on x Glow Helper, 0 changed.
- Offline page test: every line writes its setting; Profile switches, its menu, New profile; a key set, a second, cleared, a
  mouse click on Pin a frame; a key group made, filled, deleted; the two buttons that only show when needed; Left out. Regenerate in the menu with
  our layout there, gone without it, and never on a client that can't make one.
- **Existing tests whose expectation changes, each needing the user's OK:** `pagebar.lua:181` and `Dev/KeybindSwitchTest.lua:91-115`
  (the Customize heading and the 4th tab), `unloadedtab.lua`, `modules.lua:776` and `Dev/LoadPartsTest.lua` (the Unloaded tab),
  `Dev/MenuBackingTest.lua`, `Dev/PadReachTest.lua:623`, and the ones the CineMode plan lists.
- Before the commit: the AGENTS.md list (upgrade-check, both menus, `--menu-changed`, rulewalk), luacheck.
- One game run per client, hands off: every view shot and set beside the mock.
