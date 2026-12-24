-- HealKit's ready recipe (Tools/addon-kit/addons/HealKit.md) and /cine debug
-- healkit (dev copy only; ledger Tools/tests/healkit.md): what the addon kit
-- can't reach in Support/HealKit.lua.
--   solo/back  HealKit alone for the run (a Reload click each)
--   found      each of its holders fades by the row it should
--   hide       every holder hidden by its row and back, the ones that need a
--              raid, a focus or a pet shown by the test
--   icons      its cooldown icons found, hidden and back (they set their own
--              alpha every frame)
--   vision     Heal Vision stands aside, and not with the game's frames kept;
--              what the game's party frame reads while HealKit hides it
--   fight      its party frames hidden and back in a fight, nothing blocked
--   hovergroup a Hover Group holding the Party frames row comes up with the mouse on
--              a HealKit party frame; HealKitAnchor added by hand is dropped, the row said
-- Yours: two Reload clicks and one fight.
-- Into CinematicDB.healkitSupportTestLog.
local _, ns = ...
local Kit = ns.TestKit
local ADDON = "HealKit"
-- Holder, the group it should fade in, the row that hides it.
local HOLDERS = {
	{ "HealKitParty", "party", "party" },
	{ "HealKitPets", "party", "party" },
	{ "HealKitRaid", "raidplayers", "raidplayers" },
	{ "HealKitRaidPets", "raidpets", "raidpets" },
	{ "HealKitTarget", "addon:healkitTarget", "addon:healkitTarget" },
	{ "HealKitTot", "addon:healkitTot", "addon:healkitTot" },
	{ "HealKitFocus", "addon:healkitFocus", "addon:healkitFocus" },
	{ "HealKitFocusTot", "addon:healkitFocusTot", "addon:healkitFocusTot" },
	{ "HealKitSpot", "addon:healkitTanks", "addon:healkitTanks" },
	{ "HealKitBuffButton", "addon:healkitBuff", "addon:healkitBuff" },
}
local ICONS = "addon:healkitCooldowns"
-- Its extras on, and its cooldown icons up all the time.
local WANT = { showFrames = "always", targetFrame = "above", totFrame = "beside", focusFrame = "beside",
	focusTotFrame = "beside", spotFrame = "tanks", cooldowns = "frames", cooldownsShow = "always", keepBlizzard = false }

local function Settings()
	local db = rawget(_G, "HealKitDB")
	return type(db) == "table" and db or nil
end
local function Entry(frame)
	for _, entry in ipairs(ns.managed) do
		if entry.frame == frame then return entry end
	end
end

-- Its settings are private, its saved table is the live one: hiding and
-- showing its frames with its own command lays them all out again.
local function Apply()
	if InCombatLockdown() or not SlashCmdList.HEALKIT then return false end
	SlashCmdList.HEALKIT("toggle")
	SlashCmdList.HEALKIT("toggle")
	return true
end
-- What it was is kept in our saved settings: it outlives the Reload click.
local function Want()
	local db = Settings()
	if not db then return false end
	if not CinematicDB.healkitSupportWas then
		local was = {}
		for key in pairs(WANT) do was[key] = db[key] == nil and "unset" or db[key] end
		CinematicDB.healkitSupportWas = was
	end
	for key, value in pairs(WANT) do db[key] = value end
	return true
