-- /cine debug emotepage: Emote Vision's one page (Visions/EmotePage.lua) in the game. Offline
-- (Tools/offline/emotepage.lua) every control changes a setting; here what only the game shows: real letters, faces,
-- the looks' own art, the real emote list, what it costs.
--   1 update   the update of old saves ran; what yours became, logged
--   2 views    home and each group open, More, moments, the looks: words and controls apart, none cut (PASS/FAIL), shots
--   3 emotes   every emote the game has, a chip each; one added and taken off, a search, a button of the card's moved
--              by its own drag (PASS/FAIL, a shot mid-drag)
--   4 looks    every look's card inside its tile; one pointed at shows and saves nothing; one picked (PASS/FAIL, shots)
--   5 playing  the eye: cards come and go, and stop (PASS/FAIL, a shot); Show in's box opens the rule editor
--   6 cost     ms: a moment opened, the looks opened the first time, a change
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.emotePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local GONE = "<nil>"

local function Ours(key)
	return type(key) == "string" and (key:find("^emoteVision") or key:find("^emoteFont$") or key:find("^emoteText") or key:find("^emoteOutline$")
		or key:find("^emoteShadow$") or key:find("^emoteBorder") or key:find("^campfire") or key == "emoteStyle" or key == "styleGeneral"
		or key == "visionsAll")
end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) and type(value) ~= "table" then made[key] = value end end
	return made
end
local kept
local function Open(r)
	if kept ~= r then
		kept = r
		r:Keep("was", Snap())
	end
	for _, key in ipairs({ "visionsAll", "emoteVision", "emoteStyle", "styleGeneral" }) do ns.db[key] = true end
	if ns.MakeLazyPages then ns.MakeLazyPages("emotepage test", { { canvas = ns.SettingsPageCanvas("Emote Vision") } }) end
	local P = ns.cardPages and ns.cardPages["Emote Vision"]
	if not P then r:Fail("no Emote Vision page") return nil end
	ns.OpenOptions("Emote Vision")
	if not r:Verdict(r:WaitStable(function() return P.pictureFrame:IsVisible() end, 0.3, 6, 0.1), "the page is up") then return nil end
	P.Go("home")
	return P
end
-- Whether frame's drawn rectangle is inside the other's, a pixel's slack.
local function Inside(frame, box, slack)
	local function Rect(f)
		local s = f:GetEffectiveScale()
		local l, rr, t, b = Steps.Num(f:GetLeft()), Steps.Num(f:GetRight()), Steps.Num(f:GetTop()), Steps.Num(f:GetBottom())
		if l and rr and t and b then return l * s, rr * s, t * s, b * s end
	end
	local l, rr, t, b = Rect(frame)
	local bl, br, bt, bb = Rect(box)
	return l and bl and l >= bl - slack and rr <= br + slack and t <= bt + slack and b >= bb - slack or false
end

