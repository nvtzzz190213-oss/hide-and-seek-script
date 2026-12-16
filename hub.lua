
--[[
    HIDE & SEEK EXTREME
    MOBILE PRO v5.0
    Android Executor
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- Cleanup
local old = PlayerGui:FindFirstChild("HSE_MOBILE_PRO")
if old then old:Destroy() end

-- Configuration
local Config = {
    ESP = false,
    InfiniteJump = false,
    Fullbright = false,
    AntiVoid = false,
    WalkSpeed = 16,
    JumpPower = 50
}

local OriginalLighting = {
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime
}

local ESPObjects = {}
local Connections = {}

-- Theme
local Theme = {
    Background = Color3.fromRGB(15, 18, 27),
    Panel = Color3.fromRGB(24, 29, 42),
    Button = Color3.fromRGB(34, 42, 59),
    Accent = Color3.fromRGB(0, 170, 255),
    Green = Color3.fromRGB(30, 180, 115),
    Red = Color3.fromRGB(220, 65, 75),
    Text = Color3.fromRGB(245, 248, 255)
}

-- GUI
local Gui = Instance.new("ScreenGui")
Gui.Name = "HSE_MOBILE_PRO"
Gui.ResetOnSpawn = false
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PlayerGui

local function Corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = obj
end

local function Create(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
end

-- Floating button
local Float = Create("TextButton", {
    Size = UDim2.fromOffset(52, 52),
    Position = UDim2.new(0, 15, 0.4, 0),
    BackgroundColor3 = Theme.Accent,
    Text = "HSE",
    TextColor3 = Theme.Text,
    TextSize = 16,
    Font = Enum.Font.GothamBold
}, Gui)
Corner(Float, 16)

-- Main window
local Main = Create("Frame", {
    Size = UDim2.new(0.88, 0, 0.72, 0),
    Position = UDim2.new(0.06, 0, 0.14, 0),
    BackgroundColor3 = Theme.Background,
    BorderSizePixel = 0,
    Visible = true
}, Gui)
Corner(Main, 16)

local SizeConstraint = Instance.new("UISizeConstraint")
SizeConstraint.MinSize = Vector2.new(280, 300)
SizeConstraint.MaxSize = Vector2.new(500, 650)
SizeConstraint.Parent = Main

-- Header
local Header = Create("Frame", {
    Size = UDim2.new(1, 0, 0, 48),
    BackgroundColor3 = Theme.Panel,
    BorderSizePixel = 0
}, Main)
Corner(Header, 16)

Create("TextLabel", {
    Size = UDim2.new(1, -60, 1, 0),
    Position = UDim2.fromOffset(14, 0),
    BackgroundTransparency = 1,
    Text = "HIDE & SEEK | MOBILE PRO v5.0",
    TextColor3 = Theme.Text,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left
}, Header)

local Close = Create("TextButton", {
    Size = UDim2.fromOffset(35, 32),
    Position = UDim2.new(1, -42, 0, 8),
    BackgroundColor3 = Theme.Red,
    Text = "×",
    TextColor3 = Theme.Text,
    TextSize = 22,
    Font = Enum.Font.GothamBold
}, Header)
Corner(Close, 8)

-- Tabs
local TabBar = Create("Frame", {
    Size = UDim2.new(1, -20, 0, 38),
    Position = UDim2.fromOffset(10, 56),
    BackgroundTransparency = 1
}, Main)

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 5)
TabLayout.Parent = TabBar

local Content = Create("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -105),
    Position = UDim2.fromOffset(10, 100),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new()
}, Main)

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 7)
Layout.Parent = Content

local Padding = Instance.new("UIPadding")
Padding.PaddingBottom = UDim.new(0, 12)
Padding.Parent = Content

-- UI functions
local function ClearContent()
    for _, obj in ipairs(Content:GetChildren()) do
        if not obj:IsA("UIListLayout")
        and not obj:IsA("UIPadding") then
            obj:Destroy()
        end
    end
end

local function Section(name)
    Create("TextLabel", {
        Size = UDim2.new(1, -5, 0, 30),
        BackgroundTransparency = 1,
        Text = "  ◆ " .. name,
        TextColor3 = Theme.Accent,
        TextSize = 14,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    }, Content)
end

local function Button(name, callback)
    local b = Create("TextButton", {
        Size = UDim2.new(1, -5, 0, 39),
        BackgroundColor3 = Theme.Button,
        Text = "  " .. name,
        TextColor3 = Theme.Text,
        TextSize = 13,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left
    }, Content)
    Corner(b, 9)

    b.Activated:Connect(callback)
    return b
end

local function Toggle(name, key)
    local b
    local function Update()
        b.Text = "  " .. name .. "  [" ..
            (Config[key] and "ON" or "OFF") .. "]"
        b.BackgroundColor3 = Config[key]
            and Theme.Green or Theme.Button
    end

    b = Button(name, function()
        Config[key] = not Config[key]
        Update()
    end)
    Update()
    return b
