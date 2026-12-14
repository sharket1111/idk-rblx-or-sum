-- 🎮 내 카트 조종 (내 화면에서 물리 계산 → 서버가 소유권을 줘서 다른 사람한테도 보임)
--   PC: W/S 가속·후진 · A/D 핸들 · 스페이스(꾹) 드리프트 · E 스킬 · R 트랙으로 복귀
--   폰: 자동 가속 · 왼쪽 ◀ ▶ · 오른쪽 드리프트 / 브레이크 / 스킬 버튼
--   카메라: 카트 뒤를 부드럽게 따라감, 속도·부스트에 따라 시야가 넓어짐
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local TrackData = require(ReplicatedStorage:WaitForChild("TrackData"))
local Augments = require(ReplicatedStorage:WaitForChild("Augments"))
local KartPhysics = require(ReplicatedStorage:WaitForChild("KartPhysics"))
local remote = ReplicatedStorage:WaitForChild("RaceRemote")
local karts = workspace:WaitForChild("Karts")
local hazards = workspace:WaitForChild("Hazards")
local trackModel = workspace:WaitForChild("Track")

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { trackModel:WaitForChild("Road") }
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include
wallParams.FilterDescendantsInstances = { trackModel:WaitForChild("Walls") }

local UP = Vector3.yAxis
local function now() return workspace:GetServerTimeNow() end
local function toast(msg) player:SetAttribute("Toast", msg .. "|" .. os.clock()) end -- RaceUI가 띄움

local controls = nil
task.spawn(function()
	local ok, pm = pcall(function() return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")) end)
	if ok and pm then controls = pm:GetControls() end
end)

-- ===== 상태 =====
local kart: Model? = nil
local root: BasePart? = nil
local st = nil
local stats = Augments.Compute("")
local idxHint = nil
local offTrackTime = 0
local camCF = nil
local fov = 70
local shake = 0
local lagTimer = 5
local skillReady = { Nitro = 0, Jump = 0, Horn = 0 }
local SKILL_CD = { Nitro = 10, Jump = 4, Horn = 8 }
local sparks = {}

local doSkill, doRespawn -- (아래에서 채움)

-- ===== 입력 =====
local keys = {}
local touch = { left = false, right = false, brake = false, drift = false }
local padSteer, padGas, padBrake = 0, 0, 0
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end -- 채팅 칠 때는 무시
	if input.KeyCode ~= Enum.KeyCode.Unknown then keys[input.KeyCode] = true end
	if not kart then return end
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonY then
		doSkill()
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonSelect then
		doRespawn()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode ~= Enum.KeyCode.Unknown then keys[input.KeyCode] = nil end
end)
UserInputService.InputChanged:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Thumbstick1 then
		padSteer = math.abs(input.Position.X) > 0.15 and input.Position.X or 0
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		padGas = input.Position.Z
	elseif input.KeyCode == Enum.KeyCode.ButtonL2 then
		padBrake = input.Position.Z
	end
end)
local function readInput()
	local k = keys
	local K = Enum.KeyCode
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local throttle = 0
	if k[K.W] or k[K.Up] or padGas > 0.2 then throttle += 1 end
	if k[K.S] or k[K.Down] or padBrake > 0.2 or touch.brake then throttle -= 1 end
	if isTouch and not touch.brake then throttle = 1 end -- 폰은 자동 가속
	local steer = padSteer
	if k[K.A] or k[K.Left] or touch.left then steer -= 1 end
	if k[K.D] or k[K.Right] or touch.right then steer += 1 end
	steer = math.clamp(steer, -1, 1)
	local drift = (k[K.Space] or k[K.LeftShift] or k[K.ButtonB] or k[K.ButtonR1] or touch.drift) and true or false
	return { throttle = math.clamp(throttle, -1, 1), steer = steer, drift = drift }
end

-- ===== 폰 버튼 =====
local gui = Instance.new("ScreenGui")
gui.Name = "KartControls"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local function button(text, pos, size, color, onDown, onUp)
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.25
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.FontFace = FONT
	b.AutoButtonColor = false
	b.Parent = gui
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", b)
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Transparency = 0.3
	local pad = Instance.new("UIPadding", b)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0.2, 0), UDim.new(0.2, 0), UDim.new(0.2, 0), UDim.new(0.2, 0)
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundTransparency = 0
			onDown()
		end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			b.BackgroundTransparency = 0.25
			if onUp then onUp() end
		end
	end)
	return b
