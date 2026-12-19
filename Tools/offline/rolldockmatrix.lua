-- Roll Vision's dock button (Detach / Dock on its top panel), every state
-- (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-roll-dock-back.md):
--   python -I Tools/offline/run.py Tools/offline/rolldockmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rolldockmatrix.lua forever --base <ref>
-- before: the Popup location the player has (apart: Separate window picked on
-- the page, never detached: no earlier place known). act:
--   detach   one click: the place now
--   dock     Detach, then Dock: the place now, and any other setting left changed
--   profile  Detach, another profile and back, then Dock
--   page     Detach: an open settings page is told
--   demo     a click while the welcome window's demo holds the panel
--   after    the demo over, the rolls tested for real: the button's there
-- The rule (the user, 2026-12-11): Dock goes back to the place you had before
-- Detach, Right if none is known; the demo changes no real setting.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	F.Install(w)
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	GroupLootContainer = CreateFrame("Frame", "GroupLootContainer", UIParent)
	GroupLootContainer:SetSize(256, 60)
end)
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
ns.db.profiles["Mine"], ns.db.profiles["Other"] = {}, {}
ns.SetProfile("Mine")
assert(ns.ActiveProfile() == "Mine", "Mine not loaded")
local told = 0
ns.RefreshOptions = function() told = told + 1 end

local function Test()
	ns.TestRollWindow(true)
	local window = _G.CinematicRolls
	for _ = 1, 2 do window:GetScript("OnUpdate")(window, 0.1) end
	for _, card in ipairs({ window:GetChildren() }) do
		if card.dock and card:IsShown() and card.dock:IsShown() then return card.dock end
	end
end
-- (Hidden: the click's own code all the same, as a key or another addon could.)
local function Click(dock)
	if dock then dock:GetScript("OnClick")(dock) else ns.RollDockToggle() end
end
local function Settings()
	local now = {}
	for key in pairs(ns.DEFAULTS) do now[key] = ns.db[key] end
	return now
end
local function Left(before)
	local names = {}
	for key in pairs(ns.DEFAULTS) do
		if ns.db[key] ~= before[key] and key ~= "rollPlace" then names[#names + 1] = key end
	end
	table.sort(names)
	return #names > 0 and "; changed " .. table.concat(names, " ") or ""
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "roll-dock",
	fixed = { client = client },
	dims = {
		{ "before", { "down", "right", "left", "apart" } },
		{ "act", { "detach", "dock", "profile", "page", "demo", "after" } },
	},
	cell = function(c)
		ns.rollDemoSpot = nil
		ns.CloseRollWindow()
		for _, name in ipairs({ "Mine", "Other" }) do ns.db.profiles[name] = {} end
		ns.SetProfile("Other")
		ns.db.profiles["Mine"] = {}
		ns.SetProfile("Mine")
		local db = ns.db
		-- (The Visions' header tick starts off since 5bfd869d; an empty profile has it off, so the window
		-- would never show outside CineMode. This matrix is about the Dock button, not that tick.)
		db.rollWindow, db.rollSpot, db.outsideCineRoll = true, nil, true
		db.rollPlace = c.before == "apart" and "separate" or c.before
		GroupLootContainer:ClearAllPoints()
		GroupLootContainer:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 400)
		local before = Settings()
		if c.act == "demo" or c.act == "after" then
			ns.rollDemoSpot = function() return 700, 800 end
			local dock = Test()
			if c.act == "demo" then
				Click(dock)
				return ("button %s, %s%s"):format(dock and "shown" or "hidden", db.rollPlace, Left(before))
			end
			ns.rollDemoSpot = nil
			ns.CloseRollWindow()
			return Test() and "button shown" or "no button"
		end
		local dock = Test()
		if not dock then return "no button" end
		told = 0
		-- (apart: detached already, the first click is Dock.)
		if c.before ~= "apart" or c.act == "detach" or c.act == "page" then Click(dock) end
		if c.act == "page" then return told > 0 and "page told" or "page not told" end
		if c.act == "detach" then return db.rollPlace end
		if c.act == "profile" then
			ns.SetProfile("Other")
			ns.SetProfile("Mine")
		end
		Click(dock)
		return ns.db.rollPlace .. Left(before)
	end,
	pins = {
		{ "act=detach", "separate" },
		{ "act=detach before=apart", "right" }, -- (no earlier place known)
		{ "act=dock", "right" },
		{ "act=dock before=down", "down" },
		{ "act=dock before=left", "left" },
		{ "act=profile", "right" },
		{ "act=profile before=down", "down" },
		{ "act=profile before=left", "left" },
		{ "act=page", "page told" },
		{ "act=demo before=down", "button hidden, down" },
		{ "act=demo before=right", "button hidden, right" },
		{ "act=demo before=left", "button hidden, left" },
		{ "act=demo before=apart", "button hidden, separate" },
		{ "act=after", "button shown" },
	},
})
-- luacheck: pop
os.exit((cells.fails or 0) == 0 and 0 or 1)
