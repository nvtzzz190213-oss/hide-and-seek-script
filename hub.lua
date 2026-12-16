-- [[ OBBY FREE REWARDS v3.0 - AUTO DETECT REMOTE & TELEPORT ]]
-- Tự động dò tìm RemoteEvent và thử gửi sự kiện hoàn thành
-- Delta Executor (Mobile + PC) | Tiếng Việt

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
if playerGui and playerGui:FindFirstChild("ObbyAutoGui") then
    playerGui.ObbyAutoGui:Destroy()
end

local Theme = {
    Bg      = Color3.fromRGB(13, 16, 23),
    Panel   = Color3.fromRGB(20, 25, 36),
    Card    = Color3.fromRGB(28, 34, 48),
    Accent  = Color3.fromRGB(88, 166, 255),
    Success = Color3.fromRGB(46, 204, 113),
    Danger  = Color3.fromRGB(231, 76, 60),
    Text    = Color3.fromRGB(242, 246, 255),
    Sub     = Color3.fromRGB(148, 163, 184),
    Stroke  = Color3.fromRGB(48, 58, 80)
}

local State = {
    AutoTeleport = false,
    TeleportDelay = 0.8,
    CurrentCheckpoint = 1,
    MaxCheckpoint = 70,
    AutoComplete = false,
    AntiAFK = true,
    Logs = {},
    FoundRemotes = {}
}

local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 15 then table.remove(State.Logs) end
end

-- ===== 1. TỰ ĐỘNG DÒ REMOTE (KHÔNG PHỤ THUỘC TÊN) =====
local function scanForRemotes()
    State.FoundRemotes = {}
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            -- Ưu tiên các remote có tên liên quan đến hoàn thành, obby, nhận thưởng
            local name = obj.Name:lower()
            if name:find("complete") or name:find("obby") or name:find("finish")
            or name:find("reward") or name:find("claim") or name:find("win")
            or name:find("event") or name:find("game") then
                table.insert(State.FoundRemotes, obj)
            end
        end
    end
    -- Nếu không tìm thấy remote nào khớp, thử lấy tất cả RemoteEvent
    if #State.FoundRemotes == 0 then
        for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
            if obj:IsA("RemoteEvent") then
                table.insert(State.FoundRemotes, obj)
            end
        end
    end
    addLog("[*] Tìm thấy " .. #State.FoundRemotes .. " remote tiềm năng")
end

-- ===== 2. GỬI SỰ KIỆN HOÀN THÀNH QUA NHIỀU KIỂU =====
local function fireCompletionEvents()
    if #State.FoundRemotes == 0 then
        scanForRemotes()
    end

    -- Các bộ tham số mẫu từ cộng đồng (đã bao gồm cả dạng của ServerEvent_GameManager)
    local argSets = {
        {17, "complete the obby", 22, 100, true}, -- Dạng cũ
        {27, "1"}, {27, "2"}, {27, "3"}, {27, "4"}, {27, "5"}, {27, "6"},
        {27, "7"}, {27, "8"}, {27, "9"}, {27, "10"}, {27, "11"}, {27, "12"}, -- Dạng ServerEvent_GameManager
        {1, "complete"}, {}, {true}, {1}
    }

    for _, remote in ipairs(State.FoundRemotes) do
        for _, args in ipairs(argSets) do
            pcall(function()
                if remote:IsA("RemoteEvent") then
                    remote:FireServer(table.unpack(args))
                else
                    remote:InvokeServer(table.unpack(args))
                end
            end)
        end
    end
    addLog("[✓] Đã thử gửi qua " .. #State.FoundRemotes .. " remote")
end

-- ===== 3. TELEPORT CHECKPOINT =====
local function teleportToCheckpoint(index)
    local checkpoints = Workspace:FindFirstChild("Checkpoints")
    if not checkpoints then
        addLog("[!] Không tìm thấy workspace.Checkpoints")
        return false
    end
    local model = checkpoints:FindFirstChild(tostring(index))
    if not model then
        for _, obj in ipairs(checkpoints:GetChildren()) do
            if obj.Name:find(tostring(index)) then
                model = obj
                break
            end
        end
    end
    if not model then
        addLog("[!] Không tìm thấy checkpoint " .. index)
        return false
    end
    local part = model:FindFirstChildWhichIsA("BasePart")
    if not part then
        for _, d in ipairs(model:GetDescendants()) do
            if d:IsA("BasePart") then part = d; break end
        end
    end
    if not part then return false end

    local hrp = getHRP()
    if not hrp then return false end
    hrp.CFrame = part.CFrame + Vector3.new(0, 5, 0)
    addLog("[✓] Tele checkpoint " .. index)
    return true
end

-- ===== 4. VÒNG LẶP TỰ ĐỘNG =====
task.spawn(function()
    while task.wait(0.2) do
        if State.AutoTeleport then
            local nextIndex = State.CurrentCheckpoint
            if nextIndex > State.MaxCheckpoint then
                State.AutoTeleport = false
                State.AutoComplete = true
                addLog("[✓] Đã duyệt hết checkpoint!")
                break
            end
            local ok = teleportToCheckpoint(nextIndex)
            if ok then
                State.CurrentCheckpoint = nextIndex + 1
            end
            task.wait(State.TeleportDelay)
        end
    end
end)

task.spawn(function()
    while task.wait(2) do
        if State.AutoComplete then
            fireCompletionEvents()
            task.wait(1)
        end
    end
end)

-- ===== 5. ANTI-AFK =====
pcall(function()
    LocalPlayer.Idled:Connect(function()
        if State.AntiAFK then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end
    end)
end)

-- ===== 6. GIAO DIỆN =====
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ObbyAutoGui"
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

local activeDrag = nil
local function makeDraggable(frame, handle)
    local startPos, startInput
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and (input.Target:IsA("TextButton") or input.Target:IsA("TextBox")) then return end
            startPos = frame.Position
            startInput = input.Position
            activeDrag = {frame = frame, startPos = startPos, startInput = startInput}
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then activeDrag = nil end
            end)
        end
    end)
