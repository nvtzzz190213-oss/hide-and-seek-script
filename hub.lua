--[[
    HIDE AND SEEK EXTREME v12.2 FULL
    Fix Seeker It! + Fix RightFoot/LeftFoot
    + Seeker: Catch All (Bắt toàn bộ 1 lần)
    + Hider: Sky Lock (Bay cực cao & Cố định)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local old = PG:FindFirstChild("HideSeekLightGui")
if old then old:Destroy() end

local C = {
    Bg = Color3.fromRGB(244,246,249),
    White = Color3.fromRGB(255,255,255),
    Sidebar = Color3.fromRGB(238,242,247),
    Border = Color3.fromRGB(208,215,224),
    Teal = Color3.fromRGB(0,184,184),
    TealLight = Color3.fromRGB(224,247,247),
    TextDark = Color3.fromRGB(34,40,49),
    TextGray = Color3.fromRGB(105,115,130),
    Red = Color3.fromRGB(225,70,70),
    Green = Color3.fromRGB(40,180,99),
    Gold = Color3.fromRGB(245,180,40),
    Orange = Color3.fromRGB(255,130,0)
}

local S = {
    -- ESP & Visual
    ESP = false, ESPDistance = true, ESPSeeker = false, ESPCoin = false,
    ESPRole = true, Tracer = false, SeekerAlert = false, AlertDist = 18,
    StealthInvisible = false,

    -- Character
    WalkEnabled = false, WalkSpeed = 28,
    JumpEnabled = false, JumpPower = 80,
    InfiniteJump = false, Noclip = false, Invisible = false,
    WallHide = false, AutoBunnyHop = false, HitboxExpander = false,
    BurstActive = false,
    SkyLock = false, SkyHeight = 15000,   -- Hider Sky Lock
    AutoCatchAll = false,                 -- Seeker Auto Catch All

    -- Fly & Camera
    Fly = false, FlySpeed = 60, FlyUp = false, FlyDown = false,
    Freecam = false, FreecamSpeed = 50,
    AutoEscape = false,

    -- Teleport & Auto
    AutoCoin = false, SmartCoin = true,
    AutoTag = false, AutoRejoin = false,

    -- Anti & Visual
    AntiAFK = false, AntiVoid = false,
    AntiKick = true, AntiRemoteBan = true, AntiDisconnect = true, AntiDetection = true,
    Fullbright = false, LowGFX = false,

    -- HUD
    FPS = true, Ping = true, GameStatus = true,
    BlockedCount = 0, Logs = {}
}

local espCache = {}
local coinESPCache = {}
local tracerLines = {}
local coinsCache = {}
local coinsScanning = false
local lastCoinScan = 0

local charParts = {}
local charDecals = {}
local savedCFrame = nil
local lastSafeCFrame = nil
local lastRejoin = 0
local burstEnd = 0
local rejoinTriggered = false

local flyVelocity, flyGyro
local flyPanel
local freecamCFrame = nil
local freecamSavedCamType = nil
local freecamPad
local hitboxPart = nil
local freecamMoveDir = Vector3.zero
local skyPos = nil
local lastCatchAll = 0

local uiOpen = true
local minimized = false
local panicMode = false
local currentTab = "ESP"
local sideButtons = {}
local toggleCallbacks = {}
local fullbrightOriginal
local lowGfxOriginals = {}
local pingStat = nil
local gameStatusText = ""

-- Forward declarations
local stopFly
local updateESP
local applyCharMods
local restoreCharacter
local setFullbright
local toggleLowGFX
local startSkyLock
local stopSkyLock
local catchAllHiders

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function log(msg)
    table.insert(S.Logs, 1, "• " .. msg)
    while #S.Logs > 8 do table.remove(S.Logs) end
end

local function tween(obj, props)
    TweenService:Create(obj, TweenInfo.new(0.15, Enum.EasingStyle.Quad), props):Play()
end

local function refreshCharCache()
    table.clear(charParts)
    table.clear(charDecals)
    local c = char()
    if not c then return end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") then
            charParts[p] = {col = p.CanCollide, trans = p.LocalTransparencyModifier, rawTrans = p.Transparency}
        elseif p:IsA("Decal") or p:IsA("Texture") then
            charDecals[p] = p.Transparency
        end
    end
end

--==================================================
-- SEEKER DETECTION (IT!)
--==================================================
local seekerCache = {}
local SEEKER_KEYWORDS = {"seeker","hunter","it","tag","săn","người săn","chaser","monster","killer","slap"}

local function matchSeekerText(txt)
    if type(txt) ~= "string" then return false end
    local low = txt:lower()
    for _, kw in ipairs(SEEKER_KEYWORDS) do
        if low == kw then return true end
        if #kw > 2 and low:find(kw, 1, true) then
            if kw == "it" then
                if low == "it" or low == "it!" or low:find("[it]", 1, true) or low:find("'it'", 1, true) or low:find("it!", 1, true) then
                    return true
                end
            else
                return true
            end
        end
    end
    return false
end

local function inspectInstancesForSeeker(inst)
    if not inst then return false end
    local okA, attrs = pcall(function() return inst:GetAttributes() end)
    if okA and type(attrs) == "table" then
        for k, v in pairs(attrs) do
            if type(k) == "string" and matchSeekerText(k) then
                if v == true or (type(v) == "string" and matchSeekerText(v)) then return true end
            end
            if type(v) == "string" and (v == "Seeker" or v == "It" or matchSeekerText(v)) then
                local kLow = tostring(k):lower()
                if kLow:find("role") or kLow:find("team") or kLow:find("class") or kLow:find("type") then
                    return true
                end
            end
        end
    end
    local okT, hasTag = pcall(function()
        for _, tag in ipairs(CollectionService:GetTags(inst)) do
            if matchSeekerText(tag) then return true end
        end
        return false
    end)
    if okT and hasTag then return true end

    for _, v in ipairs(inst:GetChildren()) do
        if v:IsA("BoolValue") and matchSeekerText(v.Name) and v.Value == true then return true end
        if v:IsA("StringValue") and matchSeekerText(v.Name) then
            if matchSeekerText(v.Value) or v.Value == "Seeker" or v.Value == "It" then return true end
        end
        if v:IsA("ObjectValue") and matchSeekerText(v.Name) and v.Value ~= nil then return true end
    end
    return false
end

local function getGlobalSeekerTarget()
    local containers = {ReplicatedStorage, Workspace}
    for _, container in ipairs(containers) do
        for _, obj in ipairs(container:GetDescendants()) do
            if obj:IsA("ObjectValue") and matchSeekerText(obj.Name) and obj.Value then
                local val = obj.Value
                if val:IsA("Player") then return val.Name end
                if val:IsA("Model") and Players:GetPlayerFromCharacter(val) then
                    return Players:GetPlayerFromCharacter(val).Name
                end
            elseif obj:IsA("StringValue") and matchSeekerText(obj.Name) then
                if obj.Value ~= "" then return obj.Value end
            end
            if (obj:IsA("Folder") or obj:IsA("Configuration") or obj:IsA("Model")) and matchSeekerText(obj.Name) then
                for _, ch in ipairs(obj:GetChildren()) do
                    if ch:IsA("ObjectValue") and ch.Value then
                        if ch.Value:IsA("Player") then return ch.Value.Name end
                        if ch.Value:IsA("Model") and Players:GetPlayerFromCharacter(ch.Value) then
                            return Players:GetPlayerFromCharacter(ch.Value).Name
                        end
                    end
                    if ch:IsA("StringValue") and ch.Value ~= "" then return ch.Value end
                end
            end
        end
    end
    return nil
end

local function getSpectatingTarget()
    for _, obj in ipairs(PG:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Visible and obj.Text ~= "" then
            local t = obj.Text
            if t:find("theo dõi", 1, true) or t:find("spectat", 1, true) or t:find("observ", 1, true) then
                local name = t:match("'(.-)'") or t:match('"(.-)"')
                if name and #name > 0 then return name end
            end
        end
    end
    return nil
end

local function computeSeeker(p)
    if not p then return false end
    if inspectInstancesForSeeker(p) then return true end
    if p.Team and matchSeekerText(p.Team.Name) then return true end

    local c = p.Character
    if c then
        if inspectInstancesForSeeker(c) then return true end
        for _, container in ipairs({c, p:FindFirstChildOfClass("Backpack")}) do
            if container then
                for _, obj in ipairs(container:GetChildren()) do
                    if obj:IsA("Tool") then
                        if matchSeekerText(obj.Name) or matchSeekerText(obj.ToolTip) then return true end
                        if inspectInstancesForSeeker(obj) then return true end
                    end
                    if (obj:IsA("Accessory") or obj:IsA("Shirt") or obj:IsA("Pants")) and matchSeekerText(obj.Name) then
                        return true
                    end
                end
            end
        end
        local head = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
        if head then
            for _, d in ipairs(head:GetDescendants()) do
                if d:IsA("TextLabel") and d.Visible and d.Text ~= "" then
                    if d.Text:lower() == "it!" or d.Text:lower() == "it" or d.Text:lower():find("seeker")
                    or d.Text:lower():find("người săn") then
                        return true
                    end
                end
            end
        end
        local hl = c:FindFirstChildOfClass("Highlight")
        if hl then
            local col = hl.FillColor
            if col.R > 0.8 and col.G < 0.4 and col.B < 0.4 then return true end
        end
    end

    local globalName = getGlobalSeekerTarget()
    if globalName and (p.Name == globalName or p.DisplayName == globalName) then return true end

    local spec = getSpectatingTarget()
    if spec and (p.Name == spec or p.DisplayName == spec) then return true end

    return false
end

local function isSeeker(p)
    if not p or p == LP then return false end
    local cached = seekerCache[p]
    local now = os.clock()
    if cached and now - cached.time < 0.4 then return cached.value end
    local val = false
    local ok, res = pcall(computeSeeker, p)
    if ok then val = res end
    seekerCache[p] = {value = val, time = now}
    return val
end

local function isLocalSeeker()
    return isSeeker(LP)
end

Players.PlayerRemoving:Connect(function(p) seekerCache[p] = nil end)

local BODY_PART_WORDS = {
    "humanoid","root","torso","arm","leg","head","foot","hand",
    "upper","lower","left","right","mesh","shirt","pants","face",
    "hair","hat","accessory","handle","part","body","neck","waist"
}
local function isBodyPartName(n)
    local low = n:lower()
    for _, w in ipairs(BODY_PART_WORDS) do
        if low == w or low:find(w, 1, true) then return true end
    end
    return false
end

local function getDisguiseName(p)
    local c = p and p.Character
    if not c then return "" end
    local ok, val = pcall(function()
        return c:GetAttribute("Disguise") or c:GetAttribute("Prop") or p:GetAttribute("Disguise")
    end)
    if ok and type(val) == "string" and #val > 0 and not isBodyPartName(val) then
        return val
    end
    return ""
end

--==================================================
-- COIN SCANNER
--==================================================
local COIN_EXCLUDE = {
    "door","gate","wall","floor","spawn","button","lever","sign","board",
    "npc","shop","stand","gui","ui","hatch","portal","badge","trap",
    "ladder","slide","platform","checkpoint","teleport","zone","kill","lava","cửa"
}
local function containsAny(str, list)
    for _, kw in ipairs(list) do
        if str:find(kw, 1, true) then return true end
    end
    return false
end

local function isCoinPart(obj)
    if not obj:IsA("BasePart") then return false end
    if obj.Transparency >= 1 then return false end
    local c = char()
    if c and obj:IsDescendantOf(c) then return false end

    local sz = obj.Size
    local maxDim = math.max(sz.X, sz.Y, sz.Z)
    local minDim = math.min(sz.X, sz.Y, sz.Z)
    if maxDim > 8 or minDim < 0.15 then return false end

    local n = obj.Name:lower()
    if containsAny(n, COIN_EXCLUDE) then return false end

    if n == "credit" or n == "credits" or n == "coin" or n == "coins"
    or n == "cr" or n == "cash" or n == "money" or n == "gem"
    or n == "token" or n == "creditpart" or n == "coinpart" then
        return true
    end
    if n:find("credit", 1, true) or n:find("coin", 1, true)
    or n:find("cash", 1, true) or n:find("money", 1, true)
    or n:find("gem", 1, true) or n:find("token", 1, true) then
        if not n:find("board", 1, true) and not n:find("gui", 1, true) and not n:find("shop", 1, true) then
            return true
        end
    end
    if n:find("_cr", 1, true) or n:find("cr_", 1, true) then return true end

    local prompt = obj:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        local txt = (prompt.ActionText .. " " .. prompt.ObjectText):lower()
        if txt:find("credit") or txt:find("coin") or txt:find("nhặt")
        or txt:find("collect") or txt:find("xu") then
            return true
        end
    end

    local p1 = obj.Parent
    if p1 and p1 ~= Workspace then
        local pn = p1.Name:lower()
        if (pn:find("credit") or pn:find("coin") or pn:find("pickup"))
        and not containsAny(pn, COIN_EXCLUDE) then
            return true
        end
    end
    return false
end

local function scanCoinsAsync(force)
    if coinsScanning then return end
    local now = os.clock()
    if not force and now - lastCoinScan < 4 then return end
    lastCoinScan = now
    coinsScanning = true
    task.spawn(function()
        local list = {}
        local count = 0
        pcall(function()
            for _, obj in ipairs(Workspace:GetDescendants()) do
                count += 1
                if count % 400 == 0 then task.wait() end
                if isCoinPart(obj) then table.insert(list, obj) end
            end
        end)
        coinsCache = list
        log("Tìm thấy " .. #coinsCache .. " xu hợp lệ")
        coinsScanning = false
    end)
end

local function collectCoin(coin)
    if not coin or not coin.Parent or not isCoinPart(coin) then return end
    local prompt = coin:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        pcall(function()
            prompt.HoldDuration = 0
            prompt:InputHoldBegin()
            prompt:InputHoldEnd()
        end)
    end
    local cd = coin:FindFirstChildOfClass("ClickDetector")
    if cd then
        pcall(function()
            if fireclickdetector then fireclickdetector(cd) end
        end)
    end
    local root = hrp()
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(coin.Position + Vector3.new(0, 2.2, 0))
    end
end

local function teleportAllCoins(maxCount)
    if #coinsCache == 0 then scanCoinsAsync(true); task.wait(0.15) end
    local root = hrp()
    if not root then return 0 end
    local count = 0
    for _, coin in ipairs(coinsCache) do
        if coin and coin.Parent and coin.Transparency < 1 and isCoinPart(coin) then
            collectCoin(coin)
            count += 1
            task.wait(0.08)
            if maxCount and count >= maxCount then break end
        end
    end
    return count
end

--==================================================
-- NEAREST FINDERS
--==================================================
local function getNearestSeeker(maxDist)
    local root = hrp()
    if not root then return nil, math.huge end
    local best, dist = nil, maxDist or math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and isSeeker(p) then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < dist then dist = d; best = p end
            end
        end
    end
    return best, dist
end

local function getNearestHider(maxDist)
    local root = hrp()
    if not root then return nil, math.huge end
    local best, dist = nil, maxDist or math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and not isSeeker(p) then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < dist then dist = d; best = p end
            end
        end
    end
    return best, dist
end

local function getNearestPlayer()
    local root = hrp()
    if not root then return nil end
    local best, dist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if r then
                local d = (r.Position - root.Position).Magnitude
                if d < dist then dist = d; best = p end
            end
        end
    end
    return best
end

--==================================================
-- TRACER
--==================================================
local hasDrawing = (Drawing ~= nil)
local function clearTracers()
    for _, obj in pairs(tracerLines) do
        if obj.line and obj.line.Remove then obj.line:Remove() end
    end
    table.clear(tracerLines)
end

local function updateTracers()
    if not hasDrawing then return end
    if not S.Tracer or panicMode then
        if next(tracerLines) then clearTracers() end
        return
    end
    local cam = Workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local myRoot = hrp()
    if not myRoot then clearTracers(); return end

    local activePlayers = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
            activePlayers[p] = true
            local seeker = isSeeker(p)
            if not S.ESPSeeker or seeker then
                local entry = tracerLines[p]
                if not entry then
                    local line = Drawing.new("Line")
                    line.Thickness = 1.5
                    line.Transparency = 0.85
                    line.Color = seeker and Color3.fromRGB(255,130,0) or Color3.fromRGB(80,255,140)
                    tracerLines[p] = {line = line}
                    entry = tracerLines[p]
                end
                entry.line.Color = seeker and Color3.fromRGB(255,130,0) or Color3.fromRGB(80,255,140)
                local pos, onScreen = cam:WorldToViewportPoint(p.Character.HumanoidRootPart.Position)
                if onScreen and pos.Z > 0 then
                    entry.line.Visible = true
                    entry.line.From = Vector2.new(vp.X/2, vp.Y)
                    entry.line.To = Vector2.new(pos.X, pos.Y)
                else
                    entry.line.Visible = false
                end
            else
                local entry = tracerLines[p]
                if entry then
                    if entry.line.Remove then entry.line:Remove() end
                    tracerLines[p] = nil
                end
            end
        end
    end
    for p, entry in pairs(tracerLines) do
        if not activePlayers[p] then
            if entry.line.Remove then entry.line:Remove() end
            tracerLines[p] = nil
        end
    end
end

--==================================================
-- ESP
--==================================================
local function removeESP(p)
    local e = espCache[p]
    if not e then return end
    if e.Highlight then e.Highlight:Destroy() end
    if e.Billboard then e.Billboard:Destroy() end
    espCache[p] = nil
end

local function clearCoinESP()
    for obj, e in pairs(coinESPCache) do
        if e.Highlight then e.Highlight:Destroy() end
        if e.Billboard then e.Billboard:Destroy() end
    end
    table.clear(coinESPCache)
end

local function clearESP()
    for p in pairs(espCache) do removeESP(p) end
    clearCoinESP()
end

local function updateCoinESP()
    if not S.ESPCoin or panicMode then
        if next(coinESPCache) then clearCoinESP() end
        return
    end
    if #coinsCache == 0 and not coinsScanning then scanCoinsAsync(false) end
    local myRoot = hrp()
    local myPos = myRoot and myRoot.Position

    for obj, e in pairs(coinESPCache) do
        if not obj or not obj.Parent or obj.Transparency >= 1 or not isCoinPart(obj) then
            if e.Highlight then e.Highlight:Destroy() end
            if e.Billboard then e.Billboard:Destroy() end
            coinESPCache[obj] = nil
        end
    end

    for _, coin in ipairs(coinsCache) do
        if coin and coin.Parent and coin.Transparency < 1 and isCoinPart(coin) then
            if not coinESPCache[coin] then
                local hl = Instance.new("Highlight")
                hl.Adornee = coin
                hl.FillColor = C.Gold
                hl.OutlineColor = Color3.new(1,1,1)
                hl.FillTransparency = 0.45
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Parent = coin

                local bb = Instance.new("BillboardGui")
                bb.Adornee = coin
                bb.Size = UDim2.fromOffset(100, 22)
                bb.StudsOffset = Vector3.new(0, 1.8, 0)
                bb.AlwaysOnTop = true
                bb.MaxDistance = 350
                bb.Parent = coin

                local lbl = Instance.new("TextLabel")
                lbl.Size = UDim2.fromScale(1,1)
                lbl.BackgroundTransparency = 1
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 11
                lbl.TextStrokeTransparency = 0.2
                lbl.TextStrokeColor3 = Color3.new(0,0,0)
                lbl.TextColor3 = C.Gold
                lbl.Text = "Xu"
                lbl.Parent = bb

                coinESPCache[coin] = {Highlight = hl, Billboard = bb, Label = lbl}
            end
            if myPos and coinESPCache[coin] then
                local dist = (coin.Position - myPos).Magnitude
                coinESPCache[coin].Label.Text = S.ESPDistance and ("Xu [" .. math.floor(dist) .. "m]") or "Xu"
            end
        end
    end
end

updateESP = function()
    if not S.ESP or panicMode then
        if next(espCache) then for p in pairs(espCache) do removeESP(p) end end
    else
        local myRoot = hrp()
        if myRoot then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then
                    local c = p.Character
                    local root = c and c:FindFirstChild("HumanoidRootPart")
                    local seeker = isSeeker(p)

                    if root and (not S.ESPSeeker or seeker) then
                        local e = espCache[p]
                        local color = seeker and C.Orange or C.Green

                        if not e or e.Character ~= c then
                            removeESP(p)
                            local hl = Instance.new("Highlight")
                            hl.Adornee = c
                            hl.FillColor = color
                            hl.OutlineColor = Color3.new(1,1,1)
                            hl.FillTransparency = 0.55
                            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                            hl.Parent = c

                            local bb = Instance.new("BillboardGui")
                            bb.Adornee = root
                            bb.Size = UDim2.fromOffset(170,25)
                            bb.StudsOffset = Vector3.new(0,3.2,0)
                            bb.AlwaysOnTop = true
                            bb.MaxDistance = 500
                            bb.Parent = c

                            local txt = Instance.new("TextLabel")
                            txt.Size = UDim2.fromScale(1,1)
                            txt.BackgroundTransparency = 1
                            txt.Font = Enum.Font.GothamBold
                            txt.TextSize = 11
                            txt.TextStrokeTransparency = 0.2
                            txt.TextStrokeColor3 = Color3.new(0,0,0)
                            txt.TextColor3 = color
                            txt.Parent = bb

                            e = {Highlight = hl, Billboard = bb, Label = txt, Character = c}
                            espCache[p] = e
                        else
                            e.Highlight.FillColor = color
                            e.Label.TextColor3 = color
                        end

                        local dist = (root.Position - myRoot.Position).Magnitude
                        local role = ""
                        if S.ESPRole then
                            role = seeker and "[SEEKER / IT] " or "[HIDER] "
                        elseif seeker then
                            role = "[IT!] "
                        end
                        local disguise = getDisguiseName(p)
                        local extra = disguise ~= "" and (" • " .. disguise) or ""
                        local text = role .. p.DisplayName .. extra
                        if S.ESPDistance then
                            text = text .. " [" .. math.floor(dist) .. "m]"
                        end
                        e.Label.Text = text
                    else
                        removeESP(p)
                    end
                end
            end
        end
    end
    updateCoinESP()
    updateTracers()
end

Players.PlayerRemoving:Connect(removeESP)

--==================================================
-- SEEKER ALERT UI
--==================================================
local AlertUI = Instance.new("ScreenGui")
AlertUI.Name = "HSE_Alert"
AlertUI.ResetOnSpawn = false
AlertUI.IgnoreGuiInset = true
AlertUI.DisplayOrder = 9990
AlertUI.Parent = PG

local alertEdges = {}
for _, side in ipairs({"Top","Bottom","Left","Right"}) do
    local f = Instance.new("Frame")
    f.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
    f.BorderSizePixel = 0
    f.BackgroundTransparency = 1
    f.ZIndex = 5
    if side == "Top" then
        f.Size = UDim2.new(1,0,0,14); f.Position = UDim2.new(0,0,0,0)
    elseif side == "Bottom" then
        f.Size = UDim2.new(1,0,0,14); f.Position = UDim2.new(0,0,1,-14)
    elseif side == "Left" then
        f.Size = UDim2.new(0,14,1,0); f.Position = UDim2.new(0,0,0,0)
    else
        f.Size = UDim2.new(0,14,1,0); f.Position = UDim2.new(1,-14,0,0)
    end
    f.Parent = AlertUI
    alertEdges[side] = f
end

local AlertLabel = Instance.new("TextLabel")
AlertLabel.Size = UDim2.fromOffset(260, 30)
AlertLabel.Position = UDim2.new(0.5, -130, 0, 34)
AlertLabel.BackgroundColor3 = Color3.fromRGB(180, 30, 30)
AlertLabel.BackgroundTransparency = 0.15
AlertLabel.TextColor3 = Color3.new(1,1,1)
AlertLabel.Font = Enum.Font.GothamBold
AlertLabel.TextSize = 13
AlertLabel.Text = ""
AlertLabel.Visible = false
AlertLabel.ZIndex = 10
AlertLabel.Parent = AlertUI
Instance.new("UICorner", AlertLabel).CornerRadius = UDim.new(0, 8)

local function updateSeekerAlert()
    if not S.SeekerAlert or panicMode or isLocalSeeker() or S.SkyLock then
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do
            if f.BackgroundTransparency ~= 1 then f.BackgroundTransparency = 1 end
        end
        return
    end
    local _, dist = getNearestSeeker(S.AlertDist + 5)
    if dist and dist <= S.AlertDist then
        local pulse = 0.55 + 0.35 * math.abs(math.sin(os.clock() * 7))
        for _, f in pairs(alertEdges) do
            f.BackgroundTransparency = math.clamp(pulse, 0.25, 0.85)
        end
        AlertLabel.Visible = true
        AlertLabel.Text = string.format("[!] SEEKER GẦN: %dm", math.floor(dist))
    else
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do
            if f.BackgroundTransparency ~= 1 then f.BackgroundTransparency = 1 end
        end
    end
end

--==================================================
-- HITBOX & CHARACTER MODS
--==================================================
local function updateHitbox()
    local c = char()
    local root = hrp()
    if not c or not root then
        if hitboxPart then hitboxPart:Destroy(); hitboxPart = nil end
        return
    end
    if S.HitboxExpander then
        if not hitboxPart or hitboxPart.Parent ~= c then
            if hitboxPart then hitboxPart:Destroy() end
            local p = Instance.new("Part")
            p.Name = "HSE_Hitbox"
            p.Size = Vector3.new(15, 15, 15)
            p.Transparency = 1
            p.CanCollide = false
            p.CanTouch = true
            p.CanQuery = false
            p.Massless = true
            p.Anchored = false
            p.Parent = c
            hitboxPart = p
        end
        if hitboxPart.Size ~= Vector3.new(15, 15, 15) and not S.BurstActive then
            -- giữ kích thước do catchAll set nếu chưa reset
        end
        if not S._CatchAllTemp then
            hitboxPart.Size = Vector3.new(15, 15, 15)
        end
        hitboxPart.CFrame = root.CFrame
    elseif hitboxPart then
        hitboxPart:Destroy()
        hitboxPart = nil
    end
end

applyCharMods = function()
    local c = char()
    if not c then return end
    if next(charParts) == nil then refreshCharCache() end

    for part, data in pairs(charParts) do
        if part and part.Parent then
            if S.Noclip or S.WallHide or S.SkyLock then
                if part.CanCollide then part.CanCollide = false end
            else
                if data.col ~= nil and part.CanCollide ~= data.col then
                    part.CanCollide = data.col
                end
            end

            if S.WallHide or S.SkyLock then
                if not part.Anchored then part.Anchored = true end
            else
                if part.Anchored and not S.Fly then part.Anchored = false end
            end

            if S.StealthInvisible then
                if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
                if part.Transparency ~= 1 then part.Transparency = 1 end
            elseif S.Invisible then
                if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
            else
                if data.trans ~= nil and part.LocalTransparencyModifier ~= data.trans then
                    part.LocalTransparencyModifier = data.trans
                end
                if not S.StealthInvisible and data.rawTrans ~= nil and part.Transparency ~= data.rawTrans then
                    part.Transparency = data.rawTrans
                end
            end
        end
    end

    for dec, orig in pairs(charDecals) do
        if dec and dec.Parent then
            if S.StealthInvisible then
                if dec.Transparency ~= 1 then dec.Transparency = 1 end
            else
                if dec.Transparency ~= orig then dec.Transparency = orig end
            end
        end
    end
    if S.StealthInvisible then
        for _, obj in ipairs(c:GetDescendants()) do
            if obj:IsA("BillboardGui") or obj:IsA("SurfaceGui") then
                if obj.Enabled then obj.Enabled = false end
            end
        end
    end

    -- Sky Lock ép vị trí cố định trên trời
    if S.SkyLock and skyPos then
        local root = hrp()
        if root then
            if not root.Anchored then root.Anchored = true end
            if (root.Position - skyPos).Magnitude > 1 then
                root.CFrame = CFrame.new(skyPos)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end
        local h = hum()
        if h then
            if not h.PlatformStand then h.PlatformStand = true end
            if h.WalkSpeed ~= 0 then h.WalkSpeed = 0 end
        end
    else
        local h = hum()
        if h then
            if S.WalkEnabled and not S.Fly and not S.BurstActive then
                if h.WalkSpeed ~= S.WalkSpeed then h.WalkSpeed = S.WalkSpeed end
            end
            if S.JumpEnabled and not S.Fly then
                if h.JumpPower ~= S.JumpPower then
                    h.UseJumpPower = true
                    h.JumpPower = S.JumpPower
                end
            end
        end
    end
end

RunService.Stepped:Connect(function()
    if not S.Noclip and not S.WallHide and not S.SkyLock then return end
    for part in pairs(charParts) do
        if part and part.Parent then
            if S.Noclip or S.WallHide or S.SkyLock then
                if part.CanCollide then part.CanCollide = false end
            end
            if S.WallHide or S.SkyLock then
                if not part.Anchored then part.Anchored = true end
            end
        end
    end
    if S.SkyLock and skyPos then
        local r = hrp()
        if r then
            if not r.Anchored then r.Anchored = true end
            if (r.Position - skyPos).Magnitude > 1 then
                r.CFrame = CFrame.new(skyPos)
                r.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end
end)

--==================================================
-- SKY LOCK (HIDER)
--==================================================
startSkyLock = function()
    local root = hrp()
    local h = hum()
    if not root or not h then return end

    if S.Fly then stopFly() end
    if S.WallHide then
        S.WallHide = false
        if toggleCallbacks.WallHide then toggleCallbacks.WallHide() end
    end

    S.SkyLock = true
    local x, z = root.Position.X, root.Position.Z
    skyPos = Vector3.new(x, S.SkyHeight, z)

    for part in pairs(charParts) do
        if part and part.Parent then
            part.Anchored = true
            part.CanCollide = false
            part.AssemblyLinearVelocity = Vector3.zero
        end
    end
    root.Anchored = true
    root.CFrame = CFrame.new(skyPos)
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    h.PlatformStand = true
    h.WalkSpeed = 0

    log("☁️ Sky Lock ON tại độ cao " .. S.SkyHeight .. " studs")
end

stopSkyLock = function()
    S.SkyLock = false
    skyPos = nil

    local root = hrp()
    local h = hum()

    for part in pairs(charParts) do
        if part and part.Parent then
            part.Anchored = false
            part.AssemblyLinearVelocity = Vector3.zero
        end
    end

    if h then
        h.PlatformStand = false
        h.WalkSpeed = S.WalkEnabled and S.WalkSpeed or 16
    end

    if root then
        local target = lastSafeCFrame or savedCFrame
        if target then
            root.CFrame = target + Vector3.new(0, 3, 0)
        else
            root.CFrame = CFrame.new(root.Position.X, 100, root.Position.Z)
        end
        root.AssemblyLinearVelocity = Vector3.zero
    end

    log("⬇️ Đã tắt Sky Lock, trở về mặt đất")
end

--==================================================
-- FLY & FREECAM
--==================================================
stopFly = function()
    S.Fly = false
    S.FlyUp = false
    S.FlyDown = false
    if flyVelocity then flyVelocity:Destroy(); flyVelocity = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end
    local h = hum()
    if h then h.PlatformStand = false end
    if flyPanel then flyPanel.Visible = false end
end

local function startFly()
    if S.SkyLock then stopSkyLock() end
    local root = hrp()
    local h = hum()
    if not root or not h then return end
    stopFly()
    S.Fly = true
    flyVelocity = Instance.new("BodyVelocity")
    flyVelocity.MaxForce = Vector3.new(1e5,1e5,1e5)
    flyVelocity.P = 1e5
    flyVelocity.Velocity = Vector3.zero
    flyVelocity.Parent = root

    flyGyro = Instance.new("BodyGyro")
    flyGyro.MaxTorque = Vector3.new(1e5,1e5,1e5)
    flyGyro.P = 1e4
    flyGyro.CFrame = root.CFrame
    flyGyro.Parent = root

    h.PlatformStand = true
    if flyPanel then flyPanel.Visible = true end
end

local function stopFreecam()
    S.Freecam = false
    local cam = Workspace.CurrentCamera
    if cam then
        cam.CameraType = freecamSavedCamType or Enum.CameraType.Custom
        cam.CameraSubject = hum() or char()
    end
    freecamCFrame = nil
    freecamMoveDir = Vector3.zero
    if freecamPad then freecamPad.Visible = false end
end

local function startFreecam()
    local cam = Workspace.CurrentCamera
    if not cam then return end
    freecamSavedCamType = cam.CameraType
    freecamCFrame = cam.CFrame
    cam.CameraType = Enum.CameraType.Scriptable
    S.Freecam = true
    if freecamPad then freecamPad.Visible = true end
    log("Freecam ON")
end

RunService.RenderStepped:Connect(function(dt)
    if S.Fly then
        local root = hrp()
        local h = hum()
        local cam = Workspace.CurrentCamera
        if not root or not h or not flyVelocity or not flyGyro then
            stopFly()
        else
            local velocity = h.MoveDirection * S.FlySpeed
            if S.FlyUp then velocity += Vector3.new(0, S.FlySpeed, 0) end
            if S.FlyDown then velocity -= Vector3.new(0, S.FlySpeed, 0) end
            flyVelocity.Velocity = velocity
            if cam then
                flyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + cam.CFrame.LookVector)
            end
            h.PlatformStand = true
        end
    end

    if S.Freecam and freecamCFrame then
        local cam = Workspace.CurrentCamera
        if not cam then return end
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
            move += freecamCFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
            move -= freecamCFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
            move += freecamCFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
            move -= freecamCFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) or UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            move += Vector3.new(0,1,0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
            move -= Vector3.new(0,1,0)
        end
        if freecamMoveDir.Magnitude > 0 then
            move += freecamCFrame:VectorToWorldSpace(freecamMoveDir)
        end
        if move.Magnitude > 0 then
            freecamCFrame = freecamCFrame + move.Unit * S.FreecamSpeed * dt
        end
        cam.CFrame = freecamCFrame
    end
end)

--==================================================
-- FULLBRIGHT & LOW GFX
--==================================================
setFullbright = function(v)
    S.Fullbright = v
    if v then
        fullbrightOriginal = {
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            Brightness = Lighting.Brightness,
            ClockTime = Lighting.ClockTime
        }
        Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.Brightness = 2
        Lighting.ClockTime = 14
        log("Fullbright ON")
    else
        if fullbrightOriginal then
            Lighting.Ambient = fullbrightOriginal.Ambient
            Lighting.OutdoorAmbient = fullbrightOriginal.OutdoorAmbient
            Lighting.Brightness = fullbrightOriginal.Brightness
            Lighting.ClockTime = fullbrightOriginal.ClockTime
        end
        log("Fullbright OFF")
    end
end

toggleLowGFX = function(v)
    S.LowGFX = v
    if v then
        table.clear(lowGfxOriginals)
        lowGfxOriginals.GlobalShadows = Lighting.GlobalShadows
        lowGfxOriginals.FogEnd = Lighting.FogEnd
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
        task.spawn(function()
            local count = 0
            local typesToHide = {
                ParticleEmitter = true, Trail = true, Beam = true,
                Fire = true, Smoke = true, Sparkles = true
            }
            for _, obj in ipairs(Workspace:GetDescendants()) do
                count += 1
                if count % 400 == 0 then task.wait() end
                local cls = obj.ClassName
                if typesToHide[cls] then
                    lowGfxOriginals[obj] = obj.Enabled
                    obj.Enabled = false
                elseif cls == "Decal" or cls == "Texture" then
                    lowGfxOriginals[obj] = obj.Transparency
                    obj.Transparency = 1
                end
            end
        end)
        log("FPS Booster ON")
    else
        for obj, val in pairs(lowGfxOriginals) do
            if typeof(obj) == "Instance" and obj.Parent then
                pcall(function()
                    if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
                    or obj:IsA("Fire") or obj:IsA("Smoke") or obj:IsA("Sparkles") then
                        obj.Enabled = val
                    elseif obj:IsA("Decal") or obj:IsA("Texture") then
                        obj.Transparency = val
                    end
                end)
            end
        end
        if lowGfxOriginals.GlobalShadows ~= nil then Lighting.GlobalShadows = lowGfxOriginals.GlobalShadows end
        if lowGfxOriginals.FogEnd ~= nil then Lighting.FogEnd = lowGfxOriginals.FogEnd end
        table.clear(lowGfxOriginals)
        log("FPS Booster OFF")
    end
end

--==================================================
-- KILL / TAG REMOTES + CATCH ALL (SEEKER)
--==================================================
local killRemotes = {}
local function scanKillRemotes()
    killRemotes = {}
    for _, obj in ipairs(ReplicatedStorage:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            local n = obj.Name:lower()
            if n:find("kill") or n:find("tag") or n:find("hit") or n:find("catch")
            or n:find("stun") or n:find("slap") or n:find("caught") or n:find("seeker") then
                table.insert(killRemotes, obj)
            end
        end
    end
end

local function activateSeekerTools()
    local c = char()
    local containers = {c, LP:FindFirstChildOfClass("Backpack")}
    for _, cont in ipairs(containers) do
        if cont then
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Tool") then
                    local n = obj.Name:lower()
                    if n:find("tag") or n:find("slap") or n:find("hand") or n:find("sword")
                    or n:find("bat") or n:find("catch") or n:find("hit") or n:find("seeker") then
                        pcall(function() obj:Activate() end)
                    end
                end
            end
        end
    end
end

local function tagTarget(target)
    if not target or target == LP then return end
    local c = target.Character
    if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid")
    local r = c:FindFirstChild("HumanoidRootPart")
    if #killRemotes == 0 then scanKillRemotes() end

    local argSets = {
        {target}, {c}, {h}, {r},
        {target.Name}, {target, true}, {c, true}, {true, target},
        {target.Character}, {target.UserId}, {target, c}, {c, h}
    }
    for _, rem in ipairs(killRemotes) do
        for _, args in ipairs(argSets) do
            pcall(function()
                if rem:IsA("RemoteEvent") then
                    rem:FireServer(table.unpack(args))
                else
                    rem:InvokeServer(table.unpack(args))
                end
            end)
        end
    end
    if h then pcall(function() h.Health = 0 end) end
end

catchAllHiders = function()
    if S.SkyLock then
        stopSkyLock()
        if toggleCallbacks.SkyLock then toggleCallbacks.SkyLock() end
    end

    scanKillRemotes()
    local hiders = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and not isSeeker(p) then
            local c = p.Character
            local r = c and c:FindFirstChild("HumanoidRootPart")
            if c and r then table.insert(hiders, p) end
        end
    end
    if #hiders == 0 then
        log("Không có Hider nào để bắt")
        return 0
    end

    local root = hrp()
    if not root then return 0 end

    local oldHitbox = S.HitboxExpander
    S._CatchAllTemp = true
    S.HitboxExpander = true
    updateHitbox()
    if hitboxPart then
        hitboxPart.Size = Vector3.new(80, 80, 80)
        hitboxPart.CanTouch = true
        hitboxPart.CanCollide = false
    end

    local caught = 0
    local seekerMode = isLocalSeeker()

    for _, hider in ipairs(hiders) do
        local hc = hider.Character
        local hr = hc and hc:FindFirstChild("HumanoidRootPart")
        if hr then
            -- Teleport sát người hider
            root.Anchored = false
            root.CFrame = hr.CFrame * CFrame.new(0, 0, 2)
            if hitboxPart then hitboxPart.CFrame = hr.CFrame end
            task.wait(0.04)

            activateSeekerTools()
            tagTarget(hider)

            root.CFrame = hr.CFrame
            if hitboxPart then hitboxPart.CFrame = hr.CFrame end
            task.wait(0.03)
            caught += 1
        end
    end

    S.HitboxExpander = oldHitbox
    S._CatchAllTemp = nil
    if not oldHitbox and hitboxPart then
        hitboxPart:Destroy()
        hitboxPart = nil
    elseif hitboxPart then
        hitboxPart.Size = Vector3.new(15, 15, 15)
    end

    log(string.format("🎯 Đã bắt toàn bộ %d/%d người! (%s)", caught, #hiders, seekerMode and "Seeker" or "Thử lệnh"))
    return caught
end

--==================================================
-- ANTI-BAN
--==================================================
local function setupAntiBan()
    if hookmetamethod and getnamecallmethod then
        pcall(function()
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and S.AntiKick then
                    S.BlockedCount += 1
                    return
                end
                if (method == "FireServer" or method == "InvokeServer") then
                    if not (checkcaller and checkcaller()) and S.AntiRemoteBan then
                        local rname = nil
                        if typeof(self) == "Instance" then rname = self.Name end
                        if rname then
                            local low = rname:lower()
                            if low:find("ban") or low:find("kick") or low:find("anticheat")
                            or low:find("report") or low:find("detect") or low:find("exploit") then
                                S.BlockedCount += 1
                                return
                            end
                        end
                    end
                end
                return oldNamecall(self, ...)
            end))
        end)
    end
    pcall(function()
        local net = game:GetService("NetworkClient")
        local oldD = net.Disconnect
        if oldD then
            net.Disconnect = function(self, ...)
                if S.AntiDisconnect then
                    S.BlockedCount += 1
                    return
                end
                return oldD(self, ...)
            end
        end
    end)
    if S.AntiDetection then
        pcall(function()
            if identifyexecutor then identifyexecutor = function() return "Roblox" end end
        end)
    end
end

--==================================================
-- SAVE / LOAD CONFIG
--==================================================
local CONFIG_FILE = "HSE_v12_config.json"
local CONFIG_KEYS = {
    "ESP","ESPDistance","ESPSeeker","ESPCoin","ESPRole","Tracer","SeekerAlert","AlertDist",
    "StealthInvisible","WalkEnabled","WalkSpeed","JumpEnabled","JumpPower","InfiniteJump",
    "Noclip","Invisible","WallHide","AutoBunnyHop","HitboxExpander","FlySpeed","FreecamSpeed",
    "AutoEscape","SmartCoin","AutoTag","AutoRejoin","AntiAFK","AntiVoid","AntiKick",
    "AntiRemoteBan","AntiDisconnect","AntiDetection","Fullbright","LowGFX","FPS","Ping","GameStatus",
    "SkyLock","SkyHeight","AutoCatchAll"
}

local function saveConfig()
    local data = {}
    for _, k in ipairs(CONFIG_KEYS) do data[k] = S[k] end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(data) end)
    if not ok then log("Lỗi lưu config"); return end
    if writefile then
        pcall(function() writefile(CONFIG_FILE, encoded) end)
    else
        local genv = getgenv and getgenv() or _G
        genv.HSE_SavedConfig = encoded
    end
    log("Đã lưu cấu hình")
end

local function loadConfig()
    local encoded
    if readfile and isfile and isfile(CONFIG_FILE) then
        pcall(function() encoded = readfile(CONFIG_FILE) end)
    end
    if not encoded then
        local genv = getgenv and getgenv() or _G
        encoded = genv.HSE_SavedConfig
    end
    if not encoded then log("Chưa có config để tải"); return end
    local ok, data = pcall(function() return HttpService:JSONDecode(encoded) end)
    if not ok or type(data) ~= "table" then log("Config lỗi"); return end
    for _, k in ipairs(CONFIG_KEYS) do
        if data[k] ~= nil then S[k] = data[k] end
    end
    for _, render in pairs(toggleCallbacks) do pcall(render) end
    if S.Fullbright then setFullbright(true) end
    if S.LowGFX then toggleLowGFX(true) end
    if S.Fly then startFly() end
    if S.Freecam then startFreecam() end
    if S.SkyLock then startSkyLock() end
    log("Đã tải cấu hình")
end

--==================================================
-- GUI BASE
--==================================================
local GUI = Instance.new("ScreenGui")
GUI.Name = "HideSeekLightGui"
GUI.ResetOnSpawn = false
GUI.IgnoreGuiInset = true
GUI.DisplayOrder = 9999
GUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
GUI.Parent = PG

local Scale = Instance.new("UIScale")
Scale.Parent = GUI

local function updateScale()
    local camera = Workspace.CurrentCamera
    if not camera then return end
    local v = camera.ViewportSize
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

--==================================================
-- DRAG SYSTEM
--==================================================
local dragState = nil

local function makeDraggable(frame, handle)
    handle.Active = true
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if input.Target and input.Target ~= handle then
                if input.Target:IsA("TextButton")
                or input.Target:IsA("ImageButton")
                or input.Target:IsA("TextBox") then
                    return
                end
            end
            dragState = {
                frame = frame,
                startPos = frame.Position,
                startInput = input.Position
            }
        end
    end)
end

UserInputService.InputChanged:Connect(function(input)
    if not dragState then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - dragState.startInput
        dragState.frame.Position = UDim2.new(
            dragState.startPos.X.Scale, dragState.startPos.X.Offset + delta.X,
            dragState.startPos.Y.Scale, dragState.startPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if dragState and (input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch) then
        dragState = nil
    end
end)

--==================================================
-- MAIN WINDOW
--==================================================
local Window = Instance.new("Frame")
Window.Name = "MainWindow"
Window.Size = UDim2.fromOffset(540, 295)
Window.Position = UDim2.new(0.5, -270, 0.5, -147)
Window.BackgroundColor3 = C.Bg
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.ZIndex = 10
Window.Parent = GUI
corner(Window, 10)
stroke(Window, C.Border, 1.5)

local ToggleBar = Instance.new("TextButton")
ToggleBar.Name = "ToggleMenuBar"
ToggleBar.Size = UDim2.fromOffset(130, 34)
ToggleBar.Position = UDim2.new(0, 10, 0, 62)
ToggleBar.BackgroundColor3 = C.White
ToggleBar.Text = "☰ HIDE & SEEK"
ToggleBar.TextColor3 = C.TextDark
ToggleBar.Font = Enum.Font.GothamBold
ToggleBar.TextSize = 11
ToggleBar.AutoButtonColor = false
ToggleBar.Active = true
ToggleBar.ZIndex = 80
ToggleBar.Parent = GUI
corner(ToggleBar, 7)
stroke(ToggleBar, C.Teal, 1.5)

local lastToggleTime = 0
local function toggleMenu()
    if os.clock() - lastToggleTime < 0.25 then return end
    lastToggleTime = os.clock()
    uiOpen = not uiOpen
    Window.Visible = uiOpen and not panicMode
    ToggleBar.Text = uiOpen and "☰ HIDE & SEEK" or "☰ MỞ MENU"
    ToggleBar.BackgroundColor3 = uiOpen and C.White or C.TealLight
    ToggleBar.TextColor3 = uiOpen and C.TextDark or C.Teal
end

local tbDrag = nil
local tbMoved = false
ToggleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        tbMoved = false
        tbDrag = {startPos = ToggleBar.Position, startInput = input.Position}
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not tbDrag then return end
    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then
        local delta = input.Position - tbDrag.startInput
        if delta.Magnitude > 14 then tbMoved = true end
        if tbMoved then
            ToggleBar.Position = UDim2.new(
                tbDrag.startPos.X.Scale, tbDrag.startPos.X.Offset + delta.X,
                tbDrag.startPos.Y.Scale, tbDrag.startPos.Y.Offset + delta.Y
            )
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if tbDrag and (input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch) then
        local wasMoved = tbMoved
        tbDrag = nil
        tbMoved = false
        if not wasMoved then toggleMenu() end
    end
end)

ToggleBar.MouseButton1Click:Connect(toggleMenu)

local Top = Instance.new("Frame")
Top.Size = UDim2.new(1, 0, 0, 30)
Top.BackgroundColor3 = C.White
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 10)
makeDraggable(Window, Top)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -95, 1, 0)
Title.Position = UDim2.fromOffset(30, 0)
Title.BackgroundTransparency = 1
Title.Text = "HIDE & SEEK EXTREME • v12.2"
Title.TextColor3 = C.TextDark
Title.Font = Enum.Font.GothamBold
Title.TextSize = 10
Title.Active = false
Title.Parent = Top

