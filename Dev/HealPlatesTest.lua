-- /cine debug hvplates: one run checking Heal Vision's Nameplates tick in
-- CineMode (2026-11-19: CineMode kept strangers' plates off, so it showed
-- nothing on them; now the tick keeps friendly plates on and up, the Don't
-- fade parts follow CineMode's Names rows, and it's off in capital cities).
-- The test turns the tick on itself, Show only while hurt on Nameplates,
-- Damage's opacity at 0 (healthy bars gone outright, plain to see on the
-- screenshots, where the game hides the alphas); the kit puts them back
-- after (a /reload too). Each check a PASS or FAIL with what it read, and a
-- screenshot per step.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.healPlatesLog. Steps, each
-- waiting for what it asks with no time limit, then 3 s to settle:
--   1 healthy        open world near friendly players, CineMode on: their
--                    plates on and held up whole, health bars faded, names
--                    at CineMode's level (nothing over healthy strangers)
--   2 who-sets       who sets one plate's health bar and level alpha for
--                    3 s (hands off): only Heal Vision
--   3 everyone-hurt  Damage's line at 100% for the step: every friendly
--                    player counts as hurt, their bars show in full
--   4 city           in a capital city: the tick lets go, plates back to
--                    CineMode's rows
-- Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETTLE = 3 -- seconds for plates and settings to follow
local MAX_PLATES = 8 -- friendly plates logged per step

-- Damage's line and opacity as Heal Vision reads them for plates: their own
-- table since 2026-11-19, strangers by Other players' row, not a role tab.
local BELOW, ALPHA = "healVisionPlateOthersBelow", "healVisionPlateOthersAlpha"
local function TabKey() return ns.HEAL_VISION_TABS and ns.HEAL_VISION_TABS.PLATES end

local function Plates()
	return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
