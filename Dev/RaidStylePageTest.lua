-- /cine debug raidstylepage: Interface > Party & Raid > Style, one page (Style/RaidPage.lua) in the game. Offline
-- (Tools/offline/raidpage.lua) every control changes a setting, is what's drawn, and Undo puts it back; here what only
-- the game shows: real letters, the game's own raid frame beside our sample, a real one dressed, its cost.
--   1 views      every view opened: fits, names and controls apart, groups inside the stage (PASS/FAIL), shots
--   2 controls   every control for all and for Raid used, then Undone (PASS/FAIL)
--   3 real       two raid frames by the game's own template, showing you: one left alone, one dressed as a raid's. The
--                sample's size, bar and background are the left alone one's; a Raid name size reaches the dressed one,
--                All's doesn't take it over; the game's look puts it back (PASS/FAIL)
--   4 cost       ms each view's draw and one setting's change take
-- Hands off all along, solo. Your settings are kept first and put back at the end. Into CinematicDB.raidStylePageTestLog.
-- Dev copy only.
-- luacheck: globals CompactUnitFrame_UpdateHealthColor CompactUnitFrame_UpdateName DefaultCompactUnitFrameSetup
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"

local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
local function Ours(key) return type(key) == "string" and key:find("^rf%u") ~= nil end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) then made[key] = tostring(value) end end
	return made
end
local function Diff(a, b)
	local words = {}
	for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
	for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
	return words
end
local function Redraw()
	if ns.BumpSettings then ns.BumpSettings() end
	if ns.RefreshRaidStyle then ns.RefreshRaidStyle() end
end
-- Yours kept, once a run, before the first change; the page on.
local kept
local function KeepYours(r)
	if kept ~= r then
		kept = r
		local was = {}
		for key, value in pairs(ns.db) do if Ours(key) then was[key] = Copy(value) end end
		for _, key in ipairs({ "rfStyle", "styleGeneral" }) do
			if ns.db[key] == nil then was[key] = GONE else was[key] = ns.db[key] end
		end
		r:Keep("was", was)
	end
	ns.db.rfStyle, ns.db.styleGeneral = true, true
	Redraw()
end
local function Open(r)
	local P = ns.raidPage
	if not P then r:Skip("no page: Style left out") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, "the page is up") then return nil end
	return P
end
local function Shown(P)
	for _, page in pairs(P.pages) do if page:IsShown() then return page end end
end
local SHOTS = { ["home"] = true, ["one:RAID"] = true, ["bars:all"] = true, ["byHealth:all"] = true, ["name:RAID"] = true, ["background:all"] = true,
	["border:PARTY"] = true, ["one:ARENA"] = true }
