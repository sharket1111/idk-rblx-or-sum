-- 🖥️ 레이스 화면: 상태 알림 · 3·2·1 · 순위/랩/속도 · 실시간 순위표 · 증강 카드 · 토스트 · 완주 · 결과
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Augments = require(ReplicatedStorage:WaitForChild("Augments"))
local TrackData = require(ReplicatedStorage:WaitForChild("TrackData"))
local remote = ReplicatedStorage:WaitForChild("RaceRemote")
local karts = workspace:WaitForChild("Karts")

local C = Color3.fromRGB
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local WHITE, INK = C(255, 255, 255), C(24, 20, 34)
local function now() return workspace:GetServerTimeNow() end

local function make(cls, props, parent)
	local o = Instance.new(cls)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		o.BackgroundTransparency = 1
		o.TextColor3 = WHITE
		o.FontFace = FONT
	end
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) make("UICorner", { CornerRadius = r or UDim.new(0, 16) }, o) end
local function stroke(o, color, th) make("UIStroke", { Color = color or INK, Thickness = th or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function textStroke(o, th) make("UIStroke", { Color = INK, Thickness = th or 2.5 }, o) end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Back, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function pop(o, from)
	local sc = o:FindFirstChildOfClass("UIScale") or make("UIScale", { Scale = 1 }, o)
	sc.Scale = from or 1.4
	tween(sc, 0.35, { Scale = 1 })
end

local gui = make("ScreenGui", { Name = "RaceUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))

-- ===== 상단 상태 알약 =====
local statusPill = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(0, 44),
	AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = C(255, 210, 60) }, gui)
corner(statusPill, UDim.new(1, 0)); stroke(statusPill)
make("UIPadding", { PaddingLeft = UDim.new(0, 20), PaddingRight = UDim.new(0, 20) }, statusPill)
local statusText = make("TextLabel", { Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Text = "", TextSize = 22, TextColor3 = INK }, statusPill)

-- ===== 3·2·1 =====
local countText = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), Size = UDim2.fromOffset(600, 160),
	Text = "", TextSize = 120, TextColor3 = C(255, 230, 60), Visible = false }, gui)
textStroke(countText, 6)

-- ===== HUD =====
local hud = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
local placeText = make("TextLabel", { Position = UDim2.fromOffset(24, 60), Size = UDim2.fromOffset(260, 90), Text = "1등", TextSize = 78,
	TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C(255, 220, 60) }, hud)
textStroke(placeText, 5)
local placeOf = make("TextLabel", { Position = UDim2.fromOffset(28, 140), Size = UDim2.fromOffset(200, 30), Text = "/ 5", TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left }, hud)
textStroke(placeOf)
local lapText = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 60), Size = UDim2.fromOffset(260, 60), Text = "랩 1/3",
	TextSize = 46, TextXAlignment = Enum.TextXAlignment.Right }, hud)
textStroke(lapText, 4)
local timeText = make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -26, 0, 116), Size = UDim2.fromOffset(260, 30), Text = "0:00.00",
	TextSize = 26, TextXAlignment = Enum.TextXAlignment.Right }, hud)
textStroke(timeText)
local speedBox = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(240, 74), BackgroundTransparency = 1 }, hud)
local speedText = make("TextLabel", { Size = UDim2.new(1, 0, 0, 52), Text = "0", TextSize = 52 }, speedBox)
textStroke(speedText, 4)
make("TextLabel", { Position = UDim2.fromOffset(0, 50), Size = UDim2.new(1, 0, 0, 22), Text = "km/h (아마도)", TextSize = 18 }, speedBox).Name = "Unit"
local driftBar = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -104), Size = UDim2.fromOffset(200, 12), BackgroundColor3 = C(30, 30, 40),
	BackgroundTransparency = 0.3, Visible = false }, hud)
corner(driftBar, UDim.new(1, 0))
local driftFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C(80, 170, 255) }, driftBar)
corner(driftFill, UDim.new(1, 0))

