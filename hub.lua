-- [[ HIDE AND SEEK EXTREME v10.0 - LIGHT UI TEMPLATE (Siêu Nhẹ Mobile) ]]
-- Bố cục: TopBar + Sidebar dọc trái + Lưới 2 cột + BottomBar
-- Tương thích: Delta Executor (PC + Mobile)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local LocalPlayer = Players.LocalPlayer

local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("HideSeekLightGui") then
    playerGui.HideSeekLightGui:Destroy()
end

-- ===== MÀU SẮC LIGHT UI THEO MẪU =====
local C = {
    Bg          = Color3.fromRGB(244, 246, 249),
    White       = Color3.fromRGB(255, 255, 255),
    Sidebar     = Color3.fromRGB(238, 242, 247),
    Border      = Color3.fromRGB(208, 215, 224),
    Teal        = Color3.fromRGB(0, 184, 184),
    TealLight   = Color3.fromRGB(224, 247, 247),
    TextDark    = Color3.fromRGB(34, 40, 49),
    TextGray    = Color3.fromRGB(105, 115, 130),
    CheckBorder = Color3.fromRGB(160, 170, 185),
    Danger      = Color3.fromRGB(230, 70, 70),
    Gold        = Color3.fromRGB(245, 180, 40),
    Success     = Color3.fromRGB(40, 180, 99)
}

-- ===== TRẠNG THÁI =====
local State = {
    -- ESP
    ESP = false,
    ESP_Distance = true,
    ESP_SeekerOnly = false,
    -- Nhân vật
    WalkSpeed = 16,
    JumpPower = 50,
    InfiniteJump = false,
    Noclip = false,
    Invisible = false,
    Godmode = false,
    -- Bay
    Fly = false,
    FlySpeed = 60,
    FlyUp = false,
    FlyDown = false,
    -- Tự động
    AutoCoin = false,
    KillAura = false,
    -- Anti
    AntiAFK = true,
    AntiVoid = true,
    AntiKick = true,
    AntiRemoteBan = true,
    AntiDisconnect = true,
    AntiDetection = true,
    BlockedCount = 0,
    -- Khác
    Logs = {},
    OrigLight = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness
    }
}

local origCanCollide = {}
local espCache = {}
local flyBV, flyGyro = nil, nil
local lastSafeCFrame = nil
local allowTPUntil = 0
local coinsCache = {}
local killRemotes = {}
local uiDirty = false
local safeSpotSaved = false

-- ===== HÀM TIỆN ÍCH =====
local function getChar() return LocalPlayer.Character end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function markTP() allowTPUntil = os.clock() + 0.45 end

local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 8 then table.remove(State.Logs) end
    uiDirty = true
end

-- ===== NHẬN DIỆN NGƯỜI SĂN (SEEKER) =====
local function isSeeker(plr)
    if not plr or plr == LocalPlayer then return false end
    local char = plr.Character
    if not char then return false end
    -- Kiểm tra qua Team, Tool, Name hoặc Highlight/Seeker tag trong game
    local team = plr.Team
    if team and (team.Name:lower():find("seeker") or team.Name:lower():find("hunter") or team.Name:lower():find("săn")) then
        return true
    end
    for _, obj in ipairs(char:GetChildren()) do
        local n = obj.Name:lower()
        if n:find("seeker") or n:find("hunter") or n:find("tag") or n:find("bat") or n:find("sword") then
            return true
        end
    end
    -- Biển báo tên trên đầu (BillboardGui) có chữ Seeker
    local head = char:FindFirstChild("Head")
    if head then
        for _, d in ipairs(head:GetDescendants()) do
            if d:IsA("TextLabel") and (d.Text:lower():find("seeker") or d.Text:lower():find("hunter")) then
                return true
            end
        end
    end
    return false
end

-- ===== ESP + KHOẢNG CÁCH =====
local function removeESPEntry(plr)
    local e = espCache[plr]
    if e then
        if e.highlight then e.highlight:Destroy() end
        if e.billboard then e.billboard:Destroy() end
        espCache[plr] = nil
    end
end

local function clearAllESP()
    for plr in pairs(espCache) do removeESPEntry(plr) end
end

