-- FlareUI's own fader (the installed copy's Modules/Visibility.lua, run as it is) with our
-- own-alpha code (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/flaresyncreal.lua [forever|retail] [old | unreached] < /dev/null
-- (old: ns.perfOld.flareSync, the way before 2026-12-28. unreached: no walk over the frames, so its
-- fader isn't found: that way too. Both must show the trouble: a check that it's really off there.)
-- FlareUI steps each fade from frame:GetAlpha(), which has our share in it: a bar CineMode
-- hides and FlareUI wants shown never arrived, so its loop (and ours after it) ran every frame.
-- Each case: FlareUI wants a frame up, we hold it at a level, 3 seconds of frames, then we let go.
-- Two frames: the game's bar 2, and its own data bar (7.4.8), on a row of ours with a hook (B308).
-- Counts the frames on which FlareUI wrote the alpha in the last second (at rest: about 1 or 2,
-- its once-a-second look) and what's drawn. SKIP when FlareUI isn't installed.
-- Fix card: Tools/audits/2026-12-28-flareui-own-alpha-on-its-fades.md.
local client = arg and arg[1] or "forever"
local MODE = arg and arg[2] or "new"
local OLD = MODE == "old"
local BEFORE = MODE ~= "new" -- (the way before)
local ROOT = "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/FlareUI/"
local file = io.open(ROOT .. "Modules/Visibility.lua", "rb")
if not file then print("SKIP FlareUI isn't installed here") return end
file:close()

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- luacheck: push ignore 111 112 113 121 122 212
local now = 100
local flare = { modules = {}, L = setmetatable({}, { __index = function(_, k) return k end }) }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow)
	GetTime = function() return now end
end)
-- (Real hooks from here on: on a table's own function, or a frame's method.)
hooksecurefunc = function(target, name, hook)
	if type(target) ~= "table" then return end
	local orig = target[name]
	if type(orig) ~= "function" then return end
	rawset(target, name, function(...)
		local a, b, c = orig(...)
		hook(...)
		return a, b, c
	end)
end
canaccessvalue = function() return true end
tContains = function(list, value) for _, v in ipairs(list) do if v == value then return true end end return false end
IsMounted, UnitOnTaxi = function() return false end, function() return false end
UnitAffectingCombat = function() return false end
-- luacheck: pop
-- (Fields it puts on a frame, not there till it does.)
wow.absent = { FlareUI_FadeAlpha = true, FlareUI_HomeParent = true, FlareUI_Hidden = true, SafetyTick = true, UpdateScript = true }
ns.db.handleFrames, ns.db.handleAddonFrames = true, true
ns.MarkChatHolders = function() end

-- FlareUI's namespace as its Visibility.lua needs it: its Conditions and speeds, cut out of its Core.lua.
local core = assert(io.open(ROOT .. "Core.lua", "rb")):read("*a"):gsub("\r", "")
local at = core:find("ns.Conditions = {}", 1, true)
local stop = core:find("\nend\n", at, true)
assert(loadstring("local ns = ... " .. core:sub(at, stop + 4)))(flare)
at = core:find("local FADE_TIMES", 1, true)
stop = core:find("\nend\n", core:find("function ns.StagedFall", at, true), true)
assert(loadstring("local ns = ... " .. core:sub(at, stop + 4)))(flare)
flare.db = { profile = {
	visibility = { mouseToken = true, fadesMoved = true, pvpSplit = true, capsBar1Moved = true, elements = {}, groups = {} },
	actionbars = { enabled = true }, unitframes = {}, tweaks = {}, chat = {}, databar = { enabled = true } } }
