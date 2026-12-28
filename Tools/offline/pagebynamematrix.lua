-- A settings page opened by its name (ns.OpenOptions: a link, a favorite, a
-- search result, /cine find) shows that page, whatever the settings window
-- showed before (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-13-page-by-name.md):
--   python -I Tools/offline/run.py Tools/offline/pagebynamematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/pagebynamematrix.lua forever --base <ref>
-- On a stand-in settings window that shows and hides its lines as the game's:
--   window  closed     not open yet
--           elsewhere  open on another hub's line (Cameras)
--           first      open on the page's own line, at its first tab
--   then    none       nothing more
--           line       a moment later away and back to its line in the left list:
--                      still that page (its line is its hub's since 2026-12-26;
--                      a page's own line opened its first tab before)
--   page    a first tab, looks (Style tabs), and pages under another's icon
-- Each cell: "asked page" / "first tab" / the page showing.
-- (Found by the prerelease sweep, 2026-12-13: "page didn't show" on 30 pages.)

local client = arg and arg[1] or "forever"
local categories, current, panel = {}, nil, nil
local function StandInSettings(wow)
	local function Category(frame, name)
		local category = { frame = frame, name = name, id = #categories + 1 }
		function category.GetID(self) return self.id end
		function category.GetName(self) return self.name end
		categories[category.id] = category
		return category
	end
	panel = wow.CreateFrame("Frame", "SettingsPanel")
	panel:Hide()
	local function Pick(category)
		panel._shown = true
		if category == current then return end
		local was = current
		current = category
		if was then
			was.frame:Hide()
			local onHide = was.frame:GetScript("OnHide")
			if onHide then onHide(was.frame) end
		end
		category.frame:Show()
		local onShow = category.frame:GetScript("OnShow")
		if onShow then onShow(category.frame) end
	end
	rawset(panel, "IsShown", function(self) return self._shown ~= false end)
	rawset(panel, "GetCurrentCategory", function() return current end)
	rawset(panel, "SelectCategory", function(_, category) Pick(category) end)
	rawset(_G, "SettingsPanel", panel)
	_G.Settings = setmetatable({
		RegisterCanvasLayoutCategory = function(frame, name) return Category(frame, name) end,
		RegisterCanvasLayoutSubcategory = function(_, frame, name) return Category(frame, name) end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function(id)
			local category = type(id) == "table" and id or categories[id]
			if category then Pick(category) end
		end,
	}, { __index = function() return wow.Stub end })
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", StandInSettings)
local clock = 0
GetTime = function() return clock end -- luacheck: ignore 121
InCombatLockdown = function() return false end -- luacheck: ignore 121
ns.MakeLazyPages("pagebyname")

local canvases = {}
for _, page in ipairs(ns.SettingsPages()) do if page.key then canvases[page.key] = page.canvas end end

-- (page -> its line's first tab)
local PAGES = {
	["Nameplates"] = "Nameplates", -- (a first tab itself)
	["Nameplate Style"] = "Nameplates",
	["Minimap Style"] = "HUD:minimap",
	["Chat Style"] = "HUD:chat",
	["Action Style"] = "HUD:bars",
	["Vitals Style"] = "Vitals Vision",
	-- (Weather Style's went into Weather's own page, 2026-12-26.)
	["Tooltips"] = "Mouseover groups",
	["Error Messages"] = "HUD:interface",
}
-- (A page folded into another since bda94b27, 2026-12-26: its old name opens that one at its line, still "asked page"
-- here. The errors' line on Menus & Info.)
local LINES = { ["Error Messages"] = "errors" }
local names = {}
for name in pairs(PAGES) do names[#names + 1] = name end
table.sort(names)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "page-by-name",
	fixed = { client = client },
	dims = {
		{ "window", { "closed", "elsewhere", "first" } },
		{ "then", { "none", "line" } },
		{ "page", (function()
			local list = {}
			for i, name in ipairs(names) do list[i] = (name:gsub(" ", "_")) end
			return list
		end)() },
	},
	cell = function(c)
		local name = c.page:gsub("_", " ")
		local at, line = LINES[name] and PAGES[name] or name, nil
		local canvas = canvases[at]
		if not canvas then return "no page" end
		-- The window as it was: on Cameras, then shut, or on the page's own line.
		clock = clock + 10
		ns.OpenOptions("Camera")
		clock = clock + 10
		if c.window == "closed" then
			local was = current
			current = nil
			if was then
				was.frame:Hide()
				local onHide = was.frame:GetScript("OnHide")
				if onHide then onHide(was.frame) end
			end
			panel._shown = false
		elseif c.window == "first" then
			ns.OpenOptions(PAGES[name])
		end
		clock = clock + 10
		if LINES[name] then
			line = ns.showPages[at].lineOf[LINES[name]]
			line.list.open = nil
		end
		ns.OpenOptions(name)
		if c["then"] == "line" then
			clock = clock + 10
			local category = current
			ns.OpenOptions("Camera")
			clock = clock + 10
			Settings.OpenToCategory(category)
		end
		if ns.HubTileShowing(canvas) == at then
			return (not line or line.list.open == line) and "asked page" or "its line shut"
		end
		return "another page"
	end,
	pins = {
		{ "", "asked page" },
	},
})
