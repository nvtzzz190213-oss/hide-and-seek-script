-- [[ FLEX UGC CODES - COMPACT SIDEBAR v8.0 + ANTI-BAN ]]
-- Nút bật/tắt hình chữ nhật ngang | Menu nhỏ gọn | Tính năng dọc bên trái

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local LocalPlayer = Players.LocalPlayer

local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("FlexUGCGui") then
    playerGui.FlexUGCGui:Destroy()
end

-- ===== MÀU SẮC =====
local Theme = {
    Bg        = Color3.fromRGB(13, 16, 23),
    Panel     = Color3.fromRGB(20, 25, 36),
    Sidebar   = Color3.fromRGB(16, 20, 30),
    Card      = Color3.fromRGB(28, 34, 48),
    Accent    = Color3.fromRGB(88, 166, 255),
    Accent2   = Color3.fromRGB(138, 92, 255),
    Success   = Color3.fromRGB(46, 204, 113),
    Danger    = Color3.fromRGB(231, 76, 60),
    Gold      = Color3.fromRGB(255, 205, 60),
    Text      = Color3.fromRGB(242, 246, 255),
    SubText   = Color3.fromRGB(148, 163, 184),
    Stroke    = Color3.fromRGB(48, 58, 80)
}

-- ===== TRẠNG THÁI =====
local State = {
    AutoScan = true,
    AutoRedeem = false,
    UseRemote = true,
    WaitTime = 1.6,
    ScanInterval = 3,
    FoundCodes = {},
    Queue = {},
    LastScan = 0,
    LearnedRemote = nil,
    LearnedArgsMode = 1,
    Logs = {},
    IsScanning = false,

    -- Anti-Ban
    AntiKick = true,
    AntiDisconnect = true,
    AntiAFK = true,
    AntiRemoteBan = true,
    AntiDetection = true,
    DisableLocalAC = true,
    BlockedCount = 0
}

-- ===== BỘ LỌC MÃ =====
local BLACKLIST = {
    ["roblox"]=true,["textbox"]=true,["textbutton"]=true,["textlabel"]=true,
    ["frame"]=true,["button"]=true,["redeem"]=true,["claim"]=true,
    ["code"]=true,["codes"]=true,["ugc"]=true,["creator"]=true,
    ["custom"]=true,["generate"]=true,["amount"]=true,["uses"]=true,
    ["infinity"]=true,["requirement"]=true,["create"]=true,["cancel"]=true,
    ["submit"]=true,["close"]=true,["open"]=true,["settings"]=true,
    ["inventory"]=true,["shop"]=true,["true"]=true,["false"]=true,
    ["nil"]=true,["none"]=true,["item"]=true,["selected"]=true,
    ["type"]=true,["here"]=true,["max"]=true,["add"]=true,["new"]=true,
    ["confirm"]=true,["exit"]=true,["back"]=true,["loading"]=true,
    ["server"]=true,["player"]=true,["humanoid"]=true,["character"]=true,
    ["workspace"]=true,["replicatedstorage"]=true,["players"]=true,
    ["default"]=true,["value"]=true,["name"]=true,["id"]=true,
    ["price"]=true,["free"]=true,["buy"]=true,["sell"]=true,
    ["yes"]=true,["no"]=true,["ok"]=true,["error"]=true,["success"]=true
}

local function isLikelyCode(s)
    if type(s) ~= "string" then return false end
    s = s:match("^%s*(.-)%s*$")
    if #s < 3 or #s > 32 then return false end
    if not s:match("^[%w_%-]+$") then return false end
    if BLACKLIST[s:lower()] then return false end
    if s:match("^%d+$") and #s > 6 then return false end
    if s:match("^[%d%.]+$") then return false end
    if Players:FindFirstChild(s) then return false end
    if not s:match("%a") then return false end
    return true
end

local function extractCodesFromText(text)
    local res = {}
    if type(text) ~= "string" or #text < 3 then return res end
    local pats = {
        "[Cc]ode[%s:%=]-([%w_%-]+)",
        "[Mm]ã[%s:%=]-([%w_%-]+)",
        "[Pp]romo[%s:%=]-([%w_%-]+)",
        "[Cc]reator[%s:%=]-([%w_%-]+)",
        "[Rr]edeem[%s:%=]-([%w_%-]+)",
        "UGC[%s:%=]-([%w_%-]+)"
    }
    for _, pat in ipairs(pats) do
        for tok in text:gmatch(pat) do
            if isLikelyCode(tok) then res[tok] = true end
        end
    end
    if isLikelyCode(text) then
        res[text:match("^%s*(.-)%s*$")] = true
    end
    return res
