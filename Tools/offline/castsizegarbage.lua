-- A nameplate cast bar sized by the page (Style/PlateCastStyle.lua), its
-- garbage, offline (Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/castsizegarbage.lua [forever|retail] < /dev/null
-- /perf 2026-12-04 (fights, one plate): "Plate cast bar style" made ~6 KB a
-- call and its SetStatusBarTexture hook another ~6, ~9 KB a second in all.
-- Nearly all of it was WidenEffects, walking the bar's pieces with new
-- tables each pass (and still at 100% once anything had been widened), and
-- the game's own fill change restyled the whole bar right before our OnEvent
-- hook did it again. Two bars, one the old way (ns.perfOld.castWiden and
-- castRefill), one the new, through the same steps (sized 1.2 x 1.5, back to
-- 100%, 1.3 wide, a piece the game adds mid-way, the game's fill set by
-- itself): every piece's size and anchors and the bar's fill the same after
-- each step, and far less garbage.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(stub)
	issecretvalue = function() return false end
	-- (Hooks on a frame's method run, after it, as the game's do: the
	-- stand-in's never run. Our SetStatusBarTexture hook is under test.)
	local Plain = hooksecurefunc
	hooksecurefunc = function(target, name, post)
		if type(target) ~= "table" or type(name) ~= "string" or type(post) ~= "function" then
			return Plain(target, name, post)
		end
		local orig = target[name]
		rawset(target, name, function(...)
			orig(...)
			post(...)
		end)
	end
	local M = stub.Methods
	M.SetStatusBarTexture = function(self, texture) rawset(self, "_fillTexture", texture) end
	M.GetStatusBarTexture = M.GetStatusBarTexture or function(self)
		if not rawget(self, "_fill") then rawset(self, "_fill", stub.NewObject("Texture", nil, self)) end
		return rawget(self, "_fill")
	end
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local db = ns.db
db.styleGeneral, db.plateCastStyle, db.plateCastFill = true, true, "flat"
-- (Nameplates' own switch, the plate looks' feature since 813c496b: off on a fresh
-- install till a profile's picked.)
db.handlePlates = true
local switch = "plateCastStyle"
while switch do
	db[switch] = true
	switch = ns.PageSwitchOf and ns.PageSwitchOf(switch)
end
local function Size(width, height)
	db.plateCastWidth, db.plateCastHeight = width, height
	ns.BumpSettings()
end
Size(1.2, 1.5)

local PARTS = { "Icon", "Spark", "Background", "Border", "BorderShield", "Flash", "TextBorder",
	"ImportantCastIndicator", "CastTargetIndicator", "Shine", "Glow1", "Glow2" }
local function NewBar(unit)
	local plate = CreateFrame("Frame", nil, UIParent)
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	local holder = CreateFrame("Frame", nil, plate.UnitFrame)
	local bar = CreateFrame("StatusBar", nil, holder)
	plate.UnitFrame.castBar = bar
	bar:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
	bar:SetSize(200, 8)
	for i, key in ipairs(PARTS) do
		local t = bar:CreateTexture(nil, "ARTWORK")
		-- (Wide ones (the glows, the flash) and small ones (icon, spark).)
		t:SetSize(i > 5 and 180 or 10, 10)
		t:SetPoint("LEFT", bar, "LEFT", 0, 0)
		bar[key] = t
	end
	bar.Text = bar:CreateFontString(nil, "OVERLAY")
	bar.Text:SetPoint("CENTER")
	bar.unit, bar.barType, bar.notInterruptible = unit, "standard", false
	ns.StylePlateCast(plate)
	return bar
end

local OLD = { castWiden = true, castRefill = true }
local oldBar, newBar = NewBar("nameplate1"), NewBar("nameplate2")
local function Event(bar, old)
	ns.perfOld = old and OLD or nil
	bar._scripts.OnEvent(bar, "UNIT_SPELLCAST_START", bar.unit)
	ns.perfOld = nil
end

-- (Every piece's size and anchors, and the fill: the same on both bars.)
local function Shape(bar)
	local out = { tostring(rawget(bar, "_fillTexture")), ("%.2fx%.2f"):format(bar:GetWidth(), bar:GetHeight()) }
	for _, region in ipairs({ bar:GetRegions() }) do
		local line = ("%s %.2fx%.2f"):format(region._kind or "?", region:GetWidth() or 0, region:GetHeight() or 0)
		for i = 1, region:GetNumPoints() do
			local point, _, relativePoint, x, y = region:GetPoint(i)
			line = line .. (" %s>%s %.2f,%.2f"):format(point, relativePoint, x or 0, y or 0)
		end
		out[#out + 1] = line
	end
	return table.concat(out, "; ")
end
local function Same(step)
	local a, b = Shape(oldBar), Shape(newBar)
	Check("the same after: " .. step, a == b, a ~= b and ("old " .. a .. " | new " .. b) or nil)
end

local function KB(bar, old, fn, n)
	n = n or 100
	for _ = 1, 3 do fn(bar, old) end
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, n do fn(bar, old) end
	local kb = (collectgarbage("count") - before) / n
	collectgarbage("restart")
	return kb
end

-- Sized: a cast's event.
Event(oldBar, true)
Event(newBar)
Same("sized 1.2 x 1.5")
local oldKB, newKB = KB(oldBar, true, Event), KB(newBar, false, Event)
Check("sized: a cast event's restyle makes far less garbage", newKB < 1 and newKB < oldKB * 0.25,
	("%.2f KB, old %.2f"):format(newKB, oldKB))
Same("sized, 100 more events")

-- A piece the game adds mid-way (a wide one): widened on both.
for _, bar in ipairs({ oldBar, newBar }) do
	local t = bar:CreateTexture(nil, "OVERLAY")
	t:SetSize(190, 6)
	t:SetPoint("CENTER", bar, "CENTER", 0, 0)
	bar.LateGlow = t
end
Event(oldBar, true)
Event(newBar)
Same("a piece added mid-way")

-- Back to 100%: everything put back, then nothing walked.
Size(1, 1)
Event(oldBar, true)
Event(newBar)
Same("back to 100%")
oldKB, newKB = KB(oldBar, true, Event), KB(newBar, false, Event)
Check("at 100% after being sized: next to no garbage", newKB < 0.5 and newKB < oldKB * 0.25,
	("%.2f KB, old %.2f"):format(newKB, oldKB))
Same("100%, 100 more events")

-- Wider again: widened afresh from the pieces as they are now.
Size(1.3, 1)
Event(oldBar, true)
Event(newBar)
Same("1.3 wide")

-- The game's own fill set (as its UpdateBarFillTexture does): ours back on.
-- (The game's fill, then the hook: our fill back; the old way restyled all.)
local borders = 0
local StyleBorder = ns.StyleBorder
ns.StyleBorder = function(...) borders = borders + 1 return StyleBorder(...) end
local function GameFill(bar, old)
	ns.perfOld = old and OLD or nil
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	ns.perfOld = nil
end
borders = 0
GameFill(oldBar, true)
local oldRestyles = borders
borders = 0
GameFill(newBar)
local newRestyles = borders
Same("the game's fill set")
Check("the game's fill set: ours back on", rawget(newBar, "_fillTexture") ~= "Interface\\TargetingFrame\\UI-StatusBar",
	tostring(rawget(newBar, "_fillTexture")))
Check("the game's fill set: not restyled whole (the old way was)", newRestyles == 0 and oldRestyles >= 1,
	("%d, old %d"):format(newRestyles, oldRestyles))
oldKB, newKB = KB(oldBar, true, GameFill), KB(newBar, false, GameFill)
Check("the game's fill set: far less garbage", newKB < 0.5 and newKB < oldKB * 0.25, ("%.2f KB, old %.2f"):format(newKB, oldKB))
ns.StyleBorder = StyleBorder

-- The game's fill turned on (the page's fill set to the game's): restyled whole, on both.
db.plateCastFill = "game"
ns.BumpSettings()
Event(oldBar, true)
Event(newBar)
GameFill(oldBar, true)
GameFill(newBar)
Same("the game's fill picked")
db.plateCastFill = "flat"
ns.BumpSettings()
Event(oldBar, true)
Event(newBar)
Same("ours picked again")

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
