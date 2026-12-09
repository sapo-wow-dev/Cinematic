-- What waits for the welcome window (ns.AfterWelcome: the Addon Conflicts
-- window at login, Conflicts.lua) and when it runs, every state (the audit
-- kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-welcome-after-close.md):
--   python -I Tools/offline/run.py Tools/offline/welcomeaftermatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/welcomeaftermatrix.lua forever --base <ref>
-- The welcome window (Forever's and retail's) open or not when something asks
-- to wait for it; closed on the agree page (Not now, the X, Escape), page 1 or
-- page 2. Each cell: the waiting one ran now (the window wasn't open), ran
-- after the close, or never ran.
-- The rule (the checkup 2026-12-09; as the old window, which runs it on any
-- close): what waits for the window runs once it closes, however and wherever
-- it closes.
local client = arg and arg[1] or "forever"
local timers = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	rawset(_G, "InputUtil", { IsGamepadUIEnabled = function() return false end })
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
-- (The stand-in's Click does nothing: run OnClick, as welcomeforever.lua.)
wow.Methods.Click = function(self, button)
	local fn = self:GetScript("OnClick")
	if fn then fn(self, button or "LeftButton") end
end
ns.ShowPopup = function() end
ns.AskModulesReload = function() return true end
ns.Print = function() end
-- (As welcomeforever.lua's Load: what Agree's new-player start asks the game.)
-- luacheck: push ignore 111 112 113 121 122
C_EditMode = C_EditMode or {}
C_EditMode.GetLayouts = function() return { layouts = {}, activeLayout = 1 } end
C_ChatBubbles = C_ChatBubbles or {}
C_ChatBubbles.GetAllChatBubbles = function() return {} end
-- luacheck: pop
local W = ns.WelcomeForever

local function RunTimers()
	for _ = 1, 5 do
		local list = timers
		timers = {}
		if #list == 0 then return end
		for _, fn in ipairs(list) do pcall(fn) end
	end
end
-- (The stand-in's Hide may not run OnHide: run it once by hand, as welcomeforever.lua.)
local function Close()
	local window = W.Window()
	local ran = false
	local was = window:GetScript("OnHide")
	window:SetScript("OnHide", function(...) ran = true return was(...) end)
	window:Hide()
	if not ran then was(window) end
	window:SetScript("OnHide", was)
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "welcome-after",
	fixed = { client = client },
	dims = {
		{ "open", { "yes", "no" } },
		{ "page", { "agree", "1", "2" } },
	},
	cell = function(c)
		RunTimers()
		if W.Window() and W.Window():IsShown() then Close() end
		RunTimers()
		local ran = 0
		local function Waiting() ran = ran + 1 end
		if c.open == "no" then
			-- (Not open: the caller goes ahead now, as Conflicts.lua.)
			if not ns.AfterWelcome(Waiting) then Waiting() end
			return ran == 1 and "ran now" or ("ran " .. ran)
		end
		ns.db.gameSettingsNoticeSeen = nil
		local ok, err = pcall(W.Show)
		if not ok then return "error " .. tostring(err) end
		-- (The agree page first: the agree cells run before any Agree, a new
		-- install's window. Once agreed it opens on page 1.)
		if c.page == "agree" then
			if W.Page() ~= 0 then return "not on the agree page: " .. tostring(W.Page()) end
		else
			if W.Page() == 0 then
				local primary = W.Buttons()
				primary:Click() -- (Agree: page 1)
			end
			if W.Page() ~= 1 then return "Agree didn't reach page 1: " .. tostring(W.Page()) end
			if c.page == "2" then W.ShowPage(2) end
			if W.Page() ~= tonumber(c.page) then return "not on page " .. c.page end
		end
		if not ns.AfterWelcome(Waiting) then Waiting() end
		if ran > 0 then return "ran before the close" end
		Close()
		RunTimers()
		return ran == 1 and "ran after the close" or ran == 0 and "never ran" or ("ran " .. ran)
	end,
	pins = {
		{ "open=no", "ran now" },
		{ "open=yes", "ran after the close" },
	},
})
