-- Buff running out's list, a buff in more than one group: adding one takes it out of every group it's in, and an armor or a
-- shield added comes with only the others no other row has:
--   python -I Tools/offline/run.py Tools/offline/buffgroupsmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	InCombatLockdown = function() return false end
end)
local Matrix = dofile("Tools/offline/matrix.lua")
local db = ns.db
db.handleBuffs, db.buffEnding = true, true
-- (The mage's armors, UI/CooldownMissing.lua's set: three names are enough.)
local NAMES = { [168] = "Frost Armor", [7302] = "Ice Armor", [6117] = "Mage Armor" }
C_Spell.GetSpellName = function(id) return NAMES[id] end
ns.BumpSettings()
for _, entry in ipairs(ns.lazySettingsPages) do
	if entry.name == "HUD:buffs" then entry.Make("buffgroupsmatrix") end
end
local P = ns.showPages["HUD:buffs"]
P.OpenLine("buffending")
P.MakeAll()
local yours
local function Find(frame, depth)
	if frame.rows and frame.held then yours = frame end
	if depth < 30 then for _, child in ipairs({ frame:GetChildren() }) do Find(child, depth + 1) end end
end
Find(P.content, 0)
assert(yours, "the list")
local function Press(button)
	button:GetScript("OnClick")(button)
	P.Paint()
end
local function Any(name)
	local own = db.buffEndingOwn[name]
	local out = {}
	for _, each in ipairs(own and own.any or {}) do out[#out + 1] = each:match("^%a+"):lower() end
	table.sort(out)
	return #out > 0 and table.concat(out, "+") or "none"
end
local HELD = { none = nil, mage = { "Mage Armor" }, both = { "Ice Armor", "Mage Armor" } }
local cells = Matrix.Run({
	name = "buff-groups", fixed = { client = client },
	-- (first: Frost Armor's row, on or off, and what its group holds. second: a row of another buff's with Mage Armor in its group too.)
	dims = { { "first", { "on", "off" } }, { "holds", { "none", "mage", "both" } }, { "second", { "none", "on", "off" } },
		{ "add", { "ice", "mage" } } },
	cell = function(c)
		db.buffEndingAlways = (c.first == "on" and "Frost Armor, " or "") .. (c.second == "on" and "Renew" or "")
		db.buffEndingNever = (c.first == "off" and "Frost Armor, " or "") .. (c.second == "off" and "Renew" or "")
		db.buffEndingOwn = { ["frost armor"] = { under = 30, any = HELD[c.holds] },
			renew = c.second ~= "none" and { under = 30, any = { "Mage Armor" } } or nil }
		ns.BumpSettings()
		P.kit.Refresh() P.Layout() P.Paint()
		if not yours.box:IsVisible() then Press(yours.adder) end
		yours.box:SetText(c.add == "ice" and "Ice Armor" or "Mage Armor")
		Press(yours.add)
		-- (Which of two groups lost it wasn't always the same one: how many still have it.)
		local groups = 0
		for _, lead in ipairs({ "frost armor", "renew" }) do if Any(lead):find(c.add) then groups = groups + 1 end end
		return ("still in %d groups; comes with %s"):format(groups, Any(c.add == "ice" and "ice armor" or "mage armor"))
	end,
	expect = function(c)
		-- (Ice Armor's others: Frost Armor has a row; Mage Armor is free only with no other group holding it. Mage Armor's: Ice Armor,
		-- unless Frost Armor's group has it.)
		local free
		if c.add == "ice" then free = c.holds == "none" and c.second == "none" and "mage" or "none"
		else free = c.holds == "both" and "none" or "ice" end
		return "still in 0 groups; comes with " .. free
	end,
})
if (cells.fails or 0) > 0 then os.exit(1) end
