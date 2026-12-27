-- lune run syntaxcheck.luau <file> [file...]  -> compiles each; reports syntax errors
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local bad = 0
for _, path in process.args do
	local ok, err = pcall(luau.compile, fs.readFile(path))
	if ok then print("OK   " .. path) else bad += 1; print("FAIL " .. path .. "\n     " .. tostring(err)) end
end
process.exit(if bad > 0 then 1 else 0)
