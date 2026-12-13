-- Frames follow you's floor for Vertical offset's drop, every state (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-10-shoulder-floor-addon-bars.md):
--   python -I Tools/offline/run.py Tools/offline/shoulderfloormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/shoulderfloormatrix.lua --base <ref>
-- The action bars at the bottom: the game's shown or hidden, an action bar
-- addon's (none, FlareUI, Bartender4, ElvUI, EllesmereUI: the names their
-- Support files give the Main bar and Bottom left/right rows, ns.rowStandIns,
-- with Bartender4's and ElvUI's vehicle leave button holders shown high), the
-- game's vehicle bar (OverrideActionBar) up or not; the lowest followed frame
-- on the screen or on a nameplate (Forever's PRD can be), the drop on the
-- frames none yet or 50 down. Each cell: the floor (drive.tilt.BarsTop) and
-- how far the frames may go down (drive.tilt.Room, Lowest point 0).
-- The rule (the user, 2026-12-10, "a floor setting that defaults to action
-- bars top"): the frames stop at the top of the highest bottom action bar
-- shown, whoever draws it, so the room is the moved frame's place (bottom 250)
-- less the bars' top; a frame on a nameplate doesn't go down with the drop and
-- doesn't count. The pet or stance bar on top of them counts too, the game's
-- or the addon's, unless it's off to the side of the screen (small; the user,
-- 2026-12-13: the swing timers came down onto a pet bar's place, run q19e3).

local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local T = ns.ShoulderTilt
rawset(UIParent, "GetHeight", function() return 768 end)
rawset(UIParent, "GetWidth", function() return 1600 end)
rawset(UIParent, "GetEffectiveScale", function() return 1 end)

local function Box(bottom, top, extra)
	local box = { IsVisible = function() return true end, GetBottom = function() return bottom end,
		GetTop = function() return top end, GetEffectiveScale = function() return 1 end }
	for k, v in pairs(extra or {}) do box[k] = v end
	return box
end
local plate = { GetName = function() return "NamePlate1" end }
-- (Each addon's rows as its Support file names them; ADDON_BARS: where they sit.)
local ROWS = {
	flareui = { mainbar = { "FlareUI_ActionBar1" }, bottomleft = { "FlareUI_ActionBar2" },
		bottomright = { "FlareUI_ActionBar3" } },
	bartender = { mainbar = { "BT4Bar1", "BT4BarVehicle" }, bottomleft = { "BT4Bar6" }, bottomright = { "BT4Bar5" } },
	elvui = { mainbar = { "ElvUI_Bar1", "VehicleLeaveButtonHolder" }, bottomleft = { "ElvUI_Bar6" },
		bottomright = { "ElvUI_Bar5" } },
	ellesmere = { mainbar = { "EABBar_MainBar" }, bottomleft = { "EABBar_Bar2" }, bottomright = { "EABBar_Bar3" } },
}
local HOLDERS = { BT4BarVehicle = true, VehicleLeaveButtonHolder = true }
local GAME = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "OverrideActionBar" }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "shoulder-floor",
	fixed = { client = client },
	dims = {
		{ "gamebars", { "shown", "hidden" } },
		{ "addon", { "none", "flareui", "bartender", "elvui", "ellesmere" } },
		{ "vehicle", { "off", "on" } },
		{ "lowest", { "screen", "plate" } },
		{ "drop", { "0", "50" } },
		-- (The pet or stance bar: none, up in the middle, a hidden one, or up at the left edge.)
		{ "small", { "none", "pet", "stance", "hidden", "side" } },
	},
	cell = function(c)
		local set = {}
		local function Put(name, value)
			set[#set + 1] = name
			rawset(_G, name, value)
		end
		for _, name in ipairs(GAME) do Put(name, false) end
		if c.gamebars == "shown" then Put("MainMenuBar", Box(0, 60)) end
		if c.vehicle == "on" then Put("OverrideActionBar", Box(0, 130)) end
		local rows = ROWS[c.addon]
		local standWas = {}
		for _, row in ipairs({ "mainbar", "bottomleft", "bottomright" }) do
			standWas[row] = ns.rowStandIns[row]
			ns.rowStandIns[row] = rows and rows[row] or nil
			for _, name in ipairs(rows and rows[row] or {}) do
				Put(name, HOLDERS[name] and Box(300, 340) or row == "mainbar" and Box(40, 100) or Box(70, 95))
			end
		end
		for _, name in ipairs({ "PetActionBar", "StanceBar" }) do Put(name, false) end
		local small = { pet = ns.rowStandIns.pet, stance = ns.rowStandIns.stance }
		ns.rowStandIns.pet, ns.rowStandIns.stance = nil, nil
		if c.small ~= "none" then
			local side = c.small == "side"
			local box = Box(110, 145, { GetLeft = function() return side and 0 or 500 end,
				GetRight = function() return side and 300 or 800 end,
				IsVisible = function() return c.small ~= "hidden" end })
			local row = c.small == "stance" and "stance" or "pet"
			if c.addon == "none" then
				Put(row == "pet" and "PetActionBar" or "StanceBar", box)
			else
				Put("AddonSmallBar", box)
				ns.rowStandIns[row] = { "AddonSmallBar" }
			end
		end
		local drop = tonumber(c.drop)
		local frames = { [Box(250 - drop, 280 - drop)] = true }
		if c.lowest == "plate" then
			frames[Box(180, 200, { GetPoint = function() return "BOTTOM", plate, "TOP", 0, 0 end })] = true
		end
		local ok, out = pcall(function()
			return ("floor=%s room=%s"):format(tostring(T.BarsTop()), tostring(T.Room(frames, -drop, 0)))
		end)
		for _, name in ipairs(set) do rawset(_G, name, nil) end
		for row, was in pairs(standWas) do ns.rowStandIns[row] = was end
		ns.rowStandIns.pet, ns.rowStandIns.stance = small.pet, small.stance
		if not ok then return "error: " .. tostring(out) end
		return out
	end,
	pins = {
		-- (An action bar addon's bars, at 100: the floor, wherever they come from.)
		{ "", "floor=100 room=150" },
		-- (No bars of any kind shown: the screen's bottom.)
		{ "gamebars=hidden addon=none", "floor=0 room=250" },
		-- (The game's own bars only, at 60.)
		{ "gamebars=shown addon=none", "floor=60 room=190" },
		-- (In a vehicle: its bar, at 130, over everything else.)
		{ "vehicle=on", "floor=130 room=120" },
		-- (A pet or stance bar up in the middle, at 145, over them all; hidden or aside: as without one.)
		{ "small=pet", "floor=145 room=105" },
		{ "small=stance", "floor=145 room=105" },
	},
})
