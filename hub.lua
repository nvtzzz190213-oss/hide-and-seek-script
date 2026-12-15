-- [[ HIDE & SEEK EXTREME - FULL MERGED v4.1 (Mobile + Tiếng Việt + Anti) ]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

-- Xóa GUI cũ nếu chạy lại
local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("HideSeekMenuGui") then
    playerGui.HideSeekMenuGui:Destroy()
end

-- ===== TRẠNG THÁI =====
local State = {
    ESP = false,
    Noclip = false,
    Invisible = false,
    InfiniteJump = false,
    AutoCollect = false,
    Godmode = false,
    KillAura = false,
    AutoMapVote = false,
    AutoSeekerVote = false,
    PreferredMap = "",
    PreferredSeeker = "",
    WalkSpeed = 16,
    JumpPower = 50,

    -- Anti game
    AntiAFK = true,
    AntiVoid = true,
    AntiSeeker = false,
    AntiKick = true,
    AntiFreeze = false,
    AntiDrag = false,

    -- Anti Roblox
    AntiRobloxKick = true,
    AntiRobloxBan = true,
    AntiRobloxTeleport = true,
    AntiDetection = true,
    DisableLocalAntiCheat = true,
    FakeData = true,

    OrigLighting = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness
    }
}

local origCanCollide = {}
local origTransparency = {}
local origHazardCollide = {}

local Detected = {
    MapRemotes = {},
    SeekerRemotes = {},
    KillRemotes = {},
    Coins = {}
}

local lastSafeCFrame = nil
local allowTeleportUntil = 0

local function markSelfTeleport()
    allowTeleportUntil = os.clock() + 0.35
end

-- ===== QUÉT REMOTE & XU =====
local function scanRemotes(keywords)
    local found, seen = {}, {}
    local function checkContainer(container)
        if not container then return end
        for _, obj in ipairs(container:GetDescendants()) do
            if (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) and not seen[obj] then
                local n = obj.Name:lower()
                for _, kw in ipairs(keywords) do
                    if n:find(kw, 1, true) then
                        seen[obj] = true
                        table.insert(found, obj)
                        break
                    end
                end
            end
        end
    end
    pcall(function() checkContainer(ReplicatedStorage) end)
    pcall(function() checkContainer(Workspace) end)
    return found
end

local function refreshDetection()
    Detected.MapRemotes = scanRemotes({"map", "vote", "choosemap", "pickmap", "selectmap", "votemap"})
    Detected.SeekerRemotes = scanRemotes({"seeker", "hunter", "chooseseeker", "voteseeker", "pickseeker", "becomeseeker"})
    Detected.KillRemotes = scanRemotes({"kill", "tag", "hit", "touch", "damage", "eliminate", "capture", "catch", "caught", "seekerhit", "stun"})
end

local function refreshCoins()
    local list = {}
    local keywords = {"credit", "coin", "cash", "money", "gem", "pickup", "collect", "reward", "token"}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("BasePart") then
            local n = obj.Name:lower()
            local matched = false
            for _, kw in ipairs(keywords) do
                if n:find(kw, 1, true) then
                    matched = true
                    break
                end
            end
            if not matched and obj:FindFirstChildOfClass("ProximityPrompt") then
                matched = true
            end
            if matched and obj.Transparency < 1 then
                table.insert(list, obj)
            end
        end
    end
    Detected.Coins = list
end

-- ===== GIAO DIỆN =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "HideSeekMenuGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

local function makeDraggable(frame, dragArea)
    local dragging, dragInput, dragStart, startPos
    dragArea.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    dragArea.InputChanged:Connect(function(input)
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

-- Nút nổi
local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Name = "NutMoMenu"
ToggleBtn.Size = UDim2.fromOffset(125, 42)
ToggleBtn.Position = UDim2.new(0, 10, 0, 10)
ToggleBtn.BackgroundColor3 = Color3.fromRGB(30, 36, 52)
ToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ToggleBtn.Text = "☰ Mở Menu"
ToggleBtn.TextSize = 16
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.Parent = ScreenGui
Instance.new("UICorner", ToggleBtn).CornerRadius = UDim.new(0, 10)
makeDraggable(ToggleBtn, ToggleBtn)

-- Khung chính
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MenuChinh"
MainFrame.Size = UDim2.fromOffset(335, 480)
MainFrame.Position = UDim2.new(0.5, -167, 0.5, -240)
MainFrame.BackgroundColor3 = Color3.fromRGB(20, 23, 32)
MainFrame.BorderSizePixel = 0
MainFrame.Visible = true
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)

