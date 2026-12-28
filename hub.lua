--[[
    FIND THE ANOMALY HUB v2.0 — FIX LAG + AIM + FALSE POSITIVE
    - Outlier Detection (so sánh đa số hành khách)
    - Tối ưu mobile, không quét Workspace toàn bộ
    - AimLock có Raycast (không nhắm xuyên tường/ghế)
    - Auto bấm nút "Lửa" / "Bắn" trên UI game
    - Chỉ đánh dấu mục tiêu nghi ngờ nhất
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local GUI_NAME = "FTA_Hub_v2"
pcall(function() if type(_G.FTA_Unload) == "function" then _G.FTA_Unload() end end)
pcall(function() local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end end)

local C = {
    Bg = Color3.fromRGB(12, 14, 22),
    Panel = Color3.fromRGB(17, 20, 32),
    Card = Color3.fromRGB(25, 29, 45),
    Sidebar = Color3.fromRGB(15, 18, 28),
    Border = Color3.fromRGB(42, 50, 74),
    Accent = Color3.fromRGB(239, 68, 68),
    Green = Color3.fromRGB(34, 197, 94),
    Gold = Color3.fromRGB(250, 204, 21),
    Orange = Color3.fromRGB(255, 140, 0),
    Red = Color3.fromRGB(239, 68, 68),
    Yellow = Color3.fromRGB(250, 204, 21),
    Text = Color3.fromRGB(241, 245, 249),
    SubText = Color3.fromRGB(148, 163, 184),
}

local S = {
    ESP_Mode = "NghiNgo", -- "Tat" | "TatCa" | "NghiNgo"
    ESP_Dist = true,
    ESP_MaxDist = 220,
    AimLock = false,
    AutoShoot = false,
    AimFOV = 120,
    AimSmooth = 0.22,
    AutoScan = false,
    AntiAFK = true,
    MinScore = 1.2, -- Ngưỡng outlier
}

local UNLOADED, UI_OPEN = false, false
local connections = {}
local function track(c) table.insert(connections, c); return c end

local function getChar() return LP.Character end
local function getHum() local c = getChar(); return c and c:FindFirstChildOfClass("Humanoid") end
local function getHRP() local c = getChar(); return c and c:FindFirstChild("HumanoidRootPart") end

--==================================================
-- ENTITY SCAN (TỐI ƯU - KHÔNG QUÉT TOÀN WORKSPACE)
--==================================================
local entities = {}
local lastEntityScan = 0

local function makeEntity(model)
    if not model or model == LP.Character then return nil end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return nil end
    local root = model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Torso")
    if not root then return nil end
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

local function refreshEntities()
    local now = os.clock()
    if now - lastEntityScan < 1.5 then return end
    lastEntityScan = now

    local list = {}
    -- 1. Players
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            local e = makeEntity(pl.Character)
            if e then list[pl.Character] = e end
        end
    end

    -- 2. Chỉ tìm Model con cấp 1-2 trong Workspace (KHÔNG GetDescendants toàn bộ)
    local myRoot = getHRP()
    local myPos = myRoot and myRoot.Position or Vector3.zero
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj:IsA("Model") then
            local e = makeEntity(obj)
            if e and not list[obj] then
                if myRoot == nil or (e.root.Position - myPos).Magnitude <= 300 then
                    list[obj] = e
                end
            end
        elseif obj:IsA("Folder") then
            for _, child in ipairs(obj:GetChildren()) do
                if child:IsA("Model") then
                    local e = makeEntity(child)
                    if e and not list[child] then
                        if myRoot == nil or (e.root.Position - myPos).Magnitude <= 300 then
                            list[child] = e
                        end
                    end
                end
            end
        end
    end
    entities = list
end

--==================================================
-- OUTLIER DETECTOR (SO SÁNH ĐA SỐ)
--==================================================
local partCache = {} -- [model] = {parts, sig}

local function buildSignature(model)
    local sig = {
        headSize = 2,
        height = 5,
        faceTex = "",
        shirtId = "",
        pantsId = "",
        bodyColor = Color3.fromRGB(255, 255, 0),
        shadowRatio = 1,
        transAvg = 0,
        partCount = 0,
        isSit = false,
        headCount = 1,
        armCount = 2,
        legCount = 2,
        hasHighlight = false,
        scale = 1,
    }
    local parts = {}
    local head, hrp
    for _, d in ipairs(model:GetDescendants()) do
        if d:IsA("BasePart") then
            table.insert(parts, d)
            if d.Name == "Head" and not head then head = d end
            if d.Name == "HumanoidRootPart" then hrp = d end
        end
        if d:IsA("Highlight") and d.Enabled then sig.hasHighlight = true end
    end
    if not head then return sig, parts end

    sig.headSize = head.Size.Magnitude
    sig.headCount = 0
    sig.armCount = 0
    sig.legCount = 0

    local transSum, shadowSum, partSum = 0, 0, 0
    for _, p in ipairs(parts) do
        local n = p.Name
        if n == "Head" then sig.headCount += 1
        elseif n:find("Arm") or n:find("Hand") then sig.armCount += 1
        elseif n:find("Leg") or n:find("Foot") then sig.legCount += 1 end
        if p.Size.Magnitude > 2 then
            transSum += p.Transparency
            if p.CastShadow then shadowSum += 1 end
            partSum += 1
        end
    end
    sig.partCount = partSum
    if partSum > 0 then
        sig.transAvg = transSum / partSum
        sig.shadowRatio = shadowSum / partSum
    end

    -- Face
    local face = head:FindFirstChildOfClass("Decal")
    if face then sig.faceTex = face.Texture end

    -- Shirt/Pants
    local shirt = model:FindFirstChild("Shirt")
    if shirt and shirt:IsA("Shirt") then sig.shirtId = shirt.ShirtTemplate end
    local pants = model:FindFirstChild("Pants")
    if pants and pants:IsA("Pants") then sig.pantsId = pants.PantsTemplate end

    -- Màu da (lấy từ Head hoặc tay)
    local skin = head
    for _, p in ipairs(parts) do
        if p.Name:find("Arm") and not p:FindFirstChildOfClass("SpecialMesh") then
            skin = p; break
        end
    end
    if skin then sig.bodyColor = skin.Color end

    -- Height
    if hrp then
        local topY, botY = -math.huge, math.huge
        for _, p in ipairs(parts) do
            local y = p.Position.Y
            if y > topY then topY = y end
            if y < botY then botY = y end
        end
        sig.height = topY - botY
    end

    -- Tư thế ngồi
    local h = model:FindFirstChildOfClass("Humanoid")
    sig.isSit = h and h.Sit or false

    -- Scale
    local sc = model:FindFirstChild("Humanoid") and model.Humanoid:FindFirstChild("BodyHeightScale")
    if sc then sig.scale = sc.Value end

    return sig, parts
end

local function modeOf(list)
    local counts = {}
    local best, bestCount = nil, 0
    for _, v in ipairs(list) do
        local key = tostring(v)
        counts[key] = (counts[key] or 0) + 1
        if counts[key] > bestCount then best = v; bestCount = counts[key] end
    end
    return best
end

local function diffScore(sig, modeSig)
    local score = 0
    if sig.faceTex ~= modeSig.faceTex then score += 2.0 end
    if sig.shirtId ~= modeSig.shirtId then score += 0.8 end
    if sig.pantsId ~= modeSig.pantsId then score += 0.8 end
    if math.abs(sig.headSize - modeSig.headSize) > 0.6 then score += 1.5 end
    if math.abs(sig.height - modeSig.height) > 1.5 then score += 1.2 end
    if sig.shadowRatio < 0.4 and modeSig.shadowRatio > 0.7 then score += 1.5 end
    if sig.transAvg > 0.35 and modeSig.transAvg < 0.1 then score += 2.0 end
    if sig.headCount ~= modeSig.headCount then score += 2.0 end
    if math.abs(sig.armCount - modeSig.armCount) >= 2 then score += 2.0 end
    if math.abs(sig.legCount - modeSig.legCount) >= 2 then score += 2.0 end
    if sig.hasHighlight then score += 2.5 end
    if sig.isSit ~= modeSig.isSit then score += 0.8 end
    return score
end

local function analyzeAll()
    -- Build signatures
    local sigList = {}
    for model, info in pairs(entities) do
        if not partCache[model] or os.clock() - partCache[model].t > 4 then
            local sig, parts = buildSignature(model)
            partCache[model] = { sig = sig, parts = parts, t = os.clock() }
        end
        local sig = partCache[model].sig
        info.sig = sig
        table.insert(sigList, sig)
    end
    if #sigList == 0 then return end

    -- Mode của từng thuộc tính
    local modeSig = {}
    local function collect(fn) local t = {}; for _, s in ipairs(sigList) do table.insert(t, fn(s)) end; return t end
    modeSig.faceTex = modeOf(collect(function(s) return s.faceTex end))
    modeSig.shirtId = modeOf(collect(function(s) return s.shirtId end))
    modeSig.pantsId = modeOf(collect(function(s) return s.pantsId end))
    modeSig.headSize = modeOf(collect(function(s) return math.floor(s.headSize * 10) / 10 end))
    modeSig.height = modeOf(collect(function(s) return math.floor(s.height * 2) / 2 end))
    modeSig.shadowRatio = modeOf(collect(function(s) return s.shadowRatio > 0.7 and 1 or 0 end))
    modeSig.transAvg = modeOf(collect(function(s) return s.transAvg > 0.35 and 1 or 0 end))
    modeSig.headCount = modeOf(collect(function(s) return s.headCount end))
    modeSig.armCount = modeOf(collect(function(s) return s.armCount end))
    modeSig.legCount = modeOf(collect(function(s) return s.legCount end))
    modeSig.isSit = modeOf(collect(function(s) return s.isSit end))

    -- Tính điểm
    for model, info in pairs(entities) do
        if info.sig then
            info.score = diffScore(info.sig, modeSig)
            info.isAnomaly = info.score >= S.MinScore
        end
    end
end

--==================================================
-- ESP (GỌN, KHÔNG ĐỎ TRÀN LAN)
--==================================================
local espCache = {}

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

local function updateESP()
    for m in pairs(espCache) do
        if not m.Parent or not entities[m] then removeESP(m) end
    end
    if S.ESP_Mode == "Tat" then
        if next(espCache) then clearESP() end
        return
    end
    local myRoot = getHRP()
    if not myRoot then return end
    local myPos = myRoot.Position

    for model, info in pairs(entities) do
        if info.root and info.sig then
            local show = false
            local color = C.Green
            if S.ESP_Mode == "TatCa" then
                show = true
                color = info.isAnomaly and C.Red or C.Green
            elseif S.ESP_Mode == "NghiNgo" then
                if info.isAnomaly then show = true; color = C.Red
                elseif info.score and info.score > 0.5 then show = true; color = C.Yellow
                else show = false end
            end

            local dist = (info.root.Position - myPos).Magnitude
            if dist > S.ESP_MaxDist then show = false end

            if show then
                local e = espCache[model]
                if not e then
                    local hl = Instance.new("Highlight")
                    hl.Adornee = model
                    hl.OutlineColor = Color3.new(1, 1, 1)
                    hl.FillTransparency = 0.55
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.Parent = model

                    local bb = Instance.new("BillboardGui")
                    bb.Adornee = info.root
                    bb.Size = UDim2.fromOffset(150, 26)
                    bb.StudsOffset = Vector3.new(0, 3.2, 0)
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = S.ESP_MaxDist
                    bb.Parent = model

                    local lbl = Instance.new("TextLabel")
                    lbl.Size = UDim2.fromScale(1, 1)
                    lbl.BackgroundTransparency = 1
                    lbl.Font = Enum.Font.GothamBold
                    lbl.TextSize = 10
                    lbl.TextStrokeTransparency = 0.2
                    lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
                    lbl.Parent = bb

                    e = { Highlight = hl, Billboard = bb, Label = lbl }
                    espCache[model] = e
                end
                e.Highlight.FillColor = color
                e.Label.TextColor3 = color
                local distStr = S.ESP_Dist and string.format(" [%dm]", math.floor(dist)) or ""
                local tag = info.isAnomaly and "⚠ NGHI NGỜ" or "?"
                if S.ESP_Mode == "TatCa" then
                    tag = info.isAnomaly and "⚠ ANOMALY" or "OK"
                end
                e.Label.Text = string.format("%s • %s%s\nScore: %.1f", tag, info.name, distStr, info.score or 0)
            else
                removeESP(model)
            end
        end
    end
end

--==================================================
-- RAYCAST (LINE OF SIGHT)
--==================================================
local function hasLineOfSight(fromPos, targetInfo)
    local cam = Workspace.CurrentCamera
    if not cam then return false end
    local origin = cam.CFrame.Position
    local dir = targetInfo.root.Position - origin
    local dist = dir.Magnitude
    if dist < 1 then return true end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local exclude = {}
    if getChar() then table.insert(exclude, getChar()) end
    table.insert(exclude, targetInfo.model)
    params.FilterDescendantsInstances = exclude
    params.IgnoreWater = true

    local result = Workspace:Raycast(origin, dir.Unit * (dist - 0.5), params)
    return result == nil
end

--==================================================
-- AIM / SHOOT
--==================================================
local function findBestTarget()
    local myRoot = getHRP()
    local cam = Workspace.CurrentCamera
    if not myRoot or not cam then return nil end

    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local best, bestScore = nil, math.huge

    for model, info in pairs(entities) do
        if info.isAnomaly and info.root and info.hum.Health > 0 then
            local dist = (info.root.Position - myRoot.Position).Magnitude
            if dist <= 250 and hasLineOfSight(cam.CFrame.Position, info) then
                local sp, onScreen = cam:WorldToViewportPoint(info.root.Position)
                if onScreen and sp.Z > 0 then
                    local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if sd <= S.AimFOV then
                        -- Ưu tiên người có score cao + gần tâm
                        local combined = sd + (info.score or 0) * -10
                        if combined < bestScore then
                            bestScore = combined
                            best = info
                        end
                    end
                end
            end
        end
    end
    return best
end

local function clickFireButton()
    -- Tìm nút "Lửa" / "Bắn" / "Fire" trong UI game
    local clicked = false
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
                local n = obj.Name:lower()
                if txt:find("lửa") or txt:find("bắn") or txt:find("fire") or txt:find("shoot")
                   or n:find("fire") or n:find("shoot") or n:find("attack") then
                    pcall(function()
                        if type(firesignal) == "function" then
                            firesignal(obj.MouseButton1Click)
                            firesignal(obj.MouseButton1Down)
                        end
                        obj:Activate()
                    end)
                    clicked = true
                    break
                end
            end
        end
    end)
    if not clicked then
        pcall(function()
            if type(mouse1click) == "function" then mouse1click() end
        end)
    end
    return clicked
end

local lastShot = 0
local function updateAim()
    if not S.AimLock and not S.AutoShoot then return end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local target = findBestTarget()
    if not target then return end

    if S.AimLock then
        local aimPos = target.root.Position + Vector3.new(0, 0.6, 0)
        cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, aimPos), S.AimSmooth)
    end

    if S.AutoShoot then
        local now = os.clock()
        if now - lastShot >= 0.35 then
            lastShot = now
            clickFireButton()
        end
    end
