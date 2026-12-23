--[[
    MOUSE HIDE & SEEK HUB v1.3 CLEAN + ANTI-BAN
    Tương thích: Delta Executor (Mobile + PC) | Tiếng Việt
    Tối ưu: Safe unload | Role cache | Rescue All | Anti-Kick/Remote/Disconnect/Detection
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

local GUI_NAME = "MouseHideSeekGui"
local ALERT_NAME = "MHS_Alert"
local CONFIG_FILE = "mhs_hub_v13_config.json"

-- Gỡ bản cũ nếu chạy lại
local env = (getgenv and getgenv()) or _G
if type(env.MHS_Unload) == "function" then
    pcall(env.MHS_Unload)
end
local oldGui = PG:FindFirstChild(GUI_NAME)
if oldGui then oldGui:Destroy() end
local oldAlert = PG:FindFirstChild(ALERT_NAME)
if oldAlert then oldAlert:Destroy() end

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
    Orange    = Color3.fromRGB(255,130,0)
}

local S = {
    -- ESP
    ESP = false, ESPDistance = true, ESPRole = true,
    ESPCatOnly = false, Tracer = false, ESPMaxDist = 500,
    CatAlert = true, AlertDist = 18,

    -- Character
    WalkEnabled = false, WalkSpeed = 32,
    JumpEnabled = false, JumpPower = 85,
    InfiniteJump = false, Noclip = false,
    StealthInvisible = false, BurstActive = false,
    Fly = false, FlySpeed = 45,
    AutoEscape = false, EscapeDist = 12,

    -- Hunter
    HitboxExpander = false, HitboxSize = 15, AutoTag = false,

    -- Rescue
    AutoRescue = false,

    -- Utility & Anti-Ban
    AntiAFK = true, AntiVoid = true, VoidY = -60,
    AntiKick = true, AntiRemoteBan = true, AntiDisconnect = true, AntiDetection = true,
    SafeTeleport = true,
    BlockedCount = 0,
    Fullbright = false, LowGFX = false,

    Logs = {},
    OrigLight = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime
    }
}

local SAVE_KEYS = {
    "ESP","ESPDistance","ESPRole","ESPCatOnly","Tracer","ESPMaxDist",
    "CatAlert","AlertDist","WalkEnabled","WalkSpeed","JumpEnabled","JumpPower",
    "InfiniteJump","Noclip","StealthInvisible","Fly","FlySpeed",
    "AutoEscape","EscapeDist","HitboxExpander","HitboxSize","AutoTag",
    "AutoRescue","AntiAFK","AntiVoid","VoidY",
    "AntiKick","AntiRemoteBan","AntiDisconnect","AntiDetection","SafeTeleport",
    "Fullbright","LowGFX"
}

local connections = {}
local function track(conn) table.insert(connections, conn); return conn end

local espCache = {}
local tracerLines = {}
local roleCache = {}
local charParts = {}
local charDecals = {}
local stealthHiddenGuis = {}
local lastSafeCFrame = nil
local hitboxPart = nil
local flyBV, flyBG = nil, nil
local burstEnd = 0
local lastAutoTag = 0
local lastEscapeCheck = 0
local lastSafeCheck = 0
local lastRoleScan = 0
local lastAutoRescue = 0
local rescuingAll = false
local lowGfxOriginals = {}
local lowGfxRunning = false
local fullbrightOriginal = nil
local panicMode = false
local unloaded = false
local antiBanHooked = false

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
-- ANTI-BAN MODULE (1 HOOK DUY NHẤT, TỐI ƯU)
--==================================================
local BAN_REMOTE_KW = {"ban","kick","anticheat","report","detect","exploit","blacklist"}

local function isBanRemoteName(name)
    if type(name) ~= "string" then return false end
    local low = name:lower()
    for _, kw in ipairs(BAN_REMOTE_KW) do
        if low:find(kw, 1, true) then return true end
    end
    return false
end

