-- /cine debug cardpage: Card Vision's one page (Visions/CardsPage.lua) in the game. Offline (Tools/offline/cardpage.lua)
-- every control changes a setting; here what only the game shows: real letters, faces, the looks' own art, a drag by a
-- real mouse, what it costs.
--   1 update   the update of old saves ran; what yours became, logged
--   2 views    home, a group open, cards of each kind, the looks, More, Gains: words and controls apart, none cut
--              (PASS/FAIL), shots
--   3 cards    every card's page, everything open: nothing over or cut (PASS/FAIL)
--   4 change   a look pointed at saves nothing, picked does; "All Danger cards" reaches them, Reset puts one back
--   5 revived  Revived in the top bar: in the bar, not above it (PASS/FAIL, a shot)
--   6 cost     ms: home, a card, its looks
--   7 drag     YOU drag the card's words to the bottom left of the picture: the one thing to do
-- Your settings are kept first and put back at the end. Into CinematicDB.cardPageTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local PAGE = "Card Vision"

local function Ours(key)
	return type(key) == "string" and (key:find("^card") or key:find("^tabOn:Card") or key == "cards" or key == "visionsAll"
		or key == "styleGeneral" or key == "combatOnEnter" or key == "gainsCard")
end
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do if Ours(key) and type(value) ~= "table" then made[key] = value end end
	return made
end
local kept
local function Open(r)
	if not ns.CARD_BY_ID then r:Skip("Visions left out") return nil end
	if kept ~= r then
		kept = r
		r:Keep("was", Snap())
	end
	for _, key in ipairs({ "visionsAll", "cards", "styleGeneral" }) do ns.db[key] = true end
	if ns.MakeLazyPages then ns.MakeLazyPages("cardpage test", { { canvas = ns.SettingsPageCanvas(PAGE) } }) end
	local P = ns.cardPages and ns.cardPages[PAGE]
	if not P then r:Fail("no Card Vision page") return nil end
	ns.OpenOptions(PAGE)
	if not r:Verdict(r:WaitStable(function() return P.pictureFrame:IsVisible() end, 0.3, 6, 0.1), "the page is up") then return nil end
	P.Go("home")
	return P
end
-- What's over or cut on the view that's up, as one line, or nil.
local function Wrong(P)
	local content = P.cards[1].frame:GetParent()
	local lines = Steps.Collisions(content, { inside = content, slack = 2 })
	return not ns.noRealLayout and #lines > 0 and table.concat(lines, " | "):sub(1, 500) or nil
end
-- Drawn anew as the page's own controls do it, after settings written from here.
local function Redraw(P)
	if ns.BumpSettings then ns.BumpSettings() end
	P.Touched()
end

