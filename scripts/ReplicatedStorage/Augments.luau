-- 🃏 증강 목록 + 카트 능력치 계산 (서버·클라이언트 같이 씀)
--   랩마다 3장 중 1장: 출발 전 = 실버, 1바퀴 뒤 = 골드, 2바퀴 뒤 = 프리즘
--   stat 함수: 능력치 표(s)를 바꿈 / flag: 특수 능력 (KartController · RaceService가 확인)
local Augments = {}

Augments.Tiers = {
	Silver = { Name = "실버", Color = Color3.fromRGB(196, 206, 220), Order = 1 },
	Gold = { Name = "골드", Color = Color3.fromRGB(255, 200, 70), Order = 2 },
	Prism = { Name = "프리즘", Color = Color3.fromRGB(200, 140, 255), Order = 3 },
}
-- 몇 번째 고르기에 어떤 등급
Augments.TierForPick = { "Silver", "Gold", "Prism" }

-- 기본 능력치
function Augments.BaseStats()
	return {
		MaxSpeed = 92,      -- 최고 속도 (스터드/초)
		Accel = 46,         -- 가속
		Brake = 110,
		Reverse = 32,       -- 후진 최고 속도
		Turn = 2.5,         -- 회전 (라디안/초)
		DriftTurn = 1.35,   -- 드리프트 회전 배수
		DriftCharge = 1,    -- 드리프트 충전 속도
		BoostPower = 1.45,  -- 부스트 때 최고 속도 배수
		BoostTime = 1,      -- 부스트 시간 배수
		Gravity = 150,
		Offroad = 0.5,      -- 풀밭 속도 배수
		WallKeep = 0.45,    -- 벽에 박으면 남는 속도
		RampPower = 1,
		Scale = 1,          -- 카트 크기
		Bump = 1,           -- 남한테 부딪힐 때 내가 밀리는 정도
		BumpOthers = 1,     -- 내가 남을 미는 정도
		Flags = {},
	}
end

