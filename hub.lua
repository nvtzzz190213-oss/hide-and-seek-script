--[[
    CHESS BOARD CƠ BẢN TRONG ROBLOX STUDIO
    Tự tạo bàn cờ 8x8 + 32 quân cờ + di chuyển cơ bản
]]

local Workspace = game:GetService("Workspace")

local BOARD_ORIGIN = Vector3.new(0, 5, 0)
local TILE_SIZE = 4
local TILE_THICK = 0.5

local LIGHT_COLOR = Color3.fromRGB(240, 217, 181)
local DARK_COLOR  = Color3.fromRGB(181, 136, 99)
local WHITE_COLOR = Color3.fromRGB(250, 250, 250)
local BLACK_COLOR = Color3.fromRGB(40, 40, 45)
local HIGHLIGHT_COLOR = Color3.fromRGB(80, 200, 120)

local boardFolder = Workspace:FindFirstChild("ChessBoard")
if boardFolder then boardFolder:Destroy() end
boardFolder = Instance.new("Folder")
boardFolder.Name = "ChessBoard"
boardFolder.Parent = Workspace

local tiles = {}        -- tiles[x][y] = Part
local pieces = {}       -- pieces[x][y] = Model/Part
local currentTurn = "White"
local selected = nil    -- {x, y, part, color, type}

local FILES = {"a","b","c","d","e","f","g","h"}

--==================================================
-- TẠO BÀN CỜ
--==================================================
for x = 1, 8 do
    tiles[x] = {}
    for y = 1, 8 do
        local tile = Instance.new("Part")
        tile.Name = FILES[x] .. y
        tile.Size = Vector3.new(TILE_SIZE, TILE_THICK, TILE_SIZE)
        tile.Anchored = true
        tile.Material = Enum.Material.SmoothPlastic
        tile.Color = ((x + y) % 2 == 0) and LIGHT_COLOR or DARK_COLOR
        tile.Position = BOARD_ORIGIN + Vector3.new(
            (x - 4.5) * TILE_SIZE,
            0,
            (y - 4.5) * TILE_SIZE
        )
        tile.Parent = boardFolder

        local cd = Instance.new("ClickDetector")
        cd.MaxActivationDistance = 100
        cd.Parent = tile

        cd.MouseClick:Connect(function(player)
            onTileClicked(x, y, player)
        end)

        tiles[x][y] = tile
    end
end

--==================================================
-- TẠO QUÂN CỜ
--==================================================
local function createPiece(pieceType, pieceColor, x, y)
    local base = Instance.new("Part")
    base.Name = pieceColor .. "_" .. pieceType
    base.Anchored = true
    base.CanCollide = false
    base.Material = Enum.Material.SmoothPlastic
    base.Color = (pieceColor == "White") and WHITE_COLOR or BLACK_COLOR
    base.Size = Vector3.new(2.2, 2.2, 2.2)
    base.Shape = (pieceType == "Pawn" or pieceType == "Rook" or pieceType == "Bishop" or pieceType == "Queen" or pieceType == "King")
        and Enum.PartType.Cylinder or Enum.PartType.Block
    base.Position = tiles[x][y].Position + Vector3.new(0, TILE_THICK/2 + 1.4, 0)
    base:SetAttribute("PieceType", pieceType)
    base:SetAttribute("PieceColor", pieceColor)
    base:SetAttribute("GridX", x)
    base:SetAttribute("GridY", y)
    base.Parent = boardFolder

    local cd = Instance.new("ClickDetector")
    cd.MaxActivationDistance = 100
    cd.Parent = base

    cd.MouseClick:Connect(function(player)
        onPieceClicked(x, y, base, player)
    end)

    pieces[x] = pieces[x] or {}
    pieces[x][y] = base
    return base
end

local function setupStandardBoard()
    for _, p in pairs(pieces) do
        for _, part in pairs(p) do
            if part and part.Parent then part:Destroy() end
        end
    end
    table.clear(pieces)

    local backRank = {"Rook","Knight","Bishop","Queen","King","Bishop","Knight","Rook"}

    -- Quân Trắng (y=1,2)
    for x = 1, 8 do
        createPiece(backRank[x], "White", x, 1)
        createPiece("Pawn", "White", x, 2)
    end
    -- Quân Đen (y=7,8)
    for x = 1, 8 do
        createPiece("Pawn", "Black", x, 7)
        createPiece(backRank[x], "Black", x, 8)
    end
end

setupStandardBoard()