end

--==================================================
-- AUTO SCAN
--==================================================
local lastScan = 0
local function updateAutoScan()
    if not S.AutoScan then return end
    local now = os.clock()
    if now - lastScan < 3 then return end
    local hasAnomaly = false
    for _, info in pairs(entities) do
        if info.isAnomaly then hasAnomaly = true; break end
    end
    if not hasAnomaly then return end
    lastScan = now
    pcall(function()
        for _, obj in ipairs(PG:GetDescendants()) do
            if GUI and obj:IsDescendantOf(GUI) then continue end
            if obj:IsA("TextButton") then
                local t = obj.Text:lower()
                if t:find("quét") or t:find("scan") or t:find("máy quét") then
                    if type(firesignal) == "function" then firesignal(obj.MouseButton1Click) end
                    obj:Activate()
                    return
                end
            end
        end
    end)
end

--==================================================
-- UI (GỌN NHẸ, MEGA KAMEREON STYLE)
--==================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = GUI_NAME
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 99999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local function corner(o, r)
    local u = Instance.new("UICorner"); u.CornerRadius = UDim.new(0, r or 6); u.Parent = o; return u
end
local function stroke(o, color, thickness, trans)
    local s = Instance.new("UIStroke"); s.Color = color or C.Border; s.Thickness = thickness or 1
    s.Transparency = trans or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end

