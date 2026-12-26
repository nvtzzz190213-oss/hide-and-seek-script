--[[
    MEGA KAMEREON HUB v2.1 FIXED
    Sửa: nhận diện vai trò đa tầng | ESP không lặp | Hitbox khôi phục | AutoShoot
    Thêm: Tab DEBUG liệt kê người chơi + vai trò + Tool + Attribute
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

local GUI_NAME = "MegaKamereonGui"
local ALERT_NAME = "MK_Alert"
local CONFIG_FILE = "mega_kamereon_v21_config.json"

pcall(function()
    if type(_G.MK_Unload) == "function" then _G.MK_Unload() end
end)
pcall(function()
    local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end
    local b = PG:FindFirstChild(ALERT_NAME); if b then b:Destroy() end
end)

local C = {
    Bg        = Color3.fromRGB(12, 14, 22),
    Panel     = Color3.fromRGB(17, 20, 32),
    Card      = Color3.fromRGB(25, 29, 45),
    CardHover = Color3.fromRGB(33, 39, 60),
    Sidebar   = Color3.fromRGB(15, 18, 28),
    Border    = Color3.fromRGB(42, 50, 74),
    Cyan      = Color3.fromRGB(0, 229, 255),
    Purple    = Color3.fromRGB(168, 85, 247),
    Green     = Color3.fromRGB(34, 197, 94),
    Red       = Color3.fromRGB(239, 68, 68),
    Orange    = Color3.fromRGB(255, 140, 0),
    Gold      = Color3.fromRGB(250, 204, 21),
    Text      = Color3.fromRGB(241, 245, 249),
    SubText   = Color3.fromRGB(148, 163, 184),
    Gray      = Color3.fromRGB(200, 200, 200)
}

local S = {
    ESP_Seeker = true, ESP_Hider = true, ESP_Spectator = false,
    ESPDistance = true, ESPMaxDist = 500, Tracer = false,
    DangerAlert = true, AlertDist = 35,

    AutoPaint = false, Stealth = false, Freeze = false,

    AimLock = false, AutoShoot = false, AimFOV = 120, AimSmoothness = 0.15,
    HitboxExpander = false, HitboxSize = 15,

    WalkEnabled = false, WalkSpeed = 35,
    JumpEnabled = false, JumpPower = 85,
    InfiniteJump = false, Noclip = false,
    Fly = false, FlySpeed = 60,
    BurstActive = false,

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
    "ESP_Seeker","ESP_Hider","ESP_Spectator","ESPDistance","ESPMaxDist","Tracer",
    "DangerAlert","AlertDist","AutoPaint","Stealth","Freeze",
    "AimLock","AutoShoot","AimFOV","AimSmoothness","HitboxExpander","HitboxSize",
    "WalkEnabled","WalkSpeed","JumpEnabled","JumpPower","InfiniteJump","Noclip",
    "FlySpeed","AntiAFK","AntiVoid","Fullbright","LowGFX","AntiKick",
    "AntiRemoteBan","AntiDisconnect","SafeTeleport"
}

local connections = {}
local function track(conn) table.insert(connections, conn); return conn end

local espCache = {}
local tracerLines = {}
local charParts = {}
local charDecals = {}
local stealthHiddenGuis = {}
local origHeadSizes = {}
local lastSafeCFrame = nil
local burstEnd = 0
local lastSafeCheck = 0
local lowGfxOriginals = {}
local lowGfxRunning = false
local fullbrightOriginal = nil
local panicMode = false
local unloaded = false
local antiBanHooked = false
local flyBV, flyBG
local aimTarget = nil

local GUI, AlertUI, AlertLabel, alertEdges, Window, Body, FAB
local HUD, HUDText, RoleBadge, FPSLabel, ToastContainer
local toggleCallbacks = {}
local debugRefreshId = 0

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function log(msg)
    local stamp = string.format("%.1f", os.clock())
    table.insert(S.Logs, 1, "[" .. stamp .. "] " .. msg)
    while #S.Logs > 30 do table.remove(S.Logs) end
end

local function toast(title, msg, color)
    if not ToastContainer or unloaded then return end
    color = color or C.Cyan
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(1, -16, 0, 40)
    frame.BackgroundColor3 = C.Panel
    frame.BackgroundTransparency = 0.08
    frame.ZIndex = 200
    frame.Parent = ToastContainer
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", frame)
    stroke.Color = color; stroke.Thickness = 1.2; stroke.Transparency = 0.3

    local bar = Instance.new("Frame", frame)
    bar.Size = UDim2.new(0, 3, 1, -12)
    bar.Position = UDim2.new(0, 6, 0, 6)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

    local t1 = Instance.new("TextLabel", frame)
    t1.BackgroundTransparency = 1
    t1.Position = UDim2.new(0, 16, 0, 3)
    t1.Size = UDim2.new(1, -20, 0, 16)
    t1.Text = title; t1.TextColor3 = C.Text
    t1.Font = Enum.Font.GothamBold; t1.TextSize = 11
    t1.TextXAlignment = Enum.TextXAlignment.Left

    local t2 = Instance.new("TextLabel", frame)
    t2.BackgroundTransparency = 1
    t2.Position = UDim2.new(0, 16, 0, 19)
    t2.Size = UDim2.new(1, -20, 0, 15)
    t2.Text = msg; t2.TextColor3 = C.SubText
    t2.Font = Enum.Font.Gotham; t2.TextSize = 9
    t2.TextXAlignment = Enum.TextXAlignment.Left

    frame.Position = UDim2.new(0, 0, 0, -50)
    TweenService:Create(frame, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 0, 0, 4)
    }):Play()

    task.delay(2.2, function()
        if not frame.Parent then return end
        TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Position = UDim2.new(0, 0, 0, -50), BackgroundTransparency = 1
        }):Play()
        task.wait(0.22); frame:Destroy()
    end)
end

local function safeWait(t)
    if S.SafeTeleport then task.wait((t or 0.12) * math.random(70, 130) / 100)
    else task.wait(t or 0.1) end
end

--==================================================
-- CONFIG
--==================================================
local function saveConfig()
    if type(writefile) ~= "function" then toast("Config", "Không hỗ trợ writefile", C.Red); return end
    local data = {}
    for _, k in ipairs(SAVE_KEYS) do data[k] = S[k] end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if ok then
        local wOk = pcall(writefile, CONFIG_FILE, encoded)
        toast("Config", wOk and "Đã lưu cấu hình" or "Lỗi ghi file", wOk and C.Green or C.Red)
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
-- NHẬN DIỆN VAI TRÒ ĐA TẦNG
--==================================================
local SEEKER_KW = {"seeker","hunter","shooter","thợ săn","tho san","killer","sát thủ"}
local HIDER_KW  = {"hider","chameleon","camou","tắc kè","tac ke","mouse","chuột","trốn","hiding"}
local SPEC_KW   = {"spectator","spectate","khán giả","khan gia","observer"}
local EXACT_ONLY = {hider=true, mouse=true, spectate=true}

