--[[
    ==========================================================
    PAPMA KEUH v5.5 — TOPOLOGY SKILLCHECK LOCK & ZERO-DELAY PARRY
    Created & Owned by : Collaps
    ==========================================================
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VirtualInputManager = nil
pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ==========================================================
-- PEMBERSIHAN TOTAL SISA ESP & VISUAL RING LAMA DI WORKSPACE
-- ==========================================================
local LEGACY_OBJECT_NAMES = {
    PK_BodyESP = true,
    PK_TagESP = true,
    PK_GenESP = true,
    PK_GenTagESP = true,
    PK_GateESP = true,
    PK_GateTagESP = true,
    PK_GateLeverESP = true,
    PK_GateLeverTagESP = true,
    PK_ParryRadiusRing = true,
}

for _, inst in ipairs(workspace:GetDescendants()) do
    if LEGACY_OBJECT_NAMES[inst.Name] then
        pcall(function() inst:Destroy() end)
    end
end

-- ==========================================================
-- PROTEKSI ANTI-GUI WIPE (GETHUI -> COREGUI -> PLAYERGUI)
-- ==========================================================
local function resolveSafeGuiParent()
    local okHui, hui = pcall(function()
        if type(gethui) == "function" then
            return gethui()
        end
        return nil
    end)
    if okHui and typeof(hui) == "Instance" then
        return hui
    end

    local okCore, coreGui = pcall(function()
        return game:GetService("CoreGui")
    end)
    if okCore and typeof(coreGui) == "Instance" then
        local testProbe = Instance.new("Folder")
        local canParent = pcall(function()
            testProbe.Parent = coreGui
        end)
        pcall(function() testProbe:Destroy() end)
        if canParent then
            return coreGui
        end
    end

    return playerGui
end

local function protectAndMountGui(guiInstance)
    pcall(function()
        if type(syn) == "table" and type(syn.protect_gui) == "function" then
            syn.protect_gui(guiInstance)
        elseif type(protectgui) == "function" then
            protectgui(guiInstance)
        end
    end)

    local safeParent = resolveSafeGuiParent()
    local existing = safeParent:FindFirstChild(guiInstance.Name)
    if existing and existing ~= guiInstance then
        pcall(function() existing:Destroy() end)
    end
    if playerGui ~= safeParent then
        local pgOld = playerGui:FindFirstChild(guiInstance.Name)
        if pgOld and pgOld ~= guiInstance then
            pcall(function() pgOld:Destroy() end)
        end
    end

    guiInstance.Parent = safeParent
    return safeParent
end

-- ==========================================================
-- KONFIGURASI KEAMANAN (PASSWORD: COLLAPS2026)
-- ==========================================================
local KEY_BYTES = {105, 101, 102, 102, 107, 122, 121, 24, 26, 24, 28}
local KEY_MASK = 42
local MAX_ATTEMPTS = 5

local function getValidPassword()
    local chars = table.create(#KEY_BYTES)
    for i, b in ipairs(KEY_BYTES) do
        chars[i] = string.char(bit32.bxor(b, KEY_MASK))
    end
    return table.concat(chars)
end

-- ==========================================================
-- DATABASE PROFIL GAME TERDAFTAR
-- ==========================================================
local GAME_PROFILES = {
    -- 1. PROFIL: CRIMINAL SIMULATOR
    {
        Name = "Criminal Simulator",
        PlaceIds = { 83048653078891 },
        GameId = 10769851460,
        IncludeBasic = false,
        BuildCustomFeatures = function(ctx)
            local csSpeedEnabled = false
            local csTargetSpeed = 25
            local csAntiSpike = true

            local csFlyEnabled = false
            local csFlySpeed = 24
            local csFlyToggleObj = nil
            local csFlyConn = nil
            local csFlyAttachment = nil
            local csLinearVel = nil
            local csAlignOri = nil

            local csNoclipEnabled = false
            local csSmartWallBypass = true
            local csNoclipConn = nil
            local csOriginalCharCollide = {}
            local csModifiedWorldParts = {}
            local csLastBypassTick = 0

            local csInfJump = false
            local csSelectedTarget = nil
            local csTpToken = 0

            local csRayParams = RaycastParams.new()
            csRayParams.FilterType = Enum.RaycastFilterType.Exclude

            local function csRestoreWorldParts()
                for part, wasCollidable in pairs(csModifiedWorldParts) do
                    if part and part.Parent and part:IsA("BasePart") then
                        part.CanCollide = wasCollidable
                    end
                end
                table.clear(csModifiedWorldParts)
            end

            local function csCleanupFlyInstances()
                if csLinearVel then csLinearVel:Destroy(); csLinearVel = nil end
                if csAlignOri then csAlignOri:Destroy(); csAlignOri = nil end
                if csFlyAttachment then csFlyAttachment:Destroy(); csFlyAttachment = nil end
            end

            local function csStopFlying()
                local wasFlying = csFlyEnabled
                csFlyEnabled = false

                if csFlyConn then
                    csFlyConn:Disconnect()
                    csFlyConn = nil
                end

                csCleanupFlyInstances()

                local char = player.Character
                if char then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    local root = char:FindFirstChild("HumanoidRootPart")

                    if hum then
                        hum.AutoRotate = true
                        hum.PlatformStand = false
                    end

                    if wasFlying and root and root.Parent then
                        root.AssemblyLinearVelocity = Vector3.zero
                        root.AssemblyAngularVelocity = Vector3.zero

                        if hum and hum.Health > 0 then
                            local standOffset = hum.HipHeight + (root.Size.Y * 0.5)
                            csRayParams.FilterDescendantsInstances = { char }
                            local floorRay = workspace:Raycast(
                                root.Position + Vector3.new(0, 1, 0),
                                Vector3.new(0, -(standOffset + 2.5), 0),
                                csRayParams
                            )

                            if floorRay then
                                local cleanY = floorRay.Position.Y + standOffset + 0.05
                                if root.Position.Y < cleanY then
                                    local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
                                    local lookDir = (flatLook.Magnitude > 0.001) and flatLook.Unit or Vector3.new(0, 0, -1)
                                    local pos = Vector3.new(root.Position.X, cleanY, root.Position.Z)
                                    root.CFrame = CFrame.lookAt(pos, pos + lookDir)
                                end
                                hum:ChangeState(Enum.HumanoidStateType.Running)
                            else
                                hum:ChangeState(Enum.HumanoidStateType.Freefall)
                            end
                        end
                    end
                end
            end

            local function csStartFlying()
                csStopFlying()
                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if not root or not hum or hum.Health <= 0 then return end

                csFlyEnabled = true
                hum.AutoRotate = false
                hum.PlatformStand = false

                local att = Instance.new("Attachment")
                att.Name = "PK_CS_FlyAtt"
                att.Parent = root
                csFlyAttachment = att

                local lv = Instance.new("LinearVelocity")
                lv.Name = "PK_CS_LinearVel"
                lv.Attachment0 = att
                lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
                lv.RelativeTo = Enum.ActuatorRelativeTo.World
                lv.MaxForce = math.huge
                lv.VectorVelocity = Vector3.zero
                lv.Parent = root
                csLinearVel = lv

                local ao = Instance.new("AlignOrientation")
                ao.Name = "PK_CS_AlignOri"
                ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
                ao.Attachment0 = att
                ao.RigidityEnabled = true
                ao.CFrame = root.CFrame
                ao.Parent = root
                csAlignOri = ao

                csFlyConn = RunService.RenderStepped:Connect(function()
                    if not csFlyEnabled or not root or not root.Parent or not hum or hum.Health <= 0 then
                        csStopFlying()
                        if csFlyToggleObj then csFlyToggleObj.Set(false, true) end
                        return
                    end

                    local cam = workspace.CurrentCamera
                    if not cam then return end

                    local moveDir = Vector3.zero
                    if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += cam.CFrame.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= cam.CFrame.LookVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= cam.CFrame.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += cam.CFrame.RightVector end
                    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
                    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                        moveDir -= Vector3.new(0, 1, 0)
                    end

                    local safeFlySpd = csAntiSpike and math.min(csFlySpeed, 26.5) or csFlySpeed
                    if csLinearVel then
                        if moveDir.Magnitude > 0 then
                            csLinearVel.VectorVelocity = moveDir.Unit * safeFlySpd
                        else
                            csLinearVel.VectorVelocity = Vector3.new(0, -0.05, 0)
                        end
                    end

                    local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                    if flatLook.Magnitude > 0.001 and csAlignOri then
                        csAlignOri.CFrame = CFrame.lookAt(Vector3.zero, flatLook.Unit)
                    end
                end)
            end

            local function csToggleFly()
                if csFlyEnabled then
                    csStopFlying()
                    if csFlyToggleObj then csFlyToggleObj.Set(false, true) end
                else
                    csStartFlying()
                    if csFlyToggleObj then csFlyToggleObj.Set(csFlyEnabled, true) end
                end
            end

            local function trySmartLineOfSightSlip(char, root, moveUnitDir)
                csRayParams.FilterDescendantsInstances = { char }
                local origin = root.Position

                local frontHit = workspace:Raycast(origin, moveUnitDir * 3.2, csRayParams)
                if not frontHit or not frontHit.Instance then return false end
                if frontHit.Normal.Y > 0.75 then return false end

                local rightVec = Vector3.new(-moveUnitDir.Z, 0, moveUnitDir.X)
                for _, sideSign in ipairs({ 1, -1 }) do
                    for dist = 3, 9, 2 do
                        local sidePoint = origin + (rightVec * (dist * sideSign))
                        local sideCheck = workspace:Raycast(origin, sidePoint - origin, csRayParams)
                        if not sideCheck then
                            local forwardPoint = sidePoint + (moveUnitDir * 5.5)
                            local fwdCheck = workspace:Raycast(sidePoint, forwardPoint - sidePoint, csRayParams)
                            local floorCheck = workspace:Raycast(forwardPoint + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), csRayParams)
                            if not fwdCheck and floorCheck then
                                root.AssemblyLinearVelocity = Vector3.zero
                                root.CFrame = CFrame.lookAt(forwardPoint, forwardPoint + moveUnitDir)
                                return true
                            end
                        end
                    end
                end

                for height = 5, 14, 3 do
                    local topPoint = origin + Vector3.new(0, height, 0)
                    local upCheck = workspace:Raycast(origin, Vector3.new(0, height, 0), csRayParams)
                    if not upCheck then
                        local overPoint = topPoint + (moveUnitDir * 5.0)
                        local overCheck = workspace:Raycast(topPoint, overPoint - topPoint, csRayParams)
                        local dropFloor = workspace:Raycast(overPoint, Vector3.new(0, -(height + 5), 0), csRayParams)
                        if not overCheck and dropFloor then
                            local landPos = Vector3.new(overPoint.X, dropFloor.Position.Y + 3.2, overPoint.Z)
                            root.AssemblyLinearVelocity = Vector3.zero
                            root.CFrame = CFrame.lookAt(landPos, landPos + moveUnitDir)
                            return true
                        end
                    end
                end

                return false
            end

            local function csDisableNoclip()
                csNoclipEnabled = false
                if csNoclipConn then
                    csNoclipConn:Disconnect()
                    csNoclipConn = nil
                end
                for part, wasCollidable in pairs(csOriginalCharCollide) do
                    if part and part.Parent and part:IsA("BasePart") then
                        part.CanCollide = wasCollidable
                    end
                end
                table.clear(csOriginalCharCollide)
                csRestoreWorldParts()
                if player.Character then
                    local root = player.Character:FindFirstChild("HumanoidRootPart")
                    if root then root.CanCollide = true end
                end
            end

            local function csEnableNoclip()
                csDisableNoclip()
                csNoclipEnabled = true

                csNoclipConn = RunService.Stepped:Connect(function()
                    if not csNoclipEnabled then return end
                    local char = player.Character
                    if not char then return end

                    for _, part in ipairs(char:GetDescendants()) do
                        if part:IsA("BasePart") and part.CanCollide then
                            csOriginalCharCollide[part] = true
                            part.CanCollide = false
                        end
                    end

                    local root = char:FindFirstChild("HumanoidRootPart")
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if not root or not hum or hum.Health <= 0 then return end

                    local floorY = root.Position.Y - (hum.HipHeight + (root.Size.Y * 0.5)) + 0.35
                    local scanCenter = root.Position + (root.CFrame.LookVector * 2.2)
                    local nearbyParts = workspace:GetPartBoundsInBox(CFrame.new(scanCenter), Vector3.new(5.5, 5.5, 5.5))

                    for part, wasCol in pairs(csModifiedWorldParts) do
                        if not part or not part.Parent or (part.Position - root.Position).Magnitude > 14 then
                            if part and part.Parent then
                                part.CanCollide = wasCol
                            end
                            csModifiedWorldParts[part] = nil
                        end
                    end

                    for _, part in ipairs(nearbyParts) do
                        if part:IsA("BasePart") and not part:IsDescendantOf(char) then
                            local partTopY = part.Position.Y + (part.Size.Y * 0.5)
                            if partTopY > floorY and part.CanCollide then
                                csModifiedWorldParts[part] = true
                                part.CanCollide = false
                            end
                        end
                    end

                    if csSmartWallBypass and hum.MoveDirection.Magnitude > 0.15 and (tick() - csLastBypassTick >= 0.35) then
                        local flatDir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
                        if flatDir.Magnitude > 0.01 then
                            if trySmartLineOfSightSlip(char, root, flatDir.Unit) then
                                csLastBypassTick = tick()
                            end
                        end
                    end
                end)
            end

            ctx.SetCustomFlyToggle(csToggleFly)
            ctx.RegisterCleanup(function()
                csSpeedEnabled = false
                csInfJump = false
                csStopFlying()
                csDisableNoclip()
            end)

            ctx.TrackConnection(player.CharacterAdded:Connect(function()
                csStopFlying()
                if csFlyToggleObj then csFlyToggleObj.Set(false, true) end
            end))

            ctx.TrackConnection(RunService.Heartbeat:Connect(function()
                local char = player.Character
                if not char then return end
                local hum = char:FindFirstChildOfClass("Humanoid")
                local root = char:FindFirstChild("HumanoidRootPart")
                if not hum or not root or hum.Health <= 0 then return end

                if csFlyEnabled or hum.SeatPart ~= nil then return end

                local moveDir = hum.MoveDirection
                if moveDir.Magnitude <= 0.01 then return end

                local state = hum:GetState()
                if state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Swimming then
                    return
                end

                local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
                if flatMove.Magnitude <= 0.001 then return end
                local unitDir = flatMove.Unit
                local curVel = root.AssemblyLinearVelocity

                if csNoclipEnabled then
                    root.AssemblyLinearVelocity = Vector3.new(unitDir.X * 18, curVel.Y, unitDir.Z * 18)
                    return
                end

                if not csSpeedEnabled then return end

                if hum.WalkSpeed > 22 then
                    hum.WalkSpeed = 16
                end

                local safeSpeed = csAntiSpike and math.min(csTargetSpeed, 26.5) or csTargetSpeed
                root.AssemblyLinearVelocity = Vector3.new(
                    unitDir.X * safeSpeed,
                    curVel.Y,
                    unitDir.Z * safeSpeed
                )
            end))

            ctx.AddSectionHeader(ctx.PlayerPage, "Anti-Rollback Speed • Criminal Sim")

            ctx.AddToggle(ctx.PlayerPage, "Anti-Spike Limiter (≤26.5)", "Jaga kecepatan rata-rata agar tidak ditarik server", true, function(state)
                csAntiSpike = state
            end)

            ctx.AddToggle(ctx.PlayerPage, "Stealth Speed", "Lari stabil tanpa spike kecepatan", false, function(state)
                csSpeedEnabled = state
            end)

            ctx.AddSlider(ctx.PlayerPage, "Kecepatan Lari (Optimal 25)", 16, 45, 25, "WS", function(val)
                csTargetSpeed = val
            end)

            ctx.AddSectionHeader(ctx.PlayerPage, "Physics Stealth Fly")

            csFlyToggleObj = ctx.AddToggle(ctx.PlayerPage, "Stealth Fly [F]", "Terbang fisika stabil • WASD/Space/Ctrl", false, function(state)
                if state then
                    csStartFlying()
                    if not csFlyEnabled and csFlyToggleObj then
                        csFlyToggleObj.Set(false, true)
                    end
                else
                    csStopFlying()
                end
            end)

            ctx.AddSlider(ctx.PlayerPage, "Kecepatan Terbang (Optimal 24)", 16, 45, 24, "SPD", function(val)
                csFlySpeed = val
            end)

            ctx.AddSectionHeader(ctx.PlayerPage, "Advanced Noclip & Wall Bypass")

            ctx.AddToggle(ctx.PlayerPage, "Noclip + Door Stripper", "Matikan collision tubuh & pintu/halangan sekitar", false, function(state)
                if state then
                    csEnableNoclip()
                else
                    csDisableNoclip()
                end
            end)

            ctx.AddToggle(ctx.PlayerPage, "Smart Line-of-Sight Slip", "Lewati dinding via celah samping/atas anti-raycast", true, function(state)
                csSmartWallBypass = state
            end)

            ctx.AddToggle(ctx.PlayerPage, "Infinite Jump", "Lompat tanpa batas di udara", false, function(state)
                csInfJump = state
            end)

            ctx.TrackConnection(UserInputService.JumpRequest:Connect(function()
                if csInfJump and player.Character then
                    local hum = player.Character:FindFirstChildOfClass("Humanoid")
                    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
                end
            end))

            ctx.AddSectionHeader(ctx.PlayerPage, "Teleportasi Pemain")

            local tpCard = Instance.new("Frame", ctx.PlayerPage)
            tpCard.Size = UDim2.new(1, 0, 0, 38)
            tpCard.BackgroundColor3 = ctx.Theme.BgCard
            tpCard.BorderSizePixel = 0
            Instance.new("UICorner", tpCard).CornerRadius = UDim.new(0, 7)
            local tpStroke = Instance.new("UIStroke", tpCard)
            tpStroke.Color = ctx.Theme.Border
            tpStroke.Thickness = 0.8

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

            local selectBtn = Instance.new("TextButton", tpCard)
            selectBtn.Position = UDim2.new(1, -128, 0.5, -10.5)
            selectBtn.Size = UDim2.new(0, 62, 0, 21)
            selectBtn.BackgroundColor3 = ctx.Theme.BgInput
            selectBtn.Text = "PILIH ▾"
            selectBtn.TextColor3 = ctx.Theme.TextPrimary
            selectBtn.Font = Enum.Font.GothamBold
            selectBtn.TextSize = 9
            Instance.new("UICorner", selectBtn).CornerRadius = UDim.new(0, 5)

            local execBtn = Instance.new("TextButton", tpCard)
            execBtn.Position = UDim2.new(1, -60, 0.5, -10.5)
            execBtn.Size = UDim2.new(0, 50, 0, 21)
            execBtn.BackgroundColor3 = ctx.Theme.Accent
            execBtn.Text = "TP"
            execBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
            execBtn.Font = Enum.Font.GothamBlack
            execBtn.TextSize = 9.5
            Instance.new("UICorner", execBtn).CornerRadius = UDim.new(0, 5)

            local dropFrame = Instance.new("Frame", ctx.PlayerPage)
            dropFrame.Size = UDim2.new(1, 0, 0, 118)
            dropFrame.BackgroundColor3 = ctx.Theme.BgCard
            dropFrame.BorderSizePixel = 0
            dropFrame.Visible = false
            Instance.new("UICorner", dropFrame).CornerRadius = UDim.new(0, 7)
            local dropStroke = Instance.new("UIStroke", dropFrame)
            dropStroke.Color = ctx.Theme.AccentDark
            dropStroke.Thickness = 0.8

            local searchBox = Instance.new("TextBox", dropFrame)
            searchBox.Position = UDim2.new(0, 8, 0, 7)
            searchBox.Size = UDim2.new(1, -16, 0, 22)
            searchBox.BackgroundColor3 = ctx.Theme.BgInput
            searchBox.PlaceholderText = "Cari nama / @username..."
            searchBox.Text = ""
            searchBox.TextColor3 = ctx.Theme.TextPrimary
            searchBox.Font = Enum.Font.Gotham
            searchBox.TextSize = 9.5
            searchBox.ClearTextOnFocus = false
            Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 5)

            local scroll = Instance.new("ScrollingFrame", dropFrame)
            scroll.Position = UDim2.new(0, 8, 0, 34)
            scroll.Size = UDim2.new(1, -16, 1, -41)
            scroll.BackgroundTransparency = 1
            scroll.BorderSizePixel = 0
            scroll.ScrollBarThickness = 2
            scroll.ScrollBarImageColor3 = ctx.Theme.Accent
            scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
            scroll.CanvasSize = UDim2.new(0, 0, 0, 0)

            local listLayout = Instance.new("UIListLayout", scroll)
            listLayout.Padding = UDim.new(0, 3)

            local function getTargetText()
                if csSelectedTarget and csSelectedTarget.Parent == Players then
                    return string.format("Target: %s (@%s)", csSelectedTarget.DisplayName, csSelectedTarget.Name)
                end
                return "Target: Belum dipilih"
            end

            local function setTpStatus(msg, col)
                csTpToken += 1
                local tok = csTpToken
                tpSub.TextColor3 = col
                tpSub.Text = msg
                task.delay(1.8, function()
                    if csTpToken == tok and tpSub and tpSub.Parent then
                        tpSub.TextColor3 = ctx.Theme.TextMuted
                        tpSub.Text = getTargetText()
                    end
                end)
            end

            local function refreshList()
                for _, ch in ipairs(scroll:GetChildren()) do
                    if ch:IsA("TextButton") or ch:IsA("TextLabel") then ch:Destroy() end
                end
                local q = searchBox.Text:match("^%s*(.-)%s*$"):lower()
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= player then
                        if q == "" or plr.DisplayName:lower():find(q, 1, true) or plr.Name:lower():find(q, 1, true) then
                            local btn = Instance.new("TextButton", scroll)
                            btn.Size = UDim2.new(1, -4, 0, 22)
                            btn.BackgroundColor3 = (csSelectedTarget == plr) and ctx.Theme.AccentDark or ctx.Theme.BgInput
                            btn.Text = string.format("  %s (@%s)", plr.DisplayName, plr.Name)
                            btn.TextColor3 = ctx.Theme.TextPrimary
                            btn.TextXAlignment = Enum.TextXAlignment.Left
                            btn.Font = Enum.Font.GothamMedium
                            btn.TextSize = 9.2
                            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
                            btn.MouseButton1Click:Connect(function()
                                csSelectedTarget = plr
                                tpSub.TextColor3 = ctx.Theme.TextMuted
                                tpSub.Text = getTargetText()
                                dropFrame.Visible = false
                                selectBtn.Text = "PILIH ▾"
                            end)
                        end
                    end
                end
            end

            selectBtn.MouseButton1Click:Connect(function()
                dropFrame.Visible = not dropFrame.Visible
                selectBtn.Text = dropFrame.Visible and "TUTUP ▴" or "PILIH ▾"
                if dropFrame.Visible then refreshList() end
            end)

            searchBox:GetPropertyChangedSignal("Text"):Connect(function()
                if dropFrame.Visible then refreshList() end
            end)

            execBtn.MouseButton1Click:Connect(function()
                if not csSelectedTarget or csSelectedTarget.Parent ~= Players then
                    dropFrame.Visible = true
                    selectBtn.Text = "TUTUP ▴"
                    refreshList()
                    setTpStatus("Pilih pemain dulu!", ctx.Theme.Accent)
                    return
                end
                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                local tRoot = csSelectedTarget.Character and csSelectedTarget.Character:FindFirstChild("HumanoidRootPart")
                if not root or not hum or not tRoot then
                    setTpStatus("Target tidak tersedia!", ctx.Theme.Danger)
                    return
                end
                if hum.Sit then hum.Sit = false end
                local dest = tRoot.CFrame * CFrame.new(0, 1.5, 3)
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = dest
                setTpStatus("Berhasil TP ke @" .. csSelectedTarget.Name, ctx.Theme.Success)
            end)

            ctx.AddActionButton(ctx.PlayerPage, "Reset Karakter", "Respawn instan jika tersangkut", "RESPAWN", ctx.Theme.Danger, function()
                csStopFlying()
                if csFlyToggleObj then csFlyToggleObj.Set(false, true) end
                local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.Health = 0 end
            end)
        end,
    },

    -- 2. PROFIL: VIOLENCE PROJECT (v5.5 TOPOLOGY SKILLCHECK & ZERO-DELAY PARRY)
    {
        Name = "Violence Project",
        PlaceIds = { 93978595733734 },
        GameId = 6739698191,
        IncludeBasic = true,
        BuildCustomFeatures = function(ctx)
            -- ======================================================
            -- UTILITAS INPUT UNIVERSAL (VIM + KEYPRESS + CLICK)
            -- ======================================================
            local function sendUniversalKey(keyCode, winVk)
                if VirtualInputManager then
                    pcall(function()
                        VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
                    end)
                    task.delay(0.035, function()
                        pcall(function()
                            VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
                        end)
                    end)
                end
                if winVk then
                    pcall(function()
                        if keypress then
                            keypress(winVk)
                            task.delay(0.035, function()
                                if keyrelease then keyrelease(winVk) end
                            end)
                        end
                    end)
                end
            end

            local function sendUniversalClick()
                if VirtualInputManager then
                    pcall(function()
                        local cam = workspace.CurrentCamera
                        local cx = cam and (cam.ViewportSize.X * 0.5) or 500
                        local cy = cam and (cam.ViewportSize.Y * 0.5) or 300
                        VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                        task.delay(0.035, function()
                            pcall(function()
                                VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
                            end)
                        end)
                    end)
                end
                pcall(function()
                    if mouse1press then
                        mouse1press()
                        task.delay(0.035, function()
                            if mouse1release then mouse1release() end
                        end)
                    elseif mouse1click then
                        mouse1click()
                    end
                end)
            end

            -- ======================================================
            -- BAGIAN A: GENERATOR AUTO-PERFECT (DUAL-MODE TOPOLOGY LOCK)
            -- ======================================================
            local autoPerfectGenEnabled = false
            local skillCheckStatusLbl = nil
            local lastSkillCheckFire = 0

            local elementHistory = {}
            local lockedSession = nil

            local function normalizeAngle360(deg)
                local a = deg % 360
                if a < 0 then a += 360 end
                return a
            end

            local function signedAngleDelta(targetDeg, currentDeg)
                local diff = (targetDeg - currentDeg) % 360
                if diff > 180 then diff -= 360 end
                return diff
            end

            local function isGuiChainVisible(guiObj)
                local cur = guiObj
                while cur and cur ~= playerGui do
                    if cur:IsA("ScreenGui") and not cur.Enabled then
                        return false
                    elseif cur:IsA("GuiObject") and not cur.Visible then
                        return false
                    end
                    cur = cur.Parent
                end
                return true
            end

            -- Area tengah layar tempat Skill Check muncul (menghindari HUD pojok)
            local function isInCenterZone(guiObj)
                local cam = workspace.CurrentCamera
                if not cam then return false end
                local vp = cam.ViewportSize
                if vp.X <= 0 or vp.Y <= 0 then return false end
                local center = guiObj.AbsolutePosition + (guiObj.AbsoluteSize * 0.5)
                local nx = center.X / vp.X
                local ny = center.Y / vp.Y
                return nx >= 0.28 and nx <= 0.72 and ny >= 0.20 and ny <= 0.78
            end

            -- Baca sudut murni dari properti Rotation atau UIGradient.Rotation
            local function readRotationProp(guiObj)
                if math.abs(guiObj.Rotation % 360) > 0.05 then
                    return normalizeAngle360(guiObj.Rotation), true
                end
                local grad = guiObj:FindFirstChildOfClass("UIGradient")
                if grad and math.abs(grad.Rotation % 360) > 0.05 then
                    return normalizeAngle360(grad.Rotation), true
                end
                return normalizeAngle360(guiObj.Rotation), false
            end

            local function isWhiteBrightColor(c)
                return c.R >= 0.78 and c.G >= 0.78 and c.B >= 0.78
            end

            -- Cari kontainer lingkaran induk (berukuran persegi 95..420 px)
            local function resolveRingContainer(needleObj, rootGui)
                local cur = needleObj.Parent
                local bestBox = nil
                while cur and cur ~= rootGui and cur ~= playerGui do
                    if cur:IsA("GuiObject") then
                        local sz = cur.AbsoluteSize
                        if sz.X >= 95 and sz.X <= 430 and sz.Y >= 95 and sz.Y <= 430 and math.abs(sz.X - sz.Y) <= 55 then
                            bestBox = cur
                            break
                        end
                    end
                    cur = cur.Parent
                end
                return bestBox or needleObj.Parent
            end

            -- Cari zona putih di dalam kontainer Skill Check yang sudah terkunci
            local function findWhiteTargetInContainer(container, pivotCenter, needleObj)
                if not container or not container:IsA("GuiObject") then return nil end
                local contSize = container.AbsoluteSize
                local contArea = math.max(1, contSize.X * contSize.Y)

                local bestTarget = nil
                local bestScore = 0

                for _, item in ipairs(container:GetDescendants()) do
                    if item:IsA("GuiObject") and item ~= needleObj and item ~= container and item.Visible then
                        if not item:IsA("TextLabel") and not item:IsA("TextBox") and not needleObj:IsAncestorOf(item) and not item:IsAncestorOf(needleObj) then
                            local iLower = item.Name:lower()
                            if not iLower:find("key", 1, true)
                                and not iLower:find("prompt", 1, true)
                                and not iLower:find("bg", 1, true)
                                and not iLower:find("back", 1, true)
                                and not iLower:find("shadow", 1, true) then

                                local sz = item.AbsoluteSize
                                local itemArea = sz.X * sz.Y
                                local iCenter = item.AbsolutePosition + (sz * 0.5)
                                local distFromCenter = (iCenter - pivotCenter).Magnitude
                                local _, hasRot = readRotationProp(item)

                                -- Abaikan lingkaran latar penuh yang menutupi seluruh kontainer tanpa rotasi
                                local isFullBgCircle = (itemArea >= contArea * 0.70) and (distFromCenter < 8) and (not hasRot)

                                if not isFullBgCircle and distFromCenter <= 230 then
                                    local isWhiteImg = item:IsA("ImageLabel") and item.ImageTransparency < 0.65 and isWhiteBrightColor(item.ImageColor3)
                                    local isWhiteBg = item.BackgroundTransparency < 0.65 and isWhiteBrightColor(item.BackgroundColor3)

                                    local isPerfectName = iLower:find("perfect", 1, true)
                                        or iLower:find("great", 1, true)
                                        or iLower:find("white", 1, true)
                                        or iLower:find("crit", 1, true)
                                        or iLower:find("bonus", 1, true)
                                        or iLower:find("success", 1, true)

                                    local isZoneName = iLower:find("zone", 1, true)
                                        or iLower:find("target", 1, true)
                                        or iLower:find("area", 1, true)
                                        or iLower:find("slice", 1, true)
                                        or iLower:find("arc", 1, true)
                                        or iLower:find("good", 1, true)
                                        or iLower:find("hit", 1, true)

                                    if isPerfectName or isZoneName or isWhiteImg or isWhiteBg then
                                        local score = 0
                                        if isPerfectName then score += 55 end
                                        if isZoneName then score += 35 end
                                        if isWhiteImg or isWhiteBg then score += 40 end
                                        if hasRot then score += 20 end

                                        if score > bestScore then
                                            bestScore = score
                                            bestTarget = item
                                        end
                                    end
                                end
                            end
                        end
                    end
                end

                return bestTarget
            end

            -- Baca sudut saat ini dari jarum (mendukung Mode ROTATION maupun Mode ORBIT)
            local function readNeedleAngleDeg(session)
                if session.mode == "ROTATION" then
                    return readRotationProp(session.needle)
                else
                    local nCenter = session.needle.AbsolutePosition + (session.needle.AbsoluteSize * 0.5)
                    local off = nCenter - session.pivotCenter
                    return normalizeAngle360(math.deg(math.atan2(off.Y, off.X)) + 90)
                end
            end

            -- Baca sudut target zona putih (mendukung atribut, rotasi langsung, UIGradient, dan posisi orbit)
            local function readWhiteTargetAngleDeg(session)
                local t = session.target
                local c = session.container
                if not t or not t.Parent then return nil end

                local attrDeg = t:GetAttribute("PerfectAngle")
                    or t:GetAttribute("TargetAngle")
                    or t:GetAttribute("Angle")
                    or t:GetAttribute("Rotation")
                    or (c and (c:GetAttribute("PerfectAngle") or c:GetAttribute("TargetAngle")))
                if type(attrDeg) == "number" then
                    return normalizeAngle360(attrDeg)
                end

                -- Cek apakah ada UIGradient pada target yang memutar busur putih
                local grad = t:FindFirstChildOfClass("UIGradient")
                if grad and math.abs(grad.Rotation % 360) > 0.05 then
                    return normalizeAngle360(grad.Rotation)
                end

                -- Cek rotasi properti target (biasanya sudut awal busur; tambahkan +8° menuju pusat busur)
                local tRot, hasRot = readRotationProp(t)
                if hasRot then
                    return normalizeAngle360(tRot + 8.0)
                end

                -- Cek posisi orbit target relatif terhadap pusat lingkaran kontainer
                local tCenter = t.AbsolutePosition + (t.AbsoluteSize * 0.5)
                local off = tCenter - session.pivotCenter
                if off.Magnitude >= 12 then
                    return normalizeAngle360(math.deg(math.atan2(off.Y, off.X)) + 90)
                end

                -- Jika sudut target tepat di 0° (puncak atas lingkaran)
                if math.abs(t.Rotation % 360) <= 0.05 then
                    return 0
                end

                return nil
            end

            -- Deteksi tombol yang diminta di tengah lingkaran (default Space)
            local function detectPromptKey(container)
                if container and container:IsA("GuiObject") then
                    for _, d in ipairs(container:GetDescendants()) do
                        if d:IsA("TextLabel") and d.Visible then
                            local txt = (d.Text or ""):gsub("%s+", ""):upper()
                            if txt == "E" or txt == "[E]" then
                                return Enum.KeyCode.E, 0x45, "E"
                            elseif txt == "F" or txt == "[F]" then
                                return Enum.KeyCode.F, 0x46, "F"
                            elseif txt == "Q" or txt == "[Q]" then
                                return Enum.KeyCode.Q, 0x51, "Q"
                            elseif txt == "R" or txt == "[R]" then
                                return Enum.KeyCode.R, 0x52, "R"
                            end
                        end
                    end
                end
                return Enum.KeyCode.Space, 0x20, "SPACE"
            end

            local function executeSkillCheckPress(needleAng, targetAng, session)
                local now = tick()
                if (now - lastSkillCheckFire) < 0.60 then return end
                lastSkillCheckFire = now

                local keyEnum, winVk, keyLabel = detectPromptKey(session.container)
                sendUniversalKey(keyEnum, winVk)

                -- Picu juga jika ada GuiButton di dalam kontainer Skill Check
                if session.container and session.container.Parent then
                    for _, desc in ipairs(session.container:GetDescendants()) do
                        if desc:IsA("GuiButton") and desc.Visible then
                            pcall(function()
                                if firesignal then
                                    firesignal(desc.MouseButton1Click)
                                    firesignal(desc.Activated)
                                end
                            end)
                        end
                    end
                end

                if skillCheckStatusLbl then
                    skillCheckStatusLbl.Text = string.format("Status: ✓ PERFECT [%s]! (Jarum %.0f° → Putih %.0f°)", keyLabel, needleAng, targetAng)
                end
            end

            -- Pemindai Topologi Skill Check (Dual-Mode: Rotation & Orbit)
            local function scanActiveSkillCheck()
                if lockedSession and lockedSession.needle and lockedSession.needle.Parent then
                    if isGuiChainVisible(lockedSession.needle) and isInCenterZone(lockedSession.needle) then
                        if not lockedSession.target or not lockedSession.target.Parent then
                            lockedSession.target = findWhiteTargetInContainer(
                                lockedSession.container,
                                lockedSession.pivotCenter,
                                lockedSession.needle
                            )
                        end
                        return lockedSession
                    end
                end
                lockedSession = nil

                local now = tick()
                local cam = workspace.CurrentCamera
                local screenCenter = cam and (cam.ViewportSize * 0.5) or Vector2.new(640, 360)

                for _, gui in ipairs(playerGui:GetChildren()) do
                    if gui:IsA("ScreenGui") and gui.Enabled and gui.Name ~= "PapmaKeuhModern" then
                        local gLower = gui.Name:lower()
                        if not gLower:find("chat", 1, true) and not gLower:find("freecam", 1, true) then
                            for _, desc in ipairs(gui:GetDescendants()) do
                                if desc:IsA("GuiObject") and desc.Visible and isInCenterZone(desc) then
                                    -- Jangan melacak container besar (> 450px) atau BillboardGui dunia
                                    local sz = desc.AbsoluteSize
                                    if sz.X >= 2 and sz.X <= 430 and sz.Y >= 2 and sz.Y <= 430 and not desc:FindFirstAncestorOfClass("BillboardGui") then
                                        local rotDeg = readRotationProp(desc)
                                        local curCenter = desc.AbsolutePosition + (sz * 0.5)

                                        -- Hitung sudut orbit relatif terhadap kontainer induk (atau pusat layar)
                                        local parentObj = desc.Parent
                                        local refCenter = (parentObj and parentObj:IsA("GuiObject"))
                                            and (parentObj.AbsolutePosition + (parentObj.AbsoluteSize * 0.5))
                                            or screenCenter
                                        local orbitVec = curCenter - refCenter
                                        local orbitDist = orbitVec.Magnitude
                                        local orbitDeg = normalizeAngle360(math.deg(math.atan2(orbitVec.Y, orbitVec.X)) + 90)

                                        local hist = elementHistory[desc]
                                        if not hist then
                                            hist = {
                                                lastRot = rotDeg,
                                                lastPos = curCenter,
                                                lastOrbitDeg = orbitDeg,
                                                lastOrbitDist = orbitDist,
                                                lastTs = now,
                                                rotFrames = 0,
                                                orbitFrames = 0,
                                                omega = 0,
                                            }
                                            elementHistory[desc] = hist
                                        else
                                            local dt = now - hist.lastTs
                                            if dt > 0 and dt < 0.18 then
                                                -- Cek 1: Perubahan properti .Rotation murni (jarum berputar di porosnya)
                                                local posShift = (curCenter - hist.lastPos).Magnitude
                                                local dRot = signedAngleDelta(rotDeg, hist.lastRot)
                                                if posShift < 4.0 and math.abs(dRot) > 0.8 then
                                                    local vel = dRot / dt
                                                    if math.abs(vel) >= 80 and math.abs(vel) <= 950 then
                                                        hist.rotFrames += 1
                                                        hist.omega = vel
                                                    else
                                                        hist.rotFrames = 0
                                                    end
                                                elseif dt > 0.04 then
                                                    hist.rotFrames = 0
                                                end

                                                -- Cek 2: Gerakan orbit melingkar (radius ke pusat tetap konstan ±3px, sudut berubah konstan)
                                                local dOrb = signedAngleDelta(orbitDeg, hist.lastOrbitDeg)
                                                local dRad = math.abs(orbitDist - hist.lastOrbitDist)
                                                if orbitDist >= 25 and orbitDist <= 210 and dRad < 3.0 and math.abs(dOrb) > 0.8 then
                                                    local velOrb = dOrb / dt
                                                    if math.abs(velOrb) >= 80 and math.abs(velOrb) <= 950 then
                                                        hist.orbitFrames += 1
                                                        if hist.rotFrames == 0 then
                                                            hist.omega = velOrb
                                                        end
                                                    else
                                                        hist.orbitFrames = 0
                                                    end
                                                elseif dt > 0.04 then
                                                    hist.orbitFrames = 0
                                                end
                                            else
                                                hist.rotFrames = 0
                                                hist.orbitFrames = 0
                                            end

                                            hist.lastRot = rotDeg
                                            hist.lastPos = curCenter
                                            hist.lastOrbitDeg = orbitDeg
                                            hist.lastOrbitDist = orbitDist
                                            hist.lastTs = now
                                        end

                                        local detectedMode = nil
                                        if hist.rotFrames >= 3 then
                                            detectedMode = "ROTATION"
                                        elseif hist.orbitFrames >= 4 then
                                            detectedMode = "ORBIT"
                                        end

                                        if detectedMode then
                                            local box = resolveRingContainer(desc, gui)
                                            local pivotCenter = (box and box:IsA("GuiObject"))
                                                and (box.AbsolutePosition + (box.AbsoluteSize * 0.5))
                                                or refCenter
                                            local targetObj = findWhiteTargetInContainer(box, pivotCenter, desc)

                                            -- Syarat anti-false-trigger: HARUS ada zona putih di dalam kontainer yang sama!
                                            if targetObj then
                                                lockedSession = {
                                                    gui = gui,
                                                    container = box,
                                                    pivotCenter = pivotCenter,
                                                    needle = desc,
                                                    target = targetObj,
                                                    mode = detectedMode,
                                                    hist = hist,
                                                }
                                                return lockedSession
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end

                return nil
            end

            ctx.TrackConnection(RunService.RenderStepped:Connect(function(frameDt)
                if not autoPerfectGenEnabled then
                    lockedSession = nil
                    table.clear(elementHistory)
                    return
                end

                local sc = scanActiveSkillCheck()
                if not sc or not sc.needle or not sc.needle.Parent then return end

                local omega = sc.hist.omega
                if math.abs(omega) < 80 then return end

                local curNeedle = readNeedleAngleDeg(sc)
                local targetDeg = readWhiteTargetAngleDeg(sc)

                if not targetDeg then
                    if skillCheckStatusLbl and (tick() - lastSkillCheckFire) > 0.8 then
                        skillCheckStatusLbl.Text = string.format("Status: Jarum terkunci (%.0f°) • Membaca sudut putih...", curNeedle)
                    end
                    return
                end

                local forwardDelta = (omega > 0)
                    and ((targetDeg - curNeedle) % 360)
                    or ((curNeedle - targetDeg) % 360)

                -- Kompensasi latensi frame + 16ms input pipeline agar tepat jatuh di garis putih
                local leadDeg = math.clamp(math.abs(omega) * (math.clamp(frameDt, 0.005, 0.045) + 0.016), 5.5, 16.5)

                if skillCheckStatusLbl and (tick() - lastSkillCheckFire) > 0.8 then
                    skillCheckStatusLbl.Text = string.format("Status: Aktif • Jarum %.0f° | Putih %.0f°", curNeedle, targetDeg)
                end

                if forwardDelta <= leadDeg or forwardDelta >= 356.5 then
                    executeSkillCheckPress(curNeedle, targetDeg, sc)
                end
            end))

            ctx.AddSectionHeader(ctx.PlayerPage, "Generator Automation • Violence Project")

            ctx.AddToggle(ctx.PlayerPage, "Auto Selesaikan Gene (Perfect)", "Otomatis pukul garis putih (Perfect) anti-meledak", false, function(state)
                autoPerfectGenEnabled = state
                lockedSession = nil
                table.clear(elementHistory)
                if skillCheckStatusLbl then
                    skillCheckStatusLbl.Text = state
                        and "Status: Aktif • Menunggu lingkaran Skill Check..."
                        or "Status: Non-aktif"
                end
            end)

            local _, scSub = ctx.AddInfoBanner(
                ctx.PlayerPage,
                "Status: Non-aktif • Aktifkan untuk auto pukul garis putih.",
                ctx.Theme.AccentDark,
                ctx.Theme.TextMuted
            )
            skillCheckStatusLbl = scSub

            -- ======================================================
            -- DETEKSI ROLE KILLER INSTAN (ZERO-DELAY UNTUK PARRY & ESP)
            -- ======================================================
            local SURVIVOR_KEYWORDS = {
                "survivor", "victim", "innocent", "hider", "civilian", "citizen", "escape"
            }

            local KILLER_KEYWORDS = {
                "killer", "murder", "slasher", "monster", "hunter",
                "beast", "infected", "stalker", "fiend", "demon", "psycho", "butcher", "entity"
            }

            local ROLE_ATTR_KEYS = {
                "Role", "TeamRole", "PlayerRole", "GameRole", "Faction", "Class", "CharacterType"
            }

            local BOOL_KILLER_KEYS = {
                "IsKiller", "Killer", "IsMurderer", "IsSlasher", "IsMonster"
            }

            local KILLER_WEAPON_KEYWORDS = {
                "knife", "machete", "chainsaw", "hatchet", "scythe", "cleaver", "bloody", "sword", "axe", "weapon"
            }

            local roleCache = {}

            local function matchesAny(str, list)
                if type(str) ~= "string" or str == "" then return false end
                local lower = str:lower()
                for _, kw in ipairs(list) do
                    if lower:find(kw, 1, true) then
                        return true
                    end
                end
                return false
            end

            local function computePlayerRoleUncached(targetPlr)
                if not targetPlr then return false, "None" end

                if targetPlr.Team then
                    local tName = targetPlr.Team.Name
                    if matchesAny(tName, SURVIVOR_KEYWORDS) then
                        return false, "Team:" .. tName
                    end
                    if matchesAny(tName, KILLER_KEYWORDS) then
                        return true, "Team:" .. tName
                    end
                    local tc = targetPlr.TeamColor.Color
                    if tc.R > 0.75 and tc.G < 0.30 and tc.B < 0.30 then
                        return true, "TeamColor:Red"
                    end
                end

                local sources = { targetPlr, targetPlr.Character }
                for _, obj in ipairs(sources) do
                    if obj then
                        for _, key in ipairs(ROLE_ATTR_KEYS) do
                            local val = obj:GetAttribute(key)
                            if type(val) == "string" then
                                if matchesAny(val, SURVIVOR_KEYWORDS) then
                                    return false, "Attr:" .. key .. "=" .. val
                                end
                                if matchesAny(val, KILLER_KEYWORDS) then
                                    return true, "Attr:" .. key .. "=" .. val
                                end
                            end
                        end

                        for _, bKey in ipairs(BOOL_KILLER_KEYS) do
                            local bVal = obj:GetAttribute(bKey)
                            if bVal == true then
                                return true, "Attr:" .. bKey .. "=true"
                            elseif bVal == false then
                                return false, "Attr:" .. bKey .. "=false"
                            end
                        end
                    end
                end

                for _, child in ipairs(targetPlr:GetChildren()) do
                    if not child:IsA("PlayerGui") and not child:IsA("PlayerScripts") and not child:IsA("Backpack") and not child:IsA("StarterGear") then
                        for _, sub in ipairs(child:GetDescendants()) do
                            if sub:IsA("StringValue") and (sub.Name == "Role" or sub.Name == "Team" or sub.Name == "Status") then
                                if matchesAny(sub.Value, SURVIVOR_KEYWORDS) then
                                    return false, "Val:" .. sub.Value
                                end
                                if matchesAny(sub.Value, KILLER_KEYWORDS) then
                                    return true, "Val:" .. sub.Value
                                end
                            elseif sub:IsA("BoolValue") and matchesAny(sub.Name, BOOL_KILLER_KEYS) then
                                return sub.Value == true, "Bool:" .. sub.Name
                            end
                        end
                    end
                end

                local char = targetPlr.Character
                if char then
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.MaxHealth > 150 then
                        return true, "MaxHP:" .. tostring(hum.MaxHealth)
                    end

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
                ctx.TrackConnection(plr:GetPropertyChangedSignal("Team"):Connect(function()
                    roleCache[plr] = nil
                end))
                ctx.TrackConnection(plr.CharacterAdded:Connect(function()
                    roleCache[plr] = nil
                end))
            end

            for _, plr in ipairs(Players:GetPlayers()) do
                bindRoleInvalidators(plr)
            end
            ctx.TrackConnection(Players.PlayerAdded:Connect(bindRoleInvalidators))

            -- ======================================================
            -- BAGIAN B: ZERO-DELAY KILLER AUTO PARRY + ANTI-VOID GUARD
            -- ======================================================
            local autoParryEnabled = false
            local parryShowRadiusRing = true
            local parryRadiusStuds = 15
            local parryAutoEquipDagger = false
            local parryProximityTrigger = true
            local parryAntiVoidGuard = true
            local parryStatusLbl = nil

            local PARRY_KEY_MODES = {
                { Label = "AUTO (E/Q/LMB)", KeyCode = nil, Vk = nil },
                { Label = "KEY [E]", KeyCode = Enum.KeyCode.E, Vk = 0x45 },
                { Label = "KEY [Q]", KeyCode = Enum.KeyCode.Q, Vk = 0x51 },
                { Label = "KEY [F]", KeyCode = Enum.KeyCode.F, Vk = 0x46 },
                { Label = "KEY [R]", KeyCode = Enum.KeyCode.R, Vk = 0x52 },
                { Label = "KLIK KIRI", KeyCode = "LMB", Vk = nil },
            }
            local parryKeyModeIndex = 1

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

            local DAGGER_KEYWORDS = {
                "dagger", "parry", "knife", "deflect", "block", "counter", "blade", "shiv", "dirk", "pisau", "belati", "stun", "shank"
            }

            local ATTACK_ANIM_KEYWORDS = {
                "swing", "attack", "slash", "hit", "lunge", "stab", "strike", "punch", "m1", "chop", "cleave", "kill", "execute", "basic"
            }

            local NON_ATTACK_ANIM_KEYWORDS = {
                "idle", "walk", "run", "jump", "fall", "climb", "swim", "sit", "emote", "dance", "crouch", "vault", "gen", "repair", "heal"
            }

            local SWING_SOUND_KEYWORDS = {
                "swing", "slash", "whoosh", "woosh", "stab", "hit", "attack", "knife", "blade", "machete", "chop", "lunge", "strike"
            }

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
                if parryRingFolder and parryRingFolder.Parent and #parryRingSegments == RING_SEGMENT_COUNT then
                    return
                end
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
                if applyColor then
                    currentRingColor = ringColor
                end

                for i = 1, RING_SEGMENT_COUNT do
                    local seg = parryRingSegments[i]
                    if seg and seg.Parent then
                        local theta = (i - 0.5) * stepAngle
                        local midX = centerPos.X + (math.cos(theta) * radius)
                        local midZ = centerPos.Z + (math.sin(theta) * radius)
                        local segPos = Vector3.new(midX, centerPos.Y, midZ)
                        local tangent = Vector3.new(-math.sin(theta), 0, math.cos(theta))
                        seg.Size = Vector3.new(0.18, 0.10, chordLen)
                        seg.CFrame = CFrame.lookAt(segPos, segPos + tangent)
                        if applyColor then
                            seg.Color = ringColor
                        end
                    end
                end
            end

            local function enforceAntiVoidFloor(char, root, hum)
                if not parryAntiVoidGuard or not char or not root or not hum then return end

                local filterList = { char }
                if parryRingFolder then
                    table.insert(filterList, parryRingFolder)
                end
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
                    if item:IsA("Tool") and matchesAny(item.Name, DAGGER_KEYWORDS) then
                        return item, true
                    end
                end

                local backpack = player:FindFirstChild("Backpack")
                if backpack then
                    for _, item in ipairs(backpack:GetChildren()) do
                        if item:IsA("Tool") and matchesAny(item.Name, DAGGER_KEYWORDS) then
                            return item, false
                        end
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
                if not lastSafeGroundPos then
                    lastSafeGroundPos = root.Position
                end

                local daggerTool, isEquipped = findPlayerDaggerTool()
                if daggerTool then
                    if not isEquipped and parryAutoEquipDagger then
                        pcall(function()
                            hum:EquipTool(daggerTool)
                        end)
                    end
                    pcall(function()
                        daggerTool:Activate()
                    end)
                end

                local remoteScopes = { char, ReplicatedStorage }
                for _, scope in ipairs(remoteScopes) do
                    for _, desc in ipairs(scope:GetDescendants()) do
                        if desc:IsA("RemoteEvent") then
                            local rLower = desc.Name:lower()
                            if rLower:find("parry", 1, true)
                                or rLower:find("dagger", 1, true)
                                or rLower:find("block", 1, true)
                                or rLower:find("counter", 1, true)
                                or rLower:find("deflect", 1, true) then
                                pcall(function() desc:FireServer() end)
                            end
                        end
                    end
                end

                local modeCfg = PARRY_KEY_MODES[parryKeyModeIndex] or PARRY_KEY_MODES[1]
                if modeCfg.KeyCode == nil then
                    sendUniversalKey(Enum.KeyCode.E, 0x45)
                    sendUniversalKey(Enum.KeyCode.Q, 0x51)
                    sendUniversalClick()
                elseif modeCfg.KeyCode == "LMB" then
                    sendUniversalClick()
                else
                    sendUniversalKey(modeCfg.KeyCode, modeCfg.Vk)
                end

                if parryStatusLbl then
                    parryStatusLbl.Text = string.format("Status: ✓ PARRY INSTAN! (%s • %s)", attackerName, triggerSource)
                end
                return true
            end

            local function onKillerAttackSignal(targetPlr, srcLabel)
                if not autoParryEnabled or not targetPlr or targetPlr == player then return end

                local isKiller = getPlayerRoleFast(targetPlr)
                if not isKiller then return end

                local myChar = player.Character
                local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
                local kChar = targetPlr.Character
                local kRoot = kChar and kChar:FindFirstChild("HumanoidRootPart")
                if not myRoot or not kRoot then return end

                local dist = (kRoot.Position - myRoot.Position).Magnitude
                if dist <= (parryRadiusStuds + 1.5) then
                    executeAutoParryDagger(targetPlr.DisplayName, srcLabel)
                end
            end

            local function bindCharacterSensors(targetPlr, char)
                if not targetPlr or targetPlr == player or not char then return end
                if monitoredCharacters[char] then return end

                local conns = {}
                monitoredCharacters[char] = conns

                local function attachAnimator(hum)
                    local animator = hum:FindFirstChildOfClass("Animator") or hum
                    table.insert(conns, animator.AnimationPlayed:Connect(function(track)
                        local animName = (track.Name or "")
                        local animId = (track.Animation and track.Animation.Name or "")
                        local combined = (animName .. " " .. animId):lower()

                        if matchesAny(combined, NON_ATTACK_ANIM_KEYWORDS) then
                            return
                        end

                        local isAttackAnim = matchesAny(combined, ATTACK_ANIM_KEYWORDS)
                            or track.Priority == Enum.AnimationPriority.Action
                            or track.Priority == Enum.AnimationPriority.Action2
                            or track.Priority == Enum.AnimationPriority.Action3
                            or track.Priority == Enum.AnimationPriority.Action4

                        if isAttackAnim then
                            onKillerAttackSignal(targetPlr, "Anim:" .. (animName ~= "" and animName or "Action"))
                        end
                    end))
                end

                local hum = char:FindFirstChildOfClass("Humanoid")
                if hum then
                    attachAnimator(hum)
                end

                local function attachDescendantSensor(desc)
                    if desc:IsA("Humanoid") then
                        attachAnimator(desc)
                    elseif desc:IsA("Tool") then
                        roleCache[targetPlr] = nil
                        table.insert(conns, desc.Activated:Connect(function()
                            onKillerAttackSignal(targetPlr, "Tool:" .. desc.Name)
                        end))
                    elseif desc:IsA("Sound") then
                        table.insert(conns, desc.Played:Connect(function()
                            if matchesAny(desc.Name, SWING_SOUND_KEYWORDS) then
                                onKillerAttackSignal(targetPlr, "Sound:" .. desc.Name)
                            end
                        end))
                    elseif desc:IsA("Trail") or desc:IsA("Beam") then
                        table.insert(conns, desc:GetPropertyChangedSignal("Enabled"):Connect(function()
                            if desc.Enabled then
                                onKillerAttackSignal(targetPlr, "SlashVFX:" .. desc.Name)
                            end
                        end))
                    end
                end

                for _, desc in ipairs(char:GetDescendants()) do
                    attachDescendantSensor(desc)
                end
                table.insert(conns, char.DescendantAdded:Connect(attachDescendantSensor))

                table.insert(conns, char.AncestryChanged:Connect(function(_, newParent)
                    if not newParent and monitoredCharacters[char] then
                        for _, c in ipairs(monitoredCharacters[char]) do
                            if c.Connected then c:Disconnect() end
                        end
                        monitoredCharacters[char] = nil
                    end
                end))
            end

            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player then
                    if plr.Character then
                        bindCharacterSensors(plr, plr.Character)
                    end
                    ctx.TrackConnection(plr.CharacterAdded:Connect(function(newChar)
                        bindCharacterSensors(plr, newChar)
                    end))
                end
            end

            ctx.TrackConnection(Players.PlayerAdded:Connect(function(newPlr)
                if newPlr ~= player then
                    ctx.TrackConnection(newPlr.CharacterAdded:Connect(function(newChar)
                        bindCharacterSensors(newPlr, newChar)
                    end))
                end
            end))

            ctx.TrackConnection(RunService.Heartbeat:Connect(function()
                if not autoParryEnabled or not parryAntiVoidGuard then return end
                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if not char or not root or not hum or hum.Health <= 0 then return end

                if tick() <= floorGuardUntil then
                    enforceAntiVoidFloor(char, root, hum)
                end
            end))

            ctx.TrackConnection(RunService.RenderStepped:Connect(function()
                if not autoParryEnabled then
                    destroyParryRing()
                    return
                end

                local char = player.Character
                local root = char and char:FindFirstChild("HumanoidRootPart")
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if not char or not root or not hum or hum.Health <= 0 then
                    destroyParryRing()
                    return
                end

                local now = tick()
                if parryAntiVoidGuard and now <= floorGuardUntil then
                    enforceAntiVoidFloor(char, root, hum)
                end

                local myPos = root.Position
                local killerInsideRadius = false

                for _, targetPlr in ipairs(Players:GetPlayers()) do
                    if targetPlr ~= player then
                        local isKiller = getPlayerRoleFast(targetPlr)
                        if isKiller then
                            local kChar = targetPlr.Character
                            local kRoot = kChar and kChar:FindFirstChild("HumanoidRootPart")
                            local kHum = kChar and kChar:FindFirstChildOfClass("Humanoid")
                            if kChar and kRoot and kHum and kHum.Health > 0 then
                                local dist = (kRoot.Position - myPos).Magnitude
                                if dist <= parryRadiusStuds then
                                    killerInsideRadius = true

                                    local attrSwing = kChar:GetAttribute("Attacking")
                                        or kChar:GetAttribute("IsAttacking")
                                        or kChar:GetAttribute("Swinging")
                                        or kChar:GetAttribute("IsSwinging")
                                        or kChar:GetAttribute("M1")
                                    if attrSwing == true then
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
                end

                if parryShowRadiusRing then
                    local footY = myPos.Y - (hum.HipHeight + (root.Size.Y * 0.5)) + 0.12
                    local ringColor = RING_COLOR_IDLE
                    if now < parryFlashUntil then
                        ringColor = RING_COLOR_PARRY
                    elseif killerInsideRadius then
                        ringColor = RING_COLOR_ALERT
                    end
                    updateParryRingTransform(Vector3.new(myPos.X, footY, myPos.Z), parryRadiusStuds, ringColor)
                else
                    destroyParryRing()
                end
            end))

            ctx.AddSectionHeader(ctx.PlayerPage, "Auto Parry Dagger • Zero-Delay Lock")

            ctx.AddToggle(ctx.PlayerPage, "Aktifkan Auto Parry Dagger", "Deteksi Killer instan 0ms (mengabaikan rekan Survivor)", false, function(state)
                autoParryEnabled = state
                table.clear(roleCache)
                lastSafeGroundPos = nil
                if not state then
                    destroyParryRing()
                end
                if parryStatusLbl then
                    parryStatusLbl.Text = state
                        and string.format("Status: Siaga (Radius %d studs) • Target: Killer Only", parryRadiusStuds)
                        or "Status: Non-aktif"
                end
            end)

            ctx.AddToggle(ctx.PlayerPage, "Anti-Void Floor Guard", "Cegah karakter jatuh/tembus ke bawah tanah saat dash parry", true, function(state)
                parryAntiVoidGuard = state
            end)

            ctx.AddToggle(ctx.PlayerPage, "Tampilkan Radius Lingkaran", "Cincin indikator jarak parry di sekitar kaki karakter", true, function(state)
                parryShowRadiusRing = state
                if not state then
                    destroyParryRing()
                end
            end)

            ctx.AddToggle(ctx.PlayerPage, "Trigger Jarak Dekat Killer (≤8.5s)", "Parry otomatis saat Killer menghadap & menempel dekat", true, function(state)
                parryProximityTrigger = state
            end)

            ctx.AddSlider(ctx.PlayerPage, "Jangkauan Radius Parry", 6, 30, 15, "STUDS", function(val)
                parryRadiusStuds = val
                if autoParryEnabled and parryStatusLbl and tick() > parryFlashUntil then
                    parryStatusLbl.Text = string.format("Status: Siaga (Radius %d studs) • Target: Killer Only", parryRadiusStuds)
                end
            end)

            local modeBtn, modeSub
            modeBtn, modeSub = ctx.AddActionButton(ctx.PlayerPage, "Tombol Input Parry", "Mode saat ini: AUTO (E/Q/LMB)", "GANTI", ctx.Theme.AccentDark, function()
                parryKeyModeIndex = (parryKeyModeIndex % #PARRY_KEY_MODES) + 1
                local cfg = PARRY_KEY_MODES[parryKeyModeIndex]
                if modeSub then
                    modeSub.Text = "Mode saat ini: " .. cfg.Label
                end
            end)

            ctx.AddActionButton(ctx.PlayerPage, "Uji Eksekusi Parry Sekarang", "Tes langsung aktivasi Dagger & Anti-Void Guard", "TEST PARRY", ctx.Theme.Success, function()
                executeAutoParryDagger("ManualTest", "TestBtn")
            end)

            local _, pSub = ctx.AddInfoBanner(
                ctx.PlayerPage,
                "Status: Non-aktif • Hanya merespons Killer di dalam lingkaran.",
                ctx.Theme.AccentDark,
                ctx.Theme.TextMuted
            )
            parryStatusLbl = pSub

            -- ======================================================
            -- BAGIAN C: MODUL ESP (NAMA BERSIH MERAH/BIRU + ZERO-STUTTER)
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

            local LOBBY_BLOCK_KEYWORDS = {
                "lobby", "waiting", "intermission", "spawnbox", "pregame", "menu", "shop", "store"
            }

            local LEVER_KEYWORDS = {
                "lever", "switch", "handle", "keypad", "panel", "console", "button", "tuas"
            }

            local espEntries = {}
            local genEspEntries = {}
            local gateEspEntries = {}

            local cachedGenerators = {}
            local cachedGateLevers = {}
            local isScanningWorld = false
            local hasCompletedInitialScan = false
            local pendingRescan = false

            local function isInLobbyHierarchy(inst)
                local cur = inst
                while cur and cur ~= workspace do
                    if matchesAny(cur.Name, LOBBY_BLOCK_KEYWORDS) then
                        return true
                    end
                    cur = cur.Parent
                end
                return false
            end

            local function hasGateContextInAncestors(inst)
                local cur = inst
                while cur and cur ~= workspace do
                    local lower = cur.Name:lower()
                    if lower:find("gate", 1, true)
                        or lower:find("exit", 1, true)
                        or lower:find("escape", 1, true) then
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

                    if subj then
                        if subj:IsA("Humanoid") and localChar and not subj:IsDescendantOf(localChar) then
                            return camPos, true
                        elseif subj:IsA("BasePart") and localChar and not subj:IsDescendantOf(localChar) then
                            return camPos, true
                        end
                    end

                    if not localRoot then
                        return camPos, true
                    elseif (camPos - localRoot.Position).Magnitude > 35 then
                        return camPos, true
                    end
                end

                if localRoot then
                    return localRoot.Position, false
                end

                return cam and cam.CFrame.Position or nil, true
            end

            local function isGeneratorName(name)
                if type(name) ~= "string" then return false end
                local lower = name:lower()
                if lower:find("generator", 1, true) then
                    return true
                end
                if lower == "gen" or lower:match("^gen[%d_%-%s]") or lower:match("[%d_%-%s]gen$") or lower:match("[%d_%-%s]gen[%d_%-%s]") then
                    return true
                end
                return false
            end

            local function getModelAnchorPart(obj)
                if obj:IsA("BasePart") then
                    return obj
                elseif obj:IsA("Model") then
                    if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
                        return obj.PrimaryPart
                    end
                    local bestPart = nil
                    local maxVol = 0
                    for _, d in ipairs(obj:GetDescendants()) do
                        if d:IsA("BasePart") then
                            local vol = d.Size.X * d.Size.Y * d.Size.Z
                            if vol > maxVol then
                                maxVol = vol
                                bestPart = d
                            end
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
                    local ok, _, size = pcall(function()
                        return targetObj:GetBoundingBox()
                    end)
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
                    if p and p:IsA("BasePart") then
                        basePart = p
                    elseif p and p:IsA("Attachment") and p.Parent and p.Parent:IsA("BasePart") then
                        basePart = p.Parent
                    end
                elseif promptOrPart:IsA("BasePart") then
                    basePart = promptOrPart
                end

                if not basePart then return nil, nil end
                if not isPropLeverSized(basePart) then return nil, nil end

                local parentModel = basePart:FindFirstAncestorOfClass("Model")
                if parentModel and parentModel ~= workspace then
                    local mLower = parentModel.Name:lower()
                    local isLargeContainer = mLower:find("gate", 1, true)
                        or mLower:find("door", 1, true)
                        or mLower:find("exit", 1, true)
                        or mLower:find("escape", 1, true)
                        or mLower:find("map", 1, true)
                        or mLower:find("lobby", 1, true)

                    if not isLargeContainer and matchesAny(parentModel.Name, LEVER_KEYWORDS) and isPropLeverSized(parentModel) then
                        return parentModel, basePart
                    end
                end

                return basePart, basePart
            end

            local function isInsideAnyCharacter(inst)
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
                        return true
                    end
                end
                return false
            end

            local function buildGeneratorCacheItem(genObj, anchorPart)
                local doneBoolVals = {}
                local numProgVals = {}
                local maxProgVal = nil
                local prompts = {}

                for _, desc in ipairs(genObj:GetDescendants()) do
                    if desc:IsA("BoolValue") and matchesAny(desc.Name, { "repaired", "completed", "fixed", "done", "powered", "finished" }) then
                        table.insert(doneBoolVals, desc)
                    elseif (desc:IsA("NumberValue") or desc:IsA("IntValue")) then
                        if matchesAny(desc.Name, { "maxprogress", "maxcharge", "maxrepair", "goal" }) then
                            maxProgVal = desc
                        elseif matchesAny(desc.Name, { "progress", "repair", "percent", "charge" }) then
                            table.insert(numProgVals, desc)
                        end
                    elseif desc:IsA("ProximityPrompt") then
                        table.insert(prompts, desc)
                    end
                end

                return {
                    obj = genObj,
                    anchor = anchorPart,
                    doneBools = doneBoolVals,
                    numVals = numProgVals,
                    maxValObj = maxProgVal,
                    prompts = prompts,
                }
            end

            local DONE_ATTRS = { "Repaired", "IsRepaired", "Completed", "IsCompleted", "Fixed", "Done", "Powered", "Finished" }
            local NUM_ATTRS = { "Progress", "RepairProgress", "Percent", "Percentage", "Charge", "Value" }

            local function readGeneratorStateFast(genItem)
                local genObj = genItem.obj
                if not genObj or not genObj.Parent then return false, nil end

                for _, attr in ipairs(DONE_ATTRS) do
                    if genObj:GetAttribute(attr) == true then
                        return true, 100
                    end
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
                    if bObj and bObj.Parent and bObj.Value == true then
                        return true, 100
                    end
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
                local openBools = {}
                local numVals = {}
                local prompts = {}

                local sources = { leverTarget }
                if stateSource and stateSource ~= leverTarget then
                    table.insert(sources, stateSource)
                end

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

                return {
                    target = leverTarget,
                    anchor = anchorPart,
                    source = stateSource or leverTarget,
                    openBools = openBools,
                    numVals = numVals,
                    prompts = prompts,
                }
            end

            local GATE_OPEN_ATTRS = { "Open", "IsOpen", "Opened", "IsOpened", "Unlocked", "IsUnlocked", "Powered", "Active", "CanOpen" }
            local GATE_NUM_ATTRS = { "Progress", "OpenProgress", "Percent", "Percentage", "Charge" }

            local function readGateLeverStateFast(leverItem)
                local sources = { leverItem.target }
                if leverItem.source and leverItem.source ~= leverItem.target then
                    table.insert(sources, leverItem.source)
                end

                for _, obj in ipairs(sources) do
                    if obj and obj.Parent then
                        for _, attr in ipairs(GATE_OPEN_ATTRS) do
                            if obj:GetAttribute(attr) == true then
                                return true, nil
                            end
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
                    if bObj and bObj.Parent and bObj.Value == true then
                        return true, nil
                    end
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
                        local foundGens = {}
                        local foundLevers = {}
                        local visitedGens = {}
                        local visitedLeverParts = {}
                        local registeredLeverPositions = {}

                        local function registerGateLever(leverTarget, anchorPart, stateSource)
                            if not leverTarget or not anchorPart then return end
                            if visitedLeverParts[leverTarget] or visitedLeverParts[anchorPart] then return end
                            if isInLobbyHierarchy(anchorPart) then return end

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

                        local allDescendants = workspace:GetDescendants()
                        local batchCounter = 0

                        for _, desc in ipairs(allDescendants) do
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
                                        if p:IsA("Model") and isGeneratorName(p.Name) then
                                            hasGenAncestor = true
                                            break
                                        end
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
                                    local promptText = desc:IsA("ProximityPrompt")
                                        and (desc.ActionText .. " " .. desc.ObjectText .. " " .. desc.Name):lower()
                                        or desc.Name:lower()

                                    local inGateCtx, gateAncestor = hasGateContextInAncestors(desc)
                                    local isGatePromptText = promptText:find("gate", 1, true)
                                        or promptText:find("exit", 1, true)
                                        or promptText:find("escape", 1, true)
                                        or promptText:find("lever", 1, true)

                                    if (inGateCtx or isGatePromptText) and not isGeneratorName(promptText) then
                                        local leverTarget, anchorPart = resolveSingleLeverTarget(desc)
                                        if leverTarget and anchorPart then
                                            registerGateLever(leverTarget, anchorPart, gateAncestor or leverTarget)
                                        end
                                    end
                                end

                                if desc:IsA("BasePart") and matchesAny(desc.Name, LEVER_KEYWORDS) then
                                    local inGateCtx, gateAncestor = hasGateContextInAncestors(desc)
                                    if inGateCtx then
                                        local leverTarget, anchorPart = resolveSingleLeverTarget(desc)
                                        if leverTarget and anchorPart then
                                            registerGateLever(leverTarget, anchorPart, gateAncestor or leverTarget)
                                        end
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

            local function destroyEspForPlayer(targetPlr)
                local entry = espEntries[targetPlr]
                if entry then
                    if entry.Highlight and entry.Highlight.Parent then entry.Highlight:Destroy() end
                    if entry.Billboard and entry.Billboard.Parent then entry.Billboard:Destroy() end
                    espEntries[targetPlr] = nil
                end
            end

            local function destroyEspForGenerator(genObj)
                local entry = genEspEntries[genObj]
                if entry then
                    if entry.Highlight and entry.Highlight.Parent then entry.Highlight:Destroy() end
                    if entry.Billboard and entry.Billboard.Parent then entry.Billboard:Destroy() end
                    genEspEntries[genObj] = nil
                end
            end

            local function destroyEspForGate(leverObj)
                local entry = gateEspEntries[leverObj]
                if entry then
                    if entry.Highlight and entry.Highlight.Parent then entry.Highlight:Destroy() end
                    if entry.Billboard and entry.Billboard.Parent then entry.Billboard:Destroy() end
                    gateEspEntries[leverObj] = nil
                end
            end

            local function clearAllGeneratorEsp()
                for genObj in pairs(genEspEntries) do
                    destroyEspForGenerator(genObj)
                end
                table.clear(genEspEntries)
            end

            local function clearAllGateEsp()
                for leverObj in pairs(gateEspEntries) do
                    destroyEspForGate(leverObj)
                end
                table.clear(gateEspEntries)
            end

            local function clearAllEsp()
                for plr in pairs(espEntries) do
                    destroyEspForPlayer(plr)
                end
                table.clear(espEntries)
                clearAllGeneratorEsp()
                clearAllGateEsp()
                hasCompletedInitialScan = false
            end

            local function getOrCreateEspEntry(targetPlr, char, headOrRoot)
                local entry = espEntries[targetPlr]
                if not entry then
                    entry = {}
                    espEntries[targetPlr] = entry
                end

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

            local function getOrCreateGenEspEntry(genObj, anchorPart)
                local entry = genEspEntries[genObj]
                if not entry then
                    entry = {}
                    genEspEntries[genObj] = entry
                end

                if not entry.Highlight or not entry.Highlight.Parent or entry.Highlight.Adornee ~= genObj then
                    if entry.Highlight then entry.Highlight:Destroy() end
                    local hl = Instance.new("Highlight")
                    hl.Name = "PK_GenESP"
                    hl.Adornee = genObj
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.48
                    hl.OutlineTransparency = 0.0
                    hl.Enabled = false
                    hl.Parent = genObj
                    entry.Highlight = hl
                    entry.lastFill = nil
                    entry.lastOutline = nil
                end

                if not entry.Billboard or not entry.Billboard.Parent or entry.Billboard.Adornee ~= anchorPart then
                    if entry.Billboard then entry.Billboard:Destroy() end
                    local bb = Instance.new("BillboardGui")
                    bb.Name = "PK_GenTagESP"
                    bb.Adornee = anchorPart
                    bb.Size = UDim2.new(0, 145, 0, 30)
                    bb.StudsOffset = Vector3.new(0, 3.0, 0)
                    bb.AlwaysOnTop = true
                    bb.Enabled = false
                    bb.Parent = anchorPart

                    local titleLbl = Instance.new("TextLabel", bb)
                    titleLbl.Size = UDim2.new(1, 0, 0, 14)
                    titleLbl.BackgroundTransparency = 1
                    titleLbl.Font = Enum.Font.GothamBlack
                    titleLbl.TextSize = 10.5
                    titleLbl.TextStrokeTransparency = 0.35
                    titleLbl.Text = "[GENERATOR]"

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

            local function getOrCreateGateEspEntry(leverObj, anchorPart)
                local entry = gateEspEntries[leverObj]
                if not entry then
                    entry = {}
                    gateEspEntries[leverObj] = entry
                end

                if not entry.Highlight or not entry.Highlight.Parent or entry.Highlight.Adornee ~= leverObj then
                    if entry.Highlight then entry.Highlight:Destroy() end
                    local hl = Instance.new("Highlight")
                    hl.Name = "PK_GateLeverESP"
                    hl.Adornee = leverObj
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.35
                    hl.OutlineTransparency = 0.0
                    hl.Enabled = false
                    hl.Parent = leverObj
                    entry.Highlight = hl
                    entry.lastFill = nil
                    entry.lastOutline = nil
                end

                if not entry.Billboard or not entry.Billboard.Parent or entry.Billboard.Adornee ~= anchorPart then
                    if entry.Billboard then entry.Billboard:Destroy() end
                    local bb = Instance.new("BillboardGui")
                    bb.Name = "PK_GateLeverTagESP"
                    bb.Adornee = anchorPart
                    bb.Size = UDim2.new(0, 150, 0, 30)
                    bb.StudsOffset = Vector3.new(0, 2.2, 0)
                    bb.AlwaysOnTop = true
                    bb.Enabled = false
                    bb.Parent = anchorPart

                    local titleLbl = Instance.new("TextLabel", bb)
                    titleLbl.Size = UDim2.new(1, 0, 0, 14)
                    titleLbl.BackgroundTransparency = 1
                    titleLbl.Font = Enum.Font.GothamBlack
                    titleLbl.TextSize = 10.5
                    titleLbl.TextStrokeTransparency = 0.35
                    titleLbl.Text = "[TUAS GATE]"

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
                destroyEspForPlayer(leavingPlr)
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
                            if espMasterEnabled then
                                scanWorkspaceObjectivesAsync(false)
                            end
                        end)
                    end
                end
            end))

            ctx.TrackConnection(workspace.DescendantRemoving:Connect(function(desc)
                if genEspEntries[desc] then destroyEspForGenerator(desc) end
                if gateEspEntries[desc] then destroyEspForGate(desc) end
            end))

            ctx.RegisterCleanup(function()
                espMasterEnabled = false
                autoPerfectGenEnabled = false
                autoParryEnabled = false
                destroyParryRing()
                for charObj, conns in pairs(monitoredCharacters) do
                    for _, c in ipairs(conns) do
                        if c.Connected then c:Disconnect() end
                    end
                    monitoredCharacters[charObj] = nil
                end
                clearAllEsp()
                table.clear(roleCache)
                table.clear(elementHistory)
            end)

            local espAcc = 0
            ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
                espAcc += dt
                if espAcc < 0.12 then return end
                espAcc = 0

                if not espMasterEnabled then
                    clearAllEsp()
                    return
                end

                local originPos = resolveObserverPosition()
                if not originPos then
                    clearAllEsp()
                    return
                end

                local usedHighlightSlots = 0
                local MAX_SAFE_HIGHLIGHTS = 28
                local effectiveMaxDist = espDistanceLimitEnabled and espMaxDistance or math.huge

                for _, targetPlr in ipairs(Players:GetPlayers()) do
                    if targetPlr ~= player then
                        local char = targetPlr.Character
                        local hum = char and char:FindFirstChildOfClass("Humanoid")
                        local root = char and char:FindFirstChild("HumanoidRootPart")

                        if not char or not hum or hum.Health <= 0 or not root then
                            destroyEspForPlayer(targetPlr)
                        else
                            local distance = (root.Position - originPos).Magnitude
                            local killerRole = getPlayerRoleFast(targetPlr)
                            local roleAllowed = (killerRole and espKillerEnabled) or ((not killerRole) and espPlayerEnabled)

                            if roleAllowed and distance <= effectiveMaxDist and usedHighlightSlots < MAX_SAFE_HIGHLIGHTS then
                                local anchorPart = char:FindFirstChild("Head") or root
                                local entry = getOrCreateEspEntry(targetPlr, char, anchorPart)

                                local fillColor = killerRole and COLOR_KILLER_FILL or COLOR_PLAYER_FILL
                                local outlineColor = killerRole and COLOR_KILLER_OUTLINE or COLOR_PLAYER_OUTLINE

                                if entry.lastFill ~= fillColor then
                                    entry.Highlight.FillColor = fillColor
                                    entry.lastFill = fillColor
                                end
                                if entry.lastOutline ~= outlineColor then
                                    entry.Highlight.OutlineColor = outlineColor
                                    entry.lastOutline = outlineColor
                                end
                                if not entry.Highlight.Enabled then
                                    entry.Highlight.Enabled = true
                                end
                                usedHighlightSlots += 1

                                if espShowTag then
                                    local newRoleText = targetPlr.DisplayName
                                    local newDistText = string.format("%.0f studs", distance)

                                    if entry.lastRoleText ~= newRoleText or entry.lastRoleColor ~= outlineColor then
                                        entry.RoleLabel.TextColor3 = outlineColor
                                        entry.RoleLabel.Text = newRoleText
                                        entry.lastRoleText = newRoleText
                                        entry.lastRoleColor = outlineColor
                                    end
                                    if entry.lastDistText ~= newDistText then
                                        entry.DistLabel.Text = newDistText
                                        entry.lastDistText = newDistText
                                    end
                                    if not entry.Billboard.Enabled then
                                        entry.Billboard.Enabled = true
                                    end
                                elseif entry.Billboard.Enabled then
                                    entry.Billboard.Enabled = false
                                end
                            else
                                destroyEspForPlayer(targetPlr)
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
                    local leverCandidates = {}
                    for i = #cachedGateLevers, 1, -1 do
                        local item = cachedGateLevers[i]
                        local leverObj = item.target
                        local anchor = item.anchor
                        if not leverObj or not leverObj.Parent or not anchor or not anchor.Parent then
                            if leverObj then destroyEspForGate(leverObj) end
                            table.remove(cachedGateLevers, i)
                        else
                            local dist = (anchor.Position - originPos).Magnitude
                            if dist <= effectiveMaxDist then
                                table.insert(leverCandidates, { item = item, dist = dist })
                            else
                                destroyEspForGate(leverObj)
                            end
                        end
                    end

                    if #leverCandidates > 1 then
                        table.sort(leverCandidates, function(a, b) return a.dist < b.dist end)
                    end

                    local activeLeverSet = {}
                    for _, cand in ipairs(leverCandidates) do
                        if usedHighlightSlots >= MAX_SAFE_HIGHLIGHTS then break end
                        local item = cand.item
                        local leverObj = item.target
                        activeLeverSet[leverObj] = true

                        local entry = getOrCreateGateEspEntry(leverObj, item.anchor)
                        local isOpen, openPct = readGateLeverStateFast(item)

                        local fillCol = isOpen and COLOR_GATE_OPEN_FILL or COLOR_GATE_LOCKED_FILL
                        local outCol = isOpen and COLOR_GATE_OPEN_OUTLINE or COLOR_GATE_LOCKED_OUTLINE

                        if entry.lastFill ~= fillCol then
                            entry.Highlight.FillColor = fillCol
                            entry.lastFill = fillCol
                        end
                        if entry.lastOutline ~= outCol then
                            entry.Highlight.OutlineColor = outCol
                            entry.lastOutline = outCol
                        end
                        if not entry.Highlight.Enabled then
                            entry.Highlight.Enabled = true
                        end
                        usedHighlightSlots += 1

                        if espShowTag then
                            local newTitle
                            if isOpen then
                                newTitle = "[TUAS GATE • OPEN]"
                            elseif openPct ~= nil then
                                newTitle = string.format("[TUAS GATE • %d%%]", openPct)
                            else
                                newTitle = "[TUAS GATE]"
                            end
                            local newDist = string.format("%.0f studs", cand.dist)

                            if entry.lastTitleText ~= newTitle then
                                entry.TitleLabel.TextColor3 = outCol
                                entry.TitleLabel.Text = newTitle
                                entry.lastTitleText = newTitle
                            end
                            if entry.lastDistText ~= newDist then
                                entry.DistLabel.Text = newDist
                                entry.lastDistText = newDist
                            end
                            if not entry.Billboard.Enabled then
                                entry.Billboard.Enabled = true
                            end
                        elseif entry.Billboard.Enabled then
                            entry.Billboard.Enabled = false
                        end
                    end

                    for leverObj in pairs(gateEspEntries) do
                        if not activeLeverSet[leverObj] then
                            destroyEspForGate(leverObj)
                        end
                    end
                end

                if not espGeneratorEnabled then
                    clearAllGeneratorEsp()
                else
                    local genCandidates = {}
                    for i = #cachedGenerators, 1, -1 do
                        local genItem = cachedGenerators[i]
                        local genObj = genItem.obj
                        local anchor = genItem.anchor
                        if not genObj or not genObj.Parent or not anchor or not anchor.Parent then
                            if genObj then destroyEspForGenerator(genObj) end
                            table.remove(cachedGenerators, i)
                        else
                            local dist = (anchor.Position - originPos).Magnitude
                            if dist <= effectiveMaxDist then
                                table.insert(genCandidates, { item = genItem, dist = dist })
                            else
                                destroyEspForGenerator(genObj)
                            end
                        end
                    end

                    if #genCandidates > 1 then
                        table.sort(genCandidates, function(a, b) return a.dist < b.dist end)
                    end

                    local activeGenSet = {}
                    for _, cand in ipairs(genCandidates) do
                        if usedHighlightSlots >= MAX_SAFE_HIGHLIGHTS then break end
                        local genItem = cand.item
                        local genObj = genItem.obj
                        activeGenSet[genObj] = true

                        local entry = getOrCreateGenEspEntry(genObj, genItem.anchor)
                        local isDone, pct = readGeneratorStateFast(genItem)

                        local fillCol = isDone and COLOR_GEN_DONE_FILL or COLOR_GEN_WORK_FILL
                        local outCol = isDone and COLOR_GEN_DONE_OUTLINE or COLOR_GEN_WORK_OUTLINE

                        if entry.lastFill ~= fillCol then
                            entry.Highlight.FillColor = fillCol
                            entry.lastFill = fillCol
                        end
                        if entry.lastOutline ~= outCol then
                            entry.Highlight.OutlineColor = outCol
                            entry.lastOutline = outCol
                        end
                        if not entry.Highlight.Enabled then
                            entry.Highlight.Enabled = true
                        end
                        usedHighlightSlots += 1

                        if espShowTag then
                            local newTitle
                            if isDone then
                                newTitle = "[GENERATOR • 100% DONE]"
                            elseif pct ~= nil then
                                newTitle = string.format("[GENERATOR • %d%%]", pct)
                            else
                                newTitle = "[GENERATOR]"
                            end
                            local newDist = string.format("%.0f studs", cand.dist)

                            if entry.lastTitleText ~= newTitle then
                                entry.TitleLabel.TextColor3 = outCol
                                entry.TitleLabel.Text = newTitle
                                entry.lastTitleText = newTitle
                            end
                            if entry.lastDistText ~= newDist then
                                entry.DistLabel.Text = newDist
                                entry.lastDistText = newDist
                            end
                            if not entry.Billboard.Enabled then
                                entry.Billboard.Enabled = true
                            end
                        elseif entry.Billboard.Enabled then
                            entry.Billboard.Enabled = false
                        end
                    end

                    for genObj in pairs(genEspEntries) do
                        if not activeGenSet[genObj] then
                            destroyEspForGenerator(genObj)
                        end
                    end
                end
            end))

            local espPage = ctx.CreateTab("ESP", "◈", 2)

            ctx.AddSectionHeader(espPage, "ESP • In-Game & Spectate")

            ctx.AddToggle(espPage, "Aktifkan ESP", "Zero-stutter ESP • Aktif di game & spectate", false, function(state)
                espMasterEnabled = state
                if state then
                    scanWorkspaceObjectivesAsync(true)
                else
                    clearAllEsp()
                end
            end)

            ctx.AddToggle(espPage, "ESP Killer (Merah)", "Sorot tubuh & nama Killer berwarna merah", true, function(state)
                espKillerEnabled = state
            end)

            ctx.AddToggle(espPage, "ESP Player (Biru)", "Sorot tubuh & nama Player berwarna biru", true, function(state)
                espPlayerEnabled = state
            end)

            ctx.AddToggle(espPage, "ESP Generator (Kuning → Hijau)", "Kuning saat diperbaiki • Hijau saat 100% selesai", true, function(state)
                espGeneratorEnabled = state
                if state and espMasterEnabled and not hasCompletedInitialScan then
                    scanWorkspaceObjectivesAsync(false)
                elseif not state then
                    clearAllGeneratorEsp()
                end
            end)

            ctx.AddToggle(espPage, "ESP Tuas Gate (Ungu/Hijau)", "Hanya sorot tuas pembuka gate (tanpa gerbang/lobby)", true, function(state)
                espGateEnabled = state
                if state and espMasterEnabled and not hasCompletedInitialScan then
                    scanWorkspaceObjectivesAsync(false)
                elseif not state then
                    clearAllGateEsp()
                end
            end)

            ctx.AddToggle(espPage, "Label Nama & Jarak", "Tampilkan nama pemain & jarak objek", true, function(state)
                espShowTag = state
            end)

            ctx.AddSectionHeader(espPage, "Pengaturan Jarak & Diagnostik")

            ctx.AddToggle(espPage, "Batasi Jarak ESP", "ON: Ikuti slider jarak • OFF: Deteksi seluruh map", true, function(state)
                espDistanceLimitEnabled = state
            end)

            ctx.AddSlider(espPage, "Batas Jarak ESP", 50, 2500, 1000, "STUDS", function(val)
                espMaxDistance = val
            end)

            local diagBtn, diagSub
            diagBtn, diagSub = ctx.AddActionButton(espPage, "Scan Ulang & Cek Status", "Refresh objek map & cetak ke Console (F9)", "INSPECT", ctx.Theme.AccentDark, function()
                table.clear(roleCache)
                scanWorkspaceObjectivesAsync(true)
                local _, isSpectating = resolveObserverPosition()
                local summary = { isSpectating and "Spectate/Lobby" or "InGame" }
                for _, plr in ipairs(Players:GetPlayers()) do
                    local isK, reason = getPlayerRoleFast(plr)
                    local tName = plr.Team and plr.Team.Name or "NoTeam"
                    print(string.format("[Papma Keuh ESP] [%s] Team=%s | Role=%s (%s)", plr.Name, tName, isK and "KILLER" or "PLAYER", reason))
                    table.insert(summary, string.format("%s:%s", plr.Name, isK and "K" or "P"))
                end
                table.insert(summary, string.format("Gen:%d Tuas:%d", #cachedGenerators, #cachedGateLevers))
                if diagSub then
                    diagSub.Text = table.concat(summary, " • ")
                end
            end)
        end,
    },
}

