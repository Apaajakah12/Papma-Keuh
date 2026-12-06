--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Menembak & memberi kerusakan otomatis ke
                       semua musuh di layar TANPA pencet tombol
                       tembak & TANPA peluru fisik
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
    local FIRE_INTERVAL     = 0.06

    local lastTrackedPlaneName = ""

    -- ======================================================
    -- ANTARMUKA TAB MENU (BERSIH: HANYA 2 FITUR UTAMA)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • True Auto Shoot (No Click) & Airplanes ESP Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Otomatis serang musuh di layar tanpa pencet tembak & tanpa peluru", false, function(v)
        state.AutoShootEnabled = v
        if not v and statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Accent
            statusBannerLbl.Text = "Auto Shoot: Nonaktif • Airplanes ESP berjalan."
        end
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    -- ======================================================
    -- PEMETAAN PESAWAT LOKAL & KOMPONEN KERUSAKAN PARAH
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
    -- TRUE AUTO SHOOT ENGINE (TANPA KLIK TEMBAK & TANPA PELURU)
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

    local WEAPON_SCORE_KEYWORDS = {
        "hit", "damage", "shoot", "fire", "bullet", "gun", "weapon",
        "attack", "combat", "shuriken", "kunai", "rocket", "missile", "proj"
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

    local function getWeaponRemoteScore(remote)
        local fullLower = remote:GetFullName():lower()
        local score = 0
        if remote:IsA("UnreliableRemoteEvent") then
            score += 6
        end
        for _, kw in ipairs(WEAPON_SCORE_KEYWORDS) do
            if fullLower:find(kw, 1, true) then
                score += 12
            end
        end
        return score
    end

    local sharedEngine = (type(getgenv) == "function" and getgenv()._PK_WingsFightTrueAutoV9) or {
        HitRemote = nil,
        HitRemoteName = nil,
        HitRemoteClass = nil,
        HitArgsTemplate = nil,
        PacketPriorityScore = -1,
        CapturedOriginPos = Vector3.zero,
        CapturedHitPos = Vector3.zero,
        GcPairs = {},
        HookInstalled = false,
        IsReplaying = false,
    }
    if type(getgenv) == "function" then
        getgenv()._PK_WingsFightTrueAutoV9 = sharedEngine
    end

    local function resetTemplateForAircraft(planeName)
        sharedEngine.HitArgsTemplate = nil
        sharedEngine.PacketPriorityScore = -1
        lastTrackedPlaneName = planeName or ""
    end

    local function resolveActiveHitRemote(localPlane)
        if sharedEngine.HitRemote and sharedEngine.HitRemote.Parent then
            return sharedEngine.HitRemote
        end
        if sharedEngine.HitRemoteName then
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
        end

        local bestRemote = nil
        local bestScore = -1
        local function scan(container)
            if not container then return end
            for _, desc in ipairs(container:GetDescendants()) do
                if isSafeWeaponRemote(desc) then
                    local s = getWeaponRemoteScore(desc)
                    if s > bestScore then
                        bestScore = s
                        bestRemote = desc
                    end
                end
            end
        end
        scan(localPlane)
        scan(ReplicatedStorage)
        if bestRemote and bestScore > 0 then
            sharedEngine.HitRemote = bestRemote
            sharedEngine.HitRemoteName = bestRemote.Name
            sharedEngine.HitRemoteClass = bestRemote.ClassName
        end
        return bestRemote
    end

    -- Ekstrak pasangan Remote + perintah senjata langsung dari memori klien (getgc) tanpa menekan tombol tembak
    local function scanWeaponRemotesFromGc()
        if type(getgc) ~= "function" then return end
        pcall(function()
            local existingMap = {}
            for _, entry in ipairs(sharedEngine.GcPairs) do
                if entry.Remote then
                    existingMap[entry.Remote] = entry
                end
            end

            for _, fn in ipairs(getgc(false)) do
                if type(fn) == "function" and islclosure and islclosure(fn) and type(debug.getupvalues) == "function" then
                    local okUps, ups = pcall(debug.getupvalues, fn)
                    if okUps and type(ups) == "table" then
                        local foundRemotes = {}
                        for _, u in pairs(ups) do
                            if isSafeWeaponRemote(u) and getWeaponRemoteScore(u) > 0 then
                                table.insert(foundRemotes, u)
                            end
                        end

                        if #foundRemotes > 0 and type(debug.getconstants) == "function" then
                            local okConsts, consts = pcall(debug.getconstants, fn)
                            local actions = {}
                            if okConsts and type(consts) == "table" then
                                for _, c in pairs(consts) do
                                    if type(c) == "string" and #c >= 2 and #c <= 26 then
                                        local cl = c:lower()
                                        for _, kw in ipairs(WEAPON_SCORE_KEYWORDS) do
                                            if cl:find(kw, 1, true) then
                                                table.insert(actions, c)
                                                break
                                            end
                                        end
                                    end
                                end
                            end

                            for _, re in ipairs(foundRemotes) do
                                local entry = existingMap[re]
                                if not entry then
                                    entry = { Remote = re, Actions = {} }
                                    existingMap[re] = entry
                                    table.insert(sharedEngine.GcPairs, entry)
                                end
                                for _, act in ipairs(actions) do
                                    if not table.find(entry.Actions, act) then
                                        table.insert(entry.Actions, act)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
    end

    scanWeaponRemotesFromGc()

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

    local function dispatchRemotePayload(remote, args)
        if not remote or not remote.Parent then return end
        sharedEngine.IsReplaying = true
        if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
            pcall(function()
                remote:FireServer(table.unpack(args))
            end)
        elseif remote:IsA("RemoteFunction") then
            task.spawn(function()
                pcall(function()
                    remote:InvokeServer(table.unpack(args))
                end)
            end)
        end
        sharedEngine.IsReplaying = false
    end

    local function buildTemplateArg(val, targetUnit, severePart, localPlane, currentOrigin)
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
                return (val == localPlane) and localPlane or (localPlane:FindFirstChild(val.Name, true) or val)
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
            local sub = {}
            for tk, tv in pairs(val) do
                local keyLower = tostring(tk):lower()
                if typeof(tv) == "Vector3" and (keyLower:find("norm", 1, true) or math.abs(tv.Magnitude - 1) < 0.05) then
                    sub[tk] = -dirUnit
                else
                    sub[tk] = buildTemplateArg(tv, targetUnit, severePart, localPlane, currentOrigin)
                end
            end
            return sub
        end

        return val
    end

    -- Menembakkan kerusakan otomatis ke musuh tanpa pernah menekan tombol tembak & tanpa mengeluarkan peluru
    local function sendTrueAutoShoot(targetUnit, localPlane)
        if not targetUnit or not targetUnit.Model or not targetUnit.Model.Parent then
            return
        end

        local severePart = getSevereDamagePart(targetUnit.Model, targetUnit.Root)
        if not severePart or not severePart.Parent then
            return
        end

        local hitPos = severePart.Position
        local cam = Workspace.CurrentCamera
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local currentOrigin = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or Vector3.zero
        local toTarget = hitPos - currentOrigin
        local dirUnit = (toTarget.Magnitude > 0.1) and toTarget.Unit or Vector3.new(0, 0, -1)

        local remote = resolveActiveHitRemote(localPlane)

        -- 1. Jika template paket asli sudah tertangkap, kirimkan langsung
        if remote and type(sharedEngine.HitArgsTemplate) == "table" then
            local clonedArgs = {}
            for i, v in ipairs(sharedEngine.HitArgsTemplate) do
                clonedArgs[i] = buildTemplateArg(v, targetUnit, severePart, localPlane, currentOrigin)
            end
            dispatchRemotePayload(remote, clonedArgs)
            return
        end

        -- 2. Jika template belum tertangkap, kirim paket serangan langsung (tanpa klik LMB & tanpa peluru fisik)
        for _, pair in ipairs(sharedEngine.GcPairs) do
            if pair.Remote and pair.Remote.Parent then
                for _, act in ipairs(pair.Actions) do
                    dispatchRemotePayload(pair.Remote, { act, severePart, hitPos, -dirUnit })
                    dispatchRemotePayload(pair.Remote, { act, targetUnit.Model, severePart, hitPos })
                end
            end
        end

        if remote then
            dispatchRemotePayload(remote, { severePart, hitPos, -dirUnit })
            dispatchRemotePayload(remote, { targetUnit.Model, severePart, hitPos })
            dispatchRemotePayload(remote, { "Hit", severePart, hitPos, -dirUnit })
            dispatchRemotePayload(remote, {
                Target = severePart,
                Part = severePart,
                Model = targetUnit.Model,
                Position = hitPos,
                Normal = -dirUnit,
            })
        end
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & TRUE AUTO SHOOT
    -- ======================================================
    local espTimer = 0
    local fireTimer = 0

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local planes, localPlane = collectAirplanes()

        -- 1. Pembaruan Airplanes ESP
        espTimer += dt
        if espTimer >= 0.08 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        -- 2. Eksekusi Auto Shoot Murni (Tanpa Pencet Tembak & Tanpa Peluru)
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
            resetTemplateForAircraft(localPlane.Name)
            scanWeaponRemotesFromGc()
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

        if statusBannerLbl then
            local isLocked = (sharedEngine.HitRemote ~= nil) and (type(sharedEngine.HitArgsTemplate) == "table")
            statusBannerLbl.TextColor3 = isLocked and ctx.Theme.Success or ctx.Theme.Warning
            statusBannerLbl.Text = string.format(
                "Auto Shoot %s • Musuh di layar: %d pesawat",
                isLocked and "TERKUNCI" or "OTOMATIS",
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
            sendTrueAutoShoot(onScreenEnemies[i].Unit, localPlane)
        end
    end))

    -- ======================================================
    -- PEMBERSIHAN SAAT MODUL DIMATIKAN
    -- ======================================================
    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
