--[[
    STEAL AN EGG HUB v1.0
    Tương thích: Delta Executor (Mobile + PC) | Tiếng Việt
    Tính năng: ESP Trứng/Tổ/Quái | Auto Steal | Guard Bypass | Fly | Teleport | Anti-Ban
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local GUI_NAME = "StealEggHubGui"
local ALERT_NAME = "SE_Alert"
local CONFIG_FILE = "steal_egg_hub_v1_config.json"

-- Gỡ bản cũ
pcall(function()
    if type(_G.SE_Unload) == "function" then _G.SE_Unload() end
end)
pcall(function()
    local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end
    local b = PG:FindFirstChild(ALERT_NAME); if b then b:Destroy() end
end)

local C = {
    Bg        = Color3.fromRGB(244,246,249),
    White     = Color3.fromRGB(255,255,255),
    Sidebar   = Color3.fromRGB(238,242,247),
    Border    = Color3.fromRGB(208,215,224),
    Teal      = Color3.fromRGB(0,184,184),
    TealLight = Color3.fromRGB(224,247,247),
    TextDark  = Color3.fromRGB(34,40,49),
    TextGray  = Color3.fromRGB(105,115,130),
    Red       = Color3.fromRGB(225,70,70),
    Green     = Color3.fromRGB(40,180,99),
    Gold      = Color3.fromRGB(245,180,40),
    Orange    = Color3.fromRGB(255,130,0)
}

local S = {
    -- ESP
    ESP_Egg = false, ESP_Nest = false, ESP_Guard = false,
    ESPDistance = true, ESPMaxDist = 600,
    Tracer = false, DangerAlert = true, AlertDist = 30,

    -- Character
    WalkEnabled = false, WalkSpeed = 45,
    JumpEnabled = false, JumpPower = 90,
    InfiniteJump = false, Noclip = false,
    Fly = false, FlySpeed = 60,
    BurstActive = false,

    -- Auto Steal
    AutoSteal = false, StealSpeed = 0.25,
    GuardBypass = false,

    -- Utility
    AntiAFK = true, AntiVoid = true,
    Fullbright = false, LowGFX = false,
    AntiKick = true, AntiRemoteBan = true, AntiDisconnect = true, SafeTeleport = true,
    BlockedCount = 0,

    Logs = {},
    OrigLight = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime
    }
}

local SAVE_KEYS = {
    "ESP_Egg","ESP_Nest","ESP_Guard","ESPDistance","ESPMaxDist","Tracer",
    "DangerAlert","AlertDist","WalkEnabled","WalkSpeed","JumpEnabled","JumpPower",
    "InfiniteJump","Noclip","FlySpeed","AutoSteal","StealSpeed","GuardBypass",
    "AntiAFK","AntiVoid","Fullbright","LowGFX","AntiKick","AntiRemoteBan",
    "AntiDisconnect","SafeTeleport"
}

local connections = {}
local function track(conn) table.insert(connections, conn); return conn end

local espCache = {}
local tracerLines = {}
local charParts = {}
local charDecals = {}
local stealthHiddenGuis = {}
local lastSafeCFrame = nil
local burstEnd = 0
local lastSafeCheck = 0
local lastAutoSteal = 0
local stealing = false
local lowGfxOriginals = {}
local lowGfxRunning = false
local fullbrightOriginal = nil
local panicMode = false
local unloaded = false
local antiBanHooked = false
local flyBV, flyBG

local GUI, AlertUI, AlertLabel, alertEdges, Window, ToggleBar, Body
local HUD, HUDText

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function log(msg)
    local stamp = string.format("%.1f", os.clock())
    table.insert(S.Logs, 1, "[" .. stamp .. "] " .. msg)
    while #S.Logs > 12 do table.remove(S.Logs) end
end

local function safeWait()
    if S.SafeTeleport then
        task.wait(math.random(8, 22) / 100)
    else
        task.wait(0.08)
    end
end

--==================================================
-- CONFIG
--==================================================
local function saveConfig()
    if type(writefile) ~= "function" then log("Không hỗ trợ writefile"); return end
    local data = {}
    for _, k in ipairs(SAVE_KEYS) do data[k] = S[k] end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if ok then
        local wOk = pcall(writefile, CONFIG_FILE, encoded)
        log(wOk and "Đã lưu Config" or "Lỗi ghi Config")
    end
end

local function loadConfig()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
    local okE, exists = pcall(isfile, CONFIG_FILE)
    if not okE or not exists then return false end
    local okR, raw = pcall(readfile, CONFIG_FILE)
    if not okR or type(raw) ~= "string" then return false end
    local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okD or type(data) ~= "table" then return false end
    for _, k in ipairs(SAVE_KEYS) do
        if data[k] ~= nil then S[k] = data[k] end
    end
    return true
end

--==================================================
-- NHẬN DIỆN ĐỐI TƯỢNG TRONG GAME
--==================================================
local EGG_KW = {"egg","trứng","trung","eggmodel","eggpart"}
local NEST_KW = {"nest","tổ","base","pen","safe","zone","căn cứ","house"}
local GUARD_KW = {"guard","monster","boss","enemy","animal","quái","bảo vệ","dragon","snake"}

local function matchKW(text, kws)
    if type(text) ~= "string" then return false end
    local low = text:lower()
    for _, kw in ipairs(kws) do
        if low == kw or low:find(kw, 1, true) then return true end
    end
    return false
end

local function isEgg(obj)
    if obj:IsA("BasePart") then return matchKW(obj.Name, EGG_KW) end
    if obj:IsA("Model") then
        if Players:GetPlayerFromCharacter(obj) then return false end
        local hasEgg = false
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") and matchKW(d.Name, EGG_KW) then hasEgg = true; break end
        end
        return hasEgg or matchKW(obj.Name, EGG_KW)
    end
    return false
end

local function isNest(obj)
    if obj:IsA("BasePart") then return matchKW(obj.Name, NEST_KW) end
    if obj:IsA("Model") then
        if Players:GetPlayerFromCharacter(obj) then return false end
        return matchKW(obj.Name, NEST_KW)
    end
    return false
end

local function isGuard(obj)
    if obj:IsA("Model") then
        if Players:GetPlayerFromCharacter(obj) then return false end
        return matchKW(obj.Name, GUARD_KW)
    end
    return false
end

local function getPos(ad)
    if ad:IsA("BasePart") then return ad.Position end
    if ad:IsA("Model") then
        local r = ad:FindFirstChild("HumanoidRootPart") or ad:FindFirstChildWhichIsA("BasePart")
        return r and r.Position
    end
    return nil
end

--==================================================
-- ESP
--==================================================
local function removeESP(key)
    local e = espCache[key]
    if e then
        if e.Highlight then pcall(function() e.Highlight:Destroy() end) end
        if e.Billboard then pcall(function() e.Billboard:Destroy() end) end
        espCache[key] = nil
    end
end

local function clearESP()
    for k in pairs(espCache) do removeESP(k) end
end

local function addESP(ad, tag, color)
    if not ad or not ad.Parent or espCache[ad] then return end
    local hl = Instance.new("Highlight")
    hl.Adornee = ad
    hl.FillColor = color
    hl.OutlineColor = Color3.new(1,1,1)
    hl.FillTransparency = 0.55
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = ad

    local bb = Instance.new("BillboardGui")
    bb.Adornee = ad
    bb.Size = UDim2.fromOffset(160, 24)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = S.ESPMaxDist
    bb.Parent = ad

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1,1)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 11
    lbl.TextStrokeTransparency = 0.2
    lbl.TextStrokeColor3 = Color3.new(0,0,0)
    lbl.TextColor3 = color
    lbl.Text = tag
    lbl.Parent = bb

    espCache[ad] = {Highlight = hl, Billboard = bb, Label = lbl, Tag = tag, Color = color}
