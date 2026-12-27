-- Service NPCs' icons: the game's cut-out art where the client has it, else the icon there was before (offline, Lua 5.1):
--   python -I Tools/offline/run.py Tools/offline/serviceicons.lua [forever|retail] < /dev/null
-- Every title, three clients: all the art, none of it (the icons of 2026-12-26 to the letter), half of it. The art asked
-- about once, not once a plate; a wide icon never stretched; an auctioneer with a title its own coins, by the Bank tick.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end
local T, C, I, CROP = "Interface\\Minimap\\Tracking\\", "Interface\\Cursor\\", "Interface\\Icons\\", ":0:0:64:64:5:59:5:59"
-- { title, its cut-out, the icon before, cropped }
local TITLES = {
	{ "Repair Vendor", "Crosshair_Repair_128", T .. "Repair" },
	{ "Mage Trainer", nil, T .. "Class" },
	{ "Gryphon Master", "Crosshair_Taxi_128", T .. "FlightMaster" },
	{ "Innkeeper", "Crosshair_Innkeeper_128", T .. "Innkeeper" },
	{ "Banker", "Crosshair_LootAll_128", T .. "Banker" },
	{ "Stable Master", "Crosshair_StableMaster_128", T .. "StableMaster" },
	{ "Bread Merchant", "Crosshair_Buy_128", C .. "Buy" },
	{ "Alchemy Trainer", "Mobile-Alchemy", I .. "Trade_Alchemy", true },
	{ "Blacksmithing Trainer", "Crosshair_RepairNPC_128", I .. "Trade_BlackSmithing", true },
	{ "Enchanting Trainer", "Crosshair_GearEnchant_128", I .. "Trade_Engraving", true },
	{ "Engineering Trainer", "Mobile-Engineering", I .. "Trade_Engineering", true },
	{ "Herbalism Trainer", "Crosshair_GatherHerbs_128", I .. "Trade_Herbalism", true },
	{ "Inscription Trainer", "Crosshair_WorkOrders_128", I .. "INV_Inscription_Tradeskill01", true },
	{ "Jewelcrafting Trainer", "Mobile-Jewelcrafting", I .. "INV_Misc_Gem_01", true },
	{ "Leatherworking Trainer", "Mobile-Leatherworking", I .. "Trade_LeatherWorking", true },
	{ "Mining Trainer", "Crosshair_Mine_128", I .. "Trade_Mining", true },
	{ "Skinning Trainer", "Crosshair_Skin_128", I .. "INV_Misc_Pelt_Wolf_01", true },
	{ "Tailoring Trainer", "Mobile-Tailoring", I .. "Trade_Tailoring", true },
	{ "Fishing Trainer", "Crosshair_Fishing_128", I .. "Trade_Fishing", true },
	{ "Cooking Trainer", "Mobile-Cooking", I .. "INV_Misc_Food_15", true },
	{ "First Aid Trainer", "Mobile-FirstAid", I .. "Spell_Holy_SealOfSacrifice", true },
	{ "Archaeology Trainer", "Mobile-Archaeology", I .. "Trade_Archaeology", true },
}

local function Run(label, Has)
	local asks = 0
	local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
		C_Texture = C_Texture or {}
	end)
	C_Texture.GetAtlasInfo = function(name)
		asks = asks + 1
		return Has(name) and { width = 128, height = 128 } or nil
	end
	local db = ns.db
	db.handleNames, db["tabOn:Nameplates:NamesService"], db.nameServiceIcons, db.nameServiceClassOnly = true, true, true, false
	for _, kind in ipairs(ns.SERVICE_KINDS) do db["nameService" .. kind.key] = true end
	ns.ServiceKindsChanged()
	local px, wrong = ns.ServiceIconPx(), {}
	for _, each in ipairs(TITLES) do
		local want = each[2] and Has(each[2]) and ("|A:%s:%d:%d|a"):format((each[2]:gsub("_128$", "_48")), px, px)
			or ("|T%s:%d:%d%s|t"):format(each[3], px, px, each[4] and CROP or "")
		local got = ns.ServiceTitleIcon("<" .. each[1] .. ">")
		if got ~= want then wrong[#wrong + 1] = ("%s: %s, not %s"):format(each[1], tostring(got), want) end
	end
	Check(label .. ": every title its icon", #wrong == 0, #wrong > 0 and table.concat(wrong, "; ") or #TITLES)
	Check(label .. ": a titled auctioneer its coins", ns.ServiceTitleIcon("<Auctioneer>") == ("|T%sAuctioneer:%d:%d|t"):format(T, px, px),
		ns.ServiceTitleIcon("<Auctioneer>"))
	Check(label .. ": other titles, none", ns.ServiceTitleIcon("<Champion of the Light>") == nil)
	db.nameServiceBank = false
	ns.ServiceKindsChanged()
	Check(label .. ": Bank unticked: no icon for either", not ns.ServiceTitleIcon("<Auctioneer>") and not ns.ServiceTitleIcon("<Banker>"))
	db.nameServiceBank = true
	local before = asks
	for _ = 1, 3 do
		ns.ServiceKindsChanged()
		for _, each in ipairs(TITLES) do ns.ServiceTitleIcon("<" .. each[1] .. ">") end
	end
	Check(label .. ": the client asked once, not again", asks == before, asks .. " asks in all")
	return ns
end

local function Plain(name) return not name:find("^Cursor ") and (name:find("^Crosshair_") or name:find("^Mobile%-")) and true or false end
local all = Run(client .. ", all the art", Plain)
-- (The 48 px drawing up to 48, the 128 px one over it.)
for _, each in ipairs({ { 26, "_48:26:26|a" }, { 48, "_48:48:48|a" }, { 49, "_128:49:49|a" } }) do
	local got = all.ServiceKindIcon("Vendor", each[1], true)
	Check(("%s: at %d px"):format(client, each[1]), got == "|A:Crosshair_Buy" .. each[2], got)
end
Run(client .. ", none of it", function() return false end)
Run(client .. ", the painted ones alone", function(name) return name:find("^Mobile%-") and not name:find("Blacksmith") and not name:find("Herbal")
	and not name:find("Mining") and not name:find("Fishing") and true or false end)

-- The other spellings, and a wide one.
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function() C_Texture = C_Texture or {} end)
C_Texture.GetAtlasInfo = function(name)
	return (name == "Cursor Crosshair_Buy_128" or name == "Mobile-Enginnering") and { width = 100, height = 50 } or nil
end
ns.db.nameServiceIcons = true
Check("the game's other spelling is found, a wide one keeps its shape", ns.ServiceKindIcon("Vendor", 20, true) == "|A:Cursor Crosshair_Buy_128:10:20|a",
	ns.ServiceKindIcon("Vendor", 20, true))
ns.db.nameServiceProfession = true
ns.ServiceKindsChanged()
Check("the game's misspelled Engineering too", tostring(ns.ServiceTitleIcon("<Engineering Trainer>")):find("Enginnering", 1, true) ~= nil)
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
