-- [[ FLEX UGC HUB v8.1 - ULTRA LIGHT + COMPACT SIDEBAR + ANTI-BAN ]]
-- Tối ưu cho điện thoại (Delta Executor) - Không gây lag

local Players = game:GetService("Players")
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

local Theme = {
    Bg      = Color3.fromRGB(13, 16, 23),
    Panel   = Color3.fromRGB(20, 25, 36),
    Sidebar = Color3.fromRGB(16, 20, 30),
    Card    = Color3.fromRGB(28, 34, 48),
    Accent  = Color3.fromRGB(88, 166, 255),
    Accent2 = Color3.fromRGB(138, 92, 255),
    Success = Color3.fromRGB(46, 204, 113),
    Danger  = Color3.fromRGB(231, 76, 60),
    Text    = Color3.fromRGB(242, 246, 255),
    Sub     = Color3.fromRGB(148, 163, 184),
    Stroke  = Color3.fromRGB(48, 58, 80)
}

local State = {
    AutoRedeem = false,
    UseRemote = true,
    WaitTime = 1.5,
    FoundCodes = {},
    Queue = {},
    LearnedRemote = nil,
    LearnedArgsMode = 1,
    Logs = {},
    BlockedCount = 0,
    -- Anti-Ban
    AntiKick = true,
    AntiDisconnect = true,
    AntiAFK = true,
    AntiRemoteBan = true,
    AntiDetection = true
}

-- ===== BỘ LỌC MÃ =====
local BLACKLIST = {
    roblox=true,textbox=true,textbutton=true,textlabel=true,frame=true,button=true,
    redeem=true,claim=true,code=true,codes=true,ugc=true,creator=true,custom=true,
    generate=true,amount=true,uses=true,infinity=true,requirement=true,create=true,
    cancel=true,submit=true,close=true,open=true,settings=true,inventory=true,shop=true,
    true=true,false=true,nil=true,none=true,item=true,selected=true,type=true,here=true,
    max=true,add=true,new=true,confirm=true,exit=true,back=true,loading=true,server=true,
    player=true,humanoid=true,character=true,workspace=true,players=true,default=true,
    value=true,name=true,id=true,price=true,free=true,buy=true,sell=true,yes=true,no=true,
    ok=true,error=true,success=true
}

local function isCode(s)
    if type(s) ~= "string" then return false end
    s = s:match("^%s*(.-)%s*$")
    if #s < 3 or #s > 28 then return false end
    if not s:match("^[%w_%-]+$") then return false end
    if BLACKLIST[s:lower()] then return false end
    if s:match("^%d+$") and #s > 6 then return false end
    if not s:match("%a") then return false end
    if Players:FindFirstChild(s) then return false end
    return true
end

local function extract(text)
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
    for _, p in ipairs(pats) do
        for tok in text:gmatch(p) do
            if isCode(tok) then res[tok] = true end
        end
    end
    if isCode(text) then res[text:match("^%s*(.-)%s*$")] = true end
    return res
end

local uiDirty = false
local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 20 then table.remove(State.Logs) end
    uiDirty = true
end

local function addCode(code, src)
    if not isCode(code) or State.FoundCodes[code] then return end
    State.FoundCodes[code] = "new"
    table.insert(State.Queue, code)
    addLog("[+] " .. code .. " (" .. tostring(src) .. ")")
end

-- ===== QUÉT NHANH (KHÔNG LAG) =====
local function quickScan()
    local ourGui = playerGui:FindFirstChild("FlexUGCGui")

    -- Chỉ quét ProximityPrompt & StringValue trong Workspace (không GetAttributes)
    local count = 0
    for _, obj in ipairs(Workspace:GetDescendants()) do
        count += 1
        if count % 800 == 0 then task.wait() end
        if obj:IsA("ProximityPrompt") then
            local s = obj.ActionText .. " " .. obj.ObjectText
            for c in pairs(extract(s)) do addCode(c, "Prompt") end
        elseif obj:IsA("StringValue") then
            if #obj.Value <= 40 then
                for c in pairs(extract(obj.Value)) do addCode(c, "Value") end
            end
        end
    end

    -- Quét GUI người chơi (bỏ qua GUI của script)
    for _, obj in ipairs(playerGui:GetDescendants()) do
        if ourGui and obj:IsDescendantOf(ourGui) then continue end
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            local s = obj.Text
            if #s >= 3 and #s <= 80 then
                for c in pairs(extract(s)) do addCode(c, "GUI") end
            end
        end
    end
    addLog("[*] Quét nhanh xong")
    uiDirty = true
