-- Range Vision's page: a color picked is the one its look draws in (the audit kit's matrix; card
-- Tools/audits/2026-12-29-range-in-color.md):
--   python -I Tools/offline/run.py Tools/offline/rangecolormatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rangecolormatrix.lua forever --base <ref>
-- look: a Click's line or ring, the Distance, or brackets (which draw in one color whatever their When). when: its When. Each
-- cell: which of the row's two colors the page's first color line writes, and whether that line then shows the color picked.
-- (What each look draws with: DrawClickOne in Visions/RangeLooks.lua, the Distance's line in Visions/RangeMarks.lua.)
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local out = "Tools/style-lab/out/rangecolormatrix-" .. client .. "-" .. (os.getenv("MATRIX_NOPINS") or "0") .. ".json"
local Matrix = dofile("Tools/offline/matrix.lua")
local result
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, L = ns.GetDB(), ns.L
	local NAME = { [116] = "Frostbolt" }
	GetActionInfo = function(n) if n == 1 then return "spell", 116 end end
	C_Spell = setmetatable({ GetSpellInfo = function(id) return NAME[id] and { name = NAME[id], maxRange = 30, minRange = 0 } end,
		GetSpellName = function(id) return NAME[id] end, IsSpellHarmful = function(id) return NAME[id] ~= nil end,
		IsSpellHelpful = function() return false end, GetSpellTexture = function(id) return 1000 + id end }, { __index = C_Spell })
	db.handleRangeHint = true
	wow.Fire("ACTIONBAR_SLOT_CHANGED")
	wow.Fire("SPELLS_CHANGED")
	ns.OpenOptions("Range Vision")
	Flush(SettingsPanel, 0.6)
	IsShiftKeyDown, IsControlKeyDown = function() return false end, function() return false end
	local R = ns.rangePage
	local PLACE = { ["click line"] = { "Click", "tracer" }, ["click ring"] = { "Click", "ring" }, distance = { "Plate", "yards" },
		brackets = { "Plate", "brackets" } }
	local function Line(...)
		for _, label in ipairs({ ... }) do
			for _, card in ipairs(R.P.cards) do
				for _, row in ipairs(card.lines) do
					if row.label == L[label] and row:IsShown() and card.frame:IsShown() then return row end
				end
			end
		end
	end
	result = Matrix.Run({
		name = "range-in-color",
		fixed = { client = client },
		dims = { { "look", { "click line", "click ring", "distance", "brackets" } },
			{ "when", { "in", "out", "arrive", "leave", "pressin", "pressout", "always", "any" } } },
		cell = function(c)
			local place, look = PLACE[c.look][1], PLACE[c.look][2]
			local click = place == "Click"
			if click and not (c.when == "in" or c.when == "out" or c.when == "any") or not click and c.when == "any" then return "no such When" end
			db.rangeOffClick, db.rangeOffPlate = false, false
			db[ns.RANGE_ROW_CHOICE[place]], db["rangePlaceWhen" .. place] = look, c.when
			R.Go(place)
			R.SetTab("Look")
			local line = Line("Color", "Out of range color")
			if not line then return "no color line" end
			local was = {}
			for key, value in pairs(db) do was[key] = value end
			-- (The third dot: neither color's default.)
			line.button.dots[3]:Click()
			local inside, outside = false, false
			for key, value in pairs(db) do
				if was[key] ~= value and type(key) == "string" and type(value) == "number" then
					if key:find("[Ii]n[RGB]$") then inside = true elseif key:find("[RGBrgb]$") then outside = true end
				end
			end
			for key in pairs(db) do if was[key] == nil then db[key] = nil else db[key] = was[key] end end
			return inside and (outside and "both" or "in range color") or outside and "out of range color" or "nothing"
		end,
		expect = function(c)
			local click = c.look:find("click")
			if click and not (c.when == "in" or c.when == "out" or c.when == "any") or not click and c.when == "any" then return "no such When" end
			-- (The Distance's group opens on its closest range, whatever its When, since 2027-01-02.)
			if c.look == "distance" or c.look ~= "brackets" and (c.when == "in" or c.when == "arrive" or c.when == "pressin") then return "in range color" end
			return "out of range color"
		end,
	})
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "list,only=range vision")
os.remove(out)
os.exit(result and (result.fails or 0) == 0 and 0 or 1)
