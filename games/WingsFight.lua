--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur Utama:
    1. Auto Shoot    : Tembak otomatis seluruh pesawat musuh yang
                       terdeteksi di layar (jarak dekat & jauh)
                       tanpa membidik kamera & tanpa kurangi peluru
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
        MaxRangeStuds = 12000, -- ~3.360 meter
        FireInterval = 0.085,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28

    -- ======================================================
    -- ANTARMUKA TAB MENU (HANYA AUTO SHOOT & AIRPLANES ESP)
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    ctx.AddInfoBanner(
        page,
        "Wings Fight • Auto Shoot (Screen-Wide & Infinite Ammo) + Airplanes ESP.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Fitur Utama")

    ctx.AddToggle(page, "Auto Shoot", "Auto hit seluruh musuh di layar (jarak jauh & tanpa batas peluru)", false, function(v)
        state.AutoShootEnabled = v
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    ctx.AddSectionHeader(page, "Opsi Tambahan")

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

        -- 1. Cek berdasarkan nama model
        for _, plr in ipairs(Players:GetPlayers()) do
            if model.Name == plr.Name or model.Name == plr.DisplayName then
                return plr
            end
        end

        -- 2. Cek berdasarkan Attribute kepemilikan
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

        -- 3. Cek berdasarkan ObjectValue / StringValue di dalam model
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

        -- 4. Cek apakah Character pemain berada di dalam model pesawat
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

        -- Identifikasi pesawat milik kita sendiri agar tidak masuk ESP / Auto Shoot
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

            -- Pastikan pesawat lokal terdeteksi meski tanpa SeatPart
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
    -- SISTEM REMOTE-BASED SILENT AUTO SHOOT (TANPA AMMO / RELOAD)
    -- ======================================================
    local HIT_REMOTE_KEYWORDS = {
        "hit", "damage", "shoot", "fire", "bullet", "gun",
        "machinegun", "weapon", "attack", "deal", "combat", "hurt"
    }

    local IGNORED_REMOTE_KEYWORDS = {
        "buy", "shop", "purchase", "equip", "spawn", "skin",
        "code", "quest", "reward", "daily", "setting", "chat",
        "trade", "crate", "spin", "anticheat", "flag", "kick", "ban"
    }

    local combatRemotes = {}
    local capturedTemplateRemote = nil
    local capturedTemplateArgs = nil

    local function isCombatRemoteName(name)
        if type(name) ~= "string" then return false end
        local lower = name:lower()
        for _, bad in ipairs(IGNORED_REMOTE_KEYWORDS) do
            if lower:find(bad, 1, true) then
                return false
            end
        end
        for _, good in ipairs(HIT_REMOTE_KEYWORDS) do
            if lower:find(good, 1, true) then
                return true
            end
        end
        return false
    end

    local function refreshCombatRemotes(localPlane)
        table.clear(combatRemotes)
        local seen = {}

        local function collectFrom(rootContainer)
            if not rootContainer then return end
            for _, desc in ipairs(rootContainer:GetDescendants()) do
                if (desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction")) and not seen[desc] then
                    if isCombatRemoteName(desc.Name) then
                        seen[desc] = true
                        table.insert(combatRemotes, desc)
                    end
                end
            end
        end

        collectFrom(ReplicatedStorage)
        collectFrom(localPlane)
        collectFrom(player.Character)
    end

    -- Tangkap otomatis struktur argumen remote apabila pemain sempat menembak sekali
    pcall(function()
        if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
            if getgenv and getgenv()._PK_WingsFightSpyInstalled then
                return
            end
            if getgenv then
                getgenv()._PK_WingsFightSpyInstalled = true
            end

            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                local method = getnamecallmethod()
                if checkcaller() == false
                    and typeof(self) == "Instance"
                    and (method == "FireServer" or method == "InvokeServer")
                    and isCombatRemoteName(self.Name)
                then
                    local args = { ... }
                    for _, arg in ipairs(args) do
                        if typeof(arg) == "Instance" and arg:IsDescendantOf(Workspace) then
                            capturedTemplateRemote = self
                            capturedTemplateArgs = args
                            break
                        end
                    end
                end
                return oldNamecall(self, ...)
            end)
        end
    end)

    local function sendSilentHitToTarget(targetUnit, localPlane)
        if not targetUnit or not targetUnit.Root or not targetUnit.Root.Parent then
            return
        end

        local targetPart = targetUnit.Root
        local targetModel = targetUnit.Model
        local hitPos = targetPart.Position

        -- 1. Jika pola argumen asli game sudah tertangkap, kirimkan langsung dengan target baru
        if capturedTemplateRemote and capturedTemplateRemote.Parent and type(capturedTemplateArgs) == "table" then
            local clonedArgs = {}
            for i, v in ipairs(capturedTemplateArgs) do
                if typeof(v) == "Instance" then
                    if v:IsA("Model") then
                        clonedArgs[i] = targetModel
                    elseif v:IsA("BasePart") then
                        clonedArgs[i] = targetPart
                    else
                        clonedArgs[i] = v
                    end
                elseif typeof(v) == "Vector3" then
                    clonedArgs[i] = hitPos
                elseif typeof(v) == "CFrame" then
                    clonedArgs[i] = CFrame.new(hitPos)
                else
                    clonedArgs[i] = v
                end
            end

            if capturedTemplateRemote:IsA("RemoteEvent") then
                pcall(function() capturedTemplateRemote:FireServer(table.unpack(clonedArgs)) end)
            elseif capturedTemplateRemote:IsA("RemoteFunction") then
                task.spawn(function()
                    pcall(function() capturedTemplateRemote:InvokeServer(table.unpack(clonedArgs)) end)
                end)
            end
            return
        end

        -- 2. Kirim sinyal hit ke RemoteEvent senjata/damage di ReplicatedStorage & pesawat lokal
        for _, remote in ipairs(combatRemotes) do
            if remote and remote.Parent then
                local rName = remote.Name:lower()
                if remote:IsA("RemoteEvent") then
                    if rName:find("damage", 1, true) or rName:find("hit", 1, true) or rName:find("hurt", 1, true) then
                        pcall(function() remote:FireServer(targetPart, hitPos, localPlane) end)
                        pcall(function() remote:FireServer(targetModel, targetPart, hitPos) end)
                    else
                        pcall(function() remote:FireServer(hitPos, targetPart) end)
                    end
                end
            end
        end
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & SCREEN-WIDE AUTO SHOOT
    -- ======================================================
    local espTimer = 0
    local fireTimer = 0
    local remoteScanTimer = 5

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local planes, localPlane = collectAirplanes()

        -- 1. Pembaruan Airplanes ESP
        espTimer += dt
        if espTimer >= 0.08 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        -- 2. Eksekusi Auto Shoot (Seluruh Pesawat Musuh di Layar)
        if not state.AutoShootEnabled then
            return
        end

        remoteScanTimer += dt
        if remoteScanTimer >= 3.0 or #combatRemotes == 0 then
            remoteScanTimer = 0
            refreshCombatRemotes(localPlane)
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
        local onScreenEnemies = {}

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Root and unit.Root.Parent then
                local dist = (unit.Root.Position - camPos).Magnitude
                if dist <= state.MaxRangeStuds then
                    local screenPos, isVisibleOnScreen = cam:WorldToViewportPoint(unit.Root.Position)
                    if isVisibleOnScreen and screenPos.Z > 0 then
                        table.insert(onScreenEnemies, {
                            Unit = unit,
                            Distance = dist,
                        })
                    end
                end
            end
        end

        if #onScreenEnemies == 0 then
            return
        end

        table.sort(onScreenEnemies, function(a, b)
            return a.Distance < b.Distance
        end)

        -- Tembak otomatis seluruh pesawat musuh yang terlihat di layar (maksimal 5 target per siklus)
        local maxTargetsPerTick = math.min(#onScreenEnemies, 5)
        for i = 1, maxTargetsPerTick do
            sendSilentHitToTarget(onScreenEnemies[i].Unit, localPlane)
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
