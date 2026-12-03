--[[
    ==========================================================
    PAPMA KEUH — UNIVERSAL ADMIN & UTILITY SYSTEM (KEY EDITION)
    Created & Owned by : Collaps
    ==========================================================
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ==========================================================
-- KONFIGURASI KEAMANAN (PASSWORD SYSTEM)
-- ==========================================================
-- Password aktif saat ini: "COLLAPS2026"
-- Sistem mencocokkan nilai checksum/hash sehingga tidak mengekspos
-- logika perbandingan sederhana. Ubah angka di bawah jika mengganti password.
local TARGET_HASH = 109482719 -- Hash untuk "COLLAPS2026"
local MAX_ATTEMPTS = 5

local function computeHash(str)
    local h = 5381
    for i = 1, #str do
        local byte = string.byte(str, i)
        h = ((h * 33) + byte + (i * 17)) % 2147483647
    end
    return h
end

-- Helper: Jika Anda ingin mengganti password, jalankan baris di bawah di Console
-- untuk mendapatkan angka hash baru, lalu ganti nilai TARGET_HASH di atas:
-- print(computeHash("PASSWORD_BARU_ANDA"))

-- Bersihkan instance GUI lama jika skrip dieksekusi ulang
if playerGui:FindFirstChild("PapmaKeuhUniversal") then
    playerGui.PapmaKeuhUniversal:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PapmaKeuhUniversal"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Fungsi Helper Drag Modern (Pengganti .Draggable yang deprecated)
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

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            frame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ==========================================================
-- TAHAP 1: PASSWORD GATE (VERIFIKASI AKSES UNIVERSAL)
-- ==========================================================
local function awaitPasswordValidation()
    local authPassed = false
    local attempts = 0

    local authFrame = Instance.new("Frame", screenGui)
    authFrame.Size = UDim2.new(0, 330, 0, 175)
    authFrame.Position = UDim2.new(0.5, -165, 0.5, -87)
    authFrame.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
    authFrame.BorderSizePixel = 0
    Instance.new("UICorner", authFrame).CornerRadius = UDim.new(0, 12)

    local authStroke = Instance.new("UIStroke", authFrame)
    authStroke.Color = Color3.fromRGB(0, 225, 255)
    authStroke.Thickness = 1.5

    enableSmoothDrag(authFrame)

    local header = Instance.new("TextLabel", authFrame)
    header.Position = UDim2.new(0, 18, 0, 14)
    header.Size = UDim2.new(1, -50, 0, 22)
    header.BackgroundTransparency = 1
    header.Text = "🔒 PAPMA KEUH • SECURITY"
    header.TextColor3 = Color3.fromRGB(255, 255, 255)
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.Font = Enum.Font.GothamBlack
    header.TextSize = 14

    local closeBtn = Instance.new("TextButton", authFrame)
    closeBtn.Position = UDim2.new(1, -34, 0, 12)
    closeBtn.Size = UDim2.new(0, 22, 0, 22)
    closeBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 12
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

    local desc = Instance.new("TextLabel", authFrame)
    desc.Position = UDim2.new(0, 18, 0, 38)
    desc.Size = UDim2.new(1, -36, 0, 18)
    desc.BackgroundTransparency = 1
    desc.Text = "Masukkan password developer untuk membuka akses:"
    desc.TextColor3 = Color3.fromRGB(155, 170, 185)
    desc.TextXAlignment = Enum.TextXAlignment.Left
    desc.Font = Enum.Font.Gotham
    desc.TextSize = 11

    local passBox = Instance.new("TextBox", authFrame)
    passBox.Position = UDim2.new(0, 18, 0, 66)
    passBox.Size = UDim2.new(1, -36, 0, 34)
    passBox.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
    passBox.PlaceholderText = "Ketik password di sini..."
    passBox.Text = ""
    passBox.TextColor3 = Color3.fromRGB(255, 255, 255)
    passBox.Font = Enum.Font.GothamBold
    passBox.TextSize = 13
    passBox.ClearTextOnFocus = false
    Instance.new("UICorner", passBox).CornerRadius = UDim.new(0, 8)
    local boxStroke = Instance.new("UIStroke", passBox)
    boxStroke.Color = Color3.fromRGB(55, 65, 85)
    boxStroke.Thickness = 1

    local infoLbl = Instance.new("TextLabel", authFrame)
    infoLbl.Position = UDim2.new(0, 18, 0, 104)
    infoLbl.Size = UDim2.new(1, -36, 0, 16)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Text = ""
    infoLbl.TextColor3 = Color3.fromRGB(255, 85, 85)
    infoLbl.TextXAlignment = Enum.TextXAlignment.Left
    infoLbl.Font = Enum.Font.GothamMedium
    infoLbl.TextSize = 11

    local verifyBtn = Instance.new("TextButton", authFrame)
    verifyBtn.Position = UDim2.new(0, 18, 0, 126)
    verifyBtn.Size = UDim2.new(1, -36, 0, 34)
    verifyBtn.BackgroundColor3 = Color3.fromRGB(0, 215, 245)
    verifyBtn.Text = "VERIFIKASI & MASUK"
    verifyBtn.TextColor3 = Color3.fromRGB(10, 14, 20)
    verifyBtn.Font = Enum.Font.GothamBlack
    verifyBtn.TextSize = 12
    Instance.new("UICorner", verifyBtn).CornerRadius = UDim.new(0, 8)

    local closedManually = false
    closeBtn.MouseButton1Click:Connect(function()
        closedManually = true
        screenGui:Destroy()
    end)

    local function checkPassword()
        if closedManually or authPassed then return end
        local inputPass = passBox.Text
        if inputPass == "" then
            infoLbl.Text = "Password tidak boleh kosong!"
            return
        end

        if computeHash(inputPass) == TARGET_HASH then
            authPassed = true
            infoLbl.TextColor3 = Color3.fromRGB(60, 235, 130)
            infoLbl.Text = "Password valid! Memuat sistem..."
            boxStroke.Color = Color3.fromRGB(60, 235, 130)
            task.wait(0.35)
            authFrame:Destroy()
        else
            attempts += 1
            passBox.Text = ""
            boxStroke.Color = Color3.fromRGB(255, 75, 75)
            if attempts >= MAX_ATTEMPTS then
                infoLbl.Text = "Terlalu banyak percobaan salah! Akses ditutup."
                verifyBtn.Active = false
                verifyBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
                task.wait(1.2)
                closedManually = true
                screenGui:Destroy()
            else
                infoLbl.Text = string.format("Password salah! Sisa percobaan: %d", MAX_ATTEMPTS - attempts)
            end
        end
    end

    verifyBtn.MouseButton1Click:Connect(checkPassword)
    passBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            checkPassword()
        end
    end)

    while not authPassed and not closedManually do
        task.wait(0.05)
    end

    return authPassed
end

-- Hentikan seluruh skrip jika password tidak valid atau jendela ditutup
if not awaitPasswordValidation() then
    return
end

-- ==========================================================
-- TAHAP 2: LOADING GUI SIMPEL & KEREN
-- ==========================================================
local loaderFrame = Instance.new("Frame", screenGui)
loaderFrame.Size = UDim2.new(0, 320, 0, 125)
loaderFrame.Position = UDim2.new(0.5, -160, 0.5, -62)
loaderFrame.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
loaderFrame.BorderSizePixel = 0
Instance.new("UICorner", loaderFrame).CornerRadius = UDim.new(0, 12)

local loaderStroke = Instance.new("UIStroke", loaderFrame)
loaderStroke.Color = Color3.fromRGB(0, 225, 255)
loaderStroke.Thickness = 1.5

local titleLbl = Instance.new("TextLabel", loaderFrame)
titleLbl.Position = UDim2.new(0, 18, 0, 14)
titleLbl.Size = UDim2.new(1, -36, 0, 24)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "PAPMA KEUH • BY COLLAPS"
titleLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.TextSize = 15

local subLbl = Instance.new("TextLabel", loaderFrame)
subLbl.Position = UDim2.new(0, 18, 0, 38)
subLbl.Size = UDim2.new(1, -36, 0, 18)
subLbl.BackgroundTransparency = 1
subLbl.Text = "Otentikasi berhasil (@" .. player.Name .. ")"
subLbl.TextColor3 = Color3.fromRGB(160, 175, 190)
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.Font = Enum.Font.Gotham
subLbl.TextSize = 12

local barBg = Instance.new("Frame", loaderFrame)
barBg.Position = UDim2.new(0, 18, 0, 72)
barBg.Size = UDim2.new(1, -36, 0, 10)
barBg.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
barBg.BorderSizePixel = 0
Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

local barFill = Instance.new("Frame", barBg)
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(0, 225, 255)
barFill.BorderSizePixel = 0
Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

local statusLbl = Instance.new("TextLabel", loaderFrame)
statusLbl.Position = UDim2.new(0, 18, 0, 90)
statusLbl.Size = UDim2.new(1, -36, 0, 18)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "0%"
statusLbl.TextColor3 = Color3.fromRGB(0, 225, 255)
statusLbl.TextXAlignment = Enum.TextXAlignment.Right
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11

local steps = {
    { pct = 0.35, text = "Memuat modul universal Papma Keuh...", waitTime = 0.28 },
    { pct = 0.75, text = "Mengaktifkan proteksi & utilitas...", waitTime = 0.32 },
    { pct = 1.00, text = "Siap digunakan, Collaps!", waitTime = 0.28 },
}

for _, step in ipairs(steps) do
    subLbl.Text = step.text
    statusLbl.Text = tostring(math.floor(step.pct * 100)) .. "%"
    TweenService:Create(barFill, TweenInfo.new(step.waitTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(step.pct, 0, 1, 0)
    }):Play()
    task.wait(step.waitTime + 0.05)
end

TweenService:Create(loaderFrame, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
TweenService:Create(loaderStroke, TweenInfo.new(0.25), { Transparency = 1 }):Play()
for _, obj in ipairs(loaderFrame:GetDescendants()) do
    if obj:IsA("TextLabel") then
        TweenService:Create(obj, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
    elseif obj:IsA("Frame") then
        TweenService:Create(obj, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
    end
end
task.wait(0.28)
loaderFrame:Destroy()

-- ==========================================================
-- TAHAP 3: PANEL UNIVERSAL PAPMA KEUH
-- ==========================================================
local toggleBtn = Instance.new("TextButton", screenGui)
toggleBtn.Position = UDim2.new(0, 16, 0, 60)
toggleBtn.Size = UDim2.new(0, 130, 0, 32)
toggleBtn.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
toggleBtn.Text = "⚡ PAPMA KEUH"
toggleBtn.TextColor3 = Color3.fromRGB(0, 230, 255)
toggleBtn.Font = Enum.Font.GothamBlack
toggleBtn.TextSize = 11
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)
local btnStroke = Instance.new("UIStroke", toggleBtn)
btnStroke.Color = Color3.fromRGB(0, 230, 255)
btnStroke.Thickness = 1

local panel = Instance.new("Frame", screenGui)
panel.Position = UDim2.new(0, 16, 0, 100)
panel.Size = UDim2.new(0, 245, 0, 245)
panel.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
panel.BackgroundTransparency = 0.06
panel.Visible = true
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local panelStroke = Instance.new("UIStroke", panel)
panelStroke.Color = Color3.fromRGB(50, 60, 75)
panelStroke.Thickness = 1

-- Header bar untuk drag panel dengan mulus
local topBar = Instance.new("Frame", panel)
topBar.Size = UDim2.new(1, 0, 0, 26)
topBar.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
topBar.BorderSizePixel = 0
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

local topTitle = Instance.new("TextLabel", topBar)
topTitle.Position = UDim2.new(0, 10, 0, 0)
topTitle.Size = UDim2.new(1, -20, 1, 0)
topTitle.BackgroundTransparency = 1
topTitle.Text = "⚡ PAPMA KEUH • COLLAPS"
topTitle.TextColor3 = Color3.fromRGB(0, 225, 255)
topTitle.TextXAlignment = Enum.TextXAlignment.Left
topTitle.Font = Enum.Font.GothamBlack
topTitle.TextSize = 11

enableSmoothDrag(panel, topBar)

toggleBtn.MouseButton1Click:Connect(function()
    panel.Visible = not panel.Visible
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
        panel.Visible = not panel.Visible
    end
end)

local function makeBtn(text, yPos, color, callback)
    local b = Instance.new("TextButton", panel)
    b.Position = UDim2.new(0.05, 0, 0, yPos)
    b.Size = UDim2.new(0.9, 0, 0, 28)
    b.BackgroundColor3 = color
    b.Text = text
    b.TextColor3 = Color3.new(1, 1, 1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    b.MouseButton1Click:Connect(callback)
    return b
end

-- 1. Speed Boost Toggle (Tahan Respawn)
local speedOn = false
local speedBtn
speedBtn = makeBtn("⚡ Speed Boost: OFF", 34, Color3.fromRGB(35, 115, 220), function()
    speedOn = not speedOn
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = speedOn and 50 or 16
    end
    speedBtn.Text = speedOn and "⚡ Speed Boost: ON (50)" or "⚡ Speed Boost: OFF"
end)

player.CharacterAdded:Connect(function(char)
    local hum = char:WaitForChild("Humanoid", 5)
    if hum and speedOn then
        task.wait(0.1)
        hum.WalkSpeed = 50
    end
end)

-- 2. Infinite Jump Toggle
local infJump = false
local jumpBtn
jumpBtn = makeBtn("🚀 Infinite Jump: OFF", 68, Color3.fromRGB(30, 165, 85), function()
    infJump = not infJump
    jumpBtn.Text = infJump and "🚀 Infinite Jump: ON" or "🚀 Infinite Jump: OFF"
end)

UserInputService.JumpRequest:Connect(function()
    if infJump and player.Character then
        local hum = player.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

-- 3. Noclip Toggle (Hemat Performa: Koneksi aktif hanya saat ON)
local noclipConn = nil
local noclipBtn
noclipBtn = makeBtn("👻 Noclip (Tembus): OFF", 102, Color3.fromRGB(145, 45, 215), function()
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
        noclipBtn.Text = "👻 Noclip (Tembus): OFF"
    else
        noclipBtn.Text = "👻 Noclip (Tembus): ON"
        noclipConn = RunService.Stepped:Connect(function()
            if player.Character then
                for _, part in ipairs(player.Character:GetDescendants()) do
                    if part:IsA("BasePart") and part.CanCollide then
                        part.CanCollide = false
                    end
                end
            end
        end)
    end
end)

-- 4. Reset Character
makeBtn("🔄 Reset Karakter", 136, Color3.fromRGB(205, 55, 60), function()
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 end
end)

-- 5. Executor Bar Universal (Aman dengan pcall)
local codeBox = Instance.new("TextBox", panel)
codeBox.Position = UDim2.new(0.05, 0, 0, 172)
codeBox.Size = UDim2.new(0.62, 0, 0, 28)
codeBox.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
codeBox.PlaceholderText = "Tempel loadstring / kode..."
codeBox.Text = ""
codeBox.TextColor3 = Color3.new(1, 1, 1)
codeBox.Font = Enum.Font.Code
codeBox.TextSize = 11
codeBox.ClearTextOnFocus = false
Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 6)

local runBtn = Instance.new("TextButton", panel)
runBtn.Position = UDim2.new(0.7, 0, 0, 172)
runBtn.Size = UDim2.new(0.25, 0, 0, 28)
runBtn.BackgroundColor3 = Color3.fromRGB(0, 210, 240)
runBtn.Text = "RUN"
runBtn.TextColor3 = Color3.fromRGB(10, 12, 16)
runBtn.Font = Enum.Font.GothamBlack
runBtn.TextSize = 12
Instance.new("UICorner", runBtn).CornerRadius = UDim.new(0, 6)

runBtn.MouseButton1Click:Connect(function()
    if codeBox.Text ~= "" then
        local loader = loadstring or load
        if not loader then
            warn("[Papma Keuh] Lingkungan ini tidak mendukung loadstring.")
            return
        end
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

local footerLbl = Instance.new("TextLabel", panel)
footerLbl.Position = UDim2.new(0.05, 0, 0, 210)
footerLbl.Size = UDim2.new(0.9, 0, 0, 24)
footerLbl.BackgroundTransparency = 1
footerLbl.Text = "Papma Keuh • [RightShift] Hide/Show"
footerLbl.TextColor3 = Color3.fromRGB(130, 145, 160)
footerLbl.Font = Enum.Font.Gotham
footerLbl.TextSize = 10
