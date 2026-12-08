--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : 1-Target Auto-Lock + Auto Shoot otomatis
                       tanpa harus klik/tekan tombol tembak sendiri
    2. Airplanes ESP : Nama Player aktif (biru) & Bot (BOT) (oranye)
                       beserta jarak meter (m)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local UserInputService = game:GetService("UserInputService")
    local GuiService = game:GetService("GuiService")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer

    local state = {
        AutoShootEnabled = false,
        EspEnabled = true,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28
    local AUTO_FIRE_CD      = 0.14
    local TAP_DURATION      = 0.045

    local lockedTarget = nil
    local lastAutoFireTime = 0
    local isMouseHeld = false
    local isWindowFocused = true

    local sharedEnv = (getgenv and getgenv()) or _G
    sharedEnv._PK_WF_State = state
    sharedEnv._PK_WF_LockedTarget = nil
    sharedEnv._PK_WF_LocalPlane = nil

    -- ======================================================
    -- KONTROL AUTO-TRIGGER (BERHENTI OTOMATIS SAAT PINDAH TAB / ESC)
    -- ======================================================
    local function releaseFireInput()
        if not isMouseHeld then return end
        isMouseHeld = false
        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5), 0, false, game, 0)
        end)
    end

    ctx.TrackConnection(UserInputService.WindowFocused:Connect(function()
        isWindowFocused = true
    end))

    ctx.TrackConnection(UserInputService.WindowFocusReleased:Connect(function()
        isWindowFocused = false
        lockedTarget = nil
        sharedEnv._PK_WF_LockedTarget = nil
        releaseFireInput()
    end))

    local function triggerAutoFirePulse()
        -- Hentikan total saat jendela Roblox tidak fokus (misal pindah ke tab Google) atau menu Esc terbuka
        if not isWindowFocused or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
            releaseFireInput()
            return
        end

        local now = os.clock()
        if (now - lastAutoFireTime) < AUTO_FIRE_CD or isMouseHeld then
            return
        end
        lastAutoFireTime = now
        isMouseHeld = true

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local cx = math.floor(vp.X * 0.5)
        local cy = math.floor(vp.Y * 0.5)

        -- Klik virtual di tengah viewport Roblox (tidak memakai mouse1press OS agar tidak bocor ke tab Google)
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
        end)

        task.delay(TAP_DURATION, releaseFireInput)
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU (HANYA 2 FITUR UTAMA)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • 1-Target Auto-Lock & Auto Shoot Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "1-Target Auto-Lock & menembak otomatis tanpa klik manual", false, function(v)
        state.AutoShootEnabled = v
        sharedEnv._PK_WF_State = state
        if not v then
            lockedTarget = nil
            sharedEnv._PK_WF_LockedTarget = nil
            releaseFireInput()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Auto Shoot: Nonaktif • Airplanes ESP berjalan."
            end
        end
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    -- ======================================================
    -- PEMETAAN PESAWAT LOKAL & TARGET
    -- ======================================================
    local AIRCRAFT_PART_HINTS = {
        "fuselage", "propeller", "wing", "leftwing", "rightwing",
        "tail", "engine", "cockpit", "hitbox", "body", "main", "nose"
    }

    local IGNORED_FOLDER_NAMES = {
        terrain = true, camera = true, map = true, islands = true,
        rocks = true, clouds = true, effects = true, debris = true,
        bullets = true, projectiles = true, particles = true, lobby = true
    }

    local function getTopModel(inst)
        if not inst then return nil end
        local current = inst:IsA("Model") and inst or inst:FindFirstAncestorOfClass("Model")
        while current and current.Parent and current.Parent ~= Workspace do
            if current.Parent:IsA("Folder") and IGNORED_FOLDER_NAMES[current.Parent.Name:lower()] then
                break
            end
            local upper = current.Parent:FindFirstAncestorOfClass("Model")
            if upper then
                current = upper
            else
                break
            end
        end
        return current
    end

    local function getModelMainPart(model)
        if not model or not model.Parent then
            return nil
        end
        if model.PrimaryPart and model.PrimaryPart.Parent then
            return model.PrimaryPart
        end
        local preferred = { "Engine", "Fuselage", "Hitbox", "Body", "Main", "Cockpit", "HumanoidRootPart", "Seat", "VehicleSeat" }
        for _, pName in ipairs(preferred) do
            local found = model:FindFirstChild(pName, true)
            if found and found:IsA("BasePart") then
                return found
            end
        end
        return model:FindFirstChildWhichIsA("BasePart", true)
    end

    local function getCriticalPart(model, fallbackRoot)
        if not model or not model.Parent then
            return fallbackRoot
        end
        local vitalNames = { "Engine", "Cockpit", "Pilot", "Fuselage", "Core", "Hitbox", "Body", "Main" }
        for _, vName in ipairs(vitalNames) do
            local part = model:FindFirstChild(vName, true)
            if part and part:IsA("BasePart") then
                return part
            end
        end
        return fallbackRoot
    end

    local function resolveLocalAircraft()
        local char = player.Character
        local charRoot = char and char:FindFirstChild("HumanoidRootPart")

        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.SeatPart then
                local m = getTopModel(hum.SeatPart)
                if m and m ~= char then
                    return m
                end
            end

            local parentModel = getTopModel(char.Parent)
            if parentModel and parentModel ~= char then
                return parentModel
            end

            if charRoot then
                local okConn, connected = pcall(function()
                    return charRoot:GetConnectedParts(true)
                end)
                if okConn and type(connected) == "table" then
                    for _, part in ipairs(connected) do
                        if part and not part:IsDescendantOf(char) then
                            local m = getTopModel(part)
                            if m and m ~= char then
                                return m
                            end
                        end
                    end
                end
            end
        end

        local cam = Workspace.CurrentCamera
        if cam and cam.CameraSubject then
            local subj = cam.CameraSubject
            if not (char and subj:IsDescendantOf(char)) then
                local m = getTopModel(subj)
                if m and m ~= char then
                    return m
                end
            end
        end

        return nil
    end

    local function hasAircraftStructure(model)
        if not model or not model:IsA("Model") then
            return false
        end

        if model:FindFirstChildWhichIsA("VehicleSeat", true) or model:FindFirstChildWhichIsA("Seat", true) then
            return true
        end

        local lowerModelName = model.Name:lower()
        if lowerModelName:find("bot", 1, true)
            or lowerModelName:find("plane", 1, true)
            or lowerModelName:find("aircraft", 1, true)
            or lowerModelName:find("fighter", 1, true)
            or lowerModelName:find("bomber", 1, true)
        then
            return true
        end

        if model:GetAttribute("IsBot") ~= nil
            or model:GetAttribute("Health") ~= nil
            or model:GetAttribute("HP") ~= nil
            or model:GetAttribute("MaxHealth") ~= nil
            or model:GetAttribute("Owner") ~= nil
            or model:GetAttribute("Pilot") ~= nil
        then
            return true
        end

        local matchedParts = 0
        local hasUnanchoredPart = false
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("BasePart") then
                if not desc.Anchored then
                    hasUnanchoredPart = true
                end
                local pName = desc.Name:lower()
                for _, hint in ipairs(AIRCRAFT_PART_HINTS) do
                    if pName:find(hint, 1, true) then
                        matchedParts += 1
                        break
                    end
                end
                if matchedParts >= 2 and hasUnanchoredPart then
                    return true
                end
            end
        end

        return false
    end

    local function getModelOwnerPlayer(model)
        if not model then return nil end

        for _, plr in ipairs(Players:GetPlayers()) do
            if model.Name == plr.Name or model.Name == plr.DisplayName then
                return plr
            end
        end

        local attrKeys = { "Owner", "Pilot", "Player", "Driver", "UserId", "OwnerId" }
        for _, key in ipairs(attrKeys) do
            local val = model:GetAttribute(key)
            if val ~= nil then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if val == plr.Name or val == plr.DisplayName or tostring(val) == tostring(plr.UserId) then
                        return plr
                    end
                end
            end
        end

        local valKeys = { "Owner", "Pilot", "Player", "Driver" }
        for _, key in ipairs(valKeys) do
            local obj = model:FindFirstChild(key, true)
            if obj then
                if obj:IsA("ObjectValue") and obj.Value then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if obj.Value == plr or (plr.Character and obj.Value == plr.Character) then
                            return plr
                        end
                    end
                elseif obj:IsA("StringValue") and #obj.Value > 0 then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if obj.Value == plr.Name or obj.Value == plr.DisplayName then
                            return plr
                        end
                    end
                end
            end
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character and plr.Character:IsDescendantOf(model) then
                return plr
            end
        end

        return nil
    end

    local function isPlaneAlive(model, ownerPlr)
        if not model or not model.Parent then
            return false
        end

        local attrHp = model:GetAttribute("Health") or model:GetAttribute("HP")
        if type(attrHp) == "number" and attrHp <= 0 then
            return false
        end

        local valHp = model:FindFirstChild("Health", true) or model:FindFirstChild("HP", true)
        if valHp and (valHp:IsA("NumberValue") or valHp:IsA("IntValue")) and valHp.Value <= 0 then
            return false
        end

        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            return false
        end

        if ownerPlr and ownerPlr.Character then
            local pHum = ownerPlr.Character:FindFirstChildOfClass("Humanoid")
            if pHum and pHum.Health <= 0 then
                return false
            end
        end

        return true
    end

    local function formatBotName(rawName)
        local clean = tostring(rawName or "BOT"):match("^%s*(.-)%s*$")
        if clean == "" or clean:lower() == "bot" or clean:lower() == "ai" then
            return "BOT"
        end
        clean = clean:gsub("%s*%([Bb][Oo][Tt]%)%s*$", "")
        return clean .. " (BOT)"
    end

    local cachedPlanes = {}
    local cachedLocalPlane = nil
    local lastScanTime = 0

    local function collectAirplanes()
        local now = os.clock()
        if (now - lastScanTime) < 0.15 and (cachedLocalPlane or #cachedPlanes > 0) then
            return cachedPlanes, cachedLocalPlane
        end
        lastScanTime = now

        local results = {}
        local visitedModels = {}
        local characterModels = {}

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                characterModels[plr.Character] = true
            end
        end

        local cam = Workspace.CurrentCamera
        local camPos = cam and cam.CFrame.Position or nil
        local charRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local localPlane = resolveLocalAircraft()

        local function inspectModel(model)
            if not model or visitedModels[model] or characterModels[model] or model == localPlane then
                return
            end
            visitedModels[model] = true

            local root = getModelMainPart(model)
            if not root or not root.Parent then
                return
            end

            local ownerPlr = getModelOwnerPlayer(model)

            if ownerPlr == player then
                localPlane = model
                return
            end
            if charRoot and (root.Position - charRoot.Position).Magnitude < 35 then
                localPlane = model
                return
            end
            if not ownerPlr and camPos and (root.Position - camPos).Magnitude < 45 then
                localPlane = model
                return
            end

            if not ownerPlr and not hasAircraftStructure(model) then
                return
            end

            if not isPlaneAlive(model, ownerPlr) then
                return
            end

            local critPart = getCriticalPart(model, root)

            if ownerPlr then
                local sameTeam = (player.Team ~= nil)
                    and (ownerPlr.Team ~= nil)
                    and (ownerPlr.Team == player.Team)

                local displayName = (ownerPlr.DisplayName and #ownerPlr.DisplayName > 0)
                    and ownerPlr.DisplayName
                    or ownerPlr.Name

                table.insert(results, {
                    Key = "PLR_" .. tostring(ownerPlr.UserId),
                    DisplayName = displayName,
                    Owner = ownerPlr,
                    IsBot = false,
                    SameTeam = sameTeam,
                    Model = model,
                    Root = root,
                    CritPart = critPart,
                })
            else
                local botTeam = model:GetAttribute("Team")
                local sameTeam = (player.Team ~= nil)
                    and (botTeam ~= nil)
                    and (tostring(botTeam) == tostring(player.Team.Name))

                table.insert(results, {
                    Key = "BOT_" .. tostring(model:GetDebugId()),
                    DisplayName = formatBotName(model.Name),
                    Owner = nil,
                    IsBot = true,
                    SameTeam = sameTeam,
                    Model = model,
                    Root = root,
                    CritPart = critPart,
                })
            end
        end

        local function scanContainer(container, depth)
            if not container or depth > 2 then
                return
            end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Model") then
                    inspectModel(child)
                elseif child:IsA("Folder") and not IGNORED_FOLDER_NAMES[child.Name:lower()] then
                    scanContainer(child, depth + 1)
                end
            end
        end

        scanContainer(Workspace, 1)
        cachedPlanes = results
        cachedLocalPlane = localPlane
        return results, localPlane
    end

    -- ======================================================
    -- SISTEM AIRPLANES ESP (NAMA + JARAK METER + HIGHLIGHT)
    -- ======================================================
    local espFolder = Instance.new("Folder")
    espFolder.Name = "PK_WingsFight_AirplanesESP"
    local okEsp = pcall(function() espFolder.Parent = CoreGui end)
    if not okEsp or not espFolder.Parent then
        espFolder.Parent = player:WaitForChild("PlayerGui")
    end

    local espCache = {}

    local function removeEspItem(key)
        local item = espCache[key]
        if item then
            if item.Billboard then pcall(function() item.Billboard:Destroy() end) end
            if item.Highlight then pcall(function() item.Highlight:Destroy() end) end
            espCache[key] = nil
        end
    end

    local function updateAirplanesEsp(planes, localPlane)
        if not state.EspEnabled then
            for key in pairs(espCache) do
                removeEspItem(key)
            end
            return
        end

        local cam = Workspace.CurrentCamera
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or Vector3.zero

        local activeKeys = {}

        for _, unit in ipairs(planes) do
            if unit.Root and unit.Root.Parent and unit.Model and unit.Model.Parent then
                activeKeys[unit.Key] = true
                local item = espCache[unit.Key]

                if not item then
                    local bb = Instance.new("BillboardGui")
                    bb.Name = unit.Key .. "_Billboard"
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = math.huge
                    bb.Size = UDim2.new(0, 200, 0, 32)
                    bb.StudsOffset = Vector3.new(0, 6.5, 0)
                    bb.ResetOnSpawn = false
                    bb.Parent = espFolder

                    local nameLbl = Instance.new("TextLabel", bb)
                    nameLbl.Name = "NameText"
                    nameLbl.Position = UDim2.new(0, 0, 0, 0)
                    nameLbl.Size = UDim2.new(1, 0, 0, 16)
                    nameLbl.BackgroundTransparency = 1
                    nameLbl.Font = Enum.Font.GothamBlack
                    nameLbl.TextSize = 12
                    nameLbl.TextStrokeTransparency = 0
                    nameLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)

                    local distLbl = Instance.new("TextLabel", bb)
                    distLbl.Name = "DistText"
                    distLbl.Position = UDim2.new(0, 0, 0, 15)
                    distLbl.Size = UDim2.new(1, 0, 0, 15)
                    distLbl.BackgroundTransparency = 1
                    distLbl.Font = Enum.Font.GothamBold
                    distLbl.TextSize = 11
                    distLbl.TextStrokeTransparency = 0
                    distLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)

                    local hl = Instance.new("Highlight")
                    hl.Name = unit.Key .. "_Highlight"
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.72
                    hl.OutlineTransparency = 0.05
                    hl.Parent = espFolder

                    item = {
                        Billboard = bb,
                        NameLabel = nameLbl,
                        DistLabel = distLbl,
                        Highlight = hl,
                    }
                    espCache[unit.Key] = item
                end

                local color = unit.IsBot and COLOR_BOT_ORANGE or COLOR_PLAYER_BLUE
                local studsDist = (unit.Root.Position - originPos).Magnitude
                local metersDist = math.floor((studsDist * STUDS_TO_METERS) + 0.5)

                item.Billboard.Adornee = unit.Root
                item.NameLabel.Text = unit.DisplayName
                item.NameLabel.TextColor3 = color
                item.DistLabel.Text = tostring(metersDist) .. " m"
                item.DistLabel.TextColor3 = color

                item.Highlight.Enabled = true
                item.Highlight.Adornee = unit.Model
                item.Highlight.FillColor = color
                item.Highlight.OutlineColor = color
            end
        end

        for key in pairs(espCache) do
            if not activeKeys[key] then
                removeEspItem(key)
            end
        end
    end

    -- ======================================================
    -- 1-TARGET AUTO-LOCK & RAYCAST AIM REDIRECT (ANTI-GLITCH)
    -- ======================================================
    if not sharedEnv._PK_WF_RayHookInstalled then
        sharedEnv._PK_WF_RayHookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    local st = sharedEnv._PK_WF_State
                    local target = sharedEnv._PK_WF_LockedTarget
                    local myPlane = sharedEnv._PK_WF_LocalPlane

                    if not checkcaller() and st and st.AutoShootEnabled and self == Workspace and method == "Raycast" then
                        if target and target.Model and target.Model.Parent then
                            local origin, direction, rayParams = ...
                            -- Hanya proses raycast peluru jarak jauh (>= 150 studs), bukan raycast fisika/ketinggian pesawat
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude >= 150 then
                                local cam = Workspace.CurrentCamera
                                local myRoot = myPlane and getModelMainPart(myPlane)
                                local refPos = (myRoot and myRoot.Position) or (cam and cam.CFrame.Position)

                                local isNearMyPlane = (refPos ~= nil) and ((origin - refPos).Magnitude <= 85)
                                local rayDirUnit = direction.Unit
                                local isForwardRay = (cam ~= nil) and (rayDirUnit:Dot(cam.CFrame.LookVector) >= 0.40)

                                if isNearMyPlane and isForwardRay then
                                    local aimPart = (target.CritPart and target.CritPart.Parent) and target.CritPart or target.Root
                                    if aimPart and aimPart.Parent then
                                        local toTarget = aimPart.Position - origin
                                        -- Cegah pembelokan raycast menyamping ekstrem yang memunculkan garis putih melintang di tengah layar
                                        if toTarget.Magnitude > 1 and (not cam or toTarget.Unit:Dot(cam.CFrame.LookVector) >= 0.70) then
                                            local redirectedDir = toTarget.Unit * math.max(direction.Magnitude, toTarget.Magnitude + 30)
                                            return oldNamecall(self, origin, redirectedDir, rayParams)
                                        end
                                    end
                                end
                            end
                        end
                    end
                    return oldNamecall(self, ...)
                end)
            end
        end)
    end

    local function isTargetInForwardCone(targetPos, cam)
        local screenPos, onScreen = cam:WorldToViewportPoint(targetPos)
        if not onScreen or screenPos.Z <= 0 then
            return false
        end
        local toTargetUnit = (targetPos - cam.CFrame.Position).Unit
        return toTargetUnit:Dot(cam.CFrame.LookVector) >= 0.72
    end

    local function selectSingleLockTarget(planes, localPlane, cam)
        if lockedTarget and lockedTarget.Model and lockedTarget.Model.Parent and lockedTarget.Root and lockedTarget.Root.Parent then
            if lockedTarget.Model ~= localPlane and not lockedTarget.SameTeam and isPlaneAlive(lockedTarget.Model, lockedTarget.Owner) then
                if isTargetInForwardCone(lockedTarget.Root.Position, cam) then
                    return lockedTarget
                end
            end
        end

        local bestUnit = nil
        local bestDist = math.huge
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                if isTargetInForwardCone(unit.Root.Position, cam) then
                    local d = (unit.Root.Position - originPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestUnit = unit
                    end
                end
            end
        end

        lockedTarget = bestUnit
        return bestUnit
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & 1-TARGET AUTO SHOOT
    -- ======================================================
    local espTimer = 0

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local planes, localPlane = collectAirplanes()
        sharedEnv._PK_WF_LocalPlane = localPlane

        espTimer += dt
        if espTimer >= 0.12 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        if not state.AutoShootEnabled then
            sharedEnv._PK_WF_LockedTarget = nil
            return
        end

        if not isWindowFocused or GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
            releaseFireInput()
            return
        end

        if not localPlane then
            lockedTarget = nil
            sharedEnv._PK_WF_LockedTarget = nil
            releaseFireInput()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu pesawat masuk ke arena..."
            end
            return
        end

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local target = selectSingleLockTarget(planes, localPlane, cam)
        sharedEnv._PK_WF_LockedTarget = target

        if not target then
            lockedTarget = nil
            releaseFireInput()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = "Auto-Lock aktif • Mencari target musuh di depan..."
            end
            return
        end

        local aimPart = (target.CritPart and target.CritPart.Parent) and target.CritPart or target.Root
        local localRoot = getModelMainPart(localPlane)
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local meters = math.floor(((aimPart.Position - originPos).Magnitude * STUDS_TO_METERS) + 0.5)

        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "LOCKED: %s (%d m) • Auto Shoot Aktif",
                target.DisplayName,
                meters
            )
        end

        triggerAutoFirePulse()
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        lockedTarget = nil
        sharedEnv._PK_WF_State = state
        sharedEnv._PK_WF_LockedTarget = nil
        sharedEnv._PK_WF_LocalPlane = nil
        releaseFireInput()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
