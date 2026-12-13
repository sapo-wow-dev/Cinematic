-- The minimap's blank mask beside Leatrix Plus's square map (the audit kit's matrix,
-- Tools/offline/matrix.lua; bug B39, fix card Tools/audits/2026-12-13-leatrix-square-outline.md):
--   python -I Tools/offline/run.py Tools/offline/leatrixmask.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/leatrixmask.lua --base <ref>
-- UI/NodeSweep.lua's real ns.SetMinimapBlobsHidden blanks the map's mask while
-- it's faded full size (WoW Forever's blue quest outline shows otherwise).
-- Leatrix Plus puts its square mask back from a hook of its own on every
-- SetMaskTexture. addon: none, its hook made after ours (it loads after us), or before
-- (late: ours loaded on demand). after: what happened last; its own refresh is the
-- compass ring shown, or the next frame. Each cell: the mask that's on.
-- luacheck: push ignore 111 112 113 121 122 212
local F = dofile("Tools/style-lab/frames.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local client = arg and arg[1] or "forever"
local SQUARE = "Interface\\ChatFrame\\ChatFrameBackground"
local mask, writes, on = nil, 0, "none"
local Apply = {}
-- (Leatrix_Plus.lua 19811-19830: its guard is up while it writes its own.)
local function TheirHook(which)
	local applying = false
	Apply[which] = function()
		applying = true
		Minimap:SetMaskTexture(SQUARE)
		applying = false
	end
	hooksecurefunc(Minimap, "SetMaskTexture", function()
		if on == which and not applying then Apply[which]() end
	end)
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.SetMaskTexture = function(_, texture) mask, writes = texture, writes + 1 end
	-- (Real hooks on the map's mask, from the load on.)
	local plain = hooksecurefunc
	hooksecurefunc = function(target, method, fn)
		if method ~= "SetMaskTexture" then return plain(target, method, fn) end
		local old = target[method]
		rawset(target, method, function(...) old(...) fn(...) end)
	end
	TheirHook("before")
end)
TheirHook("after")
Matrix.Run({
	name = "leatrix-mask",
	fixed = { client = client },
	dims = {
		{ "addon", { "none", "after", "before" } },
		{ "last", { "hidden", "hidden-refreshed", "shown", "refreshed-shown", "hidden-twice" } },
	},
	cell = function(c)
		on = "none"
		ns.SetMinimapBlobsHidden(false)
		-- (The player's round map, then theirs squares it.)
		Minimap:SetMaskTexture("Textures\\MinimapMask")
		on = c.addon
		if on ~= "none" then Apply[on]() end
		writes = 0
		ns.SetMinimapBlobsHidden(true)
		if c.last:find("refreshed") and on ~= "none" then Apply[on]() end
		if c.last:find("shown") or c.last == "hidden-twice" then ns.SetMinimapBlobsHidden(false) end
		if c.last == "hidden-twice" then ns.SetMinimapBlobsHidden(true) end
		local name = tostring(mask):find("BlipBlank", 1, true) and "blank" or mask == SQUARE and "square" or "round"
		return name .. (writes > 12 and (" after %d writes"):format(writes) or "")
	end,
	pins = client == "retail" and {
		-- (Retail's mask is left alone.)
		{ "", "square" }, { "addon=none", "round" },
	} or {
		{ "", "blank" }, { "last=shown", "square" }, { "last=refreshed-shown", "square" },
		{ "addon=none last=shown", "round" }, { "addon=none last=refreshed-shown", "round" },
	},
})
-- luacheck: pop
