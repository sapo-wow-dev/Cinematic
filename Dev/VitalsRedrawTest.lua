-- /cine debug vitalsredraw: Vitals Vision redone (2026-12-24): the new edges drawn on the real screen, in CineMode, and
-- the page as the game draws it, in each state. Hands off throughout, about a minute.
-- (Offline first: Tools/offline/vitalspage.lua, vitalsredrawmatrix.lua, teleportcolors.lua, the Menu Lab.)
local ADDON_NAME, ns = ...
local Steps = ns.TestSteps
local ART = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\LowHealth\\"
local FILES = { "Seep", "SeepGlow", "Shroud", "ShroudGlow", "Halo", "HaloGlow", "Hoar", "HoarGlow", "Pelt", "PeltGlow",
	"Bolt2", "Heat" }
-- One theme for each new edge, and the ones the review named.
local THEMES = { { "prowl", "Feral: orange fur" }, { "claws", "Beast Mastery: strong red" },
	{ "thorns", "Survival: moss green" }, { "shield", "Protection warrior: smoke" }, { "ward", "Discipline: dark blue" },
	{ "frost", "Frost mage: rime" }, { "storm", "Elemental: lightning" } }
local MANA, BREATH = "tabOn:VitalsVision:mana", "tabOn:VitalsVision:breath"
local ON = { "visionsAll", "styleGeneral", "lowHealth", "lowHealthStyle", "lowHealthEdges", "lowHealthAlways",
	ns.VITALS_HEALTH_TAB or "tabOn:VitalsVision:health", "tabOn:Vitals:general", "tabOn:Vitals:cinematic",
	"tabOn:Vitals:blizzard" }
local settings = { "lowHealthTheme", "lowHealthSound", "lowHealthTestFrom", "lowHealthTestTo", "lowHealthTestTime",
	"lowHealthTestHits", "lowHealthStart", "lowHealthFull", "lowHealthFollow", MANA, BREATH }