local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, 0, 0, 44)
TitleBar.BackgroundColor3 = Color3.fromRGB(32, 37, 50)
TitleBar.BorderSizePixel = 0
TitleBar.Parent = MainFrame
Instance.new("UICorner", TitleBar).CornerRadius = UDim.new(0, 14)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -90, 1, 0)
Title.Position = UDim2.fromOffset(14, 0)
Title.BackgroundTransparency = 1
Title.Text = "Trung Tâm Hide & Seek v4.1"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 15
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TitleBar
makeDraggable(MainFrame, TitleBar)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.fromOffset(36, 30)
CloseBtn.Position = UDim2.new(1, -44, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseBtn.TextSize = 15
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.Parent = TitleBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)

local Content = Instance.new("ScrollingFrame")
Content.Size = UDim2.new(1, -20, 1, -56)
Content.Position = UDim2.fromOffset(10, 50)
Content.BackgroundTransparency = 1
Content.BorderSizePixel = 0
Content.ScrollBarThickness = 5
Content.CanvasSize = UDim2.new(0, 0, 0, 0)
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
Content.Parent = MainFrame

local Padding = Instance.new("UIPadding")
Padding.PaddingBottom = UDim.new(0, 20)
Padding.PaddingTop = UDim.new(0, 4)
Padding.Parent = Content

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 8)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Content

local function addSection(text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -10, 0, 26)
    lbl.BackgroundTransparency = 1
    lbl.Text = "▸ " .. text
    lbl.TextColor3 = Color3.fromRGB(120, 185, 255)
    lbl.TextSize = 14
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = Content
end

local function addStatusLabel(text)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -10, 0, 38)
    lbl.BackgroundColor3 = Color3.fromRGB(28, 32, 44)
    lbl.TextColor3 = Color3.fromRGB(180, 220, 190)
    lbl.TextSize = 12
    lbl.Font = Enum.Font.Gotham
    lbl.TextWrapped = true
    lbl.Text = "  " .. text
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = Content
    Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)
    return lbl
end

local function addToggle(text, initial, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 36)
    btn.BackgroundColor3 = Color3.fromRGB(34, 39, 52)
    btn.TextColor3 = Color3.fromRGB(235, 235, 235)
    btn.TextSize = 14
    btn.Font = Enum.Font.Gotham
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = Content
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local on = initial or false
    local function refresh()
        btn.Text = "   " .. text .. "  [" .. (on and "BẬT" or "TẮT") .. "]"
        btn.BackgroundColor3 = on and Color3.fromRGB(45, 115, 78) or Color3.fromRGB(34, 39, 52)
    end
    refresh()
    btn.MouseButton1Click:Connect(function()
        on = not on
        refresh()
        if callback then callback(on) end
    end)
    return btn
end

local function addButton(text, callback)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -10, 0, 36)
    btn.BackgroundColor3 = Color3.fromRGB(48, 76, 125)
    btn.TextColor3 = Color3.fromRGB(255, 255, 255)
    btn.Text = "   " .. text
    btn.TextSize = 14
    btn.Font = Enum.Font.Gotham
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.Parent = Content
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    btn.MouseButton1Click:Connect(function()
        if callback then callback() end
    end)
    return btn
end

