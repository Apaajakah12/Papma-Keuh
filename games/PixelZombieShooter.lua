--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Fitur:
    1. Pixel Hover-Fly (Noclip) : Melacak entitas pixel arena asli
                                  (bukan ava lobby), melayang &
                                  menembus seluruh tembok batasan
    2. Speed Boost Terbang      : Gandakan kecepatan gerak melayang
    3. Ultra Rapid Fire         : Serangan sangat cepat mengabaikan
                                  cooldown tembak normal
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local UserInputService = game:GetService("UserInputService")

    local player = (ctx and ctx.Player) or Players.LocalPlayer

    local state = {
        PixelFlyEnabled = false,
        SpeedBoostEnabled = false,
        BaseFlySpeed = 48,
        BoostFlySpeed = 96,
        HoverHeight = 6.5,
        RapidFireEnabled = false,
        BurstCount = 5,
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

    -- ======================================================
    -- 1. DETEKSI ENTITAS PIXEL ARENA (BUKAN AVA FISIK DI LOBBY)
    -- ======================================================
    local cachedEntity = nil
    local lastEntityScan = 0

    local IGNORED_ENTITY_NAMES = {
        zombie = true, enemy = true, boss = true, bullet = true,
        projectile = true, shell = true, casing = true, drop = true,
        coin = true, gem = true, effect = true, particle = true,
        wall = true, floor = true, ground = true, map = true,
        helipad = true, crate = true, barrier = true, turret = true,
        pk_pixelhovershadow = true
    }

    local function isIgnoredName(name)
        local low = tostring(name or ""):lower()
        for bad in pairs(IGNORED_ENTITY_NAMES) do
            if low:find(bad, 1, true) then
                return true
            end
        end
        return false
    end

    local function getEntityRoot(inst)
        if not inst or not inst.Parent then return nil end
        if inst:IsA("BasePart") then
            return inst
        end
        if inst:IsA("Model") then
            if inst.PrimaryPart and inst.PrimaryPart.Parent then
                return inst.PrimaryPart
            end
            return inst:FindFirstChild("HumanoidRootPart")
                or inst:FindFirstChild("Root")
                or inst:FindFirstChild("Body")
                or inst:FindFirstChild("Hitbox")
                or inst:FindFirstChildWhichIsA("BasePart")
        end
        return nil
    end

    local function isPartNearCameraXZ(part, maxHorizontalDist)
        local cam = Workspace.CurrentCamera
        if not cam or not part then return true end
        local camPos = cam.CFrame.Position
        local dx = part.Position.X - camPos.X
        local dz = part.Position.Z - camPos.Z
        return ((dx * dx) + (dz * dz)) <= (maxHorizontalDist * maxHorizontalDist)
    end

    local function findRealPixelEntity()
        if cachedEntity and cachedEntity.Root and cachedEntity.Root.Parent then
            if isPartNearCameraXZ(cachedEntity.Root, 95) then
                return cachedEntity
            end
        end
        cachedEntity = nil

        local now = os.clock()
        if (now - lastEntityScan) < 0.35 then
            return nil
        end
        lastEntityScan = now

        local pNameLow = player.Name:lower()
        local pDispLow = (player.DisplayName or player.Name):lower()
        local pIdStr = tostring(player.UserId)
        local lobbyChar = player.Character

        -- Prioritas 1: Cari BillboardGui / SurfaceGui di arena yang menampilkan nama pemain atau "(You)"
        local guiRoots = { Workspace }
        local pg = player:FindFirstChildOfClass("PlayerGui")
        if pg then
            table.insert(guiRoots, pg)
        end

        for _, gRoot in ipairs(guiRoots) do
            for _, desc in ipairs(gRoot:GetDescendants()) do
                if (desc:IsA("BillboardGui") or desc:IsA("SurfaceGui")) and desc.Enabled then
                    local adornee = desc.Adornee or desc.Parent
                    local root = getEntityRoot(adornee)
                    if root and root:IsA("BasePart") and (not lobbyChar or not root:IsDescendantOf(lobbyChar)) then
                        if isPartNearCameraXZ(root, 75) then
                            for _, lbl in ipairs(desc:GetDescendants()) do
                                if lbl:IsA("TextLabel") and type(lbl.Text) == "string" and #lbl.Text > 0 then
                                    local txt = lbl.Text:lower()
                                    if txt:find(pNameLow, 1, true)
                                        or txt:find(pDispLow, 1, true)
                                        or txt:find("(you)", 1, true)
                                    then
                                        local model = root:FindFirstAncestorOfClass("Model")
                                        if not model or model == Workspace then
                                            model = root
                                        end
                                        cachedEntity = {
                                            Model = model,
                                            Root = root,
                                            Label = model.Name .. " (Tag UI)",
                                        }
                                        return cachedEntity
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        -- Prioritas 2: Cari Model/Part di Workspace bernama sama atau punya atribut pemilik pemain di dekat kamera
        for _, desc in ipairs(Workspace:GetDescendants()) do
            if (desc:IsA("Model") or desc:IsA("BasePart")) and desc ~= lobbyChar then
                if not (lobbyChar and desc:IsDescendantOf(lobbyChar)) and not isIgnoredName(desc.Name) then
                    local root = getEntityRoot(desc)
                    if root and isPartNearCameraXZ(root, 75) then
                        local dLow = desc.Name:lower()
                        local ownerAttr = tostring(
                            desc:GetAttribute("Owner")
                            or desc:GetAttribute("Player")
                            or desc:GetAttribute("UserId")
                            or ""
                        ):lower()

                        if dLow == pNameLow or dLow == pDispLow or dLow == pIdStr
                            or ownerAttr == pNameLow or ownerAttr == pDispLow or ownerAttr == pIdStr
                        then
                            local model = desc:IsA("Model") and desc or (desc:FindFirstAncestorOfClass("Model") or root)
                            cachedEntity = {
                                Model = model,
                                Root = root,
                                Label = model.Name,
                            }
                            return cachedEntity
                        end
                    end
                end
            end
        end

        -- Prioritas 3: Deteksi entitas tepat di bawah titik tengah kamera top-down (radius < 14 studs)
        local cam = Workspace.CurrentCamera
        if cam then
            local camPos = cam.CFrame.Position
            local bestRoot = nil
            local bestDistSq = 14 * 14

            for _, desc in ipairs(Workspace:GetDescendants()) do
                if desc:IsA("BasePart") and not desc.Anchored and desc.Name ~= "PK_PixelHoverShadow" then
                    if (not lobbyChar or not desc:IsDescendantOf(lobbyChar)) and not isIgnoredName(desc.Name) then
                        local model = desc:FindFirstAncestorOfClass("Model")
                        if not model or not isIgnoredName(model.Name) then
                            local dx = desc.Position.X - camPos.X
                            local dz = desc.Position.Z - camPos.Z
                            local dSq = (dx * dx) + (dz * dz)
                            if dSq < bestDistSq then
                                bestDistSq = dSq
                                bestRoot = getEntityRoot(model) or desc
                            end
                        end
                    end
                end
            end

            if bestRoot then
                local model = bestRoot:FindFirstAncestorOfClass("Model") or bestRoot
                cachedEntity = {
                    Model = model,
                    Root = bestRoot,
                    Label = model.Name .. " (Kamera)",
                }
                return cachedEntity
            end
        end

        -- Prioritas 4: Fallback ke player.Character hanya jika memang berada di dekat kamera arena
        if lobbyChar then
            local cRoot = lobbyChar:FindFirstChild("HumanoidRootPart")
            if cRoot and isPartNearCameraXZ(cRoot, 75) then
                cachedEntity = {
                    Model = lobbyChar,
                    Root = cRoot,
                    Label = "Character Arena",
                }
                return cachedEntity
            end
        end

        return nil
    end

    -- ======================================================
    -- 2. SISTEM PIXEL HOVER-FLY & NOCLIP TEMBOK BATASAN
    -- ======================================================
    local RENDER_BIND_NAME = "PK_PixelArena_EntityFly_Override"
    local CAM_BIND_NAME    = "PK_PixelArena_CameraLift_Override"

    local freeOffset = Vector3.zero
    local currentLiftY = 0
    local targetLiftY = 0
    local hoverPhase = 0
    local lastFrameEntityPos = nil
    local disabledParts = {}
    local hoverShadowPart = nil

    local function destroyHoverShadow()
        if hoverShadowPart then
            pcall(function() hoverShadowPart:Destroy() end)
            hoverShadowPart = nil
        end
    end

    local function ensureHoverShadow()
        if hoverShadowPart and hoverShadowPart.Parent then
            return hoverShadowPart
        end
        local shadow = Instance.new("Part")
        shadow.Name = "PK_PixelHoverShadow"
        shadow.Shape = Enum.PartType.Cylinder
        shadow.Size = Vector3.new(0.15, 3.8, 3.8)
        shadow.Color = Color3.fromRGB(10, 12, 16)
        shadow.Material = Enum.Material.SmoothPlastic
        shadow.Transparency = 0.42
        shadow.Anchored = true
        shadow.CanCollide = false
        shadow.CanQuery = false
        shadow.CanTouch = false
        shadow.CastShadow = false
        shadow.Parent = Workspace
        hoverShadowPart = shadow
        return shadow
    end

    local function restoreBoundaryParts()
        for part, props in pairs(disabledParts) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = props.CanCollide
                    part.CanQuery = props.CanQuery
                end)
            end
        end
        disabledParts = {}
    end

    local function getFlatScreenAxes()
        local cam = Workspace.CurrentCamera
        local forward = Vector3.new(0, 0, -1)
        local right = Vector3.new(1, 0, 0)

        if cam then
            local look = cam.CFrame.LookVector
            local flatLook = Vector3.new(look.X, 0, look.Z)
            if flatLook.Magnitude > 0.05 then
                forward = flatLook.Unit
            else
                local up = cam.CFrame.UpVector
                local flatUp = Vector3.new(up.X, 0, up.Z)
                if flatUp.Magnitude > 0.05 then
                    forward = flatUp.Unit
                end
            end

            local camRight = cam.CFrame.RightVector
            local flatRight = Vector3.new(camRight.X, 0, camRight.Z)
            if flatRight.Magnitude > 0.05 then
                right = flatRight.Unit
            end
        end

        return forward, right
    end

    local function translateEntityByDelta(entity, delta)
        if not entity or delta.Magnitude < 0.0001 then return end
        local root = entity.Root
        local model = entity.Model

        if model and model:IsA("Model") and model ~= Workspace then
            local movedAny = false
            for _, desc in ipairs(model:GetDescendants()) do
                if desc:IsA("BasePart") then
                    desc.CanCollide = false
                    desc.CanQuery = false
                    desc.AssemblyLinearVelocity = Vector3.zero
                    desc.CFrame = desc.CFrame + delta
                    movedAny = true
                end
            end
            if not movedAny and root and root.Parent then
                root.CFrame = root.CFrame + delta
            end
        elseif root and root.Parent then
            root.CanCollide = false
            root.CanQuery = false
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = root.CFrame + delta
        end
    end

    local function setPixelFly(enabled)
        state.PixelFlyEnabled = enabled
        pcall(function() RunService:UnbindFromRenderStep(RENDER_BIND_NAME) end)
        pcall(function() RunService:UnbindFromRenderStep(CAM_BIND_NAME) end)

        if enabled then
            freeOffset = Vector3.zero
            currentLiftY = 0
            targetLiftY = state.HoverHeight
            lastFrameEntityPos = nil

            -- Prioritas Last + 100: Menimpa pembatasan dinding & menggeser entitas pixel arena sebelum frame dirender
            RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Last.Value + 100, function(dt)
                if not state.PixelFlyEnabled then return end

                local entity = findRealPixelEntity()
                if not entity or not entity.Root or not entity.Root.Parent then
                    return
                end

                local root = entity.Root
                local activeSpeed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed
                local forward, right = getFlatScreenAxes()
                local moveInput = Vector3.zero

                if not UserInputService:GetFocusedTextBox() then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
                        moveInput += forward
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
                        moveInput -= forward
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
                        moveInput += right
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
                        moveInput -= right
                    end

                    local vert = 0
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                        vert += 1
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                        vert -= 1
                    end
                    if vert ~= 0 then
                        targetLiftY = math.clamp(targetLiftY + (vert * (activeSpeed * 0.6) * dt), 2.0, 20.0)
                    end
                end

                -- Dukungan kontrol sentuh / analog HP melalui MoveDirection
                local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if moveInput.Magnitude < 0.05 and hum and hum.MoveDirection.Magnitude > 0.05 then
                    moveInput = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
                end

                -- Jika entitas tertahan dinding saat tombol arah ditekan, tambahkan offset bebas agar menembus tembok
                if moveInput.Magnitude > 0.05 then
                    local dirUnit = moveInput.Unit
                    local gameMoved = 0
                    if lastFrameEntityPos then
                        local frameDelta = Vector3.new(
                            root.Position.X - lastFrameEntityPos.X,
                            0,
                            root.Position.Z - lastFrameEntityPos.Z
                        )
                        gameMoved = math.max(0, frameDelta:Dot(dirUnit))
                    end
                    local desiredStep = activeSpeed * dt
                    local extraStep = math.max(desiredStep * 0.45, desiredStep - gameMoved)
                    freeOffset += dirUnit * extraStep
                end

                hoverPhase += dt * 4.2
                local desiredLift = targetLiftY + (math.sin(hoverPhase) * 0.45)
                currentLiftY += (desiredLift - currentLiftY) * math.min(1, dt * 14)

                local totalDelta = Vector3.new(freeOffset.X, currentLiftY, freeOffset.Z)
                translateEntityByDelta(entity, totalDelta)

                lastFrameEntityPos = root.Position - totalDelta

                -- Bayangan di atas lantai tepat di bawah koordinat horizontal entitas pixel
                local shadow = ensureHoverShadow()
                local floorY = root.Position.Y - currentLiftY - 1.2
                local scale = math.clamp(1 - (currentLiftY * 0.025), 0.55, 1.0)
                shadow.Size = Vector3.new(0.15, 3.8 * scale, 3.8 * scale)
                shadow.CFrame = CFrame.new(root.Position.X, floorY, root.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
            end)

            -- Geser kamera mengikuti freeOffset agar karakter bisa menjelajah seluruh area di balik tembok
            RunService:BindToRenderStep(CAM_BIND_NAME, Enum.RenderPriority.Camera.Value + 10, function()
                if not state.PixelFlyEnabled then return end
                local cam = Workspace.CurrentCamera
                if cam then
                    cam.CFrame = cam.CFrame + Vector3.new(freeOffset.X, -(currentLiftY * 0.65), freeOffset.Z)
                end
            end)
        else
            destroyHoverShadow()
            restoreBoundaryParts()
            freeOffset = Vector3.zero
            currentLiftY = 0
            targetLiftY = 0
            lastFrameEntityPos = nil
        end
    end

    -- Nonaktifkan CanCollide & CanQuery pada tembok, pagar, dan pembatas di sekitar entitas pixel
    trackConn(RunService.Stepped:Connect(function()
        if not state.PixelFlyEnabled then return end

        local entity = findRealPixelEntity()
        if not entity or not entity.Root or not entity.Root.Parent then return end

        local root = entity.Root
        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { entity.Model }

        local ok, parts = pcall(function()
            return Workspace:GetPartBoundsInRadius(root.Position, 32, params)
        end)

        if ok and type(parts) == "table" then
            for _, part in ipairs(parts) do
                if part:IsA("BasePart") and part ~= hoverShadowPart and part.Anchored then
                    local floorRefY = root.Position.Y - currentLiftY - 0.5
                    local isMainFloor = (part.Size.X > 60 and part.Size.Z > 60 and part.Position.Y < floorRefY)
                    if not isMainFloor and (part.CanCollide or part.CanQuery) then
                        if not disabledParts[part] then
                            disabledParts[part] = {
                                CanCollide = part.CanCollide,
                                CanQuery = part.CanQuery,
                            }
                        end
                        part.CanCollide = false
                        part.CanQuery = false
                    end
                end
            end
        end
    end))

    -- ======================================================
    -- 3. SISTEM ULTRA RAPID FIRE (BYPASS KECEPATAN TEMBAK)
    -- ======================================================
    local sharedEnv = (getgenv and getgenv()) or _G
    sharedEnv._PK_PX_RapidState = state

    local COOLDOWN_KEYS = {
        cooldown = true, firerate = true, fire_rate = true,
        shootdelay = true, shotdelay = true, attackdelay = true,
        attackspeed = true, reloadtime = true, delay = true,
        interval = true, nextfire = true, lastshot = true,
        lastfire = true, cd = true, rate = true, rpm = true,
        fireinterval = true, attackrate = true, shoottime = true
    }

    local DEBOUNCE_KEYS = {
        debounce = true, isfiring = true, shooting = true,
        oncooldown = true, canfire = true, canshoot = true
    }

    local patchedTables = setmetatable({}, { __mode = "k" })

    local function patchWeaponMemory()
        if type(getgc) ~= "function" then return end
        local ok, gcList = pcall(getgc, true)
        if not ok or type(gcList) ~= "table" then return end

        for _, obj in ipairs(gcList) do
            if type(obj) == "table" and not patchedTables[obj] then
                local hasWeaponStats = false
                for k, v in pairs(obj) do
                    if type(k) == "string" then
                        local low = k:lower()
                        if COOLDOWN_KEYS[low] and type(v) == "number" then
                            hasWeaponStats = true
                            break
                        end
                    end
                end

                if hasWeaponStats then
                    patchedTables[obj] = true
                    for k, v in pairs(obj) do
                        if type(k) == "string" then
                            local low = k:lower()
                            if COOLDOWN_KEYS[low] and type(v) == "number" then
                                if low == "attackspeed" or low == "firerate" or low == "rate" or low == "rpm" then
                                    if v > 2 then
                                        pcall(function() obj[k] = 999 end)
                                    else
                                        pcall(function() obj[k] = 0.005 end)
                                    end
                                else
                                    pcall(function() obj[k] = 0.005 end)
                                end
                            elseif DEBOUNCE_KEYS[low] and type(v) == "boolean" then
                                local targetBool = (low == "canfire" or low == "canshoot")
                                pcall(function() obj[k] = targetBool end)
                            end
                        end
                    end
                end
            elseif type(obj) == "function" and islclosure and islclosure(obj) and not isexecutorclosure(obj) then
                -- Reset upvalue cooldown / lastFire pada loop senjata klien
                if type(debug) == "table" and type(debug.getupvalues) == "function" and type(debug.setupvalue) == "function" then
                    local okUp, ups = pcall(debug.getupvalues, obj)
                    if okUp and type(ups) == "table" then
                        for idx, val in pairs(ups) do
                            if type(val) == "number" and val > 0.04 and val < 2.5 then
                                local infoOk, src = pcall(debug.info, obj, "s")
                                if infoOk and type(src) == "string" then
                                    local sLow = src:lower()
                                    if sLow:find("weapon", 1, true) or sLow:find("gun", 1, true)
                                        or sLow:find("shoot", 1, true) or sLow:find("combat", 1, true)
                                    then
                                        pcall(debug.setupvalue, obj, idx, 0.005)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local function resetEntityCooldowns()
        local containers = {}
        if player.Character then table.insert(containers, player.Character) end
        if cachedEntity and cachedEntity.Model and cachedEntity.Model ~= player.Character then
            table.insert(containers, cachedEntity.Model)
        end

        for _, container in ipairs(containers) do
            for attrName, attrVal in pairs(container:GetAttributes()) do
                local low = attrName:lower()
                if COOLDOWN_KEYS[low] and type(attrVal) == "number" then
                    container:SetAttribute(attrName, 0.005)
                elseif DEBOUNCE_KEYS[low] and type(attrVal) == "boolean" then
                    container:SetAttribute(attrName, (low == "canfire" or low == "canshoot"))
                end
            end

            for _, desc in ipairs(container:GetDescendants()) do
                local low = desc.Name:lower()
                if desc:IsA("NumberValue") or desc:IsA("IntValue") then
                    if COOLDOWN_KEYS[low] then
                        desc.Value = 0
                    end
                elseif desc:IsA("BoolValue") then
                    if DEBOUNCE_KEYS[low] then
                        desc.Value = (low == "canfire" or low == "canshoot")
                    end
                end
            end
        end
    end

    if not sharedEnv._PK_PX_FireHooked then
        sharedEnv._PK_PX_FireHooked = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local isReplaying = false
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    local st = sharedEnv._PK_PX_RapidState

                    if not checkcaller() and not isReplaying and st and st.RapidFireEnabled then
                        if method == "FireServer" and typeof(self) == "Instance" and self:IsA("RemoteEvent") then
                            local rName = self.Name:lower()
                            if rName:find("fire", 1, true)
                                or rName:find("shoot", 1, true)
                                or rName:find("attack", 1, true)
                                or rName:find("bullet", 1, true)
                                or rName:find("weapon", 1, true)
                                or rName:find("gun", 1, true)
                                or rName:find("hit", 1, true)
                                or rName:find("damage", 1, true)
                                or rName:find("combat", 1, true)
                            then
                                local args = { ... }
                                isReplaying = true
                                local extraShots = math.clamp((st.BurstCount or 5) - 1, 1, 10)
                                task.spawn(function()
                                    for _ = 1, extraShots do
                                        pcall(function()
                                            self:FireServer(unpack(args))
                                        end)
                                    end
                                end)
                                isReplaying = false
                            end
                        end
                    end

                    return oldNamecall(self, ...)
                end)
            end
        end)
    end

    local memScanTimer = 0
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.RapidFireEnabled then return end

        resetEntityCooldowns()

        memScanTimer += dt
        if memScanTimer >= 1.0 then
            memScanTimer = 0
            patchWeaponMemory()
        end
    end))

    -- ======================================================
    -- 4. ANTARMUKA MENU TAB + DIAGNOSTIK ENTITAS ARENA
    -- ======================================================
    if ctx and ctx.CreateTab then
        local page = ctx.CreateTab("Pixel Shooter", "👾", 10)

        local _, statusBannerLbl = ctx.AddInfoBanner(
            page,
            "Mendeteksi entitas pixel di arena...",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshBanner()
            if not statusBannerLbl then return end
            local ent = findRealPixelEntity()
            local targetLabel = ent and ent.Label or "Belum terdeteksi (masuk ke arena)"

            local activeParts = {}
            if state.PixelFlyEnabled then
                table.insert(activeParts, state.SpeedBoostEnabled and "Hover-Fly Cepat" or "Hover-Fly")
            end
            if state.RapidFireEnabled then
                table.insert(activeParts, "Ultra Rapid Fire")
            end

            if #activeParts > 0 then
                statusBannerLbl.TextColor3 = ctx.Theme.Success
                statusBannerLbl.Text = string.format("%s • Target: %s", table.concat(activeParts, " + "), targetLabel)
            else
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Entitas Arena: " .. targetLabel
            end
        end

        -- Perbarui status entitas arena setiap 1 detik
        local bannerTimer = 0
        trackConn(RunService.Heartbeat:Connect(function(dt)
            bannerTimer += dt
            if bannerTimer >= 1.0 then
                bannerTimer = 0
                refreshBanner()
            end
        end))

        ctx.AddSectionHeader(page, "Gerakan & Tembus Batasan")

        ctx.AddToggle(page, "Pixel Hover-Fly (Noclip)", "Melayang & menembus tembok batasan (WASD/Analog + Space/Ctrl)", false, function(v)
            setPixelFly(v)
            refreshBanner()
        end)

        ctx.AddToggle(page, "Speed Boost Terbang", "Tingkatkan kecepatan melayang menjadi 2x lebih cepat", false, function(v)
            state.SpeedBoostEnabled = v
            refreshBanner()
        end)

        ctx.AddSectionHeader(page, "Senjata & Serangan")

        ctx.AddToggle(page, "Ultra Rapid Fire", "Serangan sangat cepat mengabaikan cooldown tembak normal", false, function(v)
            state.RapidFireEnabled = v
            sharedEnv._PK_PX_RapidState = state
            if v then
                patchedTables = setmetatable({}, { __mode = "k" })
                patchWeaponMemory()
            end
            refreshBanner()
        end)
    else
        setPixelFly(true)
        state.RapidFireEnabled = true
        patchWeaponMemory()
    end

    if ctx and ctx.RegisterCleanup then
        ctx.RegisterCleanup(function()
            setPixelFly(false)
            state.RapidFireEnabled = false
            sharedEnv._PK_PX_RapidState = state
            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end
