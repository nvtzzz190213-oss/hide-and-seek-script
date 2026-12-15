-- [[ CHEESE ESCAPE HUB v6.1 - MODERN PRO UI (Fix Mobile + Thu Nhỏ + Chỉnh Cỡ) ]]
-- Tự chứa 100% | Delta Executor | Tiếng Việt

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("CheeseEscapeMenu") then
    playerGui.CheeseEscapeMenu:Destroy()
end

-- ===== MÀU SẮC =====
local Theme = {
    Bg        = Color3.fromRGB(13, 16, 23),
    Panel     = Color3.fromRGB(20, 25, 36),
    Card      = Color3.fromRGB(28, 34, 48),
    CardHover = Color3.fromRGB(36, 44, 62),
    Accent    = Color3.fromRGB(88, 166, 255),
    Accent2   = Color3.fromRGB(138, 92, 255),
    Success   = Color3.fromRGB(46, 204, 113),
    Danger    = Color3.fromRGB(231, 76, 60),
    Gold      = Color3.fromRGB(255, 205, 60),
    Text      = Color3.fromRGB(242, 246, 255),
    SubText   = Color3.fromRGB(148, 163, 184),
    Stroke    = Color3.fromRGB(48, 58, 80)
}

-- ===== TRẠNG THÁI =====
local State = {
    ESP_Cheese = false, ESP_Rat = false, ESP_Key = false,
    ESP_Door = false, ESP_Exit = false, ESP_Player = false,
    ESP_Distance = true,
    Fly = false, FlySpeed = 60, FlyUp = false, FlyDown = false,
    AutoCheese = false,
    Godmode = false, Noclip = false, InfiniteJump = false,
    AntiAFK = true, AntiVoid = true, AntiKick = true,
    WalkSpeed = 16, JumpPower = 50,
    OrigLighting = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness
    }
}

local Cache = { Cheeses = {}, Rats = {}, Keys = {}, Doors = {}, Exits = {}, ESP = {} }
local origCanCollide, flyBV, flyGyro, lastScanTime = {}, nil, nil, 0
local lastSafeCFrame, allowTPUntil = nil, 0
local TabFrames, TabButtons = {}, {}

local function getChar() return LocalPlayer.Character end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function isLocalPart(obj) local c = getChar(); return c and obj:IsDescendantOf(c) or false end
local function markSelfTP() allowTPUntil = os.clock() + 0.35 end

-- ===== THÔNG BÁO NỔI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "CheeseEscapeMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "Toasts"
ToastContainer.Size = UDim2.new(0, 280, 0, 110)
ToastContainer.Position = UDim2.new(0.5, -140, 0, 55)
ToastContainer.BackgroundTransparency = 1
ToastContainer.Active = false
ToastContainer.ZIndex = 60
ToastContainer.Parent = ScreenGui

local function notify(title, msg, color)
    color = color or Theme.Accent
    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(1, -16, 0, 44)
    toast.BackgroundColor3 = Theme.Panel
    toast.BackgroundTransparency = 0.05
    toast.ZIndex = 61
    toast.Parent = ToastContainer
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", toast)
    st.Color = color; st.Thickness = 1.2; st.Transparency = 0.3
    local bar = Instance.new("Frame", toast)
    bar.Size = UDim2.new(0, 4, 1, -12); bar.Position = UDim2.new(0, 6, 0, 6)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
    local t1 = Instance.new("TextLabel", toast)
    t1.BackgroundTransparency = 1; t1.Position = UDim2.new(0, 16, 0, 4)
    t1.Size = UDim2.new(1, -22, 0, 18); t1.Text = title
    t1.TextColor3 = Theme.Text; t1.Font = Enum.Font.GothamBold; t1.TextSize = 12
    t1.TextXAlignment = Enum.TextXAlignment.Left
    local t2 = Instance.new("TextLabel", toast)
    t2.BackgroundTransparency = 1; t2.Position = UDim2.new(0, 16, 0, 21)
    t2.Size = UDim2.new(1, -22, 0, 17); t2.Text = msg
    t2.TextColor3 = Theme.SubText; t2.Font = Enum.Font.Gotham; t2.TextSize = 10
    t2.TextXAlignment = Enum.TextXAlignment.Left
    toast.Position = UDim2.new(0, 0, 0, -50)
    TweenService:Create(toast, TweenInfo.new(0.22), {Position = UDim2.new(0, 0, 0, 4)}):Play()
    task.delay(2.2, function()
        TweenService:Create(toast, TweenInfo.new(0.22), {Position = UDim2.new(0, 0, 0, -50), BackgroundTransparency = 1}):Play()
        task.wait(0.22); toast:Destroy()
    end)
end

-- ===== QUÉT MAP & ESP =====
local function hasKW(name, kws)
    local n = name:lower()
    for _, k in ipairs(kws) do if n:find(k, 1, true) then return true end end
    return false
end

