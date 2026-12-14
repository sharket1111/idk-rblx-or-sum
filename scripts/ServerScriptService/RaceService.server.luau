-- 🏁 레이스 진행 (서버)
--   로비(대기) → 출발선(실버 증강 고르기) → 3·2·1 → 레이스(바퀴마다 골드·프리즘 증강) → 결과 → 로비
--   플레이어 카트: 서버가 만들고 앉힌 뒤 네트워크 소유권을 넘김 → 움직임은 그 사람 화면(KartController)이 계산
--   봇 카트: 서버가 KartPhysics로 직접 몰아줌 (사람이 적으면 채움)
--   상태는 ReplicatedStorage 속성으로 알림: RaceState, StateEndsAt, GoTime, Racers
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")

local TrackData = require(ReplicatedStorage:WaitForChild("TrackData"))
local Augments = require(ReplicatedStorage:WaitForChild("Augments"))
local KartPhysics = require(ReplicatedStorage:WaitForChild("KartPhysics"))
local KartBuilder = require(script.Parent:WaitForChild("KartBuilder"))

local LOBBY_TIME = 15
local PICK_TIME = 12        -- 출발 전 증강 고르기
local LAP_PICK_TIME = 9     -- 달리면서 증강 고르기
local FINISH_GRACE = 35     -- 1등 들어오고 기다리는 시간
local MAX_RACE = 360
local MAX_RACERS = 8
local MIN_RACERS = 5        -- 이보다 적으면 봇으로 채움
local N = TrackData.Count
local LAPS = TrackData.Laps

-- ===== 준비 =====
pcall(function() PhysicsService:RegisterCollisionGroup("Kart") end)
PhysicsService:CollisionGroupSetCollidable("Kart", "Default", false)
PhysicsService:CollisionGroupSetCollidable("Kart", "Kart", false)

local remote = Instance.new("RemoteEvent")
remote.Name = "RaceRemote"
remote.Parent = ReplicatedStorage

local karts = workspace:WaitForChild("Karts")
local hazards = workspace:WaitForChild("Hazards")
local trackModel = workspace:WaitForChild("Track")
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { trackModel:WaitForChild("Road") }
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include
wallParams.FilterDescendantsInstances = { trackModel:WaitForChild("Walls") }

local statusLabel = workspace:WaitForChild("Lobby"):WaitForChild("StatusBoard"):FindFirstChildWhichIsA("SurfaceGui", true)
statusLabel = statusLabel and statusLabel:FindFirstChild("Status")

local function now() return workspace:GetServerTimeNow() end
local function setState(state, endsAt)
	ReplicatedStorage:SetAttribute("RaceState", state)
	ReplicatedStorage:SetAttribute("StateEndsAt", endsAt or 0)
end
setState("Lobby", 0)

-- ===== R6 몸에 내 아바타 옷·색 입히기 =====
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid")
		task.spawn(function()
			local ok, desc = pcall(function() return Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1)) end)
			if ok and desc and hum.Parent then pcall(function() hum:ApplyDescription(desc) end) end
		end)
	end)
end)

-- ===== 레이서 =====
local racers = {} -- { kind, player?, name, kart, seat, augments, lap, idx, maxIdx, finished, finishTime, place, bot? }
local raceGo = 0
local BOT_NAMES = { "김철수봇", "엄마차타고옴", "드리프트못함", "nooob123", "파워J", "배고픈곰", "와이파이도둑", "고양이집사", "직진만함", "브레이크고장", "숙제안함", "치킨먹고싶다" }

local function racerOf(player)
	for _, r in ipairs(racers) do if r.player == player then return r end end
	return nil
end
local function humans()
	local n = 0
	for _, r in ipairs(racers) do if r.kind == "player" and r.player.Parent then n += 1 end end
	return n
end
local function kartPos(r)
	return r.kart and r.kart.PrimaryPart and r.kart.PrimaryPart.Position
end
local function progress(r)
	if r.finished then return math.huge end
	local idx = r.idx
	local lap = r.lap
	if lap == 0 and idx > N / 2 then return idx - N end
	return math.max(lap - 1, 0) * N + idx
end