local function setupAntiBan()
    if antiBanHooked then return end
    antiBanHooked = true

    -- 1. Hook __namecall: chặn Kick & Remote nguy hiểm
    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
        pcall(function()
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                if unloaded then
                    return oldNamecall(self, ...)
                end
                local method = getnamecallmethod()
                local callerIsUs = (type(checkcaller) == "function" and checkcaller())

                if method == "Kick" and S.AntiKick then
                    S.BlockedCount += 1
                    if S.BlockedCount % 5 == 1 then
                        log("Anti-Ban: Đã chặn Kick (tổng " .. S.BlockedCount .. ")")
                    end
                    return
                end

                if (method == "FireServer" or method == "InvokeServer") and not callerIsUs and S.AntiRemoteBan then
                    local rname = nil
                    if typeof(self) == "Instance" then
                        rname = self.Name
                    end
                    if rname and isBanRemoteName(rname) then
                        S.BlockedCount += 1
                        if S.BlockedCount % 5 == 1 then
                            log("Anti-Ban: Chặn Remote " .. rname)
                        end
                        return
                    end
                end

                return oldNamecall(self, ...)
            end))
        end)
    end

    -- 2. Anti-Disconnect
    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldDisconnect = net.Disconnect
        if type(oldDisconnect) == "function" then
            net.Disconnect = function(self, ...)
                if not unloaded and S.AntiDisconnect then
                    S.BlockedCount += 1
                    log("Anti-Ban: Đã chặn Disconnect")
                    return
                end
                return oldDisconnect(self, ...)
            end
        end
    end)

    -- 3. Ẩn nhận diện Executor
    if S.AntiDetection then
        pcall(function()
            if type(identifyexecutor) == "function" then
                identifyexecutor = function() return "Roblox" end
            end
            if type(getgenv) == "function" then
                local oldGenv = getgenv
                getgenv = function()
                    local e = oldGenv()
                    if type(e) == "table" then
                        pcall(function()
                            e.DELTA = nil
                            e.Delta = nil
                            e.is_sirius = nil
                            e.identifyexecutor = nil
                        end)
                    end
                    return e
                end
            end
        end)
    end

    log("Anti-Ban đã kích hoạt")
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
-- ROLE DETECTION (CHÍNH XÁC, KHÔNG NHẦM)
--==================================================
local CAT_KW   = {"cat","mèo","meo","hunter","chaser","killer"}
local MOUSE_KW = {"mouse","chuột","chuot","hider"}
local EXACT_SHORT = {cat=true, rat=true, meo=true, mèo=true}

local function matchKW(text, kws)
    if type(text) ~= "string" then return false end
    local low = text:lower():gsub("^%s+",""):gsub("%s+$","")
    for _, kw in ipairs(kws) do
        if low == kw then return true end
        if not EXACT_SHORT[kw] and #kw >= 4 and low:find(kw, 1, true) then
            return true
        end
    end
    return false
end

local function inspectRole(inst, kws)
    if not inst then return false end
    local okA, attrs = pcall(function() return inst:GetAttributes() end)
    if okA and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            if type(k) == "string" and matchKW(k, kws) then
                if v == true or (type(v) == "string" and matchKW(v, kws)) then return true end
            end
            if type(v) == "string" and matchKW(v, kws) then
                local kl = tostring(k):lower()
                if kl:find("role") or kl:find("team") or kl:find("class") or kl:find("type") then
                    return true
                end
            end
        end
    end
    local okT, hasTag = pcall(function()
        for _, tag in ipairs(CollectionService:GetTags(inst)) do
            if matchKW(tag, kws) then return true end
        end
        return false
    end)
    if okT and hasTag then return true end

    for _, v in ipairs(inst:GetChildren()) do
        if v:IsA("BoolValue") and matchKW(v.Name, kws) and v.Value == true then return true end
        if v:IsA("StringValue") and matchKW(v.Name, kws) and matchKW(v.Value, kws) then return true end
        if v:IsA("ObjectValue") and matchKW(v.Name, kws) and v.Value ~= nil then return true end
    end
    return false
end

local function getGlobalRoleTarget(kws)
    local found = nil
    pcall(function()
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            if found then break end
            if obj:IsA("ObjectValue") and matchKW(obj.Name, kws) and obj.Value then
                local val = obj.Value
                if val:IsA("Player") then found = val.Name
                elseif val:IsA("Model") then
                    local pl = Players:GetPlayerFromCharacter(val)
                    if pl then found = pl.Name end
                end
            elseif obj:IsA("StringValue") and matchKW(obj.Name, kws) and obj.Value ~= "" then
                found = obj.Value
            end
        end
    end)
    return found
end