end

-- ===== LOG & THÊM MÃ =====
local uiRefresh = nil
local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 25 then table.remove(State.Logs) end
    if uiRefresh then pcall(uiRefresh) end
end

local function addFoundCode(code, source)
    if not isLikelyCode(code) or State.FoundCodes[code] then return false end
    State.FoundCodes[code] = "new"
    table.insert(State.Queue, code)
    addLog("[+] " .. code .. " (" .. tostring(source or "?") .. ")")
    return true
end

-- ===== QUÉT MAP / GUI / GC / CHAT =====
local function scanStringProp(obj, prop, src)
    pcall(function()
        local v = obj[prop]
        if type(v) == "string" and #v >= 3 then
            for c in pairs(extractCodesFromText(v)) do addFoundCode(c, src) end
        end
    end)
end

local function scanAttributes(obj, src)
    pcall(function()
        for k, v in pairs(obj:GetAttributes()) do
            if type(v) == "string" then
                for c in pairs(extractCodesFromText(v)) do addFoundCode(c, src .. ":Attr") end
            end
            if type(k) == "string" then
                for c in pairs(extractCodesFromText(k)) do addFoundCode(c, src .. ":AttrK") end
            end
        end
    end)
end

local function scanContainer(container, src)
    if not container then return end
    for _, obj in ipairs(container:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            local ourGui = playerGui:FindFirstChild("FlexUGCGui")
            if not (ourGui and obj:IsDescendantOf(ourGui)) then
                scanStringProp(obj, "Text", src .. ":UI")
                scanStringProp(obj, "PlaceholderText", src .. ":UI")
            end
        elseif obj:IsA("StringValue") then
            scanStringProp(obj, "Value", src .. ":Str")
        elseif obj:IsA("ProximityPrompt") then
            scanStringProp(obj, "ActionText", src .. ":Prompt")
            scanStringProp(obj, "ObjectText", src .. ":Prompt")
        end
        scanAttributes(obj, src)
    end
end

local function scanTableStrings(tbl, src, depth, visited)
    if type(tbl) ~= "table" or depth <= 0 or visited[tbl] then return end
    visited[tbl] = true
    for k, v in pairs(tbl) do
        if type(v) == "string" then
            for c in pairs(extractCodesFromText(v)) do addFoundCode(c, src) end
        elseif type(k) == "string" then
            for c in pairs(extractCodesFromText(k)) do addFoundCode(c, src) end
        elseif type(v) == "table" and depth > 1 then
            scanTableStrings(v, src, depth - 1, visited)
        end
    end
end

local function scanGC()
    if not getgc then addLog("[!] Không hỗ trợ getgc"); return end
    State.IsScanning = true
    local visited, count = {}, 0
    pcall(function()
        for _, obj in ipairs(getgc(true) or {}) do
            count += 1
            if count % 250 == 0 then task.wait() end
            local t = type(obj)
            if t == "table" then
                scanTableStrings(obj, "GC:Table", 2, visited)
            elseif t == "function" then
                pcall(function()
                    if iscclosure and iscclosure(obj) then return end
                    local consts = debug.getconstants(obj)
                    if consts then
                        for _, c in ipairs(consts) do
                            if type(c) == "string" then
                                for code in pairs(extractCodesFromText(c)) do addFoundCode(code, "GC:Const") end
                            end
                        end
                    end
                    local ups = debug.getupvalues(obj)
                    if ups then
                        for _, u in ipairs(ups) do
                            if type(u) == "string" then
                                for code in pairs(extractCodesFromText(u)) do addFoundCode(code, "GC:Upval") end
                            elseif type(u) == "table" then
                                scanTableStrings(u, "GC:UpTable", 1, visited)
                            end
                        end
                    end
                end)
            end
        end
    end)
    State.IsScanning = false
end

local function fullScan()
    if State.IsScanning then return end
    addLog("[*] Đang quét toàn bộ...")
    scanContainer(Workspace, "Workspace")
    scanContainer(ReplicatedStorage, "Replicated")
    scanContainer(playerGui, "PlayerGui")
    task.wait(0.1)
    scanGC()
    State.LastScan = os.clock()
    local n = 0; for _ in pairs(State.FoundCodes) do n += 1 end
    addLog("[*] Quét xong. Tổng mã: " .. n)
end

-- ===== CHAT & REMOTE HOOK =====
local function setupChatHook()
    pcall(function()
        if TextChatService and TextChatService.MessageReceived then
            TextChatService.MessageReceived:Connect(function(msg)
                local txt = msg.Text or ""
                for c in pairs(extractCodesFromText(txt)) do addFoundCode(c, "Chat") end
            end)
        end
    end)
    pcall(function()
        local ce = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
        if ce and ce:FindFirstChild("OnMessageDoneFiltering") then
            ce.OnMessageDoneFiltering.OnClientEvent:Connect(function(d)
                if type(d) == "table" and type(d.Message) == "string" then
                    for c in pairs(extractCodesFromText(d.Message)) do addFoundCode(c, "Chat") end
                end
            end)
        end
    end)
end

local function setupRemoteHook()
    if not hookmetamethod or not getnamecallmethod then return end
    pcall(function()
        local mt = getrawmetatable(game)
        if not mt then return end
        local old = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local args = {...}
            if method == "FireServer" or method == "InvokeServer" then
                local name = tostring(self):lower()
                if name:find("redeem") or name:find("code") or name:find("claim") or name:find("ugc") then
                    State.LearnedRemote = self
                    if #args >= 1 and type(args[1]) == "string" then State.LearnedArgsMode = 1
                    elseif #args >= 2 and type(args[2]) == "string" then State.LearnedArgsMode = 2
                    else State.LearnedArgsMode = 3 end
                    addLog("[Remote] Học: " .. tostring(self.Name))
                end
                for _, a in ipairs(args) do
                    if type(a) == "string" then
                        for c in pairs(extractCodesFromText(a)) do addFoundCode(c, "RemoteArg") end
                    end
                end
            end
            return old(self, ...)
        end)
        setreadonly(mt, true)
    end)
