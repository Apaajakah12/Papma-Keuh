--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Fitur:
    1. Pixel Hover-Fly (Noclip) : Karakter pixel terbang melayang &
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
        BaseFlySpeed = 52,
        BoostFlySpeed = 105,
        HoverHeight = 7.5,
        RapidFireEnabled = false,
        BurstCount = 4,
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
    -- 1. SISTEM PIXEL HOVER-FLY & NOCLIP TEMBOK BATASAN
    -- ======================================================
    local RENDER_BIND_NAME = "PK_PixelZombie_HoverFly_Override"
    local CAM_BIND_NAME    = "PK_PixelZombie_HoverCam_Offset"

    local virtualPos = nil
    local baseFloorY = nil
    local targetHoverY = nil
    local hoverPhase = 0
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
        shadow.Size = Vector3.new(0.15, 3.6, 3.6)
        shadow.Color = Color3.fromRGB(10, 12, 16)
        shadow.Material = Enum.Material.SmoothPlastic
        shadow.Transparency = 0.45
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
                -- Kamera menghadap lurus ke bawah (-Y): UpVector kamera adalah arah atas layar (W)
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

    local function setPixelFly(enabled)
        state.PixelFlyEnabled = enabled
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        pcall(function() RunService:UnbindFromRenderStep(RENDER_BIND_NAME) end)
        pcall(function() RunService:UnbindFromRenderStep(CAM_BIND_NAME) end)

        if enabled then
            if root then
                baseFloorY = root.Position.Y
                targetHoverY = baseFloorY + state.HoverHeight
                virtualPos = Vector3.new(root.Position.X, targetHoverY, root.Position.Z)
            end

            -- Prioritas Last + 50: Menimpa pembatasan koordinat & GroundY milik skrip game sebelum frame dirender
            RunService:BindToRenderStep(RENDER_BIND_NAME, Enum.RenderPriority.Last.Value + 50, function(dt)
                if not state.PixelFlyEnabled then return end

                local c = player.Character
                local r = c and c:FindFirstChild("HumanoidRootPart")
                local h = c and c:FindFirstChildOfClass("Humanoid")
                if not r then return end

                if not virtualPos or not baseFloorY or not targetHoverY then
                    baseFloorY = r.Position.Y
                    targetHoverY = baseFloorY + state.HoverHeight
                    virtualPos = Vector3.new(r.Position.X, targetHoverY, r.Position.Z)
                end

                local activeSpeed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed
                local forward, right = getFlatScreenAxes()
                local moveVec = Vector3.zero

                -- Baca input keyboard langsung (W/A/S/D & Panah) agar tetap bergerak meski menempel dinding
                if not UserInputService:GetFocusedTextBox() then
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
                        moveVec += forward
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
                        moveVec -= forward
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
                        moveVec += right
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
                        moveVec -= right
                    end

                    -- Kontrol ketinggian (Space = naik, LeftControl = turun)
                    local vert = 0
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                        vert += 1
                    end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                        vert -= 1
                    end
                    if vert ~= 0 then
                        targetHoverY = math.clamp(
                            targetHoverY + (vert * (activeSpeed * 0.6) * dt),
                            baseFloorY + 2.0,
                            baseFloorY + 18.0
                        )
                    end
                end

                -- Fallback analog HP / MoveDirection jika keyboard tidak ditekan
                if moveVec.Magnitude < 0.05 and h and h.MoveDirection.Magnitude > 0.05 then
                    moveVec = Vector3.new(h.MoveDirection.X, 0, h.MoveDirection.Z)
                end

                if moveVec.Magnitude > 0.05 then
                    moveVec = moveVec.Unit * activeSpeed * dt
                else
                    moveVec = Vector3.zero
                end

                hoverPhase += dt * 4.2
                local bobOffset = math.sin(hoverPhase) * 0.45
                local desiredY = targetHoverY + bobOffset

                local nextX = virtualPos.X + moveVec.X
                local nextZ = virtualPos.Z + moveVec.Z
                local nextY = virtualPos.Y + ((desiredY - virtualPos.Y) * math.min(1, dt * 16))
                virtualPos = Vector3.new(nextX, nextY, nextZ)

                -- Nonaktifkan tabrakan fisik & query pada seluruh bagian karakter
                for _, inst in ipairs(c:GetDescendants()) do
                    if inst:IsA("BasePart") then
                        inst.CanCollide = false
                        inst.CanQuery = false
                    end
                end

                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
                r.CFrame = CFrame.new(virtualPos) * r.CFrame.Rotation

                -- Perbarui bayangan di atas lantai agar efek melayang terlihat jelas di kamera top-down
                local shadow = ensureHoverShadow()
                local heightAboveFloor = math.max(0, nextY - baseFloorY)
                local scale = math.clamp(1 - (heightAboveFloor * 0.025), 0.55, 1.0)
                shadow.Size = Vector3.new(0.15, 3.6 * scale, 3.6 * scale)
                shadow.CFrame = CFrame.new(nextX, baseFloorY - 2.6, nextZ) * CFrame.Angles(0, 0, math.rad(90))
            end)

            -- Pisahkan elevasi kamera agar karakter terlihat terangkat mendekati layar saat melayang
            RunService:BindToRenderStep(CAM_BIND_NAME, Enum.RenderPriority.Camera.Value + 5, function()
                if not state.PixelFlyEnabled or not virtualPos or not baseFloorY then return end
                local cam = Workspace.CurrentCamera
                if cam then
                    local lift = math.max(0, virtualPos.Y - baseFloorY)
                    if lift > 0.1 then
                        cam.CFrame = cam.CFrame - Vector3.new(0, lift * 0.72, 0)
                    end
                end
            end)
        else
            destroyHoverShadow()
            restoreBoundaryParts()
            if hum then
                hum.PlatformStand = false
            end
            if root then
                if baseFloorY then
                    root.CFrame = CFrame.new(root.Position.X, baseFloorY, root.Position.Z) * root.CFrame.Rotation
                end
                root.AssemblyLinearVelocity = Vector3.zero
            end
            virtualPos = nil
            baseFloorY = nil
            targetHoverY = nil
        end
    end

    -- Bebaskan pembatas & objek kolisi di sekitar posisi melayang (CanCollide + CanQuery = false)
    trackConn(RunService.Stepped:Connect(function()
        if not state.PixelFlyEnabled then return end

        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not char or not root then return end

        local params = OverlapParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = { char }

        local ok, parts = pcall(function()
            return Workspace:GetPartBoundsInRadius(root.Position, 24, params)
        end)

        if ok and type(parts) == "table" then
            for _, part in ipairs(parts) do
                if part:IsA("BasePart") and part ~= hoverShadowPart and part.Anchored then
                    local isMainFloor = (part.Size.X > 80 and part.Size.Z > 80 and part.Position.Y < (baseFloorY or root.Position.Y) - 1.5)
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
    -- 2. SISTEM ULTRA RAPID FIRE (BYPASS KECEPATAN TEMBAK)
    -- ======================================================
    local sharedEnv = (getgenv and getgenv()) or _G
    sharedEnv._PK_PX_RapidState = state

    local COOLDOWN_KEYS = {
        cooldown = true, firerate = true, fire_rate = true,
        shootdelay = true, shotdelay = true, attackdelay = true,
        attackspeed = true, reloadtime = true, delay = true,
        interval = true, nextfire = true, lastshot = true,
        lastfire = true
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
                                if low == "attackspeed" or low == "firerate" then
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
            end
        end
    end

    local function resetLocalCooldownObjects()
        local char = player.Character
        if not char then return end

        local targets = { char }
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") or child:IsA("Model") then
                table.insert(targets, child)
            end
        end

        for _, container in ipairs(targets) do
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
                            then
                                local args = { ... }
                                isReplaying = true
                                local extraShots = math.clamp((st.BurstCount or 4) - 1, 1, 10)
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

        resetLocalCooldownObjects()

        memScanTimer += dt
        if memScanTimer >= 1.2 then
            memScanTimer = 0
            patchWeaponMemory()
        end

        local char = player.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            pcall(function()
                tool:Activate()
            end)
        end
    end))

    -- ======================================================
    -- 3. ANTARMUKA MENU TAB (100% KOMPATIBEL DENGAN CTX)
    -- ======================================================
    if ctx and ctx.CreateTab then
        local page = ctx.CreateTab("Pixel Shooter", "👾", 10)

        local _, statusBannerLbl = ctx.AddInfoBanner(
            page,
            "Pixel Zombie Shooter • Hover-Fly & Ultra Rapid Fire Siap.",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshBanner()
            if not statusBannerLbl then return end
            local activeParts = {}
            if state.PixelFlyEnabled then
                table.insert(activeParts, state.SpeedBoostEnabled and "Hover-Fly (Cepat)" or "Hover-Fly")
            end
            if state.RapidFireEnabled then
                table.insert(activeParts, "Ultra Rapid Fire")
            end

            if #activeParts > 0 then
                statusBannerLbl.TextColor3 = ctx.Theme.Success
                statusBannerLbl.Text = "Aktif: " .. table.concat(activeParts, " + ")
            else
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Pixel Zombie Shooter • Semua fitur siap."
            end
        end

        ctx.AddSectionHeader(page, "Gerakan & Tembus Batasan")

        ctx.AddToggle(page, "Pixel Hover-Fly (Noclip)", "Melayang menembus tembok batasan (WASD/Analog + Space/Ctrl)", false, function(v)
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