local function scanWorld()
    Cache.Cheeses, Cache.Rats, Cache.Keys, Cache.Doors, Cache.Exits = {}, {}, {}, {}, {}
    local cheeseKW = {"cheese", "pho", "fromage", "cheddar", "slice", "wedge"}
    local ratKW    = {"rat", "mouse", "monster", "chuot", "beast", "chaser", "enemy"}
    local keyKW    = {"key", "chia", "lever", "button", "switch", "color", "code", "pass", "pad", "valve", "fuse"}
    local doorKW   = {"door", "gate", "cua", "barrier", "lock", "hatch"}
    local exitKW   = {"exit", "escape", "thoat", "win", "finish", "portal", "elevator"}

    local pChars = {}
    for _, p in ipairs(Players:GetPlayers()) do if p.Character then pChars[p.Character] = true end end

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and not isLocalPart(obj) and obj.Transparency < 1 then
            local n = obj.Name
            if hasKW(n, exitKW) then table.insert(Cache.Exits, obj)
            elseif hasKW(n, doorKW) then table.insert(Cache.Doors, obj)
            elseif hasKW(n, cheeseKW) then table.insert(Cache.Cheeses, obj)
            elseif hasKW(n, keyKW) then table.insert(Cache.Keys, obj)
            elseif obj:FindFirstChildOfClass("ProximityPrompt") then table.insert(Cache.Keys, obj) end
        elseif obj:IsA("Model") and not pChars[obj] and hasKW(obj.Name, ratKW) then
            local r = obj.PrimaryPart or obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
            if r then table.insert(Cache.Rats, obj) end
        end
    end
    lastScanTime = os.clock()
end

local function removeESP(ad)
    local e = Cache.ESP[ad]
    if e then
        if e.highlight then e.highlight:Destroy() end
        if e.billboard then e.billboard:Destroy() end
        Cache.ESP[ad] = nil
    end
end

local function clearAllESP()
    for ad in pairs(Cache.ESP) do removeESP(ad) end
end

local function addESP(ad, tag, color)
    if not ad or not ad.Parent or Cache.ESP[ad] then return end
    local hl = Instance.new("Highlight")
    hl.Adornee = ad; hl.FillColor = color; hl.OutlineColor = Color3.new(1,1,1)
    hl.FillTransparency = 0.55; hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = ad

    local bb = Instance.new("BillboardGui")
    bb.Adornee = ad; bb.Size = UDim2.new(0, 130, 0, 28)
    bb.StudsOffset = Vector3.new(0, 3.2, 0); bb.AlwaysOnTop = true
    bb.MaxDistance = 600; bb.Parent = ad

    local lbl = Instance.new("TextLabel", bb)
    lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1
    lbl.TextColor3 = color; lbl.TextStrokeTransparency = 0.25
    lbl.TextStrokeColor3 = Color3.new(0,0,0); lbl.TextScaled = true
    lbl.Font = Enum.Font.GothamBold; lbl.Text = tag

    Cache.ESP[ad] = {highlight = hl, billboard = bb, label = lbl, tag = tag, color = color}
end

local function getAdPos(ad)
    if ad:IsA("BasePart") then return ad.Position end
    if ad:IsA("Model") then
        local p = ad.PrimaryPart or ad:FindFirstChild("HumanoidRootPart") or ad:FindFirstChildWhichIsA("BasePart")
        return p and p.Position or ad:GetPivot().Position
    end
    return nil
end

local function updateESP()
    for ad in pairs(Cache.ESP) do
        if not ad or not ad.Parent then removeESP(ad) end
    end
    if os.clock() - lastScanTime > 2 and (State.ESP_Cheese or State.ESP_Rat or State.ESP_Key or State.ESP_Door or State.ESP_Exit) then
        scanWorld()
    end
    if State.ESP_Cheese then for _, o in ipairs(Cache.Cheeses) do addESP(o, "Phô mai", Theme.Gold) end end
    if State.ESP_Rat then for _, o in ipairs(Cache.Rats) do addESP(o, "Chuột săn", Theme.Danger) end end
    if State.ESP_Key then for _, o in ipairs(Cache.Keys) do addESP(o, "Chìa / Gạt", Color3.fromRGB(0, 220, 255)) end end
    if State.ESP_Door then for _, o in ipairs(Cache.Doors) do addESP(o, "Cửa", Color3.fromRGB(255, 140, 0)) end end
    if State.ESP_Exit then for _, o in ipairs(Cache.Exits) do addESP(o, "Lối thoát", Theme.Success) end end
    if State.ESP_Player then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character then addESP(p.Character, p.Name, Theme.Accent2) end
        end
    end

    local myHrp = getHRP()
    if not myHrp then return end
    local myPos = myHrp.Position
    for ad, e in pairs(Cache.ESP) do
        local pos = getAdPos(ad)
        if pos then
            local d = (pos - myPos).Magnitude
            e.label.Text = State.ESP_Distance and string.format("%s [%dm]", e.tag, math.floor(d)) or e.tag
        end
    end
end

