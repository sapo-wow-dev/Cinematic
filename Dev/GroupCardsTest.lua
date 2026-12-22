-- /cine debug groupcards: the Party & Raid page's cards (UI/GroupFrames.lua)
-- in the real settings: one Party & Raid tab while the party follows the raid
-- rows, Party and Raid otherwise. Steps:
--   1 cards   the tabs, the two pickers (party frames, settings), an addon's
--             name, the rows under them, nothing over what's placed, shot
--   2 heal    Heal Vision's line: gone with its page switched off, there with it
--             on and a box ticked
--   3 write   the game's Use Raid-Style Party Frames written (SaveLayouts +
--             SetActiveLayout on the active layout) and read back, then put back:
--             the probe, and what a preset layout answers
--   4 ask     the same from the card's picker: the warning, Cancel, Accept
--   5 group   waits for a party or raid: the frames found on screen, and the "?"
--             saying why they show (CineMode on, the rows on Always), shot
--   6 parts   the Parts line opens, shot
-- Your choices are put back at the end. Into CinematicDB.groupCardsTestLog.
local _, ns = ...

-- A button pressed (its own script: the offline stand-in has no Click).
local function Press(button)
	button:GetScript("OnClick")(button, "LeftButton")
end

-- The page a card sets in a party or a raid now (shared: both the raid's).
local function PageNow(kind)
	local Group = ns.GroupFrames
	return (kind == "raid" or Group.Shared()) and "raid" or Group.PartyPage()
end

local function Open(r, kind)
	ns.OpenOptions("Standard Frames")
	ns.OpenFramesSection(PageNow(kind))
	r:Sleep(0.8)
	local card = ns.GroupFrames.cards and ns.GroupFrames.cards[PageNow(kind)]
	if not card then r:Fail("no card made for " .. PageNow(kind)) end
	return card
end

local function Says(card)
	return card.by:IsShown() and tostring(card.by:GetText()) or ""
end

-- The page's tab strip: one "Party & Raid" tab while shared, else two.
local function Tabs(r)
	local strip = ns.GroupFrames.strip
	if not r:Require(strip ~= nil, "the page's tab strip is known") then return end
	local party, raid = strip.frames[1], strip.frames[2]
	local shared = ns.GroupFrames.Shared()
	r:Verdict(party:IsShown() == not shared and raid:IsShown()
		and raid:GetText() == ns.L[shared and "Party & Raid" or "Raid"],
		("tabs (shared %s): Party %s, the other reads %q"):format(tostring(shared),
			party:IsShown() and "shown" or "hidden", tostring(raid:GetText())))
end

-- What a control covers on the page (nothing: clear), in every state we make.
local function Clear(r, control, what)
	if not (control and control:IsVisible()) then return end
	local hits = r:Overlaps(control, SettingsPanel)
	r:Verdict(#hits == 0, what .. (#hits == 0 and " has nothing over it" or (" covers: " .. table.concat(hits, ", "))))
end

local function Look(r, kind)
	local card = Open(r, kind)
	if not card then return end
	local Group = ns.GroupFrames
	local drawer = Group.Drawer(kind)
	local shared = Group.Shared()
	local _, gameKept = ns.PartyStandIn()
	local picks = (kind == "party" or shared) and Group.HasRaidStyle()
		and (not ns.PartyStandIn() or gameKept) and true or false
	r:Log(("%s card (page %s): addon line %q | addon %s | raid-style party %s | shared %s | pickers %s / %s | Heal Vision line %s"):format(
		kind, PageNow(kind), Says(card), tostring(drawer), tostring(ns.RaidStyleParty()), tostring(shared),
		tostring(card.stylePick:IsShown()), tostring(card.ownPick:IsShown()), tostring(card.healOn)))
	r:Verdict(card:IsVisible(), kind .. " card up")
	Tabs(r)
	-- (Only an addon's name is said: the game's own frames need no sentence.)
	if drawer then
		r:Verdict(Says(card):find(drawer, 1, true) ~= nil, kind .. " card names the addon drawing the frames: " .. Says(card))
		Clear(r, card.by, "the addon's name")
	end
	r:Verdict(card.stylePick:IsShown() == picks, ("the party frames picker is %s (wanted %s)"):format(
		card.stylePick:IsShown() and "shown" or "hidden", tostring(picks)))
	local two = picks and Group.PartyPage() == "rsparty"
	r:Verdict(card.ownPick:IsShown() == two, ("the settings picker is %s (wanted %s)"):format(
		card.ownPick:IsShown() and "shown" or "hidden", tostring(two)))
	if picks then
		r:Verdict(card.stylePick.picked == (ns.RaidStyleParty() and 2 or 1),
			("its choice is %s, the game has raid-style %s"):format(tostring(card.stylePick.picked), tostring(ns.RaidStyleParty())))
		Clear(r, card.stylePick, "the party frames picker")
	end
	if two then
		r:Verdict(card.ownPick.picked == (ns.Setting("raidStylePartySame") and 1 or 2),
			"the settings picker says " .. tostring(card.ownPick.picked))
		Clear(r, card.ownPick, "the settings picker")
	end
	Clear(r, card.heal, "Heal Vision's line")
	r:Shot("the " .. kind .. " card", { behind = SettingsPanel })
end

-- The rows' Always ticks (cineShow), kept for the end.
local KEYS = {
	party = { "party" },
	rsparty = { "rspartyplayers", "rspartypets" },
	raid = { "raidplayers", "raidpets" },
}
local function Always(r, page)
	local db = ns.GetDB()
	db.cineShow = db.cineShow or {}
	for _, key in ipairs(KEYS[page]) do
		r:Keep("always:" .. key, db.cineShow[key] == nil and "nil" or db.cineShow[key])
		db.cineShow[key] = true
	end
	if ns.BumpSettings then ns.BumpSettings() end
end

local function PutBack(extra)
	local db = ns.GetDB()
	for _, keys in pairs(KEYS) do
		for _, key in ipairs(keys) do
			local saved = extra["always:" .. key]
			if saved ~= nil and db.cineShow then db.cineShow[key] = saved ~= "nil" and saved or nil end
		end
	end
	local was = extra.raidStyleWas
	local Group = ns.GroupFrames
	if was ~= nil and Group.HasRaidStyle() and (ns.RaidStyleParty() and true or false) ~= was and not InCombatLockdown() then
		Group.SetRaidStyle(was)
	end
	if ns.BumpSettings then ns.BumpSettings() end
	return "the rows' choices and the raid-style setting put back"
end

-- Whether the active Edit Mode layout is one of the game's own.
local function OnPreset()
	local manager = _G.EditModeManagerFrame
	if not (manager and manager.IsActiveLayoutPreset) then return false end
	local ok, preset = pcall(manager.IsActiveLayoutPreset, manager)
	return ok and preset == true
end

local function CanWrite(r)
	local Group = ns.GroupFrames
	if ns.noRealLayout then return r:Skip("offline: no real Edit Mode or popups (partytagmatrix.lua has the write)") end
	if not Group.HasRaidStyle() then return r:Skip("this client has no such setting") end
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change it") end
	if Group.PadKeepsRaidStyle() then return r:Skip("the gamepad interface keeps it on") end
	return true
end

ns.TestKit.Define({
	name = "groupcards",
	key = "groupCardsTest",
	title = "Party & Raid cards",
	about = "the Party & Raid cards: one tab or two, the party frames and settings pickers, the game option's warning, Heal Vision's line, the frames found on screen",
	needs = "A party or raid for step 5 (a follower dungeon works)",
	gamepad = false,
	context = function()
		return ("raid-style party %s, party addon %s, raid addon %s, Heal Vision %s / frames %s, layout %s%s"):format(
			tostring(ns.RaidStyleParty()), tostring(ns.PartyStandIn()), tostring(ns.RaidStandIn()),
			tostring(ns.HealVisionAny and ns.HealVisionAny() or false),
			tostring(ns.HealVisionFramesOn and ns.HealVisionFramesOn() or false),
			tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()), OnPreset() and " (a preset)" or "")
	end,
	putBack = PutBack,
	settings = { "raidStylePartySame", "handleHealVision" },
	files = { "UI/GroupFrames.lua", "Options.lua", "Core.lua" },
	steps = {
		-- (Not "solo": the queue reads that as its addon-alone step and refused
		-- "ask" or "own" queued without it, 2026-12-20.)
		{ key = "cards", title = "both cards", handsOff = true, run = function(r)
			Look(r, "party")
			Look(r, "raid")
		end },
		{ key = "heal", title = "Heal Vision's line", handsOff = true, run = function(r)
			r:Set("handleHealVision", false)
			local card = Open(r, "party")
			if not card then return end
			r:Verdict(not card.healOn and not card.heal:IsShown(),
				("its page switched off: the line is %s (boxes ticked: %s)"):format(card.heal:IsShown() and "up" or "gone",
					tostring(ns.HealVisionAny())))
			r:Set("handleHealVision", true)
			card = Open(r, "party")
			if not card then return end
			local want = ns.HealVisionFramesOn() and true or false
			r:Verdict(card.healOn == want and card.heal:IsShown() == want,
				("its page switched on: the line is %s, Heal Vision %s for these frames"):format(card.heal:IsShown() and "up" or "gone",
					want and "dims them" or "doesn't"))
			Clear(r, card.heal, "Heal Vision's line")
			r:Shot("the party card with Heal Vision's page on", { behind = SettingsPanel })
		end },
		{ key = "write", title = "the game's raid-style setting written", handsOff = true, run = function(r)
			if not CanWrite(r) then return end
			local Group = ns.GroupFrames
			local was = ns.RaidStyleParty() and true or false
			r:Keep("raidStyleWas", was)
			r:Log(("layout %s, preset %s, raid-style %s"):format(tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()),
				tostring(OnPreset()), tostring(was)))
			local ok, why = Group.SetRaidStyle(not was)
			r:Log(("write %s: ok %s, why %s"):format(tostring(not was), tostring(ok), tostring(why)))
			if not ok then
				r:Verdict(why == "preset" and OnPreset() and (ns.RaidStyleParty() and true or false) == was,
					("refused (%s), nothing changed, layout is a preset: %s"):format(tostring(why), tostring(OnPreset())))
				r:Log("a preset can't be written: the card says so, " .. Group.WhyNot(why))
				return
			end
			r:Sleep(2)
			r:Verdict((ns.RaidStyleParty() and true or false) == not was,
				("read back after 2 s: raid-style %s, wanted %s"):format(tostring(ns.RaidStyleParty()), tostring(not was)))
			Group.SetRaidStyle(was)
			r:Sleep(2)
			r:Verdict((ns.RaidStyleParty() and true or false) == was,
				("put back: raid-style %s, was %s"):format(tostring(ns.RaidStyleParty()), tostring(was)))
		end },
		{ key = "ask", title = "the warning and the change from the card", handsOff = true, run = function(r)
			if not CanWrite(r) then return end
			local Group = ns.GroupFrames
			local card = Open(r, "party")
			if not card then return end
			if not card.stylePick:IsShown() then return r:Skip("an addon draws the party frames: no party frames picker") end
			local was = ns.RaidStyleParty() and true or false
			r:Keep("raidStyleWas", was)
			local other = card.stylePick.buttons[was and 1 or 2]
			-- (A layout of the game's own can't be changed: said at the click, no
			-- warning to accept first.)
			if OnPreset() then
				Press(other)
				r:Sleep(0.8)
				r:Verdict(ns.PopupVisible("CINEMATIC_GAME_SETTING") == nil, "a preset layout: no warning comes up")
				r:Verdict((ns.RaidStyleParty() and true or false) == was and card.stylePick.picked == (was and 2 or 1),
					"the setting and the picker stayed as they were")
				r:Shot("a preset layout, clicked")
				return
			end
			Press(other)
			r:Sleep(0.6)
			local popup = ns.PopupVisible("CINEMATIC_GAME_SETTING")
			local words = popup and ((popup.Text and popup.Text:GetText()) or (popup.text and popup.text:GetText())
				or (popup.GetName and popup:GetName() and _G[popup:GetName() .. "Text"] and _G[popup:GetName() .. "Text"]:GetText())) or ""
			r:Verdict(popup ~= nil and words:find(ns.L["Use Raid-Style Party Frames"], 1, true) ~= nil,
				"the warning is up and names the setting: " .. tostring(words):gsub("\n", " "))
			r:Shot("the warning")
			ns.HidePopup("CINEMATIC_GAME_SETTING")
			r:Sleep(0.4)
			r:Verdict((ns.RaidStyleParty() and true or false) == was and card.stylePick.picked == (was and 2 or 1),
				"Cancel changed nothing and the choice stayed")
			Press(other)
			r:Sleep(0.6)
			popup = ns.PopupVisible("CINEMATIC_GAME_SETTING")
			if not r:Require(popup ~= nil, "the warning is up again") then return end
			StaticPopupDialogs.CINEMATIC_GAME_SETTING.OnAccept(popup, popup.data)
			ns.HidePopup("CINEMATIC_GAME_SETTING")
			r:Sleep(3.5) -- (written, applied, the card laid out again)
			-- (The pick takes the page along: the Party tab, or Party & Raid.)
			local went = ns.FramesSectionOpen()
			r:Verdict(went == PageNow("party"), ("the page went with the pick: at %s, wanted %s"):format(tostring(went), PageNow("party")))
			card = Open(r, "party")
			if not card then return end
			r:Verdict((ns.RaidStyleParty() and true or false) == not was,
				("Accept: raid-style %s, wanted %s"):format(tostring(ns.RaidStyleParty()), tostring(not was)))
			r:Verdict(card.stylePick.picked == (was and 1 or 2), "the picker follows: " .. tostring(card.stylePick.picked))
			Tabs(r)
			Clear(r, card.stylePick, "the party frames picker")
			r:Shot("after changing it", { behind = SettingsPanel })
			Group.SetRaidStyle(was)
			r:Sleep(2)
			r:Verdict((ns.RaidStyleParty() and true or false) == was, "put back: raid-style " .. tostring(ns.RaidStyleParty()))
		end },
		{ key = "own", title = "the settings picker: Shared or Separate", handsOff = true, run = function(r)
			local Group = ns.GroupFrames
			if Group.PartyPage() ~= "rsparty" then return r:Skip("the party frames aren't raid-style here: no settings picker") end
			if ns.noRealLayout then return r:Skip("offline: no real page layout (the matrix covers the setting)") end
			-- (A row of its own already set, so picking Separate copies nothing
			-- into the player's rows.)
			Always(r, "rsparty")
			r:Set("raidStylePartySame", true)
			local card = Open(r, "party")
			if not card then return end
			r:Verdict(ns.FramesSectionOpen() == "raid" and card.ownPick.picked == 1,
				"shared: opening Party lands on Party & Raid, the picker says Shared")
			Tabs(r)
			Clear(r, card.ownPick, "the settings picker")
			r:Shot("Party & Raid, shared", { behind = SettingsPanel })
			Press(card.ownPick.buttons[2])
			r:Sleep(0.8)
			r:Verdict(ns.Setting("raidStylePartySame") == false and ns.FramesSectionOpen() == "rsparty",
				("Separate: raidStylePartySame %s, the page at %s"):format(tostring(ns.Setting("raidStylePartySame")),
					tostring(ns.FramesSectionOpen())))
			Tabs(r)
			card = Group.cards.rsparty
			r:Verdict(card:IsVisible() and card.ownPick:IsShown() and card.ownPick.picked == 2,
				"the Party tab is up with the picker on Separate")
			Clear(r, card.ownPick, "the settings picker")
			r:Shot("the Party tab with its own rows", { behind = SettingsPanel })
			Press(card.ownPick.buttons[1])
			r:Sleep(0.8)
			r:Verdict(ns.Setting("raidStylePartySame") == true and ns.FramesSectionOpen() == "raid",
				("Shared again: raidStylePartySame %s, the page at %s"):format(tostring(ns.Setting("raidStylePartySame")),
					tostring(ns.FramesSectionOpen())))
			Tabs(r)
			-- (Show Advanced shares the tab strip.)
			ns.OpenOptions("Group Reveal")
			r:Sleep(0.8)
			r:Shot("Show Advanced under the one tab", { behind = SettingsPanel })
		end },
		{ key = "group", title = "the frames found in a group", run = function(r)
			if not IsInGroup() then
				r:WaitFor("Join a party or raid (a follower dungeon works). It goes on by itself.",
					{ check = function() return ns.Flag(IsInGroup()) end })
			end
			r:Sleep(3) -- (the frames scanned)
			local Group = ns.GroupFrames
			local kind = IsInRaid() and "raid" or "party"
			local now = Group.Now()
			local entry = Group.Entry(PageNow(kind)) or Group.Entry("party")
			r:Log(("in a %s, %d members: Now() %s, frame %s of row %s"):format(kind, GetNumGroupMembers(),
				tostring(now), tostring(entry and entry.name), tostring(entry and entry.group)))
			r:Verdict(now ~= nil, "frames with your group found on screen: " .. tostring(now))
			if not now then return end
			local card = Open(r, now)
			if not card then return end
			local drawer = Group.Drawer(now)
			r:Verdict(not drawer or Says(card):find(drawer, 1, true) ~= nil,
				("an addon's frames are named on the card: %s / %q"):format(tostring(drawer), Says(card)))
			r:Shot("in a group, the " .. now .. " card", { behind = SettingsPanel })
			-- (Why they show: asked when the "?" is hovered, with CineMode on and
			-- the rows holding them up. Off, a check passed with nothing to check,
			-- run qe5c1.)
			local page = PageNow(now)
			local cases = { { same = false, rows = page } }
			if page == "rsparty" then cases[2] = { same = true, rows = "raid" } end
			for _, case in ipairs(cases) do
				if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
				r:Set("raidStylePartySame", case.same)
				Always(r, case.rows)
				ns.TestSteps.Cine(r, true)
				r:Sleep(2)
				card = Open(r, now)
				if not card then break end
				local help = Group.help
				if not r:Require(help ~= nil and help:IsVisible(), "the page's ? is up") then break end
				help:GetScript("OnEnter")(help) -- (asks; the answer comes half a second on)
				r:Sleep(1.5)
				local tip = help.liveTip or ""
				r:Verdict(tip:find(ns.L["Showing now: %s"]:format(""), 1, true) ~= nil,
					("shared %s, rows on Always: the ? says %s"):format(tostring(case.same),
						tostring(tip):gsub("\n", " | ")))
				r:Shot("the ? tooltip, shared " .. tostring(case.same), { behind = GameTooltip })
				GameTooltip:Hide()
				ns.TestSteps.Cine(r, false)
			end
		end },
		{ key = "parts", title = "the Parts line", handsOff = true, run = function(r)
			local card = Open(r, "raid")
			if not card then return end
			local line
			for _, child in ipairs({ card:GetParent():GetChildren() }) do
				local text = child.GetText and child:GetText()
				if type(text) == "string" and text:find(ns.L["Parts"], 1, true) then line = child end
			end
			if ns.RaidStandIn() then return r:Skip("an addon draws the raid frames: no Parts line") end
			if not r:Require(line ~= nil and line:IsVisible(), "the Parts line is up") then return end
			Press(line)
			r:Sleep(0.6)
			r:Verdict((line:GetText() or ""):find("^%- ") ~= nil, "Parts opened: " .. tostring(line:GetText()))
			r:Shot("raid card, Parts open", { behind = SettingsPanel })
			Press(line)
		end },
	},
})