local Logo = Instance.new("Frame")
Logo.Size = UDim2.fromOffset(16, 16)
Logo.Position = UDim2.new(0, 8, 0.5, -8)
Logo.BackgroundColor3 = C.TextDark
Logo.Active = false
Logo.Parent = Top
corner(Logo, 20)

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.fromOffset(22, 22)
MinBtn.Position = UDim2.new(1, -54, 0.5, -11)
MinBtn.BackgroundTransparency = 1
MinBtn.Text = "—"
MinBtn.TextColor3 = C.TextGray
MinBtn.TextSize = 14
MinBtn.ZIndex = 13
MinBtn.Parent = Top

local Power = Instance.new("TextButton")
Power.Size = UDim2.fromOffset(25, 25)
Power.Position = UDim2.new(1, -28, 0.5, -12)
Power.BackgroundTransparency = 1
Power.Text = "⏻"
Power.TextColor3 = C.Red
Power.TextSize = 16
Power.ZIndex = 13
Power.Parent = Top

local function closeMenu()
    if os.clock() - lastToggleTime < 0.25 then return end
    lastToggleTime = os.clock()
    uiOpen = false
    Window.Visible = false
    ToggleBar.Text = "☰ MỞ MENU"
    ToggleBar.BackgroundColor3 = C.TealLight
    ToggleBar.TextColor3 = C.Teal
