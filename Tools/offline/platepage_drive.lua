-- Nameplates > Style's page (Plates/PlatePage.lua) driven as the old Layout tab's checks drove theirs: a part
-- opened for a kind of plate, the mouse over the plate or not, its key frame. dofile("...")(ns) opens the page.
-- luacheck: ignore 111 112 113 121 122
return function(ns)
	local P = ns.platePage
	if not P then return nil end -- (code before the page: the check says so)
	ns.db.handlePlates, ns.db.handlePlateStyle = true, true
	ns.MakeLazyPages("platepage drive", { { canvas = ns.SettingsPageCanvas("Nameplate Style") } })
	P.canvas:Show()
	P.under.IsVisible = function() return true end
	return {
		P = P, keys = P.keys, holder = P.stage,
		Edit = function(scope) P.Home() P.scope = scope end,
		-- (Going to a part keeps the kind picked, as a click on the plate does.)
		Select = function(part) P.OpenPart(part) end,
	}
end