local function matchKW(text, kws)
    if type(text) ~= "string" then return false end
    local low = text:lower()
    for _, kw in ipairs(kws) do
        if low == kw then return true end
        if not EXACT_ONLY[kw] and #kw >= 4 and low:find(kw, 1, true) then return true end
    end
    return false
end

local globalRoles = {seeker = {}, hider = {}, spectator = {}}
local lastGlobalScan = 0

local function scanGlobalRoles(force)
    local now = os.clock()
    if not force and now - lastGlobalScan < 5 then return end
    lastGlobalScan = now
    local newRoles = {seeker = {}, hider = {}, spectator = {}}

    task.spawn(function()
        local ok = pcall(function()
            local count = 0
            for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
                count += 1
                if count % 800 == 0 then task.wait() end
                if obj:IsA("ObjectValue") and obj.Value then
                    local val = obj.Value
                    local pname = nil
                    if val:IsA("Player") then pname = val.Name
                    elseif val:IsA("Model") then
                        local pl = Players:GetPlayerFromCharacter(val)
                        if pl then pname = pl.Name end
                    end
                    if pname then
                        local nl = obj.Name:lower()
                        if nl:find("seeker") or nl:find("hunter") or nl:find("shooter") then
                            newRoles.seeker[pname] = true
                        elseif nl:find("hider") or nl:find("chameleon") or nl:find("camou") then
                            newRoles.hider[pname] = true
                        elseif nl:find("spec") then
                            newRoles.spectator[pname] = true
                        end
                    end
                end
            end

            for _, folder in ipairs(Workspace:GetChildren()) do
                local nl = folder.Name:lower()
                local role = nil
                if nl:find("seeker") or nl:find("hunter") or nl:find("shooter") then role = "seeker"
                elseif nl:find("hider") or nl:find("chameleon") or nl:find("camou") then role = "hider"
                elseif nl:find("spectator") then role = "spectator" end
                if role then
                    local c2 = 0
                    for _, d in ipairs(folder:GetDescendants()) do
                        c2 += 1
                        if c2 % 500 == 0 then task.wait() end
                        if d:IsA("Model") then
                            local pl = Players:GetPlayerFromCharacter(d)
                            if pl then newRoles[role][pl.Name] = true end
                        elseif d:IsA("ObjectValue") and d.Value then
                            local pl = d.Value:IsA("Player") and d.Value or (d.Value:IsA("Model") and Players:GetPlayerFromCharacter(d.Value))
                            if pl then newRoles[role][pl.Name] = true end
                        end
                    end
                end
            end
        end)
        if ok then
            globalRoles = newRoles
        end
    end)
end

local function collectAttrs(inst)
    local out = {}
    local ok, attrs = pcall(function() return inst:GetAttributes() end)
    if ok and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            if type(v) ~= "table" then
                out[tostring(k)] = v
            end
        end
    end
    return out
end

local function classifyRoleValue(k, v)
    local kl = tostring(k):lower()
    if type(v) == "boolean" then
        if v then
            if kl:find("seeker") or kl:find("hunter") or kl:find("shooter") then return "Seeker" end
            if kl:find("hider") or kl:find("chameleon") or kl:find("camou") then return "Hider" end
            if kl:find("spec") then return "Spectator" end
        end
    elseif type(v) == "string" then
        if matchKW(v, SEEKER_KW) then return "Seeker" end
        if matchKW(v, HIDER_KW) then return "Hider" end
        if matchKW(v, SPEC_KW) then return "Spectator" end
    elseif type(v) == "number" then
        if v ~= 0 then
            if kl:find("seeker") or kl:find("hunter") then return "Seeker" end
            if kl:find("hider") or kl:find("chameleon") then return "Hider" end
        end
    end
    return nil
end

local function hasTag(inst, kws)
    if not inst then return false end
    local ok, tags = pcall(function() return CollectionService:GetTags(inst) end)
    if ok and type(tags) == "table" then
        for _, tag in ipairs(tags) do
            if matchKW(tag, kws) then return true end
        end
    end
    return false
end

local function detectRole(p)
    if not p then return "Unknown" end

    if p.Team then
        if matchKW(p.Team.Name, SEEKER_KW) then return "Seeker" end
        if matchKW(p.Team.Name, HIDER_KW) then return "Hider" end
        if matchKW(p.Team.Name, SPEC_KW) then return "Spectator" end
    end

    if hasTag(p, SEEKER_KW) then return "Seeker" end
    if hasTag(p, HIDER_KW) then return "Hider" end
    if hasTag(p, SPEC_KW) then return "Spectator" end

    local pAttrs = collectAttrs(p)
    for k, v in pairs(pAttrs) do
        local r = classifyRoleValue(k, v)
        if r then return r end
    end

    local c = p.Character
    if c then
        if hasTag(c, SEEKER_KW) then return "Seeker" end
        if hasTag(c, HIDER_KW) then return "Hider" end

        local cAttrs = collectAttrs(c)
        for k, v in pairs(cAttrs) do
            local r = classifyRoleValue(k, v)
            if r then return r end
        end

        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("BoolValue") and d.Value then
                local nl = d.Name:lower()
                if nl:find("seeker") or nl:find("hunter") then return "Seeker" end
                if nl:find("hider") or nl:find("chameleon") then return "Hider" end
                if nl:find("spec") then return "Spectator" end
            elseif d:IsA("StringValue") then
                if matchKW(d.Value, SEEKER_KW) then return "Seeker" end
                if matchKW(d.Value, HIDER_KW) then return "Hider" end
                if matchKW(d.Value, SPEC_KW) then return "Spectator" end
            elseif d:IsA("ObjectValue") and d.Value then
                local nl = d.Name:lower()
                if nl:find("seeker") then return "Seeker" end
                if nl:find("hider") then return "Hider" end
            end
        end

        local head = c:FindFirstChild("Head")
        if head then
            for _, d in ipairs(head:GetDescendants()) do
                if d:IsA("TextLabel") and d.Text ~= "" then
                    if matchKW(d.Text, SEEKER_KW) then return "Seeker" end
                    if matchKW(d.Text, HIDER_KW) then return "Hider" end
                    if matchKW(d.Text, SPEC_KW) then return "Spectator" end
                end
            end
        end

        for _, cont in ipairs({c, p:FindFirstChildOfClass("Backpack")}) do
            if cont then
                for _, obj in ipairs(cont:GetChildren()) do
                    if obj:IsA("Tool") then
                        local tn = (obj.Name .. " " .. tostring(obj.ToolTip)):lower()
                        if tn:find("gun") or tn:find("paint") or tn:find("blaster") or tn:find("shoot")
                        or tn:find("súng") or tn:find("bắn") or tn:find("kamereon") or tn:find("color gun") then
                            return "Seeker"
                        end
                        if tn:find("camou") or tn:find("tắc kè") or tn:find("cloak") or tn:find("skin") or tn:find("đổi màu") then
                            return "Hider"
                        end
                    end
                end
            end
        end
    end

    if globalRoles.seeker[p.Name] then return "Seeker" end
    if globalRoles.hider[p.Name] then return "Hider" end
    if globalRoles.spectator[p.Name] then return "Spectator" end

    return "Unknown"
