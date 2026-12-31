-- The show/hide keys of the game's cooldown rows with EllesmereUI's cooldown manager (Frames.lua Forced; fix card
-- Tools/audits/2026-12-31-eui-cooldown-keys.md; B347):
--   python -I Tools/offline/run.py Tools/offline/euicdkeysmatrix.lua [forever|retail] < /dev/null
-- The rule: Essential's key takes Utility, Buffs and Bars along as without EllesmereUI, unless they follow a row you
-- picked; a row's own key wins over Essential's, and Essential's over EllesmereUI's row's.
-- key: the row whose key was pressed. eui: EllesmereUI's row's key pressed too. own: Utility nothing saved, its own
-- ticks, or set to follow the player frame. Each cell: Essential, Utility and Buffs (their viewers): hide, show or -.
-- luacheck: ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local loaded = {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
end)
local db = ns.db
local EUI = "addon:euiCooldowns"
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer" }
local function Run(up)
	dofile("Tools/offline/matrix.lua").Run({
		name = "eui-cd-keys-" .. (up and "loaded" or "without"),
		fixed = { client = client },
		dims = { { "key", { "none", "essential", "utility", "player" } }, { "eui", { "no", "show" } }, { "own", { "unset", "ticks", "player" } } },
		cell = function(c)
			for _, list in ipairs({ "cineShow", "combatShow", "frameRules", "rowFollow", "frameForce", "frameForceAt" }) do db[list] = {} end
			if c.own == "ticks" then db.combatShow.cooldownsutility = true
			elseif c.own == "player" then db.rowFollow.cooldownsutility = "player" end
			ns.BumpSettings()
			if c.key ~= "none" then
				db.frameForce[c.key == "essential" and "cooldowns" or c.key == "utility" and "cooldownsutility" or "player"] = "hide"
			end
			if c.eui == "show" then db.frameForce[EUI] = "show" end
			ns.RefreshFrameForce()
			local out = {}
			for i, name in ipairs(VIEWERS) do out[i] = ns.FrameForced({ name = name }) or "-" end
			return table.concat(out, " ")
		end,
		expect = function(c)
			local lead = up and c.eui == "show" and "show" or "-"
			local essential = c.key == "essential" and "hide" or lead
			local utility = c.key == "utility" and "hide" or c.own == "player" and (c.key == "player" and "hide" or "-") or essential
			return essential .. " " .. utility .. " " .. essential
		end,
	})
end
Run(false)
loaded.EllesmereUI, loaded.EllesmereUICooldownManager = true, true
wow.Fire("ADDON_LOADED", "EllesmereUICooldownManager")
Run(true)
