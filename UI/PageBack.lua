-- Mouse button 4 (the back thumb button) over the settings: the Cinematic page you were on before, as a browser's
-- back button (2026-12-29, the user). Again: one further back, to the first page of this visit. A page opened by
-- going back isn't a new step; closing the window forgets them.
-- A binding never runs over a frame, but GLOBAL_MOUSE_DOWN fires there (engine rule
-- forever.binding.mouse-button-over-frame), so your own key on button 4 is left as it is.
-- Not in a fight (a page pick then taints the left list), not with Shift, Ctrl or Alt, and not while a Keybinds
-- slot waits for its key (button 4 is the key then).
-- Cost: heard only while one of our pages shows (ns.HearPageBack, from Options.lua's own watch), one compare a
-- press; one look at the page shown a frame after a page change, no tables; at most KEEP names kept.
local _, ns = ...

local KEEP = 20
local trail = {} -- the pages of this visit, oldest first; the last is the one shown
ns.pageTrail = trail -- (the tests')

-- The Cinematic page's own places, which ns.OpenOptions has no names for.
local SETTINGS = { home = "settings:home", profile = "settings:profile", keys = "settings:keys", qol = "settings:qol",
	map = "settings:map", wheels = "settings:wheels" }
local VIEW = {}
for view, place in pairs(SETTINGS) do VIEW[place] = view end

-- The page on screen, as a name Open takes; nil with none of ours.
local function PageNow()
	local page = ns.HubPageNow and ns.HubPageNow()
	if page then return page end
	local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
	if main and main:IsVisible() then
		if main.favHost and main.favHost:IsVisible() then return "Favorites" end
		for view, frame in pairs(ns.settingsTab and ns.settingsTab.views or trail) do
			if SETTINGS[view] and frame:IsVisible() then return SETTINGS[view] end
		end
		return "overview"
	end
	for canvas in pairs(ns.shownSettingsCanvases) do
		if canvas ~= main and canvas.pageName and canvas:IsVisible() then return canvas.pageName end
	end
end
ns.SettingsPageNow = PageNow

local function Open(place)
	local view = VIEW[place]
	if place == "overview" then
		ns.OpenCineModeOverview()
	elseif view then
		ns.OpenCineModeSettings()
		local tab = ns.settingsTab
		local under = view == "qol" or view == "map" or view == "wheels"
		if tab and tab.views[view] and (not under or ns.ModuleLoaded("qol")) then tab.Show(view) end
	else
		ns.OpenOptions(place)
	end
end

local waiting
local function Note()
	waiting = false
	local page = PageNow()
	if not page or page == trail[#trail] then return end
	trail[#trail + 1] = page
	if #trail > KEEP then table.remove(trail, 1) end
end
-- A page may have changed: looked at a frame later, so the pages passed on the way to it don't count.
function ns.NotePage()
	if waiting then return end
	waiting = true
	C_Timer.After(0, Note)
end

-- A page with views of its own: back() goes one back, or gives false (not on screen, or at its first).
local inner = {}
function ns.OnPageInnerBack(back) inner[#inner + 1] = back end

-- One page back; false with none.
function ns.SettingsPageBack()
	if InCombatLockdown() then return false end
	if ns.PageInnerBack and ns.PageInnerBack() then return true end -- (a view inside the page: back to the page first)
	for _, back in ipairs(inner) do if back() then return true end end
	if #trail < 2 then return false end
	trail[#trail] = nil
	Open(trail[#trail])
	return true
end

-- (The settings window itself, not a window or menu of ours over it.)
local function OverSettings()
	local frame, panel = ns.MouseFocus(), SettingsPanel or InterfaceOptionsFrame
	while frame and panel do
		if frame == panel then return true end
		if not ns.Reachable(frame) then return false end -- (one that refuses our code: not ours to ask for its parent)
		frame = frame:GetParent()
	end
	return false
end

local ears = CreateFrame("Frame")
ns.pageBackEars = ears -- (the tests')
ears:SetScript("OnEvent", function(_, _, button)
	if button ~= "Button4" or IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then return end
	if ns.KeybindListening() or not OverSettings() then return end
	ns.SettingsPageBack()
end)

-- on: one of our pages shows; off: none (the window shut, or on a page that isn't ours: the steps kept then).
function ns.HearPageBack(on)
	if on then
		ears:RegisterEvent("GLOBAL_MOUSE_DOWN")
		ns.NotePage()
		return
	end
	ears:UnregisterEvent("GLOBAL_MOUSE_DOWN")
	local panel = SettingsPanel or InterfaceOptionsFrame
	if not (panel and ns.Flag(panel:IsShown())) then wipe(trail) end
end
