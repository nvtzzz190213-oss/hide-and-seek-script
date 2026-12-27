--==================================================
-- GUI BASE v4.0
--==================================================
GUI = Instance.new("ScreenGui")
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
    local base = math.clamp(math.min(v.X/520, v.Y/360), 0.65, 0.96)
    local mult = 1
    if UI_CFG.ScaleMode == "Nhỏ" then mult = 0.85
    elseif UI_CFG.ScaleMode == "Lớn" then mult = 1.15 end
    Scale.Scale = base * mult
end
updateScale()
if Workspace.CurrentCamera then
    track(Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale))
end

local function corner(obj, r)
    local u = Instance.new("UICorner"); u.CornerRadius = UDim.new(0, r or 6); u.Parent = obj; return u
end
local function stroke(obj, color, thickness, trans)
    local s = Instance.new("UIStroke")
    s.Color = color or C.Border; s.Thickness = thickness or 1; s.Transparency = trans or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = obj; return s
end
local function gradient(obj, c1, c2, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1 or C.Accent, c2 or C.Accent2); g.Rotation = rot or 0; g.Parent = obj; return g
end

--==== Toast Container ====
ToastContainer = Instance.new("Frame")
ToastContainer.Name = "MK_Toasts"
ToastContainer.Size = UDim2.new(0, 280, 0, 0)
ToastContainer.AutomaticSize = Enum.AutomaticSize.Y
ToastContainer.Position = UDim2.new(0.5, -140, 0, 46)
ToastContainer.BackgroundTransparency = 1; ToastContainer.ZIndex = 199
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer)
tcl.Padding = UDim.new(0, 4)

--==== Drag state ====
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
        dragState.frame.Position = UDim2.new(dragState.startPos.X.Scale, dragState.startPos.X.Offset + d.X, dragState.startPos.Y.Scale, dragState.startPos.Y.Offset + d.Y)
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if dragState and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then dragState = nil end
end))

--==== Slider state ====
local activeSlider = nil
track(UserInputService.InputChanged:Connect(function(input)
    if not activeSlider then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider.setFromX(input.Position.X)
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = nil
    end
end))

--==================================================
-- KEY WINDOW v2
--==================================================
KeyWindow = Instance.new("Frame", GUI)
KeyWindow.Name = "KeyWindow"
KeyWindow.AnchorPoint = Vector2.new(0.5, 0.5)
KeyWindow.Position = UDim2.new(0.5, 0, 0.5, 0)
KeyWindow.Size = UDim2.fromOffset(430, 348)
KeyWindow.BackgroundColor3 = C.Bg
KeyWindow.BackgroundTransparency = 0.02
KeyWindow.BorderSizePixel = 0
KeyWindow.Active = true
KeyWindow.ZIndex = 150
corner(KeyWindow, 18)
stroke(KeyWindow, C.Accent, 1.6, 0.15)
makeDraggable(KeyWindow, KeyWindow)

local kBg = Instance.new("ImageLabel", KeyWindow)
kBg.Size = UDim2.fromScale(1, 1)
kBg.BackgroundTransparency = 1
kBg.Image = "rbxassetid://13506125449"
kBg.ImageTransparency = 0.92
kBg.ScaleType = Enum.ScaleType.Crop
kBg.ZIndex = 150
corner(kBg, 18)

local kHeader = Instance.new("Frame", KeyWindow)
kHeader.Size = UDim2.new(1, 0, 0, 52)
kHeader.BackgroundColor3 = C.Panel
kHeader.BackgroundTransparency = 0.05
kHeader.BorderSizePixel = 0
kHeader.ZIndex = 151
corner(kHeader, 18)

local kHeaderLine = Instance.new("Frame", kHeader)
kHeaderLine.Size = UDim2.new(1, -40, 0, 2)
kHeaderLine.Position = UDim2.new(0, 20, 1, -1)
kHeaderLine.BorderSizePixel = 0
kHeaderLine.ZIndex = 152
gradient(kHeaderLine, C.Accent, C.Accent2, 0)

local kTitle = Instance.new("TextLabel", kHeader)
kTitle.Size = UDim2.new(1, -80, 0, 26)
kTitle.Position = UDim2.fromOffset(22, 6)
kTitle.BackgroundTransparency = 1
kTitle.Text = "MEGA KAMEREON"
kTitle.TextColor3 = C.Accent
kTitle.Font = getFonts().Title
kTitle.TextSize = 15
kTitle.TextXAlignment = Enum.TextXAlignment.Left
kTitle.ZIndex = 152

local kSubTitle = Instance.new("TextLabel", kHeader)
kSubTitle.Size = UDim2.new(1, -80, 0, 14)
kSubTitle.Position = UDim2.fromOffset(22, 30)
kSubTitle.BackgroundTransparency = 1
kSubTitle.Text = "🔐 KEY SYSTEM • v4.0"
kSubTitle.TextColor3 = C.SubText
kSubTitle.Font = getFonts().Body
kSubTitle.TextSize = 8
kSubTitle.TextXAlignment = Enum.TextXAlignment.Left
kSubTitle.ZIndex = 152

local kBadge = Instance.new("Frame", kHeader)
kBadge.Size = UDim2.fromOffset(34, 34)
kBadge.Position = UDim2.new(1, -46, 0.5, -17)
kBadge.BackgroundColor3 = C.Card
kBadge.BackgroundTransparency = 0.1
kBadge.BorderSizePixel = 0
kBadge.ZIndex = 152
corner(kBadge, 17)
stroke(kBadge, C.Accent, 1.2, 0.3)
local kBadgeIcon = Instance.new("TextLabel", kBadge)
kBadgeIcon.Size = UDim2.fromScale(1, 1)
kBadgeIcon.BackgroundTransparency = 1
kBadgeIcon.Text = "🔐"
kBadgeIcon.TextSize = 16
kBadgeIcon.ZIndex = 153

local kBody = Instance.new("Frame", KeyWindow)
kBody.Position = UDim2.fromOffset(0, 52)
kBody.Size = UDim2.new(1, 0, 1, -52)
kBody.BackgroundTransparency = 1
kBody.ZIndex = 151

local kInfo = Instance.new("Frame", kBody)
kInfo.Position = UDim2.fromOffset(18, 16)
kInfo.Size = UDim2.new(0, 136, 0, 226)
kInfo.BackgroundColor3 = C.Card
kInfo.BackgroundTransparency = 0.1
kInfo.BorderSizePixel = 0
kInfo.ZIndex = 152
corner(kInfo, 12)
stroke(kInfo, C.Border, 1, 0.5)

local kInfoLayout = Instance.new("UIListLayout", kInfo)
kInfoLayout.Padding = UDim.new(0, 6)
kInfoLayout.SortOrder = Enum.SortOrder.LayoutOrder
local kInfoPad = Instance.new("UIPadding", kInfo)
kInfoPad.PaddingTop = UDim.new(0, 10)
kInfoPad.PaddingLeft = UDim.new(0, 10)
kInfoPad.PaddingRight = UDim.new(0, 10)

