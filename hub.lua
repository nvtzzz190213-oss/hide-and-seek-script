--[[
    PETAPETA AUTO HUB v1.1 FIXED
    Light UI | Mobile + PC | Tự động hóa game PETAPETA (Omochi_Studio)
    Fix lỗi không hiện menu + Tự quét đồ + Auto chơi + ESP + Cảnh báo
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local old = PG:FindFirstChild("PetapetaAutoGui")
if old then old:Destroy() end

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
    ESP_Monster = false,
    ESP_Key = false,
    ESP_Box = false,
    ESP_Safe = false,
    ESP_Doll = false,
    ESP_Door = false,
    ESP_Item = false,
    ESP_Distance = true,
    Alert = true,
    AlertDist = 45,

    -- Auto play
    AutoPlay = false,
    AutoKey = true,
    AutoPrompt = true,
    AutoEscape = false,

    -- Move
    WalkEnabled = false,
    WalkSpeed = 35,
    JumpEnabled = false,
    JumpPower = 80,
    InfiniteJump = false,
    Noclip = false,
    Godmode = false,

    -- Utility
    AntiAFK = true,
    AntiVoid = true,
    Fullbright = false,

    -- Logs
    Logs = {},
    OrigLight = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime
    }
}

local origCollide = {}
local espCache = {}
local found = {
    Monster = nil,
    Keys = {},
    Boxes = {},
    Safes = {},
    Dolls = {},
    Doors = {},
    Items = {}
}
local scanning = false
local lastScan = 0
local lastSafeCFrame = nil
local lastAuto = 0

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function log(msg)
    table.insert(S.Logs, 1, "• " .. msg)
    while #S.Logs > 8 do table.remove(S.Logs) end
end

local function refreshCollideCache()
    table.clear(origCollide)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            origCollide[p] = p.CanCollide
        end
    end
end

--==================================================
-- QUÉT ĐỐI TƯỢNG TRONG GAME (BẤT ĐỒNG BỘ)
--==================================================
local function lowerHas(str, list)
    local low = str:lower()
    for _, kw in ipairs(list) do
        if low == kw or low:find(kw, 1, true) then return true end
    end
    return false
end

local MONSTER_KW = {"petapeta","peta","monster","entity","ghost","chaser","killer","ai","enemy","quái"}
local KEY_KW     = {"key","chia","chìa","card","thẻ"}
local BOX_KW     = {"ofuda","box","hop","hòm","chest","bag","talisman","charm"}
local SAFE_KW    = {"safe","ket","két","locker","cabinet","tủ"}
local DOLL_KW    = {"doll","bup","búp","figure","statue"}
local DOOR_KW    = {"door","gate","exit","thoat","thoát","cua","cửa","elevator","portal"}
local ITEM_KW    = {"item","pickup","coin","zen","gem","reward","paper","note","clue","fuse","battery"}

