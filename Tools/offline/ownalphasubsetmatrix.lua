-- Which own-alpha frames the every-frame check looks at (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-23-every-frame-own-alpha-subset.md):
--   python -I Tools/offline/run.py Tools/offline/ownalphasubsetmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/ownalphasubsetmatrix.lua --base <ref>
-- With EllesmereUI the sync (ns.SyncOwnAlphas) ran every frame over every frame we
-- follow the alpha of: 85 of them, 42 hooked, 43 not (ownsync run q354a, 2026-12-23),
-- chat and other addons' included, none of them its doing. Now the every-frame check
-- walks the frames EllesmereUI is known to set the alpha of (the game's four named in
-- Support/EllesmereUI.lua and its cooldown viewers); the rest are followed by their
-- hooks and by the frames pass at its pace, as without the addon. Its own callbacks
-- (visibility updater, edge) and FlareUI (which wants them all) still walk every one.
-- Each cell: a frame of a kind, a change to its alpha made behind the hooks' back
-- (a field set to 0.5, as a write that skips them), who syncs it (the every-frame
-- check, an addon callback) and which addon wants the every-frame check (EllesmereUI
-- alone, EllesmereUI and FlareUI, none: the old way). The outcome: whether our
-- record of its alpha followed it at that sync, and after the frames pass.
local client = arg and arg[1] or "forever"
local now = 100

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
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

Matrix.Run({
	name = "ownalpha-subset",
	fixed = { client = client },
	dims = {
		{ "kind", { "listed", "cooldowns", "other", "hooked" } },
		{ "caller", { "frame", "callback" } },
		{ "addon", { "eui", "eui+flare", "none" } },
	},
	cell = function(c)
		count = count + 1
		-- (listed: one of the four game frames EllesmereUI sets the alpha of, by name.)
		local names = { listed = "BagsBar", cooldowns = "OwnAlphaSubsetTile" .. count }
		local name = names[c.kind] or ("OwnAlphaSubsetTile" .. count)
		-- (The listed one has a fixed name: made once, found again by the next cells.)
		local tile = c.kind == "listed" and rawget(_G, name)
		if not tile then
			tile = CreateFrame("Frame", name, UIParent)
			rawset(tile, "_matrixTile", true)
			tile.SetAlpha = function(self, alpha) self._alpha = alpha end
			tile.GetAlpha = function(self) return self._alpha end
		end
		tile._alpha = 1
		local group = c.kind == "cooldowns" and "cooldowns" or "bars"
		ns.FadeWithRow("party", group, { name }, true, c.kind == "hooked")
		pcall(ns.BuildManagedList)
		local entry
		for _, each in ipairs(ns.managed) do
			if each.frame == tile then entry = each end
		end
		if not entry then return "no entry" end
		if not entry.ownAlpha then return "not its own" end
		entry.baseAlpha, entry.applied = 1, 1
		-- (Who wants the every-frame check.)
		ns.syncEveryFrame = c.addon ~= "none"
		ns.syncFilter = c.addon ~= "none" and ns.EllesmereEveryFrame or nil
		ns.syncAllFrames = c.addon == "eui+flare" or nil
		now = now + 1
		tile._alpha = 0.5 -- (behind the hooks' back)
		if c.caller == "frame" then ns.syncFromFrame = true end
		ns.SyncOwnAlphas()
		ns.syncFromFrame = nil
		local at = math.abs((entry.baseAlpha or 1) - 0.5) < 0.01
		-- (The frames pass, as in game: every own-alpha frame, at its pace.)
		pcall(ns.UpdateFrames, false, 0.3)
		local after = math.abs((entry.baseAlpha or 1) - 0.5) < 0.01
		ns.syncEveryFrame, ns.syncFilter, ns.syncAllFrames = nil, nil, nil
		return ("sync=%s pass=%s"):format(at and "followed" or "missed", after and "followed" or "missed")
	end,
	pins = {
		-- (Every frame is followed at the frames pass, whoever wants the every-frame check.)
		{ "", "sync=followed pass=followed" },
		-- (EllesmereUI alone, the every-frame check: a frame that is not one of its own (hooked or
		-- not, chat, another addon's) waits for its hooks or the frames pass, as without the addon.
		-- Its callbacks, FlareUI's wish for all of them, and no addon, follow it at the sync.)
		{ "kind=other caller=frame addon=eui", "sync=missed pass=followed" },
		{ "kind=hooked caller=frame addon=eui", "sync=missed pass=followed" },
	},
})
