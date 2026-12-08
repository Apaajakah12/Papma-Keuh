--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Otomatis menembak siapa pun yang terdeteksi
                       di depan pesawat (tanpa Auto-Aim, tanpa perlu
                       bulatan hijau & tanpa pencet tombol API)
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

    -- Koridor deteksi depan pesawat (lurus di depan bidikan tanpa perlu bulatan hijau)
    local FRONT_MIN_DOT       = 0.90  -- ~25 derajat di depan arah bidik
    local MAX_SHOOT_STUDS     = 4200  -- ~1.175 meter jarak tembak efektif

    local inArenaStreak = 0
    local isFiringHeld = false
    local activeFireBtn = nil
    local activePressPos = nil
    local lastPulseTime = 0

    -- ======================================================
    -- DETEKSI TOMBOL TEMBAK ("API" / "FIRE") & HOLD-FIRE HP/PC
    -- ======================================================
    local cachedFireBtn = nil

    local FIRE_KEYWORDS = {
        ["api"] = true, ["fire"] = true, ["shoot"] = true,
        ["tembak"] = true, ["attack"] = true, ["gun"] = true,
    }

    local BLOCKED_ANCESTORS_OR_NAMES = {
        "touchcontrolframe", "thumbstick", "dynamicthumbstick",
        "topbar", "papmakeuh", "roket", "rocket", "missile",
        "fight", "battle", "bertarung", "play", "start", "match",
        "hangar", "close", "exit", "leave", "menu", "setting",
        "shop", "buy", "chat", "map", "camera", "zoom", "jump",
        "brake", "throttle", "steer", "pause", "respawn", "task", "skor"
    }

    local function hasBlockedText(str)
        local low = str:lower()
        for _, word in ipairs(BLOCKED_ANCESTORS_OR_NAMES) do
            if low:find(word, 1, true) then
                return true
            end
        end
        return false
    end

    local function isUnderBlockedContainer(inst)
        local cur = inst.Parent
        while cur and cur ~= game do
            if hasBlockedText(cur.Name) then
                return true
            end
            cur = cur.Parent
        end
        return false
    end

    local function getButtonCombinedLabel(btn)
        local list = { btn.Name:lower() }
        if btn:IsA("TextButton") and type(btn.Text) == "string" then
            table.insert(list, btn.Text:lower())
        end
        for _, child in ipairs(btn:GetDescendants()) do
            if child:IsA("TextLabel") and type(child.Text) == "string" then
                table.insert(list, child.Text:lower())
            end
        end
        return table.concat(list, " ")
    end

    local function scanContainerForFireBtn(container, vp)
        if not container then return nil, 0 end
        local bestBtn = nil
        local bestScore = 0

        for _, desc in ipairs(container:GetDescendants()) do
            if (desc:IsA("ImageButton") or desc:IsA("TextButton")) and desc.Visible then
                local sz = desc.AbsoluteSize
                if sz.X >= 34 and sz.Y >= 34 and not isUnderBlockedContainer(desc) then
                    local labelText = getButtonCombinedLabel(desc)
                    if not hasBlockedText(labelText) then
                        local score = 0
                        for word in labelText:gmatch("%a+") do
                            if FIRE_KEYWORDS[word] then
                                score += 50
                            end
                        end

                        local center = desc.AbsolutePosition + (sz * 0.5)
                        -- Tombol API berada di pojok kanan bawah layar
                        if center.X >= vp.X * 0.80 and center.Y >= vp.Y * 0.65 then
                            score += 25
                            if sz.X >= 55 and sz.Y >= 55 then
                                score += 10
                            end
                        elseif center.Y < vp.Y * 0.45 or center.X < vp.X * 0.55 then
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

        return bestBtn, bestScore
    end

    local function findMobileFireButton()
        if cachedFireBtn and cachedFireBtn.Parent and cachedFireBtn.Visible then
            return cachedFireBtn
        end
        cachedFireBtn = nil

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)

        local pg = player:FindFirstChildOfClass("PlayerGui")
        local pgBtn, pgScore = scanContainerForFireBtn(pg, vp)

        local caGui = CoreGui:FindFirstChild("ContextActionGui")
        local caBtn, caScore = scanContainerForFireBtn(caGui, vp)

        local chosen = (caScore > pgScore) and caBtn or pgBtn
        local chosenScore = math.max(pgScore, caScore)

        if chosen and chosenScore >= 25 then
            cachedFireBtn = chosen
            return chosen
        end
        return nil
    end

    local function getButtonCenterScreenPos(btn)
        local sg = btn:FindFirstAncestorOfClass("ScreenGui")
        local inset = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.zero
        local cx = math.floor(btn.AbsolutePosition.X + (btn.AbsoluteSize.X * 0.5) + inset.X)
        local cy = math.floor(btn.AbsolutePosition.Y + (btn.AbsoluteSize.Y * 0.5) + inset.Y)
        return cx, cy
    end

    local function fireSignalWithArgs(signal, ...)
        local args = { ... }
        if type(getconnections) == "function" then
            local ok, conns = pcall(getconnections, signal)
            if ok and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    pcall(function()
                        conn:Fire(table.unpack(args))
                    end)
                    if conn.Function then
                        pcall(conn.Function, table.unpack(args))
                    end
                end
            end
        end
        if type(firesignal) == "function" then
            pcall(firesignal, signal, table.unpack(args))
        end
    end

    local function triggerGuiButtonPress(btn, tx, ty)
        if not btn or not btn.Parent then return end
        local touchBegin = {
            UserInputType = Enum.UserInputType.Touch,
            UserInputState = Enum.UserInputState.Begin,
            Position = Vector3.new(tx, ty, 0),
            Delta = Vector3.zero,
            KeyCode = Enum.KeyCode.Unknown,
        }
        fireSignalWithArgs(btn.InputBegan, touchBegin)
        fireSignalWithArgs(btn.MouseButton1Down, tx, ty)
        fireSignalWithArgs(btn.Activated)
    end

    local function triggerGuiButtonRelease(btn, tx, ty)
        if not btn or not btn.Parent then return end
        local touchEnd = {
            UserInputType = Enum.UserInputType.Touch,
            UserInputState = Enum.UserInputState.End,
            Position = Vector3.new(tx, ty, 0),
            Delta = Vector3.zero,
            KeyCode = Enum.KeyCode.Unknown,
        }
        fireSignalWithArgs(btn.InputEnded, touchEnd)
        fireSignalWithArgs(btn.MouseButton1Up, tx, ty)
    end

    local function startOrHoldAutoShoot()
        local now = os.clock()
        local btn = findMobileFireButton()
        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)

        local tx, ty
        if btn then
            tx, ty = getButtonCenterScreenPos(btn)
        else
            tx = math.floor(vp.X * 0.90)
            ty = math.floor(vp.Y * 0.85)
        end

        -- Tekan & tahan saat pertama kali musuh terdeteksi di depan
        if not isFiringHeld then
            isFiringHeld = true
            activeFireBtn = btn
            activePressPos = Vector2.new(tx, ty)
            lastPulseTime = now

            if btn then
                triggerGuiButtonPress(btn, tx, ty)
            end

            -- Virtual klik tepat pada koordinat tombol API (berfungsi di HP maupun PC)
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendMouseButtonEvent(tx, ty, 0, true, game, 0)
            end)
            if not UserInputService.TouchEnabled and type(mouse1press) == "function" then
                pcall(mouse1press)
            end

            -- Aktifkan Tool jika pesawat memakai Tool
            local char = player.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            if tool then
                pcall(function() tool:Activate() end)
            end
            return
        end

        -- Jaga sinyal tembak tetap aktif selama musuh masih di depan
        if (now - lastPulseTime) >= 0.25 then
            lastPulseTime = now
            if btn then
                fireSignalWithArgs(btn.Activated)
            end
            local char = player.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            if tool then
                pcall(function() tool:Activate() end)
            end
        end
    end

    local function stopAutoShoot()
        if not isFiringHeld and not activeFireBtn and not activePressPos then
            return
        end
        isFiringHeld = false

        local btn = activeFireBtn
        local pos = activePressPos
        activeFireBtn = nil
        activePressPos = nil

        local tx = pos and pos.X or 0
        local ty = pos and pos.Y or 0

        if btn then
            triggerGuiButtonRelease(btn, tx, ty)
        end

        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(tx, ty, 0, false, game, 0)
        end)
        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • Auto Shoot Musuh di Depan (Tanpa Auto-Aim) Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Otomatis menembak siapa pun di depan pesawat (HP & PC)", false, function(v)
        state.AutoShootEnabled = v
        if not v then
            inArenaStreak = 0
            stopAutoShoot()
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
    -- PEMETAAN PESAWAT LOKAL, STATUS ARENA & TARGET DEPAN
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
        if not Workspace.CurrentCamera then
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
    -- DETEKSI SIAPA PUN MUSUH DI DEPAN PESAWAT (TANPA AUTO-AIM)
    -- ======================================================
    local function findEnemyInFront(planes, localPlane, cam)
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local camPos = cam.CFrame.Position
        local camForward = cam.CFrame.LookVector
        local vp = cam.ViewportSize
        local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
        local maxRadialPx = math.min(vp.X, vp.Y) * 0.24

        local bestEnemy = nil
        local bestDist = math.huge

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                local targetPos = unit.Root.Position
                local dist = (targetPos - originPos).Magnitude
                if dist > 5 and dist <= MAX_SHOOT_STUDS then
                    local toTargetFromCam = targetPos - camPos
                    local dot = toTargetFromCam.Unit:Dot(camForward)
                    local screenPos, onScreen = cam:WorldToViewportPoint(targetPos)
                    local radialPx = onScreen
                        and (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        or math.huge

                    -- Terdeteksi di depan pesawat (baik lewat sudut depan maupun area bidik tengah layar)
                    if onScreen and screenPos.Z > 0 and (dot >= FRONT_MIN_DOT or radialPx <= maxRadialPx) then
                        if dist < bestDist then
                            bestDist = dist
                            bestEnemy = unit
                        end
                    end
                end
            end
        end

        return bestEnemy, bestDist
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & AUTO-SHOOT MUSUH DI DEPAN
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
            stopAutoShoot()
            return
        end

        if not isTrulyInCombatArena(localPlane) then
            inArenaStreak = 0
            stopAutoShoot()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu masuk arena pertempuran..."
            end
            return
        end

        inArenaStreak = math.min(inArenaStreak + 1, 1000)
        if inArenaStreak < 10 then
            stopAutoShoot()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menstabilkan pesawat di arena..."
            end
            return
        end

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local frontEnemy, distStuds = findEnemyInFront(planes, localPlane, cam)
        local btnDetected = (findMobileFireButton() ~= nil)

        if not frontEnemy then
            stopAutoShoot()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = btnDetected
                    and "Auto Shoot Siap (Tombol API Aktif) • Menunggu musuh di depan..."
                    or "Auto Shoot Siap • Arahkan pesawat ke depan musuh..."
            end
            return
        end

        local meters = math.floor((distStuds * STUDS_TO_METERS) + 0.5)
        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "MENEMBAK: %s (%d m) • Auto Shoot Aktif",
                frontEnemy.DisplayName,
                meters
            )
        end

        startOrHoldAutoShoot()
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        inArenaStreak = 0
        stopAutoShoot()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
