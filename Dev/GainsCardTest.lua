-- /cine debug gainscard: the Gains card (Visions/GainsCard.lua) in game: its
-- tab, the game's own line formats read, the card beside the default bars and
-- with CineMode on, the game's tooltip taking its place, and one real loot.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
if not (ns.TestKit and Steps) then return end

local SETTINGS = { "cards", "gainsCard", "gainsItems", "gainsMoney", "gainsSkill", "gainsRep", "gainsXP",
	"gainsQuality", "gainsHideChat", "gainsSpot", "outsideCineCards" }

local function Ready(r)
	if not ns.Gains then
		r:Fail("no ns.Gains: /reload didn't load Visions/GainsCard.lua")
		return false
	end
	for _, key in ipairs({ "cards", "gainsCard", "gainsItems", "gainsMoney", "gainsSkill", "gainsRep", "gainsXP",
			"outsideCineCards" }) do
		r:Set(key, true)
	end
	r:Set("gainsQuality", 0)
	r:Set("gainsHideChat", false)
	r:Set("gainsSpot", nil)
	ns.Gains.Clear()
	return true
end

local function Where(r, when)
	local x, y, rule = ns.Gains.Spot()
	local state = ns.Gains.State()
	local frame = state.frame
	r:Log(("%s: rule %s, spot %.0f, %.0f, screen %.0f x %.0f, in the way %s"):format(when, rule, x, y,
		UIParent:GetWidth(), UIParent:GetHeight(), tostring(ns.Gains.InTheWay())))
	if frame and frame:IsShown() then
		r:Log(("  card alpha %s, left %s, bottom %s"):format(Steps.Show(frame:GetAlpha()), Steps.Show(frame:GetLeft()),
			Steps.Show(frame:GetBottom())))
	end
	return rule
end

