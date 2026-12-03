--[[
    ==========================================================
    PAPMA KEUH v2.2 — MODERN UNIVERSAL SUITE
    Created & Owned by : Collaps
    ==========================================================
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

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

-- Bersihkan instance lama jika dijalankan ulang
if playerGui:FindFirstChild("PapmaKeuhModern") then
    playerGui.PapmaKeuhModern:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PapmaKeuhModern"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Penyimpanan seluruh koneksi event agar bersih total saat skrip ditutup
local activeConnections = {}
local function trackConnection(conn)
    table.insert(activeConnections, conn)
    return conn
end

local function cleanupAllConnections()
    for _, conn in ipairs(activeConnections) do
        if conn and conn.Connected then
            conn:Disconnect()
        end
    end
    table.clear(activeConnections)
end

-- Palet Warna Modern
local THEME = {
    BgMain      = Color3.fromRGB(13, 15, 21),
    BgSidebar   = Color3.fromRGB(17, 20, 28),
    BgCard      = Color3.fromRGB(22, 26, 36),
    BgInput     = Color3.fromRGB(28, 33, 45),
    Border      = Color3.fromRGB(42, 49, 66),
    Accent      = Color3.fromRGB(0, 210, 255),
    AccentDark  = Color3.fromRGB(0, 140, 180),
    TextPrimary = Color3.fromRGB(245, 248, 255),
    TextMuted   = Color3.fromRGB(140, 152, 175),
    SwitchOff   = Color3.fromRGB(48, 55, 72),
    Success     = Color3.fromRGB(45, 210, 125),
    Danger      = Color3.fromRGB(225, 65, 75),
    DangerBg    = Color3.fromRGB(46, 22, 28),
}

local function enableSmoothDrag(frame, dragHandle)
    dragHandle = dragHandle or frame
    local dragging, dragInput, dragStart, startPos

    dragHandle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = frame.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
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
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end))
end

-- ==========================================================
-- TAHAP 1: PASSWORD GATE
-- ==========================================================
local function awaitPasswordValidation()
    local authPassed = false
    local attempts = 0
    local validPass = getValidPassword()

    local authFrame = Instance.new("Frame", screenGui)
    authFrame.Size = UDim2.new(0, 340, 0, 185)
    authFrame.Position = UDim2.new(0.5, -170, 0.5, -92)
    authFrame.BackgroundColor3 = THEME.BgMain
    authFrame.BorderSizePixel = 0
    Instance.new("UICorner", authFrame).CornerRadius = UDim.new(0, 14)

    local authStroke = Instance.new("UIStroke", authFrame)
    authStroke.Color = THEME.Accent
    authStroke.Thickness = 1.5

    enableSmoothDrag(authFrame)

    local header = Instance.new("TextLabel", authFrame)
    header.Position = UDim2.new(0, 20, 0, 16)
    header.Size = UDim2.new(1, -56, 0, 22)
    header.BackgroundTransparency = 1
    header.Text = "🔒 PAPMA KEUH • SECURITY"
    header.TextColor3 = THEME.TextPrimary
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.Font = Enum.Font.GothamBlack
    header.TextSize = 14

    local closeBtn = Instance.new("TextButton", authFrame)
    closeBtn.Position = UDim2.new(1, -36, 0, 14)
    closeBtn.Size = UDim2.new(0, 24, 0, 24)
    closeBtn.BackgroundColor3 = THEME.BgCard
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = THEME.TextMuted
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 12
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

    local desc = Instance.new("TextLabel", authFrame)
    desc.Position = UDim2.new(0, 20, 0, 40)
    desc.Size = UDim2.new(1, -40, 0, 18)
    desc.BackgroundTransparency = 1
    desc.Text = "Masukkan password developer untuk membuka akses:"
    desc.TextColor3 = THEME.TextMuted
    desc.TextXAlignment = Enum.TextXAlignment.Left
    desc.Font = Enum.Font.Gotham
    desc.TextSize = 11

    local passBox = Instance.new("TextBox", authFrame)
    passBox.Position = UDim2.new(0, 20, 0, 68)
    passBox.Size = UDim2.new(1, -40, 0, 36)
    passBox.BackgroundColor3 = THEME.BgInput
    passBox.PlaceholderText = "Ketik password di sini..."
    passBox.Text = ""
    passBox.TextColor3 = THEME.TextPrimary
    passBox.Font = Enum.Font.GothamBold
    passBox.TextSize = 13
    passBox.ClearTextOnFocus = false
    Instance.new("UICorner", passBox).CornerRadius = UDim.new(0, 8)
    local boxStroke = Instance.new("UIStroke", passBox)
    boxStroke.Color = THEME.Border
    boxStroke.Thickness = 1

    local infoLbl = Instance.new("TextLabel", authFrame)
    infoLbl.Position = UDim2.new(0, 20, 0, 108)
    infoLbl.Size = UDim2.new(1, -40, 0, 16)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Text = ""
    infoLbl.TextColor3 = THEME.Danger
    infoLbl.TextXAlignment = Enum.TextXAlignment.Left
    infoLbl.Font = Enum.Font.GothamMedium
    infoLbl.TextSize = 11

    local verifyBtn = Instance.new("TextButton", authFrame)
    verifyBtn.Position = UDim2.new(0, 20, 0, 132)
    verifyBtn.Size = UDim2.new(1, -40, 0, 36)
    verifyBtn.BackgroundColor3 = THEME.Accent
    verifyBtn.Text = "VERIFIKASI & MASUK"
    verifyBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    verifyBtn.Font = Enum.Font.GothamBlack
    verifyBtn.TextSize = 12
    Instance.new("UICorner", verifyBtn).CornerRadius = UDim.new(0, 8)

    local closedManually = false
    closeBtn.MouseButton1Click:Connect(function()
        closedManually = true
        cleanupAllConnections()
        screenGui:Destroy()
    end)

    local function checkPassword()
        if closedManually or authPassed then return end
        local inputPass = passBox.Text:match("^%s*(.-)%s*$")
        if inputPass == "" then
            infoLbl.Text = "Password tidak boleh kosong!"
            return
        end

        if inputPass == validPass then
            authPassed = true
            infoLbl.TextColor3 = THEME.Success
            infoLbl.Text = "Password valid! Memuat Papma Keuh..."
            boxStroke.Color = THEME.Success
            task.wait(0.3)
            authFrame:Destroy()
        else
            attempts += 1
            passBox.Text = ""
            boxStroke.Color = THEME.Danger
            if attempts >= MAX_ATTEMPTS then
                infoLbl.Text = "Terlalu banyak percobaan salah! Akses ditutup."
                verifyBtn.Active = false
                verifyBtn.BackgroundColor3 = THEME.SwitchOff
                task.wait(1.1)
                closedManually = true
                cleanupAllConnections()
                screenGui:Destroy()
            else
                infoLbl.Text = string.format("Password salah! Sisa percobaan: %d", MAX_ATTEMPTS - attempts)
            end
        end
    end

    verifyBtn.MouseButton1Click:Connect(checkPassword)
    passBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then checkPassword() end
    end)

    while not authPassed and not closedManually do
        task.wait(0.05)
    end
    return authPassed
