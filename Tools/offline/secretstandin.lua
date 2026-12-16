-- A stand-in for the game's secret values, shared by the offline secret tests (2026-12-16; the
-- one place, instead of a copy in every test: typedemotesecret.lua, bufffadesecret.lua and others
-- still carry their own, moved over only when touched).
--
--   local Secret = dofile("Tools/offline/secretstandin.lua")
--   ... in the load.lua install callback:   Secret.Install()
--   local s = Secret.New("string")           -- a secret that type() calls a string
--   Secret.touches                           -- how many times code tried to use one
--   Secret.asked[s]                          -- whether issecretvalue(s) was asked, before any use
--
-- What it does as the game's do: indexing, a call, a join (..), arithmetic, an order compare
-- (< <=), # and tostring all raise an error, and each raise counts in Secret.touches (so a use
-- inside a pcall, which hides the error, still shows). `issecretvalue(v)` is true only for a
-- stand-in and records the asking. `type(v)` answers the kind it was made with (the game's keep
-- their type: a type check is no guard). Secret.Key(t) wraps a table so a secret as KEY errors.
--
-- LIMIT (every test using this repeats it in its header): plain Lua 5.1 cannot make `==` or `~=`
-- against a string, number, boolean or nil raise (__eq only runs between two tables), so a test
-- cannot PROVE an `==` guard. For an `==` site, assert instead that issecretvalue was asked about
-- the value first (Secret.asked), the tripwire; the game's own `==` behavior is an in-game question
-- (Tools/secret-guard-review.md, NOT KNOWN).

local Secret = { touches = 0, asked = setmetatable({}, { __mode = "k" }) }
local kinds = setmetatable({}, { __mode = "k" })
local realType = type

local function Refuse(what)
	return function()
		Secret.touches = Secret.touches + 1
		error("attempt to " .. what .. " a secret value", 2)
	end
end
local META = {
	__index = Refuse("index"), __newindex = Refuse("index"), __call = Refuse("call"),
	__concat = Refuse("concatenate"), __tostring = Refuse("convert to text"), __len = Refuse("get the length of"),
	__add = Refuse("do arithmetic on"), __sub = Refuse("do arithmetic on"), __mul = Refuse("do arithmetic on"),
	__div = Refuse("do arithmetic on"), __mod = Refuse("do arithmetic on"), __pow = Refuse("do arithmetic on"),
	__unm = Refuse("do arithmetic on"), __lt = Refuse("compare"), __le = Refuse("compare"), __eq = Refuse("compare"),
}

-- A new secret of a kind ("string", "number" or "boolean"), for type() to answer.
function Secret.New(kind)
	local value = setmetatable({}, META)
	kinds[value] = kind or "string"
	return value
end
function Secret.Is(value)
	return realType(value) == "table" and kinds[value] ~= nil
end

-- A table that raises (and counts) when a secret is its key, as the game's "table that cannot be
-- indexed with secret keys"; plain keys work as on any table.
function Secret.Key(t)
	local store = t or {}
	return setmetatable({}, {
		__index = function(_, key)
			if Secret.Is(key) then Secret.touches = Secret.touches + 1 error("table cannot be indexed with secret keys", 2) end
			return store[key]
		end,
		__newindex = function(_, key, value)
			if Secret.Is(key) then Secret.touches = Secret.touches + 1 error("table cannot be indexed with secret keys", 2) end
			store[key] = value
		end,
	})
end

-- Puts the stand-in's globals in place: issecretvalue (true for a stand-in only, noted in
-- Secret.asked) and type (a stand-in answers its kind). Call it in load.lua's install callback.
function Secret.Install()
	-- luacheck: push ignore 121 122 142
	issecretvalue = function(value)
		if Secret.Is(value) then
			Secret.asked[value] = (Secret.asked[value] or 0) + 1
			return true
		end
		return false
	end
	type = function(value)
		if realType(value) == "table" and kinds[value] then return kinds[value] end
		return realType(value)
	end
	-- luacheck: pop
end

-- Counts since the last Reset, for a test's checks: touches (uses that raised).
function Secret.Reset()
	Secret.touches = 0
	for key in pairs(Secret.asked) do Secret.asked[key] = nil end
end

return Secret