local function addTextBox(placeholder, callback)
    local tb = Instance.new("TextBox")
    tb.Size = UDim2.new(1, -10, 0, 36)
    tb.BackgroundColor3 = Color3.fromRGB(28, 32, 44)
    tb.TextColor3 = Color3.fromRGB(255, 255, 255)
    tb.PlaceholderColor3 = Color3.fromRGB(140, 145, 160)
    tb.PlaceholderText = placeholder
    tb.Text = ""
    tb.TextSize = 13
    tb.Font = Enum.Font.Gotham
    tb.ClearTextOnFocus = false
    tb.Parent = Content
    Instance.new("UICorner", tb).CornerRadius = UDim.new(0, 8)
    tb.FocusLost:Connect(function()
        if callback then callback(tb.Text) end
    end)
    return tb
end

local function addSpeedRow(title, values, currentVal, setter)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -10, 0, 22)
    lbl.BackgroundTransparency = 1
    lbl.Text = "   " .. title
    lbl.TextColor3 = Color3.fromRGB(210, 210, 210)
    lbl.TextSize = 13
    lbl.Font = Enum.Font.Gotham
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = Content

    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -10, 0, 34)
    row.BackgroundTransparency = 1
    row.Parent = Content
    local hl = Instance.new("UIListLayout")
    hl.FillDirection = Enum.FillDirection.Horizontal
    hl.Padding = UDim.new(0, 6)
    hl.Parent = row

    for _, v in ipairs(values) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(58, 30)
        b.BackgroundColor3 = (v == currentVal) and Color3.fromRGB(60, 135, 92) or Color3.fromRGB(40, 45, 60)
        b.Text = tostring(v)
        b.TextColor3 = Color3.fromRGB(255, 255, 255)
        b.TextSize = 13
        b.Font = Enum.Font.GothamBold
        b.Parent = row
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)

        b.MouseButton1Click:Connect(function()
            setter(v)
            for _, child in ipairs(row:GetChildren()) do
                if child:IsA("TextButton") then
                    child.BackgroundColor3 = Color3.fromRGB(40, 45, 60)
                end
            end
            b.BackgroundColor3 = Color3.fromRGB(60, 135, 92)
        end)
    end
end

-- ===== CHỨC NĂNG CHÍNH =====
local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local has = p.Character:FindFirstChild("ESP_Highlight")
            if State.ESP then
                if not has and p.Character:FindFirstChild("HumanoidRootPart") then
                    local h = Instance.new("Highlight")
                    h.Name = "ESP_Highlight"
                    h.Adornee = p.Character
                    h.FillColor = Color3.fromRGB(255, 40, 40)
                    h.OutlineColor = Color3.fromRGB(255, 255, 255)
                    h.FillTransparency = 0.45
                    h.Parent = p.Character
                end
            elseif has then
                has:Destroy()
            end
        end
    end
end

local function updateNoclip()
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if origCanCollide[part] == nil then
                origCanCollide[part] = part.CanCollide
            end
            if State.Noclip then
                part.CanCollide = false
            else
                part.CanCollide = origCanCollide[part]
            end
        end
    end
end

local function updateInvisible()
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if origTransparency[part] == nil then
                origTransparency[part] = part.Transparency
            end
            if State.Invisible then
                part.Transparency = 1
                part.LocalTransparencyModifier = 1
            else
                part.Transparency = origTransparency[part]
                part.LocalTransparencyModifier = 0
            end
        end
    end
end

local function applyStats()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = State.WalkSpeed
        hum.JumpPower = State.JumpPower
    end
end

local function updateHazards()
    if State.Godmode then
        local keywords = {"kill", "lava", "spike", "trap", "damage", "hurt", "danger", "void", "fire"}
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("BasePart") then
                local n = obj.Name:lower()
                for _, kw in ipairs(keywords) do
                    if n:find(kw, 1, true) then
                        if origHazardCollide[obj] == nil then
                            origHazardCollide[obj] = obj.CanCollide
                        end
                        obj.CanCollide = false
                        break
                    end
                end
            end
        end
    else
        for obj, orig in pairs(origHazardCollide) do
            if obj and obj.Parent then
                pcall(function() obj.CanCollide = orig end)
            end
        end
        table.clear(origHazardCollide)
    end
end

