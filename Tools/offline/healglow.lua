-- Heal Vision's three additions of 2026-12-25 on a stand-in raid-style party (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/healglow.lua < /dev/null
-- Off, as they start: no glow made, no heal events listened to, every member's alpha as before. Critical glow: up by the
-- member's own health, a hidden one's too, off over the line, for the dead, the offline and the far away, with the page
-- off; one made a member, kept. You always shown: you in full, no one else. Count heals on the way: a member a heal
-- takes past their line hides, one it doesn't stays, nothing changes at Always or Never, one calculator a line, and the
-- event's listened to only while it's on. PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	CinematicDB, CinematicCharDB = nil, nil -- (each client a new install: the last one's settings gone)
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	if not ns.ApplyHealVisionFrames then
		Check("Visions loaded", false)
		return
	end
	local now = 100
	local timers, tickers = {}, {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
	local function Advance(seconds)
		local stop = now + seconds
		while now < stop do
			now = now + 0.1
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do pcall(due[i].fn) end
			for _, t in ipairs(tickers) do
				if not t.cancelled and t.next <= now then
					t.next = now + t.every
					pcall(t.fn, t)
				end
			end
		end
	end
	Screenshot = function() end
	ns.IsCineModeOn = function() return false end
	ns.PadTestBox = function() end
	ns.PadTestBoxHide = function() end
	IsInGroup = function() return true end
	IsInRaid = function() return false end
	UnitExists = function() return true end
	UnitIsConnected = function() return true end
	UnitIsDeadOrGhost = function() return false end
	UnitIsUnit = function(a, b) return a == b end
	UnitInRange = function() return true, true end
	UnitHealthPercent = function() return 0 end -- (the curve's hidden end, as the game would hand it)
	UnitGroupRolesAssigned = function() return "DAMAGER" end
	local combat = false
	wow.Methods.IsIgnoringParentAlpha = function() return false end -- (the stub's answer is truthy)
	wow.Methods.SetAlpha = function(self, alpha) self._alpha = alpha end -- (the stand-in keeps no alpha)
	wow.Methods.GetAlpha = function(self) return self._alpha or 1 end
	InCombatLockdown = function() return combat end

	-- The party: two members, a reachable debuff icon and a forbidden one each.
	local holder = CreateFrame("Frame", "CompactPartyFrame", UIParent)
	holder:Show()
	local members = {}
	for i = 1, 2 do
		local member = CreateFrame("Button", "CompactPartyFrameMember" .. i, holder)
		member.unit, member.displayedUnit = "party" .. i, "party" .. i
		member:Show()
		member.background = member:CreateTexture()
		member.healthBar = CreateFrame("StatusBar", nil, member)
		local icon = CreateFrame("Button", nil, member)
		member.debuffFrames = { icon }
		local locked = CreateFrame("Frame", nil, member)
		locked.IsForbidden = function() return true end
		-- (Your target's outline: ignores its frame's alpha, the game's XML.)
		local outline = member:CreateTexture()
		outline.IsIgnoringParentAlpha = function() return true end
		-- (No GetEffectiveAlpha on a texture, either client: rule
		-- forever.texture.no-effective-alpha; run q1151 called it.)
		outline.GetEffectiveAlpha = function() error("attempt to call a nil value") end
		outline:Show()
		member.selectionHighlight = outline
		members[i] = { frame = member, icon = icon, locked = locked, outline = outline }
	end
	-- (The effective alpha as the game works it out: a part that ignores its
	-- parent's alpha has its own.)
	wow.Methods.GetEffectiveAlpha = function(self)
		local alpha = self:GetAlpha()
		if self:IsIgnoringParentAlpha() then return alpha end
		local parent = self.GetParent and self:GetParent()
		return parent and parent.GetEffectiveAlpha and alpha * parent:GetEffectiveAlpha() or alpha
	end

	local function State()
		local list = ns.HealVisionMembers()
		local whole, n = 0, 0
		for _, member in pairs(list) do
			n = n + 1
			if member.whole then whole = whole + 1 end
		end
		return n, whole, list
	end
	-- The game's curve and heal calculator, as they answered in game (run qfa2d).
	local health, coming, dead, offline, far = {}, {}, {}, {}, {}
	C_CurveUtil = { CreateCurve = function()
		return { p = {}, SetType = function(c, t) c.t = t end, AddPoint = function(c, x, y) c.p[#c.p + 1] = { x, y } end,
			Evaluate = function(c, x)
				local p = c.p
				for i = #p, 1, -1 do
					if x >= p[i][1] then
						if c.t == 1 or not p[i + 1] then return p[i][2] end
						return p[i][2] + (p[i + 1][2] - p[i][2]) * (x - p[i][1]) / (p[i + 1][1] - p[i][1])
					end
				end
				return p[1][2]
			end }
	end, EvaluateColorValueFromBoolean = function(yes, a, b) if yes then return a end return b end }
	Enum.LuaCurveType = { Step = 1, Linear = 0 }
	Enum.UnitIncomingHealClampMode = { MissingHealth = 0 }
	-- (Unpredicted health can still be the old one as UNIT_HEALTH comes, what the game's bar shows is not: run qb5de.)
	local late = {}
	UnitHealthPercent = function(unit, predicted, curve)
		local h = predicted == false and late[unit] or health[unit] or 1
		return curve and curve.Evaluate and curve:Evaluate(h) or h
	end
	local made = 0
	CreateUnitHealPredictionCalculator = function()
		made = made + 1
		return { SetIncomingHealClampMode = function() end, SetIncomingHealOverflowPercent = function(c, v) c.line = v end,
			GetIncomingHeals = function(c)
				local h, heal = health[c.unit] or 1, coming[c.unit] or 0
				return heal, heal, 0, heal > 0 and h + heal > c.line
			end }
	end
	UnitGetDetailedHealPrediction = function(unit, _, calc) calc.unit = unit end
	UnitIsDeadOrGhost = function(unit) return dead[unit] or false end
	UnitIsConnected = function(unit) return not offline[unit] end
	UnitInRange = function(unit) return not far[unit], true end
	UnitDistanceSquared = function(unit) return far[unit] and 150 * 150 or 100, true end
	local listens = {}
	local register, unregister = wow.Methods.RegisterEvent, wow.Methods.UnregisterEvent
	wow.Methods.RegisterEvent = function(self, event, ...) listens[event] = true if register then return register(self, event, ...) end end
	wow.Methods.UnregisterEvent = function(self, event, ...) listens[event] = nil if unregister then return unregister(self, event, ...) end end

	local db = ns.db
	members[1].frame.unit, members[1].frame.displayedUnit = "player", "player"
	for key, value in pairs({ handleHealVision = true, healVision = true, healVisionShowBelow = 0.8, healVisionMinAlpha = 0.25,
		healVisionFadeRange = 0, healVisionDeadAlpha = 0.25, healVisionOfflineAlpha = 0.25, healVisionFarAlpha = 0.25,
		healVisionTargetAlpha = 0, healVisionKeepAuras = false }) do db[key] = value end
	for _, key in pairs(ns.HEAL_VISION_TABS) do db[key] = key ~= ns.HEAL_VISION_TABS.PLATES end
	db.frameRules = db.frameRules or {}
	db.frameRules.healVision = "not dead"
	local me, them = members[1].frame, members[2].frame
	local function Apply()
		ns.ApplyHealVisionFrames()
		Advance(1)
	end
	local function Alpha(frame) return (State() and select(3, State())[frame] or {}).alpha end
	local function Lit(frame)
		local glow = ns.HealVisionGlows[frame]
		return glow and glow:IsShown() and glow:GetAlpha() > 0 or false
	end

	-- Off.
	health.player, health.party2 = 1, 0.2
	Apply()
	Check("both held", State() == 2, (State()))
	Check("off: health decides", Alpha(me) == 0.25 and Alpha(them) == 1, tostring(Alpha(me)) .. " " .. tostring(Alpha(them)))
	Check("off: no glow made", next(ns.HealVisionGlows) == nil)
	Check("off: no calculator, no heal events", made == 0 and not listens.UNIT_HEAL_PREDICTION)

	-- Critical glow.
	db.healVisionCritical, db.healVisionCriticalBelow = true, 0.35
	Apply()
	Check("glow: on at 20%, off at full", Lit(them) and not Lit(me))
	local first = ns.HealVisionGlows[them]
	Check("glow: keeps its own alpha", first and first._ignore ~= false)
	db.healVisionShowBelow = 0.1
	Apply()
	Check("glow: on a hidden member too", Alpha(them) == 0.25 and Lit(them), Alpha(them))
	for name, list in pairs({ dead = dead, offline = offline, ["far away"] = far }) do
		list.party2 = true
		Apply()
		Check("glow: off for the " .. name, not Lit(them))
		list.party2 = nil
		Apply()
		Check("glow: back after", Lit(them))
	end
	health.party2 = 0.5
	Apply()
	Check("glow: off at 50%", not Lit(them))
	db.healVisionCriticalBelow = 0.6
	Apply()
	Check("glow: its line moved, on", Lit(them))
	Check("glow: one a member, kept", ns.HealVisionGlows[them] == first)
	late.party2, health.party2 = 0.5, 1
	Apply()
	Check("healed, the unpredicted health late: no glow, hidden", not Lit(them) and Alpha(them) == 0.25, Alpha(them))
	late.party2, health.party2 = 1, 0.05
	Apply()
	Check("hit, the unpredicted health late: glows, shown", Lit(them) and Alpha(them) == 1, Alpha(them))
	late.party2, health.party2 = nil, 0.5
	local source = assert(io.open("Visions/HealVisionFrames.lua", "rb"))
	local text = source:read("*a")
	source:close()
	Check("no unpredicted health read, the plates' too", not text:find("UnitHealthPercent, unit, false", 1, true))
	db.healVisionCritical = false
	Apply()
	Check("glow: switched off", not Lit(them))
	db.healVisionCritical = true
	Apply()
	db.handleHealVision = false
	Apply()
	Check("glow: off with the page", not Lit(them))
	db.handleHealVision, db.healVisionCritical = true, false

	-- You always shown.
	db.healVisionShowBelow, health.party2 = 0.8, 1
	db.healVisionYou = true
	Apply()
	Check("you: shown, the other hidden", Alpha(me) == 1 and Alpha(them) == 0.25)
	Check("you: Inspect's rule", ns.HealVisionWhy and select(1, ns.HealVisionWhy(me)) == "you", ns.HealVisionWhy and ns.HealVisionWhy(me))
	db.healVisionYou = false

	-- Count heals on the way.
	health.party2, coming.party2 = 0.5, 0.4
	Apply()
	Check("heals not counted: shown", Alpha(them) == 1)
	db.healVisionCountHeals = true
	Apply()
	Check("counted, past the line: hidden", Alpha(them) == 0.25, Alpha(them))
	Check("counted: heal events listened to", listens.UNIT_HEAL_PREDICTION == true)
	coming.party2 = 0.1
	Apply()
	Check("counted, not past the line: shown", Alpha(them) == 1, Alpha(them))
	Check("one calculator a line", made == 1, made)
	coming.party2 = 0.4
	for _, line in ipairs({ 1, 0 }) do
		db.healVisionShowBelow = line
		Apply()
		local with = Alpha(them)
		db.healVisionCountHeals = false
		Apply()
		Check("counted: changes nothing at " .. line, with == Alpha(them), tostring(with) .. " " .. tostring(Alpha(them)))
		db.healVisionCountHeals = true
	end
	db.healVisionShowBelow, db.healVisionCountHeals = 0.8, false
	Apply()
	Check("switched off: heal events let go", not listens.UNIT_HEAL_PREDICTION)
	local C = CreateUnitHealPredictionCalculator
	CreateUnitHealPredictionCalculator, db.healVisionCountHeals, db.healVisionShowBelow = nil, true, 0.77
	Apply()
	Check("a client without the calculator: as health says", Alpha(them) == 1)
	CreateUnitHealPredictionCalculator = C
end
RunClient("forever")
RunClient("retail")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