local function computeRole(p, kws, globalName)
    if not p then return false end
    if inspectRole(p, kws) then return true end
    if p.Team and matchKW(p.Team.Name, kws) then return true end

    local c = p.Character
    if c then
        if inspectRole(c, kws) then return true end
        for _, cont in ipairs({c, p:FindFirstChildOfClass("Backpack")}) do
            if cont then
                for _, obj in ipairs(cont:GetChildren()) do
                    if obj:IsA("Tool") then
                        if matchKW(obj.Name, kws) or matchKW(obj.ToolTip, kws) or inspectRole(obj, kws) then
                            return true
                        end
                    elseif (obj:IsA("Accessory") or obj:IsA("Shirt") or obj:IsA("Pants")) and matchKW(obj.Name, kws) then
                        return true
                    end
                end
            end
        end
        local head = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
        if head then
            for _, d in ipairs(head:GetDescendants()) do
                if d:IsA("TextLabel") and d.Visible and d.Text ~= "" and matchKW(d.Text, kws) then
                    return true
                end
            end
        end
    end

    if globalName and (p.Name == globalName or p.DisplayName == globalName) then
        return true
    end
    return false
end

local function refreshRoleCache(force)
    local now = os.clock()
    if not force and now - lastRoleScan < 1.0 then return end
    lastRoleScan = now

    local catGlobal = getGlobalRoleTarget(CAT_KW)
    local mouseGlobal = getGlobalRoleTarget(MOUSE_KW)

    for _, p in ipairs(Players:GetPlayers()) do
        local okC, isC = pcall(computeRole, p, CAT_KW, catGlobal)
        local okM, isM = pcall(computeRole, p, MOUSE_KW, mouseGlobal)
        roleCache[p] = {
            cat = okC and isC or false,
            mouse = okM and isM or false
        }
    end
end

local function isCat(p)
    if not p or p == LP then return false end
    local r = roleCache[p]
    if r then return r.cat end
    refreshRoleCache(true)
    return roleCache[p] and roleCache[p].cat or false
end

local function isMouse(p)
    if not p or p == LP then return false end
    local r = roleCache[p]
    if r then return r.mouse end
    refreshRoleCache(true)
    return roleCache[p] and roleCache[p].mouse or false
end

local function isLocalCat()
    refreshRoleCache(false)
    local r = roleCache[LP]
    return r and r.cat or false
end

--==================================================
-- ESP & TRACER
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

local hasDrawing = (Drawing ~= nil and type(Drawing.new) == "function")

local function clearTracers()
    for k, obj in pairs(tracerLines) do
        if obj.line then pcall(function() obj.line:Remove() end) end
        tracerLines[k] = nil
    end
end

local function updateESP()
    for k, e in pairs(espCache) do
        if not e.Character or not e.Character.Parent then removeESP(k) end
    end

    if not S.ESP or panicMode or unloaded then
        if next(espCache) then clearESP() end
        return
    end

    local myRoot = hrp()
    if not myRoot then return end
    local myPos = myRoot.Position

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local c = p.Character
            local root = c and c:FindFirstChild("HumanoidRootPart")
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if root and h and h.Health > 0 then
                local dist = (root.Position - myPos).Magnitude
                local cat = isCat(p)
                local mouse = isMouse(p)
                local show = dist <= S.ESPMaxDist and (cat or (mouse and not S.ESPCatOnly))

                if show then
                    local color = cat and C.Orange or C.Green
                    local tag = cat and "[MÈO]" or "[CHUỘT]"
                    local text = S.ESPRole and (tag .. " " .. p.DisplayName) or p.DisplayName
                    if S.ESPDistance then
                        text = text .. " [" .. math.floor(dist) .. "m]"
                    end

                    local e = espCache[p]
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
                        bb.Size = UDim2.fromOffset(160, 24)
                        bb.StudsOffset = Vector3.new(0, 3.2, 0)
                        bb.AlwaysOnTop = true
                        bb.MaxDistance = S.ESPMaxDist
                        bb.Parent = c

                        local lbl = Instance.new("TextLabel")
                        lbl.Size = UDim2.fromScale(1,1)
                        lbl.BackgroundTransparency = 1
                        lbl.Font = Enum.Font.GothamBold
                        lbl.TextSize = 11
                        lbl.TextStrokeTransparency = 0.2
                        lbl.TextStrokeColor3 = Color3.new(0,0,0)
                        lbl.TextColor3 = color
                        lbl.Parent = bb

                        e = {Highlight = hl, Billboard = bb, Label = lbl, Character = c}
                        espCache[p] = e
                    else
                        e.Highlight.FillColor = color
                        e.Label.TextColor3 = color
                        e.Billboard.MaxDistance = S.ESPMaxDist
                    end
                    e.Label.Text = text
                else
                    removeESP(p)
                end
            else
                removeESP(p)
            end
        end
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
        if p ~= LP and p.Character then
            local root = p.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local dist = (root.Position - myRoot.Position).Magnitude
                local cat = isCat(p)
                local mouse = isMouse(p)
                if dist <= S.ESPMaxDist and (cat or (mouse and not S.ESPCatOnly)) then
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
                        entry.line.Color = cat and Color3.fromRGB(255,130,0) or Color3.fromRGB(80,255,140)
                        local pos, onScreen = cam:WorldToViewportPoint(root.Position)
                        if onScreen and pos.Z > 0 then
                            entry.line.Visible = true
                            entry.line.From = Vector2.new(vp.X * 0.5, vp.Y)
                            entry.line.To = Vector2.new(pos.X, pos.Y)
                        else
                            entry.line.Visible = false
                        end
                    end
                end
            end
        end
    end
    for p, entry in pairs(tracerLines) do
        if not active[p] then
            if entry.line then pcall(function() entry.line:Remove() end) end
            tracerLines[p] = nil
        end
    end
