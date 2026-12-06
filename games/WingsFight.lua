--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    1. ESP Minimalis : Nama Player Aktif (Teks Biru, Nama Saja)
                       & Nama Bot diakhiri dengan (BOT)
    2. Auto-Hit      : Jarak dekat & jauh selama target terdeteksi
                       (tanpa harus pas pada lingkaran bulat lead)
    3. Autoplay Bot  : Pilot AI otomatis (kejar, tembak, break-off,
                       hindari pilar batu laut & permukaan air)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer
    local Utils = ctx.Utils

    -- Nonaktifkan gerak darat tab Umum agar tidak bentrok dengan fisika pesawat
    if ctx.Profile then
        ctx.Profile.IncludeBasic = false
    end

    -- ======================================================
    -- KONFIGURASI STATE FITUR
    -- ======================================================
    local state = {
        EspEnabled = true,
        AutoHitEnabled = false,
        AutoPlayEnabled = false,
        TeamCheck = true,
        MaxRange = 12000,
        BulletSpeed = 950,
        FlightSpeed = 165,
        TurnSmoothness = 0.085,
        MinAltitude = 140,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 165, 255)
    local COLOR_BOT_TEXT    = Color3.fromRGB(255, 180, 60)

    local lastFireTick = 0
    local breakOffUntil = 0
    local breakOffSide = 1

    -- ======================================================
    -- PEMBUATAN TAB PADA PAPMA KEUH HUB (WINGS FIGHT)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    ctx.AddInfoBanner(
        page,
        "Modul Wings Fight Aktif • Auto-Hit bebas area bulat & ESP Nama Player/Bot.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Utama (Bot & Combat)")

    ctx.AddToggle(page, "Autoplay Seperti Bot", "Pilot otomatis mengejar, hindari batu laut & menyerang musuh", false, function(v)
        state.AutoPlayEnabled = v
        breakOffUntil = 0
    end)

    ctx.AddToggle(page, "Auto-Hit (Dekat & Jauh)", "Otomatis kunci & tembak target terdeteksi tanpa perlu pas lingkaran", false, function(v)
        state.AutoHitEnabled = v
    end)

    ctx.AddToggle(page, "ESP Nama Player & Bot", "Player aktif teks biru (nama saja) & Bot berakhiran (BOT)", true, function(v)
        state.EspEnabled = v
    end)

    ctx.AddToggle(page, "Filter Rekan Tim (Team Check)", "Abaikan pemain/bot yang berada di tim yang sama", true, function(v)
        state.TeamCheck = v
    end)

    ctx.AddSectionHeader(page, "Kalibrasi Jarak & Pesawat")

    ctx.AddSlider(page, "Jarak Deteksi Auto-Hit", 1000, 20000, 12000, "STUDS", function(v)
        state.MaxRange = v
    end)

    ctx.AddSlider(page, "Prediksi Kecepatan Peluru", 300, 2500, 950, "SPD", function(v)
        state.BulletSpeed = v
    end)

    ctx.AddSlider(page, "Kecepatan Jelajah Bot", 80, 320, 165, "SPD", function(v)
        state.FlightSpeed = v
    end)

    -- ======================================================
    -- DETEKSI PESAWAT LOKAL & ENTITAS PLAYER / BOT
    -- ======================================================
    local function getLocalAircraftAndRoot()
        local char = player.Character
        if not char then return nil, nil end

        local hum = char:FindFirstChildOfClass("Humanoid")
        local charRoot = char:FindFirstChild("HumanoidRootPart")

        if hum and hum.SeatPart then
            local seat = hum.SeatPart
            local model = seat:FindFirstAncestorOfClass("Model")
            while model and model.Parent and model.Parent ~= Workspace and not model.PrimaryPart do
                local upper = model.Parent:FindFirstAncestorOfClass("Model")
                if upper then
                    model = upper
                else
                    break
                end
            end
            if model and model ~= char then
                local primary = model.PrimaryPart or seat
                return model, primary
            end
            return seat.Parent, seat
        end

        return char, charRoot
    end

    local function findAircraftForCharacter(char)
        if not char then return nil, nil end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.SeatPart then
            local seat = hum.SeatPart
            local model = seat:FindFirstAncestorOfClass("Model")
            if model and model ~= char then
                local root = model.PrimaryPart or seat
                return model, root
            end
            return seat.Parent, seat
        end
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        return char, root
    end

    local function isModelAlive(model, hum)
        if not model or not model.Parent then return false end
        if hum then
            return hum.Health > 0
        end
        local attrHp = model:GetAttribute("Health") or model:GetAttribute("HP")
        if type(attrHp) == "number" then
            return attrHp > 0
        end
        local valObj = model:FindFirstChild("Health") or model:FindFirstChild("HP")
        if valObj and valObj:IsA("NumberValue") then
            return valObj.Value > 0
        end
        return true
    end

    local function formatBotName(rawName)
        local clean = tostring(rawName or "AI"):match("^%s*(.-)%s*$")
        if clean == "" then
            clean = "Pilot"
        end
        clean = clean:gsub("%s*%([Bb][Oo][Tt]%)%s*$", "")
        return clean .. " (BOT)"
    end

    local function collectActiveEntities()
        local entities = {}
        local seenModels = {}
        local localPlane, localRoot = getLocalAircraftAndRoot()
        if localPlane then seenModels[localPlane] = true end
        if player.Character then seenModels[player.Character] = true end

        -- 1. Kumpulkan seluruh Player Aktif
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if char and isModelAlive(char, hum) then
                    local unitModel, unitRoot = findAircraftForCharacter(char)
                    if unitModel then seenModels[unitModel] = true end
                    seenModels[char] = true

                    local sameTeam = state.TeamCheck
                        and (player.Team ~= nil)
                        and (plr.Team ~= nil)
                        and (plr.Team == player.Team)

                    if unitRoot and unitRoot.Parent then
                        local rawName = (plr.DisplayName and #plr.DisplayName > 0) and plr.DisplayName or plr.Name
                        table.insert(entities, {
                            Key = "PLR_" .. tostring(plr.UserId),
                            DisplayName = rawName,
                            IsBot = false,
                            SameTeam = sameTeam,
                            Model = unitModel or char,
                            Root = unitRoot,
                        })
                    end
                end
            end
        end

        -- 2. Kumpulkan seluruh AI Bot (NPC / Pesawat Bot non-Player)
        local function scanContainerForBots(container, depth)
            if not container or depth > 3 then return end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Model") and not seenModels[child] then
                    local hum = child:FindFirstChildOfClass("Humanoid")
                    local seat = child:FindFirstChildWhichIsA("VehicleSeat", true) or child:FindFirstChildWhichIsA("Seat", true)
                    local hasBotTag = child:GetAttribute("IsBot") == true
                        or child:GetAttribute("Bot") == true
                        or (child.Name:lower():find("bot", 1, true) ~= nil)
                        or (child.Name:lower():find("ai", 1, true) ~= nil)

                    local isCombatUnit = (hum ~= nil) or (seat ~= nil) or hasBotTag
                    if isCombatUnit and isModelAlive(child, hum) then
                        local occupiedByRealPlayer = false
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr.Character and plr.Character:IsDescendantOf(child) then
                                occupiedByRealPlayer = true
                                break
                            end
                        end

                        if not occupiedByRealPlayer then
                            local root = child.PrimaryPart
                                or child:FindFirstChild("HumanoidRootPart")
                                or seat
                                or child:FindFirstChildWhichIsA("BasePart")

                            if root then
                                seenModels[child] = true
                                local botTeam = child:GetAttribute("Team")
                                local sameTeam = state.TeamCheck
                                    and (player.Team ~= nil)
                                    and (botTeam ~= nil)
                                    and (tostring(botTeam) == tostring(player.Team.Name))

                                table.insert(entities, {
                                    Key = "BOT_" .. tostring(child:GetDebugId()),
                                    DisplayName = formatBotName(child.Name),
                                    IsBot = true,
                                    SameTeam = sameTeam,
                                    Model = child,
                                    Root = root,
                                })
                            end
                        end
                    else
                        scanContainerForBots(child, depth + 1)
                    end
                elseif child:IsA("Folder") then
                    scanContainerForBots(child, depth + 1)
                end
            end
        end

        scanContainerForBots(Workspace, 1)
        return entities, localPlane, localRoot
    end

    -- ======================================================
    -- SISTEM ESP MINIMALIS (NAMA SAJA: PLAYER BIRU & BOT)
    -- ======================================================
    local espFolder = Instance.new("Folder")
    espFolder.Name = "PK_WingsFight_ESP"
    local okEspParent = pcall(function() espFolder.Parent = CoreGui end)
    if not okEspParent or not espFolder.Parent then
        espFolder.Parent = player:WaitForChild("PlayerGui")
    end

    local espCache = {}

    local function removeEspEntry(key)
        local gui = espCache[key]
        if gui then
            pcall(function() gui:Destroy() end)
            espCache[key] = nil
        end
    end

    local function updateEspVisuals(entities)
        if not state.EspEnabled then
            for k in pairs(espCache) do
                removeEspEntry(k)
            end
            return
        end

        local activeKeys = {}
        for _, ent in ipairs(entities) do
            if ent.Root and ent.Root.Parent then
                activeKeys[ent.Key] = true
                local billboard = espCache[ent.Key]
                if not billboard or not billboard.Parent then
                    billboard = Instance.new("BillboardGui")
                    billboard.Name = ent.Key
                    billboard.AlwaysOnTop = true
                    billboard.MaxDistance = math.huge
                    billboard.Size = UDim2.new(0, 200, 0, 22)
                    billboard.StudsOffset = Vector3.new(0, 5, 0)
                    billboard.ResetOnSpawn = false
                    billboard.Parent = espFolder

                    local nameLbl = Instance.new("TextLabel", billboard)
                    nameLbl.Name = "NameLabel"
                    nameLbl.Size = UDim2.new(1, 0, 1, 0)
                    nameLbl.BackgroundTransparency = 1
                    nameLbl.Font = Enum.Font.GothamBold
                    nameLbl.TextSize = 12
                    nameLbl.TextStrokeTransparency = 0.25
                    nameLbl.TextStrokeColor3 = Color3.fromRGB(6, 10, 16)

                    espCache[ent.Key] = billboard
                end

                billboard.Adornee = ent.Root
                local lbl = billboard:FindFirstChild("NameLabel")
                if lbl then
                    lbl.Text = ent.DisplayName
                    lbl.TextColor3 = ent.IsBot and COLOR_BOT_TEXT or COLOR_PLAYER_BLUE
                end
            end
        end

        for k in pairs(espCache) do
            if not activeKeys[k] then
                removeEspEntry(k)
            end
        end
    end

    -- ======================================================
    -- KALKULASI TARGET TERBAIK & TITIK LEAD BALISTIK
    -- ======================================================
    local currentLockedTarget = nil
    local currentLeadPosition = nil

    local function computeLeadPosition(shooterPos, targetRoot)
        local targetPos = targetRoot.Position
        local targetVel = targetRoot.AssemblyLinearVelocity
        local dist = (targetPos - shooterPos).Magnitude
        local travelTime = dist / math.max(150, state.BulletSpeed)
        return targetPos + (targetVel * travelTime), dist
    end

    local function selectBestEnemy(entities, localRoot)
        if not localRoot then return nil, nil, math.huge end
        local bestEnt = nil
        local bestLead = nil
        local bestScore = math.huge
        local myPos = localRoot.Position
        local cam = Workspace.CurrentCamera
        local camLook = cam and cam.CFrame.LookVector or localRoot.CFrame.LookVector

        for _, ent in ipairs(entities) do
            if not ent.SameTeam and ent.Root and ent.Root.Parent then
                local leadPos, dist = computeLeadPosition(myPos, ent.Root)
                if dist <= state.MaxRange then
                    local dirToTarget = (leadPos - myPos).Unit
                    local anglePenalty = (1 - math.clamp(camLook:Dot(dirToTarget), -1, 1)) * 450
                    local score = dist + anglePenalty
                    if score < bestScore then
                        bestScore = score
                        bestEnt = ent
                        bestLead = leadPos
                    end
                end
            end
        end

        local finalDist = bestEnt and (bestEnt.Root.Position - myPos).Magnitude or math.huge
        return bestEnt, bestLead, finalDist
    end

    -- ======================================================
    -- SENSOR PENGHINDAR PILAR BATU LAUT (AUTOPLAY OBSTACLE GUARD)
    -- ======================================================
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.IgnoreWater = false

    local function checkForwardObstacle(localPlane, localRoot)
        local filter = {}
        if localPlane then table.insert(filter, localPlane) end
        if player.Character then table.insert(filter, player.Character) end
        rayParams.FilterDescendantsInstances = filter

        local origin = localRoot.Position
        local forward = localRoot.CFrame.LookVector
        local right = localRoot.CFrame.RightVector

        local hitCenter = Workspace:Raycast(origin, forward * 240, rayParams)
        if hitCenter and hitCenter.Instance and hitCenter.Instance.CanCollide then
            local hitLeft = Workspace:Raycast(origin, (forward - right * 0.45).Unit * 220, rayParams)
            local hitRight = Workspace:Raycast(origin, (forward + right * 0.45).Unit * 220, rayParams)
            local turnDir = (not hitRight) and right or ((not hitLeft) and -right or Vector3.new(0, 1, 0))
            return (forward * 0.45 + turnDir * 0.75 + Vector3.new(0, 0.4, 0)).Unit
        end
        return nil
    end

    -- ======================================================
    -- MAGNETISASI PROYEKTIL JARAK JAUH (AUTO-HIT HELPER)
    -- ======================================================
    ctx.TrackConnection(Workspace.DescendantAdded:Connect(function(inst)
        if not state.AutoHitEnabled or not currentLockedTarget or not currentLockedTarget.Root then
            return
        end
        if not inst:IsA("BasePart") then return end

        local lowerName = inst.Name:lower()
        local isProjectile = lowerName:find("bullet", 1, true)
            or lowerName:find("shell", 1, true)
            or lowerName:find("proj", 1, true)
            or lowerName:find("tracer", 1, true)
            or lowerName:find("rocket", 1, true)
            or lowerName:find("missile", 1, true)

        if not isProjectile then return end

        task.defer(function()
            if not inst or not inst.Parent then return end
            local _, localRoot = getLocalAircraftAndRoot()
            if not localRoot then return end

            if (inst.Position - localRoot.Position).Magnitude <= 85 then
                local tRoot = currentLockedTarget.Root
                if tRoot and tRoot.Parent then
                    local aimPoint = tRoot.Position + (tRoot.AssemblyLinearVelocity * 0.03)
                    local dir = (aimPoint - inst.Position)
                    if dir.Magnitude > 0.1 then
                        local speed = math.max(inst.AssemblyLinearVelocity.Magnitude, state.BulletSpeed)
                        inst.CFrame = CFrame.new(inst.Position, aimPoint)
                        inst.AssemblyLinearVelocity = dir.Unit * speed
                    end
                end
            end
        end)
    end))

    -- ======================================================
    -- LOOP UTAMA: ESP, AUTO-HIT & AUTOPLAY SEPERTI BOT
    -- ======================================================
    local espTimer = 0
    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local entities, localPlane, localRoot = collectActiveEntities()

        -- 1. Pembaruan ESP Nama Player & Bot
        espTimer += dt
        if espTimer >= 0.15 then
            espTimer = 0
            updateEspVisuals(entities)
        end

        if not localRoot or not localRoot.Parent then
            currentLockedTarget = nil
            currentLeadPosition = nil
            return
        end

        -- 2. Kunci Target Terdeteksi (Dekat maupun Jauh)
        local targetEnt, leadPos, targetDist = selectBestEnemy(entities, localRoot)
        currentLockedTarget = targetEnt
        currentLeadPosition = leadPos

        local cam = Workspace.CurrentCamera

        -- 3. Autoplay Seperti Bot (Manuver Terbang, Hindari Pilar Batu & Kejar Target)
        if state.AutoPlayEnabled and localPlane then
            local now = os.clock()
            local curPos = localRoot.Position
            local avoidDir = checkForwardObstacle(localPlane, localRoot)
            local desiredLook

            if avoidDir then
                desiredLook = avoidDir
            elseif curPos.Y < state.MinAltitude then
                local flatDir = Vector3.new(localRoot.CFrame.LookVector.X, 0, localRoot.CFrame.LookVector.Z)
                if flatDir.Magnitude < 0.05 then flatDir = Vector3.new(0, 0, -1) end
                desiredLook = (flatDir.Unit + Vector3.new(0, 0.55, 0)).Unit
            elseif targetEnt and leadPos then
                if targetDist < 260 and now > breakOffUntil then
                    breakOffUntil = now + 1.55
                    breakOffSide = -breakOffSide
                end

                if now < breakOffUntil then
                    local evadePoint = curPos
                        + (localRoot.CFrame.RightVector * (150 * breakOffSide))
                        + Vector3.new(0, 75, 0)
                        + (localRoot.CFrame.LookVector * 120)
                    desiredLook = (evadePoint - curPos).Unit
                else
                    desiredLook = (leadPos - curPos).Unit
                end
            else
                local angle = now * 0.45
                local patrolTarget = Vector3.new(math.cos(angle) * 650, math.max(state.MinAltitude + 180, curPos.Y), math.sin(angle) * 650)
                desiredLook = (patrolTarget - curPos).Unit
            end

            if desiredLook and desiredLook.Magnitude > 0.01 then
                local targetCFrame = CFrame.lookAt(curPos, curPos + desiredLook)
                local smoothAlpha = math.clamp(state.TurnSmoothness * (dt * 60), 0.02, 0.35)
                local nextCFrame = localRoot.CFrame:Lerp(targetCFrame, smoothAlpha)

                localRoot.CFrame = nextCFrame
                localRoot.AssemblyLinearVelocity = nextCFrame.LookVector * state.FlightSpeed
                localRoot.AssemblyAngularVelocity = Vector3.zero

                if cam then
                    local camOffset = (-nextCFrame.LookVector * 28) + Vector3.new(0, 7, 0)
                    cam.CFrame = CFrame.lookAt(curPos + camOffset, curPos + (nextCFrame.LookVector * 120))
                end
            end
        end

        -- 4. Auto-Hit Jarak Dekat & Jauh (Tidak Harus Pas di Area Bulat Lead)
        if state.AutoHitEnabled and targetEnt and leadPos then
            if cam and not state.AutoPlayEnabled then
                local camPos = cam.CFrame.Position
                cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(camPos, leadPos), 0.45)
            end

            local char = player.Character
            local equippedTool = char and char:FindFirstChildOfClass("Tool")
            if equippedTool then
                pcall(function() equippedTool:Activate() end)
            end

            local now = os.clock()
            if (now - lastFireTick) >= 0.08 then
                lastFireTick = now
                if Utils and Utils.SendClick then
                    Utils.SendClick()
                end
            end
        end
    end))

    -- ======================================================
    -- PEMBERSIHAN SAAT MODUL DIMATIKAN / HUB DITUTUP
    -- ======================================================
    ctx.RegisterCleanup(function()
        state.EspEnabled = false
        state.AutoHitEnabled = false
        state.AutoPlayEnabled = false
        for k in pairs(espCache) do
            removeEspEntry(k)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
