--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER (2D ENGINE)
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Arsitektur Target:
    - ReplicatedStorage.Shared.MapGeometry:resolvePlayer (Noclip & Speed)
    - PlayerGui.GameView.World.Players (UIPadding Hover Lift)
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
    -- 1. HOOK MAPGEOMETRY:RESOLVEPLAYER (NOCLIP & SPEED BOOST)
    -- ======================================================
    local mapGeoHooked = false

    local function isCallerEnemyOrProjectile()
        if type(debug) ~= "table" or type(debug.info) ~= "function" then
            return false
        end
        for level = 2, 6 do
            local okS, s = pcall(debug.info, level, "s")
            if okS and type(s) == "string" then
                local low = s:lower()
                if low:find("localcontroller", 1, true)
                    or low:find("controls", 1, true)
                    or low:find("player", 1, true)
                then
                    return false
                elseif low:find("enemy", 1, true)
                    or low:find("zombie", 1, true)
                    or low:find("bullet", 1, true)
                    or low:find("projectile", 1, true)
                    or low:find("boss", 1, true)
                    or low:find("mob", 1, true)
                then
                    return true
                end
            end
        end
        return false
    end

    local function computeDesiredStep(a1, a2, a3, a4, mult)
        mult = mult or 1
        -- Pola Vector2: (pos, deltaOrTarget, ...)
        if typeof(a1) == "Vector2" then
            if typeof(a2) == "Vector2" then
                local isDelta = (a2.Magnitude <= 60) and ((a1 - a2).Magnitude > 60)
                if isDelta then
                    return a1 + (a2 * mult), true
                else
                    local delta = a2 - a1
                    return a1 + (delta * mult), true
                end
            end
            return a1, true
        end

        -- Pola Angka 4 argumen: (x, y, dx, dy) atau (x, y, targetX, targetY)
        if type(a1) == "number" and type(a2) == "number" and type(a3) == "number" and type(a4) == "number" then
            local isDelta = (math.abs(a3) <= 60 and math.abs(a4) <= 60)
                and (math.abs(a1 - a3) > 60 or math.abs(a2 - a4) > 60)
            if isDelta then
                return a1 + (a3 * mult), a2 + (a4 * mult), false
            else
                local dx = a3 - a1
                local dy = a4 - a2
                return a1 + (dx * mult), a2 + (dy * mult), false
            end
        end

        -- Pola Angka 2 argumen: (x, y, radius?)
        if type(a1) == "number" and type(a2) == "number" then
            return a1, a2, false
        end

        return nil
    end

    local function installMapGeometryHooks()
        if mapGeoHooked then return end
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        local mapGeoMod = sharedFolder and sharedFolder:FindFirstChild("MapGeometry")
        local mapGeo = safeRequire(mapGeoMod)
        if type(mapGeo) ~= "table" then return end

        mapGeoHooked = true
        local targets = { mapGeo }
        if type(mapGeo.__index) == "table" and mapGeo.__index ~= mapGeo then
            table.insert(targets, mapGeo.__index)
        end

        for _, tbl in ipairs(targets) do
            makeTableWritable(tbl)

            -- A. Hook metode utama pergerakan pemain: resolvePlayer & keepOnFloor
            for _, moveFnName in ipairs({ "resolvePlayer", "keepOnFloor", "walkTo", "walkLine" }) do
                local origFn = tbl[moveFnName]
                if type(origFn) == "function" then
                    local wrappedMove = function(self, a1, a2, a3, a4, a5, ...)
                        local flyOn = state.PixelFlyEnabled
                        local spdOn = state.SpeedBoostEnabled

                        if not flyOn and not spdOn then
                            return origFn(self, a1, a2, a3, a4, a5, ...)
                        end

                        local mult = spdOn and state.SpeedMultiplier or 1

                        -- Jika hanya Speed Boost yang aktif (Noclip mati): kalikan langkah lalu tetap lewatkan ke origFn agar dinding tetap solid
                        if not flyOn and spdOn then
                            if typeof(a1) == "Vector2" and typeof(a2) == "Vector2" then
                                local targetVec = computeDesiredStep(a1, a2, nil, nil, mult)
                                local isDelta = (a2.Magnitude <= 60) and ((a1 - a2).Magnitude > 60)
                                local nextArg2 = isDelta and (a2 * mult) or targetVec
                                return origFn(self, a1, nextArg2, a3, a4, a5, ...)
                            elseif type(a1) == "number" and type(a2) == "number" and type(a3) == "number" and type(a4) == "number" then
                                local tx, ty = computeDesiredStep(a1, a2, a3, a4, mult)
                                local isDelta = (math.abs(a3) <= 60 and math.abs(a4) <= 60)
                                    and (math.abs(a1 - a3) > 60 or math.abs(a2 - a4) > 60)
                                if isDelta then
                                    return origFn(self, a1, a2, a3 * mult, a4 * mult, a5, ...)
                                else
                                    return origFn(self, a1, a2, tx, ty, a5, ...)
                                end
                            end
                            return origFn(self, a1, a2, a3, a4, a5, ...)
                        end

                        -- Jika Pixel Hover-Fly (Noclip) aktif: jalankan origFn untuk menjaga state peta tetap sinkron, lalu kembalikan koordinat bebas hambatan
                        local r1, r2, r3, r4 = origFn(self, a1, a2, a3, a4, a5, ...)
                        local tx, ty, isVec2 = computeDesiredStep(a1, a2, a3, a4, mult)
                        if isVec2 and typeof(tx) == "Vector2" then
                            return tx, r2, r3, r4
                        elseif type(tx) == "number" and type(ty) == "number" then
                            return tx, ty, r3, r4
                        end
                        return r1, r2, r3, r4
                    end

                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, origFn, wrappedMove)
                        if okH and old then
                            origFn = old
                        else
                            pcall(function() tbl[moveFnName] = wrappedMove end)
                        end
                    else
                        pcall(function() tbl[moveFnName] = wrappedMove end)
                    end
                end
            end

            -- B. Hook fungsi pendorong keluar tembok agar tidak menarik balik pemain saat Noclip aktif
            for _, pushFnName in ipairs({ "pushOut", "pushOutOfTiles", "pushOutBlockers", "pushOutOfBox", "unstick" }) do
                local origPush = tbl[pushFnName]
                if type(origPush) == "function" then
                    local wrappedPush = function(self, a1, a2, ...)
                        if state.PixelFlyEnabled and not isCallerEnemyOrProjectile() then
                            if typeof(a1) == "Vector2" then
                                return a1
                            elseif type(a1) == "number" and type(a2) == "number" then
                                return a1, a2
                            end
                        end
                        return origPush(self, a1, a2, ...)
                    end

                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, origPush, wrappedPush)
                        if okH and old then
                            origPush = old
                        else
                            pcall(function() tbl[pushFnName] = wrappedPush end)
                        end
                    else
                        pcall(function() tbl[pushFnName] = wrappedPush end)
                    end
                end
            end

            -- C. Hook pengecekan tile terblokir khusus untuk pergerakan pemain (musuh/peluru tetap normal)
            for _, blockFnName in ipairs({ "onBlockedTile", "onWallTile", "tileBlockedAt", "isSolid" }) do
                local origBlock = tbl[blockFnName]
                if type(origBlock) == "function" then
                    local wrappedBlock = function(self, ...)
                        if state.PixelFlyEnabled and not isCallerEnemyOrProjectile() then
                            return false
                        end
                        return origBlock(self, ...)
                    end

                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, origBlock, wrappedBlock)
                        if okH and old then
                            origBlock = old
                        else
                            pcall(function() tbl[blockFnName] = wrappedBlock end)
                        end
                    else
                        pcall(function() tbl[blockFnName] = wrappedBlock end)
                    end
                end
            end

            -- D. Hook pengecekan area pijakan valid (canStand / isWalkable / touchesBridge)
            for _, walkFnName in ipairs({ "canStand", "isWalkable", "touchesBridge", "walkClear" }) do
                local origWalk = tbl[walkFnName]
                if type(origWalk) == "function" then
                    local wrappedWalk = function(self, ...)
                        if state.PixelFlyEnabled and not isCallerEnemyOrProjectile() then
                            return true
                        end
                        return origWalk(self, ...)
                    end

                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, origWalk, wrappedWalk)
                        if okH and old then
                            origWalk = old
                        else
                            pcall(function() tbl[walkFnName] = wrappedWalk end)
                        end
                    else
                        pcall(function() tbl[walkFnName] = wrappedWalk end)
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 2. HOVER VISUAL HALUS DENGAN UIPADDING (ZERO STUTTER)
    -- ======================================================
    local hoverPhase = 0
    local currentLift = 0
    local activeHoverPadding = nil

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

    local function clearHoverPadding()
        if activeHoverPadding then
            pcall(function() activeHoverPadding:Destroy() end)
            activeHoverPadding = nil
        end
        currentLift = 0
    end

    -- UIPadding mengangkat seluruh sprite di dalam kontainer pemain di atas bayangan tanpa mengubah Position game
    trackConn(RunService.RenderStepped:Connect(function(dt)
        if not state.PixelFlyEnabled then
            if activeHoverPadding then
                clearHoverPadding()
            end
            return
        end

        local container = findLocalPlayerContainer()
        if not container then return end

        if not activeHoverPadding or activeHoverPadding.Parent ~= container then
            clearHoverPadding()
            local pad = Instance.new("UIPadding")
            pad.Name = "PK_HoverPadding"
            pad.Parent = container
            activeHoverPadding = pad
        end

        hoverPhase += dt * 4.0
        local targetLift = state.HoverLiftPx + (math.sin(hoverPhase) * 3.5)
        currentLift += (targetLift - currentLift) * math.min(1, dt * 12)

        local liftPx = math.floor(currentLift + 0.5)
        activeHoverPadding.PaddingTop = UDim.new(0, -liftPx)
        activeHoverPadding.PaddingBottom = UDim.new(0, liftPx)
    end))

    -- ======================================================
    -- 3. ULTRA RAPID FIRE (DIPERTAHANKAN 100% SEPERTI SEBELUMNYA)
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
    -- 4. ANTARMUKA MENU TAB (PAPMA KEUH)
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
                table.insert(active, "Hover-Fly (Noclip)")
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
            if v then
                installMapGeometryHooks()
            else
                clearHoverPadding()
            end
            refreshBanner()
        end)

        ctx.AddToggle(page, "Speed Boost Terbang", "Gandakan kecepatan gerak karakter di arena", false, function(v)
            state.SpeedBoostEnabled = v
            if v then
                installMapGeometryHooks()
            end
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
        installMapGeometryHooks()
        state.PixelFlyEnabled = true
        state.SpeedBoostEnabled = true
        state.RapidFireEnabled = true
        applyGunsPatch(true)
    end

    if ctx and ctx.RegisterCleanup then
        ctx.RegisterCleanup(function()
            state.PixelFlyEnabled = false
            state.SpeedBoostEnabled = false
            clearHoverPadding()
            state.RapidFireEnabled = false
            sharedEnv._PK_PZ2D_RapidState = state
            applyGunsPatch(false)
            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end
