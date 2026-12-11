-- Does /cine find <id> land on its control? Outside the game, for the
-- /support skill's find_ids.py (--check, on by default): each id is run
-- through the real ns.FindSetting, as the slash command does, its timers run,
-- and what it glowed is checked. From the repo root:
--
--   python -I Tools/offline/run.py Tools/offline/findcheck.lua <client> <toc> <id> [id...]
--
-- Prints one tab-separated line per id: "find", the id, a verdict, what
-- /cine find printed (its text and page), and what the glow sits on:
--   ok      the id's own control, its page open, everything above it shown
--   hidden  the glow's target or one of its parents is hidden (a closed
--           tab, a dropped header): the player sees nothing glow
--   noglow  the page opened but nothing glowed
--   fuzzy   the id isn't one /cine find takes: its words were searched
--           instead, and it landed on whatever matched
--   none    /cine find says nothing matches
-- (The stand-in has no layout: "ok" is shown-ness, not on-screen position.
-- The in-game proof is /cine debug findtabs <id>.)
--
-- The id "all": every id /cine find takes (ns.FindableIds), each found from
-- where the last left the settings, then a count per verdict and every one
-- not ok. "all:<start>" also opens the settings at a page first, each time
-- (all:Style General: from the Style hub, the user's 2026-12-10 case).
--
-- The game's Settings window is stood in (2026-12-10): each page a category,
-- OpenToCategory showing its page and hiding the last, as the game's
-- SelectCategory; a frame shown or hidden runs its OnShow / OnHide and its
-- shown children's, as the game's. Before, the stand-in's Settings did
-- nothing, every page stayed hidden and every id read "hidden".

local client, toc = arg[1] or "forever", arg[2] or "Cinematic.toc"
local ids = {}
for i = 3, #arg do ids[#ids + 1] = arg[i] end

-- (The window: a panel holding the page shown. "@close" hides the panel, the
-- page staying its current one, as the game's. "@pad": Forever's gamepad UI
-- from then on, engine rule forever.gamepad.opentocategory-bounces-back:
-- opened shut, the game's first line comes up before the asked one; and
-- after any pick, the line that was current is picked again.)
local categories, current, panel, settingsCanvas = {}, nil, nil, nil
local gamepad = false
local firing = false -- (OnShow / OnHide run: only once loaded, the load as it was)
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
		if current then current.frame:Hide() end
		current = category
		category.frame:SetParent(settingsCanvas)
		category.frame:Show()
	end
	local firstLine -- (the game's own first page, Controls: a frame of its own)
	_G.Settings = setmetatable({
		RegisterCanvasLayoutCategory = function(frame, name) return Category(frame, name) end,
		RegisterCanvasLayoutSubcategory = function(_, frame, name) return Category(frame, name) end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function(id)
			local category = type(id) == "table" and id or categories[id]
			if not category then return end
			panel = panel or wow.CreateFrame("Frame", "SettingsPanelStandIn")
			settingsCanvas = settingsCanvas or wow.CreateFrame("Frame", "SettingsCanvasStandIn", panel)
			local old, shut = current, not panel:IsShown()
			panel:Show()
			if gamepad and shut then
				firstLine = firstLine or { frame = wow.CreateFrame("Frame", "ControlsStandIn"), name = "Controls" }
				Select(firstLine)
			end
			Select(category)
			if gamepad and old then Select(old) end
		end,
	}, { __index = function() return wow.Stub end })
end

local ns, wow = dofile("Tools/offline/load.lua")(client, toc, StandInSettings)

-- Timers run (ShowMatch glows after C_Timer.After), anchors kept, and
-- IsVisible as the game's: shown, and every parent shown.
local queue = {}
C_Timer.After = function(_, fn) queue[#queue + 1] = fn end -- luacheck: ignore 122 (the stand-in's timer)
local function RunTimers()
	for _ = 1, 10 do
		local now = queue
		if #now == 0 then return end
		queue = {}
		for _, fn in ipairs(now) do pcall(fn) end
	end
end
local Methods = wow.Methods
local setPoint = Methods.SetPoint
Methods.SetPoint = function(self, point, relative, ...)
	self._anchors = self._anchors or {}
	if type(relative) == "table" then self._anchors[point] = relative end
	if setPoint then return setPoint(self, point, relative, ...) end
end
Methods.ClearAllPoints = function(self) self._anchors = {} end
local function Visible(frame)
	while frame do
		if frame._shown == false then return false end
		frame = frame._parent
	end
	return true
end
Methods.IsVisible = function(self) return Visible(self) end
-- (In sight for the verdict: as Visible, past a frame of search markers
-- (Studio.lua's editor: hidden by design, the glow over the editor they
-- cover, its row flashed). The first frame that hides it, nil: none.)
local function Hider(frame)
	local depth = 0
	while frame do
		if frame._shown == false and not frame.searchMarkers then return frame, depth end
		frame, depth = frame._parent, depth + 1
	end
end
local function InSight(frame) return Hider(frame) == nil end
-- (Shown or hidden: its OnShow / OnHide and its shown children's, top down,
-- when that changed what's in sight, as the game's. A script's error said.)
local function Fire(frame, script)
	local fn = frame._scripts and frame._scripts[script]
	if fn then
		local ok, err = pcall(fn, frame)
		if not ok then print(("script\t%s\t%s"):format(script, tostring(err))) end
	end
	for _, child in ipairs(frame._children or {}) do
		if child._shown ~= false then Fire(child, script) end
	end
end
local show, hide = Methods.Show, Methods.Hide
Methods.Show = function(self)
	local was = firing and Visible(self)
	show(self)
	if firing and not was and Visible(self) then Fire(self, "OnShow") end
end
Methods.Hide = function(self)
	local was = firing and Visible(self)
	hide(self)
	if was then Fire(self, "OnHide") end
end
Methods.SetShown = function(self, shown)
	if shown then self:Show() else self:Hide() end
end
-- (A button's Click runs its OnClick, as the game's: a folder tab or a Look
-- box's tab picked by /cine find. The stand-in's did nothing.)
Methods.Click = function(self, button)
	local fn = self:GetScript("OnClick")
	if fn then fn(self, button or "LeftButton") end
end


local function Describe(frame)
	if not frame then return "nothing" end
	local label = frame.searchLabel or (frame.GetText and frame:GetText()) or frame.switchPage
	if type(label) == "table" and label.GetText then label = label:GetText() end
	return ("%s%s"):format(frame._kind or "?", label and (" \"" .. tostring(label) .. "\"") or "")
end

-- (No spell names on the stand-in: its catch-all answer is a table, and a
-- spell row's Refresh formats it as a name, an error the sweep stopped at.)
_G.C_Spell = setmetatable({ GetSpellInfo = function() return nil end }, { __index = function() return wow.Stub end })
_G.GetSpellInfo = function() return nil end
-- (Nor a clock: the catch-all's one answer left the tint's minute nil, and
-- every find after the Atmosphere page showed errored in its Refresh.)
_G.GetGameTime = function() return 12, 0 end

ns.MakeLazyPages("findcheck")
firing = true
-- (The index once: each id's frame stays the same frame. Built per id, twice
-- with /cine find's own, the sweep took minutes.)
local keyed = ns.FindableIds()
-- ("all", or "all:<start>": every id /cine find takes, sorted.)
local start
if ids[1] and ids[1]:find("^all") then
	start = ids[1]:match("^all:(.+)$")
	ids = { all = true }
	for id in pairs(keyed) do ids[#ids + 1] = id end
	table.sort(ids)
end
local counts, bad = {}, {}
-- (An id "@<page>": the settings opened at that page before the next id, as
-- a player sitting there; "@close": the window shut; "@pad": the gamepad
-- UI's opens from then on, as the stand-in's Settings says.)
local function Before(where)
	if where == "close" then
		if panel then panel:Hide() end
	elseif where == "pad" then
		gamepad = true
	else
		local ok, err = pcall(ns.OpenOptions, where)
		if not ok then print("open\t" .. where .. "\t" .. tostring(err)) end
	end
	RunTimers()
end
local function Check(id)
	local gate = ns.DEFAULTS[id] ~= nil or id:find("^row:") or id:find("^cvar:") or id:find("^tabOn:")
		or (ns.MarkRowDefault and ns.MarkRowDefault(id) ~= nil) or (ns.PageSwitchOf and ns.PageSwitchOf(id))
	local entry = keyed[id]
	local ok, text, page = pcall(ns.FindSetting, id)
	RunTimers()
	local verdict, target
	if not ok then
		verdict, text = "error", tostring(text)
	elseif not text then
		verdict = "none"
	elseif not (gate and entry) then
		verdict = "fuzzy"
	else
		local glow = entry.page.canvas and entry.page.canvas.searchGlow
		target = glow and glow._anchors and glow._anchors.TOP
		if not (glow and glow._shown) then
			verdict = "noglow"
			-- (Why: its switch's frame, that frame's tab and its header, shown or not.)
			local host = entry.switchHost
			local function TabFor(frame)
				if frame.containerHost == host then return frame end
				for _, child in ipairs({ frame:GetChildren() }) do
					local found = TabFor(child)
					if found then return found end
				end
			end
			local tab = host and entry.page.canvas and TabFor(entry.page.canvas)
			local header = entry.pageSwitch and entry.pageSwitch.header
			text = ("%s; host %s shown %s, its tab %s shown %s, header %s shown %s"):format(tostring(text),
				host and Describe(host) or "none", tostring(host and host:IsVisible()),
				tab and Describe(tab) or "none", tostring(tab and tab:IsVisible()),
				header and Describe(header) or "none", tostring(header and header:IsVisible()))
		elseif not InSight(target) then
			verdict = "hidden"
		else
			verdict = "ok"
		end
		if glow then glow:Hide() end
	end
	local line = ("find\t%s\t%s\t%s (%s)\t%s"):format(id, verdict, tostring(text), tostring(page),
		target and (Describe(target) .. (InSight(target) and "" or
			(", hidden at " .. Describe((Hider(target))) .. " " .. tostring(select(2, Hider(target)))
			.. " up, " .. tostring((Hider(target))._name)))) or "-")
	counts[verdict] = (counts[verdict] or 0) + 1
	if verdict ~= "ok" then bad[#bad + 1] = line end
	if not (ids.all or start) then print(line) end
end
for _, id in ipairs(ids) do
	if start then Before(start) end
	local where = id:match("^@(.+)$")
	if where then Before(where) else Check(id) end
end
if ids.all or start then
	local names = {}
	for verdict, count in pairs(counts) do names[#names + 1] = verdict .. " " .. count end
	table.sort(names)
	print(("findall\t%d ids\t%s"):format(#ids, table.concat(names, ", ")))
	for _, line in ipairs(bad) do print(line) end
end
