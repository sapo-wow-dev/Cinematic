-- /cine debug abasupport (dev copy only): ActionBar Auras' squares follow the
-- bars (Support/ActionBarAuras.lua; ledger Tools/tests/actionbarauras.md, notes
-- Tools/addon-kit/addons/ActionBarAuras.md). Its squares sit in two unnamed
-- holders with no parent, one slot per action button. Steps:
--   solo      ActionBar Auras alone for the run (a Reload click)
--   hidden    two squares lit by code, their bars hidden, then back: the
--             squares go and come back with them (shots)
--   together  every bar hidden at once: the holders fade with them, no
--             square switched
--   cine      CineMode on, as you have it set: no square without its button
--   follow    the same in a fight, over a target change
--   back      your addons back (a Reload click)
-- Proven in run 1, before the support (left out but with "full"): found, calm,
-- cost, fight, after: what the game lets our code do with the holders.
-- Yours: the two Reload clicks, a buff on you if you have none, one fight.
-- Into CinematicDB.abaSupportTestLog.
local addonName, ns = ...
local Kit = ns.TestKit
local ADDON = "ActionBarAuras"
local ROWS = { "mainbar", "bottomleft", "bottomright", "right1", "right2", "bar6", "bar7", "bar8" }

-- The holders, as the load before the addon's own start found them.
-- holders: { frame, unit, keys = { button names }, set = its own SetAuraSlotEnabled, calls, on }
local S = { holders = {}, off = {}, lit = false, targets = 0 }

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end
local function Ms() return debugprofilestop and debugprofilestop() or 0 end
local function Loaded()
	local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return IsLoaded(ADDON)
end

