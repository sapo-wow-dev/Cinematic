-- 3D models inside any frame we fade go with it (FadeDetached.lua), offline:
--   python -I Tools/offline/run.py Tools/offline/modelfade.lua [forever|retail] < /dev/null
-- Why: a model doesn't take its parents' alpha, and only the game's unit frames
-- were searched for them (PortraitModels.lua): Farmer's mob face stayed up alone
-- as its window went (run qe48b, shot 131402), the fourth addon so. Checked:
-- found 4 deep with no name, every fade step, its own dim and its addon's writes,
-- a secret of its own, one made while its window is hidden, one PortraitModels.lua
-- follows already, the ways an addon that fades its own is left to it
-- (ns.AddModelFade), a window let go while hidden, nothing touched at rest.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, {
	__tostring = function() return "secret" end,
	__mul = function() error("math on a secret") end,
	__lt = function() error("compare on a secret") end,
	__le = function() error("compare on a secret") end,
})
local mine = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	issecretvalue = function(value) return value == SECRET end
	local stand = hooksecurefunc
	hooksecurefunc = function(object, method, fn)
		if not mine[object] then return stand(object, method, fn) end
		local was = object[method]
		rawset(object, method, function(...)
			was(...)
			fn(...)
		end)
	end
end)
local now = 1000
rawset(_G, "GetTime", function() return now end)
-- luacheck: pop
local failed = 0
local function Check(name, ok, detail)
	if not ok then failed = failed + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end

local function Frame(parent, kind)
	local f = wow.CreateFrame("Frame", nil, parent)
	mine[f] = true
	local s = { alpha = 1, kids = {}, sets = 0, kind = kind or "Frame", parent = parent }
	rawset(f, "s", s)
	rawset(f, "GetObjectType", function() return s.kind end)
	rawset(f, "IsObjectType", function(_, what) return what == s.kind end)
	rawset(f, "GetAlpha", function() return s.alpha end)
	rawset(f, "SetAlpha", function(_, a) s.alpha, s.sets = a, s.sets + 1 end)
	rawset(f, "IsForbidden", function() return false end)
	rawset(f, "GetParent", function() return s.parent end)
	rawset(f, "GetRegions", function() end)
	rawset(f, "GetChildren", function() return unpack(s.kids) end)
	rawset(f, "IsIgnoringParentAlpha", function() return s.ignoring or false end)
	rawset(f, "GetEffectiveAlpha", function()
		return s.alpha * (not s.ignoring and s.parent ~= UIParent and s.parent:GetEffectiveAlpha() or 1)
	end)
	if parent ~= UIParent then table.insert(parent.s.kids, f) end
	return f
end
-- A window with a model 4 deep, as Farmer's (window, lead line, holder, face, model).
local function Window(kind)
	local window = Frame(UIParent)
	local face = Frame(Frame(Frame(window)))
	return window, Frame(face, kind or "PlayerModel"), face
end
local function Entry(frame, group)
	local entry = { frame = frame, alpha = 1, baseAlpha = 1, applied = 1, group = group or "modelfade", name = "ModelFade" }
	table.insert(ns.managed, entry)
	return entry
end
local function Fade(entry, alpha)
	for _ = 1, 2 do
		now = now + 1
		ns.SetEntryAlpha(entry, alpha)
	end
end
local function Is(model, want) return type(model.s.alpha) == "number" and math.abs(model.s.alpha - want) < 0.001 end
local function Late(model) if ns.OnModelSet then ns.OnModelSet(model) end end

local window, model = Window()
local entry = Entry(window)
Check("at rest: nothing written", model.s.sets == 0, model.s.sets)
Fade(entry, 0.5)
Check("half way: the model too", Is(model, 0.5), model.s.alpha)
Fade(entry, 0)
Check("hidden: the model too", Is(model, 0), model.s.alpha)
model:SetAlpha(1)
Check("written up by its addon while hidden: held down", Is(model, 0), model.s.alpha)
Fade(entry, 1)
Check("back: the model too", Is(model, 1), model.s.alpha)
model.s.sets = 0
Fade(entry, 1)
Check("up and resting: nothing written", model.s.sets == 0, model.s.sets)

for _, kind in ipairs({ "DressUpModel", "CinematicModel" }) do
	local w, m = Window(kind)
	local e = Entry(w)
	Fade(e, 0)
	Check(kind .. ": hidden with its window", Is(m, 0), m.s.alpha)
end

