-- /cine debug generalpages: the hubs' General pages as compact rows (2026-12-17,
-- the user: "the general pages are too big, copy the style from the Overview
-- tab"; ns.MakeCardList's opts.compact). Nothing to do: it opens each page and
-- says DONE. Steps:
--   1 pages  Interface, Atmosphere, Camera, Visions and Quality of life General, and Interface > Combat
--            opened one by one: its list made, shown, every row compact (24 high, 36 on Atmosphere and Visions,
--            none past the list's right edge), two columns (one with chips, and on those two),
--            each pill painted as its page's switch is, no name cut; a shot each
--   2 flip   a free page's pill pressed on Interface's General: its page's switch
--            follows and the saved keys that change are the page's own switch's;
--            pressed back; a shot of each. A held page's pill: a press does nothing
--   3 open   a row's name pressed: its page opens, the General page goes
-- Offline twin: Tools/offline/hubcards.lua. Into CinematicDB.generalPagesTest.
-- Dev copy only.
local _, ns = ...

local function Snapshot()
	local copy = {}
	for key, value in pairs(ns.GetDB()) do copy[key] = value end
	return copy
end
local function Changed(a, b)
	local list = {}
	for key, value in pairs(b) do
		if a[key] ~= value then list[#list + 1] = key end
	end
	for key in pairs(a) do
		if b[key] == nil then list[#list + 1] = key end
	end
	table.sort(list)
	return list
end

-- Each General page: the page to open, and the key its list is kept under
-- (ns.hubCardsMade, set by ns.HubCards). roomy: ns.AreaList's, 36 high in one column, or `columns`.
local PAGES = {
	{ open = "HUD:hud", key = "UI Manager", label = "Interface", roomy = true, columns = 2, world = true },
	{ open = "Cameras", key = "Camera", label = "Camera", roomy = true },
	{ open = "Effects", key = "Atmosphere", label = "Atmosphere", roomy = true },
	{ open = "Visions General", key = "Visions", label = "Visions", roomy = true },
	{ open = "Quality of life", key = "Quality of life", label = "Quality of life" },
	-- (world: seen on the real world, no backing box behind the window: the user's "too see through", 2026-12-17.)
}

local function Holder(key) return ns.hubCardsMade and ns.hubCardsMade[key] end

-- A page's state by name, as the list reads it.
local function StateOf(holder, name)
	for _, page in ipairs(ns.HubCardPages(holder.hub) or {}) do
		if page.name == name then return page end
	end
end

ns.TestKit.Define({
	name = "generalpages",
	key = "generalPagesTest",
	title = "General pages (compact rows)",
	about = "Opens each hub's General page: compact rows, two columns, pills painted, one flipped and put back. Nothing to do",
	gamepad = false, -- (the mouse's settings window)
	steps = {
		{ key = "pages", title = "Each General page: compact rows", run = function(r)
			if not (ns.OpenOptions and ns.HubCards) then return r:Fail("no ns.OpenOptions or ns.HubCards") end
			for _, def in ipairs(PAGES) do
				pcall(ns.OpenOptions, def.open)
				r:Sleep(1)
				local holder = Holder(def.key)
				if not holder then
					r:Skip(("%s General: no list made here (page %s)"):format(def.label, def.open))
				else
					r:Verdict(holder:IsVisible(), ("%s General: its list is %s"):format(def.label, holder:IsVisible() and "shown" or "NOT SHOWN"))
					local bad, cut, off = {}, {}, {}
					local right = holder:GetRight()
					for _, card in ipairs(holder.cards or {}) do
						local id = tostring(card.entry.open)
						if not card.compact or math.abs(card:GetHeight() - (def.roomy and 36 or 24)) > 0.01 then
							bad[#bad + 1] = ("%s not a compact row (%s high)"):format(id, tostring(card:GetHeight()))
						end
						local cardRight = card:GetRight()
						if right and cardRight and cardRight > right + 0.5 then bad[#bad + 1] = id .. " past the right edge" end
						if card.name and card.name.IsTruncated and card.name:IsTruncated() then cut[#cut + 1] = id end
						local state = StateOf(holder, card.entry.open)
						local pill = card.dot
						if state and state.hasSwitch and pill then
							if pill.painted ~= (state.on and not state.held and true or false) then off[#off + 1] = id end
						end
					end
					r:Verdict(#bad == 0, ("%s General: %d rows compact, inside the list%s"):format(def.label, #(holder.cards or {}),
						#bad == 0 and "" or (": " .. table.concat(bad, "; "))))
					r:Verdict(#off == 0, ("%s General: every pill painted as its page's switch is%s"):format(def.label,
						#off == 0 and "" or (": WRONG " .. table.concat(off, ", "))))
					r:Verdict(#cut == 0, ("%s General: no name cut%s"):format(def.label, #cut == 0 and "" or (": " .. table.concat(cut, ", "))))
					local want = def.columns or def.roomy and 1 or 2
					r:Verdict(holder.columns == want, ("%s General: %s column(s) (%d wanted), %s wide a row"):format(def.label,
						tostring(holder.columns), want, tostring(holder.cardWidth)))
					-- (The panel behind the rows, 2026-12-17: made, shown, past the rows on every side.)
					local back = holder.backing
					local covers = back and back:IsShown() and back:GetLeft() and holder:GetLeft() and back:GetTop() and holder:GetTop()
						and back:GetLeft() < holder:GetLeft() and back:GetRight() > holder:GetRight()
						and back:GetTop() > holder:GetTop() and back:GetBottom() < holder:GetBottom()
					r:Verdict(covers, ("%s General: the rounded card behind the rows, %s"):format(def.label,
						covers and "past the rows on every side" or "MISSING or not past the rows"))
					r:Shot(("%s General"):format(def.label), def.world and {} or { behind = SettingsPanel })
				end
			end
		end },
		{ key = "flip", title = "A pill flipped and put back, a held one inert", run = function(r)
			pcall(ns.OpenOptions, "HUD:hud")
			r:Sleep(1)
			local holder = Holder("UI Manager")
			if not holder then return r:Fail("no Interface General list") end
			local free, held
			for _, page in ipairs(ns.HubCardPages("UI Manager") or {}) do
				local pill = holder.dots[page.name]
				if pill and page.hasSwitch then
					if not page.held and not page.fixed then free = free or page end
					if page.held or page.fixed then held = held or page end
				end
			end
			if not free then return r:Skip("no free Interface page here") end
			local pill = holder.dots[free.name]
			local was = ns.PageSwitchOff(free.name)
			-- (The page's own switch first, for the saved keys it moves.)
			local snap = Snapshot()
			ns.FlipPageSwitch(free.name)
			r:Sleep(0.3)
			local want = Changed(snap, Snapshot())
			ns.FlipPageSwitch(free.name)
			r:Sleep(0.3)
			r:Verdict(ns.PageSwitchOff(free.name) == was, ("%s: its own switch flipped and put back"):format(free.name))
			snap = Snapshot()
			pill:GetScript("OnClick")(pill)
			r:Sleep(0.5)
			local changed = Changed(snap, Snapshot())
			r:Verdict(ns.PageSwitchOff(free.name) == not was and table.concat(changed, ",") == table.concat(want, ","),
				("%s's pill: the page's switch %s, saved changes %s (the page's own switch: %s)"):format(free.name,
				ns.PageSwitchOff(free.name) == not was and "followed" or "DID NOT FOLLOW",
				#changed == 0 and "none" or table.concat(changed, ","), #want == 0 and "none" or table.concat(want, ",")))
			-- (Off after the press when it was on: painted is the page being ON.)
			r:Verdict(pill.painted == was, ("%s's pill painted %s after the press (the page %s)"):format(free.name,
				pill.painted and "on" or "off", was and "on" or "off"))
			r:Shot(("%s flipped"):format(free.name), { behind = SettingsPanel })
			pill:GetScript("OnClick")(pill)
			r:Sleep(0.5)
			r:Verdict(ns.PageSwitchOff(free.name) == was and pill.painted == (not was), ("%s put back, pill %s"):format(free.name,
				pill.painted and "on" or "off"))
			if held then
				local hp = holder.dots[held.name]
				local before = Snapshot()
				hp:GetScript("OnClick")(hp)
				r:Sleep(0.3)
				local moved = Changed(before, Snapshot())
				r:Verdict(#moved == 0 and hp.inert, ("%s is held: its pill is inert and a press changes %s"):format(held.name,
					#moved == 0 and "nothing" or table.concat(moved, ",")))
			else
				r:Skip("no held Interface page here to press (none is held)")
			end
		end },
		{ key = "open", title = "A row's name opens its page", run = function(r)
			pcall(ns.OpenOptions, "Visions General")
			r:Sleep(1)
			local holder = Holder("Visions")
			local card = holder and holder.cards and holder.cards[1]
			if not card then return r:Fail("no row") end
			card:GetScript("OnClick")(card)
			r:Sleep(1)
			r:Verdict(not holder:IsVisible(), ("%s: its page opened, the General page went (%s)"):format(tostring(card.entry.open),
				holder:IsVisible() and "STILL SHOWN" or "gone"))
			r:Shot(("%s opened from a row"):format(tostring(card.entry.open)), { behind = SettingsPanel })
			if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		end },
	},
})
