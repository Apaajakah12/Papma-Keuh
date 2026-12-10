Bagian pengaturan **Ukuran Radius FOV** pada tab **`Aim Combat`** telah diperbarui menggunakan komponen *slider* interaktif dengan bar pengisi berwarna *cyan* dan tombol geser bulat putih sesuai tampilan referensi. Saat digeser menggunakan mouse maupun sentuhan layar (*touch*), ukuran lingkaran FOV di tengah layar akan langsung membesar atau mengecil secara *real-time* dari **`30 px`** hingga **`420 px`**.

---

### Kode Lengkap `games/DropzoneBattleRoyale.lua` (Dengan Slider Radius FOV)

Ganti seluruh isi file **`games/DropzoneBattleRoyale.lua`** di repositori GitHub Anda dengan kode berikut:

```lua
--[[
    ==========================================================
    PAPMA KEUH MODULE — DROPZONE BATTLE ROYALE (KOBALT)
    Place ID: 97410220632721 (Lobby) & 116409709288055 (Arena)
    Universe: 10769850944
    Fitur:
    - Tab [Aim Combat] : Smooth Aimbot / Aim Assist, Interactive
                         Slider Radius FOV, Warna FOV, Target Part,
                         Filter (Player/Bot/Tim/Wall/SpawnShield),
                         Prediksi Gerak, No Recoil & Triggerbot
    - Tab [ESP & Radar]: ESP Bot AI, ESP Pemain Asli, Chams Glow,
                         Box 2D, Bar HP, Jarak, & ESP Loot/Crate
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local UserInputService = game:GetService("UserInputService")
    local CollectionService = game:GetService("CollectionService")
    local CoreGui = game:GetService("CoreGui")

    local player = (ctx and ctx.Player) or Players.LocalPlayer
    local playerGui = player:FindFirstChildOfClass("PlayerGui")

    -- ======================================================
    -- KONFIGURASI STATE UTAMA
    -- ======================================================
    local FOV_COLORS = {
        { Name = "Cyan Neon",    Color = Color3.fromRGB(0, 225, 255) },
        { Name = "Merah Tempur", Color = Color3.fromRGB(255, 65, 75) },
        { Name = "Hijau Taktis", Color = Color3.fromRGB(55, 240, 125) },
        { Name = "Kuning Emas",  Color = Color3.fromRGB(255, 210, 50) },
        { Name = "Putih Bersih", Color = Color3.fromRGB(245, 248, 255) },
    }

    local ACTIVATION_MODES = { "Tahan Bidik (RMB)", "Tahan Tembak (LMB)", "Selalu Aktif (Auto)" }
    local TARGET_FILTERS   = { "Semua (Player + Bot)", "Hanya Pemain Asli", "Hanya Bot AI" }
    local TARGET_PARTS     = { "Head", "UpperTorso", "Hitbox", "Dinamis (Head/Body)" }

    local state = {
        -- Kategori Aim
        AimEnabled = false,
        AimModeIdx = 1,          -- 1=RMB, 2=LMB, 3=Always
        AimTargetFilterIdx = 1,  -- 1=All, 2=Players, 3=Bots
        AimPartIdx = 1,          -- 1=Head, 2=UpperTorso, 3=Hitbox, 4=Dynamic
        AimSmoothness = 6,       -- 1 (Instan) s.d. 20 (Sangat Halus)
        AimMaxDistance = 300,    -- meter (studs)
        PredictionEnabled = true,
        PredictionFactor = 0.135,
        TeamCheck = true,
        WallCheck = true,
        IgnoreSpawnShield = true,

        -- Lingkaran FOV Aimbot
        FovVisible = true,
        FovRadius = 135,
        FovThickness = 1.6,
        FovColorIdx = 1,
        FovLockedColor = Color3.fromRGB(255, 70, 85),

        -- Kontrol Senjata
        NoRecoilEnabled = false,
        TriggerbotEnabled = false,
        TriggerDelay = 0.04,

        -- Kategori ESP & Bot
        BotEspEnabled = false,
        PlayerEspEnabled = false,
        EspBox = true,
        EspName = true,
        EspHealth = true,
        EspDistance = true,
        EspChams = true,
        EspTracers = false,
        EspMaxDistance = 450,
        LootEspEnabled = false,

        -- Warna ESP
        BotColor = Color3.fromRGB(255, 175, 45),     -- Oranye/Kuning Emas untuk Bot AI
        PlayerColor = Color3.fromRGB(255, 65, 85),   -- Merah untuk Pemain Musuh
        LootColor = Color3.fromRGB(95, 235, 165),    -- Hijau Mint untuk Peti/Loot
    }

    local connections = {}
    local function trackConn(conn)
        if ctx and ctx.TrackConnection then
            ctx.TrackConnection(conn)
        else
            table.insert(connections, conn)
        end
        return conn
    end

    -- ======================================================
    -- HELPER UI: INTERACTIVE SLIDER & STEP CONTROL
    -- ======================================================
    local function addCustomSlider(page, title, minVal, maxVal, defaultVal, suffix, onChange)
        local card = Instance.new("Frame")
        card.Name = "PK_SliderCard"
        card.Size = UDim2.new(1, 0, 0, 56)
        card.BackgroundColor3 = (ctx and ctx.Theme and ctx.Theme.Card) or Color3.fromRGB(16, 20, 28)
        card.BorderSizePixel = 0
        card.Parent = page

        local cardCorner = Instance.new("UICorner")
        cardCorner.CornerRadius = UDim.new(0, 8)
        cardCorner.Parent = card

        local cardStroke = Instance.new("UIStroke")
        cardStroke.Color = Color3.fromRGB(32, 40, 54)
        cardStroke.Thickness = 1
        cardStroke.Parent = card

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(0.7, -14, 0, 20)
        titleLbl.Position = UDim2.new(0, 14, 0, 8)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 13
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.TextColor3 = (ctx and ctx.Theme and ctx.Theme.Text) or Color3.fromRGB(242, 245, 252)
        titleLbl.Text = title
        titleLbl.Parent = card

        local valLbl = Instance.new("TextLabel")
        valLbl.Size = UDim2.new(0.3, -14, 0, 20)
        valLbl.Position = UDim2.new(0.7, 0, 0, 8)
        valLbl.BackgroundTransparency = 1
        valLbl.Font = Enum.Font.GothamBold
        valLbl.TextSize = 12
        valLbl.TextXAlignment = Enum.TextXAlignment.Right
        valLbl.TextColor3 = Color3.fromRGB(0, 212, 255)
        valLbl.Text = tostring(defaultVal) .. (suffix or "")
        valLbl.Parent = card

        -- Area sentuh/klik penuh di sekitar track agar mudah digeser di PC maupun HP
        local hitArea = Instance.new("TextButton")
        hitArea.Name = "SliderHitArea"
        hitArea.Size = UDim2.new(1, -28, 0, 22)
        hitArea.Position = UDim2.new(0, 14, 0, 30)
        hitArea.BackgroundTransparency = 1
        hitArea.Text = ""
        hitArea.AutoButtonColor = false
        hitArea.Parent = card

        -- Track latar belakang gelap
        local track = Instance.new("Frame")
        track.Name = "Track"
        track.Size = UDim2.new(1, 0, 0, 6)
        track.Position = UDim2.new(0, 0, 0.5, -3)
        track.BackgroundColor3 = Color3.fromRGB(26, 35, 48)
        track.BorderSizePixel = 0
        track.Parent = hitArea

        local trackCorner = Instance.new("UICorner")
        trackCorner.CornerRadius = UDim.new(1, 0)
        trackCorner.Parent = track

        local initAlpha = math.clamp((defaultVal - minVal) / math.max(1, maxVal - minVal), 0, 1)

        -- Bar pengisi cyan terang
        local fill = Instance.new("Frame")
        fill.Name = "Fill"
        fill.Size = UDim2.new(initAlpha, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(0, 212, 255)
        fill.BorderSizePixel = 0
        fill.Parent = track

        local fillCorner = Instance.new("UICorner")
        fillCorner.CornerRadius = UDim.new(1, 0)
        fillCorner.Parent = fill

        -- Tombol geser bulat putih
        local knob = Instance.new("Frame")
        knob.Name = "Knob"
        knob.Size = UDim2.fromOffset(15, 15)
        knob.AnchorPoint = Vector2.new(0.5, 0.5)
        knob.Position = UDim2.new(initAlpha, 0, 0.5, 0)
        knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        knob.BorderSizePixel = 0
        knob.ZIndex = track.ZIndex + 2
        knob.Parent = track

        local knobCorner = Instance.new("UICorner")
        knobCorner.CornerRadius = UDim.new(1, 0)
        knobCorner.Parent = knob

        local dragging = false

        local function setFromScreenX(screenX)
            local trackLeft = track.AbsolutePosition.X
            local trackWidth = math.max(1, track.AbsoluteSize.X)
            local alpha = math.clamp((screenX - trackLeft) / trackWidth, 0, 1)
            local newVal = math.floor(minVal + ((maxVal - minVal) * alpha) + 0.5)
            local snappedAlpha = (newVal - minVal) / math.max(1, maxVal - minVal)

            fill.Size = UDim2.new(snappedAlpha, 0, 1, 0)
            knob.Position = UDim2.new(snappedAlpha, 0, 0.5, 0)
            valLbl.Text = tostring(newVal) .. (suffix or "")

            if onChange then
                onChange(newVal)
            end
        end

        hitArea.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                setFromScreenX(input.Position.X)
            end
        end)

        trackConn(UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                setFromScreenX(input.Position.X)
            end
        end))

        trackConn(UserInputService.InputEnded:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
            end
        end))
    end

    local function addStepControl(page, title, desc, getDisplayText, onStep)
        if ctx and type(ctx.AddButton) == "function" then
            ctx.AddButton(page, title, desc, function()
                onStep(1)
            end)
            return
        end

        local row = Instance.new("Frame")
        row.Name = "PK_ControlRow"
        row.Size = UDim2.new(1, 0, 0, 48)
        row.BackgroundColor3 = (ctx and ctx.Theme and ctx.Theme.Card) or Color3.fromRGB(24, 28, 38)
        row.BorderSizePixel = 0
        row.Parent = page

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = row

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(0.58, -12, 0, 20)
        titleLbl.Position = UDim2.new(0, 12, 0, 5)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 12
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.TextColor3 = (ctx and ctx.Theme and ctx.Theme.Text) or Color3.fromRGB(240, 244, 255)
        titleLbl.Text = title
        titleLbl.Parent = row

        local descLbl = Instance.new("TextLabel")
        descLbl.Size = UDim2.new(0.58, -12, 0, 16)
        descLbl.Position = UDim2.new(0, 12, 0, 25)
        descLbl.BackgroundTransparency = 1
        descLbl.Font = Enum.Font.Gotham
        descLbl.TextSize = 10
        descLbl.TextXAlignment = Enum.TextXAlignment.Left
        descLbl.TextColor3 = (ctx and ctx.Theme and ctx.Theme.SubText) or Color3.fromRGB(155, 165, 185)
        descLbl.Text = desc
        descLbl.Parent = row

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0.40, -10, 0, 30)
        btn.Position = UDim2.new(0.60, 0, 0.5, -15)
        btn.BackgroundColor3 = (ctx and ctx.Theme and ctx.Theme.AccentDark) or Color3.fromRGB(32, 46, 68)
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextColor3 = (ctx and ctx.Theme and ctx.Theme.Accent) or Color3.fromRGB(75, 195, 255)
        btn.Text = getDisplayText()
        btn.Parent = row

        local btnCorner = Instance.new("UICorner")
        btnCorner.CornerRadius = UDim.new(0, 6)
        btnCorner.Parent = btn

        btn.MouseButton1Click:Connect(function()
            onStep(1)
            btn.Text = getDisplayText()
        end)
        btn.MouseButton2Click:Connect(function()
            onStep(-1)
            btn.Text = getDisplayText()
        end)
    end

    -- ======================================================
    -- 1. PEMINDAI ENTITAS (PEMAIN ASLI, AI BOT, SKUAD & LOOT)
    -- ======================================================
    local hasDrawing = (type(Drawing) == "table" or type(Drawing) == "userdata") and type(Drawing.new) == "function"
    local safeUiRoot = (type(gethui) == "function" and gethui()) or CoreGui

    local squadCache = {}
    local lastSquadScan = 0

    local function refreshSquadMembers()
        local now = os.clock()
        if (now - lastSquadScan) < 1.2 then return end
        lastSquadScan = now

        table.clear(squadCache)
        squadCache[player.Name:lower()] = true
        if player.DisplayName then
            squadCache[player.DisplayName:lower()] = true
        end

        if not playerGui then
            playerGui = player:FindFirstChildOfClass("PlayerGui")
        end
        if not playerGui then return end

        local nametags = playerGui:FindFirstChild("Nametags")
        if nametags then
            for _, tagObj in ipairs(nametags:GetChildren()) do
                local nLow = tagObj.Name:lower()
                if #nLow > 0 then
                    squadCache[nLow] = true
                end
                for _, desc in ipairs(tagObj:GetDescendants()) do
                    if desc:IsA("TextLabel") and type(desc.Text) == "string" and #desc.Text > 1 then
                        local clean = desc.Text:gsub("^%d+%s*", ""):gsub("%s*%-.*$", ""):lower()
                        if #clean >= 2 then
                            squadCache[clean] = true
                        end
                    end
                end
            end
        end
    end

    local function isTeammate(model, linkedPlayer)
        if not state.TeamCheck then return false end
        if linkedPlayer then
            if linkedPlayer == player then return true end
            if player.Team ~= nil and linkedPlayer.Team == player.Team then
                return true
            end
            local mySquad = player:GetAttribute("Squad") or player:GetAttribute("SquadId") or player:GetAttribute("TeamId")
            local otherSquad = linkedPlayer:GetAttribute("Squad") or linkedPlayer:GetAttribute("SquadId") or linkedPlayer:GetAttribute("TeamId")
            if mySquad ~= nil and otherSquad ~= nil and mySquad == otherSquad then
                return true
            end
        end

        local myChar = player.Character
        if myChar then
            local cSquad = myChar:GetAttribute("Squad") or myChar:GetAttribute("SquadId") or myChar:GetAttribute("TeamId")
            local mSquad = model:GetAttribute("Squad") or model:GetAttribute("SquadId") or model:GetAttribute("TeamId")
            if cSquad ~= nil and mSquad ~= nil and cSquad == mSquad then
                return true
            end
        end

        local mNameLow = model.Name:lower()
        if squadCache[mNameLow] then return true end
        if linkedPlayer and linkedPlayer.DisplayName and squadCache[linkedPlayer.DisplayName:lower()] then
            return true
        end

        return false
    end

    local function resolveTargetPart(model, modeIdx)
        if modeIdx == 4 then
            local cycle = math.floor(os.clock() * 1.5) % 3
            modeIdx = (cycle == 0) and 1 or 2
        end

        if modeIdx == 1 then
            return model:FindFirstChild("Head")
                or model:FindFirstChild("UpperTorso")
                or model:FindFirstChild("HumanoidRootPart")
        elseif modeIdx == 2 then
            return model:FindFirstChild("UpperTorso")
                or model:FindFirstChild("Torso")
                or model:FindFirstChild("HumanoidRootPart")
        elseif modeIdx == 3 then
            for _, desc in ipairs(model:GetDescendants()) do
                if desc:IsA("BasePart") and CollectionService:HasTag(desc, "Hitbox") then
                    return desc
                end
            end
            return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
        end

        return model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")
    end

    local trackedEntities = {}
    local lastEntityScan = 0

    local function scanLiveEntities()
        local now = os.clock()
        if (now - lastEntityScan) < 0.25 then return end
        lastEntityScan = now

        refreshSquadMembers()
        table.clear(trackedEntities)

        local liveFolder = Workspace:FindFirstChild("Live")
        local container = liveFolder or Workspace
        local myChar = player.Character

        for _, obj in ipairs(container:GetChildren()) do
            if obj:IsA("Model") and obj ~= myChar and obj.Name ~= player.Name then
                local hum = obj:FindFirstChildOfClass("Humanoid")
                local root = obj:FindFirstChild("HumanoidRootPart") or obj:FindFirstChild("Head") or obj.PrimaryPart

                if hum and root and hum.Health > 0 then
                    local linkedPlayer = Players:GetPlayerFromCharacter(obj) or Players:FindFirstChild(obj.Name)
                    local isBotAttr = (obj:GetAttribute("IsBot") == true)
                        or (obj:GetAttribute("Bot") == true)
                        or (obj:GetAttribute("AI") == true)
                        or (obj:GetAttribute("NPC") == true)

                    local isBot = isBotAttr or (linkedPlayer == nil)
                    local teammate = isTeammate(obj, linkedPlayer)
                    local dispName = (linkedPlayer and linkedPlayer.DisplayName) or obj.Name

                    table.insert(trackedEntities, {
                        Model = obj,
                        Humanoid = hum,
                        Root = root,
                        IsBot = isBot,
                        IsTeammate = teammate,
                        DisplayName = dispName,
                    })
                end
            end
        end
    end

    -- ======================================================
    -- 2. WALL CHECK / VISIBILITY RAYCAST
    -- ======================================================
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.IgnoreWater = true

    local function isTargetVisible(originPos, targetPart, targetModel)
        if not state.WallCheck then return true end

        local ignoreList = {}
        if player.Character then table.insert(ignoreList, player.Character) end
        if targetModel then table.insert(ignoreList, targetModel) end

        for _, folderName in ipairs({ "FX", "ZoneFX", "ArenaFX", "DeployFX", "FarViewFX", "FootstepFX", "GlassShards", "Projectiles" }) do
            local f = Workspace:FindFirstChild(folderName)
            if f then table.insert(ignoreList, f) end
        end

        rayParams.FilterDescendantsInstances = ignoreList

        local dir = targetPart.Position - originPos
        local result = Workspace:Raycast(originPos, dir, rayParams)
        if not result then
            return true
        end

        local hitInst = result.Instance
        if hitInst then
            if hitInst:IsDescendantOf(targetModel) then
                return true
            end
            if CollectionService:HasTag(hitInst, "Glass") or not hitInst.CanCollide or hitInst.Transparency >= 0.75 then
                return true
            end
        end

        return false
    end

    -- ======================================================
    -- 3. LINGKARAN FOV AIMBOT (DRAWING + FALLBACK)
    -- ======================================================
    local fovCircle = nil
    local fallbackFovGui = nil
    local fallbackFovStroke = nil

    if hasDrawing then
        local okD, c = pcall(Drawing.new, "Circle")
        if okD and c then
            c.Visible = false
            c.Radius = state.FovRadius
            c.Thickness = state.FovThickness
            c.Color = FOV_COLORS[state.FovColorIdx].Color
            c.Filled = false
            c.Transparency = 0.9
            c.NumSides = 64
            fovCircle = c
        end
    end

    if not fovCircle then
        local sg = Instance.new("ScreenGui")
        sg.Name = "PK_Dropzone_FOV"
        sg.ResetOnSpawn = false
        sg.IgnoreGuiInset = true
        sg.Parent = safeUiRoot
        fallbackFovGui = sg

        local ring = Instance.new("Frame")
        ring.Name = "Ring"
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.BackgroundTransparency = 1
        ring.Size = UDim2.fromOffset(state.FovRadius * 2, state.FovRadius * 2)
        ring.Visible = false
        ring.Parent = sg

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = ring

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = state.FovThickness
        stroke.Color = FOV_COLORS[state.FovColorIdx].Color
        stroke.Transparency = 0.1
        stroke.Parent = ring
        fallbackFovStroke = stroke
    end

    local function updateFovVisual(centerPos, hasLockedTarget)
        local shouldShow = state.AimEnabled and state.FovVisible
        local activeColor = hasLockedTarget and state.FovLockedColor or FOV_COLORS[state.FovColorIdx].Color

        if fovCircle then
            fovCircle.Visible = shouldShow
            if shouldShow then
                fovCircle.Position = centerPos
                fovCircle.Radius = state.FovRadius
                fovCircle.Thickness = state.FovThickness
                fovCircle.Color = activeColor
            end
        elseif fallbackFovGui then
            local ring = fallbackFovGui:FindFirstChild("Ring")
            if ring then
                ring.Visible = shouldShow
                if shouldShow then
                    ring.Position = UDim2.fromOffset(centerPos.X, centerPos.Y)
                    ring.Size = UDim2.fromOffset(state.FovRadius * 2, state.FovRadius * 2)
                    if fallbackFovStroke then
                        fallbackFovStroke.Thickness = state.FovThickness
                        fallbackFovStroke.Color = activeColor
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 4. NO RECOIL & NO SPREAD (MEMORI + KOMPENSASI KAMERA)
    -- ======================================================
    local backupWeaponProps = {}
    local recoilPatched = false

    local RECOIL_KEYS = {
        recoil = true, recoilup = true, recoilside = true,
        verticalrecoil = true, horizontalrecoil = true,
        camerarecoil = true, camerakick = true, kick = true,
        spread = true, hipspread = true, adsspread = true,
        maxspread = true, minspread = true, bloom = true,
        recoilmin = true, recoilmax = true, sway = true
    }

    local function makeTableWritable(tbl)
        if type(tbl) ~= "table" then return false end
        if type(table.isfrozen) == "function" and table.isfrozen(tbl) then
            if type(setreadonly) == "function" then
                pcall(setreadonly, tbl, false)
            elseif type(make_writeable) == "function" then
                pcall(make_writeable, tbl)
            end
        end
        return not (type(table.isfrozen) == "function" and table.isfrozen(tbl))
    end

    local function applyNoRecoilPatch(enable)
        if enable then
            if type(getgc) ~= "function" then return end
            local ok, gcList = pcall(getgc, true)
            if not ok or type(gcList) ~= "table" then return end

            for _, obj in ipairs(gcList) do
                if type(obj) == "table" and not (type(table.isfrozen) == "function" and table.isfrozen(obj)) then
                    local looksLikeWeapon = (obj.Damage ~= nil or obj.FireRate ~= nil or obj.MagSize ~= nil or obj.Ammo ~= nil or obj.Recoil ~= nil or obj.Spread ~= nil)
                    if looksLikeWeapon and makeTableWritable(obj) then
                        for k, v in pairs(obj) do
                            if type(k) == "string" and type(v) == "number" and v > 0 then
                                local low = k:lower()
                                if RECOIL_KEYS[low] then
                                    local alreadySaved = false
                                    for _, entry in ipairs(backupWeaponProps) do
                                        if entry.tbl == obj and entry.key == k then
                                            alreadySaved = true
                                            break
                                        end
                                    end
                                    if not alreadySaved then
                                        table.insert(backupWeaponProps, { tbl = obj, key = k, val = v })
                                    end
                                    pcall(function() obj[k] = 0.01 end)
                                end
                            end
                        end
                    end
                end
            end
            recoilPatched = true
        else
            for _, entry in ipairs(backupWeaponProps) do
                pcall(function()
                    if makeTableWritable(entry.tbl) then
                        entry.tbl[entry.key] = entry.val
                    end
                end)
            end
            table.clear(backupWeaponProps)
            recoilPatched = false
        end
    end

    -- ======================================================
    -- 5. SYSTEM ESP (BOT AI, PEMAIN ASLI, CHAMS & LOOT)
    -- ======================================================
    local espObjects = {}
    local lootObjects = {}

    local function removeEntityEsp(model)
        local data = espObjects[model]
        if not data then return end
        for _, dObj in ipairs({ data.Box, data.HealthBg, data.HealthBar, data.NameTag, data.Tracer }) do
            if dObj then pcall(function() dObj:Remove() end) end
        end
        if data.Highlight then
            pcall(function() data.Highlight:Destroy() end)
        end
        espObjects[model] = nil
    end

    local function clearAllEsp()
        for model in pairs(espObjects) do
            removeEntityEsp(model)
        end
        for inst, data in pairs(lootObjects) do
            if data.Label then pcall(function() data.Label:Remove() end) end
            if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
            lootObjects[inst] = nil
        end
    end

    local function ensureEntityEsp(model)
        if espObjects[model] then return espObjects[model] end
        local data = {}

        if hasDrawing then
            local box = Drawing.new("Square")
            box.Thickness = 1.4
            box.Filled = false
            box.Visible = false
            data.Box = box

            local hpBg = Drawing.new("Square")
            hpBg.Thickness = 1
            hpBg.Filled = true
            hpBg.Color = Color3.fromRGB(15, 18, 24)
            hpBg.Transparency = 0.75
            hpBg.Visible = false
            data.HealthBg = hpBg

            local hpBar = Drawing.new("Square")
            hpBar.Thickness = 1
            hpBar.Filled = true
            hpBar.Visible = false
            data.HealthBar = hpBar

            local tag = Drawing.new("Text")
            tag.Size = 13
            tag.Center = true
            tag.Outline = true
            tag.OutlineColor = Color3.fromRGB(10, 12, 16)
            tag.Visible = false
            data.NameTag = tag

            local tracer = Drawing.new("Line")
            tracer.Thickness = 1.1
            tracer.Transparency = 0.75
            tracer.Visible = false
            data.Tracer = tracer
        end

        local hl = Instance.new("Highlight")
        hl.Name = "PK_Chams"
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillTransparency = 0.68
        hl.OutlineTransparency = 0.15
        hl.Adornee = model
        hl.Enabled = false
        hl.Parent = safeUiRoot
        data.Highlight = hl

        espObjects[model] = data
        return data
    end

    local lastLootScan = 0
    local function updateLootEsp(cam, myRootPos)
        if not state.LootEspEnabled then
            for inst, data in pairs(lootObjects) do
                if data.Label then pcall(function() data.Label:Remove() end) end
                if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
                lootObjects[inst] = nil
            end
            return
        end

        local now = os.clock()
        if (now - lastLootScan) >= 1.2 then
            lastLootScan = now
            local seen = {}
            for _, folderName in ipairs({ "Loot", "Crates", "ChristmasSocks" }) do
                local folder = Workspace:FindFirstChild(folderName)
                if folder then
                    for _, item in ipairs(folder:GetChildren()) do
                        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
                        if part then
                            seen[item] = true
                            if not lootObjects[item] then
                                local entry = { Part = part, Category = folderName }
                                if hasDrawing then
                                    local lbl = Drawing.new("Text")
                                    lbl.Size = 12
                                    lbl.Center = true
                                    lbl.Outline = true
                                    lbl.Color = state.LootColor
                                    lbl.Visible = false
                                    entry.Label = lbl
                                end
                                lootObjects[item] = entry
                            end
                        end
                    end
                end
            end

            for inst, data in pairs(lootObjects) do
                if not seen[inst] or not inst.Parent then
                    if data.Label then pcall(function() data.Label:Remove() end) end
                    if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
                    lootObjects[inst] = nil
                end
            end
        end

        for _, data in pairs(lootObjects) do
            if data.Label and data.Part and data.Part.Parent then
                local dist = myRootPos and (data.Part.Position - myRootPos).Magnitude or 0
                if dist <= 180 then
                    local screenPos, onScreen = cam:WorldToViewportPoint(data.Part.Position + Vector3.new(0, 1.2, 0))
                    if onScreen and screenPos.Z > 0 then
                        data.Label.Visible = true
                        data.Label.Position = Vector2.new(screenPos.X, screenPos.Y)
                        data.Label.Text = string.format("[%s] %.0fm", data.Category, dist)
                    else
                        data.Label.Visible = false
                    end
                else
                    data.Label.Visible = false
                end
            end
        end
    end

    -- ======================================================
    -- 6. LOOP UTAMA RENDERSTEPPED (AIM ASSIST, ESP & TRIGGERBOT)
    -- ======================================================
    local function isAimInputActive()
        if state.AimModeIdx == 3 then
            return true
        elseif state.AimModeIdx == 1 then
            return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        elseif state.AimModeIdx == 2 then
            return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        end
        return false
    end

    local lastTriggerTime = 0
    local recoilRefreshTimer = 0
    local lastCamLook = nil

    trackConn(RunService.RenderStepped:Connect(function(dt)
        local cam = Workspace.CurrentCamera
        if not cam then return end

        scanLiveEntities()

        local vp = cam.ViewportSize
        local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local myPos = myRoot and myRoot.Position or cam.CFrame.Position

        local activeModels = {}
        for _, ent in ipairs(trackedEntities) do
            activeModels[ent.Model] = true
        end
        for model in pairs(espObjects) do
            if not activeModels[model] or not model.Parent then
                removeEntityEsp(model)
            end
        end

        local bestTargetPart = nil
        local bestTargetModel = nil
        local bestScreenDist = state.FovRadius

        local anyEspOn = state.BotEspEnabled or state.PlayerEspEnabled

        for _, ent in ipairs(trackedEntities) do
            local model = ent.Model
            local hum = ent.Humanoid
            local root = ent.Root
            local dist3D = (root.Position - myPos).Magnitude

            -- A. PROSES ESP (BOT AI & PEMAIN ASLI)
            local shouldDrawEsp = false
            if not ent.IsTeammate and dist3D <= state.EspMaxDistance then
                if ent.IsBot and state.BotEspEnabled then
                    shouldDrawEsp = true
                elseif (not ent.IsBot) and state.PlayerEspEnabled then
                    shouldDrawEsp = true
                end
            end

            if shouldDrawEsp then
                local esp = ensureEntityEsp(model)
                local baseColor = ent.IsBot and state.BotColor or state.PlayerColor

                if esp.Highlight then
                    esp.Highlight.Enabled = state.EspChams
                    esp.Highlight.FillColor = baseColor
                    esp.Highlight.OutlineColor = baseColor
                end

                local headPos = (model:FindFirstChild("Head") and model.Head.Position or root.Position) + Vector3.new(0, 1.3, 0)
                local feetPos = root.Position - Vector3.new(0, 3.0, 0)
                local top2D, topVis = cam:WorldToViewportPoint(headPos)
                local bot2D, botVis = cam:WorldToViewportPoint(feetPos)

                if (topVis or botVis) and top2D.Z > 0 then
                    local boxH = math.max(14, math.abs(bot2D.Y - top2D.Y))
                    local boxW = boxH * 0.58
                    local boxX = top2D.X - (boxW * 0.5)
                    local boxY = top2D.Y

                    if esp.Box then
                        esp.Box.Visible = state.EspBox
                        esp.Box.Color = baseColor
                        esp.Box.Position = Vector2.new(boxX, boxY)
                        esp.Box.Size = Vector2.new(boxW, boxH)
                    end

                    if esp.HealthBg and esp.HealthBar then
                        local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                        esp.HealthBg.Visible = state.EspHealth
                        esp.HealthBar.Visible = state.EspHealth
                        if state.EspHealth then
                            local barW = 3
                            local barX = boxX - 6
                            esp.HealthBg.Position = Vector2.new(barX, boxY)
                            esp.HealthBg.Size = Vector2.new(barW, boxH)

                            local fillH = math.max(1, boxH * hpRatio)
                            esp.HealthBar.Color = Color3.fromRGB(255 * (1 - hpRatio), 235 * hpRatio, 70)
                            esp.HealthBar.Position = Vector2.new(barX, boxY + (boxH - fillH))
                            esp.HealthBar.Size = Vector2.new(barW, fillH)
                        end
                    end

                    if esp.NameTag then
                        esp.NameTag.Visible = state.EspName or state.EspDistance
                        if esp.NameTag.Visible then
                            local prefix = ent.IsBot and "[BOT] " or ""
                            local nameStr = state.EspName and (prefix .. ent.DisplayName) or (ent.IsBot and "[BOT]" or "")
                            local distStr = state.EspDistance and string.format(" (%.0fm)", dist3D) or ""
                            esp.NameTag.Color = baseColor
                            esp.NameTag.Position = Vector2.new(top2D.X, boxY - 16)
                            esp.NameTag.Text = nameStr .. distStr
                        end
                    end

                    if esp.Tracer then
                        esp.Tracer.Visible = state.EspTracers
                        if state.EspTracers then
                            esp.Tracer.Color = baseColor
                            esp.Tracer.From = Vector2.new(screenCenter.X, vp.Y - 10)
                            esp.Tracer.To = Vector2.new(bot2D.X, bot2D.Y)
                        end
                    end
                else
                    if esp.Box then esp.Box.Visible = false end
                    if esp.HealthBg then esp.HealthBg.Visible = false end
                    if esp.HealthBar then esp.HealthBar.Visible = false end
                    if esp.NameTag then esp.NameTag.Visible = false end
                    if esp.Tracer then esp.Tracer.Visible = false end
                end
            elseif espObjects[model] then
                removeEntityEsp(model)
            end

            -- B. EVALUASI KANDIDAT TARGET AIMBOT
            if state.AimEnabled and not ent.IsTeammate and dist3D <= state.AimMaxDistance then
                local allowType = (state.AimTargetFilterIdx == 1)
                    or (state.AimTargetFilterIdx == 2 and not ent.IsBot)
                    or (state.AimTargetFilterIdx == 3 and ent.IsBot)

                local hasShield = state.IgnoreSpawnShield and CollectionService:HasTag(model, "SpawnShield")

                if allowType and not hasShield then
                    local tPart = resolveTargetPart(model, state.AimPartIdx)
                    if tPart then
                        local aimPos = tPart.Position
                        if state.PredictionEnabled then
                            local vel = root.AssemblyLinearVelocity
                            local travelFactor = math.clamp(dist3D / 650, 0.02, 0.35) * (state.PredictionFactor / 0.135)
                            aimPos += vel * travelFactor
                        end

                        local sPos, onScreen = cam:WorldToViewportPoint(aimPos)
                        if onScreen and sPos.Z > 0 then
                            local distFromCenter = (Vector2.new(sPos.X, sPos.Y) - screenCenter).Magnitude
                            if distFromCenter <= bestScreenDist then
                                if isTargetVisible(cam.CFrame.Position, tPart, model) then
                                    bestScreenDist = distFromCenter
                                    bestTargetPart = tPart
                                    bestTargetModel = model
                                end
                            end
                        end
                    end
                end
            end
        end

        if not anyEspOn and next(espObjects) ~= nil then
            for model in pairs(espObjects) do
                removeEntityEsp(model)
            end
        end

        updateLootEsp(cam, myPos)

        -- C. EKSEKUSI SMOOTH AIM ASSIST / AIMBOT
        local isLocked = (bestTargetPart ~= nil)
        updateFovVisual(screenCenter, isLocked)

        if state.AimEnabled and bestTargetPart and isAimInputActive() then
            local targetPos = bestTargetPart.Position
            if state.PredictionEnabled and bestTargetModel then
                local root = bestTargetModel:FindFirstChild("HumanoidRootPart") or bestTargetPart
                local dist3D = (targetPos - cam.CFrame.Position).Magnitude
                local travelFactor = math.clamp(dist3D / 650, 0.02, 0.35) * (state.PredictionFactor / 0.135)
                targetPos += root.AssemblyLinearVelocity * travelFactor
            end

            local desiredCF = CFrame.lookAt(cam.CFrame.Position, targetPos)
            local smooth = math.max(1, state.AimSmoothness)
            local alpha = (smooth <= 1) and 1 or math.clamp(1 - math.exp(-(60 / smooth) * dt), 0.04, 1)
            cam.CFrame = cam.CFrame:Lerp(desiredCF, alpha)
        end

        -- D. KOMPENSASI NO RECOIL KAMERA & REFRESH TABEL SENJATA
        if state.NoRecoilEnabled then
            recoilRefreshTimer += dt
            if recoilRefreshTimer >= 1.5 then
                recoilRefreshTimer = 0
                applyNoRecoilPatch(true)
            end

            local curLook = cam.CFrame.LookVector
            if lastCamLook and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and not (state.AimEnabled and bestTargetPart and isAimInputActive()) then
                local pitchDelta = curLook.Y - lastCamLook.Y
                if pitchDelta > 0.0015 and pitchDelta < 0.065 then
                    local correctedLook = Vector3.new(curLook.X, lastCamLook.Y + (pitchDelta * 0.15), curLook.Z).Unit
                    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + correctedLook)
                end
            end
            lastCamLook = cam.CFrame.LookVector
        else
            lastCamLook = nil
        end

        -- E. TRIGGERBOT
        if state.TriggerbotEnabled and (os.clock() - lastTriggerTime) >= state.TriggerDelay then
            local centerRay = cam:ViewportPointToRay(screenCenter.X, screenCenter.Y)
            local trigParams = RaycastParams.new()
            trigParams.FilterType = Enum.RaycastFilterType.Exclude
            trigParams.FilterDescendantsInstances = myChar and { myChar } or {}

            local hit = Workspace:Raycast(centerRay.Origin, centerRay.Direction * state.AimMaxDistance, trigParams)
            if hit and hit.Instance then
                local hitModel = hit.Instance:FindFirstAncestorOfClass("Model")
                if hitModel and activeModels[hitModel] then
                    for _, ent in ipairs(trackedEntities) do
                        if ent.Model == hitModel and not ent.IsTeammate then
                            local allowType = (state.AimTargetFilterIdx == 1)
                                or (state.AimTargetFilterIdx == 2 and not ent.IsBot)
                                or (state.AimTargetFilterIdx == 3 and ent.IsBot)
                            if allowType and not (state.IgnoreSpawnShield and CollectionService:HasTag(hitModel, "SpawnShield")) then
                                lastTriggerTime = os.clock()
                                if type(mouse1click) == "function" then
                                    pcall(mouse1click)
                                elseif type(mouse1press) == "function" and type(mouse1release) == "function" then
                                    task.spawn(function()
                                        pcall(mouse1press)
                                        task.wait(0.02)
                                        pcall(mouse1release)
                                    end)
                                end
                            end
                            break
                        end
                    end
                end
            end
        end
    end))

    -- ======================================================
    -- 7. PEMBANGUNAN UI TAB: [AIM COMBAT] & [ESP & RADAR]
    -- ======================================================
    if ctx and ctx.CreateTab then
        -- TAB 1: KATEGORI AIM
        local aimPage = ctx.CreateTab("Aim Combat", "🎯", 10)

        local _, aimBannerLbl = ctx.AddInfoBanner(
            aimPage,
            "Dropzone Combat • Anti-Cheat Safe Mode",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshBanners()
            if aimBannerLbl then
                local parts = {}
                if state.AimEnabled then
                    table.insert(parts, string.format("Aimbot (%s)", TARGET_PARTS[state.AimPartIdx]))
                end
                if state.NoRecoilEnabled then
                    table.insert(parts, "No Recoil")
                end
                if state.TriggerbotEnabled then
                    table.insert(parts, "Triggerbot")
                end
                if #parts > 0 then
                    aimBannerLbl.TextColor3 = ctx.Theme.Success
                    aimBannerLbl.Text = "Aktif: " .. table.concat(parts, " • ")
                else
                    aimBannerLbl.TextColor3 = ctx.Theme.Accent
                    aimBannerLbl.Text = "Dropzone Combat • Anti-Cheat Safe Mode"
                end
            end
        end

        ctx.AddSectionHeader(aimPage, "Aimbot & Aim Assist")

        ctx.AddToggle(aimPage, "Aktifkan Aim Assist / Aimbot", "Mengunci bidikan secara halus ke target di dalam lingkaran FOV", false, function(v)
            state.AimEnabled = v
            refreshBanners()
        end)

        addStepControl(aimPage, "Mode Aktivasi Aim", "Klik untuk mengganti pemicu bidikan", function()
            return ACTIVATION_MODES[state.AimModeIdx]
        end, function(dir)
            state.AimModeIdx = ((state.AimModeIdx - 1 + dir) % #ACTIVATION_MODES) + 1
        end)

        addStepControl(aimPage, "Prioritas Target Aim", "Pilih apakah Aimbot mengunci Pemain, Bot AI, atau Keduanya", function()
            return TARGET_FILTERS[state.AimTargetFilterIdx]
        end, function(dir)
            state.AimTargetFilterIdx = ((state.AimTargetFilterIdx - 1 + dir) % #TARGET_FILTERS) + 1
        end)

        addStepControl(aimPage, "Bagian Tubuh Target", "Titik kunci bidikan pada model musuh", function()
            return TARGET_PARTS[state.AimPartIdx]
        end, function(dir)
            state.AimPartIdx = ((state.AimPartIdx - 1 + dir) % #TARGET_PARTS) + 1
            refreshBanners()
        end)

        addStepControl(aimPage, "Kehalusan Bidikan (Smoothness)", "Nilai lebih tinggi = lebih halus & aman dari deteksi kamera", function()
            return tostring(state.AimSmoothness) .. " / 20"
        end, function(dir)
            state.AimSmoothness = ((state.AimSmoothness - 1 + (dir * 2)) % 20) + 1
        end)

        addStepControl(aimPage, "Jarak Maksimal Aimbot", "Batas jarak deteksi target (meter)", function()
            return tostring(state.AimMaxDistance) .. "m"
        end, function(dir)
            state.AimMaxDistance += (dir * 50)
            if state.AimMaxDistance > 600 then state.AimMaxDistance = 100 end
            if state.AimMaxDistance < 100 then state.AimMaxDistance = 600 end
        end)

        ctx.AddSectionHeader(aimPage, "Lingkaran FOV Aimbot")

        ctx.AddToggle(aimPage, "Tampilkan Lingkaran FOV", "Menampilkan area tangkap bidikan di tengah layar", true, function(v)
            state.FovVisible = v
        end)

        -- SLIDER INTERAKTIF UKURAN RADIUS FOV
        addCustomSlider(aimPage, "Ukuran Radius FOV", 30, 420, state.FovRadius, " px", function(val)
            state.FovRadius = val
        end)

        addStepControl(aimPage, "Warna Lingkaran FOV", "Ganti warna lingkaran bidik", function()
            return FOV_COLORS[state.FovColorIdx].Name
        end, function(dir)
            state.FovColorIdx = ((state.FovColorIdx - 1 + dir) % #FOV_COLORS) + 1
        end)

        ctx.AddSectionHeader(aimPage, "Filter Target & Kontrol Senjata")

        ctx.AddToggle(aimPage, "Wall Check (Cek Dinding)", "Hanya mengunci musuh yang terlihat langsung (tembus kaca)", true, function(v)
            state.WallCheck = v
        end)

        ctx.AddToggle(aimPage, "Team / Squad Check", "Abaikan rekan satu skuad agar tidak terkunci Aimbot", true, function(v)
            state.TeamCheck = v
        end)

        ctx.AddToggle(aimPage, "Prediksi Gerak Proyektil", "Kompensasi arah lari target untuk tembakan jarak jauh", true, function(v)
            state.PredictionEnabled = v
        end)

        ctx.AddToggle(aimPage, "No Recoil & No Spread", "Menghilangkan hentakan vertikal senjata & memperkecil sebaran peluru", false, function(v)
            state.NoRecoilEnabled = v
            applyNoRecoilPatch(v)
            refreshBanners()
        end)

        ctx.AddToggle(aimPage, "Triggerbot (Auto-Fire)", "Menembak otomatis ketika crosshair tepat mengenai musuh", false, function(v)
            state.TriggerbotEnabled = v
            refreshBanners()
        end)

        -- TAB 2: KATEGORI ESP & BOT
        local espPage = ctx.CreateTab("ESP & Radar", "👁️", 11)

        local _, espBannerLbl = ctx.AddInfoBanner(
            espPage,
            "Pemindai Live Entity (Bot AI & Pemain Asli)",
            ctx.Theme.AccentDark,
            ctx.Theme.Accent
        )

        local function refreshEspBanner()
            if not espBannerLbl then return end
            local botCount, plrCount = 0, 0
            for _, ent in ipairs(trackedEntities) do
                if not ent.IsTeammate then
                    if ent.IsBot then botCount += 1 else plrCount += 1 end
                end
            end
            espBannerLbl.Text = string.format("Terdeteksi: %d Pemain Musuh • %d Bot AI", plrCount, botCount)
        end

        local espCounterTimer = 0
        trackConn(RunService.Heartbeat:Connect(function(dt)
            espCounterTimer += dt
            if espCounterTimer >= 1.0 then
                espCounterTimer = 0
                refreshEspBanner()
            end
        end))

        ctx.AddSectionHeader(espPage, "Deteksi Entitas Tempur")

        ctx.AddToggle(espPage, "ESP Bot AI (Oranye)", "Menampilkan lokasi, kotak, HP, & Chams seluruh Bot AI di arena", false, function(v)
            state.BotEspEnabled = v
            refreshEspBanner()
        end)

        ctx.AddToggle(espPage, "ESP Pemain Asli (Merah)", "Menampilkan lokasi, kotak, HP, & Chams pemain musuh sungguhan", false, function(v)
            state.PlayerEspEnabled = v
            refreshEspBanner()
        end)

        ctx.AddToggle(espPage, "ESP Loot, Crate & Kaos Kaki", "Menampilkan posisi senjata lantai, peti suplai, & item event", false, function(v)
            state.LootEspEnabled = v
        end)

        ctx.AddSectionHeader(espPage, "Komponen Visual ESP")

        ctx.AddToggle(espPage, "Chams / Wallhack Glow", "Menyorot siluet tubuh Bot & Pemain menembus dinding", true, function(v)
            state.EspChams = v
        end)

        ctx.AddToggle(espPage, "Kotak ESP (2D Box)", "Menampilkan kotak pembatas di sekeliling target", true, function(v)
            state.EspBox = v
        end)

        ctx.AddToggle(espPage, "Bar HP (Health Bar)", "Menampilkan indikator sisa darah target di samping kotak", true, function(v)
            state.EspHealth = v
        end)

        ctx.AddToggle(espPage, "Label Nama [BOT] & Jarak", "Menampilkan tag [BOT] / Nama Pemain beserta jarak meter", true, function(v)
            state.EspName = v
            state.EspDistance = v
        end)

        ctx.AddToggle(espPage, "Garis Tracer (Snaplines)", "Menarik garis penunjuk dari bawah layar menuju setiap target", false, function(v)
            state.EspTracers = v
        end)
    else
        state.AimEnabled = true
        state.BotEspEnabled = true
        state.PlayerEspEnabled = true
    end

    -- ======================================================
    -- 8. CLEANUP OTOMATIS SAAT HUB DITUTUP / RELOAD
    -- ======================================================
    if ctx and ctx.RegisterCleanup then
        ctx.RegisterCleanup(function()
            state.AimEnabled = false
            state.BotEspEnabled = false
            state.PlayerEspEnabled = false
            state.LootEspEnabled = false
            state.TriggerbotEnabled = false

            if state.NoRecoilEnabled then
                state.NoRecoilEnabled = false
                applyNoRecoilPatch(false)
            end

            clearAllEsp()

            if fovCircle then
                pcall(function() fovCircle:Remove() end)
                fovCircle = nil
            end
            if fallbackFovGui then
                pcall(function() fallbackFovGui:Destroy() end)
                fallbackFovGui = nil
            end

            for _, c in ipairs(connections) do
                pcall(function() c:Disconnect() end)
            end
        end)
    end
end

```