end

if not awaitPasswordValidation() then
    return
end

-- ==========================================================
-- TAHAP 2: LOADING GUI MODERN
-- ==========================================================
local loaderFrame = Instance.new("Frame", screenGui)
loaderFrame.Size = UDim2.new(0, 340, 0, 130)
loaderFrame.Position = UDim2.new(0.5, -170, 0.5, -65)
loaderFrame.BackgroundColor3 = THEME.BgMain
loaderFrame.BorderSizePixel = 0
Instance.new("UICorner", loaderFrame).CornerRadius = UDim.new(0, 14)

local loaderStroke = Instance.new("UIStroke", loaderFrame)
loaderStroke.Color = THEME.Accent
loaderStroke.Thickness = 1.5

local titleLbl = Instance.new("TextLabel", loaderFrame)
titleLbl.Position = UDim2.new(0, 20, 0, 16)
titleLbl.Size = UDim2.new(1, -40, 0, 24)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "PAPMA KEUH • v2.2"
titleLbl.TextColor3 = THEME.TextPrimary
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextSize = 16

local subLbl = Instance.new("TextLabel", loaderFrame)
subLbl.Position = UDim2.new(0, 20, 0, 40)
subLbl.Size = UDim2.new(1, -40, 0, 18)
subLbl.BackgroundTransparency = 1
subLbl.Text = "Menyiapkan antarmuka modern..."
subLbl.TextColor3 = THEME.TextMuted
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.Font = Enum.Font.Gotham
subLbl.TextSize = 12

local barBg = Instance.new("Frame", loaderFrame)
barBg.Position = UDim2.new(0, 20, 0, 76)
barBg.Size = UDim2.new(1, -40, 0, 8)
barBg.BackgroundColor3 = THEME.BgInput
barBg.BorderSizePixel = 0
Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

local barFill = Instance.new("Frame", barBg)
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = THEME.Accent
barFill.BorderSizePixel = 0
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

local statusLbl = Instance.new("TextLabel", loaderFrame)
statusLbl.Position = UDim2.new(0, 20, 0, 94)
statusLbl.Size = UDim2.new(1, -40, 0, 18)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "0%"
statusLbl.TextColor3 = THEME.Accent
statusLbl.TextXAlignment = Enum.TextXAlignment.Right
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11

local steps = {
    { pct = 0.40, text = "Memuat komponen UI & navigasi...", waitTime = 0.25 },
    { pct = 0.80, text = "Menghubungkan modul Player & Pintasan...", waitTime = 0.28 },
    { pct = 1.00, text = "Selamat datang, Collaps!", waitTime = 0.25 },
}

for _, step in ipairs(steps) do
    subLbl.Text = step.text
    statusLbl.Text = tostring(math.floor(step.pct * 100)) .. "%"
    TweenService:Create(barFill, TweenInfo.new(step.waitTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(step.pct, 0, 1, 0)
    }):Play()
    task.wait(step.waitTime + 0.04)
end