--==================================================
-- LOGIC DI CHUYỂN CƠ BẢN
--==================================================
local function getPieceAt(x, y)
    return pieces[x] and pieces[x][y] or nil
end

local function inBounds(x, y)
    return x >= 1 and x <= 8 and y >= 1 and y <= 8
end

local function isPathClear(x1, y1, x2, y2)
    local dx = math.sign(x2 - x1)
    local dy = math.sign(y2 - y1)
    local cx, cy = x1 + dx, y1 + dy
    while cx ~= x2 or cy ~= y2 do
        if getPieceAt(cx, cy) then return false end
        cx += dx
        cy += dy
    end
    return true
end

local function canMove(piece, fromX, fromY, toX, toY)
    if not inBounds(toX, toY) then return false end
    local target = getPieceAt(toX, toY)
    if target and target:GetAttribute("PieceColor") == piece:GetAttribute("PieceColor") then
        return false
    end

    local pType = piece:GetAttribute("PieceType")
    local pColor = piece:GetAttribute("PieceColor")
    local dx = toX - fromX
    local dy = toY - fromY
    local adx, ady = math.abs(dx), math.abs(dy)

    if pType == "Pawn" then
        local dir = (pColor == "White") and 1 or -1
        if dx == 0 and dy == dir and not target then return true end
        if dx == 0 and dy == dir * 2 and ((pColor == "White" and fromY == 2) or (pColor == "Black" and fromY == 7)) and not target then
            if isPathClear(fromX, fromY, toX, toY) then return true end
        end
        if adx == 1 and dy == dir and target then return true end
        return false
    elseif pType == "Knight" then
        return (adx == 1 and ady == 2) or (adx == 2 and ady == 1)
    elseif pType == "Bishop" then
        return adx == ady and isPathClear(fromX, fromY, toX, toY)
    elseif pType == "Rook" then
        return ((dx == 0 or dy == 0) and (adx > 0 or ady > 0)) and isPathClear(fromX, fromY, toX, toY)
    elseif pType == "Queen" then
        local straight = (dx == 0 or dy == 0)
        local diag = (adx == ady)
        return (straight or diag) and isPathClear(fromX, fromY, toX, toY)
    elseif pType == "King" then
        return adx <= 1 and ady <= 1 and (adx + ady > 0)
    end
    return false
end

local function clearHighlights()
    for x = 1, 8 do
        for y = 1, 8 do
            local t = tiles[x][y]
            if t:GetAttribute("Highlighted") then
                t.Color = ((x + y) % 2 == 0) and LIGHT_COLOR or DARK_COLOR
                t:SetAttribute("Highlighted", false)
            end
        end
    end
end

local function highlightValidMoves(piece, x, y)
    clearHighlights()
    for tx = 1, 8 do
        for ty = 1, 8 do
            if canMove(piece, x, y, tx, ty) then
                tiles[tx][ty].Color = HIGHLIGHT_COLOR
                tiles[tx][ty]:SetAttribute("Highlighted", true)
            end
        end
    end
end

function onPieceClicked(x, y, part, player)
    if selected then return end -- nếu đang chọn thì bấm ô để đi
    local pColor = part:GetAttribute("PieceColor")
    if pColor ~= currentTurn then
        return
    end
    selected = {x = x, y = y, part = part, color = pColor, type = part:GetAttribute("PieceType")}
    part.Color = HIGHLIGHT_COLOR
    highlightValidMoves(part, x, y)
end

function onTileClicked(tx, ty, player)
    if not selected then return end
    local piece = selected.part
    local fromX, fromY = selected.x, selected.y

    if tx == fromX and ty == fromY then
        -- Bỏ chọn
        piece.Color = (selected.color == "White") and WHITE_COLOR or BLACK_COLOR
        clearHighlights()
        selected = nil
        return
    end

    if canMove(piece, fromX, fromY, tx, ty) then
        local target = getPieceAt(tx, ty)
        if target then target:Destroy() end

        pieces[fromX][fromY] = nil
        pieces[tx] = pieces[tx] or {}
        pieces[tx][ty] = piece

        piece:SetAttribute("GridX", tx)
        piece:SetAttribute("GridY", ty)
        piece.Position = tiles[tx][ty].Position + Vector3.new(0, TILE_THICK/2 + 1.4, 0)
        piece.Color = (selected.color == "White") and WHITE_COLOR or BLACK_COLOR

        clearHighlights()
        selected = nil
        currentTurn = (currentTurn == "White") and "Black" or "White"
        print("Lượt tiếp theo:", currentTurn)
    else
        print("Nước đi không hợp lệ!")
    end
end