end

-- ===== TÌM Ô NHẬP & REDEEM =====
local function findRedeemUI()
    local tb, btn
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil, nil end
    local ourGui = playerGui:FindFirstChild("FlexUGCGui")
    for _, obj in ipairs(pg:GetDescendants()) do
        if ourGui and obj:IsDescendantOf(ourGui) then continue end
        if obj:IsA("TextBox") and not tb then
            local n = (obj.Name .. " " .. obj.PlaceholderText):lower()
            if n:find("code") or n:find("mã") or n:find("redeem") then tb = obj end
        end
        if obj:IsA("TextButton") and not btn then
            local t = obj.Text:lower()
            if t:find("redeem") or t:find("claim") or t:find("nhập") then btn = obj end
        end
    end
    if not tb then
        for _, obj in ipairs(pg:GetDescendants()) do
            if obj:IsA("TextBox") then tb = obj; break end
        end
    end
    return tb, btn
end

local function redeemCode(code)
    if not code or code == "" then return false end
    State.FoundCodes[code] = "trying"
    if uiRefresh then pcall(uiRefresh) end

    if State.UseRemote and State.LearnedRemote then
        local ok = pcall(function()
            if State.LearnedArgsMode == 1 then State.LearnedRemote:FireServer(code)
            elseif State.LearnedArgsMode == 2 then State.LearnedRemote:FireServer(LocalPlayer, code)
            elseif State.LearnedRemote:IsA("RemoteFunction") then State.LearnedRemote:InvokeServer(code)
            else State.LearnedRemote:FireServer(code) end
        end)
        if ok then
            State.FoundCodes[code] = "tried"
            addLog("[✓] Remote: " .. code)
            return true
        end
    end

    local tb, btn = findRedeemUI()
    if tb and btn then
        pcall(function()
            tb.Text = code
            task.wait(0.15)
            if firesignal then firesignal(btn.MouseButton1Click); firesignal(btn.Activated)
            else btn:Click() end
        end)
        State.FoundCodes[code] = "tried"
        addLog("[✓] GUI: " .. code)
        return true
    end
    State.FoundCodes[code] = "tried"
    addLog("[!] Không thấy ô nhập mã")
    return false