local function detectGameProfile()
    local currentPlaceId = game.PlaceId
    local currentGameId = game.GameId

    for _, profile in ipairs(GAME_PROFILES) do
        if profile.GameId and profile.GameId ~= 0 and profile.GameId == currentGameId then
            return profile
        end
        if profile.PlaceIds then
            for _, pid in ipairs(profile.PlaceIds) do
                if pid == currentPlaceId then
                    return profile
                end
            end
        end
    end

    return nil
end

local isShuttingDown = false
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PapmaKeuhModern"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
protectAndMountGui(screenGui)

screenGui.AncestryChanged:Connect(function(_, newParent)
    if isShuttingDown then return end
    if newParent == nil or newParent == playerGui then
        task.defer(function()
            if isShuttingDown or not screenGui then return end
            local fallbackSafe = resolveSafeGuiParent()
            if fallbackSafe ~= playerGui and screenGui.Parent ~= fallbackSafe then
                pcall(function()
                    screenGui.Parent = fallbackSafe
                end)
            end
        end)
    end
end)

local activeConnections = {}
local function trackConnection(conn)
    table.insert(activeConnections, conn)
    return conn
end

local customCleanupCallbacks = {}
local function registerCustomCleanup(fn)
    if type(fn) == "function" then
        table.insert(customCleanupCallbacks, fn)
    end
