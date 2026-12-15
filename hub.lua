-- [[ CHEESE ESCAPE HUB v6.0 - MODERN PRO UI (Mobile + Tiếng Việt) ]]
-- Tự chứa 100% (Không cần thư viện ngoài) | Delta Executor

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

-- Xóa GUI cũ nếu chạy lại
local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("CheeseEscapeMenu") then
    playerGui.CheeseEscapeMenu:Destroy()
end

-- ===== BẢNG MÀU HIỆN ĐẠI =====
local Theme = {
    Bg        = Color3.fromRGB(13, 16, 23),
    Panel     = Color3.fromRGB(20, 25, 36),
    Card      = Color3.fromRGB(28, 34, 48),
    CardHover = Color3.fromRGB(36, 44, 62),
    Accent    = Color3.fromRGB(88, 166, 255), -- Xanh cyan hiện đại
    Accent2   = Color3.fromRGB(138, 92, 255), -- Tím neon
    Success   = Color3.fromRGB(46, 204, 113),
    Danger    = Color3.fromRGB(231, 76, 60),
    Gold      = Color3.fromRGB(255, 205, 60),
    Text      = Color3.fromRGB(242, 246, 255),
    SubText   = Color3.fromRGB(148, 163, 184),
    Stroke    = Color3.fromRGB(48, 58, 80)
}

-- ===== TRẠNG THÁI HỆ THỐNG =====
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
local ActiveTabName = "Tổng Quan"
local TabFrames, TabButtons = {}, {}

-- ===== HÀM HỖ TRỢ NHÂN VẬT =====
local function getChar() return LocalPlayer.Character end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function isLocalPart(obj) local c = getChar(); return c and obj:IsDescendantOf(c) or false end
local function markSelfTP() allowTPUntil = os.clock() + 0.35 end

-- ===== HỆ THỐNG THÔNG BÁO (TOAST) =====
local ToastContainer -- khởi tạo sau khi có ScreenGui
local function notify(title, msg, color)
    if not ToastContainer then return end
    color = color or Theme.Accent
    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(1, -20, 0, 46)
    toast.BackgroundColor3 = Theme.Panel
    toast.BackgroundTransparency = 0.05
    toast.Parent = ToastContainer
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", toast)
    stroke.Color = color; stroke.Thickness = 1.2; stroke.Transparency = 0.3
    local bar = Instance.new("Frame", toast)
    bar.Size = UDim2.new(0, 4, 1, -12); bar.Position = UDim2.new(0, 6, 0, 6)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
    local t1 = Instance.new("TextLabel", toast)
    t1.BackgroundTransparency = 1; t1.Position = UDim2.new(0, 18, 0, 5)
    t1.Size = UDim2.new(1, -24, 0, 18); t1.Text = title
    t1.TextColor3 = Theme.Text; t1.Font = Enum.Font.GothamBold; t1.TextSize = 13
    t1.TextXAlignment = Enum.TextXAlignment.Left
    local t2 = Instance.new("TextLabel", toast)
    t2.BackgroundTransparency = 1; t2.Position = UDim2.new(0, 18, 0, 22)
    t2.Size = UDim2.new(1, -24, 0, 18); t2.Text = msg
    t2.TextColor3 = Theme.SubText; t2.Font = Enum.Font.Gotham; t2.TextSize = 11
    t2.TextXAlignment = Enum.TextXAlignment.Left
    toast.Position = UDim2.new(0, 10, 0, -60)
    TweenService:Create(toast, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {Position = UDim2.new(0, 10, 0, 10)}):Play()
    task.delay(2.4, function()
        TweenService:Create(toast, TweenInfo.new(0.25), {Position = UDim2.new(0, 10, 0, -60), BackgroundTransparency = 1}):Play()
        task.wait(0.25); toast:Destroy()
    end)
end

-- ===== QUÉT VẬT THỂ =====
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

-- ===== ESP + KHOẢNG CÁCH =====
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
    hl.Name = "CE_ESP_HL"; hl.Adornee = ad
    hl.FillColor = color; hl.OutlineColor = Color3.new(1,1,1)
    hl.FillTransparency = 0.55; hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = ad

    local bb = Instance.new("BillboardGui")
    bb.Name = "CE_ESP_BB"; bb.Adornee = ad
    bb.Size = UDim2.new(0, 130, 0, 30); bb.StudsOffset = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true; bb.MaxDistance = 600; bb.Parent = ad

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
local function stopFly()
    State.Fly, State.FlyUp, State.FlyDown = false, false, false
    if flyBV then flyBV:Destroy(); flyBV = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end
    local hum = getHum()
    if hum then hum.PlatformStand = false end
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

