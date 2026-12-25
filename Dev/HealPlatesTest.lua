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

-- /cine debug healglow: what the redesigned Heal Vision page needs to know
-- before it's built (Tools/tests/heal-vision-menu.md):
--   1 glow     the critical glow on tiles of ours, lit and off, one point
--              and two on its curve, pulsing and still; a shot
--   2 cost     what each way to count heals costs, 1000 calls each
--   3 heal     you, hurt, in a fight, casting a heal: health, the heal on the
--              way and three ways to count it, frozen before the cast, during
--              it and after it landed, on a board; a shot (way A usePredicted;
--              way B the game's heal calculator, its clamped answer; way C
--              B over the health curve, as the page would use it)
--   4 members  in a group with raid-style frames: Heal Vision's own glow on
--              them out of a fight and in one, then You always shown; shots
--   5 track    the same frames through a fight, one shot a second: show below
--              and Critical glow both at 97% (at 90% nobody fell under it in
--              q1d84's 12 shots), heals on the way counted. Each
--              shot says how long ago each member's health last changed, and
--              whether the game hid whose it was: read against the game's own
--              bars (health, then the heal coming, drawn in teal)
-- Health is secret, so the numbers are only drawn, never logged: the shots
-- answer. Settings put back at the end. Into CinematicDB.healGlowTestLog.
do
local LINES = { 0.35, 0.5, 0.7, 0.9, 1 }
local board, rows

local function StepCurve(below, hidden)
	local curve = C_CurveUtil.CreateCurve()
	curve:SetType(Enum.LuaCurveType.Step)
	curve:AddPoint(0, 1)
	curve:AddPoint(below, hidden)
	return curve
end
local function Calculator(share)
	local calc = CreateUnitHealPredictionCalculator()
	calc:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
	calc:SetIncomingHealOverflowPercent(share)
	return calc
end
local function Words(parent, x, y, text)
	local words = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	words:SetPoint("TOPLEFT", x, y)
	words:SetText(text or "")
	return words
end

-- The board: a line each for before, during and after the cast.
local function Board()
	if board then board:Show() return end
	board = CreateFrame("Frame", nil, UIParent)
	board:SetSize(980, 330)
	board:SetPoint("CENTER", 0, -40)
	board:SetFrameStrata("DIALOG")
	local back = board:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.06, 1)
	Words(board, 14, -10, "health / max   heal on the way   health %   A: usePredicted %")
	Words(board, 440, -10, "lit = shows, line at 35, 50, 70, 90, 100%")
	rows = {}
	for i, name in ipairs({ "BEFORE", "CASTING", "LANDED" }) do
		local y = -40 - (i - 1) * 96
		local row = { name = Words(board, 14, y, name), numbers = Words(board, 14, y - 24, "-"), ways = {} }
		for w, way in ipairs({ "health", "A", "B clamped", "C page" }) do
			Words(board, 440, y - (w - 1) * 21, way)
			row.ways[w] = {}
			for n = 1, #LINES do
				local ground = board:CreateTexture(nil, "ARTWORK")
				ground:SetColorTexture(0.2, 0.2, 0.22, 1)
				ground:SetSize(60, 17)
				ground:SetPoint("TOPLEFT", 550 + (n - 1) * 70, y - (w - 1) * 21)
				local lit = board:CreateTexture(nil, "OVERLAY")
				lit:SetColorTexture(0.25, 0.85, 0.35, 1)
				lit:SetAllPoints(ground)
				lit:SetAlpha(0)
				row.ways[w][n] = lit
			end
		end
		rows[i] = row
	end