end

local roleCache = {}
local lastRoleUpdate = 0

local function refreshRoleCache(force)
    local now = os.clock()
    if not force and now - lastRoleUpdate < 1 then return end
    lastRoleUpdate = now
    scanGlobalRoles(force)
    for _, pl in ipairs(Players:GetPlayers()) do
        local ok, r = pcall(detectRole, pl)
        roleCache[pl] = ok and r or "Unknown"
    end
end

local function getRole(p)
    if not p then return "Unknown" end
    refreshRoleCache(false)
    return roleCache[p] or "Unknown"
end

--==================================================
-- ESP (FIX KHÔNG LẶP KHOẢNG CÁCH)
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

local function addESP(ad, baseTag, color)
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
    bb.Size = UDim2.fromOffset(160, 22)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = S.ESPMaxDist
    bb.Parent = ad

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1,1)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.TextStrokeTransparency = 0.2
    lbl.TextStrokeColor3 = Color3.new(0,0,0)
    lbl.TextColor3 = color
    lbl.Text = baseTag
    lbl.Parent = bb

    espCache[ad] = {Highlight = hl, Billboard = bb, Label = lbl, BaseTag = baseTag, Color = color}
end

local function updateESP()
    for ad in pairs(espCache) do
        if not ad or not ad.Parent then removeESP(ad) end
    end

    if not S.ESP_Seeker and not S.ESP_Hider and not S.ESP_Spectator then
        if next(espCache) then clearESP() end
        return
    end

    local myRoot = hrp()
    if not myRoot then return end
    local myPos = myRoot.Position

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local role = getRole(p)
            local show = false
            local color = C.Gray
            local tag = "[?]"

            if role == "Seeker" then
                if S.ESP_Seeker then show = true; color = C.Orange; tag = "[SEEKER]" end
            elseif role == "Hider" then
                if S.ESP_Hider then show = true; color = C.Green; tag = "[HIDER]" end
            elseif role == "Spectator" then
                if S.ESP_Spectator then show = true; color = C.Gold; tag = "[SPEC]" end
            else
                if S.ESP_Seeker or S.ESP_Hider then
                    show = true
                    color = C.Gray
                    tag = "[?]"
                end
            end

            if show then
                local baseTag = tag .. " " .. p.DisplayName
                local e = espCache[p.Character]
                if not e then
                    addESP(p.Character, baseTag, color)
                    e = espCache[p.Character]
                end
                if e then
                    e.BaseTag = baseTag
                    e.Highlight.FillColor = color
                    e.Label.TextColor3 = color
                    local dist = (p.Character.HumanoidRootPart.Position - myPos).Magnitude
                    e.Label.Text = S.ESPDistance and (baseTag .. " [" .. math.floor(dist) .. "m]") or baseTag
                end
            else
                removeESP(p.Character)
            end
        end
    end
end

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
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local role = getRole(p)
            local show = (role == "Seeker" and S.ESP_Seeker) or (role == "Hider" and S.ESP_Hider) or (role == "Spectator" and S.ESP_Spectator) or (role == "Unknown" and (S.ESP_Seeker or S.ESP_Hider))
            if show then
                local root = p.Character.HumanoidRootPart
                local dist = (root.Position - myRoot.Position).Magnitude
                if dist <= S.ESPMaxDist then
                    active[p] = true
                    local entry = tracerLines[p]
                    if not entry then
                        local ok, line = pcall(Drawing.new, "Line")
                        if ok and line then
                            line.Thickness = 1.5
                            line.Transparency = 0.85
                            entry = {line = line}
                            tracerLines[p] = entry
                        end
                    end
                    if entry and entry.line then
                        entry.line.Color = (role == "Seeker") and Color3.fromRGB(255,140,0) or Color3.fromRGB(0,255,150)
                        local screenPos, onScreen = cam:WorldToViewportPoint(root.Position)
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
    end
    for k, entry in pairs(tracerLines) do
        if not active[k] then
            if entry.line then pcall(function() entry.line:Remove() end) end
            tracerLines[k] = nil
        end
    end
end

--==================================================
-- CẢNH BÁO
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
    f.BackgroundColor3 = C.Red
    f.BorderSizePixel = 0
    f.BackgroundTransparency = 1
    f.ZIndex = 5
    if side == "Top" then f.Size = UDim2.new(1,0,0,12); f.Position = UDim2.new(0,0,0,0)
    elseif side == "Bottom" then f.Size = UDim2.new(1,0,0,12); f.Position = UDim2.new(0,0,1,-12)
    elseif side == "Left" then f.Size = UDim2.new(0,12,1,0); f.Position = UDim2.new(0,0,0,0)
    else f.Size = UDim2.new(0,12,1,0); f.Position = UDim2.new(1,-12,0,0) end
    f.Parent = AlertUI
    alertEdges[side] = f
end

AlertLabel = Instance.new("TextLabel")
AlertLabel.Size = UDim2.fromOffset(240, 28)
AlertLabel.Position = UDim2.new(0.5, -120, 0, 34)
AlertLabel.BackgroundColor3 = C.Red
AlertLabel.BackgroundTransparency = 0.15
AlertLabel.TextColor3 = C.Text
AlertLabel.Font = Enum.Font.GothamBold
AlertLabel.TextSize = 12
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
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and getRole(p) == "Seeker" and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local d = (p.Character.HumanoidRootPart.Position - myRoot.Position).Magnitude
            if d < nearDist then nearDist = d end
        end
    end
    if nearDist <= S.AlertDist then
        local pulse = 0.55 + 0.35 * math.abs(math.sin(os.clock() * 7))
        for _, f in pairs(alertEdges) do
            f.BackgroundTransparency = math.clamp(pulse, 0.25, 0.85)
        end
        AlertLabel.Visible = true
        AlertLabel.Text = string.format("[!] SEEKER GẦN: %dm", math.floor(nearDist))
    else
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
    end
end

