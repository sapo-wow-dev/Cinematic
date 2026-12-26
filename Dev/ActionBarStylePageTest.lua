-- /cine debug actionbarstylepage: Interface > Action Bars > Style, the one-page tab (Style/ActionBarPage.lua) and the six
-- shapes (Style/ActionBarStyle.lua) in the game. Offline (Tools/offline/actionpage.lua) every control changes a setting
-- and Undo puts it back; here what only the game shows: real letters and art, your real bars, how the new shapes cut
-- and glow, the cost.
--   1 views      every view: fits, names and controls apart, its art there (PASS/FAIL), shots
--   2 match      the drawn bar's parts against the real one's: where they sit and how big (PASS/FAIL, logged when hidden)
--   3 controls   every control used, then Undone (PASS/FAIL)
--   4 shapes     your real bar 1 in each shape: its cut, its line, what's round the bar (PASS/FAIL), a shot of each
--   5 glows      a stand-in button in each shape with its proc, press, sweep: a shot of all (looked at)
--   6 cost       ms each view's draw and one setting's change take
-- Hands off all along. Your settings are kept first and put back at the end. Into CinematicDB.actionBarStylePageTestLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local KEYS = { "abShape", "abEdge", "abEdgeSize", "abEdgeR", "abEdgeG", "abEdgeB", "abSlots", "abAlpha", "styleOver_barArt", "styleOver_barDividers",
	"styleOverrides", "tabOn:Style Overrides:1", "tabOn:Style Overrides:2", "tabOn:Style Overrides:3", "tabOn:Style Overrides:4", "tabOn:Style Overrides:5" }
local VIEWS = { "home", "border", "more" }

local function Snap()
	local made = {}
	for _, key in ipairs(KEYS) do made[key] = tostring(ns.db[key]) end
	return made
end
local function Diff(a, b)
	local words = {}
	for _, key in ipairs(KEYS) do if a[key] ~= b[key] then words[#words + 1] = key .. ": " .. a[key] .. " > " .. b[key] end end
	return words
end
local function Again()
	if ns.BumpSettings then ns.BumpSettings() end
	ns.RefreshActionBarStyle()
end
-- The page on, its settings the defaults but these.
local function State(r, extra)
	for _, key in ipairs({ "styleGeneral", "abStyle" }) do r:Set(key, true) end
	for _, key in ipairs(KEYS) do r:Set(key, ns.DEFAULTS[key]) end
	for key, value in pairs(extra or {}) do r:Set(key, value) end
	Again()
end
local function Open(r)
	local P = ns.actionPage
	if not P then r:Skip("no page: Style left out") return nil end
	if ns.ActionBarsSkinnedBy() then r:Skip(ns.ActionBarsSkinnedBy() .. " dresses the bars") return nil end
	ns.OpenOptions(P.PAGE)
	local up = r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up and not P.shield:IsShown() and Steps.Num(P.under:GetEffectiveAlpha()) == 1, "the page is up, not grey") then return nil end
	return P
end
local function Box(frame, over)
	local l, b, w, h = frame:GetRect()
	if not (Steps.Num(l) and Steps.Num(w)) then return nil end
	local s, x, y = frame:GetEffectiveScale(), over:GetCenter()
	if not Steps.Num(x) then return nil end
	local k = over:GetEffectiveScale()
	return { (l * s - x * k) / k, (b * s - y * k) / k, w * s / k, h * s / k }
end
local STATES = { { "the game's" }, { "hexagon, my own border", { abShape = "hex", abEdge = "custom", abEdgeSize = 4, abEdgeR = 0.2, abEdgeG = 0.7, abEdgeB = 1 } },
	{ "rounded, class", { abShape = "rounded", abEdge = "colored" } } }