end

-- ===== ANTI-BAN =====
local function setupAntiBan()
    -- 1. Anti-AFK
    pcall(function()
        LocalPlayer.Idled:Connect(function()
            if State.AntiAFK then
                local vu = game:GetService("VirtualUser")
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
    end)

    -- 2. Anti-Kick / Anti-Disconnect / Anti-RemoteBan
    pcall(function()
        local mt = getrawmetatable and getrawmetatable(game)
        if not mt then return end
        local oldNamecall = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local name = tostring(self):lower()

            if method == "Kick" and State.AntiKick then
                State.BlockedCount += 1
                addLog("[Anti-Ban] Chặn Kick")
                return
            end

            if method == "FireServer" or method == "InvokeServer" then
                if State.AntiRemoteBan and (
                    name:find("ban") or name:find("kick") or name:find("anticheat") or
                    name:find("report") or name:find("detect") or name:find("exploit") or
                    name:find("blacklist")
                ) then
                    State.BlockedCount += 1
                    addLog("[Anti-Ban] Chặn Remote: " .. name)
                    return
                end
            end

            return oldNamecall(self, ...)
        end)
        setreadonly(mt, true)
    end)

    -- 3. Anti-Disconnect
    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldDisc = net.Disconnect
        if oldDisc then
            net.Disconnect = function(self, ...)
                if State.AntiDisconnect then
                    State.BlockedCount += 1
                    addLog("[Anti-Ban] Chặn Disconnect")
                    return
                end
                return oldDisc(self, ...)
            end
        end
    end)

    -- 4. Anti-Detection Executor
    pcall(function()
        if identifyexecutor then
            identifyexecutor = function() return "Roblox" end
        end
        if getgenv then
            local old = getgenv
            getgenv = function()
                local env = old()
                env.DELTA = nil; env.Delta = nil; env.is_sirius = nil
                return env
            end
        end
    end)

    -- 5. Tắt LocalScript Anti-Cheat
    task.spawn(function()
        while task.wait(3) do
            if State.DisableLocalAC then
                pcall(function()
                    for _, obj in ipairs(LocalPlayer.PlayerScripts:GetDescendants()) do
                        if obj:IsA("LocalScript") then
                            local n = obj.Name:lower()
                            if n:find("anti") or n:find("cheat") or n:find("ac") or n:find("detect") then
                                obj.Disabled = true
                            end
                        end
                    end
                end)
            end
        end
    end)
end

-- ===== GIAO DIỆN COMPACT =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "FlexUGCGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

local UIScale = Instance.new("UIScale", ScreenGui)
local function updateScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(400, 800)
    UIScale.Scale = math.clamp(vp.X / 440, 0.72, 0.92)
end
updateScale()
if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

-- Hàm kéo thả
local function makeDraggable(frame, handle)
    local dragging, dragInput, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("TextBox")) then return end
            dragging = true; dragStart = input.Position; startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local d = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

-- ===== NÚT BẬT/TẮT HÌNH CHỮ NHẬT NGANG =====
local ToggleBar = Instance.new("Frame", ScreenGui)
ToggleBar.Size = UDim2.fromOffset(112, 34)
ToggleBar.Position = UDim2.new(0, 12, 0, 12)
ToggleBar.BackgroundColor3 = Theme.Panel
ToggleBar.BorderSizePixel = 0
ToggleBar.ZIndex = 50
ToggleBar.Parent = ScreenGui
Instance.new("UICorner", ToggleBar).CornerRadius = UDim.new(0, 9)
local tbStroke = Instance.new("UIStroke", ToggleBar)
tbStroke.Color = Theme.Accent; tbStroke.Thickness = 1.3; tbStroke.Transparency = 0.25
makeDraggable(ToggleBar, ToggleBar)

local ToggleDot = Instance.new("Frame", ToggleBar)
ToggleDot.Size = UDim2.fromOffset(8, 8)
ToggleDot.Position = UDim2.new(0, 10, 0.5, -4)
ToggleDot.BackgroundColor3 = Theme.Success
ToggleDot.BorderSizePixel = 0
Instance.new("UICorner", ToggleDot).CornerRadius = UDim.new(1, 0)

