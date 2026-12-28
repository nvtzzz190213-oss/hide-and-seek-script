--[[
    FIND THE ANOMALY HUB v1.0 — Rick X Coda
    Features: Full Glass UI (MEGA KAMEREON style) + Anomaly Detection Engine
    - 15 loại tell có thể bật/tắt riêng
    - ESP cho Passengers (Player + NPC)
    - AimLock / AutoShoot / AutoScan / AutoQueue
    - Config save/load, Theme, Font, Glass mode
    - Debug list hiển thị từng tell match
    ⚠️ Client-side script — việc dùng exploit vi phạm ToS Roblox. Tự chịu rủi ro.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local GUI_NAME = "FTA_Hub_Gui"
local CONFIG_FILE = "fta_hub_config.json"

_G.FTA_DEBUG = _G.FTA_DEBUG or false
local function log(...) if _G.FTA_DEBUG then print("[FTA] ", ...) end end

local HAS_FILE_IO = (type(writefile) == "function" and type(readfile) == "function")

-- Gỡ bản cũ
pcall(function()
    if type(_G.FTA_Unload) == "function" then _G.FTA_Unload() end
end)
pcall(function()
    local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end
end)

--==================================================
-- THEME
--==================================================
local THEMES = {
    Cyan   = Color3.fromRGB(0, 229, 255),
    Purple = Color3.fromRGB(168, 85, 247),
    Green  = Color3.fromRGB(34, 197, 94),
    Gold   = Color3.fromRGB(250, 204, 21),
    Red    = Color3.fromRGB(239, 68, 68),
}

local C = {
    Bg        = Color3.fromRGB(12, 14, 22),
    Panel     = Color3.fromRGB(17, 20, 32),
    Card      = Color3.fromRGB(25, 29, 45),
    Sidebar   = Color3.fromRGB(15, 18, 28),
    Border    = Color3.fromRGB(42, 50, 74),
    Accent    = THEMES.Red,   -- theme mặc định: Red cho game horror
    Accent2   = THEMES.Purple,
    Green     = Color3.fromRGB(34, 197, 94),
    Red       = Color3.fromRGB(239, 68, 68),
    Orange    = Color3.fromRGB(255, 140, 0),
    Gold      = Color3.fromRGB(250, 204, 21),
    Text      = Color3.fromRGB(241, 245, 249),
    SubText   = Color3.fromRGB(148, 163, 184),
}

local UI_CFG = {
    ScaleMode = "Vừa",
    ThemeName = "Red",
    GlassMode = "Kính",
    FontMode  = "Gotham",
    ShowBanner = true,
    ShowAvatar = true,
    ToggleKey  = "RightShift",
}

local FONTS = {
    Gotham  = { Title = Enum.Font.GothamBlack, Body = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold },
    Fredoka = { Title = Enum.Font.FredokaOne,  Body = Enum.Font.Gotham,       Bold = Enum.Font.FredokaOne },
    Code    = { Title = Enum.Font.Code,        Body = Enum.Font.Code,         Bold = Enum.Font.Code },
}
local function getFonts() return FONTS[UI_CFG.FontMode] or FONTS.Gotham end
local function getGlassTransparency()
    if UI_CFG.GlassMode == "Đậm" then return 0.02
    elseif UI_CFG.GlassMode == "Mờ" then return 0.28
    else return 0.10 end
end

--==================================================
-- STATE
--==================================================
local S = {
    -- ESP
    ESP_Passengers = true,
    ESP_Anomaly    = true,
    ESP_Distance   = true,
    ESP_Tracer     = true,
    ESP_MaxDist    = 400,
    ESP_Names      = true,
    -- Detection tells (bật/tắt riêng)
    Tell_LimbCount     = true,
    Tell_HeadCount     = true,
    Tell_ExtraParts    = true,
    Tell_Transparent   = true,
    Tell_NoShadow      = true,
    Tell_WeirdMaterial = true,
    Tell_WeirdColor    = true,
    Tell_CustomFace    = true,
    Tell_NoClothing    = true,
    Tell_Floating      = true,
    Tell_Anchored      = true,
    Tell_WrongFacing   = true,
    Tell_SpeedAbnormal = true,
    Tell_ScaleAbnormal = true,
    Tell_Duplicate     = true,
    -- Threshold: số tell tối thiểu để flag anomaly
    MinTellsRequired = 1,
    -- Aim / Shoot
    AimLock    = false,
    AutoShoot  = false,
    AimFOV     = 150,
    AimMaxDist = 300,
    AimSmooth  = 0.35,
    -- Auto
    AutoScan   = false,
    AutoQueue  = false,
    AutoReport = false,
    -- Safety
    AntiAFK    = true,
    Blocked    = 0,
}
local UNLOADED, UI_OPEN = false, false

--==================================================
-- UTIL
--==================================================
local connections = {}
local function track(c) table.insert(connections, c); return c end

local function getChar() return LP.Character end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end

--==================================================
-- ENTITY SCANNER (Player + NPC)
--==================================================
-- entities: [model] = { name, char, root, hum, isPlayer, player, lastAnalyze }
local entities = {}
local lastEntityScan = 0

local function classifyModel(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
    if not hum or not root then return nil end
    -- Bỏ qua chính mình
    if model == LP.Character then return nil end
    local pl = Players:GetPlayerFromCharacter(model)
    return {
        model = model,
        hum = hum,
        root = root,
        isPlayer = pl ~= nil,
        player = pl,
        name = pl and pl.DisplayName or model.Name,
    }
end

local function refreshEntityList()
    local now = os.clock()
    if now - lastEntityScan < 1.0 then return end
    lastEntityScan = now

    local newList = {}
    -- 1. Player characters
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            local info = classifyModel(pl.Character)
            if info then newList[pl.Character] = info end
        end
    end
    -- 2. NPC models (chỉ quét các Model gần, giới hạn để tránh lag)
    local myRoot = getHRP()
    if myRoot then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Model") and not newList[obj] then
                local root = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Torso") or obj:FindFirstChild("UpperTorso")
                local hum = obj:FindFirstChildOfClass("Humanoid")
                if root and hum then
                    -- Chỉ quét model trong bán kính 300 studs
                    if (root.Position - myRoot.Position).Magnitude < 300 then
                        local info = classifyModel(obj)
                        if info then newList[obj] = info end
                    end
                end
            end
        end
    end

    entities = newList
end

--==================================================
-- ANOMALY ANALYZER — 15 loại tell
--==================================================
-- Helper: đếm các part tên khớp arm/leg/head
local function countPartsByName(char, names)
    local count = 0
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then
            for _, n in ipairs(names) do
                if p.Name == n then count += 1; break end
            end
        end
    end
    return count
end

local TELL_DETECTORS = {
    LimbCount = function(char, hum)
        -- Đếm Arm và Leg (R6 + R15)
        local arms = countPartsByName(char, {"Left Arm", "Right Arm", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm"})
        local legs = countPartsByName(char, {"Left Leg", "Right Leg", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"})
        -- Bình thường: R6 = 2 arm + 2 leg; R15 = 4 arm (upper+lower) + 4 leg
        local isR15 = char:FindFirstChild("UpperTorso") ~= nil
        local expectedArms = isR15 and 4 or 2
        local expectedLegs = isR15 and 4 or 2
        if arms ~= expectedArms or legs ~= expectedLegs then
            return true, string.format("arms=%d/%d legs=%d/%d", arms, expectedArms, legs, expectedLegs)
        end
        return false
    end,

    HeadCount = function(char)
        local n = countPartsByName(char, {"Head"})
        if n > 1 then return true, "heads=" .. n end
        if n == 0 then return true, "no head" end
        return false
    end,

    ExtraParts = function(char)
        local weird = 0
        local allowed = {
            ["Head"]=true, ["Torso"]=true, ["UpperTorso"]=true, ["LowerTorso"]=true,
            ["Left Arm"]=true, ["Right Arm"]=true, ["Left Leg"]=true, ["Right Leg"]=true,
            ["LeftUpperArm"]=true, ["LeftLowerArm"]=true, ["RightUpperArm"]=true, ["RightLowerArm"]=true,
            ["LeftUpperLeg"]=true, ["LeftLowerLeg"]=true, ["RightUpperLeg"]=true, ["RightLowerLeg"]=true,
            ["Left Foot"]=true, ["Right Foot"]=true, ["LeftHand"]=true, ["RightHand"]=true,
            ["HumanoidRootPart"]=true, ["Head"]=true,
        }
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and not allowed[p.Name] and p.Size.Magnitude > 1 then
                weird += 1
            end
        end
        if weird > 0 then return true, "extra=" .. weird end
        return false
    end,

    Transparent = function(char)
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Transparency > 0.4 and p.Transparency < 0.99 then
                return true, "trans=" .. string.format("%.1f", p.Transparency)
            end
        end
        return false
    end,

    NoShadow = function(char)
        local shadowCount, total = 0, 0
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Size.Magnitude > 2 then
                total += 1
                if p.CastShadow then shadowCount += 1 end
            end
        end
        if total > 0 and shadowCount == 0 then return true, "no shadow" end
        return false
    end,

    WeirdMaterial = function(char)
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then
                if p.Material == Enum.Material.Neon or p.Material == Enum.Material.ForceField
                   or p.Material == Enum.Material.Glass then
                    return true, p.Material.Name
                end
            end
        end
        return false
    end,

    WeirdColor = function(char)
        -- Skin color quá tối/sáng/neon bất thường (RGB chênh lệch)
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and (p.Name == "Head" or p.Name:find("Arm") or p.Name:find("Leg")) then
                local col = p.Color
                -- Màu tối đen hoặc quá chói
                if (col.R < 0.05 and col.G < 0.05 and col.B < 0.05)
                   or (col.R > 0.95 and col.G > 0.95 and col.B > 0.95) then
                    return true, string.format("rgb(%.2f,%.2f,%.2f)", col.R, col.G, col.B)
                end
            end
        end
        return false
    end,

    CustomFace = function(char)
        local head = char:FindFirstChild("Head")
        if not head then return false end
        local decal = head:FindFirstChildOfClass("Decal")
        if decal and decal.Texture ~= "" then
            -- Face mặc định Roblox
            local okDefault = decal.Texture:find("face.png") or decal.Texture:find("face.png")
            if not okDefault then return true, decal.Texture end
        end
        return false
    end,

    NoClothing = function(char)
        -- Không có Shirt/Pants (chỉ check Player chars - NPC thường không có)
        local shirt = char:FindFirstChild("Shirt")
        local pants = char:FindFirstChild("Pants")
        -- Nếu là NPC không có clothing → không tính
        if not shirt and not pants and Players:GetPlayerFromCharacter(char) then
            return true, "naked"
        end
        return false
    end,

    Floating = function(char, hum, root)
        if not root then return false end
        local ray = Ray.new(root.Position + Vector3.new(0, 3, 0), Vector3.new(0, -20, 0))
        local hit = Workspace:FindPartOnRay(ray, char)
        if not hit then
            if hum and hum.FloorMaterial == Enum.Material.Air then
                return true, "floating"
            end
        end
        return false
    end,

    Anchored = function(char)
        local anchoredCount = 0
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.Anchored and p.Size.Magnitude > 2 then
                anchoredCount += 1
            end
        end
        if anchoredCount > 0 then return true, "anchored=" .. anchoredCount end
        return false
    end,

    WrongFacing = function(char, hum, root)
        -- So sánh hướng mặt (LookVector) với Humanoid.MoveDirection hoặc thế giới
        if not root or not hum then return false end
        -- Nếu nhân vật quay ngược 180° so với hướng di chuyển
        if hum.MoveDirection.Magnitude > 0.1 then
            local look = root.CFrame.LookVector
            local dot = look:Dot(hum.MoveDirection.Unit)
            if dot < -0.3 then return true, "backwards" end
        end
        return false
    end,

    SpeedAbnormal = function(char, hum)
        if not hum then return false end
        -- Nếu WalkSpeed khác 16 đáng kể mà không phải do game
        if hum.WalkSpeed > 30 or (hum.WalkSpeed < 8 and hum.WalkSpeed > 0) then
            return true, "speed=" .. math.floor(hum.WalkSpeed)
        end
        return false
    end,

    ScaleAbnormal = function(char)
        -- So sánh size của Head với 2.0 (R6) hoặc 2.0-2.5 (R15)
        local head = char:FindFirstChild("Head")
        if head and head:IsA("BasePart") then
            local s = head.Size
            if s.Y > 3.5 or s.Y < 1.2 then
                return true, string.format("head=%.1f", s.Y)
            end
        end
        return false
    end,

    Duplicate = function(char, hum, root, info)
        -- Trùng tên với player khác hoặc có cùng DisplayName
        if info.isPlayer and info.player then
            local cnt = 0
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl ~= LP and pl ~= info.player and pl.DisplayName == info.player.DisplayName then
                    cnt += 1
                end
            end
            if cnt > 0 then return true, "dup name" end
        end
        -- Trùng model.Name với 1 player khác
        if not info.isPlayer then
            local name = info.model.Name
            for _, pl in ipairs(Players:GetPlayers()) do
                if pl.Name == name or pl.DisplayName == name then
                    return true, "npc=player name"
                end
            end
        end
        return false
    end,
}

-- Chạy các tell được bật
local function analyzeEntity(info)
    local char = info.model
    local tells = {}
    local score = 0

    if S.Tell_LimbCount then
        local ok, detail = TELL_DETECTORS.LimbCount(char, info.hum)
        if ok then score += 1; table.insert(tells, {name = "LimbCount", detail = detail}) end
    end
    if S.Tell_HeadCount then
        local ok, detail = TELL_DETECTORS.HeadCount(char)
        if ok then score += 1; table.insert(tells, {name = "HeadCount", detail = detail}) end
    end
    if S.Tell_ExtraParts then
        local ok, detail = TELL_DETECTORS.ExtraParts(char)
        if ok then score += 1; table.insert(tells, {name = "ExtraParts", detail = detail}) end
    end
    if S.Tell_Transparent then
        local ok, detail = TELL_DETECTORS.Transparent(char)
        if ok then score += 1; table.insert(tells, {name = "Transparent", detail = detail}) end
    end
    if S.Tell_NoShadow then
        local ok, detail = TELL_DETECTORS.NoShadow(char)
        if ok then score += 1; table.insert(tells, {name = "NoShadow", detail = detail}) end
    end
    if S.Tell_WeirdMaterial then
        local ok, detail = TELL_DETECTORS.WeirdMaterial(char)
        if ok then score += 1; table.insert(tells, {name = "WeirdMaterial", detail = detail}) end
    end
    if S.Tell_WeirdColor then
        local ok, detail = TELL_DETECTORS.WeirdColor(char)
        if ok then score += 1; table.insert(tells, {name = "WeirdColor", detail = detail}) end
    end
    if S.Tell_CustomFace then
        local ok, detail = TELL_DETECTORS.CustomFace(char)
        if ok then score += 1; table.insert(tells, {name = "CustomFace", detail = detail}) end
    end
    if S.Tell_NoClothing then
        local ok, detail = TELL_DETECTORS.NoClothing(char)
        if ok then score += 1; table.insert(tells, {name = "NoClothing", detail = detail}) end
    end
    if S.Tell_Floating then
        local ok, detail = TELL_DETECTORS.Floating(char, info.hum, info.root)
        if ok then score += 1; table.insert(tells, {name = "Floating", detail = detail}) end
    end
    if S.Tell_Anchored then
        local ok, detail = TELL_DETECTORS.Anchored(char)
        if ok then score += 1; table.insert(tells, {name = "Anchored", detail = detail}) end
    end
    if S.Tell_WrongFacing then
        local ok, detail = TELL_DETECTORS.WrongFacing(char, info.hum, info.root)
        if ok then score += 1; table.insert(tells, {name = "WrongFacing", detail = detail}) end
    end
    if S.Tell_SpeedAbnormal then
        local ok, detail = TELL_DETECTORS.SpeedAbnormal(char, info.hum)
        if ok then score += 1; table.insert(tells, {name = "SpeedAbnormal", detail = detail}) end
    end
    if S.Tell_ScaleAbnormal then
        local ok, detail = TELL_DETECTORS.ScaleAbnormal(char)
        if ok then score += 1; table.insert(tells, {name = "ScaleAbnormal", detail = detail}) end
    end
    if S.Tell_Duplicate then
        local ok, detail = TELL_DETECTORS.Duplicate(char, info.hum, info.root, info)
        if ok then score += 1; table.insert(tells, {name = "Duplicate", detail = detail}) end
    end

    return {
        isAnomaly = score >= S.MinTellsRequired,
        score = score,
        tells = tells,
    }
end

local function analyzeAllEntities()
    for model, info in pairs(entities) do
        if not model.Parent or not info.hum or info.hum.Health <= 0 then
            entities[model] = nil
        else
            info.analysis = analyzeEntity(info)
        end
    end
end

--==================================================
-- ESP
--==================================================
local espCache = {}
local tracerLines = {}
local hasDrawing = (Drawing ~= nil and type(Drawing.new) == "function")

local function removeESP(model)
    local e = espCache[model]
    if e then
        if e.Highlight then pcall(function() e.Highlight:Destroy() end) end
        if e.Billboard then pcall(function() e.Billboard:Destroy() end) end
        espCache[model] = nil
    end
end

local function clearESP()
    for m in pairs(espCache) do removeESP(m) end
end

local function addESP(info)
    local model = info.model
    if not model or not model.Parent or espCache[model] then return end

    local isAnomaly = info.analysis and info.analysis.isAnomaly
    local color = isAnomaly and C.Red or C.Green

    local hl = Instance.new("Highlight")
    hl.Adornee = model
    hl.FillColor = color
    hl.OutlineColor = Color3.new(1, 1, 1)
    hl.FillTransparency = isAnomaly and 0.4 or 0.65
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = model

    local bb = Instance.new("BillboardGui")
    bb.Adornee = info.root
    bb.Size = UDim2.fromOffset(200, 34)
    bb.StudsOffset = Vector3.new(0, 3.5, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = S.ESP_MaxDist
    bb.Parent = model

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1, 1)
    lbl.BackgroundTransparency = 1
    lbl.Font = getFonts().Bold
    lbl.TextSize = isAnomaly and 11 or 10
    lbl.TextStrokeTransparency = 0.2
    lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
    lbl.TextColor3 = color
    lbl.Text = "?"
    lbl.Parent = bb

    espCache[model] = { Highlight = hl, Billboard = bb, Label = lbl }
end

local function updateESP()
    for model in pairs(espCache) do
        if not model.Parent or not entities[model] then removeESP(model) end
    end
    if not S.ESP_Passengers and not S.ESP_Anomaly then
        if next(espCache) then clearESP() end
        return
    end

    local myRoot = getHRP()
    if not myRoot then return end

    for model, info in pairs(entities) do
        if info.root and info.analysis then
            local isAnomaly = info.analysis.isAnomaly
            local show = (isAnomaly and S.ESP_Anomaly) or (not isAnomaly and S.ESP_Passengers)

            if show then
                local e = espCache[model]
                if not e then addESP(info); e = espCache[model] end
                if e then
                    local color = isAnomaly and C.Red or C.Green
                    e.Highlight.FillColor = color
                    e.Label.TextColor3 = color

                    local dist = (info.root.Position - myRoot.Position).Magnitude
                    local tag = isAnomaly and "⚠ ANOMALY ⚠" or "HUMAN"
                    local name = S.ESP_Names and info.name or ""
                    local distStr = S.ESP_Distance and string.format(" [%dm]", math.floor(dist)) or ""
                    e.Label.Text = tag .. (name ~= "" and (" • " .. name) or "") .. distStr
                end
            else
                removeESP(model)
            end
        end
    end
end

local function updateTracers()
    if not hasDrawing then return end
    if not S.ESP_Tracer or UNLOADED then
        for k, e in pairs(tracerLines) do
            if e.line then pcall(function() e.line:Remove() end) end
            tracerLines[k] = nil
        end
        return
    end

    local cam = Workspace.CurrentCamera
    local myRoot = getHRP()
    if not cam or not myRoot then return end
    local vp = cam.ViewportSize
    local active = {}

    for model, info in pairs(entities) do
        if info.root and info.analysis then
            local isAnomaly = info.analysis.isAnomaly
            local show = (isAnomaly and S.ESP_Anomaly) or (not isAnomaly and S.ESP_Passengers)
            if show and (info.root.Position - myRoot.Position).Magnitude <= S.ESP_MaxDist then
                active[model] = true
                local entry = tracerLines[model]
                if not entry then
                    local ok, line = pcall(Drawing.new, "Line")
                    if ok and line then
                        line.Thickness = 1.6; line.Transparency = 0.85
                        entry = { line = line }; tracerLines[model] = entry
                    end
                end
                if entry and entry.line then
                    entry.line.Color = isAnomaly and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(60, 255, 140)
                    local sp, onScreen = cam:WorldToViewportPoint(info.root.Position)
                    if onScreen and sp.Z > 0 then
                        entry.line.Visible = true
                        entry.line.From = Vector2.new(vp.X * 0.5, vp.Y)
                        entry.line.To = Vector2.new(sp.X, sp.Y)
                    else
                        entry.line.Visible = false
                    end
                end
            end
        end
    end

    for k, e in pairs(tracerLines) do
        if not active[k] then
            if e.line then pcall(function() e.line:Remove() end) end
            tracerLines[k] = nil
        end
    end
end

--==================================================
-- AIM / SHOOT
--==================================================
local function findNearestAnomaly()
    local myRoot = getHRP()
    local cam = Workspace.CurrentCamera
    if not myRoot or not cam then return nil end

    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local best, bestScore = nil, math.huge

    for model, info in pairs(entities) do
        if info.analysis and info.analysis.isAnomaly and info.root and info.hum.Health > 0 then
            if (info.root.Position - myRoot.Position).Magnitude <= S.AimMaxDist then
                local sp, onScreen = cam:WorldToViewportPoint(info.root.Position)
                if onScreen and sp.Z > 0 then
                    local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if sd <= S.AimFOV and sd < bestScore then
                        bestScore = sd; best = info
                    end
                end
            end
        end
    end
    return best
end

local lastAutoShoot = 0
local function simulateClick()
    pcall(function()
        if type(mouse1click) == "function" then mouse1click()
        elseif type(mouse1press) == "function" then
            mouse1press(); task.wait(0.03); mouse1release()
        end
    end)
end

local function updateAimLock()
    if not S.AimLock or UNLOADED then return end
    local target = findNearestAnomaly()
    if not target then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end

    local lookPos = target.root.Position + Vector3.new(0, 0.8, 0)
    cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, lookPos), S.AimSmooth)

    if S.AutoShoot then
        local char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            local now = os.clock()
            if now - lastAutoShoot >= 0.15 then
                lastAutoShoot = now
                pcall(function() tool:Activate() end)
                simulateClick()
            end
        end
    end
end

--==================================================
-- AUTO ACTIONS
--==================================================
local function clickButtonByKeywords(keywords)
    local count = 0
    pcall(function()
        for _, obj in ipairs(PG:GetDescendants()) do
            if GUI and obj:IsDescendantOf(GUI) then continue end
            if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and obj.Visible then
                local txt = ""
                if obj:IsA("TextButton") then txt = obj.Text:lower() end
                for _, d in ipairs(obj:GetDescendants()) do
                    if d:IsA("TextLabel") and d.Text ~= "" then
                        txt = txt .. " " .. d.Text:lower()
                    end
                end
                for _, kw in ipairs(keywords) do
                    if txt:find(kw, 1, true) or obj.Name:lower():find(kw, 1, true) then
                        pcall(function()
                            if type(firesignal) == "function" then
                                firesignal(obj.MouseButton1Click); firesignal(obj.Activated)
                            else obj:Activate() end
                        end)
                        count += 1; break
                    end
                end
            end
        end
    end)
    return count
end

local lastAutoScan, lastAutoQueue, lastAutoReport = 0, 0, 0

local function updateAutoActions()
    local now = os.clock()
    if S.AutoScan and now - lastAutoScan >= 1.5 then
        lastAutoScan = now
        local n = clickButtonByKeywords({"scan", "ping", "quét", "quet", "check", "detect", "detector"})
        if n > 0 then log("AutoScan clicked", n) end
    end
    if S.AutoQueue and now - lastAutoQueue >= 2.0 then
        lastAutoQueue = now
        clickButtonByKeywords({"ready", "queue", "start", "play", "play again", "chơi lại"})
    end
    if S.AutoReport and now - lastAutoReport >= 2.5 then
        lastAutoReport = now
        local target = findNearestAnomaly()
        if target then
            -- Ưu tiên bấm nút report nếu game có
            clickButtonByKeywords({"report", "báo cáo", "bao cao", "accuse", "vote"})
        end
    end
end

--==================================================
-- GUI FRAMEWORK (MEGA KAMEREON style)
--==================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = GUI_NAME
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 99999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local Scale = Instance.new("UIScale", GUI)
local function updateScale()
    local cam = Workspace.CurrentCamera; if not cam then return end
    local v = cam.ViewportSize
    local base = math.clamp(math.min(v.X/480, v.Y/320), 0.68, 0.96)
    local mult = 1
    if UI_CFG.ScaleMode == "Nhỏ" then mult = 0.85
    elseif UI_CFG.ScaleMode == "Lớn" then mult = 1.15 end
    Scale.Scale = base * mult
end
updateScale()
if Workspace.CurrentCamera then
    track(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

local function corner(o, r)
    local u = Instance.new("UICorner"); u.CornerRadius = UDim.new(0, r or 6); u.Parent = o; return u
end
local function stroke(o, color, thickness, trans)
    local s = Instance.new("UIStroke")
    s.Color = color or C.Border; s.Thickness = thickness or 1; s.Transparency = trans or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function gradient(o, c1, c2, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1 or C.Accent, c2 or C.Accent2); g.Rotation = rot or 0; g.Parent = o; return g
end

-- Toast container
local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "ToastContainer"
ToastContainer.Size = UDim2.new(0, 280, 0, 0)
ToastContainer.Position = UDim2.new(0.5, -140, 0, 46)
ToastContainer.BackgroundTransparency = 1
ToastContainer.ZIndex = 199
ToastContainer.AutomaticSize = Enum.AutomaticSize.Y
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer)
tcl.Padding = UDim.new(0, 4)
tcl.SortOrder = Enum.SortOrder.LayoutOrder

local function toast(title, msg, color)
    if not ToastContainer or UNLOADED then return end
    color = color or C.Accent
    local f = getFonts()
    local outer = Instance.new("Frame")
    outer.Size = UDim2.new(1, 0, 0, 42)
    outer.BackgroundTransparency = 1
    outer.ClipsDescendants = true
    outer.ZIndex = 200
    outer.Parent = ToastContainer

    local frame = Instance.new("Frame", outer)
    frame.Size = UDim2.new(1, -16, 1, 0)
    frame.Position = UDim2.new(0, 8, 0, 0)
    frame.BackgroundColor3 = C.Panel
    frame.BackgroundTransparency = 0.06
    frame.ZIndex = 200
    corner(frame, 10)
    stroke(frame, color, 1.2, 0.25)

    local bar = Instance.new("Frame", frame)
    bar.Size = UDim2.new(0, 3, 1, -14)
    bar.Position = UDim2.new(0, 7, 0, 7)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0
    corner(bar, 99)

    local t1 = Instance.new("TextLabel", frame)
    t1.BackgroundTransparency = 1
    t1.Position = UDim2.new(0, 17, 0, 4)
    t1.Size = UDim2.new(1, -22, 0, 16)
    t1.Text = title; t1.TextColor3 = C.Text
    t1.Font = f.Bold; t1.TextSize = 11
    t1.TextXAlignment = Enum.TextXAlignment.Left

    local t2 = Instance.new("TextLabel", frame)
    t2.BackgroundTransparency = 1
    t2.Position = UDim2.new(0, 17, 0, 20)
    t2.Size = UDim2.new(1, -22, 0, 16)
    t2.Text = msg; t2.TextColor3 = C.SubText
    t2.Font = f.Body; t2.TextSize = 9
    t2.TextXAlignment = Enum.TextXAlignment.Left

    frame.Position = UDim2.new(0, 8, 0, -42)
    TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 8, 0, 0)
    }):Play()

    task.delay(2.6, function()
        if not frame.Parent then return end
        TweenService:Create(frame, TweenInfo.new(0.22), {
            Position = UDim2.new(0, 8, 0, 42), BackgroundTransparency = 1
        }):Play()
        task.wait(0.22); outer:Destroy()
    end)
end

-- Drag
local dragState = nil
local function makeDraggable(frame, handle)
    handle.Active = true
    track(handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and input.Target ~= handle then
                if input.Target:IsA("TextButton") or input.Target:IsA("ImageButton") or input.Target:IsA("TextBox") then return end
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

-- Main Window
local Window = Instance.new("Frame", GUI)
Window.Name = "MainWindow"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.new(0.5, 0, 0.48, 0)
Window.Size = UDim2.fromOffset(480, 320)
Window.BackgroundColor3 = C.Bg
Window.BackgroundTransparency = 0.04
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
corner(Window, 14)
stroke(Window, C.Accent, 1.2, 0.25)

local Banner = Instance.new("ImageLabel", Window)
Banner.Size = UDim2.new(1, 0, 1, 0)
Banner.BackgroundTransparency = 1
Banner.Image = "rbxassetid://13506125449"
Banner.ImageTransparency = 0.88
Banner.ScaleType = Enum.ScaleType.Crop
Banner.ZIndex = 10
corner(Banner, 14)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 40)
Top.BackgroundColor3 = C.Panel
Top.BackgroundTransparency = getGlassTransparency()
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 14)
makeDraggable(Window, Top)
gradient(Top, C.Panel, Color3.fromRGB(24, 28, 46), 0)

local Avatar = Instance.new("ImageLabel", Top)
Avatar.Size = UDim2.fromOffset(28, 28)
Avatar.Position = UDim2.fromOffset(8, 6)
Avatar.BackgroundColor3 = C.Card
Avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"
Avatar.ZIndex = 12
corner(Avatar, 14)
stroke(Avatar, C.Accent, 1.2, 0.2)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 220, 0, 18)
Title.Position = UDim2.fromOffset(44, 3)
Title.BackgroundTransparency = 1
Title.Text = "FIND THE ANOMALY • v1.0"
Title.TextColor3 = C.Text
Title.Font = getFonts().Title
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left

