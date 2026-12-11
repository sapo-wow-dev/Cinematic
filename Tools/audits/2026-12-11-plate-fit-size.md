# Nameplate Style previews: the fit reads the game's plate Size as it is now (fix card)
Fix: a preview fitted before its own draw (Quick, Auras, Layout, a Smart row's drawer) read the game plate's old size after the game's plate Size changed while the page was closed: Huge drawn edge to edge till the next draw
Found by: checkup 2026-12-11 (8f59f2a2, 0fa827a2)
Code: Plates/PlateRowLook.lua: ns.PlatePreviewFit
Clients: both
Base: 234d7499

## Before / after
- Before: the game's nameplate Size changed (Huge) while Nameplate Style was closed, then Quick, Auras or Layout opened (or a Smart row's drawer): the first draw made room for the usual-size plate, so a Huge plate filled the stage edge to edge and the height guide's words sat on its bar, till the page was drawn again. A drawer whose plate wasn't built yet got no measured fit on its first draw.
- After: the fit readies the game plate first (builds its copy or takes the game's settings again, as its own draw does next), so it reads the size the game has now. Nameplate Style's own preview and Cast Bars did this already: unchanged.

## Who relies on the old behavior
- Players: none rely on it; anyone with a Size other than the one their copy was built at saw the wrong fit once per page open.
- Other features: callers of ns.PlatePreviewFit: Options.lua (Nameplate Style's preview, after GamePlateReady already; a Smart row's drawer, fit first), PlateQuickPage.lua (Quick, Auras: fit first), PlateLayoutPage.lua (fit first), PlateCastStyle.lua (after GamePlateReady already), PlateCopy.lua's Flush (after Retake already). For them the added GamePlateReady is a no-op or what holder:Refresh did a line later.
- Other addons: none.
- Tests that encode it: Tools/offline/gameplate.lua (fits a built copy: unchanged), ctpreviewplatematrix.lua (no fit), Dev/StyleStudioTest.lua:1624 (refits a kept fit: reads the same or newer size).

## States (the matrix)
The page that fits (Quick, Auras, Layout, Cast Bars, Nameplate Style's preview, a drawer's direct fit), the copy (built and its page closed before the change; not built; the page open, Flush taking the change), the game's Size (same, Huge), the client. Each cell: the width the fit read first, the scale, the fitted stage, the outer stage's height (Nameplate Style's and Cast Bars' fixedHeight).
Test: Tools/offline/platefitsizematrix.lua forever
Test: Tools/offline/platefitsizematrix.lua retail

## Meant to change
| Matrix | Cell | Before | After |
|--------|------|--------|-------|
| plate-fit-size | page=quick copy=built size=huge | read=237.5 scale=0.60 fit=230 stage=- | read=304 scale=0.60 fit=230 stage=- |
| plate-fit-size | page=auras copy=built size=huge | read=237.5 scale=0.60 fit=230 stage=- | read=304 scale=0.60 fit=230 stage=- |
| plate-fit-size | page=layout copy=built size=huge | read=237.5 scale=0.60 fit=230 stage=- | read=304 scale=0.60 fit=230 stage=- |
| plate-fit-size | page=drawer copy=built size=huge | read=237.5 scale=0.78 fit=150 stage=- | read=304 scale=0.63 fit=150 stage=- |
| plate-fit-size | page=drawer copy=new size=same | read=237.5 scale=0.78 fit=none stage=- | read=237.5 scale=0.78 fit=150 stage=- |
| plate-fit-size | page=drawer copy=new size=huge | read=237.5 scale=0.78 fit=none stage=- | read=304 scale=0.63 fit=150 stage=- |

## Expectations changed
| File | Check | Was | Now | OK'd |
|------|-------|-----|-----|------|
| none | | | | |

## Risk
low: the Nameplate Style previews' first draw after a Size change; Forever only (retail has no game plate). Cost: one GamePlateReady per fit (a field check once built; the build or Retake it does moves a line earlier, out of holder:Refresh), per preview draw, never per frame; no garbage. Not proven offline: the stand-in's frames read 100 x 20, so the scale and stage don't show the Huge plate's real room; the outer stage after a Flush (below). Not fixed, by reading: PlateCopy.lua's Flush fits the inner holder only, so Nameplate Style's and Cast Bars' outer fixedHeight (Options.lua ~15026, PlateCastStyle.lua ~3182) is set again only at their next Refresh; the stand-in's fitted stage stays at its 230 floor, so the matrix can't show whether it lags in game.