local function scanWorld(force)
    if scanning then return end
    local now = os.clock()
    if not force and now - lastScan < 2.5 then return end
    lastScan = now
    scanning = true

    task.spawn(function()
        local kList, bList, sList, dList, drList, iList = {}, {}, {}, {}, {}, {}
        local mTarget = nil
        local count = 0
        local myChar = char()

        pcall(function()
            for _, obj in ipairs(Workspace:GetDescendants()) do
                count += 1
                if count % 350 == 0 then task.wait() end

                if obj:IsA("Model") then
                    if not mTarget and not (myChar and obj == myChar) then
                        if not Players:GetPlayerFromCharacter(obj) and lowerHas(obj.Name, MONSTER_KW) then
                            local r = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChildWhichIsA("BasePart")
                            if r then mTarget = obj end
                        end
                    end
                    if lowerHas(obj.Name, DOLL_KW) then
                        local r = obj:FindFirstChildWhichIsA("BasePart")
                        if r then table.insert(dList, obj) end
                    end
                elseif obj:IsA("BasePart") and obj.Transparency < 1 then
                    if not (myChar and obj:IsDescendantOf(myChar)) then
                        local n = obj.Name
                        if lowerHas(n, KEY_KW) then
                            table.insert(kList, obj)
                        elseif lowerHas(n, BOX_KW) then
                            table.insert(bList, obj)
                        elseif lowerHas(n, SAFE_KW) then
                            table.insert(sList, obj)
                        elseif lowerHas(n, DOOR_KW) then
                            table.insert(drList, obj)
                        elseif lowerHas(n, ITEM_KW) then
                            table.insert(iList, obj)
                        elseif obj:FindFirstChildOfClass("ProximityPrompt") or obj:FindFirstChildOfClass("ClickDetector") then
                            table.insert(iList, obj)
                        end
                    end
                end
            end
        end)

        found.Monster = mTarget
        found.Keys = kList
        found.Boxes = bList
        found.Safes = sList
        found.Dolls = dList
        found.Doors = drList
        found.Items = iList
        scanning = false
        log("Quét: " .. #kList .. " chìa | " .. #bList .. " hòm | " .. #sList .. " két | " .. #iList .. " item")
    end)
end

--==================================================
-- ESP
--==================================================
local function removeESP(ad)
    local e = espCache[ad]
    if e then
        if e.Highlight then e.Highlight:Destroy() end
        if e.Billboard then e.Billboard:Destroy() end
        espCache[ad] = nil
    end
end

local function clearESP()
    for ad in pairs(espCache) do removeESP(ad) end
end

local function addESP(ad, tag, color)
    if not ad or not ad.Parent or espCache[ad] then return end
    local hl = Instance.new("Highlight")
    hl.Adornee = ad
    hl.FillColor = color
    hl.OutlineColor = Color3.new(1,1,1)
    hl.FillTransparency = 0.5
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = ad

    local bb = Instance.new("BillboardGui")
    bb.Adornee = ad
    bb.Size = UDim2.fromOffset(130, 24)
    bb.StudsOffset = Vector3.new(0, 2.6, 0)
    bb.AlwaysOnTop = true
    bb.MaxDistance = 500
    bb.Parent = ad

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1,1)
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = color
    lbl.TextStrokeTransparency = 0.2
    lbl.TextStrokeColor3 = Color3.new(0,0,0)
    lbl.TextScaled = true
    lbl.Font = Enum.Font.GothamBold
    lbl.Text = tag
    lbl.Parent = bb

    espCache[ad] = {Highlight = hl, Billboard = bb, Label = lbl, Tag = tag}
end

local function getPos(ad)
    if ad:IsA("BasePart") then return ad.Position end
    if ad:IsA("Model") then
        local r = ad:FindFirstChild("HumanoidRootPart") or ad:FindFirstChildWhichIsA("BasePart")
        return r and r.Position
    end
    return nil
end

local function updateESP()
    for ad in pairs(espCache) do
        if not ad or not ad.Parent then removeESP(ad) end
    end

    if S.ESP_Monster and found.Monster then addESP(found.Monster, "PETAPETA", C.Red) end
    if S.ESP_Key then for _, o in ipairs(found.Keys) do addESP(o, "Chìa khóa", C.Gold) end end
    if S.ESP_Box then for _, o in ipairs(found.Boxes) do addESP(o, "Hòm/Ofuda", C.Teal) end end
    if S.ESP_Safe then for _, o in ipairs(found.Safes) do addESP(o, "Két sắt", C.Orange) end end
    if S.ESP_Doll then for _, o in ipairs(found.Dolls) do addESP(o, "Búp bê", C.Purple) end end
    if S.ESP_Door then for _, o in ipairs(found.Doors) do addESP(o, "Cửa/Thoát", C.Green) end end
    if S.ESP_Item then for _, o in ipairs(found.Items) do addESP(o, "Vật phẩm", Color3.fromRGB(0,220,255)) end end

    local myPos = hrp() and hrp().Position
    if myPos then
        for ad, e in pairs(espCache) do
            local pos = getPos(ad)
            if pos then
                local d = (pos - myPos).Magnitude
                e.Label.Text = S.ESP_Distance and (e.Tag .. " [" .. math.floor(d) .. "m]") or e.Tag
            end
        end
    end
