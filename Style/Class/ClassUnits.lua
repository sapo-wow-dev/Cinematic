-- What every frame of ours over one of the game's unit frames needs (the class looks: ClassFrames.lua): a unit's health, power, name,
-- level and face put on it, the game's own parts see-through under it, and the events it listens to.
-- A record: { key =, host = the game's frame, f = ours, fixed = a unit or nil }. What only one look has hangs on its frame and is
-- asked for: f.Follow(f), f.Second(o), f.Side(o).
-- Health and power are secret in the game's hands, so they go from its calls straight into the bars, never read.
-- Cost: nothing by itself; a call or two and no table for each event of a unit that's worn.
local _, ns = ...
ns.Module("style", function()

local HEALTH, MANA, OFFLINE = { 1, 0.17, 0.2 }, { 0.5, 0.6, 0.88 }, { 0.5, 0.5, 0.5 }
local Units = {}
ns.ClassUnits = Units

local function Plain(value) return value ~= nil and not (issecretvalue and issecretvalue(value)) end
local function Dots(on) -- (screen pixels to a point)
	local _, tall = GetPhysicalScreenSize()
	local scale = on:GetEffectiveScale()
	return Plain(scale) and type(tall) == "number" and math.max(scale * tall / 768, 0.1) or 1
end

local function Unit(o) return o.fixed or o.host.unit or o.host.unitToken or o.key end -- (the vehicle driven, while driving one)

local function Flow(bar, value, snap)
	local ease = not snap and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut
	if ease then bar:SetValue(value, ease) else bar:SetValue(value) end
end
local function Fill(bar, value, most, snap)
	-- (No power at all, as most beasts: a bar from 0 to 0 would be drawn full.)
	if Plain(most) and most <= 0 then value, most = 0, 1 end
	bar:SetMinMaxValues(0, most)
	Flow(bar, value, snap)
end
-- The bars' numbers: the game's own words, as it writes them on its bar under ours (left, right and middle: its Status Text setting, 554 K,
-- rounding, "Dead", the mouse on it). Its words may be secret: only passed on.
-- Cost: a call or two more each time the game writes, on worn frames only.
local FIELDS = { "TextString", "LeftText", "RightText" }
local written = setmetatable({}, { __mode = "k" }) -- (the game's text: ours that say the same)
function Units.Copy(bar, texts, on)
	if not (bar and bar.TextString) then return false end
	for i, field in ipairs(FIELDS) do
		local theirs, ours = bar[field], texts[i]
		if theirs then
			local list = written[theirs]
			if on and not list then
				list = {}
				written[theirs] = list
				hooksecurefunc(theirs, "SetText", function(_, words) for text in pairs(list) do text:SetText(words) end end)
			end
			if list then list[ours] = on or nil end
		end
		if on and theirs then ours:SetText(theirs:GetText()) else ours:SetText("") end
	end
	return on
end
-- DEAD and UNCONSCIOUS (f.fallen, by the game's own two texts, f.fell): ours is up while the game's is, see-through under us.
-- Cost: two looks each time the game checks (a target's health, a new target), 5 times a second for a target's target. No garbage.
function Units.Fallen(o)
	local f = o.f
	if not (f and f.fallen) then return end
	for i, ours in ipairs(f.fallen) do
		local up = f.fell[i]:IsShown()
		ours:SetShown(Plain(up) and up)
	end
end
-- Where the game's bar has no such texts (f.copied is false): numbers, percent, or none, by the same setting.
local says
local function Says(text, value, most, percent)
	if says == "PERCENT" and percent then text:SetFormattedText("%d%%", percent)
	elseif says then text:SetFormattedText("%d / %d", value, most)
	else text:SetText("") end
end
-- The heals on their way, after the health bar's end (Draw in ClassFrames.lua).
local function Coming(o)
	local bar, unit = o.f.coming, Unit(o)
	if not bar then return end
	local heal = UnitGetIncomingHeals(unit)
	if type(heal) == "nil" then heal = 0 end -- (secret or not: only its type is asked)
	Fill(bar, heal, UnitHealthMax(unit), true)
end
-- A shield on them, over the health bar from its right end back (Draw in ClassFrames.lua). Always secret: straight into the bar.
local function Shield(o)
	local bar, unit = o.f.shield, Unit(o)
	if bar then Fill(bar, UnitGetTotalAbsorbs(unit), UnitHealthMax(unit), true) end
end
local function Health(o, snap)
	if snap then
		Coming(o)
		Shield(o)
	end
	local unit, f = Unit(o), o.f
	Fill(f.health, UnitHealth(unit), UnitHealthMax(unit), snap)
	if f.healthText and not f.copied then
		Says(f.healthText, UnitHealth(unit), UnitHealthMax(unit), says == "PERCENT" and UnitHealthPercent and CurveConstants
			and UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end
end
local function Power(o, snap)
	local unit, f = Unit(o), o.f
	if not f.power then return end
	Fill(f.power, UnitPower(unit), UnitPowerMax(unit), snap)
	if f.powerText and not f.copied then
		local most = UnitPowerMax(unit)
		if Plain(most) and most <= 0 then f.powerText:SetText("") -- (no power at all: the game writes nothing)
		elseif not Plain(most) and says and says ~= "PERCENT" and _G.C_StringUtil and _G.C_StringUtil.TruncateWhenZero then
			-- (A target's is secret, out of a fight too: these two take it, and give an empty text for a most of 0.)
			f.powerText:SetText(_G.C_StringUtil.WrapString(_G.C_StringUtil.TruncateWhenZero(most), ("%d / "):format(UnitPower(unit))))
		else Says(f.powerText, UnitPower(unit), most, says == "PERCENT" and UnitPowerPercent and CurveConstants
			and UnitPowerPercent(unit, nil, false, CurveConstants.ScaleTo100)) end
	end
	if f.grown then Fill(f.second, UnitPower(unit, o.secondType), UnitPowerMax(unit, o.secondType), snap) end
end
local function Tint(bar, token)
	local color = Plain(token) and token ~= "MANA" and _G.PowerBarColor and _G.PowerBarColor[token]
	local tone, mana = bar.tone or 1, bar.mana or MANA -- (the Warrior's are duller)
	if color and color.r then bar:SetStatusBarColor(color.r * tone, color.g * tone, color.b * tone) else bar:SetStatusBarColor(mana[1], mana[2], mana[3]) end
end
local function Kind(o)
	if not o.f.power then return end
	local _, token = UnitPowerType(Unit(o))
	Tint(o.f.power, token)
	if o.f.Second then o.f.Second(o) end
	Power(o, true)
end
local function Level(o, now)
	local text, unit = o.f.level, Unit(o)
	if not text then return end
	local level = now or UnitLevel(unit)
	if o.key == "player" or o.f.spec.yours then return text:SetText(level) end
	-- (The target's: the game's own skull and dragon are see-through, so ?? for a skull and + for an elite.)
	local rank = UnitClassification(unit)
	if Plain(level) and level <= 0 then text:SetText("??")
	else text:SetFormattedText(not o.f.spec.bare and Plain(rank) and rank:find("elite") and "%d+" or "%d", level) end
	local foe = UnitCanAttack("player", unit)
	local color = Plain(foe) and foe and Plain(level) and _G.GetCreatureDifficultyColor and _G.GetCreatureDifficultyColor(level)
	if color then text:SetTextColor(color.r, color.g, color.b) else text:SetTextColor(1, 0.82, 0) end
end
local function Online(o)
	if o.key ~= "party" then return end
	local on = UnitIsConnected(Unit(o))
	local gone = Plain(on) and not on
	local color = gone and OFFLINE or o.f.health.color or HEALTH -- (a class's own green)
	o.f.health:SetStatusBarColor(color[1], color[2], color[3])
	o.f.face:SetDesaturated(gone)
end
-- The game's own two options: a class icon in place of a player's face, yours by one, anyone else's by the other. A creature, a pet or a
-- vehicle keeps its face. (Whether it's you can be secret: then only where both options say the same.)
local function ByClass(unit)
	local yours, theirs = GetCVar("ReplaceMyPlayerPortrait") == "1", GetCVar("ReplaceOtherPlayerPortraits") == "1"
	if not (yours or theirs) then return nil end
	if unit ~= "player" then
		local human, you = (_G.UnitIsHumanPlayer or UnitIsPlayer)(unit), UnitIsUnit(unit, "player")
		if not (Plain(human) and human) then return nil end
		if not Plain(you) then yours = yours and theirs elseif not you then yours = theirs end
	end
	local _, class = UnitClass(unit)
	return yours and Plain(class) and _G.GetClassAtlas and _G.GetClassAtlas(class) or nil
end
local function Face(face, unit)
	local icon = ByClass(unit)
	if icon then face:SetAtlas(icon) else SetPortraitTexture(face, unit) end
end
-- The game's settings a frame of ours follows.
local FOLLOWS = { statusText = true, statusTextDisplay = true, ReplaceMyPlayerPortrait = true, ReplaceOtherPlayerPortraits = true }
Units.Face, Units.FOLLOWS = Face, FOLLOWS
local function Who(o)
	local unit = Unit(o)
	local name, last = UnitName(unit)
	-- (Forever's players have two names; retail's second is the realm.)
	if last and not ns.isRetail then o.f.name:SetFormattedText("%s %s", name, last) else o.f.name:SetText(name) end
	Level(o)
	if o.f.Side then o.f.Side(o) end
	Online(o)
	Face(o.f.face, unit)
end
local function Refresh(o)
	if not UnitExists(Unit(o)) then return end
	if o.f.Follow then o.f:Follow() end
	if o.f.healthText and not o.f.copied then says = GetCVar("statusText") == "1" and GetCVar("statusTextDisplay") or nil end
	Who(o)
	Health(o, true)
	Kind(o)
end
Units.Refresh, Units.Health, Units.Coming, Units.Power, Units.Level = Refresh, Health, Coming, Power, Level
Units.Shield, Units.Unit, Units.Tint, Units.Online, Units.Dots = Shield, Unit, Tint, Online, Dots

-- The game's own parts, see-through while ours is on. The boxes stay at the alpha set; a texture's or a name's comes
-- back with a color or a blink of the game's, so those are held.
local held, holding = setmetatable({}, { __mode = "k" }), false
local function Hold(region)
	if holding or not held[region] then return end
	holding = true
	region:SetAlpha(0)
	holding = false
end
local function Clear(region, clear)
	if not region then return end
	if region.SetVertexColor then
		if clear and held[region] == nil then
			hooksecurefunc(region, "SetAlpha", Hold)
			hooksecurefunc(region, "SetVertexColor", Hold)
		end
		held[region] = clear
	end
	region:SetAlpha(clear and 0 or 1)
end
local PARTS = {
	player = function(host, clear)
		local content = host.PlayerFrameContent
		Clear(host.PlayerFrameContainer, clear)
		Clear(content.PlayerFrameContentMain, clear)
		Clear(content.PlayerFrameContentContextual and content.PlayerFrameContentContextual.PlayerPortraitCornerIcon, clear)
	end,
	target = function(host, clear)
		local content = host.TargetFrameContent
		Clear(host.TargetFrameContainer, clear)
		Clear(content.TargetFrameContentMain, clear)
		Clear(content.TargetFrameContentContextual and content.TargetFrameContentContextual.HighLevelTexture, clear)
	end,
	-- (The Shoulder Cam's stand-in for your target frame while it's you: its parts carry the game's names, its PvP icon stays.)
	self = function(host, clear)
		local stand = host.stand
		local main = stand.TargetFrameContent.TargetFrameContentMain
		for _, part in ipairs({ stand.TargetFrameContainer, stand.healthbar, stand.manabar, stand.name }) do Clear(part, clear) end
		Clear(main.ReputationColor, clear)
		Clear(main.LevelBackgroundCircle, clear)
		Clear(main.LevelText, clear)
	end,
	pet = function(_, clear)
		for _, name in ipairs({ "PetPortrait", "PetFrameTexture", "PetFrameFlash", "PetAttackModeTexture", "PetName", "PetFrameHealthBar",
			"PetFrameManaBar" }) do Clear(_G[name], clear) end
	end,
	party = function(host, clear)
		for _, key in ipairs({ "Portrait", "Texture", "VehicleTexture", "Flash", "Name", "HealthBarContainer", "ManaBar" }) do
			Clear(host[key], clear)
		end
		Clear(host.PartyMemberOverlay and host.PartyMemberOverlay.Status, clear)
	end,
	tot = function(host, clear)
		for _, key in ipairs({ "Portrait", "FrameTexture", "Name", "HealthBar", "ManaBar" }) do Clear(host[key], clear) end
	end,
	partypet = function(host, clear)
		for _, key in ipairs({ "Portrait", "Texture", "Flash", "HealthBar" }) do Clear(host[key], clear) end
	end,
}
PARTS.focus = PARTS.target
Units.PARTS = PARTS

-- Events every frame listens to, for its own units; then what only one kind needs.
Units.EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
	"UNIT_PORTRAIT_UPDATE", "PORTRAITS_UPDATED", "UNIT_NAME_UPDATE", "PLAYER_ENTERING_WORLD", "CVAR_UPDATE" }
Units.MORE = {
	player = { "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_LEVEL_UP" },
	target = { "PLAYER_TARGET_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
	focus = { "PLAYER_FOCUS_CHANGED", "UNIT_FACTION", "UNIT_LEVEL" },
	tot = { "UNIT_TARGET", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" },
	partypet = { "UNIT_PET" },
	self = { "UNIT_FACTION", "UNIT_LEVEL" },
	pet = { "UNIT_PET", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
	party = { "UNIT_CONNECTION", "PLAYER_ROLES_ASSIGNED", "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE" },
}
end) -- (ns.Module "style")