local function updateESP()
    if not State.ESP then
        if next(espCache) then clearAllESP() end
        return
    end

    local myHrp = getHRP()
    local myPos = myHrp and myHrp.Position

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local seeker = isSeeker(plr)
            local shouldShow = (not State.ESP_SeekerOnly) or seeker

            if shouldShow and char and char:FindFirstChild("HumanoidRootPart") then
                local e = espCache[plr]
                if not e then
                    local color = seeker and Color3.fromRGB(255, 120, 0) or Color3.fromRGB(255, 45, 45)
                    local hl = Instance.new("Highlight")
                    hl.Adornee = char
                    hl.FillColor = color
                    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                    hl.FillTransparency = 0.5
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Parent = char

                    local bb = Instance.new("BillboardGui")
                    bb.Adornee = char
                    bb.Size = UDim2.new(0, 120, 0, 24)
                    bb.StudsOffset = Vector3.new(0, 3.2, 0)
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = 450
                    bb.Parent = char

                    local lbl = Instance.new("TextLabel")
                    lbl.Size = UDim2.fromScale(1, 1)
                    lbl.BackgroundTransparency = 1
                    lbl.TextColor3 = color
                    lbl.TextStrokeTransparency = 0.25
                    lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
                    lbl.TextScaled = true
                    lbl.Font = Enum.Font.GothamBold
                    lbl.Text = plr.Name
                    lbl.Parent = bb

                    espCache[plr] = {highlight = hl, billboard = bb, label = lbl, color = color}
                elseif e.highlight.Adornee ~= char then
                    e.highlight.Adornee = char
                    e.billboard.Adornee = char
                end

                if myPos and espCache[plr] then
                    local prefix = seeker and "[SĂN] " or ""
                    local dist = (char.HumanoidRootPart.Position - myPos).Magnitude
                    if State.ESP_Distance then
                        espCache[plr].label.Text = string.format("%s%s [%dm]", prefix, plr.Name, math.floor(dist))
                    else
                        espCache[plr].label.Text = prefix .. plr.Name
                    end
                end
            elseif espCache[plr] then
                removeESPEntry(plr)
            end
        end
    end
end

-- ===== NOCLIP & TÀNG HÌNH =====
local function updateBodyMods()
    local char = getChar()
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if origCanCollide[part] == nil then
                origCanCollide[part] = part.CanCollide
            end
            part.CanCollide = State.Noclip and false or origCanCollide[part]
            if State.Invisible then
                part.LocalTransparencyModifier = 1
            else
                part.LocalTransparencyModifier = 0
            end
        end
    end
end

-- ===== BAY (FLY MOBILE) =====
local FlyPanel
local function stopFly()
    State.Fly = false
    State.FlyUp = false
    State.FlyDown = false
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
    flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    flyBV.P = 1e5
    flyBV.Velocity = Vector3.zero
    flyBV.Parent = hrp

    if flyGyro then flyGyro:Destroy() end
    flyGyro = Instance.new("BodyGyro")
    flyGyro.MaxTorque = Vector3.new(1e4, 1e4, 1e4)
    flyGyro.P = 1e3
    flyGyro.CFrame = hrp.CFrame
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
    if State.FlyUp then
        vel += Vector3.new(0, State.FlySpeed, 0)
    elseif State.FlyDown then
        vel -= Vector3.new(0, State.FlySpeed, 0)
    end
    flyBV.Velocity = vel
    if cam then
        flyGyro.CFrame = CFrame.new(hrp.Position, hrp.Position + cam.CFrame.LookVector)
    end
    hum.PlatformStand = true
end)

-- ===== TÌM XU & REMOTE KILL =====
local function scanCoins()
    coinsCache = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") and obj.Transparency < 1 then
            local n = obj.Name:lower()
            if n:find("credit") or n:find("coin") or n:find("cash") or n:find("money") or n:find("gem") then
                table.insert(coinsCache, obj)
            end
        end
    end
end

local function scanKillRemotes()
    killRemotes = {}
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local n = obj.Name:lower()
            if n:find("kill") or n:find("tag") or n:find("hit") or n:find("catch") or n:find("stun") then
                table.insert(killRemotes, obj)
            end
        end
    end
end

local function getNearestPlayer(maxDist, seekerOnly)
    local hrp = getHRP()
    if not hrp then return nil end
    local best, minD = nil, maxDist or 9999
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            if (not seekerOnly) or isSeeker(p) then
                local d = (p.Character.HumanoidRootPart.Position - hrp.Position).Magnitude
                if d < minD then minD = d; best = p end
            end
        end
    end
    return best
end

local function killPlayer(target)
    if not target or target == LocalPlayer then return end
    local char = target.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if #killRemotes == 0 then scanKillRemotes() end
    for _, r in ipairs(killRemotes) do
        pcall(function()
            if r:IsA("RemoteEvent") then
                r:FireServer(target); r:FireServer(char); r:FireServer(hum); r:FireServer(target.Name)
            else
                r:InvokeServer(target)
            end
        end)
    end
    if hum then pcall(function() hum.Health = 0 end) end
end

-- ===== ANTI-BAN NHẸ =====
local function setupAntiBan()
    pcall(function()
        LocalPlayer.Idled:Connect(function()
            if State.AntiAFK then
                local vu = game:GetService("VirtualUser")
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
    end)

    if hookmetamethod then
        pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and State.AntiKick then
                    State.BlockedCount += 1
                    return
                end
                if (method == "FireServer" or method == "InvokeServer") and not checkcaller() then
                    local ok, name = pcall(function() return self.Name end)
                    if ok and type(name) == "string" and State.AntiRemoteBan then
                        local low = name:lower()
                        if low:find("ban") or low:find("kick") or low:find("anticheat")
                        or low:find("report") or low:find("detect") or low:find("exploit") then
                            State.BlockedCount += 1
                            uiDirty = true
                            return
                        end
                    end
                end
                return old(self, ...)
            end))
        end)
    end

    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldD = net.Disconnect
        if oldD then
            net.Disconnect = function(self, ...)
                if State.AntiDisconnect then
                    State.BlockedCount += 1
                    uiDirty = true
                    return
                end
                return oldD(self, ...)
            end
        end
    end)

    if State.AntiDetection then
        pcall(function()
            if identifyexecutor then identifyexecutor = function() return "Roblox" end end
        end)
    end
