-- The demo eye (2026-12-18, the user: "could we add the demo eyes to our menu"): the
-- welcome window's button for a demo, now one made here for it and the Overview's
-- rows alike (Tools/overview-eyes-plan.md). The game's green group finder eye in its
-- ring (the user 2026-12-08: "i like the default green eye"; the bare triangle read
-- as "this row opens"). Pointed at (its row, anywhere on it), it looks round once;
-- while its demo plays it keeps searching (a click stops it); greyed and faint while
-- it can't play. Its flipbooks are the game's own LFGEyeTemplate's
-- (Blizzard_LFGUtil/Mainline/LFGEye.xml), looked up once; a client without them keeps
-- the play triangle.
--
-- A click is ns.ShowMe(demo, the frame to fade, true, nil, true): ShowMe.lua plays it on
-- the real screen with that frame faded (every demo fades it, the user 2026-12-08).
--
-- The notice (the welcome window's, for a demo it started: Welcome.lua UpdateNotice) for
-- one an Overview eye started: its name and line at the top of the screen and Stop, not a
-- child of UIParent (a fading UI demo fades all of that). Made the first time one is
-- clicked; shown only while that demo plays.
--
-- Cost: an eye is made once with its row (a button, two textures, two flipbook groups);
-- ShowMeRunning / ShowMeBlocked are read when asked (a paint, the mouse coming on its
-- row), nothing per frame, no garbage but the notice's one string a demo.
local _, ns = ...
local L = ns.L

local EYE = "groupfinder-eye-single"
local EYE_HOVER = { atlas = "groupfinder-eye-flipbook-mouseover", rows = 1, cols = 12, frames = 12, seconds = 0.4 }
local EYE_LOOP = { atlas = "groupfinder-eye-flipbook-searching", rows = 8, cols = 11, frames = 80, seconds = 2 }
ns.DEMO_EYE = { atlas = EYE, hover = EYE_HOVER.atlas, loop = EYE_LOOP.atlas } -- (the tests')
local PLAY = "Interface\\OptionsFrame\\VoiceChat-Play" -- (the game's own play triangle, where there's no eye)
local WHITE, SOFT, DIM, GOLD = { 1, 1, 1 }, { 0.78, 0.78, 0.78 }, { 0.5, 0.5, 0.52 }, { 1, 0.82, 0 }

local eyeKnown
local function EyeAtlas()
	if eyeKnown == nil then
		local info = C_Texture and C_Texture.GetAtlasInfo
		eyeKnown = (info and info(EYE) and info(EYE_HOVER.atlas) and info(EYE_LOOP.atlas)) and true or false
	end
	return eyeKnown
end

-- One of the eye's flipbooks: a texture over the eye, hidden till played, and its
-- animation (the engine turns the frames: no Lua per frame). Nil where the client
-- can't make a FlipBook animation.
local function EyeFlipBook(b, def, loop)
	local tex = b:CreateTexture(nil, "OVERLAY")
	tex:SetAllPoints(b.icon)
	tex:SetAtlas(def.atlas)
	tex:Hide()
	local group = tex:CreateAnimationGroup()
	local ok, anim = pcall(group.CreateAnimation, group, "FlipBook")
	if not (ok and anim and anim.SetFlipBookFrames) then return nil end
	anim:SetFlipBookRows(def.rows)
	anim:SetFlipBookColumns(def.cols)
	anim:SetFlipBookFrames(def.frames)
	anim:SetFlipBookFrameWidth(0)
	anim:SetFlipBookFrameHeight(0)
	anim:SetDuration(def.seconds)
	group:SetLooping(loop and "REPEAT" or "NONE")
	group.tex = tex
	return group
end

-- What the notice says of a demo: its name and one line. The welcome window's lists have
-- most (Welcome.lua's ns.WelcomeDemoInfo); these two it has none of.
local EXTRA = {
	screenEffects = { "Vignette", "Darkens the edges of the screen." },
	mouseoverUnits = { "Mouseover", "Mouse over the spot where your unit frames sit and they come back, along with their group." },
	mouseoverPrd = { "Mouseover", "Mouse over the spot where your personal resource bars sit and they come back." },
	mouseoverParty = { "Mouseover", "Mouse over the spot where your party and raid frames sit and they come back. Without a group, a party of its own shows." },
	mouseoverGamepad = { "Mouseover", "Mouse over the spot where your gamepad frames sit and they come back." },
	mouseoverBuffs = { "Mouseover", "Mouse over the spot where your buffs sit and they come back." },
	duel = { "Duel Vision", "In CineMode, the nameplates of players dueling near you show, every duel at once." },
}
ns.DemoNames = {} -- (a page's own demos, ns.ShowMeAdd: key = { name, line }, said as the page says them)
function ns.DemoInfo(key)
	local named = ns.DemoNames[key]
	if named then return named[1], named[2] end
	local own = EXTRA[key]
	if own then return L[own[1]], L[own[2]] end
	if ns.WelcomeDemoInfo then return ns.WelcomeDemoInfo(key) end
end

-- The notice, for the demo an Overview eye started (menuKey).
local notice, menuKey, listening
local function UpdateNotice()
	local key = ns.ShowMeNow and ns.ShowMeNow()
	if not (menuKey and key == menuKey) then
		menuKey = nil
		if notice then notice:Hide() end
		return
	end
	if not notice then
		notice = CreateFrame("Frame", nil, nil, BackdropTemplateMixin and "BackdropTemplate")
		notice:SetFrameStrata("FULLSCREEN_DIALOG")
		notice:SetPoint("TOP", ns.ScreenFrame(), "TOP", 0, -60)
		if notice.SetBackdrop then
			notice:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
			notice:SetBackdropColor(0.07, 0.07, 0.08, 0.95)
			notice:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
		end
		notice.title = notice:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		notice.title:SetPoint("TOPLEFT", 14, -10)
		notice.line = notice:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		notice.line:SetPoint("TOPLEFT", notice.title, "BOTTOMLEFT", 0, -5)
		notice.line:SetTextColor(SOFT[1], SOFT[2], SOFT[3])
		notice.line:SetJustifyH("LEFT")
		notice.stop = CreateFrame("Button", nil, notice, "UIPanelButtonTemplate")
		notice.stop:SetText(L["Stop"])
		notice.stop:SetSize(72, 24)
		notice.stop:SetPoint("RIGHT", -12, 0)
		notice.stop:SetScript("OnClick", function() ns.StopShowMe() end)
	end
	local label, line = ns.DemoInfo(key)
	notice:SetScale(UIParent:GetEffectiveScale())
	notice.title:SetText((L["Playing %s"]):format("|cffffd100" .. (label or key) .. "|r"))
	notice.line:SetWidth(0)
	notice.line:SetText(line or "")
	local w = math.max(notice.title:GetStringWidth(), math.min(460, notice.line:GetStringWidth()))
	notice.line:SetWidth(w)
	notice:SetSize(w + 14 + 12 + 72 + 16, notice.title:GetStringHeight() + notice.line:GetStringHeight() + 25)
	notice:Show()
end
function ns.DemoNotice() return notice end -- (the tests')

-- Ends the demo an Overview eye started (the settings closing: its window is faded).
function ns.DemoEyeStop()
	if menuKey and ns.ShowMeRunning and ns.ShowMeRunning(menuKey) then ns.StopShowMe() end
end

-- An eye for demo (a ShowMe key), parented to parent. opts.size: its width (20);
-- opts.fade: a function giving the frame to fade while it plays (nil: none);
-- opts.notice: true where the notice here is the one that says what plays (the
-- Overview's; the welcome window has its own).
function ns.MakeDemoEye(parent, demo, opts)
	opts = opts or {}
	local size = opts.size or 20
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("CENTER")
	b.eye = EyeAtlas()
	if b.eye then
		b.icon:SetAtlas(EYE)
		b.icon:SetSize(size, size)
		b.hoverAnim = EyeFlipBook(b, EYE_HOVER, false)
		b.loopAnim = EyeFlipBook(b, EYE_LOOP, true)
		if b.hoverAnim then
			-- (Its look round over: the still eye again, unless it plays now.)
			b.hoverAnim:SetScript("OnFinished", function(group)
				group.tex:Hide()
				if not b.running then b.icon:Show() end
			end)
		end
	else
		b.icon:SetTexture(PLAY)
		b.icon:SetSize(12, 12)
	end
	b.demo = demo
	function b:Update()
		local running = ns.ShowMeRunning and ns.ShowMeRunning(demo)
		local blocked = not running and ns.ShowMeBlocked and ns.ShowMeBlocked(demo, true)
		running = running and true or false
		local changed = running ~= self.running or blocked ~= self.blocked
		self.running, self.blocked = running, blocked
		-- (Its demo started or ended with the mouse still on it: its tooltip says so. It kept the
		-- line it came up with, the user 2026-12-25.)
		if changed and self.ShowTip and GameTooltip:IsOwned(self) then self.ShowTip() end
		if not self.eye then
			local c = blocked and DIM or running and GOLD or SOFT
			self.icon:SetVertexColor(c[1], c[2], c[3])
			return
		end
		self.icon:SetDesaturated(blocked and true or false)
		self.icon:SetAlpha(blocked and 0.4 or 1)
		local loop = self.loopAnim
		if running and loop then
			if self.hoverAnim then self.hoverAnim:Stop() self.hoverAnim.tex:Hide() end
			self.icon:Hide()
			loop.tex:Show()
			if not loop:IsPlaying() then loop:Play() end
		else
			if loop then loop:Stop() loop.tex:Hide() end
			if not (self.hoverAnim and self.hoverAnim:IsPlaying()) then self.icon:Show() end
		end
	end
	b:SetScript("OnClick", function(self)
		self:Update() -- (a fight begun since: asked now)
		if self.blocked then return end
		if opts.notice then
			menuKey = demo
			if not listening and ns.ShowMeListen then
				listening = true
				ns.ShowMeListen(UpdateNotice)
			end
		end
		ns.ShowMe(demo, opts.fade and opts.fade() or nil, true, nil, true) -- (every demo fades the window)
	end)
	-- Its look round: when the mouse comes onto its row, anywhere on it (the user
	-- 2026-12-08: the eye alone was too small a spot). The row's Lit calls it.
	function b:LookRound()
		if not self.eye then
			if not self.blocked then self.icon:SetVertexColor(WHITE[1], WHITE[2], WHITE[3]) end
		elseif self.hoverAnim and not (self.blocked or self.running or self.hoverAnim:IsPlaying()) then
			self.icon:Hide()
			self.hoverAnim.tex:Show()
			self.hoverAnim:Play()
		end
	end
	-- A tooltip of its own, for an eye whose row has none: name, and line while a click plays it.
	function b:SetTip(name, line)
		function b.ShowTip()
			GameTooltip:SetText(name, 1, 0.82, 0)
			GameTooltip:AddLine(b.blocked or (b.running and L["Click to stop it."] or line), 1, 1, 1, true)
			GameTooltip:Show()
		end
		self.RowEnter = function()
			self:LookRound()
			self:Update()
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			self.ShowTip()
		end
		self.RowLeave = function() GameTooltip:Hide() end
	end
	b:SetScript("OnEnter", function(self)
		if self.RowEnter then self.RowEnter() else self:LookRound() end
	end)
	-- (No tooltip of its own unless SetTip gave one: its row's, RowEnter/RowLeave, set by the row, called from
	-- its own scripts so GetScript runs them too.)
	b:SetScript("OnLeave", function(self)
		self:Update()
		if self.RowLeave then self.RowLeave() end
	end)
	return b
end