Augments.List = {
	-- ===== 실버 =====
	{ Id = "Highway", Tier = "Silver", Icon = "🛣️", Name = "고속도로 체질", Desc = "최고 속도 +12%", Joke = "태어날 때부터 1차선",
		Stat = function(s) s.MaxSpeed *= 1.12 end },
	{ Id = "Caffeine", Tier = "Silver", Icon = "☕", Name = "아아 원샷", Desc = "가속 +35%", Joke = "심장이 먼저 출발함",
		Stat = function(s) s.Accel *= 1.35 end },
	{ Id = "DriftKing", Tier = "Silver", Icon = "🌀", Name = "드리프트 장인", Desc = "드리프트 충전 2배 빠름", Joke = "핸들은 거들 뿐",
		Stat = function(s) s.DriftCharge *= 2 end },
	{ Id = "Grass", Tier = "Silver", Icon = "🐄", Name = "풀밭의 왕", Desc = "풀밭에서 거의 안 느려짐", Joke = "소도 인정한 드라이버",
		Stat = function(s) s.Offroad = 0.9 end },
	{ Id = "Bumper", Tier = "Silver", Icon = "🧱", Name = "에어백 10개", Desc = "벽에 박아도 속도 거의 유지", Joke = "벽이 아파함",
		Stat = function(s) s.WallKeep = 0.92 end },
	{ Id = "Moonwalk", Tier = "Silver", Icon = "🕺", Name = "문워크", Desc = "후진이 전진보다 빠름 (최고 속도 x1.05)", Joke = "왜 뒤로 가는데 1등임?",
		Stat = function(s) s.Reverse = s.MaxSpeed * 1.05 end },
	{ Id = "Handle", Tier = "Silver", Icon = "🎮", Name = "핸들 과민증", Desc = "회전 +35%", Joke = "손목 스냅 미쳤음",
		Stat = function(s) s.Turn *= 1.35 end },
	{ Id = "Ant", Tier = "Silver", Icon = "🐜", Name = "개미화", Desc = "카트 0.6배 · 가속 +25%", Joke = "작아서 안 보임 ㅋ",
		Stat = function(s) s.Scale = 0.6 s.Accel *= 1.25 s.Bump = 1.6 end },
	-- ===== 골드 =====
	{ Id = "Nitro", Tier = "Gold", Icon = "🔥", Name = "불법 개조 니트로", Desc = "스킬 버튼: 2.5초 부스트 (10초마다)", Joke = "경찰한테 비밀",
		Flag = "Nitro" },
	{ Id = "Wings", Tier = "Gold", Icon = "🪽", Name = "날개 달린 카트", Desc = "스킬 버튼: 점프! (4초마다)", Joke = "카트가 날면 비행기 아님?",
		Flag = "Jump" },
	{ Id = "Banana", Tier = "Gold", Icon = "🍌", Name = "바나나 공장장", Desc = "5초마다 뒤에 바나나 떨굼 (밟으면 빙글)", Joke = "원숭이 노조 결성",
		Flag = "Banana" },
	{ Id = "Horn", Tier = "Gold", Icon = "📢", Name = "개빡친 경적", Desc = "스킬 버튼: 주변 사람 2초 동안 핸들 반대로", Joke = "빠아아아앙",
		Flag = "Horn" },
	{ Id = "Moon", Tier = "Gold", Icon = "🌙", Name = "달 중력", Desc = "중력 0.45배 · 점프대 1.6배", Joke = "닐 암스트롱 빙의",
		Stat = function(s) s.Gravity *= 0.45 s.RampPower *= 1.6 end },
	{ Id = "Slipstream", Tier = "Gold", Icon = "🧲", Name = "따라쟁이", Desc = "앞사람이 가까우면 속도 +15%", Joke = "똥꼬에 붙어가기",
		Flag = "Slipstream" },
	{ Id = "BoostAddict", Tier = "Gold", Icon = "💉", Name = "부스터 중독", Desc = "부스트 시간 2배 · 세기 +15%", Joke = "부스트 없이 못 살아",
		Stat = function(s) s.BoostTime *= 2 s.BoostPower *= 1.15 end },
	{ Id = "Comeback", Tier = "Gold", Icon = "🔁", Name = "인생 2회차", Desc = "꼴찌일 때 최고 속도 +22%", Joke = "이번 생은 다르다",
		Flag = "Comeback" },
	-- ===== 프리즘 =====
	{ Id = "Giant", Tier = "Prism", Icon = "🦖", Name = "거대화", Desc = "카트 2배 · 부딪히면 남들만 날아감", Joke = "도로교통법 밖의 존재",
		Stat = function(s) s.Scale = 2 s.Bump = 0.1 s.BumpOthers = 3 s.MaxSpeed *= 1.04 end },
	{ Id = "Wifi", Tier = "Prism", Icon = "📶", Name = "와이파이 렉", Desc = "가끔 앞으로 순간이동함", Joke = "핑 999 = 순간이동",
		Flag = "Lag" },
	{ Id = "MomCar", Tier = "Prism", Icon = "🚙", Name = "엄마 차", Desc = "안 밀림 · 최고 속도 +8%", Joke = "엄마 차는 무적이다",
		Stat = function(s) s.Bump = 0 s.BumpOthers = 2 s.MaxSpeed *= 1.08 end },
	{ Id = "Rocket", Tier = "Prism", Icon = "🚀", Name = "로켓 엔진", Desc = "최고 속도 +22% · 회전 -15%", Joke = "핸들은 장식",
		Stat = function(s) s.MaxSpeed *= 1.22 s.Turn *= 0.85 end },
	{ Id = "Gambler", Tier = "Prism", Icon = "🎰", Name = "도박 중독", Desc = "아무 증강 2개 랜덤 획득!", Joke = "인생은 한 방",
		Flag = "Gamble" },
	{ Id = "Perfect", Tier = "Prism", Icon = "💯", Name = "인간 승리", Desc = "모든 능력치 +8%", Joke = "그냥 잘함",
		Stat = function(s) s.MaxSpeed *= 1.08 s.Accel *= 1.08 s.Turn *= 1.08 s.DriftCharge *= 1.08 end },
}

Augments.ById = {}
for _, a in ipairs(Augments.List) do Augments.ById[a.Id] = a end

-- "Highway,Nitro" 같은 글자 → 목록
function Augments.Parse(str)
	local list = {}
	for id in string.gmatch(str or "", "[^,]+") do
		if Augments.ById[id] then table.insert(list, id) end
	end
	return list
end

-- 가진 증강으로 최종 능력치
function Augments.Compute(str)
	local s = Augments.BaseStats()
	for _, id in ipairs(Augments.Parse(str)) do
		local a = Augments.ById[id]
		if a.Stat then a.Stat(s) end
		if a.Flag then s.Flags[a.Flag] = true end
	end
	return s
end

-- 등급에서 랜덤 n장 (이미 가진 건 빼고)
function Augments.Roll(tier, ownedStr, n, rng)
	local owned = {}
	for _, id in ipairs(Augments.Parse(ownedStr)) do owned[id] = true end
	local pool = {}
	for _, a in ipairs(Augments.List) do
		-- tier가 nil이면 (도박 중독) 아무 등급이나, 단 도박 중독 자신은 빼고
		if (tier == nil or a.Tier == tier) and not owned[a.Id] and not (tier == nil and a.Id == "Gambler") then
			table.insert(pool, a.Id)
		end
	end
	local out = {}
	for _ = 1, math.min(n, #pool) do
		local k = rng and rng:NextInteger(1, #pool) or math.random(1, #pool)
		table.insert(out, table.remove(pool, k))
	end
	return out
end

return Augments
