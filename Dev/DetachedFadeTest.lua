-- /cine debug detached: parts that ignore their frame's alpha follow our fade
-- (FadeDetached.lua). Found by a player on Forever with FlareUI 6.13, which
-- makes bar 1's gryphons ignore EndCaps' alpha: our hide stopped reaching
-- them. Another addon is played by code loaded under a made-up addon's path
-- (the call stack is how we tell ours from theirs). On the test kit since
-- 2026-11-29 (it was an old test before).
--   1 any frame   a test panel faded: another addon's detached part fades
--                 with it, one detached later too, ours stays, one raised by
--                 SetAlphaFromBoolean is put back down, all back after
--   2 gryphons    the Overrides tab's Action bar art: Hide. Each gryphon
--                 gone (detached by FlareUI if it's on, else by the stand-in
--                 addon), and kept gone when that addon raises it; screenshot
--   3 back        the row as it was: the gryphons back; screenshot
--   4 bbf range   BetterBlizzFrames' party range fade (a player, 2026-11-28:
--                 "attempt to index local 'stack' (a secret string value)",
--                 FadeDetached.lua:66). Its solid background on, the game's
--                 own range check runs its hook: the call stack read there
--                 (secret or not), no Cinematic error, each member's
--                 background logged. Needs a group with raid-style
--                 party frames; skipped without BetterBlizzFrames or one.
-- Into CinematicDB.detachedFadeTestLog. Dev copy only.
local _, ns = ...

local function Plain(value)
	if value == nil or (issecretvalue and issecretvalue(value)) then return nil end
	return value
end
-- (Each read only where the region has it: retail's gryphons lack one,
-- "attempt to call a nil value" here, queue run q15cc 2026-11-29.)
local function Read(region, method)
	local fn = region[method]
	if type(fn) ~= "function" then return "n/a" end
	return tostring(Plain(fn(region)))
end
local function Describe(region)
	if not region then return "missing" end
	return ("%s: alpha %s, effective %s, ignores parent %s, visible %s"):format(
		type(region.GetObjectType) == "function" and region:GetObjectType() or "?", Read(region, "GetAlpha"),
		Read(region, "GetEffectiveAlpha"), Read(region, "IsIgnoringParentAlpha"), Read(region, "IsVisible"))
end