flare.DataBar = { GetFrame = function() return rawget(_G, "FlareUI_DataBar") end }
flare.IsGamepadUI = function() return false end
flare.Chat = { SetChatFrameAlpha = function(_, window, alpha) window:SetAlpha(alpha) end }
flare.DamageMeter = { FadeSpeed = function() end, SetChatTabAlpha = function() end }
flare.FadeBlizzard = function() end
flare.HideFrameSecurely, flare.RawHide = function() end, function() end
local realStub = _G.LibStub
rawset(_G, "LibStub", setmetatable({}, { __call = function(_, name)
	if name == "FlareEditMode" then
		return { Defer = function() return false end, SettingType = setmetatable({}, { __index = function() return 1 end }),
			RegisterCallback = function() end, AddSystemSettings = function() end }
	end
	return { Embed = function(_, t) t.RegisterEvent = function() end end }
end }))
rawset(_G, "FlareUI", flare)
rawset(_G, "FlareUI_TrackerItem1", false) -- (the stand-in answers every name: our scanner counts these up)
for _, name in ipairs({ "MainActionBar", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6",
	"MultiBar7", "PetActionBar", "StanceBar", "MultiCastActionBarFrame", "BagsBar", "MicroMenuContainer", "MicroButtonAndBagsBar",
	"PossessActionBar", "CompactRaidFrameManager", "DamageMeter", "EssentialCooldownViewer", "UtilityCooldownViewer",
	"BuffIconCooldownViewer", "BuffBarCooldownViewer" }) do
	rawset(_G, name, false)
