-- A party or raid tile's part that ignores its frame's alpha, faded with the
-- tile by Frames.lua's FadeLooseParts, while another addon detaches it and
-- sets its alpha (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-loose-parts-late-detach.md):
--   python -I Tools/offline/run.py Tools/offline/looseparttilematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/looseparttilematrix.lua forever --base <ref>
-- The grey box (two players, 2026-12-11; ledger
-- Tools/tests/party-background-bbf.md): BetterBlizzFrames' solid party
-- background (KeepRangeBackgroundSolid) is detached and set to 1 at each
-- range update. Our list was made once, at the tile's first fade: one
-- detached after it never joined, and one in it set back to 1 stayed at 1.
-- Dims: when the part is detached (before the tile fades, after, never),
-- what the addon then writes while it's faded (nothing, 1, 0.5), and the
-- tile's fade (hidden 0, dimmed 0.5). Each cell: the part's own alpha while
-- the tile is faded (hidden=) and once it's back up (back=). Right: a
-- detached part drawn at the tile's fade times its own alpha (the last one
-- the addon set), and back at that own alpha; a part never detached left
-- alone (its frame's alpha hides it).

local client = arg and arg[1] or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	-- (Real hooks on the test's parts: hooksecurefunc on a table whose method
	-- was set by rawset.)
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_looseHook") then
			local old = target[method]
			rawset(target, method, function(...)
				old(...)
				fn(...)
			end)
			return
		end
		return plain(target, method, fn)
	end
end)
-- luacheck: pop

ns.Print = function() end
ns.db.handleFrames = true
pcall(ns.SyncSwitches)

local function Managed(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame and not entry.removed then return entry end
	end
	return nil
end

local n = 0
-- A raid tile with one part (a party member's background).
local function Tile()
	n = n + 1
	local tile = CreateFrame("Button", "LooseTileMatrix" .. n, UIParent)
	rawset(tile, "_a", 1)
	rawset(tile, "SetAlpha", function(self, a) rawset(self, "_a", a) end)
	rawset(tile, "GetAlpha", function(self) return rawget(self, "_a") end)
	rawset(tile, "GetEffectiveAlpha", function(self) return rawget(self, "_a") end)
	local part = CreateFrame("Frame", nil, tile)
	rawset(part, "_looseHook", true)
	rawset(part, "_a", 1)
	rawset(part, "_ignore", false)
	rawset(part, "SetAlpha", function(self, a) rawset(self, "_a", a) end)
	rawset(part, "GetAlpha", function(self) return rawget(self, "_a") end)
	rawset(part, "IsIgnoringParentAlpha", function(self) return rawget(self, "_ignore") end)
	rawset(part, "SetIgnoreParentAlpha", function(self, on)
		rawset(self, "_ignore", on and true or false)
		-- (The game's shared SetIgnoreParentAlpha, hooked by FadeDetached.lua.)
		if ns.OnIgnoreParentAlpha then ns.OnIgnoreParentAlpha(self, on) end
	end)
	-- (Its parts list: the stand-in's GetRegions doesn't know rawset children.)
	rawset(tile, "GetRegions", function() return part end)
	rawset(tile, "GetChildren", function() end)
	ns.AddFoundFrame(tile, "raidplayers", false, false)
	return tile, part
end

local FADE = { hide = 0, dim = 0.5 }
local WRITE = { one = 1, half = 0.5 }

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "loose-part-late-detach",
	fixed = { client = client },
	dims = {
		{ "detach", { "before", "after", "never" } },
		{ "write", { "none", "one", "half" } },
		{ "fade", { "hide", "dim" } },
	},
	cell = function(c)
		local tile, part = Tile()
		local entry = Managed(tile)
		if not entry then return "not taken as a raid tile" end
		-- (BetterBlizzFrames' KeepRangeBackgroundSolid: detach, then 1.)
		if c.detach == "before" then
			part:SetIgnoreParentAlpha(true)
			part:SetAlpha(1)
		end
		ns.SetEntryAlpha(entry, FADE[c.fade])
		if c.detach == "after" then
			part:SetIgnoreParentAlpha(true)
			part:SetAlpha(1)
		end
		if WRITE[c.write] then part:SetAlpha(WRITE[c.write]) end
		local hidden = rawget(part, "_a")
		ns.SetEntryAlpha(entry, 1)
		return ("hidden=%.2f back=%.2f"):format(hidden, rawget(part, "_a"))
	end,
	pins = {
		-- (Detached, its own alpha 1: the tile's fade.)
		{ "fade=hide", "hidden=0.00 back=1.00" },
		{ "fade=dim", "hidden=0.50 back=1.00" },
		-- (It set its own to 0.5 while faded: the fade on top, back at 0.5.)
		{ "write=half fade=hide", "hidden=0.00 back=0.50" },
		{ "write=half fade=dim", "hidden=0.25 back=0.50" },
		-- (Never detached: left alone, its frame's alpha hides it.)
		{ "detach=never", "hidden=1.00 back=1.00" },
		{ "detach=never write=half", "hidden=0.50 back=0.50" },
	},
})