end
Power.MouseButton1Click:Connect(closeMenu)

MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        Window.Size = UDim2.fromOffset(140, 32)
        MinBtn.Text = "＋"
    else
        Window.Size = UDim2.fromOffset(540, 295)
        MinBtn.Text = "—"
    end
end)

local Sidebar = Instance.new("ScrollingFrame")
Sidebar.Position = UDim2.fromOffset(0, 30)
Sidebar.Size = UDim2.fromOffset(88, 237)
Sidebar.BackgroundColor3 = C.Sidebar
Sidebar.BorderSizePixel = 0
Sidebar.ScrollBarThickness = 2
Sidebar.AutomaticCanvasSize = Enum.AutomaticSize.Y
Sidebar.CanvasSize = UDim2.new()
Sidebar.ZIndex = 11
Sidebar.Parent = Window

local SideLayout = Instance.new("UIListLayout")
SideLayout.Padding = UDim.new(0, 3)
SideLayout.SortOrder = Enum.SortOrder.LayoutOrder
SideLayout.Parent = Sidebar

local SidePadding = Instance.new("UIPadding")
SidePadding.PaddingTop = UDim.new(0, 5)
SidePadding.PaddingLeft = UDim.new(0, 3)
SidePadding.PaddingRight = UDim.new(0, 3)
SidePadding.Parent = Sidebar