end

local function updateESP()
    for ad in pairs(espCache) do
        if not ad or not ad.Parent then removeESP(ad) end
    end

    if not S.ESP_Egg and not S.ESP_Nest and not S.ESP_Guard then
        if next(espCache) then clearESP() end
        return
    end

    local myRoot = hrp()
    if not myRoot then return end
    local myPos = myRoot.Position

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if S.ESP_Egg and isEgg(obj) then
            addESP(obj, "[TRỨNG]", C.Gold)
        elseif S.ESP_Nest and isNest(obj) then
            addESP(obj, "[TỔ/BASE]", C.Green)
        elseif S.ESP_Guard and isGuard(obj) then
            addESP(obj, "[QUÁI]", C.Red)
        end
    end

    for ad, e in pairs(espCache) do
        local pos = getPos(ad)
        if pos then
            local dist = (pos - myPos).Magnitude
            if S.ESPDistance then
                e.Label.Text = e.Tag .. " [" .. math.floor(dist) .. "m]"
            else
                e.Label.Text = e.Tag
            end
        end
    end
end

--==================================================
-- TRACER
--==================================================
local hasDrawing = (Drawing ~= nil and type(Drawing.new) == "function")
local function clearTracers()
    for k, obj in pairs(tracerLines) do
        if obj.line then pcall(function() obj.line:Remove() end) end
        tracerLines[k] = nil
    end
end

local function updateTracers()
    if not hasDrawing then return end
    if not S.Tracer or panicMode or unloaded then
        if next(tracerLines) then clearTracers() end
        return
    end
    local cam = Workspace.CurrentCamera
    local myRoot = hrp()
    if not cam or not myRoot then clearTracers(); return end

    local vp = cam.ViewportSize
    local active = {}
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if (S.ESP_Egg and isEgg(obj)) or (S.ESP_Guard and isGuard(obj)) then
            local pos = getPos(obj)
            if pos and (pos - myRoot.Position).Magnitude <= S.ESPMaxDist then
                active[obj] = true
                local entry = tracerLines[obj]
                if not entry then
                    local ok, line = pcall(Drawing.new, "Line")
                    if ok and line then
                        line.Thickness = 1.5
                        line.Transparency = 0.85
                        line.Color = isEgg(obj) and Color3.fromRGB(255,215,0) or Color3.fromRGB(255,80,80)
                        entry = {line = line}
                        tracerLines[obj] = entry
                    end
                end
                if entry and entry.line then
                    entry.line.Color = isEgg(obj) and Color3.fromRGB(255,215,0) or Color3.fromRGB(255,80,80)
                    local screenPos, onScreen = cam:WorldToViewportPoint(pos)
                    if onScreen and screenPos.Z > 0 then
                        entry.line.Visible = true
                        entry.line.From = Vector2.new(vp.X * 0.5, vp.Y)
                        entry.line.To = Vector2.new(screenPos.X, screenPos.Y)
                    else
                        entry.line.Visible = false
                    end
                end
            end
        end
    end
    for k, entry in pairs(tracerLines) do
        if not active[k] then
            if entry.line then pcall(function() entry.line:Remove() end) end
            tracerLines[k] = nil
        end
    end
end

--==================================================
-- CẢNH BÁO NGUY HIỂM
--==================================================
AlertUI = Instance.new("ScreenGui")
AlertUI.Name = ALERT_NAME
AlertUI.ResetOnSpawn = false
AlertUI.IgnoreGuiInset = true
AlertUI.DisplayOrder = 9998
AlertUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
AlertUI.Parent = PG

alertEdges = {}
for _, side in ipairs({"Top","Bottom","Left","Right"}) do
    local f = Instance.new("Frame")
    f.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
    f.BorderSizePixel = 0
    f.BackgroundTransparency = 1
    f.ZIndex = 5
    if side == "Top" then f.Size = UDim2.new(1,0,0,14); f.Position = UDim2.new(0,0,0,0)
    elseif side == "Bottom" then f.Size = UDim2.new(1,0,0,14); f.Position = UDim2.new(0,0,1,-14)
    elseif side == "Left" then f.Size = UDim2.new(0,14,1,0); f.Position = UDim2.new(0,0,0,0)
    else f.Size = UDim2.new(0,14,1,0); f.Position = UDim2.new(1,-14,0,0) end
    f.Parent = AlertUI
    alertEdges[side] = f