end

local function cleanupAllConnections()
    for _, conn in ipairs(activeConnections) do
        if conn and conn.Connected then
            conn:Disconnect()
        end
    end
    table.clear(activeConnections)
end

local THEME = {
    BgMain      = Color3.fromRGB(12, 14, 19),
    BgSidebar   = Color3.fromRGB(16, 19, 26),
    BgCard      = Color3.fromRGB(20, 24, 33),
    BgInput     = Color3.fromRGB(26, 31, 42),
    Border      = Color3.fromRGB(38, 45, 60),
    Accent      = Color3.fromRGB(0, 210, 255),
    AccentDark  = Color3.fromRGB(0, 135, 175),
    TextPrimary = Color3.fromRGB(240, 244, 252),
    TextMuted   = Color3.fromRGB(132, 144, 166),
    SwitchOff   = Color3.fromRGB(45, 52, 68),
    Success     = Color3.fromRGB(45, 210, 125),
    Warning     = Color3.fromRGB(245, 175, 55),
    Danger      = Color3.fromRGB(220, 65, 75),
    DangerBg    = Color3.fromRGB(42, 20, 26),
}

-- ==========================================================
-- SMART POV CURSOR UNLOCK & FALLBACK POINTER
-- ==========================================================
local cursorOverrideActive = false
local savedMouseBehavior = UserInputService.MouseBehavior
local savedMouseIconEnabled = UserInputService.MouseIconEnabled

