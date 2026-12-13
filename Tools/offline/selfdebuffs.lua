-- The Shoulder Cam's stand-in target frame of you: its debuffs' borders and
-- stack counts (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selfdebuffs.lua <forever|retail> < /dev/null
-- The game's target frame draws a thin border in the color of the debuff's
-- type; ours squeezed the buff bar's thick one, the type's symbol in it, over
-- the small icon (user 2026-12-13, Fevered Fatigue). The type hidden (a fight
-- on Forever): the buff bar's, at its own proportions (40 round a 30 icon). A
-- stack count only where the game shows one, never a hidden one's old number.
-- Says PASS or FAIL per check.
local F = dofile("Tools/style-lab/frames.lua")
-- Stand-in game frames, laid out as the game's (as unitmatch.lua's): the
-- frame art over the whole frame, the portrait to one side, the bars by it.
function GameFrame(name, flip) -- luacheck: ignore 111
	local frame = CreateFrame("Button", name, UIParent)
	frame:SetSize(232, 100)
	frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", flip and 300 or 20, -20)
	frame:Show()
	frame.unit = flip and "target" or "player"
	local holder = CreateFrame("Frame", nil, frame)
	holder:SetAllPoints()
	-- (The stand-in answers any unknown key with a stub: the other layout's keys none.)
	frame.PlayerFrameContainer, frame.TargetFrameContainer, frame.TargetFrameContent = false, false, false
	frame.FrameTexture, frame.HealthBar, frame.ManaBar, frame.Name, frame.Portrait = false, false, false, false, false
	frame[flip and "TargetFrameContainer" or "PlayerFrameContainer"] = holder
	holder.FrameTexture = holder:CreateTexture(nil, "BORDER")
	holder.FrameTexture:SetAllPoints()
	holder.FrameTexture:SetAtlas("UI-HUD-UnitFrame-" .. (flip and "Target" or "Player") .. "-PortraitOn")
	frame.portrait = holder:CreateTexture(nil, "BACKGROUND")
	frame.portrait:SetSize(60, 60)
	frame.portrait:SetPoint(flip and "TOPRIGHT" or "TOPLEFT", flip and -24 or 24, -19)
	frame.healthbar = CreateFrame("StatusBar", nil, frame)
	frame.healthbar:SetSize(124, 20)
	frame.healthbar:SetPoint(flip and "TOPLEFT" or "TOPRIGHT", flip and 22 or -22, -40)
	frame.healthbar:SetStatusBarTexture("UI-HUD-UnitFrame-" .. (flip and "Target" or "Player") .. "-PortraitOn-Bar-Health")
	frame.healthbar:SetStatusBarColor(1, 1, 1)
	frame.manabar = CreateFrame("StatusBar", nil, frame)
	frame.manabar:SetSize(124, 10)
	frame.manabar:SetPoint("TOP", frame.healthbar, "BOTTOM", 0, -1)
	frame.manabar:SetStatusBarTexture("UI-HUD-UnitFrame-" .. (flip and "Target" or "Player") .. "-PortraitOn-Bar-Mana")
	-- (Each bar's numbers, as the game's: TextString, in the middle.)
	for _, bar in ipairs({ frame.healthbar, frame.manabar }) do
		bar.TextString = bar:CreateFontString(nil, "OVERLAY", "TextStatusBarText")
		bar.TextString:SetPoint("CENTER", bar, "CENTER", 0, 0)
	end
	frame.name = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	frame.name:SetPoint("BOTTOMLEFT", frame.healthbar, "TOPLEFT", 0, 4)
	frame.name:SetText("Sapo")
	-- (The target frame's level ring and level, as Forever's: where a theme
	-- with a shaped portrait lifts them onto a badge and shrinks them.)
	if flip then
		local content = CreateFrame("Frame", nil, frame)
		content:SetAllPoints()
		local main = CreateFrame("Frame", nil, content)
		main:SetAllPoints()
		frame.TargetFrameContent, content.TargetFrameContentMain = content, main
		main.LevelBackgroundCircle = main:CreateTexture(nil, "ARTWORK")
		main.LevelBackgroundCircle:SetSize(39, 39)
		main.LevelBackgroundCircle:SetPoint("TOPLEFT", frame, "TOPLEFT", 180, -54)
		main.LevelText = main:CreateFontString(nil, "OVERLAY", "GameNormalNumberFont")
		main.LevelText:SetPoint("CENTER", main.LevelBackgroundCircle, "CENTER", 0, 0)
		main.LevelText:SetText("11")
		main.ReputationColor = main:CreateTexture(nil, "ARTWORK")
		main.ReputationColor:SetSize(135, 18)
		main.ReputationColor:SetPoint("TOPLEFT", frame, "TOPLEFT", 15, -26)
	end
	return frame
end

local client = ...
client = client or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
	GameFrame("PlayerFrame", false)
	GameFrame("TargetFrame", true)
end)
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local caught = {}
ns.ReportError = function(err) caught[#caught + 1] = tostring(err) end
local SECRET = "a hidden type"
issecretvalue = function(v) return v == SECRET end
UnitExists = function(unit) return unit == "player" end
UnitIsUnit = function(a, b) return a == b end
InCombatLockdown = function() return false end
GetCVar = function(name) if name == "autoSelfCast" then return "1" end end
C_UnitAuras = { GetAuraDataByAuraInstanceID = function() return nil end }
ns.ShoulderCamUnlocked = function() return true end
local setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return setting(key, ...) end
-- (The game's colors by type; a hidden type errors, as indexing by one does.)
local COLORS = { Disease = { 0.6, 0.4, 0 }, Magic = { 0.2, 0.6, 1 }, None = { 0.8, 0, 0 } }
AuraUtil = { GetAuraBorderColor = function(kind)
	if kind == SECRET then error("a secret index") end
	local c = COLORS[kind] or COLORS.None
	return { GetRGB = function() return c[1], c[2], c[3] end }
end }
-- The game's debuff bar's icon: the thick border, and a count.
local function Icon(id, kind, count, countUp)
	return { IsShown = function() return true end,
		Icon = { GetTexture = function() return "icon" .. id end },
		buttonInfo = { auraInstanceID = id, index = id, texture = "icon" .. id, debuffType = kind },
		Count = { IsShown = function() return countUp end, GetText = function() return count end },
		DebuffBorder = { IsShown = function() return true end, GetTexture = function() return "barborder" end,
			GetTexCoord = function() return 0.1, 0.2, 0.3, 0.4 end, GetVertexColor = function() return 1, 1, 1 end } }
end
local one = Icon(1, "Disease", "3", false)
BuffFrame = { auraFrames = {} }
local debuffs = { one, Icon(2, nil, "2", true), Icon(3, "", "", false) }
DebuffFrame = { auraFrames = debuffs }
-- luacheck: pop

ns.db.shoulderCam, ns.db.shoulderCamFakeSelf = true, true
wow.Fire("PLAYER_REGEN_ENABLED")
local state = ns.ShoulderFakeSelfState()
local click = state.button and state.button:GetScript("OnClick")
if click then click(state.button, "LeftButton", true) end
-- What's drawn: every write to the border kept, as the copies are made anew.
local copies, count = ns.ShoulderSelfTargetAuraCopies()
Check("three debuffs up", count == 3, count)
local drawn = {}
for i = 1, count do
	local border, text = copies[i].Border, copies[i].Count
	local seen = { points = {}, sets = 0 }
	drawn[i] = seen
	border.ClearAllPoints = function() seen.points = {} end
	border.SetPoint = function(_, point, x, y) seen.points[point] = { x, y } end
	border.SetTexture = function(_, art) seen.art, seen.sets = art, seen.sets + 1 end
	border.SetTexCoord = function(_, ...) seen.coords = { ... } end
	border.SetVertexColor = function(_, r, g, b) seen.color = ("%.1f %.1f %.1f"):format(r, g, b) end
	text.SetShown = function(_, on) seen.count = on end
end
local function Again() ns.ShoulderSelfTargetBeside(0) end
local function Spill(seen)
	local a, b = seen.points.TOPLEFT, seen.points.BOTTOMRIGHT
	return a and b and a[1] == -a[2] and a[1] == -b[1] and b[1] == -b[2] and -a[1] or nil
end
-- (Through the hidden look and back, so each is set with the writes watched.)
local kinds = {}
for i, b in ipairs(debuffs) do kinds[i], b.buttonInfo.debuffType = b.buttonInfo.debuffType or false, SECRET end
Again()
for i, seen in ipairs(drawn) do
	local want = copies[i].size / 6
	Check("type hidden " .. i .. ": the buff bar's border", seen.art == "barborder", seen.art)
	Check("type hidden " .. i .. ": at its own proportions", Spill(seen) and math.abs(Spill(seen) - want) < 0.01, Spill(seen))
end
for i, b in ipairs(debuffs) do b.buttonInfo.debuffType = kinds[i] or nil end
Again()
local want = { "0.6 0.4 0.0", "0.8 0.0 0.0", "0.8 0.0 0.0" }
for i, seen in ipairs(drawn) do
	Check("type known " .. i .. ": the target frame's border", seen.art == "Interface\\Buttons\\UI-Debuff-Overlays", seen.art)
	Check("type known " .. i .. ": its part of the art", seen.coords and seen.coords[1] == 0.296875 and seen.coords[4] == 0.515625)
	Check("type known " .. i .. ": a unit past the icon", Spill(seen) == 1, Spill(seen))
	Check("type known " .. i .. ": its type's color", seen.color == want[i], seen.color)
end
Check("a hidden count stays hidden", drawn[1].count == false, drawn[1].count)
Check("a shown count shows", drawn[2].count == true, drawn[2].count)
local sets = drawn[1].sets
Again()
Check("nothing changed: the border not set again", drawn[1].sets == sets, drawn[1].sets - sets)
one.buttonInfo.debuffType = "Magic"
Again()
Check("another type in its place: its color", drawn[1].color == "0.2 0.6 1.0", drawn[1].color)
Check("no errors", #caught == 0, caught[1])
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
