-- /cine debug themestwo: Themes 2.0's art (Dev/ThemesTwo.lua) in the game. Nothing to do: out of a fight, it draws
-- and takes screenshots. A kit test (Dev/TestKit.lua). Steps:
--   1 files   every file the themes name: the client's id for it (a missing one can't be told by SetTexture's
--             answer, rule any.texture.settexture-missing-not-false: the shots decide)
--   2 board   every theme's art on a dark board of ours, no player frame: does each picture draw at all
--   3 frame   each theme on your real player frame, the game's own look put on it for the run
--   4 page    the Dev hub's Themes 2.0 page: every tile clicked, the sliders, Reset and None, nothing overlapping
-- Your style is put back at the end (the kit's undo). Into CinematicDB.themesTwoTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Rect(region)
	local l, b, w, h = Steps.Num(region:GetLeft()), Steps.Num(region:GetBottom()), Steps.Num(region:GetWidth()), Steps.Num(region:GetHeight())
	return ("left %s bottom %s, %s x %s"):format(Steps.Show(l), Steps.Show(b), Steps.Show(w), Steps.Show(h))
end

ns.TestKit.Define({
	name = "themestwo",
	key = "themesTwoTest",
	title = "Themes 2.0 art",
	gamepad = false,
	about = "the crests drawn on a board and on your player frame, screenshots, nothing to do",
	files = { "Dev/ThemesTwo.lua", "Dev/ThemesTwoTest.lua" },
	context = function()
		return ("Themes 2.0: %d looks, style theme %s"):format(#ns.THEMES_TWO, tostring(ns.db.styleTheme))
	end,
	putBack = function(extra)
		local said = {}
		if extra.kept then
			CinematicDB.devThemesTwo = type(extra.kept.was) == "table" and extra.kept.was or nil
			ns.ApplyThemesTwo()
			said[#said + 1] = "your Themes 2.0 choice"
		end
		if type(extra.snapshot) == "table" and ns.RestoreStyleSnapshot then
			ns.RestoreStyleSnapshot(extra.snapshot)
			said[#said + 1] = "your style"
		end
		return #said > 0 and (table.concat(said, " and ") .. " put back") or "nothing of its own"
	end,
	steps = {
		{ key = "files", title = "the files", proven = "themestwo q427f, 2026-12-26, both clients: every file has an id", run = function(r)
			local seen, probe = {}, UIParent:CreateTexture(nil, "BACKGROUND")
			probe:SetAlpha(0)
			for _, theme in ipairs(ns.THEMES_TWO) do
				for _, piece in ipairs(theme.pieces) do
					if not seen[piece.file] then
						seen[piece.file] = true
						local id = GetFileIDFromPath and GetFileIDFromPath(piece.file)
						probe:SetTexture(piece.file)
						r:Log(("%s: id %s, texture's %s"):format(piece.file, tostring(id),
							tostring(probe.GetTextureFileID and probe:GetTextureFileID())))
					end
				end
			end
			probe:SetTexture(nil)
			probe:Hide()
			r:Pass("ids logged, the shots decide")
		end },
		{ key = "board", title = "all the art on a board", proven = "themestwo q427f, 2026-12-26, both clients: all 12 draw", run = function(r)
			local board = CreateFrame("Frame", nil, UIParent)
			board:SetSize(840, 480)
			board:SetPoint("CENTER", UIParent, "CENTER", 0, -40)
			board:SetFrameStrata("HIGH")
			for i, theme in ipairs(ns.THEMES_TWO) do
				local cell = CreateFrame("Frame", nil, board)
				cell:SetSize(210, 160)
				cell:SetPoint("TOPLEFT", ((i - 1) % 4) * 210, -math.floor((i - 1) / 4) * 160)
				ns.ThemesTwoLay(cell, {}, theme, 105, -85, 1, 0, 0)
				local name = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				name:SetPoint("BOTTOM", 0, 2)
				name:SetText(theme.name .. (theme.option and (": " .. theme.option) or ""))
			end
			r:Shot("board", { behind = board })
			board:Hide()
			r:Pass("board drawn")
		end },
		{ key = "frame", title = "each on your player frame", proven = "themestwo q427f, 2026-12-26, both clients: behind the portrait and ring", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			r:Sleep(1)
			local holder = _G.PlayerFrame.PlayerFrameContainer
			local art, portrait = holder.FrameTexture, holder.PlayerPortrait
			r:Log(("player frame shown %s, alpha %s, scale %s, art shown %s alpha %s atlas %s"):format(tostring(_G.PlayerFrame:IsVisible()),
				Steps.Show(_G.PlayerFrame:GetEffectiveAlpha()), Steps.Show(_G.PlayerFrame:GetEffectiveScale()), tostring(art:IsShown()),
				Steps.Show(art:GetAlpha()), tostring(art.GetAtlas and art:GetAtlas())))
			r:Log("container " .. Rect(holder) .. "; art " .. Rect(art) .. "; portrait " .. Rect(portrait))
			-- (Its alpha is secret to us, and a class with a second bar shows AlternatePowerFrameTexture: q427f.)
			local other = holder.AlternatePowerFrameTexture
			r:Verdict(_G.PlayerFrame:IsVisible() and (art:IsShown() or (other and other:IsShown())),
				"the game's own player frame is what shows")
			for _, theme in ipairs(ns.THEMES_TWO) do
				CinematicDB.devThemesTwo = { theme = theme.key, tune = {} }
				local ok, why = ns.ApplyThemesTwo()
				local pool = ns.ThemesTwoState()
				local shown = 0
				for _, texture in ipairs(pool) do if texture:IsShown() then shown = shown + 1 end end
				r:Verdict(ok and shown == #theme.pieces, ("%s: %d of %d pieces shown %s"):format(theme.key, shown, #theme.pieces, why or ""))
				r:Shot(theme.key, { behind = _G.PlayerFrame, pad = 50 })
			end
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			local pool, panel = ns.ThemesTwoState()
			local left = panel:IsShown() and 1 or 0
			for _, texture in ipairs(pool) do if texture:IsShown() then left = left + 1 end end
			r:Verdict(left == 0, "None: nothing of ours left on the frame (" .. left .. ")")
			r:Shot("none", { behind = _G.PlayerFrame, pad = 50 })
		end },
		{ key = "page", title = "the page, clicked", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = nil
			ns.ApplyThemesTwo()
			ns.OpenOptions("Themes 2.0")
			r:Sleep(1)
			local page = ns.themesTwoPage
			if not (page and page.tiles[1]:IsVisible()) then return r:Fail("the page didn't open") end
			r:Verdict(not page.sliders[1]:IsShown() and not page.reset:IsShown(), "None picked: no sliders, no Reset")
			r:Verdict((Steps.Num(page.tiles[1]:GetEffectiveAlpha()) or 0) > 0.9, "the page is seen, not under a card")
			r:Shot("page none", { behind = _G.PlayerFrame, pad = 50 })
			local content = page.tiles[1]:GetParent()
			local wrong = {}
			for _, tile in ipairs(page.tiles) do
				tile:Click()
				local pool = ns.ThemesTwoState()
				local shown = 0
				for _, texture in ipairs(pool) do if texture:IsShown() then shown = shown + 1 end end
				local theme = select(3, ns.ThemesTwoState())[tile.key or ""]
				if CinematicDB.devThemesTwo.theme ~= tile.key or shown ~= (theme and #theme.pieces or 0) or not tile.picked then
					wrong[#wrong + 1] = tostring(tile.key)
				end
				if (Steps.Num(tile.name:GetStringWidth()) or 0) > (Steps.Num(tile.name:GetWidth()) or 0) + 1 then
					wrong[#wrong + 1] = tostring(tile.key) .. " name cut"
				end
			end
			r:Verdict(#wrong == 0, "each tile puts its own theme on: " .. (#wrong == 0 and "all" or table.concat(wrong, ", ")))
			page.tiles[3]:Click()
			for _, control in ipairs({ page.sliders[1], page.sliders[2], page.sliders[3], page.reset }) do
				local over = r:Overlaps(control, content, { control.title })
				r:Verdict(#over == 0, "nothing under a slider or Reset: " .. (#over == 0 and "clear" or table.concat(over, ", ")))
			end
			r:Shot("page glade", { behind = _G.PlayerFrame, pad = 50 })
			page.sliders[1]:SetValue(130)
			page.sliders[2]:SetValue(40 + 12) -- (a slider from -40 runs from 0)
			page.sliders[3]:SetValue(40 - 6)
			local tune = CinematicDB.devThemesTwo.tune.glade or {}
			r:Verdict(tune.size == 1.3 and tune.x == 12 and tune.y == -6, ("sliders: size %s, x %s, y %s"):format(tostring(tune.size),
				tostring(tune.x), tostring(tune.y)))
			r:Shot("page glade moved", { behind = _G.PlayerFrame, pad = 50 })
			page.reset:Click()
			r:Verdict(CinematicDB.devThemesTwo.tune.glade == nil and page.sliders[1]:GetValue() == 100, "Reset: back to 100%")
			page.tiles[1]:Click()
			local pool, panel = ns.ThemesTwoState()
			local left = panel:IsShown() and 1 or 0
			for _, texture in ipairs(pool) do if texture:IsShown() then left = left + 1 end end
			r:Verdict(left == 0 and not page.sliders[1]:IsShown(), "None: nothing of ours left")
			if _G.SettingsPanel then _G.SettingsPanel:Hide() end
		end },
	},
})
