-- ServerAntiCheat.lua
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MAX_SPEED = 24          -- tốc độ tối đa cho phép (studs/s)
local MAX_JUMP = 60           -- lực nhảy tối đa
local MAX_TELEPORT = 45       -- khoảng cách tối đa mỗi lần kiểm tra
local CHECK_INTERVAL = 0.5    -- kiểm tra mỗi 0.5 giây
local AIR_TIME_LIMIT = 8      -- bay lơ lửng quá 8s coi là bất thường
local WARN_BEFORE_KICK = 2    -- cảnh báo 2 lần rồi mới kick

local lastPos = {}
local airTime = {}
local warnCount = {}

local function kickPlayer(player, reason)
    warn(string.format("[AntiCheat] Kick %s (%d): %s", player.Name, player.UserId, reason))
    player:Kick("Anti-Cheat: " .. reason)
end

local function checkPlayer(player)
    local char = player.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return end

    -- 1. Kiểm tra tốc độ / nhảy
    if hum.WalkSpeed > MAX_SPEED then
        hum.WalkSpeed = MAX_SPEED
        warnCount[player] = (warnCount[player] or 0) + 1
        if warnCount[player] > WARN_BEFORE_KICK then
            kickPlayer(player, "WalkSpeed bất thường")
            return
        end
    end
    if hum.JumpPower > MAX_JUMP then
        hum.JumpPower = MAX_JUMP
        warnCount[player] = (warnCount[player] or 0) + 1
        if warnCount[player] > WARN_BEFORE_KICK then
            kickPlayer(player, "JumpPower bất thường")
            return
        end
    end

    -- 2. Kiểm tra teleport / dich chuyển tức thời
    local oldPos = lastPos[player]
    if oldPos then
        local dist = (root.Position - oldPos).Magnitude
        -- nếu khoảng cách lớn hơn giới hạn trong 0.5s
        if dist > MAX_TELEPORT then
            warnCount[player] = (warnCount[player] or 0) + 1
            root.CFrame = CFrame.new(oldPos) -- kéo về vị trí cũ
            root.AssemblyLinearVelocity = Vector3.zero
            if warnCount[player] > WARN_BEFORE_KICK then
                kickPlayer(player, "Teleport bất thường")
                return
            end
        end
    end
    lastPos[player] = root.Position

    -- 3. Kiểm tra bay lơ lửng
    if hum.FloorMaterial == Enum.Material.Air then
        airTime[player] = (airTime[player] or 0) + CHECK_INTERVAL
        if airTime[player] > AIR_TIME_LIMIT then
            warnCount[player] = (warnCount[player] or 0) + 1
            if warnCount[player] > WARN_BEFORE_KICK then
                kickPlayer(player, "Bay lơ lửng bất thường")
                return
            end
        end
    else
        airTime[player] = 0
    end
end

-- Theo dõi người chơi
Players.PlayerAdded:Connect(function(player)
    warnCount[player] = 0
    player.CharacterAdded:Connect(function(char)
        lastPos[player] = nil
        airTime[player] = 0
    end)
end)

Players.PlayerRemoving:Connect(function(player)
    lastPos[player] = nil
    airTime[player] = nil
    warnCount[player] = nil
end)

-- Vòng lặp kiểm tra
task.spawn(function()
    while true do
        task.wait(CHECK_INTERVAL)
        for _, player in ipairs(Players:GetPlayers()) do
            pcall(checkPlayer, player)
        end
    end
end)