local cursorDot = Instance.new("Frame", screenGui)
cursorDot.Name = "PovFallbackCursor"
cursorDot.Size = UDim2.new(0, 8, 0, 8)
cursorDot.AnchorPoint = Vector2.new(0.5, 0.5)
cursorDot.BackgroundColor3 = THEME.Accent
cursorDot.BorderSizePixel = 0
cursorDot.Active = false
cursorDot.Visible = false
cursorDot.ZIndex = 100
Instance.new("UICorner", cursorDot).CornerRadius = UDim.new(1, 0)
local cursorDotStroke = Instance.new("UIStroke", cursorDot)
cursorDotStroke.Color = Color3.fromRGB(10, 14, 20)
cursorDotStroke.Thickness = 1.2

local function attachModalAnchor(parentFrame)
    local anchor = Instance.new("TextButton", parentFrame)
    anchor.Name = "ModalCursorAnchor"
    anchor.Size = UDim2.new(0, 0, 0, 0)
    anchor.BackgroundTransparency = 1
    anchor.Text = ""
    anchor.Active = false
    anchor.Selectable = false
    anchor.Modal = true
    return anchor
end

local function setCursorOverride(enable)
    if enable == cursorOverrideActive then return end
    cursorOverrideActive = enable

    if enable then
        savedMouseBehavior = UserInputService.MouseBehavior
        savedMouseIconEnabled = UserInputService.MouseIconEnabled
        pcall(function()
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end)
        local mPos = UserInputService:GetMouseLocation()
        cursorDot.Position = UDim2.fromOffset(mPos.X, mPos.Y)
        cursorDot.Visible = true
    else
        cursorDot.Visible = false
        pcall(function()
            UserInputService.MouseBehavior = savedMouseBehavior
            UserInputService.MouseIconEnabled = savedMouseIconEnabled
        end)
    end
