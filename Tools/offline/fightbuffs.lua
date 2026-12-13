-- A fight's new buffs on WoW Forever (UI/FightBuffs.lua, with Frames.lua's
-- buff peeks): Rejuvenation cast from cat form, which drops the form in the
-- same change, showed nothing (the user, 2026-12-13). Here a stand-in of the
-- game's AuraContainer picks each group's buffs by the filters it was given,
-- as the game's own code does (read in Blizzard_AuraContainer, Forever export
-- 2026-11-23): what's drawn after each change is checked. Also: no container
-- (retail), or one that errors, leaves the old way.
--   python -I Tools/offline/run.py Tools/offline/fightbuffs.lua [old]
-- "old" runs it without the display: the case above must fail there.
-- luacheck: push ignore 111 112 113 121 122 142 143
local OLD = arg and arg[1] == "old"
local fails, checks = 0, 0
local function Check(ok, what)
	checks = checks + 1
	if not ok then fails = fails + 1 end
	if not ok or os.getenv("FB_VERBOSE") then print((ok and "  ok   " or "  FAIL ") .. what) end
end

local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end })
local SPELLS = { -- id -> name, picture, attack
	[3627] = { "Rejuvenation", 136081 }, [768] = { "Cat Form", 132115 }, [8914] = { "Thorns", 136104 },
	[5232] = { "Mark of the Wild", 136078 }, [24932] = { "Leader of the Pack", 136112 },
	[16870] = { "Clearcasting", 136170 }, [8925] = { "Moonfire", 136096, true }, [9001] = { "Barkskin", 136097 },
	[9002] = { "Barkskin", 136097 }, [139] = { "Renew", 135953 }, [2479] = { "Honorless Target", 1 },
	[77] = { "Campfire Nearby", 2 }, [740] = { "Tranquility", 3 }, [8941] = { "Regrowth", 136085 },
	[22812] = { "Nature's Grasp", 4 }, [29166] = { "Innervate", 5 },
}

