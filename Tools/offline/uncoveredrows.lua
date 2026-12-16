-- The rows for game frames nothing faded (2026-12-16, Tools/uncovered.py and
-- /cine debug uncovered found them; ledger Tools/tests/uncovered-frames.md):
--  * Group targeting prompt (LB), Gamepad page (Forever only): the LB prompt
--    the game hangs under the raid-style party frames' box
--    (RaidTargetingFreeSelection.raidTargetingFooter.inputLegend, no name) and
--    the D-pad one while picking (GroupTargeting.targetingActiveDPadFooter);
--    follows the raid frames' Players row till set, hovering them brings it;
--  * Raid warnings (RaidWarningFrame), Menus & Info: Always to start with;
--  * Text to speech button (TextToSpeechButtonFrame), a chat part: follows the
--    Chat window, hovering the chat brings it;
--  * the external defensives box with the buffs; the center-screen widgets,
--    alternate power buff timers and archaeology bar with the Encounter bar.
-- Nothing saved for the new rows, no built-in profile sets them. Then each
-- fades in CineMode by its row, on Cinematic's real frames pass.
--   python -I Tools/offline/run.py Tools/offline/uncoveredrows.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local now = 100
local F = dofile("Tools/style-lab/frames.lua")
local NAMED = { "RaidWarningFrame", "TextToSpeechButtonFrame", "ExternalDefensivesFrame",
	"UIWidgetCenterScreenContainerFrame", "PlayerBuffTimerManager", "ArcheologyDigsiteProgressBar" }
local made, party, lbLegend, padLegend = {}, nil, nil, nil
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	w.Methods.IsIgnoringParentAlpha = function(self) return self._ignore or false end
	w.Methods.IsMouseOver = function() return false end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	IsMouseButtonDown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	IsMouselooking = function() return false end
	GetMouseFoci = function() return {} end
	GetCursorPosition = function() return 900, 100 end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	GetUIPanel = GetUIPanel or function() return nil end
	for _, name in ipairs(NAMED) do
		local f = CreateFrame("Frame", name, UIParent)
		f:SetSize(100, 30)
		f:SetPoint("CENTER")
		f:CreateTexture()
		made[name] = f
	end
	-- The game's raid-style party box, its LB prompt (made on it, no name) and
	-- the D-pad prompt's footer, as Blizzard_GamepadTargeting has them.
	party = CreateFrame("Frame", "CompactPartyFrame", UIParent)
	party:SetSize(100, 200)
	party:SetPoint("LEFT")
	lbLegend = CreateFrame("Frame", nil, party)
	lbLegend:SetSize(80, 20)
	lbLegend:SetPoint("TOP", party, "BOTTOM")
	lbLegend:CreateTexture()
	local holder = CreateFrame("Frame", "RaidTargetingFreeSelection", UIParent)
	holder.raidTargetingFooter = { inputLegend = lbLegend }
	padLegend = CreateFrame("Frame", nil, party)
	padLegend:SetSize(80, 20)
	padLegend:SetPoint("TOP", party, "BOTTOM")
	padLegend:CreateTexture()
	GroupTargeting = CreateFrame("Frame", "GamepadGroupTargetingFrame")
	GroupTargeting.targetingActiveDPadFooter = { inputLegend = padLegend }
end)
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
local forever = client == "forever"

local function Has(list, value)
	for _, each in ipairs(list or {}) do
		if each == value then return true end
	end
	return false
end
local function EntryOf(frame)
	for _, each in ipairs(ns.managed) do
		if each.frame == frame then return each end
	end
end

-- 1: the rows, where they sit.
local rows, at = {}, {}
for i, item in ipairs(ns.COMBAT_SHOW) do rows[item.key], at[item.key] = item, i end
local gt = rows.grouptargeting
Check("Group targeting prompt (LB): a Gamepad page row right after the button hints", gt and gt.page == "gamepad"
	and at.grouptargeting == at.gamepadlegend + 1 and Has(gt.groups, "grouptargeting"))
