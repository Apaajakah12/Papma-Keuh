--[[
    ==========================================================
    PAPMA KEUH HUB — COLLAPS-PAPMAKEUH.LUA (HP & PC SUPPORT)
1. Password Gate    : Wajib masukkan password (COLLAPS2026)
2. Security Safe    : Anti-Kick, Non-Yielding Remote Guard,
                          Conditional Spoof, Safe Anti-Void
3. Topbar Minimalis : Tinggi 28px, judul "PAPMA KEUH" di tengah
4. Compact Bar      : Minimize ringkas (180x28) + konfirmasi tutup X
5. Kategori Umum    : WalkSpeed, Fly [Custom Keybind + Real-Time GUI],
                          High Infinite Jump + Tinggi Lompatan, Noclip
6. Kategori Player  : Pemain Online + Refresh, Search, Jarak (studs),
                          Avatar 2 Baris, Segitiga (▼) Teleport, HUG & FLING
7. Kategori Game    : Status Mode, Salin ID Place Game, Pencarian A-Z + OK,
                          Jendela GUI Game Terpisah Mandiri untuk Semua Game
8. Kategori Settings: Pengaturan Transparansi GUI (0% - 85%) & Hub
    ==========================================================
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer

-- Status fitur umum (dipakai oleh Security Safe agar tidak aktif sia-sia di lobby/hangar)
local ActiveMovementGuards = {
    Speed = false,
    Jump = false,
    Fly = false,
}

-- ======================================================
-- LAPISAN SECURITY SAFE (AMAN UNTUK INVOKE SERVER HP & PC)
-- ======================================================
local function installClientSecuritySafe()
    pcall(function()
        if getgenv and getgenv()._PK_SecuritySafeInstalled then
            return
        end
        if getgenv then
            getgenv()._PK_SecuritySafeInstalled = true
        end

        local blockedRemoteKeywords = {
            "anticheat", "anti_cheat", "anti-cheat", "exploitlog",
            "cheatdetect", "violation", "banplayer", "kickplayer"
        }

        local function isSecurityReportRemote(remoteName)
            if type(remoteName) ~= "string" then return false end
            local lower = remoteName:lower()
            for _, kw in ipairs(blockedRemoteKeywords) do
                if lower:find(kw, 1, true) then
                    return true
                end
            end
            return false
        end

        if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                if not checkcaller() and typeof(self) == "Instance" then
                    local method = getnamecallmethod()
                    if self == player and (method == "Kick" or method == "kick") then
                        return nil
                    end
                    if method == "FireServer" and isSecurityReportRemote(self.Name) then
                        return nil
                    end
                end
                return oldNamecall(self, ...)
            end)

            local oldIndex
            oldIndex = hookmetamethod(game, "__index", function(self, key)
                if not checkcaller() and (ActiveMovementGuards.Speed or ActiveMovementGuards.Jump) then
                    if typeof(self) == "Instance" and self:IsA("Humanoid") then
                        local char = player.Character
                        if char and self:IsDescendantOf(char) then
                            if key == "WalkSpeed" and ActiveMovementGuards.Speed then
                                return 16
                            elseif key == "JumpPower" and ActiveMovementGuards.Jump then
                                return 50
                            elseif key == "JumpHeight" and ActiveMovementGuards.Jump then
                                return 7.2
                            end
                        end
                    end
                end
                return oldIndex(self, key)
            end)
        end

        if type(hookfunction) == "function" and type(player.Kick) == "function" then
            local oldKick
            oldKick = hookfunction(player.Kick, function(self, ...)
                if self == player then
                    return nil
                end
                return oldKick(self, ...)
            end)
        end
    end)
end

installClientSecuritySafe()

-- Konfigurasi Password & Repositori
local REQUIRED_PASSWORD = "COLLAPS2026"
local REPO_BASE_URL = "https://raw.githubusercontent.com/Apaajakah12/Papma-Keuh/refs/heads/main/"

local GATE_GUI_NAME = "PapmaKeuhPasswordGate"
local HUB_GUI_NAME  = "PapmaKeuhModern"
local GAME_GUI_NAME = "PK_DedicatedGameGui"

local EXPANDED_SIZE  = UDim2.new(0, 510, 0, 340)
local MINIMIZED_SIZE = UDim2.new(0, 180, 0, 28)

local function destroyGuiByName(name)
    pcall(function()
        if type(gethui) == "function" then
            local h = gethui()
            if h and h:FindFirstChild(name) then h[name]:Destroy() end
        end
    end)
    pcall(function()
        if CoreGui:FindFirstChild(name) then CoreGui[name]:Destroy() end
    end)
    pcall(function()
        local pGui = player:FindFirstChild("PlayerGui")
        if pGui and pGui:FindFirstChild(name) then pGui[name]:Destroy() end
    end)
end

destroyGuiByName(GATE_GUI_NAME)
destroyGuiByName(HUB_GUI_NAME)
destroyGuiByName(GAME_GUI_NAME)

-- ======================================================
-- KATALOG GAME (OTOMATIS DIURUTKAN A - Z)
-- ======================================================
local GAME_CATALOG = {
    {
        Name = "Violence Project",
        File = "games/ViolenceProject.lua",
    },
    {
        Name = "Duel Catur",
        Aliases = { "89083628291452", "10773277140", "Chess" },
        File = "games/DuelCatur.lua",
    },
    {
        Name = "Dropzone Battle Royale",
        Aliases = { "Kobalt", "97410220632721", "116409709288055" },
        File = "games/DropzoneBattleRoyale.lua",
    },
    {
        Name = "Pixel Zombie Shooter",
        Aliases = { "133429828096108", "134888121143501" },
        File = "games/PixelZombieShooter.lua",
    },
    {
        Name = "Wings Fight",
        Aliases = { "Pertarungan Sayap", "88661816960259" },
        File = "games/WingsFight.lua",
    },
}

table.sort(GAME_CATALOG, function(a, b)
    return a.Name:lower() < b.Name:lower()
end)

-- ======================================================
-- PALET WARNA & UTILITAS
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
    FlingAccent = Color3.fromRGB(185, 65, 230),

    -- Alias kompatibilitas untuk semua modul game
    Bg          = Color3.fromRGB(13, 17, 23),
    Sidebar     = Color3.fromRGB(17, 22, 30),
    Header      = Color3.fromRGB(17, 22, 30),
    Card        = Color3.fromRGB(22, 28, 38),
    Text        = Color3.fromRGB(240, 244, 250),
    SubText     = Color3.fromRGB(145, 160, 180),
}

local SHORT_KEY_NAMES = {
    LeftControl = "LCtrl",
    RightControl = "RCtrl",
    LeftShift = "LShift",
    RightShift = "RShift",
    LeftAlt = "LAlt",
    RightAlt = "RAlt",
    Backquote = "`",
    Minus = "-",
    Equals = "=",
    LeftBracket = "[",
    RightBracket = "]",
    BackSlash = "\\",
    Semicolon = ";",
    Quote = "'",
    Comma = ",",
    Period = ".",
    Slash = "/",
    Return = "Enter",
    Backspace = "Bksp",
    CapsLock = "Caps",
}

local function formatKeyCodeLabel(keyCode)
    if typeof(keyCode) ~= "EnumItem" then
        return "F"
    end
    local raw = keyCode.Name
    if SHORT_KEY_NAMES[raw] then
        return SHORT_KEY_NAMES[raw]
    end
    if raw:sub(1, 6) == "Keypad" then
        return "Num" .. raw:sub(7)
    end
    return raw
end

local function makeDraggable(handle, target)
    local dragging, dragInput, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

local function copyToClipboard(textStr)
    local str = tostring(textStr or "")
    local copied = false
    pcall(function()
        if type(setclipboard) == "function" then
            setclipboard(str)
            copied = true
        elseif type(toclipboard) == "function" then
            toclipboard(str)
            copied = true
        elseif type(syn) == "table" and type(syn.write_clipboard) == "function" then
            syn.write_clipboard(str)
            copied = true
        elseif type(Clipboard) == "table" and type(Clipboard.set) == "function" then
            Clipboard.set(str)
            copied = true
        end
    end)
    return copied
end