local SubTitle = Instance.new("TextLabel", Top)
SubTitle.Size = UDim2.new(0, 220, 0, 14)
SubTitle.Position = UDim2.fromOffset(44, 20)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "Rick X Coda • Anomaly Detector"
SubTitle.TextColor3 = C.SubText
SubTitle.Font = getFonts().Body
SubTitle.TextSize = 8
SubTitle.TextXAlignment = Enum.TextXAlignment.Left

local CounterBadge = Instance.new("TextLabel", Top)
CounterBadge.Size = UDim2.fromOffset(110, 20)
CounterBadge.Position = UDim2.new(0, 240, 0.5, -10)
CounterBadge.BackgroundColor3 = C.Card
CounterBadge.TextColor3 = C.Accent
CounterBadge.Text = "ANOMALY: 0"
CounterBadge.Font = getFonts().Bold
CounterBadge.TextSize = 8
CounterBadge.ZIndex = 13
CounterBadge.Parent = Top
corner(CounterBadge, 6)

local Power = Instance.new("TextButton", Top)
Power.Size = UDim2.fromOffset(26, 26)
Power.Position = UDim2.new(1, -32, 0.5, -13)
Power.BackgroundColor3 = C.Card
Power.Text = "×"
Power.TextColor3 = C.Red
Power.TextSize = 16
Power.Font = Enum.Font.GothamBold
Power.ZIndex = 13
Power.Parent = Top
corner(Power, 7)