Check("only on Forever's kind of client", gt and ns.OptionAvailable(gt) == not ns.isRetail)
Check("Raid warnings: a Menus & Info row right after the error messages", rows.raidwarning
	and rows.raidwarning.page == "interface" and at.raidwarning == at.errors + 1
	and Has(rows.raidwarning.frames, "RaidWarningFrame"))
Check("Text to speech button: a chat part right after the voice mute button", rows.chattts and rows.chattts.part
	and rows.chattts.page == rows.chat.page and at.chattts == at.chatmute + 1 and Has(ns.CHAT_PART_ROWS, "chattts")
	and ns.CHAT_PART_ROW.TextToSpeechButtonFrame == "chattts")
Check("the external defensives fade with the buffs", Has(rows.buffs.frames, "ExternalDefensivesFrame"))
Check("the center-screen widgets, buff timers and archaeology bar with the Encounter bar",
	Has(rows.encounter.frames, "UIWidgetCenterScreenContainerFrame") and Has(rows.encounter.frames, "PlayerBuffTimerManager")
	and Has(rows.encounter.frames, "ArcheologyDigsiteProgressBar"))
local hover = {}
for _, item in ipairs(ns.HOVER_ROWS) do hover[item.key] = true end
Check("no Mouseover row of their own (saved Mouseover groups need nothing)",
	not hover.grouptargeting and not hover.raidwarning and not hover.chattts)

-- 2: how they start: following, Always, nothing saved.
local LISTS = { combatShow = ns.IsCombatShowOn, cineShow = ns.IsCineShowOn, enemyShow = ns.IsEnemyShowOn,
	cityShow = ns.IsCityShowOn, worldShow = ns.IsWorldShowOn, instanceShow = ns.IsInstanceShowOn }
