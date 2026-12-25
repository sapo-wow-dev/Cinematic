-- /cine debug eighttypes: Damage Vision's eight types and its one page (Visions/DamageTypes.lua, DamagePage.lua) in the
-- game. Offline (Tools/offline/damagetypes.lua, damagepage.lua) every type draws at every place, every control changes
-- its setting and old saves keep their look; here what only the game shows: its art, real letters, a fight's hidden totals.
--   1 update     the update of old saves ran; your type and look, logged
--   2 files      every picture of the game's the types use loads on this client (PASS/FAIL)
--   3 types      all eight side by side at #1, #2, #3 and #5 of 5, made up: a shot each
--   4 page       the page as it opens, each type picked with its line open, each other line: words and controls apart,
--                none cut (PASS/FAIL), shots; what a second of it costs
--   5 fight      one mob: all eight drawn with your own total, hidden as the game gives it in a fight, at each place;
--                and your real display (PASS/FAIL), one shot
-- Hands off but for the mob. Your settings are kept first and put back at the end. Into CinematicDB.eightTypesTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"
local STYLES = { "gap", "race", "duel", "medal", "orb", "podium", "call", "ladder" }
local CLASSES = { "MAGE", "ROGUE", "HUNTER", "PRIEST", "WARRIOR" }
-- (outsideCineDamage: the test runs with CineMode off.)
local FOR_PAGE = { visionsAll = true, damageVision = true, damageVisionLook = true, outsideCineDamage = true }

local function Ours(key) return type(key) == "string" and (key:find("^damageVision") or key == "visionsAll" or key == "outsideCineDamage") end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) and type(value) ~= "table" then made[key] = value end end
	return made
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshDamageVision then ns.RefreshDamageVision() end
	local P = ns.cardPages and ns.cardPages["Damage Vision"]
	if P then P.Layout() end
end
-- Yours kept, once a run, before the first change; the page on, its look as a new install's.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = Snap()
		for key in pairs(FOR_PAGE) do if was[key] == nil then was[key] = GONE end end
		r:Keep("was", was)
		-- (The game's own meter off: its card would cover the page. Run qbbaf's lesson.)
		if GetCVar("damageMeterEnabled") == "0" then
			r:Keep("meter", "0")
			SetCVar("damageMeterEnabled", "1")
			r:Log("the game's Damage Meter was off: on for the run")
		end
	end
	for key in pairs(Snap()) do
		if ns.DEFAULTS[key] ~= nil and type(ns.DEFAULTS[key]) ~= "table" then ns.db[key] = ns.DEFAULTS[key] end
	end
	for key, value in pairs(FOR_PAGE) do ns.db[key] = value end
	Redraw()
end

-- All eight side by side over the world, by the display's own code.
local board
local function Board()
	if board then return board end
	board = CreateFrame("Frame", nil, UIParent)
	board:SetFrameStrata("DIALOG")
	board:SetSize(1500, 460)
	board:SetPoint("CENTER", 0, 40)
	board.copies = {}
	for i, style in ipairs(STYLES) do
		local spot = CreateFrame("Frame", nil, board)
		spot:SetSize(370, 220)
		spot:SetPoint("TOPLEFT", (i - 1) % 4 * 376, -math.floor((i - 1) / 4) * 230)
		local copy = ns.NewDamageDisplay(spot, { style = style, still = true, ladderRows = 5 })
		copy:SetPoint("CENTER")
		board.copies[i] = copy
	end
	return board
