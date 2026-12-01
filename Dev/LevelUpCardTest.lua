-- /cine debug levelupcard: our Level up card and the game's own level-up
-- banner (EventToastManagerFrame, Blizzard_FrameXML/EventToastManager.lua on
-- Forever) on screen together. The card doesn't hide the game's banner; it
-- moves down under it while it's up (CombatVision.lua's DodgeToast). Does it
-- clear it? (The user, 2026-12-01: "does our level up card override the
-- blizzard default one?") Steps 1-4 run themselves, step 5 only when asked
-- for by number:
--   1 game       what the game has for your level's banner
--                (C_EventToastManager.GetLevelUpDisplayToastsFromLevel), the
--                banner's spot, the card's look (place, style, size, offsets)
--                and whether it dodges there
--   2 alone      the card alone: where its words sit (baseline); a shot
--   3 bannerfirst the game's banner up (your level's own toast, shown in the
--                game's frame), the card 0.3 s after: no part of the card
--                over the banner (PASS/FAIL); a shot
--   4 cardfirst  the card first, the banner 1 s later: the card slides under
--                it, no overlap 1.5 s on (PASS/FAIL); a shot
--   5 real       (/cine debug levelupcard 5) a real level up: every 0.25 s
--                for 8 s, what's up (banner, card) and any overlap; two shots
-- Steps 3-4 show the banner by hand (the game's queue can't be filled by an
-- addon): the same toast frame from the game's own pool, set up with your
-- level's real toast info, then let go and put away at the end.
-- Into CinematicDB.levelUpCardTestLog. Dev copy only.
local _, ns = ...

local function Plain(value) return not (issecretvalue and issecretvalue(value)) end
local function Num(value)
	if type(value) ~= "number" then return tostring(value) end
	return Plain(value) and ("%.1f"):format(value) or "secret"
end
local function Toast() return _G.EventToastManagerFrame end
local function Screen() return _G.CinematicCard end
local function Cue() local screen = Screen() return screen and screen.cue end

-- A frame's or text's box in screen pixels: left, right, top, bottom (nil
-- if any side can't be read).
local function Box(part)
	if not (part and part.GetLeft) then return nil end
	local l, r, t, b = part:GetLeft(), part:GetRight(), part:GetTop(), part:GetBottom()
	local s = part.GetEffectiveScale and part:GetEffectiveScale() or 1
	for _, v in ipairs({ l, r, t, b, s }) do
		if type(v) ~= "number" or not Plain(v) then return nil end
	end
	return { l * s, r * s, t * s, b * s }
end
local function BoxText(box)
	if not box then return "unread" end
	return ("L%.0f R%.0f T%.0f B%.0f"):format(box[1], box[2], box[3], box[4])
end

-- The toast templates for the display types a level-up toast can have
-- (EventToastManager.lua's own table is local).
local TEMPLATES = {
	NormalSingleLine = "EventToastManagerNormalSingleLineTemplate",
	NormalBlockText = "EventToastManagerNormalBlockTextTemplate",
	NormalTitleAndSubTitle = "EventToastManagerNormalTitleAndSubtitleTemplate",
	NormalTextWithIcon = "EventToastWithIconNormalTemplate",
	LargeTextWithIcon = "EventToastWithIconLargeTextTemplate",
	SingleLineWithIcon = "EventToastManagerSingleLineWithIconTemplate",
	CapstoneUnlocked = "EventToastManagerCapstoneUnlockedTemplate",
}
local function TypeName(displayType)
	for name, value in pairs(Enum.EventToastDisplayType or {}) do
		if value == displayType then return name end
	end
	return tostring(displayType)
end

-- Your level's level-up toasts as the game has them (a list, maybe empty).
local function LevelToasts()
	local manager = _G.C_EventToastManager
	local api = manager and manager.GetLevelUpDisplayToastsFromLevel
	if not api then return {}, "no C_EventToastManager.GetLevelUpDisplayToastsFromLevel" end
	local ok, list = pcall(api, UnitLevel("player"))
	if not ok then return {}, tostring(list) end
	return type(list) == "table" and list or {}, nil
end

-- The game's banner shown with toast info: its own frame, its own pool.
local function ShowBanner(r)
	local frame, list = Toast(), LevelToasts()
	if not frame then r:Log("no EventToastManagerFrame on this client") return false end
	local info, template
	for _, each in ipairs(list) do
		template = TEMPLATES[TypeName(each.displayType)]
		if template then info = each break end
	end
	if not info then
		info = { title = ("Level %d"):format(UnitLevel("player")),
			subtitle = "Cinematic test", displayType = Enum.EventToastDisplayType.NormalTitleAndSubTitle }
		template = TEMPLATES.NormalTitleAndSubTitle
		r:Log("no level-up toast for your level with a known type: a made-up title and subtitle one")
	end
	local ok, err = pcall(function()
		frame:ReleaseToasts()
		frame:Reset()
		local toast = frame:GetToastFrame({ template = template, frameType = "FRAME" })
		frame.currentDisplayingToast = toast
		frame.shouldAnim = true
		frame:EnableBlackBGAnimation(true)
		frame:UpdateAnchor()
		frame:SetHideAutomatically(true)
		toast.hideAutomatically = true
		toast.toastInfo = info
		toast:ClearAllPoints()
		toast:SetPoint("CENTER", frame)
		toast:Setup(info)
		frame:SetColorTint(info.colorTint)
		frame:SetupButton(info.uiTextureKit)
		frame:Show()
		frame:Layout()
	end)
	r:Log(("banner shown: %s (%s, \"%s\" / \"%s\")%s"):format(tostring(ok), TypeName(info.displayType),
		tostring(info.title), tostring(info.subtitle), ok and "" or (" error " .. tostring(err))))
	return ok
end

local function HideBanner()
	local frame = Toast()
	if not frame then return end
	pcall(function()
		frame:StopToasting()
		frame:ReleaseToasts()
		frame.currentDisplayingToast = nil
	end)
end

local function BannerUp()
	local frame = Toast()
	return frame and ns.Flag(frame:IsVisible()) or false
end

-- The card's shown parts and their boxes.
local PARTS = { "text", "meta", "sub", "icon", "picture" }
local function CardParts()
	local cue, out = Cue(), {}
	if not (cue and cue.over and ns.Flag(cue.over:IsShown())) then return out end
	for _, key in ipairs(PARTS) do
		local part = cue[key]
		if part and part.IsShown and ns.Flag(part:IsShown()) then out[#out + 1] = { key = key, box = Box(part) } end
	end
	local top = cue.band and cue.band.top
	if top and ns.Flag(top:IsShown()) then out[#out + 1] = { key = "band", box = Box(top) } end
	return out
end

-- What's on screen now, one line, and the card parts over the banner.
local function Measure(r, label)
	local cue, banner = Cue(), BannerUp() and Box(Toast()) or nil
	local parts, over, highest = CardParts(), {}, nil
	local line = {}
	for _, part in ipairs(parts) do
		local b = part.box
		line[#line + 1] = part.key .. " " .. BoxText(b)
		if b and (highest == nil or b[3] > highest) then highest = b[3] end
		if b and banner and b[1] < banner[2] and b[2] > banner[1] and b[4] < banner[3] and b[3] > banner[4] then
			over[#over + 1] = part.key
		end
	end
	local current = ns.Cards.Current()
	r:Log(("%s: card %s (%s), dodges %s, pushed %s of %s; banner %s; card parts %s; gap under banner %s px; over it: %s")
		:format(label, current and tostring(current.id) or "none", current and tostring(current.name) or "-",
		tostring(cue and cue.toastable), Num(cue and cue.pushNow), Num(cue and cue.toastPush),
		banner and BoxText(banner) or (BannerUp() and "up, box unread" or "not up"),
		#line > 0 and table.concat(line, ", ") or "none shown",
		(banner and highest) and ("%.0f"):format(banner[4] - highest) or "-",
		#over > 0 and table.concat(over, ", ") or "nothing"))
	return over, banner ~= nil, #parts > 0
end

-- A shot with the kit's box out of it (run 1, q62bd 2026-12-01: the box sat
-- right over the game's banner, 229-315 px down, so no shot showed it).
local function Shot(r, label)
	local box = ns.padTestBox
	local was = box and box:IsShown()
	if was then box:Hide() end
	r:Shot(label, { behind = Screen() })
	if was then box:Show() end
	r:Log(("  (the kit's box %s for the shot)"):format(was and "hidden" or "not up"))
end

local function FireCard(r)
	local card = ns.CardSample("levelUp")
	local ok = ns.Cards.Fire("levelUp", card, true)
	r:Log(("card fired (forced, as its Test button): %s, \"%s\" / \"%s\""):format(tostring(ok), tostring(card.name),
		tostring(card.sub)))
end

local function Clear(r)
	ns.Cards.Cut("levelUp")
	HideBanner()
	r:WaitFor("Waiting for the card and the banner to go", { handsOff = true, check = function()
		return not ns.Cards.Current() and not BannerUp() and "clear"
	end })
end

ns.TestKit.Define({
	name = "levelupcard",
	key = "levelUpCardTest",
	title = "Level up card and the game's banner",
	about = "our Level up card with the game's own level-up banner up: does it clear it, nothing to do",
	gamepad = false,
	settings = { "cards", "cardLevelUpOn" },
	files = { "Visions/CombatVision.lua", "Visions/Cards.lua", "Visions/CardMoments.lua" },
	context = function()
		local look = ns.CardLook and ns.CardLook("levelUp")
		return ("cards %s, levelUp on %s, level %s, place %s, style %s, size %s, offsets %s/%s, banner offset override %s")
			:format(tostring(ns.db.cards), tostring(ns.db.cardLevelUpOn), tostring(UnitLevel("player")),
			tostring(look and look.combatPlace), tostring(look and look.combatStyle), tostring(look and look.combatSize),
			tostring(look and look.combatOffsetX), tostring(look and look.combatOffsetY),
			tostring(_G.EVENT_TOAST_MANAGER_OFFSET_Y_OVERRIDE))
	end,
	putBack = function() HideBanner() ns.Cards.Cut("levelUp") return "banner and card put away" end,
	steps = {
		{ key = "game", title = "the game's banner and the card's look", handsOff = true,
			proven = "queue q62bd, 2026-12-01: EventToastManagerFrame, no LevelUpDisplay, level 13's toast NormalTitleAndSubTitle",
			run = function(r)
			r:Probe("EventToastManagerFrame", function() return Toast() ~= nil end)
			r:Probe("LevelUpDisplay (old level-up frame)", function() return _G.LevelUpDisplay ~= nil end)
			local list, err = LevelToasts()
			r:Log(("level-up toasts for level %s: %d%s"):format(tostring(UnitLevel("player")), #list,
				err and (" (" .. err .. ")") or ""))
			for i, info in ipairs(list) do
				r:Log(("  toast %d: type %s (template %s), \"%s\" / \"%s\", kit %s"):format(i, TypeName(info.displayType),
					tostring(TEMPLATES[TypeName(info.displayType)]), tostring(info.title), tostring(info.subtitle),
					tostring(info.uiTextureKit)))
			end
			local frame = Toast()
			if frame then
				r:Fields("banner frame", {
					strata = function() return frame:GetFrameStrata() end,
					point = function() return select(5, frame:GetPoint(1)) end,
					scale = function() return frame:GetEffectiveScale() end,
				})
			end
			r:Verdict(frame ~= nil, "the game's toast frame is there to dodge")
		end },
		{ key = "alone", title = "the card alone", handsOff = true,
			proven = "queue q62bd, 2026-12-01: words at T490-B438 (of 768), shot seen", run = function(r)
			Clear(r)
			FireCard(r)
			r:Sleep(1)
			local _, _, shown = Measure(r, "card alone")
			r:Verdict(shown, "the card's words are on screen")
			Shot(r, "card alone")
			Measure(r, "card alone, after the shot")
		end },
		{ key = "bannerfirst", title = "the banner up, then the card", handsOff = true,
			proven = "queue qa37d, 2026-12-01: 91 apart, shot shows both", run = function(r)
			Clear(r)
			if not ShowBanner(r) then return r:Fail("couldn't show the game's banner") end
			r:Sleep(0.3)
			FireCard(r)
			r:Sleep(1)
			local over, banner, shown = Measure(r, "1 s after the card")
			if not (banner and shown) then
				return r:Skip(("not both up (banner %s, card %s): nothing to compare"):format(tostring(banner), tostring(shown)))
			end
			r:Verdict(#over == 0, "no part of the card over the banner (card started with it up)")
			Shot(r, "banner first, then the card")
			Measure(r, "after the shot")
		end },
		{ key = "cardfirst", title = "the card, then the banner", handsOff = true,
			proven = "queue q62bd + qa37d, 2026-12-01: 91 apart, never pushed (the banner gone by the shot)", run = function(r)
			Clear(r)
			FireCard(r)
			r:Sleep(0.5)
			Measure(r, "card up, no banner yet")
			r:Sleep(0.5)
			if not ShowBanner(r) then return r:Fail("couldn't show the game's banner") end
			r:Sleep(0.25)
			Measure(r, "0.25 s after the banner")
			r:Sleep(1.25)
			local over, banner, shown = Measure(r, "1.5 s after the banner")
			if not (banner and shown) then
				return r:Skip(("not both up (banner %s, card %s): nothing to compare"):format(tostring(banner), tostring(shown)))
			end
			r:Verdict(#over == 0, "the card clear of the banner that came after it")
			Shot(r, "card first, then the banner")
			Measure(r, "after the shot")
		end },
		{ key = "real", title = "a real level up", run = function(r)
			if #r.steps ~= 1 then return r:Skip("a real level up runs alone: /cine debug levelupcard 5") end
			r:Set("cards", true)
			r:Set("cardLevelUpOn", true)
			local level = r:WaitFor("Level up now (hand in a quest or kill mobs); the test watches what shows",
				{ events = { "PLAYER_LEVEL_UP" } })
			r:Log("PLAYER_LEVEL_UP: " .. tostring(level))
			local overAny, bothSeen, shots = {}, false, 0
			for i = 1, 32 do
				local over, banner, shown = Measure(r, ("%.2f s"):format(i * 0.25))
				if banner and shown then bothSeen = true end
				for _, key in ipairs(over) do overAny[key] = true end
				if (i == 6 or i == 20) and shots < 2 then
					shots = shots + 1
					Shot(r, ("real level up, %d"):format(shots))
				else
					r:Sleep(0.25)
				end
			end
			local list = {}
			for key in pairs(overAny) do list[#list + 1] = key end
			if not bothSeen then return r:Skip("the banner and the card were never up together") end
			r:Verdict(#list == 0, "no part of the card over the game's banner on a real level up" ..
				(#list > 0 and (" (over: " .. table.concat(list, ", ") .. ")") or ""))
		end },
	},
})
