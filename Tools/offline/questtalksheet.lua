-- Quest Vision's Dialogue drawn for real, every look, card side, card match and screen (Visions/QuestTalk.lua's
-- Open): nothing errors; the parchment's words and replies are one sheet when the card's below, one each when it
-- isn't; the page doesn't change size as it turns; the other looks have none of it, before and after parchment.
--   python -I Tools/offline/run.py Tools/offline/questtalksheet.lua [forever|retail] < /dev/null
local client = arg and arg[1] or "forever"
local LONG = ("Something has been taking the turnips at night, and nobody here will keep watch. "):rep(4)
local words, picture = "", nil
local F = dofile("Tools/style-lab/frames.lua") -- (real sizes and places)
local made = {} -- (every frame: their scripts lead to the file's locals)
local function Install(w)
	-- luacheck: push ignore 111 112 113 121 122
	F.Install(w)
	F.SetUISize(2133, 1200)
	local create = CreateFrame
	CreateFrame = function(...)
		local frame = create(...)
		made[#made + 1] = frame
		-- (As the game, run q4d46: a color or a shadow set on a text by hand stays through SetFontObject.)
		local text = frame.CreateFontString
		frame.CreateFontString = function(...)
			local fs = text(...)
			local swap, color, shadow, hue, drop = fs.SetFontObject, fs.SetTextColor, fs.SetShadowOffset, nil, nil
			fs.SetTextColor = function(self, ...) hue = { ... } return color(self, ...) end
			fs.SetShadowOffset = function(self, ...) drop = { ... } return shadow(self, ...) end
			fs.SetFontObject = function(self, font)
				swap(self, font)
				local x, y = (type(font) == "string" and _G[font] or font):GetShadowOffset()
				if hue then color(self, unpack(hue)) end
				if drop then shadow(self, unpack(drop)) else shadow(self, x, y) end
			end
			return fs
		end
		return frame
	end
	for _, name in ipairs({ "GameFontNormalSmall", "GameFontDisableSmall", "GameFontHighlight" }) do
		_G[name]:SetShadowOffset(1, -1)
	end
	-- (Nor the game's outlined number font.)
	local number = setmetatable({}, getmetatable(GameFontHighlight))
	for key, value in pairs(GameFontHighlight) do number[key] = value end
	local info = GameFontHighlight._fontInfo
	number._fontInfo, number._fontFlags = { info[1], info[2], { 1, 1, 1 }, "OUTLINE" }, "OUTLINE"
	NumberFontNormalLarge = number
	-- (The lab has no quest heading font of its own.)
	local heading = QuestTitleFont
	heading.GetShadowOffset = function() return 1, -1 end
	heading.GetShadowColor = function() return 0, 0, 0, 1 end
	heading.GetTextColor = function() return 0, 0, 0, 1 end
	local function Give(value) return function() return value end end
	C_GossipInfo = C_GossipInfo or {}
	C_GossipInfo.GetText = function() return words end
	C_GossipInfo.GetAvailableQuests = Give({ { title = "The Turnip Thief", questID = 1 },
		{ title = "Fresh Turnips", questID = 2, frequency = 1 } })
	C_GossipInfo.GetActiveQuests = Give({ { title = "Fence Mending", questID = 3, isComplete = true } })
	C_GossipInfo.GetOptions = Give({ { name = "Show me your goods.", gossipOptionID = 9, icon = 132060 } })
	GetQuestText = function() return words end
	GetProgressText, GetRewardText, GetGreetingText = GetQuestText, GetQuestText, GetQuestText
	GetTitleText, GetObjectiveText = Give("The Turnip Thief"), Give("Catch the thief in the turnip field.")
	GetNumQuestChoices, GetNumQuestRewards, GetRewardMoney, GetRewardXP = Give(2), Give(1), Give(1250), Give(900)
	GetNumAvailableQuests, GetNumActiveQuests, GetAvailableTitle, GetActiveTitle = Give(1), Give(1), Give("A"), Give("B")
	GetQuestItemInfo = function() return "Turnip Cutter", 135274, 1, 2, true, 5 end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local db, G = ns.db, _G
db.enabled, db.visions, db.questVision, db.questTalk, db.questTalkStyled = true, true, true, true, true
db.questTalkGameButton, db.questTalkPadGame = true, false
if ns.BumpSettings then ns.BumpSettings() end

-- (A local of the file's, through the functions that hold it.)
local function Local(name)
	local seen, queue = {}, {}
	local function Add(value)
		if type(value) == "function" and not seen[value] then
			seen[value] = true
			queue[#queue + 1] = value
		end
	end
	for _, value in pairs(ns) do Add(value) end
	for _, frame in ipairs(made) do
		for _, fn in pairs(type(rawget(frame, "_scripts")) == "table" and frame._scripts or {}) do Add(fn) end
	end
	local i = 1
	while queue[i] do
		local info = debug.getinfo(queue[i], "S")
		if info.what ~= "C" then
			local here = info.source:gsub("\\", "/"):find("QuestTalk.lua", 1, true)
			for n = 1, 255 do
				local key, value = debug.getupvalue(queue[i], n)
				if not key then break end
				if here and key == name and value ~= nil then return value end
				Add(value)
			end
		end
		i = i + 1
	end
	error(name .. " not found")
end
Local("CreateBubble")()
Local("CreatePanel")()
local Show, talk, SHEET = Local("Show"), Local("talk"), Local("SHEET")
local bubble, panel, buttons = G.CinematicQuestTalkBubble, G.CinematicQuestTalkPanel, Local("buttons")
local values = Local("values")

local tried, fails = 0, 0
local function Check(ok, what)
	tried = tried + 1
	if not ok then
		fails = fails + 1
		if fails <= 25 then print("FAIL " .. what) end
	end
end
local function Turn() bubble._scripts.OnClick(bubble, "LeftButton") end
local PageArt = { atlas = "QuestBG-Parchment" }

local function Up(sheet) return sheet and sheet:IsShown() and true or false end
local function See(name, look, side, same, kind)
	local paper = look == "parchment"
	local card = paper and same
	local joined = card and side == "below" and words ~= ""
	Check(Up(bubble.sheet) == paper, name .. ": the bubble's sheet")
	Check(Up(panel.sheet) == (card and not joined), name .. ": the card's own sheet")
	Check(bubble:IsShown() == (words ~= ""), name .. ": the bubble up only with words")
	if joined then
		local both = bubble.tall + panel:GetHeight()
		Check(math.abs(bubble.sheet:GetHeight() - both) < 0.01, name .. ": the sheet reaches the card's bottom")
		Check(math.abs(bubble.sheet:GetWidth() - panel:GetWidth()) < 0.01, name .. ": the sheet's as wide as the card")
		local _, on, _, _, y = panel:GetPoint(1)
		Check(on == bubble and y == 0, name .. ": no gap between them")
	elseif side == "below" and words ~= "" then
		local _, _, _, _, y = panel:GetPoint(1)
		Check(y == -12, name .. ": the gap as it was")
	end
	if paper and words ~= "" then
		Check(bubble.title:GetText() == ((kind == "gossip" or kind == "greeting") and "Farmer" or "The Turnip Thief"),
			name .. ": the heading, " .. tostring(bubble.title:GetText()))
		local sheet = bubble.sheet
		Check(sheet.quarters[1]:IsShown() == (picture == nil) and sheet.page:IsShown() == (picture ~= nil),
			name .. ": a page with a picture stays whole")
	elseif words ~= "" then
		Check(bubble.name:GetText() == "Farmer", name .. ": the name back on its line")
	end
	-- Its texts: no shadow on paper; off it, each its font's own again (parchment's brown and no shadow stayed on, q4d46).
	local full = panel.full:GetFontString()
	for what, fs in pairs({ name = bubble.name, heading = bubble.title, count = bubble.count }) do
		Check(select(2, fs:GetShadowOffset()) == (paper and 0 or -1), name .. ": the shadow of the bubble's " .. what)
	end
	for what, fs in pairs({ link = full, key = buttons[1]:IsShown() and buttons[1].key or full }) do
		local red, _, blue = fs:GetTextColor()
		Check((red - blue > 0.05) == card, name .. ": ink only on paper, the card's " .. what)
		Check(select(2, fs:GetShadowOffset()) == (card and 0 or -1), name .. ": the shadow of the card's " .. what)
	end
	-- The rewards' numbers: ink with no outline on paper, white and outlined off it; never both up.
	local pools, up = { [true] = SHEET.values, [false] = values }, { [true] = 0, [false] = 0 }
	for inked, pool in pairs(pools) do
		for _, fs in pairs(pool) do
			if fs:IsShown() then
				up[inked] = up[inked] + 1
				local flags = select(3, fs:GetFont()) or ""
				Check(fs:GetTextColor() == (inked and 0 or 1), name .. ": a reward number's color")
				Check((flags:find("OUTLINE") ~= nil) == not inked, name .. ": a reward number's outline, " .. flags)
			end
		end
	end
	Check(up[not card] == 0, name .. ": no reward number left from the other looks")
	-- (A card in two pages has them on its second.)
	local want = (kind == "detail" or kind == "complete") and not (talk.split and (talk.cardPage or 1) == 1) and 2 or 0
	Check(up[card] == want, name .. ": reward numbers up, " .. up[card])
	if talk.split and (talk.cardPage or 1) == 1 then
		panel.pager._scripts.OnClick(panel.pager)
		See(name .. ", card page 2", look, side, same, kind)
		panel.pager._scripts.OnClick(panel.pager)
	end
	if paper and #talk.pages > 1 then
		local tall, wide = bubble.sheet:GetHeight(), bubble:GetHeight()
		for _ = 2, #talk.pages do
			Turn()
			Check(bubble:GetHeight() == wide and bubble.sheet:GetHeight() == tall, name .. ": turned, the same size")
		end
	end
end

_G.UnitName = function() return "Farmer" end
_G.UnitExists = function(unit) return unit == "npc" end
_G.QuestFrameDetailPanel = { Bg = { GetAtlas = function() return picture or PageArt.atlas end }, IsVisible = function() return true end,
	GetName = function() return "QuestFrameDetailPanel" end }
_G.C_Texture = _G.C_Texture or {}
_G.C_Texture.GetAtlasInfo = function(atlas)
	if tostring(atlas):find("^Coin%-") then return { width = 19, height = 19 } end
	if not tostring(atlas):find("^QuestBG") then return nil end
	return { width = 299, height = 407, file = 3813080, leftTexCoord = 0.001, rightTexCoord = 0.293,
		topTexCoord = 0.001, bottomTexCoord = 0.398 }
end
for _, look in ipairs({ "parchment", "bubble", "parchment", "dark", "none", "parchment" }) do
	for _, side in ipairs({ "below", "side", "left", "right", "separate" }) do
		for _, same in ipairs({ true, false }) do
			for _, kind in ipairs({ "gossip", "greeting", "detail", "progress", "complete" }) do
				for _, said in ipairs({ "", "Hello there.", LONG }) do
					for _, art in ipairs({ false, "QuestBG-Horde" }) do
						words, picture = said, art or nil
						db.questTalkStyle, db.questTalkCardSide, db.questTalkCardSame = look, side, same
						if ns.BumpSettings then ns.BumpSettings() end
						talk.kind = kind
						local name = ("%s %s same=%s %s %d letters %s"):format(look, side, tostring(same), kind, #said,
							art or "plain")
						local ok, err = pcall(Show)
						Check(ok, name .. ": " .. tostring(err))
						if ok then See(name, look, side, same, kind) end
					end
				end
			end
		end
	end
end
-- The four quarters: torn edge outward, the same art on both sides of each middle.
picture, words, db.questTalkStyle, db.questTalkCardSide, db.questTalkCardSame = nil, LONG, "parchment", "below", true
if ns.BumpSettings then ns.BumpSettings() end
talk.kind = "detail"
Show()
local sheet = bubble.sheet
local cuts = {}
SHEET.Lay(bubble, { file = 1, coords = { 0, 1, 0, 1 }, atlas = nil }, nil, 408, 300)
Check(sheet.page:IsShown() and not sheet.quarters[1]:IsShown(), "a file's page that isn't the plain one stays whole")
for i, quarter in ipairs(sheet.quarters) do
	quarter.SetTexCoord = function(_, ...) cuts[i] = { ... } end
end
SHEET.Lay(bubble, PageArt, nil, 408, 300)
Check(#sheet.quarters == 4 and cuts[1][2] == cuts[2][1] and cuts[3][2] == cuts[4][1], "left and right meet on the same column")
Check(cuts[1][4] == cuts[3][3] and cuts[2][4] == cuts[4][3], "top and bottom meet on the same row")
Check(cuts[1][1] == cuts[2][2] and cuts[1][1] > cuts[1][2] and cuts[1][3] > cuts[1][4], "the torn edges face out")
-- Once it's all made, a screen makes nothing new.
local frames = #made
for _ = 1, 20 do Show() end
Check(#made == frames, "no new frames for a screen built again")
-- The in-game test's step on it (Dev/QuestPageTest.lua, talk), each wait answered: no fail, every shot taken.
ns.SettingsPageCanvas = ns.SettingsPageCanvas or function() end
local step
for _, s in ipairs(ns.TestKit.Has("questpage").steps) do if s.key == "talk" then step = s end end
local shots, bads = 0, {}
local r = {
	Set = function(_, key, value) db[key] = value end,
	Sleep = function() end, Log = function() end,
	Shot = function(_, _, opts)
		shots = shots + 1
		for _, frame in ipairs(opts and opts.behind or {}) do Check(frame.GetRect ~= nil, "talk step: a shot of a frame") end
	end,
	Verdict = function(_, ok, text) if not ok then bads[#bads + 1] = text end return ok end,
	WaitFor = function(_, text, opts) Check(opts.check() and true or false, "talk step: " .. text) return "check" end,
}
local proven = false
r.Proven = function() return proven end
r.Fail = function(_, text) bads[#bads + 1] = text end
r.Skip = r.Fail
_G.QuestFrameDetailPanel.IsVisible = function() return true end
local fine, err = pcall(step.run, r)
Check(fine, "talk step: " .. tostring(err))
Check(#bads == 0, "talk step: " .. table.concat(bads, "; "))
Check(shots == 8, "talk step: 8 shots, " .. shots)
shots, proven = 0, true
fine, err = pcall(step.run, r)
Check(fine and #bads == 0, "talk step, the short one: " .. tostring(err) .. " " .. table.concat(bads, "; "))
Check(shots == (client == "retail" and 8 or 4), "talk step, the short one: shots " .. shots)
print(fails == 0 and ("PASS questtalksheet %s: %d checks"):format(client, tried)
	or ("FAIL questtalksheet %s: %d of %d"):format(client, fails, tried))
if fails > 0 then os.exit(1) end
