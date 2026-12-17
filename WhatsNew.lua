-- Help & Community's Updates and Community pages: New features (Changelog.lua,
-- picked by hand, newest first), All changes (every commit, from
-- ChangelogCommits.lua), Socials and Thanks. Options.lua calls
-- ns.CreateWhatsNewPanels with the page helpers it shares once the language
-- is known.

local _, ns = ...
local L = ns.L

-- "2026-10-16" -> "October 16, 2026" in English, "16 October 2026" in the other
-- languages (the game's month names where it has them).
local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December" }
local function FormatDate(date)
	local year, month, day = date:match("^(%d+)-(%d+)-(%d+)$")
	if not year then return date end
	month = tonumber(month)
	local name = (CALENDAR_FULLDATE_MONTH_NAMES and CALENDAR_FULLDATE_MONTH_NAMES[month]) or L[MONTHS[month]]
	if (ns.locale or "enUS"):find("^en") then return ("%s %d, %s"):format(name, tonumber(day), year) end
	return ("%d %s %s"):format(tonumber(day), name, year)
end

-- Icons for pages that aren't in a hub (those come from ns.PageIcon).
local PAGE_ICONS = {
	["CineMode"] = "Interface\\Icons\\INV_Misc_Spyglass_02",
	["Profiles"] = "Interface\\Icons\\INV_Misc_Note_02",
	-- (the Atmosphere hub's General tab's)
	["Visual Effects"] = "Interface\\Icons\\Spell_Holy_Restoration",
	["Audio"] = "Interface\\Icons\\INV_Misc_Drum_01",
	["Keybinds"] = "Interface\\Icons\\INV_Misc_Key_03",
	["UI Manager"] = "Interface\\Icons\\INV_Misc_Head_Human_01",
}

-- A page's title and subtitle; returns the subtitle, to stack the rest under.
local function Heading(kit, content, title, subtitle)
	local titleLabel = kit.Label(content, "GameFontNormalLarge", title)
	titleLabel:SetPoint("TOPLEFT", 16, -16)
	local sub = kit.Label(content, "GameFontHighlightSmall", subtitle)
	sub:SetPoint("TOPLEFT", titleLabel, "BOTTOMLEFT", 0, -8)
	sub:SetPoint("RIGHT", content, "RIGHT", -16, 0)
	sub:SetJustifyV("TOP")
	return sub
end

-- New features: by day, newest first; each with its page's icon and Show me.
local function CreateFeaturesPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local last = Heading(kit, content, L["New Features"],
		L["What's new in Cinematic, newest first. Show me opens the page a feature is on. Every change, " ..
		"including fixes, is on the All Changes page."])

	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-11-22: 1.0 MB and 43 ms of the login build,
	-- Tools/lazy-pages-plan.md. Not indented a step more, to keep the change small.)
	ns.LazyPageBody(canvas, "New features", function()
	local entries = {}
	for i, entry in ipairs(ns.CHANGELOG_FEATURES or {}) do
		if not entry.client or (entry.client == "retail") == (ns.isRetail and true or false) then
			entries[#entries + 1] = { entry = entry, order = i }
		end
	end
	-- (the same day's in the file's order)
	table.sort(entries, function(a, b)
		if a.entry.date ~= b.entry.date then return a.entry.date > b.entry.date end
		return a.order < b.order
	end)

	local ICON = 32
	local rows = {}
	local shownDate
	for _, item in ipairs(entries) do
		local entry = item.entry
		if entry.date ~= shownDate then
			shownDate = entry.date
			local day = kit.Label(content, "GameFontNormal", FormatDate(entry.date))
			day:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -18)
			last = day
		end
		-- Each feature in a row of its own, as tall as its icon or its text.
		local row = CreateFrame("Frame", nil, content)
		row:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
		row:SetPoint("RIGHT", content, "RIGHT", -16, 0)
		row:SetHeight(ICON)

		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(ICON, ICON)
		icon:SetPoint("TOPLEFT")
		icon:SetTexture((entry.page and (ns.PageIcon(entry.page) or PAGE_ICONS[entry.page]))
			or "Interface\\Icons\\INV_Misc_Gift_01")
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

		local show
		if entry.page then
			show = ns.PanelButton(row)
			show:SetSize(80, 20)
			show:SetPoint("TOPRIGHT")
			show:SetText(L["Show me"])
			show.searchSkip = true
			show:SetScript("OnClick", function() ns.OpenOptions(entry.page) end)
		end

		local title = kit.Label(row, "GameFontHighlight", L[entry.title])
		title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
		title:SetPoint("RIGHT", row, "RIGHT", -96, 0)

		local text = kit.Label(row, "GameFontHighlightSmall", L[entry.text])
		text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
		text:SetPoint("RIGHT", title, "RIGHT")
		text:SetJustifyV("TOP")
		text:SetTextColor(0.8, 0.8, 0.8)

		row.title, row.text = title, text
		rows[#rows + 1] = row
		last = row
	end

	if #entries == 0 then
		local none = kit.Label(content, "GameFontDisable", L["Nothing yet."])
		none:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -18)
	end

	-- Rows grow to fit their text once it's wrapped to the page's width.
	local function Fit()
		for _, row in ipairs(rows) do
			local height = 1 + row.title:GetStringHeight() + 4 + row.text:GetStringHeight()
			row:SetHeight(math.max(ICON, height))
		end
	end
	content:HookScript("OnSizeChanged", Fit)
	canvas:SetScript("OnShow", kit.PageShown(Fit, content))
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "New features", L["New Features"])
end