local Right = Instance.new("Frame")
Right.Position = UDim2.fromOffset(88, 30)
Right.Size = UDim2.new(1, -88, 1, -60)
Right.BackgroundColor3 = C.White
Right.BorderSizePixel = 0
Right.ZIndex = 11
Right.Parent = Window

local Body = Instance.new("ScrollingFrame")
Body.Position = UDim2.fromOffset(0, 2)
Body.Size = UDim2.new(1, 0, 1, -2)
Body.BackgroundTransparency = 1
Body.BorderSizePixel = 0
Body.ScrollBarThickness = 3
Body.ScrollBarImageColor3 = C.Teal
Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
Body.CanvasSize = UDim2.new()
Body.ZIndex = 12
Body.Parent = Right

local BodyPad = Instance.new("UIPadding")
BodyPad.PaddingLeft = UDim.new(0, 7)
BodyPad.PaddingRight = UDim.new(0, 7)
BodyPad.PaddingTop = UDim.new(0, 5)
BodyPad.PaddingBottom = UDim.new(0, 8)
BodyPad.Parent = Body

local BodyLayout = Instance.new("UIListLayout")
BodyLayout.Padding = UDim.new(0, 6)
BodyLayout.SortOrder = Enum.SortOrder.LayoutOrder
BodyLayout.Parent = Body