ns.TestKit.Define({
	name = "emotepage",
	key = "emotePageTest",
	title = "Emote Vision: the new page",
	about = "home, a moment's emotes, the looks, the card on top, dragging its buttons, and the cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "UI/CardKit.lua", "Visions/EmotePage.lua", "Visions/EmoteVision.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do if value == GONE then ns.db[key] = nil else ns.db[key] = value end end
		if ns.RefreshEmoteVision then ns.RefreshEmoteVision() end
		return "your Emote Vision settings back"
	end,
	steps = {
		{ key = "update", title = "your own settings after the update", handsOff = true, run = function(r)
			if not ns.EmoteParts then return r:Skip("Visions left out") end
			r:Verdict(ns.db.emotePageV1 == true, "the update of old saves ran")
			for _, key in ipairs({ "emoteVision", "emoteStyle", "styleGeneral", "emoteVisionLook", "emoteVisionScale", "emoteFont", "emoteVisionHold",
				"emoteVisionRepeats", "emoteVisionRepeatMins", "emoteVisionBuffs", "emoteVisionSpot" }) do
				r:Log(("  yours: %s = %s"):format(key, tostring(ns.db[key])))
			end
			r:Verdict(ns.db.emoteVisionPlates == nil and ns.db.emoteSettings == nil and ns.db.emoteStyle ~= false, "no old tab's switch left")
		end },
		{ key = "views", title = "every view, in real letters", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			local function Look(name, shot)
				P.Finish()
				r:Sleep(0.1)
				count = count + 1
				local content = P.cards[1].frame:GetParent()
				local lines = Steps.Collisions(content, { inside = content, slack = 2 })
				if not ns.noRealLayout and #lines > 0 then
					bad = bad + 1
					r:Fail(name .. ": " .. table.concat(lines, " | "):sub(1, 500))
				end
				if shot then
					r:Sleep(0.4)
					r:Shot(name, { behind = _G.SettingsPanel })
				end
			end
			Look("home", true)
			for i, line in ipairs(P.groups) do
				r:Verdict(not line.value:IsTruncated(), ("%s: its moments fit: %s"):format(line.label, tostring(line.value:GetText())))
				P.Open(line, true)
				Look("home, " .. line.label, i == 2)
				P.Open(line, false)
			end
			P.Go("home", nil, true)
			Look("home, More", true)
			P.Go("moment", "Res")
			Look("a moment: brought back to life", true)
			P.Go("moment", "Campfire")
			Look("a moment: campfire", true)
			if ns.HasCampBenefits() then
				P.Go("moment", "CampBenefits")
				Look("a moment: Camp Benefits")
			end
			P.Go("look")
			Look("the looks", true)
			local scroll = ns.SettingsPageCanvas("Emote Vision").scroll
			scroll:SetVerticalScroll(Steps.Num(scroll:GetVerticalScrollRange()) or 0)
			r:Sleep(0.5)
			r:Shot("the looks, scrolled down", { behind = _G.SettingsPanel })
			P.Go("look", nil, true)
			Look("the looks, More")
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
		end },
		{ key = "emotes", title = "a moment's emotes", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local E = ns.EmoteParts
			local moment = E.MOMENT.Res
			ns.db[moment.on], ns.db[moment.key] = true, "THANK,KNEEL,CHEER"
			P.Go("moment", "Res")
			P.Finish()
			local chips = P.chips
			local cut = {}
			for i = 1, #chips.items do if chips.pool[i].words:IsTruncated() then cut[#cut + 1] = tostring(chips.pool[i].words:GetText()) end end
			r:Verdict(#chips.items > 150, ("the game's emotes: %d chips"):format(#chips.items))
			r:Verdict(#cut == 0, "none cut: " .. table.concat(cut, ", "))
			local function Click(token)
				for i, item in ipairs(chips.items) do if item.token == token then chips.pool[i]:Click() return true end end
			end
			local own = P.OwnCard()
			r:Verdict(Click("BOW") and ns.db[moment.key] == "THANK,KNEEL,CHEER,BOW" and #own.buttonsNow == 4,
				("Bow added: %s, %d buttons on the card"):format(ns.db[moment.key], #own.buttonsNow))
			-- (A drag by the button's own scripts, the mouse said to be on the third: a real mouse can't be moved from here.)
			local hit, target = P.hits[1], P.hits[3]
			local over = target.IsMouseOver
			hit:GetScript("OnDragStart")(hit)
			target.IsMouseOver = function() return true end
			r:Sleep(0.4)
			r:Shot("the first button dragged to the third", { behind = _G.SettingsPanel })
			hit:GetScript("OnDragStop")(hit)
			target.IsMouseOver = over
			r:Verdict(ns.db[moment.key] == "KNEEL,CHEER,THANK,BOW", "dragged to the third's place: " .. ns.db[moment.key])
			for i, button in ipairs(own.buttonsNow) do
				r:Verdict(Inside(P.hits[i], button, 1) and Inside(button, P.hits[i], 1), ("button %d: its place to grab is over it"):format(i))
			end
			Click("BOW")
			r:Verdict(ns.db[moment.key] == "KNEEL,CHEER,THANK", "Bow taken off: " .. ns.db[moment.key])
			P.search:SetText("wa")
			r:Sleep(0.4)
			local found = {}
			for i, item in ipairs(chips.items) do found[i] = E.Name(item.token) end
			r:Verdict(#found > 0 and #found < 20, ("a search for wa: %s"):format(table.concat(found, ", ")))
			P.search:SetText("")
		end },
		{ key = "looks", title = "the looks", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local E = ns.EmoteParts
			ns.db.emoteVisionLook = "quest"
			P.Go("look")
			P.Finish()
			r:Sleep(0.5)
			local out, count = {}, 0
			for _, key in ipairs(E.LOOKS) do
				local tile = P.tiles[key]
				if tile and tile:IsShown() then
					count = count + 1
					if not (tile.card and Inside(tile.card, tile, 1)) then out[#out + 1] = key end
				end
			end
			r:Verdict(count >= 6 and #out == 0, ("%d looks, their cards inside their tiles%s"):format(count, #out > 0 and ", but " .. table.concat(out, ", ") or ""))
			local own, laid = P.OwnCard()
			P.Point(nil, "banner")
			r:Sleep(0.3)
			r:Verdict(laid.look == "banner" and ns.db.emoteVisionLook == "quest", "Banner pointed at: on the picture, not saved")
			r:Shot("Banner pointed at", { behind = _G.SettingsPanel })
			P.Point(nil, nil)
			P.tiles.wheel:Click()
			r:Sleep(0.3)
			r:Verdict(ns.db.emoteVisionLook == "wheel" and Inside(own, P.pictureFrame, 1), "Wheel picked, its card inside the picture")
			r:Shot("Wheel picked", { behind = _G.SettingsPanel })
			ns.db.emoteVisionLook = "quest"
			P.Touched()
		end },
		{ key = "playing", title = "the eye, and Show in", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local hold = ns.db.emoteVisionHold
			ns.db.emoteVisionHold = 3
			local own, laid = P.OwnCard()
			local eye, seen, first = P.pictureFrame.eye, {}, laid.id
			eye:GetScript("OnClick")(eye, "LeftButton")
			local low = 1
			for _ = 1, 40 do
				r:Sleep(0.2)
				if laid.id then seen[laid.id] = true end
				low = math.min(low, own:GetAlpha())
			end
			local n = 0
			for _ in pairs(seen) do n = n + 1 end
			r:Verdict(P.pictureFrame.Playing() and n >= 2 and low < 0.7, ("8 s: %d cards came by, faded to %.2f between"):format(n, low))
			r:Shot("playing", { behind = _G.SettingsPanel })
			if P.pictureFrame.Playing() then eye:GetScript("OnClick")(eye, "LeftButton") end
			r:Sleep(0.5)
			r:Verdict(not P.pictureFrame.Playing() and laid.id == first and own:GetAlpha() == 1, "stopped: the card it was on, whole")
			ns.db.emoteVisionHold = hold
			P.Go("home")
			local box = P.controls.showIn
			box:Click()
			r:Sleep(0.6)
			local editor = _G.CinematicRuleEditor
			r:Verdict(editor and editor:IsShown(), "Show in's box opens the rule editor")
			if editor then
				r:Shot("the rule editor from Show in", { behind = editor })
				editor:Hide()
			end
		end },
		{ key = "cost", title = "what it costs", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local function Ms(name, most, fn, times)
				local at, kb = debugprofilestop(), collectgarbage("count")
				for _ = 1, times or 10 do fn() end
				local ms = (debugprofilestop() - at) / (times or 10)
				r:Verdict(ms < most, ("%s: %.1f ms, %.0f KB"):format(name, ms, (collectgarbage("count") - kb) / (times or 10)))
			end
			Ms("home laid out again", 16, P.Layout)
			Ms("a moment opened", 25, function() P.Go("moment", "Res") end)
			Ms("a moment laid out again (a chip clicked)", 16, P.Layout)
			P.Finish()
			-- (Between views, as a player goes: the same view opened again shows and hides nothing.)
			Ms("home, from a moment", 25, function() P.Go("home") end, 1)
			Ms("a moment, from home", 25, function() P.Go("moment", "Res") end, 1)
			P.Go("home")
			Ms("the looks opened", 25, function() P.Go("look") end, 1)
			P.Finish()
			for _, tile in pairs(P.tiles) do if tile.card then tile.card:Hide() end end
			-- (What the view no longer does in one frame.)
			local at = debugprofilestop()
			for _, tile in pairs(P.tiles) do if tile.card then tile.card:Show() end end
			r:Log(("  every look's card shown at once: %.1f ms"):format(debugprofilestop() - at))
			Ms("home, from the looks", 25, function() P.Go("home") end, 1)
			P.Go("look")
			P.Finish()
			-- (Every tile's card drawn anew: spread over frames, 4 ms and one card each.)
			ns.db.emoteTextSize = 1.1
			P.Touched()
			Ms("the looks' cards, all drawn", 160, P.Finish, 1)
			ns.TestKit.CloseSettings()
		end },
	},
})