-- All changes: every commit message as written, by release, newest first.
local function CreateCommitsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local intro = Heading(kit, content, L["All Changes"],
		L["Every change made to Cinematic, newest first, as written when it was made (in English)."])

	-- (built the first time it's shown: a few hundred lines)
	local built
	local function Build()
		if built then return end
		built = true
		local commits = ns.CHANGELOG_COMMITS
		if not commits or #commits == 0 then
			local none = kit.Label(content, "GameFontDisable",
				L["The list comes with each release. (For the dev copy, run Tools/commits.sh and /reload.)"])
			none:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -18)
			return
		end
		-- Each line under the last one's text, back out at its dash (indent: how
		-- far in from the column edge that text starts).
		local last, indent, version = intro, 0, nil
		for _, commit in ipairs(commits) do
			if commit[1] ~= version then
				version = commit[1]
				local header = kit.Label(content, "GameFontNormal", (version == "next" and L["Coming next"]
					or ("v" .. version)) .. "  |cff808080" .. FormatDate(commit[2]) .. "|r")
				header:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -indent, -16)
				last, indent = header, 0
			end
			local dash = kit.Label(content, "GameFontHighlightSmall", "-")
			dash:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4 - indent, -6)
			-- (as written: a | in a message isn't a colour code)
			local line = kit.Label(content, "GameFontHighlightSmall", (commit[3]:gsub("|", "||")))
			line:SetPoint("TOPLEFT", dash, "TOPRIGHT", 6, 0)
			line:SetPoint("RIGHT", content, "RIGHT", -16, 0)
			line:SetJustifyV("TOP")
			line:SetTextColor(0.8, 0.8, 0.8)
			last, indent = line, 4 + dash:GetStringWidth() + 6
		end
	end

	canvas:SetScript("OnShow", kit.PageShown(Build, content))
	canvas:Hide()
	kit.RegisterSubpage(canvas, "All changes", L["All Changes"])
end

-- Socials: where to find Cinematic outside the game. Addons can't open a
-- browser or reach the clipboard, so each link sits selected in a box, ready
-- for Ctrl+C.
local SOCIALS = {
	{ name = "Discord", url = "https://sapo-wow-dev.github.io/Cinematic/discord.html", icon = "Interface\\Icons\\INV_Letter_15",
		text = "Ideas, feedback and bug reports, and where new versions are announced." },
	{ name = "YouTube", url = "https://www.youtube.com/@Sapo-ac", icon = "Interface\\Icons\\INV_Misc_Spyglass_03",
		text = "Videos of Cinematic's cameras and features." },
	{ name = "CurseForge", url = "https://www.curseforge.com/wow/addons/cinematic", icon = "Interface\\Icons\\INV_Box_01",
		text = "Download and update Cinematic." },
	{ name = "GitHub", url = "https://github.com/sapo-wow-dev/Cinematic", icon = "Interface\\Icons\\Trade_Engineering",
		text = "Cinematic's code, and a form to report bugs." },
}

-- A link in a box to copy, on row. Read-only: any typing puts the link back;
-- a click selects all of it. The caller places it.
local function CopyBox(row, url)
	local box = ns.SkinEditBox(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
	box:SetHeight(20)
	box:SetAutoFocus(false)
	box:SetText(url)
	box:SetCursorPosition(0)
	box:SetScript("OnTextChanged", function(self, user)
		if user then
			self:SetText(url)
			self:HighlightText()
		end
	end)
	box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
	box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	return box
end

-- Rows of links under last, each its icon, name, a line about it and the
-- link in a box to copy (Socials, Help); gives the last row.
local function LinkRows(kit, content, last, links)
	local ICON = 32
	for i, social in ipairs(links) do
		local row = CreateFrame("Frame", nil, content)
		row:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -18 or -14)
		row:SetPoint("RIGHT", content, "RIGHT", -16, 0)
		row:SetHeight(ICON + 26)

		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(ICON, ICON)
		icon:SetPoint("TOPLEFT")
		icon:SetTexture(social.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

		local title = kit.Label(row, "GameFontHighlight", social.name)
		title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -1)
		local text = kit.Label(row, "GameFontHighlightSmall", L[social.text])
		text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
		text:SetPoint("RIGHT", row, "RIGHT")
		text:SetTextColor(0.8, 0.8, 0.8)

		-- Out to the row's edge: the bug form's link doesn't fit a short box.
		local box = CopyBox(row, social.url)
		box:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", ICON + 16, -6)
		box:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		last = row
	end
	return last
end

-- The Links page: a flat 24-high row a link, as the General pages' rows (icon
-- 18, name, the link in a box to copy); the line about it is the row's tooltip.
-- Made once with the page body: 4 rows, nothing per frame.
local function CompactLinkRows(kit, content, last, links)
	local function Tip(frame, link)
		frame:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(link.name)
			GameTooltip:AddLine(L[link.text], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
	end
	for i, link in ipairs(links) do
		local row = CreateFrame("Frame", nil, content)
		row:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -18 or -6)
		row:SetPoint("RIGHT", content, "RIGHT", -16, 0)
		row:SetHeight(24)
		row:EnableMouse(true)
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(18, 18)
		icon:SetPoint("LEFT")
		icon:SetTexture(link.icon)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local title = kit.Label(row, "GameFontNormal", link.name)
		title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
		local box = CopyBox(row, link.url)
		box:SetPoint("LEFT", row, "LEFT", 160, 0)
		box:SetPoint("RIGHT", row, "RIGHT", -4, 0)
		Tip(row, link)
		Tip(box, link)
		last = row
	end
	return last
