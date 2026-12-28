-- /cine debug plateclick: a nameplate you can't see takes no clicks
-- (Plates/PlateClicks.lua). No mouse: the mouseover finds a unit's body too,
-- and units move (runs qa8d7 to q6376). Each plate is asked instead: the game
-- answers GetHitTestPoints with an empty list for a cleared plate, and refuses
-- ("restricted regions") for one that has a hit area (run qbea9, which also
-- showed a cleared plate takes no mouse). Out of combat, plates in view, a
-- weak mob nearby.
--   1 fade   hands off: CineMode off, on (hidden plates have no hit area),
--            off again (all given back within 0.2 s), turned round half way
--   2 fight  attack a mob: every plate given back as the fight starts,
--            nothing blocked, hidden ones cleared again after
-- CineMode put back at the end. Dev copy only.
local _, ns = ...

-- Every plate but your own and the game's name-only ones (it clears those
-- itself), counted by how it looks and whether it has a hit area.
local function Count(r, label)
	local own = C_NamePlate.GetNamePlateForUnit("player")
	local c = { shown = 0, shownArea = 0, hidden = 0, hiddenArea = 0, fading = 0, fadingArea = 0 }
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local frame = plate.UnitFrame
		local okName, nameOnly = pcall(function() return frame:IsShowOnlyName() end)
		if plate ~= own and frame and not (okName and nameOnly) then
			local ok, points = pcall(plate.GetHitTestPoints, plate)
			local area = not ok or #points > 0
			local alpha = frame:GetEffectiveAlpha()
			local how = alpha >= 0.99 and "shown" or alpha <= 0.01 and "hidden" or "fading"
			c[how] = c[how] + 1
			if area then c[how .. "Area"] = c[how .. "Area"] + 1 end
		end
	end
	r:Log(("%s: shown %d (%d with a hit area), hidden %d (%d), fading %d (%d); in CineMode %s %s, bar %s"):format(label,
		c.shown, c.shownArea, c.hidden, c.hiddenArea, c.fading, c.fadingArea, tostring(ns.lastCinematic and true or false),
		ns.lastCinematic and "" or tostring(ns.cineOffCode),
		tostring(_G.ActionButton1 and _G.ActionButton1:IsMouseClickEnabled())))
	return c
end

local function CineMode(on)
	if (ns.IsCineModeOn() and true or false) ~= on then Cinematic_ToggleCineMode() end
end

local function AllHaveArea(c)
	return c.shownArea == c.shown and c.hiddenArea == c.hidden and c.fadingArea == c.fading
		and c.shown + c.hidden + c.fading > 0
end

