-- Your cast bar's Quick rows test (dev tool, offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/castquick.lua <forever|retail> < /dev/null
-- The Your Cast Bar tab's Quick rows (PlateCastStyle.lua's PlayerQuick, 2026-12-09): where the
-- spell's name is (the game's spot, in the bar, above it, hidden), lined up at the bar's center or
-- left, and the seconds left, over whatever look the bar has (the game's too), on the page's
-- preview sample and on your real bar (a stand-in as PlayerCastingBarFrame). The moved name is our
-- copy, the game's faded and never moved (castlook.lua); the box under the bar goes with it.
-- Every row the game's: nothing done, your bar not even hooked (inert).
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

local db = ns.GetDB()
-- (Your Cast Bar's page on, and every switch it's under.)
local switch = "playerCastStyle"
while switch do
	db[switch] = true
	switch = ns.PageSwitchOf(switch)
end
local function Points(region)
	local list = {}
	for i = 1, region:GetNumPoints() do
		local point, relative, relativePoint, x, y = region:GetPoint(i)
		list[#list + 1] = ("%s>%s.%s %s,%s"):format(tostring(point), relative == nil and "nil"
			or (relative.GetParent and "frame" or tostring(relative)), tostring(relativePoint), tostring(x), tostring(y))
	end
	return table.concat(list, " ")
end
local function CopyShown(bar)
	local copy = bar.cinematicAsText
	return copy ~= nil and copy:IsShown()
end
-- (Our timer: a font string of ours on the bar at its right end, not the name or its copy.)
local function TimerShown(bar)
	for _, region in ipairs({ bar:GetRegions() }) do
		if region.GetJustifyH and region ~= bar.Text and region ~= bar.cinematicAsText and region:IsShown()
			and region:GetJustifyH() == "RIGHT" then
			return true
		end
	end
	return false
end
local function Quick(name, align, timer)
	db.playerCastName, db.playerCastNameAlign, db.playerCastTimer = name, align or "center", timer or false
	ns.settingsStamp = (ns.settingsStamp or 0) + 1
end

Check("defaults: every row the game's", ns.DEFAULTS.playerCastName == "game"
	and ns.DEFAULTS.playerCastNameAlign == "center" and ns.DEFAULTS.playerCastTimer == false)
Check("defaults: Quick off", ns.CastPlayerQuickOn(db) == false)

-- The preview's sample, your look the game's (These bars: The game's).
db.plateCastOn_PLAYER, db.plateCastGameAs_PLAYER, db.plateCastFrame_PLAYER = false, false, false
Quick("game")
local bar = ns.MakeCastLookSample(UIParent, "player", 1, "PLAYER")
bar:Refresh()
local gameText = Points(bar.Text)
local box = bar.TextBorder
-- (The drawn stand-in's may not be a region with an alpha: checked only where it is.)
if not (type(box) == "table" and box.GetAlpha and type(box:GetAlpha()) == "number") then
	print("NOTE " .. client .. ": the stand-in bar has no text box with an alpha; the box checks skipped")
	box = nil
end
Check("game's spot: no copy, the game's name shown", not CopyShown(bar) and bar.Text:GetAlpha() > 0.5)

Quick("inbar")
Check("in bar: Quick on", ns.CastPlayerQuickOn(db) == true)
bar:Refresh()
local copy = bar.cinematicAsText
Check("in bar: our name shown, the game's faded", CopyShown(bar) and bar.Text:GetAlpha() < 0.01,
	tostring(CopyShown(bar)) .. " " .. bar.Text:GetAlpha())
Check("in bar: says the spell", copy and copy:GetText() == bar.Text:GetText(), copy and copy:GetText())
-- (By one point, as wide as its words: a justify change on a box across the bar didn't redraw on
-- Forever, run q3755, rule forever.fontstring.justify-change-not-redrawn.)
Check("in bar: on the bar's middle, one point", copy and Points(copy) == "CENTER>frame.CENTER 0,0", copy and Points(copy))
Check("in bar: centered", copy and copy:GetJustifyH() == "CENTER", copy and copy:GetJustifyH())
Check("in bar: the game's name not moved", Points(bar.Text) == gameText, Points(bar.Text))
if box then Check("in bar: the box under the bar gone", box:GetAlpha() < 0.01, box:GetAlpha()) end
-- (Forever: a font string's alpha is its color's alpha (rule forever.fontstring.alpha-is-color-alpha):
-- the faded game name reads color alpha 0. Copied whole, ours was never drawn, runs q20e8 / qc1cc.)
bar.Text:SetTextColor(1, 1, 1, 0)
bar:Refresh()
local _, _, _, colorA = copy:GetTextColor()
Check("in bar, the game's name faded in its color too: ours still drawn (alpha and color alpha 1)",
	copy:GetAlpha() > 0.99 and (colorA == nil or colorA > 0.99), ("alpha %s, color alpha %s"):format(copy:GetAlpha(), tostring(colorA)))
bar.Text:SetTextColor(1, 1, 1, 1)
bar.Text:SetText("Frostbolt")
Check("in bar: follows the game's words", copy and copy:GetText() == "Frostbolt", copy and copy:GetText())

Quick("inbar", "left")
bar:Refresh()
Check("in bar, left: hung on the bar's left end, one point", Points(copy) == "LEFT>frame.LEFT 4,0"
	and copy:GetJustifyH() == "LEFT", Points(copy) .. " " .. copy:GetJustifyH())

Quick("inbar", "center", true)
bar:Refresh()
Check("in bar + seconds left: the timer shown", TimerShown(bar))
Check("in bar + seconds left: the middle moved off the timer", Points(copy) == "CENTER>frame.CENTER -13,0", Points(copy))

-- (A name wider than the room: cut to it, the bar's width less both ends and the timer.)
bar.Text:SetText(("Long spell name "):rep(8))
bar:Refresh()
local room = bar:GetWidth() - 8 - 26
Check("in bar, a long name: no wider than the room", math.abs(copy:GetWidth() - room) < 0.5,
	("width %s, room %s"):format(copy:GetWidth(), room))
bar.Text:SetText("Frostbolt")
bar:Refresh()
Check("in bar, a short name again: as wide as its words", copy:GetWidth() < room, copy:GetWidth())

Quick("above")
bar:Refresh()
Check("above: over the bar's middle, one point", Points(copy) == "BOTTOM>frame.TOP 0,3", Points(copy))
Check("above: shown, the game's faded", CopyShown(bar) and bar.Text:GetAlpha() < 0.01)
Check("above: no timer", not TimerShown(bar))

Quick("hidden")
bar:Refresh()
Check("hidden: neither name shown", not CopyShown(bar) and bar.Text:GetAlpha() < 0.01)

Quick("game")
bar:Refresh()
Check("back: our name hidden, the game's shown", not CopyShown(bar) and bar.Text:GetAlpha() > 0.5)
Check("back: the game's name where it was", Points(bar.Text) == gameText, Points(bar.Text))
if box then Check("back: the box back", box:GetAlpha() > 0.5, box:GetAlpha()) end

-- The page off: every row its game's, whatever they say.
Quick("inbar", "center", true)
db.playerCastStyle = false
Check("page off: Quick off", ns.CastPlayerQuickOn(db) == false)
bar:Refresh()
Check("page off: the game's name", not CopyShown(bar) and bar.Text:GetAlpha() > 0.5 and not TimerShown(bar))
db.playerCastStyle = true

-- With the nameplates' game look on your bar (These bars' other look): ours placed over its placing.
db.plateCastOn_PLAYER, db.plateCastGameAs_PLAYER = true, true
Quick("inbar")
bar:Refresh()
Check("plates' look + in bar: across the bar, centered",
	Points(copy) == "CENTER>frame.CENTER 0,0" and copy:GetJustifyH() == "CENTER", Points(copy))
Quick("game")
bar:Refresh()
Check("plates' look, back: its own placing (left)", CopyShown(bar) and copy:GetJustifyH() == "LEFT", copy:GetJustifyH())
db.plateCastOn_PLAYER, db.plateCastGameAs_PLAYER = false, false
bar:Refresh()

-- The Quick themes (the user 2026-12-09: a Cinematic theme that puts the spell name in the bar, as
-- Nameplate Quick's): picked, edited, picked again, The game's back.
Quick("game")
db.playerCastQuickTheme = "game"
local function Theme() local key, edited = ns.CastQuickThemeNow() return tostring(key) .. (edited and " (edited)" or "") end
Check("themes: The game's and Cinematic", #ns.CAST_QUICK_THEMES == 2 and ns.CAST_QUICK_THEMES[1].key == "game"
	and ns.CAST_QUICK_THEMES[2].key == "cinematic")
Check("themes: at the start, The game's", Theme() == "game", Theme())
ns.CastQuickPickTheme("cinematic")
Check("Cinematic: the spell name in the bar, centered, no timer", db.playerCastName == "inbar"
	and db.playerCastNameAlign == "center" and db.playerCastTimer == false, ("%s %s %s"):format(tostring(db.playerCastName),
	tostring(db.playerCastNameAlign), tostring(db.playerCastTimer)))
Check("Cinematic: shown as picked", Theme() == "cinematic", Theme())
bar:Refresh()
Check("Cinematic: our name in the bar", CopyShown(bar) and Points(copy) == "CENTER>frame.CENTER 0,0", Points(copy))
db.playerCastNameAlign = "left"
Check("Cinematic, a row changed: edited", Theme() == "cinematic (edited)", Theme())
ns.CastQuickPickTheme("cinematic")
Check("Cinematic picked again: your change undone", db.playerCastNameAlign == "center" and Theme() == "cinematic", Theme())
ns.CastQuickPickTheme("game")
Check("The game's: every row its default", db.playerCastName == "game" and db.playerCastNameAlign == "center"
	and db.playerCastTimer == false and Theme() == "game", Theme())
bar:Refresh()
Check("The game's: the game's name back", not CopyShown(bar) and bar.Text:GetAlpha() > 0.5)
-- (Rows set by hand to Cinematic's while The game's was picked: it reads Cinematic, as Nameplate Quick's.)
db.playerCastName = "inbar"
Check("rows as Cinematic's by hand: reads Cinematic", Theme() == "cinematic", Theme())
db.playerCastName, db.playerCastTimer = "above", true
Check("rows as neither: the picked one, edited", Theme() == "game (edited)", Theme())
Quick("game")
db.playerCastQuickTheme = "game"
bar:Refresh()

-- Your real bar (a stand-in as PlayerCastingBarFrame): inert at the game's, moved by a Refresh.
local real = ns.MakeCastLookSample(UIParent, "player", 1, nil)
real.Refresh = nil
rawset(_G, "PlayerCastingBarFrame", real)
Quick("game")
ns.RefreshPlateCastStyle()
Check("real bar, every row the game's: left alone", real.cinematicAsText == nil and real.Text:GetAlpha() > 0.5)
Quick("inbar", "left")
local ok, err = pcall(ns.RefreshPlateCastStyle)
Check("real bar, in bar: no error", ok, err)
Check("real bar, in bar: our name in it, left", CopyShown(real) and real.Text:GetAlpha() < 0.01
	and real.cinematicAsText:GetJustifyH() == "LEFT", tostring(CopyShown(real)))
-- (A cast's event: placed again, still in.)
local onEvent = real:GetScript("OnEvent")
if onEvent then pcall(onEvent, real, "UNIT_SPELLCAST_START", "player") end
Check("real bar, a cast's event: still in the bar", CopyShown(real) and Points(real.cinematicAsText):find("LEFT>frame.LEFT", 1, true) == 1)
Quick("game")
ns.RefreshPlateCastStyle()
Check("real bar, back: the game's name", not CopyShown(real) and real.Text:GetAlpha() > 0.5)
rawset(_G, "PlayerCastingBarFrame", nil)

print(fails == 0 and ("ALL PASS " .. client) or (fails .. " FAIL " .. client))
if fails > 0 then os.exit(1) end
