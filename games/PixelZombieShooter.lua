--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER (2D ENGINE)
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Arsitektur Target:
    - PlayerGui (GameView.World.Players & GameGround.World.Shade)
    - ReplicatedStorage.Shared.MapGeometry (Data-Level Noclip, Zero Freeze)
    - ReplicatedStorage.Shared.Defs.Player & Stats (Speed Boost)
    - ReplicatedStorage.Shared.Defs.Guns & GunLoops (Ultra Rapid Fire)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")

    local player = (ctx and ctx.Player) or Players.LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")

    local state = {
        PixelFlyEnabled = false,
        SpeedBoostEnabled = false,
        SpeedMultiplier = 2.25,
        HoverLiftPx = 22,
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
    -- 1. DATA-LEVEL NOCLIP MAPGEOMETRY (TANPA HOOK FUNGSI)
    -- ======================================================
    local backedUpGeoTables = {}
    local backedUpGeoBounds = {}

    local OBSTACLE_TABLE_KEYS = {
        walls = true, wall = true, segments = true, rects = true,
        boxes = true, colliders = true, collision = true, obstacles = true,
        barriers = true, blockers = true, edges = true, solids = true,
        pits = true, voids = true, holes = true, gaps = true,
        nowalk = true, blocked = true, bounds = true, polygons = true
    }

    local MIN_BOUND_KEYS = { minx = true, miny = true, left = true, top = true, x1 = true, y1 = true }
    local MAX_BOUND_KEYS = { maxx = true, maxy = true, right = true, bottom = true, x2 = true, y2 = true }

    local function isMapGeoTable(tbl)
        if type(tbl) ~= "table" then return false end
        local hits = 0
        for k, v in pairs(tbl) do
            if type(k) == "string" then
                local low = k:lower()
                if OBSTACLE_TABLE_KEYS[low] and type(v) == "table" then
                    hits += 1
                elseif (MIN_BOUND_KEYS[low] or MAX_BOUND_KEYS[low]) and type(v) == "number" then
                    hits += 1
                end
            end
        end
        return hits >= 1
    end

    local function applyDataNoclip(enable)
        if enable then
            local candidates = {}
            local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
            if sharedFolder then
                local mg = safeRequire(sharedFolder:FindFirstChild("MapGeometry"))
                local pl = safeRequire(sharedFolder:FindFirstChild("Platformer"))
                if type(mg) == "table" then table.insert(candidates, mg) end
                if type(pl) == "table" then table.insert(candidates, pl) end
            end

            if type(getgc) == "function" then
                local ok, gcList = pcall(getgc, true)
                if ok and type(gcList) == "table" then
                    for _, obj in ipairs(gcList) do
                        if type(obj) == "table" and isMapGeoTable(obj) then
                            table.insert(candidates, obj)
                        end
                    end
                end
            end

            for _, tbl in ipairs(candidates) do
                if makeTableWritable(tbl) then
                    for k, v in pairs(tbl) do
                        if type(k) == "string" then
                            local low = k:lower()
                            if OBSTACLE_TABLE_KEYS[low] and type(v) == "table" and #v > 0 then
                                local exists = false
                                for _, entry in ipairs(backedUpGeoTables) do
                                    if entry.tbl == tbl and entry.key == k then
                                        exists = true
                                        break
                                    end
                                end
                                if not exists then
                                    table.insert(backedUpGeoTables, { tbl = tbl, key = k, orig = v })
                                    pcall(function() tbl[k] = {} end)
                                end
                            elseif MIN_BOUND_KEYS[low] and type(v) == "number" and v > -50000 then
                                local exists = false
                                for _, entry in ipairs(backedUpGeoBounds) do
                                    if entry.tbl == tbl and entry.key == k then
                                        exists = true
                                        break
                                    end
                                end
                                if not exists then
                                    table.insert(backedUpGeoBounds, { tbl = tbl, key = k, orig = v })
                                    pcall(function() tbl[k] = -50000 end)
                                end
                            elseif MAX_BOUND_KEYS[low] and type(v) == "number" and v < 50000 then
                                local exists = false
                                for _, entry in ipairs(backedUpGeoBounds) do
                                    if entry.tbl == tbl and entry.key == k then
                                        exists = true
                                        break
                                    end
                                end
                                if not exists then
                                    table.insert(backedUpGeoBounds, { tbl = tbl, key = k, orig = v })
                                    pcall(function() tbl[k] = 50000 end)
                                end
                            end
                        end
                    end
                end
            end
        else
            for _, entry in ipairs(backedUpGeoTables) do
                pcall(function()
                    if makeTableWritable(entry.tbl) then
                        entry.tbl[entry.key] = entry.orig
                    end
                end)
            end
            table.clear(backedUpGeoTables)

            for _, entry in ipairs(backedUpGeoBounds) do
                pcall(function()
                    if makeTableWritable(entry.tbl) then
                        entry.tbl[entry.key] = entry.orig
                    end
                end)
            end
            table.clear(backedUpGeoBounds)
        end
    end

    -- ======================================================
    -- 2. SPEED BOOST BERBASIS DATA (DEFS.PLAYER & STATS)
    -- ======================================================
    local backupSpeedStats = {}

    local SPEED_KEYS = {
        speed = true, walkspeed = true, movespeed = true,
        runspeed = true, basespeed = true, maxspeed = true,
        dashspeed = true, speedmult = true, movespeedmult = true
    }

    local function applySpeedPatch(enable)
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        if not sharedFolder then return end

        local defsFolder = sharedFolder:FindFirstChild("Defs")
        local targets = {
            safeRequire(defsFolder and defsFolder:FindFirstChild("Player")),
            safeRequire(sharedFolder:FindFirstChild("Stats")),
        }

        local function walkSpeedTable(tbl, prefix)
            if type(tbl) ~= "table" then return end
            makeTableWritable(tbl)
            for k, v in pairs(tbl) do
                local keyStr = tostring(k)
                local fullKey = prefix .. "." .. keyStr
                if type(v) == "table" then
                    walkSpeedTable(v, fullKey)
                elseif type(v) == "number" then
                    local low = keyStr:lower()
                    if SPEED_KEYS[low] and v > 0 and v < 5000 then
                        if enable then
                            if backupSpeedStats[fullKey] == nil then
                                backupSpeedStats[fullKey] = { tbl = tbl, key = k, val = v }
                            end
                            pcall(function()
                                tbl[k] = backupSpeedStats[fullKey].val * state.SpeedMultiplier
                            end)
                        else
                            local saved = backupSpeedStats[fullKey]
                            if saved then
                                pcall(function() saved.tbl[saved.key] = saved.val end)
                            end
                        end
                    end
                end
            end
        end

        for idx, modTbl in ipairs(targets) do
            if type(modTbl) == "table" then
                walkSpeedTable(modTbl, "SPD_" .. tostring(idx))
            end
        end

        if not enable then
            table.clear(backupSpeedStats)
        end
    end

    -- ======================================================
    -- 3. HOVER VISUAL IDEMPOTEN PADA CHILD SPRITE (ZERO STUTTER)
    -- ======================================================
    local hoverPhase = 0
    local currentLift = 0
    local liftedSprites = {} -- [GuiObject] = UDim2 (posisi dasar asli)

    local function findLocalPlayerContainer()
        local gameView = playerGui:FindFirstChild("GameView")
        local world = gameView and gameView:FindFirstChild("World")
        local playersLayer = world and world:FindFirstChild("Players")
        if not playersLayer then return nil end

        local byId = playersLayer:FindFirstChild(tostring(player.UserId))
        if byId and byId:IsA("GuiObject") then return byId end

        local byName = playersLayer:FindFirstChild(player.Name) or playersLayer:FindFirstChild(player.DisplayName)
        if byName and byName:IsA("GuiObject") then return byName end

        local visibleList = {}
        for _, child in ipairs(playersLayer:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible then
                table.insert(visibleList, child)
            end
        end

        if #visibleList == 1 then
            return visibleList[1]
        end

        for _, child in ipairs(visibleList) do
            local hasAllyName = false
            for _, desc in ipairs(child:GetDescendants()) do
                if desc:IsA("TextLabel") and desc.Visible and #desc.Text > 0 then
                    hasAllyName = true
                    break
                end
            end
            if not hasAllyName then
                return child
            end
        end

        return visibleList[1]
    end

    local function restoreAllSprites()
        for sprite, basePos in pairs(liftedSprites) do
            if sprite and sprite.Parent then
                sprite.Position = basePos
            end
        end
        table.clear(liftedSprites)
        currentLift = 0
    end

    -- Mengangkat child ImageLabel di dalam kontainer pemain tanpa pernah mengubah posisi kontainer induk
    trackConn(RunService.RenderStepped:Connect(function(dt)
        if not state.PixelFlyEnabled then
            if next(liftedSprites) ~= nil then
                restoreAllSprites()
            end
            return
        end

        local container = findLocalPlayerContainer()
        if not container then return end

        hoverPhase += dt * 4.0
        local targetLift = state.HoverLiftPx + (math.sin(hoverPhase) * 3.0)
        currentLift += (targetLift - currentLift) * math.min(1, dt * 12)
        local liftPx = math.floor(currentLift + 0.5)

        for _, child in ipairs(container:GetChildren()) do
            if child:IsA("ImageLabel") and child.Visible then
                if liftedSprites[child] == nil then
                    liftedSprites[child] = child.Position
                end
                local basePos = liftedSprites[child]
                child.Position = UDim2.new(
                    basePos.X.Scale,
                    basePos.X.Offset,
                    basePos.Y.Scale,
                    basePos.Y.Offset - liftPx
                )
            end
        end
    end))

    local noclipRefreshTimer = 0
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.PixelFlyEnabled then return end
        noclipRefreshTimer += dt
        if noclipRefreshTimer >= 1.0 then
            noclipRefreshTimer = 0
            applyDataNoclip(true)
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
            "Engine 2D Siap • Pilih fitur di bawah",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshBanner()
            if not statusBannerLbl then return end
            local active = {}
            if state.PixelFlyEnabled then
                table.insert(active, string.format("Hover-Fly (%d objek)", #backedUpGeoTables + #backedUpGeoBounds))
            end
            if state.SpeedBoostEnabled then
                table.insert(active, string.format("Speed %.2fx", state.SpeedMultiplier))
            end
            if state.RapidFireEnabled then
                table.insert(active, "Ultra Rapid Fire")
            end

            if #active > 0 then
                statusBannerLbl.TextColor3 = ctx.Theme.Success
                statusBannerLbl.Text = "Aktif: " .. table.concat(active, " • ")
            else
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Engine 2D Siap • Pilih fitur di bawah"
            end
        end

        ctx.AddSectionHeader(page, "Gerakan & Tembus Batasan 2D")

        ctx.AddToggle(page, "Pixel Hover-Fly (Noclip)", "Melayang di atas bayangan & menembus tembok batasan 2D", false, function(v)
            state.PixelFlyEnabled = v
            hoverPhase = 0
            applyDataNoclip(v)
            if not v then
                restoreAllSprites()
            end
            refreshBanner()
        end)

        ctx.AddToggle(page, "Speed Boost Terbang", "Gandakan kecepatan gerak karakter di arena", false, function(v)
            state.SpeedBoostEnabled = v
            applySpeedPatch(v)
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
        state.PixelFlyEnabled = true
        applyDataNoclip(true)
        state.SpeedBoostEnabled = true
        applySpeedPatch(true)
        state.RapidFireEnabled = true
        applyGunsPatch(true)
    end

    if ctx and ctx.RegisterCleanup then
        ctx.RegisterCleanup(function()
            state.PixelFlyEnabled = false
            applyDataNoclip(false)
            restoreAllSprites()
            state.SpeedBoostEnabled = false
            applySpeedPatch(false)
            state.RapidFireEnabled = false
            sharedEnv._PK_PZ2D_RapidState = state
            applyGunsPatch(false)
            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end