-- ===== LOGIC KHÁC =====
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

-- ===== KHỞI TẠO GUI HIỆN ĐẠI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "CheeseEscapeMenu"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

-- Tự động scale theo màn hình điện thoại
local UIScale = Instance.new("UIScale")
local function updateScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(400, 800)
    local scale = math.clamp(vp.X / 420, 0.78, 1.05)
    UIScale.Scale = scale
end
UIScale.Parent = ScreenGui
updateScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

-- Container thông báo
ToastContainer = Instance.new("Frame")
ToastContainer.Name = "Toasts"
ToastContainer.Size = UDim2.new(0, 300, 0, 120)
ToastContainer.Position = UDim2.new(0.5, -150, 0, 45)
ToastContainer.BackgroundTransparency = 1
ToastContainer.Parent = ScreenGui

-- Hàm kéo thả mượt
local function makeDraggable(frame, handle)
    local dragging, dragInput, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true; dragStart = input.Position; startPos = frame.Position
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
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- ===== NÚT NỔI FAB =====
local FAB = Instance.new("TextButton")
FAB.Name = "FAB"
FAB.Size = UDim2.fromOffset(52, 52)
FAB.Position = UDim2.new(0, 14, 0, 14)
FAB.BackgroundColor3 = Theme.Accent
FAB.Text = "⚡"
FAB.TextColor3 = Color3.new(1, 1, 1)
FAB.TextSize = 24
FAB.Font = Enum.Font.GothamBold
FAB.Parent = ScreenGui
Instance.new("UICorner", FAB).CornerRadius = UDim.new(1, 0)
local fabStroke = Instance.new("UIStroke", FAB)
fabStroke.Color = Color3.new(1,1,1); fabStroke.Transparency = 0.6; fabStroke.Thickness = 1.5
makeDraggable(FAB, FAB)

-- ===== CỬA SỔ CHÍNH =====
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(360, 480)
Window.Position = UDim2.new(0.5, -180, 0.5, -240)
Window.BackgroundColor3 = Theme.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Parent = ScreenGui
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 16)
local winStroke = Instance.new("UIStroke", Window)
winStroke.Color = Theme.Stroke; winStroke.Thickness = 1.4

-- Header
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 54)
Header.BackgroundColor3 = Theme.Panel
Header.BorderSizePixel = 0
Header.Parent = Window
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 16)
makeDraggable(Window, Header)

local Dot = Instance.new("Frame", Header)
Dot.Size = UDim2.fromOffset(8, 8); Dot.Position = UDim2.new(0, 16, 0, 18)
Dot.BackgroundColor3 = Theme.Success; Dot.BorderSizePixel = 0
Instance.new("UICorner", Dot).CornerRadius = UDim.new(1, 0)

local Title = Instance.new("TextLabel", Header)
Title.BackgroundTransparency = 1
Title.Position = UDim2.new(0, 30, 0, 8)
Title.Size = UDim2.new(1, -120, 0, 22)
Title.Text = "CHEESE ESCAPE HUB"
Title.TextColor3 = Theme.Text; Title.Font = Enum.Font.GothamBold; Title.TextSize = 15
Title.TextXAlignment = Enum.TextXAlignment.Left

local SubTitle = Instance.new("TextLabel", Header)
SubTitle.BackgroundTransparency = 1
SubTitle.Position = UDim2.new(0, 30, 0, 28)
SubTitle.Size = UDim2.new(1, -120, 0, 16)
SubTitle.Text = "v6.0 • Modern Pro UI • Mobile Ready"
SubTitle.TextColor3 = Theme.SubText; SubTitle.Font = Enum.Font.Gotham; SubTitle.TextSize = 10
SubTitle.TextXAlignment = Enum.TextXAlignment.Left

local MinBtn = Instance.new("TextButton", Header)
MinBtn.Size = UDim2.fromOffset(30, 30); MinBtn.Position = UDim2.new(1, -70, 0, 12)
MinBtn.BackgroundColor3 = Theme.Card; MinBtn.Text = "—"; MinBtn.TextColor3 = Theme.Text
MinBtn.TextSize = 16; MinBtn.Font = Enum.Font.GothamBold
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 8)