local function clickGuiContaining(keyword)
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg or keyword == "" then return false end
    keyword = keyword:lower()
    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsA("TextButton") or obj:IsA("ImageButton") then
            local txt = ""
            if obj:IsA("TextButton") then txt = obj.Text:lower() end
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("TextLabel") then txt = txt .. " " .. d.Text:lower() end
            end
            if obj.Name:lower():find(keyword, 1, true) or txt:find(keyword, 1, true) then
                pcall(function()
                    if firesignal then firesignal(obj.MouseButton1Click) end
                end)
                pcall(function()
                    if firesignal then firesignal(obj.Activated) end
                end)
                return true
            end
        end
    end
    return false
end

local function fireRemotes(remotes, argsList)
    for _, remote in ipairs(remotes) do
        if remote:IsA("RemoteEvent") then
            for _, args in ipairs(argsList) do
                pcall(function() remote:FireServer(table.unpack(args)) end)
            end
        elseif remote:IsA("RemoteFunction") then
            for _, args in ipairs(argsList) do
                pcall(function() remote:InvokeServer(table.unpack(args)) end)
            end
        end
    end
end

local function doMapVote(mapName)
    if mapName == "" then return end
    clickGuiContaining(mapName)
    fireRemotes(Detected.MapRemotes, {{mapName}, {mapName, true}, {}})
end

local function doSeekerVote(seekerName)
    if seekerName == "" then return end
    clickGuiContaining(seekerName)
    local target = Players:FindFirstChild(seekerName)
    fireRemotes(Detected.SeekerRemotes, {{seekerName}, {target}, {target and target.Character}, {seekerName, true}, {}})
end

local function killTarget(targetPlayer)
    if not targetPlayer or targetPlayer == LocalPlayer then return end
    local char = targetPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")

    fireRemotes(Detected.KillRemotes, {
        {targetPlayer}, {char}, {hum}, {hrp},
        {targetPlayer.Name}, {targetPlayer, true}, {char, true}, {true}, {}
    })

    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("Tool") and not LocalPlayer.Backpack:FindFirstChild(obj.Name) then
            local n = obj.Name:lower()
            if n:find("tag") or n:find("seeker") or n:find("kill") or n:find("sword") or n:find("bat") then
                pcall(function() obj:Clone().Parent = LocalPlayer.Backpack end)
            end
        end
    end

    if hum then pcall(function() hum.Health = 0 end) end
end

local function getNearestPlayer(maxDist)
    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myHrp then return nil end
    local nearest, minDist = nil, maxDist or 9999
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - myHrp.Position).Magnitude
            if d < minDist then
                minDist = d
                nearest = p
            end
        end
    end
    return nearest
end

local function teleportToCoins(limit)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    if #Detected.Coins == 0 then refreshCoins() end
    markSelfTeleport()
    local count = 0
    for _, coin in ipairs(Detected.Coins) do
        if coin and coin.Parent and coin.Transparency < 1 then
            hrp.CFrame = CFrame.new(coin.Position + Vector3.new(0, 3, 0))
            local prompt = coin:FindFirstChildOfClass("ProximityPrompt")
            if prompt then
                pcall(function()
                    prompt.HoldDuration = 0
                    prompt:InputHoldBegin()
                    prompt:InputHoldEnd()
                end)
            end
            count += 1
            task.wait(0.06)
            if limit and count >= limit then break end
        end
    end
end

-- ===== ANTI GAME =====
local function setupAntiAFK()
    pcall(function()
        LocalPlayer.Idled:Connect(function()
            if State.AntiAFK then
                local vu = game:GetService("VirtualUser")
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
    end)
end

local function setupAntiKick()
    pcall(function()
        if hookfunction then
            local oldKick = LocalPlayer.Kick
            hookfunction(oldKick, function(...)
                if State.AntiKick then return end
                return oldKick(...)
            end)
        else
            LocalPlayer.Kick = function()
                if State.AntiKick then return end
            end
        end
    end)
end

-- ===== ANTI ROBLOX =====
local function setupAdvancedAntiKick()
    pcall(function()
        local mt = getrawmetatable and getrawmetatable(game)
        if not mt then return end
        local oldNamecall = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if method == "Kick" and State.AntiRobloxKick then
                warn("[ANTI-ROBLOX] Đã chặn lệnh Kick!")
                return
            end
            if (method == "FireServer" or method == "InvokeServer") then
                local name = tostring(self):lower()
                if State.AntiRobloxBan and (name:find("ban") or name:find("kick") or name:find("anticheat") or name:find("ac")) then
                    warn("[ANTI-ROBLOX] Đã chặn Remote đáng ngờ:", tostring(self))
                    return
                end
            end
            return oldNamecall(self, ...)
        end)
        setreadonly(mt, true)
    end)
