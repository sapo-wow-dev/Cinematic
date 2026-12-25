# Personal Resources > Style, one page
Mock OK'd by the user 2026-12-25 ("Looks good, build it"): Tools/personal-resources-one-page-mock.src.html. Built 2026-12-25.

- Page: Style/PersonalPage.lua (ns.personalPage), on Style/RowKit.lua, as Style/UnitPage.lua. Page id "Personal Style" kept.
- Sample: ns.MakePersonalSample (Style/PersonalStyle.lua). ns.MakePersonalPreview stays: theme gallery, ThemeShots, Studio's "prd".
- Same saved keys as before. New: prdFormHeight, prdFormWidth (+Unit, Px), prdFormMana.
- A druid's second mana bar on WoW Forever (AlternatePowerBar): dressed as the others. Who had the page on keeps the game's
  (prdFormMana = false, personalFormV1, ns.PersonalFormForImport, codes before 20261229) till their first change on the page.
- Not on the page: Cine Mana Bar on/off, Times recent, Mana text after casts: Show Advanced.

Checks: Tools/offline/personalpage.lua (views, use, cost, kit), prdformmatrix.lua, prdformkeep.lua; card
Tools/audits/2026-12-25-personal-form-mana.md; game: /cine debug personalstylepage (Tools/tests/personalstylepage.md).

Dev/StyleSixTest.lua's step "prd" (the old Look tabs on this page) dropped, OK'd by the user 2026-12-25 ("Remove it"): /cine debug personalstylepage covers the page.
Words not translated till release: "Mana bar", "Health gradient", "Health fades to", "Changed. Click for the usual."