end
local curves, calcs
local failed = {} -- each call that errored, said once
local function Try(name, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not failed[name] then failed[name] = tostring(err) end
	return ok
end
local function Freeze(i)
	local row = rows[i]
	local unit = "player"
	Try("numbers", function()
		local coming = UnitGetIncomingHeals(unit)
		if type(coming) == "nil" then coming = 0 end -- (never tested for truth: it can be secret)
		row.numbers:SetFormattedText("%d / %d     +%d     %.1f%%     A %.1f%%", UnitHealth(unit), UnitHealthMax(unit),
			coming, UnitHealthPercent(unit, false, CurveConstants.ScaleTo100),
			UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end)
	for n = 1, #LINES do
		local plain
		Try("health", function()
			plain = UnitHealthPercent(unit, false, curves[n])
			row.ways[1][n]:SetAlpha(plain)
		end)
		Try("way A", function() row.ways[2][n]:SetAlpha(UnitHealthPercent(unit, true, curves[n])) end)
		local clamped
		Try("way B", function()
			UnitGetDetailedHealPrediction(unit, nil, calcs[n])
			clamped = select(4, calcs[n]:GetIncomingHeals())
			row.ways[3][n]:SetAlphaFromBoolean(clamped, 1, 0)
		end)
		-- (As Heal Vision does it: one alpha out of two secret answers.)
		Try("way C", function()
			row.ways[4][n]:SetAlpha(C_CurveUtil.EvaluateColorValueFromBoolean(clamped, 0.15, plain))
		end)
	end
end
local function Tools()
	if curves then return end
	curves, calcs = {}, {}
	for n, line in ipairs(LINES) do
		curves[n] = StepCurve(line, 0.15)
		calcs[n] = Calculator(line)
	end
end

-- The raid-style member frames up now (a party's or a raid's).
local function MemberFrames()
	local out = {}
	local function Add(frame)
		if ns.Reachable(frame) and type(Plain(frame.unit)) == "string" and Ask(frame.IsVisible, frame) then
			out[#out + 1] = frame
		end
	end
	for _, name in ipairs({ "CompactPartyFrame", "CompactRaidFrameContainer" }) do
		local holder = _G[name]
		if holder and ns.Reachable(holder) then
			for _, child in ipairs({ holder:GetChildren() }) do
				Add(child)
				if ns.Reachable(child) then for _, deep in ipairs({ child:GetChildren() }) do Add(deep) end end
			end
		end
	end
	return out
end
ns.TestKit.Define({
	name = "healglow",
	key = "healGlowTest",
	title = "Heal Vision: critical glow and heals on the way",
	about = "a glow lit by secret health, and three ways to count a heal still being cast",
	needs = "A character with a heal that has a cast time, and a mob to fight. A group with raid-style frames if you have one",
	files = { "Visions/HealVisionFrames.lua" },
	putBack = function(extra)
		if board then board:Hide() end
		if extra.rule ~= nil and ns.db then
			ns.db.frameRules = ns.db.frameRules or {}
			ns.db.frameRules.healVision = extra.rule ~= "<nil>" and extra.rule or nil
		end
		if ns.ApplyHealVisionFrames then ns.ApplyHealVisionFrames() end
	end,
	steps = {
		-- (Run 1's outline that should have been off was lit; its verdict only checked the call. So: the
		-- curves' own answers, one point and two, and a shot of each, pulsing and still.)
		{ key = "glow", title = "the glow, lit and off", handsOff = true, run = function(r)
			if not ns.MakeCriticalGlow then return r:Fail("no ns.MakeCriticalGlow") end
			local ground = CreateFrame("Frame", nil, UIParent)
			ground:SetSize(660, 90)
			ground:SetPoint("CENTER", 0, 80)
			local CASES = { { "lit, 1 point", { 0, 1 } }, { "off, 1 point", { 0, 0 } }, { "off, 2 points", { 0, 1 }, { 0.01, 0 } },
				{ "off, no pulse", { 0, 1 }, { 0.01, 0 } }, { "lit, faded out", { 0, 1 } } }
			for i, case in ipairs(CASES) do
				local tile = CreateFrame("Frame", nil, ground)
				tile:SetSize(110, 45)
				tile:SetPoint("LEFT", 20 + (i - 1) * 126, 0)
				local fill = tile:CreateTexture(nil, "BACKGROUND")
				fill:SetAllPoints()
				fill:SetColorTexture(0.2, 0.4, 0.6, 1)
				Words(tile, 4, -4, case[1])
				local want = i == 1 or i == 5
				local ok, err = pcall(function()
					local curve = C_CurveUtil.CreateCurve()
					curve:SetType(Enum.LuaCurveType.Step)
					curve:AddPoint(case[2][1], case[2][2])
					if case[3] then curve:AddPoint(case[3][1], case[3][2]) end
					local at = curve:Evaluate(1)
					r:Verdict(at == (want and 1 or 0), ("%s: the curve at full health says %s"):format(case[1], tostring(at)))
					local glow = ns.MakeCriticalGlow(tile)
					if i == 4 then glow.pulse:Stop() end
					glow:SetAlpha(UnitHealthPercent("player", false, curve))
					r:Log(("%s: alpha read back %s"):format(case[1], ns.TestSteps.Show(glow:GetAlpha())))
				end)
				r:Verdict(ok, case[1] .. ": made" .. (ok and "" or (": " .. tostring(err))))
				if i == 5 then tile:SetAlpha(0) end
			end
			r:Shot("five: only the first and the last lit (the last one's frame is gone)", { behind = ground })
			r:Sleep(0.5)
			r:Shot("the same, half a pulse later", { behind = ground })
			ground:Hide()
		end },
		{ key = "cost", title = "what each way costs", handsOff = true, run = function(r)
			local okTools, err = pcall(Tools)
			r:Verdict(okTools, "curves and calculators made, lines under 100% taken as the overflow"
				.. (okTools and "" or (": " .. tostring(err))))
			if not okTools then return end
			r:Fields("calculator out of a fight", {
				overflow = function() return calcs[1]:GetIncomingHealOverflowPercent() end,
				clampMode = function() return calcs[1]:GetIncomingHealClampMode() end,
				clamped = function()
					UnitGetDetailedHealPrediction("player", nil, calcs[1])
					return (select(4, calcs[1]:GetIncomingHeals()))
				end,
				incoming = function() return UnitGetIncomingHeals("player") end,
			})
			local function Cost(label, fn)
				local memory, at = collectgarbage("count"), debugprofilestop()
				local ok, why = pcall(function() for _ = 1, 1000 do fn() end end)
				local ms, kb = debugprofilestop() - at, collectgarbage("count") - memory
				r:Log(("cost %s: %.3f us a call, %.4f KB a call%s"):format(label, ms, kb / 1000,
					ok and "" or (", error " .. tostring(why))))
			end
			Cost("health curve (today)", function() return UnitHealthPercent("player", false, curves[3]) end)
			Cost("way A", function() return UnitHealthPercent("player", true, curves[3]) end)
			Cost("way B", function()
				UnitGetDetailedHealPrediction("player", nil, calcs[3])
				return calcs[3]:GetIncomingHeals()
			end)
		end },
		{ key = "heal", title = "a heal on the way, in a fight", run = function(r)
			if not pcall(Tools) then r:Skip("no curves or calculators (see cost)") return end
			Board()
			local seen = { casts = 0, predictions = 0 }
			local ears = CreateFrame("Frame")
			ears:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
			ears:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
			ears:RegisterUnitEvent("UNIT_HEAL_PREDICTION", "player")
			ears:SetScript("OnEvent", function(_, event, _, _, spell)
				if seen.landed then return end
				if event == "UNIT_HEAL_PREDICTION" then
					seen.predictions = seen.predictions + 1
					-- (The spell's id kept from us, a retail fight: a heal coming while you cast says it's one.)
					if seen.unknown and not seen.casting then seen.casting, seen.id = GetTime(), nil end
					if seen.casting then Freeze(2) end
				elseif event == "UNIT_SPELLCAST_START" then
					local id = Plain(spell)
					seen.casts = seen.casts + 1
					seen.unknown = id == nil and InCombatLockdown()
					local heals = id and C_Spell and C_Spell.IsSpellHelpful and Ask(C_Spell.IsSpellHelpful, id)
					r:Log(("cast start: spell %s helpful %s, in a fight %s"):format(tostring(id), tostring(heals),
						tostring(InCombatLockdown())))
					if heals and InCombatLockdown() then
						seen.casting, seen.id = GetTime(), id
						-- (Its heal may be known a moment after the cast starts.)
						C_Timer.After(0.4, function() if seen.casting and not seen.landed then Freeze(2) end end)
					end
				elseif seen.unknown and not seen.casting then
					seen.unknown = nil -- (that cast was no heal)
				elseif seen.casting and Plain(spell) == seen.id then
					seen.casting, seen.unknown = nil, nil
					C_Timer.After(0.6, function() Freeze(3) seen.landed = true end)
				end
			end)
			local ticker = C_Timer.NewTicker(0.2, function()
				if not seen.casting and not seen.landed then Freeze(1) end
			end)
			local _, answer = r:WaitFor("Fight a mob down to about HALF health, then ONE small heal with a cast time on yourself: it must not fill you.", {
				check = function() return seen.landed end, buttons = { "No heal here" } })
			ticker:Cancel()
			ears:UnregisterAllEvents()
			r:Log(("casts %d, UNIT_HEAL_PREDICTION for you %d"):format(seen.casts, seen.predictions))
			for name, why in pairs(failed) do r:Fail(name .. " errored: " .. why) end
			if answer == "No heal here" then
				r:Skip("no heal cast")
			else
				r:Verdict(next(failed) == nil, "every way took its secret values in a fight")
				r:Verdict(seen.predictions > 0, "UNIT_HEAL_PREDICTION came with the cast")
				r:Shot("the board: before, casting, landed")
			end
			board:Hide()
		end },
		{ key = "members", title = "the glow on real group frames", run = function(r)
			-- (Already in one: no ask. The kit waits for an ask's check to go false first, so it hung here with
			-- the group's frames up, run qfa2d, the user's report.)
			if #MemberFrames() == 0 then
				local _, answer = r:WaitFor("Be in a group with raid-style frames. No group? Click No group now.", {
					check = function() return #MemberFrames() > 0 end, buttons = { "No group now" } })
				if answer == "No group now" then r:Skip("no group: left for the confirm run") return end
			end
			-- The feature itself: everyone hidden whole, lit under 95%, you too.
			for key, value in pairs({ handleHealVision = true, visionsAll = true, outsideCineHeal = true, healVision = true,
				healVisionCritical = true,
				healVisionCriticalBelow = 0.95, healVisionCountHeals = true, healVisionYou = false, healVisionTankBelow = 0,
				healVisionHealerBelow = 0, healVisionShowBelow = 0, healVisionTankAlpha = 0.25, healVisionHealerAlpha = 0.25,
				healVisionMinAlpha = 0.25, healVisionFadeRange = 0 }) do r:Set(key, value) end
			for _, key in pairs(ns.HEAL_VISION_TABS) do
				if key ~= ns.HEAL_VISION_TABS.PLATES then r:Set(key, true) end
			end
			for _, role in ipairs(ns.HEAL_VISION_ROLES) do r:Set("healVisionOwn_" .. role, false) end
			ns.db.frameRules = ns.db.frameRules or {}
			r:Keep("rule", ns.db.frameRules.healVision or "<nil>")
			ns.db.frameRules.healVision = "not dead"
			ns.ApplyHealVisionFrames()
			r:Sleep(1)
			if not ns.HealVisionHere() then return r:Fail("Heal Vision isn't running here: nothing to look at") end
			local frames = MemberFrames()
			local function Glows()
				local made, shown = 0, 0
				for _, frame in ipairs(frames) do
					local glow = ns.HealVisionGlows[frame]
					if glow then
						made = made + 1
						if glow:IsShown() then shown = shown + 1 end
					end
				end
				return made, shown
			end
			local made, shown = Glows()
			r:Log(("%d member frame(s), %d glow(s) made, %d up"):format(#frames, made, shown))
			r:Log("(up = its frame shown; lit or not is a secret alpha, only the shots say)")
			r:Verdict(made > 0, "the feature made its glow on the group's frames")
			r:Shot("everyone hidden at 25%; lit only under 95% health", { behind = _G.CompactPartyFrame or frames[1] })
			if ns.TestSteps.Need(r, "fight") then
				r:WaitFor("Keep fighting until you or someone in the group has LOST some health.", { check = function() return false end,
					buttons = { "Someone's hurt" } })
				ns.ApplyHealVisionFrames()
				r:Sleep(0.6)
				shown = select(2, Glows())
				r:Verdict(InCombatLockdown() and shown > 0, ("in a fight %s: %d glow(s) up"):format(tostring(InCombatLockdown()), shown))
				r:Shot("in the fight: the hurt ones lit") -- (nothing put behind protected frames in a fight)
				r:Set("healVisionYou", true)
				r:Set("healVisionCritical", false)
				ns.ApplyHealVisionFrames()
				r:Sleep(0.6)
				shown = select(2, Glows())
				r:Verdict(shown == 0, "Critical glow off: none up, " .. shown)
				r:Shot("You always shown: yours in full, the rest at 25%")
			end
		end },
		-- (Run q7cae: the tank at about 87% had no glow under a 95% line in one shot, and had it in the next. A
		-- late change, or one the game sent with its unit hidden? And no heal there took anyone past a line.)
		{ key = "track", title = "each member through a fight, against the game's bars", run = function(r)
			if #MemberFrames() == 0 then -- (waited for, never skipped at once: q1d84 came to a druid alone)
				local _, answer = r:WaitFor("Get into a dungeon group with raid-style frames. No group today? Click No group now.", {
					check = function() return #MemberFrames() > 0 end, buttons = { "No group now" } })
				if answer == "No group now" then return r:Skip("no group") end
			end
			for key, value in pairs({ handleHealVision = true, visionsAll = true, outsideCineHeal = true, healVision = true,
				healVisionCritical = true, healVisionCriticalBelow = 0.97, healVisionCountHeals = true, healVisionYou = false,
				healVisionTankBelow = 0.97, healVisionHealerBelow = 0.97, healVisionShowBelow = 0.97, healVisionTankAlpha = 0.25,
				healVisionHealerAlpha = 0.25, healVisionMinAlpha = 0.25, healVisionFadeRange = 0 }) do r:Set(key, value) end
			for _, key in pairs(ns.HEAL_VISION_TABS) do
				if key ~= ns.HEAL_VISION_TABS.PLATES then r:Set(key, true) end
			end
			for _, role in ipairs(ns.HEAL_VISION_ROLES) do r:Set("healVisionOwn_" .. role, false) end
			ns.db.frameRules = ns.db.frameRules or {}
			r:Keep("rule", ns.db.frameRules.healVision or "<nil>")
			ns.db.frameRules.healVision = "not dead"
			ns.ApplyHealVisionFrames()
			if not ns.TestSteps.Need(r, "fight") then return end
			if not ns.HealVisionHere() then return r:Fail("Heal Vision isn't running here: nothing to look at") end
			local last, counts, hidden = {}, {}, {}
			local ears = CreateFrame("Frame")
			for _, event in ipairs({ "UNIT_HEALTH", "UNIT_HEAL_PREDICTION", "UNIT_AURA" }) do
				counts[event], hidden[event] = 0, 0
				ears:RegisterEvent(event)
			end
			ears:SetScript("OnEvent", function(_, event, unit)
				counts[event] = counts[event] + 1
				unit = Plain(unit)
				if type(unit) ~= "string" then hidden[event] = hidden[event] + 1 return end
				if event == "UNIT_HEALTH" then last[unit] = GetTime() end
			end)
			for i = 1, 12 do
				r:Shot(i .. " of 12: under 97% lit red; shown in full unless a heal takes them past it", { before = 0.1 })
				local now, line = GetTime(), {}
				for _, frame in ipairs(MemberFrames()) do
					local unit = Plain(frame.unit)
					local at = last[unit]
					line[#line + 1] = unit .. (at and (" %.2f"):format(now - at) or " -")
				end
				r:Log("  health changed, seconds before: " .. table.concat(line, ", ")
					.. (InCombatLockdown() and "" or " (out of the fight)"))
			end
			ears:UnregisterAllEvents()
			local lost = 0
			for event, count in pairs(counts) do
				r:Log(("  %s: %d, whose it was hidden in %d"):format(event, count, hidden[event]))
				lost = lost + hidden[event]
			end
			r:Verdict(counts.UNIT_HEALTH > 0, "health changes were heard: " .. counts.UNIT_HEALTH)
			r:Verdict(lost == 0, "none came with its unit hidden (Heal Vision drops those): " .. lost)
		end },
	},
})
end