local CloseBtn = Instance.new("TextButton", Header)
CloseBtn.Size = UDim2.fromOffset(30, 30); CloseBtn.Position = UDim2.new(1, -36, 0, 12)
CloseBtn.BackgroundColor3 = Theme.Card; CloseBtn.Text = "×"; CloseBtn.TextColor3 = Theme.Danger
CloseBtn.TextSize = 18; CloseBtn.Font = Enum.Font.GothamBold
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)

-- Thanh Tab ngang
local TabBar = Instance.new("ScrollingFrame", Window)
TabBar.Position = UDim2.new(0, 10, 0, 60)
TabBar.Size = UDim2.new(1, -20, 0, 36)
TabBar.BackgroundTransparency = 1
TabBar.BorderSizePixel = 0
TabBar.ScrollBarThickness = 0
TabBar.CanvasSize = UDim2.new(0, 0, 0, 0)
TabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
local tabLayout = Instance.new("UIListLayout", TabBar)
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)

-- Nội dung chính
local ContentHolder = Instance.new("Frame", Window)
ContentHolder.Position = UDim2.new(0, 10, 0, 102)
ContentHolder.Size = UDim2.new(1, -20, 1, -112)
ContentHolder.BackgroundTransparency = 1

-- Hàm tạo Tab
local function createTab(tabName)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(96, 32)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = tabName
    btn.TextColor3 = Theme.SubText
    btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold
    btn.Parent = TabBar
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)

    local frame = Instance.new("ScrollingFrame")
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.ScrollBarThickness = 4
    frame.ScrollBarImageColor3 = Theme.Accent
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.Visible = false
    frame.Parent = ContentHolder

    local pad = Instance.new("UIPadding", frame)
    pad.PaddingTop = UDim.new(0, 2); pad.PaddingBottom = UDim.new(0, 24)
    local lay = Instance.new("UIListLayout", frame)
    lay.Padding = UDim.new(0, 8); lay.SortOrder = Enum.SortOrder.LayoutOrder

    TabButtons[tabName] = btn
    TabFrames[tabName] = frame

    btn.MouseButton1Click:Connect(function()
        for n, f in pairs(TabFrames) do f.Visible = (n == tabName) end
        for n, b in pairs(TabButtons) do
            TweenService:Create(b, TweenInfo.new(0.15), {
                BackgroundColor3 = (n == tabName) and Theme.Accent or Theme.Card,
                TextColor3 = (n == tabName) and Color3.new(1,1,1) or Theme.SubText
            }):Play()
        end
        ActiveTabName = tabName
    end)
    return frame
end

-- Hàm tạo phần tử UI
local function addSection(parent, title)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(1, -4, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Text = "  " .. title:upper()
    lbl.TextColor3 = Theme.Accent
    lbl.TextSize = 11
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
end

-- Toggle Switch hiện đại
local function addToggle(parent, text, default, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, -4, 0, 44)
    card.BackgroundColor3 = Theme.Card
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = Theme.Stroke; stroke.Thickness = 1; stroke.Transparency = 0.5

    local lbl = Instance.new("TextLabel", card)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.Size = UDim2.new(1, -72, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(44, 24)
    track.Position = UDim2.new(1, -54, 0.5, -12)
    track.BackgroundColor3 = Color3.fromRGB(50, 60, 82)
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(18, 18)
    knob.Position = UDim2.new(0, 3, 0.5, -9)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = default or false
    local function render(anim)
        local goalTrack = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        local goalPos = on and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
        if anim then
            TweenService:Create(track, TweenInfo.new(0.18), {BackgroundColor3 = goalTrack}):Play()
            TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {Position = goalPos}):Play()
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

-- Nút bấm hiện đại
local function addButton(parent, text, callback, accent)
    local btn = Instance.new("TextButton", parent)
    btn.Size = UDim2.new(1, -4, 0, 40)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = "   " .. text
    btn.TextColor3 = Theme.Text
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.AutoButtonColor = true
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", btn)
    st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.4
    btn.MouseEnter:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), {BackgroundColor3 = Theme.CardHover}):Play() end)
    btn.MouseLeave:Connect(function() TweenService:Create(btn, TweenInfo.new(0.12), {BackgroundColor3 = Theme.Card}):Play() end)
    btn.MouseButton1Click:Connect(function() if callback then callback() end end)
end