local function kInfoLabel(order, label, color, height)
    local l = Instance.new("TextLabel", kInfo)
    l.LayoutOrder = order
    l.Size = UDim2.new(1, 0, 0, height or 32)
    l.BackgroundTransparency = 1
    l.Text = label
    l.TextColor3 = color or C.SubText
    l.Font = getFonts().Body
    l.TextSize = 9
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.TextYAlignment = Enum.TextYAlignment.Top
    return l
end

kInfoLabel(1, "🔐 TIERS", C.Accent, 16)
kInfoLabel(2, "• ADMIN\n  Không hết hạn\n  Không khoá máy", C.Gold, 46)
kInfoLabel(3, "• TRIAL\n  24 giờ / 1 máy", C.Accent2, 32)
kInfoLabel(4, "• USER\n  1 lần / 1 máy\n  15 phút TTL", C.Green, 46)

local kInputArea = Instance.new("Frame", kBody)
kInputArea.Position = UDim2.fromOffset(166, 16)
kInputArea.Size = UDim2.new(1, -184, 0, 226)
kInputArea.BackgroundTransparency = 1
kInputArea.ZIndex = 152

local kDesc = Instance.new("TextLabel", kInputArea)
kDesc.Size = UDim2.new(1, 0, 0, 28)
kDesc.BackgroundTransparency = 1
kDesc.Text = "Nhập Key hoặc tạo Link4M để lấy key miễn phí."
kDesc.TextColor3 = C.SubText
kDesc.Font = getFonts().Body
kDesc.TextSize = 9
kDesc.TextWrapped = true
kDesc.TextXAlignment = Enum.TextXAlignment.Left
kDesc.ZIndex = 152

local kInput = Instance.new("TextBox", kInputArea)
kInput.Size = UDim2.new(1, 0, 0, 36)
kInput.Position = UDim2.fromOffset(0, 34)
kInput.BackgroundColor3 = C.Card
kInput.BackgroundTransparency = 0.1
kInput.TextColor3 = C.Text
kInput.PlaceholderText = "FREETKL-XXXX-XXXX"
kInput.PlaceholderColor3 = C.SubText
kInput.Text = ""
kInput.TextSize = 11
kInput.Font = Enum.Font.Code
kInput.ClearTextOnFocus = false
kInput.ZIndex = 152
kInput.Parent = kInputArea
corner(kInput, 10)
local kInputStroke = stroke(kInput, C.Border, 1, 0.4)

kInput.Focused:Connect(function() kInputStroke.Color = C.Accent end)
kInput.FocusLost:Connect(function() kInputStroke.Color = C.Border end)

local kVerify = Instance.new("TextButton", kInputArea)
kVerify.Size = UDim2.new(0.5, -4, 0, 34)
kVerify.Position = UDim2.fromOffset(0, 78)
kVerify.BackgroundColor3 = C.Accent
kVerify.Text = "XÁC NHẬN"
kVerify.TextColor3 = C.Bg
kVerify.Font = getFonts().Bold
kVerify.TextSize = 10
kVerify.AutoButtonColor = false
kVerify.ZIndex = 152
kVerify.Parent = kInputArea
corner(kVerify, 10)
gradient(kVerify, C.Accent, C.Accent2, 0)

local kCreateLink = Instance.new("TextButton", kInputArea)
kCreateLink.Size = UDim2.new(0.5, -4, 0, 34)
kCreateLink.Position = UDim2.new(0.5, 4, 0, 78)
kCreateLink.BackgroundColor3 = C.Card
kCreateLink.BackgroundTransparency = 0.05
kCreateLink.Text = "🔗 TẠO LINK"
kCreateLink.TextColor3 = C.Accent
kCreateLink.Font = getFonts().Bold
kCreateLink.TextSize = 10
kCreateLink.AutoButtonColor = false
kCreateLink.ZIndex = 152
kCreateLink.Parent = kInputArea
corner(kCreateLink, 10)
stroke(kCreateLink, C.Accent, 1.2, 0.3)

local kLinkBox = Instance.new("TextBox", kInputArea)
kLinkBox.Size = UDim2.new(1, 0, 0, 32)
kLinkBox.Position = UDim2.fromOffset(0, 120)
kLinkBox.BackgroundColor3 = C.Card
kLinkBox.BackgroundTransparency = 0.1
kLinkBox.TextColor3 = C.Accent
kLinkBox.PlaceholderText = "Link4M sẽ hiện ở đây..."
kLinkBox.PlaceholderColor3 = C.SubText
kLinkBox.TextSize = 9
kLinkBox.Text = ""
kLinkBox.ClearTextOnFocus = false
kLinkBox.ZIndex = 152
kLinkBox.Parent = kInputArea
corner(kLinkBox, 8)
stroke(kLinkBox, C.Border, 1, 0.4)

local kLinkStatus = Instance.new("TextLabel", kInputArea)
kLinkStatus.Position = UDim2.fromOffset(0, 156)
kLinkStatus.Size = UDim2.new(1, 0, 0, 30)
kLinkStatus.BackgroundTransparency = 1
kLinkStatus.Text = ""
kLinkStatus.TextColor3 = C.SubText
kLinkStatus.Font = getFonts().Body
kLinkStatus.TextSize = 8
kLinkStatus.TextWrapped = true
kLinkStatus.TextXAlignment = Enum.TextXAlignment.Left
kLinkStatus.TextYAlignment = Enum.TextYAlignment.Top
kLinkStatus.ZIndex = 152

local kStatus = Instance.new("TextLabel", kInputArea)
kStatus.Position = UDim2.fromOffset(0, 190)
kStatus.Size = UDim2.new(1, 0, 0, 30)
kStatus.BackgroundTransparency = 1
kStatus.Text = ""
kStatus.TextColor3 = C.SubText
kStatus.Font = getFonts().Body
kStatus.TextSize = 8
kStatus.TextWrapped = true
kStatus.TextXAlignment = Enum.TextXAlignment.Left
kStatus.TextYAlignment = Enum.TextYAlignment.Top
kStatus.ZIndex = 152

--==================================================
-- MAIN WINDOW v2
--==================================================
Window = Instance.new("Frame", GUI)
Window.Name = "MainWindow"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.new(0.5, 0, 0.48, 0)
Window.Size = UDim2.fromOffset(520, 348)
Window.BackgroundColor3 = C.Bg
Window.BackgroundTransparency = 0.02
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.Visible = false
Window.ZIndex = 10
corner(Window, 16)
stroke(Window, C.Accent, 1.4, 0.25)

Banner = Instance.new("ImageLabel", Window)
Banner.Name = "Banner"
Banner.Size = UDim2.new(1, 0, 1, 0)
Banner.BackgroundTransparency = 1
Banner.Image = "rbxassetid://13506125449"
Banner.ImageTransparency = 0.92
Banner.ScaleType = Enum.ScaleType.Crop
Banner.ZIndex = 10
corner(Banner, 16)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 52)
Top.BackgroundColor3 = C.Panel
Top.BackgroundTransparency = getGlassTransparency()
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 16)
makeDraggable(Window, Top)
gradient(Top, C.Panel, Color3.fromRGB(24, 28, 46), 0)

