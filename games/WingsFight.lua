--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    1. Auto Shoot    : Serang otomatis seluruh pesawat musuh di layar
                       (tanpa peluru fisik, tanpa batas ammo/reload)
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
        HighlightEnabled = true,
        TeamCheck = true,
        MaxRangeMeters = 2500,
        FireInterval = 0.08,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight Siap • Aktifkan Auto Shoot untuk menyerang semua musuh di layar.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Fitur Utama")

    ctx.AddToggle(page, "Auto Shoot", "Auto kerusakan semua musuh di layar (tanpa peluru & tanpa reload)", false, function(v)
        state.AutoShootEnabled = v
        if not v and statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Accent
            statusBannerLbl.Text = "Auto Shoot: Nonaktif • Airplanes ESP berjalan."
        end
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    ctx.AddSectionHeader(page, "Pengaturan Jarak & Tampilan")

    ctx.AddSlider(page, "Jarak Maksimal Auto Shoot", 300, 4500, 2500, "M", function(v)
        state.MaxRangeMeters = v
    end)

    ctx.AddToggle(page, "Highlight Badan Pesawat", "Sorot siluet pesawat musuh agar terlihat dari jarak jauh", true, function(v)
        state.HighlightEnabled = v
    end)

    ctx.AddToggle(page, "Filter Rekan Tim (Team Check)", "Abaikan pesawat pemain/bot yang berada satu tim", true, function(v)
        state.TeamCheck = v
    end)

    -- ======================================================
    -- PEMETAAN MODEL PESAWAT LOKAL, PLAYER & BOT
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
                    if val == plr.Name or val == plr.DisplayName or val == plr.UserId then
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

        local localPlane = nil
        if player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.SeatPart then
                local m = hum.SeatPart:FindFirstAncestorOfClass("Model")
                while m and m.Parent and m.Parent ~= Workspace and not m.PrimaryPart do
                    local up = m.Parent:FindFirstAncestorOfClass("Model")
                    if up then m = up else break end
                end
                if m and m ~= player.Character then
                    localPlane = m
                end
            end
        end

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
            if not ownerPlr and camPos and (root.Position - camPos).Magnitude < 42 then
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
    -- AUTO SHOOT ENGINE (FIXED REMOTE FILTER + GC + TRAFFIC LEARNER)
    -- ======================================================
    local NON_COMBAT_NAME_BLACKLIST = {
        "buy", "shop", "purchase", "equip", "spawn", "skin",
        "code", "quest", "reward", "daily", "setting", "chat",
        "trade", "crate", "spin", "anticheat", "flag", "kick", "ban",
        "steer", "throttle", "camera", "sound", "music", "tutorial"
    }

    local PRIORITY_REMOTE_KEYWORDS = {
        "hit", "damage", "shoot", "fire", "bullet", "gun", "machine",
        "weapon", "attack", "deal", "combat", "hurt", "plane", "ray", "cast", "re"
    }

    -- Hanya cek remote.Name (BUKAN GetFullName agar "ReplicatedStorage" tidak terblokir!)
    local function isAllowedCombatRemote(remote)
        if not remote or not remote.Parent then return false end
        local nameLower = remote.Name:lower()
        for _, bad in ipairs(NON_COMBAT_NAME_BLACKLIST) do
            if nameLower:find(bad, 1, true) then
                return false
            end
        end
        return true
    end

    local function getRemotePriority(remote)
        local fullLower = remote:GetFullName():lower()
        local score = 0
        for _, kw in ipairs(PRIORITY_REMOTE_KEYWORDS) do
            if fullLower:find(kw, 1, true) then
                score += 10
            end
        end
        return score
    end

    local sharedEngine = (getgenv and getgenv()._PK_WingsFightEngineV2) or {
        LearnedRemote = nil,
        LearnedArgs = nil,
        GcPairs = {}, -- { Remote = re, Actions = { "Hit", ... } }
        HookInstalled = false,
    }
    if getgenv then
        getgenv()._PK_WingsFightEngineV2 = sharedEngine
    end

    -- Penyadap Trafik Keluar untuk menangkap paket asli game secara otomatis
    local function inspectOutgoingPacket(remote, args)
        if typeof(remote) ~= "Instance" or not remote:IsA("RemoteEvent") then
            return
        end
        if not isAllowedCombatRemote(remote) then
            return
        end

        local hasTargetInstance = false
        for _, v in ipairs(args) do
            if typeof(v) == "Instance" then
                if v:IsA("Player") and v ~= player then
                    hasTargetInstance = true
                    break
                elseif v:IsDescendantOf(Workspace) and (not player.Character or not v:IsDescendantOf(player.Character)) then
                    hasTargetInstance = true
                    break
                end
            elseif type(v) == "table" then
                for _, tv in pairs(v) do
                    if typeof(tv) == "Instance" and tv:IsDescendantOf(Workspace) then
                        hasTargetInstance = true
                        break
                    end
                end
            end
        end

        if hasTargetInstance then
            sharedEngine.LearnedRemote = remote
            sharedEngine.LearnedArgs = args
        end
    end

    if not sharedEngine.HookInstalled then
        sharedEngine.HookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    if not checkcaller() and method == "FireServer" then
                        local args = { ... }
                        pcall(inspectOutgoingPacket, self, args)
                    end
                    return oldNamecall(self, ...)
                end)
            end
        end)

        pcall(function()
            if type(hookfunction) == "function" then
                local dummy = Instance.new("RemoteEvent")
                local rawFire = dummy.FireServer
                local oldFireServer
                oldFireServer = hookfunction(rawFire, function(self, ...)
                    if not checkcaller() then
                        local args = { ... }
                        pcall(inspectOutgoingPacket, self, args)
                    end
                    return oldFireServer(self, ...)
                end)
            end
        end)
    end

    -- Ekstraksi Pasangan RemoteEvent + String Perintah dari Memori Klien (getgc)
    local function extractWeaponPairsFromMemory()
        if type(getgc) ~= "function" then return end
        pcall(function()
            local pairMap = {}
            for _, p in ipairs(sharedEngine.GcPairs) do
                if p.Remote then
                    pairMap[p.Remote] = p
                end
            end

            for _, fn in ipairs(getgc(false)) do
                if type(fn) == "function" and islclosure and islclosure(fn) then
                    local okUps, ups = pcall(debug.getupvalues, fn)
                    if okUps and type(ups) == "table" then
                        local foundRemotes = {}
                        for _, u in pairs(ups) do
                            if typeof(u) == "Instance" and u:IsA("RemoteEvent") and isAllowedCombatRemote(u) then
                                table.insert(foundRemotes, u)
                            end
                        end

                        if #foundRemotes > 0 and type(debug.getconstants) == "function" then
                            local okConsts, consts = pcall(debug.getconstants, fn)
                            local actionStrings = {}
                            local hasCombatHint = false

                            if okConsts and type(consts) == "table" then
                                for _, c in pairs(consts) do
                                    if type(c) == "string" and #c >= 2 and #c <= 28 then
                                        local cl = c:lower()
                                        if cl:find("hit", 1, true)
                                            or cl:find("damage", 1, true)
                                            or cl:find("shoot", 1, true)
                                            or cl:find("fire", 1, true)
                                            or cl:find("bullet", 1, true)
                                            or cl:find("machine", 1, true)
                                            or cl:find("gun", 1, true)
                                            or cl:find("weapon", 1, true)
                                            or cl:find("attack", 1, true)
                                        then
                                            hasCombatHint = true
                                            table.insert(actionStrings, c)
                                        end
                                    end
                                end
                            end

                            if hasCombatHint then
                                for _, re in ipairs(foundRemotes) do
                                    local entry = pairMap[re]
                                    if not entry then
                                        entry = { Remote = re, Actions = {} }
                                        pairMap[re] = entry
                                        table.insert(sharedEngine.GcPairs, entry)
                                    end
                                    for _, act in ipairs(actionStrings) do
                                        if not table.find(entry.Actions, act) then
                                            table.insert(entry.Actions, act)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
    end

    extractWeaponPairsFromMemory()

    local candidateRemotes = {}
    local function rebuildCandidateRemotes(localPlane)
        table.clear(candidateRemotes)
        local seen = {}

        local function addRemote(inst)
            if inst and inst:IsA("RemoteEvent") and not seen[inst] and isAllowedCombatRemote(inst) then
                seen[inst] = true
                table.insert(candidateRemotes, inst)
            end
        end

        for _, pair in ipairs(sharedEngine.GcPairs) do
            addRemote(pair.Remote)
        end

        for _, desc in ipairs(ReplicatedStorage:GetDescendants()) do
            if desc:IsA("RemoteEvent") then
                addRemote(desc)
            end
        end

        if localPlane then
            for _, desc in ipairs(localPlane:GetDescendants()) do
                if desc:IsA("RemoteEvent") then
                    addRemote(desc)
                end
            end
        end

        table.sort(candidateRemotes, function(a, b)
            return getRemotePriority(a) > getRemotePriority(b)
        end)
    end

    local function cloneAndInjectTarget(templateArgs, targetUnit, localPlane)
        local targetPart = targetUnit.Root
        local targetModel = targetUnit.Model
        local hitPos = targetPart.Position
        local cloned = {}

        for i, v in ipairs(templateArgs) do
            if typeof(v) == "Instance" then
                if v:IsA("Player") and v ~= player then
                    cloned[i] = targetUnit.Owner or v
                elseif localPlane and (v == localPlane or v:IsDescendantOf(localPlane)) then
                    cloned[i] = v
                elseif v:IsA("Model") then
                    cloned[i] = targetModel
                elseif v:IsA("BasePart") then
                    cloned[i] = targetPart
                else
                    cloned[i] = v
                end
            elseif typeof(v) == "Vector3" then
                cloned[i] = (v.Magnitude > 5) and hitPos or v
            elseif typeof(v) == "CFrame" then
                cloned[i] = CFrame.new(hitPos)
            elseif type(v) == "table" then
                local sub = {}
                for tk, tv in pairs(v) do
                    if typeof(tv) == "Instance" then
                        if tv:IsA("Model") then sub[tk] = targetModel
                        elseif tv:IsA("BasePart") then sub[tk] = targetPart
                        elseif tv:IsA("Player") and tv ~= player then sub[tk] = targetUnit.Owner or tv
                        else sub[tk] = tv end
                    elseif typeof(tv) == "Vector3" and tv.Magnitude > 5 then
                        sub[tk] = hitPos
                    else
                        sub[tk] = tv
                    end
                end
                cloned[i] = sub
            else
                cloned[i] = v
            end
        end
        return cloned
    end

    local function dispatchDamageToTarget(targetUnit, localPlane)
        if not targetUnit or not targetUnit.Root or not targetUnit.Root.Parent then
            return
        end

        local targetPart = targetUnit.Root
        local targetModel = targetUnit.Model
        local hitPos = targetPart.Position
        local normalVec = Vector3.new(0, 1, 0)

        -- 1. Mode Terkalibrasi (100% sesuai paket asli game yang tertangkap)
        if sharedEngine.LearnedRemote and sharedEngine.LearnedRemote.Parent and type(sharedEngine.LearnedArgs) == "table" then
            local payload = cloneAndInjectTarget(sharedEngine.LearnedArgs, targetUnit, localPlane)
            pcall(function()
                sharedEngine.LearnedRemote:FireServer(table.unpack(payload))
            end)
            return
        end

        -- 2. Eksekusi Pasangan Remote + Action String yang ditemukan dari memori (getgc)
        for _, pair in ipairs(sharedEngine.GcPairs) do
            local re = pair.Remote
            if re and re.Parent then
                for _, actionStr in ipairs(pair.Actions) do
                    pcall(function() re:FireServer(actionStr, targetPart, hitPos) end)
                    pcall(function() re:FireServer(actionStr, targetModel, targetPart, hitPos) end)
                    pcall(function() re:FireServer(actionStr, targetModel) end)
                    pcall(function() re:FireServer(actionStr, { Target = targetPart, Model = targetModel, Position = hitPos }) end)
                end
            end
        end

        -- 3. Pengiriman Multi-Signature (Instance, Vector3, Action String & Dictionary Table)
        local maxRemotes = math.min(#candidateRemotes, 10)
        for i = 1, maxRemotes do
            local re = candidateRemotes[i]
            if re and re.Parent then
                pcall(function() re:FireServer(targetModel) end)
                pcall(function() re:FireServer(targetPart) end)
                pcall(function() re:FireServer(targetPart, hitPos) end)
                pcall(function() re:FireServer(hitPos, targetPart) end)
                pcall(function() re:FireServer(targetModel, targetPart, hitPos) end)
                pcall(function() re:FireServer(targetPart, hitPos, normalVec) end)
                pcall(function() re:FireServer("Hit", targetPart, hitPos) end)
                pcall(function() re:FireServer("Damage", targetModel, targetPart) end)
                pcall(function() re:FireServer("MachineGun", targetPart, hitPos) end)
                pcall(function()
                    re:FireServer({
                        Target = targetPart,
                        Part = targetPart,
                        Model = targetModel,
                        Plane = targetModel,
                        Position = hitPos,
                        HitPosition = hitPos,
                    })
                end)
                if localPlane then
                    pcall(function() re:FireServer(localPlane, targetModel, hitPos) end)
                end
                if targetUnit.Owner then
                    pcall(function() re:FireServer(targetUnit.Owner, targetPart, hitPos) end)
                end
            end
        end
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & SCREEN-WIDE AUTO SHOOT
    -- ======================================================
    local espTimer = 0
    local fireTimer = 0
    local rescanTimer = 5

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

        rescanTimer += dt
        if rescanTimer >= 3.0 or #candidateRemotes == 0 then
            rescanTimer = 0
            extractWeaponPairsFromMemory()
            rebuildCandidateRemotes(localPlane)
        end

        fireTimer += dt
        if fireTimer < state.FireInterval then
            return
        end
        fireTimer = 0

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local camPos = cam.CFrame.Position
        local maxStuds = state.MaxRangeMeters / STUDS_TO_METERS
        local onScreenEnemies = {}

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Root and unit.Root.Parent then
                local distStuds = (unit.Root.Position - camPos).Magnitude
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

        if statusBannerLbl then
            if sharedEngine.LearnedRemote then
                statusBannerLbl.TextColor3 = ctx.Theme.Success
                statusBannerLbl.Text = string.format(
                    "Auto Shoot AKTIF [%s] • Musuh di layar: %d pesawat",
                    sharedEngine.LearnedRemote.Name,
                    #onScreenEnemies
                )
            else
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = string.format(
                    "Auto Shoot AKTIF (%d remote / %d GC) • Musuh di layar: %d",
                    #candidateRemotes,
                    #sharedEngine.GcPairs,
                    #onScreenEnemies
                )
            end
        end

        if #onScreenEnemies == 0 then
            return
        end

        table.sort(onScreenEnemies, function(a, b)
            return a.Distance < b.Distance
        end)

        local batchCount = math.min(#onScreenEnemies, 6)
        for i = 1, batchCount do
            dispatchDamageToTarget(onScreenEnemies[i].Unit, localPlane)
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
