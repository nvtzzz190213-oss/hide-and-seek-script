--[[
    HIDE AND SEEK EXTREME v11.4 ULTRA LIGHT
    Fix nút đóng/mở bị che & không kéo/bấm được trên Mobile
    Noclip cache | Async Coin Scan | Light UI
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local old = PG:FindFirstChild("HideSeekLightGui")
if old then old:Destroy() end

local C = {
    Bg = Color3.fromRGB(244,246,249),
    White = Color3.fromRGB(255,255,255),
    Sidebar = Color3.fromRGB(238,242,247),
    Border = Color3.fromRGB(208,215,224),
    Teal = Color3.fromRGB(0,184,184),
    TealLight = Color3.fromRGB(224,247,247),
    TextDark = Color3.fromRGB(34,40,49),
    TextGray = Color3.fromRGB(105,115,130),
    Red = Color3.fromRGB(225,70,70),
    Green = Color3.fromRGB(40,180,99),
    Gold = Color3.fromRGB(245,180,40)
}

local S = {
    ESP = false, ESPDistance = true, ESPSeeker = false, ESPCoin = false,
    WalkEnabled = false, WalkSpeed = 28,
    JumpEnabled = false, JumpPower = 80,
    InfiniteJump = false, Noclip = false, Invisible = false,
    Fly = false, FlySpeed = 60, FlyUp = false, FlyDown = false,
    AutoCoin = false,
    AntiAFK = false, AntiVoid = false,
    AntiKick = true, AntiRemoteBan = true, AntiDisconnect = true, AntiDetection = true,
    Fullbright = false,
    FPS = true, Ping = true,
    BlockedCount = 0, Logs = {}
}

local espCache = {}
local coinESPCache = {}
local coinsCache = {}
local coinsScanning = false
local lastCoinScan = 0

local charParts = {}
local originalCollision = {}
local originalTransparency = {}
local savedCFrame = nil
local lastSafeCFrame = nil

local flyVelocity, flyGyro
local flyPanel
local uiOpen = true
local currentTab = "ESP"
local sideButtons = {}
local toggleCallbacks = {}
local fullbrightOriginal
local pingStat = nil

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function log(msg)
    table.insert(S.Logs, 1, "• " .. msg)
    while #S.Logs > 6 do table.remove(S.Logs) end
end

local function tween(obj, props)
    TweenService:Create(obj, TweenInfo.new(0.15, Enum.EasingStyle.Quad), props):Play()
end

local function refreshCharCache()
    table.clear(charParts)
    table.clear(originalCollision)
    table.clear(originalTransparency)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            charParts[p] = true
            originalCollision[p] = p.CanCollide
            originalTransparency[p] = p.LocalTransparencyModifier
        end
    end
end

--==================================================
-- SEEKER DETECTION
--==================================================
local function isSeeker(p)
    if not p or p == LP then return false end
    local team = p.Team
    if team then
        local n = team.Name:lower()
        if n:find("seeker") or n:find("hunter") or n:find("săn") then return true end
    end
    local c = p.Character
    if not c then return false end
    for _, v in ipairs(c:GetChildren()) do
        local n = v.Name:lower()
        if n:find("seeker") or n:find("hunter") then return true end
    end
    return false
end

--==================================================
-- COIN SCANNER BẤT ĐỒNG BỘ
--==================================================
local function isCoinPart(obj)
    if not obj:IsA("BasePart") then return false end
    if obj.Transparency >= 1 then return false end
    local c = char()
    if c and obj:IsDescendantOf(c) then return false end
    local n = obj.Name:lower()
    local keywords = {"credit", "coin", "cash", "money", "gem", "token", "reward", "pickup"}
    for _, kw in ipairs(keywords) do
        if n == kw or n:find(kw, 1, true) then return true end
    end
    if n == "cr" or n:find("_cr") or n:find("cr_") or n:find("credit") then return true end
    if obj:FindFirstChildOfClass("ProximityPrompt") or obj:FindFirstChildOfClass("ClickDetector") then return true end
    return false
end

local function scanCoinsAsync(force)
    if coinsScanning then return end
    local now = os.clock()
    if not force and now - lastCoinScan < 4 then return end
    lastCoinScan = now
    coinsScanning = true

    task.spawn(function()
        local list = {}
        local count = 0
        local ok, err = pcall(function()
            for _, obj in ipairs(Workspace:GetDescendants()) do
                count += 1
                if count % 400 == 0 then task.wait() end
                if isCoinPart(obj) then table.insert(list, obj) end
            end
        end)
        if ok then
            coinsCache = list
            log("Đã tìm thấy " .. #coinsCache .. " xu")
        else
            warn("[HSE] scanCoins:", err)
        end
        coinsScanning = false
    end)
end

local function collectCoin(coin)
    if not coin or not coin.Parent then return end
    local prompt = coin:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        pcall(function()
            prompt.HoldDuration = 0
            prompt:InputHoldBegin()
            prompt:InputHoldEnd()
        end)
    end
    local cd = coin:FindFirstChildOfClass("ClickDetector")
    if cd then
        pcall(function()
            if fireclickdetector then fireclickdetector(cd) end
        end)
    end
    local root = hrp()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(coin.Position + Vector3.new(0, 2.2, 0))
    end
end

local function teleportAllCoins(maxCount)
    if #coinsCache == 0 then
        scanCoinsAsync(true)
        task.wait(0.15)
    end
    local root = hrp()
    if not root then return 0 end
    local count = 0
    for _, coin in ipairs(coinsCache) do
        if coin and coin.Parent and coin.Transparency < 1 then
            collectCoin(coin)
            count += 1
            task.wait(0.08)
            if maxCount and count >= maxCount then break end
        end
    end
    return count
end

--==================================================
-- ESP
--==================================================
local function removeESP(p)
    local e = espCache[p]
    if not e then return end
    if e.Highlight then e.Highlight:Destroy() end
    if e.Billboard then e.Billboard:Destroy() end
    espCache[p] = nil
end

local function clearCoinESP()
    for obj, e in pairs(coinESPCache) do
        if e.Highlight then e.Highlight:Destroy() end
        if e.Billboard then e.Billboard:Destroy() end
    end
    table.clear(coinESPCache)
end

local function clearESP()
    for p in pairs(espCache) do removeESP(p) end
    clearCoinESP()
end

local function updateCoinESP()
    if not S.ESPCoin then
        if next(coinESPCache) then clearCoinESP() end
        return
    end
    if #coinsCache == 0 and not coinsScanning then scanCoinsAsync(false) end

    local myRoot = hrp()
    local myPos = myRoot and myRoot.Position

    for obj, e in pairs(coinESPCache) do
        if not obj or not obj.Parent or obj.Transparency >= 1 then
            if e.Highlight then e.Highlight:Destroy() end
            if e.Billboard then e.Billboard:Destroy() end
            coinESPCache[obj] = nil
        end
    end

    for _, coin in ipairs(coinsCache) do
        if coin and coin.Parent and coin.Transparency < 1 then
            if not coinESPCache[coin] then
                local hl = Instance.new("Highlight")
                hl.Adornee = coin
                hl.FillColor = C.Gold
                hl.OutlineColor = Color3.new(1,1,1)
                hl.FillTransparency = 0.45
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = coin

                local bb = Instance.new("BillboardGui")
                bb.Adornee = coin
                bb.Size = UDim2.fromOffset(100, 22)
                bb.StudsOffset = Vector3.new(0, 1.8, 0)
                bb.AlwaysOnTop = true
                bb.MaxDistance = 350
                bb.Parent = coin

                local lbl = Instance.new("TextLabel")
                lbl.Size = UDim2.fromScale(1,1)
                lbl.BackgroundTransparency = 1
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 11
                lbl.TextStrokeTransparency = 0.2
                lbl.TextStrokeColor3 = Color3.new(0,0,0)
                lbl.TextColor3 = C.Gold
                lbl.Text = "Xu"
                lbl.Parent = bb

                coinESPCache[coin] = {Highlight = hl, Billboard = bb, Label = lbl}
            end
            if myPos and coinESPCache[coin] then
                local dist = (coin.Position - myPos).Magnitude
                coinESPCache[coin].Label.Text = S.ESPDistance and ("Xu [" .. math.floor(dist) .. "m]") or "Xu"
            end
        end
    end
end

local function updateESP()
    if not S.ESP then
        if next(espCache) then for p in pairs(espCache) do removeESP(p) end end
    else
        local myRoot = hrp()
        if myRoot then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then
                    local c = p.Character
                    local root = c and c:FindFirstChild("HumanoidRootPart")
                    local seeker = isSeeker(p)

                    if root and (not S.ESPSeeker or seeker) then
                        local e = espCache[p]
                        local color = seeker and Color3.fromRGB(255,130,0) or Color3.fromRGB(255,55,55)

                        if not e or e.Character ~= c then
                            removeESP(p)
                            local hl = Instance.new("Highlight")
                            hl.Adornee = c
                            hl.FillColor = color
                            hl.OutlineColor = Color3.new(1,1,1)
                            hl.FillTransparency = 0.55
                            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            hl.Parent = c

                            local bb = Instance.new("BillboardGui")
                            bb.Adornee = root
                            bb.Size = UDim2.fromOffset(150,25)
                            bb.StudsOffset = Vector3.new(0,3.2,0)
                            bb.AlwaysOnTop = true
                            bb.MaxDistance = 500
                            bb.Parent = c

                            local txt = Instance.new("TextLabel")
                            txt.Size = UDim2.fromScale(1,1)
                            txt.BackgroundTransparency = 1
                            txt.Font = Enum.Font.GothamBold
                            txt.TextSize = 12
                            txt.TextStrokeTransparency = 0.2
                            txt.TextStrokeColor3 = Color3.new(0,0,0)
                            txt.TextColor3 = color
                            txt.Parent = bb

                            e = {Highlight = hl, Billboard = bb, Label = txt, Character = c}
                            espCache[p] = e
                        end

                        local dist = (root.Position - myRoot.Position).Magnitude
                        local prefix = seeker and "[SEEKER] " or ""
                        local text = prefix .. p.DisplayName
                        if S.ESPDistance then
                            text = text .. " [" .. math.floor(dist) .. "m]"
                        end
                        e.Label.Text = text
                    else
                        removeESP(p)
                    end
                end
            end
        end
    end
    updateCoinESP()
end

Players.PlayerRemoving:Connect(removeESP)

--==================================================
-- CHARACTER / NOCLIP / INVISIBLE
--==================================================
local function applyCharMods()
    local c = char()
    if not c then return end

    if next(charParts) == nil then refreshCharCache() end

    for part in pairs(charParts) do
        if part and part.Parent then
            if S.Noclip then
                if part.CanCollide then part.CanCollide = false end
            else
                local orig = originalCollision[part]
                if orig ~= nil and part.CanCollide ~= orig then
                    part.CanCollide = orig
                end
            end

            if S.Invisible then
                if part.LocalTransparencyModifier ~= 1 then
                    part.LocalTransparencyModifier = 1
                end
            else
                local origT = originalTransparency[part]
                if origT ~= nil and part.LocalTransparencyModifier ~= origT then
                    part.LocalTransparencyModifier = origT
                end
            end
        end
    end

    local h = hum()
    if h then
        if S.WalkEnabled and not S.Fly then
            if h.WalkSpeed ~= S.WalkSpeed then h.WalkSpeed = S.WalkSpeed end
        end
        if S.JumpEnabled and not S.Fly then
            if h.JumpPower ~= S.JumpPower then
                h.UseJumpPower = true
                h.JumpPower = S.JumpPower
            end
        end
    end
end

local function restoreCharacter()
    stopFly()

    S.Noclip = false
    S.Invisible = false
    S.WalkEnabled = false
    S.JumpEnabled = false
    S.InfiniteJump = false
    S.Fly = false

    local c = char()
    if c then
        for p in pairs(charParts) do
            if p and p.Parent then
                local orig = originalCollision[p]
                p.CanCollide = (orig ~= nil) and orig or true
                local origT = originalTransparency[p]
                p.LocalTransparencyModifier = (origT ~= nil) and origT or 0
                p.Anchored = false
            end
        end
    end

    refreshCharCache()

    local h = hum()
    if h then
        h.WalkSpeed = 16
        h.JumpPower = 50
        h.PlatformStand = false
    end

    for _, render in pairs(toggleCallbacks) do
        pcall(render)
    end

    log("Đã khôi phục nhân vật")
end

--==================================================
-- FLY
--==================================================
local function stopFly()
    S.Fly = false
    S.FlyUp = false
    S.FlyDown = false

    if flyVelocity then flyVelocity:Destroy(); flyVelocity = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end

    local h = hum()
    if h then h.PlatformStand = false end
    if flyPanel then flyPanel.Visible = false end
end

local function startFly()
    local root = hrp()
    local h = hum()
    if not root or not h then return end

    stopFly()
    S.Fly = true

    flyVelocity = Instance.new("BodyVelocity")
    flyVelocity.MaxForce = Vector3.new(1e5,1e5,1e5)
    flyVelocity.P = 1e5
    flyVelocity.Velocity = Vector3.zero
    flyVelocity.Parent = root

    flyGyro = Instance.new("BodyGyro")
    flyGyro.MaxTorque = Vector3.new(1e5,1e5,1e5)
    flyGyro.P = 1e4
    flyGyro.CFrame = root.CFrame
    flyGyro.Parent = root

    h.PlatformStand = true
    if flyPanel then flyPanel.Visible = true end
end

RunService.RenderStepped:Connect(function()
    if not S.Fly then return end
    local root = hrp()
    local h = hum()
    local cam = Workspace.CurrentCamera
    if not root or not h or not flyVelocity or not flyGyro then
        stopFly()
        return
    end
    local velocity = h.MoveDirection * S.FlySpeed
    if S.FlyUp then velocity += Vector3.new(0, S.FlySpeed, 0) end
    if S.FlyDown then velocity -= Vector3.new(0, S.FlySpeed, 0) end
    flyVelocity.Velocity = velocity
    if cam then
        flyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + cam.CFrame.LookVector)
    end
    h.PlatformStand = true
end)

--==================================================
-- FULLBRIGHT
--==================================================
local function setFullbright(v)
    S.Fullbright = v
    if v then
        fullbrightOriginal = {
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime
        }
        Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        log("Fullbright ON")
    else
        if fullbrightOriginal then
            Lighting.Ambient = fullbrightOriginal.Ambient
            Lighting.OutdoorAmbient = fullbrightOriginal.OutdoorAmbient
            Lighting.Brightness = fullbrightOriginal.Brightness
            Lighting.ClockTime = fullbrightOriginal.ClockTime
        end
        log("Fullbright OFF")
    end
end

--==================================================
-- TELEPORT
--==================================================
local function nearestPlayer()
    local root = hrp()
    if not root then return nil end
    local best, dist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < dist then dist = d; best = p end
            end
        end
    end
    return best
end

local function nearestSeeker()
    local root = hrp()
    if not root then return nil end
    local best, dist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if isSeeker(p) then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < dist then dist = d; best = p end
            end
        end
    end
    return best
end

local function teleportTo(p)
    local root = hrp()
    local target = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if root and target then
        root.CFrame = target.CFrame * CFrame.new(0,0,4)
        log("Đã dịch chuyển đến " .. p.Name)
    else
        log("Không tìm thấy mục tiêu")
    end
end

local function savePosition()
    local root = hrp()
    if root then
        savedCFrame = root.CFrame
        lastSafeCFrame = root.CFrame
        log("Đã lưu vị trí")
    end
end

local function returnPosition()
    local root = hrp()
    if root and savedCFrame then
        root.CFrame = savedCFrame + Vector3.new(0,3,0)
        log("Đã quay về vị trí lưu")
    else
        log("Chưa có vị trí lưu")
    end
end

--==================================================
-- ANTI-BAN NHẸ
--==================================================
local function setupAntiBan()
    if hookmetamethod and getnamecallmethod then
        pcall(function()
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod()

                if method == "Kick" and S.AntiKick then
                    S.BlockedCount += 1
                    return
                end

                if (method == "FireServer" or method == "InvokeServer") then
                    if not (checkcaller and checkcaller()) and S.AntiRemoteBan then
                        local rname = nil
                        if typeof(self) == "Instance" then rname = self.Name end
                        if rname then
                            local low = rname:lower()
                            if low:find("ban") or low:find("kick") or low:find("anticheat")
                            or low:find("report") or low:find("detect") or low:find("exploit") then
                                S.BlockedCount += 1
                                return
                            end
                        end
                    end
                end

                return oldNamecall(self, ...)
            end))
        end)
    end

    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldD = net.Disconnect
        if oldD then
            net.Disconnect = function(self, ...)
                if S.AntiDisconnect then
                    S.BlockedCount += 1
                    return
                end
                return oldD(self, ...)
            end
        end
    end)

    if S.AntiDetection then
        pcall(function()
            if identifyexecutor then identifyexecutor = function() return "Roblox" end end
        end)
    end
