--[[
    ==========================================================
    MODUL GAME: DUEL CATUR (AI AUTOPLAY & MOVE PREDICTOR)
    File      : games/DuelCatur.lua
    PlaceId   : 89083628291452 (GameId: 10773277140)
    Fitur     :
      1. AI Autoplay Penuh (Otomatis jalan saat giliran kita)
      2. Prediksi Langkah Lawan (Principal Variation Lookahead)
      3. Engine Minimax + Alpha-Beta + Piece-Square Tables + Opening
      4. Sinkronisasi Real-Time ChessRemotes.Update, ChessUI & Engine
      5. Humanizer Think Timer (Anti-Deteksi Kecepatan Bot)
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

    -- Nonaktifkan fitur gerak karakter umum karena Duel Catur berbasis papan UI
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

    -- Baca kode promosi asli dari modul Chess.Engine jika tersedia (default: 5 = Queen)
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
        SearchDepth = 3,        -- Kedalaman prediksi langkah (1 - 4 ply)
        MinThinkDelay = 1.0,    -- Jeda minimal berpikir (detik)
        MaxThinkDelay = 2.4,    -- Jeda maksimal berpikir (detik)
        UseOpeningBook = true,  -- Pembukaan catur populer untuk langkah awal cepat
        ManualSide = 0,         -- 0 = Auto-Deteksi, 1 = Putih, -1 = Hitam
    }

    -- ======================================================
    -- REPRESENTASI PAPAN 0..63 & EVALUASI POSISI (PST)
    -- ======================================================
    -- Kode bidak: 1=Pion, 2=Kuda, 3=Gajah, 4=Benteng, 5=Menteri, 6=Raja (+ Putih, - Hitam)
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
        [3] = 330,
        [4] = 500,
        [5] = 900,
        [6] = 20000,
    }

    local PST_PAWN = {
         0,  0,  0,  0,  0,  0,  0,  0,
        50, 50, 50, 50, 50, 50, 50, 50,
        10, 10, 20, 30, 30, 20, 10, 10,
         5,  5, 10, 25, 25, 10,  5,  5,
         0,  0,  0, 20, 20,  0,  0,  0,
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

    -- Konversi indeks 0..63 ke notasi aljabar (contoh: 52 -> "e2", 36 -> "e4")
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
    -- STATE PERTANDINGAN AKTIF
    -- ======================================================
    local board = {}
    local currentTurn = 1       -- 1 = Putih, -1 = Hitam
    local detectedMySide = 1    -- 1 = Putih, -1 = Hitam
    local moveHistory = {}
    local isMatchActive = false
    local isThinkingNow = false
    local turnStartClock = os.clock()
    local scheduledMoveToken = 0

    local lastPlannedMove = nil
    local lastPredictedReply = nil
    local lastEvalScore = 0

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
        turnStartClock = os.clock()
    end

    resetBoardState()

    local function applyMoveToBoard(b, mv)
        local piece = b[mv.from] or 0
        b[mv.from] = 0
        local promo = mv.promo or 0
        if math.abs(piece) == 1 then
            local toRow = math.floor(mv.to / 8)
            if (piece == 1 and toRow == 0) or (piece == -1 and toRow == 7) then
                piece = (piece > 0) and 5 or -5
            elseif promo ~= 0 then
                piece = (piece > 0) and 5 or -5
            end
        end
        -- Rokade otomatis jika raja melompat 2 petak
        if math.abs(piece) == 6 and math.abs(mv.to - mv.from) == 2 then
            if mv.to == 62 then b[61] = 4; b[63] = 0
            elseif mv.to == 58 then b[59] = 4; b[56] = 0
            elseif mv.to == 6 then b[5] = -4; b[7] = 0
            elseif mv.to == 2 then b[3] = -4; b[0] = 0
            end
        end
        b[mv.to] = piece
    end

    -- Parser FEN jika server mengirim string FEN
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
                -- lanjut baris berikutnya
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
                    -- Pion maju 1 langkah
                    local r1 = r + forward
                    if r1 >= 0 and r1 <= 7 then
                        local t1 = r1 * 8 + c
                        if b[t1] == 0 then
                            local isPromo = (r1 == promoRow) and PROMO_QUEEN_CODE or 0
                            table.insert(moves, { from = idx, to = t1, promo = isPromo, scoreGuess = isPromo ~= 0 and 800 or 0 })
                            -- Pion maju 2 langkah dari baris awal
                            if r == startRow then
                                local r2 = r + forward * 2
                                local t2 = r2 * 8 + c
                                if b[t2] == 0 then
                                    table.insert(moves, { from = idx, to = t2, promo = 0, scoreGuess = 5 })
                                end
                            end
                        end
                        -- Pion makan diagonal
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
                    -- Rokade sederhana jika jalur kosong
                    if side == 1 and idx == 60 then
                        if b[61] == 0 and b[62] == 0 and b[63] == 4 then
                            table.insert(moves, { from = 60, to = 62, promo = 0, scoreGuess = 40 })
                        end
                        if b[59] == 0 and b[58] == 0 and b[57] == 0 and b[56] == 4 then
                            table.insert(moves, { from = 60, to = 58, promo = 0, scoreGuess = 35 })
                        end
                    elseif side == -1 and idx == 4 then
                        if b[5] == 0 and b[6] == 0 and b[7] == -4 then
                            table.insert(moves, { from = 4, to = 6, promo = 0, scoreGuess = 40 })
                        end
                        if b[3] == 0 and b[2] == 0 and b[1] == 0 and b[0] == -4 then
                            table.insert(moves, { from = 4, to = 2, promo = 0, scoreGuess = 35 })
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

    -- Minimax dengan Alpha-Beta Pruning + Principal Variation (Prediksi Balasan Lawan)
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
            return 0, nil -- Stalemate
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
                if evalScore > alpha then
                    alpha = evalScore
                end
                if beta <= alpha then
                    break
                end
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
                if evalScore < beta then
                    beta = evalScore
                end
                if beta <= alpha then
                    break
                end
            end
            return minEval, bestPv
        end
    end

    -- Buku Pembukaan Catur Ringkas (untuk 2 langkah awal agar variatif & cepat)
    local OPENING_BOOK = {
        ["0_1"] = {
            { from = 52, to = 36, promo = 0, reply = { from = 12, to = 28 } }, -- e4 (prediksi e5)
            { from = 51, to = 35, promo = 0, reply = { from = 11, to = 27 } }, -- d4 (prediksi d5)
            { from = 62, to = 45, promo = 0, reply = { from = 1, to = 18 } },  -- Nf3 (prediksi Nc6)
        },
        ["1_-1_52_36"] = {
            { from = 12, to = 28, promo = 0, reply = { from = 62, to = 45 } }, -- e5 (prediksi Nf3)
            { from = 10, to = 26, promo = 0, reply = { from = 62, to = 45 } }, -- c5 Sicilian (prediksi Nf3)
        },
        ["1_-1_51_35"] = {
            { from = 11, to = 27, promo = 0, reply = { from = 50, to = 34 } }, -- d5 (prediksi c4)
            { from = 6, to = 21, promo = 0, reply = { from = 50, to = 34 } },  -- Nf6 (prediksi c4)
        },
    }

    local function computeBestMoveAndPrediction(side)
        local legalMoves = generateLegalMoves(board, side)
        if #legalMoves == 0 then
            return nil, nil, 0
        end

        -- Cek buku pembukaan jika di awal pertandingan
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

        -- Iterative Deepening dengan batas waktu maksimal 0.35 detik agar tidak lag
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
        "AI Autoplay & Prediksi Lawan • Otomatis membaca langkah lawan dan membalas dengan waktu think alami.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(aiPage, "Status Pertandingan Live")
    local _, statusBannerLbl = ctx.AddInfoBanner(
        aiPage,
        "Giliran: Menunggu pertandingan aktif...",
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
        local mySideText = (detectedMySide == 1) and "PUTIH" or "HITAM"
        local turnText = (currentTurn == 1) and "PUTIH" or "HITAM"
        local evalNum = string.format("%+.2f", lastEvalScore / 100)

        if statusBannerLbl and statusBannerLbl.Parent then
            local stateTag = isThinkingNow and " • AI SEDANG BERPIKIR..." or (Config.AutoplayEnabled and " • AUTOPLAY ON" or " • MANUAL")
            statusBannerLbl.Text = string.format("Sisi Kita: %s | Giliran: %s | Eval: %s%s", mySideText, turnText, evalNum, stateTag)
        end

        if predictionBannerLbl and predictionBannerLbl.Parent then
            predictionBannerLbl.Text = string.format(
                "Langkah Kita: %s   |   Prediksi Lawan: %s",
                formatMoveStr(lastPlannedMove),
                formatMoveStr(lastPredictedReply)
            )
        end
    end

    ctx.AddSectionHeader(aiPage, "Kontrol AI Autoplay")

    local triggerAutoplayTurn -- forward declaration

    ctx.AddToggle(aiPage, "Aktifkan AI Autoplay", "Sistem AI bermain otomatis penuh memprediksi langkah lawan", false, function(s)
        Config.AutoplayEnabled = s
        refreshStatusUI()
        if s then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddSlider(aiPage, "Kedalaman Prediksi AI (Depth)", 1, 4, 3, "PLY", function(v)
        Config.SearchDepth = v
    end)

    ctx.AddSlider(aiPage, "Jeda Minimal Berpikir", 0.4, 3.0, 1.0, "DTK", function(v)
        Config.MinThinkDelay = v
        if Config.MaxThinkDelay < v then
            Config.MaxThinkDelay = v
        end
    end)

    ctx.AddSlider(aiPage, "Jeda Maksimal Berpikir", 0.8, 5.0, 2.4, "DTK", function(v)
        Config.MaxThinkDelay = math.max(v, Config.MinThinkDelay)
    end)

    ctx.AddToggle(aiPage, "Gunakan Buku Pembukaan", "Langkah pembukaan catur standar pada awal pertandingan", true, function(s)
        Config.UseOpeningBook = s
    end)

    ctx.AddSectionHeader(aiPage, "Kontrol Sisi & Manual")

    ctx.AddActionButton(aiPage, "Jalan 1 Langkah AI Sekarang", "Hitung & jalankan 1 langkah terbaik saat ini", "JALAN", Theme.Success, function()
        local mySide = (Config.ManualSide ~= 0) and Config.ManualSide or detectedMySide
        local bestMv, replyMv, evalSc = computeBestMoveAndPrediction(mySide)
        lastPlannedMove = bestMv
        lastPredictedReply = replyMv
        lastEvalScore = evalSc
        refreshStatusUI()

        if bestMv and actionRemote then
            local thinkSec = math.max(0.65, os.clock() - turnStartClock)
            pcall(function()
                actionRemote:FireServer("move", {
                    from = bestMv.from,
                    to = bestMv.to,
                    promo = bestMv.promo or 0,
                    think = thinkSec,
                })
            end)
        end
    end)

    ctx.AddActionButton(aiPage, "Paksa Sisi: PUTIH / HITAM", "Ganti manual jika deteksi sisi salah (Putih / Hitam)", "GANTI", Theme.AccentDark, function()
        detectedMySide = (detectedMySide == 1) and -1 or 1
        Config.ManualSide = detectedMySide
        refreshStatusUI()
        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end)

    ctx.AddActionButton(aiPage, "Reset Papan ke Awal", "Atur ulang memori papan jika mulai pertandingan baru", "RESET", Theme.Warning, function()
        resetBoardState()
        refreshStatusUI()
    end)

    -- ======================================================
    -- EKSEKUTOR LANGKAH OTOMATIS DENGAN HUMANIZER DELAY
    -- ======================================================
    local function executeMoveToServer(mv, thinkSeconds)
        if not mv or not actionRemote then return end
        local payload = {
            from = mv.from,
            to = mv.to,
            promo = mv.promo or 0,
            think = thinkSeconds,
        }
        pcall(function()
            actionRemote:FireServer("move", payload)
        end)

        -- Perbarui state papan lokal segera setelah mengirim
        applyMoveToBoard(board, mv)
        table.insert(moveHistory, mv)
        currentTurn = -currentTurn
        turnStartClock = os.clock()
    end

    triggerAutoplayTurn = function()
        if not Config.AutoplayEnabled then return end
        local mySide = (Config.ManualSide ~= 0) and Config.ManualSide or detectedMySide
        if currentTurn ~= mySide then
            refreshStatusUI()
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

            -- Hitung jeda alami agar durasi 'think' tampak seperti manusia
            local targetDelay = Config.MinThinkDelay + math.random() * math.max(0.1, Config.MaxThinkDelay - Config.MinThinkDelay)
            local elapsedCompute = os.clock() - computeStart
            local remainingWait = math.max(0.15, targetDelay - elapsedCompute)

            task.wait(remainingWait)

            if myToken ~= scheduledMoveToken or not Config.AutoplayEnabled then
                isThinkingNow = false
                refreshStatusUI()
                return
            end

            local activeSideNow = (Config.ManualSide ~= 0) and Config.ManualSide or detectedMySide
            if currentTurn == activeSideNow then
                local totalThinkTime = math.max(0.55, (os.clock() - turnStartClock) + (math.random() * 0.12))
                executeMoveToServer(bestMv, totalThinkTime)
            end

            isThinkingNow = false
            refreshStatusUI()
        end)
    end

    -- ======================================================
    -- SINKRONISASI REMOTE UPDATE & DETEKSI PAPAN LIVE
    -- ======================================================
    local function detectPlayerSideFromUI()
        if Config.ManualSide ~= 0 then return end
        local pGui = player:FindFirstChild("PlayerGui")
        local chessUI = pGui and pGui:FindFirstChild("ChessUI")
        if not chessUI then return end

        local root = chessUI:FindFirstChild("Root")
        local boardFrame = root and root:FindFirstChild("Board")
        local squares = boardFrame and boardFrame:FindFirstChild("Squares")
        if squares then
            -- Jika petak pertama ("0" atau indeks 1) berada di bagian bawah layar, berarti papan dibalik (Hitam)
            local firstCell = squares:FindFirstChild("0") or squares:FindFirstChild("1") or squares:FindFirstChildWhichIsA("GuiObject")
            local lastCell = squares:FindFirstChild("63") or squares:FindFirstChild("64")
            if firstCell and lastCell and firstCell:IsA("GuiObject") and lastCell:IsA("GuiObject") then
                if firstCell.AbsolutePosition.Y > lastCell.AbsolutePosition.Y + 20 then
                    detectedMySide = -1
                elseif lastCell.AbsolutePosition.Y > firstCell.AbsolutePosition.Y + 20 then
                    detectedMySide = 1
                end
            end
        end
    end

    local function syncFromServerPayload(a, b, c)
        local data = (type(b) == "table" and b) or (type(a) == "table" and a) or nil
        local tag = (type(a) == "string" and a:lower()) or ""

        if tag:find("start") or tag:find("init") or tag:find("reset") or tag:find("match") then
            resetBoardState()
            isMatchActive = true
        end

        if type(data) == "table" then
            -- Cek identifikasi warna pemain kita
            if data.white == player.UserId or data.white == player.Name or data.White == player.UserId then
                detectedMySide = 1
                isMatchActive = true
            elseif data.black == player.UserId or data.black == player.Name or data.Black == player.UserId then
                detectedMySide = -1
                isMatchActive = true
            elseif type(data.color) == "string" then
                detectedMySide = (data.color:lower():sub(1, 1) == "b") and -1 or 1
            end

            -- Cek FEN jika ada
            if type(data.fen) == "string" then
                loadFEN(data.fen)
                isMatchActive = true
            end

            -- Cek array papan 0..63 atau 1..64
            local rawBoard = data.board or data.Board or data.squares
            if type(rawBoard) == "table" then
                if rawBoard[0] ~= nil and rawBoard[63] ~= nil then
                    for i = 0, 63 do
                        if type(rawBoard[i]) == "number" then
                            board[i] = rawBoard[i]
                        end
                    end
                    isMatchActive = true
                elseif rawBoard[1] ~= nil and rawBoard[64] ~= nil then
                    for i = 0, 63 do
                        if type(rawBoard[i + 1]) == "number" then
                            board[i] = rawBoard[i + 1]
                        end
                    end
                    isMatchActive = true
                end
            end

            -- Cek langkah tunggal dari server (lawan melangkah)
            local mvObj = (type(data.move) == "table" and data.move) or data
            if type(mvObj.from) == "number" and type(mvObj.to) == "number" then
                local lastMv = moveHistory[#moveHistory]
                if not lastMv or lastMv.from ~= mvObj.from or lastMv.to ~= mvObj.to then
                    local mv = { from = mvObj.from, to = mvObj.to, promo = mvObj.promo or 0 }
                    applyMoveToBoard(board, mv)
                    table.insert(moveHistory, mv)
                    local moverPiece = board[mv.to] or 0
                    if moverPiece ~= 0 then
                        currentTurn = (moverPiece > 0) and -1 or 1
                    else
                        currentTurn = -currentTurn
                    end
                    turnStartClock = os.clock()
                    isMatchActive = true
                end
            end

            -- Cek giliran eksplisit dari payload
            if type(data.turn) == "string" then
                currentTurn = (data.turn:lower():sub(1, 1) == "b") and -1 or 1
            elseif type(data.turn) == "number" then
                currentTurn = (data.turn == -1 or data.turn == 2) and -1 or 1
            end
        elseif type(a) == "string" and a:find("/") and a:find(" ") then
            loadFEN(a)
            isMatchActive = true
        end

        detectPlayerSideFromUI()
        refreshStatusUI()

        if Config.AutoplayEnabled then
            triggerAutoplayTurn()
        end
    end

    if updateRemote and updateRemote:IsA("RemoteEvent") then
        ctx.TrackConnection(updateRemote.OnClientEvent:Connect(function(a, b, c)
            syncFromServerPayload(a, b, c)
        end))
    end

    -- Pantau status ChessUI secara berkala untuk deteksi sisi papan & awal pertandingan
    local uiScanAcc = 0
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        uiScanAcc += dt
        if uiScanAcc < 0.8 then return end
        uiScanAcc = 0
        detectPlayerSideFromUI()
    end))

    refreshStatusUI()

    -- ======================================================
    -- CLEANUP SAAT JENDELA GAME DITUTUP / UNLOAD
    -- ======================================================
    if type(ctx.RegisterCleanup) == "function" then
        ctx.RegisterCleanup(function()
            Config.AutoplayEnabled = false
            scheduledMoveToken += 1
            isThinkingNow = false
        end)
    end
end
