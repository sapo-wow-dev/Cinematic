-- /cine debug npcrole: can an addon tell what an NPC is for (trainer, vendor,
-- quest giver...) WITHOUT opening its talk? Case, 2026-12-22: Jhordy Lapforge
-- <Engineer> (Gadgetzan, a quest giver) fits the Professions kind by his title
-- word, though he trains nothing (Plates/PlateGuild.lua ns.TitleKinds).
-- Ledger: Tools/tests/npc-role.md. Stand near Jhordy with a trainer or vendor in
-- view, out of a fight. Steps:
--   1 api     which role calls the client has at all (names only, nothing called)
--   2 plates  every NPC plate in range: name, its title line, the cursor the game
--             would show over it (file or atlas, and its name), what the tooltip
--             data carries (its keys, its second line's keys). A button when
--             you stand there.
--   3 talk    talk to a trainer (and open its train window): every talk read as it opens (events, cursor, interaction types, gossip options)
--             a moment. Every event, which interaction types say yes, the gossip
--             options' icons, C_Trainer, and the cursor that unit's plate showed
--             BEFORE the talk (step 2): did it say Trainer?
--   4 back    the plate setup put back
-- Into CinematicDB.npcRoleTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Secret(v) return issecretvalue and issecretvalue(v) or false end
local Show = Steps.Show
local C_Trainer = rawget(_G, "C_Trainer") -- (not in the lint's globals; Forever has it)

local CURSORS = { "Quest", "QuestRepeatable", "QuestTurnIn", "QuestInteract", "CampaignQuest", "CampaignQuestTurnIn",
	"Important", "ImportantTurnIn", "Recurring", "RecurringTurnIn", "Wrapper", "WrapperTurnIn", "Point", "Speak",
	"Interact", "Buy", "Repair", "Taxi", "Innkeeper", "Mail", "Trainer", "Pickup", "Directions", "Petition",
	"Skinning", "Gossip", "Talk", "Vendor", "Banker", "Auctioneer", "StableMaster", "Binder" }
local FOLDERS = { "Interface\\Cursor\\", "Interface\\Cursor\\Crosshair\\" }
local named
local texture = CreateFrame("Frame"):CreateTexture()

-- cursor file number -> its name, made once
local function CursorNames()
	if named then return named end
	named = {}
	for _, folder in ipairs(FOLDERS) do
		for _, name in ipairs(CURSORS) do
			for _, variant in ipairs({ name, "Unable" .. name }) do
				texture:SetTexture(nil)
				pcall(texture.SetTexture, texture, folder .. variant)
				local file = texture:GetTexture()
				if type(file) == "number" and not Secret(file) and not named[file] then
					named[file] = variant .. (folder:find("Crosshair") and " (crosshair)" or "")
				end
			end
		end
	end
	return named
end

-- What the game would show over the unit: "<file or atlas> = <name or ?>", or "none"/"error".
local function Cursor(unit)
	if not SetUnitCursorTexture then return "no SetUnitCursorTexture" end
	texture:SetTexture(nil)
	if not pcall(SetUnitCursorTexture, texture, unit, nil, true) then return "error" end
	local file = texture:GetTexture()
	local atlas = texture.GetAtlas and texture:GetAtlas()
	local value = (file ~= nil and not Secret(file)) and file or (atlas ~= nil and not Secret(atlas)) and atlas or nil
	if value == nil then return "none" end
	if type(value) == "number" then return value .. " = " .. (CursorNames()[value] or "?") end
	return tostring(value)
end

local function Is(unit, other)
	local ok, v = pcall(UnitIsUnit, unit, other)
	return ok and not Secret(v) and v and true or false
end

local function Keys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	return table.concat(keys, ",")
end

-- The tooltip data's lines for a unit (leftText of the first four), and its keys.
local function Tooltip(unit, deep)
	if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return "no C_TooltipInfo.GetUnit" end
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok then return "error " .. tostring(data) end
	if type(data) ~= "table" then return "none" end
	local lines = {}
	for i = 1, math.min(4, #(data.lines or {})) do
		lines[#lines + 1] = i .. "=" .. Show(data.lines[i].leftText)
	end
	local text = table.concat(lines, " | ")
	if deep then
		text = text .. " || data keys: " .. Keys(data) .. (data.lines and data.lines[2] and (" || line 2 keys: " .. Keys(data.lines[2])) or "")
	end
	return text
end

local EVENTS = { "GOSSIP_SHOW", "TRAINER_SHOW", "MERCHANT_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS",
	"QUEST_COMPLETE", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "TAXIMAP_OPENED", "BANKFRAME_OPENED", "PETITION_SHOW" }

local plates = {} -- step 2's NPC plates: { unit, name, cursor, title }

ns.TestKit.Define({
	name = "npcrole",
	key = "npcRoleTest",
	title = "NPC role without talking",
	about = "can an addon tell a trainer from a quest giver whose title says <Engineer>, before talking to it",
	needs = "Out of a fight with a trainer in plate range (ideally also Jhordy Lapforge, Gadgetzan)",
	-- (gamepad: not set; nothing here reads input, the cursor and the events are the game's own)
	context = function() return "NPC role probe: Jhordy Lapforge <Engineer>, a quest giver, not a trainer" end,
	steps = {
		{ key = "api", title = "which role calls exist", run = function(r)
			local names = { "UnitNPCFlags", "UnitIsTrainer", "UnitIsQuestGiver", "UnitIsVendor", "UnitInteractionType",
				"UnitGossipType", "UnitCanGossip", "GetUnitInteractionType", "IsTrainerUnit" }
			local have = {}
			for _, name in ipairs(names) do have[#have + 1] = name .. "=" .. tostring(rawget(_G, name) ~= nil) end
			r:Log("globals: " .. table.concat(have, " "))
			r:Log("C_Trainer=" .. tostring(C_Trainer ~= nil) .. " (" .. (C_Trainer and Keys(C_Trainer) or "-") .. ")")
			r:Log("C_PlayerInteractionManager=" .. tostring(C_PlayerInteractionManager ~= nil) .. " ("
				.. (C_PlayerInteractionManager and Keys(C_PlayerInteractionManager) or "-") .. ")")
			r:Log("C_GossipInfo=" .. tostring(C_GossipInfo ~= nil) .. " (" .. (C_GossipInfo and Keys(C_GossipInfo) or "-") .. ")")
			r:Log("SetUnitCursorTexture=" .. tostring(SetUnitCursorTexture ~= nil)
				.. " C_TooltipInfo.GetUnit=" .. tostring(C_TooltipInfo and C_TooltipInfo.GetUnit ~= nil))
			r:Verdict(SetUnitCursorTexture ~= nil, "SetUnitCursorTexture is there")
		end },
		{ key = "plates", title = "every NPC plate: title and cursor", run = function(r)
			r:PlateSetup("crowd")
			local _, button = r:WaitFor("Stand by Jhordy Lapforge with a trainer or vendor in view, then click Ready.",
				{ buttons = { "Ready", "No NPCs here" } })
			if button == "No NPCs here" then return r:Skip("no NPC plates where you stand") end
			wipe(plates)
			local first = true
			for i = 1, 40 do
				local unit = "nameplate" .. i
				local okExists, exists = pcall(UnitExists, unit)
				local okPlayer, player = pcall(UnitIsPlayer, unit)
				if okExists and exists and okPlayer and not Secret(player) and not player then
					local okName, name = pcall(UnitName, unit)
					local cursor = Cursor(unit)
					plates[#plates + 1] = { unit = unit, name = okName and Show(name) or "error", cursor = cursor }
					r:Log(("  %s %s: cursor %s | tooltip %s"):format(unit, plates[#plates].name, cursor, Tooltip(unit, first)))
					first = false
				end
			end
			r:Log(#plates .. " NPC plates read")
			local tally = {}
			for _, plate in ipairs(plates) do tally[plate.cursor] = (tally[plate.cursor] or 0) + 1 end
			local parts = {}
			for cursor, count in pairs(tally) do parts[#parts + 1] = count .. "x " .. cursor end
			table.sort(parts)
			r:Log("cursors over them: " .. table.concat(parts, "; "))
			r:Verdict(#plates > 0, "NPC plates were up to read (" .. #plates .. ")")
		end },
		{ key = "talk", title = "talk to a trainer, as far as its train window", run = function(r)
			-- (Run qb9ea: you talked to a Master Engineer and the old wait, which wanted a
			-- TRAINER event, never ended: a trainer's talk may open as gossip first. Now every
			-- talk is read as it opens, whatever it is, and you click Done.)
			local talks = 0
			local function Read(event, arg)
				talks = talks + 1
				local okName, name = pcall(UnitName, "npc")
				r:Log(("talk %d at %s(%s): npc %s | cursor now %s | tooltip %s"):format(talks, event, Show(arg),
					okName and Show(name) or "error", Cursor("npc"), Tooltip("npc")))
				local before = "no plate matched"
				for _, plate in ipairs(plates) do
					if Is(plate.unit, "npc") then before = plate.unit .. " " .. plate.name .. " showed: " .. plate.cursor end
				end
				r:Log("  BEFORE the talk, its plate: " .. before)
				local yes = {}
				local types = Enum and Enum.PlayerInteractionType
				if types and C_PlayerInteractionManager then
					for key, value in pairs(types) do
						local ok, is = pcall(C_PlayerInteractionManager.IsInteractingWithNpcOfType, value)
						if ok and not Secret(is) and is then yes[#yes + 1] = key .. "=" .. tostring(value) end
					end
					table.sort(yes)
				end
				r:Log("  interaction types saying yes: " .. (#yes > 0 and table.concat(yes, ", ") or "none"))
				if C_Trainer and C_Trainer.GetTrainerType then r:Probe("  C_Trainer.GetTrainerType", C_Trainer.GetTrainerType) end
				if C_GossipInfo and C_GossipInfo.GetOptions then
					local ok, options = pcall(C_GossipInfo.GetOptions)
					r:Log("  gossip options: " .. (ok and type(options) == "table" and #options or tostring(options)))
					for i, option in ipairs(ok and type(options) == "table" and options or {}) do
						r:Log(("    option %d: name=%s icon=%s override=%s flags=%s status=%s keys=%s"):format(i, Show(option.name),
							Show(option.icon), Show(option.overrideIconID), Show(option.flags), Show(option.status), Keys(option)))
					end
					r:Probe("  GetNumAvailableQuests", C_GossipInfo.GetNumAvailableQuests)
				end
			end
			local frame = CreateFrame("Frame")
			for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
			pcall(frame.RegisterEvent, frame, "GOSSIP_CLOSED")
			pcall(frame.RegisterEvent, frame, "TRAINER_CLOSED")
			frame:SetScript("OnEvent", function(_, event, ...)
				local arg = ...
				r:Log(("event %s(%s)"):format(event, Show(arg)))
				-- (read half a second after, when its window is up)
				if event == "GOSSIP_SHOW" or event == "TRAINER_SHOW" or event == "MERCHANT_SHOW" then
					C_Timer.After(0.5, function() Read(event, arg) end)
				end
			end)
			local _, button = r:WaitFor("Talk to a TRAINER (Nixx or Buzzek: a profession trainer). If it has a train option, click it so its train window opens, then close everything. Click Done.",
				{ buttons = { "Done", "No trainer here" } })
			frame:UnregisterAllEvents()
			if button == "No trainer here" or talks == 0 then return r:Skip("no talk read") end
			r:Verdict(talks > 0, talks .. " talk(s) read")
		end },
		{ key = "back", title = "plate setup put back", run = function(r)
			r:PlateSetupEnd()
		end },
	},
})