end

--==================================================
-- GUI BASE
--==================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = "HideSeekLightGui"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 9999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local Scale = Instance.new("UIScale")
Scale.Parent = GUI

local function updateScale()
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
    Scale.Scale = math.clamp(math.min(v.X/560, v.Y/330), 0.62, 0.95)
end
updateScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

local function corner(obj, r)
    local u = Instance.new("UICorner")
    u.CornerRadius = UDim.new(0, r or 6)
    u.Parent = obj
    return u
end

local function stroke(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or C.Border
    s.Thickness = thickness or 1
    s.Parent = obj
    return s
end

--==================================================
-- DRAG & CLICK SYSTEM CHO MOBILE (TÁCH RIÊNG)
--==================================================
-- Kéo thả cho Window/TopBar/FlyPanel
local dragState = nil

local function makeDraggable(frame, handle)
    handle.Active = true
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            -- Không kéo nếu bấm vào nút con
            if input.Target and input.Target ~= handle then
                if input.Target:IsA("TextButton")
                or input.Target:IsA("ImageButton")
                or input.Target:IsA("TextBox") then
                    return
                end
            end
            dragState = {
                frame = frame,
                startPos = frame.Position,
                startInput = input.Position
            }
        end
    end)
end

UserInputService.InputChanged:Connect(function(input)
    if not dragState then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragState.startInput
        dragState.frame.Position = UDim2.new(
            dragState.startPos.X.Scale, dragState.startPos.X.Offset + delta.X,
            dragState.startPos.Y.Scale, dragState.startPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if dragState and (input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch) then
        dragState = nil
    end
end)

--==================================================
-- NÚT ĐÓNG/MỞ HÌNH CHỮ NHẬT NGANG (ĐẶT THẤP HƠN TOPBAR)
--==================================================
local ToggleBar = Instance.new("TextButton")
ToggleBar.Name = "ToggleMenuBar"
ToggleBar.Size = UDim2.fromOffset(124, 34)
-- Đặt ở Y = 62 để tránh bị thanh Roblox/Delta ở góc trên trái che mất
ToggleBar.Position = UDim2.new(0, 10, 0, 62)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ HIDE & SEEK"
ToggleBar.TextColor3 = C.TextDark
ToggleBar.Font = Enum.Font.GothamBold
ToggleBar.TextSize = 11
ToggleBar.AutoButtonColor = false
ToggleBar.Active = true
ToggleBar.ZIndex = 80
ToggleBar.Parent = GUI
corner(ToggleBar, 7)
stroke(ToggleBar, C.Teal, 1.5)

-- Kéo ToggleBar
local tbDrag = nil
local tbMoved = false

ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false
        tbDrag = {
            startPos = ToggleBar.Position,
            startInput = input.Position
        }
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not tbDrag then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - tbDrag.startInput
        if delta.Magnitude > 6 then
            tbMoved = true
        end
        if tbMoved then
            ToggleBar.Position = UDim2.new(
                tbDrag.startPos.X.Scale, tbDrag.startPos.X.Offset + delta.X,
                tbDrag.startPos.Y.Scale, tbDrag.startPos.Y.Offset + delta.Y
            )
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if tbDrag and (input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch) then
        tbDrag = nil
    end
end)