local ToggleText = Instance.new("TextLabel", ToggleBar)
ToggleText.BackgroundTransparency = 1
ToggleText.Position = UDim2.new(0, 24, 0, 0)
ToggleText.Size = UDim2.new(1, -28, 1, 0)
ToggleText.Text = "☰ UGC MENU"
ToggleText.TextColor3 = Theme.Text
ToggleText.Font = Enum.Font.GothamBold
ToggleText.TextSize = 12
ToggleText.TextXAlignment = Enum.TextXAlignment.Left

-- ===== CỬA SỔ MENU COMPACT =====
local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size = UDim2.fromOffset(300, 310)
MainFrame.Position = UDim2.new(0.5, -150, 0.5, -155)
MainFrame.BackgroundColor3 = Theme.Bg
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.ZIndex = 10
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 12)
local mfStroke = Instance.new("UIStroke", MainFrame)
mfStroke.Color = Theme.Stroke; mfStroke.Thickness = 1.2

-- Header
local Header = Instance.new("Frame", MainFrame)
Header.Size = UDim2.new(1, 0, 0, 36)
Header.BackgroundColor3 = Theme.Panel
Header.BorderSizePixel = 0
Header.ZIndex = 11
Header.Parent = MainFrame
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 12)
makeDraggable(MainFrame, Header)

local HTitle = Instance.new("TextLabel", Header)
HTitle.BackgroundTransparency = 1
HTitle.Position = UDim2.new(0, 10, 0, 0)
HTitle.Size = UDim2.new(1, -44, 1, 0)
HTitle.Text = "FLEX UGC • v8.0"
HTitle.TextColor3 = Theme.Text
HTitle.Font = Enum.Font.GothamBold
HTitle.TextSize = 12
HTitle.TextXAlignment = Enum.TextXAlignment.Left

local CloseX = Instance.new("TextButton", Header)
CloseX.Size = UDim2.fromOffset(24, 24)
CloseX.Position = UDim2.new(1, -30, 0.5, -12)
CloseX.BackgroundColor3 = Theme.Card
CloseX.Text = "×"; CloseX.TextColor3 = Theme.Danger
CloseX.TextSize = 16; CloseX.Font = Enum.Font.GothamBold
CloseX.ZIndex = 13
Instance.new("UICorner", CloseX).CornerRadius = UDim.new(0, 6)

-- Sidebar bên trái (dọc xuống)
local Sidebar = Instance.new("Frame", MainFrame)
Sidebar.Position = UDim2.new(0, 0, 0, 36)
Sidebar.Size = UDim2.fromOffset(78, 274)
Sidebar.BackgroundColor3 = Theme.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 11
Sidebar.Parent = MainFrame

local SideLayout = Instance.new("UIListLayout", Sidebar)
SideLayout.Padding = UDim.new(0, 6)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 8)
SidePad.PaddingLeft = UDim.new(0, 6)
SidePad.PaddingRight = UDim.new(0, 6)

-- Vùng nội dung bên phải
local ContentArea = Instance.new("Frame", MainFrame)
ContentArea.Position = UDim2.new(0, 78, 0, 36)
ContentArea.Size = UDim2.new(1, -78, 1, -36)
ContentArea.BackgroundTransparency = 1
ContentArea.ZIndex = 11
ContentArea.Parent = MainFrame

local TabFrames, SideButtons = {}, {}
local function createTab(key, label)
    local btn = Instance.new("TextButton", Sidebar)
    btn.Size = UDim2.new(1, 0, 0, 34)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = label
    btn.TextColor3 = Theme.SubText
    btn.TextSize = 11
    btn.Font = Enum.Font.GothamBold
    btn.ZIndex = 12
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local frame = Instance.new("ScrollingFrame", ContentArea)
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.ScrollBarThickness = 3
    frame.ScrollBarImageColor3 = Theme.Accent
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.Visible = false
    frame.ZIndex = 11

    local pad = Instance.new("UIPadding", frame)
    pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 6)
    pad.PaddingTop = UDim.new(0, 6)
    pad.PaddingBottom = UDim.new(0, 16)
    local lay = Instance.new("UIListLayout", frame)
    lay.Padding = UDim.new(0, 6)
    lay.SortOrder = Enum.SortOrder.LayoutOrder

    TabFrames[key] = frame
    SideButtons[key] = btn

    btn.MouseButton1Click:Connect(function()
        for k, f in pairs(TabFrames) do f.Visible = (k == key) end
        for k, b in pairs(SideButtons) do
            TweenService:Create(b, TweenInfo.new(0.12), {
                BackgroundColor3 = (k == key) and Theme.Accent or Theme.Card,
                TextColor3 = (k == key) and Color3.new(1,1,1) or Theme.SubText
            }):Play()
        end
    end)
    return frame