-- 내 증강 (왼쪽 아래 아이콘)
local augRow = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -230), Size = UDim2.fromOffset(60, 220), BackgroundTransparency = 1 }, gui)
make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6) }, augRow)
local augTip = make("TextLabel", { Size = UDim2.fromOffset(260, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = INK, BackgroundTransparency = 0.1,
	Text = "", TextSize = 16, TextWrapped = true, Visible = false, ZIndex = 20, TextXAlignment = Enum.TextXAlignment.Left }, gui)
corner(augTip, UDim.new(0, 10))
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, augTip)
local function refreshAugIcons()
	for _, c in ipairs(augRow:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	for _, id in ipairs(Augments.Parse(player:GetAttribute("Augments"))) do
		local a = Augments.ById[id]
		local tier = Augments.Tiers[a.Tier]
		local b = make("TextButton", { Size = UDim2.fromOffset(52, 52), BackgroundColor3 = tier.Color, Text = a.Icon, TextSize = 30, AutoButtonColor = false }, augRow)
		corner(b, UDim.new(0, 12)); stroke(b, INK, 2.5)
		local function show()
			augTip.Text = a.Icon .. " " .. a.Name .. "\n" .. a.Desc
			augTip.Position = UDim2.fromOffset(b.AbsolutePosition.X + 62, b.AbsolutePosition.Y)
			augTip.Visible = true
		end
		b.MouseEnter:Connect(show)
		b.MouseLeave:Connect(function() augTip.Visible = false end)
		b.Activated:Connect(function() if augTip.Visible then augTip.Visible = false else show() task.delay(2.5, function() augTip.Visible = false end) end end)
		pop(b, 1.6)
	end
end
player:GetAttributeChangedSignal("Augments"):Connect(refreshAugIcons)

-- 실시간 순위표 (왼쪽 가운데)
local board = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.46, 0), Size = UDim2.fromOffset(210, 0), AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = INK, BackgroundTransparency = 0.35 }, hud)
corner(board, UDim.new(0, 12))
make("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, board)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, board)
local boardRows = {}
for i = 1, 8 do
	boardRows[i] = make("TextLabel", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 22), Text = "", TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Visible = false }, board)
end

-- ===== 토스트 =====
local toastHolder = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(600, 200), BackgroundTransparency = 1 }, gui)
make("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6) }, toastHolder)
local function toast(msg, color)
	local t = make("TextLabel", { Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X, Text = msg, TextSize = 28, TextColor3 = color or WHITE }, toastHolder)
	textStroke(t, 3)
	pop(t, 1.5)
	task.delay(2, function()
		tween(t, 0.4, { TextTransparency = 1 }, Enum.EasingStyle.Quad)
		task.delay(0.45, function() t:Destroy() end)
	end)
	if #toastHolder:GetChildren() > 5 then
		for _, c in ipairs(toastHolder:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() break end end
	end
end
player:GetAttributeChangedSignal("Toast"):Connect(function()
	local raw = player:GetAttribute("Toast")
	if raw then toast((raw:gsub("|[%d%.]+$", ""))) end
end)

-- ===== 증강 카드 =====
local offerFrame = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(760, 380), BackgroundTransparency = 1, Visible = false }, gui)
local offerScale = make("UIScale", { Scale = 1 }, offerFrame)
local offerTitle = make("TextLabel", { Size = UDim2.new(1, 0, 0, 48), Text = "증강 골라!", TextSize = 40, TextColor3 = C(255, 230, 60) }, offerFrame)
textStroke(offerTitle, 4)
local cardRow = make("Frame", { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 290), BackgroundTransparency = 1 }, offerFrame)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 18) }, cardRow)
local timerBar = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 360), Size = UDim2.fromOffset(500, 10), BackgroundColor3 = C(30, 30, 40) }, offerFrame)
corner(timerBar, UDim.new(1, 0))
local timerFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C(255, 220, 60) }, timerBar)
corner(timerFill, UDim.new(1, 0))
local currentOffer = nil
local prismGradients = {}

