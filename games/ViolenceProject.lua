--[[
    ==========================================================
    PAPMA KEUH MODULE — VIOLENCE PROJECT
    Categories : Player | Survivor | Killer | ESP
    Repository : games/ViolenceProject.lua
    ==========================================================
]]

return function(ctx)
    if type(ctx) ~= "table" or type(ctx._AuthToken) ~= "string" or not ctx._AuthToken:match("^PK_AUTH_%d+$") then
        return
    end

    if type(ctx.Profile) == "table" then
        ctx.Profile.IncludeBasic = false
    end

    local Players = game:GetService("Players")
    local UserInputService = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")

    local player = ctx.Player or Players.LocalPlayer
    local matchesAny = ctx.Utils.MatchesAny
    local sendUniversalKey = ctx.Utils.SendKey
    local sendUniversalClick = ctx.Utils.SendClick

    -- ======================================================
    -- DETEKSI ROLE KILLER / SURVIVOR INSTAN (ZERO-DELAY)
    -- ======================================================
    local SURVIVOR_KEYWORDS = { "survivor", "victim", "innocent", "hider", "civilian", "citizen", "escape" }
    local KILLER_KEYWORDS = { "killer", "murder", "slasher", "monster", "hunter", "beast", "infected", "stalker", "fiend", "demon", "psycho", "butcher", "entity" }
    local ROLE_ATTR_KEYS = { "Role", "TeamRole", "PlayerRole", "GameRole", "Faction", "Class", "CharacterType" }
    local BOOL_KILLER_KEYS = { "IsKiller", "Killer", "IsMurderer", "IsSlasher", "IsMonster" }
    local KILLER_WEAPON_KEYWORDS = { "knife", "machete", "chainsaw", "hatchet", "scythe", "cleaver", "bloody", "sword", "axe", "weapon" }
    local roleCache = {}

    local function computePlayerRoleUncached(targetPlr)
        if not targetPlr then return false, "None" end
        if targetPlr.Team then
            local tName = targetPlr.Team.Name
            if matchesAny(tName, SURVIVOR_KEYWORDS) then return false, "Team:" .. tName end
            if matchesAny(tName, KILLER_KEYWORDS) then return true, "Team:" .. tName end
            local tc = targetPlr.TeamColor.Color
            if tc.R > 0.75 and tc.G < 0.30 and tc.B < 0.30 then return true, "TeamColor:Red" end
        end

        for _, obj in ipairs({ targetPlr, targetPlr.Character }) do
            if obj then
                for _, key in ipairs(ROLE_ATTR_KEYS) do
                    local val = obj:GetAttribute(key)
                    if type(val) == "string" then
                        if matchesAny(val, SURVIVOR_KEYWORDS) then return false, "Attr:" .. key .. "=" .. val end
                        if matchesAny(val, KILLER_KEYWORDS) then return true, "Attr:" .. key .. "=" .. val end
                    end
                end
                for _, bKey in ipairs(BOOL_KILLER_KEYS) do
                    local bVal = obj:GetAttribute(bKey)
                    if bVal == true then return true, "Attr:" .. bKey .. "=true"
                    elseif bVal == false then return false, "Attr:" .. bKey .. "=false"
                    end
                end
            end
        end

        for _, child in ipairs(targetPlr:GetChildren()) do
            if not child:IsA("PlayerGui") and not child:IsA("PlayerScripts") and not child:IsA("Backpack") and not child:IsA("StarterGear") then
                for _, sub in ipairs(child:GetDescendants()) do
                    if sub:IsA("StringValue") and (sub.Name == "Role" or sub.Name == "Team" or sub.Name == "Status") then
                        if matchesAny(sub.Value, SURVIVOR_KEYWORDS) then return false, "Val:" .. sub.Value end
                        if matchesAny(sub.Value, KILLER_KEYWORDS) then return true, "Val:" .. sub.Value end
                    elseif sub:IsA("BoolValue") and matchesAny(sub.Name, BOOL_KILLER_KEYS) then
                        return sub.Value == true, "Bool:" .. sub.Name
                    end
                end
            end
        end

        local char = targetPlr.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.MaxHealth > 150 then return true, "MaxHP:" .. tostring(hum.MaxHealth) end
            for _, desc in ipairs(char:GetDescendants()) do
                local n = desc.Name:lower()
                if n == "terrorradius" or n == "redstain" or n == "killerlight" or n == "stain" or n == "hitbox" then
                    return true, "CharObj:" .. desc.Name
                end
            end
            for _, item in ipairs(char:GetChildren()) do
                if item:IsA("Tool") and matchesAny(item.Name, KILLER_WEAPON_KEYWORDS) then
                    return true, "HandTool:" .. item.Name
                end
            end
        end

        local backpack = targetPlr:FindFirstChild("Backpack")
        if backpack then
            for _, item in ipairs(backpack:GetChildren()) do
                if item:IsA("Tool") and matchesAny(item.Name, KILLER_WEAPON_KEYWORDS) then
                    return true, "BagTool:" .. item.Name
                end
            end
        end
        return false, "Default:Player"
    end

    local function getPlayerRoleFast(targetPlr)
        local now = tick()
        local cached = roleCache[targetPlr]
        if cached and (now - cached.ts) < 0.15 then
            return cached.isKiller, cached.reason
        end
        local isK, reason = computePlayerRoleUncached(targetPlr)
        roleCache[targetPlr] = { isKiller = isK, reason = reason, ts = now }
        return isK, reason
    end

    local function bindRoleInvalidators(plr)
        ctx.TrackConnection(plr:GetPropertyChangedSignal("Team"):Connect(function() roleCache[plr] = nil end))
        ctx.TrackConnection(plr.CharacterAdded:Connect(function() roleCache[plr] = nil end))
    end

    for _, plr in ipairs(Players:GetPlayers()) do bindRoleInvalidators(plr) end
    ctx.TrackConnection(Players.PlayerAdded:Connect(bindRoleInvalidators))

    -- ======================================================
    -- KATEGORI 1: PLAYER (ADAPTIVE ANTI-LOCK RUN, FLY, TP, JUMP, NOCLIP)
    -- ======================================================
    local vpSpeedEnabled = false
    local vpWalkSpeed = 23
    local vpAdaptiveCeiling = 23
    local vpCurrentTargetSpeed = 23
    local vpDefaultWalkSpeed = 16
    local speedLockConn = nil

    -- State untuk Adaptive Anti-Lock & Micro-Cadence Engine
    local sampleStartPos = nil
    local sampleStartTime = 0
    local unlockRecoveryUntil = 0
    local continuousMoveTime = 0
    local idleAccumTime = 0
    local UNLOCK_RECOVERY_SPEED = 15.0 -- Di bawah 16 WS agar server langsung melepas kunci posisi
    local GLIDE_SYNC_SPEED = 16.0      -- Fase sinkronisasi halus tanpa menghentikan langkah

    local vpFlyEnabled = false
    local vpFlySpeed = 48
    local vpFlyToggleObj = nil
    local vpFlyRenderConn, vpFlySteppedConn, vpFlyHeartbeatConn = nil, nil, nil
    local vpGroundPulseEnabled = false
    local vpIsPulsingGround = false
    local vpLastPulseTime = 0
    local vpFlyPos = nil
    local vpFlyLook = Vector3.new(0, 0, -1)

    local vpSelectedTarget = nil
    local vpInfJumpEnabled = false
    local vpNoclipEnabled = false
    local vpNoclipConn = nil
    local vpOriginalCollide = {}

    local vpRayParams = RaycastParams.new()
    vpRayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function resetSpeedController(currentPos)
        sampleStartPos = currentPos
        sampleStartTime = tick()
        unlockRecoveryUntil = 0
        continuousMoveTime = 0
        idleAccumTime = 0
        vpAdaptiveCeiling = vpWalkSpeed
        vpCurrentTargetSpeed = vpWalkSpeed
    end

    local function bindWalkSpeedGuard(char)
        if speedLockConn then speedLockConn:Disconnect(); speedLockConn = nil end
        resetSpeedController(nil)
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
        if not hum then return end

        if hum.WalkSpeed > 0 and hum.WalkSpeed <= 20 then
            vpDefaultWalkSpeed = hum.WalkSpeed
        end
        if vpSpeedEnabled and not vpFlyEnabled then
            hum.WalkSpeed = vpCurrentTargetSpeed
        end

        speedLockConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            if vpSpeedEnabled and not vpFlyEnabled and hum.Health > 0 then
                if math.abs(hum.WalkSpeed - vpCurrentTargetSpeed) > 0.05 then
                    hum.WalkSpeed = vpCurrentTargetSpeed
                end
            end
        end)
    end

    local function restoreDefaultWalkSpeed()
        resetSpeedController(nil)
        local char = player.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = vpDefaultWalkSpeed end
        end
    end

    local function vpStopFlying()
        local wasFlying, savedPos, savedLook = vpFlyEnabled, vpFlyPos, vpFlyLook
        vpFlyEnabled = false
        vpIsPulsingGround = false
        vpFlyPos = nil
        resetSpeedController(nil)
        if vpFlyRenderConn then vpFlyRenderConn:Disconnect(); vpFlyRenderConn = nil end
        if vpFlySteppedConn then vpFlySteppedConn:Disconnect(); vpFlySteppedConn = nil end
        if vpFlyHeartbeatConn then vpFlyHeartbeatConn:Disconnect(); vpFlyHeartbeatConn = nil end

        local char = player.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart")
            if hum then
                hum.AutoRotate = true
                hum.PlatformStand = false
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
                if vpSpeedEnabled then hum.WalkSpeed = vpCurrentTargetSpeed end
            end
            if wasFlying and root and root.Parent then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                if hum and hum.Health > 0 then
                    local checkOrigin = savedPos or root.Position
                    local standOffset = hum.HipHeight + (root.Size.Y * 0.5)
                    vpRayParams.FilterDescendantsInstances = { char }
                    local floorRay = workspace:Raycast(checkOrigin + Vector3.new(0, 1, 0), Vector3.new(0, -(standOffset + 2.5), 0), vpRayParams)
                    if floorRay then
                        local cleanY = floorRay.Position.Y + standOffset + 0.05
                        local finalPos = Vector3.new(checkOrigin.X, math.max(checkOrigin.Y, cleanY), checkOrigin.Z)
                        root.CFrame = CFrame.lookAt(finalPos, finalPos + savedLook)
                        hum:ChangeState(Enum.HumanoidStateType.Running)
                    else
                        hum:ChangeState(Enum.HumanoidStateType.Freefall)
                    end
                end
            end
        end
    end

    local function vpStartFlying()
        vpStopFlying()
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then return end

        vpFlyEnabled = true
        vpLastPulseTime = tick()
        vpFlyPos = root.Position
        local initLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        vpFlyLook = (initLook.Magnitude > 0.001) and initLook.Unit or Vector3.new(0, 0, -1)

        hum.AutoRotate = false
        hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hum:ChangeState(Enum.HumanoidStateType.Climbing)

        vpFlyRenderConn = RunService.RenderStepped:Connect(function(dt)
            if not vpFlyEnabled or not root or not root.Parent or not hum or hum.Health <= 0 then
                vpStopFlying()
                if vpFlyToggleObj then vpFlyToggleObj.Set(false, true) end
                return
            end
            if hum:GetState() ~= Enum.HumanoidStateType.Climbing then
                hum:ChangeState(Enum.HumanoidStateType.Climbing)
            end
            local cam = workspace.CurrentCamera
            if cam then
                local moveDir = Vector3.zero
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                    moveDir -= Vector3.new(0, 1, 0)
                end
                if moveDir.Magnitude > 0 then vpFlyPos += moveDir.Unit * vpFlySpeed * dt end
                local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                if flatLook.Magnitude > 0.001 then vpFlyLook = flatLook.Unit end
            end

            if vpGroundPulseEnabled and not vpIsPulsingGround and (tick() - vpLastPulseTime >= 1.3) then
                vpLastPulseTime = tick()
                vpRayParams.FilterDescendantsInstances = { char }
                local rayResult = workspace:Raycast(vpFlyPos, Vector3.new(0, -1000, 0), vpRayParams)
                if rayResult and rayResult.Distance > 6 then
                    vpIsPulsingGround = true
                    task.spawn(function()
                        if vpFlyEnabled and root and root.Parent and vpFlyPos then
                            local groundPos = rayResult.Position + Vector3.new(0, 3.0, 0)
                            root.CFrame = CFrame.lookAt(groundPos, groundPos + vpFlyLook)
                            root.AssemblyLinearVelocity = Vector3.new(0, -1, 0)
                            task.wait(0.05)
                        end
                        vpIsPulsingGround = false
                    end)
                end
            end

            if not vpIsPulsingGround then
                root.CFrame = CFrame.lookAt(vpFlyPos, vpFlyPos + vpFlyLook)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end)

        vpFlySteppedConn = RunService.Stepped:Connect(function(_, stepDt)
            if not vpFlyEnabled or vpIsPulsingGround or not vpFlyPos or not root or not root.Parent then return end
            root.CFrame = CFrame.lookAt(vpFlyPos, vpFlyPos + vpFlyLook)
            root.AssemblyLinearVelocity = Vector3.new(0, workspace.Gravity * stepDt * 0.5, 0)
            root.AssemblyAngularVelocity = Vector3.zero
        end)

        vpFlyHeartbeatConn = RunService.Heartbeat:Connect(function()
            if not vpFlyEnabled or vpIsPulsingGround or not vpFlyPos or not root or not root.Parent then return end
            root.CFrame = CFrame.lookAt(vpFlyPos, vpFlyPos + vpFlyLook)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    local function vpToggleFlyMode()
        if vpFlyEnabled then
            vpStopFlying()
            if vpFlyToggleObj then vpFlyToggleObj.Set(false, true) end
        else
            vpStartFlying()
            if vpFlyToggleObj then vpFlyToggleObj.Set(vpFlyEnabled, true) end
        end
    end

    local function vpDisableNoclipAndRestore()
        vpNoclipEnabled = false
        if vpNoclipConn then vpNoclipConn:Disconnect(); vpNoclipConn = nil end
        for part, wasCollidable in pairs(vpOriginalCollide) do
            if part and part.Parent and part:IsA("BasePart") then
                part.CanCollide = wasCollidable
            end
        end
        table.clear(vpOriginalCollide)
        if player.Character then
            local root = player.Character:FindFirstChild("HumanoidRootPart")
            if root then root.CanCollide = true end
        end
    end

    ctx.SetCustomFlyToggle(vpToggleFlyMode)

    if player.Character then bindWalkSpeedGuard(player.Character) end
    ctx.TrackConnection(player.CharacterAdded:Connect(function(newChar)
        vpStopFlying()
        if vpFlyToggleObj then vpFlyToggleObj.Set(false, true) end
        bindWalkSpeedGuard(newChar)
    end))

    -- 1.1 Adaptive Anti-Lock Run Engine (Anti Lari di Tempat Saat Pendam/Tahan)
    ctx.AddSectionHeader(ctx.PlayerPage, "Kecepatan & Gerak")
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        if not vpSpeedEnabled or vpFlyEnabled then
            sampleStartPos = nil
            return
        end

        local char = player.Character
        if not char then sampleStartPos = nil; return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 or hum.SeatPart ~= nil then
            sampleStartPos = nil
            return
        end

        local state = hum:GetState()
        if state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Seated or state == Enum.HumanoidStateType.Dead then
            sampleStartPos = root.Position
            sampleStartTime = tick()
            continuousMoveTime = 0
            return
        end

        local stepDt = dt or 0.016
        local now = tick()
        local curPos = root.Position
        local moveDir = hum.MoveDirection

        -- Fase 1: Pemain berhenti menekan gerak -> reset jendela & pulihkan batas kalibrasi perlahan
        if moveDir.Magnitude <= 0.08 then
            sampleStartPos = curPos
            sampleStartTime = now
            continuousMoveTime = 0
            idleAccumTime += stepDt
            if idleAccumTime >= 1.5 and vpAdaptiveCeiling < vpWalkSpeed then
                vpAdaptiveCeiling = math.min(vpWalkSpeed, vpAdaptiveCeiling + (stepDt * 3.0))
            end
            vpCurrentTargetSpeed = (now < unlockRecoveryUntil) and UNLOCK_RECOVERY_SPEED or vpAdaptiveCeiling
            if math.abs(hum.WalkSpeed - vpCurrentTargetSpeed) > 0.05 then
                hum.WalkSpeed = vpCurrentTargetSpeed
            end
            return
        end

        idleAccumTime = 0
        continuousMoveTime += stepDt

        -- Fase 2: Detektor Penguncian Posisi Server (Closed-Loop Stall Guard)
        if not sampleStartPos then
            sampleStartPos = curPos
            sampleStartTime = now
        else
            local elapsed = now - sampleStartTime
            if elapsed >= 0.20 then
                local flatDelta = Vector3.new(curPos.X - sampleStartPos.X, 0, curPos.Z - sampleStartPos.Z)
                local actualSpeed = flatDelta.Magnitude / elapsed

                -- Jika input gerak aktif namun posisi nyata tertahan server (< 6.0 studs/s),
                -- turunkan kecepatan ke 15.0 WS (< 16 WS) agar server segera melepas kunci posisi
                if actualSpeed < 6.0 and now >= unlockRecoveryUntil then
                    unlockRecoveryUntil = now + 0.75
                    vpAdaptiveCeiling = math.max(18.5, vpAdaptiveCeiling - 2.0)
                    continuousMoveTime = 0
                end

                sampleStartPos = curPos
                sampleStartTime = now
            end
        end

        -- Fase 3: Penentuan Kecepatan Efektif (Pemulihan / Micro-Cadence / Stabil)
        if now < unlockRecoveryUntil then
            vpCurrentTargetSpeed = UNLOCK_RECOVERY_SPEED
        else
            local activeCap = math.min(vpWalkSpeed, vpAdaptiveCeiling)
            if activeCap > 19.5 then
                -- Micro-Cadence otomatis saat tombol ditahan (0.22s stride kencang + 0.08s glide 16 WS)
                -- Menjaga rata-rata paket jaringan di bawah batas kunci server tanpa menghentikan langkah
                local cyclePos = continuousMoveTime % 0.30
                if cyclePos > 0.22 then
                    vpCurrentTargetSpeed = GLIDE_SYNC_SPEED
                else
                    vpCurrentTargetSpeed = activeCap
                end
            else
                vpCurrentTargetSpeed = activeCap
            end
        end

        if math.abs(hum.WalkSpeed - vpCurrentTargetSpeed) > 0.05 then
            hum.WalkSpeed = vpCurrentTargetSpeed
        end
    end))

    ctx.AddToggle(ctx.PlayerPage, "Aktifkan Lari (Speed)", "Lari adaptif anti-kunci server • Aman saat ditahan (pendam) maupun tap", false, function(s)
        vpSpeedEnabled = s
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        resetSpeedController(root and root.Position or nil)
        if s then
            if hum and hum.WalkSpeed > 0 and hum.WalkSpeed <= 20 then
                vpDefaultWalkSpeed = hum.WalkSpeed
            end
            if hum then hum.WalkSpeed = vpCurrentTargetSpeed end
        else
            restoreDefaultWalkSpeed()
        end
    end)
    ctx.AddSlider(ctx.PlayerPage, "Kecepatan Lari", 16, 36, 23, "WS", function(v)
        vpWalkSpeed = v
        vpAdaptiveCeiling = v
        if tick() >= unlockRecoveryUntil then
            vpCurrentTargetSpeed = v
        end
        if vpSpeedEnabled and not vpFlyEnabled and player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = vpCurrentTargetSpeed end
        end
    end)

    -- 1.2 Stealth Fly
    ctx.AddSectionHeader(ctx.PlayerPage, "Stealth Fly & Server Bypass")
    vpFlyToggleObj = ctx.AddToggle(ctx.PlayerPage, "Stealth Fly [F]", "Hover stabil & mendarat mulus • WASD/Space/Ctrl", false, function(s)
        if s then
            vpStartFlying()
            if not vpFlyEnabled and vpFlyToggleObj then vpFlyToggleObj.Set(false, true) end
        else
            vpStopFlying()
        end
    end)
    ctx.AddToggle(ctx.PlayerPage, "Ground-Pulse Reset", "Sentuh tanah otomatis tiap 1.3s agar tidak di-kick server", false, function(s) vpGroundPulseEnabled = s end)
    ctx.AddSlider(ctx.PlayerPage, "Kecepatan Terbang", 16, 150, 48, "SPD", function(v) vpFlySpeed = v end)

    -- 1.3 Teleportasi Pemain
    ctx.AddSectionHeader(ctx.PlayerPage, "Teleportasi Pemain")
    local tpStatusToken = 0
    local tpCard = Instance.new("Frame", ctx.PlayerPage)
    tpCard.Size = UDim2.new(1, 0, 0, 38)
    tpCard.BackgroundColor3 = ctx.Theme.BgCard
    tpCard.BorderSizePixel = 0
    Instance.new("UICorner", tpCard).CornerRadius = UDim.new(0, 7)
    local tpCardStroke = Instance.new("UIStroke", tpCard)
    tpCardStroke.Color = ctx.Theme.Border
    tpCardStroke.Thickness = 0.8

    local tpTitle = Instance.new("TextLabel", tpCard)
    tpTitle.Position = UDim2.new(0, 10, 0, 5)
    tpTitle.Size = UDim2.new(1, -144, 0, 14)
    tpTitle.BackgroundTransparency = 1
    tpTitle.Text = "Teleport ke Player"
    tpTitle.TextColor3 = ctx.Theme.TextPrimary
    tpTitle.TextXAlignment = Enum.TextXAlignment.Left
    tpTitle.Font = Enum.Font.GothamBold
    tpTitle.TextSize = 10.5

    local tpSub = Instance.new("TextLabel", tpCard)
    tpSub.Position = UDim2.new(0, 10, 0, 20)
    tpSub.Size = UDim2.new(1, -144, 0, 13)
    tpSub.BackgroundTransparency = 1
    tpSub.Text = "Target: Belum dipilih"
    tpSub.TextColor3 = ctx.Theme.TextMuted
    tpSub.TextXAlignment = Enum.TextXAlignment.Left
    tpSub.TextTruncate = Enum.TextTruncate.AtEnd
    tpSub.Font = Enum.Font.Gotham
    tpSub.TextSize = 8.8

    local selectTargetBtn = Instance.new("TextButton", tpCard)
    selectTargetBtn.Position = UDim2.new(1, -128, 0.5, -10.5)
    selectTargetBtn.Size = UDim2.new(0, 62, 0, 21)
    selectTargetBtn.BackgroundColor3 = ctx.Theme.BgInput
    selectTargetBtn.Text = "PILIH ▾"
    selectTargetBtn.TextColor3 = ctx.Theme.TextPrimary
    selectTargetBtn.Font = Enum.Font.GothamBold
    selectTargetBtn.TextSize = 9
    Instance.new("UICorner", selectTargetBtn).CornerRadius = UDim.new(0, 5)

    local tpExecBtn = Instance.new("TextButton", tpCard)
    tpExecBtn.Position = UDim2.new(1, -60, 0.5, -10.5)
    tpExecBtn.Size = UDim2.new(0, 50, 0, 21)
    tpExecBtn.BackgroundColor3 = ctx.Theme.Accent
    tpExecBtn.Text = "TP"
    tpExecBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    tpExecBtn.Font = Enum.Font.GothamBlack
    tpExecBtn.TextSize = 9.5
    Instance.new("UICorner", tpExecBtn).CornerRadius = UDim.new(0, 5)

    local tpDropdown = Instance.new("Frame", ctx.PlayerPage)
    tpDropdown.Size = UDim2.new(1, 0, 0, 126)
    tpDropdown.BackgroundColor3 = ctx.Theme.BgCard
    tpDropdown.BorderSizePixel = 0
    tpDropdown.Visible = false
    Instance.new("UICorner", tpDropdown).CornerRadius = UDim.new(0, 7)
    local tpDropStroke = Instance.new("UIStroke", tpDropdown)
    tpDropStroke.Color = ctx.Theme.AccentDark
    tpDropStroke.Thickness = 0.8

    local tpSearchBox = Instance.new("TextBox", tpDropdown)
    tpSearchBox.Position = UDim2.new(0, 8, 0, 7)
    tpSearchBox.Size = UDim2.new(1, -16, 0, 22)
    tpSearchBox.BackgroundColor3 = ctx.Theme.BgInput
    tpSearchBox.PlaceholderText = "Cari nama / @username..."
    tpSearchBox.Text = ""
    tpSearchBox.TextColor3 = ctx.Theme.TextPrimary
    tpSearchBox.Font = Enum.Font.Gotham
    tpSearchBox.TextSize = 9.5
    tpSearchBox.ClearTextOnFocus = false
    Instance.new("UICorner", tpSearchBox).CornerRadius = UDim.new(0, 5)

    local tpScroll = Instance.new("ScrollingFrame", tpDropdown)
    tpScroll.Position = UDim2.new(0, 8, 0, 34)
    tpScroll.Size = UDim2.new(1, -16, 1, -41)
    tpScroll.BackgroundTransparency = 1
    tpScroll.BorderSizePixel = 0
    tpScroll.ScrollBarThickness = 2
    tpScroll.ScrollBarImageColor3 = ctx.Theme.Accent
    tpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    Instance.new("UIListLayout", tpScroll).Padding = UDim.new(0, 3)

    local function getTargetDefaultLabel()
        if vpSelectedTarget and vpSelectedTarget.Parent == Players then
            return string.format("Target: %s (@%s)", vpSelectedTarget.DisplayName, vpSelectedTarget.Name)
        end
        return "Target: Belum dipilih"
    end

    local function showTpFeedback(msg, color)
        tpStatusToken += 1
        local token = tpStatusToken
        tpSub.TextColor3 = color
        tpSub.Text = msg
        task.delay(1.8, function()
            if tpStatusToken == token and tpSub and tpSub.Parent then
                tpSub.TextColor3 = ctx.Theme.TextMuted
                tpSub.Text = getTargetDefaultLabel()
            end
        end)
    end

    local function refreshPlayerDropdown()
        for _, child in ipairs(tpScroll:GetChildren()) do
            if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end
        end
        local query = tpSearchBox.Text:match("^%s*(.-)%s*$"):lower()
        local count = 0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and (query == "" or plr.DisplayName:lower():find(query, 1, true) or plr.Name:lower():find(query, 1, true)) then
                count += 1
                local isSelected = (vpSelectedTarget == plr)
                local itemBtn = Instance.new("TextButton", tpScroll)
                itemBtn.Size = UDim2.new(1, -4, 0, 22)
                itemBtn.BackgroundColor3 = isSelected and ctx.Theme.AccentDark or ctx.Theme.BgInput
                itemBtn.Text = string.format("  %s (@%s)", plr.DisplayName, plr.Name)
                itemBtn.TextColor3 = isSelected and Color3.new(1, 1, 1) or ctx.Theme.TextPrimary
                itemBtn.TextXAlignment = Enum.TextXAlignment.Left
                itemBtn.Font = isSelected and Enum.Font.GothamBold or Enum.Font.GothamMedium
                itemBtn.TextSize = 9.2
                Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)
                itemBtn.MouseButton1Click:Connect(function()
                    vpSelectedTarget = plr
                    tpSub.TextColor3 = ctx.Theme.TextMuted
                    tpSub.Text = getTargetDefaultLabel()
                    tpDropdown.Visible = false
                    selectTargetBtn.Text = "PILIH ▾"
                end)
            end
        end
        if count == 0 then
            local emptyLbl = Instance.new("TextLabel", tpScroll)
            emptyLbl.Size = UDim2.new(1, 0, 0, 24)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "Tidak ada pemain lain ditemukan"
            emptyLbl.TextColor3 = ctx.Theme.TextMuted
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 9
        end
    end

    selectTargetBtn.MouseButton1Click:Connect(function()
        local nextState = not tpDropdown.Visible
        tpDropdown.Visible = nextState
        selectTargetBtn.Text = nextState and "TUTUP ▴" or "PILIH ▾"
        if nextState then refreshPlayerDropdown() end
    end)
    tpSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if tpDropdown.Visible then refreshPlayerDropdown() end
    end)
    ctx.TrackConnection(Players.PlayerAdded:Connect(function()
        if tpDropdown.Visible then refreshPlayerDropdown() end
    end))
    ctx.TrackConnection(Players.PlayerRemoving:Connect(function(leavingPlr)
        if vpSelectedTarget == leavingPlr then
            vpSelectedTarget = nil
            showTpFeedback("Target keluar dari server", ctx.Theme.Danger)
        end
        if tpDropdown.Visible then refreshPlayerDropdown() end
    end))

    tpExecBtn.MouseButton1Click:Connect(function()
        if not vpSelectedTarget or vpSelectedTarget.Parent ~= Players then
            tpDropdown.Visible = true
            selectTargetBtn.Text = "TUTUP ▴"
            refreshPlayerDropdown()
            showTpFeedback("Pilih pemain tujuan dulu!", ctx.Theme.Accent)
            return
        end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            showTpFeedback("Karakter kamu belum siap!", ctx.Theme.Danger)
            return
        end
        local targetChar = vpSelectedTarget.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
        if not targetRoot or not targetHum or targetHum.Health <= 0 then
            showTpFeedback("Target belum spawn / mati!", ctx.Theme.Danger)
            return
        end
        if hum.Sit then hum.Sit = false end
        local destCFrame = targetRoot.CFrame * CFrame.new(0, 1.5, 3)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = destCFrame
        resetSpeedController(destCFrame.Position)
        if vpFlyEnabled then vpFlyPos = destCFrame.Position end
        showTpFeedback("Berhasil TP ke @" .. vpSelectedTarget.Name, ctx.Theme.Success)
    end)

    -- 1.4 Infinite Jump & Noclip (Tanpa Reset Karakter)
    ctx.AddSectionHeader(ctx.PlayerPage, "Utilitas Karakter")
    ctx.AddToggle(ctx.PlayerPage, "Infinite Jump", "Lompat tanpa batas di udara", false, function(s) vpInfJumpEnabled = s end)
    ctx.TrackConnection(UserInputService.JumpRequest:Connect(function()
        if vpInfJumpEnabled and player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
        end
    end))

    ctx.AddToggle(ctx.PlayerPage, "Noclip", "Tembus tembok & rintangan map", false, function(state)
        vpNoclipEnabled = state
        if state then
            if not vpNoclipConn then
                vpNoclipConn = RunService.Stepped:Connect(function()
                    if vpNoclipEnabled and player.Character then
                        for _, part in ipairs(player.Character:GetDescendants()) do
                            if part:IsA("BasePart") and part.CanCollide then
                                vpOriginalCollide[part] = true
                                part.CanCollide = false
                            end
                        end
                    end
                end)
            end
        else
            vpDisableNoclipAndRestore()
        end
    end)

    -- ======================================================
    -- KATEGORI 2: SURVIVOR (AUTO PARRY DAGGER + ANTI-VOID WAJIB)
    -- ======================================================
    local survivorPage = ctx.CreateTab("Survivor", "🛡", 2)

    local autoParryEnabled = false
    local parryShowRadiusRing = true
    local parryRadiusStuds = 15
    local parryAutoEquipDagger = false
    local parryProximityTrigger = true
    local parryStatusLbl = nil

    local lastParryExecTime = 0
    local parryFlashUntil = 0
    local floorGuardUntil = 0
    local lastSafeGroundPos = nil
    local monitoredCharacters = {}
    local parryRingFolder = nil
    local parryRingSegments = {}
    local RING_SEGMENT_COUNT = 48

    local floorRayParams = RaycastParams.new()
    floorRayParams.FilterType = Enum.RaycastFilterType.Exclude

    local DAGGER_KEYWORDS = { "dagger", "parry", "knife", "deflect", "block", "counter", "blade", "shiv", "dirk", "pisau", "belati", "stun", "shank" }
    local ATTACK_ANIM_KEYWORDS = { "swing", "attack", "slash", "hit", "lunge", "stab", "strike", "punch", "m1", "chop", "cleave", "kill", "execute", "basic" }
    local NON_ATTACK_ANIM_KEYWORDS = { "idle", "walk", "run", "jump", "fall", "climb", "swim", "sit", "emote", "dance", "crouch", "vault", "gen", "repair", "heal" }
    local SWING_SOUND_KEYWORDS = { "swing", "slash", "whoosh", "woosh", "stab", "hit", "attack", "knife", "blade", "machete", "chop", "lunge", "strike" }

    local RING_COLOR_IDLE = Color3.fromRGB(0, 210, 255)
    local RING_COLOR_ALERT = Color3.fromRGB(245, 175, 55)
    local RING_COLOR_PARRY = Color3.fromRGB(45, 210, 125)
    local currentRingColor = nil

    local function destroyParryRing()
        if parryRingFolder and parryRingFolder.Parent then
            pcall(function() parryRingFolder:Destroy() end)
        end
        parryRingFolder = nil
        table.clear(parryRingSegments)
        currentRingColor = nil
    end

    local function ensureParryRing()
        if parryRingFolder and parryRingFolder.Parent and #parryRingSegments == RING_SEGMENT_COUNT then return end
        destroyParryRing()
        local folder = Instance.new("Folder")
        folder.Name = "PK_ParryRadiusRing"
        folder.Parent = workspace
        parryRingFolder = folder

        for i = 1, RING_SEGMENT_COUNT do
            local seg = Instance.new("Part")
            seg.Name = "RingSeg_" .. tostring(i)
            seg.Anchored = true
            seg.CanCollide = false
            seg.CanTouch = false
            seg.CanQuery = false
            seg.CastShadow = false
            seg.Material = Enum.Material.Neon
            seg.Transparency = 0.25
            seg.Color = RING_COLOR_IDLE
            seg.Size = Vector3.new(0.18, 0.12, 1.0)
            seg.Parent = folder
            parryRingSegments[i] = seg
        end
        currentRingColor = RING_COLOR_IDLE
    end

    local function updateParryRingTransform(centerPos, radius, ringColor)
        ensureParryRing()
        if not parryRingFolder then return end
        local stepAngle = (math.pi * 2) / RING_SEGMENT_COUNT
        local chordLen = (2 * radius * math.sin(stepAngle * 0.5)) + 0.08
        local applyColor = (currentRingColor ~= ringColor)
        if applyColor then currentRingColor = ringColor end

        for i = 1, RING_SEGMENT_COUNT do
            local seg = parryRingSegments[i]
            if seg and seg.Parent then
                local theta = (i - 0.5) * stepAngle
                local segPos = Vector3.new(centerPos.X + math.cos(theta) * radius, centerPos.Y, centerPos.Z + math.sin(theta) * radius)
                local tangent = Vector3.new(-math.sin(theta), 0, math.cos(theta))
                seg.Size = Vector3.new(0.18, 0.10, chordLen)
                seg.CFrame = CFrame.lookAt(segPos, segPos + tangent)
                if applyColor then seg.Color = ringColor end
            end
        end
    end

    local function enforceAntiVoidFloor(char, root, hum)
        if not autoParryEnabled or vpFlyEnabled or vpNoclipEnabled or not char or not root or not hum then return end
        local filterList = { char }
        if parryRingFolder then table.insert(filterList, parryRingFolder) end
        floorRayParams.FilterDescendantsInstances = filterList

        local standHeight = hum.HipHeight + (root.Size.Y * 0.5)
        local rayDown = workspace:Raycast(root.Position + Vector3.new(0, 1.5, 0), Vector3.new(0, -18, 0), floorRayParams)
        if rayDown and rayDown.Instance and rayDown.Instance.CanCollide then
            local minAllowedY = rayDown.Position.Y + standHeight
            if root.Position.Y < (minAllowedY - 0.15) then
                local vel = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(vel.X * 0.35, math.max(0, vel.Y), vel.Z * 0.35)
                local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
                local dir = (look.Magnitude > 0.001) and look.Unit or Vector3.new(0, 0, -1)
                local fixedPos = Vector3.new(root.Position.X, minAllowedY + 0.08, root.Position.Z)
                root.CFrame = CFrame.lookAt(fixedPos, fixedPos + dir)
            else
                lastSafeGroundPos = root.Position
            end
        elseif lastSafeGroundPos and (lastSafeGroundPos.Y - root.Position.Y) > 6.5 then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
            local dir = (look.Magnitude > 0.001) and look.Unit or Vector3.new(0, 0, -1)
            local recoverPos = lastSafeGroundPos + Vector3.new(0, 0.5, 0)
            root.CFrame = CFrame.lookAt(recoverPos, recoverPos + dir)
        end
    end

    local function findPlayerDaggerTool()
        local char = player.Character
        if not char then return nil, false end
        for _, item in ipairs(char:GetChildren()) do
            if item:IsA("Tool") and matchesAny(item.Name, DAGGER_KEYWORDS) then return item, true end
        end
        local backpack = player:FindFirstChild("Backpack")
        if backpack then
            for _, item in ipairs(backpack:GetChildren()) do
                if item:IsA("Tool") and matchesAny(item.Name, DAGGER_KEYWORDS) then return item, false end
            end
        end
        return nil, false
    end

    local function executeAutoParryDagger(attackerName, triggerSource)
        local now = tick()
        if (now - lastParryExecTime) < 0.80 then return false end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not root or not hum or hum.Health <= 0 then return false end

        lastParryExecTime = now
        parryFlashUntil = now + 0.55
        floorGuardUntil = now + 0.75
        enforceAntiVoidFloor(char, root, hum)
        if not lastSafeGroundPos then lastSafeGroundPos = root.Position end

        local daggerTool, isEquipped = findPlayerDaggerTool()
        if daggerTool then
            if not isEquipped and parryAutoEquipDagger then pcall(function() hum:EquipTool(daggerTool) end) end
            pcall(function() daggerTool:Activate() end)
        end

        for _, scope in ipairs({ char, ReplicatedStorage }) do
            for _, desc in ipairs(scope:GetDescendants()) do
                if desc:IsA("RemoteEvent") then
                    local rLower = desc.Name:lower()
                    if rLower:find("parry", 1, true) or rLower:find("dagger", 1, true) or rLower:find("block", 1, true) or rLower:find("counter", 1, true) or rLower:find("deflect", 1, true) then
                        pcall(function() desc:FireServer() end)
                    end
                end
            end
        end

        sendUniversalKey(Enum.KeyCode.E, 0x45)
        sendUniversalKey(Enum.KeyCode.Q, 0x51)
        sendUniversalClick()

        if parryStatusLbl then
            parryStatusLbl.Text = string.format("Status: ✓ PARRY INSTAN! (%s • %s)", attackerName, triggerSource)
        end
        return true
    end

    local function onKillerAttackSignal(targetPlr, srcLabel)
        if not autoParryEnabled or not targetPlr or targetPlr == player then return end
        if not getPlayerRoleFast(targetPlr) then return end
        local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local kRoot = targetPlr.Character and targetPlr.Character:FindFirstChild("HumanoidRootPart")
        if not myRoot or not kRoot then return end
        if (kRoot.Position - myRoot.Position).Magnitude <= (parryRadiusStuds + 1.5) then
            executeAutoParryDagger(targetPlr.DisplayName, srcLabel)
        end
    end

    local function bindCharacterSensors(targetPlr, char)
        if not targetPlr or targetPlr == player or not char or monitoredCharacters[char] then return end
        local conns = {}
        monitoredCharacters[char] = conns

        local function attachAnimator(hum)
            local animator = hum:FindFirstChildOfClass("Animator") or hum
            table.insert(conns, animator.AnimationPlayed:Connect(function(track)
                local animName = (track.Name or "")
                local animId = (track.Animation and track.Animation.Name or "")
                local combined = (animName .. " " .. animId):lower()
                if matchesAny(combined, NON_ATTACK_ANIM_KEYWORDS) then return end
                if matchesAny(combined, ATTACK_ANIM_KEYWORDS)
                    or track.Priority == Enum.AnimationPriority.Action
                    or track.Priority == Enum.AnimationPriority.Action2
                    or track.Priority == Enum.AnimationPriority.Action3
                    or track.Priority == Enum.AnimationPriority.Action4 then
                    onKillerAttackSignal(targetPlr, "Anim:" .. (animName ~= "" and animName or "Action"))
                end
            end))
        end

        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then attachAnimator(hum) end

        local function attachDescendantSensor(desc)
            if desc:IsA("Humanoid") then
                attachAnimator(desc)
            elseif desc:IsA("Tool") then
                roleCache[targetPlr] = nil
                table.insert(conns, desc.Activated:Connect(function() onKillerAttackSignal(targetPlr, "Tool:" .. desc.Name) end))
            elseif desc:IsA("Sound") then
                table.insert(conns, desc.Played:Connect(function()
                    if matchesAny(desc.Name, SWING_SOUND_KEYWORDS) then onKillerAttackSignal(targetPlr, "Sound:" .. desc.Name) end
                end))
            elseif desc:IsA("Trail") or desc:IsA("Beam") then
                table.insert(conns, desc:GetPropertyChangedSignal("Enabled"):Connect(function()
                    if desc.Enabled then onKillerAttackSignal(targetPlr, "SlashVFX:" .. desc.Name) end
                end))
            end
        end

        for _, desc in ipairs(char:GetDescendants()) do attachDescendantSensor(desc) end
        table.insert(conns, char.DescendantAdded:Connect(attachDescendantSensor))
        table.insert(conns, char.AncestryChanged:Connect(function(_, newParent)
            if not newParent and monitoredCharacters[char] then
                for _, c in ipairs(monitoredCharacters[char]) do if c.Connected then c:Disconnect() end end
                monitoredCharacters[char] = nil
            end
        end))
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= player then
            if plr.Character then bindCharacterSensors(plr, plr.Character) end
            ctx.TrackConnection(plr.CharacterAdded:Connect(function(newChar) bindCharacterSensors(plr, newChar) end))
        end
    end
    ctx.TrackConnection(Players.PlayerAdded:Connect(function(newPlr)
        if newPlr ~= player then
            ctx.TrackConnection(newPlr.CharacterAdded:Connect(function(newChar) bindCharacterSensors(newPlr, newChar) end))
        end
    end))

    ctx.TrackConnection(RunService.Heartbeat:Connect(function()
        if not autoParryEnabled then return end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if char and root and hum and hum.Health > 0 and tick() <= floorGuardUntil then
            enforceAntiVoidFloor(char, root, hum)
        end
    end))

    ctx.TrackConnection(RunService.RenderStepped:Connect(function()
        if not autoParryEnabled then destroyParryRing(); return end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not char or not root or not hum or hum.Health <= 0 then destroyParryRing(); return end

        local now = tick()
        if now <= floorGuardUntil then enforceAntiVoidFloor(char, root, hum) end

        local myPos = root.Position
        local killerInsideRadius = false
        for _, targetPlr in ipairs(Players:GetPlayers()) do
            if targetPlr ~= player and getPlayerRoleFast(targetPlr) then
                local kChar = targetPlr.Character
                local kRoot = kChar and kChar:FindFirstChild("HumanoidRootPart")
                local kHum = kChar and kChar:FindFirstChildOfClass("Humanoid")
                if kChar and kRoot and kHum and kHum.Health > 0 then
                    local dist = (kRoot.Position - myPos).Magnitude
                    if dist <= parryRadiusStuds then
                        killerInsideRadius = true
                        if kChar:GetAttribute("Attacking") == true or kChar:GetAttribute("IsAttacking") == true or kChar:GetAttribute("Swinging") == true or kChar:GetAttribute("IsSwinging") == true or kChar:GetAttribute("M1") == true then
                            executeAutoParryDagger(targetPlr.DisplayName, "Attr:Attack")
                            break
                        end
                        local toMe = myPos - kRoot.Position
                        if toMe.Magnitude > 0.01 then
                            local toMeDir = toMe.Unit
                            local facingDot = kRoot.CFrame.LookVector:Dot(toMeDir)
                            local approachSpeed = kRoot.AssemblyLinearVelocity:Dot(toMeDir)
                            if approachSpeed >= 15.5 and facingDot >= 0.45 then
                                executeAutoParryDagger(targetPlr.DisplayName, "Lunge")
                                break
                            elseif parryProximityTrigger and dist <= math.min(parryRadiusStuds, 8.5) and facingDot >= 0.62 then
                                executeAutoParryDagger(targetPlr.DisplayName, "CloseStrike")
                                break
                            end
                        end
                    end
                end
            end
        end

        if parryShowRadiusRing then
            local footY = myPos.Y - (hum.HipHeight + (root.Size.Y * 0.5)) + 0.12
            local ringColor = (now < parryFlashUntil) and RING_COLOR_PARRY or (killerInsideRadius and RING_COLOR_ALERT or RING_COLOR_IDLE)
            updateParryRingTransform(Vector3.new(myPos.X, footY, myPos.Z), parryRadiusStuds, ringColor)
        else
            destroyParryRing()
        end
    end))

    ctx.AddSectionHeader(survivorPage, "Survivor • Auto Parry Dagger")
    ctx.AddToggle(survivorPage, "Aktifkan Auto Parry Dagger", "Deteksi Killer instan 0ms & proteksi anti-void otomatis", false, function(state)
        autoParryEnabled = state
        table.clear(roleCache)
        lastSafeGroundPos = nil
        if not state then destroyParryRing() end
        if parryStatusLbl then
            parryStatusLbl.Text = state and string.format("Status: Siaga (Radius %d studs) • Target: Killer Only", parryRadiusStuds) or "Status: Non-aktif"
        end
    end)
    ctx.AddToggle(survivorPage, "Tampilkan Radius Lingkaran", "Cincin indikator jarak parry di sekitar kaki karakter", true, function(s)
        parryShowRadiusRing = s
        if not s then destroyParryRing() end
    end)
    ctx.AddToggle(survivorPage, "Trigger Jarak Dekat Killer", "Parry otomatis saat Killer menghadap & menempel dekat", true, function(s) parryProximityTrigger = s end)
    ctx.AddSlider(survivorPage, "Jangkauan Radius Parry", 6, 30, 15, "STUDS", function(val)
        parryRadiusStuds = val
        if autoParryEnabled and parryStatusLbl and tick() > parryFlashUntil then
            parryStatusLbl.Text = string.format("Status: Siaga (Radius %d studs) • Target: Killer Only", parryRadiusStuds)
        end
    end)

    local _, pSub = ctx.AddInfoBanner(survivorPage, "Status: Non-aktif • Hanya merespons Killer di dalam lingkaran.", ctx.Theme.AccentDark, ctx.Theme.TextMuted)
    parryStatusLbl = pSub

    -- ======================================================
    -- KATEGORI 3: KILLER (ANTI-FLASH & ANTI-SLOW TERPISAH)
    -- ======================================================
    local killerPage = ctx.CreateTab("Killer", "🔪", 2)

    local killerAntiFlashEnabled = false
    local killerAntiSlowEnabled = false

    local FLASH_GUI_KEYWORDS = { "flash", "blind", "whiteout", "white", "stun", "glare", "light", "flare", "bang", "daze", "smoke", "burn", "eye", "beam", "bright" }
    local BLIND_ATTR_KEYWORDS = { "blind", "flash", "whiteout", "glare", "daze" }
    local SLOW_ATTR_KEYWORDS = { "slow", "hinder", "stun", "freeze", "trap", "snare", "web", "cripple", "parry", "dagger" }

    local baselineExposure = Lighting.ExposureCompensation
    local baselinePostFx = {}
    local hiddenFlashGuis = {}
    local killerNormalWalkSpeed = 16
    local activeWalkSpeedConn = nil

    local function captureLightingBaseline()
        baselineExposure = Lighting.ExposureCompensation
        table.clear(baselinePostFx)
        for _, inst in ipairs(Lighting:GetDescendants()) do
            if inst:IsA("ColorCorrectionEffect") then
                baselinePostFx[inst] = { Brightness = inst.Brightness, Contrast = inst.Contrast, Saturation = inst.Saturation, TintColor = inst.TintColor, Enabled = inst.Enabled }
            elseif inst:IsA("BlurEffect") then
                baselinePostFx[inst] = { Size = inst.Size, Enabled = inst.Enabled }
            elseif inst:IsA("BloomEffect") then
                baselinePostFx[inst] = { Intensity = inst.Intensity, Size = inst.Size, Threshold = inst.Threshold, Enabled = inst.Enabled }
            end
        end
    end

    local function restoreLightingBaseline()
        pcall(function() Lighting.ExposureCompensation = baselineExposure end)
        for inst, props in pairs(baselinePostFx) do
            if inst and inst.Parent then
                pcall(function()
                    for k, v in pairs(props) do inst[k] = v end
                end)
            end
        end
        for guiObj, origState in pairs(hiddenFlashGuis) do
            if guiObj and guiObj.Parent then
                pcall(function()
                    if origState.Visible ~= nil then guiObj.Visible = origState.Visible end
                    if origState.BackgroundTransparency ~= nil then guiObj.BackgroundTransparency = origState.BackgroundTransparency end
                    if origState.ImageTransparency ~= nil then guiObj.ImageTransparency = origState.ImageTransparency end
                end)
            end
        end
        table.clear(hiddenFlashGuis)
    end

    local function isBrightWhiteColor(col)
        return col and (col.R >= 0.82 and col.G >= 0.82 and col.B >= 0.72)
    end

    local function neutralizeFlashOverlay(guiObj)
        if not guiObj or not guiObj.Parent then return end
        local ancestorGui = guiObj:FindFirstAncestorOfClass("ScreenGui")
        if ancestorGui and ancestorGui.Name == "PapmaKeuhModern" then return end

        if guiObj:IsA("Frame") or guiObj:IsA("ImageLabel") or guiObj:IsA("CanvasGroup") then
            local nameMatch = matchesAny(guiObj.Name, FLASH_GUI_KEYWORDS) or (ancestorGui and matchesAny(ancestorGui.Name, FLASH_GUI_KEYWORDS))
            local isFullscreen = (guiObj.Size.X.Scale >= 0.85 and guiObj.Size.Y.Scale >= 0.85)
            local isWhiteBg = isBrightWhiteColor(guiObj.BackgroundColor3) and guiObj.BackgroundTransparency < 0.82

            if (nameMatch and (isFullscreen or isWhiteBg)) or (isFullscreen and isWhiteBg) then
                if not hiddenFlashGuis[guiObj] then
                    hiddenFlashGuis[guiObj] = {
                        Visible = guiObj.Visible,
                        BackgroundTransparency = guiObj.BackgroundTransparency,
                        ImageTransparency = guiObj:IsA("ImageLabel") and guiObj.ImageTransparency or nil,
                    }
                end
                if guiObj.Visible then guiObj.Visible = false end
                guiObj.BackgroundTransparency = 1
                if guiObj:IsA("ImageLabel") then guiObj.ImageTransparency = 1 end
            end
        end
    end

    local function sweepAntiFlash()
        if not killerAntiFlashEnabled then return end
        if Lighting.ExposureCompensation > (baselineExposure + 0.35) then
            Lighting.ExposureCompensation = baselineExposure
        end

        for _, inst in ipairs(Lighting:GetDescendants()) do
            if inst:IsA("ColorCorrectionEffect") and inst.Enabled then
                local base = baselinePostFx[inst]
                if base then
                    if inst.Brightness > (base.Brightness + 0.15) then inst.Brightness = base.Brightness end
                    if isBrightWhiteColor(inst.TintColor) and not isBrightWhiteColor(base.TintColor) then inst.TintColor = base.TintColor end
                    if inst.Contrast > (base.Contrast + 0.35) then inst.Contrast = base.Contrast end
                elseif inst.Brightness > 0.15 or isBrightWhiteColor(inst.TintColor) or matchesAny(inst.Name, FLASH_GUI_KEYWORDS) then
                    inst.Enabled = false
                end
            elseif inst:IsA("BlurEffect") and inst.Enabled then
                local base = baselinePostFx[inst]
                if base then
                    if inst.Size > (base.Size + 3) then inst.Size = base.Size end
                elseif inst.Size > 3 or matchesAny(inst.Name, FLASH_GUI_KEYWORDS) then
                    inst.Enabled = false
                end
            elseif inst:IsA("BloomEffect") and inst.Enabled then
                local base = baselinePostFx[inst]
                if base then
                    if inst.Intensity > (base.Intensity + 0.5) then inst.Intensity = base.Intensity end
                elseif inst.Intensity > 1.2 or matchesAny(inst.Name, FLASH_GUI_KEYWORDS) then
                    inst.Enabled = false
                end
            end
        end

        local pGui = player:FindFirstChild("PlayerGui")
        if pGui then
            for _, desc in ipairs(pGui:GetDescendants()) do neutralizeFlashOverlay(desc) end
        end

        for _, scope in ipairs({ player, player.Character }) do
            if scope then
                for attrName, attrVal in pairs(scope:GetAttributes()) do
                    if matchesAny(attrName, BLIND_ATTR_KEYWORDS) then
                        if type(attrVal) == "boolean" and attrVal == true then scope:SetAttribute(attrName, false)
                        elseif type(attrVal) == "number" and attrVal > 0 then scope:SetAttribute(attrName, 0) end
                    end
                end
            end
        end
    end

    local function bindCharacterAntiSlow(char)
        if activeWalkSpeedConn then activeWalkSpeedConn:Disconnect(); activeWalkSpeedConn = nil end
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
        if not hum then return end

        killerNormalWalkSpeed = (hum.WalkSpeed >= 16 and hum.WalkSpeed <= 24) and hum.WalkSpeed or 16
        activeWalkSpeedConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            -- Jangan bentrok dengan modul Lari di tab Player
            if not killerAntiSlowEnabled or vpSpeedEnabled then return end
            local currentSpd = hum.WalkSpeed
            if currentSpd >= killerNormalWalkSpeed then
                if currentSpd <= 24 then killerNormalWalkSpeed = currentSpd end
            elseif currentSpd < killerNormalWalkSpeed then
                hum.WalkSpeed = killerNormalWalkSpeed
            end
        end)
    end

    if player.Character then bindCharacterAntiSlow(player.Character) end
    ctx.TrackConnection(player.CharacterAdded:Connect(function(newChar)
        killerNormalWalkSpeed = 16
        bindCharacterAntiSlow(newChar)
    end))

    ctx.TrackConnection(Lighting.DescendantAdded:Connect(function()
        if killerAntiFlashEnabled then task.defer(sweepAntiFlash) end
    end))

    ctx.TrackConnection(RunService.RenderStepped:Connect(function()
        if killerAntiFlashEnabled then sweepAntiFlash() end
    end))

    ctx.TrackConnection(RunService.Heartbeat:Connect(function()
        if not killerAntiSlowEnabled then return end
        local char = player.Character
        if not char then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then return end

        if not vpSpeedEnabled then
            if hum.WalkSpeed < killerNormalWalkSpeed then
                hum.WalkSpeed = killerNormalWalkSpeed
            elseif hum.WalkSpeed > killerNormalWalkSpeed and hum.WalkSpeed <= 24 then
                killerNormalWalkSpeed = hum.WalkSpeed
            end
        end

        if hum.PlatformStand then hum.PlatformStand = false end
        if root.Anchored and not hum.SeatPart then root.Anchored = false end

        for _, scope in ipairs({ player, char }) do
            if scope then
                for attrName, attrVal in pairs(scope:GetAttributes()) do
                    if matchesAny(attrName, SLOW_ATTR_KEYWORDS) then
                        if type(attrVal) == "boolean" and attrVal == true then scope:SetAttribute(attrName, false)
                        elseif type(attrVal) == "number" and attrVal > 0 then scope:SetAttribute(attrName, 0) end
                    end
                end
            end
        end
    end))

    ctx.AddSectionHeader(killerPage, "Killer • Vision & Anti-Debuff")
    ctx.AddToggle(killerPage, "Anti-Flash (Senter & Flashbang)", "Hilangkan layar putih/buta akibat senter, flashbang & flare Survivor", false, function(state)
        killerAntiFlashEnabled = state
        if state then captureLightingBaseline(); sweepAntiFlash() else restoreLightingBaseline() end
    end)
    ctx.AddToggle(killerPage, "Anti-Slow (Efek Item & Senjata)", "Cegah perlambatan gerak akibat senter, parry, trap & item Survivor", false, function(state)
        killerAntiSlowEnabled = state
        if state and not vpSpeedEnabled and player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                if hum.WalkSpeed >= 16 and hum.WalkSpeed <= 24 then killerNormalWalkSpeed = hum.WalkSpeed
                else killerNormalWalkSpeed = 16; hum.WalkSpeed = 16 end
            end
        end
    end)
    ctx.AddInfoBanner(killerPage, "Perlindungan khusus Killer aktif secara terpisah tanpa memengaruhi fitur gerak di tab Player.", ctx.Theme.Border, ctx.Theme.TextMuted)

    -- ======================================================
    -- KATEGORI 4: ESP (KILLER, PLAYER, GENERATOR, TUAS GATE)
    -- ======================================================
    local espMasterEnabled = false
    local espKillerEnabled = true
    local espPlayerEnabled = true
    local espGeneratorEnabled = true
    local espGateEnabled = true
    local espShowTag = true
    local espDistanceLimitEnabled = true
    local espMaxDistance = 1000

    local COLOR_KILLER_FILL = Color3.fromRGB(235, 35, 45)
    local COLOR_KILLER_OUTLINE = Color3.fromRGB(255, 85, 95)
    local COLOR_PLAYER_FILL = Color3.fromRGB(25, 135, 255)
    local COLOR_PLAYER_OUTLINE = Color3.fromRGB(85, 185, 255)
    local COLOR_GEN_WORK_FILL = Color3.fromRGB(255, 200, 20)
    local COLOR_GEN_WORK_OUTLINE = Color3.fromRGB(255, 238, 95)
    local COLOR_GEN_DONE_FILL = Color3.fromRGB(30, 225, 110)
    local COLOR_GEN_DONE_OUTLINE = Color3.fromRGB(115, 255, 165)
    local COLOR_GATE_LOCKED_FILL = Color3.fromRGB(185, 65, 255)
    local COLOR_GATE_LOCKED_OUTLINE = Color3.fromRGB(215, 130, 255)
    local COLOR_GATE_OPEN_FILL = Color3.fromRGB(35, 225, 145)
    local COLOR_GATE_OPEN_OUTLINE = Color3.fromRGB(115, 255, 195)

    local LOBBY_BLOCK_KEYWORDS = { "lobby", "waiting", "intermission", "spawnbox", "pregame", "menu", "shop", "store" }
    local LEVER_KEYWORDS = { "lever", "switch", "handle", "keypad", "panel", "console", "button", "tuas" }

    local espEntries, genEspEntries, gateEspEntries = {}, {}, {}
    local cachedGenerators, cachedGateLevers = {}, {}
    local isScanningWorld, hasCompletedInitialScan, pendingRescan = false, false, false

    local function isInLobbyHierarchy(inst)
        local cur = inst
        while cur and cur ~= workspace do
            if matchesAny(cur.Name, LOBBY_BLOCK_KEYWORDS) then return true end
            cur = cur.Parent
        end
        return false
    end

    local function hasGateContextInAncestors(inst)
        local cur = inst
        while cur and cur ~= workspace do
            local lower = cur.Name:lower()
            if lower:find("gate", 1, true) or lower:find("exit", 1, true) or lower:find("escape", 1, true) then
                return true, cur
            end
            cur = cur.Parent
        end
        return false, nil
    end

    local function resolveObserverPosition()
        local cam = workspace.CurrentCamera
        local localChar = player.Character
        local localRoot = localChar and localChar:FindFirstChild("HumanoidRootPart")
        if cam then
            local camPos = cam.CFrame.Position
            local subj = cam.CameraSubject
            if subj and localChar and not subj:IsDescendantOf(localChar) then return camPos, true end
            if not localRoot or (camPos - localRoot.Position).Magnitude > 35 then return camPos, true end
        end
        if localRoot then return localRoot.Position, false end
        return cam and cam.CFrame.Position or nil, true
    end

    local function isGeneratorName(name)
        if type(name) ~= "string" then return false end
        local lower = name:lower()
        if lower:find("generator", 1, true) then return true end
        return lower == "gen" or lower:match("^gen[%d_%-%s]") ~= nil or lower:match("[%d_%-%s]gen$") ~= nil or lower:match("[%d_%-%s]gen[%d_%-%s]") ~= nil
    end

    local function getModelAnchorPart(obj)
        if obj:IsA("BasePart") then return obj end
        if obj:IsA("Model") then
            if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then return obj.PrimaryPart end
            local bestPart, maxVol = nil, 0
            for _, d in ipairs(obj:GetDescendants()) do
                if d:IsA("BasePart") then
                    local vol = d.Size.X * d.Size.Y * d.Size.Z
                    if vol > maxVol then maxVol = vol; bestPart = d end
                end
            end
            return bestPart
        end
        return nil
    end

    local function isPropLeverSized(targetObj)
        if targetObj:IsA("BasePart") then
            local maxDim = math.max(targetObj.Size.X, targetObj.Size.Y, targetObj.Size.Z)
            local vol = targetObj.Size.X * targetObj.Size.Y * targetObj.Size.Z
            return maxDim >= 0.25 and maxDim <= 7.5 and vol <= 150
        elseif targetObj:IsA("Model") then
            local ok, _, size = pcall(function() return targetObj:GetBoundingBox() end)
            if ok and size then
                local maxDim = math.max(size.X, size.Y, size.Z)
                local vol = size.X * size.Y * size.Z
                return maxDim >= 0.25 and maxDim <= 8.5 and vol <= 220
            end
        end
        return false
    end

    local function resolveSingleLeverTarget(promptOrPart)
        local basePart = nil
        if promptOrPart:IsA("ProximityPrompt") or promptOrPart:IsA("ClickDetector") then
            local p = promptOrPart.Parent
            if p and p:IsA("BasePart") then basePart = p
            elseif p and p:IsA("Attachment") and p.Parent and p.Parent:IsA("BasePart") then basePart = p.Parent end
        elseif promptOrPart:IsA("BasePart") then
            basePart = promptOrPart
        end
        if not basePart or not isPropLeverSized(basePart) then return nil, nil end
        local parentModel = basePart:FindFirstAncestorOfClass("Model")
        if parentModel and parentModel ~= workspace then
            local mLower = parentModel.Name:lower()
            local isLargeContainer = mLower:find("gate", 1, true) or mLower:find("door", 1, true) or mLower:find("exit", 1, true) or mLower:find("escape", 1, true) or mLower:find("map", 1, true) or mLower:find("lobby", 1, true)
            if not isLargeContainer and matchesAny(parentModel.Name, LEVER_KEYWORDS) and isPropLeverSized(parentModel) then
                return parentModel, basePart
            end
        end
        return basePart, basePart
    end

    local function isInsideAnyCharacter(inst)
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then return true end
        end
        return false
    end

    local function buildGeneratorCacheItem(genObj, anchorPart)
        local doneBoolVals, numProgVals, prompts, maxProgVal = {}, {}, {}, nil
        for _, desc in ipairs(genObj:GetDescendants()) do
            if desc:IsA("BoolValue") and matchesAny(desc.Name, { "repaired", "completed", "fixed", "done", "powered", "finished" }) then
                table.insert(doneBoolVals, desc)
            elseif desc:IsA("NumberValue") or desc:IsA("IntValue") then
                if matchesAny(desc.Name, { "maxprogress", "maxcharge", "maxrepair", "goal" }) then maxProgVal = desc
                elseif matchesAny(desc.Name, { "progress", "repair", "percent", "charge" }) then table.insert(numProgVals, desc) end
            elseif desc:IsA("ProximityPrompt") then
                table.insert(prompts, desc)
            end
        end
        return { obj = genObj, anchor = anchorPart, doneBools = doneBoolVals, numVals = numProgVals, maxValObj = maxProgVal, prompts = prompts }
    end

    local DONE_ATTRS = { "Repaired", "IsRepaired", "Completed", "IsCompleted", "Fixed", "Done", "Powered", "Finished" }
    local NUM_ATTRS = { "Progress", "RepairProgress", "Percent", "Percentage", "Charge", "Value" }

    local function readGeneratorStateFast(genItem)
        local genObj = genItem.obj
        if not genObj or not genObj.Parent then return false, nil end
        for _, attr in ipairs(DONE_ATTRS) do
            if genObj:GetAttribute(attr) == true then return true, 100 end
        end
        local attrMax = genObj:GetAttribute("MaxProgress") or genObj:GetAttribute("MaxCharge") or genObj:GetAttribute("Goal")
        for _, attr in ipairs(NUM_ATTRS) do
            local v = genObj:GetAttribute(attr)
            if type(v) == "number" then
                local maxV = attrMax or (v <= 1 and 1 or 100)
                local pct = math.clamp(math.floor((v / math.max(0.001, maxV)) * 100 + 0.5), 0, 100)
                return pct >= 100, pct
            end
        end
        for _, bObj in ipairs(genItem.doneBools) do
            if bObj and bObj.Parent and bObj.Value == true then return true, 100 end
        end
        local maxFromObj = (genItem.maxValObj and genItem.maxValObj.Parent and genItem.maxValObj.Value > 0) and genItem.maxValObj.Value or nil
        for _, nObj in ipairs(genItem.numVals) do
            if nObj and nObj.Parent then
                local v = nObj.Value
                local maxV = maxFromObj or ((v <= 1 and v > 0) and 1 or 100)
                local pct = math.clamp(math.floor((v / math.max(0.001, maxV)) * 100 + 0.5), 0, 100)
                return pct >= 100, pct
            end
        end
        return false, nil
    end

    local function buildGateLeverCacheItem(leverTarget, anchorPart, stateSource)
        local openBools, numVals, prompts = {}, {}, {}
        local sources = { leverTarget }
        if stateSource and stateSource ~= leverTarget then table.insert(sources, stateSource) end
        for _, src in ipairs(sources) do
            for _, desc in ipairs(src:GetDescendants()) do
                if desc:IsA("BoolValue") and matchesAny(desc.Name, { "open", "opened", "unlocked", "powered", "active" }) then
                    table.insert(openBools, desc)
                elseif (desc:IsA("NumberValue") or desc:IsA("IntValue")) and matchesAny(desc.Name, { "progress", "open", "percent" }) then
                    table.insert(numVals, desc)
                elseif desc:IsA("ProximityPrompt") then
                    table.insert(prompts, desc)
                end
            end
        end
        return { target = leverTarget, anchor = anchorPart, source = stateSource or leverTarget, openBools = openBools, numVals = numVals, prompts = prompts }
    end

    local GATE_OPEN_ATTRS = { "Open", "IsOpen", "Opened", "IsOpened", "Unlocked", "IsUnlocked", "Powered", "Active", "CanOpen" }
    local GATE_NUM_ATTRS = { "Progress", "OpenProgress", "Percent", "Percentage", "Charge" }

    local function readGateLeverStateFast(leverItem)
        local sources = { leverItem.target }
        if leverItem.source and leverItem.source ~= leverItem.target then table.insert(sources, leverItem.source) end
        for _, obj in ipairs(sources) do
            if obj and obj.Parent then
                for _, attr in ipairs(GATE_OPEN_ATTRS) do
                    if obj:GetAttribute(attr) == true then return true, nil end
                end
                for _, attr in ipairs(GATE_NUM_ATTRS) do
                    local v = obj:GetAttribute(attr)
                    if type(v) == "number" and v > 0 then
                        local maxV = obj:GetAttribute("MaxProgress") or (v <= 1 and 1 or 100)
                        local pct = math.clamp(math.floor((v / math.max(0.001, maxV)) * 100 + 0.5), 0, 100)
                        return pct >= 100, pct
                    end
                end
            end
        end
        for _, bObj in ipairs(leverItem.openBools) do
            if bObj and bObj.Parent and bObj.Value == true then return true, nil end
        end
        for _, nObj in ipairs(leverItem.numVals) do
            if nObj and nObj.Parent and nObj.Value > 0 then
                local v = nObj.Value
                local pct = (v <= 1) and math.floor(v * 100 + 0.5) or math.clamp(math.floor(v + 0.5), 0, 100)
                return pct >= 100, pct
            end
        end
        for _, pr in ipairs(leverItem.prompts) do
            if pr and pr.Parent and pr.Enabled then
                local actionLower = (pr.ActionText .. " " .. pr.ObjectText):lower()
                if actionLower:find("open", 1, true) or actionLower:find("gate", 1, true) or actionLower:find("escape", 1, true) or actionLower:find("pull", 1, true) then
                    return true, nil
                end
            end
        end
        return false, nil
    end

    local function scanWorkspaceObjectivesAsync(forceRescan)
        if isScanningWorld then
            if forceRescan then pendingRescan = true end
            return
        end
        isScanningWorld = true

        task.spawn(function()
            repeat
                pendingRescan = false
                local foundGens, foundLevers, visitedGens, visitedLeverParts, registeredLeverPositions = {}, {}, {}, {}, {}

                local function registerGateLever(leverTarget, anchorPart, stateSource)
                    if not leverTarget or not anchorPart or visitedLeverParts[leverTarget] or visitedLeverParts[anchorPart] or isInLobbyHierarchy(anchorPart) then return end
                    local pos = anchorPart.Position
                    for _, existingPos in ipairs(registeredLeverPositions) do
                        if (existingPos - pos).Magnitude < 8.0 then
                            visitedLeverParts[leverTarget] = true
                            visitedLeverParts[anchorPart] = true
                            return
                        end
                    end
                    visitedLeverParts[leverTarget] = true
                    visitedLeverParts[anchorPart] = true
                    table.insert(registeredLeverPositions, pos)
                    table.insert(foundLevers, buildGateLeverCacheItem(leverTarget, anchorPart, stateSource))
                end

                local batchCounter = 0
                for _, desc in ipairs(workspace:GetDescendants()) do
                    batchCounter += 1
                    if batchCounter >= 750 then
                        batchCounter = 0
                        task.wait()
                        if not espMasterEnabled then break end
                    end

                    if desc and desc.Parent and not isInsideAnyCharacter(desc) and not isInLobbyHierarchy(desc) then
                        if desc:IsA("Model") and not visitedGens[desc] and isGeneratorName(desc.Name) then
                            local hasGenAncestor = false
                            local p = desc.Parent
                            while p and p ~= workspace do
                                if p:IsA("Model") and isGeneratorName(p.Name) then hasGenAncestor = true; break end
                                p = p.Parent
                            end
                            if not hasGenAncestor then
                                local anchor = getModelAnchorPart(desc)
                                if anchor then
                                    visitedGens[desc] = true
                                    table.insert(foundGens, buildGeneratorCacheItem(desc, anchor))
                                end
                            end
                        end

                        if desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") then
                            local promptText = desc:IsA("ProximityPrompt") and (desc.ActionText .. " " .. desc.ObjectText .. " " .. desc.Name):lower() or desc.Name:lower()
                            local inGateCtx, gateAncestor = hasGateContextInAncestors(desc)
                            local isGatePromptText = promptText:find("gate", 1, true) or promptText:find("exit", 1, true) or promptText:find("escape", 1, true) or promptText:find("lever", 1, true)
                            if (inGateCtx or isGatePromptText) and not isGeneratorName(promptText) then
                                local leverTarget, anchorPart = resolveSingleLeverTarget(desc)
                                if leverTarget and anchorPart then registerGateLever(leverTarget, anchorPart, gateAncestor or leverTarget) end
                            end
                        end

                        if desc:IsA("BasePart") and matchesAny(desc.Name, LEVER_KEYWORDS) then
                            local inGateCtx, gateAncestor = hasGateContextInAncestors(desc)
                            if inGateCtx then
                                local leverTarget, anchorPart = resolveSingleLeverTarget(desc)
                                if leverTarget and anchorPart then registerGateLever(leverTarget, anchorPart, gateAncestor or leverTarget) end
                            end
                        end
                    end
                end

                cachedGenerators = foundGens
                cachedGateLevers = foundLevers
                hasCompletedInitialScan = true
            until not pendingRescan
            isScanningWorld = false
        end)
    end

    local function destroyEspEntry(tbl, key)
        local entry = tbl[key]
        if entry then
            if entry.Highlight and entry.Highlight.Parent then entry.Highlight:Destroy() end
            if entry.Billboard and entry.Billboard.Parent then entry.Billboard:Destroy() end
            tbl[key] = nil
        end
    end

    local function clearAllGeneratorEsp()
        for k in pairs(genEspEntries) do destroyEspEntry(genEspEntries, k) end
    end

    local function clearAllGateEsp()
        for k in pairs(gateEspEntries) do destroyEspEntry(gateEspEntries, k) end
    end

    local function clearAllEsp()
        for k in pairs(espEntries) do destroyEspEntry(espEntries, k) end
        clearAllGeneratorEsp()
        clearAllGateEsp()
        hasCompletedInitialScan = false
    end

    local function getOrCreateEspEntry(targetPlr, char, headOrRoot)
        local entry = espEntries[targetPlr] or {}
        espEntries[targetPlr] = entry
        if not entry.Highlight or not entry.Highlight.Parent or entry.Highlight.Adornee ~= char then
            if entry.Highlight then entry.Highlight:Destroy() end
            local hl = Instance.new("Highlight")
            hl.Name = "PK_BodyESP"
            hl.Adornee = char
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.FillTransparency = 0.52
            hl.OutlineTransparency = 0.0
            hl.Enabled = false
            hl.Parent = char
            entry.Highlight = hl
            entry.lastFill = nil
            entry.lastOutline = nil
        end
        if not entry.Billboard or not entry.Billboard.Parent or entry.Billboard.Adornee ~= headOrRoot then
            if entry.Billboard then entry.Billboard:Destroy() end
            local bb = Instance.new("BillboardGui")
            bb.Name = "PK_TagESP"
            bb.Adornee = headOrRoot
            bb.Size = UDim2.new(0, 150, 0, 32)
            bb.StudsOffset = Vector3.new(0, 2.6, 0)
            bb.AlwaysOnTop = true
            bb.Enabled = false
            bb.Parent = headOrRoot

            local roleLbl = Instance.new("TextLabel", bb)
            roleLbl.Size = UDim2.new(1, 0, 0, 15)
            roleLbl.BackgroundTransparency = 1
            roleLbl.Font = Enum.Font.GothamBlack
            roleLbl.TextSize = 11
            roleLbl.TextStrokeTransparency = 0.35
            roleLbl.Text = targetPlr.DisplayName

            local distLbl = Instance.new("TextLabel", bb)
            distLbl.Position = UDim2.new(0, 0, 0, 15)
            distLbl.Size = UDim2.new(1, 0, 0, 14)
            distLbl.BackgroundTransparency = 1
            distLbl.Font = Enum.Font.GothamBold
            distLbl.TextSize = 9.5
            distLbl.TextColor3 = Color3.fromRGB(235, 240, 248)
            distLbl.TextStrokeTransparency = 0.4
            distLbl.Text = "0 studs"

            entry.Billboard = bb
            entry.RoleLabel = roleLbl
            entry.DistLabel = distLbl
            entry.lastRoleText = nil
            entry.lastDistText = nil
        end
        return entry
    end

    local function getOrCreateObjEspEntry(tbl, obj, anchorPart, hlName, bbName, offsetY, defaultText, fillTrans)
        local entry = tbl[obj] or {}
        tbl[obj] = entry
        if not entry.Highlight or not entry.Highlight.Parent or entry.Highlight.Adornee ~= obj then
            if entry.Highlight then entry.Highlight:Destroy() end
            local hl = Instance.new("Highlight")
            hl.Name = hlName
            hl.Adornee = obj
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.FillTransparency = fillTrans
            hl.OutlineTransparency = 0.0
            hl.Enabled = false
            hl.Parent = obj
            entry.Highlight = hl
            entry.lastFill = nil
            entry.lastOutline = nil
        end
        if not entry.Billboard or not entry.Billboard.Parent or entry.Billboard.Adornee ~= anchorPart then
            if entry.Billboard then entry.Billboard:Destroy() end
            local bb = Instance.new("BillboardGui")
            bb.Name = bbName
            bb.Adornee = anchorPart
            bb.Size = UDim2.new(0, 150, 0, 30)
            bb.StudsOffset = Vector3.new(0, offsetY, 0)
            bb.AlwaysOnTop = true
            bb.Enabled = false
            bb.Parent = anchorPart

            local titleLbl = Instance.new("TextLabel", bb)
            titleLbl.Size = UDim2.new(1, 0, 0, 14)
            titleLbl.BackgroundTransparency = 1
            titleLbl.Font = Enum.Font.GothamBlack
            titleLbl.TextSize = 10.5
            titleLbl.TextStrokeTransparency = 0.35
            titleLbl.Text = defaultText

            local distLbl = Instance.new("TextLabel", bb)
            distLbl.Position = UDim2.new(0, 0, 0, 14)
            distLbl.Size = UDim2.new(1, 0, 0, 13)
            distLbl.BackgroundTransparency = 1
            distLbl.Font = Enum.Font.GothamBold
            distLbl.TextSize = 9
            distLbl.TextColor3 = Color3.fromRGB(235, 240, 248)
            distLbl.TextStrokeTransparency = 0.4
            distLbl.Text = "0 studs"

            entry.Billboard = bb
            entry.TitleLabel = titleLbl
            entry.DistLabel = distLbl
            entry.lastTitleText = nil
            entry.lastDistText = nil
        end
        return entry
    end

    ctx.TrackConnection(Players.PlayerRemoving:Connect(function(leavingPlr)
        destroyEspEntry(espEntries, leavingPlr)
        roleCache[leavingPlr] = nil
    end))

    local rescanDebounce = false
    ctx.TrackConnection(workspace.DescendantAdded:Connect(function(desc)
        if not espMasterEnabled or (not espGeneratorEnabled and not espGateEnabled) then return end
        if desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") or (desc:IsA("Model") and isGeneratorName(desc.Name)) then
            if not rescanDebounce then
                rescanDebounce = true
                task.delay(1.2, function()
                    rescanDebounce = false
                    if espMasterEnabled then scanWorkspaceObjectivesAsync(false) end
                end)
            end
        end
    end))

    ctx.TrackConnection(workspace.DescendantRemoving:Connect(function(desc)
        if genEspEntries[desc] then destroyEspEntry(genEspEntries, desc) end
        if gateEspEntries[desc] then destroyEspEntry(gateEspEntries, desc) end
    end))

    ctx.RegisterCleanup(function()
        vpSpeedEnabled = false
        vpInfJumpEnabled = false
        if speedLockConn then speedLockConn:Disconnect(); speedLockConn = nil end
        restoreDefaultWalkSpeed()
        vpStopFlying()
        vpDisableNoclipAndRestore()

        autoParryEnabled = false
        destroyParryRing()
        for charObj, conns in pairs(monitoredCharacters) do
            for _, c in ipairs(conns) do if c.Connected then c:Disconnect() end end
            monitoredCharacters[charObj] = nil
        end

        if killerAntiFlashEnabled then
            killerAntiFlashEnabled = false
            restoreLightingBaseline()
        end
        killerAntiSlowEnabled = false
        if activeWalkSpeedConn then activeWalkSpeedConn:Disconnect(); activeWalkSpeedConn = nil end

        espMasterEnabled = false
        clearAllEsp()
        table.clear(roleCache)
    end)

    local espAcc = 0
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        espAcc += dt
        if espAcc < 0.12 then return end
        espAcc = 0

        if not espMasterEnabled then clearAllEsp(); return end
        local originPos = resolveObserverPosition()
        if not originPos then clearAllEsp(); return end

        local usedSlots = 0
        local MAX_SLOTS = 28
        local maxDist = espDistanceLimitEnabled and espMaxDistance or math.huge

        for _, targetPlr in ipairs(Players:GetPlayers()) do
            if targetPlr ~= player then
                local char = targetPlr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local root = char and char:FindFirstChild("HumanoidRootPart")
                if not char or not hum or hum.Health <= 0 or not root then
                    destroyEspEntry(espEntries, targetPlr)
                else
                    local distance = (root.Position - originPos).Magnitude
                    local killerRole = getPlayerRoleFast(targetPlr)
                    local roleAllowed = (killerRole and espKillerEnabled) or ((not killerRole) and espPlayerEnabled)
                    if roleAllowed and distance <= maxDist and usedSlots < MAX_SLOTS then
                        local entry = getOrCreateEspEntry(targetPlr, char, char:FindFirstChild("Head") or root)
                        local fillCol = killerRole and COLOR_KILLER_FILL or COLOR_PLAYER_FILL
                        local outCol = killerRole and COLOR_KILLER_OUTLINE or COLOR_PLAYER_OUTLINE
                        if entry.lastFill ~= fillCol then entry.Highlight.FillColor = fillCol; entry.lastFill = fillCol end
                        if entry.lastOutline ~= outCol then entry.Highlight.OutlineColor = outCol; entry.lastOutline = outCol end
                        if not entry.Highlight.Enabled then entry.Highlight.Enabled = true end
                        usedSlots += 1

                        if espShowTag then
                            local newDist = string.format("%.0f studs", distance)
                            if entry.lastRoleText ~= targetPlr.DisplayName or entry.lastRoleColor ~= outCol then
                                entry.RoleLabel.TextColor3 = outCol
                                entry.RoleLabel.Text = targetPlr.DisplayName
                                entry.lastRoleText = targetPlr.DisplayName
                                entry.lastRoleColor = outCol
                            end
                            if entry.lastDistText ~= newDist then entry.DistLabel.Text = newDist; entry.lastDistText = newDist end
                            if not entry.Billboard.Enabled then entry.Billboard.Enabled = true end
                        elseif entry.Billboard.Enabled then
                            entry.Billboard.Enabled = false
                        end
                    else
                        destroyEspEntry(espEntries, targetPlr)
                    end
                end
            end
        end

        if (espGeneratorEnabled or espGateEnabled) and not hasCompletedInitialScan and not isScanningWorld then
            scanWorkspaceObjectivesAsync(false)
        end

        if not espGateEnabled then
            clearAllGateEsp()
        else
            local cands = {}
            for i = #cachedGateLevers, 1, -1 do
                local item = cachedGateLevers[i]
                if not item.target or not item.target.Parent or not item.anchor or not item.anchor.Parent then
                    if item.target then destroyEspEntry(gateEspEntries, item.target) end
                    table.remove(cachedGateLevers, i)
                else
                    local d = (item.anchor.Position - originPos).Magnitude
                    if d <= maxDist then table.insert(cands, { item = item, dist = d }) else destroyEspEntry(gateEspEntries, item.target) end
                end
            end
            if #cands > 1 then table.sort(cands, function(a, b) return a.dist < b.dist end) end
            local activeSet = {}
            for _, cand in ipairs(cands) do
                if usedSlots >= MAX_SLOTS then break end
                local item = cand.item
                activeSet[item.target] = true
                local entry = getOrCreateObjEspEntry(gateEspEntries, item.target, item.anchor, "PK_GateLeverESP", "PK_GateLeverTagESP", 2.2, "[TUAS GATE]", 0.35)
                local isOpen, openPct = readGateLeverStateFast(item)
                local fillCol = isOpen and COLOR_GATE_OPEN_FILL or COLOR_GATE_LOCKED_FILL
                local outCol = isOpen and COLOR_GATE_OPEN_OUTLINE or COLOR_GATE_LOCKED_OUTLINE
                if entry.lastFill ~= fillCol then entry.Highlight.FillColor = fillCol; entry.lastFill = fillCol end
                if entry.lastOutline ~= outCol then entry.Highlight.OutlineColor = outCol; entry.lastOutline = outCol end
                if not entry.Highlight.Enabled then entry.Highlight.Enabled = true end
                usedSlots += 1

                if espShowTag then
                    local newTitle = isOpen and "[TUAS GATE • OPEN]" or (openPct and string.format("[TUAS GATE • %d%%]", openPct) or "[TUAS GATE]")
                    local newDist = string.format("%.0f studs", cand.dist)
                    if entry.lastTitleText ~= newTitle then entry.TitleLabel.TextColor3 = outCol; entry.TitleLabel.Text = newTitle; entry.lastTitleText = newTitle end
                    if entry.lastDistText ~= newDist then entry.DistLabel.Text = newDist; entry.lastDistText = newDist end
                    if not entry.Billboard.Enabled then entry.Billboard.Enabled = true end
                elseif entry.Billboard.Enabled then
                    entry.Billboard.Enabled = false
                end
            end
            for k in pairs(gateEspEntries) do if not activeSet[k] then destroyEspEntry(gateEspEntries, k) end end
        end

        if not espGeneratorEnabled then
            clearAllGeneratorEsp()
        else
            local cands = {}
            for i = #cachedGenerators, 1, -1 do
                local item = cachedGenerators[i]
                if not item.obj or not item.obj.Parent or not item.anchor or not item.anchor.Parent then
                    if item.obj then destroyEspEntry(genEspEntries, item.obj) end
                    table.remove(cachedGenerators, i)
                else
                    local d = (item.anchor.Position - originPos).Magnitude
                    if d <= maxDist then table.insert(cands, { item = item, dist = d }) else destroyEspEntry(genEspEntries, item.obj) end
                end
            end
            if #cands > 1 then table.sort(cands, function(a, b) return a.dist < b.dist end) end
            local activeSet = {}
            for _, cand in ipairs(cands) do
                if usedSlots >= MAX_SLOTS then break end
                local item = cand.item
                activeSet[item.obj] = true
                local entry = getOrCreateObjEspEntry(genEspEntries, item.obj, item.anchor, "PK_GenESP", "PK_GenTagESP", 3.0, "[GENERATOR]", 0.48)
                local isDone, pct = readGeneratorStateFast(item)
                local fillCol = isDone and COLOR_GEN_DONE_FILL or COLOR_GEN_WORK_FILL
                local outCol = isDone and COLOR_GEN_DONE_OUTLINE or COLOR_GEN_WORK_OUTLINE
                if entry.lastFill ~= fillCol then entry.Highlight.FillColor = fillCol; entry.lastFill = fillCol end
                if entry.lastOutline ~= outCol then entry.Highlight.OutlineColor = outCol; entry.lastOutline = outCol end
                if not entry.Highlight.Enabled then entry.Highlight.Enabled = true end
                usedSlots += 1

                if espShowTag then
                    local newTitle = isDone and "[GENERATOR • 100% DONE]" or (pct and string.format("[GENERATOR • %d%%]", pct) or "[GENERATOR]")
                    local newDist = string.format("%.0f studs", cand.dist)
                    if entry.lastTitleText ~= newTitle then entry.TitleLabel.TextColor3 = outCol; entry.TitleLabel.Text = newTitle; entry.lastTitleText = newTitle end
                    if entry.lastDistText ~= newDist then entry.DistLabel.Text = newDist; entry.lastDistText = newDist end
                    if not entry.Billboard.Enabled then entry.Billboard.Enabled = true end
                elseif entry.Billboard.Enabled then
                    entry.Billboard.Enabled = false
                end
            end
            for k in pairs(genEspEntries) do if not activeSet[k] then destroyEspEntry(genEspEntries, k) end end
        end
    end))

    local espPage = ctx.CreateTab("ESP", "◈", 2)
    ctx.AddSectionHeader(espPage, "ESP • In-Game & Spectate")
    ctx.AddToggle(espPage, "Aktifkan ESP", "Zero-stutter ESP • Aktif di game & spectate", false, function(s)
        espMasterEnabled = s
        if s then scanWorkspaceObjectivesAsync(true) else clearAllEsp() end
    end)
    ctx.AddToggle(espPage, "ESP Killer (Merah)", "Sorot tubuh & nama Killer berwarna merah", true, function(s) espKillerEnabled = s end)
    ctx.AddToggle(espPage, "ESP Player (Biru)", "Sorot tubuh & nama Player berwarna biru", true, function(s) espPlayerEnabled = s end)
    ctx.AddToggle(espPage, "ESP Generator (Kuning → Hijau)", "Kuning saat diperbaiki • Hijau saat 100% selesai", true, function(s)
        espGeneratorEnabled = s
        if s and espMasterEnabled and not hasCompletedInitialScan then scanWorkspaceObjectivesAsync(false)
        elseif not s then clearAllGeneratorEsp() end
    end)
    ctx.AddToggle(espPage, "ESP Tuas Gate (Ungu/Hijau)", "Hanya sorot tuas pembuka gate (tanpa gerbang/lobby)", true, function(s)
        espGateEnabled = s
        if s and espMasterEnabled and not hasCompletedInitialScan then scanWorkspaceObjectivesAsync(false)
        elseif not s then clearAllGateEsp() end
    end)
    ctx.AddToggle(espPage, "Label Nama & Jarak", "Tampilkan nama pemain & jarak objek", true, function(s) espShowTag = s end)

    ctx.AddSectionHeader(espPage, "Pengaturan Jarak & Diagnostik")
    ctx.AddToggle(espPage, "Batasi Jarak ESP", "ON: Ikuti slider jarak • OFF: Deteksi seluruh map", true, function(s) espDistanceLimitEnabled = s end)
    ctx.AddSlider(espPage, "Batas Jarak ESP", 50, 2500, 1000, "STUDS", function(v) espMaxDistance = v end)

    local _, diagSub = ctx.AddActionButton(espPage, "Scan Ulang & Cek Status", "Refresh objek map & cetak ke Console (F9)", "INSPECT", ctx.Theme.AccentDark, function()
        table.clear(roleCache)
        scanWorkspaceObjectivesAsync(true)
        local _, isSpectating = resolveObserverPosition()
        local summary = { isSpectating and "Spectate/Lobby" or "InGame" }
        for _, plr in ipairs(Players:GetPlayers()) do
            local isK = getPlayerRoleFast(plr)
            table.insert(summary, string.format("%s:%s", plr.Name, isK and "K" or "P"))
        end
        table.insert(summary, string.format("Gen:%d Tuas:%d", #cachedGenerators, #cachedGateLevers))
        if diagSub then diagSub.Text = table.concat(summary, " • ") end
    end)
end