end

local function CreateSocialsPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local last = Heading(kit, content, L["Socials"],
		L["Where to find Cinematic outside the game. Click a link and press Ctrl+C to copy it, " ..
		"then paste it into your browser."])
	-- (The links made the first time the page is needed, not at login:
	-- lazyPages, 2026-12-03.)
	ns.LazyPageBody(canvas, "Socials", function() LinkRows(kit, content, last, SOCIALS) end)

	canvas:Hide()
	kit.RegisterSubpage(canvas, "Socials")
end

-- Thanks: the people who helped make Cinematic, in the order they joined the
-- list. Names as they gave them (not translated).
local THANKS = {
	"Discipline",
	"kronosbest",
	"clepp",
	"Shweepy",
	"veryclearlydefined",
	"kosmostic92362",
	"Maggew",
	"HCC816",
	"Gidgiddoni2000",
	"andygoyap",
	"sprdrgrllibby",
	"zu_sushi",
	"ret_rod",
	"Samu09",
	"Knaledge",
	"charmanderu",
	"phloxtheflowery",
	"Andrey_IMN",
	"jumbo5270",
	"ratakl0s",
	"Baaja",
	"malfrus7",
	"primm___slim",
	"pkecerski",
	"BCPLOL",
	"_wild_magikarp_",
	"Whiskersinge",
	"Tiradox",
	"Vendrale",
	"trusting_hamilton962546",
	"Viper Du'Vark",
	"SparrOw",
	"Symmathus",
	"Satur9",
	"Engine",
	"Gatsu",
	"PattyDaMoose",
	"rusty",
	"tom",
	"d4yz01",
	"HabloPablo",
	"Sideclick",
	"Sophos",
	"elf",
	"Kwenji",
	"FLoricua",
	"Chunkierseal",
	"Atra_ignis",
}

