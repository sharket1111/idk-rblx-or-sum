-- 🏁 증강 레이싱 맵 만들기 (플레이스 빌드할 때 자동 실행)
--   Workspace.Track: Road(도로·연석·부스트·점프대·풀밭 = 바닥 레이캐스트) / Walls(벽) / Deco(장식)
--   Workspace.Lobby: 대기실 (스폰 · 전광판 · 규칙 · 병맛 조형물)
--   StarterPlayer.StarterCharacter: R6 몸 (게임 설정이 R15여도 R6로 나오게 — 서버가 아바타 옷·색을 입혀 줌)
local TrackData = require("ReplicatedStorage/TrackData")
local Lighting = game:GetService("Lighting")
local StarterPlayer = game:GetService("StarterPlayer")

for _, n in ipairs({ "Baseplate", "SpawnLocation", "Track", "Lobby", "Karts", "Hazards" }) do
	local o = workspace:FindFirstChild(n)
	if o then o:Destroy() end
end

local C = Color3.fromRGB
local M = Enum.Material
local P = TrackData.Points
local N = TrackData.Count
local W = TrackData.Width
local UP = Vector3.new(0, 1, 0)
math.randomseed(42)

local track = Instance.new("Model"); track.Name = "Track"
local road = Instance.new("Folder"); road.Name = "Road"; road.Parent = track
local walls = Instance.new("Folder"); walls.Name = "Walls"; walls.Parent = track
local deco = Instance.new("Folder"); deco.Name = "Deco"; deco.Parent = track

local function part(parent, name, size, cf, color, mat, extra, cls)
	local p = Instance.new(cls or "Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in pairs(extra or {}) do p[k] = v end
	p.Parent = parent
	return p
end
local function text(p, face, str, color, bg, font)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = 0.3
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = bg or C(0, 0, 0)
	t.BackgroundTransparency = bg and 0 or 1
	t.Text = str
	t.TextColor3 = color
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
	t.Parent = g
	return t
end
local function wrap(i) return (i - 1) % N + 1 end
-- 방향 꺾임 (i번 점에서)
local function bend(i)
	local a = (P[wrap(i)] - P[wrap(i - 1)]) * Vector3.new(1, 0, 1)
	local b = (P[wrap(i + 1)] - P[wrap(i)]) * Vector3.new(1, 0, 1)
	if a.Magnitude < 1e-3 or b.Magnitude < 1e-3 then return 0 end
	return math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))
end

-- ===== 땅 (풀밭 = 느려짐) =====
local ground = part(road, "Ground", Vector3.new(2048, 2, 2048), CFrame.new(200, -1, 60), C(96, 176, 78), M.Grass)
ground:SetAttribute("Surface", "Grass")

-- ===== 도로 =====
local ROAD = C(58, 60, 68)
for i = 1, N do
	local a, b = P[i], P[wrap(i + 1)]
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b)
	local r = part(road, "Road", Vector3.new(W, 1.2, len + 0.4), cf * CFrame.new(0, -0.6, 0), ROAD, M.Asphalt)
	r:SetAttribute("Surface", "Road")
	-- 이음새 원판 (커브 바깥쪽 틈 메우기)
	local disc = part(road, "Joint", Vector3.new(1.2, W, W), CFrame.new(a - UP * 0.61) * CFrame.Angles(0, 0, math.rad(90)), ROAD, M.Asphalt, { Shape = Enum.PartType.Cylinder })
	disc:SetAttribute("Surface", "Road")
	-- 연석 (빨강·하양 번갈아)
	for _, s in ipairs({ -1, 1 }) do
		local curb = part(road, "Curb", Vector3.new(2.2, 1.2, len + 0.4), cf * CFrame.new(s * (W / 2 - 1.1), -0.55, 0), i % 2 == 0 and C(220, 40, 40) or C(245, 245, 245), M.SmoothPlastic)
		curb:SetAttribute("Surface", "Road")
	end
	-- 벽 (커브에서 틈 안 나게 길이를 늘림)
	local ext = (W / 2 + 2) * math.tan(math.max(bend(i), bend(i + 1)) / 2)
	for _, s in ipairs({ -1, 1 }) do
		local wcol = (math.floor(i / 2) % 2 == 0) and C(40, 120, 220) or C(245, 245, 245)
		part(walls, "Wall", Vector3.new(1.6, 4, len + 0.6 + ext * 2), cf * CFrame.new(s * (W / 2 + 0.8), 1.4, 0), wcol, M.SmoothPlastic)
	end
	-- 높은 곳은 다리 기둥
	if a.Y > 4 and i % 4 == 0 then
		for _, s in ipairs({ -1, 1 }) do
			local base = (cf * CFrame.new(s * (W / 2 - 4), 0, 0)).Position
			part(deco, "Pillar", Vector3.new(a.Y, 4, 4), CFrame.new(base.X, a.Y / 2 - 1, base.Z) * CFrame.Angles(0, 0, math.rad(90)), C(150, 150, 156), M.Concrete, { Shape = Enum.PartType.Cylinder })
		end
	end