end

local function SliderButtons(name, key, values)
    Section(name)
    for _, value in ipairs(values) do
        Button(tostring(value), function()
            Config[key] = value
            ApplyCharacter()
        end)
    end
end

-- Character
function ApplyCharacter()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    hum.WalkSpeed = Config.WalkSpeed
    hum.UseJumpPower = true
    hum.JumpPower = Config.JumpPower
end

-- ESP
local function RemoveESP(player)
    local h = ESPObjects[player]
    if h then
        h:Destroy()
        ESPObjects[player] = nil
    end
end

local function UpdateESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            if Config.ESP then
                if not ESPObjects[player] then
                    local h = Instance.new("Highlight")
                    h.Name = "HSE_ESP"
                    h.FillColor = Theme.Red
                    h.OutlineColor = Theme.Accent
                    h.FillTransparency = 0.55
                    h.Adornee = player.Character
                    h.Parent = player.Character
                    ESPObjects[player] = h
                elseif ESPObjects[player].Adornee ~= player.Character then
                    ESPObjects[player].Adornee = player.Character
                end
            else
                RemoveESP(player)
            end
        end
    end
end

-- Fullbright
local function SetFullbright(enabled)
    if enabled then
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.Brightness = 3
        Lighting.ClockTime = 14
    else
        for key, value in pairs(OriginalLighting) do
            Lighting[key] = value
        end
    end
end

-- Infinite Jump
Connections.Jump = UIS.JumpRequest:Connect(function()
    if not Config.InfiniteJump then return end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

-- Anti Void: chỉ cảnh báo để tránh can thiệp dịch chuyển phía máy chủ
local lastSafePosition
Connections.Void = RunService.Heartbeat:Connect(function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp then return end

    if hum and hum.FloorMaterial ~= Enum.Material.Air then
        lastSafePosition = hrp.Position
    end

    if Config.AntiVoid and hrp.Position.Y < -50 then
        warn("[HSE] Nhân vật đang rơi khỏi bản đồ!")
    end
end)

-- Tab system
local function MakeTab(name, callback)
    local b = Create("TextButton", {
        Size = UDim2.new(0.32, 0, 1, 0),
        BackgroundColor3 = Theme.Button,
        Text = name,
        TextColor3 = Theme.Text,
        TextSize = 11,
        Font = Enum.Font.GothamBold
    }, TabBar)
    Corner(b, 8)
    b.Activated:Connect(callback)
end

local function HomeTab()
    ClearContent()
    Section("TRẠNG THÁI")
    Button("Hide & Seek Mobile Pro v5.0", function() end)
    Toggle("ESP Highlight", "ESP")
    Toggle("Infinite Jump", "InfiniteJump")
    Toggle("Anti Void cảnh báo", "AntiVoid")
    Toggle("Fullbright", "Fullbright").Activated:Connect(function()
        SetFullbright(Config.Fullbright)
    end)
end

local function CharacterTab()
    ClearContent()
    Section("TÙY CHỈNH NHÂN VẬT")

    SliderButtons("WalkSpeed", "WalkSpeed", {16, 24, 30, 40, 50})
    SliderButtons("JumpPower", "JumpPower", {50, 65, 80, 100, 120})
end

local function SettingsTab()
    ClearContent()
    Section("CÀI ĐẶT")
    Button("Khôi phục cấu hình mặc định", function()
        Config.WalkSpeed = 16
        Config.JumpPower = 50
        Config.ESP = false
        Config.InfiniteJump = false
        Config.AntiVoid = false
        Config.Fullbright = false

        SetFullbright(false)
        ApplyCharacter()
        UpdateESP()
        HomeTab()
    end)

    Button("Đóng giao diện", function()
        Main.Visible = false
    end)
end

MakeTab("HOME", HomeTab)
MakeTab("PLAYER", CharacterTab)
MakeTab("SETTINGS", SettingsTab)

HomeTab()

-- Floating menu
Float.Activated:Connect(function()
    Main.Visible = not Main.Visible
end)

Close.Activated:Connect(function()
    Main.Visible = false
end)

-- Drag support
local dragging = false
local dragStart, startPos

Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = Main.Position
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and (
        input.UserInputType == Enum.UserInputType.Touch
        or input.UserInputType == Enum.UserInputType.MouseMovement
    ) then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPos.X.Scale,
            startPos.X.Offset + delta.X,
            startPos.Y.Scale,
            startPos.Y.Offset + delta.Y
        )
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.Touch
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

-- Player events
Players.PlayerRemoving:Connect(RemoveESP)

Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(function()
        task.wait(1)
        UpdateESP()
    end)
end)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    ApplyCharacter()
    UpdateESP()
end)

-- Main loop
Connections.Main = RunService.Heartbeat:Connect(function()
    UpdateESP()
end)

print("[HSE MOBILE PRO v5.0] Loaded successfully!")
