-- The Minimap page's Show in rows have an Edit button (offline, Lua 5.1 via
-- Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/minimapruleedit.lua < /dev/null
-- 2026-11-29 Nearby Dots (and Tracking under Keep open) showed Combat and
-- Location but no Edit: ns.GRID_PLACE_COMBAT_LAYOUT had no edit column.
-- Builds each row as the page does (ns.ShowTable, that layout), both
-- clients, finds its Edit button and clicks it: the rule editor opens on
-- that row. PASS or FAIL per check.
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The rows' Edit buttons: buttons with an icon and an OnClick, under parent.
local function FindEdits(frame, found)
	found = found or {}
	for _, child in ipairs({ frame:GetChildren() }) do
		if child.icon and child.GetScript and child:GetScript("OnClick") then found[#found + 1] = child end
		FindEdits(child, found)
	end
	return found
end

for _, client in ipairs({ "forever", "retail" }) do
	print("== " .. client)
	CinematicDB = nil -- luacheck: ignore 111 (each client a fresh install: the rules cleared above stay otherwise)
	local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
	Check("layout has the Edit column", ns.GRID_PLACE_COMBAT_LAYOUT.edit == true)
	-- (Tracking and Reveal start with a rule since 2026-12-01, "... not taxi":
	-- Edit then puts it back in the dropdowns, if it can. Cleared here, as a
	-- player's without one, so Edit opens the editor.)
	for _, row in ipairs({ { ns.MINIMAP_DOTS_ROW, "Nearby Dots" }, { ns.MINIMAP_TRACKING_ROW, "Tracking" },
		{ ns.MINIMAP_REVEAL_ROW, "Reveal" } }) do
		Check(row[2] .. ": its default rule", ns.db.frameRules[row[1]] == ns.RULE_DEFAULTS[row[1]],
			ns.db.frameRules[row[1]])
		ns.db.frameRules[row[1]] = ""
		local content = CreateFrame("Frame", nil, UIParent)
		local top = CreateFrame("Frame", nil, content)
		local ok, err = pcall(ns.ShowTable, content, top, {
			opts = { anyFight = true }, underHeader = true, layout = ns.GRID_PLACE_COMBAT_LAYOUT,
			labelWidth = 200, { key = row[1], label = row[2] },
		})
		Check(row[2] .. ": row built", ok, err)
		local edits = FindEdits(content)
		Check(row[2] .. ": one Edit button", #edits == 1, #edits)
		if edits[1] then
			local opened
			local open = ns.OpenRuleEditor
			ns.OpenRuleEditor = function(target) opened = target end
			ok, err = pcall(edits[1]:GetScript("OnClick"), edits[1])
			ns.OpenRuleEditor = open
			Check(row[2] .. ": Edit opens the rule editor", ok and opened ~= nil, err)
			local label = opened and (type(opened.label) == "function" and opened.label() or opened.label)
			Check(row[2] .. ": on its own row", label == row[2], label)
		end
	end
end

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
