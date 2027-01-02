-- Cinematic: the Addons page (Interface > Addons, shipped 2026-12-23): ONE page to
-- manage other addons. A list of every installed addon (loaded or off) with what to do
-- about each, and one detail view per addon with Frames, Conflicts and Links tabs.
-- It holds no settings of its own: the Frames tab's rows are the Loaded page's rows
-- (ns.GridRow), the Conflicts tab's picks are Conflicts.lua's, the Links tab's picks are
-- FrameLinks.lua's. Find frames is a third view of this page (Smart Find, Hover Find, a name search and
-- what they found, with Load); the older parts (Scan frames, Support files, All frames,
-- Custom Support, Links, Conflicts, Not running) are under the list's More: they open by name, with
-- "< Addons" back. With the Support Lab (dev copy: Dev/SupportLabPage.lua) Add frames / Test
-- open its screens (Learn, Result, Ask, Compare, Proof) on this same page.
-- The mock: Tools/addons-page-mock.html. The plan: Tools/addon-support-2-plan.md.
-- Cost: nothing until the part is opened. The addon list is read once per refresh
-- (AP.Installed); rows are a pool made once; a detail view's grid rows are made the first
-- time that addon is opened and kept.
local _, ns = ...
local AP = {}
ns.AddonsPage = AP
local L = ns.L
local BACK = "< " .. L["Addons"]

local MAXROWS = 40 -- addons listed, the rest counted (the search narrows)
local ROW_H = 44
local GOLD = { 1, 0.82, 0, 1 }
local CARD = { 0.14, 0.14, 0.13, 1 }
local CARD_HOT = { 0.2, 0.18, 0.12, 1 } -- a row under the mouse (its frame is outlined on screen)
local GROUP, GROUP_EDGE = { 0.08, 0.08, 0.085, 1 }, { 0.2, 0.2, 0.21, 0.9 } -- a grouped list's card
local LINE = { 0.14, 0.14, 0.15, 1 } -- its hairline between rows
local TILES = { { 0.48, 0.36, 0.77 }, { 0.24, 0.55, 0.76 }, { 0.76, 0.43, 0.24 }, { 0.29, 0.64, 0.42 },
	{ 0.72, 0.32, 0.48 }, { 0.42, 0.49, 0.58 }, { 0.54, 0.54, 0.24 } }
local PILL = {
	ok = { L["Working"], { 0.44, 0.81, 0.54 } }, look = { L["Needs a look"], { 0.94, 0.66, 0.23 } },
	new = { L["New"], GOLD }, off = { L["Off"], { 0.74, 0.74, 0.72 } }, suite = { L["Suite"], { 0.74, 0.74, 0.72 } },
	nodata = { L["No data"], { 0.74, 0.74, 0.72 } }, supportoff = { L["Support off"], { 0.74, 0.74, 0.72 } },
	later = { L["On demand"], { 0.74, 0.74, 0.72 } },
}

-- "1 row" / "8 rows"
local function RowsText(n) return n == 1 and L["1 row"] or L["%d rows"]:format(n) end

-- Data (no frames: the offline test runs these) ------------------------------------------

