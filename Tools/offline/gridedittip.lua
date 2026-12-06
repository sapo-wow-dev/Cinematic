-- A grid row's edit button tip, with a rule (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/gridedittip.lua < /dev/null
-- 2026-12-06 hovering it with a rule the dropdowns can read raised
-- "GridRows.lua:639: bad argument #1 to '?' (string expected, got table)":
-- the tip formatted ns.ReadGridRule's second answer as its why not, and that
-- answer is the ticked fields when the rule reads. Tools/errors/known.lua:
-- grid-edit-tip-ticks-as-why. Hovers the real button with a rule that reads,
-- one that doesn't and none, both clients. PASS or FAIL per check.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

for _, client in ipairs({ "forever", "retail" }) do
	print("== " .. client)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	local L = ns.L
	local db = ns.GetDB()
	db.frameRules = db.frameRules or {}
	local KEY = "gridEditTipTest"
	local kit = { controls = {}, Tooltip = function() end, Refresh = function() end }
	local row = ns.GridRow(kit, UIParent, 0, { always = false, groups = { 1 }, edit = true }, {
		menus = { { { "World", function() return true end, function() end } } },
		rule = { key = function() return KEY end, label = function() return "Test" end,
			grid = { world = true, city = true }, words = function() return { "world" } end },
	})
	local edit
	for _, child in ipairs({ row:GetChildren() }) do
		if child.icon then edit = child end
	end
	Check("edit button found", edit ~= nil)
	local lines = {}
	local addLine = GameTooltip.AddLine
	GameTooltip.AddLine = function(self, text, ...) -- luacheck: ignore 122
		lines[#lines + 1] = text
		if addLine then return addLine(self, text, ...) end
	end
	local function Hover(rule)
		db.frameRules[KEY] = rule
		row:SetEnabled(true)
		for i = #lines, 1, -1 do lines[i] = nil end
		local ok, err = pcall(edit:GetScript("OnEnter"), edit)
		return ok, err, table.concat(lines, " | ")
	end
	local ok, err, text = Hover("world or city")
	Check("rule that reads: no error", ok, err)
	Check("rule that reads: puts back", text:find(L["Puts the rule's words back in the dropdowns."], 1, true) ~= nil, text)
	ok, err, text = Hover("world and city")
	Check("rule that doesn't read: no error", ok, err)
	Check("rule that doesn't read: says why", text:find(L["the dropdowns only join with OR"], 1, true) ~= nil, text)
	ok, err = Hover(nil)
	Check("no rule: no error", ok, err)
	GameTooltip.AddLine = addLine -- luacheck: ignore 122
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