-- Bấm để mở/đóng: dùng MouseButton1Click tách biệt
ToggleBar.MouseButton1Click:Connect(function()
    if tbMoved then
        tbMoved = false
        return
    end
    uiOpen = not uiOpen
    Window.Visible = uiOpen
    ToggleBar.Text = uiOpen and "☰ HIDE & SEEK" or "☰ MỞ MENU"
end)

--==================================================
-- MAIN WINDOW
--==================================================
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(520, 280)
Window.Position = UDim2.new(0.5, -260, 0.5, -140)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
Window.Parent = GUI
corner(Window, 10)
stroke(Window, C.Border, 1.5)

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 30)
Top.BackgroundColor3 = C.White
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 10)
makeDraggable(Window, Top)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -65, 1, 0)
Title.Position = UDim2.fromOffset(30, 0)
Title.BackgroundTransparency = 1
Title.Text = "HIDE & SEEK EXTREME • v11.4"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 11
Title.Active = false
Title.Parent = Top

local Logo = Instance.new("Frame")
Logo.Size = UDim2.fromOffset(16, 16)
Logo.Position = UDim2.new(0, 8, 0.5, -8)
Logo.BackgroundColor3 = C.TextDark
Logo.Active = false
Logo.Parent = Top
corner(Logo, 20)

