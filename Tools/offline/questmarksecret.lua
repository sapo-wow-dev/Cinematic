-- The quest mark's spot by a plate when the game keeps sizes secret (B189, a
-- player on v2.1.74: math on icon:GetWidth() errored until Cinematic stopped):
--   python -I Tools/offline/run.py Tools/offline/questmarksecret.lua [forever|retail]
-- Each cell: every mark look and Size, with the mark's own width secret, gives
-- no error and the same spot as with it plain; the bar's width secret too, no
-- spot (the caller's anchors take over). Both ways past a side icon (spots
-- readable, sizes only). PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
if not (ns.QuestIconSpot and ns.SizeQuestMark) then
	print("FAIL ns.QuestIconSpot and ns.SizeQuestMark are there")
	os.exit(1)
end

local function Bad() error("attempt to perform arithmetic on a secret number value", 2) end
local SECRET = setmetatable({}, { __add = Bad, __sub = Bad, __mul = Bad, __div = Bad, __unm = Bad })
issecretvalue = function(value) return rawequal(value, SECRET) end
-- (Measure wants a number: a secret one says it is.)
local plainType = type
type = function(value) return rawequal(value, SECRET) and "number" or plainType(value) end

local BAR = 100
-- spots: the game says where things are, else sizes only (retail's plates).
local function Bar(width, spots)
	local bar = CreateFrame("Frame")
	bar.GetWidth = function() return width end
	bar.GetCenter = function() if spots then return 500, 300 end error("Can't measure restricted regions") end
	bar.GetEffectiveScale = function() return 1 end
	return bar
end

-- A rare's dragon, 30 wide, its right edge on the bar's left.
local function Side(spots)
	local side = CreateFrame("Frame")
	side.IsVisible = function() return true end
	side.GetAlpha = function() return 1 end
	side.GetWidth = function() return 30 end
	side.GetEffectiveScale = function() return 1 end
	side.GetLeft = function() return spots and 420 or SECRET end
	side.GetRight = function() return spots and 450 or SECRET end
	side.GetPoint = function() return "RIGHT", nil, "LEFT", 0, 0 end
	return side
end

-- secret: the mark's GetWidth is. Sized the way RefreshQuestIcon does.
local function Spot(secret, barWidth, side, spots)
	local icon = CreateFrame("Frame")
	icon:SetSize(20, 20)
	icon.bar = Bar(barWidth, spots)
	icon.texture = icon:CreateTexture()
	icon.GetEffectiveScale = function() return 1 end
	ns.SizeQuestMark(icon.texture, icon)
	local width = ns.QuestMarkSize()
	icon.GetWidth = function() return secret and SECRET or width end
	local unitFrame = CreateFrame("Frame")
	if side then unitFrame.ClassificationFrame = Side(spots) end
	local ok, x = pcall(ns.QuestIconSpot, icon, { UnitFrame = unitFrame }, 1, nil, 1, 0)
	return ok, x, width
end

local spotsSeen = {}
for _, look in ipairs({ "medal", "bang", "icon", "beacon", "diamond" }) do
	for _, size in ipairs({ 0.6, 1, 2 }) do
		ns.db.questMarkLook, ns.db.questMarkSize = look, size
		for _, cell in ipairs({ { "bar alone", false, true }, { "side icon, spots", true, true }, { "side icon, sizes", true, false } }) do
			local what = ("%s %d%%, %s"):format(look, size * 100, cell[1])
			local ok, x, width = Spot(true, BAR, cell[2], cell[3])
			-- (By hand, not off the code: the mark's right edge is 3 left of the bar, or 2 left of the
			-- side icon (its left edge 80 from the bar's middle); by sizes 9 nearer, SIDE_ICON_TRIM.)
			local want = -(BAR / 2 + 3 + width / 2)
			if cell[2] then want = math.min(want, -(80 + 2 + width / 2 - (cell[3] and 0 or 9))) end
			Check(ok and plainType(x) == "number" and math.abs(x - want) < 0.01,
				("%s: width secret, spot %s, want %.1f"):format(what, tostring(x), want))
			local okPlain, plain = Spot(false, BAR, cell[2], cell[3])
			Check(okPlain and plain == x, what .. ": the same spot as with a plain width")
			spotsSeen[tostring(width)] = true
		end
	end
end
local widths = 0
for _ in pairs(spotsSeen) do widths = widths + 1 end
Check(widths > 3, ("the looks and sizes gave %d widths (the settings reached the mark)"):format(widths))

local ok, x = Spot(true, SECRET, true, false)
Check(ok and x == nil, "the bar's width secret too: no error, no spot, " .. tostring(x))

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
-- luacheck: pop
