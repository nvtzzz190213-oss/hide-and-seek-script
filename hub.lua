-- [[ HIDE & SEEK EXTREME - PREMIUM HUB (Tiếng Việt) ]] --
-- Giao diện: Velvet Library (Dark Glassmorphism)
-- Tương thích: Delta Executor (PC + Mobile)
-- Tác giả: (Tên của bạn)

-- ========== TẢI THƯ VIỆN GIAO DIỆN ==========
local Velvet = loadstring(game:HttpGet("https://raw.githubusercontent.com/DexCodeSX/Velvet/main/Library.lua"))()

-- ========== DỊCH VỤ ROBLOX ==========
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- ========== BIẾN TOÀN CỤC ==========
_G.ESP_Enabled = false
_G.Noclip_Enabled = false
_G.Invisible_Enabled = false
_G.InfiniteJump_Enabled = false
_G.AutoCollect_Enabled = false
_G.WalkSpeed_Value = 16
_G.JumpPower_Value = 50

-- ========== HÀM TIỆN ÍCH ==========

-- Tạo hiệu ứng ESP (làm nổi bật người chơi khác)
local function createESP(player)
    if player == LocalPlayer then return end
    local char = player.Character
    if not char or not char:FindFirstChild("HumanoidRootPart") then return end
    if char:FindFirstChild("ESP_Highlight") then return end

    local highlight = Instance.new("Highlight")
    highlight.Name = "ESP_Highlight"
    highlight.Adornee = char
    highlight.FillColor = Color3.fromRGB(255, 0, 0)
    highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
    highlight.FillTransparency = 0.5
    highlight.OutlineTransparency = 0
    highlight.Parent = char
end

-- Xóa tất cả ESP đang có
local function removeAllESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then
            local hl = player.Character:FindFirstChild("ESP_Highlight")
            if hl then hl:Destroy() end
        end
    end
end

-- Cập nhật trạng thái ESP
local function updateESP()
    if _G.ESP_Enabled then
        for _, player in ipairs(Players:GetPlayers()) do
            createESP(player)
        end
    else
        removeAllESP()
    end
end

-- Noclip (xuyên tường)
local function applyNoclip()
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and part.CanCollide then
            part.CanCollide = not _G.Noclip_Enabled
        end
    end
end

-- Tàng hình
local function applyInvisible()
    local char = LocalPlayer.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            part.LocalTransparencyModifier = _G.Invisible_Enabled and 1 or 0
        end
    end
end

-- Nhảy vô hạn
local function setupInfiniteJump()
    UserInputService.JumpRequest:Connect(function()
        if _G.InfiniteJump_Enabled then
            local char = LocalPlayer.Character
            if char and char:FindFirstChildOfClass("Humanoid") then
                char:FindFirstChildOfClass("Humanoid"):ChangeState("Jumping")
            end
        end
    end)
end

-- Tự động thu thập Credit / Coin
local function autoCollectLoop()
    task.spawn(function()
        while task.wait(1) do
            if not _G.AutoCollect_Enabled then continue end
            local char = LocalPlayer.Character
            if not char or not char:FindFirstChild("HumanoidRootPart") then continue end
            local hrp = char.HumanoidRootPart
            for _, obj in ipairs(workspace:GetDescendants()) do
                if obj:IsA("BasePart") and (obj.Name:lower():find("credit") or obj.Name:lower():find("coin")) then
                    if (obj.Position - hrp.Position).Magnitude < 50 then
                        hrp.CFrame = CFrame.new(obj.Position)
                    end
                end
            end
        end
    end)
end

-- ========== TẠO GIAO DIỆN ==========
local Window = Velvet:CreateWindow({
    Title = "Trung Tâm Hide & Seek",
    SubTitle = "Phiên bản: 1.0 | Tác giả: (Tên của bạn)",
    ToggleKey = Enum.KeyCode.RightShift, -- Nhấn RightShift để ẩn/hiện menu
    ToggleIcon = "sparkles",
})

-- ========== TAB 1: HIỂN THỊ ==========
local TabHienThi = Window:AddTab("Hiển Thị", "eye")
local SectionESP = TabHienThi:AddSection("ESP / Làm Nổi Bật Người Chơi")

SectionESP:AddToggle("ESP_Toggle", {
    Text = "Bật ESP (Highlight người chơi khác)",
    Default = false,
    Callback = function(value)
        _G.ESP_Enabled = value
        updateESP()
    end,
})

-- ========== TAB 2: NHÂN VẬT ==========
local TabNhanVat = Window:AddTab("Nhân Vật", "user")
local SectionDiChuyen = TabNhanVat:AddSection("Di Chuyển")

