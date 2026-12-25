-- Nameplates > Style's page (Plates/PlatePage.lua) at rest and its keyboard (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platelayoutpage.lua < /dev/null
-- The page builds with no error and is hidden once built; its key frame has no key script and no keyboard on
-- the list of rows, only with a part, Themes or Smart open; every key but an arrow over the plate and Escape
-- goes on to the game; closed, the keyboard's let go. (2026-11-25, the Layout tab's first build: its key frame
-- stayed up with the keyboard on, and every key in the game went to it.) A part opened shows on the plate.
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local calls = {}
local parts = dofile("Tools/offline/gameplate_parts.lua")(function(text) calls[#calls + 1] = text end)
local errors = {}
local function Load(client)
	return dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
		issecretvalue = function() return false end
		parts.Install()
	end)
end

local ns = Load("forever")
-- (Errors the addon caught and reported while building: none wanted.)
local logged = ns.ReportError
local P = ns.platePage
Check("no page before its first opening", P ~= nil and P.under == nil)
local made = ns.SettingsPageCanvas("Nameplate Style")
Check("hidden before it's opened", made and not made:IsShown())
local page = dofile("Tools/offline/platepage_drive.lua")(ns)
Check("the page is built", page ~= nil and P.under ~= nil)
if page then
	local keys = page.keys
	Check("its key frame has no key script on the list of rows", keys:GetScript("OnKeyDown") == nil)
	local propagate, keyboard
	keys.SetPropagateKeyboardInput = function(_, on) propagate = on end
	keys.EnableKeyboard = function(_, on) keyboard = on end
	local over = true
	page.holder.IsMouseOver = function() return over end
	ns.db.handlePlateStyle, ns.db.plateLayoutData = true, nil
	page.Edit("all")
	page.Select("level")
	local onKey = keys:GetScript("OnKeyDown")
	Check("a part opened: a key script, the keyboard on", onKey ~= nil and keyboard == true)
	Check("...every key passed on to start with", propagate == true)
	onKey(keys, "W")
	Check("W over the plate: passed on to the game", propagate == true)
	over = false
	onKey(keys, "RIGHT")
	Check("an arrow off the plate: passed on, nothing moved", propagate == true and ns.db.plateLayoutData == nil)
	over = true
	IsShiftKeyDown = function() return false end
	onKey(keys, "RIGHT")
	local layout = ns.PlateLayoutGet("all")
	local p = layout and layout.parts and layout.parts.level
	Check("the right arrow: the level box 1 right", p and p.x == 1, p and p.x)
	onKey(keys, "ESCAPE")
	Check("Escape: back to the rows, the keyboard let go", P.view.t == "home" and keyboard == false
		and keys:GetScript("OnKeyDown") == nil)
	page.Select("level")
	P.root:GetScript("OnHide")(P.root)
	Check("the page closed: the keyboard let go", keyboard == false and keys:GetScript("OnKeyDown") == nil)
	ns.db.plateLayoutData = nil
	ns.PlateLayoutChanged()
	-- (Opening a part puts it on the plate: the user, 2026-11-25, Debuffs picked, none shown.)
	local WANTS = { debuffs = { "debuffs" }, buffs = { "buffs" }, crowd = { "crowd" }, marker = { "marker" },
		castShield = { "locked" }, softTarget = { "quest" }, castText = { "casting" }, elite = { "elite" } }
	P.holder.IsVisible = function() return true end
	for _, key in ipairs({ "debuffs", "buffs", "crowd", "marker", "castShield", "softTarget", "castText", "elite" }) do
		page.Edit("all")
		page.Select(key)
		local all = true
		for _, want in ipairs(WANTS[key]) do if not P.holder.states[want] then all = false end end
		Check("opening " .. key .. " shows " .. table.concat(WANTS[key], " and "), all)
	end
	Check("the elite mark: no marker with it (the game hides it under one)", not P.holder.states.marker)
end
Check("no error reported while building", logged == ns.ReportError and #errors == 0)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