end

AlertLabel = Instance.new("TextLabel")
AlertLabel.Size = UDim2.fromOffset(280, 30)
AlertLabel.Position = UDim2.new(0.5, -140, 0, 34)
AlertLabel.BackgroundColor3 = Color3.fromRGB(180, 30, 30)
AlertLabel.BackgroundTransparency = 0.15
AlertLabel.TextColor3 = Color3.new(1,1,1)
AlertLabel.Font = Enum.Font.GothamBold
AlertLabel.TextSize = 13
AlertLabel.Visible = false
AlertLabel.ZIndex = 10
AlertLabel.Parent = AlertUI
Instance.new("UICorner", AlertLabel).CornerRadius = UDim.new(0, 8)

local function updateDangerAlert()
    if not S.DangerAlert or panicMode or unloaded then
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
        return
    end
    local myRoot = hrp()
    if not myRoot then return end
    local nearDist = math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if isGuard(obj) then
            local pos = getPos(obj)
            if pos then
                local d = (pos - myRoot.Position).Magnitude
                if d < nearDist then nearDist = d end
            end
        end
    end
    if nearDist <= S.AlertDist then
        local pulse = 0.55 + 0.35 * math.abs(math.sin(os.clock() * 7))
        for _, f in pairs(alertEdges) do
            f.BackgroundTransparency = math.clamp(pulse, 0.25, 0.85)
        end
        AlertLabel.Visible = true
        AlertLabel.Text = string.format("[!] QUÁI GẦN: %dm", math.floor(nearDist))
    else
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
    end
end

--==================================================
-- CHAR MODS & GUARD BYPASS
--==================================================
local function refreshCharCache()
    table.clear(charParts)
    table.clear(charDecals)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            charParts[p] = {col = p.CanCollide, trans = p.LocalTransparencyModifier, rawTrans = p.Transparency}
        elseif p:IsA("Decal") or p:IsA("Texture") then
            charDecals[p] = p.Transparency
        end
    end
end

local function applyCharMods()
    local c = char()
    if not c then return end
    if next(charParts) == nil then refreshCharCache() end

    for part, data in pairs(charParts) do
        if part and part.Parent then
            if S.Noclip then
                if part.CanCollide then part.CanCollide = false end
            elseif data.col ~= nil and part.CanCollide ~= data.col then
                part.CanCollide = data.col
            end
        end
    end

    local h = hum()
    if h then
        if S.WalkEnabled and not S.BurstActive and h.WalkSpeed ~= S.WalkSpeed then
            h.WalkSpeed = S.WalkSpeed
        end
        if S.JumpEnabled then
            h.UseJumpPower = true
            if h.JumpPower ~= S.JumpPower then h.JumpPower = S.JumpPower end
        end
    end
end

-- Guard Bypass: tắt CanCollide và hitbox của quái
local function updateGuardBypass()
    if not S.GuardBypass then return end
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if isGuard(obj) then
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("BasePart") then
                    pcall(function()
                        d.CanCollide = false
                        d.CanTouch = false
                    end)
                end
            end
        end
    end
end

track(RunService.Stepped:Connect(function()
    if unloaded or not S.Noclip then return end
    for part in pairs(charParts) do
        if part and part.Parent and part.CanCollide then
            part.CanCollide = false
        end
    end
end))

--==================================================
-- FLY
--==================================================
local function clearFly()
    if flyBV then pcall(function() flyBV:Destroy() end); flyBV = nil end
    if flyBG then pcall(function() flyBG:Destroy() end); flyBG = nil end
end

local function updateFly()
    local root = hrp()
    local h = hum()
    if not S.Fly or not root or not h or unloaded then
        clearFly()
        if h and h.PlatformStand then h.PlatformStand = false end
        return
    end
    if not flyBV or flyBV.Parent ~= root then
        clearFly()
        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e5,1e5,1e5)
        flyBV.P = 1e5
        flyBV.Parent = root
        flyBG = Instance.new("BodyGyro")
        flyBG.MaxTorque = Vector3.new(1e5,1e5,1e5)
        flyBG.P = 1e4
        flyBG.Parent = root
        h.PlatformStand = true
    end
    local cam = Workspace.CurrentCamera
    local dir = h.MoveDirection
    local vel = Vector3.zero
    if cam and dir.Magnitude > 0.05 then
        local combined = dir.Unit + Vector3.new(0, cam.CFrame.LookVector.Y * 0.65, 0)
        if combined.Magnitude > 0.05 then
            vel = combined.Unit * S.FlySpeed
        else
            vel = dir.Unit * S.FlySpeed
        end
    end
    flyBV.Velocity = vel
    if cam then flyBG.CFrame = cam.CFrame end
    h.PlatformStand = true
end

--==================================================
-- AUTO STEAL
--==================================================
local function findNearestEgg()
    local root = hrp(); if not root then return nil end
    local best, minD = nil, math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if isEgg(obj) then
            local pos = getPos(obj)
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < minD then minD = d; best = obj end
            end
        end
    end
    return best
end

local function findNearestNest()
    local root = hrp(); if not root then return nil end
    local best, minD = nil, math.huge
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if isNest(obj) then
            local pos = getPos(obj)
            if pos then
                local d = (pos - root.Position).Magnitude
                if d < minD then minD = d; best = obj end
            end
        end
    end
    return best
end

local function triggerPrompt(inst)
    if not inst then return end
    local function tryOne(o)
        local p = o:FindFirstChildOfClass("ProximityPrompt")
        if p then
            pcall(function()
                p.HoldDuration = 0
                p.MaxActivationDistance = 150
                p.RequiresLineOfSight = false
                p:InputHoldBegin()
                p:InputHoldEnd()
            end)
        end
        local cd = o:FindFirstChildOfClass("ClickDetector")
        if cd then
            pcall(function()
                if fireclickdetector then fireclickdetector(cd) end
            end)
        end
    end
    tryOne(inst)
    if inst:IsA("Model") then
        for _, d in ipairs(inst:GetDescendants()) do
            if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then
                tryOne(d.Parent)
            end
        end
    end
