-- 빌더 시험: 진짜 플레이스(place/*.rbxl)를 열어서 tools/builders 를 순서대로 실행
--   lune run tools/dev/run_builders.luau <플레이스(수정본)>
local fs = require("@lune/fs"); local roblox = require("@lune/roblox"); local luau = require("@lune/luau"); local process = require("@lune/process")
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local env = setmetatable({ Font = roblox.Font, game = game, workspace = game:GetService("Workspace"), Instance = roblox.Instance, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Vector2 = roblox.Vector2,
	Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, UDim = roblox.UDim, NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, PhysicalProperties = roblox.PhysicalProperties, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, table = table, math = math, string = string }, { __index = _G })
-- ModuleScript require: 플레이스의 Source를 그대로 실행 (빌더가 RankConfig 같은 설정을 읽을 때)
env.require = function(m)
	if typeof(m) == "Instance" and m:IsA("ModuleScript") then
		local src = m.Source
		local path = "scripts/" .. m:GetFullName():gsub("%.", "/") .. ".luau"
		if fs.isFile(path) then src = fs.readFile(path) end -- 저장소의 최신 버전 우선
		return luau.load(src, { environment = env })()
	end
	if type(m) == "string" then return luau.load(fs.readFile("scripts/" .. m .. ".luau"), { environment = env })() end
	return require(m)
end
local names = fs.readDir("tools/builders"); table.sort(names)
for _, n in ipairs(names) do
	local ok, e = pcall(function() luau.load(fs.readFile("tools/builders/" .. n), { environment = env })() end)
	print(ok and "OK " or "ERR", n, ok and "" or tostring(e))
end
