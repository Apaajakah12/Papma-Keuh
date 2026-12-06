--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Auto Lock KERUSAKAN PARAH ke seluruh musuh
                       di layar (Raycast Lock + GC Weapon Extractor,
                       tanpa batas jarak, tanpa peluru & tanpa reload)
    2. Airplanes ESP : Nama Player aktif (biru) & Bot (BOT) (oranye)
                       beserta jarak meter (m)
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
    -- KONFIGURASI STATE (HANYA AUTO SHOOT & AIRPLANES ESP)
    -- ======================================================
    local state = {
        AutoShootEnabled = false,
        EspEnabled = true,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28
    local FIRE_INTERVAL     = 0.055

    local currentAimTarget = nil
    local isTapHolding = false
    local lastTrackedPlaneName = ""

    -- ======================================================
    -- KONTROL TAP KALIBRASI SINGKAT (HANYA SAAT BELUM TERKUNCI)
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

    local function triggerCalibrationTap()
        if isTapHolding then return end
        isTapHolding = true
        if type(mouse1press) == "function" then
            pcall(mouse1press)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
        end)
        task.delay(0.05, releaseCalibrationTap)
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU (BERSIH: HANYA 2 FITUR UTAMA)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • Lock Kerusakan Parah & Airplanes ESP Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Auto Kerusakan Parah semua musuh di layar (tanpa batas jarak)", false, function(v)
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

    -- ======================================================
    -- PEMETAAN PESAWAT LOKAL (6 LAPIS) & KOMPONEN KERUSAKAN PARAH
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

    -- Memilih komponen vital pesawat lawan agar tercatat sebagai KERUSAKAN PARAH
    local function getSevereDamagePart(model, fallbackRoot)
        if not model or not model.Parent then
            return fallbackRoot
        end
        local severeTargets = { "Engine", "Cockpit", "Pilot", "Fuselage", "Core", "Hitbox", "Body", "Main" }
        for _, partName in ipairs(severeTargets) do
            local found = model:FindFirstChild(partName, true)
            if found and found:IsA("BasePart") then
                return found
            end
        end
        -- Cari BasePart terbesar (badan utama pesawat) jika nama part di-obfuscate
        local biggestPart = fallbackRoot
        local maxVol = 0
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("BasePart") and desc.CanCollide then
                local vol = desc.Size.X * desc.Size.Y * desc.Size.Z
                if vol > maxVol then
                    maxVol = vol
                    biggestPart = desc
                end
            end
        end
        return biggestPart or fallbackRoot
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
    -- AUTO SHOOT ENGINE (RAYCAST REDIRECT + SEVERE DAMAGE LOCK)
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
        "camera", "sound", "music", "tutorial", "smoke", "asap"
    }

    local function isSafeWeaponRemote(remote)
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

    local sharedEngine = (type(getgenv) == "function" and getgenv()._PK_WingsFightSevereV8) or {
        HitRemote = nil,
        HitRemoteName = nil,
        HitRemoteClass = nil,
        HitArgsTemplate = nil,
        PacketPriorityScore = -1,
        CapturedOriginPos = Vector3.zero,
        CapturedHitPos = Vector3.zero,
        PlaneArchetype = "",
        HookInstalled = false,
        IsReplaying = false,
    }
    if type(getgenv) == "function" then
        getgenv()._PK_WingsFightSevereV8 = sharedEngine
    end

    local function resetEngineLockForNewAircraft(newPlaneName)
        sharedEngine.HitRemote = nil
        sharedEngine.HitArgsTemplate = nil
        sharedEngine.PacketPriorityScore = -1
        sharedEngine.PlaneArchetype = newPlaneName or ""
    end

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
                if desc.Name == targetName and (not targetClass or desc.ClassName == targetClass) and isSafeWeaponRemote(desc) then
                    sharedEngine.HitRemote = desc
                    return desc
                end
            end
        end

        for _, desc in ipairs(ReplicatedStorage:GetDescendants()) do
            if desc.Name == targetName and (not targetClass or desc.ClassName == targetClass) and isSafeWeaponRemote(desc) then
                sharedEngine.HitRemote = desc
                return desc
            end
        end

        return nil
    end

    -- Menilai bobot paket agar mengunci paket KERUSAKAN PARAH (bukan efek ringan)
    local function evaluateDamagePacketScore(remote, args, localPlane)
        local score = 0
        local rLower = remote.Name:lower()
        if rLower:find("hit", 1, true) or rLower:find("damage", 1, true) or rLower:find("gun", 1, true) or rLower:find("weapon", 1, true) then
            score += 20
        end

        local foundEnemyModel = nil
        local foundEnemyPart = nil

        local function inspectVal(v)
            if typeof(v) == "Instance" then
                if v:IsA("Player") and v ~= player and v.Character then
                    foundEnemyModel = v.Character
                    foundEnemyPart = getModelMainPart(v.Character)
                    score += 15
                elseif v:IsDescendantOf(Workspace) then
                    if not (player.Character and v:IsDescendantOf(player.Character))
                        and not (localPlane and (v == localPlane or v:IsDescendantOf(localPlane)))
                    then
                        local topM = getTopModel(v)
                        if topM and topM ~= player.Character and topM ~= localPlane then
                            foundEnemyModel = topM
                            if v:IsA("BasePart") then
                                foundEnemyPart = v
                                local pName = v.Name:lower()
                                if pName:find("engine", 1, true) or pName:find("fuselage", 1, true)
                                    or pName:find("hitbox", 1, true) or pName:find("cockpit", 1, true)
                                    or pName:find("body", 1, true) or pName:find("main", 1, true)
                                then
                                    score += 35
                                else
                                    score += 15
                                end
                            else
                                foundEnemyPart = getModelMainPart(topM)
                                score += 20
                            end
                        end
                    end
                end
            elseif typeof(v) == "Vector3" then
                score += 5
            elseif type(v) == "string" then
                local sl = v:lower()
                if sl:find("crit", 1, true) or sl:find("severe", 1, true) or sl:find("heavy", 1, true)
                    or sl:find("engine", 1, true) or sl:find("hit", 1, true) or sl:find("shuriken", 1, true)
                then
                    score += 25
                end
            elseif type(v) == "table" then
                for _, tv in pairs(v) do
                    inspectVal(tv)
                end
            end
        end

        for _, arg in ipairs(args) do
            inspectVal(arg)
        end

        if not foundEnemyModel then
            return -1, nil, nil
        end
        return score, foundEnemyModel, foundEnemyPart
    end

    local function onClientFireRemote(remote, method, args)
        if sharedEngine.IsReplaying then return end
        if method ~= "FireServer" and method ~= "InvokeServer" then return end
        if not isSafeWeaponRemote(remote) then return end

        local localPlane = resolveLocalAircraft()
        local score, enemyModel, enemyPart = evaluateDamagePacketScore(remote, args, localPlane)
        if enemyModel and score > sharedEngine.PacketPriorityScore then
            local cam = Workspace.CurrentCamera
            sharedEngine.HitRemote = remote
            sharedEngine.HitRemoteName = remote.Name
            sharedEngine.HitRemoteClass = remote.ClassName
            sharedEngine.HitArgsTemplate = args
            sharedEngine.PacketPriorityScore = score
            sharedEngine.CapturedOriginPos = cam and cam.CFrame.Position or Vector3.zero
            sharedEngine.CapturedHitPos = (enemyPart and enemyPart.Position) or Vector3.zero
            sharedEngine.PlaneArchetype = localPlane and localPlane.Name or sharedEngine.PlaneArchetype
            releaseCalibrationTap()
        end
    end

    -- Hook Namecall + Raycast Redirect (Membelokkan sinar tembakan kalibrasi langsung ke Engine/Fuselage musuh)
    if not sharedEngine.HookInstalled then
        sharedEngine.HookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    if not checkcaller() then
                        if method == "FireServer" or method == "InvokeServer" then
                            local args = { ... }
                            pcall(onClientFireRemote, self, method, args)
                        elseif self == Workspace and method == "Raycast" then
                            -- Saat kalibrasi awal aktif, belokkan Raycast senjata langsung ke pusat pesawat musuh
                            if state.AutoShootEnabled and currentAimTarget and currentAimTarget.Model and currentAimTarget.Model.Parent then
                                local origin, direction, rayParams = ...
                                if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 50 then
                                    local targetPart = getSevereDamagePart(currentAimTarget.Model, currentAimTarget.Root)
                                    if targetPart and targetPart.Parent then
                                        local toTarget = targetPart.Position - origin
                                        if toTarget.Magnitude > 1 then
                                            local newDir = toTarget.Unit * math.max(direction.Magnitude, toTarget.Magnitude + 25)
                                            return oldNamecall(self, origin, newDir, rayParams)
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

    -- Menyisipkan angka/teks kerusakan parah apabila template menggunakan payload bertipe table
    local function enhanceTableForSevereDamage(tbl, targetUnit, severePart, localPlane, hitPos, currentOrigin, dirUnit)
        local sub = {}
        local capturedOrigin = sharedEngine.CapturedOriginPos
        local capturedHit = sharedEngine.CapturedHitPos

        for tk, tv in pairs(tbl) do
            local keyLower = tostring(tk):lower()
            if typeof(tv) == "Instance" then
                if tv:IsA("Player") and tv ~= player then
                    sub[tk] = targetUnit.Owner or tv
                elseif localPlane and (tv == localPlane or tv:IsDescendantOf(localPlane)) then
                    sub[tk] = (tv == localPlane) and localPlane or (localPlane:FindFirstChild(tv.Name, true) or tv)
                elseif tv:IsA("Model") then
                    sub[tk] = targetUnit.Model
                elseif tv:IsA("BasePart") then
                    sub[tk] = severePart
                else
                    sub[tk] = tv
                end
            elseif typeof(tv) == "Vector3" then
                if keyLower:find("norm", 1, true) or math.abs(tv.Magnitude - 1) < 0.05 then
                    sub[tk] = -dirUnit
                elseif keyLower:find("orig", 1, true) or keyLower:find("start", 1, true) or (capturedOrigin and (tv - capturedOrigin).Magnitude < 160) then
                    sub[tk] = currentOrigin
                else
                    sub[tk] = hitPos
                end
            elseif typeof(tv) == "CFrame" then
                sub[tk] = CFrame.new(hitPos)
            elseif type(tv) == "table" then
                sub[tk] = enhanceTableForSevereDamage(tv, targetUnit, severePart, localPlane, hitPos, currentOrigin, dirUnit)
            else
                sub[tk] = tv
            end
        end
        return sub
    end

    local function buildSeverePayload(val, targetUnit, severePart, localPlane, currentOrigin)
        local targetModel = targetUnit.Model
        local hitPos = severePart.Position
        local toTarget = hitPos - currentOrigin
        local dirUnit = (toTarget.Magnitude > 0.1) and toTarget.Unit or Vector3.new(0, 0, -1)
        local capturedOrigin = sharedEngine.CapturedOriginPos
        local capturedHit = sharedEngine.CapturedHitPos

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
                return severePart
            end
            return val
        elseif typeof(val) == "Vector3" then
            if math.abs(val.Magnitude - 1) < 0.05 then
                return -dirUnit
            elseif capturedHit and (val - capturedHit).Magnitude < 160 then
                return hitPos
            elseif capturedOrigin and (val - capturedOrigin).Magnitude < 160 then
                return currentOrigin
            else
                return hitPos
            end
        elseif typeof(val) == "CFrame" then
            if capturedOrigin and (val.Position - capturedOrigin).Magnitude < 160 then
                return CFrame.lookAt(currentOrigin, hitPos)
            else
                return CFrame.new(hitPos)
            end
        elseif type(val) == "table" then
            return enhanceTableForSevereDamage(val, targetUnit, severePart, localPlane, hitPos, currentOrigin, dirUnit)
        end

        return val
    end

    local function sendSevereDamage(targetUnit, localPlane)
        local remote = resolveActiveHitRemote(localPlane)
        local template = sharedEngine.HitArgsTemplate
        if not remote or not remote.Parent or type(template) ~= "table" then
            return
        end
        if not targetUnit or not targetUnit.Model or not targetUnit.Model.Parent then
            return
        end

        local severePart = getSevereDamagePart(targetUnit.Model, targetUnit.Root)
        if not severePart or not severePart.Parent then
            return
        end

        local cam = Workspace.CurrentCamera
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local currentOrigin = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or Vector3.zero

        local clonedArgs = {}
        for i, v in ipairs(template) do
            clonedArgs[i] = buildSeverePayload(v, targetUnit, severePart, localPlane, currentOrigin)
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
    -- LOOP UTAMA: AIRPLANES ESP & SEVERE DAMAGE AUTO SHOOT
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
                statusBannerLbl.Text = "Menunggu pesawat masuk ke arena..."
            end
            return
        end

        if localPlane.Name ~= lastTrackedPlaneName then
            lastTrackedPlaneName = localPlane.Name
            if sharedEngine.PlaneArchetype ~= "" and sharedEngine.PlaneArchetype ~= localPlane.Name then
                resetEngineLockForNewAircraft(localPlane.Name)
            end
        end

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local localRoot = getModelMainPart(localPlane)
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local onScreenEnemies = {}

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                local screenPos, isVisibleOnScreen = cam:WorldToViewportPoint(unit.Root.Position)
                if isVisibleOnScreen and screenPos.Z > 0 then
                    table.insert(onScreenEnemies, {
                        Unit = unit,
                        Distance = (unit.Root.Position - originPos).Magnitude,
                    })
                end
            end
        end

        table.sort(onScreenEnemies, function(a, b)
            return a.Distance < b.Distance
        end)

        currentAimTarget = onScreenEnemies[1] and onScreenEnemies[1].Unit or nil

        local activeRemote = resolveActiveHitRemote(localPlane)
        local isCalibrated = (activeRemote ~= nil) and (type(sharedEngine.HitArgsTemplate) == "table")

        if not isCalibrated then
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = string.format(
                    "Locking Kerusakan Parah [%s] • Musuh di layar: %d",
                    localPlane.Name,
                    #onScreenEnemies
                )
            end

            calibrationCooldown -= dt
            if #onScreenEnemies > 0 and calibrationCooldown <= 0 then
                calibrationCooldown = 0.45
                triggerCalibrationTap()
            end
            return
        end

        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "LOCK KERUSAKAN PARAH [%s] • Target di layar: %d pesawat",
                localPlane.Name,
                #onScreenEnemies
            )
        end

        fireTimer += dt
        if fireTimer < FIRE_INTERVAL then
            return
        end
        fireTimer = 0

        if #onScreenEnemies == 0 then
            return
        end

        local batchCount = math.min(#onScreenEnemies, 8)
        for i = 1, batchCount do
            sendSevereDamage(onScreenEnemies[i].Unit, localPlane)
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