local Power = Instance.new("TextButton")
Power.Size = UDim2.fromOffset(25, 25)
Power.Position = UDim2.new(1, -28, 0.5, -12)
Power.BackgroundTransparency = 1
Power.Text = "⏻"
Power.TextColor3 = C.Red
Power.TextSize = 16
Power.Parent = Top
Power.ZIndex = 13

Power.MouseButton1Click:Connect(function()
    uiOpen = false
    Window.Visible = false
    ToggleBar.Text = "☰ MỞ MENU"
end)

local Sidebar = Instance.new("ScrollingFrame")
Sidebar.Position = UDim2.fromOffset(0, 30)
Sidebar.Size = UDim2.fromOffset(86, 222)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 2
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
Sidebar.Parent = Window

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 3)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = Sidebar

local SidePadding = Instance.new("UIPadding")
SidePadding.PaddingTop = UDim.new(0, 5)
SidePadding.PaddingLeft = UDim.new(0, 3)
SidePadding.PaddingRight = UDim.new(0, 3)
SidePadding.Parent = Sidebar

local Right = Instance.new("Frame")
Right.Position = UDim2.fromOffset(86, 30)
Right.Size = UDim2.new(1, -86, 1, -60)
Right.BackgroundColor3 = C.White
Right.BorderSizePixel = 0
Right.ZIndex = 11
Right.Parent = Window

