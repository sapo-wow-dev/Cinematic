-- Quest glow for an object only the game's own tooltip calls a quest object (run qcd40, 2026-12-16, Forever: the
-- Fishing Trap of A Net Disaster: cursor Crosshair_UnableInteract_64, UnitIsRelatedToActiveQuest false, the name not
-- in the objective text, C_TooltipInfo.GetUnit nil, GetHyperlink nil, a private SetUnit 0 lines; the shown game
-- tooltip's lines "Fishing Trap", "A Net Disaster", "4/7 Half-Eaten Fish"), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/questglowtooltip.lua [forever|retail] < /dev/null
-- With those answers the glow must come once the tooltip is up for the soft target; not with no tooltip, a tooltip
-- for another name, or a tooltip line that is no open objective. The first FAILs before QuestInGameTooltip.
local client = arg and arg[1] or "forever"
local clock = dofile("Tools/offline/restclock.lua")
local pad = dofile("Tools/offline/gamepadmode.lua")
local failed = 0
local function Check(name, ok, got)
	if not ok then failed = failed + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", name, ok and "" or "  (got " .. tostring(got) .. ")"))
end
local tipShown, tipLines = false, {}
local plate = { UnitFrame = { unit = "nameplate1" } }
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(w)
	clock.Install()
	pad.Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	GetGameTime = function() return 12, 0 end
	UnitGUID = function(unit) if unit == "softinteract" or unit == "nameplate1" then return "GameObject-0-1-2-3-694772-0" end end
	UnitName = function(unit) if unit == "softinteract" then return "Fishing Trap" end end
	UnitExists = function() return false end
	UnitIsGameObject = function() return true end
	InCombatLockdown = function() return false end
	SetUnitCursorTexture = function(texture) texture._atlas = nil texture.GetAtlas = function() return nil end
		texture:SetTexture("Interface\\Cursor\\Crosshair\\UnableInteract64") return true end
	C_TooltipInfo = { GetUnit = function() return nil end, GetHyperlink = function() return nil end }
	C_QuestLog = {
		GetNumQuestLogEntries = function() return 1 end,
		GetQuestIDForLogIndex = function() return 99143 end,
		GetQuestObjectives = function() return { { type = "item", finished = false, text = "4/7 Half-Eaten Fish" } } end,
		UnitIsRelatedToActiveQuest = function() return false end,
	}
	C_NamePlate = {
		GetNamePlates = function() return { plate } end,
		GetNamePlateForUnit = function(unit) return unit == "softinteract" and plate or nil end,
	}
	GameTooltip = setmetatable({ IsShown = function() return tipShown end },
		{ __index = function() return function() end end }) -- (retail's files hook it as they load)
	for i = 1, 6 do
		_G["GameTooltipTextLeft" .. i] = { GetText = function() return tipLines[i] end }
	end
	-- luacheck: pop
end)
clock.Watch(wow, { "Visions/QuestGlow.lua" })
pad.Pad(false)
ns.IsCineModeOn = function() return false end
ns.Reachable = function() return true end
local db = ns.db
db.questVision, db.questObjectGlow, db.hideObjectIcons = true, true, false
ns.BumpSettings()

local function Glows()
	clock.Advance(1)
	ns.UpdateQuestGlow()
	clock.Advance(1)
	ns.UpdateQuestGlow()
	return ns.QuestGlowShown()
end
tipShown, tipLines = false, {}
Check("no game tooltip yet: no glow", Glows() == false, ns.QuestGlowShown())
tipShown, tipLines = true, { "Some Other Thing", "A Net Disaster", "4/7 Half-Eaten Fish" }
Check("a tooltip for another name: no glow", Glows() == false, ns.QuestGlowShown())
tipShown, tipLines = true, { "Fishing Trap", "A Net Disaster", "Something Else 1/2" }
Check("its tooltip lists no open objective: no glow", Glows() == false, ns.QuestGlowShown())
tipShown, tipLines = true, { "Fishing Trap", "A Net Disaster", "4/7 Half-Eaten Fish" }
Check("its tooltip lists an open objective: the glow comes (qcd40's lines)", Glows() == true, ns.QuestGlowShown())
local guid, unit = ns.QuestGlowLockProbe()
Check("and its lock finds the plate by the frame's unit", guid ~= nil and unit == "nameplate1", tostring(unit))
if failed > 0 then os.exit(1) end
