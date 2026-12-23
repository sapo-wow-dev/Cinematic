# Vitality restored: higher up (plan, 2026-12-23)

Mock: Tools/revived-higher-mock.html (before / after + the Position row).

## What is there now
- Revived card (Visions/CardMoments.lua `ReviveCard`, Cards.lua EVENTS "revived"),
  words VITALITY RESTORED. Starts from the Victory style (BASES.revived = "victory",
  Cards.lua:346), a banner: always the middle of the screen (CombatVision.lua:276, y = 0).
- Every event already has a Position row (Style tab, "Move up", cardOffsetY_<id>,
  -50..50%, CardsPage.lua:1331). So a player CAN raise it today; the ask is the default.
- ENEMY FELLED shares the Victory style, so moving the style would move it too.

## Plan (small)
Offer A (recommended): a starting height for Revived only.
- Cards.lua: `DEFAULTS.cardOffsetY_revived = 0.15` (a share of the screen's height; the
  mock's 15% puts the band's middle at about a third from the top). Felled, Boss down and
  the rest don't move.
- Migrations.lua: a player already here keeps the middle: `cardOffsetY_revived = 0` where
  it is nil or "default", in the saved settings, saved profiles and reset points (the
  cardOwnBarKeptV1 pattern). New install gets 15%. Once. (USER RULE: updates never change
  a saved look.) Needs Tools/upgrade-check.py.
- Cards page: the Position row already shows it, with its Default button. No new control.

Offer B (the "own card" reading): a Vitality style in the style gallery
(`{ id = "vitality", look = Victory's + OffsetY = 0.15 }`, BASES.revived = "vitality",
migration pins cardBase_revived = "victory" for existing players). Same look on screen;
only worth it if Revived should also differ in color/size later. More code, one more card
in the gallery.

Where it goes: nothing new in the menu (A). Page off = card off as today.
Clients: both; no API involved. Other addons: none.
Risks: the preview in the Cards page uses the same look path, so it follows. Toast push
(`cue.toastable`) is for the middle; a higher card could sit under Blizzard's toast
the same as now.
Performance: one number read when the card shows (a few times per session), nothing per
frame, no garbage added.
Test: extend Tools/offline/cardsondefault.lua (new default 0.15, old player keeps 0,
Felled unchanged) + upgrade-check; kit test: fire the Revived sample, read the text's
point and check it sits above the middle (ONE run, no real action).
Size: small.
