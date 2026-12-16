--[[
    PETAPETA AUTO HUB v1.0
    Tự động hóa cho game kinh dị PETAPETA (Omochi_Studio)
    Tương thích: Delta Executor (Mobile + PC)
    Tính năng: ESP, Auto Complete, Teleport, Speed, Cảnh báo
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("PetapetaAutoGui") then
    playerGui.PetapetaAutoGui:Destroy()
end

-- ===== MÀU SẮC (LIGHT UI) =====
local C = {
    Bg      = Color3.fromRGB(244,246,249),
    White   = Color3.fromRGB(255,255,255),
    Sidebar = Color3.fromRGB(238,242,247),
    Border  = Color3.fromRGB(208,215,224),
    Teal    = Color3.fromRGB(0,184,184),
    TealLight = Color3.fromRGB(224,247,247),
    TextDark = Color3.fromRGB(34,40,49),
    TextGray = Color3.fromRGB(105,115,130),
    Red     = Color3.fromRGB(225,70,70),
    Green   = Color3.fromRGB(40,180,99),
    Gold    = Color3.fromRGB(245,180,40)
}

-- ===== TRẠNG THÁI =====
local S = {
    -- ESP
    ESP_Petapeta = false, ESP_Key = false, ESP_Box = false,
    ESP_Safe = false, ESP_Doll = false, ESP_Item = false,
    ESP_Distance = true, Alert = false,

    -- Tự động
    AutoComplete = false, AutoKey = false, AutoOpen = false,
    AutoOfuda = false, TeleportToItem = false,

    -- Di chuyển
    WalkEnabled = false, WalkSpeed = 35,
    JumpEnabled = false, JumpPower = 80,
    InfiniteJump = false,
    Noclip = false,

    -- Tiện ích
    AntiAFK = true, AntiVoid = true,
    Fullbright = false,

    -- Runtime
    BlockedCount = 0, Logs = {},
    OrigLight = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness }
}

-- ===== BIẾN CỤC BỘ =====
local Lighting = game:GetService("Lighting")
local origCanCollide = {}
local espCache = {}
local petapetaESP = nil
local alertLabel = nil
local alertEdges = {}
local lastSafeCFrame = nil
local allowTPUntil = 0

-- ===== HÀM TIỆN ÍCH =====
local function getChar() return LocalPlayer.Character end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function markTP() allowTPUntil = os.clock() + 0.5 end

local function addLog(msg)
    table.insert(S.Logs, 1, "• " .. msg)
    while #S.Logs > 8 do table.remove(S.Logs) end
end

-- ===== TÌM KIẾM ĐỐI TƯỢNG TRONG GAME =====
local function findPetapeta()
    -- PETAPETA thường là một Model hoặc NPC có tên chứa "petapeta", "peta", hoặc "monster"
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") then
            local n = obj.Name:lower()
            if n:find("petapeta") or n:find("peta") or n:find("monster") or n:find("ghost") then
                local root = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
                if root then return obj, root end
            end
        end
    end
    return nil, nil
end

local function findKeys()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("key") or n:find("chia") or n:find("chìa") then
                table.insert(list, obj)
            end
        end
    end
    return list
end

local function findBoxes()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("box") or n:find("ofuda") or n:find("hop") or n:find("hòm") then
                table.insert(list, obj)
            end
        end
    end
    return list
end

local function findSafes()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("safe") or n:find("ket") or n:find("két") then
                table.insert(list, obj)
            end
        end
    end
    return list
end

local function findDolls()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("doll") or n:find("bup") or n:find("búp") then
                table.insert(list, obj)
            end
        end
    end
    return list
end

local function findItems()
    local list = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("item") or n:find("pickup") or n:find("coin") or n:find("zen") then
                table.insert(list, obj)
            end
        end
    end
    return list
end

-- ===== ESP HỆ THỐNG =====
local function addESP(ad, tag, color)
    if not ad or not ad.Parent or espCache[ad] then return end
    local hl = Instance.new("Highlight")
    hl.Adornee = ad
    hl.FillColor = color
    hl.OutlineColor = Color3.new(1,1,1)
    hl.FillTransparency = 0.5
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = ad

    local bb = Instance.new("BillboardGui")
    bb.Adornee = ad
    bb.Size = UDim2.fromOffset(120, 24)
    bb.StudsOffset = Vector3.new(0, 2.5, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = 500
    bb.Parent = ad

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1,1)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = color
    lbl.TextStrokeTransparency = 0.2
    lbl.TextStrokeColor3 = Color3.new(0,0,0)
    lbl.TextScaled = true
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = tag
    lbl.Parent = bb

    espCache[ad] = {Highlight = hl, Billboard = bb, Label = lbl, Tag = tag, Color = color}
end

local function removeESP(ad)
    local e = espCache[ad]
    if e then
        if e.Highlight then e.Highlight:Destroy() end
        if e.Billboard then e.Billboard:Destroy() end
        espCache[ad] = nil
    end
end

local function clearAllESP()
    for ad in pairs(espCache) do removeESP(ad) end
end

local function updateESP()
    local myHrp = getHRP()
    local myPos = myHrp and myHrp.Position

    -- Dọn dẹp ESP cũ
    for ad in pairs(espCache) do
        if not ad or not ad.Parent then removeESP(ad) end
    end

    -- PETAPETA
    if S.ESP_Petapeta then
        local petapeta, root = findPetapeta()
        if petapeta and root then
            addESP(petapeta, "PETAPETA", C.Red)
        end
    end

    -- Chìa khóa
    if S.ESP_Key then
        for _, key in ipairs(findKeys()) do addESP(key, "Chìa khóa", C.Gold) end
    end

    -- Hòm Ofuda
    if S.ESP_Box then
        for _, box in ipairs(findBoxes()) do addESP(box, "Hòm Ofuda", C.Teal) end
    end

    -- Két sắt
    if S.ESP_Safe then
        for _, safe in ipairs(findSafes()) do addESP(safe, "Két sắt", Color3.fromRGB(255,140,0)) end
    end

    -- Búp bê
    if S.ESP_Doll then
        for _, doll in ipairs(findDolls()) do addESP(doll, "Búp bê", Color3.fromRGB(255,105,180)) end
    end

    -- Vật phẩm
    if S.ESP_Item then
        for _, item in ipairs(findItems()) do addESP(item, "Vật phẩm", C.Green) end
    end

    -- Cập nhật khoảng cách
    if myPos then
        for ad, e in pairs(espCache) do
            local pos
            if ad:IsA("BasePart") then pos = ad.Position
            elseif ad:IsA("Model") then
                local r = ad:FindFirstChild("HumanoidRootPart") or ad:FindFirstChildWhichIsA("BasePart")
                pos = r and r.Position
            end
            if pos then
                local dist = (pos - myPos).Magnitude
                e.Label.Text = S.ESP_Distance and (e.Tag .. " [" .. math.floor(dist) .. "m]") or e.Tag
            end
        end
    end
end

-- ===== CẢNH BÁO NGUY HIỂM =====
local function updateAlert()
    if not S.Alert then
        if alertLabel then alertLabel.Visible = false end
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
        return
    end

    local petapeta, root = findPetapeta()
    local myHrp = getHRP()
    if petapeta and root and myHrp then
        local dist = (root.Position - myHrp.Position).Magnitude
        if dist < 50 then
            local pulse = 0.5 + 0.4 * math.abs(math.sin(os.clock() * 8))
            for _, f in pairs(alertEdges) do f.BackgroundTransparency = pulse end
            if alertLabel then
                alertLabel.Visible = true
                alertLabel.Text = string.format("[!] PETAPETA GẦN: %dm", math.floor(dist))
            end
            return
        end
    end
    if alertLabel then alertLabel.Visible = false end
    for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
end

-- ===== TỰ ĐỘNG HOÀN THÀNH =====
local function autoCompleteLoop()
    task.spawn(function()
        while task.wait(1) do
            if not S.AutoComplete then continue end
            -- Tự động tìm và nhặt chìa khóa, mở hòm, v.v.
            local keys = findKeys()
            if #keys > 0 then
                local hrp = getHRP()
                if hrp then
                    markTP()
                    hrp.CFrame = CFrame.new(keys[1].Position + Vector3.new(0, 3, 0))
                    addLog("Đã tele tới chìa khóa")
                    task.wait(0.5)
                end
            end
            local boxes = findBoxes()
            if #boxes > 0 then
                local hrp = getHRP()
                if hrp then
                    markTP()
                    hrp.CFrame = CFrame.new(boxes[1].Position + Vector3.new(0, 3, 0))
                    addLog("Đã tele tới hòm Ofuda")
                    task.wait(0.5)
                end
            end
        end
    end)
end

-- ===== DI CHUYỂN =====
local function updateMovement()
    local hum = getHum()
    if hum then
        if S.WalkEnabled and not S.Fly then
            hum.WalkSpeed = S.WalkSpeed
        end
        if S.JumpEnabled then
            hum.UseJumpPower = true
            hum.JumpPower = S.JumpPower
        end
    end
end

local function applyNoclip()
    local char = getChar()
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if origCanCollide[part] == nil then
                origCanCollide[part] = part.CanCollide
            end
            if S.Noclip then
                part.CanCollide = false
            else
                part.CanCollide = origCanCollide[part]
            end
        end
    end
end

-- ===== ANTI-AFK & ANTI-VOID =====
local function setupAntiAFK()
    pcall(function()
        LocalPlayer.Idled:Connect(function()
            if S.AntiAFK then
                local vu = game:GetService("VirtualUser")
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
    end)
end

local function updateAntiVoid()
    local hrp = getHRP()
    if not hrp then return end
    local hum = getHum()
    if hum and hum.FloorMaterial ~= Enum.Material.Air and hrp.Position.Y > 5 then
        lastSafeCFrame = hrp.CFrame
    end
    if S.AntiVoid and hrp.Position.Y < -60 then
        if lastSafeCFrame then
            markTP()
            hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
            hrp.AssemblyLinearVelocity = Vector3.zero
            addLog("Anti-Void: Đã cứu")
        end
    end
end

-- ===== GIAO DIỆN =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PetapetaAutoGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 9999
ScreenGui.Parent = playerGui

local UIScale = Instance.new("UIScale", ScreenGui)
local function updateScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(700, 350)
    UIScale.Scale = math.clamp(math.min(vp.X/560, vp.Y/330), 0.62, 0.95)
end
updateScale()

-- Nút bật/tắt ngang
local ToggleBar = Instance.new("TextButton", ScreenGui)
ToggleBar.Size = UDim2.fromOffset(130, 34)
ToggleBar.Position = UDim2.new(0, 10, 0, 60)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ PETAPETA HUB"
ToggleBar.TextColor3 = C.TextDark
ToggleBar.Font = Enum.Font.GothamBold
ToggleBar.TextSize = 11
ToggleBar.ZIndex = 80
local corner = Instance.new("UICorner", ToggleBar); corner.CornerRadius = UDim.new(0, 8)
local stroke = Instance.new("UIStroke", ToggleBar); stroke.Color = C.Teal; stroke.Thickness = 1.5

local uiOpen = true
ToggleBar.MouseButton1Click:Connect(function()
    uiOpen = not uiOpen
    Window.Visible = uiOpen
    ToggleBar.Text = uiOpen and "☰ PETAPETA HUB" or "☰ MỞ MENU"
end)

-- Cửa sổ chính
local Window = Instance.new("Frame", ScreenGui)
Window.Size = UDim2.fromOffset(520, 280)
Window.Position = UDim2.new(0.5, -260, 0.5, -140)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.ZIndex = 10
local wc = Instance.new("UICorner", Window); wc.CornerRadius = UDim.new(0, 10)
local ws = Instance.new("UIStroke", Window); ws.Color = C.Border; ws.Thickness = 1.5

-- Top bar
local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 30)
Top.BackgroundColor3 = C.White
Top.Parent = Window
local tc = Instance.new("UICorner", Top); tc.CornerRadius = UDim.new(0, 10)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(1, -70, 1, 0)
Title.Position = UDim2.fromOffset(30, 0)
Title.BackgroundTransparency = 1
Title.Text = "PETAPETA AUTO • v1.0"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 11

local CloseBtn = Instance.new("TextButton", Top)
CloseBtn.Size = UDim2.fromOffset(24, 24)
CloseBtn.Position = UDim2.new(1, -28, 0.5, -12)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "⏻"
CloseBtn.TextColor3 = C.Red
CloseBtn.TextSize = 16
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.MouseButton1Click:Connect(function()
    uiOpen = false
    Window.Visible = false
    ToggleBar.Text = "☰ MỞ MENU"
end)

-- Sidebar
local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.fromOffset(0, 30)
Sidebar.Size = UDim2.fromOffset(86, 222)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 2
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 3)