end

--==================================================
-- CẢNH BÁO MÈO
--==================================================
local AlertUI = Instance.new("ScreenGui")
AlertUI.Name = ALERT_NAME
AlertUI.ResetOnSpawn = false
AlertUI.IgnoreGuiInset = true
AlertUI.DisplayOrder = 9990
AlertUI.Parent = PG

local alertEdges = {}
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

local AlertLabel = Instance.new("TextLabel")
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

local function updateCatAlert()
    if not S.CatAlert or panicMode or unloaded or isLocalCat() then
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
        return
    end
    local myRoot = hrp()
    if not myRoot then return end
    local nearDist, nearName = math.huge, ""
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and isCat(p) and p.Character then
            local root = p.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local d = (root.Position - myRoot.Position).Magnitude
                if d < nearDist then nearDist = d; nearName = p.DisplayName end
            end
        end
    end
    if nearDist <= S.AlertDist then
        local pulse = 0.55 + 0.35 * math.abs(math.sin(os.clock() * 7))
        for _, f in pairs(alertEdges) do
            f.BackgroundTransparency = math.clamp(pulse, 0.25, 0.85)
        end
        AlertLabel.Visible = true
        AlertLabel.Text = string.format("[!] MÈO GẦN: %s (%dm)", nearName, math.floor(nearDist))
    else
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
    end
end

--==================================================
-- CHAR MODS: NOCLIP / STEALTH / FLY / HITBOX
--==================================================
local function refreshCharCache()
    table.clear(charParts)
    table.clear(charDecals)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and p.Name ~= "MHS_Hitbox" then
            charParts[p] = {col = p.CanCollide, trans = p.LocalTransparencyModifier, rawTrans = p.Transparency}
        elseif p:IsA("Decal") or p:IsA("Texture") then
            charDecals[p] = p.Transparency
        end
    end
end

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

