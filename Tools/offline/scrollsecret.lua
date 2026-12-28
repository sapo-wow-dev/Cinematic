-- A settings page's scroll range gone hidden (B243, the game's SecureScrollTemplates.lua:140 error on Forever): the game's own
-- handlers are played here, and doing math on a hidden number is an error as in the game. The bar must never hold one, the wheel
-- must move the page; and a limit's arrow bar is left out of the page's size. The run of `/cine debug showpages wheel` proves
-- the game's side (rule forever.scrollframe.secret-range).
--   python -I Tools/offline/run.py Tools/offline/scrollsecret.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local fails, checks = 0, 0
local function Check(ok, what)
	checks = checks + 1
	if not ok then fails = fails + 1 print("FAIL " .. what) end
end
local function Bad() error("arithmetic on a secret number value", 2) end
local SECRET = setmetatable({}, { __tostring = function() return "SECRET" end, __add = Bad, __sub = Bad, __lt = Bad, __le = Bad, __mul = Bad, __unm = Bad })
local function Secret(v) return rawequal(v, SECRET) end
local range = {} -- [scroll] = what the game says
local ignoring = setmetatable({}, { __mode = "k" })
local function Teach(scroll, parent, real)
	local bar = real("Slider", nil, scroll)
	local low, high, value, at = 0, 0, 0, 0
	scroll.ScrollBar = bar
	bar.GetThumbTexture = function(self) self.knobArt = self.knobArt or self:CreateTexture() return self.knobArt end
	bar.SetMinMaxValues = function(_, a, b) low, high = a, b end
	bar.GetMinMaxValues = function() return low, high end
	bar.GetValue = function() return value end
	bar.SetValue = function(_, v) value = v end
	range[scroll] = 0
	scroll.GetVerticalScrollRange = function() return range[scroll] end
	scroll.GetVerticalScroll = function() return at end
	scroll.GetHeight = function() return 100 end
	-- (ScrollFrame_OnVerticalScroll and ScrollFrame_OnScrollRangeChanged, their math.)
	scroll.SetVerticalScroll = function(_, y)
		at = y
		bar:SetValue(y)
		local _, max = bar:GetMinMaxValues()
		return (bar:GetValue() - max) ~= 0
	end
	scroll:SetScript("OnScrollRangeChanged", function(self, _, y)
		y = y or self:GetVerticalScrollRange()
		if not Secret(y) then y = math.floor(y) end
		local v = (Secret(y) or Secret(bar:GetValue())) and SECRET or math.min(bar:GetValue(), y)
		bar:SetMinMaxValues(0, y)
		bar:SetValue(v)
	end)
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	local real = CreateFrame
	InCombatLockdown = function() return false end
	CreateFrame = function(kind, name, parent, template, ...)
		local frame = real(kind, name, parent, template, ...)
		if kind == "ScrollFrame" and template == "UIPanelScrollFrameTemplate" then Teach(frame, parent, real) end
		if kind == "StatusBar" then rawset(frame, "SetIgnoringChildrenForBounds", function(self, on) ignoring[self] = on end) end
		return frame
	end
end)
issecretvalue = Secret
local loops, setOnUpdate = {}, ns.SetOnUpdate
ns.SetOnUpdate = function(frame, fn, ...) loops[frame] = fn return setOnUpdate(frame, fn, ...) end
for _, entry in ipairs(ns.lazySettingsPages) do if entry.name == "HUD:units" then entry.Make("scrollsecret") end end
local P = ns.showPages["HUD:units"]
local scroll, content = P.canvas.scroll, P.canvas.content
content.GetHeight = function() return content.tall or 400 end
scroll.GetScrollChild = function() return content end
local bar = scroll.ScrollBar
local function Changed(to)
	range[scroll] = to
	return pcall(scroll:GetScript("OnScrollRangeChanged"), scroll, 0, to)
end
local function Notch(way)
	local ok, err = pcall(scroll:GetScript("OnMouseWheel"), scroll, way)
	for _ = 1, 60 do
		for frame, fn in pairs(loops) do
			if ok and frame:GetParent() == scroll then ok, err = pcall(fn, frame, 0.016) end
		end
	end
	return ok, err