-- ===== BAY MOBILE =====
local FlyPanel -- khai báo sớm để callback dùng
local function stopFly()
    State.Fly, State.FlyUp, State.FlyDown = false, false, false
    if flyBV then flyBV:Destroy(); flyBV = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end
    local hum = getHum()
    if hum then hum.PlatformStand = false end
    if FlyPanel then FlyPanel.Visible = false end
end

local function startFly()
    local hrp, hum = getHRP(), getHum()
    if not hrp or not hum then return end
    if flyBV then flyBV:Destroy() end
    flyBV = Instance.new("BodyVelocity")
    flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5); flyBV.P = 1e5; flyBV.Velocity = Vector3.zero
    flyBV.Parent = hrp

    if flyGyro then flyGyro:Destroy() end
    flyGyro = Instance.new("BodyGyro")
    flyGyro.MaxTorque = Vector3.new(1e4, 1e4, 1e4); flyGyro.P = 1e3; flyGyro.CFrame = hrp.CFrame
    flyGyro.Parent = hrp
    hum.PlatformStand = true
end

RunService.RenderStepped:Connect(function()
    if not State.Fly then return end
    local hrp, hum = getHRP(), getHum()
    if not hrp or not hum then stopFly(); return end
    if not flyBV then startFly() end
    local cam = Workspace.CurrentCamera
    local vel = hum.MoveDirection * State.FlySpeed
    if State.FlyUp then vel += Vector3.new(0, State.FlySpeed, 0)
    elseif State.FlyDown then vel -= Vector3.new(0, State.FlySpeed, 0) end
    flyBV.Velocity = vel
    if cam then flyGyro.CFrame = CFrame.new(hrp.Position, hrp.Position + cam.CFrame.LookVector) end
    hum.PlatformStand = true
end)

-- ===== CHỨC NĂNG KHÁC =====
local function updateNoclip()
    local c = getChar(); if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            if origCanCollide[p] == nil then origCanCollide[p] = p.CanCollide end
            p.CanCollide = State.Noclip and false or origCanCollide[p]
        end
    end
end

local function applyStats()
    local h = getHum()
    if h and not State.Fly then h.WalkSpeed = State.WalkSpeed; h.JumpPower = State.JumpPower end
end

local function teleportToPart(part)
    local hrp = getHRP(); if not hrp or not part then return end
    markSelfTP()
    hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
    local pr = part:FindFirstChildOfClass("ProximityPrompt")
    if pr then pcall(function() pr.HoldDuration = 0; pr:InputHoldBegin(); pr:InputHoldEnd() end) end
end

local function teleportNearest(list)
    local hrp = getHRP(); if not hrp then return end
    local best, minD = nil, math.huge
    for _, p in ipairs(list) do
        if p and p.Parent then
            local d = (p.Position - hrp.Position).Magnitude
            if d < minD then minD = d; best = p end
        end
    end
    if best then teleportToPart(best); return true end
    return false
end

-- ===== KÉO THẢ AN TOÀN CHO MOBILE (KHÔNG NUỐT CLICK) =====
local function makeDraggable(frame, handle)
    local dragging, dragInput, dragStart, startPos = false, nil, nil, nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("ImageButton") or input.Target:IsA("TextBox")) then
                return -- bấm nút thì không kéo
            end
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ===== TỰ CO THEO MÀN HÌNH =====
local UIScale = Instance.new("UIScale")
UIScale.Parent = ScreenGui
local baseScale = 1
local function updateBaseScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(400, 800)
    baseScale = math.clamp(vp.X / 430, 0.72, 0.95)
    UIScale.Scale = baseScale * (WindowSizeFactor or 1)
end
local WindowSizeFactor = 1

-- ===== NÚT NỔI FAB (PHÂN BIỆT CHẠM & KÉO) =====
local FAB = Instance.new("TextButton")
FAB.Name = "FAB"
FAB.Size = UDim2.fromOffset(48, 48)
FAB.Position = UDim2.new(0, 12, 0, 12)
FAB.BackgroundColor3 = Theme.Accent
FAB.Text = "⚡"
FAB.TextColor3 = Color3.new(1, 1, 1)
FAB.TextSize = 22
FAB.Font = Enum.Font.GothamBold
FAB.ZIndex = 50
FAB.Parent = ScreenGui
Instance.new("UICorner", FAB).CornerRadius = UDim.new(1, 0)
local fabStroke = Instance.new("UIStroke", FAB)
fabStroke.Color = Color3.new(1,1,1); fabStroke.Transparency = 0.6; fabStroke.Thickness = 1.4

local fabMoved = false
local fabStartPos, fabStartInput = nil, nil
FAB.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        fabMoved = false
        fabStartPos = FAB.Position
        fabStartInput = input.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if fabStartInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - fabStartInput
        if delta.Magnitude > 8 then
            fabMoved = true
            FAB.Position = UDim2.new(fabStartPos.X.Scale, fabStartPos.X.Offset + delta.X, fabStartPos.Y.Scale, fabStartPos.Y.Offset + delta.Y)
        end
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if fabStartInput and input.Position then
        fabStartInput = nil
    end
end)

