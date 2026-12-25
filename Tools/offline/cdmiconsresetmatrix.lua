-- The Cooldown Manager page's two Resets (the audit kit's matrix, Tools/offline/matrix.lua;
-- fix card Tools/audits/2026-12-10-cdm-icons-reset.md):
--   python -I Tools/offline/run.py Tools/offline/cdmiconsresetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/cdmiconsresetmatrix.lua forever --base <ref>
-- The Settings tab's Reset beside Smart set puts back "every icon setting" (the spells'
-- modes, Smart set, the grid's cells and rows' looks); the page's Reset page puts back all
-- of the page. Before the fix the icons' Reset passed CINEMATIC_RESET_PART no page
-- (ResetPage(nil, keys)): nothing reset. The states: which Reset (icons, page), and one
-- setting of yours: a spell's mode (cooldownReadyOnly), Smart set (cooldownSmartDefaults),
-- a row's look (cooldownRowSettings), the Flash color (the page's, not an icon setting),
-- and the page's own switch (handleCooldowns: a Reset keeps switches). Each cell: the
-- setting after Reset and Yes, "reset" (back to the profile's) or "kept".
-- The rule (the button's tip, "Resets every icon setting to the active profile's"): the
-- icons' Reset resets the icon settings only; Reset page all but switches.

local client = arg and arg[1] or "forever"
-- (The icons' Reset is on the old grid's page, shown with Style left out; the one page's Reset page: cooldownpage.lua.)
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	CinematicDB = { loadStyle = false } -- luacheck: ignore 111
end)
local L = ns.L
local db = ns.db

if ns.MakeLazyPages then ns.MakeLazyPages("cdm icons reset matrix") end
local canvas = ns.settingsCanvases and ns.settingsCanvases[L["Cooldown Manager"]]
local content = canvas and canvas.content

-- The icons' Reset: the Settings tab's button reading Reset (no search row).
local function FindReset(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.searchSkip and child.GetText and child:GetText() == L["Reset"]
			and child:GetScript("OnClick") then
			return child
		end
		local found = FindReset(child)
		if found then return found end
	end
end
local iconsReset = content and FindReset(content)

-- One setting of yours each: a value the profile's isn't.
local SETTINGS = {
	mode = { "cooldownReadyOnly", function() return { [12345] = true } end },
	smart = { "cooldownSmartDefaults", function(base) return not base end },
	rowlook = { "cooldownRowSettings", function() return { essential = { keybinds = true } } end },
	flashcolor = { "cooldownFlashR", function(base) return (type(base) == "number" and base or 0) + 0.37 end },
	switch = { "handleCooldowns", function(base) return not base end },
}
-- (A list put back to no entries: cleared in place, or nil, the same to the player.)
local function Same(a, b)
	if a == nil and type(b) == "table" then return next(b) == nil end
	if b == nil and type(a) == "table" then return next(a) == nil end
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k, v in pairs(b) do if not Same(v, a[k]) then return false end end
	return true
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "cdm-icons-reset-" .. client,
	fixed = { client = client },
	dims = {
		{ "reset", { "icons", "page" } },
		{ "yours", { "mode", "smart", "rowlook", "flashcolor", "switch" } },
	},
	cell = function(c)
		if not content then return "no-page" end
		if c.reset == "icons" and not iconsReset then return "no-button" end
		local key, Yours = SETTINGS[c.yours][1], SETTINGS[c.yours][2]
		local base = ns.ResetBase()[key]
		local was = db[key]
		local mine = Yours(base)
		db[key] = Yours(base) -- (its own copy: a Reset clears a list in place)
		local popup, data
		local show = ns.ShowPopup
		ns.ShowPopup = function(name, _, _, d) popup, data = name, d end
		local out
		local ok, err = pcall(function()
			if c.reset == "icons" then
				iconsReset:GetScript("OnClick")(iconsReset)
				if popup ~= "CINEMATIC_RESET_PART" then out = "no-popup" return end
				StaticPopupDialogs.CINEMATIC_RESET_PART.OnAccept(nil, data)
			else
				StaticPopupDialogs.CINEMATIC_RESET_PAGE.OnAccept(nil, content)
			end
			out = Same(db[key], mine) and "kept" or Same(db[key], base) and "reset" or "other"
		end)
		ns.ShowPopup = show
		db[key] = was
		if not ok then return "error: " .. tostring(err) end
		return out
	end,
	pins = {
		{ "", "reset" },
		{ "yours=switch", "kept" }, -- (a Reset keeps the page's switch: the user's call, 2026-11-21)
		{ "reset=icons yours=flashcolor", "kept" }, -- (the Flash style isn't an icon setting)
	},
})