end

local function autoStealLoop()
    if stealing or unloaded then return end
    local root = hrp()
    if not root then return end

    stealing = true
    task.spawn(function()
        local ok, err = pcall(function()
            local egg = findNearestEgg()
            if not egg then log("Không tìm thấy trứng"); return end
            local eggPos = getPos(egg)
            if not eggPos then return end

            -- Teleport tới trứng
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = CFrame.new(eggPos + Vector3.new(0, 3, 0))
            task.wait(0.15)
            triggerPrompt(egg)

            -- Tìm tổ gần nhất và mang về
            local nest = findNearestNest()
            if nest then
                local nestPos = getPos(nest)
                if nestPos then
                    task.wait(S.StealSpeed)
                    root.AssemblyLinearVelocity = Vector3.zero
                    root.CFrame = CFrame.new(nestPos + Vector3.new(0, 3, 0))
                    triggerPrompt(nest)
                end
            end
            log("Auto Steal: Đã trộm và mang về tổ")
        end)
        if not ok then log("Lỗi Auto Steal: " .. tostring(err)) end
        stealing = false
    end)
end

--==================================================
-- FULLBRIGHT & LOW GFX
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
    elseif fullbrightOriginal then
        Lighting.Ambient = fullbrightOriginal.Ambient
        Lighting.OutdoorAmbient = fullbrightOriginal.OutdoorAmbient
        Lighting.Brightness = fullbrightOriginal.Brightness
        Lighting.ClockTime = fullbrightOriginal.ClockTime
        log("Fullbright OFF")
    end
end

local function toggleLowGFX(v)
    S.LowGFX = v
    if v then
        if lowGfxRunning then return end
        lowGfxRunning = true
        table.clear(lowGfxOriginals)
        lowGfxOriginals.GlobalShadows = Lighting.GlobalShadows
        lowGfxOriginals.FogEnd = Lighting.FogEnd
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
        task.spawn(function()
            local hideTypes = {ParticleEmitter=true,Trail=true,Beam=true,Fire=true,Smoke=true,Sparkles=true}
            local count = 0
            for _, obj in ipairs(Workspace:GetDescendants()) do
                if not S.LowGFX or unloaded then break end
                count += 1
                if count % 500 == 0 then task.wait() end
                local cls = obj.ClassName
                if hideTypes[cls] then
                    lowGfxOriginals[obj] = obj.Enabled
                    obj.Enabled = false
                elseif cls == "Decal" or cls == "Texture" then
                    lowGfxOriginals[obj] = obj.Transparency
                    obj.Transparency = 1
                end
            end
            lowGfxRunning = false
        end)
        log("FPS Booster ON")
    else
        for obj, val in pairs(lowGfxOriginals) do
            if typeof(obj) == "Instance" and obj.Parent then
                pcall(function()
                    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
                    or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
                        obj.Enabled = val
                    elseif obj:IsA("Decal") or obj:IsA("Texture") then
                        obj.Transparency = val
                    end
                end)
            end
        end
        if lowGfxOriginals.GlobalShadows ~= nil then Lighting.GlobalShadows = lowGfxOriginals.GlobalShadows end
        if lowGfxOriginals.FogEnd ~= nil then Lighting.FogEnd = lowGfxOriginals.FogEnd end
        table.clear(lowGfxOriginals)
        log("FPS Booster OFF")
    end
end

--==================================================
-- TELEPORT HELPERS
--==================================================
local function findNearestPlayer()
    local root = hrp(); if not root then return nil end
    local best, minD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - root.Position).Magnitude
            if d < minD then minD = d; best = p end
        end
    end
    return best
end

local function teleportTo(targetPos)
    local root = hrp()
    if root and targetPos then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
        log("Đã teleport")
    end
end

--==================================================
-- GUI LIGHT UI
--==================================================
GUI = Instance.new("ScreenGui")
GUI.Name = GUI_NAME
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 9999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local Scale = Instance.new("UIScale", GUI)
local function updateScale()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local v = cam.ViewportSize
    Scale.Scale = math.clamp(math.min(v.X/560, v.Y/330), 0.62, 0.95)
end
updateScale()
if Workspace.CurrentCamera then
    track(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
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

local dragState = nil
local function makeDraggable(frame, handle)
    handle.Active = true
    track(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and input.Target ~= handle then
                if input.Target:IsA("TextButton") or input.Target:IsA("ImageButton") or input.Target:IsA("TextBox") then
                    return
                end
            end
            dragState = {frame = frame, startPos = frame.Position, startInput = input.Position}
        end
    end))
end

track(UserInputService.InputChanged:Connect(function(input)
    if not dragState then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local d = input.Position - dragState.startInput
        dragState.frame.Position = UDim2.new(
            dragState.startPos.X.Scale, dragState.startPos.X.Offset + d.X,
            dragState.startPos.Y.Scale, dragState.startPos.Y.Offset + d.Y
        )
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if dragState and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        dragState = nil
    end
end))

Window = Instance.new("Frame", GUI)
Window.Size = UDim2.fromOffset(530, 290)
Window.Position = UDim2.new(0.5, -265, 0.5, -145)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.Visible = true
Window.ZIndex = 10
corner(Window, 10)
stroke(Window, C.Border, 1.5)

ToggleBar = Instance.new("TextButton", GUI)
ToggleBar.Size = UDim2.fromOffset(150, 34)
ToggleBar.Position = UDim2.new(0, 10, 0, 62)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ STEAL AN EGG HUB"
ToggleBar.TextColor3 = C.TextDark
ToggleBar.Font = Enum.Font.GothamBold
ToggleBar.TextSize = 11
ToggleBar.AutoButtonColor = false
ToggleBar.Active = true
ToggleBar.Visible = true
ToggleBar.ZIndex = 80
corner(ToggleBar, 7)
stroke(ToggleBar, C.Teal, 1.5)