end

-- ===== GIAO DIỆN LIGHT UI THEO MẪU =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "HideSeekLightGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

local UIScale = Instance.new("UIScale", ScreenGui)
local function updateScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(700, 350)
    local s = math.min(vp.X / 560, vp.Y / 330)
    UIScale.Scale = math.clamp(s, 0.62, 0.95)
end
updateScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

-- Kéo thả dùng chung
local activeDrag = nil
local function makeDraggable(frame, handle)
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("TextBox")) then return end
            activeDrag = {
                frame = frame,
                startPos = frame.Position,
                startInput = input.Position
            }
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then activeDrag = nil end
            end)
        end
    end)
end

UserInputService.InputChanged:Connect(function(input)
    if activeDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - activeDrag.startInput
        activeDrag.frame.Position = UDim2.new(
            activeDrag.startPos.X.Scale, activeDrag.startPos.X.Offset + d.X,
            activeDrag.startPos.Y.Scale, activeDrag.startPos.Y.Offset + d.Y
        )
    end
end)

-- Nút bật/tắt hình chữ nhật ngang
local ToggleBar = Instance.new("Frame", ScreenGui)
ToggleBar.Size = UDim2.fromOffset(112, 30)
ToggleBar.Position = UDim2.new(0, 10, 0, 10)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.BorderSizePixel = 0
ToggleBar.ZIndex = 60
Instance.new("UICorner", ToggleBar).CornerRadius = UDim.new(0, 7)
local tbs = Instance.new("UIStroke", ToggleBar)
tbs.Color = C.Teal; tbs.Thickness = 1.4
makeDraggable(ToggleBar, ToggleBar)

local ToggleLbl = Instance.new("TextLabel", ToggleBar)
ToggleLbl.BackgroundTransparency = 1
ToggleLbl.Size = UDim2.fromScale(1, 1)
ToggleLbl.Text = "☰ HIDE & SEEK"
ToggleLbl.TextColor3 = C.TextDark
ToggleLbl.Font = Enum.Font.GothamBold
ToggleLbl.TextSize = 11

-- Cửa sổ menu chính
local Window = Instance.new("Frame", ScreenGui)
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(520, 280)
Window.Position = UDim2.new(0.5, -260, 0.5, -140)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.ZIndex = 10
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 10)
local wStroke = Instance.new("UIStroke", Window)
wStroke.Color = C.Border
wStroke.Thickness = 1.5
makeDraggable(Window, Window)

-- 1. TOP BAR
local TopBar = Instance.new("Frame", Window)
TopBar.Size = UDim2.new(1, 0, 0, 28)
TopBar.BackgroundColor3 = C.White
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 11
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 10)
makeDraggable(Window, TopBar)

local TopLogo = Instance.new("Frame", TopBar)
TopLogo.Size = UDim2.fromOffset(16, 16)
TopLogo.Position = UDim2.new(0, 8, 0.5, -8)
TopLogo.BackgroundColor3 = C.TextDark
TopLogo.BorderSizePixel = 0
Instance.new("UICorner", TopLogo).CornerRadius = UDim.new(1, 0)
local logoInner = Instance.new("Frame", TopLogo)
logoInner.Size = UDim2.fromOffset(7, 7)
logoInner.Position = UDim2.new(0.5, -3.5, 0.5, -3.5)
logoInner.BackgroundColor3 = C.Teal
logoInner.BorderSizePixel = 0
Instance.new("UICorner", logoInner).CornerRadius = UDim.new(1, 0)

local TopTitle = Instance.new("TextLabel", TopBar)
TopTitle.BackgroundTransparency = 1
TopTitle.Position = UDim2.new(0, 30, 0, 0)
TopTitle.Size = UDim2.new(1, -70, 1, 0)
TopTitle.Text = "HIDE & SEEK EXTREME • v10"
TopTitle.TextColor3 = C.TextDark
TopTitle.Font = Enum.Font.GothamBold
TopTitle.TextSize = 11
TopTitle.TextXAlignment = Enum.TextXAlignment.Center

local PowerBtn = Instance.new("TextButton", TopBar)
PowerBtn.Size = UDim2.fromOffset(24, 24)
PowerBtn.Position = UDim2.new(1, -28, 0.5, -12)
PowerBtn.BackgroundTransparency = 1
PowerBtn.Text = "⏻"
PowerBtn.TextColor3 = C.TextDark
PowerBtn.TextSize = 14
PowerBtn.Font = Enum.Font.GothamBold

-- 2. SIDEBAR TRÁI DỌC
local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.new(0, 0, 0, 28)
Sidebar.Size = UDim2.fromOffset(86, 224)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 0
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new(0, 0, 0, 0)
Sidebar.ZIndex = 11