end

--==================================================
-- TƯƠNG TÁC & AUTO PLAY
--==================================================
local function interactObject(obj)
    if not obj or not obj.Parent then return end
    local targetPart = obj:IsA("BasePart") and obj or obj:FindFirstChildWhichIsA("BasePart")
    if not targetPart then return end

    local root = hrp()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(targetPart.Position + Vector3.new(0, 2.5, 0))
    end

    local function triggerPrompt(inst)
        local p = inst:FindFirstChildOfClass("ProximityPrompt")
        if p then
            pcall(function()
                p.HoldDuration = 0
                p.MaxActivationDistance = 100
                p:InputHoldBegin()
                p:InputHoldEnd()
            end)
        end
        local cd = inst:FindFirstChildOfClass("ClickDetector")
        if cd then
            pcall(function()
                if fireclickdetector then fireclickdetector(cd) end
            end)
        end
    end

    triggerPrompt(obj)
    if obj:IsA("Model") then
        for _, ch in ipairs(obj:GetChildren()) do triggerPrompt(ch) end
    end
end

local function findNearestFromList(list)
    local root = hrp()
    if not root then return nil end
    local best, minD = nil, math.huge
    for _, obj in ipairs(list) do
        local pos = getPos(obj)
        if pos then
            local d = (pos - root.Position).Magnitude
            if d < minD then minD = d; best = obj end
        end
    end
    return best
end

local function runAutoPlay()
    if not S.AutoPlay then return end
    local root = hrp()
    if not root then return end

    -- Ưu tiên né quái nếu bật Auto Escape
    if S.AutoEscape and found.Monster then
        local mPos = getPos(found.Monster)
        if mPos and (mPos - root.Position).Magnitude < 28 then
            local dir = (root.Position - mPos)
            if dir.Magnitude < 1 then dir = Vector3.new(1,0,0) end
            root.CFrame = CFrame.new(root.Position + dir.Unit * 35 + Vector3.new(0, 4, 0))
            root.AssemblyLinearVelocity = Vector3.zero
            log("Auto Escape khỏi PETAPETA!")
            return
        end
    end

    local target = nil
    if S.AutoKey and #found.Keys > 0 then
        target = findNearestFromList(found.Keys)
    elseif #found.Boxes > 0 then
        target = findNearestFromList(found.Boxes)
    elseif #found.Safes > 0 then
        target = findNearestFromList(found.Safes)
    elseif #found.Items > 0 then
        target = findNearestFromList(found.Items)
    elseif #found.Dolls > 0 then
        target = findNearestFromList(found.Dolls)
    end

    if target then
        interactObject(target)
    end
end

--==================================================
-- DI CHUYỂN & NOCLIP
--==================================================
local function applyMove()
    local c = char()
    if not c then return end
    if next(origCollide) == nil then refreshCollideCache() end

    if S.Noclip then
        for part in pairs(origCollide) do
            if part and part.Parent and part.CanCollide then
                part.CanCollide = false
            end
        end
    else
        for part, orig in pairs(origCollide) do
            if part and part.Parent and part.CanCollide ~= orig then
                part.CanCollide = orig
            end
        end
    end

    local h = hum()
    if h then
        if S.WalkEnabled then h.WalkSpeed = S.WalkSpeed end
        if S.JumpEnabled then
            h.UseJumpPower = true
            h.JumpPower = S.JumpPower
        end
        if S.Godmode then
            if h.MaxHealth < 100000 then h.MaxHealth = 100000 end
            if h.Health < h.MaxHealth then h.Health = h.MaxHealth end
        end
    end