local uiOpen = true
local lastToggle = 0
local function toggleMenu()
    if os.clock() - lastToggle < 0.25 then return end
    lastToggle = os.clock()
    uiOpen = not uiOpen
    Window.Visible = uiOpen and not panicMode
    ToggleBar.Text = uiOpen and "☰ STEAL AN EGG HUB" or "☰ MỞ MENU"
    ToggleBar.BackgroundColor3 = uiOpen and C.White or C.TealLight
    ToggleBar.TextColor3 = uiOpen and C.TextDark or C.Teal
end

local tbDrag, tbMoved = nil, false
track(ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false
        tbDrag = {startPos = ToggleBar.Position, startInput = input.Position}
    end
end))
track(UserInputService.InputChanged:Connect(function(input)
    if not tbDrag then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local d = input.Position - tbDrag.startInput
        if d.Magnitude > 14 then tbMoved = true end
        if tbMoved then
            ToggleBar.Position = UDim2.new(
                tbDrag.startPos.X.Scale, tbDrag.startPos.X.Offset + d.X,
                tbDrag.startPos.Y.Scale, tbDrag.startPos.Y.Offset + d.Y
            )
        end
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if tbDrag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        local moved = tbMoved
        tbDrag = nil; tbMoved = false
        if not moved then toggleMenu() end
    end
end))
ToggleBar.MouseButton1Click:Connect(toggleMenu)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 30)
Top.BackgroundColor3 = C.White
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
corner(Top, 10)
makeDraggable(Window, Top)

local Logo = Instance.new("Frame", Top)
Logo.Size = UDim2.fromOffset(16, 16)
Logo.Position = UDim2.new(0, 8, 0.5, -8)
Logo.BackgroundColor3 = C.Teal
Logo.Active = false
corner(Logo, 20)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(1, -65, 1, 0)
Title.Position = UDim2.fromOffset(30, 0)
Title.BackgroundTransparency = 1
Title.Text = "STEAL AN EGG HUB • v1.0"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Active = false

local Power = Instance.new("TextButton", Top)
Power.Size = UDim2.fromOffset(25, 25)
Power.Position = UDim2.new(1, -28, 0.5, -12)
Power.BackgroundTransparency = 1
Power.Text = "⏻"
Power.TextColor3 = C.Red
Power.TextSize = 16
Power.Font = Enum.Font.GothamBold
Power.ZIndex = 13
Power.MouseButton1Click:Connect(function()
    uiOpen = false
    Window.Visible = false
    ToggleBar.Text = "☰ MỞ MENU"
end)

local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.fromOffset(0, 30)
Sidebar.Size = UDim2.fromOffset(90, 230)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 0
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 3); sl.SortOrder = Enum.SortOrder.LayoutOrder
local sp = Instance.new("UIPadding", Sidebar); sp.PaddingTop = UDim.new(0, 5); sp.PaddingLeft = UDim.new(0, 3); sp.PaddingRight = UDim.new(0, 3)

local Right = Instance.new("Frame", Window)
Right.Position = UDim2.fromOffset(90, 30)
Right.Size = UDim2.new(1, -90, 1, -60)
Right.BackgroundColor3 = C.White
Right.BorderSizePixel = 0
Right.ZIndex = 11

Body = Instance.new("ScrollingFrame", Right)
Body.Size = UDim2.fromScale(1, 1)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 3
Body.ScrollBarImageColor3 = C.Teal
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12

local bp = Instance.new("UIPadding", Body)
bp.PaddingLeft = UDim.new(0, 7); bp.PaddingRight = UDim.new(0, 7)
bp.PaddingTop = UDim.new(0, 5); bp.PaddingBottom = UDim.new(0, 8)
local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 6); bl.SortOrder = Enum.SortOrder.LayoutOrder

local Bottom = Instance.new("Frame", Window)
Bottom.Position = UDim2.new(0, 90, 1, -28)
Bottom.Size = UDim2.new(1, -90, 0, 28)
Bottom.BackgroundColor3 = C.Bg
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
local btl = Instance.new("UIListLayout", Bottom)
btl.FillDirection = Enum.FillDirection.Horizontal
btl.HorizontalAlignment = Enum.HorizontalAlignment.Center
btl.VerticalAlignment = Enum.VerticalAlignment.Center
btl.Padding = UDim.new(0, 4)

local toggleCallbacks = {}
local function syncToggles()
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end

local function groupTitle(text)
    local t = Instance.new("TextLabel", Body)
    t.Size = UDim2.new(1, 0, 0, 16)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.TextGray
    t.Font = Enum.Font.GothamBold
    t.TextSize = 9
    t.TextXAlignment = Enum.TextXAlignment.Left
end

local function grid()
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    local g = Instance.new("UIGridLayout", f)
    g.CellSize = UDim2.new(0.5, -3, 0, 27)
    g.CellPadding = UDim2.fromOffset(5, 5)
    g.SortOrder = Enum.SortOrder.LayoutOrder
    return f
end