end

-- ===== PHẦN TỬ UI GỌN =====
local function addSection(parent, title)
    local l = Instance.new("TextLabel", parent)
    l.Size = UDim2.new(1, 0, 0, 18)
    l.BackgroundTransparency = 1
    l.Text = title:upper()
    l.TextColor3 = Theme.Accent
    l.TextSize = 10; l.Font = Enum.Font.GothamBold
    l.TextXAlignment = Enum.TextXAlignment.Left
end

local function addButton(parent, text, cb, accent)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(1, 0, 0, 30)
    b.BackgroundColor3 = Theme.Card
    b.Text = "  " .. text
    b.TextColor3 = Theme.Text
    b.TextSize = 11; b.Font = Enum.Font.GothamBold
    b.TextXAlignment = Enum.TextXAlignment.Left
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    local st = Instance.new("UIStroke", b)
    st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.45
    b.MouseButton1Click:Connect(function() if cb then cb() end end)
end

local function addToggle(parent, text, default, cb)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 34)
    card.BackgroundColor3 = Theme.Card
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)

    local lbl = Instance.new("TextLabel", card)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 8, 0, 0)
    lbl.Size = UDim2.new(1, -52, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(34, 18)
    track.Position = UDim2.new(1, -42, 0.5, -9)
    track.BackgroundColor3 = Color3.fromRGB(50, 60, 82)
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = UDim2.new(0, 3, 0.5, -6)
    knob.BackgroundColor3 = Color3.new(1,1,1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = default or false
    local function render(anim)
        local gt = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        local gp = on and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
        if anim then
            TweenService:Create(track, TweenInfo.new(0.15), {BackgroundColor3 = gt}):Play()
            TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Back), {Position = gp}):Play()
        else track.BackgroundColor3 = gt; knob.Position = gp end
    end
    render(false)
    hit.MouseButton1Click:Connect(function()
        on = not on; render(true)
        if cb then cb(on) end
    end)
end

-- ===== CÁC TRANG TRONG SIDEBAR =====
local PageScan = createTab("scan", "Quét Mã")
local PageList = createTab("list", "Mã Tìm")
local PageAnti = createTab("anti", "Anti Ban")
local PageLog  = createTab("log",  "Nhật Ký")

-- Trang 1: Quét Mã
addSection(PageScan, "Tự động quét & nhập")
addButton(PageScan, "🔍 Quét toàn bộ ngay", function()
    task.spawn(function()
        fullScan()
        addLog("[✓] Quét thủ công xong")
    end)
end, Theme.Accent)

addToggle(PageScan, "Tự động quét (3s)", true, function(v) State.AutoScan = v end)
addToggle(PageScan, "Tự động nhập mã", false, function(v) State.AutoRedeem = v end)
addToggle(PageScan, "Dùng Remote trực tiếp", true, function(v) State.UseRemote = v end)

addButton(PageScan, "🧹 Xóa mã đã tìm", function()
    State.FoundCodes, State.Queue = {}, {}
    if uiRefresh then pcall(uiRefresh) end
    addLog("[!] Đã xóa danh sách mã")
end, Theme.Danger)

local InfoLbl = Instance.new("TextLabel", PageScan)
InfoLbl.Size = UDim2.new(1, 0, 0, 44)
InfoLbl.BackgroundColor3 = Theme.Card
InfoLbl.TextColor3 = Theme.SubText
InfoLbl.TextSize = 10; InfoLbl.Font = Enum.Font.Gotham
InfoLbl.TextWrapped = true; InfoLbl.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", InfoLbl).CornerRadius = UDim.new(0, 7)
local ip = Instance.new("UIPadding", InfoLbl); ip.PaddingLeft = UDim.new(0, 6); ip.PaddingTop = UDim.new(0, 3)