-- The bars' left end as the game has it, in UIParent's units, and the card's
-- right end.
local function Beside(r)
	local left, names = nil, {}
	for _, name in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MicroMenuContainer", "BagsBar" }) do
		local bar = _G[name]
		for _, region in ipairs({ bar, bar and bar.EndCaps and bar.EndCaps.LeftEndCap }) do
			local l = region:IsShown() and region:GetLeft()
			if l then
				l = l * region:GetEffectiveScale() / UIParent:GetEffectiveScale()
				left = math.min(left or l, l)
				names[#names + 1] = ("%s%s %.0f"):format(name, region == bar and "" or " left cap", l)
			end
		end
	end
	r:Log("  bars' left edges: " .. table.concat(names, ", "))
	local right = ns.Gains.State().frame:GetRight()
	r:Verdict(left ~= nil and right ~= nil and right <= left,
		("the card ends left of the bars (card %s, bars %s)"):format(Steps.Show(right), Steps.Show(left)))
end

-- The line a tally makes, as the log has it.
local function Said(done)
	if not done then return "nothing" end
	local word, line = ns.Gains.Words(done)
	return word .. " | " .. tostring(line):gsub("|", "||")
end

-- The settings page that's up, for a tab that didn't come.
local function Shown(r, page, when)
	local panel = SettingsPanel
	local category = panel and panel.GetCurrentCategory and panel:GetCurrentCategory()
	r:Log(("%s: window %s, category %s, Gains page shown %s, visible %s"):format(when,
		tostring(panel and panel:IsShown()), tostring(category and category.GetName and category:GetName()),
		tostring(page and page:IsShown()), tostring(page and page:IsVisible())))
end

-- What the card sees of the tooltip in its place.
local function Tooltip(r, when)
	local x, y = ns.Gains.Spot()
	local tip, state = GameTooltip, ns.Gains.State()
	r:Log(("%s: in the way %s, card up %s alpha %s; tooltip shown %s, visible %s, alpha %s, scale %s; " ..
		"its left %s right %s bottom %s top %s; spot %.0f, %.0f"):format(when, tostring(ns.Gains.InTheWay()),
		tostring(state.current ~= nil), Steps.Show(state.frame and state.frame:GetAlpha()), tostring(tip:IsShown()),
		tostring(tip:IsVisible()), Steps.Show(tip:GetEffectiveAlpha()), Steps.Show(tip:GetEffectiveScale()),
		Steps.Show(tip:GetLeft()), Steps.Show(tip:GetRight()), Steps.Show(tip:GetBottom()), Steps.Show(tip:GetTop()), x, y))
end

-- The lanes as they're up: a kind each, none over another, all on the screen.
local function Number(value)
	return type(value) == "number" and value or nil
end
local function Lanes(r, when)
	local lanes, clear, on, last = ns.Gains.State().lanes, true, true, nil
	for i, lane in ipairs(lanes) do
		local word = lane.meta:GetText()
		local left = Number((word and word ~= "" and lane.meta or lane.line):GetLeft())
		local right = Number(lane.line:GetRight())
		r:Log(("  %s lane %d: at %.0f wide %.0f, on screen %s to %s, %s | %s"):format(when, i, lane.at, lane.width,
			Steps.Show(left), Steps.Show(right), tostring(word), tostring(lane.line:GetText()):gsub("|", "||")))
		if left and right and lane.width > 0 then
			clear = clear and (not last or right <= last + 1)
			on = on and left >= -1
			last = left
		end
	end
	r:Verdict(clear and on, ("%s: %d lanes, none over another (%s), all on the screen (%s)"):format(when, #lanes,
		tostring(clear), tostring(on)))
	return #lanes
end

local function Round(r, label)
	ns.Gains.Demo()
	r:Sleep(0.6)
	local state = ns.Gains.State()
	r:Verdict(state.shown and state.current ~= nil and state.frame:GetAlpha() > 0.9,
		label .. ": the card up (" .. Said(state.current) .. ", " .. #state.ready .. " waiting)")
	Where(r, label)
	Beside(r)
	r:Verdict(Lanes(r, label) >= 2, label .. ": the kinds side by side")
	r:Shot(label .. " lanes")
	r:Sleep(1.5)
	-- (Whatever had no room has its turn now. The shot comes a second or two
	-- after it's asked: asked 5 s later, it found the lanes gone.)
	Lanes(r, label .. " next turn")
	r:Shot(label .. " lanes, next turn")
	ns.Gains.Clear()
end

ns.TestKit.Define({
	name = "gainscard", key = "gainsCardTest", title = "Gains card",
	about = "the Cards page's Gains tab card: its tab, its spot, the tooltip, one real loot",
	needs = "be near something to loot (a mob, a chest, an herb)",
	gamepad = false,
	settings = SETTINGS,
	steps = {
		{ key = "tab", title = "the Gains tab", seconds = 8, run = function(r)
			if not Ready(r) then return end
			r:Set("gainsCard", false)
			r:Verdict(not ns.Gains.Add({ kind = "money", amount = 5 }), "switch off: no card")
			r:Set("gainsCard", true)
			ns.OpenOptions("Card Gains")
			r:Sleep(1)
			local page = ns.Gains.page
			local byName = page and page:IsVisible() and true or false
			r:Verdict(byName, "opened by name: the Gains tab is up (page made " .. tostring(page ~= nil) .. ")")
			Shown(r, page, "1 s after the open")
			if not byName then
				r:Sleep(1.5)
				Shown(r, page, "2.5 s after the open")
			end
			if not byName then
				ns.ShowHubPage("Card Gains") -- (the tab's own click)
				r:Sleep(1)
				r:Verdict(page and page:IsVisible() and true or false, "the tab's click: the Gains tab is up")
			end
			r:Shot("the Gains tab")
			r:Sleep(1.2)
			ns.TestKit.CloseSettings()
		end },
		{ key = "long", title = "a long line, and the picture's spot", seconds = 16, run = function(r)
			if not Ready(r) then return end
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			-- (B252: the player's five goblin factions at once, with the game's own text widths.)
			local names = { "Cartel Gentepression", "Baie-du-Butin", "Long-Guet", "Gadgetzan", "Cabestan" }
			for _, spot in ipairs({ false, { x = 0.32, y = 0.1 } }) do
				local label = spot and "dragged left" or "starting spot"
				r:Set("gainsSpot", spot or nil)
				ns.Gains.Clear()
				for _, name in ipairs(names) do ns.Gains.Add({ kind = "rep", name = name, amount = 50 }) end
				ns.Gains.Finish()
				ns.Gains.Tick()
				r:Sleep(0.6)
				Where(r, label)
				r:Verdict(Lanes(r, label) == 1, label .. ": five reputations on one line")
				r:Shot(label .. ", five reputations")
				r:Sleep(1.2)
			end
			-- (B253: the Gains tab's picture against the real spot, both as a share of their screen.)
			ns.OpenOptions("Card Gains")
			r:Sleep(1)
			local P = ns.cardPages and ns.cardPages["Card Vision"]
			local line, picture = P and P.gainsLine, P and P.pictureFrame
			if not (line and picture and line:IsVisible()) then
				r:Fail("the Gains tab's picture isn't up")
				ns.TestKit.CloseSettings()
				return
			end
			for _, spot in ipairs({ false, { x = 0.6, y = 0.5 } }) do
				local label = spot and "picture, dragged" or "picture, starting spot"
				r:Set("gainsSpot", spot or nil)
				P.Layout()
				r:Sleep(0.3)
				local x, y, rule = ns.Gains.Spot()
				local k = line:GetEffectiveScale() / picture:GetEffectiveScale()
				local px = (line:GetRight() * k - picture:GetLeft()) / picture:GetWidth()
				local py = (line:GetBottom() * k - picture:GetBottom()) / picture:GetHeight()
				local left = ns.ScreenRect()
				local sx, sy = (x - left) / select(3, ns.ScreenRect()), y / UIParent:GetHeight()
				r:Log(("%s: rule %s, line scale %s"):format(label, rule, Steps.Show(line:GetScale())))
				r:Verdict(math.abs(px - sx) < 0.05 and math.abs(py - sy) < 0.1,
					("%s: at %.2f, %.2f of the picture, %.2f, %.2f of the screen"):format(label, px, py, sx, sy))
				r:Shot(label)
				r:Sleep(1.2)
			end
			ns.TestKit.CloseSettings()
			ns.Gains.Clear()
		end },
		{ key = "lines", title = "the game's own lines", run = function(r)
			if not Ready(r) then return end
			local link = "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r"
			for _, case in ipairs({
				{ "CHAT_MSG_LOOT", "LOOT_ITEM_SELF", { link } },
				{ "CHAT_MSG_LOOT", "LOOT_ITEM_SELF_MULTIPLE", { link, 4 } },
				{ "CHAT_MSG_LOOT", "LOOT_ITEM_PUSHED_SELF", { link } },
				{ "CHAT_MSG_COMBAT_FACTION_CHANGE", "FACTION_STANDING_INCREASED", { "Stormwind", 25 } },
				{ "CHAT_MSG_SKILL", "SKILL_RANK_UP", { "Skinning", 74 } },
			}) do
				local event, name, values = case[1], case[2], case[3]
				local format = _G[name]
				local gain = format and ns.Gains.Read(event, format:format(unpack(values)))
				r:Verdict(gain ~= nil, ("%s %q read: %s"):format(name, tostring(format),
					gain and (gain.kind .. " " .. tostring(gain.name) .. " " .. gain.amount) or "nothing"))
			end
		end },
		{ key = "bars", title = "beside the default bars", seconds = 14, run = function(r)
			if not Ready(r) then return end
			if not Steps.Cine(r, false, { keep = "cine" }) then return end
			Round(r, "bars showing")
		end },
		{ key = "cine", title = "CineMode on", seconds = 14, run = function(r)
			if not Ready(r) then return end
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			Round(r, "CineMode on")
		end },
		{ key = "tooltip", title = "the tooltip in its place", seconds = 12, run = function(r)
			if not Ready(r) then return end
			-- (With CineMode on, as it is played: the run that failed had it on.)
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			ns.Gains.Add({ kind = "money", amount = 214 })
			ns.Gains.Finish()
			r:Sleep(0.6)
			local x, y = ns.Gains.Spot()
			GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
			GameTooltip:ClearAllPoints()
			GameTooltip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x, y)
			GameTooltip:SetText("Something in the way")
			GameTooltip:Show()
			Tooltip(r, "tooltip just shown")
			r:Sleep(3)
			Tooltip(r, "tooltip up 3 s")
			local state = ns.Gains.State()
			-- (A tooltip nobody can see takes no place: the card stays.)
			local seen = GameTooltip:IsVisible() and GameTooltip:GetEffectiveAlpha() >= 0.1
			local shown = state.current ~= nil and state.frame:GetAlpha() > 0.9
			if seen then
				r:Verdict(state.current ~= nil and state.frame:GetAlpha() < 0.1,
					"tooltip there: card out of sight, its turn waiting")
			else
				r:Verdict(shown, "tooltip up but faded out: the card stays")
			end
			r:Shot("the tooltip's place in CineMode")
			GameTooltip:Hide()
			r:Sleep(0.6)
			state = ns.Gains.State()
			r:Verdict(state.current ~= nil and state.frame:GetAlpha() > 0.9, "tooltip gone: card back")
			r:Sleep(6)
			r:Verdict(not ns.Gains.State().shown and not ns.Gains.State().ticking, "then down, nothing ticking")
		end },
		{ key = "fadeout", title = "a line fades out", seconds = 14, run = function(r)
			if not Ready(r) then return end
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			ns.Gains.Add({ kind = "money", amount = 214 })
			ns.Gains.Finish()
			r:Sleep(1.5) -- (past the fade in, mid hold)
			local lane = ns.Gains.State().lanes[1]
			if not lane then
				r:Fail("no line up 1.5 s after the tally")
				return
			end
			local held = lane:GetAlpha()
			r:Log(("mid hold: alpha %s, left %s s"):format(Steps.Show(held), Steps.Show(lane.left)))
			r:Verdict(held > 0.95, "mid hold: the line fully visible")
			local lowest, faded, start = held, false, GetTime()
			while lane.tally ~= nil and GetTime() - start < 9 do
				local alpha = lane:GetAlpha()
				if lane.left <= 0.6 then
					r:Log(("  left %s s: alpha %s, leaving %s"):format(Steps.Show(lane.left), Steps.Show(alpha),
						tostring(lane.leaving)))
				end
				lowest = math.min(lowest, alpha)
				if alpha > 0.05 and alpha < 0.95 then faded = true end
				r:Sleep(0.05)
			end
			r:Verdict(lane.tally == nil, ("the line went within 9 s (%s s up)"):format(Steps.Show(GetTime() - start + 1.5)))
			r:Verdict(faded, "the line was seen part way faded, not just on then off")
			r:Verdict(lowest < 0.2, "it got near invisible before it went (lowest alpha " .. Steps.Show(lowest) .. ")")
			r:Verdict(not lane:IsShown() and lane:GetAlpha() == 1 and not lane.leaving,
				("then hidden and ready for reuse (shown %s, alpha %s, leaving %s)"):format(tostring(lane:IsShown()),
				Steps.Show(lane:GetAlpha()), tostring(lane.leaving)))
			r:Verdict(not ns.Gains.State().shown and not ns.Gains.State().ticking, "then down, nothing ticking")
		end },
		{ key = "tally", title = "said once, when it's over", seconds = 16, run = function(r)
			if not Ready(r) then return end
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			for i = 1, 4 do
				ns.Gains.Add({ kind = "item", name = "Iron Ore", amount = 1, quality = 1 })
				if i == 2 then ns.Gains.Add({ kind = "item", name = "Jade", amount = 1, quality = 2 }) end
				r:Sleep(1.5)
				r:Verdict(ns.Gains.State().current == nil, "gain " .. i .. ", 1.5 s later: no card yet")
			end
			r:Sleep(2.2)
			local current = ns.Gains.State().current
			r:Verdict(current ~= nil and #current.gains == 2, "3 s of quiet: one line for all of it: " .. Said(current))
			Where(r, "the tally's line")
			r:Shot("one line for the lot")
			r:Sleep(5.5)
			r:Verdict(not ns.Gains.State().shown and not ns.Gains.State().ticking, "then down, nothing ticking")
		end },
		{ key = "mail", title = "money from the mailbox",
			proven = "gainscard q96e4: 1 copper said 1.8 s after the mailbox closed, nothing held after", run = function(r)
			for _, key in ipairs({ "cards", "gainsCard", "gainsMoney", "outsideCineCards" }) do
				r:Log(("yours before the test: %s = %s"):format(key, tostring(ns.Setting(key))))
			end
			if not Ready(r) then return end
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			-- (The order the game sends these in, with your money at each, is what the card stands on.)
			local watch, start, had = CreateFrame("Frame"), GetTime(), GetMoney()
			local mail = Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo
			local opened, closed, shown, gained, last
			for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "PLAYER_MONEY", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
					"PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
				watch:RegisterEvent(event)
			end
			watch:SetScript("OnEvent", function(_, event, kind)
				r:Log(("%.2f %s %s, money %+d"):format(GetTime() - start, event, tostring(kind), GetMoney() - had))
				if event == "MAIL_SHOW" then opened = true end
				-- (Either one counts as closed: a MAIL_CLOSED that never comes is one of the answers.)
				if opened and (event == "MAIL_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and kind == mail)) then
					closed = closed or GetTime()
				end
			end)
			local got = r:WaitFor("Open a mailbox, take money from a letter, close the mailbox, then wait", {
				buttons = { "No money in my mail" }, check = function()
					local state = ns.Gains.State()
					local now = ("card up %s, gathering %s, waiting %d, in the way %s"):format(tostring(state.current ~= nil),
						tostring(state.tally ~= nil), #state.ready, tostring(ns.Gains.InTheWay()))
					if opened and now ~= last then
						last = now
						r:Log(("%.2f %s"):format(GetTime() - start, now))
					end
					gained = GetMoney() - had
					if closed and state.current then shown = Said(state.current) return true end
					return closed ~= nil and gained > 0 and GetTime() - closed > 12
				end })
			watch:UnregisterAllEvents()
			if got == "button" then
				r:Skip("no money in the mail")
				ns.Gains.Clear()
				return
			end
			r:Sleep(0.3)
			Where(r, "after the mailbox")
			r:Shot("money from the mailbox")
			r:Verdict(shown ~= nil and shown:find("^Mail") ~= nil and shown:find("+", 1, true) ~= nil,
				("%s copper from the mail came up on the card: %s"):format(tostring(gained), tostring(shown)))
			-- (qf441: the mailbox stayed open for the card, and held every gain after it.)
			local held = ns.Gains.InTheWay()
			r:Verdict(held ~= "window", "no window holds the next gain (in the way: " .. tostring(held) .. ")")
			ns.Gains.Clear()
		end },
		{ key = "loot", title = "one real loot", run = function(r)
			if not Ready(r) then return end
			local watch, lines = CreateFrame("Frame"), {}
			watch:RegisterEvent("CHAT_MSG_LOOT")
			watch:RegisterEvent("CHAT_MSG_MONEY")
			watch:SetScript("OnEvent", function(_, event, message)
				if issecretvalue and issecretvalue(message) then
					lines[#lines + 1] = event .. " (secret)"
				else
					local gain = ns.Gains.Read(event, message)
					lines[#lines + 1] = event .. " " .. tostring(message):gsub("|", "||")
						.. (gain and (" -> " .. gain.kind .. " x" .. gain.amount .. " quality " .. tostring(gain.quality)) or "")
				end
			end)
			local shown
			local got = r:WaitFor("Loot or gather one thing, then wait for the card", { handsOff = false,
				buttons = { "Nothing to loot" }, check = function()
					local state = ns.Gains.State()
					if state.current and #lines > 0 then shown = Said(state.current) return true end
					return false
				end })
			if got == "button" then
				watch:UnregisterAllEvents()
				r:Skip("nothing to loot")
				return
			end
			r:Sleep(0.3)
			Where(r, "real loot")
			r:Shot("real loot")
			r:Sleep(1)
			watch:UnregisterAllEvents()
			for _, line in ipairs(lines) do r:Log(line) end
			r:Verdict(shown ~= nil, "your loot came up on the card: " .. tostring(shown))
			ns.Gains.Clear()
		end },
	},
})
