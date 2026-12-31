-- The game's cooldown rows with EllesmereUI's cooldown manager, whose icons sit in the
-- game's viewers (Support/EllesmereUI.lua, FollowItsRow; fix card
-- Tools/audits/2026-12-31-eui-cooldown-rows.md; B346):
--   python -I Tools/offline/run.py Tools/offline/euicdrowsmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/euicdrowsmatrix.lua forever --base <ref>
-- Each cell: whether Essential and Utility show in a fight: always, by a rule, in combat, or no.
-- The rule: with it loaded, a row with nothing saved shows as EllesmereUI's row does;
-- one with its own keeps it, Utility then goes by Essential's; without it, as ever.
local client = arg and arg[1] or "forever"
local loaded = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
	-- luacheck: pop
end)
local db = ns.db
local EUI = "addon:euiCooldowns"
local LISTS = { "cineShow", "combatShow", "enemyShow", "frameRules", "rowFollow", "addonFrames" }

local function Shows(key)
	if ns.RuleTest(key) then return "rule" end
	if ns.IsCineShowOn(key) then return "always" end
	-- (With an enemy targeted: a default of EllesmereUI's row that a row with its own mustn't get.)
	return (ns.IsCombatShowOn(key) and "combat" or "no") .. (ns.IsEnemyShowOn(key) and "+enemy" or "")
end
local function Own(key, how)
	if how == "on" then db.combatShow[key] = true
	elseif how == "off" then db.combatShow[key] = false
	elseif how == "rule" then db.frameRules[key] = "combat and raid" end
end
local OWN = { on = "combat", off = "no", rule = "rule" }
-- What EllesmereUI's row says, for one going by it.
local ROW = { default = "combat+enemy", off = "no+enemy", always = "always", rule = "rule" }

local function Run(up)
	local Matrix = dofile("Tools/offline/matrix.lua")
	return Matrix.Run({
		name = "eui-cd-rows-" .. (up and "loaded" or "without"),
		fixed = { client = client },
		dims = {
			{ "row", { "default", "off", "always", "rule", "followsours" } }, -- (EllesmereUI's row)
			{ "essential", { "unset", "on", "off", "rule" } },
			{ "utility", { "unset", "on", "off", "rule" } },
		},
		cell = function(c)
			for _, list in ipairs(LISTS) do db[list] = {} end
			if c.row == "off" then db.combatShow[EUI] = false
			elseif c.row == "always" then db.addonFrames.euiCooldowns = false
			elseif c.row == "rule" then db.frameRules[EUI] = "combat and raid"
			elseif c.row == "followsours" then db.rowFollow[EUI] = "cooldowns" end
			if c.row ~= "always" then db.addonFrames.euiCooldowns = true end
			Own("cooldowns", c.essential)
			Own("cooldownsutility", c.utility)
			ns.BumpSettings()
			return Shows("cooldowns") .. " " .. Shows("cooldownsutility")
		end,
		expect = function(c)
			local essential = OWN[c.essential]
			local lead = up and c.row ~= "followsours" and ROW[c.row] or "no"
			local first = essential or lead
			-- (Utility going by Essential takes its ticks, not its rule, as before.)
			local utility = OWN[c.utility]
			if not utility then
				if essential then utility = essential == "rule" and "no" or essential else utility = lead end
			end
			return first .. " " .. utility
		end,
	})
end
Run(false)
loaded.EllesmereUI, loaded.EllesmereUICooldownManager = true, true
wow.Fire("ADDON_LOADED", "EllesmereUICooldownManager")
Run(true)
