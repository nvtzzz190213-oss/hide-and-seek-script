-- [[ OBBY FREE REWARDS v4.0 - AUTO DETECT CHECKPOINT & FIRE REMOTE ]]
-- Tự động dò checkpoint toàn Workspace + Gửi remote ServerEvent_GameManager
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
    AutoComplete = false,
    AntiAFK = true,
    Logs = {},
    CheckpointCache = {}
}

local function getHRP()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function addLog(msg)
    table.insert(State.Logs, 1, msg)
    if #State.Logs > 15 then table.remove(State.Logs) end
end

-- ===== 1. TỰ ĐỘNG DÒ CHECKPOINT TOÀN WORKSPACE =====
local function scanCheckpoints()
    State.CheckpointCache = {}
    local found = 0

    local function checkObject(obj)
        if obj:IsA("Model") or obj:IsA("BasePart") then
            local name = obj.Name:lower()
            -- Tìm các đối tượng có tên chứa số hoặc từ khóa checkpoint
            if name:match("%d+") or name:find("checkpoint") or name:find("stage") or name:find("level") then
                -- Ưu tiên các đối tượng có số thứ tự
                local num = tonumber(name:match("%d+"))
                if num then
                    -- Lấy BasePart bên trong
                    local part = nil
                    if obj:IsA("BasePart") then
                        part = obj
                    elseif obj:IsA("Model") then
                        part = obj:FindFirstChildWhichIsA("BasePart")
                        if not part then
                            for _, d in ipairs(obj:GetDescendants()) do
                                if d:IsA("BasePart") then part = d; break end
                            end
                        end
                    end
                    if part then
                        if not State.CheckpointCache[num] then
                            State.CheckpointCache[num] = part
                            found += 1
                        end
                    end
                end
            end
        end
    end

    -- Quét toàn bộ Workspace
    for _, obj in ipairs(Workspace:GetDescendants()) do
        checkObject(obj)
    end

    -- Sắp xếp theo số thứ tự
    local sorted = {}
    for num, part in pairs(State.CheckpointCache) do
        table.insert(sorted, {num = num, part = part})
    end
    table.sort(sorted, function(a, b) return a.num < b.num end)
    State.CheckpointCache = sorted

    addLog("[*] Tìm thấy " .. found .. " checkpoint trong Workspace")
    return found
end

-- ===== 2. TELEPORT CHECKPOINT =====
local function teleportToCheckpoint(index)
    if #State.CheckpointCache == 0 then
        scanCheckpoints()
    end
    local target = nil
    for _, item in ipairs(State.CheckpointCache) do
        if item.num == index then
            target = item.part
            break
        end
    end
    if not target then
        -- Nếu không tìm thấy đúng số, thử lấy checkpoint gần nhất
        if #State.CheckpointCache > 0 then
            target = State.CheckpointCache[1].part
        end
    end
    if not target then
        addLog("[!] Không tìm thấy checkpoint " .. index)
        return false
    end

    local hrp = getHRP()
    if not hrp then return false end
    hrp.CFrame = target.CFrame + Vector3.new(0, 5, 0)
    addLog("[✓] Tele checkpoint " .. index)
    return true
end

-- ===== 3. GỬI REMOTE HOÀN THÀNH OBBY =====
local function fireCompletionRemote()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    if not remotes then
        addLog("[!] Không tìm thấy Remotes")
        return false
    end
    local remote = remotes:FindFirstChild("ServerEvent_GameManager")
    if not remote then
        addLog("[!] Không tìm thấy ServerEvent_GameManager")
        return false
    end

    -- Gửi theo cơ chế đã được xác định từ cộng đồng
    for i = 1, 12 do
        local args = { [1] = 27, [2] = tostring(i) }
        pcall(function()
            remote:FireServer(table.unpack(args))
        end)
    end
    addLog("[✓] Đã gửi remote hoàn thành (12 lần)")
    return true
end

-- ===== 4. VÒNG LẶP TỰ ĐỘNG =====
task.spawn(function()
    while task.wait(0.2) do
        if State.AutoTeleport then
            -- Tự động teleport qua các checkpoint đã tìm thấy
            for i, item in ipairs(State.CheckpointCache) do
                if not State.AutoTeleport then break end
                local hrp = getHRP()
                if hrp then
                    hrp.CFrame = item.part.CFrame + Vector3.new(0, 5, 0)
                end
                task.wait(State.TeleportDelay)
            end
            if State.AutoTeleport then
                State.AutoTeleport = false
                State.AutoComplete = true
                addLog("[✓] Đã duyệt hết checkpoint!")
            end
        end
    end
end)

task.spawn(function()
    while task.wait(2) do
        if State.AutoComplete then
            fireCompletionRemote()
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
HTitle.Size = UDim2.new(1, -42, 1, 0); HTitle.Text = "OBBY FREE REWARDS v4"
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
        scanCheckpoints()
        addLog("[*] Bắt đầu teleport checkpoint...")
    end
end)

addButton("⚡ Teleport đến Checkpoint hiện tại", function()
    if #State.CheckpointCache == 0 then scanCheckpoints() end
    if #State.CheckpointCache > 0 then
        teleportToCheckpoint(State.CheckpointCache[1].num)
    else
        addLog("[!] Không tìm thấy checkpoint nào")
    end
end, Theme.Accent)

addToggle("Tự động gửi sự kiện hoàn thành", false, function(v)
    State.AutoComplete = v
    if v then
        addLog("[*] Bắt đầu gửi sự kiện hoàn thành...")
    end
end)

addButton("🏁 Gửi sự kiện hoàn thành ngay", function()
    fireCompletionRemote()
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
addLog("[✓] Đã tải Obby Auto v4.0 (Tự dò Checkpoint & Remote chuẩn)")
refreshLog()
print("[Obby Free Rewards v4.0] Đã tải! Tự động dò Checkpoint và gửi Remote chuẩn.")
