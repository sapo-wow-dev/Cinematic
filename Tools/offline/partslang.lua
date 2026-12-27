-- The parts' own texts (files in ns.Module: Style, Visions, Cameras, Atmosphere, Quality of Life) in another language:
-- none kept in English because it was read before Locales.lua set the language (bug B246, 2026-12-27; B155 and B242 were
-- the same fault, a page at a time):
--   python -I Tools/offline/run.py Tools/offline/partslang.lua [forever|retail] [deDE|zhCN|...] [a .toc] < /dev/null
-- Says PASS or FAIL per check; exit 1 on any FAIL. What it checks:
--   order   no text is looked up between a part's start and the language being set
--   studio  every label, tip and choice of the Style Studio's frames, and its parts' and frames' names, translated
--   twice   no text put through the language twice as it loads, where that gives another word
-- luacheck: ignore 111 112 113 121 122 143
local client, locale, toc = arg and arg[1] or "forever", arg and arg[2] or "deDE", arg and arg[3]
local failed, passed, said = 0, 0, {}
local function Check(ok, text)
	if ok then passed = passed + 1 return end
	failed = failed + 1
	said[#said + 1] = text
end

-- L's own words are kept aside (rawset is how Locales.lua fills it), so every look-up comes through here.
local words, isTranslation, L = {}, {}, nil
local realset = rawset
local inParts, early, twice, english = false, {}, {}, {}
rawset = function(t, k, v)
	if L and t == L then
		words[k] = v
		isTranslation[v] = true
		return t
	end
	return realset(t, k, v)
end
local function Translate(_, key)
	local out = words[key]
	if next(words) == nil then english[key] = true end -- (read in English as a file loaded: its first translation comes later)
	if inParts and next(words) == nil and type(key) == "string" then
		local at = debug.getinfo(2, "Sl")
		early[key] = (at and at.short_src or "?") .. ":" .. (at and at.currentline or 0)
	elseif out and out ~= key and isTranslation[key] and not english[key] then
		-- (Only ns.TranslateFields can meet a text already translated; a look-up written in the code is English.)
		local at = debug.getinfo(2, "S")
		if at and at.short_src:find("Locales", 1, true) then twice[key] = out end
	end
	return out or key
end
local ns = dofile("Tools/offline/load.lua")(client, toc, function(_, ns)
	realset(_G, "CinematicDB", { loadQoL = true, resetKept = true, language = locale })
	C_Timer.After = function() end
	setmetatable(ns, { __newindex = function(t, k, v)
		if k == "L" then
			L = v
			setmetatable(v, { __index = Translate })
		elseif k == "RunModules" then
			local run = v
			v = function()
				inParts = true
				run()
				inParts = false
			end
		end
		realset(t, k, v)
	end })
end)
rawset = realset

Check(ns.locale == locale and next(words) ~= nil, "the language is " .. locale .. " (" .. tostring(ns.locale) .. ")")
for text, at in pairs(early) do
	Check(not words[text] or words[text] == text, ("%s read %q before the language was set"):format(at, text))
end
for text, out in pairs(twice) do Check(false, ("%q translated again, to %q"):format(text, out)) end

-- A text of the Studio's still in English: it has a translation, and isn't itself one (German's "Links" is Left's).
local texts = 0
local function Text(text, where)
	if type(text) ~= "string" or text == "" then return end
	texts = texts + 1
	Check(not words[text] or words[text] == text or isTranslation[text], ("%s: %q is in English"):format(where, text))
end
for id, frame in pairs(ns.Studio.frames) do
	Text(frame.label, id)
	for _, part in ipairs(frame.parts or {}) do
		local at = id .. " > " .. tostring(part.id)
		Text(part.label, at)
		for _, group in ipairs(part.groups) do
			for _, prop in ipairs(group.props) do
				Text(prop.label, at)
				Text(prop.tip, at)
				for _, option in ipairs(type(prop.options) == "table" and prop.options or {}) do
					Text(option.text or option[2], at)
					Text(option.tip or option[3], at)
				end
			end
		end
	end
end
Check(texts > 2000, "the Studio's texts are read (" .. texts .. ")")

table.sort(said)
for i = 1, math.min(12, #said) do print("FAIL " .. said[i]) end
if #said > 12 then print(("FAIL ... and %d more"):format(#said - 12)) end
print(("%s %s %s: %d passed, %d failed, %d Studio texts"):format(failed == 0 and "ALL PASS" or "FAILED", client, locale,
	passed, failed, texts))
os.exit(failed == 0 and 0 or 1)
