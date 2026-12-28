-- Roll Vision's cards in place of the game's roll window, and the game's own roll frames (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-28-roll-cards-game-frames.md, B255, B256, B257):
--   python -I Tools/offline/run.py Tools/offline/rollframesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rollframesmatrix.lua forever --base <ref>
-- A made-up roll on a card, then:
--   open       still to pick on
--   need       your Need rolled: the game keeps its frame 5 s for the number, 3 s in
--   gone       those 5 s over, its frame used for the next roll
--   off        the cards can't have the rolls any more (the gamepad UI on), and the next roll starts
--   unread     a second roll the game won't say anything about: only its own frame has it
-- card: from the loot history, or of its own (the history never has the roll: it goes 1 s after your pick), or closed with
-- its x once you've picked. place: Popup location.
-- Each cell: the first roll's game frame (hidden, there), buttons on our cards, the second roll's frame, and whether a game
-- frame that's there and a card of ours are one over the other.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local K = dofile("Tools/offline/rollkit.lua")(client)
if not K then print("PASS no Roll Vision on this client") return end
local db, frames = K.db, K.frames
-- luacheck: pop
local function Seen(id)
	for _, frame in ipairs(frames) do
		if frame:IsShown() and frame.rollID == id then return frame:GetAlpha() == 0 and "hidden" or "there" end
	end
	return "none"
end
local function Over()
	for _, frame in ipairs(frames) do
		if frame:IsShown() and frame:GetAlpha() > 0 then
			for _, card in ipairs(K.ns.RollCards()) do
				if card:IsVisible() and card:GetLeft() < frame:GetRight() - 1 and card:GetRight() > frame:GetLeft() + 1
					and card:GetBottom() < frame:GetTop() - 1 and card:GetTop() > frame:GetBottom() + 1 then return "yes" end
			end
		end
	end
	return "no"
end

local Matrix = dofile("Tools/offline/matrix.lua")
local n = 100
Matrix.Run({
	name = "roll-frames",
	fixed = { client = client },
	dims = {
		{ "when", { "open", "need", "gone", "off", "unread" } },
		{ "card", { "listed", "own", "closed" } },
		{ "place", { "right", "down", "left" } },
	},
	cell = function(c)
		K.Pad(false)
		for _, frame in ipairs(frames) do frame:Hide() end
		db.rollPlace = c.place
		K.Fresh(true)
		n = n + 2
		local first, second = n, n + 1
		local link = K.Link(first)
		local drop = c.card ~= "own" and K.Drop(first, link)
		K.Roll(first, link)
		K.Pass(1)
		if c.when == "need" or c.when == "gone" then
			K.Press(first, 1)
			if drop then drop.rollInfos[2].state = 0 end
			K.Send("MAIN_SPEC_NEED_ROLL", first, 77, true)
			K.info[first] = nil
			if drop then K.Send("LOOT_HISTORY_UPDATE_DROP", 1, first) end
			if c.card == "closed" then
				local close = K.ns.RollCards()[1].close
				close:GetScript("OnClick")(close, "LeftButton")
			end
			K.Pass(3)
		end
		if c.when == "gone" then
			K.Pass(2)
			local frame = frames[1]
			frame:Hide()
			local fn = frame:GetScript("OnHide")
			if fn then fn(frame) end
			-- (Its next roll, one the game says nothing about.)
			frame.rollID = second
			frame:Show()
			fn = frame:GetScript("OnShow")
			if fn then fn(frame) end
			K.Send("START_LOOT_ROLL", second, 60000)
			K.Pass(0.3)
		elseif c.when == "off" then
			K.Pad(true)
			K.Roll(second, K.Link(second))
			K.Pass(0.3)
		elseif c.when == "unread" then
			frames[2].rollID = second
			frames[2]:Show()
			local fn = frames[2]:GetScript("OnShow")
			if fn then fn(frames[2]) end
			K.Send("START_LOOT_ROLL", second, 60000)
			K.Pass(0.3)
		end
		local buttons = 0
		for _, card in ipairs(K.ns.RollCards()) do if card:IsShown() and card.pickRoll then buttons = buttons + 1 end end
		if K.Cards() == 0 then buttons = 0 end
		return ("first=%s second=%s buttons=%d over=%s"):format(Seen(first), Seen(second), buttons, Over())
	end,
	pins = {
		{ "when=open", "first=hidden second=none buttons=1 over=no" },
		{ "when=need", "first=hidden second=none buttons=0 over=no" },
		{ "when=gone", "first=none second=there buttons=0 over=no" },
		{ "when=off", "first=there second=there buttons=0 over=no" },
		{ "when=unread", "first=hidden second=there buttons=1 over=no" },
	},
})