local Bottom = Instance.new("Frame")
Bottom.Position = UDim2.new(0, 88, 1, -28)
Bottom.Size = UDim2.new(1, -88, 0, 28)
Bottom.BackgroundColor3 = C.Bg
Bottom.BorderSizePixel = 0
Bottom.ZIndex = 11
Bottom.Parent = Window

local BottomLayout = Instance.new("UIListLayout")
BottomLayout.FillDirection = Enum.FillDirection.Horizontal
BottomLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
BottomLayout.VerticalAlignment = Enum.VerticalAlignment.Center
BottomLayout.Padding = UDim.new(0, 4)
BottomLayout.Parent = Bottom

--==================================================
-- UI BUILDERS
--==================================================
local function groupTitle(text)
    local t = Instance.new("TextLabel")
    t.Size = UDim2.new(1, 0, 0, 16)
    t.BackgroundTransparency = 1
    t.Text = "  " .. text
    t.TextColor3 = C.TextGray
    t.Font = Enum.Font.GothamBold
    t.TextSize = 9
    t.TextXAlignment = Enum.TextXAlignment.Left
    t.Parent = Body
    return t
end

local function grid()
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 0)
    f.AutomaticSize = Enum.AutomaticSize.Y
    f.BackgroundTransparency = 1
    f.Parent = Body

    local g = Instance.new("UIGridLayout")
    g.CellSize = UDim2.new(0.5, -3, 0, 27)
    g.CellPadding = UDim2.fromOffset(5, 5)
    g.SortOrder = Enum.SortOrder.LayoutOrder
    g.Parent = f
    return f
end

local function toggle(parent, label, key, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -3, 0, 27)
    b.BackgroundColor3 = S[key] and C.Teal or C.White
    b.Text = ""
    b.AutoButtonColor = false
    b.ZIndex = 13
    b.Parent = parent
    corner(b, 5)
    stroke(b, C.Border, 1)

    local mark = Instance.new("TextLabel")
    mark.Size = UDim2.fromOffset(18, 18)
    mark.Position = UDim2.fromOffset(5, 4)
    mark.BackgroundColor3 = S[key] and C.White or C.Bg
    mark.Text = S[key] and "✓" or ""
    mark.TextColor3 = C.Teal
    mark.Font = Enum.Font.GothamBold
    mark.TextSize = 11
    mark.Parent = b
    corner(mark, 4)

    local txt = Instance.new("TextLabel")
    txt.Position = UDim2.fromOffset(26, 0)
    txt.Size = UDim2.new(1, -28, 1, 0)
    txt.BackgroundTransparency = 1
    txt.Text = label
    txt.TextColor3 = S[key] and C.White or C.TextDark
    txt.Font = Enum.Font.Gotham
    txt.TextSize = 8
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.TextWrapped = true
    txt.Parent = b

    local function render()
        local on = S[key]
        tween(b, {BackgroundColor3 = on and C.Teal or C.White})
        mark.Text = on and "✓" or ""
        mark.BackgroundColor3 = on and C.White or C.Bg
        txt.TextColor3 = on and C.White or C.TextDark
    end
    toggleCallbacks[key] = render

    b.MouseButton1Click:Connect(function()
        S[key] = not S[key]
        render()
        if callback then
            local ok, err = pcall(callback, S[key])
            if not ok then warn("[HSE]", err) end
        end
    end)
    return b
