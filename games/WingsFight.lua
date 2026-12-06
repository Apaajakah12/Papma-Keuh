--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fokus Fitur:
    1. AutoShoot : Deteksi pesawat musuh, kalkulasi titik lead
                   balistik, auto-aim halus & tahan tembak LMB
    2. ESP Plane : Highlight badan pesawat + label nama Player
                   (teks biru) & nama Bot diakhiri dengan (BOT)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer

    -- ======================================================
    -- KONFIGURASI STATE FITUR
    -- ======================================================
    local state = {
        AutoShootEnabled = false,
        AutoAimLead = true,
        TeamCheck = true,
        MaxRange = 8500,
        LockFovDegrees = 75,
        BulletSpeed = 1050,
        AimSmoothness = 0.35,

        EspEnabled = true,
        EspHighlight = true,
        EspShowDistance = true,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(35, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 180, 60)

    local isFiringHeld = false
    local currentTargetEntity = nil
    local currentLeadPoint = nil

    -- ======================================================
    -- KONTROL TEMBAK AMAN (HOLD / RELEASE LMB)
    -- ======================================================
    local function setPrimaryFire(shouldFire)
        if shouldFire == isFiringHeld then
            return
        end
        isFiringHeld = shouldFire

        if shouldFire then
            if type(mouse1press) == "function" then
                pcall(mouse1press)
            end
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                local cam = Workspace.CurrentCamera
                local cx = cam and (cam.ViewportSize.X * 0.5) or 0
                local cy = cam and (cam.ViewportSize.Y * 0.5) or 0
                vim:SendMouseButtonEvent(cx, cy, 0, true, game, 0)
            end)
        else
            if type(mouse1release) == "function" then
                pcall(mouse1release)
            end
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                local cam = Workspace.CurrentCamera
                local cx = cam and (cam.ViewportSize.X * 0.5) or 0
                local cy = cam and (cam.ViewportSize.Y * 0.5) or 0
                vim:SendMouseButtonEvent(cx, cy, 0, false, game, 0)
            end)
        end
    end

    -- ======================================================
    -- PEMBUATAN TAB MENU PADA PAPMA KEUH HUB
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    ctx.AddInfoBanner(
        page,
        "Wings Fight • AutoShoot (Prediksi Lead + LMB) & ESP Plane Aktif.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "AutoShoot")

    ctx.AddToggle(page, "AutoShoot", "Otomatis menembak saat pesawat musuh terdeteksi", false, function(v)
        state.AutoShootEnabled = v
        if not v then
            setPrimaryFire(false)
        end
    end)

    ctx.AddToggle(page, "Auto-Aim ke Titik Lead", "Arahkan bidikan ke jalur terbang musuh saat AutoShoot aktif", true, function(v)
        state.AutoAimLead = v
    end)

    ctx.AddToggle(page, "Filter Rekan Tim (Team Check)", "Jangan tembak pemain/bot yang berada di tim yang sama", true, function(v)
        state.TeamCheck = v
    end)

    ctx.AddSlider(page, "Jarak Deteksi AutoShoot", 500, 15000, 8500, "STUDS", function(v)
        state.MaxRange = v
    end)

    ctx.AddSlider(page, "Sudut Kunci Target (FOV)", 15, 180, 75, "DEG", function(v)
        state.LockFovDegrees = v
    end)

    ctx.AddSlider(page, "Kalibrasi Kecepatan Peluru", 300, 2500, 1050, "SPD", function(v)
        state.BulletSpeed = v
    end)

    ctx.AddSectionHeader(page, "ESP Plane")

    ctx.AddToggle(page, "ESP Plane", "Tampilkan penanda nama pesawat Player (Biru) & Bot (BOT)", true, function(v)
        state.EspEnabled = v
    end)

    ctx.AddToggle(page, "Highlight Badan Pesawat", "Sorot siluet pesawat tembus awan dan pilar batu", true, function(v)
        state.EspHighlight = v
    end)

    ctx.AddToggle(page, "Tampilkan Jarak Pesawat", "Tampilkan jarak dalam studs di sebelah nama pesawat", true, function(v)
        state.EspShowDistance = v
    end)

    -- ======================================================
    -- PEMETAAN PESAWAT LOKAL, PLAYER & AI BOT
    -- ======================================================
    local function resolveAircraftFromCharacter(char)
        if not char or not char.Parent then
            return nil, nil
        end

        local hum = char:FindFirstChildOfClass("Humanoid")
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
                local root = model.PrimaryPart
                    or model:FindFirstChild("Engine")
                    or model:FindFirstChild("Fuselage")
                    or model:FindFirstChild("Body")
                    or seat
                return model, root
            end
            return seat.Parent, seat
        end

        local charRoot = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        return char, charRoot
    end

    local function isUnitAlive(model, hum)
        if not model or not model.Parent then
            return false
        end
        if hum then
            return hum.Health > 0
        end
        local attrHp = model:GetAttribute("Health") or model:GetAttribute("HP")
        if type(attrHp) == "number" then
            return attrHp > 0
        end
        local valHp = model:FindFirstChild("Health") or model:FindFirstChild("HP")
        if valHp and valHp:IsA("NumberValue") then
            return valHp.Value > 0
        end
        return true
    end

    local function formatBotLabel(rawName)
        local clean = tostring(rawName or "AI"):match("^%s*(.-)%s*$")
        if clean == "" then
            clean = "Pilot"
        end
        clean = clean:gsub("%s*%([Bb][Oo][Tt]%)%s*$", "")
        return clean .. " (BOT)"
    end

    local function collectPlanes()
        local planeList = {}
        local ignoredModels = {}

        local localPlane, localRoot = resolveAircraftFromCharacter(player.Character)
        if localPlane then ignoredModels[localPlane] = true end
        if player.Character then ignoredModels[player.Character] = true end

        -- 1. Petakan semua Player Aktif beserta pesawat yang dikemudikannya
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                local char = plr.Character
                local hum = char and char:FindFirstChildOfClass("Humanoid")
                if char and isUnitAlive(char, hum) then
                    local unitModel, unitRoot = resolveAircraftFromCharacter(char)
                    if unitModel then ignoredModels[unitModel] = true end
                    ignoredModels[char] = true

                    if unitRoot and unitRoot.Parent then
                        local sameTeam = state.TeamCheck
                            and (player.Team ~= nil)
                            and (plr.Team ~= nil)
                            and (plr.Team == player.Team)

                        local pName = (plr.DisplayName and #plr.DisplayName > 0) and plr.DisplayName or plr.Name
                        table.insert(planeList, {
                            Key = "PLR_" .. tostring(plr.UserId),
                            Name = pName,
                            IsBot = false,
                            SameTeam = sameTeam,
                            Model = unitModel or char,
                            Root = unitRoot,
                        })
                    end
                end
            end
        end

        -- 2. Pindai pesawat Bot AI (model pesawat/NPC tanpa pemain sungguhan)
        local function scanForBotPlanes(container, depth)
            if not container or depth > 3 then
                return
            end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Model") and not ignoredModels[child] then
                    local hum = child:FindFirstChildOfClass("Humanoid")
                    local seat = child:FindFirstChildWhichIsA("VehicleSeat", true)
                        or child:FindFirstChildWhichIsA("Seat", true)
                    local lowerName = child.Name:lower()
                    local hasBotHint = child:GetAttribute("IsBot") == true
                        or child:GetAttribute("Bot") == true
                        or (lowerName:find("bot", 1, true) ~= nil)
                        or (lowerName:find("ai", 1, true) ~= nil)

                    local isPlaneOrNpc = (seat ~= nil) or (hum ~= nil) or hasBotHint
                    if isPlaneOrNpc and isUnitAlive(child, hum) then
                        local hasRealDriver = false
                        for _, plr in ipairs(Players:GetPlayers()) do
                            if plr.Character and plr.Character:IsDescendantOf(child) then
                                hasRealDriver = true
                                break
                            end
                        end

                        if not hasRealDriver then
                            local root = child.PrimaryPart
                                or child:FindFirstChild("HumanoidRootPart")
                                or child:FindFirstChild("Engine")
                                or child:FindFirstChild("Body")
                                or seat
                                or child:FindFirstChildWhichIsA("BasePart")

                            if root and root.Parent then
                                ignoredModels[child] = true
                                local botTeam = child:GetAttribute("Team")
                                local sameTeam = state.TeamCheck
                                    and (player.Team ~= nil)
                                    and (botTeam ~= nil)
                                    and (tostring(botTeam) == tostring(player.Team.Name))

                                table.insert(planeList, {
                                    Key = "BOT_" .. tostring(child:GetDebugId()),
                                    Name = formatBotLabel(child.Name),
                                    IsBot = true,
                                    SameTeam = sameTeam,
                                    Model = child,
                                    Root = root,
                                })
                            end
                        end
                    else
                        scanForBotPlanes(child, depth + 1)
                    end
                elseif child:IsA("Folder") then
                    scanForBotPlanes(child, depth + 1)
                end
            end
        end

        scanForBotPlanes(Workspace, 1)
        return planeList, localPlane, localRoot
    end

    -- ======================================================
    -- SISTEM ESP PLANE (HIGHLIGHT + NAMA BIRU / BOT)
    -- ======================================================
    local espContainer = Instance.new("Folder")
    espContainer.Name = "PK_WingsFight_EspPlane"
    local okParent = pcall(function() espContainer.Parent = CoreGui end)
    if not okParent or not espContainer.Parent then
        espContainer.Parent = player:WaitForChild("PlayerGui")
    end

    local espEntries = {}

    local function destroyEspEntry(key)
        local entry = espEntries[key]
        if entry then
            if entry.Billboard then pcall(function() entry.Billboard:Destroy() end) end
            if entry.Highlight then pcall(function() entry.Highlight:Destroy() end) end
            espEntries[key] = nil
        end
    end

    local function renderEspPlanes(planes, localRoot)
        if not state.EspEnabled then
            for key in pairs(espEntries) do
                destroyEspEntry(key)
            end
            return
        end

        local validKeys = {}
        local myPos = (localRoot and localRoot.Parent) and localRoot.Position or nil

        for _, unit in ipairs(planes) do
            if unit.Root and unit.Root.Parent and unit.Model and unit.Model.Parent then
                validKeys[unit.Key] = true
                local entry = espEntries[unit.Key]

                if not entry then
                    local bb = Instance.new("BillboardGui")
                    bb.Name = unit.Key .. "_Tag"
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = math.huge
                    bb.Size = UDim2.new(0, 220, 0, 24)
                    bb.StudsOffset = Vector3.new(0, 6, 0)
                    bb.ResetOnSpawn = false
                    bb.Parent = espContainer

                    local lbl = Instance.new("TextLabel", bb)
                    lbl.Name = "PlaneLabel"
                    lbl.Size = UDim2.new(1, 0, 1, 0)
                    lbl.BackgroundTransparency = 1
                    lbl.Font = Enum.Font.GothamBold
                    lbl.TextSize = 12
                    lbl.TextStrokeTransparency = 0.25
                    lbl.TextStrokeColor3 = Color3.fromRGB(6, 10, 16)

                    local hl = Instance.new("Highlight")
                    hl.Name = unit.Key .. "_Chams"
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.72
                    hl.OutlineTransparency = 0.1
                    hl.Parent = espContainer

                    entry = {
                        Billboard = bb,
                        Label = lbl,
                        Highlight = hl,
                    }
                    espEntries[unit.Key] = entry
                end

                local themeColor = unit.IsBot and COLOR_BOT_ORANGE or COLOR_PLAYER_BLUE

                entry.Billboard.Adornee = unit.Root
                if state.EspShowDistance and myPos then
                    local dist = math.floor((unit.Root.Position - myPos).Magnitude + 0.5)
                    entry.Label.Text = string.format("%s [%dm]", unit.Name, dist)
                else
                    entry.Label.Text = unit.Name
                end
                entry.Label.TextColor3 = themeColor

                entry.Highlight.Enabled = state.EspHighlight
                entry.Highlight.Adornee = unit.Model
                entry.Highlight.FillColor = themeColor
                entry.Highlight.OutlineColor = themeColor
            end
        end

        for key in pairs(espEntries) do
            if not validKeys[key] then
                destroyEspEntry(key)
            end
        end
    end

    -- ======================================================
    -- PEMILIHAN TARGET & PREDIKSI BALISTIK AUTOSHOOT
    -- ======================================================
    local function getLeadPosition(originPos, targetRoot)
        local tPos = targetRoot.Position
        local tVel = Vector3.zero
        pcall(function()
            tVel = targetRoot.AssemblyLinearVelocity
        end)
        local distance = (tPos - originPos).Magnitude
        local bulletTime = distance / math.max(150, state.BulletSpeed)
        return tPos + (tVel * bulletTime), distance
    end

    local function findBestTarget(planes, localRoot)
        local cam = Workspace.CurrentCamera
        if not cam then
            return nil, nil
        end

        local originPos = (localRoot and localRoot.Parent) and localRoot.Position or cam.CFrame.Position
        local camPos = cam.CFrame.Position
        local camLook = cam.CFrame.LookVector
        local minCosAngle = math.cos(math.rad(math.clamp(state.LockFovDegrees * 0.5, 5, 180)))

        local chosenUnit = nil
        local chosenLead = nil
        local bestScore = math.huge

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Root and unit.Root.Parent then
                local leadPos, dist = getLeadPosition(originPos, unit.Root)
                if dist <= state.MaxRange then
                    local toLead = (leadPos - camPos)
                    if toLead.Magnitude > 0.1 then
                        local dot = camLook:Dot(toLead.Unit)
                        if state.LockFovDegrees >= 180 or dot >= minCosAngle then
                            local angleWeight = (1 - math.clamp(dot, -1, 1)) * 1200
                            local score = dist + angleWeight
                            if score < bestScore then
                                bestScore = score
                                chosenUnit = unit
                                chosenLead = leadPos
                            end
                        end
                    end
                end
            end
        end

        return chosenUnit, chosenLead
    end

    -- Koreksi lintasan peluru fisik saat AutoShoot aktif
    ctx.TrackConnection(Workspace.DescendantAdded:Connect(function(obj)
        if not state.AutoShootEnabled or not currentTargetEntity or not currentTargetEntity.Root then
            return
        end
        if not obj:IsA("BasePart") then
            return
        end

        local nameLower = obj.Name:lower()
        local isBullet = nameLower:find("bullet", 1, true)
            or nameLower:find("shell", 1, true)
            or nameLower:find("tracer", 1, true)
            or nameLower:find("proj", 1, true)

        if not isBullet then
            return
        end

        task.defer(function()
            if not obj or not obj.Parent then return end
            local _, localRoot = resolveAircraftFromCharacter(player.Character)
            if not localRoot then return end

            if (obj.Position - localRoot.Position).Magnitude <= 90 then
                local tRoot = currentTargetEntity and currentTargetEntity.Root
                if tRoot and tRoot.Parent then
                    local targetPos = currentLeadPoint or tRoot.Position
                    local dir = targetPos - obj.Position
                    if dir.Magnitude > 0.1 then
                        local spd = state.BulletSpeed
                        pcall(function()
                            spd = math.max(obj.AssemblyLinearVelocity.Magnitude, state.BulletSpeed)
                            obj.CFrame = CFrame.new(obj.Position, targetPos)
                            obj.AssemblyLinearVelocity = dir.Unit * spd
                        end)
                    end
                end
            end
        end)
    end))

    -- ======================================================
    -- LOOP UTAMA: ESP PLANE & AUTOSHOOT
    -- ======================================================
    local espRefreshTimer = 0
    ctx.TrackConnection(RunService.RenderStepped:Connect(function(dt)
        local planes, _, localRoot = collectPlanes()

        -- 1. Pembaruan ESP Plane
        espRefreshTimer += dt
        if espRefreshTimer >= 0.1 then
            espRefreshTimer = 0
            renderEspPlanes(planes, localRoot)
        end

        -- 2. Eksekusi AutoShoot
        if not state.AutoShootEnabled then
            currentTargetEntity = nil
            currentLeadPoint = nil
            if isFiringHeld then
                setPrimaryFire(false)
            end
            return
        end

        local targetUnit, leadPos = findBestTarget(planes, localRoot)
        currentTargetEntity = targetUnit
        currentLeadPoint = leadPos

        if targetUnit and leadPos then
            if state.AutoAimLead then
                local cam = Workspace.CurrentCamera
                if cam then
                    local camPos = cam.CFrame.Position
                    local desiredCf = CFrame.lookAt(camPos, leadPos)
                    cam.CFrame = cam.CFrame:Lerp(desiredCf, math.clamp(state.AimSmoothness, 0.08, 0.85))
                end
            end
            setPrimaryFire(true)
        else
            setPrimaryFire(false)
        end
    end))

    -- ======================================================
    -- PEMBERSIHAN SAAT MODUL DIMATIKAN
    -- ======================================================
    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        setPrimaryFire(false)
        for key in pairs(espEntries) do
            destroyEspEntry(key)
        end
        if espContainer and espContainer.Parent then
            pcall(function() espContainer:Destroy() end)
        end
    end)
end
