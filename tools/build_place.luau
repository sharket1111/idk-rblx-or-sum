-- 🏗️ 저장소 → 플레이스 파일 통째로 만들기 (Studio 없이 바로 업로드용)
--   lune run tools/build_place.luau <출력.rbxl>
--   ① 빈 게임 + 기본 서비스 ② tools/builders 순서대로 실행 (맵·조명) ③ scripts/ 의 스크립트를 제자리에 넣기
--   업로드는 tools/publish_place.sh (이 파일이 원본 — Studio에서 직접 고친 건 다음 업로드 때 덮어써짐)
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local process = require("@lune/process")

local out = process.args[1] or "place/AugRacing.rbxl"
local Instance = roblox.Instance

local game = Instance.new("DataModel")
for _, name in ipairs({ "Workspace", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterPlayer", "StarterGui", "StarterPack", "SoundService", "Players", "Teams", "TextChatService" }) do
	pcall(function() game:GetService(name) end)
end
local starterPlayer = game:GetService("StarterPlayer")
for _, cls in ipairs({ "StarterPlayerScripts", "StarterCharacterScripts" }) do
	if not starterPlayer:FindFirstChild(cls) then
		local f = Instance.new(cls)
		f.Name = cls
		f.Parent = starterPlayer
	end
end

-- ② 빌더 실행 (Studio 플러그인과 같은 순서)
local env = setmetatable({
	game = game, workspace = game:GetService("Workspace"), Instance = Instance, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Vector2 = roblox.Vector2,
	Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, UDim = roblox.UDim, Font = roblox.Font, NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, PhysicalProperties = roblox.PhysicalProperties, table = table, math = math, string = string,
}, { __index = _G })
-- 빌더에서 require("ReplicatedStorage/TrackData") → scripts/ 의 모듈을 그대로 실행
env.require = function(m)
	if type(m) == "string" then return luau.load(fs.readFile("scripts/" .. m .. ".luau"), { environment = env })() end
	return require(m)
end
local names = fs.readDir("tools/builders")
table.sort(names)
for _, n in ipairs(names) do
	if string.sub(n, -5) == ".luau" then
		local ok, e = pcall(function() luau.load(fs.readFile("tools/builders/" .. n), { environment = env })() end)
		print(ok and "빌더 OK " or "빌더 ERR", n, ok and "" or tostring(e))
		if not ok then process.exit(1) end
	end
end

-- ③ 스크립트 넣기: scripts/<서비스>/<폴더…>/<이름>.server|client.luau | .luau
local count = 0
local function walk(dir, parent)
	for _, entry in ipairs(fs.readDir(dir)) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			local child = parent:FindFirstChild(entry)
			if not child then
				child = Instance.new("Folder")
				child.Name = entry
				child.Parent = parent
			end
			walk(path, child)
		elseif string.sub(entry, -5) == ".luau" then
			local cls, name
			if string.sub(entry, -12) == ".server.luau" then cls, name = "Script", string.sub(entry, 1, -13)
			elseif string.sub(entry, -12) == ".client.luau" then cls, name = "LocalScript", string.sub(entry, 1, -13)
			else cls, name = "ModuleScript", string.sub(entry, 1, -6) end
			local old = parent:FindFirstChild(name)
			if old then old:Destroy() end
			local s = Instance.new(cls)
			s.Name = name
			s.Source = fs.readFile(path)
			s.Parent = parent
			count += 1
		end
	end
end
for _, svc in ipairs(fs.readDir("scripts")) do
	if fs.isDir("scripts/" .. svc) then
		local ok, service = pcall(function() return game:GetService(svc) end)
		if ok and service then walk("scripts/" .. svc, service) else print("서비스를 못 찾음:", svc) end
	end
end

local dir = string.match(out, "^(.*)/[^/]+$")
if dir and not fs.isDir(dir) then fs.writeDir(dir) end
fs.writeFile(out, roblox.serializePlace(game))
print(("🏗️ 플레이스 파일 완성: %s (스크립트 %d개)"):format(out, count))
