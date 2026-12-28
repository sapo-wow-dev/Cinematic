-- /cine debug clearedcard: the Dungeon cleared card in the game. Its run, records and words are checked offline
-- (Tools/offline/clearedmatrix.lua); here what only the game knows.
--   1 journal  which dungeons and raids the game's list of bosses holds here, asked from anywhere: their bosses and last
--              one, as the card asks (logged; PASS if any has bosses)
--   2 cards    the card by its real path: the name's banner, its place (15% up), a long name, VICTORY ACHIEVED as before in
--              the middle, its card (PASS/FAIL, a shot each)
--   3 page     its rows: each picked or ticked by its own control, nothing over or cut (PASS/FAIL, shots)
--   4 lists    the game's other lists of bosses, by its group finder's dungeons and your saved instances: names, order
--              (logged; PASS if any has bosses)
-- In a dungeon, on its own, no command: each boss's start and end, with the instance's own list of bosses then, into the
-- main log ("cleared" lines).
-- Nothing to do: hands off, anywhere out of a fight. Into CinematicDB.clearedCardTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local PAGE = "Card Vision"
local KEYS = { cards = true, visionsAll = true, styleGeneral = true, cardClearedOn = true, cardSouls_cleared = "souls",
	clearedWords = "name", clearedText = "", cardClearedTime = true, cardClearedBosses = true, cardClearedDeaths = true }