ns.TestKit.Define({
	name = "plateclick",
	key = "plateClickTest",
	title = "Click-through nameplates",
	about = "a hidden plate has no hit area, through CineMode's fades and a fight",
	needs = "Out of combat, plates in view and a weak mob nearby",
	settings = { "handlePlates", "plateAlwaysYourMouseover", "nameAlwaysYourMouseover" },
	cvars = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowFriendlyNPCs" },
	cineMode = true,
	gamepad = false,
	context = function()
		return ("CineMode %s, Nameplates page %s, PlateClicks %s"):format(tostring(ns.IsCineModeOn()),
			tostring(ns.db.handlePlates), tostring(ns.PlateClicks ~= nil))
	end,
	putBack = function(extra)
		if extra.cine ~= nil then
			CineMode(extra.cine)
			return "CineMode " .. (extra.cine and "on" or "off") .. " as before"
		end
		return "nothing of its own"
	end,
	steps = {
		{ key = "fade", title = "hands off: every plate through CineMode's fades", run = function(r)
			r:Require(ns.PlateClicks, "PlateClicks loaded")
			r:Require(not InCombatLockdown(), "out of combat")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			r:Set("plateAlwaysYourMouseover", false)
			r:Set("nameAlwaysYourMouseover", false)
			CineMode(false)
			r:Sleep(3)
			local c = Count(r, "CineMode off")
			r:Verdict(AllHaveArea(c), "CineMode off: every plate has its hit area")
			CineMode(true)
			r:Sleep(4)
			c = Count(r, "CineMode on, settled")
			r:Verdict(c.hidden > 0, ("CineMode hides plates here (%d)"):format(c.hidden))
			r:Verdict(c.hiddenArea == 0, ("no hidden plate has a hit area (%d do)"):format(c.hiddenArea))
			r:Verdict(c.shownArea == c.shown, "every plate still shown has one")
			CineMode(false)
			r:Sleep(0.2)
			c = Count(r, "0.2 s into the fade in")
			r:Verdict(AllHaveArea(c), "all given back within 0.2 s of the fade in starting")
			r:Sleep(3)
			c = Count(r, "CineMode off again")
			r:Verdict(AllHaveArea(c), "and still there once shown")
			CineMode(true)
			r:Sleep(0.5)
			Count(r, "turning round, 0.5 s out")
			CineMode(false)
			r:Sleep(0.3)
			c = Count(r, "turned back, 0.3 s in")
			r:Verdict(AllHaveArea(c), "turned round half way: every plate has its hit area")
		end },
		{ key = "fight", title = "a fight: plates given back, cleared after", run = function(r)
			r:Require(ns.PlateClicks, "PlateClicks loaded")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			CineMode(true)
			-- (Run q36c9: the only plate there was one CineMode keeps up, so the
			-- fight started with nothing cleared and proved nothing.)
			r:WaitFor("Go where a nameplate is hidden, with a weak mob nearby. Don't attack yet", { check = function()
				return ns.PlateClicks.Count() > 0
			end })
			r:Sleep(1)
			local c = Count(r, "before the fight")
			r:Verdict(c.hidden > 0 and c.hiddenArea == 0, "hidden plates have no hit area before the fight")
			ns.TestSteps.Need(r, "fight")
			r:Sleep(0.5)
			c = Count(r, "in the fight")
			r:Verdict(AllHaveArea(c), ("in the fight: every plate has its hit area (%d on our list)"):format(
				ns.PlateClicks.Count()))
			ns.TestSteps.Need(r, "outOfFight")
			r:Sleep(8)
			c = Count(r, "8 s after the fight")
			r:Verdict(c.hiddenArea == 0, "hidden plates cleared again after")
		end },
	},
})

