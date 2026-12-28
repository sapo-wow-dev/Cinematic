-- Blackthornes Farmer: a living mob's bar comes back (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/farmerplates.lua [log] < /dev/null
-- Farmer hides the interact key's plate's parts and puts back the alpha they
-- had; so do we. Hidden and let go in crossed order, 0 went back and a living
-- mob had no bar (a player's report, 2026-12-28). Farmer is a stand-in here
-- (what it does to alpha, nothing of its code). Checked:
--   orders: every order of the two hiding and letting go, on a living enemy, a
--     body, an object and a friend: with Support/BlackthornesFarmer.lua's look
--     and without (the crossed ones must be stuck then);
--   rehearsal: /cine debug farmersupport on the stand-in, every step passing;
--     with the fix never on it must FAIL.
-- luacheck: push ignore 111 112 113 121 122 212 431 432
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local ADDON = "Blackthornes_Farmer"
local KEYS = { "HealthBarsContainer", "CastBarsContainer", "PlayerLevelDiffFrame" }

-- The game and Farmer: its veil over the plate of the interact key's pick.
local function World()
	local w = { now = 100, fight = false, cine = false, timers = {}, plates = {}, dead = {}, foe = {}, cvars = {}, veiled = {} }
	function w.Veil()
		local plate = w.soft and w.cvars.SoftTargetInteract ~= "0" and w.soft
		local want = {}
		if plate and not (w.foe[plate.UnitFrame.unit] and not w.dead[plate.UnitFrame.unit]) then
			for _, key in ipairs(KEYS) do want[plate.UnitFrame[key]] = true end
		end
		for part, alpha in pairs(w.veiled) do
			if not want[part] then w.veiled[part] = nil part:SetAlpha(alpha) end
		end
		for part in pairs(want) do
			if w.veiled[part] == nil then w.veiled[part] = part:GetAlpha() end
			part:SetAlpha(0)
		end
	end
	w.ns = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(wow)
		wow.Methods.GetAlpha = function(self) return rawget(self, "a") or 1 end
		wow.Methods.SetAlpha = function(self, a) rawset(self, "a", a) end
		GetTime = function() return w.now end
		C_Timer.After = function(delay, fn) w.timers[#w.timers + 1] = { at = w.now + (delay or 0), fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local ticker = {}
			function ticker:Cancel() self.off = true end
			function ticker:IsCancelled() return self.off == true end
			local function Tick()
				if ticker.off then return end
				fn(ticker)
				C_Timer.After(every, Tick)
			end
			C_Timer.After(every, Tick)
			return ticker
		end
		InCombatLockdown = function() return w.fight end
		UnitAffectingCombat = function() return w.fight end
		rawset(C_AddOns, "IsAddOnLoaded", function(name) return name == ADDON end)
		rawset(_G, "BlackthornesFarmerDB", { nodeSparkle = true, lootBeacon = false })
		rawset(SlashCmdList, "BLACKTHORNESFARMER", function(words)
			if words == "lootbeacon on" then BlackthornesFarmerDB.lootBeacon = true end
			if words == "lootbeacon off" then BlackthornesFarmerDB.lootBeacon = false end
		end)
	end)
	local ns = w.ns
	w.wow = dofile("Tools/offline/wow.lua")
	ns.Reachable = function(frame) return frame ~= nil end
	C_NamePlate.GetNamePlates = function() return w.plates end
	C_NamePlate.GetNamePlateForUnit = function(unit)
		if unit == "softinteract" then return w.cvars.SoftTargetInteract ~= "0" and w.soft or nil end
		for _, plate in ipairs(w.plates) do if plate.UnitFrame.unit == unit then return plate end end
	end
	UnitCanAttack = function(_, unit) return w.foe[unit] or false end
	UnitIsDead = function(unit)
		if unit == "softinteract" then unit = w.soft and w.soft.UnitFrame.unit end
		return w.dead[unit] or false
	end
	function w.Plate(unit, foe, dead)
		local plate = CreateFrame("Frame", nil, UIParent)
		local frame = CreateFrame("Button", nil, plate)
		frame.unit, plate.namePlateUnitToken = unit, unit
		for _, key in ipairs({ "LevelFrame", "RaidTargetFrame", "ClassificationFrame", "WidgetContainer" }) do frame[key] = false end
		for _, key in ipairs(KEYS) do frame[key] = CreateFrame("Frame", nil, frame) end
		plate.UnitFrame = frame
		w.foe[unit], w.dead[unit] = foe, dead
		w.plates[#w.plates + 1] = plate
		return plate
	end
	return w
end

-- 1. Orders -------------------------------------------------------------------
do
	local w = World()
	local ns, farmer = w.ns, w.ns.farmerPlates
	local Fade = ns.platePartsKept.Fade
	local ORDERS = {
		{ "ours first, crossed", { "ours", "theirs", "oursBack", "theirsBack" }, true },
		{ "theirs first, crossed", { "theirs", "ours", "theirsBack", "oursBack" }, true },
		{ "ours outside", { "ours", "theirs", "theirsBack", "oursBack" }, false },
		{ "theirs outside", { "theirs", "ours", "oursBack", "theirsBack" }, false },
		{ "ours alone", { "ours", "oursBack" }, false },
	}
	-- The frame hidden over a body, then handed to the next unit.
	local function Run(order, look, foe, dead, soft)
		w.plates, w.soft, w.veiled = {}, nil, {}
		local plate = w.Plate("nameplate1", true, true)
		local frame = plate.UnitFrame
		for _, step in ipairs(order) do
			if step == "ours" then for _, key in ipairs(KEYS) do Fade(frame[key], 0, nil, frame) end end
			if step == "oursBack" then for _, key in ipairs(KEYS) do Fade(frame[key], 1) end end
			if step == "theirs" then w.soft = plate w.Veil() end
			if step == "theirsBack" then w.soft = nil w.Veil() end
		end
		w.foe.nameplate1, w.dead.nameplate1 = foe, dead
		if soft then w.soft = plate w.Veil() end
		if look then farmer.Look() end
		return frame.HealthBarsContainer:GetAlpha(), frame.PlayerLevelDiffFrame:GetAlpha(), plate
	end
	for _, order in ipairs(ORDERS) do
		local bar, level = Run(order[2], false, true, false)
		local want = order[3] and 0 or 1
		Check(order[1] .. ": without the fix the next mob's bar is " .. (order[3] and "gone" or "there"), bar == want and level == want, bar)
		bar, level = Run(order[2], true, true, false)
		Check(order[1] .. ": with it, there", bar == 1 and level == 1, bar)
	end
	local bar = Run(ORDERS[1][2], true, true, true, true)
	Check("a body Farmer hides: left hidden", bar == 0, bar)
	bar = Run({ "ours", "oursBack" }, true, false, false, true)
	Check("an object Farmer hides: left hidden", bar == 0, bar)
	-- Ours still hiding: never shown over it.
	local _, _, plate = Run({ "ours" }, true, true, false)
	Check("a living mob's bar we hide: left hidden", plate.UnitFrame.HealthBarsContainer:GetAlpha() == 0)
	-- Taken as see-through (Farmer's 0 read as its own): known as full again.
	_, _, plate = Run({ "theirs", "ours" }, true, true, false)
	local part = plate.UnitFrame.HealthBarsContainer
	Check("its own alpha read as 0: full again", ns.platePartsKept.own[part] == 1 or not ns.platePartsKept.held[part],
		ns.platePartsKept.own[part])
	-- A secret alpha is never compared.
	Run({ "ours", "oursBack" }, false, true, false)
	issecretvalue = function() return true end
	Check("secret alphas: no error, nothing touched", pcall(farmer.Look))
	issecretvalue = nil
	-- The fix's own switch and its cost gate.
	farmer.off = true
	Check("switched off, it does nothing", (Run(ORDERS[1][2], true, true, false)) == 0)
	farmer.off = false
end

-- 2. The game test, rehearsed ---------------------------------------------------
local function Rehearse(label, broken)
	local w = World()
	local ns, db = w.ns, w.ns.db
	-- (Taken out: off whatever the test sets, its own loop's looks too.)
	if broken then
		ns.farmerPlates.off = nil
		setmetatable(ns.farmerPlates, { __index = { off = true }, __newindex = function() end })
	end
	w.cvars.SoftTargetInteract = "3"
	local overWas = db.styleOver_platePartHealth
	local GetReal, SetReal = GetCVar, SetCVar
	GetCVar = function(name) if w.cvars[name] then return w.cvars[name] end return GetReal(name) end
	SetCVar = function(name, value)
		if name == "SoftTargetInteract" then w.cvars[name] = value w.Veil() return true end
		return SetReal(name, value)
	end
	ns.IsCineModeOn = function() return w.cine end
	Cinematic_ToggleCineMode = function() w.cine = not w.cine ns.lastCinematic = w.cine end
	ns.lastCinematic = false
	Screenshot = function() end
	ns.PadTestBoxHide = function() end
	ns.PadTestBox = function(words)
		if tostring(words):find("Kill any mob", 1, true) and not w.soft then
			C_Timer.After(1, function()
				w.dead.nameplate1 = true
				w.soft = w.plates[1]
				w.Veil()
			end)
		end
	end
	for i = 1, 3 do w.Plate("nameplate" .. i, true, false) end
	-- (Our levels, as the page's pass sets them: hidden by the override, back without.)
	local function Pass()
		local hide = db.styleOver_platePartHealth == "hide"
		for _, plate in ipairs(w.plates) do
			for _, key in ipairs(KEYS) do
				ns.platePartsKept.Fade(plate.UnitFrame[key], hide and 0 or 1, nil, plate.UnitFrame)
			end
		end
	end
	ns.ApplyPlateNow = Pass
	-- (Its windows aren't in this stand-in: Tools/offline/farmerrows.lua has them.)
	ns.TestKit.AddonReadyRecipe(ADDON).ready = function() return true end
	-- (The solo and list steps are Reload clicks: the addon kit's own test covers them.)
	ns.HandleSlash("debug farmersupport body clash stuck left")
	local log
	for _ = 1, 300 / 0.05 do
		w.now = w.now + 0.05
		local due = {}
		for i = #w.timers, 1, -1 do
			if w.timers[i].at <= w.now then due[#due + 1] = table.remove(w.timers, i) end
		end
		table.sort(due, function(a, b) return a.at < b.at end)
		for _, timer in ipairs(due) do pcall(timer.fn) end
		Pass()
		log = CinematicDB.farmerSupportTestLog
		if log and tostring(log[#log]):find("DONE", 1, true) then break end
	end
	local done, bad, passed = nil, {}, 0
	for _, line in ipairs(log or {}) do
		if line:find("DONE: ", 1, true) then done = line end
		if line:find("verdict FAIL", 1, true) then bad[#bad + 1] = line end
		if line:find("verdict PASS", 1, true) then passed = passed + 1 end
	end
	if broken then
		Check(label .. ": it FAILs", #bad >= 1, #bad)
	else
		Check(label .. ": finished, no FAIL", done ~= nil and #bad == 0 and passed >= 5, tostring(done) .. ", " .. passed .. " passed")
	end
	if arg and arg[1] == "log" or (not broken and (not done or #bad > 0)) then
		for _, line in ipairs(log or {}) do print("   | " .. line) end
	end
	Check(label .. ": everything put back", w.cvars.SoftTargetInteract == "3" and db.styleOver_platePartHealth == overWas
		and BlackthornesFarmerDB.lootBeacon == false and (broken or ns.farmerPlates.off == false),
		("interact %s, override %s, loot beacon %s, off %s"):format(tostring(w.cvars.SoftTargetInteract),
			tostring(db.styleOver_platePartHealth), tostring(BlackthornesFarmerDB.lootBeacon), tostring(ns.farmerPlates.off)))
	GetCVar, SetCVar = GetReal, SetReal
end
Rehearse("rehearsal, as built")
Rehearse("rehearsal, the fix taken out", true)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- luacheck: pop
os.exit(fails == 0 and 0 or 1)
