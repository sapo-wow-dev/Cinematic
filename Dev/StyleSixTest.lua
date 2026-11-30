-- /cine debug release6: one run checking the style revamp's release 6 in the
-- game (every Style page on the Look panel template) and the plate themes'
-- shapes. Each step opens what it shows, takes a screenshot (named in the
-- log) and logs what it found.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.styleSixLog. Steps:
--   1-7  each Style page opened (hands off): Unit Frames and Raid Frames
--        with their Default row's Look panel opened by its button; Personal
--        Resources, Tooltips, Chat Bubbles, Action Bars and Combat Text with
--        their panel on the page. Logged: the page shown, the panels
--        showing, their size and tabs (PASS: opened, a panel showing);
--   8    you close the settings window (the game won't let addons close it);
--   9-10 plate themes Emberforge (Chisel shape) and Silver Screen (Bevel),
--        CineMode off (the kit's) so plates show their bars: logged, each
--        plate's fill masks (ours or the game's), its ground, texture (PASS:
--        a plate shaped; SKIP: no plates near).
-- The plate theme is put back at the end, and at the next login if a
-- /reload cuts it short (the kit's undo). Dev copy only (CinematicDev.toc).
local _, ns = ...
local L = ns.L

local WAIT = 3 -- seconds after acting, before the screenshot

local function Plain(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.0f"):format(value) end
	return tostring(value)
end

-- Every frame under a frame (for a page's buttons).
local function Each(frame, fn, depth)
	depth = depth or 0
	if depth > 12 then return end
	for _, child in ipairs({ frame:GetChildren() }) do
		fn(child)
		Each(child, fn, depth + 1)
	end
end

-- A page opened, and for one with rows, its Default row's Look panel opened
-- by its button (as a click does). Gives whether it opened, and what it found.
local function OpenPage(r, pageName, rowPage)
	if InCombatLockdown() then return false, "in a fight: not opened" end
	local ok, err = pcall(ns.OpenOptions, pageName)
	if not ok then return false, "couldn't open: " .. tostring(err) end
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas(pageName)
	if not canvas then return false, "no page named " .. pageName end
	local clicked = 0
	if rowPage then
		Each(canvas, function(child)
			if clicked == 0 and child.searchLabel == L["Default"] and child.Click and child:IsShown()
				and child.GetScript and child:GetScript("OnClick") then
				local okClick, why = pcall(child.Click, child)
				clicked = okClick and 1 or -1
				if not okClick then r:Log("click error: " .. tostring(why)) end
			end
		end)
	end
	return canvas:IsVisible() and clicked ~= -1 and not (rowPage and clicked == 0),
		("opened, page shown %s, Default row's button %s"):format(tostring(canvas:IsVisible()),
		not rowPage and "-" or clicked == 1 and "clicked" or clicked == -1 and "errored" or "not found")
end

-- The Look panels showing now: their titles, sizes and tabs.
local function Panels()
	local seen = {}
	for _, each in ipairs(ns.LOOK_PANELS or {}) do
		local pop = each.pop
		if pop:IsVisible() then
			local tabs = 0
			Each(pop, function(child)
				if child.dot and child.line and child.text then tabs = tabs + 1 end
			end, 2)
			seen[#seen + 1] = ("'%s' %sx%s, %d tabs"):format(tostring(each.title), Plain(pop:GetWidth()),
				Plain(pop:GetHeight()), tabs)
		end
	end
	return #seen, #seen > 0 and table.concat(seen, "; ") or "none showing"
end

-- Each plate's bar: its fill's masks (ours: a plate theme's shape), ground and texture.
local function Plates()
	local lines, shaped, total = {}, 0, 0
	for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates() or {}) do
		local unitFrame = plate.UnitFrame
		local forbidden = plate.IsForbidden and plate:IsForbidden()
		local container = unitFrame and unitFrame.HealthBarsContainer
		local bar = unitFrame and ((container and container.healthBar) or unitFrame.healthBar)
		local fill = not forbidden and bar and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
		if fill then
			total = total + 1
			local count = fill.GetNumMaskTextures and fill:GetNumMaskTextures() or 0
			local ours = false
			for i = 1, (type(count) == "number" and count or 0) do
				local mask = fill:GetMaskTexture(i)
				if mask and mask.cineBarShape then ours = true end
			end
			if ours then shaped = shaped + 1 end
			if #lines < 4 then
				local okTex, texture = pcall(fill.GetTexture, fill)
				lines[#lines + 1] = ("masks %s (ours %s), texture %s, visible %s"):format(Plain(count), tostring(ours),
					okTex and Plain(texture) or "?", tostring(bar:IsVisible()))
			end
		end
	end
	return shaped, total, ("%d of %d plates shaped; %s"):format(shaped, total, table.concat(lines, " | "))
end

-- A page step's run (its step table: page, rowPage).
local function RunPage(r)
	local key, page, rowPage = r.step.key, r.step.page, r.step.rowPage
	local ok, opened = OpenPage(r, page, rowPage)
	r:Log(opened)
	r:Sleep(WAIT)
	local canvas = ns.SettingsPageCanvas and ns.SettingsPageCanvas(page)
	r:Shot(("step %s"):format(key), canvas and { behind = canvas } or nil)
	local count, found = Panels()
	r:Log(found)
	r:Verdict(ok and count > 0, ("%s: %s; panels %s"):format(page, opened, found))
end

-- A plate theme step's run (its step table: theme).
local function RunPlate(r)
	local key, theme = r.step.key, r.step.theme
	r:Set("plateTheme", theme)
	if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
	if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
	r:Log("plate theme " .. theme)
	r:Sleep(WAIT)
	r:Shot(("step %s"):format(key))
	local shaped, total, found = Plates()
	r:Log(found)
	if total == 0 then return r:Skip(theme .. ": no plates near to look at") end
	r:Verdict(shaped > 0, ("%s: %s"):format(theme, found))
end

ns.TestKit.Define({
	name = "release6",
	key = "styleSix",
	title = "Release 6 check",
	about = "every Style page on the Look panel template, and the plate themes' shapes",
	needs = "Somewhere calm out of a fight, where nameplates show (a town)",
	settings = { "plateTheme", "styleTheme" },
	files = { "Style/PlateHealthStyle.lua", "Style/PageShots.lua", "Options.lua" },
	setup = function()
		ns.MenuTestBackdrop("release6", true) -- (gone for the plate steps: the settings are closed)
	end,
	finish = function()
		ns.MenuTestBackdrop("release6", false)
	end,
	putBack = function()
		if ns.RefreshPlateHealthStyle then ns.RefreshPlateHealthStyle() end
		if ns.RefreshTargetArrows then ns.RefreshTargetArrows() end
		return "plates restyled"
	end,
	steps = {
		{ key = "unit", title = "Unit Frame Style opened, its Default row's Look panel beside it", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Unit Style", rowPage = true },
		{ key = "raid", title = "Raid Frame Style opened, its Default row's Look panel beside it", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Raid Style", rowPage = true },
		{ key = "prd", title = "Personal Resource Style opened, its Look tabs on the page", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Personal Style" },
		{ key = "tooltip", title = "Tooltip Style opened, its Look tabs on the page", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Tooltip Style" },
		{ key = "bubble", title = "Chat Bubble Style opened, its Look tabs on the page", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Bubble Style" },
		{ key = "action", title = "Action Bar Style opened, its Look tabs on the page", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Action Style" },
		{ key = "combattext", title = "Combat Text Style opened, its Look tabs on the page", seconds = WAIT + 4,
			handsOff = true, run = RunPage, page = "Combat Text Style" },
		{ key = "close", title = "the settings closed", run = function(r)
			local function Open()
				local panel = SettingsPanel or InterfaceOptionsFrame
				return panel and panel:IsShown()
			end
			if Open() then
				r:WaitFor("Close the settings window (Escape), and any Look panel beside it. Stand where nameplates show (a town).",
					{ check = function() return not Open() end })
			end
			r:Verdict(not Open(), "settings closed")
		end },
		{ key = "forge", title = "the Emberforge plate theme: a Chisel shape (cut corners) and a dark ground",
			seconds = WAIT + 4, handsOff = true, run = RunPlate, theme = "forge" },
		{ key = "reel", title = "the Silver Screen plate theme: a Bevel shape and a dark ground",
			seconds = WAIT + 4, handsOff = true, run = RunPlate, theme = "reel" },
	},
})
