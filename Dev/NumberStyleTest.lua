-- /cine debug numbers: which shortened number styles the game can give our
-- combat text (2026-11-19, the user's ask: 22,245 shown as 22.2K, 22K, 22,
-- or scaled down by 10, 100 or 1,000). Hit amounts are secret in fights: we
-- can't divide them, only hand them to the game's AbbreviateNumbers, which
-- takes secret ones. Whether it takes rules of our own (a divisor, no
-- letter) is what this finds out, on each client.
--
-- A kit test (Dev/TestKit.lua). Steps:
--   1 plain   every style on plain numbers (22245, 887, 46), each way of
--             passing the rules, with its verdict against what it should
--             give (a FAIL may only be rounding: read the result)
--   2 secret  waits, no time limit, for a hit with a secret amount on any
--             mob near you (a plate or your target): every style on it,
--             drawn in a panel mid-screen, a screenshot. Secret results
--             can't be read back, so the screenshot is the answer.
-- Into CinematicDB.numbersTestLog. Dev copy only.
local _, ns = ...

-- The rules: the game's own data shape (FormattingUtil's
-- NUMBER_ABBREVIATION_DATA: breakpoint, abbreviation, significandDivisor,
-- fractionDivisor, abbreviationIsGlobal).
local function Rule(breakpoint, abbreviation, divisor, fraction)
	return { { breakpoint = breakpoint, abbreviation = abbreviation, significandDivisor = divisor,
		fractionDivisor = fraction or 1, abbreviationIsGlobal = false } }
end
-- label, rules (nil: the game's own), expected for 22245 / 887 / 46 (our
-- guess at its rounding: a FAIL may only be rounding, read the result)
local STYLES = {
	{ "game's own", nil, { "22.2K", "887", "46" }, "AbbreviateNumbers" },
	{ "game's large", nil, { "22.2K", "887", "46" }, "AbbreviateLargeNumbers" },
	{ "22.2K", Rule(1000, "K", 100, 10), { "22.2K", "887", "46" } },
	{ "22K", Rule(1000, "K", 1000, 1), { "22K", "887", "46" } },
	{ "22", Rule(1000, "", 1000, 1), { "22", "887", "46" } },
	{ "/10", Rule(1, "", 10, 1), { "2224", "88", "4" } },
	{ "/100", Rule(1, "", 100, 1), { "222", "8", "0" } },
	{ "/1000", Rule(1, "", 1000, 1), { "22", "0", "0" } },
}
local PLAIN = { 22245, 887, 46 }

local function Secret(value)
	return issecretvalue and issecretvalue(value) and true or false
end

-- The ways a rule might be passed: found on plain numbers, then used on
-- the secret one. Each gives (ok, result).
local FORMS = {
	{ "data", function(value, rules) return AbbreviateNumbers(value, rules) end },
	{ "config", function(value, rules) return AbbreviateNumbers(value, { config = _G.CreateAbbreviateConfig(rules) }) end },
	{ "config bare", function(value, rules) return AbbreviateNumbers(value, _G.CreateAbbreviateConfig(rules)) end },
}

