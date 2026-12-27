-- /cine debug offhandscreen: with a stand-in for Offhand's Mainhand screen (the left
-- half of the window, the way a spanned window leaves the game on one monitor), which
-- of our full-screen things stay on it and which still reach the other half. A player
-- (2026-12-18, Offhand spanned across two monitors): "the effects spill into the Offhand
-- area" after v2.1.61 put the letterbox, tint and the other ns.CoverWorld frames on the
-- game's screen (Support/Offhand.lua). Which effect it is isn't known: Visions/Cards.lua's
-- card frames, Combat/Damage/Emote Vision and Flight Line are placed from UIParent. No
-- Offhand needed: ns.GameScreen is set to the stand-in here and put back after. Hands
-- off, nothing to click. Steps:
--   1 standin  the game screen set to the left half (a gold outline on it); every
--              ns.CoverWorld frame refits onto it (PASS/FAIL)
--   2 anchors  every frame of ours, named or not, still anchored to the whole window
--              (not in the covers): listed, FAIL for each Cinematic-named one
--   3 cards    a zone card and a combat card forced on, a shot; every visible piece
--              of the card frames, left to right, against the screen: SPILL or in
--   4 visions  what else of ours is on screen past the stand-in's right edge
--   5 overflow the full-screen Visions (near death in Fire, teleport, low breath) on a
--              game screen at the window's bottom right, as a player's was (2026-12-27):
--              every cover cuts what's past its edges (ns.FitWorldCover), a shot of each
--              Vision (nothing outside the gold lines), none cuts once the span is off.
--              Run qd7e5 showed the spill, and that the cut stops it
-- Into CinematicDB.offhandScreenTestLog. Dev copy only.
local _, ns = ...

local area, orig, standIn, taken -- (the outline frame, the game's ns.GameScreen before, ours set, orig kept)

local function RectRaw(frame)
	local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	if not (l and r and t and b) then return nil end
	local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return l * s, r * s, t * s, b * s
end
local function Rect(frame)
	local ok, l, r, t, b = pcall(RectRaw, frame)
	if ok then return l, r, t, b end
end

local function Who(frame)
	local name = frame:GetName()
	if name then return name end
	local parent = frame:GetParent()
	local text, tex
	for _, region in ipairs({ frame:GetRegions() }) do
		if not text and region.GetText and region:GetText() then text = region:GetText() end
		if not tex and region.GetTexture and region:GetTexture() then tex = tostring(region:GetTexture()) end
	end
	return ("(unnamed, parent %s, strata %s, level %d%s%s)"):format(parent and parent:GetName() or "?",
		frame:GetFrameStrata(), frame:GetFrameLevel(), text and (", text " .. text:sub(1, 24)) or "",
		tex and (", tex " .. tex:sub(1, 40)) or "")
end

-- (corner: the bottom right 62% by 60% of the window, not its left half.)
local function Stand(on, corner)
	if on then
		standIn = true
		local w, h = UIParent:GetWidth() / 2, UIParent:GetHeight()
		if corner then w, h = UIParent:GetWidth() * 0.62, h * 0.6 end
		if not area then
			area = CreateFrame("Frame", "CinematicOffhandTestArea", UIParent)
			area:SetFrameStrata("TOOLTIP")
			area:EnableMouse(false)
			for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 3 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 3 } }) do
				local line = area:CreateTexture(nil, "OVERLAY")
				line:SetColorTexture(1, 0.82, 0, 1)
				line:SetPoint(edge[1]); line:SetPoint(edge[2]); line:SetHeight(edge[4])
			end
			local right = area:CreateTexture(nil, "OVERLAY")
			right:SetColorTexture(1, 0.82, 0, 1)
			right:SetPoint("TOPRIGHT"); right:SetPoint("BOTTOMRIGHT"); right:SetWidth(3)
			local left = area:CreateTexture(nil, "OVERLAY")
			left:SetColorTexture(1, 0.82, 0, 1)
			left:SetPoint("TOPLEFT"); left:SetPoint("BOTTOMLEFT"); left:SetWidth(3)
		end
		area:ClearAllPoints()
		local point = corner and "BOTTOMRIGHT" or "TOPLEFT"
		area:SetPoint(point, UIParent, point)
		area:SetSize(w, h)
		area:Show()
		if not taken then orig, taken = ns.GameScreen, true end
		local left = corner and UIParent:GetWidth() - w or 0
		ns.GameScreen = function() return area, w, h, left, corner and 0 or UIParent:GetHeight() - h end
	else
		if standIn then ns.GameScreen = orig end
		taken = nil
		standIn = nil
		if area then area:Hide() end
	end
	ns.letterboxDirty = true
	if ns.RefitWorldCovers then ns.RefitWorldCovers() end
end

-- (Frames anchored to the whole window: two points, or all, on UIParent, zero offsets.)
local function WholeWindowRaw(frame)
	local n = frame:GetNumPoints()
	if n == 0 then return false end
	local full = 0
	for i = 1, n do
		local _, rel, _, x, y = frame:GetPoint(i)
		if rel == UIParent and (x or 0) == 0 and (y or 0) == 0 then full = full + 1 end
	end
	return full == n and n >= 2
