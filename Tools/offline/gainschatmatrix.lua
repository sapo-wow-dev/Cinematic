-- Gains' "Keep these lines out of chat" and the card it stands for: a line leaves chat only if the card shows it (the audit
-- kit's matrix; card Tools/audits/2026-12-29-gains-chat.md):
--   python -I Tools/offline/run.py Tools/offline/gainschatmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/gainschatmatrix.lua forever --base <ref>
-- line: a skill up (its first in a while, one of many, a milestone) or an item. window: a merchant's or your bank open. with:
-- something else already on the tally. order: which comes first, chat's filter or the card's own reading (the game's order
-- isn't known, and each chat window filters again). Each cell: chat, then the card.
local client = arg and arg[1] or "forever"
local now = 5000
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	LOOT_ITEM_SELF = "You receive loot: %s."
	LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
	FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
	SKILL_RANK_UP = "Your skill in %s has increased to %d."
	GetMoney = function() return 0 end
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	C_Item = { GetItemQualityByID = function() return 1 end }
	rawset(Enum, "PlayerInteractionType", { None = 0, TradePartner = 1, Merchant = 5, Banker = 8, GuildBanker = 10,
		MailInfo = 17, CharacterBanker = 67, AccountBanker = 68 })
end)
-- luacheck: pop
local Matrix = dofile("Tools/offline/matrix.lua")
local G, db = ns.Gains, ns.db
db.visions, db.cards, db.gainsCard, db.gainsItems, db.gainsSkill, db.gainsRep = true, true, true, true, true, true
db.gainsHideChat, db.gainsQuality = true, 0
ns.BumpSettings()
local WINDOW = { merchant = { "MERCHANT_SHOW", "MERCHANT_CLOSED" }, bank = { "BANKFRAME_OPENED", "BANKFRAME_CLOSED" } }
local rank = 100
local function Line(c)
	if c.line == "item" then return "CHAT_MSG_LOOT", "You receive item: |cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r." end
	return "CHAT_MSG_SKILL", ("Your skill in Fishing has increased to %d."):format(rank)
end
local function Reset()
	G.Finish()
	G.Clear()
	for i = #G.State().ready, 1, -1 do table.remove(G.State().ready, i) end
end
Matrix.Run({
	name = "gains-chat",
	fixed = { client = client },
	dims = { { "line", { "skill-first", "skill-again", "skill-milestone", "item" } }, { "window", { "none", "merchant", "bank" } },
		{ "with", { "nothing", "a reputation" } }, { "order", { "filter first", "card first" } } },
	cell = function(c)
		Reset()
		now = now + 10000
		rank = rank + 50
		if c.line == "skill-again" then
			G.Add(G.Read("CHAT_MSG_SKILL", ("Your skill in Fishing has increased to %d."):format(rank + 1)))
			Reset()
			now, rank = now + 30, rank + 2
		elseif c.line == "skill-milestone" then
			rank = math.ceil(rank / 25) * 25
			G.Add(G.Read("CHAT_MSG_SKILL", ("Your skill in Fishing has increased to %d."):format(rank - 1)))
			Reset()
			now = now + 30
		else
			rank = rank + 3
		end
		if WINDOW[c.window] then wow.Fire(WINDOW[c.window][1]) end
		if c.with ~= "nothing" then G.Add({ kind = "rep", name = "Gadgetzan", amount = 25 }) end
		local event, line = Line(c)
		local hidden
		if c.order == "filter first" then
			hidden = G.ChatFilter(nil, event, line)
			G.Add(G.Read(event, line))
		else
			G.Add(G.Read(event, line))
			hidden = G.ChatFilter(nil, event, line)
		end
		if WINDOW[c.window] then wow.Fire(WINDOW[c.window][2]) end
		G.Finish()
		local card = false
		for _, tally in ipairs(G.State().ready) do
			for _, gain in ipairs(tally.gains) do if gain.kind ~= "rep" then card = true end end
		end
		local shown = G.State().current
		for _, gain in ipairs(shown and shown.gains or {}) do if gain.kind ~= "rep" then card = true end end
		return (hidden and "chat=hidden" or "chat=shown") .. (card and " card=yes" or " card=no")
	end,
	pins = {
		{ "", "chat=hidden card=yes" },
		{ "line=skill-again with=nothing", "chat=shown card=no" },
		{ "line=item window=merchant", "chat=shown card=no" },
		{ "line=item window=bank", "chat=shown card=no" },
	},
})
