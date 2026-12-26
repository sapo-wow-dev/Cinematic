-- JSON for the labs' dumps (numbers to three places: the pages draw at pixels).
-- Tables with [1] or empty: arrays; else objects (string keys only; functions
-- and the stand-in's own objects left out).
-- ToJson(value) gives the text; ToJson(value, file) writes it there in pieces
-- as it goes (the Menu Lab's, whole in memory, went past run.py's 3 GB).
local PIECES = 4096
local function Flush(out)
	out.file:write(table.concat(out))
	for i = #out, 1, -1 do out[i] = nil end
end
local function Json(value, out)
	local kind = type(value)
	if kind == "nil" then
		out[#out + 1] = "null"
	elseif kind == "boolean" then
		out[#out + 1] = tostring(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then value = 0 end
		out[#out + 1] = ("%.3f"):format(value):gsub("0+$", ""):gsub("%.$", "")
	elseif kind == "string" then
		-- (Bytes 0-31 and 127 only: %c matched 0x81, 0x8D, 0x8F, 0x90 and 0x9D
		-- too here (lupa on Windows), parts of Chinese and Russian letters,
		-- written as \u0081... and the letters lost. Menu Lab zhCN, 2026-12-06.)
		out[#out + 1] = '"' .. value:gsub('[%z\1-\31\127"\\]', function(c)
			local named = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t", ["\r"] = "\\r" }
			return named[c] or ("\\u%04x"):format(c:byte())
		end) .. '"'
	elseif kind == "table" then
		if value[1] ~= nil or next(value) == nil then
			out[#out + 1] = "["
			for i, each in ipairs(value) do
				if i > 1 then out[#out + 1] = "," end
				Json(each, out)
			end
			out[#out + 1] = "]"
		else
			out[#out + 1] = "{"
			local first = true
			for k, each in pairs(value) do
				if type(k) == "string" and type(each) ~= "function" and not (type(each) == "table" and rawget(each, "_kind")) then
					if not first then out[#out + 1] = "," end
					first = false
					Json(k, out)
					out[#out + 1] = ":"
					Json(each, out)
				end
			end
			out[#out + 1] = "}"
		end
		if out.file and #out > PIECES then Flush(out) end
	else
		out[#out + 1] = "null"
	end
end

return function(value, file)
	local out = { file = file }
	Json(value, out)
	if file then return Flush(out) end
	return table.concat(out)
end
