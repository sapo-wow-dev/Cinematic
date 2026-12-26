-- Cinematic: chat bubbles: how they look (Style > Chat Bubbles: their back,
-- font, outline and text size), and whether one shows (chat's wait for it).
-- Where they show is the game's own two options: the page that wrote them went
-- 2026-12-26 (Tools/show-one-page-plan.md).
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("UI/Bubbles.lua")

-- The look: the Style hub's Chat bubbles page (bubblesStyle: on; off, these
-- defaults, whatever the page's set to).
local DEFAULTS = ns.DEFAULTS
DEFAULTS.bubblesStyle = false -- (off to start, the game's look: StylePages.lua's STYLE_GAME_OFF)
DEFAULTS.bubblesBack = "game"   -- behind the words: "game" (the game's bubble), "dark", "custom" (bubblesBackR/G/B), "none"
DEFAULTS.bubblesBackR, DEFAULTS.bubblesBackG, DEFAULTS.bubblesBackB = 0.2, 0.12, 0.3
DEFAULTS.bubblesAlpha = 1       -- ...its opacity
DEFAULTS.bubblesEdge = "general" -- ...Dark and Custom's edge: "none", "thin", "thick", "custom" (general: General's)
DEFAULTS.bubblesTail = true     -- ...the tail pointing at who's talking
DEFAULTS.bubblesFont = "general" -- the words' font (ns.QUEST_ITEM_FONTS' names; general: the Style hub's General page)
DEFAULTS.bubblesOutline = -1    -- ...outline: 0 none, 1 thin, 2 thick, 3 thick with a drop shadow (-1: General's)
-- (and bubblesTextScale, their size: Core.lua)

local function Look()
	return ns.StyleLook("bubblesStyle")
end
ns.BubbleLook = Look

-- The back's color, if it's one of ours (Dark, Custom).
local DARK = { 0.04, 0.05, 0.06 }
function ns.BubbleBackColor(look)
	if look.bubblesBack == "custom" then
		return look.bubblesBackR, look.bubblesBackG, look.bubblesBackB
	elseif look.bubblesBack == "dark" then
		return unpack(DARK)
	end
end

-- The words' font file and flags, from the font's own (file, flags): the
-- look's file unless the client's language needs the game's (Cyrillic,
-- Korean, Chinese: boxes in the others).
local ROMAN = not ({ ruRU = true, koKR = true, zhCN = true, zhTW = true })[GetLocale and GetLocale() or ""]
function ns.BubbleFont(look, file, flags)
	if ROMAN then
		file = ns.StyleFontFile(look.bubblesFont) or file
	end
	local outline = tonumber(look.bubblesOutline) or 0
	return file, ns.OutlinedFlags and ns.OutlinedFlags(flags, math.min(outline, 2)) or flags
end

-- A back of our own, for Dark and Custom: a flat color, a thin line round
-- it, and a tail like the game's in the same color (skin.tail: placed by
-- whoever makes it).
local WHITE = "Interface\\Buttons\\WHITE8X8"
local SIDES = { { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
	{ "TOPRIGHT", "BOTTOMRIGHT" } }
function ns.MakeBubbleSkin(parent)
	local skin = CreateFrame("Frame", nil, parent)
	skin.back = skin:CreateTexture(nil, "BACKGROUND")
	skin.back:SetAllPoints()
	skin.back:SetTexture(WHITE)
	skin.edges = {}
	for i, side in ipairs(SIDES) do
		local edge = skin:CreateTexture(nil, "BORDER")
		edge:SetTexture(WHITE)
		edge:SetPoint(side[1])
		edge:SetPoint(side[2])
		if i <= 2 then edge:SetHeight(1) else edge:SetWidth(1) end
		skin.edges[i] = edge
	end
	-- (On a frame of its own, over the panel's line, which a tail of ours breaks.)
	skin.tailFrame = CreateFrame("Frame", nil, skin)
	skin.tailFrame:SetAllPoints()
	local tail = skin.tailFrame:CreateTexture(nil, "ARTWORK")
	if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ChatBubble-Tail") then
		tail:SetAtlas("ChatBubble-Tail", true)
		skin.tailInto = 5 -- (how far it overlaps the edge)
	else
		tail:SetTexture("Interface\\Tooltips\\ChatBubble-Tail")
		tail:SetSize(16, 16)
		skin.tailInto = 3
	end
	tail:SetDesaturated(true)
	skin.tail = tail
	-- (With a shaped panel: the line down the tail's sides, joining the panel's.)
	skin.tailEdge = skin.tailFrame:CreateTexture(nil, "ARTWORK", nil, 1)
	skin.tailEdge:SetAllPoints(tail)
	skin.tailEdge:Hide()
	ns.ThemeNoSnap(skin.tailEdge)
	skin.border = ns.MakeStyleEdges(skin, "BORDER")
	skin.border.ornate = true
	return skin
end

-- A skin dressed as look says (shown only for Dark and Custom).
local TAIL_W, TAIL_H = 24, 18 -- (a tail of ours)
function ns.DressBubbleSkin(skin, look)
	skin.tailFrame:SetFrameLevel(skin:GetFrameLevel() + 3)
	local r, g, b = ns.BubbleBackColor(look)
	skin:SetShown(r ~= nil)
	if not r then return end
	local alpha = tonumber(look.bubblesAlpha) or 1
	ns.DressThemeGrain(skin.back)
	skin.back:SetVertexColor(r, g, b, alpha)
	for _, edge in ipairs(skin.edges) do edge:Hide() end -- (the old 1-pixel lines: ours now, any thickness)
	-- (Thin and Thick: a soft grey, as the bubble's always had; Custom: its own.)
	local kind, size, er, eg, eb = ns.StyleBorder(look, "bubblesEdge", { 0.65, 0.65, 0.65 })
	-- (A shaped panel in place of the rectangle and its lines.)
	local shaped = ns.DressThemeSlice(skin, r, g, b, alpha, er or 0.5, eg or 0.5, eb or 0.5, alpha)
	skin.back:SetShown(not shaped)
	skin.border:SetShown(kind == "line" and not shaped)
	if kind == "line" and not shaped then
		ns.DressStyleEdges(skin.border, size, er, eg, eb, look.bubblesEdge == "custom" and alpha or 0.7 * alpha, false)
	end
	-- (Its tail to match: the game's art has no line, and hangs off a lined panel.)
	local ours = shaped or kind == "line"
	if ours then
		-- (Its top level with the top of the panel's line, so the two lines meet: a
		-- shaped panel's is two thick, a pixel in from its edge.)
		local thin = not shaped and (tonumber(size) or 1) <= 1
		skin.tailTop = shaped and 3 or tonumber(size) or 1
		local fill, edge = ns.ThemeTailArt(thin)
		skin.tail:SetTexture(fill)
		skin.tail:SetTexCoord(0, 1, 0, 1)
		skin.tail:SetSize(TAIL_W, TAIL_H)
		skin.tail:SetDesaturated(false)
		skin.tailEdge:SetTexture(edge)
		local lineAlpha = (shaped or look.bubblesEdge == "custom") and alpha or 0.7 * alpha
		skin.tailEdge:SetVertexColor(er or 0.5, eg or 0.5, eb or 0.5, lineAlpha)
		ns.ThemeNoSnap(skin.tail)
		skin.tailOurs = true
	elseif skin.tailOurs then
		skin.tailOurs = nil
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ChatBubble-Tail") then
			skin.tail:SetAtlas("ChatBubble-Tail", true)
		else
			skin.tail:SetTexture("Interface\\Tooltips\\ChatBubble-Tail")
		end
		skin.tail:SetDesaturated(true)
	end
	skin.tail:SetVertexColor(r, g, b, alpha)
	skin.tail:SetShown(look.bubblesTail and true or false)
	skin.tailEdge:SetShown(ours and look.bubblesTail and true or false)
end

-- On the game's bubbles: their background, border and tail (every texture
-- in them) at the look's opacity, or faded out for a back of our own (drawn
-- behind instead) or none; their words' font, outline and size. Bubbles are
-- reused, so each is looked at again as it shows. Bubbles the game keeps
-- from addons (in instances, on retail) are left as they are.
local faded = setmetatable({}, { __mode = "k" }) -- texture -> true, while faded
local scaled = setmetatable({}, { __mode = "k" }) -- font string -> true, while scaled
-- font string -> its own font, flags and shadow, while restyled
local restyled = setmetatable({}, { __mode = "k" })
local skins = setmetatable({}, { __mode = "k" }) -- bubble -> our skin behind it
local ours = setmetatable({}, { __mode = "k" }) -- (our skins: left as they are)

local SHADOW_X, SHADOW_Y = 2, -2

local function IsTail(region, inside)
	if region == inside.Tail then return true end
	local atlas = region.GetAtlas and region:GetAtlas()
	if type(atlas) == "string" and atlas:find("Tail") then return true end
	local file = region:GetTexture()
	return type(file) == "string" and file:find("Tail") ~= nil
end

local function SetAlphaOf(region, alpha)
	if alpha ~= 1 then
		faded[region] = true
		if region:GetAlpha() ~= alpha then region:SetAlpha(alpha) end
	elseif faded[region] then
		faded[region] = nil
		region:SetAlpha(1)
	end
end

-- look nil: its own font back.
local function StyleText(region, look)
	local own = restyled[region]
	if not look or (look.bubblesFont == "game" and (tonumber(look.bubblesOutline) or 0) == 0) then
		if own then
			-- (Its font object back, not the file: a file keeps Latin letters only.)
			if own.object then region:SetFontObject(own.object) else region:SetFont(own.file, own.height, own.flags) end
			region:SetShadowColor(unpack(own.color))
			region:SetShadowOffset(own.x, own.y)
			restyled[region] = nil
		end
		return
	end
	if not own then
		local file, height, flags = region:GetFont()
		if not file then return end
		local x, y = region:GetShadowOffset()
		own = { file = file, height = height, flags = flags or "", x = x, y = y, color = { region:GetShadowColor() },
			object = region:GetFontObject() }
		restyled[region] = own
	end
	local file, flags = ns.BubbleFont(look, own.file, own.flags)
	local nowFile, nowHeight, nowFlags = region:GetFont()
	-- (The game can set the font again as it reuses a bubble.)
	if nowFile ~= file or nowHeight ~= own.height or (nowFlags or "") ~= flags then
		-- (A family with the game's other alphabets: the file alone drew Russian as boxes.)
		ns.SetTextFont(region, file, own.height, flags, own.object)
	end
	if look.bubblesOutline == 3 then
		region:SetShadowColor(0, 0, 0, 1)
		region:SetShadowOffset(SHADOW_X, SHADOW_Y)
	else
		region:SetShadowColor(unpack(own.color))
		region:SetShadowOffset(own.x, own.y)
	end
end

-- With a style theme picked, a Dark or Custom bubble is the game's own art, its
-- shape, border and rounded tail, turned grey and tinted with the theme's line color:
-- the border takes the color, the dark fill stays dark. (Our own back and tail are
-- for no theme.) Gives the color, or nil.
local tintedArt = setmetatable({}, { __mode = "k" }) -- texture -> true, while tinted
function ns.BubbleThemeTint(look)
	if not (look and ns.BubbleBackColor(look) and ns.ThemeRing()) then return nil end
	local _, edge = ns.ThemePanel()
	return edge or ns.ThemeRing()
end
local function TintArt(region, color)
	if color then
		tintedArt[region] = true
		region:SetDesaturated(true)
		region:SetVertexColor(color[1], color[2], color[3], 1)
	elseif tintedArt[region] then
		tintedArt[region] = nil
		region:SetDesaturated(false)
		region:SetVertexColor(1, 1, 1, 1)
	end
end
ns.TintBubbleArt = TintArt

local function Style(inside, look, ...)
	local tint = ns.BubbleThemeTint(look)
	local game = look and (look.bubblesBack == "game" or tint ~= nil)
	local alpha = game and tonumber(look.bubblesAlpha) or 1
	local scale = look and tonumber(look.bubblesTextScale) or 1
	for i = 1, select("#", ...) do
		local region = select(i, ...)
		local kind = region:GetObjectType()
		if kind == "Texture" then
			if not look then
				SetAlphaOf(region, 1)
			elseif not game or (not look.bubblesTail and IsTail(region, inside)) then
				SetAlphaOf(region, 0)
			else
				SetAlphaOf(region, alpha)
			end
			TintArt(region, tint)
		elseif kind == "FontString" then
			StyleText(region, look)
			if region.SetTextScale and (scale ~= 1 or scaled[region]) then
				region:SetTextScale(scale)
				scaled[region] = scale ~= 1 or nil
			end
		end
	end
end

local function StyleFrame(frame, inside, look)
	Style(inside, look, frame:GetRegions())
	for i = 1, select("#", frame:GetChildren()) do
		local child = select(i, frame:GetChildren())
		if not ours[child] and ns.Reachable(child) then
			StyleFrame(child, inside, look)
		end
	end
end

-- Our back behind a bubble's inside (Dark, Custom), its tail where the
-- game's is (faded out, it still says where).
local SKIN_INSET = 4
local SKIN_TAIL_EDGE = 14 -- (our tail stays this far in from the panel's sides)
local function Skin(bubble, inside, look)
	local skin = skins[bubble]
	if not skin then
		if not (look and ns.BubbleBackColor(look)) then return end
		skin = ns.MakeBubbleSkin(bubble)
		ours[skin] = true
		skins[bubble] = skin
		skin:SetPoint("TOPLEFT", inside, "TOPLEFT", SKIN_INSET, -SKIN_INSET)
		skin:SetPoint("BOTTOMRIGHT", inside, "BOTTOMRIGHT", -SKIN_INSET, SKIN_INSET)
	end
	if not look or ns.BubbleThemeTint(look) then
		skin:Hide()
		return
	end
	skin:SetFrameLevel(math.max(0, inside:GetFrameLevel() - 1))
	ns.DressBubbleSkin(skin, look)
	local gameTail = inside.Tail
	if not gameTail then
		for i = 1, select("#", inside:GetRegions()) do
			local region = select(i, inside:GetRegions())
			if region:GetObjectType() == "Texture" and IsTail(region, inside) then gameTail = region end
		end
	end
	skin.tail:ClearAllPoints()
	if gameTail then
		if skin.tailOurs then
			-- (Along our panel's bottom edge under the game's tail, its top just inside the
			-- panel. The game slides its tail toward the speaker, out past the bubble's
			-- corner and up its side with them off to one side: ours stays on the bottom,
			-- kept in from the corners, or it floats off beside the bubble.)
			local left, right, skinLeft = gameTail:GetLeft(), gameTail:GetRight(), skin:GetLeft()
			local wide = skin:GetWidth()
			local x = 20
			if type(left) == "number" and type(right) == "number" and type(skinLeft) == "number"
				and not (issecretvalue and (issecretvalue(left) or issecretvalue(right) or issecretvalue(skinLeft))) then
				x = (left + right) / 2 - skinLeft
			end
			local half = TAIL_W / 2
			if type(wide) == "number" and not (issecretvalue and issecretvalue(wide)) then
				x = math.max(SKIN_TAIL_EDGE + half, math.min(math.max(SKIN_TAIL_EDGE + half, wide - SKIN_TAIL_EDGE - half), x))
			end
			skin.tail:SetPoint("TOP", skin, "BOTTOMLEFT", x, skin.tailTop)
		else
			-- (As far up as our back sits inside the bubble, or it hangs off short of it.)
			skin.tail:SetPoint("TOPLEFT", gameTail, "TOPLEFT", 0, SKIN_INSET)
			skin.tail:SetPoint("BOTTOMRIGHT", gameTail, "BOTTOMRIGHT", 0, SKIN_INSET)
		end
	else
		skin.tail:Hide()
		skin.tailEdge:Hide()
	end
end

local function StyleBubbles()
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then
		return
	end
	local look = ns.StyleOn("bubblesStyle") and ns.StyleLook("bubblesStyle") or nil
	if not look and not next(faded) and not next(scaled) and not next(restyled) and not next(skins) then
		return
	end
	for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles(false)) do
		if ns.Reachable(bubble) then
			local inside = bubble:GetChildren()
			if inside and ns.Reachable(inside) then
				StyleFrame(bubble, inside, look)
				Skin(bubble, inside, look)
			end
		end
	end
end
ns.RefreshBubbleStyle = StyleBubbles -- (the Style pages, as their settings change)

-- A bubble like the game's: its nine-slice where the client has one, else
-- the older bubble textures. (The Style page's preview, Emote Vision's.)
function ns.MakeGameBubble(parent)
	local bubble
	if _G.NineSliceUtil and _G.NineSliceUtil.ApplyLayoutByName then
		bubble = CreateFrame("Frame", nil, parent, "NineSlicePanelTemplate")
		if not pcall(_G.NineSliceUtil.ApplyLayoutByName, bubble, "ChatBubble") then
			bubble:Hide()
			bubble = nil
		end
	end
	if not bubble and BackdropTemplateMixin then
		bubble = CreateFrame("Frame", nil, parent, "BackdropTemplate")
		bubble:SetBackdrop({
			bgFile = "Interface\\Tooltips\\ChatBubble-Background",
			edgeFile = "Interface\\Tooltips\\ChatBubble-Backdrop",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 16, right = 16, top = 16, bottom = 16 },
		})
	end
	if bubble then
		bubble:SetFrameLevel(parent:GetFrameLevel() + 1)
		-- Its tail (placed by whoever makes it).
		local tail = bubble:CreateTexture(nil, "OVERLAY")
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ChatBubble-Tail") then
			tail:SetAtlas("ChatBubble-Tail", true)
			bubble.tailInto = 5 -- (how far it overlaps the bubble's edge)
		else
			tail:SetTexture("Interface\\Tooltips\\ChatBubble-Tail")
			tail:SetSize(16, 16)
			bubble.tailInto = 3
		end
		bubble.tail = tail
	end
	return bubble
end

-- Whether any bubble is still styled from before (the game hides bubbles and
-- reuses them: those only come back as they show again).
local function Styled()
	return next(faded) or next(scaled) or next(restyled) or next(skins)
end

local function Readable(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value))
end

-- Whether a bubble saying exactly this text is showing on screen (so its chat
-- line needn't show the chat window). Bubbles the game keeps from addons can't
-- be read, so those count as not showing.
local function SaysText(frame, text)
	for i = 1, select("#", frame:GetRegions()) do
		local region = select(i, frame:GetRegions())
		if region:GetObjectType() == "FontString" then
			local shown = region:GetText()
			if type(shown) == "string" and not (issecretvalue and issecretvalue(shown)) and shown == text then
				return true
			end
		end
	end
	for i = 1, select("#", frame:GetChildren()) do
		local child = select(i, frame:GetChildren())
		if ns.Reachable(child) and SaysText(child, text) then
			return true
		end
	end
	return false
end
ns.BubbleSays = SaysText -- (/cine debug speakers)

local placeTold -- (/cine debug speech: the last line its bubble's place was told for)
function ns.IsBubbleOnScreen(text)
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then
		return false
	end
	local width, height = WorldFrame:GetWidth(), WorldFrame:GetHeight()
	for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles(false)) do
		if ns.Reachable(bubble) and ns.Flag(bubble:IsVisible())
			and SaysText(bubble, text) then
			local inside = bubble:GetChildren()
			-- (The whole of it - the box you see, its inside - in the world
			-- frame's own units, inside the screen: one cut off at an edge can't
			-- be read. Its centre where the edges can't be read.)
			local box = inside and ns.Reachable(inside) and inside or bubble
			local left, right, bottom, top = box:GetLeft(), box:GetRight(), box:GetBottom(), box:GetTop()
			if not (Readable(left) and Readable(right) and Readable(bottom) and Readable(top)) then
				local x, y = bubble:GetCenter()
				box, left, right, bottom, top = bubble, x, x, y, y
			end
			local scale = box:GetEffectiveScale() / WorldFrame:GetEffectiveScale()
			if Readable(left) and Readable(bottom) then
				-- (From the world's own bottom: between the letterbox bars, Letterbox.lua.)
				local up = ns.worldSqueeze or 0
				left, right, bottom, top = left * scale, right * scale, bottom * scale - up, top * scale - up
				if ns.speechWatch and placeTold ~= text then
					placeTold = text -- (once a line: this is asked each frame while chat waits)
					ns.Print(("speech: its bubble from %.0f, %.0f to %.0f, %.0f of %.0f x %.0f"):format(left, bottom,
						right, top, width, height))
				end
				if left >= 0 and right <= width and bottom >= 0 and top <= height then
					return true
				end
			end
		end
	end
	return false
end

-- How many bubbles the game keeps from addons (in instances, on retail): their
-- text can't be read, but one turning up just after a line is most likely its.
function ns.UnreadableBubbles()
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then
		return 0
	end
	return #C_ChatBubbles.GetAllChatBubbles(true) - #C_ChatBubbles.GetAllChatBubbles(false)
end

-- Whether the game draws a bubble for an NPC's chat line: it only does for a
-- speaker near you (a yell from across an instance reaches the chat window
-- with none), so Chat Cam takes only lines with one. Calls back
-- callback(true) once a bubble saying it shows (or, where the game keeps
-- bubbles from addons, one more of those than when the line came), or
-- callback(false, why) after BUBBLE_WAIT seconds without (the bubble comes a
-- frame or so after its line).
local BUBBLE_WAIT = 0.5
local function BubbleFor(text)
	for _, bubble in ipairs(C_ChatBubbles.GetAllChatBubbles(false)) do
		if ns.Reachable(bubble) and ns.Flag(bubble:IsShown()) and SaysText(bubble, text) then
			return true
		end
	end
	return false
end
function ns.WhenBubble(text, callback)
	if not (C_ChatBubbles and C_ChatBubbles.GetAllChatBubbles) then
		callback(false, "no bubbles on this client")
		return
	end
	if BubbleFor(text) then
		callback(true)
		return
	end
	local unreadable, started = ns.UnreadableBubbles(), GetTime()
	local ticker
	ticker = C_Timer.NewTicker(0, function()
		if BubbleFor(text) or ns.UnreadableBubbles() > unreadable then
			ticker:Cancel()
			callback(true)
		elseif GetTime() - started >= BUBBLE_WAIT then
			ticker:Cancel()
			local okCVar, bubbles = pcall(GetCVar, "chatBubbles")
			callback(false, ("no bubble (too far off, or bubbles off: chatBubbles %s)"):format(
				okCVar and tostring(bubbles) or "?"))
		end
	end)
end

-- A bubble appears a frame or so after its chat message: the bubbles are
-- looked at for a short while after each one.
local BUBBLE_EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
	"CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_PARTY",
}
local WATCH_FOR = 0.5
local watchLeft = 0

local watcher = CreateFrame("Frame")
local function OnUpdate(self, elapsed)
	StyleBubbles()
	watchLeft = watchLeft - elapsed
	if watchLeft <= 0 then
		ns.SetOnUpdate(self, nil)
	end
end

watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
for _, event in ipairs(BUBBLE_EVENTS) do
	pcall(watcher.RegisterEvent, watcher, event) -- (not every client has every event)
end
watcher:SetScript("OnEvent", ns.Profiled("chat bubbles event", function(self, event)
	if event == "PLAYER_ENTERING_WORLD" then
		self:UnregisterEvent(event)
		-- (The Chat Bubbles page wrote the game's two options over yours, and kept yours: put back
		-- once, the page being gone. A frame on: after a cut off shoulder calibration's own.)
		C_Timer.After(0, function()
			ns.RestoreCVar("chatBubbles")
			ns.RestoreCVar("chatBubblesParty")
		end)
	-- (Only while the Style page is on, or any bubble is still styled from before.)
	elseif ns.StyleOn("bubblesStyle") or Styled() then
		watchLeft = WATCH_FOR
		ns.SetOnUpdate(self, OnUpdate)
	end
end))

-- The Style hub's Chat bubbles page's preview: a say and a yell in bubbles
-- dressed as the look says, over the Style pages' scene.
local PREVIEW_PAD_X, PREVIEW_PAD_Y = 14, 10
local function PreviewBubble(holder)
	local frame = CreateFrame("Frame", nil, holder)
	frame.game = ns.MakeGameBubble(frame)
	frame.skin = ns.MakeBubbleSkin(frame)
	for _, back in ipairs({ frame.game or false, frame.skin }) do
		if back then
			back:SetAllPoints()
			back:SetFrameLevel(frame:GetFrameLevel() + 1)
			back.tail:ClearAllPoints()
			back.tail:SetPoint("TOP", back, "BOTTOM", -20, back.tailInto)
		end
	end
	local words = CreateFrame("Frame", nil, frame)
	words:SetAllPoints()
	words:SetFrameLevel(frame:GetFrameLevel() + 5)
	frame.text = words:CreateFontString(nil, "OVERLAY")
	frame.text:SetPoint("TOPLEFT", PREVIEW_PAD_X, -PREVIEW_PAD_Y)
	frame.text:SetJustifyH("LEFT")
	frame.text:SetWordWrap(true)
	return frame
end

local function DressPreviewBubble(frame, look, words, color, most)
	local font = _G.ChatBubbleFont or _G.GameFontHighlightLarge
	local file, height, flags = font:GetFont()
	local text = frame.text
	if file and height then
		local outline = tonumber(look.bubblesOutline) or 0
		file, flags = ns.BubbleFont(look, file, flags)
		ns.SetTextFont(text, file, height * (tonumber(look.bubblesTextScale) or 1), flags, font)
		if outline == 3 then
			text:SetShadowColor(0, 0, 0, 1)
			text:SetShadowOffset(SHADOW_X, SHADOW_Y)
		else
			text:SetShadowColor(font:GetShadowColor())
			text:SetShadowOffset(font:GetShadowOffset())
		end
	end
	text:SetTextColor(color.r or 1, color.g or 1, color.b or 1)
	text:SetWidth(most)
	text:SetText(words)
	local wide = text:GetStringWidth()
	if type(wide) == "number" and wide < most then text:SetWidth(math.ceil(wide) + 2) end
	frame:SetSize(text:GetWidth() + PREVIEW_PAD_X * 2, text:GetStringHeight() + PREVIEW_PAD_Y * 2)
	-- (With a theme, as the bubbles in the world are: the game's art, tinted.)
	local tint = ns.BubbleThemeTint(look)
	local own = not tint and ns.BubbleBackColor(look)
	local boxed = look.bubblesBack ~= "none"
	ns.DressBubbleSkin(frame.skin, look)
	frame.skin:SetShown(boxed and own ~= nil and own ~= false)
	frame.skin.tail:ClearAllPoints()
	frame.skin.tail:SetPoint("TOP", frame.skin, "BOTTOM", -20, frame.skin.tailOurs and frame.skin.tailTop or frame.skin.tailInto)
	if frame.game then
		frame.game:SetShown(boxed and not own)
		frame.game:SetAlpha(tonumber(look.bubblesAlpha) or 1)
		frame.game.tail:SetShown(look.bubblesTail and true or false)
		for _, region in ipairs({ frame.game:GetRegions() }) do
			if region:GetObjectType() == "Texture" then ns.TintBubbleArt(region, tint) end
		end
	end
end

function ns.MakeBubblePreview(parent, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 190)
	if holder.SetClipsChildren then holder:SetClipsChildren(true) end
	local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetPoint("TOPLEFT", 6, -5)
	caption:SetText(ns.L["Preview"])
	caption.searchSkip = true
	local say, yell = PreviewBubble(holder), PreviewBubble(holder)
	say:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 40, 80)
	yell:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -40, 40)
	function holder:Refresh()
		ns.StyleScene(self, 0.5, 0.85)
		local look = Look()
		local info = _G.ChatTypeInfo or {}
		DressPreviewBubble(say, look, ns.L["Has anyone seen my turnip? It was right here a moment ago."],
			info.SAY or { r = 1, g = 1, b = 1 }, 220)
		DressPreviewBubble(yell, look, ns.L["For the Alliance!"], info.YELL or { r = 1, g = 0.25, b = 0.25 }, 220)
	end
	holder:SetScript("OnShow", holder.Refresh)
	return holder
end
