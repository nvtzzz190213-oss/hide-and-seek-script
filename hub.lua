-- [[ FLEX UGC CODES - AUTO SCANNER & REDEEM HUB v7.0 ]]
-- Tự quét mã từ Workspace, GUI, GC/Memory, Chat, Remote | Delta Executor
-- Giao diện hiện đại, có Thu nhỏ / Đóng / Chỉnh cỡ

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
    Bg = Color3.fromRGB(13, 16, 23),
    Panel = Color3.fromRGB(20, 25, 36),
    Card = Color3.fromRGB(28, 34, 48),
    CardHover = Color3.fromRGB(36, 44, 62),
    Accent = Color3.fromRGB(88, 166, 255),
    Accent2 = Color3.fromRGB(138, 92, 255),
    Success = Color3.fromRGB(46, 204, 113),
    Danger = Color3.fromRGB(231, 76, 60),
    Gold = Color3.fromRGB(255, 205, 60),
    Text = Color3.fromRGB(242, 246, 255),
    SubText = Color3.fromRGB(148, 163, 184),
    Stroke = Color3.fromRGB(48, 58, 80)
}

-- ===== TRẠNG THÁI =====
local State = {
    AutoScan = true,
    AutoRedeem = false,
    UseRemote = true,
    WaitTime = 1.6,
    ScanInterval = 3,
    FoundCodes = {},      -- [code] = "new" | "trying" | "tried"
    Queue = {},
    LastScan = 0,
    LearnedRemote = nil,  -- RemoteEvent/Function học được
    LearnedArgsMode = 1,  -- 1: FireServer(code), 2: FireServer(plr, code), 3: InvokeServer(code)
    Logs = {},
    IsScanning = false
}

-- ===== TỪ KHÓA & BỘ LỌC =====
local BLACKLIST = {
    ["roblox"] = true, ["textbox"] = true, ["textbutton"] = true, ["textlabel"] = true,
    ["frame"] = true, ["button"] = true, ["redeem"] = true, ["claim"] = true,
    ["code"] = true, ["codes"] = true, ["ugc"] = true, ["creator"] = true,
    ["custom"] = true, ["generate"] = true, ["amount"] = true, ["uses"] = true,
    ["infinity"] = true, ["requirement"] = true, ["create"] = true, ["cancel"] = true,
    ["submit"] = true, ["close"] = true, ["open"] = true, ["settings"] = true,
    ["inventory"] = true, ["shop"] = true, ["true"] = true, ["false"] = true,
    ["nil"] = true, ["none"] = true, ["item"] = true, ["selected"] = true,
    ["type"] = true, ["here"] = true, ["max"] = true, ["add"] = true, ["new"] = true,
    ["confirm"] = true, ["exit"] = true, ["back"] = true, ["loading"] = true,
    ["server"] = true, ["player"] = true, ["humanoid"] = true, ["character"] = true,
    ["workspace"] = true, ["replicatedstorage"] = true, ["players"] = true,
    ["default"] = true, ["value"] = true, ["name"] = true, ["id"] = true,
    ["price"] = true, ["free"] = true, ["buy"] = true, ["sell"] = true,
    ["yes"] = true, ["no"] = true, ["ok"] = true, ["error"] = true, ["success"] = true
}

local function isLikelyCode(s)
    if type(s) ~= "string" then return false end
    s = s:match("^%s*(.-)%s*$") -- trim
    if #s < 3 or #s > 32 then return false end
    if not s:match("^[%w_%-]+$") then return false end
    if BLACKLIST[s:lower()] then return false end
    if s:match("^%d+$") and #s > 6 then return false end -- ID số dài
    if s:match("^[%d%.]+$") then return false end         -- số thực
    -- Tránh tên player hoặc tên service
    if Players:FindFirstChild(s) then return false end
    -- Phải có ít nhất 1 chữ cái
    if not s:match("%a") then return false end
    -- Tránh chuỗi có định dạng tên biến nội bộ kiểu camelCase quá dài không dấu
    if #s >= 18 and s:match("^%u[%l]+[%u]") and not s:match("%d") then
        -- có thể là tên class/module, giảm khả năng nhận nhầm
        return false
    end
    return true
end