end

trackConnection(RunService.RenderStepped:Connect(function()
    if not cursorOverrideActive then return end
    if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    end
    if not UserInputService.MouseIconEnabled then
        UserInputService.MouseIconEnabled = true
    end
    local mPos = UserInputService:GetMouseLocation()
    cursorDot.Position = UDim2.fromOffset(mPos.X, mPos.Y)
end))

local function enableSmoothDrag(frame, dragHandle)
    dragHandle = dragHandle or frame
    local dragging, dragInput, dragStart, startPos

    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    dragHandle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    trackConnection(UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))
end

-- ==========================================================
-- TAHAP 1: PASSWORD GATE
-- ==========================================================
local function awaitPasswordValidation()
    local authPassed = false
    local closedManually = false
    local attempts = 0
    local validPass = getValidPassword()

    local authFrame = Instance.new("Frame", screenGui)
    authFrame.Size = UDim2.new(0, 290, 0, 154)
    authFrame.Position = UDim2.new(0.5, -145, 0.5, -77)
    authFrame.BackgroundColor3 = THEME.BgMain
    authFrame.BorderSizePixel = 0
    Instance.new("UICorner", authFrame).CornerRadius = UDim.new(0, 11)
    attachModalAnchor(authFrame)

    setCursorOverride(true)

    local authScale = Instance.new("UIScale", authFrame)
    authScale.Scale = 0.94
    pcall(function()
        TweenService:Create(authScale, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Scale = 1
        }):Play()
    end)

    local authStroke = Instance.new("UIStroke", authFrame)
    authStroke.Color = THEME.Accent
    authStroke.Thickness = 1.2

    enableSmoothDrag(authFrame)

    local header = Instance.new("TextLabel", authFrame)
    header.Position = UDim2.new(0, 16, 0, 12)
    header.Size = UDim2.new(1, -46, 0, 18)
    header.BackgroundTransparency = 1
    header.Text = "PAPMA KEUH • ACCESS"
    header.TextColor3 = THEME.TextPrimary
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.Font = Enum.Font.GothamBlack
    header.TextSize = 11.5

    local closeBtn = Instance.new("TextButton", authFrame)
    closeBtn.Position = UDim2.new(1, -30, 0, 11)
    closeBtn.Size = UDim2.new(0, 20, 0, 20)
    closeBtn.BackgroundColor3 = THEME.BgCard
    closeBtn.Text = "X"
    closeBtn.TextColor3 = THEME.TextMuted
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 10
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 5)

    local desc = Instance.new("TextLabel", authFrame)
    desc.Position = UDim2.new(0, 16, 0, 32)
    desc.Size = UDim2.new(1, -32, 0, 14)
    desc.BackgroundTransparency = 1
    desc.Text = "Masukkan kode akses developer:"
    desc.TextColor3 = THEME.TextMuted
    desc.TextXAlignment = Enum.TextXAlignment.Left
    desc.Font = Enum.Font.Gotham
    desc.TextSize = 9.5

    local passBox = Instance.new("TextBox", authFrame)
    passBox.Position = UDim2.new(0, 16, 0, 54)
    passBox.Size = UDim2.new(1, -32, 0, 30)
    passBox.BackgroundColor3 = THEME.BgInput
    passBox.PlaceholderText = "Password..."
    passBox.Text = ""
    passBox.TextColor3 = THEME.TextPrimary
    passBox.Font = Enum.Font.GothamBold
    passBox.TextSize = 11
    passBox.ClearTextOnFocus = false
    Instance.new("UICorner", passBox).CornerRadius = UDim.new(0, 7)
    local boxStroke = Instance.new("UIStroke", passBox)
    boxStroke.Color = THEME.Border
    boxStroke.Thickness = 1

    local infoLbl = Instance.new("TextLabel", authFrame)
    infoLbl.Position = UDim2.new(0, 16, 0, 88)
    infoLbl.Size = UDim2.new(1, -32, 0, 14)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Text = ""
    infoLbl.TextColor3 = THEME.Danger
    infoLbl.TextXAlignment = Enum.TextXAlignment.Left
    infoLbl.Font = Enum.Font.GothamMedium
    infoLbl.TextSize = 9.5

    local verifyBtn = Instance.new("TextButton", authFrame)
    verifyBtn.Position = UDim2.new(0, 16, 0, 108)
    verifyBtn.Size = UDim2.new(1, -32, 0, 30)
    verifyBtn.BackgroundColor3 = THEME.Accent
    verifyBtn.Text = "MASUK"
    verifyBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    verifyBtn.Font = Enum.Font.GothamBlack
    verifyBtn.TextSize = 10.5
    Instance.new("UICorner", verifyBtn).CornerRadius = UDim.new(0, 7)

    closeBtn.MouseButton1Click:Connect(function()
        closedManually = true
    end)

    local checking = false
    local function checkPassword()
        if closedManually or authPassed or checking then return end
        local inputPass = passBox.Text:match("^%s*(.-)%s*$")
        if inputPass == "" then
            infoLbl.Text = "Password tidak boleh kosong!"
            return
        end

        if inputPass == validPass then
            checking = true
            verifyBtn.Active = false
            infoLbl.TextColor3 = THEME.Success
            infoLbl.Text = "Akses diterima..."
            boxStroke.Color = THEME.Success
            pcall(function()
                TweenService:Create(authScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
                    Scale = 0.90
                }):Play()
            end)
            task.wait(0.16)
            authPassed = true
        else
            attempts += 1
            passBox.Text = ""
            boxStroke.Color = THEME.Danger
            if attempts >= MAX_ATTEMPTS then
                checking = true
                infoLbl.Text = "Terlalu banyak percobaan salah!"
                verifyBtn.Active = false
                verifyBtn.BackgroundColor3 = THEME.SwitchOff
                task.wait(0.8)
                closedManually = true
            else
                infoLbl.Text = string.format("Password salah! Sisa: %d", MAX_ATTEMPTS - attempts)
            end
        end
    end

    verifyBtn.MouseButton1Click:Connect(checkPassword)
    passBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then checkPassword() end
    end)

    while not authPassed and not closedManually do
        task.wait(0.05)
    end

    if authFrame and authFrame.Parent then
        authFrame:Destroy()
    end

    if closedManually then
        isShuttingDown = true
        setCursorOverride(false)
        cleanupAllConnections()
        if screenGui and screenGui.Parent then
            screenGui:Destroy()
        end
        return false
    end

    return true
