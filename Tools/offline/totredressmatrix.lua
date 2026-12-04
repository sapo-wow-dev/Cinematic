-- The target of target's frame as the game sets its bars every frame, every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-23-tot-redress.md):
--   python -I Tools/offline/run.py Tools/offline/totredressmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/totredressmatrix.lua --base <ref>
-- The game's ToT frame sets its power bar's fill and color again every frame
-- it shows (TargetOfTargetMixin's OnUpdate). Unit Frames off, on with nothing
-- of ours on the bars (the game look), on with our health color, or a theme;
-- the game setting the power bar's fill and white again, a green mana color,
-- or the health bar's color; the same unit or a new one (a mage, class name
-- color). Each cell: what's on the frame right after the game's first set
-- (now), a moment later (after), and how often all of the frame was dressed
-- through a second of it (every frame or a few times).

local F = dofile("Tools/style-lab/frames.lua")
local client = arg and arg[1] or "forever"
local now = 100
local timers = {}
local who = "npc"

local function ToTFrame()
	local frame = CreateFrame("Button", "TargetFrameToT", UIParent)
	frame:SetSize(120, 50)
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 400, -80)
	frame:Show()
	frame.unit = "targettarget"
	frame.PlayerFrameContainer, frame.TargetFrameContainer, frame.TargetFrameContent = false, false, false
	frame.FrameTexture, frame.HealthBar, frame.ManaBar, frame.Name, frame.Portrait = false, false, false, false, false
	frame.portrait = frame:CreateTexture(nil, "BACKGROUND")
	frame.portrait:SetSize(36, 36)
	frame.portrait:SetPoint("TOPLEFT", 4, -4)
	frame.healthbar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar:SetSize(70, 10)
	frame.healthbar:SetPoint("TOPLEFT", 44, -14)
	frame.healthbar:SetStatusBarTexture("UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Health")
	frame.healthbar:SetStatusBarColor(0, 1, 0)
	frame.manabar = CreateFrame("StatusBar", nil, frame)
	frame.manabar:SetSize(70, 6)
	frame.manabar:SetPoint("TOP", frame.healthbar, "BOTTOM", 0, -1)
	frame.manabar:SetStatusBarTexture("UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Mana")
	frame.manabar:SetStatusBarColor(1, 1, 1)
	frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.name:SetPoint("BOTTOMLEFT", frame.healthbar, "TOPLEFT", 0, 2)
	frame.name:SetText("Kobold")
	return frame