-- ===== CỬA SỔ CHÍNH =====
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(320, 400)
Window.Position = UDim2.new(0.5, -160, 0.5, -200)
Window.BackgroundColor3 = Theme.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.ZIndex = 10
Window.Parent = ScreenGui
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 14)
local winStroke = Instance.new("UIStroke", Window)
winStroke.Color = Theme.Stroke; winStroke.Thickness = 1.2

-- THANH THU GỌN (MINIMIZED BAR)
local MiniBar = Instance.new("Frame")
MiniBar.Name = "MiniBar"
MiniBar.Size = UDim2.fromOffset(175, 38)
MiniBar.Position = UDim2.new(0.5, -87, 0, 12)
MiniBar.BackgroundColor3 = Theme.Panel
MiniBar.BorderSizePixel = 0
MiniBar.Visible = false
MiniBar.ZIndex = 12
MiniBar.Parent = ScreenGui
Instance.new("UICorner", MiniBar).CornerRadius = UDim.new(1, 0)
local miniStroke = Instance.new("UIStroke", MiniBar)
miniStroke.Color = Theme.Accent; miniStroke.Thickness = 1.2; miniStroke.Transparency = 0.3
makeDraggable(MiniBar, MiniBar)

local MiniDot = Instance.new("Frame", MiniBar)
MiniDot.Size = UDim2.fromOffset(8, 8); MiniDot.Position = UDim2.new(0, 12, 0.5, -4)
MiniDot.BackgroundColor3 = Theme.Success; MiniDot.BorderSizePixel = 0
Instance.new("UICorner", MiniDot).CornerRadius = UDim.new(1, 0)

local MiniTitle = Instance.new("TextLabel", MiniBar)
MiniTitle.BackgroundTransparency = 1
MiniTitle.Position = UDim2.new(0, 26, 0, 0)
MiniTitle.Size = UDim2.new(1, -84, 1, 0)
MiniTitle.Text = "Cheese Hub"
MiniTitle.TextColor3 = Theme.Text; MiniTitle.Font = Enum.Font.GothamBold; MiniTitle.TextSize = 12
MiniTitle.TextXAlignment = Enum.TextXAlignment.Left

local ExpandBtn = Instance.new("TextButton", MiniBar)
ExpandBtn.Size = UDim2.fromOffset(54, 26); ExpandBtn.Position = UDim2.new(1, -58, 0.5, -13)
ExpandBtn.BackgroundColor3 = Theme.Accent; ExpandBtn.Text = "+ Mở"
ExpandBtn.TextColor3 = Color3.new(1,1,1); ExpandBtn.TextSize = 11; ExpandBtn.Font = Enum.Font.GothamBold
Instance.new("UICorner", ExpandBtn).CornerRadius = UDim.new(0, 8)

-- HEADER
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 46)
Header.BackgroundColor3 = Theme.Panel
Header.BorderSizePixel = 0
Header.ZIndex = 11
Header.Parent = Window
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 14)
makeDraggable(Window, Header)

local Dot = Instance.new("Frame", Header)
Dot.Size = UDim2.fromOffset(7, 7); Dot.Position = UDim2.new(0, 12, 0, 15)
Dot.BackgroundColor3 = Theme.Success; Dot.BorderSizePixel = 0
Instance.new("UICorner", Dot).CornerRadius = UDim.new(1, 0)

local Title = Instance.new("TextLabel", Header)
Title.BackgroundTransparency = 1
Title.Position = UDim2.new(0, 24, 0, 5)
Title.Size = UDim2.new(1, -135, 0, 18)
Title.Text = "CHEESE ESCAPE v6.1"
Title.TextColor3 = Theme.Text; Title.Font = Enum.Font.GothamBold; Title.TextSize = 12
Title.TextXAlignment = Enum.TextXAlignment.Left

local SubTitle = Instance.new("TextLabel", Header)
SubTitle.BackgroundTransparency = 1
SubTitle.Position = UDim2.new(0, 24, 0, 23)
SubTitle.Size = UDim2.new(1, -135, 0, 14)
SubTitle.Text = "Mobile Pro • Kéo thanh tiêu đề"
SubTitle.TextColor3 = Theme.SubText; SubTitle.Font = Enum.Font.Gotham; SubTitle.TextSize = 9
SubTitle.TextXAlignment = Enum.TextXAlignment.Left

-- 3 nút điều khiển: Cỡ (⤢), Thu nhỏ (—), Đóng (×)
local SizeBtn = Instance.new("TextButton", Header)
SizeBtn.Size = UDim2.fromOffset(26, 26); SizeBtn.Position = UDim2.new(1, -88, 0.5, -13)
SizeBtn.BackgroundColor3 = Theme.Card; SizeBtn.Text = "⤢"; SizeBtn.TextColor3 = Theme.Text
SizeBtn.TextSize = 13; SizeBtn.Font = Enum.Font.GothamBold; SizeBtn.ZIndex = 13
Instance.new("UICorner", SizeBtn).CornerRadius = UDim.new(0, 7)

