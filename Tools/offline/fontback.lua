-- A game text's own font after a look of ours goes off, on texts that behave as the game's (Forever run q77c0, 2026-12-25):
-- once SetFont is called on one, no font object changes its file, size or outline; a height set on it goes only as a
-- different object is set. Every Style file that puts a font on a game text and gives it back: on, off, the same again.
--   python -I Tools/offline/run.py Tools/offline/fontback.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail and " (" .. tostring(detail) .. ")" or ""))
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local function Font(file, size, flags, x, y)
	local font = { font = { file, size, flags }, shadow = x and { x, y } }
	function font:GetFont() return self.font[1], self.font[2], self.font[3] end
	function font:SetFont(f, s, fl) self.font = { f, s, fl or "" } end
	function font.GetFontObjectForAlphabet() return nil end
	return font
end
rawset(_G, "CreateFont", function() return Font("?", 12, "") end)
rawset(_G, "CreateFontFamily", function(_, members) return Font(members[1].file, members[1].height, members[1].flags) end)
local function Text(object)
	local text = wow.CreateFrame("Frame"):CreateFontString()
	local own, tall, on, words, color, shadow, shadowColor = nil, nil, nil, "120 / 120", { 1, 1, 1, 1 }, { 0, 0 }, { 0, 0, 0, 1 }
	local Set = function(name, fn) rawset(text, name, fn) end
	Set("SetFontObject", function(_, to)
		if to ~= on then tall = nil end
		on = to
		if to.shadow then shadow = { to.shadow[1], to.shadow[2] } end
	end)
	Set("GetFontObject", function() return on end)
	Set("SetFont", function(_, f, s, fl) own, tall = { f, s, fl or "" }, nil return true end)
	Set("GetFont", function() local font = own or on.font return font[1], tall or font[2], font[3] end)
	Set("SetTextHeight", function(_, h) tall = h end)
	Set("SetText", function(_, to) words = to end)
	Set("GetText", function() return words end)
	Set("SetTextColor", function(_, r, g, b, a) color = { r, g, b, a or 1 } end)
	Set("GetTextColor", function() return color[1], color[2], color[3], color[4] end)
	Set("SetShadowOffset", function(_, x, y) shadow = { x, y } end)
	Set("GetShadowOffset", function() return shadow[1], shadow[2] end)
	Set("SetShadowColor", function(_, r, g, b, a) shadowColor = { r, g, b, a } end)
	Set("GetShadowColor", function() return shadowColor[1], shadowColor[2], shadowColor[3], shadowColor[4] end)
	Set("SetTextScale", function() end)
	text:SetFontObject(object)
	return text, function()
		local file, size, flags = text:GetFont()
		return ("%s %.1f %s shadow %s,%s color %s %s"):format(file, size, flags, shadow[1], shadow[2], table.concat(color, ","), tostring(words))
	end
end
local OUR = ns.StyleFontFile("germania")
-- (The one named, among everything ns's functions hold.)
local function Find(name, file)
	local seen, found = {}, nil
	local function Look(fn, depth)
		if found or type(fn) ~= "function" or depth > 6 or seen[fn] then return end
		seen[fn] = true
		for i = 1, 60 do
			local up, value = debug.getupvalue(fn, i)
			if not up then break end
			if type(value) == "function" then
				if up == name and debug.getinfo(value, "S").source:gsub("\\", "/"):find(file, 1, true) then found = found or value end
				Look(value, depth + 1)
			end
		end
	end
	for _, value in pairs(ns) do Look(value, 0) end
	for _, frame in ipairs(wow.frames or {}) do
		for _, fn in pairs(rawget(frame, "_scripts") or {}) do Look(fn, 0) end
	end
	return found
end
local function Upvalue(fn, name, to)
	for i = 1, 60 do
		local up, value = debug.getupvalue(fn, i)
		if not up then return end
		if up == name then
			if to ~= nil then debug.setupvalue(fn, i, to) end
			return value
		end
	end
end
local GAME = Font("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
local function OnOff(label, text, Look, on, off)
	local was = Look()
	on(text)
	local ours = Look()
	Check(label .. ": ours on", ours:find(OUR, 1, true) ~= nil, ours)
	off(text)
	Check(label .. ": the game's own back", Look() == was, was .. " > " .. Look())
	on(text)
	off(text)
	Check(label .. ": and a second time", Look() == was, Look())
end
do
	local text, Look = Text(GAME)
	OnOff("a text", text, Look, function() ns.SetGameTextFont(text, OUR, 7, "OUTLINE", GAME) end, function() ns.FontObjectBack(text, GAME) end)
	text, Look = Text(GAME)
	OnOff("a text with a height set", text, Look, function() text:SetTextHeight(20) ns.SetGameTextFont(text, OUR, 7, "OUTLINE", GAME) end,
		function() ns.FontObjectBack(text, GAME) end)
	text, Look = Text(GAME)
	local was = Look()
	text:SetFont(OUR, 7, "")
	ns.FontObjectBack(text, GAME)
	Check("a text another addon called SetFont on: the game's font by hand", Look() == was, Look())
end
for _, each in ipairs({ { "SwingTimerStyle.lua", "swing timer" }, { "XpBarStyle.lua", "XP bar" } }) do
	local fn = Find("SetFont", each[1])
	Check(each[2] .. "'s SetFont found", fn ~= nil)
	if fn then
		local text, Look = Text(GAME)
		local info = { text, GAME, "Fonts\\FRIZQT__.TTF", 10, "OUTLINE" }
		OnOff(each[2], text, Look, function() fn(info, OUR) end, function() fn(info) end)
	end
end
do
	local fn = Find("StyleText", "MirrorTimerStyle.lua")
	Check("breath bar's StyleText found", fn ~= nil)
	if fn then
		local text, Look = Text(GAME)
		local entry = { text, GAME, "Fonts\\FRIZQT__.TTF", 10, "OUTLINE" }
		OnOff("breath bar", text, Look, function() fn(entry, "germania", 1.4) end, function() fn(entry, "game", 1) end)
	end
	fn = Find("DressText", "DamageMeterStyle.lua")
	Check("damage meter's DressText found", fn ~= nil)
	if fn then
		local text, Look = Text(GAME)
		local plan = Upvalue(fn, "plan")
		local function Plan(font) if type(plan) == "table" then plan.font = font else Upvalue(fn, "plan", { font = font }) end end
		OnOff("damage meter", text, Look, function() Plan(OUR) fn(text) end, function() Plan(nil) fn(text) end)
	end
	fn = Find("DressBarText", "UnitStyle.lua")
	Check("unit bars' DressBarText found", fn ~= nil)
	if fn then
		local text, Look = Text(GAME)
		local bar = wow.CreateFrame("StatusBar")
		rawset(bar, "GetHeight", function() return 10 end)
		for _, key in ipairs({ "LeftText", "RightText", "HealthBarText", "ManaBarText" }) do rawset(bar, key, false) end
		rawset(text, "GetStatusBarTexture", false) -- (the stand-in answers to every name)
		rawset(bar, "TextString", text)
		OnOff("unit bar number", text, Look, function() fn(bar, { ufFont = "germania" }) end, function() fn(bar) end)
	end
end
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