local topLine = Instance.new("Frame", Top)
topLine.Size = UDim2.new(1, -30, 0, 1.5)
topLine.Position = UDim2.new(0, 15, 1, -1)
topLine.BorderSizePixel = 0
topLine.ZIndex = 12
gradient(topLine, C.Accent, C.Accent2, 0)

Avatar = Instance.new("ImageLabel", Top)
Avatar.Name = "Avatar"
Avatar.Size = UDim2.fromOffset(36, 36)
Avatar.Position = UDim2.fromOffset(12, 8)
Avatar.BackgroundColor3 = C.Card
Avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"
Avatar.ZIndex = 13
corner(Avatar, 18)
stroke(Avatar, C.Accent, 1.4, 0.2)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 180, 0, 20)
Title.Position = UDim2.fromOffset(56, 8)
Title.BackgroundTransparency = 1
Title.Text = "MEGA KAMEREON"
Title.TextColor3 = C.Text
Title.Font = getFonts().Title
Title.TextSize = 13
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Active = false
Title.ZIndex = 13

local SubTitle = Instance.new("TextLabel", Top)
SubTitle.Size = UDim2.new(0, 180, 0, 14)
SubTitle.Position = UDim2.fromOffset(56, 27)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "v4.0 • Premium Hub"
SubTitle.TextColor3 = C.SubText
SubTitle.Font = getFonts().Body
SubTitle.TextSize = 8
SubTitle.TextXAlignment = Enum.TextXAlignment.Left
SubTitle.Active = false
SubTitle.ZIndex = 13

RoleBadge = Instance.new("TextLabel", Top)
RoleBadge.Size = UDim2.fromOffset(108, 26)
RoleBadge.Position = UDim2.new(0, 246, 0.5, -13)
RoleBadge.BackgroundColor3 = C.Card
RoleBadge.BackgroundTransparency = 0.05
RoleBadge.TextColor3 = C.Accent
RoleBadge.Text = "● HIDER"
RoleBadge.Font = getFonts().Bold
RoleBadge.TextSize = 9
RoleBadge.ZIndex = 13
RoleBadge.Parent = Top
corner(RoleBadge, 13)
stroke(RoleBadge, C.Border, 1, 0.6)

local searchBox = Instance.new("TextBox", Top)
searchBox.Size = UDim2.fromOffset(116, 26)
searchBox.Position = UDim2.new(1, -166, 0.5, -13)
searchBox.BackgroundColor3 = C.Card
searchBox.BackgroundTransparency = 0.15
searchBox.TextColor3 = C.Text
searchBox.PlaceholderText = "🔍 Tìm..."
searchBox.PlaceholderColor3 = C.SubText
searchBox.Text = ""
searchBox.TextSize = 9
searchBox.Font = getFonts().Body
searchBox.ClearTextOnFocus = false
searchBox.ZIndex = 13
searchBox.Parent = Top
corner(searchBox, 13)
stroke(searchBox, C.Border, 1, 0.5)

local Power = Instance.new("TextButton", Top)
Power.Size = UDim2.fromOffset(30, 30)
Power.Position = UDim2.new(1, -38, 0.5, -15)
Power.BackgroundColor3 = C.Card
Power.BackgroundTransparency = 0.1
Power.Text = "×"
Power.TextColor3 = C.Red
Power.TextSize = 18
Power.Font = Enum.Font.GothamBold
Power.AutoButtonColor = false
Power.ZIndex = 13
Power.Parent = Top
corner(Power, 15)

local Sidebar = Instance.new("ScrollingFrame", Window)
Sidebar.Position = UDim2.fromOffset(0, 52)
Sidebar.Size = UDim2.fromOffset(96, 268)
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
local sl = Instance.new("UIListLayout", Sidebar); sl.Padding = UDim.new(0, 4); sl.SortOrder = Enum.SortOrder.LayoutOrder
local sp = Instance.new("UIPadding", Sidebar); sp.PaddingTop = UDim.new(0, 10); sp.PaddingLeft = UDim.new(0, 8); sp.PaddingRight = UDim.new(0, 8)

ActiveIndicator = Instance.new("Frame")
ActiveIndicator.Size = UDim2.new(0, 3, 0, 32)
ActiveIndicator.Position = UDim2.new(0, 2, 0, 62)
ActiveIndicator.BackgroundColor3 = C.Accent
ActiveIndicator.BorderSizePixel = 0
ActiveIndicator.ZIndex = 20
ActiveIndicator.Parent = Window
corner(ActiveIndicator, 2)

local Right = Instance.new("Frame")
Right.Position = UDim2.fromOffset(96, 52)
Right.Size = UDim2.new(1, -96, 1, -78)
Right.BackgroundColor3 = C.Panel
Right.BackgroundTransparency = getGlassTransparency() + 0.05
Right.BorderSizePixel = 0
Right.ZIndex = 11
Right.Parent = Window
corner(Right, 10)

Body = Instance.new("ScrollingFrame", Right)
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
bp.PaddingLeft = UDim.new(0, 10); bp.PaddingRight = UDim.new(0, 10)
bp.PaddingTop = UDim.new(0, 10); bp.PaddingBottom = UDim.new(0, 12)
local bl = Instance.new("UIListLayout", Body); bl.Padding = UDim.new(0, 6); bl.SortOrder = Enum.SortOrder.LayoutOrder

local Bottom = Instance.new("Frame")
Bottom.Position = UDim2.new(0, 96, 1, -54)
Bottom.Size = UDim2.new(1, -96, 0, 28)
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

local StatusBar = Instance.new("Frame")
StatusBar.Position = UDim2.new(0, 0, 1, -26)
StatusBar.Size = UDim2.new(1, 0, 0, 26)
StatusBar.BackgroundColor3 = C.Sidebar
StatusBar.BackgroundTransparency = getGlassTransparency() + 0.1
StatusBar.BorderSizePixel = 0
StatusBar.ZIndex = 12
StatusBar.Parent = Window
local sbLayout = Instance.new("UIListLayout", StatusBar)
sbLayout.FillDirection = Enum.FillDirection.Horizontal
sbLayout.Padding = UDim.new(0, 14)
sbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
sbLayout.VerticalAlignment = Enum.VerticalAlignment.Center
local sbPad = Instance.new("UIPadding", StatusBar)
sbPad.PaddingLeft = UDim.new(0, 14)

local function makeStatusItem(text, color)
    local item = Instance.new("TextLabel", StatusBar)
    item.Size = UDim2.new(0, 0, 1, 0)
    item.AutomaticSize = Enum.AutomaticSize.X
    item.BackgroundTransparency = 1
    item.Text = text
    item.TextColor3 = color or C.SubText
    item.Font = getFonts().Body
    item.TextSize = 8
    return item
end

local statusFPS = makeStatusItem("-- FPS", C.SubText)
local statusPing = makeStatusItem("-- ms", C.SubText)
local statusRole = makeStatusItem("HIDER", C.Green)
local statusTier = makeStatusItem("USER", C.Accent)