local function Views(P)
	local spec, list = P.spec, { { "home" } }
	for _, t in ipairs(spec.views) do list[#list + 1] = { t, "all" } end
	for _, each in ipairs(spec.ids) do
		list[#list + 1] = { "one", each[1] }
		for _, t in ipairs(spec.views) do list[#list + 1] = { t, each[1] } end
	end
	return list
end
-- A name's line on the first pages: its value or dot and its words apart.
local function Room(line)
	local from, stop = Steps.Num(line.name:GetLeft()), Steps.Num((line.arrow or line.switch):GetLeft())
	if line.sum and (line.sum:GetText() or "") ~= "" then stop = Steps.Num(line.sum:GetLeft()) end
	return from and stop and stop - from - line.name:GetStringWidth()
end

local function Use(r, P, where)
	local used, bad = 0, 0
	local function Try(name, fn)
		used = used + 1
		local before = Snap()
		local ok, err = pcall(fn)
		if not ok then bad = bad + 1 return r:Fail(name .. ": " .. tostring(err)) end
		if #Diff(before, Snap()) == 0 then
			bad = bad + 1
			r:Fail(name .. ": changes nothing")
		else
			ns.Studio.Undo()
			local left = Diff(before, Snap())
			if #left > 0 then bad = bad + 1 r:Fail(name .. ": Undo leaves " .. table.concat(left, " | "):sub(1, 200)) end
		end
		r:Sleep(0.02) -- (a frame between: hands off, no long freeze)
	end
	for _, frame in ipairs(Shown(P).box and Shown(P).box.rows or {}) do
		local row, control = frame.row, frame.control
		local name = where .. " > " .. (row.label or row.l)
		if frame:IsShown() and not (frame.shield and frame.shield:IsShown()) then
			if row.t == "seg" then
				for _, b in ipairs(control.buttons) do
					if b:IsShown() and not b.on then Try(name .. " = " .. tostring(b.value), function() b:Click() end) break end
				end
			elseif row.t == "col" then
				local dot = control.dots[6]
				if dot and not dot.on and not dot.more then Try(name, function() dot:Click() end) end
			elseif row.t == "slide" then
				Try(name, function()
					local slider = control.slider
					local low, high = slider:GetMinMaxValues()
					slider:SetValue(low + (high - low) * (math.abs(slider:GetValue() - low) < (high - low) * 0.5 and 0.75 or 0.25))
					slider:GetScript("OnMouseUp")(slider, "LeftButton")
				end)
			end
		end
	end
	return used, bad
end

-- A raid frame by the game's own template, showing you. (Named CompactRaid...: the style takes it for a raid's.)
local made = {}
-- The game's own calls that set its look, the ones our style comes after. (Set up with nobody in it: its private
-- auras stay out of it.)
local function DressReal(frame)
	frame.unit, frame.displayedUnit = nil, nil
	DefaultCompactUnitFrameSetup(frame)
	frame.unit, frame.displayedUnit = "player", "player"
	CompactUnitFrame_UpdateHealthColor(frame)
	CompactUnitFrame_UpdateName(frame)
end
local function RealFrame(name, x)
	local frame = made[name]
	if not frame then
		frame = CreateFrame("Button", name, UIParent, "CompactUnitFrameTemplate")
		frame.groupType = _G.CompactRaidGroupTypeEnum and _G.CompactRaidGroupTypeEnum.Raid
		made[name] = frame
		-- (It hears and checks nothing: from an addon its range and health are secret, and each check an error,
		-- retail 2026-12-25. So never _SetUnit, _SetUpFrame or _UpdateAll, only what sets its look: DressReal.)
		frame:UnregisterAllEvents()
		for _, script in ipairs({ "OnShow", "OnEvent", "OnUpdate" }) do frame:SetScript(script, nil) end
	end
	if not (frame.healthBar and frame.background and frame.name) then return frame end -- (offline)
	frame:SetFrameStrata("TOOLTIP")
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, -40)
	frame.healthBar:SetMinMaxValues(0, 1)
	frame.healthBar:SetValue(0.7)
	DressReal(frame)
	frame:Show()
	return frame
end
local function HideReal()
	for _, frame in pairs(made) do
		if not InCombatLockdown() then frame:Hide() end
	end
end
local function Rgb(...)
	local words = {}
	for i = 1, 3 do
		local v = Steps.Num((select(i, ...)))
		words[i] = v and ("%.2f"):format(v) or "?"
	end
	return table.concat(words, " ")
