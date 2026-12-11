-- The Nameplate Style previews' fit (Plates/PlateRowLook.lua's ns.PlatePreviewFit) after the game's
-- plate Size changed, per page that fits one (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-11-plate-fit-size.md):
--   python -I Tools/offline/run.py Tools/offline/platefitsizematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/platefitsizematrix.lua forever --base <ref>
-- The fit makes room for a plate bigger than the usual 237.5 x 85 by the game plate's own size; that
-- size is set as the copy takes the game's settings (PlateCopy.lua's ApplyOptions: built, or taken
-- again after a change it missed while its page was closed, Flush skipping hidden previews).
-- Dimensions: the page (Quick, Auras, Layout, Cast Bars, Nameplate Style's preview; drawer = a Smart
-- row's drawer, the same direct fit on a one-list holder, Options.lua's FitPlate), the copy (built at
-- the usual size and the page closed before the change; new: not built yet; shown: the page open,
-- the change taken by PlateCopy.lua's Flush), the Size (same, or Huge: 304 x 109).
-- Each cell: the width the fit read first (the plate's size it made room for), the scale, the
-- stage's fitted height, and the outer stage's height where a page keeps one (Nameplate Style's and
-- Cast Bars' fixedHeight). Right: the fit reads the size the game has now.
-- luacheck: ignore 111 112 113 121 122 212 431

local client = arg and arg[1] or "forever"

local PAGES = { quick = "Nameplate Quick", auras = "Nameplate Auras", layout = "Nameplate Layout",
	cast = "Cast Bar Style", look = "Nameplate Style" }

local function Cell(c)
	local parts = dofile("Tools/offline/gameplate_parts.lua")(function() end)
	local timers = {}
	local size = { 237.5, 85 }
	local reads, watching
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
		issecretvalue = function() return false end
		parts.Install()
		C_NamePlate.GetNamePlateSize = function() return size[1], size[2] end
		C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
		-- (The game plate's size kept: the stand-in's frames all read 100 x 20.)
		local M = w.Methods
		local GetW, GetH, SetSize = M.GetWidth, M.GetHeight, M.SetSize
		M.GetWidth = function(self)
			local gw = rawget(self, "_gw")
			if gw then
				if watching == self then reads[#reads + 1] = gw end
				return gw
			end
			return GetW(self)
		end
		M.GetHeight = function(self) return rawget(self, "_gh") or GetH(self) end
		M.SetSize = function(self, w2, h2)
			if rawget(self, "_gw") then rawset(self, "_gw", w2) rawset(self, "_gh", h2) end
			if SetSize then return SetSize(self, w2, h2) end
		end
	end)
	local made = {}
	local Make = ns.MakePlateRowLookPreview
	if not Make then return "no previewer" end
	ns.MakePlateRowLookPreview = function(parent, width, kind, opts)
		local holder = Make(parent, width, kind, opts)
		if opts and opts.oneList then made[#made + 1] = holder end
		return holder
	end
	local holder, Draw
	if c.page == "drawer" then
		holder = ns.MakePlateRowLookPreview(UIParent, 230, "others", { oneList = true })
		holder.stageH = 150
		Draw = function() ns.PlatePreviewFit(holder, 230, 150, holder.plateLift or 38) end
	else
		local ok, err = pcall(ns.MakeLazyPages, "platefitsize test", { { canvas = ns.SettingsPageCanvas(PAGES[c.page]) } })
		if not ok then return "error: " .. tostring(err) end
		if c.page == "quick" then
			holder = ns.plateQuickPage and ns.plateQuickPage.holder
			Draw = function() ns.plateQuickPage.Redraw() end
		elseif c.page == "auras" then
			holder = ns.plateAurasPage and ns.plateAurasPage.holder
			Draw = function() ns.plateAurasPage.Redraw() end
		elseif c.page == "layout" then
			holder = ns.plateLayoutPage and ns.plateLayoutPage.holder
			Draw = function() ns.plateLayoutPage.Redraw() end
		else
			holder = made[1]
			Draw = function() local outer = holder:GetParent() outer:Show() outer:Refresh() end
		end
	end
	ns.MakePlateRowLookPreview = Make
	if not holder then return "no preview" end
	local game = holder.gamePlate
	if not game then return "no game plate" end
	rawset(game, "_gw", 237.5)
	rawset(game, "_gh", 85)
	local function Run()
		local due = timers
		timers = {}
		for i = 1, #due do pcall(due[i]) end
	end
	holder:Show()
	if c.copy ~= "new" then
		local ok, err = pcall(Draw)
		if not ok then return "error: first draw: " .. tostring(err) end
		Run()
		if not game.gameCopy then return "not built" end
	end
	-- (The page closed, its plate hidden with it: the stand-in's IsVisible is the frame's own.)
	if c.copy == "built" then holder:Hide() game:Hide() end
	if c.size == "huge" then size[1], size[2] = 304, 109 end
	reads, watching = {}, game
	wow.Fire("CVAR_UPDATE", "nameplateSize")
	if c.copy == "shown" then
		Run() -- (PlateCopy.lua's Flush: the copy takes it, the preview fitted again)
	else
		Run()
		holder:Show()
		local ok, err = pcall(Draw)
		if not ok then return "error: draw: " .. tostring(err) end
		Run()
	end
	watching = nil
	local outer = holder:GetParent()
	local stage = (c.page == "look" or c.page == "cast") and outer and rawget(outer, "fixedHeight")
	return ("read=%s scale=%s fit=%s stage=%s"):format(tostring(reads[1] or "none"),
		holder.gameScale and ("%.2f"):format(holder.gameScale) or "none",
		holder.fitHeight and ("%.0f"):format(holder.fitHeight) or "none", stage and ("%.0f"):format(stage) or "-")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "plate-fit-size-retail" or "plate-fit-size",
	fixed = { client = client },
	dims = {
		{ "page", { "quick", "auras", "layout", "cast", "look", "drawer" } },
		{ "copy", { "built", "new", "shown" } },
		{ "size", { "same", "huge" } },
	},
	cell = Cell,
	-- (The stand-in's frames read 100 x 20: the scale is the fit's floor on the tabs' 100-wide stand-in
	-- stage, and the stage its 230 (150 in a drawer). The width read is what's checked: the size now.)
	pins = {
		-- (6801ad7d: the stage went from 230 to 274 tall, and Cast Bars' scale is
		-- the 0.60 floor too. Pins updated at the checkup of 2026-12-11, OK'd by the user.)
		{ "", "read=237.5 scale=0.60 fit=274 stage=-" },
		{ "size=huge", "read=304 scale=0.60 fit=274 stage=-" },
		{ "page=cast", "read=237.5 scale=0.60 fit=274 stage=274" },
		{ "page=cast size=huge", "read=304 scale=0.60 fit=274 stage=274" },
		{ "page=look", "read=237.5 scale=0.60 fit=274 stage=274" },
		{ "page=look size=huge", "read=304 scale=0.60 fit=274 stage=274" },
		-- (A drawer: its first fit measures the plate, the copy built first.)
		{ "page=drawer", "read=237.5 scale=0.78 fit=150 stage=-" },
		{ "page=drawer size=huge", "read=304 scale=0.63 fit=150 stage=-" },
		-- (Retail: no game plate, the drawn plates.)
		{ "client=retail", "no game plate" },
		-- (No Layout page there, and Cast Bars and Nameplate Style make no game-plate previewer.)
		{ "client=retail page=layout", "no preview" },
		{ "client=retail page=cast", "no preview" },
		{ "client=retail page=look", "no preview" },
	},
})