local function Run(style, value, form)
	local name, rules, _, own = style[1], style[2], style[3], style[4]
	if own then
		local fn = _G[own]
		if type(fn) ~= "function" then return false, own .. " missing" end
		return pcall(fn, value)
	end
	if type(AbbreviateNumbers) ~= "function" then return false, "AbbreviateNumbers missing" end
	-- (Not "pcall(...), name": that keeps pcall's first value only.)
	if not name then return false, "no style" end
	return pcall(form[2], value, rules)
end

local function Show(result)
	if result == nil then return "nil" end
	if Secret(result) then return "SECRET" end
	return '"' .. tostring(result) .. '"'
end

local panel

local function Panel()
	if panel then return panel end
	panel = CreateFrame("Frame", nil, UIParent)
	panel:SetSize(420, 40 + #STYLES * 30)
	panel:SetPoint("CENTER", 0, 120)
	panel:SetFrameStrata("FULLSCREEN_DIALOG")
	local back = panel:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.8)
	panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	panel.title:SetPoint("TOP", 0, -10)
	panel.rows = {}
	for i = 1, #STYLES do
		local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		label:SetPoint("TOPLEFT", 16, -14 - i * 30)
		local result = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		result:SetPoint("LEFT", label, "LEFT", 170, 0)
		panel.rows[i] = { label = label, result = result }
	end
	return panel
end

-- The secret hit: every style drawn. Returns how many rows drew.
local function OnSecret(r, amount)
	r:Log(("hit amount: secret=%s"):format(tostring(Secret(amount))))
	local okMath, quotient = pcall(function() return amount / 1000 end)
	r:Log(("our own math on it (amount / 1000): %s"):format(okMath and ("works, " .. Show(quotient)) or "refused"))
	local p = Panel()
	p.title:SetText("Your hit in each style: /10 should be a tenth of the top row")
	local drawn = 0
	for i, style in ipairs(STYLES) do
		local row = p.rows[i]
		row.label:SetText(style[1])
		local shown
		-- (Our rules: the "config" form only. "data" doesn't error but drops
		-- the rules, the game's own style drawn instead: a Forever run of
		-- 2026-11-19 drew an 11 as 11 in every row, /10 too.)
		for _, form in ipairs(style[4] and { FORMS[1] } or { FORMS[2] }) do
			local ok, result = Run(style, amount, form)
			local formName = style[4] and style[4] or form[1]
			if ok and result ~= nil then
				local drew = pcall(row.result.SetText, row.result, result)
				r:Log(("secret %s via %s: %s, drawn %s"):format(style[1], formName, Show(result), tostring(drew)))
				if drew then shown = true break end
			else
				r:Log(("secret %s via %s: error %s"):format(style[1], formName, tostring(result):match("^[^\n]*")))
			end
		end
		if shown then drawn = drawn + 1 else row.result:SetText("|cffff5555failed|r") end
	end
	p:Show()
	return drawn
end

ns.TestKit.Define({
	name = "numbers",
	key = "numbersTest",
	title = "Numbers test",
	about = "which shortened number styles the game gives combat text, plain and secret amounts",
	needs = "A mob to hit (a training dummy)",
	files = { "Effects.lua", "Core.lua" },
	finish = function() if panel then panel:Hide() end end, -- (a stop mid-shot)
	context = function()
		return ("AbbreviateNumbers %s, AbbreviateLargeNumbers %s, CreateAbbreviateConfig %s"):format(
			type(AbbreviateNumbers), type(AbbreviateLargeNumbers), type(_G.CreateAbbreviateConfig))
	end,
	steps = {
		{ key = "plain", title = "every style on plain numbers", run = function(r)
			for _, style in ipairs(STYLES) do
				for _, form in ipairs(style[4] and { FORMS[1] } or FORMS) do
					local got, pass = {}, true
					for n, value in ipairs(PLAIN) do
						local ok, result = Run(style, value, form)
						local text = ok and Show(result) or ("error " .. tostring(result):match("^[^\n]*"))
						got[#got + 1] = text
						if text ~= '"' .. style[3][n] .. '"' then pass = false end
					end
					r:Verdict(pass, ("plain %s via %s: %s (wanted %s)"):format(style[1], style[4] or form[1],
						table.concat(got, ", "), table.concat(style[3], ", ")))
				end
			end
		end },
		{ key = "secret", title = "a hit with a secret amount", run = function(r)
			-- (A hit on any mob near you with a secret amount, as in a fight; a
			-- plain one (a fight's first hit can be) waits on.)
			local plainSeen = 0
			local _, _, _, _, amount = r:WaitFor("Attack a training dummy (or any mob): it shows your hit in each style.",
				{ events = { "UNIT_COMBAT" }, filter = function(_, unit, action, _, value)
					if action ~= "WOUND" or value == nil or type(unit) ~= "string" then return false end
					if unit ~= "target" and not unit:find("^nameplate") then return false end
					if not Secret(value) then
						plainSeen = plainSeen + 1
						if plainSeen == 1 then r:Log("a hit came with a plain amount: waiting for a secret one") end
						return false
					end
					return true
				end })
			local ok, drawn = pcall(OnSecret, r, amount)
			if not ok then
				r:Fail("drawing the styles: " .. tostring(drawn))
			else
				r:Verdict(drawn == #STYLES, ("%d of %d styles drawn (the screenshot shows what each gave)"):format(drawn, #STYLES))
				r:Shot("your hit in each style", { behind = panel })
			end
			if panel then panel:Hide() end
		end },
	},
})
