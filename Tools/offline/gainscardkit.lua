-- The gainscard kit test on the stand-in (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/gainscardkit.lua < /dev/null
-- Dev/GainsCardTest.lua run whole, CineMode and the loot line pretended: to
-- DONE with no Lua error and no FAIL (q46a7 stopped on one in its own log
-- line). The stand-in has no real places or pages, so where the card and the
-- Gains tab really come up is the game run's to say. KIT_LOG=1 prints its log.
-- luacheck: push ignore 111 112 113 121 122 212
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local now, timers, tickers = 100, {}, {}
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	hooksecurefunc = function(a, b, c)
		local tbl, name, fn = a, b, c
		if type(a) == "string" then tbl, name, fn = _G, a, b end
		local orig = tbl and tbl[name]
		if type(orig) ~= "function" then return end
		tbl[name] = function(...)
			local r = { orig(...) }
			fn(...)
			return unpack(r)
		end
	end
	LOOT_ITEM_SELF = "You receive loot: %s."
	LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
	LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
	FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
	SKILL_RANK_UP = "Your skill in %s has increased to %d."
	rawset(Enum, "PlayerInteractionType", { None = 0, TradePartner = 1, Merchant = 5, Banker = 8, GuildBanker = 10,
		MailInfo = 17, CharacterBanker = 67, AccountBanker = 68 })
	-- (Set before the addon loads: its files keep the timers they find.)
	GetTime = function() return now end
	C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
	C_Timer.NewTicker = function(every, fn)
		local t = { every = every, next = now + every, fn = fn, Cancel = function(self) self.cancelled = true end }
		tickers[#tickers + 1] = t
		return t
	end
end)
InputUtil = { IsGamepadUIEnabled = function() return false end }
-- (The stand-in answers anything with a stub: the card asks these.)
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
UnitIsDeadOrGhost = function() return false end
UnitCastingInfo = function() end
UnitChannelInfo = function() end
local cine = true
ns.lastCinematic = true
ns.IsCineModeOn = function() return cine end
Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
Screenshot = function() end
GameTooltip:Hide()
ns.RunMigrations()
local function Advance(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.1
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		-- (Other features' timers trip on the stand-in: not this test's.)
		for i = #due, 1, -1 do pcall(due[i].fn) end
		for _, t in ipairs(tickers) do
			if not t.cancelled and t.next <= now then
				t.next = now + t.every
				pcall(t.fn, t)
			end
		end
	end
end
-- (The stand-in places nothing: the tooltip is given the card's own spot.)
local function At() local x, y = ns.Gains.Spot() return x, y end
GameTooltip.GetLeft, GameTooltip.GetRight = function() return At() - 10 end, function() return At() + 10 end
GameTooltip.GetBottom = function() return (select(2, At())) end
GameTooltip.GetTop = function() return select(2, At()) + 10 end
GameTooltip.GetEffectiveScale = function() return UIParent:GetEffectiveScale() end
-- (Nor words their places: the stand-in's are every frame's, so none.)
local Create = CreateFrame
-- (Nor does it play an alpha animation: a frame that makes a group gets one that does, from its
-- start to its end over the duration, held at the end if the group says SetToFinalAlpha, the
-- way the game's does. The fadeout step reads a line's alpha through its last quarter second.)
local function Animated(frame)
	local groups, base = {}, 1
	frame.SetAlpha = function(_, value) base = value end
	frame.GetAlpha = function()
		local now, shown = GetTime(), base
		for _, group in ipairs(groups) do
			local anim = group.anim
			if group.playing and anim then
				local p = math.min(1, (now - group.t0) / math.max(anim.duration, 0.001))
				shown = anim.from + (anim.to - anim.from) * p
			elseif group.held and anim then
				shown = anim.to
			end
		end
		return shown
	end
	frame.CreateAnimationGroup = function()
		local group = {}
		groups[#groups + 1] = group
		function group.CreateAnimation()
			local anim = { from = 0, to = 1, duration = 0 }
			function anim.SetFromAlpha(_, value) anim.from = value end
			function anim.SetToAlpha(_, value) anim.to = value end
			function anim.SetDuration(_, value) anim.duration = value end
			function anim.SetOrder() end
			group.anim = anim
			return anim
		end
		function group.SetToFinalAlpha(_, value) group.final = value end
		function group.Play()
			group.playing, group.held, group.t0 = true, false, GetTime()
		end
		function group.Stop() group.playing, group.held = false, false end
		function group.IsPlaying() return group.playing end
		function group.SetScript() end
		-- (Ends by itself: its alpha at its end, then held or not.)
		local gettime = group.Play
		function group.Play()
			gettime()
			local started = group.t0
			C_Timer.After(group.anim and group.anim.duration or 0, function()
				if group.playing and group.t0 == started then group.playing, group.held = false, group.final == true end
			end)
		end
		return group
	end
end
CreateFrame = function(...)
	local made = Create(...)
	made.CreateAnimationGroup = function(self, ...)
		if not rawget(made, "GetAlpha") then Animated(made) end
		return made.CreateAnimationGroup(self, ...)
	end
	local CreateFontString = made.CreateFontString
	made.CreateFontString = function(self, ...)
		local words = CreateFontString(self, ...)
		words.GetLeft, words.GetRight = function() end, function() end
		return words
	end
	return made
end
-- (Nor does it keep a frame's alpha: the card's own is given one that does.)
ns.Gains.Moving(false) -- (makes the card)
local card, alpha = ns.Gains.State().frame, 1
-- (A pretended action bar, the card's right end at its spot.)
UIParent.GetWidth = function() return 2000 end
card.GetRight = function() return (ns.Gains.Spot()) end
MainActionBar = { IsShown = function() return true end, IsVisible = function() return true end,
	GetEffectiveAlpha = function() return 1 end, GetEffectiveScale = function() return UIParent:GetEffectiveScale() end,
	GetLeft = function() return 700 end, GetRight = function() return 1200 end,
	GetBottom = function() return 0 end, GetTop = function() return 80 end }
card.SetAlpha = function(_, value) alpha = value end
card.GetAlpha = function() return alpha end
-- (Card Vision's page, with the Gains card on it, is made when first opened: made here as the game does.)
ns.MakeLazyPages("gainscardkit")
Check("a kit test", ns.TestKit.Has("gainscard") ~= nil)
ns.TestKitRun("gainscard full")
local looted, mailed = false, false
local purse = 5000
GetMoney = function() return purse end
-- (The stand-in's bags answer with stubs, which the mailbox's count can't add up: empty ones.)
C_Container.GetContainerNumSlots = function() return 0 end
for _ = 1, 200 do
	Advance(0.5)
	-- (Its last step waits for a loot: one, once it asks.)
	for _, line in ipairs(CinematicDB.gainsCardTestLog or {}) do
		-- (Its mail step waits for a mailbox with money in it.)
		if not mailed and line:find("asked: Open a mailbox", 1, true) then
			mailed = true
			Advance(1)
			wow.Fire("PLAYER_MONEY")
			wow.Fire("MAIL_SHOW")
			Advance(1)
			purse = purse + 116052
			wow.Fire("PLAYER_MONEY")
			Advance(1)
			-- (As Forever closes it: no MAIL_CLOSED, qf441.)
			wow.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
			wow.Fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 0)
		end
		if not looted and line:find(" loot: one real loot", 1, true) then
			looted = true
			Advance(1)
			wow.Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r.")
		end
	end
end
local done, bad, failed
for _, line in ipairs(CinematicDB.gainsCardTestLog or {}) do
	if os.getenv("KIT_LOG") then print("NOTE " .. line) end
	done = done or (line:find("DONE: ", 1, true) and line)
	bad = bad or ((line:find("Lua error", 1, true) or line:find("attempt to", 1, true)) and line)
	-- (The long step's picture against the screen: places the stand-in hasn't got.)
	if line:find("verdict FAIL", 1, true) and not line:find("verdict FAIL long: picture,", 1, true) then
		print("  kit: " .. line)
		failed = true
	end
end
Check("no Lua error", not bad, bad)
Check("no FAIL verdict", not failed)
local mailLine
for _, line in ipairs(CinematicDB.gainsCardTestLog or {}) do
	if line:find("from the mail came up on the card: Mail", 1, true) then mailLine = line end
end
Check("the mailbox step saw its money on the card", mailLine ~= nil and mailLine:find("PASS", 1, true) ~= nil, mailLine)
Check("ran to its DONE", done ~= nil, done)
print(fails == 0 and "all checks passed" or (fails .. " check(s) failed"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
