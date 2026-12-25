-- The color palette's box (Style/ColorPalette.lua) on real layout, both ways it
-- opens: the pop-up (ns.OpenColorPicker) and the Style rows' Palette (MakeBox).
--   python -I Tools/offline/run.py Tools/offline/colorpalette.lua [client] [dump file]
-- Every color there and clickable, no dot over another or past the box, the
-- rings on the color now, names and codes, the recent row, +, greying, closing,
-- a refresh that makes no frames, and the flat box with Style left out. The
-- dump file gets what the pop-up drew, a Lua line each.
-- luacheck: ignore 111 112 113 121 122
local client, dumpPath = ...
client = client ~= "" and client or "forever"
local F = dofile("Tools/style-lab/frames.lua")
local made = 0
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function(w) F.Install(w) end)
local create = CreateFrame
CreateFrame = function(...)
	made = made + 1
	return create(...)
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local P = ns.ColorPalette
local function Fire(frame, what, ...)
	local fn = frame:GetScript(what)
	return fn and fn(frame, ...)
end
local function Texts(box)
	local out = {}
	for _, item in ipairs((F.Dump(box))) do
		if item.k == "text" then out[#out + 1] = item.text end
	end
	return table.concat(out, " | ")
end
local function Dots(box)
	local out = {}
	for _, family in ipairs(P.families) do
		for _, color in ipairs(family.shades) do out[#out + 1] = box.cells[color] end
	end
	return out
end

ns.GetDB().colorRecent = nil
local got
GetCursorPosition = function() return 500, 500 end
ns.OpenColorPicker(1, 1, 1, function(r, g, b) got = { r, g, b } end)
local pop = CinematicColorPalette
local box = pop.box
local dots = Dots(box)
Check("the pop-up opened", P.IsOpen())
Check("55 dots, a color each", #dots == 55, #dots)
Check("the box is 340 wide, as is the pop-up", box:GetWidth() == 340 and pop:GetWidth() == 340, box:GetWidth())
Check("the pop-up is as tall as the box", pop:GetHeight() == box:GetHeight(), box:GetHeight())

local all = { box.plus }
for _, dot in ipairs(dots) do all[#all + 1] = dot end
for _, dot in ipairs(box.recent) do all[#all + 1] = dot end
local over, out = 0, 0
for i, a in ipairs(all) do
	if a:GetLeft() < box:GetLeft() + 15 or a:GetRight() > box:GetRight() - 15 or a:GetTop() > box:GetTop() - 40
		or a:GetBottom() < box:GetBottom() + 10 then out = out + 1 end
	for j = i + 1, #all do
		local b = all[j]
		if a:GetLeft() < b:GetRight() - 0.01 and b:GetLeft() < a:GetRight() - 0.01
			and a:GetBottom() < b:GetTop() - 0.01 and b:GetBottom() < a:GetTop() - 0.01 then over = over + 1 end
	end
end
Check("no dot over another", over == 0, over)
Check("every dot inside the box", out == 0, out)

local white, red = box.cells[P.byName.Elune], box.cells[P.byName.Phoenix]
Check("white ringed", box.shadeRing.dot == white and box.shadeRing.gold:IsShown())
Check("its name and code up top", Texts(box):find("Elune", 1, true) and Texts(box):find("#FFFFFF", 1, true), Texts(box))
Check("no other words but +", select(2, Texts(box):gsub("|", "")) == 2, Texts(box))
Check("no recent colors yet, + there", not box.recent[1]:IsShown() and box.plus:IsShown())

Fire(red, "OnEnter")
Check("pointed at: its name, wider", Texts(box):find("Phoenix", 1, true) and red.swatch:GetWidth() == 24, Texts(box))
local before = made
Fire(red, "OnClick")
Check("a click gives its color", got and P.Near(P.byName.Phoenix, got[1], got[2], got[3]))
Check("the ring moved, its dot back to size", box.shadeRing.dot == red and red.swatch:GetWidth() == 20
	and not white.ringed)
Check("first in the recent row, ringed there too", box.recent[1]:IsShown() and box.recentRing.dot == box.recent[1])
Fire(red, "OnLeave")
Check("let go: the color now stays named", Texts(box):find("Phoenix", 1, true))
for _, dot in ipairs(dots) do Fire(dot, "OnClick") end
Check("55 clicks: 8 recent colors", box.recent[8]:IsShown() and #P.Recent() == 8, #P.Recent())
Check("no frames made by picking", made == before, made - before)

-- The dark ones stand off the box: a rim on each family's last, and on a dark color of your own.
local rims = 0
for _, family in ipairs(P.families) do
	if box.cells[family.shades[5]].rim:IsShown() and not box.cells[family.shades[1]].rim:IsShown() then rims = rims + 1 end
end
Check("a rim on every darkest shade, none on the lightest", rims == 11, rims)

-- A color of your own: no ring, its code in its name only.
P.Remember(0.05, 0.05, 0.05)
ns.OpenColorPicker(0.05, 0.05, 0.05, function() end)
Check("one of your own: no shade ringed", not box.shadeRing.gold:IsShown() and box.shadeRing.dot == nil)
Check("ringed in the recent row, with a rim", box.recentRing.dot == box.recent[1] and box.recent[1].rim:IsShown())
Check("its code once", select(2, Texts(box):gsub("#0D0D0D", "")) == 1, Texts(box))

-- + : closed, and the game's wheel.
local wheel
ns.ColorPalette.Pop(1, 0, 0, function(r) got = r end, function(r, _, _, done) wheel = r done(0.5, 0.5, 0.4) end)
Fire(box.plus, "OnClick")
Check("+ closes it and opens the wheel", wheel == 1 and got == 0.5 and not P.IsOpen())

-- Closing: Esc, and a click off it.
InCombatLockdown = function() return false end
ns.OpenColorPicker(1, 1, 1, function() end)
Fire(pop, "OnKeyDown", "ESCAPE")
Check("Esc closes it", not P.IsOpen())
ns.OpenColorPicker(1, 1, 1, function() end)
pop.IsMouseOver = function() return true end
Fire(pop, "OnEvent", "GLOBAL_MOUSE_DOWN")
Check("a click on it leaves it open", P.IsOpen())
pop.IsMouseOver = function() return false end
Fire(pop, "OnEvent", "GLOBAL_MOUSE_DOWN")
Check("a click off it closes it", not P.IsOpen())

if dumpPath then
	ns.GetDB().colorRecent = { { P.byName.Elwynn[1], P.byName.Elwynn[2], P.byName.Elwynn[3] } }
	ns.OpenColorPicker(1, 1, 1, function() end)
	local file = assert(io.open(dumpPath, "w"))
	local items, w, h = F.Dump(box)
	file:write(("box\t%s\t%s\n"):format(w, h))
	for _, it in ipairs(items) do
		local c = it.color or it.vc or { 1, 1, 1, 1 }
		local uv = it.coord or {}
		file:write(table.concat({ it.k, it.x, it.y, it.w, it.h, c[1], c[2], c[3], (c[4] or 1) * it.a,
			it.text or it.file or "", it.size or 0, it.justH or "", table.concat(uv, ",") }, "\t"), "\n")
	end
	file:close()
end

-- Style left out: no round art, a flat box, the same dots.
local round = ns.RoundBox
ns.RoundBox = nil
local flat = P.MakeBox(UIParent, function() return 1, 1, 1 end, function() end, function() end)
flat:SetPoint("CENTER")
flat:Refresh()
Check("Style left out: the box still builds", #Dots(flat) == 55 and flat:GetHeight() == box:GetHeight())
ns.RoundBox = round

-- The Style rows grey these together.
Check("buttons to grey: 55 + 8 + the +", #flat.buttons == 64, #flat.buttons)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