local function extractCodesFromText(text)
    local results = {}
    if type(text) ~= "string" or #text < 3 then return results end
    -- 1. Ưu tiên chuỗi sau các từ khóa code / mã / promo / creator
    local patterns = {
        "[Cc]ode[%s:%=]-([%w_%-]+)",
        "[Mm]ã[%s:%=]-([%w_%-]+)",
        "[Pp]romo[%s:%=]-([%w_%-]+)",
        "[Cc]reator[%s:%=]-([%w_%-]+)",
        "[Rr]edeem[%s:%=]-([%w_%-]+)",
        "UGC[%s:%=]-([%w_%-]+)"
    }
    for _, pat in ipairs(patterns) do
        for token in text:gmatch(pat) do
            if isLikelyCode(token) then results[token] = true end
        end
    end
    -- 2. Nếu cả chuỗi chỉ là 1 mã
    if isLikelyCode(text) then results[text:match("^%s*(.-)%s*$")] = true end
    -- 3. Tách theo dấu phẩy / xuống dòng nếu text nhiều mã
    for part in text:gmatch("[^\r\n,;]+") do
        local p = part:match("^%s*(.-)%s*$")
        if p and isLikelyCode(p) and (#p >= 4) then
            -- chỉ nhận nếu dòng/token có vẻ giống mã độc lập
            results[p] = true
        end
    end
    return results
end

-- ===== HÀM THÊM MÃ & LOG =====
local uiRefreshCallback = nil
local function addFoundCode(code, source)
    if not isLikelyCode(code) then return false end
    if State.FoundCodes[code] then return false end
    State.FoundCodes[code] = "new"
    table.insert(State.Queue, code)
    table.insert(State.Logs, 1, "[+] Mã: " .. code .. " (" .. tostring(source or "?") .. ")")
    if #State.Logs > 30 then table.remove(State.Logs) end
    if uiRefreshCallback then pcall(uiRefreshCallback) end
    return true
end

local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 30 then table.remove(State.Logs) end
    if uiRefreshCallback then pcall(uiRefreshCallback) end
end

-- ===== 1. QUÉT WORKSPACE & REPLICATED =====
local function scanStringProp(obj, prop, source)
    pcall(function()
        local val = obj[prop]
        if type(val) == "string" and #val >= 3 then
            for code in pairs(extractCodesFromText(val)) do
                addFoundCode(code, source)
            end
        end
    end)
end

local function scanAttributes(obj, source)
    pcall(function()
        local attrs = obj:GetAttributes()
        for k, v in pairs(attrs) do
            if type(v) == "string" then
                for code in pairs(extractCodesFromText(v)) do
                    addFoundCode(code, source .. ":Attr")
                end
            end
            if type(k) == "string" then
                for code in pairs(extractCodesFromText(k)) do
                    addFoundCode(code, source .. ":AttrKey")
                end
            end
        end
    end)
end

local function scanContainer(container, source)
    if not container then return end
    for _, obj in ipairs(container:GetDescendants()) do
        if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
            -- Bỏ qua GUI của chính script
            if not obj:IsDescendantOf(playerGui:FindFirstChild("FlexUGCGui")) then
                scanStringProp(obj, "Text", source .. ":UI")
                scanStringProp(obj, "PlaceholderText", source .. ":UI")
            end
        elseif obj:IsA("StringValue") then
            scanStringProp(obj, "Value", source .. ":StringValue")
        elseif obj:IsA("ProximityPrompt") then
            scanStringProp(obj, "ActionText", source .. ":Prompt")
            scanStringProp(obj, "ObjectText", source .. ":Prompt")
        elseif obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
            -- TextLabel con sẽ được duyệt ở vòng lặp GetDescendants
        elseif obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("Folder") then
            -- kiểm tra tên vật thể có chứa mã không? (thường không, nhưng thử attr)
        end
        scanAttributes(obj, source)
    end
end

-- ===== 2. QUÉT BỘ NHỚ GC & CONSTANTS (DELTA) =====
local function scanTableStrings(tbl, source, depth, visited)
    if type(tbl) ~= "table" or depth <= 0 then return end
    if visited[tbl] then return end
    visited[tbl] = true
    for k, v in pairs(tbl) do
        if type(v) == "string" then
            for code in pairs(extractCodesFromText(v)) do
                addFoundCode(code, source)
            end
        elseif type(k) == "string" then
            for code in pairs(extractCodesFromText(k)) do
                addFoundCode(code, source)
            end
        elseif type(v) == "table" and depth > 1 then
            scanTableStrings(v, source, depth - 1, visited)
        end
    end
end

local function scanGC()
    if not getgc then addLog("[!] Executor không hỗ trợ getgc"); return end
    State.IsScanning = true
    local visited = {}
    local count = 0
    pcall(function()
        local gcItems = getgc(true) or {}
        for _, obj in ipairs(gcItems) do
            count += 1
            if count % 250 == 0 then task.wait() end -- tránh lag mobile

            local t = type(obj)
            if t == "table" then
                -- chỉ quét bảng nhỏ/vừa để tránh treo
                local ok, sz = pcall(function() local n=0; for _ in pairs(obj) do n+=1; if n>60 then break end end; return n end)
                if ok then
                    scanTableStrings(obj, "GC:Table", 2, visited)
                end
            elseif t == "function" then
                pcall(function()
                    if iscclosure and iscclosure(obj) then return end
                    local consts = debug.getconstants(obj)
                    if consts then
                        for _, c in ipairs(consts) do
                            if type(c) == "string" then
                                for code in pairs(extractCodesFromText(c)) do
                                    addFoundCode(code, "GC:Const")
                                end
                            end
                        end
                    end
                    local ups = debug.getupvalues(obj)
                    if ups then
                        for _, u in ipairs(ups) do
                            if type(u) == "string" then
                                for code in pairs(extractCodesFromText(u)) do
                                    addFoundCode(code, "GC:Upvalue")
                                end
                            elseif type(u) == "table" then
                                scanTableStrings(u, "GC:UpvalTable", 1, visited)
                            end
                        end
                    end
                end)
            end
        end
    end)
    State.IsScanning = false
end

-- ===== 3. BẮT CHAT & REMOTE =====
local function setupChatHook()
    pcall(function()
        if TextChatService and TextChatService.MessageReceived then
            TextChatService.MessageReceived:Connect(function(msg)
                local txt = msg.Text or ""
                for code in pairs(extractCodesFromText(txt)) do
                    addFoundCode(code, "Chat")
                end
            end)
        end
    end)
    pcall(function()
        local chatEvents = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
        if chatEvents and chatEvents:FindFirstChild("OnMessageDoneFiltering") then
            chatEvents.OnMessageDoneFiltering.OnClientEvent:Connect(function(data)
                if type(data) == "table" and type(data.Message) == "string" then
                    for code in pairs(extractCodesFromText(data.Message)) do
                        addFoundCode(code, "Chat")
                    end
                end
            end)
        end
    end)
end

-- Học Remote Redeem qua hook __namecall
local function setupRemoteHook()
    if not hookmetamethod or not getnamecallmethod then return end
    pcall(function()
        local mt = getrawmetatable(game)
        if not mt then return end
        local oldNamecall = mt.__namecall
        setreadonly(mt, false)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local args = {...}
            if method == "FireServer" or method == "InvokeServer" then
                local rname = tostring(self):lower()
                if rname:find("redeem") or rname:find("code") or rname:find("claim") or rname:find("ugc") then
                    -- ghi nhận remote + kiểu tham số
                    State.LearnedRemote = self
                    if #args >= 1 and type(args[1]) == "string" then
                        State.LearnedArgsMode = 1
                    elseif #args >= 2 and type(args[2]) == "string" then
                        State.LearnedArgsMode = 2
                    else
                        State.LearnedArgsMode = 3
                    end
                    addLog("[Remote] Đã học: " .. tostring(self.Name))
                end
                -- Bắt mã nếu game gửi mã trong args
                for _, a in ipairs(args) do
                    if type(a) == "string" then
                        for code in pairs(extractCodesFromText(a)) do
                            addFoundCode(code, "RemoteArg")
                        end
                    end
                end
            end
            return oldNamecall(self, ...)
        end)
        setreadonly(mt, true)
    end)
