-- A click on Roll Vision's cards as the whole window moves (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-roll-cards-window-moved.md, B254):
--   python -I Tools/offline/run.py Tools/offline/rollmovedmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/rollmovedmatrix.lua forever --base <ref>
-- Two rolls on the cards, up a while. The game moves its roll frames, and our cards go with them: not at all, by a hair, by
-- one card's height, or a little each time the window looks. Then Need is pressed on a card at once, or half a second later.
-- Each cell: whether the pick went through. The rule: a card that just moved under your mouse takes no pick for 0.35 s.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local K = dofile("Tools/offline/rollkit.lua")(client)
if not K then print("PASS no Roll Vision on this client") return end
local frames = K.frames
-- luacheck: pop
local up = 0
local function MoveGame(by)
	up = up + by
	for i, frame in ipairs(frames) do
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "BOTTOM", 0, 100 * (i - 0.5) + 200 + up)
	end
end
local n = 100
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "roll-moved",
	fixed = { client = client },
	dims = {
		{ "moved", { "no", "hair", "card", "slowly" } },
		{ "press", { "at-once", "later" } },
		{ "card", { "first", "second" } },
	},
	cell = function(c)
		for _, frame in ipairs(frames) do frame:Hide() end
		MoveGame(-up)
		K.Fresh(true)
		n = n + 2
		for id = n, n + 1 do
			K.Drop(id, K.Link(id))
			K.Roll(id, K.Link(id))
		end
		K.Pass(1)
		local window = _G.CinematicRolls
		local top = window:GetTop()
		if c.moved == "hair" then MoveGame(1) elseif c.moved == "card" then MoveGame(90) end
		if c.moved == "slowly" then
			for _ = 1, 8 do MoveGame(3) window:GetScript("OnUpdate")(window, 0.01) end
		else
			window:GetScript("OnUpdate")(window, 0.01)
		end
		if c.press == "later" then K.Pass(0.5) end
		local id = c.card == "first" and n or n + 1
		K.Press(id, 1)
		local picked = K.picks()[1]
		return ("window=%d %s"):format(math.floor(window:GetTop() - top + 0.5), picked == id .. ":1" and "picked" or picked or "waits")
	end,
	pins = {
		{ "moved=no", "window=0 picked" },
		{ "moved=hair", "window=1 picked" },
		{ "moved=card", "window=90 picked" },
		{ "moved=card press=at-once", "window=90 waits" },
		{ "moved=slowly", "window=24 picked" },
		{ "moved=slowly press=at-once", "window=24 waits" },
	},
})
