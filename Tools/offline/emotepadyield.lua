-- The emote card gives the pad's buttons back (Visions/EmoteVision.lua nameLink.pad, 2026-12-19: its
-- bindings took LB + RB + Y and the buff view's A, run qa0e7):
--   python -I Tools/offline/run.py Tools/offline/emotepadyield.lua [forever|retail] < /dev/null
-- A real Test card with the gamepad on. A shoulder or trigger held, or a game view focused: no binding
-- of ours, grabbed or not, and the grab button can't take them. Let go: the grab button again. Another
-- button held changes nothing. A card arriving in a view takes nothing. The card gone: nothing bound.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, held, focused, binds = 100, {}, nil, {}
local NAMES = { "PADDUP", "PAD1", "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	IsPlayerMoving = function() return false end
	GetBindingAction = function(key) return binds[key] or "" end
	SetOverrideBindingClick = function(_, _, key, name) binds[key] = name end
	SetOverrideBinding = function(_, _, key) binds[key] = nil end
	ClearOverrideBindings = function() binds = {} end
	C_GamePad = {
		ButtonIndexToBinding = function(i) return NAMES[i + 1] end,
		GetDeviceMappedState = function()
			local buttons = {}
			for i, name in ipairs(NAMES) do buttons[i] = held[name] or false end
			return { buttons = buttons, sticks = {} }
		end,
	}
	local get = GetCVarBool
	GetCVarBool = function(name)
		if name == "GamePadEnable" then return true end
		return get and get(name)
	end
end)
-- luacheck: pop
_G.InputUtil = { IsGamepadUIEnabled = function() return true end }
_G.SmartNavigation = { GetActiveFrame = function() return focused end }
local db = ns.db
db.enabled, db.visions, db.emoteVision, db.emoteVisionHold = true, true, true, 600
ns.PageOn = function() return true end
ns.IsGamePadOn = function() return true end
ns.BumpSettings()

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local card
local function Frame()
	now = now + 0.1
	card:GetScript("OnUpdate")(card, 0.1)
end
local function Ours()
	local n = 0
	for _ in pairs(binds) do n = n + 1 end
	return n
end
local function Press(name)
	local button = _G[name]
	button:GetScript("OnClick")(button, "LeftButton", true)
end

ns.TestEmoteVision()
card = ns.EmoteVisionCard()
Check(Ours() == 1 and binds.PADRSTICK ~= nil, "card up: the grab button only")
local view = CreateFrame("Frame", nil, UIParent)
for _, grabbed in ipairs({ false, true }) do
	for _, what in ipairs({ "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER", "view" }) do
		if grabbed then
			Press("CinematicEmotePadGrab")
			Check(binds.PAD1 ~= nil, "grabbed before " .. what)
		end
		held, focused = { [what] = true }, what == "view" and view or nil
		if what == "view" and client ~= "forever" then
			focused = nil
		else
			Frame()
			Check(Ours() == 0, what .. (grabbed and ", grabbed" or "") .. ": every button the game's")
			Press("CinematicEmotePadGrab")
			Check(Ours() == 0, what .. ": the grab can't take them meanwhile")
		end
		held, focused = {}, nil
		Frame()
		if not (what == "view" and client ~= "forever") then
			Check(Ours() == 1 and binds.PADRSTICK ~= nil, what .. " let go: the grab button again")
		end
	end
end
held = { PADDUP = true }
Frame()
Check(binds.PADRSTICK ~= nil, "another button held: the grab button kept")
held = {}
ns.HideEmoteCard()
card:GetScript("OnHide")(card)
Check(Ours() == 0, "card gone: nothing bound")
held = { PADLSHOULDER = true }
now = now + 0.1
ns.TestEmoteVision()
Check(Ours() == 0, "a card arriving with a shoulder held takes nothing")
held = {}
Frame()
Check(binds.PADRSTICK ~= nil, "let go: its grab button")

-- The badges: a pad the game can't name (its Generic icons are numbers) shows letters; one it can
-- name keeps the game's own.
local function Markup(name) return "|A:Gamepad_" .. name .. "_64:24:24|a" end
for i, letter in ipairs({ "A", "B", "X", "Y" }) do _G["KEY_PAD" .. i .. "_LTR"] = Markup("Ltr_" .. letter) end
local function Badges(set)
	ns.PadButtonText = function(key) return set[key] and Markup(set[key]) or "" end
	ns.HideEmoteCard()
	card:GetScript("OnHide")(card)
	now = now + 0.1
	ns.EmoteFitShow({ kind = "Emote", name = "Someone", class = "PALADIN", icon = "x", line = "thanks you.",
		emotes = { "YW", "BOW", "SMILE" }, test = true })
	local found = {}
	for _, group in ipairs({ card.buttons, card.words }) do
		for _, button in ipairs(group) do
			local text = button:IsShown() and (button.text or button:GetFontString())
			local name = text and (text:GetText() or ""):match("Gamepad_(%a+_%w+)_")
			if name then found[#found + 1] = name end
		end
	end
	return table.concat(found, " ")
end
local got = Badges({ PAD1 = "Gen_1", PAD3 = "Gen_3", PAD4 = "Gen_4" })
Check(got == "Ltr_A Ltr_X Ltr_Y", "unnamed pad: letters on the card, got " .. got)
got = Badges({ PAD1 = "Shp_Cross", PAD3 = "Shp_Square", PAD4 = "Shp_Triangle" })
Check(got == "Shp_Cross Shp_Square Shp_Triangle", "named pad: the game's own, got " .. got)

print(failed == 0 and "PASS emotepadyield" or ("FAIL emotepadyield: " .. failed))
os.exit(failed == 0 and 0 or 1)