local function CreateThanksPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local last = Heading(kit, content, L["Thanks"],
		L["Cinematic is better for the players who tested it, reported bugs and sent ideas. Thank you!"])
	-- (The names made the first time the page is needed, not at login:
	-- lazyPages, 2026-12-03.)
	ns.LazyPageBody(canvas, "Thanks", function()
		-- (Sapo's sign-off: as written, not translated.)
		local signOff = kit.Label(content, "GameFontHighlightSmall", "\"Keep yer feet on the ground!\" -Sapo")
		signOff:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -6)
		signOff:SetTextColor(0.6, 0.6, 0.6)
		last = signOff
		for i, name in ipairs(THANKS) do
			local line = kit.Label(content, "GameFontHighlight", name)
			line:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -18 or -8)
			last = line
		end
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Thanks")
end

-- Help: where to read up and where to report a problem.
local HELP_LINKS = {
	{ name = "Guidebook", url = "https://sapo-wow-dev.github.io/Cinematic/", icon = "Interface\\Icons\\INV_Misc_Book_09",
		text = "How every page, camera and Vision works." },
	{ name = "Troubleshooting", url = "https://sapo-wow-dev.github.io/Cinematic/help/troubleshooting.html",
		icon = "Interface\\Icons\\INV_Misc_Wrench_01",
		text = "Fixes for common problems: start here if something looks wrong." },
	{ name = "Report a bug", url = "https://github.com/sapo-wow-dev/Cinematic/issues/new?template=bug_report.yml",
		icon = "Interface\\Icons\\Trade_Engineering",
		text = "A form on GitHub (it takes a free account). Paste your log into it (type /cine log)." },
	{ name = "Discord", url = "https://sapo-wow-dev.github.io/Cinematic/discord.html", icon = "Interface\\Icons\\INV_Letter_15",
		text = "No GitHub account? Post in #bug-reports, with your log as a .txt file." },
}

local function CreateHelpPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local last = Heading(kit, content, L["Help"],
		L["Stuck, or something looks wrong? Try the tools, or open Links to read up in the guide or report it to us."])
	-- (Everything below is made the first time the page is needed, not at
	-- login: lazyPages, 2026-12-03. Not indented a step more, to keep the
	-- change small.)
	ns.LazyPageBody(canvas, "Help", function()
	-- The hub's other pages as rows (2026-12-06: ns.HubCards; compact since 2026-12-17, as the General pages).
	local cards = ns.HubCards(content, "Help", "Help", 600, { compact = true })
	if cards then
		cards:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -16)
		last = cards
	end
	-- (The links went to their own page, Links, and the "Another addon's
	-- frames?" section went, 2026-12-17, the user. The "Sending your log" and
	-- "Is Cinematic slowing your game?" sections went 2026-12-11: /cine log and
	-- the Profiler page stay. The addon pages: Interface > Addons.)

	canvas:SetScript("OnShow", kit.PageShown(function()
		if cards then cards.Refresh() end
	end, content))
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Help")
end

