--[[
    ==========================================================
    PAPMA KEUH — UNIVERSAL ADMIN & UTILITY SYSTEM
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
-- 1. DAFTAR PLAYER TERTENTU (WHITELIST)
-- ==========================================================
local AUTHORIZED_USERS = {
    ["Collaps07"] = true,
    ["MangUjang"] = true,
    -- Tambahkan username Roblox lain di bawah ini jika perlu:
    -- ["UsernameTeman"] = true,
}

-- Jika bukan player terdaftar, skrip berhenti total secara diam-diam
if not AUTHORIZED_USERS[player.Name] then
    return
end

-- Hapus GUI lama jika dijalankan ulang
if playerGui:FindFirstChild("PapmaKeuhUniversal") then
    playerGui.PapmaKeuhUniversal:Destroy()
end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PapmaKeuhUniversal"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- ==========================================================
-- 2. LOADING GUI SIMPEL & KEREN (MUNCUL OTOMATIS)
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
subLbl.Text = "Memverifikasi akses @" .. player.Name .. "..."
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
    { pct = 0.35, text = "Memuat core Papma Keuh...", waitTime = 0.35 },
    { pct = 0.75, text = "Mengonfigurasi sistem universal...", waitTime = 0.40 },
    { pct = 1.00, text = "Selamat datang, Collaps!", waitTime = 0.35 },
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
-- 3. PANEL UNIVERSAL PAPMA KEUH (OTOMATIS MUNCUL)
-- ==========================================================
local toggleBtn = Instance.new("TextButton", screenGui)
toggleBtn.Position = UDim2.new(0, 14, 0, 55)
toggleBtn.Size = UDim2.new(0, 120, 0, 32)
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
panel.Position = UDim2.new(0, 14, 0, 94)
panel.Size = UDim2.new(0, 240, 0, 225)
panel.BackgroundColor3 = Color3.fromRGB(14, 16, 22)
panel.BackgroundTransparency = 0.08
panel.Visible = true
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)
local panelStroke = Instance.new("UIStroke", panel)
panelStroke.Color = Color3.fromRGB(50, 60, 75)
panelStroke.Thickness = 1

toggleBtn.MouseButton1Click:Connect(function()
    panel.Visible = not panel.Visible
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

-- 1. Speed Boost Toggle
local speedOn = false
local speedBtn
speedBtn = makeBtn("⚡ Speed Boost: OFF", 10, Color3.fromRGB(35, 115, 220), function()
    speedOn = not speedOn
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        hum.WalkSpeed = speedOn and 50 or 16
    end
    speedBtn.Text = speedOn and "⚡ Speed Boost: ON (50)" or "⚡ Speed Boost: OFF"
end)

-- 2. Infinite Jump Toggle
local infJump = false
local jumpBtn
jumpBtn = makeBtn("🚀 Infinite Jump: OFF", 44, Color3.fromRGB(30, 165, 85), function()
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

-- 3. Noclip Toggle
local noclip = false
local noclipBtn
noclipBtn = makeBtn("👻 Noclip (Tembus): OFF", 78, Color3.fromRGB(145, 45, 215), function()
    noclip = not noclip
    noclipBtn.Text = noclip and "👻 Noclip (Tembus): ON" or "👻 Noclip (Tembus): OFF"
end)

RunService.Stepped:Connect(function()
    if noclip and player.Character then
        for _, part in ipairs(player.Character:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
end)

-- 4. Reset Character
makeBtn("🔄 Reset Karakter", 112, Color3.fromRGB(205, 55, 60), function()
    local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
    if hum then hum.Health = 0 end
end)

-- 5. Executor Bar Universal (loadstring / Lua)
local codeBox = Instance.new("TextBox", panel)
codeBox.Position = UDim2.new(0.05, 0, 0, 148)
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
runBtn.Position = UDim2.new(0.7, 0, 0, 148)
runBtn.Size = UDim2.new(0.25, 0, 0, 28)
runBtn.BackgroundColor3 = Color3.fromRGB(0, 210, 240)
runBtn.Text = "RUN"
runBtn.TextColor3 = Color3.fromRGB(10, 12, 16)
runBtn.Font = Enum.Font.GothamBlack
runBtn.TextSize = 12
Instance.new("UICorner", runBtn).CornerRadius = UDim.new(0, 6)

runBtn.MouseButton1Click:Connect(function()
    if codeBox.Text ~= "" then
        local fn, err = loadstring(codeBox.Text)
        if fn then
            task.spawn(fn)
        else
            warn("[Papma Keuh Error]:", err)
        end
    end
end)

local footerLbl = Instance.new("TextLabel", panel)
footerLbl.Position = UDim2.new(0.05, 0, 0, 186)
footerLbl.Size = UDim2.new(0.9, 0, 0, 24)
footerLbl.BackgroundTransparency = 1
footerLbl.Text = "Papma Keuh Universal • by Collaps"
footerLbl.TextColor3 = Color3.fromRGB(130, 145, 160)
footerLbl.Font = Enum.Font.Gotham
footerLbl.TextSize = 11