TweenService:Create(loaderFrame, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
TweenService:Create(loaderStroke, TweenInfo.new(0.22), { Transparency = 1 }):Play()
for _, obj in ipairs(loaderFrame:GetDescendants()) do
    if obj:IsA("TextLabel") then
        TweenService:Create(obj, TweenInfo.new(0.22), { TextTransparency = 1 }):Play()
    elseif obj:IsA("Frame") then
        TweenService:Create(obj, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
    end
end
task.wait(0.24)
loaderFrame:Destroy()

-- ==========================================================
-- TAHAP 3: MODERN SIDEBAR HUB (PAPMA KEUH v2.2)
-- ==========================================================
local floatingBtn = Instance.new("TextButton", screenGui)
floatingBtn.Position = UDim2.new(0, 18, 0, 62)
floatingBtn.Size = UDim2.new(0, 138, 0, 34)
floatingBtn.BackgroundColor3 = THEME.BgMain
floatingBtn.Text = "⚡ PAPMA KEUH"
floatingBtn.TextColor3 = THEME.Accent
floatingBtn.Font = Enum.Font.GothamBlack
floatingBtn.TextSize = 11
floatingBtn.Visible = false
Instance.new("UICorner", floatingBtn).CornerRadius = UDim.new(1, 0)
local floatStroke = Instance.new("UIStroke", floatingBtn)
floatStroke.Color = THEME.Accent
floatStroke.Thickness = 1.2
enableSmoothDrag(floatingBtn)

local mainFrame = Instance.new("Frame", screenGui)
mainFrame.Size = UDim2.new(0, 520, 0, 345)
mainFrame.Position = UDim2.new(0.5, -260, 0.5, -172)
mainFrame.BackgroundColor3 = THEME.BgMain
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
Instance.new("UICorner", mainFrame).CornerRadius = UDim.new(0, 14)

local mainStroke = Instance.new("UIStroke", mainFrame)
mainStroke.Color = THEME.Border
mainStroke.Thickness = 1.2

local headerBar = Instance.new("Frame", mainFrame)
headerBar.Size = UDim2.new(1, 0, 0, 44)
headerBar.BackgroundColor3 = THEME.BgSidebar
headerBar.BorderSizePixel = 0
enableSmoothDrag(mainFrame, headerBar)

local headerDivider = Instance.new("Frame", headerBar)
headerDivider.Position = UDim2.new(0, 0, 1, -1)
headerDivider.Size = UDim2.new(1, 0, 0, 1)
headerDivider.BackgroundColor3 = THEME.Border
headerDivider.BorderSizePixel = 0

local brandTitle = Instance.new("TextLabel", headerBar)
brandTitle.Position = UDim2.new(0, 16, 0, 0)
brandTitle.Size = UDim2.new(0, 160, 1, 0)
brandTitle.BackgroundTransparency = 1
brandTitle.Text = "⚡ PAPMA KEUH"
brandTitle.TextColor3 = THEME.TextPrimary
brandTitle.TextXAlignment = Enum.TextXAlignment.Left
brandTitle.Font = Enum.Font.GothamBlack
brandTitle.TextSize = 14

local versionBadge = Instance.new("TextLabel", headerBar)
versionBadge.Position = UDim2.new(0, 138, 0.5, -10)
versionBadge.Size = UDim2.new(0, 78, 0, 20)
versionBadge.BackgroundColor3 = THEME.BgCard
versionBadge.Text = "BY COLLAPS"
versionBadge.TextColor3 = THEME.Accent
versionBadge.Font = Enum.Font.GothamBold
versionBadge.TextSize = 9
Instance.new("UICorner", versionBadge).CornerRadius = UDim.new(0, 5)
local badgeStroke = Instance.new("UIStroke", versionBadge)
badgeStroke.Color = THEME.AccentDark
badgeStroke.Thickness = 1

-- Tombol Minimize (—) di sebelah kiri tombol Close (✕)
local minBtn = Instance.new("TextButton", headerBar)
minBtn.Position = UDim2.new(1, -70, 0.5, -13)
minBtn.Size = UDim2.new(0, 26, 0, 26)
minBtn.BackgroundColor3 = THEME.BgCard
minBtn.Text = "—"
minBtn.TextColor3 = THEME.TextMuted
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 12
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

-- Tombol Close (✕) di pojok kanan atas
local closeMainBtn = Instance.new("TextButton", headerBar)
closeMainBtn.Position = UDim2.new(1, -38, 0.5, -13)
closeMainBtn.Size = UDim2.new(0, 26, 0, 26)
closeMainBtn.BackgroundColor3 = THEME.DangerBg
closeMainBtn.Text = "✕"
closeMainBtn.TextColor3 = THEME.Danger
closeMainBtn.Font = Enum.Font.GothamBlack
closeMainBtn.TextSize = 12
Instance.new("UICorner", closeMainBtn).CornerRadius = UDim.new(0, 6)
local closeStroke = Instance.new("UIStroke", closeMainBtn)
closeStroke.Color = THEME.Danger
closeStroke.Thickness = 1

local function toggleMainVisibility(show)
    if not mainFrame or not mainFrame.Parent then return end
    if show == nil then show = not mainFrame.Visible end
    mainFrame.Visible = show
    floatingBtn.Visible = not show
end

minBtn.MouseButton1Click:Connect(function()
    toggleMainVisibility(false)
end)

floatingBtn.MouseButton1Click:Connect(function()
    toggleMainVisibility(true)
end)

-- Sidebar Kiri
local sidebar = Instance.new("Frame", mainFrame)
sidebar.Position = UDim2.new(0, 0, 0, 44)
sidebar.Size = UDim2.new(0, 140, 1, -44)
sidebar.BackgroundColor3 = THEME.BgSidebar
sidebar.BorderSizePixel = 0

local sideDivider = Instance.new("Frame", sidebar)
sideDivider.Position = UDim2.new(1, -1, 0, 0)
sideDivider.Size = UDim2.new(0, 1, 1, 0)
sideDivider.BackgroundColor3 = THEME.Border
sideDivider.BorderSizePixel = 0

local tabListContainer = Instance.new("Frame", sidebar)
tabListContainer.Position = UDim2.new(0, 10, 0, 12)
tabListContainer.Size = UDim2.new(1, -20, 1, -66)
tabListContainer.BackgroundTransparency = 1

local tabLayout = Instance.new("UIListLayout", tabListContainer)
tabLayout.Padding = UDim.new(0, 6)
tabLayout.SortOrder = Enum.SortOrder.LayoutOrder

local sideFooter = Instance.new("TextLabel", sidebar)
sideFooter.Position = UDim2.new(0, 10, 1, -44)
sideFooter.Size = UDim2.new(1, -20, 0, 36)
sideFooter.BackgroundTransparency = 1
sideFooter.Text = "[RightShift] Hide/Show\n[F] Toggle Fly Mode"
sideFooter.TextColor3 = THEME.TextMuted
sideFooter.Font = Enum.Font.Gotham
sideFooter.TextSize = 9.5

-- Area Konten Kanan
local contentHolder = Instance.new("Frame", mainFrame)
contentHolder.Position = UDim2.new(0, 140, 0, 44)
contentHolder.Size = UDim2.new(1, -140, 1, -44)
contentHolder.BackgroundTransparency = 1

-- ==========================================================
-- UI COMPONENT BUILDERS
-- ==========================================================
local tabs = {}
local activeTabName = nil

local function createTab(name, icon, order)
    local tabBtn = Instance.new("TextButton", tabListContainer)
    tabBtn.LayoutOrder = order
    tabBtn.Size = UDim2.new(1, 0, 0, 34)
    tabBtn.BackgroundColor3 = THEME.BgCard
    tabBtn.BackgroundTransparency = 1
    tabBtn.Text = ""
    tabBtn.AutoButtonColor = false
    Instance.new("UICorner", tabBtn).CornerRadius = UDim.new(0, 8)

    local indicator = Instance.new("Frame", tabBtn)
    indicator.Position = UDim2.new(0, 0, 0.2, 0)
    indicator.Size = UDim2.new(0, 3, 0.6, 0)
    indicator.BackgroundColor3 = THEME.Accent
    indicator.BackgroundTransparency = 1
    indicator.BorderSizePixel = 0
    Instance.new("UICorner", indicator).CornerRadius = UDim.new(1, 0)

    local lbl = Instance.new("TextLabel", tabBtn)
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.Size = UDim2.new(1, -16, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = icon .. "  " .. name
    lbl.TextColor3 = THEME.TextMuted
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 12

    local page = Instance.new("ScrollingFrame", contentHolder)
    page.Size = UDim2.new(1, 0, 1, 0)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = THEME.Accent
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Visible = false

    local pagePad = Instance.new("UIPadding", page)
    pagePad.PaddingTop = UDim.new(0, 12)
    pagePad.PaddingBottom = UDim.new(0, 14)
    pagePad.PaddingLeft = UDim.new(0, 14)
    pagePad.PaddingRight = UDim.new(0, 14)

    local pageLayout = Instance.new("UIListLayout", page)
    pageLayout.Padding = UDim.new(0, 8)
    pageLayout.SortOrder = Enum.SortOrder.LayoutOrder

    tabs[name] = {
        btn = tabBtn,
        indicator = indicator,
        lbl = lbl,
        page = page,
    }

    local function selectThisTab()
        if activeTabName == name then return end
        activeTabName = name
        for tName, tData in pairs(tabs) do
            local isSelected = (tName == name)
            tData.page.Visible = isSelected
            TweenService:Create(tData.btn, TweenInfo.new(0.18), {
                BackgroundTransparency = isSelected and 0 or 1
            }):Play()
            TweenService:Create(tData.indicator, TweenInfo.new(0.18), {
                BackgroundTransparency = isSelected and 0 or 1
            }):Play()
            TweenService:Create(tData.lbl, TweenInfo.new(0.18), {
                TextColor3 = isSelected and THEME.TextPrimary or THEME.TextMuted
            }):Play()
        end
    end

    tabBtn.MouseButton1Click:Connect(selectThisTab)
    return page, selectThisTab
end

local function addSectionHeader(parent, text)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size = UDim2.new(1, 0, 0, 18)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.upper(text)
    lbl.TextColor3 = THEME.Accent
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamBlack
    lbl.TextSize = 10
    return lbl
end

local function addInfoBanner(parent, text, borderColor)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 44)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = borderColor or THEME.Border
    stroke.Thickness = 1

    local lbl = Instance.new("TextLabel", card)
    lbl.Position = UDim2.new(0, 12, 0, 4)
    lbl.Size = UDim2.new(1, -24, 1, -8)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = THEME.TextMuted
    lbl.TextWrapped = true
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 11
    return card
end

local function addToggle(parent, title, subtitle, defaultState, callback)
    local state = defaultState or false

    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 48)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 1

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 12, 0, 7)
    titleLbl.Size = UDim2.new(1, -74, 0, 18)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 12

    local subLbl = Instance.new("TextLabel", card)
    subLbl.Position = UDim2.new(0, 12, 0, 25)
    subLbl.Size = UDim2.new(1, -74, 0, 16)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = subtitle
    subLbl.TextColor3 = THEME.TextMuted
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.Font = Enum.Font.Gotham
    subLbl.TextSize = 10

    local switchBg = Instance.new("TextButton", card)
    switchBg.Position = UDim2.new(1, -56, 0.5, -11)
    switchBg.Size = UDim2.new(0, 44, 0, 22)
    switchBg.BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff
    switchBg.Text = ""
    switchBg.AutoButtonColor = false
    Instance.new("UICorner", switchBg).CornerRadius = UDim.new(1, 0)

    local knob = Instance.new("Frame", switchBg)
    knob.Size = UDim2.new(0, 16, 0, 16)
    knob.Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

    local function setState(newState, silent)
        state = newState
        TweenService:Create(switchBg, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
            BackgroundColor3 = state and THEME.Accent or THEME.SwitchOff
        }):Play()
        TweenService:Create(knob, TweenInfo.new(0.18, Enum.EasingStyle.Quad), {
            Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
        }):Play()
        if not silent and callback then
            callback(state)
        end
    end

    switchBg.MouseButton1Click:Connect(function()
        setState(not state, false)
    end)

    return {
        Set = setState,
        Get = function() return state end
    }