local Right = Instance.new("Frame", Window)
Right.Position = UDim2.fromOffset(86, 30)
Right.Size = UDim2.new(1, -86, 1, -60)
Right.BackgroundColor3 = C.White
Right.BorderSizePixel = 0

local Body = Instance.new("ScrollingFrame", Right)
Body.Size = UDim2.fromScale(1, 1)
Body.BackgroundTransparency = 1
Body.ScrollBarThickness = 3
Body.ScrollBarImageColor3 = C.Teal
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y

local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 6)

local Bottom = Instance.new("Frame", Window)
Bottom.Position = UDim2.new(0, 86, 1, -28)
Bottom.Size = UDim2.new(1, -86, 0, 28)
Bottom.BackgroundColor3 = C.Bg

-- Hàm tạo UI
local function addSection(text)
    local l = Instance.new("TextLabel", Body)
    l.Size = UDim2.new(1, 0, 0, 16)
    l.BackgroundTransparency = 1
    l.Text = "  " .. text
    l.TextColor3 = C.TextGray
    l.Font = Enum.Font.GothamBold
    l.TextSize = 9
end

local function addToggle(text, key, callback)
    local b = Instance.new("TextButton", Body)
    b.Size = UDim2.new(1, -4, 0, 27)
    b.BackgroundColor3 = S[key] and C.Teal or C.White
    b.Text = ""
    b.AutoButtonColor = false
    local bc = Instance.new("UICorner", b); bc.CornerRadius = UDim.new(0, 5)
    local bs = Instance.new("UIStroke", b); bs.Color = C.Border; bs.Thickness = 1

    local mark = Instance.new("TextLabel", b)
    mark.Size = UDim2.fromOffset(18, 18)
    mark.Position = UDim2.fromOffset(5, 4)
    mark.BackgroundColor3 = S[key] and C.White or C.Bg
    mark.Text = S[key] and "✓" or ""
    mark.TextColor3 = C.Teal
    mark.Font = Enum.Font.GothamBold
    mark.TextSize = 11

    local txt = Instance.new("TextLabel", b)
    txt.Position = UDim2.fromOffset(26, 0)
    txt.Size = UDim2.new(1, -28, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = text
    txt.TextColor3 = S[key] and C.White or C.TextDark
    txt.Font = Enum.Font.Gotham
    txt.TextSize = 8
    txt.TextXAlignment = Enum.TextXAlignment.Left

    b.MouseButton1Click:Connect(function()
        S[key] = not S[key]
        b.BackgroundColor3 = S[key] and C.Teal or C.White
        mark.Text = S[key] and "✓" or ""
        mark.BackgroundColor3 = S[key] and C.White or C.Bg
        txt.TextColor3 = S[key] and C.White or C.TextDark
        if callback then callback(S[key]) end
    end)
end

local function addButton(text, callback, color)
    local b = Instance.new("TextButton", Body)
    b.Size = UDim2.new(1, -4, 0, 27)
    b.BackgroundColor3 = color or C.TealLight
    b.Text = "  " .. text
    b.TextColor3 = color and C.White or C.Teal
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.TextXAlignment = Enum.TextXAlignment.Left
    local bc = Instance.new("UICorner", b); bc.CornerRadius = UDim.new(0, 5)
    b.MouseButton1Click:Connect(function() if callback then callback() end end)
end

-- Tab buttons
local tabs = {"ESP", "TỰ ĐỘNG", "DI CHUYỂN", "CÀI ĐẶT"}
local tabFrames = {}
for i, name in ipairs(tabs) do
    local b = Instance.new("TextButton", Sidebar)
    b.Size = UDim2.new(1, 0, 0, 25)
    b.BackgroundColor3 = C.Sidebar
    b.Text = name
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.LayoutOrder = i
    b.MouseButton1Click:Connect(function()
        for n, f in pairs(tabFrames) do f.Visible = (n == name) end
        for _, btn in ipairs(Sidebar:GetChildren()) do
            if btn:IsA("TextButton") then
                btn.BackgroundColor3 = (btn.Text == name) and C.Teal or C.Sidebar
                btn.TextColor3 = (btn.Text == name) and C.White or C.TextDark
            end
        end
    end)
    tabFrames[name] = {}
end

-- Tạo nội dung tab
local function createTab(name)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    f.Visible = false
    tabFrames[name] = f
    local l = Instance.new("UIListLayout", f); l.Padding = UDim.new(0, 6)
end

local espTab = createTab("ESP")
addSection("HIỂN THỊ QUA TƯỜNG")
addToggle("ESP PETAPETA (Quái)", "ESP_Petapeta")
addToggle("ESP Chìa khóa", "ESP_Key")
addToggle("ESP Hòm Ofuda", "ESP_Box")
addToggle("ESP Két sắt", "ESP_Safe")
addToggle("ESP Búp bê", "ESP_Doll")
addToggle("ESP Vật phẩm", "ESP_Item")
addToggle("Hiện khoảng cách [m]", "ESP_Distance")

local autoTab = createTab("TỰ ĐỘNG")
addSection("TỰ ĐỘNG HÓA")
addToggle("Auto Complete (Tự động tìm đồ)", "AutoComplete")
addToggle("Auto nhặt chìa khóa", "AutoKey")
addToggle("Auto mở hòm", "AutoOpen")
addToggle("Auto nhặt Ofuda", "AutoOfuda")
addToggle("Teleport tới vật phẩm", "TeleportToItem")
addButton("🚀 CHẠY AUTO NGAY", function()
    S.AutoComplete = true
    S.ESP_Key = true
    addLog("Đã bật Auto Complete")
end, C.Green)

local moveTab = createTab("DI CHUYỂN")
addSection("TỐC ĐỘ & NHẢY")
addToggle("Bật WalkSpeed", "WalkEnabled")
addButton("Tăng tốc độ (35)", function() S.WalkSpeed = 35 end)
addToggle("Bật JumpPower", "JumpEnabled")
addToggle("Nhảy vô hạn", "InfiniteJump")
addToggle("Noclip (Xuyên tường)", "Noclip")

local settingTab = createTab("CÀI ĐẶT")
addSection("BẢO VỆ & TIỆN ÍCH")
addToggle("Anti-AFK", "AntiAFK")
addToggle("Anti-Void", "AntiVoid")
addToggle("Fullbright", "Fullbright")

-- HUD
local HUD = Instance.new("Frame", ScreenGui)
HUD.Size = UDim2.fromOffset(130, 60)
HUD.Position = UDim2.new(0, 10, 1, -70)
HUD.BackgroundColor3 = C.White
local hc = Instance.new("UICorner", HUD); hc.CornerRadius = UDim.new(0, 6)
local hs = Instance.new("UIStroke", HUD); hs.Color = C.Teal; hs.Thickness = 1

local HUDText = Instance.new("TextLabel", HUD)
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.TextDark
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 9
HUDText.TextWrapped = true

-- Chọn tab mặc định
for n, f in pairs(tabFrames) do f.Visible = (n == "ESP") end
for _, btn in ipairs(Sidebar:GetChildren()) do
    if btn:IsA("TextButton") and btn.Text == "ESP" then
        btn.BackgroundColor3 = C.Teal
        btn.TextColor3 = C.White
    end
end

-- Cập nhật HUD
task.spawn(function()
    while task.wait(1) do
        local hum = getHum()
        local pos = getHRP() and getHRP().Position
        HUDText.Text = string.format("HP: %d\nSpeed: %d\nY: %d", hum and hum.Health or 0, hum and hum.WalkSpeed or 0, pos and pos.Y or 0)
    end
end)

-- Khởi tạo
setupAntiAFK()
addLog("Petapeta Auto v1.0 đã sẵn sàng")
print("[PETAPETA Auto v1.0] Đã tải thành công!")