end

local function setupAntiDisconnect()
    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldDisc = net.Disconnect
        if oldDisc then
            net.Disconnect = function(self, ...)
                if State.AntiRobloxBan then
                    warn("[ANTI-ROBLOX] Đã chặn Disconnect!")
                    return
                end
                return oldDisc(self, ...)
            end
        end
    end)
end

local function setupAntiDetection()
    pcall(function()
        if getgenv then
            local oldGetGenv = getgenv
            getgenv = function()
                local env = oldGetGenv()
                env.DELTA = nil
                env.Delta = nil
                env.is_sirius = nil
                return env
            end
        end
        if identifyexecutor then
            identifyexecutor = function() return "Roblox" end
        end
    end)
end

local function disableLocalAntiCheat()
    if not State.DisableLocalAntiCheat then return end
    for _, obj in ipairs(LocalPlayer.PlayerScripts:GetDescendants()) do
        if obj:IsA("LocalScript") then
            local name = obj.Name:lower()
            if name:find("anti") or name:find("cheat") or name:find("ac") then
                pcall(function() obj.Disabled = true end)
            end
        end
    end
end

local function applyFakeData()
    if not State.FakeData then return end
    -- Chỗ trống để mở rộng nếu cần gửi giá trị giả lập
end

-- ===== KHỞI TẠO HỆ THỐNG =====
refreshDetection()
refreshCoins()
setupAntiAFK()
setupAntiKick()
setupAdvancedAntiKick()
setupAntiDisconnect()
setupAntiDetection()

-- Vòng lặp chính
task.spawn(function()
    while task.wait(0.2) do
        updateESP()
        updateNoclip()
        updateInvisible()
        applyStats()

        if State.Godmode then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                if hum.MaxHealth < 100000 then hum.MaxHealth = 100000 end
                if hum.Health < hum.MaxHealth then hum.Health = hum.MaxHealth end
            end
        end

        if State.KillAura then
            local target = getNearestPlayer(12)
            if target then killTarget(target) end
        end

        if State.AutoMapVote and State.PreferredMap ~= "" then doMapVote(State.PreferredMap) end
        if State.AutoSeekerVote and State.PreferredSeeker ~= "" then doSeekerVote(State.PreferredSeeker) end
    end
end)

-- Tele xu
task.spawn(function()
    while task.wait(0.4) do
        if State.AutoCollect then
            refreshCoins()
            teleportToCoins(5)
        end
    end
end)

-- Vùng nguy hiểm
task.spawn(function()
    while task.wait(2) do
        if State.Godmode then updateHazards() end
        disableLocalAntiCheat()
        applyFakeData()
    end
end)

-- Anti-Void & Lưu vị trí
RunService.Heartbeat:Connect(function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum.FloorMaterial ~= Enum.Material.Air and hrp.Position.Y > 5 then
        lastSafeCFrame = hrp.CFrame
    end
    if State.AntiVoid and (hrp.Position.Y < -50 or hrp.Position.Y < (Workspace.FallenPartsDestroyHeight + 30)) then
        if lastSafeCFrame then
            markSelfTeleport()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
        end
    end
end)

-- Anti-Seeker
task.spawn(function()
    while task.wait(0.1) do
        if not State.AntiSeeker then continue end
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then continue end
        local needEscape = hum.Health < hum.MaxHealth * 0.95
        if not needEscape then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                    if (p.Character.HumanoidRootPart.Position - hrp.Position).Magnitude < 8 then
                        needEscape = true
                        break
                    end
                end
            end
        end
        if needEscape then
            pcall(function() hum.Health = hum.MaxHealth end)
            if lastSafeCFrame then
                markSelfTeleport()
                hrp.CFrame = lastSafeCFrame + Vector3.new(math.random(-15, 15), 5, math.random(-15, 15))
            end
        end
    end
end)

