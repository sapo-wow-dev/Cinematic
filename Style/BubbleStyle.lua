-- The Style hub's Chat bubbles page: how chat bubbles look (Bubbles.lua draws
-- them): the back behind
-- the words (the game's bubble, dark, a color of your own or none), its
-- opacity, edge and tail, and the words' font, size and outline. A preview
-- at the top. Where bubbles show: the game's own options.

local _, ns = ...
ns.Module("style", function() -- (the rest of this file: only with Style loaded, Modules.lua)
local L = ns.L


function ns.CreateBubbleStylePanel(kit)
	-- (Not made while an addon draws the bubbles itself: DaylightUI's,
	-- Support/DaylightUI.lua. No page, no icon, as Text on You on retail.)
	if ns.PageGone and ns.PageGone("Bubble Style") then return end
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Chat Bubble Style"])
	-- (The Chat icon's Bubble Style tab, 2026-11-16: its tabs over the title.)
	local tabs = ns.PageTabs(content, ns.ShowInTabs("chat"), ns.ShowInIndex("chat", "Bubble Style"))
	title:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 8, -14)
	local intro = kit.PageIntro(content, title,
		L["How chat bubbles look."])

	local preview -- (below: drawn again as each setting changes)
	local function Changed()
		-- (Its Bubbles tab's switch, turned off before the page was one list: on again at the first change here.)
		local db = ns.GetDB()
		if db["tabOn:Bubble Style/page:1"] == false then db["tabOn:Bubble Style/page:1"] = true end
		if ns.RefreshBubbleStyle then ns.RefreshBubbleStyle() end
		if preview then preview:Refresh() end
	end

	local switch = kit.PageSwitch(content, "bubblesStyle", L["Enable Page"],
		L["Turns this page's chat bubble look on or off."], intro, Changed)
	-- (Everything below is made the first time the page is needed, not at
	-- login: Options.lua's lazyPages, Tools/lazy-pages-plan.md. Not indented
	-- a step more, to keep the change small.)
	local function MakeBody()
	local stack = kit.Stack(switch, "check")
	local rows = ns.StyleRows(kit, content, stack, Changed, "bubblesStyle")

	preview = ns.MakeBubblePreview(content, 480)
	stack:Add(preview, "label")
	ns.StylePopout(preview, kit.Tooltip) -- (StylePages.lua)
	kit.AddControl(preview)


	local function Boxed(db) return rows.On(db) and db.bubblesBack ~= "none" end
	local function Own(db) return rows.On(db) and (db.bubblesBack == "dark" or db.bubblesBack == "custom") end

	-- The look, on the page itself (the Style pages' template, StylePages.lua's
	-- rows.Look, inline): Text (the words), Border (the edge) and Background
	-- (the bubble, its tail).
	local OUTLINES = { [0] = L["None"], L["Thin"], L["Thick"], L["Thick + shadow"] }
	stack:Header(content, L["Look"])
	rows.Look("", L["Chat bubbles"], {
		inline = true,
		tabs = { default = function(key) return ns.DEFAULTS[key] end, source = ns.PageLookSource,
			copyKind = "bubbleLook", copyName = L["Chat bubbles"] },
		font = { "bubblesFont", L["The font for bubble text."] },
		textSize = function(look)
			look.Slider("bubblesTextScale", L["Text size"], 50, 200, 5, "%d%%", 100,
				L["How big the words are, next to their usual size."])
		end,
		outline = { "bubblesOutline", L["A black outline around the letters so they stand out."], names = OUTLINES, max = 3 },
		outlineColor = false, -- (the game's text: its outline is always black)
		shadow = false, -- (Outline's Thick + shadow)
		textColor = false, -- (each kind of chat in its own: say, yell...)
		border = { "bubblesEdge", L["The outline around Dark or Custom bubbles."], label = L["Edge:"], test = Own },
		backColor = function(look)
			look.Choices(L["Behind the words:"], "bubblesBack", {
				{ "game", L["The game's"], L["The game's own bubble."] },
				{ "dark", L["Dark"], L["A flat dark bubble."] },
				{ "custom", L["Custom"], L["A flat bubble in a color of your own (below)."] },
				{ "none", L["None"], L["Just the words, with no bubble. An outline makes them easier to read."] },
			})
			look.Chips(L["Its color"], { "bubblesBackR", "bubblesBackG", "bubblesBackB" },
				L["The bubble's color, for Custom."], function(db) return rows.On(db) and db.bubblesBack == "custom" end)
			look.Check("bubblesTail", L["The tail pointing at who's talking"],
				L["Shows the little point under the bubble."], Boxed)
		end,
		backAlpha = function(look)
			look.Slider("bubblesAlpha", L["Opacity"], 20, 100, 5, "%d%%", 100, L["How see-through the bubble is."],
				Boxed)
		end,
	})

	canvas:SetScript("OnShow", kit.PageShown(function()
		kit.Refresh()
	end, content))
	end
	ns.LazyPageBody(canvas, "Bubble Style", MakeBody)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Bubble Style", L["Chat Bubble Style"])
end
end) -- (ns.Module "style")