end

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	ToTFrame()
end)
GetTime = function() return now end
C_Timer.After = function(wait, fn) timers[#timers + 1] = { at = now + wait, fn = fn } end
UnitExists = function(unit) return unit == "player" or unit == "target" or (unit == "targettarget" and who ~= "none") end
UnitIsPlayer = function(unit) return unit == "player" or (unit == "targettarget" and who == "mage") end
UnitClass = function(unit)
	if unit == "targettarget" and who == "mage" then return "Mage", "MAGE" end
	return "Warrior", "WARRIOR"
end
UnitReaction = function() return 2 end
UnitName = function(unit)
	if unit == "targettarget" then
		if who == "none" then return nil end
		return who == "mage" and "Jaina" or "Kobold"
	end
	return "Sapo"
end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
FACTION_BAR_COLORS = { [2] = { r = 1, g = 0.2, b = 0 } }
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } } -- (the stand-in's own answers anything)
UnitPowerType = function() return 0, "MANA" end
InCombatLockdown = function() return false end
-- luacheck: pop
local function RunTimers()
	for _ = 1, 20 do
		local due, left = {}, {}
		for _, t in ipairs(timers) do
			if t.at <= now then due[#due + 1] = t else left[#left + 1] = t end
		end
		timers = left
		if #due == 0 then return end
		for _, t in ipairs(due) do t.fn() end
	end
end

-- (All of the frame dressed: counted where Dress hands it on, the same in
-- the old code and the new: the hooks' Dress, its DressFrame.)
local function Upvalue(fn, name)
	for i = 1, 200 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v, i end
	end
end
local DressFrame = Upvalue(ns.RefreshUnitStyle, "DressFrame")
-- (DressFrame in its profiler wrapper since 426096f: the real one is its fn.)
if DressFrame and not Upvalue(DressFrame, "Dress") then DressFrame = Upvalue(DressFrame, "fn") end
local Dress = DressFrame and Upvalue(DressFrame, "Dress")
-- (Dress timed by the profiler (ns.Profiled, 2026-11-23): the wrapper's "fn" is
-- the Dress that calls DressFrame. Reach only: the same function counted.)
if Dress and not Upvalue(Dress, "DressFrame") and Upvalue(Dress, "fn") then Dress = Upvalue(Dress, "fn") end
local dressed = 0
if Dress then
	local _, index = Upvalue(Dress, "DressFrame")
	debug.setupvalue(Dress, index, function(...) dressed = dressed + 1 return DressFrame(...) end)
end

local db = ns.db
-- (Settings written straight to db here: the settings stamp bumped with each
-- refresh, as a settings change does, or UnitStyle's kept Live answer
-- (ns.SettingsGate, 2026-12-03) stayed "nothing changed" and no cell dressed.)
do
	local refresh = ns.RefreshUnitStyle
	ns.RefreshUnitStyle = function(...)
		ns.settingsStamp = (ns.settingsStamp or 0) + 1
		return refresh(...)
	end
end
local tot = _G.TargetFrameToT
local power, health, name = tot.manabar, tot.healthbar, tot.name

local function Color(r, g, b) return ("%.2f,%.2f,%.2f"):format(r or -1, g or -1, b or -1) end
local function Look()
	local fill = power:GetStatusBarTexture()
	local art = fill and (fill.GetAtlas and fill:GetAtlas() or fill:GetTexture())
	local ours = art and not tostring(art):find("TargetofTarget") and "ours" or "game"
	return ("P=%s:%s H=%s N=%s"):format(ours, Color(power:GetStatusBarColor()), Color(health:GetStatusBarColor()),
		Color(name:GetTextColor()))
end

local MANA_FILL = "UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Mana"
local function GameSet(set)
	if set == "health" then
		health:SetStatusBarColor(0, 1, 0)
	else
		power:SetStatusBarTexture(MANA_FILL)
		if set == "green" then power:SetStatusBarColor(0, 1, 0) else power:SetStatusBarColor(1, 1, 1) end
	end
end

local function Reset()
	db.ufStyle = false
	ns.RefreshUnitStyle()
	timers = {}
	now = now + 10
	who = "npc"
	health:SetStatusBarTexture("UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Health")
	health:SetStatusBarColor(0, 1, 0)
	power:SetStatusBarTexture(MANA_FILL)
	power:SetStatusBarColor(1, 1, 1)
	name:SetTextColor(1, 0.82, 0)
	-- (What those sets started, run out before the cell's own.)
	now = now + 3
	RunTimers()
end

local Matrix = dofile("Tools/offline/matrix.lua")
local cells = Matrix.Run({
	name = "tot-redress",
	fixed = { client = client },
	dims = {
		{ "look", { "off", "plain", "colored", "theme" } },
		{ "set", { "power", "green", "health" } },
		{ "unit", { "same", "new" } },
	},
	cell = function(c)
		Reset()
		if c.look ~= "off" then
			-- (The theme first: "game" takes the Unit Frames switch off with it.)
			ns.ApplyStyleTheme(c.look == "theme" and "forge" or "game", true)
			db.ufStyle, db.styleGeneral = true, true
			local up, steps = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
			while up and steps < 10 do db[up], up, steps = true, ns.PageSwitchOf(up), steps + 1 end
			db.ufNameColor = "class"
			db.ufHealthColor = c.look == "colored" and "custom" or (c.look == "plain" and "game" or db.ufHealthColor)
			if c.look == "colored" then db.ufHealthR, db.ufHealthG, db.ufHealthB = 0.8, 0.1, 0.1 end
		end
		ns.RefreshUnitStyle()
		now = now + 3
		RunTimers()
		if c.unit == "new" then who = "mage" end
		dressed = 0
		GameSet(c.set)
		local first = Look()
		-- (A second of it: the game sets the bars again each frame.)
		for _ = 1, 60 do
			now = now + 1 / 60
			RunTimers()
			GameSet(c.set == "health" and "health" or "power")
		end
		now = now + 0.3
		RunTimers()
		local out = ("now %s | after %s | dressed=%s"):format(first, Look(), dressed >= 30 and "every-frame"
			or dressed > 0 and "few" or "none")
		db.ufStyle = false
		ns.RefreshUnitStyle()
		return out
	end,
	pins = (function()
		-- (What's right, part by part. The power bar: the game's look but a
		-- green mana color tinted back to mana's at once (then the game's white
		-- again); a theme's fill and color. Health: the game's green, our red,
		-- or the theme's. The name: the game's gold off, else by class or
		-- reaction (a new unit's at once). All of the frame dressed on every set
		-- only where a bar carries ours (the game's set covers it); a few times
		-- where nothing of ours is on the bar set.)
		local P = {
			off = { power = "game:1.00,1.00,1.00", green = "game:0.00,1.00,0.00", health = "game:1.00,1.00,1.00" },
			plain = { power = "game:1.00,1.00,1.00", green = "game:0.00,0.55,1.00", health = "game:1.00,1.00,1.00" },
			theme = { power = "ours:0.22,0.45,0.74", green = "ours:0.22,0.45,0.74", health = "ours:0.22,0.45,0.74" },
		}
		P.colored = P.plain
		local H = { off = "0.00,1.00,0.00", plain = "0.00,1.00,0.00", colored = "0.80,0.10,0.10", theme = "0.85,0.27,0.08" }
		local N = { same = "1.00,0.20,0.00", new = "0.25,0.78,0.92" }
		local list = {}
		for _, look in ipairs({ "off", "plain", "colored", "theme" }) do
			for _, set in ipairs({ "power", "green", "health" }) do
				for _, unit in ipairs({ "same", "new" }) do
					local name = look == "off" and "1.00,0.82,0.00" or N[unit]
					local after = set == "green" and (look == "theme" and P.theme.power or "game:1.00,1.00,1.00") or P[look][set]
					-- (A bar with ours on it: was all of the frame dressed on every set
					-- (every-frame). Now the same set again puts that one bar's look
					-- back, so a few whole dresses, the look the same. 2026-12-03, run
					-- qb8e2, OK'd by the user.)
					list[#list + 1] = { ("look=%s set=%s unit=%s"):format(look, set, unit),
						("now P=%s H=%s N=%s | after P=%s H=%s N=%s | dressed=%s"):format(P[look][set], H[look], name, after,
							H[look], name, look == "off" and "none" or "few") }
					-- (The page off: no restyle at all, nothing dressed. Audit 2026-11-25,
					-- OK'd by the user: was "few".)
				end
			end
		end
		return list
	end)(),
})

-- Garbage of the power bar's hooks (2026-12-03 /perf): the game setting the
-- bar's color, its own power's (the hook keeps it, asks whether it's the
-- power's color) and the bar's value changing (the keep check), 1000 each,
-- the game look on (the bar dressed, nothing of ours on it). Was a new color
-- table and a compare closure each color set, a redress closure each value
-- change: ~0.1 KB a set, ~0.05 a change (Unit power keep 11 KB a second,
-- the hook ~13, in a fight). Now next to nothing.
do
	local gfails = 0
	local function GCheck(name, ok, detail)
		if not ok then gfails = gfails + 1 end
		print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	end
	Reset()
	ns.ApplyStyleTheme("game", true)
	db.ufStyle, db.styleGeneral = true, true
	local up, steps = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
	while up and steps < 10 do db[up], up, steps = true, ns.PageSwitchOf(up), steps + 1 end
	db.ufHealthColor = "game"
	ns.RefreshUnitStyle()
	now = now + 3
	RunTimers()
	power:SetStatusBarColor(0, 0, 1)
	now = now + 3
	RunTimers()
	local function KB(fn)
		collectgarbage("collect")
		collectgarbage("stop")
		local a = collectgarbage("count")
		for _ = 1, 1000 do fn() end
		local kb = collectgarbage("count") - a
		collectgarbage("restart")
		timers = {}
		return kb
	end
	-- (The stand-in's own share, a bar with no hooks of ours, taken off; and
	-- the game's timers as the game's (a closure handed in is the caller's,
	-- the timer itself the game's).)
	local plain = CreateFrame("StatusBar")
	plain:SetStatusBarTexture(MANA_FILL)
	local After = C_Timer.After
	-- luacheck: push ignore 122
	C_Timer.After = function() end
	local sets = KB(function() power:SetStatusBarColor(0, 0, 1) end) - KB(function() plain:SetStatusBarColor(0, 0, 1) end)
	local changes = KB(function() power:SetValue(5) end) - KB(function() plain:SetValue(5) end)
	C_Timer.After = After
	-- luacheck: pop
	GCheck("power bar: 1000 of the game's color sets (its power's own) make under 30 KB", sets < 30,
		("%.1f KB"):format(sets))
	GCheck("power bar: 1000 value changes (the keep check) make under 10 KB", changes < 10, ("%.1f KB"):format(changes))
	db.ufStyle = false
	ns.RefreshUnitStyle()

	-- Standing still with a target of target (2026-12-03 idle keepers): the game
	-- sets the same fill, color and value on its bars every frame. Each set
	-- queued a whole dress 0.2 s on, so the frame was dressed ~5 times a
	-- second for nothing (0.22 ms each, /perf). Now the same again on a plain
	-- bar, for the same unit, dresses nothing; a new target of target (UNIT_TARGET
	-- target) or a changed set still does. Old way: ns.perfOld.totIdle.
	-- (Reset drops the timers: a dress queued then stays "queued" for good and
	-- no later set queues one. Its queue emptied first, as a real timer would.)
	local refreshFn = Upvalue(ns.RefreshUnitStyle, "refresh")
	local later = refreshFn and Upvalue(refreshFn, "later")
	-- (theme: a theme's look on the bars, so each game set covers ours.)
	-- (nobody: the frame's unit gone, UnitName nil, as in-game run q9e67's.)
	local function Still(oldWay, change, theme, nobody)
		Reset()
		if nobody then who = "none" end
		if later then wipe(later.queued) end
		ns.perfOld = oldWay and { totIdle = true, totOurs = true } or nil
		ns.ApplyStyleTheme(theme and "forge" or "game", true)
		db.ufStyle, db.styleGeneral = true, true
		local up2, steps2 = ns.PageSwitchOf and ns.PageSwitchOf("ufStyle"), 0
		while up2 and steps2 < 10 do db[up2], up2, steps2 = true, ns.PageSwitchOf(up2), steps2 + 1 end
		db.ufNameColor = "class"
		if not theme then db.ufHealthColor = "game" end
		ns.RefreshUnitStyle()
		now = now + 3
		RunTimers()
		GameSet("power") -- (the first set after the refresh: seen once)
		now = now + 1
		RunTimers()
		dressed = 0
		local began = os.clock()
		for i = 1, 120 do -- (two seconds of frames)
			now = now + 1 / 60
			RunTimers()
			if change and i == 60 then
				if change == "unit" then
					who = "mage"
					wow.Fire("UNIT_TARGET", "target")
				else
					power:SetStatusBarTexture("UI-HUD-UnitFrame-TargetofTarget-PortraitOn-Bar-Rage")
				end
			end
			GameSet("power")
			power:SetMinMaxValues(0, 100)
			power:SetValue(50)
		end
		now = now + 0.5
		RunTimers()
		local spent = os.clock() - began
		local count, look = dressed, Look()
		ns.perfOld = nil
		db.ufStyle = false
		ns.RefreshUnitStyle()
		return count, look, spent
	end
	local old = Still(true)
	local new, look = Still(false)
	GCheck("still, old way: the target of target dressed again and again", old >= 5, old .. " dresses in 2 s")
	GCheck("still: the same sets every frame dress it no more", new == 0, new .. " dresses in 2 s")
	GCheck("still: its look as the old way's", look:find("P=game:1.00,1.00,1.00", 1, true) ~= nil, look)
	local unitNew, unitLook = Still(false, "unit")
	GCheck("a new target of target mid-way: dressed, its name by class", unitNew >= 1
		and unitLook:find("N=0.25,0.78,0.92", 1, true) ~= nil, unitNew .. " dresses, " .. unitLook)
	local fillNew = Still(false, "fill")
	GCheck("a new fill set mid-way: dressed again", fillNew >= 1, fillNew .. " dresses")

	-- With a theme's look on the bars (2026-12-03, in-game run qb8e2): each of
	-- the game's sets covers ours, and each dressed all of the frame, about
	-- 2 a frame (138 a second at 69 fps). Now the same set again, for the same
	-- unit, puts that one bar's look back. Old way: ns.perfOld.totOurs.
	local oldOurs, oldOursLook, oldSpent = Still(true, nil, true)
	local newOurs, newOursLook, newSpent = Still(false, nil, true)
	print(("INFO theme, 2 s of the game's sets: %.1f ms old, %.1f ms new (the stand-in's, not the game's)"):format(oldSpent * 1000, newSpent * 1000))
	GCheck("theme, old way: the whole frame dressed on every set", oldOurs >= 100, oldOurs .. " dresses in 2 s")
	GCheck("theme: the same sets every frame dress the whole frame no more", newOurs == 0, newOurs .. " dresses in 2 s")
	GCheck("theme: its look as the old way's, ours on the bar", newOursLook == oldOursLook
		and newOursLook:find("P=ours", 1, true) ~= nil, newOursLook .. " / old " .. oldOursLook)
	local unitOurs, unitOursLook = Still(false, "unit", true)
	GCheck("theme: a new target of target mid-way: dressed, its name by class", unitOurs >= 1
		and unitOursLook:find("N=0.25,0.78,0.92", 1, true) ~= nil, unitOurs .. " dresses, " .. unitOursLook)
	local fillOurs = Still(false, "fill", true)
	GCheck("theme: a new fill set mid-way: dressed again", fillOurs >= 1, fillOurs .. " dresses")

	-- A frame with no unit (2026-12-03, in-game run q9e67: no target of target,
	-- its bars set each frame): UnitName nil read as a new unit each set, so
	-- every set dressed all of it, 2 a frame, at the game's look or ours. Now
	-- no unit twice is the same. Old way: ns.perfOld.totIdle.
	for _, theme in ipairs({ false, true }) do
		local label = theme and "theme" or "game's look"
		local oldNone = Still(true, nil, theme, true)
		local newNone = Still(false, nil, theme, true)
		GCheck(label .. ", no unit, old way: dressed on every set", oldNone >= 100, oldNone .. " dresses in 2 s")
		GCheck(label .. ", no unit: the same sets dress it no more", newNone == 0, newNone .. " dresses in 2 s")
	end
	who = "npc"
	if gfails > 0 or (cells and (cells.fails or 0) > 0) then os.exit(1) end
end