end

-- Quét bộ nhớ chỉ khi bấm tay
local function deepScanGC()
    if not getgc then addLog("[!] Không hỗ trợ getgc"); return end
    addLog("[*] Đang quét bộ nhớ...")
    local seen = {}
    local count = 0
    pcall(function()
        for _, obj in ipairs(getgc(true)) do
            count += 1
            if count % 500 == 0 then task.wait(0.05) end
            if type(obj) == "table" and not seen[obj] then
                seen[obj] = true
                local n = 0
                for k, v in pairs(obj) do
                    n += 1
                    if n > 30 then break end
                    if type(v) == "string" then
                        for c in pairs(extract(v)) do addCode(c, "GC") end
                    elseif type(k) == "string" then
                        for c in pairs(extract(k)) do addCode(c, "GC") end
                    end
                end
            end
        end
    end)
    addLog("[*] Quét bộ nhớ xong")
    uiDirty = true
end

-- ===== TÌM Ô NHẬP & NÚT REDEEM =====
local function findRedeemUI()
    local tb, btn
    local ourGui = playerGui:FindFirstChild("FlexUGCGui")
    for _, obj in ipairs(playerGui:GetDescendants()) do
        if ourGui and obj:IsDescendantOf(ourGui) then continue end
        if obj:IsA("TextBox") and not tb then
            local n = (obj.Name .. " " .. obj.PlaceholderText):lower()
            if n:find("code") or n:find("mã") or n:find("redeem") then tb = obj end
        elseif obj:IsA("TextButton") and not btn then
            local t = obj.Text:lower()
            if t:find("redeem") or t:find("claim") or t:find("nhập") then btn = obj end
        end
    end
    return tb, btn
end

local function redeemCode(code)
    if not code or code == "" then return end
    State.FoundCodes[code] = "trying"
    uiDirty = true

    if State.UseRemote and State.LearnedRemote then
        local ok = pcall(function()
            if State.LearnedArgsMode == 1 then
                State.LearnedRemote:FireServer(code)
            elseif State.LearnedArgsMode == 2 then
                State.LearnedRemote:FireServer(LocalPlayer, code)
            else
                if State.LearnedRemote:IsA("RemoteFunction") then
                    State.LearnedRemote:InvokeServer(code)
                else
                    State.LearnedRemote:FireServer(code)
                end
            end
        end)
        if ok then
            State.FoundCodes[code] = "tried"
            addLog("[✓] Remote: " .. code)
            return
        end
    end

    local tb, btn = findRedeemUI()
    if tb and btn then
        pcall(function()
            tb.Text = code
            task.wait(0.1)
            if firesignal then
                firesignal(btn.MouseButton1Click)
                firesignal(btn.Activated)
            else
                btn:Click()
            end
        end)
        State.FoundCodes[code] = "tried"
        addLog("[✓] GUI: " .. code)
        return
    end
    State.FoundCodes[code] = "tried"
    addLog("[!] Không thấy nút Redeem")
end