FAB = Instance.new("TextButton", GUI)
FAB.Name = "FAB"
FAB.AnchorPoint = Vector2.new(1, 0)
FAB.Size = UDim2.fromOffset(48, 48)
FAB.Position = UDim2.new(1, -14, 0, 62)
FAB.BackgroundColor3 = C.Panel
FAB.BackgroundTransparency = 0.05
FAB.Text = "⚡"
FAB.TextColor3 = C.Accent
FAB.TextSize = 22
FAB.Font = Enum.Font.GothamBold
FAB.AutoButtonColor = false
FAB.Visible = false
FAB.ZIndex = 100
corner(FAB, 24)
stroke(FAB, C.Accent, 1.6, 0.15)
makeDraggable(FAB, FAB)

--==================================================
-- UI BUILDERS
--==================================================
local function syncToggles()
    for _, r in pairs(toggleCallbacks) do pcall(r) end
end

local function groupTitle(text)
    local t = Instance.new("TextLabel", Body)
    t.Size = UDim2.new(1, 0, 0, 20)
    t.BackgroundTransparency = 1
    t.Text = "▸ " .. text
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
    g.CellSize = UDim2.new(0.5, -4, 0, 34)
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

    local track = Instance.new("Frame", card)
    track.Size = UDim2.fromOffset(34, 18)
    track.Position = UDim2.new(1, -40, 0.5, -9)
    track.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
    track.BorderSizePixel = 0
    corner(track, 9)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.new(0, 2, 0.5, -7)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    corner(knob, 7)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.fromScale(1, 1)
    hit.BackgroundTransparency = 1
    hit.Text = ""

    local function readToggleState()
        if key == "ShowBanner" then return UI_CFG.ShowBanner end
        if key == "ShowAvatar" then return UI_CFG.ShowAvatar end
        return S[key] or false
    end
    local on = readToggleState()
    local function render(anim)
        local goalTrack = on and C.Accent or Color3.fromRGB(45, 52, 75)
        local goalKnob = on and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        local goalStroke = on and C.Accent or C.Border
        if anim then
            TweenService:Create(track, TweenInfo.new(0.18), {BackgroundColor3 = goalTrack}):Play()
            TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Back), {Position = goalKnob}):Play()
            TweenService:Create(st, TweenInfo.new(0.18), {Color = goalStroke}):Play()
        else
            track.BackgroundColor3 = goalTrack; knob.Position = goalKnob; st.Color = goalStroke
        end
    end
    render(false)
    toggleCallbacks[key] = function()
        on = readToggleState()
        render(true)
    end

    hit.MouseButton1Click:Connect(function()
        S[key] = not readToggleState()
        on = S[key]
        render(true)
        if cb then pcall(cb, S[key]) end
        on = readToggleState()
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

--==== NEW: SLIDER ====
local function slider(label, key, min, max, step, unit, cb)
    local card = Instance.new("Frame", Body)
    card.Size = UDim2.new(1, 0, 0, 44)
    card.BackgroundColor3 = C.Card
    card.BackgroundTransparency = 0.1
    card.BorderSizePixel = 0
    card.ZIndex = 13
    corner(card, 8)
    local cardStroke = stroke(card, C.Border, 1, 0.4)

    local lbl = Instance.new("TextLabel", card)
    lbl.Size = UDim2.new(1, -76, 0, 16)
    lbl.Position = UDim2.fromOffset(10, 4)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = C.Text
    lbl.Font = getFonts().Body
    lbl.TextSize = 9
    lbl.TextXAlignment = Enum.TextXAlignment.Left

    local val = Instance.new("TextLabel", card)
    val.Size = UDim2.fromOffset(60, 16)
    val.Position = UDim2.new(1, -70, 0, 4)
    val.BackgroundTransparency = 1
    val.Text = tostring(S[key] or min) .. (unit or "")
    val.TextColor3 = C.Accent
    val.Font = getFonts().Bold
    val.TextSize = 9
    val.TextXAlignment = Enum.TextXAlignment.Right

    local track = Instance.new("Frame", card)
    track.Size = UDim2.new(1, -20, 0, 4)
    track.Position = UDim2.new(0, 10, 1, -14)
    track.BackgroundColor3 = Color3.fromRGB(45, 52, 75)
    track.BorderSizePixel = 0
    corner(track, 2)

    local fill = Instance.new("Frame", track)
    fill.Size = UDim2.new(0, 0, 1, 0)
    fill.BackgroundColor3 = C.Accent
    fill.BorderSizePixel = 0
    corner(fill, 2)

    local knob = Instance.new("Frame", track)
    knob.Size = UDim2.fromOffset(12, 12)
    knob.AnchorPoint = Vector2.new(0.5, 0.5)
    knob.Position = UDim2.new(0, 0, 0.5, 0)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    knob.ZIndex = 14
    corner(knob, 6)
    stroke(knob, C.Accent, 1.4, 0.2)

    local hit = Instance.new("TextButton", card)
    hit.Size = UDim2.new(1, 0, 0, 28)
    hit.Position = UDim2.new(0, 0, 1, -28)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.ZIndex = 14

    local function updateVisual()
        local v = S[key] or min
        local pct = math.clamp((v - min) / (max - min), 0, 1)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, 0, 0.5, 0)
        val.Text = tostring(v) .. (unit or "")
    end

    local function setFromX(x)
        local absX = track.AbsolutePosition.X
        local absW = track.AbsoluteSize.X
        if absW <= 0 then return end
        local pct = math.clamp((x - absX) / absW, 0, 1)
        local raw = min + (max - min) * pct
        local rounded = math.floor(raw / step + 0.5) * step
        S[key] = math.clamp(rounded, min, max)
        updateVisual()
        if cb then cb(S[key]) end
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activeSlider = {setFromX = setFromX}
            setFromX(input.Position.X)
        end
    end)

    track.MouseEnter:Connect(function() cardStroke.Color = C.Accent end)
    track.MouseLeave:Connect(function() cardStroke.Color = C.Border end)

    updateVisual()
    return card
end

local function clearBody()
    debugRefreshId += 1
    activeSlider = nil
    for _, v in ipairs(Body:GetChildren()) do
        if v ~= bl and v ~= bp then v:Destroy() end
    end
end

--==== Search filter ====
local function applySearch(query)
    query = (query or ""):lower()
    local function rowVisible(item)
        if not item or item == bl or item == bp then return end
        if not (item:IsA("Frame") or item:IsA("TextLabel") or item:IsA("TextButton")) then return end
        if query == "" then item.Visible = true; return end
        local matched = false
        local function checkText(t)
            if type(t) == "string" and t:lower():find(query, 1, true) then matched = true end
        end
        if item:IsA("TextLabel") or item:IsA("TextButton") then checkText(item.Text) end
        for _, d in ipairs(item:GetDescendants()) do
            if d:IsA("TextLabel") or d:IsA("TextButton") then checkText(d.Text) end
        end
        item.Visible = matched
    end
    for _, item in ipairs(Body:GetChildren()) do rowVisible(item) end
end

