-- /cine debug gsedit: Help > Game Settings sets Yours right there, filters
-- its rows and links to what decides them (a player's ask, 2026-11-20).
--
-- A kit test (Dev/TestKit.lua): hands off, about 30 s, out of fights only;
-- every setting put back as it was at the end. A screenshot at each step:
--   1 page     the page opens with its rows: each one's kind logged
--   2 held     a test hold on Target circle; its Yours switch clicked: ours
--              stays on screen, yours saved, still held; let go: yours (the
--              clicked one) comes back (PASS/FAIL)
--   3 free     its switch clicked again with nothing holding it: written now
--   4 style    Forever: Nameplate style's Yours set to another style: written,
--              or saved while the Style page holds it; then back (PASS/FAIL)
--   5 filter   "target circle" typed: only its row; a nonsense word: Nothing
--              found; the state menu's Cinematic's now: only those (PASS/FAIL)
--   6 links    /cine find cvar:ObjectSelectionCircle, Target circle's Used for
--              and a HUD row's "set by its row" link: each found (PASS/FAIL)
--   7 back     every setting as it was at the start (PASS/FAIL)
-- Steps 2 and 3 go together (3 clicks back what 2 clicked). Into
-- CinematicDB.gsEditLog. Dev copy only.
local _, ns = ...

local CVAR = "ObjectSelectionCircle"
local CVARS = { CVAR, "nameplateStyle" }
local holdSet -- (made once: a set stays listed for the session)
local start -- { [cvar] = value } as the run began
local putBackDone

local function CVar(name)
	local ok, value = pcall(GetCVar, name)
	return ok and value or nil
end
local function Page() return ns.GameSettingsPage end
local function LineOf(cvar)
	for _, line in ipairs(Page() and Page().lines or {}) do
		if line:IsShown() and line.row and line.row.cvar == cvar then return line end
	end
end
local function State(r, label, cvar)
	cvar = cvar or CVAR
	local line = LineOf(cvar)
	r:Log(("%s: %s now %s, held %s, saved %s, kept %s, on page %s (kind %s, Yours text %q)"):format(label, cvar,
		tostring(CVar(cvar)), tostring(ns.IsCVarHeld(cvar)), tostring(ns.db.savedCVars[cvar]),
		tostring(ns.db.cvarsLeftAlone[cvar]), tostring(line ~= nil), tostring(line and line.row.kind),
		tostring(line and line.cells[4]:GetText())))
end
local function ShownCVars()
	local list = {}
	for _, line in ipairs(Page() and Page().lines or {}) do
		if line:IsShown() and line.row then list[#list + 1] = line.row.cvar end
	end
	return list
end

-- Every setting as it was (step 7, the end, or a cut-off run at login).
local function PutBack(extra)
	if putBackDone then return "put back at step 7 already" end
	putBackDone = true
	local was = type(extra.start) == "table" and extra.start
	if not was then return "nothing to put back" end
	if holdSet and holdSet.active then ns.ApplyCVarSet(holdSet, false) end
	if Page() then Page().SetFilter("") end
	local saved, kept = extra.saved or {}, extra.kept or {}
	for cvar, value in pairs(was) do
		if kept[cvar] then
			ns.KeepYourCVar(cvar)
		else
			ns.db.cvarsLeftAlone[cvar] = nil
		end
		if saved[cvar] ~= nil then
			ns.db.savedCVars[cvar] = saved[cvar]
		elseif CVar(cvar) ~= value then
			ns.db.savedCVars[cvar] = nil
			SetCVar(cvar, value)
		end
	end
	return "Target circle and Nameplate style as they were"
end

local function NeedsIt(r)
	if not start then r:Skip("no Target circle setting on this client: nothing to test") return false end
	if not Page() then r:Fail("the Game Settings page is built") return false end
	return true
end

ns.TestKit.Define({
	name = "gsedit",
	key = "gsEdit",
	title = "Game Settings edit test",
	about = "Help > Game Settings sets Yours, filters its rows and links to what decides them; hands off",
	needs = "Out of a fight",
	cvars = CVARS,
	files = { "GameSettingsPage.lua", "Core.lua" },
	setup = function(r)
		putBackDone = nil
		local values, saved, kept = {}, {}, {}
		for _, cvar in ipairs(CVARS) do
			values[cvar] = CVar(cvar)
			saved[cvar] = ns.db.savedCVars[cvar]
			kept[cvar] = ns.db.cvarsLeftAlone[cvar] or false
		end
		start = values[CVAR] ~= nil and values or nil
		r:Keep("start", values)
		r:Keep("saved", saved)
		r:Keep("kept", kept)
		r:Log(("Target circle %s, Nameplate style %s"):format(tostring(values[CVAR]), tostring(values.nameplateStyle)))
	end,
	putBack = PutBack,
	steps = {
		{ key = "page", title = "the page and its rows", run = function(r)
			if InCombatLockdown() then start = nil return r:Skip("in a fight: run it out of one") end
			if not start then return r:Skip("no Target circle setting on this client: nothing to test") end
			ns.OpenOptions("Game settings")
			ns.db.cvarsLeftAlone[CVAR] = nil
			r:Sleep(0.5)
			if not NeedsIt(r) then return end
			Page().SetFilter("")
			local kinds = {}
			for _, line in ipairs(Page().lines) do
				if line:IsShown() and line.row then kinds[#kinds + 1] = line.row.cvar .. "=" .. tostring(line.row.kind) end
			end
			r:Log("rows: " .. table.concat(kinds, ", "))
			r:Verdict(#kinds > 0, "the page lists its rows")
			r:Shot("page")
		end },
		{ key = "held", title = "held, Yours clicked", run = function(r)
			if not NeedsIt(r) then return end
			local ours = start[CVAR] == "1" and "0" or "1"
			holdSet = holdSet or ns.CVarSet("Test: Game Settings edit", "/cine debug gsedit",
				{ playerWins = true, values = { [CVAR] = ours } })
			ns.ApplyCVarSet(holdSet, true)
			Page().SetFilter("target circle") -- (its row on screen for the screenshots)
			State(r, "held")
			local line = LineOf(CVAR)
			r:Verdict(line ~= nil and line.row.kind == "switch" and line.check:IsShown(), "its Yours is a switch")
			if line then line.check:Click() end
			State(r, "switch clicked")
			r:Verdict(CVar(CVAR) == ours, "ours stays on screen (" .. ours .. ")")
			r:Verdict(ns.db.savedCVars[CVAR] == ours, "yours saved as the clicked one (" .. ours .. ")")
			r:Verdict(ns.IsCVarHeld(CVAR), "still held (not read as your own change)")
			r:Shot("held")
			ns.ApplyCVarSet(holdSet, false)
			Page().Refresh()
			State(r, "let go")
			r:Verdict(CVar(CVAR) == ours, "let go: yours (the clicked one) back")
		end },
		{ key = "free", title = "free, Yours clicked", run = function(r)
			if not NeedsIt(r) then return end
			Page().SetFilter("target circle")
			local line = LineOf(CVAR)
			if line then line.check:Click() end
			State(r, "switch clicked again")
			r:Verdict(CVar(CVAR) == start[CVAR], "written now (" .. tostring(start[CVAR]) .. ")")
			r:Shot("free")
		end },
		{ key = "style", title = "Nameplate style", run = function(r)
			if not NeedsIt(r) then return end
			if not (ns.GamePlateStyles and ns.GamePlateStyles()) then
				return r:Skip("this client has no nameplate styles")
			end
			Page().SetFilter("nameplateStyle")
			local styleLine = LineOf("nameplateStyle")
			State(r, "style before", "nameplateStyle")
			r:Verdict(styleLine ~= nil and styleLine.row.kind == "style" and styleLine.style ~= nil
				and styleLine.style:IsShown(), "its Yours is the styles' menu")
			local yours = styleLine and styleLine.row.yours or start.nameplateStyle
			local other = yours == "1" and "2" or "1"
			ns.SetYourCVar("nameplateStyle", other)
			Page().Refresh()
			State(r, "style set to " .. other, "nameplateStyle")
			local held = ns.IsCVarHeld("nameplateStyle")
			r:Verdict((held and ns.db.savedCVars.nameplateStyle == other) or (not held and CVar("nameplateStyle") == other),
				held and "held by the Style page: saved" or "free: written now")
			r:Shot("style")
			ns.SetYourCVar("nameplateStyle", yours)
			Page().Refresh()
			State(r, "style back", "nameplateStyle")
		end },
		{ key = "filter", title = "the filter and the state menu", run = function(r)
			if not NeedsIt(r) then return end
			Page().SetFilter("target circle")
			local shown = ShownCVars()
			r:Log("shown: " .. table.concat(shown, ", "))
			r:Verdict(#shown == 1 and shown[1] == CVAR, "\"target circle\": just its row")
			r:Shot("filter")
			Page().SetFilter("zzqqx")
			r:Verdict(#ShownCVars() == 0, "a nonsense word: no rows (Nothing found)")
			r:Shot("nothing found")
			Page().SetFilter("", "ours")
			local allOurs = true
			for _, l in ipairs(Page().lines) do
				if l:IsShown() and l.row and l.row.state ~= "ours" then allOurs = false end
			end
			r:Log("Cinematic's now: " .. table.concat(ShownCVars(), ", "))
			r:Verdict(allOurs, "the state menu's Cinematic's now: only those")
			Page().SetFilter("")
		end },
		{ key = "links", title = "the links", run = function(r)
			if not NeedsIt(r) then return end
			local text, pageName = ns.FindSetting("cvar:" .. CVAR)
			r:Log(("/cine find cvar:%s -> %s on %s"):format(CVAR, tostring(text), tostring(pageName)))
			r:Verdict(text ~= nil, "/cine find cvar:" .. CVAR .. " finds its row")
			local line = LineOf(CVAR)
			if line and line.row.find then
				text, pageName = ns.FindSetting(line.row.find)
				r:Log(("Used for (%s) -> %s on %s"):format(line.row.find, tostring(text), tostring(pageName)))
				r:Verdict(text ~= nil, "Target circle's Used for opens its setting")
			else
				r:Fail("Target circle's Used for has a setting to open")
			end
			local owned
			for _, row in ipairs(ns.GameSettingsRows()) do
				if row.owner then owned = row break end
			end
			if owned then
				text, pageName = ns.FindSetting("row:" .. owned.owner)
				r:Log(("%s set by row:%s -> %s on %s"):format(owned.cvar, owned.owner, tostring(text), tostring(pageName)))
				r:Verdict(text ~= nil, "a HUD row's link opens the row")
			else
				r:Log("no setting here is set by a HUD row (Names and Nameplates rows untouched)")
			end
			r:Shot("link opened")
			ns.OpenOptions("Game settings")
		end },
		{ key = "back", title = "your settings back", run = function(r)
			if not start then return r:Skip("nothing was changed") end
			local undo = CinematicDB.gsEditUndo
			r:Log("put back: " .. PutBack(undo and undo.extra or {}))
			State(r, "after putting back")
			local saved = undo and undo.extra and undo.extra.saved or {}
			local same = true
			for cvar, value in pairs(start) do
				if saved[cvar] == nil and CVar(cvar) ~= value then
					same = false
					r:Log(("%s is %s, was %s"):format(cvar, tostring(CVar(cvar)), tostring(value)))
				end
			end
			r:Verdict(same, "every setting as it was at the start")
			r:Shot("back")
		end },
	},
})
