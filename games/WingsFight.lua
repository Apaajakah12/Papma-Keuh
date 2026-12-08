--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Pure Front Auto-Shoot ringan (60 FPS),
                       otomatis menembak musuh di depan pesawat
                       tanpa tekan tombol API (HP & PC)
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

    -- Parameter deteksi musuh di depan pesawat
    local FRONT_MIN_DOT     = 0.82  -- ~35 derajat di depan hidung pesawat
    local CLOSE_RANGE_STUDS = 260   -- ~72 meter: deteksi cepat jarak dekat
    local MAX_SHOOT_STUDS   = 4500  -- ~1.260 meter jarak tembak efektif

    -- Cache ringan agar CPU & GPU tetap 60 FPS
    local cachedLocalPlane = nil
    local lastLocalScanTime = 0
    local cachedPlanes = {}
    local lastPlanesScanTime = 0
    local cachedFireBtn = nil
    local lastFireBtnScanTime = 0

    local inArenaStreak = 0
    local isFiringHeld = false
    local activeTouchPos = nil

    -- ======================================================
    -- DETEKSI TOMBOL "API" (MOBILE) & KONTROL TEMBAK RINGAN
    -- ======================================================
    local FIRE_WORDS = {
        ["api"] = true, ["fire"] = true, ["shoot"] = true,
        ["tembak"] = true, ["attack"] = true, ["gun"] = true,
    }

    local EXCLUDED_WORDS = {
        "touchcontrolframe", "thumbstick", "dynamicthumbstick",
        "topbar", "papmakeuh", "roket", "rocket", "missile",
        "muat", "reload", "fight", "battle", "bertarung",
        "play", "start", "match", "hangar", "close", "exit",
        "leave", "menu", "setting", "shop", "buy", "chat",
        "map", "camera", "zoom", "jump", "brake", "throttle",
        "steer", "pause", "respawn", "task", "skor", "score"
    }

    local function hasExcludedWord(str)
        local low = str:lower()
        for _, bad in ipairs(EXCLUDED_WORDS) do
            if low:find(bad, 1, true) then
                return true
            end
        end
        return false
    end

    local function isGuiVisible(guiObj)
        local cur = guiObj
        while cur and cur ~= game do
            if cur:IsA("GuiObject") and not cur.Visible then
                return false
            elseif cur:IsA("ScreenGui") and not cur.Enabled then
                return false
            end
            cur = cur.Parent
        end
        return true
    end

    local function collectButtonLabels(btn)
        local parts = { btn.Name:lower() }
        if btn:IsA("TextButton") and type(btn.Text) == "string" then
            table.insert(parts, btn.Text:lower())
        end
        for _, child in ipairs(btn:GetChildren()) do
            if child:IsA("TextLabel") and type(child.Text) == "string" then
                table.insert(parts, child.Text:lower())
            end
        end
        local parent = btn.Parent
        if parent and not parent:IsA("ScreenGui") and not parent:IsA("PlayerGui") then
            table.insert(parts, parent.Name:lower())
            for _, sib in ipairs(parent:GetChildren()) do
                if sib:IsA("TextLabel") and type(sib.Text) == "string" then
                    table.insert(parts, sib.Text:lower())
                end
            end
        end
        return table.concat(parts, " ")
    end

    local function getMobileFireButton()
        if cachedFireBtn and cachedFireBtn.Parent and isGuiVisible(cachedFireBtn) then
            return cachedFireBtn
        end
        cachedFireBtn = nil

        -- Batasi pemindaian UI maksimal 1 kali per 1.5 detik agar tidak membebani FPS
        local now = os.clock()
        if (now - lastFireBtnScanTime) < 1.5 then
            return nil
        end
        lastFireBtnScanTime = now

        local pg = player:FindFirstChildOfClass("PlayerGui")
        if not pg then return nil end

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local bestBtn = nil
        local bestScore = 0

        for _, sg in ipairs(pg:GetChildren()) do
            if sg:IsA("ScreenGui") and sg.Enabled and not hasExcludedWord(sg.Name) then
                for _, desc in ipairs(sg:GetDescendants()) do
                    if (desc:IsA("ImageButton") or desc:IsA("TextButton")) and desc.Visible then
                        local sz = desc.AbsoluteSize
                        if sz.X >= 38 and sz.Y >= 38 and sz.X <= 220 and sz.Y <= 220 then
                            local combined = collectButtonLabels(desc)
                            if not hasExcludedWord(combined) then
                                local center = desc.AbsolutePosition + (sz * 0.5)
                                if center.X >= vp.X * 0.78 and center.Y >= vp.Y * 0.62 then
                                    local score = 25
                                    for word in combined:gmatch("%a+") do
                                        if FIRE_WORDS[word] then
                                            score += 70
                                        end
                                    end
                                    if center.X >= vp.X * 0.85 and center.Y >= vp.Y * 0.72 then
                                        score += 30
                                    end
                                    if score > bestScore then
                                        bestScore = score
                                        bestBtn = desc
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        if bestBtn and bestScore >= 50 then
            cachedFireBtn = bestBtn
            return bestBtn
        end
        return nil
    end

    local function getGuiScreenCenter(guiObj)
        local sg = guiObj:FindFirstAncestorOfClass("ScreenGui")
        local inset = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.zero
        local cx = math.floor(guiObj.AbsolutePosition.X + (guiObj.AbsoluteSize.X * 0.5) + inset.X)
        local cy = math.floor(guiObj.AbsolutePosition.Y + (guiObj.AbsoluteSize.Y * 0.5) + inset.Y)
        return cx, cy
    end

    local function fireBtnSignal(signal)
        if type(firesignal) == "function" then
            pcall(firesignal, signal)
        elseif type(getconnections) == "function" then
            local ok, conns = pcall(getconnections, signal)
            if ok and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    pcall(function() conn:Fire() end)
                end
            end
        end
    end

    -- Hanya dieksekusi SEKALI saat musuh masuk ke depan (tanpa spam per frame)
    local function beginAutoFire()
        if isFiringHeld then return end
        isFiringHeld = true

        local btn = getMobileFireButton()
        if btn or UserInputService.TouchEnabled then
            local tx, ty
            if btn then
                tx, ty = getGuiScreenCenter(btn)
                fireBtnSignal(btn.MouseButton1Down)
                fireBtnSignal(btn.Activated)
            else
                local cam = Workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                tx = math.floor(vp.X * 0.91)
                ty = math.floor(vp.Y * 0.85)
            end

            activeTouchPos = Vector2.new(tx, ty)
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendTouchEvent(2, Enum.UserInputState.Begin.Value, tx, ty)
            end)
        else
            if type(mouse1press) == "function" then
                pcall(mouse1press)
            end
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            end)
        end

        local char = player.Character
        local tool = char and char:FindFirstChildOfClass("Tool")
        if tool then
            pcall(function() tool:Activate() end)
        end
    end

    -- Hanya dieksekusi SEKALI saat musuh keluar dari koridor depan
    local function endAutoFire()
        if not isFiringHeld then return end
        isFiringHeld = false

        if cachedFireBtn and cachedFireBtn.Parent then
            fireBtnSignal(cachedFireBtn.MouseButton1Up)
        end

        if activeTouchPos then
            local tx, ty = activeTouchPos.X, activeTouchPos.Y
            activeTouchPos = nil
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendTouchEvent(2, Enum.UserInputState.End.Value, tx, ty)
            end)
        end

        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, false, game, 0)
        end)
    end

    -- ======================================================
    -- PEMETAAN PESAWAT RINGAN (O(1) CACHE, TANPA GETDESCENDANTS WORKSPACE)
    -- ======================================================
    local IGNORED_FOLDERS = {
        terrain = true, camera = true, map = true, islands = true,
        rocks = true, clouds = true, effects = true, debris = true,
        bullets = true, projectiles = true, particles = true, lobby = true,
        ocean = true, water = true, sea = true
    }

    local function getModelRoot(model)
        if not model or not model.Parent then return nil end
        if model.PrimaryPart and model.PrimaryPart.Parent then
            return model.PrimaryPart
        end
        return model:FindFirstChild("Engine")
            or model:FindFirstChild("Fuselage")
            or model:FindFirstChild("Hitbox")
            or model:FindFirstChild("Body")
            or model:FindFirstChild("Main")
            or model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChildWhichIsA("BasePart")
    end

    local function isLightweightAircraftModel(model)
        if not model or not model:IsA("Model") then return false end
        local low = model.Name:lower()
        if low:find("bot", 1, true)
            or low:find("plane", 1, true)
            or low:find("aircraft", 1, true)
            or low:find("fighter", 1, true)
            or low:find("bomber", 1, true)
        then
            return true
        end

        if model:GetAttribute("IsBot") ~= nil
            or model:GetAttribute("Health") ~= nil
            or model:GetAttribute("HP") ~= nil
            or model:GetAttribute("Owner") ~= nil
            or model:GetAttribute("Pilot") ~= nil
        then
            return true
        end

        if model:FindFirstChildWhichIsA("VehicleSeat") or model:FindFirstChildWhichIsA("Seat") then
            return true
        end

        for _, child in ipairs(model:GetChildren()) do
            if child:IsA("BasePart") then
                local cname = child.Name:lower()
                if cname:find("fuselage", 1, true)
                    or cname:find("wing", 1, true)
                    or cname:find("propeller", 1, true)
                    or cname:find("engine", 1, true)
                then
                    return true
                end
            end
        end
        return false
    end

    local function getOwnerPlayerFast(model)
        for _, plr in ipairs(Players:GetPlayers()) do
            if model.Name == plr.Name or model.Name == plr.DisplayName then
                return plr
            end
        end
        local ownerAttr = model:GetAttribute("Owner") or model:GetAttribute("Pilot") or model:GetAttribute("Player")
        if ownerAttr ~= nil then
            for _, plr in ipairs(Players:GetPlayers()) do
                if ownerAttr == plr.Name or ownerAttr == plr.DisplayName or tostring(ownerAttr) == tostring(plr.UserId) then
                    return plr
                end
            end
        end
        return nil
    end

    local function resolveLocalAircraftFast()
        if cachedLocalPlane and cachedLocalPlane.Parent then
            return cachedLocalPlane
        end
        cachedLocalPlane = nil

        local now = os.clock()
        if (now - lastLocalScanTime) < 0.4 then
            return nil
        end
        lastLocalScanTime = now

        local char = player.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.SeatPart then
                local m = hum.SeatPart:FindFirstAncestorOfClass("Model")
                if m and m ~= char then
                    cachedLocalPlane = m
                    return m
                end
            end
        end

        local directByName = Workspace:FindFirstChild(player.Name) or Workspace:FindFirstChild(player.DisplayName)
        if directByName and directByName:IsA("Model") and directByName ~= char then
            cachedLocalPlane = directByName
            return directByName
        end

        local cam = Workspace.CurrentCamera
        local camPos = cam and cam.CFrame.Position
        local camLook = cam and cam.CFrame.LookVector

        for _, child in ipairs(Workspace:GetChildren()) do
            if child:IsA("Model") and child ~= char and isLightweightAircraftModel(child) then
                if getOwnerPlayerFast(child) == player then
                    cachedLocalPlane = child
                    return child
                end
                if camPos and camLook then
                    local r = getModelRoot(child)
                    if r then
                        local toM = r.Position - camPos
                        if toM.Magnitude >= 6 and toM.Magnitude < 105 and toM.Unit:Dot(camLook) > 0.72 then
                            cachedLocalPlane = child
                            return child
                        end
                    end
                end
            elseif child:IsA("Folder") and not IGNORED_FOLDERS[child.Name:lower()] then
                local subByName = child:FindFirstChild(player.Name) or child:FindFirstChild(player.DisplayName)
                if subByName and subByName:IsA("Model") then
                    cachedLocalPlane = subByName
                    return subByName
                end
            end
        end

        return nil
    end

    local function isPlaneAliveFast(model, ownerPlr)
        if not model or not model.Parent then return false end
        local hp = model:GetAttribute("Health") or model:GetAttribute("HP")
        if type(hp) == "number" and hp <= 0 then return false end
        if ownerPlr and ownerPlr.Character then
            local hum = ownerPlr.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then return false end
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

    local function getAirplanesCached()
        local now = os.clock()
        local localPlane = resolveLocalAircraftFast()

        if (now - lastPlanesScanTime) < 0.25 and #cachedPlanes > 0 then
            return cachedPlanes, localPlane
        end
        lastPlanesScanTime = now

        local results = {}
        local charModels = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                charModels[plr.Character] = true
            end
        end

        local cam = Workspace.CurrentCamera
        local camPos = cam and cam.CFrame.Position
        local camLook = cam and cam.CFrame.LookVector

        local function evaluateModel(model)
            if not model or not model:IsA("Model") or charModels[model] or model == localPlane then
                return
            end
            if not isLightweightAircraftModel(model) then
                return
            end
            local root = getModelRoot(model)
            if not root then return end

            local ownerPlr = getOwnerPlayerFast(model)
            if ownerPlr == player then
                cachedLocalPlane = model
                localPlane = model
                return
            end

            if not ownerPlr and camPos and camLook then
                local toR = root.Position - camPos
                if toR.Magnitude < 95 and toR.Unit:Dot(camLook) > 0.72 then
                    cachedLocalPlane = model
                    localPlane = model
                    return
                end
            end

            if not isPlaneAliveFast(model, ownerPlr) then
                return
            end

            if ownerPlr then
                local sameTeam = (player.Team ~= nil) and (ownerPlr.Team == player.Team)
                local dName = (ownerPlr.DisplayName and #ownerPlr.DisplayName > 0) and ownerPlr.DisplayName or ownerPlr.Name
                table.insert(results, {
                    Key = "PLR_" .. tostring(ownerPlr.UserId),
                    DisplayName = dName,
                    IsBot = false,
                    SameTeam = sameTeam,
                    Model = model,
                    Root = root,
                })
            else
                local botTeam = model:GetAttribute("Team")
                local sameTeam = (player.Team ~= nil) and (botTeam ~= nil) and (tostring(botTeam) == tostring(player.Team.Name))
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

        for _, child in ipairs(Workspace:GetChildren()) do
            if child:IsA("Model") then
                evaluateModel(child)
            elseif child:IsA("Folder") and not IGNORED_FOLDERS[child.Name:lower()] then
                for _, sub in ipairs(child:GetChildren()) do
                    if sub:IsA("Model") then
                        evaluateModel(sub)
                    end
                end
            end
        end

        cachedPlanes = results
        return results, localPlane
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • Pure Front Auto-Shoot (Ringan 60 FPS) Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Otomatis menembak musuh di depan pesawat (HP & PC)", false, function(v)
        state.AutoShootEnabled = v
        if not v then
            inArenaStreak = 0
            endAutoFire()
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
    -- SISTEM AIRPLANES ESP (GPU-OPTIMIZED STATIC ADORNEE)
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
        local localRoot = localPlane and getModelRoot(localPlane) or nil
        local originPos = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or Vector3.zero

        local activeKeys = {}

        for _, unit in ipairs(planes) do
            if unit.Root and unit.Root.Parent and unit.Model and unit.Model.Parent then
                activeKeys[unit.Key] = true
                local item = espCache[unit.Key]
                local color = unit.IsBot and COLOR_BOT_ORANGE or COLOR_PLAYER_BLUE

                if not item then
                    local bb = Instance.new("BillboardGui")
                    bb.Name = unit.Key .. "_Billboard"
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = math.huge
                    bb.Size = UDim2.new(0, 190, 0, 30)
                    bb.StudsOffset = Vector3.new(0, 6.5, 0)
                    bb.ResetOnSpawn = false
                    bb.Adornee = unit.Root
                    bb.Parent = espFolder

                    local nameLbl = Instance.new("TextLabel", bb)
                    nameLbl.Name = "NameText"
                    nameLbl.Position = UDim2.new(0, 0, 0, 0)
                    nameLbl.Size = UDim2.new(1, 0, 0, 15)
                    nameLbl.BackgroundTransparency = 1
                    nameLbl.Font = Enum.Font.GothamBlack
                    nameLbl.TextSize = 12
                    nameLbl.TextStrokeTransparency = 0
                    nameLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                    nameLbl.TextColor3 = color
                    nameLbl.Text = unit.DisplayName

                    local distLbl = Instance.new("TextLabel", bb)
                    distLbl.Name = "DistText"
                    distLbl.Position = UDim2.new(0, 0, 0, 14)
                    distLbl.Size = UDim2.new(1, 0, 0, 14)
                    distLbl.BackgroundTransparency = 1
                    distLbl.Font = Enum.Font.GothamBold
                    distLbl.TextSize = 11
                    distLbl.TextStrokeTransparency = 0
                    distLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                    distLbl.TextColor3 = color

                    local hl = Instance.new("Highlight")
                    hl.Name = unit.Key .. "_Highlight"
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.75
                    hl.OutlineTransparency = 0.05
                    hl.FillColor = color
                    hl.OutlineColor = color
                    hl.Adornee = unit.Model
                    hl.Parent = espFolder

                    item = {
                        Billboard = bb,
                        DistLabel = distLbl,
                        Highlight = hl,
                        LastMeters = -1,
                    }
                    espCache[unit.Key] = item
                end

                local studsDist = (unit.Root.Position - originPos).Magnitude
                local metersDist = math.floor((studsDist * STUDS_TO_METERS) + 0.5)
                if item.LastMeters ~= metersDist then
                    item.LastMeters = metersDist
                    item.DistLabel.Text = tostring(metersDist) .. " m"
                end
            end
        end

        for key in pairs(espCache) do
            if not activeKeys[key] then
                removeEspItem(key)
            end
        end
    end

    -- ======================================================
    -- DETEKSI MUSUH DI DEPAN PESAWAT (JARAK DEKAT & JAUH)
    -- ======================================================
    local function findFrontEnemy(planes, localPlane, cam)
        local localRoot = localPlane and getModelRoot(localPlane) or nil
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local camPos = cam.CFrame.Position
        local camForward = cam.CFrame.LookVector
        local planeForward = localRoot and localRoot.CFrame.LookVector or camForward

        local vp = cam.ViewportSize
        local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
        local maxReticlePx = math.min(vp.X, vp.Y) * 0.34

        local bestEnemy = nil
        local bestDist = math.huge

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                local targetPos = unit.Root.Position
                local dist = (targetPos - originPos).Magnitude
                if dist >= 1 and dist <= MAX_SHOOT_STUDS then
                    local dirCam = (targetPos - camPos).Unit
                    local dirPlane = (targetPos - originPos).Unit
                    local dotCam = dirCam:Dot(camForward)
                    local dotPlane = dirPlane:Dot(planeForward)

                    local screenPos, onScreen = cam:WorldToViewportPoint(targetPos)
                    local radialPx = onScreen
                        and (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        or math.huge

                    local minDot = (dist <= CLOSE_RANGE_STUDS) and 0.65 or FRONT_MIN_DOT
                    local maxRad = (dist <= CLOSE_RANGE_STUDS) and (maxReticlePx * 1.35) or maxReticlePx

                    local inFront = (dotCam >= minDot or dotPlane >= minDot)
                        or (onScreen and screenPos.Z > 0 and radialPx <= maxRad)

                    if inFront and dist < bestDist then
                        bestDist = dist
                        bestEnemy = unit
                    end
                end
            end
        end

        return bestEnemy, bestDist
    end

    -- ======================================================
    -- LOOP UTAMA TERJADWAL (0.05s LOGIC / 0.15s ESP -> 0% LAG)
    -- ======================================================
    local logicTimer = 0
    local espTimer = 0

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        logicTimer += dt
        espTimer += dt

        if espTimer >= 0.15 then
            espTimer = 0
            local planes, localPlane = getAirplanesCached()
            updateAirplanesEsp(planes, localPlane)
        end

        if logicTimer < 0.05 then
            return
        end
        logicTimer = 0

        if not state.AutoShootEnabled then
            inArenaStreak = 0
            endAutoFire()
            return
        end

        local planes, localPlane = getAirplanesCached()
        local localRoot = localPlane and getModelRoot(localPlane) or nil

        if not localRoot then
            inArenaStreak = 0
            endAutoFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu pesawat masuk arena..."
            end
            return
        end

        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            inArenaStreak = 0
            endAutoFire()
            return
        end

        local isFlying = localRoot.AssemblyLinearVelocity.Magnitude > 10
        local isSeated = (hum ~= nil and hum.SeatPart ~= nil)
        local hasApiBtn = (getMobileFireButton() ~= nil)

        if not (isFlying or isSeated or hasApiBtn) then
            inArenaStreak = 0
            endAutoFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu masuk arena pertempuran..."
            end
            return
        end

        inArenaStreak = math.min(inArenaStreak + 1, 100)
        if inArenaStreak < 4 then
            endAutoFire()
            return
        end

        local cam = Workspace.CurrentCamera
        if not cam then return end

        local frontEnemy, distStuds = findFrontEnemy(planes, localPlane, cam)
        if not frontEnemy then
            endAutoFire()
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = "Auto Shoot Aktif • Menunggu musuh di depan..."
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

        beginAutoFire()
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        inArenaStreak = 0
        cachedLocalPlane = nil
        cachedPlanes = {}
        endAutoFire()
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