-- ===== ANTI-BAN GỌN & NHẸ =====
local function setupAntiBan()
    -- Anti-AFK
    pcall(function()
        LocalPlayer.Idled:Connect(function()
            if State.AntiAFK then
                local vu = game:GetService("VirtualUser")
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end
        end)
    end)

    -- 1 HOOK DUY NHẤT, TỐI ƯU
    if hookmetamethod then
        pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and State.AntiKick then
                    State.BlockedCount += 1
                    return
                end

                -- Chỉ kiểm tra Remote khi đúng method
                if (method == "FireServer" or method == "InvokeServer") and not checkcaller() then
                    local okName, rname = pcall(function()
                        return self.Name
                    end)
                    if okName and type(rname) == "string" and State.AntiRemoteBan then
                        local lower = rname:lower()
                        if lower:find("ban") or lower:find("kick") or lower:find("anticheat")
                        or lower:find("report") or lower:find("detect") or lower:find("exploit") then
                            State.BlockedCount += 1
                            addLog("[Anti] Chặn: " .. rname)
                            return
                        end
                    end
                    -- Học remote redeem
                    if okName and type(rname) == "string" then
                        local lower = rname:lower()
                        if lower:find("redeem") or lower:find("code") or lower:find("claim") or lower:find("ugc") then
                            State.LearnedRemote = self
                            local args = {...}
                            if #args >= 1 and type(args[1]) == "string" then
                                State.LearnedArgsMode = 1
                            elseif #args >= 2 and type(args[2]) == "string" then
                                State.LearnedArgsMode = 2
                            else
                                State.LearnedArgsMode = 3
                            end
                            addLog("[Remote] Học: " .. rname)
                        end
                    end
                end
                return old(self, ...)
            end))
        end)
    end

    -- Anti-Disconnect
    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldD = net.Disconnect
        if oldD then
            net.Disconnect = function(self, ...)
                if State.AntiDisconnect then
                    State.BlockedCount += 1
                    return
                end
                return oldD(self, ...)
            end
        end
    end)

    -- Ẩn nhận diện Executor
    if State.AntiDetection then
        pcall(function()
            if identifyexecutor then identifyexecutor = function() return "Roblox" end end
        end)
    end
end

-- ===== HOOK CHAT NHẸ =====
local function setupChat()
    pcall(function()
        if TextChatService and TextChatService.MessageReceived then
            TextChatService.MessageReceived:Connect(function(msg)
                local txt = msg.Text or ""
                if #txt >= 3 then
                    for c in pairs(extract(txt)) do addCode(c, "Chat") end
                end
            end)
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
    UIScale.Scale = math.clamp(vp.X / 450, 0.72, 0.9)
end
updateScale()

-- Kéo thả tối ưu (dùng 1 kết nối global duy nhất qua biến activeDrag)
local activeDrag = nil
local function makeDraggable(frame, handle)
    local startPos, startInput
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("TextBox")) then return end
            startPos = frame.Position
            startInput = input.Position
            activeDrag = {
                frame = frame,
                startPos = startPos,
                startInput = startInput,
                moved = false
            }
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    activeDrag = nil
                end
            end)
        end
    end)
end

UserInputService.InputChanged:Connect(function(input)
    if activeDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - activeDrag.startInput
        if d.Magnitude > 6 then activeDrag.moved = true end
        activeDrag.frame.Position = UDim2.new(
            activeDrag.startPos.X.Scale, activeDrag.startPos.X.Offset + d.X,
            activeDrag.startPos.Y.Scale, activeDrag.startPos.Y.Offset + d.Y
        )
    end
end)

-- Nút chữ nhật nằm ngang đóng/mở
local ToggleBar = Instance.new("Frame", ScreenGui)
ToggleBar.Size = UDim2.fromOffset(112, 32)
ToggleBar.Position = UDim2.new(0, 12, 0, 12)
ToggleBar.BackgroundColor3 = Theme.Panel
ToggleBar.BorderSizePixel = 0
ToggleBar.ZIndex = 50
Instance.new("UICorner", ToggleBar).CornerRadius = UDim.new(0, 8)
local tbs = Instance.new("UIStroke", ToggleBar)
tbs.Color = Theme.Accent; tbs.Thickness = 1.2; tbs.Transparency = 0.25
makeDraggable(ToggleBar, ToggleBar)

local ToggleDot = Instance.new("Frame", ToggleBar)
ToggleDot.Size = UDim2.fromOffset(7, 7)
ToggleDot.Position = UDim2.new(0, 9, 0.5, -3)
ToggleDot.BackgroundColor3 = Theme.Success
ToggleDot.BorderSizePixel = 0
Instance.new("UICorner", ToggleDot).CornerRadius = UDim.new(1, 0)