--==================================================
-- CONFIG SAVE / LOAD
--==================================================
local CONFIG_KEYS = {
    "ESP_Seeker", "ESP_Hider", "ESPDistance", "Tracer", "DangerAlert", "ESPMaxDist",
    "TrueInvisible", "Freeze", "AutoEscape", "AimLock", "AutoShoot", "AimFOV", "AimMaxDist",
    "HitboxExpander", "HitboxSize", "WalkEnabled", "WalkSpeed", "JumpEnabled", "JumpPower",
    "InfiniteJump", "Noclip", "Fly", "FlySpeed", "AntiAFK", "AntiVoid", "AntiKick",
    "ShowBanner", "ShowAvatar"
}
local function saveConfig()
    if type(writefile) ~= "function" then
        toast("Config", "Executor không hỗ trợ ghi file", C.Red)
        return false
    end
    local data = {version = 2, settings = {}, ui = {}}
    for _, key in ipairs(CONFIG_KEYS) do
        if key == "ShowBanner" then data.settings[key] = UI_CFG.ShowBanner
        elseif key == "ShowAvatar" then data.settings[key] = UI_CFG.ShowAvatar
        else data.settings[key] = S[key] end
    end
    data.ui = {
        ScaleMode = UI_CFG.ScaleMode, ThemeName = UI_CFG.ThemeName,
        GlassMode = UI_CFG.GlassMode, FontMode = UI_CFG.FontMode,
        ToggleKey = UI_CFG.ToggleKey
    }
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then toast("Config", "Không thể mã hoá cấu hình", C.Red); return false end
    local wrote = pcall(writefile, CONFIG_FILE, encoded)
    toast("Config", wrote and "Đã lưu cấu hình" or "Không thể ghi file cấu hình", wrote and C.Green or C.Red)
    return wrote
end

local function loadConfig()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
    local okExists, exists = pcall(isfile, CONFIG_FILE)
    if not okExists or not exists then return false end
    local okRead, raw = pcall(readfile, CONFIG_FILE)
    if not okRead or type(raw) ~= "string" then return false end
    local okDecode, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okDecode or type(data) ~= "table" or type(data.settings) ~= "table" then return false end
    for _, key in ipairs(CONFIG_KEYS) do
        local value = data.settings[key]
        if key == "ShowBanner" then
            if type(value) == "boolean" then UI_CFG.ShowBanner = value; Banner.Visible = value; kBg.Visible = value end
        elseif key == "ShowAvatar" then
            if type(value) == "boolean" then UI_CFG.ShowAvatar = value; Avatar.Visible = value end
        elseif type(S[key]) == "boolean" and type(value) == "boolean" then S[key] = value
        elseif type(S[key]) == "number" and type(value) == "number" then S[key] = math.clamp(value, 0, 10000) end
    end
    local ui = type(data.ui) == "table" and data.ui or {}
    if ui.ScaleMode == "Nhỏ" or ui.ScaleMode == "Vừa" or ui.ScaleMode == "Lớn" then UI_CFG.ScaleMode = ui.ScaleMode end
    if THEMES[ui.ThemeName] then UI_CFG.ThemeName = ui.ThemeName; C.Accent = THEMES[ui.ThemeName]; C.Accent2 = THEMES[ui.ThemeName] end
    if ui.GlassMode == "Đậm" or ui.GlassMode == "Kính" or ui.GlassMode == "Mờ" then UI_CFG.GlassMode = ui.GlassMode end
    if FONTS[ui.FontMode] then UI_CFG.FontMode = ui.FontMode end
    if ui.ToggleKey == "RightShift" or ui.ToggleKey == "F2" or ui.ToggleKey == "LeftCtrl" then UI_CFG.ToggleKey = ui.ToggleKey end
    updateScale()
    return true
end

--==================================================
-- TABS
--==================================================
local tabs = {
    {key="ESP",      label="🎯  ESP"},
    {key="HIDER",    label="🛡  HIDER"},
    {key="SEEKER",   label="🔫  SEEKER"},
    {key="SETTINGS", label="⚙  CÀI ĐẶT"},
    {key="DEBUG",    label="📊  DEBUG"},
    {key="SAFE",     label="🛡  ANTI-BAN"}
}
local sideButtons = {}
local currentTab = "ESP"

