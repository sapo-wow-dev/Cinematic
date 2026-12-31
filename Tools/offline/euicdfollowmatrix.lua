-- The Cooldown Manager page with EllesmereUI's cooldown manager, whose row the game's rows follow till set: Follow a
-- row > None, and a bar brought back to the rest (Frames.lua SetRowLeader, Style/CooldownPage.lua Join; fix card
-- Tools/audits/2026-12-31-eui-cooldown-page.md; B348, B349):
--   python -I Tools/offline/run.py Tools/offline/euicdfollowmatrix.lua [forever|retail] < /dev/null
-- row: EllesmereUI's row (as it starts, In combat off, Always, a rule). Each cell of eui-cd-follow: whether Essential and
-- Utility show in a fight, and whether Essential follows. do: None picked once, twice, or after Essential was set to follow
-- the player frame, or EllesmereUI's row picked again. Of eui-cd-join: Utility with its own ticks, a rule or
-- a row to follow, brought in (Own > its chip): the two, and whether the page counts Utility as going along.
-- Of eui-cd-choices: each bar's Follow a row menu lists EllesmereUI's row.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local Kit = dofile("Tools/offline/checkkit.lua")
local loaded = { EllesmereUI = true, EllesmereUICooldownManager = true }
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
end)
wow.Fire("ADDON_LOADED", "EllesmereUICooldownManager")
local db = ns.db
local EUI = "addon:euiCooldowns"
local LISTS = { "cineShow", "combatShow", "enemyShow", "friendlyShow", "bgShow", "worldShow", "cityShow", "groupShow",
	"instanceShow", "quietShow", "camShow", "calmShow", "frameRules", "rowFollow", "rowHiddenAlpha", "addonFrames" }
local function Shows(key)
	local at = ns.FollowKey(key)
	local rule = db.frameRules[at]
	if type(rule) == "string" and rule:find("%S") then return "rule" end
	if ns.IsCineShowOn(key) then return "always" end
	return (ns.IsCombatShowOn(key) and "combat" or "no") .. (ns.IsEnemyShowOn(key) and "+enemy" or "")
end
local function Start(row)
	for _, list in ipairs(LISTS) do db[list] = {} end
	db.addonFrames.euiCooldowns = row ~= "always"
	if row == "off" then db.combatShow[EUI] = false
	elseif row == "rule" then db.frameRules[EUI] = "combat and raid" end
	ns.BumpSettings()
end
local function Set(key, leader)
	ns.SetRowLeader(key, leader)
	ns.BumpSettings()
end
local ROW = { default = "combat+enemy", off = "no+enemy", always = "always", rule = "rule" }
local ROWS = { "row", { "default", "off", "always", "rule" } }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "eui-cd-follow",
	fixed = { client = client },
	dims = { ROWS, { "does", { "once", "twice", "other", "back" } } },
	cell = function(c)
		Start(c.row)
		if c.does == "other" then Set("cooldowns", "player") end
		Set("cooldowns", nil)
		if c.does == "twice" then Set("cooldowns", nil) end
		if c.does == "back" then Set("cooldowns", EUI) end
		return Shows("cooldowns") .. " " .. (ns.RowLeader("cooldowns") or "own")
	end,
	expect = function(c) return ROW[c.row] .. " " .. (c.does == "back" and EUI or "own") end,
})
local P = ns.cooldownPage
if P and P.Join then
	Matrix.Run({
		name = "eui-cd-choices",
		fixed = { client = client },
		dims = { { "bar", { "cooldowns", "cooldownsutility", "cooldownsbuffs", "cooldownsbars" } } },
		cell = function(c)
			Start("default")
			local n, listed = 0, false
			for _, choice in ipairs(Kit.Upvalue(Kit.Upvalue(P.ShowWords, "ShowRow")(c.bar).RuleTarget, "choices")) do
				n, listed = n + 1, listed or choice[1] == EUI
			end
			return n .. (listed and " with it" or " without it")
		end,
		pins = { { "", "5 with it" } },
	})
	Matrix.Run({
		name = "eui-cd-join",
		fixed = { client = client },
		dims = { ROWS, { "utility", { "ticks", "always", "rule", "follows" } }, { "essential", { "unset", "own" } } },
		cell = function(c)
			Start(c.row)
			if c.utility == "ticks" then db.cineShow.cooldownsutility, db.cityShow.cooldownsutility = false, true
			elseif c.utility == "always" then db.cineShow.cooldownsutility = true
			elseif c.utility == "rule" then db.frameRules.cooldownsutility = "mounted"
			else db.rowFollow.cooldownsutility = "player" end
			if c.essential == "own" then db.cineShow.cooldowns, db.combatShow.cooldowns = false, true end
			ns.BumpSettings()
			P.Join("cooldownsutility")
			ns.BumpSettings()
			local _, own = P.Together()
			local apart = false
			for _, tab in ipairs(own) do if tab == "utility" then apart = true end end
			return Shows("cooldowns") .. " " .. Shows("cooldownsutility") .. (apart and " apart" or " together")
		end,
		expect = function(c)
			local both = c.essential == "own" and "combat" or ROW[c.row]
			return both .. " " .. both .. " together"
		end,
	})
else
	print("FAIL the page's Join is there")
end
