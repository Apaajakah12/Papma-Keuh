--[[
    ==========================================================
    MODUL GAME: DROPZONE BATTLE ROYALE (KOBALT)
    File      : games/DropzoneBattleRoyale.lua
    Fitur     :
      1. Combat : Smooth Aimbot (FOV + Wall Check), No Recoil
      2. ESP    : Jarak Sniper (200 - 5000 Studs / Unlimited),
                  Anti-Pixel Far Marker, Deteksi Senjata, Chams,
                  2D Box, Health Bar, Tracers, Bot AI & Loot
      3. Player : Run (WalkSpeed), Stealth Fly (Sync Shortcut),
                  Infinite Jump, Noclip, Fullbright / No Fog,
                  Custom Camera FOV (Sniper Zoom), Max Zoom
    ==========================================================
]]

return function(ctx)
    if type(ctx) ~= "table" or not ctx.CreateTab then
        return
    end

    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local Lighting = game:GetService("Lighting")

    local player = ctx.Player or Players.LocalPlayer
    local Theme = ctx.Theme or {}
    local Utils = ctx.Utils or {}
    local gameGui = ctx.ScreenGui

    -- Nonaktifkan fitur gerak umum bawaan hub agar tidak bentrok dengan tab Player game
    if ctx.Profile then
        ctx.Profile.IncludeBasic = false
    end

    -- ======================================================
    -- PENYIMPANAN STATE ASLI (UNTUK RESTORE AMAN SAAT UNLOAD)
    -- ======================================================
    local origLighting = {
        Brightness = Lighting.Brightness,
        ClockTime = Lighting.ClockTime,
        FogEnd = Lighting.FogEnd,
        FogStart = Lighting.FogStart,
        GlobalShadows = Lighting.GlobalShadows,
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
    }

    local initCam = workspace.CurrentCamera
    local origCameraFov = initCam and initCam.FieldOfView or 70
    local origMaxZoom = player.CameraMaxZoomDistance

    -- ======================================================
    -- KONFIGURASI FITUR
    -- ======================================================
    local Config = {
        -- Combat
        AimbotEnabled = false,
        AimbotShowFov = true,
        AimbotFovRadius = 135,
        AimbotSmoothness = 6,
        AimbotWallCheck = true,
        AimbotIncludeBots = true,
        AimbotHeadshot = false,
        NoRecoilEnabled = false,

        -- ESP (Sniper Range & Visibility)
        EspUnlimitedDist = false,
        EspMaxDistance = 3000,
        EspFarAssist = true,
        EspPlayers = true,
        EspBots = true,
        EspChams = true,
        EspBoxes = true,
        EspInfo = true,
        EspHealth = true,
        EspTracers = false,
        EspLoot = false,
        EspLootMaxDist = 650,

        -- Player (Movement & Tactical View)
        RunEnabled = false,
        RunSpeed = 28,
        FlyEnabled = false,
        FlySpeed = 48,
        InfJumpEnabled = false,
        JumpPower = 85,
        NoclipEnabled = false,
        FullbrightEnabled = false,
        CustomFovEnabled = false,
        CustomFovValue = 80,
        UnlockZoomEnabled = false,
    }

    -- ======================================================
    -- PEMBUATAN TAB DI JENDELA GUI GAME
    -- ======================================================
    local combatPage = ctx.CreateTab("Combat", "🎯", 1)
    local espPage = ctx.CreateTab("ESP", "👁", 2)
    local playerPage = ctx.CreateTab("Player", "🏃", 3)

    -- ======================================================
    -- TAB 1: COMBAT (AIMBOT HALUS & NO RECOIL)
    -- ======================================================
    ctx.AddInfoBanner(
        combatPage,
        "Security Safe Aktif • Aimbot menggunakan Smooth Lerp + Wall Check tanpa manipulasi Remote server.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(combatPage, "Smooth Aimbot (Tahan Klik Kanan / Aim)")

    ctx.AddToggle(combatPage, "Aktifkan Aimbot", "Membidik musuh terdekat di dalam lingkaran FOV", false, function(s)
        Config.AimbotEnabled = s
    end)

    ctx.AddToggle(combatPage, "Tampilkan Lingkaran FOV", "Menampilkan batas radius bidikan di tengah layar", true, function(s)
        Config.AimbotShowFov = s
    end)

    ctx.AddSlider(combatPage, "Radius FOV", 40, 360, 135, "PX", function(v)
        Config.AimbotFovRadius = v
    end)

    ctx.AddSlider(combatPage, "Kehalusan Bidikan (Smooth)", 1, 20, 6, "LVL", function(v)
        Config.AimbotSmoothness = v
    end)

    ctx.AddToggle(combatPage, "Cek Dinding (Wall Check)", "Hanya mengunci target yang terlihat langsung (aman)", true, function(s)
        Config.AimbotWallCheck = s
    end)

    ctx.AddToggle(combatPage, "Targetkan Bot AI", "Ikut membidik Bot AI di arena Dropzone", true, function(s)
        Config.AimbotIncludeBots = s
    end)

    ctx.AddToggle(combatPage, "Prioritas Kepala (Headshot)", "OFF = Badan (lebih stabil), ON = Kepala", false, function(s)
        Config.AimbotHeadshot = s
    end)

    ctx.AddSectionHeader(combatPage, "Kontrol Senjata")

    ctx.AddToggle(combatPage, "No Recoil (Stabilizer Kamera)", "Meredam hentakan vertikal kamera saat menembak", false, function(s)
        Config.NoRecoilEnabled = s
    end)

    -- ======================================================
    -- TAB 2: ESP (JARAK SNIPER 200 - 5000 STUDS & UNLIMITED)
    -- ======================================================
    ctx.AddInfoBanner(
        espPage,
        "Mode Sniper ESP • Mendukung deteksi hingga 5000 studs / Unlimited agar sniper jarak jauh tetap terlihat.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(espPage, "Pengaturan Jarak ESP (Sniper Range)")

    ctx.AddToggle(espPage, "ESP Jarak Tanpa Batas (Unlimited)", "Tampilkan semua musuh di seluruh peta tanpa batas jarak", false, function(s)
        Config.EspUnlimitedDist = s
    end)

    ctx.AddSlider(espPage, "Jarak Maksimal ESP", 200, 5000, 3000, "STUDS", function(v)
        Config.EspMaxDistance = v
    end)

    ctx.AddToggle(espPage, "Penanda Sniper / Jarak Jauh", "Menjaga ukuran kotak tetap jelas & menandai senjata Sniper", true, function(s)
        Config.EspFarAssist = s
    end)

    ctx.AddSectionHeader(espPage, "Visual ESP Pemain & Bot")

    ctx.AddToggle(espPage, "ESP Pemain (Player)", "Menampilkan posisi pemain asli di server", true, function(s)
        Config.EspPlayers = s
    end)

    ctx.AddToggle(espPage, "ESP Bot AI", "Menampilkan posisi Bot AI di sekitar map", true, function(s)
        Config.EspBots = s
    end)

    ctx.AddToggle(espPage, "Chams (Highlight Tembus Dinding)", "Siluet karakter melalui Adornee eksternal (aman)", true, function(s)
        Config.EspChams = s
    end)

    ctx.AddToggle(espPage, "Kotak 2D (2D Box)", "Bingkai kotak presisi di sekitar karakter lawan", true, function(s)
        Config.EspBoxes = s
    end)

    ctx.AddToggle(espPage, "Nama, Jarak & Senjata", "Menampilkan @Nama, jarak (studs), dan senjata aktif", true, function(s)
        Config.EspInfo = s
    end)

    ctx.AddToggle(espPage, "Bar Darah (Health Bar)", "Indikator sisa HP target secara real-time", true, function(s)
        Config.EspHealth = s
    end)

    ctx.AddToggle(espPage, "Garis Penunjuk (Tracers)", "Garis dari bawah layar menuju posisi lawan / sniper", false, function(s)
        Config.EspTracers = s
    end)

    ctx.AddSectionHeader(espPage, "ESP Loot & Supply")

    ctx.AddToggle(espPage, "ESP Loot / Peti / Senjata", "Menandai senjata, amunisi, dan supply drop di tanah", false, function(s)
        Config.EspLoot = s
    end)

    ctx.AddSlider(espPage, "Jarak Maksimal ESP Loot", 100, 2000, 650, "STUDS", function(v)
        Config.EspLootMaxDist = v
    end)

    -- ======================================================
    -- TAB 3: PLAYER (RUN, FLY, NOCLIP, JUMP, FOV & FULLBRIGHT)
    -- ======================================================
    ctx.AddInfoBanner(
        playerPage,
        "Kontrol Karakter & Kamera • Kecepatan dibatasi pada rentang aman agar tidak terkena rubberband server.",
        Theme.AccentDark,
        Theme.TextPrimary
    )

    ctx.AddSectionHeader(playerPage, "Pergerakan (Movement)")

    ctx.AddToggle(playerPage, "Run / Lari Cepat", "Meningkatkan kecepatan lari karakter (WalkSpeed)", false, function(s)
        Config.RunEnabled = s
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = s and Config.RunSpeed or 16
        end
    end)

    ctx.AddSlider(playerPage, "Kecepatan Lari", 16, 65, 28, "WS", function(v)
        Config.RunSpeed = v
        if Config.RunEnabled then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = v
            end
        end
    end)

    local flyToggleCtrl = nil
    local flyConn = nil

    local function stopDropFly()
        Config.FlyEnabled = false
        if flyConn then
            flyConn:Disconnect()
            flyConn = nil
        end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
        end
        if flyToggleCtrl and flyToggleCtrl.Get() ~= false then
            flyToggleCtrl.Set(false, true)
        end
    end

    local function startDropFly()
        if flyConn then
            flyConn:Disconnect()
            flyConn = nil
        end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            stopDropFly()
            return
        end

        Config.FlyEnabled = true
        hum.PlatformStand = true
        if flyToggleCtrl and flyToggleCtrl.Get() ~= true then
            flyToggleCtrl.Set(true, true)
        end

        flyConn = RunService.RenderStepped:Connect(function(dt)
            if not Config.FlyEnabled or not root or not root.Parent or hum.Health <= 0 then
                stopDropFly()
                return
            end
            local cam = workspace.CurrentCamera
            if not cam then return end

            local dir = Vector3.zero
            if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.new(0, 1, 0) end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                dir -= Vector3.new(0, 1, 0)
            end

            -- Dukungan analog HP / Touch
            if dir.Magnitude == 0 and hum.MoveDirection.Magnitude > 0.05 then
                local moveFlat = hum.MoveDirection
                local camRight = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
                local camForward = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                if camRight.Magnitude > 0.01 and camForward.Magnitude > 0.01 then
                    local forwardDot = moveFlat:Dot(camForward.Unit)
                    local rightDot = moveFlat:Dot(camRight.Unit)
                    dir = (cam.CFrame.LookVector * forwardDot) + (cam.CFrame.RightVector * rightDot)
                else
                    dir = moveFlat
                end
            end

            if dir.Magnitude > 0 then
                root.CFrame += dir.Unit * Config.FlySpeed * dt
            end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    flyToggleCtrl = ctx.AddToggle(
        playerPage,
        "Stealth Fly",
        "Terbang bebas (sinkron dengan tombol shortcut Fly)",
        false,
        function(s)
            if s then
                startDropFly()
            else
                stopDropFly()
            end
        end
    )

    -- Sinkronkan tombol shortcut Fly di Hub Utama dengan Fly di tab Player game
    if type(ctx.SetCustomFlyToggle) == "function" then
        ctx.SetCustomFlyToggle(function()
            if flyToggleCtrl then
                flyToggleCtrl.Set(not Config.FlyEnabled, false)
            end
        end)
    end

    ctx.AddSlider(playerPage, "Kecepatan Terbang", 16, 110, 48, "SPD", function(v)
        Config.FlySpeed = v
    end)

    ctx.AddToggle(playerPage, "Infinite Jump", "Melompat berkali-kali di udara", false, function(s)
        Config.InfJumpEnabled = s
    end)

    ctx.AddSlider(playerPage, "Tinggi Lompatan", 50, 140, 85, "JP", function(v)
        Config.JumpPower = v
    end)

    local savedPartCollision = setmetatable({}, { __mode = "k" })

    local function restoreNoclipParts()
        for part, origCollide in pairs(savedPartCollision) do
            if part and part.Parent and part:IsA("BasePart") then
                part.CanCollide = origCollide
            end
        end
        table.clear(savedPartCollision)
    end

    ctx.AddToggle(playerPage, "Noclip (Tembus Objek)", "Menembus tembok/rintangan & pulih otomatis saat OFF", false, function(s)
        Config.NoclipEnabled = s
        if not s then
            restoreNoclipParts()
        end
    end)

    ctx.AddSectionHeader(playerPage, "Visual & Kamera Sniper")

    local function applyFullbrightState(enabled)
        if enabled then
            Lighting.Brightness = 2.2
            Lighting.ClockTime = 14
            Lighting.FogEnd = 100000
            Lighting.FogStart = 99999
            Lighting.GlobalShadows = false
            Lighting.Ambient = Color3.fromRGB(165, 165, 165)
            Lighting.OutdoorAmbient = Color3.fromRGB(165, 165, 165)
        else
            Lighting.Brightness = origLighting.Brightness
            Lighting.ClockTime = origLighting.ClockTime
            Lighting.FogEnd = origLighting.FogEnd
            Lighting.FogStart = origLighting.FogStart
            Lighting.GlobalShadows = origLighting.GlobalShadows
            Lighting.Ambient = origLighting.Ambient
            Lighting.OutdoorAmbient = origLighting.OutdoorAmbient
        end
    end

    ctx.AddToggle(playerPage, "Fullbright & No Fog", "Hapus kabut & gelap agar sniper jarak jauh terlihat jelas", false, function(s)
        Config.FullbrightEnabled = s
        applyFullbrightState(s)
    end)

    ctx.AddToggle(playerPage, "Custom Camera FOV", "Atur sudut pandang kamera (30 = Zoom Sniper, 110 = Luas)", false, function(s)
        Config.CustomFovEnabled = s
        local cam = workspace.CurrentCamera
        if cam and not s then
            cam.FieldOfView = origCameraFov
        end
    end)

    ctx.AddSlider(playerPage, "Nilai FOV Kamera", 30, 120, 80, "DEG", function(v)
        Config.CustomFovValue = v
        local cam = workspace.CurrentCamera
        if cam and Config.CustomFovEnabled then
            cam.FieldOfView = v
        end
    end)

    ctx.AddToggle(playerPage, "Unlock Max Camera Zoom", "Perluas jarak zoom kamera untuk memantau sekitar", false, function(s)
        Config.UnlockZoomEnabled = s
        player.CameraMaxZoomDistance = s and 250 or origMaxZoom
    end)

    -- ======================================================
    -- LOGIKA PLAYER MOVEMENT & VISUAL KAMERA
    -- ======================================================
    local lastJumpTick = 0
    ctx.TrackConnection(UserInputService.JumpRequest:Connect(function()
        if not Config.InfJumpEnabled or Config.FlyEnabled then
            return
        end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then
            return
        end
        local now = os.clock()
        if (now - lastJumpTick) < 0.08 then
            return
        end
        lastJumpTick = now
        if hum.Sit then
            hum.Sit = false
        end
        local vel = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(vel.X, Config.JumpPower, vel.Z)
    end))

    ctx.TrackConnection(RunService.Stepped:Connect(function()
        if Config.NoclipEnabled and player.Character then
            for _, part in ipairs(player.Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    if savedPartCollision[part] == nil then
                        savedPartCollision[part] = part.CanCollide
                    end
                    if part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end
    end))

    -- ======================================================
    -- SISTEM DETEKSI TARGET (PEMAIN, BOT AI, SENJATA & LOOT)
    -- ======================================================
    local SNIPER_KEYWORDS = {
        "sniper", "awm", "awp", "kar98", "m24", "barrett", "svd",
        "dragunov", "marksman", "dmr", "mosin", "intervention", "scout", "bolt"
    }

    local LOOT_KEYWORDS = {
        "loot", "drop", "airdrop", "supply", "crate", "chest",
        "ammo", "medkit", "armor", "vest", "helmet", "weapon", "gun"
    }

    local function isSniperWeaponName(nameStr)
        if type(nameStr) ~= "string" or nameStr == "" then
            return false
        end
        if type(Utils.MatchesAny) == "function" then
            return Utils.MatchesAny(nameStr, SNIPER_KEYWORDS)
        end
        local lower = nameStr:lower()
        for _, kw in ipairs(SNIPER_KEYWORDS) do
            if lower:find(kw, 1, true) then
                return true
            end
        end
        return false
    end

    local function getEquippedWeaponName(char)
        if not char then return "" end
        local tool = char:FindFirstChildWhichIsA("Tool")
        if tool then
            return tool.Name
        end
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Model") and child.Name ~= "Hair" and child.Name ~= "Accessory" then
                if child:FindFirstChild("Handle") or child:FindFirstChild("Muzzle") or child:FindFirstChild("Barrel") then
                    return child.Name
                end
            end
        end
        local attrWeapon = char:GetAttribute("EquippedWeapon") or char:GetAttribute("CurrentWeapon") or char:GetAttribute("Weapon")
        if type(attrWeapon) == "string" then
            return attrWeapon
        end
        return ""
    end

    local function getModelAnchorPart(model)
        if not model then return nil end
        return model:FindFirstChild("HumanoidRootPart")
            or model.PrimaryPart
            or model:FindFirstChild("UpperTorso")
            or model:FindFirstChild("Torso")
            or model:FindFirstChild("Head")
            or model:FindFirstChildWhichIsA("BasePart")
    end

    local cachedBotModels = {}
    local cachedLootItems = {}
    local lastCacheScan = 0

    local function scanWorkspaceEntities()
        table.clear(cachedBotModels)
        table.clear(cachedLootItems)

        local myChar = player.Character
        local playerChars = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                playerChars[plr.Character] = true
            end
        end

        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst:IsA("Model") and inst ~= myChar and not playerChars[inst] then
                local hum = inst:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local anchor = getModelAnchorPart(inst)
                    if anchor then
                        table.insert(cachedBotModels, inst)
                    end
                elseif Config.EspLoot then
                    local nLower = inst.Name:lower()
                    for _, kw in ipairs(LOOT_KEYWORDS) do
                        if nLower:find(kw, 1, true) then
                            local part = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart")
                            if part then
                                table.insert(cachedLootItems, { Instance = inst, Part = part, Name = inst.Name })
                            end
                            break
                        end
                    end
                end
            elseif Config.EspLoot and inst:IsA("Tool") and inst.Parent and not inst.Parent:FindFirstChildOfClass("Humanoid") then
                local handle = inst:FindFirstChild("Handle") or inst:FindFirstChildWhichIsA("BasePart")
                if handle then
                    table.insert(cachedLootItems, { Instance = inst, Part = handle, Name = inst.Name })
                end
            end
        end
    end

    -- ======================================================
    -- RENDERER ESP (DRAWING API + CHAMS EKSTERNAL AMAN)
    -- ======================================================
    local hasDrawing = (type(Drawing) == "table" or type(Drawing) == "function") and type(Drawing.new) == "function"
    local espDrawings = {}
    local lootDrawings = {}
    local chamsByModel = {}

    local chamsFolder = Instance.new("Folder")
    chamsFolder.Name = "PK_ExternalChams"
    if gameGui then
        chamsFolder.Parent = gameGui
    end

    local fovCircle = nil
    if hasDrawing then
        pcall(function()
            fovCircle = Drawing.new("Circle")
            fovCircle.Thickness = 1.3
            fovCircle.NumSides = 64
            fovCircle.Filled = false
            fovCircle.Transparency = 0.85
            fovCircle.Color = Color3.fromRGB(0, 210, 255)
            fovCircle.Visible = false
        end)
    end

    local function newDrawingObj(drawType)
        if not hasDrawing then return nil end
        local ok, obj = pcall(Drawing.new, drawType)
        return ok and obj or nil
    end

    local function getOrCreateEntityDrawings(key)
        local bundle = espDrawings[key]
        if bundle then return bundle end

        bundle = {
            BoxOutline = newDrawingObj("Square"),
            Box = newDrawingObj("Square"),
            HealthBg = newDrawingObj("Square"),
            HealthFill = newDrawingObj("Square"),
            Tracer = newDrawingObj("Line"),
            InfoText = newDrawingObj("Text"),
        }

        if bundle.BoxOutline then
            bundle.BoxOutline.Thickness = 2.4
            bundle.BoxOutline.Filled = false
            bundle.BoxOutline.Color = Color3.new(0, 0, 0)
            bundle.BoxOutline.Transparency = 0.8
        end
        if bundle.Box then
            bundle.Box.Thickness = 1.2
            bundle.Box.Filled = false
            bundle.Box.Transparency = 1
        end
        if bundle.HealthBg then
            bundle.HealthBg.Filled = true
            bundle.HealthBg.Color = Color3.new(0, 0, 0)
            bundle.HealthBg.Transparency = 0.75
        end
        if bundle.HealthFill then
            bundle.HealthFill.Filled = true
            bundle.HealthFill.Transparency = 1
        end
        if bundle.Tracer then
            bundle.Tracer.Thickness = 1.2
            bundle.Tracer.Transparency = 0.85
        end
        if bundle.InfoText then
            bundle.InfoText.Size = 13
            bundle.InfoText.Center = true
            bundle.InfoText.Outline = true
            bundle.InfoText.OutlineColor = Color3.new(0, 0, 0)
            bundle.InfoText.Font = 2
            bundle.InfoText.Transparency = 1
        end

        espDrawings[key] = bundle
        return bundle
    end

    local function hideEntityDrawings(bundle)
        if not bundle then return end
        if bundle.BoxOutline then bundle.BoxOutline.Visible = false end
        if bundle.Box then bundle.Box.Visible = false end
        if bundle.HealthBg then bundle.HealthBg.Visible = false end
        if bundle.HealthFill then bundle.HealthFill.Visible = false end
        if bundle.Tracer then bundle.Tracer.Visible = false end
        if bundle.InfoText then bundle.InfoText.Visible = false end
    end

    local function destroyEntityDrawings(key)
        local bundle = espDrawings[key]
        if not bundle then return end
        for _, obj in pairs(bundle) do
            pcall(function() obj:Remove() end)
        end
        espDrawings[key] = nil
    end

    local function syncChamsForModel(model, enabled, color)
        local hl = chamsByModel[model]
        if not enabled or not model or not model.Parent then
            if hl then
                pcall(function() hl:Destroy() end)
                chamsByModel[model] = nil
            end
            return
        end

        if not hl or not hl.Parent then
            hl = Instance.new("Highlight")
            hl.Name = "PK_AdorneeHL"
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.FillTransparency = 0.58
            hl.OutlineTransparency = 0
            hl.Parent = chamsFolder
            chamsByModel[model] = hl
        end

        hl.Adornee = model
        hl.FillColor = color
        hl.OutlineColor = Color3.new(1, 1, 1)
        hl.Enabled = true
    end

    -- ======================================================
    -- SMOOTH AIMBOT + NO RECOIL
    -- ======================================================
    local function isAimingActive()
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            return true
        end
        -- Pada HP / Touch, aktif saat tombol tembak / sentuh layar ditekan
        if UserInputService.TouchEnabled and #UserInputService:GetMouseButtonsPressed() > 0 then
            return true
        end
        return false
    end

    local raycastParams = RaycastParams.new()
    raycastParams.FilterType = Enum.RaycastFilterType.Exclude
    raycastParams.IgnoreWater = true

    local function isTargetVisible(camOrigin, targetPart, targetChar)
        if not Config.AimbotWallCheck then
            return true
        end
        local myChar = player.Character
        raycastParams.FilterDescendantsInstances = myChar and { myChar, targetChar } or { targetChar }
        local dir = targetPart.Position - camOrigin
        local result = workspace:Raycast(camOrigin, dir, raycastParams)
        return result == nil
    end

    local function findBestAimbotTarget(cam)
        local vpSize = cam.ViewportSize
        local center = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
        local bestPart = nil
        local bestDistPx = Config.AimbotFovRadius
        local myChar = player.Character

        local function evaluateCharacter(char)
            if not char or char == myChar or not char.Parent then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return end

            local aimPart = Config.AimbotHeadshot
                and (char:FindFirstChild("Head") or getModelAnchorPart(char))
                or (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or getModelAnchorPart(char))
            if not aimPart then return end

            local screenPos, onScreen = cam:WorldToViewportPoint(aimPart.Position)
            if not onScreen or screenPos.Z <= 0 then return end

            local distPx = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
            if distPx <= bestDistPx then
                if isTargetVisible(cam.CFrame.Position, aimPart, char) then
                    bestDistPx = distPx
                    bestPart = aimPart
                end
            end
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player and plr.Character then
                evaluateCharacter(plr.Character)
            end
        end

        if Config.AimbotIncludeBots then
            for _, botModel in ipairs(cachedBotModels) do
                evaluateCharacter(botModel)
            end
        end

        return bestPart
    end

    local lastCamLookY = nil

    -- ======================================================
    -- LOOP UTAMA RENDERSTEPPED (ESP SNIPER, AIMBOT, KAMERA)
    -- ======================================================
    ctx.TrackConnection(RunService.RenderStepped:Connect(function(dt)
        local cam = workspace.CurrentCamera
        if not cam then return end

        local now = os.clock()
        if (now - lastCacheScan) >= 1.1 then
            lastCacheScan = now
            scanWorkspaceEntities()
        end

        -- 1. Pertahankan WalkSpeed & Camera FOV / Zoom
        local myChar = player.Character
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

        if Config.RunEnabled and myHum and myHum.Health > 0 and myHum.WalkSpeed ~= Config.RunSpeed then
            myHum.WalkSpeed = Config.RunSpeed
        end

        if Config.CustomFovEnabled and math.abs(cam.FieldOfView - Config.CustomFovValue) > 0.1 then
            cam.FieldOfView = Config.CustomFovValue
        end

        if Config.FullbrightEnabled and Lighting.FogEnd < 50000 then
            applyFullbrightState(true)
        end

        -- 2. Lingkaran FOV & Smooth Aimbot
        local vpSize = cam.ViewportSize
        if fovCircle then
            fovCircle.Position = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.5)
            fovCircle.Radius = Config.AimbotFovRadius
            fovCircle.Visible = Config.AimbotEnabled and Config.AimbotShowFov
        end

        if Config.AimbotEnabled and isAimingActive() then
            local targetPart = findBestAimbotTarget(cam)
            if targetPart then
                local goalCFrame = CFrame.lookAt(cam.CFrame.Position, targetPart.Position)
                local alpha = math.clamp(1 / math.max(1, Config.AimbotSmoothness), 0.05, 1)
                cam.CFrame = cam.CFrame:Lerp(goalCFrame, alpha)
            end
        end

        -- 3. No Recoil (Meredam lonjakan pitch vertikal mendadak saat menembak)
        if Config.NoRecoilEnabled and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            local _, currentPitch, _ = cam.CFrame:ToEulerAnglesYXZ()
            if lastCamLookY ~= nil then
                local pitchJump = currentPitch - lastCamLookY
                if pitchJump > 0.004 and pitchJump < 0.18 then
                    cam.CFrame = cam.CFrame * CFrame.Angles(-pitchJump * 0.88, 0, 0)
                end
            end
        end
        local _, curPitchNow, _ = cam.CFrame:ToEulerAnglesYXZ()
        lastCamLookY = curPitchNow

        -- 4. Update ESP Pemain & Bot AI (Dengan Jarak Sniper 200 - 5000 Studs / Unlimited)
        local activeKeys = {}
        local activeModels = {}
        local camPos = cam.CFrame.Position
        local refOrigin = myRoot and myRoot.Position or camPos
        local maxAllowedDist = Config.EspUnlimitedDist and math.huge or Config.EspMaxDistance

        local function renderTargetEsp(key, char, displayName, isBot)
            if not char or not char.Parent then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return end

            local anchor = getModelAnchorPart(char)
            if not anchor then return end

            local distStuds = (refOrigin - anchor.Position).Magnitude
            if distStuds > maxAllowedDist then
                syncChamsForModel(char, false, Color3.new(1, 1, 1))
                return
            end

            activeKeys[key] = true
            activeModels[char] = true

            local weaponName = getEquippedWeaponName(char)
            local hasSniper = isSniperWeaponName(weaponName)
            local isFarTarget = (distStuds >= 700)

            -- Warna otomatis: Ungu/Kuning menyala untuk Sniper atau musuh jarak jauh agar mudah dikenali
            local espColor
            if hasSniper then
                espColor = Color3.fromRGB(255, 65, 220) -- Magenta terang khusus Sniper
            elseif isFarTarget and Config.EspFarAssist then
                espColor = Color3.fromRGB(255, 195, 40) -- Emas terang untuk posisi jarak jauh
            elseif isBot then
                espColor = Color3.fromRGB(0, 225, 255)  -- Cyan untuk Bot AI
            else
                espColor = Color3.fromRGB(255, 75, 85)  -- Merah untuk Pemain
            end

            syncChamsForModel(char, Config.EspChams, espColor)

            local bundle = getOrCreateEntityDrawings(key)
            local screenPos, onScreen = cam:WorldToViewportPoint(anchor.Position)

            if not onScreen or screenPos.Z <= 0 then
                hideEntityDrawings(bundle)
                return
            end

            -- Hitung proyeksi tinggi & lebar kotak dari atas kepala ke bawah kaki
            local topWorld = anchor.Position + Vector3.new(0, 2.8, 0)
            local botWorld = anchor.Position - Vector3.new(0, 3.0, 0)
            local topScreen = cam:WorldToViewportPoint(topWorld)
            local botScreen = cam:WorldToViewportPoint(botWorld)

            local rawHeight = math.abs(botScreen.Y - topScreen.Y)
            local rawWidth = rawHeight * 0.56

            -- Anti-Hilang Jarak Jauh: Jaga ukuran kotak minimum agar sniper 2000+ studs tidak jadi 1 piksel
            local minH = Config.EspFarAssist and 16 or 4
            local minW = Config.EspFarAssist and 10 or 3
            local boxH = math.max(rawHeight, minH)
            local boxW = math.max(rawWidth, minW)

            local boxX = screenPos.X - (boxW * 0.5)
            local boxY = screenPos.Y - (boxH * 0.5)

            -- Kotak 2D
            if bundle.Box and bundle.BoxOutline then
                bundle.BoxOutline.Visible = Config.EspBoxes
                bundle.Box.Visible = Config.EspBoxes
                if Config.EspBoxes then
                    bundle.BoxOutline.Position = Vector2.new(boxX, boxY)
                    bundle.BoxOutline.Size = Vector2.new(boxW, boxH)
                    bundle.Box.Position = Vector2.new(boxX, boxY)
                    bundle.Box.Size = Vector2.new(boxW, boxH)
                    bundle.Box.Color = espColor
                end
            end

            -- Health Bar
            if bundle.HealthBg and bundle.HealthFill then
                bundle.HealthBg.Visible = Config.EspHealth
                bundle.HealthFill.Visible = Config.EspHealth
                if Config.EspHealth then
                    local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                    local barW = 3
                    local barX = boxX - 5
                    bundle.HealthBg.Position = Vector2.new(barX - 1, boxY - 1)
                    bundle.HealthBg.Size = Vector2.new(barW + 2, boxH + 2)

                    local fillH = math.max(1, boxH * hpRatio)
                    bundle.HealthFill.Position = Vector2.new(barX, boxY + (boxH - fillH))
                    bundle.HealthFill.Size = Vector2.new(barW, fillH)
                    bundle.HealthFill.Color = Color3.fromRGB(
                        math.floor(255 * (1 - hpRatio)),
                        math.floor(230 * hpRatio),
                        65
                    )
                end
            end

            -- Label Nama, Jarak & Senjata
            if bundle.InfoText then
                bundle.InfoText.Visible = Config.EspInfo
                if Config.EspInfo then
                    local distInt = math.floor(distStuds + 0.5)
                    local tagPrefix = hasSniper and "[SNIPER] " or ((isFarTarget and Config.EspFarAssist) and "[JAUH] " or "")
                    local weaponSuffix = (weaponName ~= "") and (" • " .. weaponName) or ""
                    bundle.InfoText.Text = string.format("%s%s [%d studs]%s", tagPrefix, displayName, distInt, weaponSuffix)
                    bundle.InfoText.Position = Vector2.new(screenPos.X, boxY - 16)
                    bundle.InfoText.Color = espColor
                end
            end

            -- Garis Tracer
            if bundle.Tracer then
                bundle.Tracer.Visible = Config.EspTracers
                if Config.EspTracers then
                    bundle.Tracer.From = Vector2.new(vpSize.X * 0.5, vpSize.Y)
                    bundle.Tracer.To = Vector2.new(screenPos.X, boxY + boxH)
                    bundle.Tracer.Color = espColor
                end
            end
        end

        if Config.EspPlayers then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and plr.Character then
                    renderTargetEsp("PLR_" .. tostring(plr.UserId), plr.Character, plr.Name, false)
                end
            end
        end

        if Config.EspBots then
            for _, botModel in ipairs(cachedBotModels) do
                if botModel and botModel.Parent then
                    renderTargetEsp("BOT_" .. tostring(botModel), botModel, "[BOT] " .. botModel.Name, true)
                end
            end
        end

        -- Bersihkan ESP target yang sudah keluar jarak / mati
        for key in pairs(espDrawings) do
            if not activeKeys[key] then
                destroyEntityDrawings(key)
            end
        end
        for model in pairs(chamsByModel) do
            if not activeModels[model] then
                syncChamsForModel(model, false, Color3.new(1, 1, 1))
            end
        end

        -- 5. ESP Loot / Supply Drop
        local activeLootKeys = {}
        if Config.EspLoot and hasDrawing then
            for _, item in ipairs(cachedLootItems) do
                local part = item.Part
                if part and part.Parent then
                    local dist = (refOrigin - part.Position).Magnitude
                    if dist <= Config.EspLootMaxDist then
                        local lKey = tostring(item.Instance)
                        activeLootKeys[lKey] = true
                        local lText = lootDrawings[lKey]
                        if not lText then
                            lText = newDrawingObj("Text")
                            if lText then
                                lText.Size = 12
                                lText.Center = true
                                lText.Outline = true
                                lText.OutlineColor = Color3.new(0, 0, 0)
                                lText.Color = Color3.fromRGB(85, 240, 145)
                                lText.Font = 2
                            end
                            lootDrawings[lKey] = lText
                        end
                        if lText then
                            local sp, onScr = cam:WorldToViewportPoint(part.Position)
                            lText.Visible = onScr and sp.Z > 0
                            if lText.Visible then
                                lText.Position = Vector2.new(sp.X, sp.Y)
                                lText.Text = string.format("[LOOT] %s (%dm)", item.Name, math.floor(dist + 0.5))
                            end
                        end
                    end
                end
            end
        end

        for lKey, lObj in pairs(lootDrawings) do
            if not activeLootKeys[lKey] then
                pcall(function() lObj:Remove() end)
                lootDrawings[lKey] = nil
            end
        end
    end))

    -- ======================================================
    -- CLEANUP SAAT JENDELA GAME DITUTUP / UNLOAD
    -- ======================================================
    if type(ctx.RegisterCleanup) == "function" then
        ctx.RegisterCleanup(function()
            stopDropFly()
            restoreNoclipParts()
            applyFullbrightState(false)

            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = 16
            end

            local cam = workspace.CurrentCamera
            if cam then
                cam.FieldOfView = origCameraFov
            end
            player.CameraMaxZoomDistance = origMaxZoom

            if fovCircle then
                pcall(function() fovCircle:Remove() end)
                fovCircle = nil
            end

            for key in pairs(espDrawings) do
                destroyEntityDrawings(key)
            end
            for lKey, lObj in pairs(lootDrawings) do
                pcall(function() lObj:Remove() end)
                lootDrawings[lKey] = nil
            end
            for model in pairs(chamsByModel) do
                syncChamsForModel(model, false, Color3.new(1, 1, 1))
            end
            if chamsFolder and chamsFolder.Parent then
                chamsFolder:Destroy()
            end
        end)
    end
end