local SideLayout = Instance.new("UIListLayout", Sidebar)
SideLayout.Padding = UDim.new(0, 2)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 4); SidePad.PaddingBottom = UDim.new(0, 4)
SidePad.PaddingLeft = UDim.new(0, 3); SidePad.PaddingRight = UDim.new(0, 3)

-- 3. VÙNG NỘI DUNG BÊN PHẢI
local RightArea = Instance.new("Frame", Window)
RightArea.Position = UDim2.new(0, 86, 0, 28)
RightArea.Size = UDim2.new(1, -86, 1, -56)
RightArea.BackgroundColor3 = C.White
RightArea.BorderSizePixel = 0
RightArea.ZIndex = 11

local SubTabBar = Instance.new("Frame", RightArea)
SubTabBar.Size = UDim2.new(1, 0, 0, 24)
SubTabBar.BackgroundColor3 = C.Bg
SubTabBar.BorderSizePixel = 0
SubTabBar.ZIndex = 12

local SubTabLayout = Instance.new("UIListLayout", SubTabBar)
SubTabLayout.FillDirection = Enum.FillDirection.Horizontal
SubTabLayout.Padding = UDim.new(0, 4)
SubTabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
local subPad = Instance.new("UIPadding", SubTabBar)
subPad.PaddingLeft = UDim.new(0, 6)

local BodyScroll = Instance.new("ScrollingFrame", RightArea)
BodyScroll.Position = UDim2.new(0, 0, 0, 26)
BodyScroll.Size = UDim2.new(1, 0, 1, -26)
BodyScroll.BackgroundTransparency = 1
BodyScroll.BorderSizePixel = 0
BodyScroll.ScrollBarThickness = 2
BodyScroll.ScrollBarImageColor3 = C.Teal
BodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
BodyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
BodyScroll.ZIndex = 12

local BodyPad = Instance.new("UIPadding", BodyScroll)
BodyPad.PaddingLeft = UDim.new(0, 6); BodyPad.PaddingRight = UDim.new(0, 6)
BodyPad.PaddingTop = UDim.new(0, 4); BodyPad.PaddingBottom = UDim.new(0, 8)

local BodyLayout = Instance.new("UIListLayout", BodyScroll)
BodyLayout.Padding = UDim.new(0, 6)
BodyLayout.SortOrder = Enum.SortOrder.LayoutOrder

-- 4. BOTTOM BAR
local BottomBar = Instance.new("Frame", Window)
BottomBar.Position = UDim2.new(0, 86, 1, -28)
BottomBar.Size = UDim2.new(1, -86, 0, 28)
BottomBar.BackgroundColor3 = C.Bg
BottomBar.BorderSizePixel = 0
BottomBar.ZIndex = 11

local BottomLayout = Instance.new("UIListLayout", BottomBar)
BottomLayout.FillDirection = Enum.FillDirection.Horizontal
BottomLayout.Padding = UDim.new(0, 4)
BottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center
BottomLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

