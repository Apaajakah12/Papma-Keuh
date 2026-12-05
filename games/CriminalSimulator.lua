--[[
    ==========================================================
    PAPMA KEUH MODULE — CRIMINAL SIMULATOR
    Repository Path : games/CriminalSimulator.lua
    ==========================================================
]]

return function(ctx)
    if type(ctx) ~= "table" or type(ctx._AuthToken) ~= "string" or not ctx._AuthToken:match("^PK_AUTH_%d+$") then
        return
    end

    local Players = game:GetService("Players")
    local UserInputService = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")

    local player = ctx.Player or Players.LocalPlayer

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
        if csFlyConn then csFlyConn:Disconnect(); csFlyConn = nil end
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
                csLinearVel.VectorVelocity = (moveDir.Magnitude > 0) and (moveDir.Unit * safeFlySpd) or Vector3.new(0, -0.05, 0)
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
        if not frontHit or not frontHit.Instance or frontHit.Normal.Y > 0.75 then return false end

        local rightVec = Vector3.new(-moveUnitDir.Z, 0, moveUnitDir.X)
        for _, sideSign in ipairs({ 1, -1 }) do
            for dist = 3, 9, 2 do
                local sidePoint = origin + (rightVec * (dist * sideSign))
                if not workspace:Raycast(origin, sidePoint - origin, csRayParams) then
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
            if not workspace:Raycast(origin, Vector3.new(0, height, 0), csRayParams) then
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
        if csNoclipConn then csNoclipConn:Disconnect(); csNoclipConn = nil end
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
                    if part and part.Parent then part.CanCollide = wasCol end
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
                if flatDir.Magnitude > 0.01 and trySmartLineOfSightSlip(char, root, flatDir.Unit) then
                    csLastBypassTick = tick()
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
        if not hum or not root or hum.Health <= 0 or csFlyEnabled or hum.SeatPart ~= nil then return end

        local moveDir = hum.MoveDirection
        if moveDir.Magnitude <= 0.01 then return end
        local state = hum:GetState()
        if state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Swimming then return end

        local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
        if flatMove.Magnitude <= 0.001 then return end
        local unitDir = flatMove.Unit
        local curVel = root.AssemblyLinearVelocity

        if csNoclipEnabled then
            root.AssemblyLinearVelocity = Vector3.new(unitDir.X * 18, curVel.Y, unitDir.Z * 18)
            return
        end
        if not csSpeedEnabled then return end
        if hum.WalkSpeed > 22 then hum.WalkSpeed = 16 end
        local safeSpeed = csAntiSpike and math.min(csTargetSpeed, 26.5) or csTargetSpeed
        root.AssemblyLinearVelocity = Vector3.new(unitDir.X * safeSpeed, curVel.Y, unitDir.Z * safeSpeed)
    end))

    ctx.AddSectionHeader(ctx.PlayerPage, "Anti-Rollback Speed • Criminal Sim")
    ctx.AddToggle(ctx.PlayerPage, "Anti-Spike Limiter (≤26.5)", "Jaga kecepatan rata-rata agar tidak ditarik server", true, function(s) csAntiSpike = s end)
    ctx.AddToggle(ctx.PlayerPage, "Stealth Speed", "Lari stabil tanpa spike kecepatan", false, function(s) csSpeedEnabled = s end)
    ctx.AddSlider(ctx.PlayerPage, "Kecepatan Lari (Optimal 25)", 16, 45, 25, "WS", function(v) csTargetSpeed = v end)

    ctx.AddSectionHeader(ctx.PlayerPage, "Physics Stealth Fly")
    csFlyToggleObj = ctx.AddToggle(ctx.PlayerPage, "Stealth Fly [F]", "Terbang fisika stabil • WASD/Space/Ctrl", false, function(s)
        if s then
            csStartFlying()
            if not csFlyEnabled and csFlyToggleObj then csFlyToggleObj.Set(false, true) end
        else
            csStopFlying()
        end
    end)
    ctx.AddSlider(ctx.PlayerPage, "Kecepatan Terbang (Optimal 24)", 16, 45, 24, "SPD", function(v) csFlySpeed = v end)

    ctx.AddSectionHeader(ctx.PlayerPage, "Advanced Noclip & Wall Bypass")
    ctx.AddToggle(ctx.PlayerPage, "Noclip + Door Stripper", "Matikan collision tubuh & pintu/halangan sekitar", false, function(s)
        if s then csEnableNoclip() else csDisableNoclip() end
    end)
    ctx.AddToggle(ctx.PlayerPage, "Smart Line-of-Sight Slip", "Lewati dinding via celah samping/atas anti-raycast", true, function(s) csSmartWallBypass = s end)
    ctx.AddToggle(ctx.PlayerPage, "Infinite Jump", "Lompat tanpa batas di udara", false, function(s) csInfJump = s end)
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
    Instance.new("UIListLayout", scroll).Padding = UDim.new(0, 3)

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
            if plr ~= player and (q == "" or plr.DisplayName:lower():find(q, 1, true) or plr.Name:lower():find(q, 1, true)) then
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
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = tRoot.CFrame * CFrame.new(0, 1.5, 3)
        setTpStatus("Berhasil TP ke @" .. csSelectedTarget.Name, ctx.Theme.Success)
    end)

    ctx.AddActionButton(ctx.PlayerPage, "Reset Karakter", "Respawn instan jika tersangkut", "RESPAWN", ctx.Theme.Danger, function()
        csStopFlying()
        if csFlyToggleObj then csFlyToggleObj.Set(false, true) end
        local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.Health = 0 end
    end)
end
