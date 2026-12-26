# Overview, area pages and left list: one look (2026-12-25)

Mock: Tools/overview-one-page-mock.src.html, built by overview-one-page-mock-build.py into style-lab/out.
Built 2026-12-25: the Overview, Atmosphere's and Visions' lists, the choice by the title there and on Camera. Not built:
the flat left list, the choice by a feature page's own title, Always per camera.
Ask: a player wants Off / CineMode / Always per feature (Roll Vision always, the rest in CineMode); the user wants the
Overview, the hubs' General pages and the left list redesigned like Craft Vision's page.

## Today
- Each Vision has its own saved tick (Core.lua OUTSIDE_CINE) and the game code obeys it. No control sets one alone:
  the Overview's rows are plain pills (PLAIN_PILL, the user 2026-12-18) and the Visions' pages don't have it.
- A heading's pick writes every tick of its area, so it wipes a single one set another way.
- The same switches are on the Overview and again on each hub's General page. Four lists scroll inside the Overview.

## Mock (second round, 2026-12-25)
The user on the first (every feature with its switch on the Overview, the choice on hover): "a bit overwhelming and i
dont see how you set it to be off cinemode or always". So: few lines, and the choice always in sight.
- Overview: one card, a line per area. Each has Off | CineMode | Always side by side (Interface: Off | CineMode) and opens
  its area. What differs is said under the name ("Always: Roll Vision").
- Settings is the card's fifth line, with no choice on it (the user, 2026-12-25): the only way in
  besides search ("i dont want settings in left nav. its too much"). Its page has "< Cinematic" back.
- An area's page: one list, in place of its General page, the same three beside its title. Each feature has ONE control,
  a dropdown saying Off, CineMode or Always (Off or On where there's no choice), in place of its switch. The dropdown
  exists (OverviewPage.lua MakeDrop). Interface: plain switches in two columns, under Combat, Nameplates and Info.
- A feature's page: the same dropdown by its title, and "< Visions" back.
- An area lights what most of its features are on, and names the others, so "Mixed" isn't needed (B171 stays fixed).
- Picking the other mode for an area sets all of its features. Off and back on keeps the ones that differ (today a pick
  writes them all).
- Left list: one level, no arrows, no Settings line. The Overview / Settings tabs go.

## Touches
UI/OverviewPage.lua; Options.lua (hubs' General pages, OUTSIDE, menu.order, the left-list painter, the tab row).
No new saved key and no migration for Visions, Tint, Letterbox, Weather and Audio: the ticks are kept as they are.

## Open
- Camera: Cameras' tick also holds Shoulder Cam and Controls (CAMERA_SWITCHES, CAMERA_HELD), so Shoulder Cam on Always
  with Auto Cams on CineMode does nothing today. A choice per camera needs that split, with a migration.
- Screen Effects: only its vignette has a tick (outsideCineVignette). The rest of the page: not checked.
- Interface: no Always. Its frames have their own Show in.
- Pages with no line of their own open through their hub today (tabOf). Every page that way, on Forever with the gamepad
  UI: needs a run.
- Favorites, breadcrumbs, search and the demo eyes: kept, not drawn in the mock.
- Every view fits with no scroll. Long languages: not checked.

## Order
1. The Visions page's list with its dropdowns (answers the player).
2. The Overview's four lines and the other area pages.
3. The left list, and Settings opened from the Overview: together with Tools/settings-one-page-plan.md, which assumes the tab.

## Tests
Offline: overview.lua, overviewoutsidematrix.lua, headerscinedefault.lua, rangecraftcine.lua extended (one tick alone,
heading sets all, held rows); Menu Lab both clients and long languages. In game: extend Dev/OverviewPageTest.lua.

## Performance
Built once at first show, painted on show, click and Refresh, as today; no per-frame code. Fewer frames: four lines
in place of about 40 rows and four scroll frames; an area's rows are made as its page first opens. A one-level list gives the painter (every 0.15 s while Settings is open)
no guides to draw.
