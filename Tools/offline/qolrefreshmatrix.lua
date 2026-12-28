-- What a profile switch, a helper's own switch and Hunter helpers' switch put
-- back at once (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-11-25-qol-refresh.md):
--   python -I Tools/offline/run.py Tools/offline/qolrefreshmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/qolrefreshmatrix.lua forever --base <ref>
-- The change: a profile loading (its settings changed: ns.SettingsChanged),
-- the item's own switch clicked on Settings > Quality of Life (own; Graphics+ and
-- Fill have none there), Hunter helpers' switch clicked.
-- What's asked: Graphics+ applied again, the XP bar's "(N left)", the
-- inspect Talents buttons, the talent calculator link, the dressing room by
-- the auction house, an open vendor's Fill buttons. Each cell: refreshed (the
-- feature's refresh ran) or not.
-- The rule (page off = every setting on it off, at once): each refresh runs
-- for the switches it's under and for a profile; a switch it isn't under
-- leaves it alone. The Hunter page is only on Classic clients (no page on
-- retail).
local client = arg and arg[1] or "forever"
-- (Quality of Life loaded: a new install starts without it since 2026-12-09, Modules.lua's OFF_FOR_NEW.
-- A hunter: the Hunter page is made for hunters only since 2026-12-06, Options.lua.)
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	UnitClass = function() return "Hunter", "HUNTER", 3 end -- luacheck: ignore 121
end)
local db = ns.db
ns.SwitchProfileLayout = function() end -- (the stand-in has no Edit Mode)

-- An open vendor, its first item's button counting its reads (the Fill buttons' pass).
local fillReads = 0
-- luacheck: push ignore 111 112 113 121 122
MERCHANT_ITEMS_PER_PAGE = 1
MerchantFrame = wow.CreateFrame("Frame", "MerchantFrame")
MerchantFrame.selectedTab = 1
MerchantFrame:Show()
local item = wow.CreateFrame("Frame", "MerchantItem1")
local button = wow.CreateFrame("Button", "MerchantItem1ItemButton", item)
rawset(button, "GetID", function() fillReads = fillReads + 1; return 1 end)
-- luacheck: pop

local WRAPPED = { graphics = "ApplyGraphicsPlus", xp = "RefreshXpLeft", talentlink = "RefreshTalentLink",
	talentcalc = "RefreshTalentCalc", ahdressup = "RefreshAhDressUp" }
local OWN = { xp = "xpLeft", talentlink = "talentLink", talentcalc = "talentCalc", ahdressup = "ahDressUp" }
local calls = {}
for item_, name in pairs(WRAPPED) do
	local fn = ns[name]
	if fn then
		ns[name] = function(...)
			calls[item_] = (calls[item_] or 0) + 1
			return fn(...)
		end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = client == "retail" and "qol-refresh-retail" or "qol-refresh", -- (each client's own cells on the card)
	fixed = { client = client },
	dims = {
		{ "via", { "profile", "own", "hunter" } },
		{ "item", { "graphics", "xp", "talentlink", "talentcalc", "ahdressup", "fill" } },
	},
	cell = function(c)
		db.handleHunter = true
		for k in pairs(calls) do calls[k] = nil end
		fillReads = 0
		if c.via == "profile" then
			ns.SettingsChanged()
		elseif c.via == "own" then
			ns.OpenOptions("Quality Settings")
			local clicked
			local function Click(sw) sw:GetScript("OnClick")(sw) end -- (the stand-in's Click does nothing)
			for _, card in ipairs(ns.settingsTab.views.qol.P.cards) do
				for _, group in ipairs(card.lines) do
					for _, row in ipairs(group.sub and group.sub.lines or {}) do
						if row.switch and row.switch.settingKey == OWN[c.item] then Click(row.switch) clicked = row.switch end
					end
				end
			end
			if not clicked then return "no row" end
			local ran = (calls[c.item] or 0) > 0
			Click(clicked)
			return ran and "refreshed" or "not"
		else
			if not ns.QolPage("Hunter") then return "no page" end
			ns.FlipPageSwitch("Hunter")
		end
		db.handleHunter = true
		if c.item == "fill" then return fillReads > 0 and "refreshed" or "not" end
		return (calls[c.item] or 0) > 0 and "refreshed" or "not"
	end,
	pins = {
		{ "", "not" },
		{ "via=profile", "refreshed" },
		{ "via=own", "refreshed" },
		{ "via=own item=graphics", "no row" },
		{ "via=own item=fill", "no row" },
		{ "via=hunter item=fill", "refreshed" },
		-- (No Hunter page, and no vendor Fill buttons, on retail; nor the Talents
		-- buttons, the talent calculator link or the AH dressing room there.)
		{ "client=retail item=fill", "not" },
		{ "client=retail item=talentlink", "not" },
		{ "client=retail item=talentcalc", "not" },
		{ "client=retail item=ahdressup", "not" },
		{ "client=retail via=own item=talentlink", "no row" },
		{ "client=retail via=own item=talentcalc", "no row" },
		{ "client=retail via=own item=ahdressup", "no row" },
		{ "client=retail via=own item=fill", "no row" },
		{ "client=retail via=hunter", "no page" },
	},
})
