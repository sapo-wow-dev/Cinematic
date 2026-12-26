-- Duel Vision's page: a picture of two duels near you, then one card of three rows (UI/CardKit.lua). The picture's
-- plates are drawn beside the real ones' code and by its rules (Effects.lua's ns.MakeDuelPlates), so a setting's
-- change shows in it at once. It stands still at the moment that has every part; its eye plays the duels through.
-- Cost: nothing outside the open page. The picture is drawn once a change, and every frame only while its eye plays.
local _, ns = ...
ns.Module("visions", function()
if not ns.CardPage then return end
local L = ns.L
local HEIGHT = 190

local function DB() return ns.GetDB() end
local function PlatesOff() return not DB().handlePlates end

function ns.CreateDuelVisionPanel(kit)
	local canvas, content = kit.CreateScrollPage()
	local title = kit.Label(content, "GameFontNormalLarge", L["Duel Vision"])
	title:SetPoint("TOPLEFT", 16, -16)
	local intro = kit.PageIntro(content, title,
		L["In CineMode, shows the nameplates of players dueling near you so you can watch."])
	kit.PageSwitch(content, "duelPlates", L["Enable Page"], L["Turns Duel Vision on or off."], intro)

	ns.LazyPageBody(canvas, "Duel Vision", function()
	local P = ns.CardPage(kit, canvas, content, { key = "duelPlates", changed = function()
		if ns.plates and ns.plates.RefreshSoon then ns.plates.RefreshSoon() end
	end })

	local plates
	-- (The ruins are Forever's own painting: retail shows the keep, the one most like it.)
	P.Picture({ height = HEIGHT, scene = ns.isRetail and "shadowfang" or "lordaeron", key = "duel_picture", name = L["Duel Vision"],
		tip = L["Plays two duels near you."], seconds = function() return plates.Seconds() end,
		draw = function(_, t)
			-- (Off: the place alone. With the Nameplates page off, as on a new install, still what it would show.)
			local on = P.On()
			plates:SetShown(on)
			if on then plates.Draw(t) end
		end,
		made = function(picture)
			-- (A little darker, for the plates to stand out.)
			local shade = picture.fx:CreateTexture(nil, "BACKGROUND", nil, -7)
			shade:SetAllPoints()
			shade:SetColorTexture(0, 0, 0, 0.42)
			-- (On the picture, not its fx: well inside the rounded corners, so none of it needs cutting to them.)
			plates = ns.MakeDuelPlates(picture)
			plates:SetFrameLevel(picture.fx:GetFrameLevel() + 2)
		end })

	local card = P.Card()
	card:Line(L["Nameplates page"], { when = PlatesOff, switch = { key = "handlePlates",
		tip = L["Duel Vision needs Cinematic's Nameplates page on."] } })
	card:Line(L["Crowd control"], { switch = { key = "duelCC",
		tip = L["Shows an icon beside a duelist's nameplate while they're crowd controlled."] } })
	-- (Two settings in one: off leaves whether names show as it was.)
	local instants = card:Line(L["Instant spells"], { picks = { key = "duelInstants",
		get = function() return not DB().duelInstants and "off" or DB().duelInstantNames and "names" or "icons" end,
		set = function(value)
			local db = DB()
			db.duelInstants = value ~= "off"
			if value ~= "off" then db.duelInstantNames = value == "names" end
		end,
		tip = L["Shows a duelist's instant spells as icons beside their nameplate."],
		choices = { { "off", L["Off"] }, { "icons", L["Icons"] },
			{ "names", L["Icons and names"], L["The newest instant spell's name shows above its icon."] } } } })
	card:Line(L["Hide other duels while you duel"], { switch = { key = "duelHideOthers",
		tip = L["Hides other players' duels while you're in one."] } })
	-- (The names' own, for search, /cine find and Reset page: it has no control to itself.)
	kit.RecordKey(content, "duelInstantNames")
	local finder = CreateFrame("Frame", nil, instants)
	finder:SetSize(1, 1)
	finder:SetPoint("LEFT")
	finder.settingKey, finder.searchLabel = "duelInstantNames", L["Spell names"]
	finder.searchTip = L["The newest instant spell's name shows above its icon."]
	finder.searchEdges = instants.edges

	P.plates = plates -- (the tests')
	P.Done("Duel Vision")
	end)
	canvas:Hide()
	kit.RegisterSubpage(canvas, "Duel Vision")
end
end) -- (ns.Module "visions")