local Body = Instance.new("ScrollingFrame")
Body.Position = UDim2.fromOffset(0, 2)
Body.Size = UDim2.new(1, 0, 1, -2)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 3
Body.ScrollBarImageColor3 = C.Teal
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12
Body.Parent = Right

local BodyPad = Instance.new("UIPadding")
BodyPad.PaddingLeft = UDim.new(0, 7)
BodyPad.PaddingRight = UDim.new(0, 7)
BodyPad.PaddingTop = UDim.new(0, 5)
BodyPad.PaddingBottom = UDim.new(0, 8)
BodyPad.Parent = Body

local BodyLayout = Instance.new("UIListLayout")
BodyLayout.Padding = UDim.new(0, 6)
BodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
BodyLayout.Parent = Body

local Bottom = Instance.new("Frame")
Bottom.Position = UDim2.new(0, 86, 1, -28)
Bottom.Size = UDim2.new(1, -86, 0, 28)
Bottom.BackgroundColor3 = C.Bg
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
Bottom.Parent = Window

local BottomLayout = Instance.new("UIListLayout")
BottomLayout.FillDirection = Enum.FillDirection.Horizontal
BottomLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
BottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center
BottomLayout.Padding = UDim.new(0, 4)
BottomLayout.Parent = Bottom

--==================================================
-- UI BUILDERS
--==================================================
local function groupTitle(text)
    local t = Instance.new("TextLabel")
    t.Size = UDim2.new(1, 0, 0, 17)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.TextGray
    t.Font = Enum.Font.GothamBold
    t.TextSize = 9
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.Parent = Body
    return t
end

local function grid()
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    f.Parent = Body

    local g = Instance.new("UIGridLayout")
    g.CellSize = UDim2.new(0.5, -3, 0, 28)
    g.CellPadding = UDim2.fromOffset(5, 5)
    g.SortOrder = Enum.SortOrder.LayoutOrder
    g.Parent = f

    return f
end

local function toggle(parent, label, key, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -3, 0, 28)
    b.BackgroundColor3 = S[key] and C.Teal or C.White
    b.Text = ""
    b.AutoButtonColor = false
    b.ZIndex = 13
    b.Parent = parent
    corner(b, 5)
    stroke(b, C.Border, 1)

    local mark = Instance.new("TextLabel")
    mark.Size = UDim2.fromOffset(18, 18)
    mark.Position = UDim2.fromOffset(5, 5)
    mark.BackgroundColor3 = S[key] and C.White or C.Bg
    mark.Text = S[key] and "✓" or ""
    mark.TextColor3 = C.Teal
    mark.Font = Enum.Font.GothamBold
    mark.TextSize = 11
    mark.Parent = b
    corner(mark, 4)

    local txt = Instance.new("TextLabel")
    txt.Position = UDim2.fromOffset(27, 0)
    txt.Size = UDim2.new(1, -30, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = S[key] and C.White or C.TextDark
    txt.Font = Enum.Font.Gotham
    txt.TextSize = 9
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.Parent = b

    local function render()
        local on = S[key]
        tween(b, {BackgroundColor3 = on and C.Teal or C.White})
        mark.Text = on and "✓" or ""
        mark.BackgroundColor3 = on and C.White or C.Bg
        txt.TextColor3 = on and C.White or C.TextDark
    end

    toggleCallbacks[key] = render

    b.MouseButton1Click:Connect(function()
        S[key] = not S[key]
        render()
        if callback then
            local ok, err = pcall(callback, S[key])
            if not ok then warn("[HSE]", err) end
        end
    end)

    return b
end

local function action(parent, label, callback, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -3, 0, 28)
    b.BackgroundColor3 = color or C.TealLight
    b.Text = label
    b.TextColor3 = color and C.White or C.Teal
    b.Font = Enum.Font.GothamBold
    b.TextSize = 9
    b.AutoButtonColor = true
    b.ZIndex = 13
    b.Parent = parent
    corner(b, 5)
    stroke(b, C.Border, 1)

    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then
            warn("[HSE]", err)
            log("Lỗi: " .. tostring(err))
        end
    end)

    return b
end