--==================================================
-- CHARACTER MODS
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

            if S.Stealth then
                if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
                if part.Transparency ~= 1 then part.Transparency = 1 end
            else
                if data.trans ~= nil and part.LocalTransparencyModifier ~= data.trans then
                    part.LocalTransparencyModifier = data.trans
                end
                if data.rawTrans ~= nil and part.Transparency ~= data.rawTrans then
                    part.Transparency = data.rawTrans
                end
            end
        end
    end

    for dec, orig in pairs(charDecals) do
        if dec and dec.Parent then
            local target = S.Stealth and 1 or orig
            if dec.Transparency ~= target then dec.Transparency = target end
        end
    end

    if S.Stealth then
        for _, obj in ipairs(c:GetDescendants()) do
            if (obj:IsA("BillboardGui") or obj:IsA("SurfaceGui")) and obj.Enabled then
                obj.Enabled = false
                stealthHiddenGuis[obj] = true
            end
        end
    else
        for obj in pairs(stealthHiddenGuis) do
            if obj and obj.Parent then pcall(function() obj.Enabled = true end) end
        end
        table.clear(stealthHiddenGuis)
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

track(RunService.Stepped:Connect(function()
    if unloaded or not S.Noclip then return end
    for part in pairs(charParts) do
        if part and part.Parent and part.CanCollide then
            part.CanCollide = false
        end
    end
end))

--==================================================
-- AUTO PAINT & FREEZE
--==================================================
local function findPaintTool()
    local c = LP.Character
    local containers = {c, LP:FindFirstChildOfClass("Backpack")}
    for _, cont in ipairs(containers) do
        if cont then
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Tool") then
                    local tn = (obj.Name .. " " .. tostring(obj.ToolTip)):lower()
                    if tn:find("camou") or tn:find("paint") or tn:find("color") or tn:find("skin") or tn:find("đổi màu") or tn:find("chameleon") then
                        return obj
                    end
                end
            end
        end
    end
    return nil
end

local function updateAutoPaint()
    if not S.AutoPaint or unloaded then return end
    local c = char()
    local root = hrp()
    if not c or not root then return end

    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {c}
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local result = Workspace:Raycast(root.Position, Vector3.new(0, -1, 0) * 25, rayParams)
    if result and result.Instance then
        local color = result.Instance.Color
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                pcall(function() p.Color = color end)
            end
        end
    end

    local tool = findPaintTool()
    if tool then pcall(function() tool:Activate() end) end
end

local function updateFreeze()
    if not S.Freeze or unloaded then return end
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and not p.Anchored then p.Anchored = true end
    end
end

--==================================================
-- AIM LOCK & AUTO SHOOT & HITBOX (FIXED)
--==================================================
local function findShootTool()
    local c = LP.Character
    local containers = {c, LP:FindFirstChildOfClass("Backpack")}
    for _, cont in ipairs(containers) do
        if cont then
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Tool") then
                    local tn = (obj.Name .. " " .. tostring(obj.ToolTip)):lower()
                    if tn:find("gun") or tn:find("paint") or tn:find("blaster") or tn:find("shoot")
                    or tn:find("súng") or tn:find("bắn") or tn:find("kamereon") or tn:find("color gun") then
                        return obj
                    end
                end
            end
        end
    end
    return nil
end

local function getNearestHider()
    local myRoot = hrp()
    local cam = Workspace.CurrentCamera
    if not myRoot or not cam then return nil end
    local best, minScore = nil, math.huge
    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X / 2, vp.Y / 2)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and getRole(p) == "Hider" and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            local root = p.Character.HumanoidRootPart
            local dist = (root.Position - myRoot.Position).Magnitude
            if dist <= S.ESPMaxDist then
                local screenPos, onScreen = cam:WorldToViewportPoint(root.Position)
                if onScreen and screenPos.Z > 0 then
                    local sd = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                    if sd <= S.AimFOV and sd < minScore then
                        minScore = sd; best = p
                    end
                end
            end
        end
    end
    return best
end

local function updateAimLock()
    if not S.AimLock or unloaded or panicMode then aimTarget = nil; return end
    local target = getNearestHider()
    if not target then aimTarget = nil; return end
    aimTarget = target
    local cam = Workspace.CurrentCamera
    local targetRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
    if cam and targetRoot then
        local goal = CFrame.new(cam.CFrame.Position, targetRoot.Position)
        cam.CFrame = cam.CFrame:Lerp(goal, math.clamp(S.AimSmoothness, 0.05, 1))
    end
    if S.AutoShoot then
        local tool = findShootTool()
        if tool then pcall(function() tool:Activate() end) end
    end
end

local function updateHitboxExpander()
    if not S.HitboxExpander or unloaded then
        for head, sz in pairs(origHeadSizes) do
            if head and head.Parent then pcall(function() head.Size = sz end) end
        end
        table.clear(origHeadSizes)
        return
    end

    local size = Vector3.new(S.HitboxSize, S.HitboxSize, S.HitboxSize)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and getRole(p) == "Hider" and p.Character then
            local head = p.Character:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                if not origHeadSizes[head] then
                    origHeadSizes[head] = head.Size
                end
                pcall(function()
                    head.Size = size
                    head.CanCollide = false
                end)
            end
        end
    end
end

--==================================================
-- FLY & FULLBRIGHT & LOW GFX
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
        vel = (combined.Magnitude > 0.05 and combined.Unit or dir.Unit) * S.FlySpeed
    end
    flyBV.Velocity = vel
    if cam then flyBG.CFrame = cam.CFrame end
    h.PlatformStand = true
end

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
    elseif fullbrightOriginal then
        Lighting.Ambient = fullbrightOriginal.Ambient
        Lighting.OutdoorAmbient = fullbrightOriginal.OutdoorAmbient
        Lighting.Brightness = fullbrightOriginal.Brightness
        Lighting.ClockTime = fullbrightOriginal.ClockTime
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
    end
end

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
    end
end

--==================================================
-- GUI NEON GLASS COMPACT
--==================================================
GUI = Instance.new("ScreenGui")
GUI.Name = GUI_NAME
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 99999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local Scale = Instance.new("UIScale", GUI)
local function updateScale()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local v = cam.ViewportSize
    Scale.Scale = math.clamp(math.min(v.X/480, v.Y/300), 0.68, 0.96)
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

local function stroke(obj, color, thickness, trans)
    local s = Instance.new("UIStroke")
    s.Color = color or C.Border
    s.Thickness = thickness or 1
    s.Transparency = trans or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = obj
    return s
end

ToastContainer = Instance.new("Frame")
ToastContainer.Name = "MK_Toasts"
ToastContainer.Size = UDim2.new(0, 240, 0, 90)
ToastContainer.Position = UDim2.new(0.5, -120, 0, 46)
ToastContainer.BackgroundTransparency = 1
ToastContainer.ZIndex = 199
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer)
tcl.Padding = UDim.new(0, 4)
tcl.SortOrder = Enum.SortOrder.LayoutOrder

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

