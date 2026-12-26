-- Tooltip Style on a tooltip the game has locked (the audit kit's matrix; card Tools/audits/2026-12-26-tooltip-locked.md):
--   python -I Tools/audit.py diff "Tools/offline/tooltiplockedmatrix.lua forever" "Tools/offline/tooltiplockedmatrix.lua retail" --base <ref>
-- lock: none, forbidden, or its lock's answer secret. Page on, off (never dressed), or off after it was dressed.
-- names: a unit's name in its color, or the game's. A locked one errors on every call but IsForbidden, as the game's does.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local db = ns.db
local SECRET = {}
issecretvalue = function(v) return v == SECRET end
local function Up(fn, wanted)
	for i = 1, 120 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value, i end
	end
end
local Apply = Up(ns.RefreshTooltipStyle, "Apply")
local Hook = Up(ns.RefreshTooltipStyle, "Hook")
local ColorName = Up(Hook, "ColorName")
local dressed = 0
do
	local _, at = Up(Apply, "Dress")
	debug.setupvalue(Apply, at, function() dressed = dressed + 1 end)
end
ns.TooltipUnitToken = function() return "target" end
UnitIsPlayer = function() return true end
UnitClass = function() return "Mage", "MAGE", 8 end
RAID_CLASS_COLORS = RAID_CLASS_COLORS or { MAGE = { r = 0.2, g = 0.8, b = 0.9 } }
dofile("Tools/offline/matrix.lua").Run({
	name = "tooltip-locked",
	fixed = { client = client },
	dims = { { "lock", { "none", "forbidden", "secret" } }, { "page", { "on", "off", "onThenOff" } }, { "names", { "class", "game" } } },
	cell = function(c)
		local colored, locked = 0, false
		local tip = wow.CreateFrame("Frame", nil, UIParent)
		local slice = wow.CreateFrame("Frame", nil, tip)
		_G.LockTipTextLeft1 = { SetTextColor = function() colored = colored + 1 end }
		local proxy = setmetatable({}, { __index = function(_, key)
			if key == "IsForbidden" then
				return function() if locked then return c.lock == "secret" and SECRET or true end return false end
			end
			if locked then error("Attempt to access forbidden object from code tainted by an AddOn", 0) end
			if key == "NineSlice" then return slice end
			if key == "GetName" then return function() return "LockTip" end end
			local value = tip[key]
			return type(value) == "function" and function(_, ...) return value(tip, ...) end or value
		end })
		db.mouseover, db.styleGeneral, db.tooltipStyle, db.tooltipBack, db.tooltipNames = true, true, c.page ~= "off", "custom", c.names
		ns.BumpSettings()
		if c.page == "onThenOff" then
			Apply(proxy)
			db.tooltipStyle = false
			ns.BumpSettings()
		end
		dressed, locked, colored = 0, c.lock ~= "none", 0
		local ok = pcall(function() Apply(proxy) ColorName(proxy) end)
		return ok and ("dressed=%d name=%d"):format(dressed, colored) or "error"
	end,
	pins = {
		{ "", "dressed=0 name=0" },
		{ "lock=none page=on names=class", "dressed=1 name=1" },
		{ "lock=none page=on names=game", "dressed=1 name=0" },
		{ "lock=none page=onThenOff", "dressed=1 name=0" },
	},
})