-- Toast
local ToastContainer = Instance.new("Frame")
ToastContainer.Size = UDim2.new(0, 260, 0, 0)
ToastContainer.Position = UDim2.new(0.5, -130, 0, 46)
ToastContainer.BackgroundTransparency = 1
ToastContainer.AutomaticSize = Enum.AutomaticSize.Y
ToastContainer.ZIndex = 199
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer); tcl.Padding = UDim.new(0, 4)

local function toast(title, msg, color)
    if UNLOADED then return end
    color = color or C.Accent
    local outer = Instance.new("Frame")
    outer.Size = UDim2.new(1, 0, 0, 40)
    outer.BackgroundTransparency = 1; outer.ClipsDescendants = true
    outer.Parent = ToastContainer

    local f = Instance.new("Frame", outer)
    f.Size = UDim2.new(1, -16, 1, 0); f.Position = UDim2.new(0, 8, 0, 0)
    f.BackgroundColor3 = C.Panel; f.BackgroundTransparency = 0.06
    corner(f, 10); stroke(f, color, 1.2, 0.25)

    local bar = Instance.new("Frame", f)
    bar.Size = UDim2.new(0, 3, 1, -12); bar.Position = UDim2.new(0, 7, 0, 6)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0; corner(bar, 99)

    local t1 = Instance.new("TextLabel", f)
    t1.BackgroundTransparency = 1; t1.Position = UDim2.new(0, 16, 0, 4)
    t1.Size = UDim2.new(1, -20, 0, 16)
    t1.Text = title; t1.TextColor3 = C.Text; t1.Font = Enum.Font.GothamBold; t1.TextSize = 10
    t1.TextXAlignment = Enum.TextXAlignment.Left

    local t2 = Instance.new("TextLabel", f)
    t2.BackgroundTransparency = 1; t2.Position = UDim2.new(0, 16, 0, 19)
    t2.Size = UDim2.new(1, -20, 0, 14)
    t2.Text = msg; t2.TextColor3 = C.SubText; t2.Font = Enum.Font.Gotham; t2.TextSize = 9
    t2.TextXAlignment = Enum.TextXAlignment.Left

    f.Position = UDim2.new(0, 8, 0, -40)
    TweenService:Create(f, TweenInfo.new(0.2, Enum.EasingStyle.Back), {Position = UDim2.new(0, 8, 0, 0)}):Play()
    task.delay(2.4, function()
        if not f.Parent then return end
        TweenService:Create(f, TweenInfo.new(0.2), {Position = UDim2.new(0, 8, 0, 40), BackgroundTransparency = 1}):Play()
        task.wait(0.2); outer:Destroy()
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

-- Window
local Window = Instance.new("Frame", GUI)
Window.Name = "Main"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.new(0.5, 0, 0.48, 0)
Window.Size = UDim2.fromOffset(430, 290)
Window.BackgroundColor3 = C.Bg
Window.BackgroundTransparency = 0.04
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
corner(Window, 14); stroke(Window, C.Accent, 1.2, 0.25)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 38)
Top.BackgroundColor3 = C.Panel
Top.BackgroundTransparency = 0.08
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 14)
makeDraggable(Window, Top)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 260, 0, 20)
Title.Position = UDim2.fromOffset(12, 9)
Title.BackgroundTransparency = 1
Title.Text = "FIND THE ANOMALY • v2.0 (Anti-Lag)"
Title.TextColor3 = C.Text
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left