end

if not awaitPasswordValidation() then
    return
end

-- ==========================================================
-- TAHAP 2: DETEKSI GAME & LOADING GUI MINIMALIS
-- ==========================================================
local activeGameProfile = detectGameProfile()

local loaderFrame = Instance.new("Frame", screenGui)
loaderFrame.Size = UDim2.new(0, 270, 0, 88)
loaderFrame.Position = UDim2.new(0.5, -135, 0.5, -44)
loaderFrame.BackgroundColor3 = THEME.BgMain
loaderFrame.BorderSizePixel = 0
Instance.new("UICorner", loaderFrame).CornerRadius = UDim.new(0, 10)

local loaderScale = Instance.new("UIScale", loaderFrame)
loaderScale.Scale = 0.92
pcall(function()
    TweenService:Create(loaderScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Scale = 1
    }):Play()
end)

local loaderStroke = Instance.new("UIStroke", loaderFrame)
loaderStroke.Color = activeGameProfile and THEME.Success or THEME.Accent
loaderStroke.Thickness = 1.1

local titleLbl = Instance.new("TextLabel", loaderFrame)
titleLbl.Position = UDim2.new(0, 14, 0, 12)
titleLbl.Size = UDim2.new(1, -28, 0, 16)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "PAPMA KEUH • COLLAPS"
titleLbl.TextColor3 = THEME.TextPrimary
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextSize = 11

local subLbl = Instance.new("TextLabel", loaderFrame)
subLbl.Position = UDim2.new(0, 14, 0, 29)
subLbl.Size = UDim2.new(0.78, 0, 0, 14)
subLbl.BackgroundTransparency = 1
subLbl.Text = "Memeriksa game..."
subLbl.TextColor3 = THEME.TextMuted
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.TextTruncate = Enum.TextTruncate.AtEnd
subLbl.Font = Enum.Font.GothamMedium
subLbl.TextSize = 9.5

local statusLbl = Instance.new("TextLabel", loaderFrame)
statusLbl.Position = UDim2.new(0.78, 0, 0, 29)
statusLbl.Size = UDim2.new(0.22, -14, 0, 14)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "0%"
statusLbl.TextColor3 = THEME.Accent
statusLbl.TextXAlignment = Enum.TextXAlignment.Right
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 9.5

local barBg = Instance.new("Frame", loaderFrame)
barBg.Position = UDim2.new(0, 14, 0, 55)
barBg.Size = UDim2.new(1, -28, 0, 5)
barBg.BackgroundColor3 = THEME.BgInput
barBg.BorderSizePixel = 0
Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

local barFill = Instance.new("Frame", barBg)
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = activeGameProfile and THEME.Success or THEME.Accent
barFill.BorderSizePixel = 0
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

local detectStepText = activeGameProfile
    and ("Game cocok: " .. activeGameProfile.Name)
    or "Not Support • Memuat Basic Mode..."
local detectStepColor = activeGameProfile and THEME.Success or THEME.Warning

local steps = {
    { pct = 0.35, text = "Mendeteksi PlaceId & Universe...", color = THEME.TextMuted, waitTime = 0.16 },
    { pct = 0.80, text = detectStepText, color = detectStepColor, waitTime = 0.30 },
    { pct = 1.00, text = "Menyiapkan antarmuka...", color = THEME.TextMuted, waitTime = 0.16 },
}

for _, step in ipairs(steps) do
    subLbl.Text = step.text
    subLbl.TextColor3 = step.color
    statusLbl.Text = tostring(math.floor(step.pct * 100)) .. "%"
    pcall(function()
        TweenService:Create(barFill, TweenInfo.new(step.waitTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Size = UDim2.new(step.pct, 0, 1, 0)
        }):Play()
    end)
    task.wait(step.waitTime + 0.02)
end

pcall(function()
    TweenService:Create(loaderScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Scale = 0.90
    }):Play()
end)
task.wait(0.15)
if loaderFrame and loaderFrame.Parent then
    loaderFrame:Destroy()
end

-- ==========================================================
-- TAHAP 3: COMPACT MINIMALIST HUB (PAPMA KEUH v5.5)
-- ==========================================================
local floatingBtn = Instance.new("TextButton", screenGui)
floatingBtn.Position = UDim2.new(0, 16, 0, 58)
floatingBtn.Size = UDim2.new(0, 114, 0, 26)
floatingBtn.BackgroundColor3 = THEME.BgMain
floatingBtn.Text = "⚡ PAPMA KEUH"
floatingBtn.TextColor3 = THEME.Accent
floatingBtn.Font = Enum.Font.GothamBlack
floatingBtn.TextSize = 9.5
floatingBtn.Visible = false
Instance.new("UICorner", floatingBtn).CornerRadius = UDim.new(1, 0)
local floatStroke = Instance.new("UIStroke", floatingBtn)
floatStroke.Color = THEME.Accent
floatStroke.Thickness = 1
enableSmoothDrag(floatingBtn)

local mainFrame = Instance.new("Frame", screenGui)
mainFrame.Size = UDim2.new(0, 430, 0, 285)
mainFrame.Position = UDim2.new(0.5, -215, 0.5, -126)
mainFrame.BackgroundColor3 = THEME.BgMain
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 11)
attachModalAnchor(mainFrame)

setCursorOverride(true)

local mainStroke = Instance.new("UIStroke", mainFrame)
mainStroke.Color = THEME.Border
mainStroke.Thickness = 1

local mainScale = Instance.new("UIScale", mainFrame)
mainScale.Scale = 0.90

pcall(function()
    TweenService:Create(mainScale, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Scale = 1
    }):Play()
    TweenService:Create(mainFrame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, -215, 0.5, -142)
    }):Play()
end)

local headerBar = Instance.new("Frame", mainFrame)
headerBar.Size = UDim2.new(1, 0, 0, 34)
headerBar.BackgroundColor3 = THEME.BgSidebar
headerBar.BorderSizePixel = 0
enableSmoothDrag(mainFrame, headerBar)

local headerDivider = Instance.new("Frame", headerBar)
headerDivider.Position = UDim2.new(0, 0, 1, -1)
headerDivider.Size = UDim2.new(1, 0, 0, 1)
headerDivider.BackgroundColor3 = THEME.Border
headerDivider.BorderSizePixel = 0

local brandTitle = Instance.new("TextLabel", headerBar)
brandTitle.Position = UDim2.new(0, 12, 0, 0)
brandTitle.Size = UDim2.new(0, 102, 1, 0)
brandTitle.BackgroundTransparency = 1
brandTitle.Text = "⚡ PAPMA KEUH"
brandTitle.TextColor3 = THEME.TextPrimary
brandTitle.TextXAlignment = Enum.TextXAlignment.Left
brandTitle.Font = Enum.Font.GothamBlack
brandTitle.TextSize = 11.5

local modeBadge = Instance.new("TextLabel", headerBar)
modeBadge.Position = UDim2.new(0, 116, 0.5, -8)
modeBadge.Size = UDim2.new(0, 124, 0, 16)
modeBadge.BackgroundColor3 = THEME.BgCard
modeBadge.Text = activeGameProfile and string.upper(activeGameProfile.Name) or "BASIC MODE"
modeBadge.TextColor3 = activeGameProfile and THEME.Success or THEME.Warning
modeBadge.TextTruncate = Enum.TextTruncate.AtEnd
modeBadge.Font = Enum.Font.GothamBold
modeBadge.TextSize = 7.8
Instance.new("UICorner", modeBadge).CornerRadius = UDim.new(0, 4)
local badgeStroke = Instance.new("UIStroke", modeBadge)
badgeStroke.Color = activeGameProfile and THEME.Success or THEME.Warning
badgeStroke.Thickness = 0.7

local minBtn = Instance.new("TextButton", headerBar)
minBtn.Position = UDim2.new(1, -54, 0.5, -10)
minBtn.Size = UDim2.new(0, 20, 0, 20)
minBtn.BackgroundColor3 = THEME.BgCard
minBtn.Text = "-"
minBtn.TextColor3 = THEME.TextMuted
minBtn.Font = Enum.Font.GothamBlack
minBtn.TextSize = 11
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

local closeMainBtn = Instance.new("TextButton", headerBar)
closeMainBtn.Position = UDim2.new(1, -28, 0.5, -10)
closeMainBtn.Size = UDim2.new(0, 20, 0, 20)
closeMainBtn.BackgroundColor3 = THEME.DangerBg
closeMainBtn.Text = "X"
closeMainBtn.TextColor3 = THEME.Danger
closeMainBtn.Font = Enum.Font.GothamBlack
closeMainBtn.TextSize = 9.5
Instance.new("UICorner", closeMainBtn).CornerRadius = UDim.new(0, 5)
local closeStroke = Instance.new("UIStroke", closeMainBtn)
closeStroke.Color = THEME.Danger
closeStroke.Thickness = 0.8

local function toggleMainVisibility(show)
    if not mainFrame or not mainFrame.Parent then return end
    if show == nil then show = not mainFrame.Visible end
    mainFrame.Visible = show
    floatingBtn.Visible = not show
    setCursorOverride(show)
    if show then
        mainScale.Scale = 0.94
        pcall(function()
            TweenService:Create(mainScale, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
                Scale = 1
            }):Play()
        end)
    end
end

minBtn.MouseButton1Click:Connect(function()
    toggleMainVisibility(false)
end)

floatingBtn.MouseButton1Click:Connect(function()
    toggleMainVisibility(true)
end)

local sidebar = Instance.new("Frame", mainFrame)
sidebar.Position = UDim2.new(0, 0, 0, 34)
sidebar.Size = UDim2.new(0, 108, 1, -34)
sidebar.BackgroundColor3 = THEME.BgSidebar
sidebar.BorderSizePixel = 0

local sideDivider = Instance.new("Frame", sidebar)
sideDivider.Position = UDim2.new(1, -1, 0, 0)
sideDivider.Size = UDim2.new(0, 1, 1, 0)
sideDivider.BackgroundColor3 = THEME.Border
sideDivider.BorderSizePixel = 0

local tabListContainer = Instance.new("Frame", sidebar)
tabListContainer.Position = UDim2.new(0, 8, 0, 10)
tabListContainer.Size = UDim2.new(1, -16, 1, -50)
tabListContainer.BackgroundTransparency = 1

local tabLayout = Instance.new("UIListLayout", tabListContainer)
tabLayout.Padding = UDim.new(0, 4)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder

