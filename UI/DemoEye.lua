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
	atmoTime = { "Time of day", "The colors of the day, from dawn to night." },
	atmoZones = { "Zones", "A few of the zones' colors, one after another." },
	atmoColor = { "Color tint", "A few of the color looks, one after another." },
	atmoWeather = { "Weather", "Rain, snow and a sandstorm on the screen." },
	screenEffects = { "Screen Effects", "The vignette, glow and haze, each strong and then as you have it." },
	atmoAudio = { "Audio", "Music fading in and out, as with a camera." },
	range = { "Range Vision", "An enemy walks in to you and back out." },
	quest = { "Quest Vision", "Plays a short quest." },
	cardMoments = { "Card Vision", "Title cards when you enter a new zone, level up or start a fight." },
	vitalsFall = { "Vitals Vision", "The screen's edges close in as your health drops." },
	craft = { "Craft Vision", "A sample craft for each profession you know, three at most." },
	camera = { "Auto Cams", "The camera moves on its own at quiet moments: on flights, when you go AFK, by a campfire." }, -- (the welcome window: "Camera")
	camSkyride = { "Skyriding Cam", "The camera's moves as you take off, surge, halt and land." },
	camQuick = { "Quick Cams", "Three of the moves, one after another." },
	camControls = { "Controls", "The camera as you talk to someone, turn, look around and scroll." },
	duel = { "Duel Vision", "In CineMode, the nameplates of players dueling near you show, every duel at once." },
}
-- A demo in steps (Atmosphere/AtmosphereDemos.lua): key = fn() -> its steps ({ name } each), the room for the words beside
-- them (nil: none). The notice names them all, the one playing lit: ns.DemoNoticeStep(index, words).
ns.DemoSteps = {}
ns.DemoLow = {} -- [key] = true: the notice at the bottom of the screen, what it plays being at the top
ns.DemoNames = {} -- (a page's own demos, ns.ShowMeAdd: key = { name, line }, said as the page says them)
local says = {} -- (key -> fn() giving its name and line, asked as it's shown: UI/InterfaceDemos.lua's)
function ns.DemoSay(key, fn) says[key] = fn end
function ns.DemoInfo(key)
	if says[key] then return says[key]() end
	local named = ns.DemoNames[key]
	if named then return named[1], named[2] end
	local own = EXTRA[key]
	if own then return L[own[1]], L[own[2]] end
	if ns.WelcomeDemoInfo then return ns.WelcomeDemoInfo(key) end
end

-- What plays a list row's own demo (Visions/VisionDemos.lua, Camera/CameraDemos.lua): one at a time, a draw a frame.
-- ns.DemoAdd(key, def): def { seconds = fn(), begin = fn() giving the run, switches, sets, blocked, profile }.
-- A run: { draw = fn(t) giving true to end it, stop, card }.
local player = CreateFrame("Frame")
local playing -- the run, with its key, startAt, seconds, hold
local function DemoStop()
	local was = playing
	if not was then return end
	playing = nil
	ns.SetOnUpdate(player, nil)
	player:UnregisterEvent("PLAYER_REGEN_DISABLED")
	if was.card then was.card:Hide() end
	if was.stop then was.stop() end
end
local function DemoUpdate()
	local run = playing
	if not run then return end
	local t = run.hold or GetTime() - run.startAt
	if t >= run.seconds or run.draw(t) then DemoStop() end
end
-- (A fight: it ends before the lock, the Settings window with it.)
player:SetScript("OnEvent", function() if playing then ns.StopShowMe() end end)
function ns.DemoAdd(key, def)
	ns.ShowMeAdd(key, { fade = true, seconds = function() return def.seconds() + 0.5 end, switches = def.switches, sets = def.sets,
		blocked = def.blocked, profile = def.profile,
		start = function()
			local run = def.begin()
			run.key, run.seconds = key, def.seconds()
			DemoStop()
			run.startAt = GetTime()
			playing = run
			player:RegisterEvent("PLAYER_REGEN_DISABLED")
			ns.SetOnUpdate(player, DemoUpdate, DemoStop)
		end,
		running = function() return playing ~= nil and playing.key == key end,
		stop = DemoStop })
end
function ns.DemoPlaying() return playing end -- (the tests'; its hold: held that many seconds in, for a shot)

-- A page's picture as a card on the screen. Not UIParent's child: CineMode fades that. made: one made already (an Interface
-- page's, UI/ShowPicture.lua), its fx what's drawn on it.
local MOST, SHARE = 1.5, 0.7 -- (its size over the page's, and how much of the screen's width it may take)
function ns.DemoCard(how, made)
	local card = made or ns.PictureFrame(nil, how)
	card:SetFrameStrata("DIALOG")
	card:SetPoint("CENTER", ns.ScreenFrame(), "CENTER", 0, 0)
	-- (To be watched: nothing on it to drag or point at.)
	local cover = CreateFrame("Frame", nil, card)
	cover:SetAllPoints()
	cover:SetFrameLevel(card.fx:GetFrameLevel() + 60)
	cover:EnableMouse(true)
	card:Hide()
	return card
end
function ns.ShowDemoCard(card)
	local ui = UIParent:GetEffectiveScale()
	card:SetScale(ui * math.min(MOST, UIParent:GetWidth() * SHARE / card.width))
	card:Show()
end

-- The notice, for the demo an Overview eye started (menuKey).
local STEP_GAP = 16
local notice, menuKey, listening
local function UpdateNotice()
	local key = ns.ShowMeNow and ns.ShowMeNow()
	if not (menuKey and key == menuKey) then
		menuKey = nil
		if notice then notice:Hide() end
		return
	end
	if not notice then
		notice = CreateFrame("Frame", nil, nil)
		notice:SetFrameStrata("FULLSCREEN_DIALOG")
		ns.CardBox(notice, { 0.07, 0.07, 0.08, 0.95 }, { GOLD[1], GOLD[2], GOLD[3], 1 }, 10)
		notice.steps = {}
		notice.says = notice:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		notice.says:SetJustifyH("RIGHT")
		notice.says:SetWordWrap(false)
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
	local low = ns.DemoLow[key]
	notice:ClearAllPoints()
	notice:SetPoint(low and "BOTTOM" or "TOP", ns.ScreenFrame(), low and "BOTTOM" or "TOP", 0, low and 24 or -60)
	notice:SetScale(UIParent:GetEffectiveScale())
	local list, room
	if ns.DemoSteps[key] then list, room = ns.DemoSteps[key]() end
	notice.line:SetShown(not list)
	notice.says:SetShown(room ~= nil)
	notice.says:SetText("")
	for i = 1, math.max(#notice.steps, list and #list or 0) do
		local text = notice.steps[i]
		if not text then
			text = notice:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			if i == 1 then
				text:SetPoint("TOPLEFT", notice.title, "BOTTOMLEFT", 0, -5)
			else
				text:SetPoint("LEFT", notice.steps[i - 1], "RIGHT", STEP_GAP, 0)
			end
			notice.steps[i] = text
		end
		text:SetText(list and list[i] and list[i].name or "")
		text:SetShown(list ~= nil and list[i] ~= nil)
	end
	if list then
		notice.title:SetText(label or key)
		local w = -STEP_GAP
		for i = 1, #list do w = w + notice.steps[i]:GetStringWidth() + STEP_GAP end
		w = math.max(w, notice.title:GetStringWidth())
		if room then
			notice.says:SetWidth(room)
			notice.says:ClearAllPoints()
			notice.says:SetPoint("RIGHT", notice.stop, "LEFT", -14, 0)
			w = w + STEP_GAP + room
		end
		notice:SetSize(w + 14 + 14 + 72 + 12, notice.title:GetStringHeight() + notice.steps[1]:GetStringHeight() + 25)
		ns.DemoNoticeStep(1, "")
		notice:Show()
		return
	end
	notice.title:SetText((L["Playing %s"]):format("|cffffd100" .. (label or key) .. "|r"))
	notice.line:SetWidth(0)
	notice.line:SetText(line or "")
	local w = math.max(notice.title:GetStringWidth(), math.min(520, notice.line:GetStringWidth()))
	notice.line:SetWidth(w)
	notice:SetSize(w + 14 + 12 + 72 + 16, notice.title:GetStringHeight() + notice.line:GetStringHeight() + 25)
	notice:Show()
end
function ns.DemoNoticeStep(index, words)
	if not notice then return end
	for i, text in ipairs(notice.steps) do
		local c = i == index and WHITE or i < index and SOFT or DIM
		text:SetTextColor(c[1], c[2], c[3])
	end
	notice.says:SetText(words or "")
end
function ns.DemoNotice() return notice end -- (the tests')

-- Ends the demo an Overview eye started (the settings closing: its window is faded).
function ns.DemoEyeStop()
	if menuKey and ns.ShowMeRunning and ns.ShowMeRunning(menuKey) then ns.StopShowMe() end
end

-- An eye for demo (a ShowMe key), parented to parent. opts.size: its width (20);
-- opts.fade: a function giving the frame to fade while it plays (nil: none);
-- opts.hide: true to take that frame all the way out;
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
		ns.ShowMe(demo, opts.fade and opts.fade() or nil, true, nil, opts.hide and "hide" or true) -- (every demo fades the window)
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