-- Anti-Freeze/Drag/Teleport cưỡng bức
task.spawn(function()
    while task.wait(0.15) do
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then continue end

        if State.AntiFreeze then
            if hrp.Anchored then hrp.Anchored = false end
            if hum.WalkSpeed <= 1 and State.WalkSpeed > 1 then hum.WalkSpeed = State.WalkSpeed end
        end

        if State.AntiDrag and lastSafeCFrame and os.clock() > allowTeleportUntil then
            if (hrp.Position - lastSafeCFrame.Position).Magnitude > 60 then
                markSelfTeleport()
                hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
            end
        end

        if State.AntiRobloxTeleport and lastSafeCFrame and os.clock() > allowTeleportUntil then
            if (hrp.Position - lastSafeCFrame.Position).Magnitude > 500 then
                warn("[ANTI-ROBLOX] Chống teleport cưỡng bức!")
                markSelfTeleport()
                hrp.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
            end
        end
    end
end)

-- Nhảy vô hạn
UserInputService.JumpRequest:Connect(function()
    if State.InfiniteJump then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end
end)

-- Hồi sinh nhân vật
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    table.clear(origCanCollide)
    table.clear(origTransparency)
    lastSafeCFrame = nil
    applyStats()
    updateESP()
    updateNoclip()
    updateInvisible()
end)

-- ===== DỰNG MENU =====
local statusLabel
local function updateStatus()
    if statusLabel then
        statusLabel.Text = string.format(
            "  Map:%d | Seeker:%d | Kill:%d | Xu:%d | Anti:%s",
            #Detected.MapRemotes, #Detected.SeekerRemotes, #Detected.KillRemotes, #Detected.Coins,
            (State.AntiSeeker or State.AntiVoid or State.AntiAFK) and "ON" or "OFF"
        )
    end
end

statusLabel = addStatusLabel("Đang quét...")
updateStatus()

addSection("Anti Game (Chống Bị Bắt)")
addToggle("Anti-AFK (Chống treo máy)", true, function(v) State.AntiAFK = v; updateStatus() end)
addToggle("Anti-Void (Chống rơi vực)", true, function(v) State.AntiVoid = v; updateStatus() end)
addToggle("Anti-Seeker (Chống bị bắt)", false, function(v) State.AntiSeeker = v; updateStatus() end)
addToggle("Anti-Kick (Client)", true, function(v) State.AntiKick = v end)
addToggle("Anti-Freeze (Chống khóa)", false, function(v) State.AntiFreeze = v end)
addToggle("Anti-Drag (Chống kéo đi)", false, function(v) State.AntiDrag = v end)
addButton("Lưu vị trí an toàn ngay", function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then lastSafeCFrame = hrp.CFrame end
end)

addSection("Anti Roblox (Chống Cơ Chế Roblox)")
addToggle("Anti-Kick / Anti-Ban nâng cao", true, function(v) State.AntiRobloxKick = v; State.AntiRobloxBan = v end)
addToggle("Anti-Disconnect (Chống ngắt kết nối)", true, function(v) State.AntiRobloxBan = v end)
addToggle("Anti-Teleport cưỡng bức", true, function(v) State.AntiRobloxTeleport = v end)
addToggle("Chống phát hiện Executor", true, function(v) State.AntiDetection = v end)
addToggle("Tắt LocalScript Anti-Cheat", true, function(v) State.DisableLocalAntiCheat = v end)
addToggle("Giả lập dữ liệu (Fake Data)", true, function(v) State.FakeData = v end)