end
-- (Some of the game's frames refuse a measure: "Can't measure restricted regions".
-- Nothing here yields, so a pcall is fine: those frames read as not ours.)
local function WholeWindow(frame)
	local ok, whole = pcall(WholeWindowRaw, frame)
	return ok and whole
end

-- How many covers there are, and how many cut what's past their edges (the game's own answer).
local function Cutting()
	local total, cut = 0, 0
	for frame in pairs(ns.worldCovers or {}) do
		total = total + 1
		if frame:DoesClipChildren() then cut = cut + 1 end
	end
	return total, cut
end

-- (Drawn textures under the covers: how many reach past the game screen, the furthest.)
local function PastEdges(aL, aR, aT, aB)
	local count, past, most = 0, 0, 0
	local function Walk(frame)
		for _, region in ipairs({ frame:GetRegions() }) do
			if region:IsObjectType("Texture") and region:IsVisible() then
				local l, rt, t, b = Rect(region)
				if l then
					count = count + 1
					local out = math.max(aL - l, rt - aR, t - aT, aB - b)
					if out > 1 then past = past + 1 end
					most = math.max(most, out)
				end
			end
		end
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsVisible() then Walk(child) end
		end
	end
	for frame in pairs(ns.worldCovers or {}) do
		if frame:IsVisible() then Walk(frame) end
	end
	return count, past, most
end

local VISIONS = {
	{ name = "near death, Fire", ready = function() return ns.FlashVitals end, up = 2.5,
		play = function() ns.FlashVitals(12, 0.3, 0.3) end, stop = function() ns.StopVitalsFlash() end },
	{ name = "teleport", ready = function() return ns.TestTeleportVision end, up = 1.5,
		play = function() ns.TestTeleportVision(3, true) end,
		stop = function() if ns.TeleportVisionTesting() then ns.TestTeleportVision() end end },
	{ name = "low breath", ready = function() return ns.TestBreathVision end, up = 7,
		play = function() ns.TestBreathVision() end, stop = function() ns.StopBreathVisionTest() end },
}

local function StopVisions()
	for _, vision in ipairs(VISIONS) do
		if vision.ready() then vision.stop() end
	end
end

