-- Loads the addon in one language and writes every L[...] lookup that found
-- no translation (any time: file load, ADDON_LOADED's TranslateFields, login,
-- every settings page built). Run by Tools/offline/locale_english.py, one
-- language per process:
--   python -I Tools/offline/run.py Tools/offline/locale_english.lua <locale> <out file> [client]
local locale, out, client = arg[1], arg[2], arg[3] or "forever"
local seen = {}
-- luacheck: push ignore 111 112 113 121 122
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(wow, ns)
	GetLocale = function() return locale end
	InCombatLockdown = function() return false end
	-- (Locales.lua makes ns.L once: its lookups that miss are logged.)
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "L" and type(v) == "table" then
			setmetatable(v, { __index = function(_, key)
				if type(key) == "string" then seen[key] = true end
				return key
			end })
		end
		rawset(t, k, v)
	end })
	local _ = wow
end)
-- luacheck: pop
if ns.MakeLazyPages then pcall(ns.MakeLazyPages, "locale_english") end

-- The welcome window (Profiles/Welcome.lua's new one, Forever's and retail's):
-- its card and row tooltips are looked up only on hover, its page lines from a
-- table, the Shoulder Cam's question when its switch goes on, and its chat
-- line at the close, so none show above. Built as a new install sees it: the
-- agree page, then Agree (pages 1 and 2), every frame in it hovered on each
-- page, the Shoulder Cam switched on (its question), then closed. A failure
-- stops the run: a window left out would read as translated.
local W = ns.WelcomeForever
if W and W.Default then
	-- luacheck: push ignore 121 122
	C_EditMode = C_EditMode or {}
	C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
	C_ChatBubbles = C_ChatBubbles or {}
	C_ChatBubbles.GetAllChatBubbles = function() return {} end
	-- luacheck: pop
	ns.ShowPopup = function() end -- (its words are looked up as it's made)
	ns.AskModulesReload = function() return true end
	ns.Print = function() end
	local function Hover(frame, depth)
		if depth > 12 then return end
		for _, script in ipairs({ "OnEnter", "OnLeave" }) do
			local fn = frame.GetScript and frame:GetScript(script)
			if fn then
				local ok, err = pcall(fn, frame)
				if not ok then error("welcome: a hover failed: " .. tostring(err), 0) end
			end
		end
		if frame.GetChildren then
			for _, kid in ipairs({ frame:GetChildren() }) do Hover(kid, depth + 1) end
		end
	end
	W.Show()
	assert(W.Window() and W.Page() == 0, "welcome: the agree page didn't open (page " .. tostring(W.Page()) .. ")")
	Hover(W.Window(), 0)
	local agree = W.Buttons()
	assert(agree and agree:GetScript("OnClick"), "welcome: no Agree button")
	agree:GetScript("OnClick")(agree, "LeftButton")
	-- (Each row's words both ways: the gamepad UI on (the Shoulder Cam's
	-- paused line) and off, and the Shoulder Cam not agreed yet (its "asked
	-- to agree" line; Agree above agreed to it), so its question shows too
	-- as its switch goes on.)
	local pad = _G.InputUtil
	ns.db.shoulderCamNoticed = nil
	for _, on in ipairs({ true, false }) do
		rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return on end })
		for page = 1, 2 do
			W.ShowPage(page)
			Hover(W.Window(), 0)
		end
		for _, row in pairs(W.Rows()) do
			if row.Tip then row.Tip() end
		end
	end
	W.ShowPage(1)
	local shoulder = W.Rows().shoulder
	assert(shoulder and shoulder.control, "welcome: no Shoulder Cam row")
	assert(shoulder.control.usable and not shoulder.control.on, "welcome: the Shoulder Cam switch can't be turned on ("
		.. tostring(shoulder.control.usable) .. ", " .. tostring(shoulder.control.on) .. ")")
	shoulder.control:GetScript("OnClick")(shoulder.control, "LeftButton")
	rawset(_G, "InputUtil", pad)
	local window = W.Window()
	local close = window:GetScript("OnHide")
	window:SetScript("OnHide", nil)
	window:Hide()
	if close then close(window) end
end
local f = assert(io.open(out, "wb"))
for key in pairs(seen) do
	f:write((key:gsub("\\", "\\\\"):gsub("\n", "\\n")), "\n")
end
f:close()
