-- Turning, Sway, Mouse and Wheel after an update, every state (the audit kit's
-- matrix, Tools/offline/matrix.lua): they moved off the Shoulder Cam page onto a
-- Controls page, and now run with the Shoulder Cam on or off (2026-12-22).
--   python -I Tools/offline/run.py Tools/offline/controlsmatrix.lua [forever|retail] < /dev/null
-- Each cell: the saved settings a player brings (a new install or not, the Shoulder
-- Cam on, off or never saved, one of the four tab switches saved on or never saved,
-- the Shoulder Cam page's open tab saved or not), loaded and logged in. Outcome: the
-- four tab switches (unset reads its default) and the open tabs, in the settings and a
-- saved profile copy. Right: a profile with the Shoulder Cam off keeps all four off
-- (they were off with it: no update turns one on); one with it on is left alone; the
-- open tab follows the move (one of the four goes to the Controls page's own, the ones
-- after them four back).

local client = arg and arg[1] or "forever"
local SHOULDER = { turning = "tabOn:Shoulder Cam/page:turning", sway = "tabOn:Shoulder Cam/page:headsway",
	mouse = "tabOn:Shoulder Cam/page:mouselook", wheel = "tabOn:Shoulder Cam/page:wheelzoom" }
local DEFAULT = { turning = true, sway = false, mouse = true, wheel = false }
local ORDER = { "turning", "sway", "mouse", "wheel" }
local OLD, NEW = "Shoulder Cam/page", "Controls/page"

local function Store(c)
	local store = { sectionsOpen = {} }
	if c.cam ~= "unset" then store.shoulderCam = c.cam == "on" end
	if c.wheel == "on" then store[SHOULDER.wheel] = true end
	if c.turning == "on" then store[SHOULDER.turning] = true end
	if c.tab ~= "unset" then store.sectionsOpen[OLD] = tonumber(c.tab) end
	return store
end

local function Read(store)
	local parts = {}
	for _, name in ipairs(ORDER) do
		local value = store[SHOULDER[name]]
		if value == nil then value = DEFAULT[name] end -- (unset reads its default)
		parts[#parts + 1] = name .. "=" .. (value and "on" or "off")
	end
	local open = type(store.sectionsOpen) == "table" and store.sectionsOpen or {}
	parts[#parts + 1] = "shoulderTab=" .. tostring(open[OLD] or "unset")
	parts[#parts + 1] = "controlsTab=" .. tostring(open[NEW] or "unset")
	return table.concat(parts, " ")
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "controls-move",
	fixed = { client = client },
	dims = {
		{ "install", { "old", "new" } },
		{ "cam", { "on", "off", "unset" } },
		{ "wheel", { "unset", "on" } },
		{ "turning", { "unset", "on" } },
		{ "tab", { "unset", "1", "2", "5", "6", "8" } },
	},
	cell = function(c)
		local copy = Store(c)
		local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
			-- luacheck: push ignore 111
			CinematicDB = nil -- (one Lua for every cell: the last cell's settings gone)
			if c.install == "old" then
				CinematicDB = Store(c)
				CinematicDB.shoulderTurningTabV1 = true -- (their update to the Turning tab long done)
				CinematicDB.profiles = { Mine = { settings = copy } }
			end
			-- luacheck: pop
		end)
		local db = ns.db
		if c.install == "new" then return Read(db) end
		return Read(db) .. "; copy " .. Read(copy)
	end,
	-- (The rule as code: the outcome each cell must give.)
	expect = function(c)
		local old = c.install == "old"
		local off = old and c.cam ~= "on" -- (the Shoulder Cam off, or never saved: its default, off)
		local function Four()
			if off then return "turning=off sway=off mouse=off wheel=off" end
			return ("turning=on sway=off mouse=on wheel=%s"):format(old and c.wheel == "on" and "on" or "off")
		end
		local shoulder, controls = "unset", "unset"
		local t = old and tonumber(c.tab)
		if t then
			if t == 1 then shoulder = 1
			elseif t <= 5 then shoulder, controls = 1, t - 1
			else shoulder = t - 4 end
		end
		local text = ("%s shoulderTab=%s controlsTab=%s"):format(Four(), shoulder, controls)
		return old and (text .. "; copy " .. text) or text
	end,
})