ns.TestKit.Define({
	name = "offhandscreen",
	key = "offhandScreenTest",
	title = "Offhand game screen",
	about = "a stand-in for Offhand's Mainhand screen: which full-screen things of ours still reach the other half",
	files = { "Support/Offhand.lua", "Effects.lua", "Visions/Cards.lua", "Atmosphere/LowHealth.lua",
		"Atmosphere/ScreenEffects.lua", "Atmosphere/TeleportVision.lua", "Atmosphere/BreathVision.lua" },
	settings = { "lowHealthTheme", "teleportVision" },
	gamepad = false,
	context = function() return "stand-in game screen: the left half of the window" end,
	putBack = function()
		StopVisions()
		Stand(false)
		return "game screen stand-in taken off"
	end,
	steps = {
		{ key = "standin", title = "game screen set to the left half", run = function(r)
			Stand(true)
			r:Keep("standin", true)
			local screen, w, h = ns.GameScreen()
			r:Verdict(screen == area and w > 1 and h > 1, ("ns.GameScreen is the stand-in: %.0fx%.0f of %.0fx%.0f"):format(
				w or 0, h or 0, UIParent:GetWidth(), UIParent:GetHeight()))
			local total, off = 0, 0
			for frame in pairs(ns.worldCovers or {}) do
				total = total + 1
				local _, rel = frame:GetPoint(1)
				if rel ~= area then
					off = off + 1
					r:Log("cover not on the stand-in: " .. Who(frame))
				end
			end
			r:Verdict(total > 0 and off == 0, ("%d cover frames, %d not on the game screen"):format(total, off))
		end },
		{ key = "anchors", title = "frames still on the whole window", run = function(r)
			local found = 0
			local frame = EnumerateFrames()
			while frame do
				if frame ~= UIParent and frame ~= WorldFrame and not (ns.worldCovers and ns.worldCovers[frame])
					and not frame:IsForbidden() and WholeWindow(frame) then
					local name = frame:GetName() or ""
					local ours = name:find("^Cinematic") ~= nil
					local text = ("%s shown=%s alpha=%.2f strata=%s"):format(Who(frame), tostring(frame:IsShown()),
						frame:GetAlpha(), frame:GetFrameStrata())
					if ours then
						found = found + 1
						r:Verdict(false, "ours, on the whole window: " .. text)
					elseif not name:find("^[A-Z]") or name:find("Cinematic") then
						r:Log("whole window, not named ours: " .. text)
					end
				end
				frame = EnumerateFrames(frame)
			end
			r:Log(("named Cinematic frames on the whole window: %d (the card frames are made when a card first plays: step 3)"):format(found))
		end },
		{ key = "cards", title = "cards on the game screen", run = function(r)
			local aL, aR = Rect(area)
			local function Fire(id, card)
				local ok, err = pcall(ns.Cards.Fire, id, card, true)
				r:Log(("Cards.Fire %s: %s %s"):format(id, tostring(ok), ok and "" or tostring(err)))
			end
			Fire("zone", { name = GetRealZoneText() or "Zone", sub = GetSubZoneText() or "" })
			Fire("combatIn", ns.CardSample and ns.CardSample("combatIn") or { name = "Combat" })
			r:Sleep(1.2)
			r:Shot("cards up, the gold line is the game screen's right edge")
			local pieces, spill = 0, 0
			local function Walk(frame, depth)
				if depth > 6 or frame:IsForbidden() then return end
				for _, child in ipairs({ frame:GetChildren() }) do
					if child:IsVisible() then Walk(child, depth + 1) end
				end
				for _, region in ipairs({ frame:GetRegions() }) do
					if region:IsVisible() and region.GetText and region:GetText() and region:GetText() ~= "" then
						local l, rt = Rect(region)
						if l then
							pieces = pieces + 1
							local out = rt > aR + 1 or l < aL - 1
							if out then spill = spill + 1 end
							r:Log(("card text %q: %.0f to %.0f (screen %.0f to %.0f) %s"):format(region:GetText():sub(1, 30), l, rt, aL, aR,
								out and "SPILL" or "in"))
						end
					end
				end
			end
			-- (The slots' frames are named CinematicCard and CinematicCard_<spot>.)
			local frame = EnumerateFrames()
			while frame do
				local name = frame.GetName and frame:GetName() or nil
				if name and name:find("^CinematicCard") and frame.IsShown and frame:IsShown() then Walk(frame, 0) end
				frame = EnumerateFrames(frame)
			end
			local named = _G.CinematicCard
			if named then
				local l, rt = Rect(named)
				r:Log(("CinematicCard frame: %s to %s, shown=%s, anchored to %s"):format(tostring(l and math.floor(l)),
					tostring(rt and math.floor(rt)), tostring(named:IsShown()), (select(2, named:GetPoint(1)) or UIParent) == UIParent
					and "the whole window" or "something else"))
			end
			r:Verdict(pieces > 0, ("%d card texts found on screen"):format(pieces))
			r:Verdict(spill == 0, ("%d of them past the game screen's edge (SPILL)"):format(spill))
		end },
		{ key = "visions", title = "anything else of ours past the edge", run = function(r)
			local aL, aR = Rect(area)
			local count = 0
			local frame = EnumerateFrames()
			while frame do
				local name = frame.GetName and frame:GetName() or nil
				if name and name:find("^Cinematic") and frame ~= area and frame.IsVisible and frame:IsVisible()
					and not (frame.IsForbidden and frame:IsForbidden()) then
					local l, rt = Rect(frame)
					if l and rt - l > 20 and rt - l < UIParent:GetWidth() * 0.95 and (rt > aR + 1 or l < aL - 1) then
						count = count + 1
						r:Verdict(false, ("%s: %.0f to %.0f, past the game screen (%.0f to %.0f)"):format(name, l, rt, aL, aR))
					end
				end
				frame = EnumerateFrames(frame)
			end
			r:Verdict(count == 0, ("%d named visible frames of ours reach past the game screen's edge"):format(count))
		end },
		{ key = "overflow", title = "Visions' art past the game screen's edges", run = function(r)
			r:Keep("standin", true)
			Stand(true, true)
			r:Set("lowHealthTheme", "fire")
			r:Set("teleportVision", true)
			r:Sleep(0.5)
			local aL, aR, aT, aB = Rect(area)
			r:Log(("game screen: %.0f to %.0f across, %.0f to %.0f up, of %.0fx%.0f"):format(aL, aR, aB, aT,
				UIParent:GetWidth(), UIParent:GetHeight()))
			local total, cut = Cutting()
			r:Verdict(total > 0 and cut == total, ("spanned: %d of %d covers cut at the game screen's edge"):format(cut, total))
			for _, vision in ipairs(VISIONS) do
				if not vision.ready() then
					r:Fail(vision.name .. ": not loaded, so not tested (Load Atmosphere)")
				else
					vision.play()
					r:Sleep(vision.up)
					-- (Rects read past the edges even when cut: some must, or the shot proves nothing.)
					local count, past, most = PastEdges(aL, aR, aT, aB)
					r:Verdict(past > 0, ("%s: %d textures up, %d made bigger than the game screen, by %.0f at most"):format(
						vision.name, count, past, most))
					r:Shot(vision.name .. ": nothing of it may show outside the gold lines")
					vision.stop()
					r:Sleep(0.6)
				end
			end
			Stand(false)
			total, cut = Cutting()
			r:Verdict(total > 0 and cut == 0, ("span off: %d of %d covers still cut"):format(cut, total))
		end },
	},
})