-- Instance maps (GetInstanceInfo's 8th) of the old world's dungeons and raids.
local MAPS = { { 389, "Ragefire Chasm" }, { 36, "Deadmines" }, { 43, "Wailing Caverns" }, { 33, "Shadowfang Keep" },
	{ 34, "Stockade" }, { 48, "Blackfathom Deeps" }, { 90, "Gnomeregan" }, { 47, "Razorfen Kraul" },
	{ 189, "Scarlet Monastery" }, { 129, "Razorfen Downs" }, { 70, "Uldaman" }, { 209, "Zul'Farrak" }, { 349, "Maraudon" },
	{ 109, "Sunken Temple" }, { 230, "Blackrock Depths" }, { 229, "Blackrock Spire" }, { 429, "Dire Maul" },
	{ 289, "Scholomance" }, { 329, "Stratholme" }, { 249, "Onyxia" }, { 409, "Molten Core" }, { 469, "Blackwing Lair" },
	{ 309, "Zul'Gurub" }, { 509, "Ruins of Ahn'Qiraj" }, { 531, "Temple of Ahn'Qiraj" }, { 533, "Naxxramas" } }

local function Bosses(journal)
	if EJ_SelectInstance then pcall(EJ_SelectInstance, journal) end
	local list = {}
	while #list < 40 do
		local ok, name, _, _, _, _, _, id = pcall(EJ_GetEncounterInfoByIndex, #list + 1, journal)
		if not ok or not name then break end
		list[#list + 1] = ("%s (%s)"):format(Steps.Show(name), Steps.Show(id))
	end
	return list
end
local function Cue(id)
	for _, slot in pairs(ns.Cards.Spots()) do
		if slot.current and slot.current.id == id and slot.frame then return slot.frame.cue end
	end
end

ns.TestKit.Define({
	name = "clearedcard",
	key = "clearedCardTest",
	title = "Dungeon cleared: the new card",
	about = "which dungeons the game's boss list holds, the card on screen, its rows",
	needs = "Out of a fight, anywhere",
	gamepad = false,
	files = { "Visions/CardMoments.lua", "Visions/CardOptions.lua", "Visions/CombatVision.lua", "Visions/Cards.lua" },
	steps = {
		{ key = "journal", title = "the game's list of bosses", handsOff = true,
			proven = "queue qde91, 2026-12-28, Forever: no dungeon of 26 known, no tiers", run = function(r)
			local Map = C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap
			r:Log(("functions: GetInstanceForGameMap %s, EJ_GetInstanceForMap %s, EJ_GetEncounterInfoByIndex %s, EJ_SelectInstance %s, EJ_GetNumTiers %s"):format(
				type(Map), type(EJ_GetInstanceForMap), type(EJ_GetEncounterInfoByIndex), type(EJ_SelectInstance), type(_G.EJ_GetNumTiers)))
			r:Log("reset message: " .. tostring(INSTANCE_RESET_SUCCESS))
			if not (Map and EJ_GetEncounterInfoByIndex) then return r:Fail("no way to ask the Journal by dungeon") end
			local before = EJ_GetCurrentInstance and EJ_GetCurrentInstance()
			local known, filled = 0, 0
			for i, map in ipairs(MAPS) do
				local ok, journal = pcall(Map, map[1])
				journal = ok and Steps.Num(journal) or nil
				local list = journal and journal ~= 0 and Bosses(journal) or {}
				if journal and journal ~= 0 then known = known + 1 end
				if #list > 0 then filled = filled + 1 end
				r:Log(("%s (map %d): journal %s, %d bosses%s"):format(map[2], map[1], tostring(journal), #list,
					#list > 0 and ": " .. table.concat(list, ", ") or ""))
				if i % 6 == 0 then r:Sleep(0.05) end
			end
			if before and before ~= 0 and EJ_SelectInstance then pcall(EJ_SelectInstance, before) end
			for tier = 1, _G.EJ_GetNumTiers and Steps.Num(_G.EJ_GetNumTiers()) or 0 do
				r:Probe("tier " .. tier, function() return _G.EJ_GetTierInfo(tier) end)
			end
			r:Verdict(filled > 0, ("%d of %d dungeons known, %d with bosses"):format(known, #MAPS, filled))
		end },
		{ key = "cards", title = "the card on screen", handsOff = true, proven = "queue qde91, 2026-12-28: all 5, shots good", run = function(r)
			if not (ns.Cards and ns.ClearedCard) then return r:Skip("Visions left out") end
			for key, value in pairs(KEYS) do r:Set(key, value) end
			local function Show(name, won, wantsAt, words)
				ns.Cards.Fire("cleared", ns.ClearedCard(won), true)
				local cue
				r:WaitStable(function()
					cue = Cue("cleared")
					return cue ~= nil and cue.text:IsVisible()
				end, 0.2, 5, 0.1)
				if not r:Verdict(cue ~= nil, name .. ": the card came up") then return end
				r:Sleep(2.2)
				local top, bottom, high = Steps.Num(cue.text:GetTop()), Steps.Num(cue.text:GetBottom()), Steps.Num(UIParent:GetTop())
				local left, right, wide = Steps.Num(cue.text:GetLeft()), Steps.Num(cue.text:GetRight()), Steps.Num(UIParent:GetRight())
				r:Log(("%s: over \"%s\", words \"%s\", under \"%s\""):format(name, cue.meta:IsShown() and Steps.Show(cue.meta:GetText()) or "",
					Steps.Show(cue.text:GetText()), Steps.Show(cue.sub:GetText())))
				if top and bottom and high and wantsAt then
					local at = (top + bottom) / 2 / high
					r:Verdict(math.abs(at - wantsAt) < 0.02, ("%s: its middle at %.3f of the screen (wants %.2f)"):format(name, at, wantsAt))
				end
				if left and right and wide then
					r:Verdict(left > 0 and right < wide, ("%s: on the screen, %.0f to %.0f of %.0f"):format(name, left, right, wide))
				end
				r:Shot(name)
				r:Verdict(Steps.Show(cue.text:GetText()) == words, ("%s: its words are \"%s\""):format(name, words))
				ns.Cards.Cut("cleared")
				r:Verdict(r:WaitStable(function() return Cue("cleared") == nil end, 0.2, 6, 0.1), name .. ": gone before the next")
			end
			local run = { name = "The Deadmines", seconds = 2040, deaths = 1, down = 5, count = 5, record = "first" }
			Show("first clear", run, 0.65, "THE DEADMINES")
			Show("a long name", { name = "Excavation Site: Wetlands of the Ancients", seconds = 4320, deaths = 3, down = 3, count = 5 }, 0.65,
				"EXCAVATION SITE: WETLANDS OF THE ANCIENTS")
			r:Set("clearedWords", "custom")
			r:Set("clearedText", "RUN COMPLETE")
			Show("custom words", run, 0.65, "RUN COMPLETE")
			r:Set("clearedWords", "victory")
			r:Set("cardClearedBosses", false)
			Show("VICTORY ACHIEVED as before", run, 0.5, ns.L["VICTORY ACHIEVED"])
			r:Set("clearedWords", "name")
			r:Set("cardClearedBosses", true)
			r:Set("cardSouls_cleared", "usual")
			Show("its card", run, nil, "The Deadmines")
		end },
		{ key = "page", title = "its rows on Card Vision's page", handsOff = true, proven = "queue qde91, 2026-12-28: 15 of 15", run = function(r)
			if not ns.CARD_BY_ID then return r:Skip("Visions left out") end
			for key, value in pairs(KEYS) do r:Set(key, value) end
			if ns.MakeLazyPages then ns.MakeLazyPages("clearedcard test", { { canvas = ns.SettingsPageCanvas(PAGE) } }) end
			local P = ns.cardPages and ns.cardPages[PAGE]
			if not P then return r:Fail("no Card Vision page") end
			ns.OpenOptions(PAGE)
			if not r:Verdict(r:WaitStable(function() return P.pictureFrame:IsVisible() end, 0.3, 6, 0.1), "the page is up") then return end
			P.Go("card", "cleared")
			local function Look(name)
				local content = P.cards[1].frame:GetParent()
				local lines = Steps.Collisions(content, { inside = content, slack = 2 })
				r:Verdict(ns.noRealLayout or #lines == 0, name .. ": nothing over or cut" .. (#lines > 0 and ": " .. table.concat(lines, " | "):sub(1, 400) or ""))
				r:Sleep(0.3)
				r:Shot(name, { behind = _G.SettingsPanel })
			end
			Look("the banner's rows")
			for _, key in ipairs({ "cardClearedTime", "cardClearedBosses", "cardClearedDeaths" }) do
				local box = P.controls[key]
				if r:Verdict(box ~= nil and box:IsVisible(), key .. ": its switch is there") then
					box:Click()
					r:Verdict(ns.db[key] == false, key .. ": a click turns it off")
					box:Click()
					r:Verdict(ns.db[key] == true, key .. ": and on")
				end
			end
			r:Verdict(P.controls.clearedWords ~= nil and P.controls.clearedWords:IsVisible(), "Words is there")
			r:Set("clearedWords", "custom")
			if ns.BumpSettings then ns.BumpSettings() end
			P.Touched()
			r:Verdict(P.controls.clearedText ~= nil and P.controls.clearedText:IsVisible(), "Custom: Your words is there")
			Look("custom")
			r:Set("cardSouls_cleared", "usual")
			if ns.BumpSettings then ns.BumpSettings() end
			P.Touched()
			r:Verdict(not P.controls.clearedWords:IsVisible() and not P.controls.clearedText:IsVisible(), "Its card: no Words")
			Look("its card's rows")
			if ns.TestKit.CloseSettings then ns.TestKit.CloseSettings() end
		end },
		{ key = "lists", title = "the game's other lists of bosses", handsOff = true,
			proven = "queue qec38, 2026-12-28, Forever: 76 entries, each with one placeholder boss", run = function(r)
			local Info, Count, Boss = _G.GetLFGDungeonInfo, _G.GetLFGDungeonNumEncounters, _G.GetLFGDungeonEncounterInfo
			r:Log(("functions: GetLFGDungeonInfo %s, GetLFGDungeonNumEncounters %s, GetLFGDungeonEncounterInfo %s"):format(type(Info), type(Count), type(Boss)))
			local known, filled, refused = 0, 0, nil
			for id = 1, Info and 3500 or 0 do
				local info = { pcall(Info, id) }
				if info[1] and info[2] ~= nil then
					known = known + 1
					local values = {}
					for i = 2, 24 do values[#values + 1] = Steps.Show(info[i]) end
					local ok, count = pcall(Count or error, id)
					count = ok and Steps.Num(count) or 0
					local names, real = {}, false
					for i = 1, math.min(count, 25) do
						local fine, name, _, killed = pcall(Boss or error, id, i)
						names[i] = fine and ("%s%s"):format(Steps.Show(name), Steps.Show(killed) == "true" and " (killed)" or "") or "refused"
						-- (Forever gives every dungeon and zone this one name: not a boss. Run qec38 passed on it.)
						if fine and Steps.Show(name) ~= "No Longer in Use" then real = true end
					end
					if real then filled = filled + 1 end
					if count > 0 or known <= 20 then
						r:Log(("finder %d: %s | %d bosses: %s"):format(id, table.concat(values, ","), count, table.concat(names, ", ")))
					end
				elseif not info[1] and not refused then
					refused = Steps.Show(info[2])
					r:Log(("finder %d refused: %s"):format(id, refused))
				end
				if id % 100 == 0 then r:Sleep(0.05) end
			end
			local saved = _G.GetNumSavedInstances and Steps.Num(_G.GetNumSavedInstances()) or 0
			for i = 1, saved do r:Probe("saved instance " .. i, function() return _G.GetSavedInstanceInfo(i) end) end
			r:Verdict(filled > 0, ("the finder's list: %d dungeons, %d with bosses; %d saved instances"):format(known, filled, saved))
		end },
	},
})

-- In a dungeon: what the game says of its bosses, at each one's start and end. Events only.
local watch = CreateFrame("Frame")
for _, event in ipairs({ "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "LFG_COMPLETION_REWARD" }) do pcall(watch.RegisterEvent, watch, event) end
watch:SetScript("OnEvent", function(_, event, ...)
	local said = {}
	for i = 1, select("#", ...) do said[i] = Steps.Show((select(i, ...))) end
	ns.Log("cleared", ("%s %s | %s, map %s"):format(event, table.concat(said, ","), Steps.Show((GetInstanceInfo())), Steps.Show((select(8, GetInstanceInfo())))))
	if not _G.GetInstanceLockTimeRemaining then return end
	local ok, left, _, total, down = pcall(_G.GetInstanceLockTimeRemaining)
	local list = {}
	for i = 1, ok and math.min(Steps.Num(total) or 0, 25) or 0 do
		local fine, name, _, killed = pcall(_G.GetInstanceLockTimeRemainingEncounter, i)
		list[i] = fine and ("%s %s"):format(Steps.Show(name), Steps.Show(killed)) or "refused"
	end
	ns.Log("cleared", ("its list: ok %s, left %s, %s of %s: %s"):format(tostring(ok), Steps.Show(left), Steps.Show(down), Steps.Show(total), table.concat(list, ", ")))
end)