end

local function addSlider(parent, title, minVal, maxVal, defaultVal, unit, callback)
    local currentVal = math.clamp(defaultVal, minVal, maxVal)

    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 56)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 1

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 12, 0, 7)
    titleLbl.Size = UDim2.new(0.65, 0, 0, 18)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 12

    local valLbl = Instance.new("TextLabel", card)
    valLbl.Position = UDim2.new(0.65, 0, 0, 7)
    valLbl.Size = UDim2.new(0.35, -12, 0, 18)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = tostring(currentVal) .. " " .. (unit or "")
    valLbl.TextColor3 = THEME.Accent
    valLbl.TextXAlignment = Enum.TextXAlignment.Right
    valLbl.Font = Enum.Font.GothamBlack
    valLbl.TextSize = 11

    local track = Instance.new("TextButton", card)
    track.Position = UDim2.new(0, 12, 0, 34)
    track.Size = UDim2.new(1, -24, 0, 8)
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

    return {
        Get = function() return currentVal end
    }
end

local function addActionButton(parent, title, subtitle, btnLabel, btnColor, callback)
    local card = Instance.new("Frame", parent)
    card.Size = UDim2.new(1, 0, 0, 48)
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)
    local stroke = Instance.new("UIStroke", card)
    stroke.Color = THEME.Border
    stroke.Thickness = 1

    local titleLbl = Instance.new("TextLabel", card)
    titleLbl.Position = UDim2.new(0, 12, 0, 7)
    titleLbl.Size = UDim2.new(1, -105, 0, 18)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Text = title
    titleLbl.TextColor3 = THEME.TextPrimary
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 12

    local subLbl = Instance.new("TextLabel", card)
    subLbl.Position = UDim2.new(0, 12, 0, 25)
    subLbl.Size = UDim2.new(1, -105, 0, 16)
    subLbl.BackgroundTransparency = 1
    subLbl.Text = subtitle
    subLbl.TextColor3 = THEME.TextMuted
    subLbl.TextXAlignment = Enum.TextXAlignment.Left
    subLbl.Font = Enum.Font.Gotham
    subLbl.TextSize = 10

    local btn = Instance.new("TextButton", card)
    btn.Position = UDim2.new(1, -88, 0.5, -13)
    btn.Size = UDim2.new(0, 76, 0, 26)
    btn.BackgroundColor3 = btnColor or THEME.Accent
    btn.Text = btnLabel
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBlack
    btn.TextSize = 11
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    btn.MouseButton1Click:Connect(function()
        if callback then callback() end
    end)