local function closeOffer(chosenCard)
	if not currentOffer then return end
	currentOffer = nil
	for _, c in ipairs(cardRow:GetChildren()) do
		if c:IsA("GuiObject") then
			if c == chosenCard then
				tween(c:FindFirstChildOfClass("UIScale"), 0.25, { Scale = 1.12 })
				task.delay(0.3, function() tween(c, 0.3, { GroupTransparency = 1 }, Enum.EasingStyle.Quad) end)
			else
				tween(c, 0.25, { GroupTransparency = 1 }, Enum.EasingStyle.Quad)
			end
		end
	end
	task.delay(0.65, function()
		if not currentOffer then
			offerFrame.Visible = false
			for _, c in ipairs(cardRow:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
			table.clear(prismGradients)
		end
	end)
end
local function pick(id, card)
	if not currentOffer then return end
	remote:FireServer("Pick", id)
	closeOffer(card)
end
local function showOffer(data)
	for _, c in ipairs(cardRow:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	table.clear(prismGradients)
	currentOffer = data
	local tier = Augments.Tiers[data.Tier]
	offerTitle.Text = ("%s 증강 골라! (%s)"):format(tier.Name, data.PickNo == 1 and "출발 전" or (data.PickNo .. "바퀴째"))
	offerTitle.TextColor3 = tier.Color
	local racing = ReplicatedStorage:GetAttribute("RaceState") == "Racing"
	-- 달리는 중엔 위쪽에 작게 (운전하면서 고르기)
	offerFrame.Position = racing and UDim2.fromScale(0.5, 0.33) or UDim2.fromScale(0.5, 0.52)
	local vp = workspace.CurrentCamera.ViewportSize
	offerScale.Scale = math.clamp(math.min(vp.X / 820, vp.Y / 520), 0.45, 1.1) * (racing and 0.72 or 1)
	offerFrame.Visible = true
	for i, id in ipairs(data.Choices) do
		local a = Augments.ById[id]
		local card = make("CanvasGroup", { LayoutOrder = i, Size = UDim2.fromOffset(230, 290), BackgroundColor3 = C(34, 30, 48) }, cardRow)
		corner(card, UDim.new(0, 20))
		local sc = make("UIScale", { Scale = 0.3 }, card)
		local border = make("UIStroke", { Color = tier.Color, Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
		local band = make("Frame", { Size = UDim2.new(1, 0, 0, 110), BackgroundColor3 = tier.Color }, card)
		if data.Tier == "Prism" then
			local g = make("UIGradient", { Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, C(255, 120, 200)), ColorSequenceKeypoint.new(0.33, C(140, 160, 255)),
				ColorSequenceKeypoint.new(0.66, C(120, 255, 220)), ColorSequenceKeypoint.new(1, C(255, 230, 120)) }) }, band)
			table.insert(prismGradients, g)
			local g2 = make("UIGradient", { Color = g.Color }, border)
			table.insert(prismGradients, g2)
		end
		make("TextLabel", { Size = UDim2.new(1, 0, 0, 110), Text = a.Icon, TextSize = 64 }, card)
		local nm = make("TextLabel", { Position = UDim2.fromOffset(10, 118), Size = UDim2.new(1, -20, 0, 34), Text = a.Name, TextSize = 26, TextScaled = false }, card)
		nm.TextColor3 = tier.Color
		make("TextLabel", { Position = UDim2.fromOffset(12, 156), Size = UDim2.new(1, -24, 0, 70), Text = a.Desc, TextSize = 18, TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top }, card)
		make("TextLabel", { Position = UDim2.fromOffset(12, 228), Size = UDim2.new(1, -24, 0, 26), Text = "“" .. a.Joke .. "”", TextSize = 15, TextWrapped = true,
			TextColor3 = C(170, 166, 190) }, card)
		make("TextLabel", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(60, 22), Text = "[" .. i .. "]", TextSize = 16,
			TextColor3 = C(140, 136, 160) }, card)
		local btn = make("TextButton", { Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 5 }, card)
		btn.MouseEnter:Connect(function() tween(sc, 0.15, { Scale = 1.05 }) end)
		btn.MouseLeave:Connect(function() tween(sc, 0.15, { Scale = 1 }) end)
		btn.Activated:Connect(function() pick(id, card) end)
		task.delay(0.08 * i, function() tween(sc, 0.4, { Scale = 1 }) end)
		card:SetAttribute("AugId", id)
	end
end
UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or not currentOffer then return end
	local map = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
	local k = map[input.KeyCode]
	if k then
		for _, c in ipairs(cardRow:GetChildren()) do
			if c:IsA("CanvasGroup") and c.LayoutOrder == k then pick(c:GetAttribute("AugId"), c) end
		end
	end
end)

