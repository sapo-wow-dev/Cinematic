-- Clicks on Gamepad: the Mouse Look key pressed in a fight (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-27-mouse-look-refused.md, B238):
--   python -I Tools/offline/run.py Tools/offline/padrefusedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/padrefusedmatrix.lua forever --base <ref>
-- Mouse Look on or off as the fight starts, Cinematic stopped in it (/cine panic) or not, the key pressed once or twice.
-- Each cell: the right button's job in the fight, and after it. The rule: after the fight it's ours only while Mouse Look
-- is on (in it, the secure key has turned it already and only a press can change it).
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local looking, fight, stopped, now = false, false, false, 1000
local override, owner, registered = {}, {}, nil
local attributes = setmetatable({}, { __mode = "k" })
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(stand)
	stand.Methods.SetAttribute = function(self, name, value)
		attributes[self] = attributes[self] or {}
		attributes[self][name] = value
	end
	stand.Methods.GetAttribute = function(self, name) return attributes[self] and attributes[self][name] end
	IsMouselooking = function() return looking end
	MouselookStart = function() looking = true end
	MouselookStop = function() looking = false end
	SetMouselookOverrideBinding = function() end
	IsMouseButtonDown = function() return false end
	IsAnyBagOpen = function() return false end
	GetUIPanel = function() return nil end
	UnitOnTaxi = function() return false end
	SpellIsTargeting = function() return false end
	GetCursorInfo = function() return nil end
	StaticPopup_IsAnyDialogShown = function() return false end
	Menu = { GetManager = function() return { IsAnyMenuOpen = function() return false end } end }
end)
GetTime = function() return now end
InCombatLockdown = function() return fight end
ns.Print = function() end
ns.IsChatActive = function() return false end
ns.IsSuspended = function() return stopped end
local db = ns.db
db.profileChosen, db.offUntilPicked, db.cameraModes, db.shoulderCam = true, nil, true, true
ns.lastCinematic, db.shoulderCamNoticed = true, true
db[ns.MOUSE_LOOK_TAB_KEY] = true
local handles, refs = setmetatable({}, { __mode = "k" }), {}
local function RunSnippet(frame, body)
	local handle = handles[frame]
	if not handle then
		handle = {
			GetAttribute = function(_, name) return frame:GetAttribute(name) end,
			SetAttribute = function(_, name, value) frame:SetAttribute(name, value) end,
			RunAttribute = function(_, name) RunSnippet(frame, frame:GetAttribute(name)) end,
			ClearBindings = function() override.BUTTON2 = nil end,
			SetBindingClick = function(_, _, key, name) override[key] = "CLICK " .. name end,
			SetBinding = function(_, _, key, what) override[key] = what end,
			GetFrameRef = function(_, name) return handles[refs[frame][name]] end,
			CallMethod = function(_, name, ...) frame[name](frame, ...) end,
		}
		handles[frame] = handle
	end
	if body then setfenv(assert(loadstring(body)), { self = handle })() end
end
wow.Methods.Execute = function(self, body)
	assert(not fight, "Execute in a fight")
	RunSnippet(self, body)
end
wow.Methods.SetFrameRef = function(self, name, frame)
	refs[self] = refs[self] or {}
	refs[self][name] = frame
	RunSnippet(frame, nil)
end
GetBindingKey = function(name) if name == "CINEMATIC_MOUSELOOK" then return "NUMPAD5" end end
SetOverrideBindingClick = function(frame, _, key, name)
	assert(not fight, "a binding set in a fight")
	override[key], owner[key] = "CLICK " .. name, frame
end
ClearOverrideBindings = function(frame)
	assert(not fight, "a binding cleared in a fight")
	for key, of in pairs(owner) do if of == frame then override[key], owner[key] = nil, nil end end
end
RegisterStateDriver = function(frame) registered = frame end
UnregisterStateDriver = function() registered = nil end
local function Press()
	if override.NUMPAD5 then
		RunSnippet(_G.CinematicMouseLookKey, _G.CinematicMouseLookKey:GetAttribute("_onclick"))
	else
		Cinematic_ToggleMouseLook()
	end
	now = now + 1
end
local function Right() return override.BUTTON2 and "ours" or "game" end
db.mouseLookClicks = "pad"
ns.MouseLookApply()
assert(registered and override.NUMPAD5, "the secure key armed")
-- luacheck: pop

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "pad-refused",
	fixed = { client = client },
	dims = {
		{ "start", { "off", "on" } },
		{ "stopped", { "no", "yes" } },
		{ "press", { "1", "2" } },
	},
	cell = function(c)
		fight, stopped, looking = false, false, false
		if ns.MouseLookWanted() then Press() end
		wow.Fire("PLAYER_REGEN_ENABLED")
		ns.MouseLookApply()
		if c.start == "on" then Press() end
		wow.Fire("PLAYER_REGEN_DISABLED")
		fight = true
		if c.stopped == "yes" then
			ns.MouseLookSet(false) -- (as the stop's own look does, a moment after)
			stopped = true
		end
		for _ = 1, tonumber(c.press) do Press() end
		local during = Right()
		fight = false
		wow.Fire("PLAYER_REGEN_ENABLED")
		return ("fight=%s after=%s"):format(during, Right())
	end,
	pins = {
		{ "stopped=no start=off press=1", "fight=ours after=ours" },
		{ "stopped=no start=off press=2", "fight=game after=game" },
		{ "stopped=no start=on press=1", "fight=game after=game" },
		{ "stopped=no start=on press=2", "fight=ours after=ours" },
		-- Stopped: the button's the game's once the fight's over, whatever the key did in it.
		{ "stopped=yes start=off press=1", "fight=ours after=game" },
		{ "stopped=yes start=off press=2", "fight=game after=game" },
		{ "stopped=yes start=on press=1", "fight=game after=game" },
		{ "stopped=yes start=on press=2", "fight=ours after=game" },
	},
})