local function speedChoices(title, values, key)
    groupTitle(title)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 27)
    f.BackgroundTransparency = 1
    f.Parent = Body

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 5)
    layout.Parent = f

    local buttons = {}
    local function refresh()
        for _, v in ipairs(buttons) do
            local active = v.Value == S[key]
            v.Button.BackgroundColor3 = active and C.Teal or C.White
            v.Button.TextColor3 = active and C.White or C.TextDark
        end
    end

    for _, value in ipairs(values) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(43, 23)
        b.BackgroundColor3 = C.White
        b.Text = tostring(value)
        b.TextColor3 = C.TextDark
        b.Font = Enum.Font.GothamBold
        b.TextSize = 9
        b.ZIndex = 13
        b.Parent = f
        corner(b, 4)
        stroke(b, C.Border, 1)

        table.insert(buttons, {Button = b, Value = value})
        b.MouseButton1Click:Connect(function()
            S[key] = value
            refresh()
        end)
    end
    refresh()
end

local function clearBody()
    for _, v in ipairs(Body:GetChildren()) do
        if v:IsA("Frame") or v:IsA("TextLabel") then
            v:Destroy()
        end
    end
end

--==================================================
-- FLY CONTROL PANEL
--==================================================
flyPanel = Instance.new("Frame")
flyPanel.Size = UDim2.fromOffset(56, 168)
flyPanel.Position = UDim2.new(1, -68, 0.5, -84)
flyPanel.BackgroundColor3 = C.White
flyPanel.Visible = false
flyPanel.ZIndex = 40
flyPanel.Active = true
flyPanel.Parent = GUI
corner(flyPanel, 25)
stroke(flyPanel, C.Teal, 1.5)
makeDraggable(flyPanel, flyPanel)

local function flyButton(text, y, callbackDown, callbackUp, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(38, 38)
    b.Position = UDim2.new(0.5, -19, 0, y)
    b.BackgroundColor3 = color or C.Teal
    b.Text = text
    b.TextColor3 = C.White
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.ZIndex = 41
    b.Parent = flyPanel
    corner(b, 30)

    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if callbackDown then callbackDown() end
        end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if callbackUp then callbackUp() end
        end
    end)
end

flyButton("▲", 8, function() S.FlyUp = true end, function() S.FlyUp = false end)
flyButton("▼", 55, function() S.FlyDown = true end, function() S.FlyDown = false end)
flyButton("✕", 102, function()
    stopFly()
    if toggleCallbacks.Fly then toggleCallbacks.Fly() end
end, nil, C.Red)