local function Same(key, leader, text)
	local off = {}
	for list, Is in pairs(LISTS) do
		if (Is(key) and true or false) ~= (Is(leader) and true or false) then off[#off + 1] = list end
	end
	Check(text .. " " .. table.concat(off, " "), #off == 0 and ns.RuleTest(key) == ns.RuleTest(leader))
end
Same("grouptargeting", "raidplayers", "the LB prompt: as the raid frames' Players")
Same("chattts", "chat", "the text to speech button: as the Chat window")
for list in pairs(LISTS) do db[list].raidplayers, db[list].chat = true, true end
Same("grouptargeting", "raidplayers", "Players all ticked: the LB prompt too")
Same("chattts", "chat", "Chat window all ticked: the button too")
for list in pairs(LISTS) do db[list].raidplayers, db[list].chat = nil, nil end
Check("Raid warnings: Always to start with", ns.IsCineShowOn("raidwarning") == true)
local saved = {}
for list in pairs(LISTS) do
	for _, key in ipairs({ "grouptargeting", "raidwarning", "chattts" }) do
		if db[list][key] ~= nil then saved[#saved + 1] = list .. "." .. key end
	end
end
Check("nothing saved for them " .. table.concat(saved, " "), #saved == 0)
-- (Cinema and Shoulder Cam write every row's Instances tick, EveryRow: the
-- following ones only ever as the row they follow, so nothing differs.)
local said, LEADER = {}, { grouptargeting = "raidplayers", chattts = "chat", raidwarning = "errors" }
for _, profile in ipairs(ns.BUILTIN_PROFILES) do
	for key, value in pairs(ns.ProfileBase(profile.name)) do
		if type(value) == "table" and key ~= "hoverGroups" then
			for row, leader in pairs(LEADER) do
				if value[row] ~= nil and value[row] ~= value[leader] then
					said[#said + 1] = profile.name .. "." .. key .. "." .. row
				end
			end
		end
	end
end
Check("a built-in profile gives them only what it gives the row they go with " .. table.concat(said, " "), #said == 0)

-- 3: found and faded, on the real frames pass.
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.hiddenAlpha, db.mouseover = 0, true
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }) do
	db[list] = db[list] or {}
	for _, item in ipairs(ns.COMBAT_SHOW) do db[list][item.key] = false end
end
-- (As they start: following their rows, Raid warnings on Always.)
for _, list in ipairs({ "cineShow", "combatShow", "calmShow", "enemyShow", "friendlyShow" }) do
	db[list].grouptargeting, db[list].chattts, db[list].raidwarning = nil, nil, nil
end
ns.BumpSettings()
ns.BuildManagedList()
local function Run(seconds)
	for _ = 1, seconds / 0.05 do
		now = now + 0.05
		ns.UpdateFrames(true, 0.05)
	end
end
Run(12)
local lb, pad = EntryOf(lbLegend), EntryOf(padLegend)
if forever then
	Check("the LB prompt found, in its row's group", lb and lb.group == "grouptargeting", lb and lb.group)
	Check("the D-pad prompt too", pad and pad.group == "grouptargeting", pad and pad.group)
	Check("hovering the raid frames brings them (their Mouseover row)",
		lb and ns.HoverRowFor(lb) == "raidplayers", lb and ns.HoverRowFor(lb))
	Check("the LB prompt gone in CineMode, Players unticked", lbLegend:GetAlpha() == 0, lbLegend:GetAlpha())
	Check("the box it's on isn't ours", EntryOf(party) == nil)
	db.cineShow.raidplayers = true
	ns.BumpSettings()
	Run(2)
	Check("Players on Always: the LB prompt up with them", lbLegend:GetAlpha() > 0.99, lbLegend:GetAlpha())
	db.cineShow.raidplayers = false
	db.cineShow.grouptargeting = true
	ns.BumpSettings()
	Run(2)
	Check("its own Always tick: up without them", lbLegend:GetAlpha() > 0.99, lbLegend:GetAlpha())
	db.cineShow.grouptargeting = nil
	db.handleGamepad = false
	ns.BumpSettings()
	ns.BuildManagedList()
	Run(2)
	Check("the Gamepad page's switch off: let go", EntryOf(lbLegend) == nil and lbLegend:GetAlpha() == 1,
		lbLegend:GetAlpha())
	db.handleGamepad = true
	ns.BumpSettings()
	ns.BuildManagedList()
else
	Check("retail: the prompts are never looked for", lb == nil and pad == nil)
end
Check("raid warnings: up in CineMode (Always to start with)", made.RaidWarningFrame:GetAlpha() > 0.99,
	made.RaidWarningFrame:GetAlpha())
db.cineShow.raidwarning = false
ns.BumpSettings()
Run(12)
Check("Raid warnings unticked: gone", made.RaidWarningFrame:GetAlpha() == 0, made.RaidWarningFrame:GetAlpha())
local tts = EntryOf(made.TextToSpeechButtonFrame)
Check("the text to speech button: the chat's, hovering the chat brings it", tts and tts.group == "chat"
	and ns.HoverRowFor(tts) == "chat", tts and (tts.group .. " " .. tostring(ns.HoverRowFor(tts))))
Check("the text to speech button gone with the chat", made.TextToSpeechButtonFrame:GetAlpha() == 0,
	made.TextToSpeechButtonFrame:GetAlpha())
for _, name in ipairs({ "ExternalDefensivesFrame", "UIWidgetCenterScreenContainerFrame", "PlayerBuffTimerManager",
	"ArcheologyDigsiteProgressBar" }) do
	Check(name .. " gone with its row", made[name]:GetAlpha() == 0, made[name]:GetAlpha())
end
db.cineShow.buffs, db.cineShow.encounter = true, true
ns.BumpSettings()
Run(2)
Check("Buffs on Always: the external defensives up", made.ExternalDefensivesFrame:GetAlpha() > 0.99)
Check("Encounter bar on Always: the center-screen widgets up", made.UIWidgetCenterScreenContainerFrame:GetAlpha() > 0.99)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