-- Hàng chọn giá trị (Segmented Pills)
local function addChoice(parent, title, values, current, setter)
    local wrap = Instance.new("Frame", parent)
    wrap.Size = UDim2.new(1, -4, 0, 64)
    wrap.BackgroundColor3 = Theme.Card
    wrap.BorderSizePixel = 0
    Instance.new("UICorner", wrap).CornerRadius = UDim.new(0, 10)

    local lbl = Instance.new("TextLabel", wrap)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.Size = UDim2.new(1, -24, 0, 20)
    lbl.Text = title; lbl.TextColor3 = Theme.SubText; lbl.TextSize = 11
    lbl.Font = Enum.Font.Gotham; lbl.TextXAlignment = Enum.TextXAlignment.Left

    local row = Instance.new("Frame", wrap)
    row.Position = UDim2.new(0, 10, 0, 26)
    row.Size = UDim2.new(1, -20, 0, 30)
    row.BackgroundTransparency = 1
    local hl = Instance.new("UIListLayout", row)
    hl.FillDirection = Enum.FillDirection.Horizontal
    hl.Padding = UDim.new(0, 6)

    for _, v in ipairs(values) do
        local b = Instance.new("TextButton", row)
        b.Size = UDim2.fromOffset(54, 28)
        b.BackgroundColor3 = (v == current) and Theme.Accent or Color3.fromRGB(42, 50, 68)
        b.Text = tostring(v); b.TextColor3 = Color3.new(1,1,1)
        b.TextSize = 12; b.Font = Enum.Font.GothamBold
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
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
local TabBay      = createTab("Bay (Fly)")
local TabTuDong   = createTab("Tự Động")
local TabBaoVe    = createTab("Bảo Vệ")
local TabCaiDat   = createTab("Cài Đặt")

-- 1. TAB TỔNG QUAN
addSection(TabTongQuan, "Trạng thái nhanh")
addButton(TabTongQuan, "⚡ Tele đến Phô mai gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Cheeses) then notify("Teleport", "Đã dịch chuyển tới phô mai gần nhất", Theme.Gold) end
end, Theme.Gold)

addButton(TabTongQuan, "🚪 Tele đến Cửa gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Doors) then notify("Teleport", "Đã tới cửa gần nhất", Color3.fromRGB(255,140,0)) end
end)

addButton(TabTongQuan, "🏁 Tele đến Lối thoát gần nhất", function()
    scanWorld()
    if teleportNearest(Cache.Exits) then notify("Teleport", "Đã tới lối thoát!", Theme.Success) end
end)

addButton(TabTongQuan, "🔄 Quét lại toàn bộ bản đồ", function()
    scanWorld()
    notify("Hệ thống", "Đã quét lại vật thể trong map", Theme.Accent)
end)

-- 2. TAB ESP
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
    notify("ESP", "Đã tắt toàn bộ hiển thị ESP", Theme.Danger)
end, Theme.Danger)

-- 3. TAB DI CHUYỂN
addSection(TabDiChuyen, "Tốc độ & Nhảy")
addChoice(TabDiChuyen, "Tốc độ đi bộ (WalkSpeed)", {16, 30, 60, 100, 200}, 16, function(v) State.WalkSpeed = v end)
addChoice(TabDiChuyen, "Lực nhảy (JumpPower)", {50, 80, 120, 200}, 50, function(v) State.JumpPower = v end)
addToggle(TabDiChuyen, "Nhảy vô hạn", false, function(v) State.InfiniteJump = v end)
addToggle(TabDiChuyen, "Noclip (Xuyên tường)", false, function(v) State.Noclip = v end)

-- 4. TAB BAY
addSection(TabBay, "Chế độ bay (Mobile)")
addToggle(TabBay, "Bật Bay (Dùng cần gạt + nút nổi)", false, function(v)
    State.Fly = v
    if v then startFly(); FlyPanel.Visible = true; notify("Bay", "Đã bật chế độ bay", Theme.Accent)
    else stopFly(); FlyPanel.Visible = false; notify("Bay", "Đã tắt chế độ bay", Theme.SubText) end
end)
addChoice(TabBay, "Tốc độ bay", {30, 60, 100, 160, 250}, 60, function(v) State.FlySpeed = v end)
addButton(TabBay, "🛑 Dừng bay khẩn cấp", function()
    stopFly(); FlyPanel.Visible = false
    notify("Bay", "Đã dừng bay", Theme.Danger)
end, Theme.Danger)

-- 5. TAB TỰ ĐỘNG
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
    notify("Auto", "Đã tele nhặt xong phô mai hiện có", Theme.Gold)
end)