ns.TestKit.Define({
	name = "cardpage",
	key = "cardPageTest",
	title = "Card Vision: the new page",
	about = "home, a card, the looks, More and Gains in real letters, a change for a whole group, one drag of yours, the cost",
	needs = "Out of a fight",
	gamepad = false,
	files = { "UI/CardKit.lua", "Visions/CardsPage.lua", "Visions/CardOptions.lua", "Visions/Cards.lua" },
	putBack = function(extra)
		if not (extra and extra.was) then return "nothing changed" end
		for key in pairs(Snap()) do if extra.was[key] == nil then ns.db[key] = nil end end
		for key, value in pairs(extra.was) do ns.db[key] = value end
		if ns.BumpSettings then ns.BumpSettings() end
		if ns.RefreshOptions then ns.RefreshOptions() end
		return "your Card Vision settings back"
	end,
	steps = {
		{ key = "update", title = "your own settings after the update", handsOff = true, run = function(r)
			if not ns.CARD_BY_ID then return r:Skip("Visions left out") end
			r:Verdict(ns.db.cardPageV1 == true, "the update of old saves ran")
			local own, left = {}, {}
			for key, value in pairs(ns.db) do
				if Ours(key) and type(value) ~= "table" then
					if key:find("^tabOn:Card:.*:settings$") or key:find("^tabOn:Card:.*:style$") then left[#left + 1] = key end
					if ns.DEFAULTS[key] ~= nil and ns.DEFAULTS[key] ~= value then own[#own + 1] = key .. "=" .. tostring(value) end
				end
			end
			table.sort(own)
			for i = 1, #own, 6 do r:Log("  yours: " .. table.concat(own, ", ", i, math.min(i + 5, #own))) end
			r:Verdict(#left == 0, "no old tab's switch left" .. (#left > 0 and ": " .. table.concat(left, ", ") or ""))
		end },
		{ key = "views", title = "the views, in real letters", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			local function Look(name)
				count = count + 1
				local wrong = Wrong(P)
				if wrong then
					bad = bad + 1
					r:Fail(name .. ": " .. wrong)
				end
				r:Sleep(0.5)
				r:Shot(name, { behind = _G.SettingsPanel })
			end
			Look("home")
			P.Open(P.groupLines[1], true)
			Look("home, Combat open")
			P.Open(P.groupLines[1], false)
			P.Go("home", nil, true)
			Look("home, More")
			P.Go("card", "combatIn")
			Look("a card: Entering combat")
			P.Open(P.lookLine, true)
			Look("its looks")
			P.Open(P.lookLine, false)
			P.Go("card", "combatIn", true)
			Look("its More")
			P.Go("card", "zone")
			Look("a card with settings of its own: New zone")
			if ns.CARD_BY_ID.sleepBag then
				P.Go("card", "sleepBag")
				Look("the Sleeping bag")
			end
			P.Go("gains")
			Look("Gains")
			r:Verdict(bad == 0, ("%d views, %d wrong"):format(count, bad))
		end },
		{ key = "cards", title = "every card's page", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			local count, bad = 0, 0
			for _, event in ipairs(ns.CARD_EVENTS) do
				P.Go("card", event.id, true)
				if P.soundLine:IsShown() then P.Open(P.soundLine, true) end
				count = count + 1
				local wrong = Wrong(P)
				if wrong then
					bad = bad + 1
					r:Fail(event.id .. ": " .. wrong)
				end
				r:Sleep(0.05)
			end
			r:Verdict(bad == 0 and count > 20, ("%d cards, %d wrong"):format(count, bad))
		end },
		{ key = "change", title = "a look picked, then given to every card with it, then one put back", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			for key in pairs(Snap()) do if key:find("^card") and ns.DEFAULTS[key] ~= nil then ns.db[key] = ns.DEFAULTS[key] end end
			Redraw(P)
			P.Go("card", "combatIn")
			P.Open(P.lookLine, true)
			local was = ns.CardBase("combatIn")
			local tile = P.tiles.made.headline
			if not r:Verdict(tile and tile:IsVisible(), "the looks are up") then return end
			tile:GetScript("OnEnter")(tile)
			r:Sleep(0.5)
			r:Verdict(ns.CardBase("combatIn") == was, "Headline pointed at: nothing saved")
			r:Shot("Headline pointed at", { behind = _G.SettingsPanel })
			tile:GetScript("OnLeave")(tile)
			tile:Click()
			r:Verdict(ns.CardBase("combatIn") == "headline", "a click picks it")
			P.tiles.made[was]:Click()
			ns.db[ns.CardKey("Font", "combatIn")] = "friz"
			Redraw(P)
			r:Sleep(0.4)
			r:Verdict(P.toType:IsVisible() and not Wrong(P), "a change of its own: the three buttons, nothing over them")
			r:Shot("Also change", { behind = _G.SettingsPanel })
			P.toType:Click()
			local other
			for _, event in ipairs(ns.CardStyleUsers(was)) do if event.id ~= "combatIn" and event.id ~= "sleepBag" then other = other or event.id end end
			r:Verdict(other and ns.CardRaw(other, "Font") == "friz" and ns.CardRaw("combatIn", "Font") == "friz",
				("all %s cards have it now (%s too)"):format(tostring(was), tostring(other)))
			ns.db[ns.CardKey("Font", "combatIn")] = "default"
			ns.db[ns.CardStyleKey("Font", was)] = "default"
			ns.db[ns.CardKey("Size", "combatIn")] = 99
			Redraw(P)
			P.resetCard:Click()
			r:Verdict(ns.CardRaw("combatIn", "Size") ~= 99, "Reset puts the card's look back")
		end },
		{ key = "revived", title = "Revived in the top bar", handsOff = true, run = function(r)
			local P = Open(r)
			if not P then return end
			P.Go("card", "revived")
			P.PutSpot("top")
			r:Sleep(0.4)
			r:Verdict(P.SpotOfCard() == "top" and ns.CardRaw("revived", "OffsetY") == 0, "in the top bar, its Move up gone with it")
			local stage, grab = P.pictureFrame, P.grab
			local top, words = Steps.Num(stage:GetTop()), Steps.Num(grab:GetTop())
			r:Verdict(top and words and words <= top + 1, ("its words inside the picture (%s of %s)"):format(Steps.Show(words), Steps.Show(top)))
			local cue = P.stage.cue
			local tall = Steps.Num(cue.text:GetStringHeight())
			r:Verdict(cue.barSide == "TOP" and tall and tall >= 11, ("drawn in the bar, big enough to read (%s, %s tall)"):format(
				tostring(cue.barSide), Steps.Show(tall)))
			r:Shot("Revived in the top bar", { behind = _G.SettingsPanel })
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
			Ms("a card opened", 25, function() P.Go("card", "combatIn") end, 1)
			Ms("a card laid out again", 16, P.Layout)
			Ms("another card", 25, function() P.Go("card", "zone") end, 1)
			Ms("its looks opened", 25, function() P.Open(P.lookLine, true) end, 1)
			Ms("home, from a card", 25, function() P.Go("home") end, 1)
		end },
		{ key = "drag", title = "the card's words dragged by you", run = function(r)
			local P = Open(r)
			if not P then return end
			P.Go("card", "combatIn")
			P.PutSpot("screen")
			P.dropped = nil
			local t = GetTime()
			r:WaitFor("In the picture at the top of the settings, drag the word to another of the boxes that come up and let go",
				{ check = function() return P.SpotOfCard() ~= "screen" or GetTime() - t > 180 end })
			-- (Nobody at the mouse, run q8b2f: no answer, not a fail.)
			if not P.dropped and P.SpotOfCard() == "screen" then
				ns.TestKit.CloseSettings()
				return r:Skip("no drag in 3 minutes")
			end
			r:Sleep(0.4)
			local drop = P.dropped
			r:Log(drop and ("let go at %s, %s of the 560 x 220 picture, over %s"):format(Steps.Show(drop.nowX), Steps.Show(drop.nowY),
				tostring(drop.to)) or "no drag was made: the spot changed another way (a click under the picture)")
			r:Verdict(drop and P.SpotOfCard() == drop.to, ("the card is where it was let go: %s"):format(tostring(P.SpotOfCard())))
			r:Shot("after your drag", { behind = _G.SettingsPanel })
			ns.TestKit.CloseSettings()
		end },
	},
})
