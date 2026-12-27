-- The game writing a raid-style party or raid frame's alpha while Cinematic
-- has it hidden, dimmed or fully up (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-12-raid-tile-alpha-put-back.md):
--   python -I Tools/offline/run.py Tools/offline/raidtilewritematrix.lua [forever|retail] < /dev/null
-- A hidden member's frame flashed for a moment (a player, 2026-12-12; ledger
-- Tools/tests/party-hidden-flash.md, run qbe9b): the game set its alpha back
-- and ours waited for the next frames pass.
-- Dims: whose frame (a member, a pet), our fade (hidden 0, dimmed 0.5, up 1),
-- what's written (1, 0.5 out of range, the same two reading back secret),
-- the call (SetAlpha, SetAlphaFromBoolean). Each cell: the alpha drawn right
-- after the write (now=), once our next fade write to the same fade ran, as
-- the pass does (pass=), once fully up (up=), how many writes of ours the
-- write brought (ours=), and the alpha once let go while hidden (gone=).
-- Right: drawn at once as the pass would; up, left to the game, no write.
local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 143 212
local secret = {}
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		local name = type(target) == "table" and target.GetName and target:GetName()
		if type(name) == "string" and name:find("^CompactPartyFrameMember") then
			local old = target[method]
			rawset(target, method, function(...)
				old(...)
				fn(...)
			end)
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
local writes = 0
local n = 0
local tiles = {}
rawset(holder, "GetChildren", function() return unpack(tiles) end)

-- (Its alpha may be a secret: kept as the number drawn, read back as a box.)
local function Tile(unit)
	n = n + 1
	local tile = CreateFrame("Button", "CompactPartyFrameMember" .. n, holder)
	tile.unit, tile.displayedUnit = unit, unit
	rawset(tile, "_a", 1)
	rawset(tile, "SetAlpha", function(self, a)
		writes = writes + 1
		rawset(self, "_box", secret[a] and a or nil)
		rawset(self, "_a", secret[a] or a)
	end)
	rawset(tile, "SetAlphaFromBoolean", function(self, on, yes, no)
		writes = writes + 1
		local a = on and yes or no
		local box = {}
		secret[box] = a
		rawset(self, "_box", box)
		rawset(self, "_a", a)
	end)
	rawset(tile, "GetAlpha", function(self) return rawget(self, "_box") or rawget(self, "_a") end)
	tile:Show()
	tiles = { tile }
	return tile
end

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
ns.BumpSettings()

local FADE = { hidden = 0, dimmed = 0.5, up = 1 }
local VALUE = { one = 1, half = 0.5, secretone = 1, secrethalf = 0.5 }
local function Drawn(tile) return rawget(tile, "_a") end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "raid-tile-alpha-write",
	fixed = { client = client },
	dims = {
		{ "frame", { "member", "pet" } },
		{ "fade", { "hidden", "dimmed", "up" } },
		{ "write", { "one", "half", "secretone", "secrethalf" } },
		{ "call", { "alpha", "boolean" } },
	},
	cell = function(c)
		local tile = Tile(c.frame == "pet" and "partypet1" or "party1")
		ns.BuildManagedList()
		local entry = Managed(tile)
		if not entry then return "not taken" end
		local want = c.frame == "pet" and "raidpets" or "raidplayers"
		if entry.group ~= want then return "taken as " .. tostring(entry.group) end
		ns.SetEntryAlpha(entry, FADE[c.fade])
		writes = 0
		local value = VALUE[c.write]
		if c.call == "boolean" then
			-- (The game's answer to it always reads back secret here.)
			tile:SetAlphaFromBoolean(value == 1, 1, 0.5)
		elseif c.write:find("secret") then
			local box = {}
			secret[box] = value
			tile:SetAlpha(box)
		else
			tile:SetAlpha(value)
		end
		local now, ours = Drawn(tile), writes - 1
		ns.SetEntryAlpha(entry, FADE[c.fade])
		local pass = Drawn(tile)
		ns.SetEntryAlpha(entry, 1)
		local up = Drawn(tile)
		ns.SetEntryAlpha(entry, 0)
		ns.RemoveGroupFrames(want) -- (hidden as it's let go: back up, not hidden again)
		return ("now=%.2f pass=%.2f up=%.2f ours=%d gone=%.2f%s"):format(now, pass, up, ours, Drawn(tile),
			Managed(tile) and " STILL OURS" or "")
	end,
	expect = function(c)
		local fade, value = FADE[c.fade], VALUE[c.write]
		local plain = c.call == "alpha" and not c.write:find("secret")
		-- (A secret can't be faded relative to: taken as 1 while we fade it.)
		local base = plain and value or 1
		if fade == 1 then
			return ("now=%.2f pass=%.2f up=%.2f ours=0 gone=%.2f"):format(value, value, value, base)
		end
		-- (Up again: the member's own as last written, a secret 0.5 too, B228.)
		return ("now=%.2f pass=%.2f up=%.2f ours=1 gone=%.2f"):format(fade * base, fade * base, value, base)
	end,
})