-- /cine debug platestack: what lifts a plate far over its mob, by the game's
-- stacking (Tools/tests/plate-stacking.md). Run q1155: a pirate's plate stood
-- ~50 px over the target's with CineMode off, ~430 px in it, no plate asleep.
-- The game spaces plates by what is drawn on them, and a plate's place can't
-- be read, so each enemy plate gets a colored square (your target's magenta)
-- and the screenshots are measured, one thing changed at a time.
-- (In this file, not one of its own: a new file needs a game restart.)
-- The user: "only happens with quest vision on". Its mark's flash had no size
-- till it first flashed, so it was its file's, 512 across, on every marked plate.
--   1 cause  hands off once you stand there. In CineMode: as it is (the flash
--            fixed), the old flash, that with a box of one size on every plate,
--            as it is; Quest Sense's answer held on the marks, that with the
--            box; nothing of ours; your target's plate faded, then hidden;
--            stacking off. Every part's size in the log. (Proven, run q3bfd.)
--   2 box    the fix (ns.PlateStack, Plates/PlateClicks.lua), still hands off:
--            your target's plate faded the old way, with nothing measured, with
--            a 1 px box; Quest Sense's light with the fix.
--   3 fight  target an enemy away from those two and cast at it, standing
--            still: the first plate faded, the fight starting, then the old way
--            and the fix in turn, that one faded and then the others.
--   4 name   enemies by their name alone (the Names rows, as an enemy player's
--            minions are) beside your target's whole plate, hands off: the old
--            way (the unseen bar's room kept), no room, the old way, no room.
do
	local Steps = ns.TestSteps
	local STACK = "nameplateStackingTypes"
	local COLORS = { { "magenta", 1, 0, 1 }, { "cyan", 0, 1, 1 }, { "yellow", 1, 1, 0 }, { "green", 0, 1, 0 },
		{ "blue", 0, 0, 1 }, { "white", 1, 1, 1 } }
	local CVARS = { STACK, "nameplateOverlapV", "nameplateOverlapH", "nameplateMotionSpeed", "nameplateShowEnemies",
		"nameplateShowAll", "nameplateForceShowUnitName", "nameplateTargetRadialPosition", "nameplateSize", "nameplateMinScale",
		"nameplateMaxScale", "nameplateMinScaleDistance", "nameplateMaxScaleDistance", "nameplateSelectedScale" }
	local seen = {} -- { plate =, unit =, color = }, your target's first
	local boxes, marks, boxed = {}, {}, {} -- (kept for good: a frame can't be thrown away)
	local hiding = {} -- [region or frame] = true: shown before, held hidden
	local oldFlash, answering = {}, {} -- (the marks changed: see OldFlash, Answer)
	local targetMode -- "faded" or "hidden": your target's plate; nil: left alone
	local driver = CreateFrame("Frame")
	driver:Hide()
	-- [plate] = "unseen" (faded to nothing; out of a fight its frame hidden too, as one asleep) or "seen" (at full):
	-- what ns.PlateStack is told of it, whatever CineMode's fades say.
	local held = {}
	local RealSeen
	local calmHidden = false

	local function EnemyPlates()
		local list = {}
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = plate.UnitFrame and Steps.UnitOf(plate)
			if unit and ns.Flag(UnitCanAttack("player", unit)) and not ns.Flag(UnitIsDead(unit)) then
				list[#list + 1] = { plate = plate, unit = unit }
			end
		end
		table.sort(list, function(a, b) return a.unit < b.unit end)
		return list
	end

	-- What on a unit frame is ours: made on it, and not under a name of the
	-- game's.
	local function Ours(unitFrame)
		local game = {}
		for key, value in pairs(unitFrame) do
			if type(value) == "table" and not tostring(key):find("^cine") then game[value] = true end
		end
		local list = {}
		for _, region in ipairs({ unitFrame:GetRegions() }) do
			if not game[region] then list[#list + 1] = region end
		end
		for _, child in ipairs({ unitFrame:GetChildren() }) do
			if not game[child] then list[#list + 1] = child end
		end
		return list
	end

	-- Each frame: the game and our own code show these again.
	local function Hold()
		for part in pairs(hiding) do part:Hide() end
		for plate, how in pairs(held) do
			local frame = plate.UnitFrame
			if frame then
				local up = how == "seen" or not calmHidden or InCombatLockdown()
				if up ~= ns.Flag(frame:IsShown()) then frame:SetShown(up) end
				frame:SetAlpha(how == "seen" and 1 or 0)
			end
		end
		local target = seen[1] and seen[1].plate.UnitFrame
		if target and targetMode then
			if targetMode == "hidden" then
				target:Hide()
			else
				if not target:IsShown() then target:Show() end
				target:SetAlpha(0)
			end
		end
	end
	driver:SetScript("OnUpdate", Hold)
	ns.plateStackHold = function() if driver:IsShown() then Hold() end end -- (Tools/offline/platestackkit.lua)

	local function HideOurs()
		for _, each in ipairs(seen) do
			local frame = each.plate.UnitFrame
			for _, part in ipairs(frame and Ours(frame) or {}) do
				if ns.Flag(part:IsShown()) then hiding[part] = true end
			end
		end
		local n = 0
		for _ in pairs(hiding) do n = n + 1 end
		return n
	end
	local function ShowOurs()
		for part in pairs(hiding) do pcall(part.Show, part) end
		wipe(hiding)
	end

	local function MakeFrames()
		for i, color in ipairs(COLORS) do
			if not marks[i] then
				local box = CreateFrame("Frame", nil, UIParent)
				local clear = box:CreateTexture(nil, "BACKGROUND") -- (the game measures what is drawn)
				clear:SetColorTexture(0, 0, 0, 0)
				clear:SetAllPoints()
				boxes[i] = box
				local mark = CreateFrame("Frame", nil, UIParent)
				mark:SetSize(12, 12)
				local fill = mark:CreateTexture(nil, "OVERLAY")
				fill:SetColorTexture(color[2], color[3], color[4], 1)
				fill:SetAllPoints()
				mark:Hide()
				marks[i] = mark
			end
		end
	end

	local function Gather(r)
		MakeFrames()
		wipe(seen)
		local target = C_NamePlate.GetNamePlateForUnit("target")
		for _, each in ipairs(EnemyPlates()) do
			if each.plate == target then table.insert(seen, 1, each) else seen[#seen + 1] = each end
		end
		while #seen > #COLORS do table.remove(seen) end
		local words = {}
		for i, each in ipairs(seen) do
			each.color = COLORS[i][1]
			marks[i]:SetParent(each.plate)
			marks[i]:SetFrameStrata("HIGH")
			marks[i]:ClearAllPoints()
			marks[i]:SetPoint("CENTER", each.plate, "CENTER")
			marks[i]:Show()
			words[#words + 1] = each.color .. " " .. each.unit .. (each.plate == target and " (target)" or "")
		end
		r:Log("marked: " .. table.concat(words, ", "))
	end

	-- A box on a plate (its size), or the plate its own measure again (nil).
	local function Box(i, wide, high)
		local each = seen[i]
		local ok, err
		if wide then
			ok, err = pcall(function()
				boxes[i]:SetParent(each.plate)
				boxes[i]:SetSize(wide, high)
				boxes[i]:ClearAllPoints()
				boxes[i]:SetPoint("CENTER", each.plate, "CENTER")
				each.plate:SetStackingBoundsFrame(boxes[i])
			end)
			if ok then boxed[each.plate] = true end
		else
			ok, err = pcall(each.plate.SetStackingBoundsFrame, each.plate, each.plate)
			if ok then boxed[each.plate] = nil end
		end
		return ok, err
	end

	local function Stacking(on)
		return pcall(C_CVar.SetCVarBitfield, STACK, (Enum.NamePlateStackType and Enum.NamePlateStackType.Enemy) or 1, on)
	end
	-- The quest marks on the plates: { art =, texture =, size = }.
	local function QuestMarks()
		local list = {}
		for texture, what in pairs(ns.QuestMarkShows and ns.QuestMarkShows() or {}) do
			local art = ns.QuestMarkArt(texture)
			for _, each in ipairs(EnemyPlates()) do
				if art and what.unit == each.unit and ns.Flag(texture:IsVisible()) then
					list[#list + 1] = { art = art, texture = texture, size = what.size or 28 }
				end
			end
		end
		return list
	end
	-- The mark's flash as it was till 2026-12-26 (see-through, no size of its own), or as it is.
	local function OldFlash(r, on)
		for _, mark in ipairs(on and QuestMarks() or oldFlash) do
			local flash = mark.art.flash
			flash:SetSize(on and 0 or 1, on and 0 or 1)
			flash:SetShown(on)
			if on then
				oldFlash[#oldFlash + 1] = mark
				if r then
					local ok, wide, high = pcall(flash.GetSize, flash)
					r:Log("the old flash's size: " .. (ok and Steps.Show(wide) .. " x " .. Steps.Show(high) or "unreadable"))
				end
			end
		end
		if not on then wipe(oldFlash) end
	end
	-- Quest Sense's answer held as it is a moment in (its shaft and flash are bigger than the mark).
	local function Answer(on)
		for _, mark in ipairs(on and QuestMarks() or answering) do
			ns.DrawQuestAnswer(mark.texture, on and 0.3 or -1, mark.size, 1)
			if on then answering[#answering + 1] = mark end
		end
		if not on then wipe(answering) end
	end
	local function BoxAll(r, on)
		local good, why = 0, nil
		for i in ipairs(seen) do
			local ok, err = Box(i, on and 130, on and 34)
			if ok then good = good + 1 else why = err end
		end
		if on then
			r:Verdict(good == #seen, ("one box size taken on %d of %d plates%s"):format(good, #seen,
				why and (" (" .. tostring(why) .. ")") or ""))
		end
	end

	-- The parts of the first two plates with a size, the tallest first: what the game may measure.
	local function Sizes(r, label)
		for i = 1, math.min(3, #seen) do
			local list = {}
			local root = seen[i].plate
			local function Walk(frame, path, depth)
				if depth > 6 or #list > 300 then return end
				local names = {}
				for key, value in pairs(frame) do if type(value) == "table" then names[value] = tostring(key) end end
				for _, get in ipairs({ "GetRegions", "GetChildren" }) do
					local ok, found = pcall(function() return { frame[get](frame) } end)
					for n, part in ipairs(ok and found or {}) do
						local name = path .. "." .. (names[part] or (part:GetObjectType() .. n))
						local okSize, wide, high = pcall(part.GetSize, part)
						wide, high = okSize and Steps.Num(wide), okSize and Steps.Num(high)
						local okScale, scale = pcall(part.GetEffectiveScale, part)
						list[#list + 1] = { name = name, wide = wide or 0, high = high or 0, scale = okScale and Steps.Num(scale) or 0,
							shown = ns.Flag(part:IsVisible()), alpha = Steps.Num(part:GetAlpha()) }
						if get == "GetChildren" then Walk(part, name, depth + 1) end
					end
				end
			end
			Walk(root, "plate", 1)
			table.sort(list, function(a, b) return a.high * a.scale > b.high * b.scale end)
			local out, shown = {}, 0
			for _, part in ipairs(list) do
				if part.shown and shown < 14 then
					shown = shown + 1
					out[shown] = ("%s %.0fx%.0f scale %.2f alpha %s"):format(part.name, part.wide, part.high, part.scale,
						part.alpha and ("%.2f"):format(part.alpha) or "?")
				end
			end
			r:Log(("sizes %s, %s, %d parts: %s"):format(label, seen[i].color, #list, table.concat(out, " | ")))
		end
	end

	local function CVars(r, label)
		local out = {}
		for i, name in ipairs(CVARS) do out[i] = name .. "=" .. tostring(GetCVar(name)) end
		r:Log("settings " .. label .. ": " .. table.concat(out, " "))
	end

	local function State(r, label, wait)
		driver:Show()
		r:Sleep(wait or 2.2)
		local gone = {}
		for _, each in ipairs(seen) do
			if C_NamePlate.GetNamePlateForUnit(each.unit) ~= each.plate then gone[#gone + 1] = each.color end
		end
		r:Verdict(gone[1] ~= "magenta", ("%s: your target's plate still there%s"):format(label,
			#gone > 0 and (", gone: " .. table.concat(gone, " ")) or ""))
		r:Shot(label, { before = 0.4 })
	end

	-- first: the first plate faded and the others at full, or the other way round. fix: ns.PlateStack's way (nil: the old one).
	local function Fade(first, fix)
		local stack = ns.PlateStack
		if not RealSeen then
			RealSeen = stack.Seen
			stack.Seen = function(plate, shows)
				if held[plate] then shows = held[plate] == "seen" end
				return RealSeen(plate, shows)
			end
		end
		stack.off = true -- (let go of first, so another way is set afresh)
		for plate in pairs(held) do stack.Seen(plate) end
		stack.off, stack.way = fix == nil, fix or "hidden"
		for i, each in ipairs(seen) do
			held[each.plate] = (i == 1) == first and "unseen" or "seen"
			stack.Seen(each.plate)
		end
	end
	local function Unfade()
		calmHidden = false
		local stack = ns.PlateStack
		if not (stack and RealSeen) then return end
		stack.off, stack.way, stack.Seen, RealSeen = nil, "hidden", RealSeen, nil
		for plate in pairs(held) do
			held[plate] = nil
			stack.Seen(plate, true)
			local frame = plate.UnitFrame
			if frame then pcall(frame.Show, frame) pcall(frame.SetAlpha, frame, 1) end
		end
	end
	-- What ns.PlateStack told the game of each plate, against what it should have.
	local function Told(r, label, first, fix)
		local words, good = {}, true
		for i, each in ipairs(seen) do
			local told = ns.PlateStack.Told(each.plate)
			words[i] = each.color .. " " .. tostring(told or "own")
			if told ~= ((fix and (i == 1) == first) and "unseen" or nil) then good = false end
		end
		r:Verdict(good, label .. ": the game told " .. table.concat(words, ", "))
	end
	local function Light(on)
		for _, each in ipairs(seen) do ns.PlateStack.Light(each.plate, on) end
	end

	local function LetGo()
		driver:Hide()
		Unfade()
		-- (Stopped in the name step's old way: every plate told afresh.)
		if ns.PlateStack and ns.PlateStack.off then
			ns.PlateStack.off = nil
			for i, each in ipairs(seen) do
				ns.PlateStack.Seen(each.plate, i == 1 or ns.PlateBodyLevel(each.unit, each.plate) > 0)
			end
		end
		if ns.PlateStack then Light(false) end
		ShowOurs()
		if targetMode then
			targetMode = nil
			local frame = seen[1] and seen[1].plate.UnitFrame
			if frame then pcall(frame.Show, frame) pcall(frame.SetAlpha, frame, 1) end
		end
		OldFlash(nil, false)
		Answer(false)
		for plate in pairs(boxed) do pcall(plate.SetStackingBoundsFrame, plate, plate) end
		wipe(boxed)
		for i, mark in ipairs(marks) do
			mark:Hide()
			mark:SetParent(UIParent)
			mark:ClearAllPoints()
			boxes[i]:SetParent(UIParent)
			boxes[i]:ClearAllPoints()
		end
		wipe(seen)
	end

	-- What the start waits for, and the line that says what it sees.
	-- (Run qd2af: asked for 4 plates, two over 0.9 alpha, and said nothing of what was missing. The user stood
	-- there with a target for 48 s and nothing happened. Now two plates, one your target's, or the button.)
	local function Look(anyEnemy)
		local target = C_NamePlate.GetNamePlateForUnit("target")
		local list, alphas, mine = EnemyPlates(), {}, false
		for i, each in ipairs(list) do
			local alpha = Steps.Num(each.plate.UnitFrame:GetAlpha())
			alphas[i] = (alpha and ("%.2f"):format(alpha) or "?") .. (ns.Flag(each.plate.UnitFrame:IsShown()) and "" or " hidden")
			if each.plate == target then mine = true end
		end
		local marked = #QuestMarks()
		return mine and #list >= 2 and (anyEnemy or marked > 0), ("%d enemy nameplates (alpha %s), %d with a quest icon, %s"):format(#list,
			table.concat(alphas, ", "), marked,
			mine and "your target's is one" or target and "your target isn't an enemy you can attack" or "no target with a nameplate")
	end
	local START = "Start now"
	local function StandThere(r, anyEnemy)
		local ready, line = Look(anyEnemy)
		r:Log("at the start: " .. line)
		if ready then return end
		local ticker
		ticker = C_Timer.NewTicker(1, function()
			if ns.TestKit.Running() ~= r or r.stopped then ticker:Cancel() return end
			local _, now = Look(anyEnemy)
			r:Sub("It sees " .. now)
		end)
		r:WaitFor(anyEnemy and "Go to weak enemies. Stand near two right beside each other, a third apart from them, and target one of the two"
			or "Stand near two quest mobs right beside each other, quest icons showing, and target one. It starts by itself, or click Start now",
			{ check = function() return (Look(anyEnemy)) end, buttons = not anyEnemy and { START } or nil })
		ticker:Cancel()
		r:Log("it started with: " .. select(2, Look(anyEnemy)))
	end

	ns.TestKit.Define({
		name = "platestack",
		key = "plateStackTest",
		title = "What lifts nameplates far over their mob",
		about = "one plate over another by the game's stacking, one thing changed at a time",
		needs = "Weak enemies, two of them right beside each other and a third apart from them, and Faerie Fire or a weak spell",
		files = { "Plates/PlateClicks.lua", "Visions/QuestMarks.lua" },
		cvars = CVARS,
		gamepad = false,
		putBack = function(extra)
			LetGo()
			if extra.stacking ~= nil then
				pcall(C_CVar.SetCVar, STACK, extra.stacking)
				return "stacking back to " .. tostring(extra.stacking)
			end
			return "plates let go"
		end,
		steps = {
			{ key = "cause", title = "what lifts a plate, in CineMode",
				proven = "platestack run 3 (q3bfd): the mark's flash and Quest Sense's light lift, a faded plate pushes, a hidden one doesn't", run = function(r)
				r:Require(not InCombatLockdown(), "out of combat")
				r:Require(C_CVar and C_CVar.SetCVarBitfield and GetCVar(STACK), "this client has nameplate stacking")
				r:Require(not (ns.addonPlateAlpha or ns.addonPlateHidden), "no nameplate addon draws the plates")
				r:Keep("stacking", GetCVar(STACK))
				Stacking(true)
				if not Steps.Cine(r, true) then return end
				StandThere(r)
				r:Prompt("Hands off for about 40 seconds", "Don't move, turn the camera or attack", nil, nil, true)
				r:Sleep(2)
				Gather(r)
				r:Require(#seen >= 2, "two enemy nameplates to compare")
				CVars(r, "in CineMode")
				r:Verdict(#QuestMarks() > 0, #QuestMarks() .. " quest icons on enemy plates")
				State(r, "1 as it is")
				Sizes(r, "as it is")
				OldFlash(r, true)
				State(r, "2 the old flash")
				Sizes(r, "the old flash")
				BoxAll(r, true)
				State(r, "3 the old flash, one box size")
				BoxAll(r, false)
				OldFlash(r, false)
				State(r, "4 as it is again")
				Answer(true)
				State(r, "5 Quest Sense's answer")
				BoxAll(r, true)
				State(r, "6 Quest Sense's answer, one box size")
				BoxAll(r, false)
				Answer(false)
				r:Verdict(HideOurs() > 0, "our parts found to hide")
				State(r, "7 nothing of ours")
				ShowOurs()
				marks[1]:Hide() -- (your target's plate to draw nothing at all)
				targetMode = "faded"
				State(r, "8 the target's plate faded")
				targetMode = "hidden"
				State(r, "9 the target's plate hidden")
				targetMode = nil
				local frame = seen[1].plate.UnitFrame
				if frame then frame:Show() frame:SetAlpha(1) end
				marks[1]:Show()
				Stacking(false)
				State(r, "10 stacking off")
				Stacking(true)
				r:Verdict(not InCombatLockdown(), "no fight all through")
				LetGo()
			end },
			{ key = "box", title = "the fix, hands off",
				proven = "platestack run 4 (q7407): a hidden box measures as nothing (as a 1 px one), Quest Sense's light no longer lifts", run = function(r)
				r:Require(not InCombatLockdown(), "out of combat")
				r:Require(ns.PlateStack, "ns.PlateStack loaded")
				r:Require(not (ns.addonPlateAlpha or ns.addonPlateHidden), "no nameplate addon draws the plates")
				r:Keep("stacking", GetCVar(STACK))
				Stacking(true)
				if not Steps.Cine(r, true) then return end
				StandThere(r)
				r:Prompt("Stop there. Hands off for about 25 seconds", "Don't move or turn the camera", nil, nil, true)
				r:WaitFor("Stand still", { handsOff = true, check = function() return (Steps.Num(GetUnitSpeed("player")) or 0) == 0 end })
				r:Sleep(2)
				Gather(r)
				r:Require(#seen >= 2, "two enemy nameplates to compare")
				Fade(true, nil)
				State(r, "1 the first faded, old way")
				Told(r, "1", true, nil)
				Fade(true, "hidden")
				State(r, "2 the first faded, nothing measured")
				Told(r, "2", true, "hidden")
				Fade(true, "tiny")
				State(r, "3 the first faded, a 1 px box")
				Told(r, "3", true, "tiny")
				Unfade()
				Answer(true)
				State(r, "4 Quest Sense's light, old way")
				Light(true)
				State(r, "5 Quest Sense's light, the fix")
				Answer(false)
				Light(false)
				r:Verdict(not InCombatLockdown(), "no fight all through")
			end },
			{ key = "fight", title = "through a fight's start", run = function(r)
				r:Require(ns.PlateStack, "ns.PlateStack loaded")
				r:Require(not (ns.addonPlateAlpha or ns.addonPlateHidden), "no nameplate addon draws the plates")
				if InCombatLockdown() and not Steps.Need(r, "outOfFight") then return end
				r:Keep("stacking", GetCVar(STACK))
				Stacking(true)
				if not Steps.Cine(r, true) then return end
				-- (Any enemies: run q7407 was left at level 45 pirates, too strong to stand still for. Your target is
				-- the one faded, so it must be one of the pair: no Start now here.)
				StandThere(r, true)
				Gather(r)
				r:Require(#seen >= 2, "two enemy nameplates to compare")
				r:WaitFor("Stay where you are. Target another enemy, away from those two. Don't attack yet",
					{ check = function()
						local target = C_NamePlate.GetNamePlateForUnit("target")
						if not (target and ns.Flag(UnitCanAttack("player", "target"))) then return false end
						return target ~= seen[1].plate and target ~= seen[2].plate
					end })
				calmHidden = true
				Fade(true, "hidden")
				State(r, "6 before the fight, the first asleep")
				r:WaitFor("Cast Faerie Fire (or a weak spell) at your target, so it lives. Then hands off for 15 seconds: don't move, turn or attack",
					{ events = { "PLAYER_REGEN_DISABLED" } })
				State(r, "7 the fight starting, the fix", 0.2)
				State(r, "8 in the fight, the fix", 1)
				Told(r, "8", true, "hidden")
				Fade(true, nil)
				State(r, "9 in the fight, old way", 1.8)
				Told(r, "9", true, nil)
				Fade(false, nil)
				State(r, "10 the others faded, old way", 1.8)
				Fade(false, "hidden")
				State(r, "11 the others faded, the fix", 1.8)
				Told(r, "11", false, "hidden")
				r:Verdict(InCombatLockdown(), "in the fight all through")
				LetGo()
			end },
			{ key = "name", title = "a name alone takes no room",
				proven = "platestack run 7 (q4362): a name beside the target's whole plate comes down 36 px with no room, twice", run = function(r)
				r:Require(ns.PlateStack, "ns.PlateStack loaded")
				r:Require(not (ns.addonPlateAlpha or ns.addonPlateHidden), "no nameplate addon draws the plates")
				if InCombatLockdown() and not Steps.Need(r, "outOfFight") then return end
				r:Keep("stacking", GetCVar(STACK))
				Stacking(true)
				-- (Enemies' names on, their nameplates off, your target's plate on: whatever this character has.)
				for _, key in ipairs({ "handlePlates", "handleNames", "nameAlwaysHostileNPCs", "nameAlwaysNeutralNPCs",
					"plateAlwaysYourTarget" }) do r:Set(key, true) end
				for _, key in ipairs({ "plateAlwaysNearbyEnemies", "plateAlwaysEnemyNPCs", "plateAlwaysEnemyMinor",
					"plateAlwaysNeutralNPCs", "plateAlwaysNeutralMinor" }) do r:Set(key, false) end
				if not Steps.Cine(r, true) then return end
				local function Named()
					local target, named, whole = C_NamePlate.GetNamePlateForUnit("target"), 0, false
					for _, each in ipairs(EnemyPlates()) do
						local body = ns.PlateBodyLevel(each.unit, each.plate)
						if each.plate == target then
							whole = body >= 0.95
						elseif body <= 0 and ns.PlateNameLevel(each.unit, each.plate) > 0.5 then
							named = named + 1
						end
					end
					return whole and named > 0, ("%d enemies by their name alone, %s"):format(named,
						whole and "your target's nameplate whole" or "no target with its nameplate up")
				end
				r:Log("at the start: " .. select(2, Named()))
				local rounding = false -- (hands off: the box keeps its own line)
				local ticker = C_Timer.NewTicker(1, function(self)
					if ns.TestKit.Running() ~= r or r.stopped then self:Cancel() return end
					if not rounding then r:Sub("It sees " .. select(2, Named())) end
				end)
				-- (Its button, not a check: only you know the two stand beside each other. Run qbbd5: running, and another
				-- target by the second shot, so no two shots compared. You moving or your target's plate changing now
				-- ends the round at once and it asks again, saying why.)
				local stack, why = ns.PlateStack, nil
				local function Spoiled()
					if InCombatLockdown() then return "a fight started" end
					if (Steps.Num(GetUnitSpeed("player")) or 0) > 0 then return "you moved" end
					if C_NamePlate.GetNamePlateForUnit("target") ~= seen[1].plate then return "your target changed" end
				end
				local function Round()
					r:Prompt("Hands off for about 15 seconds", "Don't move, turn the camera or change target", nil, nil, true)
					while (Steps.Num(GetUnitSpeed("player")) or 0) > 0 do r:Sleep(0.5) end
					r:Sleep(1.5)
					Gather(r)
					if #seen < 2 then return "only one enemy nameplate was up" end
					for i, label in ipairs({ "1 names, old way", "2 names, no room", "3 names, old way again", "4 names, no room again" }) do
						local old = i % 2 == 1
						stack.off = old or nil
						for n, each in ipairs(seen) do stack.Seen(each.plate, n == 1) end
						driver:Show()
						for _ = 1, 8 do
							r:Sleep(0.25)
							local bad = Spoiled()
							if bad then return bad end
						end
						r:Shot(label, { before = 0.4 })
						local bad = Spoiled()
						if bad then return bad end
						local words, good, names = {}, true, 0
						for n, each in ipairs(seen) do
							local body, named = ns.PlateBodyLevel(each.unit, each.plate), ns.PlateNameLevel(each.unit, each.plate)
							local told = stack.Told(each.plate)
							words[n] = ("%s bar %.2f name %.2f %s"):format(each.color, body, named, tostring(told or "own"))
							if n > 1 and body <= 0 and named > 0.5 then names = names + 1 end
							if told ~= (not old and body <= 0 and "unseen" or nil) then good = false end
						end
						r:Verdict(good and names > 0, ("%s: %d by name alone, the game told: %s"):format(label, names,
							table.concat(words, ", ")))
					end
				end
				CVars(r, "in CineMode")
				repeat
					local ready, sees
					repeat
						r:WaitFor((why and ("Again: " .. why .. ". ") or "")
							.. "Stand still near two enemies that stay right beside each other, target one of them, then click Ready",
							{ buttons = { "Ready" } })
						ready, sees = Named()
						r:Log("Ready: " .. sees)
					until ready
					rounding = true
					why = Round()
					rounding = false
					if why then
						r:Log("round dropped: " .. why)
						LetGo()
					end
				until not why
				ticker:Cancel()
				stack.off = nil
				r:Verdict(not InCombatLockdown(), "no fight all through")
				LetGo()
			end },
		},
	})
end
