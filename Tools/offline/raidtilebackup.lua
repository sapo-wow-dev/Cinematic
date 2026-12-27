-- A raid-style party member's frame coming back up from CineMode's fade ends
-- at the alpha the game (or an addon) last set, never at our last fade step
-- (B228, a player 2026-12-27: party frames at 25% through a fight). Offline:
--   python -I Tools/offline/run.py Tools/offline/raidtilebackup.lua [forever|retail] [old] < /dev/null
-- On the game a member's alpha once set from a secret reads secret from then
-- on, ours too (runs q911d, q797c): read=secret. The last step to 1 was
-- skipped then. "old": our own mark of the fade taken away before each step,
-- the code before the fix, which must FAIL.
local client = arg and arg[1] or "forever"
local old = arg and arg[2] == "old"
-- luacheck: push ignore 111 112 113 121 122 143 212
local secret = {}
local function Box(value)
	local box = {}
	secret[box] = value
	return box
end
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		local name = type(target) == "table" and target.GetName and target:GetName()
		if type(name) == "string" and name:find("^CompactPartyFrameMember") then
			local was = target[method]
			rawset(target, method, function(...) was(...) fn(...) end)
			return
		end
		return plain(target, method, fn)
	end
	local was = issecretvalue
	issecretvalue = function(v) return (type(v) == "table" and secret[v] ~= nil) or (was and was(v)) or false end
end)
-- luacheck: pop
ns.Print = function() end
local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
holder:Show()
local tiles, n = {}, 0
rawset(holder, "GetChildren", function() return unpack(tiles) end)

local function Tile(sticky)
	n = n + 1
	local tile = CreateFrame("Button", "CompactPartyFrameMember" .. n, holder)
	tile.unit, tile.displayedUnit = "party1", "party1"
	rawset(tile, "drawn", 1)
	rawset(tile, "SetAlpha", function(self, a)
		rawset(self, "box", secret[a] ~= nil)
		rawset(self, "drawn", secret[a] or a)
	end)
	rawset(tile, "SetAlphaFromBoolean", function(self, on, yes, no)
		if secret[on] ~= nil then on = secret[on] end
		rawset(self, "box", true)
		rawset(self, "drawn", on and yes or no)
	end)
	rawset(tile, "GetAlpha", function(self)
		local a = rawget(self, "drawn")
		return (sticky or rawget(self, "box")) and Box(a) or a
	end)
	tile:Show()
	tiles = { tile }
	return tile
end
for _, key in ipairs(ns.HANDLE_SWITCHES) do ns.db[key] = true end
ns.BumpSettings()

local WRITE = {
	none = function() end,
	one = function(tile) tile:SetAlpha(1) end,
	half = function(tile) tile:SetAlpha(0.5) end,
	secretone = function(tile) tile:SetAlpha(Box(1)) end,
	secrethalf = function(tile) tile:SetAlpha(Box(0.5)) end,
	near = function(tile) tile:SetAlphaFromBoolean(Box(true), 1, 0.55) end,
	far = function(tile) tile:SetAlphaFromBoolean(Box(false), 1, 0.55) end,
	-- (BetterBlizzFrames: the game's write, then its own over it.)
	both = function(tile) tile:SetAlpha(Box(0.5)) tile:SetAlphaFromBoolean(Box(false), 1, 0.55) end,
}
local LEFT = { none = 1, one = 1, half = 0.5, secretone = 1, secrethalf = 0.5, near = 1, far = 0.55, both = 0.55 }
local FADE = { instant = { 0, 0.025 }, short = { 0.1, 0.025 }, default = { 0.2, 1 / 60 }, long = { 1, 1 / 60 } }

dofile("Tools/offline/matrix.lua").Run({
	name = "raid-tile-back-up",
	fixed = { client = client },
	dims = {
		{ "read", { "plain", "secret" } },
		{ "write", { "none", "one", "half", "secretone", "secrethalf", "near", "far", "both" } },
		{ "when", { "up", "hidden", "partway" } },
		{ "time", { "instant", "short", "default", "long" } },
	},
	cell = function(c)
		local tile = Tile(c.read == "secret")
		ns.BuildManagedList()
		local entry
		for _, each in ipairs(ns.managed) do if each.frame == tile and not each.removed then entry = each end end
		if not entry then return "not taken" end
		local time, step = FADE[c.time][1], FADE[c.time][2]
		local function To(target)
			local steps = 0
			while entry.alpha ~= target and steps < 500 do
				steps = steps + 1
				if old then entry.ourFade = nil end
				ns.SetEntryAlpha(entry, ns.Approach(entry.alpha, target, step, time))
				if steps == 1 and c.when == "partway" and target == 1 and entry.alpha < 1 then WRITE[c.write](tile) end
			end
		end
		local early = c.when == "up" or (c.when == "partway" and c.time == "instant") -- (no step partway)
		if early then WRITE[c.write](tile) end
		To(0)
		local hidden = rawget(tile, "drawn")
		if c.when == "hidden" then WRITE[c.write](tile) end
		local held = rawget(tile, "drawn")
		To(1)
		local first = rawget(tile, "drawn")
		To(0)
		To(1) -- (a second time, nothing written since)
		return ("hidden=%.2f held=%.2f up=%.2f again=%.2f"):format(hidden, held, first, rawget(tile, "drawn"))
	end,
	expect = function(c)
		return ("hidden=0.00 held=0.00 up=%.2f again=%.2f"):format(LEFT[c.write], LEFT[c.write])
	end,
})
