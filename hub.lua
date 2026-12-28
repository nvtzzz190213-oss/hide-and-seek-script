--[[
    MEGA KAMEREON HUB v3.6
    Fix: Freeze bug + Toast animation + PlayerRemoving + Rate limit Link4M + no-file-IO fallback
    Tương thích: Delta Executor (Mobile + PC) | Tiếng Việt
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")

local GUI_NAME = "MegaKamereonGui"
local ALERT_NAME = "MK_Alert"
local CONFIG_FILE = "mega_kamereon_v36_config.json"
local KEY_FILE = "mega_kamereon_v36_key.json"
local KEY_DB_FILE = "mega_kamereon_v36_keys_db.json"

_G.MK_DEBUG = _G.MK_DEBUG or false
local function log(...) if _G.MK_DEBUG then print("[MK] ", ...) end end

local HAS_FILE_IO = (type(writefile) == "function" and type(readfile) == "function")

--==================================================
-- CẤU HÌNH KEY / LINK4M
--==================================================
local LINK4M_TOKEN = "6b300e2dbc04c542f6015c9c" -- ĐỔI TOKEN MỚI NẾU ĐÃ RESET
local KEY_DISPLAY_BASE = "https://nvtzzz190213-oss.github.io/hide-and-seek-script/getkey.html"
local KEY_TTL_SECONDS = 900 -- 15 phút

-- ⚠️ KEY ĐẶC BIỆT: ĐỔI 2 GIÁ TRỊ NÀY TRƯỚC KHI PHÁT HÀNH (KHÔNG public trong forum)
-- ADMIN: không hết hạn; TRIAL: hết hạn sau 24 giờ kể từ lần kích hoạt đầu tiên.
-- ⚠️ CẢNH BÁO: Đây là client-side, bất kỳ ai đọc script đều biết key.
--    Muốn key thực sự có giá trị → phải xác thực phía server.
local ADMIN_KEY = "MK-ADMIN-7X9P-K4WQ"
local TRIAL_KEY = "MK-TRIAL-24H-8N2D"
local TRIAL_TTL_SECONDS = 24 * 60 * 60

local FALLBACK_KEYS = {}

-- Gỡ bản cũ
pcall(function()
    if type(_G.MK_Unload) == "function" then _G.MK_Unload() end
end)
pcall(function()
    local a = PG:FindFirstChild(GUI_NAME); if a then a:Destroy() end
    local b = PG:FindFirstChild(ALERT_NAME); if b then b:Destroy() end
end)

--==================================================
-- DEVICE ID (HWID LOCK)
--==================================================
local function getDeviceId()
    local ok, cid = pcall(function()
        return game:GetService("RbxAnalyticsService"):GetClientId()
    end)
    if ok and type(cid) == "string" and #cid >= 6 then
        return cid
    end
    if type(gethwid) == "function" then
        local ok2, hw = pcall(gethwid)
        if ok2 and type(hw) == "string" and #hw >= 4 then
            return hw
        end
    end
    return "UID-" .. tostring(LP.UserId)
end

local DEVICE_ID = getDeviceId()

--==================================================
-- THEME ĐỘNG
--==================================================
local THEMES = {
    Cyan   = Color3.fromRGB(0, 229, 255),
    Purple = Color3.fromRGB(168, 85, 247),
    Green  = Color3.fromRGB(34, 197, 94),
    Gold   = Color3.fromRGB(250, 204, 21),
    Red    = Color3.fromRGB(239, 68, 68)
}

local C = {
    Bg        = Color3.fromRGB(12, 14, 22),
    Panel     = Color3.fromRGB(17, 20, 32),
    Card      = Color3.fromRGB(25, 29, 45),
    CardHover = Color3.fromRGB(33, 39, 60),
    Sidebar   = Color3.fromRGB(15, 18, 28),
    Border    = Color3.fromRGB(42, 50, 74),
    Accent    = THEMES.Cyan,
    Accent2   = THEMES.Purple,
    Green     = Color3.fromRGB(34, 197, 94),
    Red       = Color3.fromRGB(239, 68, 68),
    Orange    = Color3.fromRGB(255, 140, 0),
    Gold      = Color3.fromRGB(250, 204, 21),
    Text      = Color3.fromRGB(241, 245, 249),
    SubText   = Color3.fromRGB(148, 163, 184),
    Gray      = Color3.fromRGB(190, 195, 205)
}

local UI_CFG = {
    ScaleMode = "Vừa",
    ThemeName = "Cyan",
    GlassMode = "Kính",
    FontMode  = "Gotham",
    ShowBanner = true,
    ShowAvatar = true,
    ToggleKey  = "RightShift"
}

local FONTS = {
    Gotham  = { Title = Enum.Font.GothamBlack, Body = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold },
    Fredoka = { Title = Enum.Font.FredokaOne,  Body = Enum.Font.Gotham,       Bold = Enum.Font.FredokaOne },
    Code    = { Title = Enum.Font.Code,        Body = Enum.Font.Code,         Bold = Enum.Font.Code }
}

local function getFonts() return FONTS[UI_CFG.FontMode] or FONTS.Gotham end
local function getGlassTransparency()
    if UI_CFG.GlassMode == "Đậm" then return 0.02
    elseif UI_CFG.GlassMode == "Mờ" then return 0.28
    else return 0.10 end
end

local S = {
    ESP_Seeker = true, ESP_Hider = true, ESPDistance = true, ESPMaxDist = 500,
    Tracer = true, DangerAlert = true, AlertDist = 40,
    TrueInvisible = false, Freeze = false, AutoEscape = false,
    AimLock = false, AutoShoot = false, AimFOV = 150, AimMaxDist = 350,
    HitboxExpander = false, HitboxSize = 16,
    WalkEnabled = false, WalkSpeed = 32,
    JumpEnabled = false, JumpPower = 85,
    InfiniteJump = false, Noclip = false,
    Fly = false, FlySpeed = 55,
    BurstActive = false,
    AntiAFK = true, AntiVoid = true, AntiKick = true,
    BlockedCount = 0,
    Logs = {}
}

local connections = {}
local function track(conn) table.insert(connections, conn); return conn end

local espCache, tracerLines, charParts, origPartData, stealthHidden, origHeadSizes = {}, {}, {}, {}, {}, {}
local lastSafeCFrame, burstEnd, lastSafeCheck = nil, 0, 0
local originalHumanoidData = nil
local panicMode, unloaded, antiBanHooked = false, false, false
local flyBV, flyBG, debugRefreshId = nil, nil, 0
local keyDB = {}
local unlocked, uiOpen = false, false

local GUI, AlertUI, AlertLabel, alertEdges, Window, Body, FAB, ToastContainer
local KeyWindow, RoleBadge, ActiveIndicator, Banner, Avatar
local toggleCallbacks = {}
local keyRNG = Random.new(os.time() + math.floor(os.clock() * 1000))

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

--==================================================
-- TOAST & HTTP
--==================================================
local function toast(title, msg, color)
    if not ToastContainer or unloaded then return end
    color = color or C.Accent
    local f = getFonts()

    -- Outer wrapper: được UIListLayout quản lý vị trí + clip animation
    local outer = Instance.new("Frame")
    outer.Size = UDim2.new(1, 0, 0, 42)
    outer.BackgroundTransparency = 1
    outer.ClipsDescendants = true
    outer.ZIndex = 200
    outer.Parent = ToastContainer

    -- Inner frame: animate vị trí bên trong outer
    local frame = Instance.new("Frame", outer)
    frame.Size = UDim2.new(1, -16, 1, 0)
    frame.Position = UDim2.new(0, 8, 0, 0)
    frame.BackgroundColor3 = C.Panel
    frame.BackgroundTransparency = 0.06
    frame.ZIndex = 200
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", frame)
    st.Color = color; st.Thickness = 1.2; st.Transparency = 0.25

    local bar = Instance.new("Frame", frame)
    bar.Size = UDim2.new(0, 3, 1, -14)
    bar.Position = UDim2.new(0, 7, 0, 7)
    bar.BackgroundColor3 = color; bar.BorderSizePixel = 0
    Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)

    local t1 = Instance.new("TextLabel", frame)
    t1.BackgroundTransparency = 1
    t1.Position = UDim2.new(0, 17, 0, 4)
    t1.Size = UDim2.new(1, -22, 0, 16)
    t1.Text = title; t1.TextColor3 = C.Text
    t1.Font = f.Bold; t1.TextSize = 11
    t1.TextXAlignment = Enum.TextXAlignment.Left

    local t2 = Instance.new("TextLabel", frame)
    t2.BackgroundTransparency = 1
    t2.Position = UDim2.new(0, 17, 0, 20)
    t2.Size = UDim2.new(1, -22, 0, 16)
    t2.Text = msg; t2.TextColor3 = C.SubText
    t2.Font = f.Body; t2.TextSize = 9
    t2.TextXAlignment = Enum.TextXAlignment.Left

    -- Slide in: từ trên xuống (y = -42 → 0) bên trong outer
    frame.Position = UDim2.new(0, 8, 0, -42)
    TweenService:Create(frame, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 8, 0, 0)
    }):Play()

    task.delay(2.6, function()
        if not frame.Parent then return end
        TweenService:Create(frame, TweenInfo.new(0.22), {
            Position = UDim2.new(0, 8, 0, 42),
            BackgroundTransparency = 1
        }):Play()
        task.wait(0.22)
        outer:Destroy()
    end)
