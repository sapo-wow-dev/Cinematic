-- Craft Vision (Dev/CraftVision.lua; offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/craftvision.lua < /dev/null
-- The craft as Forever's probe saw it (queue q28ab, 2026-12-22: CRAFT_BEGIN,
-- then the cast's START with its length, then SUCCEEDED and STOP together):
--   * off by default: a craft starts nothing; on, CRAFT_BEGIN starts it;
--   * an instant cast (no CRAFT_BEGIN) and another spell's events start or end nothing;
--   * a recipe's base profession picks the look (ten looks, an unknown one the
--     first); a client without that profession (Inscription and Jewelcrafting
--     on Forever and Classic Era, First Aid on retail) starts nothing, and so
--     does a profession whose Show for tick is off;
--   * every look draws at every moment of a craft, within the texture pool;
--   * SUCCEEDED ends it with the ping, STOP after it changes nothing, an
--     interrupt or a failure fades it quickly; no end event: stopped anyway;
--   * the update loop runs only while a craft shows;
--   * the demo plays each look, good and cancelled.
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local function RunClient(client)
	print("== " .. client)
	CinematicDB = nil
	local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	if not ns.CraftVisionDemo then
		Check("Craft Vision loaded", false)
		return
	end
	local now = 100
	local timers = {}
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	ns.CoverSize = function() return 1920, 1080 end
	ns.noRealLayout = true
	local spells = { [3275] = 171, [9000] = 185, [9001] = 164, [9002] = 333, [9003] = 755, [9004] = 202, [9005] = 773,
		[9006] = 197, [9007] = 165, [9008] = 99999, [9009] = 129 }
	_G.C_TradeSkillUI = { GetProfessionInfoByRecipeID = function(id)
		return spells[id] and { parentProfessionID = spells[id], professionID = spells[id] + 1000 } or nil
	end }
	local castMs = 3000
	_G.UnitCastingInfo = function() return "Craft", nil, nil, 0, castMs end

	-- (Its loop run as the game does, 0.1 s a frame, while it's on.)
	local function LoopOn() return ns.CraftVisionState().frame:GetScript("OnUpdate") ~= nil end
	local function Step(seconds)
		local stop = now + seconds
		while now < stop - 1e-6 do
			now = now + 0.1
			ns.SyncFeatureLoops()
			local frame = ns.CraftVisionState().frame
			local update = frame:GetScript("OnUpdate")
			if update then update(frame, 0.1) end
			if ns.CraftEdgeTick then ns.CraftEdgeTick() end
			local due = {}
			for i = #timers, 1, -1 do
				if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
			end
			for i = #due, 1, -1 do pcall(due[i].fn) end
		end
	end
	local function State() return ns.CraftVisionState() end
	local function Cast(event, spell) wow.Fire(event, "player", "guid", spell) end

	local db = ns.db
	Check("off by default", ns.DEFAULTS.craftVision == false and db.craftVision == false, tostring(db.craftVision))
	Check("no loop at rest", not LoopOn())
	-- Off: nothing listens (no craft, no cast, no skill-up event); on: all of them do, once the switch's check has run
	-- (the page switch's callback, or the loop's once-a-second sweep: the checks below set the setting directly).
	local function Listening(event)
		local n = 0
		for _, frame in ipairs(wow.frames) do
			if frame._events[event] and frame._scripts.OnEvent then n = n + 1 end
		end
		return n
	end
	local EVENTS = { "TRADE_SKILL_CRAFT_BEGIN", "TRADE_SKILL_ITEM_CRAFTED_RESULT", "CHAT_MSG_SKILL", "UNIT_SPELLCAST_START",
		"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP" }
	local base = {} -- (what other files listen to: its own frame is the one more)
	for _, e in ipairs(EVENTS) do base[e] = Listening(e) end
	local function Heard()
		local more, none = 0, 0
		for _, e in ipairs(EVENTS) do
			local n = Listening(e) - base[e]
			if n == 1 then more = more + 1 elseif n == 0 then none = none + 1 end
		end
		return more, none
	end
	local rawFire = wow.Fire
	wow.Fire = function(...) ns.SyncFeatureLoops() return rawFire(...) end
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Check("off: a craft starts nothing", not State().running)

	db.craftVision = true
	ns.SyncFeatureLoops()
	-- (base was taken after login: with it off, so every event's count is the others'.)
	local more2 = Heard()
	Check("on: all of its events are listened to (so off listened to none)", more2 == #EVENTS, more2 .. " of " .. #EVENTS)
	db.craftVision = false
	ns.SyncFeatureLoops()
	local _, gone = Heard()
	Check("turned off again: none of them", gone == #EVENTS, gone .. " of " .. #EVENTS)
	db.craftVision = true
	ns.SyncFeatureLoops()
	-- an instant cast: no CRAFT_BEGIN, nothing starts
	Cast("UNIT_SPELLCAST_START", 3273)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3273)
	Check("an instant cast starts nothing", not State().running)

	-- a good craft, as probed: BEGIN, START (length), SUCCEEDED + STOP at the end
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Check("CRAFT_BEGIN starts it", State().running and State().shown, tostring(State().running))
	Check("Alchemy's look from the recipe's profession", State().look == "alchemy", State().look)
	Check("the loop runs", LoopOn())
	Cast("UNIT_SPELLCAST_START", 3275)
	Check("the cast's length read", math.abs(State().len - 3) < 0.01, tostring(State().len))
	Step(1.5)
	Check("it draws mid-craft", State().drawn > 0 and State().drawn <= 64, tostring(State().drawn))
	Cast("UNIT_SPELLCAST_SUCCEEDED", 9999)
	Check("another spell's end is ignored", not State().ended)
	Step(1.5)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	Check("SUCCEEDED ends it well", State().ended and State().ok == true, tostring(State().ok))
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Check("STOP after SUCCEEDED keeps it a good ending", State().ok == true, tostring(State().ok))
	Step(0.5)
	Check("the ping draws", State().running and State().drawn > 0, tostring(State().drawn))
	Step(3) -- (the finish lasts 2.6 s)
	Check("gone after the fade", not State().running and not State().shown, tostring(State().running))
	Check("the loop stops", not LoopOn())

	-- a next craft that starts at once (Create All) must not cut the rings of the one before: they play on over it
	ns.GetDB().craftVisionVary = false
	local function NextAt(gap) -- (a craft, its end, `gap` seconds, the next craft, half a second into it: what is drawn)
		ns.CraftVisionDemo("alchemy", 1.5, true, nil, 4) -- (a craft that ends well on its own after 1.5 s)
		ns.CraftVisionDemoMore(3, 1) -- (the item made three times, as the game's result would say)
		Step(1.5 + gap)
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
		Step(0.5)
		local n, icon = State().drawn, State().iconShown
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(6)
		return n, icon
	end
	local cut, cutIcon = NextAt(0.3)
	local late, lateIcon = NextAt(3.8)
	Check("rings of a craft cut off by the next play on over it", cut > late, cut .. " vs " .. late)
	Check("and so does its item (made x3)", cutIcon == true and lateIcon == false, tostring(cutIcon) .. " / " .. tostring(lateIcon))
	Check("and are gone once their time is up", late > 0 and not State().running, tostring(late))
	ns.GetDB().craftVisionVary = true

	-- the +1 of a skill-up: the game's line during a craft, the number floats up with the finish
	_G.SKILL_RANK_UP = "Your skill in %s has increased to %d."
	wow.Fire("CHAT_MSG_SKILL", "Your skill in Alchemy has increased to 300.")
	Check("a skill-up line with no craft showing does nothing", State().up == nil and not State().running)
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Cast("UNIT_SPELLCAST_START", 3275)
	Step(1)
	wow.Fire("CHAT_MSG_SKILL", "You have learned a new recipe.")
	Check("another chat line is ignored", State().up == nil)
	wow.Fire("CHAT_MSG_SKILL", "Your skill in Alchemy has increased to 301.")
	Check("the line during a craft: +1 (the last rank was 300)", State().up == 1, tostring(State().up))
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	Step(0.3)
	Check("not before the finish has run half a second", State().upShown == false)
	Step(0.7)
	Check("the +1 shows with the finish", State().upShown == true and State().drawn > 0, tostring(State().upShown))
	Step(2)
	Check("the +1 is gone after its time", State().upShown == false or not State().running, tostring(State().upShown))
	Step(3)
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Check("the next craft starts with no +1 left over", State().up == nil)
	Cast("UNIT_SPELLCAST_START", 3275)
	wow.Fire("CHAT_MSG_SKILL", "Your skill in Alchemy has increased to 303.")
	Check("a jump of two reads +2", State().up == 2, tostring(State().up))
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	Check("a cancelled craft with a +1 ends clean", not State().running, tostring(State().running))
	wow.Fire("CHAT_MSG_SKILL", 12345)
	Check("a line that is not text is ignored", true)

	-- more than one thing: a count on the item, different items side by side (the mock's A and D)
	_G.C_Item = _G.C_Item or {}
	_G.C_Item.GetItemIconByID = function(id) return "Interface\\Icons\\Item" .. id end
	_G.C_Item.GetItemQualityByID = function(id) return id == 7 and 4 or 2 end
	local function Result(t) wow.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", t) end
	local function Begin() wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275) Cast("UNIT_SPELLCAST_START", 3275) end
	Begin()
	Result({ itemID = 5, quantity = 3 })
	Check("a result of 3: the item counts 3, one kind", State().n1 == 3 and State().kinds == 1, tostring(State().n1))
	Check("the item's quality is read from the game", State().item.quality == 2, tostring(State().item and State().item.quality))
	Result({ itemID = 5, quantity = 2 })
	Check("the same item again adds up (3 + 2)", State().n1 == 5 and State().kinds == 1, tostring(State().n1))
	Result({ itemID = 6, quantity = 1 })
	Check("a different item is a second kind", State().kinds == 2, tostring(State().kinds))
	Result({ itemID = 7, quantity = 1 })
	Result({ itemID = 8, quantity = 1 })
	Check("at most three kinds", State().kinds == 3, tostring(State().kinds))
	Check("the ring's tier follows the first item", State().item.quality == 2)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	Step(0.3)
	Check("not before the finish has run a while: no count yet", State().cntShown == false)
	Step(0.5)
	Check("the count shows after the item", State().cntShown == true, tostring(State().cntShown))
	Check("the second icon shows beside the first", State().icon2Shown == true, tostring(State().icon2Shown))
	Check("pieces stay within the pool", State().pool <= 64, tostring(State().pool))
	Step(4)
	Check("both are gone after the finish", not State().running)
	Begin()
	Check("the next craft starts with no items left over", (State().kinds or 0) == 0 and State().n1 == nil)
	Result({ itemID = 5, firstCraftReward = true, quantity = 1 })
	Check("a first-craft reward is not the item", (State().kinds or 0) == 0, tostring(State().kinds))
	Result({ itemID = 5, quantity = "x" })
	Check("a quantity that is not a number reads as 1", State().n1 == 1, tostring(State().n1))
	Result({ itemID = {}, quantity = 4 })
	Check("an item id that is not a number is ignored", State().kinds == 1)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	Step(1.2)
	Result({ itemID = 5, quantity = 2 }) -- (a result after the craft ended: it counts, the badge follows)
	Check("a late result still adds to the count", State().n1 == 3, tostring(State().n1))
	Step(0.1)
	Check("...and the badge shows it", State().cntShown == true)
	Step(4)
	Begin()
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	Check("a cancelled craft with items ends clean", not State().running)

	-- a Disenchant: no CRAFT_BEGIN; it starts on its cast, and reads the loot window (the probe q1c04)
	local slots = {}
	_G.LOOT_SLOT_ITEM = 1
	_G.GetNumLootItems = function() return #slots end
	_G.GetLootSlotType = function(i) return slots[i].kind or 1 end
	_G.GetLootSlotInfo = function(i) local sl = slots[i] return sl.tex, sl.name, sl.qty, 0, sl.quality end
	local function DisStart() Cast("UNIT_SPELLCAST_START", 13262) end
	local function DisEnd() Cast("UNIT_SPELLCAST_SUCCEEDED", 13262) Cast("UNIT_SPELLCAST_STOP", 13262) end
	local function Loot(list) slots = list wow.Fire("LOOT_OPENED") end
	Cast("UNIT_SPELLCAST_START", 12345)
	Check("another spell's cast starts nothing", not State().running)
	DisStart()
	Check("a Disenchant cast starts the Enchanting look", State().running and State().dis == true and State().look == "enchanting", tostring(State().look))
	Step(1)
	Check("it draws mid-cast", State().drawn > 0 and State().drawn <= 64, tostring(State().drawn))
	DisEnd()
	Check("its end is read as a good ending", State().ok == true and State().ended)
	Step(0.3)
	Loot({ { tex = 132859, name = "Vision Dust", qty = 3, quality = 1 }, { tex = 132860, name = "Soul Dust", qty = 1, quality = 2 }, { tex = 1, name = "Gold", qty = 5, kind = 2 } })
	Check("the loot is read: two kinds (the coin slot is not one)", State().kinds == 2, tostring(State().kinds))
	Check("...the first one's stack of 3", State().n1 == 3, tostring(State().n1))
	Step(0.5)
	Check("the count and the second icon show", State().cntShown == true and State().icon2Shown == true)
	Check("pieces stay within the pool", State().pool <= 64)
	Step(4)
	Check("it is gone after the finish", not State().running)
	DisStart()
	Check("the next Disenchant starts with no items left over", (State().kinds or 0) == 0)
	DisEnd()
	Step(3)
	Loot({ { tex = 1, name = "Late", qty = 1, quality = 1 } })
	Check("loot after the run is over does nothing", not State().running)
	DisStart()
	DisEnd()
	Step(3.5)
	slots = { { tex = 5, name = "Too late", qty = 1, quality = 1 } }
	wow.Fire("LOOT_OPENED")
	Check("loot long after the cast is not counted", (State().kinds or 0) == 0)
	DisStart()
	Cast("UNIT_SPELLCAST_STOP", 13262)
	Step(3)
	Check("a cancelled Disenchant ends clean", not State().running and not LoopOn())
	-- (B146: one started while the last one's finish still shows)
	DisStart()
	DisEnd()
	Step(0.3)
	DisStart()
	Check("a Disenchant in the last one's finish starts its own", State().running and State().dis == true and not State().ended)
	Cast("UNIT_SPELLCAST_STOP", 13262)
	Step(3)
	DisStart()
	DisEnd()
	Step(0.2)
	Loot({ { tex = 7, name = "Dust", qty = "x", quality = 1 } })
	Check("a quantity that is not a number reads as 1", State().n1 == 1, tostring(State().n1))
	Step(4)
	db.craftVisionShow_enchanting = false
	DisStart()
	Check("with the Enchanting tick off: nothing starts", not State().running)
	db.craftVisionShow_enchanting = true
	db.craftVision = false
	DisStart()
	Check("with the page off: nothing starts", not State().running)
	db.craftVision = true
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Cast("UNIT_SPELLCAST_START", 3275)
	wow.Fire("LOOT_OPENED")
	Check("a loot window during an ordinary craft is not read", (State().kinds or 0) == 0)
	-- (q81b4: the window never opened, autoloot took it: LOOT_READY with no slots, then the chat line)
	_G.LOOT_ITEM_SELF, _G.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
	local function Line(id, n) return "You receive loot: |cnIQ2:|Hitem:" .. id .. "::::::::16:1490:::::::::|h[Dust]|h|r" .. (n and ("x" .. n) or "") .. "." end
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	DisStart()
	DisEnd()
	Step(0.1)
	slots = {}
	wow.Fire("LOOT_READY")
	Check("a ready window with no slots reads nothing", (State().kinds or 0) == 0)
	wow.Fire("CHAT_MSG_LOOT", Line(11174))
	Check("the chat line gives the item", State().kinds == 1 and State().n1 == 1, tostring(State().kinds))
	wow.Fire("CHAT_MSG_LOOT", Line(11174, 2))
	Check("the same item with x2 adds to it", State().n1 == 3, tostring(State().n1))
	wow.Fire("CHAT_MSG_LOOT", Line(11137, 4))
	Check("another item is a second kind", State().kinds == 2, tostring(State().kinds))
	wow.Fire("CHAT_MSG_LOOT", "Someone else receives loot: " .. Line(5))
	Check("another player's line is not ours", State().kinds == 2, tostring(State().kinds))
	wow.Fire("CHAT_MSG_LOOT", 12345)
	wow.Fire("CHAT_MSG_LOOT", "You receive loot: [no link].")
	Check("a line that is not text, or has no item, is ignored", State().kinds == 2)
	Step(4)
	DisStart()
	DisEnd()
	Step(0.1)
	slots = { { tex = 9, name = "Dust", qty = 1, quality = 2 } }
	wow.Fire("LOOT_READY")
	wow.Fire("CHAT_MSG_LOOT", Line(11174))
	Check("slots read, then the same loot's chat line: not counted twice", State().kinds == 1 and State().n1 == 1, tostring(State().n1))
	Step(4)
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)

	-- Focused Crafting, split (2026-12-24): Camera, Stay and Edge are their own switches; the cast bar and the profession
	-- window it hid are the frame hider's list (ns.FrameHider, "craft"), a list of the player's to change
	Check("camera, stay and edge: on by default, no Focused Crafting key left (the user, 2026-12-24)",
		ns.DEFAULTS.craftVisionCamera == true and ns.DEFAULTS.craftVisionStay == true and ns.DEFAULTS.craftVisionEdge == true
		and ns.DEFAULTS.craftVisionFocus == nil and db.craftVisionCamera == true and db.craftVisionEdge == true)
	Check("strength: one for all, 80% to start with", ns.DEFAULTS.craftVisionStrength == 0.8 and ns.DEFAULTS.craftVisionStrength_alchemy == nil)
	-- (Plain stand-ins: the stub frames' alpha doesn't keep its value.)
	local function Stand(name, alpha)
		local f = { alpha = alpha, shown = true }
		function f:SetAlpha(a) self.alpha = a end
		function f:GetAlpha() return self.alpha end
		function f:Hide() self.shown = false end
		function f:IsShown() return self.shown end
		_G[name] = f
		return f
	end
	local bar, win = Stand("PlayerCastingBarFrame", 1), Stand("ProfessionsFrame", 0.8)
	local function CraftWith(camera, edge, list) -- (list: the hider's list, nil = the starting one)
		db.craftVisionCamera, db.craftVisionEdge = camera, edge
		db.hiderSets = list and { craft = list } or nil
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
		Step(0.5)
	end
	local function End()
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(3)
	end
	CraftWith(false, false, {})
	Check("the list empty: the bar and the window are left alone", bar.alpha == 1 and win.alpha == 0.8, bar.alpha .. " " .. win.alpha)
	Check("edge off: no edge", not (ns.CraftEdgeState and ns.CraftEdgeState().shown))
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	CraftWith(false, true, {})
	Check("edge on alone: the edge is up", not ns.CreateVignette or ns.CraftEdgeState().shown)
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	CraftWith(false, false)
	Check("the starting list, nothing else on: the bar and the window are hidden", bar.alpha == 0 and win.alpha == 0, bar.alpha .. " " .. win.alpha)
	Check("...and no edge with it", not (ns.CraftEdgeState and ns.CraftEdgeState().shown))
	Cast("UNIT_SPELLCAST_STOP", 3275)
	Step(3)
	CraftWith(true, true)
	Check("on: the bar and the window are hidden while it shows", bar.alpha == 0 and win.alpha == 0, bar.alpha .. " " .. win.alpha)
	Check("on: the edge is up", not ns.CreateVignette or ns.CraftEdgeState().shown)
	bar:SetAlpha(1) -- (the game sets it back to full as a cast starts)
	Step(0.2)
	Check("...and the bar again the next frame", bar.alpha == 0, tostring(bar.alpha))
	End()
	Check("on: the bar is back, the window at the alpha it had", not State().running and bar.alpha == 1 and win.alpha == 0.8, bar.alpha .. " " .. win.alpha)
	Check("on: the edge is held a moment after the craft, for the next one", not ns.CreateVignette or ns.CraftEdgeState().shown)
	Step(4)
	Check("on: ...and gone a few seconds after the last craft", not ns.CraftEdgeState().shown)
	-- crafts in a row: the edge stays up between them (it does not fade out and in again; the user, 2026-12-24)
	if ns.CreateVignette then
		CraftWith(true, true)
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
		Step(2.5)
		local first = ns.CraftEdgeState().alpha
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(1)
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
		local low, always = 1, true
		for _ = 1, 25 do
			Step(0.1)
			local e = ns.CraftEdgeState()
			if not e.shown then always = false end
			low = math.min(low, e.alpha)
		end
		Check("crafts in a row: the edge is up all through, never shown again from nothing", always and first > 0.3 and low > first * 0.9,
			("first %.2f, lowest while the next began %.2f"):format(first, low))
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(6)
		Check("crafts in a row: ...and gone after the last", not ns.CraftEdgeState().shown)
	end
	-- crafts in a row: the second one's start must not keep the hidden 0 as the alpha to return to
	CraftWith(true, true)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Cast("UNIT_SPELLCAST_START", 3275)
	Step(0.5)
	End()
	Check("crafts in a row: the window is back at its own alpha", win.alpha == 0.8, tostring(win.alpha))
	win.shown = false
	CraftWith(true, true)
	Check("on: a closed window is left alone (not shown)", win.alpha == 0.8, tostring(win.alpha))
	End()
	win.shown = true
	-- a frame the player added hides with them, and is put back
	local other = Stand("CinematicOtherFrame", 0.6)
	CraftWith(true, true, { "castbar", "CinematicOtherFrame" })
	Check("a frame added to the list is hidden too, the window (not on it) is left", other.alpha == 0 and win.alpha == 0.8 and bar.alpha == 0,
		other.alpha .. " " .. win.alpha .. " " .. bar.alpha)
	End()
	Check("...and comes back at its own alpha", other.alpha == 0.6 and bar.alpha == 1, other.alpha .. " " .. bar.alpha)
	db.hiderSets = nil
	db.craftVisionCamera, db.craftVisionEdge = false, false

	-- the screen edge demo (dev): each profession's loop plays and ends by itself
	if ns.CreateVignette then
		for _, v in ipairs({ "tailoring", "alchemy", "enchanting", "cooking", "blacksmithing", "engineering", "leatherworking", "inscription", "jewelcrafting", "firstaid" }) do
			local ok, err = true, nil
			if ns.CraftVisionHas(v) then ok, err = pcall(ns.CraftEdgeDemo, v) end -- (this client has no such profession: skipped)
			Check("edge " .. v .. ": starts", ok, tostring(err))
			Step(2)
			if ns.CraftVisionHas(v) then Check("edge " .. v .. ": still up two seconds in (the look starting must not end it)", ns.CraftEdgeState().shown) end
			Step(5)
			Check("edge " .. v .. ": ends by itself", not ns.CraftEdgeState().shown)
		end
		local ok = pcall(ns.CraftEdgeDemo, "all")
		Check("edge All: starts", ok)
		for _ = 1, 9 do Step(5.2) end
		Check("edge All: each one, then ends by itself", not ns.CraftEdgeState().shown)
	else
		Check("edge demo: needs Tint.lua's vignette (not loaded here)", true)
	end

	-- a cancel
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 9001)
	Check("Blacksmithing's look", State().look == "blacksmithing", State().look)
	Cast("UNIT_SPELLCAST_START", 9001)
	Step(1)
	Cast("UNIT_SPELLCAST_INTERRUPTED", 9001)
	Check("an interrupt ends it badly", State().ended and State().ok == false, tostring(State().ok))
	Step(1.2)
	Check("a cancel is gone fast", not State().running)

	-- no end event comes
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 9002)
	Step(3 + 4 + 0.5)
	Check("stopped anyway with no end event", State().ended or not State().running)
	Step(2)
	Check("...and gone", not State().running)

	-- the look by profession, and every look at every moment
	local want = { [3275] = "alchemy", [9000] = "cooking", [9001] = "blacksmithing", [9002] = "enchanting",
		[9003] = "jewelcrafting", [9004] = "engineering", [9005] = "inscription", [9006] = "tailoring",
		[9007] = "leatherworking", [9008] = "alchemy", [9009] = "firstaid" }
	local worst = 0
	for id, look in pairs(want) do
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", id)
		if not ns.CraftVisionHas(look) then -- (this client has no such profession)
			Check("recipe " .. id .. " (" .. look .. "): not on " .. client .. ", starts nothing", not State().running)
		else
			Check("recipe " .. id .. " -> " .. look, State().look == look, State().look)
			for _ = 1, 60 do
				Step(0.1)
				worst = math.max(worst, State().drawn)
			end
			Cast("UNIT_SPELLCAST_SUCCEEDED", id)
			for _ = 1, 15 do
				Step(0.1)
				worst = math.max(worst, State().drawn)
			end
			ns.CraftVisionStop()
		end
	end
	-- a profession's tick off: that one starts nothing, the others still do
		db.craftVisionShow_cooking = false
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 9000)
		Check("Cooking's tick off: starts nothing", not State().running)
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Check("...Alchemy still does", State().running and State().look == "alchemy")
		ns.CraftVisionStop()
		db.craftVisionShow_cooking = true
		Check("every look has a tick, on to start with",
			ns.DEFAULTS.craftVisionShow_firstaid == true and ns.DEFAULTS.craftVisionShow_alchemy == true)
		local have, wantHave = 0, client == "retail" and 9 or 8
		for _, look in ipairs(ns.CRAFT_VISION_LOOKS) do if ns.CraftVisionHas(look) then have = have + 1 end end
		Check("this client has " .. wantHave .. " of them", have == wantHave, have)
		Check("the most textures at once stays in the pool", worst > 0 and worst <= 64, tostring(worst))
	Check("the pool made no more than it needs", State().pool <= 64, tostring(State().pool))

	-- the demo, good and cancelled
	for _, look in ipairs(ns.CRAFT_VISION_LOOKS) do
		Check("demo " .. look, ns.CraftVisionDemo(look, 3, true) and State().look == look)
		Step(6.5)
		local gone = not State().running
		ns.CraftVisionStop()
		ns.CraftVisionDemo(look, 3, false)
		Step(3.2)
		Check("demo " .. look .. " ends (good and cancelled)", gone and not State().running)
	end
	-- the three looks reworked 2026-12-23 (Tools/craft-vision-three-looks-mock.html): each stays in the pool at every
	-- moment, with the finish; the leatherworking seam grows stitch by stitch; cooking is the lightest of the three
	local function PeakOf(look, len, at, q)
		ns.CraftVisionDemo(look, len, true, nil, q)
		local peak, atT = 0, 0
		for i = 1, math.floor((len + 4) / 0.1) do
			Step(0.1)
			peak = math.max(peak, State().drawn)
			if math.abs(i * 0.1 - (at or 0)) < 0.05 then atT = State().drawn end
		end
		ns.CraftVisionStop()
		return peak, atT
	end
	local peakL, earlyL = PeakOf("leatherworking", 4, 0.4)
	local _, lateL = PeakOf("leatherworking", 4, 2.6)
	Check("leatherworking stays in the pool", peakL > 0 and peakL <= 64, peakL)
	-- (2026-12-23, the user picked the workshop: nothing is sewn any more, so the look is the same early and late. Then the hammer:
	-- dust on every beat, embers blown out by it and sparks: 40 pieces or fewer, was 24)
	Check("...and it is light and steady (the hammer, 40 pieces or fewer early and late, with the quality extras)", earlyL > 0 and earlyL <= 40 and lateL > 0 and lateL <= 40, earlyL .. " -> " .. lateL)
	local peakJ, midJ = PeakOf("jewelcrafting", 4, 1.5)
	Check("jewelcrafting stays in the pool and draws its glints while it crafts (1 to 40 pieces)", peakJ <= 64 and midJ > 0 and midJ <= 40, peakJ .. ", " .. midJ)
	local _, sealI = PeakOf("inscription", 3, 2.2)
	local _, arcI = PeakOf("inscription", 3, 1.2)
	Check("inscription draws its arc, and 2.2 s into a 3 s craft the seal (pool)", arcI > 0 and sealI > 0 and sealI <= 64, arcI .. " -> " .. sealI)
	local peakC, midC = PeakOf("cooking", 4, 1.5, 1)
	Check("cooking stays in the pool", peakC > 0 and peakC <= 64, peakC)
	Check("...and the heat is light while it cooks (13 pieces or fewer)", midC > 0 and midC <= 13, midC)
	local peakA = PeakOf("alchemy", 4)
	Check("alchemy stays in the pool", peakA > 0 and peakA <= 64, peakA)
	-- the base look by the item's quality (Tools/craft-vision-quality-base-mock.html, D): none at common, more as it rises,
	-- and every look stays in the pool at legendary, with its finish
	local function MidOf(look, q)
		ns.CraftVisionDemo(look, 4, true, nil, q)
		Step(2)
		local n = State().drawn
		ns.CraftVisionStop()
		return n
	end
	for _, look in ipairs({ "alchemy", "cooking" }) do
		local c1, c3, c5 = MidOf(look, 1), MidOf(look, 3), MidOf(look, 5)
		Check(look .. ": common draws nothing extra, rare and legendary draw more", c1 < c3 and c3 < c5, c1 .. " < " .. c3 .. " < " .. c5)
	end
	for _, look in ipairs(ns.CRAFT_VISION_LOOKS) do
		if ns.CraftVisionHas(look) then
			local pk = PeakOf(look, 4, 0, 5)
			Check(look .. " at legendary stays in the pool", pk > 0 and pk <= 64, pk)
		end
	end
	-- a demo stopped and another started: the first one's timer must not end the second
	ns.CraftVisionDemo("alchemy", 3.5, true)
	Step(2)
	ns.CraftVisionStop()
	ns.CraftVisionDemo("alchemy", 3.5, true, nil, 5)
	Step(2)
	Check("an earlier demo's timer does not end the next demo", State().running and not State().ended, tostring(State().ended))
	ns.CraftVisionStop()
	-- the finish ring has no switch (the user, 2026-12-24: it is always on): a good ending draws the three pieces of it more
	-- than a cancelled one
	Check("the finish ring has no setting", ns.DEFAULTS.craftVisionFinish_alchemy == nil)
	local function DrawnAtEnd(good)
		ns.CraftVisionDemo("alchemy", 3, good)
		Step(3.5) -- (0.5 s after its end)
		local n = State().drawn
		ns.CraftVisionStop()
		return n
	end
	local withRing, without = DrawnAtEnd(true), DrawnAtEnd(false)
	Check("a good ending always draws the flare, ring and flourish", withRing - without >= 3, withRing .. " vs " .. without)
	-- the item that was made: its icon and quality from the crafted-result event, for the finish
	Check("each craft differs, on to start with", ns.DEFAULTS.craftVisionVary == true)
	_G.C_Item = { GetItemIconByID = function(id) return id == 7 and 134400 or nil end, GetItemQualityByID = function() return 4 end }
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Cast("UNIT_SPELLCAST_START", 3275)
	wow.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 7, quantity = 1 })
	Check("the crafted item is read (icon, quality)", State().item and State().item.icon == 134400 and State().item.quality == 4)
	Check("the recipe's quality is not known without the game's recipe call", State().q == nil)
	wow.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 8, quantity = 1 })
	Check("a second result changes nothing", State().item.icon == 134400)
	Step(3.5)
	Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
	Step(0.8)
	Check("the item shows in the finish", State().iconShown == true)
	ns.CraftVisionStop()
	-- the quality of what the recipe makes, read at the start
	_G.C_TradeSkillUI.GetRecipeOutputItemData = function() return { itemID = 7 } end
	wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
	Check("the recipe's output quality is read at the start", State().q == 4, tostring(State().q))
	ns.CraftVisionStop()
	_G.C_TradeSkillUI.GetRecipeOutputItemData = nil
	-- each quality adds to the one before: more pieces at the same moment, a longer finish, all within the pool
	local qual, drawnAt, endsBy = 4, {}, {}
	_G.C_Item.GetItemQualityByID = function() return qual end
	for q = 1, 5 do
		qual = q
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
		wow.Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 7, quantity = 1 })
		Step(3.5)
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(0.6)
		drawnAt[q] = State().drawn
		local t = 0.6
		while State().running and t < 6 do Step(0.1) t = t + 0.1 end
		endsBy[q] = t
		ns.CraftVisionStop()
	end
	for q = 2, 5 do
		Check("quality " .. q .. " draws more than " .. (q - 1) .. " at 0.6 s", drawnAt[q] > drawnAt[q - 1], drawnAt[q - 1] .. " -> " .. drawnAt[q])
		Check("quality " .. q .. " lasts longer than " .. (q - 1), endsBy[q] > endsBy[q - 1], endsBy[q - 1] .. " -> " .. endsBy[q])
	end
	Check("legendary stays in the pool", drawnAt[5] <= 64, tostring(drawnAt[5]))
	_G.C_Item.GetItemQualityByID = function() return 4 end
	Step(3)
	Check("...and is gone after", not State().running and State().iconShown == false)
	-- a craft that varies: seeds differ from craft to craft, off makes them all the same
	local seeds = {}
	for i = 1, 4 do
		ns.CraftVisionDemo("alchemy", 3, true)
		seeds[i] = State().seed
		ns.CraftVisionStop()
	end
	Check("each craft has its own seed", seeds[1] and seeds[1] ~= seeds[2] and seeds[2] ~= seeds[3], tostring(seeds[1]))
	ns.GetDB().craftVisionVary = false
	ns.CraftVisionDemo("alchemy", 3, true)
	Check("vary off: no seed", State().seed == nil)
	ns.CraftVisionStop()
	ns.GetDB().craftVisionVary = true
	-- a page's own demo, as the eye plays it
	ns.ShowMeAdd("craft_test", { seconds = 5.2, fade = true, start = function() end, stop = function() end })
	Check("a page's demo is added to ShowMe", ns.ShowMeAvailable("craft_test"))
	ns.DemoNames.craft_test = { "Test", "Line" }
	Check("...and named in the notice", select(1, ns.DemoInfo("craft_test")) == "Test")
	Check("a made-up look is refused", ns.CraftVisionDemo("nope") == false)
	Check("ten looks", #ns.CRAFT_VISION_LOOKS == 10, #ns.CRAFT_VISION_LOOKS)
	local order = ns.CRAFT_VISION_LOOKS
	Check("cooking and first aid are last", order[9] == "cooking" and order[10] == "firstaid", order[9] .. ", " .. order[10])
	-- strength is one for all; each profession's own height
	ns.GetDB().craftVisionStrength, ns.GetDB().craftVisionNudge_alchemy = 0.5, 0.1
	ns.CraftVisionDemo("alchemy", 3, true)
	Check("alchemy reads the one strength and its own height", State().str == 0.5 and State().nud == 0.1,
		tostring(State().str) .. " " .. tostring(State().nud))
	ns.CraftVisionStop()
	ns.CraftVisionDemo("cooking", 3, true)
	Check("cooking: the same strength, its own height (untouched)", State().str == 0.5 and State().nud == 0, tostring(State().str) .. " " .. tostring(State().nud))
	ns.CraftVisionStop()
	ns.GetDB().craftVisionStrength, ns.GetDB().craftVisionNudge_alchemy = 0.8, nil
	-- the filter: a single item skipped starts nothing; the rest still start (no kinds of item any more, 2026-12-24)
	local made, class, sub = 7, 0, 1 -- (a potion)
	_G.C_TradeSkillUI.GetRecipeOutputItemData = function() return made and { itemID = made } or {} end
	_G.C_Item.GetItemInfoInstant = function(id) return id, "x", "y", "", 1, class, sub end
	local function Starts(spell)
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", spell)
		local on = State().running
		ns.CraftVisionStop()
		return on
	end
	ns.GetDB().craftVision = true
	Check("no filter: a potion starts", Starts(3275))
	ns.GetDB().craftVisionFilter = { alchemy = { items = { [7] = "Test" } } }
	Check("that item skipped: it starts nothing", not Starts(3275))
	made = 8
	Check("...another item still starts", Starts(3275))
	Check("the last item crafted is remembered", ns.CraftVisionLastItem("alchemy") == 8)
	made = nil
	ns.GetDB().craftVisionFilter = { alchemy = { items = { [7] = "Test" } } }
	Check("...and a recipe with no item still starts", Starts(3275))
	ns.GetDB().craftVisionFilter = nil
	_G.C_TradeSkillUI.GetRecipeOutputItemData = nil
	-- the professions learned
	_G.GetProfessions, _G.GetProfessionInfo = nil, nil
	_G.GetNumSkillLines, _G.GetSkillLineInfo = nil, nil
	local none = ns.CraftVisionLearned() -- (the harness answers any global: an empty set, not nil)
	Check("nothing learned reads as an empty set", type(none) == "table" and next(none) == nil)
	_G.GetProfessions = function() return 1, nil, nil, nil, 3 end
	_G.GetProfessionInfo = function(i) return "x", 1, 0, 0, 0, 0, i == 1 and 171 or 185 end
	local set = ns.CraftVisionLearned()
	Check("the learned ones are read (alchemy, cooking)", set and set.alchemy and set.cooking and not set.tailoring)
	-- (Mining's Smelting plays Blacksmithing's look: a miner has learned Mining, not Blacksmithing. The user, 2026-12-26)
	local LINES = { 186, 393, 185 }
	_G.GetProfessions = function() return 1, 2, nil, nil, 3 end
	_G.GetProfessionInfo = function(i) return i == 1 and "Bergbau" or "x", 1, 0, 0, 0, 0, LINES[i] end
	set = ns.CraftVisionLearned()
	Check("a miner: Mining by the game's name, no Blacksmithing", set and set.mining == "Bergbau" and not set.blacksmithing and set.cooking)
	local spellTrade = _G.C_TradeSkillUI
	_G.C_TradeSkillUI = { GetProfessionInfoByRecipeID = function() return { parentProfessionID = 186 } end }
	Check("...and Smelting still plays the hammer look", ns.CraftVisionLookOfSpell(2657) == "blacksmithing")
	_G.C_TradeSkillUI = spellTrade
	-- (The page's row: craftminingrow.lua.)
	_G.GetProfessions, _G.GetProfessionInfo = nil, nil
	-- (B153: Classic's skill lines come in the game's language: matched by the profession's spell name too)
	local lines, spellWas = { "Berufe", "Kochkunst", "Tailoring" }, _G.C_Spell
	_G.GetNumSkillLines = function() return #lines end
	_G.GetSkillLineInfo = function(i) return lines[i], i == 1 end
	_G.C_Spell = { GetSpellName = function(id) return id == 2550 and "Kochkunst" or nil end }
	set = ns.CraftVisionLearned()
	Check("a skill line in the game's language is read, and an English one", set and set.cooking and set.tailoring and not set.alchemy)
	lines = { "Berufe", "Bergbau" }
	_G.C_Spell = { GetSpellName = function(id) return id == 2575 and "Bergbau" or nil end }
	set = ns.CraftVisionLearned()
	Check("a miner's skill line: Mining, no Blacksmithing", set and set.mining == "Bergbau" and not set.blacksmithing)
	_G.GetNumSkillLines, _G.GetSkillLineInfo, _G.C_Spell = nil, nil, spellWas

	-- the camera swings round to the front (Focused Crafting): a camera script of ours, played by hand
	db.craftVisionStrength, db.craftVisionNudge_alchemy = 0.8, 0 -- (the tests above changed them)
	Check("camera scripts are there", ns.NewCameraScriptStep ~= nil and ns.CleanCameraScript ~= nil)
	db.craftVisionCamera = true
	local played, playing, ended, zoom, mounted = {}, nil, 0, 8, false
	ns.SceneScriptPlaying = function() return false end
	ns.PlayingCameraScript = function() return playing end
	ns.PlayCameraScript = function(script) played[#played + 1] = script playing = script return true end
	ns.EndCameraScript = function() ended = ended + 1 playing = nil end
	local steps, hooked = {}, {}
	ns.CameraScriptPlaySteps = function(_, list) steps[#steps + 1] = { steps = list } return playing ~= nil end
	_G.JumpOrAscendStart = function() end
	local realHook = _G.hooksecurefunc
	_G.hooksecurefunc = function(name, fn) hooked[name] = fn end
	_G.GetCameraZoom = function() return zoom end
	_G.IsMounted = function() return mounted end
	_G.UnitOnTaxi = function() return false end
	local function Craft()
		wow.Fire("TRADE_SKILL_CRAFT_BEGIN", 3275)
		Cast("UNIT_SPELLCAST_START", 3275)
	end
	local function EndCraft()
		Cast("UNIT_SPELLCAST_SUCCEEDED", 3275)
		Step(4)
	end
	Craft()
	Step(1)
	local script = played[1]
	Check("front: a craft plays the camera script", #played == 1 and script and script.id == "craftfront", tostring(#played))
	local together = script and script.steps[1]
	local kinds = {}
	for _, step in ipairs(together and together.steps or {}) do kinds[step.k] = step end
	Check("front: it turns 180, lowers and zooms in together", kinds.rotate and kinds.rotate.deg == 180 and kinds.tilt
		and kinds.zoom and kinds.zoom.to == 4.2)
	Check("front: it ends by putting everything back", script and script.ending[1] and script.ending[1].k == "putback")
	Check("front: not put back while the craft shows", ended == 0, tostring(ended))
	Check("front: it draws with the camera round", State().drawn > 0 and State().drawn <= 64, tostring(State().drawn))
	EndCraft()
	-- (Held: the craft ends and the camera stays in front, the sway stopped, until you move or jump. The user, 2026-12-24.)
	Check("front: the craft ends, the camera stays (not put back)", ended == 0 and not State().running and State().held == true, tostring(ended))
	Check("front: it holds with a wait in place of the sway", #steps == 1 and steps[1].steps[1].steps[1].k == "wait", tostring(#steps))
	-- a craft after it: the sway carries on, no new swing, the hands still drawn for the camera in front
	played, ended, steps = {}, 0, {}
	Craft()
	Step(1)
	Check("front: the next craft plays no new script, the sway goes on", #played == 0 and #steps == 1 and steps[1].steps[1].steps[1].k == "sway" and State().held == false,
		#played .. "/" .. #steps)
	Check("front: and the hands are drawn for the camera in front", State().front == 1, tostring(State().front))
	EndCraft()
	Check("front: held again after it", ended == 0 and State().held == true, tostring(ended))
	-- a jump puts it back (moving does too: the script's own Walk rule, played by the camera scripts)
	Check("front: the jump is hooked", hooked.JumpOrAscendStart ~= nil)
	if hooked.JumpOrAscendStart then hooked.JumpOrAscendStart() end
	Check("front: a jump puts it back once", ended == 1 and State().held == false, tostring(ended))
	-- moving on its own: the script is gone, the next craft swings in as the first did
	played, ended, steps = {}, 0, {}
	Craft() Step(2) EndCraft()
	Check("front: held again (a fresh swing)", #played == 1 and State().held == true, #played .. "")
	playing = nil -- (walked off: the script's Walk rule put it back)
	steps = {}
	Craft() Step(2)
	Check("front: after walking off the next craft swings in again", #played == 2 and #steps == 0, #played .. "/" .. #steps)
	EndCraft()
	-- a cancelled craft holds it as a finished one does, even cancelled before the swing is done (the user, 2026-12-24:
	-- only moving or jumping puts it back)
	local function Cancel() Cast("UNIT_SPELLCAST_INTERRUPTED", 3275) end
	for _, at in ipairs({ 0.2, 2 }) do
		played, ended, steps, playing = {}, 0, {}, nil
		Craft() Step(at) Cancel() Step(4)
		Check(("front: a craft cancelled after %.1f s: the camera stays, the sway stopped"):format(at), ended == 0 and State().held == true
			and #steps == 1 and steps[1].steps[1].steps[1].k == "wait", ended .. "/" .. #steps)
		hooked.JumpOrAscendStart()
		Check("front: ...and a jump puts it back", ended == 1 and State().held == false, tostring(ended))
	end
	-- cancelled mid swing, the next craft right away: the first swing goes on, nothing starts over or holds
	played, ended, steps, playing = {}, 0, {}, nil
	Craft() Step(0.1) Cancel() Step(1)
	Check("front: held while it still swings", State().held == true and #steps == 0, #steps)
	Craft() Step(2)
	Check("front: the next craft lets the swing go on", ended == 0 and #played == 1 and #steps == 0 and State().held == false,
		#played .. "/" .. #steps)
	EndCraft()
	-- Focused Crafting turned off while held: back
	played, ended, steps, playing = {}, 0, {}, nil
	Craft() Step(2) EndCraft()
	Check("front: held before the switch", State().held == true)
	ns.CraftVisionStop()
	Check("front: stopped from outside (a demo, the page off): put back", ended == 1 and State().held == false, tostring(ended))
	-- (B146: the page's switch, a profile or an import turns it off while held: back within the second, no craft needed)
	played, ended, steps, playing = {}, 0, {}, nil
	Craft() Step(2) EndCraft()
	Check("front: held before the page goes off", State().held == true)
	db.craftVision = false
	Step(1.2)
	Check("front: the page turned off puts it back", ended == 1 and State().held == false, tostring(ended))
	db.craftVision = true
	Step(1.2)
	-- Stay until you move off: the camera goes back as the craft ends, as it did before the hold
	db.craftVisionStay = false
	played, ended, steps, playing = {}, 0, {}, nil
	Craft() Step(2) EndCraft()
	Check("stay off: the craft ends and the camera is put back, not held", ended == 1 and State().held == false and #steps == 0, ended .. "/" .. #steps)
	db.craftVisionStay = true
	_G.hooksecurefunc = realHook
	-- when it does not play
	played, ended = {}, 0
	db.craftVisionCamera = false
	Craft() Step(0.5) EndCraft()
	Check("front off: no camera script", #played == 0)
	db.craftVisionCamera = true
	playing = { id = "mine" }
	Craft() Step(0.5) EndCraft()
	Check("another camera playing: left alone", #played == 0 and ended == 0, #played .. "/" .. ended)
	playing = nil
	mounted = true
	Craft() Step(0.5) EndCraft()
	Check("mounted: no swing", #played == 0)
	mounted = false
	zoom = 0.5
	Craft() Step(0.5) EndCraft()
	Check("first person: no swing", #played == 0)
	zoom = 3
	Craft()
	Step(0.5)
	local near = played[1] and played[1].steps[1].steps
	local hasZoom = false
	for _, step in ipairs(near or {}) do if step.k == "zoom" then hasZoom = true end end
	Check("already closer than 4.5 yd: it turns without zooming out", played[1] and not hasZoom)
	EndCraft()
	zoom = 8
	-- the demo (the page's Test) never touches the camera
	played = {}
	ns.CraftVisionDemo("alchemy", 3, true)
	Step(1)
	Check("the demo plays no camera script", #played == 0)
	ns.CraftVisionStop()
	-- the Follow HUD's row: round where you stand over your shoulder (ns.ShoulderCraftSpot), behind you only
	local follows, spotX, spotY = false, -90, 30
	db.craftVisionCamera = false -- (no swing: the camera is behind you)
	ns.ShoulderCraftFollows = function() return follows end
	ns.ShoulderCraftSpot = function() return spotX, spotY end
	Craft() Step(0.5)
	local baseX, baseY = State().hx, State().hy
	EndCraft()
	follows = true
	Craft() Step(0.5)
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	local cw, ch = ns.CoverSize()
	Check("shoulder: the row on moves the hands by the spot, in the cover's units",
		State().hx and math.abs(State().hx - (baseX + spotX * cw / sw)) < 0.01 and math.abs(State().hy - (baseY + spotY * ch / sh)) < 0.01,
		("%s,%s base %s,%s cover %sx%s ui %sx%s"):format(tostring(State().hx), tostring(State().hy), tostring(baseX), tostring(baseY), cw, ch, sw, sh))
	EndCraft()
	follows = false
	Craft() Step(0.5)
	Check("shoulder: the row off leaves them where they were", State().hx == baseX and State().hy == baseY)
	EndCraft()
	-- (in front, the swing's camera: the game's offset is the camera's sideways, so you stand on the same side: the shift stays)
	db.craftVisionCamera, follows, played, playing = true, true, {}, nil
	Craft() Step(3)
	Check("shoulder: with the camera in front the row still moves the hands by the spot",
		State().hx and math.abs(State().hx - (baseX + spotX * cw / sw)) < 0.01, tostring(State().hx) .. " base " .. tostring(baseX))
	EndCraft()
	db.craftVisionCamera, follows = false, false
	Craft() Step(3)
	Check("shoulder: in front, the row off leaves them", State().hx == baseX)
	EndCraft()
	ns.ShoulderCraftFollows, ns.ShoulderCraftSpot = nil, nil
	Check("shoulder: the Follow HUD's row is offered with Craft Vision loaded", ns.CraftVisionFollowsShoulder == true)
	-- recording: every craft plays the next look at the next quality, named on the screen
	db.craftVisionCamera = false
	local n = ns.CraftVisionRecord(true)
	Check("record: one step for each profession, the retail-only two too, on every client", n == 10 and ns.CraftVisionRecordState().on and ns.CraftVisionRecordState().waiting, n)
	Craft() Step(0.5)
	Check("record: the first craft plays the first look at Epic, its title card up",
		State().look == ns.CRAFT_VISION_LOOKS[1] and State().q == 4 and State().item and State().item.quality == 4
		and ns.CraftVisionRecordState().card == "Alchemy",
		tostring(State().look) .. " " .. tostring(ns.CraftVisionRecordState().card))
	Cast("UNIT_SPELLCAST_STOP", 3275) -- (a cancel: the step repeats)
	Step(3)
	Craft() Step(0.5)
	Check("record: a cancelled craft repeats its step", State().q == 4 and ns.CraftVisionRecordState().at == 1,
		tostring(State().q) .. "/" .. tostring(ns.CraftVisionRecordState().at))
	EndCraft()
	Craft() Step(0.5)
	Check("record: a finished craft moves to the next look", State().look == ns.CRAFT_VISION_LOOKS[2] and ns.CraftVisionRecordState().at == 2, tostring(State().look))
	Check("record: Blacksmithing's beat has the skill-up and its caption", State().up == 1 and ns.CraftVisionRecordState().cap == "Skill up +1",
		tostring(State().up) .. " " .. tostring(ns.CraftVisionRecordState().cap))
	EndCraft()
	Check("record: the title card goes when the craft ends", ns.CraftVisionRecordState().card == nil)
	Craft() Step(0.1) EndCraft() -- (Enchanting, plain)
	Craft() Step(0.5)
	Check("record: a real craft carries its beat's extras and caption (x3 on Jewelcrafting)",
		State().look == "jewelcrafting" and ns.CraftVisionRecordState().cap == "x3" and State().n1 == 3,
		tostring(State().look) .. " " .. tostring(ns.CraftVisionRecordState().cap) .. " " .. tostring(State().n1))
	EndCraft()
	for _ = 1, n - 4 do Craft() Step(0.1) EndCraft() end
	Check("record: stops by itself after the last", not ns.CraftVisionRecordState().on, tostring(ns.CraftVisionRecordState().at))
	Craft() Step(0.5)
	Check("record: off, a real craft plays its own look", State().look == "alchemy", tostring(State().look))
	EndCraft()
	ns.CraftVisionRecord(true)
	ns.CraftVisionRecord(false)
	Craft() Step(0.5)
	Check("record: switched off, it plays its own look", State().look == "alchemy" and not ns.CraftVisionRecordState().on)
	EndCraft()

	-- The show (/cine debug crafts): every profession by itself, a title card on each, no crafting. The two retail-only
	-- looks play on any client; a skill-up, three of one item and three different items are spread over the list.
	ns.CraftVisionStop()
	Step(1)
	local NAMES = { firstaid = "First Aid" }
	local EXTRAS = { blacksmithing = "up", jewelcrafting = "x3", inscription = "items", tailoring = "up",
		leatherworking = "x3", cooking = "items", firstaid = "up" }
	local beatsN = ns.CraftVisionShow(true)
	Check("show: a beat for each of the ten professions, on every client", beatsN == #ns.CRAFT_VISION_LOOKS and beatsN == 10, beatsN)
	local seen, guard = {}, 0
	while ns.CraftVisionShowState().on and guard < 2000 do
		guard = guard + 1
		Step(0.1)
		local sh, st = ns.CraftVisionShowState(), State()
		if sh.at and st.running then
			local e = seen[sh.at]
			if not e then e = { look = st.look, alpha = 0 } seen[sh.at] = e end
			if sh.card then
				e.card = sh.card
				e.alpha = math.max(e.alpha, sh.alpha)
				if sh.cap and sh.cap ~= "" then e.cap = sh.cap end
			end
			e.up, e.cnt, e.icon2 = e.up or st.upShown, e.cnt or st.cntShown, e.icon2 or st.icon2Shown
		end
	end
	local inOrder, cards, extras = true, true, true
	for i, look in ipairs(ns.CRAFT_VISION_LOOKS) do
		local e = seen[i]
		local name = NAMES[look] or (look:gsub("^%l", string.upper))
		if not (e and e.look == look) then inOrder = false end
		if not (e and e.card == name and e.alpha > 0.95) then cards = false end
		local want = EXTRAS[look]
		if want == "up" and not (e and e.up and e.cap == "Skill up +1") then extras = false end
		if want == "x3" and not (e and e.cnt and e.cap == "x3") then extras = false end
		if want == "items" and not (e and e.icon2 and e.cap == "3 items") then extras = false end
		if not want and e and (e.up or e.cnt or e.icon2 or e.cap) then extras = false end
	end
	Check("show: every look in the page's order, Inscription and Jewelcrafting too", inOrder and #seen == 10, #seen)
	Check("show: a title card with the profession's name, fully in", cards)
	Check("show: the skill-up, the x3 and the three items each show with their caption, the others plain", extras)
	Check("show: it ends by itself, the card and the craft gone", not ns.CraftVisionShowState().on and not State().running
		and ns.CraftVisionShowState().card == nil, tostring(ns.CraftVisionShowState().card))
	ns.CraftVisionShow(true)
	Step(1)
	ns.CraftVisionShow(false)
	Check("show: stopped by hand, nothing left playing", not ns.CraftVisionShowState().on and not State().running
		and ns.CraftVisionShowState().card == nil)
end

RunClient("forever")
RunClient("retail")
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