end

local function action(parent, label, callback, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.5, -3, 0, 27)
    b.BackgroundColor3 = color or C.TealLight
    b.Text = label
    b.TextColor3 = color and C.White or C.Teal
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.AutoButtonColor = true
    b.ZIndex = 13
    b.Parent = parent
    corner(b, 5)
    stroke(b, C.Border, 1)

    b.MouseButton1Click:Connect(function()
        local ok, err = pcall(callback)
        if not ok then
            warn("[HSE]", err)
            log("Lỗi: " .. tostring(err))
        end
    end)
    return b
end

local function speedChoices(title, values, key)
    groupTitle(title)
    local f = Instance.new("Frame")
    f.Size = UDim2.new(1, 0, 0, 26)
    f.BackgroundTransparency = 1
    f.Parent = Body
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.Padding = UDim.new(0, 4)
    layout.Parent = f

    local buttons = {}
    local function refresh()
        for _, v in ipairs(buttons) do
            local active = v.Value == S[key]
            v.Button.BackgroundColor3 = active and C.Teal or C.White
            v.Button.TextColor3 = active and C.White or C.TextDark
        end
    end

    for _, value in ipairs(values) do
        local b = Instance.new("TextButton")
        local width = math.max(42, #tostring(value) * 7 + 10)
        b.Size = UDim2.fromOffset(width, 22)
        b.BackgroundColor3 = C.White
        b.Text = tostring(value)
        b.TextColor3 = C.TextDark
        b.Font = Enum.Font.GothamBold
        b.TextSize = 9
        b.ZIndex = 13
        b.Parent = f
        corner(b, 4)
        stroke(b, C.Border, 1)

        table.insert(buttons, {Button = b, Value = value})
        b.MouseButton1Click:Connect(function()
            S[key] = value
            refresh()
            if key == "SkyHeight" and S.SkyLock then
                startSkyLock()
                log("Đổi độ cao Sky Lock: " .. tostring(value))
            end
        end)
    end
    refresh()
end

local function clearBody()
    for _, v in ipairs(Body:GetChildren()) do
        if v:IsA("Frame") or v:IsA("TextLabel") then
            v:Destroy()
        end
    end
end

--==================================================
-- FLY PANEL
--==================================================
flyPanel = Instance.new("Frame")
flyPanel.Size = UDim2.fromOffset(54, 162)
flyPanel.Position = UDim2.new(1, -66, 0.5, -81)
flyPanel.BackgroundColor3 = C.White
flyPanel.Visible = false
flyPanel.ZIndex = 40
flyPanel.Active = true
flyPanel.Parent = GUI
corner(flyPanel, 25)
stroke(flyPanel, C.Teal, 1.5)
makeDraggable(flyPanel, flyPanel)

local function flyButton(text, y, callbackDown, callbackUp, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(36, 36)
    b.Position = UDim2.new(0.5, -18, 0, y)
    b.BackgroundColor3 = color or C.Teal
    b.Text = text
    b.TextColor3 = C.White
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.ZIndex = 41
    b.Parent = flyPanel
    corner(b, 30)

    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if callbackDown then callbackDown() end
        end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            if callbackUp then callbackUp() end
        end
    end)
end

flyButton("▲", 8, function() S.FlyUp = true end, function() S.FlyUp = false end)
flyButton("▼", 52, function() S.FlyDown = true end, function() S.FlyDown = false end)
flyButton("✕", 96, function()
    stopFly()
    if toggleCallbacks.Fly then toggleCallbacks.Fly() end
end, nil, C.Red)

--==================================================
-- FREECAM PAD
--==================================================
freecamPad = Instance.new("Frame")
freecamPad.Size = UDim2.fromOffset(120, 120)
freecamPad.Position = UDim2.new(1, -140, 1, -180)
freecamPad.BackgroundColor3 = C.White
freecamPad.BackgroundTransparency = 0.25
freecamPad.Visible = false
freecamPad.ZIndex = 45
freecamPad.Active = true
freecamPad.Parent = GUI
corner(freecamPad, 14)
stroke(freecamPad, C.Teal, 1.3)

local function padBtn(txt, pos, dir)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(34, 34)
    b.Position = pos
    b.BackgroundColor3 = C.Teal
    b.Text = txt
    b.TextColor3 = C.White
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.ZIndex = 46
    b.Parent = freecamPad
    corner(b, 8)
    b.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            freecamMoveDir = freecamMoveDir + dir
        end
    end)
    b.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            freecamMoveDir = freecamMoveDir - dir
        end
    end)
end

padBtn("▲", UDim2.fromOffset(43, 6), Vector3.new(0,0,-1))
padBtn("▼", UDim2.fromOffset(43, 80), Vector3.new(0,0,1))
padBtn("◀", UDim2.fromOffset(6, 43), Vector3.new(-1,0,0))
padBtn("▶", UDim2.fromOffset(80, 43), Vector3.new(1,0,0))

local exitCamBtn = Instance.new("TextButton")
exitCamBtn.Size = UDim2.fromOffset(30, 20)
exitCamBtn.Position = UDim2.fromOffset(45, 46)
exitCamBtn.BackgroundColor3 = C.Red
exitCamBtn.Text = "✕"
exitCamBtn.TextColor3 = C.White
exitCamBtn.Font = Enum.Font.GothamBold
exitCamBtn.TextSize = 11
exitCamBtn.ZIndex = 46
exitCamBtn.Parent = freecamPad
corner(exitCamBtn, 6)
exitCamBtn.MouseButton1Click:Connect(function()
    stopFreecam()
    if toggleCallbacks.Freecam then toggleCallbacks.Freecam() end
end)