end

local function urlEncode(s)
    return (tostring(s):gsub("([^%w%-_%.~])", function(c)
        return string.format("%%%02X", string.byte(c))
    end))
end

local function httpGetRaw(url)
    if type(request) == "function" then
        local ok, resp = pcall(function()
            return request({ Url = url, Method = "GET", Headers = { ["User-Agent"] = "Mozilla/5.0" } })
        end)
        if ok and resp and type(resp.Body) == "string" then return resp.Body end
    end
    if type(http_request) == "function" then
        local ok, resp = pcall(function() return http_request({ Url = url, Method = "GET" }) end)
        if ok and resp and type(resp.Body) == "string" then return resp.Body end
    end
    if type(syn) == "table" and type(syn.request) == "function" then
        local ok, resp = pcall(function() return syn.request({ Url = url, Method = "GET" }) end)
        if ok and resp and type(resp.Body) == "string" then return resp.Body end
    end
    if type(game.HttpGet) == "function" then
        local ok, body = pcall(function() return game:HttpGet(url, true) end)
        if ok and type(body) == "string" then return body end
    end
    return nil
end

local function copyToClipboard(text)
    if type(setclipboard) == "function" then return pcall(setclipboard, text) end
    if type(toclipboard) == "function" then return pcall(toclipboard, text) end
    if type(set_clipboard) == "function" then return pcall(set_clipboard, text) end
    return false
end

--==================================================
-- KEY SYSTEM 1 LẦN 1 THIẾT BỊ
--==================================================
local function normalizeKey(k)
    if type(k) ~= "string" then return "" end
    return (k:gsub("%s+", ""):upper())
end