local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.fromOffset(0, 40)
Sidebar.Size = UDim2.fromOffset(90, 252)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BackgroundTransparency = getGlassTransparency()
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 0
Sidebar.Active = true
Sidebar.ScrollingEnabled = true
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
Sidebar.Parent = Window
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 5); sl.SortOrder = Enum.SortOrder.LayoutOrder
local sp = Instance.new("UIPadding", Sidebar); sp.PaddingTop = UDim.new(0, 8); sp.PaddingLeft = UDim.new(0, 5); sp.PaddingRight = UDim.new(0, 5)

local ActiveIndicator = Instance.new("Frame")
ActiveIndicator.Size = UDim2.new(0, 3, 0, 24)
ActiveIndicator.Position = UDim2.new(0, 1, 0, 48)
ActiveIndicator.BackgroundColor3 = C.Accent
ActiveIndicator.BorderSizePixel = 0
ActiveIndicator.ZIndex = 20
ActiveIndicator.Parent = Window
corner(ActiveIndicator, 2)

local Right = Instance.new("Frame")
Right.Position = UDim2.fromOffset(90, 40)
Right.Size = UDim2.new(1, -90, 1, -68)
Right.BackgroundColor3 = C.Panel
Right.BackgroundTransparency = getGlassTransparency() + 0.05
Right.BorderSizePixel = 0
Right.ZIndex = 11
Right.Parent = Window
corner(Right, 8)

