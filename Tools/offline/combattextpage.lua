-- The Combat Text icon's two one-page tabs (Style/CombatTextMenu.lua, Style/SelfTextMenu.lua), in the Menu Lab's window:
-- every view opens clean and fits; every control changes a saved setting, shows it, and Undo puts all of it back; a
-- choice pointed at saves nothing; own values' gold dots; what a click on the stage opens; Reset page.
--   python -I Tools/offline/many.py --all "combattextpage forever views ct" "combattextpage forever use1 ct" ...
-- (use: all of it, 90 s for ct; use1, use2, use3: a third each.)
-- arg 2: views (arg 4: a language: long, deDE...), use, apart (ct), cost, kit (/cine debug combattextstylepage itself, in pretend time), or a view to leave open for a picture ("text:all").
-- arg 3: ct (Combat Text) or self (Text on You, Forever only).
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, what, which, lang = arg and arg[1] or "forever", arg and arg[2] or "views", arg and arg[3] or "ct", arg and arg[4]
local shot = what:find(":") ~= nil
-- (use1, use2, use3: a third of the views each, to run at once.)
local use, part = what:find("^use") ~= nil, tonumber(what:match("^use(%d)")) or 0
local out = "Tools/style-lab/out/combattextpage-" .. client .. "-" .. which .. "-" .. what:gsub("%W", "-") .. (lang or "") .. ".json"
local fails, tried = 0, 0
local function Check(ok, text, more)
	if not ok then fails = fails + 1 print("FAIL " .. text .. (more and " (" .. tostring(more) .. ")" or "")) end