local function genRandomKey()
    local chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    local function part4()
        local s = ""
        for i = 1, 4 do
            local idx = keyRNG:NextInteger(1, #chars)
            s = s .. chars:sub(idx, idx)
        end
        return s
    end
    return "FREETKL-" .. part4() .. "-" .. part4()
end

local function loadKeyDB()
    if not HAS_FILE_IO then return {} end
    local okE, exists = pcall(isfile, KEY_DB_FILE)
    if not okE or not exists then return {} end
    local okR, raw = pcall(readfile, KEY_DB_FILE)
    if not okR or type(raw) ~= "string" then return {} end
    local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
    return (okD and type(data) == "table") and data or {}
end

local function writeJsonFile(path, value)
    if not HAS_FILE_IO then return false, "Executor không hỗ trợ ghi file" end
    local okEncode, encoded = pcall(function() return HttpService:JSONEncode(value) end)
    if not okEncode then return false, "Không mã hoá được dữ liệu" end
    local okWrite, writeErr = pcall(writefile, path, encoded)
    if not okWrite then return false, tostring(writeErr) end
    -- Đọc kiểm tra lại để tránh báo lưu thành công giả.
    local okRead, check = pcall(readfile, path)
    if not okRead or check ~= encoded then return false, "Không xác minh được file sau khi ghi" end
    return true
end

local function saveKeyDB(db)
    if not HAS_FILE_IO then return true end -- in-memory mode: coi như OK
    return writeJsonFile(KEY_DB_FILE, db)
end

local function saveKey(k, tier)
    local info = keyDB and keyDB[normalizeKey(k)] or {}
    if not HAS_FILE_IO then return true end -- in-memory: bỏ qua persist
    return writeJsonFile(KEY_FILE, {
        key = normalizeKey(k),
        device = DEVICE_ID,
        tier = tier or info.tier or "USER",
        expires = info.expires,
        used = true,
        savedAt = os.time()
    })
end

local function clearSavedKey()
    if not HAS_FILE_IO then return end
    writeJsonFile(KEY_FILE, {})
end

local function loadSavedKey()
    if not HAS_FILE_IO then return nil end
    local okE, exists = pcall(isfile, KEY_FILE)
    if not okE or not exists then return nil end
    local okR, raw = pcall(readfile, KEY_FILE)
    if not okR or type(raw) ~= "string" then return nil end
    local okD, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okD or type(data) ~= "table" or type(data.key) ~= "string" or data.key == "" then return nil end
    local nk = normalizeKey(data.key)
    if data.device == DEVICE_ID and data.used == true then
        if data.expires and tonumber(data.expires) and tonumber(data.expires) < os.time() then
            clearSavedKey()
            return nil
        end
        if not keyDB[nk] then
            keyDB[nk] = {
                tier = data.tier or "USER",
                expires = tonumber(data.expires),
                device = DEVICE_ID,
                used = true,
                usedAt = tonumber(data.savedAt) or os.time()
            }
            saveKeyDB(keyDB)
        end
    end
    return nk
end

local function createLink4M(longUrl)
    local target = urlEncode(longUrl)
    local apiUrl = ("https://link4m.co/api-shorten/v2?api=%s&url=%s"):format(LINK4M_TOKEN, target)
    local raw = httpGetRaw(apiUrl)
    if not raw then return nil, "Không kết nối được Link4M" end
    local ok, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not ok or type(data) ~= "table" then return nil, "Phản hồi lỗi" end
    if data.status ~= "success" then return nil, data.message or "Link4M từ chối" end
    return data.shortenedUrl, nil
end

-- mode: "redeem" (dùng lần đầu) hoặc "session" (tự đăng nhập lại cùng máy)
local function checkKey(rawKey, mode)
    local nk = normalizeKey(rawKey)
    if nk == "" then return false, nil, "empty" end

    -- ADMIN KEY: quyền ADMIN, không hết hạn, không khóa thiết bị.
    if nk == normalizeKey(ADMIN_KEY) then
        return true, "ADMIN", nil
    end

    -- TRIAL KEY: 24 giờ kể từ lần kích hoạt đầu tiên, khóa 1 thiết bị.
    if nk == normalizeKey(TRIAL_KEY) then
        local info = keyDB[nk]
        if not info then
            if mode ~= "redeem" then return false, nil, "invalid" end
            info = {
                tier = "TRIAL",
                expires = os.time() + TRIAL_TTL_SECONDS,
                device = DEVICE_ID,
                used = true,
                usedAt = os.time()
            }
            keyDB[nk] = info
            local saved = saveKeyDB(keyDB)
            if not saved then
                keyDB[nk] = nil
                return false, nil, "storage"
            end
            return true, "TRIAL", nil
        end

        if tonumber(info.expires) and tonumber(info.expires) <= os.time() then
            keyDB[nk] = nil
            saveKeyDB(keyDB)
            return false, nil, "expired"
        end
        if info.device and info.device ~= DEVICE_ID then
            return false, nil, "device"
        end
        if mode == "session" and info.used then
            return true, "TRIAL", nil
        end
        if mode == "redeem" and info.used then
            return false, nil, "used"
        end
        return false, nil, "invalid"
    end

    if keyDB[nk] then
        local info = keyDB[nk]
        if info.expires and info.expires < os.time() then
            keyDB[nk] = nil; saveKeyDB(keyDB)
            return false, nil, "expired"
        end
        if info.device and info.device ~= DEVICE_ID then
            return false, nil, "device"
        end
        if mode == "redeem" then
            if info.used then return false, nil, "used" end
            info.used = true
            info.usedAt = os.time()
            info.device = DEVICE_ID
            keyDB[nk] = info
            local saved = saveKeyDB(keyDB)
            if not saved then
                info.used = false
                info.usedAt = nil
                keyDB[nk] = info
                return false, nil, "storage"
            end
            return true, info.tier or "USER", nil
        else
            if info.used then
                return true, info.tier or "USER", nil
            end
            return false, nil, "invalid"
        end
    end

    if mode == "redeem" and FALLBACK_KEYS[nk] then
        return true, FALLBACK_KEYS[nk], nil
    end

    return false, nil, "invalid"
end

--==================================================
-- ROLE DETECTION
--==================================================
local GUN_KW = {"gun","súng","sung","paint","blaster","rpg","shoot","weapon","vũ khí","vu khi","shotgun","rifle","pistol"}

local function matchKW(text, kws)
    if type(text) ~= "string" then return false end
    local low = text:lower()
    for _, kw in ipairs(kws) do
        if low == kw or low:find(kw, 1, true) then return true end
    end
    return false
end

local function findPlayerGun(p)
    if not p then return nil end
    local c = p.Character
    for _, cont in ipairs({c, p:FindFirstChildOfClass("Backpack")}) do
        if cont then
            for _, obj in ipairs(cont:GetChildren()) do
                if obj:IsA("Tool") then
                    local tn = obj.Name .. " " .. tostring(obj.ToolTip)
                    if matchKW(tn, GUN_KW) then return obj end
                end
            end
        end
    end
    return nil
end

local roleCache, lastRoleUpdate = {}, 0
local function refreshRoles(force)
    local now = os.clock()
    if not force and now - lastRoleUpdate < 0.6 then return end
    lastRoleUpdate = now
    for _, pl in ipairs(Players:GetPlayers()) do
        roleCache[pl] = findPlayerGun(pl) and "Seeker" or "Hider"
    end
end
local function getRole(p)
    if not p then return "Hider" end
    refreshRoles(false)
    return roleCache[p] or "Hider"
end
local function localRole() return getRole(LP) end

--==================================================
-- ESP / TRACER / ALERT
--==================================================
local function removeESP(key)
    local e = espCache[key]
    if e then
        if e.Highlight then pcall(function() e.Highlight:Destroy() end) end
        if e.Billboard then pcall(function() e.Billboard:Destroy() end) end
        espCache[key] = nil
    end
end
local function clearESP()
    for k in pairs(espCache) do removeESP(k) end
end
local function addESP(charModel, baseTag, color)
    if not charModel or not charModel.Parent or espCache[charModel] then return end
    local hl = Instance.new("Highlight")
    hl.Adornee = charModel; hl.FillColor = color
    hl.OutlineColor = Color3.new(1,1,1); hl.FillTransparency = 0.55
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; hl.Parent = charModel

    local bb = Instance.new("BillboardGui")
    bb.Adornee = charModel:FindFirstChild("HumanoidRootPart") or charModel
    bb.Size = UDim2.fromOffset(160, 22)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.AlwaysOnTop = true; bb.MaxDistance = S.ESPMaxDist; bb.Parent = charModel

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.fromScale(1,1); lbl.BackgroundTransparency = 1
    lbl.Font = getFonts().Bold; lbl.TextSize = 10
    lbl.TextStrokeTransparency = 0.2; lbl.TextStrokeColor3 = Color3.new(0,0,0)
    lbl.TextColor3 = color; lbl.Text = baseTag; lbl.Parent = bb

    espCache[charModel] = {Highlight = hl, Billboard = bb, Label = lbl, BaseTag = baseTag, Color = color}
end

local function updateESP()
    for model in pairs(espCache) do
        if not model or not model.Parent then removeESP(model) end
    end
    if not S.ESP_Seeker and not S.ESP_Hider then
        if next(espCache) then clearESP() end
        return
    end
    local myRoot = hrp(); if not myRoot then return end
    local myPos = myRoot.Position
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
            local role = getRole(pl)
            local show, color, tag = false, C.Green, "[HIDER]"
            if role == "Seeker" and S.ESP_Seeker then show = true; color = C.Orange; tag = "[SEEKER]"
            elseif role == "Hider" and S.ESP_Hider then show = true; color = C.Green; tag = "[HIDER]" end
            local cModel = pl.Character
            if show then
                local baseTag = tag .. " " .. pl.DisplayName
                local e = espCache[cModel]
                if not e then addESP(cModel, baseTag, color); e = espCache[cModel] end
                if e then
                    e.BaseTag = baseTag; e.Highlight.FillColor = color; e.Label.TextColor3 = color
                    local dist = (pl.Character.HumanoidRootPart.Position - myPos).Magnitude
                    e.Label.Text = S.ESPDistance and (baseTag .. " [" .. math.floor(dist) .. "m]") or baseTag
                end
            else removeESP(cModel) end
        end
    end
end

local hasDrawing = (Drawing ~= nil and type(Drawing.new) == "function")
local function clearTracers()
    for k, obj in pairs(tracerLines) do
        if obj.line then pcall(function() obj.line:Remove() end) end
        tracerLines[k] = nil
    end
end
local function updateTracers()
    if not hasDrawing then return end
    if not S.Tracer or panicMode or unloaded then
        if next(tracerLines) then clearTracers() end
        return
    end
    local cam = Workspace.CurrentCamera
    local myRoot = hrp()
    if not cam or not myRoot then clearTracers(); return end
    local vp = cam.ViewportSize
    local active = {}
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
            local role = getRole(pl)
            local show = (role == "Seeker" and S.ESP_Seeker) or (role == "Hider" and S.ESP_Hider)
            if show then
                local root = pl.Character.HumanoidRootPart
                if (root.Position - myRoot.Position).Magnitude <= S.ESPMaxDist then
                    active[pl] = true
                    local entry = tracerLines[pl]
                    if not entry then
                        local ok, line = pcall(Drawing.new, "Line")
                        if ok and line then
                            line.Thickness = 1.6; line.Transparency = 0.85
                            entry = {line = line}; tracerLines[pl] = entry
                        end
                    end
                    if entry and entry.line then
                        entry.line.Color = (role == "Seeker") and Color3.fromRGB(255,140,0) or Color3.fromRGB(0,255,140)
                        local sp, onScreen = cam:WorldToViewportPoint(root.Position)
                        if onScreen and sp.Z > 0 then
                            entry.line.Visible = true
                            entry.line.From = Vector2.new(vp.X * 0.5, vp.Y)
                            entry.line.To = Vector2.new(sp.X, sp.Y)
                        else entry.line.Visible = false end
                    end
                end
            end
        end
    end
    for k, entry in pairs(tracerLines) do
        if not active[k] then
            if entry.line then pcall(function() entry.line:Remove() end) end
            tracerLines[k] = nil
        end
    end
end

AlertUI = Instance.new("ScreenGui")
AlertUI.Name = ALERT_NAME
AlertUI.ResetOnSpawn = false
AlertUI.IgnoreGuiInset = true
AlertUI.DisplayOrder = 9998
AlertUI.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
AlertUI.Parent = PG

alertEdges = {}
for _, side in ipairs({"Top","Bottom","Left","Right"}) do
    local f = Instance.new("Frame")
    f.BackgroundColor3 = C.Red; f.BorderSizePixel = 0; f.BackgroundTransparency = 1; f.ZIndex = 5
    if side == "Top" then f.Size = UDim2.new(1,0,0,12); f.Position = UDim2.new(0,0,0,0)
    elseif side == "Bottom" then f.Size = UDim2.new(1,0,0,12); f.Position = UDim2.new(0,0,1,-12)
    elseif side == "Left" then f.Size = UDim2.new(0,12,1,0); f.Position = UDim2.new(0,0,0,0)
    else f.Size = UDim2.new(0,12,1,0); f.Position = UDim2.new(1,-12,0,0) end
    f.Parent = AlertUI; alertEdges[side] = f
end

AlertLabel = Instance.new("TextLabel")
AlertLabel.Size = UDim2.fromOffset(250, 28)
AlertLabel.Position = UDim2.new(0.5, -125, 0, 80)
AlertLabel.BackgroundColor3 = C.Red; AlertLabel.BackgroundTransparency = 0.15
AlertLabel.TextColor3 = C.Text; AlertLabel.Font = Enum.Font.GothamBold
AlertLabel.TextSize = 12; AlertLabel.Visible = false; AlertLabel.ZIndex = 10
AlertLabel.Parent = AlertUI
Instance.new("UICorner", AlertLabel).CornerRadius = UDim.new(0, 8)

local function updateDangerAlert()
    if not S.DangerAlert or panicMode or unloaded or localRole() == "Seeker" then
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
        return
    end
    local myRoot = hrp(); if not myRoot then return end
    local nearDist = math.huge
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and getRole(pl) == "Seeker" and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
            local d = (pl.Character.HumanoidRootPart.Position - myRoot.Position).Magnitude
            if d < nearDist then nearDist = d end
        end
    end
    if nearDist <= S.AlertDist then
        local pulse = 0.55 + 0.35 * math.abs(math.sin(os.clock() * 7))
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = math.clamp(pulse, 0.25, 0.85) end
        AlertLabel.Visible = true
        AlertLabel.Text = string.format("[!] SEEKER GẦN: %dm", math.floor(nearDist))
    else
        AlertLabel.Visible = false
        for _, f in pairs(alertEdges) do f.BackgroundTransparency = 1 end
    end
end

--==================================================
-- CHAR MODS / AIM / FLY
--==================================================
local function refreshCharCache()
    local c = char(); if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid")
    if h and not originalHumanoidData then
        originalHumanoidData = {WalkSpeed = h.WalkSpeed, JumpPower = h.JumpPower, UseJumpPower = h.UseJumpPower, PlatformStand = h.PlatformStand}
    end
    for _, p in ipairs(c:GetDescendants()) do
        if p:IsA("BasePart") and not origPartData[p] then
            charParts[p] = true
            origPartData[p] = {col = p.CanCollide, anchored = p.Anchored, trans = p.Transparency, localTrans = p.LocalTransparencyModifier, shadow = p.CastShadow}
        end
    end
end

local function restoreCharAppearance()
    local c = char(); if not c then return end
    for part, data in pairs(origPartData) do
        if part and part.Parent then
            pcall(function()
                part.Transparency = data.trans
                part.LocalTransparencyModifier = data.localTrans
                part.CastShadow = data.shadow
                part.CanCollide = data.col
            end)
        end
    end
    for _, d in ipairs(c:GetDescendants()) do
        if d:IsA("Decal") or d:IsA("Texture") then pcall(function() d.Transparency = 0 end)
        elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then pcall(function() d.Enabled = true end) end
    end
    for _, hl in ipairs(c:GetChildren()) do
        if hl:IsA("Highlight") then pcall(function() hl.Enabled = true end) end
    end
end

local function forceCharMods()
    local c = char(); if not c then return end
    if next(origPartData) == nil then refreshCharCache() end

    if S.TrueInvisible then
        for part in pairs(charParts) do
            if part and part.Parent then
                if part.Transparency ~= 1 then part.Transparency = 1 end
                if part.LocalTransparencyModifier ~= 1 then part.LocalTransparencyModifier = 1 end
                if part.CastShadow then part.CastShadow = false end
            end
        end
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("Decal") or d:IsA("Texture") then
                if d.Transparency ~= 1 then d.Transparency = 1 end
            elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") then
                if d.Enabled then d.Enabled = false; stealthHidden[d] = true end
            elseif d:IsA("Highlight") then
                if d.Enabled then d.Enabled = false; stealthHidden[d] = true end
            elseif d:IsA("ForceField") then
                if d.Visible then d.Visible = false; stealthHidden[d] = true end
            end
        end
    elseif next(stealthHidden) then
        for obj in pairs(stealthHidden) do
            if obj and obj.Parent then
                pcall(function()
                    if obj:IsA("ForceField") then obj.Visible = true else obj.Enabled = true end
                end)
            end
        end
        table.clear(stealthHidden); restoreCharAppearance()
    end

    if S.Noclip then
        for part in pairs(charParts) do
            if part and part.Parent and part.CanCollide then part.CanCollide = false end
        end
    else
        for part, data in pairs(origPartData) do
            if part and part.Parent and data.col ~= nil and part.CanCollide ~= data.col then
                part.CanCollide = data.col
            end
        end
    end

    -- FIX P0-1: Bug cũ dùng biến `data` ngoài scope → không mở khoá được nhân vật.
    if S.Freeze then
        for part in pairs(charParts) do
            if part and part.Parent and not part.Anchored then part.Anchored = true end
        end
    else
        for part in pairs(charParts) do
            local d = origPartData[part]
            if part and part.Parent and d and d.anchored ~= nil and part.Anchored ~= d.anchored then
                part.Anchored = d.anchored
            end
        end
    end

    local h = hum()
    if h then
        if S.WalkEnabled and not S.BurstActive and h.WalkSpeed ~= S.WalkSpeed then h.WalkSpeed = S.WalkSpeed end
        if S.JumpEnabled then
            h.UseJumpPower = true
            if h.JumpPower ~= S.JumpPower then h.JumpPower = S.JumpPower end
        end
    end
end

local function clickGameButton(keywords)
    local count = 0
    pcall(function()
        for _, obj in ipairs(PG:GetDescendants()) do
            if GUI and obj:IsDescendantOf(GUI) then continue end
            if (obj:IsA("TextButton") or obj:IsA("ImageButton")) and obj.Visible then
                local txt = ""
                if obj:IsA("TextButton") then txt = obj.Text:lower() end
                for _, d in ipairs(obj:GetDescendants()) do
                    if d:IsA("TextLabel") and d.Text ~= "" then txt = txt .. " " .. d.Text:lower() end
                end
                for _, kw in ipairs(keywords) do
                    if txt:find(kw, 1, true) or obj.Name:lower():find(kw, 1, true) then
                        pcall(function()
                            if type(firesignal) == "function" then
                                firesignal(obj.MouseButton1Click); firesignal(obj.Activated)
                            else obj:Activate() end
                        end)
                        count += 1; break
                    end
                end
            end
        end
    end)
    return count
end

local function equipGun()
    local gun = findPlayerGun(LP)
    if not gun then return nil end
    local c, h = char(), hum()
    if c and h and gun.Parent ~= c then pcall(function() h:EquipTool(gun) end) end
    return gun
end

local function getNearestHiderInFOV()
    local myRoot, cam = hrp(), Workspace.CurrentCamera
    if not myRoot or not cam then return nil, nil end
    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local best, bestScore, bestRoot = nil, math.huge, nil
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and getRole(pl) == "Hider" and pl.Character then
            local root = pl.Character:FindFirstChild("HumanoidRootPart")
            local h = pl.Character:FindFirstChildOfClass("Humanoid")
            if root and h and h.Health > 0 then
                if (root.Position - myRoot.Position).Magnitude <= S.AimMaxDist then
                    local sp, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen and sp.Z > 0 then
                        local sd = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if sd <= S.AimFOV and sd < bestScore then
                            bestScore = sd; best = pl; bestRoot = root
                        end
                    end
                end
            end
        end
    end
    return best, bestRoot
end

local function simulateMouseClick()
    pcall(function() if type(mouse1click) == "function" then mouse1click() end end)
end

local lastAutoShoot = 0
local function updateAimLock()
    if not S.AimLock or panicMode or unloaded then return end
    if localRole() ~= "Seeker" and not findPlayerGun(LP) then return end
    local target, targetRoot = getNearestHiderInFOV()
    if not target or not targetRoot then return end
    local cam, root = Workspace.CurrentCamera, hrp()
    if not cam or not root then return end

    local lookPos = targetRoot.Position + Vector3.new(0, 0.8, 0)
    cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, lookPos), 0.35)
    local flatDir = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
    if flatDir.Magnitude > 0.1 then
        root.CFrame = CFrame.lookAt(root.Position, root.Position + flatDir.Unit)
    end

    local gun = equipGun()
    if S.AutoShoot and gun then
        local now = os.clock()
        if now - lastAutoShoot >= 0.09 then
            lastAutoShoot = now
            pcall(function() gun:Activate() end)
            simulateMouseClick()
        end
    end
