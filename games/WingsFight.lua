--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : 1-Target Auto-Lock + Auto Shoot otomatis
                       (aman saat di Hangar/Matchmaking,
                       mendukung Mobile & PC)
    2. Airplanes ESP : Nama Player aktif (biru) & Bot (BOT) (oranye)
                       beserta jarak meter (m)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local UserInputService = game:GetService("UserInputService")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer

    local state = {
        AutoShootEnabled = false,
        EspEnabled = true,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28
    local AUTO_FIRE_CD      = 0.18
    local PULSE_DURATION    = 0.045

    local lockedTarget = nil
    local lastAutoFireTime = 0
    local isMouseHeld = false
    local inArenaStreak = 0

    -- ======================================================
    -- DETEKSI PLATFORM & KONTROL AUTO-FIRE AMAN (HP & PC)
    -- ======================================================
    local function isTouchOnlyDevice()
        local okTouch = pcall(function() return UserInputService.TouchEnabled end)
        local okMouse = pcall(function() return UserInputService.MouseEnabled end)
        return (okTouch and UserInputService.TouchEnabled) and not (okMouse and UserInputService.MouseEnabled)
    end

    local MOBILE_FIRE_HINTS = {
        "fire", "shoot", "attack", "weapon", "gun", "cannon", "missile", "rocket", "lmb"
    }

    local MOBILE_BLOCK_HINTS = {
        "fight", "battle", "bertarung", "play", "start", "match", "hangar",
        "close", "exit", "leave", "menu", "setting", "shop", "buy", "chat",
        "map", "camera", "zoom", "jump", "brake", "throttle", "steer", "pause", "respawn", "task"
    }

    local function findValidMobileFireButton()
        local pg = player:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local bestBtn = nil
        local bestScore = 0

        for _, desc in ipairs(pg:GetDescendants()) do
            if desc:IsA("ImageButton") or desc:IsA("TextButton") then
                if desc.Visible and desc.Active and desc.AbsoluteSize.X >= 24 and desc.AbsoluteSize.Y >= 24 then
                    local nameLow = desc.Name:lower()
                    local textLow = (desc:IsA("TextButton") and desc.Text:lower()) or ""
                    local combined = nameLow .. " " .. textLow

                    local blocked = false
                    for _, bad in ipairs(MOBILE_BLOCK_HINTS) do
                        if combined:find(bad, 1, true) then
                            blocked = true
                            break
                        end
                    end

                    if not blocked then
                        local score = 0
                        for _, hint in ipairs(MOBILE_FIRE_HINTS) do
                            if combined:find(hint, 1, true) then
                                score += 10
                            end
                        end

                        -- Batasi area tombol aksi tembak ke bagian kanan bawah layar (hindari area atas/tengah tombol bertarung)
                        local center = desc.AbsolutePosition + (desc.AbsoluteSize * 0.5)
                        if center.X >= vp.X * 0.62 and center.Y >= vp.Y * 0.45 then
                            score += 5
                        elseif center.Y < vp.Y * 0.35 then
                            score = 0
                        end

                        if score > bestScore then
                            bestScore = score
                            bestBtn = desc
                        end
                    end
                end
            end
        end

        return bestBtn
    end

    local function releaseMouseFire()
        if not isMouseHeld then return end
        isMouseHeld = false
        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
    end

    local function releaseAllFireTriggers()
        releaseMouseFire()
    end

    local function triggerAutoFirePulse()
        local now = os.clock()
        if (now - lastAutoFireTime) < AUTO_FIRE_CD then
            return
        end
        lastAutoFireTime = now

        if isTouchOnlyDevice() then
            local btn = findValidMobileFireButton()
            if btn then
                pcall(function()
                    btn:Activate()
                end)
                return
            end

            -- Fallback sentuh aman di sudut kanan bawah (jauh dari tombol "UNTUK BERTARUNG!")
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                local cam = Workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                local tx = math.floor(vp.X * 0.86)
                local ty = math.floor(vp.Y * 0.78)
                vim:SendTouchEvent(1, Enum.UserInputState.Begin.Value, tx, ty)
                task.delay(PULSE_DURATION, function()
                    pcall(function()
                        vim:SendTouchEvent(1, Enum.UserInputState.End.Value, tx, ty)
                    end)
                end)
            end)
            return
        end

        -- Mode PC / Mouse
        if isMouseHeld then return end
        isMouseHeld = true
        if type(mouse1press) == "function" then
            pcall(mouse1press)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        end)
        task.delay(PULSE_DURATION, releaseMouseFire)
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU (HANYA 2 FITUR UTAMA)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • 1-Target Auto-Lock & Auto Shoot (HP & PC) Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "1-Target Auto-Lock & menembak otomatis saat di arena", false, function(v)
        state.AutoShootEnabled = v
        if not v then
            lockedTarget = nil
            inArenaStreak = 0
            releaseAllFireTriggers()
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
    -- PEMETAAN PESAWAT LOKAL, STATUS ARENA & TARGET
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

    -- Memastikan pemain benar-benar sedang terbang di arena (bukan di menu Hangar / matchmaking)
    local function isTrulyInCombatArena(localPlane)
        if not localPlane or not localPlane.Parent then
            return false
        end
        local char = player.Character
        if not char or not char.Parent then
            return false
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return false
        end
        local root = getModelMainPart(localPlane)
        if not root or not root.Parent then
            return false
        end
        -- Di Hangar, pesawat pajangan umumnya diam/berjarak sangat dekat dengan kamera UI
        local cam = Workspace.CurrentCamera
        if not cam then
            return false
        end
        local hasSeatOrFlight = (hum.SeatPart ~= nil) or (root.AssemblyLinearVelocity.Magnitude > 12)
        return hasSeatOrFlight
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

    local function collectAirplanes()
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
    -- 1-TARGET AUTO-LOCK & RAYCAST AIM REDIRECT (ARENA ONLY)
    -- ======================================================
    local rayHookInstalled = false
    if not rayHookInstalled then
        rayHookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    if not checkcaller() and state.AutoShootEnabled and inArenaStreak >= 12 and self == Workspace and method == "Raycast" then
                        if lockedTarget and lockedTarget.Model and lockedTarget.Model.Parent then
                            local origin, direction, rayParams = ...
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 25 then
                                local aimPart = getCriticalPart(lockedTarget.Model, lockedTarget.Root)
                                if aimPart and aimPart.Parent then
                                    local toTarget = aimPart.Position - origin
                                    if toTarget.Magnitude > 1 then
                                        local redirectedDir = toTarget.Unit * math.max(direction.Magnitude, toTarget.Magnitude + 30)
                                        return oldNamecall(self, origin, redirectedDir, rayParams)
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

    local function selectSingleLockTarget(planes, localPlane, cam)
        if lockedTarget and lockedTarget.Model and lockedTarget.Model.Parent and lockedTarget.Root and lockedTarget.Root.Parent then
            if lockedTarget.Model ~= localPlane and not lockedTarget.SameTeam then
                local _, onScreen = cam:WorldToViewportPoint(lockedTarget.Root.Position)
                if onScreen then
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
                local screenPos, isVisible = cam:WorldToViewportPoint(unit.Root.Position)
                if isVisible and screenPos.Z > 0 then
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

        espTimer += dt
        if espTimer >= 0.08 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        if not state.AutoShootEnabled then
            inArenaStreak = 0
            return
        end

        -- Gerbang ketat: jangan pernah memicu input saat di Hangar / matchmaking / baru spawn
        if not isTrulyInCombatArena(localPlane) then
            inArenaStreak = 0
            lockedTarget = nil
            releaseAllFireTriggers()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu masuk arena pertempuran..."
            end
            return
        end

        inArenaStreak = math.min(inArenaStreak + 1, 1000)
        if inArenaStreak < 12 then
            releaseAllFireTriggers()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menstabilkan posisi pesawat di arena..."
            end
            return
        end

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local target = selectSingleLockTarget(planes, localPlane, cam)
        if not target then
            lockedTarget = nil
            releaseAllFireTriggers()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = "Auto-Lock aktif • Mencari target musuh di layar..."
            end
            return
        end

        local aimPart = getCriticalPart(target.Model, target.Root)
        local localRoot = getModelMainPart(localPlane)
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local meters = math.floor(((aimPart.Position - originPos).Magnitude * STUDS_TO_METERS) + 0.5)

        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "LOCKED: %s (%d m) • Auto Shoot %s",
                target.DisplayName,
                meters,
                isTouchOnlyDevice() and "Mobile" or "PC"
            )
        end

        triggerAutoFirePulse()
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        lockedTarget = nil
        inArenaStreak = 0
        releaseAllFireTriggers()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