-- ======================================================
-- FASE 2: ANTARMUKA UTAMA HUB
-- ======================================================
local function launchGeneralHub()
    destroyGuiByName(HUB_GUI_NAME)
    destroyGuiByName(GAME_GUI_NAME)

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

    local cachedMobileFireBtn = nil

    local function findMobileFireButton()
        if cachedMobileFireBtn and cachedMobileFireBtn.Parent and cachedMobileFireBtn.Visible then
            return cachedMobileFireBtn
        end
        cachedMobileFireBtn = nil

        local pGui = player:FindFirstChild("PlayerGui")
        if not pGui then return nil end

        local fireLabels = { ["api"] = true, ["fire"] = true, ["shoot"] = true, ["tembak"] = true }
        for _, inst in ipairs(pGui:GetDescendants()) do
            if inst:IsA("GuiButton") and inst.Visible and inst.AbsoluteSize.X > 20 then
                local nLower = inst.Name:lower()
                if nLower:find("fire", 1, true) or nLower:find("shoot", 1, true) then
                    cachedMobileFireBtn = inst
                    return inst
                end
                for _, child in ipairs(inst:GetDescendants()) do
                    if child:IsA("TextLabel") then
                        local txt = (child.Text or ""):match("^%s*(.-)%s*$"):lower()
                        if fireLabels[txt] then
                            cachedMobileFireBtn = inst
                            return inst
                        end
                    end
                end
                if inst:IsA("TextButton") then
                    local txt = (inst.Text or ""):match("^%s*(.-)%s*$"):lower()
                    if fireLabels[txt] then
                        cachedMobileFireBtn = inst
                        return inst
                    end
                end
            end
        end
        return nil
    end

    function Utils.SendClick()
        local mobileBtn = findMobileFireButton()
        if mobileBtn then
            if type(firesignal) == "function" then
                pcall(firesignal, mobileBtn.MouseButton1Down)
                pcall(firesignal, mobileBtn.Activated)
                task.delay(0.06, function()
                    if mobileBtn and mobileBtn.Parent then
                        pcall(firesignal, mobileBtn.MouseButton1Up)
                    end
                end)
            end

            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                local guiService = game:GetService("GuiService")
                local sg = mobileBtn:FindFirstAncestorOfClass("ScreenGui")
                local inset = (sg and not sg.IgnoreGuiInset) and guiService:GetGuiInset() or Vector2.zero
                local cx = mobileBtn.AbsolutePosition.X + (mobileBtn.AbsoluteSize.X * 0.5) + inset.X
                local cy = mobileBtn.AbsolutePosition.Y + (mobileBtn.AbsoluteSize.Y * 0.5) + inset.Y

                vim:SendTouchEvent(9, 0, cx, cy)
                task.delay(0.06, function()
                    pcall(function() vim:SendTouchEvent(9, 2, cx, cy) end)
                end)
            end)
            return
        end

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

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = HUB_GUI_NAME
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local okParent = pcall(function() screenGui.Parent = CoreGui end)
    if not okParent or not screenGui.Parent then
        screenGui.Parent = player:WaitForChild("PlayerGui")
    end

    local mainFrame = Instance.new("Frame", screenGui)
    mainFrame.Size = EXPANDED_SIZE
    mainFrame.Position = UDim2.new(0.5, -255, 0.5, -170)
    mainFrame.BackgroundColor3 = Theme.BgMain
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 9)
    local mainStroke = Instance.new("UIStroke", mainFrame)
    mainStroke.Color = Theme.Border
    mainStroke.Thickness = 1

    -- ======================================================
    -- SISTEM PENGATURAN TRANSPARANSI GUI (ANTI-BUG)
    -- ======================================================
    local guiTransparencyPct = 0
    local baseBgTrans = setmetatable({}, { __mode = "k" })
    local baseStrokeTrans = setmetatable({}, { __mode = "k" })
    local activeGameFrameRef = nil

    local function syncObjectTransparency(inst)
        if not inst or not inst.Parent then return end
        local alpha = math.clamp(guiTransparencyPct / 100, 0, 0.85)
        if inst:IsA("GuiObject") then
            if baseBgTrans[inst] == nil then
                baseBgTrans[inst] = inst.BackgroundTransparency
            end
            local baseVal = baseBgTrans[inst]
            if baseVal < 1 then
                inst.BackgroundTransparency = baseVal + (1 - baseVal) * alpha
            end
        elseif inst:IsA("UIStroke") then
            if baseStrokeTrans[inst] == nil then
                baseStrokeTrans[inst] = inst.Transparency
            end
            local baseVal = baseStrokeTrans[inst]
            if baseVal < 1 then
                inst.Transparency = baseVal + (1 - baseVal) * (alpha * 0.85)
            end
        end
    end

    local function setGuiTransparencyPercent(pct)
        guiTransparencyPct = math.clamp(pct or 0, 0, 85)
        syncObjectTransparency(mainFrame)
        for _, desc in ipairs(mainFrame:GetDescendants()) do
            syncObjectTransparency(desc)
        end
        if activeGameFrameRef and activeGameFrameRef.Parent then
            syncObjectTransparency(activeGameFrameRef)
            for _, desc in ipairs(activeGameFrameRef:GetDescendants()) do
                syncObjectTransparency(desc)
            end
        end
    end

    mainFrame.DescendantAdded:Connect(function(desc)
        task.defer(function()
            if desc and desc.Parent then
                syncObjectTransparency(desc)
            end
        end)
    end)

    -- Topbar Minimalis (Tinggi 28px, Judul "PAPMA KEUH" di Tengah, Minimize -, Close X)
    local topBar = Instance.new("Frame", mainFrame)
    topBar.Size = UDim2.new(1, 0, 0, 28)
    topBar.BackgroundColor3 = Theme.BgSidebar
    topBar.BorderSizePixel = 0
    Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 9)
    makeDraggable(topBar, mainFrame)

    local topDivider = Instance.new("Frame", topBar)
    topDivider.Position = UDim2.new(0, 0, 1, -1)
    topDivider.Size = UDim2.new(1, 0, 0, 1)
    topDivider.BackgroundColor3 = Theme.Border
    topDivider.BorderSizePixel = 0

    local brandLbl = Instance.new("TextLabel", topBar)
    brandLbl.Position = UDim2.new(0, 0, 0, 0)
    brandLbl.Size = UDim2.new(1, 0, 1, 0)
    brandLbl.BackgroundTransparency = 1
    brandLbl.Text = "PAPMA KEUH"
    brandLbl.TextColor3 = Theme.TextPrimary
    brandLbl.TextXAlignment = Enum.TextXAlignment.Center
    brandLbl.Font = Enum.Font.GothamBlack
    brandLbl.TextSize = 11

    local minBtn = Instance.new("TextButton", topBar)
    minBtn.Position = UDim2.new(1, -50, 0.5, -9)
    minBtn.Size = UDim2.new(0, 20, 0, 18)
    minBtn.BackgroundColor3 = Theme.BgInput
    minBtn.Text = "-"
    minBtn.TextColor3 = Theme.TextPrimary
    minBtn.Font = Enum.Font.GothamBold
    minBtn.TextSize = 11
    Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 4)

    local closeBtn = Instance.new("TextButton", topBar)
    closeBtn.Position = UDim2.new(1, -26, 0.5, -9)
    closeBtn.Size = UDim2.new(0, 20, 0, 18)
    closeBtn.BackgroundColor3 = Theme.Danger
    closeBtn.Text = "X"
    closeBtn.TextColor3 = Color3.new(1, 1, 1)
    closeBtn.Font = Enum.Font.GothamBlack
    closeBtn.TextSize = 9.5
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

    local bodyFrame = Instance.new("Frame", mainFrame)
    bodyFrame.Position = UDim2.new(0, 0, 0, 30)
    bodyFrame.Size = UDim2.new(1, 0, 1, -30)
    bodyFrame.BackgroundTransparency = 1

    local isMinimized = false
    local function setMinimizedState(minimized)
        isMinimized = minimized
        bodyFrame.Visible = not isMinimized
        topDivider.Visible = not isMinimized
        mainFrame.Size = isMinimized and MINIMIZED_SIZE or EXPANDED_SIZE
        minBtn.Text = isMinimized and "+" or "-"
        if isMinimized then
            brandLbl.Position = UDim2.new(0, 6, 0, 0)
            brandLbl.Size = UDim2.new(1, -60, 1, 0)
        else
            brandLbl.Position = UDim2.new(0, 0, 0, 0)
            brandLbl.Size = UDim2.new(1, 0, 1, 0)
        end
    end

    minBtn.MouseButton1Click:Connect(function()
        setMinimizedState(not isMinimized)
    end)

    -- Sidebar
    local sidebar = Instance.new("Frame", bodyFrame)
    sidebar.Position = UDim2.new(0, 8, 0, 6)
    sidebar.Size = UDim2.new(0, 116, 1, -12)
    sidebar.BackgroundColor3 = Theme.BgSidebar
    sidebar.BorderSizePixel = 0
    Instance.new("UICorner", sidebar).CornerRadius = UDim.new(0, 8)
    local sideStroke = Instance.new("UIStroke", sidebar)
    sideStroke.Color = Theme.Border
    sideStroke.Thickness = 0.8

    local sideBtnHolder = Instance.new("Frame", sidebar)
    sideBtnHolder.Position = UDim2.new(0, 6, 0, 7)
    sideBtnHolder.Size = UDim2.new(1, -12, 1, -42)
    sideBtnHolder.BackgroundTransparency = 1

    local sideList = Instance.new("UIListLayout", sideBtnHolder)
    sideList.Padding = UDim.new(0, 5)
    sideList.SortOrder = Enum.SortOrder.LayoutOrder

    local flyKeyCode = Enum.KeyCode.F
    local isBindingFlyKey = false

    local keyHintLbl = Instance.new("TextLabel", sidebar)
    keyHintLbl.Position = UDim2.new(0, 6, 1, -30)
    keyHintLbl.Size = UDim2.new(1, -12, 0, 24)
    keyHintLbl.BackgroundTransparency = 1
    keyHintLbl.Text = "[RShift] Hide/Show\n[" .. formatKeyCodeLabel(flyKeyCode) .. "] Stealth Fly"
    keyHintLbl.TextColor3 = Theme.TextMuted
    keyHintLbl.Font = Enum.Font.Gotham
    keyHintLbl.TextSize = 8.5

    local contentHolder = Instance.new("Frame", bodyFrame)
    contentHolder.Position = UDim2.new(0, 130, 0, 6)
    contentHolder.Size = UDim2.new(1, -138, 1, -12)
    contentHolder.BackgroundTransparency = 1

    -- ======================================================
    -- SISTEM TAB & KOMPONEN UI
    -- ======================================================
    local tabs = {}
    local activeTabName = nil
    local globalConnections = {}
    local moduleConnections = {}
    local moduleCleanups = {}
    local activeGameGui = nil
    local customFlyToggleFn = nil

    local function trackGlobalConn(conn)
        if conn then table.insert(globalConnections, conn) end
        return conn
    end

    local function selectTab(name)
        activeTabName = name
        for tName, tData in pairs(tabs) do
            local isSelected = (tName == name)
            tData.Page.Visible = isSelected
            tData.Button.BackgroundColor3 = isSelected and Theme.BgInput or Theme.BgCard
            tData.Button.TextColor3 = isSelected and Theme.TextPrimary or Theme.TextMuted
            tData.Indicator.Visible = isSelected
            syncObjectTransparency(tData.Button)
            syncObjectTransparency(tData.Indicator)
        end
    end

    local function createTabInternal(name, icon, order)
        if tabs[name] then
            return tabs[name].Page
        end

        local btn = Instance.new("TextButton", sideBtnHolder)
        btn.Size = UDim2.new(1, 0, 0, 27)
        btn.BackgroundColor3 = Theme.BgCard
        btn.Text = string.format("   %s  %s", icon or "•", name)
        btn.TextColor3 = Theme.TextMuted
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 10
        btn.LayoutOrder = order or 10
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        local indicator = Instance.new("Frame", btn)
        indicator.Position = UDim2.new(0, 0, 0.18, 0)
        indicator.Size = UDim2.new(0, 3, 0.64, 0)
        indicator.BackgroundColor3 = Theme.Accent
        indicator.BorderSizePixel = 0
        indicator.Visible = false
        Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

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
        pad.PaddingTop = UDim.new(0, 2)
        pad.PaddingLeft = UDim.new(0, 2)
        pad.PaddingRight = UDim.new(0, 5)
        pad.PaddingBottom = UDim.new(0, 6)

        tabs[name] = { Button = btn, Page = page, Indicator = indicator }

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
        lbl.Size = UDim2.new(1, 0, 0, 16)
        lbl.BackgroundTransparency = 1
        lbl.Text = " " .. text:upper()
        lbl.TextColor3 = Theme.Accent
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Font = Enum.Font.GothamBlack
        lbl.TextSize = 9.2
        return lbl
    end

    local function AddInfoBanner(page, text, borderColor, textColor)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 32)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = borderColor or Theme.Border
        st.Thickness = 0.9

        local lbl = Instance.new("TextLabel", card)
        lbl.Position = UDim2.new(0, 9, 0, 2)
        lbl.Size = UDim2.new(1, -18, 1, -4)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = textColor or Theme.TextMuted
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextWrapped = true
        lbl.Font = Enum.Font.GothamMedium
        lbl.TextSize = 9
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
        tLbl.Size = UDim2.new(1, -58, 0, 14)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextColor3 = Theme.TextPrimary
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 10.2

        local dLbl = Instance.new("TextLabel", card)
        dLbl.Position = UDim2.new(0, 10, 0, 20)
        dLbl.Size = UDim2.new(1, -58, 0, 13)
        dLbl.BackgroundTransparency = 1
        dLbl.Text = desc or ""
        dLbl.TextColor3 = Theme.TextMuted
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextTruncate = Enum.TextTruncate.AtEnd
        dLbl.Font = Enum.Font.Gotham
        dLbl.TextSize = 8.8

        local switchTrack = Instance.new("TextButton", card)
        switchTrack.Position = UDim2.new(1, -44, 0.5, -9)
        switchTrack.Size = UDim2.new(0, 34, 0, 18)
        switchTrack.BackgroundColor3 = state and Theme.Accent or Theme.BgInput
        switchTrack.Text = ""
        Instance.new("UICorner", switchTrack).CornerRadius = UDim.new(1, 0)

        local knob = Instance.new("Frame", switchTrack)
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knob.BorderSizePixel = 0
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

        local function setState(newVal, silent)
            state = (newVal == true)
            switchTrack.BackgroundColor3 = state and Theme.Accent or Theme.BgInput
            knob.Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
            if not silent and callback then
                task.spawn(callback, state)
            end
        end

        switchTrack.MouseButton1Click:Connect(function()
            setState(not state, false)
        end)

        return {
            Set = setState,
            Get = function() return state end
        }, card, dLbl
    end

    local function AddSlider(page, title, minVal, maxVal, defaultVal, suffix, callback)
        local curVal = math.clamp(defaultVal or minVal, minVal, maxVal)
        local card = Instance.new("Frame", page)
        card.Size = UDim2.new(1, 0, 0, 42)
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
        tLbl.TextSize = 10

        local vLbl = Instance.new("TextLabel", card)
        vLbl.Position = UDim2.new(1, -80, 0, 5)
        vLbl.Size = UDim2.new(0, 70, 0, 14)
        vLbl.BackgroundTransparency = 1
        vLbl.Text = string.format("%s %s", tostring(curVal), suffix or "")
        vLbl.TextColor3 = Theme.Accent
        vLbl.TextXAlignment = Enum.TextXAlignment.Right
        vLbl.Font = Enum.Font.GothamBlack
        vLbl.TextSize = 9.8

        local track = Instance.new("Frame", card)
        track.Position = UDim2.new(0, 10, 0, 26)
        track.Size = UDim2.new(1, -20, 0, 6)
        track.BackgroundColor3 = Theme.BgInput
        track.BorderSizePixel = 0
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

        local initAlpha = (curVal - minVal) / math.max(1, maxVal - minVal)
        local fill = Instance.new("Frame", track)
        fill.Size = UDim2.new(initAlpha, 0, 1, 0)
        fill.BackgroundColor3 = Theme.Accent
        fill.BorderSizePixel = 0
        Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

        local thumb = Instance.new("Frame", fill)
        thumb.Position = UDim2.new(1, -5, 0.5, -5)
        thumb.Size = UDim2.new(0, 10, 0, 10)
        thumb.BackgroundColor3 = Color3.new(1, 1, 1)
        thumb.BorderSizePixel = 0
        Instance.new("UICorner", thumb).CornerRadius = UDim.new(1, 0)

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
        card.Size = UDim2.new(1, 0, 0, 36)
        card.BackgroundColor3 = Theme.BgCard
        card.BorderSizePixel = 0
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 7)
        local st = Instance.new("UIStroke", card)
        st.Color = Theme.Border
        st.Thickness = 0.8

        local tLbl = Instance.new("TextLabel", card)
        tLbl.Position = UDim2.new(0, 10, 0, 4)
        tLbl.Size = UDim2.new(1, -84, 0, 14)
        tLbl.BackgroundTransparency = 1
        tLbl.Text = title
        tLbl.TextColor3 = Theme.TextPrimary
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 10.2

        local dLbl = Instance.new("TextLabel", card)
        dLbl.Position = UDim2.new(0, 10, 0, 19)
        dLbl.Size = UDim2.new(1, -84, 0, 13)
        dLbl.BackgroundTransparency = 1
        dLbl.Text = desc or ""
        dLbl.TextColor3 = Theme.TextMuted
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextTruncate = Enum.TextTruncate.AtEnd
        dLbl.Font = Enum.Font.Gotham
        dLbl.TextSize = 8.8

        local btn = Instance.new("TextButton", card)
        btn.Position = UDim2.new(1, -72, 0.5, -10)
        btn.Size = UDim2.new(0, 62, 0, 20)
        btn.BackgroundColor3 = btnColor or Theme.Accent
        btn.Text = btnText or "RUN"
        btn.TextColor3 = Color3.new(1, 1, 1)
        btn.Font = Enum.Font.GothamBlack
        btn.TextSize = 8.8
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 5)

        btn.MouseButton1Click:Connect(function()
            if callback then task.spawn(callback) end
        end)

        return btn, dLbl, card
    end

    local function AddButtonCompat(page, title, desc, callback)
        return AddActionButton(page, title, desc, "RUN", Theme.AccentDark, callback)
    end

    -- ======================================================
    -- TAB 1: UMUM (GERAK UNIVERSAL HP & PC + CUSTOM FLY KEYBIND)
    -- ======================================================
    local umumPage = createTabInternal("Umum", "🌐", 1)
    local generalElements = {}
    local generalSpeedEnabled = false
    local generalWalkSpeed = 24
    local generalFlyEnabled = false
    local generalFlySpeed = 48
    local generalFlyConn = nil
    local generalInfJump = false
    local generalJumpPower = 95
    local generalNoclip = false

    local flyToggleCtrl = nil
    local flyBindBtnRef = nil
    local flyBindStrokeRef = nil
    local flyDescLblRef = nil

    local lastGroundedCFrame = nil
    local lastTrackedAirCFrame = nil
    local lastAirJumpTime = 0
    local jumpBoostFramesLeft = 0
    local activeJumpLiftVelocity = 95
    local lastLegitTeleportTime = 0
    local hugTargetPlayer = nil
    local flingTargetPlayer = nil

    function Utils.NotifySafeTeleport(targetCFrame)
        lastLegitTeleportTime = os.clock()
        if typeof(targetCFrame) == "CFrame" then
            lastTrackedAirCFrame = targetCFrame
        end
    end

    local function registerGeneralElement(inst)
        if inst then table.insert(generalElements, inst) end
        return inst
    end

    local function updateFlyBindVisuals()
        local keyName = formatKeyCodeLabel(flyKeyCode)
        keyHintLbl.Text = "[RShift] Hide/Show\n[" .. keyName .. "] Stealth Fly"

        if flyBindBtnRef and flyBindBtnRef.Parent then
            if isBindingFlyKey then
                flyBindBtnRef.Text = "[ ... ]"
                flyBindBtnRef.Size = UDim2.new(0, 48, 0, 15)
                flyBindBtnRef.BackgroundColor3 = Theme.AccentDark
                flyBindBtnRef.TextColor3 = Theme.Warning
                if flyBindStrokeRef then flyBindStrokeRef.Color = Theme.Warning end
            else
                local labelStr = "[" .. keyName .. "]"
                local btnW = math.clamp((#labelStr * 6) + 12, 30, 74)
                flyBindBtnRef.Text = labelStr
                flyBindBtnRef.Size = UDim2.new(0, btnW, 0, 15)
                flyBindBtnRef.BackgroundColor3 = Theme.BgInput
                flyBindBtnRef.TextColor3 = Theme.Accent
                if flyBindStrokeRef then flyBindStrokeRef.Color = Theme.AccentDark end
            end
        end

        if flyDescLblRef and flyDescLblRef.Parent then
            if isBindingFlyKey then
                flyDescLblRef.Text = "Tekan tombol keyboard untuk shortcut baru (ESC = Batal)..."
                flyDescLblRef.TextColor3 = Theme.Warning
            else
                flyDescLblRef.Text = "Terbang mode universal • Klik [" .. keyName .. "] untuk ganti tombol"
                flyDescLblRef.TextColor3 = Theme.TextMuted
            end
        end
    end

    local function stopGeneralFly()
        generalFlyEnabled = false
        ActiveMovementGuards.Fly = false
        if generalFlyConn then generalFlyConn:Disconnect(); generalFlyConn = nil end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end

        -- Sinkronkan tombol GUI secara real-time menjadi OFF
        if flyToggleCtrl and flyToggleCtrl.Get() ~= false then
            flyToggleCtrl.Set(false, true)
        end
    end

    local function startGeneralFly()
        if generalFlyConn then generalFlyConn:Disconnect(); generalFlyConn = nil end
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not root or not hum or hum.Health <= 0 then
            stopGeneralFly()
            return
        end

        generalFlyEnabled = true
        ActiveMovementGuards.Fly = true
        hum.PlatformStand = true

        -- Sinkronkan tombol GUI secara real-time menjadi ON
        if flyToggleCtrl and flyToggleCtrl.Get() ~= true then
            flyToggleCtrl.Set(true, true)
        end

        generalFlyConn = RunService.RenderStepped:Connect(function(dt)
            if not generalFlyEnabled or not root or not root.Parent or hum.Health <= 0 then
                stopGeneralFly()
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
                root.CFrame += dir.Unit * generalFlySpeed * dt
            end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            lastTrackedAirCFrame = root.CFrame
        end)
    end

    local function disableActiveGeneralMovements()
        if generalSpeedEnabled then
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = 16 end
        end
        if generalNoclip and player.Character then
            for _, p in ipairs(player.Character:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = true end
            end
        end
        generalSpeedEnabled = false
        ActiveMovementGuards.Speed = false
        generalInfJump = false
        ActiveMovementGuards.Jump = false
        jumpBoostFramesLeft = 0
        generalNoclip = false
        stopGeneralFly()
    end

    local function buildGeneralUmumUI()
        for _, inst in ipairs(generalElements) do
            if inst and inst.Parent then inst:Destroy() end
        end
        table.clear(generalElements)
        flyToggleCtrl = nil
        flyBindBtnRef = nil
        flyBindStrokeRef = nil
        flyDescLblRef = nil
        isBindingFlyKey = false

        local bannerCard = AddInfoBanner(umumPage, "Fitur Umum Aktif • Buka kategori menu Game untuk memilih game.", Theme.AccentDark, Theme.Accent)
        registerGeneralElement(bannerCard)

        registerGeneralElement(AddSectionHeader(umumPage, "Gerak Dasar"))

        local _, speedCard = AddToggle(umumPage, "WalkSpeed", "Kecepatan jalan standar", false, function(s)
            generalSpeedEnabled = s
            ActiveMovementGuards.Speed = s
            local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.WalkSpeed = s and generalWalkSpeed or 16 end
        end)
        registerGeneralElement(speedCard)

        registerGeneralElement(AddSlider(umumPage, "Kecepatan Jalan", 16, 60, 24, "WS", function(v)
            generalWalkSpeed = v
            if generalSpeedEnabled then
                local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
                if hum then hum.WalkSpeed = generalWalkSpeed end
            end
        end))

        local fCtrl, flyCard, fDescLbl = AddToggle(
            umumPage,
            "Fly",
            "Terbang mode universal • Klik [" .. formatKeyCodeLabel(flyKeyCode) .. "] untuk ganti tombol",
            generalFlyEnabled,
            function(s)
                if s then startGeneralFly() else stopGeneralFly() end
            end
        )
        flyToggleCtrl = fCtrl
        flyDescLblRef = fDescLbl
        registerGeneralElement(flyCard)

        -- Tombol [F] Interaktif di sebelah tulisan "Fly" untuk mengubah shortcut
        local flyBindBtn = Instance.new("TextButton", flyCard)
        flyBindBtn.Position = UDim2.new(0, 32, 0, 4)
        flyBindBtn.Size = UDim2.new(0, 32, 0, 15)
        flyBindBtn.BackgroundColor3 = Theme.BgInput
        flyBindBtn.Text = "[" .. formatKeyCodeLabel(flyKeyCode) .. "]"
        flyBindBtn.TextColor3 = Theme.Accent
        flyBindBtn.Font = Enum.Font.GothamBlack
        flyBindBtn.TextSize = 9
        flyBindBtn.ZIndex = 3
        Instance.new("UICorner", flyBindBtn).CornerRadius = UDim.new(0, 4)

        local fbStroke = Instance.new("UIStroke", flyBindBtn)
        fbStroke.Color = Theme.AccentDark
        fbStroke.Thickness = 0.9

        flyBindBtnRef = flyBindBtn
        flyBindStrokeRef = fbStroke
        updateFlyBindVisuals()

        flyBindBtn.MouseButton1Click:Connect(function()
            isBindingFlyKey = not isBindingFlyKey
            updateFlyBindVisuals()
        end)

        registerGeneralElement(AddSlider(umumPage, "Kecepatan Terbang", 16, 120, 48, "SPD", function(v)
            generalFlySpeed = v
        end))

        local _, jumpCard = AddToggle(umumPage, "Infinite Jump", "Lompatan tinggi responsif + Bypass Keamanan", false, function(s)
            generalInfJump = s
            ActiveMovementGuards.Jump = s
            jumpBoostFramesLeft = 0
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if s and root then
                lastTrackedAirCFrame = root.CFrame
            end
        end)
        registerGeneralElement(jumpCard)

        registerGeneralElement(AddSlider(umumPage, "Tinggi Lompatan", 50, 160, 95, "JP", function(v)
            generalJumpPower = v
        end))

        local _, noclipCard = AddToggle(umumPage, "Noclip", "Tembus tembok sederhana", false, function(s)
            generalNoclip = s
            if not s and player.Character then
                for _, p in ipairs(player.Character:GetDescendants()) do
                    if p:IsA("BasePart") then p.CanCollide = true end
                end
            end
        end)
        registerGeneralElement(noclipCard)
    end

    local function clearGeneralUmumElements()
        isBindingFlyKey = false
        disableActiveGeneralMovements()
        for _, inst in ipairs(generalElements) do
            if inst and inst.Parent then inst:Destroy() end
        end
        table.clear(generalElements)
        flyToggleCtrl = nil
        flyBindBtnRef = nil
        flyBindStrokeRef = nil
        flyDescLblRef = nil
    end

    buildGeneralUmumUI()

    -- ======================================================
    -- HIGH INFINITE JUMP (3-FRAME IMPULSE + SECURITY BYPASS)
    -- ======================================================
    local function triggerHighAirJump()
        if not generalInfJump or generalFlyEnabled or hugTargetPlayer ~= nil or flingTargetPlayer ~= nil then
            return
        end

        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then
            return
        end

        local now = os.clock()
        if (now - lastAirJumpTime) < 0.06 then
            return
        end
        lastAirJumpTime = now

        if hum.Sit then
            hum.Sit = false
        end

        if hum.FloorMaterial ~= Enum.Material.Air then
            lastGroundedCFrame = root.CFrame
        end

        activeJumpLiftVelocity = math.clamp(generalJumpPower, 50, 160)
        jumpBoostFramesLeft = 3

        local curVel = root.AssemblyLinearVelocity
        root.AssemblyLinearVelocity = Vector3.new(curVel.X, activeJumpLiftVelocity, curVel.Z)
        lastTrackedAirCFrame = root.CFrame
    end

    trackGlobalConn(UserInputService.JumpRequest:Connect(triggerHighAirJump))

    trackGlobalConn(RunService.Heartbeat:Connect(function()
        if not generalInfJump and not generalFlyEnabled and hugTargetPlayer == nil and flingTargetPlayer == nil then
            lastTrackedAirCFrame = nil
            jumpBoostFramesLeft = 0
            return
        end

        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not hum or not root or hum.Health <= 0 then
            lastTrackedAirCFrame = nil
            jumpBoostFramesLeft = 0
            return
        end

        if jumpBoostFramesLeft > 0 and generalInfJump and not generalFlyEnabled and hugTargetPlayer == nil and flingTargetPlayer == nil then
            jumpBoostFramesLeft -= 1
            local curVel = root.AssemblyLinearVelocity
            if curVel.Y < activeJumpLiftVelocity then
                root.AssemblyLinearVelocity = Vector3.new(curVel.X, activeJumpLiftVelocity, curVel.Z)
            end
            lastTrackedAirCFrame = root.CFrame
        end

        if hum.FloorMaterial ~= Enum.Material.Air and root.AssemblyLinearVelocity.Magnitude < 95 then
            lastGroundedCFrame = root.CFrame
        end

        if generalInfJump and not generalFlyEnabled and hugTargetPlayer == nil and flingTargetPlayer == nil then
            local voidY = (workspace.FallenPartsDestroyHeight or -500) + 15
            if root.Position.Y < voidY and lastGroundedCFrame then
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
                root.CFrame = lastGroundedCFrame * CFrame.new(0, 4, 0)
                lastTrackedAirCFrame = root.CFrame
                return
            end

            local now = os.clock()
            local isRecentTeleport = (now - lastLegitTeleportTime) < 0.65
            local isRecentJumpPulse = (now - lastAirJumpTime) < 0.20

            if not isRecentTeleport and not isRecentJumpPulse and lastTrackedAirCFrame then
                local deltaPos = (root.Position - lastTrackedAirCFrame.Position).Magnitude
                local isFallingDownward = (root.Position.Y < lastTrackedAirCFrame.Position.Y - 4)
                    and (root.AssemblyLinearVelocity.Y < -25)

                if deltaPos > 24 and not isFallingDownward and root.AssemblyLinearVelocity.Magnitude < 90 then
                    local rotOnly = root.CFrame - root.CFrame.Position
                    root.AssemblyLinearVelocity = Vector3.new(0, 4, 0)
                    root.AssemblyAngularVelocity = Vector3.zero
                    root.CFrame = CFrame.new(lastTrackedAirCFrame.Position) * rotOnly
                    return
                end
            end

            local curVel = root.AssemblyLinearVelocity
            if curVel.Y < -75 then
                root.AssemblyLinearVelocity = Vector3.new(curVel.X, -75, curVel.Z)
            end

            lastTrackedAirCFrame = root.CFrame
        else
            lastTrackedAirCFrame = root.CFrame
        end
    end))

    trackGlobalConn(RunService.Stepped:Connect(function()
        if (generalNoclip or flingTargetPlayer ~= nil) and player.Character then
            for _, p in ipairs(player.Character:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        end
    end))

    trackGlobalConn(UserInputService.InputBegan:Connect(function(input, gp)
        -- Mode tangkap tombol baru saat pemain mengklik kotak [F]
        if isBindingFlyKey then
            if input.UserInputType == Enum.UserInputType.Keyboard then
                if input.KeyCode == Enum.KeyCode.Escape then
                    isBindingFlyKey = false
                    updateFlyBindVisuals()
                elseif input.KeyCode ~= Enum.KeyCode.Unknown then
                    flyKeyCode = input.KeyCode
                    isBindingFlyKey = false
                    updateFlyBindVisuals()
                end
            end
            return
        end

        if gp or UserInputService:GetFocusedTextBox() ~= nil then return end

        if input.KeyCode == Enum.KeyCode.RightShift then
            if activeGameGui and activeGameGui.Parent and not screenGui.Enabled then
                activeGameGui.Enabled = not activeGameGui.Enabled
            else
                screenGui.Enabled = true
                mainFrame.Visible = not mainFrame.Visible
            end
        elseif input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == flyKeyCode then
            if type(customFlyToggleFn) == "function" then
                customFlyToggleFn()
            elseif #generalElements > 1 then
                if generalFlyEnabled then
                    stopGeneralFly()
                else
                    startGeneralFly()
                end
            end
        end
    end))

    -- ======================================================
    -- TAB 2: PLAYER (COMPACT HEADER, STUDS, SEGITIGA TELEPORT, HUG & FLING)
    -- ======================================================
    local playerPage = createTabInternal("Player", "👤", 2)

    local onlineHeaderCard = Instance.new("Frame", playerPage)
    onlineHeaderCard.Size = UDim2.new(1, 0, 0, 26)
    onlineHeaderCard.BackgroundColor3 = Theme.BgCard
    onlineHeaderCard.BorderSizePixel = 0
    onlineHeaderCard.LayoutOrder = 1
    Instance.new("UICorner", onlineHeaderCard).CornerRadius = UDim.new(0, 6)
    local ohStroke = Instance.new("UIStroke", onlineHeaderCard)
    ohStroke.Color = Theme.AccentDark
    ohStroke.Thickness = 0.8

    local onlineCountLbl = Instance.new("TextLabel", onlineHeaderCard)
    onlineCountLbl.Position = UDim2.new(0, 9, 0, 0)
    onlineCountLbl.Size = UDim2.new(1, -40, 1, 0)
    onlineCountLbl.BackgroundTransparency = 1
    onlineCountLbl.Text = "Pemain Online: " .. tostring(#Players:GetPlayers())
    onlineCountLbl.TextColor3 = Theme.TextPrimary
    onlineCountLbl.TextXAlignment = Enum.TextXAlignment.Left
    onlineCountLbl.Font = Enum.Font.GothamBold
    onlineCountLbl.TextSize = 9.8

    local refreshPlayersBtn = Instance.new("TextButton", onlineHeaderCard)
    refreshPlayersBtn.Position = UDim2.new(1, -26, 0.5, -10)
    refreshPlayersBtn.Size = UDim2.new(0, 22, 0, 20)
    refreshPlayersBtn.BackgroundColor3 = Theme.BgInput
    refreshPlayersBtn.Text = "🔄"
    refreshPlayersBtn.TextColor3 = Theme.Accent
    refreshPlayersBtn.Font = Enum.Font.GothamBold
    refreshPlayersBtn.TextSize = 10.5
    Instance.new("UICorner", refreshPlayersBtn).CornerRadius = UDim.new(0, 5)
    local refStroke = Instance.new("UIStroke", refreshPlayersBtn)
    refStroke.Color = Theme.AccentDark
    refStroke.Thickness = 0.8

    local playerSearchCard = Instance.new("Frame", playerPage)
    playerSearchCard.Size = UDim2.new(1, 0, 0, 26)
    playerSearchCard.BackgroundColor3 = Theme.BgCard
    playerSearchCard.BorderSizePixel = 0
    playerSearchCard.LayoutOrder = 2
    Instance.new("UICorner", playerSearchCard).CornerRadius = UDim.new(0, 6)
    local psStroke = Instance.new("UIStroke", playerSearchCard)
    psStroke.Color = Theme.Border
    psStroke.Thickness = 0.8

    local playerSearchBox = Instance.new("TextBox", playerSearchCard)
    playerSearchBox.Position = UDim2.new(0, 4, 0.5, -10)
    playerSearchBox.Size = UDim2.new(1, -34, 0, 20)
    playerSearchBox.BackgroundColor3 = Theme.BgInput
    playerSearchBox.PlaceholderText = "Cari pemain..."
    playerSearchBox.Text = ""
    playerSearchBox.TextColor3 = Theme.TextPrimary
    playerSearchBox.PlaceholderColor3 = Theme.TextMuted
    playerSearchBox.TextXAlignment = Enum.TextXAlignment.Left
    playerSearchBox.Font = Enum.Font.GothamMedium
    playerSearchBox.TextSize = 9.2
    playerSearchBox.ClearTextOnFocus = false
    Instance.new("UICorner", playerSearchBox).CornerRadius = UDim.new(0, 5)
    local psbPad = Instance.new("UIPadding", playerSearchBox)
    psbPad.PaddingLeft = UDim.new(0, 7)

    local playerSearchBtn = Instance.new("TextButton", playerSearchCard)
    playerSearchBtn.Position = UDim2.new(1, -26, 0.5, -10)
    playerSearchBtn.Size = UDim2.new(0, 22, 0, 20)
    playerSearchBtn.BackgroundColor3 = Theme.AccentDark
    playerSearchBtn.Text = "🔍"
    playerSearchBtn.TextColor3 = Color3.new(1, 1, 1)
    playerSearchBtn.Font = Enum.Font.GothamBold
    playerSearchBtn.TextSize = 10
    Instance.new("UICorner", playerSearchBtn).CornerRadius = UDim.new(0, 5)

    local playerListHolder = Instance.new("Frame", playerPage)
    playerListHolder.Size = UDim2.new(1, 0, 0, 0)
    playerListHolder.AutomaticSize = Enum.AutomaticSize.Y
    playerListHolder.BackgroundTransparency = 1
    playerListHolder.LayoutOrder = 3

    local playerListLayout = Instance.new("UIListLayout", playerListHolder)
    playerListLayout.Padding = UDim.new(0, 4)
    playerListLayout.SortOrder = Enum.SortOrder.LayoutOrder

    local trackedPlayerRows = {}
    local expandedPlayerUserId = nil
    local hugHeartbeatConn = nil
    local flingHeartbeatConn = nil
    local flingSavedOriginCFrame = nil

    local function updateAllPlayerActionButtonsUI()
        for _, item in ipairs(trackedPlayerRows) do
            if item.HugBtn and item.HugBtn.Parent then
                local isHugged = (hugTargetPlayer ~= nil and item.Player == hugTargetPlayer)
                item.HugBtn.BackgroundColor3 = isHugged and Theme.Danger or Theme.Warning
                item.HugBtn.TextColor3 = isHugged and Color3.new(1, 1, 1) or Color3.fromRGB(15, 20, 25)
                item.HugBtn.Text = isHugged and "HUG: ON" or "HUG"
                syncObjectTransparency(item.HugBtn)
            end
            if item.FlingBtn and item.FlingBtn.Parent then
                local isFlung = (flingTargetPlayer ~= nil and item.Player == flingTargetPlayer)
                item.FlingBtn.BackgroundColor3 = isFlung and Theme.Danger or Theme.FlingAccent
                item.FlingBtn.TextColor3 = Color3.new(1, 1, 1)
                item.FlingBtn.Text = isFlung and "FLING..." or "FLING"
                syncObjectTransparency(item.FlingBtn)
            end
        end
    end

    local function stopHug()
        hugTargetPlayer = nil
        if hugHeartbeatConn then
            hugHeartbeatConn:Disconnect()
            hugHeartbeatConn = nil
        end
        pcall(function()
            local myChar = player.Character
            local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
            if myRoot then
                myRoot.AssemblyLinearVelocity = Vector3.zero
                myRoot.AssemblyAngularVelocity = Vector3.zero
                local look = myRoot.CFrame.LookVector
                local flatLook = Vector3.new(look.X, 0, look.Z)
                if flatLook.Magnitude > 0.01 then
                    myRoot.CFrame = CFrame.new(myRoot.Position, myRoot.Position + flatLook.Unit)
                end
                lastTrackedAirCFrame = myRoot.CFrame
            end
        end)
        updateAllPlayerActionButtonsUI()
    end

    local function stopFling(restoreOrigin)
        flingTargetPlayer = nil
        if flingHeartbeatConn then
            flingHeartbeatConn:Disconnect()
            flingHeartbeatConn = nil
        end
        pcall(function()
            local myChar = player.Character
            local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
            local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")

            if myHum then
                myHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
                myHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
                myHum.PlatformStand = false
            end

            if myChar and not generalNoclip then
                for _, p in ipairs(myChar:GetDescendants()) do
                    if p:IsA("BasePart") and (p.Name == "Torso" or p.Name == "UpperTorso" or p.Name == "LowerTorso" or p.Name == "Head" or p.Name == "HumanoidRootPart") then
                        p.CanCollide = true
                    end
                end
            end

            if myRoot then
                myRoot.AssemblyLinearVelocity = Vector3.zero
                myRoot.AssemblyAngularVelocity = Vector3.zero
                if restoreOrigin and flingSavedOriginCFrame then
                    Utils.NotifySafeTeleport(flingSavedOriginCFrame)
                    myRoot.CFrame = flingSavedOriginCFrame
                end
                lastTrackedAirCFrame = myRoot.CFrame
            end
        end)
        flingSavedOriginCFrame = nil
        updateAllPlayerActionButtonsUI()
    end

    local function startFling(targetPlr)
        if not targetPlr or targetPlr == player or not targetPlr.Parent then
            stopFling(true)
            return
        end
        if flingTargetPlayer == targetPlr then
            stopFling(true)
            return
        end

        if hugTargetPlayer then
            stopHug()
        end
        stopFling(false)

        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local targetChar = targetPlr.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")

        if not myRoot or not myHum or myHum.Health <= 0 or not targetRoot then
            return
        end

        flingSavedOriginCFrame = myRoot.CFrame
        flingTargetPlayer = targetPlr
        updateAllPlayerActionButtonsUI()

        pcall(function()
            myHum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            myHum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            if myHum.Sit then myHum.Sit = false end
        end)

        local startTime = os.clock()
        local spinSign = 1

        flingHeartbeatConn = RunService.Heartbeat:Connect(function()
            if not flingTargetPlayer or not flingTargetPlayer.Parent then
                stopFling(true)
                return
            end

            if (os.clock() - startTime) >= 1.25 then
                stopFling(true)
                return
            end

            local cChar = player.Character
            local cRoot = cChar and cChar:FindFirstChild("HumanoidRootPart")
            local cHum = cChar and cChar:FindFirstChildOfClass("Humanoid")

            local tChar = flingTargetPlayer.Character
            local tRoot = tChar and tChar:FindFirstChild("HumanoidRootPart")
            local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")

            if not cRoot or not cHum or cHum.Health <= 0 then
                stopFling(false)
                return
            end
            if not tRoot or not tHum or tHum.Health <= 0 then
                stopFling(true)
                return
            end

            if flingSavedOriginCFrame and (tRoot.Position - flingSavedOriginCFrame.Position).Magnitude > 180 and (os.clock() - startTime) > 0.35 then
                stopFling(true)
                return
            end

            if cHum.Sit then
                cHum.Sit = false
            end

            spinSign = -spinSign
            local predictedPos = tRoot.Position + (tRoot.AssemblyLinearVelocity * 0.12)
            local jitterOffset = Vector3.new(
                (math.random() - 0.5) * 2.4,
                (math.random() - 0.5) * 1.8,
                (math.random() - 0.5) * 2.4
            )
            local strikePos = predictedPos + jitterOffset
            local randomAngles = CFrame.Angles(
                math.rad(math.random(-180, 180)),
                math.rad(math.random(-180, 180)),
                math.rad(math.random(-180, 180))
            )

            Utils.NotifySafeTeleport(CFrame.new(strikePos))
            cRoot.CFrame = CFrame.new(strikePos) * randomAngles
            cRoot.AssemblyLinearVelocity = Vector3.new(
                math.random(-420, 420),
                math.random(220, 520),
                math.random(-420, 420)
            )
            cRoot.AssemblyAngularVelocity = Vector3.new(
                9500 * spinSign,
                9500,
                -9500 * spinSign
            )
        end)
    end

    local function startHug(targetPlr)
        if not targetPlr or targetPlr == player or not targetPlr.Parent then
            stopHug()
            return
        end
        if hugTargetPlayer == targetPlr then
            stopHug()
            return
        end

        if flingTargetPlayer then
            stopFling(true)
        end
        stopHug()
        hugTargetPlayer = targetPlr
        updateAllPlayerActionButtonsUI()

        hugHeartbeatConn = RunService.Heartbeat:Connect(function()
            if not hugTargetPlayer or not hugTargetPlayer.Parent then
                stopHug()
                return
            end

            local myChar = player.Character
            local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
            local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")

            local targetChar = hugTargetPlayer.Character
            local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
            local targetHum = targetChar and targetChar:FindFirstChildOfClass("Humanoid")

            if not myRoot or not myHum or myHum.Health <= 0 then
                stopHug()
                return
            end
            if not targetRoot or not targetHum or targetHum.Health <= 0 then
                stopHug()
                return
            end

            if myHum.Sit then
                myHum.Sit = false
            end

            local t = os.clock() * 18
            local zPush = 0.85 + math.sin(t) * 0.65
            local xSway = math.cos(t * 0.5) * 0.25
            local pitchAngle = math.rad(12 + math.sin(t) * 10)
            local rollAngle = math.sin(t * 0.5) * math.rad(8)

            myRoot.AssemblyLinearVelocity = Vector3.zero
            myRoot.AssemblyAngularVelocity = Vector3.zero
            myRoot.CFrame = targetRoot.CFrame
                * CFrame.new(xSway, 0, zPush)
                * CFrame.Angles(-pitchAngle, 0, rollAngle)
            lastTrackedAirCFrame = myRoot.CFrame
        end)
    end

    local function teleportToPlayer(targetPlr)
        if not targetPlr or targetPlr == player or not targetPlr.Parent then
            return false
        end
        if hugTargetPlayer then
            stopHug()
        end
        if flingTargetPlayer then
            stopFling(false)
        end
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
        local targetChar = targetPlr.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")

        if myRoot and targetRoot then
            if myHum and myHum.Sit then
                myHum.Sit = false
            end
            local destCFrame = targetRoot.CFrame * CFrame.new(0, 0.5, 2.2)
            Utils.NotifySafeTeleport(destCFrame)
            myRoot.AssemblyLinearVelocity = Vector3.zero
            myRoot.AssemblyAngularVelocity = Vector3.zero
            myRoot.CFrame = destCFrame
            return true
        end
        return false
    end

    local function computePlayerDistanceText(targetPlr)
        if not targetPlr or not targetPlr.Parent then
            return "-- studs"
        end
        if targetPlr == player then
            return "Kamu"
        end
        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        local targetChar = targetPlr.Character
        local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
        if myRoot and targetRoot then
            local studs = math.floor((myRoot.Position - targetRoot.Position).Magnitude + 0.5)
            return tostring(studs) .. " studs"
        end
        return "-- studs"
    end

    local function refreshOnlinePlayerList()
        local allPlayers = Players:GetPlayers()
        onlineCountLbl.Text = "Pemain Online: " .. tostring(#allPlayers)

        for _, child in ipairs(playerListHolder:GetChildren()) do
            if child:IsA("Frame") or child:IsA("TextLabel") then
                child:Destroy()
            end
        end
        table.clear(trackedPlayerRows)

        local rawQuery = playerSearchBox.Text or ""
        local query = rawQuery:match("^%s*(.-)%s*$"):lower()
        if query:sub(1, 1) == "@" then
            query = query:sub(2)
        end

        local myChar = player.Character
        local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
        table.sort(allPlayers, function(a, b)
            if a == player then return true end
            if b == player then return false end
            local aRoot = a.Character and a.Character:FindFirstChild("HumanoidRootPart")
            local bRoot = b.Character and b.Character:FindFirstChild("HumanoidRootPart")
            if myRoot and aRoot and bRoot then
                return (myRoot.Position - aRoot.Position).Magnitude < (myRoot.Position - bRoot.Position).Magnitude
            end
            return a.Name:lower() < b.Name:lower()
        end)

        local shownCount = 0
        for idx, plr in ipairs(allPlayers) do
            local uName = plr.Name or ""
            local dName = plr.DisplayName or uName
            local isMatch = (query == "")
                or uName:lower():find(query, 1, true)
                or dName:lower():find(query, 1, true)

            if isMatch then
                shownCount += 1
                local isSelf = (plr == player)
                local isExpanded = (not isSelf) and (expandedPlayerUserId == plr.UserId)

                local card = Instance.new("Frame", playerListHolder)
                card.Size = isExpanded and UDim2.new(1, 0, 0, 68) or UDim2.new(1, 0, 0, 38)
                card.BackgroundColor3 = Theme.BgCard
                card.BorderSizePixel = 0
                card.LayoutOrder = idx
                Instance.new("UICorner", card).CornerRadius = UDim.new(0, 6)
                local cStroke = Instance.new("UIStroke", card)
                cStroke.Color = isSelf and Theme.AccentDark or (isExpanded and Theme.Accent or Theme.Border)
                cStroke.Thickness = 0.8

                local avatarImg = Instance.new("ImageLabel", card)
                avatarImg.Position = UDim2.new(0, 6, 0, 5)
                avatarImg.Size = UDim2.new(0, 28, 0, 28)
                avatarImg.BackgroundColor3 = Theme.BgInput
                avatarImg.BorderSizePixel = 0
                avatarImg.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(plr.UserId) .. "&w=100&h=100"
                Instance.new("UICorner", avatarImg).CornerRadius = UDim.new(1, 0)
                local avaStroke = Instance.new("UIStroke", avatarImg)
                avaStroke.Color = isSelf and Theme.Accent or Theme.Border
                avaStroke.Thickness = 0.8

                local distStr = computePlayerDistanceText(plr)
                local line1Lbl = Instance.new("TextLabel", card)
                line1Lbl.Position = UDim2.new(0, 40, 0, 4)
                line1Lbl.Size = UDim2.new(1, -68, 0, 14)
                line1Lbl.BackgroundTransparency = 1
                line1Lbl.Text = string.format("%s  •  @%s", distStr, uName)
                line1Lbl.TextColor3 = Theme.Accent
                line1Lbl.TextXAlignment = Enum.TextXAlignment.Left
                line1Lbl.TextTruncate = Enum.TextTruncate.AtEnd
                line1Lbl.Font = Enum.Font.GothamBold
                line1Lbl.TextSize = 9.4

                local line2Lbl = Instance.new("TextLabel", card)
                line2Lbl.Position = UDim2.new(0, 40, 0, 19)
                line2Lbl.Size = UDim2.new(1, -68, 0, 14)
                line2Lbl.BackgroundTransparency = 1
                line2Lbl.Text = dName
                line2Lbl.TextColor3 = Theme.TextPrimary
                line2Lbl.TextXAlignment = Enum.TextXAlignment.Left
                line2Lbl.TextTruncate = Enum.TextTruncate.AtEnd
                line2Lbl.Font = Enum.Font.GothamMedium
                line2Lbl.TextSize = 9

                local hugBtnRef = nil
                local flingBtnRef = nil

                if not isSelf then
                    local triBtn = Instance.new("TextButton", card)
                    triBtn.Position = UDim2.new(1, -24, 0, 9)
                    triBtn.Size = UDim2.new(0, 18, 0, 20)
                    triBtn.BackgroundColor3 = isExpanded and Theme.AccentDark or Theme.BgInput
                    triBtn.Text = isExpanded and "▲" or "▼"
                    triBtn.TextColor3 = isExpanded and Color3.new(1, 1, 1) or Theme.Accent
                    triBtn.Font = Enum.Font.GothamBlack
                    triBtn.TextSize = 9
                    Instance.new("UICorner", triBtn).CornerRadius = UDim.new(0, 4)

                    local actionRow = Instance.new("Frame", card)
                    actionRow.Position = UDim2.new(0, 6, 0, 39)
                    actionRow.Size = UDim2.new(1, -12, 0, 23)
                    actionRow.BackgroundTransparency = 1
                    actionRow.Visible = isExpanded

                    local tpBtn = Instance.new("TextButton", actionRow)
                    tpBtn.Position = UDim2.new(0, 0, 0, 0)
                    tpBtn.Size = UDim2.new(1 / 3, -3, 1, 0)
                    tpBtn.BackgroundColor3 = Theme.AccentDark
                    tpBtn.Text = "TELEPORT"
                    tpBtn.TextColor3 = Color3.new(1, 1, 1)
                    tpBtn.Font = Enum.Font.GothamBlack
                    tpBtn.TextSize = 8.4
                    Instance.new("UICorner", tpBtn).CornerRadius = UDim.new(0, 5)

                    local isHuggedNow = (hugTargetPlayer == plr)
                    local hugBtn = Instance.new("TextButton", actionRow)
                    hugBtn.Position = UDim2.new(1 / 3, 1, 0, 0)
                    hugBtn.Size = UDim2.new(1 / 3, -2, 1, 0)
                    hugBtn.BackgroundColor3 = isHuggedNow and Theme.Danger or Theme.Warning
                    hugBtn.Text = isHuggedNow and "HUG: ON" or "HUG"
                    hugBtn.TextColor3 = isHuggedNow and Color3.new(1, 1, 1) or Color3.fromRGB(15, 20, 25)
                    hugBtn.Font = Enum.Font.GothamBlack
                    hugBtn.TextSize = 8.4
                    Instance.new("UICorner", hugBtn).CornerRadius = UDim.new(0, 5)
                    hugBtnRef = hugBtn

                    local isFlungNow = (flingTargetPlayer == plr)
                    local flingBtn = Instance.new("TextButton", actionRow)
                    flingBtn.Position = UDim2.new(2 / 3, 3, 0, 0)
                    flingBtn.Size = UDim2.new(1 / 3, -3, 1, 0)
                    flingBtn.BackgroundColor3 = isFlungNow and Theme.Danger or Theme.FlingAccent
                    flingBtn.Text = isFlungNow and "FLING..." or "FLING"
                    flingBtn.TextColor3 = Color3.new(1, 1, 1)
                    flingBtn.Font = Enum.Font.GothamBlack
                    flingBtn.TextSize = 8.4
                    Instance.new("UICorner", flingBtn).CornerRadius = UDim.new(0, 5)
                    flingBtnRef = flingBtn

                    triBtn.MouseButton1Click:Connect(function()
                        if expandedPlayerUserId == plr.UserId then
                            expandedPlayerUserId = nil
                        else
                            expandedPlayerUserId = plr.UserId
                        end
                        refreshOnlinePlayerList()
                    end)

                    tpBtn.MouseButton1Click:Connect(function()
                        local ok = teleportToPlayer(plr)
                        tpBtn.Text = ok and "TERKIRIM!" or "GAGAL"
                        tpBtn.BackgroundColor3 = ok and Theme.Success or Theme.Danger
                        task.delay(0.55, function()
                            if tpBtn and tpBtn.Parent then
                                tpBtn.Text = "TELEPORT"
                                tpBtn.BackgroundColor3 = Theme.AccentDark
                            end
                        end)
                    end)

                    hugBtn.MouseButton1Click:Connect(function()
                        startHug(plr)
                    end)

                    flingBtn.MouseButton1Click:Connect(function()
                        startFling(plr)
                    end)
                end

                table.insert(trackedPlayerRows, {
                    Player = plr,
                    Line1 = line1Lbl,
                    HugBtn = hugBtnRef,
                    FlingBtn = flingBtnRef,
                })
            end
        end

        if shownCount == 0 then
            local emptyLbl = Instance.new("TextLabel", playerListHolder)
            emptyLbl.Size = UDim2.new(1, 0, 0, 28)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "Pemain tidak ditemukan di server ini."
            emptyLbl.TextColor3 = Theme.TextMuted
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 9.2
        end
    end

    refreshOnlinePlayerList()

    refreshPlayersBtn.MouseButton1Click:Connect(function()
        refreshPlayersBtn.BackgroundColor3 = Theme.AccentDark
        refreshOnlinePlayerList()
        task.delay(0.15, function()
            if refreshPlayersBtn and refreshPlayersBtn.Parent then
                refreshPlayersBtn.BackgroundColor3 = Theme.BgInput
            end
        end)
    end)

    playerSearchBtn.MouseButton1Click:Connect(refreshOnlinePlayerList)
    playerSearchBox:GetPropertyChangedSignal("Text"):Connect(refreshOnlinePlayerList)

    trackGlobalConn(Players.PlayerAdded:Connect(function()
        task.defer(refreshOnlinePlayerList)
    end))

    trackGlobalConn(Players.PlayerRemoving:Connect(function(leavingPlr)
        if leavingPlr == hugTargetPlayer then
            stopHug()
        end
        if leavingPlr == flingTargetPlayer then
            stopFling(true)
        end
        if leavingPlr and leavingPlr.UserId == expandedPlayerUserId then
            expandedPlayerUserId = nil
        end
        task.defer(refreshOnlinePlayerList)
    end))

    local distAcc = 0
    trackGlobalConn(RunService.Heartbeat:Connect(function(dt)
        distAcc += dt
        if distAcc < 0.35 then return end
        distAcc = 0
        if not screenGui.Enabled or not mainFrame.Visible or isMinimized or activeTabName ~= "Player" then
            return
        end
        for _, item in ipairs(trackedPlayerRows) do
            local plr = item.Player
            if plr and plr.Parent and item.Line1 and item.Line1.Parent then
                local distStr = computePlayerDistanceText(plr)
                item.Line1.Text = string.format("%s  •  @%s", distStr, plr.Name)
            end
        end
    end))

    -- ======================================================
    -- PEMUAT MODUL GAME (JENDELA GUI GAME TERPISAH MANDIRI)
    -- ======================================================
    local activeGameBannerLbl = nil
    local reopenGameCardRef = nil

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

        if activeGameGui and activeGameGui.Parent then
            pcall(function() activeGameGui:Destroy() end)
        end
        activeGameGui = nil
        activeGameFrameRef = nil
        customFlyToggleFn = nil

        if reopenGameCardRef then
            reopenGameCardRef.Visible = false
        end

        if activeGameBannerLbl then
            activeGameBannerLbl.TextColor3 = Theme.TextMuted
            activeGameBannerLbl.Text = "Status Aktif: Mode Umum (Belum ada game dipilih)"
        end
    end

    local function buildDedicatedGameWindow(gameTitle)
        destroyGuiByName(GAME_GUI_NAME)

        local gameGui = Instance.new("ScreenGui")
        gameGui.Name = GAME_GUI_NAME
        gameGui.ResetOnSpawn = false
        gameGui.IgnoreGuiInset = true
        gameGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        local okG = pcall(function()
            if type(gethui) == "function" then
                gameGui.Parent = gethui()
            else
                gameGui.Parent = CoreGui
            end
        end)
        if not okG or not gameGui.Parent then
            gameGui.Parent = player:WaitForChild("PlayerGui")
        end

        activeGameGui = gameGui

        local gExpandedSize = UDim2.new(0, 560, 0, 370)
        local gMinimizedSize = UDim2.new(0, 240, 0, 28)

        local gFrame = Instance.new("Frame", gameGui)
        gFrame.Name = "GameMainWindow"
        gFrame.Size = gExpandedSize
        gFrame.Position = UDim2.new(0.5, -280, 0.5, -185)
        gFrame.BackgroundColor3 = Theme.BgMain
        gFrame.BorderSizePixel = 0
        gFrame.Active = true
        Instance.new("UICorner", gFrame).CornerRadius = UDim.new(0, 9)
        local gStroke = Instance.new("UIStroke", gFrame)
        gStroke.Color = Theme.AccentDark
        gStroke.Thickness = 1.1

        activeGameFrameRef = gFrame
        syncObjectTransparency(gFrame)

        gFrame.DescendantAdded:Connect(function(desc)
            task.defer(function()
                if desc and desc.Parent then
                    syncObjectTransparency(desc)
                end
            end)
        end)

        -- Topbar Jendela Game Terpisah
        local gTopBar = Instance.new("Frame", gFrame)
        gTopBar.Size = UDim2.new(1, 0, 0, 28)
        gTopBar.BackgroundColor3 = Theme.BgSidebar
        gTopBar.BorderSizePixel = 0
        Instance.new("UICorner", gTopBar).CornerRadius = UDim.new(0, 9)
        makeDraggable(gTopBar, gFrame)

        local gDivider = Instance.new("Frame", gTopBar)
        gDivider.Position = UDim2.new(0, 0, 1, -1)
        gDivider.Size = UDim2.new(1, 0, 0, 1)
        gDivider.BackgroundColor3 = Theme.Border
        gDivider.BorderSizePixel = 0

        local gBadge = Instance.new("TextLabel", gTopBar)
        gBadge.Position = UDim2.new(0, 8, 0.5, -8)
        gBadge.Size = UDim2.new(0, 42, 0, 16)
        gBadge.BackgroundColor3 = Theme.AccentDark
        gBadge.Text = "GAME"
        gBadge.TextColor3 = Color3.new(1, 1, 1)
        gBadge.Font = Enum.Font.GothamBlack
        gBadge.TextSize = 8.5
        Instance.new("UICorner", gBadge).CornerRadius = UDim.new(0, 4)

        local gTitleLbl = Instance.new("TextLabel", gTopBar)
        gTitleLbl.Position = UDim2.new(0, 56, 0, 0)
        gTitleLbl.Size = UDim2.new(1, -196, 1, 0)
        gTitleLbl.BackgroundTransparency = 1
        gTitleLbl.Text = string.upper(tostring(gameTitle or "GAME MODULE"))
        gTitleLbl.TextColor3 = Theme.TextPrimary
        gTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
        gTitleLbl.TextTruncate = Enum.TextTruncate.AtEnd
        gTitleLbl.Font = Enum.Font.GothamBlack
        gTitleLbl.TextSize = 10.5

        -- Tombol Kembali ke Hub Umum
        local backHubBtn = Instance.new("TextButton", gTopBar)
        backHubBtn.Position = UDim2.new(1, -134, 0.5, -9)
        backHubBtn.Size = UDim2.new(0, 78, 0, 18)
        backHubBtn.BackgroundColor3 = Theme.AccentDark
        backHubBtn.Text = "← HUB UMUM"
        backHubBtn.TextColor3 = Color3.new(1, 1, 1)
        backHubBtn.Font = Enum.Font.GothamBlack
        backHubBtn.TextSize = 8.4
        Instance.new("UICorner", backHubBtn).CornerRadius = UDim.new(0, 4)

        local gMinBtn = Instance.new("TextButton", gTopBar)
        gMinBtn.Position = UDim2.new(1, -50, 0.5, -9)
        gMinBtn.Size = UDim2.new(0, 20, 0, 18)
        gMinBtn.BackgroundColor3 = Theme.BgInput
        gMinBtn.Text = "-"
        gMinBtn.TextColor3 = Theme.TextPrimary
        gMinBtn.Font = Enum.Font.GothamBold
        gMinBtn.TextSize = 11
        Instance.new("UICorner", gMinBtn).CornerRadius = UDim.new(0, 4)

        local gCloseBtn = Instance.new("TextButton", gTopBar)
        gCloseBtn.Position = UDim2.new(1, -26, 0.5, -9)
        gCloseBtn.Size = UDim2.new(0, 20, 0, 18)
        gCloseBtn.BackgroundColor3 = Theme.Danger
        gCloseBtn.Text = "X"
        gCloseBtn.TextColor3 = Color3.new(1, 1, 1)
        gCloseBtn.Font = Enum.Font.GothamBlack
        gCloseBtn.TextSize = 9.5
        Instance.new("UICorner", gCloseBtn).CornerRadius = UDim.new(0, 4)

        local gBody = Instance.new("Frame", gFrame)
        gBody.Position = UDim2.new(0, 0, 0, 30)
        gBody.Size = UDim2.new(1, 0, 1, -30)
        gBody.BackgroundTransparency = 1

        local gMinimized = false
        gMinBtn.MouseButton1Click:Connect(function()
            gMinimized = not gMinimized
            gBody.Visible = not gMinimized
            gDivider.Visible = not gMinimized
            backHubBtn.Visible = not gMinimized
            gFrame.Size = gMinimized and gMinimizedSize or gExpandedSize
            gMinBtn.Text = gMinimized and "+" or "-"
            gTitleLbl.Size = gMinimized and UDim2.new(1, -116, 1, 0) or UDim2.new(1, -196, 1, 0)
        end)

        backHubBtn.MouseButton1Click:Connect(function()
            gameGui.Enabled = false
            screenGui.Enabled = true
            mainFrame.Visible = true
            if reopenGameCardRef then
                reopenGameCardRef.Visible = true
            end
        end)

        gCloseBtn.MouseButton1Click:Connect(function()
            unloadCurrentGameModule()
            buildGeneralUmumUI()
            screenGui.Enabled = true
            mainFrame.Visible = true
            selectTab("Game")
        end)

        -- Sidebar Khusus Game
        local gSidebar = Instance.new("Frame", gBody)
        gSidebar.Position = UDim2.new(0, 8, 0, 6)
        gSidebar.Size = UDim2.new(0, 130, 1, -12)
        gSidebar.BackgroundColor3 = Theme.BgSidebar
        gSidebar.BorderSizePixel = 0
        Instance.new("UICorner", gSidebar).CornerRadius = UDim.new(0, 8)
        local gSideStroke = Instance.new("UIStroke", gSidebar)
        gSideStroke.Color = Theme.Border
        gSideStroke.Thickness = 0.8

        local gSideBtnHolder = Instance.new("Frame", gSidebar)
        gSideBtnHolder.Position = UDim2.new(0, 6, 0, 7)
        gSideBtnHolder.Size = UDim2.new(1, -12, 1, -42)
        gSideBtnHolder.BackgroundTransparency = 1

        local gSideList = Instance.new("UIListLayout", gSideBtnHolder)
        gSideList.Padding = UDim.new(0, 5)
        gSideList.SortOrder = Enum.SortOrder.LayoutOrder

        local gHintLbl = Instance.new("TextLabel", gSidebar)
        gHintLbl.Position = UDim2.new(0, 6, 1, -30)
        gHintLbl.Size = UDim2.new(1, -12, 0, 24)
        gHintLbl.BackgroundTransparency = 1
        gHintLbl.Text = "[RShift] Hide/Show\nGUI Game Mandiri"
        gHintLbl.TextColor3 = Theme.TextMuted
        gHintLbl.Font = Enum.Font.Gotham
        gHintLbl.TextSize = 8.4

        local gContentHolder = Instance.new("Frame", gBody)
        gContentHolder.Position = UDim2.new(0, 144, 0, 6)
        gContentHolder.Size = UDim2.new(1, -152, 1, -12)
        gContentHolder.BackgroundTransparency = 1

        local gTabs = {}
        local gActiveTab = nil

        local function selectGameTab(name)
            gActiveTab = name
            for tName, tData in pairs(gTabs) do
                local isSel = (tName == name)
                tData.Page.Visible = isSel
                tData.Button.BackgroundColor3 = isSel and Theme.BgInput or Theme.BgCard
                tData.Button.TextColor3 = isSel and Theme.TextPrimary or Theme.TextMuted
                tData.Indicator.Visible = isSel
                syncObjectTransparency(tData.Button)
                syncObjectTransparency(tData.Indicator)
            end
        end

        local function createGameTab(name, icon, order)
            if gTabs[name] then
                return gTabs[name].Page
            end

            local btn = Instance.new("TextButton", gSideBtnHolder)
            btn.Size = UDim2.new(1, 0, 0, 28)
            btn.BackgroundColor3 = Theme.BgCard
            btn.Text = string.format("   %s  %s", icon or "•", name)
            btn.TextColor3 = Theme.TextMuted
            btn.TextXAlignment = Enum.TextXAlignment.Left
            btn.Font = Enum.Font.GothamBold
            btn.TextSize = 10
            btn.LayoutOrder = order or 10
            Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

            local indicator = Instance.new("Frame", btn)
            indicator.Position = UDim2.new(0, 0, 0.18, 0)
            indicator.Size = UDim2.new(0, 3, 0.64, 0)
            indicator.BackgroundColor3 = Theme.Accent
            indicator.BorderSizePixel = 0
            indicator.Visible = false
            Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

            local page = Instance.new("ScrollingFrame", gContentHolder)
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
            pad.PaddingTop = UDim.new(0, 2)
            pad.PaddingLeft = UDim.new(0, 2)
            pad.PaddingRight = UDim.new(0, 5)
            pad.PaddingBottom = UDim.new(0, 6)

            gTabs[name] = { Button = btn, Page = page, Indicator = indicator }
            btn.MouseButton1Click:Connect(function()
                selectGameTab(name)
            end)

            if not gActiveTab then
                selectGameTab(name)
            end
            return page
        end

        return gameGui, createGameTab
    end

    local function loadGameModule(gameEntry, statusCallback)
        if not gameEntry then return end
        unloadCurrentGameModule()

        if statusCallback then
            statusCallback("Mengunduh skrip " .. gameEntry.Name .. "...", Theme.Warning)
        end

        local url = REPO_BASE_URL .. gameEntry.File .. "?t=" .. tostring(os.time())
        local okFetch, sourceCode = pcall(function()
            return game:HttpGet(url, true)
        end)

        if not okFetch or type(sourceCode) ~= "string" or #sourceCode < 20 then
            if statusCallback then
                statusCallback("Gagal memuat skrip dari GitHub! Cek koneksi.", Theme.Danger)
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

        local gameGui, createGameTab = buildDedicatedGameWindow(gameEntry.Name)

        local profileState = { IncludeBasic = true }
        local profileProxy = setmetatable({}, {
            __index = profileState,
            __newindex = function(_, k, v)
                profileState[k] = v
                if k == "IncludeBasic" and v == false then
                    disableActiveGeneralMovements()
                end
            end
        })

        local ctx = {
            _AuthToken = "PK_AUTH_" .. tostring(os.time()),
            Player = player,
            Profile = profileProxy,
            Theme = Theme,
            Utils = Utils,
            ScreenGui = gameGui,
            UmumPage = umumPage,
            PlayerPage = playerPage,
            CreateTab = function(name, icon, order)
                return createGameTab(name, icon, order)
            end,
            AddSectionHeader = AddSectionHeader,
            AddToggle = AddToggle,
            AddSlider = AddSlider,
            AddActionButton = AddActionButton,
            AddButton = AddButtonCompat,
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
            unloadCurrentGameModule()
            if statusCallback then
                statusCallback("Gagal menjalankan modul: " .. tostring(initErr), Theme.Danger)
            end
            return
        end

        if activeGameBannerLbl then
            activeGameBannerLbl.TextColor3 = Theme.Success
            activeGameBannerLbl.Text = "Status Aktif: " .. gameEntry.Name .. " (GUI Terpisah)"
        end

        if statusCallback then
            statusCallback("Aktif: " .. gameEntry.Name .. " • Membuka GUI Game!", Theme.Success)
        end

        if reopenGameCardRef then
            reopenGameCardRef.Visible = true
        end

        screenGui.Enabled = false
        gameGui.Enabled = true
    end

    -- ======================================================
    -- TAB 3: GAME (STATUS, SALIN PLACE ID, SEARCH A-Z + OK)
    -- ======================================================
    local gamePage = createTabInternal("Game", "🎮", 3)

    AddSectionHeader(gamePage, "Status Mode")
    local _, statusBannerLbl = AddInfoBanner(gamePage, "Status Aktif: Mode Umum (Belum ada game dipilih)", Theme.AccentDark, Theme.TextMuted)
    activeGameBannerLbl = statusBannerLbl

    local _, _, reopenCard = AddActionButton(gamePage, "GUI Game Sedang Berjalan", "Buka kembali jendela GUI game yang sedang aktif", "BUKA GUI", Theme.Success, function()
        if activeGameGui and activeGameGui.Parent then
            screenGui.Enabled = false
            activeGameGui.Enabled = true
        end
    end)
    reopenCard.Visible = false
    reopenGameCardRef = reopenCard

    AddSectionHeader(gamePage, "ID Place Game")
    local placeIdCard = Instance.new("Frame", gamePage)
    placeIdCard.Size = UDim2.new(1, 0, 0, 38)
    placeIdCard.BackgroundColor3 = Theme.BgCard
    placeIdCard.BorderSizePixel = 0
    Instance.new("UICorner", placeIdCard).CornerRadius = UDim.new(0, 7)
    local pidStroke = Instance.new("UIStroke", placeIdCard)
    pidStroke.Color = Theme.AccentDark
    pidStroke.Thickness = 0.8

    local pidTitleLbl = Instance.new("TextLabel", placeIdCard)
    pidTitleLbl.Position = UDim2.new(0, 10, 0, 4)
    pidTitleLbl.Size = UDim2.new(1, -88, 0, 14)
    pidTitleLbl.BackgroundTransparency = 1
    pidTitleLbl.Text = "Place ID Server Saat Ini"
    pidTitleLbl.TextColor3 = Theme.TextPrimary
    pidTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
    pidTitleLbl.Font = Enum.Font.GothamBold
    pidTitleLbl.TextSize = 10

    local currentPlaceIdStr = tostring(game.PlaceId)
    local pidValueBox = Instance.new("TextBox", placeIdCard)
    pidValueBox.Position = UDim2.new(0, 10, 0, 19)
    pidValueBox.Size = UDim2.new(1, -88, 0, 14)
    pidValueBox.BackgroundTransparency = 1
    pidValueBox.Text = currentPlaceIdStr
    pidValueBox.TextColor3 = Theme.Accent
    pidValueBox.TextXAlignment = Enum.TextXAlignment.Left
    pidValueBox.Font = Enum.Font.GothamBlack
    pidValueBox.TextSize = 9.5
    pidValueBox.TextEditable = false
    pidValueBox.ClearTextOnFocus = false

    local copyPlaceIdBtn = Instance.new("TextButton", placeIdCard)
    copyPlaceIdBtn.Position = UDim2.new(1, -76, 0.5, -10)
    copyPlaceIdBtn.Size = UDim2.new(0, 66, 0, 20)
    copyPlaceIdBtn.BackgroundColor3 = Theme.AccentDark
    copyPlaceIdBtn.Text = "SALIN ID"
    copyPlaceIdBtn.TextColor3 = Color3.new(1, 1, 1)
    copyPlaceIdBtn.Font = Enum.Font.GothamBlack
    copyPlaceIdBtn.TextSize = 8.6
    Instance.new("UICorner", copyPlaceIdBtn).CornerRadius = UDim.new(0, 5)

    copyPlaceIdBtn.MouseButton1Click:Connect(function()
        local idText = tostring(game.PlaceId)
        pidValueBox.Text = idText
        local okCopy = copyToClipboard(idText)
        if okCopy then
            copyPlaceIdBtn.Text = "TERSALIN!"
            copyPlaceIdBtn.BackgroundColor3 = Theme.Success
        else
            copyPlaceIdBtn.Text = "BLOK ID"
            copyPlaceIdBtn.BackgroundColor3 = Theme.Warning
            pcall(function()
                pidValueBox:CaptureFocus()
                pidValueBox.SelectionStart = 1
                pidValueBox.CursorPosition = #idText + 1
            end)
        end
        task.delay(1.1, function()
            if copyPlaceIdBtn and copyPlaceIdBtn.Parent then
                copyPlaceIdBtn.Text = "SALIN ID"
                copyPlaceIdBtn.BackgroundColor3 = Theme.AccentDark
            end
        end)
    end)

    AddSectionHeader(gamePage, "Pilih Game (Urutan A - Z)")

    local gameMenuCard = Instance.new("Frame", gamePage)
    gameMenuCard.Size = UDim2.new(1, 0, 0, 58)
    gameMenuCard.BackgroundColor3 = Theme.BgCard
    gameMenuCard.BorderSizePixel = 0
    Instance.new("UICorner", gameMenuCard).CornerRadius = UDim.new(0, 7)
    local gmStroke = Instance.new("UIStroke", gameMenuCard)
    gmStroke.Color = Theme.AccentDark
    gmStroke.Thickness = 0.9

    local gmTitle = Instance.new("TextLabel", gameMenuCard)
    gmTitle.Position = UDim2.new(0, 10, 0, 5)
    gmTitle.Size = UDim2.new(1, -20, 0, 14)
    gmTitle.BackgroundTransparency = 1
    gmTitle.Text = "Pencarian Game"
    gmTitle.TextColor3 = Theme.TextPrimary
    gmTitle.TextXAlignment = Enum.TextXAlignment.Left
    gmTitle.Font = Enum.Font.GothamBold
    gmTitle.TextSize = 10.2

    local gmStatusLbl = Instance.new("TextLabel", gameMenuCard)
    gmStatusLbl.Position = UDim2.new(0, 10, 0, 19)
    gmStatusLbl.Size = UDim2.new(1, -20, 0, 13)
    gmStatusLbl.BackgroundTransparency = 1
    gmStatusLbl.Text = "Ketik nama game untuk memunculkan daftar A-Z..."
    gmStatusLbl.TextColor3 = Theme.TextMuted
    gmStatusLbl.TextXAlignment = Enum.TextXAlignment.Left
    gmStatusLbl.TextTruncate = Enum.TextTruncate.AtEnd
    gmStatusLbl.Font = Enum.Font.Gotham
    gmStatusLbl.TextSize = 8.6

    local gameSearchBox = Instance.new("TextBox", gameMenuCard)
    gameSearchBox.Position = UDim2.new(0, 10, 0, 34)
    gameSearchBox.Size = UDim2.new(1, -20, 0, 20)
    gameSearchBox.BackgroundColor3 = Theme.BgInput
    gameSearchBox.PlaceholderText = "Ketik nama game (contoh: Wings Fight)..."
    gameSearchBox.Text = ""
    gameSearchBox.TextColor3 = Theme.TextPrimary
    gameSearchBox.PlaceholderColor3 = Theme.TextMuted
    gameSearchBox.TextXAlignment = Enum.TextXAlignment.Left
    gameSearchBox.Font = Enum.Font.GothamMedium
    gameSearchBox.TextSize = 9.2
    gameSearchBox.ClearTextOnFocus = false
    Instance.new("UICorner", gameSearchBox).CornerRadius = UDim.new(0, 5)
    local sbPad = Instance.new("UIPadding", gameSearchBox)
    sbPad.PaddingLeft = UDim.new(0, 7)

    local gameResultContainer = Instance.new("Frame", gamePage)
    gameResultContainer.Size = UDim2.new(1, 0, 0, 124)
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
            local isMatch = entry.Name:lower():find(query, 1, true) ~= nil
            if not isMatch and type(entry.Aliases) == "table" then
                for _, alias in ipairs(entry.Aliases) do
                    if tostring(alias):lower():find(query, 1, true) then
                        isMatch = true
                        break
                    end
                end
            end
            if isMatch then
                table.insert(matched, entry)
            end
        end

        table.sort(matched, function(a, b)
            return a.Name:lower() < b.Name:lower()
        end)

        if #matched == 0 then
            local emptyLbl = Instance.new("TextLabel", gameResultScroll)
            emptyLbl.Size = UDim2.new(1, 0, 0, 26)
            emptyLbl.BackgroundTransparency = 1
            emptyLbl.Text = "Game tidak ditemukan dalam daftar A-Z."
            emptyLbl.TextColor3 = Theme.TextMuted
            emptyLbl.Font = Enum.Font.Gotham
            emptyLbl.TextSize = 9
            return
        end

        local rowHeight = 30
        local totalH = math.clamp((#matched * (rowHeight + 4)) + 10, 42, 142)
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
            rowBtn.Size = isSelected and UDim2.new(1, -64, 1, 0) or UDim2.new(1, -16, 1, 0)
            rowBtn.BackgroundTransparency = 1
            rowBtn.Text = entry.Name
            rowBtn.TextColor3 = isSelected and Color3.new(1, 1, 1) or Theme.TextPrimary
            rowBtn.TextXAlignment = Enum.TextXAlignment.Left
            rowBtn.Font = isSelected and Enum.Font.GothamBlack or Enum.Font.GothamBold
            rowBtn.TextSize = 9.8

            rowBtn.MouseButton1Click:Connect(function()
                selectedGameEntry = entry
                gmStatusLbl.TextColor3 = Theme.Accent
                gmStatusLbl.Text = "Terpilih: " .. entry.Name .. " • Klik OK untuk masuk"
                renderGameSearchList()
            end)

            if isSelected then
                local okBtn = Instance.new("TextButton", row)
                okBtn.Position = UDim2.new(1, -52, 0.5, -10)
                okBtn.Size = UDim2.new(0, 44, 0, 20)
                okBtn.BackgroundColor3 = Theme.Success
                okBtn.Text = "OK"
                okBtn.TextColor3 = Color3.fromRGB(10, 16, 20)
                okBtn.Font = Enum.Font.GothamBlack
                okBtn.TextSize = 9.5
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

    -- ======================================================
    -- PROSEDUR PENUTUPAN & MODAL KONFIRMASI TOMBOL X
    -- ======================================================
    local function shutdownHub()
        stopHug()
        stopFling(false)
        unloadCurrentGameModule()
        clearGeneralUmumElements()
        for _, conn in ipairs(globalConnections) do
            if conn and conn.Connected then pcall(function() conn:Disconnect() end) end
        end
        table.clear(globalConnections)
        if screenGui and screenGui.Parent then screenGui:Destroy() end
    end

    local confirmOverlay = Instance.new("Frame", screenGui)
    confirmOverlay.Size = UDim2.new(1, 0, 1, 0)
    confirmOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
    confirmOverlay.BackgroundTransparency = 0.45
    confirmOverlay.BorderSizePixel = 0
    confirmOverlay.ZIndex = 50
    confirmOverlay.Visible = false

    local confirmCard = Instance.new("Frame", confirmOverlay)
    confirmCard.Size = UDim2.new(0, 290, 0, 134)
    confirmCard.Position = UDim2.new(0.5, -145, 0.5, -67)
    confirmCard.BackgroundColor3 = Theme.BgMain
    confirmCard.BorderSizePixel = 0
    confirmCard.ZIndex = 51
    Instance.new("UICorner", confirmCard).CornerRadius = UDim.new(0, 10)
    local confirmStroke = Instance.new("UIStroke", confirmCard)
    confirmStroke.Color = Theme.Danger
    confirmStroke.Thickness = 1.1

    local confirmHeader = Instance.new("Frame", confirmCard)
    confirmHeader.Size = UDim2.new(1, 0, 0, 30)
    confirmHeader.BackgroundColor3 = Theme.BgSidebar
    confirmHeader.BorderSizePixel = 0
    confirmHeader.ZIndex = 52
    Instance.new("UICorner", confirmHeader).CornerRadius = UDim.new(0, 10)

    local confirmTitle = Instance.new("TextLabel", confirmHeader)
    confirmTitle.Position = UDim2.new(0, 12, 0, 0)
    confirmTitle.Size = UDim2.new(1, -24, 1, 0)
    confirmTitle.BackgroundTransparency = 1
    confirmTitle.Text = "⚠ KONFIRMASI TUTUP"
    confirmTitle.TextColor3 = Theme.Danger
    confirmTitle.TextXAlignment = Enum.TextXAlignment.Left
    confirmTitle.Font = Enum.Font.GothamBlack
    confirmTitle.TextSize = 10.5
    confirmTitle.ZIndex = 53

    local confirmMsg = Instance.new("TextLabel", confirmCard)
    confirmMsg.Position = UDim2.new(0, 14, 0, 38)
    confirmMsg.Size = UDim2.new(1, -28, 0, 42)
    confirmMsg.BackgroundTransparency = 1
    confirmMsg.Text = "Apakah Anda yakin ingin menutup Papma Keuh? Semua fitur aktif akan dimatikan."
    confirmMsg.TextColor3 = Theme.TextPrimary
    confirmMsg.TextXAlignment = Enum.TextXAlignment.Left
    confirmMsg.TextWrapped = true
    confirmMsg.Font = Enum.Font.GothamMedium
    confirmMsg.TextSize = 9.5
    confirmMsg.ZIndex = 52

    local cancelBtn = Instance.new("TextButton", confirmCard)
    cancelBtn.Position = UDim2.new(0, 14, 1, -40)
    cancelBtn.Size = UDim2.new(0.5, -20, 0, 28)
    cancelBtn.BackgroundColor3 = Theme.BgInput
    cancelBtn.Text = "BATAL"
    cancelBtn.TextColor3 = Theme.TextPrimary
    cancelBtn.Font = Enum.Font.GothamBold
    cancelBtn.TextSize = 10
    cancelBtn.ZIndex = 52
    Instance.new("UICorner", cancelBtn).CornerRadius = UDim.new(0, 6)

    local yesCloseBtn = Instance.new("TextButton", confirmCard)
    yesCloseBtn.Position = UDim2.new(0.5, 6, 1, -40)
    yesCloseBtn.Size = UDim2.new(0.5, -20, 0, 28)
    yesCloseBtn.BackgroundColor3 = Theme.Danger
    yesCloseBtn.Text = "YA, TUTUP"
    yesCloseBtn.TextColor3 = Color3.new(1, 1, 1)
    yesCloseBtn.Font = Enum.Font.GothamBlack
    yesCloseBtn.TextSize = 10
    yesCloseBtn.ZIndex = 52
    Instance.new("UICorner", yesCloseBtn).CornerRadius = UDim.new(0, 6)

    closeBtn.MouseButton1Click:Connect(function()
        confirmOverlay.Visible = true
    end)

    cancelBtn.MouseButton1Click:Connect(function()
        confirmOverlay.Visible = false
    end)

    yesCloseBtn.MouseButton1Click:Connect(function()
        shutdownHub()
    end)

    -- ======================================================
    -- TAB SETTINGS (TRANSPARANSI GUI & PENGATURAN HUB • ORDER 90)
    -- ======================================================
    local settingsPage = createTabInternal("Settings", "⚙", 90)

    AddSectionHeader(settingsPage, "Tampilan GUI")
    AddSlider(settingsPage, "Transparansi GUI", 0, 85, 0, "%", function(val)
        setGuiTransparencyPercent(val)
    end)

    AddSectionHeader(settingsPage, "Pengaturan Hub")
    AddActionButton(settingsPage, "Reset Posisi GUI", "Kembalikan jendela ke tengah layar", "CENTER", Theme.AccentDark, function()
        if isMinimized then
            setMinimizedState(false)
        end
        mainFrame.Position = UDim2.new(0.5, -255, 0.5, -170)
    end)
    AddActionButton(settingsPage, "Kembali ke Mode Umum", "Matikan skrip game aktif & pulihkan fitur umum", "UMUM", Theme.Warning, function()
        stopHug()
        stopFling(true)
        unloadCurrentGameModule()
        buildGeneralUmumUI()
        selectTab("Umum")
    end)
    AddActionButton(settingsPage, "Unload & Tutup Hub", "Matikan semua fitur dan hapus GUI dari layar", "UNLOAD", Theme.Danger, function()
        confirmOverlay.Visible = true
    end)

    -- ======================================================
    -- TAB INFO (MURNI INFORMASI & PANDUAN • ORDER 99)
    -- ======================================================
    local infoPage = createTabInternal("Info", "ℹ", 99)

    AddSectionHeader(infoPage, "Informasi Hub")
    AddInfoBanner(infoPage, "Papma Keuh Hub (HP & PC) • Dilengkapi Security Safe Bypass (Anti-Kick, Non-Yielding Remote Guard, Conditional Spoof & Safe Anti-Void).", Theme.AccentDark, Theme.TextPrimary)

    AddSectionHeader(infoPage, "Panduan Penggunaan")
    AddInfoBanner(infoPage, "1. Tab Umum: High Infinite Jump (atur Tinggi Lompatan 50-160), WalkSpeed, Fly (klik tombol [F] untuk ganti tombol shortcut), Noclip.\n2. Tab Player: Jarak (studs), Teleport, HUG, dan FLING untuk melontarkan pemain.\n3. Tab Game: Salin Place ID server, pencarian game A-Z + tekan OK untuk membuka jendela GUI game terpisah.", Theme.Border, Theme.TextMuted)

    AddSectionHeader(infoPage, "Pintasan Keyboard")
    AddInfoBanner(infoPage, "[RightShift] : Sembunyikan atau tampilkan GUI\n[Tombol Fly] : Aktifkan / matikan mode terbang (default F, bisa diubah di tab Umum)", Theme.Border, Theme.TextMuted)

    selectTab("Umum")
end

-- ======================================================
-- FASE 1: GERBANG PASSWORD SEBELUM MASUK HUB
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
    gateTop.Size = UDim2.new(1, 0, 0, 30)
    gateTop.BackgroundColor3 = Theme.BgSidebar
    gateTop.BorderSizePixel = 0
    Instance.new("UICorner", gateTop).CornerRadius = UDim.new(0, 10)
    makeDraggable(gateTop, gateFrame)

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
    gateCloseBtn.Text = "X"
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
    descLbl.Text = "Masukkan password untuk mengakses Papma Keuh:"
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
            feedbackLbl.Text = "Password benar! Membuka Papma Keuh..."
            passStroke.Color = Theme.Success
            task.delay(0.25, function()
                if gateGui and gateGui.Parent then gateGui:Destroy() end
                launchGeneralHub()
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

showPasswordGate()