local function World(client, mode)
	local W = { now = 1000, fighting = false, queue = {}, buffs = {}, lastID = 100, calls = 0 }
	local function MakeContainer()
		local C = { slots = {}, enabled = false }
		function C:SetUnit(unit) self.unit = unit end
		function C:SetAllPoints() end
		function C:SetEnabled(on) self.enabled = on end
		function C:AddAuraGroup(key, filter, options)
			if mode == "errors" then error("no such group") end
			local frames = {}
			for i = 1, 10 do
				frames[i] = setmetatable({}, { __index = function(_, name)
					return function()
						if W.fighting then error("Attempt to access forbidden object") end
						local region = setmetatable({}, { __index = function() return function() end end })
						if name:find("^Create") then return region end
					end
				end })
				options.initializeFrame(frames[i])
			end
			self.slots[#self.slots + 1] = { key = key, on = true, filter = filter, frames = frames, most = options.maxFrameCount,
				newest = options.sortDirection == 1, candidates = options.candidateFilters or {}, index = #self.slots + 1 }
		end
		local function Group(self, key)
			for _, group in ipairs(self.slots) do if group.key == key then return group end end
			error("no group " .. tostring(key))
		end
		function C:ClearAllPoints() end
		function C:SetPoint() end
		function C:SetFlowLayoutAxis(axis) assert(axis) end
		function C:SetFlowLayoutAnchorPoint(point) assert(type(point) == "string") end
		function C:SetFlowLayoutGrowthDirection(h, v) assert(h and v) end
		function C:SetAuraGroupLayout(key, layout) Group(self, key).index = layout.layoutIndex end
		function C:GetAuraGroupFrameCount(key) return #Group(self, key).frames end
		function C:GetAuraGroupFrame(key, index) return Group(self, key).frames[index] end
		function C:SetAuraGroupEnabled(key, on) assert(type(on) == "boolean") W.calls = W.calls + 1 Group(self, key).on = on end
		function C:SetAuraGroupMaxFrameCount(key, most) W.calls = W.calls + 1 Group(self, key).most = most end
		function C:SetAuraGroupCandidateFilters(key, filters)
			W.calls = W.calls + 1
			if mode == "breaks" and W.fighting then error("blocked") end
			local copy = {}
			for k, v in pairs(filters) do
				if type(v) == "table" then local t = {} for id in pairs(v) do t[id] = true end v = t end
				copy[k] = v
			end
			Group(self, key).candidates = copy
		end
		W.container = C
		return C
	end
	local ns, wow = dofile("Tools/offline/load.lua")(client, mode == "kit" and "CinematicDev.toc" or nil, function()
		GetTime = function() return W.now end
		InCombatLockdown = function() return W.fighting end
		UnitAffectingCombat = function() return W.fighting end
		UnitOnTaxi = function() return false end
		UnitIsUnit = function(a, b) return a == b end
		issecretvalue = function(v) return type(v) == "table" and rawequal(v, SECRET) end
		C_Timer.After = function(_, fn) W.queue[#W.queue + 1] = fn end
		C_Spell = C_Spell or {}
		C_Spell.GetSpellTexture = function(id) return SPELLS[id] and SPELLS[id][2] end
		C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end
		C_Spell.IsSpellHarmful = function(id) return SPELLS[id] and SPELLS[id][3] or false end
		C_Spell.IsSpellHelpful = function(id) return not (SPELLS[id] and SPELLS[id][3]) end
		C_UnitAuras = C_UnitAuras or {}
		C_UnitAuras.GetAuraDataByIndex = function(_, i, filter)
			if W.fighting then error("secret while tainted") end
			local b = filter == "HELPFUL" and W.buffs[i]
			return b and { spellId = b.id, name = SPELLS[b.id][1], icon = SPELLS[b.id][2], sourceUnit = b.from or "player",
				duration = b.lasts or 0, expirationTime = b.ends or 0, auraInstanceID = b.instance, applications = 0, isHarmful = false } or nil
		end
		AuraContainerSortMethod = { AuraInstanceIDOnly = 8 }
		AuraContainerSortDirection = { Normal = 0, Reverse = 1 }
		AnchorUtil = { FlowLayoutAxis = { Horizontal = 0, Vertical = 1 }, FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
		local make = CreateFrame
		CreateFrame = function(kind, ...)
			if kind == "AuraContainer" then return MakeContainer() end
			return make(kind, ...)
		end
	end)
	local buttons = {}
	for i = 1, 12 do
		local b = { buttonInfo = { auraType = "Buff", index = i } }
		b.Duration = { IsShown = function() return b.timer end, GetText = function() return SECRET end }
		b.IsShown = function() return b.shown end
		b.GetAlpha = function() return 1 end
		b.GetName = function() end
		b.GetRegions = function() end
		b.GetChildren = function() end
		buttons[i] = b
	end
	BuffFrame = setmetatable({ auraFrames = buttons }, { __index = _G.BuffFrame })
	W.ns, W.wow = ns, wow
	function W.Run() local q = W.queue W.queue = {} for _, fn in ipairs(q) do fn() end end
	local function Draw()
		for i, b in ipairs(buttons) do
			local a = W.buffs[i]
			b.shown = a ~= nil
			if a then
				b.timer = a.lasts ~= nil
				b.buttonInfo.texture = W.fighting and SECRET or SPELLS[a.id][2]
				b.buttonInfo.expirationTime = W.fighting and SECRET or (a.ends or 0)
				b.buttonInfo.duration = W.fighting and SECRET or (a.lasts or 0)
			end
		end
	end
	-- One change of your auras: spells gone, buffs come ({ id, lasts, from }), refreshed.
	function W.Change(gone, come, refreshed)
		local info = {}
		for _, id in ipairs(gone or {}) do
			for i = #W.buffs, 1, -1 do
				if W.buffs[i].id == id then table.remove(W.buffs, i) info.removedAuraInstanceIDs = {} end
			end
		end
		for _, c in ipairs(come or {}) do
			W.lastID = W.lastID + 1
			local new = { id = c[1], lasts = c[2], ends = c[2] and W.now + c[2], from = c[3], instance = W.lastID }
			-- (Your own first, others' after: as Forever lists them.)
			local at = #W.buffs + 1
			if not c[3] then while at > 1 and W.buffs[at - 1].from do at = at - 1 end end
			table.insert(W.buffs, at, new)
			info.addedAuras = info.addedAuras or {}
			table.insert(info.addedAuras, { spellId = c[1], name = SPELLS[c[1]][1], icon = SPELLS[c[1]][2], sourceUnit = c[3] or "player",
				duration = c[2] or 0, expirationTime = new.ends or 0, auraInstanceID = new.instance, applications = 0, isHarmful = false })
		end
		for _, id in ipairs(refreshed or {}) do
			for _, b in ipairs(W.buffs) do if b.id == id then b.ends = W.now + b.lasts end end
			info.updatedAuraInstanceIDs = {}
		end
		if W.fighting then for k in pairs(info) do info[k] = SECRET end end
		Draw()
		wow.Fire("UNIT_AURA", "player", info)
		W.Run()
	end
	function W.Cast(id) wow.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", id) end
	function W.Fight(on)
		if on then wow.Fire("PLAYER_REGEN_DISABLED") end
		W.fighting = on
		Draw()
		if not on then wow.Fire("PLAYER_REGEN_ENABLED") end
		W.Run()
	end
	-- Time on: the buffs that run out go, then a pass of the peek.
	function W.Wait(seconds)
		W.now = W.now + seconds
		local gone = {}
		for _, b in ipairs(W.buffs) do if b.ends and b.ends <= W.now then gone[#gone + 1] = b.id end end
		if #gone > 0 then W.Change(gone) end
		W.Pass()
	end
	function W.Pass()
		local peek = W.peekUntil and W.peekUntil > W.now or false
		ns.ShowOnlyNewBuffs(peek)
		local state = ns.FightBuffsState and ns.FightBuffsState()
		local update = state and state.holder and state.holder:IsShown() and state.holder:GetScript("OnUpdate")
		if update then update(state.holder, 0.1) end
	end
	local start = ns.StartBuffPeek
	ns.StartBuffPeek = function(hold, ...)
		W.peekUntil = math.max(W.peekUntil or 0, W.now + hold)
		return start(hold, ...)
	end
	-- What the display draws now, the row's start first.
	function W.Drawn()
		W.Pass()
		local state = ns.FightBuffsState and ns.FightBuffsState()
		if not (state and state.holder and state.holder:IsShown() and W.container) then return "nothing" end
		local out = {}
		for _, slot in ipairs(W.container.slots) do
			if slot.on then
				local f, fit = slot.candidates, {}
				for _, b in ipairs(W.buffs) do
					if not (f.includeSpellIDs and not f.includeSpellIDs[b.id])
						and not (f.excludeSpellIDs and f.excludeSpellIDs[b.id])
						and not (f.maxDuration and (not b.lasts or b.lasts > f.maxDuration))
						and not (f.isFromPlayerOrPlayerPet ~= nil and (b.from == nil) ~= f.isFromPlayerOrPlayerPet) then
						fit[#fit + 1] = b
					end
				end
				table.sort(fit, function(a, b) if slot.newest then a, b = b, a end return a.instance < b.instance end)
				for i = 1, math.min(#fit, slot.most) do out[#out + 1] = SPELLS[fit[i].id][1] end
			end
		end
		return #out > 0 and table.concat(out, ", ") or "nothing"
	end
	-- What the old way marks as new, by place.
	function W.Marked()
		local out = {}
		for place, untilAt in ipairs(ns.fightNewBuffs) do
			local b = untilAt > W.now and W.buffs[(ns.shownBuffTotal or 0) - place + 1]
			if b then out[#out + 1] = SPELLS[b.id][1] end
		end
		return #out > 0 and table.concat(out, ", ") or "nothing"
	end
	local db = ns.db
	db.handleFrames, db.handleBuffs, db.showInBuffs = true, true, true
	db.buffPeek, db.buffPeekOnlyNew, db.buffPeekAfterCombat, db.buffPeekIgnoreSelf = true, true, false, false
	db.buffPeekShortFull, db.buffPeekShortSeconds, db.buffPeekTime = true, 30, 3
	db.buffPeekIgnore = "2479, Campfire Nearby"
	wow.Fire("PLAYER_ENTERING_WORLD", true, false)
	-- (Every other part's login timers too: what those miss here isn't this test's.)
	for _, fn in ipairs(W.queue) do
		local ok, problem = pcall(fn)
		if not ok and tostring(problem):find("FightBuffs", 1, true) then error(problem) end
	end
	W.queue = {}
	return W
end

-- A druid in cat form, Mark and Thorns up, Rejuvenation cast once before.
local function Druid(client, mode, unseen)
	local W = World(client, mode)
	if OLD then W.ns.FightBuffChange, W.ns.FightBuffsOn = nil, nil end
	W.Change(nil, { { 5232, 1800 }, { 8914, 600 } })
	if not unseen then W.Cast(3627) W.Change(nil, { { 3627, 12 } }) end
	W.Wait(20)
	W.Cast(768) W.Change(nil, { { 768 }, { 24932 } })
	W.Wait(10)
	W.Fight(true)
	W.Wait(1)
	return W
end
local function Shows(W, want, what)
	local got = OLD and W.Marked() or W.Drawn()
	Check(got == want, ("%s: shows %s%s"):format(what, got, got ~= want and " (wanted " .. want .. ")" or ""))
end

print("forever" .. (OLD and " (the old way)" or ""))
local W = Druid("forever")
Shows(W, "nothing", "a fight starts, nothing new")
W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
Shows(W, "Rejuvenation", "Rejuvenation from cat form, one change")
W.Wait(2)
W.Cast(768) W.Change(nil, { { 768 }, { 24932 } })
Shows(W, "Rejuvenation, Cat Form", "back in cat form")
W.Wait(4)
Shows(W, "Rejuvenation", "the usual time over, the short one stays")
W.Cast(8925) W.Change(nil, nil, { 5232 })
Shows(W, "Rejuvenation", "an attack in the moment of another change adds nothing")
W.Wait(7)
Check(W.Drawn():find("Mark", 1, true) == nil, "Rejuvenation over: no old buff in its place (" .. W.Drawn() .. ")")
W.Wait(1)
Shows(W, "nothing", "all over")
W.Change(nil, { { 16870, 15 } })
Shows(W, "Clearcasting", "a proc, no cast")
W.Wait(1) W.Change({ 16870 })
Shows(W, "nothing", "the proc used up: nothing older in its place")
W.Wait(5)
Shows(W, "nothing", "and gone")
W.Change(nil, { { 139, 15, "party1" } })
Shows(W, "Renew", "another player's buff")
W.Cast(3627) W.Change(nil, { { 3627, 12 } })
Shows(W, "Rejuvenation, Renew", "your cast beside it")
W.Wait(4)
Shows(W, "Rejuvenation", "the other one's time over: yours first in the row")
W.Wait(1) W.Cast(3627) W.Change(nil, nil, { 3627 })
W.Wait(11)
Shows(W, "Rejuvenation", "cast again: up for its new full time")
W.Wait(3)
W.Cast(8914) W.Change(nil, nil, { 8914 })
Shows(W, "Thorns", "a long one refreshed")
W.Wait(4)
Check(W.Drawn():find("Thorns", 1, true) == nil, "...only for the usual time (" .. W.Drawn() .. ")")
W.Wait(40)
W.Cast(9001) W.Change(nil, { { 9002, 15 } })
Shows(W, "Barkskin", "a cast whose buff has another ID, never seen before")
W.Wait(40)
local calls = W.calls
for _ = 1, 50 do W.Pass() end
Check(W.calls == calls, "nothing asked of the game while nothing changes")

if not OLD then
	W.Fight(false) W.Wait(10)
	W.Cast(9001) W.Change(nil, { { 9002, 15 } })
	Check(W.ns.FightBuffsState().buffOf[9001] == 9002, "out of fights: a cast's other buff ID learned")
	Check(not W.ns.FightBuffsOn(), "out of fights the display isn't used")
	W.Wait(30) W.Fight(true) W.Wait(1)
	W.Cast(9001) W.Change({ 768, 24932 }, { { 9002, 15 } })
	Shows(W, "Barkskin", "...and asked for by it in the next fight, form dropped")
	W.Wait(1)
	W.Fight(false)
	Shows(W, "Barkskin", "the fight over: it stays for its time")
	W.Wait(3)
	W.Change(nil, { { 740, 10 } })
	Check(not W.ns.FightBuffsOn() and W.ns.newBuffIcons[136097] and W.ns.newBuffIcons[3] and true or false,
		"a new one out of the fight: both by picture")

	-- (As in the game, run q3c2e: no Rejuvenation since the reload. It faded at
	-- 6 s left, its length not known, as Cat Form took the newest's place.)
	W = Druid("forever", nil, true)
	W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
	Shows(W, "Rejuvenation", "never seen since the reload")
	W.Change({ 24932 })
	W.Cast(768) W.Change(nil, { { 768 }, { 24932 } })
	W.Wait(5)
	Shows(W, "Rejuvenation", "...still up 5 s in, back in cat form")
	W.Wait(5)
	Shows(W, "Rejuvenation", "...and 10 s in")
	W.Wait(3)
	Shows(W, "nothing", "...and gone as it ends")

	-- Several at once, none seen since the reload: each in its own place, no
	-- gap, none moving till one ends.
	W = Druid("forever", nil, true)
	W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
	W.Wait(2)
	W.Cast(8941) W.Change(nil, { { 8941, 21 } })
	Shows(W, "Rejuvenation, Regrowth", "a second buff 2 s after the first")
	W.Wait(2)
	Shows(W, "Rejuvenation, Regrowth", "...past the first one's usual time")
	W.Wait(4)
	Shows(W, "Rejuvenation, Regrowth", "...and past both")
	W.Cast(22812) W.Change(nil, { { 22812, 20 } })
	Shows(W, "Rejuvenation, Regrowth, Nature's Grasp", "a third")
	W.Wait(1)
	W.Change(nil, { { 16870, 15 } })
	Shows(W, "Rejuvenation, Regrowth, Nature's Grasp, Clearcasting", "and a proc: four")
	W.Wait(1)
	W.Cast(29166) W.Change(nil, { { 29166, 20 } })
	Shows(W, "Rejuvenation, Regrowth, Nature's Grasp, Innervate, Clearcasting", "and a fifth")
	W = Druid("forever", nil, true)
	W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
	W.Wait(4)
	W.Cast(8941) W.Change(nil, { { 8941, 21 } })
	Shows(W, "Rejuvenation, Regrowth", "a second buff 4 s after the first")
	W.Wait(4)
	Shows(W, "Rejuvenation, Regrowth", "...both stay, in the same places")
	W.Wait(5)
	Check(W.Drawn():find("Regrowth", 1, true), "the first ran out: the second stays (" .. W.Drawn() .. ")")
	W = Druid("forever", nil, true)
	W.Change(nil, { { 139, 15, "party1" }, { 8941, 21, "party1" } })
	Shows(W, "Regrowth, Renew", "two from others in one change")
	W = Druid("forever", nil, true)
	W.Change(nil, { { 139, 15, "party1" } })
	W.Wait(1)
	W.Change(nil, { { 16870, 15 } })
	Shows(W, "Clearcasting, Renew", "two procs a second apart")
	W.Wait(2.5)
	Shows(W, "Clearcasting", "...each for its own time")
	-- (As in the game, run qeaa8: Regrowth, then cat form before the next frame.
	-- Only the last cast was kept, so Regrowth went after 3 s.)
	W = Druid("forever", nil, true)
	W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
	W.Wait(3.5)
	W.Cast(8941) W.Cast(768) W.Change(nil, { { 8941, 21 }, { 768 }, { 24932 } })
	Shows(W, "Rejuvenation, Regrowth, Cat Form", "two casts in one moment")
	W.Wait(4)
	Shows(W, "Rejuvenation, Regrowth", "...the short ones stay")
	W.Wait(5)
	Shows(W, "Regrowth", "...the second after the first ran out")
	W.Wait(13)
	Shows(W, "nothing", "...till it runs out too")

	W = Druid("forever")
	W.ns.db.buffPeekIgnore = "Rejuvenation, 16870"
	W.Cast(3627) W.Change({ 768, 24932 }, { { 3627, 12 } })
	Shows(W, "nothing", "ignored by name")
	W.Change(nil, { { 16870, 15 } })
	Check(W.Drawn():find("Clearcasting", 1, true) == nil, "ignored by ID (" .. W.Drawn() .. ")")

	W = Druid("forever")
	W.ns.db.buffPeekIgnoreSelf = true
	W.Cast(3627) W.Change(nil, { { 3627, 12 } })
	Shows(W, "nothing", "Not ones you cast on yourself: yours")
	W.Wait(1)
	W.Change(nil, { { 139, 15, "party1" } })
	Shows(W, "Renew", "...another's")

	W = World("forever")
	W.Change(nil, { { 5232, 1800 } })
	W.Wait(10)
	W.Cast(3627) W.Change(nil, { { 3627, 12 } })
	W.now = W.now + 0.2
	W.Fight(true)
	Shows(W, "Rejuvenation", "cast as the fight starts: goes on in it")

	-- (Regrowth on the way to the pull: dropped as the fight started, the box
	-- "Keep ones lasting less than up until they run out" or not.)
	for _, keep in ipairs({ true, false }) do
		W = World("forever")
		W.ns.db.buffPeekShortFull = keep
		W.Change(nil, { { 5232, 1800 } })
		W.Wait(10)
		W.Cast(8941) W.Change(nil, { { 8941, 21 } })
		W.Wait(1)
		W.Change(nil, { { 8914, 600 } })
		local left = (W.ns.newBuffIcons[136085] or 0) - W.now
		Check(math.abs(left - (keep and 20 or 2)) < 0.1, ("out of a fight, kept till it ends %s: %.1f s left"):format(tostring(keep), left))
		W.Wait(5)
		W.Fight(true)
		Shows(W, keep and "Regrowth" or "nothing", "cast 6 s before the pull, kept till it ends " .. tostring(keep))
		W.Wait(2)
		W.Cast(3627) W.Change(nil, { { 3627, 12 } })
		Shows(W, keep and "Regrowth, Rejuvenation" or "Rejuvenation", "...and one in the fight")
		W.Wait(8)
		if keep then
			Shows(W, "Regrowth, Rejuvenation", "...both up")
			W.Fight(false)
			W.Wait(3)
			Shows(W, "Regrowth, Rejuvenation", "...the fight over, both go on")
		end
	end

	W = Druid("forever")
	W.ns.db.buffPeekOnlyNew = false
	W.Cast(3627) W.Change(nil, { { 3627, 12 } })
	Shows(W, "nothing", "Just the new one off: not used")

	for _, mode in ipairs({ "errors", "breaks" }) do
		W = Druid("forever", mode)
		W.Cast(3627) W.Change(nil, { { 3627, 12 } })
		Check(W.ns.FightBuffsState().failed and W.Marked() == "Rejuvenation", mode .. ": the old way takes over (" .. W.Marked() .. ")")
	end

	print("retail")
	W = World("retail")
	Check(W.ns.FightBuffChange == nil and W.container == nil, "no display there")
end
-- The in-game test (Dev/FightBuffsTest.lua) through the kit, pretend time.
if not OLD then
	print("the kit test")
	W = World("forever", "kit")
	local ns, timers, tickers = W.ns, {}, {}
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = W.now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = W.now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	debugprofilestop = function() return 0 end
	UnitExists = function(unit) return unit == "player" end
	UnitIsDeadOrGhost = function() return false end
	GetShapeshiftForm = function() return 0 end
	Screenshot = function() end
	C_Spell.GetSpellInfo = function(name) return { spellID = 1, name = name } end
	SPELLS[774], SPELLS[8936] = { "Rejuvenation", 136081 }, { "Regrowth", 136085 }
	ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
	ns.lastCinematic = true
	W.Change(nil, { { 5232, 1800 }, { 8914, 600 }, { 768 }, { 24932 } })
	ns.HandleSlash("debug fightbuffs")
	local early, pulled, second, over
	local ended = {}
	for _ = 1, 4000 do
		W.now = W.now + 0.05
		local due = {}
		for i = #timers, 1, -1 do if timers[i].at <= W.now then due[#due + 1] = table.remove(timers, i) end end
		for i = #due, 1, -1 do due[i].fn() end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= W.now then t.next = W.now + t.every t.fn(t) end
		end
		W.Pass()
		local run = ns.TestKit.Running()
		if not run then break end
		local key = run.step and run.step.key
		if key == "fight" and run.waiting and not early then
			early = W.now
			W.Cast(3627)
			W.Change({ 768, 24932 }, { { 3627, 12 } })
		elseif early and not pulled and W.now > early + 3 then
			pulled = early
			W.Fight(true)
		elseif pulled and not second and W.now > pulled + 5 then
			second = W.now
			W.Cast(8941) W.Cast(768) W.Change(nil, { { 8941, 21 }, { 768 }, { 24932 } })
		elseif pulled and not ended[3627] and W.now > pulled + 12 then
			ended[3627] = true
			W.Change({ 3627 })
		elseif pulled and not ended[8941] and second and W.now > second + 21 then
			ended[8941] = true
			W.Change({ 8941 })
		elseif pulled and not over and tostring(run.asked):find("^Done") then
			over = true
			W.fighting = false
		end
	end
	local log = CinematicDB.fightBuffsTestLog or {}
	local bad, done = {}, false
	for _, line in ipairs(log) do
		if os.getenv("FB_LOG") then print("   " .. line) end
		if line:find("FAIL", 1, true) or line:find("Lua error", 1, true) then bad[#bad + 1] = line end
		if line:find("DONE: ", 1, true) then done = true end
	end
	Check(pulled and over, "its fight started and ended")
	Check(done, "it ran to its end")
	Check(#bad <= (done and 1 or 0) and not (bad[1] and not bad[1]:find("0 FAIL", 1, true)), "no FAIL: " .. table.concat(bad, " | "))
end
-- luacheck: pop
print(("%d checks, %d failed"):format(checks, fails))
os.exit(fails > 0 and 1 or 0)