local CounterBadge = Instance.new("TextLabel", Top)
CounterBadge.Size = UDim2.fromOffset(110, 20)
CounterBadge.Position = UDim2.new(0, 285, 0.5, -10)
CounterBadge.BackgroundColor3 = C.Card
CounterBadge.TextColor3 = C.Red
CounterBadge.Text = "NGHI NGỜ: 0"
CounterBadge.Font = Enum.Font.GothamBold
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

local Body = Instance.new("ScrollingFrame", Window)
Body.Position = UDim2.fromOffset(8, 44)
Body.Size = UDim2.new(1, -16, 1, -52)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 3
Body.ScrollBarImageColor3 = C.Accent
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12
Body.Parent = Window
local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 6)

local function clearBody()
    for _, v in ipairs(Body:GetChildren()) do
        if v ~= bl then v:Destroy() end
    end
end

local function groupTitle(text)
    local t = Instance.new("TextLabel", Body)
    t.Size = UDim2.new(1, 0, 0, 18)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.Accent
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
    g.CellSize = UDim2.new(0.5, -4, 0, 32)
    g.CellPadding = UDim2.fromOffset(6, 6)
    return f
end

local toggleCallbacks = {}
local function syncToggles()
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end

local function toggle(parent, label, key, cb)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.fromScale(1, 1)
    card.BackgroundColor3 = C.Card
    card.BackgroundTransparency = 0.1
    card.BorderSizePixel = 0
    corner(card, 8)
    local st = stroke(card, C.Border, 1, 0.4)

    local txt = Instance.new("TextLabel", card)
    txt.Position = UDim2.new(0, 8, 0, 0)
    txt.Size = UDim2.new(1, -46, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = C.Text
    txt.Font = Enum.Font.GothamMedium
    txt.TextSize = 9
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.TextWrapped = true

    local tr = Instance.new("Frame", card)
    tr.Size = UDim2.fromOffset(34, 18)
    tr.Position = UDim2.new(1, -40, 0.5, -9)
    tr.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
    corner(tr, 9)

    local knob = Instance.new("Frame", tr)
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new(0, 2, 0.5, -7)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    corner(knob, 7)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1)
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local function readState() return S[key] or false end
    local on = readState()
    local function render(anim)
        local gt = on and C.Accent or Color3.fromRGB(45, 52, 75)
        local gk = on and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        local gs = on and C.Accent or C.Border
        if anim then
            TweenService:Create(tr, TweenInfo.new(0.18), {BackgroundColor3 = gt}):Play()
            TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {Position = gk}):Play()
            TweenService:Create(st, TweenInfo.new(0.18), {Color = gs}):Play()
        else
            tr.BackgroundColor3 = gt; knob.Position = gk; st.Color = gs
        end
    end
    render(false)
    toggleCallbacks[key] = function() on = readState(); render(true) end

    hit.MouseButton1Click:Connect(function()
        S[key] = not readState()
        on = S[key]; render(true)
        if cb then pcall(cb, S[key]) end
        on = readState(); render(true)
    end)