end

local function updateHitbox()
    if not S.HitboxExpander or unloaded then
        for head, sz in pairs(origHeadSizes) do
            if head and head.Parent then pcall(function() head.Size = sz end) end
        end
        table.clear(origHeadSizes); return
    end
    local size = Vector3.new(S.HitboxSize, S.HitboxSize, S.HitboxSize)
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and getRole(pl) == "Hider" and pl.Character then
            local head = pl.Character:FindFirstChild("Head")
            if head and head:IsA("BasePart") then
                if not origHeadSizes[head] then origHeadSizes[head] = head.Size end
                pcall(function() head.Size = size; head.CanCollide = false end)
            end
        end
    end
end

local lastEscapeCheck = 0
local function updateAutoEscape()
    if not S.AutoEscape or unloaded or localRole() == "Seeker" then return end
    local now = os.clock(); if now - lastEscapeCheck < 0.25 then return end
    lastEscapeCheck = now
    local root = hrp(); if not root then return end
    local nearSeeker, minD = nil, math.huge
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LP and getRole(pl) == "Seeker" and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") then
            local d = (pl.Character.HumanoidRootPart.Position - root.Position).Magnitude
            if d < minD then minD = d; nearSeeker = pl end
        end
    end
    if nearSeeker and minD < 16 then
        local sPos = nearSeeker.Character.HumanoidRootPart.Position
        local dir = root.Position - sPos
        if dir.Magnitude < 0.1 then dir = Vector3.new(1,0,0) end
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(root.Position + dir.Unit * 32 + Vector3.new(0, 5, 0))
        toast("Auto Escape", "Đã né " .. nearSeeker.DisplayName, C.Green)
    end