-- "Another addon": a function made under a made-up addon's file path, so the
-- call stack names it and not us.
local theirs = loadstring([[
	local region, on, alpha = ...
	if on ~= nil then region:SetIgnoreParentAlpha(on) end
	if alpha then region:SetAlpha(alpha) end
]], "@Interface\\AddOns\\CinematicStandInAddon\\Bars.lua")
-- (The same addon raising a part through SetAlphaFromBoolean, Forever's call.)
local theirsBool = loadstring([[
	local region = ...
	region:SetAlphaFromBoolean(true, 1, 0)
]], "@Interface\\AddOns\\CinematicStandInAddon\\Bars.lua")

local function Caps()
	local bar = _G.MainActionBar or _G.MainMenuBar
	local caps = bar and bar.EndCaps
	-- (Only gryphons that take every call the step makes: on retail one is
	-- missing, and step 2 errored, queue run q15cc 2026-11-29: skipped there.)
	for _, part in ipairs({ caps or false, caps and caps.LeftEndCap or false, caps and caps.RightEndCap or false }) do
		for _, method in ipairs({ "GetAlpha", "SetAlpha", "GetEffectiveAlpha", "IsIgnoringParentAlpha" }) do
			if not part or type(part[method]) ~= "function" then return nil end
		end
	end
	return caps, caps.LeftEndCap, caps.RightEndCap
end
local function Side(cap, left) return cap == left and "left" or "right" end

-- (Searched by its words in the log's newest lines: the log keeps a set
-- number of lines, dropping the oldest, so an index from before can't be used.)
local function LogHas(text)
	local log = ns.db.log or {}
	for i = #log, math.max(1, #log - 400), -1 do
		if type(log[i]) == "string" and log[i]:find(text, 1, true) then return true end
	end
	return false
end

-- Errors so far whose message names FadeDetached.lua (the dev error window's).
local function FadeErrors()
	local n = 0
	for _, entry in ipairs(ns.DevErrorEntries and ns.DevErrorEntries() or {}) do
		local message = Plain(entry.message)
		if type(message) == "string" and message:find("FadeDetached.lua", 1, true) then n = n + entry.count end
	end
	return n
end

-- BetterBlizzFrames' two range options, as the player had them on.
local BBF_KEYS = { "changePartyFrameRangeAlpha", "partyFrameRangeAlphaSolidBackground" }

-- What the BBF step's hook saw: calls of the game's CompactUnitFrame_UpdateCenterStatusIcon
-- (BetterBlizzFrames' hook runs there first), and how many came with a secret call stack.
-- Range flips: a member read out of range, then the same member in range again.
local seen = { calls = 0, secret = 0, secretRange = 0, wentOut = 0, cameBack = 0, on = false, out = {} }
local hooked = false
local function HookCenterIcon()
	if hooked or type(_G.CompactUnitFrame_UpdateCenterStatusIcon) ~= "function" then return end
	hooked = true
	hooksecurefunc("CompactUnitFrame_UpdateCenterStatusIcon", function(frame)
		if not seen.on then return end
		seen.calls = seen.calls + 1
		-- (Only asked whether it's secret, never read: that read is the bug.)
		local stack = debugstack and debugstack(2, 4, 0)
		if issecretvalue and issecretvalue(stack) then seen.secret = seen.secret + 1 end
		local out = type(frame) == "table" and frame.outOfRange
		if issecretvalue and issecretvalue(out) then
			seen.secretRange = seen.secretRange + 1
		elseif out == true and not seen.out[frame] then
			seen.out[frame], seen.wentOut = true, seen.wentOut + 1
		elseif out == false and seen.out[frame] then
			seen.out[frame], seen.cameBack = nil, seen.cameBack + 1
		end
	end)
end

local function Members()
	local list = {}
	for i = 1, 5 do
		local frame = _G["CompactPartyFrameMember" .. i]
		if frame and frame:IsVisible() and frame.background then list[#list + 1] = frame end
	end
	return list
end

ns.TestKit.Define({
	name = "detached",
	key = "detachedFadeTest",
	title = "Detached parts test",
	about = "parts that ignore their frame's alpha follow our fade; BetterBlizzFrames' party range fade without errors",
	needs = "Step 4: in a group (a follower dungeon works) with raid-style party frames and BetterBlizzFrames on",
	files = { "FadeDetached.lua", "Checks.lua" },
	settings = { "styleGeneral", "styleOverrides", "tabOn:Style Overrides:5", "styleOver_barArt" },
	context = function()
		local bbf = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("BetterBlizzFrames")
		local flare = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("FlareUI")
		return ("hook in %s, BetterBlizzFrames %s, FlareUI %s, ns.Stack %s"):format(tostring(ns.OnIgnoreParentAlpha ~= nil),
			tostring(bbf), tostring(flare), tostring(ns.Stack ~= nil))
	end,
	putBack = function(extra)
		local said = {}
		local _, left, right = Caps()
		-- (Gryphons we detached as the stand-in addon: as they were.)
		for key, cap in pairs({ gryphonLeft = left, gryphonRight = right }) do
			if extra[key] ~= nil and cap then
				theirs(cap, extra[key] == true)
				said[#said + 1] = key
			end
		end
		if ns.ApplyBarArtOverride then ns.ApplyBarArtOverride() end
		local db = _G.BetterBlizzFramesDB
		if type(db) == "table" then
			for _, key in ipairs(BBF_KEYS) do
				local was = extra["bbf:" .. key]
				if was ~= nil then
					if was == "<nil>" then was = nil end
					db[key] = was
					said[#said + 1] = "BetterBlizzFrames " .. key
				end
			end
		end
		seen.on = false
		return #said > 0 and ("put back: " .. table.concat(said, ", ")) or "nothing of its own to put back"
	end,
	steps = {
		{ key = "anyframe", title = "a faded test panel", seconds = 2,
			proven = "detached q89c1 (Forever 2026-11-29): 5 PASS", run = function(r)
			local panel = CreateFrame("Frame", nil, UIParent)
			panel:SetSize(10, 10)
			panel:SetPoint("CENTER")
			local loose = CreateFrame("Frame", nil, panel)
			local late = CreateFrame("Frame", nil, panel)
			local own = CreateFrame("Frame", nil, panel)
			for _, part in ipairs({ loose, late, own }) do part:SetSize(4, 4) part:SetPoint("CENTER") end
			theirs(loose, true)
			own:SetIgnoreParentAlpha(true) -- (ours: from this file's call)
			panel:SetAlpha(0)
			ns.SyncDetached(panel)
			theirs(late, true) -- (detached after the fade: by the hook)
			r:Log(("  loose %s | late %s | ours %s"):format(Describe(loose), Describe(late), Describe(own)))
			r:Verdict(Plain(loose:GetAlpha()) == 0, "another addon's detached part faded with the panel")
			r:Verdict(Plain(late:GetAlpha()) == 0, "one detached while it's faded: faded too (the shared hook)")
			r:Verdict(Plain(own:GetAlpha()) == 1, "a part Cinematic detached left as it is")
			if loose.SetAlphaFromBoolean then
				theirsBool(loose)
				r:Log(("  the stand-in addon raised it by SetAlphaFromBoolean: %s"):format(Describe(loose)))
				r:Verdict(Plain(loose:GetAlpha()) == 0, "raised by SetAlphaFromBoolean while faded: put back to 0")
			else
				r:Skip("no SetAlphaFromBoolean on this client")
			end
			panel:SetAlpha(1)
			ns.SyncDetached(panel)
			r:Verdict(Plain(loose:GetAlpha()) == 1 and Plain(late:GetAlpha()) == 1, "the panel back up: theirs back at 1")
			panel:Hide()
		end },
		{ key = "gryphons", title = "Overrides > Action bar art: Hide", seconds = 5,
			proven = "detached q89c1 (Forever 2026-11-29): 3 PASS", run = function(r)
			local caps, left, right = Caps()
			if not (caps and left and right) then
				return r:Skip("no gryphons on this client (EndCaps.LeftEndCap/RightEndCap)")
			end
			local flare = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("FlareUI")
			r:Log(("  FlareUI loaded %s | EndCaps %s | left %s | right %s"):format(tostring(flare), Describe(caps),
				Describe(left), Describe(right)))
			for _, cap in ipairs({ left, right }) do
				if not cap:IsIgnoringParentAlpha() then
					-- (No addon detached it here: the stand-in addon does, as FlareUI would.)
					r:Keep(cap == left and "gryphonLeft" or "gryphonRight", false)
					theirs(cap, true)
					r:Log(("  %s detached by the stand-in addon"):format(Side(cap, left)))
				else
					r:Log(("  %s already ignores EndCaps' alpha (FlareUI or the game)"):format(Side(cap, left)))
				end
			end
			-- (The Overrides tab and the switches over it on: Style switch chain.)
			r:Set("styleGeneral", true)
			r:Set("styleOverrides", true)
			r:Set("tabOn:Style Overrides:5", true)
			r:Set("styleOver_barArt", "hide")
			ns.ApplyBarArtOverride()
			r:Sleep(1)
			r:Log(("  EndCaps %s | left %s | right %s"):format(Describe(caps), Describe(left), Describe(right)))
			r:Verdict(Plain(left:GetEffectiveAlpha()) == 0 and Plain(right:GetEffectiveAlpha()) == 0,
				"both gryphons at 0 while they ignore EndCaps' alpha")
			r:Verdict(LogHas("EndCaps.LeftEndCap ignores its frame's alpha (detached by"),
				"the catch is in /cine log, with who detached it")
			theirs(left, nil, 1)
			r:Log("  the stand-in addon raised the left gryphon to 1")
			r:Sleep(0.5)
			r:Log(("  left %s"):format(Describe(left)))
			r:Verdict(Plain(left:GetEffectiveAlpha()) == 0, "raised by another addon while hidden: kept at 0")
			r:Shot("gryphons gone", { behind = caps })
		end },
		{ key = "back", title = "the Action bar art row as it was", seconds = 4,
			proven = "detached q89c1 (Forever 2026-11-29): 2 PASS", run = function(r)
			local caps, left, right = Caps()
			if not (caps and left and right) then return r:Skip("no gryphons on this client") end
			local was = { [left] = Plain(left:GetAlpha()), [right] = Plain(right:GetAlpha()) }
			local undo = CinematicDB.detachedFadeTestUndo
			local saved = undo and undo.settings or {}
			for _, key in ipairs({ "styleGeneral", "styleOverrides", "tabOn:Style Overrides:5", "styleOver_barArt" }) do
				local value = saved[key]
				if value ~= nil then ns.db[key] = value ~= "<nil>" and value or nil end
			end
			ns.ApplyBarArtOverride()
			r:Sleep(1)
			r:Log(("  left %s | right %s"):format(Describe(left), Describe(right)))
			for _, cap in ipairs({ left, right }) do
				local effective = Plain(cap:GetEffectiveAlpha())
				r:Verdict(effective and effective > 0, ("%s back on screen (effective %s; own alpha %s)"):format(
					Side(cap, left), tostring(effective), tostring(was[cap])))
			end
			r:Shot("gryphons back", { behind = caps })
		end },
		{ key = "bbfrange", title = "BetterBlizzFrames party range fade",
			proven = "detached qa414 (retail 2026-11-29): secret stack reached, no error", run = function(r)
			if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("BetterBlizzFrames")) then
				return r:Skip("BetterBlizzFrames isn't loaded")
			end
			local db, bbf = _G.BetterBlizzFramesDB, _G.BBF
			if type(db) ~= "table" or type(bbf) ~= "table" or type(bbf.HookAndUpdatePartyFrameRangeAlpha) ~= "function" then
				return r:Fail("BetterBlizzFrames loaded but its DB or BBF.HookAndUpdatePartyFrameRangeAlpha isn't there (version changed?)")
			end
			if #Members() == 0 then
				r:WaitFor("Join a group (a follower dungeon works) with raid-style party frames on. It goes on by itself.",
					{ check = function() return #Members() > 0 end, buttons = { "Can't do it" } })
				if #Members() == 0 then return r:Skip("no raid-style party frames on screen") end
			end
			-- Its two options on, as the player had them; then its own setup call.
			for _, key in ipairs(BBF_KEYS) do
				r:Keep("bbf:" .. key, db[key])
				r:Log(("  BetterBlizzFrames %s was %s"):format(key, tostring(db[key])))
				db[key] = true
			end
			HookCenterIcon()
			seen.calls, seen.secret, seen.secretRange, seen.wentOut, seen.cameBack, seen.out = 0, 0, 0, 0, 0, {}
			seen.on = true
			local errorsBefore = FadeErrors()
			local ok, err = pcall(bbf.HookAndUpdatePartyFrameRangeAlpha, true)
			r:Verdict(ok, "its setup call ran: " .. tostring(ok and "ok" or err))
			-- The game's own range check calls its hook when someone's range flips.
			local function Counts()
				return ("%d call(s), %d with a secret call stack, %d secret range read(s), out of range %d, back %d"):format(
					seen.calls, seen.secret, seen.secretRange, seen.wentOut, seen.cameBack)
			end
			local deadline = GetTime() + 10
			r:WaitFor("Hands off: waiting for the game's range check on the party frames", { handsOff = true, seconds = 10,
				check = function() return (seen.secret > 0 or GetTime() >= deadline) or nil end })
			r:Log("  after the hands-off wait: " .. Counts())
			if seen.secret == 0 then
				-- (Ends by itself on a secret stack, or once a member went out of
				-- range and came back; Done when the range read is secret.)
				local _, label = r:WaitFor("Move about 40 yards away from a party member, then back (their frame fades, then comes back). It goes on by itself, or click Done.",
					{ check = function() return (seen.secret > 0 or (seen.wentOut > 0 and seen.cameBack > 0)) or nil end,
					buttons = { "Done", "Can't do it" } })
				r:Log(("  after the walk (%s): %s"):format(tostring(label or "by itself"), Counts()))
			end
			seen.on = false
			r:Verdict(seen.calls > 0, "the game's range check ran BetterBlizzFrames' hook: " .. Counts())
			if seen.secret > 0 then
				r:Pass(("the player's path reached: a secret call stack in BetterBlizzFrames' hook (%d time(s))"):format(seen.secret))
			else
				r:Skip(("no secret call stack came (%d call(s)): the player's exact path wasn't reached"):format(seen.calls))
			end
			local errors = FadeErrors() - errorsBefore
			r:Verdict(errors == 0, ("no FadeDetached.lua error while it ran (%d)"):format(errors))
			for _, frame in ipairs(Members()) do
				r:Log(("  %s (%s): background %s"):format(frame:GetName() or "?", tostring(frame.displayedUnit),
					Describe(frame.background)))
			end
			r:Shot("party frames with BetterBlizzFrames' range fade", { behind = _G.CompactPartyFrame })
		end },
	},
})
