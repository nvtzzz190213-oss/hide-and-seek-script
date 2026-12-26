--[[
    STEAL AN EGG HUB v2.0
    Tương thích: Delta Executor (Mobile + PC) | Tiếng Việt
    Mới: Ưu tiên trứng giá trị cao nhất | Bấm lấy trộm thực sự | Tele về chuồng & đặt trứng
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
local CONFIG_FILE = "steal_egg_hub_v2_config.json"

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
    Orange    = Color3.fromRGB(255,130,0),
    Purple    = Color3.fromRGB(155,89,182)
}

local S = {
    -- ESP
    ESP_Egg = false, ESP_Nest = false, ESP_Guard = false,
    ESPDistance = true, ESPValue = true, ESPMaxDist = 600,
    Tracer = false, DangerAlert = true, AlertDist = 30,

    -- Character
    WalkEnabled = false, WalkSpeed = 45,
    JumpEnabled = false, JumpPower = 90,
    InfiniteJump = false, Noclip = false,
    Fly = false, FlySpeed = 60,
    BurstActive = false,

    -- Auto Steal
    AutoSteal = false,
    PriorityHighValue = true,
    StealSpeed = 0.25,
    GuardBypass = false,
    MaxPerCycle = 3,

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
    "ESP_Egg","ESP_Nest","ESP_Guard","ESPDistance","ESPValue","ESPMaxDist","Tracer",
    "DangerAlert","AlertDist","WalkEnabled","WalkSpeed","JumpEnabled","JumpPower",
    "InfiniteJump","Noclip","FlySpeed","AutoSteal","PriorityHighValue","StealSpeed",
    "GuardBypass","MaxPerCycle","AntiAFK","AntiVoid","Fullbright","LowGFX",
    "AntiKick","AntiRemoteBan","AntiDisconnect","SafeTeleport"
}

local connections = {}
local function track(conn) table.insert(connections, conn); return conn end

local espCache = {}
local tracerLines = {}
local charParts = {}
local charDecals = {}
local lastSafeCFrame = nil
local savedBaseCFrame = nil   -- Chuồng do người dùng lưu hoặc tự phát hiện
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
    while #S.Logs > 14 do table.remove(S.Logs) end
end

local function safeWait(t)
    if S.SafeTeleport then
        task.wait((t or 0.12) * math.random(70, 130) / 100)
    else
        task.wait(t or 0.1)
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
-- PHÂN LOẠI & TÍNH GIÁ TRỊ TRỨNG
--==================================================
local EGG_KW = {"egg","trứng","trung","eggmodel","eggpart","petegg"}
local NEST_KW = {"nest","chuồng","chuong","tổ","to","base","pen","home","deposit","place","căn cứ"}
local GUARD_KW = {"guard","monster","boss","enemy","dragon","snake","spider","quái","bảo vệ"}

local RARITY_SCORE = {
    secret = 100000, admin = 100000, dev = 100000, creator = 100000,
    mythic = 20000, rainbow = 18000, galaxy = 16000, cosmic = 15000,
    legendary = 8000, golden = 6000, dragon = 6500, phoenix = 6000,
    epic = 2500, crystal = 2200, diamond = 2000,
    rare = 800, emerald = 900, ruby = 1000,
    uncommon = 200, silver = 180,
    common = 50, basic = 20
}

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
        if matchKW(obj.Name, EGG_KW) then return true end
        for _, d in ipairs(obj:GetDescendants()) do
            if d:IsA("BasePart") and matchKW(d.Name, EGG_KW) then return true end
        end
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

-- Parse chuỗi giá trị kiểu "1.5K", "2M", "$5000", "10,000"
local function parseValueString(s)
    if type(s) ~= "string" then return 0 end
    s = s:gsub(",", ""):gsub("%$", ""):gsub("₫", "")
    local num, suffix = s:match("(%d+%.?%d*)%s*([KkMmBb]?)")
    if not num then return 0 end
    local val = tonumber(num) or 0
    suffix = suffix:upper()
    if suffix == "K" then val *= 1000
    elseif suffix == "M" then val *= 1000000
    elseif suffix == "B" then val *= 1000000000 end
    return val
end

-- Tính giá trị trứng từ Attribute, Value object và chữ trên bảng
local function getEggValue(obj)
    local score = 0
    if not obj then return 0 end

    -- 1. Tên độ hiếm
    local nameLow = obj.Name:lower()
    for kw, pts in pairs(RARITY_SCORE) do
        if nameLow:find(kw, 1, true) then
            score = math.max(score, pts)
        end
    end

    -- 2. Attribute
    local okA, attrs = pcall(function() return obj:GetAttributes() end)
    if okA and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            local kl = tostring(k):lower()
            if type(v) == "number" then
                if kl:find("value") or kl:find("price") or kl:find("worth") or kl:find("cost") then
                    score = math.max(score, v)
                elseif kl:find("rarity") or kl:find("tier") then
                    score = math.max(score, v * 500)
                end
            elseif type(v) == "string" then
                local vl = v:lower()
                for kw, pts in pairs(RARITY_SCORE) do
                    if vl:find(kw, 1, true) then score = math.max(score, pts) end
                end
                local parsed = parseValueString(v)
                if parsed > 0 then score = math.max(score, parsed) end
            elseif type(v) == "boolean" and v == true then
                if kl:find("secret") then score = math.max(score, 100000)
                elseif kl:find("legend") then score = math.max(score, 8000)
                elseif kl:find("gold") then score = math.max(score, 6000) end
            end
        end
    end

    -- 3. Descendant Values & BillboardGui Text
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("IntValue") or d:IsA("NumberValue") then
            local nl = d.Name:lower()
            if nl:find("value") or nl:find("price") or nl:find("worth") or nl:find("cost") then
                score = math.max(score, tonumber(d.Value) or 0)
            elseif nl:find("rarity") or nl:find("tier") then
                score = math.max(score, (tonumber(d.Value) or 0) * 500)
            end
        elseif d:IsA("StringValue") then
            local vl = d.Value:lower()
            for kw, pts in pairs(RARITY_SCORE) do
                if vl:find(kw, 1, true) then score = math.max(score, pts) end
            end
            local parsed = parseValueString(d.Value)
            if parsed > 0 then score = math.max(score, parsed) end
        elseif d:IsA("TextLabel") and d.Text ~= "" then
            local tl = d.Text:lower()
            for kw, pts in pairs(RARITY_SCORE) do
                if tl:find(kw, 1, true) then score = math.max(score, pts) end
            end
            local parsed = parseValueString(d.Text)
            if parsed > 0 then score = math.max(score, parsed) end
        end
    end

    if score == 0 then score = 10 end
    return score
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
    bb.Size = UDim2.fromOffset(180, 26)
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
            local val = getEggValue(obj)
            local tag = "[TRỨNG"
            if S.ESPValue then tag = tag .. " ★" .. tostring(val) end
            tag = tag .. "]"
            addESP(obj, tag, C.Gold)
        elseif S.ESP_Nest and isNest(obj) then
            addESP(obj, "[CHUỒNG/TỔ]", C.Green)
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
-- TÌM TRỨNG GIÁ TRỊ CAO NHẤT & CHUỒNG CỦA BẠN
--==================================================
local function scanAllEggs()
    local list = {}
    local seen = {}
    local myRoot = hrp()
    local myPos = myRoot and myRoot.Position

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if not seen[obj] and isEgg(obj) then
            -- Bỏ qua trứng đã nằm trong nhân vật
            local c = char()
            if c and obj:IsDescendantOf(c) then continue end
            local pos = getPos(obj)
            if pos then
                seen[obj] = true
                local val = getEggValue(obj)
                local dist = myPos and (pos - myPos).Magnitude or 0
                table.insert(list, {obj = obj, pos = pos, value = val, dist = dist})
            end
        end
    end

    table.sort(list, function(a, b)
        if S.PriorityHighValue then
            if a.value ~= b.value then return a.value > b.value end
            return a.dist < b.dist
        else
            return a.dist < b.dist
        end
    end)
    return list
end

-- Tìm chuồng của bạn: ưu tiên vị trí đã lưu, sau đó tìm theo Owner/Name
local function findMyBase()
    if savedBaseCFrame then
        return savedBaseCFrame.Position
    end

    local best, bestScore = nil, -1
    local myNameLow = LP.Name:lower()
    local myDispLow = LP.DisplayName:lower()

    for _, obj in ipairs(Workspace:GetDescendants()) do
        if isNest(obj) then
            local pos = getPos(obj)
            if pos then
                local score = 0
                local n = obj.Name:lower()
                if n:find(myNameLow, 1, true) or n:find(myDispLow, 1, true) then score += 1000 end
                if n:find("chuồng", 1, true) or n:find("nest", 1, true) or n:find("base", 1, true) or n:find("home", 1, true) then
                    score += 50
                end

                -- Kiểm tra Attribute chủ sở hữu
                local okA, attrs = pcall(function() return obj:GetAttributes() end)
                if okA and type(attrs) == "table" then
                    for k, v in pairs(attrs) do
                        local kl = tostring(k):lower()
                        if kl:find("owner") or kl:find("user") or kl:find("player") or kl:find("team") then
                            if v == LP.UserId or v == LP.Name or v == LP.DisplayName then
                                score += 2000
                            end
                        end
                    end
                end

                -- Kiểm tra ObjectValue trỏ tới LP
                for _, d in ipairs(obj:GetDescendants()) do
                    if d:IsA("ObjectValue") and d.Value == LP then
                        score += 2000
                    elseif d:IsA("StringValue") and (d.Value == LP.Name or d.Value == LP.DisplayName) then
                        score += 1500
                    elseif d:IsA("TextLabel") and d.Text ~= "" then
                        local tl = d.Text:lower()
                        if tl:find(myNameLow, 1, true) or tl:find(myDispLow, 1, true) then
                            score += 1000
                        end
                    end
                end

                if score > bestScore then
                    bestScore = score
                    best = pos
                end
            end
        end
    end

    if best then return best end
    return lastSafeCFrame and lastSafeCFrame.Position or nil
end

--==================================================
-- TƯƠNG TÁC: BẤM "LẤY TRỘM" / "ĐẶT TRỨNG"
--==================================================
local function triggerProximityAndClick(inst)
    if not inst then return false end
    local fired = false

    local function tryOne(o)
        if not o then return end
        local p = o:FindFirstChildOfClass("ProximityPrompt")
        if p then
            local ok = pcall(function()
                if type(fireproximityprompt) == "function" then
                    fireproximityprompt(p)
                else
                    p.HoldDuration = 0
                    p.MaxActivationDistance = 200
                    p.RequiresLineOfSight = false
                    p:InputHoldBegin()
                    task.wait(0.05)
                    p:InputHoldEnd()
                end
            end)
            if ok then fired = true end
        end
        local cd = o:FindFirstChildOfClass("ClickDetector")
        if cd then
            local ok = pcall(function()
                if type(fireclickdetector) == "function" then
                    fireclickdetector(cd, 0)
                end
            end)
            if ok then fired = true end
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
    return fired
end

-- Bấm nút GUI theo từ khóa (Lấy trộm / Steal / Đặt / Nộp / Place / Deposit)
local function clickGuiByKeywords(kws)
    local count = 0
    pcall(function()
        for _, obj in ipairs(PG:GetDescendants()) do
            if obj:IsA("TextButton") or obj:IsA("ImageButton") then
                local txt = ""
                if obj:IsA("TextButton") then txt = obj.Text:lower() end
                for _, d in ipairs(obj:GetDescendants()) do
                    if d:IsA("TextLabel") and d.Text ~= "" then
                        txt = txt .. " " .. d.Text:lower()
                    end
                end
                for _, kw in ipairs(kws) do
                    if txt:find(kw, 1, true) or obj.Name:lower():find(kw, 1, true) then
                        pcall(function()
                            if type(firesignal) == "function" then
                                firesignal(obj.MouseButton1Click)
                                firesignal(obj.Activated)
                            else
                                obj:Click()
                            end
                        end)
                        count += 1
                        break
                    end
                end
            end
        end
    end)
    return count
end

-- Bắn Remote liên quan đến đặt trứng / trộm trứng
local function fireEggRemotes(stageKeywords)
    local fired = 0
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local low = obj.Name:lower()
            for _, kw in ipairs(stageKeywords) do
                if low:find(kw, 1, true) then
                    if obj:IsA("RemoteEvent") then
                        pcall(function() obj:FireServer() end)
                    else
                        pcall(function() obj:InvokeServer() end)
                    end
                    fired += 1
                    break
                end
            end
        end
    end
    return fired
end

-- Kích hoạt Tool cầm tay (nếu có)
local function activateCarryTools()
    local c = char()
    local containers = {c, LP:FindFirstChildOfClass("Backpack")}
    for _, cont in ipairs(containers) do
        if cont then
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Tool") then
                    local n = obj.Name:lower()
                    if n:find("egg") or n:find("trứng") or n:find("steal") or n:find("gậy") or n:find("stick") then
                        pcall(function() obj:Activate() end)
                    end
                end
            end
        end
    end
end

-- Kiểm tra xem nhân vật đang cầm trứng hay không
local function isCarryingEgg()
    local c = char()
    if not c then return false end
    for _, d in ipairs(c:GetDescendants()) do
        if (d:IsA("BasePart") or d:IsA("Model") or d:IsA("Tool")) then
            if matchKW(d.Name, EGG_KW) then return true end
        end
    end
    return false
end

local function stealSpecificEgg(eggInfo)
    local root = hrp()
    if not root or not eggInfo or not eggInfo.obj or not eggInfo.obj.Parent then
        return false
    end

    local egg = eggInfo.obj
    local pos = eggInfo.pos
    if not pos then return false end

    log(string.format("🎯 Nhắm trứng ★%d tại %dm", eggInfo.value, math.floor(eggInfo.dist or 0)))

    -- 1. Tele sát trứng để hiện prompt
    root.AssemblyLinearVelocity = Vector3.zero
    root.CFrame = CFrame.new(pos + Vector3.new(0, 2.5, 0))
    task.wait(0.18)

    -- 2. Bấm lấy trộm
    triggerProximityAndClick(egg)
    clickGuiByKeywords({"lấy trộm", "lay trom", "steal", "nhặt", "nhặt trứng", "take"})
    activateCarryTools()
    fireEggRemotes({"steal", "pickup", "takeegg", "grab", "collectegg"})
    task.wait(0.25)

    -- Thử lại lần 2 nếu chưa cầm được
    if not isCarryingEgg() and egg.Parent then
        triggerProximityAndClick(egg)
        clickGuiByKeywords({"lấy trộm", "steal", "nhặt"})
        task.wait(0.2)
    end

    -- 3. Tìm chuồng của bạn và tele về
    local basePos = findMyBase()
    if not basePos then
        log("Chưa xác định được chuồng! Hãy bấm 'Lưu Chuồng'")
        return false
    end

    safeWait(S.StealSpeed)
    root.AssemblyLinearVelocity = Vector3.zero
    root.CFrame = CFrame.new(basePos + Vector3.new(0, 2.5, 0))
    task.wait(0.2)

    -- 4. Đặt / nộp trứng vào chuồng
    triggerProximityAndClick(char()) -- prompt ngay dưới chân nhân vật
    clickGuiByKeywords({"đặt", "dat", "nộp", "nop", "place", "deposit", "sell", "bán", "thu"})
    fireEggRemotes({"place", "deposit", "drop", "nest", "sell", "store"})
    activateCarryTools()

    -- Đè nhân vật vào chuồng để kích hoạt Touched nếu game dùng va chạm
    task.wait(0.12)
    root.CFrame = CFrame.new(basePos)

    log("✅ Đã mang trứng ★" .. tostring(eggInfo.value) .. " về chuồng và đặt")
    return true
end

local function autoStealCycle()
    if stealing or unloaded then return end
    local root = hrp()
    if not root then return end

    stealing = true
    task.spawn(function()
        local ok, err = pcall(function()
            local eggs = scanAllEggs()
            if #eggs == 0 then
                log("Không tìm thấy trứng nào")
                return
            end

            local limit = math.max(1, tonumber(S.MaxPerCycle) or 3)
            local done = 0
            for i = 1, math.min(#eggs, limit) do
                if unloaded or not eggs[i] or not eggs[i].obj.Parent then break end
                if not S.AutoSteal and i > 1 then break end
                local success = stealSpecificEgg(eggs[i])
                if success then done += 1 end
                safeWait(0.2)
            end

            log("Chu trình trộm hoàn tất: " .. done .. "/" .. math.min(#eggs, limit))
        end)
        if not ok then
            log("Lỗi Auto Steal: " .. tostring(err))
        end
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
Window.Size = UDim2.fromOffset(540, 300)
Window.Position = UDim2.new(0.5, -270, 0.5, -150)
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
ToggleBar.Text = "☰ STEAL AN EGG v2"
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
    ToggleBar.Text = uiOpen and "☰ STEAL AN EGG v2" or "☰ MỞ MENU"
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
Title.Text = "STEAL AN EGG • v2.0 (HIGH VALUE + PLACE)"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 10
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
Sidebar.Size = UDim2.fromOffset(90, 240)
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
        toggle(g, "ESP Chuồng / Tổ", "ESP_Nest")
        toggle(g, "ESP Quái canh gác", "ESP_Guard")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Hiện giá trị ★", "ESPValue")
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
        groupTitle("TRỘM TRỨNG GIÁ TRỊ CAO NHẤT")
        local gAuto = grid()
        toggle(gAuto, "Auto Steal (Tự động trộm)", "AutoSteal", function(v)
            if v then log("Bật Auto Steal") else log("Tắt Auto Steal") end
        end)
        toggle(gAuto, "Ưu tiên trứng ★ cao nhất", "PriorityHighValue")
        action(gAuto, "🚀 Trộm trứng ★ cao nhất ngay", function()
            autoStealCycle()
        end, C.Green)
        action(gAuto, "📦 Về chuồng & đặt trứng", function()
            local root = hrp()
            local basePos = findMyBase()
            if root and basePos then
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = CFrame.new(basePos + Vector3.new(0, 2.5, 0))
                task.wait(0.15)
                triggerProximityAndClick(char())
                clickGuiByKeywords({"đặt", "dat", "nộp", "nop", "place", "deposit", "sell", "bán", "thu"})
                fireEggRemotes({"place", "deposit", "drop", "nest", "sell", "store"})
                log("Đã đặt trứng tại chuồng")
            else
                log("Chưa rõ chuồng — hãy bấm 'Lưu Chuồng'")
            end
        end, C.Teal)

        choices("SỐ TRỨNG MỖI LƯỢT", {1, 3, 5}, "MaxPerCycle")
        choices("TỐC ĐỘ TRỘM (giây)", {0.1, 0.25, 0.5}, "StealSpeed")

        groupTitle("CHUỒNG CỦA BẠN")
        local gBase = grid()
        action(gBase, "🎯 Lưu Chuồng Hiện Tại", function()
            local root = hrp()
            if root then
                savedBaseCFrame = root.CFrame
                log("Đã lưu chuồng tại Y=" .. math.floor(root.Position.Y))
            end
        end, C.Purple)
        action(gBase, "📍 Tele về chuồng đã lưu", function()
            if savedBaseCFrame then
                teleportTo(savedBaseCFrame.Position)
            else
                local p = findMyBase()
                if p then teleportTo(p) else log("Chưa lưu chuồng") end
            end
        end, C.Green)

        groupTitle("CHỐNG QUÁI")
        local gGuard = grid()
        toggle(gGuard, "Guard Bypass (Tắt hitbox quái)", "GuardBypass", function(v)
            if v then updateGuardBypass(); log("Bật Guard Bypass") else log("Tắt Guard Bypass") end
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
        action(gTp, "⚡ Tới trứng ★ cao nhất", function()
            local eggs = scanAllEggs()
            if #eggs > 0 then
                teleportTo(eggs[1].pos)
                log("Tele tới trứng ★" .. tostring(eggs[1].value))
            else
                log("Không tìm thấy trứng")
            end
        end, C.Gold)
        action(gTp, "🏠 Về chuồng của bạn", function()
            local basePos = findMyBase()
            if basePos then teleportTo(basePos) else log("Không tìm thấy chuồng") end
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
        local gSafe = grid()
        action(gSafe, "Lưu vị trí", function()
            local root = hrp()
            if root then lastSafeCFrame = root.CFrame; log("Đã lưu vị trí") end
        end)
        action(gSafe, "Quay lại vị trí", function()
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

quickButton("🚀 TRỘM★", autoStealCycle)
quickButton("🏠 CHUỒNG", function()
    local root = hrp()
    local basePos = findMyBase()
    if root and basePos then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(basePos + Vector3.new(0, 2.5, 0))
        task.wait(0.15)
        clickGuiByKeywords({"đặt", "nộp", "place", "deposit", "sell", "bán", "thu"})
        fireEggRemotes({"place", "deposit", "drop", "nest", "sell", "store"})
    end
end)
quickButton("🎯 LƯU TỔ", function()
    local root = hrp()
    if root then
        savedBaseCFrame = root.CFrame
        log("Đã lưu chuồng tại Y=" .. math.floor(root.Position.Y))
    end
end)
quickButton("🧹 ESP", function()
    S.ESP_Egg = false; S.ESP_Nest = false; S.ESP_Guard = false
    S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); syncToggles()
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
HUD.Size = UDim2.fromOffset(160, 62)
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
    print("[Steal An Egg Hub v2.0] Đã gỡ Hub sạch.")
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

    if S.AutoSteal and not stealing and now - lastAutoSteal >= 1.2 then
        lastAutoSteal = now
        autoStealCycle()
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
    ToggleBar.Text = "☰ STEAL AN EGG v2"
    uiOpen = true
end)

if okInit then
    log("v2.0 sẵn sàng — trứng ★ cao nhất + bấm lấy trộm + đặt ở chuồng")
    print("[Steal An Egg Hub v2.0] Đã tải thành công!")
else
    warn("[Steal An Egg Hub v2.0] Lỗi khởi tạo: " .. tostring(errInit))
end

task.delay(1.2, function()
    if not unloaded then setupAntiBanSafe() end
end)
