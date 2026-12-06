--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    1. Auto Shoot    : Serang otomatis seluruh pesawat musuh di layar
                       dari jarak dekat hingga 1.000m - 2.500m+,
                       tanpa peluru fisik, tanpa reload, & auto critical
    2. Airplanes ESP : Nama Player aktif (teks biru) + jarak (m)
                       & Nama Bot diakhiri (BOT) (teks oranye) + jarak (m)
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer

    -- ======================================================
    -- KONFIGURASI STATE FITUR
    -- ======================================================
    local state = {
        AutoShootEnabled = false,
        EspEnabled = true,
        CriticalPartFocus = true,
        HighlightEnabled = true,
        TeamCheck = true,
        MaxRangeMeters = 2200,
        HitsPerSecond = 18,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28

    local currentAimTarget = nil
    local isTapHolding = false

    -- ======================================================
    -- KONTROL TAP KALIBRASI TUNGGAL (HANYA SEKALI SAAT AWAL)
    -- ======================================================
    local function releaseCalibrationTap()
        if not isTapHolding then return end
        isTapHolding = false
        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
    end

    local function triggerSingleCalibrationTap()
        if isTapHolding then return end
        isTapHolding = true
        if type(mouse1press) == "function" then
            pcall(mouse1press)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        end)
        task.delay(0.03, releaseCalibrationTap)
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight Siap • Jarak Jauh 1000m+ & Airplanes ESP Aktif.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Fitur Utama")

    ctx.AddToggle(page, "Auto Shoot", "Auto kerusakan semua musuh di layar (jarak 1000m+ & tanpa peluru)", false, function(v)
        state.AutoShootEnabled = v
        if not v then
            currentAimTarget = nil
            releaseCalibrationTap()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Auto Shoot: Nonaktif • Airplanes ESP berjalan."
            end
        end
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    ctx.AddSectionHeader(page, "Pengaturan Jarak & Kerusakan")

    ctx.AddSlider(page, "Jarak Maksimal Auto Shoot", 500, 3500, 2200, "M", function(v)
        state.MaxRangeMeters = v
    end)

    ctx.AddSlider(page, "Kecepatan Serangan (DPS)", 8, 25, 18, "HIT/S", function(v)
        state.HitsPerSecond = v
    end)

    ctx.AddToggle(page, "Target Titik Kritis (Engine/Kokpit)", "Prioritaskan bagian vital lawan untuk Kerusakan Parah", true, function(v)
        state.CriticalPartFocus = v
    end)

    ctx.AddToggle(page, "Highlight Badan Pesawat", "Sorot siluet pesawat musuh agar terlihat dari jarak jauh", true, function(v)
        state.HighlightEnabled = v
    end)

    ctx.AddToggle(page, "Filter Rekan Tim (Team Check)", "Abaikan pesawat pemain/bot yang berada satu tim", true, function(v)
        state.TeamCheck = v
    end)

    -- ======================================================
    -- PEMETAAN MODEL PESAWAT LOKAL (6 LAPIS) & PESAWAT LAWAN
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
        local preferred = { "Hitbox", "Fuselage", "Body", "Main", "Engine", "HumanoidRootPart", "Seat", "VehicleSeat" }
        for _, pName in ipairs(preferred) do
            local found = model:FindFirstChild(pName, true)
            if found and found:IsA("BasePart") then
                return found
            end
        end
        return model:FindFirstChildWhichIsA("BasePart", true)
    end

    local function getCriticalTargetPart(model, fallbackPart)
        if not state.CriticalPartFocus or not model or not model.Parent then
            return fallbackPart
        end
        local vitalNames = { "Engine", "Cockpit", "Pilot", "Fuselage", "Core", "Hitbox", "Main", "Body" }
        for _, vName in ipairs(vitalNames) do
            local part = model:FindFirstChild(vName, true)
            if part and part:IsA("BasePart") then
                return part
            end
        end
        return fallbackPart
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
                local sameTeam = state.TeamCheck
                    and (player.Team ~= nil)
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
                local sameTeam = state.TeamCheck
                    and (player.Team ~= nil)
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

                item.Highlight.Enabled = state.HighlightEnabled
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
    -- AUTO SHOOT ENGINE (1000M+ VIRTUAL RAY + AUTO-REBIND)
    -- ======================================================
    local DANGEROUS_OR_NON_WEAPON_BLACKLIST = {
        "crash", "explode", "explosion", "destroy", "die", "death", "kill",
        "suicide", "reset", "respawn", "bail", "eject", "leave", "lobby",
        "menu", "spawn", "despawn", "collision", "terrain", "water", "ground",
        "stall", "fall", "buy", "shop", "purchase", "equip", "skin",
        "upgrade", "craft", "open", "crate", "spin", "code", "quest",
        "reward", "daily", "claim", "setting", "chat", "trade",
        "anticheat", "flag", "kick", "ban", "report", "move", "steer",
        "throttle", "cframe", "sync", "position", "velocity", "update",
        "camera", "sound", "music", "tutorial"
    }

    local function isSafeRemote(remote)
        if typeof(remote) ~= "Instance" then return false end
        if not (remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") or remote:IsA("RemoteFunction")) then
            return false
        end
        if not remote.Parent then return false end
        local nameLower = remote.Name:lower()
        for _, bad in ipairs(DANGEROUS_OR_NON_WEAPON_BLACKLIST) do
            if nameLower:find(bad, 1, true) then
                return false
            end
        end
        return true
    end

    local sharedEngine = (type(getgenv) == "function" and getgenv()._PK_WingsFightV5) or {
        HitRemote = nil,
        HitRemoteName = nil,
        HitRemoteClass = nil,
        HitArgsTemplate = nil,
        CapturedEnemyPos = nil,
        HookInstalled = false,
        IsReplaying = false,
    }
    if type(getgenv) == "function" then
        getgenv()._PK_WingsFightV5 = sharedEngine
    end

    -- Menyambungkan ulang remote secara otomatis setelah respawn tanpa mengeluarkan peluru
    local function resolveActiveHitRemote(localPlane)
        if sharedEngine.HitRemote and sharedEngine.HitRemote.Parent then
            return sharedEngine.HitRemote
        end
        if not sharedEngine.HitRemoteName then
            return nil
        end

        local targetName = sharedEngine.HitRemoteName
        local targetClass = sharedEngine.HitRemoteClass

        if localPlane then
            for _, desc in ipairs(localPlane:GetDescendants()) do
                if desc.Name == targetName and (not targetClass or desc.ClassName == targetClass) and isSafeRemote(desc) then
                    sharedEngine.HitRemote = desc
                    return desc
                end
            end
        end

        for _, desc in ipairs(ReplicatedStorage:GetDescendants()) do
            if desc.Name == targetName and (not targetClass or desc.ClassName == targetClass) and isSafeRemote(desc) then
                sharedEngine.HitRemote = desc
                return desc
            end
        end

        return nil
    end

    ctx.AddActionButton(page, "Reset Kunci Auto Shoot", "Hapus kunci paket tembakan jika ingin kalibrasi ulang", "RESET", ctx.Theme.Warning, function()
        sharedEngine.HitRemote = nil
        sharedEngine.HitRemoteName = nil
        sharedEngine.HitRemoteClass = nil
        sharedEngine.HitArgsTemplate = nil
        sharedEngine.CapturedEnemyPos = nil
        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Accent
            statusBannerLbl.Text = "Kunci direset • Akan otomatis terkunci saat peluru pertama kena."
        end
    end)

    local function findEnemyTargetInArgs(args, localPlane)
        for _, v in ipairs(args) do
            if typeof(v) == "Instance" then
                if v:IsA("Player") and v ~= player and v.Character then
                    local part = getModelMainPart(v.Character)
                    return v.Character, part
                elseif v:IsDescendantOf(Workspace) then
                    if not (player.Character and v:IsDescendantOf(player.Character))
                        and not (localPlane and (v == localPlane or v:IsDescendantOf(localPlane)))
                    then
                        local topM = getTopModel(v)
                        if topM and topM ~= player.Character and topM ~= localPlane then
                            local part = v:IsA("BasePart") and v or getModelMainPart(topM)
                            return topM, part
                        end
                    end
                end
            elseif type(v) == "table" then
                for _, tv in pairs(v) do
                    if typeof(tv) == "Instance" and tv:IsDescendantOf(Workspace) then
                        if not (player.Character and tv:IsDescendantOf(player.Character))
                            and not (localPlane and (tv == localPlane or tv:IsDescendantOf(localPlane)))
                        then
                            local topM = getTopModel(tv)
                            if topM and topM ~= player.Character and topM ~= localPlane then
                                local part = tv:IsA("BasePart") and tv or getModelMainPart(topM)
                                return topM, part
                            end
                        end
                    end
                end
            end
        end
        return nil, nil
    end

    local function onClientFireRemote(remote, method, args)
        if sharedEngine.IsReplaying then return end
        if method ~= "FireServer" and method ~= "InvokeServer" then return end
        if not isSafeRemote(remote) then return end

        local localPlane = resolveLocalAircraft()
        local enemyModel, enemyPart = findEnemyTargetInArgs(args, localPlane)
        if enemyModel then
            sharedEngine.HitRemote = remote
            sharedEngine.HitRemoteName = remote.Name
            sharedEngine.HitRemoteClass = remote.ClassName
            sharedEngine.HitArgsTemplate = args
            sharedEngine.CapturedEnemyPos = (enemyPart and enemyPart.Position) or Vector3.zero
            releaseCalibrationTap()
        end
    end

    if not sharedEngine.HookInstalled then
        sharedEngine.HookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    if not checkcaller() and (method == "FireServer" or method == "InvokeServer") then
                        local args = { ... }
                        pcall(onClientFireRemote, self, method, args)
                    end
                    return oldNamecall(self, ...)
                end)
            end
        end)
    end

    -- Tangani peluru visual saat kalibrasi tunggal: belokkan ke target & sembunyikan efek visualnya
    ctx.TrackConnection(Workspace.DescendantAdded:Connect(function(inst)
        if not state.AutoShootEnabled or not inst:IsA("BasePart") then
            return
        end

        local lowerName = inst.Name:lower()
        local isProjectile = lowerName:find("bullet", 1, true)
            or lowerName:find("shell", 1, true)
            or lowerName:find("tracer", 1, true)
            or lowerName:find("proj", 1, true)

        if not isProjectile then
            return
        end

        task.defer(function()
            if not inst or not inst.Parent then return end
            local localPlane = resolveLocalAircraft()
            local localRoot = localPlane and getModelMainPart(localPlane)
            if not localRoot or (inst.Position - localRoot.Position).Magnitude > 95 then
                return
            end

            -- Sembunyikan peluru visual apabila terlanjur muncul saat kalibrasi
            if isTapHolding then
                pcall(function()
                    inst.Transparency = 1
                    for _, d in ipairs(inst:GetDescendants()) do
                        if d:IsA("Trail") or d:IsA("Beam") or d:IsA("ParticleEmitter") then
                            d.Enabled = false
                        end
                    end
                end)
            end

            if resolveActiveHitRemote(localPlane) == nil and currentAimTarget and currentAimTarget.Root then
                local tPart = getCriticalTargetPart(currentAimTarget.Model, currentAimTarget.Root)
                if tPart and tPart.Parent then
                    local dir = tPart.Position - inst.Position
                    if dir.Magnitude > 0.1 then
                        pcall(function()
                            local spd = math.max(inst.AssemblyLinearVelocity.Magnitude, 1400)
                            inst.CFrame = CFrame.new(inst.Position, tPart.Position)
                            inst.AssemblyLinearVelocity = dir.Unit * spd
                        end)
                    end
                end
            end
        end)
    end))

    -- ======================================================
    -- REKONSTRUKSI PAYLOAD JARAK JAUH (1000M+ VIRTUAL RAY)
    -- ======================================================
    local function buildLongRangePayload(val, targetUnit, targetPart, localPlane, virtualOrigin, dirUnit)
        local targetModel = targetUnit.Model
        local hitPos = targetPart.Position
        local capturedEnemyPos = sharedEngine.CapturedEnemyPos

        if typeof(val) == "Instance" then
            if val:IsA("Player") and val ~= player then
                return targetUnit.Owner or val
            elseif localPlane and (val == localPlane or val:IsDescendantOf(localPlane)) then
                if val == localPlane then
                    return localPlane
                end
                local matchingLocalPart = localPlane:FindFirstChild(val.Name, true)
                return matchingLocalPart or val
            elseif player.Character and (val == player.Character or val:IsDescendantOf(player.Character)) then
                return val
            elseif val:IsA("Model") then
                return targetModel
            elseif val:IsA("BasePart") then
                return targetPart
            end
            return val
        elseif typeof(val) == "Vector3" then
            if math.abs(val.Magnitude - 1) < 0.05 then
                return (val:Dot(dirUnit) < 0) and -dirUnit or dirUnit
            elseif capturedEnemyPos and (val - capturedEnemyPos).Magnitude < 140 then
                return hitPos
            else
                return virtualOrigin
            end
        elseif typeof(val) == "CFrame" then
            if capturedEnemyPos and (val.Position - capturedEnemyPos).Magnitude < 140 then
                return CFrame.new(hitPos)
            else
                return CFrame.lookAt(virtualOrigin, hitPos)
            end
        elseif type(val) == "table" then
            local sub = {}
            for tk, tv in pairs(val) do
                sub[tk] = buildLongRangePayload(tv, targetUnit, targetPart, localPlane, virtualOrigin, dirUnit)
            end
            return sub
        end

        return val
    end

    local function sendLongRangeHit(targetUnit, localPlane)
        local remote = resolveActiveHitRemote(localPlane)
        local template = sharedEngine.HitArgsTemplate
        if not remote or not remote.Parent or type(template) ~= "table" then
            return
        end
        if not targetUnit or not targetUnit.Root or not targetUnit.Root.Parent then
            return
        end

        local targetPart = getCriticalTargetPart(targetUnit.Model, targetUnit.Root)
        local hitPos = targetPart.Position

        local cam = Workspace.CurrentCamera
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local realOrigin = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or (hitPos - Vector3.new(0, 0, 35))

        local toTarget = hitPos - realOrigin
        local dirUnit = (toTarget.Magnitude > 0.1) and toTarget.Unit or Vector3.new(0, 0, -1)

        -- Asal sinar virtual 35 studs di depan target agar validasi jarak server lolos di 1000m - 3000m+
        local virtualOrigin = hitPos - (dirUnit * 35)

        local clonedArgs = {}
        for i, v in ipairs(template) do
            clonedArgs[i] = buildLongRangePayload(v, targetUnit, targetPart, localPlane, virtualOrigin, dirUnit)
        end

        sharedEngine.IsReplaying = true
        if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
            pcall(function()
                remote:FireServer(table.unpack(clonedArgs))
            end)
        elseif remote:IsA("RemoteFunction") then
            task.spawn(function()
                pcall(function()
                    remote:InvokeServer(table.unpack(clonedArgs))
                end)
            end)
        end
        sharedEngine.IsReplaying = false
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & LONG-RANGE AUTO SHOOT
    -- ======================================================
    local espTimer = 0
    local fireTimer = 0
    local calibrationCooldown = 0

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local planes, localPlane = collectAirplanes()

        -- 1. Pembaruan Airplanes ESP
        espTimer += dt
        if espTimer >= 0.08 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        -- 2. Eksekusi Auto Shoot
        if not state.AutoShootEnabled then
            return
        end

        if not localPlane then
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu pesawat masuk ke arena pertandingan..."
            end
            return
        end

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local localRoot = getModelMainPart(localPlane)
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local maxStuds = state.MaxRangeMeters / STUDS_TO_METERS
        local onScreenEnemies = {}

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                local distStuds = (unit.Root.Position - originPos).Magnitude
                if distStuds <= maxStuds then
                    local screenPos, isVisibleOnScreen = cam:WorldToViewportPoint(unit.Root.Position)
                    if isVisibleOnScreen and screenPos.Z > 0 then
                        table.insert(onScreenEnemies, {
                            Unit = unit,
                            Distance = distStuds,
                        })
                    end
                end
            end
        end

        table.sort(onScreenEnemies, function(a, b)
            return a.Distance < b.Distance
        end)

        currentAimTarget = onScreenEnemies[1] and onScreenEnemies[1].Unit or nil
        local activeRemote = resolveActiveHitRemote(localPlane)

        -- Kalibrasi tunggal otomatis hanya jika remote belum pernah terkunci sama sekali
        if not activeRemote then
            local nearestMeters = onScreenEnemies[1]
                and math.floor((onScreenEnemies[1].Distance * STUDS_TO_METERS) + 0.5)
                or nil

            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                if nearestMeters and nearestMeters > 340 then
                    statusBannerLbl.Text = string.format(
                        "Kalibrasi 1x: Dekati 1 musuh <= 340m (terdekat: %d m) atau klik LMB 1x",
                        nearestMeters
                    )
                else
                    statusBannerLbl.Text = string.format(
                        "Mengunci paket senjata • Musuh di layar: %d pesawat",
                        #onScreenEnemies
                    )
                end
            end

            calibrationCooldown -= dt
            if onScreenEnemies[1] and (onScreenEnemies[1].Distance * STUDS_TO_METERS) <= 350 and calibrationCooldown <= 0 then
                calibrationCooldown = 0.65
                triggerSingleCalibrationTap()
            end
            return
        end

        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "Auto Shoot AKTIF [%s • %dM] • Target di layar: %d",
                activeRemote.Name,
                state.MaxRangeMeters,
                #onScreenEnemies
            )
        end

        local interval = 1 / math.clamp(state.HitsPerSecond, 5, 30)
        fireTimer += dt
        if fireTimer < interval then
            return
        end
        fireTimer = 0

        if #onScreenEnemies == 0 then
            return
        end

        local batchCount = math.min(#onScreenEnemies, 8)
        for i = 1, batchCount do
            sendLongRangeHit(onScreenEnemies[i].Unit, localPlane)
        end
    end))

    -- ======================================================
    -- PEMBERSIHAN SAAT MODUL DIMATIKAN
    -- ======================================================
    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        currentAimTarget = nil
        releaseCalibrationTap()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