ns.TestKit.Define({
	name = "actionbarstylepage",
	key = "actionBarStylePageTest",
	title = "Action Bars > Style: the new page and its six shapes",
	about = "every view and control of the page, the drawn bar against yours, each shape on your bar, its cost",
	needs = "Out of a fight",
	gamepad = false,
	settings = { "styleGeneral", "abStyle", unpack(KEYS) },
	files = { "Style/ActionBarPage.lua", "Style/ActionBarStyle.lua", "Style/RowKit.lua" },
	putBack = function()
		Again()
		return "your action bars' look back"
	end,
	steps = {
		{ key = "views", title = "every view opens and fits, in real letters", handsOff = true, run = function(r)
			for _, each in ipairs(STATES) do
				State(r, each[2])
				local P = Open(r)
				if not P then return end
				local bad = 0
				local function Bad(words) bad = bad + 1 r:Fail(each[1] .. ", " .. words) end
				for _, view in ipairs(VIEWS) do
					P.Go(view)
					r:Sleep(0.1)
					local range = Steps.Num(P.canvas.scroll:GetVerticalScrollRange())
					if not range or range >= 1 then Bad(("%s: scrolls by %s"):format(view, tostring(range))) end
					for _, frame in ipairs(P.pages[view].box.rows) do
						if frame:IsShown() and frame.row.t == "tiles" then
							for _, tile in ipairs(frame.control.buttons) do
								local words = tile.words
								if words:GetStringHeight() > 32 or words:GetBottom() < tile:GetBottom() or words:IsTruncated() then
									Bad(("%s > %s: its words don't fit (%.0f high)"):format(view, tostring(words:GetText()), words:GetStringHeight()))
								end
							end
						elseif frame:IsShown() then
							local at, from = Steps.Num((frame.sum or frame.control):GetLeft()), Steps.Num(frame.name:GetLeft())
							local gap = at and from and at - from - frame.name:GetStringWidth()
							if not gap or gap < 4 then Bad(("%s > %s: name and control %s apart"):format(view, frame.row.l, tostring(gap))) end
						end
					end
					r:Shot(each[1] .. " " .. view, { behind = _G.SettingsPanel })
				end
				r:Verdict(bad == 0, ("%s: %d views, %d wrong"):format(each[1], #VIEWS, bad))
			end
			r:Verdict(ns.actionPage.sample.hasBand, "the bar's band art is there")
			-- (Drawn, not only made: 2026-12-25 its pieces hung on nothing, and this only asked that the call ran.)
			State(r)
			local P = Open(r)
			if not P then return end
			P.Go("more")
			local S = P.sample
			for _, pick in ipairs({ "show", "hide" }) do
				P.Write("test", { { "styleOver_barDividers", pick } })
				r:Sleep(0.3)
				local up, bad = 0, 0
				for i, cut in ipairs(S.cuts) do
					if cut:IsVisible() then up = up + 1 end
					local at = pick == "show" and Box(cut, S.buttons[1])
					for _, name in ipairs(at and { "TopEdge", "Center", "BottomEdge" } or {}) do
						local piece = cut[name]
						local box = piece and piece:IsVisible() and piece:GetAtlas() and Box(piece, S.buttons[1])
						if not (box and box[3] > 1 and box[4] > 1 and math.abs(box[1] - at[1]) < 2) then
							bad = bad + 1
							if i == 1 then r:Log(("divider 1's %s: %s"):format(name, box and table.concat(box, " ") or "not drawn")) end
						end
					end
				end
				r:Verdict(up == (pick == "show" and #S.cuts or 0) and bad == 0, ("dividers %s: %d up, %d pieces not drawn"):format(pick, up, bad))
				r:Shot("dividers " .. pick, { behind = _G.SettingsPanel })
			end
			P.undo:Click()
			for _, cap in ipairs(ns.actionPage.sample.caps) do r:Verdict(cap.atlas ~= nil, cap.side .. " gryphon's art: " .. tostring(cap.atlas)) end
		end },
		{ key = "match", title = "the drawn bar against the real one", handsOff = true, run = function(r)
			State(r)
			local P = Open(r)
			if not P then return end
			P.Go("home")
			r:Sleep(0.2)
			local S, bar = P.sample, _G.MainActionBar or _G.MainMenuBar
			local caps = bar and bar.EndCaps
			local pager = bar and bar.ActionBarPageNumber
			local pairsOf = { { "button 2", S.buttons[2], _G.ActionButton2 }, { "button 12", S.buttons[12], _G.ActionButton12 },
				{ "page arrows", S.arrows, pager }, { "band", S.band, bar and bar.BorderArt } }
			for _, cap in ipairs(S.caps) do
				pairsOf[#pairsOf + 1] = { cap.side .. " gryphon", cap.art, caps and caps[cap.side == "left" and "LeftEndCap" or "RightEndCap"] }
			end
			local first = _G.ActionButton1
			for _, each in ipairs(pairsOf) do
				local ours, real = each[2], each[3]
				local a = Box(ours, S.buttons[1])
				local b = type(real) == "table" and real.GetRect and real:IsVisible() and first and first:IsVisible() and Box(real, first)
				if not (a and b) then
					r:Log(each[1] .. ": the real one isn't up")
				else
					local words = ("%s: drawn at %.0f %.0f, %.0f x %.0f; real %.0f %.0f, %.0f x %.0f"):format(each[1], a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4])
					local off = math.max(math.abs(a[1] - b[1]), math.abs(a[2] - b[2]), math.abs(a[3] - b[3]), math.abs(a[4] - b[4]))
					-- (A bar laid out otherwise in Edit Mode, its padding or rows: said, not failed.)
					local plain = Steps.Num(_G.ActionButton2:GetLeft()) and math.abs(_G.ActionButton2:GetLeft() - first:GetLeft() - 47) < 1.5
					if plain then r:Verdict(off <= 4, words) else r:Log(words .. " (your bar's buttons are spaced otherwise)") end
				end
			end
		end },
		{ key = "controls", title = "every control used, then Undo", handsOff = true, run = function(r)
			for _, each in ipairs(STATES) do
				State(r, each[2])
				local P = Open(r)
				if not P then return end
				local used, bad = 0, 0
				local function Try(name, fn)
					used = used + 1
					local before = Snap()
					local ok, err = pcall(fn)
					local words = not ok and tostring(err) or #Diff(before, Snap()) == 0 and "changes nothing" or nil
					if not words then
						P.undo:Click()
						local left = Diff(before, Snap())
						words = #left > 0 and "Undo leaves " .. table.concat(left, " | ") or nil
					end
					if words then bad = bad + 1 r:Fail(each[1] .. ", " .. name .. ": " .. words) end
					r:Sleep(0.02)
				end
				for _, view in ipairs(VIEWS) do
					P.Go(view)
					for _, frame in ipairs(P.pages[view].box.rows) do
						local row, control = frame.row, frame.control
						local name = view .. " > " .. row.l
						if not frame:IsShown() then -- luacheck: ignore 542
						elseif row.t == "sw" then
							Try(name, function() control:Click() end)
						elseif row.t == "seg" or row.t == "col" or row.t == "tiles" then
							for _, b in ipairs(row.t == "col" and control.dots or control.buttons) do
								if b:IsShown() and not b.on and b.value ~= nil then Try(name .. " = " .. tostring(b.value), function() b:Click() end) end
							end
						elseif row.t == "slide" then
							Try(name, function()
								local s = control.slider
								local low, high = s:GetMinMaxValues()
								s:SetValue(low + (high - low) * (math.abs(s:GetValue() - (low + high) / 2) < 0.1 and 0.75 or 0.5))
								s:GetScript("OnMouseUp")(s, "LeftButton")
							end)
						end
					end
				end
				r:Verdict(used > 5 and bad == 0, ("%s: %d controls used, %d wrong"):format(each[1], used, bad))
			end
		end },
		{ key = "shapes", title = "your real bar in each shape", handsOff = true, run = function(r)
			State(r)
			local P = Open(r)
			if not P then return end
			local button = _G.ActionButton1
			if not (button and button.icon) then return r:Skip("no ActionButton1") end
			local layers = ns.ButtonLayers()
			for _, shape in ipairs(ns.ActionShapes()) do
				P.Go("home")
				P.Write("test", { { "abShape", shape[1] }, { "abEdge", shape[1] == "game" and "game" or "custom" }, { "abEdgeSize", 2 },
					{ "abEdgeR", 1 }, { "abEdgeG", 0.6 }, { "abEdgeB", 0.1 } })
				r:Sleep(0.3)
				local normal = button:GetNormalTexture()
				local hides = normal and Steps.Num(normal:GetAlpha()) == 0
				r:Verdict(not normal or hides == (shape[1] ~= "game"), ("%s: the game's border %s"):format(shape[2], hides and "hidden" or "shown"))
				r:Log(shape[2] .. ": " .. tostring(ns.ActionBarState()))
				if shape[1] ~= "game" then
					local masks = button.icon.GetNumMaskTextures and Steps.Num(button.icon:GetNumMaskTextures()) or 0
					r:Verdict(masks >= 1, ("%s: the icon is cut by %d mask"):format(shape[2], masks))
				end
				if button:IsVisible() then r:Shot("bar " .. shape[1], { behind = _G.SettingsPanel }) else r:Log("bar 1 isn't up: no picture of it") end
			end
			State(r)
			r:Sleep(0.3)
			r:Verdict(ns.ButtonLayers() == layers, "the game's again: bar 1 as it was", ns.ButtonLayers())
		end },
		{ key = "glows", title = "the new shapes' glows and sweeps", handsOff = true, run = function(r)
			State(r)
			local Parts = ns.ActionBarParts
			if _G.SettingsPanel and _G.SettingsPanel:IsShown() then _G.HideUIPanel(_G.SettingsPanel) end
			local holder = CreateFrame("Frame", nil, UIParent)
			holder:SetPoint("CENTER")
			holder:SetSize(640, 330)
			holder:SetFrameStrata("DIALOG")
			local back = holder:CreateTexture(nil, "BACKGROUND", nil, -8)
			back:SetAllPoints()
			back:SetColorTexture(0.08, 0.09, 0.1, 1)
			local ran = 0
			for x, shape in ipairs({ "sharp", "square", "rounded", "round", "hex" }) do
				local look = setmetatable({ abShape = shape, abEdge = "thin" }, { __index = function(_, key) return ns.DEFAULTS[key] end })
				for y, what in ipairs({ "proc", "press", "sweep" }) do
					local b = Parts.MakeButton(holder, 45, "Interface\\Icons\\Spell_Fire_FlameBolt")
					b.noGlow = nil
					b:SetScale(1.9)
					b:SetPoint("TOPLEFT", 8 + (x - 1) * 65, -4 - (y - 1) * 57)
					b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
					b.cooldown:SetPoint("TOPLEFT", 3, -3)
					b.cooldown:SetPoint("BOTTOMRIGHT", -3, 3)
					b.cooldown:SetDrawEdge(false) -- (as the game's own buttons)
					local ok, err = pcall(Parts.Dress, b, Parts.Plan(look))
					if not ok then r:Fail(shape .. ": " .. tostring(err)) end
					local part = Parts.Of(b)
					if what == "sweep" then
						b.cooldown:SetCooldown(GetTime() - 38, 100)
					elseif part and part.proc then
						-- (Shown by hand: these stand-ins have no spell of their own to light up.)
						if what == "proc" then
							for _, texture in ipairs({ part.proc, part.sparks }) do texture:Show() end
							part.spin:Play()
							ran = ran + 1
						else
							part.press:Show()
							part.glow:Show()
						end
					end
				end
			end
			r:Verdict(ran == 3, ("%d of 3 shapes have a proc glow of their own"):format(ran))
			r:Sleep(0.5)
			r:Shot("glows 1", { behind = holder })
			r:Sleep(1)
			r:Shot("glows 2, sparks moved on", { behind = holder })
			holder:Hide()
		end },
		{ key = "cost", title = "what the page costs", handsOff = true, run = function(r)
			State(r, { abShape = "hex", abEdge = "colored" })
			local P = Open(r)
			if not P then return end
			local function Time(fn)
				local at = debugprofilestop()
				fn()
				return debugprofilestop() - at
			end
			for _, view in ipairs(VIEWS) do
				P.Go(view)
				r:Sleep(0.05)
				local ms = Time(P.Draw)
				r:Verdict(ms < 25, ("%s drawn again: %.2f ms"):format(view, ms))
			end
			local ms = Time(function() P.Write("test", { { "abShape", "rounded" } }) end)
			P.undo:Click()
			r:Verdict(ms < 60, ("one shape picked, every button dressed: %.1f ms"):format(ms))
		end },
	},
})

-- /cine debug skinguards: our looks beside the other addons' (fix cards Tools/audits/2026-12-26-*.md: bars-skinned-by,
-- recolor-put-back, style-after-fight, tooltip-locked). FlareUI and Masque with its Blizzard bars, turned on for the run.
-- (In this file, so a /reload is enough to have it.)
--   1 flareon    FlareUI's action bars on (a Reload, only if they were off)
--   2 flare      its own bars: its frames on them, our look aside with no pick offered (PASS/FAIL, a shot)
--   3 flareoff   its action bars and minimap off, so ours can show (a Reload)
--   4 masque     Masque's group on: its look alone; off: ours; on again: its look alone (PASS/FAIL, a shot of each)
--   5 colors     Interface Recolor on, then off: no piece of the game's left white that wasn't (PASS/FAIL)
--   6 tooltip    a tooltip of yours in our look (a shot)
--   7 fight      the zone name moved into the square map in a fight: done as it ends (PASS/FAIL). You hit one mob.
local function Bars(r, words, want)
	r:Sleep(0.4)
	local button = _G.ActionButton1
	local part = ns.ActionBarParts.Of(button)
	local ground = part and part.ground and part.ground:IsShown() and true or false
	local border = button.FlareUI_Border
	local flare = border and border:IsShown() and (Steps.Num(border:GetAlpha()) or 1) > 0 or false
	local normal = button:GetNormalTexture()
	local has = ground and flare and "both" or ground and "ours" or flare and "flare" or "neither"
	r:Verdict(has == want, ("%s: %s on the button (want %s); skinned by %s; game's frame alpha %s"):format(words, has, want,
		tostring(ns.ActionBarsSkinnedBy()), Steps.Show(normal and normal:GetAlpha())))
	r:Shot(words, { behind = { _G.MainActionBar or _G.MainMenuBar or button } })
end
local function OurBars(r)
	State(r, { abShape = "hex", abEdge = "custom", abEdgeSize = 4, abEdgeR = 0.2, abEdgeG = 0.7, abEdgeB = 1 })
end
local function MasqueGroup()
	local lib = _G.LibStub and _G.LibStub("Masque", true)
	return lib and lib:Group("Blizzard Action Bars")
end
local function FlarePart(name)
	local db = _G.FlareUI and _G.FlareUI.db
	return db and db.profile and db.profile[name]
end
local function KeepFlare(r)
	for _, name in ipairs({ "actionbars", "minimap" }) do r:Keep("flare:" .. name, FlarePart(name).enabled == true) end
end
-- Our look can show at all: said plainly when a switch or another addon holds it (run q7929: FlareUI's did).
local function LookOn(r, switch)
	local by = ns.StyleSwitchYielded(switch)
	return r:Verdict(ns.StyleOn(switch), ("%s is on%s"):format(switch, by and " (aside for " .. tostring(by.addon) .. ")" or ""))
end
local ROOTS = { "MinimapCluster", "MainActionBar", "MainMenuBar", "PlayerFrame", "TargetFrame", "MicroMenu", "BagsBar",
	"ObjectiveTrackerFrame", "StatusTrackingBarManager", "ChatFrame1Tab", "PlayerCastingBarFrame", "CharacterFrame" }
local function Colors()
	local seen = {}
	local function Walk(frame, depth)
		if not ns.Reachable(frame) then return end
		for _, region in ipairs({ frame:GetRegions() }) do
			if ns.Reachable(region) and region:IsObjectType("Texture") then
				local red, green, blue = region:GetVertexColor()
				red, green, blue = Steps.Num(red), Steps.Num(green), Steps.Num(blue)
				if red and green and blue then seen[region] = { red, green, blue, ns.Flag(region:IsDesaturated()) and true or false } end
			end
		end
		if depth > 0 then for _, kid in ipairs({ frame:GetChildren() }) do Walk(kid, depth - 1) end end
	end
	for _, name in ipairs(ROOTS) do if type(_G[name]) == "table" then Walk(_G[name], 6) end end
	return seen
end
local function Same(a, b)
	return math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) < 0.02 and a[4] == b[4]
end
local function RecolorAgain(r, on)
	r:Set("irStyle", on)
	ns.BumpSettings()
	ns.RefreshInterfaceRecolor()
	r:Sleep(1)
end

ns.TestKit.Define({
	name = "skinguards",
	key = "skinGuardsTest",
	title = "Our looks beside FlareUI's and Masque's",
	about = "one addon at a time on your buttons, the game's colors back after Recolor, a minimap change made in a fight",
	needs = "Out of a fight, a mob you can hit nearby",
	gamepad = false,
	addons = { "FlareUI", "Masque", "MasqueBlizzBars" },
	settings = { "styleGeneral", "abStyle", "irStyle", "styleTheme", "tooltipStyle", "tooltipBack", "minimapStyle", "mmSquare",
		"mmHeaderInside", "conflictPicks", unpack(KEYS) },
	files = { "Style/ActionBarStyle.lua", "Style/InterfaceRecolor.lua", "Style/MinimapStyle.lua", "Style/PersonalStyle.lua",
		"Style/TooltipStyle.lua", "Support/FlareUI.lua" },
	putBack = function(extra)
		local group = MasqueGroup()
		if extra.masqueOff ~= nil and group then
			if extra.masqueOff == true then group:__Disable() else group:__Enable() end
		end
		for _, name in ipairs({ "actionbars", "minimap" }) do
			local part = FlarePart(name)
			if extra["flare:" .. name] ~= nil and part then part.enabled = extra["flare:" .. name] == true end
		end
		Again()
		ns.RefreshInterfaceRecolor()
		ns.RefreshMinimapStyle()
		ns.RefreshTooltipStyle()
		return "your looks, Masque's group and FlareUI's bars back"
	end,
	steps = {
		{ key = "flareon", title = "FlareUI's action bars on", run = function(r)
			local bars = FlarePart("actionbars")
			if not bars then return r:Fail("FlareUI isn't loaded") end
			KeepFlare(r)
			if bars.enabled then return end
			bars.enabled = true
			r:WaitFor("Reload, to start FlareUI's action bars", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "flare", title = "FlareUI's own bars, our look aside", proven = "run q2223: FlareUI's own bars, ours aside", handsOff = true, run = function(r)
			local own = _G.FlareUI.OwnBars
			local built = r:WaitStable(function() return own and own.Active() and _G.FlareUI_ActionBar1Button1 ~= nil end, 0.5, 8)
			if not r:Verdict(built, "FlareUI built bars of its own") then return end
			r:Set("conflictPicks", {})
			OurBars(r)
			r:Sleep(0.4)
			local theirs, yielded = _G.FlareUI_ActionBar1Button1, ns.StyleSwitchYielded("abStyle")
			r:Verdict(theirs.FlareUI_Border and theirs.FlareUI_Border:IsShown(), "its frame is on its first button")
			r:Verdict(yielded and yielded.addon == "FlareUI" and yielded.forGood, "our Action Bars look stands aside for it")
			r:Verdict(not ns.StyleOn("abStyle") and not ns.ConflictState("style:actionBars"), "and no pick is offered that can't work")
			r:Shot("FlareUI's own bars", { behind = _G.FlareUI_ActionBar1 })
		end },
		{ key = "flareoff", title = "FlareUI's action bars and minimap off", run = function(r)
			if not FlarePart("actionbars") then return r:Fail("FlareUI isn't loaded") end
			KeepFlare(r)
			FlarePart("actionbars").enabled, FlarePart("minimap").enabled = false, false
			r:WaitFor("Reload, to give the game's bars and minimap back", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "masque", title = "Masque's look, then ours", proven = "run q2223: Masque's look, ours, Masque's again", handsOff = true, run = function(r)
			local group = MasqueGroup()
			if not (group and _G.ActionButton1 and _G.ActionButton1._MSQ_CFG) then return r:Fail("Masque doesn't have bar 1's buttons") end
			r:Keep("masqueOff", group.db.Disabled == true)
			group:__Enable()
			OurBars(r)
			if not LookOn(r, "abStyle") then return end
			Bars(r, "Masque's group on", "neither")
			r:Verdict(ns.ActionBarsSkinnedBy() == "Masque", "Masque named")
			group:__Disable()
			Again()
			Bars(r, "Masque loaded, its group off", "ours")
			group:__Enable()
			Again()
			Bars(r, "Masque's group on again", "neither")
			group:__Disable()
		end },
		{ key = "colors", title = "the game's colors back after Recolor", proven = "run q7929: 260 pieces tinted, 0 left another color", handsOff = true, run = function(r)
			State(r)
			r:Set("styleTheme", "forge")
			RecolorAgain(r, false)
			local before = Colors()
			r:Sleep(1)
			local still = Colors()
			RecolorAgain(r, true)
			local on, tinted = Colors(), 0
			RecolorAgain(r, false)
			local after, white, other, count = Colors(), 0, 0, 0
			for region, was in pairs(before) do
				count = count + 1
				-- (Only what holds still by itself, and that we tinted.)
				if still[region] and Same(was, still[region]) and on[region] and not Same(was, on[region]) then
					tinted = tinted + 1
					local now = after[region]
					if now and not Same(was, now) then
						local gone = now[1] + now[2] + now[3] > 2.98
						if gone then white = white + 1 else other = other + 1 end
						if white + other <= 12 then
							r:Log(("%s: was %.2f %.2f %.2f grey %s, now %.2f %.2f %.2f grey %s"):format(tostring(region:GetDebugName()),
								was[1], was[2], was[3], tostring(was[4]), now[1], now[2], now[3], tostring(now[4])))
						end
					end
				end
			end
			r:Verdict(tinted > 0, ("%d of %d pieces tinted with Recolor on"):format(tinted, count))
			r:Verdict(white == 0 and other == 0, ("Recolor off: %d left white, %d another color"):format(white, other))
		end },
		{ key = "tooltip", title = "a tooltip in our look", proven = "run q7929: drawn, no error", handsOff = true, run = function(r)
			r:Set("tooltipStyle", true)
			r:Set("tooltipBack", "dark")
			ns.BumpSettings()
			ns.RefreshTooltipStyle()
			GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
			GameTooltip:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
			GameTooltip:SetUnit("player")
			GameTooltip:Show()
			r:Verdict(ns.Reachable(GameTooltip) == true, "the game's tooltip is one we may touch")
			r:Shot("our tooltip")
			GameTooltip:Hide()
		end },
		{ key = "fight", title = "a minimap change made in a fight", proven = "run q2223: held in the fight, done after it", run = function(r)
			r:Set("minimapStyle", true)
			r:Set("mmSquare", true)
			r:Set("mmHeaderInside", false)
			ns.BumpSettings()
			ns.RefreshMinimapStyle()
			r:Sleep(0.3)
			if not LookOn(r, "minimapStyle") then return end
			if ns.MinimapPartsState().zoneInside then return r:Fail("the zone name is inside before the fight") end
			if not Steps.Need(r, "fight") then return end
			r:Set("mmHeaderInside", true)
			ns.BumpSettings()
			ns.RefreshMinimapStyle()
			local fight, now = InCombatLockdown(), ns.MinimapPartsState()
			if not fight then return r:Skip("the fight was over too soon") end
			r:Verdict(not now.zoneInside and now.waiting, "in the fight: left as it was, and waiting for its end")
			r:Shot("in the fight", { behind = _G.MinimapCluster })
			if not Steps.Need(r, "outOfFight") then return end
			r:Sleep(0.6)
			now = ns.MinimapPartsState()
			r:Verdict(now.zoneInside and not now.waiting, "after it: the zone name is inside, nothing waits")
			r:Shot("after the fight", { behind = _G.MinimapCluster })
		end },
	},
})
