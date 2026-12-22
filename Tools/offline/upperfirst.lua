-- ns.UpperFirst capitalizes whole UTF-8 characters (B134, offline):
--   python -I Tools/offline/run.py Tools/offline/upperfirst.lua < /dev/null
local ns = dofile("Tools/offline/load.lua")("forever")
local fails = 0
local function Check(name, got, want)
	local ok = got == want
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (ok and "" or (" got " .. tostring(got))))
end
Check("ascii", ns.UpperFirst("thank"), "Thank")
Check("empty", ns.UpperFirst(""), "")
Check("sit", ns.UpperFirst("сесть"), "Сесть")
Check("lie", ns.UpperFirst("лечь"), "Лечь")
Check("р-я", ns.UpperFirst("танцевать"), "Танцевать")
Check("ya", ns.UpperFirst("яблоко"), "Яблоко")
Check("yo", ns.UpperFirst("ёж"), "Ёж")
Check("ukr", ns.UpperFirst("їжак"), "Їжак")
Check("already", ns.UpperFirst("Сесть"), "Сесть")
Check("latin1", ns.UpperFirst("écouter"), "Écouter")
Check("division sign", ns.UpperFirst("÷x"), "÷x")
Check("greek", ns.UpperFirst("σταθείτε"), "Σταθείτε")
Check("cjk untouched", ns.UpperFirst("坐下"), "坐下")
Check("lone byte", ns.UpperFirst("\208"), "\208")
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