end
local function GiveBack()
	local was, db = CinematicDB.healkitSupportWas, Settings()
	if not (was and db) then return nil end
	for key, value in pairs(was) do
		if value == "unset" then db[key] = nil else db[key] = value end
	end
	CinematicDB.healkitSupportWas = nil
	Apply()
	return "HealKit's settings"
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "its party frame of you up, its extra frames and cooldown icons on",
	ready = function()
		local party, db = rawget(_G, "HealKitParty"), Settings()
		if type(party) ~= "table" or not db then return false, "its frames aren't made yet" end
		for key, value in pairs(WANT) do
			if db[key] ~= value then return false, "its setting " .. key .. " is " .. tostring(db[key]) end
		end
		if not ns.Flag(party:IsVisible()) then return false, "its party frames aren't up (a raid, or hidden by its key)" end
		return true
	end,
	make = function(r)
		Want()
		local char = rawget(_G, "HealKitCharDB")
		if type(char) == "table" and char.framesHidden and not InCombatLockdown() then
			r:Log("its frames were hidden by its own key: shown for the test")
			CinematicDB.healkitSupportHidden = true
			SlashCmdList.HEALKIT("toggle")
		end
		Apply()
		r:Sleep(1)
	end,
	putBack = function()
		if CinematicDB.healkitSupportHidden and not InCombatLockdown() and SlashCmdList.HEALKIT then
			CinematicDB.healkitSupportHidden = nil
			SlashCmdList.HEALKIT("toggle")
		end
		return GiveBack()
	end,
	guide = {
		"Leave your raid, if you're in one",
		"Type /kit toggle if its frames are hidden",
	},
})

-- (Its own rows can start out left alone, as any newly supported addon's: on
-- for the run. The party and raid rows are yours, as you have them.)
local function Ready(r)
	if not ns.AddonUp(ADDON) then r:Skip("HealKit isn't loaded") return false end
	if not r:AddonReady(ADDON) then return false end
	local on = ns.db.addonFrames
	for _, known in ipairs(ns.ADDON_FRAMES) do
		if known.addon == ADDON and on[known.key] ~= true then
			r:Keep("row:" .. known.key, on[known.key] == nil and "unset" or on[known.key])
			on[known.key] = true
		end
	end
	ns.BumpSettings()
	ns.BuildManagedList()
	return true
end

