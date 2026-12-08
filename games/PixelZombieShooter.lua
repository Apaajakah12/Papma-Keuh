--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER (2D ENGINE)
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Arsitektur Target:
    - PlayerGui (GameView.World.Players & GameGround.World.Shade)
    - ReplicatedStorage.Shared.MapGeometry & Platformer (Delta Noclip)
    - Client.Match.LocalController & Controls (Authoritative State)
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
        BaseFlySpeed = 320,   -- piksel/detik saat melayang
        BoostFlySpeed = 680,  -- piksel/detik saat speed boost aktif
        HoverLiftPx = 26,     -- ketinggian melayang visual (piksel di atas bayangan)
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
    -- 1. DEEP HOOK MAPGEOMETRY & PLATFORMER (DELTA NOCLIP 2D)
    -- ======================================================
    local hookedFunctions = setmetatable({}, { __mode = "k" })
    local patchedGeoObjects = setmetatable({}, { __mode = "k" })
    local mapGeoInstalled = false

    local function isCallerEnemyOrBullet()
        if type(debug) ~= "table" or type(debug.info) ~= "function" then
            return false
        end
        for level = 2, 6 do
            local okS, s = pcall(debug.info, level, "s")
            if okS and type(s) == "string" then
                local low = s:lower()
                if low:find("localcontroller", 1, true)
                    or low:find("controls", 1, true)
                    or low:find("platformer", 1, true)
                then
                    return false
                elseif low:find("bullet", 1, true)
                    or low:find("projectile", 1, true)
                    or low:find("enemy", 1, true)
                    or low:find("zombie", 1, true)
                    or low:find("muzzle", 1, true)
                then
                    return true
                end
            end
        end
        return false
    end

    local function wrapCollisionFunc(fnName, origFn)
        local low = tostring(fnName):lower()
        return function(...)
            if not state.PixelFlyEnabled or isCallerEnemyOrBullet() then
                return origFn(...)
            end

            local args = { ... }

            -- Bypass pengecekan tabrakan dinding / jurang / batas atap
            if low:find("block", 1, true)
                or low:find("wall", 1, true)
                or low:find("solid", 1, true)
                or low:find("intersect", 1, true)
                or low:find("overlap", 1, true)
                or low:find("hit", 1, true)
                or low:find("segment", 1, true)
                or low:find("circle", 1, true)
                or low:find("box", 1, true)
                or low:find("void", 1, true)
                or low:find("fall", 1, true)
                or low:find("pit", 1, true)
                or low:find("obstacle", 1, true)
            then
                return false
            end

            -- Bypass pengecekan area valid/bebas (kembalikan true = bebas dilalui)
            if low:find("pass", 1, true)
                or low:find("free", 1, true)
                or low:find("clear", 1, true)
                or low:find("valid", 1, true)
                or low:find("walk", 1, true)
                or low:find("inside", 1, true)
                or low:find("can", 1, true)
                or low:find("allow", 1, true)
                or low:find("ground", 1, true)
                or low:find("floor", 1, true)
            then
                return true
            end

            -- Bypass resolusi tumbukan / clamp batas peta: SELALU pertahankan perpindahan (pos + delta)
            if low:find("resolve", 1, true)
                or low:find("move", 1, true)
                or low:find("slide", 1, true)
                or low:find("collide", 1, true)
                or low:find("clamp", 1, true)
                or low:find("push", 1, true)
                or low:find("constrain", 1, true)
                or low:find("step", 1, true)
                or low:find("bound", 1, true)
                or low:find("clip", 1, true)
                or low:find("sweep", 1, true)
            then
                for i = 1, math.min(#args, 4) do
                    if typeof(args[i]) == "Vector2" then
                        if typeof(args[i + 1]) == "Vector2" then
                            return args[i] + args[i + 1], false
                        end
                        return args[i], false
                    end
                end
                if type(args[1]) == "table" and type(args[2]) == "number" and type(args[3]) == "number" then
                    if type(args[4]) == "number" and type(args[5]) == "number" then
                        return args[2] + args[4], args[3] + args[5], false
                    end
                    return args[2], args[3], false
                elseif type(args[1]) == "number" and type(args[2]) == "number" then
                    if type(args[3]) == "number" and type(args[4]) == "number" then
                        return args[1] + args[3], args[2] + args[4], false
                    end
                    return args[1], args[2], false
                end
            end

            return origFn(...)
        end
    end

    local function hookGeoTableMethods(tbl, depth)
        depth = depth or 0
        if type(tbl) ~= "table" or depth > 2 or patchedGeoObjects[tbl] then return end
        patchedGeoObjects[tbl] = true
        makeTableWritable(tbl)

        for k, v in pairs(tbl) do
            local keyName = tostring(k)
            if type(v) == "function" and not hookedFunctions[v] then
                if keyName:lower() == "new" then
                    local origNew = v
                    local wrappedNew = function(...)
                        local instance = origNew(...)
                        if type(instance) == "table" then
                            hookGeoTableMethods(instance, depth + 1)
                            local mt = getmetatable(instance)
                            if type(mt) == "table" and type(mt.__index) == "table" then
                                hookGeoTableMethods(mt.__index, depth + 1)
                            end
                        end
                        return instance
                    end
                    hookedFunctions[wrappedNew] = true
                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, v, wrappedNew)
                        if okH and old then origNew = old else pcall(function() tbl[k] = wrappedNew end) end
                    else
                        pcall(function() tbl[k] = wrappedNew end)
                    end
                else
                    local origFn = v
                    local wrappedFn = wrapCollisionFunc(keyName, function(...)
                        return origFn(...)
                    end)
                    hookedFunctions[wrappedFn] = true
                    if type(hookfunction) == "function" then
                        local okH, old = pcall(hookfunction, v, wrappedFn)
                        if okH and old then
                            origFn = old
                            hookedFunctions[v] = true
                        else
                            pcall(function() tbl[k] = wrappedFn end)
                        end
                    else
                        pcall(function() tbl[k] = wrappedFn end)
                    end
                end
            end
        end

        local mt = getmetatable(tbl)
        if type(mt) == "table" and type(mt.__index) == "table" then
            hookGeoTableMethods(mt.__index, depth + 1)
        end
    end

    local function installMapGeometryNoclip()
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
        if sharedFolder then
            local mapGeo = safeRequire(sharedFolder:FindFirstChild("MapGeometry"))
            local platformer = safeRequire(sharedFolder:FindFirstChild("Platformer"))
            if type(mapGeo) == "table" then hookGeoTableMethods(mapGeo, 0) end
            if type(platformer) == "table" then hookGeoTableMethods(platformer, 0) end
        end

        if not mapGeoInstalled and type(getgc) == "function" then
            mapGeoInstalled = true
            local ok, gcList = pcall(getgc, true)
            if ok and type(gcList) == "table" then
                for _, obj in ipairs(gcList) do
                    if type(obj) == "table" and not patchedGeoObjects[obj] then
                        if (type(obj.walls) == "table" or type(obj.segments) == "table"
                            or type(obj.rects) == "table" or type(obj.walkable) == "table"
                            or type(obj.bridges) == "table" or type(obj.zones) == "table")
                        then
                            hookGeoTableMethods(obj, 0)
                        end
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 2. PELACAK POSISI SIMULASI ASLI DI LOCALCONTROLLER
    -- ======================================================
    local cachedPosHandle = nil
    local cachedLocalViewGui = nil
    local lastPosScan = 0

    local function isValidWorldCoord(val)
        return type(val) == "number" and val == val and math.abs(val) < 100000
    end

    -- Tabel PlayerViews mengandung referensi GuiObject; tabel simulasi LocalController tidak
    local function hasGuiReference(tbl)
        for _, v in pairs(tbl) do
            if typeof(v) == "Instance" and v:IsA("GuiObject") then
                return true
            end
        end
        return false
    end

    local function findAuthoritativePlayerHandle()
        if cachedPosHandle then
            local k = cachedPosHandle.kind
            if k == "xy_field" then
                local t = cachedPosHandle.tbl
                if isValidWorldCoord(t[cachedPosHandle.xk]) and isValidWorldCoord(t[cachedPosHandle.yk]) then
                    return cachedPosHandle
                end
            elseif k == "vec2_field" and typeof(cachedPosHandle.tbl[cachedPosHandle.key]) == "Vector2" then
                return cachedPosHandle
            elseif k == "vec2_upval" and type(debug) == "table" and type(debug.getupvalue) == "function" then
                local okU, cur = pcall(debug.getupvalue, cachedPosHandle.fn, cachedPosHandle.idx)
                if okU and typeof(cur) == "Vector2" then
                    return cachedPosHandle
                end
            elseif k == "xy_upval" and type(debug) == "table" and type(debug.getupvalue) == "function" then
                local okX, vx = pcall(debug.getupvalue, cachedPosHandle.fn, cachedPosHandle.xIdx)
                local okY, vy = pcall(debug.getupvalue, cachedPosHandle.fn, cachedPosHandle.yIdx)
                if okX and okY and isValidWorldCoord(vx) and isValidWorldCoord(vy) then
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

        local function considerSimTable(tbl, baseScore)
            if type(tbl) ~= "table" or tbl.mode == "follow" then return end
            if tbl.Damage ~= nil or tbl.FireRate ~= nil or tbl.Price ~= nil then return end

            -- Penalti jika tabel adalah view render (memiliki GuiObject), prioritaskan state simulasi murni
            local isViewObj = hasGuiReference(tbl)
            if isViewObj then
                for _, v in pairs(tbl) do
                    if typeof(v) == "Instance" and v:IsA("GuiObject") then
                        if tbl.userId == player.UserId or tbl.id == player.UserId or tbl.player == player or tbl.isLocal == true then
                            cachedLocalViewGui = v
                        end
                    end
                end
            end

            local simBonus = isViewObj and -40 or 20
            if tbl.isLocal == true or tbl.player == player or tbl.userId == player.UserId or tbl.id == player.UserId then
                simBonus += 35
            end
            if tbl.vx ~= nil or tbl.vy ~= nil or tbl.vel ~= nil or tbl.dash ~= nil or tbl.aim ~= nil then
                simBonus += 25
            end

            local pairsToCheck = {
                { "x", "y" }, { "X", "Y" }, { "px", "py" }, { "posX", "posY" }, { "wx", "wy" }
            }
            for _, pair in ipairs(pairsToCheck) do
                local xk, yk = pair[1], pair[2]
                if isValidWorldCoord(tbl[xk]) and isValidWorldCoord(tbl[yk]) then
                    local score = baseScore + simBonus + 18
                    if score > bestScore then
                        bestScore = score
                        bestHandle = { kind = "xy_field", tbl = tbl, xk = xk, yk = yk, label = string.format("Sim(%s,%s)", xk, yk) }
                    end
                end
            end

            for k, v in pairs(tbl) do
                if typeof(v) == "Vector2" and v.Magnitude > 0.1 and v.Magnitude < 100000 then
                    local kLow = tostring(k):lower()
                    if kLow == "pos" or kLow == "position" or kLow == "playerpos" or kLow == "worldpos" then
                        local score = baseScore + simBonus + 14
                        if score > bestScore then
                            bestScore = score
                            bestHandle = { kind = "vec2_field", tbl = tbl, key = k, label = "Sim." .. tostring(k) }
                        end
                    end
                end
            end
        end

        -- Tahap 1: Cari HANYA di dalam upvalue Client.Match.LocalController & Controls
        if type(debug) == "table" and type(debug.getupvalues) == "function" and type(debug.info) == "function" then
            for _, fn in ipairs(gcList) do
                if type(fn) == "function" then
                    local okS, src = pcall(debug.info, fn, "s")
                    if okS and type(src) == "string" then
                        local sLow = src:lower()
                        local isLocalCtrl = sLow:find("localcontroller", 1, true) or sLow:find("match.controls", 1, true)

                        if isLocalCtrl then
                            local okUp, ups = pcall(debug.getupvalues, fn)
                            if okUp and type(ups) == "table" then
                                local numUpvals = {}
                                for idx, val in pairs(ups) do
                                    if type(val) == "table" then
                                        considerSimTable(val, 60)
                                        for _, sub in pairs(val) do
                                            if type(sub) == "table" then
                                                considerSimTable(sub, 45)
                                            end
                                        end
                                    elseif typeof(val) == "Vector2" and val.Magnitude > 1 and val.Magnitude < 100000 then
                                        if type(debug.setupvalue) == "function" and 75 > bestScore then
                                            bestScore = 75
                                            bestHandle = { kind = "vec2_upval", fn = fn, idx = idx, label = "LocalCtrl(Vec2)" }
                                        end
                                    elseif isValidWorldCoord(val) and math.abs(val) > 20 then
                                        table.insert(numUpvals, { idx = idx, val = val })
                                    end
                                end

                                if #numUpvals >= 2 and type(debug.setupvalue) == "function" and sLow:find("localcontroller", 1, true) then
                                    table.sort(numUpvals, function(a, b) return a.idx < b.idx end)
                                    for i = 1, #numUpvals - 1 do
                                        if numUpvals[i + 1].idx == numUpvals[i].idx + 1 then
                                            if 70 > bestScore then
                                                bestScore = 70
                                                bestHandle = {
                                                    kind = "xy_upval",
                                                    fn = fn,
                                                    xIdx = numUpvals[i].idx,
                                                    yIdx = numUpvals[i + 1].idx,
                                                    label = "LocalCtrl(X,Y)",
                                                }
                                            end
                                            break
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Tahap 2: Fallback tabel memori non-view
        if not bestHandle or bestScore < 40 then
            for _, obj in ipairs(gcList) do
                if type(obj) == "table" then
                    considerSimTable(obj, 0)
                end
            end
        end

        cachedPosHandle = bestHandle
        return bestHandle
    end

    local function readHandlePos(h)
        if not h then return nil, nil end
        if h.kind == "xy_field" then
            return h.tbl[h.xk], h.tbl[h.yk]
        elseif h.kind == "vec2_field" then
            local v = h.tbl[h.key]
            if typeof(v) == "Vector2" then return v.X, v.Y end
        elseif h.kind == "vec2_upval" then
            local okU, v = pcall(debug.getupvalue, h.fn, h.idx)
            if okU and typeof(v) == "Vector2" then return v.X, v.Y end
        elseif h.kind == "xy_upval" then
            local okX, vx = pcall(debug.getupvalue, h.fn, h.xIdx)
            local okY, vy = pcall(debug.getupvalue, h.fn, h.yIdx)
            if okX and okY then return vx, vy end
        end
        return nil, nil
    end

    local function offsetHandlePos(h, dx, dy)
        if not h then return false end
        if h.kind == "xy_field" then
            h.tbl[h.xk] = h.tbl[h.xk] + dx
            h.tbl[h.yk] = h.tbl[h.yk] + dy
            return true
        elseif h.kind == "vec2_field" then
            local v = h.tbl[h.key]
            if typeof(v) == "Vector2" then
                h.tbl[h.key] = Vector2.new(v.X + dx, v.Y + dy)
                return true
            end
        elseif h.kind == "vec2_upval" then
            local okU, v = pcall(debug.getupvalue, h.fn, h.idx)
            if okU and typeof(v) == "Vector2" then
                pcall(debug.setupvalue, h.fn, h.idx, Vector2.new(v.X + dx, v.Y + dy))
                return true
            end
        elseif h.kind == "xy_upval" then
            local okX, vx = pcall(debug.getupvalue, h.fn, h.xIdx)
            local okY, vy = pcall(debug.getupvalue, h.fn, h.yIdx)
            if okX and okY and type(vx) == "number" and type(vy) == "number" then
                pcall(debug.setupvalue, h.fn, h.xIdx, vx + dx)
                pcall(debug.setupvalue, h.fn, h.yIdx, vy + dy)
                return true
            end
        end
        return false
    end

    -- ======================================================
    -- 3. HOVER VISUAL DI SELURUH AREA LAYAR & INPUT GERAK
    -- ======================================================
    local hoverPhase = 0
    local currentLift = 0
    local lastVisualFrame = nil
    local lastAppliedLift = 0

    local function findLocalPlayer2DVisual()
        if cachedLocalViewGui and cachedLocalViewGui.Parent and cachedLocalViewGui:IsA("GuiObject") and cachedLocalViewGui.Visible then
            return cachedLocalViewGui
        end

        local gameView = playerGui:FindFirstChild("GameView")
        local world = gameView and gameView:FindFirstChild("World")
        local playersLayer = world and world:FindFirstChild("Players")
        if not playersLayer then return nil end

        local byId = playersLayer:FindFirstChild(tostring(player.UserId))
        if byId and byId:IsA("GuiObject") then
            cachedLocalViewGui = byId
            return byId
        end

        local byName = playersLayer:FindFirstChild(player.Name) or playersLayer:FindFirstChild(player.DisplayName)
        if byName and byName:IsA("GuiObject") then
            cachedLocalViewGui = byName
            return byName
        end

        local visibleList = {}
        for _, child in ipairs(playersLayer:GetChildren()) do
            if child:IsA("GuiObject") and child.Visible then
                table.insert(visibleList, child)
            end
        end

        if #visibleList == 1 then
            cachedLocalViewGui = visibleList[1]
            return visibleList[1]
        end

        -- Deteksi frame pemain lokal di sudut manapun di layar (termasuk sudut kiri atas arena)
        -- Pemain lokal adalah satu-satunya kontainer di Players yang tidak memiliki Label nama tim/rekan di atasnya
        for _, child in ipairs(visibleList) do
            local hasAllyNameTag = false
            for _, desc in ipairs(child:GetDescendants()) do
                if desc:IsA("TextLabel") and desc.Visible and #desc.Text > 0 then
                    hasAllyNameTag = true
                    break
                end
            end
            if not hasAllyNameTag then
                cachedLocalViewGui = child
                return child
            end
        end

        return visibleList[1]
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
        if enabled then
            installMapGeometryNoclip()
            hoverPhase = 0
            currentLift = 0
        else
            restoreVisualLift()
        end
    end

    -- Angkat sprite pemain di atas bayangannya setelah PlayerViews selesai memperbarui frame
    trackConn(RunService.RenderStepped:Connect(function(dt)
        if not state.PixelFlyEnabled then
            if lastAppliedLift ~= 0 then
                restoreVisualLift()
            end
            return
        end

        local vis = findLocalPlayer2DVisual()
        if not vis then return end

        if lastVisualFrame and lastVisualFrame ~= vis then
            restoreVisualLift()
        end

        hoverPhase += dt * 4.5
        local targetLift = state.HoverLiftPx + (math.sin(hoverPhase) * 4.0)
        currentLift += (targetLift - currentLift) * math.min(1, dt * 14)

        local liftPx = math.floor(currentLift + 0.5)
        local p = vis.Position
        vis.Position = UDim2.new(p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset - liftPx)

        lastVisualFrame = vis
        lastAppliedLift = liftPx
    end))

    -- Loop Gerak Bebas (Noclip) & Speed Boost pada koordinat simulasi asli
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.PixelFlyEnabled and not state.SpeedBoostEnabled then return end

        if state.PixelFlyEnabled then
            installMapGeometryNoclip()
        end

        local mx, my = get2DMoveVector()
        if mx == 0 and my == 0 then return end

        local handle = findAuthoritativePlayerHandle()
        if not handle then return end

        local speed = 0
        if state.PixelFlyEnabled then
            speed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed
        elseif state.SpeedBoostEnabled then
            speed = 320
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
            local h = findAuthoritativePlayerHandle()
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
