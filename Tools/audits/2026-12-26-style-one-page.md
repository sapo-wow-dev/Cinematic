# Style: one page, a choice per part

**Before:** Style > General, Pages, Themes and Quick Settings, inside the Cinematic page. One tick for unit frames, personal
resources and raid frames together, one for tooltips and bubbles, one for every Vision. A theme picked over changes asked in a popup.
**After:** one Style page with its own line. Theme, My own or Off per part; My own's settings are kept while on Theme. A theme
picked leaves parts with changes of their own, no popup, one Undo.

**Who relies on the old:**
- players with a tick off: stylePartsV1 turns each of its new parts off (live, saved profiles, shared codes); on stays on.
- players who picked a theme to overwrite their changes: that part's Theme choice, or "All to Theme", does it now.
- links and favorites to Style Pages / Quick Settings: open the page (MOVED_PAGES); Style Themes is "Your themes".
- /cine theme and the welcome window: unchanged (ns.ApplyStyleTheme).

**States checked:** new player, theme picked, own, off, Interface off, Style left out, both clients
(stylepage, stylepagekit, styletabs, unloadedtab, hubcards, pagebar, styledemo, rangethemereachmatrix, stylequickpagesmatrix).
**Expectations changed (the user, 2026-12-26: "Yes, include them"):** styletabs, hubcards, pagebar, unloadedtab, overview, pageswitchline, previewloop,
themespreview, stylenamesdotmatrix (rewritten for the rows), stylequickpagesmatrix (Minimap is a part now).
**Risk:** the in-game look of the live samples; seen in game on both clients 2026-12-25 (q5354); the theme name fit still waits on retail (qa049).
