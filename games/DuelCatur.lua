--[[
    ==========================================================
    MODUL GAME: DUEL CATUR (STRATEGIC AI AUTOPLAY)
    File      : games/DuelCatur.lua
    PlaceId   : 89083628291452 (GameId: 10773277140)
    Fitur     :
      1. Auto-Deteksi Sisi Kita (Putih / Hitam) Otomatis
      2. Live Board Sync (SAN Move List Replay + Last-Move Yellow Square)
      3. Strategic AI Engine (Minimax + Alpha-Beta + Quiescence +
         Penguasaan Pusat, Perkembangan Perwira & Keamanan Raja)
      4. Sorotan Arah Langkah Strategi AI & Eksekutor Humanizer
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
        MinThinkDelay = 0.8,
        MaxThinkDelay = 1.9,
        UseOpeningBook = true,
        ShowBoardOverlay = true,
        AutoDetectSide = true,
        ForcedSide = 0, -- 0 = Auto-Deteksi, 1 = Putih, -1 = Hitam
    }

    -- ======================================================
    -- KONSTANTA PAPAN 0..63 & TABEL EVALUASI STRATEGIS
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
        [2] = 325,
        [3] = 340,
        [4] = 510,
        [5] = 940,
        [6] = 20000,
    }

    local PST_PAWN = {
         0,  0,  0,  0,  0,  0,  0,  0,
        55, 55, 55, 55, 55, 55, 55, 55,
        12, 12, 22, 32, 32, 22, 12, 12,
         6,  6, 12, 28, 28, 12,  6,  6,
         0,  0,  4, 24, 24,  4,  0,  0,
         5, -4,-10,  0,  0,-10, -4,  5,
         5, 10, 10,-22,-22, 10, 10,  5,
         0,  0,  0,  0,  0,  0,  0,  0,
    }

    local PST_KNIGHT = {
        -50,-40,-30,-30,-30,-30,-40,-50,
        -40,-20,  0,  5,  5,  0,-20,-40,
        -30,  5, 14, 18, 18, 14,  5,-30,
        -30,  5, 18, 24, 24, 18,  5,-30,
        -30,  5, 18, 24, 24, 18,  5,-30,
        -30,  5, 12, 16, 16, 12,  5,-30,
        -40,-20,  0,  5,  5,  0,-20,-40,
        -50,-40,-30,-30,-30,-30,-40,-50,
    }

    local PST_BISHOP = {
        -20,-10,-10,-10,-10,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  8, 12, 12,  8,  0,-10,
        -10,  6,  8, 14, 14,  8,  6,-10,
        -10,  0, 12, 14, 14, 12,  0,-10,
        -10, 10, 12, 12, 12, 12, 10,-10,
        -10,  6,  0,  0,  0,  0,  6,-10,
        -20,-10,-10,-10,-10,-10,-10,-20,
    }

    local PST_ROOK = {
         0,  0,  0,  0,  0,  0,  0,  0,
         6, 12, 12, 12, 12, 12, 12,  6,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
        -5,  0,  0,  0,  0,  0,  0, -5,
         0,  0,  0,  8,  8,  0,  0,  0,
    }

    local PST_QUEEN = {
        -20,-10,-10, -5, -5,-10,-10,-20,
        -10,  0,  0,  0,  0,  0,  0,-10,
        -10,  0,  6,  6,  6,  6,  0,-10,
         -5,  0,  6,  8,  8,  6,  0, -5,
          0,  0,  6,  8,  8,  6,  0, -5,
        -10,  6,  6,  6,  6,  6,  0,-10,
        -10,  0,  6,  0,  0,  0,  0,-10,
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
         20, 35, 15,  0,  0, 12, 35, 20,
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
    local FILE_TO_COL = { a = 0, b = 1, c = 2, d = 3, e = 4, f = 5, g = 6, h = 7 }

    local function idxToAlgebraic(idx)
        if type(idx) ~= "number" or idx < 0 or idx > 63 then
            return "??"
        end
        local r = math.floor(idx / 8)
        local c = idx % 8
        return FILES[c + 1] .. tostring(8 - r)
    end

    local function algebraicToIdx(sqStr)
        if type(sqStr) ~= "string" or #sqStr < 2 then return nil end
        local f = sqStr:sub(1, 1):lower()
        local rNum = tonumber(sqStr:sub(2, 2))
        local col = FILE_TO_COL[f]
        if col == nil or not rNum or rNum < 1 or rNum > 8 then return nil end
        return (8 - rNum) * 8 + col
    end

    local function formatMoveStr(mv)
        if not mv then return "-" end
        return idxToAlgebraic(mv.from) .. " → " .. idxToAlgebraic(mv.to)
    end

    -- ======================================================
    -- STATE PERTANDINGAN & SINKRONISASI PAPAN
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
    local lastBoardHash = ""
    local lastYellowPairKey = ""
    local lastSanSignature = ""

    local lastPlannedMove = nil
    local lastEvalScore = 0
    local lastStrategyLabel = "Menunggu giliran..."

    local cachedOrderedCells = {}  -- Index 0..63 -> Frame Cell di ChessUI
    local imageAssetToPiece = {}   -- ["rbxassetid://..."] = -6..+6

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

    local function computeBoardHash(b)
        local parts = table.create(64)
        for i = 0, 63 do
            parts[i + 1] = tostring(b[i] or 0)
        end
        return table.concat(parts, ",")
    end

    local function resetBoardState()
        board = cloneBoard(INITIAL_BOARD)
        currentTurn = 1
        table.clear(moveHistory)
        lastPlannedMove = nil
        lastEvalScore = 0
        lastExecutedSignature = ""
        lastYellowPairKey = ""
        lastSanSignature = ""
        lastBoardHash = computeBoardHash(board)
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
        -- Rokade otomatis
        if math.abs(piece) == 6 and math.abs(mv.to - mv.from) == 2 then
            if mv.to == 62 then b[61] = 4; b[63] = 0
            elseif mv.to == 58 then b[59] = 4; b[56] = 0
            elseif mv.to == 6 then b[5] = -4; b[7] = 0
            elseif mv.to == 2 then b[3] = -4; b[0] = 0
            end
        end
        -- En Passant
        if math.abs(piece) == 1 and (mv.from % 8) ~= (mv.to % 8) and b[mv.to] == 0 then
            local epSq = (piece == 1) and (mv.to + 8) or (mv.to - 8)
            if epSq >= 0 and epSq <= 63 and math.abs(b[epSq] or 0) == 1 then
                b[epSq] = 0
            end
        end
        b[mv.to] = piece
    end

    -- ======================================================
    -- GENERATOR LANGKAH & ENGINE STRATEGIS (MINIMAX + ALPHA-BETA)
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

    local function generatePseudoMoves(b, side, capturesOnly)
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
                        if not capturesOnly then
                            local t1 = r1 * 8 + c
                            if b[t1] == 0 then
                                local isPromo = (r1 == promoRow) and PROMO_QUEEN_CODE or 0
                                table.insert(moves, { from = idx, to = t1, promo = isPromo, scoreGuess = isPromo ~= 0 and 880 or 0 })
                                if r == startRow then
                                    local r2 = r + forward * 2
                                    local t2 = r2 * 8 + c
                                    if b[t2] == 0 then
                                        table.insert(moves, { from = idx, to = t2, promo = 0, scoreGuess = 8 })
                                    end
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
                            local isEnemy = (side == 1 and target < 0) or (side == -1 and target > 0)
                            if isEnemy or (not capturesOnly and target == 0) then
                                local capVal = isEnemy and ((PIECE_VALUES[math.abs(target)] or 0) * 10 - 325) or 0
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
                            local isEnemy = (side == 1 and target < 0) or (side == -1 and target > 0)
                            if isEnemy or (not capturesOnly and target == 0) then
                                local capVal = isEnemy and ((PIECE_VALUES[math.abs(target)] or 0) * 10) or -12
                                table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = capVal })
                            end
                        end
                    end
                    if not capturesOnly then
                        if side == 1 and idx == 60 then
                            if b[61] == 0 and b[62] == 0 and b[63] == 4 then
                                table.insert(moves, { from = 60, to = 62, promo = 0, scoreGuess = 55 })
                            end
                            if b[59] == 0 and b[58] == 0 and b[57] == 0 and b[56] == 4 then
                                table.insert(moves, { from = 60, to = 58, promo = 0, scoreGuess = 48 })
                            end
                        elseif side == -1 and idx == 4 then
                            if b[5] == 0 and b[6] == 0 and b[7] == -4 then
                                table.insert(moves, { from = 4, to = 6, promo = 0, scoreGuess = 55 })
                            end
                            if b[3] == 0 and b[2] == 0 and b[1] == 0 and b[0] == -4 then
                                table.insert(moves, { from = 4, to = 2, promo = 0, scoreGuess = 48 })
                            end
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
                                if not capturesOnly then
                                    table.insert(moves, { from = idx, to = t, promo = 0, scoreGuess = 0 })
                                end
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

        local oppMoves = generatePseudoMoves(b, -side, true)
        for _, mv in ipairs(oppMoves) do
            if mv.to == kingPos then
                return true
            end
        end
        return false
    end

    local function generateLegalMoves(b, side, capturesOnly)
        local pseudo = generatePseudoMoves(b, side, capturesOnly)
        local legal = {}
        for _, mv in ipairs(pseudo) do
            if math.abs(b[mv.from] or 0) == 6 and math.abs(mv.to - mv.from) == 2 then
                if isKingInCheck(b, side) then
                    continue
                end
            end
            local copyB = cloneBoard(b)
            applyMoveToBoard(copyB, mv)
            if not isKingInCheck(copyB, side) then
                table.insert(legal, mv)
            end
        end
        return legal
    end

    -- Evaluasi Posisi Strategis (Material + Posisi + Kontrol Pusat + Pasangan Gajah)
    local CENTER_SQUARES = { [27] = 14, [28] = 14, [35] = 14, [36] = 14 }
    local function evaluateBoardStrategic(b)
        local score = 0
        local whiteBishops, blackBishops = 0, 0

        for idx = 0, 63 do
            local p = b[idx]
            if p ~= 0 then
                local absP = math.abs(p)
                local mat = PIECE_VALUES[absP] or 0
                local pstTable = PST_MAP[absP]
                local pstIdx = (p > 0) and (idx + 1) or ((7 - math.floor(idx / 8)) * 8 + (idx % 8) + 1)
                local posBonus = pstTable and pstTable[pstIdx] or 0
                local centerBonus = CENTER_SQUARES[idx] or 0

                if absP == 3 then
                    if p > 0 then whiteBishops += 1 else blackBishops += 1 end
                end

                if p > 0 then
                    score += (mat + posBonus + centerBonus)
                else
                    score -= (mat + posBonus + centerBonus)
                end
            end
        end

        if whiteBishops >= 2 then score += 28 end
        if blackBishops >= 2 then score -= 28 end

        return score
    end

    local searchDeadline = 0
    local searchAborted = false

    local function quiescence(b, alpha, beta, side, qDepth)
        local standPat = evaluateBoardStrategic(b)
        if qDepth <= 0 or os.clock() > searchDeadline then
            return standPat
        end

        if side == 1 then
            if standPat >= beta then return beta end
            if standPat > alpha then alpha = standPat end
            local capMoves = generateLegalMoves(b, 1, true)
            for _, mv in ipairs(capMoves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local score = quiescence(nextB, alpha, beta, -1, qDepth - 1)
                if score >= beta then return beta end
                if score > alpha then alpha = score end
            end
            return alpha
        else
            if standPat <= alpha then return alpha end
            if standPat < beta then beta = standPat end
            local capMoves = generateLegalMoves(b, -1, true)
            for _, mv in ipairs(capMoves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local score = quiescence(nextB, alpha, beta, 1, qDepth - 1)
                if score <= alpha then return alpha end
                if score < beta then beta = score end
            end
            return beta
        end
    end

    local function alphaBeta(b, depth, alpha, beta, side)
        if os.clock() > searchDeadline then
            searchAborted = true
            return evaluateBoardStrategic(b), nil
        end

        if depth <= 0 then
            return quiescence(b, alpha, beta, side, 3), nil
        end

        local moves = generateLegalMoves(b, side, false)
        if #moves == 0 then
            if isKingInCheck(b, side) then
                return (side == 1) and (-90000 - depth * 100) or (90000 + depth * 100), nil
            end
            return 0, nil
        end

        local bestMove = moves[1]
        if side == 1 then
            local maxEval = -math.huge
            for _, mv in ipairs(moves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local evalScore = alphaBeta(nextB, depth - 1, alpha, beta, -1)
                if searchAborted then break end
                if evalScore > maxEval then
                    maxEval = evalScore
                    bestMove = mv
                end
                if evalScore > alpha then alpha = evalScore end
                if beta <= alpha then break end
            end
            return maxEval, bestMove
        else
            local minEval = math.huge
            for _, mv in ipairs(moves) do
                local nextB = cloneBoard(b)
                applyMoveToBoard(nextB, mv)
                local evalScore = alphaBeta(nextB, depth - 1, alpha, beta, 1)
                if searchAborted then break end
                if evalScore < minEval then
                    minEval = evalScore
                    bestMove = mv
                end
                if evalScore < beta then beta = evalScore end
                if beta <= alpha then break end
            end
            return minEval, bestMove
        end
    end

    local function isInitialBoardPosition(b)
        for i = 0, 63 do
            if (b[i] or 0) ~= (INITIAL_BOARD[i] or 0) then
                return false
            end
        end
        return true
    end

    local OPENING_MOVES_WHITE = {
        { from = 52, to = 36, promo = 0, desc = "Kontrol Pusat (e4)" },
        { from = 51, to = 35, promo = 0, desc = "Kontrol Pusat (d4)" },
        { from = 62, to = 45, promo = 0, desc = "Pengembangan Kuda (Nf3)" },
    }

    local function describeMoveStrategy(b, mv, side)
        if not mv then return "Menunggu giliran..." end
        local targetP = b[mv.to] or 0
        local copyB = cloneBoard(b)
        applyMoveToBoard(copyB, mv)
        if isKingInCheck(copyB, -side) then
            return "Serangan Skak!"
        elseif targetP ~= 0 then
            return "Eksekusi Tangkapan Bidak"
        elseif math.abs(b[mv.from] or 0) == 6 and math.abs(mv.to - mv.from) == 2 then
            return "Rokade Keamanan Raja"
        elseif CENTER_SQUARES[mv.to] then
            return "Dominasi Petak Tengah"
        end
        return "Manuver Posisi Strategis"
    end

    local function computeStrategicMove(side)
        local legalMoves = generateLegalMoves(board, side, false)
        if #legalMoves == 0 then
            return nil, 0, "Tidak ada langkah legal"
        end

        if Config.UseOpeningBook and side == 1 and isInitialBoardPosition(board) then
            local pick = OPENING_MOVES_WHITE[math.random(1, #OPENING_MOVES_WHITE)]
            for _, lm in ipairs(legalMoves) do
                if lm.from == pick.from and lm.to == pick.to then
                    return lm, 25, pick.desc
                end
            end
        end

        searchDeadline = os.clock() + 0.45
        searchAborted = false

        local targetDepth = math.clamp(math.floor((Config.SearchDepth or 3) + 0.5), 1, 4)
        local chosenMove = legalMoves[1]
        local chosenScore = evaluateBoardStrategic(board)

        for d = 1, targetDepth do
            local score, mv = alphaBeta(board, d, -math.huge, math.huge, side)
            if not searchAborted and mv then
                chosenMove = mv
                chosenScore = score
            else
                break
            end
        end

        local stratText = describeMoveStrategy(board, chosenMove, side)
        return chosenMove, chosenScore, stratText
    end

    -- ======================================================
    -- EKSTRAKSI ASET BIDAK & REPLAY DAFTAR LANGKAH (SAN UI)
    -- ======================================================
    local function parsePieceCodeFromKey(keyStr)
        local k = tostring(keyStr or ""):lower()
        local side = 0
        if k:find("white") or k:find("putih") or k:match("^w[pnbrqk]$") or k:find("_w") or k:find("w_") then
            side = 1
        elseif k:find("black") or k:find("hitam") or k:match("^b[pnbrqk]$") or k:find("_b") or k:find("b_") then
            side = -1
        end
        if side == 0 then return 0 end

        local pType = 0
        if k:find("king") or k:match("^[wb]k$") then pType = 6
        elseif k:find("queen") or k:match("^[wb]q$") then pType = 5
        elseif k:find("rook") or k:match("^[wb]r$") then pType = 4
        elseif k:find("bishop") or k:match("^[wb]b$") then pType = 3
        elseif k:find("knight") or k:match("^[wb]n$") then pType = 2
        elseif k:find("pawn") or k:match("^[wb]p$") then pType = 1
        end
        return side * pType
    end

    local function scanTableForPieceAssets(tbl, pathPrefix, visited)
        if type(tbl) ~= "table" or visited[tbl] then return end
        visited[tbl] = true
        for k, v in pairs(tbl) do
            local nextPath = pathPrefix .. "_" .. tostring(k)
            if type(v) == "string" and (v:find("rbxassetid://", 1, true) or v:find("rbxasset://", 1, true) or v:find("http", 1, true)) then
                local code = parsePieceCodeFromKey(nextPath)
                if code ~= 0 then imageAssetToPiece[v] = code end
            elseif type(v) == "number" and v > 100000 then
                local code = parsePieceCodeFromKey(nextPath)
                if code ~= 0 then imageAssetToPiece["rbxassetid://" .. tostring(v)] = code end
            elseif type(v) == "table" then
                scanTableForPieceAssets(v, nextPath, visited)
            end
        end
    end

    pcall(function()
        if chessFolder then
            for _, modName in ipairs({ "Theme", "Cosmetics", "Pieces" }) do
                local mod = chessFolder:FindFirstChild(modName)
                if mod and mod:IsA("ModuleScript") then
                    local okReq, res = pcall(require, mod)
                    if okReq and type(res) == "table" then
                        scanTableForPieceAssets(res, modName, {})
                    end
                end
            end
        end
    end)

    -- Parser Notasi Langkah Catur (SAN) untuk sinkronisasi tengah permainan
    local SAN_LETTER_TO_TYPE = { N = 2, B = 3, R = 4, Q = 5, K = 6 }

    local function findMatchingSanMove(simBoard, simTurn, rawToken, iconPieceType, liveOccupied)
        local tok = (rawToken or ""):gsub("[+#!?]", ""):match("^%s*(.-)%s*$")
        if tok == "" then return nil end

        local legal = generateLegalMoves(simBoard, simTurn, false)
        if #legal == 0 then return nil end

        -- Rokade (O-O atau O-O-O)
        if tok == "O-O" or tok == "0-0" then
            local targetTo = (simTurn == 1) and 62 or 6
            for _, mv in ipairs(legal) do
                if math.abs(simBoard[mv.from] or 0) == 6 and mv.to == targetTo then
                    return mv
                end
            end
            return nil
        elseif tok == "O-O-O" or tok == "0-0-0" then
            local targetTo = (simTurn == 1) and 58 or 2
            for _, mv in ipairs(legal) do
                if math.abs(simBoard[mv.from] or 0) == 6 and mv.to == targetTo then
                    return mv
                end
            end
            return nil
        end

        -- Promosi pion (=Q, =R, =B, =N)
        local promoType = 0
        local promoMatch = tok:match("=([QRBNqrbn])")
        if promoMatch then
            promoType = SAN_LETTER_TO_TYPE[promoMatch:upper()] or 5
            tok = tok:gsub("=[QRBNqrbn]", "")
        end

        -- Petak tujuan (2 karakter terakhir, contoh: "e4", "g7", "c3")
        local destStr = tok:sub(-2)
        local destIdx = algebraicToIdx(destStr)
        if destIdx == nil then return nil end

        local prefix = tok:sub(1, -3):gsub("x", "")
        local desiredType = iconPieceType or 0
        local disambigFile = nil
        local disambigRank = nil

        if #prefix >= 1 then
            local firstChar = prefix:sub(1, 1)
            if SAN_LETTER_TO_TYPE[firstChar] then
                desiredType = SAN_LETTER_TO_TYPE[firstChar]
                prefix = prefix:sub(2)
            elseif desiredType == 0 and firstChar:match("[a-h]") then
                desiredType = 1 -- Pion
            end
        end

        for i = 1, #prefix do
            local ch = prefix:sub(i, i)
            if ch:match("[a-h]") then
                disambigFile = FILE_TO_COL[ch]
            elseif ch:match("[1-8]") then
                disambigRank = 8 - tonumber(ch)
            end
        end

        local candidates = {}
        for _, mv in ipairs(legal) do
            if mv.to == destIdx then
                local pType = math.abs(simBoard[mv.from] or 0)
                local fCol = mv.from % 8
                local fRow = math.floor(mv.from / 8)
                local okType = (desiredType == 0) or (pType == desiredType)
                local okFile = (disambigFile == nil) or (fCol == disambigFile)
                local okRank = (disambigRank == nil) or (fRow == disambigRank)
                if okType and okFile and okRank then
                    table.insert(candidates, mv)
                end
            end
        end

        if #candidates == 1 then
            local chosen = candidates[1]
            if promoType ~= 0 then chosen.promo = PROMO_QUEEN_CODE end
            return chosen
        elseif #candidates > 1 then
            -- Jika tanpa prefix huruf (karena ikon gambar), prioritaskan pion terlebih dahulu jika makan atau maju lurus, atau cek petak kosong di papan live
            for _, mv in ipairs(candidates) do
                if liveOccupied and liveOccupied[mv.from] == false then
                    return mv
                end
            end
            for _, mv in ipairs(candidates) do
                if math.abs(simBoard[mv.from] or 0) == 1 then
                    return mv
                end
            end
            return candidates[1]
        end

        return nil
    end

    local function syncFromSanMoveListInUI(chessUI, liveOccupied, cellImageMap)
        if not chessUI then return false end

        local sanEntries = {}
        for _, desc in ipairs(chessUI:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Visible then
                local txt = (desc.Text or ""):match("^%s*(.-)%s*$")
                -- Cocokkan notasi catur valid (contoh: "e4", "Nf3", "Bxc3+", "xg7+", "O-O", "e8=Q")
                if txt:match("^[NBRQK]?[a-h]?[1-8]?x?[a-h][1-8][=]?[QRBN]?[+#!?]*$")
                    or txt:match("^O%-O%-?O?[+#!?]*$")
                    or txt:match("^0%-0%-?0?[+#!?]*$") then
                    -- Abaikan label koordinat tunggal "a".."h"
                    if #txt >= 2 then
                        local iconType = 0
                        if desc.Parent then
                            for _, sib in ipairs(desc.Parent:GetChildren()) do
                                if (sib:IsA("ImageLabel") or sib:IsA("ImageButton")) and sib.Visible and sib.Image ~= "" then
                                    local knownCode = imageAssetToPiece[sib.Image]
                                    if knownCode and knownCode ~= 0 then
                                        iconType = math.abs(knownCode)
                                    end
                                end
                            end
                        end
                        table.insert(sanEntries, {
                            text = txt,
                            iconType = iconType,
                            y = desc.AbsolutePosition.Y,
                            x = desc.AbsolutePosition.X,
                        })
                    end
                end
            end
        end

        if #sanEntries == 0 then return false end

        -- Urutkan langkah dari atas ke bawah (Y), lalu Putih (kiri) -> Hitam (kanan) (X)
        table.sort(sanEntries, function(a, b)
            if math.abs(a.y - b.y) > 8 then
                return a.y < b.y
            end
            return a.x < b.x
        end)

        local sigParts = {}
        for _, e in ipairs(sanEntries) do
            table.insert(sigParts, e.text)
        end
        local sanSig = table.concat(sigParts, "|")
        if sanSig == lastSanSignature and #moveHistory == #sanEntries then
            return true
        end

        local simBoard = cloneBoard(INITIAL_BOARD)
        local simTurn = 1
        local replayed = {}

        for _, entry in ipairs(sanEntries) do
            local mv = findMatchingSanMove(simBoard, simTurn, entry.text, entry.iconType, liveOccupied)
            if not mv then
                return false
            end
            applyMoveToBoard(simBoard, mv)
            table.insert(replayed, mv)
            simTurn = -simTurn
        end

        -- Berhasil merekonstruksi seluruh papan dari awal hingga langkah terakhir!
        board = simBoard
        currentTurn = simTurn
        moveHistory = replayed
        lastSanSignature = sanSig
        lastBoardHash = computeBoardHash(board)

        -- Pelajari semua ID gambar bidak yang ada di papan dari hasil rekonstruksi akurat ini
        if cellImageMap then
            for sqIdx, imgObj in pairs(cellImageMap) do
                local pCode = board[sqIdx]
                if pCode and pCode ~= 0 and imgObj and imgObj.Image ~= "" then
                    imageAssetToPiece[imgObj.Image] = pCode
                end
            end
        end

        return true
    end

    -- ======================================================
    -- PEMBACA PAPAN LIVE & AUTO-DETEKSI SISI KITA
    -- ======================================================
    local function getChessBoardFrame()
        local pGui = player:FindFirstChild("PlayerGui")
        local chessUI = pGui and pGui:FindFirstChild("ChessUI")
        if not chessUI or not chessUI.Enabled then return nil, nil end
        local root = chessUI:FindFirstChild("Root")
        local boardFrame = (root and root:FindFirstChild("Board")) or chessUI:FindFirstChild("Board", true)
        return boardFrame, chessUI
    end

    local function isYellowMoveHighlightColor(col)
        return (col.R > 0.72 and col.G > 0.68 and col.B < 0.60)
    end

    local function syncLiveBoardAndSideFromUI()
        local boardFrame, chessUI = getChessBoardFrame()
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

        table.sort(cells, function(a, b)
            local dy = a.AbsolutePosition.Y - b.AbsolutePosition.Y
            if math.abs(dy) > (a.AbsoluteSize.Y * 0.35) then
                return dy < 0
            end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)

        -- 1. Auto-deteksi sisi kita (Putih vs Hitam) dari label koordinat papan
        if Config.AutoDetectSide and Config.ForcedSide == 0 then
            local yRank1, yRank8 = nil, nil
            local xFileA, xFileH = nil, nil

            for _, desc in ipairs(boardFrame:GetDescendants()) do
                if desc:IsA("TextLabel") and desc.Visible then
                    local txt = (desc.Text or ""):match("^%s*(.-)%s*$"):lower()
                    if txt == "1" then yRank1 = desc.AbsolutePosition.Y
                    elseif txt == "8" then yRank8 = desc.AbsolutePosition.Y
                    elseif txt == "a" then xFileA = desc.AbsolutePosition.X
                    elseif txt == "h" then xFileH = desc.AbsolutePosition.X
                    end
                end
            end

            if yRank1 and yRank8 and math.abs(yRank1 - yRank8) > 25 then
                detectedMySide = (yRank8 > yRank1) and -1 or 1
                sideDetectSource = "Koordinat 1-8"
            elseif xFileA and xFileH and math.abs(xFileA - xFileH) > 25 then
                detectedMySide = (xFileH < xFileA) and -1 or 1
                sideDetectSource = "Koordinat a-h"
            end
        end

        -- 2. Petakan 64 petak ke indeks catur 0..63
        table.clear(cachedOrderedCells)
        local mySide = getActiveMySide()

        for vIdx = 1, 64 do
            local cell = cells[vIdx]
            local vRow = math.floor((vIdx - 1) / 8)
            local vCol = (vIdx - 1) % 8
            local logIdx = (mySide == 1) and (vRow * 8 + vCol) or ((7 - vRow) * 8 + (7 - vCol))
            cachedOrderedCells[logIdx] = cell
        end

        -- 3. Deteksi petak mana saja yang berisi bidak (Occupancy Map)
        local cellMinSize = math.min(cells[1].AbsoluteSize.X, cells[1].AbsoluteSize.Y)
        local cellImageMap = {}
        local liveOccupied = {}
        for i = 0, 63 do liveOccupied[i] = false end

        for logIdx = 0, 63 do
            local cell = cachedOrderedCells[logIdx]
            if cell then
                for _, ch in ipairs(cell:GetChildren()) do
                    if (ch:IsA("ImageLabel") or ch:IsA("ImageButton")) and ch.Visible and ch.Image ~= "" then
                        local sz = math.min(ch.AbsoluteSize.X, ch.AbsoluteSize.Y)
                        if sz >= cellMinSize * 0.45 then
                            cellImageMap[logIdx] = ch
                            liveOccupied[logIdx] = true
                            break
                        end
                    end
                end
            end
        end

        local piecesContainer = boardFrame:FindFirstChild("Pieces") or boardFrame
        for _, desc in ipairs(piecesContainer:GetDescendants()) do
            if desc ~= boardFrame and not desc:IsDescendantOf(squaresFolder) then
                if (desc:IsA("ImageLabel") or desc:IsA("ImageButton")) and desc.Visible and desc.Image ~= "" then
                    local sz = math.min(desc.AbsoluteSize.X, desc.AbsoluteSize.Y)
                    if sz >= cellMinSize * 0.45 and sz <= cellMinSize * 1.45 then
                        local pCenter = desc.AbsolutePosition + (desc.AbsoluteSize * 0.5)
                        local bestIdx, bestDist = nil, math.huge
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
                        if bestIdx ~= nil and bestDist <= cellMinSize * 0.65 and not cellImageMap[bestIdx] then
                            cellImageMap[bestIdx] = desc
                            liveOccupied[bestIdx] = true
                        end
                    end
                end
            end
        end

        -- Auto-learn jika awal permainan (32 bidak)
        local totalOccupied = 0
        for i = 0, 63 do
            if liveOccupied[i] then totalOccupied += 1 end
        end

        if totalOccupied == 32 then
            local emptyMid = true
            for midIdx = 16, 47 do
                if liveOccupied[midIdx] then emptyMid = false; break end
            end
            if emptyMid then
                board = cloneBoard(INITIAL_BOARD)
                currentTurn = 1
                table.clear(moveHistory)
                lastBoardHash = computeBoardHash(board)
                for logIdx, imgObj in pairs(cellImageMap) do
                    local initCode = INITIAL_BOARD[logIdx]
                    if initCode and initCode ~= 0 and imgObj.Image ~= "" then
                        imageAssetToPiece[imgObj.Image] = initCode
                    end
                end
            end
        end

        -- 4. Sinkronkan dari Daftar Langkah SAN di UI (akurat meski dinyalakan di tengah game!)
        local sanSynced = syncFromSanMoveListInUI(chessUI, liveOccupied, cellImageMap)

        -- 5. Deteksi 2 Petak Kuning Langkah Terakhir (Last-Move Highlight)
        local yellowSquares = {}
        for logIdx = 0, 63 do
            local cell = cachedOrderedCells[logIdx]
            if cell then
                local isYellow = isYellowMoveHighlightColor(cell.BackgroundColor3)
                if not isYellow then
                    for _, ch in ipairs(cell:GetChildren()) do
                        if ch:IsA("GuiObject") and ch.Visible and ch.BackgroundTransparency < 0.85 and ch.Name:sub(1, 3) ~= "PK_" then
                            if isYellowMoveHighlightColor(ch.BackgroundColor3) then
                                isYellow = true
                                break
                            end
                        end
                    end
                end
                if isYellow then
                    table.insert(yellowSquares, logIdx)
                end
            end
        end

        if #yellowSquares == 2 then
            local sqA, sqB = yellowSquares[1], yellowSquares[2]
            -- Petak asal selalu KOSONG (liveOccupied == false), petak tujuan selalu TERISI (liveOccupied == true)
            local fromSq, toSq = nil, nil
            if not liveOccupied[sqA] and liveOccupied[sqB] then
                fromSq, toSq = sqA, sqB
            elseif not liveOccupied[sqB] and liveOccupied[sqA] then
                fromSq, toSq = sqB, sqA
            end

            if fromSq ~= nil and toSq ~= nil then
                local yKey = tostring(fromSq) .. "_" .. tostring(toSq)
                if yKey ~= lastYellowPairKey then
                    lastYellowPairKey = yKey
                    turnStartClock = os.clock()
                    if not sanSynced and (board[fromSq] or 0) ~= 0 then
                        applyMoveToBoard(board, { from = fromSq, to = toSq, promo = 0 })
                        table.insert(moveHistory, { from = fromSq, to = toSq, promo = 0 })
                        lastBoardHash = computeBoardHash(board)
                    end
                end

                -- Pastikan giliran konsisten dengan bidak yang baru mendarat di `toSq`
                local landedPiece = board[toSq] or 0
                if landedPiece == 0 and cellImageMap[toSq] then
                    landedPiece = imageAssetToPiece[cellImageMap[toSq].Image] or 0
                end
                if landedPiece ~= 0 then
                    local nextTurn = (landedPiece > 0) and -1 or 1
                    if currentTurn ~= nextTurn then
                        currentTurn = nextTurn
                        turnStartClock = os.clock()
                    end
                end
            end
        end

        return true
    end

    -- ======================================================
    -- VISUAL HIGHLIGHT ARAH LANGKAH STRATEGIS DI PAPAN
    -- ======================================================
    local moveOverlayFrom = Instance.new("Frame")
    moveOverlayFrom.Name = "PK_MoveFrom"
    moveOverlayFrom.BackgroundColor3 = Color3.fromRGB(0, 210, 255)
    moveOverlayFrom.BackgroundTransparency = 0.68
    moveOverlayFrom.BorderSizePixel = 0
    moveOverlayFrom.ZIndex = 20
    moveOverlayFrom.Visible = false
    local strokeFrom = Instance.new("UIStroke", moveOverlayFrom)
    strokeFrom.Color = Color3.fromRGB(0, 235, 255)
    strokeFrom.Thickness = 2

    local moveOverlayTo = Instance.new("Frame")
    moveOverlayTo.Name = "PK_MoveTo"
    moveOverlayTo.BackgroundColor3 = Color3.fromRGB(45, 220, 130)
    moveOverlayTo.BackgroundTransparency = 0.60
    moveOverlayTo.BorderSizePixel = 0
    moveOverlayTo.ZIndex = 20
    moveOverlayTo.Visible = false
    local strokeTo = Instance.new("UIStroke", moveOverlayTo)
    strokeTo.Color = Color3.fromRGB(45, 255, 145)
    strokeTo.Thickness = 2.2

    local function updateBoardVisualOverlay()
        if not Config.ShowBoardOverlay or not lastPlannedMove then
            moveOverlayFrom.Visible = false
            moveOverlayTo.Visible = false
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

        attachToCell(moveOverlayFrom, lastPlannedMove.from)
        attachToCell(moveOverlayTo, lastPlannedMove.to)
    end

    -- ======================================================
    -- ANTARMUKA UI KHUSUS DUEL CATUR (TANPA PREDIKSI LAWAN)
    -- ======================================================
    local aiPage = ctx.CreateTab("AI Autoplay", "♟", 1)

    ctx.AddInfoBanner(
        aiPage,
        "Strategic Chess AI • AI otomatis membaca papan, menentukan arah serangan/pertahanan terbaik, dan melangkah otomatis.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(aiPage, "Status Strategi AI Live")
    local _, statusBannerLbl = ctx.AddInfoBanner(
        aiPage,
        "Sisi Kita: Mendeteksi... | Giliran: -",
        Theme.Border,
        Theme.TextPrimary
    )

    local _, strategyBannerLbl = ctx.AddInfoBanner(
        aiPage,
        "Arah Langkah AI: -   |   Strategi: Menunggu giliran",
        Theme.AccentDark,
        Theme.Success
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

        if strategyBannerLbl and strategyBannerLbl.Parent then
            strategyBannerLbl.Text = string.format(
                "Arah Langkah AI: %s   |   Strategi: %s",
                formatMoveStr(lastPlannedMove),
                lastStrategyLabel
            )
        end

        updateBoardVisualOverlay()
    end

    ctx.AddSectionHeader(aiPage, "Kontrol AI Autoplay")

    local triggerAutoplayTurn -- forward declaration

    ctx.AddToggle(aiPage, "Aktifkan AI Autoplay", "AI otomatis berpikir dan menggerakkan bidak kita setiap giliran", false, function(s)
        Config.AutoplayEnabled = s
        syncLiveBoardAndSideFromUI()
        refreshStatusUI()
        if s then
            triggerAutoplayTurn()
        else
            scheduledMoveToken += 1
            isThinkingNow = false
            refreshStatusUI()
        end
    end)

    ctx.AddToggle(aiPage, "Auto-Deteksi Bidak Kita (Putih/Hitam)", "Otomatis mengenali warna bidak kita dari koordinat papan", true, function(s)
        Config.AutoDetectSide = s
        if s then
            Config.ForcedSide = 0
            sideDetectSource = "Auto"
            syncLiveBoardAndSideFromUI()
        end
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddToggle(aiPage, "Sorotan Arah Langkah di Papan", "Menandai petak asal (biru) & tujuan strategi AI (hijau)", true, function(s)
        Config.ShowBoardOverlay = s
        updateBoardVisualOverlay()
    end)

    ctx.AddSlider(aiPage, "Kedalaman Analisis AI (Depth)", 1, 4, 3, "PLY", function(v)
        Config.SearchDepth = math.clamp(math.floor(v + 0.5), 1, 4)
    end)

    ctx.AddSlider(aiPage, "Jeda Minimal Berpikir", 0.4, 3.0, 0.8, "DTK", function(v)
        Config.MinThinkDelay = v
        if Config.MaxThinkDelay < v then
            Config.MaxThinkDelay = v
        end
    end)

    ctx.AddSlider(aiPage, "Jeda Maksimal Berpikir", 0.8, 5.0, 1.9, "DTK", function(v)
        Config.MaxThinkDelay = math.max(v, Config.MinThinkDelay)
    end)

    ctx.AddToggle(aiPage, "Gunakan Buku Pembukaan", "Pembukaan catur strategis pada langkah pertama", true, function(s)
        Config.UseOpeningBook = s
    end)

    -- ======================================================
    -- EKSEKUTOR LANGKAH (REMOTE ACTION + FALLBACK UI CLICK)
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
        local sig = lastBoardHash .. "_" .. tostring(mv.from) .. "_" .. tostring(mv.to)
        if sig == lastExecutedSignature and (os.clock() - lastExecutedTime) < 1.1 then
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
        lastBoardHash = computeBoardHash(board)
        table.insert(moveHistory, mv)
        currentTurn = -currentTurn
        turnStartClock = os.clock()

        -- Watchdog: bantu klik sel UI jika setelah 0.45 detik papan belum menyorot petak langkah
        task.delay(0.45, function()
            local cellFrom = cachedOrderedCells[mv.from]
            if cellFrom and cellFrom.Parent then
                if not isYellowMoveHighlightColor(cellFrom.BackgroundColor3) then
                    triggerCellClickFallback(mv.from)
                    task.delay(0.12, function()
                        triggerCellClickFallback(mv.to)
                    end)
                end
            end
        end)
    end

    ctx.AddSectionHeader(aiPage, "Kontrol Manual & Papan")

    ctx.AddActionButton(aiPage, "Jalan 1 Langkah AI Sekarang", "Sinkronkan papan & jalankan 1 langkah strategis saat ini", "JALAN", Theme.Success, function()
        syncLiveBoardAndSideFromUI()
        local mySide = getActiveMySide()
        currentTurn = mySide
        local bestMv, evalSc, stratDesc = computeStrategicMove(mySide)
        lastPlannedMove = bestMv
        lastEvalScore = evalSc
        lastStrategyLabel = stratDesc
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
        syncLiveBoardAndSideFromUI()
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddActionButton(aiPage, "Sinkron Papan Sekarang", "Baca ulang riwayat langkah & posisi bidak saat ini", "SYNC", Theme.Warning, function()
        lastSanSignature = ""
        lastYellowPairKey = ""
        syncLiveBoardAndSideFromUI()
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    triggerAutoplayTurn = function()
        if not Config.AutoplayEnabled then return end
        syncLiveBoardAndSideFromUI()

        local mySide = getActiveMySide()
        if currentTurn ~= mySide then
            lastStrategyLabel = "Menunggu lawan selesai..."
            refreshStatusUI()
            return
        end

        if isThinkingNow then
            return
        end

        scheduledMoveToken += 1
        local myToken = scheduledMoveToken
        isThinkingNow = true
        lastStrategyLabel = "Menghitung arah strategis..."
        refreshStatusUI()

        task.spawn(function()
            local computeStart = os.clock()
            local bestMv, evalSc, stratDesc = computeStrategicMove(mySide)
            lastPlannedMove = bestMv
            lastEvalScore = evalSc
            lastStrategyLabel = stratDesc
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

            syncLiveBoardAndSideFromUI()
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
    -- SINKRONISASI REMOTE UPDATE & POLLING PAPAN REAL-TIME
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

                local mvObj = (type(arg.move) == "table" and arg.move) or (type(arg.lastMove) == "table" and arg.lastMove) or arg
                local fIdx = mvObj.from or mvObj.src or mvObj.startSquare
                local tIdx = mvObj.to or mvObj.dst or mvObj.endSquare
                if type(fIdx) == "number" and type(tIdx) == "number" and fIdx >= 0 and fIdx <= 63 and tIdx >= 0 and tIdx <= 63 then
                    local lastMv = moveHistory[#moveHistory]
                    if not lastMv or lastMv.from ~= fIdx or lastMv.to ~= tIdx then
                        local mv = { from = fIdx, to = tIdx, promo = mvObj.promo or 0 }
                        applyMoveToBoard(board, mv)
                        lastBoardHash = computeBoardHash(board)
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

        syncLiveBoardAndSideFromUI()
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

    local boardPollAcc = 0
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        boardPollAcc += dt
        if boardPollAcc < 0.35 then return end
        boardPollAcc = 0

        local prevTurn = currentTurn
        local prevSide = detectedMySide
        local prevHash = lastBoardHash
        local okBoard = syncLiveBoardAndSideFromUI()

        if okBoard and (currentTurn ~= prevTurn or detectedMySide ~= prevSide or lastBoardHash ~= prevHash) then
            refreshStatusUI()
        end

        if Config.AutoplayEnabled and not isThinkingNow then
            local mySide = getActiveMySide()
            if currentTurn == mySide then
                triggerAutoplayTurn()
            end
        end
    end))

    syncLiveBoardAndSideFromUI()
    refreshStatusUI()

    if type(ctx.RegisterCleanup) == "function" then
        ctx.RegisterCleanup(function()
            Config.AutoplayEnabled = false
            scheduledMoveToken += 1
            isThinkingNow = false
            if moveOverlayFrom then moveOverlayFrom:Destroy() end
            if moveOverlayTo then moveOverlayTo:Destroy() end
        end)
    end
end