end

local function clearFly()
    if flyBV then pcall(function() flyBV:Destroy() end); flyBV = nil end
    if flyBG then pcall(function() flyBG:Destroy() end); flyBG = nil end
end

local function updateFly()
    local root, h = hrp(), hum()
    if not S.Fly or not root or not h or unloaded then
        clearFly()
        if h and h.PlatformStand then h.PlatformStand = false end
        return
    end
    if not flyBV or flyBV.Parent ~= root then
        clearFly()
        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e5,1e5,1e5); flyBV.P = 1e5; flyBV.Parent = root
        flyBG = Instance.new("BodyGyro")
        flyBG.MaxTorque = Vector3.new(1e5,1e5,1e5); flyBG.P = 1e4; flyBG.Parent = root
        h.PlatformStand = true
    end
    local cam = Workspace.CurrentCamera
    local dir = h.MoveDirection
    local vel = Vector3.zero
    if cam and dir.Magnitude > 0.05 then
        local combined = dir.Unit + Vector3.new(0, cam.CFrame.LookVector.Y * 0.65, 0)
        vel = (combined.Magnitude > 0.05 and combined.Unit or dir.Unit) * S.FlySpeed
    end
    flyBV.Velocity = vel
    if cam then flyBG.CFrame = cam.CFrame end
    h.PlatformStand = true
end

local function teleportTo(pos)
    local root = hrp()
    if root and pos then
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
    end
end

--==================================================
-- GUI BASE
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

-- Toast container: auto-size dọc theo UIListLayout
ToastContainer = Instance.new("Frame")
ToastContainer.Name = "MK_Toasts"
ToastContainer.Size = UDim2.new(0, 260, 0, 0)
ToastContainer.Position = UDim2.new(0.5, -130, 0, 46)
ToastContainer.BackgroundTransparency = 1
ToastContainer.ZIndex = 199
ToastContainer.AutomaticSize = Enum.AutomaticSize.Y
ToastContainer.Parent = GUI
local tcl = Instance.new("UIListLayout", ToastContainer)
tcl.Padding = UDim.new(0, 4)
tcl.SortOrder = Enum.SortOrder.LayoutOrder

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

--==================================================
-- KEY WINDOW
--==================================================
KeyWindow = Instance.new("Frame", GUI)
KeyWindow.Name = "KeyWindow"
KeyWindow.AnchorPoint = Vector2.new(0.5, 0.5)
KeyWindow.Position = UDim2.new(0.5, 0, 0.5, 0)
KeyWindow.Size = UDim2.fromOffset(370, 320)
KeyWindow.BackgroundColor3 = C.Bg
KeyWindow.BackgroundTransparency = 0.05
KeyWindow.BorderSizePixel = 0
KeyWindow.Active = true
KeyWindow.ZIndex = 150
corner(KeyWindow, 16)
stroke(KeyWindow, C.Accent, 1.4, 0.1)
makeDraggable(KeyWindow, KeyWindow)

local kBg = Instance.new("ImageLabel", KeyWindow)
kBg.Size = UDim2.fromScale(1, 1)
kBg.BackgroundTransparency = 1
kBg.Image = "rbxassetid://13506125449"
kBg.ImageTransparency = 0.9
kBg.ScaleType = Enum.ScaleType.Crop
kBg.ZIndex = 150
corner(kBg, 16)

local kTitle = Instance.new("TextLabel", KeyWindow)
kTitle.Size = UDim2.new(1, 0, 0, 36)
kTitle.BackgroundColor3 = C.Panel
kTitle.BackgroundTransparency = 0.1
kTitle.Text = "🔑  MEGA KAMEREON • KEY SYSTEM"
kTitle.TextColor3 = C.Accent
kTitle.Font = getFonts().Title
kTitle.TextSize = 12
kTitle.ZIndex = 151
kTitle.Parent = KeyWindow
corner(kTitle, 16)

local kDesc = Instance.new("TextLabel", KeyWindow)
kDesc.Position = UDim2.fromOffset(16, 42)
kDesc.Size = UDim2.new(1, -32, 0, 34)
kDesc.BackgroundTransparency = 1
kDesc.Text = "Tạo Link4M để lấy key thường; hoặc nhập ADMIN (không hết hạn) / TRIAL (24 giờ, 1 thiết bị)."
kDesc.TextColor3 = C.SubText
kDesc.Font = getFonts().Body
kDesc.TextSize = 9
kDesc.TextWrapped = true
kDesc.TextXAlignment = Enum.TextXAlignment.Left
kDesc.ZIndex = 151

local kInput = Instance.new("TextBox", KeyWindow)
kInput.Size = UDim2.new(1, -32, 0, 34)
kInput.Position = UDim2.fromOffset(16, 80)
kInput.BackgroundColor3 = C.Card
kInput.TextColor3 = C.Text
kInput.PlaceholderText = "Nhập Key (FREETKL-XXXX-XXXX)..."
kInput.PlaceholderColor3 = C.SubText
kInput.Text = ""
kInput.TextSize = 11
kInput.Font = Enum.Font.Code
kInput.ClearTextOnFocus = false
kInput.ZIndex = 151
kInput.Parent = KeyWindow
corner(kInput, 8)
stroke(kInput, C.Border, 1, 0.4)