end
UserInputService.InputChanged:Connect(function(input)
    if activeDrag and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - activeDrag.startInput
        activeDrag.frame.Position = UDim2.new(activeDrag.startPos.X.Scale, activeDrag.startPos.X.Offset + d.X, activeDrag.startPos.Y.Scale, activeDrag.startPos.Y.Offset + d.Y)
    end
end)

local ToggleBar = Instance.new("Frame", ScreenGui)
ToggleBar.Size = UDim2.fromOffset(120, 32)
ToggleBar.Position = UDim2.new(0, 12, 0, 12)
ToggleBar.BackgroundColor3 = Theme.Panel
ToggleBar.BorderSizePixel = 0
ToggleBar.ZIndex = 50
Instance.new("UICorner", ToggleBar).CornerRadius = UDim.new(0, 8)
local tbs = Instance.new("UIStroke", ToggleBar)
tbs.Color = Theme.Accent; tbs.Thickness = 1.2; tbs.Transparency = 0.25
makeDraggable(ToggleBar, ToggleBar)

local ToggleDot = Instance.new("Frame", ToggleBar)
ToggleDot.Size = UDim2.fromOffset(7, 7); ToggleDot.Position = UDim2.new(0, 9, 0.5, -3)
ToggleDot.BackgroundColor3 = Theme.Success; ToggleDot.BorderSizePixel = 0
Instance.new("UICorner", ToggleDot).CornerRadius = UDim.new(1, 0)