end

-- ===== TÌM Ô NHẬP & NÚT REDEEM TRONG GAME =====
local function findRedeemUI()
    local textBox, btn
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return nil, nil end
    for _, obj in ipairs(pg:GetDescendants()) do
        if obj:IsDescendantOf(playerGui:FindFirstChild("FlexUGCGui") or pg) then continue end
        if obj:IsA("TextBox") and not textBox then
            local n = (obj.Name .. " " .. obj.PlaceholderText):lower()
            if n:find("code") or n:find("mã") or n:find("redeem") or n:find("nhập") then
                textBox = obj
            end
        end
        if obj:IsA("TextButton") and not btn then
            local t = obj.Text:lower()
            if t:find("redeem") or t:find("claim") or t:find("nhập") or t:find("submit") then
                btn = obj
            end
        end
    end
    if not textBox then
        for _, obj in ipairs(pg:GetDescendants()) do
            if obj:IsA("TextBox") then textBox = obj; break end
        end
    end
    return textBox, btn
end

-- ===== THỰC HIỆN NHẬP MÃ =====
local function redeemCode(code)
    if not code or code == "" then return false end
    State.FoundCodes[code] = "trying"
    if uiRefreshCallback then pcall(uiRefreshCallback) end

    -- 1. Ưu tiên Remote đã học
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
            addLog("[✓] Gửi Remote: " .. code)
            if uiRefreshCallback then pcall(uiRefreshCallback) end
            return true
        end
    end

    -- 2. Dùng GUI TextBox + Button
    local tb, btn = findRedeemUI()
    if tb and btn then
        pcall(function()
            tb.Text = code
            task.wait(0.15)
            if firesignal then
                firesignal(btn.MouseButton1Click)
                firesignal(btn.Activated)
            else
                btn:Click()
            end
        end)
        State.FoundCodes[code] = "tried"
        addLog("[✓] Nhập GUI: " .. code)
        if uiRefreshCallback then pcall(uiRefreshCallback) end
        return true
    end

    State.FoundCodes[code] = "tried"
    addLog("[!] Không thấy ô nhập/nút Redeem")
    if uiRefreshCallback then pcall(uiRefreshCallback) end
    return false
end