local MinBtn = Instance.new("TextButton", Header)
MinBtn.Size = UDim2.fromOffset(26, 26); MinBtn.Position = UDim2.new(1, -60, 0.5, -13)
MinBtn.BackgroundColor3 = Theme.Card; MinBtn.Text = "—"; MinBtn.TextColor3 = Theme.Text
MinBtn.TextSize = 14; MinBtn.Font = Enum.Font.GothamBold; MinBtn.ZIndex = 13
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 7)

local CloseBtn = Instance.new("TextButton", Header)
CloseBtn.Size = UDim2.fromOffset(26, 26); CloseBtn.Position = UDim2.new(1, -32, 0.5, -13)
CloseBtn.BackgroundColor3 = Theme.Card; CloseBtn.Text = "×"; CloseBtn.TextColor3 = Theme.Danger
CloseBtn.TextSize = 16; CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.ZIndex = 13
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 7)

-- THANH TAB
local TabBar = Instance.new("ScrollingFrame", Window)
TabBar.Position = UDim2.new(0, 8, 0, 52)
TabBar.Size = UDim2.new(1, -16, 0, 32)
TabBar.BackgroundTransparency = 1
TabBar.BorderSizePixel = 0
TabBar.ScrollBarThickness = 0
TabBar.ScrollingDirection = Enum.ScrollingDirection.X
TabBar.CanvasSize = UDim2.new(0, 0, 0, 0)
TabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
TabBar.ZIndex = 11
local tabLayout = Instance.new("UIListLayout", TabBar)
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 5)

-- VÙNG NỘI DUNG
local ContentHolder = Instance.new("Frame", Window)
ContentHolder.Position = UDim2.new(0, 8, 0, 88)
ContentHolder.Size = UDim2.new(1, -16, 1, -96)
ContentHolder.BackgroundTransparency = 1
ContentHolder.ZIndex = 11

-- ===== HÀM TẠO TAB & PHẦN TỬ =====
local function createTab(tabName)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(82, 28)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = tabName; btn.TextColor3 = Theme.SubText
    btn.TextSize = 11; btn.Font = Enum.Font.GothamBold
    btn.ZIndex = 12
    btn.Parent = TabBar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.ScrollBarThickness = 4
    frame.ScrollBarImageColor3 = Theme.Accent
    frame.ScrollingDirection = Enum.ScrollingDirection.Y
    frame.CanvasSize = UDim2.new(0, 0, 0, 0)
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.Visible = false
    frame.ZIndex = 11
    frame.Parent = ContentHolder

    local pad = Instance.new("UIPadding", frame)
    pad.PaddingTop = UDim.new(0, 2); pad.PaddingBottom = UDim.new(0, 20)
    local lay = Instance.new("UIListLayout", frame)
    lay.Padding = UDim.new(0, 6); lay.SortOrder = Enum.SortOrder.LayoutOrder

    TabButtons[tabName] = btn
    TabFrames[tabName] = frame

    btn.MouseButton1Click:Connect(function()
        for n, f in pairs(TabFrames) do f.Visible = (n == tabName) end
        for n, b in pairs(TabButtons) do
            TweenService:Create(b, TweenInfo.new(0.12), {
                BackgroundColor3 = (n == tabName) and Theme.Accent or Theme.Card,
                TextColor3 = (n == tabName) and Color3.new(1,1,1) or Theme.SubText
            }):Play()
        end
    end)
    return frame
end

local function addSection(parent, title)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(1, -4, 0, 20)
    lbl.BackgroundTransparency = 1
    lbl.Text = "  " .. title:upper()
    lbl.TextColor3 = Theme.Accent
    lbl.TextSize = 10; lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
end

local function addToggle(parent, text, default, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, -4, 0, 40)
    card.BackgroundColor3 = Theme.Card
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = Theme.Stroke; stroke.Thickness = 1; stroke.Transparency = 0.5

    local lbl = Instance.new("TextLabel", card)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.Size = UDim2.new(1, -68, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(40, 22)
    track.Position = UDim2.new(1, -50, 0.5, -11)
    track.BackgroundColor3 = Color3.fromRGB(50, 60, 82)
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(16, 16)
    knob.Position = UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = default or false
    local function render(anim)
        local goalTrack = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        local goalPos = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
        if anim then
            TweenService:Create(track, TweenInfo.new(0.15), {BackgroundColor3 = goalTrack}):Play()
            TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Back), {Position = goalPos}):Play()
        else
            track.BackgroundColor3 = goalTrack; knob.Position = goalPos
        end
    end
    render(false)
    hit.MouseButton1Click:Connect(function()
        on = not on; render(true)
        if callback then callback(on) end
    end)
end

local function addButton(parent, text, callback, accent)
    local btn = Instance.new("TextButton", parent)
    btn.Size = UDim2.new(1, -4, 0, 36)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = "   " .. text
    btn.TextColor3 = Theme.Text
    btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold
    btn.TextXAlignment = Enum.TextXAlignment.Left
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)
    local st = Instance.new("UIStroke", btn)
    st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.4
    btn.MouseButton1Click:Connect(function() if callback then callback() end end)
