-- /cine find's looks after it opens a page (Options.lua's ShowMatch: Shown
-- and PlaceInner; fix card Tools/audits/2026-12-10-find-reopen-shut.md):
-- for ~3 s it looks again every 0.1 s, opening the settings again (once) if
-- its page isn't shown (Forever's gamepad UI hides it on the way), and
-- scrolling every list between the control and the page's scroll to it.
-- The audit kit's matrix (Tools/offline/matrix.lua), one load per client:
--   python -I Tools/offline/run.py Tools/offline/findshowmatrix.lua forever < /dev/null
--   python -I Tools/audit.py diff Tools/offline/findshowmatrix.lua forever --base <ref>
-- On findcheck.lua's stand-in Settings window (a panel, each page a category):
--   close   none    the window stays open
--           shut    the player shuts it after the first look saw it shown
--           bounce  the page hidden before the first look (the gamepad UI's)
--   combat  no / yes (InCombatLockdown: never opened again)
--   place   scroll   the control in the page's scroll (its content)
--           outside  on the page's canvas, outside its scroll (a header's
--                    row), the Settings window's own canvas a ScrollFrame of
--                    the game's (scrolled 50 down, a control above its view)
-- Each cell: "open" / "shut" (the window at the end), and "game list kept" /
-- "game list scrolled" (the game's ScrollFrame over the page).

local client = arg and arg[1] or "forever"
local categories, current, panel, settingsCanvas = {}, nil, nil, nil
local gameScrolls = 0
local Bounce -- (the gamepad UI's: the game's first line picked, ours hidden)
local function StandInSettings(wow)
	local function Category(frame, name)
		local category = { frame = frame, name = name, id = #categories + 1 }
		function category.GetID(self) return self.id end
		function category.GetName(self) return self.name end
		categories[category.id] = category
		return category
	end
	local function Select(category)
		if category == current then return end
		-- (OnHide and OnShow run as the game's window runs them: a hub's
		-- shortcut line takes the hub's frame in its OnShow, Options.lua's
		-- AddBandShortcuts. Since 5a57ca8b Action Style sits under the Interface
		-- hub, and without them its page read hidden. Checkup 2026-12-11.)
		if current then
			current.frame:Hide()
			local onHide = current.frame:GetScript("OnHide")
			if onHide then onHide(current.frame) end
		end
		current = category
		category.frame:SetParent(settingsCanvas)
		category.frame:Show()
		local onShow = category.frame:GetScript("OnShow")
		if onShow then onShow(category.frame) end
	end
	local firstLine
	Bounce = function()
		firstLine = firstLine or { frame = wow.CreateFrame("Frame", "ControlsStandIn"), name = "Controls" }
		Select(firstLine)
	end
	_G.Settings = setmetatable({
		RegisterCanvasLayoutCategory = function(frame, name) return Category(frame, name) end,
		RegisterCanvasLayoutSubcategory = function(_, frame, name) return Category(frame, name) end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function(id)
			local category = type(id) == "table" and id or categories[id]
			if not category then return end
			panel = panel or wow.CreateFrame("Frame", "SettingsPanelStandIn")
			if not settingsCanvas then
				-- (The game's own list over the page: a ScrollFrame, 50 down.)
				settingsCanvas = wow.CreateFrame("Frame", "SettingsCanvasStandIn", panel)
				rawset(settingsCanvas, "GetObjectType", function() return "ScrollFrame" end)
				rawset(settingsCanvas, "GetScrollChild", function() return nil end)
				rawset(settingsCanvas, "GetTop", function() return 800 end)
				rawset(settingsCanvas, "GetBottom", function() return 100 end)
				rawset(settingsCanvas, "GetVerticalScrollRange", function() return 200 end)
				rawset(settingsCanvas, "GetVerticalScroll", function() return 50 end)
				rawset(settingsCanvas, "SetVerticalScroll", function() gameScrolls = gameScrolls + 1 end)
			end
			panel:Show()
			Select(category)
		end,
	}, { __index = function() return wow.Stub end })
end

local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", StandInSettings)

local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122 (the stand-in's timer)
local combat = false
InCombatLockdown = function() return combat end -- luacheck: ignore 121
local Methods = wow.Methods
local function Visible(frame)
	while frame do
		if frame._shown == false then return false end
		frame = frame._parent
	end
	return true
end
Methods.IsVisible = function(self) return Visible(self) end
Methods.SetShown = function(self, shown)
	if shown then self:Show() else self:Hide() end
end
Methods.Click = function(self, button)
	local fn = self:GetScript("OnClick")
	if fn then fn(self, button or "LeftButton") end
end
_G.C_Spell = setmetatable({ GetSpellInfo = function() return nil end }, { __index = function() return wow.Stub end })
_G.GetSpellInfo = function() return nil end
_G.GetGameTime = function() return 12, 0 end
ns.MakeLazyPages("findshow")

-- A page /cine find opens: the first findable id's (sorted) with a control of
-- its own, on a page with a scroll.
local page
do
	local keyed, ids = ns.FindableIds(), {}
	for id, entry in pairs(keyed) do
		if entry.edges and not entry.pageSwitch and entry.page and entry.page.canvas
			and entry.page.canvas.scroll and entry.page.canvas.content then
			ids[#ids + 1] = id
		end
	end
	table.sort(ids)
	page = ids[1] and keyed[ids[1]].page
end

local controls = {}
local function Control(place)
	if controls[place] then return controls[place] end
	local canvas = page.canvas
	local control = wow.CreateFrame("Frame", nil, place == "scroll" and canvas.content or canvas)
	rawset(control, "GetTop", function() return 900 end) -- (above the game's list's view: it would scroll)
	rawset(control, "GetBottom", function() return 880 end)
	controls[place] = control
	return control
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "find-show",
	fixed = { client = client, page = tostring(page and page.key) },
	dims = {
		{ "close", { "none", "shut", "bounce" } },
		{ "combat", { "no", "yes" } },
		{ "place", { "scroll", "outside" } },
	},
	cell = function(c)
		if not page then return "no page" end
		if panel then panel:Hide() end
		queue, gameScrolls, combat = {}, 0, false
		local control = Control(c.place)
		ns.ShowSearchMatch({ page = page, edges = { top = control, bottom = control } })
		combat = c.combat == "yes"
		if c.close == "bounce" then Bounce() end
		for look = 1, 40 do
			local now = queue
			if #now == 0 then break end
			queue = {}
			for _, fn in ipairs(now) do pcall(fn) end
			if look == 1 and c.close == "shut" then panel:Hide() end
		end
		combat = false
		local open = panel and Visible(page.canvas) and "open" or "shut"
		return open .. ", game list " .. (gameScrolls > 0 and "scrolled" or "kept")
	end,
	pins = {
		-- (Left open: open; shut by the player once seen: stays shut. The
		-- game's list over the page is never scrolled.)
		{ "", "open, game list kept" },
		{ "close=shut", "shut, game list kept" },
		-- (Hidden before it was ever seen (the gamepad's): opened again, once;
		-- in a fight never.)
		{ "close=bounce combat=yes", "shut, game list kept" },
	},
})