end

-- ==========================================================
-- PEMBUATAN 4 KATEGORI SIDEBAR (PLAYER, AIM, SETTINGS, INFO)
-- ==========================================================
local playerPage, selectPlayerTab = createTab("Player", "👤", 1)
local aimPage = createTab("Aim", "🎯", 2)
local settingsPage = createTab("Settings", "⚙️", 3)
local infoPage = createTab("Info", "ℹ️", 4)

-- ----------------------------------------------------------
-- 1. KATEGORI: PLAYER (FUNGSIONAL PENUH + UNIVERSAL SPEED & FLY)
-- ----------------------------------------------------------
addSectionHeader(playerPage, "Pergerakan & Kecepatan Universal")

local speedEnabled = false
local customWalkSpeed = 50
local flyEnabled = false

trackConnection(RunService.Heartbeat:Connect(function()
    if not speedEnabled then return end
    local char = player.Character
    if not char then return end

    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return end

    if hum.WalkSpeed ~= customWalkSpeed then
        hum.WalkSpeed = customWalkSpeed
    end

    if not flyEnabled and hum.SeatPart == nil then
        local state = hum:GetState()
        if state ~= Enum.HumanoidStateType.Climbing and state ~= Enum.HumanoidStateType.Swimming then
            local moveDir = hum.MoveDirection
            if moveDir.Magnitude > 0.01 then
                local unitDir = moveDir.Unit
                local currentVel = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(
                    unitDir.X * customWalkSpeed,
                    currentVel.Y,
                    unitDir.Z * customWalkSpeed
                )
            end
        end
    end
end))

