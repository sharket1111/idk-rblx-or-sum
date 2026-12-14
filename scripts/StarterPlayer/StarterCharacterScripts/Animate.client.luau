-- 🕺 R6 기본 동작 (서 있기 · 걷기 · 점프 · 떨어지기 · 앉기)
--   StarterCharacter가 R6라서 로블록스 기본 R6 애니메이션을 직접 틀어 줌 (이름이 Animate라 기본 스크립트 대신 들어감)
local char = script.Parent
local hum = char:WaitForChild("Humanoid")
local animator = hum:WaitForChild("Animator", 5) or Instance.new("Animator", hum)

local IDS = { idle = 180435571, walk = 180426354, jump = 125750702, fall = 180436148, sit = 178130996, climb = 180436334 }
local tracks = {}
for name, id in pairs(IDS) do
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. id
	local ok, tr = pcall(function() return animator:LoadAnimation(a) end)
	if ok then
		tr.Priority = name == "sit" and Enum.AnimationPriority.Action or Enum.AnimationPriority.Core
		tr.Looped = name ~= "jump"
		tracks[name] = tr
	end
end

local current = nil
local function play(name, speed)
	local tr = tracks[name]
	if not tr then return end
	if current ~= tr then
		if current then current:Stop(0.15) end
		current = tr
		tr:Play(0.15)
	end
	if speed then tr:AdjustSpeed(speed) end
end

local moving = 0
hum.Running:Connect(function(speed)
	moving = speed
	local s = hum:GetState()
	if s == Enum.HumanoidStateType.Running or s == Enum.HumanoidStateType.RunningNoPhysics then
		if speed > 0.5 then play("walk", math.max(speed / 14.5, 0.5)) else play("idle") end
	end
end)
hum.StateChanged:Connect(function(_, new)
	local S = Enum.HumanoidStateType
	if new == S.Jumping then play("jump")
	elseif new == S.Freefall then play("fall")
	elseif new == S.Seated then play("sit")
	elseif new == S.Climbing then play("climb")
	elseif new == S.Landed or new == S.Running or new == S.RunningNoPhysics then
		if moving > 0.5 then play("walk") else play("idle") end
	end
end)
if hum.Sit then play("sit") else play("idle") end
