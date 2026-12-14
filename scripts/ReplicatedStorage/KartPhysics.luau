-- 🏎️ 카트 물리 (아케이드): 내 화면(KartController)과 서버 봇(RaceService)이 같이 씀
--   물리 엔진 대신 직접 계산: 바닥은 아래로 레이캐스트, 벽은 앞으로 레이캐스트
--   도로 파트 속성: Surface = "Road" | "Grass" | "Boost" | "Ramp"  /  벽 = Track.Walls 폴더
local KartPhysics = {}

local UP = Vector3.yAxis
local RIDE = 1.7 -- 바닥에서 카트 중심까지 (크기 배수 곱함)

function KartPhysics.NewState(cf: CFrame)
	local look = cf.LookVector
	return {
		pos = cf.Position,
		yaw = math.atan2(-look.X, -look.Z),
		speed = 0,
		vy = 0,
		grounded = false,
		normal = UP,
		surface = "Road",
		drift = 0,          -- -1 / 0 / 1
		driftCharge = 0,
		boost = 0,          -- 남은 부스트 시간
		spin = 0,           -- 남은 빙글빙글 시간
		spinAngle = 0,
		onRamp = false,
		airTime = 0,
		visYaw = 0,         -- 드리프트할 때 차체만 살짝 돌아감
	}
end

local function forwardOf(yaw)
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end
KartPhysics.Forward = forwardOf

local function approach(v, target, rate)
	if v < target then return math.min(v + rate, target) end
	return math.max(v - rate, target)
end

