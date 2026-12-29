-- /cine debug stylewalk: every one-page Style page, in the game. Offline (Tools/offline/stylewalk.lua) every control of every
-- kind is tried: it saves, the picture follows, Undo. Here what only the game shows, on each page's own views for all:
--   for each control, one or two choices: the page's picture looks otherwise, and so does something of the game's own on
--   screen (your frame, bars, minimap, resources, plates near you); then Undo, and both look as before (PASS/FAIL);
--   a shot of each page as it is, and one of each view with every control on it changed at once.
-- "nothing real follows" is logged, not failed: no target, group, fight or tooltip is up here.
-- One step a page. Hands off all along, solo. Your settings are kept first and put back at the end.
-- Into CinematicDB.styleWalkTestLog. Dev copy only.
local _, ns = ...
local GONE = "<nil>"

-- { page object, name, its switches (on for the run), what of the game's it dresses (frames by name) }
local PAGES = {
	{ "actionPage", "Action Bar", { "abStyle" }, { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "ActionButton1" } },
	{ "unitPage", "Unit Frame", { "ufStyle" }, { "PlayerFrame", "PetFrame" } },
	{ "raidPage", "Raid Frame", { "rfStyle" }, { "CompactPartyFrame", "CompactRaidFrameContainer" } },
	{ "castPage", "Cast", { "unitCastStyle", "ufStyle", "plateCastStyle" }, { "PlayerCastingBarFrame" } },
	{ "platePage", "Nameplate", { "handlePlates", "handlePlateStyle" }, "plates" },
	{ "namePage", "Name", { "handlePlates", "handleNames" }, "plates" },
	{ "minimapPage", "Minimap", { "minimapStyle" }, { "MinimapCluster", "Minimap" } },
	{ "tooltipPage", "Tooltip", { "mouseover", "tooltipStyle" }, {} },
	{ "personalPage", "Personal Resource", { "prdStyle" }, { "PersonalResourceDisplayFrame" } },
	{ "combatTextPage", "Combat Text", { "combatTextStyle" }, {} },
	{ "selfTextMenu", "Text on You", { "selfTextStyle" }, {} },
	{ "chatPage", "Chat", { "showInChat", "chatStyle" }, { "ChatFrame1", "ChatFrame1Tab" } },
}
-- (Read again for each choice: what no setting is.)
local QUIET = { log = true, hubLastTab = true, hubLastLook = true, hubKept = true, groupKept = true, sectionsOpen = true, savedCVars = true,
	savedCVarBits = true }

local function Copy(value)
	if type(value) ~= "table" then return value end
	local made = {}
	for key, each in pairs(value) do made[key] = Copy(each) end
	return made
end
local function Ser(value)
	if type(value) ~= "table" then return tostring(value) end
	local keys, words = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do
		local each = Ser(value[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end
-- (Tables that no Style page writes, saved logs, recordings, are big: only the layout's and the kinds' are read.)
local TABLES = { plateLayoutData = true, plateTypes = true, plateThemeYours = true, nameThemeKept = true }
local function Snap()
	local made = {}
	for key, value in pairs(ns.db) do
		if type(key) == "string" and not QUIET[key] and (type(value) ~= "table" or TABLES[key]) then
			made[key] = type(value) == "table" and Ser(value) or value
		end
	end
	return made
end
local function Read(snap, key)
	local value = snap[key]
	if value == nil then value = ns.DEFAULTS[key] end
	if type(value) == "table" then value = Ser(value) end
	if value == "{}" then return nil end -- (a layout begun and put back: the same as none)
	return value
end
local function Changed(a, b)
	local list = {}
	local function One(key)
		local x, y = Read(a, key), Read(b, key)
		if x ~= y and not (type(x) == "number" and type(y) == "number" and math.abs(x - y) < 1e-6) then list[#list + 1] = key end
	end
	for key in pairs(a) do One(key) end
	for key in pairs(b) do if a[key] == nil then One(key) end end
	table.sort(list)
	return list
end

-- How a frame and all in it look: a line for each piece shown. Secret values are left out.
local function Word(value)
	if issecretvalue and issecretvalue(value) then return "?" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Ask(object, method)
	local fn = object[method]
	if type(fn) ~= "function" then return "" end
	local ok, a, b, c, d = pcall(fn, object)
	if not ok then return "?" end
	return Word(a) .. "," .. Word(b) .. "," .. Word(c) .. "," .. Word(d)
end
local LOOKS = { Texture = { "GetAtlas", "GetTexture", "GetVertexColor", "GetAlpha", "GetSize", "GetTexCoord", "GetBlendMode" },
	FontString = { "GetText", "GetFont", "GetTextColor", "GetShadowColor", "GetShadowOffset", "GetAlpha", "GetSize" },
	Frame = { "GetAlpha", "GetScale", "GetSize" } }
-- (fine: a line for each thing asked of a piece: a cast bar's fill grows by itself, but its texture doesn't change.)
-- (skip: a button that isn't the picture: Undo comes up with any change.)
local function LookOf(root, into, name, fine, skip)
	local budget = 4000
	local function Walk(frame, path, depth)
		if depth > 14 or budget <= 0 or frame == skip then return end
		local okShown, shown = pcall(frame.IsShown, frame)
		if not okShown or issecretvalue and issecretvalue(shown) or not shown then return end
		if pcall(frame.IsForbidden, frame) and frame:IsForbidden() then return end
		local any
		local function Note(object, kind, at)
			budget, any = budget - 1, true
			local words = {}
			for i, method in ipairs(LOOKS[kind]) do
				words[i] = Ask(object, method)
				if fine then into[at .. ":" .. method] = words[i] end
			end
			if not fine then into[at] = table.concat(words, " ") end
		end
		for i, region in ipairs({ frame:GetRegions() }) do
			local kind = region:GetObjectType()
			local ok, up = pcall(region.IsShown, region)
			if LOOKS[kind] and kind ~= "Frame" and ok and not (issecretvalue and issecretvalue(up)) and up then
				Note(region, kind, path .. "/r" .. i)
			end
		end
		for i, child in ipairs({ frame:GetChildren() }) do if Walk(child, path .. "/" .. i, depth + 1) then any = true end end
		-- (A frame with nothing to see in it isn't a look: ours are made once and kept.)
		if any then Note(frame, "Frame", path) end
		return any
	end
	if root then pcall(Walk, root, name, 0) end
	return into
end
-- The color each plate's bar was last given: heard, as Forever can read it back white (q3924's shots showed bars left
-- white, and the run said nothing). The game gives it once as we begin listening.
local heard = setmetatable({}, { __mode = "k" })
local function BarColor(unitFrame)
	local bar = unitFrame and unitFrame.healthBar
	if not (bar and bar.SetStatusBarColor) then return end
	if heard[bar] == nil then
		heard[bar] = false
		hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b) heard[self] = Word(r) .. "," .. Word(g) .. "," .. Word(b) end)
		if ns.GameColorsPlateBar then ns.GameColorsPlateBar(unitFrame) end
		-- (The game sets nothing when it's that color already: read then. Forever reads it right, run qd035.)
		if not heard[bar] then
			local r, g, b = bar:GetStatusBarColor()
			heard[bar] = Word(r) .. "," .. Word(g) .. "," .. Word(b)
		end
	end
	return heard[bar] or nil
end
local function Real(what)
	local into = {}
	if what == "plates" then
		-- (Each by its own frame, never its place in the list, which changes as they come and go: q1c03's four false finds.)
		for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
			local name = tostring(plate)
			-- (Its bar up or not, too: one whose bar only came up now isn't one a setting left behind, run qd035.)
			local bar = plate.UnitFrame and plate.UnitFrame.healthBar
			local okV, up = pcall(function() return bar and bar:IsVisible() end)
			into[name .. "|up"] = tostring(plate.UnitFrame and plate.UnitFrame.unit) .. (okV and Word(up) or "?")
			LookOf(plate, into, name)
			local okC, color = pcall(BarColor, plate.UnitFrame)
			into[name .. "/bar color"] = okC and color or nil
			into[name] = nil -- (its own fade, by how far away it is: the game's)
		end
	else
		for _, name in ipairs(what) do LookOf(_G[name], into, name) end
	end
	return into
end
local function Picture(P)
	local into = LookOf(P.stage, {}, "stage", true)
	if type(P.sample) == "table" and P.sample.lens then LookOf(P.sample.lens, into, "map", true) end
	return into
end
-- A popup a choice brought up (log out, reload...) sat over the page in every shot after it.
local function ClosePopups(r)
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup and popup:IsShown() then
			r:Log("popup: " .. tostring(popup.which))
			popup:Hide()
		end
	end
end
-- (What can't be read, "?", isn't a difference: a name's size turns secret beside a health number, q1c03 on retail.)
local function Same(a, b)
	if a == b then return true end
	if not (a and b and (a:find("?", 1, true) or b:find("?", 1, true))) then return false end
	local other = b:gmatch("[^ ,]+")
	for word in a:gmatch("[^ ,]+") do
		local with = other()
		if word ~= with and word ~= "?" and with ~= "?" then return false end
	end
	return other() == nil
end
local function Apart(a, b, but)
	local list = {}
	-- (A plate that came, went or is another's now isn't compared.)
	local apart = {}
	for _, one in ipairs({ a, b }) do
		for key in pairs(one) do
			local plate = key:match("^(.-)|up$")
			if plate and a[key] ~= b[key] then apart[plate] = true end
		end
	end
	if next(apart) then
		local function Kept(from)
			local into = {}
			for key, value in pairs(from) do if not apart[key:match("^[^/|]+")] then into[key] = value end end
			return into
		end
		a, b = Kept(a), Kept(b)
	end
	for key, value in pairs(a) do if not Same(b[key], value) and not (but and but[key]) then list[#list + 1] = key end end
	for key in pairs(b) do if a[key] == nil and not (but and but[key]) then list[#list + 1] = key end end
	table.sort(list)
	return list
end

-- Yours kept: each setting a page changes, as it was before the first change (Kept.was, saved as it grows; never the
-- kit's own, CineMode among them: those it puts back itself).
local Kept = {}
-- The game's own settings a page writes, which aren't in ours: Edit Mode's minimap Size and Header Underneath (put back
-- here: q5181 and q1c03 each left the player's layout at another size), and the CVars its rows hold (ours give those back
-- themselves: told if not).
local CVARS = { "nameplateUseClassColorForFriendlyPlayerUnitNames", "WorldTextScale_v2", "floatingCombatTextCombatDamage", "floatingCombatTextCombatDamage_v2",
	"floatingCombatTextCombatHealing", "floatingCombatTextCombatHealing_v2", "floatingCombatTextPetMeleeDamage", "floatingCombatTextPetSpellDamage",
	"floatingCombatTextPetMeleeDamage_v2", "floatingCombatTextPetSpellDamage_v2" }
local function GameNow()
	local Edit, now = ns.MinimapEdit, {}
	if Edit and Edit.Has() then now["Edit Mode Size"], now["Edit Mode Header Underneath"] = Edit.Size(), Edit.Under() end
	local function One(cvar)
		local ok, value = pcall(C_CVar.GetCVar, cvar)
		now[cvar] = ok and value or nil
	end
	for _, cvar in ipairs(CVARS) do One(cvar) end
	for _, entry in ipairs(ns.GAME_PLATE_SETTINGS or {}) do One(entry.cvar) end
	return now
end
local function GameBack(game)
	local Edit = ns.MinimapEdit
	if not (game and Edit and Edit.Has()) then return end
	if game["Edit Mode Size"] and math.abs(Edit.Size() - game["Edit Mode Size"]) > 0.01 then Edit.SIZE.set(game["Edit Mode Size"]) end
	if game["Edit Mode Header Underneath"] ~= nil and Edit.Under() ~= game["Edit Mode Header Underneath"] then Edit.UNDER.set(game["Edit Mode Header Underneath"]) end
end
local function GameLeft(game)
	local left, now = {}, GameNow()
	for key, value in pairs(game) do if now[key] ~= value then left[#left + 1] = key .. " " .. tostring(value) .. " > " .. tostring(now[key]) end end
	table.sort(left)
	return left
end
local function PutBack(was)
	GameBack(Kept.game)
	for key, value in pairs(was) do
		if value == GONE then ns.db[key] = nil else ns.db[key] = Copy(value) end
	end
	if ns.BumpSettings then ns.BumpSettings() end
	if not ns.Studio then return end
	ns.Studio.ClearHistory()
	-- (The game's frames dressed again: each look's own refresh.)
	for _, frame in pairs(ns.Studio.frames) do ns.Studio.RefreshFrame(frame) end
end
local function Keep(r)
	if Kept.run ~= r then
		Kept.run, Kept.was = r, {}
		r:Keep("was", Kept.was)
		Kept.game = GameNow()
		r:Keep("game", Kept.game)
	end
	Kept.start, Kept.tables = Snap(), {}
	for key in pairs(TABLES) do Kept.tables[key] = Copy(ns.db[key]) end
	return Kept.was
end
local function Track()
	for _, key in ipairs(Changed(Kept.start, Snap())) do
		if Kept.was[key] == nil then
			local value = Kept.tables[key]
			if value == nil then value = Kept.start[key] end
			Kept.was[key] = value == nil and GONE or value
		end
	end
end
local function On(page)
	ns.db.styleGeneral = true
	for _, key in ipairs(page[3]) do ns.db[key] = true end
	Track()
	if ns.BumpSettings then ns.BumpSettings() end
end

-- The page's rows, and the lines that open something, as they're up now.
local function Under(root, visit, depth)
	if (depth or 0) > 12 then return end
	for _, child in ipairs({ root:GetChildren() }) do
		if child:IsShown() and visit(child) ~= false then Under(child, visit, (depth or 0) + 1) end
	end
end
local function Here(P)
	local rows, doors = {}, {}
	Under(P.under, function(f)
		if f.row and f.Show1 then
			if not (f.shield and f.shield:IsShown()) then
				if f.row.t == "nav" then
					if not f.row.open then doors[#doors + 1] = f end
				else
					rows[#rows + 1] = f
				end
			end
			return false
		end
		if f:GetObjectType() == "Button" and f.sum and f.arrow and f.SetSummary then doors[#doors + 1] = f end
	end)
	return rows, doors
end
local function At(P)
	local view = P.View and P.View() or P.view
	if type(view) == "table" then
		local plain = {}
		for key, value in pairs(view) do if key ~= "from" and type(value) ~= "table" then plain[key] = value end end
		view = Ser(plain)
	end
	return tostring(view)
end
local function Home(P)
	if not (P.under and P.under:IsVisible()) then ns.OpenOptions(P.PAGE) end
	if P.Home then P.Home() else P.Go("home") end
	if P.scope then P.scope = "all" P.Draw() end
end

-- What a control can be set to: the one furthest from now, and one more.
local function Choices(frame)
	local control, list = frame.control, {}
	if not control then return list end
	if control.slider then
		local slider = control.slider
		local low, high = slider:GetMinMaxValues()
		list[1] = { "other end", function()
			slider:SetValue(math.abs(slider:GetValue() - low) < (high - low) / 2 and high or low)
			local up = slider:GetScript("OnMouseUp")
			if up then up(slider, "LeftButton") end
		end }
		return list
	end
	if frame.row.t == "line" then return list end
	if control:GetObjectType() == "Button" then
		if control.arrow then
			local C = ns.Studio.C
			local function Listed()
				local got
				local open = C.OpenList
				C.OpenList = function(_, options, now, pick) got = { options, now, pick } end
				local ok, err = pcall(control.Click, control)
				C.OpenList = open
				if not ok then error(err, 0) end
				return got
			end
			local got = Listed()
			for _, option in ipairs(got and got[1] or {}) do
				if option.value ~= nil and option.value ~= got[2] and not option.title then
					list[#list + 1] = { tostring(option.value), function() Listed()[3](option.value) end }
				end
			end
			if #list > 2 then list = { list[math.ceil(#list / 2)], list[#list] } end
			return list
		end
		return { { "the other", function() control:Click() end } }
	end
	for _, b in ipairs(control.buttons or control.dots or {}) do
		if b:IsShown() and not b.on and not b.more then list[#list + 1] = { tostring(b.value), function() b:Click() end, b = b, value = b.value } end
	end
	if #list > 2 then list = { list[#list], list[math.ceil(#list / 2)] } end
	return list
end

local function Playing(P) return P.Restart ~= nil end -- (a text page: its picture moves by itself)

-- The game's Personal Resource Display on for its page: off, a card covers the page (Forever's run, q5181).
local DISPLAY = "nameplateShowSelf"
local function DisplayBack(was) if was and C_CVar.GetCVar(DISPLAY) ~= was then C_CVar.SetCVar(DISPLAY, was) end end

local function Walk(r, page)
	local P = ns[page[1]]
	if not P then return r:Skip("no such page: Style left out, or not on this client") end
	local was = Keep(r)
	On(page)
	ns.OpenOptions(P.PAGE)
	if not r:Verdict(r:WaitStable(function() return P.under and P.under:IsVisible() end, 0.3, 6, 0.1), page[2] .. ": the page is up") then
		return PutBack(was)
	end
	Home(P)
	r:Sleep(0.3)
	-- (Off, its picture stands still and it has no Undo: every line below would be wrong.)
	if not r:Verdict(not (P.note and P.note:IsShown()), page[2] .. ": the page is on") then return PutBack(was) end
	r:Shot(page[2] .. ", as it is", { behind = _G.SettingsPanel })
	-- (What moves with nothing changed: a sparkle, a clock, a plate walking off.)
	local moves, a = {}, Real(page[4])
	for _ = 1, 3 do
		r:Sleep(0.25)
		local b = Real(page[4])
		for _, key in ipairs(Apart(a, b)) do moves[key] = true end
		a = b
	end
	-- (As the game's own are with nothing changed: every view's put-back is held against it.)
	local base = Real(page[4])
	-- (Views: from the first page by its lines and its rows that open one; not a kind's own, tried offline.)
	local list, met = { { path = {}, name = "home" } }, {}
	Home(P)
	met[At(P)] = true
	local function Follow(path)
		Home(P)
		for _, f in ipairs(path) do
			if not f:IsVisible() then return false end
			f:Click()
		end
		return P.under:IsVisible()
	end
	local tried, wrong, still, quiet, i = 0, 0, {}, {}, 1
	local function Bad(words) wrong = wrong + 1 r:Fail(page[2] .. " | " .. words) end
	while list[i] do
		local view = list[i]
		i = i + 1
		if Follow(view.path) then
			r:Sleep(0.05)
			local _, doors = Here(P)
			for _, door in ipairs(doors) do
				if #list < 40 and door:IsVisible() then
					local ok = pcall(door.Click, door)
					local at = ok and P.under:IsVisible() and At(P)
					-- (A kind's own pages have the controls of every other kind's: the first of them stands for them all.)
					local kind = at and at:match("r=(%w+)") or "all"
					local like = kind ~= "all" and "kind " .. (at:match("t=(%w+)") or "")
					if at and not met[at] and not at:find("r=%u") and not (like and met[like]) then
						met[at] = true
						if like then met[like] = true end
						local path = {}
						for n, each in ipairs(view.path) do path[n] = each end
						path[#path + 1] = door
						list[#list + 1] = { path = path, name = at }
					end
					Follow(view.path)
				end
			end
			r:Sleep(0.05)
			local at, loud = At(P), 0
			local rows = Here(P)
			for _, frame in ipairs(rows) do
				local name = view.name .. " > " .. tostring(frame.row.l)
				local enter, leave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
				if enter then pcall(enter, frame) end
				local okList, choices = pcall(Choices, frame)
				if not okList then Bad(name .. ": " .. tostring(choices)) choices = {} end
				local shows, follows, any = false, false, 0
				-- (What moves in the picture by itself, once pointed at: its cast, its outline's glow.)
				local plays, seen = {}, not Playing(P) and #choices > 0 and Picture(P)
				for _ = 1, seen and 3 or 0 do
					r:Sleep(0.05)
					local now = Picture(P)
					for _, key in ipairs(Apart(seen, now)) do plays[key] = true end
					seen = now
				end
				for _, choice in ipairs(choices) do
					if frame:IsVisible() and At(P) == at then
						local before, picture, real = Snap(), Picture(P), Real(page[4])
						local ok, err = pcall(choice[2])
						r:Sleep(0.06)
						local changed = Changed(before, Snap())
						if #changed > 0 then Track() end
						-- (Plate colors ease in: waited for, or there'd be nothing to go back from.)
						if page[4] == "plates" and frame.row.t == "col" then r:Sleep(0.6) end
						tried = tried + 1
						if not ok then
							Bad(name .. " = " .. choice[1] .. ": " .. tostring(err))
						elseif #changed > 0 then
							any = any + 1
							-- (Clicked, it's the one that's lit: a cast color saved as nothing the bar knew stayed unlit, q1c03.)
							if choice.b and choice.b.Paint and choice.b.value == choice.value and not choice.b.on then
								Bad(name .. " = " .. choice[1] .. ": doesn't show as picked")
							end
							if #Apart(picture, Picture(P), plays) > 0 then shows = true end
							if #Apart(real, Real(page[4]), moves) > 0 then follows = true end
							if not ns.CanUndoEdit(ns.EditsPage()) then Bad(name .. " = " .. choice[1] .. ": no Undo") end
							ns.Studio.Undo()
							r:Sleep(0.06)
							local left = Changed(before, Snap())
							if #left > 0 then Bad(name .. " = " .. choice[1] .. ": Undo leaves " .. table.concat(left, " "):sub(1, 160)) end
							local off = Apart(real, Real(page[4]), moves)
							if #off > 0 then
								-- (A fade on its way: looked at once more.)
								r:Sleep(0.6)
								off = Apart(real, Real(page[4]), moves)
							end
							if #off > 0 then
								Bad(("%s = %s: the game's own don't go back, %d pieces, %s: %s > %s"):format(name, choice[1], #off, off[1],
									tostring(real[off[1]]):sub(1, 300), tostring(Real(page[4])[off[1]]):sub(1, 300)))
								for _, key in ipairs(off) do moves[key] = true end -- (said once)
							end
						end
					end
				end
				if leave then pcall(leave, frame) end
				if any > 0 and not shows and not Playing(P) then quiet[#quiet + 1] = name end
				if any > 0 and not follows then still[#still + 1] = name end
			end
			-- All of the view's changed at once, for a look at it.
			for _, frame in ipairs(rows) do
				local okList, choices = pcall(Choices, frame)
				if okList and choices[1] and frame:IsVisible() and pcall(choices[1][2]) then loud = loud + 1 end
				if At(P) ~= at then Follow(view.path) end
			end
			Track()
			ClosePopups(r)
			for _, frame in ipairs(rows) do
				local control = frame.control
				if control and control.slider and control.edit and frame:IsVisible() then
					local says, at2 = tostring(control.edit:GetText()), control.slider:GetValue() * (frame.row.scale or 1)
					local number = tonumber(says:match("%-?[%d%.]+"))
					if number and math.abs(number - at2) > 0.6 then Bad(view.name .. " > " .. tostring(frame.row.l) .. ": its box says " .. says .. ", its slider " .. at2) end
				end
			end
			if loud > 1 then
				r:Sleep(0.2)
				r:Shot(("%s, %s, %d changed"):format(page[2], view.name, loud), { behind = _G.SettingsPanel })
			end
			PutBack(was)
			On(page)
			ClosePopups(r)
			r:Sleep(0.4) -- (the game's own back before the next is measured)
			local left = Apart(base, Real(page[4]), moves)
			for _ = 1, 10 do
				if #left == 0 then break end
				r:Sleep(0.25)
				left = Apart(base, Real(page[4]), moves)
			end
			if #left > 0 then
				local words = ("%s: all put back, %d pieces of the game's own aren't: %s: %s > %s"):format(view.name, #left, left[1],
					tostring(base[left[1]]):sub(1, 300), tostring(Real(page[4])[left[1]]):sub(1, 300))
				-- (A button or a bar changes by itself in play: only a plate's is a find.)
				if page[4] == "plates" then Bad(words) else r:Log(words) end
				for _, key in ipairs(left) do moves[key] = true end
			end
		end
	end
	-- (Which way Forever's bars read: heard against read back, three of them.)
	if page[4] == "plates" then
		local n = 0
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			local bar = plate.UnitFrame and plate.UnitFrame.healthBar
			if bar and heard[bar] and n < 3 then
				n = n + 1
				local fill = bar:GetStatusBarTexture()
				r:Log(("bar color, %s: heard %s, read %s, its fill %s"):format(tostring(plate.UnitFrame.unit), heard[bar], Ask(bar, "GetStatusBarColor"),
					fill and Ask(fill, "GetVertexColor") or "none"))
			end
		end
	end
	for _, name in ipairs(quiet) do r:Log("the picture never follows: " .. name) end
	for _, name in ipairs(still) do r:Log("nothing real follows: " .. name) end
	PutBack(was)
	Home(P)
	-- (2.5 s: Edit Mode's says after 2 whether the game took it.)
	r:WaitStable(function() return #GameLeft(Kept.game) == 0 end, 0.3, 2.5, 0.1)
	local gameLeft = GameLeft(Kept.game)
	if #gameLeft > 0 then Bad("the game's own settings left changed: " .. table.concat(gameLeft, ", "):sub(1, 250)) end
	r:Verdict(tried > 0 and wrong == 0, ("%s: %d views, %d choices, %d wrong; %d the picture never follows, %d nothing real follows"):format(page[2], #list,
		tried, wrong, #quiet, #still))
end

-- Our font on a spare text and its own back, for the fonts of your frame's texts (q77c0: over a SetFont none came back).
local function FontsBack(r)
	local frame = CreateFrame("Frame")
	local function Is(text)
		local file, size, flags = text:GetFont()
		local x, y = text:GetShadowOffset()
		return ("%s %.1f %s shadow %s,%s"):format(tostring(file):match("[^\\]+$") or "?", size or 0, flags or "", Word(x), Word(y))
	end
	local bad, n = {}, 0
	for _, object in ipairs({ _G.GameFontNormalSmall, _G.TextStatusBarText, _G.GameFontHighlight, _G.SystemFont_NamePlate }) do
		for _, tall in ipairs({ false, true }) do
			local text = frame:CreateFontString(nil, "OVERLAY")
			text:SetFontObject(object)
			text:SetText("Way")
			local was = Is(text)
			if tall then text:SetTextHeight(20) end
			ns.SetGameTextFont(text, "Interface\\AddOns\\CinematicDev\\Fonts\\GermaniaOne-Regular.ttf", 7, "OUTLINE", object)
			local on = Is(text)
			ns.FontObjectBack(text, object)
			n = n + 1
			if Is(text) ~= was or not on:find("Germania.* 7%.0") then bad[#bad + 1] = was .. " > " .. on .. " > " .. Is(text) end
			text:Hide()
		end
	end
	r:Verdict(n > 0 and #bad == 0, ("our font on a spare text and its own back: %d tried, %d wrong %s"):format(n, #bad, table.concat(bad, " | ")))
end

local function Page(r, i)
	local page = PAGES[i]
	local display = page[1] == "personalPage" and C_CVar.GetCVar(DISPLAY) or nil
	if display then
		r:Keep("display", display)
		C_CVar.SetCVar(DISPLAY, "1")
		r:Sleep(0.5)
	end
	if page[1] == "unitPage" then
		local ok, err = pcall(FontsBack, r)
		if not ok then r:Fail("fonts back stopped: " .. tostring(err)) end
	end
	-- (Retail's layout, 100% on Dec 10 by its saved file: q5181 left it at 50%, q1c03 at 200%. Once, before it's kept.)
	local Edit = page[1] == "minimapPage" and ns.isRetail and not ns.db.styleWalkTestMended and ns.MinimapEdit
	if Edit and Edit.Has() then
		-- (Any other size: put right by the player since, theirs.)
		local mended = math.abs(Edit.Size() - 2) > 0.01
		if not mended then
			Edit.SIZE.set(1)
			mended = r:WaitStable(function() return _G.MinimapCluster:GetSettingValue(Enum.EditModeMinimapSetting.Size) == 100 end, 0.3, 3, 0.1)
			r:Verdict(mended, "your minimap's Edit Mode size back to 100%, now " .. Edit.Size() * 100 .. "%")
		end
		ns.db.styleWalkTestMended = mended and true or nil
	end
	Walk(r, page)
	DisplayBack(display)
end
-- (In PAGES' order, each written out: Tools/testqueue.py reads the keys here.)
local steps = {
	{ key = "action", title = "Action Bar Style, every control", handsOff = true, run = function(r) Page(r, 1) end },
	{ key = "unit", title = "Unit Frame Style, every control", handsOff = true, run = function(r) Page(r, 2) end },
	{ key = "raid", title = "Raid Frame Style, every control", handsOff = true, run = function(r) Page(r, 3) end },
	{ key = "cast", title = "Cast Style, every control", handsOff = true, run = function(r) Page(r, 4) end },
	{ key = "plate", title = "Nameplate Style, every control", handsOff = true, run = function(r) Page(r, 5) end },
	{ key = "name", title = "Name Style, every control", handsOff = true, run = function(r) Page(r, 6) end },
	{ key = "minimap", title = "Minimap Style, every control", handsOff = true, run = function(r) Page(r, 7) end },
	{ key = "tooltip", title = "Tooltip Style, every control", handsOff = true, run = function(r) Page(r, 8) end },
	{ key = "personal", title = "Personal Resource Style, every control", handsOff = true, run = function(r) Page(r, 9) end },
	{ key = "combattext", title = "Combat Text Style, every control", handsOff = true, run = function(r) Page(r, 10) end },
	{ key = "selftext", title = "Text on You Style, every control", handsOff = true, run = function(r) Page(r, 11) end },
	{ key = "chat", title = "Chat Style, every control", handsOff = true, run = function(r) Page(r, 12) end },
}
ns.TestKit.Define({
	name = "stylewalk",
	key = "styleWalkTest",
	title = "Every Style page, every control",
	about = "each control changes the page's picture and the game's own frames, and Undo puts both back; shots of every view",
	needs = "Out of a fight, solo, by some NPCs",
	gamepad = false,
	files = { "Style/RowKit.lua", "Style/UnitPage.lua", "Style/RaidPage.lua", "Style/ActionBarPage.lua", "Style/MinimapPage.lua",
		"Style/TooltipPage.lua", "Style/PersonalPage.lua", "Plates/PlatePage.lua", "Plates/NamePage.lua", "Style/TextPageKit.lua",
		"Style/CombatTextMenu.lua", "Style/SelfTextMenu.lua" },
	putBack = function(extra)
		if extra and type(extra.display) == "string" then DisplayBack(extra.display) end
		if extra and extra.game then Kept.game = extra.game end
		if not (extra and extra.was) then return "nothing changed" end
		PutBack(extra.was)
		return "your Style settings back"
	end,
	steps = steps,
})