end
local function Ser(v)
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do words[#words + 1] = tostring(key) .. "=" .. Ser(v[key]) end
	return "{" .. table.concat(words, ",") .. "}"
end
-- (Four spells on the list; "many": two pages of them.)
local function Spells(db)
	db.combatTextSpells = {}
	for i, name in ipairs({ "Shadow Bolt", "Fireball", "Flash Heal", "Arcane Missiles" }) do
		db.combatTextSpells[name] = { school = i == 3 and 2 or i == 1 and 32 or i == 2 and 4 or 64, kind = i == 3 and "heal" or "damage", ticks = i == 4 or nil }
	end
	if what:find("many") then for i = 1, 40 do db.combatTextSpells["Spell number " .. i] = { school = 4, kind = "damage" } end end
end
_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), which == "ct" and ns.combatTextPage or ns.selfTextMenu
	local CT, warned = ns.CombatTexts, #wow.warnings
	if client == "retail" and which == "self" then return Check(P == nil and ns.CreateSelfTextStylePanel == nil, "no Text on You on retail") end
	if not P then return Check(false, "the page is there") end
	Spells(db)
	if shot then return end
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			local words = type(key) == "string" and key ~= "log" and key ~= "savedCVars" and key ~= "hubLastTab" and key ~= "hubLastLook" and Ser(value) or "{}"
			if words ~= "{}" then made[key] = words end
		end
		return made
	end
	local function Diff(a, b)
		local words = {}
		for key, value in pairs(a) do if b[key] ~= value then words[#words + 1] = key .. ": " .. value .. " > " .. tostring(b[key]) end end
		for key, value in pairs(b) do if a[key] == nil then words[#words + 1] = key .. ": nil > " .. value end end
		return words
	end
	local function Page() for _, page in pairs(P.pages) do if page:IsShown() then return page end end end
	local function Open(t, r) P.Home() P.Open(t, r) Flush(SettingsPanel, 0.1) return Page() end
	-- Every view.
	local VIEWS = { { "home" }, { "shown" }, { "text", "all" }, { "place", "all" }, { "motion", "all" } }
	if which == "ct" then
		for _, t in ipairs({ "schools", "spells", "add" }) do VIEWS[#VIEWS + 1] = { t } end
		local ids = {}
		for _, node in ipairs(CT.NODES) do if node.id ~= "all" and node.id ~= "damage" then ids[#ids + 1] = node.id end end
		for name in pairs(db.combatTextSpells) do ids[#ids + 1] = CT.SpellId(name) end
		for _, id in ipairs(ids) do
			for _, t in ipairs({ "node", "text", "place", "motion" }) do VIEWS[#VIEWS + 1] = { t, id } end
			local node = CT.NODE[id]
			if id == "spellCrit" or node and node.misses then VIEWS[#VIEWS + 1] = { "kids", id } end
		end
	else
		VIEWS = { { "home" }, { "shown" }, { "text" }, { "place" }, { "motion" }, { "kinds" } }
		for _, group in ipairs(ns.SELF_TEXT_GROUPS) do VIEWS[#VIEWS + 1] = { "kind", group.id } end
	end
	local function Name(view) return view[1] .. (view[2] and ":" .. view[2] or "") end
	-- Every shown thing under a frame, by a test.
	local function Each(frame, want, into)
		into = into or {}
		for _, child in ipairs({ frame:GetChildren() }) do
			if child:IsShown() then
				if want(child) then into[#into + 1] = child end
				Each(child, want, into)
			end
		end
		return into
	end
	local function RowsOf(page) return Each(page, function(f) return f.row and f.control and f.name end) end
	local function LinesOf(page) return Each(page, function(f) return f.item and f.arrow and f.sum end) end
	local function Start()
		ns.OpenOptions(P.PAGE)
		Flush(SettingsPanel, 0.6)
		Check(P.under and P.under:IsVisible(), "opens")
		Check(P.note and not P.note:IsShown(), "is on")
	end
	-- (A stage's texts now: each one's words, middle (from the stage's own), alpha.)
	local function Texts()
		local list = {}
		local function Look(frame, alpha)
			for _, region in ipairs({ frame:GetRegions() }) do
				local words = region.GetText and region:GetObjectType() == "FontString" and region:IsShown() and region:GetText()
				if words and region:GetDrawLayer() == "OVERLAY" then
					local x, y = region:GetCenter()
					local scale = region:GetEffectiveScale() / P.stage:GetEffectiveScale()
					local cx, cy = P.stage:GetCenter()
					list[#list + 1] = { words, x and x * scale - cx, y and y * scale - cy, alpha * region:GetAlpha(), select(2, region:GetFont()) }
				end
			end
			for _, child in ipairs({ frame:GetChildren() }) do if child:IsShown() then Look(child, alpha * child:GetAlpha()) end end
		end
		Look(P.layer or P.board.layer, 1)
		return list
	end
	if what == "texts" then
		Start()
		for _, t in ipairs(Texts()) do print(("TEXT start %s at %s, %s alpha %.2f size %s"):format(t[1], tostring(t[2]), tostring(t[3]), t[4], tostring(t[5]))) end
		for at = 1, 6 do
			for _ = 1, 10 do P.With(P.Advance, 0.05) if which == "ct" then ns.CombatTextStep() end end
			for _, t in ipairs(Texts()) do print(("TEXT %.1f %s at %s, %s alpha %.2f"):format(at / 2, t[1], tostring(t[2]), tostring(t[3]), t[4])) end
		end
		return
	end
	if what == "views" then
		local before = Snap()
		Start()
		for _, view in ipairs(VIEWS) do
			local name = Name(view)
			local ok, page = pcall(function() if view[1] == "home" then P.Home() Flush(SettingsPanel, 0.1) return Page() end return Open(view[1], view[2]) end)
			Check(ok and page ~= nil, name .. " opens", page)
			if ok and page then
				Check(P.View().t == view[1], name .. ": it's the one asked", P.View().t)
				local floor, low = P.canvas.scroll:GetBottom(), math.huge
				local rows, lines = RowsOf(page), LinesOf(page)
				for _, list in ipairs({ rows, lines, page.cards or {}, { page.showIn } }) do
					for _, frame in pairs(list) do low = math.min(low, frame:GetBottom()) end
				end
				Check(low >= floor, name .. " fits without scrolling", ("%.0f past"):format(floor - low))
				Check((P.canvas.scroll:GetVerticalScrollRange() or 0) < 1, name .. ": no scroll bar")
				-- (The game counts what sticks out over the page's top too, seen or not: q59ba, 17 to scroll.)
				local over = 0
				local function Over(frame)
					for _, child in ipairs({ frame:GetChildren() }) do
						if child:IsShown() and child:GetTop() then over = math.max(over, child:GetTop() - P.content:GetTop()) end
					end
				end
				Over(P.content)
				Over(P.root)
				Check(over + P.content:GetHeight() < P.canvas.scroll:GetHeight() + 1, name .. ": no scroll bar, with what's over the page's top",
					("%.0f over, %.0f in %.0f"):format(over, P.content:GetHeight(), P.canvas.scroll:GetHeight()))
				Check(low >= P.root:GetBottom(), name .. ": inside its page", ("%.0f past"):format(P.root:GetBottom() - low))
				Check(view[1] == "add" or #rows + #lines + #(page.cards or {}) > 0, name .. ": has something on it")
				for _, frame in ipairs(rows) do
					local wide = frame.name:GetStringWidth()
					if lang == "long" and frame.name:GetWidth() > 0 then wide = math.min(wide, frame.name:GetWidth()) end
					local room = frame.control:GetLeft() - (frame.name:GetLeft() + wide)
					Check(room >= 4, name .. " > " .. frame.row.l .. ": its name and control apart", ("%.0f"):format(room))
				end
				for _, line in ipairs(lines) do
					local wide, sum = line.name:GetStringWidth(), line.sum:GetStringWidth()
					if line.name:GetWidth() > 0 then wide = math.min(wide, line.name:GetWidth()) end
					if line.sum:GetWidth() > 0 then sum = math.min(sum, line.sum:GetWidth()) end
					Check(wide + (line.inset or 14) + sum + 22 <= line:GetWidth(), name .. " > " .. line.name:GetText() .. ": name and value apart",
						("%.0f + %.0f in %.0f"):format(wide, sum, line:GetWidth()))
				end
				-- (One round's clock on the stage.)
				local tick, terr = pcall(function() for _ = 1, 140 do P.With(P.Advance, 0.05) end end)
				Check(tick, name .. ": its stage plays", terr)
			end
		end
		Check(#Diff(before, Snap()) == 0, "opening views changes nothing", table.concat(Diff(before, Snap()), " | "):sub(1, 300))
	elseif use then
		Start()
		local function Try(name, fn, after)
			local before = Snap()
			tried = tried + 1
			local ok, err = pcall(fn)
			if not ok then return Check(false, name, err) end
			if #Diff(before, Snap()) == 0 then return Check(false, name .. ": changes nothing") end
			if after then after(name) end
			Check(P.undo:IsShown(), name .. ": Undo is there")
			P.undo:Click()
			local left = Diff(before, Snap())
			Check(#left == 0, name .. ": Undo puts it back", table.concat(left, " | "):sub(1, 300))
		end
		local function Point(name, button)
			local before, enter = Snap(), button:GetScript("OnEnter")
			if not enter then return end
			enter(button)
			Check(#Diff(before, Snap()) == 0, name .. ": pointed at, nothing saved", table.concat(Diff(before, Snap()), " | "):sub(1, 200))
			P.With(P.Advance, 0.05)
			Check(#Diff(before, Snap()) == 0, name .. ": drawn, nothing saved")
			local leave = button:GetScript("OnLeave")
			if leave then leave(button) end
			Check(P.peek == nil, name .. ": left, nothing pointed at")
		end
		local function Rows(where)
			for _, frame in ipairs(RowsOf(Page())) do
				local row, control = frame.row, frame.control
				local name = where .. " > " .. row.l
				local function Dot(at)
					if not row.own or not row.own() then return end
					Check(frame.own:IsShown(), at .. ": a gold dot")
					frame.own:Click()
					Check(not row.own(), at .. ": the dot clicked, the usual again")
					Check(not frame.own:IsShown(), at .. ": ...and no dot")
					ns.Studio.Undo()
				end
				if row.ask then -- (XP: below)
				elseif row.t == "sw" then
					Try(name, function() control:Click() end, Dot)
				elseif row.t == "seg" then
					local any = false
					for _, b in ipairs(control.buttons) do any = any or b:IsShown() and b.on end
					Check(any, name .. ": what it is now is picked")
					for _, b in ipairs(control.buttons) do
						if b:IsShown() and not b.on then
							Point(name .. " = " .. tostring(b.value), b)
							Try(name .. " = " .. tostring(b.value), function() b:Click() end, function(at) Check(b.on, at .. ": picked") Dot(at) end)
						end
					end
				elseif row.t == "col" then
					for i, b in ipairs(control.dots) do
						if (i <= 3 or i == 8) and not b.on and not b.more then
							Point(name .. " dot " .. i, b)
							Try(name .. " dot " .. i, function() b:Click() end, function(at) Check(b.on, at .. ": picked") Dot(at) end)
						end
					end
				elseif row.t == "slide" then
					Try(name, function()
						local s = control.slider
						local lo, hi = s:GetMinMaxValues()
						local to = lo + (hi - lo) * 0.75
						if math.abs(to - s:GetValue()) < (hi - lo) * 0.05 then to = lo + (hi - lo) * 0.25 end
						s:SetValue(to)
						s:GetScript("OnMouseUp")(s, "LeftButton")
					end, Dot)
				elseif row.t == "sel" then
					local words = control.words:GetText() or ""
					Check(words ~= "" and not words:find("^%l"), name .. ": its value has a name", words)
					Try(name, function()
						local open, pick = ns.Studio.C.OpenList, nil
						ns.Studio.C.OpenList = function(_, list, now, onPick) pick = { list, now, onPick } end
						control:Click()
						ns.Studio.C.OpenList = open
						for _, option in ipairs(pick[1]) do
							if option.value ~= pick[2] and option.value ~= nil then return pick[3](option.value) end
						end
					end, Dot)
				elseif row.t == "word" then
					Try(name, function()
						control:SetText("Oops")
						control:GetScript("OnEditFocusLost")(control)
					end, Dot)
					Check(not row.own(), name .. ": the game's word again")
				end
			end
		end
		local function Lines(where)
			local n = #LinesOf(Page())
			for i = 1, n do
				local line = LinesOf(Page())[i]
				local item = line and line.item
				if item and item.set and not item.dead then
					local name = where .. " > " .. item.name
					local on = line.switch.value
					Try(name .. "'s switch", function() line.switch:Click() end, function(at)
						Check(line.switch.value ~= on, at .. ": shows it")
					end)
				end
			end
		end
		for at, view in ipairs(VIEWS) do
			if part > 0 and at % 3 ~= part - 1 then -- (another part's)
			else
			if view[1] == "home" then P.Home() else Open(view[1], view[2]) end
			Flush(SettingsPanel, 0.1)
			if Page() then
				Rows(Name(view))
				Lines(Name(view))
				local head = Page().head
				if head and head.switch and head.switch:IsShown() then
					Try(Name(view) .. "'s own switch", function() head.switch:Click() end)
				end
				for i, card in ipairs(Page().cards or {}) do
					local spot = Name(view) .. " card " .. i
					Point(spot, card)
					local before = Snap()
					card:Click()
					if #Diff(before, Snap()) > 0 then P.undo:Click() end
					Check(#Diff(before, Snap()) == 0, spot .. ": Undo puts it back")
				end
			end
			end
		end
		local function Rest()
		if which == "ct" then
			-- Hiding XP: with nothing of the game's drawn, at once; else it asks.
			local asked
			local popup = ns.ShowPopup
			ns.ShowPopup = function(name) asked = name end
			Open("shown")
			local xp
			for _, frame in ipairs(RowsOf(Page())) do if frame.row.ask then xp = frame.control end end
			Try("XP hidden", function() xp.buttons[2]:Click() end, function(at) Check(db.hideWorldText == true and asked == "CINEMATIC_WORLD_TEXT_RESTART", at, asked) end)
			db.ct_damage_By, asked = nil, nil
			local by = CT.BY_KEY.damage
			local was = db[by]
			db[by] = "game"
			P.Draw()
			xp.buttons[2]:Click()
			Check(asked == "CINEMATIC_CT_XP_CONFLICT" and not db.hideWorldText, "XP hidden with the game's damage: asks first", asked)
			StaticPopupDialogs.CINEMATIC_CT_XP_CONFLICT.OnAccept()
			Check(db[by] == "ours" and db.hideWorldText == true, "...and switches it to ours")
			ns.Studio.Undo()
			Check(db[by] == "game" and not db.hideWorldText, "...one Undo for both")
			db[by] = was
			ns.ShowPopup = popup
			-- A damage kind hidden in an older save: None, and Ours shows it.
			db[by], db.ct_damage_Show = "ours", false
			P.Draw()
			local who = RowsOf(Page())[1].control
			local on
			for _, b in ipairs(who.buttons) do if b.on then on = b.value end end
			Check(on == "none", "a hidden kind: None picked", on)
			for _, b in ipairs(who.buttons) do if b.value == "ours" then b:Click() end end
			Check(db.ct_damage_Show == true, "...Ours: shown again")
			ns.Studio.Undo()
			db[by], db.ct_damage_Show = was, nil
			-- The numbers play on the plate you see: the game's copy, or the drawn one without it.
			local Ready = ns.GamePlateReady
			for _, copy in ipairs({ true, false }) do
				ns.GamePlateReady = function() return copy end
				P.foe.game = P.foe.game or CreateFrame("Frame", nil, P.foe)
				local ok, err = pcall(P.foe.Dress, P.foe)
				Check(copy and (not ok or P.foe.plate == P.foe.game) or not copy and P.foe.plate == P.foe and P.foe.drawn:IsShown() and not P.foe.game:IsShown(),
					"its plate: " .. (copy and "the game's copy" or "the drawn one"), err)
			end
			ns.GamePlateReady = Ready
			-- A spell added, then taken off.
			local id = CT.SpellId("Fireball")
			db[CT.Key(id, "Size")] = 2
			Open("node", id)
			Try("a spell taken off", function() Page().remove:Click() end, function(at)
				Check(db.combatTextSpells.Fireball == nil and db[CT.Key(id, "Size")] == nil and P.View().t == "home", at .. ": gone, its look too", P.View().t)
			end)
			Check(db.combatTextSpells.Fireball ~= nil and db[CT.Key(id, "Size")] == 2, "...Undo: back with its look")
			db[CT.Key(id, "Size")] = nil
			-- Its page open while its spell goes (another profile): back.
			Open("node", id)
			local list = db.combatTextSpells
			db.combatTextSpells = {}
			P.Draw()
			Check(P.View().t == "home", "a spell's page without its spell: back", P.View().t)
			db.combatTextSpells = list
			P.Draw()
			-- Every kind the game's: what's shared is grey.
			for _, key in pairs(CT.BY_KEY) do db[key] = "game" end
			P.Home()
			for _, line in ipairs(LinesOf(Page())) do
				if line.item.name == ns.L["Place"] then Check(line.item.dead, "all the game's: Place is grey") end
			end
			for _, key in pairs(CT.BY_KEY) do db[key] = nil end
			-- Nobody's drawn by "none": the fight has none of them.
			db[by] = "none"
			P.Draw()
			local sample, n = ns.CombatTextSample, 0
			ns.CombatTextSample = function(_, node, ...) if CT.Kind(node) == "damage" then n = n + 1 end return sample(_, node, ...) end
			for _ = 1, 120 do P.With(P.Advance, 0.05) end
			ns.CombatTextSample = sample
			Check(n == 0, "damage None: no damage in the fight", n)
			db[by] = was
			-- Text on You's box: its own switch, whichever way Combat Text's is; none on retail; the first view's alone.
			P.Home()
			local card, you = P.card, ns.selfTextMenu
			Check((card ~= nil) == (client ~= "retail"), "Text on You's box: on Forever alone")
			if card then
				local function Line() return card.lines.now[1] end
				for _, ct in ipairs({ true, false }) do
					for _, self in ipairs({ true, false }) do
						db.combatTextStyle, db.selfTextStyle = ct, self
						ns.PaintPageSwitches()
						P.Draw()
						local spot = ("its box, Combat Text %s, Text on You %s"):format(ct and "on" or "off", self and "on" or "off")
						Check(not ns.PageOffCardWanted(P.PAGE) and P.shield:IsShown() == not ct and card:IsVisible(), spot .. ": the page's own, no off card")
						Check(card:GetEffectiveAlpha() > 0.9 and card:GetFrameLevel() > P.shield:GetFrameLevel() and not Line().item.dead, spot .. ": lit, over the shield")
						Check(Line().item.on == self, spot .. ": its switch says so")
						Line().item.set(not self)
						Check(db.selfTextStyle == not self and db.combatTextStyle == ct, spot .. ": its switch flips its own alone")
						Check(Line().item.on == not self, spot .. ": ...and shows it")
					end
				end
				-- (A new player's: Enable Style never touched, both off. Its switch can be flipped, so it's lit.)
				local style = db.styleGeneral
				db.styleGeneral, db.combatTextStyle, db.selfTextStyle = ns.DEFAULTS.styleGeneral, false, false
				ns.PaintPageSwitches()
				P.Draw()
				if card:IsVisible() then
					Check(not Line().item.dead, "its box, a new player's settings: lit")
					Line().item.set(true)
					Check(db.selfTextStyle == true, "...its switch turns it on")
				end
				db.styleGeneral = style
				db.combatTextStyle, db.selfTextStyle = true, true
				db.selfTextBy = "none"
				P.Draw()
				Check(Line().sum:GetText() == ns.L["None"], "its box says who draws it, if not us", Line().sum:GetText())
				db.selfTextBy = nil
				Open("shown")
				Check(not card:IsShown(), "its box: gone on an inner view")
				P.Home()
				Line():Click()
				Flush(SettingsPanel, 0.6)
				Check(ns.ShownOptionsPage() == you.PAGE and you.under:IsVisible(), "its box clicked: Text on You", ns.ShownOptionsPage())
				Start()
			end
			-- No spell on the list: no number.
			local spells = db.combatTextSpells
			db.combatTextSpells = {}
			P.Home()
			for _, line in ipairs(LinesOf(Page())) do
				if line.item.to == "spells" then Check((line.sum:GetText() or "") == "", "no spells: no 0", line.sum:GetText()) end
			end
			db.combatTextSpells = spells
			P.Home()
		else
			-- The mark dragged, and right-clicked.
			Open("place")
			Check(P.mark1:IsShown() and P.cam:IsShown() and P.real:IsShown(), "Place: its mark, camera and try")
			local from = { height = 0, across = 0 }
			local list = P.DragTo(36, 27.5, from)
			Check(list[1][2] == 50 and list[2][2] == 50, "dragged: by its own scale, in fives", list[1][2] .. " " .. list[2][2])
			Try("dragged", function() P.Drop(list) end)
			db.selfTextHeight = 40
			P.Draw()
			Try("the mark right-clicked", function() P.mark1:Click("RightButton") end, function(at) Check(db.selfTextHeight == 0, at) end)
			db.selfTextHeight = nil
			P.Home()
			Check(not P.mark1:IsShown() and not P.cam:IsShown(), "off Place: they're gone")
			-- The game's draws it: the look is grey, no texts of ours.
			db.selfTextBy = "game"
			P.Draw()
			for _, line in ipairs(LinesOf(Page())) do
				Check((line.item.dead or false) == (line.item.to ~= "shown"), "the game's: all but Shown is grey: " .. line.item.name)
			end
			db.selfTextBy = nil
			-- The game's own motion: what it leaves out isn't there.
			db.selfTextMotion = "game"
			Open("motion")
			local keys = {}
			for i, row in ipairs(RowsOf(Page())) do keys[i] = row.row.key end
			table.sort(keys)
			keys = table.concat(keys, " ")
			Check(keys == "selfTextMerge selfTextMost selfTextMotion" and #LinesOf(Page()) == 0, "the game's motion: only what it uses, no More", keys)
			db.selfTextMotion = nil
			-- The first page has the kinds your game makes, More the others; one turned on in the game comes out of More.
			local Get, off = GetCVar, {}
			GetCVar = function(name) if off[name] then return "0" end return name:find("^floatingCombatText.*_v2$") and "1" or Get(name) end
			local function KindsOn()
				local ids = {}
				for _, line in ipairs(LinesOf(Page())) do if line.item.to == "kind" then ids[#ids + 1] = line.item.r end end
				return table.concat(ids, " ")
			end
			P.Home()
			Check(KindsOn() == "damage miss heal shield power combo aura", "all on in the game: seven on the first page", KindsOn())
			Open("kinds")
			Check(KindsOn() == "alert low combat reward other", "...Spell alerts first under More", KindsOn())
			P.Home()
			-- "< Text on You": back to Combat Text.
			db.selfTextStyle = false
			P.Draw()
			Check(P.shield:IsShown() and Page().head:GetFrameLevel() > P.shield:GetFrameLevel(), "< Text on You: over the shield, the page off")
			db.selfTextStyle = true
			P.Draw()
			Page().head.back:Click()
			Flush(SettingsPanel, 0.3)
			Check(ns.ShownOptionsPage() == "Combat Text Style", "< Text on You goes back to Combat Text", ns.ShownOptionsPage())
			Start()
			for _, group in ipairs(ns.SELF_TEXT_GROUPS) do for _, tick in ipairs(group.id ~= "power" and group.tick or {}) do off[tick] = true end end
			P.Home()
			Check(KindsOn() == "damage heal shield power", "most off in the game: only the four it makes", KindsOn())
			Open("kinds")
			Check(KindsOn() == "miss combo aura alert low combat reward other", "...the others under More", KindsOn())
			off.floatingCombatTextAuras_v2 = nil
			P.Home()
			Check(KindsOn() == "damage heal shield power aura", "Auras on in the game: on the first page", KindsOn())
			GetCVar = Get
			-- The preview's texts apart, so each can be read: every look, every place, all of them and one kind alone.
			local looks = { { id = "down", size = 1, crit = 1.5, motion = "down" } }
			for _, look in ipairs(ns.SELF_TEXT_LOOKS) do looks[#looks + 1] = look end
			for _, look in ipairs(looks) do
				local worst, at, seen = 0, "", 0
				for _, view in ipairs({ "home", "kind" }) do
					db.selfTextMotion, db.selfTextSize, db.selfTextCrit = look.motion, look.size, look.crit
					if view == "home" then P.Home() else Open("kind", "damage") end
					for step = 1, 260 do
						P.With(P.Advance, 0.05)
						local boxes = {}
						for i, text in ipairs(P.board.live) do
							if text:GetAlpha() > 0.5 then
								local _, size = text:GetFont()
								local scale = text.atScale or 1
								boxes[#boxes + 1] = { text.atX, text.atY, text:GetStringWidth() * scale / 2, size * 0.7 * scale / 2, text:GetText() }
							end
							seen = math.max(seen, i)
						end
						for i, a in ipairs(boxes) do
							for j = i + 1, #boxes do
								local b = boxes[j]
								local wide = a[3] + b[3] - math.abs(a[1] - b[1])
								local over = a[4] + b[4] - math.abs(a[2] - b[2])
								if wide > 2 and over > worst then worst, at = over, ("%s, %.2f s: %s on %s"):format(view, step * 0.05, a[5], b[5]) end
							end
						end
					end
				end
				if os.getenv("CT_PROBE") then print(("PROBE %s: %.1f px over (%s), %d at once"):format(look.id, worst, at, seen)) end
				Check(worst <= 3, look.id .. ": no text on another", ("%.1f px, %s"):format(worst, at))
			end
			db.selfTextMotion, db.selfTextSize, db.selfTextCrit = nil, nil, nil
			-- A color "off" from an old save: hidden, and its switch shows it.
			db.selfText_damageColor = "off"
			P.Home()
			for _, line in ipairs(LinesOf(Page())) do
				if line.item.r == "damage" then
					Check(not line.item.on, "an old hidden color: off")
					line.switch:Click()
				end
			end
			Check(db.selfText_damageColor == "game" and db.selfText_damageShow == true, "...on again")
			ns.Studio.Undo()
			db.selfText_damageColor, db.selfText_damageShow = nil, nil
		end
		-- The page off: grey, says so, and its switch alone.
		P.Home()
		db[P.spec.key] = false
		P.Draw()
		Check(P.shield:IsShown() and P.note:IsShown() and not P.undo:IsShown() and P.halt, "the page off: grey, with its note, stopped")
		db[P.spec.key] = true
		P.Draw()
		Check(not P.shield:IsShown() and not P.note:IsShown() and not P.halt, "the page on again")
		P.play:Click()
		Check(P.halt, "Stop: stopped")
		P.play:Click()
		-- The search's stands: each opens a view that's there.
		local n = 0
		for _, stand in ipairs({ P.stands:GetChildren() }) do
			if stand.openSection then
				n = n + 1
				local ok, err = pcall(stand.openSection)
				Check(ok and Page(), "stand " .. tostring(stand.searchLabel), err)
			end
		end
		Check(n > 20, "the search's stands", n)
		P.Home()
		end
		if part < 2 then Rest() end
	elseif what == "kit" then
		local before = Snap()
		local now, timers = 1000, {}
		GetTime = function() return now end
		debugprofilestop = function() return os.clock() * 1000 end
		C_Timer.After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
		C_Timer.NewTicker = function(every, fn)
			local t = { at = now + every, every = every, fn = fn, Cancel = function(self) self.off = true end }
			timers[#timers + 1] = t
			return t
		end
		Screenshot = function() end
		StaticPopup_Visible, StaticPopup_Hide = function() end, function() end
		ns.PadTestBox, ns.PadTestBoxHide = function() end, function() end
		local cine = false
		ns.IsCineModeOn = function() return cine end
		Cinematic_ToggleCineMode = function() cine = not cine ns.lastCinematic = cine end
		ns.lastCinematic = false
		wow.Methods.GetModelFileID = function() return 1 end
		ns.HandleSlash("debug combattextstylepage")
		local log, done
		for _ = 1, 20000 do
			now = now + 0.05
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.off then table.remove(timers, i)
				elseif t.at <= now then
					if t.every then t.at = now + t.every else table.remove(timers, i) end
					t.fn(t)
				end
			end
			Flush(SettingsPanel, 0.05)
			ns.CombatTextStep()
			log = CinematicDB.combatTextStylePageTestLog
			for _, line in ipairs(log or {}) do done = done or line:find("DONE: ", 1, true) and line end
			if done then break end
		end
		for _, line in ipairs(log or {}) do print("  | " .. line:sub(1, 230)) end
		Check(done and done:find(" 0 fail", 1, true), "the in-game test finishes, nothing failed", tostring(done))
		local left = {}
		for _, line in ipairs(Diff(before, Snap())) do
			if not line:find("^combatTextStylePageTest") and not line:find("^testQueue") and not line:find("^slashUsage") then left[#left + 1] = line end
		end
		Check(#left == 0, "it leaves your settings as they were", table.concat(left, " | "):sub(1, 500))
	elseif what == "apart" then
		-- (ct) The stage's numbers apart, so each can be read: the fight, each text alone, the schools, a miss's words.
		Start()
		local size = function(number) return select(2, number.text:GetFont()) * number.text:GetEffectiveScale() / P.stage:GetEffectiveScale() end
		local list = { { "home" }, { "schools" }, { "kids", "miss" }, { "kids", "spellMiss" } }
		for _, id in ipairs({ "swing", "spell", "pet", "heal", "swingCrit", "spellFire", "spellCrit", "miss", CT.SpellId("Arcane Missiles") }) do list[#list + 1] = { "node", id } end
		for _, view in ipairs(list) do
			if view[1] == "home" then P.Home() else Open(view[1], view[2]) end
			local worst, at, most = 0, "", 0
			for step = 1, 240 do
				P.With(P.Advance, 0.05)
				ns.CombatTextStep()
				local boxes = {}
				for _, number in ipairs({ P.layer:GetChildren() }) do
					if number:IsShown() and number.text and number:GetAlpha() > 0.4 then
						local x, y = number.text:GetCenter()
						local scale = number.text:GetEffectiveScale() / P.stage:GetEffectiveScale()
						if x then boxes[#boxes + 1] = { x * scale, y * scale, number.text:GetStringWidth() * scale / 2, size(number) * 0.35, number.text:GetText() } end
					end
				end
				most = math.max(most, #boxes)
				for i, a in ipairs(boxes) do
					for j = i + 1, #boxes do
						local b = boxes[j]
						local over = a[4] + b[4] - math.abs(a[2] - b[2])
						if a[3] + b[3] - math.abs(a[1] - b[1]) > 2 and over > worst then
							worst, at = over, ("%.2f s: %s on %s"):format(step * 0.05, a[5], b[5])
						end
					end
				end
			end
			print(("APART %s: %.1f px over (%s), %d at once"):format(Name(view), worst, at, most))
			Check(most > 0 and worst <= 3, Name(view) .. ": no number on another", ("%.1f px, %s"):format(worst, at))
		end
	elseif what == "cost" then
		Start()
		local function Cost(name, times, fn)
			fn(1)
			collectgarbage() collectgarbage("stop")
			local kb, at = collectgarbage("count"), os.clock()
			for i = 1, times do fn(i) end
			print(("COST %s %s: %.3f ms, %.2f KB"):format(which, name, (os.clock() - at) * 1000 / times, (collectgarbage("count") - kb) / times))
			collectgarbage("restart")
		end
		Cost("a frame of the stage", 1000, function() P.With(P.Advance, 0.016) end)
		Cost("home drawn again", 50, function() P.Home() end)
		Cost("a line pointed at", 50, function(i) P.Point(i % 2 == 0 and (which == "ct" and "swing" or "heal") or "damage") end)
		P.Point(nil)
		local key = which == "ct" and CT.Key("all", "Size") or "selfTextSize"
		Cost("one setting changed", 50, function(i) P.Write("test", { { key, 1 + i % 7 / 10 } }) end)
	end
	for i = warned + 1, #wow.warnings do Check(false, "warning", wow.warnings[i]) end
	print(("%s combattextpage %s %s %s%s: %d tried, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, what, which, lang and " " .. lang or "", tried, fails))
end
if shot then
	-- (Its view, whenever the page draws.)
	local real = dofile
	dofile = function(path, ...)
		local made = real(path, ...)
		if not path:find("offline/load.lua", 1, true) then return made end
		return function(...)
			local all = { made(...) }
			local P = which == "ct" and all[1].combatTextPage or all[1].selfTextMenu
			local t, r = what:match("^(%w+):(.*)$")
			r = r:gsub("many", "")
			Spells(all[1].db)
			if P then
				local draw = P.Draw
				function P.Draw()
					P.stack = t == "home" and { { t = "home" } } or { { t = "home" }, { t = t, r = r ~= "" and r or nil } }
					return draw()
				end
			end
			return unpack(all)
		end
	end
end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=" .. (which == "ct" and "combat text style" or "text on you") ..
	",on=styleGeneral,on=combatTextStyle,on=selfTextStyle" .. (lang and ",lang=" .. lang or ""))
if not shot then os.remove(out) end
