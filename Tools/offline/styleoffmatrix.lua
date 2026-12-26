-- A look switched off while playing leaves nothing of ours behind, and on
-- again it's all back (the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-12-style-off-leftovers.md), on the replay bench:
--   python -I Tools/offline/run.py Tools/offline/styleoffmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/styleoffmatrix.lua forever --base <ref>
-- (Over 10 min whole. One look alone, about a minute: many.py "styleoffmatrix forever irStyle" "styleoffmatrix forever ufStyle" ...)
-- The switch clicked as a player does: Enable Style, and the Personal
-- Resource, Unit Frame, Interface Recolor and Damage Meter Bars switches,
-- and the two Border picks set to The game's, each under three themes. Looked at on, off, on again, and off after a
-- fresh login, with the settings window still open (offopen, againopen)
-- and shut. Seen:
--   art      our textures shown on that look's game bars (how many: some or none)
--   cut      a bar's fill cut to the theme's bar shape
--   numbers  who draws damage numbers: ours, the game's, both, or nobody
--   header   the quest tracker's section headers: the theme's color, the
--            game's gold, or dark (a quest name's yellow)
--   meter    the damage meter's bar fill, ours or the game's
-- (Found 2026-12-12 by Tools/offline/switchreload.lua.)
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local FPS = 20
local realDofile = dofile
local Bench = realDofile("Tools/sim/bench.lua")
-- (The bench's game bars have no fill to put back, and its font strings no color: given one, kept as set.)
local GAME_FILL = "the game's fill"
dofile = function(path)
	if path ~= "Tools/offline/load.lua" then return realDofile(path) end
	local load = realDofile(path)
	return function(who, toc, onInstall)
		return load(who, toc, function(wow, ns)
			onInstall(wow, ns)
			local M = wow.Methods
			local getFill = M.GetStatusBarTexture
			local function Fill(f)
				local fill = rawget(f, "_barTexture")
				if not fill then
					fill = M.CreateTexture(f)
					rawset(f, "_barTexture", fill)
					if rawget(f, "_gamePath") then rawset(fill, "_texture", GAME_FILL) end
				end
				return fill
			end
			M.GetStatusBarTexture = function(f)
				if rawget(f, "_kind") == "StatusBar" and rawget(f, "_gamePath") then return Fill(f) end
				return getFill(f)
			end
			M.SetStatusBarTexture = function(f, file)
				if type(file) ~= "table" then rawset(Fill(f), "_texture", file) end
			end
			M.SetTextColor = function(f, r, g, b) rawset(f, "_textColor", { r, g, b }) end
			M.GetTextColor = function(f)
				local c = rawget(f, "_textColor") or { 1, 0.82, 0 }
				return c[1], c[2], c[3], 1
			end
			M.AddMaskTexture = function(f, mask)
				local masks = rawget(f, "_masks") or {}
				rawset(f, "_masks", masks)
				masks[mask] = true
			end
			M.RemoveMaskTexture = function(f, mask)
				if rawget(f, "_masks") then rawget(f, "_masks")[mask] = nil end
			end
		end)
	end
end
local frameMap = assert(Bench.FrameMap(nil, client), "no frame map")
for _, info in pairs(frameMap) do info.alpha = "1" end
local TMP = (os.getenv("TEMP") or os.getenv("TMPDIR") or "."):gsub("\\", "/")
local RUN = tostring(os.time()) .. tostring({}):gsub("%W", "")
local NUMBERS = { "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2" }

local function Play(bench, seconds)
	for _ = 1, seconds * FPS do bench:Step(1 / FPS) end
end
local function Login(state)
	local cvars = state and state.cvars or {}
	for _, name in ipairs(NUMBERS) do cvars[name] = cvars[name] or "1" end
	local bench = Bench.New({ client = client, fps = FPS, frameMap = frameMap, cvars = cvars,
		saved = state and state.account, savedChar = state and state.char })
	bench:Fire("PLAYER_ENTERING_WORLD", true, false)
	bench:Fire("LOADING_SCREEN_DISABLED")
	return bench
end
-- (Simple values and tables, as the game saves them.)
local function Write(path, name, value)
	local out = { name, " = " }
	local function Put(v, depth)
		local kind = type(v)
		if kind == "table" and (tostring(v) == "stub" or rawget(v, "_scripts") or depth > 14) then out[#out + 1] = "nil"
		elseif kind == "table" then
			out[#out + 1] = "{"
			for k, each in pairs(v) do
				local key, what = type(k), type(each)
				if (key == "string" or key == "number" or key == "boolean")
					and (what == "table" or what == "string" or what == "number" or what == "boolean") then
					out[#out + 1] = "[" .. (key == "string" and ("%q"):format(k) or tostring(k)) .. "]="
					Put(each, depth + 1)
					out[#out + 1] = ",\n"
				end
			end
			out[#out + 1] = "}"
		elseif kind == "string" then out[#out + 1] = ("%q"):format(v)
		elseif kind == "number" then
			out[#out + 1] = v ~= v and "0" or v == math.huge and "1e308" or v == -math.huge and "-1e308" or ("%.17g"):format(v)
		else out[#out + 1] = tostring(v) end
	end
	Put(value or {}, 0)
	local f = assert(io.open(path, "w"))
	f:write(table.concat(out))
	f:close()
end
local function Logout(bench, name)
	bench:Fire("PLAYER_LOGOUT")
	local at = ("%s/cine-so-%s-%s-%s"):format(TMP, client, RUN, name)
	local state = { account = at .. ".lua", char = at .. "c.lua", cvars = {} }
	assert(type(CinematicDB) == "table" and next(CinematicDB), "no settings to save")
	Write(state.account, "CinematicDB", CinematicDB)
	Write(state.char, "CinematicCharDB", CinematicCharDB)
	for k, v in pairs(bench.cvars) do state.cvars[k] = v end
	return state
end
local function Forget(state) os.remove(state.account) os.remove(state.char) end

-- The combat numbers' own table: whether ours listen.
local function Gate(ns)
	for i = 1, 60 do
		local name, value = debug.getupvalue(ns.RefreshCombatTextStyle, i)
		if name == "gate" then return value end
		if not name then break end
	end
	error("RefreshCombatTextStyle has no gate upvalue")
end
-- (Each look's bars, by the game's names for them.)
local BARS = {
	prd = function(path) return path:find("PersonalResourceDisplayFrame", 1, true) end,
	uf = function(path)
		return (path:find("PlayerFrame", 1, true) or path:find("TargetFrame", 1, true) or path:find("FocusFrame", 1, true)
			or path:find("PetFrame", 1, true)) and not path:find("CastingBar", 1, true) and not path:find("spellbar", 1, true)
			and not path:find("CompactParty", 1, true)
	end,
}
local function Seen(bench)
	local ns, out = bench.ns, {}
	for look, Mine in pairs(BARS) do
		local art, cut = 0, 0
		for path, f in pairs(bench.gameFrames) do
			if rawget(f, "_kind") == "StatusBar" and Mine(path) then
				local fill = rawget(f, "_barTexture")
				for _, region in ipairs(rawget(f, "_regions") or {}) do
					if region ~= fill and not rawget(region, "_gamePath") and rawget(region, "_shown") ~= false
						and rawget(region, "_texture") and not rawget(region, "cineBarShape") and (rawget(region, "_alpha") or 1) > 0.01 then
						art = art + 1
					end
				end
				for mask in pairs(fill and rawget(fill, "_masks") or {}) do
					if rawget(mask, "cineBarShape") then cut = cut + 1 end
				end
			end
		end
		out[look] = (art > 0 and "art" or "clean") .. (cut > 0 and "+cut" or "")
	end
	local gate = Gate(ns)
	local ours = gate.wired and gate.Live()
	local games = GetCVar(NUMBERS[2]) == "1" -- (Forever has the _v2 alone)
	out.numbers = ours and games and "both" or ours and "ours" or games and "game" or "nobody"
	local header = bench.headerText
	local r, g = header:GetTextColor()
	out.header = (math.abs(r - 1) < 0.01 and math.abs(g - 0.82) < 0.01) and "gold"
		or (math.abs(r - 0.75) < 0.01 and math.abs(g - 0.61) < 0.01) and "dark" or "theme"
	local meter = bench.meterBar and rawget(bench.meterBar:GetStatusBarTexture(), "_texture")
	out.meter = not meter and "none" or meter == GAME_FILL and "game" or "ours"
	return out
end
local function Ready(bench)
	for path, f in pairs(bench.gameFrames) do
		if path:find("ObjectiveTrackerFrame.Header.Text", 1, true) then bench.headerText = f end
		if path:find("DamageMeter", 1, true) and path:find("LocalPlayerEntry.StatusBar", 1, true)
			and rawget(f, "_kind") == "StatusBar" then bench.meterBar = f end
	end
	assert(bench.headerText, "no quest tracker header in the frame map")
	bench.headerText:SetText("Quests")
end
local function Click(bench, key)
	local ns = bench.ns
	ns.MakeLazyPages("style off matrix")
	ns.shownSettingsCanvases.matrix = true
	local done = false
	for _, page in ipairs(ns.SettingsPages()) do
		local function Walk(f, depth)
			if done or depth > 40 then return end
			if type(f.Refresh) == "function" and f.GetObjectType and f:GetObjectType() == "CheckButton"
				and f.sweepValue == nil and ns.SettingIdOf(f) == key then
				done = true
				local was = ns.db[key] and true or false
				f:Refresh()
				f:SetChecked(not was)
				f:GetScript("OnClick")(f, "LeftButton")
				assert((ns.db[key] and true or false) ~= was, key .. " not switched")
			end
			for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
		end
		Walk(page.canvas, 0)
	end
	-- (Enable Style has no checkbox since the Style page's Interface switch, 2026-12-26: written as that does.)
	if not done and key == "styleGeneral" then
		local was = ns.db[key] and true or false
		ns.Studio.Apply(ns.Studio.frames.general, "Interface", { { key, not was } })
		done = (ns.db[key] and true or false) ~= was
	end
	assert(done, "no checkbox for " .. key)
	Play(bench, 3)
	local open = Seen(bench)
	-- (Shut as the game shuts it: every kept answer asks again, ns.WatchSettingsCanvas.)
	ns.shownSettingsCanvases.matrix = nil
	ns.BumpSettings()
	Play(bench, 5)
	return open
end

-- A dropdown's pick: the border as the game's, and back.
local function Pick(bench, key)
	local ns = bench.ns
	bench.picked = bench.picked or ns.db[key]
	ns.db[key] = ns.db[key] == "game" and bench.picked or "game"
	ns.shownSettingsCanvases.matrix = true
	local refresh = key == "prdBorder" and ns.RefreshPersonalStyle or ns.RefreshUnitStyle
	refresh()
	Play(bench, 3)
	local open = Seen(bench)
	ns.shownSettingsCanvases.matrix = nil
	ns.BumpSettings()
	Play(bench, 5)
	return open
end

local started = {}
-- A player with every look on, under a theme.
local function Start(theme)
	if started[theme] then return started[theme] end
	local bench = Login(nil)
	Play(bench, 2)
	local ns = bench.ns
	assert(ns.SetProfile("Blank Slate"))
	for _, look in ipairs({ "ufStyle", "prdStyle", "combatTextStyle", "irStyle", "dmBars" }) do
		ns.db[look] = true
		local feature = ns.LOOK_FEATURE[look]
		if feature then ns.db[feature] = true end
	end
	assert(ns.ApplyStyleTheme(theme), "no theme " .. theme)
	ns.BumpSettings()
	Play(bench, 3)
	started[theme] = Logout(bench, theme)
	return started[theme]
end
local played = {}
local function Case(look, theme)
	local key = look .. theme
	if played[key] then return played[key] end
	local state = Start(theme)
	local bench = Login(state)
	Ready(bench)
	Play(bench, 6)
	local out = { on = Seen(bench) }
	local Switch = look:find("Border$") and Pick or Click
	out.offopen = Switch(bench, look)
	out.off = Seen(bench)
	out.againopen = Switch(bench, look)
	out.again = Seen(bench)
	Switch(bench, look)
	local saved = Logout(bench, key)
	bench = Login(saved)
	Ready(bench)
	Play(bench, 6)
	out.login = Seen(bench)
	Forget(saved)
	played[key] = out
	return out
end

local Matrix = realDofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "style-off",
	fixed = { client = client },
	dims = {
		{ "look", arg and arg[2] and { arg[2] } or { "styleGeneral", "prdStyle", "ufStyle", "irStyle", "dmBars", "prdBorder", "ufBorder" } },
		{ "theme", { "codex", "slate", "forge" } },
		{ "when", { "on", "offopen", "off", "againopen", "again", "login" } },
		{ "part", { "prd", "uf", "numbers", "header", "meter" } },
	},
	cell = function(c) return Case(c.look, c.theme)[c.when][c.part] end,
	-- (Off, with the settings window open or shut: as a fresh login. Codex's
	-- frames wear nothing on their bars, forge cuts its own bars, and slate's
	-- accent is the game's gold.)
	expect = function(c)
		local off = c.when == "offopen" or c.when == "off" or c.when == "login"
		local function Off(...)
			if not off then return false end
			for i = 1, select("#", ...) do if c.look == select(i, ...) then return true end end
			return false
		end
		if c.part == "prd" then
			return Off("styleGeneral", "prdStyle", "prdBorder") and "clean" or c.theme == "forge" and "art+cut" or "art"
		elseif c.part == "uf" then
			return (c.theme == "codex" or Off("styleGeneral", "ufStyle", "ufBorder")) and "clean" or "art"
		elseif c.part == "numbers" then
			return Off("styleGeneral") and "game" or "ours"
		elseif c.part == "header" then
			return (c.theme == "slate" or Off("styleGeneral", "irStyle")) and "gold" or "theme"
		end
		return Off("styleGeneral", "irStyle", "dmBars") and "game" or "ours"
	end,
})
for _, state in pairs(started) do Forget(state) end
-- luacheck: pop