--==================================================
-- TAB RENDER
--==================================================
local function renderTab(tab)
    currentTab = tab
    clearBody()

    for name, b in pairs(sideButtons) do
        local active = name == tab
        b.BackgroundColor3 = active and C.Teal or C.Sidebar
        b.TextColor3 = active and C.White or C.TextDark
    end

    if tab == "ESP" then
        groupTitle("HIỂN THỊ NGƯỜI CHƠI & XU")
        local g = grid()
        toggle(g, "ESP Highlight", "ESP")
        toggle(g, "Khoảng cách", "ESPDistance")
        toggle(g, "Chỉ hiện Seeker", "ESPSeeker")
        toggle(g, "ESP Xu / Credit", "ESPCoin", function(v)
            if v then scanCoinsAsync(true) end
        end)

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP = false
            S.ESPCoin = false
            clearESP()
            if toggleCallbacks.ESP then toggleCallbacks.ESP() end
            if toggleCallbacks.ESPCoin then toggleCallbacks.ESPCoin() end
            log("Đã tắt ESP")
        end, C.Red)

        action(g2, "Quét cập nhật ESP", function()
            clearESP()
            scanCoinsAsync(true)
            updateESP()
            log("Đang quét lại...")
        end)

        local info = Instance.new("TextLabel")
        info.Size = UDim2.new(1, 0, 0, 35)
        info.BackgroundColor3 = C.TealLight
        info.TextColor3 = C.Teal
        info.TextWrapped = true
        info.Font = Enum.Font.Gotham
        info.TextSize = 9
        info.Text = "ESP hiển thị người chơi và Xu/Credit. Quét xu chạy ngầm không gây lag."
        info.Parent = Body
        corner(info, 5)

    elseif tab == "NHÂN VẬT" then
        speedChoices("WALK SPEED", {16,28,45,70,110}, "WalkSpeed")
        local g0 = grid()
        toggle(g0, "Bật WalkSpeed", "WalkEnabled")

        speedChoices("JUMP POWER", {50,80,120,180}, "JumpPower")
        local g1 = grid()
        toggle(g1, "Bật JumpPower", "JumpEnabled")

        groupTitle("CHỨC NĂNG")
        local g2 = grid()
        toggle(g2, "Infinite Jump", "InfiniteJump")
        toggle(g2, "Noclip (Xuyên tường)", "Noclip", function(v)
            applyCharMods() -- áp dụng ngay lập tức
        end)
        toggle(g2, "Invisible cục bộ", "Invisible", function(v)
            applyCharMods()
        end)

        groupTitle("KHÔI PHỤC")
        local g3 = grid()
        action(g3, "Khôi phục nhân vật", restoreCharacter, C.Green)

    elseif tab == "BAY" then
        groupTitle("FLY MOBILE")
        local g = grid()
        toggle(g, "Bật / Tắt Fly", "Fly", function(v)
            if v then startFly(); log("Fly ON")
            else stopFly(); log("Fly OFF") end
        end)
        action(g, "Dừng bay khẩn cấp", function()
            stopFly()
            if toggleCallbacks.Fly then toggleCallbacks.Fly() end
        end, C.Red)

        speedChoices("TỐC ĐỘ BAY", {30,60,100,160}, "FlySpeed")

        local info = Instance.new("TextLabel")
        info.Size = UDim2.new(1, 0, 0, 40)
        info.BackgroundColor3 = C.TealLight
        info.TextColor3 = C.Teal
        info.TextWrapped = true
        info.TextSize = 9
        info.Font = Enum.Font.Gotham
        info.Text = "Bật Fly, dùng cần điều khiển Roblox để bay ngang. Dùng bảng nổi ▲ / ▼ để lên/xuống."
        info.Parent = Body
        corner(info, 5)

    elseif tab == "DỊCH CHUYỂN" then
        groupTitle("TELEPORT NGƯỜI CHƠI")
        local g = grid()
        action(g, "Tới người gần nhất", function()
            local p = nearestPlayer()
            if p then teleportTo(p) else log("Không tìm thấy người chơi") end
        end)
        action(g, "Tới Seeker gần nhất", function()
            local p = nearestSeeker()
            if p then teleportTo(p) else log("Không tìm thấy Seeker") end
        end)

        groupTitle("TELE NHẬN XU / CREDIT")
        local gCoin = grid()
        action(gCoin, "💰 Tele nhặt xu ngay", function()
            task.spawn(function()
                local n = teleportAllCoins(20)
                log("Đã gom " .. n .. " xu")
            end)
        end, C.Gold)

        toggle(gCoin, "Tự động nhặt xu", "AutoCoin", function(v)
            if v then scanCoinsAsync(true); log("Bật tự động nhặt xu")
            else log("Tắt tự động nhặt xu") end
        end)

        groupTitle("VỊ TRÍ ĐÃ LƯU")
        local g2 = grid()
        action(g2, "Lưu vị trí", savePosition)
        action(g2, "Quay lại vị trí", returnPosition)

    elseif tab == "TIỆN ÍCH" then
        groupTitle("ÁNH SÁNG")
        local g = grid()
        toggle(g, "Fullbright", "Fullbright", setFullbright)
        action(g, "Khôi phục ánh sáng", function()
            if S.Fullbright then
                S.Fullbright = false
                setFullbright(false)
                if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
            end
        end)

        groupTitle("BẢO VỆ CƠ BẢN")
        local g2 = grid()
        toggle(g2, "Anti-AFK", "AntiAFK")
        toggle(g2, "Anti-Void", "AntiVoid")
        toggle(g2, "Anti-Kick / Remote", "AntiRemoteBan", function(v)
            S.AntiKick = v
            S.AntiRemoteBan = v
            S.AntiDisconnect = v
        end)

        groupTitle("MÀN HÌNH")
        local g3 = grid()
        toggle(g3, "Hiện FPS", "FPS")
        toggle(g3, "Hiện Ping", "Ping")

    elseif tab == "CÀI ĐẶT" then
        groupTitle("ĐIỀU KHIỂN")
        local g = grid()
        action(g, "TẮT TẤT CẢ", function()
            S.ESP = false
            S.ESPCoin = false
            S.WalkEnabled = false
            S.JumpEnabled = false
            S.InfiniteJump = false
            S.Noclip = false
            S.Invisible = false
            S.AutoCoin = false
            S.AntiAFK = false
            S.AntiVoid = false
            restoreCharacter()
            clearESP()
            log("Đã tắt các chức năng")
        end, C.Red)

        action(g, "Khôi phục nhân vật", restoreCharacter, C.Green)
        action(g, "Khôi phục ánh sáng", function()
            if S.Fullbright then
                setFullbright(false)
                if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
            end
        end)
        action(g, "Xóa nhật ký", function()
            table.clear(S.Logs)
            log("Đã xóa nhật ký")
        end)

        groupTitle("NHẬT KÝ HOẠT ĐỘNG")
        local logLabel = Instance.new("TextLabel")
        logLabel.Name = "LogLabel"
        logLabel.Size = UDim2.new(1, 0, 0, 90)
        logLabel.BackgroundColor3 = C.White
        logLabel.TextColor3 = C.TextGray
        logLabel.TextSize = 9
        logLabel.Font = Enum.Font.Gotham
        logLabel.TextXAlignment = Enum.TextXAlignment.Left
        logLabel.TextYAlignment = Enum.TextYAlignment.Top
        logLabel.TextWrapped = true
        logLabel.Parent = Body
        corner(logLabel, 5)
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 6)
        pad.PaddingTop = UDim.new(0, 5)
        pad.Parent = logLabel
    end
end

--==================================================
-- SIDEBAR BUTTONS
--==================================================
local tabs = {"ESP", "NHÂN VẬT", "BAY", "DỊCH CHUYỂN", "TIỆN ÍCH", "CÀI ĐẶT"}
for i, name in ipairs(tabs) do
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(1, 0, 0, 25)
    b.BackgroundColor3 = C.Sidebar
    b.Text = name
    b.TextColor3 = C.TextDark
    b.TextSize = 9
    b.Font = Enum.Font.GothamBold
    b.LayoutOrder = i
    b.ZIndex = 13
    b.Parent = Sidebar
    corner(b, 4)
    sideButtons[name] = b
    b.MouseButton1Click:Connect(function() renderTab(name) end)
end