local Body = Instance.new("ScrollingFrame", Right)
Body.Size = UDim2.fromScale(1, 1)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 3
Body.Active = true
Body.ScrollingEnabled = true
Body.ScrollingDirection = Enum.ScrollingDirection.Y
Body.ScrollBarImageColor3 = C.Accent
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12
Body.Parent = Right

local bp = Instance.new("UIPadding", Body)
bp.PaddingLeft = UDim.new(0, 8); bp.PaddingRight = UDim.new(0, 8)
bp.PaddingTop = UDim.new(0, 8); bp.PaddingBottom = UDim.new(0, 10)
local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 6); bl.SortOrder = Enum.SortOrder.LayoutOrder

local Bottom = Instance.new("Frame")
Bottom.Position = UDim2.new(0, 90, 1, -28)
Bottom.Size = UDim2.new(1, -90, 0, 28)
Bottom.BackgroundColor3 = C.Sidebar
Bottom.BackgroundTransparency = getGlassTransparency()
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
Bottom.Parent = Window
local btl = Instance.new("UIListLayout", Bottom)
btl.FillDirection = Enum.FillDirection.Horizontal
btl.HorizontalAlignment = Enum.HorizontalAlignment.Center
btl.VerticalAlignment = Enum.VerticalAlignment.Center
btl.Padding = UDim.new(0, 5)