end

--==================================================
-- GIAO DIỆN LIGHT UI CHUẨN
--==================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = "PetapetaAutoGui"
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

-- Kéo thả
local dragState = nil
local function makeDraggable(frame, handle)
    handle.Active = true
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and input.Target ~= handle then
                if input.Target:IsA("TextButton") or input.Target:IsA("ImageButton") or input.Target:IsA("TextBox") then
                    return
                end
            end
            dragState = {frame = frame, startPos = frame.Position, startInput = input.Position}
        end
    end)
end
UserInputService.InputChanged:Connect(function(input)
    if not dragState then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        local d = input.Position - dragState.startInput
        dragState.frame.Position = UDim2.new(
            dragState.startPos.X.Scale, dragState.startPos.X.Offset + d.X,
            dragState.startPos.Y.Scale, dragState.startPos.Y.Offset + d.Y
        )
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if dragState and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        dragState = nil
    end
end)

-- Cửa sổ chính
local Window = Instance.new("Frame", GUI)
Window.Size = UDim2.fromOffset(520, 280)
Window.Position = UDim2.new(0.5, -260, 0.5, -140)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
corner(Window, 10)
stroke(Window, C.Border, 1.5)

-- Nút đóng/mở hình chữ nhật ngang
local ToggleBar = Instance.new("TextButton", GUI)
ToggleBar.Size = UDim2.fromOffset(136, 34)
ToggleBar.Position = UDim2.new(0, 10, 0, 62)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ PETAPETA HUB"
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
    Window.Visible = uiOpen
    ToggleBar.Text = uiOpen and "☰ PETAPETA HUB" or "☰ MỞ MENU"
    ToggleBar.BackgroundColor3 = uiOpen and C.White or C.TealLight
    ToggleBar.TextColor3 = uiOpen and C.TextDark or C.Teal
end

local tbDrag, tbMoved = nil, false
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false
        tbDrag = {startPos = ToggleBar.Position, startInput = input.Position}
    end
end)
UserInputService.InputChanged:Connect(function(input)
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
end)
UserInputService.InputEnded:Connect(function(input)
    if tbDrag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
        local moved = tbMoved
        tbDrag = nil; tbMoved = false
        if not moved then toggleMenu() end
    end
end)
ToggleBar.MouseButton1Click:Connect(toggleMenu)

-- TopBar
local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 30)
Top.BackgroundColor3 = C.White
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
corner(Top, 10)
makeDraggable(Window, Top)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(1, -65, 1, 0)
Title.Position = UDim2.fromOffset(30, 0)
Title.BackgroundTransparency = 1
Title.Text = "PETAPETA AUTO • v1.1"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 11
Title.Active = false

local Logo = Instance.new("Frame", Top)
Logo.Size = UDim2.fromOffset(16, 16)
Logo.Position = UDim2.new(0, 8, 0.5, -8)
Logo.BackgroundColor3 = C.Teal
Logo.Active = false
corner(Logo, 20)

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

-- Sidebar
local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.fromOffset(0, 30)
Sidebar.Size = UDim2.fromOffset(88, 222)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 0
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 3); sl.SortOrder = Enum.SortOrder.LayoutOrder
local sp = Instance.new("UIPadding", Sidebar); sp.PaddingTop = UDim.new(0, 5); sp.PaddingLeft = UDim.new(0, 3); sp.PaddingRight = UDim.new(0, 3)

-- Right Body
local Right = Instance.new("Frame", Window)
Right.Position = UDim2.fromOffset(88, 30)
Right.Size = UDim2.new(1, -88, 1, -60)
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