-- The addon's rows of hand-written support (ns.ADDON_FRAMES), its notes (ns.ADDON_NOTES).
function AP.RowsOf(addon)
	local out = {}
	for _, known in ipairs(ns.ADDON_FRAMES or {}) do
		if known.addon == addon then out[#out + 1] = known end
	end
	return out
end

function AP.NotesOf(addon)
	local out = {}
	for _, note in ipairs(ns.ADDON_NOTES or {}) do
		if note.addon == addon then out[#out + 1] = note end
	end
	return out
end

-- Its conflicts: features it has its own version of (Conflicts.lua).
function AP.ConflictsOf(addon)
	local out = {}
	for _, row in ipairs(ns.CONFLICTS or {}) do
		if row.addon == addon then out[#out + 1] = row end
	end
	return out
end

function AP.Undecided(addon)
	local n = 0
	for _, row in ipairs(AP.ConflictsOf(addon)) do
		if ns.ConflictUndecided and ns.ConflictUndecided(row) then n = n + 1 end
	end
	return n
end

-- Its links: game frame parts its support file claims (FrameLinks.lua).
function AP.LinksOf(addon)
	local out = {}
	for _, group in ipairs(ns.LINK_GROUPS or {}) do
		for _, part in ipairs(group.parts) do
			for _, claimant in ipairs(ns.LinkClaimants and ns.LinkClaimants(part.key) or {}) do
				if claimant == addon then out[#out + 1] = { key = part.key, label = L[group.label] .. ": " .. L[part.label] } end
			end
		end
	end
	return out
end

-- A suite and its modules are one addon to a player: its page gathers what each module has. The parts of
-- an addon, in order: itself, then its modules (name order, tag = the module's short name). A plain addon
-- is just itself, so these give the same answers as RowsOf, ConflictsOf and LinksOf for it.
function AP.PartsOf(addon)
	local out = { { name = addon } }
	for _, m in ipairs(AP.ModulesOf(addon)) do
		out[#out + 1] = { name = m.name, tag = AP.ShortName(addon, m.name) }
	end
	return out
end

-- { { tag =, name =, rows = {known...} } } for the parts that have rows
function AP.RowGroups(addon)
	local out = {}
	for _, part in ipairs(AP.PartsOf(addon)) do
		local rows = AP.RowsOf(part.name)
		if #rows > 0 then out[#out + 1] = { tag = part.tag, name = part.name, rows = rows } end
	end
	return out
end

function AP.NotesAll(addon)
	local out = {}
	for _, part in ipairs(AP.PartsOf(addon)) do
		for _, note in ipairs(AP.NotesOf(part.name)) do out[#out + 1] = note end
	end
	return out
end

-- The frames the player added themselves: { { name =, owner = the addon it is from, tag = } }
function AP.AddedAll(addon)
	local out = {}
	for _, part in ipairs(AP.PartsOf(addon)) do
		for _, name in ipairs(AP.AddedOf(part.name)) do out[#out + 1] = { name = name, owner = part.name, tag = part.tag } end
	end
	return out
end

-- { { row =, tag = } } / { { link =, tag = } }
function AP.ConflictsAll(addon)
	local out = {}
	for _, part in ipairs(AP.PartsOf(addon)) do
		for _, row in ipairs(AP.ConflictsOf(part.name)) do out[#out + 1] = { row = row, tag = part.tag } end
	end
	return out
end

-- Its conflicts with the ones still to pick first (the rest in the addon's own order), each marked .todo;
-- and how many are still to pick.
function AP.ConflictOrder(addon)
	local todo, done = {}, {}
	for _, each in ipairs(AP.ConflictsAll(addon)) do
		each.todo = not select(2, ns.ConflictPick(each.row))
		local list = each.todo and todo or done
		list[#list + 1] = each
	end
	local n = #todo
	for _, each in ipairs(done) do todo[#todo + 1] = each end
	return todo, n
end

function AP.LinksAll(addon)
	local out = {}
	for _, part in ipairs(AP.PartsOf(addon)) do
		for _, link in ipairs(AP.LinksOf(part.name)) do out[#out + 1] = { link = link, tag = part.tag } end
	end
	return out
end

-- Suites: one addon sold as several folders. A folder that depends on another installed folder and is
-- named after it is that folder's module (EllesmereUIBags needs EllesmereUI); the list nests it under it.
-- A folder is a suite when two or more are its modules (the known names below need one). One level: a
-- module's own modules (Polestar_Nav_EK) are the suite's too, but a known suite is never another's module.
AP.SUITES = { EllesmereUI = true, ElvUI = true, DaylightUI = true, ElvUI_Forever = true }

-- names = the installed folders; depsOf(name) = the folders its TOC needs -> { [module] = suite }
function AP.FindSuites(names, depsOf)
	local have, count, upOf = {}, {}, {}
	for _, n in ipairs(names) do have[n] = true end
	for _, name in ipairs(names) do
		local best
		for _, dep in ipairs(depsOf(name)) do
			if have[dep] and #name > #dep and name:sub(1, #dep) == dep and (not best or #dep > #best) then best = dep end
		end
		if best then
			upOf[name] = best
			count[best] = (count[best] or 0) + 1
		end
	end
	local function IsSuite(n) return (count[n] or 0) >= 2 or (AP.SUITES[n] and (count[n] or 0) >= 1) or false end
	local out = {}
	for name, dep in pairs(upOf) do
		if not (AP.SUITES[name] and IsSuite(name)) then
			-- the topmost suite over it, no further than a known one (each step up is a shorter name: it ends)
			while dep do
				if IsSuite(dep) then
					out[name] = dep
					if AP.SUITES[dep] then break end
				end
				dep = upOf[dep]
			end
		end
	end
	return out
end

-- A module's name without its suite's (and the _ or - between): Polestar_Codex -> Codex.
function AP.ShortName(suite, name)
	local short = name:sub(#suite + 1):gsub("^[_%-%. ]+", "")
	return short ~= "" and short or name
end

local parents -- { [module] = suite }, read once: the installed list does not change in a session
function AP.ParentOf(name)
	return parents and parents[name] or nil
end

-- Every installed addon but Cinematic's own and the game's, loaded or off: { name =, loaded =, parent = }.
-- waits: ticked on and not loaded yet, as it loads when something asks for it (the game's own reason says so;
-- one whose needed addon is off gives another reason, and is off).
-- (The Support Lab's SL.Installed adds a stand-in list for its tests.) One pass over the list.
function AP.Installed()
	local out = {}
	local GetNum = C_AddOns and C_AddOns.GetNumAddOns or _G.GetNumAddOns
	local GetInfo = C_AddOns and C_AddOns.GetAddOnInfo or _G.GetAddOnInfo
	local okN, count = pcall(GetNum)
	for i = 1, (okN and type(count) == "number" and count or 0) do
		local name, _, _, _, reason = GetInfo(i)
		if type(name) == "string" and not name:find("^Cinematic") and not name:find("^Blizzard_") then
			local loaded = ns.AddOnLoaded(name) and true or false
			out[#out + 1] = { name = name, loaded = loaded,
				waits = not loaded and (reason == "DEMAND_LOADED" or reason == "DEP_DEMAND_LOADED") or nil }
		end
	end
	if not parents and #out > 0 then
		local GetDeps = C_AddOns and C_AddOns.GetAddOnDependencies or _G.GetAddOnDependencies
		local names = {}
		for i, e in ipairs(out) do names[i] = e.name end
		parents = AP.FindSuites(names, function(name)
			if not GetDeps then return {} end
			local got = { pcall(GetDeps, name) }
			local deps = {}
			for j = 2, #got do
				if type(got[j]) == "string" then deps[#deps + 1] = got[j] end
			end
			return deps
		end)
	end
	for _, e in ipairs(out) do e.parent = parents and parents[e.name] or nil end
	return out
end

local function EntriesNow()
	local SL = ns.SupportLab
	return SL and SL.Installed() or AP.Installed()
end

-- One addon's pill and the line under its name.
function AP.StateOf(entry)
	local SL = ns.SupportLab
	local kind = SL and SL.KindOf(entry.name) or (ns.IsSupportedAddon(entry.name) and "ok" or "nodata")
	local added = #AP.AddedOf(entry.name)
	local rows, undecided = #AP.RowsOf(entry.name) + #AP.NotesOf(entry.name) + added, AP.Undecided(entry.name)
	local state, sub
	if kind == "suite" then state, sub = "suite", "Hand-made"
	elseif kind == "new" then state, sub = "new", "Not added yet"
	elseif kind == "nodata" then
		-- no support of ours: frames the player added from a scan make it Working (by them), else No frames yet
		if added > 0 then state, sub = "ok", L["%s · added by you"]:format(RowsText(added))
		else state, sub = "nodata", L["No frames yet"] end
	elseif undecided > 0 then
		state, sub = "look", undecided == 1 and L["1 conflict to pick"] or L["%d conflicts to pick"]:format(undecided)
	else state, sub = "ok", rows == 0 and L["Supported"] or RowsText(rows) end
	-- (our support for it switched off, as the box was at login: nothing of it runs, so not Working)
	if kind == "ok" and ns.AddonSupportOffAtLoad(entry.name) then
		state, sub = "supportoff", rows == 0 and L["Supported"] or RowsText(rows)
	end
	if not entry.loaded then
		if entry.waits then state, sub = "later", L["Loads when needed"] else state, sub = "off", L["Off"] end
	elseif state ~= "supportoff" and state ~= "new" then
		-- what an update of it changed: frames of its rows gone (needs a look), new ones (said, still working)
		local gone, new = ns.AddonGone and ns.AddonGone(entry.name), AP.NewOf(entry.name)
		if gone then
			state = "look"
			sub = sub .. ns.DOT .. (#gone == 1 and L["1 frame gone"] or L["%d frames gone"]:format(#gone))
		end
		if new > 0 then sub = sub .. ns.DOT .. L["%d new"]:format(new) end
	end
	return state, sub, kind
end

-- Not loaded now, whether off or waiting to be needed: its page only shows what is saved for it.
local function Idle(state) return state == "off" or state == "later" end

-- Whether its page has Scan and lists what a scan found: only a loaded addon we have no support for.
local function Scannable(kind, state) return kind == "nodata" and not Idle(state) end

-- entries ({ name =, loaded = }), where ("loaded" | "off" | "all"), status ("all" | a state), a name
-- search -> { rows =, counts = { where = {loaded, off, all}, status = {key = n} },
-- empty = nil | { line =, link = "off" | "clear" } }
function AP.List(entries, where, status, query)
	local items, byName = {}, {}
	for _, e in ipairs(entries) do
		local state, sub, kind = AP.StateOf(e)
		local it = { addon = e.name, loaded = e.loaded, waits = e.waits, state = state, sub = sub, kind = kind, parent = e.parent }
		items[#items + 1] = it
		byName[e.name] = it
	end
	table.sort(items, function(a, b) return a.addon:lower() < b.addon:lower() end)
	-- a module goes under its suite (when the suite is installed too); the rest list on their own
	local tops = {}
	for _, it in ipairs(items) do
		local suite = it.parent and byName[it.parent]
		if suite then
			suite.modules = suite.modules or {}
			suite.modules[#suite.modules + 1] = it
			it.module = true
		else
			tops[#tops + 1] = it
		end
	end
	local out = { rows = {}, counts = { where = { loaded = 0, off = 0, all = 0 }, status = {} } }
	local q = (query or ""):lower()
	-- rows of conflicts per addon: ONE pass over the rows (the Conflicts chip counts addons that have any)
	local conf = {}
	for _, row in ipairs(ns.CONFLICTS or {}) do conf[row.addon] = (conf[row.addon] or 0) + 1 end
	-- the line under an addon's name while the Conflicts chip is up: how many, and how many are left to pick
	local function ConflictSub(it)
		-- ("to pick" as its pill: only the ones that need a decision now, both versions on; an unpicked one with
		-- Cinematic's side off waits, and says nothing)
		local all, unpicked = AP.ConflictOrder(it.addon)
		local undecided = AP.Undecided(it.addon)
		it.sub = (#all == 1 and L["1 conflict"] or L["%d conflicts"]:format(#all))
			.. (undecided > 0 and ns.DOT .. L["%d to pick"]:format(undecided) or (unpicked == 0 and ns.DOT .. L["all picked"] or ""))
	end
	local function Hit(it) return q == "" or it.addon:lower():find(q, 1, true) ~= nil end
	for _, it in ipairs(tops) do
		local w = (it.loaded or it.waits) and "loaded" or "off" -- (Off: only the ones that are off)
		if not it.modules then
			if Hit(it) then
				local nConf = conf[it.addon] or 0
				out.counts.where[w] = out.counts.where[w] + 1
				out.counts.where.all = out.counts.where.all + 1
				if where == "all" or where == w then
					out.counts.status.all = (out.counts.status.all or 0) + 1
					out.counts.status[it.state] = (out.counts.status[it.state] or 0) + 1
					if nConf > 0 then out.counts.status.conflicts = (out.counts.status.conflicts or 0) + 1 end
					if status == "all" or status == it.state or (status == "conflicts" and nConf > 0) then
						if status == "conflicts" and it.loaded then ConflictSub(it) end
						out.rows[#out.rows + 1] = it
					end
				end
			end
		else
			-- a suite counts once; its modules answer the search, the switch and the status chips
			-- one row, like any addon: its modules only answer the search; its pill is the worst of its
			-- loaded modules' (a conflict to pick, then New, else Working), Support off when that is so of every
			-- part we support, or Off when the suite is
			local any, match = Hit(it), nil
			local on, state = 0, "ok"
			local rank = { look = 3, new = 2 }
			local supported = it.state ~= "nodata" and it.state ~= "supportoff"
			local switchedOff = it.state == "supportoff"
			if AP.Undecided(it.addon) > 0 or it.state == "look" then state = "look" end
			local new = it.loaded and AP.NewOf(it.addon) or 0
			for _, m in ipairs(it.modules) do
				if m.loaded then new = new + AP.NewOf(m.addon) end
				if Hit(m) and not match and q ~= "" then match = AP.ShortName(it.addon, m.addon) end
				if m.loaded then
					on = on + 1
					if (rank[m.state] or 0) > (rank[state] or 0) then state = m.state end
					if m.state == "supportoff" then switchedOff = true
					elseif m.state ~= "nodata" then supported = true end
				end
			end
			if state == "ok" and switchedOff and not supported then state = "supportoff" end
			if match then any = true end
			if any then
				if not it.loaded then state = it.waits and "later" or "off" end
				it.state = state
				it.suite = true
				it.sub = (q ~= "" and not Hit(it) and match) and L["Suite · matches %s"]:format(match)
					or (it.loaded or it.waits) and L["Suite · %d modules · %d loaded"]:format(#it.modules, on)
					or L["Suite · %d modules · off"]:format(#it.modules)
				if new > 0 then it.sub = it.sub .. ns.DOT .. L["%d new"]:format(new) end
				out.counts.where[w] = out.counts.where[w] + 1
				out.counts.where.all = out.counts.where.all + 1
				if where == "all" or where == w then
					local nConf = conf[it.addon] or 0
					for _, m in ipairs(it.modules) do nConf = nConf + (conf[m.addon] or 0) end
					out.counts.status.all = (out.counts.status.all or 0) + 1
					out.counts.status[state] = (out.counts.status[state] or 0) + 1
					if nConf > 0 then out.counts.status.conflicts = (out.counts.status.conflicts or 0) + 1 end
					if status == "all" or status == state or (status == "conflicts" and nConf > 0) then
						if status == "conflicts" and it.loaded then ConflictSub(it) end
						out.rows[#out.rows + 1] = it
					end
				end
			end
		end
	end
	if #items == 0 then
		out.empty = { line = L["No other addons are installed"] }
	elseif #out.rows == 0 then
		if q == "" and status == "all" and where == "loaded" and out.counts.where.off > 0 then
			out.empty = { line = L["No other addons are loaded"], link = "off" }
		else
			out.empty = { line = L["Nothing matches"], link = "clear" }
		end
	end
	return out
end

-- Which sections an addon's detail view has, top to bottom: Frames always; the others only with
-- something on them. (Conflicts show for an addon that is off too, read-only; Links only when it is on.)
-- Its modules, when it is a suite: the installed folders that belong to it, in name order.
function AP.ModulesOf(addon)
	local out = {}
	for _, e in ipairs(EntriesNow()) do
		if e.parent == addon then out[#out + 1] = e end
	end
	table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
	return out
end

-- (The names are ids, never shown: the headings are translated where they are drawn.)
function AP.Tabs(addon, state, lab)
	local tabs = { "Frames" }
	if #AP.ModulesOf(addon) > 0 then
		-- a suite: what needs a decision first, then every frame of every module, the modules last
		tabs = {}
		if #AP.ConflictsAll(addon) > 0 then tabs[#tabs + 1] = "Conflicts" end
		if not Idle(state) and #AP.LinksAll(addon) > 0 then tabs[#tabs + 1] = "Links" end
		if #AP.RowGroups(addon) + #AP.NotesAll(addon) + #AP.AddedAll(addon) > 0 then tabs[#tabs + 1] = "Frames" end
		tabs[#tabs + 1] = "Modules"
		return tabs
	end
	if #AP.ConflictsOf(addon) > 0 then tabs[#tabs + 1] = "Conflicts" end
	if not Idle(state) and #AP.LinksOf(addon) > 0 then tabs[#tabs + 1] = "Links" end
	if lab and (state == "ok" or state == "look") then tabs[#tabs + 1] = "Test" end
	return tabs
end

-- State kept for the session --------------------------------------------------------------
local S = { view = "home", addon = nil, tab = "Frames", where = "loaded", status = "all", q = "", lab = false,
	chosen = false, open = {}, -- (open: the suites unfolded on the home list)
	scrolls = {}, -- (how far down each view was when it was left: a back button returns there)
	scanned = {}, scanSeen = {}, scanPrimed = false, scanFlash = {} } -- (a scan of an addon's frames: asked, seen, arrived)
AP.state = S

-- Screens ---------------------------------------------------------------------------------
local panel, home, detail, find, lab
local W = 640

local function Round(frame, fill, edge, r)
	if ns.RoundBox then
		ns.RoundBox(frame, fill, edge or fill, r or 8)
	else
		local t = frame.bg or frame:CreateTexture(nil, "BACKGROUND")
		frame.bg = t
		t:SetAllPoints()
		t:SetColorTexture(fill[1], fill[2], fill[3], fill[4] or 1)
	end
end

local function Text(parent, template, text, point, x, y, justify, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetPoint(point or "TOPLEFT", parent, point or "TOPLEFT", x or 0, y or 0)
	if justify then fs:SetJustifyH(justify) end
	if width then fs:SetWidth(width) end
	if text then fs:SetText(text) end
	return fs
end

local function Button(parent, label, w, h, primary, onClick)
	-- The house soft button (as the Tint and Style pages': Style/TintStyle.lua SOFT): corner 5, a
	-- one-pixel edge, gold words, a lighter fill under the mouse. Dark gold fill, gold edge: the one main action.
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h or 22)
	b.primary = primary
	b.text = Text(b, "GameFontNormal", label, "CENTER", 0, 0, "CENTER")
	b:SetScript("OnClick", onClick)
	-- (as wide as w, or its words when they need more, in another language; fixed: the ones that share a row's width)
	function b:SetLabel(t)
		self.text:SetText(t)
		if not self.fixed then self:SetWidth(math.max(w, math.ceil(self.text:GetStringWidth() or 0) + 20)) end
	end
	b:SetLabel(label)
	-- Drawn when its state changes (a click, the mouse in or out), never per frame.
	local function Draw(self)
		local fill, edge, text
		local over = self.hover and self.enabled ~= false
		if self.primary then
			-- the one main action: the picked look (dark gold fill) with a full gold edge and gold words
			fill, edge, text = { 0.24, 0.2, 0.06, 1 }, GOLD, { 1, 0.86, 0.2 }
			if over then fill = { 0.32, 0.26, 0.08, 1 } end
		elseif self.flat == "pill" then
			-- a choice row's pill (as the Tint page's cards): dark with a grey edge; the picked one dark gold with a gold edge
			fill = self.picked and { 0.24, 0.2, 0.06, 1 } or over and { 0.14, 0.14, 0.15, 1 } or { 0.05, 0.05, 0.06, 1 }
			edge = self.picked and { 1, 0.82, 0, 0.7 } or self.ask and { 0.55, 0.42, 0.17, 0.9 } or over and { 0.5, 0.5, 0.53, 0.95 } or { 0.3, 0.3, 0.32, 0.85 }
			text = self.picked and { 1, 0.82, 0 } or self.ask and { 0.96, 0.77, 0.47 } or { 0.8, 0.8, 0.82 }
		elseif self.flat then
			-- a segment inside a rounded bar (Where): the picked one gold-edged, the rest no box
			fill = self.picked and { 0.24, 0.2, 0.06, 1 } or over and { 0.16, 0.16, 0.17, 1 } or { 0, 0, 0, 0 }
			edge = self.picked and { 1, 0.82, 0, 0.55 } or fill
			text = self.picked and { 1, 0.82, 0 } or self.ask and { 0.94, 0.66, 0.23 } or { 0.78, 0.78, 0.8 }
		else
			fill = self.picked and { 0.24, 0.2, 0.06, 1 } or over and { 0.16, 0.16, 0.17, 1 } or { 0.1, 0.1, 0.11, 1 }
			edge = self.picked and { 1, 0.82, 0, 0.7 } or over and { 0.5, 0.5, 0.53, 0.95 } or { 0.3, 0.3, 0.32, 0.85 }
			text = (self.picked or not self.quiet) and { 1, 0.82, 0 } or { 0.8, 0.8, 0.82 }
		end
		Round(self, fill, edge, self.flat == "pill" and 10 or 5)
		self.text:SetTextColor(text[1], text[2], text[3])
	end
	b:HookScript("OnEnter", function(self) self.hover = true Draw(self) end)
	b:HookScript("OnLeave", function(self) self.hover = false Draw(self) end)
	-- A chip: the picked one a gold-edged soft fill, the rest quiet; a zero one dimmed.
	-- flat: a segment inside a rounded bar (Where).
	function b:Paint(picked, dim, flat)
		self.picked, self.flat, self.quiet = picked and true or false, flat, true
		self.enabled = not dim
		Draw(self)
		self:SetAlpha(dim and 0.7 or 1)
		self:EnableMouse(not dim)
	end
	-- A plain action (gold words; primary: the gold one), the pooled ones set again each refresh.
	function b:Action(isPrimary)
		self.primary, self.quiet, self.picked, self.flat, self.ask = isPrimary and true or false, false, false, nil, nil
		Draw(self)
	end
	Draw(b)
	return b
end

-- The addon's own icon (its TOC's IconTexture or IconAtlas), read once a name; false: it has none.
local icons = {}
function AP.IconOf(name)
	local known = icons[name]
	if known ~= nil then return known or nil, icons[name .. "#atlas"] end
	local get = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
	local texture, atlas
	if get then
		local ok, t = pcall(get, name, "IconTexture")
		if ok and t and t ~= "" then texture = t end
		if not texture then
			local ok2, a = pcall(get, name, "IconAtlas")
			if ok2 and a and a ~= "" then atlas = a end
		end
	end
	icons[name] = (texture or atlas) or false
	icons[name .. "#atlas"] = atlas and true or nil
	return texture or atlas, atlas ~= nil
end

-- The first whole character of a name, capitalized (a letter on the tile when its TOC has no icon).
local function Letter(n)
	return ns.UpperFirst(n):match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
end

local function Tile(parent, size, name)
	local t = CreateFrame("Frame", nil, parent)
	t:SetSize(size, size)
	local c = TILES[(#name % #TILES) + 1]
	Round(t, { c[1], c[2], c[3], 1 }, { c[1], c[2], c[3], 1 }, size * 0.28)
	t.letter = Text(t, size > 40 and "GameFontNormalLarge" or "GameFontNormal", Letter(name), "CENTER", 0, 0, "CENTER")
	t.letter:SetTextColor(1, 1, 1)
	t.icon = t:CreateTexture(nil, "ARTWORK")
	t.icon:SetPoint("TOPLEFT", t, "TOPLEFT", 2, -2)
	t.icon:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -2, 2)
	function t:Set(n)
		local col = TILES[(#n % #TILES) + 1]
		Round(self, { col[1], col[2], col[3], 1 }, { col[1], col[2], col[3], 1 }, size * 0.28)
		self.letter:SetText(Letter(n))
		-- its own icon when its TOC has one; else the letter on a colour
		local tex, isAtlas = AP.IconOf(n)
		local shown = false
		if tex then
			if isAtlas then
				shown = pcall(self.icon.SetAtlas, self.icon, tex)
			else
				self.icon:SetTexture(tex)
				self.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				shown = true
			end
		end
		self.icon:SetShown(shown)
		self.letter:SetShown(not shown)
	end
	return t
end

-- A small round dot, coloured by a state (a row's status: the dot and a word).
local function Dot(parent)
	local d = CreateFrame("Frame", nil, parent)
	d:SetSize(8, 8)
	function d:Set(state)
		local c = (PILL[state] or PILL.nodata)[2]
		Round(self, { c[1], c[2], c[3], 1 }, { c[1], c[2], c[3], 1 }, 4)
	end
	return d
end

local function PillText(fs, state)
	local p = PILL[state] or PILL.nodata
	fs:SetText(p[1])
	fs:SetTextColor(p[2][1], p[2][2], p[2][3])
end

-- An alpha fade for an animation group (the engine runs it: no OnUpdate, nothing when it ends).
local function AlphaAnim(group, from, to, seconds)
	local a = group:CreateAnimation("Alpha")
	if a.SetFromAlpha then
		a:SetFromAlpha(from)
		a:SetToAlpha(to)
	else
		a:SetChange(to - from)
	end
	a:SetDuration(seconds)
	return a
end

-- What is going on now: a dot that pulses while something runs (:Run), still when it doesn't
-- (:Rest), and one line of words beside it ("Smart Find · 12s left · 3 found").
local function Busy(parent, width)
	local b = CreateFrame("Frame", nil, parent)
	width = width or 300
	b:SetSize(width, 16)
	b.dot = Dot(b)
	b.dot:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.text = Text(b, "GameFontNormalSmall", nil, "LEFT", 14, 0, "LEFT", width - 14)
	b.pulse = b.dot:CreateAnimationGroup()
	b.pulse:SetLooping("BOUNCE")
	AlphaAnim(b.pulse, 1, 0.25, 0.6)
	function b:Run(text)
		self.running = true
		self.dot:SetShown(true) -- (Rest("") hides it: the pulse shows only while it runs)
		self.dot:Set("ok")
		self.text:SetText(text or "")
		self.text:SetTextColor(0.44, 0.81, 0.54)
		self.pulse:Play() -- (Playing a group that is playing is a no-op)
	end
	function b:Rest(text, state)
		self.running = false
		self.pulse:Stop()
		self.dot:SetAlpha(1)
		self.dot:Set(state or "off")
		self.dot:SetShown(text ~= nil and text ~= "")
		self.text:SetText(text or "")
		self.text:SetTextColor(0.74, 0.74, 0.72)
	end
	b:Rest("")
	return b
end

-- A wash over a row that fades out by itself: a row that just came, or just changed.
local function Flash(row, color)
	if not row.flash then
		row.flash = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.flash:SetAllPoints()
		row.flashAnim = row.flash:CreateAnimationGroup() -- (the wash fades, not the row)
		AlphaAnim(row.flashAnim, 1, 0, 0.9)
		row.flashAnim:SetScript("OnFinished", function() row.flash:Hide() end)
	end
	row.flash:SetColorTexture(color[1], color[2], color[3], 0.28)
	row.flash:Show()
	row.flashAnim:Stop()
	row.flashAnim:Play()
end

-- A row that eases in (its first showing).
local function FadeIn(row)
	if not row.fade then
		row.fade = row:CreateAnimationGroup()
		AlphaAnim(row.fade, 0, 1, 0.25)
	end
	row.fade:Stop()
	row.fade:Play()
end

-- Home: the list ------------------------------------------------------------------------------
local WHERE = { { "loaded", L["Loaded"] }, { "off", L["Off"] }, { "all", L["All"] } }
local CHIPS = { { "all", L["Any"] }, { "ok", L["Working"] }, { "look", L["Needs a look"] }, { "new", L["New"] },
	{ "conflicts", L["Conflicts"] } }
-- (page name, label): the older parts under "More", opened by name (Options.lua's Addons page parts).
local MORE = { { "Addon Loaded", L["All frames"] }, { "Addon Not Running", L["Not running"] },
	{ "Addon Scan Frames", L["Scan frames"] }, { "Addon Support Files", L["Support files"] },
	{ "Addon Support", L["Custom Support"] }, { "Addon Links", L["Links"] }, { "Addon Conflicts", L["Conflicts"] } }
-- (This file loads before the language is known: the words read above are looked up again then.)
ns.OnLanguage(function()
	BACK = "< " .. L["Addons"]
	ns.TranslateFields(PILL, 1)
	ns.TranslateFields(WHERE, 2)
	ns.TranslateFields(CHIPS, 2)
	ns.TranslateFields(MORE, 2)
end)
local PART_H = 32

-- A row of a card that opens something: its words, a hairline over it, a wash under the mouse.
local function PartRow(card, width, label)
	local b = CreateFrame("Button", nil, card)
	b:SetSize(width - 4, PART_H)
	b.hl = b:CreateTexture(nil, "BACKGROUND")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 1, 1, 0.06)
	b.hl:Hide()
	b.line = b:CreateTexture(nil, "ARTWORK")
	b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 8, 0)
	b.line:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, 0)
	b.line:SetHeight(1)
	b.line:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
	b.name = Text(b, "GameFontHighlight", label, "LEFT", 12, 0, "LEFT")
	b:SetScript("OnEnter", function(self) self.hl:Show() end)
	b:SetScript("OnLeave", function(self) self.hl:Hide() end)
	return b
end
local function RowArrow(b) Text(b, "GameFontNormal", ">", "RIGHT", -10, 0, "RIGHT"):SetTextColor(0.55, 0.55, 0.52) end

local function BuildHome(v)
	Text(v, "GameFontNormalHuge", L["Addons"], "TOPLEFT", 0, -4)
	-- Find frames: one soft button on the title line (the dev parts are a card under the list).
	-- Scan: the one action, as on an addon's page (reads every addon's frames, then watches a while); under it the
	-- older by-hand tools (the name search, Hover Find) as a soft button.
	v.scanBtn = Button(v, L["Scan"], 110, 24, true, function()
		if ns.SmartFindLeft and ns.SmartFindLeft() then
			ns.StopSmartFind()
		elseif ns.StartSmartFind then
			S.homeScanned = true
			ns.StartSmartFind(function()
				if S.view ~= "home" or not (panel and panel:IsVisible()) then
					ns.StopSmartFind()
					return
				end
				AP.Redraw()
			end)
		end
	end)
	v.scanBtn:SetPoint("TOPRIGHT", v, "TOPRIGHT", -42, -2)
	v.findBtn = Button(v, L["Find by name"], 110, 24, false, function() AP.OpenFind() end)
	v.findBtn:SetPoint("RIGHT", v.scanBtn, "LEFT", -8, 0)
	v.search = CreateFrame("EditBox", nil, v)
	v.search:SetSize(W - 40 - 3 * 92 - 16, 24)
	v.search:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -44)
	v.search:SetAutoFocus(false)
	v.search:SetFontObject("GameFontHighlight")
	v.search:SetTextInsets(10, 10, 0, 0)
	Round(v.search, { 0.1, 0.1, 0.11, 1 }, { 0.3, 0.3, 0.32, 0.85 }, 5)
	v.hint = Text(v.search, "GameFontHighlight", L["Search addons"], "LEFT", 10, 0, "LEFT")
	v.hint:SetTextColor(0.62, 0.62, 0.64)
	v.search:SetScript("OnTextChanged", function(self)
		S.q = self:GetText() or ""
		v.hint:SetShown(S.q == "" and not self:HasFocus())
		AP.Redraw() -- (not v.Refresh: the page's height follows the list)
	end)
	v.search:SetScript("OnEditFocusGained", function() v.hint:Hide() end)
	v.search:SetScript("OnEditFocusLost", function(self) v.hint:SetShown((self:GetText() or "") == "") end)
	v.search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	v.whereBox = CreateFrame("Frame", nil, v)
	v.whereBox:SetSize(3 * 92 + 4, 28)
	v.whereBox:SetPoint("TOPRIGHT", v, "TOPRIGHT", -40, -41)
	Round(v.whereBox, { 0.065, 0.065, 0.07, 1 }, { 0.24, 0.24, 0.26, 0.85 }, 6)
	v.whereBtns = {}
	for i, w in ipairs(WHERE) do
		local b = Button(v.whereBox, w[2], 88, 22, false, function() S.where = w[1] S.status = "all" AP.Redraw() end)
		b.fixed = true
		b:SetWidth(88)
		b:SetPoint("TOPRIGHT", v, "TOPRIGHT", -42 - (#WHERE - i) * 92, -44)
		v.whereBtns[w[1]] = b
	end
	v.chips = {}
	for i, c in ipairs(CHIPS) do
		-- (the five chips span the list card exactly: 6 px between, 8 more before Conflicts, the topic after the statuses)
		local w = (W - 40 - 4 * 6 - 8) / #CHIPS
		local b = Button(v, c[2], w, 22, false, function() S.status = c[1] AP.Redraw() end)
		b.fixed = true
		b:SetWidth(w)
		b:SetPoint("TOPLEFT", v, "TOPLEFT", (i - 1) * (w + 6) + (c[1] == "conflicts" and 8 or 0), -78)
		v.chips[i] = b
	end
	-- The list: ONE rounded card, a row a line, a hairline between (a grouped list).
	v.listCard = CreateFrame("Frame", nil, v)
	v.listCard:SetWidth(W - 40)
	Round(v.listCard, GROUP, GROUP_EDGE, 6)
	v.rows = {}
	for i = 1, MAXROWS do
		local row = CreateFrame("Button", nil, v.listCard)
		row:SetSize(W - 44, ROW_H)
		row:SetPoint("TOPLEFT", v.listCard, "TOPLEFT", 2, -2 - (i - 1) * ROW_H)
		row.hl = row:CreateTexture(nil, "BACKGROUND")
		row.hl:SetAllPoints()
		row.hl:SetColorTexture(1, 1, 1, 0.06)
		row.hl:Hide()
		if i > 1 then
			row.line = row:CreateTexture(nil, "ARTWORK")
			row.line:SetPoint("TOPLEFT", row, "TOPLEFT", 8, 0)
			row.line:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, 0)
			row.line:SetHeight(1)
			row.line:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
		end
		row.tile = Tile(row, 28, "A")
		row.tile:SetPoint("LEFT", row, "LEFT", 8, 0)
		row.name = Text(row, "GameFontHighlight", nil, "TOPLEFT", 46, -6, "LEFT", 300)
		row.sub = Text(row, "GameFontDisableSmall", nil, "TOPLEFT", 46, -22, "LEFT", 300)
		row.go = Text(row, "GameFontNormal", ">", "RIGHT", -10, 0, "RIGHT")
		row.go:SetTextColor(0.55, 0.55, 0.52)
		row.pill = Text(row, "GameFontNormalSmall", nil, "RIGHT", -30, 0, "RIGHT")
		row.dot = Dot(row)
		row.dot:SetPoint("RIGHT", row.pill, "LEFT", -6, 0)
		-- a suite is a row like any other: a click opens its page (its modules are there, at the bottom)
		row:SetScript("OnClick", function(self)
			if self.addon then AP.Open(self.addon) end
		end)
		row:SetScript("OnEnter", function(self) if self.addon then self.hl:Show() end end)
		row:SetScript("OnLeave", function(self) self.hl:Hide() end)
		row:Hide()
		v.rows[i] = row
	end
	-- (past the last row the list can hold: how many it left out)
	v.rest = Text(v, "GameFontDisableSmall", nil, "TOPLEFT", 10, 0, "LEFT", W - 60)
	v.rest:Hide()
	v.empty = Text(v, "GameFontHighlightLarge", nil, "TOP", 0, -190, "CENTER", W - 80)
	v.link = Button(v, "", 190, 22, false, function(self)
		local e = self.empty
		if not e then return end
		if e.link == "off" then S.where = "off"
		elseif e.link == "clear" then S.where, S.status, S.q = "all", "all", "" v.search:SetText("") end
		AP.Redraw()
	end)
	v.link:SetPoint("TOP", v, "TOP", 0, -236)
	-- More, a quiet line under the list: unfolds the older parts, a row each (made the first time).
	v.moreBtn = CreateFrame("Button", nil, v)
	v.moreBtn:SetSize(W - 40, 28)
	v.moreBtn.text = Text(v.moreBtn, "GameFontNormal", L["More"], "CENTER", 0, 0, "CENTER")
	v.moreBtn.hl = v.moreBtn:CreateTexture(nil, "BACKGROUND")
	v.moreBtn.hl:SetAllPoints()
	v.moreBtn.hl:SetColorTexture(1, 1, 1, 0.06)
	v.moreBtn.hl:Hide()
	v.moreBtn:SetScript("OnEnter", function(self) self.hl:Show() end)
	v.moreBtn:SetScript("OnLeave", function(self) self.hl:Hide() end)
	v.moreBtn:SetScript("OnClick", function() S.more = not S.more AP.Redraw() end)
	local function MoreCard()
		local card = CreateFrame("Frame", nil, v)
		Round(card, GROUP, GROUP_EDGE, 6)
		card.rows = {}
		for _, part in ipairs(MORE) do
			-- (Custom Support and Conflicts are made only when an addon here has something on them)
			if ns.PageCanvas(part[1]) then
				local i = #card.rows + 1
				local b = PartRow(card, W - 40, part[2])
				RowArrow(b)
				b.part = part[1]
				b:SetPoint("TOPLEFT", card, "TOPLEFT", 2, -2 - (i - 1) * PART_H)
				b.line:SetShown(i > 1)
				b:SetScript("OnClick", function(self) AP.OpenPart(self.part) end)
				card.rows[i] = b
			end
		end
		card.height = #card.rows * PART_H + 4
		card:SetSize(W - 40, card.height)
		return card
	end
	function v.Refresh()
		local entries = EntriesNow()
		-- the Scan button: Scan, the seconds left with Stop while it runs, then Scan again
		local scanLeft = ns.SmartFindLeft and ns.SmartFindLeft()
		v.scanBtn:SetLabel(scanLeft and L["%ds · Stop"]:format(scanLeft) or (S.homeScanned and L["Scan again"] or L["Scan"]))
		v.scanBtn:Action(not scanLeft and not S.homeScanned)
		if scanLeft then v.scanBtn:Paint(true, false) end
		if not S.chosen and #entries > 0 then
			-- (open on Off when nothing else is loaded, so the list isn't empty)
			local loaded = 0
			for _, e in ipairs(entries) do if e.loaded or e.waits then loaded = loaded + 1 end end
			if loaded == 0 then S.where = "off" end
			S.chosen = true
		end
		local res = AP.List(entries, S.where, S.status, S.q)
		v.whereBox:SetShown(#entries > 0)
		v.search:SetShown(#entries > 0)
		for _, w in ipairs(WHERE) do
			v.whereBtns[w[1]]:SetLabel(w[2] .. " " .. res.counts.where[w[1]])
			v.whereBtns[w[1]]:Paint(S.where == w[1], res.counts.where[w[1]] == 0 and S.where ~= w[1], true)
			v.whereBtns[w[1]]:SetShown(#entries > 0)
		end
		-- the status chips only when they sort something: two or more states hold addons (or one is picked)
		local states = 0
		for i = 2, #CHIPS do
			if (res.counts.status[CHIPS[i][1]] or 0) > 0 then states = states + 1 end
		end
		local showChips = #entries > 0 and (states >= 2 or S.status ~= "all")
		for i, c in ipairs(CHIPS) do
			local n = res.counts.status[c[1]] or 0
			v.chips[i]:SetLabel(c[2] .. " " .. n)
			v.chips[i]:Paint(S.status == c[1], n == 0 and S.status ~= c[1])
			v.chips[i]:SetShown(showChips and (c[1] ~= "conflicts" or n > 0 or S.status == "conflicts"))
		end
		for i, row in ipairs(v.rows) do
			local it = res.rows[i]
			if it then
				row.addon = it.addon
				row.suite = it.suite
				row.tile:Set(it.addon)
				row.name:SetText(it.addon)
				row.sub:SetText(it.sub)
				-- after a home scan: how many frames it found, where its page lists them
				if S.homeScanned and Scannable(it.kind, it.state) then
					local found = #AP.ScanOf(it.addon).rows
					if found > 0 then row.sub:SetText(it.sub .. " " .. ns.DOT .. " " .. L["%d found"]:format(found)) end
				end
				PillText(row.pill, it.state)
				row.dot:Set(it.state)
				row.hl:Hide()
				row:Show()
			else
				row.addon = nil
				row:Hide()
			end
		end
		v.empty:SetText(res.empty and res.empty.line or "")
		v.link.empty = res.empty
		v.link:SetShown(res.empty ~= nil and res.empty.link ~= nil)
		if res.empty and res.empty.link then v.link:SetLabel(res.empty.link == "off" and L["Show the ones that are off"] or L["Clear filters"]) end
		v.shown = res
		-- the list card under the chips (or under the search when they're away); an empty list's line and
		-- link sit at -190 and -236, so what follows starts under them
		local top = showChips and 112 or 84
		local n = math.min(#res.rows, MAXROWS)
		local y = 280
		v.listCard:SetShown(n > 0)
		if n > 0 then
			v.listCard:ClearAllPoints()
			v.listCard:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
			v.listCard:SetHeight(n * ROW_H + 4)
			y = top + n * ROW_H + 4
		end
		local left = #res.rows - n
		v.rest:SetShown(left > 0)
		if left > 0 then
			v.rest:SetText(L["%d more: type more of its name"]:format(left))
			v.rest:ClearAllPoints()
			v.rest:SetPoint("TOPLEFT", v, "TOPLEFT", 10, -(y + 8))
			y = y + 24
		end
		y = y + 8
		v.moreBtn:ClearAllPoints()
		v.moreBtn:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
		v.moreBtn.text:SetText(S.more and L["Show fewer"] or L["More"])
		y = y + 28
		if S.more then
			v.moreCard = v.moreCard or MoreCard()
			v.moreCard:ClearAllPoints()
			v.moreCard:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(y + 4))
			y = y + 4 + v.moreCard.height
		end
		if v.moreCard then v.moreCard:SetShown(S.more and true or false) end
		return y + 20
	end
end

-- Dev tools (the dev copy only: the Dev hub's Addon Support Tools page, Dev/AddonToolsPage.lua): the older parts
-- of the Addons page, the Lab's switch, and Check all. A part opens by its name; its "< Dev tools" button brings back.
-- first: rows above them, each { key, label, go } (the Dev hub's own pages).
function AP.BuildTools(parent, width, first)
	local v = CreateFrame("Frame", nil, parent)
	v:SetSize(width, 10)
	v.moreCard = CreateFrame("Frame", nil, v)
	v.moreCard:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0)
	v.moreCard:SetSize(width, #MORE * PART_H + 4)
	Round(v.moreCard, GROUP, GROUP_EDGE, 6)
	-- Check all (the Lab, dev copy): every supported addon that is loaded, learned again one after another
	-- and compared with our hand-written support; its row counts "3 of 9" beside a pulsing dot.
	local function CheckAll()
		local SL = ns.SupportLab
		if not SL or v.checking then return end
		local list = SL.RebuildList()
		local i = 0
		v.checking = true
		local function Step()
			i = i + 1
			if i > #list then
				v.checking = false
				v.checkDone = true -- (its word stays till the page is left)
				v.checkBusy:Rest("Done", "ok")
				v.Refresh()
				return
			end
			v.checkBusy:Run(("%d of %d"):format(i, #list))
			SL.Rebuild(list[i], function() C_Timer.After(0.2, Step) end)
		end
		Step()
	end
	-- (key, label, what it does; dev: only with the Lab) the older parts, then the Lab's two.
	local TOOLS = {}
	for _, row in ipairs(first or {}) do TOOLS[#TOOLS + 1] = row end
	for _, part in ipairs(MORE) do
		TOOLS[#TOOLS + 1] = { key = part[1], label = part[2], go = function() AP.OpenPart(part[1], "Addon Support Tools") end }
	end
	TOOLS[#TOOLS + 1] = { key = "lab", label = "Lab", dev = true, go = function() S.lab = not S.lab v.Refresh() end }
	TOOLS[#TOOLS + 1] = { key = "all", label = "Check all", dev = true, go = CheckAll }
	v.tools = TOOLS
	v.more = {}
	for i, tool in ipairs(TOOLS) do
		local b = PartRow(v.moreCard, width, tool.label)
		if tool.dev then
			-- a dev row: no arrow; its word on the right (Lab: On or Off; Check all: its count)
			b.right = Text(b, "GameFontDisable", nil, "RIGHT", -12, 0, "RIGHT")
		else
			RowArrow(b)
		end
		b.tool = tool
		b:SetScript("OnClick", function() tool.go() end)
		v.more[i] = b
		if tool.key == "all" then
			v.checkBusy = Busy(b, 110)
			v.checkBusy:SetPoint("RIGHT", b, "RIGHT", -12, 0)
		end
	end

	-- the rows shown: the older parts; the Lab's switch; Check all once the Lab is on and some supported addon is loaded
	function v.Refresh()
		local SL = ns.SupportLab
		local count = 0
		for _, b in ipairs(v.more) do
			local key = b.tool.key
			local on = SL ~= nil and (not b.tool.dev or key == "lab" or (S.lab and #SL.RebuildList() > 0))
			if on then
				count = count + 1
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", v.moreCard, "TOPLEFT", 2, -2 - (count - 1) * 32)
				b.line:SetShown(count > 1)
				if key == "lab" then b.right:SetText(S.lab and "On" or "Off") end
				if key == "all" then
					b.right:SetText("")
					if not v.checking and not v.checkDone then v.checkBusy:Rest("") end
				end
			end
			b:SetShown(on)
		end
		v.toolsShown = count
		v.moreCard:SetShown(count > 0)
		v.moreCard:SetHeight(count * 32 + 4)
		v:SetHeight(count * 32 + 4)
		return count * 32 + 4
	end
	AP.toolsView = v -- (the test reads its parts)
	return v
end

-- Find frames: other addons' frames Cinematic doesn't fade yet --------------------------------------
-- (Smart Find, Hover Find and the name search are the game's own old ones, FrameGuess.lua and
-- Frames.lua; this view only shows what they found, with Load.)
local FIND_ROW, FIND_MAX, FIND_MATCHES, MATCH_ROW = 44, 60, 8, 28

-- Numbers in order, case ignored: Raid2 before Raid10.
local function NameKey(name)
	return (name:lower():gsub("%d+", function(digits)
		return #digits < 10 and ("0"):rep(10 - #digits) .. digits or digits
	end))
end

-- An addon's unnamed frames, all on one row (FrameGuess.lua).
local function Unnamed(name)
	return ns.UNNAMED_PREFIX and name:sub(1, #ns.UNNAMED_PREFIX) == ns.UNNAMED_PREFIX
end

-- The rows whose frames sit inside these (ns.HeldRows): one pass for the whole list, none for an empty one.
local function HeldOf(names)
	if #names == 0 then return {} end
	local ask = {}
	for _, name in ipairs(names) do ask[name] = true end
	return ns.HeldRows(ask)
end

-- What was found, for the list: { rows = { { name, label, addon, guess, added, blocked, picked } }, toAdd = n }.
-- blocked: it holds several rows' frames, so it can't be added (guess names them).
-- Hover Find's picks so far come first (they join the list when it stops); the rest by name.
function AP.FoundList()
	local out = { rows = {}, toAdd = 0 }
	local db = ns.GetDB and ns.GetDB()
	if not (db and db.foundFrames and db.extraFrames) then return out end
	if ns.addModeToList and ns.GetPickedFrames then
		for _, name in ipairs(ns.GetPickedFrames()) do
			if not db.foundFrames[name] then
				out.rows[#out.rows + 1] = { name = name, label = name, addon = ns.FrameAddon(name) or "?", guess = L["Picked"],
					picked = true }
			end
		end
	end
	local names = {}
	for name, known in pairs(db.foundFrames) do
		-- (one whose addon isn't loaded now stays off: its row is with the addon when it's back)
		-- (nor one that has no frame now, but for one you added: Add could do nothing for it)
		if not known.dismissed and (not known.addon or ns.AddOnLoaded(known.addon))
			and (db.extraFrames[name] or ns.JoinedRow(name) or ns.FoundIsThere(name)) then names[#names + 1] = name end
	end
	table.sort(names, function(a, b) return NameKey(a) < NameKey(b) end)
	local held = HeldOf(names)
	for _, name in ipairs(names) do
		local known = db.foundFrames[name]
		local added = (db.extraFrames[name] or ns.JoinedRow(name)) and true or false
		local joins, says = ns.HeldSays(name, held[name])
		local blocked = joins == false and not added
		out.rows[#out.rows + 1] = { name = name, addon = known.addon or "?", added = added, blocked = blocked,
			label = Unnamed(name) and ("%s (%d)"):format(L["Its unnamed frames"], known.count or 0) or name,
			guess = says or ns.RowLabel and ns.RowLabel(known.follow) or L["Own row"] }
		-- (Load all takes the sure ones and the ones you chose here; the rest have their own Load)
		if not added and not blocked and (known.picked or ns.FoundSort(name, known, joins) == "ready") then
			out.rows[#out.rows].sure = true
			out.toAdd = out.toAdd + 1
		end
	end
	return out
end

-- Frames the player added themselves, however they did (a scan, Find frames, /cine add): { [addon] = { names } },
-- in order. One from no addon known is in none: All frames, under More, has it.
-- Cost: one pass over the added frames. A redraw asks once for all its rows (panel.Refresh keeps it meanwhile).
local owners
local function Owners()
	if owners then return owners end
	local out, mapped = {}, {}
	local db = ns.GetDB and ns.GetDB()
	local extra = db and db.extraFrames
	if type(extra) ~= "table" then return out end
	local function Put(addon, name)
		mapped[name] = true
		out[addon] = out[addon] or {}
		table.insert(out[addon], name)
	end
	-- (the addon it was added for first, then the one it was found to be from)
	for addon, names in pairs(type(db.frameMaps) == "table" and db.frameMaps or {}) do
		for name in pairs(type(names) == "table" and names or {}) do
			if (extra[name] or ns.JoinedRow(name)) and not mapped[name] then Put(addon, name) end
		end
	end
	-- (and the boxes that joined a row: they show as cards, not rows)
	for _, list in ipairs({ extra, db.joinedFrames or {} }) do
		for name, on in pairs(list) do
			if on and not mapped[name] then
				local known = db.foundFrames and db.foundFrames[name]
				local addon = known and known.addon or ns.FrameAddon and ns.FrameAddon(name)
				if addon then Put(addon, name) end
			end
		end
	end
	for _, names in pairs(out) do table.sort(names, function(a, b) return NameKey(a) < NameKey(b) end) end
	return out
end

function AP.AddedOf(addon) return Owners()[addon] or {} end

-- An added frame's name on its addon's page: without the addon's own.
local function AddedLabel(f)
	if Unnamed(f.name) then return L["Its unnamed frames"] end
	return f.name:sub(1, #f.owner) == f.owner and AP.ShortName(f.owner, f.name) or f.name
end

-- What a scan found for one addon and the player has not added: { rows = { { name, guess, says, follow, blocked,
-- sort } } the "ready" ones first, then the "unsure" (ns.FoundSort), ready = how many of them are, folded = likely
-- windows and pieces, named = known by name only, toAdd = how many Add all takes (the ready ones), skipped = how
-- many unnamed frames it made (nothing to save them by) }. A supported addon: only what an update brought.
function AP.ScanOf(addon)
	local out = { rows = {}, named = {}, folded = {}, ready = 0, toAdd = 0, skipped = 0 }
	local db = ns.GetDB and ns.GetDB()
	if not (db and db.foundFrames and db.extraFrames) then return out end
	local names, unsure = {}, {}
	local supported = ns.IsSupportedAddon(addon)
	for name, known in pairs(db.foundFrames) do
		if known.addon == addon and not known.dismissed and (known.update or not supported)
			and not db.extraFrames[name] and not ns.JoinedRow(name) and ns.FoundIsThere(name) then
			if ns.UNNAMED_PREFIX and name:sub(1, #ns.UNNAMED_PREFIX) == ns.UNNAMED_PREFIX then
				out.skipped = out.skipped + 1
			else
				names[#names + 1] = name
			end
		end
	end
	table.sort(names, function(a, b) return NameKey(a) < NameKey(b) end)
	local held = HeldOf(names)
	for _, name in ipairs(names) do
		local known = db.foundFrames[name]
		local follow = known.follow
		local joins, says = ns.HeldSays(name, held[name])
		local sort, why = ns.FoundSort(name, known, joins)
		-- (seen on screen: the list; known by its name only, never seen while it looked: the closed fold, but
		-- for one an update brought, which is news either way)
		local list = known.byName and not known.update and out.named or sort == "fold" and out.folded
			or sort == "ready" and out.rows or unsure
		list[#list + 1] = { name = name, addon = addon, follow = follow, blocked = joins == false, sort = sort,
			held = says, says = says or why, guess = says or ns.RowLabel and ns.RowLabel(follow) or L["Own row"] }
	end
	out.ready, out.toAdd = #out.rows, #out.rows
	for _, f in ipairs(unsure) do out.rows[#out.rows + 1] = f end
	return out
end

-- How many frames an update brought, by addon, for the list's lines (the folded ones not counted).
-- Cost: one pass over the found frames a redraw; an addon with none costs nothing more.
local news
local function News()
	if news then return news end
	local out, db = {}, ns.GetDB and ns.GetDB()
	local has = {}
	for _, known in pairs(db and db.foundFrames or {}) do
		if known.update and known.addon and not known.dismissed then has[known.addon] = true end
	end
	for addon in pairs(has) do
		local n = #AP.ScanOf(addon).rows
		if n > 0 then out[addon] = n end
	end
	return out
end
function AP.NewOf(addon) return News()[addon] or 0 end

-- Found rows put away: dismissed (kept on file, so a scan does not list them again) and brought back.
-- name: one frame; nil: every row waiting for the addon.
function AP.Dismiss(addon, name)
	local db = ns.GetDB and ns.GetDB()
	if not (db and db.foundFrames) then return 0 end
	local n = 0
	local scan = AP.ScanOf(addon)
	for _, f in ipairs(scan.rows) do
		local known = db.foundFrames[f.name]
		if known and (name == nil or name == f.name) then known.dismissed = true n = n + 1 end
	end
	-- (one in a closed fold: its X puts just that one away)
	for _, list in ipairs(name and { scan.named, scan.folded } or {}) do
		for _, f in ipairs(list) do
			if f.name == name then db.foundFrames[name].dismissed = true n = n + 1 end
		end
	end
	return n
end

local function ClearedNames(addon)
	local out, db = {}, ns.GetDB and ns.GetDB()
	if not (db and db.foundFrames and db.extraFrames) then return out end
	local supported = ns.IsSupportedAddon(addon)
	for name, known in pairs(db.foundFrames) do
		if known.addon == addon and known.dismissed and (known.update or not supported) and not db.extraFrames[name]
			and ns.FoundIsThere(name)
			and not (ns.UNNAMED_PREFIX and name:sub(1, #ns.UNNAMED_PREFIX) == ns.UNNAMED_PREFIX) then
			out[#out + 1] = name
		end
	end
	return out
end

function AP.ClearedOf(addon) return #ClearedNames(addon) end

function AP.Restore(addon)
	local db = ns.GetDB()
	for _, name in ipairs(ClearedNames(addon)) do db.foundFrames[name].dismissed = nil end
end

-- The frames whose name (or addon) holds what is typed, not on the list yet: names starting with it first,
-- then the shortest (an addon's main window before its parts). frames: ns.FindAddableFrames().
function AP.FindMatches(frames, query)
	local q = (query or ""):match("^%s*(.-)%s*$"):lower()
	local out = {}
	if q == "" or not frames then return out end
	local listed = ns.GetDB().foundFrames
	for _, entry in ipairs(frames) do
		local known = listed[entry.name]
		if entry.lower:find(q, 1, true) and not (known and not known.dismissed) then out[#out + 1] = entry end
	end
	table.sort(out, function(a, b)
		local aStarts, bStarts = a.lower:sub(1, #q) == q, b.lower:sub(1, #q) == q
		if aStarts ~= bStarts then return aStarts end
		if #a.name ~= #b.name then return #a.name < #b.name end
		return a.name < b.name
	end)
	return out
end

local GREEN = PILL.ok[2]

local function BuildFind(v)
	v.back = Button(v, BACK, 90, 22, false, function() AP.Home() end)
	v.back:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -4)
	v.title = Text(v, "GameFontNormalHuge", L["Find frames"], "TOPLEFT", 0, -40, "LEFT", 300)
	-- the one main action here: Load every frame on the list (only while some wait)
	v.loadAll = Button(v, L["Load all"], 100, 24, true, function()
		v.flash = v.flash or {}
		for _, f in ipairs(AP.FoundList().rows) do
			if f.sure then
				ns.AdoptFoundFrame(f.name, true)
				v.flash[f.name] = true
			end
		end
		if AP.refreshExtras then AP.refreshExtras() end
		AP.RedrawFind()
	end)
	v.loadAll:SetPoint("TOPRIGHT", v, "TOPRIGHT", -40, -44)
	-- the search (by frame or addon name), then Hover Find and Smart Find
	v.search = CreateFrame("EditBox", nil, v)
	v.search:SetSize(W - 40 - 2 * 100 - 16, 24)
	v.search:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -78)
	v.search:SetAutoFocus(false)
	v.search:SetFontObject("GameFontHighlight")
	v.search:SetTextInsets(10, 10, 0, 0)
	Round(v.search, { 0.1, 0.1, 0.11, 1 }, { 0.3, 0.3, 0.32, 0.85 }, 5)
	v.hint = Text(v.search, "GameFontHighlight", L["Frame or addon name"], "LEFT", 10, 0, "LEFT")
	v.hint:SetTextColor(0.62, 0.62, 0.64)
	v.search:SetScript("OnTextChanged", function(self)
		v.query = self:GetText() or ""
		v.hint:SetShown(v.query == "" and not self:HasFocus())
		AP.RedrawFind()
	end)
	v.search:SetScript("OnEditFocusGained", function()
		v.hint:Hide()
		v.frames = nil -- (a fresh look at the frames each time you start searching: addons make them as they go)
	end)
	v.search:SetScript("OnEditFocusLost", function(self) v.hint:SetShown((self:GetText() or "") == "") end)
	v.search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	v.smart = Button(v, L["Smart Find"], 96, 24, false, function()
		if ns.SmartFindLeft() then
			ns.StopSmartFind()
		else
			ns.StartSmartFind(AP.RedrawFind)
		end
	end)
	v.smart:SetPoint("TOPRIGHT", v, "TOPRIGHT", -40, -78)
	v.hover = Button(v, L["Hover Find"], 96, 24, false, function() ns.ToggleAddMode(true) AP.RedrawFind() end)
	v.hover:SetPoint("RIGHT", v.smart, "LEFT", -8, 0)
	v.search:SetPoint("RIGHT", v.hover, "LEFT", -12, 0) -- (what the two leave it)
	-- what is going on, in one line
	v.busy = Busy(v, 420)
	v.busy:SetPoint("TOPLEFT", v, "TOPLEFT", 4, -114)
	-- the name search's matches: a card over the list while something is typed
	v.matchCard = CreateFrame("Frame", nil, v)
	v.matchCard:SetWidth(W - 40)
	Round(v.matchCard, GROUP, GROUP_EDGE, 6)
	v.matchRows = {}
	for i = 1, FIND_MATCHES + 1 do
		local row = CreateFrame("Button", nil, v.matchCard)
		row:SetSize(W - 44, MATCH_ROW)
		row:SetPoint("TOPLEFT", v.matchCard, "TOPLEFT", 2, -2 - (i - 1) * MATCH_ROW)
		row.hl = row:CreateTexture(nil, "BACKGROUND")
		row.hl:SetAllPoints()
		row.hl:SetColorTexture(1, 1, 1, 0.06)
		row.hl:Hide()
		row.name = Text(row, "GameFontHighlight", nil, "LEFT", 12, 0, "LEFT", 300)
		row.source = Text(row, "GameFontDisableSmall", nil, "RIGHT", -12, 0, "RIGHT", 180)
		row:SetScript("OnEnter", function(self)
			self.hl:Show()
			if self.entry and ns.MarkFrame then ns.MarkFrame(self.entry.name) end -- (marked on screen while the mouse is on it)
		end)
		row:SetScript("OnLeave", function(self)
			self.hl:Hide()
			if ns.MarkFrame then ns.MarkFrame(nil) end
		end)
		row:SetScript("OnClick", function(self)
			if not self.entry then return end
			if ns.MarkFrame then ns.MarkFrame(nil) end
			ns.NoteFoundFrame(self.entry.name) -- (on the list below, to Load: it eases in there)
			AP.RedrawFind()
		end)
		row:Hide()
		v.matchRows[i] = row
	end
	-- the list: one rounded card, a row a line (as the home's)
	v.listCard = CreateFrame("Frame", nil, v)
	v.listCard:SetWidth(W - 40)
	Round(v.listCard, GROUP, GROUP_EDGE, 6)
	v.rows = {}
	for i = 1, FIND_MAX do
		local row = CreateFrame("Frame", nil, v.listCard)
		row:SetSize(W - 44, FIND_ROW)
		row:SetPoint("TOPLEFT", v.listCard, "TOPLEFT", 2, -2 - (i - 1) * FIND_ROW)
		if i > 1 then
			row.line = row:CreateTexture(nil, "ARTWORK")
			row.line:SetPoint("TOPLEFT", row, "TOPLEFT", 8, 0)
			row.line:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, 0)
			row.line:SetHeight(1)
			row.line:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
		end
		row.dot = Dot(row)
		row.dot:SetPoint("LEFT", row, "LEFT", 12, 0)
		-- the frame, and under it its addon and the row it would follow (as the home's name and line)
		row.name = Text(row, "GameFontHighlight", nil, "TOPLEFT", 28, -6, "LEFT", 420)
		row.name:SetWordWrap(false)
		row.sub = Text(row, "GameFontDisableSmall", nil, "TOPLEFT", 28, -23, "LEFT", 420)
		row.sub:SetWordWrap(false)
		-- (its full words in a tip while cut short; the Load button is past them)
		if ns.LabelHover then
			ns.LabelHover(row, row.name)
			ns.LabelHover(row, row.sub)
		end
		row.load = Button(row, L["Load"], 60, 22, false, function(self)
			ns.AdoptFoundFrame(row.frameName)
			v.flash = v.flash or {}
			v.flash[row.frameName] = true
			if AP.refreshExtras then AP.refreshExtras() end
			AP.RedrawFind()
		end)
		row.load:SetPoint("RIGHT", row, "RIGHT", -8, 0)
		row.loaded = Text(row, "GameFontNormalSmall", L["Loaded"], "RIGHT", -14, 0, "RIGHT")
		row.loaded:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
		row:Hide()
		v.rows[i] = row
	end
	v.empty = Text(v, "GameFontHighlightLarge", L["Nothing found yet"], "TOP", 0, -200, "CENTER", W - 80)
	v.empty:SetTextColor(0.62, 0.62, 0.64)
	v.seen = {}

	-- Coming into the view (AP.EnterFind): what is on the list is not "new", the frames are looked at afresh,
	-- and a Hover Find turned on or off elsewhere (/cine add mode) redraws it too (hooked once, after the old
	-- Find frames part set its own).
	-- (Not OnShow / OnHide: Options.lua's Layout hides and shows the whole part on every redraw.)
	function v.Enter()
		v.primed = false
		v.frames = nil
		wipe(v.seen)
		if ns.MarkFrame then ns.MarkFrame(nil) end
		if not v.hooked then
			v.hooked = true
			local prev = ns.OnAddModeChanged
			ns.OnAddModeChanged = function()
				if prev then prev() end
				AP.RedrawFind()
			end
		end
	end

	function v.Refresh()
		local list = AP.FoundList()
		local smartLeft = ns.SmartFindLeft and ns.SmartFindLeft()
		local hovering = ns.IsAddModeOn and ns.IsAddModeOn() and ns.addModeToList
		-- the buttons say what they do now (Stop while they run), lit while they do
		v.smart:SetLabel(smartLeft and L["Stop %ds"]:format(smartLeft) or L["Smart Find"])
		v.smart:Paint(smartLeft ~= nil, false)
		v.hover:SetLabel(hovering and L["Stop"] or L["Hover Find"])
		v.hover:Paint(hovering and true or false, false)
		v.loadAll:SetShown(list.toAdd > 0)
		v.loadAll:SetLabel(list.toAdd > 1 and (L["Load all"] .. " " .. list.toAdd) or L["Load all"])
		-- (Hover Find's picks count up while it is on: a look once a second, only then)
		if hovering and not v.tick then
			v.tick = C_Timer.NewTicker(1, function()
				if v:IsVisible() and ns.IsAddModeOn() then
					AP.RedrawFind()
				else
					v.tick:Cancel()
					v.tick = nil
				end
			end)
		end
		-- one line: what runs (the count so far), else what is on the list
		local n = #list.rows
		local found = L["%d found"]:format(n)
		if smartLeft then
			v.busy:Run(L["Smart Find · %ds left · %s"]:format(smartLeft, found))
		elseif hovering then
			local picked = ns.GetPickedFrames and #ns.GetPickedFrames() or 0
			v.busy:Run(L["Hover Find · %d picked"]:format(picked))
		elseif n > 0 then
			v.busy:Rest(found, list.toAdd > 0 and "new" or "ok")
		else
			v.busy:Rest("")
		end
		-- the name search's matches
		local y = 150
		if (v.query or "") ~= "" and ns.FindAddableFrames then
			v.frames = v.frames or ns.FindAddableFrames()
			v.matches = AP.FindMatches(v.frames, v.query)
		else
			v.matches = {}
		end
		local m = #v.matches
		local lines = math.min(m, FIND_MATCHES)
		-- a name already on the list below needs no "Nothing found" above it
		local onList = false
		if m == 0 and (v.query or "") ~= "" then
			local q = v.query:lower()
			for _, e in ipairs(list.rows) do
				if e.name:lower():find(q, 1, true) then onList = true break end
			end
		end
		if (v.query or "") ~= "" and not onList then lines = lines + ((m == 0 or m > FIND_MATCHES) and 1 or 0) end
		for i, row in ipairs(v.matchRows) do
			local entry = v.matches[i]
			if i <= math.min(m, FIND_MATCHES) then
				row.entry = entry
				row.name:SetText(entry.name)
				row.name:SetTextColor(1, 0.82, 0)
				row.source:SetText(entry.source or "")
				row:Show()
			elseif i == lines and lines > math.min(m, FIND_MATCHES) then
				row.entry = nil
				row.name:SetText(m == 0 and L["Nothing found"] or L["%d more: type more"]:format(m - FIND_MATCHES))
				row.name:SetTextColor(0.62, 0.62, 0.64)
				row.source:SetText("")
				row:Show()
			else
				row.entry = nil
				row:Hide()
			end
		end
		v.matchCard:SetShown(lines > 0)
		if lines > 0 then
			v.matchCard:ClearAllPoints()
			v.matchCard:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
			v.matchCard:SetHeight(lines * MATCH_ROW + 4)
			y = y + lines * MATCH_ROW + 4 + 12
		end
		-- the found list
		local shown = math.min(n, FIND_MAX)
		for i, row in ipairs(v.rows) do
			local it = list.rows[i]
			if it and i <= shown then
				row.frameName = it.name
				row.name:SetText(it.label)
				row.sub:SetText(it.addon .. " " .. ns.DOT .. " " .. it.guess)
				row.dot:Set(it.added and "ok" or "new")
				row.load:SetShown(not it.added and not it.picked and not it.blocked)
				row.loaded:SetShown(it.added)
				row:Show()
				-- a row that comes while you watch eases in with a gold wash; one just loaded washes green
				if v.primed and not v.seen[it.name] then
					FadeIn(row)
					Flash(row, GOLD)
				end
				v.seen[it.name] = true
				if v.flash and v.flash[it.name] then
					Flash(row, GREEN)
					v.flash[it.name] = nil
				end
			else
				row.frameName = nil
				row:Hide()
			end
		end
		v.primed = true
		v.list = list
		v.listCard:SetShown(shown > 0)
		v.empty:SetShown(n == 0 and lines == 0)
		if shown > 0 then
			v.listCard:ClearAllPoints()
			v.listCard:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
			v.listCard:SetHeight(shown * FIND_ROW + 4)
			y = y + shown * FIND_ROW + 4
		end
		-- "Look in the background", at the foot (the old Find frames part's own tick, put here by Options.lua)
		if AP.background then
			y = math.max(y + 10, 250)
			AP.background:ClearAllPoints()
			AP.background:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -y)
			y = y + 26
		end
		return math.max(y + 20, 300)
	end
end

-- Detail: one addon ------------------------------------------------------------------------------
local LABEL_W = 200
local gridRows = {} -- known.key -> its Loaded-page row, made the first time
AP.gridRows = gridRows -- (for the test)

-- The Loaded page's row for one of the addon's rows (Options.lua's MakeRow): its Always tick and its
-- rules, the same keys, so a change here is a change there.
local function GridRowOf(parent, known)
	local row = gridRows[known.key]
	if row then
		row.hit:SetParent(parent)
		row.label:SetParent(parent)
		row.grid:SetParent(parent)
		return row
	end
	row = {}
	-- the row's hit area (name and grid): a soft gold wash under the mouse, and its frames outlined and kept up
	-- on screen (RowPeek.lua, as the added frames' rows). The frames are the ones Frames.lua found for this
	-- row, asked when the mouse comes (ns.managed), never while it is elsewhere. Made first: it sits under the row.
	row.hit = CreateFrame("Frame", nil, parent)
	row.hit.hl = row.hit:CreateTexture(nil, "BACKGROUND")
	row.hit.hl:SetAllPoints()
	row.hit.hl:SetColorTexture(1, 0.82, 0, 0.09)
	row.hit.hl:Hide()
	row.hit:Hide()
	if ns.PeekRegisterRefs then
		ns.PeekRegisterRefs(row.hit, function()
			local refs = {}
			for _, entry in ipairs(ns.managed or {}) do
				if entry.addonKey == known.key and entry.frame then
					refs[#refs + 1] = { frame = entry.frame, look = "on", keep = true }
				end
			end
			return refs
		end, "addons-row", function(on) row.hit.hl:SetShown(on) row.hit.hot = on end)
	end
	row.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetWidth(LABEL_W - 18)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	row.label:SetText(known.short or known.label)
	local item = "addon:" .. known.key
	local function Key() return item end
	local function SetAlways(value) ns.SetAddonFramesOn(known.key, not value) end
	-- the old Loaded page's columns: Always, then the Standard Frames page's dropdowns
	local columns = { { L["Always"] } }
	for c = 2, #(ns.FRAME_COLUMNS or columns) do columns[c] = ns.FRAME_COLUMNS[c] end
	AP.gridColumns = #columns -- (the test reads it: the rows carry every dropdown column)
	local parts = ns.ListRowParts(Key, columns, nil, SetAlways)
	row.grid = ns.GridRow(ns.GRID_KIT, parent, LABEL_W, { edit = true }, {
		band = 1, dot = true,
		dotInfo = function() return ns.AddonFightLines and ns.AddonFightLines(known.key) end,
		always = { isOn = function() return not ns.IsAddonFramesOn(known.key) end, set = SetAlways,
			tip = L["Show %s the whole time in CineMode.%s"]:format(known.about or known.label, "") },
		menus = parts.menus,
		rule = { key = Key, label = function() return known.label end, grid = parts.grid, words = parts.words, apply = parts.apply },
	})
	gridRows[known.key] = row
	return row
end

-- The same row for a frame the player added from a scan: its Always tick and the dropdowns, by the key
-- "extra:<frame>" (the Custom frames list's: a change here is a change there).
local extraGrid = {}
local function ExtraRowOf(parent, name)
	local row = extraGrid[name]
	if row then
		row.hit:SetParent(parent)
		row.remove:SetParent(parent)
		row.label:SetParent(parent)
		row.grid:SetParent(parent)
		return row
	end
	row = {}
	-- the row's hit area (name and grid): a soft gold wash under the mouse, and the frame outlined and kept up
	-- on screen (RowPeek.lua, as the Scan frames and Conflicts pages' rows). Made first: it sits under the row.
	row.hit = CreateFrame("Frame", nil, parent)
	row.hit.hl = row.hit:CreateTexture(nil, "BACKGROUND")
	row.hit.hl:SetAllPoints()
	row.hit.hl:SetColorTexture(1, 0.82, 0, 0.08)
	row.hit.hl:Hide()
	row.hit:Hide()
	if ns.PeekRegisterRefs then
		ns.PeekRegisterRefs(row.hit, function()
			local frame = _G[name]
			return frame and { { frame = frame, look = "on", keep = true } } or {}
		end, "addons-added", function(on) row.hit.hl:SetShown(on) row.hit.hot = on end)
	end
	row.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetWidth(LABEL_W - 18)
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	local item = "extra:" .. name
	local function Key() return item end
	local function SetKept(value) ns.SetFrameKept(name, value) end
	local columns = { { L["Always"] } }
	for c = 2, #(ns.FRAME_COLUMNS or columns) do columns[c] = ns.FRAME_COLUMNS[c] end
	local parts = ns.ListRowParts(Key, columns, nil, SetKept)
	row.grid = ns.GridRow(ns.GRID_KIT, parent, LABEL_W, { edit = true }, {
		band = 1, dot = true,
		always = { isOn = function() local db = ns.GetDB() return db and db.ignoredFrames and db.ignoredFrames[name] and true or false end,
			set = SetKept, tip = L["Keeps this frame shown the whole time in CineMode."] },
		menus = parts.menus,
		rule = { key = Key, label = function() return name end, grid = parts.grid, words = parts.words, apply = parts.apply },
		cells = function() return "full" end,
	})
	-- Remove: takes the frame off this addon (its saved row and its Custom frames entry both)
	row.remove = Button(parent, "X", 22, 20, false, function()
		local a = row.owner or S.addon -- (on a suite's page: the module it's from)
		if a and ns.FrameMapRemove then ns.FrameMapRemove(a, name) end
		if AP.refreshExtras then AP.refreshExtras() end
		AP.Redraw()
	end)
	row.remove:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Remove"])
		GameTooltip:Show()
	end)
	row.remove:HookScript("OnLeave", function() GameTooltip:Hide() end)
	row.remove:Hide()
	extraGrid[name] = row
	AP.extraRows = extraGrid -- (for the test)
	return row
end

local function BuildDetail(v)
	-- (a module's back goes to its suite, named on the button; everything else goes to the list)
	v.back = Button(v, BACK, 130, 22, false, function()
		local parent = v.backTo
		if parent then AP.Open(parent, nil, true) else AP.Home() end
	end)
	v.back:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -4)
	-- Scan its frames (an addon we have no support for): top right on the title line, as Find frames is on
	-- the home. Smart Find's look, for this addon: it keeps watching a while for windows opened after.
	v.scanBtn = Button(v, L["Scan"], 140, 24, true, function()
		local a = S.addon
		if ns.SmartFindLeft and ns.SmartFindLeft() then
			ns.StopSmartFind()
		elseif a and ns.StartSmartFind then
			S.scanned[a], S.scanSeen, S.scanPrimed = true, {}, false
			S.scanFor = a
			-- each tick: still on this addon's page, with the settings up? else the scan ends (not OnHide:
			-- Layout hides and shows the part on every redraw, so a tick looks at where the page is)
			ns.StartSmartFind(function()
				if S.view ~= "detail" or S.addon ~= S.scanFor or not (panel and panel:IsVisible()) then
					ns.StopSmartFind()
					return
				end
				AP.Redraw()
			end)
		end
	end)
	v.scanBtn:SetPoint("TOPRIGHT", v, "TOPRIGHT", -42, -48)
	v.scanBtn:Hide()
	-- a suite's module cards (three across), made as needed
	v.cards = {}
	local function Card(i)
		local c = v.cards[i]
		if c then return c end
		c = CreateFrame("Button", nil, v.body)
		c:SetSize((W - 40 - 16) / 3, 44)
		Round(c, CARD, CARD, 10)
		c.tile = Tile(c, 26, "A")
		c.tile:SetPoint("LEFT", c, "LEFT", 8, 0)
		c.name = Text(c, "GameFontHighlightSmall", nil, "TOPLEFT", 42, -8, "LEFT", (W - 40 - 16) / 3 - 50)
		c.name:SetWordWrap(false)
		c.sub = Text(c, "GameFontDisableSmall", nil, "TOPLEFT", 42, -24, "LEFT", (W - 40 - 16) / 3 - 50)
		c.hl = c:CreateTexture(nil, "HIGHLIGHT")
		c.hl:SetAllPoints()
		c.hl:SetColorTexture(1, 1, 1, 0.07)
		c:SetScript("OnClick", function(self) if self.addon then AP.Open(self.addon) end end)
		v.cards[i] = c
		return c
	end
	v.tile = Tile(v, 48, "A")
	v.tile:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -40)
	v.title = Text(v, "GameFontNormalHuge", nil, "TOPLEFT", 60, -42, "LEFT", 420)
	-- under the name: a dot and the state's word, then the line ("2 rows")
	v.dot = Dot(v)
	v.dot:SetPoint("TOPLEFT", v, "TOPLEFT", 61, -76)
	v.pill = Text(v, "GameFontNormalSmall", nil, "TOPLEFT", 76, -73, "LEFT")
	v.sub = Text(v, "GameFontDisableSmall", nil, "LEFT", 0, 0, "LEFT", 300)
	v.sub:SetPoint("LEFT", v.pill, "RIGHT", 10, 0)
	v.gridCard = CreateFrame("Frame", nil, v) -- the Frames grid's rounded card (made before the grid, so it sits under it)
	Round(v.gridCard, GROUP, GROUP_EDGE, 6)
	v.gridCard:Hide()
	-- (no tabs: the sections stack, each under its small heading; the Frames heading shows only when
	-- another section follows)
	v.frameHead = Text(v, "GameFontDisable", L["Frames"], "TOPLEFT", 4, -108)
	v.heads = CreateFrame("Frame", nil, v)
	v.heads:SetSize(W - 40, 20)
	v.heads:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -142)
	ns.GridHeadings(ns.GRID_KIT, v.heads, v.heads, LABEL_W, { edit = true })
	v.heads:Hide()
	v.body = CreateFrame("Frame", nil, v)
	v.body:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -142)
	-- (the grid's headings sit at the body's top; its rows start 28 under it)
	v.body:SetSize(W - 40, 10)
	v.scanBusy = Busy(v.body, 420) -- (what a scan is doing, a line under the title while it runs)
	v.scanBusy:Hide()
	-- a thin bar under that line that fills as the watch runs out
	v.scanBar = CreateFrame("Frame", nil, v.body)
	v.scanBar:SetSize(420, 3)
	v.scanBar.back = v.scanBar:CreateTexture(nil, "BACKGROUND")
	v.scanBar.back:SetAllPoints()
	v.scanBar.back:SetColorTexture(0.15, 0.15, 0.16, 1)
	v.scanBar.fill = v.scanBar:CreateTexture(nil, "ARTWORK")
	v.scanBar.fill:SetPoint("TOPLEFT")
	v.scanBar.fill:SetPoint("BOTTOMLEFT")
	v.scanBar.fill:SetWidth(1)
	v.scanBar.fill:SetColorTexture(1, 0.82, 0, 1)
	v.scanBar:Hide()
	-- Add all: small, over the Add column (on the Found heading's line); shown while two or more wait
	v.addAll = Button(v.body, L["Add all"], 62, 22, true, function()
		local a = S.addon
		if not a then return end
		-- (the ready ones of the cards on the page)
		for _, f in ipairs(v.listed) do
			if f.sort == "ready" and ns.FrameMapAccept(f.addon, f.name, f.follow) then S.scanFlash[f.name] = true end
		end
		if AP.refreshExtras then AP.refreshExtras() end
		AP.Redraw()
	end)
	v.addAll:Hide()
	-- Clear: beside Add all, puts every waiting row away (a scan does not bring them back; "Show cleared" does)
	v.clearAll = Button(v.body, L["Clear"], 54, 22, false, function()
		local n = 0
		for _, f in ipairs(v.listed) do n = n + AP.Dismiss(f.addon, f.name) end
		if n > 0 then AP.Redraw() end
	end)
	v.clearAll:Hide()
	v.listed = {} -- the found frames whose cards are on the page (Add all's and Clear's)
	v.pool = {} -- text lines and buttons of the tab bodies, hidden each refresh
	v.used = 0
	local function Next(kind)
		v.used = v.used + 1
		local item = v.pool[v.used]
		if not item or item.kind ~= kind then
			item = { kind = kind }
			if kind == "text" then
				item.fs = Text(v.body, "GameFontHighlight", nil, "TOPLEFT", 0, 0, "LEFT", W - 80)
			elseif kind == "row" then
				item.frame = CreateFrame("Frame", nil, v.body)
				item.frame:SetSize(W - 40, 40)
				Round(item.frame, CARD, CARD, 10)
				item.name = Text(item.frame, "GameFontHighlight", nil, "LEFT", 12, 6, "LEFT", 300)
				item.sub = Text(item.frame, "GameFontDisableSmall", nil, "LEFT", 12, -9, "LEFT", 300)
				item.name:SetWordWrap(false) -- (too long: ends in ..., never under the buttons)
				item.sub:SetWordWrap(false)
				-- the picker's span: an unseen frame as wide as a choice row's pills (Segments sizes it)
				item.track = CreateFrame("Frame", nil, item.frame)
				item.track:SetHeight(28)
				item.track:Hide()
				item.b = {}
				for i = 1, 3 do
					item.b[i] = Button(item.frame, "", 58, 22, false, function() end)
					item.b[i]:SetPoint("RIGHT", item.frame, "RIGHT", -10 - (3 - i) * 62, 0)
					item.b[i]:SetFrameLevel(item.track:GetFrameLevel() + 1)
					-- (a long name is cut to fit: its whole name is the tooltip)
					item.b[i]:HookScript("OnEnter", function(self)
						if self.tip then
							GameTooltip:SetOwner(self, "ANCHOR_TOP")
							GameTooltip:SetText(self.tip)
							GameTooltip:Show()
						end
					end)
					item.b[i]:HookScript("OnLeave", function(self) if self.tip then GameTooltip:Hide() end end)
				end
				-- a found row's X (puts it away), at the row's end; its Add moves in to make room
				item.dismiss = Button(item.frame, "X", 22, 22, false, function() end)
				item.dismiss:SetPoint("RIGHT", item.frame, "RIGHT", -10, 0)
				item.dismiss:HookScript("OnEnter", function(self)
					GameTooltip:SetOwner(self, "ANCHOR_TOP")
					GameTooltip:SetText(item.dismissTip or L["Clear"])
					GameTooltip:Show()
				end)
				item.dismiss:HookScript("OnLeave", function() GameTooltip:Hide() end)
				item.dismiss:Hide()
			elseif kind == "btn" then
				item.btn = Button(v.body, "", 190, 28, false, function() end)
			elseif kind == "link" then
				-- a row at the foot of a card: gold words, no box, a lighter wash under the mouse
				item.btn = CreateFrame("Button", nil, v.body)
				item.btn:SetSize(W - 48, 28)
				item.btn.hl = item.btn:CreateTexture(nil, "BACKGROUND")
				item.btn.hl:SetAllPoints()
				item.btn.hl:SetColorTexture(1, 1, 1, 0.06)
				item.btn.hl:Hide()
				item.btn.text = Text(item.btn, "GameFontNormal", nil, "LEFT", 8, 0, "LEFT")
				item.btn:SetScript("OnEnter", function(self) self.hl:Show() end)
				item.btn:SetScript("OnLeave", function(self) self.hl:Hide() end)
			end
			v.pool[v.used] = item
		end
		return item
	end
	local function Reset()
		for _, item in ipairs(v.pool) do
			if item.fs then item.fs:Hide() end
			if item.frame then item.frame:Hide() end
			if item.btn then item.btn:Hide() end
		end
		for _, row in pairs(gridRows) do row.label:Hide() row.grid:Hide() row.hit:Hide() end
		for _, c in ipairs(v.cards) do c:Hide() end
		for _, row in pairs(extraGrid) do row.label:Hide() row.grid:Hide() row.remove:Hide() row.hit:Hide() end
		v.addAll:Hide()
		v.clearAll:Hide()
		v.scanBusy:Hide()
		v.scanBar:Hide()
		v.gridCard:Hide()
		v.used = 0
		wipe(v.listed)
	end

	local function Line(text, y, dim)
		local item = Next("text")
		item.fs:ClearAllPoints()
		item.fs:SetPoint("TOP", v.body, "TOP", 0, -y)
		item.fs:SetJustifyH("CENTER")
		item.fs:SetText(text)
		item.fs:SetFontObject(dim and "GameFontDisable" or "GameFontHighlightLarge")
		item.fs:Show()
	end
	local function Action(label, y, primary, fn)
		local item = Next("btn")
		item.btn:ClearAllPoints()
		item.btn:SetPoint("TOP", v.body, "TOP", 0, -y)
		item.btn:SetLabel(label)
		item.btn:Action(primary)
		item.btn:SetScript("OnClick", fn)
		item.btn:Show()
	end
	local function Link(label, x, y, fn, center)
		local item = Next("link")
		item.btn:ClearAllPoints()
		item.btn:SetPoint("TOPLEFT", v.body, "TOPLEFT", x, -y)
		item.btn.text:ClearAllPoints()
		if center then
			item.btn.text:SetPoint("CENTER", item.btn, "CENTER", 0, 0)
		else
			item.btn.text:SetPoint("LEFT", item.btn, "LEFT", 8, 0)
		end
		item.btn.text:SetText(label)
		item.btn:SetScript("OnClick", fn)
		item.btn.hl:Hide()
		item.btn:Show()
	end
	-- a section's small heading at y; returns where its rows start
	local function Head(text, y)
		local item = Next("text")
		item.fs:ClearAllPoints()
		item.fs:SetPoint("TOPLEFT", v.body, "TOPLEFT", 4, -y)
		item.fs:SetJustifyH("LEFT")
		item.fs:SetText(text)
		item.fs:SetFontObject("GameFontDisable")
		item.fs:Show()
		return y + 20
	end
	-- choice: a Conflicts or Links row, drawn as the Tint page's cards (dark fill, a clear grey edge)
	local function CardRow(y, name, sub, choice)
		local item = Next("row")
		item.frame:ClearAllPoints()
		item.frame:SetPoint("TOPLEFT", v.body, "TOPLEFT", 0, -y)
		item.name:SetText(name)
		item.name:SetTextColor(1, 1, 1) -- (a pooled card may have been a "frames gone" one)
		item.sub:SetText(sub or "")
		for i = 1, 3 do item.b[i]:Hide() item.b[i]:SetWidth(58) item.b[i].text:SetWidth(0) item.b[i].tip = nil end
		item.track:Hide()
		item.name:SetWidth(300)
		item.sub:SetWidth(300)
		item.dismiss:Hide()
		item.dismissTip = nil
		item.b[3]:ClearAllPoints()
		item.b[3]:SetPoint("RIGHT", item.frame, "RIGHT", -10, 0)
		-- (a pooled card may have been a found frame's: let go of its hover, and its wash)
		if ns.PeekForget then ns.PeekForget(item.frame) end
		if choice then
			Round(item.frame, { 0.09, 0.09, 0.1, 1 }, { 0.3, 0.3, 0.32, 0.85 }, 10)
		else
			Round(item.frame, CARD, CARD, 10)
		end
		item.frame:Show()
		return item
	end

	function v.Refresh()
		local a = S.addon
		local entry = { name = a, loaded = ns.AddOnLoaded(a) }
		for _, e in ipairs(EntriesNow()) do
			if e.name == a then entry = e break end -- (the test's stand-in list says too)
		end
		local state, sub, kind = AP.StateOf(entry)
		v.backTo = entry.parent
		v.back:SetLabel(v.backTo and ("< " .. v.backTo) or BACK)
		v.tile:Set(a)
		v.title:SetText(a)
		PillText(v.pill, state)
		v.sub:SetText(sub == (PILL[state] or PILL.nodata)[1] and "" or sub) -- (not the same word twice)
		v.dot:Set(state)
		local tabs = AP.Tabs(a, state, S.lab)
		local has = {}
		for _, t in ipairs(tabs) do has[t] = true end
		-- the body sits under the Frames heading, or right under the header when Frames is the only section
		-- (a suite draws its own headings: Conflicts, Links, Frames, Modules, in that order)
		v.frameHead:SetShown(#tabs > 1 and not has.Modules)
		local top = (#tabs > 1 and not has.Modules) and 132 or 114
		v.body:ClearAllPoints()
		v.body:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
		v.heads:ClearAllPoints()
		v.heads:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -top)
		v.heads:Hide()
		-- Scan its frames: only for an addon we have no support for (one that is on)
		local scannable = Scannable(kind, state)
		v.scanBtn:SetShown(scannable)
		if scannable then
			-- one word, Scan; while it runs the seconds left and Stop; after, Scan again
			local running = ns.SmartFindLeft and ns.SmartFindLeft()
			local scanned = AP.ScanOf(a)
			local have = #AP.AddedOf(a) + #scanned.rows + #scanned.named + #scanned.folded
			v.scanBtn:SetLabel(running and L["%ds · Stop"]:format(running)
				or ((have > 0 or S.scanned[a]) and L["Scan again"] or L["Scan"]))
			v.scanBtn:Action(not running and have == 0)
			if running then v.scanBtn:Paint(true, false) end
		end
		Reset()
		local y = 0
		-- Conflicts and Links: for a suite they come first (and gather its modules'), else after the frames
		local function Gap() return (has.Modules and y == 0) and 0 or 16 end -- (nothing above a suite's first section)
		-- A choice row's picker: a rounded pill per choice, each sized to its words (a long name is cut at
		-- 130 px and its whole name is the tooltip), the picked one dark gold with a gold edge, the others
		-- dark with a grey edge; amber words while none is picked. The label column gets what is left of the card.
		local function Segments(item, choices)
			local x, total = -10, 0
			for i = #choices, 1, -1 do
				local c, b = choices[i], item.b[i]
				b:SetLabel(c.label)
				local tw = b.text:GetStringWidth()
				local w = math.min(130, math.floor(tw) + 24)
				b.tip = tw + 24 > 130 and c.label or nil
				b:SetWidth(w)
				b:ClearAllPoints()
				b:SetPoint("RIGHT", item.frame, "RIGHT", x, 0)
				b.ask = c.ask
				b:Paint(c.picked, false, "pill")
				b:SetScript("OnClick", c.fn)
				b:Show()
				x = x - w - 6
				total = total + w + 6
			end
			item.track:ClearAllPoints()
			item.track:SetPoint("RIGHT", item.frame, "RIGHT", -8, 0)
			item.track:SetWidth(total + 2)
			item.track:Show()
			item.name:SetWidth(W - 40 - 24 - total - 14)
			item.sub:SetWidth(W - 40 - 24 - total - 14)
		end
		-- a section's first rows (3), a footer to unfold the rest: "Show 8 more · 3 still to pick"
		local FOLD = 3
		local function FoldFooter(key, total, undecided, shownUndecided)
			if total <= FOLD then return end
			local k = key .. "#" .. a
			local label
			if S.open[k] then
				label = L["Show fewer"]
			else
				local left = undecided - shownUndecided
				label = L["Show %d more"]:format(total - FOLD) .. (left > 0 and ns.DOT .. L["%d still to pick"]:format(left) or "")
			end
			Link(label, 0, y + 2, function() S.open[k] = not S.open[k] or nil AP.Redraw() end, true)
			y = y + 32
		end
		local function DoConflicts()
			if not has.Conflicts then return end
			-- the ones still to pick first (the rest keep the addon's own order)
			local all, undecided = AP.ConflictOrder(a)
			local head = L["Conflicts"] .. ns.DOT .. #all .. (undecided > 0 and ns.DOT .. L["%d to pick"]:format(undecided) or "")
			y = Head(head, y + Gap())
			local open = S.open["Conflicts#" .. a]
			local shown, shownUndecided = open and #all or math.min(#all, FOLD), 0
			for n = 1, shown do
				local each = all[n]
				local row = each.row
				if each.todo then shownUndecided = shownUndecided + 1 end
				local sub = ns.ConflictTheirsOn(row) and L["Its version is on"] or L["Its version is off"]
				local item = CardRow(y, L[row.label], each.tag and (each.tag .. ns.DOT .. sub) or sub, true)
				local pick = ns.ConflictPick(row)
				if not Idle(state) then
					local choices = {}
					for _, p in ipairs(row.noBoth and { "theirs", "ours" } or { "theirs", "ours", "both" }) do
						choices[#choices + 1] = { label = ns.ConflictPickLabel(p, row), picked = not each.todo and pick == p, ask = each.todo,
							fn = function() ns.SetConflictPick(row, p) AP.Redraw() end }
					end
					Segments(item, choices)
				end
				y = y + 46
			end
			FoldFooter("Conflicts", #all, undecided, shownUndecided)
		end
		local function DoLinks()
			if not has.Links then return end
			local all = AP.LinksAll(a)
			y = Head(L["Links"] .. ns.DOT .. #all, y + Gap())
			local open = S.open["Links#" .. a]
			for n = 1, open and #all or math.min(#all, FOLD) do
				local each = all[n]
				local link = each.link
				local item = CardRow(y, link.label, each.tag, true)
				local using = ns.LinkResolve(link.key)
				local choices = {}
				for _, o in ipairs({ { a, a }, { L["Game's"], "blz" } }) do
					choices[#choices + 1] = { label = o[1], picked = using == (o[2] ~= "blz" and o[2] or nil),
						fn = function() ns.SetLinkPick("parts", link.key, o[2]) AP.Redraw() end }
				end
				Segments(item, choices)
				y = y + 46
			end
			FoldFooter("Links", #all, 0, 0)
		end
		if has.Modules then
			DoConflicts()
			DoLinks()
			if has.Frames then y = Head(L["Frames"], y + Gap()) end
		end
		local y0 = y -- (where the Frames section starts)
		v.heads:SetPoint("TOPLEFT", v, "TOPLEFT", 0, -(top + y0))
		do -- Frames
			local groups = AP.RowGroups(a)
			local knowns = {}
			for _, g in ipairs(groups) do
				for _, known in ipairs(g.rows) do knowns[#knowns + 1] = known end
			end
			-- the frames the player added, as rows of the same grid from y down, each with an X; n: rows above them
			-- (joined: the boxes among them that fade with another row; no row of their own, so a card each)
			local mine, joined = {}, {}
			for _, f in ipairs(AP.AddedAll(a)) do
				local list = ns.JoinedRow(f.name) and joined or mine
				list[#list + 1] = f
			end
			local function JoinedCards()
				for _, f in ipairs(joined) do
					local _, row = ns.JoinedRow(f.name)
					local item = CardRow(y, AddedLabel(f), L["Fades with %s"]:format(row or "?"))
					item.dismissTip = L["Remove"]
					item.dismiss:SetScript("OnClick", function()
						ns.FrameMapRemove(f.owner, f.name)
						AP.Redraw()
					end)
					item.dismiss:Show()
					y = y + 46
				end
			end
			local function AddedRows(n)
				for i, f in ipairs(mine) do
					local row = ExtraRowOf(v.body, f.name)
					row.owner = f.owner
					AP.firstGrid = AP.firstGrid or row.grid
					if row.grid.SetBand then row.grid:SetBand(n + i) end -- (every other row lighter, as the Frames pages)
					row.label:SetText(AddedLabel(f))
					row.label:ClearAllPoints()
					row.label:SetPoint("TOPLEFT", v.body, "TOPLEFT", 8, -y - 5)
					row.label:Show()
					row.grid:ClearAllPoints()
					row.grid:SetPoint("TOPLEFT", v.body, "TOPLEFT", LABEL_W, -y)
					row.grid:Show()
					if row.grid.Refresh then row.grid:Refresh() end
					row.remove:ClearAllPoints()
					row.remove:SetPoint("TOPLEFT", v.body, "TOPLEFT", LABEL_W + row.grid:GetWidth() + 6, -y - 1)
					row.remove:Show()
					row.hit:ClearAllPoints()
					row.hit:SetPoint("TOPLEFT", v.body, "TOPLEFT", 0, -y)
					row.hit:SetSize(LABEL_W + row.grid:GetWidth(), 26)
					row.hit:Show()
					y = y + 26
				end
			end
			-- the grid's card, as wide as its widest row (the label, the cells to the edit pencil, an added row's X)
			local function GridCard()
				v.gridCard:ClearAllPoints()
				v.gridCard:SetPoint("TOPLEFT", v.body, "TOPLEFT", 0, 4 - y0)
				v.gridCard:SetSize(math.max(W - 40, LABEL_W + (AP.firstGrid and AP.firstGrid:GetWidth() or 0) + (#mine > 0 and 34 or 6)),
					y - y0 + 8)
				v.gridCard:Show()
				y = y + 14
			end
			-- the row a found frame follows once added: its own, or any of the game's (later scans keep the pick)
			local function PickRow(owner, f)
				local function Pick(row)
					ns.SetFoundRow(f.name, row)
					AP.Redraw()
				end
				-- (some 80 rows: a list with a search; a controller keeps our gamepad menu)
				if not ns.PadMenuOn() then
					return ns.OpenPickList(owner, AP.RowEntries(f.follow), f.follow, Pick)
				end
				ns.ContextMenu(owner, function(_, root)
					ns.MenuTitle(root, L["The row it fades with"])
					root:CreateRadio(L["Own row"], function() return f.follow == nil end, function() Pick(nil) end)
					for _, row in ipairs(ns.COMBAT_SHOW) do
						if AP.RowHere(row, f.follow) then
							root:CreateRadio(row.label, function() return f.follow == row.key end, function() Pick(row.key) end)
						end
					end
				end)
			end
			-- one found frame's card: its name, why it would follow its row, that row (a click picks another), Add, and an X
			local function FoundRow(f)
				local item = CardRow(y, f.name, f.says)
				-- the mouse on it: the row lights, its frame is outlined where it is (blue: not added yet)
				item.peekName = f.name
				if not item.peekRefs then
					item.peekRefs = function()
						local frame = _G[item.peekName]
						return frame and { { frame = frame, look = "off" } } or {}
					end
					item.peekHover = function(on)
						item.frame.hot = on
						Round(item.frame, on and CARD_HOT or CARD, on and CARD_HOT or CARD, 10)
					end
				end
				if ns.PeekRegisterRefs then ns.PeekRegisterRefs(item.frame, item.peekRefs, "addons-found", item.peekHover) end
				item.dismiss:SetScript("OnClick", function()
					if AP.Dismiss(f.addon, f.name) > 0 then AP.Redraw() end
				end)
				item.dismiss:Show()
				local b = item.b[3]
				b:ClearAllPoints()
				b:SetPoint("RIGHT", item.frame, "RIGHT", -38, 0)
				b:SetLabel(L["Add"])
				b:Paint(false, false)
				b:SetScript("OnClick", function()
					local ok, why = ns.FrameMapAccept(f.addon, f.name, f.follow)
					if ok then
						S.scanFlash[f.name] = true
						if AP.refreshExtras then AP.refreshExtras() end
					elseif why ~= "held by a row" then -- (that one the chat has said: ns.AdoptFoundFrame)
						ns.Print(L["%s can't be turned on: %s."]:format(f.name, why or "?"))
					end
					AP.Redraw()
				end)
				b:SetShown(not f.blocked) -- (several rows' frames inside: its line names them)
				-- the row it would follow: a menu of them all (a box that holds a row's frames goes with that one)
				if not f.held then
					local pick = item.b[2]
					pick:ClearAllPoints()
					pick:SetPoint("RIGHT", b, "LEFT", -6, 0)
					pick:SetLabel(f.guess)
					-- (130 px at most, a longer name cut: the tooltip has it whole)
					local tw = math.floor(pick.text:GetStringWidth() or 0)
					pick:SetWidth(math.max(70, math.min(130, tw + 20)))
					pick.text:SetWidth(tw + 20 > 130 and 116 or 0)
					pick.text:SetWordWrap(false)
					pick.tip = L["The row it fades with"] .. ": " .. f.guess
					pick:Paint(false, false)
					pick:SetScript("OnClick", function(self) PickRow(self, f) end)
					pick:Show()
				end
				-- a row that comes while it watches eases in with a gold wash
				if S.scanPrimed and not S.scanSeen[f.name] then
					FadeIn(item.frame)
					Flash(item.frame, GOLD)
				end
				S.scanSeen[f.name] = true
				y = y + 46
			end
			-- the finds, sure ones first: Ready (Add all takes these), then Not sure; the line of the first heading
			-- has Clear and Add all
			local function FoundLists(scan)
				local first = y
				for i, f in ipairs(scan.rows) do
					if i == 1 or i == scan.ready + 1 then
						y = Head(f.sort == "ready" and L["Ready"] or L["Not sure"], y + 4)
						if i == 1 then first = y end
					end
					FoundRow(f)
					v.listed[#v.listed + 1] = f
				end
				-- Add all: over the Add column, on the heading's line (a page with two lists has them on the first
				-- that needs them, for both)
				if v.clearAll:IsShown() or v.addAll:IsShown() then return end
				v.addAll:ClearAllPoints()
				v.addAll:SetPoint("TOPRIGHT", v.body, "TOPLEFT", W - 40 - 38, -(first - 22))
				v.addAll:SetShown(scan.toAdd > 1)
				v.clearAll:ClearAllPoints()
				if scan.toAdd > 1 then
					v.clearAll:SetPoint("RIGHT", v.addAll, "LEFT", -6, 0)
				else
					v.clearAll:SetPoint("TOPRIGHT", v.body, "TOPLEFT", W - 40 - 38, -(first - 22))
				end
				v.clearAll:SetShown(#scan.rows > 1)
			end
			-- a closed fold of finds: its words and how many, a click opens it
			local function Fold(key, label, list)
				if #list == 0 then return end
				S.folds = S.folds or {}
				local id = key .. ":" .. a
				local open = S.folds[id]
				Link(label:format(#list) .. (open and ns.DOT .. L["Hide"] or " >"), 4, y + 4, function()
					S.folds[id] = not S.folds[id]
					AP.Redraw()
				end)
				y = y + 30
				if open then
					for _, f in ipairs(list) do FoundRow(f) end
				end
			end
			-- put away by Clear or an X: one quiet way back (a scan does not list them again)
			-- (its modules' too, the ones whose finds are listed here: supported ones)
			local function Listed(part) return part.name == a or ns.IsSupportedAddon(part.name) end
			local function Cleared()
				local away = 0
				for _, part in ipairs(AP.PartsOf(a)) do
					if Listed(part) then away = away + AP.ClearedOf(part.name) end
				end
				if away == 0 then return end
				Link(L["Show %d cleared"]:format(away), 4, y + 4, function()
					for _, part in ipairs(AP.PartsOf(a)) do
						if Listed(part) then AP.Restore(part.name) end
					end
					AP.Redraw()
				end)
				y = y + 36
			end
			-- an addon after an update of it: its rows' frames that are gone, and the ones it brought (a suite's: every
			-- module's we support). An addon with no support lists its own finds above already.
			local function UpdateCards()
				local all = { rows = {}, folded = {}, ready = 0, toAdd = 0 }
				local late = {}
				for _, part in ipairs(AP.PartsOf(a)) do
					local gone, from = nil, nil
					if ns.AddonGone and ns.AddOnLoaded(part.name) then gone, from = ns.AddonGone(part.name) end
					if gone then
						y = y + 8
						local item = CardRow(y, (part.tag and part.tag .. ": " or "") .. (#gone == 1 and L["1 frame gone"]
							or L["%d frames gone"]:format(#gone)), L["Since version %s"]:format(from or "?") .. ns.DOT .. table.concat(gone, ", "))
						item.name:SetTextColor(PILL.look[2][1], PILL.look[2][2], PILL.look[2][3])
						item.sub:SetWidth(W - 100)
						item.dismiss:SetScript("OnClick", function()
							ns.ClearAddonGone(part.name)
							AP.Redraw()
						end)
						item.dismiss:Show()
						y = y + 46
					end
					if ns.AddOnLoaded(part.name) and ns.IsSupportedAddon(part.name) then
						local scan = AP.ScanOf(part.name)
						for i, f in ipairs(scan.rows) do
							if i <= scan.ready then all.rows[#all.rows + 1] = f else late[#late + 1] = f end
						end
						for _, f in ipairs(scan.folded) do all.folded[#all.folded + 1] = f end
					end
				end
				all.ready, all.toAdd = #all.rows, #all.rows
				for _, f in ipairs(late) do all.rows[#all.rows + 1] = f end
				if #all.rows > 0 then
					y = Head(L["New since its update"], y + 8)
					FoundLists(all)
				end
				Fold("updated", L["Likely windows and parts · %d"], all.folded)
				Cleared()
				S.scanPrimed = true
			end
			if Idle(state) then
				if #knowns + #mine + #joined == 0 then Line(L["Nothing saved for it"], y0 + 40, true) end
				for _, known in ipairs(knowns) do
					CardRow(y, known.short or known.label, known.about)
					y = y + 46
				end
				for _, f in ipairs(mine) do
					CardRow(y, AddedLabel(f), L["Added by you"])
					y = y + 46
				end
				JoinedCards()
			elseif state == "new" then
				Line("No frames added yet", y0 + 60)
				Action("Add frames", y0 + 110, true, function()
					if ns.SupportLab then ns.SupportLab.SetMode("add") ns.SupportLab.Open(a) end
				end)
				y = y0 + 160
			elseif kind == "nodata" then
				-- no support of ours: Scan its frames (top right) finds its frames, each with Add; what was
				-- added is the same grid as a supported addon's
				local scan = AP.ScanOf(a)
				local left = ns.SmartFindLeft and ns.SmartFindLeft()
				if #mine > 0 then
					v.heads:Show()
					y = y0 + 28
					AddedRows(0)
					GridCard()
				end
				JoinedCards()
				-- one line saying what it does: before, while it runs (with a thin bar filling) and after
				do
					local n = #scan.rows
					local found = n == 1 and L["1 frame"] or L["%d frames"]:format(n)
					v.scanBusy:ClearAllPoints()
					v.scanBusy:SetPoint("TOPLEFT", v.body, "TOPLEFT", 4, -(y + 2))
					if left and ns.SmartFindPaused and ns.SmartFindPaused() then
						v.scanBusy:Rest(L["Paused in combat · it carries on when the fight ends · %s"]:format(found), "look")
					elseif left and left >= ns.SMART_FIND_SECONDS then
						v.scanBusy:Run(L["Reading every frame…"])
					elseif left then
						v.scanBusy:Run(L["Watching · open its windows, target, fight · %s"]:format(found))
					elseif S.scanned[a] then
						v.scanBusy:Rest(n > 0 and L["Done · %s found"]:format(found) or L["Done · nothing new"], "ok")
					else
						v.scanBusy:Rest(L["Scan reads its frames, then watches %d seconds while you open its windows."]:format(
							ns.SMART_FIND_SECONDS or 15), "off")
					end
					v.scanBusy:Show()
					if left then
						v.scanBar:ClearAllPoints()
						v.scanBar:SetPoint("TOPLEFT", v.body, "TOPLEFT", 4, -(y + 21))
						v.scanBar.fill:SetWidth(math.max(1, 420 * (1 - left / ns.SMART_FIND_SECONDS)))
						v.scanBar:Show()
					end
					y = y + 30
				end
				if #scan.rows > 0 then
					FoundLists(scan)
				elseif #mine + #joined == 0 and #scan.named + #scan.folded == 0 and not left then
					local away = AP.ClearedOf(a)
					Line(away > 0 and L["Nothing waiting"] or S.scanned[a] and L["Nothing new on screen"] or L["No frames yet"], y0 + 60)
					if S.scanned[a] and away == 0 then Line(L["Open the windows you want faded, then Scan again."], y0 + 90, true) end
					y = y0 + 120
				end
				-- likely windows and pieces of other frames, then the ones it knows by name that were never on screen
				-- while it looked: a closed fold each, never in Add all
				if not left then
					Fold("folded", L["Likely windows and parts · %d"], scan.folded)
					Fold("named", L["Seen by name only · %d"], scan.named)
					UpdateCards()
				end
				if scan.skipped > 0 then y = Head(L["%d skipped: no name"]:format(scan.skipped), y + 4) end
				S.scanPrimed = true
			else
				local rows = #knowns + #mine
				if rows > 0 then v.heads:Show() y = y0 + 28 end
				local n = 0
				for _, g in ipairs(groups) do
					-- a suite's rows sit under their module's name (a click opens that module's page)
					if g.tag then
						Link(g.tag .. " >", 4, y, function() AP.Open(g.name) end)
						y = y + 26
					end
					for _, known in ipairs(g.rows) do
						n = n + 1
						local row = GridRowOf(v.body, known)
						AP.firstGrid = AP.firstGrid or row.grid -- (a row's width: the card fits it; the test reads it)
						if row.grid.SetBand then row.grid:SetBand(n) end -- (every other row lighter, as the Frames pages)
						row.label:ClearAllPoints()
						row.label:SetPoint("TOPLEFT", v.body, "TOPLEFT", 8, -y - 5)
						row.label:Show()
						row.grid:ClearAllPoints()
						row.grid:SetPoint("TOPLEFT", v.body, "TOPLEFT", LABEL_W, -y)
						row.grid:Show()
						if row.grid.Refresh then row.grid:Refresh() end -- (paints its cells: the Loaded page's refresh pass does this there)
						row.hit:ClearAllPoints()
						row.hit:SetPoint("TOPLEFT", v.body, "TOPLEFT", 0, -y)
						row.hit:SetSize(LABEL_W + row.grid:GetWidth(), 26)
						row.hit:Show()
						y = y + 26
					end
				end
				-- then the ones the player added to it, under their own small heading
				if #mine > 0 then
					if n > 0 then y = Head(L["Added by you"], y + 8) end
					AddedRows(n)
				end
				-- the grid's card: its headings, its rows, and (the dev copy) "+ Add frames" as its last row
				local addRow = kind == "ok" and ns.SupportLab ~= nil
				if rows > 0 then
					if addRow then
						Link("+ Add frames", 4, y + 2, function() ns.SupportLab.SetMode("add") ns.SupportLab.Open(a) end)
						y = y + 32
					end
					GridCard()
				end
				JoinedCards()
				UpdateCards()
				for _, note in ipairs(AP.NotesAll(a)) do
					CardRow(y, note.label or note.addon, note.about)
					y = y + 46
				end
				if addRow and rows == 0 then
					Action("Add frames", y + 16, false, function() ns.SupportLab.SetMode("add") ns.SupportLab.Open(a) end)
					y = y + 56
				end
			end
		end
		if not has.Modules then
			DoConflicts()
			DoLinks()
		end
		if has.Modules then -- a suite's modules last: cards three across (named without the suite's name)
			local mods = AP.ModulesOf(a)
			local cw = (W - 40 - 16) / 3
			y = Head(L["Modules"] .. ns.DOT .. #mods, y + Gap())
			for i, m in ipairs(mods) do
				local c = Card(i)
				local mstate, msub = AP.StateOf(m)
				c:ClearAllPoints()
				c:SetPoint("TOPLEFT", v.body, "TOPLEFT", ((i - 1) % 3) * (cw + 8), -y - math.floor((i - 1) / 3) * 52)
				c.addon = m.name
				c.tile:Set(m.name)
				c.name:SetText(AP.ShortName(a, m.name))
				c.sub:SetText(mstate == "off" and L["Off"] or msub)
				c:Show()
			end
			y = y + math.ceil(#mods / 3) * 52 + 8
		end
		if has.Test then
			y = Head("Test", y + 16)
			Action("Rebuild", y + 12, true, function()
				if ns.SupportLab then ns.SupportLab.SetMode("test") ns.SupportLab.Open(a) end
			end)
			y = y + 52
		end
		v.body:SetHeight(math.max(1, y))
		return top + 8 + math.max(y, 120) + 20
	end
end

-- The part ------------------------------------------------------------------------------------------
function ns.BuildAddonsPanel(parent, width)
	W = width
	panel = CreateFrame("Frame", nil, parent)
	panel:SetSize(width, 600)
	home = CreateFrame("Frame", nil, panel)
	home:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
	home:SetSize(width, 560)
	BuildHome(home)
	AP.homeView = home -- (the test reads its parts)
	detail = CreateFrame("Frame", nil, panel)
	detail:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
	detail:SetSize(width, 560)
	detail:Hide()
	BuildDetail(detail)
	AP.detailView = detail
	find = CreateFrame("Frame", nil, panel)
	find:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
	find:SetSize(width, 560)
	find:Hide()
	BuildFind(find)
	AP.findView = find
	-- the Lab's screens (Learn, Result, Ask, Compare, Proof), shown when an addon is learned or rebuilt
	if ns.BuildSupportLabPanel then
		lab = ns.BuildSupportLabPanel(panel, width)
		lab:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
		lab:Hide()
	end
	local shown -- the view up: "home", "find", "lab", or "detail:" and the addon
	local moves = 0 -- (counts the changes of view: a late step of an older one does nothing)
	-- A new view opens at its top, not at the offset the last one was scrolled to; a back button's (S.back)
	-- where it was left.
	local function PlaceScroll()
		local view = S.view == "detail" and "detail:" .. tostring(S.addon) or S.view
		if view == shown then return end
		local scroll = panel:GetParent()
		while scroll and scroll.GetObjectType and scroll:GetObjectType() ~= "ScrollFrame" do scroll = scroll:GetParent() end
		if scroll and scroll.SetVerticalScroll then
			local at = scroll:GetVerticalScroll()
			if shown and not (issecretvalue and issecretvalue(at)) then S.scrolls[shown] = at end
			local to = S.back and S.scrolls[view] or 0
			moves = moves + 1
			local move = moves
			scroll:SetVerticalScroll(to)
			if to > 0 then
				-- (again next frame: until then the scroll range is still the page's that was left)
				C_Timer.After(0, function()
					local range = ns.ScrollRange(scroll)
					if move ~= moves or not range then return end
					scroll:SetVerticalScroll(math.max(0, math.min(to, range)))
				end)
			end
		end
		shown = view
	end
	function panel.Refresh()
		PlaceScroll()
		home:SetShown(S.view == "home")
		detail:SetShown(S.view == "detail")
		find:SetShown(S.view == "find")
		if lab then lab:SetShown(S.view == "lab") end
		if S.view == "lab" and lab then
			local h = lab.Refresh()
			panel:SetHeight(h)
			return h
		end
		owners = nil -- (whose each added frame is: worked out once for every row of this pass)
		owners = Owners()
		news = nil -- (what updates brought: the same)
		news = News()
		local h = (S.view == "home" and home or S.view == "find" and find or detail).Refresh()
		owners, news = nil, nil
		panel:SetHeight(h)
		return h
	end
	return panel
end

-- (onResize, Options.lua's Layout, refreshes the panel itself: one pass a redraw, not two. Not while it is
-- being built: its search box says its text changed.)
local function Redraw()
	if panel and panel.Refresh and panel:IsVisible() then
		if not panel.onResize then return panel.Refresh() end
		panel.onResize()
		return panel:GetHeight()
	end
end

-- back: by a back button, so the page returns to where it was scrolled.
local function GoBack()
	S.back = true
	Redraw()
	S.back = nil
end

function AP.Open(addon, tab, back)
	if S.addon ~= addon then S.scanSeen, S.scanPrimed = {}, false end
	S.view, S.addon, S.tab = "detail", addon, tab or "Frames"
	if back then GoBack() else Redraw() end
end

function AP.Home()
	S.view = "home"
	GoBack()
end

-- Find frames: a view of this page (the old Find frames part is gone: its name, a search or /cine find, comes here).
-- EnterFind only sets the view, for Options.lua's part switch to draw; OpenFind draws it too.
function AP.EnterFind()
	if S.view ~= "find" and find then find.Enter() end
	S.view = "find"
	if ns.FindFoundFrames then ns.FindFoundFrames() end -- (a look at what is on screen, as opening the old part did)
end

function AP.OpenFind()
	AP.EnterFind()
	Redraw()
end

-- Redraw the Find frames view if it is the one up (Smart Find's ticks, a Hover Find turned on or off).
function AP.RedrawFind()
	if S.view == "find" then return Redraw() end
end

-- An older part of the Addons page, by its name (the page's other tiles: no line in the list).
-- from: the page it was opened from (the Dev hub's tools page), which the part's back button goes back to.
function AP.OpenPart(name, from)
	AP.partFrom = from
	if name == "Addon Find Frames" then return AP.OpenFind() end
	if ns.ShowHubPage then ns.ShowHubPage(name) end
end

-- A quiet "< Addons" button, for the older parts (Options.lua puts it at their top).
function AP.BackButton(parent, onClick)
	return Button(parent, BACK, 90, 22, false, onClick)
end

-- Learn (or, in Test mode, rebuild) an addon on this page: the Lab's screens take the page
-- until Back. From anywhere: the settings open on the page first.
function AP.Lab(addon)
	local function Go()
		if not (lab and panel) then return end
		S.view, S.addon = "lab", addon
		if ns.ShowHubPage then ns.ShowHubPage("Advanced Frames") end
		ns.SupportLab.Begin(addon)
		Redraw()
	end
	if panel and panel:IsVisible() then
		Go()
	else
		if ns.OpenOptions then ns.OpenOptions("Advanced Frames") end
		C_Timer.After(0.3, Go)
	end
end

-- Whether a row is one to offer: this client's, its addon loaded, or the one picked now.
function AP.RowHere(row, current)
	if not row.label then return false end
	if row.key == current then return true end
	if row.retail ~= nil and row.retail ~= ns.isRetail then return false end
	return row.key:sub(1, 6) ~= "addon:" or ns.AddOnLoaded(row.addon) or false
end

-- The rows a found frame can fade with, for the list its row button opens: its own first, then the game's and the
-- loaded addons' (the ones supported have 270 rows, most not here), and the one picked now whatever it is. Names used
-- twice or more (Role icons: party, raid) say whose they are. Made at each open.
function AP.RowEntries(current)
	local whose = { party = L["Party"], raid = L["Raid"], rsparty = L["Party frames (raid-style)"], gamepad = L["Gamepad"] }
	local entries = { { label = L["Own row"] } }
	for _, row in ipairs(ns.COMBAT_SHOW) do
		if AP.RowHere(row, current) then
			local where = whose[row.page]
			-- (not "Raid frames   Raid")
			if where and row.label:find(where, 1, true) then where = nil end
			entries[#entries + 1] = { label = row.label, where = where, value = row.key }
		end
	end
	return entries
end

-- Open the settings on the part (the dev test and the slash command).
function AP.Show(addon, tab)
	if addon then S.view, S.addon, S.tab = "detail", addon, tab or "Frames" else S.view = "home" end
	if ns.OpenOptions then ns.OpenOptions("Advanced Frames") end
	C_Timer.After(0.3, function()
		if ns.ShowHubPage then ns.ShowHubPage("Advanced Frames") end
		Redraw()
	end)
end

function AP.SetFilter(where, status, q)
	S.where, S.status, S.q, S.chosen = where or "loaded", status or "all", q or "", true
	S.scrolls.home = nil -- (another list: from its top)
	-- (the search box shows what the filter holds)
	if home and home.search and (home.search:GetText() or "") ~= S.q then home.search:SetText(S.q) end
end
function AP.Redraw() return Redraw() end

function AP.Panel() return panel end