local function renderTab(tab)
    currentTab = tab
    if Body then Body.CanvasPosition = Vector2.new(0, 0) end
    searchBox.Text = ""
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
        Position = UDim2.new(0, 2, 0, 62 + activeIdx * 36)
    }):Play()

    if tab == "ESP" then
        groupTitle("HIỂN THỊ VAI TRÒ")
        local g = grid()
        toggle(g, "ESP Seeker (Cam)", "ESP_Seeker")
        toggle(g, "ESP Hider (Xanh)", "ESP_Hider")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Tracer Line", "Tracer")
        toggle(g, "Cảnh báo Seeker", "DangerAlert")

        slider("Tầm ESP", "ESPMaxDist", 200, 1200, 50, "m")

        groupTitle("THAO TÁC")
        local g2 = grid()
        action(g2, "Quét lại vai trò", function()
            refreshRoles(true); clearESP(); updateESP(); syncToggles()
            toast("ESP", "Đã quét lại vai trò", C.Accent)
        end, C.Accent)
        action(g2, "Tắt toàn bộ ESP", function()
            S.ESP_Seeker = false; S.ESP_Hider = false; S.Tracer = false; S.DangerAlert = false
            clearESP(); clearTracers(); syncToggles()
            toast("ESP", "Đã tắt toàn bộ ESP", C.Red)
        end, C.Red)

    elseif tab == "HIDER" then
        groupTitle("ẨN MÌNH & KHOÁ")
        local g = grid()
        toggle(g, "Tàng hình thực sự", "TrueInvisible", function(v)
            if v then clickGameButton({"tàng hình","tang hinh","invisible"}); toast("Tàng hình","Đã bật",C.Accent)
            else restoreCharAppearance(); toast("Tàng hình","Đã tắt",C.SubText) end
        end)
        toggle(g, "Khoá nhân vật", "Freeze", function(v)
            if v then clickGameButton({"khoá nhân vật","khóa nhân vật","lock character","freeze"}) end
            toast("Khoá", v and "Đã khoá" or "Đã mở", v and C.Gold or C.SubText)
        end)
        toggle(g, "Auto Escape", "AutoEscape")

        groupTitle("DI CHUYỂN")
        slider("Tốc độ đi", "WalkSpeed", 16, 160, 2, "")
        local g1 = grid()
        toggle(g1, "Bật WalkSpeed", "WalkEnabled")
        toggle(g1, "Speed Burst", "BurstActive", function(v)
            if v then burstEnd = os.clock() + 3; local h = hum(); if h then h.WalkSpeed = 85 end; toast("Burst", "Tăng tốc 3s", C.Gold) end
        end)
        slider("Lực nhảy", "JumpPower", 50, 250, 5, "")
        local g2 = grid()
        toggle(g2, "Bật JumpPower", "JumpEnabled")
        toggle(g2, "Nhảy vô hạn", "InfiniteJump")
        toggle(g2, "Noclip", "Noclip", function() refreshCharCache() end)
        slider("Tốc độ bay", "FlySpeed", 30, 250, 5, "")
        local gFly = grid()
        toggle(gFly, "Bật Fly", "Fly", function(v)
            if not v then clearFly() end
            toast("Fly", v and "Bật bay" or "Tắt bay", v and C.Accent or C.SubText)
        end)

    elseif tab == "SEEKER" then
        groupTitle("AIM LOCK & AUTO BẮN")
        local g = grid()
        toggle(g, "Aim Lock Hider", "AimLock", function(v) if v then equipGun() end; toast("AimLock", v and "Đã khoá Hider" or "Đã tắt", v and C.Accent or C.SubText) end)
        toggle(g, "Auto Shoot", "AutoShoot", function(v) if v then equipGun() end; toast("AutoShoot", v and "Đã bật" or "Đã tắt", v and C.Gold or C.SubText) end)
        slider("Tầm FOV", "AimFOV", 60, 600, 10, "")
        slider("Tầm aim tối đa", "AimMaxDist", 100, 800, 25, "m")

        groupTitle("HITBOX EXPANDER")
        local g2 = grid()
        toggle(g2, "Mở rộng đầu Hider", "HitboxExpander")
        slider("Kích thước hitbox", "HitboxSize", 5, 40, 1, "")

        groupTitle("HỖ TRỢ NHANH")
        local g3 = grid()
        action(g3, "⚡ Tele tới Hider gần nhất", function()
            local _, hRoot = getNearestHiderInFOV()
            if not hRoot then
                local root = hrp()
                if root then
                    local bestD = math.huge
                    for _, pl in ipairs(Players:GetPlayers()) do
                        if pl ~= LP and getRole(pl) == "Hider" and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
                            local d = (pl.Character.HumanoidRootPart.Position - root.Position).Magnitude
                            if d < bestD then bestD = d; hRoot = pl.Character.HumanoidRootPart end
                        end
                    end
                end
            end
            if hRoot then teleportTo(hRoot.Position); equipGun(); toast("Teleport","Đã tele Hider",C.Accent)
            else toast("Teleport","Không có Hider",C.Red) end
        end, C.Gold)
        action(g3, "🔫 Trang bị súng", function()
            local gun = equipGun()
            toast("Vũ khí", gun and ("Đã cầm " .. gun.Name) or "Không có súng", gun and C.Green or C.Red)
        end, C.Green)

    elseif tab == "SETTINGS" then
        groupTitle("GIAO DIỆN & FONT")
        settingsChoices("CỠ GIAO DIỆN", {"Nhỏ", "Vừa", "Lớn"}, UI_CFG.ScaleMode, function(val)
            UI_CFG.ScaleMode = val; updateScale()
            toast("Cài đặt", "Cỡ giao diện: " .. val, C.Accent)
        end)
        settingsChoices("MÀU CHỦ ĐẠO", {"Cyan", "Purple", "Green", "Gold", "Red"}, UI_CFG.ThemeName, function(val)
            UI_CFG.ThemeName = val
            C.Accent = THEMES[val] or THEMES.Cyan
            C.Accent2 = THEMES[val] or THEMES.Purple
            local ws = Window:FindFirstChildOfClass("UIStroke")
            if ws then ws.Color = C.Accent end
            local ks = KeyWindow:FindFirstChildOfClass("UIStroke")
            if ks then ks.Color = C.Accent end
            TweenService:Create(ActiveIndicator, TweenInfo.new(0.2), {BackgroundColor3 = C.Accent}):Play()
            TweenService:Create(RoleBadge, TweenInfo.new(0.2), {TextColor3 = C.Accent}):Play()
            toast("Cài đặt", "Màu: " .. val, C.Accent)
        end)
        settingsChoices("ĐỘ TRONG SUỐT", {"Đậm", "Kính", "Mờ"}, UI_CFG.GlassMode, function(val)
            UI_CFG.GlassMode = val
            local g = getGlassTransparency()
            Top.BackgroundTransparency = g
            Sidebar.BackgroundTransparency = g
            Bottom.BackgroundTransparency = g
            Right.BackgroundTransparency = g + 0.05
            StatusBar.BackgroundTransparency = g + 0.1
            toast("Cài đặt", "Độ trong suốt: " .. val, C.Accent)
        end)
        settingsChoices("FONT CHỮ", {"Gotham", "Fredoka", "Code"}, UI_CFG.FontMode, function(val)
            UI_CFG.FontMode = val
            Title.Font = getFonts().Title
            SubTitle.Font = getFonts().Body
            RoleBadge.Font = getFonts().Bold
            toast("Cài đặt", "Font: " .. val, C.Accent)
        end)

        local gSw = grid()
        toggle(gSw, "Hiện Banner nền", "ShowBanner", function(v)
            UI_CFG.ShowBanner = v; Banner.Visible = v; kBg.Visible = v
        end)
        toggle(gSw, "Hiện Avatar góc trên", "ShowAvatar", function(v)
            UI_CFG.ShowAvatar = v; Avatar.Visible = v
        end)

        groupTitle("HỆ THỐNG & KEY")
        local gSys = grid()
        settingsChoices("PHÍM ẨN/HIỆN", {"RightShift", "F2", "LeftCtrl"}, UI_CFG.ToggleKey, function(val)
            UI_CFG.ToggleKey = val
            toast("Cài đặt", "Phím: " .. val, C.Accent)
        end)
        action(gSys, "Lưu cấu hình", function() saveConfig() end, C.Green)
        action(gSys, "Tải cấu hình", function()
            if loadConfig() then syncToggles(); toast("Config", "Đã tải cấu hình", C.Accent)
            else toast("Config", "Chưa có file", C.Red) end
        end, C.Accent)
        action(gSys, "Đăng xuất / Đổi Key", function()
            pcall(clearSavedKey)
            unlocked = false; uiOpen = false
            Window.Visible = false; FAB.Visible = false
            KeyWindow.Visible = true
            kInput.Text = ""; kLinkBox.Text = ""
            kStatus.Text = "Đã đăng xuất. Tạo Key mới để vào."
            kStatus.TextColor3 = C.SubText
            toast("Key", "Đã xoá phiên — tạo Key mới", C.Gold)
        end, C.Gold)
        action(gSys, "Gỡ Hub sạch", function()
            if type(_G.MK_Unload) == "function" then _G.MK_Unload() end
        end, C.Red)

        groupTitle("THÔNG TIN")
        local info = Instance.new("TextLabel", Body)
        info.Size = UDim2.new(1, 0, 0, 48)
        info.BackgroundColor3 = C.Card; info.BackgroundTransparency = 0.1
        info.TextColor3 = C.SubText; info.Font = getFonts().Body
        info.TextSize = 8; info.TextWrapped = true
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.Text = "  💎 Mega Kamereon v4.0 • 1 Key – 1 Lần – 1 Thiết Bị\n  🔐 Device ID: " .. DEVICE_ID:sub(1, 12) .. "..."
        corner(info, 8)

    elseif tab == "DEBUG" then
        groupTitle("TRẠNG THÁI NGƯỜI CHƠI")
        local sc = Instance.new("ScrollingFrame", Body)
        sc.Size = UDim2.new(1, 0, 0, 130)
        sc.BackgroundColor3 = C.Card; sc.BackgroundTransparency = 0.1
        sc.BorderSizePixel = 0; sc.ScrollBarThickness = 2
        sc.Active = true; sc.ScrollingEnabled = true
        sc.ScrollingDirection = Enum.ScrollingDirection.Y
        sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
        sc.CanvasSize = UDim2.new()
        corner(sc, 8); stroke(sc, C.Border, 1, 0.4)
        local list = Instance.new("UIListLayout", sc); list.Padding = UDim.new(0, 2)
        local pad = Instance.new("UIPadding", sc); pad.PaddingLeft = UDim.new(0, 5); pad.PaddingTop = UDim.new(0, 3)

        local function fillList()
            if not sc or not sc.Parent then return end
            for _, ch in ipairs(sc:GetChildren()) do
                if ch:IsA("TextLabel") then ch:Destroy() end
            end
            for _, pl in ipairs(Players:GetPlayers()) do
                local role = getRole(pl)
                local gun = findPlayerGun(pl)
                local lbl = Instance.new("TextLabel", sc)
                lbl.Size = UDim2.new(1, -4, 0, 17)
                lbl.BackgroundTransparency = 1
                lbl.Text = string.format("%s | %s | Gun: %s", pl.Name, role, gun and gun.Name or "-")
                lbl.TextColor3 = role == "Seeker" and C.Orange or (role == "Hider" and C.Green or C.SubText)
                lbl.Font = getFonts().Body; lbl.TextSize = 8
                lbl.TextXAlignment = Enum.TextXAlignment.Left
            end
        end
        fillList()

        groupTitle("THAO TÁC DEBUG")
        local gD = grid()
        action(gD, "Quét lại vai trò & list", function()
            refreshRoles(true); fillList(); clearESP(); updateESP()
            toast("Debug", "Đã cập nhật", C.Accent)
        end, C.Accent)
        action(gD, "Bật ESP tất cả", function()
            S.ESP_Seeker = true; S.ESP_Hider = true
            clearESP(); updateESP(); syncToggles()
        end, C.Accent)

        local myId = debugRefreshId
        task.spawn(function()
            while not unloaded and debugRefreshId == myId and sc.Parent do
                task.wait(1.2)
                if debugRefreshId ~= myId or not sc.Parent then break end
                fillList()
            end
        end)

    elseif tab == "SAFE" then
        groupTitle("BẢO VỆ & TIỆN ÍCH")
        local g = grid()
        toggle(g, "Anti-AFK", "AntiAFK")
        toggle(g, "Anti-Void", "AntiVoid")
        toggle(g, "Anti-Kick", "AntiKick")
        slider("Ngưỡng cảnh báo Seeker", "AlertDist", 10, 150, 5, "m")

        groupTitle("KÍCH HOẠT NÚT GAME")
        local gGame = grid()
        action(gGame, "👻 Bấm Tàng hình", function()
            local n = clickGameButton({"tàng hình","tang hinh","invisible"})
            toast("Game Button", n > 0 and "Đã bấm Tàng hình" or "Không thấy nút", n > 0 and C.Accent or C.Red)
        end, C.Accent)
        action(gGame, "👁 Tiết lộ tất cả", function()
            local n = clickGameButton({"tiết lộ tất cả","tiet lo tat ca","reveal"})
            toast("Game Button", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Gold or C.Red)
        end, C.Gold)
        action(gGame, "💀 Giết tất cả", function()
            local n = clickGameButton({"giết tất cả","giet tat ca","kill all"})
            toast("Game Button", n > 0 and "Đã bấm" or "Không thấy nút", C.Red)
        end, C.Red)
        action(gGame, "🔒 Bấm Khoá nhân vật", function()
            local n = clickGameButton({"khoá nhân vật","khóa nhân vật","lock character"})
            toast("Game Button", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Gold or C.Red)
        end, C.Gold)
    end

    -- Re-apply search filter if there's a query
    if searchBox and searchBox.Text ~= "" then
        applySearch(searchBox.Text)
    end
