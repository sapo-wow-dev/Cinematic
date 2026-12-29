-- FlareUI's writes to the game's frames, and when we look at them (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-28-flareui-own-alpha-on-its-fades.md):
--   python -I Tools/offline/run.py Tools/offline/flaresyncmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/flaresyncmatrix.lua --base <ref>
-- Its real fader runs in flaresyncreal.lua (needs FlareUI installed); this one is a stand-in stepping the same way.
-- Each cell: who writes (its fader, Visibility:Refresh, the chat, the damage meter's own fade, a frame of nobody's
-- as the control), which way the frame goes, whether we hold it at 0.3, EllesmereUI loaded too or not. 2 seconds
-- of frames, written behind the hooks' back. The outcome:
--   drawn   what's on screen at the end
--   own     our record of the alpha FlareUI wants, at the end
--   flash   a frame drawn brighter than our share of what FlareUI wants
--   checks  in the last half second: "every frame" (all of them), "one" (only this frame), or "none"
local client = arg and arg[1] or "forever"
local now = 100
-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
end)
hooksecurefunc = function(target, name, hook)
	if type(target) ~= "table" or not rawget(target, "_real") then return end
	local orig = target[name]
	rawset(target, name, function(...)
		orig(...)
		hook(...)
	end)
end
EnumerateFrames = function(after)
	if not after then return wow.frames[1] end
	for i, frame in ipairs(wow.frames) do
		if frame == after then return wow.frames[i + 1] end
	end
end
-- luacheck: pop
rawset(_G, "FlareUI_TrackerItem1", false)
wow.absent = { FlareUI_FadeAlpha = true } -- (a field it puts on a frame, not there till it does)
ns.db.handleFrames = true
ns.MarkChatHolders = function() end