-- ===== 결과 =====
local resultFrame = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 0), AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = C(34, 30, 48), Visible = false }, gui)
corner(resultFrame, UDim.new(0, 22)); stroke(resultFrame, C(255, 220, 60), 4)
local resultScale = make("UIScale", { Scale = 1 }, resultFrame)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, resultFrame)
make("UIPadding", { PaddingTop = UDim.new(0, 16), PaddingBottom = UDim.new(0, 16), PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, resultFrame)
local function fmtTime(t)
	if not t then return "리타이어 💀" end
	return ("%d:%05.2f"):format(math.floor(t / 60), t % 60)
end
local MEDALS = { "🥇", "🥈", "🥉" }
local function showResults(list)
	for _, c in ipairs(resultFrame:GetChildren()) do if c:IsA("GuiObject") then c:Destroy() end end
	local title = make("TextLabel", { LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 50), Text = "🏆 결과 발표 🏆", TextSize = 40, TextColor3 = C(255, 220, 60) }, resultFrame)
	textStroke(title, 3)
	local myPlace
	for i, r in ipairs(list) do
		local me = r.UserId == player.UserId
		if me then myPlace = r.Place end
		local row = make("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = me and C(255, 210, 60) or C(52, 46, 70) }, resultFrame)
		corner(row, UDim.new(0, 10))
		local ink = me and INK or WHITE
		make("TextLabel", { Position = UDim2.fromOffset(10, 0), Size = UDim2.fromOffset(50, 40), Text = MEDALS[r.Place] or tostring(r.Place), TextSize = 26, TextColor3 = ink }, row)
		make("TextLabel", { Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -330, 1, 0), Text = r.Name, TextSize = 20, TextColor3 = ink,
			TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd }, row)
		local icons = ""
		for _, id in ipairs(Augments.Parse(r.Augments)) do icons ..= Augments.ById[id].Icon end
		make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -120, 0, 0), Size = UDim2.fromOffset(140, 40), Text = icons, TextSize = 20,
			TextXAlignment = Enum.TextXAlignment.Right }, row)
		make("TextLabel", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(110, 40), Text = fmtTime(r.Time), TextSize = 18, TextColor3 = ink,
			TextXAlignment = Enum.TextXAlignment.Right }, row)
		row.Position = UDim2.fromOffset(40, 0)
		row.BackgroundTransparency = 1
		task.delay(0.08 * i, function() tween(row, 0.3, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad) end)
	end
	local line
	if myPlace == 1 then line = "1등 ㄷㄷ 로비 변기 왕좌는 니꺼임 👑"
	elseif myPlace and myPlace == #list then line = "꼴찌도 등수다 ㅋㅋ (진짜임)"
	elseif myPlace then line = "다음엔 1등 가능 (아마도)"
	else line = "구경 잘했음? 다음 판 ㄱㄱ" end
	make("TextLabel", { LayoutOrder = 99, Size = UDim2.new(1, 0, 0, 34), Text = line, TextSize = 22, TextColor3 = C(255, 230, 120) }, resultFrame)
	local vp = workspace.CurrentCamera.ViewportSize
	resultScale.Scale = math.clamp(math.min(vp.X / 620, vp.Y / 640), 0.5, 1.1)
	resultFrame.Visible = true
	pop(resultFrame, 0.6)
	task.delay(9.5, function() resultFrame.Visible = false end)
end

-- ===== 서버 알림 =====
remote.OnClientEvent:Connect(function(kind, data)
	if kind == "Offer" then
		showOffer(data)
	elseif kind == "Picked" then
		local a = data and Augments.ById[data.Id or ""]
		if a then toast("🃏 " .. a.Icon .. " " .. a.Name .. (data.Auto and " (시간 초과라 랜덤 ㅋ)" or " 획득!"), Augments.Tiers[a.Tier].Color) end
		if data and data.Auto then closeOffer(nil) end
	elseif kind == "Lap" then
		local tierName = Augments.Tiers[Augments.TierForPick[data.Lap] or "Gold"].Name
		toast(("🏁 %d바퀴째! %s 증강 고르셈"):format(data.Lap, tierName), C(255, 230, 60))
		if data.Lap == TrackData.Laps then toast("🔔 마지막 바퀴!!", C(255, 120, 120)) end
	elseif kind == "Finished" then
		if data.UserId == player.UserId then
			countText.Text = ("🏁 완주!! %d등"):format(data.Place)
			countText.TextSize = 80
			countText.Visible = true
			pop(countText, 0.4)
			task.delay(3, function() countText.Visible = false countText.TextSize = 120 end)
		else
			toast(("🏁 %s 완주 (%d등)"):format(data.Name, data.Place))
		end
	elseif kind == "Results" then
		showResults(data)
	end
end)

-- ===== 출발 신호등 (트랙 아치) =====
local lights = {}
for _, d in ipairs(workspace:WaitForChild("Track"):WaitForChild("Deco"):GetChildren()) do
	if d:GetAttribute("StartLight") then table.insert(lights, d) end
end
local function setLights(n, green)
	for _, l in ipairs(lights) do
		local k = l:GetAttribute("StartLight")
		l.Color = green and C(60, 255, 120) or (k <= n and C(255, 40, 40) or C(60, 20, 20))
	end
end