FAB = Instance.new("TextButton")
FAB.Name = "FAB"
FAB.Size = UDim2.fromOffset(42, 42)
FAB.Position = UDim2.new(0, 10, 0, 62)
FAB.BackgroundColor3 = C.Panel
FAB.Text = "⚡"
FAB.TextColor3 = C.Cyan
FAB.TextSize = 20
FAB.Font = Enum.Font.GothamBold
FAB.AutoButtonColor = false
FAB.ZIndex = 100
FAB.Parent = GUI
corner(FAB, 21)
local fabStroke = stroke(FAB, C.Cyan, 1.6, 0.15)
makeDraggable(FAB, FAB)

task.spawn(function()
    while not unloaded do
        task.wait(0.8)
        if fabStroke and fabStroke.Parent then
            TweenService:Create(fabStroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {Transparency = 0.65}):Play()
            task.wait(0.7)
            TweenService:Create(fabStroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {Transparency = 0.1}):Play()
        end
    end
end)

Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(440, 270)
Window.Position = UDim2.new(0.5, -220, 0.5, -135)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.Visible = false
Window.ZIndex = 10
Window.Parent = GUI
corner(Window, 10)
stroke(Window, C.Border, 1.2, 0.1)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 32)
Top.BackgroundColor3 = C.Panel
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
corner(Top, 10)
makeDraggable(Window, Top)

local TitleDot = Instance.new("Frame", Top)
TitleDot.Size = UDim2.fromOffset(8, 8)
TitleDot.Position = UDim2.new(0, 10, 0.5, -4)
TitleDot.BackgroundColor3 = C.Cyan
TitleDot.BorderSizePixel = 0
corner(TitleDot, 4)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 140, 1, 0)
Title.Position = UDim2.fromOffset(24, 0)
Title.BackgroundTransparency = 1
Title.Text = "MEGA KAMEREON • v2.1"
Title.TextColor3 = C.Text
Title.Font = Enum.Font.GothamBold
Title.TextSize = 10
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Active = false

RoleBadge = Instance.new("TextLabel", Top)
RoleBadge.Size = UDim2.fromOffset(90, 18)
RoleBadge.Position = UDim2.new(0, 160, 0.5, -9)
RoleBadge.BackgroundColor3 = C.Card
RoleBadge.TextColor3 = C.Cyan
RoleBadge.Text = "VAI TRÒ: ?"
RoleBadge.Font = Enum.Font.GothamBold
RoleBadge.TextSize = 8
RoleBadge.Parent = Top
corner(RoleBadge, 5)

FPSLabel = Instance.new("TextLabel", Top)
FPSLabel.Size = UDim2.fromOffset(52, 18)
FPSLabel.Position = UDim2.new(1, -98, 0.5, -9)
FPSLabel.BackgroundTransparency = 1
FPSLabel.TextColor3 = C.SubText
FPSLabel.Text = "FPS: --"
FPSLabel.Font = Enum.Font.GothamBold
FPSLabel.TextSize = 8
FPSLabel.TextXAlignment = Enum.TextXAlignment.Right
FPSLabel.Parent = Top

local Power = Instance.new("TextButton")
Power.Size = UDim2.fromOffset(22, 22)
Power.Position = UDim2.new(1, -26, 0.5, -11)
Power.BackgroundColor3 = C.Card
Power.Text = "×"
Power.TextColor3 = C.Red
Power.TextSize = 14
Power.Font = Enum.Font.GothamBold
Power.ZIndex = 13
Power.Parent = Top
corner(Power, 5)

local Sidebar = Instance.new("ScrollingFrame")
Sidebar.Position = UDim2.fromOffset(0, 32)
Sidebar.Size = UDim2.fromOffset(76, 212)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 0
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
Sidebar.Parent = Window
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 4); sl.SortOrder = Enum.SortOrder.LayoutOrder
local sp = Instance.new("UIPadding", Sidebar); sp.PaddingTop = UDim.new(0, 6); sp.PaddingLeft = UDim.new(0, 4); sp.PaddingRight = UDim.new(0, 4)

local ActiveIndicator = Instance.new("Frame")
ActiveIndicator.Size = UDim2.new(0, 3, 0, 24)
ActiveIndicator.Position = UDim2.new(0, 1, 0, 38)
ActiveIndicator.BackgroundColor3 = C.Cyan
ActiveIndicator.BorderSizePixel = 0
ActiveIndicator.ZIndex = 20
ActiveIndicator.Parent = Window
corner(ActiveIndicator, 2)

local Right = Instance.new("Frame")
Right.Position = UDim2.fromOffset(76, 32)
Right.Size = UDim2.new(1, -76, 1, -58)
Right.BackgroundColor3 = C.Panel
Right.BorderSizePixel = 0
Right.ZIndex = 11
Right.Parent = Window

Body = Instance.new("ScrollingFrame")
Body.Size = UDim2.fromScale(1, 1)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 2
Body.ScrollBarImageColor3 = C.Cyan
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12
Body.Parent = Right

local bp = Instance.new("UIPadding", Body)
bp.PaddingLeft = UDim.new(0, 6); bp.PaddingRight = UDim.new(0, 6)
bp.PaddingTop = UDim.new(0, 6); bp.PaddingBottom = UDim.new(0, 8)
local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 5); bl.SortOrder = Enum.SortOrder.LayoutOrder

local Bottom = Instance.new("Frame")
Bottom.Position = UDim2.new(0, 76, 1, -26)
Bottom.Size = UDim2.new(1, -76, 0, 26)
Bottom.BackgroundColor3 = C.Sidebar
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
Bottom.Parent = Window
local btl = Instance.new("UIListLayout", Bottom)
btl.FillDirection = Enum.FillDirection.Horizontal
btl.HorizontalAlignment = Enum.HorizontalAlignment.Center
btl.VerticalAlignment = Enum.VerticalAlignment.Center
btl.Padding = UDim.new(0, 4)

--==================================================
-- UI BUILDERS
--==================================================
local function syncToggles()
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end

local function groupTitle(text)
    local t = Instance.new("TextLabel", Body)
    t.Size = UDim2.new(1, 0, 0, 15)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.Cyan
    t.Font = Enum.Font.GothamBold
    t.TextSize = 8
    t.TextXAlignment = Enum.TextXAlignment.Left
end

local function grid()
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    local g = Instance.new("UIGridLayout", f)
    g.CellSize = UDim2.new(0.5, -3, 0, 30)
    g.CellPadding = UDim2.fromOffset(4, 4)
    g.SortOrder = Enum.SortOrder.LayoutOrder
    return f
end