end

local function action(parent, label, cb, color)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.fromScale(1, 1)
    b.BackgroundColor3 = C.Card
    b.BackgroundTransparency = 0.1
    b.Text = label
    b.TextColor3 = color or C.Accent
    b.Font = Enum.Font.GothamBold
    b.TextSize = 9
    b.AutoButtonColor = false
    corner(b, 8); stroke(b, color or C.Border, 1, 0.4)
    b.MouseButton1Click:Connect(function() if cb then pcall(cb) end end)
end

local function choices(title, values, key, onPick)
    groupTitle(title)
    local f = Instance.new("Frame", Body)
    f.Size = UDim2.new(1, 0, 0, 26)
    f.BackgroundTransparency = 1
    local l = Instance.new("UIListLayout", f)
    l.FillDirection = Enum.FillDirection.Horizontal; l.Padding = UDim.new(0, 5)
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
        b.Size = UDim2.fromOffset(58, 22)
        b.BackgroundColor3 = C.Card
        b.Text = tostring(val)
        b.TextColor3 = C.Text
        b.Font = Enum.Font.GothamBold
        b.TextSize = 8
        b.AutoButtonColor = false
        corner(b, 6); stroke(b, C.Border, 1, 0.5)
        table.insert(btns, {Button = b, Value = val})
        b.MouseButton1Click:Connect(function()
            if onPick then onPick(val) else S[key] = val end
            refresh()
        end)
    end
    refresh()
