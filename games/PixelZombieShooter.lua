--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER (2D ENGINE)
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Arsitektur Target:
    - PlayerGui (GameView.World.Players & GameGround.World.Shade)
    - ReplicatedStorage.Shared.MapGeometry (Noclip Tembok 2D)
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
        BaseFlySpeed = 240,   -- piksel/detik saat melayang
        BoostFlySpeed = 480,  -- piksel/detik saat speed boost aktif
        HoverLiftPx = 22,     -- ketinggian melayang visual (piksel di atas bayangan)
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
    -- 1. HOOK MAPGEOMETRY (NOCLIP TEMBOK & BATASAN ARENA 2D)
    -- ======================================================
    local mapGeoHooked = false
    local function installMapGeometryNoclip()
        if mapGeoHooked then return end
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        local mapGeoMod = sharedFolder and sharedFolder:FindFirstChild("MapGeometry")
        local mapGeo = safeRequire(mapGeoMod)

        if type(mapGeo) == "table" and makeTableWritable(mapGeo) then
            mapGeoHooked = true
            for fnName, fnVal in pairs(mapGeo) do
                if type(fnVal) == "function" then
                    local low = tostring(fnName):lower()
                    local origFn = fnVal

                    mapGeo[fnName] = function(...)
                        if not state.PixelFlyEnabled then
                            return origFn(...)
                        end

                        -- Cek apakah pemanggilan berasal dari kontrol gerak pemain (bukan peluru/musuh)
                        local callerSrc = ""
                        if type(debug) == "table" and type(debug.info) == "function" then
                            local okS, s = pcall(debug.info, 2, "s")
                            if okS and type(s) == "string" then
                                callerSrc = s:lower()
                            end
                        end

                        local isPlayerMove = callerSrc:find("localcontroller", 1, true)
                            or callerSrc:find("controls", 1, true)
                            or callerSrc:find("platformer", 1, true)
                            or callerSrc:find("player", 1, true)
                            or callerSrc == ""

                        if isPlayerMove then
                            -- Bypass fungsi pengecekan tabrakan boolean
                            if low:find("block", 1, true)
                                or low:find("wall", 1, true)
                                or low:find("hit", 1, true)
                                or low:find("solid", 1, true)
                                or low:find("intersect", 1, true)
                                or low:find("overlap", 1, true)
                            then
                                return false
                            end

                            -- Bypass fungsi resolusi gerakan / clamp batas peta (kembalikan target x,y tanpa tertahan)
                            if low:find("resolve", 1, true)
                                or low:find("move", 1, true)
                                or low:find("slide", 1, true)
                                or low:find("collide", 1, true)
                                or low:find("clamp", 1, true)
                                or low:find("push", 1, true)
                            then
                                local args = { ... }
                                -- Pola umum: (map, x, y, ...) atau (x, y, ...)
                                if type(args[1]) == "table" and type(args[2]) == "number" and type(args[3]) == "number" then
                                    return args[2], args[3]
                                elseif type(args[1]) == "number" and type(args[2]) == "number" then
                                    return args[1], args[2]
                                elseif typeof(args[2]) == "Vector2" then
                                    return args[2]
                                elseif typeof(args[1]) == "Vector2" then
                                    return args[1]
                                end
                            end
                        end

                        return origFn(...)
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 2. PELACAK KOORDINAT (X, Y) PEMAIN DI MEMORI & SPRITE 2D
    -- ======================================================
    local cachedPlayerStateTbl = nil
    local lastStateScan = 0

    local function findLocalPlayerStateTable()
        if cachedPlayerStateTbl and type(cachedPlayerStateTbl.x) == "number" and type(cachedPlayerStateTbl.y) == "number" then
            return cachedPlayerStateTbl
        end
        cachedPlayerStateTbl = nil

        local now = os.clock()
        if (now - lastStateScan) < 0.5 then
            return nil
        end
        lastStateScan = now

        if type(getgc) ~= "function" then return nil end
        local ok, gcList = pcall(getgc, true)
        if not ok or type(gcList) ~= "table" then return nil end

        -- Prioritas 1: Cari upvalue di fungsi milik LocalController / Controls
        if type(debug) == "table" and type(debug.getupvalues) == "function" and type(debug.info) == "function" then
            for _, fn in ipairs(gcList) do
                if type(fn) == "function" then
                    local okS, src = pcall(debug.info, fn, "s")
                    if okS and type(src) == "string" then
                        local sLow = src:lower()
                        if sLow:find("localcontroller", 1, true) or sLow:find("controls", 1, true) then
                            local okUp, ups = pcall(debug.getupvalues, fn)
                            if okUp and type(ups) == "table" then
                                for _, val in pairs(ups) do
                                    if type(val) == "table" and type(val.x) == "number" and type(val.y) == "number" then
                                        if val.mode ~= "follow" then
                                            cachedPlayerStateTbl = val
                                            return val
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Prioritas 2: Pindai tabel entitas yang memiliki x, y tetapi bukan pet (mode="follow")
        for _, obj in ipairs(gcList) do
            if type(obj) == "table" and type(obj.x) == "number" and type(obj.y) == "number" then
                if obj.mode ~= "follow" and (obj.facing ~= nil or obj.moving ~= nil or obj.vx ~= nil or obj.speed ~= nil or obj.hp ~= nil) then
                    cachedPlayerStateTbl = obj
                    return obj
                end
            end
        end

        return nil
    end

    -- Temukan frame visual pemain lokal di PlayerGui -> GameView -> World -> Players
    local function findLocalPlayer2DVisual()
        local gameView = playerGui:FindFirstChild("GameView")
        local world = gameView and gameView:FindFirstChild("World")
        local playersLayer = world and world:FindFirstChild("Players")
        if not playersLayer then return nil end

        local byUserId = playersLayer:FindFirstChild(tostring(player.UserId))
        if byUserId and byUserId:IsA("GuiObject") then
            return byUserId
        end

        local byName = playersLayer:FindFirstChild(player.Name) or playersLayer:FindFirstChild(player.DisplayName)
        if byName and byName:IsA("GuiObject") then
            return byName
        end

        -- Fallback: container pemain lokal biasanya berada tepat di tengah viewport
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local screenCenter = vp * 0.5
        local bestGui = nil
        local bestDist = 80

        for _, child in ipairs(playersLayer:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible then
                local center = child.AbsolutePosition + (child.AbsoluteSize * 0.5)
                local d = (center - screenCenter).Magnitude
                if d < bestDist then
                    bestDist = d
                    bestGui = child
                end
            end
        end

        return bestGui
    end

    -- ======================================================
    -- 3. LOOP PIXEL HOVER-FLY (GERAK TEMBUS TEMBOK + EFEK MELAYANG)
    -- ======================================================
    local HOVER_RENDER_BIND = "PK_Pixel2D_HoverVisual"
    local hoverPhase = 0
    local currentLift = 0
    local lastVisualFrame = nil
    local lastAppliedLift = 0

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

        -- Dukungan analog sentuh HP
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

            -- RenderPriority.Last + 100: Mengangkat sprite pemain di GameView.World.Players di atas bayangannya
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

    -- Geser langsung koordinat (x, y) di memori LocalController agar menembus seluruh tembok 2D
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.PixelFlyEnabled then return end

        installMapGeometryNoclip()
        local pState = findLocalPlayerStateTable()
        if not pState then return end

        local mx, my = get2DMoveVector()
        if mx ~= 0 or my ~= 0 then
            local speed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed
            pState.x = pState.x + (mx * speed * dt)
            pState.y = pState.y + (my * speed * dt)
            if mx > 0.1 then
                pState.facing = 1
            elseif mx < -0.1 then
                pState.facing = -1
            end
        end
    end))

    -- ======================================================
    -- 4. ULTRA RAPID FIRE (PATCH DEFS.GUNS, GUNLOOPS & REMOTES)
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
                            -- Jika nilai awal besar (> 3), berarti satuan peluru/detik (RPS/RPM); jika kecil, berarti jeda detik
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

    -- Nolkan timer tembakan di upvalue GunLoops / LocalController secara berkala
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

    -- Gandakan paket tembakan pada Remotes.Request & Remotes.MatchEvents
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
            local pState = findLocalPlayerStateTable()
            local coordText = pState
                and string.format("Pos 2D: (%.0f, %.0f)", pState.x, pState.y)
                or "Mencari koordinat 2D..."

            local active = {}
            if state.PixelFlyEnabled then
                table.insert(active, state.SpeedBoostEnabled and "Hover-Fly Cepat" or "Hover-Fly")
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
            state.RapidFireEnabled = false
            sharedEnv._PK_PZ2D_RapidState = state
            applyGunsPatch(false)
            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end
