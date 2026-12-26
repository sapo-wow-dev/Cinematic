-- The mark over a faded plate (Nameplate Style's arrow) when the game keeps
-- the mark's height secret: math on arrow.over:GetHeight() errored each frame,
-- which stops Cinematic (found with B189's quest mark, 2026-12-26):
--   python -I Tools/offline/run.py Tools/offline/markheightsecret.lua [forever|retail]
-- Every mark drawn over a plate, at two sizes, styled and moved as in play:
-- no error, and the same spot as with its height plain. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Bad() error("attempt to perform arithmetic on a secret number value", 2) end
local SECRET = setmetatable({}, { __add = Bad, __sub = Bad, __mul = Bad, __div = Bad, __unm = Bad })
issecretvalue = function(value) return rawequal(value, SECRET) end

-- The mark on a plate faded right out: its spot, up from the plate's top.
local function Spot(style, size, secret)
	ns.db.targetArrowStyle, ns.db.targetArrowSize = style, size
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.GetEffectiveAlpha = function() return 0 end
	local arrow = ns.MakeTargetArrow(plate, CreateFrame("Frame", nil, plate.UnitFrame))
	arrow.GetHeight = function() return 10 end
	arrow.plate = plate
	local high
	local SetSize = arrow.over.SetSize
	arrow.over.SetSize = function(self, w, h) high = h return SetSize(self, w, h) end
	arrow.over.GetHeight = function() return secret and SECRET or high or 0 end
	local y
	arrow.over.SetPoint = function(_, _, _, _, _, up) y = up end
	local ok, err = pcall(ns.StyleTargetArrow, arrow, "target")
	return ok, ok and y or err, high, arrow.bareRaise
end

local over = 0
for _, style in ipairs({ "arrow", "diamond", "chevron", "brackets", "carets", "glow", "corners", "underline" }) do
	for _, size in ipairs({ 1, 2 }) do
		local okPlain, plain, high, raise = Spot(style, size, false)
		local ok, y = Spot(style, size, true)
		local what = ("%s, size %d"):format(style, size)
		Check(ok and okPlain and y == plain, ("%s: height secret, spot %s, plain %s"):format(what, tostring(y), tostring(plain)))
		if high then
			over = over + 1
			-- (By hand: its middle on the bar's (10 tall): half the bar and half the mark down.)
			local want = -5 - high / 2 + raise
			Check(plain == want, ("%s: %d tall, on the bar's middle, want %s"):format(what, high, tostring(want)))
		end
	end
end
Check(over >= 4, ("%d of them have a mark over the plate"):format(over))

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
-- luacheck: pop