-- Holders with no parent that have the slot calls. (By their calls: what
-- GetObjectType says of one isn't known, step 2 logs it.)
local function Find()
	local found, walked, started = {}, 0, Ms()
	local frame = EnumerateFrames()
	while frame do
		walked = walked + 1
		if not (frame.IsForbidden and frame:IsForbidden()) and type(frame.AddAuraSlot) == "function"
			and type(frame.SetAuraSlotEnabled) == "function" and frame:GetParent() == nil then
			found[#found + 1] = frame
		end
		frame = EnumerateFrames(frame)
	end
	return found, walked, Ms() - started
end

-- Each holder watched: the slots made (their keys are the buttons' names),
-- and its SetAuraSlotEnabled replaced by ours, as the support would: what the
-- addon asks for is counted and goes through, but a key in S.off stays off.
local function Tap()
	local found, walked, ms = Find()
	S.walked, S.ms, S.tapped = walked, ms, true
	for _, frame in ipairs(found) do
		local holder = { frame = frame, keys = {}, calls = 0, on = 0, forced = 0 }
		holder.unit = frame.GetUnit and frame:GetUnit()
		holder.set = frame.SetAuraSlotEnabled
		hooksecurefunc(frame, "AddAuraSlot", function(_, key) holder.keys[#holder.keys + 1] = key end)
		frame.SetAuraSlotEnabled = function(self, key, on)
			holder.calls = holder.calls + 1
			if on then holder.on = holder.on + 1 end
			if on and S.off[key] then
				holder.forced = holder.forced + 1
				on = false
			end
			return holder.set(self, key, on)
		end
		S.holders[#S.holders + 1] = holder
	end
end

-- (Only in this test's run: the flag is set at step 1. Our saved variables
-- come with our own ADDON_LOADED: after ActionBar Auras' files, before the
-- PLAYER_LOGIN where it makes its slots.)
do
	local load = CreateFrame("Frame")
	load:RegisterEvent("ADDON_LOADED")
	load:SetScript("OnEvent", function(self, _, name)
		if name ~= addonName then return end
		self:UnregisterAllEvents()
		if not (CinematicDB and CinematicDB.abaSupportTap) then return end
		S.loadedFirst = Loaded() and true or false
		if S.loadedFirst then Tap() end
	end)
	-- (A target change has the addon put its own filters back on every slot,
	-- the next frame. The fight step asks for them lit again at once, before
	-- the fight: lighting them in it may be refused.)
	local target = CreateFrame("Frame")
	target:RegisterEvent("PLAYER_TARGET_CHANGED")
	target:SetScript("OnEvent", function()
		S.lit = false
		S.targets = S.targets + 1
		if S.relight then C_Timer.After(0.2, function()
			if S.relight and not InCombatLockdown() then S.relitBefore = S.relight() end
		end) end
	end)
end

local function Player()
	for _, holder in ipairs(S.holders) do
		if holder.unit == "player" then return holder end
	end
end

-- The row of the bar a button is on, with the bar's frame.
local function RowOf(button)
	for _, key in ipairs(ROWS) do
		for _, item in ipairs(ns.COMBAT_SHOW) do
			if item.key == key then
				for _, name in ipairs(item.frames or {}) do
					local bar, parent, depth = _G[name], button:GetParent(), 0
					while bar and parent and depth < 8 do
						if parent == bar then return key, bar end
						parent, depth = parent:GetParent(), depth + 1
					end
				end
			end
		end
	end
end

-- The slots weren't seen as they were made: the game's own button names asked
-- one by one, so the rest of the run still has something to ask.
local BUTTONS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
	"MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
local function AskKeys(holder)
	for _, prefix in ipairs(BUTTONS) do
		for i = 1, 12 do
			local ok, on = pcall(holder.frame.IsAuraSlotEnabled, holder.frame, prefix .. i)
			if ok and on ~= nil then holder.keys[#holder.keys + 1] = prefix .. i end
		end
	end
	holder.asked = true
end

-- Two buttons on the screen: on two bars when two are up, else on one.
local function Pick()
	local holder = Player()
	if not holder then return end
	if #holder.keys == 0 then AskKeys(holder) end
	local first, second, sameBar
	for _, key in ipairs(holder.keys) do
		local button = _G[key]
		if type(button) == "table" and ns.Flag(button:IsVisible()) then
			local row, bar = RowOf(button)
			if row then
				local pick = { key = key, button = button, row = row, bar = bar }
				if not first then first = pick
				elseif row ~= first.row then second = second or pick
				else sameBar = sameBar or pick end
			end
		end
	end
	S.a, S.b = first, second or sameBar
	return S.a and S.b
end

-- (In a fight on Forever the call errors, rule forever.auras.fight-apis-error:
-- can't tell, so the run goes on with the buff seen before the fight.)
local function HasBuff()
	if InCombatLockdown() then return true end
	local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", 1, "HELPFUL")
	return ok and aura ~= nil
end

-- Both buttons' squares lit by any buff you have: filters only, no spell cast
-- and none of the addon's saved settings touched.
local function Light()
	local holder = Player()
	if not (holder and S.a and S.b) then return false, "no holder or no two buttons" end
	for _, pick in ipairs({ S.a, S.b }) do
		local ok, err = pcall(function()
			if pick.was == nil then pick.was = holder.frame:IsAuraSlotEnabled(pick.key) end
			holder.frame:SetAuraSlotFilterString(pick.key, "HELPFUL")
			holder.frame:SetAuraSlotCandidateFilters(pick.key, { isHelpful = true })
			holder.set(holder.frame, pick.key, true)
		end)
		if not ok then return false, tostring(err) end
	end
	S.lit = true
	return true
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "two of its squares lit, on two of your action buttons, by any buff on you",
	ready = function()
		if #S.holders == 0 then return false, "its holders weren't found at load (run step 1 first)" end
		if not (S.a and S.b) then return false, "no two of its buttons are on the screen" end
		if not S.lit then return false, "its squares aren't lit" end
		return HasBuff(), "you have no buff"
	end,
	make = function(r)
		if not (S.a and S.b) then Pick() end
		local ok, why = Light()
		if not ok then r:Log("lighting its squares: " .. tostring(why)) end
		r:Sleep(0.5)
	end,
	putBack = function()
		S.off = {}
		for _, holder in ipairs(S.holders) do
			pcall(holder.frame.SetAlpha, holder.frame, 1)
			for _, pick in ipairs({ S.a, S.b }) do
				if holder == Player() and pick.was ~= nil then pcall(holder.set, holder.frame, pick.key, pick.was) end
			end
		end
	end,
	guide = { "Put any buff on yourself: cast one, or use one from your bags" },
})

-- One call tried: whether it went, its error, and any blocked action it made.
local function Try(r, label, fn)
	local _, before = Kit.Counts()
	local ok, value = r:Probe(label, fn)
	local _, after = Kit.Counts()
	if after > before then r:Log(("%s: %d blocked action(s)"):format(label, after - before)) end
	return ok and after == before, value
end

local function Secrets(r)
	local should = C_Secrets and C_Secrets.ShouldAurasBeSecret
	r:Log(("in a fight %s, auras secret %s"):format(tostring(InCombatLockdown()),
		should and Kit.Shown(should()) or "no API"))
end

-- Where the two squares are, for reading the shots.
local function Places(r)
	local shown = UIParent:GetEffectiveScale()
	for name, pick in pairs({ A = S.a, B = S.b }) do
		local x, y = pick.button:GetCenter()
		local scale = pick.button:GetEffectiveScale()
		if x and not Secret(x) then
			r:Log(("square %s: %s on row %s, %.0f across and %.0f up of %.0fx%.0f"):format(name, pick.key, pick.row,
				x * scale / shown, y * scale / shown, UIParent:GetWidth(), UIParent:GetHeight()))
		end
	end
end

-- The holder's alpha set and read back, 0 and 0.5 and 1. Shots at 0 and 1.
local function HolderAlpha(r, label, shots)
	local frame = Player().frame
	local good = true
	for _, want in ipairs({ 0, 0.5, 1 }) do
		local ok = Try(r, ("%s holder SetAlpha(%s)"):format(label, want), function()
			frame:SetAlpha(want)
			return frame:GetAlpha()
		end)
		local read = ok and frame:GetAlpha()
		if not ok or Secret(read) or math.abs(read - want) > 0.02 then good = false end
		if shots and want ~= 0.5 then
			r:Shot(("%s holder at %s"):format(label, want), { before = 0.4 })
		end
	end
	r:Verdict(good, label .. ": the holder takes our alpha (0, 0.5, 1 read back)")
end

-- One square's own frame and glow: reachable? Facts only, put back at 1.
local function SquareReads(r, label)
	local frame = Player().frame
	local ok, square = Try(r, label .. " GetAuraSlotFrame", function() return frame:GetAuraSlotFrame(S.a.key) end)
	if not ok or type(square) ~= "table" then return r:Log(label .. ": no square to ask") end
	Try(r, label .. " square CanBeAccessedInContext", function() return square:CanBeAccessedInContext() end)
	Try(r, label .. " square IsShown", function() return square:IsShown() end)
	Try(r, label .. " square SetAlpha(0.5)", function() square:SetAlpha(0.5) return square:GetAlpha() end)
	Try(r, label .. " square SetAlpha(1)", function() square:SetAlpha(1) return square:GetAlpha() end)
	Try(r, label .. " glow CanBeAccessedInContext", function() return square.auraBorder:CanBeAccessedInContext() end)
	Try(r, label .. " glow SetAlpha(0.5)", function() square.auraBorder:SetAlpha(0.5) return square.auraBorder:GetAlpha() end)
	Try(r, label .. " glow SetAlpha(1)", function() square.auraBorder:SetAlpha(1) return square.auraBorder:GetAlpha() end)
end

-- Square B switched off (A stays), then on again. A shot of each.
local function SlotSwitch(r, label, shots)
	local holder, key = Player(), S.b.key
	local function Switch(on)
		return Try(r, ("%s SetAuraSlotEnabled(B, %s)"):format(label, tostring(on)), function()
			holder.set(holder.frame, key, on)
			return holder.frame:IsAuraSlotEnabled(key)
		end)
	end
	local ok, now = Switch(false)
	local off = ok and now == false
	if shots then r:Shot(label .. " B off, A on", { before = 0.4 }) end
	ok, now = Switch(true)
	r:Verdict(off and ok and now == true, label .. ": one square's slot switches off and on")
	if shots then r:Shot(label .. " both on again", { before = 0.4 }) end
end

local function Force(r, key, state)
	local force = ns.db.frameForce
	if not force then r:Log("no frameForce table") return false end
	r:Keep("force:" .. key, force[key])
	force[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
	return true
end

local function HideTwo(r, state)
	Force(r, S.a.row, state)
	if S.b.row ~= S.a.row then Force(r, S.b.row, state) end
end

-- The rule itself: no square the addon wants shown over a button that's out
-- of sight, and A and B on the screen while their buttons are. gone: A and B
-- must be out of sight (their bars hidden).
local function Match(r, label, gone)
	local floating, looked = {}, 0
	for _, holder in ipairs(S.holders) do
		local up = holder.frame:GetAlpha() >= 0.05
		for _, key in ipairs(holder.keys) do
			local button = _G[key]
			if up and holder.frame:IsAuraSlotEnabled(key) and type(button) == "table" then
				local alpha = button:GetEffectiveAlpha()
				looked = looked + 1
				if not Secret(alpha) and (alpha < 0.05 or not ns.Flag(button:IsVisible())) then
					floating[#floating + 1] = key
				end
			end
		end
	end
	r:Verdict(#floating == 0, ("%s: no square over a button out of sight (%d on%s)"):format(label, looked,
		#floating > 0 and (", floating: " .. table.concat(floating, ", ", 1, math.min(6, #floating))) or ""))
	for name, pick in pairs({ A = S.a, B = S.b }) do
		local holder = Player()
		local alpha = pick.button:GetEffectiveAlpha()
		local on = holder.frame:IsAuraSlotEnabled(pick.key) and holder.frame:GetAlpha() >= 0.05
		local seen = Secret(alpha) or alpha >= 0.05
		if gone and seen then
			r:Verdict(false, ("%s: button %s is still up (%s)"):format(label, name, Kit.Shown(alpha)))
		elseif S.lit then
			r:Verdict(on == seen, ("%s: square %s %s, its button %s"):format(label, name, on and "on" or "off",
				seen and "up" or "out of sight"))
		end
	end
end

-- How many slots are on in both holders.
local function SlotsOn()
	local n = 0
	for _, holder in ipairs(S.holders) do
		for _, key in ipairs(holder.keys) do
			if holder.frame:IsAuraSlotEnabled(key) then n = n + 1 end
		end
	end
	return n
end

-- (The holder still up with every row hidden: which buttons hold it.)
local function Others(r)
	local said = {}
	for _, key in ipairs(Player().keys) do
		local button = _G[key]
		if Player().frame:IsAuraSlotEnabled(key) and type(button) == "table" and not RowOf(button) and #said < 8 then
			local parent = button:GetParent()
			said[#said + 1] = key .. " in " .. tostring(parent and parent:GetName())
		end
	end
	r:Log("wanted squares on none of the eight bars: " .. (#said > 0 and table.concat(said, ", ") or "none"))
end

local function Ready(r)
	if not Loaded() then r:Skip("ActionBar Auras isn't loaded") return false end
	if not Player() then r:Fail("its holder of your buffs wasn't found: nothing to ask") return false end
	if not (S.a and S.b) and not Pick() then
		r:Fail("no two of its buttons are on the screen on a game action bar: nothing to light")
		return false
	end
	return r:AddonReady(ADDON)
end

ns.TestKit.Define({
	name = "abasupport",
	key = "abaSupportTest",
	title = "ActionBar Auras support",
	about = "its squares go and come back with their bars, in CineMode and in a fight too",
	needs = "Near a training dummy or an easy mob; two action bars up",
	gamepad = false,
	files = { "Support/ActionBarAuras.lua", "Dev/ActionBarAurasSupportTest.lua" },
	context = function()
		return ("ActionBar Auras loaded %s, holders found at load %d"):format(tostring(Loaded()), #S.holders)
	end,
	putBack = function(extra)
		CinematicDB.abaSupportTap = nil
		if extra.abaCine and ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
		S.relight = nil
		local n = 0
		for key, was in pairs(extra) do
			local row = type(key) == "string" and key:match("^force:(.+)$")
			if row and ns.db.frameForce then
				if was == "<nil>" then was = nil end
				ns.db.frameForce[row] = was
				if not was and ns.db.frameForceAt then ns.db.frameForceAt[row] = nil end
				n = n + 1
			end
		end
		if n > 0 then ns.RefreshFrameForce() end
		return n .. " bar row(s) put back"
	end,
	steps = {
		{ key = "solo", title = "ActionBar Auras alone", run = function(r)
			if not ns.SoloAddons then return r:Abort("no solo here") end
			if type(CinematicDB.soloAddons) == "table" then
				r:Log("solo already on for " .. table.concat(CinematicDB.soloAddons.keep or {}, ", ") .. ": put back first")
				ns.SoloAddons("off", true)
			end
			ns.SoloAddons(ADDON, true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Abort("ActionBar Auras isn't installed on this client") end
			CinematicDB.abaSupportSolo = true
			CinematicDB.abaSupportTap = true
			r:WaitFor("Reload, for ActionBar Auras alone with Cinematic", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
		{ key = "found", title = "its holders, found at load",
			proven = "abasupport run 1 (qbc5f, Forever): two holders, 215 slots each, keys are button names, its calls go through ours", run = function(r)
			if not Loaded() then return r:Skip("ActionBar Auras isn't loaded") end
			r:Verdict(S.loadedFirst, "its files load before ours")
			r:Log(("the walk: %s frames, %.2f ms, %d holder(s)"):format(tostring(S.walked), S.ms or 0, #S.holders))
			r:Verdict(#S.holders == 2, "two holders found, before it makes its slots")
			for i, holder in ipairs(S.holders) do
				local frame = holder.frame
				r:Fields("holder " .. i, {
					kind = function() return frame:GetObjectType() end, unit = function() return frame:GetUnit() end,
					name = function() return frame:GetName() end, alpha = function() return frame:GetAlpha() end,
					visible = function() return frame:IsVisible() end, scale = function() return frame:GetEffectiveScale() end,
					protected = function() return (frame:IsProtected()) end,
					restricted = function() return frame:HasAnyAccessRestrictions() end,
				})
				r:Probe(("holder %d: who made it"):format(i), function()
					local owners = {}
					for key in pairs(frame) do
						if type(key) == "string" then
							local secure, who = issecurevariable(frame, key)
							if not secure and who then owners[who] = (owners[who] or 0) + 1 end
						end
					end
					local said = {}
					for who, n in pairs(owners) do said[#said + 1] = who .. " " .. n end
					return table.concat(said, ", ")
				end)
				local real, on = 0, 0
				for _, key in ipairs(holder.keys) do
					if type(_G[key]) == "table" then real = real + 1 end
					local ok, enabled = pcall(frame.IsAuraSlotEnabled, frame, key)
					if ok and enabled == true then on = on + 1 end
				end
				r:Log(("holder %d: %d slot(s) seen made, %d named after a real button, %d on now, its own calls %d (%d to on)"):format(
					i, #holder.keys, real, on, holder.calls, holder.on))
				r:Verdict(#holder.keys > 0 and real == #holder.keys,
					("holder %d: every slot's key is an action button's name"):format(i))
				r:Verdict(holder.calls > 0, ("holder %d: the addon's calls go through our replaced SetAuraSlotEnabled"):format(i))
			end
		end },
		{ key = "hidden", title = "two bars hidden, then back (hands off)",
			proven = "abasupport run 2 (q825d, Forever): both squares go and come back with their bars", run = function(r)
			if not Ready(r) then return end
			Secrets(r)
			Places(r)
			if Player().asked then r:Log(("slot names asked one by one: %d"):format(#Player().keys)) end
			r:Log(("the support is on %s; its walk over the frames, as ours: %s frames, %.2f ms"):format(
				tostring(ns.EntryDrawn ~= nil), tostring(S.walked), S.ms or 0))
			Match(r, "bars up")
			r:Shot("both squares, bars up", { before = 0.5 })
			HideTwo(r, "hide")
			r:Sleep(2.5)
			Match(r, "two bars hidden", true)
			r:Shot("two bars hidden: no square", { before = 0.5 })
			HideTwo(r, nil)
			r:Sleep(2)
			Match(r, "back")
			r:Shot("back: both squares", { before = 0.5 })
		end },
		{ key = "together", title = "every bar hidden at once (hands off)",
			proven = "abasupport run 2 (q825d, Forever): the holders fade with the bars, no slot switched", run = function(r)
			if not Ready(r) then return end
			local holder = Player()
			local on = SlotsOn()
			for _, key in ipairs(ROWS) do Force(r, key, "hide") end
			-- (The fade itself: the holder beside the bars, 20 times a second.)
			local steps, apart = 0, 0
			for _ = 1, 50 do
				r:Sleep(0.05)
				local bar = math.max(S.a.button:GetEffectiveAlpha(), S.b.button:GetEffectiveAlpha()) / UIParent:GetAlpha()
				local ours = holder.frame:GetAlpha()
				if bar > 0.05 and bar < 0.95 then
					steps = steps + 1
					apart = math.max(apart, math.abs(bar - ours))
				end
			end
			r:Log(("fading: %d looks, the holder at most %.2f off the two bars; slots on %d before, %d after"):format(
				steps, apart, on, SlotsOn()))
			for _, each in ipairs(S.holders) do
				r:Verdict(each.frame:GetAlpha() < 0.01, ("every bar hidden: the %s holder at 0 (%.2f)"):format(
					tostring(each.unit), each.frame:GetAlpha()))
			end
			if holder.frame:GetAlpha() >= 0.01 then Others(r) end
			Match(r, "every bar hidden", true)
			r:Shot("every bar hidden: no square", { before = 0.3 })
			for _, key in ipairs(ROWS) do Force(r, key, nil) end
			r:Sleep(2)
			Match(r, "every bar back")
		end },
		{ key = "cine", title = "in CineMode, as you have it set (hands off)",
			proven = "abasupport run 2 (q825d, Forever): no square without its button", run = function(r)
			if not Ready(r) then return end
			if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return r:Skip("no CineMode here") end
			r:Keep("abaCine", true)
			r.cineAllowed = true
			Cinematic_ToggleCineMode()
			r:Sleep(4)
			r:Verdict(ns.IsCineModeOn(), "CineMode is on")
			r:Log(("rows up in CineMode: A %s, B %s"):format(Kit.Shown(S.a.button:GetEffectiveAlpha()),
				Kit.Shown(S.b.button:GetEffectiveAlpha())))
			Match(r, "CineMode")
			r:Shot("CineMode: squares only on bars that are up", { before = 0.3 })
			Cinematic_ToggleCineMode()
			r.cineAllowed = nil
			r:Sleep(2.5)
			Match(r, "CineMode off")
		end },
		{ key = "calm", title = "the squares out of a fight (hands off)",
			proven = "abasupport run 1 (qbc5f, Forever): holder alpha and slot switch work, seen in the shots", blockedOk = true, run = function(r)
			if InCombatLockdown() then r:WaitFor("Leave the fight", { events = { "PLAYER_REGEN_ENABLED" } }) end
			if not Ready(r) then return end
			Secrets(r)
			HolderAlpha(r, "calm", true)
			SquareReads(r, "calm")
			SlotSwitch(r, "calm", true)
		end },
		{ key = "cost", title = "what switching 12 slots costs (hands off)",
			proven = "abasupport run 1 (qbc5f, Forever): 1.4 ms and about 116 KB for 12 slots", run = function(r)
			if not Ready(r) then return end
			local holder = Player()
			local keys, was, on = {}, {}, 0
			for _, key in ipairs(holder.keys) do
				local enabled = holder.frame:IsAuraSlotEnabled(key)
				if enabled then on = on + 1 end
				if #keys < 12 then keys[#keys + 1], was[key] = key, enabled end
			end
			r:Log(("%d slots, %d on"):format(#holder.keys, on))
			-- (Each key to its other state, then back: 24 changes a round.)
			for round = 1, 3 do
				local kb, started = collectgarbage("count"), Ms()
				for _, key in ipairs(keys) do holder.set(holder.frame, key, not was[key]) end
				local half = Ms()
				for _, key in ipairs(keys) do holder.set(holder.frame, key, was[key]) end
				local done = Ms()
				r:Log(("round %d: %d slots switched %.2f ms, back %.2f ms, %.1f KB in all"):format(round, #keys,
					half - started, done - half, collectgarbage("count") - kb))
				r:Sleep(0.3)
			end
			local same = true
			for _, key in ipairs(keys) do
				if holder.frame:IsAuraSlotEnabled(key) ~= was[key] then same = false end
			end
			r:Verdict(same, "every slot back as it was")
		end },
		{ key = "fight", title = "the squares in a fight",
			proven = "abasupport run 1 (qbc5f, Forever): holder alpha and slot switch work with auras secret; a square itself is forbidden", blockedOk = true, run = function(r)
			if not Ready(r) then return end
			local holder = Player()
			-- (B held off as the support would hold a hidden bar's: the addon's
			-- own calls on the target change must not bring it back.)
			S.off[S.b.key] = true
			S.relight, S.relitBefore = Light, nil
			local calls, forced, targets = holder.calls, holder.forced, S.targets
			if InCombatLockdown() then
				r:Log("already in a fight")
			else
				r:WaitFor("Target a training dummy or an easy mob and attack it. Keep the fight going till the box says so (about 20 s).",
					{ events = { "PLAYER_REGEN_DISABLED" } })
			end
			S.relight = nil
			r:Log("squares lit again after the target change, before the fight: " .. tostring(S.relitBefore))
			r:Prompt("Keep fighting (about 20 s)", "The test does the rest.", 20, nil, true)
			r:Sleep(0.5)
			r:Log(("the addon's calls since the target change: %d, of them held off for B: %d"):format(holder.calls - calls,
				holder.forced - forced))
			-- (Already had the mob targeted: no target change, so nothing asked.)
			if S.targets > targets then
				r:Verdict(holder.calls > calls, "fight: the addon's own updates on a target change go through our replaced call")
			else
				r:Skip("no target change, so the addon had nothing to update (you had it targeted already)")
			end
			S.off[S.b.key] = nil
			Secrets(r)
			local ok, why = Light()
			r:Verdict(ok, "fight: squares lit by code" .. (ok and "" or (" (" .. tostring(why) .. ")")))
			r:Sleep(0.3)
			HolderAlpha(r, "fight", true)
			SlotSwitch(r, "fight", true)
			SquareReads(r, "fight")
			r:Verdict(InCombatLockdown(), "the fight lasted through every check")
		end },
		{ key = "follow", title = "bars hidden and back in a fight",
			proven = "abasupport run 2 (q825d, Forever): the same in a fight, over a target change", run = function(r)
			if not Ready(r) then return end
			local holder = Player()
			HideTwo(r, "hide")
			r:Sleep(2)
			local calls, targets = holder.calls, S.targets
			if InCombatLockdown() then
				r:Log("already in a fight")
			else
				r:WaitFor("Target a training dummy or an easy mob and attack it. Keep the fight going till the box says so (about 15 s).",
					{ events = { "PLAYER_REGEN_DISABLED" } })
			end
			r:Prompt("Keep fighting (about 15 s)", "The test does the rest.", 15, nil, true)
			r:Sleep(0.5)
			Secrets(r)
			r:Log(("target changes %d, the addon's calls since: %d"):format(S.targets - targets, holder.calls - calls))
			-- (Lit while their bars are hidden: they must stay off.)
			r:Verdict(Light(), "fight: squares asked for while their bars are hidden")
			r:Sleep(0.3)
			Match(r, "fight, two bars hidden", true)
			r:Shot("fight, two bars hidden: no square", { before = 0.3 })
			HideTwo(r, nil)
			r:Sleep(1.5)
			Match(r, "fight, bars back")
			r:Shot("fight, bars back: both squares", { before = 0.3 })
			for _, key in ipairs(ROWS) do Force(r, key, "hide") end
			r:Sleep(1.5)
			r:Verdict(holder.frame:GetAlpha() < 0.01, "fight: every bar hidden, the holder at 0")
			for _, key in ipairs(ROWS) do Force(r, key, nil) end
			r:Sleep(1.5)
			Match(r, "fight, every bar back")
			r:Verdict(InCombatLockdown(), "the fight lasted through every check")
			-- (The next step's Reload button can't be shown in a fight.)
			if InCombatLockdown() then
				r:WaitFor("Done fighting: leave the fight. It goes on by itself.", { check = function() return not InCombatLockdown() end })
			end
			r:Sleep(1)
			Match(r, "after the fight")
		end },
		{ key = "after", title = "the squares after the fight",
			proven = "abasupport run 1 (qbc5f, Forever): holder alpha and slot switch work", run = function(r)
			if not Player() then return r:Skip("no holder found") end
			if InCombatLockdown() then
				r:WaitFor("Done fighting: leave the fight. It goes on by itself.", { check = function() return not InCombatLockdown() end })
			end
			r:Sleep(1)
			if not Ready(r) then return end
			Secrets(r)
			HolderAlpha(r, "after")
			SlotSwitch(r, "after")
			r:Shot("after the fight, both squares", { before = 0.4 })
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			CinematicDB.abaSupportTap = nil
			if not CinematicDB.abaSupportSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.abaSupportSolo = nil
			ns.SoloAddons("off", true)
			r:WaitFor("Reload, to get your addons back", { check = function() return false end,
				buttons = { { kind = "reload" } } })
		end },
	},
})