-- Quét tổng hợp
local function fullScan()
    if State.IsScanning then return end
    addLog("[*] Bắt đầu quét toàn bộ...")
    scanContainer(Workspace, "Workspace")
    scanContainer(ReplicatedStorage, "Replicated")
    scanContainer(playerGui, "PlayerGui")
    task.wait(0.1)
    scanGC()
    State.LastScan = os.clock()
    addLog("[*] Quét xong. Tổng mã: " .. tostring((function() local n=0 for _ in pairs(State.FoundCodes) do n+=1 end return n end)()))
end

-- ===== GIAO DIỆN HIỆN ĐẠI =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "FlexUGCGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = playerGui

local UIScale = Instance.new("UIScale", ScreenGui)
local baseScale, WindowSizeFactor = 1, 1
local function updateBaseScale()
    local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(400, 800)
    baseScale = math.clamp(vp.X / 430, 0.72, 0.95)
    UIScale.Scale = baseScale * WindowSizeFactor
end

-- Hàm kéo thả an toàn
local function makeDraggable(frame, handle)
    local dragging, dragInput, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("ImageButton") or input.Target:IsA("TextBox")) then
                return
            end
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
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- Toast
local ToastContainer = Instance.new("Frame", ScreenGui)
ToastContainer.Size = UDim2.new(0, 280, 0, 100); ToastContainer.Position = UDim2.new(0.5, -140, 0, 55)
ToastContainer.BackgroundTransparency = 1; ToastContainer.ZIndex = 60

local function notify(title, msg, color)
    color = color or Theme.Accent
    local toast = Instance.new("Frame", ToastContainer)
    toast.Size = UDim2.new(1, -16, 0, 42); toast.BackgroundColor3 = Theme.Panel
    toast.BackgroundTransparency = 0.05; toast.ZIndex = 61
    Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", toast); st.Color = color; st.Thickness = 1.2; st.Transparency = 0.3
    local t1 = Instance.new("TextLabel", toast); t1.BackgroundTransparency = 1
    t1.Position = UDim2.new(0, 12, 0, 4); t1.Size = UDim2.new(1, -16, 0, 18)
    t1.Text = title; t1.TextColor3 = Theme.Text; t1.Font = Enum.Font.GothamBold; t1.TextSize = 12
    t1.TextXAlignment = Enum.TextXAlignment.Left
    local t2 = Instance.new("TextLabel", toast); t2.BackgroundTransparency = 1
    t2.Position = UDim2.new(0, 12, 0, 21); t2.Size = UDim2.new(1, -16, 0, 16)
    t2.Text = msg; t2.TextColor3 = Theme.SubText; t2.Font = Enum.Font.Gotham; t2.TextSize = 10
    t2.TextXAlignment = Enum.TextXAlignment.Left
    toast.Position = UDim2.new(0, 0, 0, -45)
    TweenService:Create(toast, TweenInfo.new(0.2), {Position = UDim2.new(0, 0, 0, 4)}):Play()
    task.delay(2.2, function()
        TweenService:Create(toast, TweenInfo.new(0.2), {Position = UDim2.new(0, 0, 0, -45), BackgroundTransparency = 1}):Play()
        task.wait(0.2); toast:Destroy()
    end)
end

-- FAB
local FAB = Instance.new("TextButton", ScreenGui)
FAB.Size = UDim2.fromOffset(48, 48); FAB.Position = UDim2.new(0, 12, 0, 12)
FAB.BackgroundColor3 = Theme.Accent; FAB.Text = "⚡"; FAB.TextColor3 = Color3.new(1,1,1)
FAB.TextSize = 22; FAB.Font = Enum.Font.GothamBold; FAB.ZIndex = 50
Instance.new("UICorner", FAB).CornerRadius = UDim.new(1, 0)
local fabMoved, fabStartPos, fabStartInput = false, nil, nil
FAB.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        fabMoved = false; fabStartPos = FAB.Position; fabStartInput = input.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if fabStartInput and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - fabStartInput
        if delta.Magnitude > 8 then
            fabMoved = true
            FAB.Position = UDim2.new(fabStartPos.X.Scale, fabStartPos.X.Offset + delta.X, fabStartPos.Y.Scale, fabStartPos.Y.Offset + delta.Y)
        end
    end
end)
UserInputService.InputEnded:Connect(function(input) if fabStartInput then fabStartInput = nil end end)