end

local function renderTab(tab)
    if Body then Body.CanvasPosition = Vector2.new(0, 0) end
    clearBody()
    if tab == "ESP" then
        groupTitle("CHẾ ĐỘ ESP")
        choices("MODE", {"Tat", "NghiNgo", "TatCa"}, "ESP_Mode")
        local g = grid()
        toggle(g, "Hiện khoảng cách", "ESP_Dist")
        choices("TẦM", {120, 180, 250, 400}, "ESP_MaxDist")
        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Quét lại ngay", function() lastEntityScan = 0; refreshEntities(); analyzeAll(); toast("ESP", "Đã quét lại", C.Accent) end, C.Accent)
        action(g2, "Tắt ESP", function() S.ESP_Mode = "Tat"; clearESP(); toast("ESP", "Đã tắt", C.Red) end, C.Red)

    elseif tab == "AIM" then
        groupTitle("AIM & BẮN")
        local g = grid()
        toggle(g, "Aim Lock (có Raycast)", "AimLock")
        toggle(g, "Auto bấm nút Lửa", "AutoShoot")
        choices("FOV", {60, 100, 150, 220}, "AimFOV")
        groupTitle("NGƯỠNG NGHI NGỜ")
        choices("MIN SCORE", {0.8, 1.2, 1.8, 2.5}, "MinScore")
        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "🎯 Khóa mục tiêu tốt nhất", function()
            local t = findBestTarget()
            if t then
                local cam = Workspace.CurrentCamera
                if cam then cam.CFrame = CFrame.new(cam.CFrame.Position, t.root.Position + Vector3.new(0, 0.6, 0)) end
                toast("Aim", "Đã khóa " .. t.name, C.Green)
            else
                toast("Aim", "Không có mục tiêu hợp lệ", C.Red)
            end
        end, C.Green)
        action(g2, "🔥 Bấm nút Lửa ngay", function()
            local ok = clickFireButton()
            toast("Shoot", ok and "Đã bấm nút Lửa" or "Không thấy nút Lửa", ok and C.Red or C.Gold)
        end, C.Red)

    elseif tab == "AUTO" then
        groupTitle("TỰ ĐỘNG")
        local g = grid()
        toggle(g, "Auto Scan (Máy quét)", "AutoScan")
        toggle(g, "Anti AFK", "AntiAFK")
        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "📡 Quét ngay", function()
            local n = 0
            pcall(function()
                for _, obj in ipairs(PG:GetDescendants()) do
                    if GUI and obj:IsDescendantOf(GUI) then continue end
                    if obj:IsA("TextButton") then
                        local t = obj.Text:lower()
                        if t:find("quét") or t:find("scan") then
                            if type(firesignal) == "function" then firesignal(obj.MouseButton1Click) end
                            obj:Activate(); n += 1; break
                        end
                    end
                end
            end)
            toast("Scan", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Accent or C.Red)
        end, C.Accent)

    elseif tab == "DEBUG" then
        groupTitle("DANH SÁCH HÀNH KHÁCH")
        local sc = Instance.new("ScrollingFrame", Body)
        sc.Size = UDim2.new(1, 0, 0, 180)
        sc.BackgroundColor3 = C.Card; sc.BackgroundTransparency = 0.1
        sc.BorderSizePixel = 0; sc.ScrollBarThickness = 2
        sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
        sc.CanvasSize = UDim2.new()
        corner(sc, 8); stroke(sc, C.Border, 1, 0.4)
        local list = Instance.new("UIListLayout", sc); list.Padding = UDim.new(0, 2)
        local pad = Instance.new("UIPadding", sc); pad.PaddingLeft = UDim.new(0, 5); pad.PaddingTop = UDim.new(0, 3)

        local function fill()
            if not sc.Parent then return end
            for _, ch in ipairs(sc:GetChildren()) do
                if ch:IsA("TextLabel") then ch:Destroy() end
            end
            local count = 0
            for model, info in pairs(entities) do
                count += 1
                local lbl = Instance.new("TextLabel", sc)
                lbl.Size = UDim2.new(1, -4, 0, 26)
                lbl.BackgroundTransparency = 1
                local tag = info.isAnomaly and "⚠ NGHI" or "OK"
                lbl.Text = string.format("%s | %s | score=%.2f\nFace=%s", tag, info.name, info.score or 0,
                    (info.sig and info.sig.faceTex ~= "" and "custom" or "default"))
                lbl.TextColor3 = info.isAnomaly and C.Red or C.Green
                lbl.Font = Enum.Font.Gotham; lbl.TextSize = 8
                lbl.TextXAlignment = Enum.TextXAlignment.Left
                lbl.TextWrapped = true
            end
            CounterBadge.Text = "NGHI NGỜ: " .. count
        end
        fill()
        task.spawn(function()
            while not UNLOADED and sc.Parent do
                task.wait(1.2)
                if not sc.Parent then break end
                fill()
            end
        end)
    end
