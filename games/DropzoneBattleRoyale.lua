--[[
    ==========================================================
    MODUL GAME: DROPZONE BATTLE ROYALE (KOBALT)
    File      : games/DropzoneBattleRoyale.lua
    Fitur     :
      1. Combat : Smooth Aimbot (FOV + Wall Check), No Recoil
      2. ESP    : Pemisahan Bersih Bot ("BOT" • Orange) vs
                  Pemain Asli (Nama Pemain • Merah), Jarak Sniper
                  (200 - 5000 Studs / Unlimited), Chams, Box, HP
      3. Player : Smooth Anti-Stutter Run, Stealth Fly (Sync Shortcut),
                  Infinite Jump, Noclip, Fullbright / No Fog, FOV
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
    local gameGui = ctx.ScreenGui

    -- Nonaktifkan gerak umum bawaan hub agar tidak bentrok dengan tab Player game
    if ctx.Profile then
        ctx.Profile.IncludeBasic = false
    end

    -- ======================================================
    -- PENYIMPANAN STATE ASLI (RESTORE AMAN SAAT UNLOAD)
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

    -- Warna tetap sesuai spesifikasi:
    -- Pemain Asli = MERAH | Bot AI = ORANGE
    local COLOR_PLAYER = Color3.fromRGB(255, 45, 55)
    local COLOR_BOT    = Color3.fromRGB(255, 140, 0)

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

        -- ESP (Bersih & Jarak Sniper)
        EspUnlimitedDist = false,
        EspMaxDistance = 3000,
        EspFarAssist = true,
        EspPlayers = true,
        EspBots = true,
        EspChams = true,
        EspBoxes = true,
        EspNames = true,
        EspShowDistance = false, -- Default OFF agar murni "BOT" & Nama Pemain saja
        EspHealth = true,
        EspTracers = false,
        EspLoot = false,
        EspLootMaxDist = 650,

        -- Player (Anti-Stutter Run & Tactical View)
        RunEnabled = false,
        RunSpeed = 28,
        RunSmoothAntiStutter = true,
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
    -- SPOOF WALKSPEED LOKAL (MENCEGAH SKRIP GAME MENAHAN LARI)
    -- ======================================================
    pcall(function()
        if getgenv and not getgenv()._PK_DropWalkSpoof then
            getgenv()._PK_DropWalkSpoof = true
            if type(hookmetamethod) == "function" then
                local oldIdx
                oldIdx = hookmetamethod(game, "__index", function(self, key)
                    if not checkcaller() and Config.RunEnabled and key == "WalkSpeed" then
                        if typeof(self) == "Instance" and self:IsA("Humanoid") then
                            local char = player.Character
                            if char and self:IsDescendantOf(char) then
                                return 16
                            end
                        end
                    end
                    return oldIdx(self, key)
                end)
            end
        end
    end)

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
    -- TAB 2: ESP (PEMAIN = MERAH | BOT = ORANGE)
    -- ======================================================
    ctx.AddInfoBanner(
        espPage,
        "Pemain Asli = MERAH (Nama Pemain) • Bot AI = ORANGE (Tulisan BOT) • Mendukung jarak hingga 5000 studs.",
        Theme.AccentDark,
        Theme.Accent
    )

    ctx.AddSectionHeader(espPage, "Jarak Deteksi ESP (Sniper Range)")

    ctx.AddToggle(espPage, "ESP Jarak Tanpa Batas (Unlimited)", "Deteksi semua pemain & bot di seluruh penjuru map", false, function(s)
        Config.EspUnlimitedDist = s
    end)

    ctx.AddSlider(espPage, "Jarak Maksimal ESP", 200, 5000, 3000, "STUDS", function(v)
        Config.EspMaxDistance = v
    end)

    ctx.AddToggle(espPage, "Anti-Hilang Jarak Jauh", "Menjaga kotak tetap terlihat jelas meski musuh 2000+ studs", true, function(s)
        Config.EspFarAssist = s
    end)

    ctx.AddSectionHeader(espPage, "Filter & Tampilan ESP")

    ctx.AddToggle(espPage, "ESP Pemain Asli (Merah)", "Menampilkan nama pemain asli dengan warna Merah", true, function(s)
        Config.EspPlayers = s
    end)

    ctx.AddToggle(espPage, "ESP Bot AI (Orange)", "Menampilkan tulisan BOT saja dengan warna Orange", true, function(s)
        Config.EspBots = s
    end)

    ctx.AddToggle(espPage, "Chams (Highlight Tembus Dinding)", "Siluet karakter Merah (Pemain) & Orange (Bot)", true, function(s)
        Config.EspChams = s
    end)

    ctx.AddToggle(espPage, "Kotak 2D (2D Box)", "Bingkai kotak presisi di sekitar karakter", true, function(s)
        Config.EspBoxes = s
    end)

    ctx.AddToggle(espPage, "Tampilkan Nama / Label BOT", "Pemain Asli = Nama Pemain | Bot = BOT", true, function(s)
        Config.EspNames = s
    end)

    ctx.AddToggle(espPage, "Sertakan Angka Jarak (Studs)", "Opsional: menambahkan jarak (m) di samping nama", false, function(s)
        Config.EspShowDistance = s
    end)

    ctx.AddToggle(espPage, "Bar Darah (Health Bar)", "Indikator sisa HP di sisi kiri kotak", true, function(s)
        Config.EspHealth = s
    end)

    ctx.AddToggle(espPage, "Garis Penunjuk (Tracers)", "Garis penunjuk dari bawah layar (Merah / Orange)", false, function(s)
        Config.EspTracers = s
    end)

    ctx.AddSectionHeader(espPage, "ESP Loot & Supply")

    ctx.AddToggle(espPage, "ESP Loot / Peti / Senjata", "Menandai senjata, amunisi, dan supply drop", false, function(s)
        Config.EspLoot = s
    end)

    ctx.AddSlider(espPage, "Jarak Maksimal ESP Loot", 100, 2000, 650, "STUDS", function(v)
        Config.EspLootMaxDist = v
    end)

    -- ======================================================
    -- TAB 3: PLAYER (ANTI-STUTTER RUN, FLY, NOCLIP, JUMP, FOV)
    -- ======================================================
    ctx.AddInfoBanner(
        playerPage,
        "Mode Run Anti-Sendat aktif secara default agar tidak bentrok dengan sistem stamina & senjata game.",
        Theme.AccentDark,
        Theme.TextPrimary
    )

    ctx.AddSectionHeader(playerPage, "Pergerakan (Movement)")

    ctx.AddToggle(playerPage, "Run / Lari Cepat", "Meningkatkan kecepatan lari secara halus tanpa tersendat", false, function(s)
        Config.RunEnabled = s
        if not s then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and not Config.RunSmoothAntiStutter then
                hum.WalkSpeed = 16
            end
        end
    end)

    ctx.AddSlider(playerPage, "Kecepatan Lari", 16, 60, 28, "SPD", function(v)
        Config.RunSpeed = v
    end)

    ctx.AddToggle(playerPage, "Mode Smooth Anti-Sendat", "ON = Dorongan CFrame mulus (anti bentrok), OFF = WalkSpeed biasa", true, function(s)
        Config.RunSmoothAntiStutter = s
        if s then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.WalkSpeed > 24 then
                hum.WalkSpeed = 16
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
    -- MESIN RUN ANTI-SENDAT (HEARTBEAT + WALL RAYCAST)
    -- ======================================================
    local runWallParams = RaycastParams.new()
    runWallParams.FilterType = Enum.RaycastFilterType.Exclude
    runWallParams.IgnoreWater = true

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        if not Config.RunEnabled or Config.FlyEnabled then
            return
        end

        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 or hum.Sit then
            return
        end

        if Config.RunSmoothAntiStutter then
            local moveDir = hum.MoveDirection
            if moveDir.Magnitude > 0.05 then
                local flatDir = Vector3.new(moveDir.X, 0, moveDir.Z)
                if flatDir.Magnitude > 0.01 then
                    flatDir = flatDir.Unit
                    local currentBaseSpeed = math.clamp(hum.WalkSpeed, 8, 26)
                    local extraSpeed = math.max(0, Config.RunSpeed - currentBaseSpeed)

                    if extraSpeed > 0 then
                        local stepDist = extraSpeed * math.min(dt, 0.05)

                        -- Cek dinding di depan agar karakter tidak bergetar/tersangkut saat menempel tembok
                        if not Config.NoclipEnabled then
                            runWallParams.FilterDescendantsInstances = { char }
                            local hit = workspace:Raycast(root.Position, flatDir * (stepDist + 1.6), runWallParams)
                            if hit and hit.Instance and hit.Instance.CanCollide then
                                -- Geser menyusuri permukaan dinding (wall-slide) agar tetap mulus
                                local slideDir = flatDir - (hit.Normal * flatDir:Dot(hit.Normal))
                                if slideDir.Magnitude > 0.05 then
                                    root.CFrame = root.CFrame + (slideDir.Unit * (stepDist * 0.65))
                                end
                                return
                            end
                        end

                        root.CFrame = root.CFrame + (flatDir * stepDist)
                    end
                end
            end
        else
            if hum.WalkSpeed ~= Config.RunSpeed then
                hum.WalkSpeed = Config.RunSpeed
            end
        end
    end))

    -- Infinite Jump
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

    -- Noclip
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
    -- DETEKSI TARGET BERSIH (UNIQUE BOT ID + FILTER NPC STATIS)
    -- ======================================================
    local LOOT_KEYWORDS = {
        "loot", "drop", "airdrop", "supply", "crate", "chest",
        "ammo", "medkit", "armor", "vest", "helmet", "weapon", "gun"
    }

    local function getModelAnchorPart(model)
        if not model then return nil end
        return model:FindFirstChild("HumanoidRootPart")
            or model:FindFirstChild("UpperTorso")
            or model:FindFirstChild("Torso")
            or model.PrimaryPart
            or model:FindFirstChild("Head")
    end

    -- ID unik per instance bot agar tidak pernah bentrok meski nama model sama
    local botUidMap = setmetatable({}, { __mode = "k" })
    local nextBotUid = 0
    local function getUniqueBotKey(model)
        local uid = botUidMap[model]
        if not uid then
            nextBotUid += 1
            uid = nextBotUid
            botUidMap[model] = uid
        end
        return "BOT_" .. tostring(uid)
    end

    local cachedBotModels = {}
    local cachedLootItems = {}
    local lastCacheScan = 0

    local function scanWorkspaceEntities()
        table.clear(cachedBotModels)
        table.clear(cachedLootItems)

        local myChar = player.Character
        local cam = workspace.CurrentCamera
        local playerChars = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                playerChars[plr.Character] = true
            end
        end

        for _, inst in ipairs(workspace:GetDescendants()) do
            if inst:IsA("Model") and inst ~= myChar and not playerChars[inst] then
                -- Abaikan viewmodel senjata di dalam kamera
                if cam and inst:IsDescendantOf(cam) then
                    continue
                end

                local hum = inst:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead then
                    local anchor = getModelAnchorPart(inst)
                    -- Abaikan NPC/patung statis lobby yang di-Anchored
                    if anchor and not anchor.Anchored then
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
    -- RENDERER ESP RAPI (PEMAIN = MERAH | BOT = ORANGE)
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
            NameText = newDrawingObj("Text"),
        }

        if bundle.BoxOutline then
            bundle.BoxOutline.Thickness = 2.2
            bundle.BoxOutline.Filled = false
            bundle.BoxOutline.Color = Color3.new(0, 0, 0)
            bundle.BoxOutline.Transparency = 0.85
        end
        if bundle.Box then
            bundle.Box.Thickness = 1.2
            bundle.Box.Filled = false
            bundle.Box.Transparency = 1
        end
        if bundle.HealthBg then
            bundle.HealthBg.Filled = true
            bundle.HealthBg.Color = Color3.new(0, 0, 0)
            bundle.HealthBg.Transparency = 0.8
        end
        if bundle.HealthFill then
            bundle.HealthFill.Filled = true
            bundle.HealthFill.Transparency = 1
        end
        if bundle.Tracer then
            bundle.Tracer.Thickness = 1.1
            bundle.Tracer.Transparency = 0.85
        end
        if bundle.NameText then
            bundle.NameText.Size = 13
            bundle.NameText.Center = true
            bundle.NameText.Outline = true
            bundle.NameText.OutlineColor = Color3.new(0, 0, 0)
            bundle.NameText.Font = 2
            bundle.NameText.Transparency = 1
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
        if bundle.NameText then bundle.NameText.Visible = false end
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
            hl.FillTransparency = 0.55
            hl.OutlineTransparency = 0
            hl.Parent = chamsFolder
            chamsByModel[model] = hl
        end

        hl.Adornee = model
        hl.FillColor = color
        hl.OutlineColor = color
        hl.Enabled = true
    end

    -- ======================================================
    -- SMOOTH AIMBOT + NO RECOIL
    -- ======================================================
    local function isAimingActive()
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            return true
        end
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
    -- LOOP UTAMA RENDERSTEPPED (ESP BERSIH, AIMBOT, KAMERA)
    -- ======================================================
    ctx.TrackConnection(RunService.RenderStepped:Connect(function()
        local cam = workspace.CurrentCamera
        if not cam then return end

        local now = os.clock()
        if (now - lastCacheScan) >= 1.0 then
            lastCacheScan = now
            scanWorkspaceEntities()
        end

        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

        if Config.CustomFovEnabled and math.abs(cam.FieldOfView - Config.CustomFovValue) > 0.1 then
            cam.FieldOfView = Config.CustomFovValue
        end

        if Config.FullbrightEnabled and Lighting.FogEnd < 50000 then
            applyFullbrightState(true)
        end

        -- Lingkaran FOV & Smooth Aimbot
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

        -- No Recoil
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

        -- Update ESP Pemain (MERAH) & Bot (ORANGE)
        local activeKeys = {}
        local activeModels = {}
        local refOrigin = myRoot and myRoot.Position or cam.CFrame.Position
        local maxAllowedDist = Config.EspUnlimitedDist and math.huge or Config.EspMaxDistance

        local function renderTargetEsp(key, char, cleanLabel, isBot)
            if not char or not char.Parent then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then return end

            local anchor = getModelAnchorPart(char)
            if not anchor then return end

            local distStuds = (refOrigin - anchor.Position).Magnitude
            if distStuds > maxAllowedDist then
                syncChamsForModel(char, false, COLOR_PLAYER)
                return
            end

            activeKeys[key] = true
            activeModels[char] = true

            -- Warna tegas: Bot = ORANGE, Pemain Asli = MERAH
            local espColor = isBot and COLOR_BOT or COLOR_PLAYER

            syncChamsForModel(char, Config.EspChams, espColor)

            local bundle = getOrCreateEntityDrawings(key)
            local screenPos, onScreen = cam:WorldToViewportPoint(anchor.Position)

            if not onScreen or screenPos.Z <= 0 then
                hideEntityDrawings(bundle)
                return
            end

            -- Proyeksi akurat dari puncak kepala sampai ujung kaki karakter
            local headPart = char:FindFirstChild("Head")
            local topWorld = headPart
                and (headPart.Position + Vector3.new(0, headPart.Size.Y * 0.65, 0))
                or (anchor.Position + Vector3.new(0, 2.6, 0))
            local botWorld = anchor.Position - Vector3.new(0, 2.9, 0)

            local topScreen = cam:WorldToViewportPoint(topWorld)
            local botScreen = cam:WorldToViewportPoint(botWorld)

            local rawHeight = math.abs(botScreen.Y - topScreen.Y)
            local rawWidth = rawHeight * 0.54

            local minH = Config.EspFarAssist and 14 or 4
            local minW = Config.EspFarAssist and 9 or 3
            local boxH = math.floor(math.max(rawHeight, minH) + 0.5)
            local boxW = math.floor(math.max(rawWidth, minW) + 0.5)

            local centerX = math.floor(screenPos.X + 0.5)
            local centerY = math.floor(((topScreen.Y + botScreen.Y) * 0.5) + 0.5)
            local boxX = math.floor(centerX - (boxW * 0.5))
            local boxY = math.floor(centerY - (boxH * 0.5))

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
                    local barW = 2
                    local barX = boxX - 5
                    bundle.HealthBg.Position = Vector2.new(barX - 1, boxY - 1)
                    bundle.HealthBg.Size = Vector2.new(barW + 2, boxH + 2)

                    local fillH = math.max(1, math.floor((boxH * hpRatio) + 0.5))
                    bundle.HealthFill.Position = Vector2.new(barX, boxY + (boxH - fillH))
                    bundle.HealthFill.Size = Vector2.new(barW, fillH)
                    bundle.HealthFill.Color = Color3.fromRGB(
                        math.floor(255 * (1 - hpRatio)),
                        math.floor(230 * hpRatio),
                        65
                    )
                end
            end

            -- Nama Pemain Asli / Tulisan BOT
            if bundle.NameText then
                bundle.NameText.Visible = Config.EspNames
                if Config.EspNames then
                    if Config.EspShowDistance then
                        bundle.NameText.Text = string.format("%s [%dm]", cleanLabel, math.floor(distStuds + 0.5))
                    else
                        bundle.NameText.Text = cleanLabel
                    end
                    bundle.NameText.Position = Vector2.new(centerX, boxY - 15)
                    bundle.NameText.Color = espColor
                end
            end

            -- Garis Tracer
            if bundle.Tracer then
                bundle.Tracer.Visible = Config.EspTracers
                if Config.EspTracers then
                    bundle.Tracer.From = Vector2.new(math.floor(vpSize.X * 0.5), vpSize.Y)
                    bundle.Tracer.To = Vector2.new(centerX, boxY + boxH)
                    bundle.Tracer.Color = espColor
                end
            end
        end

        -- 1. Pemain Asli: Nama Mereka Saja & Warna MERAH
        if Config.EspPlayers then
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and plr.Character then
                    renderTargetEsp("PLR_" .. tostring(plr.UserId), plr.Character, plr.Name, false)
                end
            end
        end

        -- 2. Bot AI: Tulisan "BOT" Saja & Warna ORANGE
        if Config.EspBots then
            for _, botModel in ipairs(cachedBotModels) do
                if botModel and botModel.Parent then
                    renderTargetEsp(getUniqueBotKey(botModel), botModel, "BOT", true)
                end
            end
        end

        -- Bersihkan ESP target yang sudah mati / di luar jangkauan
        for key in pairs(espDrawings) do
            if not activeKeys[key] then
                destroyEntityDrawings(key)
            end
        end
        for model in pairs(chamsByModel) do
            if not activeModels[model] then
                syncChamsForModel(model, false, COLOR_PLAYER)
            end
        end

        -- ESP Loot / Supply Drop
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
                                lText.Position = Vector2.new(math.floor(sp.X + 0.5), math.floor(sp.Y + 0.5))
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
            Config.RunEnabled = false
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
                syncChamsForModel(model, false, COLOR_PLAYER)
            end
            if chamsFolder and chamsFolder.Parent then
                chamsFolder:Destroy()
            end
        end)
    end
end