end

local function addChoice(parent, title, values, current, setter)
    local wrap = Instance.new("Frame", parent)
    wrap.Size = UDim2.new(1, -4, 0, 58)
    wrap.BackgroundColor3 = Theme.Card
    wrap.BorderSizePixel = 0
    Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 9)

    local lbl = Instance.new("TextLabel", wrap)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 3)
    lbl.Size = UDim2.new(1, -20, 0, 18)
    lbl.Text = title; lbl.TextColor3 = Theme.SubText; lbl.TextSize = 10
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left

    local row = Instance.new("Frame", wrap)
    row.Position = UDim2.new(0, 8, 0, 23)
    row.Size = UDim2.new(1, -16, 0, 28)
    row.BackgroundTransparency = 1
    local hl = Instance.new("UIListLayout", row)
    hl.FillDirection = Enum.FillDirection.Horizontal
    hl.Padding = UDim.new(0, 5)

    for _, v in ipairs(values) do
        local b = Instance.new("TextButton", row)
        b.Size = UDim2.fromOffset(48, 26)
        b.BackgroundColor3 = (v == current) and Theme.Accent or Color3.fromRGB(42, 50, 68)
        b.Text = tostring(v); b.TextColor3 = Color3.new(1,1,1)
        b.TextSize = 11; b.Font = Enum.Font.GothamBold
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
        b.MouseButton1Click:Connect(function()
            setter(v)
            for _, c in ipairs(row:GetChildren()) do
                if c:IsA("TextButton") then c.BackgroundColor3 = Color3.fromRGB(42, 50, 68) end
            end
            b.BackgroundColor3 = Theme.Accent
        end)
    end
end

-- ===== TẠO CÁC TAB =====
local TabTongQuan = createTab("Tổng Quan")
local TabESP      = createTab("ESP")
local TabDiChuyen = createTab("Di Chuyển")
local TabBay      = createTab("Bay")
local TabTuDong   = createTab("Tự Động")
local TabBaoVe    = createTab("Bảo Vệ")
local TabCaiDat   = createTab("Cài Đặt")

-- 1. TỔNG QUAN
addSection(TabTongQuan, "Thao tác nhanh")
addButton(TabTongQuan, "🧀 Tele đến Phô mai gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Cheeses) then notify("Teleport", "Đã tới phô mai gần nhất", Theme.Gold) end
end, Theme.Gold)
addButton(TabTongQuan, "🚪 Tele đến Cửa gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Doors) then notify("Teleport", "Đã tới cửa gần nhất", Color3.fromRGB(255,140,0)) end
end)
addButton(TabTongQuan, "🏁 Tele đến Lối thoát gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Exits) then notify("Teleport", "Đã tới lối thoát!", Theme.Success) end
end, Theme.Success)
addButton(TabTongQuan, "🔄 Quét lại toàn bộ Map", function()
    scanWorld()
    notify("Hệ thống", "Đã quét lại vật thể", Theme.Accent)
end)

-- 2. ESP
addSection(TabESP, "Hiển thị & Khoảng cách")
addToggle(TabESP, "Hiện khoảng cách [xxm]", true, function(v) State.ESP_Distance = v end)
addToggle(TabESP, "ESP Phô mai", false, function(v) State.ESP_Cheese = v; if v then scanWorld() end end)
addToggle(TabESP, "ESP Chuột săn (Quái)", false, function(v) State.ESP_Rat = v; if v then scanWorld() end end)
addToggle(TabESP, "ESP Chìa khóa / Cần gạt", false, function(v) State.ESP_Key = v; if v then scanWorld() end end)
addToggle(TabESP, "ESP Cửa", false, function(v) State.ESP_Door = v; if v then scanWorld() end end)
addToggle(TabESP, "ESP Lối thoát", false, function(v) State.ESP_Exit = v; if v then scanWorld() end end)
addToggle(TabESP, "ESP Người chơi khác", false, function(v) State.ESP_Player = v end)
addButton(TabESP, "❌ Tắt toàn bộ ESP", function()
    clearAllESP()
    State.ESP_Cheese, State.ESP_Rat, State.ESP_Key, State.ESP_Door, State.ESP_Exit, State.ESP_Player = false,false,false,false,false,false
    notify("ESP", "Đã tắt toàn bộ ESP", Theme.Danger)
end, Theme.Danger)

-- 3. DI CHUYỂN
addSection(TabDiChuyen, "Tốc độ & Nhảy")
addChoice(TabDiChuyen, "Tốc độ đi bộ", {16, 30, 60, 100, 200}, 16, function(v) State.WalkSpeed = v end)
addChoice(TabDiChuyen, "Lực nhảy", {50, 80, 120, 200}, 50, function(v) State.JumpPower = v end)
addToggle(TabDiChuyen, "Nhảy vô hạn", false, function(v) State.InfiniteJump = v end)
addToggle(TabDiChuyen, "Noclip (Xuyên tường)", false, function(v) State.Noclip = v end)