local SPEED = 0.2 -- (a fade's length)
local function Step(alpha, target, dt, time)
	local change = time > 0 and dt / time or 1
	return alpha < target and math.min(target, alpha + change) or math.max(target, alpha - change)
end
local fader = CreateFrame("Frame")
for key, value in pairs({ _real = true, groups = {}, shows = {}, settled = {}, updateTimer = 0, fading = false,
	SafetyTick = function() end }) do
	rawset(fader, key, value)
end
rawset(fader, "UpdateScript", function(self, dt)
	self.updateTimer = self.updateTimer + dt
	local check = self.updateTimer >= 0.05
	if not check and not self.fading then return end
	if check then self.updateTimer = 0 end
	local any = false
	for name, members in pairs(self.groups) do
		if self.settled[name] ~= self.shows[name] then
			local moving = false
			for _, data in ipairs(members) do
				local target = self.shows[name] and data.maxAlpha or data.minAlpha
				local alpha = data.frame:GetAlpha()
				if math.abs(alpha - target) > 0.005 then
					moving = true
					data.frame:SetAlpha(Step(alpha, target, dt, alpha < target and data.fadeIn or data.fadeOut))
				end
			end
			if moving then any = true self.settled[name] = nil else self.settled[name] = self.shows[name] end
		end
	end
	self.fading = any
end)
local visibility = { _real = true, Refresh = function(self) if self.job then self.job() end end }
local chat = { _real = true, SetChatFrameAlpha = function(_, window, alpha) window:SetAlpha(alpha) end }
local meterModule = { _real = true, FadeSpeed = function() end, SetChatTabAlpha = function() end }
rawset(_G, "FlareUI", { _real = true, Visibility = visibility, Chat = chat, DamageMeter = meterModule,
	FadeBlizzard = function() end, blizzardFades = {}, IsGamepadUI = function() return false end, db = { profile = {} } })

local before = #wow.frames
wow.Fire("ADDON_LOADED", "FlareUI")
local ours = {}
for i = before + 1, #wow.frames do ours[#ours + 1] = wow.frames[i] end
local flareEvery, flareAll = ns.syncEveryFrame, ns.syncAllFrames

local Matrix = dofile("Tools/offline/matrix.lua")
local count = 0
local DT, FRAMES, LAST = 1 / 60, 120, 30
Matrix.Run({
	name = "flare-sync",
	fixed = { client = client },
	dims = {
		{ "writer", { "fader", "refresh", "chat", "meter", "other" } },
		{ "goes", { "up", "down" } },
		{ "held", { "no", "yes" } },
		{ "eui", { "no", "yes" } },
	},
	cell = function(c)
		count = count + 1
		local name = "FlareSyncTile" .. count
		local tile = CreateFrame("Frame", name, UIParent)
		local from, target = 0, 1
		if c.goes == "down" then from, target = 1, 0 end
		tile._alpha = from
		tile.SetAlpha = function(self, alpha) self._alpha = alpha end
		tile.GetAlpha = function(self) return self._alpha end
		ns.FadeWithRow("party", "bars", { name }, true, false)
		if c.writer == "meter" then rawset(_G, "DamageMeter", tile) end
		pcall(ns.BuildManagedList)
		local entry
		for _, each in ipairs(ns.managed) do if each.frame == tile then entry = each end end
		if not entry or not entry.ownAlpha then return "not followed" end
		entry.baseAlpha, entry.applied = from, from
		local share = c.held == "yes" and 0.3 or 1
		entry.alpha = share
		ns.SetEntryAlpha(entry, share)
		ns.syncEveryFrame = flareEvery or c.eui == "yes" or nil
		ns.syncAllFrames = flareAll
		ns.syncFilter = c.eui == "yes" and ns.EllesmereEveryFrame or nil

		fader.groups, fader.shows, fader.settled, fader.fading = {}, {}, {}, false
		local meterRuns = c.writer == "meter"
		if c.writer == "fader" then
			fader.groups.g = { { frame = tile, minAlpha = 0, maxAlpha = 1, fadeIn = SPEED, fadeOut = SPEED } }
			fader.shows.g = target == 1
		elseif c.writer == "refresh" then
			visibility.job = function() tile:SetAlpha(target) end
		end
		local reads, own = 0, tile.GetAlpha
		tile.GetAlpha = function(self) reads = reads + 1 return own(self) end
		local chatAlpha, flash, all, one = from, false, 0, 0
		for i = 1, FRAMES do
			now = now + DT
			-- (FlareUI's writers.)
			if fader.groups.g then fader:UpdateScript(DT) end
			if c.writer == "refresh" and i == 10 then visibility:Refresh() end
			if c.writer == "chat" and chatAlpha ~= target then
				chatAlpha = Step(chatAlpha, target, DT, SPEED) -- (its own number, not read back)
				chat:SetChatFrameAlpha(tile, chatAlpha)
			end
			if c.writer == "other" and i == 10 then tile:SetAlpha(target) end
			local seen = reads
			if meterRuns then
				local alpha = own(tile)
				if math.abs(alpha - target) > 0.0001 then
					meterModule.FadeSpeed(nil, "fadeIn")
					tile:SetAlpha(Step(alpha, target, DT, SPEED))
				else
					meterRuns = false
				end
			end
			-- (Ours: the watch frame, then the tick's own check.)
			for _, frame in ipairs(ours) do
				local script = frame:IsShown() and frame:GetScript("OnUpdate")
				if script then script(frame, DT) end
			end
			if ns.syncEveryFrame then
				ns.syncFromFrame = true
				ns.SyncOwnAlphas()
				ns.syncFromFrame = nil
			end
			if i > FRAMES - LAST then
				if ns.syncEveryFrame and (ns.syncAllFrames or not ns.syncFilter) then all = all + 1
				elseif reads > seen or fader.fading then one = one + 1 end
			end
			if own(tile) > share + 0.005 then flash = true end
		end
		-- (The frames pass, as in game, for the control.)
		if c.writer == "other" then ns.SyncOwnAlphas() end
		visibility.job = nil
		ns.syncEveryFrame, ns.syncAllFrames, ns.syncFilter = nil, nil, nil
		fader.groups = {}
		return ("drawn=%.2f own=%.2f%s checks=%s"):format(own(tile), entry.baseAlpha or 1, flash and " FLASH" or "",
			all > LAST / 2 and "every frame" or (one > LAST / 2 and "one" or "none"))
	end,
	pins = {
		{ "goes=up held=no", "drawn=1.00 own=1.00 checks=none" },
		{ "goes=up held=yes", "drawn=0.30 own=1.00 checks=none" },
		{ "goes=down", "drawn=0.00 own=0.00 checks=none" },
		-- (A frame of nobody's we hold: seen by the frames pass, a moment late, as without FlareUI.)
		{ "writer=other goes=up held=yes", "drawn=0.30 own=1.00 FLASH checks=none" },
		-- (The meter steps from what it reads back too, in a loop we can't reach: held, it never arrives.
		-- As before; only that one frame is looked at now.)
		{ "writer=meter goes=up held=yes", "drawn=0.04 own=0.12 checks=one" },
	},
})
