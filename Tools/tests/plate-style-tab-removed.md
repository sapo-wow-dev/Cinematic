# Nameplates Style tab removed: test ledger
Goal: Nameplate Style's look (marks, Default's colors) is plain on/off with Nameplate Style's own switches; the Nameplates page has no Style tab and no Show in row.
Code: Options.lua, Plates/PlateIcons.lua, Plates/PlateParts.lua, Style/StylePages.lua, LazyPageDefaults.lua, Dev/PlateMatchTest.lua

## Questions
| # | Question | Client | Answer | From |
|---|----------|--------|--------|------|
| Q1 | Plate icon rule (alwaysrule) still right with the marks row gone? | forever | YES (6 pass; its 2 fails are Shoulder Cam on a mount and the minimap, not plates) | q98ce |
| Q2 | Settle to the game look, arrow and bars still right? | forever | YES (32 pass) | q96a4 |
| Q3 | Nameplate Style's page builds and shows its preview and editor after the tab's removal? | forever | open: q25c2 opened the Nameplates Show tab, preview not found; cause not known (mine or 5a57ca8b, 2026-12-11) | q25c2 |

## Runs
| Run | Date | Command | Answered | Still open, and why this run couldn't |
|-----|------|---------|----------|---------------------------------------|
| q98ce | 2026-12-18 | alwaysrule | Q1 | |
| q96a4 | 2026-12-18 | stylegameoff | Q2 | |
| q25c2 | 2026-12-18 | platematch stylepage | none | the test never reached the Style tab; no log of which tab was picked |

## Reevaluation before run 4
- Broke: the assumption that ns.OpenOptions("Nameplate Style") lands on the page's look preview. The window showed the Nameplates Show tab (Enemy inside), so the preview was not found; the test had not run since 2026-11-25, before the 2026-12-11 Style-tabs change.
- Unknown: does OpenOptions pick the Style tab at all now (Q3)? Is the preview found once the tab is asked for by name (ns.ShowHubPage)? If it still isn't, is that from the tab removal (Options.lua sections) or from 5a57ca8b? Do the editor shown / placed and the Preview list checks pass once the page is up?
- Covers: the changed test logs whether the preview is up after OpenOptions, asks for the tab by ShowHubPage if not, and logs whether that worked. A found preview answers the preview, list and editor checks in this run. If it still isn't up, the log says which path failed, which separates the two causes.
