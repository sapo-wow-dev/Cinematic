-- A party member's bars after the game draws its frame anew (PartyMemberFrame.lua's UpdateArt, its own steps and numbers
-- for Forever): the power bar stays under the health bar and the theme's art on it, out of a fight and in one, and
-- nothing protected is moved in a fight. A player, Hearthside, 2026-12-25 (B187); seen in game, run qb4ef.
--   python -I Tools/offline/run.py Tools/offline/partyredraw.lua [forever|retail] [off] < /dev/null
-- off: the redraw not heard, as before the fix: the bars must come out wrong, or this check proves nothing.
local F = dofile("Tools/style-lab/frames.lua")
local client, off = arg and arg[1] or "forever", arg and arg[2] == "off"
local fighting, guarded, timers, moves = false, false, {}, 0
local fails, wrongs = 0, 0
local function Check(ok, text)
	if ok then return print("PASS " .. text) end
	fails = fails + 1
	print("FAIL " .. text)
end

-- luacheck: push ignore 111 112 113 121 122 212
local function Member(holder, index)
	local frame = CreateFrame("Button", nil, holder)
	frame:SetSize(120, 53)
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -20 - index * 80)
	frame:Show()
	frame.unit = "party" .. index
	for _, key in ipairs({ "PlayerFrameContainer", "TargetFrameContainer", "TargetFrameContent", "PlayerFrameContent",
		"FrameTexture", "HealthBar", "ManaBar", "Portrait", "Texture", "Name" }) do frame[key] = false end
	frame.portrait = frame:CreateTexture(nil, "BACKGROUND")
	frame.portrait:SetSize(37, 37)
	frame.portrait:SetPoint("TOPLEFT", 7, -6)
	frame.healthbar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar:SetSize(70, 10)
	frame.healthbar:SetPoint("TOPLEFT", 47, -19)
	frame.manabar = CreateFrame("StatusBar", nil, frame)
	frame.manabar:SetSize(74, 7)
	frame.manabar:SetPoint("TOPLEFT", 44, -31)
	for _, bar in ipairs({ frame.healthbar, frame.manabar }) do
		bar:SetStatusBarTexture("GameArt")
		bar:GetStatusBarTexture().GetNumMaskTextures = function() return 0 end
		bar.IsProtected = function() return guarded end
		local Set = bar.SetPoint
		bar.SetPoint = function(...)
			if fighting then moves = moves + 1 end
			return Set(...)
		end
	end
	frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.name.IsProtected = function() return guarded end
	frame.name:SetPoint("TOPLEFT", 46, -6)
	frame.UpdateArt = function(self)
		self.healthbar:GetStatusBarTexture():SetTexture("GameArt")
		self.healthbar:SetHeight(10)
		self.manabar:SetWidth(74)
		local was = moves
		self.manabar:SetPoint("TOPLEFT", self, "TOPLEFT", 44, -31)
		moves = was -- (the game's own)
	end
	return frame
end
local list = {}
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	rawset(_G, "AlternatePowerBar", false)
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
	local holder = CreateFrame("Frame", "PartyFrame", UIParent)
	holder:Show()
	for i = 1, 4 do list[i] = Member(holder, i) end
	holder.GetChildren = function() return unpack(list) end
	_G.PartyFrame = holder
end)
InCombatLockdown = function() return fighting end
ns.RaidStyleParty = function() return false end
_G.EditModeManagerFrame = false
-- luacheck: pop

local function Run()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
	return #now
end
local function Settle() for _ = 1, 4 do Run() end timers = {} end
-- Under the health bar, as wide, the theme's own art on it.
local function Right(frame)
	local health, power = frame.healthbar, frame.manabar
	local gap = health:GetBottom() - power:GetTop()
	local art = health:GetStatusBarTexture():GetTexture()
	return gap >= 0 and math.abs(health:GetWidth() - power:GetWidth()) < 0.1 and art ~= "GameArt",
		("gap %.1f, widths %.0f and %.0f, art %s"):format(gap, health:GetWidth(), power:GetWidth(), tostring(art))
end
local function All()
	for i, frame in ipairs(list) do
		local ok, text = Right(frame)
		if not ok then return false, i .. ": " .. text end
	end
	return true, select(2, Right(list[1]))
end
local function Redraw() for _, frame in ipairs(list) do frame:UpdateArt() frame:UpdateArt() end end

local db = ns.db
for _, theme in ipairs({ "hearth", "forge", "codex", "void" }) do
	for _, state in ipairs({ "out of a fight", "in a fight", "in a fight, protected" }) do
		fighting, guarded = false, false
		ns.ApplyStyleTheme(theme, true)
		db.ufStyle, db.showInUnits, db.handleFrames = true, true, true
		ns.settingsStamp = (ns.settingsStamp or 0) + 1
		ns.RefreshUnitStyle()
		Settle()
		local shaped = db.ufShape ~= "game"
		local ok, text = All()
		if shaped then Check(ok, theme .. ", dressed: " .. text) end
		fighting, guarded, moves = state ~= "out of a fight", state:find("protected") ~= nil, 0
		Redraw()
		local queued = off and 0 or #timers
		if off then timers = {} else Run() end
		ok, text = All()
		if off then
			if shaped and not ok then wrongs = wrongs + 1 end
		elseif shaped and not guarded then
			Check(ok, ("%s, redrawn %s: %s"):format(theme, state, text))
			Check(queued == 1, ("%s: one dress for 8 redraws, not %d"):format(theme, queued))
		elseif shaped then
			Check(moves == 0, ("%s, redrawn %s: nothing moved in it (%d)"):format(theme, state, moves))
			fighting = false
			ns.RefreshUnitStyle() -- (PLAYER_REGEN_ENABLED)
			ok, text = All()
			Check(ok, theme .. ", at that fight's end: " .. text)
		end
		Settle()
	end
end
if off then Check(wrongs > 0, wrongs .. " states come out wrong with the redraw not heard") end
print(fails == 0 and "partyredraw: all passed" or ("partyredraw: %d FAILED"):format(fails))
if fails > 0 then os.exit(1) end
