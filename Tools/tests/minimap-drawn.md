# Minimap drawn map: test ledger
Goal: the minimap's zoom-step redraw (RedrawMinimapWhenShown) runs only where the map is drawn (caves, buildings, Stormwind), not in the open world, on WoW Forever.
Code: Frames.lua (ns.MinimapMayGoStale, RedrawMinimapWhenShown), Dev/MinimapDrawnTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Does the minimap write minimapInsideZoom (not minimapZoom) in Stormwind Trade District, where IsIndoors() is false? | forever | YES (IsIndoors false, drawn map in the shot) | run 1 qdea7 |
| Q2 | Does it write minimapZoom in the open world and minimapInsideZoom in a building? | forever | building (Gilded Rose): INSIDE. Open world: open | run 1 qdea7 |
| Q3 | Does C_Minimap.GetViewRadius differ between drawn and world maps? | forever | YES so far: 150 drawn (Trade District, inn), 233.3 world (Valley of Heroes, Elwynn); flips with the zoom CVar | runs 1+2 |
| Q4 | Fallbacks: IsResting / C_Minimap.GetUiMapID / map type line up with drawn places? | forever | UiMapID nil, bestMap 1453 type 3 everywhere in SW; IsIndoors flickers in Trade District. Not usable | run 1 qdea7 |
| Q7 | A free tell (no zoom step) for the mode? | forever | NO (console export + Wow.exe strings 2026-12-09: drawn map = WMOMinimapTexture art through minimapPortalMax portals; no CVar, command, call or event says so). Also: Blizzard's MINIMAP_UPDATE_ZOOM handler only sets the zoom buttons; GetZoom vs the two CVars works only when they differ (this character: both 0) | source + run 1 |
| Q5 | IsIndoors() false in Trade District | forever | YES (user 2026-11-18; fbbbe40e) | memory forever-minimap-redraw |
| Q6 | The map goes stale only if you moved while it was hidden | forever | YES | memory forever-minimap-redraw (2026-10-12) |

## Plan tree
Q1+Q2 yes -> ns.MinimapMayGoStale on Forever = "the inside zoom CVar is the one in use". The step needs a per-show check that costs nothing: cache the mode from MINIMAP_UPDATE_ZOOM / zone events (counted in run 1) instead of a zoom step. Then confirm run: open world shows no redraw, Trade District and a cave still redraw.
Q1 no, Q3 yes -> use the view radius the same way.
All no -> Q4 fallbacks (IsIndoors or IsResting), or redraw only after moving while hidden (Q6).

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| 1 | 2026-12-09 | qdea7 minimapdrawn | Q1 yes, Q3 no, Q4 no; building INSIDE | open world never logged: the test's own SetZoom fired MINIMAP_UPDATE_ZOOM, which woke it again (81 rows, 164 events) and the user stopped after 34 s. Fixed: events within 1 s of our own step ignored |

## Build (2026-12-09)
Frames.lua ns.RedrawMinimapNow: on Forever the redraw's own zoom step reads minimapZoom; moved = world map, zoom put back in the same frame (no redraw, ns.minimapRedrawStats.world); not moved = drawn map, next-frame put back as before (.drawn). Run 2 (minimapdrawn, CineMode left on): each row runs the real redraw and checks it took the probe's side; real show redraws logged with the place; open world must be logged.
| 2 | 2026-12-09 | qcfde minimapdrawn | 16 pass: real redraw matched the probe at every row (6 drawn, 7 world); open world = minimapZoom; view radius 150 vs 233.3 | shots 2-4 caught the minimap faded (CineMode on): only the backing panel, so no picture of the world map or of a stale map |

## Run 3 plan (2026-12-09)
Step 2 hidden (walk step proven by qcfde): per trial the test hides the minimap (alpha 0, Cinematic's redraw held by ns.devHoldMinimapRedraw), you walk ~5 s, it shows it and shoots BEFORE any redraw, then runs ns.RedrawMinimapNow and shoots AFTER. Answers: Q8 does the world map come back fine with no redraw (BEFORE shot in the open world)? Q9 does the drawn map still come back stale and get fixed (Trade District BEFORE vs AFTER)? Q3 again: view radius side per trial, a cave or another city if handy.
| 3 | 2026-12-09 | q3b26 minimapdrawn (step hidden) | Q8 YES: Elwynn, hidden + walked, came back fully drawn with no redraw (shot 173652). Q3: radius 233.3 world / 150 drawn again, matched the zoom CVar both trials | Q9 open: Trade District came back drawn, not blank, before the redraw (shot 173754); the October stale map didn't show with a ~5 s walk. No cave or other city tried |