local function toggle(parent, label, key, cb)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(0.5, -3, 0, 27)
    b.BackgroundColor3 = S[key] and C.Teal or C.White
    b.Text = ""
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 5); stroke(b, C.Border, 1)

    local mark = Instance.new("TextLabel", b)
    mark.Size = UDim2.fromOffset(18, 18)
    mark.Position = UDim2.fromOffset(5, 4)
    mark.BackgroundColor3 = S[key] and C.White or C.Bg
    mark.Text = S[key] and "✓" or ""
    mark.TextColor3 = C.Teal
    mark.Font = Enum.Font.GothamBold
    mark.TextSize = 11
    corner(mark, 4)

    local txt = Instance.new("TextLabel", b)
    txt.Position = UDim2.fromOffset(26, 0)
    txt.Size = UDim2.new(1, -28, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = S[key] and C.White or C.TextDark
    txt.Font = Enum.Font.Gotham
    txt.TextSize = 8
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.TextWrapped = true

    local function render()
        local on = S[key]
        b.BackgroundColor3 = on and C.Teal or C.White
        mark.Text = on and "✓" or ""
        mark.BackgroundColor3 = on and C.White or C.Bg
        txt.TextColor3 = on and C.White or C.TextDark
    end
    toggleCallbacks[key] = render

    b.MouseButton1Click:Connect(function()
        S[key] = not S[key]
        render()
        if cb then pcall(cb, S[key]) end
    end)
end

local function action(parent, label, cb, color)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(0.5, -3, 0, 27)
    b.BackgroundColor3 = color or C.TealLight
    b.Text = label
    b.TextColor3 = color and C.White or C.Teal
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.ZIndex = 13
    corner(b, 5); stroke(b, C.Border, 1)
    b.MouseButton1Click:Connect(function()
        if cb then pcall(cb) end
    end)
end

local function choices(title, values, key)
    groupTitle(title)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 26)
    f.BackgroundTransparency = 1
    local l = Instance.new("UIListLayout", f)
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 4)

    local btns = {}
    local function refresh()
        for _, v in ipairs(btns) do
            local act = v.Value == S[key]
            v.Button.BackgroundColor3 = act and C.Teal or C.White
            v.Button.TextColor3 = act and C.White or C.TextDark
        end
    end

    for _, val in ipairs(values) do
        local b = Instance.new("TextButton", f)
        b.Size = UDim2.fromOffset(46, 22)
        b.BackgroundColor3 = C.White
        b.Text = tostring(val)
        b.TextColor3 = C.TextDark
        b.Font = Enum.Font.GothamBold
        b.TextSize = 9
        b.ZIndex = 13
        corner(b, 4); stroke(b, C.Border, 1)
        table.insert(btns, {Button = b, Value = val})
        b.MouseButton1Click:Connect(function()
            S[key] = val
            refresh()
        end)
    end
    refresh()
end

local function clearBody()
    for _, v in ipairs(Body:GetChildren()) do
        if v:IsA("Frame") or v:IsA("TextLabel") then v:Destroy() end
    end
end

local sideButtons = {}
local currentTab = "ESP"

local function renderTab(tab)
    currentTab = tab
    clearBody()
    for name, b in pairs(sideButtons) do
        local act = (name == tab)
        b.BackgroundColor3 = act and C.Teal or C.Sidebar
        b.TextColor3 = act and C.White or C.TextDark
    end

    if tab == "ESP" then
        groupTitle("HIỂN THỊ QUA TƯỜNG")
        local g = grid()
        toggle(g, "ESP Trứng", "ESP_Egg")
        toggle(g, "ESP Tổ / Base", "ESP_Nest")
        toggle(g, "ESP Quái canh gác", "ESP_Guard")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Tracer Line", "Tracer")
        toggle(g, "Cảnh báo nguy hiểm", "DangerAlert")
        choices("TẦM ESP (STUD)", {250, 400, 600, 900}, "ESPMaxDist")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP_Egg = false; S.ESP_Nest = false; S.ESP_Guard = false
            S.Tracer = false; S.DangerAlert = false
            clearESP(); clearTracers(); syncToggles()
            log("Đã tắt ESP")
        end, C.Red)
        action(g2, "Quét cập nhật ESP", function()
            clearESP(); updateESP()
            log("Đã quét lại ESP")
        end, C.Teal)

    elseif tab == "TỰ ĐỘNG" then
        groupTitle("TỰ ĐỘNG TRỘM TRỨNG")
        local gAuto = grid()
        toggle(gAuto, "Auto Steal (Tự động trộm)", "AutoSteal", function(v)
            if v then
                log("Bật Auto Steal")
            else
                log("Tắt Auto Steal")
            end
        end)
        action(gAuto, "🚀 Trộm trứng ngay", function()
            autoStealLoop()
        end, C.Green)
        choices("TỐC ĐỘ TRỘM (giây)", {0.1, 0.25, 0.5}, "StealSpeed")

        groupTitle("CHỐNG QUÁI")
        local gGuard = grid()
        toggle(gGuard, "Guard Bypass (Tắt hitbox quái)", "GuardBypass", function(v)
            if v then
                log("Bật Guard Bypass")
                updateGuardBypass()
            else
                log("Tắt Guard Bypass")
            end
        end)

    elseif tab == "DI CHUYỂN" then
        groupTitle("TỐC ĐỘ & NHẢY")
        choices("TỐC ĐỘ CHẠY", {16, 28, 45, 70, 110}, "WalkSpeed")
        local g1 = grid()
        toggle(g1, "Bật WalkSpeed", "WalkEnabled")
        toggle(g1, "Speed Burst (3s x85)", "BurstActive", function(v)
            if v then
                burstEnd = os.clock() + 3
                local h = hum()
                if h then h.WalkSpeed = 85 end
                log("Speed Burst 3 giây!")
            end
        end)

        choices("LỰC NHẢY", {50, 80, 120, 180}, "JumpPower")
        local g2 = grid()
        toggle(g2, "Bật JumpPower", "JumpEnabled")
        toggle(g2, "Nhảy vô hạn", "InfiniteJump")
        toggle(g2, "Noclip (Xuyên tường)", "Noclip", function() refreshCharCache() end)

        groupTitle("BAY (FLY)")
        choices("TỐC ĐỘ BAY", {30, 60, 100, 160}, "FlySpeed")
        local gFly = grid()
        toggle(gFly, "Bật Fly", "Fly", function(v)
            if v then log("Fly ON") else clearFly(); log("Fly OFF") end
        end)

        groupTitle("TELEPORT")
        local gTp = grid()
        action(gTp, "⚡ Tới trứng gần nhất", function()
            local egg = findNearestEgg()
            if egg then
                local pos = getPos(egg)
                if pos then teleportTo(pos) end
            else
                log("Không tìm thấy trứng")
            end
        end, C.Gold)
        action(gTp, "🏠 Về tổ gần nhất", function()
            local nest = findNearestNest()
            if nest then
                local pos = getPos(nest)
                if pos then teleportTo(pos) end
            else
                log("Không tìm thấy tổ")
            end
        end, C.Green)
        action(gTp, "👤 Tới người chơi gần nhất", function()
            local p = findNearestPlayer()
            if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                teleportTo(p.Character.HumanoidRootPart.Position)
            else
                log("Không tìm thấy người chơi")
            end
        end)

        groupTitle("VỊ TRÍ AN TOÀN")
        local g2 = grid()
        action(g2, "Lưu vị trí", function()
            local root = hrp()
            if root then lastSafeCFrame = root.CFrame; log("Đã lưu vị trí") end
        end)
        action(g2, "Quay lại vị trí", function()
            local root = hrp()
            if root and lastSafeCFrame then
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
                log("Đã quay về vị trí lưu")
            else log("Chưa có vị trí lưu") end
        end)

    elseif tab == "BẢO VỆ" then
        groupTitle("CHỐNG BAN (ANTI-BAN)")
        local gA = grid()
        toggle(gA, "Anti-Kick", "AntiKick")
        toggle(gA, "Anti-Remote Ban/AC", "AntiRemoteBan")
        toggle(gA, "Anti-Disconnect", "AntiDisconnect")
        toggle(gA, "Safe Teleport (Delay)", "SafeTeleport")
        toggle(gA, "Anti-AFK", "AntiAFK")
        toggle(gA, "Anti-Void", "AntiVoid")

        groupTitle("ÁNH SÁNG & HIỆU NĂNG")
        local g = grid()
        toggle(g, "Fullbright", "Fullbright", setFullbright)
        toggle(g, "FPS Booster", "LowGFX", toggleLowGFX)

        local info = Instance.new("TextLabel", Body)
        info.Name = "AntiInfoLbl"
        info.Size = UDim2.new(1, 0, 0, 22)
        info.BackgroundColor3 = C.TealLight
        info.TextColor3 = C.Teal
        info.Font = Enum.Font.GothamBold
        info.TextSize = 8
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.Text = "  Đã chặn: " .. S.BlockedCount .. " lệnh nguy hiểm"
        corner(info, 5)

        groupTitle("GỠ HUB")
        local g2 = grid()
        action(g2, "Gỡ Hub sạch", function()
            if type(_G.SE_Unload) == "function" then _G.SE_Unload() end
        end, C.Red)

        groupTitle("NHẬT KÝ HOẠT ĐỘNG")
        local logLabel = Instance.new("TextLabel", Body)
        logLabel.Name = "LogLabel"
        logLabel.Size = UDim2.new(1, 0, 0, 90)
        logLabel.BackgroundColor3 = C.Bg
        logLabel.TextColor3 = C.TextGray
        logLabel.TextSize = 8
        logLabel.Font = Enum.Font.Code
        logLabel.TextXAlignment = Enum.TextXAlignment.Left
        logLabel.TextYAlignment = Enum.TextYAlignment.Top
        logLabel.TextWrapped = true
        logLabel.Text = table.concat(S.Logs, "\n")
        corner(logLabel, 5)
    end