-- input = { throttle = -1..1, steer = -1..1(오른쪽 +), drift = bool }
-- ctx = { stats, groundParams, wallParams, dt, maxMul (추가 속도 배수) }
-- 반환: 이벤트 표 { boosted = "blue"|"orange"|"pad", landed = 세기, wall = true, fell = true }
function KartPhysics.Step(st, input, ctx)
	local s = ctx.stats
	local dt = ctx.dt
	local ev = {}
	local scale = s.Scale
	local throttle, steer = input.throttle or 0, input.steer or 0

	-- 빙글빙글 (바나나·충돌)
	if st.spin > 0 then
		st.spin -= dt
		st.spinAngle += dt * 14
		throttle, steer = 0, 0
		st.speed *= math.exp(-2.2 * dt)
		st.drift = 0
		st.driftCharge = 0
	else
		st.spinAngle = 0
	end

	-- 최고 속도 계산
	local maxSpeed = s.MaxSpeed * (ctx.maxMul or 1)
	if st.surface == "Grass" then maxSpeed *= s.Offroad end
	if st.boost > 0 then
		st.boost -= dt
		maxSpeed = s.MaxSpeed * s.BoostPower * (ctx.maxMul or 1)
		st.speed = approach(st.speed, maxSpeed, 160 * dt)
	end

	-- 가속 · 브레이크 · 후진
	if st.boost <= 0 then
		if throttle > 0.05 then
			if st.speed < 0 then
				st.speed = approach(st.speed, 0, s.Brake * dt)
			elseif st.speed < maxSpeed * throttle then
				st.speed = approach(st.speed, maxSpeed * throttle, s.Accel * dt * (st.grounded and 1 or 0.3))
			else
				st.speed = approach(st.speed, maxSpeed * throttle, 55 * dt)
			end
		elseif throttle < -0.05 then
			if st.speed > 1 then
				st.speed = approach(st.speed, 0, s.Brake * dt)
			else
				st.speed = approach(st.speed, -s.Reverse, (s.Accel * 0.8) * dt)
			end
		else
			st.speed = approach(st.speed, 0, 16 * dt)
		end
		if st.speed > maxSpeed then st.speed = approach(st.speed, maxSpeed, 60 * dt) end
	end

	-- 드리프트 (꾹 누르고 꺾기 → 떼면 부스트)
	if st.grounded and input.drift and st.drift == 0 and math.abs(steer) > 0.3 and st.speed > 35 then
		st.drift = steer > 0 and 1 or -1
		st.driftCharge = 0
	end
	if st.drift ~= 0 and (not input.drift or st.speed < 25) then
		if st.driftCharge >= 1.6 then
			st.boost = math.max(st.boost, 1.1 * s.BoostTime) ev.boosted = "orange"
		elseif st.driftCharge >= 0.8 then
			st.boost = math.max(st.boost, 0.55 * s.BoostTime) ev.boosted = "blue"
		end
		st.drift, st.driftCharge = 0, 0
	end

	-- 회전
	local speedFactor = math.clamp(math.abs(st.speed) / 28, 0, 1) * (st.speed >= 0 and 1 or -1)
	local turn
	if st.drift ~= 0 then
		-- 드리프트 방향으로 계속 돌고, 핸들로 세기만 조절
		local amount = 0.65 + 0.55 * math.clamp(steer * st.drift, -1, 1)
		turn = -st.drift * amount * s.Turn * s.DriftTurn
		if st.grounded then st.driftCharge += dt * s.DriftCharge * (0.6 + 0.4 * math.abs(steer)) end
	else
		turn = -steer * s.Turn * speedFactor
	end
	if not st.grounded then turn *= 0.35 end
	st.yaw += turn * dt
	st.visYaw = approach(st.visYaw, st.drift * 0.38, 3 * dt)

	-- 이동 (드리프트 중엔 바깥으로 살짝 미끄러짐)
	local fwd = forwardOf(st.yaw)
	local right = fwd:Cross(UP)
	local vel = fwd * st.speed + right * (st.drift * st.speed * 0.12)
	local move = vel * dt

	-- 벽
	if move.Magnitude > 1e-3 and ctx.wallParams then
		local origin = st.pos + UP * (1.2 * scale)
		local dir = move.Unit * (move.Magnitude + 2.4 * scale)
		local hit = workspace:Raycast(origin, dir, ctx.wallParams)
		if hit then
			local n = Vector3.new(hit.Normal.X, 0, hit.Normal.Z)
			if n.Magnitude > 0.1 then
				n = n.Unit
				local slide = vel - n * vel:Dot(n)
				local into = -vel:Dot(n) / math.max(vel.Magnitude, 1) -- 정면일수록 1
				st.speed = slide:Dot(fwd) * (1 - into * (1 - s.WallKeep))
				if slide.Magnitude > 5 then -- 벽 따라 방향도 살짝 틀어줌
					local targetYaw = math.atan2(-slide.X, -slide.Z)
					local d = (targetYaw - st.yaw + math.pi) % (2 * math.pi) - math.pi
					st.yaw += d * 0.25
				end
				move = slide * dt + n * 0.3
				ev.wall = into
			end
		end
	end
	local newPos = st.pos + move

	-- 바닥
	local ride = RIDE * scale
	local castFrom = newPos + UP * (3 + ride)
	local castLen = 8 + ride + math.max(0, -st.vy * dt)
	local hit = workspace:Raycast(castFrom, -UP * castLen, ctx.groundParams)
	local groundY = hit and (hit.Position.Y + ride)
	local wasGrounded = st.grounded
	if hit and st.grounded and newPos.Y - groundY < 2.4 then
		-- 땅에 붙어서 달림 (언덕 따라)
		local ny = groundY
		st.vy = math.clamp((ny - st.pos.Y) / math.max(dt, 1e-3), -80, 80)
		newPos = Vector3.new(newPos.X, ny, newPos.Z)
		st.normal = st.normal:Lerp(hit.Normal, math.min(1, 12 * dt))
		st.surface = hit.Instance:GetAttribute("Surface") or "Road"
		st.onRamp = st.surface == "Ramp"
		st.airTime = 0
	else
		-- 공중
		if wasGrounded then
			-- 점프대 끝 → 날아오름
			if st.onRamp then st.vy = math.max(st.vy, 42) * s.RampPower end
			st.grounded = false
		end
		st.vy -= s.Gravity * dt
		newPos = Vector3.new(newPos.X, st.pos.Y + st.vy * dt, newPos.Z)
		st.airTime += dt
		st.normal = st.normal:Lerp(UP, math.min(1, 3 * dt))
		if hit and newPos.Y <= groundY and st.vy <= 0 then
			ev.landed = -st.vy
			newPos = Vector3.new(newPos.X, groundY, newPos.Z)
			st.vy = 0
			st.grounded = true
			st.surface = hit.Instance:GetAttribute("Surface") or "Road"
		end
	end
	if not wasGrounded and not st.grounded and hit and math.abs(newPos.Y - groundY) < 0.05 then st.grounded = true end
	-- 부스트 패드
	if st.grounded and st.surface == "Boost" and st.boost < 0.9 * s.BoostTime then
		st.boost = 0.9 * s.BoostTime
		ev.boosted = "pad"
	end
	st.pos = newPos
	if st.pos.Y < -40 then ev.fell = true end
	return ev
end

-- 차체 CFrame (바닥 기울기 + 드리프트 · 빙글 연출 포함)
function KartPhysics.Frame(st)
	local up = st.normal.Magnitude > 0.1 and st.normal.Unit or UP
	local look = forwardOf(st.yaw + st.visYaw + st.spinAngle)
	look = (look - up * look:Dot(up))
	if look.Magnitude < 1e-3 then look = forwardOf(st.yaw) end
	look = look.Unit
	local right = look:Cross(up).Unit
	return CFrame.fromMatrix(st.pos, right, up, -look)
end

return KartPhysics
