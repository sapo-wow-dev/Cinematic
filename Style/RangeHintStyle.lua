-- Range Vision's spell icon as a picture of its own (the Style Studio's, frame "range", Style/Studio/Frames/FloatingText.lua),
-- drawn by the mark's own code (Visions/RangeHint.lua), coming and going over and over. Its settings: Range Vision's page,
-- Under you's Spell icon, + More (Visions/RangePage.lua, 2026-12-25; a page of its own, Range Look Style, till then).
local _, ns = ...
local CreateFrame = ns.TimedFile("Style/RangeHintStyle.lua")
ns.Module("visions", function() -- (a Vision's look: with Visions loaded, Style or not. Fix card Tools/audits/2026-12-06-vision-looks-without-style.md)

-- Its text's font, outline and shadow can follow General's (StylePages.lua's
-- shared list): "general" picked, they're General's.
ns.SHARED_STYLE.rangeHintFont = { kind = "font", own = "game" }

local SAMPLE_SPELL = 116 -- Frostbolt, when you have no attack on your bars
local CYCLE, SHOWN = 4, 2.6 -- the preview's loop: seconds, and how long of it the mark's up

-- The preview: the Style pages' scene, a figure's two personal bars, and the
-- mark under them drawn by the mark's own code (ns.RangeHintDraw) in this
-- page's look, coming and going over and over with its own Motion.
local function MakePreview(parent, width)
	local L = ns.L
	local preview = CreateFrame("Frame", nil, parent)
	preview:SetSize(width, 170)
	ns.StyleScene(preview, 0.6)
	local caption = preview:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	caption:SetText(L["Preview"])
	caption:SetPoint("TOPLEFT", 6, -5)
	caption.searchSkip = true
	-- (Your personal bars, as in the game: the mark sits under them.)
	local bars = CreateFrame("Frame", nil, preview)
	bars:SetSize(110, 14)
	bars:SetPoint("CENTER", preview, "CENTER", 0, 30)
	local health = bars:CreateTexture(nil, "ARTWORK")
	health:SetColorTexture(0.1, 0.75, 0.15, 1)
	health:SetPoint("TOPLEFT")
	health:SetSize(110, 6)
	local mana = bars:CreateTexture(nil, "ARTWORK")
	mana:SetColorTexture(0.15, 0.35, 0.9, 1)
	mana:SetPoint("BOTTOMLEFT")
	mana:SetSize(110, 6)
	local holder = CreateFrame("Frame", nil, preview)
	holder:SetFrameLevel(preview:GetFrameLevel() + 5)
	local anchor = CreateFrame("Frame", nil, preview)
	anchor:SetSize(1, 1)
	anchor:SetPoint("TOP", bars, "BOTTOM", 0, -14)
	local parts = ns.RangeHintMakeParts(holder)
	preview.parts, preview.holder = parts, holder
	local function Spell()
		local spell = ns.RangeHint and ns.RangeHint.Chosen()
		return spell or SAMPLE_SPELL
	end
	function preview:Refresh()
		-- (Not drawn while hidden: the editor refreshes its preview as the page
		-- is built, and the spell asked then scanned your bars before they load.)
		if not self.cineShown then return end
		-- (The spell's icon while Spell icon is the look picked, else the mark.)
		ns.RangeHintDraw(parts, { spell = Spell(), why = "out of range" })
	end
	local look = ns.RangeHintLook
	local started, alpha, shownAt = GetTime(), 0, nil
	-- (Test, 2026-11-25: one cycle as the real mark runs it: Show after, then
	-- up till Hide after (else a few seconds), then gone; the loop after it.)
	local testAt
	function preview.TestCycle()
		testAt, alpha = GetTime(), 0
	end
	ns.SetOnUpdate(preview, function(_, elapsed)
		local now = GetTime()
		local t = (now - started) % CYCLE
		local up = t < SHOWN
		if testAt then
			local delay = tonumber(look.rangeHintDelay) or 0
			local hide = tonumber(look.rangeHintHideAfter) or 0
			local hold = hide > 0 and hide or SHOWN
			local held = now - testAt
			up = held >= delay and held < delay + hold
			preview.testing = true
			if held > delay + hold + (tonumber(look.rangeHintFadeOut) or 0) + 0.3 then
				testAt, preview.testing, started = nil, nil, now - SHOWN -- (the loop goes on from hidden)
			end
		end
		local wanted = up and 1 or 0
		if up and alpha == 0 then shownAt = now end
		if alpha ~= wanted then
			local time = tonumber(wanted > alpha and look.rangeHintFadeIn or look.rangeHintFadeOut) or 0
			local step = time > 0 and elapsed / time or 1
			alpha = wanted > alpha and math.min(wanted, alpha + step) or math.max(wanted, alpha - step)
		end
		local enter = look.rangeHintEnter
		holder:ClearAllPoints()
		holder:SetPoint("TOP", anchor, "TOP", 0, (enter == "rise" and up) and -(1 - alpha) * 8 or 0)
		holder:SetScale((enter == "grow" and up) and (0.8 + 0.2 * alpha) or 1)
		local pulse, mode = 1, look.rangeHintPulse
		if alpha == 1 and shownAt and (mode == "always" or (mode == "start" and now - shownAt < 3)) then
			pulse = 0.7 + 0.3 * (0.5 + 0.5 * math.cos((now - shownAt) * 2 * math.pi / 1.6))
		end
		holder:SetAlpha(alpha * (tonumber(look.rangeHintAlpha) or 1) * pulse)
	end)
	preview:SetScript("OnShow", function(self) self.cineShown = true self:Refresh() end)
	return preview
end
ns.MakeRangeHintStylePreview = MakePreview

end) -- (ns.Module "visions")
