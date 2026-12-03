-- The faded plates' keeper (Effects.lua "Plate keeper") checking in turn out
-- of fights (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/platekeeperroll.lua < /dev/null
-- 2026-12-02 (run q2b27): in Stormwind it held 40 faded plates and read each
-- one's alpha every frame (0.058 ms a frame) while the game moved none in
-- 20 s. Now, out of a fight, ROLL plates a frame in turn; the game's own
-- setters of a plate's unit frame alpha (CompactUnitFrame.lua's
-- UpdateCenterStatusIcon, the frame setups) put ours back at once; in a
-- fight every plate every frame as before. Checks, 40 plates faded to 0:
-- out of a fight, one frame reads 8 plates and all 40 are read in 5 frames;
-- every plate the game set to 1 is back at 0 within 5 frames; the game's
-- range fade on one plate is undone at once, with no frame; in a fight one
-- frame puts all 40 back; a plate let go (no cinematicAlpha) leaves the
-- keeper; the keeper hides once it holds none. Says PASS or FAIL per check.
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	-- (As Blizzard's CompactUnitFrame.lua: its range fade sets the frame's alpha.)
	CompactUnitFrame_UpdateCenterStatusIcon = function(frame) frame:SetAlpha(0.5) end
	-- (The stand-in's hooksecurefunc runs no hook: this one does, for that
	-- function only, so the rest of the addon loads as in every other test.)
	local standIn = hooksecurefunc
	hooksecurefunc = function(a, b, ...)
		if a == "CompactUnitFrame_UpdateCenterStatusIcon" and type(b) == "function" then
			local game = _G[a]
			_G[a] = function(...) game(...) b(...) end
			return
		end
		return standIn(a, b, ...)
	end
	-- luacheck: pop
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local keeper = ns.platesKeeper
Check("the keeper is reachable", keeper ~= nil and keeper.ROLL == 8)
if not keeper then os.exit(1) end
local Tick = keeper:GetScript("OnUpdate")

-- 40 plates, each with a unit frame counting its alpha reads.
local plates, reads, readOrder = {}, 0, {}
for i = 1, 40 do
	local plate = wow.CreateFrame("Frame", nil, UIParent)
	local unitFrame = wow.CreateFrame("Frame", nil, plate)
	-- (The stand-in keeps no alpha: this one does, and counts its reads.)
	local alpha = 1
	unitFrame.SetAlpha = function(_, value) alpha = value end
	unitFrame.GetAlpha = function() reads = reads + 1 readOrder[#readOrder + 1] = i return alpha end
	plate.UnitFrame = unitFrame
	plates[i] = plate
	ns.SetPlateAlpha(plate, 0)
end
local function AllAt(alpha)
	local n = 0
	for _, plate in ipairs(plates) do
		if plate.UnitFrame:GetAlpha() == alpha then n = n + 1 end
	end
	return n
end
local realPace = ns.Pace
local fight = false
ns.Pace = function() return { fight = fight, quiet = not fight, wait = 0 } end

local before = AllAt(0)
reads = 0
readOrder = {}
Tick(keeper, 0.02)
Check("40 plates faded", before == 40, before)
Check("out of a fight: one frame reads 8 plates", reads == 8, reads .. " reads")
-- (In the order they faded, not the table's hash order: the replay bench's
-- same play twice read a different count, 2026-12-02.)
Check("out of a fight: the first frame reads plates 1 to 8, in the order they faded",
	table.concat(readOrder, ",") == "1,2,3,4,5,6,7,8", table.concat(readOrder, ","))
for _ = 1, 4 do Tick(keeper, 0.02) end
Check("out of a fight: all 40 read in 5 frames", reads == 40, reads .. " reads")

for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(1) end -- (the game resets them all)
for _ = 1, 5 do Tick(keeper, 0.02) end
Check("every plate the game set to 1 is back at 0 within 5 frames", AllAt(0) == 40, AllAt(0) .. " of 40")

CompactUnitFrame_UpdateCenterStatusIcon(plates[7].UnitFrame) -- luacheck: ignore 113
Check("the game's range fade on a plate is undone at once, no frame needed", plates[7].UnitFrame:GetAlpha() == 0,
	plates[7].UnitFrame:GetAlpha())

fight = true
for _, plate in ipairs(plates) do plate.UnitFrame:SetAlpha(1) end
Tick(keeper, 0.02)
Check("in a fight: one frame puts all 40 back", AllAt(0) == 40, AllAt(0) .. " of 40")
fight = false

plates[3].UnitFrame.cinematicAlpha = nil
plates[3].UnitFrame:SetAlpha(1)
for _ = 1, 6 do Tick(keeper, 0.02) end
Check("a plate let go is left as the game has it", plates[3].UnitFrame:GetAlpha() == 1)

for _, plate in ipairs(plates) do plate.UnitFrame.cinematicAlpha = nil end
for _ = 1, 6 do Tick(keeper, 0.02) end
Check("holding none, the keeper hides", not keeper:IsShown())

ns.Pace = realPace
print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