-- 4. BAY
addSection(TabBay, "Chế độ bay (Mobile)")
addToggle(TabBay, "Bật Bay (dùng cần gạt + nút nổi)", false, function(v)
    State.Fly = v
    if v then
        startFly()
        if FlyPanel then FlyPanel.Visible = true end
        notify("Bay", "Đã bật bay. Dùng nút ▲ ▼ bên phải", Theme.Accent)
    else
        stopFly()
        notify("Bay", "Đã tắt bay", Theme.SubText)
    end
end)
addChoice(TabBay, "Tốc độ bay", {30, 60, 100, 160, 250}, 60, function(v) State.FlySpeed = v end)
addButton(TabBay, "🛑 Dừng bay khẩn cấp", function()
    stopFly(); notify("Bay", "Đã dừng bay", Theme.Danger)
end, Theme.Danger)

-- 5. TỰ ĐỘNG
addSection(TabTuDong, "Tự động hóa")
addToggle(TabTuDong, "Tự động nhặt phô mai", false, function(v)
    State.AutoCheese = v
    if v then scanWorld(); notify("Auto", "Đang tự động thu thập phô mai", Theme.Gold) end
end)
addButton(TabTuDong, "🧀 Gom phô mai 1 lần ngay", function()
    scanWorld()
    for _, ch in ipairs(Cache.Cheeses) do
        if ch and ch.Parent then teleportToPart(ch); task.wait(0.08) end
    end
    notify("Auto", "Đã gom xong phô mai hiện có", Theme.Gold)
end)

-- 6. BẢO VỆ
addSection(TabBaoVe, "Bảo vệ & Anti")
addToggle(TabBaoVe, "Bất tử (Godmode)", false, function(v)
    State.Godmode = v
    notify("Bảo vệ", v and "Đã bật bất tử" or "Đã tắt bất tử", v and Theme.Success or Theme.SubText)
end)
addToggle(TabBaoVe, "Anti-AFK (Chống treo máy)", true, function(v) State.AntiAFK = v end)
addToggle(TabBaoVe, "Anti-Void (Chống rơi vực)", true, function(v) State.AntiVoid = v end)
addToggle(TabBaoVe, "Anti-Kick cơ bản", true, function(v) State.AntiKick = v end)

-- 7. CÀI ĐẶT
addSection(TabCaiDat, "Kích thước Menu")
addChoice(TabCaiDat, "Cỡ giao diện", {"Nhỏ", "Vừa", "Lớn"}, "Vừa", function(v)
    if v == "Nhỏ" then WindowSizeFactor = 0.82
    elseif v == "Vừa" then WindowSizeFactor = 1
    else WindowSizeFactor = 1.16 end
    updateBaseScale()
    notify("Giao diện", "Đã đổi cỡ: " .. v, Theme.Accent)
end)

addSection(TabCaiDat, "Ánh sáng & Khôi phục")
addButton(TabCaiDat, "☀️ Bật Fullbright", function()
    Lighting.Ambient = Color3.fromRGB(255,255,255)
    Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
    Lighting.Brightness = 2
    notify("Cài đặt", "Đã bật Fullbright", Theme.Gold)
end)
addButton(TabCaiDat, "🌙 Tắt Fullbright", function()
    Lighting.Ambient = State.OrigLighting.Ambient
    Lighting.OutdoorAmbient = State.OrigLighting.OutdoorAmbient
    Lighting.Brightness = State.OrigLighting.Brightness
    notify("Cài đặt", "Đã khôi phục ánh sáng", Theme.SubText)
end)
addButton(TabCaiDat, "🛠️ Khôi phục nhân vật (Fix kẹt)", function()
    stopFly(); State.Noclip = false
    local c = getChar()
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
        end
    end
    notify("Fix lỗi", "Đã khôi phục va chạm & tắt bay/noclip", Theme.Success)
end, Theme.Success)

-- ===== BẢNG ĐIỀU KHIỂN BAY NỔI =====
FlyPanel = Instance.new("Frame")
FlyPanel.Name = "FlyPad"
FlyPanel.Size = UDim2.fromOffset(64, 190)
FlyPanel.Position = UDim2.new(1, -76, 0.5, -95)
FlyPanel.BackgroundColor3 = Theme.Panel
FlyPanel.BackgroundTransparency = 0.1
FlyPanel.Visible = false
FlyPanel.ZIndex = 40
FlyPanel.Parent = ScreenGui
Instance.new("UICorner", FlyPanel).CornerRadius = UDim.new(0, 32)
local fpStroke = Instance.new("UIStroke", FlyPanel)
fpStroke.Color = Theme.Accent; fpStroke.Thickness = 1.4; fpStroke.Transparency = 0.3
makeDraggable(FlyPanel, FlyPanel)

local function makeRoundBtn(txt, y, color, down, up)
    local b = Instance.new("TextButton", FlyPanel)
    b.Size = UDim2.fromOffset(44, 44)
    b.Position = UDim2.new(0.5, -22, 0, y)
    b.BackgroundColor3 = color
    b.Text = txt; b.TextColor3 = Color3.new(1,1,1)
    b.TextSize = 11; b.Font = Enum.Font.GothamBold
    b.ZIndex = 41
    Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if down then down() end
        end
    end)
    b.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            if up then up() end
        end
    end)
    return b