-- ===== 매 프레임 =====
local lastCount = nil
local goShown = false
local RACE_STATES = { Grid = true, Countdown = true, Racing = true, Results = true }
RunService.RenderStepped:Connect(function()
	local state = ReplicatedStorage:GetAttribute("RaceState") or "Lobby"
	local endsAt = ReplicatedStorage:GetAttribute("StateEndsAt") or 0
	local goTime = ReplicatedStorage:GetAttribute("GoTime") or 0
	local t = now()
	local left = math.max(0, math.ceil(endsAt - t))
	local inRace = player:GetAttribute("Racing") == true

	-- 상단 알림
	local msg
	if state == "Lobby" then
		msg = endsAt > 0 and ("🏎️ 다음 레이스까지 %d초"):format(left) or "🥱 사람 기다리는 중..."
	elseif state == "Grid" then
		msg = inRace and ("🃏 증강 고르는 중... %d초"):format(left) or "👀 다음 판 기다리는 중 (구경 ㄱ)"
	elseif state == "Countdown" then
		msg = "곧 출발!!"
	elseif state == "Racing" then
		msg = inRace and nil or "👀 레이스 구경 중... 다음 판에 들어감"
		if endsAt - t < 34 and endsAt - t > 0 and inRace then msg = ("⏱️ 1등 들어옴! %d초 안에 완주해!"):format(left) end
	elseif state == "Results" then
		msg = "🏆 결과 발표 중"
	end
	statusPill.Visible = msg ~= nil
	if msg then statusText.Text = msg end

	-- 3·2·1
	if state == "Countdown" or (state == "Racing" and t - goTime < 1.2) then
		local remain = goTime - t
		if remain > 0 then
			local n = math.ceil(remain)
			if n <= 3 and n ~= lastCount then
				lastCount = n
				countText.Text = tostring(n)
				countText.TextColor3 = C(255, 230, 60)
				countText.Visible = true
				pop(countText, 1.8)
				setLights(4 - n, false)
			end
			goShown = false
		elseif not goShown then
			goShown = true
			lastCount = nil
			countText.Text = "가보자고!!!"
			countText.TextColor3 = C(80, 255, 120)
			countText.Visible = true
			pop(countText, 2)
			setLights(5, true)
			task.delay(1.1, function() if countText.Text == "가보자고!!!" then countText.Visible = false end end)
		end
	elseif state == "Lobby" then
		setLights(0, false)
	end

	-- HUD
	hud.Visible = inRace and RACE_STATES[state] == true
	if hud.Visible then
		local place = player:GetAttribute("Place") or 1
		local racers = ReplicatedStorage:GetAttribute("Racers") or 1
		placeText.Text = place .. "등"
		placeText.TextColor3 = place == 1 and C(255, 220, 60) or place == 2 and C(220, 226, 240) or place == 3 and C(240, 160, 90) or WHITE
		placeOf.Text = "/ " .. racers
		lapText.Text = ("랩 %d/%d"):format(player:GetAttribute("Lap") or 1, TrackData.Laps)
		local raceT = state == "Racing" and math.max(0, t - goTime) or 0
		timeText.Text = ("%d:%05.2f"):format(math.floor(raceT / 60), raceT % 60)
		speedText.Text = tostring(player:GetAttribute("Speed") or 0)
		speedText.TextColor3 = player:GetAttribute("Boosting") and C(255, 160, 40) or WHITE
		local dc = player:GetAttribute("DriftCharge") or 0
		driftBar.Visible = dc > 0
		driftFill.Size = UDim2.fromScale(math.clamp(dc / 1.6, 0, 1), 1)
		driftFill.BackgroundColor3 = dc >= 1.6 and C(255, 140, 30) or dc >= 0.8 and C(80, 170, 255) or C(220, 220, 230)
		-- 순위표
		local list = {}
		for _, k in ipairs(karts:GetChildren()) do
			local p = k:GetAttribute("Place")
			if p then table.insert(list, { p = p, name = k:GetAttribute("Racer") or "?", me = k:GetAttribute("OwnerUserId") == player.UserId }) end
		end
		table.sort(list, function(a, b) return a.p < b.p end)
		for i = 1, 8 do
			local row = boardRows[i]
			local r = list[i]
			row.Visible = r ~= nil
			if r then
				row.Text = ("%d  %s"):format(r.p, r.name)
				row.TextColor3 = r.me and C(255, 220, 60) or WHITE
			end
		end
	end

	-- 증강 카드 타이머
	if currentOffer then
		local total = currentOffer.PickNo == 1 and 12 or 9
		timerFill.Size = UDim2.fromScale(math.clamp((currentOffer.Deadline - t) / total, 0, 1), 1)
		local rot = (os.clock() * 90) % 360
		for _, g in ipairs(prismGradients) do g.Rotation = rot end
	end
end)
refreshAugIcons()
