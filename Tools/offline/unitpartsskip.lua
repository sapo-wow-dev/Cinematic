-- Unit frame parts: a part the frame has no regions for is not asked (offline):
--   python -I Tools/offline/run.py Tools/offline/unitpartsskip.lua [forever|retail] < /dev/null
-- /perf 2026-12-17: a target change applied every unit frame's parts from
-- scratch, 1.1 to 3.1 ms: for each of ~100 parts its key, Style override, rule
-- and facts were worked out before the frame was asked whether it has the part
-- at all. Now a part with no paths on that frame is skipped (Art always: the
-- theme's ring and plate go by it). Checked on a player frame with its
-- portrait only: every row state (portrait row ticked or not, an absent part's
-- row ticked or not) leaves the portrait as the old way
-- (ns.perfOld.partsAll) leaves it; the old way's keys asked are many more; and
-- the one difference declared: an unticked row of a part the frame has no
-- regions for no longer keeps the 0.25 s facts watcher awake (FRAMES.dynamic).
-- PASS or FAIL.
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
ns.db.enabled = true
ns.db.handleFrames = true

local FRAMES
for i = 1, 20 do
	local name, value = debug.getupvalue(ns.HoldUnitParts, i)
	if not name then break end
	if name == "FRAMES" then FRAMES = value end
end
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if not FRAMES then Check(false, "FRAMES found") print("FAIL") return end

-- A part the player frame has no paths for.
local absent
for _, part in ipairs(ns.UNIT_PARTS) do
	if part ~= "Portrait" and part ~= "Art" then
		local has = false
		for _, entry in ipairs(FRAMES) do
			if entry[1] == "PlayerFrame" and entry[2][part] then has = true end
		end
		if not has then absent = part break end
	end
end
Check(absent ~= nil, "a part the player frame lacks was found: " .. tostring(absent))
local absentKey = "unitPartPlayer" .. tostring(absent)

local keys = 0
local askKey = FRAMES.Key
FRAMES.Key = function(...) keys = keys + 1 return askKey(...) end

local function Apply(old, portraitOn, absentOn)
	ns.perfOld = old and { partsAll = true } or nil
	ns.db.unitPartPlayerPortrait = portraitOn
	ns.db[absentKey] = absentOn
	keys = 0
	ns.ApplyUnitFrameParts()
	local shown = not (ns.unitPartsHidden[portrait] or portrait._alpha < 0.5)
	local out = { shown = shown, dynamic = FRAMES.dynamic, keys = keys }
	ns.perfOld = nil
	ns.db.unitPartPlayerPortrait, ns.db[absentKey] = true, true
	ns.ApplyUnitFrameParts()
	return out
end

for _, portraitOn in ipairs({ true, false }) do
	for _, absentOn in ipairs({ true, false }) do
		local old = Apply(true, portraitOn, absentOn)
		local new = Apply(false, portraitOn, absentOn)
		local name = ("portrait row %s, absent part's row %s"):format(portraitOn and "ticked" or "off", absentOn and "ticked" or "off")
		Check(new.shown == old.shown, name .. ": the portrait " .. (new.shown and "shown" or "hidden") .. " as the old way's")
		Check(new.keys < old.keys, name .. (": keys asked %d, old %d"):format(new.keys, old.keys))
		-- (The declared difference: only an absent part's unticked row woke the watcher.)
		if portraitOn and not absentOn then
			Check(old.dynamic == true and new.dynamic == false, name .. ": the facts watcher no longer woken for a part the frame lacks")
		else
			Check(new.dynamic == old.dynamic, name .. ": the facts watcher as the old way's")
		end
	end
end

print(failed == 0 and "ALL PASS" or (failed .. " FAIL"))
