-- A unit frame's sample and your cast bar's (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/castframe.lua <forever|retail> < /dev/null
-- The frames as the Unit Frames page's stage draws them, on the style lab's real-layout stand-in
-- (Tools/style-lab/frames.lua): their texts, auras, dragon and colors as the game's; your cast bar locked to
-- your frame in Edit Mode.
-- Says PASS or FAIL per check; exits 1 on any FAIL.
local F = dofile("Tools/style-lab/frames.lua")
local client = ... or "forever"

-- luacheck: push ignore 111 112 113 121 122 212
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w)
	F.Install(w)
	rawset(_G, "CreateFontFamily", false)
end)
-- luacheck: pop

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print(("%s %s: %s%s"):format(ok and "PASS" or "FAIL", client, name, detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- (The game's player frame, as both clients have it: its frames are copyable.)
local player = CreateFrame("Frame", "PlayerFrame", UIParent)
player.PlayerFrameContainer = CreateFrame("Frame", nil, player)
if ns.MakeLazyPages then ns.MakeLazyPages("castframe test") end
local db = ns.GetDB()

-- (The Cast Bars page's preview, a frame under each bar, went 2026-12-26: Style/UnitPage.lua draws the bars alone,
-- checked in unitpage.lua. What a drawn frame shows is checked here on the target's sample.)
local sample = ns.MakeUnitFrameSample(UIParent, "TARGET", "TARGET")
sample:Show()
local preview = { plates = { { unitFrame = sample } }, Refresh = function() sample:Refresh() end }

-- The health and power texts, as the game's Status Text setting shows them:
-- off, none; Both, percent left and value right; Numeric, value of most.
do
	local cvars = { statusText = "0", statusTextDisplay = "BOTH" }
	local realGet, realC = GetCVar, C_CVar
	rawset(_G, "GetCVar", function(name) return cvars[name] or realGet(name) end)
	rawset(_G, "C_CVar", setmetatable({ GetCVar = function(name) return cvars[name] or realGet(name) end }, { __index = realC }))
	db.ufStyle, db.ufShape = false, "game"
	local frame = preview.plates[1].unitFrame
	local function Texts()
		local list = {}
		for side, text in pairs(frame.unit.healthTexts or {}) do
			if text:IsShown() then list[#list + 1] = side .. "=" .. tostring(text:GetText()) end
		end
		table.sort(list)
		return table.concat(list, " ")
	end
	preview:Refresh()
	Check("Status Text off: no bar texts", Texts() == "", Texts())
	cvars.statusText = "1"
	preview:Refresh()
	Check("Status Text Both: percent left, value right", Texts() == "LEFT=62% RIGHT=343 K", Texts())
	cvars.statusTextDisplay = "NUMERIC"
	preview:Refresh()
	Check("Status Text Numeric: value of most", Texts() == "CENTER=343 K / 554 K", Texts())
	rawset(_G, "GetCVar", realGet)
	rawset(_G, "C_CVar", realC)
end

-- The frames' parts as the game's own code draws them (Forever's export,
-- 2026-11-23; rules forever.targetframe.*, all.statustext.format).
do
	db.ufStyle, db.ufShape = false, "game"
	preview:Refresh()
	local target = preview.plates[1].unitFrame.unit
	local recipe = ns.UNIT_FRAME_RECIPES.TARGET
	Check("target recipe: power bar 134 wide, masked", recipe.power.w == 134 and recipe.powerMask
		and recipe.powerMask.atlas == "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Mana-Mask", recipe.power.w)
	Check("pet recipe: mana bar 77 wide, the target of target's 78", ns.UNIT_FRAME_RECIPES.PET.power.w == 77
		and ns.UNIT_FRAME_RECIPES.TOT.power.w == 78)
	local auras = target.auras or {}
	local first, last = auras[1], auras[#auras]
	Check("hostile target: debuffs first", first and first.border:IsShown())
	Check("hostile target: buffs on a line of their own", last and not last.border:IsShown() and last.newLine ~= nil
		or (auras[3] and auras[3].newLine == true), tostring(auras[3] and auras[3].newLine))
	local cropped = false
	for _, aura in ipairs(auras) do
		local l, _, t = aura.icon:GetTexCoord()
		if l and l > 0 or t and t > 0 then cropped = true end
	end
	Check("aura icons whole, not cropped", not cropped)
	local counts = {}
	for _, aura in ipairs(auras) do counts[#counts + 1] = aura.count:GetText() or "" end
	Check("a stack count only over 1", table.concat(counts, ",") == ",,3," or table.concat(counts, ","):find("3") ~= nil,
		table.concat(counts, ","))
	local r, g, b
	if target.copy then r, g, b = target.copy.reaction:GetVertexColor() end
	Check("hostile target's name strip red (selection color)", r == 1 and g == 0 and b == 0,
		("%s,%s,%s"):format(tostring(r), tostring(g), tostring(b)))
	if not ns.isRetail then
		Check("Forever boss: the winged dragon", target.dragon and target.dragon:IsShown()
			and target.dragon:GetAtlas() == "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged",
			target.dragon and target.dragon:GetAtlas())
	end
	-- A friendly player's level in gold, not its difficulty color.
	local focus = ns.MakeUnitFrameSample(UIParent, "FOCUS", "FOCUS")
	focus:Show()
	focus:Refresh()
	local fr, fg, fb = focus.unit.badge.text:GetTextColor()
	Check("friendly focus's level gold", math.abs(fr - 1) < 0.01 and math.abs(fg - 0.82) < 0.01 and fb < 0.01,
		("%s,%s,%s"):format(tostring(fr), tostring(fg), tostring(fb)))
	-- Status text Both: the percent rounded up, and on mana and health only.
	local cvars = { statusText = "1", statusTextDisplay = "BOTH" }
	local realGet, realC = GetCVar, C_CVar
	rawset(_G, "GetCVar", function(name) return cvars[name] or realGet(name) end)
	rawset(_G, "C_CVar", setmetatable({ GetCVar = function(name) return cvars[name] or realGet(name) end }, { __index = realC }))
	local pet = ns.MakeUnitFrameSample(UIParent, "PET", "PET")
	pet:Show()
	pet:Refresh()
	local petTexts = pet.unit.powerTexts
	Check("pet's energy: no percent on the left", petTexts and not petTexts.LEFT:IsShown() and petTexts.RIGHT:IsShown())
	local petHealth = pet.unit.healthTexts
	Check("pet's health texts shown", petHealth and petHealth.LEFT:IsShown() and petHealth.LEFT:GetText() == "100%",
		petHealth and petHealth.LEFT:GetText())
	local you = ns.MakeUnitFrameSample(UIParent, "PLAYER", "PLAYER")
	you:Show()
	you:Refresh()
	-- (0.86 of its health: 86%; 0.4 of its mana: 40%.)
	Check("your health texts shown", you.unit.healthTexts and you.unit.healthTexts.LEFT:GetText() == "86%",
		you.unit.healthTexts and you.unit.healthTexts.LEFT:GetText())
	rawset(_G, "GetCVar", realGet)
	rawset(_G, "C_CVar", realC)
end

-- Yours locked to your player frame in Edit Mode: the game's unit frame look (150x10), and back when unlocked
-- (rule all.castbar.player-look-attached).
do
	local real = rawget(_G, "PlayerCastingBarFrame")
	db.ufStyle, db.ufShape = false, "game"
	rawset(_G, "PlayerCastingBarFrame", { attachedToPlayerFrame = true })
	local bar = ns.MakeCastLookSample(UIParent, "player", 1, "PLAYER")
	Check("locked to your frame: 150x10", bar.attached and math.abs(bar:GetWidth() - 150) < 0.01
		and math.abs(bar:GetHeight() - 10) < 0.01, bar:GetWidth() .. "x" .. bar:GetHeight())
	rawset(_G, "PlayerCastingBarFrame", real)
	bar = ns.MakeCastLookSample(UIParent, "player", 1, "PLAYER") -- (the page makes one for each: UnitPage.lua's variant)
	Check("unlocked again: its own size", not bar.attached and math.abs(bar:GetWidth() - 150) > 1, bar:GetWidth())
end

if fails > 0 then
	print(("%d FAIL"):format(fails))
	os.exit(1)
end
print("all PASS")
