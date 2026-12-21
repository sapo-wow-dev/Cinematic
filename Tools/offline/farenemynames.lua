-- Far enemy names (B112): with your game on All NPC Names, CineMode holding
-- that off turns the hostile setting on in its place, so enemies past plate
-- range keep a name; and a name alone isn't hidden by the game's distance
-- dim, only by its wall dim (Plates/PlateParts.lua's far watch).
--   python -I Tools/offline/run.py Tools/offline/farenemynames.lua [forever|retail] < /dev/null

-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local cvars, frames, now = { nameplateOccludedAlphaMult = "0.4" }, {}, 1000

local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	local gameGet = GetCVar
	C_CVar = C_CVar or {}
	C_CVar.GetCVar = function(name)
		if cvars[name] ~= nil then return cvars[name] end
		return gameGet(name)
	end
	C_CVar.SetCVar = function(name, value) cvars[name] = tostring(value) end
	GetCVar = C_CVar.GetCVar
	SetCVar = function(name, value) return C_CVar.SetCVar(name, value) end
	GetTime = function() return now end
	local make = CreateFrame
	CreateFrame = function(...)
		local frame = make(...)
		frames[#frames + 1] = frame
		return frame
	end
end)
-- luacheck: pop
local failed = 0
local function Check(label, ok, got)
	print((ok and "ok   " or "FAIL ") .. label .. (ok and "" or ("  (got " .. tostring(got) .. ")")))
	if not ok then failed = failed + 1 end
end

-- The names held, by rows: your game's two NPC settings before, then after.
-- (Rows by their ticks alone, no plates: the name sets only.)
ns.db.followEnemyNames, ns.db.followFriendlyNames, ns.db.followFriendlyNPCNames = false, false, false
ns.db.handlePlates, ns.db.handleNames, ns.db.enabled = false, true, true
ns.db.frameRules = {}
local ROWS = { "HostileNPCs", "NeutralNPCs", "FriendlyNPCs" }
local function Run(cine, ticks, npc, hostile)
	ns.UpdateCVars(false)
	for _, row in ipairs(ROWS) do
		ns.db["nameAlways" .. row], ns.db["nameCombat" .. row], ns.db["nameGroup" .. row] = false, false, false
	end
	for _, row in ipairs(ticks) do ns.db["nameAlways" .. row] = true end
	ns.db.nameAlwaysAllNames = true
	cvars.UnitNameNPC, cvars.UnitNameHostleNPC = npc, hostile
	ns.db.savedCVars = {}
	if ns.BumpSettings then ns.BumpSettings() end
	now = now + 10
	ns.UpdateCVars(cine)
	return cvars.UnitNameNPC .. " " .. cvars.UnitNameHostleNPC
end
local function Back()
	now = now + 10
	ns.UpdateCVars(false)
	return cvars.UnitNameNPC .. " " .. cvars.UnitNameHostleNPC
end

local two = { "HostileNPCs", "NeutralNPCs" }
local got = Run(true, two, "1", "0")
Check("1 All NPC Names, hostile and neutral kept: enemies on in its place", got == "0 1", got)
got = Back()
Check("2 CineMode off: both yours again", got == "1 0", got)
got = Run(true, { "NeutralNPCs" }, "1", "0")
Check("3 hostile row unticked: no enemy names", got == "0 0", got)
Back()
got = Run(true, { "HostileNPCs", "NeutralNPCs", "FriendlyNPCs" }, "1", "0")
Check("4 all three kept: All NPC Names left alone", got == "1 0", got)
got = Run(true, two, "0", "0")
Check("5 your game shows no NPC names: none turned on", got == "0 0", got)
got = Run(true, two, "0", "1")
Check("6 your game on hostile names: left on", got == "0 1", got)
Back()
-- (The row unticked while held: the hostile setting goes off with it, then back.)
Run(true, two, "1", "0")
ns.db.nameAlwaysHostileNPCs = false
if ns.BumpSettings then ns.BumpSettings() end
now = now + 10
ns.UpdateCVars(true)
got = cvars.UnitNameNPC .. " " .. cvars.UnitNameHostleNPC
Check("7 hostile row unticked while held: off", got == "0 0", got)
got = Back()
Check("8 and yours after", got == "1 0", got)

-- The far watch: a name alone, its plate at an alpha, within 28 yards or not.
_G.CheckInteractDistance = function() return true end -- luacheck: ignore
ns.db.nameServiceFarDim = 0
local function Shown(alpha)
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	plate.UnitFrame.unit, plate.namePlateUnitToken = "nameplate1", "nameplate1"
	plate.GetAlpha = function() return 1 end
	-- (Its watch: the one SetPlateBody shows, of all the update loops.)
	for _, frame in ipairs(frames) do
		if frame:GetScript("OnUpdate") then frame:Hide() end
	end
	ns.SetPlateBody(plate, 0, 1, nil, nil, 0)
	local watch = {}
	for _, frame in ipairs(frames) do
		if frame:IsShown() and frame:GetScript("OnUpdate") then watch[#watch + 1] = frame end
	end
	if #watch == 0 then return -1 end
	for step = 1, 30 do
		-- (Clear for its first second, then dimmed: as walking up to it.)
		if step == 10 then plate.GetAlpha = function() return alpha end end
		now = now + 0.3
		for _, frame in ipairs(watch) do assert(pcall(frame:GetScript("OnUpdate"), frame, 0.3)) end
	end
	local shown = ns.PlateSightOf(plate)
	ns.SetPlateBody(plate, 1, 0)
	return shown
end
-- (Readings from the game, run qc2c0: the fade settings, a plate's alpha, and
-- whether its name shows.)
local DEFAULT = { nameplateMinAlpha = "0.6", nameplateMaxAlpha = "1", nameplateNotSelectedAlpha = "-1",
	nameplateSelectedAlpha = "1", nameplateOccludedAlphaMult = "0.4" }
for i, row in ipairs({
	{ {}, 1.00, 1, "full alpha" }, { {}, 0.60, 1, "distance fade at 0.6" }, { {}, 0.40, 0, "behind a wall" },
	{ {}, 0.15, 0, "behind a wall, fainter" },
	{ { nameplateMinAlpha = "1" }, 1.00, 1, "min 1, in view" },
	{ { nameplateMinAlpha = "1" }, 0.40, 0, "min 1, behind a wall" },
	{ { nameplateMinAlpha = "0.3" }, 0.30, 1, "min 0.3, in view" },
	{ { nameplateMinAlpha = "0.3" }, 0.40, 1, "min 0.3, a wall it can't tell from distance: shown" },
	{ { nameplateMaxAlpha = "0.7" }, 0.70, 1, "max 0.7, in view" },
	{ { nameplateMaxAlpha = "0.7" }, 0.28, 0, "max 0.7, behind a wall" },
	{ { nameplateOccludedAlphaMult = "1" }, 0.60, 1, "wall fade off, in view" },
	{ { nameplateNotSelectedAlpha = "0.5" }, 0.50, 1, "others faded 0.5, in view" },
}) do
	for name, value in pairs(DEFAULT) do cvars[name] = row[1][name] or value end
	local shown = Shown(row[2])
	Check(("%d %s: %s"):format(8 + i, row[4], row[3] == 1 and "shown" or "hidden"),
		math.abs(shown - row[3]) < 0.01, shown)
end

print(failed == 0 and "farenemynames: all passed" or ("farenemynames: " .. failed .. " failed"))
if failed > 0 then os.exit(1) end