local function Force(r, key, state)
	local force = ns.db.frameForce
	if not force then
		force = {}
		ns.db.frameForce = force
	end
	r:Keep("force:" .. key, force[key] == nil and "unset" or force[key])
	force[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end
local function Plain(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end
-- Waits up to 4 s for the frame's alpha to get there; what it was last.
local function Settle(r, frame, want)
	local alpha
	for _ = 1, 40 do
		alpha = Plain(frame:GetAlpha())
		if alpha and math.abs(alpha - want) < 0.02 then return true, alpha end
		r:Sleep(0.1)
	end
	return false, alpha
end

local function Found(r)
	if not Ready(r) then return end
	ns.BuildManagedList()
	for _, each in ipairs(HOLDERS) do
		local frame = rawget(_G, each[1])
		local entry = type(frame) == "table" and Entry(frame)
		r:Verdict(entry and entry.group == each[2], ("%s fades in %s (%s)"):format(each[1], each[2],
			entry and tostring(entry.group) or type(frame) == "table" and "not faded" or "not made"))
	end
end

local function Hide(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight: the test can't show its other frames") end
	-- (Shown by the test: out of a fight a holder can be. Its state driver
	-- takes it back at the next change of target, group or fight.)
	local shown = {}
	for _, each in ipairs(HOLDERS) do
		local frame = rawget(_G, each[1])
		if type(frame) == "table" and not ns.Flag(frame:IsShown()) then
			frame:Show()
			shown[#shown + 1] = frame
		end
	end
	ns.BuildManagedList()
	r:Sleep(1)
	r:Shot("HealKit up", { before = 0.3 })
	local rows = {}
	for _, each in ipairs(HOLDERS) do
		if not rows[each[3]] then rows[each[3]] = true Force(r, each[3], "hide") end
	end
	for _, each in ipairs(HOLDERS) do
		local frame = rawget(_G, each[1])
		if type(frame) == "table" then
			local ok, alpha = Settle(r, frame, 0)
			r:Verdict(ok, ("%s hidden by its row (%s, shown %s)"):format(each[1], tostring(alpha), tostring(ns.Flag(frame:IsShown()))))
		end
	end
	r:Shot("HealKit hidden", { before = 0.3 })
	r:Sleep(3)
	for _, each in ipairs(HOLDERS) do
		local frame = rawget(_G, each[1])
		local alpha = type(frame) == "table" and Plain(frame:GetAlpha())
		if alpha ~= 0 and type(frame) == "table" then
			r:Fail(("%s didn't stay hidden (%s)"):format(each[1], tostring(alpha)))
		end
	end
	for key in pairs(rows) do Force(r, key, "show") end
	for _, each in ipairs(HOLDERS) do
		local frame = rawget(_G, each[1])
		if type(frame) == "table" then
			local ok, alpha = Settle(r, frame, 1)
			r:Verdict(ok, ("%s back up (%s)"):format(each[1], tostring(alpha)))
		end
	end
	for key in pairs(rows) do Force(r, key, nil) end
	if not InCombatLockdown() then for _, frame in ipairs(shown) do frame:Hide() end end
	Apply()
end

local function Icons()
	local found = {}
	for _, entry in ipairs(ns.managed) do
		if entry.group == ICONS then found[#found + 1] = entry.frame end
	end
	return found
end
local function CooldownIcons(r)
	if not Ready(r) then return end
	ns.BuildManagedList()
	local icons = Icons()
	if #icons == 0 then
		-- (It looks again after a cast, and at login.)
		r:WaitFor("Cast any spell once", { events = { "UNIT_SPELLCAST_SUCCEEDED" },
			filter = function(_, unit) return unit == "player" end })
		r:Sleep(1.5)
		ns.BuildManagedList()
		icons = Icons()
	end
	if #icons == 0 then return r:Skip("no cooldown icon: this character may have no spell it lists") end
	local up = 0
	for _, icon in ipairs(icons) do if ns.Flag(icon:IsShown()) then up = up + 1 end end
	r:Verdict(up > 0, ("its cooldown icons found by shape: %d, %d shown"):format(#icons, up))
	-- (Who sets an icon's alpha above 0 while it's forced hidden: the first caller's stack, kept.)
	local culprit
	for _, icon in ipairs(icons) do
		if not rawget(icon, "kitHooked") then
			rawset(icon, "kitHooked", true)
			hooksecurefunc(icon, "SetAlpha", function(self, alpha)
				if not culprit and type(alpha) == "number" and alpha > 0.02 and ns.kitIconsHidden then
					culprit = debugstack(2, 4, 0)
				end
			end)
		end
	end
	ns.kitIconsHidden = true
	Force(r, ICONS, "hide")
	r:Sleep(2)
	local most = 0
	for _ = 1, 20 do
		for _, icon in ipairs(icons) do
			if ns.Flag(icon:IsShown()) then most = math.max(most, Plain(icon:GetAlpha()) or 1) end
		end
		r:Sleep(0.1)
	end
	r:Verdict(most < 0.02, ("they stay hidden while it sets their alpha (most %.2f)"):format(most))
	ns.kitIconsHidden = nil
	if most >= 0.02 then
		r:Log("first SetAlpha above 0 while forced hidden: " .. tostring(culprit and culprit:gsub("\n", " | ") or "none seen"))
		for _, entry in ipairs(ns.managed) do
			if entry.group == ICONS then
				local ok, _, status, reasons = pcall(ns.WhyExplainForTest, entry)
				local lines = {}
				for _, reason in ipairs(ok and reasons or {}) do lines[#lines + 1] = tostring(reason.text) end
				r:Log("inspect: " .. tostring(status) .. ": " .. table.concat(lines, "; "))
				break
			end
		end
		for _, icon in ipairs(icons) do
			local entry = Entry(icon)
			r:Log(("icon: shown %s, alpha %s, its entry %s (group %s, alpha %s, hooked %s)"):format(
				tostring(ns.Flag(icon:IsShown())), tostring(Plain(icon:GetAlpha())), tostring(entry ~= nil),
				tostring(entry and entry.group), tostring(entry and Plain(entry.alpha)), tostring(entry and entry.hookAlpha)))
		end
	end
	r:Shot("cooldown icons hidden", { before = 0.3 })
	Force(r, ICONS, nil)
	r:Sleep(2)
	local least = 1
	for _, icon in ipairs(icons) do
		if ns.Flag(icon:IsShown()) then least = math.min(least, Plain(icon:GetAlpha()) or 0) end
	end
	r:Verdict(least > 0.4, ("and come back at its own strength (%.2f; 0.45 cooling, 1 ready)"):format(least))
end

local function Vision(r)
	if not Ready(r) then return end
	local row
	for _, each in ipairs(ns.CONFLICTS) do
		if each.addon == ADDON and each.key == "healVisionFrames" then row = each end
	end
	if not r:Verdict(row ~= nil, "its Addon Conflicts row is in") and not row then return end
	local pick = ns.ConflictPick(row)
	r:Verdict((ns.FeatureYieldedTo("healVisionFrames") == ADDON) == (pick == "theirs"),
		"Heal Vision stands aside on group frames only with Theirs (pick: " .. pick .. ")")
	local db = Settings()
	db.keepBlizzard = true
	r:Verdict(ns.FeatureYieldedTo("healVisionFrames") == nil, "not with the game's group frames kept")
	db.keepBlizzard = false
	-- Heal Vision on its own frames (the pick's default is Both): yours, solo,
	-- at full health, faded out whole, its own range fade part left alone.
	if pick == "both" then
		local cell = _G.HealKitParty1
		if type(cell) == "table" then
			local content = rawget(cell, "content")
			local before = content and Plain(content:GetAlpha())
			r:Set("handleHealVision", true)
			r:Set("healVision", true) -- (its row's Always)
			ns.db.frameRules = ns.db.frameRules or {}
			r:Keep("rule", ns.db.frameRules.healVision)
			ns.db.frameRules.healVision = "not dead"
			ns.ApplyHealVisionFrames()
			r:Sleep(1.5)
			local member = ns.HealVisionMembers()[cell]
			r:Verdict(member ~= nil and member.cell == true, "Heal Vision fades its party frame (you, solo)")
			-- (Its alpha is a secret in game, from the health curve: the rule it
			-- went by says Heal Vision owns it, the shot shows it faded.)
			local rule = ns.HealVisionWhy and ns.HealVisionWhy(cell)
			r:Verdict(rule == "health", "Heal Vision owns it by health (rule: " .. tostring(rule) .. ")")
			local now = content and Plain(content:GetAlpha())
			r:Log(("its content part's alpha: before %s, after %s"):format(tostring(before), tostring(now)))
			r:Verdict(not content or now == before or (before ~= nil and now == nil),
				("its own range fade part left alone (before %s, after %s)"):format(tostring(before), tostring(now)))
			r:Shot("Heal Vision on HealKit, full health", { before = 0.3 })
			-- (The rule and the settings are put back by the kit, r:Keep and r:Set.)
		else
			r:Skip("HealKitParty1 isn't made")
		end
	end
	for _, name in ipairs({ "PartyFrame", "CompactRaidFrameContainer" }) do
		local frame = _G[name]
		if type(frame) == "table" then
			local entry = Entry(frame)
			r:Fields(name .. " while HealKit hides it", {
				shown = function() return frame:IsShown() end,
				visible = function() return frame:IsVisible() end,
				alpha = function() return frame:GetAlpha() end,
				filtered = function() return frame:IsRolesetFiltered() end,
				faded = function() return entry and entry.group or "no" end,
			})
		end
	end
end

local function Fight(r)
	if not Ready(r) then return end
	local frame = _G.HealKitParty
	local _, before = Kit.Counts()
	if not InCombatLockdown() then
		r:WaitFor("Hit any easy mob once, then keep fighting about 10 s", { events = { "PLAYER_REGEN_DISABLED" } })
		r:Sleep(0.5)
	end
	Force(r, "party", "hide")
	local ok, alpha = Settle(r, frame, 0)
	r:Verdict(ok and InCombatLockdown(), ("its party frames hide in a fight (%s, still fighting %s)"):format(tostring(alpha),
		tostring(InCombatLockdown())))
	r:Shot("hidden in the fight", { before = 0.3 })
	Force(r, "party", "show")
	ok, alpha = Settle(r, frame, 1)
	r:Verdict(ok, ("and come back (%s, still fighting %s)"):format(tostring(alpha), tostring(InCombatLockdown())))
	Force(r, "party", nil)
	local _, after = Kit.Counts()
	r:Verdict(after == before, ("nothing blocked (%d)"):format(after - before))
	if InCombatLockdown() then
		r:WaitFor("Finish the fight", { check = function() return not InCombatLockdown() end })
	end
end

-- A Hover Group holding the Party frames row comes up with the mouse on a HealKit
-- party frame, and the holder HealKitAnchor, added by hand, is dropped with a line
-- naming the row (B92, 2026-12-18). Your one action: the mouse on a HealKit party frame.
local function HoverGroup(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight") end
	-- (The holder added by hand, as the player's: dropped, and the row said.)
	local anchor = rawget(_G, "HealKitAnchor")
	if type(anchor) == "table" then
		local was = ns.db.extraFrames
		local copy = {}
		for key, value in pairs(was) do copy[key] = value end
		copy.HealKitAnchor = true
		r:Set("extraFrames", copy)
		ns.PruneBuiltInExtras()
		r:Verdict(not ns.db.extraFrames.HealKitAnchor, "HealKitAnchor added by hand is dropped")
		local held = ns.HeldBuiltIn(anchor)
		local said = ns.HeldRowMessage("HealKitAnchor", held)
		r:Log("the line: " .. tostring(said))
		r:Verdict(type(said) == "string" and said:find("row:party", 1, true) ~= nil, "the line names the Party frames row")
		-- (The Hover Groups picker: picking it adds this row in its place.)
		r:Verdict(ns.HeldMemberRow("HealKitAnchor") == "party", "the picker would add the Party frames row for it ("
			.. tostring(ns.HeldMemberRow("HealKitAnchor")) .. ")")
		-- (Not UIParent: it holds every faded frame. q60bf's test bug.)
		r:Verdict(ns.HeldMemberRow("WorldFrame") == nil, "and no row for a frame that holds none ("
			.. tostring(ns.HeldMemberRow("WorldFrame")) .. ")")
	else
		r:Log("no HealKitAnchor frame here: the drop isn't judged")
	end
	-- (q816d: the "Two versions of the same thing" card sat over the screen, no pick made
	-- with HealKit alone. Picked Both for the run, put back below.)
	for _, each in ipairs(ns.CONFLICTS) do
		if each.addon == ADDON and each.key == "healVisionFrames" and not ns.db.conflictPicks[each.id] then
			r:Keep("pick:" .. each.id, "unset")
			ns.SetConflictPick(each, "both")
		end
	end
	r:Set("mouseover", true)
	r:Set("mouseoverHold", 1)
	r:Set("hoverGroups", { { name = "HealKit hover", members = { "party", "minimap" }, triggers = {} } })
	r.cineAllowed = true
	if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r:Sleep(3)
	local function Alpha(row)
		local best = 0
		for _, entry in ipairs(ns.managed or {}) do
			if (entry.row or ns.HoverRowFor(entry)) == row then
				local okS, shown = pcall(entry.frame.IsShown, entry.frame)
				local okA, alpha = pcall(entry.frame.GetEffectiveAlpha, entry.frame)
				if okS and shown and okA and type(alpha) == "number" and not (issecretvalue and issecretvalue(alpha)) then
					best = math.max(best, alpha)
				end
			end
		end
		return best
	end
	local function OnParty()
		for _, entry in ipairs(ns.managed or {}) do
			if entry.group == "party" and rawget(_G, "HealKitParty") == entry.frame and ns.IsEntryHovered(entry) then return true end
		end
		return false
	end
	r:Log(("before: minimap %.2f"):format(Alpha("minimap")))
	r:WaitFor("Put the mouse on one of HealKit's party frames and leave it there.", { check = OnParty })
	local start, top, topParty = GetTime(), 0, 0
	local focus = GetMouseFoci and GetMouseFoci()[1]
	r:Log(("mouse on: %s, parent %s; party row alpha %.2f"):format(focus and tostring(focus:GetName()) or "?",
		focus and focus:GetParent() and tostring(focus:GetParent():GetName()) or "?", Alpha("party")))
	r:WaitFor("Leave the mouse there.", { seconds = 4, handsOff = true, check = function()
		top = math.max(top, Alpha("minimap"))
		topParty = math.max(topParty, Alpha("party"))
		return GetTime() - start >= 4
	end })
	r:Log(("the mouse on a HealKit party frame: minimap up to %.2f, the Party frames row up to %.2f, still on it %s"):format(
		top, topParty, tostring(OnParty())))
	r:Verdict(top >= 0.9, "the mouse on a HealKit party frame brings up the group's other row")
	r:Shot("the mouse on HealKit's party frame: the group up")
	if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then pcall(Cinematic_ToggleCineMode) end
	r.cineAllowed = nil
end

-- A player's "HealKit no longer fades" (2026-12-19, v2.1.67, HealKit 1.27.0):
-- what CineMode itself does with its party frames, nothing forced. The Party
-- frames row at its defaults: solo they fade; grouped they stay up (Grouped is
-- ticked to start with); Grouped unticked they fade; and with 1.27's portraits.
local PARTY_LISTS = { "cineShow", "combatShow", "calmShow", "quietShow", "camShow", "worldShow", "cityShow",
	"groupShow", "instanceShow", "frameRules", "rowFollow" }
local function PartyRow(r, list, value)
	local copy = {}
	for key, v in pairs(ns.db[list] or {}) do copy[key] = v end
	copy.party = value
	r:Set(list, copy)
end
local function CineFade(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight") end
	local frames = {}
	for _, name in ipairs({ "HealKitParty", "HealKitPets" }) do
		if type(rawget(_G, name)) == "table" then frames[#frames + 1] = { name, rawget(_G, name) } end
	end
	r:Log(("in a group %s, in an instance %s"):format(tostring(IsInGroup()), tostring((IsInInstance()))))
	for _, list in ipairs(PARTY_LISTS) do
		local mine = ns.db[list] and ns.db[list].party
		if mine ~= nil then r:Log(("your Party frames row: %s.party = %s"):format(list, tostring(mine))) end
		PartyRow(r, list, nil)
	end
	Force(r, "party", nil)
	r:Set("mouseover", false)
	r:Set("handleHealVision", false) -- (as the player has it)
	-- (A fight just before would hold the UI up for its Calm Timer.)
	r:Set("calmTime", 1)
	local function Check(want, label)
		ns.BuildManagedList()
		for _, each in ipairs(frames) do
			local ok, alpha
			for _ = 1, 3 do -- (a Calm Timer or the fade itself)
				ok, alpha = Settle(r, each[2], want)
				if ok then break end
			end
			r:Verdict(ok, ("%s: %s at %s"):format(label, each[1], tostring(alpha)))
			local entry = not ok and Entry(each[2])
			if entry then
				local okW, _, status, reasons = pcall(ns.WhyExplainForTest, entry)
				local lines = {}
				for _, reason in ipairs(okW and reasons or {}) do lines[#lines + 1] = tostring(reason.text) end
				r:Log("inspect: " .. tostring(status) .. ": " .. table.concat(lines, "; "))
			elseif not ok then
				r:Log(each[1] .. " isn't faded at all")
			end
		end
	end
	if not ns.TestSteps.Cine(r, true) then return end
	Check(0, "solo in CineMode they fade")
	r:Shot("CineMode, solo: HealKit faded", { before = 0.3 })
	r:Keep("fakeGroup", "unset")
	ns.fakeGroup = "party"
	ns.BumpSettings()
	Check(1, "grouped they stay up (Grouped ticked by default)")
	r:Shot("CineMode, grouped: HealKit up", { before = 0.3 })
	PartyRow(r, "groupShow", false)
	Check(0, "grouped with Grouped unticked they fade")
	ns.fakeGroup = nil
	ns.BumpSettings()
	-- (1.27.0's portraits, a new part of each cell.)
	local db = Settings()
	local was = db.portraits
	r:Keep("portraits", was == nil and "unset" or was)
	PartyRow(r, "groupShow", nil)
	db.portraits = "all"
	Apply()
	r:Sleep(1)
	Check(0, "solo with its portraits on they fade")
	r:Shot("CineMode, portraits on: nothing of HealKit left", { before = 0.3 })
	db.portraits = was
	Apply()
	ns.TestSteps.Cine(r, false)
end

-- A player's "my party frame stays hidden when I pick a target" (2026-12-23,
-- HealKit): the Party frames row at its defaults has no Tar enemy tick, so
-- an enemy targeted out of a fight brings up the player and target frames
-- and not HealKit's party frames; ticked, they come up (Frames.lua
-- ENEMY_SHOW_DEFAULT, IsEnemyShowOn). One real action: the enemy target.
local function TargetShow(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight") end
	local frame = rawget(_G, "HealKitParty")
	if type(frame) ~= "table" then return r:Skip("HealKitParty isn't made") end
	-- (qb153 ran in a dungeon: CineMode stood off there, HealKitParty sat at 1 in
	-- both states and the run proved nothing.)
	if IsInInstance() then
		return r:Skip("you're in an instance (CineMode exits there): stand in the open world, with an enemy near")
	end
	for _, list in ipairs(PARTY_LISTS) do PartyRow(r, list, nil) end
	PartyRow(r, "enemyShow", nil)
	PartyRow(r, "friendlyShow", nil)
	PartyRow(r, "groupShow", false) -- (a group would hold them up)
	Force(r, "party", nil)
	r:Keep("fakeGroup", "unset")
	ns.fakeGroup = nil
	r:Set("mouseover", false)
	r:Set("handleHealVision", false)
	r:Set("calmTime", 1)
	ns.BumpSettings()
	if not ns.TestSteps.Cine(r, true) then return end
	r:Log("CineMode on: " .. tostring(ns.IsCineModeOn and ns.IsCineModeOn()))
	if ns.IsCineModeOn and not ns.IsCineModeOn() then return r:Skip("CineMode wouldn't come on here: nothing to judge") end
	if not ns.TestSteps.Need(r, "enemyTarget") then return r:Skip("no enemy targeted") end
	r:Log(("in a group %s, ticks as they start: Tar enemy party %s, player %s; Tar friendly party %s"):format(
		tostring(IsInGroup()), tostring(ns.IsEnemyShowOn("party")), tostring(ns.IsEnemyShowOn("player")),
		tostring(ns.IsFriendlyShowOn("party"))))
	r:Verdict(not ns.IsEnemyShowOn("party"), "the Party frames row has no Tar enemy tick to start with")
	local ok, alpha = Settle(r, frame, 0)
	r:Verdict(ok, "an enemy targeted, Party frames row at its defaults: HealKitParty stays faded, at " .. tostring(alpha))
	local player = rawget(_G, "PlayerFrame")
	r:Log("control, the player frame at " .. tostring(player and Plain(player:GetAlpha())))
	r:Shot("an enemy targeted, the party row unticked", { before = 0.3 })
	PartyRow(r, "enemyShow", true)
	ns.BumpSettings()
	ok, alpha = Settle(r, frame, 1)
	r:Verdict(ok, "Tar enemy ticked on the Party frames row: HealKitParty comes up, at " .. tostring(alpha))
	r:Shot("an enemy targeted, Tar enemy ticked on the party row", { before = 0.3 })
	ns.TestSteps.Cine(r, false)
end

-- The In a party card with HealKit on and raid-style party frames (stood in:
-- the game's answer alone is replaced): it reads "Drawn by HealKit" and sets
-- the Party frames row HealKit follows (ns.PartyStandIn).
local raidStyleWas
local function RaidStyleBack()
	if raidStyleWas then ns.RaidStyleParty, raidStyleWas = raidStyleWas, nil end
end
local function Page(r)
	if not Ready(r) then return end
	if InCombatLockdown() then return r:Fail("in a fight") end
	local addon, gameKept = ns.PartyStandIn()
	r:Verdict(addon == ADDON and not gameKept, "HealKit's party frames stand in (" .. tostring(addon) .. ", game's kept "
		.. tostring(gameKept) .. ")")
	raidStyleWas = ns.RaidStyleParty
	ns.RaidStyleParty = function() return true end
	ns.HandleSlash("find row:party")
	r:Sleep(2)
	local seen = {}
	local function Walk(frame, depth)
		if depth > 25 or (frame.IsForbidden and frame:IsForbidden()) then return end
		for _, region in ipairs({ frame:GetRegions() }) do
			if region.GetText and ns.Flag(region:IsVisible()) then
				local text = region:GetText()
				if type(text) == "string" and text:find("^Drawn by") then seen[#seen + 1] = text end
			end
		end
		for _, child in ipairs({ frame:GetChildren() }) do Walk(child, depth + 1) end
	end
	if SettingsPanel then Walk(SettingsPanel, 0) end
	table.sort(seen)
	local said = table.concat(seen, " | ")
	r:Verdict(said:find("Drawn by HealKit", 1, true) ~= nil and ns.GroupFrames.PartyPage() == "party",
		"the card reads: " .. said .. ", its rows " .. ns.GroupFrames.PartyPage())
	r:Shot("the Party tab, HealKit and raid-style party frames", { before = 0.3 })
	RaidStyleBack()
	Kit.CloseSettings()
end

ns.TestKit.Define({
	name = "healkit",
	key = "healkitSupportTest",
	title = "HealKit support",
	about = "its frames fade with their rows, in a fight too, and Heal Vision stands aside",
	needs = "Near an easy mob, not in a raid",
	gamepad = false,
	settings = { "mouseover", "mouseoverHold", "hoverGroups", "extraFrames" },
	files = { "Support/HealKit.lua", "Dev/HealKitSupportTest.lua" },
	context = function() return "HealKit loaded " .. tostring(ns.AddonUp(ADDON)) end,
	putBack = function(extra)
		RaidStyleBack()
		local said = {}
		if extra.fakeGroup then
			ns.fakeGroup = nil
			said[1] = "the group stand-in"
		end
		local db = Settings()
		if extra.portraits ~= nil and db then
			if extra.portraits == "unset" then db.portraits = nil else db.portraits = extra.portraits end
			Apply()
		end
		local force = ns.db.frameForce
		for key, value in pairs(extra) do
			local pick = type(key) == "string" and key:match("^pick:(.+)")
			if pick then
				ns.db.conflictPicks[pick] = value ~= "unset" and value or nil
				said[1] = "its Heal Vision pick"
			end
			local row = type(key) == "string" and key:match("^force:(.+)")
			if row and force then
				if value == "unset" then force[row] = nil else force[row] = value end
				if ns.db.frameForceAt then ns.db.frameForceAt[row] = nil end
				said[1] = "its rows"
			end
			local own = type(key) == "string" and key:match("^row:(.+)")
			if own then
				if value == "unset" then ns.db.addonFrames[own] = nil else ns.db.addonFrames[own] = value end
				said[1] = "its rows"
			end
		end
		ns.BumpSettings()
		ns.BuildManagedList()
		ns.RefreshFrameForce()
		return table.concat(said, ", ")
	end,
	steps = {
		{ key = "solo", title = "HealKit alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("HealKit isn't installed on this client") end
			CinematicDB.healkitSupportSolo = true
			r:WaitFor("Reload, for HealKit alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "found", title = "each frame on its row", handsOff = true, run = Found },
		{ key = "hide", title = "hidden by its row, and back", handsOff = true, seconds = 30, run = Hide },
		{ key = "icons", title = "its cooldown icons", run = CooldownIcons },
		{ key = "vision", title = "Heal Vision stands aside", handsOff = true, run = Vision },
		{ key = "fight", title = "the same in a fight", run = Fight },
		{ key = "hovergroup", title = "a Hover Group with the Party frames row, the mouse on HealKit", run = HoverGroup },
		{ key = "cine", title = "CineMode itself: solo, grouped, portraits", handsOff = true, seconds = 60, run = CineFade },
		{ key = "target", title = "an enemy targeted: the Party frames row's Tar enemy tick", run = TargetShow },
		{ key = "page", title = "the In a party card", handsOff = true, run = Page },
		{ key = "back", title = "your addon list back", run = function(r)
			if not CinematicDB.healkitSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.healkitSupportSolo = nil
			GiveBack()
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