end

for i, t in ipairs(tabs) do
    local b = Instance.new("TextButton", Sidebar)
    b.Size = UDim2.new(1, 0, 0, 32)
    b.BackgroundColor3 = C.Sidebar
    b.Text = t.label
    b.TextColor3 = C.SubText
    b.TextSize = 9
    b.Font = getFonts().Bold
    b.LayoutOrder = i
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 8)
    sideButtons[t.key] = b
    b.MouseButton1Click:Connect(function() renderTab(t.key) end)
end

local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(58, 22)
    b.BackgroundColor3 = C.Card
    b.BackgroundTransparency = 0.1
    b.Text = text
    b.TextColor3 = C.Accent
    b.TextSize = 8
    b.Font = getFonts().Bold
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 11); stroke(b, C.Accent, 1, 0.5)
    b.MouseButton1Click:Connect(cb)
end

quickButton("TELE", function()
    local _, hRoot = getNearestHiderInFOV()
    if hRoot then teleportTo(hRoot.Position) end
end)
quickButton("INVIS", function()
    S.TrueInvisible = not S.TrueInvisible
    if S.TrueInvisible then clickGameButton({"tàng hình","invisible"}) else restoreCharAppearance() end
    syncToggles()
    toast("Tàng hình", S.TrueInvisible and "Bật" or "Tắt", S.TrueInvisible and C.Accent or C.SubText)
end)
quickButton("FIX", function()
    S.Noclip = false; S.Freeze = false
    clearFly()
    local c = char()
    if c then
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true; p.Anchored = false end
        end
    end
    local h = hum()
    if h then h.WalkSpeed = 16; h.PlatformStand = false end
    restoreCharAppearance()
    syncToggles()
    toast("Fix", "Đã khôi phục nhân vật", C.Green)
end)
quickButton("SÚNG", function()
    local g = equipGun()
    toast("Vũ khí", g and ("Đã cầm " .. g.Name) or "Không có súng", g and C.Green or C.Red)
end)

--==== Search box hookup ====
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    applySearch(searchBox.Text)
end)

--==================================================
-- KEY LOGIC
--==================================================
local function onCreateLink4M()
    kLinkStatus.Text = "Đang tạo Key FREETKL và Link4M..."
    kLinkStatus.TextColor3 = C.Accent
    kInput.Text = ""
    kStatus.Text = ""

    task.spawn(function()
        local key = genRandomKey()
        local now = os.time()
        local exp = now + KEY_TTL_SECONDS

        keyDB = keyDB or {}
        keyDB[key] = {tier = "USER", expires = exp, device = DEVICE_ID, used = false}
        saveKeyDB(keyDB)

        local displayUrl = KEY_DISPLAY_BASE .. "?key=" .. key .. "&expires=" .. tostring(exp)
        local short, err = createLink4M(displayUrl)

        if short then
            local copied = copyToClipboard(short)
            kLinkBox.Text = short
            kLinkStatus.Text = copied
                and "📋 Đã copy link! Mở trình duyệt → vượt quảng cáo → lấy Key → nhập lại."
                or  "Copy link ở ô trên → mở trình duyệt → vượt quảng cáo để lấy Key."
            kLinkStatus.TextColor3 = C.Accent
            kStatus.Text = "Key gắn thiết bị này • Dùng 1 lần duy nhất."
            kStatus.TextColor3 = C.SubText
            toast("Link4M", "Đã tạo link. Vượt link để lấy Key!", C.Green)
        else
            keyDB[key] = nil
            saveKeyDB(keyDB)
            kLinkBox.Text = displayUrl
            kLinkStatus.Text = "⚠️ Lỗi: " .. tostring(err) .. "\n(Bấm lại để thử key mới)"
            kLinkStatus.TextColor3 = C.Gold
            toast("Link4M", "Lỗi API: " .. tostring(err), C.Red)
        end
    end)