local ToggleText = Instance.new("TextLabel", ToggleBar)
ToggleText.BackgroundTransparency = 1; ToggleText.Position = UDim2.new(0, 22, 0, 0)
ToggleText.Size = UDim2.new(1, -26, 1, 0); ToggleText.Text = "☰ OBBY AUTO"
ToggleText.TextColor3 = Theme.Text; ToggleText.Font = Enum.Font.GothamBold; ToggleText.TextSize = 11
ToggleText.TextXAlignment = Enum.TextXAlignment.Left

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size = UDim2.fromOffset(260, 300)
MainFrame.Position = UDim2.new(0.5, -130, 0.5, -150)
MainFrame.BackgroundColor3 = Theme.Bg
MainFrame.BorderSizePixel = 0; MainFrame.ClipsDescendants = true; MainFrame.ZIndex = 10
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 12)
local mfs = Instance.new("UIStroke", MainFrame); mfs.Color = Theme.Stroke; mfs.Thickness = 1.2

local Header = Instance.new("Frame", MainFrame)
Header.Size = UDim2.new(1, 0, 0, 34); Header.BackgroundColor3 = Theme.Panel; Header.BorderSizePixel = 0; Header.ZIndex = 11
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 12)
makeDraggable(MainFrame, Header)

local HTitle = Instance.new("TextLabel", Header)
HTitle.BackgroundTransparency = 1; HTitle.Position = UDim2.new(0, 10, 0, 0)
HTitle.Size = UDim2.new(1, -42, 1, 0); HTitle.Text = "OBBY FREE REWARDS v3"
HTitle.TextColor3 = Theme.Text; HTitle.Font = Enum.Font.GothamBold; HTitle.TextSize = 11
HTitle.TextXAlignment = Enum.TextXAlignment.Left

local CloseX = Instance.new("TextButton", Header)
CloseX.Size = UDim2.fromOffset(22, 22); CloseX.Position = UDim2.new(1, -28, 0.5, -11)
CloseX.BackgroundColor3 = Theme.Card; CloseX.Text = "×"; CloseX.TextColor3 = Theme.Danger
CloseX.TextSize = 15; CloseX.Font = Enum.Font.GothamBold; CloseX.ZIndex = 13
Instance.new("UICorner", CloseX).CornerRadius = UDim.new(0, 6)

local Content = Instance.new("ScrollingFrame", MainFrame)
Content.Position = UDim2.new(0, 8, 0, 40); Content.Size = UDim2.new(1, -16, 1, -48)
Content.BackgroundTransparency = 1; Content.BorderSizePixel = 0
Content.ScrollBarThickness = 3; Content.ScrollBarImageColor3 = Theme.Accent
Content.AutomaticCanvasSize = Enum.AutomaticSize.Y
local Lay = Instance.new("UIListLayout", Content); Lay.Padding = UDim.new(0, 6); Lay.SortOrder = Enum.SortOrder.LayoutOrder

local function addSection(text)
    local l = Instance.new("TextLabel", Content); l.Size = UDim2.new(1, 0, 0, 18)
    l.BackgroundTransparency = 1; l.Text = text:upper(); l.TextColor3 = Theme.Accent
    l.TextSize = 10; l.Font = Enum.Font.GothamBold; l.TextXAlignment = Enum.TextXAlignment.Left
end

local function addButton(text, cb, accent)
    local b = Instance.new("TextButton", Content); b.Size = UDim2.new(1, 0, 0, 30)
    b.BackgroundColor3 = Theme.Card; b.Text = "  " .. text; b.TextColor3 = Theme.Text
    b.TextSize = 11; b.Font = Enum.Font.GothamBold; b.TextXAlignment = Enum.TextXAlignment.Left
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
    local st = Instance.new("UIStroke", b); st.Color = accent or Theme.Stroke; st.Thickness = 1; st.Transparency = 0.45
    b.MouseButton1Click:Connect(function() if cb then cb() end end)
end

