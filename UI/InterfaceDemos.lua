-- The Interface list's demos (its rows' eyes, UI/OverviewPage.lua; 2026-12-26): each page's frames through a few moments in
-- turn (open world, enemy targeted, in combat, low health...), coming and going as your own settings say, then what else
-- brings them up (a message, a new buff) and the mouse. Moments that would change nothing are left out.
-- On your real frames where some are on your screen and a level fades them: the frames pass's preview shows them
-- (ns.previewRows, Core.lua), with your fade times, the rest of the UI out of the way. Else (nothing of it up now, no
-- level picked, and what needs someone to point at: Nameplates, Tooltips, Cursor) the page's own picture
-- (UI/ShowPicture.lua) as a card in the middle of the screen. What shows is S.Up's answer both ways, as on the pages.
-- A page turned off plays as if it were on, its switches back after (ShowMe.lua's sets, a /reload in the middle too).
--
-- Cost: nothing till an eye is clicked. A page's table is made at its first play and kept, its card too. While one plays:
-- real frames, the frames pass at its full pace and one SetPoint a frame while the pointer moves; a card, an alpha a frame
-- of the picture (about 10) while a moment fades in, then nothing. No garbage per frame.
local _, ns = ...
ns.INTERFACE_DEMOS = {} -- (a page -> its demo's key; UI/OverviewPage.lua reads it)
local L, S = ns.L, ns.ShowRow
local Make, Kit, Scenes, Pages = ns.ShowPageTables, ns.ShowPageKit, ns.ShowScenes, ns.SHOW_PAGES
if not (ns.ShowMeAdd and ns.DemoAdd and S and Make and Scenes and Pages) then return end

local STEP, HOVER, GLIDE, FADE = 2.6, 3.6, 1, 0.6 -- seconds: a moment, the mouse's, its way there, a card's fades
local MOST = 60 -- (at the very most: each ends by itself, with its last step)
local MOMENTS = { "world", "enemy", "friendly", "combat", "low", "group" } -- (a group last: the others are on your own)
local NONE = {}
local function Nothing() end

-- A page's table, as its page makes it (UI/ShowPages.lua), with what a page's P is asked while nothing is open but step's
-- event. (Its own copy: the page itself may be open, on another moment.)
local KIT = { AddControl = Nothing, Refresh = Nothing }
-- (Lists with no page of this kind: the Cooldown Manager's bars, the addons' frames.)
local LISTS = {
	["HUD:cdm"] = function() return Kit.List(Kit.Row("cooldowns"), Kit.Row("cooldownsutility"), Kit.Row("cooldownsbuffs"), Kit.Row("cooldownsbars")) end,
	["Advanced Frames"] = function()
		local rows = {}
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if item.key:find("^addon:") then rows[#rows + 1] = Kit.Row(item.key) end
		end
		return rows
	end,
}
local made = {}
local function PageOf(name)
	if made[name] then return made[name] end
	local page = LISTS[name] and { rows = LISTS[name]() } or Make[name](KIT)
	page.name, page.sections, page.demo = name, Pages[name] and Pages[name][2], true
	page.friendly = name == "Nameplates" -- (a friend targeted: only their plates and names change with it)
	if name == "HUD:cdm" then page.sections = { "showInCooldowns" } end
	if page.faint == nil or page.faint < 1 then page.faint = 0 end
	local P = { page = page, kit = KIT, facts = {}, rowOf = {}, lineOf = {}, On = function() return true end, Lit = Nothing, OpenLine = Nothing }
	P.OpenNow = function() return P.open end
	function P.Text(parent, font, words, point)
		local text = parent:CreateFontString(nil, "OVERLAY", font)
		text:SetPoint(point, parent, point, 0, 0)
		text:SetText(words or "")
		return text
	end
	page.P, page.all = P, Kit.Join(page.rows, page.more)
	local known = ns.showPages and ns.showPages[name]
	for _, row in ipairs(page.all) do
		row.page, P.rowOf[row.key] = page, row
		if not known then S.Known(row) end
	end
	-- (Nameplates' lines are people: UI/ShowHeads.lua.)
	for _, group in ipairs(page.groups or NONE) do
		for _, each in ipairs(group.people) do P.lineOf[each.key] = { person = each.key, label = each.label, rows = each.rows } end
	end
	if name ~= "Advanced Frames" then made[name] = page end -- (an addon may load later)
	return page
end
-- What's true in a moment (the picture's own list of them).
local function SetFacts(P, moment)
	for fact in pairs(P.facts) do P.facts[fact] = nil end
	for _, fact in ipairs(ns.SHOW_MOMENTS[moment][2]) do P.facts[fact] = true end
	if not P.facts.combat then P.facts.nocombat = true end
	ns.ShowTargetKind(P.facts)
end
local function Here(row) return not row.when or row.when() end

-- The rows up in a moment, with their parts' (the chat's tabs, the minimap's clock): what the preview shows.
local function RowsUp(P, moment)
	SetFacts(P, moment)
	local up = {}
	for _, row in ipairs(P.page.all) do
		if Here(row) and S.Up(row, P.facts) then
			up[row.key] = true
			for part, on in pairs(Scenes.PartsUp(P, row.key, P.facts) or NONE) do
				if on then up[part] = true end
			end
		end
	end
	return up
end
-- An event's: its frames, and the minimap's own ticks for its parts.
local function RowsOf(event)
	local up = {}
	for _, key in ipairs(event.of) do up[key] = true end
	if up.minimap and Kit.RevealParts then
		for part, on in pairs(Kit.RevealParts()) do if on then up[part] = true end end
	end
	return up
end
local function Same(a, b)
	for key in pairs(a) do if not b[key] then return false end end
	for key in pairs(b) do if not a[key] then return false end end
	return true
end

-- The moments worth showing: Up(moment) gives what's up then, and one like the last is left out.
local function Moments(page, Up)
	local steps, last = {}, nil
	for _, moment in ipairs(MOMENTS) do
		if (moment ~= "low" or page.low) and (moment ~= "group" or page.group) and (moment ~= "friendly" or page.friendly) then
			local up = Up(moment)
			if not last or not Same(up, last) then
				steps[#steps + 1] = { moment = moment, name = ns.SHOW_MOMENTS[moment][1], rows = up, secs = STEP }
				last = up
			end
		end
	end
	for _, event in ipairs(page.events or NONE) do
		if not event.quiet and event.of and #event.of > 0 and S.EventOn(event) then
			steps[#steps + 1] = { moment = "event", event = event, name = event.label, rows = RowsOf(event), secs = STEP }
			break
		end
	end
	return steps
end
-- (One moment alone: a fight's after it, the same, says that nothing changes.)
local function Pad(steps, Up)
	if #steps == 1 then
		steps[2] = { moment = "combat", name = ns.SHOW_MOMENTS.combat[1], rows = Up("combat"), secs = STEP }
	end
	return steps
end

-- On your real frames ------------------------------------------------------------------------------------------------------
local function CanFade() return ns.ProfileChosen() and ns.AnyFramePageOn and ns.AnyFramePageOn() or false end
local function KeysOf(page)
	local keys = {}
	for _, row in ipairs(page.all) do if Here(row) then keys[row.key] = true end end
	return keys
end
-- Of these rows, those with a frame on your screen now. (The game's extra button is there with nothing on it.) A walk of
-- the frames a row, as a demo starts.
local function Seen(rows)
	local seen, one = {}, {}
	for key in pairs(rows) do
		one[key] = true
		if key ~= "extra" and ns.DemoSpot(one) then seen[key] = true end
		one[key] = nil
	end
	return seen
end
-- Pages whose frames the game keeps up with nothing in them: always the picture (qef78: "Shown", and an empty screen).
local EMPTY = { ["HUD:combat"] = true, ["HUD:interface"] = true }
-- Some of a page's frames are on your screen. (An empty raid's count as visible with no group: q8a9e. The gamepad's
-- legend too, out of its mode.)
local function OnScreen(page)
	if EMPTY[page.name] or page.name == "HUD:party" and not (IsInGroup and IsInGroup())
		or page.name == "Gamepad" and not ns.IsGamePadOn() then return false end
	return CanFade() and next(Seen(KeysOf(page))) ~= nil
end
-- The mouse on one of these: where, and all that comes with it (its groups' frames).
local function HoverStep(keys, name)
	local x, y, _, row = ns.DemoSpot(keys)
	if not x then return nil end
	local up = { [row] = true }
	for _, group in ipairs(ns.GetHoverGroups()) do
		local inside = false
		for _, key in ipairs(group.members or NONE) do inside = inside or key == row end
		if inside and not group.off then
			for _, key in ipairs(group.members) do up[key] = true end
		end
	end
	return { name = name or L["Mouse over"], rows = up, x = x, y = y, secs = HOVER, hover = true }
end
local function Preview(rows)
	ns.previewRows = rows
	ns.framesWake = "interface demo"
end
local function PlayReal(steps)
	local pointer = ns.DemoPointer()
	local at, from, fromX, fromY, there = 0, 0, nil, nil, false
	pointer:Hide()
	if ns.WakeTickLook then ns.WakeTickLook("interface demo") end -- (the tick's full pace, ns.Pace)
	local function Draw(t)
		ns.previewUntil = GetTime() + 1 -- (kept on: the frames pass drops a preview at its time)
		local step = steps[at]
		while not step or t - from >= step.secs do
			if step then
				from = from + step.secs
				if step.hover then fromX, fromY = step.x, step.y end
			end
			at = at + 1
			step = steps[at]
			if not step then return true end
			there = false
			pointer:SetShown(step.hover == true)
			Preview(step.hover and NONE or step.rows)
			ns.DemoNoticeStep(at, step.hover and "" or next(step.rows) and L["Shown"] or L["Hidden"])
			if step.flash then step.flash() end
		end
		if step.hover and not there then
			local k = math.min(1, (t - from) / GLIDE)
			there = k >= 1
			local ease = k * k * (3 - 2 * k)
			local x0, y0 = fromX or UIParent:GetWidth() * 0.5, fromY or UIParent:GetHeight() * 0.45
			pointer:ClearAllPoints()
			pointer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x0 + (step.x - x0) * ease, y0 + (step.y - y0) * ease)
			if there then
				Preview(step.rows)
				ns.DemoNoticeStep(at, L["Shown"])
			end
		end
	end
	return { real = true, steps = steps, pointer = pointer, draw = Draw, At = function() return at, there end, stop = function()
		pointer:Hide()
		Preview(nil)
	end }
end

-- On the page's picture ----------------------------------------------------------------------------------------------------
-- You, and an enemy while one is targeted, where the picture leaves room for them.
local PEOPLE = { ["HUD:units"] = true, ["HUD:buffs"] = true, ["HUD:chat"] = true, ["HUD:quests"] = true, ["Cursor Hide"] = true }
local function Figure(stage, x, y, w, h, set)
	local model = CreateFrame("PlayerModel", nil, stage)
	model:SetSize(w, h)
	model:SetPoint("TOP", stage, "TOPLEFT", x, -y)
	model:SetFrameLevel(stage:GetFrameLevel())
	model.Dress = function() pcall(set, model) end
	return model
end
local function CardOf(page)
	if page.card then return page.card end
	local P = page.P
	P.canvas = CreateFrame("Frame") -- (no parent: CineMode fades UIParent's)
	P.canvas.PinTop = Nothing
	page.picture = Scenes[page.name]
	page.pic = ns.ShowPicture(P, page)
	if page.Arrange then page.Arrange() end
	local stage = page.pic.stage
	if PEOPLE[page.name] then
		page.you = Figure(stage, 298, 18, 80, 100, function(model)
			model:SetUnit("player")
			model:SetFacing(math.pi)
		end)
		page.foe = Figure(stage, 344, -2, 52, 58, function(model)
			model:SetDisplayInfo(384) -- (Quest Vision's gnoll)
			model:SetFacing(0)
		end)
	end
	page.card = ns.DemoCard(nil, page.pic.frame)
	return page.card
end
-- What's up in a moment, by the picture's frames.
local function FramesUp(page)
	return function(moment)
		SetFacts(page.P, moment)
		page.P.open, page.P.moment = nil, moment -- (the last play's event, which would answer for every moment)
		local up = {}
		for i, f in ipairs(page.pic.stage.frames) do
			if (page.Up or page.pic.Up)(f.id, f) then up[i] = true end
		end
		return up
	end
end
-- Shows a step: its moment, and each frame's alpha from what it was.
local function Show(page, step)
	local P = page.P
	P.open = step.event and { event = step.event } or nil
	P.moment, page.demoPhase = step.moment, step.phase
	page.pic.Moment(step.moment)
	for _, f in ipairs(page.pic.stage.frames) do f.was = f.now or 1 end
	page.pic.Paint()
	if step.hover then
		for i, f in ipairs(page.pic.stage.frames) do
			if step.rows[i] then
				f.up, f.shownAt = true, 1
				if f.Paint then f.Paint(P.facts, true, P.moment) end
			end
		end
	end
	if page.foe then page.foe:SetShown(P.facts.enemy == true) end
end
local function Fade(page, k)
	k = math.min(1, k)
	for _, f in ipairs(page.pic.stage.frames) do
		f.now = f.was + (f.shownAt - f.was) * k
		f.art:SetAlpha(f.now)
	end
end
local function Begin(page)
	local card = CardOf(page)
	for _, f in ipairs(page.pic.stage.frames) do f.now = nil end
	ns.ShowDemoCard(card)
	if page.you then
		page.you.Dress()
		page.foe.Dress()
	end
	return card
end
local function PlayCard(page, Steps)
	local card = Begin(page)
	local steps = Steps(page)
	local at, from, faded = 0, 0, false
	return { card = card, page = page, steps = steps, At = function() return at end, draw = function(t)
		while at == 0 or t - from >= steps[at].secs do
			if at > 0 then from = from + steps[at].secs end
			at = at + 1
			if not steps[at] then return true end
			faded = false
			Show(page, steps[at])
			-- (Nameplates' people each have their own: no one word for them.)
			ns.DemoNoticeStep(at, page.name == "Nameplates" and "" or next(steps[at].rows) and L["Shown"] or L["Hidden"])
		end
		if not faded then
			local k = (t - from) / FADE
			Fade(page, k)
			faded = k >= 1
		end
	end }
end
local function CardSteps(page)
	-- (An event's own frames: the picture asks for them itself, by the line that's open.)
	local Up = FramesUp(page)
	local steps, any = Moments(page, Up), false
	for _, step in ipairs(steps) do any = any or next(step.rows) ~= nil end
	-- (Hidden all along: what the mouse brings back, as your Mouseover groups say.)
	if not any and page.name ~= "Nameplates" and ns.PageOn("mouseover") then
		local over, up = {}, {}
		for _, group in ipairs(ns.GetHoverGroups()) do
			if not group.off then for _, key in ipairs(group.members or NONE) do over[key] = true end end
		end
		for i, f in ipairs(page.pic.stage.frames) do if over[f.id] then up[i] = true end end
		if next(up) then steps[#steps + 1] = { moment = "world", name = L["Mouse over"], rows = up, secs = STEP, hover = true } end
	end
	return Pad(steps, Up)
end
-- Tooltips: the first with any up in two parts, as you point and after your seconds.
local function TooltipSteps(page)
	local steps = Pad(Moments(page, FramesUp(page)), FramesUp(page))
	local after = tonumber(ns.GetDB().tooltipFullAfter) or 0
	if after <= 0 then return steps end
	for i, step in ipairs(steps) do
		if next(step.rows) then
			step.phase, step.name = "First", L["Right away"]
			table.insert(steps, i + 1, { moment = step.moment, rows = step.rows, secs = STEP, phase = "Later",
				name = L["After %d sec"]:format(math.max(1, after)) })
			break
		end
	end
	return steps
end
-- Cursor: it moves about, rests for your seconds and goes, and is back as it moves.
local function PlayCursor(page)
	local card = Begin(page)
	local pic, moment = page.pic, "camera"
	local Up = FramesUp(page)
	for _, each in ipairs({ "world", "enemy", "combat" }) do
		if next((Up(each))) then moment = each break end
	end
	local f = pic.stage.frames[1]
	Show(page, { moment = moment })
	f.up = false
	f.Paint(page.P.facts, false) -- (the picture has it faint where it hides: here it goes as you watch)
	local rest = math.max(0.5, math.min(4, tonumber(ns.GetDB().cursorHideDelay) or 1))
	local steps = { { name = L["Moving"], secs = 2.4 }, { name = L["Mouse still"], secs = rest + 2 }, { name = L["Moving"], secs = 2.4 } }
	local at, from, gone = 0, 0, nil
	local function Place(k) -- (a loop round the picture, ending where it began)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", 400 - 190 * (1 - math.cos(k * math.pi * 2)) / 2, -(60 + 34 * math.sin(k * math.pi * 2)))
	end
	return { card = card, page = page, steps = steps, cursor = f, At = function() return at end, draw = function(t)
		while at == 0 or t - from >= steps[at].secs do
			if at > 0 then from = from + steps[at].secs end
			at = at + 1
			if not steps[at] then return true end
			gone = nil
			ns.DemoNoticeStep(at, L["Shown"])
		end
		if at == 2 then
			local k = math.max(0, math.min(1, (t - from - rest) / 0.3))
			f.art:SetAlpha(1 - k)
			if k >= 1 and not gone then
				gone = true
				ns.DemoNoticeStep(at, L["Hidden"])
			end
		else
			f.art:SetAlpha(1)
			Place((t - from) / steps[at].secs)
		end
	end }
end

-- Each row's ----------------------------------------------------------------------------------------------------------------
local PLAYS = { ["Tooltips"] = function(page) return PlayCard(page, TooltipSteps) end, ["Cursor Hide"] = PlayCursor }
-- Mouseover: your groups with something on the screen, three at most, pointed at in turn.
local GROUPS_MOST = 3
local function GroupSteps()
	local steps = {}
	for _, group in ipairs(ns.GetHoverGroups()) do
		if not group.off and #steps < GROUPS_MOST then
			local keys = {}
			for _, key in ipairs(group.members or NONE) do keys[key] = true end
			if not (keys.party or keys.raidplayers) or IsInGroup and IsInGroup() then
				local step = HoverStep(keys, L[group.name])
				if step then steps[#steps + 1] = step end
			end
		end
	end
	return steps
end
local ROWS = { "HUD:units", "HUD:prd", "HUD:party", "HUD:bars", "Gamepad", "HUD:buffs", "HUD:swingtimer", "HUD:cdm", "HUD:chat", "HUD:minimap",
	"HUD:quests", "HUD:combat", "HUD:interface", "Nameplates", "Mouseover groups", "Tooltips", "Cursor Hide", "Advanced Frames" }
local LABEL = { ["HUD:cdm"] = "Cooldown Manager", ["Advanced Frames"] = "Addons" }
local LINES = { ["Mouseover groups"] = "Points at your frames' groups in turn: each comes back with the mouse on it.",
	["Tooltips"] = "What a tooltip shows, and when, by your own settings.",
	["Cursor Hide"] = "The cursor goes once the mouse is still, and is back as it moves." }
local LINE = "What shows when, by your own settings."

for _, name in ipairs(ROWS) do
	local groups, card = name == "Mouseover groups", Scenes[name] ~= nil and name ~= "Mouseover groups"
	-- (A card only: what needs someone to point at.)
	local realOK = not (PLAYS[name] or name == "Nameplates")
	if Make[name] or LISTS[name] then
		local key, last = "ui" .. name:gsub("^HUD:", ""):gsub("%W", ""):gsub("^%l", string.upper), nil
		ns.INTERFACE_DEMOS[name] = key
		ns.DemoSay(key, function() return Pages[name] and Pages[name][1] or L[LABEL[name]], L[LINES[name] or LINE] end)
		ns.DemoSteps[key] = function() return last and last.steps or NONE, 60 end
		ns.DemoAdd(key, { seconds = function() return MOST end, switches = NONE,
			sets = function()
				local sets, page = {}, PageOf(name)
				if groups then
					sets.mouseover = true
				elseif not S.PageOn(page) then
					for _, section in ipairs(page.sections) do sets[section] = true end
				end
				return sets
			end,
			blocked = not card and function()
				if not CanFade() then return L["It brings back a faded frame: pick a level that fades your UI."] end
				if groups and #GroupSteps() == 0 or not groups and not OnScreen(PageOf(name)) then return L["None of these frames are on your screen now."] end
			end or nil,
			begin = function()
				if groups then
					last = PlayReal(GroupSteps())
					return last
				end
				local page = PageOf(name)
				if realOK and OnScreen(page) then
					local function Up(moment) return Seen(RowsUp(page.P, moment)) end
					local steps = Moments(page, Up)
					if ns.PageOn("mouseover") then steps[#steps + 1] = HoverStep(KeysOf(page)) end
					Pad(steps, Up)
					if name == "HUD:cdm" and ns.TestCooldownFlash and ns.PageOn("handleCooldowns") then
						for _, step in ipairs(steps) do if step.moment == "combat" then step.flash = ns.TestCooldownFlash end end
					end
					last = PlayReal(steps)
				else
					last = (PLAYS[name] or function() return PlayCard(page, CardSteps) end)(page)
				end
				return last
			end })
	end
end

-- Text on You (Style/SelfTextMenu.lua, WoW Forever): its page's own mix of texts where yours show, in your look.
-- (The page is made as Style's files run, after this one.)
if not ns.isRetail then ns.INTERFACE_DEMOS["Self Text Style"] = "uiSelfText" end
ns.Module("style", function()
	if not ns.selfTextMenu then return end
	local EVERY, AFTER = 0.38, 2 -- seconds: from one text to the next, and for the last to go
	local mix = ns.SELF_TEXT_MIX
	ns.DemoSay("uiSelfText", function() return L["Text on You"], L["Your floating combat text, drawn beside you, with its own look for each kind."] end)
	ns.DemoAdd("uiSelfText", { seconds = function() return #mix * EVERY + AFTER end, switches = NONE,
		begin = function()
			local said = 0
			return { draw = function(t)
				while said < #mix and t >= said * EVERY do
					said = said + 1
					local each = mix[said]
					ns.SelfTextSample(each[1], each[2], each[3])
				end
			end }
		end })
end)