SectionDiChuyen:AddSlider("WalkSpeed_Slider", {
    Text = "Tốc độ đi bộ",
    Min = 16,
    Max = 200,
    Default = 16,
    Increment = 1,
    Callback = function(value)
        _G.WalkSpeed_Value = value
        local char = LocalPlayer.Character
        if char and char:FindFirstChildOfClass("Humanoid") then
            char:FindFirstChildOfClass("Humanoid").WalkSpeed = value
        end
    end,
})

SectionDiChuyen:AddSlider("JumpPower_Slider", {
    Text = "Lực nhảy",
    Min = 50,
    Max = 200,
    Default = 50,
    Increment = 5,
    Callback = function(value)
        _G.JumpPower_Value = value
        local char = LocalPlayer.Character
        if char and char:FindFirstChildOfClass("Humanoid") then
            char:FindFirstChildOfClass("Humanoid").JumpPower = value
        end
    end,
})

SectionDiChuyen:AddToggle("InfiniteJump_Toggle", {
    Text = "Nhảy vô hạn",
    Default = false,
    Callback = function(value)
        _G.InfiniteJump_Enabled = value
    end,
})

SectionDiChuyen:AddToggle("Noclip_Toggle", {
    Text = "Noclip (Xuyên tường)",
    Default = false,
    Callback = function(value)
        _G.Noclip_Enabled = value
        applyNoclip()
    end,
})

SectionDiChuyen:AddToggle("Invisible_Toggle", {
    Text = "Tàng hình",
    Default = false,
    Callback = function(value)
        _G.Invisible_Enabled = value
        applyInvisible()
    end,
})

-- ========== TAB 3: TỰ ĐỘNG ==========
local TabTuDong = Window:AddTab("Tự Động", "zap")
local SectionTuDong = TabTuDong:AddSection("Tự Động Hóa")

SectionTuDong:AddToggle("AutoCollect_Toggle", {
    Text = "Tự động thu thập Credit",
    Default = false,
    Callback = function(value)
        _G.AutoCollect_Enabled = value
    end,
})

-- ========== TAB 4: DỊCH CHUYỂN ==========
local TabDichChuyen = Window:AddTab("Dịch Chuyển", "map-pin")
local SectionDichChuyen = TabDichChuyen:AddSection("Teleport")

SectionDichChuyen:AddButton({
    Text = "Dịch chuyển đến người chơi gần nhất",
    Callback = function()
        local char = LocalPlayer.Character
        if not char or not char:FindFirstChild("HumanoidRootPart") then return end
        local hrp = char.HumanoidRootPart
        local nearest, minDist = nil, math.huge
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                local dist = (p.Character.HumanoidRootPart.Position - hrp.Position).Magnitude
                if dist < minDist then
                    minDist = dist
                    nearest = p
                end
            end
        end
        if nearest then
            hrp.CFrame = nearest.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
        end
    end,
})

-- ========== TAB 5: CÀI ĐẶT ==========
local TabCaiDat = Window:AddTab("Cài Đặt", "settings")
local SectionKhac = TabCaiDat:AddSection("Tiện Ích Khác")

SectionKhac:AddButton({
    Text = "Bật Fullbright (Tăng ánh sáng toàn bản đồ)",
    Callback = function()
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        Lighting.Brightness = 2
    end,
})

SectionKhac:AddButton({
    Text = "Tắt Fullbright (Khôi phục ánh sáng gốc)",
    Callback = function()
        Lighting.Ambient = Color3.fromRGB(70, 70, 70)
        Lighting.OutdoorAmbient = Color3.fromRGB(70, 70, 70)
        Lighting.Brightness = 1
    end,
})

-- ========== KHỞI TẠO ==========
setupInfiniteJump()
autoCollectLoop()

-- Cập nhật lại khi nhân vật hồi sinh
LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    updateESP()
    applyNoclip()
    applyInvisible()
    local char = LocalPlayer.Character
    if char and char:FindFirstChildOfClass("Humanoid") then
        char:FindFirstChildOfClass("Humanoid").WalkSpeed = _G.WalkSpeed_Value
        char:FindFirstChildOfClass("Humanoid").JumpPower = _G.JumpPower_Value
    end
end)

-- Thông báo tải thành công (tiếng Việt)
print("[Trung Tâm Hide & Seek] Đã tải thành công!")
print("[Trung Tâm Hide & Seek] Nhấn phím RightShift để ẩn/hiện menu.")
