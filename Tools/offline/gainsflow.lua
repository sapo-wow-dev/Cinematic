-- Dev/GainsFlowProbeTest.lua offline: every event it records, fired once, with
-- a secret among them; its step ends on Done with a verdict.
local fails, lines = 0, {}
local function Check(ok, what) if not ok then fails = fails + 1 end print((ok and "PASS " or "FAIL ") .. what) end

local frame = {}
function frame:RegisterEvent() end
function frame:RegisterUnitEvent() end
function frame:UnregisterAllEvents() frame.off = true end
function frame:SetScript(_, fn) frame.fire = fn end
_G.CreateFrame = function() return frame end
local SECRET = {}
_G.issecretvalue = function(v) return v == SECRET end
local copper, count = 100, 1
_G.GetMoney = function() return copper end
_G.C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end,
	GetContainerItemInfo = function() return { itemID = 2770, stackCount = count } end }
_G.C_Spell = { GetSpellName = function() return "Mining" end }
_G.C_TradeSkillUI = { GetRemainingRecasts = function() return 2 end }
_G.GetNumLootItems = function() return 1 end
_G.GetLootSourceInfo = function() return "GameObject-0-1-2-3-1731-0000ABCD", 2 end
_G.GetLootSlotLink = function() return "|cffffffff|Hitem:2770|h[Copper Ore]|h|r" end

local ns = { Gains = { Read = function(_, text) if text == "mine" then return { kind = "item", name = "Copper Ore", amount = 2 } end end } }
local def
ns.TestKit = { Define = function(d) def = d end }
assert(loadfile("Dev/GainsFlowProbeTest.lua"))("Cinematic", ns)
_G.GetTime = function() return 5 end

local verdict
local r = {
	Log = function(_, line) lines[#lines + 1] = line end,
	Fields = function(_, _, fields) for _, fn in pairs(fields) do fn() end end,
	Verdict = function(_, ok, what) verdict = ok Check(ok, what) end,
	WaitFor = function()
		local function Fire(...) frame.fire(frame, ...) end
		Fire("UNIT_SPELLCAST_START", "player", "guid", 2575)
		Fire("UNIT_SPELLCAST_SUCCEEDED", "player", SECRET, SECRET)
		Fire("LOOT_OPENED", true, false)
		Fire("CHAT_MSG_LOOT", "mine")
		Fire("CHAT_MSG_LOOT", "somebody else's")
		Fire("CHAT_MSG_SKILL", SECRET)
		Fire("CHAT_MSG_MONEY", "You loot 2 Copper")
		copper = 302
		Fire("PLAYER_MONEY")
		count = 3
		Fire("BAG_UPDATE_DELAYED")
		Fire("PLAYER_SOFT_INTERACT_CHANGED", "GameObject-0-1-2-3-1731-0000ABCD", nil)
		Fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 2840, quantity = 1 })
		for _, event in ipairs({ "LOOT_READY", "LOOT_CLOSED", "PLAYER_XP_UPDATE", "PLAYER_REGEN_DISABLED", "MAIL_SHOW",
			"UPDATE_TRADESKILL_CAST_STOPPED", "PLAYER_STARTED_MOVING" }) do Fire(event) end
		return "button"
	end,
}
def.steps[1].run(r)
for _, line in ipairs(lines) do print("  " .. line) end
local all = table.concat(lines, "\n")
Check(all:find("from GameObject 1731 ..ABCD", 1, true) ~= nil, "a loot slot names its node")
Check(all:find("PLAYER_MONEY +202 copper", 1, true) ~= nil, "money as a change")
Check(all:find("2770 +2", 1, true) ~= nil, "bags as a change")
Check(not all:find("somebody else", 1, true), "others' lines left out")
Check(verdict == true and frame.off == true, "Done: a verdict, no longer listening")
print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