end
local function Ends() local a, b = bar:GetMinMaxValues() return Secret(a) or Secret(b) or Secret(bar:GetValue()), b end
local function Moves(what, way, to)
	local ok, err = Notch(way)
	Check(ok, what .. ": the wheel gives no error: " .. tostring(err))
	Check(scroll:GetVerticalScroll() == to, ("%s: the page is at %s, not %s"):format(what, tostring(scroll:GetVerticalScroll()), to))
end
-- Plain, as ever: the game's own range, a row past the page's height counted too.
Check(Changed(350.6), "a plain range: no error")
Check(select(2, Ends()) == 350, "a plain range: the bar ends at it, " .. tostring(select(2, Ends())))
Check(bar:IsShown(), "a plain range: the bar shows")
Moves("plain", -1, 60)
Moves("plain", 1, 0)
-- Gone hidden: the page's own height, and the wheel still moves it.
Check(Changed(SECRET), "a hidden range: no error")
Check(not Ends(), "a hidden range: the bar holds none of it")
Check(not Ends() and select(2, Ends()) == 300, "a hidden range: the bar ends at the page's height")
Moves("hidden", -1, 60)
-- Hidden in the middle of a glide, then plain again under it (the player's error).
Changed(350)
Check(pcall(scroll:GetScript("OnMouseWheel"), scroll, -1), "a notch before it goes hidden")
Changed(SECRET)
range[scroll] = 350 -- (plain again, the game's handler not run)
Moves("hidden in a glide", -1, 180)
Check(Changed(350) and not Ends() and select(2, Ends()) == 350, "plain again: the bar ends at the range")
-- The page's own height hidden as well: the bar as it was.
content.tall = SECRET
Check(Changed(SECRET), "nothing readable: no error")
Check(not Ends() and select(2, Ends()) == 350, "nothing readable: the bar as it was")
content.tall = 50
Changed(SECRET)
Check(not bar:IsShown(), "hidden range, a page that fits: no bar")
-- Every arrow's bar left out of the page's size.
local arrows, left = 0, 0
local function Find(frame)
	local now = rawget(frame, "now")
	if type(now) == "table" and now.arrow then
		arrows = arrows + 1
		if ignoring[now] then left = left + 1 end
	end
	for _, child in ipairs({ frame:GetChildren() }) do Find(child) end
end
P.Open(P.lineOf.player, true)
Find(P.canvas)
Check(arrows > 0 and left == arrows, ("%d of %d arrows left out of the page's size"):format(left, arrows))
-- Every reader of a scroll range asks ns.ScrollRange (its own line in Skin.lua, and the chat copy window, whose text is
-- always readable, aside), and the login's early SETTINGS_CHANGED gives no error (B244).
local allowed = { ["Skin.lua"] = 1, ["UI/ChatCopy.lua"] = 1 }
local seen = 0
for line in io.lines("CinematicDev.toc") do
	local path = line:gsub("%s+$", ""):gsub("\\", "/")
	local file = path:match("%.lua$") and not path:match("^Dev/") and io.open(path)
	if file then
		local count = 0
		for code in file:lines() do
			if not code:match("^%s*%-%-") and code:find("GetVerticalScrollRange", 1, true) and not code:find("scroll.GetVerticalScrollRange then", 1, true) then count = count + 1 end
		end
		file:close()
		seen = seen + 1
		Check(count <= (allowed[path] or 0), path .. " reads a scroll range itself: ns.ScrollRange")
	end
end
Check(seen > 200, "the addon's files were read: " .. seen)
do
	local db, said = ns.db, {}
	local log = ns.Log
	ns.Log = function(kind, text) if kind == "signal" then said[#said + 1] = text end end
	ns.db = nil
	ns.Signal("SETTINGS_CHANGED")
	ns.db, ns.Log = db, log
	local mouse
	for _, text in ipairs(said) do
		if text:find("MouseLook", 1, true) then mouse = text else print("note, with no settings yet: " .. text) end
	end
	Check(not mouse, "Mouse Look before the settings are there: " .. tostring(mouse))
end
print(("scrollsecret %s: %d checks, %s"):format(client, checks, fails == 0 and "all passed" or fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