-- MiniBar
local MiniBar = Instance.new("Frame", ScreenGui)
MiniBar.Size = UDim2.fromOffset(180, 36); MiniBar.Position = UDim2.new(0.5, -90, 0, 12)
MiniBar.BackgroundColor3 = Theme.Panel; MiniBar.Visible = false; MiniBar.ZIndex = 12
Instance.new("UICorner", MiniBar).CornerRadius = UDim.new(1, 0)
local mst = Instance.new("UIStroke", MiniBar); mst.Color = Theme.Accent; mst.Thickness = 1.2; mst.Transparency = 0.3
makeDraggable(MiniBar, MiniBar)
local MiniTitle = Instance.new("TextLabel", MiniBar); MiniTitle.BackgroundTransparency = 1
MiniTitle.Position = UDim2.new(0, 12, 0, 0); MiniTitle.Size = UDim2.new(1, -76, 1, 0)
MiniTitle.Text = "Flex UGC Scanner"; MiniTitle.TextColor3 = Theme.Text
MiniTitle.Font = Enum.Font.GothamBold; MiniTitle.TextSize = 11; MiniTitle.TextXAlignment = Enum.TextXAlignment.Left
local ExpandBtn = Instance.new("TextButton", MiniBar)
ExpandBtn.Size = UDim2.fromOffset(52, 24); ExpandBtn.Position = UDim2.new(1, -56, 0.5, -12)
ExpandBtn.BackgroundColor3 = Theme.Accent; ExpandBtn.Text = "+ Mở"; ExpandBtn.TextColor3 = Color3.new(1,1,1)
ExpandBtn.TextSize = 11; ExpandBtn.Font = Enum.Font.GothamBold
Instance.new("UICorner", ExpandBtn).CornerRadius = UDim.new(0, 8)

-- Main Window
local Window = Instance.new("Frame", ScreenGui)
Window.Size = UDim2.fromOffset(340, 440); Window.Position = UDim2.new(0.5, -170, 0.5, -220)
Window.BackgroundColor3 = Theme.Bg; Window.BorderSizePixel = 0; Window.ClipsDescendants = true; Window.ZIndex = 10
Instance.new("UICorner", Window).CornerRadius = UDim.new(0, 14)
local ws = Instance.new("UIStroke", Window); ws.Color = Theme.Stroke; ws.Thickness = 1.2

-- Header
local Header = Instance.new("Frame", Window)
Header.Size = UDim2.new(1, 0, 0, 44); Header.BackgroundColor3 = Theme.Panel; Header.BorderSizePixel = 0; Header.ZIndex = 11
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 14)
makeDraggable(Window, Header)
local Title = Instance.new("TextLabel", Header); Title.BackgroundTransparency = 1
Title.Position = UDim2.new(0, 12, 0, 4); Title.Size = UDim2.new(1, -110, 0, 18)
Title.Text = "FLEX UGC AUTO SCANNER v7"; Title.TextColor3 = Theme.Text
Title.Font = Enum.Font.GothamBold; Title.TextSize = 11; Title.TextXAlignment = Enum.TextXAlignment.Left
local SubTitle = Instance.new("TextLabel", Header); SubTitle.BackgroundTransparency = 1
SubTitle.Position = UDim2.new(0, 12, 0, 22); SubTitle.Size = UDim2.new(1, -110, 0, 14)
SubTitle.Text = "Tự quét mã từ Map / GUI / Bộ nhớ / Chat"; SubTitle.TextColor3 = Theme.SubText
SubTitle.Font = Enum.Font.Gotham; SubTitle.TextSize = 9; SubTitle.TextXAlignment = Enum.TextXAlignment.Left

local SizeBtn = Instance.new("TextButton", Header); SizeBtn.Size = UDim2.fromOffset(26, 26)
SizeBtn.Position = UDim2.new(1, -88, 0.5, -13); SizeBtn.BackgroundColor3 = Theme.Card
SizeBtn.Text = "⤢"; SizeBtn.TextColor3 = Theme.Text; SizeBtn.TextSize = 13; SizeBtn.Font = Enum.Font.GothamBold; SizeBtn.ZIndex = 13
Instance.new("UICorner", SizeBtn).CornerRadius = UDim.new(0, 7)

local MinBtn = Instance.new("TextButton", Header); MinBtn.Size = UDim2.fromOffset(26, 26)
MinBtn.Position = UDim2.new(1, -60, 0.5, -13); MinBtn.BackgroundColor3 = Theme.Card
MinBtn.Text = "—"; MinBtn.TextColor3 = Theme.Text; MinBtn.TextSize = 14; MinBtn.Font = Enum.Font.GothamBold; MinBtn.ZIndex = 13
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 7)

local CloseBtn = Instance.new("TextButton", Header); CloseBtn.Size = UDim2.fromOffset(26, 26)
CloseBtn.Position = UDim2.new(1, -32, 0.5, -13); CloseBtn.BackgroundColor3 = Theme.Card
CloseBtn.Text = "×"; CloseBtn.TextColor3 = Theme.Danger; CloseBtn.TextSize = 16; CloseBtn.Font = Enum.Font.GothamBold; CloseBtn.ZIndex = 13
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 7)

-- Tabs
local TabBar = Instance.new("ScrollingFrame", Window)
TabBar.Position = UDim2.new(0, 8, 0, 50); TabBar.Size = UDim2.new(1, -16, 0, 30)
TabBar.BackgroundTransparency = 1; TabBar.BorderSizePixel = 0; TabBar.ScrollBarThickness = 0
TabBar.ScrollingDirection = Enum.ScrollingDirection.X; TabBar.AutomaticCanvasSize = Enum.AutomaticSize.X
local tabLay = Instance.new("UIListLayout", TabBar); tabLay.FillDirection = Enum.FillDirection.Horizontal; tabLay.Padding = UDim.new(0, 5)