end

local linkCooldownUntil = 0
kCreateLink.MouseButton1Click:Connect(function()
    if os.clock() < linkCooldownUntil then
        local left = math.ceil(linkCooldownUntil - os.clock())
        kLinkStatus.Text = "⏳ Chờ " .. left .. "s trước khi tạo link mới."
        kLinkStatus.TextColor3 = C.Gold
        return
    end
    linkCooldownUntil = os.clock() + 15
    onCreateLink4M()
end)

--==================================================
-- UNLOCK / OPEN / CLOSE
--==================================================
local function setWindowOpen(open)
    uiOpen = open
    if open then
        Window.Visible = true
        Window.Size = UDim2.fromOffset(0, 0)
        TweenService:Create(Window, TweenInfo.new(0.24, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(520, 348)}):Play()
        FAB.Text = "−"; FAB.TextColor3 = C.Accent2
    else
        TweenService:Create(Window, TweenInfo.new(0.18), {Size = UDim2.fromOffset(0, 0)}):Play()
        task.delay(0.19, function() if not uiOpen then Window.Visible = false end end)
        FAB.Text = "⚡"; FAB.TextColor3 = C.Accent
    end
end

local currentTier = "USER"
local function unlockHub(key, tier)
    unlocked = true
    currentTier = tier or "USER"
    KeyWindow.Visible = false
    FAB.Visible = true
    refreshRoles(true)
    renderTab("ESP")
    setWindowOpen(true)
    local persisted, persistErr = saveKey(key, tier)
    if not persisted then
        toast("Lưu Key", "Không lưu được phiên: " .. tostring(persistErr), C.Red)
    else
        toast("Key hợp lệ", "Đã lưu Key • Tier: " .. currentTier, C.Green)
    end
end

local verifyingKey = false
kVerify.MouseButton1Click:Connect(function()
    if verifyingKey then return end
    local key = normalizeKey(kInput.Text)
    if key == "" then
        kStatus.Text = "❌ Chưa nhập Key!"
        kStatus.TextColor3 = C.Red
        return
    end
    verifyingKey = true
    kVerify.Text = "ĐANG KIỂM TRA..."
    kVerify.BackgroundColor3 = C.Card
    kVerify.TextColor3 = C.Accent
    kVerify.AutoButtonColor = false
    kStatus.Text = "Đang kiểm tra Key..."
    kStatus.TextColor3 = C.Accent

    task.spawn(function()
        local ok, tier, reason = checkKey(key, "redeem")
        verifyingKey = false
        kVerify.Text = "XÁC NHẬN"
        kVerify.BackgroundColor3 = C.Accent
        kVerify.TextColor3 = C.Bg
        if ok then
            unlockHub(key, tier)
        else
            if reason == "expired" then kStatus.Text = "❌ Key đã hết hạn!"
            elseif reason == "used" then kStatus.Text = "❌ Key đã được sử dụng (1 lần)!"
            elseif reason == "device" then kStatus.Text = "❌ Key dành cho thiết bị khác!"
            elseif reason == "storage" then kStatus.Text = "❌ Không lưu được file Key!"
            else kStatus.Text = "❌ Key không hợp lệ!" end
            kStatus.TextColor3 = C.Red
            toast("Key", kStatus.Text, C.Red)
        end
    end)
end)

FAB.MouseButton1Click:Connect(function()
    if not unlocked or panicMode then return end
    setWindowOpen(not uiOpen)
end)

Power.MouseButton1Click:Connect(function()
    if unlocked then
        setWindowOpen(false)
        toast("Hệ thống", "Đã ẩn menu — bấm ⚡ để mở lại", C.Accent)
    end
end)

UserInputService.InputBegan:Connect(function(input, processed)
    if processed or not unlocked or unloaded then return end
    local keyMap = {RightShift = Enum.KeyCode.RightShift, F2 = Enum.KeyCode.F2, LeftCtrl = Enum.KeyCode.LeftControl}
    if input.KeyCode == (keyMap[UI_CFG.ToggleKey] or Enum.KeyCode.RightShift) then
        setWindowOpen(not uiOpen)
    end
end)

--==== FAB Pulse + Status bar update loops ====
task.spawn(function()
    while not unloaded do
        if FAB.Visible and not uiOpen then
            local ring = Instance.new("Frame", FAB)
            ring.AnchorPoint = Vector2.new(0.5, 0.5)
            ring.Position = UDim2.new(0.5, 0, 0.5, 0)
            ring.Size = UDim2.fromOffset(48, 48)
            ring.BackgroundTransparency = 1
            ring.BorderSizePixel = 0
            ring.ZIndex = 98
            corner(ring, 24)
            local rs = stroke(ring, C.Accent, 2, 0.3)
            TweenService:Create(ring, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(84, 84)
            }):Play()
            TweenService:Create(rs, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Transparency = 1
            }):Play()
            task.delay(1.5, function() ring:Destroy() end)
            task.wait(0.9)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    local frameCount, frameStart = 0, os.clock()
    while not unloaded do
        RunService.RenderStepped:Wait()
        frameCount += 1
        local elapsed = os.clock() - frameStart
        if elapsed >= 1 then
            if statusFPS and statusFPS.Parent then
                statusFPS.Text = tostring(frameCount) .. " FPS"
                statusFPS.TextColor3 = frameCount >= 55 and C.Green or (frameCount >= 30 and C.Gold or C.Red)
            end
            frameCount = 0
            frameStart = os.clock()
        end
    end
end)

task.spawn(function()
    local Stats = game:GetService("Stats")
    while not unloaded do
        task.wait(1.2)
        if unlocked then
            pcall(function()
                local ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
                if statusPing and statusPing.Parent then
                    statusPing.Text = tostring(math.floor(ping)) .. " ms"
                    statusPing.TextColor3 = ping < 80 and C.Green or (ping < 150 and C.Gold or C.Red)
                end
            end)
            local r = localRole()
            if statusRole and statusRole.Parent then
                statusRole.Text = r
                statusRole.TextColor3 = r == "Seeker" and C.Orange or C.Green
            end
            if statusTier and statusTier.Parent then
                statusTier.Text = currentTier
                statusTier.TextColor3 = currentTier == "ADMIN" and C.Gold
                    or (currentTier == "TRIAL" and C.Accent2 or C.Accent)
            end
        end
    end
end)