end
rawset(_G, "EditModeManagerFrame", false)
rawset(_G, "PlayerSpellsFrame", false)
rawset(_G, "QuickKeybindFrame", false)
rawset(_G, "SpellFlyout", false)
rawset(_G, "MultiCastFlyoutFrame", false)
local ticks = {}
local realTimer = _G.C_Timer
rawset(_G, "C_Timer", setmetatable({ NewTicker = function(every, fn) ticks[#ticks + 1] = { every = every, fn = fn, left = every } end,
	After = function() end }, { __index = realTimer }))
local V = assert(loadfile(ROOT .. "Modules/Visibility.lua"))
local madeFrom = #wow.frames
V("FlareUI", flare)
V = flare.Visibility
rawset(_G, "C_Timer", realTimer)
rawset(_G, "LibStub", realStub)
local fader
for i = madeFrom + 1, #wow.frames do
	if rawget(wow.frames[i], "UpdateScript") then fader = wow.frames[i] end
end
Check("its fader is a frame with its UpdateScript, groups, settled, shows and fading as fields",
	fader and type(fader.groups) == "table" and type(rawget(fader, "settled")) == "table"
	and type(rawget(fader, "shows")) == "table" and rawget(fader, "fading") == false)
ticks[#ticks + 1] = { every = 0.2, fn = fader.SafetyTick, left = 0.2 }

local writes = {}
local function Bar(name)
	local frame = CreateFrame("Frame", name, UIParent)
	frame._alpha = 1
	rawset(frame, "SetAlpha", function(self, alpha)
		self._alpha = alpha
		writes[#writes + 1] = alpha
	end)
	rawset(frame, "GetAlpha", function(self) return self._alpha end)
	rawset(frame, "actionButtons", {})
	return frame
end
local bars = { bar2 = Bar("MultiBarBottomLeft"), databar = Bar("FlareUI_DataBar") }
for name, frame in pairs({ MultiBarBottomLeft = bars.bar2, FlareUI_DataBar = bars.databar }) do rawset(_G, name, frame) end
if OLD then ns.perfOld = { flareSync = true } end
-- luacheck: push ignore 121
EnumerateFrames = function(after)
	if MODE == "unreached" then return nil end
	if not after then return wow.frames[1] end
	for i, frame in ipairs(wow.frames) do
		if frame == after then return wow.frames[i + 1] end
	end
end
-- luacheck: pop
wow.Fire("ADDON_LOADED", "FlareUI")
Check("its writes followed (new), or every frame checked (unreached)",
	(ns.syncEveryFrame or false) == (MODE == "unreached") and (ns.FlareSyncState ~= nil) == (MODE ~= "unreached"))
if arg and arg[3] then for _, w in ipairs(wow.warnings) do print("WARN " .. w) end end
pcall(ns.BuildManagedList)
local entries = {}
for key, frame in pairs(bars) do
	for _, each in ipairs(ns.managed) do if each.frame == frame then entries[key] = each end end
end
local bar, entry, KEY -- (the one looked at)
local function Pick(key) bar, entry, KEY = bars[key], entries[key], key end
Pick("bar2")
Check("the bar is ours to fade, its own alpha followed", entry and entry.ownAlpha)
Check("so is its data bar, on its own row", entries.databar and entries.databar.ownAlpha
	and entries.databar.group == "addon:flareDataBar", entries.databar and entries.databar.group)

-- A second of frames at 60 a second: FlareUI's loop and safety timer, then ours. Gives the frames
-- its fader was mid-fade on.
local DT = 1 / 60
local function Run(seconds)
	local busy = 0
	for _ = 1, math.floor(seconds / DT + 0.5) do
		now = now + DT
		for _, t in ipairs(ticks) do
			t.left = t.left - DT
			if t.left <= 0 then t.left = t.every t.fn() end
		end
		local script = fader:GetScript("OnUpdate")
		if script then script(fader, DT) end
		if script and fader.groups[KEY] and fader.settled[KEY] == nil then busy = busy + 1 end
		if ns.syncEveryFrame or OLD then
			ns.syncFromFrame = true
			ns.SyncOwnAlphas()
			ns.syncFromFrame = nil
		end
	end
	return busy
end
local function Hold(level)
	entry.alpha = level
	ns.SetEntryAlpha(entry, level)
end

for _, key in ipairs({ "bar2", "databar" }) do
Pick(key)
for _, speed in ipairs({ "instant", "fast", "slow" }) do
	for _, level in ipairs({ 0, 0.3 }) do
		local label = ("%s, %s, held at %.1f: "):format(key, speed, level)
		flare.db.profile.visibility.elements[KEY] = { show = "nocombat", group = 0, fadeIn = speed, fadeOut = speed }
		Hold(1)
		V:Refresh()
		Run(1.5)
		Check(label .. "up before we hide it", math.abs(bar._alpha - 1) < 0.01, bar._alpha)
		Hold(level)
		Run(2)
		local busy = Run(1)
		if BEFORE then
			Check(label .. "the old way: never settles", busy == 60, busy .. " of 60 frames mid-fade")
		else
			Check(label .. "FlareUI's fade settles", busy <= 6, busy .. " of 60 frames mid-fade")
		end
		if not BEFORE then
			Check(label .. "drawn at our level", math.abs(bar._alpha - level) < 0.01, ("%.3f"):format(bar._alpha))
			Check(label .. "its own alpha known as full", math.abs((entry.baseAlpha or 0) - 1) < 0.01,
				("%.3f"):format(entry.baseAlpha or -1))
		end
		Hold(1)
		if not BEFORE then
			Check(label .. "full the moment we let go", math.abs(bar._alpha - 1) < 0.01, ("%.3f"):format(bar._alpha))
		end
		Run(1.5)
		-- (Its own speeds are back: a fade of its own is still a fade.)
		V.inFight = true
		V.MarkAllDirty()
		Run(0.3)
		local mid = bar._alpha
		Run(1)
		Check(label .. "its own fade out still plays", speed ~= "slow" or (mid > 0.05 and mid < 0.95), ("%.2f"):format(mid))
		Check(label .. "and ends", bar._alpha < 0.01, bar._alpha)
		V.inFight = nil
		V.MarkAllDirty()
	end
end
end
-- Gone to hidden, or not, while we hold the bar at 0, then we let go: hidden it stays so, no flash till its
-- look a second later (B300).
if not BEFORE then
	dofile("Tools/offline/matrix.lua").Run({
		name = "flare-held-hide",
		fixed = { client = client },
		dims = { { "frame", { "bar2", "databar" } }, { "speed", { "instant", "fast", "slow" } }, { "wants", { "hidden", "shown" } } },
		cell = function(c)
			Pick(c.frame)
			flare.db.profile.visibility.elements[KEY] = { show = "nocombat", group = 0, fadeIn = c.speed, fadeOut = c.speed }
			V.inFight = nil
			Hold(1)
			V:Refresh()
			Run(2.5)
			Hold(0)
			Run(1.5)
			V.inFight = c.wants == "hidden" or nil
			V.MarkAllDirty()
			Run(1.5)
			local own = entry.baseAlpha or 1
			Hold(1)
			local top = bar._alpha
			for _ = 1, 90 do Run(1 / 60) top = math.max(top, bar._alpha) end
			V.inFight = nil
			V.MarkAllDirty()
			Run(2.5)
			return ("own %.1f, up to %.1f as we let go, then %.1f"):format(own, top, bar._alpha)
		end,
		pins = {
			{ "wants=hidden", "own 0.0, up to 0.0 as we let go, then 1.0" },
			{ "wants=shown", "own 1.0, up to 1.0 as we let go, then 1.0" },
		},
	})
end
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
