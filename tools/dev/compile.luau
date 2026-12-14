-- 문법 검사: lune run tools/dev/compile.luau <파일...>
local fs = require("@lune/fs"); local luau = require("@lune/luau"); local process = require("@lune/process")
local bad = 0
for _, f in ipairs(process.args) do
	local ok, err = pcall(luau.compile, fs.readFile(f))
	if ok then print("OK  " .. f) else bad += 1 print("ERR " .. f .. "\n" .. tostring(err)) end
end
if bad > 0 then process.exit(1) end