local function toggle(parent, label, key, cb)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.fromScale(1, 1)
    card.BackgroundColor3 = C.Card
    card.BorderSizePixel = 0
    card.ZIndex = 13
    corner(card, 6)
    local st = stroke(card, C.Border, 1, 0.4)

    local txt = Instance.new("TextLabel", card)
    txt.Position = UDim2.new(0, 7, 0, 0)
    txt.Size = UDim2.new(1, -42, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = C.Text
    txt.Font = Enum.Font.Gotham
    txt.TextSize = 8
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.TextWrapped = true

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(32, 16)
    track.Position = UDim2.new(1, -38, 0.5, -8)
    track.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
    track.BorderSizePixel = 0
    corner(track, 8)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = UDim2.new(0, 2, 0.5, -6)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    corner(knob, 6)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1)
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local on = S[key] or false
    local function render(anim)
        local goalTrack = on and C.Cyan or Color3.fromRGB(45, 52, 75)
        local goalKnob = on and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
        local goalStroke = on and C.Cyan or C.Border
        local goalStrokeTrans = on and 0.1 or 0.45
        if anim then
            TweenService:Create(track, TweenInfo.new(0.18), {BackgroundColor3 = goalTrack}):Play()
            TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Position = goalKnob}):Play()
            TweenService:Create(st, TweenInfo.new(0.18), {Color = goalStroke, Transparency = goalStrokeTrans}):Play()
        else
            track.BackgroundColor3 = goalTrack
            knob.Position = goalKnob
            st.Color = goalStroke
            st.Transparency = goalStrokeTrans
        end
    end
    render(false)
    toggleCallbacks[key] = function()
        on = S[key]; render(true)
    end

    hit.MouseButton1Click:Connect(function()
        S[key] = not S[key]
        on = S[key]
        render(true)
        if cb then pcall(cb, S[key]) end
    end)
    hit.MouseEnter:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.12), {BackgroundColor3 = C.CardHover}):Play()
    end)
    hit.MouseLeave:Connect(function()
        TweenService:Create(card, TweenInfo.new(0.12), {BackgroundColor3 = C.Card}):Play()
    end)
end

local function action(parent, label, cb, color)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.fromScale(1, 1)
    b.BackgroundColor3 = C.Card
    b.Text = label
    b.TextColor3 = color or C.Cyan
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 6)
    stroke(b, color or C.Border, 1, 0.4)

    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = C.CardHover}):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = C.Card}):Play()
    end)
    b.MouseButton1Click:Connect(function()
        if cb then pcall(cb) end
    end)
end

local function choices(title, values, key)
    groupTitle(title)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 24)
    f.BackgroundTransparency = 1
    local l = Instance.new("UIListLayout", f)
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 4)

    local btns = {}
    local function refresh()
        for _, v in ipairs(btns) do
            local act = v.Value == S[key]
            v.Button.BackgroundColor3 = act and C.Cyan or C.Card
            v.Button.TextColor3 = act and C.Bg or C.Text
        end
    end

    for _, val in ipairs(values) do
        local b = Instance.new("TextButton", f)
        b.Size = UDim2.fromOffset(42, 20)
        b.BackgroundColor3 = C.Card
        b.Text = tostring(val)
        b.TextColor3 = C.Text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 8
        b.AutoButtonColor = false
        b.ZIndex = 13
        corner(b, 4); stroke(b, C.Border, 1, 0.5)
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

--==================================================
-- TABS
--==================================================
local tabs = {"ESP", "HIDER", "SEEKER", "DEBUG", "BẢO VỆ"}
local sideButtons = {}
local currentTab = "ESP"