--==================================================
-- TAB RENDER
--==================================================
local function renderTab(tab)
    currentTab = tab
    clearBody()

    for name, b in pairs(sideButtons) do
        local active = name == tab
        b.BackgroundColor3 = active and C.Teal or C.Sidebar
        b.TextColor3 = active and C.White or C.TextDark
    end

    if tab == "ESP" then
        groupTitle("HIỂN THỊ NGƯỜI CHƠI")
        local g = grid()
        toggle(g, "ESP Highlight", "ESP")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Hiện Vai trò (Hider/Seeker)", "ESPRole")
        toggle(g, "Chỉ hiện Seeker", "ESPSeeker")
        toggle(g, "Tracer Line (Đường chỉ)", "Tracer")
        toggle(g, "Cảnh báo Seeker gần", "SeekerAlert")

        groupTitle("HIỂN THỊ XU & TÀNG HÌNH")
        local g2 = grid()
        toggle(g2, "ESP Xu / Credit", "ESPCoin", function(v)
            if v then scanCoinsAsync(true) end
        end)
        toggle(g2, "Tàng hình triệt để (Stealth)", "StealthInvisible", function(v)
            applyCharMods()
        end)

        groupTitle("THAO TÁC")
        local g3 = grid()
        action(g3, "Tắt toàn bộ ESP", function()
            S.ESP = false; S.ESPCoin = false; S.Tracer = false
            clearESP(); clearTracers()
            if toggleCallbacks.ESP then toggleCallbacks.ESP() end
            if toggleCallbacks.ESPCoin then toggleCallbacks.ESPCoin() end
            if toggleCallbacks.Tracer then toggleCallbacks.Tracer() end
            log("Đã tắt ESP & Tracer")
        end, C.Red)

        action(g3, "Quét cập nhật ESP", function()
            clearESP()
            scanCoinsAsync(true)
            updateESP()
            log("Đã quét lại")
        end)

        local info = Instance.new("TextLabel")
        info.Size = UDim2.new(1, 0, 0, 30)
        info.BackgroundColor3 = C.TealLight
        info.TextColor3 = C.Teal
        info.TextWrapped = true
        info.Font = Enum.Font.Gotham
        info.TextSize = 8
        info.Text = "Xanh lá: Hider • Cam đỏ: Seeker/It. Tự nhận diện qua Attribute, Value, Tool, Nameplate và chế độ quan sát."
        info.Parent = Body
        corner(info, 5)

    elseif tab == "NHÂN VẬT" then
        -- ===== SKY LOCK (HIDER) =====
        groupTitle("TRÊN TRỜI & CỐ ĐỊNH (HIDER)")
        speedChoices("ĐỘ CAO SKY (STUDS)", {3000, 8000, 15000, 25000}, "SkyHeight")
        local gSky = grid()
        toggle(gSky, "☁️ Sky Lock (Trên trời)", "SkyLock", function(v)
            if v then
                startSkyLock()
            else
                stopSkyLock()
            end
        end)
        action(gSky, "☁️ Lên trời ngay", function()
            S.SkyLock = true
            if toggleCallbacks.SkyLock then toggleCallbacks.SkyLock() end
            startSkyLock()
        end, C.Teal)
        action(gSky, "⬇️ Về mặt đất", function()
            stopSkyLock()
            if toggleCallbacks.SkyLock then toggleCallbacks.SkyLock() end
        end, C.Orange)

        -- ===== WALK / JUMP =====
        speedChoices("WALK SPEED", {16,28,45,70,110}, "WalkSpeed")
        local g0 = grid()
        toggle(g0, "Bật WalkSpeed", "WalkEnabled")
        toggle(g0, "Speed Burst (3s x85)", "BurstActive", function(v)
            if v then
                S.BurstActive = true
                burstEnd = os.clock() + 3
                local h = hum()
                if h then h.WalkSpeed = 85 end
                log("Speed Burst 3 giây!")
            end
        end)

        speedChoices("JUMP POWER", {50,80,120,180}, "JumpPower")
        local g1 = grid()
        toggle(g1, "Bật JumpPower", "JumpEnabled")
        toggle(g1, "Auto Bunny Hop", "AutoBunnyHop")

        -- ===== XUYÊN TƯỜNG =====
        groupTitle("XUYÊN TƯỜNG & SINH TỒN")
        local g2 = grid()
        toggle(g2, "Noclip (Xuyên tường)", "Noclip", function() applyCharMods() end)
        toggle(g2, "Wall Hide (Noclip + Đóng băng)", "WallHide", function() applyCharMods() end)
        toggle(g2, "Invisible cục bộ", "Invisible", function() applyCharMods() end)
        toggle(g2, "Infinite Jump", "InfiniteJump")

        -- ===== HỖ TRỢ SEEKER: BẮT TOÀN BỘ =====
        groupTitle("HỖ TRỢ SEEKER (BẮT TẤT CẢ)")
        local gCatch = grid()
        action(gCatch, "🎯 BẮT TẤT CẢ NGƯỜI", function()
            task.spawn(function()
                catchAllHiders()
            end)
        end, C.Red)
        toggle(gCatch, "Auto Catch All (Seeker)", "AutoCatchAll", function(v)
            if v then
                scanKillRemotes()
                log("Bật Auto Catch All (khi làm Seeker)")
            else
                log("Tắt Auto Catch All")
            end
        end)
        toggle(gCatch, "Hitbox Expander (15x15)", "HitboxExpander", function(v)
            if v then log("Bật Hitbox Expander") else
                if hitboxPart then hitboxPart:Destroy(); hitboxPart = nil end
            end
        end)
        toggle(gCatch, "Auto Tag (Khi làm Seeker)", "AutoTag")

        groupTitle("KHÔI PHỤC")
        local g4 = grid()
        action(g4, "Khôi phục nhân vật", restoreCharacter, C.Green)

    elseif tab == "BAY / CAM" then
        groupTitle("FLY MOBILE")
        local g = grid()
        toggle(g, "Bật / Tắt Fly", "Fly", function(v)
            if v then startFly(); log("Fly ON")
            else stopFly(); log("Fly OFF") end
        end)
        action(g, "Dừng bay khẩn cấp", function()
            stopFly()
            if toggleCallbacks.Fly then toggleCallbacks.Fly() end
        end, C.Red)
        speedChoices("TỐC ĐỘ BAY", {30,60,100,160}, "FlySpeed")

        groupTitle("CAMERA TỰ DO (FREECAM)")
        local g2 = grid()
        toggle(g2, "Bật Freecam", "Freecam", function(v)
            if v then startFreecam() else stopFreecam() end
        end)
        speedChoices("TỐC ĐỘ FREECAM", {20,40,70,110}, "FreecamSpeed")
        action(g2, "Thoát Freecam", function()
            stopFreecam()
            if toggleCallbacks.Freecam then toggleCallbacks.Freecam() end
        end, C.Red)

        groupTitle("THOÁT HIỂM")
        local g3 = grid()
        toggle(g3, "Auto Escape (Seeker < 8m)", "AutoEscape")

    elseif tab == "DỊCH CHUYỂN" then
        groupTitle("TELEPORT NGƯỜI CHƠI")
        local g = grid()
        action(g, "Tới người gần nhất", function()
            local p = getNearestPlayer()
            if p then teleportTo(p) else log("Không tìm thấy") end
        end)
        action(g, "Tới Seeker gần nhất", function()
            local p = getNearestSeeker()
            if p then teleportTo(p) else log("Không tìm thấy Seeker") end
        end)
        action(g, "Tới Hider gần nhất", function()
            local p = getNearestHider()
            if p then teleportTo(p) else log("Không tìm thấy Hider") end
        end)

        groupTitle("TELE NHẬN XU / CREDIT")
        local gCoin = grid()
        action(gCoin, "💰 Tele nhặt xu ngay", function()
            task.spawn(function()
                local n = teleportAllCoins(20)
                log("Đã gom " .. n .. " xu")
            end)
        end, C.Gold)
        toggle(gCoin, "Tự động nhặt xu", "AutoCoin", function(v)
            if v then scanCoinsAsync(true); log("Bật tự động nhặt xu")
            else log("Tắt tự động nhặt xu") end
        end)
        toggle(gCoin, "Smart Coin (Tránh Seeker 25m)", "SmartCoin")
        action(gCoin, "Quét lại vị trí Xu", function()
            scanCoinsAsync(true)
            log("Đã quét lại xu")
        end)

        groupTitle("VỊ TRÍ & REJOIN")
        local g2 = grid()
        action(g2, "Lưu vị trí", savePosition)
        action(g2, "Quay lại vị trí", returnPosition)
        toggle(g2, "Auto Rejoin khi bị bắt", "AutoRejoin")
        action(g2, "Rejoin ngay lập tức", function()
            rejoinNow()
        end, C.Orange)

    elseif tab == "TIỆN ÍCH" then
        groupTitle("ÁNH SÁNG & HIỆU NĂNG")
        local g = grid()
        toggle(g, "Fullbright", "Fullbright", setFullbright)
        toggle(g, "FPS Booster (Low GFX)", "LowGFX", toggleLowGFX)
        action(g, "Khôi phục ánh sáng", function()
            if S.Fullbright then
                S.Fullbright = false
                setFullbright(false)
                if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
            end
        end)
        action(g, "Tắt FPS Booster", function()
            if S.LowGFX then
                toggleLowGFX(false)
                if toggleCallbacks.LowGFX then toggleCallbacks.LowGFX() end
            end
        end)

        groupTitle("BẢO VỆ CƠ BẢN")
        local g2 = grid()
        toggle(g2, "Anti-AFK", "AntiAFK")
        toggle(g2, "Anti-Void (Chống rơi)", "AntiVoid")
        toggle(g2, "Anti-Kick / Remote", "AntiRemoteBan", function(v)
            S.AntiKick = v; S.AntiRemoteBan = v; S.AntiDisconnect = v
        end)

        groupTitle("HUD & TIỆN ÍCH")
        local g3 = grid()
        toggle(g3, "Hiện FPS", "FPS")
        toggle(g3, "Hiện Ping", "Ping")
        toggle(g3, "Hiện Trạng thái ván", "GameStatus")

        local gSave = grid()
        action(gSave, "💾 Lưu Config", saveConfig, C.Green)
        action(gSave, "📂 Tải Config", loadConfig, C.Teal)

    elseif tab == "CÀI ĐẶT" then
        groupTitle("CẤU HÌNH LƯU")
        local gSave = grid()
        action(gSave, "💾 Lưu cấu hình", saveConfig, C.Green)
        action(gSave, "📂 Tải cấu hình", loadConfig, C.Teal)

        groupTitle("ĐIỀU KHIỂN")
        local g = grid()
        action(g, "TẮT TẤT CẢ", function()
            S.ESP = false; S.ESPCoin = false; S.Tracer = false
            S.WalkEnabled = false; S.JumpEnabled = false; S.InfiniteJump = false
            S.Noclip = false; S.Invisible = false; S.WallHide = false
            S.StealthInvisible = false; S.AutoBunnyHop = false; S.AutoTag = false
            S.AutoCoin = false; S.AutoEscape = false; S.SeekerAlert = false
            S.AntiAFK = false; S.AntiVoid = false
            S.BurstActive = false
            S.SkyLock = false
            S.AutoCatchAll = false
            stopFly()
            stopFreecam()
            stopSkyLock()
            if S.LowGFX then toggleLowGFX(false) end
            restoreCharacter()
            clearESP()
            clearTracers()
            for _, render in pairs(toggleCallbacks) do pcall(render) end
            log("Đã tắt tất cả")
        end, C.Red)

        action(g, "Khôi phục nhân vật", restoreCharacter, C.Green)
        action(g, "Khôi phục ánh sáng", function()
            if S.Fullbright then
                setFullbright(false)
                if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
            end
        end)
        action(g, "Xóa nhật ký", function()
            table.clear(S.Logs)
            log("Đã xóa nhật ký")
        end)

        groupTitle("NHẬT KÝ HOẠT ĐỘNG")
        local logLabel = Instance.new("TextLabel")
        logLabel.Name = "LogLabel"
        logLabel.Size = UDim2.new(1, 0, 0, 90)
        logLabel.BackgroundColor3 = C.White
        logLabel.TextColor3 = C.TextGray
        logLabel.TextSize = 8
        logLabel.Font = Enum.Font.Gotham
        logLabel.TextXAlignment = Enum.TextXAlignment.Left
        logLabel.TextYAlignment = Enum.TextYAlignment.Top
        logLabel.TextWrapped = true
        logLabel.Parent = Body
        corner(logLabel, 5)
        local pad = Instance.new("UIPadding")
        pad.PaddingLeft = UDim.new(0, 6)
        pad.PaddingTop = UDim.new(0, 5)
        pad.Parent = logLabel
    end
end

--==================================================
-- SIDEBAR BUTTONS
--==================================================
local tabs = {"ESP", "NHÂN VẬT", "BAY / CAM", "DỊCH CHUYỂN", "TIỆN ÍCH", "CÀI ĐẶT"}
for i, name in ipairs(tabs) do
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.new(1, 0, 0, 25)
    b.BackgroundColor3 = C.Sidebar
    b.Text = name
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.LayoutOrder = i
    b.ZIndex = 13
    b.Parent = Sidebar
    corner(b, 4)
    sideButtons[name] = b
    b.MouseButton1Click:Connect(function() renderTab(name) end)
end

--==================================================
-- QUICK BUTTONS
--==================================================
local function quickButton(text, callback)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(58, 20)
    b.BackgroundColor3 = C.White
    b.Text = text
    b.TextColor3 = C.TextDark
    b.TextSize = 8
    b.Font = Enum.Font.GothamBold
    b.ZIndex = 13
    b.Parent = Bottom
    corner(b, 10)
    stroke(b, C.Border, 1)
    b.MouseButton1Click:Connect(callback)
end

quickButton("⚡ TELE", function()
    local p = getNearestPlayer()
    if p then teleportTo(p) end
end)
quickButton("💰 XU", function()
    task.spawn(function()
        local n = teleportAllCoins(20)
        log("Đã gom " .. n .. " xu")
    end)
end)
quickButton("🎯 ALL", function()
    task.spawn(function()
        catchAllHiders()
    end)
end)
quickButton("🛡 FIX", restoreCharacter)
quickButton("☀ SÁNG", function()
    S.Fullbright = not S.Fullbright
    setFullbright(S.Fullbright)
    if toggleCallbacks.Fullbright then toggleCallbacks.Fullbright() end
end)
quickButton("ESP OFF", function()
    S.ESP = false; S.ESPCoin = false; S.Tracer = false
    clearESP(); clearTracers()
    if toggleCallbacks.ESP then toggleCallbacks.ESP() end
    if toggleCallbacks.ESPCoin then toggleCallbacks.ESPCoin() end
    if toggleCallbacks.Tracer then toggleCallbacks.Tracer() end
end)

--==================================================
-- PANIC BUTTON
--==================================================
local PanicBtn = Instance.new("TextButton")
PanicBtn.Size = UDim2.fromOffset(28, 28)
PanicBtn.Position = UDim2.new(1, -40, 0, 60)
PanicBtn.BackgroundColor3 = C.White
PanicBtn.BackgroundTransparency = 0.15
PanicBtn.Text = "•"
PanicBtn.TextColor3 = C.Red
PanicBtn.TextSize = 20
PanicBtn.Font = Enum.Font.GothamBold
PanicBtn.ZIndex = 120
PanicBtn.Parent = GUI
corner(PanicBtn, 20)
stroke(PanicBtn, C.Red, 1.2)

PanicBtn.MouseButton1Click:Connect(function()
    panicMode = not panicMode
    if panicMode then
        Window.Visible = false
        ToggleBar.Visible = false
        HUD.Visible = false
        AlertLabel.Visible = false
        flyPanel.Visible = false
        freecamPad.Visible = false
        clearTracers()
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
        for p in pairs(espCache) do removeESP(p) end
        clearCoinESP()
        PanicBtn.BackgroundColor3 = C.Red
        PanicBtn.TextColor3 = C.White
    else
        Window.Visible = uiOpen
        ToggleBar.Visible = true
        HUD.Visible = S.FPS or S.Ping or S.GameStatus
        if flyPanel and S.Fly then flyPanel.Visible = true end
        if freecamPad and S.Freecam then freecamPad.Visible = true end
        PanicBtn.BackgroundColor3 = C.White
        PanicBtn.TextColor3 = C.Red
    end
end)