end
button("◀", UDim2.new(0, 90, 1, -110), 120, Color3.fromRGB(40, 40, 50), function() touch.left = true end, function() touch.left = false end)
button("▶", UDim2.new(0, 230, 1, -110), 120, Color3.fromRGB(40, 40, 50), function() touch.right = true end, function() touch.right = false end)
button("드리프트", UDim2.new(1, -100, 1, -120), 130, Color3.fromRGB(255, 120, 30), function() touch.drift = true end, function() touch.drift = false end)
button("브레이크", UDim2.new(1, -230, 1, -70), 86, Color3.fromRGB(200, 50, 60), function() touch.brake = true end, function() touch.brake = false end)
local skillBtn = button("스킬", UDim2.new(1, -220, 1, -190), 86, Color3.fromRGB(140, 80, 230), function() doSkill() end)
button("🔄", UDim2.new(1, -60, 0, 150), 56, Color3.fromRGB(60, 60, 70), function() doRespawn() end)

-- ===== 붙기 · 떨어지기 =====
local function setSparks(color)
	for _, pe in ipairs(sparks) do
		if color then
			pe.Color = ColorSequence.new(color)
			pe.Enabled = true
		else
			pe.Enabled = false
		end
	end
end
local function makeSparks()
	table.clear(sparks)
	if not kart then return end
	for _, w in ipairs(kart:GetChildren()) do
		if w.Name == "Wheel" and root and root.CFrame:PointToObjectSpace(w.Position).Z > 0 then
			local a = Instance.new("Attachment"); a.Name = "SparkAtt"; a.Parent = w
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			pe.Size = NumberSequence.new(0.6, 0)
			pe.Lifetime = NumberRange.new(0.15, 0.35)
			pe.Rate = 60
			pe.Speed = NumberRange.new(6, 12)
			pe.SpreadAngle = Vector2.new(40, 40)
			pe.LightEmission = 1
			pe.Enabled = false
			pe.Parent = a
			table.insert(sparks, pe)
		end
	end
end

local function attach(k)
	if kart then return end
	local r = k.PrimaryPart or k:WaitForChild("Chassis", 5)
	if not r then return end
	kart, root = k, r
	st = KartPhysics.NewState(r.CFrame)
	st.grounded = true
	stats = Augments.Compute(player:GetAttribute("Augments"))
	idxHint = nil
	offTrackTime = 0
	camCF = nil
	makeSparks()
	if controls then controls:Disable() end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) end
	camera.CameraType = Enum.CameraType.Scriptable
	gui.Enabled = UserInputService.TouchEnabled
	remote:FireServer("Ready")
end
local function detach()
	kart, root, st = nil, nil, nil
	table.clear(sparks)
	gui.Enabled = false
	if controls then controls:Enable() end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
end
local function check(k)
	if k:GetAttribute("OwnerUserId") == player.UserId then
		task.defer(attach, k)
	end
end
karts.ChildAdded:Connect(function(k)
	if k:GetAttribute("OwnerUserId") then check(k) else
		k:GetAttributeChangedSignal("OwnerUserId"):Once(function() check(k) end)
	end
end)
karts.ChildRemoved:Connect(function(k) if k == kart then detach() end end)
for _, k in ipairs(karts:GetChildren()) do check(k) end
player:GetAttributeChangedSignal("Augments"):Connect(function()
	stats = Augments.Compute(player:GetAttribute("Augments"))
	skillBtn.Visible = stats.Flags.Nitro or stats.Flags.Jump or stats.Flags.Horn or false
end)
skillBtn.Visible = false
player.CharacterAdded:Connect(function() if kart and not kart.Parent then detach() end end)

-- ===== 스킬 · 복귀 =====
doSkill = function()
	if not st or ReplicatedStorage:GetAttribute("RaceState") ~= "Racing" or now() < (ReplicatedStorage:GetAttribute("GoTime") or 0) then return end
	local t = os.clock()
	local used = false
	if stats.Flags.Nitro and t >= skillReady.Nitro then
		skillReady.Nitro = t + SKILL_CD.Nitro
		st.boost = math.max(st.boost, 2.5 * stats.BoostTime)
		toast("🔥 니트로 (불법)")
		used = true
	end
	if stats.Flags.Jump and t >= skillReady.Jump and st.grounded then
		skillReady.Jump = t + SKILL_CD.Jump
		st.vy = 52
		st.grounded = false
		used = true
	end
	if stats.Flags.Horn and t >= skillReady.Horn then
		skillReady.Horn = t + SKILL_CD.Horn
		remote:FireServer("Horn")
		toast("📢 빠아아아앙")
		used = true
	end
	if not used and (stats.Flags.Nitro or stats.Flags.Jump or stats.Flags.Horn) then toast("⏳ 쿨타임임 ㅋ") end