local ToggleText = Instance.new("TextLabel", ToggleBar)
ToggleText.BackgroundTransparency = 1
ToggleText.Position = UDim2.new(0, 22, 0, 0)
ToggleText.Size = UDim2.new(1, -26, 1, 0)
ToggleText.Text = "☰ UGC MENU"
ToggleText.TextColor3 = Theme.Text
ToggleText.Font = Enum.Font.GothamBold
ToggleText.TextSize = 11
ToggleText.TextXAlignment = Enum.TextXAlignment.Left

-- Cửa sổ chính
local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size = UDim2.fromOffset(296, 300)
MainFrame.Position = UDim2.new(0.5, -148, 0.5, -150)
MainFrame.BackgroundColor3 = Theme.Bg
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.ZIndex = 10
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 12)
local mfs = Instance.new("UIStroke", MainFrame)
mfs.Color = Theme.Stroke; mfs.Thickness = 1.2

local Header = Instance.new("Frame", MainFrame)
Header.Size = UDim2.new(1, 0, 0, 34)
Header.BackgroundColor3 = Theme.Panel
Header.BorderSizePixel = 0
Header.ZIndex = 11
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 12)
makeDraggable(MainFrame, Header)

local HTitle = Instance.new("TextLabel", Header)
HTitle.BackgroundTransparency = 1
HTitle.Position = UDim2.new(0, 10, 0, 0)
HTitle.Size = UDim2.new(1, -42, 1, 0)
HTitle.Text = "FLEX UGC • v8.1 Nhẹ"
HTitle.TextColor3 = Theme.Text
HTitle.Font = Enum.Font.GothamBold
HTitle.TextSize = 11
HTitle.TextXAlignment = Enum.TextXAlignment.Left

local CloseX = Instance.new("TextButton", Header)
CloseX.Size = UDim2.fromOffset(22, 22)
CloseX.Position = UDim2.new(1, -28, 0.5, -11)
CloseX.BackgroundColor3 = Theme.Card
CloseX.Text = "×"; CloseX.TextColor3 = Theme.Danger
CloseX.TextSize = 15; CloseX.Font = Enum.Font.GothamBold
CloseX.ZIndex = 13
Instance.new("UICorner", CloseX).CornerRadius = UDim.new(0, 6)

-- Sidebar dọc bên trái
local Sidebar = Instance.new("Frame", MainFrame)
Sidebar.Position = UDim2.new(0, 0, 0, 34)
Sidebar.Size = UDim2.fromOffset(76, 266)
Sidebar.BackgroundColor3 = Theme.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ZIndex = 11

local SideLayout = Instance.new("UIListLayout", Sidebar)
SideLayout.Padding = UDim.new(0, 5)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
local SidePad = Instance.new("UIPadding", Sidebar)
SidePad.PaddingTop = UDim.new(0, 6)
SidePad.PaddingLeft = UDim.new(0, 5)
SidePad.PaddingRight = UDim.new(0, 5)

local ContentArea = Instance.new("Frame", MainFrame)
ContentArea.Position = UDim2.new(0, 76, 0, 34)
ContentArea.Size = UDim2.new(1, -76, 1, -34)
ContentArea.BackgroundTransparency = 1
ContentArea.ZIndex = 11

local TabFrames, SideButtons = {}, {}
local function createTab(key, label)
    local btn = Instance.new("TextButton", Sidebar)
    btn.Size = UDim2.new(1, 0, 0, 32)
    btn.BackgroundColor3 = Theme.Card
    btn.Text = label
    btn.TextColor3 = Theme.Sub
    btn.TextSize = 10
    btn.Font = Enum.Font.GothamBold
    btn.ZIndex = 12
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)

    local frame = Instance.new("ScrollingFrame", ContentArea)
    frame.Size = UDim2.fromScale(1, 1)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.ScrollBarThickness = 2
    frame.ScrollBarImageColor3 = Theme.Accent
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    frame.Visible = false
    frame.ZIndex = 11

    local pad = Instance.new("UIPadding", frame)
    pad.PaddingLeft = UDim.new(0, 6)
    pad.PaddingRight = UDim.new(0, 5)
    pad.PaddingTop = UDim.new(0, 5)
    pad.PaddingBottom = UDim.new(0, 12)
    local lay = Instance.new("UIListLayout", frame)
    lay.Padding = UDim.new(0, 5)
    lay.SortOrder = Enum.SortOrder.LayoutOrder

    TabFrames[key] = frame
    SideButtons[key] = btn

    btn.MouseButton1Click:Connect(function()
        for k, f in pairs(TabFrames) do f.Visible = (k == key) end
        for k, b in pairs(SideButtons) do
            b.BackgroundColor3 = (k == key) and Theme.Accent or Theme.Card
            b.TextColor3 = (k == key) and Color3.new(1,1,1) or Theme.Sub
        end
    end)
    return frame