end

-- Tabs buttons
local tabDefs = {
    { key = "ESP", label = "🎯 ESP" },
    { key = "AIM", label = "🔫 AIM" },
    { key = "AUTO", label = "⚡ AUTO" },
    { key = "DEBUG", label = "📊 DEBUG" },
}
local tabBar = Instance.new("Frame", Body)
tabBar.Size = UDim2.new(1, 0, 0, 26)
tabBar.BackgroundTransparency = 1
tabBar.LayoutOrder = -1
local tbl = Instance.new("UIListLayout", tabBar)
tbl.FillDirection = Enum.FillDirection.Horizontal
tbl.Padding = UDim.new(0, 5)

local currentTab = "ESP"
local tabBtns = {}
local function selectTab(key)
    currentTab = key
    for k, b in pairs(tabBtns) do
        b.BackgroundColor3 = (k == key) and C.Accent or C.Card
        b.TextColor3 = (k == key) and C.Bg or C.Text
    end
    renderTab(key)
end
for _, t in ipairs(tabDefs) do
    local b = Instance.new("TextButton", tabBar)
    b.Size = UDim2.fromOffset(78, 24)
    b.BackgroundColor3 = C.Card
    b.Text = t.label
    b.TextColor3 = C.Text
    b.Font = Enum.Font.GothamBold
    b.TextSize = 9
    b.AutoButtonColor = false
    corner(b, 6)
    tabBtns[t.key] = b
    b.MouseButton1Click:Connect(function() selectTab(t.key) end)
