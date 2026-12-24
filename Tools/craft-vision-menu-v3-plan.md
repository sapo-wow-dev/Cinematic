# Craft Vision menu v3: plan (nothing built)

Status: plan + mock, 2026-12-24 (Tools/craft-vision-menu-v3-mock.html, 6 views). Redone twice: the
first drafts added a folder of sub-pages to the left nav, which the user did not ask for. Now one page,
the nav unchanged. No `.lua` changed.

## The ask

A "+ More" fold like Tint's. Strength moved to General. The camera, "remain zoomed in till move",
edge, effects and rings split into their own settings. Follow the design of the other controls.

## Today

One scrolling page (`ns.CreateCraftVisionPanel`, Visions/CraftVision.lua ~1488): the picture, the
Professions list (each a switch and >), the open profession's Strength, Height and skipped items, and a
General card with one switch, Focused Crafting (`craftVisionFocus`), which bundles the camera swing, fading
the cast bar and profession window, the screen edge (and the stay-in-front hold of e8a3f239).

Craft Vision is in no release tag yet (`git tag --contains 893d6005` is empty): no player has saved
settings for it, so keys can change with no migration.

## The page (mock 1-6)

Same page, same nav. Top: the picture, then Professions (unchanged). **General** is one card of rows:

- Strength (one slider; the per-profession Strength goes)
- Hidden while crafting, `>`: Cast bar, Profession window (opens the frame hider's list,
  Tools/frame-hider-plan.md: rows with an x, the last row a search)
- `+ More` folds: Camera; Stay until you move (greys while Camera is off); Screen edge;
  Each craft differs; Show every profession

The ring when a craft completes is baseline: no setting.

A profession's `>` keeps Height and skipped items. No Show in row (not asked for).

## Settings

- `craftVisionFocus` splits into `craftVisionCamera`, `craftVisionStay`, `craftVisionEdge`; the cast bar
  and window fade becomes the hider's list. All default on (what Focused Crafting does now).
- `craftVisionStrength` (one, 80%) replaces the per-profession ones; `craftVisionNudge_<look>` stays.

## Touches

CraftVision.lua (page rows, settings, reads), `Tools/offline/craftvision.lua` (the Focus checks read the
new keys), `Dev/CraftCastProbeTest.lua` (page step), `docs/guides/visions.html`, What's new. Menu Lab
(`build.py --menu forever` and `retail`), `rulewalk.py` and `upgrade-check.py` before the commit.

## Performance

Three booleans read once per craft instead of one, Strength read once per craft as the per-profession one
is now. No new per-frame work. The page builds when opened, as now.