--==================================================
-- QUICK BUTTONS
--==================================================
local function quickButton(text, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(64, 20)
    b.BackgroundColor3 = C.White
    b.Text = text
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 13
    b.Parent = Bottom
    corner(b, 10)
    stroke(b, C.Border, 1)
    b.MouseButton1Click:Connect(callback)
end

quickButton("⚡ TELE", function()
    local p = nearestPlayer()
    if p then teleportTo(p) end
end)
quickButton("💰 XU", function()
    task.spawn(function()
        local n = teleportAllCoins(20)
        log("Đã gom " .. n .. " xu")
    end)
end)
quickButton("🛡 FIX", restoreCharacter)
quickButton("☀ SÁNG", function()
    S.Fullbright = not S.Fullbright
    setFullbright(S.Fullbright)
    if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
end)
quickButton("ESP OFF", function()
    S.ESP = false
    S.ESPCoin = false
    clearESP()
    if toggleCallbacks.ESP then toggleCallbacks.ESP() end
    if toggleCallbacks.ESPCoin then toggleCallbacks.ESPCoin() end
end)

--==================================================
-- STATUS HUD
--==================================================
local HUD = Instance.new("Frame")
HUD.Size = UDim2.fromOffset(120, 52)
HUD.Position = UDim2.new(0, 10, 1, -64)
HUD.BackgroundColor3 = C.White
HUD.ZIndex = 30
HUD.Parent = GUI
corner(HUD, 6)
stroke(HUD, C.Teal, 1)

local HUDText = Instance.new("TextLabel")
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.TextDark
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 9
HUDText.TextWrapped = true
HUDText.Parent = HUD

--==================================================
-- FPS + PING
--==================================================
local fpsValue = 0
local frameCount = 0
local fpsTime = os.clock()

pcall(function()
    pingStat = Stats.Network.ServerStatsItem["Data Ping"]
end)

RunService.RenderStepped:Connect(function()
    frameCount += 1
    if os.clock() - fpsTime >= 1 then
        fpsValue = frameCount
        frameCount = 0
        fpsTime = os.clock()
    end
end)

local function getPing()
    if pingStat then
        local ok, result = pcall(function() return pingStat:GetValue() end)
        if ok then return math.floor(result) end
    end
    return 0
end

--==================================================
-- ANTI-AFK
--==================================================
pcall(function()
    LP.Idled:Connect(function()
        if not S.AntiAFK then return end
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new(0,0))
    end)
end)

--==================================================
-- INFINITE JUMP
--==================================================
UserInputService.JumpRequest:Connect(function()
    if not S.InfiniteJump or S.Fly then return end
    local h = hum()
    if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

--==================================================
-- CHARACTER EVENTS
--==================================================
LP.CharacterAdded:Connect(function()
    stopFly()
    task.wait(0.6)
    refreshCharCache()
    applyCharMods()
    if S.Fullbright then
        Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.Brightness = 2
    end
    log("Nhân vật đã hồi sinh")
end)

--==================================================
-- MAIN UPDATE LOOP
--==================================================
local lastLogic = 0
local lastHud = 0
local lastCoinAuto = 0
local lastSafeCheck = 0

RunService.Heartbeat:Connect(function()
    local now = os.clock()

    if now - lastLogic >= 0.22 then
        lastLogic = now
        applyCharMods()
        updateESP()

        local root = hrp()
        local h = hum()

        if now - lastSafeCheck >= 0.8 then
            lastSafeCheck = now
            if root and h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 and not S.Fly then
                lastSafeCFrame = root.CFrame
            end
        end

        if root and S.AntiVoid and not S.Fly then
            if root.Position.Y < -60 then
                local target = lastSafeCFrame or savedCFrame
                if target then
                    root.CFrame = target + Vector3.new(0, 3, 0)
                    root.AssemblyLinearVelocity = Vector3.zero
                    log("Anti-Void: Đã trở về vị trí an toàn")
                end
            end
        end
    end

    if now - lastHud >= 1 then
        lastHud = now
        local lines = {}
        if S.FPS then table.insert(lines, "FPS: " .. fpsValue) end
        if S.Ping then table.insert(lines, "PING: " .. getPing() .. "ms") end
        if S.BlockedCount > 0 then table.insert(lines, "Chặn: " .. S.BlockedCount) end
        HUDText.Text = table.concat(lines, "\n")
        HUD.Visible = #lines > 0

        local logLabel = Body:FindFirstChild("LogLabel")
        if logLabel then
            logLabel.Text = table.concat(S.Logs, "\n")
        end
    end

    if S.AutoCoin and now - lastCoinAuto >= 0.8 then
        lastCoinAuto = now
        task.spawn(function()
            if #coinsCache == 0 and not coinsScanning then
                scanCoinsAsync(false)
                return
            end
            local count = 0
            for _, coin in ipairs(coinsCache) do
                if coin and coin.Parent and coin.Transparency < 1 then
                    collectCoin(coin)
                    count += 1
                    task.wait(0.07)
                    if count >= 2 then break end
                end
            end
        end)
    end
end)

--==================================================
-- CLEANUP
--==================================================
GUI.Destroying:Connect(function()
    stopFly()
    clearESP()
    if S.Fullbright then setFullbright(false) end
    restoreCharacter()
end)

--==================================================
-- INITIALIZE
--==================================================
setupAntiBan()
refreshCharCache()
renderTab("ESP")

Window.Visible = true
uiOpen = true
ToggleBar.Text = "☰ HIDE & SEEK"
log("v11.4 ULTRA LIGHT sẵn sàng")

print("[HSE] v11.4 ULTRA LIGHT loaded - nút đóng/mở đã đặt tránh thanh Roblox & kéo/bấm mượt.")