addToggle(playerPage, "Speed Boost (Semua Jalanan)", "Kebal reset skrip map & gesekan permukaan jalan", false, function(state)
    speedEnabled = state
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = speedEnabled and customWalkSpeed or 16
    end
end)

addSlider(playerPage, "Atur Kecepatan Lari", 16, 150, 50, "WS", function(val)
    customWalkSpeed = val
    if speedEnabled then
        local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = customWalkSpeed end
    end
end)

addSectionHeader(playerPage, "Terbang & Fisika Karakter")

local flySpeed = 60
local flyConn = nil
local bodyGyro = nil
local bodyVel = nil
local flyToggleObj = nil

local function stopFlying()
    flyEnabled = false
    if flyConn then
        flyConn:Disconnect()
        flyConn = nil
    end
    if bodyGyro then
        bodyGyro:Destroy()
        bodyGyro = nil
    end
    if bodyVel then
        bodyVel:Destroy()
        bodyVel = nil
    end
    local char = player.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
        end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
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
    hum.PlatformStand = true

    bodyGyro = Instance.new("BodyGyro")
    bodyGyro.P = 9e4
    bodyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    bodyGyro.CFrame = root.CFrame
    bodyGyro.Parent = root

    bodyVel = Instance.new("BodyVelocity")
    bodyVel.Velocity = Vector3.zero
    bodyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    bodyVel.Parent = root

    flyConn = RunService.RenderStepped:Connect(function()
        if not flyEnabled or not root or not root.Parent or not hum or hum.Health <= 0 then
            stopFlying()
            if flyToggleObj then flyToggleObj.Set(false, true) end
            return
        end

        local cam = workspace.CurrentCamera
        if not cam then return end

        local moveDir = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then
            moveDir += cam.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then
            moveDir -= cam.CFrame.LookVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then
            moveDir -= cam.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then
            moveDir += cam.CFrame.RightVector
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            moveDir += Vector3.new(0, 1, 0)
        end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
            moveDir -= Vector3.new(0, 1, 0)
        end

        if moveDir.Magnitude > 0 then
            moveDir = moveDir.Unit
        end

        bodyGyro.CFrame = cam.CFrame
        bodyVel.Velocity = moveDir * flySpeed
    end)
end

local function toggleFlyMode()
    if flyEnabled then
        stopFlying()
        if flyToggleObj then flyToggleObj.Set(false, true) end
    else
        startFlying()
        if flyToggleObj then flyToggleObj.Set(flyEnabled, true) end
    end
end

flyToggleObj = addToggle(playerPage, "Fly Mode (Pintasan: [F])", "Tekan [F] untuk ON/OFF • WASD + Space / Ctrl", false, function(state)
    if state then
        startFlying()
        if not flyEnabled and flyToggleObj then
            flyToggleObj.Set(false, true)
        end
    else
        stopFlying()
    end
end)

trackConnection(player.CharacterAdded:Connect(function()
    stopFlying()
    if flyToggleObj then
        flyToggleObj.Set(false, true)
    end
end))

addSlider(playerPage, "Kecepatan Terbang", 20, 180, 60, "SPD", function(val)
    flySpeed = val
end)

local infJumpEnabled = false
addToggle(playerPage, "Infinite Jump", "Lompat berkali-kali di udara tanpa batas", false, function(state)
    infJumpEnabled = state
end)

trackConnection(UserInputService.JumpRequest:Connect(function()
    if infJumpEnabled and player.Character then
        local hum = player.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end))

local noclipConn = nil
local originalCollide = {}

local function disableNoclipAndRestore()
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
    end
    for part, wasCollidable in pairs(originalCollide) do
        if part and part.Parent and part:IsA("BasePart") then
            part.CanCollide = wasCollidable
        end
    end
    table.clear(originalCollide)
    if player.Character then
        local root = player.Character:FindFirstChild("HumanoidRootPart")
        if root then root.CanCollide = true end
    end
end

addToggle(playerPage, "Noclip (Tembus Objek)", "Menembus tembok dan rintangan map", false, function(state)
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

addActionButton(playerPage, "Reset Karakter", "Respawn instan jika karakter tersangkut", "RESPAWN", THEME.Danger, function()
    stopFlying()
    if flyToggleObj then flyToggleObj.Set(false, true) end
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 end
end)

-- Pintasan Keyboard Global ([RightShift] & [F])
trackConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if UserInputService:GetFocusedTextBox() ~= nil then return end

    if input.KeyCode == Enum.KeyCode.RightShift then
        toggleMainVisibility()
    elseif input.KeyCode == Enum.KeyCode.F then
        toggleFlyMode()
    end
end))

