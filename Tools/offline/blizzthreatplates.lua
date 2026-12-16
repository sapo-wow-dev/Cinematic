-- BlizzThreatPlates-Forever support (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/blizzthreatplates.lua forever < /dev/null
--   ... forever without < /dev/null    (the support taken out: B34 is back, must FAIL)
-- Support/BlizzThreatPlates.lua with Effects' real ns.SetPlateAlpha and the
-- real PlateSleep, on stand-ins of its parts made, moved and met as it does
-- it (v1.4.17.7, code read; not seen in game):
--   a player's report, 2026-12-12: the Target of Target name stayed up over a
--   plate faded out, made after the fade; a plate kept for its name alone;
--   a part moving to another plate and off all plates; its own alpha kept
--   under ours; the Legacy threat text, on no plate; a text inside a part
--   not faded twice; plates showing nothing still sleep; nothing left hooked
--   or made by a second pass of the same parts.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local without = arg and arg[2] == "without"
local ADDON = "BlizzThreatPlates-Forever"
local fails = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then fails = fails + 1 end
end

local hooks = 0
local fight = false
local btp = {}
for _, method in ipairs({ "ApplyNameplatePresentationScale", "ApplyNameplatePresentationAlpha",
	"ApplyThreatDisplayPriority", "SetQuestObjectiveIcon", "SetNameplateThreatAttachment" }) do
	btp[method] = function() end
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	hooksecurefunc = function(target, name, post)
		if type(target) ~= "table" or not (target == btp or rawget(target, "part")) then return end
		hooks = hooks + 1
		local before = target[name]
		rawset(target, name, function(...)
			before(...)
			post(...)
		end)
	end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
	rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == ADDON and not without end)
	rawset(_G, "ForeverNameplates", btp)
	w.Methods.GetAlpha = function(self) return rawget(self, "a") or 1 end
	w.Methods.SetAlpha = function(self, a) rawset(self, "a", a) end
end)
ns.db.handlePlates = true
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = function() return nil end
GetRaidTargetIndex = function() return nil end
-- luacheck: pop

local count = 0
local function Plate()
	count = count + 1
	local plate = CreateFrame("Frame", nil, UIParent)
	local frame = CreateFrame("Frame", nil, plate)
	frame.unit = "nameplate" .. count
	frame.healthBar = { GetRegions = function() end, cinematicLoneRegions = {} }
	frame.RaidTargetFrame = false
	plate.UnitFrame, plate.namePlateUnitToken = frame, frame.unit
	return plate
end
local function Part(parent)
	local part = CreateFrame("Frame", nil, parent)
	rawset(part, "part", true)
	return part
end
local function Near(part, want, text)
	local a = part:GetAlpha()
	Check(math.abs(a - want) < 0.001, ("%s: %.2f, want %.2f"):format(text, a, want))
end
local Scale = function(part) btp:ApplyNameplatePresentationScale(part, "nameplate1") end

-- 1: the report. Plate faded out, then the unit gets its first target.
local one, two = Plate(), Plate()
ns.SetPlateAlpha(one, 0)
local target = Part(one)
Scale(target)
Near(target, 0, "Target of Target made on a plate already faded out")
ns.SetPlateAlpha(one, 0.5)
Near(target, 0.5, "it fades with the plate, halfway")
ns.SetPlateAlpha(one, 1)
Near(target, 1, "and is back at full with it")

-- 2: a plate kept for its name alone.
ns.SetPlateAlpha(one, 1, 0)
Near(target, 0, "plate kept for its name alone: its parts go with the bar")
ns.addonPlateAlpha = ns.addonPlateAlpha or function() end
ns.addonPlateAlpha(one, nil)
Near(target, 1, "plate let go of: left to the addon")

-- 3: each part by the method that makes it.
ns.SetPlateAlpha(one, 0)
local threat, guild, quest = Part(one), Part(one), Part(one)
btp:ApplyThreatDisplayPriority(threat)
btp:ApplyNameplatePresentationAlpha(guild, "nameplate1")
local picture = CreateFrame("Frame", nil, quest)
btp:SetQuestObjectiveIcon(picture, "incomplete")
Near(threat, 0, "threat percentage")
Near(guild, 0, "friendly guild name")
Near(quest, 0, "dungeon quest icon")
local label = Part(target)
btp:ApplyNameplatePresentationAlpha(label, "nameplate1")
Near(label, 1, "a text inside a part isn't faded twice")

-- 4: moved to another plate, then off all plates.
threat:SetParent(two)
Near(threat, 1, "moved from a faded plate to a shown one")
threat:SetParent(one)
Near(threat, 0, "and back")
threat:SetParent(UIParent)
Near(threat, 1, "on no plate: its own again")
ns.SetPlateAlpha(one, 1)
threat:SetParent(two)
ns.SetPlateAlpha(two, 0)
Near(threat, 0, "the plate it moved to fades it")
Near(guild, 1, "and not the parts of the one it left")

-- 5: its own opacity (combo points, 60%) kept under ours.
local row = Part(UIParent)
Scale(row)
row:SetAlpha(0.6)
row:SetParent(one)
Scale(row)
ns.SetPlateAlpha(one, 0.5)
Near(row, 0.3, "combo points: ours times its own")
row:SetAlpha(0.8)
Near(row, 0.4, "it sets its own again while faded")
ns.SetPlateAlpha(one, 1)
Near(row, 0.8, "its own back at full")

-- 6: the Legacy threat text: a holder on the screen, placed by the plate.
local holder = Part(UIParent)
local text = CreateFrame("Frame", nil, holder)
ns.SetPlateAlpha(two, 0)
btp:SetNameplateThreatAttachment(two, text, "differential", true)
Near(holder, 0, "Legacy threat text on a faded plate")
btp:SetNameplateThreatAttachment(two, text, "differential", false)
btp:SetNameplateThreatAttachment(one, text, "differential", true)
Near(holder, 1, "and on a shown one")

-- 7: plates showing nothing still sleep with it, awake in fights; one of a
-- nameplate addon drawing its own plates never does.
local sleep = ns.plateSleep
sleep.mode = "hide"
local third = Plate()
sleep.Decide(third, 0, 0, 0)
Check(ns.PlateAsleep(third), "a plate showing nothing sleeps")
ns.SetPlateAlpha(third, 0)
local late = Part(third)
Scale(late)
Near(late, 0, "a part made on a sleeping plate")
local before = hooks
for _ = 1, 100 do Scale(late) Scale(target) end
Check(hooks == before, "met once: 200 more calls hook nothing")
collectgarbage("collect") collectgarbage("stop")
local kb = collectgarbage("count")
for _ = 1, 1000 do Scale(late) end
for _ = 1, 1000 do ns.addonPlateAlpha(third, 0, 0) end
local made = collectgarbage("count") - kb
collectgarbage("restart")
Check(made < 1, ("no garbage from 2000 repeat calls (%.2f KB)"):format(made))
ns.AddPlateAlpha(function() end)
local fourth = Plate()
sleep.Decide(fourth, 0, 0, 0)
Check(not ns.PlateAsleep(fourth), "with an addon that draws its own plates: no sleeping, as before")

local warned = wow.warnings and #wow.warnings or 0
Check(warned == 0 or without, ("no load warnings (%d)"):format(warned))
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