local ContentHolder = Instance.new("Frame", Window)
ContentHolder.Position = UDim2.new(0, 8, 0, 84); ContentHolder.Size = UDim2.new(1, -16, 1, -92)
ContentHolder.BackgroundTransparency = 1

local TabFrames, TabButtons = {}, {}
local function createTab(name)
    local btn = Instance.new("TextButton", TabBar)
    btn.Size = UDim2.fromOffset(90, 26); btn.BackgroundColor3 = Theme.Card
    btn.Text = name; btn.TextColor3 = Theme.SubText; btn.TextSize = 11; btn.Font = Enum.Font.GothamBold
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)

    local frame = Instance.new("ScrollingFrame", ContentHolder)
    frame.Size = UDim2.fromScale(1, 1); frame.BackgroundTransparency = 1; frame.BorderSizePixel = 0
    frame.ScrollBarThickness = 4; frame.ScrollBarImageColor3 = Theme.Accent
    frame.AutomaticCanvasSize = Enum.AutomaticSize.Y; frame.Visible = false
    local pad = Instance.new("UIPadding", frame); pad.PaddingBottom = UDim.new(0, 16)
    local lay = Instance.new("UIListLayout", frame); lay.Padding = UDim.new(0, 6); lay.SortOrder = Enum.SortOrder.LayoutOrder

    TabButtons[name], TabFrames[name] = btn, frame
    btn.MouseButton1Click:Connect(function()
        for n, f in pairs(TabFrames) do f.Visible = (n == name) end
        for n, b in pairs(TabButtons) do
            TweenService:Create(b, TweenInfo.new(0.12), {
                BackgroundColor3 = (n == name) and Theme.Accent or Theme.Card,
                TextColor3 = (n == name) and Color3.new(1,1,1) or Theme.SubText
            }):Play()
        end
    end)
    return frame
end

local function addSection(parent, text)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(1, -4, 0, 20); lbl.BackgroundTransparency = 1
    lbl.Text = "  " .. text:upper(); lbl.TextColor3 = Theme.Accent
    lbl.TextSize = 10; lbl.Font = Enum.Font.GothamBold; lbl.TextXAlignment = Enum.TextXAlignment.Left
end

local function addToggle(parent, text, default, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, -4, 0, 38); card.BackgroundColor3 = Theme.Card; card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local lbl = Instance.new("TextLabel", card); lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 10, 0, 0); lbl.Size = UDim2.new(1, -64, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 12
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    local track = Instance.new("Frame", card); track.Size = UDim2.fromOffset(38, 20)
    track.Position = UDim2.new(1, -48, 0.5, -10); track.BackgroundColor3 = Color3.fromRGB(50, 60, 82); track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
    local knob = Instance.new("Frame", track); knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new(0, 3, 0.5, -7); knob.BackgroundColor3 = Color3.new(1,1,1); knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
    local hit = Instance.new("TextButton", card); hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""
    local on = default or false
    local function render(anim)
        local gt = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        local gp = on and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
        if anim then
            TweenService:Create(track, TweenInfo.new(0.15), {BackgroundColor3 = gt}):Play()
            TweenService:Create(knob, TweenInfo.new(0.15, Enum.EasingStyle.Back), {Position = gp}):Play()
        else track.BackgroundColor3 = gt; knob.Position = gp end
    end
    render(false)
    hit.MouseButton1Click:Connect(function()
        on = not on; render(true)
        if callback then callback(on) end
    end)
end

local function addButton(parent, text, callback, accent)
    local btn = Instance.new("TextButton", parent)
    btn.Size = UDim2.new(1, -4, 0, 34); btn.BackgroundColor3 = Theme.Card
    btn.Text = "   " .. text; btn.TextColor3 = Theme.Text; btn.TextSize = 12
    btn.Font = Enum.Font.GothamBold; btn.TextXAlignment = Enum.TextXAlignment.Left
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)
    local st = Instance.new("UIStroke", btn); st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.4
    btn.MouseButton1Click:Connect(function() if callback then callback() end end)
end

-- ===== CÁC TAB =====
local TabScan = createTab("Quét Mã")
local TabCodes = createTab("Mã Tìm Được")
local TabLog = createTab("Nhật Ký")

-- TAB 1: QUÉT
addSection(TabScan, "Điều khiển quét")
addButton(TabScan, "🔍 QUÉT TOÀN BỘ NGAY (Map + GUI + Bộ nhớ)", function()
    task.spawn(function()
        fullScan()
        notify("Quét xong", "Đã quét Workspace, GUI, GC và Chat", Theme.Success)
    end)
end, Theme.Accent)

