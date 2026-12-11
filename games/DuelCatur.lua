--[[
    ==========================================================
    MODUL GAME: DUEL CATUR (AI AUTOPLAY + AUTO SIDE DETECT)
    File      : games/DuelCatur.lua
    PlaceId   : 89083628291452 (GameId: 10773277140)
    Fitur     :
      1. Auto-Deteksi Sisi Kita (Putih / Hitam) 4 Lapisan Real-Time
      2. Live Board & Last-Move Highlight Reader (Bisa aktif tengah game)
      3. AI Minimax + Alpha-Beta + Prediksi Balasan Lawan
      4. Eksekutor Remote + Watchdog Auto-Click & Humanizer Think Timer
      5. Sorotan Visual Langkah Kita (Cyan) & Prediksi Lawan (Orange)
    ==========================================================
]]

return function(ctx)
    if type(ctx) ~= "table" or not ctx.CreateTab then
        return
    end

    local Players = game:GetService("Players")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local RunService = game:GetService("RunService")

    local player = ctx.Player or Players.LocalPlayer
    local Theme = ctx.Theme or {}

    if ctx.Profile then
        ctx.Profile.IncludeBasic = false
    end

    -- ======================================================
    -- REFERENSI REMOTE & MODUL GAME
    -- ======================================================
    local chessRemotes = ReplicatedStorage:FindFirstChild("ChessRemotes")
    local actionRemote = chessRemotes and chessRemotes:FindFirstChild("Action")
    local updateRemote = chessRemotes and chessRemotes:FindFirstChild("Update")
    local chessFolder = ReplicatedStorage:FindFirstChild("Chess")

    local PROMO_QUEEN_CODE = 5
    pcall(function()
        local engMod = chessFolder and chessFolder:FindFirstChild("Engine")
        if engMod and engMod:IsA("ModuleScript") then
            local eng = require(engMod)
            if type(eng) == "table" then
                if type(eng.QUEEN) == "number" then
                    PROMO_QUEEN_CODE = eng.QUEEN
                elseif type(eng.Piece) == "table" and type(eng.Piece.Queen) == "number" then
                    PROMO_QUEEN_CODE = eng.Piece.Queen
                end
            end
        end
    end)

    -- ======================================================
    -- KONFIGURASI AI AUTOPLAY
    -- ======================================================
    local Config = {
        AutoplayEnabled = false,
        SearchDepth = 3,
        MinThinkDelay = 0.9,
        MaxThinkDelay = 2.1,
        UseOpeningBook = true,
        ShowBoardOverlay = true,
        AutoDetectSide = true,
        ForcedSide = 0, -- 0 = Auto-Deteksi, 1 = Putih, -1 = Hitam
    }

    -- ======================================================
    -- KONSTANTA PAPAN 0..63 & PIECE-SQUARE TABLES (PST)
    -- ======================================================
    local INITIAL_BOARD = {
        [0]=-4, -2, -3, -5, -6, -3, -2, -4,
        -1, -1, -1, -1, -1, -1, -1, -1,
         0,  0,  0,  0,  0,  0,  0,  0,
         0,  0,  0,  0,  0,  0,  0,  0,
         0,  0,  0,  0,  0,  0,  0,  0,
         0,  0,  0,  0,  0,  0,  0,  0,
         1,  1,  1,  1,  1,  1,  1,  1,
         4,  2,  3,  5,  6,  3,  2,  4,
    }

    local PIECE_VALUES = {
        [1] = 100,
        [2] = 320,
        [3] = 335,
        [4] = 500,
        [5] = 920,
        [6] = 20000,
    }

    local PST_PAWN = {
         0,  0,  0,  0,  0,  0,  0,  0,
        50, 50, 50, 50, 50, 50, 50, 50,
        10, 10, 20, 30, 30, 20, 10, 10,
         5,  5, 10, 25, 25, 10,  5,  5,
         0,  0,  0, 22, 22,  0,  0,  0,
         5, -5,-10,  0,  0,-10, -5,  5,
         5, 10, 10,-20,-20, 10, 10,  5,
         0,  0,  0,  0,  0,  0,  0,  0,
    }

    local PST_KNIGHT = {
        -50,-40,-30,-30,-30,-30,-40,-50,
        -40,-20,  0,  0,  0,  0,-20,-40,
        -30,  0, 10, 15, 15, 10,  0,-30,
        -30,  5, 15, 20, 20, 15,  5,-30,
        -30,  0, 15, 20, 20, 15,  0,-30,
        -30,  5, 10, 15, 15, 10,  5,-30,
        -40,-20,  0,  5,  5,  0,-20,-40,
        -50,-40,-30,-30,-30,-30,-40,-50,
    }

    local PST_BISHOP = {
        -20,-10,-10,-10,-10,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  5, 10, 10,  5,  0,-10,
        -10,  5,  5, 10, 10,  5,  5,-10,
        -10,  0, 10, 10, 10, 10,  0,-10,
        -10, 10, 10, 10, 10, 10, 10,-10,
        -10,  5,  0,  0,  0,  0,  5,-10,
        -20,-10,-10,-10,-10,-10,-10,-20,
    }

    local PST_ROOK = {
         0,  0,  0,  0,  0,  0,  0,  0,
         5, 10, 10, 10, 10, 10, 10,  5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
         0,  0,  0,  5,  5,  0,  0,  0,
    }

    local PST_QUEEN = {
        -20,-10,-10, -5, -5,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  5,  5,  5,  5,  0,-10,
         -5,  0,  5,  5,  5,  5,  0, -5,
          0,  0,  5,  5,  5,  5,  0, -5,
        -10,  5,  5,  5,  5,  5,  0,-10,
        -10,  0,  5,  0,  0,  0,  0,-10,
        -20,-10,-10, -5, -5,-10,-10,-20,
    }

    local PST_KING = {
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -30,-40,-40,-50,-50,-40,-40,-30,
        -20,-30,-30,-40,-40,-30,-30,-20,
        -10,-20,-20,-20,-20,-20,-20,-10,
         20, 20,  0,  0,  0,  0, 20, 20,
         20, 30, 10,  0,  0, 10, 30, 20,
    }

    local PST_MAP = {
        [1] = PST_PAWN,
        [2] = PST_KNIGHT,
        [3] = PST_BISHOP,
        [4] = PST_ROOK,
        [5] = PST_QUEEN,
        [6] = PST_KING,
    }

    local FILES = { "a", "b", "c", "d", "e", "f", "g", "h" }
    local function idxToAlgebraic(idx)
        if type(idx) ~= "number" or idx < 0 or idx > 63 then
            return "??"
        end
        local r = math.floor(idx / 8)
        local c = idx % 8
        return FILES[c + 1] .. tostring(8 - r)
    end

    local function formatMoveStr(mv)
        if not mv then return "-" end
        return idxToAlgebraic(mv.from) .. " → " .. idxToAlgebraic(mv.to)
    end

    -- ======================================================
    -- STATE PERTANDINGAN & SINKRONISASI
    -- ======================================================
    local board = {}
    local currentTurn = 1          -- 1 = Putih, -1 = Hitam
    local detectedMySide = 1       -- 1 = Putih, -1 = Hitam
    local sideDetectSource = "Auto"
    local moveHistory = {}
    local isThinkingNow = false
    local turnStartClock = os.clock()
    local scheduledMoveToken = 0
    local lastExecutedSignature = ""
    local lastExecutedTime = 0

    local lastPlannedMove = nil
    local lastPredictedReply = nil
    local lastEvalScore = 0

    local cachedOrderedCells = {}  -- Index 0..63 -> Frame Cell di ChessUI

    local function getActiveMySide()
        if Config.ForcedSide ~= 0 then
            return Config.ForcedSide
        end
        return detectedMySide
    end

    local function cloneBoard(src)
        local dst = table.create(64)
        for i = 0, 63 do
            dst[i] = src[i] or 0
        end
        return dst
    end

    local function resetBoardState()
        board = cloneBoard(INITIAL_BOARD)
        currentTurn = 1
        table.clear(moveHistory)
        lastPlannedMove = nil
        lastPredictedReply = nil
        lastEvalScore = 0
        lastExecutedSignature = ""
        turnStartClock = os.clock()
    end

    resetBoardState()

    local function applyMoveToBoard(b, mv)
        local piece = b[mv.from] or 0
        b[mv.from] = 0
        local promo = mv.promo or 0
        if math.abs(piece) == 1 then
            local toRow = math.floor(mv.to / 8)
            if (piece == 1 and toRow == 0) or (piece == -1 and toRow == 7) or promo ~= 0 then
                piece = (piece > 0) and 5 or -5
            end
        end
        if math.abs(piece) == 6 and math.abs(mv.to - mv.from) == 2 then
            if mv.to == 62 then b[61] = 4; b[63] = 0
            elseif mv.to == 58 then b[59] = 4; b[56] = 0
            elseif mv.to == 6 then b[5] = -4; b[7] = 0
            elseif mv.to == 2 then b[3] = -4; b[0] = 0
            end
        end
        b[mv.to] = piece
    end

    local FEN_PIECES = {
        P = 1, N = 2, B = 3, R = 4, Q = 5, K = 6,
        p = -1, n = -2, b = -3, r = -4, q = -5, k = -6,
    }

    local function loadFEN(fenStr)
        if type(fenStr) ~= "string" then return false end
        local parts = string.split(fenStr, " ")
        local placement = parts[1]
        if not placement then return false end

        local newB = {}
        for i = 0, 63 do newB[i] = 0 end
        local idx = 0
        for i = 1, #placement do
            local ch = placement:sub(i, i)
            if ch == "/" then
                -- baris berikutnya
            elseif tonumber(ch) then
                idx += tonumber(ch)
            elseif FEN_PIECES[ch] then
                if idx <= 63 then
                    newB[idx] = FEN_PIECES[ch]
                end
                idx += 1
            end
        end
        if idx >= 64 then
            board = newB
            if parts[2] == "b" then
                currentTurn = -1
            elseif parts[2] == "w" then
                currentTurn = 1
            end
            return true
        end
        return false
    end

    -- ======================================================
    -- DETEKSI OTOMATIS WARNA BIDAK KITA (PUTIH / HITAM)
    -- ======================================================
    local function getChessBoardFrame()
        local pGui = player:FindFirstChild("PlayerGui")
        local chessUI = pGui and pGui:FindFirstChild("ChessUI")
        if not chessUI or not chessUI.Enabled then return nil end
        local root = chessUI:FindFirstChild("Root")
        local boardFrame = (root and root:FindFirstChild("Board")) or chessUI:FindFirstChild("Board", true)
        return boardFrame
    end

    local function classifyPieceFromInstance(inst)
        if not inst then return 0 end
        local nameHint = (inst.Name or ""):lower()
        local parentHint = (inst.Parent and inst.Parent.Name or ""):lower()
        local attrType = tostring(inst:GetAttribute("Piece") or inst:GetAttribute("Type") or inst:GetAttribute("Role") or ""):lower()
        local attrColor = tostring(inst:GetAttribute("Color") or inst:GetAttribute("Side") or inst:GetAttribute("Team") or ""):lower()
        local combined = nameHint .. " " .. parentHint .. " " .. attrType .. " " .. attrColor

        local sideSign = 0
        if combined:find("white") or combined:find("putih") or combined:find("^w_") or combined:find("_w") or combined:find("wking") or combined:find("wpawn") then
            sideSign = 1
        elseif combined:find("black") or combined:find("hitam") or combined:find("^b_") or combined:find("_b") or combined:find("bking") or combined:find("bpawn") then
            sideSign = -1
        elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
            local c = inst.ImageColor3
            local lum = (c.R * 0.299) + (c.G * 0.587) + (c.B * 0.114)
            if lum < 0.45 then
                sideSign = -1
            else
                sideSign = 1
            end
        end

        local pieceCode = 1
        if combined:find("king") or combined:find("raja") then
            pieceCode = 6
        elseif combined:find("queen") or combined:find("menteri") or combined:find("ratu") then
            pieceCode = 5
        elseif combined:find("rook") or combined:find("benteng") or combined:find("castle") then
            pieceCode = 4
        elseif combined:find("bishop") or combined:find("gajah") then
            pieceCode = 3
        elseif combined:find("knight") or combined:find("kuda") or combined:find("horse") then
            pieceCode = 2
        elseif combined:find("pawn") or combined:find("pion") then
            pieceCode = 1
        end

        if sideSign == 0 then return 0 end
        return sideSign * pieceCode
    end

    local function autoDetectSideAndSyncBoardFromUI()
        local boardFrame = getChessBoardFrame()
        if not boardFrame then return false end

        local squaresFolder = boardFrame:FindFirstChild("Squares")
        if not squaresFolder then return false end

        local cells = {}
        for _, ch in ipairs(squaresFolder:GetChildren()) do
            if ch:IsA("GuiObject") and ch.AbsoluteSize.X > 8 and ch.AbsoluteSize.Y > 8 then
                table.insert(cells, ch)
            end
        end
        if #cells < 64 then return false end

        -- Urutkan 64 petak berdasarkan posisi layar: Baris Atas->Bawah (Y), Kolom Kiri->Kanan (X)
        table.sort(cells, function(a, b)
            local dy = a.AbsolutePosition.Y - b.AbsolutePosition.Y
            if math.abs(dy) > (a.AbsoluteSize.Y * 0.35) then
                return dy < 0
            end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)

        -- Lapisan 1: Deteksi otomatis warna sisi kita dari label koordinat ("1" vs "8", "a" vs "h")
        if Config.AutoDetectSide and Config.ForcedSide == 0 then
            local yRank1, yRank8 = nil, nil
            local xFileA, xFileH = nil, nil

            for _, desc in ipairs(boardFrame:GetDescendants()) do
                if desc:IsA("TextLabel") and desc.Visible then
                    local txt = (desc.Text or ""):match("^%s*(.-)%s*$"):lower()
                    if txt == "1" then
                        yRank1 = desc.AbsolutePosition.Y
                    elseif txt == "8" then
                        yRank8 = desc.AbsolutePosition.Y
                    elseif txt == "a" then
                        xFileA = desc.AbsolutePosition.X
                    elseif txt == "h" then
                        xFileH = desc.AbsolutePosition.X
                    end
                end
            end

            if yRank1 and yRank8 and math.abs(yRank1 - yRank8) > 25 then
                -- Jika baris "8" lebih bawah (Y lebih besar) dari baris "1", kita bermain sebagai HITAM
                detectedMySide = (yRank8 > yRank1) and -1 or 1
                sideDetectSource = "Koordinat Papan"
            elseif xFileA and xFileH and math.abs(xFileA - xFileH) > 25 then
                -- Jika kolom "h" lebih kiri (X lebih kecil) dari kolom "a", papan dibalik -> HITAM
                detectedMySide = (xFileH < xFileA) and -1 or 1
                sideDetectSource = "Koordinat File"
            end
        end

        -- Petakan visual (row 0..7, col 0..7) ke indeks catur logis (0 = a8 .. 63 = h1)
        table.clear(cachedOrderedCells)
        local mySide = getActiveMySide()

        for vIdx = 1, 64 do
            local cell = cells[vIdx]
            local vRow = math.floor((vIdx - 1) / 8)
            local vCol = (vIdx - 1) % 8
            local logIdx
            if mySide == 1 then
                logIdx = vRow * 8 + vCol
            else
                logIdx = (7 - vRow) * 8 + (7 - vCol)
            end
            cachedOrderedCells[logIdx] = cell
        end

        -- Lapisan 2: Pindai seluruh bidak visual di atas papan & petak kuning (last move highlight)
        local pieceVisuals = {}
        local piecesContainer = boardFrame:FindFirstChild("Pieces") or boardFrame
        for _, desc in ipairs(piecesContainer:GetDescendants()) do
            if desc ~= boardFrame and desc.Parent ~= squaresFolder then
                if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Visible and desc.Image ~= "" then
                    local sz = desc.AbsoluteSize
                    local cellSz = cells[1].AbsoluteSize
                    if sz.X >= cellSz.X * 0.45 and sz.X <= cellSz.X * 1.35 then
                        table.insert(pieceVisuals, desc)
                    end
                end
            end
        end

        -- Cocokkan setiap bidak visual ke petak 0..63 terdekat
        local scannedBoard = {}
        for i = 0, 63 do scannedBoard[i] = 0 end

        local whiteSumY, whiteCount = 0, 0
        local blackSumY, blackCount = 0, 0

        for _, pVis in ipairs(pieceVisuals) do
            local pCenter = pVis.AbsolutePosition + (pVis.AbsoluteSize * 0.5)
            local bestIdx = nil
            local bestDist = math.huge

            for logIdx = 0, 63 do
                local cell = cachedOrderedCells[logIdx]
                if cell then
                    local cCenter = cell.AbsolutePosition + (cell.AbsoluteSize * 0.5)
                    local d = (pCenter - cCenter).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestIdx = logIdx
                    end
                end
            end

            if bestIdx ~= nil and bestDist <= (cells[1].AbsoluteSize.X * 0.65) then
                local pCode = classifyPieceFromInstance(pVis)
                if pCode ~= 0 then
                    scannedBoard[bestIdx] = pCode
                    if pCode > 0 then
                        whiteSumY += pCenter.Y
                        whiteCount += 1
                    else
                        blackSumY += pCenter.Y
                        blackCount += 1
                    end
                end
            end
        end

        -- Jika koordinat teks tidak ditemukan, gunakan posisi vertikal bidak (bidak kita selalu di bawah)
        if Config.AutoDetectSide and Config.ForcedSide == 0 and sideDetectSource == "Auto" then
            if whiteCount > 0 and blackCount > 0 then
                local avgWhiteY = whiteSumY / whiteCount
                local avgBlackY = blackSumY / blackCount
                if math.abs(avgWhiteY - avgBlackY) > 20 then
                    detectedMySide = (avgBlackY > avgWhiteY) and -1 or 1
                    sideDetectSource = "Posisi Bidak"
                end
            end
        end

        -- Deteksi 2 petak kuning (Last-Move Highlight) untuk mengetahui siapa yang baru saja jalan!
        local highlightedIndices = {}
        for logIdx = 0, 63 do
            local cell = cachedOrderedCells[logIdx]
            if cell then
                local bg = cell.BackgroundColor3
                -- Petak kuning highlight memiliki R tinggi, G tinggi, dan B jauh lebih rendah
                local isYellowHighlight = (bg.R > 0.72 and bg.G > 0.68 and bg.B < 0.58)
                local hasHighlightChild = false
                for _, ch in ipairs(cell:GetChildren()) do
                    if ch:IsA("GuiObject") and ch.Visible and ch.BackgroundTransparency < 0.85 then
                        local cbg = ch.BackgroundColor3
                        if cbg.R > 0.72 and cbg.G > 0.68 and cbg.B < 0.58 then
                            hasHighlightChild = true
                            break
                        end
                    end
                end
                if isYellowHighlight or hasHighlightChild then
                    table.insert(highlightedIndices, logIdx)
                end
            end
        end

        -- Jika ditemukan tepat 2 petak kuning (asal & tujuan langkah terakhir):
        if #highlightedIndices == 2 then
            local idxA, idxB = highlightedIndices[1], highlightedIndices[2]
            local pieceA = scannedBoard[idxA] or 0
            local pieceB = scannedBoard[idxB] or 0

            local moveFrom, moveTo, movedPiece = nil, nil, 0
            if pieceA == 0 and pieceB ~= 0 then
                moveFrom, moveTo, movedPiece = idxA, idxB, pieceB
            elseif pieceB == 0 and pieceA ~= 0 then
                moveFrom, moveTo, movedPiece = idxB, idxA, pieceA
            end

            if moveFrom ~= nil and moveTo ~= nil and movedPiece ~= 0 then
                -- Jika papan hasil scan punya semua bidak, sinkronkan jika berbeda dari state lokal
                if (whiteCount + blackCount) >= 4 then
                    -- Perbaiki jenis bidak jika UI hanya membedakan warna
                    if board[moveFrom] ~= 0 and ((board[moveFrom] > 0) == (movedPiece > 0)) then
                        local prevLast = moveHistory[#moveHistory]
                        if not prevLast or prevLast.from ~= moveFrom or prevLast.to ~= moveTo then
                            applyMoveToBoard(board, { from = moveFrom, to = moveTo, promo = 0 })
                            table.insert(moveHistory, { from = moveFrom, to = moveTo, promo = 0 })
                            turnStartClock = os.clock()
                        end
                    end
                end

                -- Karena `movedPiece` baru saja mendarat di `moveTo`, giliran sekarang adalah LAWAN dari `movedPiece`!
                local inferredTurn = (movedPiece > 0) and -1 or 1
                if currentTurn ~= inferredTurn then
                    currentTurn = inferredTurn
                    turnStartClock = os.clock()
                end
            end
        elseif #highlightedIndices == 0 and (whiteCount + blackCount) == 32 then
            -- Papan penuh 32 bidak tanpa highlight = awal pertandingan (giliran Putih)
            if #moveHistory > 0 then
                resetBoardState()
            end
            currentTurn = 1
        end

        return true
    end

    -- ======================================================
    -- VISUAL HIGHLIGHT OVERLAY DI ATAS PAPAN (LANGKAH & PREDIKSI)
    -- ======================================================
    local moveOverlayFrom = Instance.new("Frame")
    moveOverlayFrom.Name = "PK_MoveFrom"
    moveOverlayFrom.BackgroundColor3 = Color3.fromRGB(0, 210, 255)
    moveOverlayFrom.BackgroundTransparency = 0.65
    moveOverlayFrom.BorderSizePixel = 0
    moveOverlayFrom.ZIndex = 20
    moveOverlayFrom.Visible = false
    local strokeFrom = Instance.new("UIStroke", moveOverlayFrom)
    strokeFrom.Color = Color3.fromRGB(0, 235, 255)
    strokeFrom.Thickness = 2

    local moveOverlayTo = Instance.new("Frame")
    moveOverlayTo.Name = "PK_MoveTo"
    moveOverlayTo.BackgroundColor3 = Color3.fromRGB(45, 220, 130)
    moveOverlayTo.BackgroundTransparency = 0.58
    moveOverlayTo.BorderSizePixel = 0
    moveOverlayTo.ZIndex = 20
    moveOverlayTo.Visible = false
    local strokeTo = Instance.new("UIStroke", moveOverlayTo)
    strokeTo.Color = Color3.fromRGB(45, 255, 145)
    strokeTo.Thickness = 2.2

    local replyOverlayTo = Instance.new("Frame")
    replyOverlayTo.Name = "PK_ReplyTo"
    replyOverlayTo.BackgroundColor3 = Color3.fromRGB(255, 145, 0)
    replyOverlayTo.BackgroundTransparency = 0.68
    replyOverlayTo.BorderSizePixel = 0
    replyOverlayTo.ZIndex = 19
    replyOverlayTo.Visible = false
    local strokeReply = Instance.new("UIStroke", replyOverlayTo)
    strokeReply.Color = Color3.fromRGB(255, 175, 40)
    strokeReply.Thickness = 1.8

    local function updateBoardVisualOverlay()
        if not Config.ShowBoardOverlay then
            moveOverlayFrom.Visible = false
            moveOverlayTo.Visible = false
            replyOverlayTo.Visible = false
            return
        end

        local function attachToCell(overlay, sqIdx)
            local cell = (sqIdx ~= nil) and cachedOrderedCells[sqIdx] or nil
            if cell and cell.Parent then
                overlay.Parent = cell
                overlay.Size = UDim2.new(1, 0, 1, 0)
                overlay.Position = UDim2.new(0, 0, 0, 0)
                overlay.Visible = true
            else
                overlay.Visible = false
            end
        end

        if lastPlannedMove then
            attachToCell(moveOverlayFrom, lastPlannedMove.from)
            attachToCell(moveOverlayTo, lastPlannedMove.to)
        else
            moveOverlayFrom.Visible = false
            moveOverlayTo.Visible = false
        end

        if lastPredictedReply then
            attachToCell(replyOverlayTo, lastPredictedReply.to)
        else
            replyOverlayTo.Visible = false
        end
    end

    -- ======================================================
    -- GENERATOR LANGKAH CATUR & ENGINE MINIMAX ALPHA-BETA
    -- ======================================================
    local KNIGHT_OFFSETS = {
        {-2, -1}, {-2, 1}, {-1, -2}, {-1, 2},
        {1, -2},  {1, 2},  {2, -1},  {2, 1}
    }
    local KING_OFFSETS = {
        {-1, -1}, {-1, 0}, {-1, 1},
        {0, -1},           {0, 1},
        {1, -1},  {1, 0},  {1, 1}
    }
    local BISHOP_DIRS = { {-1, -1}, {-1, 1}, {1, -1}, {1, 1} }
    local ROOK_DIRS   = { {-1, 0}, {1, 0}, {0, -1}, {0, 1} }
    local QUEEN_DIRS  = { {-1, -1}, {-1, 1}, {1, -1}, {1, 1}, {-1, 0}, {1, 0}, {0, -1}, {0, 1} }

    local function generatePseudoMoves(b, side)
        local moves = {}
        local forward = (side == 1) and -1 or 1
        local startRow = (side == 1) and 6 or 1
        local promoRow = (side == 1) and 0 or 7

        for idx = 0, 63 do
            local p = b[idx]
            if (side == 1 and p > 0) or (side == -1 and p < 0) then
                local absP = math.abs(p)
                local r = math.floor(idx / 8)
                local c = idx % 8

                if absP == 1 then
                    local r1 = r + forward
                    if r1 >= 0 and r1 <= 7 then
                        local t1 = r1 * 8 + c
                        if b[t1] == 0 then
                            local isPromo = (r1 == promoRow) and PROMO_QUEEN_CODE or 0
                            table.insert(moves, { from = idx, to = t1, promo = isPromo, scoreGuess = isPromo ~= 0 and 850 or 0 })
                            if r == startRow then
                                local r2 = r + forward * 2
                                local t2 = r2 * 8 + c
                                if b[t2] == 0 then
                                    table.insert(moves, { from = idx, to = t2, promo = 0, scoreGuess = 6 })
                                end
                            end
                        end
                        for _, dc in ipairs({ -1, 1 }) do
                            local nc = c + dc
                            if nc >= 0 and nc <= 7 then
                                local tc = r1 * 8 + nc
                                local target = b[tc]
                                if (side == 1 and target < 0) or (side == -1 and target > 0) then
                                    local isPromo = (r1 == promoRow) and PROMO_QUEEN_CODE or 0
                                    local capVal = PIECE_VALUES[math.abs(target)] or 100
                                    table.insert(moves, { from = idx, to = tc, promo = isPromo, scoreGuess = capVal * 10 - 100 })
                                end
                            end
                        end
                    end
                elseif absP == 2 then
                    for _, off in ipairs(KNIGHT_OFFSETS) do
                        local nr, nc = r + off[1], c + off[2]
                        if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
                            local t = nr * 8 + nc
                            local target = b[t]
                            if target == 0 or (side == 1 and target < 0) or (side == -1 and target > 0) then
                                local capVal = target ~= 0 and ((PIECE_VALUES[math.abs(target)] or 0) * 10 - 320) or 0
                                table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = capVal })
                            end
                        end
                    end
                elseif absP == 6 then
                    for _, off in ipairs(KING_OFFSETS) do
                        local nr, nc = r + off[1], c + off[2]
                        if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
                            local t = nr * 8 + nc
                            local target = b[t]
                            if target == 0 or (side == 1 and target < 0) or (side == -1 and target > 0) then
                                local capVal = target ~= 0 and ((PIECE_VALUES[math.abs(target)] or 0) * 10) or -10
                                table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = capVal })
                            end
                        end
                    end
                    if side == 1 and idx == 60 then
                        if b[61] == 0 and b[62] == 0 and b[63] == 4 then
                            table.insert(moves, { from = 60, to = 62, promo = 0, scoreGuess = 45 })
                        end
                        if b[59] == 0 and b[58] == 0 and b[57] == 0 and b[56] == 4 then
                            table.insert(moves, { from = 60, to = 58, promo = 0, scoreGuess = 40 })
                        end
                    elseif side == -1 and idx == 4 then
                        if b[5] == 0 and b[6] == 0 and b[7] == -4 then
                            table.insert(moves, { from = 4, to = 6, promo = 0, scoreGuess = 45 })
                        end
                        if b[3] == 0 and b[2] == 0 and b[1] == 0 and b[0] == -4 then
                            table.insert(moves, { from = 4, to = 2, promo = 0, scoreGuess = 40 })
                        end
                    end
                else
                    local dirs = (absP == 3 and BISHOP_DIRS) or (absP == 4 and ROOK_DIRS) or QUEEN_DIRS
                    local myVal = PIECE_VALUES[absP] or 300
                    for _, d in ipairs(dirs) do
                        local nr, nc = r + d[1], c + d[2]
                        while nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 do
                            local t = nr * 8 + nc
                            local target = b[t]
                            if target == 0 then
                                table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = 0 })
                            else
                                if (side == 1 and target < 0) or (side == -1 and target > 0) then
                                    local capVal = (PIECE_VALUES[math.abs(target)] or 0) * 10 - myVal
                                    table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = capVal })
                                end
                                break
                            end
                            nr += d[1]
                            nc += d[2]
                        end
                    end
                end
            end
        end

        table.sort(moves, function(a, bMove)
            return a.scoreGuess > bMove.scoreGuess
        end)
        return moves
    end

    local function isKingInCheck(b, side)
        local kingPos = nil
        local targetKing = (side == 1) and 6 or -6
        for i = 0, 63 do
            if b[i] == targetKing then
                kingPos = i
                break
            end
        end
        if not kingPos then return true end

        local oppMoves = generatePseudoMoves(b, -side)
        for _, mv in ipairs(oppMoves) do
            if mv.to == kingPos then
                return true
            end
        end
        return false
    end

    local function generateLegalMoves(b, side)
        local pseudo = generatePseudoMoves(b, side)
        local legal = {}
        for _, mv in ipairs(pseudo) do
            local copyB = cloneBoard(b)
            applyMoveToBoard(copyB, mv)
            if not isKingInCheck(copyB, side) then
                table.insert(legal, mv)
            end
        end
        return legal
    end

    local function evaluateBoard(b)
        local score = 0
        for idx = 0, 63 do
            local p = b[idx]
            if p ~= 0 then
                local absP = math.abs(p)
                local mat = PIECE_VALUES[absP] or 0
                local pstTable = PST_MAP[absP]
                local pstIdx = (p > 0) and (idx + 1) or ((7 - math.floor(idx / 8)) * 8 + (idx % 8) + 1)
                local posBonus = pstTable and pstTable[pstIdx] or 0
                if p > 0 then
                    score += (mat + posBonus)
                else
                    score -= (mat + posBonus)
                end
            end
        end
        return score
    end

    local searchDeadline = 0
    local searchAborted = false

    local function alphaBeta(b, depth, alpha, beta, side)
        if os.clock() > searchDeadline then
            searchAborted = true
            return evaluateBoard(b), nil
        end

        if depth <= 0 then
            return evaluateBoard(b), nil
        end

        local moves = generateLegalMoves(b, side)
        if #moves == 0 then
            if isKingInCheck(b, side) then
                return (side == 1) and (-90000 - depth * 100) or (90000 + depth * 100), nil
            end
            return 0, nil
        end

        local bestPv = nil
        if side == 1 then
            local maxEval = -math.huge
            for _, mv in ipairs(moves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local evalScore, childPv = alphaBeta(nextB, depth - 1, alpha, beta, -1)
                if searchAborted then break end
                if evalScore > maxEval then
                    maxEval = evalScore
                    bestPv = { move = mv, reply = childPv and childPv.move or nil }
                end
                if evalScore > alpha then alpha = evalScore end
                if beta <= alpha then break end
            end
            return maxEval, bestPv
        else
            local minEval = math.huge
            for _, mv in ipairs(moves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local evalScore, childPv = alphaBeta(nextB, depth - 1, alpha, beta, 1)
                if searchAborted then break end
                if evalScore < minEval then
                    minEval = evalScore
                    bestPv = { move = mv, reply = childPv and childPv.move or nil }
                end
                if evalScore < beta then beta = evalScore end
                if beta <= alpha then break end
            end
            return minEval, bestPv
        end
    end

    local OPENING_BOOK = {
        ["0_1"] = {
            { from = 52, to = 36, promo = 0, reply = { from = 12, to = 28 } }, -- e4
            { from = 51, to = 35, promo = 0, reply = { from = 11, to = 27 } }, -- d4
            { from = 62, to = 45, promo = 0, reply = { from = 1, to = 18 } },  -- Nf3
        },
        ["1_-1_52_36"] = {
            { from = 12, to = 28, promo = 0, reply = { from = 62, to = 45 } }, -- e5
            { from = 10, to = 26, promo = 0, reply = { from = 62, to = 45 } }, -- c5 (Sicilian)
            { from = 12, to = 20, promo = 0, reply = { from = 51, to = 35 } }, -- e6 (French)
        },
        ["1_-1_51_35"] = {
            { from = 11, to = 27, promo = 0, reply = { from = 50, to = 34 } }, -- d5
            { from = 6, to = 21, promo = 0, reply = { from = 50, to = 34 } },  -- Nf6
        },
    }

    local function computeBestMoveAndPrediction(side)
        local legalMoves = generateLegalMoves(board, side)
        if #legalMoves == 0 then
            return nil, nil, 0
        end

        if Config.UseOpeningBook and #moveHistory <= 1 then
            local key = tostring(#moveHistory) .. "_" .. tostring(side)
            if #moveHistory == 1 then
                local prev = moveHistory[1]
                key = key .. "_" .. tostring(prev.from) .. "_" .. tostring(prev.to)
            end
            local bookChoices = OPENING_BOOK[key]
            if bookChoices and #bookChoices > 0 then
                local pick = bookChoices[math.random(1, #bookChoices)]
                for _, lm in ipairs(legalMoves) do
                    if lm.from == pick.from and lm.to == pick.to then
                        return lm, pick.reply, (side == 1 and 25 or -25)
                    end
                end
            end
        end

        searchDeadline = os.clock() + 0.35
        searchAborted = false

        local bestMove = legalMoves[1]
        local predictedReply = nil
        local bestScore = evaluateBoard(board)

        for d = 1, Config.SearchDepth do
            local score, pv = alphaBeta(board, d, -math.huge, math.huge, side)
            if not searchAborted and pv and pv.move then
                bestMove = pv.move
                predictedReply = pv.reply
                bestScore = score
            else
                break
            end
        end

        return bestMove, predictedReply, bestScore
    end

    -- ======================================================
    -- ANTARMUKA UI KHUSUS DUEL CATUR
    -- ======================================================
    local aiPage = ctx.CreateTab("AI Autoplay", "♟", 1)

    ctx.AddInfoBanner(
        aiPage,
        "Auto-Deteksi Sisi (Putih/Hitam) + Pembaca Papan Live • AI otomatis bermain dan memprediksi balasan lawan.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(aiPage, "Status Pertandingan Live")
    local _, statusBannerLbl = ctx.AddInfoBanner(
        aiPage,
        "Sisi Kita: Mendeteksi... | Giliran: -",
        Theme.Border,
        Theme.TextPrimary
    )

    local _, predictionBannerLbl = ctx.AddInfoBanner(
        aiPage,
        "Langkah Kita: -   |   Prediksi Lawan: -",
        Theme.AccentDark,
        Theme.Warning
    )

    local function refreshStatusUI()
        local mySide = getActiveMySide()
        local mySideText = (mySide == 1) and "PUTIH" or "HITAM"
        local sideModeTag = (Config.ForcedSide ~= 0) and "Manual" or ("Auto: " .. sideDetectSource)
        local turnText = (currentTurn == 1) and "PUTIH" or "HITAM"
        local evalNum = string.format("%+.2f", lastEvalScore / 100)

        if statusBannerLbl and statusBannerLbl.Parent then
            local stateTag = isThinkingNow and " • AI BERPIKIR..." or (Config.AutoplayEnabled and " • AUTOPLAY ON" or " • OFF")
            statusBannerLbl.Text = string.format(
                "Sisi Kita: %s (%s) | Giliran: %s | Eval: %s%s",
                mySideText, sideModeTag, turnText, evalNum, stateTag
            )
        end

        if predictionBannerLbl and predictionBannerLbl.Parent then
            predictionBannerLbl.Text = string.format(
                "Langkah Kita: %s   |   Prediksi Lawan: %s",
                formatMoveStr(lastPlannedMove),
                formatMoveStr(lastPredictedReply)
            )
        end

        updateBoardVisualOverlay()
    end

    ctx.AddSectionHeader(aiPage, "Kontrol AI Autoplay")

    local triggerAutoplayTurn -- forward declaration

    ctx.AddToggle(aiPage, "Aktifkan AI Autoplay", "AI otomatis menggerakkan bidak kita & memprediksi lawan", false, function(s)
        Config.AutoplayEnabled = s
        autoDetectSideAndSyncBoardFromUI()
        refreshStatusUI()
        if s then
            triggerAutoplayTurn()
        else
            scheduledMoveToken += 1
            isThinkingNow = false
            refreshStatusUI()
        end
    end)

    ctx.AddToggle(aiPage, "Auto-Deteksi Bidak Kita (Putih/Hitam)", "Otomatis mengenali warna bidak kita dari papan & server", true, function(s)
        Config.AutoDetectSide = s
        if s then
            Config.ForcedSide = 0
            sideDetectSource = "Auto"
            autoDetectSideAndSyncBoardFromUI()
        end
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddToggle(aiPage, "Sorotan Petak di Papan", "Tampilkan kotak biru/hijau (kita) & orange (prediksi lawan)", true, function(s)
        Config.ShowBoardOverlay = s
        updateBoardVisualOverlay()
    end)

    ctx.AddSlider(aiPage, "Kedalaman Prediksi AI (Depth)", 1, 4, 3, "PLY", function(v)
        Config.SearchDepth = v
    end)

    ctx.AddSlider(aiPage, "Jeda Minimal Berpikir", 0.4, 3.0, 0.9, "DTK", function(v)
        Config.MinThinkDelay = v
        if Config.MaxThinkDelay < v then
            Config.MaxThinkDelay = v
        end
    end)

    ctx.AddSlider(aiPage, "Jeda Maksimal Berpikir", 0.8, 5.0, 2.1, "DTK", function(v)
        Config.MaxThinkDelay = math.max(v, Config.MinThinkDelay)
    end)

    ctx.AddToggle(aiPage, "Gunakan Buku Pembukaan", "Langkah pembukaan catur standar pada awal pertandingan", true, function(s)
        Config.UseOpeningBook = s
    end)

    -- ======================================================
    -- EKSEKUTOR LANGKAH (REMOTE + FALLBACK UI CLICK)
    -- ======================================================
    local function triggerCellClickFallback(sqIdx)
        local cell = cachedOrderedCells[sqIdx]
        if not cell or not cell.Parent then return end
        local btn = cell:IsA("GuiButton") and cell or cell:FindFirstChildWhichIsA("GuiButton", true)
        if btn and type(firesignal) == "function" then
            pcall(firesignal, btn.MouseButton1Down)
            pcall(firesignal, btn.Activated)
            pcall(firesignal, btn.MouseButton1Up)
        end
    end

    local function executeMoveToServer(mv, thinkSeconds)
        if not mv then return end
        local sig = tostring(#moveHistory) .. "_" .. tostring(mv.from) .. "_" .. tostring(mv.to)
        if sig == lastExecutedSignature and (os.clock() - lastExecutedTime) < 1.2 then
            return
        end
        lastExecutedSignature = sig
        lastExecutedTime = os.clock()

        if actionRemote then
            pcall(function()
                actionRemote:FireServer("move", {
                    from = mv.from,
                    to = mv.to,
                    promo = mv.promo or 0,
                    think = thinkSeconds,
                })
            end)
        end

        applyMoveToBoard(board, mv)
        table.insert(moveHistory, mv)
        currentTurn = -currentTurn
        turnStartClock = os.clock()

        -- Watchdog: jika setelah 0.45 detik UI belum merespons remote, bantu dengan klik UI sel asal & tujuan
        task.delay(0.45, function()
            local cellFrom = cachedOrderedCells[mv.from]
            if cellFrom and cellFrom.Parent then
                local bg = cellFrom.BackgroundColor3
                local alreadyHighlighted = (bg.R > 0.72 and bg.G > 0.68 and bg.B < 0.58)
                if not alreadyHighlighted then
                    triggerCellClickFallback(mv.from)
                    task.delay(0.12, function()
                        triggerCellClickFallback(mv.to)
                    end)
                end
            end
        end)
    end

    ctx.AddSectionHeader(aiPage, "Kontrol Manual & Papan")

    ctx.AddActionButton(aiPage, "Jalan 1 Langkah AI Sekarang", "Sinkronkan papan & jalankan 1 langkah terbaik saat ini", "JALAN", Theme.Success, function()
        autoDetectSideAndSyncBoardFromUI()
        local mySide = getActiveMySide()
        currentTurn = mySide
        local bestMv, replyMv, evalSc = computeBestMoveAndPrediction(mySide)
        lastPlannedMove = bestMv
        lastPredictedReply = replyMv
        lastEvalScore = evalSc
        refreshStatusUI()

        if bestMv then
            local thinkSec = math.max(0.65, os.clock() - turnStartClock)
            executeMoveToServer(bestMv, thinkSec)
            refreshStatusUI()
        end
    end)

    ctx.AddActionButton(aiPage, "Ganti Sisi Manual (Putih / Hitam)", "Override manual jika ingin menukar sisi Putih/Hitam", "GANTI", Theme.AccentDark, function()
        local nextSide = (getActiveMySide() == 1) and -1 or 1
        Config.ForcedSide = nextSide
        detectedMySide = nextSide
        sideDetectSource = "Manual"
        autoDetectSideAndSyncBoardFromUI()
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddActionButton(aiPage, "Sinkron & Reset Papan", "Baca ulang posisi bidak dari papan saat ini", "SYNC", Theme.Warning, function()
        resetBoardState()
        autoDetectSideAndSyncBoardFromUI()
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    triggerAutoplayTurn = function()
        if not Config.AutoplayEnabled then return end
        autoDetectSideAndSyncBoardFromUI()

        local mySide = getActiveMySide()
        if currentTurn ~= mySide then
            refreshStatusUI()
            return
        end

        if isThinkingNow then
            return
        end

        scheduledMoveToken += 1
        local myToken = scheduledMoveToken
        isThinkingNow = true
        refreshStatusUI()

        task.spawn(function()
            local computeStart = os.clock()
            local bestMv, replyMv, evalSc = computeBestMoveAndPrediction(mySide)
            lastPlannedMove = bestMv
            lastPredictedReply = replyMv
            lastEvalScore = evalSc
            refreshStatusUI()

            if not bestMv then
                isThinkingNow = false
                refreshStatusUI()
                return
            end

            local targetDelay = Config.MinThinkDelay + math.random() * math.max(0.1, Config.MaxThinkDelay - Config.MinThinkDelay)
            local elapsedCompute = os.clock() - computeStart
            local remainingWait = math.max(0.15, targetDelay - elapsedCompute)

            task.wait(remainingWait)

            if myToken ~= scheduledMoveToken or not Config.AutoplayEnabled then
                isThinkingNow = false
                refreshStatusUI()
                return
            end

            autoDetectSideAndSyncBoardFromUI()
            local activeSideNow = getActiveMySide()
            if currentTurn == activeSideNow then
                local totalThinkTime = math.max(0.55, (os.clock() - turnStartClock) + (math.random() * 0.12))
                executeMoveToServer(bestMv, totalThinkTime)
            end

            isThinkingNow = false
            refreshStatusUI()
        end)
    end

    -- ======================================================
    -- SINKRONISASI REAL-TIME REMOTE UPDATE & POLLING PAPAN
    -- ======================================================
    local function extractSideFromPlayerValue(val)
        if val == player or val == player.UserId or val == player.Name or val == player.DisplayName then
            return true
        end
        if type(val) == "table" then
            if val.UserId == player.UserId or val.id == player.UserId or val.userId == player.UserId or val.Name == player.Name or val.name == player.Name then
                return true
            end
        end
        return false
    end

    local function syncFromServerPayload(...)
        local args = { ... }
        for _, arg in ipairs(args) do
            if type(arg) == "string" then
                local low = arg:lower()
                if low:find("start") or low:find("init") or low:find("reset") or low:find("new") then
                    resetBoardState()
                elseif low:find("/") and low:find(" ") then
                    loadFEN(arg)
                end
            elseif type(arg) == "table" then
                if Config.AutoDetectSide and Config.ForcedSide == 0 then
                    if extractSideFromPlayerValue(arg.white) or extractSideFromPlayerValue(arg.White) or extractSideFromPlayerValue(arg.w) then
                        detectedMySide = 1
                        sideDetectSource = "Server"
                    elseif extractSideFromPlayerValue(arg.black) or extractSideFromPlayerValue(arg.Black) or extractSideFromPlayerValue(arg.b) then
                        detectedMySide = -1
                        sideDetectSource = "Server"
                    elseif type(arg.color) == "string" or type(arg.side) == "string" then
                        local cStr = tostring(arg.color or arg.side):lower()
                        if cStr:sub(1, 1) == "b" or cStr == "black" or cStr == "hitam" then
                            detectedMySide = -1
                            sideDetectSource = "Server"
                        elseif cStr:sub(1, 1) == "w" or cStr == "white" or cStr == "putih" then
                            detectedMySide = 1
                            sideDetectSource = "Server"
                        end
                    end
                end

                if type(arg.fen) == "string" then
                    loadFEN(arg.fen)
                end

                local rawBoard = arg.board or arg.Board or arg.squares or arg.grid
                if type(rawBoard) == "table" then
                    if rawBoard[0] ~= nil and rawBoard[63] ~= nil then
                        for i = 0, 63 do
                            if type(rawBoard[i]) == "number" then board[i] = rawBoard[i] end
                        end
                    elseif rawBoard[1] ~= nil and rawBoard[64] ~= nil then
                        for i = 0, 63 do
                            if type(rawBoard[i + 1]) == "number" then board[i] = rawBoard[i + 1] end
                        end
                    end
                end

                local mvObj = (type(arg.move) == "table" and arg.move) or (type(arg.lastMove) == "table" and arg.lastMove) or arg
                local fIdx = mvObj.from or mvObj.src or mvObj.startSquare
                local tIdx = mvObj.to or mvObj.dst or mvObj.endSquare
                if type(fIdx) == "number" and type(tIdx) == "number" and fIdx >= 0 and fIdx <= 63 and tIdx >= 0 and tIdx <= 63 then
                    local lastMv = moveHistory[#moveHistory]
                    if not lastMv or lastMv.from ~= fIdx or lastMv.to ~= tIdx then
                        local mv = { from = fIdx, to = tIdx, promo = mvObj.promo or 0 }
                        applyMoveToBoard(board, mv)
                        table.insert(moveHistory, mv)
                        local movedP = board[mv.to] or 0
                        currentTurn = (movedP ~= 0) and ((movedP > 0) and -1 or 1) or (-currentTurn)
                        turnStartClock = os.clock()
                    end
                end

                if type(arg.turn) == "string" then
                    currentTurn = (arg.turn:lower():sub(1, 1) == "b") and -1 or 1
                elseif type(arg.turn) == "number" then
                    currentTurn = (arg.turn == -1 or arg.turn == 2) and -1 or 1
                end
            end
        end

        autoDetectSideAndSyncBoardFromUI()
        refreshStatusUI()

        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end

    if updateRemote and updateRemote:IsA("RemoteEvent") then
        ctx.TrackConnection(updateRemote.OnClientEvent:Connect(function(...)
            syncFromServerPayload(...)
        end))
    end

    -- Polling ringan setiap 0.35 detik untuk membaca petak kuning (last move) & memicu giliran AI secara otomatis
    local boardPollAcc = 0
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        boardPollAcc += dt
        if boardPollAcc < 0.35 then return end
        boardPollAcc = 0

        local prevTurn = currentTurn
        local prevSide = detectedMySide
        local okBoard = autoDetectSideAndSyncBoardFromUI()

        if okBoard and (currentTurn ~= prevTurn or detectedMySide ~= prevSide) then
            refreshStatusUI()
        end

        if Config.AutoplayEnabled and not isThinkingNow then
            local mySide = getActiveMySide()
            if currentTurn == mySide then
                triggerAutoplayTurn()
            end
        end
    end))

    -- Jalankan deteksi awal segera saat modul dibuka
    autoDetectSideAndSyncBoardFromUI()
    refreshStatusUI()

    if type(ctx.RegisterCleanup) == "function" then
        ctx.RegisterCleanup(function()
            Config.AutoplayEnabled = false
            scheduledMoveToken += 1
            isThinkingNow = false
            if moveOverlayFrom then moveOverlayFrom:Destroy() end
            if moveOverlayTo then moveOverlayTo:Destroy() end
            if replyOverlayTo then replyOverlayTo:Destroy() end
        end)
    end
end