-- 6. TAB BẢO VỆ
addSection(TabBaoVe, "Bảo vệ nhân vật & Anti")
addToggle(TabBaoVe, "Bất tử (Godmode)", false, function(v)
    State.Godmode = v
    notify("Bảo vệ", v and "Đã bật bất tử" or "Đã tắt bất tử", v and Theme.Success or Theme.SubText)
end)
addToggle(TabBaoVe, "Anti-AFK (Chống treo máy)", true, function(v) State.AntiAFK = v end)
addToggle(TabBaoVe, "Anti-Void (Chống rơi vực)", true, function(v) State.AntiVoid = v end)
addToggle(TabBaoVe, "Anti-Kick cơ bản", true, function(v) State.AntiKick = v end)

-- 7. TAB CÀI ĐẶT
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
    notify("Cài đặt", "Đã khôi phục ánh sáng gốc", Theme.SubText)
end)
addButton(TabCaiDat, "🛠️ Khôi phục nhân vật (Fix kẹt)", function()
    stopFly(); FlyPanel.Visible = false; State.Noclip = false
    local c = getChar()
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
        end
    end
    notify("Fix lỗi", "Đã khôi phục va chạm & tắt bay/noclip", Theme.Success)
end)

-- ===== BẢNG ĐIỀU KHIỂN BAY NỔI (FLY PAD) =====
FlyPanel = Instance.new("Frame")
FlyPanel.Name = "FlyPad"
FlyPanel.Size = UDim2.fromOffset(72, 210)
FlyPanel.Position = UDim2.new(1, -86, 0.5, -105)
FlyPanel.BackgroundColor3 = Theme.Panel
FlyPanel.BackgroundTransparency = 0.1
FlyPanel.Visible = false
FlyPanel.Parent = ScreenGui
Instance.new("UICorner", FlyPanel).CornerRadius = UDim.new(0, 36)
local fpStroke = Instance.new("UIStroke", FlyPanel)
fpStroke.Color = Theme.Accent; fpStroke.Thickness = 1.5; fpStroke.Transparency = 0.3
makeDraggable(FlyPanel, FlyPanel)

local function makeRoundBtn(txt, y, color, down, up)
    local b = Instance.new("TextButton", FlyPanel)
    b.Size = UDim2.fromOffset(52, 52)
    b.Position = UDim2.new(0.5, -26, 0, y)
    b.BackgroundColor3 = color
    b.Text = txt; b.TextColor3 = Color3.new(1,1,1)
    b.TextSize = 12; b.Font = Enum.Font.GothamBold
    Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then down() end
    end)
    b.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then if up then up() end end
    end)
    return b
end

makeRoundBtn("▲", 12, Theme.Accent, function() State.FlyUp = true end, function() State.FlyUp = false end)
makeRoundBtn("▼", 78, Theme.Accent, function() State.FlyDown = true end, function() State.FlyDown = false end)
makeRoundBtn("STOP", 144, Theme.Danger, function() stopFly(); FlyPanel.Visible = false end, nil)

-- ===== VÒNG LẶP CHÍNH & ANTI =====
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

-- Anti-AFK & Lưu vị trí an toàn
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
    if FlyPanel then FlyPanel.Visible = false end
    applyStats()
end)

-- ===== ĐIỀU KHIỂN ĐÓNG/MỞ CỬA SỔ =====
local function selectInitialTab()
    TabFrames["Tổng Quan"].Visible = true
    TabButtons["Tổng Quan"].BackgroundColor3 = Theme.Accent
    TabButtons["Tổng Quan"].TextColor3 = Color3.new(1,1,1)
end
selectInitialTab()

local isOpen = true
local function setOpen(v)
    isOpen = v
    Window.Visible = v
    TweenService:Create(FAB, TweenInfo.new(0.18), {BackgroundColor3 = v and Theme.Accent or Theme.Accent2}):Play()
end

FAB.MouseButton1Click:Connect(function() setOpen(not isOpen) end)
MinBtn.MouseButton1Click:Connect(function() setOpen(false) end)
CloseBtn.MouseButton1Click:Connect(function()
    setOpen(false)
    notify("Hệ thống", "Đã ẩn menu. Bấm nút ⚡ để mở lại", Theme.Accent)
end)

task.delay(0.5, function()
    notify("Cheese Escape v6.0", "Menu hiện đại đã sẵn sàng! Bấm ⚡ để ẩn/hiện.", Theme.Success)
end)

print("[Cheese Escape v6.0 Modern UI] Đã tải thành công!")