local function makeQuickBtn(text, cb)
    local b = Instance.new("TextButton", BottomBar)
    b.Size = UDim2.fromOffset(math.max(44, #text * 6 + 12), 20)
    b.BackgroundColor3 = C.White
    b.Text = text
    b.TextColor3 = C.TextDark
    b.TextSize = 9
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 12
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", b)
    st.Color = C.Border; st.Thickness = 1
    b.MouseButton1Click:Connect(function() if cb then cb() end end)
end

-- ===== BẢNG CẤU HÌNH MENU =====
local function createCheckboxItem(parent, label, id, defaultOn, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(0.485, 0, 0, 24)
    card.BackgroundColor3 = C.White
    card.BorderSizePixel = 0

    local box = Instance.new("Frame", card)
    box.Size = UDim2.fromOffset(14, 14)
    box.Position = UDim2.new(0, 2, 0.5, -7)
    box.BackgroundColor3 = C.White
    box.BorderSizePixel = 0
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 3)
    local boxStroke = Instance.new("UIStroke", box)
    boxStroke.Color = C.CheckBorder; boxStroke.Thickness = 1.3

    local tick = Instance.new("TextLabel", box)
    tick.Size = UDim2.fromScale(1, 1); tick.BackgroundTransparency = 1
    tick.Text = "✓"; tick.TextColor3 = C.White; tick.TextSize = 10
    tick.Font = Enum.Font.GothamBold; tick.Visible = false

    local lbl = Instance.new("TextLabel", card)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 20, 0, 0)
    lbl.Size = UDim2.new(1, -22, 1, 0)
    lbl.Text = label
    lbl.TextColor3 = C.TextDark
    lbl.TextSize = 10
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = defaultOn or false
    local function render()
        box.BackgroundColor3 = on and C.Teal or C.White
        boxStroke.Color = on and C.Teal or C.CheckBorder
        tick.Visible = on
    end
    render()

    hit.MouseButton1Click:Connect(function()
        on = not on; render()
        if callback then pcall(callback, on) end
    end)
end

local function addActionButton(parent, text, cb, accent)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(0.485, 0, 0, 24)
    b.BackgroundColor3 = accent or C.TealLight
    b.Text = text
    b.TextColor3 = accent and C.White or C.Teal
    b.TextSize = 9
    b.Font = Enum.Font.GothamBold
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
    local st = Instance.new("UIStroke", b)
    st.Color = C.Border; st.Thickness = 1
    b.MouseButton1Click:Connect(function() if cb then pcall(cb) end end)
end

local function addSpeedChoice(parent, title, values, currentVal, setter)
    local grpTitle = Instance.new("TextLabel", parent)
    grpTitle.Size = UDim2.new(1, 0, 0, 16); grpTitle.BackgroundTransparency = 1
    grpTitle.Text = " " .. title; grpTitle.TextColor3 = C.TextGray
    grpTitle.TextSize = 9; grpTitle.Font = Enum.Font.GothamBold
    grpTitle.TextXAlignment = Enum.TextXAlignment.Left

    local row = Instance.new("Frame", parent)
    row.Size = UDim2.new(1, 0, 0, 24); row.BackgroundTransparency = 1
    local hl = Instance.new("UIListLayout", row)
    hl.FillDirection = Enum.FillDirection.Horizontal
    hl.Padding = UDim.new(0, 4)

    for _, v in ipairs(values) do
        local b = Instance.new("TextButton", row)
        b.Size = UDim2.fromOffset(42, 22)
        b.BackgroundColor3 = (v == currentVal) and C.Teal or C.White
        b.Text = tostring(v); b.TextColor3 = (v == currentVal) and C.White or C.TextDark
        b.TextSize = 9; b.Font = Enum.Font.GothamBold
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        local st = Instance.new("UIStroke", b); st.Color = C.Border; st.Thickness = 1
        b.MouseButton1Click:Connect(function()
            setter(v)
            for _, c in ipairs(row:GetChildren()) do
                if c:IsA("TextButton") then
                    c.BackgroundColor3 = C.White; c.TextColor3 = C.TextDark
                end
            end
            b.BackgroundColor3 = C.Teal; b.TextColor3 = C.White
        end)
    end
end

-- ===== HÀM DỰNG NỘI DUNG THEO TAB =====
local CurrentSideButtons = {}
local CurrentContentTab = "ESP"

local function renderTab(tabKey)
    CurrentContentTab = tabKey
    for _, ch in ipairs(BodyScroll:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
    end
    for _, ch in ipairs(SubTabBar:GetChildren()) do
        if ch:IsA("TextButton") then ch:Destroy() end
    end

    for name, btn in pairs(CurrentSideButtons) do
        local act = (name == tabKey)
        btn.BackgroundColor3 = act and C.Teal or Color3.fromRGB(232, 240, 242)
        btn.TextColor3 = act and C.White or C.TextDark
    end

    local function addGroupTitle(txt)
        local t = Instance.new("TextLabel", BodyScroll)
        t.Size = UDim2.new(1, 0, 0, 16); t.BackgroundTransparency = 1
        t.Text = " " .. txt; t.TextColor3 = C.TextGray
        t.TextSize = 9; t.Font = Enum.Font.GothamBold
        t.TextXAlignment = Enum.TextXAlignment.Left
    end

    local function newGrid()
        local g = Instance.new("Frame", BodyScroll)
        g.Size = UDim2.new(1, 0, 0, 0); g.AutomaticSize = Enum.AutomaticSize.Y
        g.BackgroundTransparency = 1
        local l = Instance.new("UIListLayout", g)
        l.FillDirection = Enum.FillDirection.Horizontal
        l.Padding = UDim.new(0, 4)
        l.Wraplength = UDim.new(0.5, -2)
        return g
    end

    if tabKey == "ESP" then
        addGroupTitle("Hiển thị người chơi")
        local g1 = newGrid()
        createCheckboxItem(g1, "Bật ESP Highlight", "esp_main", State.ESP, function(v) State.ESP = v; addLog(v and "Đã bật ESP" or "Đã tắt ESP") end)
        createCheckboxItem(g1, "Hiện khoảng cách [m]", "esp_dist", State.ESP_Distance, function(v) State.ESP_Distance = v end)
        createCheckboxItem(g1, "Chỉ ESP người săn", "esp_seeker", State.ESP_SeekerOnly, function(v) State.ESP_SeekerOnly = v end)

        addGroupTitle("Tiện ích hiển thị")
        local g2 = newGrid()
        addActionButton(g2, "Tắt toàn bộ ESP", function()
            State.ESP = false
            clearAllESP()
            addLog("[!] Đã tắt ESP")
        end, C.Danger)
        addActionButton(g2, "Bật Fullbright", function()
            Lighting.Ambient = Color3.fromRGB(255,255,255)
            Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
            Lighting.Brightness = 2
            addLog("[✓] Bật Fullbright")
        end)

    elseif tabKey == "NHÂN VẬT" then
        addGroupTitle("Tốc độ & Nhảy")
        addSpeedChoice(BodyScroll, "Tốc độ đi bộ", {16, 28, 45, 70, 110}, State.WalkSpeed, function(v) State.WalkSpeed = v end)
        addSpeedChoice(BodyScroll, "Lực nhảy", {50, 80, 120, 180}, State.JumpPower, function(v) State.JumpPower = v end)

        addGroupTitle("Chức năng nhân vật")
        local g1 = newGrid()
        createCheckboxItem(g1, "Nhảy vô hạn", "inf_jump", State.InfiniteJump, function(v) State.InfiniteJump = v end)
        createCheckboxItem(g1, "Noclip (Xuyên tường)", "noclip", State.Noclip, function(v) State.Noclip = v end)
        createCheckboxItem(g1, "Tàng hình", "invis", State.Invisible, function(v) State.Invisible = v end)
        createCheckboxItem(g1, "Bất tử (Godmode)", "godmode", State.Godmode, function(v) State.Godmode = v end)

        addGroupTitle("Bay (Fly Mobile)")
        local g2 = newGrid()
        createCheckboxItem(g2, "Bật Bay (kéo cần gạt)", "fly", State.Fly, function(v)
            State.Fly = v
            if v then startFly(); if FlyPanel then FlyPanel.Visible = true end; addLog("[✓] Bật bay")
            else stopFly(); addLog("[!] Tắt bay") end
        end)
        addActionButton(g2, "Dừng bay khẩn cấp", function() stopFly() end, C.Danger)
        addSpeedChoice(BodyScroll, "Tốc độ bay", {30, 60, 100, 160}, State.FlySpeed, function(v) State.FlySpeed = v end)

    elseif tabKey == "DỊCH CHUYỂN" then
        addGroupTitle("Teleport người chơi")
        local g1 = newGrid()
        addActionButton(g1, "⚡ Tới người gần nhất", function()
            local t = getNearestPlayer(9999, false)
            local hrp = getHRP()
            if t and hrp and t.Character and t.Character:FindFirstChild("HumanoidRootPart") then
                markTP()
                hrp.CFrame = t.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
                addLog("[✓] Tele tới: " .. t.Name)
            end
        end)
        addActionButton(g1, "🎯 Tới người săn gần nhất", function()
            local t = getNearestPlayer(9999, true)
            local hrp = getHRP()
            if t and hrp and t.Character and t.Character:FindFirstChild("HumanoidRootPart") then
                markTP()
                hrp.CFrame = t.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
                addLog("[✓] Tele tới Seeker: " .. t.Name)
            else
                addLog("[!] Không thấy người săn")
            end
        end)

        addGroupTitle("Vị trí an toàn")
        local g2 = newGrid()
        addActionButton(g2, "💾 Lưu vị trí hiện tại", function()
            local hrp = getHRP()
            if hrp then lastSafeCFrame = hrp.CFrame; safeSpotSaved = true; addLog("[✓] Đã lưu vị trí") end
        end)
        addActionButton(g2, "↩️ Quay lại vị trí đã lưu", function()
            local hrp = getHRP()
            if hrp and lastSafeCFrame then
                markTP()
                hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
                addLog("[✓] Đã quay lại vị trí")
            else
                addLog("[!] Chưa lưu vị trí")
            end
        end)

        addGroupTitle("Hành động (Tag / Kill)")
        local g3 = newGrid()
        createCheckboxItem(g3, "Kill Aura (Đánh gần)", "kill_aura", State.KillAura, function(v) State.KillAura = v end)
        addActionButton(g3, "Giết người gần nhất", function()
            local t = getNearestPlayer(9999, false)
            if t then killPlayer(t); addLog("[✓] Đánh: " .. t.Name) end
        end, C.Danger)

    elseif tabKey == "TỰ ĐỘNG" then
        addGroupTitle("Tự động thu thập")
        local g1 = newGrid()
        createCheckboxItem(g1, "Tự động nhặt xu/credit", "auto_coin", State.AutoCoin, function(v)
            State.AutoCoin = v
            if v then scanCoins(); addLog("[✓] Bật tự nhặt xu") end
        end)
        addActionButton(g1, "Gom xu ngay (1 lần)", function()
            scanCoins()
            local hrp = getHRP()
            if not hrp then return end
            for i = 1, math.min(#coinsCache, 12) do
                local coin = coinsCache[i]
                if coin and coin.Parent then
                    markTP()
                    hrp.CFrame = CFrame.new(coin.Position + Vector3.new(0, 3, 0))
                    task.wait(0.05)
                end
            end
            addLog("[✓] Đã gom xu")
        end, C.Gold)

        addGroupTitle("Quét lại bản đồ")
        local g2 = newGrid()
        addActionButton(g2, "Quét lại xu & Remote", function()
            scanCoins(); scanKillRemotes()
            addLog("[✓] Đã quét lại")
        end)

    elseif tabKey == "ANTI BAN" then
        addGroupTitle("Bảo vệ tài khoản")
        local g1 = newGrid()
        createCheckboxItem(g1, "Anti-AFK (Chống treo)", "anti_afk", State.AntiAFK, function(v) State.AntiAFK = v end)
        createCheckboxItem(g1, "Anti-Void (Chống rơi vực)", "anti_void", State.AntiVoid, function(v) State.AntiVoid = v end)
        createCheckboxItem(g1, "Anti-Kick (Chặn Kick)", "anti_kick", State.AntiKick, function(v) State.AntiKick = v end)
        createCheckboxItem(g1, "Anti-Remote Ban/AC", "anti_remote", State.AntiRemoteBan, function(v) State.AntiRemoteBan = v end)
        createCheckboxItem(g1, "Anti-Disconnect", "anti_disc", State.AntiDisconnect, function(v) State.AntiDisconnect = v end)
        createCheckboxItem(g1, "Ẩn nhận diện Executor", "anti_detect", State.AntiDetection, function(v) State.AntiDetection = v end)

        addGroupTitle("Trạng thái Anti")
        local info = Instance.new("TextLabel", BodyScroll)
        info.Name = "AntiStatusLbl"
        info.Size = UDim2.new(1, 0, 0, 24); info.BackgroundColor3 = C.White
        info.TextColor3 = C.Teal; info.TextSize = 9; info.Font = Enum.Font.GothamBold
        info.Text = "  Đã chặn: 0 lệnh nguy hiểm"
        info.TextXAlignment = Enum.TextXAlignment.Left
        Instance.new("UICorner", info).CornerRadius = UDim.new(0, 5)

    elseif tabKey == "CÀI ĐẶT" then
        addGroupTitle("Khôi phục & Fix lỗi")
        local g1 = newGrid()
        addActionButton(g1, "Khôi phục nhân vật (Fix kẹt)", function()
            stopFly(); State.Noclip = false
            local c = getChar()
            if c then
                for _, p in ipairs(c:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
                end
            end
            addLog("[✓] Đã khôi phục nhân vật")
        end, C.Success)

        addActionButton(g1, "Tắt Fullbright (Gốc)", function()
            Lighting.Ambient = State.OrigLight.Ambient
            Lighting.OutdoorAmbient = State.OrigLight.OutdoorAmbient
            Lighting.Brightness = State.OrigLight.Brightness
            addLog("[✓] Đã khôi phục ánh sáng")
        end)

        addGroupTitle("Nhật ký hoạt động")
        local logLbl = Instance.new("TextLabel", BodyScroll)
        logLbl.Name = "LogLbl"
        logLbl.Size = UDim2.new(1, 0, 0, 48); logLbl.BackgroundColor3 = C.White
        logLbl.TextColor3 = C.TextGray; logLbl.TextSize = 9; logLbl.Font = Enum.Font.Gotham
        logLbl.TextWrapped = true; logLbl.TextXAlignment = Enum.TextXAlignment.Left
        Instance.new("UICorner", logLbl).CornerRadius = UDim.new(0, 5)
        local lp = Instance.new("UIPadding", logLbl); lp.PaddingLeft = UDim.new(0, 5); lp.PaddingTop = UDim.new(0, 2)
    end
end

-- Tạo các nút sidebar
local TabList = {"ESP", "NHÂN VẬT", "DỊCH CHUYỂN", "TỰ ĐỘNG", "ANTI BAN", "CÀI ĐẶT"}
for i, tabName in ipairs(TabList) do
    local btn = Instance.new("TextButton", Sidebar)
    btn.Name = tabName
    btn.Size = UDim2.new(1, 0, 0, 24)
    btn.BackgroundColor3 = Color3.fromRGB(232, 240, 242)
    btn.Text = tabName
    btn.TextColor3 = C.TextDark
    btn.TextSize = 9
    btn.Font = Enum.Font.GothamBold
    btn.ZIndex = 12
    btn.LayoutOrder = i
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

    CurrentSideButtons[tabName] = btn
    btn.MouseButton1Click:Connect(function() renderTab(tabName) end)
end

-- Nút nhanh dưới cùng
makeQuickBtn("⚡ Tele Gần", function()
    local t = getNearestPlayer(9999, false)
    local hrp = getHRP()
    if t and hrp and t.Character and t.Character:FindFirstChild("HumanoidRootPart") then
        markTP()
        hrp.CFrame = t.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
        addLog("[✓] Tele: " .. t.Name)
    end
end)
makeQuickBtn("🛡️ Fix Kẹt", function()
    stopFly(); State.Noclip = false
    local c = getChar()
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
        end
    end
    addLog("[✓] Đã fix kẹt")
end)
makeQuickBtn("☀️ Sáng", function()
    Lighting.Ambient = Color3.fromRGB(255,255,255)
    Lighting.OutdoorAmbient = Color3.fromRGB(255,255,255)
    Lighting.Brightness = 2
end)
makeQuickBtn("🧹 Tắt ESP", function()
    State.ESP = false
    clearAllESP()
end)

-- ===== BẢNG ĐIỀU KHIỂN BAY NỔI =====
FlyPanel = Instance.new("Frame", ScreenGui)
FlyPanel.Size = UDim2.fromOffset(56, 168)
FlyPanel.Position = UDim2.new(1, -68, 0.5, -84)
FlyPanel.BackgroundColor3 = C.White
FlyPanel.BackgroundTransparency = 0.05
FlyPanel.Visible = false
FlyPanel.ZIndex = 40
Instance.new("UICorner", FlyPanel).CornerRadius = UDim.new(0, 28)
local fps = Instance.new("UIStroke", FlyPanel); fps.Color = C.Teal; fps.Thickness = 1.4
makeDraggable(FlyPanel, FlyPanel)

local function makeFlyBtn(txt, y, col, down, up)
    local b = Instance.new("TextButton", FlyPanel)
    b.Size = UDim2.fromOffset(38, 38); b.Position = UDim2.new(0.5, -19, 0, y)
    b.BackgroundColor3 = col; b.Text = txt; b.TextColor3 = C.White
    b.TextSize = 10; b.Font = Enum.Font.GothamBold; b.ZIndex = 41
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
end

makeFlyBtn("▲", 10, C.Teal, function() State.FlyUp = true end, function() State.FlyUp = false end)
makeFlyBtn("▼", 58, C.Teal, function() State.FlyDown = true end, function() State.FlyDown = false end)
makeFlyBtn("✕", 106, C.Danger, function() stopFly() end, nil)

-- ===== CẬP NHẬT UI TIẾT CHẾ =====
local lastUiTime = 0
local function refreshUI()
    if os.clock() - lastUiTime < 0.5 then return end
    lastUiTime = os.clock()
    local antiLbl = BodyScroll:FindFirstChild("AntiStatusLbl")
    if antiLbl then
        antiLbl.Text = "  Đã chặn: " .. State.BlockedCount .. " lệnh nguy hiểm"
    end
    local logLbl = BodyScroll:FindFirstChild("LogLbl")
    if logLbl then
        local txt = ""
        for i = 1, math.min(#State.Logs, 3) do
            txt = txt .. State.Logs[i] .. "\n"
        end
        logLbl.Text = txt
    end
    uiDirty = false
end

-- ===== VÒNG LẶP CHÍNH SIÊU NHẸ =====
task.spawn(function()
    while task.wait(0.22) do
        updateESP()
        updateBodyMods()

        local hum = getHum()
        if hum and not State.Fly then
            hum.WalkSpeed = State.WalkSpeed
            hum.JumpPower = State.JumpPower
        end

        if State.Godmode and hum then
            if hum.MaxHealth < 100000 then hum.MaxHealth = 100000 end
            if hum.Health < hum.MaxHealth then hum.Health = hum.MaxHealth end
        end

        if State.KillAura then
            local t = getNearestPlayer(12, false)
            if t then killPlayer(t) end
        end

        if uiDirty then refreshUI() end
    end
end)

-- Vòng lặp 1 giây cho Anti-Void & AutoCoin
task.spawn(function()
    while task.wait(1) do
        local hrp = getHRP()
        if hrp then
            local hum = getHum()
            if hum and hum.FloorMaterial ~= Enum.Material.Air and hrp.Position.Y > 5 then
                lastSafeCFrame = hrp.CFrame
            end

            if State.AntiVoid and (hrp.Position.Y < -60 or hrp.Position.Y < (Workspace.FallenPartsDestroyHeight + 30)) then
                if lastSafeCFrame then
                    markTP()
                    hrp.AssemblyLinearVelocity = Vector3.zero
                    hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
                    addLog("[Anti-Void] Cứu khỏi rơi vực")
                end
            end

            if State.AutoCoin then
                scanCoins()
                for i = 1, math.min(#coinsCache, 5) do
                    local coin = coinsCache[i]
                    if coin and coin.Parent then
                        markTP()
                        hrp.CFrame = CFrame.new(coin.Position + Vector3.new(0, 3, 0))
                        task.wait(0.05)
                    end
                end
            end
        end
    end
end)

UserInputService.JumpRequest:Connect(function()
    if State.InfiniteJump and not State.Fly then
        local hum = getHum()
        if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    table.clear(origCanCollide)
    stopFly()
    local hum = getHum()
    if hum then hum.WalkSpeed = State.WalkSpeed; hum.JumpPower = State.JumpPower end
end)

-- ===== ĐÓNG / MỞ MENU =====
local isOpen = true
local function setOpen(v)
    isOpen = v
    Window.Visible = v
    ToggleLbl.Text = v and "☰ HIDE & SEEK" or "✕ MỞ MENU"
end

PowerBtn.MouseButton1Click:Connect(function() setOpen(false) end)

local tbInput, tbMoved = nil, false
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false; tbInput = input.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tbInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        if (input.Position - tbInput).Magnitude > 6 then tbMoved = true end
    end
end)
UserInputService.InputEnded:Connect(function()
    if tbInput then
        if not tbMoved then setOpen(not isOpen) end
        tbInput = nil
    end
end)

-- Khởi tạo
setupAntiBan()
renderTab("ESP")
setOpen(true)
addLog("[✓] Hide & Seek v10.0 sẵn sàng")
refreshUI()
print("[Hide & Seek v10.0 Light UI] Đã tải! Bố cục giống ảnh mẫu, chạy nhẹ trên điện thoại.")
