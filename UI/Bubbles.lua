-- Cinematic: chat bubbles: whether one shows (chat's wait for it, Chat Cam's), and a bubble like the
-- game's for Emote Vision. How they look and where they show is the game's own: the page that wrote its
-- two options went 2026-12-26 (Tools/show-one-page-plan.md), the look (Style > Chat Bubbles) 2026-12-27.
local _, ns = ...
local CreateFrame, _, C_Timer = ns.TimedFile("UI/Bubbles.lua")

-- A bubble like the game's: its nine-slice where the client has one, else
-- the older bubble textures. (Emote Vision's.)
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

-- (The Chat Bubbles page wrote the game's two options over yours, and kept yours: put back once, the
-- page being gone. A frame on: after a cut off shoulder calibration's own.)
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_ENTERING_WORLD")
login:SetScript("OnEvent", ns.Profiled("chat bubbles event", function(self, event)
	self:UnregisterEvent(event)
	C_Timer.After(0, function()
		ns.RestoreCVar("chatBubbles")
		ns.RestoreCVar("chatBubblesParty")
	end)
end))
