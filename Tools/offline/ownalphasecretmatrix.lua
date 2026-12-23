-- The own-alpha sync on a frame whose alpha reads secret (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card Tools/audits/2026-12-23-own-alpha-secret-poll.md):
--   python -I Tools/offline/run.py Tools/offline/ownalphasecretmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ownalphasecretmatrix.lua --base <ref>
-- With EllesmereUI the every-frame sync (ns.SyncOwnAlphas) reads each own-alpha
-- frame's alpha. The game's party frames dim out of range with a secret alpha
-- that reads secret on every pass, so every pass counted as a change and put
-- ours back: 3 frames, 3 writes and FadeLooseParts a frame (ownsync run q7a6e,
-- 2026-12-23). A hooked frame's own writes are followed at once by its hooks:
-- the sync is only the backstop, so it comes back to a frame whose alpha reads
-- secret at the tick's pace, not every frame.
-- Each cell: a tile (an addon's, in the party group: the game's own sit in
-- raidplayers, found by the raid scan, which the stand-in has no frames for;
-- the only difference there, a frame fully up, is not touched by the fix), its alpha read as the game gives it (secret, or a number),
-- hooked or not, faded or up, and the game writing its own alpha or not
-- (a boolean paint when secret, SetAlpha(0.4) otherwise) at the third of five
-- syncs, a frame (1/60 s) apart, or slow (0.3 s apart, past the tick). The outcome: how many times WE wrote its
-- alpha, and what it draws at the end.
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local now = 100

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	issecretvalue = function(value) return value == SECRET end
	-- (Real hooks only on the test tiles.)
	hooksecurefunc = function(target, method, fn)
		if type(target) == "table" and rawget(target, "_matrixTile") then
			local old = target[method]
			target[method] = function(...)
				old(...)
				fn(...)
			end
		end
	end
end)
-- luacheck: pop
ns.db.handleFrames = true
ns.MarkChatHolders = function() end

local Matrix = dofile("Tools/offline/matrix.lua")
local count = 0

local function Shown(value)
	return type(value) == "number" and ("%.2f"):format(value) or tostring(value)
end

Matrix.Run({
	name = "ownalpha-secret",
	fixed = { client = client },
	dims = {
		{ "read", { "secret", "plain" } },
		{ "hook", { "on", "off" } },
		{ "fade", { "faded", "up" } },
		{ "gap", { "frame", "slow" } },
		{ "game", { "none", "writes" } },
	},
	cell = function(c)
		count = count + 1
		local name = "OwnAlphaMatrixTile" .. count
		local entry, ours
		local tile = CreateFrame("Button", name, UIParent)
		rawset(tile, "_matrixTile", true)
		tile._alpha, tile._drawn = 1, 1
		tile.SetAlpha = function(self, alpha)
			self._drawn = alpha
			self._alpha = c.read == "secret" and SECRET or alpha
			if entry and entry.settingAlpha then ours = ours + 1 end
		end
		tile.GetAlpha = function(self) return self._alpha end
		tile.SetAlphaFromBoolean = function(self, on, yes, no)
			self._alpha, self._drawn = SECRET, on and yes or no
		end
		ns.FadeWithRow("party", "party", { name }, true, c.hook == "on")
		pcall(ns.BuildManagedList)
		for _, each in ipairs(ns.managed) do
			if each.frame == tile then entry = each end
		end
		if not entry then return "no entry" end
		if not entry.ownAlpha then return "not its own" end
		ours = 0
		if c.fade == "faded" then ns.SetEntryAlpha(entry, 0) end
		ours = 0
		for i = 1, 5 do
			now = now + (c.gap == "slow" and 0.3 or 1 / 60)
			if c.game == "writes" and i == 3 then
				if c.read == "secret" then tile:SetAlphaFromBoolean(false, 1, 0.4) else tile:SetAlpha(0.4) end
			end
			ns.SyncOwnAlphas()
		end
		return ("ours=%d drawn=%s"):format(ours, Shown(tile._drawn))
	end,
	pins = {
		-- (A number alpha: only the game's own write is followed, once, ours never repeated.)
		{ "read=plain fade=faded game=none", "ours=0 drawn=0.00" },
		{ "read=plain fade=faded game=writes", "ours=1 drawn=0.00" },
		{ "read=plain fade=up game=none", "ours=0 drawn=1.00" },
		{ "read=plain fade=up game=writes", "ours=1 drawn=0.40" },
		-- (A secret alpha, fully up: left as the game set it when its hooks saw the write; unhooked, the
		-- poll writes ours over the game's paint.)
		{ "read=secret fade=up game=none", "ours=0 drawn=1.00" },
		{ "read=secret hook=on fade=up game=writes", "ours=0 drawn=0.40" },
		{ "read=secret hook=off fade=up game=writes", "ours=3 drawn=1.00" },
		-- (A secret alpha, faded, not hooked: the poll is the only follower, every pass.)
		{ "read=secret hook=off fade=faded", "ours=5 drawn=0.00" },
		-- (Hooked and faded, passes past the tick (0.3 s apart): every pass as before.)
		{ "read=secret hook=on fade=faded gap=slow game=none", "ours=5 drawn=0.00" },
		{ "read=secret hook=on fade=faded gap=slow game=writes", "ours=6 drawn=0.00" },
		-- (Hooked and faded, a frame apart: the hooks follow the game's writes at once, so the poll
		-- comes back at the tick's pace: one write, not one a frame. The fix, run q7a6e.)
		{ "read=secret hook=on fade=faded gap=frame game=none", "ours=1 drawn=0.00" },
		{ "read=secret hook=on fade=faded gap=frame game=writes", "ours=2 drawn=0.00" },
	},
})