end

makeRoundBtn("▲", 10, Theme.Accent, function() State.FlyUp = true end, function() State.FlyUp = false end)
makeRoundBtn("▼", 66, Theme.Accent, function() State.FlyDown = true end, function() State.FlyDown = false end)
makeRoundBtn("✕", 122, Theme.Danger, function() stopFly() end, nil)

-- ===== QUẢN LÝ THU NHỎ / ĐÓNG / MỞ =====
local UIMode = "normal" -- "normal" | "minimized" | "closed"

local function setUIMode(mode)
    UIMode = mode
    if mode == "normal" then
        Window.Visible = true
        MiniBar.Visible = false
        FAB.BackgroundColor3 = Theme.Accent
        FAB.Text = "⚡"
    elseif mode == "minimized" then
        Window.Visible = false
        MiniBar.Visible = true
        FAB.BackgroundColor3 = Theme.Accent2
        FAB.Text = "☰"
    else -- closed
        Window.Visible = false
        MiniBar.Visible = false
        FAB.BackgroundColor3 = Theme.Accent2
        FAB.Text = "⚡"
    end
end

-- Nút FAB: chạm để mở/đóng (nếu vừa kéo thì không đổi)
FAB.MouseButton1Click:Connect(function()
    if fabMoved then fabMoved = false; return end
    if UIMode == "normal" then
        setUIMode("closed")
    else
        setUIMode("normal")
    end
end)

MinBtn.MouseButton1Click:Connect(function()
    setUIMode("minimized")
end)

ExpandBtn.MouseButton1Click:Connect(function()
    setUIMode("normal")
end)

CloseBtn.MouseButton1Click:Connect(function()
    setUIMode("closed")
    notify("Hệ thống", "Đã đóng menu. Bấm ⚡ để mở lại", Theme.Accent)
end)

-- Nút đổi cỡ nhanh trên Header (xoay vòng Nhỏ -> Vừa -> Lớn)
local sizeSteps = {"Nhỏ", "Vừa", "Lớn"}
local sizeIdx = 2
SizeBtn.MouseButton1Click:Connect(function()
    sizeIdx = sizeIdx + 1
    if sizeIdx > #sizeSteps then sizeIdx = 1 end
    local mode = sizeSteps[sizeIdx]
    if mode == "Nhỏ" then WindowSizeFactor = 0.82
    elseif mode == "Vừa" then WindowSizeFactor = 1
    else WindowSizeFactor = 1.16 end
    updateBaseScale()
    notify("Kích thước", "Cỡ menu: " .. mode, Theme.Accent)
end)

-- Khởi tạo tab mặc định
TabFrames["Tổng Quan"].Visible = true
TabButtons["Tổng Quan"].BackgroundColor3 = Theme.Accent
TabButtons["Tổng Quan"].TextColor3 = Color3.new(1,1,1)

if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateBaseScale)
end
updateBaseScale()
setUIMode("normal")

-- ===== VÒNG LẶP CHÍNH =====
scanWorld()

task.spawn(function()
    while task.wait(0.15) do
        updateESP()
        updateNoclip()
        applyStats()

        if State.Godmode then
            local h = getHum()
            if h then
                if h.MaxHealth < 100000 then h.MaxHealth = 100000 end
                if h.Health < h.MaxHealth then h.Health = h.MaxHealth end
            end
        end

        if State.AutoCheese then
            for _, ch in ipairs(Cache.Cheeses) do
                if ch and ch.Parent then teleportToPart(ch); task.wait(0.08) end
            end
        end
    end
end)

-- Anti-AFK & Anti-Void
pcall(function()
    LocalPlayer.Idled:Connect(function()
        if State.AntiAFK then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController(); vu:ClickButton2(Vector2.new())
        end
    end)
end)

RunService.Heartbeat:Connect(function()
    local hrp = getHRP(); if not hrp then return end
    local hum = getHum()
    if hum and hum.FloorMaterial ~= Enum.Material.Air and hrp.Position.Y > 5 then
        lastSafeCFrame = hrp.CFrame
    end
    if State.AntiVoid and (hrp.Position.Y < -50 or hrp.Position.Y < (Workspace.FallenPartsDestroyHeight + 30)) then
        if lastSafeCFrame then
            markSelfTP()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
        end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if State.InfiniteJump and not State.Fly then
        local h = getHum()
        if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    table.clear(origCanCollide)
    stopFly()
    applyStats()
end)

task.delay(0.4, function()
    notify("Cheese Escape v6.1", "Đã sửa nút Thu nhỏ (—) & Đóng (×). Kéo thanh tiêu đề để di chuyển.", Theme.Success)
end)

print("[Cheese Escape v6.1] Đã tải! Có Thu nhỏ, Đóng, Chỉnh cỡ và Fix chạm Mobile.")