--==================================================
-- HUD & GAME STATUS
--==================================================
local HUD = Instance.new("Frame")
HUD.Size = UDim2.fromOffset(130, 62)
HUD.Position = UDim2.new(0, 10, 1, -72)
HUD.BackgroundColor3 = C.White
HUD.ZIndex = 30
HUD.Parent = GUI
corner(HUD, 6)
stroke(HUD, C.Teal, 1)

local HUDText = Instance.new("TextLabel")
HUDText.Size = UDim2.fromScale(1, 1)
HUDText.BackgroundTransparency = 1
HUDText.TextColor3 = C.TextDark
HUDText.Font = Enum.Font.GothamBold
HUDText.TextSize = 9
HUDText.TextWrapped = true
HUDText.Parent = HUD

local function scanGameStatus()
    if not S.GameStatus then gameStatusText = ""; return end
    local texts = {}
    local count = 0
    for _, obj in ipairs(PG:GetDescendants()) do
        count += 1
        if count > 600 then break end
        if obj:IsA("TextLabel") and obj.Visible and obj.Text ~= "" then
            local t = obj.Text
            if t:match("^%d+:%d%d$") or t:match("^%d+/%d+$") then
                table.insert(texts, t)
                if #texts >= 2 then break end
            end
        end
    end
    if #texts > 0 then gameStatusText = table.concat(texts, " | ")
    else gameStatusText = "" end
end

--==================================================
-- FPS & PING
--==================================================
local fpsValue = 0
local frameCount = 0
local fpsTime = os.clock()
pcall(function()
    pingStat = Stats.Network.ServerStatsItem["Data Ping"]
end)

RunService.RenderStepped:Connect(function()
    frameCount += 1
    if os.clock() - fpsTime >= 1 then
        fpsValue = frameCount
        frameCount = 0
        fpsTime = os.clock()
    end
end)

local function getPing()
    if pingStat then
        local ok, result = pcall(function() return pingStat:GetValue() end)
        if ok then return math.floor(result) end
    end
    return 0
end

--==================================================
-- TELEPORT / SAVE / REJOIN / RESTORE
--==================================================
function teleportTo(p)
    local root = hrp()
    local target = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    if root and target then
        if S.SkyLock then stopSkyLock(); if toggleCallbacks.SkyLock then toggleCallbacks.SkyLock() end end
        root.CFrame = target.CFrame * CFrame.new(0,0,4)
        log("Đã dịch chuyển đến " .. p.Name)
    else
        log("Không tìm thấy mục tiêu")
    end
end

function savePosition()
    local root = hrp()
    if root then
        savedCFrame = root.CFrame
        lastSafeCFrame = root.CFrame
        log("Đã lưu vị trí")
    end
end

function returnPosition()
    local root = hrp()
    if root and savedCFrame then
        if S.SkyLock then stopSkyLock(); if toggleCallbacks.SkyLock then toggleCallbacks.SkyLock() end end
        root.CFrame = savedCFrame + Vector3.new(0,3,0)
        log("Đã quay về vị trí lưu")
    else
        log("Chưa có vị trí lưu")
    end
end

function rejoinNow()
    if os.clock() - lastRejoin < 8 then
        log("Vui lòng chờ chút trước khi rejoin")
        return
    end
    lastRejoin = os.clock()
    log("Đang vào server mới...")
    local ok = pcall(function()
        TeleportService:Teleport(game.PlaceId, LP)
    end)
    if not ok then
        pcall(function()
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
        end)
    end
end

restoreCharacter = function()
    stopFly()
    stopSkyLock()
    S.SkyLock = false
    skyPos = nil

    if hitboxPart then hitboxPart:Destroy(); hitboxPart = nil end

    S.Noclip = false
    S.Invisible = false
    S.StealthInvisible = false
    S.WallHide = false
    S.WalkEnabled = false
    S.JumpEnabled = false
    S.InfiniteJump = false
    S.BurstActive = false
    S.Fly = false

    local c = char()
    if c then
        for p, data in pairs(charParts) do
            if p and p.Parent then
                p.CanCollide = (data.col ~= nil) and data.col or true
                p.LocalTransparencyModifier = (data.trans ~= nil) and data.trans or 0
                p.Transparency = (data.rawTrans ~= nil) and data.rawTrans or 0
                p.Anchored = false
            end
        end
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
                d.Enabled = true
            end
        end
    end

    refreshCharCache()

    local h = hum()
    if h then
        h.WalkSpeed = 16
        h.JumpPower = 50
        h.PlatformStand = false
    end

    for _, render in pairs(toggleCallbacks) do
        pcall(render)
    end
    log("Đã khôi phục nhân vật")
end

--==================================================
-- EVENTS & LOOPS
--==================================================
pcall(function()
    LP.Idled:Connect(function()
        if not S.AntiAFK then return end
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new(0,0))
    end)
end)

UserInputService.JumpRequest:Connect(function()
    if not S.InfiniteJump or S.Fly or S.SkyLock then return end
    local h = hum()
    if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

LP.CharacterAdded:Connect(function()
    stopFly()
    stopFreecam()
    task.wait(0.6)
    refreshCharCache()
    applyCharMods()
    rejoinTriggered = false
    if S.Fullbright then
        Lighting.Ambient = Color3.new(1,1,1)
        Lighting.OutdoorAmbient = Color3.new(1,1,1)
        Lighting.Brightness = 2
    end
    if S.SkyLock then
        startSkyLock()
    end
    log("Nhân vật hồi sinh")
end)

local lastLogic = 0
local lastHud = 0
local lastCoinAuto = 0
local lastSafeCheck = 0
local lastEscapeCheck = 0
local lastStatusScan = 0
local lastAutoTag = 0
local lastAutoCatch = 0

RunService.Heartbeat:Connect(function()
    local now = os.clock()

    if S.BurstActive and now >= burstEnd then
        S.BurstActive = false
        local h = hum()
        if h and not S.SkyLock then h.WalkSpeed = S.WalkEnabled and S.WalkSpeed or 16 end
        if toggleCallbacks.BurstActive then toggleCallbacks.BurstActive() end
        log("Speed Burst kết thúc")
    end

    if now - lastLogic >= 0.2 then
        lastLogic = now
        applyCharMods()
        updateHitbox()
        updateESP()
        updateSeekerAlert()

        local root = hrp()
        local h = hum()

        if S.AutoBunnyHop and h and root and not S.Fly and not S.Freecam and not S.SkyLock then
            if h.FloorMaterial ~= Enum.Material.Air and h.MoveDirection.Magnitude > 0.1 then
                h:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end

        if now - lastSafeCheck >= 0.8 then
            lastSafeCheck = now
            if root and h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 and not S.Fly and not S.SkyLock then
                lastSafeCFrame = root.CFrame
            end
        end

        if root and S.AntiVoid and not S.Fly and not S.SkyLock then
            if root.Position.Y < -60 then
                local target = lastSafeCFrame or savedCFrame
                if target then
                    root.CFrame = target + Vector3.new(0, 3, 0)
                    root.AssemblyLinearVelocity = Vector3.zero
                    log("Anti-Void: Đã cứu")
                end
            end
        end

        if S.AutoEscape and now - lastEscapeCheck >= 0.25 and root and not isLocalSeeker() and not S.SkyLock then
            lastEscapeCheck = now
            local seeker, dist = getNearestSeeker(8)
            if seeker and seeker.Character and seeker.Character:FindFirstChild("HumanoidRootPart") then
                local dir = (root.Position - seeker.Character.HumanoidRootPart.Position)
                if dir.Magnitude < 0.1 then dir = Vector3.new(1,0,0) end
                local escapePos = root.Position + dir.Unit * 25 + Vector3.new(0, 4, 0)
                root.CFrame = CFrame.new(escapePos)
                root.AssemblyLinearVelocity = Vector3.zero
                log("Auto Escape khỏi Seeker!")
            end
        end

        if S.AutoTag and isLocalSeeker() and now - lastAutoTag >= 0.35 and not S.SkyLock then
            lastAutoTag = now
            local hider, dist = getNearestHider(50)
            if hider and hider.Character and hider.Character:FindFirstChild("HumanoidRootPart") then
                root.CFrame = hider.Character.HumanoidRootPart.CFrame + Vector3.new(0, 3, 0)
                tagTarget(hider)
            end
        end

        -- Auto Catch All (khi làm Seeker)
        if S.AutoCatchAll and isLocalSeeker() and now - lastAutoCatch >= 1.5 and not S.SkyLock then
            lastAutoCatch = now
            local hider, dist = getNearestHider(500)
            if hider then
                task.spawn(function()
                    catchAllHiders()
                end)
            end
        end

        if S.AutoRejoin and not rejoinTriggered and h and h.Health <= 0 then
            rejoinTriggered = true
            task.delay(1.5, function()
                if S.AutoRejoin then rejoinNow() end
            end)
        end
    end

    if now - lastHud >= 1 then
        lastHud = now
        if now - lastStatusScan >= 1 then
            lastStatusScan = now
            scanGameStatus()
        end
        local lines = {}
        if S.FPS then table.insert(lines, "FPS: " .. fpsValue) end
        if S.Ping then table.insert(lines, "PING: " .. getPing() .. "ms") end
        if S.BlockedCount > 0 then table.insert(lines, "Chặn: " .. S.BlockedCount) end
        if S.GameStatus and gameStatusText ~= "" then table.insert(lines, "Ván: " .. gameStatusText) end
        if S.SkyLock then table.insert(lines, "SKY: " .. S.SkyHeight) end
        HUDText.Text = table.concat(lines, "\n")
        HUD.Visible = (not panicMode) and (#lines > 0)

        local logLabel = Body:FindFirstChild("LogLabel")
        if logLabel then
            logLabel.Text = table.concat(S.Logs, "\n")
        end
    end

    if S.AutoCoin and now - lastCoinAuto >= 0.8 and not panicMode and not S.SkyLock then
        lastCoinAuto = now
        task.spawn(function()
            if S.SmartCoin then
                local _, dist = getNearestSeeker(30)
                if dist and dist < 25 then return end
            end
            if #coinsCache == 0 and not coinsScanning then
                scanCoinsAsync(false)
                return
            end
            local count = 0
            for _, coin in ipairs(coinsCache) do
                if coin and coin.Parent and coin.Transparency < 1 and isCoinPart(coin) then
                    collectCoin(coin)
                    count += 1
                    task.wait(0.07)
                    if count >= 2 then break end
                end
            end
        end)
    end
end)

--==================================================
-- CLEANUP & INIT
--==================================================
GUI.Destroying:Connect(function()
    stopFly()
    stopFreecam()
    stopSkyLock()
    clearESP()
    clearTracers()
    if S.Fullbright then setFullbright(false) end
    if S.LowGFX then toggleLowGFX(false) end
    restoreCharacter()
end)

setupAntiBan()
scanKillRemotes()
refreshCharCache()
renderTab("ESP")

Window.Visible = true
uiOpen = true
ToggleBar.Text = "☰ HIDE & SEEK"
log("v12.2 FULL sẵn sàng")

print("[HSE] v12.2 FULL loaded - Đã thêm Seeker Catch All & Hider Sky Lock.")