end

local function addSection(parent, title)
    local l = Instance.new("TextLabel", parent)
    l.Size = UDim2.new(1, 0, 0, 16)
    l.BackgroundTransparency = 1
    l.Text = title:upper()
    l.TextColor3 = Theme.Accent
    l.TextSize = 9; l.Font = Enum.Font.GothamBold
    l.TextXAlignment = Enum.TextXAlignment.Left
end

local function addButton(parent, text, cb, accent)
    local b = Instance.new("TextButton", parent)
    b.Size = UDim2.new(1, 0, 0, 28)
    b.BackgroundColor3 = Theme.Card
    b.Text = "  " .. text
    b.TextColor3 = Theme.Text
    b.TextSize = 10; b.Font = Enum.Font.GothamBold
    b.TextXAlignment = Enum.TextXAlignment.Left
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    local st = Instance.new("UIStroke", b)
    st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.45
    b.MouseButton1Click:Connect(function() if cb then cb() end end)
end

local function addToggle(parent, text, default, cb)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 32)
    card.BackgroundColor3 = Theme.Card
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)

    local lbl = Instance.new("TextLabel", card)
    lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 7, 0, 0)
    lbl.Size = UDim2.new(1, -48, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text
    lbl.Font = Enum.Font.Gotham; lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(32, 16)
    track.Position = UDim2.new(1, -39, 0.5, -8)
    track.BackgroundColor3 = Color3.fromRGB(50, 60, 82)
    track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(10, 10)
    knob.Position = UDim2.new(0, 3, 0.5, -5)
    knob.BackgroundColor3 = Color3.new(1,1,1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = default or false
    local function render()
        track.BackgroundColor3 = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        knob.Position = on and UDim2.new(1, -13, 0.5, -5) or UDim2.new(0, 3, 0.5, -5)
    end
    render()
    hit.MouseButton1Click:Connect(function()
        on = not on; render()
        if cb then cb(on) end
    end)
end

-- Các trang
local PageScan = createTab("scan", "Quét Mã")
local PageList = createTab("list", "Mã Tìm")
local PageAnti = createTab("anti", "Anti Ban")
local PageLog  = createTab("log",  "Nhật Ký")

-- Trang Quét
addSection(PageScan, "Quét & nhập mã")
addButton(PageScan, "🔍 Quét nhanh (Map/GUI)", function()
    task.spawn(quickScan)
end, Theme.Accent)

addButton(PageScan, "🧠 Quét bộ nhớ sâu (Chậm)", function()
    task.spawn(deepScanGC)
end, Theme.Accent2)

addToggle(PageScan, "Tự động nhập mã", false, function(v) State.AutoRedeem = v end)
addToggle(PageScan, "Dùng Remote đã học", true, function(v) State.UseRemote = v end)

addButton(PageScan, "🧹 Xóa danh sách mã", function()
    State.FoundCodes, State.Queue = {}, {}
    addLog("[!] Đã xóa mã")
    uiDirty = true
end, Theme.Danger)

local InfoLbl = Instance.new("TextLabel", PageScan)
InfoLbl.Size = UDim2.new(1, 0, 0, 40)
InfoLbl.BackgroundColor3 = Theme.Card
InfoLbl.TextColor3 = Theme.Sub
InfoLbl.TextSize = 9; InfoLbl.Font = Enum.Font.Gotham
InfoLbl.TextWrapped = true; InfoLbl.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", InfoLbl).CornerRadius = UDim.new(0, 6)
local ip = Instance.new("UIPadding", InfoLbl); ip.PaddingLeft = UDim.new(0, 5); ip.PaddingTop = UDim.new(0, 2)

-- Trang Danh sách
addSection(PageList, "Mã tìm được")
local ListHolder = Instance.new("Frame", PageList)
ListHolder.Size = UDim2.new(1, 0, 0, 150)
ListHolder.BackgroundColor3 = Theme.Card
ListHolder.BorderSizePixel = 0
Instance.new("UICorner", ListHolder).CornerRadius = UDim.new(0, 6)

local ListScroll = Instance.new("ScrollingFrame", ListHolder)
ListScroll.Size = UDim2.new(1, -4, 1, -4); ListScroll.Position = UDim2.new(0, 2, 0, 2)
ListScroll.BackgroundTransparency = 1; ListScroll.BorderSizePixel = 0
ListScroll.ScrollBarThickness = 2; ListScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local ListLay = Instance.new("UIListLayout", ListScroll); ListLay.Padding = UDim.new(0, 2)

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

-- Trang Anti Ban
addSection(PageAnti, "Bảo vệ tài khoản")
addToggle(PageAnti, "Anti-Kick (chặn Kick)", true, function(v) State.AntiKick = v end)
addToggle(PageAnti, "Anti-Disconnect", true, function(v) State.AntiDisconnect = v end)
addToggle(PageAnti, "Anti-Remote Ban/AC", true, function(v) State.AntiRemoteBan = v end)
addToggle(PageAnti, "Anti-AFK (chống treo)", true, function(v) State.AntiAFK = v end)
addToggle(PageAnti, "Ẩn nhận diện Executor", true, function(v) State.AntiDetection = v end)

local AntiLbl = Instance.new("TextLabel", PageAnti)
AntiLbl.Size = UDim2.new(1, 0, 0, 26)
AntiLbl.BackgroundColor3 = Theme.Card
AntiLbl.TextColor3 = Theme.Accent
AntiLbl.TextSize = 9; AntiLbl.Font = Enum.Font.Gotham
AntiLbl.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", AntiLbl).CornerRadius = UDim.new(0, 6)
local ap = Instance.new("UIPadding", AntiLbl); ap.PaddingLeft = UDim.new(0, 5); ap.PaddingTop = UDim.new(0, 2)

-- Trang Nhật ký
addSection(PageLog, "Hoạt động")
local LogHolder = Instance.new("Frame", PageLog)
LogHolder.Size = UDim2.new(1, 0, 0, 170)
LogHolder.BackgroundColor3 = Theme.Card
LogHolder.BorderSizePixel = 0
Instance.new("UICorner", LogHolder).CornerRadius = UDim.new(0, 6)

local LogScroll = Instance.new("ScrollingFrame", LogHolder)
LogScroll.Size = UDim2.new(1, -4, 1, -4); LogScroll.Position = UDim2.new(0, 2, 0, 2)
LogScroll.BackgroundTransparency = 1; LogScroll.BorderSizePixel = 0
LogScroll.ScrollBarThickness = 2; LogScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local LogLay = Instance.new("UIListLayout", LogScroll); LogLay.Padding = UDim.new(0, 2)

-- Hàm cập nhật UI có tiết chế (chỉ chạy khi uiDirty)
local lastUi = 0
local function refreshUI()
    local total = 0
    for _ in pairs(State.FoundCodes) do total += 1 end

    InfoLbl.Text = string.format(
        "Mã tìm được: %d | Chờ nhập: %d\nRemote: %s",
        total, #State.Queue,
        State.LearnedRemote and State.LearnedRemote.Name or "Chưa có"
    )
    AntiLbl.Text = "Đã chặn: " .. State.BlockedCount .. " lệnh nguy hiểm"

    -- Danh sách
    for _, ch in ipairs(ListScroll:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
    end
    local arr = {}
    for c in pairs(State.FoundCodes) do table.insert(arr, c) end
    table.sort(arr)
    if #arr == 0 then
        local e = Instance.new("TextLabel", ListScroll)
        e.Size = UDim2.new(1, 0, 0, 18); e.BackgroundTransparency = 1
        e.Text = "  Chưa có mã..."; e.TextColor3 = Theme.Sub
        e.Font = Enum.Font.Gotham; e.TextSize = 9; e.TextXAlignment = Enum.TextXAlignment.Left
    else
        for i = 1, math.min(#arr, 40) do
            local code = arr[i]
            local row = Instance.new("Frame", ListScroll)
            row.Size = UDim2.new(1, 0, 0, 20); row.BackgroundColor3 = Theme.Panel; row.BorderSizePixel = 0
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)
            local lbl = Instance.new("TextLabel", row)
            lbl.BackgroundTransparency = 1; lbl.Position = UDim2.new(0, 5, 0, 0)
            lbl.Size = UDim2.new(1, -40, 1, 0); lbl.Text = code
            lbl.TextColor3 = Theme.Text; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 9
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            local b = Instance.new("TextButton", row)
            b.Size = UDim2.fromOffset(30, 16); b.Position = UDim2.new(1, -33, 0.5, -8)
            b.BackgroundColor3 = Theme.Accent; b.Text = "Nhập"
            b.TextColor3 = Color3.new(1,1,1); b.TextSize = 8; b.Font = Enum.Font.GothamBold
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
            b.MouseButton1Click:Connect(function()
                task.spawn(function() redeemCode(code) end)
            end)
        end
    end

    -- Log
    for _, ch in ipairs(LogScroll:GetChildren()) do
        if ch:IsA("TextLabel") then ch:Destroy() end
    end
    for i = 1, math.min(#State.Logs, 20) do
        local l = Instance.new("TextLabel", LogScroll)
        l.Size = UDim2.new(1, 0, 0, 14); l.BackgroundTransparency = 1
        l.Text = State.Logs[i]; l.TextColor3 = Theme.Sub
        l.Font = Enum.Font.Code; l.TextSize = 8
        l.TextXAlignment = Enum.TextXAlignment.Left
    end
    lastUi = os.clock()
    uiDirty = false
end

-- Đóng/mở
local isOpen = true
local function setOpen(v)
    isOpen = v
    MainFrame.Visible = v
    ToggleText.Text = v and "☰ UGC MENU" or "✕ MỞ MENU"
    ToggleBar.BackgroundColor3 = v and Theme.Panel or Theme.Accent2
end

-- Bắt click cho ToggleBar không bị nhầm khi kéo
local tbStartInput, tbStartPos, tbMoved = nil, nil, false
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false
        tbStartPos = ToggleBar.Position
        tbStartInput = input.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if tbStartInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        if (input.Position - tbStartInput).Magnitude > 6 then tbMoved = true end
    end
end)
UserInputService.InputEnded:Connect(function()
    if tbStartInput then
        if not tbMoved then setOpen(not isOpen) end
        tbStartInput = nil
    end
end)

CloseX.MouseButton1Click:Connect(function() setOpen(false) end)

-- Chọn tab mặc định
TabFrames["scan"].Visible = true
SideButtons["scan"].BackgroundColor3 = Theme.Accent
SideButtons["scan"].TextColor3 = Color3.new(1,1,1)

-- ===== KHỞI CHẠY =====
setupAntiBan()
setupChat()

-- Quét nhanh 1 lần sau khi vào game
task.delay(1.5, function()
    quickScan()
    addLog("[✓] Khởi động v8.1 hoàn tất")
end)

-- Vòng lặp siêu nhẹ (1 giây/lần), không quét GC tự động
task.spawn(function()
    while task.wait(1) do
        if State.AutoRedeem and #State.Queue > 0 then
            local code = table.remove(State.Queue, 1)
            if code and State.FoundCodes[code] == "new" then
                redeemCode(code)
                task.wait(State.WaitTime)
            end
        end
        if uiDirty and os.clock() - lastUi > 0.6 then
            refreshUI()
        end
    end
end)

refreshUI()
print("[Flex UGC v8.1 Ultra Light] Đã tải! Không lag, có Sidebar trái + Anti-Ban.")