-- 증강 적용 (능력치·크기)
local function applyAugments(r)
	local stats = Augments.Compute(r.augments)
	if r.player then r.player:SetAttribute("Augments", r.augments) end
	if r.kart then
		r.kart:SetAttribute("Augments", r.augments)
		r.kart:SetAttribute("Scale", stats.Scale)
		r.kart:SetAttribute("BumpOthers", stats.BumpOthers)
		-- 크기 바꾸기 (거대화 · 개미화)
		local cur = r.kart:GetAttribute("AppliedScale") or 1
		if math.abs(cur - stats.Scale) > 0.01 then
			r.kart:SetAttribute("AppliedScale", stats.Scale)
			pcall(function() r.kart:ScaleTo(stats.Scale) end)
			local char = r.player and r.player.Character
			if char then
				pcall(function() char:ScaleTo(stats.Scale) end)
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum and r.seat then
					task.defer(function()
						r.seat:Sit(hum)
						local root = r.kart.PrimaryPart
						if root and not root.Anchored and r.player.Parent then pcall(function() root:SetNetworkOwner(r.player) end) end
					end)
				end
			end
		end
	end
	if r.bot then r.bot.stats = stats end
end

local function giveAugment(r, id)
	if not Augments.ById[id] then return end
	r.augments = (r.augments == "" and id) or (r.augments .. "," .. id)
	if id == "Gambler" then
		for _, extra in ipairs(Augments.Roll(nil, r.augments, 2)) do
			r.augments = r.augments .. "," .. extra
		end
	end
	applyAugments(r)
end

