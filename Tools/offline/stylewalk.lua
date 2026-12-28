-- Every control of the one-page Style pages (Style/RowKit.lua's), found by going round the page as a player does, never
-- by a list kept by hand: a new row or view is walked the day it's made. In the Menu Lab's window.
--   python -I Tools/offline/many.py "stylewalk forever raid" "stylewalk forever raid keys" "stylewalk retail unit 1/3" ...
--   python -I Tools/offline/stylewalk.py            all pages, both clients (stylewalk.py names the parts)
-- arg 2: the page (PAGES below). arg 3: "keys", or a part of its views "1/3" (nothing: all of them).
-- arg 4: only the views with these words in their name, as a FAIL line says them ("part=level"): to look at one again.
-- The walk, each choice of each control:
--   it changes a saved setting; the picture on top changes with it; Undo puts back every setting AND the picture;
--   rows only there once another says so are walked while they're up.
-- keys: which of the settings the page calls its own (Reset page's list, ns.PageSettings) no control ever changed.
-- What's meant is in stylewalk-known.lua, each with its why; one there that no longer comes up fails too.
-- What each page's own check has (raidpage.lua, unitpage.lua...): fits, names, gold dots, clicks. Not here.
-- luacheck: ignore 111 112 113 121 122 143 211 212 431 631
local client, which, part = arg and arg[1] or "forever", arg and arg[2] or "raid", arg and arg[3] or "1/1"
local PAGES = {
	action = { "actionPage", "action style", "abStyle" },
	unit = { "unitPage", "unit style", "ufStyle,unitCastStyle" },
	cast = { "castPage", "cast style|unit style", "unitCastStyle,ufStyle,plateCastStyle" },
	raid = { "raidPage", "raid style", "rfStyle" },
	personal = { "personalPage", "personal style", "prdStyle" },
	tooltip = { "tooltipPage", "tooltip style", "mouseover,tooltipStyle" },
	minimap = { "minimapPage", "minimap style", "minimapStyle" },
	chat = { "chatPage", "chat style", "showInChat,chatStyle" },
	name = { "namePage", "name style", "handlePlates,handleNames" },
	plate = { "platePage", "nameplate style|nameplate marks", "handlePlates,handlePlateStyle" },
	combattext = { "combatTextPage", "combat text style", "combatTextStyle" },
	selftext = { "selfTextMenu", "text on you", "selfTextStyle" },
}
local spec = assert(PAGES[which], "no such page: " .. tostring(which))
-- Rows there only while a setting on another view says so: the walk's gone round again with it set (keys only: what
-- it's for is that every setting is reached, and one left out here is said).
local SETUPS = {
	raid = { { rfBorder = "thin" }, { rfHealthColor = "health" } },
	unit = { { ufHealthColor = "health" } },
	minimap = { { mmSquare = true }, { theme = "codex" } },
	-- (views: only the views with one of these words, walking them all again takes minutes.)
	name = { { plateNameOutline = 1, plateNameBack = "band", plateNameBackBorder = "line", views = { "nameMore", "band" } } },
}
local keysOnly = part == "keys"
local nth, of = part:match("^(%d+)/(%d+)$")
nth, of = tonumber(nth) or 1, tonumber(of) or 1
local out = ("Tools/style-lab/out/stylewalk-%s-%s-%s.json"):format(client, which, (part:gsub("%W", "-")))
local only = arg and arg[4]
local MOST, MOST_ONE = 8, 2 -- (choices tried of one control: on a page for all, on one kind's own page)
local known = dofile("Tools/offline/stylewalk-known.lua")
local fails, tried, views, F = 0, 0, 0, nil
local seenKnown, told = {}, {}
local function Known(line)
	for i, each in ipairs(known) do
		if (not each.client or each.client == client) and each.page == which and line:find(each[1]) and not (each.but and line:find(each.but)) then
			seenKnown[i] = true
			return true
		end
	end
end
local function Fail(kind, where, more)
	local line = kind .. " | " .. where
	if Known(line .. (more and " (" .. more .. ")" or "")) or told[line] then return end
	told[line] = true
	fails = fails + 1
	print("FAIL " .. line .. (more and more ~= "" and " (" .. tostring(more):sub(1, 700) .. ")" or ""))
end
local function Ser(v)
	if type(v) == "number" then return ("%.3f"):format(v) end
	if type(v) ~= "table" then return tostring(v) end
	local keys, words = {}, {}
	for key in pairs(v) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	-- (Empty tables in it as none: a layout begun and put back, the game's options' kept bits.)
	for _, key in ipairs(keys) do
		local each = Ser(v[key])
		if each ~= "{}" then words[#words + 1] = tostring(key) .. "=" .. each end
	end
	return "{" .. table.concat(words, ",") .. "}"
end
local function Copy(v)
	if type(v) ~= "table" then return v end
	local made = {}
	for key, each in pairs(v) do made[key] = Copy(each) end
	return made
end

local real = dofile
local EditMode = real("Tools/offline/editmodefake.lua")
dofile = function(path, ...)
	local made = real(path, ...)
	if path:find("style%-lab/frames.lua") then F = made end
	if not path:find("offline/load.lua", 1, true) then return made end
	-- What the pages ask of the game, there before Cinematic loads: Edit Mode, and a color by how much health is left.
	return function(c, toc, before, ...)
		return made(c, toc, function(...)
			if before then before(...) end
			EditMode.Install()
			if which == "plate" then real("Tools/offline/gameplatelab.lua")() end
			rawset(_G, "GetPhysicalScreenSize", function() return 1920, 1080 end)
			-- (A nine-slice: its middle and one edge, enough to see it dressed, there and gone.)
			rawset(_G, "NineSliceUtil", { ApplyLayoutByName = function(frame, _, kit)
				if rawget(frame, "TopLeftCorner") then return end
				frame.Center = frame:CreateTexture(nil, "BACKGROUND")
				frame.Center:SetAllPoints()
				frame.Center:SetAtlas((kit or "nineslice") .. "-Center")
				for i, name in ipairs({ "TopLeftCorner", "BottomRightCorner" }) do
					frame[name] = frame:CreateTexture(nil, "BORDER")
					frame[name]:SetSize(4, 4)
					frame[name]:SetPoint(i == 1 and "TOPLEFT" or "BOTTOMRIGHT")
					frame[name]:SetAtlas((kit or "nineslice") .. "-" .. name)
				end
			end })
			rawset(_G, "CLASS_ICON_TCOORDS", setmetatable({}, { __index = function() return { 0, 0.25, 0, 0.25 } end }))
			rawset(_G, "CreateColor", function(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end, GetRGBA = function() return r, g, b, a or 1 end } end)
			rawset(_G, "C_CurveUtil", { CreateColorCurve = function()
				local curve = { points = {} }
				function curve:AddPoint(x, color) self.points[#self.points + 1] = { x, color } end
				function curve:ClearPoints() self.points = {} end
				function curve:SetType() end
				return curve
			end })
			-- (A bit of each of the curve's colors: a change of any shows.)
			rawset(_G, "UnitHealthPercent", function(_, _, curve)
				local points = curve and curve.points
				if not (points and points[1]) then return 0.6 end
				local sum = { 0, 0, 0 }
				for i, point in ipairs(points) do
					for j, part in ipairs({ "r", "g", "b" }) do sum[j] = sum[j] + (point[2][part] or 0) / 2 ^ i end
				end
				return CreateColor(sum[1], sum[2], sum[3], 1)
			end)
		end, ...)
	end
end
-- (WoW Forever's druid has one more bar on Personal Resources.)
if which == "personal" then _G.MENU_DUMP_CLASS = "DRUID" end

_G.MENU_DUMP_AFTER = function(ns, wow, _, Flush)
	local db, P = ns.GetDB(), ns[spec[1]]
	if not (P and P.PAGE) then
		print(("SKIP stylewalk %s %s: no such page on this client"):format(client, which))
		return
	end
	local C = ns.Studio.C
	-- (The game's own settings a row sets: as last written.)
	local cvars, first = {}, {} -- (first: as it was before Cinematic wrote it)
	for _, owner in ipairs({ _G, type(rawget(_G, "C_CVar")) == "table" and _G.C_CVar or {} }) do
		local set = rawget(owner, "SetCVar")
		if set then
			rawset(owner, "SetCVar", function(name, value, ...)
				if first[name] == nil then first[name] = tostring(GetCVar(name)) end
				set(name, value, ...)
				cvars[name] = tostring(value)
				return true
			end)
		end
	end
	-- (Its ticks keep what's written, as the game's do: the lab always reads them on.)
	local bits = {}
	C_CVar.GetCVarBitfield = function(cvar, index)
		local value = bits[cvar .. index]
		if value == nil then return true end
		return value
	end
	C_CVar.SetCVarBitfield = function(cvar, index, on) bits[cvar .. index] = on end
	local QUIET = { log = true, hubLastTab = true, hubLastLook = true, hubKept = true, groupKept = true, sectionsOpen = true,
		savedCVars = true, savedCVarBits = true } -- (what the game's settings were before Cinematic: kept through an Undo)
	local function Snap()
		local made = {}
		for key, value in pairs(db) do
			if type(key) == "string" and not QUIET[key] then made[key] = type(value) == "table" and Ser(value) or value end
		end
		made["Edit Mode"] = Ser(EditMode.fake.on.systems)
		for name, value in pairs(cvars) do made["game setting " .. name] = value end
		return made
	end
	-- (None saved and its default saved are the same setting.)
	local function Read(snap, key)
		local value = snap[key]
		if value == nil then
			value = ns.DEFAULTS[key]
			if type(value) == "table" then value = Ser(value) end
			if value == nil then value = first[key:match("^game setting (.+)") or ""] end
		end
		if value == "{}" then value = nil end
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
	local function Whole()
		local made = {}
		for key, value in pairs(db) do if not QUIET[key] then made[key] = Copy(value) end end
		return made
	end
	local function PutBack(whole)
		for key in pairs(db) do if not QUIET[key] and whole[key] == nil then db[key] = nil end end
		for key, value in pairs(whole) do db[key] = Copy(value) end
		ns.Studio.ClearHistory()
		ns.BumpSettings()
	end

	-- The picture as drawn: every piece in view, its place, art, color and words. (Text pages play theirs: some moments of it.)
	-- (whole: a playing one's first 9 seconds, not 3: its later texts too.)
	local function Picture(whole)
		if keysOnly then return "" end
		local words = {}
		local function Look()
			local list = {}
			local items = F.Dump(P.stage)
			-- (Minimap: its map hangs on the page, over the stage.)
			for _, item in ipairs(type(P.sample) == "table" and rawget(P.sample, "lens") and (F.Dump(P.sample.lens)) or {}) do items[#items + 1] = item end
			for _, item in ipairs(items) do
				-- (Said outright or not at all, the same: a whole texture, no shadow, white.)
				if item.coord and Ser(item.coord) == "{1=0.000,2=1.000,3=0.000,4=1.000}" then item.coord = nil end
				if item.shadow and (item.shadowColor and item.shadowColor[4] == 0 or item.shadow[1] == 0 and item.shadow[2] == 0) then item.shadow = nil end
				if not item.shadow then item.shadowColor = nil end
				if item.vc and Ser({ item.vc[1], item.vc[2], item.vc[3], item.vc[4] or 1 }) == Ser({ 1, 1, 1, 1 }) then item.vc = nil end
				if item.desat == false or item.desat == 0 then item.desat = nil end
				if item.blend == "BLEND" then item.blend = nil end
				if item.justH == "CENTER" then item.justH = nil end
				item.id, item.z, item.clip = nil, item.z and { item.z[1], item.z[3], item.z[4] }, nil
				-- (Its own small words, Undo and Stop, aren't the picture.)
				if not (item.k == "text" and (item.text == ns.L["Undo"] or item.text == ns.L["Stop"] or item.text == ns.L["Play"])) then
					list[#list + 1] = Ser(item)
				end
			end
			table.sort(list)
			words[#words + 1] = table.concat(list, "\n")
		end
		math.randomseed(7)
		if P.Restart and P.Advance then
			P.Restart()
			for i = 1, whole and 180 or 60 do
				if P.With then P.With(P.Advance, 0.05) else P.Advance(0.05) end
				if which == "combattext" then ns.CombatTextStep() end
				if i <= 5 or i % 10 == 0 then Look() end -- (a pop is over in a tenth of a second or two)
			end
		else
			P.DrawStage()
			Look()
		end
		return table.concat(words, "\n--\n")
	end
	-- What differs between two pictures, the first of it.
	local function Differs(a, b)
		local had, only = {}, {}
		for line in a:gmatch("[^\n]+") do had[line] = (had[line] or 0) + 1 end
		for line in b:gmatch("[^\n]+") do
			if (had[line] or 0) > 0 then had[line] = had[line] - 1 else only[#only + 1] = line end
		end
		local gone = {}
		for line, n in pairs(had) do if n > 0 then gone[#gone + 1] = line end end
		table.sort(gone)
		return ("%d pieces: was %s, now %s"):format(math.max(#gone, #only), (gone[1] or "-"):sub(1, 330), (only[1] or "-"):sub(1, 330))
	end
	-- (No raid frames here: the party's drawn as raid frames, or its own rows are never there.)
	if which == "raid" then ns.RaidStyleParty = function() return true end end
	local function Settle() Flush(SettingsPanel, 0) end
	local errors = {}
	local report = ns.ReportError
	ns.ReportError = function(message, ...) errors[#errors + 1] = tostring(message):match("^[^\n]*") return report(message, ...) end

	-- Going round ----------------------------------------------------------------------------------------------
	local function Up() return P.under and P.under:IsVisible() end
	local function At()
		local view = P.View and P.View() or P.view
		if type(view) == "table" then
			local plain = {}
			for key, value in pairs(view) do if key ~= "from" and type(value) ~= "table" then plain[key] = value end end
			view = Ser(plain)
		end
		return tostring(view) .. (P.scope and " " .. tostring(P.scope) or "")
	end
	local function Home()
		if not Up() then ns.OpenOptions(P.PAGE) Flush(SettingsPanel, 0.6) end
		if P.Home then P.Home() else P.Go("home") end
		if P.scope then P.scope = "all" P.Draw() end
		Settle()
	end
	local function Under(root, visit)
		local function Walk(f, depth)
			if depth > 25 or rawget(f, "_shown") == false then return end
			if visit(f) == false then return end
			for _, child in ipairs({ f:GetChildren() }) do Walk(child, depth + 1) end
		end
		Walk(root, 0)
	end
	local function WordsOf(f)
		local best
		local function Of(o) local t = o and o.GetText and o:GetText() return type(t) == "string" and t ~= "" and t or nil end
		best = Of(rawget(f, "name")) or Of(rawget(f, "words")) or Of(rawget(f, "label")) or Of(rawget(f, "title"))
		for _, r in ipairs(best and {} or { f:GetRegions() }) do best = best or Of(r) end
		if not best and rawget(f, "value") ~= nil then best = Ser(f.value) end
		return best and (best:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "*")) or nil
	end
	-- What's on the page now: its rows, and the buttons that belong to none.
	local function Here()
		local rows, loose = {}, {}
		Under(P.under, function(f)
			if rawget(f, "row") and rawget(f, "Show1") then
				local shield = rawget(f, "shield")
				if not (shield and shield:IsShown()) then rows[#rows + 1] = f end
				return false
			end
			if f:GetObjectType() == "Button" and f:GetScript("OnClick") and f ~= P.undo then
				local parent = f:GetParent()
				if not (parent and rawget(parent, "back") == f) then loose[#loose + 1] = f end
			end
		end)
		return rows, loose
	end
	local function Name(f) return WordsOf(f) or f:GetObjectType() end

	-- What a control offers: { name, pick }.
	local Spread
	function Spread(list, most)
		-- (A handful: all of them, or the first and last can be the two that look alike.)
		if #list <= math.max(most, 4) then return list end
		-- (Colors: the leads all of them, Default, Class, By health, then a few of the many alike.)
		local leads, rest = {}, {}
		for _, each in ipairs(list) do table.insert(each.lead and leads or rest, each) end
		if #leads > 0 then
			for _, each in ipairs(Spread(rest, 2)) do leads[#leads + 1] = each end
			return leads
		end
		local picked = {}
		for i = 1, most do picked[i] = list[1 + math.floor((i - 1) * (#list - 1) / (most - 1) + 0.5)] end
		return picked
	end
	local function ListOf(button)
		local got
		local open = C.OpenList
		C.OpenList = function(_, options, now, onPick) got = { options, now, onPick } end
		local ok, err = pcall(button.Click, button)
		C.OpenList = open
		if not ok then error(err, 0) end
		return got
	end
	local function Choices(frame, most)
		local control, list = frame.control, {}
		if rawget(control, "slider") then
			local s = control.slider
			local lo, hi = s:GetMinMaxValues()
			local now = s:GetValue()
			for _, each in ipairs({ { "low", lo }, { "high", hi } }) do
				if math.abs(each[2] - now) > 1e-6 then
					list[#list + 1] = { each[1], function()
						s:SetValue(each[2])
						local up = s:GetScript("OnMouseUp")
						if up then up(s, "LeftButton") end
					end }
				end
			end
			return list
		end
		if frame.row.t == "nav" or frame.row.t == "line" then return list end
		if control:GetObjectType() == "Button" then
			-- (A list, or a switch.)
			if rawget(control, "arrow") then
				local got = ListOf(control)
				for _, option in ipairs(got and got[1] or {}) do
					if option.value ~= nil and option.value ~= got[2] and not option.title
						and not tostring(option.value):find("^lsm:") then -- (the lab's stand-in for shared media lists its own insides)
						list[#list + 1] = { tostring(option.value), function() ListOf(control)[3](option.value) end }
					end
				end
				return Spread(list, most)
			end
			return { { "the other", function() control:Click() end } }
		end
		Under(control, function(f)
			if f:GetObjectType() == "EditBox" then
				list[#list + 1] = { "typed", function()
					f:SetText(f:GetText() == "12" and "13" or "12")
					local enter, lost = f:GetScript("OnEnterPressed"), f:GetScript("OnEditFocusLost")
					if enter then enter(f) end
					if lost then lost(f) end
				end }
			elseif f:GetObjectType() == "Button" and f:GetScript("OnClick") and not rawget(f, "on") then
				if rawget(f, "more") then
					list[#list + 1] = { "a color of your own", function()
						local open = ns.OpenColorPicker
						ns.OpenColorPicker = function(_, _, _, done) done(0.13, 0.57, 0.91) end
						local ok, err = pcall(f.Click, f)
						ns.OpenColorPicker = open
						if not ok then error(err, 0) end
					end }
				else
					local value = rawget(f, "value")
					list[#list + 1] = { value ~= nil and Ser(value) or Name(f), function() f:Click() end,
						-- (Clicked, it's the one that's lit.)
						shows = value ~= nil and rawget(f, "Paint") and function()
							local lit
							Under(control, function(b) if rawget(b, "on") and rawget(b, "value") ~= nil and Ser(b.value) == Ser(value) then lit = true end end)
							return lit
						end or nil,
						lead = frame.row.t == "col" and type(rawget(f, "value")) == "string" }
				end
			end
		end)
		-- (Pictures to pick from: beside their control, not in it.)
		for _, f in ipairs(rawget(control, "buttons") or {}) do
			if f:GetParent() == frame and f:IsShown() and not rawget(f, "on") then
				list[#list + 1] = { tostring(f.value), function() f:Click() end }
			end
		end
		return Spread(list, most)
	end

	-- Two pictures the same but for a hair: a text page's moment, rounded the other way (0.312, 0.313).
	local function Like(a, b)
		if a == b then return true end
		if a:gsub("%-?%d+%.?%d*", "#") ~= b:gsub("%-?%d+%.?%d*", "#") then return false end
		local other = b:gmatch("%-?%d+%.?%d*")
		for number in a:gmatch("%-?%d+%.?%d*") do
			if math.abs(tonumber(number) - tonumber(other())) > 0.0021 then return false end
		end
		return true
	end

	-- One choice: what it changed, the picture with it, and all of it back.
	local reached = {}
	local steady = true
	local Rows, Into
	-- (stays: told of a picture that didn't change, in place of a fail there and then: Rows weighs a control's choices together.)
	-- (shows: whether its control says so once it's picked.)
	local function Try(where, pick, had, depth, most, stays, shows)
		local before, whole, picture, at = Snap(), Whole(), Picture(), At()
		local n = #errors
		tried = tried + 1
		local ok, err = pcall(pick)
		Settle()
		for i = n + 1, #errors do Fail("error", where, errors[i]) end
		if not ok then
			Fail("error", where, err)
			PutBack(whole)
			return "error"
		end
		if not Up() or At() ~= at then
			local moved = Changed(before, Snap())
			for _, key in ipairs(moved) do reached[key] = true end
			if #moved > 0 then PutBack(whole) end
			return "moved"
		end
		local changed = Changed(before, Snap())
		for _, key in ipairs(changed) do reached[key] = true end
		if #changed == 0 then return "nothing" end
		if shows and not shows() then Fail("doesn't show as picked", where, table.concat(changed, " ")) end
		-- (A playing picture that looks the same: all of it, now and once it's back.)
		local same, all = not keysOnly and steady and Picture() == picture, nil
		if same and P.Restart then same, all = false, Picture(true) end
		local function Stays()
			if stays then stays[#stays + 1] = { where, table.concat(changed, " ") } else Fail("picture stays", where, table.concat(changed, " ")) end
		end
		if same then Stays() end
		-- Rows that came up with it.
		if depth < 2 then
			local fresh = {}
			for _, frame in ipairs((Here())) do if not had[frame] then fresh[#fresh + 1] = frame end end
			if #fresh > 0 then Rows(where, fresh, depth + 1, math.min(most, 3)) end
		end
		if not (P.undo and P.undo:IsShown()) then
			Fail("no Undo", where, table.concat(changed, " "))
			PutBack(whole)
			P.Draw()
			return "done"
		end
		P.undo:Click()
		Settle()
		if all and Picture(true) == all then Stays() end
		local left = Changed(before, Snap())
		if #left > 0 then
			Fail("Undo leaves", where, table.concat(left, " "))
			PutBack(whole)
			P.Draw()
		elseif not keysOnly and steady then
			local now = Picture()
			if not Like(now, picture) then Fail("Undo leaves the picture", where, Differs(picture, now)) end
		end
		return "done"
	end
	local walked = {}
	function Rows(where, frames, depth, most)
		local had = {}
		for _, frame in ipairs((Here())) do had[frame] = true end
		for _, frame in ipairs(frames) do
			local row = frame.row
			local at = where .. " > " .. tostring(row.l)
			-- (A row that came up under several choices: once is enough.)
			if depth == 0 or not walked[frame] then
				walked[frame] = true
				-- (Pointed at, as it is when it's clicked: a cast color's row shows its kind of cast.)
				local enter, leave = frame:GetScript("OnEnter"), frame:GetScript("OnLeave")
				if enter then pcall(enter, frame) end
				local ok, list = pcall(Choices, frame, most)
				if not ok then
					Fail("error", at, list)
				else
					if #list == 0 and row.t ~= "nav" and row.t ~= "line" then Fail("nothing to pick", at, row.t) end
					-- (A choice that looks as it does now is right where it says the same in other words: Default and The
					-- game's. Two such a control; more, or none that shows, isn't.)
					local stays = {}
					for _, choice in ipairs(list) do
						if Try(at .. " = " .. choice[1], choice[2], had, depth, most, stays, choice.shows) == "nothing" then
							Fail("changes nothing", at .. " = " .. choice[1])
						end
					end
					if #stays > 0 and #stays == #list then
						Fail("picture never follows", at, stays[1][2])
					elseif #stays > 2 then
						for _, each in ipairs(stays) do Fail("picture stays", each[1], each[2]) end
					end
					if row.t == "nav" and depth > 0 then Into(at, frame, depth, most) end
				end
				if leave then pcall(leave, frame) end
			end
		end
	end

	-- A row that opens a view of its own, there only under this choice: its rows, and back.
	function Into(where, frame, depth, most)
		local at = At()
		frame:Click()
		Settle()
		if Up() and At() ~= at then
			Rows(where, (Here()), depth, most)
			if P.Back then P.Back() Settle() end
		end
	end

	-- Every view there is, by its buttons' clicks from the first page (each a path of them).
	ns.OpenOptions(P.PAGE)
	Flush(SettingsPanel, 0.6)
	if not Up() then return Fail("the page doesn't open", which) end
	if P.note and P.note:IsShown() then return Fail("the page is off", which) end
	Home()
	-- (A page puts some settings in their place as it's first opened: from here on.)
	local start = Whole()
	local function Follow(path)
		Home()
		for _, f in ipairs(path) do
			if not f:IsVisible() then return false end
			f:Click()
			Settle()
		end
		return Up()
	end
	local list
	local function Find()
	list = { { path = {}, name = "home" } }
	local met = { [At()] = true }
	local i = 1
	while list[i] do
		local view = list[i]
		i = i + 1
		if Follow(view.path) then
			view.at = At()
			local rows, loose = Here()
			local doors = {}
			for _, f in ipairs(rows) do if f:GetObjectType() == "Button" then doors[#doors + 1] = f end end
			for _, f in ipairs(loose) do doors[#doors + 1] = f end
			for _, f in ipairs(doors) do
				if f:IsVisible() then
					local before, whole = Snap(), Whole()
					local open, popup = C.OpenList, ns.ShowPopup
					C.OpenList, ns.ShowPopup = function() end, function() end
					local ok = pcall(f.Click, f)
					C.OpenList, ns.ShowPopup = open, popup
					Settle()
					if #Changed(before, Snap()) > 0 then PutBack(whole) end
					local new = ok and Up() and At()
					if new and not met[new] then
						met[new] = true
						local path = {}
						for n, each in ipairs(view.path) do path[n] = each end
						path[#path + 1] = f
						list[#list + 1] = { path = path, name = new }
					end
					Follow(view.path)
				end
			end
		end
	end
	end
	Find()
	PutBack(start)

	-- The walk.
	local function Walk(setup, words)
	for n, view in ipairs(list) do
		local asked = not words
		for _, word in ipairs(words or {}) do asked = asked or view.name:find("t=" .. word, 1, true) end
		if asked and (only and view.name:find(only, 1, true) or not only and (n - 1) % of == nth - 1) and Follow(view.path) then
			views = views + 1
			walked = {}
			local a = Picture()
			steady = a == Picture()
			if not steady then Fail("the picture won't hold still", view.name) end
			local rows, loose = Here()
			local one = view.name:find("r=%u") or P.scope and P.scope ~= "all"
			Rows(view.name, rows, 0, one and MOST_ONE or MOST)
			local had = {}
			for _, frame in ipairs(rows) do had[frame] = true end
			for _, f in ipairs(loose) do
				if f:IsVisible() and not rawget(f, "on") then
					local popup = ns.ShowPopup
					local open = C.OpenList
					C.OpenList, ns.ShowPopup = function() end, function() end
					local what = Try(view.name .. " > [" .. Name(f) .. "]", function() f:Click() end, had, 1, MOST_ONE)
					C.OpenList, ns.ShowPopup = open, popup
					if what == "moved" or At() ~= view.at or not Up() then Follow(view.path) end
				end
			end
			-- A list's own switches (a part's, a kind's, a text's).
			local switches = {}
			Under(P.under, function(f)
				local switch = rawget(f, "switch")
				local item = rawget(f, "item") -- (a grey line's can't be clicked)
				if switch and switch ~= f and switch.IsVisible and switch:IsVisible() and switch.Click and not (item and item.dead) then
					switches[#switches + 1] = { f, switch }
				end
			end)
			for _, each in ipairs(switches) do
				if each[2]:IsVisible() and Try(view.name .. " > switch of " .. Name(each[1]), function() each[2]:Click() end, had, 1, MOST_ONE) == "moved" then
					Follow(view.path)
				end
			end
			PutBack(start)
			if setup then setup() end
		end
	end
	end
	Walk()
	for _, setup in ipairs(keysOnly and SETUPS[which] or {}) do
		local function Set()
			if setup.theme then assert(ns.ApplyStyleTheme(setup.theme), "no theme " .. setup.theme) end
			for key, value in pairs(setup) do if key ~= "theme" and key ~= "views" then db[key] = value end end
			ns.BumpSettings()
		end
		Set()
		Home()
		Find()
		Walk(Set, setup.views)
		PutBack(start)
	end
	PutBack(start)
	ns.ReportError = report

	if keysOnly then
		local own, missing, n = nil, {}, 0
		for name, page in pairs(ns.PageSettings({ { canvas = P.canvas } })) do if name == P.PAGE or name == P.canvas.pageName then own = page end end
		if not own then return Fail("no list of its settings", which) end
		for key in pairs(own.keys) do
			n = n + 1
			-- (A color's three change together: one of them is enough.)
			local stem = key:match("^(.-)[RGB]$") or key:match("^(.-)[RGB]_")
			local kind = key:match("_[%w]+$") or ""
			local mate = false
			if stem then for _, c in ipairs({ "R", "G", "B" }) do mate = mate or reached[stem .. c .. kind] or reached[stem .. c] end end
			-- (The page's own switch is its head's, driven by the sweep.)
			if not reached[key] and not mate and not ("," .. spec[3] .. ","):find("," .. key .. ",", 1, true) then missing[#missing + 1] = key end
		end
		table.sort(missing)
		for _, key in ipairs(missing) do Fail("no control changes", key) end
		print(("  %d of its %d settings reached"):format(n - #missing, n))
	end
	-- (Only a whole walk can say one's gone.)
	if of == 1 and not only then
		for n, each in ipairs(known) do
			if each.page == which and (not each.client or each.client == client) and not seenKnown[n]
				and (each[1]:find("^%^?no control") ~= nil) == keysOnly then
				fails = fails + 1
				print("FAIL known, but it doesn't come up any more: take it out of stylewalk-known.lua | " .. each[1])
			end
		end
	end
	print(("%s stylewalk %s %s %s: %d of %d views, %d choices, %d failed"):format(fails == 0 and "PASS" or "FAIL", client, which, part,
		views, #list, tried, fails))
end
local on = ",on=styleGeneral"
for key in spec[3]:gmatch("[^,]+") do on = on .. ",on=" .. key end
assert(loadfile("Tools/style-lab/menu_dump.lua"))(client, out, "only=" .. spec[2] .. on)
os.remove(out)
os.exit(fails == 0 and 0 or 1)