-- ----------------------------------------------------------
-- 2. KATEGORI: AIM (FORMALITAS / PLACEHOLDER TAMPILAN SAJA)
-- ----------------------------------------------------------
addSectionHeader(aimPage, "Modul Tempur (Mode Formalitas)")
addInfoBanner(aimPage, "ℹ️ Kategori ini hanya tampilan formalitas (tidak memiliki kode fungsi tempur) karena proyek game perang belum dibuat.", THEME.AccentDark)

addToggle(aimPage, "Aim Assist (Formalitas)", "Placeholder UI — Belum dihubungkan ke sistem senjata", false, nil)
addToggle(aimPage, "FOV Indicator (Formalitas)", "Placeholder UI — Pratinjau lingkaran bidik", false, nil)
addToggle(aimPage, "Team Check (Formalitas)", "Placeholder UI — Filter rekan satu tim", true, nil)
addSlider(aimPage, "Aim Smoothness (Formalitas)", 1, 10, 5, "LVL", nil)

-- ----------------------------------------------------------
-- 3. KATEGORI: SETTINGS (PENGATURAN, EXECUTOR & SHUTDOWN)
-- ----------------------------------------------------------
addSectionHeader(settingsPage, "Utilitas Sistem")

local antiAfkEnabled = false
addToggle(settingsPage, "Anti-AFK Protection", "Mencegah kick otomatis saat diam lebih dari 20 menit", false, function(state)
    antiAfkEnabled = state
end)

trackConnection(player.Idled:Connect(function()
    if antiAfkEnabled then
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end
end))

addSectionHeader(settingsPage, "Custom Loadstring Executor")

local execCard = Instance.new("Frame", settingsPage)
execCard.Size = UDim2.new(1, 0, 0, 74)
execCard.BackgroundColor3 = THEME.BgCard
execCard.BorderSizePixel = 0
Instance.new("UICorner", execCard).CornerRadius = UDim.new(0, 9)
local execStroke = Instance.new("UIStroke", execCard)
execStroke.Color = THEME.Border
execStroke.Thickness = 1

local execLbl = Instance.new("TextLabel", execCard)
execLbl.Position = UDim2.new(0, 12, 0, 7)
execLbl.Size = UDim2.new(1, -24, 0, 16)
execLbl.BackgroundTransparency = 1
execLbl.Text = "Jalankan Skrip Eksternal (loadstring)"
execLbl.TextColor3 = THEME.TextPrimary
execLbl.TextXAlignment = Enum.TextXAlignment.Left
execLbl.Font = Enum.Font.GothamBold
execLbl.TextSize = 11

local codeBox = Instance.new("TextBox", execCard)
codeBox.Position = UDim2.new(0, 12, 0, 30)
codeBox.Size = UDim2.new(1, -96, 0, 32)
codeBox.BackgroundColor3 = THEME.BgInput
codeBox.PlaceholderText = "Tempel loadstring / kode Lua..."
codeBox.Text = ""
codeBox.TextColor3 = THEME.TextPrimary
codeBox.Font = Enum.Font.Code
codeBox.TextSize = 11
codeBox.ClearTextOnFocus = false
Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 6)

local runBtn = Instance.new("TextButton", execCard)
runBtn.Position = UDim2.new(1, -76, 0, 30)
runBtn.Size = UDim2.new(0, 64, 0, 32)
runBtn.BackgroundColor3 = THEME.Accent
runBtn.Text = "RUN"
runBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
runBtn.Font = Enum.Font.GothamBlack
runBtn.TextSize = 12
Instance.new("UICorner", runBtn).CornerRadius = UDim.new(0, 6)

runBtn.MouseButton1Click:Connect(function()
    if codeBox.Text ~= "" then
        local loader = loadstring or load
        if not loader then return end
        local fn, compileErr = loader(codeBox.Text)
        if fn then
            task.spawn(function()
                local ok, runtimeErr = pcall(fn)
                if not ok then
                    warn("[Papma Keuh Runtime Error]:", runtimeErr)
                end
            end)
        else
            warn("[Papma Keuh Syntax Error]:", compileErr)
        end
    end
end)

-- Fungsi Pembersihan Menyeluruh Saat Skrip Ditutup
local function shutdownAndCleanup()
    -- 1. Matikan semua status fitur
    speedEnabled = false
    infJumpEnabled = false
    antiAfkEnabled = false

    -- 2. Kembalikan kecepatan & fisika karakter ke kondisi normal
    local char = player.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = 16
            hum.PlatformStand = false
        end
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then
            root.AssemblyLinearVelocity = Vector3.zero
        end
    end

    -- 3. Hentikan Fly Mode & pulihkan Noclip
    stopFlying()
    disableNoclipAndRestore()

    -- 4. Putus seluruh pintasan keyboard & event loop
    cleanupAllConnections()

    -- 5. Hapus seluruh tampilan GUI
    if screenGui and screenGui.Parent then
        screenGui:Destroy()
    end
end

-- ==========================================================
-- DIALOG KONFIRMASI PENUTUPAN SKRIP (SAAT KLIK ✕)
-- ==========================================================
local confirmBackdrop = Instance.new("TextButton", mainFrame)
confirmBackdrop.Size = UDim2.new(1, 0, 1, 0)
confirmBackdrop.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
confirmBackdrop.BackgroundTransparency = 0.22
confirmBackdrop.Text = ""
confirmBackdrop.AutoButtonColor = false
confirmBackdrop.Visible = false
confirmBackdrop.ZIndex = 50