end
local function Near(a, b)
	local x, y = {}, {}
	for v in a:gmatch("%S+") do x[#x + 1] = tonumber(v) end
	for v in b:gmatch("%S+") do y[#y + 1] = tonumber(v) end
	if #x < 3 or #y < 3 then return false end
	for i = 1, 3 do if math.abs(x[i] - y[i]) > 0.03 then return false end end
	return true
end

ns.TestKit.Define({
	name = "raidstylepage",
	key = "raidStylePageTest",
	title = "Raid Frames > Style: the new page",
	about = "every view, every control and its Undo, the game's own raid frame beside the sample, the page's cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "Style/RaidPage.lua", "Style/UnitPage.lua", "Style/RaidStyle.lua", "Style/RowKit.lua" },
	putBack = function(extra)
		pcall(HideReal)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do
			if value == GONE then ns.db[key] = nil else ns.db[key] = Copy(value) end
		end
		Redraw()
		return "your raid frame settings back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			KeepYours(r)
			r:Verdict(ns.db.raidLooksV1 == true, "the update of old looks ran")
			local P = Open(r)
			if not P then return end
			r:Log("the party's drawn as " .. (ns.RaidStyleParty() and "raid frames" or "unit frames (its line goes to Unit Frames)"))
			local count, bad = 0, 0
			local function Bad(words) bad = bad + 1 r:Fail(words) end
			for _, each in ipairs(Views(P)) do
				local name = each[1] .. (each[2] and ":" .. each[2] or "")
				local ok, err = pcall(P.Go, { t = each[1], r = each[2] })
				r:Sleep(0.05)
				local shown = ok and Shown(P)
				count = count + 1
				if not shown then
					Bad(name .. ": " .. tostring(err))
				else
					local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
					if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(name, tostring(range))) end
					for _, frame in ipairs(shown.box and shown.box.rows or {}) do
						if frame:IsShown() and frame.row.t ~= "nav" and frame.control.GetLeft then
							local at, from = Steps.Num(frame.control:GetLeft()), Steps.Num(frame.name:GetLeft())
							local gap = at and from and at - from - frame.name:GetStringWidth()
							if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(name, frame.row.l, gap and ("%.0f"):format(gap) or "?")) end
						end
					end
					for _, lines in pairs({ shown.looks or {}, shown.kinds or {} }) do
						for key, line in pairs(lines) do
							local gap = Room(line)
							if line:IsVisible() and (not gap or gap < 4) then
								Bad(("%s > %s: name and value %s apart"):format(name, tostring(key), gap and ("%.0f"):format(gap) or "?"))
							end
						end
					end
					-- (The groups: inside the stage, none over another, each part with a place, each name inside its frame.)
					local boxes, k = {}, P.stage:GetEffectiveScale()
					for key, unit in pairs(P.units) do
						if unit:IsShown() then
							local l, b, w, h = unit:GetRect()
							local s = unit:GetEffectiveScale() / k
							if not l then
								Bad(name .. ": " .. key .. " has no place")
							else
								l, b, w, h = l * s, b * s, w * s, h * s
								if l < P.stage:GetLeft() - 0.5 or l + w > P.stage:GetRight() + 0.5 or b < P.stage:GetBottom() - 0.5 or b + h > P.stage:GetTop() + 0.5 then
									Bad(("%s: %s runs out of the stage (%.0f x %.0f)"):format(name, key, w, h))
								end
								for _, o in ipairs(boxes) do
									if l < o[1] + o[3] - 0.5 and o[1] < l + w - 0.5 and b < o[2] + o[4] - 0.5 and o[2] < b + h - 0.5 then
										Bad(("%s: %s over %s"):format(name, key, o[5]))
									end
								end
								boxes[#boxes + 1] = { l, b, w, h, key }
							end
							for _, tile in ipairs(unit.holder.tiles) do
								local wide = Steps.Num(tile.name:GetWidth())
								if not wide or wide > tile:GetWidth() then Bad(("%s: %s's name %s is wider than its frame"):format(name, key, tostring(tile.name:GetText()))) end
							end
							for part, spot in pairs(unit.spots) do
								local w2, h2 = Steps.Num(spot:GetWidth()), Steps.Num(spot:GetHeight())
								if not (w2 and h2 and w2 > 1 and h2 > 1) then Bad(("%s: %s's %s can't be clicked"):format(name, key, part)) end
							end
						end
					end
					if SHOTS[name] then r:Shot(name, { behind = _G.SettingsPanel }) end
				end
			end
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			for _, id in ipairs({ "all", "RAID" }) do
				-- (The rows only there once another says so are shown: by health, a gradient of yours, a border of yours.)
				P.Write("test", P.Changes(id, { { "rfHealthColor", ns.CanColorByHealth and "health" or "class" }, { "rfGradient", "on" }, { "rfBorder", "custom" } }))
				local used, bad = 0, 0
				for _, view in ipairs(Views(P)) do
					if view[2] == id and view[1] ~= "one" then
						P.Go({ t = view[1], r = id })
						local u, b = Use(r, P, id .. " " .. view[1])
						used, bad = used + u, bad + b
					end
				end
				ns.Studio.Undo()
				r:Verdict(used > 10 and bad == 0, ("%s: %d controls used, %d wrong"):format(id, used, bad))
			end
		end },
		{ key = "real", title = "the game's own raid frame, left alone and dressed", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			if not (CompactUnitFrame_UpdateHealthColor and CompactUnitFrame_UpdateName and DefaultCompactUnitFrameSetup) then
				return r:Skip("no compact unit frames to make here")
			end
			-- (All at the game's look: every setting of all's and Raid's own put to it.)
			for key in pairs(Snap()) do if key:find("_%u") then ns.db[key] = nil end end
			for _, id in ipairs({ "RAID", "PARTY", "ARENA" }) do ns.db["rfOwn_" .. id] = false end
			local game = { rfTexture = "game", rfBorder = "game", rfFont = "game", rfShadow = "game", rfOutline = -1, rfHealthColor = "game", rfGradient = "off",
				rfNameColor = "game", rfNameSize = 1, rfGround = 1, rfGroundColor = "game" }
			for key, value in pairs(game) do ns.db[key] = value end
			Redraw()
			P.Go({ t = "bars", r = "all" })
			local ok, plain = r:Probe("a raid frame left alone", RealFrame, "CinematicTestRaidPlain", 40)
			local ok2, ours = r:Probe("a raid frame dressed", RealFrame, "CompactRaidCinematicTest", 140)
			if not (ok and ok2 and plain and ours) then
				HideReal()
				return r:Fail("the game's template didn't make a frame")
			end
			if not (plain.healthBar and plain.background and plain.name) then return r:Skip("the template made a frame with no parts (offline)") end
			r:Sleep(0.4)
			local sample = P.units.all or P.Unit("all")
			local tile = sample.holder.tiles[1]
			local _, class = UnitClass("player")
			local power = plain.powerBar and plain.powerBar:IsShown() and 1 or 0
			r:Log(("the game's: %s x %s, power bar %d, health %s, background %s at %s, name %s"):format(tostring(Steps.Num(plain:GetWidth())),
				tostring(Steps.Num(plain:GetHeight())), power, Rgb(plain.healthBar:GetStatusBarColor()), Rgb(plain.background:GetVertexColor()),
				tostring(Steps.Num(plain.background:GetAlpha())), Rgb(plain.name:GetTextColor())))
			r:Log(("the sample's: %s x %s, power bar %d, health %s (%s), background %s at %s"):format(tostring(tile:GetWidth()), tostring(tile:GetHeight()),
				tile.power and 1 or 0, Rgb(tile.health:GetStatusBarColor()), tile.member[2], Rgb(tile.ground:GetVertexColor()), tostring(tile.ground:GetAlpha())))
			r:Verdict(Near(Rgb(plain.background:GetVertexColor()), Rgb(tile.ground:GetVertexColor())), "the sample's background is the game's color")
			r:Verdict(power == (tile.power and 1 or 0), "the sample has a power bar where the game's has")
			local color = RAID_CLASS_COLORS[class]
			local classed = Near(Rgb(plain.healthBar:GetStatusBarColor()), Rgb(color.r, color.g, color.b))
			local theirs = RAID_CLASS_COLORS[tile.member[2]]
			local sampled = Near(Rgb(tile.health:GetStatusBarColor()), Rgb(theirs.r, theirs.g, theirs.b))
			r:Verdict(classed == sampled and (classed or Near(Rgb(plain.healthBar:GetStatusBarColor()), Rgb(tile.health:GetStatusBarColor()))),
				("the sample's bars are colored as the game's (%s)"):format(classed and "by class" or "one color"))
			r:Shot("the game's raid frame, left alone and by our game look, beside the sample", { behind = _G.SettingsPanel })
			-- A Raid setting reaches the dressed one, not the other; All's doesn't take it over.
			local function Size(frame) return Steps.Num((select(2, frame.name:GetFont()))) or 0 end
			local function Dressed()
				DressReal(ours)
				DressReal(plain)
				r:Sleep(0.3)
			end
			Dressed()
			local at = Size(ours)
			P.Write("test", P.Changes("RAID", { { "rfNameSize", 1.4 } }))
			Dressed()
			local big = Size(ours)
			r:Verdict(at > 0 and math.abs(big / at - 1.4) < 0.08 and math.abs(Size(plain) - at) < 0.1, ("Raid's own size 140%%: the real name %.1f > %.1f"):format(at, big))
			P.Write("test", P.Changes("all", { { "rfNameSize", 0.8 }, { "rfTexture", "flat" }, { "rfBorder", "custom" }, { "rfHealthColor", "class" } }))
			Dressed()
			r:Verdict(math.abs(Size(ours) - big) < 0.1 and P.Value("PARTY", "rfNameSize") == 0.8, "all of them at 80%: Raid keeps its own, Party follows")
			P.Go({ t = "bars", r = "RAID" })
			r:Shot("the dressed raid frame beside the sample", { behind = _G.SettingsPanel })
			P.Write("test", P.Clear("RAID"))
			Dressed()
			r:Verdict(Size(ours) < at, ("Raid's cleared: it follows all (%.1f)"):format(Size(ours)))
			for key, value in pairs(game) do ns.db[key] = value end
			Redraw()
			Dressed()
			r:Verdict(math.abs(Size(ours) - at) < 0.1, ("the game's look again: %.1f"):format(Size(ours)))
			HideReal()
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			KeepYours(r)
			local P = Open(r)
			if not P then return end
			local slow, total, views, which, home = 0, 0, 0, "", 0
			for _, each in ipairs(Views(P)) do
				P.Go({ t = each[1], r = each[2] })
				r:Sleep(0.02)
				local at = debugprofilestop()
				P.Draw()
				local ms = debugprofilestop() - at
				views, total = views + 1, total + ms
				if each[1] == "home" then home = ms elseif ms > slow then slow, which = ms, each[1] end
			end
			r:Verdict(slow < 25, ("a view drawn again: %.2f ms on average, %.2f at most (%s), %d views"):format(total / views, slow, which, views))
			r:Verdict(home < 60, ("the first page, all of them drawn: %.1f ms, once a visit"):format(home))
			P.Go({ t = "name", r = "all" })
			local at = debugprofilestop()
			P.Write("test", P.Changes("all", { { "rfNameSize", 1.25 } }))
			local ms = debugprofilestop() - at
			ns.Studio.Undo()
			r:Verdict(ms < 60, ("one setting changed: %.1f ms"):format(ms))
		end },
	},
})