local FAB = Instance.new("TextButton", GUI)
FAB.Name = "FAB"
FAB.AnchorPoint = Vector2.new(1, 0)
FAB.Size = UDim2.fromOffset(46, 46)
FAB.Position = UDim2.new(1, -14, 0, 62)
FAB.BackgroundColor3 = C.Panel
FAB.BackgroundTransparency = 0.08
FAB.Text = "👁"
FAB.TextColor3 = C.Accent
FAB.TextSize = 20
FAB.Font = Enum.Font.GothamBold
FAB.AutoButtonColor = false
FAB.ZIndex = 100
corner(FAB, 23)
stroke(FAB, C.Accent, 1.6, 0.15)
makeDraggable(FAB, FAB)

--==================================================
-- UI BUILDERS
--==================================================
local toggleCallbacks = {}
local function syncToggles()
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end

local function groupTitle(text)
    local t = Instance.new("TextLabel", Body)
    t.Size = UDim2.new(1, 0, 0, 18)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.Accent
    t.Font = getFonts().Bold
    t.TextSize = 9
    t.TextXAlignment = Enum.TextXAlignment.Left
    return t
end

local function grid()
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    local g = Instance.new("UIGridLayout", f)
    g.CellSize = UDim2.new(0.5, -4, 0, 32)
    g.CellPadding = UDim2.fromOffset(6, 6)
    return f
end

local function toggle(parent, label, key, cb)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.fromScale(1, 1)
    card.BackgroundColor3 = C.Card
    card.BackgroundTransparency = 0.1
    card.BorderSizePixel = 0
    card.ZIndex = 13
    corner(card, 8)
    local st = stroke(card, C.Border, 1, 0.4)

    local txt = Instance.new("TextLabel", card)
    txt.Position = UDim2.new(0, 8, 0, 0)
    txt.Size = UDim2.new(1, -46, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = C.Text
    txt.Font = getFonts().Body
    txt.TextSize = 9
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.TextWrapped = true

    local trackF = Instance.new("Frame", card)
    trackF.Size = UDim2.fromOffset(34, 18)
    trackF.Position = UDim2.new(1, -40, 0.5, -9)
    trackF.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
    trackF.BorderSizePixel = 0
    corner(trackF, 9)

    local knob = Instance.new("Frame", trackF)
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new(0, 2, 0.5, -7)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    corner(knob, 7)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1)
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local function readState()
        if key == "ShowBanner" then return UI_CFG.ShowBanner end
        if key == "ShowAvatar" then return UI_CFG.ShowAvatar end
        return S[key] or false
    end
    local on = readState()
    local function render(anim)
        local goalTrack = on and C.Accent or Color3.fromRGB(45, 52, 75)
        local goalKnob = on and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        local goalStroke = on and C.Accent or C.Border
        if anim then
            TweenService:Create(trackF, TweenInfo.new(0.18), {BackgroundColor3 = goalTrack}):Play()
            TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {Position = goalKnob}):Play()
            TweenService:Create(st, TweenInfo.new(0.18), {Color = goalStroke}):Play()
        else
            trackF.BackgroundColor3 = goalTrack; knob.Position = goalKnob; st.Color = goalStroke
        end
    end
    render(false)
    toggleCallbacks[key] = function()
        on = readState()
        render(true)
    end

    hit.MouseButton1Click:Connect(function()
        S[key] = not readState()
        on = S[key]
        render(true)
        if cb then pcall(cb, S[key]) end
        on = readState()
        render(true)
    end)
    return card
end

local function action(parent, label, cb, color)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.fromScale(1, 1)
    b.BackgroundColor3 = C.Card
    b.BackgroundTransparency = 0.1
    b.Text = label
    b.TextColor3 = color or C.Accent
    b.Font = getFonts().Bold
    b.TextSize = 9
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 8)
    stroke(b, color or C.Border, 1, 0.4)
    b.MouseButton1Click:Connect(function() if cb then pcall(cb) end end)
    return b
end

local function choices(title, values, key, onPick)
    groupTitle(title)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 26)
    f.BackgroundTransparency = 1
    local l = Instance.new("UIListLayout", f)
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 5)

    local btns = {}
    local function refresh()
        for _, v in ipairs(btns) do
            local act = v.Value == S[key]
            v.Button.BackgroundColor3 = act and C.Accent or C.Card
            v.Button.TextColor3 = act and C.Bg or C.Text
        end
    end

    for _, val in ipairs(values) do
        local b = Instance.new("TextButton", f)
        b.Size = UDim2.fromOffset(46, 22)
        b.BackgroundColor3 = C.Card
        b.Text = tostring(val)
        b.TextColor3 = C.Text
        b.Font = getFonts().Bold
        b.TextSize = 9
        b.AutoButtonColor = false
        b.ZIndex = 13
        corner(b, 6); stroke(b, C.Border, 1, 0.5)
        table.insert(btns, {Button = b, Value = val})
        b.MouseButton1Click:Connect(function()
            if onPick then onPick(val) else S[key] = val end
            refresh()
        end)
    end
    refresh()
end