-- Bottom Bar
local Bottom = Instance.new("Frame", Window)
Bottom.Position = UDim2.new(0, 88, 1, -28)
Bottom.Size = UDim2.new(1, -88, 0, 28)
Bottom.BackgroundColor3 = C.Bg
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
local btl = Instance.new("UIListLayout", Bottom)
btl.FillDirection = Enum.FillDirection.Horizontal
btl.HorizontalAlignment = Enum.HorizontalAlignment.Center
btl.VerticalAlignment = Enum.VerticalAlignment.Center
btl.Padding = UDim.new(0, 4)

-- Builders
local toggleCallbacks = {}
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
        b.Size = UDim2.fromOffset(44, 22)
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

--==================================================
-- CÁC TAB MENU
--==================================================
local sideButtons = {}

local function renderTab(tab)
    clearBody()
    for name, b in pairs(sideButtons) do
        local act = (name == tab)
        b.BackgroundColor3 = act and C.Teal or C.Sidebar
        b.TextColor3 = act and C.White or C.TextDark
    end

    if tab == "ESP" then
        groupTitle("HIỂN THỊ QUA TƯỜNG")
        local g = grid()
        toggle(g, "ESP PETAPETA (Quái)", "ESP_Monster")
        toggle(g, "ESP Chìa khóa", "ESP_Key")
        toggle(g, "ESP Hòm / Ofuda", "ESP_Box")
        toggle(g, "ESP Két sắt", "ESP_Safe")
        toggle(g, "ESP Búp bê", "ESP_Doll")
        toggle(g, "ESP Cửa / Lối thoát", "ESP_Door")
        toggle(g, "ESP Vật phẩm / Prompt", "ESP_Item")
        toggle(g, "Hiện khoảng cách [m]", "ESP_Distance")
        toggle(g, "Cảnh báo quái gần", "Alert")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Quét lại Map ngay", function()
            scanWorld(true)
        end, C.Teal)
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP_Monster = false; S.ESP_Key = false; S.ESP_Box = false
            S.ESP_Safe = false; S.ESP_Doll = false; S.ESP_Door = false; S.ESP_Item = false
            clearESP()
            for _, r in pairs(toggleCallbacks) do pcall(r) end
            log("Đã tắt toàn bộ ESP")
        end, C.Red)

    elseif tab == "TỰ ĐỘNG" then
        groupTitle("TỰ CHƠI GAME PETAPETA")
        local g = grid()
        toggle(g, "Bật Auto Chơi (Tele + Nhặt đồ)", "AutoPlay", function(v)
            if v then scanWorld(true); log("Bắt đầu Auto Play") end
        end)
        toggle(g, "Ưu tiên nhặt Chìa khóa", "AutoKey")
        toggle(g, "Tự kích hoạt Prompt / Hòm", "AutoPrompt")
        toggle(g, "Auto Escape khỏi Quái", "AutoEscape")
        action(g, "Chạy Auto 1 lần", function()
            scanWorld(true)
            task.wait(0.2)
            runAutoPlay()
            log("Đã thực hiện Auto 1 lần")
        end, C.Green)

        groupTitle("HỖ TRỢ NHANH")
        local g2 = grid()
        action(g2, "⚡ Tele tới Chìa gần nhất", function()
            scanWorld(true); task.wait(0.15)
            local t = findNearestFromList(found.Keys)
            if t then interactObject(t); log("Tele tới chìa khóa") else log("Không có chìa khóa") end
        end, C.Gold)
        action(g2, "📦 Tele tới Hòm/Két gần nhất", function()
            scanWorld(true); task.wait(0.15)
            local t = findNearestFromList(found.Boxes) or findNearestFromList(found.Safes)
            if t then interactObject(t); log("Tele tới hòm/két") else log("Không có hòm/két") end
        end, C.Teal)
        action(g2, "🚪 Tele tới Cửa/Thoát gần nhất", function()
            scanWorld(true); task.wait(0.15)
            local t = findNearestFromList(found.Doors)
            if t then interactObject(t); log("Tele tới cửa/thoát") else log("Không có cửa") end
        end, C.Orange)

    elseif tab == "DI CHUYỂN" then
        groupTitle("TỐC ĐỘ & NHẢY")
        choices("TỐC ĐỘ CHẠY", {16, 28, 40, 70, 110}, "WalkSpeed")
        local g1 = grid()
        toggle(g1, "Bật WalkSpeed", "WalkEnabled")
        toggle(g1, "Nhảy vô hạn", "InfiniteJump")

        choices("LỰC NHẢY", {50, 80, 120, 180}, "JumpPower")
        local g2 = grid()
        toggle(g2, "Bật JumpPower", "JumpEnabled")
        toggle(g2, "Noclip (Xuyên tường)", "Noclip", function()
            refreshCollideCache()
        end)

        groupTitle("KHÔI PHỤC")
        local g3 = grid()
        action(g3, "Khôi phục nhân vật", function()
            S.Noclip = false; S.WalkEnabled = false; S.JumpEnabled = false; S.Godmode = false
            refreshCollideCache()
            for part, orig in pairs(origCollide) do
                if part and part.Parent then part.CanCollide = true; part.Anchored = false end
            end
            local h = hum()
            if h then h.WalkSpeed = 16; h.JumpPower = 50; h.PlatformStand = false end
            for _, r in pairs(toggleCallbacks) do pcall(r) end
            log("Đã khôi phục nhân vật")
        end, C.Green)

    elseif tab == "BẢO VỆ" then
        groupTitle("SINH TỒN & CHỐNG LAG")
        local g = grid()
        toggle(g, "Bất tử (Godmode)", "Godmode")
        toggle(g, "Anti-AFK (Chống treo)", "AntiAFK")
        toggle(g, "Anti-Void (Chống rơi)", "AntiVoid")
        toggle(g, "Fullbright (Tăng sáng)", "Fullbright", function(v)
            if v then
                Lighting.Ambient = Color3.new(1,1,1)
                Lighting.OutdoorAmbient = Color3.new(1,1,1)
                Lighting.Brightness = 2
                Lighting.ClockTime = 14
            else
                Lighting.Ambient = S.OrigLight.Ambient
                Lighting.OutdoorAmbient = S.OrigLight.OutdoorAmbient
                Lighting.Brightness = S.OrigLight.Brightness
                Lighting.ClockTime = S.OrigLight.ClockTime
            end
        end)

        groupTitle("NHẬT KÝ HOẠT ĐỘNG")
        local logLabel = Instance.new("TextLabel", Body)
        logLabel.Name = "LogLabel"
        logLabel.Size = UDim2.new(1, 0, 0, 90)
        logLabel.BackgroundColor3 = C.White
        logLabel.TextColor3 = C.TextGray
        logLabel.TextSize = 8
        logLabel.Font = Enum.Font.Gotham
        logLabel.TextXAlignment = Enum.TextXAlignment.Left
        logLabel.TextYAlignment = Enum.TextYAlignment.Top
        logLabel.TextWrapped = true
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