end

-- ===== 출발선 (체크무늬) + 아치 =====
do
	local cf = TrackData.Frame(1)
	local cells = 12
	for row = 0, 1 do
		for k = 0, cells - 1 do
			local x = -W / 2 + (k + 0.5) * W / cells
			part(road, "StartLine", Vector3.new(W / cells, 0.1, 2), cf * CFrame.new(x, 0.03, -1 + row * 2), (k + row) % 2 == 0 and C(20, 20, 20) or C(250, 250, 250), M.SmoothPlastic)
				:SetAttribute("Surface", "Road")
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		part(deco, "ArchPost", Vector3.new(3, 22, 3), cf * CFrame.new(s * (W / 2 + 4), 10, 0), C(30, 30, 36), M.Metal)
	end
	local beam = part(deco, "ArchBeam", Vector3.new(W + 11, 5, 3), cf * CFrame.new(0, 21, 0), C(255, 70, 90), M.SmoothPlastic)
	text(beam, Enum.NormalId.Back, "🏁 증강 레이싱 · 병맛 그랑프리 🏁", C(255, 255, 255))
	text(beam, Enum.NormalId.Front, "한 바퀴 더 남음 ㅋㅋ", C(255, 255, 255))
	for k = 1, 5 do
		local l = part(deco, "StartLight", Vector3.new(1.6, 1.6, 0.6), cf * CFrame.new(-8 + (k - 1) * 4, 17, 1.2), C(60, 20, 20), M.Neon)
		l:SetAttribute("StartLight", k)
	end
	-- 출발 칸 표시
	for k = 0, 7 do
		local row, col = math.floor(k / 2), k % 2
		local gcf = TrackData.Frame(N - 2 - row * 2) * CFrame.new(col == 0 and -9 or 9, 0.03, 0)
		part(road, "GridMark", Vector3.new(8, 0.1, 0.6), gcf * CFrame.new(0, 0, -3), C(250, 250, 250), M.SmoothPlastic):SetAttribute("Surface", "Road")
	end
end

-- ===== 부스트 패드 · 점프대 =====
for _, bi in ipairs(TrackData.Boosts) do
	local cf = TrackData.Frame(bi)
	local pad = part(road, "BoostPad", Vector3.new(W * 0.45, 0.3, 16), cf * CFrame.new(0, 0.05, -8), C(255, 200, 40), M.Neon)
	pad:SetAttribute("Surface", "Boost")
	text(pad, Enum.NormalId.Top, "▲ ▲ ▲", C(255, 90, 0))
end
for _, ri in ipairs(TrackData.Ramps) do
	local cf = TrackData.Frame(ri)
	local ramp = part(road, "Ramp", Vector3.new(W * 0.6, 4, 22), cf * CFrame.new(0, 1.9, -11) * CFrame.Angles(0, math.pi, 0), C(255, 140, 40), M.DiamondPlate, nil, "WedgePart")
	ramp:SetAttribute("Surface", "Ramp")
	local sign = part(deco, "RampSign", Vector3.new(16, 5, 0.5), cf * CFrame.new(W / 2 + 6, 6, 8) * CFrame.Angles(0, math.rad(-20), 0), C(255, 230, 60), M.SmoothPlastic)
	text(sign, Enum.NormalId.Back, "점프대 ㄷㄷ 착지는 알아서", C(20, 20, 20))
end

-- ===== 병맛 표지판 · 나무 · 원뿔 (트랙 바깥) =====
local function farFromTrack(pos, dist)
	for i = 1, N, 2 do
		if ((P[i] - pos) * Vector3.new(1, 0, 1)).Magnitude < dist then return false end
	end
	return true