local function addToggle(text, default, cb)
    local card = Instance.new("Frame", Content); card.Size = UDim2.new(1, 0, 0, 34)
    card.BackgroundColor3 = Theme.Card; card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)

    local lbl = Instance.new("TextLabel", card); lbl.BackgroundTransparency = 1
    lbl.Position = UDim2.new(0, 8, 0, 0); lbl.Size = UDim2.new(1, -52, 1, 0)
    lbl.Text = text; lbl.TextColor3 = Theme.Text; lbl.Font = Enum.Font.Gotham; lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local track = Instance.new("Frame", card); track.Size = UDim2.fromOffset(34, 18)
    track.Position = UDim2.new(1, -42, 0.5, -9); track.BackgroundColor3 = Color3.fromRGB(50, 60, 82); track.BorderSizePixel = 0
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", track); knob.Size = UDim2.fromOffset(12, 12)
    knob.Position = UDim2.new(0, 3, 0.5, -6); knob.BackgroundColor3 = Color3.new(1,1,1); knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local hit = Instance.new("TextButton", card); hit.Size = UDim2.fromScale(1, 1); hit.BackgroundTransparency = 1; hit.Text = ""

    local on = default or false
    local function render()
        track.BackgroundColor3 = on and Theme.Accent or Color3.fromRGB(50, 60, 82)
        knob.Position = on and UDim2.new(1, -15, 0.5, -6) or UDim2.new(0, 3, 0.5, -6)
    end
    render()
    hit.MouseButton1Click:Connect(function()
        on = not on; render(); if cb then cb(on) end
    end)
end

addSection("Tự động hoàn thành")
addToggle("Tự động Teleport Checkpoint", false, function(v)
    State.AutoTeleport = v
    if v then
        State.CurrentCheckpoint = 1
        addLog("[*] Bắt đầu teleport checkpoint...")
    end
end)

addButton("⚡ Teleport đến Checkpoint hiện tại", function()
    teleportToCheckpoint(State.CurrentCheckpoint)
end, Theme.Accent)

addToggle("Tự động gửi sự kiện hoàn thành", false, function(v)
    State.AutoComplete = v
    if v then
        scanForRemotes()
        addLog("[*] Bắt đầu dò và gửi sự kiện hoàn thành...")
    end
end)

addButton("🏁 Gửi sự kiện hoàn thành ngay", function()
    scanForRemotes()
    fireCompletionEvents()
end, Theme.Success)

addSection("Cài đặt")
addToggle("Anti-AFK (Chống treo máy)", true, function(v) State.AntiAFK = v end)

local LogLabel = Instance.new("TextLabel", Content)
LogLabel.Size = UDim2.new(1, 0, 0, 80); LogLabel.BackgroundColor3 = Theme.Card
LogLabel.TextColor3 = Theme.Sub; LogLabel.TextSize = 9; LogLabel.Font = Enum.Font.Gotham
LogLabel.TextWrapped = true; LogLabel.TextXAlignment = Enum.TextXAlignment.Left
Instance.new("UICorner", LogLabel).CornerRadius = UDim.new(0, 7)
local lp = Instance.new("UIPadding", LogLabel); lp.PaddingLeft = UDim.new(0, 6); lp.PaddingTop = UDim.new(0, 3)

local function refreshLog()
    local text = ""
    for i = 1, math.min(#State.Logs, 5) do
        text = text .. State.Logs[i] .. "\n"
    end
    LogLabel.Text = text
end

task.spawn(function()
    while task.wait(0.5) do
        refreshLog()
    end
end)

local isOpen = true
local function setOpen(v)
    isOpen = v
    MainFrame.Visible = v
    ToggleText.Text = v and "☰ OBBY AUTO" or "✕ MỞ MENU"
end

local tbStartInput, tbMoved = nil, false
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false; tbStartInput = input.Position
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

setOpen(true)
addLog("[✓] Đã tải Obby Auto v3.0 (Tự dò Remote)")
refreshLog()
print("[Obby Free Rewards v3.0] Đã tải! Tự động dò Remote và Teleport Checkpoint.")
