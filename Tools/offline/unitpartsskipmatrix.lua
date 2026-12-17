-- Unit frame parts: a part the frame has no regions for (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-unit-parts-skip-absent.md):
--   python -I Tools/offline/run.py Tools/offline/unitpartsskipmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/unitpartsskipmatrix.lua forever --base <ref>
-- A player frame with its portrait only. The HUD page's switch for unit frames
-- on or off, the addon on or off, the portrait's own Standard Frames row
-- ticked or not, and the row of a part the frame has no regions for (any part
-- but the portrait and the art) ticked or not; then every unit frame's parts
-- applied. Each cell: the portrait "shown" or "hidden", and whether the unit
-- parts' facts watcher is "awake" (FRAMES.dynamic: a row that is more than
-- Always on a part that is there: it applies again as facts change) or "asleep".
local client = arg and arg[1] or "forever"
local portrait
local function Install(wow)
	local frame = wow.CreateFrame("Frame", "PlayerFrame", UIParent)
	local container = wow.CreateFrame("Frame", nil, frame)
	rawset(frame, "PlayerFrameContainer", container)
	portrait = frame:CreateTexture()
	portrait._alpha = 1
	rawset(portrait, "SetAlpha", function(self, alpha) self._alpha = alpha end)
	rawset(portrait, "GetAlpha", function(self) return self._alpha end)
	rawset(container, "PlayerPortrait", portrait)
	rawset(_G, "PlayerPortrait", portrait)
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

local FRAMES
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.HoldUnitParts, i)
	if not name then break end
	if name == "FRAMES" then FRAMES = value end
end
-- A part the player frame has no paths for.
local absentKey
for _, part in ipairs(ns.UNIT_PARTS) do
	if part ~= "Portrait" and part ~= "Art" and not absentKey then
		local has = false
		for _, entry in ipairs(FRAMES or {}) do
			if entry[1] == "PlayerFrame" and entry[2][part] then has = true end
		end
		if not has then absentKey = "unitPartPlayer" .. part end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "unitparts-skip-absent",
	fixed = { client = client },
	dims = {
		{ "page", { "on", "off" } },
		{ "addon", { "on", "off" } },
		{ "portrait", { "on", "off" } },
		{ "absent", { "on", "off" } },
	},
	cell = function(c)
		if not FRAMES or not absentKey then return "no FRAMES" end
		ns.db.handleFrames = c.page == "on"
		ns.db.enabled = c.addon == "on"
		ns.db.unitPartPlayerPortrait = c.portrait == "on"
		ns.db[absentKey] = c.absent == "on"
		portrait._alpha = 1
		ns.ApplyUnitFrameParts()
		local shown = not (ns.unitPartsHidden[portrait] or portrait._alpha < 0.5)
		local out = (shown and "shown" or "hidden") .. " " .. (FRAMES.dynamic and "awake" or "asleep")
		ns.db.handleFrames, ns.db.enabled = true, true
		ns.db.unitPartPlayerPortrait, ns.db[absentKey] = true, true
		ns.ApplyUnitFrameParts()
		return out
	end,
	pins = {
		-- (Nothing asks a row: shown, the watcher asleep.)
		{ "", "shown asleep" },
		-- (The portrait's row unticked, page and addon on: hidden, and its rule
		-- keeps the watcher awake: facts change, it applies again.)
		{ "page=on addon=on portrait=off", "hidden awake" },
		-- (The row of a part the frame doesn't have changes nothing the player
		-- sees, and has nothing to apply again: the watcher stays asleep.)
	},
})