-- Its own dim: the lower of the two, never squared (an addon writing its row's
-- opacity onto the model as well: Polestar).
model:SetAlpha(0.4)
Fade(entry, 0.5)
Check("its own dim under ours, not multiplied", Is(model, 0.4), model.s.alpha)
Fade(entry, 0.2)
Check("ours once lower", Is(model, 0.2), model.s.alpha)
Fade(entry, 1)
Check("its own dim back", Is(model, 0.4), model.s.alpha)
Fade(entry, 0)
model:SetAlpha(0)
Fade(entry, 1)
Check("hidden by its addon meanwhile: stays so", Is(model, 0), model.s.alpha)
model:SetAlpha(SECRET)
Fade(entry, 0)
Check("over a secret of its own", Is(model, 0), model.s.alpha)
Fade(entry, 1)
Check("the secret back at full", model.s.alpha == SECRET, model.s.alpha)

-- Made or given its creature while the window is hidden, however deep.
local w2, _, face2 = Window()
local e2 = Entry(w2)
Fade(e2, 0)
local late = Frame(Frame(face2), "PlayerModel")
Late(late)
Check("made while hidden: hidden at once", Is(late, 0), late.s.alpha)
Fade(e2, 1)
Check("and back with the window", Is(late, 1), late.s.alpha)
local free = Frame(Frame(UIParent), "PlayerModel")
Fade(e2, 0)
Late(free)
Check("one in a frame we don't fade: left alone", Is(free, 1) and free.s.sets == 0, free.s.alpha)

-- Followed by PortraitModels.lua: one of the two writes it.
local w3, m3 = Window()
local e3 = Entry(w3)
ns.FollowModelAlpha(w3, m3)
Fade(e3, 0)
Check("followed already: hidden", Is(m3, 0), m3.s.alpha)
Fade(e3, 1)
Check("followed already: back", Is(m3, 1), m3.s.alpha)
local w4, m4 = Window()
local e4 = Entry(w4)
Fade(e4, 0)
ns.FollowModelAlpha(w4, m4)
Check("followed while hidden: still hidden", Is(m4, 0), m4.s.alpha)
Fade(e4, 1)
Check("followed while hidden: back at full, not stuck", Is(m4, 1), m4.s.alpha)

-- An addon that fades its models itself (ns.AddModelFade).
if ns.AddModelFade then
	local ways = {}
	ns.AddModelFade(function(m) return ways[m] end)
	local w5, m5 = Window()
	ways[m5] = "own"
	local e5 = Entry(w5)
	Fade(e5, 0)
	Check("left to its addon: not written", m5.s.sets == 0, m5.s.sets)
	-- (Writes its frame's effective alpha, at its own times: DaylightUI.)
	local w6, m6 = Window()
	ways[m6] = "frame"
	local e6 = Entry(w6)
	Fade(e6, 0)
	Check("its frame's alpha: hidden", Is(m6, 0), m6.s.alpha)
	m6:SetAlpha(0)
	Fade(e6, 1)
	Check("its addon's 0 written while hidden doesn't stick", Is(m6, 1), m6.s.alpha)
	-- (Asked to draw it: EllesmereUI's party faces, a secret range answer in them.)
	local w7, m7 = Window()
	local drawn
	ways[m7] = function(m, alpha) drawn = alpha m:SetAlpha(alpha * 0.8) end
	local e7 = Entry(w7)
	Fade(e7, 0.5)
	Check("drawn its addon's way, a step", Is(m7, 0.4) and drawn == 0.5, m7.s.alpha)
	Fade(e7, 1)
	Check("drawn its addon's way, back", Is(m7, 0.8) and drawn == 1, m7.s.alpha)
else
	Check("ns.AddModelFade is there", false)
end

-- ElvUI's: told to ignore its frame's alpha, so taken as any such part, as before.
local w8, m8 = Window()
m8.s.ignoring = true
m8:SetAlpha(0.8)
local e8 = Entry(w8)
Fade(e8, 0.5)
Check("one that says it ignores its frame: as before", Is(m8, 0.4), m8.s.alpha)
Fade(e8, 1)

-- The window let go while hidden (its row turned off).
-- (With ns.LetGoDetached, which hands parts back: detachedletgomatrix.lua's.)
if ns.LetGoDetached then
	local w9, m9 = Window()
	local e9 = Entry(w9, "modelfadeletgo")
	Fade(e9, 0)
	ns.RemoveGroupFrames("modelfadeletgo")
	Check("let go while hidden: the model back", Is(m9, 1), m9.s.alpha)
end
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