local kVerify = Instance.new("TextButton", KeyWindow)
kVerify.Size = UDim2.fromOffset(110, 32)
kVerify.Position = UDim2.fromOffset(16, 120)
kVerify.BackgroundColor3 = C.Accent
kVerify.Text = "XÁC NHẬN"
kVerify.TextColor3 = C.Bg
kVerify.Font = getFonts().Bold
kVerify.TextSize = 9
kVerify.ZIndex = 151
kVerify.Parent = KeyWindow
corner(kVerify, 8)
gradient(kVerify, C.Accent, C.Accent2, 0)

local kCreateLink = Instance.new("TextButton", KeyWindow)
kCreateLink.Size = UDim2.fromOffset(118, 32)
kCreateLink.Position = UDim2.fromOffset(132, 120)
kCreateLink.BackgroundColor3 = C.Accent2
kCreateLink.Text = "🔗 TẠO LINK4M"
kCreateLink.TextColor3 = C.Text
kCreateLink.Font = getFonts().Bold
kCreateLink.TextSize = 9
kCreateLink.ZIndex = 151
kCreateLink.Parent = KeyWindow
corner(kCreateLink, 8)
stroke(kCreateLink, C.Accent2, 1, 0.4)

local kLinkBox = Instance.new("TextBox", KeyWindow)
kLinkBox.Size = UDim2.new(1, -32, 0, 30)
kLinkBox.Position = UDim2.fromOffset(16, 162)
kLinkBox.BackgroundColor3 = C.Card
kLinkBox.TextColor3 = C.Text
kLinkBox.PlaceholderText = "Link4M mới sẽ hiện ở đây..."
kLinkBox.PlaceholderColor3 = C.SubText
kLinkBox.TextSize = 9
kLinkBox.Text = ""
kLinkBox.ClearTextOnFocus = false
kLinkBox.ZIndex = 151
kLinkBox.Parent = KeyWindow
corner(kLinkBox, 7)
stroke(kLinkBox, C.Border, 1, 0.4)

local kLinkStatus = Instance.new("TextLabel", KeyWindow)
kLinkStatus.Position = UDim2.fromOffset(16, 196)
kLinkStatus.Size = UDim2.new(1, -32, 0, 36)
kLinkStatus.BackgroundTransparency = 1
kLinkStatus.Text = ""
kLinkStatus.TextColor3 = C.SubText
kLinkStatus.Font = getFonts().Body
kLinkStatus.TextSize = 8
kLinkStatus.TextWrapped = true
kLinkStatus.TextXAlignment = Enum.TextXAlignment.Left
kLinkStatus.ZIndex = 151

local kStatus = Instance.new("TextLabel", KeyWindow)
kStatus.Position = UDim2.fromOffset(16, 236)
kStatus.Size = UDim2.new(1, -32, 0, 44)
kStatus.BackgroundTransparency = 1
kStatus.Text = ""
kStatus.TextColor3 = C.SubText
kStatus.Font = getFonts().Body
kStatus.TextSize = 8
kStatus.TextWrapped = true
kStatus.TextXAlignment = Enum.TextXAlignment.Left
kStatus.ZIndex = 151

--==================================================
-- MAIN WINDOW
--==================================================
Window = Instance.new("Frame", GUI)
Window.Name = "MainWindow"
Window.AnchorPoint = Vector2.new(0.5, 0.5)
Window.Position = UDim2.new(0.5, 0, 0.48, 0)
Window.Size = UDim2.fromOffset(460, 290)
Window.BackgroundColor3 = C.Bg
Window.BackgroundTransparency = 0.04
Window.BorderSizePixel = 0
Window.ClipsDescendants = true
Window.Active = true
Window.Visible = false
Window.ZIndex = 10
corner(Window, 14)
stroke(Window, C.Accent, 1.2, 0.25)

Banner = Instance.new("ImageLabel", Window)
Banner.Name = "Banner"
Banner.Size = UDim2.new(1, 0, 1, 0)
Banner.BackgroundTransparency = 1
Banner.Image = "rbxassetid://13506125449"
Banner.ImageTransparency = 0.88
Banner.ScaleType = Enum.ScaleType.Crop
Banner.ZIndex = 10
corner(Banner, 14)

local Top = Instance.new("Frame", Window)
Top.Size = UDim2.new(1, 0, 0, 40)
Top.BackgroundColor3 = C.Panel
Top.BackgroundTransparency = getGlassTransparency()
Top.BorderSizePixel = 0
Top.Active = true
Top.ZIndex = 11
Top.Parent = Window
corner(Top, 14)
makeDraggable(Window, Top)
gradient(Top, C.Panel, Color3.fromRGB(24, 28, 46), 0)

Avatar = Instance.new("ImageLabel", Top)
Avatar.Name = "Avatar"
Avatar.Size = UDim2.fromOffset(28, 28)
Avatar.Position = UDim2.fromOffset(8, 6)
Avatar.BackgroundColor3 = C.Card
Avatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LP.UserId) .. "&w=150&h=150"
Avatar.ZIndex = 12
corner(Avatar, 14)
stroke(Avatar, C.Accent, 1.2, 0.2)

local Title = Instance.new("TextLabel", Top)
Title.Size = UDim2.new(0, 150, 0, 18)
Title.Position = UDim2.fromOffset(44, 3)
Title.BackgroundTransparency = 1
Title.Text = "MEGA KAMEREON • v3.6"
Title.TextColor3 = C.Text
Title.Font = getFonts().Title
Title.TextSize = 10
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Active = false

local SubTitle = Instance.new("TextLabel", Top)
SubTitle.Size = UDim2.new(0, 150, 0, 14)
SubTitle.Position = UDim2.fromOffset(44, 20)
SubTitle.BackgroundTransparency = 1
SubTitle.Text = "Premium Glass UI • 1 Key 1 Device"
SubTitle.TextColor3 = C.SubText
SubTitle.Font = getFonts().Body
SubTitle.TextSize = 8
SubTitle.TextXAlignment = Enum.TextXAlignment.Left
SubTitle.Active = false

RoleBadge = Instance.new("TextLabel", Top)
RoleBadge.Size = UDim2.fromOffset(115, 20)
RoleBadge.Position = UDim2.new(0, 200, 0.5, -10)
RoleBadge.BackgroundColor3 = C.Card
RoleBadge.TextColor3 = C.Accent
RoleBadge.Text = "VAI TRÒ: ..."
RoleBadge.Font = getFonts().Bold
RoleBadge.TextSize = 8
RoleBadge.ZIndex = 13
RoleBadge.Parent = Top
corner(RoleBadge, 6)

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
Sidebar.Size = UDim2.fromOffset(86, 222)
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

ActiveIndicator = Instance.new("Frame")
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

FAB = Instance.new("TextButton", GUI)
FAB.Name = "FAB"
FAB.AnchorPoint = Vector2.new(1, 0)
FAB.Size = UDim2.fromOffset(46, 46)
FAB.Position = UDim2.new(1, -14, 0, 62)
FAB.BackgroundColor3 = C.Panel
FAB.BackgroundTransparency = 0.08
FAB.Text = "⚡"
FAB.TextColor3 = C.Accent
FAB.TextSize = 22
FAB.Font = Enum.Font.GothamBold
FAB.AutoButtonColor = false
FAB.Visible = false
FAB.ZIndex = 100
corner(FAB, 23)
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