local function settingsChoices(title, values, current, setter)
    groupTitle(title)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 26)
    f.BackgroundTransparency = 1
    local l = Instance.new("UIListLayout", f)
    l.FillDirection = Enum.FillDirection.Horizontal
    l.Padding = UDim.new(0, 5)

    local btns = {}
    local function refresh(cur)
        for _, v in ipairs(btns) do
            local act = v.Value == cur
            v.Button.BackgroundColor3 = act and C.Accent or C.Card
            v.Button.TextColor3 = act and C.Bg or C.Text
        end
    end

    for _, val in ipairs(values) do
        local b = Instance.new("TextButton", f)
        b.Size = UDim2.fromOffset(58, 22)
        b.BackgroundColor3 = C.Card
        b.Text = tostring(val)
        b.TextColor3 = C.Text
        b.Font = getFonts().Bold
        b.TextSize = 8
        b.AutoButtonColor = false
        b.ZIndex = 13
        corner(b, 6); stroke(b, C.Border, 1, 0.5)
        table.insert(btns, {Button = b, Value = val})
        b.MouseButton1Click:Connect(function()
            setter(val)
            refresh(val)
        end)
    end
    refresh(current)
end

local function clearBody()
    for _, v in ipairs(Body:GetChildren()) do
        if v ~= bl and v ~= bp then v:Destroy() end
    end
end

--==================================================
-- CONFIG
--==================================================
local CONFIG_KEYS = {
    "ESP_Passengers", "ESP_Anomaly", "ESP_Distance", "ESP_Tracer", "ESP_MaxDist", "ESP_Names",
    "Tell_LimbCount", "Tell_HeadCount", "Tell_ExtraParts", "Tell_Transparent", "Tell_NoShadow",
    "Tell_WeirdMaterial", "Tell_WeirdColor", "Tell_CustomFace", "Tell_NoClothing",
    "Tell_Floating", "Tell_Anchored", "Tell_WrongFacing", "Tell_SpeedAbnormal",
    "Tell_ScaleAbnormal", "Tell_Duplicate",
    "MinTellsRequired",
    "AimLock", "AutoShoot", "AimFOV", "AimMaxDist", "AimSmooth",
    "AutoScan", "AutoQueue", "AutoReport", "AntiAFK",
}
local function saveConfig()
    if not HAS_FILE_IO then toast("Config", "Executor không hỗ trợ file", C.Red); return end
    local data = { version = 1, settings = {}, ui = {} }
    for _, k in ipairs(CONFIG_KEYS) do data.settings[k] = S[k] end
    data.ui = {
        ScaleMode = UI_CFG.ScaleMode, ThemeName = UI_CFG.ThemeName,
        GlassMode = UI_CFG.GlassMode, FontMode = UI_CFG.FontMode,
        ToggleKey = UI_CFG.ToggleKey,
        ShowBanner = UI_CFG.ShowBanner, ShowAvatar = UI_CFG.ShowAvatar,
    }
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then toast("Config", "Encode lỗi", C.Red); return end
    local wrote = pcall(writefile, CONFIG_FILE, encoded)
    toast("Config", wrote and "Đã lưu cấu hình" or "Ghi file lỗi", wrote and C.Green or C.Red)
end

local function loadConfig()
    if not HAS_FILE_IO then return false end
    local okE, exists = pcall(isfile, CONFIG_FILE)
    if not okE or not exists then return false end
    local okR, raw = pcall(readfile, CONFIG_FILE)
    if not okR then return false end
    local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okD or type(data) ~= "table" or type(data.settings) ~= "table" then return false end
    for _, k in ipairs(CONFIG_KEYS) do
        local v = data.settings[k]
        if type(S[k]) == "boolean" and type(v) == "boolean" then S[k] = v
        elseif type(S[k]) == "number" and type(v) == "number" then S[k] = math.clamp(v, 0, 10000) end
    end
    local ui = type(data.ui) == "table" and data.ui or {}
    if ui.ScaleMode == "Nhỏ" or ui.ScaleMode == "Vừa" or ui.ScaleMode == "Lớn" then UI_CFG.ScaleMode = ui.ScaleMode end
    if THEMES[ui.ThemeName] then UI_CFG.ThemeName = ui.ThemeName; C.Accent = THEMES[ui.ThemeName]; C.Accent2 = THEMES[ui.ThemeName] end
    if ui.GlassMode == "Đậm" or ui.GlassMode == "Kính" or ui.GlassMode == "Mờ" then UI_CFG.GlassMode = ui.GlassMode end
    if FONTS[ui.FontMode] then UI_CFG.FontMode = ui.FontMode end
    if ui.ToggleKey == "RightShift" or ui.ToggleKey == "F2" or ui.ToggleKey == "LeftCtrl" then UI_CFG.ToggleKey = ui.ToggleKey end
    if type(ui.ShowBanner) == "boolean" then UI_CFG.ShowBanner = ui.ShowBanner; Banner.Visible = ui.ShowBanner end
    if type(ui.ShowAvatar) == "boolean" then UI_CFG.ShowAvatar = ui.ShowAvatar; Avatar.Visible = ui.ShowAvatar end
    updateScale()
    return true
end

--==================================================
-- TABS
--==================================================
local tabs = {
    { key = "ESP",    label = "🎯 ESP" },
    { key = "DETECT", label = "🔍 DETECT" },
    { key = "AIM",    label = "🎯 AIM" },
    { key = "AUTO",   label = "⚡ AUTO" },
    { key = "DEBUG",  label = "📊 DEBUG" },
    { key = "SETTINGS", label = "⚙ SETTINGS" },
}
local sideButtons = {}
local currentTab = "ESP"

