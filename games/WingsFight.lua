--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Otomatis serang siapa pun di depan pesawat
                       (tanpa perlu bulatan hijau & tanpa tekan API),
                       mendukung Hold-Fire Mobile (tombol API) & PC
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

    -- Kerucut deteksi depan pesawat (~65 derajat ke kiri/kanan/atas/bawah)
    local FRONT_CONE_MIN_DOT = 0.42
    local MAX_ENGAGE_STUDS   = 4500

    local activeTarget = nil
    local inArenaStreak = 0
    local isFiringHeld = false
    local heldMobileBtn = nil
    local heldTouchPos = nil
    local lastHoldRefreshTime = 0

    -- State bersama agar hook metamethod selalu membaca modul terbaru
    local sharedHookEnv = (getgenv and getgenv()) or _G
    sharedHookEnv._PK_WF_State = state
    sharedHookEnv._PK_WF_Target = nil
    sharedHookEnv._PK_WF_InArena = false

    -- ======================================================
    -- DETEKSI TOMBOL TEMBAK HP ("API" / "FIRE") & HOLD-FIRE
    -- ======================================================
    local cachedMobileFireBtn = nil

    local MOBILE_FIRE_LABELS = {
        ["api"] = true, ["fire"] = true, ["shoot"] = true,
        ["tembak"] = true, ["attack"] = true, ["gun"] = true,
    }

    local MOBILE_BLOCK_HINTS = {
        "roket", "rocket", "missile", "fight", "battle", "bertarung",
        "play", "start", "match", "hangar", "close", "exit", "leave",
        "menu", "setting", "shop", "buy", "chat", "map", "camera",
        "zoom", "jump", "brake", "throttle", "steer", "pause",
        "respawn", "task", "skor", "score"
    }

    local function isButtonBlocked(combinedText)
        for _, bad in ipairs(MOBILE_BLOCK_HINTS) do
            if combinedText:find(bad, 1, true) then
                return true
            end
        end
        return false
    end

    local function collectGuiText(btn)
        local parts = { btn.Name:lower() }
        if btn:IsA("TextButton") and type(btn.Text) == "string" then
            table.insert(parts, btn.Text:lower())
        end
        for _, desc in ipairs(btn:GetDescendants()) do
            if desc:IsA("TextLabel") and type(desc.Text) == "string" then
                table.insert(parts, desc.Text:lower())
            end
        end
        return table.concat(parts, " ")
    end

    local function findMobileFireButton()
        if cachedMobileFireBtn and cachedMobileFireBtn.Parent and cachedMobileFireBtn.Visible then
            return cachedMobileFireBtn
        end
        cachedMobileFireBtn = nil

        local pg = player:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local bestBtn = nil
        local bestScore = 0

        for _, desc in ipairs(pg:GetDescendants()) do
            if (desc:IsA("ImageButton") or desc:IsA("TextButton")) and desc.Visible then
                local sz = desc.AbsoluteSize
                if sz.X >= 32 and sz.Y >= 32 then
                    local combined = collectGuiText(desc)
                    if not isButtonBlocked(combined) then
                        local score = 0
                        for word in combined:gmatch("%a+") do
                            if MOBILE_FIRE_LABELS[word] then
                                score += 40
                            end
                        end

                        local center = desc.AbsolutePosition + (sz * 0.5)
                        -- Tombol API berada di pojok kanan bawah layar
                        if center.X >= vp.X * 0.80 and center.Y >= vp.Y * 0.65 then
                            score += 20
                            if sz.X >= 55 then
                                score += 10
                            end
                        elseif center.Y < vp.Y * 0.45 then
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

        if bestBtn and bestScore >= 20 then
            cachedMobileFireBtn = bestBtn
            return bestBtn
        end
        return nil
    end

    local function getButtonScreenCenter(btn)
        local sg = btn:FindFirstAncestorOfClass("ScreenGui")
        local inset = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.zero
        local cx = math.floor(btn.AbsolutePosition.X + (btn.AbsoluteSize.X * 0.5) + inset.X)
        local cy = math.floor(btn.AbsolutePosition.Y + (btn.AbsoluteSize.Y * 0.5) + inset.Y)
        return cx, cy
    end

    local function releaseHoldFire()
        if not isFiringHeld and not heldMobileBtn and not heldTouchPos then
            return
        end
        isFiringHeld = false

        -- Lepas tombol Mobile jika sedang ditekan
        if heldMobileBtn then
            local btn = heldMobileBtn
            heldMobileBtn = nil
            if btn and btn.Parent and type(firesignal) == "function" then
                pcall(firesignal, btn.MouseButton1Up)
            end
        end

        if heldTouchPos then
            local tx, ty = heldTouchPos.X, heldTouchPos.Y
            heldTouchPos = nil
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                -- Finger ID 9 agar tidak mengganggu analog kiri
                vim:SendTouchEvent(9, Enum.UserInputState.End.Value, tx, ty)
            end)
        end

        -- Lepas klik mouse PC
        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
    end

    local function engageHoldFire()
        local now = os.clock()
        local mobileBtn = findMobileFireButton()

        -- Jalur 1: HP / Layar Sentuh (ditemukan tombol API / layar sentuh aktif)
        if mobileBtn or UserInputService.TouchEnabled then
            local tx, ty
            if mobileBtn then
                tx, ty = getButtonScreenCenter(mobileBtn)
            else
                local cam = Workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                tx = math.floor(vp.X * 0.90)
                ty = math.floor(vp.Y * 0.85)
            end

            if not isFiringHeld or (now - lastHoldRefreshTime) >= 0.28 then
                isFiringHeld = true
                lastHoldRefreshTime = now
                heldMobileBtn = mobileBtn
                heldTouchPos = Vector2.new(tx, ty)

                if mobileBtn and type(firesignal) == "function" then
                    pcall(firesignal, mobileBtn.MouseButton1Down)
                    pcall(firesignal, mobileBtn.Activated)
                end

                pcall(function()
                    local vim = game:GetService("VirtualInputManager")
                    vim:SendTouchEvent(9, Enum.UserInputState.Begin.Value, tx, ty)
                end)
            end
            return
        end

        -- Jalur 2: PC (Mouse)
        if not isFiringHeld or (now - lastHoldRefreshTime) >= 0.28 then
            isFiringHeld = true
            lastHoldRefreshTime = now
            if type(mouse1press) == "function" then
                pcall(mouse1press)
            end
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            end)
        end
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • Auto-Attack Musuh di Depan (HP & PC) Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Otomatis tembak siapa pun di depan pesawat (tanpa bulatan hijau)", false, function(v)
        state.AutoShootEnabled = v
        sharedHookEnv._PK_WF_State = state
        if not v then
            activeTarget = nil
            sharedHookEnv._PK_WF_Target = nil
            inArenaStreak = 0
            sharedHookEnv._PK_WF_InArena = false
            releaseHoldFire()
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
        local cam = Workspace.CurrentCamera
        if not cam then
            return false
        end
        return (hum.SeatPart ~= nil) or (root.AssemblyLinearVelocity.Magnitude > 12)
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
    -- HOOK RAYCAST & BALLISTICS (OTOMATIS KENA MUSUH DI DEPAN)
    -- ======================================================
    local function getPredictedAimPosition(targetUnit, origin)
        if not targetUnit or not targetUnit.Model or not targetUnit.Model.Parent then
            return nil
        end
        local aimPart = getCriticalPart(targetUnit.Model, targetUnit.Root)
        if not aimPart or not aimPart.Parent then
            return nil
        end
        local dist = (aimPart.Position - origin).Magnitude
        local vel = aimPart.AssemblyLinearVelocity
        local leadTime = math.clamp(dist / 1200, 0, 0.35)
        return aimPart.Position + (vel * leadTime)
    end

    if not sharedHookEnv._PK_WF_HookInstalled then
        sharedHookEnv._PK_WF_HookInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    local st = sharedHookEnv._PK_WF_State
                    local tgt = sharedHookEnv._PK_WF_Target
                    local inArena = sharedHookEnv._PK_WF_InArena

                    if not checkcaller() and st and st.AutoShootEnabled and inArena and tgt and self == Workspace then
                        if method == "Raycast" then
                            local origin, direction, rayParams = ...
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 3 then
                                local aimPos = getPredictedAimPosition(tgt, origin)
                                if aimPos then
                                    local toTarget = aimPos - origin
                                    if toTarget.Magnitude > 1 then
                                        local redirectedDir = toTarget.Unit * math.max(direction.Magnitude, toTarget.Magnitude + 40)
                                        return oldNamecall(self, origin, redirectedDir, rayParams)
                                    end
                                end
                            end
                        elseif method == "Spherecast" then
                            local origin, radius, direction, rayParams = ...
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 3 then
                                local aimPos = getPredictedAimPosition(tgt, origin)
                                if aimPos then
                                    local toTarget = aimPos - origin
                                    if toTarget.Magnitude > 1 then
                                        local redirectedDir = toTarget.Unit * math.max(direction.Magnitude, toTarget.Magnitude + 40)
                                        return oldNamecall(self, origin, radius, redirectedDir, rayParams)
                                    end
                                end
                            end
                        elseif method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRay" then
                            local ray, arg2, arg3, arg4 = ...
                            if typeof(ray) == "Ray" and ray.Direction.Magnitude > 3 then
                                local aimPos = getPredictedAimPosition(tgt, ray.Origin)
                                if aimPos then
                                    local toTarget = aimPos - ray.Origin
                                    if toTarget.Magnitude > 1 then
                                        local newRay = Ray.new(ray.Origin, toTarget.Unit * math.max(ray.Direction.Magnitude, toTarget.Magnitude + 40))
                                        return oldNamecall(self, newRay, arg2, arg3, arg4)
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

    -- ======================================================
    -- PILIH SIAPA PUN YANG ADA DI DEPAN PESAWAT (FRONT-CONE)
    -- ======================================================
    local function selectFrontEnemyTarget(planes, localPlane, cam)
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local forwardDir = cam.CFrame.LookVector

        local bestUnit = nil
        local bestScore = math.huge

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                local toTarget = unit.Root.Position - originPos
                local dist = toTarget.Magnitude
                if dist > 5 and dist <= MAX_ENGAGE_STUDS then
                    local dot = toTarget.Unit:Dot(forwardDir)
                    -- Siapa pun yang berada di kerucut depan layar langsung diserang tanpa harus bulatan hijau
                    if dot >= FRONT_CONE_MIN_DOT then
                        local score = dist * (1.45 - dot)
                        if score < bestScore then
                            bestScore = score
                            bestUnit = unit
                        end
                    end
                end
            end
        end

        return bestUnit
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & AUTO-ATTACK MUSUH DI DEPAN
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
            sharedHookEnv._PK_WF_InArena = false
            sharedHookEnv._PK_WF_Target = nil
            releaseHoldFire()
            return
        end

        if not isTrulyInCombatArena(localPlane) then
            inArenaStreak = 0
            activeTarget = nil
            sharedHookEnv._PK_WF_InArena = false
            sharedHookEnv._PK_WF_Target = nil
            releaseHoldFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu masuk arena pertempuran..."
            end
            return
        end

        inArenaStreak = math.min(inArenaStreak + 1, 1000)
        if inArenaStreak < 10 then
            sharedHookEnv._PK_WF_InArena = false
            releaseHoldFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menstabilkan posisi pesawat di arena..."
            end
            return
        end

        sharedHookEnv._PK_WF_InArena = true

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local target = selectFrontEnemyTarget(planes, localPlane, cam)
        activeTarget = target
        sharedHookEnv._PK_WF_Target = target

        if not target then
            releaseHoldFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = "Auto Shoot Siap • Arahkan pesawat ke area musuh..."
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
                "MENYERANG: %s (%d m) • Auto-Fire Aktif",
                target.DisplayName,
                meters
            )
        end

        engageHoldFire()
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        activeTarget = nil
        inArenaStreak = 0
        sharedHookEnv._PK_WF_State = state
        sharedHookEnv._PK_WF_Target = nil
        sharedHookEnv._PK_WF_InArena = false
        releaseHoldFire()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