local function clearBody()
    debugRefreshId += 1
    for _, v in ipairs(Body:GetChildren()) do
        if v ~= bl and v ~= bp then v:Destroy() end
    end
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
    if not HAS_FILE_IO then
        toast("Config", "Executor không hỗ trợ ghi file", C.Red)
        return false
    end
    local data = {version = 1, settings = {}, ui = {}}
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
    if not HAS_FILE_IO then return false end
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
    {key="ESP",      label="🎯 ESP"},
    {key="HIDER",    label="🛡 HIDER"},
    {key="SEEKER",   label="🔫 SEEKER"},
    {key="SETTINGS", label="⚙ CÀI ĐẶT"},
    {key="DEBUG",    label="📊 DEBUG"},
    {key="SAFE",     label="🛡 ANTI-BAN"}
}
local sideButtons = {}
local currentTab = "ESP"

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

    if tab == "ESP" then
        groupTitle("HIỂN THỊ VAI TRÒ")
        local g = grid()
        toggle(g, "ESP Seeker (Cam)", "ESP_Seeker")
        toggle(g, "ESP Hider (Xanh)", "ESP_Hider")
        toggle(g, "Khoảng cách [m]", "ESPDistance")
        toggle(g, "Tracer Line", "Tracer")
        toggle(g, "Cảnh báo Seeker", "DangerAlert")
        choices("TẦM ESP", {250, 400, 500, 800}, "ESPMaxDist")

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
            clickGameButton({"khoá nhân vật","khóa nhân vật","lock character","freeze"})
            toast("Khoá", v and "Đã khoá" or "Đã mở", v and C.Gold or C.SubText)
        end)
        toggle(g, "Auto Escape", "AutoEscape")

        groupTitle("DI CHUYỂN")
        choices("TỐC ĐỘ", {16, 28, 45, 70, 110}, "WalkSpeed")
        local g1 = grid()
        toggle(g1, "Bật WalkSpeed", "WalkEnabled")
        toggle(g1, "Speed Burst", "BurstActive", function(v)
            if v then burstEnd = os.clock() + 3; local h = hum(); if h then h.WalkSpeed = 85 end; toast("Burst", "Tăng tốc 3s", C.Gold) end
        end)
        choices("LỰC NHẢY", {50, 80, 120, 180}, "JumpPower")
        local g2 = grid()
        toggle(g2, "Bật JumpPower", "JumpEnabled")
        toggle(g2, "Nhảy vô hạn", "InfiniteJump")
        toggle(g2, "Noclip", "Noclip", function() refreshCharCache() end)
        choices("TỐC ĐỘ BAY", {30, 60, 100, 160}, "FlySpeed")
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
        choices("TẦM FOV", {80, 150, 220, 360}, "AimFOV")

        groupTitle("HITBOX EXPANDER")
        local g2 = grid()
        toggle(g2, "Mở rộng đầu Hider", "HitboxExpander")
        choices("SIZE", {10, 16, 22, 30}, "HitboxSize")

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
            local windowStroke = Window:FindFirstChildOfClass("UIStroke")
            if windowStroke then windowStroke.Color = C.Accent end
            local keyStroke = KeyWindow:FindFirstChildOfClass("UIStroke")
            if keyStroke then keyStroke.Color = C.Accent end
            TweenService:Create(ActiveIndicator, TweenInfo.new(0.2), {BackgroundColor3 = C.Accent}):Play()
            TweenService:Create(RoleBadge, TweenInfo.new(0.2), {TextColor3 = C.Accent}):Play()
            toast("Cài đặt", "Màu chủ đạo: " .. val, C.Accent)
        end)

        settingsChoices("ĐỘ TRONG SUỐT", {"Đậm", "Kính", "Mờ"}, UI_CFG.GlassMode, function(val)
            UI_CFG.GlassMode = val
            local g = getGlassTransparency()
            Top.BackgroundTransparency = g
            Sidebar.BackgroundTransparency = g
            Bottom.BackgroundTransparency = g
            Right.BackgroundTransparency = g + 0.05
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
            toast("Cài đặt", "Phím ẩn/hiện: " .. val, C.Accent)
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
            kStatus.Text = "Đã đăng xuất. Tạo Key mới (Key cũ đã bị khóa 1 lần)."
            kStatus.TextColor3 = C.SubText
            toast("Key", "Đã xoá phiên — tạo Key mới để vào", C.Gold)
        end, C.Gold)

        action(gSys, "Gỡ Hub sạch", function()
            if type(_G.MK_Unload) == "function" then _G.MK_Unload() end
        end, C.Red)

        groupTitle("THÔNG TIN")
        local info = Instance.new("TextLabel", Body)
        info.Size = UDim2.new(1, 0, 0, 44)
        info.BackgroundColor3 = C.Card; info.BackgroundTransparency = 0.1
        info.TextColor3 = C.SubText; info.Font = getFonts().Body
        info.TextSize = 8; info.TextWrapped = true
        info.TextXAlignment = Enum.TextXAlignment.Left
        info.Text = "  💎 Mega Kamereon v3.6 • 1 Key – 1 Lần – 1 Thiết Bị\n  🔐 Device ID: " .. DEVICE_ID:sub(1, 8) .. "..." .. DEVICE_ID:sub(-4)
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
        action(gGame, "💀 Giết tất cả mọi người", function()
            local n = clickGameButton({"giết tất cả","giet tat ca","kill all"})
            toast("Game Button", n > 0 and "Đã bấm" or "Không thấy nút", C.Red)
        end, C.Red)
        action(gGame, "🔒 Bấm Khoá nhân vật", function()
            local n = clickGameButton({"khoá nhân vật","khóa nhân vật","lock character"})
            toast("Game Button", n > 0 and "Đã bấm" or "Không thấy nút", n > 0 and C.Gold or C.Red)
        end, C.Gold)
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

local function quickButton(text, cb)
    local b = Instance.new("TextButton", Bottom)
    b.Size = UDim2.fromOffset(50, 20)
    b.BackgroundColor3 = C.Card
    b.BackgroundTransparency = 0.1
    b.Text = text
    b.TextColor3 = C.Accent
    b.TextSize = 8
    b.Font = getFonts().Bold
    b.AutoButtonColor = false
    b.ZIndex = 13
    corner(b, 10); stroke(b, C.Accent, 1, 0.5)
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

--==================================================
-- KEY LOGIC
--==================================================
local lastLinkCreate = 0
local function onCreateLink4M()
    -- FIX P1-1: rate limit 60s
    if os.clock() - lastLinkCreate < 60 then
        kLinkStatus.Text = "⏳ Vui lòng đợi 60 giây trước khi tạo link mới."
        kLinkStatus.TextColor3 = C.Gold
        return
    end
    lastLinkCreate = os.clock()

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
                and "📋 Đã copy link! Hãy mở trình duyệt → vượt quảng cáo → lấy Key → quay lại nhập."
                or  "Hãy copy link ở ô trên → mở trình duyệt → vượt quảng cáo để lấy Key."
            kLinkStatus.TextColor3 = C.Accent
            kStatus.Text = "Key gắn với thiết bị này • Chỉ dùng được 1 lần duy nhất."
            kStatus.TextColor3 = C.SubText
            toast("Link4M", "Đã tạo link. Vượt link để lấy Key!", C.Green)
        else
            kLinkBox.Text = displayUrl
            kLinkStatus.Text = "⚠️ Không tạo được Link4M: " .. tostring(err)
            kLinkStatus.TextColor3 = C.Gold
            toast("Link4M", "Lỗi API: " .. tostring(err), C.Red)
        end
    end)
end

kCreateLink.MouseButton1Click:Connect(onCreateLink4M)

--==================================================
-- UNLOCK / OPEN / CLOSE
--==================================================
local function setWindowOpen(open)
    uiOpen = open
    if open then
        Window.Visible = true
        Window.Size = UDim2.fromOffset(0, 0)
        TweenService:Create(Window, TweenInfo.new(0.22, Enum.EasingStyle.Back), {Size = UDim2.fromOffset(460, 290)}):Play()
        FAB.Text = "−"; FAB.TextColor3 = C.Accent2
    else
        TweenService:Create(Window, TweenInfo.new(0.16), {Size = UDim2.fromOffset(0, 0)}):Play()
        task.delay(0.17, function() if not uiOpen then Window.Visible = false end end)
        FAB.Text = "⚡"; FAB.TextColor3 = C.Accent
    end
end