local function renderTab(tab)
    currentTab = tab
    if Body then Body.CanvasPosition = Vector2.new(0, 0) end
    clearBody()

    local activeIdx = 0
    for i, t in ipairs(tabs) do
        if t.key == tab then activeIdx = i - 1 end
        local b = sideButtons[t.key]
        if b then
            local act = (t.key == tab)
            b.BackgroundColor3 = act and C.Card or C.Sidebar
            b.TextColor3 = act and C.Accent or C.SubText
        end
    end
    TweenService:Create(ActiveIndicator, TweenInfo.new(0.18), {
        Position = UDim2.new(0, 1, 0, 48 + activeIdx * 33)
    }):Play()

    if tab == "ESP" then
        groupTitle("ESP PASSENGERS")
        local g = grid()
        toggle(g, "ESP Người thường", "ESP_Passengers")
        toggle(g, "ESP Anomaly (Đỏ)", "ESP_Anomaly")
        toggle(g, "Khoảng cách [m]", "ESP_Distance")
        toggle(g, "Tên nhân vật", "ESP_Names")
        toggle(g, "Tracer Line", "ESP_Tracer")
        choices("TẦM ESP", {150, 250, 400, 700}, "ESP_MaxDist")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Quét lại entity", function()
            lastEntityScan = 0
            refreshEntityList()
            analyzeAllEntities()
            toast("ESP", "Đã quét lại " .. tostring(#Players:GetPlayers()) .. " player", C.Accent)
        end, C.Accent)
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP_Passengers = false; S.ESP_Anomaly = false; S.ESP_Tracer = false
            clearESP(); syncToggles()
            toast("ESP", "Đã tắt hết ESP", C.Red)
        end, C.Red)

    elseif tab == "DETECT" then
        groupTitle("THRESHOLD")
        choices("SỐ TELL TỐI THIỂU", {1, 2, 3}, "MinTellsRequired")

        groupTitle("TELL: CƠ THỂ")
        local g1 = grid()
        toggle(g1, "Limb Count", "Tell_LimbCount")
        toggle(g1, "Head Count", "Tell_HeadCount")
        toggle(g1, "Extra Parts", "Tell_ExtraParts")
        toggle(g1, "Scale Abnormal", "Tell_ScaleAbnormal")

        groupTitle("TELL: HÌNH ẢNH")
        local g2 = grid()
        toggle(g2, "Transparent", "Tell_Transparent")
        toggle(g2, "No Shadow", "Tell_NoShadow")
        toggle(g2, "Weird Material", "Tell_WeirdMaterial")
        toggle(g2, "Weird Color", "Tell_WeirdColor")
        toggle(g2, "Custom Face", "Tell_CustomFace")
        toggle(g2, "No Clothing", "Tell_NoClothing")

        groupTitle("TELL: VỊ TRÍ & HÀNH VI")
        local g3 = grid()
        toggle(g3, "Floating", "Tell_Floating")
        toggle(g3, "Anchored", "Tell_Anchored")
        toggle(g3, "Wrong Facing", "Tell_WrongFacing")
        toggle(g3, "Speed Abnormal", "Tell_SpeedAbnormal")
        toggle(g3, "Duplicate", "Tell_Duplicate")

        groupTitle("CHẾ ĐỘ")
        local g4 = grid()
        action(g4, "Bật tất cả Tell", function()
            for k in pairs(S) do
                if type(k) == "string" and k:sub(1, 5) == "Tell_" then S[k] = true end
            end
            syncToggles()
            toast("Detect", "Đã bật hết Tell", C.Green)
        end, C.Green)
        action(g4, "Chỉ Tell chắc chắn", function()
            -- Tắt các tell dễ false positive
            S.Tell_Duplicate = false
            S.Tell_NoClothing = false
            S.Tell_SpeedAbnormal = false
            syncToggles()
            toast("Detect", "Chỉ giữ Tell chắc chắn", C.Gold)
        end, C.Gold)

    elseif tab == "AIM" then
        groupTitle("AIM LOCK")
        local g = grid()
        toggle(g, "Aim Lock Anomaly", "AimLock")
        toggle(g, "Auto Shoot", "AutoShoot")
        choices("FOV", {80, 150, 220, 360}, "AimFOV")
        choices("TẦM AIM", {150, 300, 500}, "AimMaxDist")

        groupTitle("AIM SMOOTH")
        settingsChoices("SMOOTH", {"0.15", "0.25", "0.35", "0.5"}, tostring(S.AimSmooth), function(val)
            S.AimSmooth = tonumber(val) or 0.35
            toast("Aim", "Smooth: " .. val, C.Accent)
        end)

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Snap ngay tới Anomaly", function()
            local t = findNearestAnomaly()
            if t then
                local cam = Workspace.CurrentCamera
                if cam then
                    cam.CFrame = CFrame.new(cam.CFrame.Position, t.root.Position + Vector3.new(0, 0.8, 0))
                end
                toast("Aim", "Đã snap tới " .. t.name, C.Green)
            else
                toast("Aim", "Không có Anomaly trong FOV", C.Red)
            end
        end, C.Green)
        action(g2, "Bắn Anomaly gần nhất", function()
            local t = findNearestAnomaly()
            if t then
                local char = getChar()
                local tool = char and char:FindFirstChildOfClass("Tool")
                if tool then
                    pcall(function() tool:Activate() end)
                    simulateClick()
                    toast("Shoot", "Đã bắn " .. t.name, C.Red)
                else
                    toast("Shoot", "Không có vũ khí", C.Red)
                end
            else
                toast("Shoot", "Không có Anomaly", C.Red)
            end
        end, C.Red)

    elseif tab == "AUTO" then
        groupTitle("TỰ ĐỘNG")
        local g = grid()
        toggle(g, "Auto Scan", "AutoScan")
        toggle(g, "Auto Queue / Chơi lại", "AutoQueue")
        toggle(g, "Auto Report", "AutoReport")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "📡 Scan ngay", function()
            local n = clickButtonByKeywords({"scan", "ping", "quét", "quet", "check", "detect"})
            toast("Scan", n > 0 and ("Đã bấm " .. n .. " nút") or "Không thấy nút", n > 0 and C.Accent or C.Red)
        end, C.Accent)
        action(g2, "▶ Queue ngay", function()
            local n = clickButtonByKeywords({"ready", "queue", "start", "play"})
            toast("Queue", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Accent or C.Red)
        end, C.Accent)
        action(g2, "🚨 Report ngay", function()
            local n = clickButtonByKeywords({"report", "báo cáo", "bao cao", "accuse", "vote"})
            toast("Report", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Gold or C.Red)
        end, C.Gold)

    elseif tab == "DEBUG" then
        groupTitle("ANOMALY HIỆN TẠI")
        local info = Instance.new("TextLabel", Body)
        info.Size = UDim2.new(1, 0, 0, 20)
        info.BackgroundColor3 = C.Card; info.BackgroundTransparency = 0.1
        info.TextColor3 = C.Accent; info.Font = getFonts().Bold
        info.TextSize = 9; info.TextXAlignment = Enum.TextXAlignment.Left
        info.Text = "  Đang quét... (chờ 1s)"
        corner(info, 6)

        local sc = Instance.new("ScrollingFrame", Body)
        sc.Size = UDim2.new(1, 0, 0, 160)
        sc.BackgroundColor3 = C.Card; sc.BackgroundTransparency = 0.1
        sc.BorderSizePixel = 0; sc.ScrollBarThickness = 2
        sc.Active = true; sc.ScrollingEnabled = true
        sc.ScrollingDirection = Enum.ScrollingDirection.Y
        sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
        sc.CanvasSize = UDim2.new()
        corner(sc, 8); stroke(sc, C.Border, 1, 0.4)
        local list = Instance.new("UIListLayout", sc); list.Padding = UDim.new(0, 2)
        local pad = Instance.new("UIPadding", sc); pad.PaddingLeft = UDim.new(0, 5); pad.PaddingTop = UDim.new(0, 3)

        local refreshDebug
        refreshDebug = function()
            if not sc or not sc.Parent then return end
            for _, ch in ipairs(sc:GetChildren()) do
                if ch:IsA("TextLabel") then ch:Destroy() end
            end
            local anomalyCount = 0
            local total = 0
            for model, info2 in pairs(entities) do
                total += 1
                if info2.analysis and info2.analysis.isAnomaly then anomalyCount += 1 end
                local lbl = Instance.new("TextLabel", sc)
                lbl.Size = UDim2.new(1, -4, 0, 30)
                lbl.BackgroundTransparency = 1
                local isAn = info2.analysis and info2.analysis.isAnomaly
                local tags = {}
                if info2.analysis then
                    for _, t in ipairs(info2.analysis.tells) do
                        table.insert(tags, t.name)
                    end
                end
                local tagStr = #tags > 0 and (" [" .. table.concat(tags, ",") .. "]") or ""
                lbl.Text = string.format("%s • %s%s", info2.name, isAn and "ANOMALY" or "OK", tagStr)
                lbl.TextColor3 = isAn and C.Red or C.Green
                lbl.Font = getFonts().Body
                lbl.TextSize = 8
                lbl.TextXAlignment = Enum.TextXAlignment.Left
                lbl.TextWrapped = true
            end
            info.Text = string.format("  Entities: %d • Anomaly: %d", total, anomalyCount)
            CounterBadge.Text = "ANOMALY: " .. anomalyCount
            CounterBadge.TextColor3 = anomalyCount > 0 and C.Red or C.Green
        end
        refreshDebug()

        groupTitle("THAO TÁC")
        local g3 = grid()
        action(g3, "Force refresh", function()
            lastEntityScan = 0
            refreshEntityList(); analyzeAllEntities(); refreshDebug()
            toast("Debug", "Đã refresh", C.Accent)
        end, C.Accent)

        local loopId = 0
        task.spawn(function()
            while not UNLOADED and currentTab == "DEBUG" and sc.Parent do
                task.wait(1.0)
                if UNLOADED or currentTab ~= "DEBUG" or not sc.Parent then break end
                refreshDebug()
            end
        end)

    elseif tab == "SETTINGS" then
        groupTitle("GIAO DIỆN")
        settingsChoices("CỠ", {"Nhỏ", "Vừa", "Lớn"}, UI_CFG.ScaleMode, function(val)
            UI_CFG.ScaleMode = val; updateScale()
            toast("UI", "Cỡ: " .. val, C.Accent)
        end)

        settingsChoices("MÀU", {"Cyan", "Purple", "Green", "Gold", "Red"}, UI_CFG.ThemeName, function(val)
            UI_CFG.ThemeName = val
            C.Accent = THEMES[val] or THEMES.Red
            C.Accent2 = THEMES[val] or THEMES.Purple
            local ws = Window:FindFirstChildOfClass("UIStroke"); if ws then ws.Color = C.Accent end
            TweenService:Create(ActiveIndicator, TweenInfo.new(0.2), {BackgroundColor3 = C.Accent}):Play()
            TweenService:Create(CounterBadge, TweenInfo.new(0.2), {TextColor3 = C.Accent}):Play()
            toast("UI", "Màu: " .. val, C.Accent)
        end)

        settingsChoices("GLASS", {"Đậm", "Kính", "Mờ"}, UI_CFG.GlassMode, function(val)
            UI_CFG.GlassMode = val
            local g = getGlassTransparency()
            Top.BackgroundTransparency = g
            Sidebar.BackgroundTransparency = g
            Bottom.BackgroundTransparency = g
            Right.BackgroundTransparency = g + 0.05
        end)

        settingsChoices("FONT", {"Gotham", "Fredoka", "Code"}, UI_CFG.FontMode, function(val)
            UI_CFG.FontMode = val
            Title.Font = getFonts().Title
            SubTitle.Font = getFonts().Body
            CounterBadge.Font = getFonts().Bold
            toast("UI", "Font: " .. val, C.Accent)
        end)

        local gSw = grid()
        toggle(gSw, "Banner nền", "ShowBanner", function(v)
            UI_CFG.ShowBanner = v; Banner.Visible = v
        end)
        toggle(gSw, "Avatar", "ShowAvatar", function(v)
            UI_CFG.ShowAvatar = v; Avatar.Visible = v
        end)

        groupTitle("PHÍM TẮT")
        settingsChoices("TOGGLE", {"RightShift", "F2", "LeftCtrl"}, UI_CFG.ToggleKey, function(val)
            UI_CFG.ToggleKey = val
            toast("UI", "Phím: " .. val, C.Accent)
        end)

        groupTitle("CONFIG")
        local gC = grid()
        action(gC, "Lưu config", function() saveConfig() end, C.Green)
        action(gC, "Tải config", function()
            if loadConfig() then syncToggles(); toast("Config", "Đã tải", C.Accent)
            else toast("Config", "Chưa có file", C.Red) end
        end, C.Accent)

        action(gC, "Bật debug log", function()
            _G.FTA_DEBUG = true
            toast("Debug", "Debug log ON (F9 xem console)", C.Gold)
        end, C.Gold)
        action(gC, "Gỡ Hub", function()
            if type(_G.FTA_Unload) == "function" then _G.FTA_Unload() end
        end, C.Red)
    end
