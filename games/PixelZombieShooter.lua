--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER (2D ENGINE)
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Arsitektur Target:
    - PlayerGui (GameView.World.Players & GameGround.World.Shade)
    - ReplicatedStorage.Shared.MapGeometry (Closure Hook Noclip 2D)
    - Client.Match.LocalController & Controls (Vector2 / State)
    - ReplicatedStorage.Shared.Defs.Guns & GunLoops (Rapid Fire)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local UserInputService = game:GetService("UserInputService")

    local player = (ctx and ctx.Player) or Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")

    local state = {
        PixelFlyEnabled = false,
        SpeedBoostEnabled = false,
        BaseFlySpeed = 280,   -- piksel/detik saat melayang
        BoostFlySpeed = 620,  -- piksel/detik saat speed boost aktif
        HoverLiftPx = 24,     -- ketinggian melayang visual (piksel di atas bayangan)
        RapidFireEnabled = false,
        BurstMultiplier = 4,
    }

    local connections = {}
    local function trackConn(conn)
        if ctx and ctx.TrackConnection then
            ctx.TrackConnection(conn)
        else
            table.insert(connections, conn)
        end
        return conn
    end

    local function makeTableWritable(tbl)
        if type(tbl) ~= "table" then return false end
        if type(table.isfrozen) == "function" and table.isfrozen(tbl) then
            if type(setreadonly) == "function" then
                pcall(setreadonly, tbl, false)
            elseif type(make_writeable) == "function" then
                pcall(make_writeable, tbl)
            end
        end
        return not (type(table.isfrozen) == "function" and table.isfrozen(tbl))
    end

    local function safeRequire(inst)
        if not inst or not inst:IsA("ModuleScript") then return nil end
        local ok, res = pcall(require, inst)
        return ok and res or nil
    end

    -- ======================================================
    -- 1. CLOSURE HOOK MAPGEOMETRY (NOCLIP TEMBOK & BATAS 2D)
    -- ======================================================
    local mapGeoHooked = false

    local function isCallerPlayerMovement()
        if type(debug) ~= "table" or type(debug.info) ~= "function" then
            return true
        end
        for level = 2, 5 do
            local okS, s = pcall(debug.info, level, "s")
            if okS and type(s) == "string" then
                local low = s:lower()
                if low:find("localcontroller", 1, true)
                    or low:find("controls", 1, true)
                    or low:find("platformer", 1, true)
                    or low:find("player", 1, true)
                then
                    return true
                elseif low:find("bullet", 1, true)
                    or low:find("projectile", 1, true)
                    or low:find("enemy", 1, true)
                    or low:find("zombie", 1, true)
                    or low:find("muzzle", 1, true)
                then
                    return false
                end
            end
        end
        return true
    end

    local function buildMapGeoWrapper(fnName, origFn)
        local low = tostring(fnName):lower()
        return function(...)
            if not state.PixelFlyEnabled or not isCallerPlayerMovement() then
                return origFn(...)
            end

            local args = { ... }

            -- Bypass pengecekan tabrakan dinding/batas (kembalikan false = tidak menabrak)
            if low:find("block", 1, true)
                or low:find("wall", 1, true)
                or low:find("solid", 1, true)
                or low:find("intersect", 1, true)
                or low:find("overlap", 1, true)
                or low:find("hit", 1, true)
                or low:find("segment", 1, true)
                or low:find("circle", 1, true)
                or low:find("box", 1, true)
            then
                return false
            end

            -- Bypass pengecekan area valid/bebas (kembalikan true = area bebas dilewati)
            if low:find("pass", 1, true)
                or low:find("free", 1, true)
                or low:find("clear", 1, true)
                or low:find("valid", 1, true)
                or low:find("walk", 1, true)
                or low:find("inside", 1, true)
            then
                return true
            end

            -- Bypass resolusi tumbukan / clamp batas peta (kembalikan posisi tujuan langsung)
            if low:find("resolve", 1, true)
                or low:find("move", 1, true)
                or low:find("slide", 1, true)
                or low:find("collide", 1, true)
                or low:find("clamp", 1, true)
                or low:find("push", 1, true)
                or low:find("constrain", 1, true)
                or low:find("step", 1, true)
                or low:find("bound", 1, true)
            then
                for i = 1, math.min(#args, 4) do
                    if typeof(args[i]) == "Vector2" then
                        -- Jika ada argumen kedua berupa Vector2 delta/target, tangani dengan aman
                        if typeof(args[i + 1]) == "Vector2" and low:find("move", 1, true) then
                            return args[i] + args[i + 1]
                        end
                        return args[i]
                    end
                end
                if type(args[1]) == "table" and type(args[2]) == "number" and type(args[3]) == "number" then
                    return args[2], args[3]
                elseif type(args[1]) == "number" and type(args[2]) == "number" then
                    return args[1], args[2]
                end
            end

            return origFn(...)
        end
    end

    local function installMapGeometryNoclip()
        if mapGeoHooked then return end
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        local mapGeoMod = sharedFolder and sharedFolder:FindFirstChild("MapGeometry")
        local mapGeo = safeRequire(mapGeoMod)

        if type(mapGeo) == "table" then
            mapGeoHooked = true
            makeTableWritable(mapGeo)

            for fnName, fnVal in pairs(mapGeo) do
                if type(fnVal) == "function" then
                    if type(hookfunction) == "function" then
                        local origFn
                        local wrapper = buildMapGeoWrapper(fnName, function(...)
                            return origFn(...)
                        end)
                        local okHook, hooked = pcall(hookfunction, fnVal, wrapper)
                        if okHook and hooked then
                            origFn = hooked
                        else
                            mapGeo[fnName] = buildMapGeoWrapper(fnName, fnVal)
                        end
                    else
                        mapGeo[fnName] = buildMapGeoWrapper(fnName, fnVal)
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 2. PELACAK POSISI 2D (VECTOR2 / TABLE / UPVALUE)
    -- ======================================================
    local cachedPosHandle = nil
    local lastPosScan = 0

    local POS_KEY_PRIORITY = {
        pos = 10, position = 10, playerpos = 10, coords = 9,
        coord = 9, loc = 8, location = 8, worldpos = 9, p = 7
    }

    local function isLikelyPlayerTable(tbl)
        if type(tbl) ~= "table" then return false end
        if tbl.mode == "follow" then return false end -- abaikan pet
        -- Pastikan bukan modul definisi statis
        if tbl.Damage ~= nil or tbl.FireRate ~= nil or tbl.Price ~= nil then
            return false
        end
        return (tbl.facing ~= nil or tbl.moving ~= nil or tbl.vx ~= nil
            or tbl.vy ~= nil or tbl.vel ~= nil or tbl.velocity ~= nil
            or tbl.speed ~= nil or tbl.hp ~= nil or tbl.maxHp ~= nil
            or tbl.aim ~= nil or tbl.gun ~= nil or tbl.dash ~= nil)
    end

    local function findPlayerPositionHandle()
        -- Validasi handle yang sudah tersimpan
        if cachedPosHandle then
            if cachedPosHandle.kind == "vec2_field" then
                if typeof(cachedPosHandle.tbl[cachedPosHandle.key]) == "Vector2" then
                    return cachedPosHandle
                end
            elseif cachedPosHandle.kind == "xy_field" then
                local t = cachedPosHandle.tbl
                if type(t[cachedPosHandle.xk]) == "number" and type(t[cachedPosHandle.yk]) == "number" then
                    return cachedPosHandle
                end
            elseif cachedPosHandle.kind == "vec2_upval" then
                local okU, cur = pcall(debug.getupvalue, cachedPosHandle.fn, cachedPosHandle.idx)
                if okU and typeof(cur) == "Vector2" then
                    return cachedPosHandle
                end
            end
            cachedPosHandle = nil
        end

        local now = os.clock()
        if (now - lastPosScan) < 0.45 then
            return nil
        end
        lastPosScan = now

        if type(getgc) ~= "function" then return nil end
        local ok, gcList = pcall(getgc, true)
        if not ok or type(gcList) ~= "table" then return nil end

        local bestHandle = nil
        local bestScore = -1

        local function considerTable(tbl, baseBonus)
            if type(tbl) ~= "table" or tbl.mode == "follow" then return end
            local bonus = baseBonus + (isLikelyPlayerTable(tbl) and 25 or 0)

            -- Cek field Vector2 (misal tbl.pos = Vector2.new(x, y))
            for k, v in pairs(tbl) do
                if typeof(v) == "Vector2" and v.Magnitude > 0.1 and v.Magnitude < 200000 then
                    local kLow = tostring(k):lower()
                    local keyScore = POS_KEY_PRIORITY[kLow] or 0
                    if keyScore > 0 or bonus >= 25 then
                        local score = bonus + keyScore
                        if score > bestScore then
                            bestScore = score
                            bestHandle = {
                                kind = "vec2_field",
                                tbl = tbl,
                                key = k,
                                label = "Vec2." .. tostring(k),
                            }
                        end
                    end
                end
            end

            -- Cek pasangan angka (x, y) atau (px, py) atau (posX, posY)
            local pairsToCheck = {
                { "x", "y" }, { "X", "Y" }, { "px", "py" }, { "posX", "posY" }
            }
            for _, pair in ipairs(pairsToCheck) do
                local xk, yk = pair[1], pair[2]
                if type(tbl[xk]) == "number" and type(tbl[yk]) == "number" then
                    local score = bonus + 8
                    if score > bestScore then
                        bestScore = score
                        bestHandle = {
                            kind = "xy_field",
                            tbl = tbl,
                            xk = xk,
                            yk = yk,
                            label = string.format("Table(%s,%s)", xk, yk),
                        }
                    end
                end
            end
        end

        -- Tahap 1: Periksa upvalue milik LocalController, Controls, dan View
        if type(debug) == "table" and type(debug.getupvalues) == "function" and type(debug.info) == "function" then
            for _, fn in ipairs(gcList) do
                if type(fn) == "function" then
                    local okS, src = pcall(debug.info, fn, "s")
                    if okS and type(src) == "string" then
                        local sLow = src:lower()
                        local isCtrl = sLow:find("localcontroller", 1, true)
                            or sLow:find("controls", 1, true)
                            or sLow:find("match.view", 1, true)
                            or sLow:find("client.view", 1, true)

                        if isCtrl then
                            local okUp, ups = pcall(debug.getupvalues, fn)
                            if okUp and type(ups) == "table" then
                                for idx, val in pairs(ups) do
                                    if type(val) == "table" then
                                        considerTable(val, 40)
                                        for _, subVal in pairs(val) do
                                            if type(subVal) == "table" then
                                                considerTable(subVal, 30)
                                            end
                                        end
                                    elseif typeof(val) == "Vector2" and val.Magnitude > 1 and val.Magnitude < 200000 then
                                        if type(debug.setupvalue) == "function" and 35 > bestScore then
                                            bestScore = 35
                                            bestHandle = {
                                                kind = "vec2_upval",
                                                fn = fn,
                                                idx = idx,
                                                label = "CtrlUpval(Vec2)",
                                            }
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Tahap 2: Pindai seluruh tabel di memori jika belum ditemukan di upvalue
        if not bestHandle or bestScore < 30 then
            for _, obj in ipairs(gcList) do
                if type(obj) == "table" then
                    considerTable(obj, 0)
                end
            end
        end

        cachedPosHandle = bestHandle
        return bestHandle
    end

    local function readHandlePos(h)
        if not h then return nil, nil end
        if h.kind == "vec2_field" then
            local v = h.tbl[h.key]
            if typeof(v) == "Vector2" then return v.X, v.Y end
        elseif h.kind == "xy_field" then
            return h.tbl[h.xk], h.tbl[h.yk]
        elseif h.kind == "vec2_upval" then
            local okU, v = pcall(debug.getupvalue, h.fn, h.idx)
            if okU and typeof(v) == "Vector2" then return v.X, v.Y end
        end
        return nil, nil
    end

    local function offsetHandlePos(h, dx, dy)
        if not h then return false end
        if h.kind == "vec2_field" then
            local v = h.tbl[h.key]
            if typeof(v) == "Vector2" then
                h.tbl[h.key] = Vector2.new(v.X + dx, v.Y + dy)
                return true
            end
        elseif h.kind == "xy_field" then
            h.tbl[h.xk] = h.tbl[h.xk] + dx
            h.tbl[h.yk] = h.tbl[h.yk] + dy
            return true
        elseif h.kind == "vec2_upval" then
            local okU, v = pcall(debug.getupvalue, h.fn, h.idx)
            if okU and typeof(v) == "Vector2" then
                pcall(debug.setupvalue, h.fn, h.idx, Vector2.new(v.X + dx, v.Y + dy))
                return true
            end
        end
        return false
    end

    -- ======================================================
    -- 3. VISUAL HOVER (GAMEVIEW.WORLD.PLAYERS) & INPUT GERAK
    -- ======================================================
    local HOVER_RENDER_BIND = "PK_Pixel2D_HoverVisual"
    local hoverPhase = 0
    local currentLift = 0
    local lastVisualFrame = nil
    local lastAppliedLift = 0

    local function findLocalPlayer2DVisual()
        local gameView = playerGui:FindFirstChild("GameView")
        local world = gameView and gameView:FindFirstChild("World")
        local playersLayer = world and world:FindFirstChild("Players")
        if not playersLayer then return nil end

        local visibleList = {}
        for _, child in ipairs(playersLayer:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible then
                table.insert(visibleList, child)
            end
        end

        if #visibleList == 1 then
            return visibleList[1]
        end

        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local screenCenter = vp * 0.5
        local bestGui = nil
        local bestDist = 220

        for _, child in ipairs(visibleList) do
            local center = child.AbsolutePosition + (child.AbsoluteSize * 0.5)
            local d = (center - screenCenter).Magnitude
            if d < bestDist then
                bestDist = d
                bestGui = child
            end
        end

        return bestGui
    end

    local function restoreVisualLift()
        if lastVisualFrame and lastVisualFrame.Parent and lastAppliedLift ~= 0 then
            local p = lastVisualFrame.Position
            lastVisualFrame.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset + lastAppliedLift)
        end
        lastVisualFrame = nil
        lastAppliedLift = 0
        currentLift = 0
    end

    local function get2DMoveVector()
        local dx, dy = 0, 0
        if not UserInputService:GetFocusedTextBox() then
            if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
                dy -= 1
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
                dy += 1
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
                dx -= 1
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
                dx += 1
            end
        end

        if dx == 0 and dy == 0 then
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.MoveDirection.Magnitude > 0.05 then
                dx = hum.MoveDirection.X
                dy = hum.MoveDirection.Z
            end
        end

        local len = math.sqrt((dx * dx) + (dy * dy))
        if len > 0.001 then
            return dx / len, dy / len
        end
        return 0, 0
    end

    local function setPixelFly(enabled)
        state.PixelFlyEnabled = enabled
        pcall(function() RunService:UnbindFromRenderStep(HOVER_RENDER_BIND) end)

        if enabled then
            installMapGeometryNoclip()
            hoverPhase = 0
            currentLift = 0

            -- RenderPriority.Last + 100: Mengangkat sprite pemain di atas bayangannya (GameGround.World.Shade)
            RunService:BindToRenderStep(HOVER_RENDER_BIND, Enum.RenderPriority.Last.Value + 100, function(dt)
                if not state.PixelFlyEnabled then return end

                local vis = findLocalPlayer2DVisual()
                if not vis then return end

                if lastVisualFrame and lastVisualFrame ~= vis then
                    restoreVisualLift()
                end

                hoverPhase += dt * 4.5
                local targetLift = state.HoverLiftPx + (math.sin(hoverPhase) * 3.5)
                currentLift += (targetLift - currentLift) * math.min(1, dt * 14)

                local liftPx = math.floor(currentLift + 0.5)
                local p = vis.Position
                vis.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset - liftPx)

                lastVisualFrame = vis
                lastAppliedLift = liftPx
            end)
        else
            restoreVisualLift()
        end
    end

    -- Loop Gerak Bebas & Speed Boost (menggeser koordinat Vector2/Table langsung menembus tembok 2D)
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.PixelFlyEnabled and not state.SpeedBoostEnabled then return end

        if state.PixelFlyEnabled then
            installMapGeometryNoclip()
        end

        local mx, my = get2DMoveVector()
        if mx == 0 and my == 0 then return end

        local handle = findPlayerPositionHandle()
        if not handle then return end

        local speed = 0
        if state.PixelFlyEnabled then
            speed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed
        elseif state.SpeedBoostEnabled then
            -- Tambahan kecepatan ekstra saat berjalan biasa jika Speed Boost aktif tanpa Hover-Fly
            speed = 240
        end

        if speed > 0 then
            offsetHandlePos(handle, mx * speed * dt, my * speed * dt)
            if handle.kind == "vec2_field" or handle.kind == "xy_field" then
                if mx > 0.1 and handle.tbl.facing ~= nil then
                    handle.tbl.facing = 1
                elseif mx < -0.1 and handle.tbl.facing ~= nil then
                    handle.tbl.facing = -1
                end
            end
        end
    end))

    -- ======================================================
    -- 4. ULTRA RAPID FIRE (DIPERTAHANKAN 100% SEPERTI SEBELUMNYA)
    -- ======================================================
    local backupGunStats = {}
    local gunsPatched = false

    local FIRE_DELAY_KEYS = {
        cooldown = true, firerate = true, fire_rate = true,
        firedelay = true, fire_delay = true, delay = true,
        interval = true, shootdelay = true, shotdelay = true,
        burstdelay = true, reload = true, reloadtime = true,
        cd = true, rate = true, rps = true, rpm = true
    }

    local function applyGunsPatch(enable)
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        if not sharedFolder then return end

        local defsFolder = sharedFolder:FindFirstChild("Defs")
        local gunsMod = defsFolder and defsFolder:FindFirstChild("Guns")
        local gunFeelMod = sharedFolder:FindFirstChild("GunFeel")

        local targets = {
            safeRequire(gunsMod),
            safeRequire(gunFeelMod),
        }

        local function walkAndPatch(tbl, pathPrefix)
            if type(tbl) ~= "table" then return end
            makeTableWritable(tbl)

            for k, v in pairs(tbl) do
                local keyStr = tostring(k)
                local fullPath = pathPrefix .. "." .. keyStr
                if type(v) == "table" then
                    walkAndPatch(v, fullPath)
                elseif type(v) == "number" then
                    local low = keyStr:lower()
                    if FIRE_DELAY_KEYS[low] then
                        if enable then
                            if backupGunStats[fullPath] == nil then
                                backupGunStats[fullPath] = { tbl = tbl, key = k, val = v }
                            end
                            if (low == "firerate" or low == "fire_rate" or low == "rps" or low == "rpm" or low == "rate") and v > 3 then
                                pcall(function() tbl[k] = 90 end)
                            else
                                pcall(function() tbl[k] = 0.012 end)
                            end
                        else
                            local saved = backupGunStats[fullPath]
                            if saved then
                                pcall(function() saved.tbl[saved.key] = saved.val end)
                            end
                        end
                    end
                elseif type(v) == "boolean" and keyStr:lower() == "auto" then
                    if enable then
                        if backupGunStats[fullPath] == nil then
                            backupGunStats[fullPath] = { tbl = tbl, key = k, val = v }
                        end
                        pcall(function() tbl[k] = true end)
                    else
                        local saved = backupGunStats[fullPath]
                        if saved then
                            pcall(function() saved.tbl[saved.key] = saved.val end)
                        end
                    end
                end
            end
        end

        for idx, modTbl in ipairs(targets) do
            if type(modTbl) == "table" then
                walkAndPatch(modTbl, "MOD_" .. tostring(idx))
                gunsPatched = enable
            end
        end
    end

    local function resetGunLoopTimers()
        if type(getgc) ~= "function" then return end
        local ok, gcList = pcall(getgc, true)
        if not ok or type(gcList) ~= "table" then return end

        for _, obj in ipairs(gcList) do
            if type(obj) == "table" then
                for k, v in pairs(obj) do
                    if type(k) == "string" and type(v) == "number" then
                        local low = k:lower()
                        if (low == "cooldown" or low == "firetimer" or low == "shotcooldown" or low == "firedelay" or low == "cd") and v > 0.015 then
                            pcall(function() obj[k] = 0.01 end)
                        end
                    end
                end
            end
        end
    end

    local sharedEnv = (getgenv and getgenv()) or _G
    sharedEnv._PK_PZ2D_RapidState = state

    if not sharedEnv._PK_PZ2D_RemoteHooked then
        sharedEnv._PK_PZ2D_RemoteHooked = true
        pcall(function()
            local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
            local reqRemote = remotesFolder and remotesFolder:FindFirstChild("Request")
            local matchRemote = remotesFolder and remotesFolder:FindFirstChild("MatchEvents")

            if type(hookfunction) == "function" and reqRemote and reqRemote:IsA("RemoteEvent") then
                local isBursting = false
                local oldFireServer
                oldFireServer = hookfunction(reqRemote.FireServer, function(self, ...)
                    local st = sharedEnv._PK_PZ2D_RapidState
                    if not checkcaller() and not isBursting and st and st.RapidFireEnabled then
                        if self == reqRemote or self == matchRemote then
                            local args = { ... }
                            local firstArg = tostring(args[1] or ""):lower()
                            if firstArg:find("shoot", 1, true)
                                or firstArg:find("fire", 1, true)
                                or firstArg:find("bullet", 1, true)
                                or firstArg:find("hit", 1, true)
                                or firstArg:find("attack", 1, true)
                            then
                                isBursting = true
                                local extra = math.clamp((st.BurstMultiplier or 4) - 1, 1, 8)
                                task.spawn(function()
                                    for _ = 1, extra do
                                        pcall(oldFireServer, self, unpack(args))
                                    end
                                end)
                                isBursting = false
                            end
                        end
                    end
                    return oldFireServer(self, ...)
                end)
            end
        end)
    end

    local rapidTimer = 0
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.RapidFireEnabled then return end
        rapidTimer += dt
        if rapidTimer >= 0.45 then
            rapidTimer = 0
            if not gunsPatched then
                applyGunsPatch(true)
            end
            resetGunLoopTimers()
        end
    end))

    -- ======================================================
    -- 5. ANTARMUKA MENU TAB (PAPMA KEUH)
    -- ======================================================
    if ctx and ctx.CreateTab then
        local page = ctx.CreateTab("Pixel Shooter", "👾", 10)

        local _, statusBannerLbl = ctx.AddInfoBanner(
            page,
            "Menghubungkan ke engine 2D Pixel...",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshBanner()
            if not statusBannerLbl then return end
            local h = findPlayerPositionHandle()
            local px, py = readHandlePos(h)
            local coordText = (h and px and py)
                and string.format("%s (%.0f, %.0f)", h.label, px, py)
                or "Mencari posisi pemain..."

            local active = {}
            if state.PixelFlyEnabled then
                table.insert(active, state.SpeedBoostEnabled and "Hover-Fly Cepat" or "Hover-Fly")
            elseif state.SpeedBoostEnabled then
                table.insert(active, "Speed Boost")
            end
            if state.RapidFireEnabled then
                table.insert(active, "Ultra Rapid Fire")
            end

            if #active > 0 then
                statusBannerLbl.TextColor3 = ctx.Theme.Success
                statusBannerLbl.Text = string.format("%s • %s", table.concat(active, " + "), coordText)
            else
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Engine 2D Siap • " .. coordText
            end
        end

        local uiTimer = 0
        trackConn(RunService.Heartbeat:Connect(function(dt)
            uiTimer += dt
            if uiTimer >= 0.6 then
                uiTimer = 0
                refreshBanner()
            end
        end))

        ctx.AddSectionHeader(page, "Gerakan & Tembus Batasan 2D")

        ctx.AddToggle(page, "Pixel Hover-Fly (Noclip)", "Melayang di atas bayangan & menembus tembok batasan 2D", false, function(v)
            setPixelFly(v)
            refreshBanner()
        end)

        ctx.AddToggle(page, "Speed Boost Terbang", "Gandakan kecepatan gerak melayang di arena", false, function(v)
            state.SpeedBoostEnabled = v
            refreshBanner()
        end)

        ctx.AddSectionHeader(page, "Senjata & Serangan")

        ctx.AddToggle(page, "Ultra Rapid Fire", "Bypass cooldown Defs.Guns & GunLoops untuk tembakan super cepat", false, function(v)
            state.RapidFireEnabled = v
            sharedEnv._PK_PZ2D_RapidState = state
            applyGunsPatch(v)
            if v then
                resetGunLoopTimers()
            end
            refreshBanner()
        end)
    else
        setPixelFly(true)
        state.RapidFireEnabled = true
        applyGunsPatch(true)
    end

    if ctx and ctx.RegisterCleanup then
        ctx.RegisterCleanup(function()
            setPixelFly(false)
            state.SpeedBoostEnabled = false
            state.RapidFireEnabled = false
            sharedEnv._PK_PZ2D_RapidState = state
            applyGunsPatch(false)
            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end
