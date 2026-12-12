-- /cine debug barnumbers: your player frame's health number comes up as you
-- mouse over it, as the game's does (a player, 2026-12-12: "it no longer does").
-- The game's Status Text is turned off for the run (on, the number is always
-- up and a hover shows nothing), and put back after. One ask: the mouse on the
-- player frame's health bar, left there till DONE.
--   1 ready   Status Text off, CineMode on: the number is down, no mouse on it
--   2 hover   the mouse on the bar in CineMode: the number is up, shot (PASS/FAIL)
--   3 looks   the mouse kept there: CineMode off, then Unit Frame Style off, class
--             colored, and with a round portrait: up in each (PASS/FAIL), a shot of each
--   4 hidden  the HUD page's Bar numbers off: what the same reading says then
--   5 theirs  a player's settings (/cine log 2026-12-12): Hover Groups off, Unit Frame
--             Style on, CineMode off: the mouse on the bar, a shot
--   6 shape   the mouse kept there: a round portrait on, then off again, then the
--             Style off, a shot of each: is the number still there once its place
--             was put back (UnitStyle.lua PutBackNumber, read while it's secret)?
--             Then put on its usual spot by the test, a shot
--   7 parts   no mouse (Status Text on keeps the number up): the round portrait on,
--             then each part of taking it off done by the test on its own, a shot
--             of each: the usual spot, the game's font back, then the place as read
--             (what loses it), then ways to bring it back. Needs a /reload before
--             (a number already lost stays lost) and one after
--   8 back    the fix (UnitStyle.lua PutBackNumber): no mouse, the round portrait on and
--             off, then Slate's sleek bar on and off, twice over: the numbers still have
--             a place (PASS/FAIL) and are drawn (shots)
--   9 rows    one ask, a target: Neon's petal portrait on, the bars' heights read as you
--             target and for 3 s after (does the game keep them secret?), the name and
--             bars level with the portrait on your frame and the target's (PASS/FAIL),
--             a shot of each; then the Why window's Personal resource bar row is on
--             screen while the bar is (PASS/FAIL), a shot
-- Into CinematicDB.barNumbersTestLog. Dev copy only.
local _, ns = ...

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
local function Bar() return _G.PlayerFrame and _G.PlayerFrame.healthbar end
local function OnBar()
	local bar = Bar()
	return bar and Plain(bar:IsMouseOver()) == true and Plain(bar:IsVisible()) == true
end

-- What the bar's numbers are now: up when one of its texts is shown, seen
-- (its alpha with its parents') and on the bar. Once a text has held a secret
-- number (your health), Forever won't say its alpha, nor its place while it's
-- up: those count as unread, not as a no, and the shot decides (run qc419
-- failed five looks whose shots all showed the number).
local function Read(r, label)
	local bar, up = Bar(), false
	r:Log(("%s: mouse on bar %s, over %s, lockShow %s, forceHideText %s, statusText %s"):format(label, tostring(OnBar()),
		tostring(ns.MouseFocus() and ns.MouseFocus():GetDebugName()), tostring(Plain(bar.lockShow)),
		tostring(Plain(bar.forceHideText)), tostring(GetCVar("statusText"))))
	for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
		local text = bar[key]
		if text then
			-- (A text has no GetEffectiveAlpha on Forever: its parent's times its own.)
			local visible = Plain(text:IsVisible()) == true
			local own, over = Plain(text:GetAlpha()), Plain(text:GetParent():GetEffectiveAlpha())
			local alpha = own and over and own * over
			local x, y = text:GetCenter()
			local left, right, bottom, top = bar:GetLeft(), bar:GetRight(), bar:GetBottom(), bar:GetTop()
			x, y, left, right, bottom, top = Plain(x), Plain(y), Plain(left), Plain(right), Plain(bottom), Plain(top)
			local placed = nil
			if x and y and left and right and bottom and top then
				placed = x >= left and x <= right and y >= bottom - 2 and y <= top + 2
			end
			r:Log(("  %s: visible %s, alpha %s (its own %s), on the bar %s, words %s"):format(key, tostring(visible),
				tostring(alpha), tostring(own), tostring(placed), ns.TestKit.Shown(text:GetText())))
			if visible and (alpha == nil or alpha > 0.5) and placed ~= false then
				up = true
				if alpha == nil or placed == nil then r:Log("  (alpha or place unread: the shot decides)") end
			end
		end
	end
	return up
end

ns.TestKit.Define({
	name = "barnumbers",
	key = "barNumbersTest",
	title = "Player frame numbers on mouseover",
	about = "the player frame's health number comes up on mouseover, in CineMode, out of it and with Unit Frame Style",
	settings = { "styleGeneral", "ufStyle", "ufHealthColor", "ufShape", "unitPartPlayerNumbers", "ufFont", "mouseover", "styleTheme" },
	cvars = { "statusText", "statusTextDisplay" },
	files = { "Frames.lua", "Style/UnitStyle.lua" },
	cineMode = true,
	gamepad = false,
	putBack = function(extra)
		if extra.statusText then SetCVar("statusText", extra.statusText) end
		if extra.showSelf then SetCVar("nameplateShowSelf", extra.showSelf) end
		if extra.cine ~= nil and (ns.IsCineModeOn() and true or false) ~= extra.cine then _G.Cinematic_ToggleCineMode() end
		C_Timer.After(0, function() ns.RefreshUnitStyle() ns.ApplyUnitFrameParts() end)
		return "Status Text " .. tostring(extra.statusText) .. ", CineMode " .. tostring(extra.cine)
	end,
	steps = {
		{ key = "ready", proven = "run qc419: down with no mouse on it", title = "Status Text off, the number down", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not Bar() then return r:Abort("the game's player frame isn't here") end
			r:Keep("statusText", GetCVar("statusText") or "0")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			r:Log(("yours: Bar numbers %s, its rule %s, ufStyle on %s, ufHealthColor %s, ufShape %s, theme %s"):format(
				tostring(ns.db.unitPartPlayerNumbers), tostring(ns.db.frameRules and ns.db.frameRules.unitPartPlayerNumbers),
				tostring(ns.StyleOn("ufStyle")), tostring(ns.db.ufHealthColor), tostring(ns.db.ufShape), tostring(ns.db.styleTheme)))
			SetCVar("statusText", "0")
			if not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Sleep(1.5)
			r:Log("CineMode " .. tostring(ns.IsCineModeOn()))
			if OnBar() then return r:Log("the mouse is on the bar already: the number down can't be read") end
			r:Verdict(not Read(r, "no mouse"), "with no mouse on it the number is down")
		end },
		{ key = "hover", proven = "run qc419 (2026-12-12, Forever 71346): the number up in every shot", title = "the mouse on your health bar", run = function(r)
			r:WaitFor("Put the mouse on your PLAYER FRAME'S HEALTH BAR and leave it there till DONE (it fades in)",
				{ check = OnBar })
			r:Prompt("Hands off: keep the mouse there", nil, nil, nil, true)
			r:Sleep(1.5)
			if not OnBar() then return r:Fail("the mouse left the bar: nothing read") end
			r:Verdict(Read(r, "CineMode"), "CineMode: the number is up on mouseover")
			r:Shot("CineMode, hovered", { behind = _G.PlayerFrame })
		end },
		{ key = "looks", proven = "run qc419 (2026-12-12, Forever 71346): the number up in every shot", title = "keep the mouse there: each look", handsOff = true, run = function(r)
			local function Check(label)
				r:Sleep(1.2)
				if not OnBar() then return r:Skip(label .. ": the mouse isn't on the bar") end
				r:Verdict(Read(r, label), label .. ": the number is up")
				r:Shot(label, { behind = _G.PlayerFrame })
			end
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			Check("CineMode off, your look")
			r:Set("ufStyle", false)
			ns.RefreshUnitStyle()
			Check("Unit Frame Style off")
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			r:Set("ufShape", "game")
			r:Set("ufHealthColor", "class")
			ns.RefreshUnitStyle()
			Check("class colored health")
			r:Set("ufShape", "circle")
			ns.RefreshUnitStyle()
			Check("round portrait")
		end },
		{ key = "hidden", proven = "run qc419 (2026-12-12, Forever 71346): the number up in every shot", title = "Bar numbers off", handsOff = true, run = function(r)
			r:Set("unitPartPlayerNumbers", false)
			ns.ApplyUnitFrameParts()
			r:Sleep(1.2)
			if not OnBar() then return r:Skip("the mouse isn't on the bar") end
			-- (Not a verdict: the mouse may bring a hidden part up with its frame's
			-- Hover Group. What it says tells whether this row can be the player's cause.)
			r:Log("Bar numbers off, hovered: number " .. (Read(r, "Bar numbers off") and "UP" or "DOWN"))
			r:Shot("Bar numbers off, hovered", { behind = _G.PlayerFrame })
		end },
		{ key = "theirs", proven = "run qd674 (2026-12-12, Forever 71346): up, shot 081849", title = "a player's settings: the mouse on your health bar", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:Keep("statusText", GetCVar("statusText") or "0")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			SetCVar("statusText", "0")
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			r:Set("mouseover", false)
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			r:Set("ufFont", "game")
			r:Set("ufShape", "game")
			r:Set("ufHealthColor", "game")
			ns.RefreshUnitStyle()
			r:WaitFor("Put the mouse on your PLAYER FRAME'S HEALTH BAR and leave it there till DONE", { check = OnBar })
			r:Prompt("Hands off: keep the mouse there", nil, nil, nil, true)
			r:Sleep(1.2)
			r:Verdict(Read(r, "their settings"), "their settings, CineMode off: the number is up")
			r:Shot("their settings", { behind = _G.PlayerFrame })
		end },
		{ key = "shape", proven = "run qd674 (2026-12-12, Forever 71346): gone once the shape is off, and still gone on its usual spot", title = "a portrait shape on, then off", handsOff = true, run = function(r)
			if not OnBar() then return r:Skip("the mouse isn't on the bar") end
			local bar, log, lines = Bar(), ns.Log, {}
			local function Spot(label)
				local text = bar.TextString
				local n = ns.NumPoints(text)
				r:Log(("%s: points %s, the first %s"):format(label, ns.TestKit.Shown(n),
					Plain((select(4, text:GetPoint(1)))) ~= nil and "readable" or "secret or none"))
			end
			-- (What the style says as it goes, "put back refused" say: secret lines too.)
			ns.Log = function(kind, line, ...)
				if kind == "style" then lines[#lines + 1] = ns.TestKit.Shown(line) end
				return log(kind, line, ...)
			end
			local function Look(label)
				ns.RefreshUnitStyle()
				r:Sleep(1.2)
				Spot(label)
				Read(r, label)
				r:Shot(label, { behind = _G.PlayerFrame })
			end
			Spot("before")
			r:Set("ufShape", "circle")
			Look("round portrait on")
			r:Set("ufShape", "game")
			Look("round portrait off again")
			r:Set("ufStyle", false)
			Look("Unit Frame Style off")
			ns.Log = log
			r:Log(("style lines meanwhile %d: %s"):format(#lines, table.concat(lines, " / ")))
			for _, each in ipairs({ bar, _G.PlayerFrame.manabar or nil }) do
				for key, spot in pairs({ LeftText = { "LEFT", 2 }, RightText = { "RIGHT", -2 }, TextString = { "CENTER", 0 } }) do
					local text = each[key]
					if text then
						text:ClearAllPoints()
						text:SetPoint(spot[1], each, spot[1], spot[2], 0)
					end
				end
			end
			r:Sleep(0.5)
			Spot("on its usual spot")
			r:Shot("on its usual spot", { behind = _G.PlayerFrame })
			r:Log("judged by the shots: the number there in each, or gone after the round portrait went off")
		end },
		{ key = "parts", proven = "run qadf1 (2026-12-12, Forever 71346): only the place as read loses it", title = "the round portrait taken off part by part", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not Bar() then return r:Abort("the game's player frame isn't here") end
			local bar = Bar()
			local text = bar.TextString
			if not text then return r:Fail("the health bar has no TextString") end
			local Shown = ns.TestKit.Shown
			r:Keep("statusText", GetCVar("statusText") or "0")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			SetCVar("statusText", "1")
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			r:Set("ufFont", "game")
			r:Set("ufShape", "game")
			ns.RefreshUnitStyle()
			-- (Each answer as the game gives it: "secret" is told apart from none.)
			local function Ask(method, ...)
				if type(text[method]) ~= "function" then return "no such call" end
				local got = ns.Pack(pcall(text[method], text, ...))
				for n = 1, got.n do got[n] = Shown(got[n]) end
				return table.concat(got, " ", 1, got.n)
			end
			local function Look(label)
				r:Sleep(1)
				r:Log(("%s: shown %s, visible %s, count %s"):format(label, Ask("IsShown"), Ask("IsVisible"), Ask("GetNumPoints")))
				r:Log("  point " .. Ask("GetPoint", 1))
				r:Log(("  place secret %s, values secret %s, rect %s"):format(Ask("IsAnchoringSecret"), Ask("HasSecretValues"), Ask("GetRect")))
				r:Log(("  font %s, words %s, wide %s"):format(Ask("GetFont"), Ask("GetText"), Ask("GetStringWidth")))
				r:Shot(label, { behind = _G.PlayerFrame })
			end
			local function Try(what, fn)
				local ok, err = pcall(fn)
				r:Log(("did: %s: %s"):format(what, ok and "ok" or "refused: " .. Shown(err)))
			end
			local function Usual()
				text:ClearAllPoints()
				text:SetPoint("CENTER", bar, "CENTER", 0, 0)
			end
			Look("1 the game's look")
			r:Set("ufShape", "circle")
			ns.RefreshUnitStyle()
			Look("2 round portrait on")
			Try("the usual spot", Usual)
			Look("3 usual spot, nothing lost before")
			Try("the game's font object", function() text:SetFontObject(_G.TextStatusBarText) end)
			Look("4 the game's font back")
			Try("its own words set again", function() text:SetText(text:GetText()) end)
			Look("5 its words set again")
			-- (What PutBack does today: the place as read, cleared, then set.)
			local point, to, toPoint, x, y = text:GetPoint(1)
			Try("cleared", function() text:ClearAllPoints() end)
			Try("the place as read", function() text:SetPoint(point, to, toPoint, x, y) end)
			Look("6 the place as read")
			Try("the usual spot", Usual)
			Look("7 usual spot after that")
			Try("hidden and shown", function() text:Hide() text:Show() end)
			Look("8 hidden and shown")
			Try("all points on the bar", function() text:ClearAllPoints() text:SetAllPoints(bar) end)
			Look("9 all points on the bar")
			r:Log("judged by the shots: the first one with no number names the part that loses it, a later one with it the cure")
		end },
		{ key = "back", proven = "run q3fd9 (2026-12-12, Forever 71346): 7 PASS, the number in every shot", title = "a shape and a sleek theme, on and off", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			if not Bar() then return r:Abort("the game's player frame isn't here") end
			r:Keep("statusText", GetCVar("statusText") or "0")
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			SetCVar("statusText", "1")
			-- (A number that lost its place answers its count secret: run qadf1. Before
			-- anything's tried, so one already lost isn't put on the fix.)
			local function Placed(label)
				local words, ok = {}, true
				for name, bar in pairs({ health = Bar(), power = _G.PlayerFrame.manabar }) do
					for _, key in ipairs({ "LeftText", "RightText", "TextString" }) do
						local text = bar and bar[key]
						if text then
							local count = text:GetNumPoints()
							local has = Plain(count) ~= nil and count > 0
							ok = ok and has
							words[#words + 1] = name .. " " .. key .. " " .. ns.TestKit.Shown(count)
						end
					end
				end
				r:Log(label .. ": points " .. table.concat(words, ", "))
				return ok
			end
			local function Look(label, theme, shape, shot)
				r:Set("styleTheme", theme)
				r:Set("ufShape", shape)
				ns.RefreshUnitStyle()
				r:Sleep(1)
				r:Verdict(Placed(label), label .. ": every number has a place")
				if shot then r:Shot(label, { behind = _G.PlayerFrame }) end
			end
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			r:Set("ufFont", "game")
			r:Set("styleTheme", "game")
			r:Set("ufShape", "game")
			ns.RefreshUnitStyle()
			r:Sleep(1)
			if not Placed("before") then return r:Abort("a number was lost before the test: /reload, then run it again") end
			Look("round portrait on", "game", "circle", true)
			Look("round portrait off", "game", "game", true)
			Look("Slate on", "slate", "game", true)
			Look("Slate off", "game", "game", true)
			Look("round portrait on again", "game", "circle")
			Look("round portrait off again", "game", "game")
			r:Set("ufStyle", false)
			ns.RefreshUnitStyle()
			r:Sleep(1)
			r:Verdict(Placed("Unit Frame Style off"), "Unit Frame Style off: every number has a place")
			r:Shot("Unit Frame Style off", { behind = _G.PlayerFrame })
		end },
		{ key = "rows", proven = "run qa444 (2026-12-12, Forever 71346): 3 PASS, level in both shots", title = "name and bars level with the portrait", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			local Shown = ns.TestKit.Shown
			r:Keep("cine", ns.IsCineModeOn() and true or false)
			if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
			if GetCVar("nameplateShowSelf") ~= nil then
				r:Keep("showSelf", GetCVar("nameplateShowSelf"))
				SetCVar("nameplateShowSelf", "1")
			end
			r:Set("styleGeneral", true)
			r:Set("ufStyle", true)
			r:Set("styleTheme", "neon")
			r:Set("ufShape", "petal")
			ns.RefreshUnitStyle()
			local function Bars(frame) return frame.healthbar, frame.manabar end
			-- (Heights as the game gives them: "secret" is what put the rows too low.)
			local function Heights(frame)
				local health, power = Bars(frame)
				return ("health %s, power %s (shown %s)"):format(health and Shown(health:GetHeight()) or "none",
					power and Shown(power:GetHeight()) or "none", power and Shown(power:IsShown()) or "-")
			end
			-- (16 and the gap of 2 over the health bar is the name's strip: the rows' top.)
			local function Level(frame, label)
				local health, power = Bars(frame)
				local portrait = frame.portrait
				if not (health and portrait) then return r:Fail(label .. ": no health bar or portrait") end
				local low = power and Plain(power:IsShown()) and power or health
				local _, middle = portrait:GetCenter()
				local top, bottom = Plain(health:GetTop()), Plain(low:GetBottom())
				middle = Plain(middle)
				r:Log(("%s: %s, rows %s to %s, portrait's middle %s"):format(label, Heights(frame), Shown(health:GetTop()),
					Shown(low:GetBottom()), tostring(middle)))
				if not (top and bottom and middle) then return r:Log(label .. ": a place is secret: the shot decides") end
				local off = (top + 18 + bottom) / 2 - middle
				r:Verdict(math.abs(off) <= 1.5, ("%s: the name and bars are level with the portrait (off by %.1f)"):format(label, off))
			end
			r:WaitFor("Target anyone near you, then hands off", { check = function() return Plain(UnitExists("target")) == true end })
			r:Prompt("Hands off till DONE", nil, nil, nil, true)
			local seen
			for n = 0, 30 do
				local now = Heights(_G.TargetFrame)
				if now ~= seen then
					seen = now
					r:Log(("target, %.1f s after: %s"):format(n / 10, now))
				end
				r:Sleep(0.1)
			end
			for label, frame in pairs({ ["your frame"] = _G.PlayerFrame, ["the target's frame"] = _G.TargetFrame }) do
				if Plain(frame:IsVisible()) ~= true then
					r:Skip(label .. " isn't up")
				else
					Level(frame, label)
					r:Shot(label, { behind = frame })
				end
			end
			local display = _G.PersonalResourceDisplayFrame
			local power = display and display.PowerBar
			local drawn = power and Plain(power:IsVisible())
			local _, first = ns.why.RowEntries()
			local row = first.prdpower
			local place = ns.Pack(ns.PersonalPowerPlace())
			r:Log(("personal resource bar: drawn %s, row %s, place %s %s %s %s %s"):format(tostring(drawn),
				row and tostring(row.onScreen) or "none", tostring(place[1]), tostring(place[2]), tostring(place[3]),
				tostring(place[4]), tostring(place[5])))
			if not drawn then return r:Skip("the personal resource bar isn't up here") end
			r:Verdict(row and row.onScreen == true, "Why window: the Personal resource bar's row is on screen, as the bar is")
			r:Shot("personal resource bar", { behind = display })
		end },
	},
})