local sideFooter = Instance.new("TextLabel", sidebar)
sideFooter.Position = UDim2.new(0, 8, 1, -34)
sideFooter.Size = UDim2.new(1, -16, 0, 28)
sideFooter.BackgroundTransparency = 1
sideFooter.Text = "[RShift] Hide/Show\n[F] Stealth Fly"
sideFooter.TextColor3 = THEME.TextMuted
sideFooter.Font = Enum.Font.Gotham
sideFooter.TextSize = 8.5

local contentHolder = Instance.new("Frame", mainFrame)
contentHolder.Position = UDim2.new(0, 108, 0, 34)
contentHolder.Size = UDim2.new(1, -108, 1, -34)
contentHolder.BackgroundTransparency = 1

-- ==========================================================
-- UI COMPONENT BUILDERS
-- ==========================================================
local tabs = {}
local activeTabName = nil

local function createTab(name, icon, order)
    local tabBtn = Instance.new("TextButton", tabListContainer)
    tabBtn.LayoutOrder = order
    tabBtn.Size = UDim2.new(1, 0, 0, 28)
    tabBtn.BackgroundColor3 = THEME.BgCard
    tabBtn.BackgroundTransparency = 1
    tabBtn.Text = ""
    tabBtn.AutoButtonColor = false
    Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 6)

    local indicator = Instance.new("Frame", tabBtn)
    indicator.Position = UDim2.new(0, 0, 0.22, 0)
    indicator.Size = UDim2.new(0, 2.5, 0.56, 0)
    indicator.BackgroundColor3 = THEME.Accent
    indicator.BackgroundTransparency = 1
    indicator.BorderSizePixel = 0
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

    local lbl = Instance.new("TextLabel", tabBtn)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.Size = UDim2.new(1, -12, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = tostring(icon) .. "  " .. tostring(name)
    lbl.TextColor3 = THEME.TextMuted
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10.5

    local page = Instance.new("ScrollingFrame", contentHolder)
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 2
    page.ScrollBarImageColor3 = THEME.Accent
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Visible = false

    local pagePad = Instance.new("UIPadding", page)
    pagePad.PaddingTop = UDim.new(0, 10)
    pagePad.PaddingBottom = UDim.new(0, 12)
    pagePad.PaddingLeft = UDim.new(0, 11)
    pagePad.PaddingRight = UDim.new(0, 11)

    local pageLayout = Instance.new("UIListLayout", page)
    pageLayout.Padding = UDim.new(0, 6)
    pageLayout.SortOrder = Enum.SortOrder.LayoutOrder

    tabs[name] = {
        btn = tabBtn,
        indicator = indicator,
        lbl = lbl,
        page = page,
    }

    local function selectThisTab()
        if activeTabName == name then return end
        activeTabName = name
        for tName, tData in pairs(tabs) do
            local isSelected = (tName == name)
            tData.page.Visible = isSelected
            pcall(function()
                TweenService:Create(tData.btn, TweenInfo.new(0.16), {
                    BackgroundTransparency = isSelected and 0 or 1
                }):Play()
                TweenService:Create(tData.indicator, TweenInfo.new(0.16), {
                    BackgroundTransparency = isSelected and 0 or 1
                }):Play()
                TweenService:Create(tData.lbl, TweenInfo.new(0.16), {
                    TextColor3 = isSelected and THEME.TextPrimary or THEME.TextMuted
                }):Play()
            end)
        end
    end

    tabBtn.MouseButton1Click:Connect(selectThisTab)
    return page, selectThisTab
end

local function removeTab(name)
    local tData = tabs[name]
    if not tData then return end
    if tData.btn and tData.btn.Parent then tData.btn:Destroy() end
    if tData.page and tData.page.Parent then tData.page:Destroy() end
    tabs[name] = nil
    if activeTabName == name then
        activeTabName = nil
    end
end

local function addSectionHeader(parent, text)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(1, 0, 0, 14)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(text)
    lbl.TextColor3 = THEME.Accent
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamBlack
    lbl.TextSize = 8.5
    return lbl
end

local function addInfoBanner(parent, text, borderColor, textColor)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 34)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = borderColor or THEME.Border
    stroke.Thickness = 0.8

    local lbl = Instance.new("TextLabel", card)
    lbl.Position = UDim2.new(0, 10, 0, 3)
    lbl.Size = UDim2.new(1, -20, 1, -6)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = textColor or THEME.TextMuted
    lbl.TextWrapped = true
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 9.5
    return card, lbl
end

local function addToggle(parent, title, subtitle, defaultState, callback)
    local state = defaultState or false

    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 38)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 0.8

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 10, 0, 5)
    titleLbl.Size = UDim2.new(1, -56, 0, 14)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 10.5

    local subLbl = Instance.new("TextLabel", card)
    subLbl.Position = UDim2.new(0, 10, 0, 20)
    subLbl.Size = UDim2.new(1, -56, 0, 13)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = subtitle
    subLbl.TextColor3 = THEME.TextMuted
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.Font = Enum.Font.Gotham
    subLbl.TextSize = 8.8

    local switchBg = Instance.new("TextButton", card)
    switchBg.Position = UDim2.new(1, -44, 0.5, -8.5)
    switchBg.Size = UDim2.new(0, 34, 0, 17)
    switchBg.BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff
    switchBg.Text = ""
    switchBg.AutoButtonColor = false
    Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", switchBg)
    knob.Size = UDim2.new(0, 13, 0, 13)
    knob.Position = state and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function setState(newState, silent)
        state = newState
        pcall(function()
            TweenService:Create(switchBg, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
                BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff
            }):Play()
            TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
                Position = state and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
            }):Play()
        end)
        if not silent and callback then
            callback(state)
        end
    end

    switchBg.MouseButton1Click:Connect(function()
        setState(not state, false)
    end)

    return {
        Set = setState,
        Get = function() return state end
    }
end

local function addSlider(parent, title, minVal, maxVal, defaultVal, unit, callback)
    local currentVal = math.clamp(defaultVal, minVal, maxVal)

    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 44)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 0.8

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 10, 0, 6)
    titleLbl.Size = UDim2.new(0.65, 0, 0, 14)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 10.5

    local valLbl = Instance.new("TextLabel", card)
    valLbl.Position = UDim2.new(0.65, 0, 0, 6)
    valLbl.Size = UDim2.new(0.35, -10, 0, 14)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(currentVal) .. " " .. (unit or "")
    valLbl.TextColor3 = THEME.Accent
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.Font = Enum.Font.GothamBlack
    valLbl.TextSize = 9.5

    local track = Instance.new("TextButton", card)
    track.Position = UDim2.new(0, 10, 0, 28)
    track.Size = UDim2.new(1, -20, 0, 5)
    track.BackgroundColor3 = THEME.BgInput
    track.Text = ""
    track.AutoButtonColor = false
    Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

    local initPct = (currentVal - minVal) / math.max(1, (maxVal - minVal))
    local fill = Instance.new("Frame", track)
    fill.Size = UDim2.new(initPct, 0, 1, 0)
    fill.BackgroundColor3 = THEME.Accent
    fill.BorderSizePixel = 0
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local dot = Instance.new("Frame", fill)
    dot.Size = UDim2.new(0, 10, 0, 10)
    dot.Position = UDim2.new(1, -5, 0.5, -5)
    dot.BackgroundColor3 = Color3.new(1, 1, 1)
    dot.BorderSizePixel = 0
    Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

    local sliding = false
    local function updateFromInput(inputPosX)
        local trackWidth = track.AbsoluteSize.X
        if trackWidth <= 0 then return end
        local pct = math.clamp((inputPosX - track.AbsolutePosition.X) / trackWidth, 0, 1)
        currentVal = math.floor(minVal + (maxVal - minVal) * pct + 0.5)
        fill.Size = UDim2.new(pct, 0, 1, 0)
        valLbl.Text = tostring(currentVal) .. " " .. (unit or "")
        if callback then callback(currentVal) end
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sliding = true
            updateFromInput(input.Position.X)
        end
    end)

    trackConnection(UserInputService.InputChanged:Connect(function(input)
        if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromInput(input.Position.X)
        end
    end))

    trackConnection(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            sliding = false
        end
    end))

    return {
        Get = function() return currentVal end
    }
end

local function addActionButton(parent, title, subtitle, btnLabel, btnColor, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 38)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 0.8

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 10, 0, 5)
    titleLbl.Size = UDim2.new(1, -86, 0, 14)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 10.5

    local subLbl = Instance.new("TextLabel", card)
    subLbl.Position = UDim2.new(0, 10, 0, 20)
    subLbl.Size = UDim2.new(1, -86, 0, 13)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = subtitle
    subLbl.TextColor3 = THEME.TextMuted
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.Font = Enum.Font.Gotham
    subLbl.TextSize = 8.8

    local btn = Instance.new("TextButton", card)
    btn.Position = UDim2.new(1, -72, 0.5, -10.5)
    btn.Size = UDim2.new(0, 62, 0, 21)
    btn.BackgroundColor3 = btnColor or THEME.Accent
    btn.Text = btnLabel
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBlack
    btn.TextSize = 9.5
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

    btn.MouseButton1Click:Connect(function()
        if callback then callback() end
    end)

    return btn, subLbl
end

-- ==========================================================
-- PEMBUATAN KATEGORI SIDEBAR UTAMA (IKON BMP TUNGGAL ANTI-CRASH)
-- ==========================================================
local playerPage, selectPlayerTab = createTab("Player", "👤", 1)
local settingsPage = createTab("Settings", "⚙", 3)
local infoPage = createTab("Info", "ℹ", 4)

selectPlayerTab()

if activeGameProfile then
    addInfoBanner(
        playerPage,
        string.format("✓ Game Terdeteksi: %s (Profile Aktif v5.5)", activeGameProfile.Name),
        THEME.Success,
        THEME.Success
    )
else
    addInfoBanner(
        playerPage,
        "Not Support — Menampilkan tampilan & fitur Basic Mode.",
        THEME.Warning,
        THEME.Warning
    )
end

-- ==========================================================
-- VARIABEL KONTROL BASIC MODE
-- ==========================================================
local speedEnabled = false
local safeSpeedLimitEnabled = true
local customWalkSpeed = 21.5
local flyEnabled = false
local flySpeed = 48
local flyRenderConn = nil
local flySteppedConn = nil
local flyHeartbeatConn = nil
local flyToggleObj = nil
local groundPulseEnabled = (activeGameProfile and activeGameProfile.DefaultGroundPulse) or false
local isPulsingGround = false
local lastPulseTime = 0
local flyPos = nil
local flyLook = Vector3.new(0, 0, -1)
local selectedTargetPlayer = nil
local infJumpEnabled = false
local antiAfkEnabled = false

local customFlyToggleHandler = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function stopFlying()
    local wasFlying = flyEnabled
    local savedPos = flyPos
    local savedLook = flyLook

    flyEnabled = false
    isPulsingGround = false
    flyPos = nil

    if flyRenderConn then flyRenderConn:Disconnect(); flyRenderConn = nil end
    if flySteppedConn then flySteppedConn:Disconnect(); flySteppedConn = nil end
    if flyHeartbeatConn then flyHeartbeatConn:Disconnect(); flyHeartbeatConn = nil end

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
        end

        if wasFlying and root and root.Parent then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero

            if hum and hum.Health > 0 then
                local checkOrigin = savedPos or root.Position
                local standOffset = hum.HipHeight + (root.Size.Y * 0.5)
                rayParams.FilterDescendantsInstances = { char }
                local floorRay = workspace:Raycast(checkOrigin + Vector3.new(0, 1, 0), Vector3.new(0, -(standOffset + 2.5), 0), rayParams)

                if floorRay then
                    local cleanY = floorRay.Position.Y + standOffset + 0.05
                    local finalPos = Vector3.new(checkOrigin.X, math.max(checkOrigin.Y, cleanY), checkOrigin.Z)
                    root.CFrame = CFrame.lookAt(finalPos, finalPos + savedLook)
                    hum:ChangeState(Enum.HumanoidStateType.Running)
                else
                    hum:ChangeState(Enum.HumanoidStateType.Freefall)
                end

                task.defer(function()
                    if not flyEnabled and hum and hum.Parent and hum.Health > 0 then
                        local st = hum:GetState()
                        if st == Enum.HumanoidStateType.Climbing or st == Enum.HumanoidStateType.GettingUp then
                            hum:ChangeState(floorRay and Enum.HumanoidStateType.Running or Enum.HumanoidStateType.Freefall)
                        end
                    end
                end)
            end
        end
    end
end