end

-- FAB
local FAB = Instance.new("TextButton", GUI)
FAB.AnchorPoint = Vector2.new(1, 0)
FAB.Size = UDim2.fromOffset(44, 44)
FAB.Position = UDim2.new(1, -12, 0, 60)
FAB.BackgroundColor3 = C.Panel
FAB.BackgroundTransparency = 0.08
FAB.Text = "👁"
FAB.TextColor3 = C.Accent
FAB.TextSize = 20
FAB.AutoButtonColor = false
FAB.ZIndex = 100
corner(FAB, 22); stroke(FAB, C.Accent, 1.4, 0.2)
makeDraggable(FAB, FAB)

local function setOpen(open)
    UI_OPEN = open
    Window.Visible = open
    FAB.Text = open and "−" or "👁"
end

FAB.MouseButton1Click:Connect(function() setOpen(not UI_OPEN) end)
Power.MouseButton1Click:Connect(function() setOpen(false) end)

--==================================================
-- UNLOAD
--==================================================
local function unload()
    if UNLOADED then return end
    UNLOADED = true
    clearESP()
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    _G.FTA_Unload = nil
end
_G.FTA_Unload = unload

--==================================================
-- MAIN LOOPS (TỐI ƯU MOBILE)
--==================================================
local lastAnalyze, lastESP, lastHud = 0, 0, 0

track(RunService.Heartbeat:Connect(function()
    if UNLOADED then return end
    local now = os.clock()

    refreshEntities()

    if now - lastAnalyze >= 1.0 then
        lastAnalyze = now
        analyzeAll()
    end

    if now - lastESP >= 0.12 then
        lastESP = now
        updateESP()
    end

    updateAim()
    updateAutoScan()

    if now - lastHud >= 0.8 then
        lastHud = now
        local n = 0
        for _, info in pairs(entities) do
            if info.isAnomaly then n += 1 end
        end
        CounterBadge.Text = "NGHI NGỜ: " .. n
    end
end))

pcall(function()
    track(LP.Idled:Connect(function()
        if S.AntiAFK and not UNLOADED then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController(); vu:ClickButton2(Vector2.new())
        end
    end))
end)

track(Players.PlayerRemoving:Connect(function(p)
    if p.Character then removeESP(p.Character) end
end))

-- Init
refreshEntities()
analyzeAll()
selectTab("ESP")
setOpen(false)

task.spawn(function()
    task.wait(0.5)
    toast("FTA v2.0", "Đã sửa lag + aim + false positive", C.Accent)
    task.wait(1.0)
    toast("Mẹo", "Bật Aim Lock + Auto bấm nút Lửa", C.Gold)
end)
