-- 🛣️ 트랙 모양 (서버·클라이언트·빌더가 같이 씀)
--   조절점(CONTROL)을 부드러운 곡선(Catmull-Rom)으로 이어서 8스터드마다 점(Points)을 찍음 → 닫힌 한 바퀴
--   Points[1] = 출발선, 진행 방향 = 번호가 커지는 쪽
local TrackData = {}

TrackData.Width = 46        -- 도로 폭
TrackData.Laps = 3
TrackData.Spacing = 8       -- 점 간격
TrackData.BaseY = 10        -- 도로 기본 높이 (땅은 0)

-- x, 높이, z (높이는 BaseY 기준)
local CONTROL = {
	{ 0, 0, 0 },        -- 🏁 출발
	{ 0, 0, 230 },
	{ 40, 2, 390 },
	{ 170, 8, 470 },    -- 크게 오른쪽
	{ 310, 16, 440 },
	{ 390, 24, 320 },   -- 언덕 꼭대기
	{ 370, 24, 190 },
	{ 420, 10, 60 },    -- 내리막 (점프대)
	{ 520, 0, -10 },
	{ 550, 0, -170 },
	{ 460, 0, -280 },   -- 헤어핀
	{ 320, 0, -260 },
	{ 230, 4, -125 },   -- S자
	{ 120, 4, -195 },
	{ 90, 0, -330 },
	{ -40, 0, -370 },
	{ -140, 0, -260 },
	{ -80, 0, -120 },
}
TrackData.Control = CONTROL

local function cr(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

local function build()
	local n = #CONTROL
	local cps = {}
	for i, c in ipairs(CONTROL) do cps[i] = Vector3.new(c[1], TrackData.BaseY + c[2], c[3]) end
	-- 촘촘하게 찍고
	local dense = {}
	for i = 1, n do
		local p0, p1, p2, p3 = cps[(i - 2) % n + 1], cps[i], cps[i % n + 1], cps[(i + 1) % n + 1]
		for k = 0, 39 do table.insert(dense, cr(p0, p1, p2, p3, k / 40)) end
	end
	-- 길이를 따라 일정 간격으로 다시 찍기
	local total = 0
	local cum = { 0 }
	for i = 1, #dense do
		local a, b = dense[i], dense[i % #dense + 1]
		total += (b - a).Magnitude
		cum[i + 1] = total
	end
	local count = math.floor(total / TrackData.Spacing)
	local step = total / count
	local pts = {}
	local j = 1
	for k = 0, count - 1 do
		local d = k * step
		while cum[j + 1] < d do j += 1 end
		local a, b = dense[j], dense[j % #dense + 1]
		local t = (d - cum[j]) / math.max(cum[j + 1] - cum[j], 1e-6)
		pts[k + 1] = a:Lerp(b, t)
	end
	TrackData.Points = pts
	TrackData.Length = total
end
build()

local N = #TrackData.Points
TrackData.Count = N

-- 특별한 곳 (점 번호): 부스트 패드 · 점프대
local function idxAt(frac) return math.floor(N * frac) + 1 end
TrackData.Boosts = { idxAt(0.07), idxAt(0.29), idxAt(0.5), idxAt(0.66), idxAt(0.9) }
TrackData.Ramps = { idxAt(0.355) }

function TrackData.Wrap(i)
	return (i - 1) % N + 1
end
function TrackData.Forward(i)
	local a, b = TrackData.Points[TrackData.Wrap(i)], TrackData.Points[TrackData.Wrap(i + 1)]
	return (b - a).Unit
end
-- 도로 위 i번째 점의 기준 CFrame (앞 = 진행 방향)
function TrackData.Frame(i)
	local p = TrackData.Points[TrackData.Wrap(i)]
	return CFrame.lookAt(p, p + TrackData.Forward(i))
end
-- 가장 가까운 점 찾기 (hint 근처만 보면 빠름)
function TrackData.Nearest(pos, hint, back, ahead)
	local best, bestD = hint or 1, math.huge
	if hint then
		for o = -(back or 12), (ahead or 40) do
			local i = TrackData.Wrap(hint + o)
			local d = (TrackData.Points[i] - pos).Magnitude
			if d < bestD then best, bestD = i, d end
		end
	else
		for i, p in ipairs(TrackData.Points) do
			local d = (p - pos).Magnitude
			if d < bestD then best, bestD = i, d end
		end
	end
	return best, bestD
end

return TrackData