-- Links: the guide and where to report a problem (off the Help page, 2026-12-17).
local function CreateLinksPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local last = Heading(kit, content, L["Links"],
		L["Read up in the guide, or report a problem to us. Click a box and press Ctrl+C to copy the link, " ..
		"then paste it into your browser (addons can't open one). Hover a row to see what it is."])
	ns.LazyPageBody(canvas, "Help Links", function()
		-- (The names as shown: translated here, as SOCIALS' are kept as they are.)
		local links = {}
		for i, link in ipairs(HELP_LINKS) do
			links[i] = { name = L[link.name], url = link.url, icon = link.icon, text = link.text }
		end
		CompactLinkRows(kit, content, last, links)
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Help Links", L["Links"])
end

ns.CreateWhatsNewPanels = function(kit)
	CreateFeaturesPanel(kit)
	CreateCommitsPanel(kit)
	CreateSocialsPanel(kit)
	CreateThanksPanel(kit)
	CreateHelpPanel(kit)
	CreateLinksPanel(kit)
end

-- After an update with new features, a line in chat at login with a [What's
-- new] link to the page (a release of fixes only says nothing). Told by the
-- newest feature's date (db.lastFeatureDate), so the dev copy gets it too.
-- Not on a fresh install: the welcome window is enough then. Off with
-- db.updateNotice, or with its Updates tab or the Chat page switched off.
local LINK = "garrmission:cinematic:whatsnew" -- (a type every client passes to SetItemRef quietly)

-- How many of this client's features are newer than date (nil: all), and the newest date.
local function FeaturesSince(date)
	local count, newest = 0, nil
	for _, entry in ipairs(ns.CHANGELOG_FEATURES or {}) do
		if not entry.client or (entry.client == "retail") == (ns.isRetail and true or false) then
			if not date or entry.date > date then count = count + 1 end
			if not newest or entry.date > newest then newest = entry.date end
		end
	end
	return count, newest
end

-- count: new features since the last login (nil: unknown, not said).
function ns.ShowUpdateNotice(count)
	local version = ns.Version()
	if version:match("^%d") then version = "v" .. version end
	local link = "|cff71d5ff|H" .. LINK .. "|h[" .. L["What's new"] .. "]|h|r"
	if count == 1 then
		ns.Print(L["updated to %s: a new feature, see %s."]:format(version, link))
	elseif count and count > 1 then
		ns.Print(L["updated to %s: %d new features, see %s."]:format(version, count, link))
	else
		ns.Print(L["updated to %s: see %s for the changes."]:format(version, link))
	end
	if ns.PeekChat then ns.PeekChat(DEFAULT_CHAT_FRAME, 20) end -- (up through CineMode, to be seen)
end

hooksecurefunc("SetItemRef", function(link)
	if link == LINK then ns.OpenOptions("New features") end
end)

local notice = CreateFrame("Frame")
notice:RegisterEvent("PLAYER_ENTERING_WORLD")
notice:SetScript("OnEvent", function(self, _, isLogin, isReload)
	if not (isLogin or isReload) or not ns.db then return end
	self:UnregisterAllEvents()
	local db = ns.db
	local newest = select(2, FeaturesSince(nil))
	-- (Through the switch tree: the Updates tab and the Chat page above it,
	-- not only its own box. Out of CineMode, so no Allow asked.)
	if ns.PageSetting("updateNotice") and not ns.newInstall and newest and newest > (db.lastFeatureDate or "") then
		-- (no count the first time: every feature would be new)
		local count = db.lastFeatureDate and FeaturesSince(db.lastFeatureDate) or nil
		C_Timer.After(3, function() ns.ShowUpdateNotice(count) end) -- (after the login chat)
	end
	db.lastFeatureDate = newest
end)