end
local SIGNS = {
	"과속하면 엄마한테 이름", "이 길 맞음?", "드리프트 = 인생", "증강 3개 먹으면 사람 아님", "브레이크는 겁쟁이용",
	"여기서 박으면 ㅋㅋ", "1등은 내 거임 (아님)", "바나나 조심 🍌", "와이파이 안 터짐", "숙제는 하고 왔니?",
	"뒤에 누구 있음 👀", "카트 운전면허 없음", "ㅈㅂ 커브 좀",
}
for k, msg in ipairs(SIGNS) do
	local i = math.floor(N * (k - 0.5) / #SIGNS) + 1
	local s = (k % 2 == 0) and 1 or -1
	local cf = TrackData.Frame(i) * CFrame.new(s * (W / 2 + 10), 0, 0)
	local pos = cf.Position
	local top = pos.Y + 9
	part(deco, "SignPost", Vector3.new(0.6, top, 0.6), CFrame.new(pos.X, top / 2, pos.Z), C(80, 80, 86), M.Metal)
	local board = part(deco, "Sign", Vector3.new(18, 5, 0.4), cf * CFrame.new(0, 9, 0) * CFrame.Angles(0, math.rad(s * 35), 0), C(255, 255, 255), M.SmoothPlastic)
	text(board, Enum.NormalId.Back, msg, C(20, 20, 30))
	text(board, Enum.NormalId.Front, msg, C(20, 20, 30))
end
for _ = 1, 260 do
	local pos = Vector3.new(math.random(-500, 900), 0, math.random(-700, 800))
	if farFromTrack(pos, W / 2 + 14) and not (pos.X > 120 and pos.X < 260 and pos.Z > 60 and pos.Z < 200) then
		local h = math.random(10, 20)
		part(deco, "Trunk", Vector3.new(1.4, h * 0.6, 1.4), CFrame.new(pos + UP * h * 0.3), C(110, 76, 50), M.Wood)
		local leaf = part(deco, "Leaves", Vector3.new(h * 0.8, h * 0.8, h * 0.8), CFrame.new(pos + UP * h * 0.75), C(60 + math.random(0, 40), 150 + math.random(0, 40), 60), M.Grass, { Shape = Enum.PartType.Ball })
		leaf.CastShadow = true
	end
end
for i = 6, N, 9 do -- 길가 고깔
	for _, s in ipairs({ -1, 1 }) do
		if math.random() < 0.35 then
			local pos = (TrackData.Frame(i) * CFrame.new(s * (W / 2 + 3.5), 0, 0)).Position
			part(deco, "Cone", Vector3.new(1.6, 2.4, 1.6), CFrame.new(pos + UP * 1.2), C(255, 120, 20), M.SmoothPlastic)
		end
	end
end

-- 🐤 거대 고무오리 (안쪽 연못)
do
	local c = Vector3.new(260, 0, 280)
	part(deco, "Pond", Vector3.new(1, 80, 80), CFrame.new(c + UP * 0.2) * CFrame.Angles(0, 0, math.rad(90)), C(70, 150, 230), M.Glass, { Shape = Enum.PartType.Cylinder, Transparency = 0.2 })
	part(deco, "DuckBody", Vector3.new(30, 30, 30), CFrame.new(c + UP * 9), C(255, 220, 40), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
	part(deco, "DuckHead", Vector3.new(18, 18, 18), CFrame.new(c + Vector3.new(0, 26, -9)), C(255, 220, 40), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
	part(deco, "DuckBeak", Vector3.new(8, 3, 6), CFrame.new(c + Vector3.new(0, 25, -19)), C(255, 130, 30), M.SmoothPlastic)
	for _, s in ipairs({ -1, 1 }) do
		part(deco, "DuckEye", Vector3.new(3, 3, 3), CFrame.new(c + Vector3.new(s * 4, 29, -16.5)), C(20, 20, 20), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
	end
	local tag = part(deco, "DuckSign", Vector3.new(20, 4, 0.4), CFrame.new(c + Vector3.new(0, 4, -36)), C(255, 255, 255), M.SmoothPlastic)
	text(tag, Enum.NormalId.Front, "꽥 (중요한 오리임)", C(30, 30, 30))
end
-- 🐔 거대 닭 (헤어핀 바깥)
do
	local c = Vector3.new(560, 0, -330)
	part(deco, "ChickenBody", Vector3.new(24, 20, 30), CFrame.new(c + UP * 12), C(250, 250, 245), M.SmoothPlastic)
	part(deco, "ChickenHead", Vector3.new(12, 14, 12), CFrame.new(c + Vector3.new(0, 26, -12)), C(250, 250, 245), M.SmoothPlastic)
	part(deco, "Comb", Vector3.new(2, 5, 8), CFrame.new(c + Vector3.new(0, 35, -12)), C(230, 30, 40), M.SmoothPlastic)
	part(deco, "Beak", Vector3.new(4, 3, 5), CFrame.new(c + Vector3.new(0, 26, -20)), C(255, 170, 30), M.SmoothPlastic)
	for _, s in ipairs({ -1, 1 }) do
		part(deco, "Leg", Vector3.new(2, 4, 2), CFrame.new(c + Vector3.new(s * 6, 1, 0)), C(255, 170, 30), M.SmoothPlastic)
		part(deco, "Eye", Vector3.new(2, 2, 2), CFrame.new(c + Vector3.new(s * 6.1, 28, -14)), C(20, 20, 20), M.SmoothPlastic, { Shape = Enum.PartType.Ball })
	end
	local tag = part(deco, "ChickenSign", Vector3.new(22, 4, 0.4), CFrame.new(c + Vector3.new(0, 5, -16)), C(255, 255, 255), M.SmoothPlastic)
	text(tag, Enum.NormalId.Front, "치킨 될 뻔한 닭", C(30, 30, 30))
end
track.Parent = workspace

-- ===== 🛋️ 로비 (안쪽 잔디밭) =====
local lobby = Instance.new("Model"); lobby.Name = "Lobby"
do
	local c = Vector3.new(190, 0, 130)
	part(lobby, "Floor", Vector3.new(90, 1, 70), CFrame.new(c + UP * 0.5), C(236, 228, 214), M.Concrete)
	part(lobby, "Carpet", Vector3.new(30, 0.1, 50), CFrame.new(c + UP * 1.05), C(200, 40, 60), M.Fabric)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(c + Vector3.new(0, 1.1, 18))
	spawn.Color = C(255, 200, 40)
	spawn.Material = M.Neon
	spawn.Transparency = 0.4
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = lobby
	-- 전광판 (서버가 글씨 바꿈)
	local board = part(lobby, "StatusBoard", Vector3.new(40, 14, 1), CFrame.new(c + Vector3.new(0, 12, -32)), C(20, 20, 28), M.SmoothPlastic)
	local t = text(board, Enum.NormalId.Front, "잠깐만 기다려봐", C(255, 230, 80))
	t.Name = "Status"
	for _, s in ipairs({ -1, 1 }) do part(lobby, "BoardLeg", Vector3.new(1.5, 6, 1.5), CFrame.new(c + Vector3.new(s * 16, 3, -32)), C(60, 60, 66), M.Metal) end
	-- 규칙판
	local rules = part(lobby, "Rules", Vector3.new(26, 16, 0.6), CFrame.new(c + Vector3.new(-38, 9, 0)) * CFrame.Angles(0, math.rad(90), 0), C(255, 255, 255), M.SmoothPlastic)
	local rt = text(rules, Enum.NormalId.Front,
		"🏎️ 조작법\nW/S 가속·후진  A/D 핸들\n스페이스 꾹 = 드리프트 (떼면 부스트)\nE = 스킬  R = 다시 트랙으로\n\n🃏 바퀴마다 증강 3장 중 1장!\n실버 → 골드 → 프리즘", C(30, 30, 40))
	rt.TextScaled = true
	-- 병맛 조형물: 변기 왕좌
	local tc = c + Vector3.new(34, 0, -10)
	part(lobby, "ToiletBase", Vector3.new(6, 5, 8), CFrame.new(tc + UP * 3.5), C(250, 250, 250), M.SmoothPlastic)
	part(lobby, "ToiletTank", Vector3.new(7, 7, 3), CFrame.new(tc + Vector3.new(0, 8, 4)), C(250, 250, 250), M.SmoothPlastic)
	local seatT = Instance.new("Seat")
	seatT.Name = "ToiletThrone"
	seatT.Anchored = true
	seatT.Size = Vector3.new(5, 0.6, 5)
	seatT.CFrame = CFrame.new(tc + Vector3.new(0, 6.3, -0.5)) * CFrame.Angles(0, math.pi, 0)
	seatT.Color = C(255, 215, 60)
	seatT.Parent = lobby
	local crown = part(lobby, "ThroneSign", Vector3.new(14, 3, 0.4), CFrame.new(tc + Vector3.new(0, 14, 5.6)), C(255, 215, 60), M.SmoothPlastic)
	text(crown, Enum.NormalId.Front, "👑 전 판 1등 자리", C(60, 30, 0))
	-- 벤치
	for k = -1, 1 do
		local bc = c + Vector3.new(k * 14, 0, 30)
		local b = Instance.new("Seat")
		b.Name = "Bench"
		b.Anchored = true
		b.Size = Vector3.new(8, 1, 2.4)
		b.CFrame = CFrame.new(bc + UP * 2.2)
		b.Color = C(150, 100, 60)
		b.Material = M.Wood
		b.Parent = lobby
	end
end
lobby.Parent = workspace

local karts = Instance.new("Folder"); karts.Name = "Karts"; karts.Parent = workspace
local hazards = Instance.new("Folder"); hazards.Name = "Hazards"; hazards.Parent = workspace

-- ===== 🧍 R6 몸 (StarterCharacter) =====
do
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then old:Destroy() end
	local rig = Instance.new("Model")
	rig.Name = "StarterCharacter"
	local skin = C(255, 204, 153)
	local function limb(name, size, cf, color)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = rig
		return p
	end
	local root = limb("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), skin)
	root.Transparency = 1
	root.CanCollide = false
	local torso = limb("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), C(40, 120, 220))
	local head = limb("Head", Vector3.new(2, 1, 1), CFrame.new(0, 4.5, 0), skin)
	local hm = Instance.new("SpecialMesh"); hm.MeshType = Enum.MeshType.Head; hm.Scale = Vector3.new(1.25, 1.25, 1.25); hm.Parent = head
	local face = Instance.new("Decal"); face.Name = "face"; face.Texture = "rbxasset://textures/face.png"; face.Face = Enum.NormalId.Front; face.Parent = head
	local la = limb("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0), skin)
	local ra = limb("Right Arm", Vector3.new(1, 2, 1), CFrame.new(1.5, 3, 0), skin)
	local ll = limb("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0), C(30, 30, 40))
	local rl = limb("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0), C(30, 30, 40))
	local function motor(name, p0, p1, c0, c1, parent)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0, m.Part1, m.C0, m.C1 = p0, p1, c0, c1
		m.MaxVelocity = 0.1
		m.Parent = parent
	end
	motor("RootJoint", root, torso, CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), root)
	motor("Neck", torso, head, CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), torso)
	motor("Right Shoulder", torso, ra, CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), torso)
	motor("Left Shoulder", torso, la, CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), torso)
	motor("Right Hip", torso, rl, CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), torso)
	motor("Left Hip", torso, ll, CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), torso)
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.Parent = rig
	local bc = Instance.new("BodyColors")
	bc.HeadColor3, bc.LeftArmColor3, bc.RightArmColor3 = skin, skin, skin
	bc.TorsoColor3, bc.LeftLegColor3, bc.RightLegColor3 = C(40, 120, 220), C(30, 30, 40), C(30, 30, 40)
	bc.Parent = rig
	rig.PrimaryPart = root
	rig.Parent = StarterPlayer
end
pcall(function() StarterPlayer.GameSettingsAvatar = Enum.GameAvatarType.R6 end)

-- ===== ☀️ 조명: 밝은 낮, 쨍한 색 =====
pcall(function() Lighting.Technology = Enum.Technology.ShadowMap end)
Lighting.ClockTime = 14.2
Lighting.Brightness = 2.4
Lighting.Ambient = C(110, 110, 120)
Lighting.OutdoorAmbient = C(140, 140, 150)
Lighting.GlobalShadows = true
Lighting.EnvironmentDiffuseScale = 0.5
Lighting.EnvironmentSpecularScale = 0.5
for _, c in ipairs(Lighting:GetChildren()) do
	if c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky") or c:IsA("Clouds") then c:Destroy() end
end
local function fx(class, props)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = Lighting
end
fx("Atmosphere", { Density = 0.25, Offset = 0.2, Color = C(200, 220, 255), Decay = C(120, 150, 200), Glare = 0.2, Haze = 0.8 })
fx("Sky", { Name = "Sky", StarCount = 0 })
fx("BloomEffect", { Intensity = 0.5, Size = 24, Threshold = 1.2 })
fx("ColorCorrectionEffect", { Name = "Pop", Saturation = 0.18, Contrast = 0.06, Brightness = 0.02 })
fx("SunRaysEffect", { Intensity = 0.06, Spread = 0.8 })

print(("🏁 트랙 생성: 점 %d개 · 한 바퀴 %d스터드 · 부스트 %d · 점프대 %d"):format(N, math.floor(TrackData.Length), #TrackData.Boosts, #TrackData.Ramps))