-- Quick buttons
local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(60, 20)
    b.BackgroundColor3 = C.White
    b.Text = text
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 13
    corner(b, 10); stroke(b, C.Border, 1)
    b.MouseButton1Click:Connect(cb)
end

quickButton("⚡ ĐỒ", function()
    scanWorld(true); task.wait(0.15)
    runAutoPlay()
end)
quickButton("🧹 ESP OFF", function()
    clearESP()
    S.ESP_Monster = false; S.ESP_Key = false; S.ESP_Box = false
    S.ESP_Safe = false; S.ESP_Doll = false; S.ESP_Door = false; S.ESP_Item = false
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end)
quickButton("🛡 FIX", function()
    S.Noclip = false
    for part in pairs(origCollide) do
        if part and part.Parent then part.CanCollide = true; part.Anchored = false end
    end
    local h = hum()
    if h then h.WalkSpeed = 16; h.PlatformStand = false end
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end)
quickButton("☀ SÁNG", function()
    S.Fullbright = not S.Fullbright
    if S.Fullbright then
        Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.Brightness = 2
    else
        Lighting.Ambient = S.OrigLight.Ambient
        Lighting.OutdoorAmbient = S.OrigLight.OutdoorAmbient
        Lighting.Brightness = S.OrigLight.Brightness
    end
    if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
end)

