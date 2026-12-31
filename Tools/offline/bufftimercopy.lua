-- Close the gaps' copied buff timers (Frames.lua ns.MirrorBuffs) against the
-- game's own icons (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/bufftimercopy.lua [forever|retail]
-- The user, 2026-12-14: Rejuvenation's copy said "82 m", another buff's time.
-- The stand-in icons do as the game's code does (BuffFrame.lua, Forever
-- export): Update sets picture, end time, shown and stacks at once and hands
-- over a new buttonInfo; the timer's text and color come in the icon's next
-- OnUpdate. Each frame: the events, then our pass, the copies' holder and the
-- icons' OnUpdates in every order. Checked as each frame is drawn: a copy's
-- timer is its own picture's buff's, never another's, never blank.
-- luacheck: push ignore 111 112 113 121 122 142 143
local client = arg and arg[1] or "forever"
local fails, checks = 0, 0
local cell, cells, cellOrder = "start", {}, {} -- (the audit kit's CELL lines: tools/audit.py)
local function Cell(name)
	cell = name
	if not cells[name] then cells[name] = 0 cellOrder[#cellOrder + 1] = name end
end
local function Check(ok, what)
	checks = checks + 1
	if cells[cell] == nil then Cell(cell) end
	if not ok then
		cells[cell] = cells[cell] + 1
		fails = fails + 1
		if fails <= 25 then print("FAIL " .. what) end
	end
end
local now = 1000
local SECRET = {} -- a secret: what it stands for, told only to the stand-in's drawing
local function Hide(value) return setmetatable({ value = value }, SECRET) end
local function Secret(value) return type(value) == "table" and getmetatable(value) == SECRET end
local function Drawn(value) if Secret(value) then return value.value end return value end
SECRET.__lt = function() error("a secret compared") end
SECRET.__sub, SECRET.__concat, SECRET.__tostring = SECRET.__lt, SECRET.__lt, SECRET.__lt
local fighting = false
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	GetTime = function() return now end
	issecretvalue = Secret
	InCombatLockdown = function() return fighting end
	BUFF_DURATION_WARNING_TIME = 90
	NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
	HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
	SecondsToTimeAbbrev = function(s)
		if s >= 5400 then return "%d h", math.ceil(s / 3600) end
		if s >= 90 then return "%d m", math.ceil(s / 60) end
		return "%d s", s
	end
end)
-- (The game's row, in view: no copies while an addon hides it, ns.BuffRowHidden.)
BuffFrame.IsVisible = function() return true end
local function Time(left) return (SecondsToTimeAbbrev(left)):format(select(2, SecondsToTimeAbbrev(left))) end

local format = Time -- (an addon's own way of writing timers, in its case)
local function Region()
	local t = { shown = true, color = { 1, 1, 1 } }
	function t:IsShown() return self.shown end
	function t:GetRect() return 0, 0, 30, 30 end
	function t:GetFont() return "font", 10, "" end
	function t:GetText() return self.text end
	function t:GetTexture() return self.file end
	function t:GetTexCoord() return 0, 1, 0, 1 end
	function t:GetTextColor() return self.color[1], self.color[2], self.color[3], 1 end
	t.GetVertexColor = t.GetTextColor
	return t
end
local function Button()
	local b = { Icon = Region(), Duration = Region(), Count = Region() }
	function b:GetName() end
	function b:GetRect() return 0, 0, 30, 40 end
	function b:GetSize() return 30, 40 end
	function b:GetEffectiveScale() return 1 end
	function b:GetAlpha() return 1 end
	function b:Update(buff)
		local ends = buff.ends or 0
		self.buff = buff
		self.buttonInfo = { auraType = "Buff", texture = fighting and Hide(buff.file) or buff.file,
			expirationTime = fighting and Hide(ends) or ends, timeMod = buff.rate or 1 }
		self.Icon.file = self.buttonInfo.texture
		self.Duration.shown = ends > 0
	end
	function b:OnUpdate()
		if not self.buff or not self.buff.ends then return end
		local left = math.max(0, self.buff.ends - now) / (self.buff.rate or 1)
		self.Duration.text = fighting and Hide(format(left)) or format(left)
		local c = left < 90 and HIGHLIGHT_FONT_COLOR or NORMAL_FONT_COLOR
		self.Duration.color = { c.r, c.g, c.b }
	end
	return b
end

local buttons, buffs = {}, {}
for i = 1, 6 do buttons[i] = Button() end
local function Fill() for i, buff in ipairs(buffs) do buttons[i]:Update(buff) end end
local asked -- the files the peek is for
local function Pass()
	local slots, new = {}, {}
	for i, buff in ipairs(buffs) do
		slots[i] = buttons[i]
		if asked[buff.file] then new[#new + 1] = { button = buttons[i], level = 1 } end
	end
	ns.MirrorBuffs(slots, new)
end
-- (What the copies' regions were last given: the stand-in's frames keep text, not files.)
local function Watch(copy)
	if copy.watched then return end
	copy.watched = true
	local setTexture, setText, setFormatted, setVertex = copy.Icon.SetTexture, copy.Duration.SetText,
		copy.Duration.SetFormattedText, copy.Duration.SetVertexColor
	copy.Icon.SetTexture = function(self, file) copy.file = file return setTexture(self, Drawn(file)) end
	copy.Duration.SetText = function(self, text) copy.text, copy.sets = text, (copy.sets or 0) + 1 return setText(self, Drawn(text)) end
	copy.Duration.SetFormattedText = function(self, fmt, ...)
		copy.text, copy.sets = fmt:format(...), (copy.sets or 0) + 1
		return setFormatted(self, fmt, ...)
	end
	copy.Duration.SetVertexColor = function(self, r, g, b, a) copy.r, copy.g, copy.b = r, g, b return setVertex(self, r, g, b, a) end
end
local HOLD = 4 -- frames a copy may be behind: the 0.05 s its own time stands before the icon's text is trusted
local ORDERS = { { "pass", "holder", "icons" }, { "pass", "icons", "holder" }, { "holder", "pass", "icons" },
	{ "holder", "icons", "pass" }, { "icons", "pass", "holder" }, { "icons", "holder", "pass" } }
local function Frame(order, event, pass)
	now = now + 0.016
	if event then event() Fill() end
	for _, part in ipairs(order) do
		if part == "pass" and pass then
			Pass()
		elseif part == "holder" and ns.buffMirrorHolder and ns.buffMirrorHolder:IsShown() then
			ns.buffMirrorHolder:GetScript("OnUpdate")(ns.buffMirrorHolder, 0.016)
		elseif part == "icons" then
			for i = 1, #buffs do buttons[i]:OnUpdate() end
		end
	end
end
-- What's drawn: each copy's timer is its picture's buff's. late: frames it may be behind.
local function Look(what, late, how)
	for i, copy in ipairs(ns.buffMirrors) do
		if copy:IsShown() then
			local file, text = Drawn(copy.file), Drawn(copy.text)
			local buff
			for _, each in ipairs(buffs) do if each.file == file then buff = each end end
			if buff and buff.ends then
				local left = math.max(0, buff.ends - now) / (buff.rate or 1)
				how = how or Time
				Check(copy.Duration:IsShown() and (text == how(left) or text == how(left + late * 0.016) or text == Time(left)),
					("%s: copy %d of %s says %s, should %s"):format(what, i, buff.name, tostring(text), how(left)))
				local white = left < 90
				Check((copy.b == 1) == white, ("%s: copy %d of %s in the wrong color"):format(what, i, buff.name))
			elseif buff then
				Check(not copy.Duration:IsShown(), what .. ": a timer on " .. buff.name)
			end
		end
	end
end
local function New(name, file, lasts, rate) return { name = name, file = file, ends = lasts and now + lasts, rate = rate } end
local function Start(new)
	ns.MirrorBuffs(nil)
	fighting, format = false, Time
	asked = {}
	buffs = { New("Mark of the Wild", 1, 3590), New("Leader of the Pack", 2), New("Thorns", 3, 590),
		New("Coffee", 4, 82 * 60 - 20), New("Cat Form", 5) }
	for _, file in ipairs(new) do asked[file] = true end
	Fill()
	for _ = 1, 3 do Frame(ORDERS[1]) end
	if #new > 0 then Frame(ORDERS[1], nil, true) else ns.MirrorBuffs({}, {}) end
	for _, copy in ipairs(ns.buffMirrors) do Watch(copy) end
	-- (Every copy made and watched before the case.)
	asked[1], asked[3], asked[4] = true, true, true
	for _ = 1, 2 do Frame(ORDERS[1], nil, true) end
	for _, copy in ipairs(ns.buffMirrors) do Watch(copy) end
	asked = {}
	for _, file in ipairs(new) do asked[file] = true end
	Frame(ORDERS[1], nil, true)
	Frame(ORDERS[1], nil, true)
end
Start({ 1, 3 })
for n, order in ipairs(ORDERS) do
	local name = "order " .. n .. " (" .. table.concat(order, ", ") .. ")"
	-- 1. The user's: Rejuvenation takes the Coffee's icon; one pass, then none for 5 s.
	for wait = 0, 3 do
		Cell(("case=takes-icon order=%d pass=%d"):format(n, wait))
		Start({ 1, 3 })
		for f = 0, 320 do
			Frame(order, f == 0 and function()
				table.insert(buffs, 4, New("Rejuvenation", 9, 12))
				asked[9] = true
			end or nil, f == wait)
			Look(("1 %s, the pass %d frames on, frame %d"):format(name, wait, f), HOLD)
		end
	end
	-- 2. A buff before it ends while copies are up: all the icons after shift; the pass comes 3 frames on.
	Cell(("case=one-leaves order=%d"):format(n))
	Start({ 1, 3, 4 })
	for f = 0, 60 do
		Frame(order, f == 5 and function() table.remove(buffs, 1) end or nil, f == 8)
		Look(("2 %s frame %d"):format(name, f), HOLD)
	end
	-- 3. Refreshed (same picture, new end time), no pass at all; and one running at double speed.
	Cell(("case=refresh order=%d"):format(n))
	Start({ 1, 3 })
	for f = 0, 60 do
		Frame(order, f == 5 and function() buffs[3] = New("Thorns", 3, 600) buffs[1] = New("Mark of the Wild", 1, 60, 2) end or nil)
		Look(("3 %s frame %d"):format(name, f), HOLD)
	end
	-- 4. An addon writing the timers its own way: kept.
	Cell(("case=own-format order=%d"):format(n))
	Start({ 1, 3 })
	format = function(left) return ("%d:%02d"):format(math.floor(left / 60), left % 60) end
	for f = 0, 60 do Frame(order) Look(("4 %s frame %d"):format(name, f), HOLD, format) end
	Check(Drawn(ns.buffMirrors[1].text):find(":", 1, true) ~= nil, "4 " .. name .. ": the addon's format kept")
	-- 5. Retail's fights: all secret. The neighbor's time at most a frame, then its own.
	Cell(("case=secret-fight order=%d"):format(n))
	Start({ 1, 3 })
	fighting = true
	for f = 0, 60 do
		Frame(order, f == 0 and function()
			table.insert(buffs, 4, New("Rejuvenation", 9, 12))
			asked[9] = true
		end or nil, f == 0)
		if f >= 2 then Look(("5 %s frame %d"):format(name, f), HOLD) end
	end
end
-- 6. Cost: text set once a second, not every frame; nothing made.
Cell("case=cost")
Start({ 1 })
buffs[1].ends = now + 60
Fill()
for _ = 1, 5 do Frame(ORDERS[2]) end
local copy = ns.buffMirrors[1]
copy.sets = 0
for _ = 1, 625 do Frame(ORDERS[2]) end -- (10 seconds)
Check(copy.sets >= 9 and copy.sets <= 12, "6: the timer set " .. copy.sets .. " times in 10 s")
for _, name in ipairs(cellOrder) do
	print(("CELL bufftimer | %s: %s"):format(name, cells[name] == 0 and "ok" or "wrong"))
end
print(("%s: %d checks, %d failed"):format(client, checks, fails))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
if fails > 0 then os.exit(1) end
-- luacheck: pop