local function updateHitbox()
    local c = char()
    local root = hrp()
    if not c or not root or unloaded then
        if hitboxPart then pcall(function() hitboxPart:Destroy() end); hitboxPart = nil end
        return
    end
    if S.HitboxExpander then
        local sz = Vector3.new(S.HitboxSize, S.HitboxSize, S.HitboxSize)
        if not hitboxPart or hitboxPart.Parent ~= c then
            if hitboxPart then pcall(function() hitboxPart:Destroy() end) end
            local p = Instance.new("Part")
            p.Name = "MHS_Hitbox"
            p.Size = sz
            p.Transparency = 1
            p.CanCollide = false
            p.CanTouch = true
            p.CanQuery = false
            p.Massless = true
            p.Anchored = false
            p.Parent = c
            hitboxPart = p
        end
        hitboxPart.Size = sz
        hitboxPart.CFrame = root.CFrame
    elseif hitboxPart then
        pcall(function() hitboxPart:Destroy() end)
        hitboxPart = nil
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

            if S.StealthInvisible then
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
            local target = S.StealthInvisible and 1 or orig
            if dec.Transparency ~= target then dec.Transparency = target end
        end
    end

    if S.StealthInvisible then
        for _, obj in ipairs(c:GetDescendants()) do
            if (obj:IsA("BillboardGui") or obj:IsA("SurfaceGui")) and obj.Enabled then
                obj.Enabled = false
                stealthHiddenGuis[obj] = true
            end
        end
    else
        for obj in pairs(stealthHiddenGuis) do
            if obj and obj.Parent then
                pcall(function() obj.Enabled = true end)
            end
        end
        table.clear(stealthHiddenGuis)
    end

    local h = hum()
    if h then
        if S.WalkEnabled and not S.Fly and not S.BurstActive and h.WalkSpeed ~= S.WalkSpeed then
            h.WalkSpeed = S.WalkSpeed
        end
        if S.JumpEnabled and not S.Fly then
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
-- AUTO ESCAPE & AUTO TAG
--==================================================
local function tryAutoEscape()
    local root = hrp()
    if not root or isLocalCat() or rescuingAll then return end
    local nearCat, minD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and isCat(p) and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < minD then minD = d; nearCat = p end
            end
        end
    end
    if nearCat and minD < S.EscapeDist then
        local cr = nearCat.Character:FindFirstChild("HumanoidRootPart")
        if cr then
            local dir = root.Position - cr.Position
            if dir.Magnitude < 0.1 then dir = Vector3.new(1,0,0) end
            local dest = lastSafeCFrame and lastSafeCFrame.Position or (root.Position + dir.Unit * 28 + Vector3.new(0, 6, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = CFrame.new(dest)
            log("Auto Escape khỏi " .. nearCat.DisplayName)
        end
    end
end

local function tryAutoTag()
    if not isLocalCat() then return end
    local root = hrp()
    if not root then return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and isMouse(p) and p.Character then
            local tRoot = p.Character:FindFirstChild("HumanoidRootPart")
            local tHum = p.Character:FindFirstChildOfClass("Humanoid")
            if tRoot and tHum and tHum.Health > 0 then
                local d = (tRoot.Position - root.Position).Magnitude
                if d < 55 then
                    root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 2)
                    pcall(function() tHum.Health = 0 end)
                    log("Auto Tag: " .. p.DisplayName)
                    break
                end
            end
        end
    end
end

--==================================================
-- CỨU TẤT CẢ NHANH (RESCUE ALL)
--==================================================
local RESCUE_REMOTE_KW = {"rescue","revive","untrap","uncage","unjail","cứu"}
local RESCUE_OBJ_KW = {"cage","trap","jail","prison","lồng","bẫy","chuồng","key","chia","chìa","button","switch","lever"}

local function matchList(str, list)
    if type(str) ~= "string" then return false end
    local low = str:lower()
    for _, kw in ipairs(list) do
        if low == kw or low:find(kw, 1, true) then return true end
    end
    return false
end

local function isPlayerTrapped(p)
    if not p or p == LP or isCat(p) then return false end
    local c = p.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if not h or not root or h.Health <= 0 then return false end
    if h.Sit or h.PlatformStand or h.WalkSpeed <= 2 then return true end
    if h.MaxHealth > 0 and h.Health < h.MaxHealth * 0.65 then return true end
    local okA, attrs = pcall(function() return c:GetAttributes() end)
    if okA and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            if v == true and (tostring(k):lower():find("trap") or tostring(k):lower():find("cage")
            or tostring(k):lower():find("jail") or tostring(k):lower():find("caught")) then
                return true
            end
        end
    end
    return false
end

local function triggerRescueRemotes(targets)
    local count = 0
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) and matchList(obj.Name, RESCUE_REMOTE_KW) then
            if obj:IsA("RemoteEvent") then
                pcall(function() obj:FireServer() end)
                for _, p in ipairs(targets) do
                    pcall(function() obj:FireServer(p) end)
                    pcall(function() obj:FireServer(p.Character) end)
                end
            else
                pcall(function() obj:InvokeServer() end)
                for _, p in ipairs(targets) do
                    pcall(function() obj:InvokeServer(p) end)
                end
            end
            count += 1
        end
    end
    return count
end

