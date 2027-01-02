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
--   bbfon         BetterBlizzFrames not loaded: solo with it (every other
--                 addon off), one Reload
--   (bbfhide, below)
--   bbfback       solo off: your addon list back at the queue's Reload
--   bbfhide       the grey box (a player, 2026-12-11, Papyrus's /fstack:
--                 CompactPartyFrameMember2Background under a hidden party
--                 frame). Its solid background on, the Players row forced
--                 hidden as a right-click does: each member's background
--                 read (does it ignore its frame, readable or secret, in
--                 FadeLooseParts' list, its own and on-screen alpha), then
--                 its range update run while hidden (it sets the background
--                 back to 1), read again at once and a second later. Each
--                 background must be at 0 on screen; the row put back after.
--   opacity       (a player, 2027-01-02, B360: one action bar slot more
--                 see-through over time) action bar 1 hidden as its key does,
--                 Action Bar Style's Opacity at 80%, ActionButton1 detached
--                 and let go by the stand-in addon as Glowing Bars does while
--                 a button glows, 4 times (once fading the button itself, once
--                 with our look refreshed meanwhile): 80% again each time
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
	files = { "FadeDetached.lua", "Checks.lua", "Frames.lua", "Style/ActionBarStyle.lua" },
	-- (Mouse mode: the party frames come back while the mouse is over them.)
	gamepad = false,
	settings = { "styleGeneral", "styleOverrides", "tabOn:Style Overrides:5", "styleOver_barArt", "abStyle", "abAlpha" },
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
		-- (The opacity step's button and bar.)
		if extra.opacityButton ~= nil and _G.ActionButton1 then
			theirs(_G.ActionButton1, false)
			said[#said + 1] = "ActionButton1 follows its bar"
		end
		local bar = extra["force:mainbar"]
		if bar ~= nil and ns.db and ns.db.frameForce then
			ns.db.frameForce.mainbar = bar ~= "<nil>" and bar or nil
			if ns.db.frameForceAt then ns.db.frameForceAt.mainbar = nil end
			if ns.RefreshFrameForce then ns.RefreshFrameForce() end
			said[#said + 1] = "action bar 1's row " .. tostring(bar)
		end
		if ns.RefreshActionBarStyle then ns.RefreshActionBarStyle() end
		-- (The Players row's forced state, as the bbfhide step found it.)
		local force = extra["force:raidplayers"]
		if force ~= nil and ns.db and ns.db.frameForce then
			ns.db.frameForce.raidplayers = force ~= "<nil>" and force or nil
			if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = nil end
			if ns.RefreshFrameForce then ns.RefreshFrameForce() end
			said[#said + 1] = "Players row " .. tostring(force)
		end
		-- (The bbfon step's solo, if the run stopped before bbfback: your
		-- addon list back from the next reload.)
		if CinematicDB.detachedBbfSolo and ns.SoloAddons then
			CinematicDB.detachedBbfSolo = nil
			ns.SoloAddons("off", true)
			said[#said + 1] = "your addon list (solo off, from the next reload)"
		end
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
		-- (BetterBlizzFrames off for this character: q09e1 skipped the whole run
		-- on it, 2026-12-11. qdc6a turned it on for the character alone and it
		-- still didn't load (engine rule forever.addons.enable-no-character).
		-- So solo, as the addon kit does: BetterBlizzFrames alone with
		-- Cinematic, one Reload; bbfback puts your list back.)
		{ key = "bbfon", title = "BetterBlizzFrames alone with Cinematic", run = function(r)
			if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("BetterBlizzFrames") then
				return r:Log("BetterBlizzFrames is already loaded")
			end
			if not ns.SoloAddons then return r:Fail("no solo here (Dev/AddonTest.lua)") end
			local other = CinematicDB.soloAddons
			if type(other) == "table" then
				-- (Another test's solo: never ours to take over or turn off.)
				return r:Fail("another solo is on (" .. table.concat(other.keep or {}, ", ") ..
					"): finish that test, or /cine debug solo off, then run this again")
			end
			ns.SoloAddons("BetterBlizzFrames", true)
			if type(CinematicDB.soloAddons) ~= "table" then return r:Fail("solo didn't take: nothing switched") end
			CinematicDB.detachedBbfSolo = true
			r:Log("  solo on: " .. table.concat(CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, to load BetterBlizzFrames alone with Cinematic (your addons come back after)",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "bbfhide", title = "Players row hidden: BetterBlizzFrames' solid party backgrounds", seconds = 8,
			run = function(r)
			if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("BetterBlizzFrames")) then
				return r:Skip("BetterBlizzFrames isn't loaded")
			end
			local db, bbf = _G.BetterBlizzFramesDB, _G.BBF
			if type(db) ~= "table" or type(bbf) ~= "table" or type(bbf.HookAndUpdatePartyFrameRangeAlpha) ~= "function" then
				return r:Fail("BetterBlizzFrames loaded but its DB or BBF.HookAndUpdatePartyFrameRangeAlpha isn't there (version changed?)")
			end
			if not (ns.db and ns.db.frameForce and ns.RefreshFrameForce) then
				return r:Fail("ns.db.frameForce or ns.RefreshFrameForce missing: the row can't be forced")
			end
			if #Members() == 0 then
				r:WaitFor("Join a group (a follower dungeon works) with raid-style party frames on. It goes on by itself.",
					{ check = function() return #Members() > 0 end, buttons = { "Can't do it" } })
				if #Members() == 0 then return r:Skip("no raid-style party frames on screen") end
			end
			-- Its two options on, as the player had them (both its defaults).
			for _, key in ipairs(BBF_KEYS) do
				r:Keep("bbf:" .. key, db[key])
				db[key] = true
			end
			local ok, err = pcall(bbf.HookAndUpdatePartyFrameRangeAlpha, true)
			r:Verdict(ok, "its setup call ran (each member's background detached and set to 1): " .. tostring(ok and "ok" or err))
			-- Each member's entry in our frame list, and what we know of its background.
			local function EntryOf(frame)
				for _, entry in ipairs(ns.managed or {}) do
					if entry.frame == frame then return entry end
				end
			end
			local function InList(list, part)
				for _, each in ipairs(list or {}) do
					if each == part then return true end
				end
				return false
			end
			local function Ignores(part)
				local on = part.IsIgnoringParentAlpha and part:IsIgnoringParentAlpha()
				if issecretvalue and issecretvalue(on) then return "secret" end
				return tostring(on)
			end
			local function Report(when)
				for _, frame in ipairs(Members()) do
					local entry, bg = EntryOf(frame), frame.background
					r:Log(("  %s %s (%s): row group %s, entry alpha %s | background ignores frame %s, in loose list %s, cinematicAlpha %s | %s | frame %s"):format(
						when, frame:GetName() or "?", tostring(frame.displayedUnit), tostring(entry and entry.group),
						tostring(entry and entry.alpha), Ignores(bg),
						entry and (entry.looseParts and tostring(InList(entry.looseParts, bg)) or "no list yet") or "no entry",
						tostring(bg.cinematicAlpha), Describe(bg), Describe(frame)))
				end
			end
			-- (On Forever a background's alpha reads secret and a Texture has no
			-- GetEffectiveAlpha: q4fa0 errored on it, 2026-12-11. So each
			-- background's and frame's alpha is told by its last SetAlpha, hooked:
			-- the value given (ours 0, its solid 1), or "bool" for a
			-- SetAlphaFromBoolean (its range fade: 1 or 0.55, never 0). A
			-- background ignores its frame, so its own last value is what shows.)
			local last, sets = {}, {}
			local function Watch(region)
				if not region or last[region] ~= nil then return end
				last[region] = "none yet"
				sets[region] = { zero = 0, up = 0, bool = 0 }
				hooksecurefunc(region, "SetAlpha", function(self, value)
					value = Plain(value)
					last[self] = value == nil and "secret" or value
					local s = sets[self]
					if value == 0 then s.zero = s.zero + 1 else s.up = s.up + 1 end
				end)
				if region.SetAlphaFromBoolean then
					hooksecurefunc(region, "SetAlphaFromBoolean", function(self)
						last[self] = "bool"
						sets[self].bool = sets[self].bool + 1
					end)
				end
			end
			for _, frame in ipairs(Members()) do
				Watch(frame)
				Watch(frame.background)
			end
			local function Up(region)
				local value = last[region]
				-- ("none yet" once hidden: our fade never set it, so it's as it was, up.)
				return value == "bool" or value == "secret" or value == "none yet"
					or (type(value) == "number" and value > 0)
			end
			local function SetsLine(region)
				local s = sets[region]
				return ("last %s (0 x%d, up x%d, bool x%d)"):format(tostring(last[region]), s.zero, s.up, s.bool)
			end
			local function ResetCounts()
				for _, s in pairs(sets) do s.zero, s.up, s.bool = 0, 0, 0 end
			end
			-- Members whose background (or frame) was last set up, not down.
			local function Lit(when)
				local lit = {}
				for _, frame in ipairs(Members()) do
					local name = frame:GetName() or "?"
					r:Log(("  %s %s: background %s | frame %s"):format(when, name, SetsLine(frame.background), SetsLine(frame)))
					-- (Only a detached background shows on its own: one that follows
					-- its frame is hidden with it, never set. q874c counted those
					-- "none yet" as up: a false FAIL, 2026-12-11.)
					if Ignores(frame.background) ~= "false" and Up(frame.background) then lit[#lit + 1] = name .. " background" end
					if Up(frame) then lit[#lit + 1] = name .. " frame" end
				end
				return lit
			end
			Report("before")
			-- Where each member is on screen, and the frames over it with their
			-- alpha (does a part that ignores its frame ignore those too?).
			-- (q911d's one shot showed no box and no party frames: with no shot of
			-- them up first, where to look wasn't known. 2026-12-11.)
			for _, frame in ipairs(Members()) do
				local left, bottom, width, height = frame:GetRect()
				local chain, parent, depth = {}, frame:GetParent(), 0
				while parent and depth < 6 do
					chain[#chain + 1] = ("%s alpha %s shown %s"):format(parent.GetDebugName and parent:GetDebugName() or "?",
						tostring(Plain(parent:GetAlpha())), tostring(Plain(parent:IsShown())))
					parent, depth = parent:GetParent(), depth + 1
				end
				r:Log(("  place %s: left %s bottom %s width %s height %s (scale %s) | over it: %s"):format(
					frame:GetName() or "?", tostring(Plain(left)), tostring(Plain(bottom)), tostring(Plain(width)),
					tostring(Plain(height)), tostring(Plain(frame:GetEffectiveScale())), table.concat(chain, " < ")))
			end
			r:Shot("party frames up, before hiding")
			-- Its backgrounds as a member's who joined while the row was hidden:
			-- not detached yet, and our list for the tile made without them.
			-- (The order that left the box: our list was made once, at the
			-- tile's first fade, and BetterBlizzFrames detaches at its first
			-- range update. q911d/qb022 detached first, so never saw it.
			-- Offline: Tools/offline/looseparttile.lua. 2026-12-11.)
			for _, frame in ipairs(Members()) do
				frame.background:SetIgnoreParentAlpha(false)
				local entry = EntryOf(frame)
				if entry then entry.looseParts = nil end
			end
			Report("not detached yet")
			-- The Players row hidden, as its right-click Hide does.
			local wasForced = ns.db.frameForce.raidplayers
			r:Keep("force:raidplayers", wasForced)
			r:Log("  Players row was forced: " .. tostring(ns.db.frameForce.raidplayers))
			ns.db.frameForce.raidplayers = "hide"
			if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = GetTime() end
			ns.RefreshFrameForce()
			-- (WaitFor's seconds only shows on the box: the check ends the wait.)
			local hiddenAt = GetTime() + 3
			r:WaitFor("Hands off, mouse away from the party frames: hiding them", { handsOff = true, seconds = 3,
				check = function() return GetTime() >= hiddenAt or nil end })
			Report("hidden")
			-- (The counts over those 3 s: the game's own range checks run its hook.)
			local lit = Lit("hidden 3 s")
			r:Verdict(#lit == 0, "each member's background and frame last set down while hidden" ..
				(#lit > 0 and (" (last set up: " .. table.concat(lit, ", ") .. ")") or ""))
			-- Its range update while they're hidden: it detaches each background
			-- and sets it to 1. Taken into the tile's list and set down at once.
			ResetCounts()
			pcall(bbf.HookAndUpdatePartyFrameRangeAlpha, true)
			Lit("its update, at once")
			Report("its update, at once")
			-- (Judged by our list, not by the last SetAlpha: our hook, put on at
			-- an earlier fade, sets it down INSIDE its 1, before this test's
			-- hook, put on later, records the 1: q874c's log read "last 1" while
			-- the screen showed nothing, 2026-12-11. In the tile's list, held:
			-- the fix's promise; the shot shows the screen.)
			local missed = {}
			for _, frame in ipairs(Members()) do
				local entry, bg = EntryOf(frame), frame.background
				if not (entry and InList(entry.looseParts, bg) and bg.cinematicAlpha) then
					missed[#missed + 1] = frame:GetName() or "?"
				end
			end
			r:Verdict(#missed == 0, "detached while hidden: each background taken into its tile's list at once" ..
				(#missed > 0 and (" (not taken: " .. table.concat(missed, ", ") .. ")") or ""))
			r:Shot("Players row hidden, right after its range update")
			r:Sleep(1)
			Report("its update, 1 s on")
			lit = Lit("its update, 1 s on")
			r:Verdict(#lit == 0, "a second after its range update: background and frame set down again" ..
				(#lit > 0 and (" (last set up: " .. table.concat(lit, ", ") .. ")") or ""))
			-- (No behind= panel: it draws a dark box where the frame is, the very thing looked for.)
			r:Shot("Players row hidden: no party backgrounds left")
			-- Back as it was.
			ns.db.frameForce.raidplayers = wasForced
			if ns.db.frameForceAt then ns.db.frameForceAt.raidplayers = nil end
			ns.RefreshFrameForce()
			r:Sleep(2)
			Report("back")
			-- (Only members whose frame is back: the row's own rule may still hide
			-- them. Told by the last SetAlpha, as above.)
			Lit("back")
			local shown, up = 0, 0
			for _, frame in ipairs(Members()) do
				if Up(frame) then
					shown = shown + 1
					if Up(frame.background) then up = up + 1 end
				end
			end
			if shown == 0 then
				r:Skip("the row back, but its own rule keeps the party frames hidden: backgrounds not checked")
			else
				r:Verdict(up == shown, ("the row back: backgrounds up with their frames (%d of %d)"):format(up, shown))
			end
		end },
		{ key = "bbfback", title = "your addon list back", run = function(r)
			if not CinematicDB.detachedBbfSolo then return r:Log("solo wasn't set by this test") end
			CinematicDB.detachedBbfSolo = nil
			ns.SoloAddons("off", true)
			-- (No reload of its own: the queue's Reload at the end loads your list.)
			r:Log("addon list put back: your addons load at the next reload (the queue's Reload)")
		end },
		{ key = "opacity", title = "a glowing button on a hidden bar, Opacity 80%", seconds = 15,
			proven = "detached q92e2 (Forever 2027-01-02): 8 PASS", run = function(r)
			local button = _G.ActionButton1
			if not (button and ns.RefreshActionBarStyle and ns.db.frameForce and ns.RefreshFrameForce) then
				return r:Fail("no ActionButton1, or the action bar look or the row's key isn't there")
			end
			if not ns.TestSteps.Need(r, "outOfFight") then return end
			r:Set("styleGeneral", true)
			r:Set("abStyle", true)
			r:Set("abAlpha", 0.8)
			if ns.BumpSettings then ns.BumpSettings() end
			ns.RefreshActionBarStyle()
			local function At(want)
				local alpha = Plain(button:GetAlpha())
				return alpha ~= nil and math.abs(alpha - want) < 0.01
			end
			r:Log(("  Opacity on: %s | skinned by %s"):format(Describe(button), tostring(ns.ActionBarsSkinnedBy and ns.ActionBarsSkinnedBy())))
			if not At(0.8) then return r:Fail("setup not met: the button isn't at 80% with Opacity at 80%") end
			r:Keep("opacityButton", true)
			r:Keep("force:mainbar", ns.db.frameForce.mainbar)
			local function Row(force)
				ns.db.frameForce.mainbar = force
				ns.db.frameForceAt = ns.db.frameForceAt or {}
				ns.db.frameForceAt.mainbar = force and GetTime() or nil
				ns.RefreshFrameForce()
				local want, till = force == "hide" and 0 or 1, GetTime() + 8
				r:WaitFor("Hands off: action bar 1 goes and comes back", { handsOff = true, check = function()
					local alpha = Plain(button:GetParent():GetEffectiveAlpha())
					return (alpha ~= nil and math.abs(alpha - want) < 0.01) or GetTime() >= till or nil
				end })
				local alpha = Plain(button:GetParent():GetEffectiveAlpha())
				return alpha ~= nil and math.abs(alpha - want) < 0.01
			end
			for round = 1, 4 do
				if not Row("hide") then return r:Fail("setup not met: action bar 1 never went, " .. Describe(button:GetParent())) end
				theirs(button, true)
				r:Sleep(0.3)
				r:Verdict(At(0), ("round %d: glowing on the hidden bar, it's hidden with it: %s"):format(round, Describe(button)))
				if round == 3 then
					theirs(button, nil, 0.5)
					theirs(button, nil, 1)
				elseif round == 4 then
					ns.RefreshActionBarStyle()
				end
				r:Sleep(0.3)
				theirs(button, false)
				if not Row("show") then return r:Fail("setup not met: action bar 1 never came back, " .. Describe(button:GetParent())) end
				r:Verdict(At(0.8), ("round %d: glow over, bar back: at 80%% again: %s"):format(round, Describe(button)))
			end
			r:Shot("action bar 1 after 4 glows", { behind = button:GetParent() })
		end },
	},
})