end
-- Drawn at a place. total(i): the amount of the i-th. Gives how many drew, and the errors.
local function DrawAll(place, total, name)
	local rows, fine, errors = {}, 0, {}
	for i = 1, 5 do
		rows[i] = { name = name or "Player " .. i, totalAmount = total(i), classFilename = CLASSES[i], isLocalPlayer = i == place }
	end
	for i, copy in ipairs(Board().copies) do
		local ok, err = copy:Redress()
		if ok then ok, err = copy:Redraw(rows) end
		if ok then fine = fine + 1 else errors[#errors + 1] = STYLES[i] .. ": " .. tostring(err) end
	end
	return fine, table.concat(errors, " | ")
end

ns.TestKit.Define({
	name = "eighttypes",
	key = "eightTypesTest",
	title = "Damage Vision: eight types, one page",
	about = "the types in the game's own art, the new page in every view, and all of it drawn with a fight's hidden totals",
	needs = "Out of a fight, by a mob you can kill alone. Restart the game first (new files)",
	gamepad = false,
	files = { "Visions/DamageVision.lua", "Visions/DamageTypes.lua", "Visions/DamagePage.lua", "UI/CardKit.lua" },
	putBack = function(extra)
		if board then board:Hide() end
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do if value == GONE then ns.db[key] = nil else ns.db[key] = value end end
		if extra.meter then SetCVar("damageMeterEnabled", extra.meter) end
		Redraw()
		return "your Damage Vision settings back" .. (extra.meter and ", the game's meter off again" or "")
	end,
	steps = {
		{ key = "update", title = "your own settings after the update", handsOff = true, run = function(r)
			if not ns.NewDamageDisplay then return r:Skip("Visions left out") end
			r:Verdict(ns.db.damageTypesV1 == true, "the update of old saves ran")
			for _, key in ipairs({ "damageVision", "damageVisionStyle", "damageVisionFrame", "damageVisionRunners", "damageVisionLadderMedals",
				"damageVisionLook", "styleGeneral" }) do
				r:Log(("  yours: %s = %s"):format(key, tostring(ns.db[key])))
			end
		end },
		{ key = "files", title = "the game's art loads", handsOff = true, run = function(r)
			local T = ns.DamageTypes
			if not T then return r:Skip("Visions left out") end
			local probe, lost, count = UIParent:CreateTexture(nil, "BACKGROUND"), {}, 0
			probe:SetAlpha(0)
			local function Try(name, path)
				count = count + 1
				if probe:SetTexture(path) == false then lost[#lost + 1] = name .. " (" .. path .. ")" end
			end
			for name, art in pairs(T.ART) do Try(name, art[1]) end
			for name in pairs(T.FRAMES) do Try("frame " .. name, T.FramePath(name)) end
			probe:SetTexture(nil)
			probe:Hide()
			r:Verdict(#lost == 0, ("%d of %d load%s"):format(count - #lost, count, #lost > 0 and "; missing: " .. table.concat(lost, ", ") or ""))
		end },
		{ key = "types", title = "all eight, at four places", handsOff = true, run = function(r)
			if not ns.NewDamageDisplay then return r:Skip("Visions left out") end
			KeepYours(r)
			Board():Show()
			for _, place in ipairs({ 1, 2, 3, 5 }) do
				local fine, errors = DrawAll(place, function(i) return 1000 - i * 130 end)
				r:Verdict(fine == 8, ("#%d of 5: %d of 8 drew %s"):format(place, fine, errors))
				r:Shot(("all eight at #%d of 5"):format(place), { behind = board })
			end
			board:Hide()
			local missing = {}
			for name in pairs(ns.DamageTypes.missing) do missing[#missing + 1] = name end
			r:Verdict(#missing == 0, "no art fell back" .. (#missing > 0 and ": " .. table.concat(missing, ", ") or ""))
		end },
		{ key = "page", title = "the page, every view", handsOff = true, run = function(r)
			if not ns.CreateDamageVisionPanel then return r:Skip("Visions left out") end
			KeepYours(r)
			ns.OpenOptions("Damage Vision Look") -- (the old Style page's name: opens this one)
			r:Sleep(0.5)
			local P = ns.cardPages and ns.cardPages["Damage Vision"]
			local up = P and r:WaitStable(function()
				local frame = P.cards[1].frame
				return frame:IsVisible() and (Steps.Num(frame:GetEffectiveAlpha()) or 0) > 0.9
			end, 0.3, 6, 0.1)
			if not r:Verdict(up, "the old page's name opens it, seen") then return end
			local content, count, bad = P.cards[1].frame:GetParent(), 0, 0
			local small = {}
			for _, tile in ipairs(P.tiles) do if tile.copy then small[tile.copy] = true end end
			local function InTile(region)
				local parent = region:GetParent()
				while parent and parent ~= content do
					if small[parent] then return true end
					parent = parent:GetParent()
				end
			end
			-- (A line brought up under the picture, else the shot shows none of what it opened: run qe498.)
			local function BringUp(row)
				local canvas = ns.settingsCanvases["Damage Vision"]
				local scroll, top, at = canvas and canvas.scroll, Steps.Num(content:GetTop()), Steps.Num(row:GetTop())
				if ns.noRealLayout or not (scroll and top and at) then return end
				local range = Steps.Num(scroll:GetVerticalScrollRange()) or 0
				scroll:SetVerticalScroll(math.max(0, math.min(range, top - at - 4)))
			end
			local function Look(name, shot)
				r:Sleep(0.1)
				count = count + 1
				-- (Not a tile's own little display: drawn smaller, its places aren't in the page's units.)
				local lines = ns.noRealLayout and {} or Steps.Collisions(content, { inside = content, slack = 2, skip = InTile })
				if #lines > 0 then
					bad = bad + 1
					r:Fail(name .. ": " .. table.concat(lines, " | "):sub(1, 500))
				end
				if shot then r:Shot(name, { behind = _G.SettingsPanel }) end
			end
			Look("page as it opens", true)
			P.Pause(true)
			for _, tile in ipairs(P.tiles) do
				tile:Click()
				P.Open(P.Own, true)
				if ns.db.damageVisionStyle ~= tile.value then r:Fail(tile.value .. ": its tile picks " .. tostring(ns.db.damageVisionStyle)) end
				Look("page " .. tile.value, true)
			end
			P.Open(P.Own, false)
			for _, card in ipairs(P.cards) do
				if card.more then
					P.moreOpen = true
					P.Layout()
					Look("page More")
				end
				for _, row in ipairs(card.lines) do
					if row.sub and row ~= P.Own and row:IsShown() then
						P.Open(row, true)
						r:Sleep(0.1)
						BringUp(row)
						Look("page " .. row.label, true)
						P.Open(row, false)
					end
				end
			end
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
			P.Pause(false)
			local update = P.Loop:GetScript("OnUpdate")
			if r:Verdict(P.Loop:IsShown() and update, "the fight plays while it's open") then
				local began = debugprofilestop()
				for _ = 1, 20 do update(P.Loop, 1.01) end
				r:Log(("cost: %.2f ms a second of the open page"):format((debugprofilestop() - began) / 20))
			end
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			r:Verdict(not P.Loop:IsVisible(), "closed: nothing of it runs")
		end },
		{ key = "fight", title = "a fight's hidden totals", run = function(r)
			if not (ns.NewDamageDisplay and ns.DamageVisionMeter) then return r:Skip("Visions left out") end
			KeepYours(r)
			ns.db.damageVisionAlways, ns.db.damageVisionMeterHidden, ns.db.damageVisionSpot = true, false, "meter"
			Redraw()
			Board() -- (made before the fight)
			if not Steps.Need(r, "fight") then return r:Skip("no fight") end
			local M, row = ns.DamageVisionMeter, nil
			local session = Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current
			local got = r:WaitStable(function()
				local rows = M.Rows(session, M.MeterType())
				row = rows and rows[1]
				return row ~= nil and InCombatLockdown()
			end, 0.2, 30, 0.2)
			if not r:Verdict(got, "you're on the game's meter, in the fight") then return end
			local hidden = issecretvalue and issecretvalue(row.totalAmount) and true or false
			r:Log("your total in the fight is " .. (hidden and "hidden (secret)" or "plain"))
			board:Show()
			for _, place in ipairs({ 1, 3, 5, 2 }) do
				local fine, errors = DrawAll(place, function() return row.totalAmount end, row.name)
				r:Verdict(fine == 8, ("in the fight, #%d of 5: %d of 8 drew %s"):format(place, fine, errors))
			end
			local real = _G.CinematicDamageVision
			local shows = r:WaitStable(function()
				return real and real:IsShown() and (Steps.Num(real:GetAlpha()) or 0) > 0.5 and real.types and real.types.medal
					and real.types.medal:IsShown() and true or false
			end, 0.2, 5, 0.1)
			local allowed, why = M.Allowed()
			r:Verdict(shows, "your real display is up, a Medal" .. (allowed and "" or " (hidden: " .. tostring(why) .. ")")
				.. (real and "" or " (no such frame)"))
			r:Shot("all eight in the fight", { behind = board })
			board:Hide()
			r:Shot("your real display in the fight")
		end },
	},
})
