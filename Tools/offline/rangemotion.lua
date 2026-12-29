-- Range Vision's looks as they move and arrive (2026-12-25: Visions/RangeArrive.lua), the icons and the distance
-- (RangeMarks.lua) and the range you set (RangeYards.lua), offline (Lua 5.1 via run.py):
--   python -I Tools/offline/many.py --clients rangemotion
-- Each look: out of range it stands still in our code (the game's own animations run it); it comes in with a move, then goes,
-- or with Always stays, still, in its In range color; out again it looks exactly as it did; crossing back and forth fast leaves
-- nothing behind; its arrival off: gone as before; no garbage. The icons: red out of range, a cooldown, one a spell; the
-- distance between two items' ranges, kept through an empty answer. A set range asked by items, everywhere.
-- luacheck: push ignore 111 112 113 121 122 143 212
RANGE_ENV_RECORD = true
local YARDS = 40 -- how far the enemy is, for the items
local NEED = {} -- [item id] = its range, filled from RangeYards' own list
IsItemInRange = nil
C_Item = { IsItemInRange = function(id)
	if NEED.none then return nil end
	return NEED[id] and YARDS <= NEED[id] or false
end, RequestLoadItemDataByID = function() end }
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Check, wow, Run = env.ns, env.Check, env.wow, env.Run
if not (C_Item and C_Item.IsItemInRange) then print("FAIL the stand-in dropped C_Item") os.exit(1) end
local Y, RL, db = ns.RangeYards, env.RL, ns.db
Check(Y.Can(), "the game can say a distance")
local lists = {}
for line in io.lines("Visions/RangeYards.lua") do
	if line:find("^local STOPS") then break end
	for yards, ids in line:gmatch("%[(%d+)%] = {([%d, ]+)}") do
		for id in ids:gmatch("%d+") do lists[tonumber(yards)] = lists[tonumber(yards)] or {} lists[tonumber(yards)][tonumber(id)] = true end
	end
end
-- (Two lists, a client each: 1399 is a 30 yd item on retail, a 35 on Forever.)
for yards, ids in pairs(lists) do for id in pairs(ids) do NEED[id] = math.max(NEED[id] or 0, yards) end end
if ns.isRetail then NEED[1399] = 30 end
Check(NEED[1191] == 20 and NEED[4945] == 40, "its items read")
-- (A point set again replaces it, as in the game.)
local setPoint = wow.Methods.SetPoint
wow.Methods.SetPoint = function(self, point, ...)
	for i, line in ipairs(rawget(self, "_points") or {}) do if line:match("^(%u+)>") == point then table.remove(self._points, i) break end end
	return setPoint(self, point, ...)
end
-- The target frame.
local frame = CreateFrame("Frame", "TargetFrame", UIParent)
_G.TargetFrame = frame
frame.TargetFrameContainer = CreateFrame("Frame", nil, frame)
local portrait = frame.TargetFrameContainer:CreateTexture()
frame.TargetFrameContainer.Portrait = portrait
local gray = 0
portrait.SetDesaturation = function(_, v) gray = v end
portrait.GetVertexColor = function() return 1, 1, 1, 1 end
portrait.GetWidth = function() return 58 end
portrait.GetParent = function() return frame.TargetFrameContainer end
C_Texture.GetAtlasInfo = function(atlas)
	return { file = 1000 + #atlas, leftTexCoord = 0.1, rightTexCoord = 0.3, topTexCoord = 0.5, bottomTexCoord = 0.7, width = 40, height = 60 }
end
-- Every texture and text made from here on, in the order made: what's on screen, new pieces too.
local made = {}
for _, method in ipairs({ "CreateTexture", "CreateFontString", "CreateLine" }) do
	local plain = wow.Methods[method]
	if plain then
		wow.Methods[method] = function(self, ...)
			local t = plain(self, ...)
			made[#made + 1] = t
			return t
		end
	end
end
local function Up(t) -- (shown, and no parent clear)
	local f = t
	while f do
		if (rawget(f, "_a") or 1) <= 0.001 then return false end
		f = rawget(f, "_parent")
	end
	return env.Visible(t) and rawget(t, "_tex") ~= "TempPortraitAlphaMask" -- (a mask: nothing on screen itself)
end
local function Shot()
	local lines = {}
	for i, t in ipairs(made) do if Up(t) then lines[#lines + 1] = i .. " " .. env.Describe(t) end end
	lines[#lines + 1] = ("portrait: gray %.2f"):format(gray)
	for _, line in ipairs(env.Snapshot()) do lines[#lines + 1] = line end
	return lines
end
local function Diff(a, b)
	local left, words = {}, {}
	for _, line in ipairs(a) do left[line] = (left[line] or 0) + 1 end
	for _, line in ipairs(b) do if left[line] then left[line] = left[line] > 1 and left[line] - 1 or nil else words[#words + 1] = "+ " .. line end end
	for line in pairs(left) do words[#words + 1] = "- " .. line end
	return words
end
local function Put(out)
	for _, id in ipairs({ 116, 133, 2136 }) do env.Answer(id, not out) end
	YARDS = out and 45 or 8
end
env.EventMode() -- (as both games are)
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
local function Still() return not RL.driver:IsShown() end

-- Each look ------------------------------------------------------------------------------------------------------------
local LIST = { { "You", "trail:dots" }, { "You", "trail:chevrons" }, { "You", "reticle" }, { "You", "ripple" }, { "You", "march" }, { "You", "halo" },
	{ "You", "cone" }, { "Plate", "brackets" }, { "Plate", "arrows" }, { "Plate", "beacon" }, { "Plate", "claws" }, { "Frame", "fade" },
	{ "Frame", "portraitring" }, { "Edge", "vignette" }, { "Edge", "letterbox" } }
for _, each in ipairs(LIST) do
	local type, look = each[1], each[2]
	local name = type .. " " .. look
	env.Only()
	Run(1)
	local none = Shot()
	Put(true)
	env.Target(true)
	db["rangeLook" .. type], db["rangePlaceWhen" .. type] = look, "out"
	ns.RangeLooksRefresh()
	ns.RangeHintRefresh()
	Run(3)
	local out = Shot()
	-- (Claws: one swipe as it gets too far, then nothing. Ripple: rings out, drawn by us as before.)
	local swipe, waves = look == "claws", look == "ripple"
	Check(swipe or #Diff(none, out) > 0, name .. ": something up out of range")
	Check(waves or Still(), name .. ": out of range, none of our code a frame")
	-- In: it moves, then goes.
	Put(false)
	Run(0.3, 0.02)
	local first = Shot()
	Check(swipe or #Diff(out, first) > 0 and not Still(), name .. ": comes in with a move")
	Run(4)
	Check(Still(), name .. ": then rests")
	local gone = Shot()
	-- Out again: exactly as it was.
	Put(true)
	Run(4)
	local again = Diff(out, Shot())
	Check(waves or #again == 0, name .. ": out again, exactly as before" .. (#again > 0 and " (" .. #again .. ": " .. again[1]:sub(1, 160) .. ")" or ""))
	-- Back and forth, faster than any of it plays.
	for i = 1, 24 do Put(i % 2 == 0) Run(0.03 + (i % 7) * 0.06, 0.03) end
	Put(true)
	Run(4)
	again = Diff(out, Shot())
	Check(waves or #again == 0 and Still(), name .. ": crossed 24 times fast, still as before" .. (#again > 0 and " (" .. again[1]:sub(1, 160) .. ")" or ""))
	-- The target gone mid-arrival: nothing left.
	Put(false)
	Run(0.12, 0.02)
	env.Target(false)
	Run(4)
	local left = Diff(gone, Shot())
	Check(#left == 0 and Still(), name .. ": the target dropped as it arrives, nothing left" .. (#left > 0 and " (" .. left[1]:sub(1, 160) .. ")" or ""))
	-- Always: in range it stays up, at rest, in its In range color; the other way back the same.
	db["rangePlaceWhen" .. type] = "always"
	ns.RangeLooksRefresh()
	Put(true)
	env.Target(true)
	Run(3)
	Put(false)
	Run(4)
	local inside = Shot()
	local stays = ns.RangeArrive.STAYS
	local known = ({ reticle = "Reticle", halo = "Halo", brackets = "Brackets", arrows = "Arrows", beacon = "Beacon", portraitring = "FrameRing", cone = "Cone" })[look]
	if known and stays[known] then
		Check(#Diff(gone, inside) > 0, name .. ": Always, up in range")
		Check(#Diff(out, inside) > 0, name .. ": Always, not as it is out of range")
	end
	Check(Still(), name .. ": Always, in range at rest")
	Put(true)
	Run(4)
	Put(false)
	Run(4)
	again = Diff(inside, Shot())
	Check(#again == 0, name .. ": Always, in again exactly the same" .. (#again > 0 and " (" .. again[1]:sub(1, 160) .. ")" or ""))
	-- Off with the page mid-move.
	Put(true)
	Run(0.1, 0.02)
	db.handleRangeHint = false
	ns.RangeHintRefresh()
	ns.RangeLooksRefresh()
	Run(3)
	left = Diff(gone, Shot())
	Check(#left == 0 and Still(), name .. ": the page off, nothing left" .. (#left > 0 and " (" .. left[1]:sub(1, 160) .. ")" or ""))
	db.handleRangeHint = true
	ns.RangeHintRefresh()
	db["rangePlaceWhen" .. type] = "out"
	env.Target(false)
end

-- The arrival's switch off: gone as the look's fade takes it, no arrival kept.
env.Only()
db.rangeLookYou, db.rangeLookTrailArrive = "trail:dots", false
ns.RangeLooksRefresh()
Put(true)
env.Target(true)
Run(3)
Put(false)
Run(0.1, 0.02)
Check(RL.State().arr == nil or next(RL.State().arr) == nil, "Arrive off: no arrival plays")
db.rangeLookTrailArrive = nil

-- Garbage: the frames of an arrival themselves, 0.1 to 0.7 s after coming in (the crossing's own event is the stand-in's).
env.record = false
env.Target(true)
for _, each in ipairs(LIST) do
	env.Only()
	db["rangeLook" .. each[1]] = each[2]
	ns.RangeLooksRefresh()
	local most = 0
	for i = 1, 4 do
		Put(true) Run(2)
		Put(false) Run(0.1, 0.02)
		collectgarbage() collectgarbage()
		collectgarbage("stop")
		local kb = collectgarbage("count")
		Run(0.6, 0.02)
		if i > 2 then most = math.max(most, collectgarbage("count") - kb) end
		collectgarbage("restart")
	end
	Check(most < 1, ("%s: its arrival makes no garbage (%.2f KB in 30 frames)"):format(each[2], most))
end
env.Target(false)
Run(1)
env.record = true

-- The icons and the distance -----------------------------------------------------------------------------------------------
env.Only()
local clocks = {}
C_Spell.GetSpellTexture = function(id) return "tex" .. id end
C_Spell.GetSpellCooldownDuration = function(id) clocks[id] = (clocks[id] or 0) + 1 return { id } end
db.rangeLookPlate, db.rangePlaceWhenPlate, db.rangePlaceSpellPlateMAGE = "spell", "always", 133
db.rangeCopyPlate2, db.rangeLookPlate2, db.rangePlaceWhenPlate2, db.rangePlaceSpellPlate2MAGE = true, "spell", "always", 2136
db.rangeCopyPlate3, db.rangeLookPlate3, db.rangePlaceWhenPlate3, db.rangePlaceSpellPlate3MAGE = true, "yards", "always", 133
for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
ns.RangeHintRefresh()
ns.RangeLooksRefresh()
local before = #made
env.Answer(133, true) env.Answer(116, true) env.Answer(2136, false) YARDS = 27
env.Target(true)
Run(1)
local function Find(tex)
	for i = #made, before + 1, -1 do if rawget(made[i], "_tex") == tex and Up(made[i]) then return made[i] end end
end
local function Words()
	for i = #made, before + 1, -1 do
		local text = rawget(made[i], "_text")
		if text and tostring(text):find("yd", 1, true) and Up(made[i]) then return text end
	end
end
Check(Find("tex133") and Find("tex2136"), "two spells on the nameplate: both icons up")
Check(tostring(rawget(Find("tex133") or {}, "_color")):find("^1.000 1.000 1.000") or rawget(Find("tex133") or {}, "_color") == nil, "Fireball in range: its own colors")
Check(tostring(rawget(Find("tex2136") or {}, "_color")):find("^0.900 0.120"), "Fire Blast too far: red (" .. tostring(rawget(Find("tex2136") or {}, "_color")) .. ")")
Check((clocks[133] or 0) > 0 and (clocks[2136] or 0) > 0, "each asks its own cooldown")
Check(Words() == "25–30 yd", "the distance at 27 yd (" .. tostring(Words()) .. ")")
YARDS = 12
env.Answer(2136, true)
Run(1)
Check(Words() == "10–15 yd", "closer: it follows (" .. tostring(Words()) .. ")")
Check(tostring(rawget(Find("tex2136") or {}, "_color")):find("^1.000 1.000"), "Fire Blast in range: its own colors again")
NEED.none = true
Run(1)
Check(Words() == "10–15 yd", "an empty answer keeps the last one (" .. tostring(Words()) .. ")")
NEED.none = nil
env.Target(false)
Run(1)
Check(not Find("tex133") and not Words(), "no target: all of it gone")
local asks, draws = Y.asks, ns.rangeMarksStats.draws
Run(5)
Check(Y.asks == asks and ns.rangeMarksStats.draws == draws, "and nothing asked or drawn meanwhile")

-- Where they sit (the user, 2026-12-25): each side at the frame and the plate, a spot of your own, Target of Target on --------
do
	local FAMS = { Plate = "rangeLookPlate", Frame = "rangeLookFrame" }
	local START = { Plate = "above", Frame = "right" }
	local EDGE = { right = "LEFT", left = "RIGHT", above = "BOTTOM", below = "TOP", on = "CENTER", free = "CENTER" }
	local tot, sets = false, 0
	local cvar = GetCVarBool
	GetCVarBool = function(name, ...) if name == "showTargetOfTarget" then return tot end return cvar and cvar(name, ...) end
	local plain = wow.Methods.SetPoint
	local at = {}
	wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
		at[self] = { point, on, to, x or 0, y or 0 }
		sets = sets + 1
		return plain(self, point, on, to, x, y, ...)
	end
	env.Only()
	db.rangeCopyPlate2, db.rangeCopyPlate3 = nil, nil
	for family, key in pairs(FAMS) do
		Check(ns.DEFAULTS["rangeSpot" .. family] == START[family] and ns.RangeSpot(family) == START[family], family .. ": starts where it was, " .. START[family])
		db[key], db["rangePlaceWhen" .. family] = "spell", "always"
	end
	db.rangeCopyFrame2, db.rangeLookFrame2, db.rangePlaceWhenFrame2 = true, "yards", "always"
	env.Target(true)
	local function Set(family, side, x, y)
		db["rangeSpot" .. family], db["rangeSpot" .. family .. "X"], db["rangeSpot" .. family .. "Y"] = side, x, y
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		Run(0.3)
	end
	for family in pairs(FAMS) do
		for _, side in ipairs({ "left", "above", "below", "on", "free", "right" }) do
			Set(family, side, 31, -17)
			local box = ns.rangeMarkBoxes[family]
			local spot, icon = at[box] or {}, at[box.icons[1]] or {}
			local name = family .. " " .. side
			Check(spot[1] == EDGE[side], name .. ": hung by its near edge (" .. tostring(spot[1]) .. ")")
			Check(icon[1] == (side == "above" and "BOTTOM" or side == "below" and "TOP" or "CENTER"), name .. ": its icon away from it (" .. tostring(icon[1]) .. ")")
			if side == "free" then Check(spot[4] == 31 and spot[5] == -17, name .. ": where you put it (" .. spot[4] .. ", " .. spot[5] .. ")") end
			if side == "left" then Check(spot[4] < 0 and icon[4] < 0, name .. ": it goes on to the left") end
			if family == "Plate" then Check(side == "above" or (ns.rangeMarksUp or 0) == 0, name .. ": the beacon keeps its own height") end
		end
	end
	-- (An icon with the distance: the words after it, away from the portrait.)
	for side, sign in pairs({ right = 1, left = -1 }) do
		Set("Frame", side)
		local words = at[ns.rangeMarkBoxes.Frame.words[1].text]
		Check(words[1] == EDGE[side] and words[4] * sign > 20, "Frame " .. side .. ": the distance past the icon (" .. words[4] .. ")")
	end
	Set("Frame", "nonsense")
	Check(ns.RangeSpot("Frame") == "right", "a spot it doesn't know: where it starts")
	-- (Target of Target's little frame hangs right under the portrait.)
	Set("Frame", "below")
	local high = at[ns.rangeMarkBoxes.Frame][5]
	tot = true
	ns.RangeMarksKick()
	Check(at[ns.rangeMarkBoxes.Frame][5] <= high - 49, "below, with Target of Target on: under its frame (" .. high .. " to " .. at[ns.rangeMarkBoxes.Frame][5] .. ")")
	tot = false
	ns.RangeMarksKick()
	Check(at[ns.rangeMarkBoxes.Frame][5] == high, "and up again with it off")
	-- (Nothing placed again while nothing changes.)
	local box, placed = ns.rangeMarkBoxes.Frame, 0
	local wrapped = wow.Methods.SetPoint
	wow.Methods.SetPoint = function(self, ...) if self == box or self == ns.rangeMarkBoxes.Plate then placed = placed + 1 end return wrapped(self, ...) end
	for _ = 1, 20 do ns.RangeMarksKick() end
	Run(2)
	Check(placed == 0, "drawn again and again: the spots placed once (" .. placed .. ")")
	Check(sets > 0, "spots placed at all")
	wow.Methods.SetPoint, GetCVarBool = plain, cvar
	for _, key in ipairs({ "rangeSpotFrame", "rangeSpotFrameX", "rangeSpotFrameY", "rangeSpotPlate", "rangeSpotPlateX", "rangeSpotPlateY",
		"rangeCopyFrame2", "rangeLookFrame2", "rangePlaceWhenFrame2" }) do db[key] = nil end
	env.Target(false)
	Run(1)
end

-- Under you with two spell icons (a player's shot, 2026-12-28): the second as big as the first (it was drawn a third smaller), past
-- it by the gap at every Size (it was a fixed 16, over it from 200%).
do
	env.Only()
	db.rangeLookYou, db.rangePlaceWhenYou, db.rangePlaceSpellYouMAGE = "spell", "always", 116
	db.rangeCopyYou2, db.rangeLookYou2, db.rangePlaceWhenYou2, db.rangePlaceSpellYou2MAGE = true, "spell", "always", 2136
	local points, sizes, plain, plainSize = {}, {}, wow.Methods.SetPoint, wow.Methods.SetSize
	wow.Methods.SetSize = function(self, w, ...) sizes[self] = w return plainSize(self, w, ...) end
	wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
		points[self] = { point, on, to, x or 0 }
		return plain(self, point, on, to, x, y, ...)
	end
	env.Target(true)
	for _, scale in ipairs({ 0.5, 1, 1.5, 2, 3 }) do
		db.rangeHintScale = scale
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		Run(0.5)
		local first, box = ns.RangeHintParts.shape, ns.rangeMarkBoxes.You
		local second = box and box.icons[2]
		local a, b = sizes[first] or 0, second and second.on and sizes[second] or -1
		Check(a == 24 * scale and a == b, ("Under you at %d%%: both icons as big (%s, %s)"):format(scale * 100, a, b))
		local spot, own = points[box] or {}, points[second] or {}
		-- (Centered on the spot as a row since 2026-12-29: the first as far left of it as the second is right.)
		local mark = points[env.RH.mark] or {}
		local gap = (own[4] or 0) - (mark[4] or 0) - (a + b) / 2
		Check(spot[3] == "CENTER" and gap == 1, ("Under you at %d%%: the second %s past the first"):format(scale * 100, gap))
		Check(math.abs((own[4] or 0) + (mark[4] or 0)) <= 1, ( -- (from a whole pixel: half of one off at most)
			"Under you at %d%%: the row's middle on the spot (%s, %s)"):format(scale * 100, tostring(mark[4]), tostring(own[4])))
	end
	wow.Methods.SetPoint, wow.Methods.SetSize = plain, plainSize
	-- (The target dropped, a video 2026-12-28: the icon turned into a question mark, then faded. It fades as it was.)
	local shape, pictures = ns.RangeHintParts.shape, {}
	local plainTexture = shape.SetTexture
	rawset(shape, "SetTexture", function(self, file, ...) pictures[#pictures + 1] = tostring(file) return plainTexture(self, file, ...) end)
	env.Target(false)
	Run(1)
	Check(#pictures == 0, "target dropped: the icon goes as it was (" .. table.concat(pictures, ", ") .. ")")
	env.Target(true)
	Run(1)
	Check(pictures[#pictures] == "tex116", "targeted again: its spell's picture (" .. tostring(pictures[#pictures]) .. ")")
	rawset(shape, "SetTexture", nil)
	-- (The user, 2026-12-29: walking in, the icons fade together, but on Esc or another target the first one lingered. The
	-- others go at once with no enemy, in 0.2 s for one in range: the first with them. Alone, it fades as it's set to.)
	do
		local function First() return rawget(env.RH.mark, "_a") or 0 end
		local function Second() local icon = ns.rangeMarkBoxes.You and ns.rangeMarkBoxes.You.icons[2] return icon and icon.on and icon:IsVisible() or false end
		local function Up() env.Target(false) Run(1) env.Answer(116, false) env.Answer(2136, false) env.Target(true) Run(1) end
		local function In() env.Answer(116, true) env.Answer(2136, true) end
		db.rangePlaceWhenYou, db.rangePlaceWhenYou2 = "out", "out"
		ns.RangeHintRefresh() ns.RangeLooksRefresh()
		Up()
		Check(First() > 0.9 and Second(), "too far: both icons up")
		env.Target(false)
		Run(0.02, 0.02)
		Check(First() == 0 and not Second(), ("Esc: both gone in the same frame (the first at %.2f)"):format(First()))
		Up()
		env.Target(true, true)
		Run(0.02, 0.02)
		Check(First() == 0 and not Second(), ("it died: both gone in the same frame (the first at %.2f)"):format(First()))
		Up()
		env.Answer(116, true, true) env.Answer(2136, true, true)
		env.Target(true)
		Run(0.1, 0.02)
		local half = First()
		Run(0.12, 0.02)
		Check(half > 0.2 and half < 0.75 and First() == 0, ("an enemy in range: the first fades in 0.2 s, as the others (%.2f, then %.2f)"):format(half, First()))
		Up()
		env.Target(true)
		Run(0.02, 0.02)
		Check(First() > 0.9 and Second(), "another enemy too far: both stay up")
		In()
		Run(0.2, 0.02)
		Check(First() > 0.3, ("then walking in: the first at its own pace (%.2f at 0.2 s)"):format(First()))
		local was = db.rangeCopyYou2
		db.rangeCopyYou2 = nil
		ns.RangeHintRefresh() ns.RangeLooksRefresh()
		Up()
		env.Target(false)
		Run(0.1, 0.02)
		Check(First() > 0.5 and First() < 1, ("one icon alone: Esc fades it as it's set to (%.2f at 0.1 s)"):format(First()))
		db.rangeCopyYou2 = was
		db.rangePlaceWhenYou, db.rangePlaceWhenYou2 = "always", "always"
		ns.RangeHintRefresh() ns.RangeLooksRefresh()
		Run(1)
	end
	-- (The ready flash, a player 2026-12-28: every icon's, the first one's too; an empty answer on the way in doesn't lose it;
	-- back out while it plays, it's hidden.)
	db.rangeHintScale = 1.5
	local function Lit()
		local own, box = ns.RangeMarkGlow and ns.RangeMarkGlow(), ns.rangeMarkBoxes.You
		local icon = box and box.icons[2]
		local function On(i) return i and i.burst and i.burst:IsShown() and (i.burst:GetAlpha() or 1) > 0 and true or false end
		return On(own), On(icon)
	end
	local function Both(value) env.Answer(116, value) env.Answer(2136, value) end
	Both(false)
	env.Target(true)
	Run(1)
	local a, b = Lit()
	Check(not a and not b, "too far: no flash")
	Both(true)
	Run(0.1)
	a, b = Lit()
	Check(a and b, ("into range: both icons flash (%s, %s)"):format(tostring(a), tostring(b)))
	Both(false)
	Run(0.6)
	a, b = Lit()
	Check(not a and not b, "back out mid flash: hidden, no sparks left on it")
	Check(not (ns.rangeMarkBoxes.You.icons[2].burst or shape):IsShown(), "the burst's picture hidden outright")
	for i, id in ipairs({ 116, 2136 }) do
		Both(false)
		Run(1)
		env.Answer(id, nil)
		Run(1)
		Both(true)
		Run(1)
		local lit = select(i, Lit())
		Check(lit, ("icon %d: an empty answer on the way in, it still flashes"):format(i))
	end
	for _, key in ipairs({ "rangeHintScale", "rangeCopyYou2", "rangeLookYou2", "rangePlaceWhenYou2", "rangePlaceSpellYou2MAGE", "rangePlaceSpellYouMAGE" }) do db[key] = nil end
	env.Target(false)
	Run(1)
end

-- A set range --------------------------------------------------------------------------------------------------------------
env.Only()
db.rangeCopyPlate2, db.rangeCopyPlate3 = nil, nil
db.rangeLookPlate, db.rangePlaceWhenPlate, db.rangePlaceSpellPlateMAGE = "brackets", "out", 116
Y.Set(116, 20)
ns.RangeHintRefresh()
ns.RangeLooksRefresh()
env.Answer(116, true) YARDS = 27
env.Target(true)
Run(1)
local places = ns.RangeState.places
Check(places.Plate.reaches == false and places.Plate.show, "Frostbolt set to 20 yd, the enemy at 27: too far, whatever the spell says")
YARDS = 18
Run(1.5)
Check(places.Plate.reaches == true and not places.Plate.show, "at 18: in range")
Y.Set(116, nil)
YARDS = 27
ns.RangeHintRefresh()
Run(1.5)
Check(places.Plate.reaches == true, "back on Auto: the spell's own answer again")
asks = Y.asks
Run(3)
Check(Y.asks == asks, "and no item asked for it")
-- Out of range again mid-way through coming in: what's lit on the plate fades, none cut off in a frame (Range Vision lab, edge).
for _, look in ipairs({ "brackets", "arrows", "beacon" }) do
	env.Only()
	db.rangeLookPlate, db.rangePlaceWhenPlate = look, "out"
	Put(true)
	env.Target(true)
	ns.RangeLooksRefresh()
	ns.RangeHintRefresh()
	Run(3)
	local most, drop, was = 0, 0, {}
	local function Look()
		local extra = RL.Rig().extra or {}
		for name, t in pairs({ flash = extra.barFlash or false, hit = extra.hits and extra.hits[1] or false, ring = extra.beaconOut and extra.beaconOut[1] or false }) do
			if t then
				local now = t:GetAlpha()
				most, drop = math.max(most, now), math.max(drop, (was[name] or 0) - now)
				was[name] = now
			end
		end
	end
	Put(false)
	for _ = 1, 15 do Run(1 / 60, 1 / 60) Look() end
	Put(true)
	for _ = 1, 40 do Run(1 / 60, 1 / 60) Look() end
	Check(most > 0.3 and drop < 0.3, ("%s: out again as it comes in, its flash fades (most %.2f, biggest drop a frame %.2f)"):format(look, most, drop))
end
-- The name over the bar: the marks clear it. Inside the bar (the game's Modern, our Name in bar): no lift. The name itself never
-- asked where it is: the game refuses (rule forever.plate.name-restricted; a stand-in that answered let a wrong fix pass, q3dd3).
do
	local plate = C_NamePlate.GetNamePlateForUnit("target")
	local name = plate.UnitFrame.name
	local asked = 0
	for _, method in ipairs({ "GetPoint", "GetCenter", "GetTop", "GetBottom", "GetRect" }) do
		rawset(name, method, function() asked = asked + 1 error("Can't measure restricted regions") end)
	end
	rawset(name, "GetStringHeight", function() return 12 end)
	rawset(name, "IsVisible", function() return true end)
	local function Lift() return (select(2, ns.RangePlateBar(plate))) end
	local setup, constants, part, active = NamePlateSetupOptions, NamePlateConstants, ns.PlateLayoutPart, ns.PlateLayoutActive
	NamePlateConstants = { NAME_ANCHOR_STYLES = { InsideHealthBar = 1, AboveHealthBar = 2, CenteredAboveHealthBar = 3 } }
	NamePlateSetupOptions = { unitNameAnchorStyle = 3 }
	ns.PlateLayoutActive = function() return false end
	Check(Lift() == 15, "a name over the bar: the marks go over it, " .. tostring(Lift()))
	NamePlateSetupOptions.unitNameAnchorStyle = 1
	Check(Lift() == 0, "the game's Modern or Block, the name inside the bar: the marks sit on the bar, " .. tostring(Lift()))
	NamePlateSetupOptions.unitNameAnchorStyle = 3
	ns.PlateLayoutActive, ns.PlateLayoutPart = function() return true end, function(_, key) return key == "name" and { inbar = true } or nil end
	Check(Lift() == 0, "our Name in bar: on the bar too, " .. tostring(Lift()))
	ns.PlateLayoutPart = function() return nil end
	Check(Lift() == 15, "switched off: over the name again")
	NamePlateSetupOptions, NamePlateConstants = nil, nil
	Check(Lift() == 15, "a client without those settings: over the name")
	NamePlateSetupOptions, NamePlateConstants, ns.PlateLayoutPart, ns.PlateLayoutActive = setup, constants, part, active
	Check(asked == 0, "its place never asked (" .. asked .. ")")
end
env.Done("rangemotion")
-- luacheck: pop
