-- Buff running out's one list: a buff saved twice (by ID and by name, in another case, on both lists) is one row, and its switch
-- and Remove take every entry of it, none lost and none left behind:
--   python -I Tools/offline/run.py Tools/offline/buffrowtwicematrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
db.handleBuffs, db.buffEnding = true, true
C_Spell.GetSpellName = function(id) return id == 467 and "Thorns" or id == 139 and "Renew" or nil end
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do
	if entry.name == "HUD:buffs" then entry.Make("buffrowtwicematrix") end
end
local P = ns.showPages["HUD:buffs"]
P.OpenLine("buffending")
P.MakeAll()
local lines = {}
local function Find(frame, depth)
	if frame.rows and frame.held then lines.list = frame end
	if frame.link and lines.list and frame:GetParent() == lines.list.held.frame then lines.remove = frame end
	if depth < 30 then for _, child in ipairs({ frame:GetChildren() }) do Find(child, depth + 1) end end
end
Find(P.content, 0)
Find(P.content, 0)
local yours = assert(lines.list, "the list")
local function Rows()
	local found = {}
	for _, row in ipairs(yours.rows) do
		if row:IsShown() and row.item and row.item.key == "thorns" then found[#found + 1] = row end
	end
	return found
end
local function Press(button)
	button:GetScript("OnClick")(button)
	P.Paint()
end
local function Sorted(text)
	local out = {}
	for entry in text:gmatch("[^,]+") do out[#out + 1] = entry:match("^%s*(.-)%s*$") end
	table.sort(out)
	return #out > 0 and table.concat(out, " ") or "none"
end
local SAVED = { one = { "Thorns", "Thorns" }, idname = { "467", "Thorns" }, idcase = { "467", "thorns" }, case = { "Thorns", "thorns" } }
-- (One written once where both words are the same.)
local function Both(saved) return SAVED[saved][1] == SAVED[saved][2] and SAVED[saved][1] or table.concat(SAVED[saved], ", ") end
Matrix.Run({
	name = "buff-row-twice", fixed = { client = client },
	dims = { { "on", { "always", "never", "both" } }, { "saved", { "one", "idname", "idcase", "case" } },
		{ "click", { "none", "switch", "twice", "remove" } } },
	cell = function(c)
		local pair, both = SAVED[c.saved], Both(c.saved)
		db.buffEndingOwn = {}
		db.buffEndingAlways = "Renew" .. (c.on == "always" and ", " .. both or c.on == "both" and ", " .. pair[1] or "")
		db.buffEndingNever = c.on == "never" and both or c.on == "both" and pair[2] or ""
		ns.BumpSettings()
		P.kit.Refresh() P.Layout() P.Paint()
		local count = #Rows()
		if c.click == "switch" or c.click == "twice" then Press(Rows()[1].switch) end
		if c.click == "twice" then Press(Rows()[1].switch) end
		if c.click == "remove" and c.on == "always" then
			Press(Rows()[1].top)
			Press(lines.remove.link)
		end
		return ("%d row, Always: %s; Never: %s"):format(count, Sorted(db.buffEndingAlways), Sorted(db.buffEndingNever))
	end,
	expect = function(c)
		local all = Sorted(Both(c.saved))
		local on, off = "Renew", "none"
		if c.click == "none" or c.click == "remove" and c.on ~= "always" then
			if c.on == "both" then on, off = Sorted("Renew, " .. SAVED[c.saved][1]), SAVED[c.saved][2]
			elseif c.on == "always" then on = Sorted("Renew, " .. all:gsub(" ", ", "))
			else off = all end
		elseif c.click ~= "remove" then
			local up = c.on == "always"
			if c.click == "switch" then up = not up end
			if up then on = Sorted("Renew, " .. all:gsub(" ", ", ")) else off = all end
		end
		return ("1 row, Always: %s; Never: %s"):format(on, off)
	end,
})
