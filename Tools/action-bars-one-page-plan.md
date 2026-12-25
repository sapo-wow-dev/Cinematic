# Action Bars > Style, one page
Mock OK'd by the user 2026-12-25 ("OK, build it"): Tools/action-bars-one-page-mock.src.html. Built 2026-12-25.

- Page: Style/ActionBarPage.lua (ns.actionPage), on Style/RowKit.lua (a row can have its own height: row.high). Page id "Action Style" kept.
- Shapes: ns.ActionShapes() (Style/ActionBarStyle.lua). Saved "square" is now named Cut square and looks as before (themes, shared codes
  too); the new Square is "sharp", with "rounded" and "hex". No migration, no default changed. Art: Media/make_action_shapes.py.
- Cooldown Manager's "Same as action bars" follows Rounded and Hexagon as it did Round.
- More's two rows are the Overrides tab's (styleOver_barArt, styleOver_barDividers). They count only with that tab on: a pick here while
  it's off turns on its Action bars part alone, in the same Undo step.
- ns.ActionBarsSkinnedBy(): Masque or Dominos on, the page greys and names it (Studio's message for it never showed before).
- Dropped: Dev/StyleSixTest.lua's step "action" (it looked for this page's old Look tabs).

Checks: Tools/offline/actionpage.lua (views, use, cost, kit); game: /cine debug actionbarstylepage (Tools/tests/actionbarstylepage.md).
Words: all of the page's are in the locale files already, or listed by the locale check at release.