local function rescueAllFast()
    if rescuingAll or unloaded then return end
    local root = hrp()
    if not root then log("Không có nhân vật để cứu"); return end

    rescuingAll = true
    local startCF = lastSafeCFrame or root.CFrame
    refreshRoleCache(true)

    local targets = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and not isCat(p) and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            if isPlayerTrapped(p) then table.insert(targets, p) end
        end
    end
    if #targets == 0 then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and not isCat(p) and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                table.insert(targets, p)
            end
        end
    end

    local remoteFired = triggerRescueRemotes(targets)

    task.spawn(function()
        local ok, err = pcall(function()
            local interactives = {}
            local count = 0
            for _, obj in ipairs(Workspace:GetDescendants()) do
                count += 1
                if count % 500 == 0 then task.wait() end
                if unloaded then break end
                if obj:IsA("ProximityPrompt") and obj.Enabled then
                    table.insert(interactives, obj)
                elseif obj:IsA("ClickDetector") then
                    table.insert(interactives, obj)
                end
            end

            local promptCount = 0
            local function triggerAt(pos, radius)
                for _, it in ipairs(interactives) do
                    local parent = it.Parent
                    if parent then
                        local pPos = nil
                        if parent:IsA("BasePart") then pPos = parent.Position
                        elseif parent:IsA("Model") then pPos = parent:GetPivot().Position end
                        if pPos and (pPos - pos).Magnitude <= radius then
                            local okF = pcall(function()
                                if it:IsA("ProximityPrompt") then
                                    if type(fireproximityprompt) == "function" then
                                        fireproximityprompt(it)
                                    else
                                        it.HoldDuration = 0
                                        it.RequiresLineOfSight = false
                                        it:InputHoldBegin()
                                        task.wait(0.05)
                                        it:InputHoldEnd()
                                    end
                                elseif it:IsA("ClickDetector") then
                                    if type(fireclickdetector) == "function" then
                                        fireclickdetector(it)
                                    end
                                end
                            end)
                            if okF then promptCount += 1 end
                        end
                    end
                end
            end

            for _, p in ipairs(targets) do
                if unloaded then break end
                local tRoot = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                local curRoot = hrp()
                if tRoot and curRoot then
                    curRoot.AssemblyLinearVelocity = Vector3.zero
                    curRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3)
                    triggerAt(tRoot.Position, 26)
                    safeWait()
                end
            end

            local curRoot = hrp()
            if curRoot and startCF then
                curRoot.AssemblyLinearVelocity = Vector3.zero
                curRoot.CFrame = startCF + Vector3.new(0, 2, 0)
            end
            log(string.format("Cứu xong: %d mục tiêu | %d prompt | %d remote", #targets, promptCount, remoteFired))
        end)
        if not ok then
            log("Lỗi Cứu All: " .. tostring(err))
        end
        rescuingAll = false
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
local function findNearest(filterFn)
    local root = hrp(); if not root then return nil end
    local best, minD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character and (not filterFn or filterFn(p)) then
            local tRoot = p.Character:FindFirstChild("HumanoidRootPart")
            local tHum = p.Character:FindFirstChildOfClass("Humanoid")
            if tRoot and tHum and tHum.Health > 0 then
                local d = (tRoot.Position - root.Position).Magnitude
                if d < minD then minD = d; best = p end
            end
        end
    end
    return best
end

local function teleportTo(p)
    local root = hrp()
    local target = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if root and target then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = target.CFrame * CFrame.new(0, 2, 4)
        log("Đã tele đến " .. p.DisplayName)
    else
        log("Không tìm thấy mục tiêu")
    end
end

--==================================================
-- GUI LIGHT UI
--==================================================
local GUI = Instance.new("ScreenGui")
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

local Window = Instance.new("Frame", GUI)
Window.Size = UDim2.fromOffset(530, 290)
Window.Position = UDim2.new(0.5, -265, 0.5, -145)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
corner(Window, 10)
stroke(Window, C.Border, 1.5)

local ToggleBar = Instance.new("TextButton", GUI)
ToggleBar.Size = UDim2.fromOffset(146, 34)
ToggleBar.Position = UDim2.new(0, 10, 0, 62)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ MOUSE HIDE & SEEK"
ToggleBar.TextColor3 = C.TextDark
ToggleBar.Font = Enum.Font.GothamBold
ToggleBar.TextSize = 11
ToggleBar.AutoButtonColor = false
ToggleBar.Active = true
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
    ToggleBar.Text = uiOpen and "☰ MOUSE HIDE & SEEK" or "☰ MỞ MENU"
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
Title.Text = "MOUSE HIDE & SEEK • v1.3"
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

local Body = Instance.new("ScrollingFrame", Right)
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
        groupTitle("HIỂN THỊ NGƯỜI CHƠI")
        local g = grid()
        toggle(g, "ESP Highlight", "ESP")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Hiện Vai trò", "ESPRole")
        toggle(g, "Chỉ hiện Mèo", "ESPCatOnly")
        toggle(g, "Tracer Line", "Tracer")
        toggle(g, "Cảnh báo Mèo gần", "CatAlert")
        choices("TẦM ESP (STUD)", {250, 400, 500, 800}, "ESPMaxDist")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP = false; S.Tracer = false; S.CatAlert = false
            clearESP(); clearTracers(); syncToggles()
            log("Đã tắt ESP & Cảnh báo")
        end, C.Red)
        action(g2, "Quét lại Vai trò & ESP", function()
            refreshRoleCache(true); clearESP(); updateESP()
            log("Đã quét lại Vai trò & ESP")
        end, C.Teal)

    elseif tab == "SINH TỒN" then
        groupTitle("CỨU TẤT CẢ NHANH")
        local gRes = grid()
        action(gRes, "🚑 CỨU TẤT CẢ NGAY", function()
            rescueAllFast()
        end, C.Green)
        toggle(gRes, "Auto Rescue (Tự cứu)", "AutoRescue")

        groupTitle("TỐC ĐỘ & NHẢY")
        choices("TỐC ĐỘ CHẠY", {16, 28, 40, 70, 110}, "WalkSpeed")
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

        choices("TỐC ĐỘ BAY", {25, 45, 75, 110}, "FlySpeed")
        local g3 = grid()
        toggle(g3, "Fly (Bay tự do)", "Fly", function(v) if not v then clearFly() end end)
        toggle(g3, "Noclip (Xuyên tường)", "Noclip", function() refreshCharCache() end)
        toggle(g3, "Tàng hình (Stealth)", "StealthInvisible", function() applyCharMods() end)
        toggle(g3, "Auto Escape", "AutoEscape")

        groupTitle("KHÔI PHỤC")
        local g4 = grid()
        action(g4, "Khôi phục nhân vật", function()
            S.Noclip = false; S.WalkEnabled = false; S.JumpEnabled = false; S.BurstActive = false; S.Fly = false
            clearFly(); refreshCharCache()
            for part in pairs(charParts) do
                if part and part.Parent then part.CanCollide = true; part.Anchored = false end
            end
            local h = hum()
            if h then h.WalkSpeed = 16; h.JumpPower = 50; h.PlatformStand = false end
            syncToggles()
            log("Đã khôi phục nhân vật")
        end, C.Green)

    elseif tab == "MÈO (HUNTER)" then
        choices("KÍCH THƯỚC HITBOX", {10, 15, 22, 30}, "HitboxSize")
        local g = grid()
        toggle(g, "Hitbox Expander", "HitboxExpander")
        toggle(g, "Auto Tag", "AutoTag")
        action(g, "Bắt Chuột gần nhất", function()
            if not isLocalCat() then log("Bạn không phải Mèo!"); return end
            local target = findNearest(isMouse)
            if target and target.Character then
                local root = hrp()
                local tRoot = target.Character:FindFirstChild("HumanoidRootPart")
                local tHum = target.Character:FindFirstChildOfClass("Humanoid")
                if root and tRoot then
                    root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 2)
                    if tHum then pcall(function() tHum.Health = 0 end) end
                    log("Đã bắt " .. target.DisplayName)
                end
            else
                log("Không tìm thấy Chuột")
            end
        end, C.Red)
        action(g, "Tắt Auto Tag", function()
            S.AutoTag = false; syncToggles()
            log("Đã tắt Auto Tag")
        end, C.Orange)

    elseif tab == "DỊCH CHUYỂN" then
        groupTitle("TELEPORT NGƯỜI CHƠI")
        local g = grid()
        action(g, "Tới người gần nhất", function()
            local p = findNearest(nil)
            if p then teleportTo(p) else log("Không tìm thấy") end
        end)
        action(g, "Tới Mèo gần nhất", function()
            local p = findNearest(isCat)
            if p then teleportTo(p) else log("Không tìm thấy Mèo") end
        end)
        action(g, "Tới Chuột gần nhất", function()
            local p = findNearest(isMouse)
            if p then teleportTo(p) else log("Không tìm thấy Chuột") end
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
        toggle(gA, "Ẩn nhận diện Executor", "AntiDetection")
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

        groupTitle("CẤU HÌNH & GỠ HUB")
        local g2 = grid()
        action(g2, "Lưu Config", saveConfig, C.Teal)
        action(g2, "Tải Config", function()
            if loadConfig() then
                syncToggles()
                if S.Fullbright then setFullbright(true) end
                if S.LowGFX then toggleLowGFX(true) end
                log("Đã tải Config")
            else
                log("Không có Config để tải")
            end
        end, C.Teal)
        action(g2, "Gỡ Hub sạch", function()
            if type(env.MHS_Unload) == "function" then env.MHS_Unload() end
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

local tabs = {"ESP", "SINH TỒN", "MÈO (HUNTER)", "DỊCH CHUYỂN", "BẢO VỆ"}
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

quickButton("🚑 CỨU", rescueAllFast)
quickButton("⚡ TELE", function()
    local p = findNearest(nil)
    if p then teleportTo(p) end
end)
quickButton("🧹 ESP", function()
    S.ESP = false; S.Tracer = false; S.CatAlert = false
    clearESP(); clearTracers(); syncToggles()
end)
quickButton("🛡 FIX", function()
    S.Noclip = false; S.Fly = false; clearFly()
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

local HUD = Instance.new("Frame", GUI)
HUD.Size = UDim2.fromOffset(150, 62)
HUD.Position = UDim2.new(0, 10, 1, -72)
HUD.BackgroundColor3 = C.White
HUD.ZIndex = 30
corner(HUD, 6); stroke(HUD, C.Teal, 1)
local HUDText = Instance.new("TextLabel", HUD)
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.TextDark
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 9
HUDText.TextWrapped = true

--==================================================
-- UNLOAD & EVENTS
--==================================================
local function unloadHub()
    if unloaded then return end
    unloaded = true
    S.ESP = false; S.Tracer = false; S.CatAlert = false; S.Fly = false; S.LowGFX = false
    clearESP(); clearTracers(); clearFly()
    if hitboxPart then pcall(function() hitboxPart:Destroy() end); hitboxPart = nil end
    if S.Fullbright then setFullbright(false) end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    if AlertUI then pcall(function() AlertUI:Destroy() end) end
    env.MHS_Unload = nil
    print("[MHS v1.3] Đã gỡ Hub sạch.")
end
env.MHS_Unload = unloadHub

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
    clearFly()
    hitboxPart = nil
    task.wait(0.6)
    if unloaded then return end
    refreshCharCache()
    applyCharMods()
    if S.Fullbright then setFullbright(true) end
    log("Nhân vật hồi sinh")
end))

track(Players.PlayerRemoving:Connect(function(p)
    roleCache[p] = nil
    removeESP(p)
    local tr = tracerLines[p]
    if tr and tr.line then pcall(function() tr.line:Remove() end) end
    tracerLines[p] = nil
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
        refreshRoleCache(false)
        applyCharMods()
        updateHitbox()
        updateESP()
        updateCatAlert()

        local root = hrp()
        local h = hum()

        if now - lastSafeCheck >= 0.8 then
            lastSafeCheck = now
            if root and h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 and not S.Fly then
                lastSafeCFrame = root.CFrame
            end
        end

        if root and S.AntiVoid and not S.Fly and root.Position.Y < S.VoidY and lastSafeCFrame then
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
            log("Anti-Void: Đã cứu")
        end

        if S.AutoEscape and now - lastEscapeCheck >= 0.25 and root and not isLocalCat() then
            lastEscapeCheck = now
            tryAutoEscape()
        end

        if S.AutoTag and isLocalCat() and now - lastAutoTag >= 0.35 then
            lastAutoTag = now
            tryAutoTag()
        end

        if S.AutoRescue and not isLocalCat() and now - lastAutoRescue >= 2.5 and not rescuingAll then
            lastAutoRescue = now
            task.spawn(rescueAllFast)
        end
    end

    if now - lastHud >= 1 then
        lastHud = now
        local h = hum()
        local root = hrp()
        local role = isLocalCat() and "MÈO" or "CHUỘT"
        local hud = string.format(
            "Vai trò: %s | HP: %d\nSpeed: %d | Y: %d",
            role,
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
local loadedCfg = loadConfig()
setupAntiBan()
refreshCharCache()
refreshRoleCache(true)
renderTab("ESP")
Window.Visible = true
uiOpen = true
ToggleBar.Text = "☰ MOUSE HIDE & SEEK"
if loadedCfg then
    syncToggles()
    if S.Fullbright then setFullbright(true) end
    if S.LowGFX then toggleLowGFX(true) end
    log("v1.3 sẵn sàng (đã nạp Config)")
else
    log("v1.3 CLEAN + ANTI-BAN sẵn sàng")
end

print("[Mouse Hide & Seek v1.3 CLEAN + ANTI-BAN] Đã tải thành công!")