end

local tabs = {"ESP", "TỰ ĐỘNG", "DI CHUYỂN", "BẢO VỆ"}
for i, name in ipairs(tabs) do
    local b = Instance.new("TextButton", Sidebar)
    b.Size = UDim2.new(1, 0, 0, 25)
    b.BackgroundColor3 = C.Sidebar
    b.Text = name
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.LayoutOrder = i
    b.ZIndex = 13
    corner(b, 4)
    sideButtons[name] = b
    b.MouseButton1Click:Connect(function() renderTab(name) end)
end

local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(56, 20)
    b.BackgroundColor3 = C.White
    b.Text = text
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 13
    corner(b, 10); stroke(b, C.Border, 1)
    b.MouseButton1Click:Connect(cb)
end

quickButton("🚀 TRỘM", autoStealLoop)
quickButton("⚡ TELE", function()
    local egg = findNearestEgg()
    if egg then
        local pos = getPos(egg)
        if pos then teleportTo(pos) end
    end
end)
quickButton("🧹 ESP", function()
    S.ESP_Egg = false; S.ESP_Nest = false; S.ESP_Guard = false
    S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); syncToggles()
end)
quickButton("🛡 FIX", function()
    S.Noclip = false
    for part in pairs(charParts) do
        if part and part.Parent then part.CanCollide = true; part.Anchored = false end
    end
    local h = hum()
    if h then h.WalkSpeed = 16; h.PlatformStand = false end
    syncToggles()
end)
quickButton("☀ SÁNG", function()
    setFullbright(not S.Fullbright)
    syncToggles()
end)

local PanicBtn = Instance.new("TextButton", GUI)
PanicBtn.Size = UDim2.fromOffset(28, 28)
PanicBtn.Position = UDim2.new(1, -40, 0, 60)
PanicBtn.BackgroundColor3 = C.White
PanicBtn.BackgroundTransparency = 0.15
PanicBtn.Text = "•"
PanicBtn.TextColor3 = C.Red
PanicBtn.TextSize = 20
PanicBtn.Font = Enum.Font.GothamBold
PanicBtn.ZIndex = 120
corner(PanicBtn, 20); stroke(PanicBtn, C.Red, 1.2)

PanicBtn.MouseButton1Click:Connect(function()
    panicMode = not panicMode
    Window.Visible = not panicMode and uiOpen
    ToggleBar.Visible = not panicMode
    AlertLabel.Visible = false
    clearTracers(); clearESP()
    for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
    PanicBtn.BackgroundColor3 = panicMode and C.Red or C.White
    PanicBtn.TextColor3 = panicMode and C.White or C.Red
end)