local confirmModal = Instance.new("Frame", confirmBackdrop)
confirmModal.Size = UDim2.new(0, 320, 0, 165)
confirmModal.Position = UDim2.new(0.5, -160, 0.5, -82)
confirmModal.BackgroundColor3 = THEME.BgSidebar
confirmModal.BorderSizePixel = 0
confirmModal.ZIndex = 51
Instance.new("UICorner", confirmModal).CornerRadius = UDim.new(0, 12)

local modalStroke = Instance.new("UIStroke", confirmModal)
modalStroke.Color = THEME.Danger
modalStroke.Thickness = 1.5

local modalTitle = Instance.new("TextLabel", confirmModal)
modalTitle.Position = UDim2.new(0, 18, 0, 16)
modalTitle.Size = UDim2.new(1, -36, 0, 22)
modalTitle.BackgroundTransparency = 1
modalTitle.Text = "⚠️ Tutup & Matikan Skrip?"
modalTitle.TextColor3 = THEME.TextPrimary
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.Font = Enum.Font.GothamBlack
modalTitle.TextSize = 14
modalTitle.ZIndex = 52

local modalDesc = Instance.new("TextLabel", confirmModal)
modalDesc.Position = UDim2.new(0, 18, 0, 44)
modalDesc.Size = UDim2.new(1, -36, 0, 52)
modalDesc.BackgroundTransparency = 1
modalDesc.Text = "Apakah kamu yakin ingin menutup Papma Keuh? Semua efek aktif (Speed, Fly, Noclip, dll.) akan otomatis dimatikan dan dikembalikan ke normal."
modalDesc.TextColor3 = THEME.TextMuted
modalDesc.TextWrapped = true
modalDesc.TextXAlignment = Enum.TextXAlignment.Left
modalDesc.TextYAlignment = Enum.TextYAlignment.Top
modalDesc.Font = Enum.Font.Gotham
modalDesc.TextSize = 11
modalDesc.ZIndex = 52

local cancelCloseBtn = Instance.new("TextButton", confirmModal)
cancelCloseBtn.Position = UDim2.new(0, 18, 1, -48)
cancelCloseBtn.Size = UDim2.new(0.46, 0, 0, 32)
cancelCloseBtn.BackgroundColor3 = THEME.BgCard
cancelCloseBtn.Text = "Batal"
cancelCloseBtn.TextColor3 = THEME.TextPrimary
cancelCloseBtn.Font = Enum.Font.GothamBold
cancelCloseBtn.TextSize = 12
cancelCloseBtn.ZIndex = 52
Instance.new("UICorner", cancelCloseBtn).CornerRadius = UDim.new(0, 8)
local cancelStroke = Instance.new("UIStroke", cancelCloseBtn)
cancelStroke.Color = THEME.Border
cancelStroke.Thickness = 1

local confirmCloseBtn = Instance.new("TextButton", confirmModal)
confirmCloseBtn.Position = UDim2.new(0.54, -18, 1, -48)
confirmCloseBtn.Size = UDim2.new(0.46, 0, 0, 32)
confirmCloseBtn.BackgroundColor3 = THEME.Danger
confirmCloseBtn.Text = "Ya, Tutup"
confirmCloseBtn.TextColor3 = Color3.new(1, 1, 1)
confirmCloseBtn.Font = Enum.Font.GothamBlack
confirmCloseBtn.TextSize = 12
confirmCloseBtn.ZIndex = 52
Instance.new("UICorner", confirmCloseBtn).CornerRadius = UDim.new(0, 8)

closeMainBtn.MouseButton1Click:Connect(function()
    confirmBackdrop.Visible = true
end)

cancelCloseBtn.MouseButton1Click:Connect(function()
    confirmBackdrop.Visible = false
end)

confirmCloseBtn.MouseButton1Click:Connect(function()
    shutdownAndCleanup()
end)

addActionButton(settingsPage, "Tutup Permanen (Unload GUI)", "Matikan semua efek aktif dan hapus panel dari layar", "UNLOAD", THEME.Danger, function()
    confirmBackdrop.Visible = true
end)

-- ----------------------------------------------------------
-- 4. KATEGORI: INFO (INFORMASI DEVELOPER & AKUN)
-- ----------------------------------------------------------
addSectionHeader(infoPage, "Tentang Sistem")
addInfoBanner(infoPage, "⚡ Papma Keuh v2.2 — Modern Universal Suite\nCreated & Owned by: Collaps", THEME.Accent)

addSectionHeader(infoPage, "Pintasan Keyboard & Kontrol")
addInfoBanner(infoPage, "• [F] : Hidupkan / Matikan Fly Mode secara instan\n• [RightShift] / [—] : Sembunyikan / Tampilkan Menu\n• [✕] : Tutup skrip & matikan semua efek aktif", THEME.Border)

addSectionHeader(infoPage, "Detail Sesi & Pengguna")
addInfoBanner(infoPage, string.format("Pengguna Aktif: %s (@%s)\nUser ID: %d • Place ID: %d", player.DisplayName, player.Name, player.UserId, game.PlaceId), THEME.Border)

-- Buka tab Player secara default saat pertama kali dimuat
selectPlayerTab()