local function unlockHub(key, tier)
    unlocked = true
    KeyWindow.Visible = false
    FAB.Visible = true
    refreshRoles(true)
    renderTab("ESP")
    setWindowOpen(true)
    local persisted, persistErr = saveKey(key, tier)
    if not persisted then
        if HAS_FILE_IO then
            toast("Lưu Key", "Không lưu được phiên: " .. tostring(persistErr), C.Red)
        else
            toast("Lưu Key", "Executor không hỗ trợ file — phiên chỉ tồn tại trong lần chạy này.", C.Gold)
        end
    else
        toast("Key hợp lệ", "Đã lưu Key trên thiết bị này.", C.Green)
    end
end

kVerify.MouseButton1Click:Connect(function()
    local key = normalizeKey(kInput.Text)
    if key == "" then
        kStatus.Text = "❌ Chưa nhập Key!"
        kStatus.TextColor3 = C.Red
        return
    end
    kVerify.Text = "ĐANG KIỂM TRA..."
    kVerify.BackgroundColor3 = C.Card
    kVerify.TextColor3 = C.Accent
    kStatus.Text = "Đang kiểm tra Key..."
    kStatus.TextColor3 = C.Accent

    task.spawn(function()
        local ok, tier, reason = checkKey(key, "redeem")
        kVerify.Text = "XÁC NHẬN"
        kVerify.BackgroundColor3 = C.Accent
        kVerify.TextColor3 = C.Bg
        if ok then
            unlockHub(key, tier)
        else
            if reason == "expired" then kStatus.Text = "❌ Key này đã hết hạn!"
            elseif reason == "used" then kStatus.Text = "❌ Key đã được sử dụng rồi (1 lần duy nhất)!"
            elseif reason == "device" then kStatus.Text = "❌ Key này dành cho thiết bị khác!"
            elseif reason == "storage" then kStatus.Text = "❌ Executor không lưu được file Key. Hãy bật hỗ trợ file hoặc kiểm tra thư mục."
            else kStatus.Text = "❌ Key không hợp lệ hoặc chưa vượt Link4M!" end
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

--==================================================
-- ANTI-BAN & UNLOAD
--==================================================
local function isBanRemoteName(name)
    if type(name) ~= "string" then return false end
    local low = name:lower()
    for _, kw in ipairs({"ban","kick","anticheat","detect","exploit","blacklist"}) do
        if low:find(kw, 1, true) then return true end
    end
    return false
end

local function setupAntiBan()
    if antiBanHooked or unloaded then return end
    antiBanHooked = true
    if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
        pcall(function()
            local old
            old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
                if unloaded then return old(self, ...) end
                local method = getnamecallmethod()
                if method == "Kick" and S.AntiKick then S.BlockedCount += 1; return end
                if (method == "FireServer" or method == "InvokeServer") then
                    local isUs = false
                    if type(checkcaller) == "function" then
                        local okc, res = pcall(checkcaller); isUs = okc and res
                    end
                    if not isUs and typeof(self) == "Instance" and isBanRemoteName(self.Name) then
                        S.BlockedCount += 1; return
                    end
                end
                return old(self, ...)
            end))
        end)
    end
end

local function unloadHub()
    if unloaded then return end
    unloaded = true
    S.ESP_Seeker = false; S.ESP_Hider = false; S.Tracer = false; S.DangerAlert = false
    clearESP(); clearTracers(); clearFly()
    for head, sz in pairs(origHeadSizes) do
        if head and head.Parent then pcall(function() head.Size = sz end) end
    end
    table.clear(origHeadSizes)
    restoreCharAppearance()
    for part, data in pairs(origPartData) do
        if part and part.Parent then
            pcall(function()
                if data.anchored ~= nil then part.Anchored = data.anchored end
                if data.col ~= nil then part.CanCollide = data.col end
            end)
        end
    end
    local currentHumanoid = hum()
    if currentHumanoid then
        pcall(function()
            if originalHumanoidData then
                currentHumanoid.WalkSpeed = originalHumanoidData.WalkSpeed
                currentHumanoid.JumpPower = originalHumanoidData.JumpPower
                currentHumanoid.UseJumpPower = originalHumanoidData.UseJumpPower
                currentHumanoid.PlatformStand = originalHumanoidData.PlatformStand
            else
                currentHumanoid.PlatformStand = false
            end
        end)
    end
    for _, conn in ipairs(connections) do pcall(function() conn:Disconnect() end) end
    table.clear(connections)
    if GUI then pcall(function() GUI:Destroy() end) end
    if AlertUI then pcall(function() AlertUI:Destroy() end) end
    _G.MK_Unload = nil
    log("Đã gỡ Hub sạch.")
end
_G.MK_Unload = unloadHub

pcall(function()
    track(LP.Idled:Connect(function()
        if S.AntiAFK and not unloaded then
            local vu = game:GetService("VirtualUser")
            vu:CaptureController(); vu:ClickButton2(Vector2.new())
        end
    end))
end)

track(UserInputService.JumpRequest:Connect(function()
    if unloaded or not S.InfiniteJump then return end
    local h = hum(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
end))

track(LP.CharacterAdded:Connect(function()
    clearFly()
    originalHumanoidData = nil
    table.clear(charParts); table.clear(origPartData)
    task.wait(0.6)
    if unloaded then return end
    refreshCharCache(); forceCharMods()
    if unlocked then refreshRoles(true) end
end))

-- FIX P0-2: PlayerRemoving nhận Player (không phải Character). Phải lấy Character.
track(Players.PlayerRemoving:Connect(function(p)
    local c = p.Character
    if c then removeESP(c) end
    roleCache[p] = nil
end))

track(RunService.RenderStepped:Connect(function()
    if unloaded then return end
    if unlocked then
        forceCharMods(); updateAimLock(); updateTracers()
    end
end))

local lastLogic, lastHud = 0, 0
track(RunService.Heartbeat:Connect(function()
    if unloaded then return end
    local now = os.clock()
    if S.BurstActive and now >= burstEnd then
        S.BurstActive = false
        local h = hum(); if h then h.WalkSpeed = S.WalkEnabled and S.WalkSpeed or 16 end
        syncToggles()
    end
    if unlocked and now - lastLogic >= 0.22 then
        lastLogic = now
        refreshRoles(false); updateESP(); updateDangerAlert(); updateHitbox(); updateFly(); updateAutoEscape()
        local root, h = hrp(), hum()
        if now - lastSafeCheck >= 0.8 then
            lastSafeCheck = now
            if root and h and h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > 5 and not S.Fly then
                lastSafeCFrame = root.CFrame
            end
        end
        if root and S.AntiVoid and not S.Fly and root.Position.Y < -60 and lastSafeCFrame then
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = lastSafeCFrame + Vector3.new(0, 3, 0)
        end
    end
    if unlocked and now - lastHud >= 0.8 then
        lastHud = now
        local r = localRole()
        RoleBadge.Text = r == "Seeker" and "VAI TRÒ: SEEKER" or "VAI TRÒ: HIDER"
        RoleBadge.TextColor3 = r == "Seeker" and C.Orange or C.Green
    end
end))

--==================================================
-- KHỞI TẠO
--==================================================
refreshCharCache()
refreshRoles(true)
keyDB = loadKeyDB()

KeyWindow.Visible = true
Window.Visible = false
FAB.Visible = false

task.spawn(function()
    task.wait(0.3)
    local saved = loadSavedKey()
    if saved then
        local ok, tier = checkKey(saved, "session")
        if ok then
            unlockHub(saved, tier)
            return
        end
    end
    local baseMsg = "ADMIN: không hết hạn. TRIAL: 24 giờ từ lần kích hoạt đầu tiên, khóa 1 thiết bị. Key thường: 1 lần / 1 thiết bị."
    if not HAS_FILE_IO then
        baseMsg = baseMsg .. "\n⚠️ Executor không có file I/O — phiên sẽ không tự đăng nhập lần sau."
    end
    kStatus.Text = baseMsg
    kStatus.TextColor3 = C.SubText
end)

task.delay(1.2, function()
    if not unloaded then setupAntiBan() end
end)

log("Đã tải — v3.6: Freeze/Toast/PlayerRemoving fixed, Link4M rate limit, no-file-IO fallback.")