HUD = Instance.new("Frame", GUI)
HUD.Size = UDim2.fromOffset(150, 62)
HUD.Position = UDim2.new(0, 10, 1, -72)
HUD.BackgroundColor3 = C.White
HUD.ZIndex = 30
corner(HUD, 6); stroke(HUD, C.Teal, 1)
HUDText = Instance.new("TextLabel", HUD)
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.TextDark
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 9
HUDText.TextWrapped = true

--==================================================
-- WATCHDOG & ANTI-BAN
--==================================================
task.spawn(function()
    while not unloaded do
        task.wait(2)
        if GUI and not GUI.Parent then GUI.Parent = PG end
        if AlertUI and not AlertUI.Parent then AlertUI.Parent = PG end
    end
end)

local function isBanRemoteName(name)
    if type(name) ~= "string" then return false end
    local low = name:lower()
    for _, kw in ipairs({"ban","kick","anticheat","report","detect","exploit","blacklist"}) do
        if low:find(kw, 1, true) then return true end
    end
    return false
end

local function setupAntiBanSafe()
    if antiBanHooked or unloaded then return end
    antiBanHooked = true

    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
        pcall(function()
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                if unloaded then return oldNamecall(self, ...) end
                local method = getnamecallmethod()

                if method == "Kick" and S.AntiKick then
                    S.BlockedCount += 1
                    return
                end

                if (method == "FireServer" or method == "InvokeServer") and S.AntiRemoteBan then
                    local isUs = false
                    if type(checkcaller) == "function" then
                        local okc, res = pcall(checkcaller)
                        isUs = okc and res
                    end
                    if not isUs and typeof(self) == "Instance" then
                        if isBanRemoteName(self.Name) then
                            S.BlockedCount += 1
                            return
                        end
                    end
                end

                return oldNamecall(self, ...)
            end))
        end)
    end

    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldDisconnect = net.Disconnect
        if type(oldDisconnect) == "function" then
            net.Disconnect = function(self, ...)
                if not unloaded and S.AntiDisconnect then
                    S.BlockedCount += 1
                    return
                end
                return oldDisconnect(self, ...)
            end
        end
    end)
end

--==================================================
-- UNLOAD & EVENTS
--==================================================
local function unloadHub()
    if unloaded then return end
    unloaded = true
    S.ESP_Egg = false; S.ESP_Nest = false; S.ESP_Guard = false
    S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); clearFly()
    if S.Fullbright then setFullbright(false) end
    if S.LowGFX then toggleLowGFX(false) end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    if AlertUI then pcall(function() AlertUI:Destroy() end) end
    _G.SE_Unload = nil
    print("[Steal An Egg Hub v1.0] Đã gỡ Hub sạch.")
end
_G.SE_Unload = unloadHub

pcall(function()
    track(LP.Idled:Connect(function()
        if S.AntiAFK and not unloaded then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end
    end))
end)

track(UserInputService.JumpRequest:Connect(function()
    if unloaded or not S.InfiniteJump then return end
    local h = hum()
    if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

track(LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    if unloaded then return end
    refreshCharCache()
    applyCharMods()
    if S.Fullbright then setFullbright(true) end
    log("Nhân vật hồi sinh")
end))

track(Players.PlayerRemoving:Connect(function(p)
    removeESP(p)
end))

track(RunService.RenderStepped:Connect(function()
    if unloaded then return end
    updateTracers()
    updateFly()
end))

local lastLogic, lastHud = 0, 0

track(RunService.Heartbeat:Connect(function()
    if unloaded then return end
    local now = os.clock()

    if S.BurstActive and now >= burstEnd then
        S.BurstActive = false
        local h = hum()
        if h then h.WalkSpeed = S.WalkEnabled and S.WalkSpeed or 16 end
        syncToggles()
        log("Speed Burst kết thúc")
    end

    if now - lastLogic >= 0.22 then
        lastLogic = now
        applyCharMods()
        updateESP()
        updateDangerAlert()

        local root = hrp()
        local h = hum()

        if now - lastSafeCheck >= 0.8 then
            lastSafeCheck = now
            if root and h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 and not S.Fly then
                lastSafeCFrame = root.CFrame
            end
        end

        if root and S.AntiVoid and not S.Fly and root.Position.Y < -60 and lastSafeCFrame then
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
            log("Anti-Void: Đã cứu")
        end
    end

    if S.AutoSteal and not stealing and now - lastAutoSteal >= 1.0 then
        lastAutoSteal = now
        autoStealLoop()
    end

    if now - lastHud >= 1 then
        lastHud = now
        local h = hum()
        local root = hrp()
        local hud = string.format(
            "HP: %d | Speed: %d\nY: %d",
            h and math.floor(h.Health) or 0,
            h and math.floor(h.WalkSpeed) or 0,
            root and math.floor(root.Position.Y) or 0
        )
        if S.BlockedCount > 0 then
            hud = hud .. " | Chặn: " .. S.BlockedCount
        end
        HUDText.Text = hud

        if currentTab == "BẢO VỆ" then
            local logLabel = Body:FindFirstChild("LogLabel")
            if logLabel then logLabel.Text = table.concat(S.Logs, "\n") end
            local antiInfo = Body:FindFirstChild("AntiInfoLbl")
            if antiInfo then antiInfo.Text = "  Đã chặn: " .. S.BlockedCount .. " lệnh nguy hiểm" end
        end
    end
end))

-- Khởi tạo
local okInit, errInit = pcall(function()
    refreshCharCache()
    renderTab("ESP")
    Window.Visible = true
    ToggleBar.Visible = true
    ToggleBar.Text = "☰ STEAL AN EGG HUB"
    uiOpen = true
end)

if okInit then
    log("v1.0 sẵn sàng")
    print("[Steal An Egg Hub v1.0] Đã tải thành công! Bấm '☰ STEAL AN EGG HUB' để mở menu.")
else
    warn("[Steal An Egg Hub v1.0] Lỗi khởi tạo: " .. tostring(errInit))
end

task.delay(1.2, function()
    if not unloaded then setupAntiBanSafe() end
end)