local function updateInfo()
    local n = 0; for _ in pairs(State.FoundCodes) do n += 1 end
    InfoLbl.Text = string.format(
        "Trạng thái: %s | Mã: %d\nChờ nhập: %d | Chặn Anti: %d",
        State.IsScanning and "Đang quét" or (State.AutoScan and "Tự quét" or "Chờ"),
        n, #State.Queue, State.BlockedCount
    )
end
updateInfo()

-- Trang 2: Danh sách mã
addSection(PageList, "Mã phát hiện được")
local ListHolder = Instance.new("Frame", PageList)
ListHolder.Size = UDim2.new(1, 0, 0, 150)
ListHolder.BackgroundColor3 = Theme.Card
ListHolder.BorderSizePixel = 0
Instance.new("UICorner", ListHolder).CornerRadius = UDim.new(0, 7)

local ListScroll = Instance.new("ScrollingFrame", ListHolder)
ListScroll.Size = UDim2.new(1, -6, 1, -6); ListScroll.Position = UDim2.new(0, 3, 0, 3)
ListScroll.BackgroundTransparency = 1; ListScroll.BorderSizePixel = 0
ListScroll.ScrollBarThickness = 2; ListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local ListLay = Instance.new("UIListLayout", ListScroll); ListLay.Padding = UDim.new(0, 3)

local function refreshList()
    for _, ch in ipairs(ListScroll:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
    end
    local arr = {}
    for c in pairs(State.FoundCodes) do table.insert(arr, c) end
    table.sort(arr)
    if #arr == 0 then
        local e = Instance.new("TextLabel", ListScroll)
        e.Size = UDim2.new(1, 0, 0, 20); e.BackgroundTransparency = 1
        e.Text = "  Chưa có mã..."; e.TextColor3 = Theme.SubText
        e.Font = Enum.Font.Gotham; e.TextSize = 10; e.TextXAlignment = Enum.TextXAlignment.Left
        return
    end
    for _, code in ipairs(arr) do
        local row = Instance.new("Frame", ListScroll)
        row.Size = UDim2.new(1, 0, 0, 22); row.BackgroundColor3 = Theme.Panel; row.BorderSizePixel = 0
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)
        local lbl = Instance.new("TextLabel", row)
        lbl.BackgroundTransparency = 1; lbl.Position = UDim2.new(0, 6, 0, 0)
        lbl.Size = UDim2.new(1, -44, 1, 0); lbl.Text = code
        lbl.TextColor3 = Theme.Text; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 10
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        local b = Instance.new("TextButton", row)
        b.Size = UDim2.fromOffset(34, 17); b.Position = UDim2.new(1, -37, 0.5, -8)
        b.BackgroundColor3 = Theme.Accent; b.Text = "Nhập"
        b.TextColor3 = Color3.new(1,1,1); b.TextSize = 9; b.Font = Enum.Font.GothamBold
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
        b.MouseButton1Click:Connect(function()
            task.spawn(function() redeemCode(code) end)
        end)
    end
end

addButton(PageList, "📥 Nhập tất cả mã mới", function()
    task.spawn(function()
        for code, st in pairs(State.FoundCodes) do
            if st == "new" then
                redeemCode(code)
                task.wait(State.WaitTime)
            end
        end
    end)
end, Theme.Success)

-- Trang 3: Anti-Ban
addSection(PageAnti, "Chống Kick / Ban / Phát hiện")
addToggle(PageAnti, "Anti-Kick (chặn Kick client)", true, function(v) State.AntiKick = v end)
addToggle(PageAnti, "Anti-Disconnect", true, function(v) State.AntiDisconnect = v end)
addToggle(PageAnti, "Anti-Remote Ban / AC", true, function(v) State.AntiRemoteBan = v end)
addToggle(PageAnti, "Anti-AFK (chống treo máy)", true, function(v) State.AntiAFK = v end)
addToggle(PageAnti, "Ẩn nhận diện Executor", true, function(v) State.AntiDetection = v end)
addToggle(PageAnti, "Tắt LocalScript Anti-Cheat", true, function(v) State.DisableLocalAC = v end)