end
local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	return ok and Plain(value) or nil
end
local function UnitOf(plate)
	return plate and (plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
end
local function FriendlyPlayer(unit)
	return type(unit) == "string" and Ask(UnitIsPlayer, unit) and Ask(UnitIsFriend, "player", unit)
		and not Ask(UnitIsUnit, unit, "player") and true or false
end
local function Grouped(unit)
	return (UnitInParty and Ask(UnitInParty, unit)) or (UnitInRaid and Ask(UnitInRaid, unit) ~= nil) or false
end
-- Friendly players' plates up now: { unit, plate } each.
local function FriendPlates()
	local out = {}
	for _, plate in ipairs(Plates()) do
		local unit = UnitOf(plate)
		if FriendlyPlayer(unit) then out[#out + 1] = { unit = unit, plate = plate } end
	end
	return out
end

local function SetsLine()
	local p = ns.plates or {}
	local wants = p.friendWants or {}
	return ("place %s; held on: players %s, bars %s, minions %s; nameplateShowFriendlyPlayers %s, "
		.. "nameplateShowOnlyNameForFriendlyPlayerUnits %s; rows want players %s, bars %s, group %s; Heal Vision on here %s")
		:format(tostring(ns.PlateSuffix and ns.PlateSuffix() or "open world"),
		tostring(p.FRIEND_PLAYER_CVARS and p.FRIEND_PLAYER_CVARS.active),
		tostring(p.FRIEND_BODY_CVARS and p.FRIEND_BODY_CVARS.active),
		tostring(p.FRIEND_MINION_CVARS and p.FRIEND_MINION_CVARS.active),
		tostring(GetCVar("nameplateShowFriendlyPlayers")), tostring(GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits")),
		tostring(wants.players), tostring(wants.body), tostring(wants.groupRows),
		tostring(ns.HealVisionPlatesOn and ns.HealVisionPlatesOn()))
end

-- One plate's line: Effects' alphas (whole/body/name...) and what Heal
-- Vision holds on it, per part.
local function PlateLine(unit, plate)
	local alphas = "?"
	if ns.DescribePlateNameKept then
		local ok, text = pcall(ns.DescribePlateNameKept, unit, plate)
		alphas = ok and type(text) == "string" and text:match("alphas=(%S+)") or "unreadable"
	end
	local info = ns.HealVisionPlateInfo and ns.HealVisionPlateInfo(unit) or { parts = {} }
	local parts = {}
	for part, entry in pairs(info.parts) do
		parts[#parts + 1] = ("%s(%s)=%s"):format(part, entry.kept and "kept" or "faded", table.concat(entry.alphas, ","))
	end
	table.sort(parts)
	return ("%s%s: kind %s, health %s, curve %s, plate alphas %s, held %s, kept level %s, %s"):format(
		tostring(Ask(UnitName, unit)), Grouped(unit) and " (group)" or "", tostring(info.kind), tostring(info.health),
		tostring(info.curve), alphas, tostring(info.unit), tostring(info.keptLevel),
		#parts > 0 and table.concat(parts, " ") or "no layers held"), info, tonumber(alphas:match("^([%d%.]+)"))
end

-- Every value of a part's layers: all at most / at least a level (secret: unknown).
local function PartAlphas(info, part)
	local entry = info.parts[part]
	if not entry then return nil end
	local low, high, secret = math.huge, -math.huge, false
	for _, text in ipairs(entry.alphas) do
		local value = tonumber(text:match("^([%d%.%-]+)"))
		if value then
			low, high = math.min(low, value), math.max(high, value)
		else
			secret = true
		end
	end
	return low, high, secret
end

local function OpenWorld()
	local suffix = ns.PlateSuffix and ns.PlateSuffix()
	return suffix ~= "Cities" and suffix ~= "Instances" and suffix ~= "BGs"
end

local function Check(r, what, ok, detail)
	r:Verdict(ok and true or false, ("%s: %s"):format(what, tostring(detail)))
end

-- The plates' checks for a step: held up whole, health bars by want ("faded"
-- or "shown"), kept parts at the kept level.
local function PlateChecks(r, health)
	r:Log(SetsLine())
	local list = FriendPlates()
	Check(r, "friendly player plates up", #list > 0, ("%d of %d plates"):format(#list, #Plates()))
	local floor = tonumber(ns.db[ALPHA]) or 0
	for i, each in ipairs(list) do
		if i > MAX_PLATES then
			r:Log(("(%d more not logged)"):format(#list - MAX_PLATES))
			break
		end
		local line, info, whole = PlateLine(each.unit, each.plate)
		r:Log(line)
		local who = tostring(Ask(UnitName, each.unit))
		Check(r, who .. ": Heal Vision holds the plate", info.unit == true, tostring(info.unit))
		Check(r, who .. ": plate up whole", whole and whole >= 0.99 or false, tostring(whole))
		-- (The Plate parts grid's level on the Health part's frames: plain, ours.
		-- At 0 the hurt's bars can't show, whatever Heal Vision sets inside.)
		local frames = {}
		local unitFrame = each.plate.UnitFrame
		for _, frame in ipairs(unitFrame and ns.PlatePartFrames and ns.PlatePartFrames(unitFrame, "Health") or {}) do
			local ok, alpha = pcall(frame.GetAlpha, frame)
			frames[#frames + 1] = ok and tonumber(Plain(alpha)) or -1
		end
		local lowest = math.huge
		for _, alpha in ipairs(frames) do lowest = math.min(lowest, alpha) end
		Check(r, who .. ": Health part frames at full (parts grid)", #frames > 0 and lowest >= 0.99,
			#frames > 0 and table.concat(frames, ",") or "none found")
		local low, high, secret = PartAlphas(info, "Health")
		if low == nil then
			Check(r, who .. ": health bar layers held", false, "none")
		elseif info.parts.Health.kept then
			Check(r, who .. ": health bar faded by health (not in Don't fade)", false, "kept")
		elseif health == "faded" then
			Check(r, who .. ": health bar faded (healthy)", secret or high <= floor + 0.05,
				("%s to %s (Damage opacity %.2f)%s"):format(low, high, floor, secret and ", some secret" or ""))
		else
			Check(r, who .. ": health bar shown (hurt)", secret or low >= 0.95,
				("%s to %s%s"):format(low, high, secret and ", some secret" or ""))
		end
		local level = info.keptLevel or 1
		local nameLow, nameHigh = PartAlphas(info, "Name")
		if nameLow ~= nil then
			Check(r, who .. ": name at CineMode's level", nameHigh <= level + 0.05,
				("%s to %s, kept level %.2f"):format(nameLow, nameHigh, level))
		else
			r:Log(("%s: name not held (kept level %s: CineMode shows it in full, or Name isn't in Don't fade)")
				:format(who, tostring(info.keptLevel)))
		end
	end
end

-- Who sets the alpha of a held plate's Health and Level layers: each layer
-- hooked once (hooks stay; they count only while watching), callers by file
-- and line from the stack.
local hooked = setmetatable({}, { __mode = "k" })
local watch -- { [caller] = count } while watching
local function Caller()
	local stack = debugstack and debugstack(3, 4, 0) or ""
	for line in stack:gmatch("[^\n]+") do
		local where = line:match("([%w_]+%.lua:%d+)")
		if where then return where end
	end
	return (stack:match("^[^\n]*") or "?"):sub(1, 80)
end
local function WatchPlate(unit)
	local info = ns.HealVisionPlateInfo(unit)
	local count = 0
	for _, part in ipairs({ "Health", "Level" }) do
		local entry = info.parts[part]
		for _, layer in ipairs(entry and entry.layers or {}) do
			count = count + 1
			if not hooked[layer] then
				hooked[layer] = true
				hooksecurefunc(layer, "SetAlpha", function()
					if watch then
						local key = part .. " " .. Caller()
						watch[key] = (watch[key] or 0) + 1
					end
				end)
			end
		end
	end
	return count
end

-- Waits for what a step asks (out of a fight), then SETTLE s with it still
-- so; undone before it settled: waits again.
local function Ready(r, ask, ready)
	while true do
		local function Now() return not InCombatLockdown() and ready() end
		if not Now() then r:WaitFor(ask, { check = Now }) end
		-- (Done: the ask's words, "TARGET ...", would make it your turn again.)
		r:Prompt("Hands off: checking.", "Keep it as it is.", SETTLE, nil, true)
		r:Sleep(SETTLE)
		if Now() then return end
		r:Log("undone before it settled: waiting again")
	end
end

-- A step's run: what it sets first, the wait for what it asks, its checks,
-- a screenshot.
local function RunStep(r, ask, ready, before, checks)
	if not (ns.HealVisionPlateInfo and ns.HealVisionPlatesOn) then
		return r:Fail("Heal Vision's plate code isn't loaded")
	end
	r:Log(("CineMode %s, plates up %d"):format(tostring(ns.lastCinematic), #Plates()))
	if before then before(r) end
	Ready(r, ask, ready)
	local ok, err = pcall(checks, r)
	if not ok then r:Fail("error in checks: " .. tostring(err)) end
	r:Shot("step " .. tostring(r.step and r.step.key))
end

local hurtWas -- (Damage's line before step 3 set it to 100%)

ns.TestKit.Define({
	name = "hvplates",
	key = "healPlates",
	title = "Heal Vision plates test",
	about = "Heal Vision's Nameplates tick in CineMode: friendly plates held up, bars by health, off in cities",
	needs = "Open world near friendly players, then a capital city; out of a fight",
	cineMode = true, -- (the tick is CineMode's: you keep it on)
	settings = { "handleHealVision", "healVisionPlatesShow", BELOW, ALPHA, "healVisionFadeRange" },
	files = { "Visions/HealVisionFrames.lua", "Plates/PlateParts.lua", "Effects.lua" },
	context = function()
		return ("Heal Vision tick was %s, in group %s, plates up %d"):format(tostring(TabKey() and ns.db[TabKey()]),
			tostring(IsInGroup()), #Plates())
	end,
	setup = function(r)
		if not TabKey() then return end
		r:Set(TabKey(), true) -- (the Nameplates tab's switch)
		-- (Show only while hurt on Nameplates for the run: the whole plate.)
		r:Set("healVisionPlatesShow", "plates")
		-- (Damage's opacity at 0 for the run: healthy bars gone outright.)
		r:Set(ALPHA, 0)
		if ns.ApplyHealVisionPlates then ns.ApplyHealVisionPlates() end
		r:Log(SetsLine())
	end,
	putBack = function()
		watch = nil
		if ns.ApplyHealVisionPlates then ns.ApplyHealVisionPlates() end
		return "Heal Vision's plates applied again"
	end,
	steps = {
		{ key = "healthy", title = "healthy friendly players' plates", run = function(r) RunStep(r,
			"Go to the OPEN WORLD (not a city or instance) near friendly PLAYERS, CineMode ON. Then stay still.",
			function() return ns.lastCinematic and OpenWorld() and #FriendPlates() > 0 end, nil,
			function() PlateChecks(r, "faded") end) end },
		{ key = "who-sets", title = "who sets one plate's health bar and level alpha", handsOff = true,
			run = function(r) RunStep(r,
			"Stay still: watching who sets one plate's health bar and level alpha (hands off).",
			function() return true end,
			function()
				watch = nil
				for _, each in ipairs(FriendPlates()) do
					local info = ns.HealVisionPlateInfo(each.unit)
					if info.parts.Health then
						r:Log(("watching %s: %d layers (Health, Level)"):format(tostring(Ask(UnitName, each.unit)),
							WatchPlate(each.unit)))
						watch = {}
						break
					end
				end
				if not watch then r:Log("no held plate with a health bar to watch") end
			end,
			function()
				local lines = {}
				for key, count in pairs(watch or {}) do lines[#lines + 1] = ("%s x%d"):format(key, count) end
				table.sort(lines)
				r:Log(("SetAlpha callers in %d s: %s"):format(SETTLE, #lines > 0 and table.concat(lines, "; ") or "none"))
				local others = 0
				for key, count in pairs(watch or {}) do
					if not key:find("HealVisionFrames", 1, true) then others = others + count end
				end
				Check(r, "only Heal Vision sets those layers", watch ~= nil and others == 0,
					("%d calls from elsewhere"):format(others))
				watch = nil
			end) end },
		{ key = "everyone-hurt", title = "every friendly player counts as hurt", run = function(r) RunStep(r,
			"Stay still: every friendly player now counts as hurt (Damage's line at 100%).",
			function() return ns.lastCinematic and #FriendPlates() > 0 end,
			function()
				hurtWas = ns.db[BELOW]
				r:Set(BELOW, 1)
				ns.ApplyHealVisionPlates()
				r:Log("Damage's line set to 100% for this step")
			end,
			function()
				PlateChecks(r, "shown")
				ns.db[BELOW] = hurtWas
				ns.ApplyHealVisionPlates()
				r:Log("Damage's line put back: " .. tostring(ns.db[BELOW]))
			end) end },
		{ key = "city", title = "in a capital city: the tick lets go", run = function(r) RunStep(r,
			"Now go into a CAPITAL CITY (hearth or walk), CineMode ON. Skip step if you can't.",
			function() return ns.lastCinematic and ns.PlateSuffix and ns.PlateSuffix() == "Cities" end, nil,
			function()
				r:Log(SetsLine())
				Check(r, "Heal Vision off in the city", not ns.HealVisionPlatesOn(), tostring(ns.HealVisionPlatesOn()))
				local held = 0
				for _, each in ipairs(FriendPlates()) do
					local info = ns.HealVisionPlateInfo(each.unit)
					if next(info.parts) then
						held = held + 1
						if held <= MAX_PLATES then r:Log("still held: " .. (PlateLine(each.unit, each.plate))) end
					end
				end
				Check(r, "no plate held in the city", held == 0, ("%d held of %d friendly plates"):format(held,
					#FriendPlates()))
				local p, wants = ns.plates, ns.plates.friendWants
				Check(r, "friendly players' plates only as rows want", not p.FRIEND_PLAYER_CVARS.active
					or wants.players or wants.groupRows or wants.plateCards or false, SetsLine())
				Check(r, "their bars only as rows want", not p.FRIEND_BODY_CVARS.active or wants.body or false, SetsLine())
			end) end },
	},
})