-- 증강 제안 (3장)
local function offer(r, pickNo, deadline)
	local tier = Augments.TierForPick[pickNo]
	local choices = Augments.Roll(tier, r.augments, 3)
	r.offer = { choices = choices, deadline = deadline, pickNo = pickNo }
	if r.kind == "player" then
		remote:FireClient(r.player, "Offer", { Tier = tier, Choices = choices, Deadline = deadline, PickNo = pickNo })
	else
		-- 봇은 대충 고름
		task.delay(math.random(1, 4), function()
			if r.offer and r.offer.pickNo == pickNo and #choices > 0 then
				r.offer = nil
				giveAugment(r, choices[math.random(1, #choices)])
			end
		end)
	end
end
local function resolveOffers(force)
	for _, r in ipairs(racers) do
		if r.offer and (force or now() >= r.offer.deadline) then
			local o = r.offer
			r.offer = nil
			if #o.choices > 0 then
				giveAugment(r, o.choices[math.random(1, #o.choices)])
				if r.kind == "player" then remote:FireClient(r.player, "Picked", { Id = r.augments:match("[^,]+$"), Auto = true }) end
			end
		end
	end
end

-- 카트 만들기
local function gridCFrame(slot)
	local row, col = math.floor((slot - 1) / 2), (slot - 1) % 2
	return TrackData.Frame(N - 2 - row * 2) * CFrame.new(col == 0 and -9 or 9, 2.2, 0), TrackData.Wrap(N - 2 - row * 2)
end
local function spawnKart(r, slot)
	local cf, idx = gridCFrame(slot)
	local kart, seat = KartBuilder.Build(cf, { Name = r.name, Number = slot })
	r.kart, r.seat, r.idx, r.maxIdx = kart, seat, idx, 0
	kart:SetAttribute("Racer", r.name)
	if r.player then kart:SetAttribute("OwnerUserId", r.player.UserId) end
	kart.Parent = karts
	if r.kind == "player" then
		local char = r.player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			for _, p in ipairs(char:GetDescendants()) do if p:IsA("BasePart") then p.CollisionGroup = "Kart" end end
			char:PivotTo(seat.CFrame * CFrame.new(0, 3, 0))
			seat:Sit(hum)
		end
		-- 고정해 둠 → 그 사람 화면(KartController)이 Ready 보내면 풀고 소유권 넘김 (안 그러면 떨어짐)
		for _, p in ipairs(kart:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = p == kart.PrimaryPart end end
	else
		KartBuilder.AddBotDriver(kart, seat, Color3.fromHSV(math.random(), 0.6, 0.9))
		for _, p in ipairs(kart:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
		r.bot = {
			state = KartPhysics.NewState(cf),
			stats = Augments.Compute(""),
			skill = 0.86 + math.random() * 0.1,
			lane = (math.random() - 0.5) * 18,
			laneT = 0,
			confusedUntil = 0,
		}
		r.bot.state.grounded = true
	end
	applyAugments(r)
end

local function cleanup()
	for _, r in ipairs(racers) do
		if r.kart then r.kart:Destroy() end
		if r.player then
			r.player:SetAttribute("Augments", "")
			r.player:SetAttribute("Place", nil)
			r.player:SetAttribute("Lap", nil)
			r.player:SetAttribute("Racing", false)
		end
	end
	table.clear(racers)
	hazards:ClearAllChildren()
	ReplicatedStorage:SetAttribute("Racers", 0)
end

-- 순위 계산
local function rank()
	local list = table.clone(racers)
	table.sort(list, function(a, b)
		if a.finished and b.finished then return a.finishTime < b.finishTime end
		return progress(a) > progress(b)
	end)
	for i, r in ipairs(list) do
		r.place = i
		if r.player then
			r.player:SetAttribute("Place", i)
			r.player:SetAttribute("Lap", math.clamp(r.lap, 1, LAPS))
		end
		if r.kart then r.kart:SetAttribute("Place", i) end
	end
	ReplicatedStorage:SetAttribute("Racers", #list)
	return list
end

-- 진행 상황 (바퀴 세기)
local function updateProgress(r)
	if r.finished then return end
	local pos = kartPos(r)
	if not pos then return end
	local prev = r.idx
	local idx = TrackData.Nearest(pos, prev, 15, 45)
	r.idx = idx
	if r.lap >= 1 then r.maxIdx = math.max(r.maxIdx, idx) end
	-- 출발선 넘음 (끝 → 처음)
	if prev > N * 0.8 and idx < N * 0.2 then
		if r.lap == 0 or r.maxIdx > N * 0.6 then
			r.lap += 1
			r.maxIdx = 0
			if r.lap > LAPS then
				r.finished = true
				r.finishTime = now() - raceGo
				rank()
				if r.player then remote:FireAllClients("Finished", { Name = r.name, Place = r.place, Time = r.finishTime, UserId = r.player.UserId }) end
			elseif r.lap >= 2 then
				offer(r, r.lap, now() + LAP_PICK_TIME)
				if r.player then remote:FireClient(r.player, "Lap", { Lap = r.lap }) end
			end
		end
	elseif prev < N * 0.2 and idx > N * 0.8 and r.lap >= 1 then
		-- 거꾸로 넘어감 (꼼수 방지)
		r.lap -= 1
		r.maxIdx = N
	end
end

-- ===== 봇 운전 =====
local function driveBot(r, dt)
	local b = r.bot
	local st = b.state
	if r.finished then
		-- 다 돌면 천천히 멈춤
		st.speed *= math.exp(-1.2 * dt)
	end
	b.laneT -= dt
	if b.laneT <= 0 then
		b.laneT = math.random(3, 7)
		b.lane = (math.random() - 0.5) * 22
	end
	local look = TrackData.Frame(r.idx + 5) * CFrame.new(b.lane, 0, 0)
	local to = (look.Position - st.pos) * Vector3.new(1, 0, 1)
	local fwd = KartPhysics.Forward(st.yaw)
	local ang = math.atan2(fwd:Cross(to).Y, fwd:Dot(to))
	local steer = math.clamp(-ang * 2.2, -1, 1)
	if now() < b.confusedUntil then steer = -steer end
	-- 고무줄: 사람보다 너무 앞서면 살살, 뒤처지면 힘내기
	local best = -math.huge
	for _, o in ipairs(racers) do if o.kind == "player" then best = math.max(best, progress(o)) end end
	local mul = b.skill
	if best > -math.huge then
		local diff = progress(r) - best
		if diff > N * 0.15 then mul *= 0.9 elseif diff < -N * 0.15 then mul *= 1.1 end
	end
	if b.stats.Flags.Comeback and r.place == #racers then mul *= 1.22 end
	-- 앞에 급커브면 살짝 감속
	local f1, f2 = TrackData.Forward(r.idx + 3), TrackData.Forward(r.idx + 10)
	local bendAhead = math.acos(math.clamp(f1:Dot(f2), -1, 1))
	local throttle = r.finished and 0 or ((bendAhead > 0.75 and st.speed > 60) and 0.3 or 1)
	local ev = KartPhysics.Step(st, { throttle = throttle, steer = steer, drift = false }, {
		stats = b.stats, groundParams = groundParams, wallParams = wallParams, dt = dt, maxMul = mul,
	})
	if ev.fell then
		b.state = KartPhysics.NewState(TrackData.Frame(r.idx) * CFrame.new(0, 3, 0))
	end
	-- 바나나 밟기
	for _, h in ipairs(hazards:GetChildren()) do
		if h:GetAttribute("Banana") and h:GetAttribute("Owner") ~= r.name and (h.Position - st.pos).Magnitude < 4.5 then
			st.spin = 1.1
			h:Destroy()
		end
	end
	r.kart:PivotTo(KartPhysics.Frame(b.state))
end

-- ===== 바나나 · 경적 =====
local function dropBanana(r)
	local pos = kartPos(r)
	if not pos or #hazards:GetChildren() > 40 then return end
	local look = r.kart.PrimaryPart.CFrame.LookVector
	local at = pos - look * 7 * (r.kart:GetAttribute("Scale") or 1)
	local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), groundParams)
	if not hit then return end
	local b = Instance.new("Part")
	b.Name = "Banana"
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.Size = Vector3.new(2.6, 1, 1)
	b.Color = Color3.fromRGB(255, 225, 40)
	b.Material = Enum.Material.SmoothPlastic
	b.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, math.random() * 6, math.rad(20))
	local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Sphere; m.Parent = b
	b:SetAttribute("Banana", true)
	b:SetAttribute("Owner", r.name)
	b:SetAttribute("Born", now())
	b.Parent = hazards
	task.delay(25, function() if b.Parent then b:Destroy() end end)
end

local skillCooldown = {}
remote.OnServerEvent:Connect(function(player, action, arg)
	local r = racerOf(player)
	if action == "Pick" then
		if r and r.offer and typeof(arg) == "string" and table.find(r.offer.choices, arg) then
			r.offer = nil
			giveAugment(r, arg)
			remote:FireClient(player, "Picked", { Id = arg })
		end
	elseif action == "Horn" then
		if not r or ReplicatedStorage:GetAttribute("RaceState") ~= "Racing" then return end
		local stats = Augments.Compute(r.augments)
		if not stats.Flags.Horn then return end
		if skillCooldown[player] and now() - skillCooldown[player] < 7.5 then return end
		skillCooldown[player] = now()
		local pos = kartPos(r)
		if not pos then return end
		for _, o in ipairs(racers) do
			local op = kartPos(o)
			if o ~= r and op and (op - pos).Magnitude < 50 then
				if o.bot then o.bot.confusedUntil = now() + 2 end
				if o.kart then o.kart:SetAttribute("ConfusedUntil", now() + 2) end
			end
		end
		remote:FireAllClients("Horn", { Name = r.name, Position = pos })
	elseif action == "Ready" then
		if r and r.kart and r.kart.PrimaryPart and r.kart.PrimaryPart.Anchored then
			local root = r.kart.PrimaryPart
			root.Anchored = false
			pcall(function() root:SetNetworkOwner(player) end)
		end
	elseif action == "HitBanana" then
		if typeof(arg) == "Instance" and arg.Parent == hazards then
			local pos = r and kartPos(r)
			if pos and (arg.Position - pos).Magnitude < 15 then arg:Destroy() end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local r = racerOf(player)
	if r then
		if r.kart then r.kart:Destroy() end
		table.remove(racers, table.find(racers, r))
	end
	skillCooldown[player] = nil
end)

-- ===== 레이스 한 판 =====
local function runRace()
	-- 참가자
	local entrants = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if #entrants < MAX_RACERS and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then table.insert(entrants, p) end
	end
	if #entrants == 0 then return end
	local names = table.clone(BOT_NAMES)
	for _, p in ipairs(entrants) do
		table.insert(racers, { kind = "player", player = p, name = p.DisplayName, augments = "", lap = 0, idx = 1, maxIdx = 0, finished = false })
		p:SetAttribute("Racing", true)
	end
	while #racers < math.max(MIN_RACERS, #entrants) and #racers < MAX_RACERS do
		local nm = table.remove(names, math.random(1, #names))
		table.insert(racers, { kind = "bot", name = nm .. " 🤖", augments = "", lap = 0, idx = 1, maxIdx = 0, finished = false })
	end
	-- 출발 칸 섞기
	local order = {}
	for i = 1, #racers do order[i] = i end
	for i = #order, 2, -1 do local j = math.random(1, i) order[i], order[j] = order[j], order[i] end
	for i, r in ipairs(racers) do spawnKart(r, order[i]) end
	rank()

	-- ① 실버 증강 고르기
	local deadline = now() + PICK_TIME
	setState("Grid", deadline)
	for _, r in ipairs(racers) do offer(r, 1, deadline) end
	while now() < deadline do
		local waiting = false
		for _, r in ipairs(racers) do if r.offer and r.kind == "player" then waiting = true end end
		if not waiting then break end
		task.wait(0.2)
	end
	resolveOffers(true)

	-- ② 3 · 2 · 1
	raceGo = now() + 3.5
	ReplicatedStorage:SetAttribute("GoTime", raceGo)
	setState("Countdown", raceGo)
	task.wait(raceGo - now())

	-- ③ 레이스
	setState("Racing", raceGo + MAX_RACE)
	local firstFinish
	local lastRank = 0
	while true do
		local dt = RunService.Heartbeat:Wait()
		local t = now()
		for _, r in ipairs(racers) do
			if r.bot and r.kart and r.kart.Parent then driveBot(r, math.min(dt, 0.1)) end
			updateProgress(r)
			-- 바나나 공장
			if r.kart and not r.finished then
				local stats = r.bot and r.bot.stats or Augments.Compute(r.augments)
				if stats.Flags.Banana and t - (r.lastBanana or 0) > 5 then
					r.lastBanana = t
					dropBanana(r)
				end
			end
		end
		resolveOffers(false)
		if t - lastRank > 0.25 then
			lastRank = t
			local list = rank()
			if not firstFinish then
				for _, r in ipairs(list) do if r.finished then firstFinish = t setState("Racing", t + FINISH_GRACE) break end end
			end
		end
		-- 끝?
		local humansLeft, humansRacing = humans(), 0
		for _, r in ipairs(racers) do if r.kind == "player" and not r.finished then humansRacing += 1 end end
		if humansLeft == 0 or humansRacing == 0 then break end
		if firstFinish and t - firstFinish > FINISH_GRACE then break end
		if t - raceGo > MAX_RACE then break end
	end

	-- ④ 결과
	local list = rank()
	local results = {}
	for i, r in ipairs(list) do
		table.insert(results, { Place = i, Name = r.name, Bot = r.kind == "bot", Time = r.finished and r.finishTime or nil, Augments = r.augments, UserId = r.player and r.player.UserId or 0 })
	end
	remote:FireAllClients("Results", results)
	setState("Results", now() + 10)
	-- 1등 사람은 로비 변기 왕좌 주인 👑
	local winner = list[1]
	if winner and winner.player then ReplicatedStorage:SetAttribute("LastWinner", winner.name) end
	task.wait(10)
	local raced = {}
	for _, r in ipairs(racers) do if r.player and r.player.Parent then table.insert(raced, r.player) end end
	cleanup()
	for _, p in ipairs(raced) do pcall(function() p:LoadCharacter() end) end -- 로비로
end

-- ===== 큰 반복 =====
local function setBoard(textStr)
	if statusLabel then statusLabel.Text = textStr end
end
while true do
	setState("Lobby", 0)
	cleanup()
	setBoard("사람 기다리는 중... 🥱")
	while #Players:GetPlayers() == 0 do task.wait(1) end
	local endsAt = now() + LOBBY_TIME
	setState("Lobby", endsAt)
	while now() < endsAt do
		setBoard(("다음 레이스까지 %d초\n대기 %d명 (모자라면 봇 투입 🤖)"):format(math.ceil(endsAt - now()), #Players:GetPlayers()))
		task.wait(0.5)
	end
	setBoard("레이스 중! 🏎️💨")
	local ok, err = pcall(runRace)
	if not ok then warn("레이스 오류:", err) end
end