end
local function respawn()
	if not st then return end
	local idx = TrackData.Nearest(st.pos, idxHint, 30, 30)
	local cf = TrackData.Frame(idx) * CFrame.new(0, 3, 0)
	local keepBoost = st.boost
	st = KartPhysics.NewState(cf)
	st.boost = keepBoost
	idxHint = idx
	offTrackTime = 0
end
doRespawn = function()
	if st then
		respawn()
		toast("🔄 트랙으로 슝")
	end
end

-- ===== 매 프레임 =====
RunService:BindToRenderStep("KartDrive", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if not kart or not root or not root.Parent or not st then
		if kart and (not root or not root.Parent) then detach() end
		return
	end
	dt = math.min(dt, 1 / 20)
	local raceState = ReplicatedStorage:GetAttribute("RaceState")
	local canDrive = (raceState == "Racing" or raceState == "Results") and now() >= (ReplicatedStorage:GetAttribute("GoTime") or 0)
	local input = canDrive and readInput() or { throttle = 0, steer = 0, drift = false }
	if now() < (kart:GetAttribute("ConfusedUntil") or 0) then input.steer = -input.steer end

	-- 추가 속도 (따라쟁이 · 인생 2회차)
	local mul = 1
	if stats.Flags.Slipstream then
		local fwd = KartPhysics.Forward(st.yaw)
		for _, o in ipairs(karts:GetChildren()) do
			local op = o ~= kart and o.PrimaryPart
			if op then
				local d = op.Position - st.pos
				if d.Magnitude < 45 and d.Magnitude > 3 and fwd:Dot(d.Unit) > 0.85 then mul *= 1.15 break end
			end
		end
	end
	if stats.Flags.Comeback then
		local racers = ReplicatedStorage:GetAttribute("Racers") or 1
		if racers > 1 and player:GetAttribute("Place") == racers then mul *= 1.22 end
	end

	local ev = KartPhysics.Step(st, input, { stats = stats, groundParams = groundParams, wallParams = wallParams, dt = dt, maxMul = mul })

	-- 다른 카트랑 부딪힘
	local myScale = stats.Scale
	for _, o in ipairs(karts:GetChildren()) do
		local op = o ~= kart and o.PrimaryPart
		if op then
			local d = (st.pos - op.Position) * Vector3.new(1, 0, 1)
			local oScale = o:GetAttribute("Scale") or 1
			local minD = 3.4 * (myScale + oScale)
			if d.Magnitude < minD and math.abs(st.pos.Y - op.Position.Y) < 4 * (myScale + oScale) then
				local dir = d.Magnitude > 0.05 and d.Unit or KartPhysics.Forward(st.yaw + math.pi / 2)
				local push = (minD - d.Magnitude) * math.clamp(stats.Bump * (o:GetAttribute("BumpOthers") or 1), 0, 4)
				st.pos += dir * math.min(push, 6)
				if push > 2 and st.spin <= 0 and (o:GetAttribute("BumpOthers") or 1) >= 2 and stats.Bump > 0.5 then
					st.spin = 0.6
					toast("💥 들이받힘 ㅋㅋ")
				end
				shake = math.max(shake, math.min(push * 0.15, 0.6))
			end
		end
	end
	-- 바나나
	for _, h in ipairs(hazards:GetChildren()) do
		if h:GetAttribute("Banana") and (h.Position - st.pos).Magnitude < 3 + 2 * myScale then
			local mine = h:GetAttribute("Owner") == kart:GetAttribute("Racer")
			if not mine or now() - (h:GetAttribute("Born") or 0) > 1.5 then
				if st.spin <= 0 then
					st.spin = 1.1
					toast("🍌 바나나 밟음 ㅋㅋㅋ")
				end
				remote:FireServer("HitBanana", h)
				h.Transparency = 1
				h:SetAttribute("Banana", nil)
			end
		end
	end
	-- 와이파이 렉
	if stats.Flags.Lag and canDrive then
		lagTimer -= dt
		if lagTimer <= 0 then
			lagTimer = 4 + math.random() * 4
			local fwd = KartPhysics.Forward(st.yaw)
			local jump = 14
			local hit = workspace:Raycast(st.pos + UP * 1.5, fwd * jump, wallParams)
			if not hit then
				st.pos += fwd * jump
				toast("📶 렉 걸림 ㅋㅋ (이득)")
			end
		end
	end

	-- 트랙 밖 · 떨어짐 → 자동 복귀
	idxHint = TrackData.Nearest(st.pos, idxHint, 15, 45)
	local center = TrackData.Points[idxHint]
	local off = ((st.pos - center) * Vector3.new(1, 0, 1)).Magnitude > TrackData.Width / 2 + 10 or st.pos.Y < center.Y - 8
	offTrackTime = off and offTrackTime + dt or 0
	if ev.fell or offTrackTime > 2 then
		respawn()
		toast("🔄 트랙 밖이라 슝")
	end

	-- 이벤트 연출
	if ev.boosted == "orange" then toast("🔥 드리프트 부스트!!") end
	if ev.landed and ev.landed > 30 then shake = math.max(shake, 0.5) end
	if ev.wall and ev.wall > 0.5 and st.speed > 20 then shake = math.max(shake, 0.4) end
	if st.drift ~= 0 then
		setSparks(st.driftCharge >= 1.6 and Color3.fromRGB(255, 140, 30) or st.driftCharge >= 0.8 and Color3.fromRGB(80, 170, 255) or Color3.fromRGB(240, 240, 240))
	else
		setSparks(nil)
	end
	for _, ex in ipairs(kart:GetChildren()) do
		if ex.Name == "Exhaust" then
			local fire = ex:FindFirstChild("BoostFire", true)
			if fire then fire.Enabled = st.boost > 0 end
		end
	end

	-- 카트 놓기
	local cf = KartPhysics.Frame(st)
	root.CFrame = cf
	if not root.Anchored then
		root.AssemblyLinearVelocity = KartPhysics.Forward(st.yaw) * st.speed + UP * st.vy
		root.AssemblyAngularVelocity = Vector3.zero
		local vf = root:FindFirstChild("AntiGravity")
		if vf then vf.Force = Vector3.new(0, root.AssemblyMass * workspace.Gravity, 0) end
	end

	-- 카메라
	local scale = stats.Scale
	local look = KartPhysics.Forward(st.yaw + st.visYaw * 0.35)
	local camPos = st.pos - look * (13 + 6 * scale) + UP * (5 + 2.4 * scale)
	local focus = st.pos + look * 10 + UP * (1.5 * scale)
	local target = CFrame.lookAt(camPos, focus)
	camCF = camCF and camCF:Lerp(target, 1 - math.exp(-10 * dt)) or target
	shake = math.max(0, shake - dt * 1.8)
	local sh = shake > 0 and CFrame.Angles((math.random() - 0.5) * shake * 0.08, (math.random() - 0.5) * shake * 0.08, 0) or CFrame.identity
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = camCF * sh
	local speedRatio = math.clamp(st.speed / stats.MaxSpeed, 0, 1.5)
	fov += ((66 + speedRatio * 14 + (st.boost > 0 and 8 or 0)) - fov) * (1 - math.exp(-5 * dt))
	camera.FieldOfView = fov

	-- 스킬 버튼 쿨타임 표시
	if skillBtn.Visible then
		local t = os.clock()
		local wait = math.huge
		for name, at in pairs(skillReady) do
			if stats.Flags[name] then wait = math.min(wait, math.max(0, at - t)) end
		end
		skillBtn.Text = wait > 0 and wait < math.huge and tostring(math.ceil(wait)) or "스킬"
	end
	player:SetAttribute("Speed", math.floor(math.abs(st.speed) * 1.6))
	player:SetAttribute("DriftCharge", st.drift ~= 0 and st.driftCharge or 0)
	player:SetAttribute("Boosting", st.boost > 0)
end)

-- 경적 소리 연출 (누가 빵 했는지)
remote.OnClientEvent:Connect(function(kind, data)
	if kind == "Horn" and st and data and data.Position and (data.Position - st.pos).Magnitude < 60 and data.Name ~= (kart and kart:GetAttribute("Racer")) then
		toast("📢 " .. tostring(data.Name) .. ": 빠아앙!! (핸들 반대됨)")
		shake = math.max(shake, 0.4)
	end
end)