local AntiInfo = Instance.new("TextLabel", PageAnti)
AntiInfo.Size = UDim2.new(1, 0, 0, 32)
AntiInfo.BackgroundColor3 = Theme.Card
AntiInfo.TextColor3 = Theme.Gold
AntiInfo.TextSize = 10; AntiInfo.Font = Enum.Font.Gotham
AntiInfo.TextWrapped = true; AntiInfo.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", AntiInfo).CornerRadius = UDim.new(0, 7)
local ap = Instance.new("UIPadding", AntiInfo); ap.PaddingLeft = UDim.new(0, 6); ap.PaddingTop = UDim.new(0, 2)

local function updateAntiInfo()
    AntiInfo.Text = "Đã chặn: " .. State.BlockedCount .. " lệnh nguy hiểm"
end
updateAntiInfo()

-- Trang 4: Nhật ký
addSection(PageLog, "Hoạt động gần đây")
local LogHolder = Instance.new("Frame", PageLog)
LogHolder.Size = UDim2.new(1, 0, 0, 170)
LogHolder.BackgroundColor3 = Theme.Card
LogHolder.BorderSizePixel = 0
Instance.new("UICorner", LogHolder).CornerRadius = UDim.new(0, 7)

local LogScroll = Instance.new("ScrollingFrame", LogHolder)
LogScroll.Size = UDim2.new(1, -6, 1, -6); LogScroll.Position = UDim2.new(0, 3, 0, 3)
LogScroll.BackgroundTransparency = 1; LogScroll.BorderSizePixel = 0
LogScroll.ScrollBarThickness = 2; LogScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local LogLay = Instance.new("UIListLayout", LogScroll); LogLay.Padding = UDim.new(0, 2)

local function refreshLogs()
    if not LogScroll then return end
    for _, ch in ipairs(LogScroll:GetChildren()) do
        if ch:IsA("TextLabel") then ch:Destroy() end
    end
    for _, line in ipairs(State.Logs) do
        local l = Instance.new("TextLabel", LogScroll)
        l.Size = UDim2.new(1, 0, 0, 15); l.BackgroundTransparency = 1
        l.Text = line; l.TextColor3 = Theme.SubText
        l.Font = Enum.Font.Code; l.TextSize = 9
        l.TextXAlignment = Enum.TextXAlignment.Left
    end
end

uiRefresh = function()
    refreshList()
    updateInfo()
    updateAntiInfo()
    refreshLogs()
end

-- ===== ĐÓNG / MỞ MENU =====
local isOpen = true
local function setOpen(v)
    isOpen = v
    MainFrame.Visible = v
    ToggleText.Text = v and "☰ UGC MENU" or "✕ MỞ MENU"
    ToggleBar.BackgroundColor3 = v and Theme.Panel or Theme.Accent2
end

ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        -- xử lý click sau khi kiểm tra kéo
    end
end)

-- Phân biệt chạm và kéo cho ToggleBar
local tbMoved = false
local tbStartPos, tbStartInput = nil, nil
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false; tbStartPos = ToggleBar.Position; tbStartInput = input.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tbStartInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - tbStartInput
        if d.Magnitude > 8 then tbMoved = true end
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if tbStartInput and not tbMoved then
        setOpen(not isOpen)
    end
    if tbStartInput then tbStartInput = nil end
end)

CloseX.MouseButton1Click:Connect(function()
    setOpen(false)
end)

-- Chọn tab mặc định
TabFrames["scan"].Visible = true
SideButtons["scan"].BackgroundColor3 = Theme.Accent
SideButtons["scan"].TextColor3 = Color3.new(1,1,1)

-- ===== KHỞI CHẠY =====
setupChatHook()
setupRemoteHook()
setupAntiBan()

task.spawn(function()
    while task.wait(0.5) do
        if State.AutoScan and os.clock() - State.LastScan > State.ScanInterval then
            task.spawn(fullScan)
        end
        if State.AutoRedeem and #State.Queue > 0 then
            local code = table.remove(State.Queue, 1)
            if code and State.FoundCodes[code] == "new" then
                redeemCode(code)
                task.wait(State.WaitTime)
            end
        end
        updateInfo()
        updateAntiInfo()
    end
end)

task.delay(1, function()
    fullScan()
    addLog("[✓] Khởi động v8.0 hoàn tất")
end)

print("[Flex UGC v8.0] Đã tải! Nút chữ nhật ngang để đóng/mở, Sidebar bên trái, Anti-Ban đã bật.")