end

for i, t in ipairs(tabs) do
    local b = Instance.new("TextButton", Sidebar)
    b.Size = UDim2.new(1, 0, 0, 27)
    b.BackgroundColor3 = C.Sidebar
    b.Text = t.label
    b.TextColor3 = C.SubText
    b.TextSize = 8
    b.Font = getFonts().Bold
    b.LayoutOrder = i
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 6)
    sideButtons[t.key] = b
    b.MouseButton1Click:Connect(function() renderTab(t.key) end)
end

-- Bottom quick buttons
local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(50, 20)
    b.BackgroundColor3 = C.Card
    b.BackgroundTransparency = 0.1
    b.Text = text
    b.TextColor3 = C.Accent
    b.TextSize = 8
    b.Font = getFonts().Bold
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 10); stroke(b, C.Accent, 1, 0.5)
    b.MouseButton1Click:Connect(function() if cb then pcall(cb) end end)
end

quickButton("ESP", function()
    S.ESP_Passengers = not S.ESP_Passengers
    S.ESP_Anomaly = S.ESP_Passengers
    if not S.ESP_Passengers then clearESP() end
    syncToggles()
    toast("ESP", S.ESP_Passengers and "Bật" or "Tắt", S.ESP_Passengers and C.Accent or C.SubText)
end)
quickButton("AIM", function()
    S.AimLock = not S.AimLock
    syncToggles()
    toast("Aim", S.AimLock and "Bật" or "Tắt", S.AimLock and C.Red or C.SubText)
end)
quickButton("SCAN", function()
    local n = clickButtonByKeywords({"scan", "ping", "quét", "quet"})
    toast("Scan", n > 0 and "Đã bấm" or "Không thấy", n > 0 and C.Accent or C.Red)
end)
quickButton("SHOOT", function()
    local t = findNearestAnomaly()
    if t then
        local char = getChar()
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then pcall(function() tool:Activate() end); simulateClick(); toast("Shoot", "Đã bắn " .. t.name, C.Red)
        else toast("Shoot", "Không có vũ khí", C.Red) end
    else toast("Shoot", "Không có Anomaly", C.Red) end
end)

--==================================================
-- OPEN / CLOSE
--==================================================
local function setWindowOpen(open)
    UI_OPEN = open
    if open then
        Window.Visible = true
        Window.Size = UDim2.fromOffset(0, 0)
        TweenService:Create(Window, TweenInfo.new(0.22, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(480, 320)}):Play()
        FAB.Text = "−"; FAB.TextColor3 = C.Accent2
    else
        TweenService:Create(Window, TweenInfo.new(0.16), {Size = UDim2.fromOffset(0, 0)}):Play()
        task.delay(0.17, function() if not UI_OPEN then Window.Visible = false end end)
        FAB.Text = "👁"; FAB.TextColor3 = C.Accent
    end
end

FAB.MouseButton1Click:Connect(function()
    setWindowOpen(not UI_OPEN)
end)

Power.MouseButton1Click:Connect(function()
    setWindowOpen(false)
    toast("UI", "Đã ẩn menu — bấm FAB để mở lại", C.Accent)
end)

track(UserInputService.InputBegan:Connect(function(input, processed)
    if processed or UNLOADED then return end
    local keyMap = {RightShift = Enum.KeyCode.RightShift, F2 = Enum.KeyCode.F2, LeftCtrl = Enum.KeyCode.LeftControl}
    if input.KeyCode == (keyMap[UI_CFG.ToggleKey] or Enum.KeyCode.RightShift) then
        setWindowOpen(not UI_OPEN)
    end
end))

--==================================================
-- UNLOAD
--==================================================
local function unloadHub()
    if UNLOADED then return end
    UNLOADED = true
    clearESP()
    for k, e in pairs(tracerLines) do
        if e.line then pcall(function() e.line:Remove() end) end
        tracerLines[k] = nil
    end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    _G.FTA_Unload = nil
    log("Đã gỡ Hub.")
end
_G.FTA_Unload = unloadHub

--==================================================
-- MAIN LOOP
--==================================================
local lastScanLogic = 0
local lastAnalyze = 0
local lastHud = 0

track(RunService.Heartbeat:Connect(function()
    if UNLOADED then return end
    local now = os.clock()

    -- Quét entity mỗi 1s
    refreshEntityList()

    -- Analyze mỗi 0.35s
    if now - lastAnalyze >= 0.35 then
        lastAnalyze = now
        analyzeAllEntities()
    end

    -- ESP + tracer mỗi frame
    updateESP()
    updateTracers()

    -- Aim/Shoot
    updateAimLock()

    -- Auto actions mỗi 0.25s
    if now - lastScanLogic >= 0.25 then
        lastScanLogic = now
        updateAutoActions()
    end

    -- HUD
    if now - lastHud >= 0.8 then
        lastHud = now
        local anCount = 0
        for _, info in pairs(entities) do
            if info.analysis and info.analysis.isAnomaly then anCount += 1 end
        end
        CounterBadge.Text = "ANOMALY: " .. anCount
        CounterBadge.TextColor3 = anCount > 0 and C.Red or C.Green
    end
end))

-- Anti-AFK
pcall(function()
    track(LP.Idled:Connect(function()
        if S.AntiAFK and not UNLOADED then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController(); vu:ClickButton2(Vector2.new())
        end
    end))
end)

-- PlayerRemoving
track(Players.PlayerRemoving:Connect(function(p)
    if p.Character then removeESP(p.Character) end
end))

--==================================================
-- INIT
--==================================================
loadConfig()
updateScale()
refreshEntityList()
analyzeAllEntities()
renderTab("ESP")

Window.Visible = false
FAB.Visible = true

task.spawn(function()
    task.wait(0.5)
    toast("FTA Hub v1.0", "Nhấn RightShift để mở menu", C.Accent)
    task.wait(1.0)
    toast("Detect Engine", "15 loại tell sẵn sàng", C.Green)
    task.wait(1.0)
    toast("Mẹo", "Vào tab DEBUG để xem chi tiết từng tell", C.Gold)
end)

log("Đã tải — 15 tells, ESP, Aim, Auto, UI MEGA KAMEREON style.")