local function renderTab(tab)
    currentTab = tab
    clearBody()
    local activeIdx = 0
    for i, name in ipairs(tabs) do
        if name == tab then activeIdx = i - 1 end
        local b = sideButtons[name]
        if b then
            local act = (name == tab)
            b.BackgroundColor3 = act and C.Card or C.Sidebar
            b.TextColor3 = act and C.Cyan or C.SubText
        end
    end
    TweenService:Create(ActiveIndicator, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
        Position = UDim2.new(0, 1, 0, 38 + activeIdx * 28)
    }):Play()

    if tab == "ESP" then
        groupTitle("HIỂN THỊ NGƯỜI CHƠI")
        local g = grid()
        toggle(g, "ESP Seeker", "ESP_Seeker")
        toggle(g, "ESP Hider", "ESP_Hider")
        toggle(g, "ESP Spectator", "ESP_Spectator")
        toggle(g, "Khoảng cách", "ESPDistance")
        toggle(g, "Tracer Line", "Tracer")
        toggle(g, "Cảnh báo Seeker", "DangerAlert")
        choices("TẦM ESP", {250, 400, 500, 800}, "ESPMaxDist")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP_Seeker = false; S.ESP_Hider = false; S.ESP_Spectator = false
            S.Tracer = false; S.DangerAlert = false
            clearESP(); clearTracers(); syncToggles()
            toast("ESP", "Đã tắt toàn bộ ESP", C.Red)
        end, C.Red)
        action(g2, "Quét lại vai trò & ESP", function()
            refreshRoleCache(true)
            clearESP(); updateESP()
            toast("ESP", "Đã quét lại vai trò & ESP", C.Cyan)
        end, C.Cyan)

    elseif tab == "HIDER" then
        groupTitle("NGỤY TRANG & ẨN MÌNH")
        local g = grid()
        toggle(g, "Auto Paint", "AutoPaint", function(v)
            toast("Hider", v and "Bật tự động sơn màu" or "Tắt tự động sơn", v and C.Green or C.SubText)
        end)
        toggle(g, "Tàng hình", "Stealth", function(v)
            applyCharMods()
            toast("Hider", v and "Đã tàng hình" or "Đã hiện hình", v and C.Cyan or C.SubText)
        end)
        toggle(g, "Đóng băng", "Freeze", function(v)
            if not v then
                local c = char()
                if c then
                    for _, p in ipairs(c:GetDescendants()) do
                        if p:IsA("BasePart") then p.Anchored = false end
                    end
                end
            end
            toast("Hider", v and "Đã khóa vị trí" or "Đã bỏ khóa", v and C.Gold or C.SubText)
        end)

        groupTitle("DI CHUYỂN")
        choices("TỐC ĐỘ", {16, 28, 45, 70, 110}, "WalkSpeed")
        local g1 = grid()
        toggle(g1, "Bật WalkSpeed", "WalkEnabled")
        toggle(g1, "Speed Burst", "BurstActive", function(v)
            if v then
                burstEnd = os.clock() + 3
                local h = hum()
                if h then h.WalkSpeed = 85 end
                toast("Burst", "Tăng tốc 3 giây!", C.Gold)
            end
        end)

        choices("LỰC NHẢY", {50, 80, 120, 180}, "JumpPower")
        local g2 = grid()
        toggle(g2, "Bật JumpPower", "JumpEnabled")
        toggle(g2, "Nhảy vô hạn", "InfiniteJump")
        toggle(g2, "Noclip", "Noclip", function() refreshCharCache() end)

        choices("TỐC ĐỘ BAY", {30, 60, 100, 160}, "FlySpeed")
        local gFly = grid()
        toggle(gFly, "Bật Fly", "Fly", function(v)
            if not v then clearFly() end
            toast("Fly", v and "Đã bật bay" or "Đã tắt bay", v and C.Cyan or C.SubText)
        end)

    elseif tab == "SEEKER" then
        groupTitle("AIM LOCK & BẮN")
        local g = grid()
        toggle(g, "Khóa mục tiêu", "AimLock", function(v)
            toast("Aim", v and "Đã bật Aim Lock" or "Đã tắt Aim Lock", v and C.Purple or C.SubText)
        end)
        toggle(g, "Auto Shoot", "AutoShoot", function(v)
            toast("Shoot", v and "Đã bật tự động bắn" or "Đã tắt tự động bắn", v and C.Gold or C.SubText)
        end)
        choices("TẦM FOV", {60, 120, 180, 260}, "AimFOV")
        choices("ĐỘ MƯỢT", {0.05, 0.15, 0.3, 0.6}, "AimSmoothness")

        groupTitle("HITBOX EXPANDER")
        local g2 = grid()
        toggle(g2, "Mở rộng Hitbox", "HitboxExpander")
        choices("KÍCH THƯỚC", {10, 15, 22, 30}, "HitboxSize")

        groupTitle("TELEPORT")
        local g3 = grid()
        action(g3, "Tới Hider gần nhất", function()
            local p = findNearestPlayer()
            if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                teleportTo(p.Character.HumanoidRootPart.Position)
                toast("Teleport", "Đã tới " .. p.DisplayName, C.Cyan)
            else
                toast("Teleport", "Không tìm thấy mục tiêu", C.Red)
            end
        end, C.Gold)
        action(g3, "Tới người gần nhất", function()
            local p = findNearestPlayer()
            if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                teleportTo(p.Character.HumanoidRootPart.Position)
                toast("Teleport", "Đã tới " .. p.DisplayName, C.Cyan)
            end
        end, C.Cyan)

    elseif tab == "DEBUG" then
        groupTitle("DANH SÁCH NGƯỜI CHƠI & VAI TRÒ")
        local scroll = Instance.new("ScrollingFrame", Body)
        scroll.Size = UDim2.new(1, 0, 0, 130)
        scroll.BackgroundColor3 = C.Card
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 2
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        scroll.CanvasSize = UDim2.new()
        corner(scroll, 6)
        stroke(scroll, C.Border, 1, 0.4)
        local list = Instance.new("UIListLayout", scroll)
        list.Padding = UDim.new(0, 2)
        local pad = Instance.new("UIPadding", scroll)
        pad.PaddingLeft = UDim.new(0, 4); pad.PaddingTop = UDim.new(0, 2)

        local function refreshPlayerList(sc)
            if not sc or not sc.Parent then return end
            for _, ch in ipairs(sc:GetChildren()) do
                if ch:IsA("TextLabel") then ch:Destroy() end
            end
            for _, pl in ipairs(Players:GetPlayers()) do
                local role = getRole(pl)
                local tools = {}
                local c = pl.Character
                if c then
                    for _, obj in ipairs(c:GetChildren()) do
                        if obj:IsA("Tool") then table.insert(tools, obj.Name) end
                    end
                end
                local bp2 = pl:FindFirstChildOfClass("Backpack")
                if bp2 then
                    for _, obj in ipairs(bp2:GetChildren()) do
                        if obj:IsA("Tool") then table.insert(tools, obj.Name) end
                    end
                end
                local lbl = Instance.new("TextLabel", sc)
                lbl.Size = UDim2.new(1, -4, 0, 16)
                lbl.BackgroundTransparency = 1
                lbl.Text = string.format("%s | %s | Tools: %s", pl.Name, role, #tools > 0 and table.concat(tools, ",") or "-")
                lbl.TextColor3 = role == "Seeker" and C.Orange or (role == "Hider" and C.Green or C.SubText)
                lbl.Font = Enum.Font.Gotham
                lbl.TextSize = 8
                lbl.TextXAlignment = Enum.TextXAlignment.Left
            end
        end
        refreshPlayerList(scroll)

        groupTitle("THAO TÁC DEBUG")
        local gDebug = grid()
        action(gDebug, "Quét lại vai trò", function()
            refreshRoleCache(true)
            refreshPlayerList(scroll)
            toast("Debug", "Đã quét lại vai trò", C.Cyan)
        end, C.Cyan)
        action(gDebug, "Test ESP tất cả", function()
            S.ESP_Seeker = true; S.ESP_Hider = true; S.ESP_Spectator = true
            clearESP(); updateESP(); syncToggles()
            toast("Test", "ESP bật cho tất cả mọi người", C.Cyan)
        end, C.Cyan)

        debugRefreshId = debugRefreshId + 1
        local myId = debugRefreshId
        task.spawn(function()
            while not unloaded and debugRefreshId == myId and currentTab == "DEBUG" do
                task.wait(1.5)
                if debugRefreshId ~= myId or currentTab ~= "DEBUG" then break end
                refreshPlayerList(scroll)
            end
        end)

    elseif tab == "BẢO VỆ" then
        groupTitle("ANTI-BAN")
        local gA = grid()
        toggle(gA, "Anti-Kick", "AntiKick")
        toggle(gA, "Anti-Remote", "AntiRemoteBan")
        toggle(gA, "Anti-Disconnect", "AntiDisconnect")
        toggle(gA, "Safe Teleport", "SafeTeleport")
        toggle(gA, "Anti-AFK", "AntiAFK")
        toggle(gA, "Anti-Void", "AntiVoid")

        groupTitle("ÁNH SÁNG & HIỆU NĂNG")
        local g = grid()
        toggle(g, "Fullbright", "Fullbright", function(v)
            setFullbright(v)
            toast("Ánh sáng", v and "Bật Fullbright" or "Đã tắt", v and C.Gold or C.SubText)
        end)
        toggle(g, "FPS Booster", "LowGFX", function(v)
            toggleLowGFX(v)
            toast("Hiệu năng", v and "Bật FPS Booster" or "Đã tắt", v and C.Green or C.SubText)
        end)

        groupTitle("CẤU HÌNH & HỆ THỐNG")
        local g2 = grid()
        action(g2, "Lưu Config", saveConfig, C.Green)
        action(g2, "Tải Config", function()
            if loadConfig() then
                syncToggles()
                if S.Fullbright then setFullbright(true) end
                if S.LowGFX then toggleLowGFX(true) end
                toast("Config", "Đã nạp cấu hình", C.Cyan)
            else
                toast("Config", "Không có file cấu hình", C.Red)
            end
        end, C.Cyan)
        action(g2, "Gỡ Hub sạch", function()
            if type(_G.MK_Unload) == "function" then _G.MK_Unload() end
        end, C.Red)
    end
end

for i, name in ipairs(tabs) do
    local b = Instance.new("TextButton", Sidebar)
    b.Size = UDim2.new(1, 0, 0, 24)
    b.BackgroundColor3 = C.Sidebar
    b.Text = name
    b.TextColor3 = C.SubText
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.LayoutOrder = i
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 5)
    sideButtons[name] = b
    b.MouseButton1Click:Connect(function() renderTab(name) end)
