-- /cine debug themestwo: Themes 2.0's art (Dev/ThemesTwo.lua) in the game. Nothing to do: out of a fight, it draws
-- and takes screenshots. A kit test (Dev/TestKit.lua). Steps:
--   1 files   every file the themes name: the client's id for it (a missing one can't be told by SetTexture's
--             answer, rule any.texture.settexture-missing-not-false: the shots decide)
--   2 board   every theme's art on a dark board of ours, no player frame: does each picture draw at all
--   3 frame   each theme on your real player frame, the game's own look put on it for the run
--   4 honor   Honor on your player frame: its own bars, the game's look hidden and back, its bar fill beside two others
--   5 others  Honor's target, pet and party frames on a board of ours, you in all of them, each band and an offline one
--   6 editmode the game's real target, pet and party frames, which Edit Mode shows with you in them: one click, then None
--   7 target  your real target frame with you in it: one click, then None
--   8 bar     Honor's steel on your real action bar 1, a button held down, then None; what a block in a fight would come from
--   9 page    the Dev hub's Themes 2.0 page: every tile clicked, the sliders, Reset and None, nothing overlapping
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
	files = { "Dev/ThemesTwo.lua", "Dev/ThemesTwoHonor.lua", "Dev/ThemesTwoTest.lua" },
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
		{ key = "honor", title = "Honor on your player frame", proven = "themestwo q22f4, 2026-12-26, forever: lines whole, None gives the game's back", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			r:Sleep(1)
			local frame = _G.PlayerFrame
			local container, main = frame.PlayerFrameContainer, frame.PlayerFrameContent.PlayerFrameContentMain
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			local mine, on = ns.ThemesTwoHonor.State()
			if not (ok and on) then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			r:Sleep(0.5)
			r:Log(("levels: frame %d, ours %d, bars %d, the game's icons %d, combo points' box %s"):format(frame:GetFrameLevel(), mine:GetFrameLevel(),
				mine.health:GetFrameLevel(), frame.PlayerFrameContent.PlayerFrameContentContextual:GetFrameLevel(),
				tostring(_G.PlayerBottomManagedFrameContainer and _G.PlayerBottomManagedFrameContainer:GetFrameLevel())))
			r:Log("health " .. Rect(mine.health) .. "; power " .. Rect(mine.power) .. "; ring " .. Rect(mine.ring))
			r:Log(("power %s, second bar %s, fill atlas %s"):format(tostring(select(2, UnitPowerType("player"))), tostring(mine.grown),
				tostring(mine.health:GetStatusBarTexture():GetAtlas())))
			-- (Their alpha may read secret, as in q5469: then the shot decides.)
			local function Alphas(want, what)
				local a, b = Steps.Num(container:GetAlpha()), Steps.Num(main:GetAlpha())
				if a and b then r:Verdict(a == want and b == want, ("%s (%s, %s)"):format(what, a, b))
				else r:Log(("%s: alpha %s, %s, the shot decides"):format(what, Steps.Show(container:GetAlpha()), Steps.Show(main:GetAlpha()))) end
			end
			Alphas(0, "the game's look is see-through")
			local reach, bars = Steps.Num(mine.ring:GetRight()), Steps.Num(mine.health:GetLeft())
			r:Verdict(reach and bars and reach - bars < 10, ("the bars begin where the laurel ends (ring to %s, bars from %s)"):format(Steps.Show(reach), Steps.Show(bars)))
			r:Verdict((Steps.Num(frame:GetHitRectInsets()) or 9) < 0, "clicks reach the whole frame")
			r:Shot("honor", { behind = frame, pad = 50 })
			-- (Low, by hand: is the little that's left still seen beside the laurel?)
			mine.health:SetMinMaxValues(0, 1)
			mine.health:SetValue(0.1)
			mine.power:SetMinMaxValues(0, 1)
			mine.power:SetValue(0.1)
			r:Shot("honor at 10%", { behind = frame, pad = 50 })
			ns.ThemesTwoHonor.Grow(mine, true)
			mine.second:SetMinMaxValues(0, 1)
			mine.second:SetValue(0.6)
			r:Shot("honor with a third bar", { behind = frame, pad = 50 })
			-- The fill beside two others, plain, red and blue: in case one is wrong on a client.
			local board = CreateFrame("Frame", nil, UIParent)
			board:SetSize(520, 130)
			board:SetPoint("CENTER")
			board:SetFrameStrata("HIGH")
			for i, atlas in ipairs({ "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status", "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Status",
				"UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status" }) do
				local has = C_Texture.GetAtlasInfo(atlas) ~= nil
				r:Log(atlas .. ": " .. (has and "an atlas here" or "not on this client"))
				for j, c in ipairs({ { 1, 1, 1 }, { 1, 0.17, 0.2 }, { 0.5, 0.6, 0.88 } }) do
					local tex = board:CreateTexture(nil, "ARTWORK")
					if has then tex:SetAtlas(atlas) end
					tex:SetVertexColor(c[1], c[2], c[3])
					tex:SetSize(160, 24)
					tex:SetPoint("TOPLEFT", (j - 1) * 175, -(i - 1) * 42)
				end
			end
			r:Shot("fills", { behind = board })
			board:Hide()
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			Alphas(1, "None: the game's look is back")
			local left, right, top, bottom = frame:GetHitRectInsets()
			r:Verdict(not mine:IsShown(), "None: Honor is hidden")
			r:Verdict((Steps.Gap(left, 6) or 9) < 0.01, ("None: the click area is the game's (%s %s %s %s)"):format(Steps.Show(left), Steps.Show(right),
				Steps.Show(top), Steps.Show(bottom)))
			r:Shot("honor off", { behind = frame, pad = 50 })
		end },
		{ key = "others", title = "target, pet and party on a board", proven = "themestwo q22f4, 2026-12-26, forever: lines whole, bands told apart", run = function(r)
			local Honor = ns.ThemesTwoHonor
			local board = CreateFrame("Frame", nil, UIParent)
			board:SetSize(520, 330)
			board:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
			board:SetFrameStrata("HIGH")
			local function One(key, x, y, w, h, health, power, band)
				local host = CreateFrame("Frame", nil, board)
				host:SetSize(w, h)
				host:SetPoint("TOPLEFT", x, -y)
				local o = Honor.Make(key, host, "player")
				Honor.Refresh(o)
				o.f.health:SetMinMaxValues(0, 1)
				o.f.health:SetValue(health)
				o.f.power:SetMinMaxValues(0, 1)
				o.f.power:SetValue(power)
				if band then Honor.Band(o.f, band) end
				return o.f
			end
			local target = One("target", 0, 0, 232, 100, 0.64, 0.8, Honor.RED)
			One("target", 260, 0, 232, 100, 1, 1, Honor.GREEN)
			One("target", 0, 110, 232, 100, 0.1, 0.1, Honor.GRAY)
			One("pet", 290, 130, 120, 49, 0.88, 0.7)
			local party = One("party", 20, 230, 120, 53, 0.52, 0.7)
			local gone = One("party", 200, 230, 120, 53, 1, 1)
			gone.health:SetStatusBarColor(0.5, 0.5, 0.5)
			gone.face:SetDesaturated(true)
			r:Sleep(0.5)
			local bars, ring = Steps.Num(target.health:GetRight()), Steps.Num(target.ring:GetLeft())
			r:Verdict(bars and ring and math.abs(bars - ring) < 4, ("target: the bars end where the ring starts (bars to %s, ring from %s)"):format(
				Steps.Show(bars), Steps.Show(ring)))
			local from, to = Steps.Num(party.health:GetLeft()), Steps.Num(party.ring:GetRight())
			r:Verdict(from and to and math.abs(from - to) < 3, ("party: the bars begin where the ring ends (ring to %s, bars from %s)"):format(
				Steps.Show(to), Steps.Show(from)))
			local name, level = Steps.Num(target.name:GetRight()), Steps.Num(target.level:GetLeft())
			r:Verdict(name and level and name <= level, ("target: the name stops before the level (%s, %s)"):format(Steps.Show(name), Steps.Show(level)))
			r:Shot("target, pet and party", { behind = board })
			board:Hide()
		end },
		{ key = "editmode", title = "the real target, pet and party",
			proven = "themestwo qcbb5, 2026-12-26, forever: target and pet, and back. Retail's Edit Mode showed none of them", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			if not ok then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			local manager = _G.EditModeManagerFrame
			r:WaitFor("Open Edit Mode with the button below. It shows the three frames with you in them.", {
				buttons = { { kind = "editmode" } }, check = function() return manager and manager:IsShown() end })
			if not (manager and manager:IsShown()) then return r:Skip("Edit Mode wasn't opened") end
			r:Sleep(1)
			local Honor = ns.ThemesTwoHonor
			local member
			for host in _G.PartyFrame.PartyMemberFramePool:EnumerateActive() do if host.layoutIndex == 1 then member = host end end
			local kinds = { { "target", _G.TargetFrame, _G.TargetFrame }, { "pet", _G.PetFrame, _G.PetFrame }, { "party", member, _G.PartyFrame } }
			for _, kind in ipairs(kinds) do
				local key, host, system = kind[1], kind[2], kind[3]
				local f, _, o = Honor.State(key, host)
				local seen = host and host:IsVisible()
				r:Log(("%s: shown %s, raid-style party %s, unit %s exists %s"):format(key, tostring(seen), tostring(ns.RaidStyleParty()),
					tostring(host and host.unit), tostring(host and host.unit and UnitExists(host.unit))))
				if not (f and seen) then
					r:Log(key .. ": not on screen here, not checked")
				else
					-- (Edit Mode's blue box would cover it. No pet: you, for the picture.)
					if system.Selection then system.Selection:SetAlpha(0) end
					if not UnitExists(host.unit) then
						o.fixed = "player"
						Honor.Refresh(o)
					end
					r:Verdict(f:IsVisible(), key .. ": Honor is on it")
					r:Verdict(f.name:GetText() ~= nil, key .. ": it has a name")
					r:Log(("%s: frame %s; panel %s; level %d, ours %d"):format(key, Rect(host), Rect(f.cloth), host:GetFrameLevel(), f:GetFrameLevel()))
					r:Shot("real " .. key, { behind = host, pad = 45 })
					o.fixed = nil
				end
			end
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			for _, kind in ipairs(kinds) do
				local key, host, system = kind[1], kind[2], kind[3]
				local f, _, o = Honor.State(key, host)
				if f and host:IsVisible() then
					local left = Steps.Num(host:GetHitRectInsets())
					local spec = o.f.spec
					r:Verdict(not f:IsShown(), key .. ", None: Honor is hidden")
					if spec.insets then r:Verdict((Steps.Gap(left, spec.insets[1]) or 9) < 0.01, key .. ", None: the click area is the game's") end
					r:Shot("real " .. key .. ", none", { behind = host, pad = 45 })
				end
				if system and system.Selection then system.Selection:SetAlpha(1) end
			end
			r:WaitFor("Close Edit Mode.", { check = function() return not manager:IsShown() end })
		end },
		{ key = "target", title = "your real target frame", proven = "themestwo q22f4, 2026-12-26, forever: on, green band, and back", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			if not ok then return r:Fail("Honor didn't go on: " .. tostring(why)) end
			local host = _G.TargetFrame
			r:WaitFor("Click Target yourself below.", { buttons = { { kind = "targetself" } }, check = function()
				return UnitExists("target") and host:IsVisible()
			end })
			if not host:IsVisible() then return r:Skip("no target frame on screen") end
			r:Sleep(1)
			local f, _, o = ns.ThemesTwoHonor.State("target")
			r:Verdict(f and f:IsVisible(), "Honor is on your target frame")
			r:Verdict(f and f.worn == ns.ThemesTwoHonor.GREEN, "a friend: the green band")
			r:Log(("events heard: %s"):format(tostring(o and o.listens)))
			r:Shot("real target", { behind = host, pad = 45 })
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Verdict(not f:IsShown(), "None: Honor is hidden")
			r:Shot("real target, none", { behind = host, pad = 45 })
		end },
		{ key = "bar", title = "steel on your action bar 1", proven = "themestwo q0e6c, 2026-12-26, forever: on, a held button, and back, nothing touched", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Sleep(1)
			local host, Honor = _G.MainActionBar, ns.ThemesTwoHonor
			if not (host and host:IsVisible()) then return r:Skip("action bar 1 isn't on screen") end
			-- (A field of the game's written while our code runs is what gets a button blocked in a fight.)
			local function Tainted()
				local list = {}
				local function Look(name, frame)
					for key in pairs(frame) do
						if type(key) == "string" then
							local ok, by = issecurevariable(frame, key)
							if not ok then list[#list + 1] = name .. "." .. key .. " (" .. tostring(by) .. ")" end
						end
					end
				end
				Look("bar", host)
				for i = 1, 12 do Look("button" .. i, _G["ActionButton" .. i]) end
				table.sort(list)
				return list
			end
			local before = Tainted()
			r:Log(("bar %s; border %s, art hidden in Edit Mode %s, rows %s, padding %s, scale %s"):format(Rect(host), Rect(host.BorderArt),
				tostring(host.hideBarArt), tostring(host.numRows), tostring(host.buttonPadding), Steps.Show(host.BorderArt:GetScale())))
			r:Shot("bar, the game's", { behind = host, pad = 30 })
			CinematicDB.devThemesTwo = { theme = "honor", tune = {} }
			local ok, why = ns.ApplyThemesTwo()
			local bar = Honor.Bar()
			if not (ok and bar and bar.on) then return r:Fail("steel didn't go on: " .. tostring(why or Honor.BarTaken())) end
			r:Sleep(0.5)
			local panel, first = bar.panel, _G.ActionButton1
			r:Log(("panel %s, level %d; bar level %d, button level %d; button 1 %s"):format(Rect(panel), panel:GetFrameLevel(), host:GetFrameLevel(),
				first:GetFrameLevel(), Rect(first)))
			r:Verdict(panel:IsVisible(), "the steel is on")
			local gap = Steps.Gap(panel:GetLeft(), host:GetLeft())
			r:Verdict(gap and gap > 0 and gap < 12, ("it starts just outside the bar (%s)"):format(Steps.Show(gap)))
			r:Verdict(panel:GetFrameLevel() < first:GetFrameLevel(), "it is under the buttons")
			-- (The bar sits 2 points over the screen's edge on Forever: the game's border runs 3 off it too, q0e6c.)
			r:Verdict((Steps.Gap(panel:GetBottom(), host.BorderArt:GetBottom()) or 9) < 0.5, "its lower edge is where the game's border has it")
			r:Shot("bar, steel", { behind = host, pad = 30 })
			r:Shot("bar, steel, over the world")
			first:SetButtonState("PUSHED")
			r:Shot("button 1 held down", { behind = host, pad = 30 })
			first:SetButtonState("NORMAL")
			local more, had = {}, {}
			for _, line in ipairs(before) do had[line] = true end
			for _, line in ipairs(Tainted()) do if not had[line] then more[#more + 1] = line end end
			r:Log(("fields not the game's before: %d %s"):format(#before, table.concat(before, ", ", 1, math.min(#before, 8))))
			r:Verdict(#more == 0, "no field of the bar or its buttons touched by us " .. table.concat(more, ", ", 1, math.min(#more, 12)))
			CinematicDB.devThemesTwo = {}
			ns.ApplyThemesTwo()
			r:Verdict(not panel:IsShown(), "None: the steel is off")
			r:Shot("bar, none", { behind = host, pad = 30 })
		end },
		{ key = "page", title = "the page, clicked", proven = "themestwo q5469, 2026-12-26, both clients: Dev list line, every tile, sliders, Reset, None", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight: run it out of one") end
			r:Keep("snapshot", ns.StyleSnapshot())
			r:Keep("kept", { was = CinematicDB.devThemesTwo and _G.CopyTable(CinematicDB.devThemesTwo) or false })
			ns.ApplyStyleTheme("game", true)
			CinematicDB.devThemesTwo = nil
			ns.ApplyThemesTwo()
			-- (By its line in the Dev hub's list, its only way in but the search.)
			ns.OpenOptions("Addon Support Tools")
			r:Sleep(1)
			local list, line = ns.AddonsPage.toolsView, nil
			for _, row in ipairs(list and list.more or {}) do if row.tool.key == "Themes 2.0" then line = row end end
			r:Verdict(line ~= nil and line:IsVisible(), "the Dev list has a Themes 2.0 line")
			r:Shot("dev list", { behind = list })
			if line then line:Click() else ns.OpenOptions("Themes 2.0") end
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
			for _, tile in ipairs(page.tiles) do if tile.key == "glade" then tile:Click() end end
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
