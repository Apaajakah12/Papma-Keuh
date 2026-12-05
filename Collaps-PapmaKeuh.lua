--[[
    ==========================================================
    PAPMA KEUH HUB — COLLAPS-PAPMAKEUH.LUA
    Tahap 1 : Password Gate (COLLAPS2026)
    Tahap 2 : Basic Hub (Tanpa Auto-Detect PlaceId)
    Tahap 3 : Tab Info -> Menu Game (Search Otomatis A-Z + OK)
    ==========================================================
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer

-- Konfigurasi Keamanan & Repositori
local REQUIRED_PASSWORD = "COLLAPS2026"
local REPO_BASE_URL = "https://raw.githubusercontent.com/Apaajakah12/Papma-Keuh/refs/heads/main/"

local GATE_GUI_NAME = "PapmaKeuhPasswordGate"
local HUB_GUI_NAME  = "PapmaKeuhModern"

-- Bersihkan sisa GUI lama jika skrip dijalankan ulang
local function destroyExistingGui(guiName)
    pcall(function()
        if CoreGui:FindFirstChild(guiName) then CoreGui[guiName]:Destroy() end
    end)
    pcall(function()
        local pGui = player:FindFirstChild("PlayerGui")
        if pGui and pGui:FindFirstChild(guiName) then pGui[guiName]:Destroy() end
    end)
end

destroyExistingGui(GATE_GUI_NAME)
destroyExistingGui(HUB_GUI_NAME)

-- ======================================================
-- KATALOG GAME TERDAFTAR (DIURUTKAN OTOMATIS A - Z)
-- ======================================================
local GAME_CATALOG = {
    {
        Name = "Violence Project",
        File = "games/ViolenceProject.lua",
        Description = "Auto Tap-Pulse Run, Stealth Fly, Auto Parry, Anti-Flash/Slow & ESP"
    },
    -- Tambahkan daftar game lain di sini; sistem otomatis mengurutkannya A-Z
}

table.sort(GAME_CATALOG, function(a, b)
    return a.Name:lower() < b.Name:lower()
end)

-- ======================================================
-- TEMA WARNA UNIVERSAL
-- ======================================================
local Theme = {
    BgMain      = Color3.fromRGB(13, 17, 23),
    BgSidebar   = Color3.fromRGB(17, 22, 30),
    BgCard      = Color3.fromRGB(22, 28, 38),
    BgInput     = Color3.fromRGB(30, 38, 52),
    Border      = Color3.fromRGB(44, 54, 72),
    Accent      = Color3.fromRGB(0, 210, 255),
    AccentDark  = Color3.fromRGB(0, 125, 165),
    TextPrimary = Color3.fromRGB(240, 244, 250),
    TextMuted   = Color3.fromRGB(145, 160, 180),
    Success     = Color3.fromRGB(45, 210, 125),
    Danger      = Color3.fromRGB(235, 75, 85),
    Warning     = Color3.fromRGB(245, 175, 55),
}

local function attachDraggable(dragHandle, targetFrame)
    local dragging, dragInput, dragStart, startPos
    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = targetFrame.Position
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
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            targetFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- ======================================================
-- FUNGSI UTAMA: BUKA BASIC HUB (SETELAH PASSWORD BENAR)
-- ======================================================
local function openBasicHub()
    destroyExistingGui(HUB_GUI_NAME)

    local Utils = {}

    function Utils.MatchesAny(text, keywords)
        if type(text) ~= "string" or type(keywords) ~= "table" then return false end
        local lower = text:lower()
        for _, kw in ipairs(keywords) do
            if lower:find(kw:lower(), 1, true) then
                return true
            end
        end
        return false
    end

    function Utils.SendKey(keyCode, vkCode)
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendKeyEvent(true, keyCode, false, game)
            task.defer(function()
                pcall(function() vim:SendKeyEvent(false, keyCode, false, game) end)
            end)
        end)
        if type(keypress) == "function" and type(keyrelease) == "function" and vkCode then
            pcall(function()
                keypress(vkCode)
                task.delay(0.03, function() pcall(function() keyrelease(vkCode) end) end)
            end)
        end
    end

    function Utils.SendClick()
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendMouseButtonEvent(0, 0, 0, true, game, 0)
            task.defer(function()
                pcall(function() vim:SendMouseButtonEvent(0, 0, 0, false, game, 0) end)
            end)
        end)
        if type(mouse1click) == "function" then
            pcall(mouse1click)
        end
    end

    -- Pembuatan ScreenGui Basic Hub
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = HUB_GUI_NAME
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local okParent = pcall(function() screenGui.Parent = CoreGui end)
    if not okParent or not screenGui.Parent then
        screenGui.Parent = player:WaitForChild("PlayerGui")
    end

    local mainFrame = Instance.new("Frame", screenGui)
    mainFrame.Size = UDim2.new(0, 490, 0, 325)
    mainFrame.Position = UDim2.new(0.5, -245, 0.5, -162)
    mainFrame.BackgroundColor3 = Theme.BgMain
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 10)
    local mainStroke = Instance.new("UIStroke", mainFrame)
    mainStroke.Color = Theme.Border
    mainStroke.Thickness = 1

    local topBar = Instance.new("Frame", mainFrame)
    topBar.Size = UDim2.new(1, 0, 0, 34)
    topBar.BackgroundColor3 = Theme.BgSidebar
    topBar.BorderSizePixel = 0
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
    attachDraggable(topBar, mainFrame)

    local titleLbl = Instance.new("TextLabel", topBar)
    titleLbl.Position = UDim2.new(0, 12, 0, 0)
    titleLbl.Size = UDim2.new(1, -90, 1, 0)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = "PAPMA KEUH  •  BASIC HUB"
    titleLbl.TextColor3 = Theme.Accent
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBlack
    titleLbl.TextSize = 11.5

    local minBtn = Instance.new("TextButton", topBar)
    minBtn.Position = UDim2.new(1, -56, 0.5, -10)
    minBtn.Size = UDim2.new(0, 22, 0, 20)
    minBtn.BackgroundColor3 = Theme.BgInput
    minBtn.Text = "—"
    minBtn.TextColor3 = Theme.TextPrimary
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 10
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 5)

    local closeBtn = Instance.new("TextButton", topBar)
    closeBtn.Position = UDim2.new(1, -30, 0.5, -10)
    closeBtn.Size = UDim2.new(0, 22, 0, 20)
    closeBtn.BackgroundColor3 = Theme.Danger
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 10
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 5)

    local bodyFrame = Instance.new("Frame", mainFrame)
    bodyFrame.Position = UDim2.new(0, 0, 0, 34)
    bodyFrame.Size = UDim2.new(1, 0, 1, -34)
    bodyFrame.BackgroundTransparency = 1

    local isMinimized = false
    minBtn.MouseButton1Click:Connect(function()
        isMinimized = not isMinimized
        bodyFrame.Visible = not isMinimized
        mainFrame.Size = isMinimized and UDim2.new(0, 490, 0, 34) or UDim2.new(0, 490, 0, 325)
        minBtn.Text = isMinimized and "+" or "—"
    end)

    local sidebar = Instance.new("Frame", bodyFrame)
    sidebar.Position = UDim2.new(0, 8, 0, 8)
    sidebar.Size = UDim2.new(0, 112, 1, -16)
    sidebar.BackgroundColor3 = Theme.BgSidebar
    sidebar.BorderSizePixel = 0
    Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
    local sideStroke = Instance.new("UIStroke", sidebar)
    sideStroke.Color = Theme.Border
    sideStroke.Thickness = 0.8

    local sideList = Instance.new("UIListLayout", sidebar)
    sideList.Padding = UDim.new(0, 5)
    sideList.SortOrder = Enum.SortOrder.LayoutOrder
    local sidePad = Instance.new("UIPadding", sidebar)
    sidePad.PaddingTop = UDim.new(0, 8)
    sidePad.PaddingLeft = UDim.new(0, 6)
    sidePad.PaddingRight = UDim.new(0, 6)

    local contentHolder = Instance.new("Frame", bodyFrame)
    contentHolder.Position = UDim2.new(0, 128, 0, 8)
    contentHolder.Size = UDim2.new(1, -136, 1, -16)
    contentHolder.BackgroundTransparency = 1

    -- Sistem Tab & UI Builder
    local tabs = {}
    local activeTabName = nil
    local moduleTabs = {}
    local globalConnections = {}
    local moduleConnections = {}
    local moduleCleanups = {}

    local function trackGlobalConn(conn)
        if conn then table.insert(globalConnections, conn) end
        return conn
    end

    local function selectTab(name)
        activeTabName = name
        for tName, tData in pairs(tabs) do
            local isSelected = (tName == name)
            tData.Page.Visible = isSelected
            tData.Button.BackgroundColor3 = isSelected and Theme.AccentDark or Theme.BgCard
            tData.Button.TextColor3 = isSelected and Color3.new(1, 1, 1) or Theme.TextMuted
        end
    end

    local function createTabInternal(name, icon, order, isModuleTab)
        if tabs[name] then
            return tabs[name].Page
        end

        local btn = Instance.new("TextButton", sidebar)
        btn.Size = UDim2.new(1, 0, 0, 28)
        btn.BackgroundColor3 = Theme.BgCard
        btn.Text = string.format(" %s  %s", icon or "•", name)
        btn.TextColor3 = Theme.TextMuted
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 10
        btn.LayoutOrder = order or 10
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local page = Instance.new("ScrollingFrame", contentHolder)
        page.Size = UDim2.new(1, 0, 1, 0)
        page.BackgroundTransparency = 1
        page.BorderSizePixel = 0
        page.ScrollBarThickness = 3
        page.ScrollBarImageColor3 = Theme.Accent
        page.AutomaticCanvasSize = Enum.AutomaticSize.Y
        page.CanvasSize = UDim2.new(0, 0, 0, 0)
        page.Visible = false

        local layout = Instance.new("UIListLayout", page)
        layout.Padding = UDim.new(0, 6)
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        local pad = Instance.new("UIPadding", page)
        pad.PaddingRight = UDim.new(0, 4)
        pad.PaddingBottom = UDim.new(0, 6)

        tabs[name] = { Button = btn, Page = page }
        if isModuleTab then
            table.insert(moduleTabs, name)
        end

        btn.MouseButton1Click:Connect(function()
            selectTab(name)
        end)

        if not activeTabName then
            selectTab(name)
        end
        return page
    end

    local function AddSectionHeader(page, text)
        local lbl = Instance.new("TextLabel", page)
        lbl.Size = UDim2.new(1, 0, 0, 18)
        lbl.BackgroundTransparency = 1
        lbl.Text = "  " .. text:upper()
        lbl.TextColor3 = Theme.Accent
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamBlack
        lbl.TextSize = 9.5
        return lbl
    end

    local function AddInfoBanner(page, text, borderColor, textColor)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 34)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = borderColor or Theme.Border
        st.Thickness = 0.8

        local lbl = Instance.new("TextLabel", card)
        lbl.Position = UDim2.new(0, 10, 0, 3)
        lbl.Size = UDim2.new(1, -20, 1, -6)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = textColor or Theme.TextMuted
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextWrapped = true
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 8.9
        return card, lbl
    end

    local function AddToggle(page, title, desc, default, callback)
        local state = (default == true)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 38)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = Theme.Border
        st.Thickness = 0.8

        local tLbl = Instance.new("TextLabel", card)
        tLbl.Position = UDim2.new(0, 10, 0, 5)
        tLbl.Size = UDim2.new(1, -64, 0, 14)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextColor3 = Theme.TextPrimary
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 10.5

        local dLbl = Instance.new("TextLabel", card)
        dLbl.Position = UDim2.new(0, 10, 0, 20)
        dLbl.Size = UDim2.new(1, -64, 0, 13)
        dLbl.BackgroundTransparency = 1
        dLbl.Text = desc or ""
        dLbl.TextColor3 = Theme.TextMuted
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextTruncate = Enum.TextTruncate.AtEnd
        dLbl.Font = Enum.Font.Gotham
        dLbl.TextSize = 8.8

        local pill = Instance.new("TextButton", card)
        pill.Position = UDim2.new(1, -48, 0.5, -10)
        pill.Size = UDim2.new(0, 38, 0, 20)
        pill.BackgroundColor3 = state and Theme.Accent or Theme.BgInput
        pill.Text = state and "ON" or "OFF"
        pill.TextColor3 = state and Color3.fromRGB(10, 14, 20) or Theme.TextMuted
        pill.Font = Enum.Font.GothamBlack
        pill.TextSize = 9
        Instance.new("UICorner", pill).CornerRadius = UDim.new(1, 0)

        local function setState(newVal, silent)
            state = (newVal == true)
            pill.BackgroundColor3 = state and Theme.Accent or Theme.BgInput
            pill.Text = state and "ON" or "OFF"
            pill.TextColor3 = state and Color3.fromRGB(10, 14, 20) or Theme.TextMuted
            if not silent and callback then
                task.spawn(callback, state)
            end
        end

        pill.MouseButton1Click:Connect(function()
            setState(not state, false)
        end)

        return {
            Set = setState,
            Get = function() return state end
        }, card
    end

    local function AddSlider(page, title, minVal, maxVal, defaultVal, suffix, callback)
        local curVal = math.clamp(defaultVal or minVal, minVal, maxVal)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 44)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = Theme.Border
        st.Thickness = 0.8

        local tLbl = Instance.new("TextLabel", card)
        tLbl.Position = UDim2.new(0, 10, 0, 5)
        tLbl.Size = UDim2.new(1, -85, 0, 14)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextColor3 = Theme.TextPrimary
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 10.2

        local vLbl = Instance.new("TextLabel", card)
        vLbl.Position = UDim2.new(1, -80, 0, 5)
        vLbl.Size = UDim2.new(0, 70, 0, 14)
        vLbl.BackgroundTransparency = 1
        vLbl.Text = string.format("%s %s", tostring(curVal), suffix or "")
        vLbl.TextColor3 = Theme.Accent
        vLbl.TextXAlignment = Enum.TextXAlignment.Right
        vLbl.Font = Enum.Font.GothamBlack
        vLbl.TextSize = 10

        local track = Instance.new("Frame", card)
        track.Position = UDim2.new(0, 10, 0, 26)
        track.Size = UDim2.new(1, -20, 0, 8)
        track.BackgroundColor3 = Theme.BgInput
        track.BorderSizePixel = 0
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local initAlpha = (curVal - minVal) / math.max(1, maxVal - minVal)
        local fill = Instance.new("Frame", track)
        fill.Size = UDim2.new(initAlpha, 0, 1, 0)
        fill.BackgroundColor3 = Theme.Accent
        fill.BorderSizePixel = 0
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local dragging = false
        local function updateFromX(absX)
            local rel = math.clamp((absX - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
            local raw = minVal + (maxVal - minVal) * rel
            local rounded = (maxVal - minVal <= 20) and (math.floor(raw * 10 + 0.5) / 10) or math.floor(raw + 0.5)
            curVal = math.clamp(rounded, minVal, maxVal)
            local alpha = (curVal - minVal) / math.max(0.001, maxVal - minVal)
            fill.Size = UDim2.new(alpha, 0, 1, 0)
            vLbl.Text = string.format("%s %s", tostring(curVal), suffix or "")
            if callback then callback(curVal) end
        end

        track.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                updateFromX(input.Position.X)
            end
        end)
        trackGlobalConn(UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                updateFromX(input.Position.X)
            end
        end))
        trackGlobalConn(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))

        return card
    end

    local function AddActionButton(page, title, desc, btnText, btnColor, callback)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 38)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = Theme.Border
        st.Thickness = 0.8

        local tLbl = Instance.new("TextLabel", card)
        tLbl.Position = UDim2.new(0, 10, 0, 5)
        tLbl.Size = UDim2.new(1, -86, 0, 14)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextColor3 = Theme.TextPrimary
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 10.5

        local dLbl = Instance.new("TextLabel", card)
        dLbl.Position = UDim2.new(0, 10, 0, 20)
        dLbl.Size = UDim2.new(1, -86, 0, 13)
        dLbl.BackgroundTransparency = 1
        dLbl.Text = desc or ""
        dLbl.TextColor3 = Theme.TextMuted
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextTruncate = Enum.TextTruncate.AtEnd
        dLbl.Font = Enum.Font.Gotham
        dLbl.TextSize = 8.8

        local btn = Instance.new("TextButton", card)
        btn.Position = UDim2.new(1, -74, 0.5, -10.5)
        btn.Size = UDim2.new(0, 64, 0, 21)
        btn.BackgroundColor3 = btnColor or Theme.Accent
        btn.Text = btnText or "RUN"
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.Font = Enum.Font.GothamBlack
        btn.TextSize = 9
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

        btn.MouseButton1Click:Connect(function()
            if callback then task.spawn(callback) end
        end)

        return btn, dLbl, card
    end

    -- ======================================================
    -- TAB BASIC 1: PLAYER (MODE BASIC AWAL)
    -- ======================================================
    local playerPage = createTabInternal("Player", "⚡", 1, false)
    local basicPlayerElements = {}
    local basicSpeedEnabled = false
    local basicWalkSpeed = 24
    local basicInfJump = false
    local basicNoclip = false
    local customFlyToggleFn = nil

    local function registerBasicElement(inst)
        if inst then table.insert(basicPlayerElements, inst) end
        return inst
    end

    local function clearBasicPlayerElements()
        basicSpeedEnabled = false
        basicInfJump = false
        basicNoclip = false
        for _, inst in ipairs(basicPlayerElements) do
            if inst and inst.Parent then inst:Destroy() end
        end
        table.clear(basicPlayerElements)
    end

    registerBasicElement(AddSectionHeader(playerPage, "Fitur Basic • Gerak Dasar"))

    local _, speedCard = AddToggle(playerPage, "Basic WalkSpeed", "Kecepatan jalan standar (Mode Basic)", false, function(s)
        basicSpeedEnabled = s
        local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = s and basicWalkSpeed or 16 end
    end)
    registerBasicElement(speedCard)

    registerBasicElement(AddSlider(playerPage, "Basic Speed Value", 16, 60, 24, "WS", function(v)
        basicWalkSpeed = v
        if basicSpeedEnabled then
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = basicWalkSpeed end
        end
    end))

    local _, jumpCard = AddToggle(playerPage, "Basic Infinite Jump", "Lompat bebas di udara", false, function(s)
        basicInfJump = s
    end)
    registerBasicElement(jumpCard)

    local _, noclipCard = AddToggle(playerPage, "Basic Noclip", "Tembus tembok sederhana", false, function(s)
        basicNoclip = s
        if not s and player.Character then
            for _, p in ipairs(player.Character:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = true end
            end
        end
    end)
    registerBasicElement(noclipCard)

    trackGlobalConn(UserInputService.JumpRequest:Connect(function()
        if basicInfJump and player.Character then
            local hum = player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
        end
    end))

    trackGlobalConn(RunService.Stepped:Connect(function()
        if basicNoclip and player.Character then
            for _, p in ipairs(player.Character:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        end
    end))

    trackGlobalConn(UserInputService.InputBegan:Connect(function(input, gp)
        if gp then return end
        if input.KeyCode == Enum.KeyCode.F and type(customFlyToggleFn) == "function" then
            customFlyToggleFn()
        end
    end))

    -- ======================================================
    -- PEMUAT MODUL GAME (HANYA DIPANGGIL SAAT TOMBOL OK DIKLIK)
    -- ======================================================
    local function unloadCurrentGameModule()
        for _, fn in ipairs(moduleCleanups) do
            pcall(fn)
        end
        table.clear(moduleCleanups)

        for _, conn in ipairs(moduleConnections) do
            if conn and conn.Connected then
                pcall(function() conn:Disconnect() end)
            end
        end
        table.clear(moduleConnections)

        for _, tName in ipairs(moduleTabs) do
            local tData = tabs[tName]
            if tData then
                if tData.Button and tData.Button.Parent then tData.Button:Destroy() end
                if tData.Page and tData.Page.Parent then tData.Page:Destroy() end
                tabs[tName] = nil
            end
        end
        table.clear(moduleTabs)
        customFlyToggleFn = nil
    end

    local function loadGameModule(gameEntry, statusCallback)
        if not gameEntry then return end
        unloadCurrentGameModule()

        if statusCallback then
            statusCallback("Mengunduh skrip " .. gameEntry.Name .. "...", Theme.Warning)
        end

        local url = REPO_BASE_URL .. gameEntry.File
        local okFetch, sourceCode = pcall(function()
            return game:HttpGet(url, true)
        end)

        if not okFetch or type(sourceCode) ~= "string" or #sourceCode < 20 then
            if statusCallback then
                statusCallback("Gagal memuat skrip dari GitHub! Periksa koneksi.", Theme.Danger)
            end
            return
        end

        local chunkFn, compileErr = loadstring(sourceCode)
        if type(chunkFn) ~= "function" then
            if statusCallback then
                statusCallback("Error sintaks modul: " .. tostring(compileErr), Theme.Danger)
            end
            return
        end

        local okExec, moduleFactory = pcall(chunkFn)
        if not okExec or type(moduleFactory) ~= "function" then
            if statusCallback then
                statusCallback("Modul tidak mengembalikan fungsi valid.", Theme.Danger)
            end
            return
        end

        local profileState = { IncludeBasic = true }
        local profileProxy = setmetatable({}, {
            __index = profileState,
            __newindex = function(_, k, v)
                profileState[k] = v
                if k == "IncludeBasic" and v == false then
                    clearBasicPlayerElements()
                end
            end
        })

        local ctx = {
            _AuthToken = "PK_AUTH_" .. tostring(os.time()),
            Player = player,
            Profile = profileProxy,
            Theme = Theme,
            Utils = Utils,
            PlayerPage = playerPage,
            CreateTab = function(name, icon, order)
                return createTabInternal(name, icon, order, true)
            end,
            AddSectionHeader = AddSectionHeader,
            AddToggle = AddToggle,
            AddSlider = AddSlider,
            AddActionButton = AddActionButton,
            AddInfoBanner = AddInfoBanner,
            TrackConnection = function(conn)
                if conn then table.insert(moduleConnections, conn) end
                return conn
            end,
            SetCustomFlyToggle = function(fn)
                customFlyToggleFn = fn
            end,
            RegisterCleanup = function(fn)
                if type(fn) == "function" then
                    table.insert(moduleCleanups, fn)
                end
            end,
        }

        local okInit, initErr = pcall(moduleFactory, ctx)
        if not okInit then
            if statusCallback then
                statusCallback("Gagal menjalankan modul: " .. tostring(initErr), Theme.Danger)
            end
            return
        end

        titleLbl.Text = "PAPMA KEUH  •  " .. gameEntry.Name:upper()

        if statusCallback then
            statusCallback("Aktif: " .. gameEntry.Name .. " • Masuk otomatis!", Theme.Success)
        end

        -- Otomatis pindah ke halaman skrip game yang dituju
        selectTab("Player")
    end

    -- ======================================================
    -- TAB BASIC 2: INFO + MENU GAME (SEARCH OTOMATIS A-Z & OK)
    -- ======================================================
    local infoPage = createTabInternal("Info", "ℹ", 99, false)

    AddSectionHeader(infoPage, "Informasi Hub")
    AddInfoBanner(infoPage, "Mode Basic Aktif (Auto-Detect Game Dimatikan). Pilih game melalui Menu Game di bawah lalu tekan OK.", Theme.AccentDark, Theme.TextPrimary)

    AddSectionHeader(infoPage, "Menu Game (Pencarian A - Z)")

    local gameMenuCard = Instance.new("Frame", infoPage)
    gameMenuCard.Size = UDim2.new(1, 0, 0, 62)
    gameMenuCard.BackgroundColor3 = Theme.BgCard
    gameMenuCard.BorderSizePixel = 0
    Instance.new("UICorner", gameMenuCard).CornerRadius = UDim.new(0, 7)
    local gmStroke = Instance.new("UIStroke", gameMenuCard)
    gmStroke.Color = Theme.AccentDark
    gmStroke.Thickness = 0.9

    local gmTitle = Instance.new("TextLabel", gameMenuCard)
    gmTitle.Position = UDim2.new(0, 10, 0, 6)
    gmTitle.Size = UDim2.new(1, -20, 0, 14)
    gmTitle.BackgroundTransparency = 1
    gmTitle.Text = "Menu Game"
    gmTitle.TextColor3 = Theme.TextPrimary
    gmTitle.TextXAlignment = Enum.TextXAlignment.Left
    gmTitle.Font = Enum.Font.GothamBold
    gmTitle.TextSize = 10.5

    local gmStatusLbl = Instance.new("TextLabel", gameMenuCard)
    gmStatusLbl.Position = UDim2.new(0, 10, 0, 21)
    gmStatusLbl.Size = UDim2.new(1, -20, 0, 13)
    gmStatusLbl.BackgroundTransparency = 1
    gmStatusLbl.Text = "Ketik nama game untuk menampilkan daftar A-Z..."
    gmStatusLbl.TextColor3 = Theme.TextMuted
    gmStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    gmStatusLbl.TextTruncate = Enum.TextTruncate.AtEnd
    gmStatusLbl.Font = Enum.Font.Gotham
    gmStatusLbl.TextSize = 8.8

    local gameSearchBox = Instance.new("TextBox", gameMenuCard)
    gameSearchBox.Position = UDim2.new(0, 10, 0, 36)
    gameSearchBox.Size = UDim2.new(1, -20, 0, 20)
    gameSearchBox.BackgroundColor3 = Theme.BgInput
    gameSearchBox.PlaceholderText = "Cari game (contoh: Violence)..."
    gameSearchBox.Text = ""
    gameSearchBox.TextColor3 = Theme.TextPrimary
    gameSearchBox.PlaceholderColor3 = Theme.TextMuted
    gameSearchBox.TextXAlignment = Enum.TextXAlignment.Left
    gameSearchBox.Font = Enum.Font.GothamMedium
    gameSearchBox.TextSize = 9.5
    gameSearchBox.ClearTextOnFocus = false
    Instance.new("UICorner", gameSearchBox).CornerRadius = UDim.new(0, 5)
    local sbPad = Instance.new("UIPadding", gameSearchBox)
    sbPad.PaddingLeft = UDim.new(0, 7)

    local gameResultContainer = Instance.new("Frame", infoPage)
    gameResultContainer.Size = UDim2.new(1, 0, 0, 128)
    gameResultContainer.BackgroundColor3 = Theme.BgCard
    gameResultContainer.BorderSizePixel = 0
    gameResultContainer.Visible = false
    Instance.new("UICorner", gameResultContainer).CornerRadius = UDim.new(0, 7)
    local resStroke = Instance.new("UIStroke", gameResultContainer)
    resStroke.Color = Theme.Accent
    resStroke.Thickness = 0.8

    local gameResultScroll = Instance.new("ScrollingFrame", gameResultContainer)
    gameResultScroll.Position = UDim2.new(0, 6, 0, 6)
    gameResultScroll.Size = UDim2.new(1, -12, 1, -12)
    gameResultScroll.BackgroundTransparency = 1
    gameResultScroll.BorderSizePixel = 0
    gameResultScroll.ScrollBarThickness = 3
    gameResultScroll.ScrollBarImageColor3 = Theme.Accent
    gameResultScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    gameResultScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    local resListLayout = Instance.new("UIListLayout", gameResultScroll)
    resListLayout.Padding = UDim.new(0, 4)

    local selectedGameEntry = nil

    local function renderGameSearchList()
        for _, child in ipairs(gameResultScroll:GetChildren()) do
            if child:IsA("Frame") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end

        local rawQuery = gameSearchBox.Text or ""
        local query = rawQuery:match("^%s*(.-)%s*$"):lower()

        if query == "" then
            gameResultContainer.Visible = false
            selectedGameEntry = nil
            return
        end

        gameResultContainer.Visible = true

        local matched = {}
        for _, entry in ipairs(GAME_CATALOG) do
            if entry.Name:lower():find(query, 1, true) then
                table.insert(matched, entry)
            end
        end
        table.sort(matched, function(a, b)
            return a.Name:lower() < b.Name:lower()
        end)

        if #matched == 0 then
            local emptyLbl = Instance.new("TextLabel", gameResultScroll)
            emptyLbl.Size = UDim2.new(1, 0, 0, 28)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "Game tidak ditemukan dalam daftar A-Z."
            emptyLbl.TextColor3 = Theme.TextMuted
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 9.2
            return
        end

        local rowHeight = 32
        local totalH = math.clamp((#matched * (rowHeight + 4)) + 10, 44, 148)
        gameResultContainer.Size = UDim2.new(1, 0, 0, totalH)

        for _, entry in ipairs(matched) do
            local isSelected = (selectedGameEntry == entry)

            local row = Instance.new("Frame", gameResultScroll)
            row.Size = UDim2.new(1, -2, 0, rowHeight)
            row.BackgroundColor3 = isSelected and Theme.AccentDark or Theme.BgInput
            row.BorderSizePixel = 0
            Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

            local rowBtn = Instance.new("TextButton", row)
            rowBtn.Position = UDim2.new(0, 8, 0, 0)
            rowBtn.Size = isSelected and UDim2.new(1, -66, 1, 0) or UDim2.new(1, -16, 1, 0)
            rowBtn.BackgroundTransparency = 1
            rowBtn.Text = entry.Name
            rowBtn.TextColor3 = isSelected and Color3.new(1, 1, 1) or Theme.TextPrimary
            rowBtn.TextXAlignment = Enum.TextXAlignment.Left
            rowBtn.Font = isSelected and Enum.Font.GothamBlack or Enum.Font.GothamBold
            rowBtn.TextSize = 10

            rowBtn.MouseButton1Click:Connect(function()
                selectedGameEntry = entry
                gmStatusLbl.TextColor3 = Theme.Accent
                gmStatusLbl.Text = "Dipilih: " .. entry.Name .. " • Klik OK di samping"
                renderGameSearchList()
            end)

            -- Tombol OK muncul otomatis di samping game yang dipilih
            if isSelected then
                local okBtn = Instance.new("TextButton", row)
                okBtn.Position = UDim2.new(1, -54, 0.5, -11)
                okBtn.Size = UDim2.new(0, 46, 0, 22)
                okBtn.BackgroundColor3 = Theme.Success
                okBtn.Text = "OK"
                okBtn.TextColor3 = Color3.fromRGB(10, 16, 20)
                okBtn.Font = Enum.Font.GothamBlack
                okBtn.TextSize = 10
                Instance.new("UICorner", okBtn).CornerRadius = UDim.new(0, 5)

                okBtn.MouseButton1Click:Connect(function()
                    loadGameModule(entry, function(msg, col)
                        gmStatusLbl.TextColor3 = col or Theme.TextPrimary
                        gmStatusLbl.Text = msg
                    end)
                end)
            end
        end
    end

    gameSearchBox:GetPropertyChangedSignal("Text"):Connect(renderGameSearchList)

    closeBtn.MouseButton1Click:Connect(function()
        unloadCurrentGameModule()
        for _, conn in ipairs(globalConnections) do
            if conn and conn.Connected then pcall(function() conn:Disconnect() end) end
        end
        table.clear(globalConnections)
        if screenGui and screenGui.Parent then screenGui:Destroy() end
    end)

    -- Awal masuk tetap pada Tab Player Basic (tanpa deteksi game otomatis)
    selectTab("Player")
end

-- ======================================================
-- TAHAP 1: GERBANG PASSWORD SEBELUM MASUK BASIC HUB
-- ======================================================
local function showPasswordGate()
    local gateGui = Instance.new("ScreenGui")
    gateGui.Name = GATE_GUI_NAME
    gateGui.ResetOnSpawn = false
    gateGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local okParent = pcall(function() gateGui.Parent = CoreGui end)
    if not okParent or not gateGui.Parent then
        gateGui.Parent = player:WaitForChild("PlayerGui")
    end

    local gateFrame = Instance.new("Frame", gateGui)
    gateFrame.Size = UDim2.new(0, 320, 0, 175)
    gateFrame.Position = UDim2.new(0.5, -160, 0.5, -87)
    gateFrame.BackgroundColor3 = Theme.BgMain
    gateFrame.BorderSizePixel = 0
    gateFrame.Active = true
    Instance.new("UICorner", gateFrame).CornerRadius = UDim.new(0, 10)
    local gateStroke = Instance.new("UIStroke", gateFrame)
    gateStroke.Color = Theme.AccentDark
    gateStroke.Thickness = 1.1

    local gateTop = Instance.new("Frame", gateFrame)
    gateTop.Size = UDim2.new(1, 0, 0, 32)
    gateTop.BackgroundColor3 = Theme.BgSidebar
    gateTop.BorderSizePixel = 0
    Instance.new("UICorner", gateTop).CornerRadius = UDim.new(0, 10)
    attachDraggable(gateTop, gateFrame)

    local gateTitle = Instance.new("TextLabel", gateTop)
    gateTitle.Position = UDim2.new(0, 12, 0, 0)
    gateTitle.Size = UDim2.new(1, -44, 1, 0)
    gateTitle.BackgroundTransparency = 1
    gateTitle.Text = "PAPMA KEUH  •  PASSWORD"
    gateTitle.TextColor3 = Theme.Accent
    gateTitle.TextXAlignment = Enum.TextXAlignment.Left
    gateTitle.Font = Enum.Font.GothamBlack
    gateTitle.TextSize = 11

    local gateCloseBtn = Instance.new("TextButton", gateTop)
    gateCloseBtn.Position = UDim2.new(1, -28, 0.5, -10)
    gateCloseBtn.Size = UDim2.new(0, 20, 0, 20)
    gateCloseBtn.BackgroundColor3 = Theme.Danger
    gateCloseBtn.Text = "✕"
    gateCloseBtn.TextColor3 = Color3.new(1, 1, 1)
    gateCloseBtn.Font = Enum.Font.GothamBold
    gateCloseBtn.TextSize = 9.5
    Instance.new("UICorner", gateCloseBtn).CornerRadius = UDim.new(0, 5)
    gateCloseBtn.MouseButton1Click:Connect(function()
        if gateGui and gateGui.Parent then gateGui:Destroy() end
    end)

    local descLbl = Instance.new("TextLabel", gateFrame)
    descLbl.Position = UDim2.new(0, 16, 0, 42)
    descLbl.Size = UDim2.new(1, -32, 0, 16)
    descLbl.BackgroundTransparency = 1
    descLbl.Text = "Masukkan password untuk mengakses Basic Hub:"
    descLbl.TextColor3 = Theme.TextPrimary
    descLbl.TextXAlignment = Enum.TextXAlignment.Left
    descLbl.Font = Enum.Font.GothamMedium
    descLbl.TextSize = 10

    local passBox = Instance.new("TextBox", gateFrame)
    passBox.Position = UDim2.new(0, 16, 0, 64)
    passBox.Size = UDim2.new(1, -32, 0, 32)
    passBox.BackgroundColor3 = Theme.BgInput
    passBox.PlaceholderText = "Masukkan Password..."
    passBox.Text = ""
    passBox.TextColor3 = Theme.TextPrimary
    passBox.PlaceholderColor3 = Theme.TextMuted
    passBox.Font = Enum.Font.GothamBold
    passBox.TextSize = 11
    passBox.ClearTextOnFocus = false
    Instance.new("UICorner", passBox).CornerRadius = UDim.new(0, 6)
    local passStroke = Instance.new("UIStroke", passBox)
    passStroke.Color = Theme.Border
    passStroke.Thickness = 0.9

    local feedbackLbl = Instance.new("TextLabel", gateFrame)
    feedbackLbl.Position = UDim2.new(0, 16, 0, 100)
    feedbackLbl.Size = UDim2.new(1, -32, 0, 15)
    feedbackLbl.BackgroundTransparency = 1
    feedbackLbl.Text = "Status: Menunggu verifikasi password"
    feedbackLbl.TextColor3 = Theme.TextMuted
    feedbackLbl.TextXAlignment = Enum.TextXAlignment.Left
    feedbackLbl.Font = Enum.Font.Gotham
    feedbackLbl.TextSize = 9.2

    local submitBtn = Instance.new("TextButton", gateFrame)
    submitBtn.Position = UDim2.new(0, 16, 0, 124)
    submitBtn.Size = UDim2.new(1, -32, 0, 34)
    submitBtn.BackgroundColor3 = Theme.Accent
    submitBtn.Text = "MASUK"
    submitBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    submitBtn.Font = Enum.Font.GothamBlack
    submitBtn.TextSize = 11
    Instance.new("UICorner", submitBtn).CornerRadius = UDim.new(0, 7)

    local verified = false
    local function verifyPassword()
        if verified then return end
        local entered = (passBox.Text or ""):match("^%s*(.-)%s*$")
        if entered == REQUIRED_PASSWORD then
            verified = true
            feedbackLbl.TextColor3 = Theme.Success
            feedbackLbl.Text = "Password benar! Membuka Basic Hub..."
            passStroke.Color = Theme.Success
            task.delay(0.25, function()
                if gateGui and gateGui.Parent then gateGui:Destroy() end
                openBasicHub()
            end)
        else
            feedbackLbl.TextColor3 = Theme.Danger
            feedbackLbl.Text = "Password salah! Silakan periksa kembali."
            passStroke.Color = Theme.Danger
        end
    end

    submitBtn.MouseButton1Click:Connect(verifyPassword)
    passBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then verifyPassword() end
    end)
end

-- Jalankan Gerbang Password Terlebih Dahulu
showPasswordGate()