-- Cảnh báo quái
local AlertLabel = Instance.new("TextLabel", GUI)
AlertLabel.Size = UDim2.fromOffset(240, 28)
AlertLabel.Position = UDim2.new(0.5, -120, 0, 34)
AlertLabel.BackgroundColor3 = C.Red
AlertLabel.BackgroundTransparency = 0.15
AlertLabel.TextColor3 = Color3.new(1,1,1)
AlertLabel.Font = Enum.Font.GothamBold
AlertLabel.TextSize = 12
AlertLabel.Visible = false
AlertLabel.ZIndex = 90
corner(AlertLabel, 8)

-- HUD
local HUD = Instance.new("Frame", GUI)
HUD.Size = UDim2.fromOffset(130, 52)
HUD.Position = UDim2.new(0, 10, 1, -62)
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
-- VÒNG LẶP CHÍNH & KHỞI CHẠY
--==================================================
pcall(function()
    LP.Idled:Connect(function()
        if S.AntiAFK then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end
    end)
end)

UserInputService.JumpRequest:Connect(function()
    if S.InfiniteJump then
        local h = hum()
        if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

LP.CharacterAdded:Connect(function()
    task.wait(0.6)
    refreshCollideCache()
    scanWorld(true)
end)

local lastLogic = 0
local lastHud = 0
RunService.Heartbeat:Connect(function()
    local now = os.clock()

    if now - lastLogic >= 0.22 then
        lastLogic = now
        applyMove()
        scanWorld(false)
        updateESP()

        local root = hrp()
        local h = hum()

        -- Lưu vị trí an toàn & Anti-Void
        if root then
            if h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 then
                lastSafeCFrame = root.CFrame
            end
            if S.AntiVoid and root.Position.Y < -60 and lastSafeCFrame then
                root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
                root.AssemblyLinearVelocity = Vector3.zero
                log("Anti-Void: Đã cứu")
            end
        end

        -- Auto Play
        if S.AutoPlay and now - lastAuto >= 0.35 then
            lastAuto = now
            runAutoPlay()
        end

        -- Cảnh báo quái
        if S.Alert and found.Monster and root then
            local mPos = getPos(found.Monster)
            if mPos then
                local d = (mPos - root.Position).Magnitude
                if d <= S.AlertDist then
                    AlertLabel.Visible = true
                    AlertLabel.Text = string.format("[!] PETAPETA GẦN: %dm", math.floor(d))
                else
                    AlertLabel.Visible = false
                end
            end
        else
            AlertLabel.Visible = false
        end
    end

    if now - lastHud >= 1 then
        lastHud = now
        local h = hum()
        local root = hrp()
        HUDText.Text = string.format(
            "HP: %d | Speed: %d\nY: %d | Quái: %s",
            h and math.floor(h.Health) or 0,
            h and math.floor(h.WalkSpeed) or 0,
            root and math.floor(root.Position.Y) or 0,
            found.Monster and "CÓ" or "Không"
        )

        local logLabel = Body:FindFirstChild("LogLabel")
        if logLabel then
            logLabel.Text = table.concat(S.Logs, "\n")
        end
    end
end)

-- Khởi tạo hiển thị
renderTab("ESP")
Window.Visible = true
uiOpen = true
ToggleBar.Text = "☰ PETAPETA HUB"
log("PETAPETA Auto v1.1 đã sẵn sàng")
task.delay(0.5, function() scanWorld(true) end)

print("[PETAPETA Auto v1.1] Đã tải thành công! Menu đã hiện góc trái.")
