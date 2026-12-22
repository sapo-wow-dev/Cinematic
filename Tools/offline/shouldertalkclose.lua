-- The Shoulder Cam's held close of the game's NPC windows (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/shouldertalkclose.lua <forever|retail>
-- A player's error, 2026-12-07: ShoulderCam.lua:1213 attempt to call a nil
-- value, [C] 'CloseBankFrame', from HeldClose (the bank's X, covered). WoW
-- Forever has only C_Bank.CloseBankFrame; the code called the global. Known
-- error shoulder-talk-close-global-gone. Checked through
-- ns.ShoulderGameTalkCall: the namespace's call when there, the global when
-- only that, nothing (no error) when neither. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local Call = ns.ShoulderGameTalkCall
Check(Call ~= nil, "ns.ShoulderGameTalkCall found")
if not Call then return print("1 FAILED") end

-- Forever: the bank's and stables' closes only in their namespaces.
local function BankClose() end
local function StableClose() end
rawset(_G, "C_Bank", { CloseBankFrame = BankClose })
rawset(_G, "C_StableInfo", { ClosePetStables = StableClose })
Check(Call("BankFrame") == BankClose, "Forever's bank: C_Bank.CloseBankFrame (the global's not there)")
Check(Call("StableFrame") == StableClose, "Forever's stables: C_StableInfo.ClosePetStables")

-- An older client: only the global.
local function OldBankClose() end
rawset(_G, "C_Bank", { })
rawset(_G, "CloseBankFrame", OldBankClose)
Check(Call("BankFrame") == OldBankClose, "the global CloseBankFrame when C_Bank has none")
-- Both: the namespace's.
rawset(_G, "C_Bank", { CloseBankFrame = BankClose })
Check(Call("BankFrame") == BankClose, "both there: the namespace's first")

-- Neither (the stand-in's stubs aren't functions): nil, no error, for every window.
rawset(_G, "C_Bank", nil)
rawset(_G, "CloseBankFrame", nil)
Check(Call("BankFrame") == nil, "neither: no close call (the window left to the game's Escape)")
local okAll, err = pcall(function()
	for _, name in ipairs({ "GossipFrame", "QuestFrame", "MerchantFrame", "ClassTrainerFrame", "BankFrame",
		"GuildBankFrame", "TaxiFrame", "FlightMapFrame", "MailFrame", "AuctionHouseFrame", "AuctionFrame",
		"PetStableFrame", "StableFrame" }) do
		local call = Call(name)
		assert(call == nil or type(call) == "function", name)
	end
end)
Check(okAll, "every window's lookup runs without an error: " .. tostring(err or "ok"))

-- No bare global call of a moved close left in the addon's code.
local bare = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line:find("%.lua$") and not line:find("^#") then
		local f = io.open((line:gsub("\\", "/")), "r")
		if f then
			local n = 0
			for code in f:lines() do
				n = n + 1
				code = code:gsub("%-%-.*$", "")
				for _, name in ipairs({ "CloseBankFrame", "ClosePetStables" }) do
					local at = code:find(name .. "%s*%(")
					if at and not code:sub(at - 1, at - 1):find("[%.%w\"]") then bare[#bare + 1] = line .. ":" .. n end
				end
			end
			f:close()
		end
	end
end
Check(#bare == 0, "no bare CloseBankFrame()/ClosePetStables() in the addon: " .. table.concat(bare, ", "))

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
