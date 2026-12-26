-- Our icons on a plate whose unit frame the game's pool swapped (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-26-plate-icon-pool.md):
--   python -I Tools/offline/run.py Tools/offline/plateiconpoolmatrix.lua [forever|retail] < /dev/null
-- On WoW Forever a plate's unit frame comes from a pool: gone with its unit,
-- handed to the next plate. An icon is kept by plate, so left on the frame it
-- was made on it drew over another plate's unit, and its own had none.
--   icon: the quest mark, class, role, target mark, Duel Vision's badge;
--   frame: same (the plate keeps it), swapped (the plate has another, its first
--     on a second plate), back (swapped, then its first again), none (no frame).
-- Outcome: whose frame the icon asked for is on, and its anchor's and border's.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local wow
local ns = dofile("Tools/offline/load.lua")(client)
wow = dofile("Tools/offline/wow.lua")
ns.Reachable = function(frame) return frame ~= nil end
-- luacheck: pop

-- A local function of the addon's, by its name and file, through what reaches it.
-- (Nearest first, functions' upvalues and tables' functions alike.)
local function Find(name, file)
	local seen, queue, at = { [ns] = true }, {}, 0
	local function Add(value)
		if (type(value) == "function" or type(value) == "table") and not seen[value] then
			seen[value] = true
			queue[#queue + 1] = value
		end
	end
	Add(ns.RefreshPlateQuestMark)
	Add(ns.DuelBadgeShown)
	for _, value in pairs(ns) do Add(value) end
	while at < #queue and at < 60000 do
		at = at + 1
		local value = queue[at]
		if type(value) == "table" then
			for _, inner in next, value do Add(inner) end
		else
			for i = 1, 250 do
				local n, v = debug.getupvalue(value, i)
				if not n then break end
				if n == name and type(v) == "function" and debug.getinfo(v, "S").source:find(file, 1, true) then return v end
				Add(v)
			end
		end
	end
end
local MAKERS = { quest = "QuestIcon", class = "ClassIcon", role = "RoleIcon", target = "TargetArrow", duel = "Overlay" }
local makers = {}
for icon, name in pairs(MAKERS) do makers[icon] = Find(name, icon == "duel" and "Effects.lua" or "PlateParts.lua") or false end

local function UnitFrame()
	local frame = wow.CreateFrame("Button")
	frame.healthBar = wow.CreateFrame("StatusBar", nil, frame)
	frame.HealthBarsContainer = frame.healthBar
	-- (Unset fields answer a stub on the stand-in's frames: said to be none.)
	frame.cinematicClassIcon = false
	return frame
end
local function Plate(frame)
	return { UnitFrame = frame, GetAlpha = function() return 1 end, IsVisible = function() return true end,
		IsShown = function() return true end, IsForbidden = function() return false end, _children = {}, _regions = {} }
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "plate-icon-pool",
	fixed = { client = client },
	dims = {
		{ "icon", { "quest", "class", "role", "target", "duel" } },
		{ "frame", { "same", "swapped", "back", "none" } },
	},
	cell = function(c)
		local Maker = makers[c.icon]
		if not Maker then return "maker not found" end
		local first, second = UnitFrame(), UnitFrame()
		local plate = Plate(first)
		local made = Maker(plate)
		if not made then return "not made" end
		-- Where the last anchor given goes: the stand-in keeps none, so watched.
		local anchor = "kept"
		local function Watch(method, at)
			local game = made[method]
			made[method] = function(self, ...)
				local to = select(at, ...)
				if to == first.healthBar then anchor = "first" elseif to == second.healthBar then anchor = "second" end
				return game(self, ...)
			end
		end
		Watch("SetPoint", 2)
		Watch("SetAllPoints", 1)
		if c.frame == "swapped" or c.frame == "back" then
			plate.UnitFrame = second
			made = Maker(plate)
		end
		if c.frame == "back" then
			plate.UnitFrame = first
			made = Maker(plate)
		elseif c.frame == "none" then
			plate.UnitFrame = nil
		end
		local got = Maker(plate)
		if not got then return "none" end
		if got ~= made then return "another icon" end
		local now = plate.UnitFrame
		local out = got:GetParent() == now and "own frame" or "another plate's frame"
		local bar = rawget(got, "bar")
		if bar and now and bar ~= now.healthBar then out = out .. ", another's bar" end
		if (c.icon == "target" or c.icon == "duel") and now
			and not (anchor == (now == first and "first" or "second") or (now == first and anchor == "kept")) then
			out = out .. ", another's bar"
		end
		if c.icon == "duel" and now and got.border:GetParent() ~= now.healthBar then
			out = out .. ", border on another"
		end
		if c.icon == "class" and now then
			local other = now == first and second or first
			if now.cinematicClassIcon ~= got or other.cinematicClassIcon == got then out = out .. ", Layout's on another" end
		end
		return out
	end,
	pins = {
		{ "", "own frame" },
		{ "frame=none", "none" },
	},
})
