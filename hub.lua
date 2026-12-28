--[[
    WORD BATTLE HUB v1.0 — Manipulation Time (Cuộc chiến từ ngữ!)
    Features: Auto Answer, Auto Choose, Word Solver, ESP, UI MEGA KAMEREON style
    Tương thích: Delta Executor (Mobile + PC)
    ⚠️ Cảnh báo: Sử dụng exploit vi phạm ToS của Roblox, có thể bị ban.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local GUI_NAME = "WordBattleHub"
local CONFIG_FILE = "wordbattle_hub_config.json"
local DICTIONARY_URL = "https://raw.githubusercontent.com/dwyl/english-words/master/words_alpha.txt"
local FALLBACK_WORDS = {"apple","banana","cherry","dog","elephant","fish","grapes","house","ice","jungle","kite","lemon","monkey","nest","orange","pig","queen","rabbit","sun","tiger","umbrella","violin","water","xylophone","yellow","zebra"}

_G.WB_DEBUG = _G.WB_DEBUG or false
local function log(...) if _G.WB_DEBUG then print("[WB] ", ...) end end

local HAS_FILE_IO = (type(writefile) == "function" and type(readfile) == "function")

-- Gỡ bản cũ
pcall(function() if type(_G.WB_Unload) == "function" then _G.WB_Unload() end end)
pcall(function() local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end end)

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
    Accent    = THEMES.Cyan,
    Accent2   = THEMES.Purple,
    Green     = Color3.fromRGB(34, 197, 94),
    Red       = Color3.fromRGB(239, 68, 68),
    Gold      = Color3.fromRGB(250, 204, 21),
    Text      = Color3.fromRGB(241, 245, 249),
    SubText   = Color3.fromRGB(148, 163, 184),
}

local UI_CFG = {
    ScaleMode = "Vừa",
    ThemeName = "Cyan",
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
    AutoAnswer   = false,
    AutoChoose   = false,
    AutoQueue    = false,
    ESP_Opponent = true,
    ESP_Distance = true,
    ESP_MaxDist  = 500,
    MinWordLen   = 3,
    MaxWordLen   = 12,
    OnlyNewWords = true,
    AntiAFK      = true,
    Blocked      = 0,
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
-- REMOTE EVENT DISCOVERY
--==================================================
local Action, StateRemote
local function discoverRemotes()
    -- Tìm folder WordGame hoặc tên tương tự
    local wordGame = ReplicatedStorage:FindFirstChild("WordGame")
    if not wordGame then
        -- Quét tất cả RemoteEvent trong ReplicatedStorage
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            if obj:IsA("RemoteEvent") then
                if obj.Name == "Action" or obj.Name:find("Word") or obj.Name:find("Submit") then
                    Action = obj
                    log("Tìm thấy Action:", obj:GetFullName())
                    break
                end
            end
        end
    else
        Action = wordGame:FindFirstChild("Action") or wordGame:FindFirstChildOfClass("RemoteEvent")
        StateRemote = wordGame:FindFirstChild("State")
    end
    -- Fallback: tìm theo tên
    if not Action then
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            if obj:IsA("RemoteEvent") and (obj.Name:lower():find("word") or obj.Name:lower():find("action")) then
                Action = obj
                break
            end
        end
    end
    if not Action then
        log("Không tìm thấy RemoteEvent Action! Script có thể không hoạt động.")
    end
end

--==================================================
-- WORD DICTIONARY
--==================================================
local wordList = {}
local wordSet = {}
local usedWords = {}
local dictionaryLoaded = false

local function loadDictionary()
    task.spawn(function()
        local ok, body = pcall(function() return game:HttpGet(DICTIONARY_URL, true) end)
        if ok and type(body) == "string" and #body > 1000 then
            for word in body:gmatch("[^\r\n]+") do
                local w = word:lower():gsub("[^a-z]", "")
                if #w >= S.MinWordLen and #w <= S.MaxWordLen then
                    table.insert(wordList, w)
                    wordSet[w] = true
                end
            end
            dictionaryLoaded = true
            log("Đã tải " .. #wordList .. " từ vựng.")
            toast("Dictionary", "Đã tải " .. #wordList .. " từ", C.Green)
        else
            -- Fallback
            for _, w in ipairs(FALLBACK_WORDS) do
                if #w >= S.MinWordLen and #w <= S.MaxWordLen then
                    table.insert(wordList, w); wordSet[w] = true
                end
            end
            dictionaryLoaded = true
            log("Dùng danh sách từ dự phòng (" .. #wordList .. " từ).")
        end
    end)
end

-- Tìm từ bắt đầu bằng prefix (chữ cái cuối của đối thủ)
local function findWord(prefix)
    prefix = prefix:lower()
    if not dictionaryLoaded then return nil end
    local candidates = {}
    for _, w in ipairs(wordList) do
        if w:sub(1, #prefix) == prefix and not usedWords[w] then
            table.insert(candidates, w)
        end
    end
    if #candidates == 0 then
        -- Nếu hết từ mới, cho phép lặp lại (nếu game cho phép)
        for _, w in ipairs(wordList) do
            if w:sub(1, #prefix) == prefix then
                table.insert(candidates, w)
            end
        end
    end
    if #candidates == 0 then return nil end
    -- Ưu tiên từ ngắn để dễ gõ
    table.sort(candidates, function(a, b) return #a < #b end)
    return candidates[1]
end

local function markUsed(word)
    usedWords[word:lower()] = true
end

--==================================================
-- GAME STATE PARSER
--==================================================
local gameState = {
    phase = "lobby", -- lobby | playing | choosing | countdown | end
    lastWord = "",
    requiredPrefix = "",
    turn = nil,
    you = LP,
    round = 0,
    timeLeft = 0,
    deadline = 0,
}

local function parseState()
    -- Đọc UI của game để biết trạng thái
    local gui = PG:FindFirstChild("WordGameUI")
    if not gui then return end
    local canvas = gui:FindFirstChild("Canvas")
    if not canvas then return end
    local match = canvas:FindFirstChild("Match")
    if match then
        gameState.phase = "playing"
        -- Tìm TypingCapture (ô nhập)
        local typing = match:FindFirstChild("TypingCapture")
        if typing then
            -- Có thể đọc thuộc tính hoặc text
        end
        -- Tìm requiredPrefix từ UI (có thể là TextLabel)
        for _, d in ipairs(match:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then
                local txt = d.Text:lower()
                -- Tìm chữ cái yêu cầu (thường là 1-3 ký tự)
                if #txt <= 4 and txt:match("^[a-z]+$") then
                    gameState.requiredPrefix = txt
                end
            end
        end
    else
        local lobby = canvas:FindFirstChild("Lobby")
        if lobby then gameState.phase = "lobby" end
    end
end

--==================================================
-- AUTO ACTIONS
--==================================================
local lastAutoAction = 0

local function typeWord(word)
    -- Cách 1: Gửi qua RemoteEvent Action
    if Action then
        local payload = {
            requestId = math.random(1, 1000000),
            tableId = 0,
            round = gameState.round,
            generation = 0,
        }
        pcall(function()
            Action:FireServer("word", word, payload)
        end)
        log("Đã gửi từ:", word)
        return true
    end
    -- Cách 2: Dùng TextBox của game (nếu có)
    local typing = PG:FindFirstChild("WordGameUI", true)
    if typing then
        local box = typing:FindFirstChild("TypingCapture", true)
        if box and box:IsA("TextBox") then
            box.Text = word
            -- Kích hoạt sự kiện FocusLost hoặc Enter
            pcall(function()
                box:CaptureFocus()
                task.wait(0.05)
                box:ReleaseFocus()
            end)
            return true
        end
    end
    return false
end

local function autoChooseLetter()
    -- Tự động chọn chữ cái khi đến lượt chọn
    if Action then
        -- Chọn chữ cái ngẫu nhiên hoặc chữ cái phổ biến
        local letters = {"a","e","i","o","u","s","t","r","n","l"}
        local letter = letters[math.random(1, #letters)]
        pcall(function()
            Action:FireServer("choose", letter)
        end)
        log("Đã chọn chữ cái:", letter)
        return true
    end
    return false
end

local function updateAutoActions()
    if UNLOADED then return end
    local now = os.clock()
    if now - lastAutoAction < 0.35 then return end
    lastAutoAction = now

    parseState()

    if gameState.phase == "choosing" and S.AutoChoose then
        autoChooseLetter()
    elseif gameState.phase == "playing" and S.AutoAnswer then
        if gameState.requiredPrefix ~= "" then
            local word = findWord(gameState.requiredPrefix)
            if word then
                markUsed(word)
                typeWord(word)
            end
        end
    end
end

--==================================================
-- ESP (ĐỐI THỦ)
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
        if not m.Parent or not m:FindFirstChild("Humanoid") then removeESP(m) end
    end
    if not S.ESP_Opponent then
        if next(espCache) then clearESP() end
        return
    end
    local myRoot = getHRP()
    if not myRoot then return end
    local myPos = myRoot.Position

    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character then
            local root = pl.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local dist = (root.Position - myPos).Magnitude
                if dist <= S.ESP_MaxDist then
                    local e = espCache[pl.Character]
                    if not e then
                        local hl = Instance.new("Highlight")
                        hl.Adornee = pl.Character
                        hl.FillColor = C.Gold
                        hl.OutlineColor = Color3.new(1, 1, 1)
                        hl.FillTransparency = 0.6
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Parent = pl.Character

                        local bb = Instance.new("BillboardGui")
                        bb.Adornee = root
                        bb.Size = UDim2.fromOffset(160, 28)
                        bb.StudsOffset = Vector3.new(0, 3.5, 0)
                        bb.AlwaysOnTop = true
                        bb.MaxDistance = S.ESP_MaxDist
                        bb.Parent = pl.Character

                        local lbl = Instance.new("TextLabel")
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.BackgroundTransparency = 1
                        lbl.Font = getFonts().Bold
                        lbl.TextSize = 10
                        lbl.TextStrokeTransparency = 0.2
                        lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
                        lbl.TextColor3 = C.Gold
                        lbl.Parent = bb

                        e = { Highlight = hl, Billboard = bb, Label = lbl }
                        espCache[pl.Character] = e
                    end
                    local distStr = S.ESP_Distance and string.format(" [%dm]", math.floor(dist)) or ""
                    e.Label.Text = "ĐỐI THỦ: " .. pl.DisplayName .. distStr
                else
                    removeESP(pl.Character)
                end
            end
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
    local s = Instance.new("UIStroke"); s.Color = color or C.Border; s.Thickness = thickness or 1
    s.Transparency = trans or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = o; return s
end
local function gradient(o, c1, c2, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1 or C.Accent, c2 or C.Accent2); g.Rotation = rot or 0; g.Parent = o; return g
end

-- Toast
local ToastContainer = Instance.new("Frame")
ToastContainer.Size = UDim2.new(0, 280, 0, 0)
ToastContainer.Position = UDim2.new(0.5, -140, 0, 46)
ToastContainer.BackgroundTransparency = 1
ToastContainer.AutomaticSize = Enum.AutomaticSize.Y
ToastContainer.ZIndex = 199
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer); tcl.Padding = UDim.new(0, 4)

local function toast(title, msg, color)
    if UNLOADED then return end
    color = color or C.Accent
    local f = getFonts()
    local outer = Instance.new("Frame")
    outer.Size = UDim2.new(1, 0, 0, 40)
    outer.BackgroundTransparency = 1; outer.ClipsDescendants = true
    outer.Parent = ToastContainer

    local frame = Instance.new("Frame", outer)
    frame.Size = UDim2.new(1, -16, 1, 0); frame.Position = UDim2.new(0, 8, 0, 0)
    frame.BackgroundColor3 = C.Panel; frame.BackgroundTransparency = 0.06
    corner(frame, 10); stroke(frame, color, 1.2, 0.25)

    local bar = Instance.new("Frame", frame)
    bar.Size = UDim2.new(0, 3, 1, -12); bar.Position = UDim2.new(0, 7, 0, 6)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0; corner(bar, 99)

    local t1 = Instance.new("TextLabel", frame)
    t1.BackgroundTransparency = 1; t1.Position = UDim2.new(0, 16, 0, 4)
    t1.Size = UDim2.new(1, -20, 0, 16)
    t1.Text = title; t1.TextColor3 = C.Text; t1.Font = f.Bold; t1.TextSize = 10
    t1.TextXAlignment = Enum.TextXAlignment.Left

    local t2 = Instance.new("TextLabel", frame)
    t2.BackgroundTransparency = 1; t2.Position = UDim2.new(0, 16, 0, 19)
    t2.Size = UDim2.new(1, -20, 0, 14)
    t2.Text = msg; t2.TextColor3 = C.SubText; t2.Font = f.Body; t2.TextSize = 9
    t2.TextXAlignment = Enum.TextXAlignment.Left

    frame.Position = UDim2.new(0, 8, 0, -40)
    TweenService:Create(frame, TweenInfo.new(0.2, Enum.EasingStyle.Back), {Position = UDim2.new(0, 8, 0, 0)}):Play()
    task.delay(2.4, function()
        if not frame.Parent then return end
        TweenService:Create(frame, TweenInfo.new(0.2), {Position = UDim2.new(0, 8, 0, 40), BackgroundTransparency = 1}):Play()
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
Window.Name = "MainWindow"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.new(0.5, 0, 0.48, 0)
Window.Size = UDim2.fromOffset(440, 280)
Window.BackgroundColor3 = C.Bg
Window.BackgroundTransparency = 0.04
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
corner(Window, 14); stroke(Window, C.Accent, 1.2, 0.25)

local Banner = Instance.new("ImageLabel", Window)
Banner.Size = UDim2.new(1, 0, 1, 0)
Banner.BackgroundTransparency = 1
Banner.Image = "rbxassetid://13506125449"
Banner.ImageTransparency = 0.9
Banner.ScaleType = Enum.ScaleType.Crop
Banner.ZIndex = 10
corner(Banner, 14)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 38)
Top.BackgroundColor3 = C.Panel
Top.BackgroundTransparency = getGlassTransparency()
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 14)
makeDraggable(Window, Top)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 220, 0, 18)
Title.Position = UDim2.fromOffset(44, 4)
Title.BackgroundTransparency = 1
Title.Text = "WORD BATTLE • v1.0"
Title.TextColor3 = C.Text
Title.Font = getFonts().Title
Title.TextSize = 11
Title.TextXAlignment = Enum.TextXAlignment.Left

local SubTitle = Instance.new("TextLabel", Top)
SubTitle.Size = UDim2.new(0, 220, 0, 14)
SubTitle.Position = UDim2.fromOffset(44, 20)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "Auto Answer • Auto Choose • ESP"
SubTitle.TextColor3 = C.SubText
SubTitle.Font = getFonts().Body
SubTitle.TextSize = 8
SubTitle.TextXAlignment = Enum.TextXAlignment.Left

local StatusBadge = Instance.new("TextLabel", Top)
StatusBadge.Size = UDim2.fromOffset(90, 20)
StatusBadge.Position = UDim2.new(0, 240, 0.5, -10)
StatusBadge.BackgroundColor3 = C.Card
StatusBadge.TextColor3 = C.Accent
StatusBadge.Text = "ĐANG CHỜ..."
StatusBadge.Font = getFonts().Bold
StatusBadge.TextSize = 8
StatusBadge.ZIndex = 13
StatusBadge.Parent = Top
corner(StatusBadge, 6)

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
Sidebar.Size = UDim2.fromOffset(86, 210)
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
Right.Position = UDim2.fromOffset(86, 40)
Right.Size = UDim2.new(1, -86, 1, -68)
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
Bottom.Position = UDim2.new(0, 86, 1, -28)
Bottom.Size = UDim2.new(1, -86, 0, 28)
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
FAB.Text = "📝"
FAB.TextColor3 = C.Accent
FAB.TextSize = 20
FAB.Font = Enum.Font.GothamBold
FAB.AutoButtonColor = false
FAB.ZIndex = 100
corner(FAB, 23); stroke(FAB, C.Accent, 1.6, 0.15)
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
            if onPick then onPick(val) else S[key] = val end
            refresh()
        end)
    end
    refresh()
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
    "AutoAnswer", "AutoChoose", "AutoQueue",
    "ESP_Opponent", "ESP_Distance", "ESP_MaxDist",
    "MinWordLen", "MaxWordLen", "OnlyNewWords", "AntiAFK",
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
    { key = "MAIN",   label = "🎯 CHÍNH" },
    { key = "AUTO",   label = "⚡ AUTO" },
    { key = "ESP",    label = "👁 ESP" },
    { key = "SETTINGS", label = "⚙ SETTINGS" },
}
local sideButtons = {}
local currentTab = "MAIN"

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

    if tab == "MAIN" then
        groupTitle("TỰ ĐỘNG CHÍNH")
        local g = grid()
        toggle(g, "Auto Answer", "AutoAnswer")
        toggle(g, "Auto Choose", "AutoChoose")
        toggle(g, "Auto Queue", "AutoQueue")
        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "📖 Tải lại từ điển", function()
            wordList = {}; wordSet = {}; usedWords = {}
            dictionaryLoaded = false
            loadDictionary()
            toast("Dictionary", "Đang tải lại...", C.Accent)
        end, C.Accent)
        action(g2, "🧹 Xóa từ đã dùng", function()
            usedWords = {}
            toast("Từ vựng", "Đã xóa lịch sử từ", C.Green)
        end, C.Green)

    elseif tab == "AUTO" then
        groupTitle("TỰ ĐỘNG NÂNG CAO")
        local g = grid()
        toggle(g, "Auto Answer", "AutoAnswer")
        toggle(g, "Auto Choose", "AutoChoose")
        toggle(g, "Auto Queue", "AutoQueue")
        groupTitle("ĐỘ DÀI TỪ")
        choices("MIN", {3, 4, 5}, "MinWordLen")
        choices("MAX", {10, 12, 15}, "MaxWordLen")
        groupTitle("TÙY CHỌN")
        local g2 = grid()
        toggle(g2, "Chỉ dùng từ mới", "OnlyNewWords")
        toggle(g2, "Anti AFK", "AntiAFK")

    elseif tab == "ESP" then
        groupTitle("ESP ĐỐI THỦ")
        local g = grid()
        toggle(g, "Hiện đối thủ", "ESP_Opponent")
        toggle(g, "Khoảng cách", "ESP_Distance")
        choices("TẦM ESP", {200, 350, 500, 800}, "ESP_MaxDist")
        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Tắt ESP", function()
            S.ESP_Opponent = false; clearESP(); syncToggles()
            toast("ESP", "Đã tắt ESP", C.Red)
        end, C.Red)

    elseif tab == "SETTINGS" then
        groupTitle("GIAO DIỆN")
        choices("CỠ", {"Nhỏ", "Vừa", "Lớn"}, nil, function(val)
            UI_CFG.ScaleMode = val; updateScale()
            toast("UI", "Cỡ: " .. val, C.Accent)
        end)
        -- Màu
        groupTitle("MÀU CHỦ ĐẠO")
        local colorFrame = Instance.new("Frame", Body)
        colorFrame.Size = UDim2.new(1, 0, 0, 26)
        colorFrame.BackgroundTransparency = 1
        local cl = Instance.new("UIListLayout", colorFrame)
        cl.FillDirection = Enum.FillDirection.Horizontal
        cl.Padding = UDim.new(0, 5)
        for name, col in pairs(THEMES) do
            local b = Instance.new("TextButton", colorFrame)
            b.Size = UDim2.fromOffset(58, 22)
            b.BackgroundColor3 = col
            b.Text = name
            b.TextColor3 = Color3.new(1, 1, 1)
            b.Font = getFonts().Bold
            b.TextSize = 8
            b.AutoButtonColor = false
            corner(b, 6)
            b.MouseButton1Click:Connect(function()
                C.Accent = col; C.Accent2 = col
                UI_CFG.ThemeName = name
                local ws = Window:FindFirstChildOfClass("UIStroke"); if ws then ws.Color = C.Accent end
                TweenService:Create(ActiveIndicator, TweenInfo.new(0.2), {BackgroundColor3 = C.Accent}):Play()
                toast("UI", "Màu: " .. name, C.Accent)
            end)
        end

        groupTitle("GLASS")
        choices("ĐỘ TRONG SUỐT", {"Đậm", "Kính", "Mờ"}, nil, function(val)
            UI_CFG.GlassMode = val
            local g = getGlassTransparency()
            Top.BackgroundTransparency = g
            Sidebar.BackgroundTransparency = g
            Bottom.BackgroundTransparency = g
            Right.BackgroundTransparency = g + 0.05
        end)

        groupTitle("PHÍM TẮT")
        choices("TOGGLE", {"RightShift", "F2", "LeftCtrl"}, nil, function(val)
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
        action(gC, "Gỡ Hub", function()
            if type(_G.WB_Unload) == "function" then _G.WB_Unload() end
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
    b.Size = UDim2.fromOffset(58, 20)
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

quickButton("AUTO", function()
    S.AutoAnswer = not S.AutoAnswer
    syncToggles()
    toast("Auto", S.AutoAnswer and "Bật" or "Tắt", S.AutoAnswer and C.Accent or C.SubText)
end)
quickButton("CHOOSE", function()
    S.AutoChoose = not S.AutoChoose
    syncToggles()
    toast("Choose", S.AutoChoose and "Bật" or "Tắt", S.AutoChoose and C.Accent or C.SubText)
end)
quickButton("ESP", function()
    S.ESP_Opponent = not S.ESP_Opponent
    if not S.ESP_Opponent then clearESP() end
    syncToggles()
    toast("ESP", S.ESP_Opponent and "Bật" or "Tắt", S.ESP_Opponent and C.Gold or C.SubText)
end)
quickButton("RELOAD", function()
    wordList = {}; wordSet = {}; usedWords = {}
    dictionaryLoaded = false
    loadDictionary()
    toast("Dictionary", "Đang tải lại...", C.Accent)
end)

--==================================================
-- OPEN / CLOSE
--==================================================
local function setWindowOpen(open)
    UI_OPEN = open
    if open then
        Window.Visible = true
        Window.Size = UDim2.fromOffset(0, 0)
        TweenService:Create(Window, TweenInfo.new(0.22, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(440, 280)}):Play()
        FAB.Text = "−"; FAB.TextColor3 = C.Accent2
    else
        TweenService:Create(Window, TweenInfo.new(0.16), {Size = UDim2.fromOffset(0, 0)}):Play()
        task.delay(0.17, function() if not UI_OPEN then Window.Visible = false end end)
        FAB.Text = "📝"; FAB.TextColor3 = C.Accent
    end
end

FAB.MouseButton1Click:Connect(function() setWindowOpen(not UI_OPEN) end)
Power.MouseButton1Click:Connect(function() setWindowOpen(false) end)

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
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    _G.WB_Unload = nil
    log("Đã gỡ Hub.")
end
_G.WB_Unload = unloadHub

--==================================================
-- MAIN LOOP
--==================================================
local lastAuto = 0
local lastESP = 0
local lastHud = 0

track(RunService.Heartbeat:Connect(function()
    if UNLOADED then return end
    local now = os.clock()

    if now - lastAuto >= 0.25 then
        lastAuto = now
        updateAutoActions()
    end

    if now - lastESP >= 0.15 then
        lastESP = now
        updateESP()
    end

    if now - lastHud >= 0.8 then
        lastHud = now
        parseState()
        if gameState.phase == "playing" then
            StatusBadge.Text = "ĐANG CHƠI"
            StatusBadge.TextColor3 = C.Green
        elseif gameState.phase == "choosing" then
            StatusBadge.Text = "CHỌN CHỮ"
            StatusBadge.TextColor3 = C.Gold
        else
            StatusBadge.Text = "ĐANG CHỜ..."
            StatusBadge.TextColor3 = C.SubText
        end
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

--==================================================
-- INIT
--==================================================
discoverRemotes()
loadConfig()
updateScale()
refreshRoles(true)
loadDictionary()
renderTab("MAIN")
setWindowOpen(false)

task.spawn(function()
    task.wait(0.5)
    toast("Word Battle Hub", "Đã tải — nhấn RightShift để mở menu", C.Accent)
    task.wait(1.0)
    if Action then
        toast("Remote", "Đã kết nối với game!", C.Green)
    else
        toast("Remote", "Không tìm thấy RemoteEvent — hãy thử lại trong game", C.Red)
    end
end)

log("Đã tải Word Battle Hub v1.0.")
