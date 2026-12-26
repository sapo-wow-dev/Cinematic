-- Service NPCs' Kinds on the Nameplates & Names page, both copies (names and nameplates), offline, Lua 5.1:
--   python -I Tools/offline/run.py Tools/offline/servicekindskit.lua [forever|retail] < /dev/null
-- They were a dropdown of ticks with an in-game test this rehearsed (/cine debug servicekinds) till the page became one
-- list of lines (2026-12-26): now chips, UI/ShowHeads.lua's Kinds. Each copy: /cine find lands on it, a chip a kind, a click
-- saves the kind's own key and is told to the plates, and clicked back it's as it was; Your class only is there while Trainers
-- is ticked; nothing of the other copy moves.
-- luacheck: push ignore 111 112 113 121 122 143 212 431
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
local told, Changed = 0, ns.ServiceKindsChanged
ns.ServiceKindsChanged = function(...) told = told + 1 return Changed(...) end

local COPIES = { { "nameService", "Names" }, { "plateService", "Nameplates" } }
local function Kinds()
	local out = {}
	for _, copy in ipairs(COPIES) do
		for _, kind in ipairs(ns.SERVICE_KINDS) do out[copy[1] .. kind.key] = ns.db[copy[1] .. kind.key] or false end
		out[copy[1] .. "ClassOnly"] = ns.db[copy[1] .. "ClassOnly"] or false
	end
	return out
end
-- What differs, by name: "" for nothing.
local function Moved(from)
	local out = {}
	for key, value in pairs(Kinds()) do if from[key] ~= value then out[#out + 1] = key end end
	table.sort(out)
	return table.concat(out, ", ")
end

local before = Kinds()
for _, copy in ipairs(COPIES) do
	local prefix, where = copy[1], copy[2]
	Check(where .. ": /cine find lands on the kinds", ns.OpenSettingByKey(prefix .. "Vendor") == ns.L["Vendors"])
	local P = ns.showPages and ns.showPages["Nameplates"]
	local function Chip(key) return P and P.controls[prefix .. key] end
	-- (What it shows is there only while its line isn't Never, as Nameplates' is to start.)
	local line = P and P.lineOf[(prefix == "nameService" and "name:" or "plate:") .. "ServiceNPCs"]
	if line then
		ns.ShowRow.SetAlways(line.row)
		P.Layout()
	end
	Check(where .. ": its Kinds are on screen", Chip("Vendor") and Chip("Vendor"):GetParent():IsShown() and true or false)
	local missing, wrong, clicked = {}, {}, 0
	for _, kind in ipairs(ns.SERVICE_KINDS) do
		local key, chip = prefix .. kind.key, Chip(kind.key)
		if not chip then
			-- (Quest givers: only where the game or Questie can say who has one.)
			if kind.key ~= "Quest" then missing[#missing + 1] = kind.key end
		else
			local click = chip:GetScript("OnClick")
			local was, all, tell = ns.db[key] or false, Kinds(), told
			click(chip, "LeftButton")
			if (ns.db[key] or false) == was or Moved(all) ~= key or told == tell then wrong[#wrong + 1] = key .. " moved " .. Moved(all) end
			click(chip, "LeftButton")
			if (ns.db[key] or false) ~= was or Moved(all) ~= "" then wrong[#wrong + 1] = key .. " not back" end
			clicked = clicked + 1
		end
	end
	Check(where .. ": a chip a kind", #missing == 0 and clicked >= 5, #missing > 0 and table.concat(missing, ", ") or clicked)
	Check(where .. ": each saves its own kind, tells the plates, and back", #wrong == 0, wrong[1])

	local trainer, only = Chip("Trainer"), Chip("ClassOnly")
	Check(where .. ": Your class only is a chip too", trainer ~= nil and only ~= nil)
	if trainer and only then
		local was = ns.db[prefix .. "Trainer"]
		for _, on in ipairs({ true, false }) do
			ns.db[prefix .. "Trainer"] = not on
			trainer:GetScript("OnClick")(trainer, "LeftButton")
			Check(("%s: Trainers ticked %s: saved, Your class only %s"):format(where, tostring(on), on and "there" or "gone"),
				(ns.db[prefix .. "Trainer"] or false) == on and (only:IsShown() and true or false) == on)
		end
		ns.db[prefix .. "Trainer"] = was
	end
end
Check("every kind as it was", Moved(before) == "", Moved(before))
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
