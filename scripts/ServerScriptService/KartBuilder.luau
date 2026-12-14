-- 🏎️ 카트 모델 만들기 (서버): 평범한 카트 + 병맛 장식 하나씩
--   Chassis(투명, PrimaryPart) 에 전부 용접 · 충돌 없음 (물리는 KartPhysics가 직접 계산)
--   앞 = Chassis의 LookVector(-Z)
local KartBuilder = {}

local C = Color3.fromRGB
local M = Enum.Material
local COLORS = { C(230, 50, 60), C(40, 120, 230), C(255, 190, 30), C(60, 190, 90), C(160, 80, 220), C(255, 120, 180), C(30, 200, 200), C(250, 250, 250), C(255, 120, 30) }
local FLAGS = { "ㅋㅋ", "엄마 보고 있어?", "초보운전", "1등 예약", "배고픔", "살려줘", "GG", "드리프트 못함", "직진만 함", "ㅎㅇ" }

local function weldAll(model, root)
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = p ~= root
			p.CollisionGroup = "Kart"
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			if p ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = root, p
				w.Parent = p
			end
		end
	end
end

-- cf = 카트 중심 위치·방향, info = { Name, Color?, Number }
function KartBuilder.Build(cf: CFrame, info)
	local model = Instance.new("Model")
	model.Name = "Kart_" .. (info.Name or "?")
	local color = info.Color or COLORS[math.random(1, #COLORS)]
	local function part(name, size, offset, col, mat, shape, cls)
		local p = Instance.new(cls or "Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf * offset
		p.Color = col
		p.Material = mat or M.SmoothPlastic
		if shape then p.Shape = shape end
		p.Parent = model
		return p
	end
	local root = part("Chassis", Vector3.new(5, 1, 8), CFrame.new(), color)
	root.Transparency = 1
	model.PrimaryPart = root

	-- 차체
	part("Floor", Vector3.new(5.6, 0.5, 8.6), CFrame.new(0, -0.55, 0), C(30, 30, 36), M.Metal)
	part("Body", Vector3.new(4.2, 0.9, 6), CFrame.new(0, 0, 0.6), color, M.SmoothPlastic)
	part("Nose", Vector3.new(4.2, 0.9, 2.8), CFrame.new(0, 0, -3.8) * CFrame.Angles(0, math.pi, 0), color, M.SmoothPlastic, nil, "WedgePart")
	part("Bumper", Vector3.new(5.8, 0.5, 0.6), CFrame.new(0, -0.4, -4.4), C(30, 30, 36), M.Metal)
	for _, s in ipairs({ -1, 1 }) do
		part("SidePod", Vector3.new(0.9, 0.8, 4.2), CFrame.new(s * 2.5, -0.05, 0.6), color:Lerp(Color3.new(0, 0, 0), 0.25), M.SmoothPlastic)
	end
	-- 바퀴 (축 = x)
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -2.9, 2.9 }) do
			part("Wheel", Vector3.new(1.3, 2.1, 2.1), CFrame.new(s * 3.05, -0.55, z), C(24, 24, 28), M.SmoothPlastic, Enum.PartType.Cylinder)
			part("Hub", Vector3.new(1.35, 0.9, 0.9), CFrame.new(s * 3.06, -0.55, z), C(200, 200, 210), M.Metal, Enum.PartType.Cylinder)
		end
	end
	-- 엔진 · 배기구
	part("Engine", Vector3.new(3, 1.2, 1.8), CFrame.new(0, 0.5, 3.4), C(70, 70, 80), M.DiamondPlate)
	for _, s in ipairs({ -0.8, 0.8 }) do
		local ex = part("Exhaust", Vector3.new(1.4, 0.5, 0.5), CFrame.new(s, 0.4, 4.5) * CFrame.Angles(0, math.rad(90), 0), C(150, 150, 160), M.Metal, Enum.PartType.Cylinder)
		local a = Instance.new("Attachment"); a.Name = "ExhaustAtt"; a.Position = Vector3.new(-0.7, 0, 0); a.Parent = ex
	end
	-- 스포일러
	for _, s in ipairs({ -1.4, 1.4 }) do part("WingStrut", Vector3.new(0.25, 1.4, 0.4), CFrame.new(s, 1.4, 3.9), C(30, 30, 36), M.Metal) end
	part("Wing", Vector3.new(5, 0.25, 1.4), CFrame.new(0, 2.15, 4.0), color, M.SmoothPlastic)
	-- 운전석 · 핸들
	local seat = Instance.new("Seat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.4, 2)
	seat.CFrame = cf * CFrame.new(0, 0.1, 1.2)
	seat.Color = C(30, 30, 36)
	seat.Material = M.Fabric
	seat.Parent = model
	part("SeatBack", Vector3.new(2.2, 2, 0.4), CFrame.new(0, 1.1, 2.3), C(30, 30, 36), M.Fabric)
	part("Column", Vector3.new(0.25, 0.25, 1.6), CFrame.new(0, 0.9, -0.9) * CFrame.Angles(math.rad(35), 0, 0), C(40, 40, 46), M.Metal)
	part("SteeringWheel", Vector3.new(0.2, 1.4, 1.4), CFrame.new(0, 1.3, -0.4) * CFrame.Angles(math.rad(-55), math.rad(90), 0), C(20, 20, 24), M.SmoothPlastic, Enum.PartType.Cylinder)
	-- 번호판
	local plate = part("Plate", Vector3.new(2.4, 0.9, 0.1), CFrame.new(0, 0.2, -5.3) * CFrame.Angles(0, math.pi, 0), C(250, 250, 250), M.SmoothPlastic)
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.Parent = plate
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
	t.Text = tostring(info.Number or math.random(10, 99)); t.TextColor3 = C(20, 20, 20); t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); t.Parent = g
	-- 병맛 깃발
	part("FlagPole", Vector3.new(0.15, 4, 0.15), CFrame.new(1.6, 3.2, 3.8), C(220, 220, 220), M.Metal)
	local flag = part("Flag", Vector3.new(0.1, 1.4, 2.6), CFrame.new(1.6, 4.5, 4.9), C(255, 255, 255), M.Fabric)
	for _, face in ipairs({ Enum.NormalId.Left, Enum.NormalId.Right }) do
		local fg = Instance.new("SurfaceGui"); fg.Face = face; fg.Parent = flag
		local ft = Instance.new("TextLabel"); ft.Size = UDim2.fromScale(1, 1); ft.BackgroundTransparency = 1; ft.TextScaled = true
		ft.Text = info.FlagText or FLAGS[math.random(1, #FLAGS)]; ft.TextColor3 = C(20, 20, 20); ft.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"); ft.Parent = fg
	end
	-- 이름표
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	bb.Size = UDim2.fromOffset(200, 40)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	bb.MaxDistance = 220
	bb.AlwaysOnTop = false
	bb.Parent = root
	local nt = Instance.new("TextLabel")
	nt.Size = UDim2.fromScale(1, 1)
	nt.BackgroundTransparency = 1
	nt.Text = info.Name or "?"
	nt.TextColor3 = Color3.new(1, 1, 1)
	nt.TextStrokeTransparency = 0.3
	nt.TextScaled = true
	nt.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	nt.Parent = bb
	-- 부스트 불꽃 (배기구 뒤)
	for _, ex in ipairs(model:GetChildren()) do
		if ex.Name == "Exhaust" then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "BoostFire"
			pe.Enabled = false
			pe.Texture = "rbxasset://textures/particles/fire_main.dds"
			pe.Color = ColorSequence.new(C(255, 220, 120), C(255, 80, 20))
			pe.Size = NumberSequence.new(1.2, 0)
			pe.Lifetime = NumberRange.new(0.15, 0.3)
			pe.Rate = 80
			pe.Speed = NumberRange.new(8, 14)
			pe.EmissionDirection = Enum.NormalId.Left
			pe.LightEmission = 1
			pe.Parent = ex:FindFirstChild("ExhaustAtt")
		end
	end

	weldAll(model, root)
	seat.CanCollide = false
	-- 반중력 (주인 화면이 무게만큼 힘을 채움 → 프레임 사이에 안 떨어짐)
	local att = Instance.new("Attachment"); att.Name = "LiftAtt"; att.Parent = root
	local vf = Instance.new("VectorForce")
	vf.Name = "AntiGravity"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Parent = root
	return model, seat
end

-- 봇 운전자 (블록 인형, 앉은 자세로 용접)
function KartBuilder.AddBotDriver(model, seat, shirt)
	local root = model.PrimaryPart
	local cf = seat.CFrame
	local skin = C(255, 204, 153)
	local function p(name, size, offset, col)
		local q = Instance.new("Part")
		q.Name = name
		q.Size = size
		q.CFrame = cf * offset
		q.Color = col
		q.CanCollide, q.CanTouch, q.CanQuery, q.Massless = false, false, false, true
		q.CollisionGroup = "Kart"
		q.Parent = model
		local w = Instance.new("WeldConstraint"); w.Part0, w.Part1 = root, q; w.Parent = q
		return q
	end
	p("BotTorso", Vector3.new(2, 2, 1), CFrame.new(0, 1.3, 0.3), shirt)
	local head = p("BotHead", Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 2.95, 0.3), skin)
	local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Head; m.Scale = Vector3.new(1, 1, 1); m.Parent = head
	local f = Instance.new("Decal"); f.Texture = "rbxasset://textures/face.png"; f.Face = Enum.NormalId.Front; f.Parent = head
	for _, s in ipairs({ -1, 1 }) do
		p("BotArm", Vector3.new(1, 2, 1), CFrame.new(s * 1.5, 1.6, -0.4) * CFrame.Angles(math.rad(60), 0, 0), skin)
		p("BotLeg", Vector3.new(1, 1, 2.6), CFrame.new(s * 0.5, 0.5, -1.1), C(40, 40, 50))
	end
end

return KartBuilder