addSection("Chọn Map & Người Săn")
addTextBox("Nhập tên Map muốn chọn...", function(text) State.PreferredMap = text end)
addToggle("Tự động chọn Map ưu tiên", false, function(v) State.AutoMapVote = v end)
addButton("Chọn Map ngay bây giờ", function()
    refreshDetection(); doMapVote(State.PreferredMap); updateStatus()
end)
addTextBox("Nhập tên người muốn làm Seeker...", function(text) State.PreferredSeeker = text end)
addToggle("Tự động vote người săn", false, function(v) State.AutoSeekerVote = v end)
addButton("Vote người săn ngay", function()
    refreshDetection(); doSeekerVote(State.PreferredSeeker); updateStatus()
end)

addSection("Giết Người Khác (Không cần Seeker)")
addToggle("Kill Aura (Tự động giết gần)", false, function(v) State.KillAura = v end)
addButton("Giết người gần nhất ngay", function()
    refreshDetection()
    local target = getNearestPlayer(9999)
    if target then killTarget(target) end
    updateStatus()
end)
addButton("Giết tất cả người chơi (Thử nghiệm)", function()
    refreshDetection()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then killTarget(p) end
    end
    updateStatus()
end)

addSection("Tele Nhận Xu / Credit")
addToggle("Tự động Tele nhận xu", false, function(v) State.AutoCollect = v; if v then refreshCoins() end end)
addButton("Tele nhận xu ngay", function()
    refreshCoins(); teleportToCoins(10); updateStatus()
end)

addSection("Bất Tử & Hiển Thị")
addToggle("Bất tử (Godmode)", false, function(v) State.Godmode = v; updateHazards() end)
addToggle("Bật ESP (Highlight người chơi)", false, function(v) State.ESP = v end)

addSection("Nhân Vật")
addSpeedRow("Tốc độ đi bộ", {16, 30, 50, 100, 200}, 16, function(v) State.WalkSpeed = v end)
addSpeedRow("Lực nhảy", {50, 80, 120, 200}, 50, function(v) State.JumpPower = v end)
addToggle("Nhảy vô hạn", false, function(v) State.InfiniteJump = v end)
addToggle("Noclip (Xuyên tường)", false, function(v) State.Noclip = v end)
addToggle("Tàng hình", false, function(v) State.Invisible = v end)

addSection("Dịch Chuyển")
addButton("Dịch chuyển đến người chơi gần nhất", function()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    local nearest, minDist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - hrp.Position).Magnitude
            if d < minDist then minDist = d; nearest = p end
        end
    end
    if nearest then
        markSelfTeleport()
        hrp.CFrame = nearest.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
    end
end)

addSection("Cài Đặt & Fix Lỗi")
addButton("Quét lại Remote & Xu", function()
    refreshDetection(); refreshCoins(); updateStatus()
end)
addButton("Khôi phục nhân vật (Fix kẹt/Noclip)", function()
    local char = LocalPlayer.Character
    if char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
                part.Transparency = 0
                part.LocalTransparencyModifier = 0
                part.Anchored = false
            end
        end
    end
    State.Noclip = false
    State.Invisible = false
    table.clear(origCanCollide)
    table.clear(origTransparency)
end)
addButton("Bật Fullbright", function()
    Lighting.Ambient = Color3.fromRGB(255, 255, 255)
    Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
    Lighting.Brightness = 2
end)
addButton("Tắt Fullbright", function()
    Lighting.Ambient = State.OrigLighting.Ambient
    Lighting.OutdoorAmbient = State.OrigLighting.OutdoorAmbient
    Lighting.Brightness = State.OrigLighting.Brightness
end)

-- Mở/đóng menu
local menuOpen = true
local function updateMenu()
    MainFrame.Visible = menuOpen
    ToggleBtn.Text = menuOpen and "☰ Đóng Menu" or "☰ Mở Menu"
end
updateMenu()

ToggleBtn.MouseButton1Click:Connect(function()
    menuOpen = not menuOpen
    updateMenu()
end)

CloseBtn.MouseButton1Click:Connect(function()
    menuOpen = false
    updateMenu()
end)

task.delay(1, function()
    refreshDetection()
    refreshCoins()
    updateStatus()
end)

print("[Trung Tâm Hide & Seek v4.1] Đã gộp đầy đủ tính năng + Anti Game + Anti Roblox!")
