-- The Cinema profile against the welcome window's new-player start (Profiles/Welcome.lua), each a fresh
-- install on the stand-in: every saved setting as the addon reads it (saved, else the default), compared.
--   welcome off  Agree, page 1 as it comes (Cinematic layout off)
--   welcome on   the same, then Cinematic layout switched on (Forever only: retail has no row)
--   Cinema       the built-in Cinema profile, picked
-- Prints what the layout switch changes (off -> on, with Cinema's value beside), then every setting where
-- Cinema differs from the welcome start (layout on where there's a row). A report, not a test: exit 0.
--   python -I Tools/offline/run.py Tools/offline/cinemavswelcome.lua [forever|retail] [full] < /dev/null
-- full: values printed whole (else cut at 160 characters).
-- luacheck: push ignore 111 112 113 121 122 212
local CLIENT = (arg and arg[1] == "retail") and "retail" or "forever"
local FULL = arg and arg[2] == "full"

local function Load()
	local ns, wow = dofile("Tools/offline/load.lua")(CLIENT, "CinematicDev.toc", function()
		rawset(_G, "CinematicDB", nil) -- (a fresh install)
		rawset(_G, "CinematicCharDB", nil)
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
		rawset(_G, "GamepadMode", nil)
	end)
	-- (What the welcome window asks the game, as welcomeforever.lua's Load.)
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	C_Texture = C_Texture or {}
	C_Texture.GetAtlasInfo = function() return { width = 44, height = 44 } end
	for _, m in ipairs({ "SetFrameStrata", "SetAtlas", "SetDesaturated", "SetAlpha", "SetVertexColor",
		"SetBackdropColor", "SetBackdropBorderColor", "SetBackdrop" }) do
		local was = wow.Methods[m]
		wow.Methods[m] = function(self, ...) if was then pcall(was, self, ...) end end
	end
	-- (The stand-in's Click does nothing: run OnClick.)
	wow.Methods.Click = function(self, button)
		local fn = self:GetScript("OnClick")
		if fn then fn(self, button or "LeftButton") end
	end
	InCombatLockdown = function() return false end
	ns.ShowPopup = function() end
	ns.AskModulesReload = function() return true end
	ns.Print = function() end
	return ns
end

-- (Bookkeeping, not settings: left out. log: the session's own lines.)
local SKIP = { profiles = true, profileNotes = true, profileIcons = true, activeProfile = true,
	profileChosen = true, gameSettingsNoticeSeen = true, shoulderCamNoticed = true, log = true }
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. Ser(v[k]) end
	return "{" .. table.concat(out, ",") .. "}"
end
local function Snap(ns)
	local snap, keys = {}, {}
	for k in pairs(ns.DEFAULTS) do keys[k] = true end
	for k in pairs(ns.db) do keys[k] = true end
	for k in pairs(keys) do
		if not SKIP[k] then
			local v = ns.db[k]
			if v == nil then v = ns.DEFAULTS[k] end
			snap[k] = Ser(v)
		end
	end
	return snap, ns.ActiveProfile()
end

local off, on, offName
do
	local ns = Load()
	local W = ns.WelcomeForever
	W.Show()
	if W.Page() == 0 then (W.Buttons()):Click() end -- (Agree)
	assert(W.Page() == 1, "the welcome window isn't on page 1")
	off, offName = Snap(ns)
	local row = W.Rows().layout
	if row then
		row.control:Click()
		on = Snap(ns)
	end
end
local cinema
do
	local ns = Load()
	ns.db.profileChosen = true
	ns.db.gameSettingsNoticeSeen = true
	ns.SetProfile("Cinema")
	assert(ns.ActiveProfile() == "Cinema", "Cinema wasn't picked")
	cinema = Snap(ns)
end

print(("== %s (welcome start on %q; layout row: %s)"):format(CLIENT, tostring(offName), on and "yes" or "none"))
local all = {}
for _, snap in ipairs({ off, on or {}, cinema }) do for k in pairs(snap) do all[k] = true end end
local list = {}
for k in pairs(all) do list[#list + 1] = k end
table.sort(list)
local function Cut(s)
	s = s or "nil"
	return (not FULL and #s > 160) and s:sub(1, 157) .. "..." or s
end
local nLayout, nCinema = 0, 0
print("-- the layout switch changes (off -> on), and Cinema's value:")
if on then
	for _, k in ipairs(list) do
		if off[k] ~= on[k] then
			nLayout = nLayout + 1
			print(("%s\n    off:    %s\n    on:     %s\n    Cinema: %s"):format(k, Cut(off[k]), Cut(on[k]), Cut(cinema[k])))
		end
	end
end
print("-- Cinema differs from the welcome start (layout " .. (on and "on" or "off, no row") .. "):")
local ref = on or off
for _, k in ipairs(list) do
	if ref[k] ~= cinema[k] then
		nCinema = nCinema + 1
		print(("%s\n    welcome: %s\n    Cinema:  %s"):format(k, Cut(ref[k]), Cut(cinema[k])))
	end
end
print(("== %s: %d settings the layout switch changes, %d where Cinema differs"):format(CLIENT, nLayout, nCinema))
-- luacheck: pop
