--[[
    ==========================================================
    PAPMA KEUH v6.0 — MODULAR CORE LOADER & CLEAN HUB
    Created & Owned by : Collaps
    Repository         : github.com/Apaajakah12/Papma-Keuh
    ==========================================================
]]

if not game:IsLoaded() then
    pcall(function() game.Loaded:Wait() end)
end

local okBoot, bootErr = xpcall(function()
    local Players = game:GetService("Players")
    local TweenService = game:GetService("TweenService")
    local UserInputService = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")
    local VirtualUser = game:GetService("VirtualUser")

    local VirtualInputManager = nil
    pcall(function()
        VirtualInputManager = game:GetService("VirtualInputManager")
    end)

    local player = Players.LocalPlayer or Players.PlayerAdded:Wait()
    local playerGui = player:WaitForChild("PlayerGui")

    -- ==========================================================
    -- KONFIGURASI REPOSITORI MODUL GITHUB
    -- ==========================================================
    local REPO_RAW_BASE = "https://raw.githubusercontent.com/Apaajakah12/Papma-Keuh/main/"

    -- ==========================================================
    -- PEMBERSIHAN TOTAL SISA VISUAL LAMA DI WORKSPACE
    -- ==========================================================
    local LEGACY_OBJECT_NAMES = {
        PK_BodyESP = true,
        PK_TagESP = true,
        PK_GenESP = true,
        PK_GenTagESP = true,
        PK_GateESP = true,
        PK_GateTagESP = true,
        PK_GateLeverESP = true,
        PK_GateLeverTagESP = true,
        PK_ParryRadiusRing = true,
    }

    for _, inst in ipairs(workspace:GetDescendants()) do
        if LEGACY_OBJECT_NAMES[inst.Name] then
            pcall(function() inst:Destroy() end)
        end
    end

    -- ==========================================================
    -- PROTEKSI ANTI-GUI WIPE (GETHUI -> COREGUI -> PLAYERGUI)
    -- ==========================================================
    local function resolveSafeGuiParent()
        local okHui, hui = pcall(function()
            if type(gethui) == "function" then
                return gethui()
            end
            return nil
        end)
        if okHui and typeof(hui) == "Instance" then
            return hui
        end

        local okCore, coreGui = pcall(function()
            return game:GetService("CoreGui")
        end)
        if okCore and typeof(coreGui) == "Instance" then
            local testProbe = Instance.new("Folder")
            local canParent = pcall(function()
                testProbe.Parent = coreGui
            end)
            pcall(function() testProbe:Destroy() end)
            if canParent then
                return coreGui
            end
        end

        return playerGui
    end

    local function protectAndMountGui(guiInstance)
        pcall(function()
            if type(syn) == "table" and type(syn.protect_gui) == "function" then
                syn.protect_gui(guiInstance)
            elseif type(protectgui) == "function" then
                protectgui(guiInstance)
            end
        end)

        local safeParent = resolveSafeGuiParent()
        local existing = safeParent:FindFirstChild(guiInstance.Name)
        if existing and existing ~= guiInstance then
            pcall(function() existing:Destroy() end)
        end
        if playerGui ~= safeParent then
            local pgOld = playerGui:FindFirstChild(guiInstance.Name)
            if pgOld and pgOld ~= guiInstance then
                pcall(function() pgOld:Destroy() end)
            end
        end

        guiInstance.Parent = safeParent
        return safeParent
    end

    -- ==========================================================
    -- KONFIGURASI KEAMANAN (PASSWORD: COLLAPS2026)
    -- ==========================================================
    local KEY_BYTES = {105, 101, 102, 102, 107, 122, 121, 24, 26, 24, 28}
    local KEY_MASK = 42
    local MAX_ATTEMPTS = 5

    local function getValidPassword()
        local chars = table.create(#KEY_BYTES)
        for i, b in ipairs(KEY_BYTES) do
            chars[i] = string.char(bit32.bxor(b, KEY_MASK))
        end
        return table.concat(chars)
    end

    -- ==========================================================
    -- INDEKS RINGAN GAME TERDAFTAR (TANPA BEBAN KODE FITUR)
    -- ==========================================================
    local GAME_REGISTRY = {
        {
            Name = "Criminal Simulator",
            PlaceIds = { 83048653078891 },
            GameId = 10769851460,
            ModulePath = "games/CriminalSimulator.lua",
            IncludeBasic = false,
            DefaultGroundPulse = false,
        },
        {
            Name = "Violence Project",
            PlaceIds = { 93978595733734 },
            GameId = 6739698191,
            ModulePath = "games/ViolenceProject.lua",
            IncludeBasic = true,
            DefaultGroundPulse = false,
        },
    }

    local function detectRegistryEntry()
        local currentPlaceId = game.PlaceId
        local currentGameId = game.GameId
        for _, entry in ipairs(GAME_REGISTRY) do
            if entry.GameId and entry.GameId ~= 0 and entry.GameId == currentGameId then
                return entry
            end
            if entry.PlaceIds then
                for _, pid in ipairs(entry.PlaceIds) do
                    if pid == currentPlaceId then
                        return entry
                    end
                end
            end
        end
        return nil
    end

    -- ==========================================================
    -- HELPER UNIVERSAL UNTUK MODUL GAME EKSTERNAL
    -- ==========================================================
    local function matchesAny(str, list)
        if type(str) ~= "string" or str == "" then return false end
        local lower = str:lower()
        for _, kw in ipairs(list) do
            if lower:find(kw, 1, true) then return true end
        end
        return false
    end

    local function sendUniversalKey(keyCode, winVk)
        if VirtualInputManager then
            pcall(function() VirtualInputManager:SendKeyEvent(true, keyCode, false, game) end)
            task.delay(0.035, function()
                pcall(function() VirtualInputManager:SendKeyEvent(false, keyCode, false, game) end)
            end)
        end
        if winVk then
            pcall(function()
                if keypress then
                    keypress(winVk)
                    task.delay(0.035, function()
                        if keyrelease then keyrelease(winVk) end
                    end)
                end
            end)
        end
    end

    local function sendUniversalClick()
        if VirtualInputManager then
            pcall(function()
                local cam = workspace.CurrentCamera
                local cx = cam and (cam.ViewportSize.X * 0.5) or 500
                local cy = cam and (cam.ViewportSize.Y * 0.5) or 300
                VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
                task.delay(0.035, function()
                    pcall(function() VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1) end)
                end)
            end)
        end
        pcall(function()
            if mouse1press then
                mouse1press()
                task.delay(0.035, function()
                    if mouse1release then mouse1release() end
                end)
            elseif mouse1click then
                mouse1click()
            end
        end)
    end

    local function fetchRemoteGameModule(entry)
        if not entry or not entry.ModulePath then
            return nil, "Path modul tidak valid"
        end
        local cacheBuster = tostring(math.floor(os.time() / 30))
        local fullUrl = REPO_RAW_BASE .. entry.ModulePath .. "?v=" .. cacheBuster
        local lastErr = "Gagal mengunduh modul"

        for attempt = 1, 2 do
            local okGet, rawSource = pcall(function()
                return game:HttpGet(fullUrl)
            end)
            if okGet and type(rawSource) == "string" and #rawSource > 20 then
                local compiledFn, compileErr = loadstring(rawSource)
                if type(compiledFn) == "function" then
                    local okRun, moduleFactory = pcall(compiledFn)
                    if okRun and type(moduleFactory) == "function" then
                        return moduleFactory, nil
                    else
                        lastErr = "Format modul tidak mengembalikan fungsi"
                    end
                else
                    lastErr = "Syntax error modul: " .. tostring(compileErr)
                end
            else
                lastErr = "HTTP Error (Percobaan " .. tostring(attempt) .. ")"
            end
            if attempt < 2 then task.wait(0.25) end
        end

        return nil, lastErr
    end

    -- ==========================================================
    -- INISIALISASI GUI UTAMA & TRACKING KONEKSI
    -- ==========================================================
    local isShuttingDown = false
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "PapmaKeuhModern"
    screenGui.ResetOnSpawn = false
    screenGui.IgnoreGuiInset = true
    screenGui.DisplayOrder = 999999
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    protectAndMountGui(screenGui)

    screenGui.AncestryChanged:Connect(function(_, newParent)
        if isShuttingDown then return end
        if newParent == nil or newParent == playerGui then
            task.defer(function()
                if isShuttingDown or not screenGui then return end
                local fallbackSafe = resolveSafeGuiParent()
                if fallbackSafe ~= playerGui and screenGui.Parent ~= fallbackSafe then
                    pcall(function() screenGui.Parent = fallbackSafe end)
                end
            end)
        end
    end)

    local activeConnections = {}
    local function trackConnection(conn)
        table.insert(activeConnections, conn)
        return conn
    end

    local customCleanupCallbacks = {}
    local function registerCustomCleanup(fn)
        if type(fn) == "function" then table.insert(customCleanupCallbacks, fn) end
    end

    local function cleanupAllConnections()
        for _, conn in ipairs(activeConnections) do
            if conn and conn.Connected then conn:Disconnect() end
        end
        table.clear(activeConnections)
    end

    local THEME = {
        BgMain      = Color3.fromRGB(12, 14, 19),
        BgSidebar   = Color3.fromRGB(16, 19, 26),
        BgCard      = Color3.fromRGB(20, 24, 33),
        BgInput     = Color3.fromRGB(26, 31, 42),
        Border      = Color3.fromRGB(38, 45, 60),
        Accent      = Color3.fromRGB(0, 210, 255),
        AccentDark  = Color3.fromRGB(0, 135, 175),
        TextPrimary = Color3.fromRGB(240, 244, 252),
        TextMuted   = Color3.fromRGB(132, 144, 166),
        SwitchOff   = Color3.fromRGB(45, 52, 68),
        Success     = Color3.fromRGB(45, 210, 125),
        Warning     = Color3.fromRGB(245, 175, 55),
        Danger      = Color3.fromRGB(220, 65, 75),
        DangerBg    = Color3.fromRGB(42, 20, 26),
    }

    -- ==========================================================
    -- SMART POV CURSOR UNLOCK & FALLBACK POINTER
    -- ==========================================================
    local cursorOverrideActive = false
    local savedMouseBehavior = UserInputService.MouseBehavior
    local savedMouseIconEnabled = UserInputService.MouseIconEnabled

    local cursorDot = Instance.new("Frame", screenGui)
    cursorDot.Name = "PovFallbackCursor"
    cursorDot.Size = UDim2.new(0, 8, 0, 8)
    cursorDot.AnchorPoint = Vector2.new(0.5, 0.5)
    cursorDot.BackgroundColor3 = THEME.Accent
    cursorDot.BorderSizePixel = 0
    cursorDot.Active = false
    cursorDot.Visible = false
    cursorDot.ZIndex = 100
    Instance.new("UICorner", cursorDot).CornerRadius = UDim.new(1, 0)
    local cursorDotStroke = Instance.new("UIStroke", cursorDot)
    cursorDotStroke.Color = Color3.fromRGB(10, 14, 20)
    cursorDotStroke.Thickness = 1.2

    local function attachModalAnchor(parentFrame)
        local anchor = Instance.new("TextButton", parentFrame)
        anchor.Name = "ModalCursorAnchor"
        anchor.Size = UDim2.new(0, 0, 0, 0)
        anchor.BackgroundTransparency = 1
        anchor.Text = ""
        anchor.Active = false
        anchor.Selectable = false
        anchor.Modal = true
        return anchor
    end

    local function setCursorOverride(enable)
        if enable == cursorOverrideActive then return end
        cursorOverrideActive = enable
        if enable then
            savedMouseBehavior = UserInputService.MouseBehavior
            savedMouseIconEnabled = UserInputService.MouseIconEnabled
            pcall(function()
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                UserInputService.MouseIconEnabled = true
            end)
            local mPos = UserInputService:GetMouseLocation()
            cursorDot.Position = UDim2.fromOffset(mPos.X, mPos.Y)
            cursorDot.Visible = true
        else
            cursorDot.Visible = false
            pcall(function()
                UserInputService.MouseBehavior = savedMouseBehavior
                UserInputService.MouseIconEnabled = savedMouseIconEnabled
            end)
        end
    end

    trackConnection(RunService.RenderStepped:Connect(function()
        if not cursorOverrideActive then return end
        if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        end
        if not UserInputService.MouseIconEnabled then
            UserInputService.MouseIconEnabled = true
        end
        local mPos = UserInputService:GetMouseLocation()
        cursorDot.Position = UDim2.fromOffset(mPos.X, mPos.Y)
    end))

    local function enableSmoothDrag(frame, dragHandle)
        dragHandle = dragHandle or frame
        local dragging, dragInput, dragStart, startPos
        dragHandle.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                dragStart = input.Position
                startPos = frame.Position
                input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then dragging = false end
                end)
            end
        end)
        dragHandle.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
                dragInput = input
            end
        end)
        trackConnection(UserInputService.InputChanged:Connect(function(input)
            if input == dragInput and dragging then
                local delta = input.Position - dragStart
                frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            end
        end))
    end

    -- ==========================================================
    -- TAHAP 1: PASSWORD GATE
    -- ==========================================================
    local function awaitPasswordValidation()
        local authPassed, closedManually, attempts = false, false, 0
        local validPass = getValidPassword()

        local authFrame = Instance.new("Frame", screenGui)
        authFrame.Size = UDim2.new(0, 290, 0, 154)
        authFrame.Position = UDim2.new(0.5, -145, 0.5, -77)
        authFrame.BackgroundColor3 = THEME.BgMain
        authFrame.BorderSizePixel = 0
        Instance.new("UICorner", authFrame).CornerRadius = UDim.new(0, 11)
        attachModalAnchor(authFrame)
        setCursorOverride(true)

        local authScale = Instance.new("UIScale", authFrame)
        authScale.Scale = 0.94
        pcall(function() TweenService:Create(authScale, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)

        local authStroke = Instance.new("UIStroke", authFrame)
        authStroke.Color = THEME.Accent
        authStroke.Thickness = 1.2
        enableSmoothDrag(authFrame)

        local header = Instance.new("TextLabel", authFrame)
        header.Position = UDim2.new(0, 16, 0, 12)
        header.Size = UDim2.new(1, -46, 0, 18)
        header.BackgroundTransparency = 1
        header.Text = "PAPMA KEUH • ACCESS"
        header.TextColor3 = THEME.TextPrimary
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Font = Enum.Font.GothamBlack
        header.TextSize = 11.5

        local closeBtn = Instance.new("TextButton", authFrame)
        closeBtn.Position = UDim2.new(1, -30, 0, 11)
        closeBtn.Size = UDim2.new(0, 20, 0, 20)
        closeBtn.BackgroundColor3 = THEME.BgCard
        closeBtn.Text = "X"
        closeBtn.TextColor3 = THEME.TextMuted
        closeBtn.Font = Enum.Font.GothamBold
        closeBtn.TextSize = 10
        Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 5)

        local desc = Instance.new("TextLabel", authFrame)
        desc.Position = UDim2.new(0, 16, 0, 32)
        desc.Size = UDim2.new(1, -32, 0, 14)
        desc.BackgroundTransparency = 1
        desc.Text = "Masukkan kode akses developer:"
        desc.TextColor3 = THEME.TextMuted
        desc.TextXAlignment = Enum.TextXAlignment.Left
        desc.Font = Enum.Font.Gotham
        desc.TextSize = 9.5

        local passBox = Instance.new("TextBox", authFrame)
        passBox.Position = UDim2.new(0, 16, 0, 54)
        passBox.Size = UDim2.new(1, -32, 0, 30)
        passBox.BackgroundColor3 = THEME.BgInput
        passBox.PlaceholderText = "Password..."
        passBox.Text = ""
        passBox.TextColor3 = THEME.TextPrimary
        passBox.Font = Enum.Font.GothamBold
        passBox.TextSize = 11
        passBox.ClearTextOnFocus = false
        Instance.new("UICorner", passBox).CornerRadius = UDim.new(0, 7)
        local boxStroke = Instance.new("UIStroke", passBox)
        boxStroke.Color = THEME.Border
        boxStroke.Thickness = 1

        local infoLbl = Instance.new("TextLabel", authFrame)
        infoLbl.Position = UDim2.new(0, 16, 0, 88)
        infoLbl.Size = UDim2.new(1, -32, 0, 14)
        infoLbl.BackgroundTransparency = 1
        infoLbl.Text = ""
        infoLbl.TextColor3 = THEME.Danger
        infoLbl.TextXAlignment = Enum.TextXAlignment.Left
        infoLbl.Font = Enum.Font.GothamMedium
        infoLbl.TextSize = 9.5

        local verifyBtn = Instance.new("TextButton", authFrame)
        verifyBtn.Position = UDim2.new(0, 16, 0, 108)
        verifyBtn.Size = UDim2.new(1, -32, 0, 30)
        verifyBtn.BackgroundColor3 = THEME.Accent
        verifyBtn.Text = "MASUK"
        verifyBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
        verifyBtn.Font = Enum.Font.GothamBlack
        verifyBtn.TextSize = 10.5
        Instance.new("UICorner", verifyBtn).CornerRadius = UDim.new(0, 7)

        closeBtn.MouseButton1Click:Connect(function() closedManually = true end)

        local checking = false
        local function checkPassword()
            if closedManually or authPassed or checking then return end
            local inputPass = passBox.Text:match("^%s*(.-)%s*$")
            if inputPass == "" then infoLbl.Text = "Password tidak boleh kosong!"; return end
            if inputPass == validPass then
                checking = true
                verifyBtn.Active = false
                infoLbl.TextColor3 = THEME.Success
                infoLbl.Text = "Akses diterima..."
                boxStroke.Color = THEME.Success
                pcall(function() TweenService:Create(authScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.90 }):Play() end)
                task.wait(0.16)
                authPassed = true
            else
                attempts += 1
                passBox.Text = ""
                boxStroke.Color = THEME.Danger
                if attempts >= MAX_ATTEMPTS then
                    checking = true
                    infoLbl.Text = "Terlalu banyak percobaan salah!"
                    verifyBtn.Active = false
                    verifyBtn.BackgroundColor3 = THEME.SwitchOff
                    task.wait(0.8)
                    closedManually = true
                else
                    infoLbl.Text = string.format("Password salah! Sisa: %d", MAX_ATTEMPTS - attempts)
                end
            end
        end

        verifyBtn.MouseButton1Click:Connect(checkPassword)
        passBox.FocusLost:Connect(function(enterPressed) if enterPressed then checkPassword() end end)

        while not authPassed and not closedManually do task.wait(0.05) end
        if authFrame and authFrame.Parent then authFrame:Destroy() end

        if closedManually then
            isShuttingDown = true
            setCursorOverride(false)
            cleanupAllConnections()
            if screenGui and screenGui.Parent then screenGui:Destroy() end
            return false
        end
        return true
    end

    if not awaitPasswordValidation() then return end

    -- ==========================================================
    -- TAHAP 2: DETEKSI GAME & REMOTE MODULE FETCHING
    -- ==========================================================
    local detectedEntry = detectRegistryEntry()
    local remoteModuleFactory = nil
    local remoteLoadError = nil

    local loaderFrame = Instance.new("Frame", screenGui)
    loaderFrame.Size = UDim2.new(0, 270, 0, 88)
    loaderFrame.Position = UDim2.new(0.5, -135, 0.5, -44)
    loaderFrame.BackgroundColor3 = THEME.BgMain
    loaderFrame.BorderSizePixel = 0
    Instance.new("UICorner", loaderFrame).CornerRadius = UDim.new(0, 10)

    local loaderScale = Instance.new("UIScale", loaderFrame)
    loaderScale.Scale = 0.92
    pcall(function() TweenService:Create(loaderScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)

    local loaderStroke = Instance.new("UIStroke", loaderFrame)
    loaderStroke.Color = detectedEntry and THEME.Success or THEME.Accent
    loaderStroke.Thickness = 1.1

    local titleLbl = Instance.new("TextLabel", loaderFrame)
    titleLbl.Position = UDim2.new(0, 14, 0, 12)
    titleLbl.Size = UDim2.new(1, -28, 0, 16)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = "PAPMA KEUH • COLLAPS"
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBlack
    titleLbl.TextSize = 11

    local subLbl = Instance.new("TextLabel", loaderFrame)
    subLbl.Position = UDim2.new(0, 14, 0, 29)
    subLbl.Size = UDim2.new(0.78, 0, 0, 14)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = "Memeriksa game..."
    subLbl.TextColor3 = THEME.TextMuted
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.TextTruncate = Enum.TextTruncate.AtEnd
    subLbl.Font = Enum.Font.GothamMedium
    subLbl.TextSize = 9.5

    local statusLbl = Instance.new("TextLabel", loaderFrame)
    statusLbl.Position = UDim2.new(0.78, 0, 0, 29)
    statusLbl.Size = UDim2.new(0.22, -14, 0, 14)
    statusLbl.BackgroundTransparency = 1
    statusLbl.Text = "0%"
    statusLbl.TextColor3 = THEME.Accent
    statusLbl.TextXAlignment = Enum.TextXAlignment.Right
    statusLbl.Font = Enum.Font.GothamBold
    statusLbl.TextSize = 9.5

    local barBg = Instance.new("Frame", loaderFrame)
    barBg.Position = UDim2.new(0, 14, 0, 55)
    barBg.Size = UDim2.new(1, -28, 0, 5)
    barBg.BackgroundColor3 = THEME.BgInput
    barBg.BorderSizePixel = 0
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local barFill = Instance.new("Frame", barBg)
    barFill.Size = UDim2.new(0, 0, 1, 0)
    barFill.BackgroundColor3 = detectedEntry and THEME.Success or THEME.Accent
    barFill.BorderSizePixel = 0
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

    local function setLoaderProgress(pct, text, color)
        subLbl.Text = text
        subLbl.TextColor3 = color
        statusLbl.Text = tostring(math.floor(pct * 100)) .. "%"
        pcall(function()
            TweenService:Create(barFill, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
        end)
    end

    setLoaderProgress(0.30, "Mendeteksi PlaceId & Universe...", THEME.TextMuted)
    task.wait(0.16)

    if detectedEntry then
        setLoaderProgress(0.65, "Mengunduh modul " .. detectedEntry.Name .. "...", THEME.Accent)
        remoteModuleFactory, remoteLoadError = fetchRemoteGameModule(detectedEntry)
        if remoteModuleFactory then
            setLoaderProgress(0.88, "Modul aktif: " .. detectedEntry.Name, THEME.Success)
            barFill.BackgroundColor3 = THEME.Success
            loaderStroke.Color = THEME.Success
        else
            setLoaderProgress(0.88, "Gagal muat modul • Beralih Basic Mode", THEME.Warning)
            barFill.BackgroundColor3 = THEME.Warning
            loaderStroke.Color = THEME.Warning
        end
        task.wait(0.24)
    else
        setLoaderProgress(0.80, "Not Support • Memuat Basic Mode...", THEME.Warning)
        task.wait(0.24)
    end

    setLoaderProgress(1.00, "Menyiapkan antarmuka...", THEME.TextMuted)
    task.wait(0.16)

    pcall(function() TweenService:Create(loaderScale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.90 }):Play() end)
    task.wait(0.15)
    if loaderFrame and loaderFrame.Parent then loaderFrame:Destroy() end

    local activeGameProfile = (detectedEntry and remoteModuleFactory) and detectedEntry or nil

    -- ==========================================================
    -- TAHAP 3: COMPACT MINIMALIST HUB (PAPMA KEUH v6.0)
    -- ==========================================================
    local floatingBtn = Instance.new("TextButton", screenGui)
    floatingBtn.Position = UDim2.new(0, 16, 0, 58)
    floatingBtn.Size = UDim2.new(0, 114, 0, 26)
    floatingBtn.BackgroundColor3 = THEME.BgMain
    floatingBtn.Text = "⚡ PAPMA KEUH"
    floatingBtn.TextColor3 = THEME.Accent
    floatingBtn.Font = Enum.Font.GothamBlack
    floatingBtn.TextSize = 9.5
    floatingBtn.Visible = false
    Instance.new("UICorner", floatingBtn).CornerRadius = UDim.new(1, 0)
    local floatStroke = Instance.new("UIStroke", floatingBtn)
    floatStroke.Color = THEME.Accent
    floatStroke.Thickness = 1
    enableSmoothDrag(floatingBtn)

    local mainFrame = Instance.new("Frame", screenGui)
    mainFrame.Size = UDim2.new(0, 430, 0, 285)
    mainFrame.Position = UDim2.new(0.5, -215, 0.5, -126)
    mainFrame.BackgroundColor3 = THEME.BgMain
    mainFrame.BorderSizePixel = 0
    mainFrame.ClipsDescendants = true
    Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 11)
    attachModalAnchor(mainFrame)
    setCursorOverride(true)

    local mainStroke = Instance.new("UIStroke", mainFrame)
    mainStroke.Color = THEME.Border
    mainStroke.Thickness = 1

    local mainScale = Instance.new("UIScale", mainFrame)
    mainScale.Scale = 0.90
    pcall(function()
        TweenService:Create(mainScale, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        TweenService:Create(mainFrame, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, -215, 0.5, -142) }):Play()
    end)

    local headerBar = Instance.new("Frame", mainFrame)
    headerBar.Size = UDim2.new(1, 0, 0, 34)
    headerBar.BackgroundColor3 = THEME.BgSidebar
    headerBar.BorderSizePixel = 0
    enableSmoothDrag(mainFrame, headerBar)

    local headerDivider = Instance.new("Frame", headerBar)
    headerDivider.Position = UDim2.new(0, 0, 1, -1)
    headerDivider.Size = UDim2.new(1, 0, 0, 1)
    headerDivider.BackgroundColor3 = THEME.Border
    headerDivider.BorderSizePixel = 0

    local brandTitle = Instance.new("TextLabel", headerBar)
    brandTitle.Position = UDim2.new(0, 12, 0, 0)
    brandTitle.Size = UDim2.new(0, 102, 1, 0)
    brandTitle.BackgroundTransparency = 1
    brandTitle.Text = "⚡ PAPMA KEUH"
    brandTitle.TextColor3 = THEME.TextPrimary
    brandTitle.TextXAlignment = Enum.TextXAlignment.Left
    brandTitle.Font = Enum.Font.GothamBlack
    brandTitle.TextSize = 11.5

    local modeBadge = Instance.new("TextLabel", headerBar)
    modeBadge.Position = UDim2.new(0, 116, 0.5, -8)
    modeBadge.Size = UDim2.new(0, 124, 0, 16)
    modeBadge.BackgroundColor3 = THEME.BgCard
    modeBadge.Text = activeGameProfile and string.upper(activeGameProfile.Name) or "BASIC MODE"
    modeBadge.TextColor3 = activeGameProfile and THEME.Success or THEME.Warning
    modeBadge.TextTruncate = Enum.TextTruncate.AtEnd
    modeBadge.Font = Enum.Font.GothamBold
    modeBadge.TextSize = 7.8
    Instance.new("UICorner", modeBadge).CornerRadius = UDim.new(0, 4)
    local badgeStroke = Instance.new("UIStroke", modeBadge)
    badgeStroke.Color = activeGameProfile and THEME.Success or THEME.Warning
    badgeStroke.Thickness = 0.7

    local minBtn = Instance.new("TextButton", headerBar)
    minBtn.Position = UDim2.new(1, -54, 0.5, -10)
    minBtn.Size = UDim2.new(0, 20, 0, 20)
    minBtn.BackgroundColor3 = THEME.BgCard
    minBtn.Text = "-"
    minBtn.TextColor3 = THEME.TextMuted
    minBtn.Font = Enum.Font.GothamBlack
    minBtn.TextSize = 11
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

    local closeMainBtn = Instance.new("TextButton", headerBar)
    closeMainBtn.Position = UDim2.new(1, -28, 0.5, -10)
    closeMainBtn.Size = UDim2.new(0, 20, 0, 20)
    closeMainBtn.BackgroundColor3 = THEME.DangerBg
    closeMainBtn.Text = "X"
    closeMainBtn.TextColor3 = THEME.Danger
    closeMainBtn.Font = Enum.Font.GothamBlack
    closeMainBtn.TextSize = 9.5
    Instance.new("UICorner", closeMainBtn).CornerRadius = UDim.new(0, 5)
    local closeStroke = Instance.new("UIStroke", closeMainBtn)
    closeStroke.Color = THEME.Danger
    closeStroke.Thickness = 0.8

    local function toggleMainVisibility(show)
        if not mainFrame or not mainFrame.Parent then return end
        if show == nil then show = not mainFrame.Visible end
        mainFrame.Visible = show
        floatingBtn.Visible = not show
        setCursorOverride(show)
        if show then
            mainScale.Scale = 0.94
            pcall(function() TweenService:Create(mainScale, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)
        end
    end

    minBtn.MouseButton1Click:Connect(function() toggleMainVisibility(false) end)
    floatingBtn.MouseButton1Click:Connect(function() toggleMainVisibility(true) end)

    local sidebar = Instance.new("Frame", mainFrame)
    sidebar.Position = UDim2.new(0, 0, 0, 34)
    sidebar.Size = UDim2.new(0, 108, 1, -34)
    sidebar.BackgroundColor3 = THEME.BgSidebar
    sidebar.BorderSizePixel = 0

    local sideDivider = Instance.new("Frame", sidebar)
    sideDivider.Position = UDim2.new(1, -1, 0, 0)
    sideDivider.Size = UDim2.new(0, 1, 1, 0)
    sideDivider.BackgroundColor3 = THEME.Border
    sideDivider.BorderSizePixel = 0

    local tabListContainer = Instance.new("Frame", sidebar)
    tabListContainer.Position = UDim2.new(0, 8, 0, 10)
    tabListContainer.Size = UDim2.new(1, -16, 1, -50)
    tabListContainer.BackgroundTransparency = 1
    local tabLayout = Instance.new("UIListLayout", tabListContainer)
    tabLayout.Padding = UDim.new(0, 4)
    tabLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local sideFooter = Instance.new("TextLabel", sidebar)
    sideFooter.Position = UDim2.new(0, 8, 1, -34)
    sideFooter.Size = UDim2.new(1, -16, 0, 28)
    sideFooter.BackgroundTransparency = 1
    sideFooter.Text = "[RShift] Hide/Show\n[F] Stealth Fly"
    sideFooter.TextColor3 = THEME.TextMuted
    sideFooter.Font = Enum.Font.Gotham
    sideFooter.TextSize = 8.5

    local contentHolder = Instance.new("Frame", mainFrame)
    contentHolder.Position = UDim2.new(0, 108, 0, 34)
    contentHolder.Size = UDim2.new(1, -108, 1, -34)
    contentHolder.BackgroundTransparency = 1

    -- ==========================================================
    -- UI COMPONENT BUILDERS
    -- ==========================================================
    local tabs = {}
    local activeTabName = nil

    local function createTab(name, icon, order)
        local tabBtn = Instance.new("TextButton", tabListContainer)
        tabBtn.LayoutOrder = order
        tabBtn.Size = UDim2.new(1, 0, 0, 28)
        tabBtn.BackgroundColor3 = THEME.BgCard
        tabBtn.BackgroundTransparency = 1
        tabBtn.Text = ""
        tabBtn.AutoButtonColor = false
        Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 6)

        local indicator = Instance.new("Frame", tabBtn)
        indicator.Position = UDim2.new(0, 0, 0.22, 0)
        indicator.Size = UDim2.new(0, 2.5, 0.56, 0)
        indicator.BackgroundColor3 = THEME.Accent
        indicator.BackgroundTransparency = 1
        indicator.BorderSizePixel = 0
        Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

        local lbl = Instance.new("TextLabel", tabBtn)
        lbl.Position = UDim2.new(0, 10, 0, 0)
        lbl.Size = UDim2.new(1, -12, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = tostring(icon) .. "  " .. tostring(name)
        lbl.TextColor3 = THEME.TextMuted
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 10.5

        local page = Instance.new("ScrollingFrame", contentHolder)
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 2
        page.ScrollBarImageColor3 = THEME.Accent
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = false

        local pagePad = Instance.new("UIPadding", page)
        pagePad.PaddingTop = UDim.new(0, 10)
        pagePad.PaddingBottom = UDim.new(0, 12)
        pagePad.PaddingLeft = UDim.new(0, 11)
        pagePad.PaddingRight = UDim.new(0, 11)

        local pageLayout = Instance.new("UIListLayout", page)
        pageLayout.Padding = UDim.new(0, 6)
        pageLayout.SortOrder = Enum.SortOrder.LayoutOrder

        tabs[name] = { btn = tabBtn, indicator = indicator, lbl = lbl, page = page }

        local function selectThisTab()
            if activeTabName == name then return end
            activeTabName = name
            for tName, tData in pairs(tabs) do
                local isSelected = (tName == name)
                tData.page.Visible = isSelected
                pcall(function()
                    TweenService:Create(tData.btn, TweenInfo.new(0.16), { BackgroundTransparency = isSelected and 0 or 1 }):Play()
                    TweenService:Create(tData.indicator, TweenInfo.new(0.16), { BackgroundTransparency = isSelected and 0 or 1 }):Play()
                    TweenService:Create(tData.lbl, TweenInfo.new(0.16), { TextColor3 = isSelected and THEME.TextPrimary or THEME.TextMuted }):Play()
                end)
            end
        end

        tabBtn.MouseButton1Click:Connect(selectThisTab)
        return page, selectThisTab
    end

    local function removeTab(name)
        local tData = tabs[name]
        if not tData then return end
        if tData.btn and tData.btn.Parent then tData.btn:Destroy() end
        if tData.page and tData.page.Parent then tData.page:Destroy() end
        tabs[name] = nil
        if activeTabName == name then activeTabName = nil end
    end

    local function addSectionHeader(parent, text)
        local lbl = Instance.new("TextLabel", parent)
        lbl.Size = UDim2.new(1, 0, 0, 14)
        lbl.BackgroundTransparency = 1
        lbl.Text = string.upper(text)
        lbl.TextColor3 = THEME.Accent
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamBlack
        lbl.TextSize = 8.5
        return lbl
    end

    local function addInfoBanner(parent, text, borderColor, textColor)
        local card = Instance.new("Frame", parent)
        card.Size = UDim2.new(1, 0, 0, 34)
        card.BackgroundColor3 = THEME.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local stroke = Instance.new("UIStroke", card)
        stroke.Color = borderColor or THEME.Border
        stroke.Thickness = 0.8

        local lbl = Instance.new("TextLabel", card)
        lbl.Position = UDim2.new(0, 10, 0, 3)
        lbl.Size = UDim2.new(1, -20, 1, -6)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = textColor or THEME.TextMuted
        lbl.TextWrapped = true
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamMedium
        lbl.TextSize = 9.5
        return card, lbl
    end

    local function addToggle(parent, title, subtitle, defaultState, callback)
        local state = defaultState or false
        local card = Instance.new("Frame", parent)
        card.Size = UDim2.new(1, 0, 0, 38)
        card.BackgroundColor3 = THEME.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local stroke = Instance.new("UIStroke", card)
        stroke.Color = THEME.Border
        stroke.Thickness = 0.8

        local titleLbl = Instance.new("TextLabel", card)
        titleLbl.Position = UDim2.new(0, 10, 0, 5)
        titleLbl.Size = UDim2.new(1, -56, 0, 14)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Text = title
        titleLbl.TextColor3 = THEME.TextPrimary
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 10.5

        local subLbl = Instance.new("TextLabel", card)
        subLbl.Position = UDim2.new(0, 10, 0, 20)
        subLbl.Size = UDim2.new(1, -56, 0, 13)
        subLbl.BackgroundTransparency = 1
        subLbl.Text = subtitle
        subLbl.TextColor3 = THEME.TextMuted
        subLbl.TextXAlignment = Enum.TextXAlignment.Left
        subLbl.Font = Enum.Font.Gotham
        subLbl.TextSize = 8.8

        local switchBg = Instance.new("TextButton", card)
        switchBg.Position = UDim2.new(1, -44, 0.5, -8.5)
        switchBg.Size = UDim2.new(0, 34, 0, 17)
        switchBg.BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff
        switchBg.Text = ""
        switchBg.AutoButtonColor = false
        Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame", switchBg)
        knob.Size = UDim2.new(0, 13, 0, 13)
        knob.Position = state and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knob.BorderSizePixel = 0
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local function setState(newState, silent)
            state = newState
            pcall(function()
                TweenService:Create(switchBg, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff }):Play()
                TweenService:Create(knob, TweenInfo.new(0.16, Enum.EasingStyle.Quad), { Position = state and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5) }):Play()
            end)
            if not silent and callback then callback(state) end
        end

        switchBg.MouseButton1Click:Connect(function() setState(not state, false) end)
        return { Set = setState, Get = function() return state end }
    end

    local function addSlider(parent, title, minVal, maxVal, defaultVal, unit, callback)
        local currentVal = math.clamp(defaultVal, minVal, maxVal)
        local card = Instance.new("Frame", parent)
        card.Size = UDim2.new(1, 0, 0, 44)
        card.BackgroundColor3 = THEME.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local stroke = Instance.new("UIStroke", card)
        stroke.Color = THEME.Border
        stroke.Thickness = 0.8

        local titleLbl = Instance.new("TextLabel", card)
        titleLbl.Position = UDim2.new(0, 10, 0, 6)
        titleLbl.Size = UDim2.new(0.65, 0, 0, 14)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Text = title
        titleLbl.TextColor3 = THEME.TextPrimary
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 10.5

        local valLbl = Instance.new("TextLabel", card)
        valLbl.Position = UDim2.new(0.65, 0, 0, 6)
        valLbl.Size = UDim2.new(0.35, -10, 0, 14)
        valLbl.BackgroundTransparency = 1
        valLbl.Text = tostring(currentVal) .. " " .. (unit or "")
        valLbl.TextColor3 = THEME.Accent
        valLbl.TextXAlignment = Enum.TextXAlignment.Right
        valLbl.Font = Enum.Font.GothamBlack
        valLbl.TextSize = 9.5

        local track = Instance.new("TextButton", card)
        track.Position = UDim2.new(0, 10, 0, 28)
        track.Size = UDim2.new(1, -20, 0, 5)
        track.BackgroundColor3 = THEME.BgInput
        track.Text = ""
        track.AutoButtonColor = false
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local initPct = (currentVal - minVal) / math.max(1, (maxVal - minVal))
        local fill = Instance.new("Frame", track)
        fill.Size = UDim2.new(initPct, 0, 1, 0)
        fill.BackgroundColor3 = THEME.Accent
        fill.BorderSizePixel = 0
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local dot = Instance.new("Frame", fill)
        dot.Size = UDim2.new(0, 10, 0, 10)
        dot.Position = UDim2.new(1, -5, 0.5, -5)
        dot.BackgroundColor3 = Color3.new(1, 1, 1)
        dot.BorderSizePixel = 0
        Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

        local sliding = false
        local function updateFromInput(inputPosX)
            local trackWidth = track.AbsoluteSize.X
            if trackWidth <= 0 then return end
            local pct = math.clamp((inputPosX - track.AbsolutePosition.X) / trackWidth, 0, 1)
            currentVal = math.floor(minVal + (maxVal - minVal) * pct + 0.5)
            fill.Size = UDim2.new(pct, 0, 1, 0)
            valLbl.Text = tostring(currentVal) .. " " .. (unit or "")
            if callback then callback(currentVal) end
        end

        track.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = true
                updateFromInput(input.Position.X)
            end
        end)
        trackConnection(UserInputService.InputChanged:Connect(function(input)
            if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                updateFromInput(input.Position.X)
            end
        end))
        trackConnection(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliding = false
            end
        end))
        return { Get = function() return currentVal end }
    end

    local function addActionButton(parent, title, subtitle, btnLabel, btnColor, callback)
        local card = Instance.new("Frame", parent)
        card.Size = UDim2.new(1, 0, 0, 38)
        card.BackgroundColor3 = THEME.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local stroke = Instance.new("UIStroke", card)
        stroke.Color = THEME.Border
        stroke.Thickness = 0.8

        local titleLbl = Instance.new("TextLabel", card)
        titleLbl.Position = UDim2.new(0, 10, 0, 5)
        titleLbl.Size = UDim2.new(1, -86, 0, 14)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Text = title
        titleLbl.TextColor3 = THEME.TextPrimary
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 10.5

        local subLbl = Instance.new("TextLabel", card)
        subLbl.Position = UDim2.new(0, 10, 0, 20)
        subLbl.Size = UDim2.new(1, -86, 0, 13)
        subLbl.BackgroundTransparency = 1
        subLbl.Text = subtitle
        subLbl.TextColor3 = THEME.TextMuted
        subLbl.TextXAlignment = Enum.TextXAlignment.Left
        subLbl.Font = Enum.Font.Gotham
        subLbl.TextSize = 8.8

        local btn = Instance.new("TextButton", card)
        btn.Position = UDim2.new(1, -72, 0.5, -10.5)
        btn.Size = UDim2.new(0, 62, 0, 21)
        btn.BackgroundColor3 = btnColor or THEME.Accent
        btn.Text = btnLabel
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.Font = Enum.Font.GothamBlack
        btn.TextSize = 9.5
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)
        btn.MouseButton1Click:Connect(function() if callback then callback() end end)
        return btn, subLbl
    end

    -- ==========================================================
    -- PEMBUATAN KATEGORI SIDEBAR UTAMA
    -- ==========================================================
    local playerPage, selectPlayerTab = createTab("Player", "👤", 1)
    local settingsPage = createTab("Settings", "⚙", 3)
    local infoPage = createTab("Info", "ℹ", 4)
    selectPlayerTab()

    if activeGameProfile then
        addInfoBanner(playerPage, string.format("✓ Game Terdeteksi: %s (Modular v6.0)", activeGameProfile.Name), THEME.Success, THEME.Success)
    elseif detectedEntry and remoteLoadError then
        addInfoBanner(playerPage, string.format("⚠ Modul %s gagal dimuat (%s) — Basic Mode Aktif.", detectedEntry.Name, tostring(remoteLoadError)), THEME.Warning, THEME.Warning)
    else
        addInfoBanner(playerPage, "Not Support — Menampilkan tampilan & fitur Basic Mode.", THEME.Warning, THEME.Warning)
    end

    -- ==========================================================
    -- VARIABEL KONTROL BASIC MODE
    -- ==========================================================
    local speedEnabled = false
    local safeSpeedLimitEnabled = true
    local customWalkSpeed = 21.5
    local flyEnabled = false
    local flySpeed = 48
    local flyRenderConn, flySteppedConn, flyHeartbeatConn, flyToggleObj = nil, nil, nil, nil
    local groundPulseEnabled = (activeGameProfile and activeGameProfile.DefaultGroundPulse) or false
    local isPulsingGround = false
    local lastPulseTime = 0
    local flyPos = nil
    local flyLook = Vector3.new(0, 0, -1)
    local selectedTargetPlayer = nil
    local infJumpEnabled = false
    local antiAfkEnabled = false
    local customFlyToggleHandler = nil

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude

    local function stopFlying()
        local wasFlying, savedPos, savedLook = flyEnabled, flyPos, flyLook
        flyEnabled = false
        isPulsingGround = false
        flyPos = nil
        if flyRenderConn then flyRenderConn:Disconnect(); flyRenderConn = nil end
        if flySteppedConn then flySteppedConn:Disconnect(); flySteppedConn = nil end
        if flyHeartbeatConn then flyHeartbeatConn:Disconnect(); flyHeartbeatConn = nil end

        local char = player.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart")
            if hum then
                hum.AutoRotate = true
                hum.PlatformStand = false
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
            end
            if wasFlying and root and root.Parent then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                if hum and hum.Health > 0 then
                    local checkOrigin = savedPos or root.Position
                    local standOffset = hum.HipHeight + (root.Size.Y * 0.5)
                    rayParams.FilterDescendantsInstances = { char }
                    local floorRay = workspace:Raycast(checkOrigin + Vector3.new(0, 1, 0), Vector3.new(0, -(standOffset + 2.5), 0), rayParams)
                    if floorRay then
                        local cleanY = floorRay.Position.Y + standOffset + 0.05
                        local finalPos = Vector3.new(checkOrigin.X, math.max(checkOrigin.Y, cleanY), checkOrigin.Z)
                        root.CFrame = CFrame.lookAt(finalPos, finalPos + savedLook)
                        hum:ChangeState(Enum.HumanoidStateType.Running)
                    else
                        hum:ChangeState(Enum.HumanoidStateType.Freefall)
                    end
                end
            end
        end
    end

    local function startFlying()
        stopFlying()
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then return end

        flyEnabled = true
        lastPulseTime = tick()
        flyPos = root.Position
        local initLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
        flyLook = (initLook.Magnitude > 0.001) and initLook.Unit or Vector3.new(0, 0, -1)

        hum.AutoRotate = false
        hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, false)
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hum:ChangeState(Enum.HumanoidStateType.Climbing)

        flyRenderConn = RunService.RenderStepped:Connect(function(dt)
            if not flyEnabled or not root or not root.Parent or not hum or hum.Health <= 0 then
                stopFlying()
                if flyToggleObj then flyToggleObj.Set(false, true) end
                return
            end
            if hum:GetState() ~= Enum.HumanoidStateType.Climbing then hum:ChangeState(Enum.HumanoidStateType.Climbing) end
            local cam = workspace.CurrentCamera
            if cam then
                local moveDir = Vector3.zero
                if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= cam.CFrame.LookVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += cam.CFrame.RightVector end
                if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.new(0, 1, 0) end
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then moveDir -= Vector3.new(0, 1, 0) end
                if moveDir.Magnitude > 0 then flyPos += moveDir.Unit * flySpeed * dt end
                local flatLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
                if flatLook.Magnitude > 0.001 then flyLook = flatLook.Unit end
            end

            if groundPulseEnabled and not isPulsingGround and (tick() - lastPulseTime >= 1.3) then
                lastPulseTime = tick()
                rayParams.FilterDescendantsInstances = { char }
                local rayResult = workspace:Raycast(flyPos, Vector3.new(0, -1000, 0), rayParams)
                if rayResult and rayResult.Distance > 6 then
                    isPulsingGround = true
                    task.spawn(function()
                        if flyEnabled and root and root.Parent and flyPos then
                            local groundPos = rayResult.Position + Vector3.new(0, 3.0, 0)
                            root.CFrame = CFrame.lookAt(groundPos, groundPos + flyLook)
                            root.AssemblyLinearVelocity = Vector3.new(0, -1, 0)
                            task.wait(0.05)
                        end
                        isPulsingGround = false
                    end)
                end
            end

            if not isPulsingGround then
                root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end)

        flySteppedConn = RunService.Stepped:Connect(function(_, stepDt)
            if not flyEnabled or isPulsingGround or not flyPos or not root or not root.Parent then return end
            root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
            root.AssemblyLinearVelocity = Vector3.new(0, workspace.Gravity * stepDt * 0.5, 0)
            root.AssemblyAngularVelocity = Vector3.zero
        end)

        flyHeartbeatConn = RunService.Heartbeat:Connect(function()
            if not flyEnabled or isPulsingGround or not flyPos or not root or not root.Parent then return end
            root.CFrame = CFrame.lookAt(flyPos, flyPos + flyLook)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end

    local function toggleFlyMode()
        if customFlyToggleHandler then customFlyToggleHandler(); return end
        if flyEnabled then
            stopFlying()
            if flyToggleObj then flyToggleObj.Set(false, true) end
        else
            startFlying()
            if flyToggleObj then flyToggleObj.Set(flyEnabled, true) end
        end
    end

    -- ==========================================================
    -- EKSEKUSI MODUL KHUSUS GAME (JIKA BERHASIL DIUNDUH)
    -- ==========================================================
    if activeGameProfile and type(remoteModuleFactory) == "function" then
        local sessionToken = "PK_AUTH_" .. tostring(os.time())
        local customContext = {
            _AuthToken = sessionToken,
            Profile = activeGameProfile,
            Player = player,
            Theme = THEME,
            PlayerPage = playerPage,
            SettingsPage = settingsPage,
            InfoPage = infoPage,
            CreateTab = createTab,
            RemoveTab = removeTab,
            AddSectionHeader = addSectionHeader,
            AddInfoBanner = addInfoBanner,
            AddToggle = addToggle,
            AddSlider = addSlider,
            AddActionButton = addActionButton,
            TrackConnection = trackConnection,
            RegisterCleanup = registerCustomCleanup,
            SetCustomFlyToggle = function(fn) customFlyToggleHandler = fn end,
            Utils = {
                MatchesAny = matchesAny,
                SendKey = sendUniversalKey,
                SendClick = sendUniversalClick,
            },
        }
        local okExec, execErr = pcall(remoteModuleFactory, customContext)
        if not okExec then
            warn("[Papma Keuh Remote Module Error]:", execErr)
            activeGameProfile = nil
        end
    end

    -- ==========================================================
    -- 1. FITUR BASIC: PLAYER (ANTI-RUBBERBAND SMOOTH VELOCITY)
    -- ==========================================================
    local shouldLoadBasic = (not activeGameProfile) or (activeGameProfile.IncludeBasic ~= false)
    if shouldLoadBasic then
        addSectionHeader(playerPage, "Kecepatan & Gerak (Anti-Rubberband)")
        trackConnection(RunService.Heartbeat:Connect(function()
            if not speedEnabled or flyEnabled then return end
            local char = player.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            local root = char:FindFirstChild("HumanoidRootPart")
            if not hum or not root or hum.Health <= 0 or hum.SeatPart ~= nil then return end
            local state = hum:GetState()
            if state == Enum.HumanoidStateType.Climbing or state == Enum.HumanoidStateType.Swimming or state == Enum.HumanoidStateType.Seated or state == Enum.HumanoidStateType.Dead then return end
            local moveDir = hum.MoveDirection
            if moveDir.Magnitude <= 0.05 then return end
            local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
            if flatMove.Magnitude <= 0.001 then return end
            local targetSpd = safeSpeedLimitEnabled and math.min(customWalkSpeed, 22.5) or customWalkSpeed
            local currentVel = root.AssemblyLinearVelocity
            local blended = Vector3.new(currentVel.X, 0, currentVel.Z):Lerp(flatMove.Unit * targetSpd, 0.35)
            root.AssemblyLinearVelocity = Vector3.new(blended.X, currentVel.Y, blended.Z)
        end))

        addToggle(playerPage, "Server Safe Limiter (≤22.5)", "Batas kecepatan optimal agar tidak ditarik mundur", true, function(s) safeSpeedLimitEnabled = s end)
        addToggle(playerPage, "Speed Boost (Physics Smooth)", "Lari mulus terintegrasi fisika tanpa lari di tempat", false, function(s) speedEnabled = s end)
        addSlider(playerPage, "Kecepatan Lari (Optimal 22)", 16, 65, 22, "WS", function(v) customWalkSpeed = v end)

        addSectionHeader(playerPage, "Stealth Fly & Server Bypass")
        flyToggleObj = addToggle(playerPage, "Stealth Fly [F]", "Hover stabil & mendarat mulus • WASD/Space/Ctrl", false, function(s)
            if s then
                startFlying()
                if not flyEnabled and flyToggleObj then flyToggleObj.Set(false, true) end
            else
                stopFlying()
            end
        end)
        addToggle(playerPage, "Ground-Pulse Reset", "Sentuh tanah otomatis tiap 1.3s agar tidak di-kick server", groundPulseEnabled, function(s) groundPulseEnabled = s end)
        addSlider(playerPage, "Kecepatan Terbang", 16, 150, 48, "SPD", function(v) flySpeed = v end)

        addSectionHeader(playerPage, "Teleportasi Pemain")
        local tpStatusToken = 0
        local tpCard = Instance.new("Frame", playerPage)
        tpCard.Size = UDim2.new(1, 0, 0, 38)
        tpCard.BackgroundColor3 = THEME.BgCard
        tpCard.BorderSizePixel = 0
        Instance.new("UICorner", tpCard).CornerRadius = UDim.new(0, 7)
        local tpCardStroke = Instance.new("UIStroke", tpCard)
        tpCardStroke.Color = THEME.Border
        tpCardStroke.Thickness = 0.8

        local tpTitle = Instance.new("TextLabel", tpCard)
        tpTitle.Position = UDim2.new(0, 10, 0, 5)
        tpTitle.Size = UDim2.new(1, -144, 0, 14)
        tpTitle.BackgroundTransparency = 1
        tpTitle.Text = "Teleport ke Player"
        tpTitle.TextColor3 = THEME.TextPrimary
        tpTitle.TextXAlignment = Enum.TextXAlignment.Left
        tpTitle.Font = Enum.Font.GothamBold
        tpTitle.TextSize = 10.5

        local tpSub = Instance.new("TextLabel", tpCard)
        tpSub.Position = UDim2.new(0, 10, 0, 20)
        tpSub.Size = UDim2.new(1, -144, 0, 13)
        tpSub.BackgroundTransparency = 1
        tpSub.Text = "Target: Belum dipilih"
        tpSub.TextColor3 = THEME.TextMuted
        tpSub.TextXAlignment = Enum.TextXAlignment.Left
        tpSub.TextTruncate = Enum.TextTruncate.AtEnd
        tpSub.Font = Enum.Font.Gotham
        tpSub.TextSize = 8.8

        local selectTargetBtn = Instance.new("TextButton", tpCard)
        selectTargetBtn.Position = UDim2.new(1, -128, 0.5, -10.5)
        selectTargetBtn.Size = UDim2.new(0, 62, 0, 21)
        selectTargetBtn.BackgroundColor3 = THEME.BgInput
        selectTargetBtn.Text = "PILIH ▾"
        selectTargetBtn.TextColor3 = THEME.TextPrimary
        selectTargetBtn.Font = Enum.Font.GothamBold
        selectTargetBtn.TextSize = 9
        Instance.new("UICorner", selectTargetBtn).CornerRadius = UDim.new(0, 5)

        local tpExecBtn = Instance.new("TextButton", tpCard)
        tpExecBtn.Position = UDim2.new(1, -60, 0.5, -10.5)
        tpExecBtn.Size = UDim2.new(0, 50, 0, 21)
        tpExecBtn.BackgroundColor3 = THEME.Accent
        tpExecBtn.Text = "TP"
        tpExecBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
        tpExecBtn.Font = Enum.Font.GothamBlack
        tpExecBtn.TextSize = 9.5
        Instance.new("UICorner", tpExecBtn).CornerRadius = UDim.new(0, 5)

        local tpDropdown = Instance.new("Frame", playerPage)
        tpDropdown.Size = UDim2.new(1, 0, 0, 126)
        tpDropdown.BackgroundColor3 = THEME.BgCard
        tpDropdown.BorderSizePixel = 0
        tpDropdown.Visible = false
        Instance.new("UICorner", tpDropdown).CornerRadius = UDim.new(0, 7)
        local tpDropStroke = Instance.new("UIStroke", tpDropdown)
        tpDropStroke.Color = THEME.AccentDark
        tpDropStroke.Thickness = 0.8

        local tpSearchBox = Instance.new("TextBox", tpDropdown)
        tpSearchBox.Position = UDim2.new(0, 8, 0, 7)
        tpSearchBox.Size = UDim2.new(1, -16, 0, 22)
        tpSearchBox.BackgroundColor3 = THEME.BgInput
        tpSearchBox.PlaceholderText = "Cari nama / @username..."
        tpSearchBox.Text = ""
        tpSearchBox.TextColor3 = THEME.TextPrimary
        tpSearchBox.Font = Enum.Font.Gotham
        tpSearchBox.TextSize = 9.5
        tpSearchBox.ClearTextOnFocus = false
        Instance.new("UICorner", tpSearchBox).CornerRadius = UDim.new(0, 5)

        local tpScroll = Instance.new("ScrollingFrame", tpDropdown)
        tpScroll.Position = UDim2.new(0, 8, 0, 34)
        tpScroll.Size = UDim2.new(1, -16, 1, -41)
        tpScroll.BackgroundTransparency = 1
        tpScroll.BorderSizePixel = 0
        tpScroll.ScrollBarThickness = 2
        tpScroll.ScrollBarImageColor3 = THEME.Accent
        tpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
        tpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
        Instance.new("UIListLayout", tpScroll).Padding = UDim.new(0, 3)

        local function getTargetDefaultLabel()
            if selectedTargetPlayer and selectedTargetPlayer.Parent == Players then
                return string.format("Target: %s (@%s)", selectedTargetPlayer.DisplayName, selectedTargetPlayer.Name)
            end
            return "Target: Belum dipilih"
        end

        local function showTpFeedback(msg, color)
            tpStatusToken += 1
            local token = tpStatusToken
            tpSub.TextColor3 = color
            tpSub.Text = msg
            task.delay(1.8, function()
                if tpStatusToken == token and tpSub and tpSub.Parent then
                    tpSub.TextColor3 = THEME.TextMuted
                    tpSub.Text = getTargetDefaultLabel()
                end
            end)
        end

        local function refreshPlayerDropdown()
            for _, child in ipairs(tpScroll:GetChildren()) do
                if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end
            end
            local query = tpSearchBox.Text:match("^%s*(.-)%s*$"):lower()
            local count = 0
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= player and (query == "" or plr.DisplayName:lower():find(query, 1, true) or plr.Name:lower():find(query, 1, true)) then
                    count += 1
                    local isSelected = (selectedTargetPlayer == plr)
                    local itemBtn = Instance.new("TextButton", tpScroll)
                    itemBtn.Size = UDim2.new(1, -4, 0, 22)
                    itemBtn.BackgroundColor3 = isSelected and THEME.AccentDark or THEME.BgInput
                    itemBtn.Text = string.format("  %s (@%s)", plr.DisplayName, plr.Name)
                    itemBtn.TextColor3 = isSelected and Color3.new(1, 1, 1) or THEME.TextPrimary
                    itemBtn.TextXAlignment = Enum.TextXAlignment.Left
                    itemBtn.Font = isSelected and Enum.Font.GothamBold or Enum.Font.GothamMedium
                    itemBtn.TextSize = 9.2
                    Instance.new("UICorner", itemBtn).CornerRadius = UDim.new(0, 5)
                    itemBtn.MouseButton1Click:Connect(function()
                        selectedTargetPlayer = plr
                        tpSub.TextColor3 = THEME.TextMuted
                        tpSub.Text = getTargetDefaultLabel()
                        tpDropdown.Visible = false
                        selectTargetBtn.Text = "PILIH ▾"
                    end)
                end
            end
            if count == 0 then
                local emptyLbl = Instance.new("TextLabel", tpScroll)
                emptyLbl.Size = UDim2.new(1, 0, 0, 24)
                emptyLbl.BackgroundTransparency = 1
                emptyLbl.Text = "Tidak ada pemain lain ditemukan"
                emptyLbl.TextColor3 = THEME.TextMuted
                emptyLbl.Font = Enum.Font.Gotham
                emptyLbl.TextSize = 9
            end
        end

        selectTargetBtn.MouseButton1Click:Connect(function()
            local nextState = not tpDropdown.Visible
            tpDropdown.Visible = nextState
            selectTargetBtn.Text = nextState and "TUTUP ▴" or "PILIH ▾"
            if nextState then refreshPlayerDropdown() end
        end)
        tpSearchBox:GetPropertyChangedSignal("Text"):Connect(function() if tpDropdown.Visible then refreshPlayerDropdown() end end)
        trackConnection(Players.PlayerAdded:Connect(function() if tpDropdown.Visible then refreshPlayerDropdown() end end))
        trackConnection(Players.PlayerRemoving:Connect(function(leavingPlr)
            if selectedTargetPlayer == leavingPlr then selectedTargetPlayer = nil; showTpFeedback("Target keluar dari server", THEME.Danger) end
            if tpDropdown.Visible then refreshPlayerDropdown() end
        end))

        tpExecBtn.MouseButton1Click:Connect(function()
            if not selectedTargetPlayer or selectedTargetPlayer.Parent ~= Players then
                tpDropdown.Visible = true
                selectTargetBtn.Text = "TUTUP ▴"
                refreshPlayerDropdown()
                showTpFeedback("Pilih pemain tujuan dulu!", THEME.Accent)
                return
            end
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if not root or not hum or hum.Health <= 0 then showTpFeedback("Karakter kamu belum siap!", THEME.Danger); return end
            local targetChar = selectedTargetPlayer.Character
            local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
            local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")
            if not targetRoot or not targetHum or targetHum.Health <= 0 then showTpFeedback("Target belum spawn / mati!", THEME.Danger); return end
            if hum.Sit then hum.Sit = false end
            local destCFrame = targetRoot.CFrame * CFrame.new(0, 1.5, 3)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = destCFrame
            if flyEnabled then flyPos = destCFrame.Position end
            showTpFeedback("Berhasil TP ke @" .. selectedTargetPlayer.Name, THEME.Success)
        end)

        addSectionHeader(playerPage, "Utilitas Karakter")
        addToggle(playerPage, "Infinite Jump", "Lompat tanpa batas di udara", false, function(s) infJumpEnabled = s end)
        trackConnection(UserInputService.JumpRequest:Connect(function()
            if infJumpEnabled and player.Character then
                local hum = player.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
            end
        end))
    end

    -- ==========================================================
    -- KONEKSI GLOBAL KARAKTER, NOCLIP & HOTKEYS
    -- ==========================================================
    trackConnection(player.CharacterAdded:Connect(function()
        stopFlying()
        if flyToggleObj then flyToggleObj.Set(false, true) end
    end))

    local noclipConn = nil
    local originalCollide = {}

    local function disableNoclipAndRestore()
        if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
        for part, wasCollidable in pairs(originalCollide) do
            if part and part.Parent and part:IsA("BasePart") then part.CanCollide = wasCollidable end
        end
        table.clear(originalCollide)
        if player.Character then
            local root = player.Character:FindFirstChild("HumanoidRootPart")
            if root then root.CanCollide = true end
        end
    end

    if shouldLoadBasic then
        addToggle(playerPage, "Noclip", "Tembus tembok & rintangan map", false, function(state)
            if state then
                if not noclipConn then
                    noclipConn = RunService.Stepped:Connect(function()
                        if player.Character then
                            for _, part in ipairs(player.Character:GetDescendants()) do
                                if part:IsA("BasePart") and part.CanCollide then
                                    originalCollide[part] = true
                                    part.CanCollide = false
                                end
                            end
                        end
                    end)
                end
            else
                disableNoclipAndRestore()
            end
        end)

        addActionButton(playerPage, "Reset Karakter", "Respawn instan jika tersangkut", "RESPAWN", THEME.Danger, function()
            stopFlying()
            if flyToggleObj then flyToggleObj.Set(false, true) end
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.Health = 0 end
        end)
    end

    trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then return end
        if input.KeyCode == Enum.KeyCode.RightShift then toggleMainVisibility()
        elseif input.KeyCode == Enum.KeyCode.F then toggleFlyMode() end
    end))

    -- ----------------------------------------------------------
    -- 2. KATEGORI: SETTINGS
    -- ----------------------------------------------------------
    addSectionHeader(settingsPage, "Utilitas Sistem")
    addToggle(settingsPage, "Anti-AFK", "Cegah kick otomatis saat diam", false, function(s) antiAfkEnabled = s end)
    trackConnection(player.Idled:Connect(function()
        if antiAfkEnabled then
            pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.new()) end)
        end
    end))

    local function shutdownAndCleanup()
        isShuttingDown = true
        speedEnabled = false
        infJumpEnabled = false
        antiAfkEnabled = false
        groundPulseEnabled = false
        selectedTargetPlayer = nil

        for _, fn in ipairs(customCleanupCallbacks) do pcall(fn) end
        table.clear(customCleanupCallbacks)

        setCursorOverride(false)
        stopFlying()
        disableNoclipAndRestore()

        local char = player.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.WalkSpeed = 16
                hum.PlatformStand = false
                hum.AutoRotate = true
                hum:SetStateEnabled(Enum.HumanoidStateType.Freefall, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Running, true)
                hum:SetStateEnabled(Enum.HumanoidStateType.Landed, true)
            end
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end

        cleanupAllConnections()
        if screenGui and screenGui.Parent then screenGui:Destroy() end
    end

    -- ==========================================================
    -- DIALOG KONFIRMASI PENUTUPAN SKRIP (SAAT KLIK X)
    -- ==========================================================
    local confirmBackdrop = Instance.new("TextButton", mainFrame)
    confirmBackdrop.Size = UDim2.new(1, 0, 1, 0)
    confirmBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
    confirmBackdrop.BackgroundTransparency = 0.25
    confirmBackdrop.Text = ""
    confirmBackdrop.AutoButtonColor = false
    confirmBackdrop.Visible = false
    confirmBackdrop.ZIndex = 50

    local confirmModal = Instance.new("Frame", confirmBackdrop)
    confirmModal.Size = UDim2.new(0, 276, 0, 136)
    confirmModal.Position = UDim2.new(0.5, -138, 0.5, -68)
    confirmModal.BackgroundColor3 = THEME.BgSidebar
    confirmModal.BorderSizePixel = 0
    confirmModal.ZIndex = 51
    Instance.new("UICorner", confirmModal).CornerRadius = UDim.new(0, 10)

    local modalScale = Instance.new("UIScale", confirmModal)
    modalScale.Scale = 1
    local modalStroke = Instance.new("UIStroke", confirmModal)
    modalStroke.Color = THEME.Danger
    modalStroke.Thickness = 1.2

    local modalTitle = Instance.new("TextLabel", confirmModal)
    modalTitle.Position = UDim2.new(0, 14, 0, 12)
    modalTitle.Size = UDim2.new(1, -28, 0, 18)
    modalTitle.BackgroundTransparency = 1
    modalTitle.Text = "Tutup & Matikan Skrip?"
    modalTitle.TextColor3 = THEME.TextPrimary
    modalTitle.TextXAlignment = Enum.TextXAlignment.Left
    modalTitle.Font = Enum.Font.GothamBlack
    modalTitle.TextSize = 11.5
    modalTitle.ZIndex = 52

    local modalDesc = Instance.new("TextLabel", confirmModal)
    modalDesc.Position = UDim2.new(0, 14, 0, 34)
    modalDesc.Size = UDim2.new(1, -28, 0, 48)
    modalDesc.BackgroundTransparency = 1
    modalDesc.Text = "Apakah kamu yakin ingin menutup Papma Keuh? Semua efek aktif akan otomatis dimatikan dan kembali normal."
    modalDesc.TextColor3 = THEME.TextMuted
    modalDesc.TextWrapped = true
    modalDesc.TextXAlignment = Enum.TextXAlignment.Left
    modalDesc.TextYAlignment = Enum.TextYAlignment.Top
    modalDesc.Font = Enum.Font.Gotham
    modalDesc.TextSize = 9.5
    modalDesc.ZIndex = 52

    local cancelCloseBtn = Instance.new("TextButton", confirmModal)
    cancelCloseBtn.Position = UDim2.new(0, 14, 1, -38)
    cancelCloseBtn.Size = UDim2.new(0.5, -18, 0, 26)
    cancelCloseBtn.BackgroundColor3 = THEME.BgCard
    cancelCloseBtn.Text = "Batal"
    cancelCloseBtn.TextColor3 = THEME.TextPrimary
    cancelCloseBtn.Font = Enum.Font.GothamBold
    cancelCloseBtn.TextSize = 10
    cancelCloseBtn.ZIndex = 52
    Instance.new("UICorner", cancelCloseBtn).CornerRadius = UDim.new(0, 6)

    local confirmCloseBtn = Instance.new("TextButton", confirmModal)
    confirmCloseBtn.Position = UDim2.new(0.5, 4, 1, -38)
    confirmCloseBtn.Size = UDim2.new(0.5, -18, 0, 26)
    confirmCloseBtn.BackgroundColor3 = THEME.Danger
    confirmCloseBtn.Text = "Ya, Tutup"
    confirmCloseBtn.TextColor3 = Color3.new(1, 1, 1)
    confirmCloseBtn.Font = Enum.Font.GothamBlack
    confirmCloseBtn.TextSize = 10
    confirmCloseBtn.ZIndex = 52
    Instance.new("UICorner", confirmCloseBtn).CornerRadius = UDim.new(0, 6)

    local function openConfirmDialog()
        confirmBackdrop.Visible = true
        modalScale.Scale = 0.92
        pcall(function() TweenService:Create(modalScale, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)
    end

    closeMainBtn.MouseButton1Click:Connect(openConfirmDialog)
    cancelCloseBtn.MouseButton1Click:Connect(function() confirmBackdrop.Visible = false end)
    confirmCloseBtn.MouseButton1Click:Connect(shutdownAndCleanup)
    addActionButton(settingsPage, "Tutup Permanen", "Matikan semua efek & hapus GUI", "UNLOAD", THEME.Danger, openConfirmDialog)

    -- ----------------------------------------------------------
    -- 3. KATEGORI: INFO
    -- ----------------------------------------------------------
    addSectionHeader(infoPage, "Tentang")
    addInfoBanner(infoPage, "⚡ Papma Keuh v6.0 • Modular Architecture & Clean Hub\nOwner & Developer: Collaps", THEME.Accent)

    addSectionHeader(infoPage, "Status Deteksi Game")
    local detectSummary = activeGameProfile
        and string.format("Status: SUPPORTED (%s • %s)", activeGameProfile.Name, activeGameProfile.ModulePath)
        or (detectedEntry and string.format("Status: FALLBACK (%s Gagal Dimuat)", detectedEntry.Name) or "Status: NOT SUPPORT (Basic Mode Aktif)")
    addInfoBanner(infoPage, string.format("%s\nPlaceId: %d • GameId: %d", detectSummary, game.PlaceId, game.GameId), activeGameProfile and THEME.Success or THEME.Warning, activeGameProfile and THEME.Success or THEME.Warning)

    local _, copySub = addActionButton(infoPage, "Salin ID Game Ini", "Untuk didaftarkan ke GAME_REGISTRY", "COPY ID", THEME.AccentDark, function()
        local idText = string.format("PlaceId = %d, GameId = %d", game.PlaceId, game.GameId)
        local copied = false
        pcall(function()
            if setclipboard then setclipboard(idText); copied = true
            elseif toclipboard then toclipboard(idText); copied = true end
        end)
        if copySub then copySub.Text = copied and ("Tersalin: " .. idText) or idText end
    end)

    addSectionHeader(infoPage, "Pintasan")
    addInfoBanner(infoPage, "[F] Stealth Fly • [RShift] Hide/Show • [X] Matikan Skrip", THEME.Border)
end, function(err)
    warn("[Papma Keuh Fatal Error]:", debug.traceback(tostring(err), 2))
end)