local function startFlying()
    stopFlying()
    local char = player.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return end

    flyEnabled = true
    lastPulseTime = tick()
    flyPos = root.Position

    local initLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
    flyLook = (initLook.Magnitude > 0.001) and initLook.Unit or Vector3.new(0, 0, -1)

    hum.AutoRotate = false
    hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    hum:ChangeState(Enum.HumanoidStateType.Climbing)

    flyRenderConn = RunService.RenderStepped:Connect(function(dt)
        if not flyEnabled or not root or not root.Parent or not hum or hum.Health <= 0 then
            stopFlying()
            if flyToggleObj then flyToggleObj.Set(false, true) end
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

            if moveDir.Magnitude > 0 then
                flyPos += moveDir.Unit * flySpeed * dt
            end

            local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
            if flatLook.Magnitude > 0.001 then
                flyLook = flatLook.Unit
            end
        end

        if groundPulseEnabled and not isPulsingGround and (tick() - lastPulseTime >= 1.3) then
            lastPulseTime = tick()
            rayParams.FilterDescendantsInstances = { char }
            local rayResult = workspace:Raycast(flyPos, Vector3.new(0, -1000, 0), rayParams)
            if rayResult and rayResult.Distance > 6 then
                isPulsingGround = true
                task.spawn(function()
                    if flyEnabled and root and root.Parent and flyPos then
                        local groundPos = rayResult.Position + Vector3.new(0, 3.0, 0)
                        root.CFrame = CFrame.lookAt(groundPos, groundPos + flyLook)
                        root.AssemblyLinearVelocity = Vector3.new(0, -1, 0)
                        task.wait(0.05)
                    end
                    isPulsingGround = false
                end)
            end
        end

        if not isPulsingGround then
            root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end)

    flySteppedConn = RunService.Stepped:Connect(function(_, stepDt)
        if not flyEnabled or isPulsingGround or not flyPos or not root or not root.Parent then return end
        root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
        root.AssemblyLinearVelocity = Vector3.new(0, workspace.Gravity * stepDt * 0.5, 0)
        root.AssemblyAngularVelocity = Vector3.zero
    end)

    flyHeartbeatConn = RunService.Heartbeat:Connect(function()
        if not flyEnabled or isPulsingGround or not flyPos or not root or not root.Parent then return end
        root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function toggleFlyMode()
    if customFlyToggleHandler then
        customFlyToggleHandler()
        return
    end
    if flyEnabled then
        stopFlying()
        if flyToggleObj then flyToggleObj.Set(false, true) end
    else
        startFlying()
        if flyToggleObj then flyToggleObj.Set(flyEnabled, true) end
    end
end

-- ==========================================================
-- EKSEKUSI MODUL KHUSUS GAME (JIKA GAME TERDETEKSI)
-- ==========================================================
if activeGameProfile and type(activeGameProfile.BuildCustomFeatures) == "function" then
    local customContext = {
        Profile = activeGameProfile,
        Player = player,
        Theme = THEME,
        PlayerPage = playerPage,
        SettingsPage = settingsPage,
        InfoPage = infoPage,
        CreateTab = createTab,
        RemoveTab = removeTab,
        AddSectionHeader = addSectionHeader,
        AddInfoBanner = addInfoBanner,
        AddToggle = addToggle,
        AddSlider = addSlider,
        AddActionButton = addActionButton,
        TrackConnection = trackConnection,
        RegisterCleanup = registerCustomCleanup,
        SetCustomFlyToggle = function(fn)
            customFlyToggleHandler = fn
        end,
    }
    local ok, err = pcall(activeGameProfile.BuildCustomFeatures, customContext)
    if not ok then
        warn("[Papma Keuh Profile Error]:", err)
    end
end

-- ==========================================================
-- 1. FITUR BASIC: PLAYER (ANTI-RUBBERBAND SMOOTH VELOCITY)
-- ==========================================================
local shouldLoadBasic = (not activeGameProfile) or (activeGameProfile.IncludeBasic ~= false)

if shouldLoadBasic then
    addSectionHeader(playerPage, "Kecepatan & Gerak (Anti-Rubberband)")

    trackConnection(RunService.Heartbeat:Connect(function()
        if not speedEnabled or flyEnabled then return end
        local char = player.Character
        if not char then return end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then return end
        if hum.SeatPart ~= nil then return end

        local state = hum:GetState()
        if state == Enum.HumanoidStateType.Climbing
            or state == Enum.HumanoidStateType.Swimming
            or state == Enum.HumanoidStateType.Seated
            or state == Enum.HumanoidStateType.Dead then
            return
        end

        local moveDir = hum.MoveDirection
        if moveDir.Magnitude <= 0.05 then return end

        local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
        if flatMove.Magnitude <= 0.001 then return end
        local unitDir = flatMove.Unit

        local targetSpd = safeSpeedLimitEnabled and math.min(customWalkSpeed, 22.5) or customWalkSpeed
        local currentVel = root.AssemblyLinearVelocity
        local horizontalVel = Vector3.new(currentVel.X, 0, currentVel.Z)

        local desiredVel = unitDir * targetSpd
        local blended = horizontalVel:Lerp(desiredVel, 0.35)
        root.AssemblyLinearVelocity = Vector3.new(blended.X, currentVel.Y, blended.Z)
    end))

    addToggle(playerPage, "Server Safe Limiter (≤22.5)", "Batas kecepatan optimal agar tidak ditarik mundur", true, function(state)
        safeSpeedLimitEnabled = state
    end)

    addToggle(playerPage, "Speed Boost (Physics Smooth)", "Lari mulus terintegrasi fisika tanpa lari di tempat", false, function(state)
        speedEnabled = state
    end)

    addSlider(playerPage, "Kecepatan Lari (Optimal 22)", 16, 65, 22, "WS", function(val)
        customWalkSpeed = val
    end)

    addSectionHeader(playerPage, "Stealth Fly & Server Bypass")

    flyToggleObj = addToggle(playerPage, "Stealth Fly [F]", "Hover stabil & mendarat mulus • WASD/Space/Ctrl", false, function(state)
        if state then
            startFlying()
            if not flyEnabled and flyToggleObj then
                flyToggleObj.Set(false, true)
            end
        else
            stopFlying()
        end
    end)

    addToggle(playerPage, "Ground-Pulse Reset", "Sentuh tanah otomatis tiap 1.3s agar tidak di-kick server", groundPulseEnabled, function(state)
        groundPulseEnabled = state
    end)

    addSlider(playerPage, "Kecepatan Terbang", 16, 150, 48, "SPD", function(val)
        flySpeed = val
    end)

    addSectionHeader(playerPage, "Teleportasi Pemain")

    local tpStatusToken = 0

    local tpCard = Instance.new("Frame", playerPage)
    tpCard.Size = UDim2.new(1, 0, 0, 38)
    tpCard.BackgroundColor3 = THEME.BgCard
    tpCard.BorderSizePixel = 0
    Instance.new("UICorner", tpCard).CornerRadius = UDim.new(0, 7)
    local tpCardStroke = Instance.new("UIStroke", tpCard)
    tpCardStroke.Color = THEME.Border
    tpCardStroke.Thickness = 0.8

    local tpTitle = Instance.new("TextLabel", tpCard)
    tpTitle.Position = UDim2.new(0, 10, 0, 5)
    tpTitle.Size = UDim2.new(1, -144, 0, 14)
    tpTitle.BackgroundTransparency = 1
    tpTitle.Text = "Teleport ke Player"
    tpTitle.TextColor3 = THEME.TextPrimary
    tpTitle.TextXAlignment = Enum.TextXAlignment.Left
    tpTitle.TextTruncate = Enum.TextTruncate.AtEnd
    tpTitle.Font = Enum.Font.GothamBold
    tpTitle.TextSize = 10.5

    local tpSub = Instance.new("TextLabel", tpCard)
    tpSub.Position = UDim2.new(0, 10, 0, 20)
    tpSub.Size = UDim2.new(1, -144, 0, 13)
    tpSub.BackgroundTransparency = 1
    tpSub.Text = "Target: Belum dipilih"
    tpSub.TextColor3 = THEME.TextMuted
    tpSub.TextXAlignment = Enum.TextXAlignment.Left
    tpSub.TextTruncate = Enum.TextTruncate.AtEnd
    tpSub.Font = Enum.Font.Gotham
    tpSub.TextSize = 8.8

    local selectTargetBtn = Instance.new("TextButton", tpCard)
    selectTargetBtn.Position = UDim2.new(1, -128, 0.5, -10.5)
    selectTargetBtn.Size = UDim2.new(0, 62, 0, 21)
    selectTargetBtn.BackgroundColor3 = THEME.BgInput
    selectTargetBtn.Text = "PILIH ▾"
    selectTargetBtn.TextColor3 = THEME.TextPrimary
    selectTargetBtn.Font = Enum.Font.GothamBold
    selectTargetBtn.TextSize = 9
    Instance.new("UICorner", selectTargetBtn).CornerRadius = UDim.new(0, 5)
    local selectTargetStroke = Instance.new("UIStroke", selectTargetBtn)
    selectTargetStroke.Color = THEME.Border
    selectTargetStroke.Thickness = 0.8

    local tpExecBtn = Instance.new("TextButton", tpCard)
    tpExecBtn.Position = UDim2.new(1, -60, 0.5, -10.5)
    tpExecBtn.Size = UDim2.new(0, 50, 0, 21)
    tpExecBtn.BackgroundColor3 = THEME.Accent
    tpExecBtn.Text = "TP"
    tpExecBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    tpExecBtn.Font = Enum.Font.GothamBlack
    tpExecBtn.TextSize = 9.5
    Instance.new("UICorner", tpExecBtn).CornerRadius = UDim.new(0, 5)

    local tpDropdown = Instance.new("Frame", playerPage)
    tpDropdown.Size = UDim2.new(1, 0, 0, 126)
    tpDropdown.BackgroundColor3 = THEME.BgCard
    tpDropdown.BorderSizePixel = 0
    tpDropdown.Visible = false
    Instance.new("UICorner", tpDropdown).CornerRadius = UDim.new(0, 7)
    local tpDropStroke = Instance.new("UIStroke", tpDropdown)
    tpDropStroke.Color = THEME.AccentDark
    tpDropStroke.Thickness = 0.8

    local tpSearchBox = Instance.new("TextBox", tpDropdown)
    tpSearchBox.Position = UDim2.new(0, 8, 0, 7)
    tpSearchBox.Size = UDim2.new(1, -16, 0, 22)
    tpSearchBox.BackgroundColor3 = THEME.BgInput
    tpSearchBox.PlaceholderText = "Cari nama / @username..."
    tpSearchBox.Text = ""
    tpSearchBox.TextColor3 = THEME.TextPrimary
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
    tpScroll.ScrollBarImageColor3 = THEME.Accent
    tpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    tpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

    local tpListLayout = Instance.new("UIListLayout", tpScroll)
    tpListLayout.Padding = UDim.new(0, 3)
    tpListLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local function getTargetDefaultLabel()
        if selectedTargetPlayer and selectedTargetPlayer.Parent == Players then
            return string.format("Target: %s (@%s)", selectedTargetPlayer.DisplayName, selectedTargetPlayer.Name)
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
                tpSub.TextColor3 = THEME.TextMuted
                tpSub.Text = getTargetDefaultLabel()
            end
        end)
    end

    local function refreshPlayerDropdown()
        for _, child in ipairs(tpScroll:GetChildren()) do
            if child:IsA("TextButton") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end

        local query = tpSearchBox.Text:match("^%s*(.-)%s*$"):lower()
        local count = 0

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                local disp = plr.DisplayName
                local uname = plr.Name
                if query == "" or disp:lower():find(query, 1, true) or uname:lower():find(query, 1, true) then
                    count += 1
                    local isSelected = (selectedTargetPlayer == plr)

                    local itemBtn = Instance.new("TextButton", tpScroll)
                    itemBtn.LayoutOrder = count
                    itemBtn.Size = UDim2.new(1, -4, 0, 22)
                    itemBtn.BackgroundColor3 = isSelected and THEME.AccentDark or THEME.BgInput
                    itemBtn.Text = string.format("  %s (@%s)", disp, uname)
                    itemBtn.TextColor3 = isSelected and Color3.new(1, 1, 1) or THEME.TextPrimary
                    itemBtn.TextXAlignment = Enum.TextXAlignment.Left
                    itemBtn.TextTruncate = Enum.TextTruncate.AtEnd
                    itemBtn.Font = isSelected and Enum.Font.GothamBold or Enum.Font.GothamMedium
                    itemBtn.TextSize = 9.2
                    Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)

                    itemBtn.MouseButton1Click:Connect(function()
                        selectedTargetPlayer = plr
                        tpStatusToken += 1
                        tpSub.TextColor3 = THEME.TextMuted
                        tpSub.Text = getTargetDefaultLabel()
                        tpDropdown.Visible = false
                        selectTargetBtn.Text = "PILIH ▾"
                    end)
                end
            end
        end

        if count == 0 then
            local emptyLbl = Instance.new("TextLabel", tpScroll)
            emptyLbl.Size = UDim2.new(1, 0, 0, 24)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "Tidak ada pemain lain ditemukan"
            emptyLbl.TextColor3 = THEME.TextMuted
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 9
        end
    end

    selectTargetBtn.MouseButton1Click:Connect(function()
        local nextState = not tpDropdown.Visible
        tpDropdown.Visible = nextState
        selectTargetBtn.Text = nextState and "TUTUP ▴" or "PILIH ▾"
        if nextState then
            refreshPlayerDropdown()
        end
    end)

    tpSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        if tpDropdown.Visible then
            refreshPlayerDropdown()
        end
    end)

    trackConnection(Players.PlayerAdded:Connect(function()
        if tpDropdown.Visible then
            refreshPlayerDropdown()
        end
    end))

    trackConnection(Players.PlayerRemoving:Connect(function(leavingPlr)
        if selectedTargetPlayer == leavingPlr then
            selectedTargetPlayer = nil
            showTpFeedback("Target keluar dari server", THEME.Danger)
        end
        if tpDropdown.Visible then
            refreshPlayerDropdown()
        end
    end))

    tpExecBtn.MouseButton1Click:Connect(function()
        if not selectedTargetPlayer or selectedTargetPlayer.Parent ~= Players then
            tpDropdown.Visible = true
            selectTargetBtn.Text = "TUTUP ▴"
            refreshPlayerDropdown()
            showTpFeedback("Pilih pemain tujuan dulu!", THEME.Accent)
            return
        end

        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            showTpFeedback("Karakter kamu belum siap!", THEME.Danger)
            return
        end

        local targetChar = selectedTargetPlayer.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
        if not targetRoot or not targetHum or targetHum.Health <= 0 then
            showTpFeedback("Target belum spawn / mati!", THEME.Danger)
            return
        end

        if hum.Sit then
            hum.Sit = false
        end

        local destCFrame = targetRoot.CFrame * CFrame.new(0, 1.5, 3)
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = destCFrame

        if flyEnabled then
            flyPos = destCFrame.Position
        end

        showTpFeedback("Berhasil TP ke @" .. selectedTargetPlayer.Name, THEME.Success)
    end)

    addSectionHeader(playerPage, "Utilitas Karakter")

    addToggle(playerPage, "Infinite Jump", "Lompat tanpa batas di udara", false, function(state)
        infJumpEnabled = state
    end)

    trackConnection(UserInputService.JumpRequest:Connect(function()
        if infJumpEnabled and player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end
    end))
end

-- ==========================================================
-- KONEKSI GLOBAL KARAKTER, NOCLIP & HOTKEYS
-- ==========================================================
trackConnection(player.CharacterAdded:Connect(function()
    stopFlying()
    if flyToggleObj then
        flyToggleObj.Set(false, true)
    end
end))

local noclipConn = nil
local originalCollide = {}

local function disableNoclipAndRestore()
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
    end
    for part, wasCollidable in pairs(originalCollide) do
        if part and part.Parent and part:IsA("BasePart") then
            part.CanCollide = wasCollidable
        end
    end
    table.clear(originalCollide)
    if player.Character then
        local root = player.Character:FindFirstChild("HumanoidRootPart")
        if root then root.CanCollide = true end
    end
end

if shouldLoadBasic then
    addToggle(playerPage, "Noclip", "Tembus tembok & rintangan map", false, function(state)
        if state then
            if not noclipConn then
                noclipConn = RunService.Stepped:Connect(function()
                    if player.Character then
                        for _, part in ipairs(player.Character:GetDescendants()) do
                            if part:IsA("BasePart") and part.CanCollide then
                                originalCollide[part] = true
                                part.CanCollide = false
                            end
                        end
                    end
                end)
            end
        else
            disableNoclipAndRestore()
        end
    end)

    addActionButton(playerPage, "Reset Karakter", "Respawn instan jika tersangkut", "RESPAWN", THEME.Danger, function()
        stopFlying()
        if flyToggleObj then flyToggleObj.Set(false, true) end
        local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.Health = 0 end
    end)
end

trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if UserInputService:GetFocusedTextBox() ~= nil then return end

    if input.KeyCode == Enum.KeyCode.RightShift then
        toggleMainVisibility()
    elseif input.KeyCode == Enum.KeyCode.F then
        toggleFlyMode()
    end
end))

-- ----------------------------------------------------------
-- 2. KATEGORI: SETTINGS
-- ----------------------------------------------------------
addSectionHeader(settingsPage, "Utilitas Sistem")

addToggle(settingsPage, "Anti-AFK", "Cegah kick otomatis saat diam", false, function(state)
    antiAfkEnabled = state
end)

trackConnection(player.Idled:Connect(function()
    if antiAfkEnabled then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

local function shutdownAndCleanup()
    isShuttingDown = true
    speedEnabled = false
    infJumpEnabled = false
    antiAfkEnabled = false
    groundPulseEnabled = false
    selectedTargetPlayer = nil

    for _, fn in ipairs(customCleanupCallbacks) do
        pcall(fn)
    end
    table.clear(customCleanupCallbacks)

    setCursorOverride(false)
    stopFlying()
    disableNoclipAndRestore()

    local char = player.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = 16
            hum.PlatformStand = false
            hum.AutoRotate = true
            hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
        end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end

    cleanupAllConnections()

    if screenGui and screenGui.Parent then
        screenGui:Destroy()
    end
end

-- ==========================================================
-- DIALOG KONFIRMASI PENUTUPAN SKRIP (SAAT KLIK X)
-- ==========================================================
local confirmBackdrop = Instance.new("TextButton", mainFrame)
confirmBackdrop.Size = UDim2.new(1, 0, 1, 0)
confirmBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
confirmBackdrop.BackgroundTransparency = 0.25
confirmBackdrop.Text = ""
confirmBackdrop.AutoButtonColor = false
confirmBackdrop.Visible = false
confirmBackdrop.ZIndex = 50

local confirmModal = Instance.new("Frame", confirmBackdrop)
confirmModal.Size = UDim2.new(0, 276, 0, 136)
confirmModal.Position = UDim2.new(0.5, -138, 0.5, -68)
confirmModal.BackgroundColor3 = THEME.BgSidebar
confirmModal.BorderSizePixel = 0
confirmModal.ZIndex = 51
Instance.new("UICorner", confirmModal).CornerRadius = UDim.new(0, 10)

local modalScale = Instance.new("UIScale", confirmModal)
modalScale.Scale = 1

local modalStroke = Instance.new("UIStroke", confirmModal)
modalStroke.Color = THEME.Danger
modalStroke.Thickness = 1.2

local modalTitle = Instance.new("TextLabel", confirmModal)
modalTitle.Position = UDim2.new(0, 14, 0, 12)
modalTitle.Size = UDim2.new(1, -28, 0, 18)
modalTitle.BackgroundTransparency = 1
modalTitle.Text = "Tutup & Matikan Skrip?"
modalTitle.TextColor3 = THEME.TextPrimary
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextSize = 11.5
modalTitle.ZIndex = 52

local modalDesc = Instance.new("TextLabel", confirmModal)
modalDesc.Position = UDim2.new(0, 14, 0, 34)
modalDesc.Size = UDim2.new(1, -28, 0, 48)
modalDesc.BackgroundTransparency = 1
modalDesc.Text = "Apakah kamu yakin ingin menutup Papma Keuh? Semua efek aktif (Speed, Fly, Noclip, Auto Parry, ESP, dll.) akan otomatis dimatikan dan kembali normal."
modalDesc.TextColor3 = THEME.TextMuted
modalDesc.TextWrapped = true
modalDesc.TextXAlignment = Enum.TextXAlignment.Left
modalDesc.TextYAlignment = Enum.TextYAlignment.Top
modalDesc.Font = Enum.Font.Gotham
modalDesc.TextSize = 9.5
modalDesc.ZIndex = 52

local cancelCloseBtn = Instance.new("TextButton", confirmModal)
cancelCloseBtn.Position = UDim2.new(0, 14, 1, -38)
cancelCloseBtn.Size = UDim2.new(0.5, -18, 0, 26)
cancelCloseBtn.BackgroundColor3 = THEME.BgCard
cancelCloseBtn.Text = "Batal"
cancelCloseBtn.TextColor3 = THEME.TextPrimary
cancelCloseBtn.Font = Enum.Font.GothamBold
cancelCloseBtn.TextSize = 10
cancelCloseBtn.ZIndex = 52
Instance.new("UICorner", cancelCloseBtn).CornerRadius = UDim.new(0, 6)
local cancelStroke = Instance.new("UIStroke", cancelCloseBtn)
cancelStroke.Color = THEME.Border
cancelStroke.Thickness = 0.8

local confirmCloseBtn = Instance.new("TextButton", confirmModal)
confirmCloseBtn.Position = UDim2.new(0.5, 4, 1, -38)
confirmCloseBtn.Size = UDim2.new(0.5, -18, 0, 26)
confirmCloseBtn.BackgroundColor3 = THEME.Danger
confirmCloseBtn.Text = "Ya, Tutup"
confirmCloseBtn.TextColor3 = Color3.new(1, 1, 1)
confirmCloseBtn.Font = Enum.Font.GothamBlack
confirmCloseBtn.TextSize = 10
confirmCloseBtn.ZIndex = 52
Instance.new("UICorner", confirmCloseBtn).CornerRadius = UDim.new(0, 6)

local function openConfirmDialog()
    confirmBackdrop.Visible = true
    modalScale.Scale = 0.92
    pcall(function()
        TweenService:Create(modalScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Scale = 1
        }):Play()
    end)
end

closeMainBtn.MouseButton1Click:Connect(openConfirmDialog)

cancelCloseBtn.MouseButton1Click:Connect(function()
    confirmBackdrop.Visible = false
end)

confirmCloseBtn.MouseButton1Click:Connect(function()
    shutdownAndCleanup()
end)

addActionButton(settingsPage, "Tutup Permanen", "Matikan semua efek & hapus GUI", "UNLOAD", THEME.Danger, openConfirmDialog)

-- ----------------------------------------------------------
-- 3. KATEGORI: INFO
-- ----------------------------------------------------------
addSectionHeader(infoPage, "Tentang")
addInfoBanner(infoPage, "⚡ Papma Keuh v5.5 • Anti-GUI Wipe Protection & Clean Hub\nOwner & Developer: Collaps", THEME.Accent)

addSectionHeader(infoPage, "Status Deteksi Game")
local detectSummary = activeGameProfile
    and string.format("Status: SUPPORTED (%s)", activeGameProfile.Name)
    or "Status: NOT SUPPORT (Basic Mode Aktif)"
addInfoBanner(
    infoPage,
    string.format("%s\nPlaceId: %d • GameId: %d", detectSummary, game.PlaceId, game.GameId),
    activeGameProfile and THEME.Success or THEME.Warning,
    activeGameProfile and THEME.Success or THEME.Warning
)

local copyBtn, copySub
copyBtn, copySub = addActionButton(infoPage, "Salin ID Game Ini", "Untuk didaftarkan ke GAME_PROFILES", "COPY ID", THEME.AccentDark, function()
    local idText = string.format("PlaceId = %d, GameId = %d", game.PlaceId, game.GameId)
    local copied = false
    pcall(function()
        if setclipboard then
            setclipboard(idText)
            copied = true
        elseif toclipboard then
            toclipboard(idText)
            copied = true
        end
    end)
    if copySub then
        copySub.Text = copied and ("Tersalin: " .. idText) or idText
    end
end)

addSectionHeader(infoPage, "Pintasan")
addInfoBanner(infoPage, "[F] Stealth Fly • [RShift] Hide/Show • [X] Matikan Skrip", THEME.Border)