end

local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(46, 18)
    b.BackgroundColor3 = C.Card
    b.Text = text
    b.TextColor3 = C.Cyan
    b.TextSize = 7
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 9); stroke(b, C.Border, 1, 0.5)
    b.MouseButton1Click:Connect(cb)
end

quickButton("TELE", function()
    local p = findNearestPlayer()
    if p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
        teleportTo(p.Character.HumanoidRootPart.Position)
    end
end)
quickButton("ESP", function()
    S.ESP_Seeker = false; S.ESP_Hider = false; S.ESP_Spectator = false
    S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); syncToggles()
end)
quickButton("FIX", function()
    S.Noclip = false; S.Freeze = false
    local c = char()
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
        end
    end
    local h = hum()
    if h then h.WalkSpeed = 16; h.PlatformStand = false end
    syncToggles()
    toast("Fix", "Đã khôi phục nhân vật", C.Green)
end)
quickButton("SÁNG", function()
    setFullbright(not S.Fullbright)
    syncToggles()
end)

HUD = Instance.new("Frame", GUI)
HUD.Size = UDim2.fromOffset(130, 34)
HUD.Position = UDim2.new(0, 10, 1, -44)
HUD.BackgroundColor3 = C.Panel
HUD.BackgroundTransparency = 0.1
HUD.ZIndex = 30
corner(HUD, 8)
stroke(HUD, C.Border, 1, 0.3)

HUDText = Instance.new("TextLabel", HUD)
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.Text
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 8
HUDText.TextWrapped = true

local uiOpen = false
local function setWindowOpen(open)
    uiOpen = open
    if open then
        Window.Visible = true
        Window.Size = UDim2.fromOffset(0, 0)
        Window.Position = UDim2.new(0.5, -220, 0.5, -135)
        TweenService:Create(Window, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(440, 270)
        }):Play()
        FAB.Text = "−"
        FAB.TextColor3 = C.Purple
    else
        TweenService:Create(Window, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
            Size = UDim2.fromOffset(0, 0)
        }):Play()
        task.delay(0.17, function()
            if not uiOpen then Window.Visible = false end
        end)
        FAB.Text = "⚡"
        FAB.TextColor3 = C.Cyan
    end
end

FAB.MouseButton1Click:Connect(function()
    if panicMode then return end
    setWindowOpen(not uiOpen)
end)

Power.MouseButton1Click:Connect(function()
    setWindowOpen(false)
    toast("Hệ thống", "Đã ẩn menu — bấm nút ⚡ để mở lại", C.Cyan)
end)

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
                    if not isUs and typeof(self) == "Instance" and isBanRemoteName(self.Name) then
                        S.BlockedCount += 1
                        return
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
    S.ESP_Seeker = false; S.ESP_Hider = false; S.ESP_Spectator = false
    S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); clearFly()
    for head, sz in pairs(origHeadSizes) do
        if head and head.Parent then pcall(function() head.Size = sz end) end
    end
    table.clear(origHeadSizes)
    if S.Fullbright then setFullbright(false) end
    if S.LowGFX then toggleLowGFX(false) end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    if AlertUI then pcall(function() AlertUI:Destroy() end) end
    _G.MK_Unload = nil
    print("[Mega Kamereon v2.1] Đã gỡ Hub sạch.")
end
_G.MK_Unload = unloadHub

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
    roleCache[p] = nil
end))

track(RunService.RenderStepped:Connect(function()
    if unloaded then return end
    updateTracers()
    updateFly()
    updateAimLock()
    updateHitboxExpander()
end))

local lastLogic, lastHud = 0, 0
local fpsFrames, fpsTime = 0, os.clock()
local fpsVal = 0

track(RunService.RenderStepped:Connect(function()
    fpsFrames += 1
    if os.clock() - fpsTime >= 1 then
        fpsVal = fpsFrames
        fpsFrames = 0
        fpsTime = os.clock()
    end
end))

track(RunService.Heartbeat:Connect(function()
    if unloaded then return end
    local now = os.clock()

    if S.BurstActive and now >= burstEnd then
        S.BurstActive = false
        local h = hum()
        if h then h.WalkSpeed = S.WalkEnabled and S.WalkSpeed or 16 end
        syncToggles()
        toast("Burst", "Hết thời gian tăng tốc", C.SubText)
    end

    if now - lastLogic >= 0.22 then
        lastLogic = now
        applyCharMods()
        updateESP()
        updateDangerAlert()
        updateAutoPaint()
        updateFreeze()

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
            toast("Anti-Void", "Đã cứu khỏi rơi vực", C.Green)
        end
    end

    if now - lastHud >= 1 then
        lastHud = now
        local h = hum()
        local root = hrp()
        local role = getRole(LP)
        local roleVN = role == "Seeker" and "THỢ SĂN" or (role == "Hider" and "TẮC KÈ" or (role == "Spectator" and "KHÁN GIẢ" or "?"))
        if RoleBadge then
            RoleBadge.Text = "VAI TRÒ: " .. roleVN
            RoleBadge.TextColor3 = (role == "Seeker") and C.Orange or (role == "Hider" and C.Green or C.Cyan)
        end
        if FPSLabel then
            FPSLabel.Text = "FPS: " .. fpsVal
        end
        if HUDText then
            local hud = string.format(
                "HP:%d | Spd:%d | Y:%d",
                h and math.floor(h.Health) or 0,
                h and math.floor(h.WalkSpeed) or 0,
                root and math.floor(root.Position.Y) or 0
            )
            if S.BlockedCount > 0 then hud = hud .. " | Chặn:" .. S.BlockedCount end
            HUDText.Text = hud
        end
    end
end))

-- Khởi tạo
local okInit, errInit = pcall(function()
    refreshCharCache()
    scanGlobalRoles(true)
    task.wait(0.4)
    refreshRoleCache(true)
    renderTab("ESP")
    setWindowOpen(true)
end)

if okInit then
    print("[Mega Kamereon Hub v2.1 FIXED] Đã tải thành công! Bấm ⚡ để mở/đóng.")
    task.delay(0.4, function()
        if not unloaded then
            toast("Mega Kamereon v2.1", "Đã sửa ESP & Role. Mở tab DEBUG để kiểm tra vai trò.", C.Cyan)
        end
    end)
else
    warn("[Mega Kamereon v2.1] Lỗi khởi tạo: " .. tostring(errInit))
end

task.delay(1.2, function()
    if not unloaded then setupAntiBanSafe() end
end)