addToggle(TabScan, "Tự động quét liên tục (mỗi 3 giây)", true, function(v)
    State.AutoScan = v
end)

addToggle(TabScan, "Tự động nhập mã tìm được (Auto Redeem)", false, function(v)
    State.AutoRedeem = v
    if v then notify("Auto Redeem", "Bật tự động nhập mã", Theme.Gold) end
end)

addToggle(TabScan, "Dùng Remote trực tiếp (nếu học được)", true, function(v)
    State.UseRemote = v
end)

addButton(TabScan, "🧹 Xóa danh sách mã & bộ nhớ đệm", function()
    State.FoundCodes, State.Queue = {}, {}
    if uiRefreshCallback then pcall(uiRefreshCallback) end
    notify("Đã xóa", "Danh sách mã đã được làm trống", Theme.Danger)
end, Theme.Danger)

addSection(TabScan, "Thông tin quét")
local InfoLabel = Instance.new("TextLabel", TabScan)
InfoLabel.Size = UDim2.new(1, -4, 0, 50); InfoLabel.BackgroundColor3 = Theme.Card
InfoLabel.TextColor3 = Theme.SubText; InfoLabel.TextSize = 11; InfoLabel.Font = Enum.Font.Gotham
InfoLabel.TextWrapped = true; InfoLabel.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", InfoLabel).CornerRadius = UDim.new(0, 9)
local padInfo = Instance.new("UIPadding", InfoLabel); padInfo.PaddingLeft = UDim.new(0, 8); padInfo.PaddingTop = UDim.new(0, 4)

local function updateInfo()
    local total = 0
    for _ in pairs(State.FoundCodes) do total += 1 end
    InfoLabel.Text = string.format(
        "  Trạng thái: %s\n  Mã tìm thấy: %d | Hàng đợi: %d\n  Remote đã học: %s",
        State.IsScanning and "Đang quét..." or (State.AutoScan and "Tự động quét" or "Chờ lệnh"),
        total, #State.Queue,
        State.LearnedRemote and tostring(State.LearnedRemote.Name) or "Chưa có"
    )
end
updateInfo()

-- TAB 2: DANH SÁCH MÃ
addSection(TabCodes, "Mã tự động phát hiện")
local CodeListFrame = Instance.new("Frame", TabCodes)
CodeListFrame.Size = UDim2.new(1, -4, 0, 230); CodeListFrame.BackgroundColor3 = Theme.Card
CodeListFrame.BorderSizePixel = 0; Instance.new("UICorner", CodeListFrame).CornerRadius = UDim.new(0, 9)
local CodeScroll = Instance.new("ScrollingFrame", CodeListFrame)
CodeScroll.Size = UDim2.new(1, -8, 1, -8); CodeScroll.Position = UDim2.new(0, 4, 0, 4)
CodeScroll.BackgroundTransparency = 1; CodeScroll.BorderSizePixel = 0
CodeScroll.ScrollBarThickness = 3; CodeScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local CodeLayout = Instance.new("UIListLayout", CodeScroll); CodeLayout.Padding = UDim.new(0, 4)

local function refreshCodeList()
    for _, ch in ipairs(CodeScroll:GetChildren()) do
        if ch:IsA("Frame") or ch:IsA("TextLabel") then ch:Destroy() end
    end
    local list = {}
    for code in pairs(State.FoundCodes) do table.insert(list, code) end
    table.sort(list)
    if #list == 0 then
        local empty = Instance.new("TextLabel", CodeScroll)
        empty.Size = UDim2.new(1, -6, 0, 24); empty.BackgroundTransparency = 1
        empty.Text = "  Chưa tìm thấy mã nào. Bấm 'Quét toàn bộ ngay'!"; empty.TextColor3 = Theme.SubText
        empty.Font = Enum.Font.Gotham; empty.TextSize = 11; empty.TextXAlignment = Enum.TextXAlignment.Left
        return
    end
    for _, code in ipairs(list) do
        local status = State.FoundCodes[code]
        local row = Instance.new("Frame", CodeScroll)
        row.Size = UDim2.new(1, -4, 0, 26); row.BackgroundColor3 = Theme.Panel; row.BorderSizePixel = 0
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)
        local dot = Instance.new("Frame", row); dot.Size = UDim2.fromOffset(6, 6)
        dot.Position = UDim2.new(0, 8, 0.5, -3); dot.BorderSizePixel = 0
        dot.BackgroundColor3 = (status == "tried" and Theme.Success) or (status == "trying" and Theme.Gold) or Theme.Accent
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
        local lbl = Instance.new("TextLabel", row); lbl.BackgroundTransparency = 1
        lbl.Position = UDim2.new(0, 18, 0, 0); lbl.Size = UDim2.new(1, -70, 1, 0)
        lbl.Text = code; lbl.TextColor3 = Theme.Text; lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        local btn = Instance.new("TextButton", row)
        btn.Size = UDim2.fromOffset(44, 20); btn.Position = UDim2.new(1, -48, 0.5, -10)
        btn.BackgroundColor3 = Theme.Accent; btn.Text = "Nhập"; btn.TextColor3 = Color3.new(1,1,1)
        btn.TextSize = 10; btn.Font = Enum.Font.GothamBold
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
        btn.MouseButton1Click:Connect(function()
            task.spawn(function() redeemCode(code) end)
        end)
    end
