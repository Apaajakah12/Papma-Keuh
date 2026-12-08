--[[
    ==========================================================
    PAPMA KEUH MODULE — PIXEL ZOMBIE SHOOTER
    Place ID: 133429828096108 (Lobby) & 134888121143501 (Arena)
    Fitur:
    1. Pixel Hover-Fly (Noclip) : Karakter pixel melayang &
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
        BoostFlySpeed = 95,
        HoverHeight = 4.5,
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
    local baseFloorY = nil
    local targetHoverY = nil
    local disabledWalls = {}

    local function restoreBoundaryWalls()
        for part, origCollide in pairs(disabledWalls) do
            if part and part.Parent then
                pcall(function()
                    part.CanCollide = origCollide
                end)
            end
        end
        disabledWalls = {}
    end

    local function setPixelFly(enabled)
        state.PixelFlyEnabled = enabled
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")

        if enabled then
            if root then
                baseFloorY = root.Position.Y
                targetHoverY = baseFloorY + state.HoverHeight
            end
        else
            baseFloorY = nil
            targetHoverY = nil
            restoreBoundaryWalls()
            if hum then
                hum.PlatformStand = false
            end
            if root then
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end
    end

    -- Nonaktifkan CanCollide karakter & tembok batasan di sekitar pemain
    trackConn(RunService.Stepped:Connect(function()
        if not state.PixelFlyEnabled then return end

        local char = player.Character
        if not char then return end

        for _, inst in ipairs(char:GetDescendants()) do
            if inst:IsA("BasePart") and inst.CanCollide then
                inst.CanCollide = false
            end
        end

        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            local params = OverlapParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { char }

            local ok, parts = pcall(function()
                return Workspace:GetPartBoundsInRadius(root.Position, 18, params)
            end)

            if ok and type(parts) == "table" then
                for _, part in ipairs(parts) do
                    if part:IsA("BasePart") and part.CanCollide and part.Anchored then
                        local isMainFloor = (part.Size.X > 90 and part.Size.Z > 90 and part.Position.Y < root.Position.Y - 1)
                        if not isMainFloor then
                            if disabledWalls[part] == nil then
                                disabledWalls[part] = true
                            end
                            part.CanCollide = false
                        end
                    end
                end
            end
        end
    end))

    -- Gerakkan karakter pixel melayang halus pada bidang X-Z & Y
    trackConn(RunService.Heartbeat:Connect(function(dt)
        if not state.PixelFlyEnabled then return end

        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end

        if not baseFloorY or not targetHoverY then
            baseFloorY = root.Position.Y
            targetHoverY = baseFloorY + state.HoverHeight
        end

        local activeSpeed = state.SpeedBoostEnabled and state.BoostFlySpeed or state.BaseFlySpeed

        -- Kontrol ketinggian vertikal (Space = naik, LeftControl = turun) dengan batas aman kamera top-down
        local verticalInput = 0
        if not UserInputService:GetFocusedTextBox() then
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                verticalInput += 1
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
                verticalInput -= 1
            end
        end

        if verticalInput ~= 0 then
            targetHoverY = math.clamp(
                targetHoverY + (verticalInput * (activeSpeed * 0.6) * dt),
                baseFloorY + 1.5,
                baseFloorY + 14
            )
        end

        -- Arah gerak horizontal dari WASD maupun Analog Mobile (MoveDirection)
        local moveDir = hum.MoveDirection
        local horizMove = Vector3.new(moveDir.X, 0, moveDir.Z)
        if horizMove.Magnitude > 0.05 then
            horizMove = horizMove.Unit * activeSpeed * dt
        else
            horizMove = Vector3.zero
        end

        local nextX = root.Position.X + horizMove.X
        local nextZ = root.Position.Z + horizMove.Z
        local nextY = root.Position.Y + ((targetHoverY - root.Position.Y) * math.min(1, dt * 14))

        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = CFrame.new(nextX, nextY, nextZ) * root.CFrame.Rotation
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