for _, key in ipairs(ON) do settings[#settings + 1] = key end

local function On(r)
	for _, key in ipairs(ON) do r:Set(key, true) end
	r:Set("lowHealthSound", "off")
end

ns.TestKit.Define({
	name = "vitalsredraw",
	key = "vitalsRedrawTest",
	title = "Vitals Vision: new art, themes and page",
	about = "the redrawn low health edges on screen, and Vitals Vision's new page in each state",
	needs = "nothing: anywhere, out of a fight. Restart the game first (new texture files)",
	gamepad = false,
	settings = settings,
	putBack = function()
		if ns.StopLowHealthTest then ns.StopLowHealthTest() end
		if SettingsPanel and SettingsPanel:IsShown() then ns.TestKit.CloseSettings() end
		return "low health test stopped, settings closed"
	end,
	steps = {
		{ key = "files", title = "the new textures load", handsOff = true, run = function(r)
			local probe = UIParent:CreateTexture(nil, "BACKGROUND")
			probe:SetAlpha(0)
			local lost = {}
			for _, name in ipairs(FILES) do
				if probe:SetTexture(ART .. name) == false then lost[#lost + 1] = name end
			end
			probe:SetTexture(nil)
			probe:Hide()
			r:Verdict(#lost == 0, ("%d texture files load%s"):format(#FILES - #lost,
				#lost > 0 and "; missing (the game not restarted?): " .. table.concat(lost, ", ") or ""))
		end },
		{ key = "edges", title = "the new edges on screen", handsOff = true, run = function(r)
			On(r)
			for key, value in pairs({ lowHealthTestFrom = 0.22, lowHealthTestTo = 0.2, lowHealthTestTime = 6,
				lowHealthTestHits = false, lowHealthStart = 0.75, lowHealthFull = 0.15, lowHealthFollow = 0.1 }) do
				r:Set(key, value)
			end
			r.cineAllowed = true
			Steps.Cine(r, true)
			for _, theme in ipairs(THEMES) do
				r:Set("lowHealthTheme", theme[1])
				ns.TestLowHealth()
				r:Sleep(0.8)
				local from = ns.db.lowHealthFromTheme or {}
				r:Verdict(from.theme == theme[1] and from.v == ns.LOW_HEALTH_VERSION,
					("%s is on, its look put on (%s, v%s)"):format(theme[1], tostring(from.theme), tostring(from.v)))
				r:Shot(theme[2], { before = 0.3 })
			end
			ns.StopLowHealthTest()
			Steps.Cine(r, false)
			r.cineAllowed = nil
		end },
		{ key = "page", title = "the page, in each state", handsOff = true, run = function(r)
			On(r)
			r:Set("lowHealthTheme", "auto")
			r:Set(MANA, true)
			r:Set(BREATH, true)
			ns.OpenOptions("Vitals Vision")
			r:Sleep(1)
			local T, canvas = ns.VitalsVisionPageTest, ns.settingsCanvases and ns.settingsCanvases["Vitals Vision"]
			if not r:Require(T and canvas and canvas:IsVisible(), "the page is open") then return end
			local function Look(label, keys)
				r:Sleep(0.3)
				if canvas.scroll then canvas.scroll:SetVerticalScroll(0) end
				for _, key in ipairs(keys) do
					local control = T.Control(key)
					if control and control:IsVisible() then
						-- (Below the window's fold, as More's rows can be: scrolled to first, run qa653.)
						local low, floor = control:GetBottom(), canvas.scroll and canvas.scroll:GetBottom()
						if low and floor and low < floor then
							canvas.scroll:SetVerticalScroll(math.min(canvas.scroll:GetVerticalScrollRange() or 0,
								(canvas.scroll:GetVerticalScroll() or 0) + floor - low + 12))
							r:Sleep(0.2)
						end
						local hits = r:Overlaps(control, canvas)
						r:Verdict(#hits == 0, ("%s: %s overlaps %s"):format(label, key,
							#hits > 0 and table.concat(hits, ", ") or "nothing"))
					else
						r:Fail(label .. ": " .. key .. " isn't shown")
					end
				end
				local s = T.State()
				r:Log(("%s: theme %q, health %q, mana %q, breath %q, picture %s %q"):format(label, tostring(s.theme),
					tostring(s.health), tostring(s.mana), tostring(s.breath), tostring(s.mode), tostring(s.bar)))
				r:Shot("page: " .. label)
			end
			T.OpenMore(false)
			T.Open(nil)
			Look("closed", { "lowHealthEdges", MANA, BREATH })
			T.Open("theme")
			Look("Theme open", { "lowHealthTheme", "lowHealthStrength", "lowHealthReachAll", "lowHealthPulse", "lowHealthFlash",
				"lowHealthSound" })
			T.Open("health")
			Look("Health open", { "lowHealthStart", "lowHealthFull" })
			T.Open("mana")
			Look("Mana open", { "lowManaVisionStart", "lowManaVisionFull", "lowManaVisionLook", "lowManaVisionStrength" })
			T.Open("breath")
			Look("Breath open", { "lowBreathStart", "lowBreathFull", "lowBreathLook", "lowBreathStrength", "lowBreathHideBar" })
			T.Open(nil)
			T.OpenMore(true, "calm")
			Look("More open", { "lowHealthCalm", "lowManaVisionCalm", "lowBreathCalm" })
			T.OpenMore(false)
			r:Verdict(not T.State().loop, "the still picture runs no loop")
			T.Play()
			r:Sleep(5)
			local s = T.State()
			r:Verdict(s.playing and s.loop and (s.level or 0) > 0.1, ("the eye plays the fall (level %.2f, %s)"):format(s.level or -1,
				tostring(s.bar)))
			ns.TestKit.CloseSettings()
			r:Sleep(0.5)
			r:Verdict(not T.State().loop, "closed while playing: its loop stops")
		end },
	},
})