end

uiRefreshCallback = function()
    refreshCodeList()
    updateInfo()
    refreshLogs()
end

addButton(TabCodes, "📥 Nhập tất cả mã tìm được ngay", function()
    task.spawn(function()
        for code, status in pairs(State.FoundCodes) do
            if status == "new" then
                redeemCode(code)
                task.wait(State.WaitTime)
            end
        end
        notify("Hoàn tất", "Đã thử nhập toàn bộ mã mới tìm được", Theme.Success)
    end)
end, Theme.Success)

-- TAB 3: NHẬT KÝ
addSection(TabLog, "Hoạt động gần đây")
local LogFrame = Instance.new("Frame", TabLog)
LogFrame.Size = UDim2.new(1, -4, 0, 240); LogFrame.BackgroundColor3 = Theme.Card
LogFrame.BorderSizePixel = 0; Instance.new("UICorner", LogFrame).CornerRadius = UDim.new(0, 9)
local LogScroll = Instance.new("ScrollingFrame", LogFrame)
LogScroll.Size = UDim2.new(1, -8, 1, -8); LogScroll.Position = UDim2.new(0, 4, 0, 4)
LogScroll.BackgroundTransparency = 1; LogScroll.BorderSizePixel = 0
LogScroll.ScrollBarThickness = 3; LogScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
local LogLayout = Instance.new("UIListLayout", LogScroll); LogLayout.Padding = UDim.new(0, 3)

local function refreshLogs()
    if not LogScroll then return end
    for _, ch in ipairs(LogScroll:GetChildren()) do
        if ch:IsA("TextLabel") then ch:Destroy() end
    end
    for _, line in ipairs(State.Logs) do
        local l = Instance.new("TextLabel", LogScroll)
        l.Size = UDim2.new(1, -4, 0, 18); l.BackgroundTransparency = 1
        l.Text = line; l.TextColor3 = Theme.SubText; l.Font = Enum.Font.Code; l.TextSize = 10
        l.TextXAlignment = Enum.TextXAlignment.Left
    end
end

-- ===== QUẢN LÝ THU NHỎ / ĐÓNG =====
local UIMode = "normal"
local function setUIMode(mode)
    UIMode = mode
    if mode == "normal" then
        Window.Visible = true; MiniBar.Visible = false; FAB.Text = "⚡"
    elseif mode == "minimized" then
        Window.Visible = false; MiniBar.Visible = true; FAB.Text = "☰"
    else
        Window.Visible = false; MiniBar.Visible = false; FAB.Text = "⚡"
    end
end

FAB.MouseButton1Click:Connect(function()
    if fabMoved then fabMoved = false; return end
    setUIMode(UIMode == "normal" and "closed" or "normal")
end)
MinBtn.MouseButton1Click:Connect(function() setUIMode("minimized") end)
ExpandBtn.MouseButton1Click:Connect(function() setUIMode("normal") end)
CloseBtn.MouseButton1Click:Connect(function()
    setUIMode("closed")
    notify("Đã ẩn", "Bấm nút ⚡ để mở lại menu", Theme.Accent)
end)

local sizeSteps, sizeIdx = {"Nhỏ", "Vừa", "Lớn"}, 2
SizeBtn.MouseButton1Click:Connect(function()
    sizeIdx += 1; if sizeIdx > #sizeSteps then sizeIdx = 1 end
    local m = sizeSteps[sizeIdx]
    WindowSizeFactor = (m == "Nhỏ" and 0.82) or (m == "Vừa" and 1) or 1.16
    updateBaseScale()
    notify("Kích thước", "Cỡ menu: " .. m, Theme.Accent)
end)

-- Chọn tab mặc định
TabFrames["Quét Mã"].Visible = true
TabButtons["Quét Mã"].BackgroundColor3 = Theme.Accent
TabButtons["Quét Mã"].TextColor3 = Color3.new(1,1,1)

if Workspace.CurrentCamera then
    Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateBaseScale)
end
updateBaseScale()

-- ===== KHỞI TẠO HOOKS & VÒNG LẶP =====
setupChatHook()
setupRemoteHook()

-- Vòng lặp tự động quét + tự động nhập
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
    end
end)

-- Quét lần đầu sau khi tải
task.delay(1, function()
    fullScan()
    notify("Flex UGC v7.0", "Đã quét tự động lần đầu! Xem tab 'Mã Tìm Được'.", Theme.Success)
end)

print("[Flex UGC Scanner v7.0] Đã tải! Tự quét Map/GUI/GC/Chat để tìm mã UGC.")
