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
	settings = { "styleGeneral", "ufStyle", "ufHealthColor", "ufShape", "unitPartPlayerNumbers" },
	cvars = { "statusText", "statusTextDisplay" },
	files = { "Frames.lua", "Style/UnitStyle.lua" },
	cineMode = true,
	gamepad = false,
	putBack = function(extra)
		if extra.statusText then SetCVar("statusText", extra.statusText) end
		if extra.cine ~= nil and (ns.IsCineModeOn() and true or false) ~= extra.cine then _G.Cinematic_ToggleCineMode() end
		C_Timer.After(0, function() ns.RefreshUnitStyle() ns.ApplyUnitFrameParts() end)
		return "Status Text " .. tostring(extra.statusText) .. ", CineMode " .. tostring(extra.cine)
	end,
	steps = {
		{ key = "ready", title = "Status Text off, the number down", handsOff = true, run = function(r)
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
	},
})
