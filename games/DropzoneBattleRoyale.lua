--[[
    ==========================================================
    PAPMA KEUH — DROPZONE BATTLE ROYALE (KOBALT)
    Place ID: 97410220632721 (Lobby) & 116409709288055 (Arena)
    Universe: 10769850944
    Fitur:
    - Tab [Aim Combat] : Aimbot / Aim Assist, Slider Radius FOV
                         Interaktif, Warna FOV, Target Part,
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
    local safeUiRoot = (type(gethui) == "function" and gethui()) or CoreGui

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
        AimEnabled = false,
        AimModeIdx = 1,
        AimTargetFilterIdx = 1,
        AimPartIdx = 1,
        AimSmoothness = 6,
        AimMaxDistance = 300,
        PredictionEnabled = true,
        PredictionFactor = 0.135,
        TeamCheck = true,
        WallCheck = true,
        IgnoreSpawnShield = true,

        FovVisible = true,
        FovRadius = 150,
        FovThickness = 1.6,
        FovColorIdx = 1,
        FovLockedColor = Color3.fromRGB(255, 70, 85),

        NoRecoilEnabled = false,
        TriggerbotEnabled = false,
        TriggerDelay = 0.04,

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

        BotColor = Color3.fromRGB(255, 175, 45),
        PlayerColor = Color3.fromRGB(255, 65, 85),
        LootColor = Color3.fromRGB(95, 235, 165),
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

    -- Helper Selector (Klik Kiri maju, Klik Kanan mundur)
    local function addCycleSelector(page, title, desc, getLabel, onStep)
        local T = (ctx and ctx.Theme) or {
            Card = Color3.fromRGB(22, 27, 38),
            AccentDark = Color3.fromRGB(16, 48, 66),
            Accent = Color3.fromRGB(0, 212, 255),
            Text = Color3.fromRGB(242, 245, 252),
            SubText = Color3.fromRGB(145, 156, 178),
        }

        local card = Instance.new("Frame")
        card.Size = UDim2.new(1, 0, 0, 50)
        card.BackgroundColor3 = T.Card
        card.BorderSizePixel = 0
        card.Parent = page
        Instance.new("UICorner", card).CornerRadius = UDim.new(0, 8)

        local tLbl = Instance.new("TextLabel", card)
        tLbl.Size = UDim2.new(0.58, -12, 0, 20)
        tLbl.Position = UDim2.new(0, 12, 0, 6)
        tLbl.BackgroundTransparency = 1
        tLbl.Font = Enum.Font.GothamBold
        tLbl.TextSize = 12
        tLbl.TextXAlignment = Enum.TextXAlignment.Left
        tLbl.TextColor3 = T.Text
        tLbl.Text = title

        local dLbl = Instance.new("TextLabel", card)
        dLbl.Size = UDim2.new(0.58, -12, 0, 16)
        dLbl.Position = UDim2.new(0, 12, 0, 26)
        dLbl.BackgroundTransparency = 1
        dLbl.Font = Enum.Font.Gotham
        dLbl.TextSize = 10
        dLbl.TextXAlignment = Enum.TextXAlignment.Left
        dLbl.TextColor3 = T.SubText
        dLbl.Text = desc

        local btn = Instance.new("TextButton", card)
        btn.Size = UDim2.new(0.40, -10, 0, 30)
        btn.Position = UDim2.new(0.60, 0, 0.5, -15)
        btn.BackgroundColor3 = T.AccentDark
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.TextColor3 = T.Accent
        btn.Text = getLabel()
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

        btn.MouseButton1Click:Connect(function()
            onStep(1)
            btn.Text = getLabel()
        end)
        btn.MouseButton2Click:Connect(function()
            onStep(-1)
            btn.Text = getLabel()
        end)
    end

    -- ======================================================
    -- 1. PEMINDAI ENTITAS (PEMAIN ASLI, AI BOT & SKUAD)
    -- ======================================================
    local hasDrawing = (type(Drawing) == "table" or type(Drawing) == "userdata") and type(Drawing.new) == "function"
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
                if #nLow > 0 then squadCache[nLow] = true end
                for _, desc in ipairs(tagObj:GetDescendants()) do
                    if desc:IsA("TextLabel") and type(desc.Text) == "string" and #desc.Text > 1 then
                        local clean = desc.Text:gsub("^%d+%s*", ""):gsub("%s*%-.*$", ""):lower()
                        if #clean >= 2 then squadCache[clean] = true end
                    end
                end
            end
        end
    end

    local function isTeammate(model, linkedPlayer)
        if not state.TeamCheck then return false end
        if linkedPlayer then
            if linkedPlayer == player then return true end
            if player.Team ~= nil and linkedPlayer.Team == player.Team then return true end
            local mySq = player:GetAttribute("Squad") or player:GetAttribute("SquadId") or player:GetAttribute("TeamId")
            local otSq = linkedPlayer:GetAttribute("Squad") or linkedPlayer:GetAttribute("SquadId") or linkedPlayer:GetAttribute("TeamId")
            if mySq ~= nil and otSq ~= nil and mySq == otSq then return true end
        end

        local myChar = player.Character
        if myChar then
            local cSq = myChar:GetAttribute("Squad") or myChar:GetAttribute("SquadId") or myChar:GetAttribute("TeamId")
            local mSq = model:GetAttribute("Squad") or model:GetAttribute("SquadId") or model:GetAttribute("TeamId")
            if cSq ~= nil and mSq ~= nil and cSq == mSq then return true end
        end

        if squadCache[model.Name:lower()] then return true end
        if linkedPlayer and linkedPlayer.DisplayName and squadCache[linkedPlayer.DisplayName:lower()] then
            return true
        end
        return false
    end

    local function resolveTargetPart(model, modeIdx)
        if modeIdx == 4 then
            modeIdx = ((math.floor(os.clock() * 1.5) % 3) == 0) and 1 or 2
        end
        if modeIdx == 1 then
            return model:FindFirstChild("Head") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
        elseif modeIdx == 2 then
            return model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model:FindFirstChild("HumanoidRootPart")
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

        local container = Workspace:FindFirstChild("Live") or Workspace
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

                    table.insert(trackedEntities, {
                        Model = obj,
                        Humanoid = hum,
                        Root = root,
                        IsBot = isBotAttr or (linkedPlayer == nil),
                        IsTeammate = isTeammate(obj, linkedPlayer),
                        DisplayName = (linkedPlayer and linkedPlayer.DisplayName) or obj.Name,
                    })
                end
            end
        end
    end

    -- ======================================================
    -- 2. WALL CHECK & LINGKARAN FOV AIMBOT
    -- ======================================================
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.IgnoreWater = true

    local function isTargetVisible(originPos, targetPart, targetModel)
        if not state.WallCheck then return true end
        local ignoreList = {}
        if player.Character then table.insert(ignoreList, player.Character) end
        if targetModel then table.insert(ignoreList, targetModel) end
        for _, fName in ipairs({ "FX", "ZoneFX", "ArenaFX", "DeployFX", "FarViewFX", "FootstepFX", "GlassShards", "Projectiles" }) do
            local f = Workspace:FindFirstChild(fName)
            if f then table.insert(ignoreList, f) end
        end
        rayParams.FilterDescendantsInstances = ignoreList

        local result = Workspace:Raycast(originPos, targetPart.Position - originPos, rayParams)
        if not result or not result.Instance then return true end
        local hit = result.Instance
        return hit:IsDescendantOf(targetModel) or CollectionService:HasTag(hit, "Glass") or (not hit.CanCollide) or (hit.Transparency >= 0.75)
    end

    local fovCircle = nil
    local fallbackFovGui = nil
    local fallbackFovStroke = nil

    if hasDrawing then
        local ok, c = pcall(Drawing.new, "Circle")
        if ok and c then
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

        local ring = Instance.new("Frame", sg)
        ring.Name = "Ring"
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.BackgroundTransparency = 1
        ring.Visible = false
        Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)

        local st = Instance.new("UIStroke", ring)
        st.Thickness = state.FovThickness
        st.Color = FOV_COLORS[state.FovColorIdx].Color
        fallbackFovStroke = st
    end

    local function updateFovVisual(centerPos, hasLockedTarget)
        local show = state.AimEnabled and state.FovVisible
        local col = hasLockedTarget and state.FovLockedColor or FOV_COLORS[state.FovColorIdx].Color

        if fovCircle then
            fovCircle.Visible = show
            if show then
                fovCircle.Position = centerPos
                fovCircle.Radius = state.FovRadius
                fovCircle.Thickness = state.FovThickness
                fovCircle.Color = col
            end
        elseif fallbackFovGui then
            local ring = fallbackFovGui:FindFirstChild("Ring")
            if ring then
                ring.Visible = show
                if show then
                    ring.Position = UDim2.fromOffset(centerPos.X, centerPos.Y)
                    ring.Size = UDim2.fromOffset(state.FovRadius * 2, state.FovRadius * 2)
                    if fallbackFovStroke then
                        fallbackFovStroke.Thickness = state.FovThickness
                        fallbackFovStroke.Color = col
                    end
                end
            end
        end
    end

    -- ======================================================
    -- 3. NO RECOIL & NO SPREAD
    -- ======================================================
    local backupWeaponProps = {}
    local RECOIL_KEYS = {
        recoil = true, recoilup = true, recoilside = true,
        verticalrecoil = true, horizontalrecoil = true,
        camerarecoil = true, camerakick = true, kick = true,
        spread = true, hipspread = true, adsspread = true,
        maxspread = true, minspread = true, bloom = true,
        recoilmin = true, recoilmax = true, sway = true
    }

    local function makeWritable(tbl)
        if type(tbl) ~= "table" then return false end
        if type(table.isfrozen) == "function" and table.isfrozen(tbl) then
            if type(setreadonly) == "function" then pcall(setreadonly, tbl, false)
            elseif type(make_writeable) == "function" then pcall(make_writeable, tbl) end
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
                    if (obj.Damage ~= nil or obj.FireRate ~= nil or obj.MagSize ~= nil or obj.Recoil ~= nil or obj.Spread ~= nil) and makeWritable(obj) then
                        for k, v in pairs(obj) do
                            if type(k) == "string" and type(v) == "number" and v > 0 and RECOIL_KEYS[k:lower()] then
                                local saved = false
                                for _, e in ipairs(backupWeaponProps) do
                                    if e.tbl == obj and e.key == k then saved = true break end
                                end
                                if not saved then
                                    table.insert(backupWeaponProps, { tbl = obj, key = k, val = v })
                                end
                                pcall(function() obj[k] = 0.01 end)
                            end
                        end
                    end
                end
            end
        else
            for _, e in ipairs(backupWeaponProps) do
                pcall(function()
                    if makeWritable(e.tbl) then e.tbl[e.key] = e.val end
                end)
            end
            table.clear(backupWeaponProps)
        end
    end

    -- ======================================================
    -- 4. SYSTEM ESP (BOT AI, PEMAIN ASLI, CHAMS & LOOT)
    -- ======================================================
    local espObjects = {}
    local lootObjects = {}

    local function removeEntityEsp(model)
        local data = espObjects[model]
        if not data then return end
        for _, dObj in ipairs({ data.Box, data.HealthBg, data.HealthBar, data.NameTag, data.Tracer }) do
            if dObj then pcall(function() dObj:Remove() end) end
        end
        if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
        espObjects[model] = nil
    end

    local function clearAllEsp()
        for model in pairs(espObjects) do removeEntityEsp(model) end
        for inst, data in pairs(lootObjects) do
            if data.Label then pcall(function() data.Label:Remove() end) end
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
    local function updateLootEsp(cam, myPos)
        if not state.LootEspEnabled then
            for inst, data in pairs(lootObjects) do
                if data.Label then pcall(function() data.Label:Remove() end) end
                lootObjects[inst] = nil
            end
            return
        end

        local now = os.clock()
        if (now - lastLootScan) >= 1.2 then
            lastLootScan = now
            local seen = {}
            for _, fName in ipairs({ "Loot", "Crates", "ChristmasSocks" }) do
                local folder = Workspace:FindFirstChild(fName)
                if folder then
                    for _, item in ipairs(folder:GetChildren()) do
                        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
                        if part then
                            seen[item] = true
                            if not lootObjects[item] then
                                local entry = { Part = part, Category = fName }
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
                    lootObjects[inst] = nil
                end
            end
        end

        for _, data in pairs(lootObjects) do
            if data.Label and data.Part and data.Part.Parent then
                local dist = (data.Part.Position - myPos).Magnitude
                if dist <= 180 then
                    local sp, onScreen = cam:WorldToViewportPoint(data.Part.Position + Vector3.new(0, 1.2, 0))
                    data.Label.Visible = onScreen and sp.Z > 0
                    if data.Label.Visible then
                        data.Label.Position = Vector2.new(sp.X, sp.Y)
                        data.Label.Text = string.format("[%s] %.0fm", data.Category, dist)
                    end
                else
                    data.Label.Visible = false
                end
            end
        end
    end

    -- ======================================================
    -- 5. LOOP RENDERSTEPPED (AIM ASSIST, ESP & TRIGGERBOT)
    -- ======================================================
    local function isAimInputActive()
        if state.AimModeIdx == 3 then return true
        elseif state.AimModeIdx == 1 then return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
        elseif state.AimModeIdx == 2 then return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) end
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
        for _, ent in ipairs(trackedEntities) do activeModels[ent.Model] = true end
        for model in pairs(espObjects) do
            if not activeModels[model] or not model.Parent then removeEntityEsp(model) end
        end

        local bestTargetPart = nil
        local bestTargetModel = nil
        local bestScreenDist = state.FovRadius
        local anyEspOn = state.BotEspEnabled or state.PlayerEspEnabled

        for _, ent in ipairs(trackedEntities) do
            local model, hum, root = ent.Model, ent.Humanoid, ent.Root
            local dist3D = (root.Position - myPos).Magnitude

            local showEsp = (not ent.IsTeammate) and (dist3D <= state.EspMaxDistance)
                and ((ent.IsBot and state.BotEspEnabled) or ((not ent.IsBot) and state.PlayerEspEnabled))

            if showEsp then
                local esp = ensureEntityEsp(model)
                local col = ent.IsBot and state.BotColor or state.PlayerColor

                if esp.Highlight then
                    esp.Highlight.Enabled = state.EspChams
                    esp.Highlight.FillColor = col
                    esp.Highlight.OutlineColor = col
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
                        esp.Box.Color = col
                        esp.Box.Position = Vector2.new(boxX, boxY)
                        esp.Box.Size = Vector2.new(boxW, boxH)
                    end

                    if esp.HealthBg and esp.HealthBar then
                        local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
                        esp.HealthBg.Visible = state.EspHealth
                        esp.HealthBar.Visible = state.EspHealth
                        if state.EspHealth then
                            local barX = boxX - 6
                            esp.HealthBg.Position = Vector2.new(barX, boxY)
                            esp.HealthBg.Size = Vector2.new(3, boxH)
                            local fillH = math.max(1, boxH * hpRatio)
                            esp.HealthBar.Color = Color3.fromRGB(255 * (1 - hpRatio), 235 * hpRatio, 70)
                            esp.HealthBar.Position = Vector2.new(barX, boxY + (boxH - fillH))
                            esp.HealthBar.Size = Vector2.new(3, fillH)
                        end
                    end

                    if esp.NameTag then
                        esp.NameTag.Visible = state.EspName or state.EspDistance
                        if esp.NameTag.Visible then
                            local prefix = ent.IsBot and "[BOT] " or ""
                            local nameStr = state.EspName and (prefix .. ent.DisplayName) or (ent.IsBot and "[BOT]" or "")
                            local distStr = state.EspDistance and string.format(" (%.0fm)", dist3D) or ""
                            esp.NameTag.Color = col
                            esp.NameTag.Position = Vector2.new(top2D.X, boxY - 16)
                            esp.NameTag.Text = nameStr .. distStr
                        end
                    end

                    if esp.Tracer then
                        esp.Tracer.Visible = state.EspTracers
                        if state.EspTracers then
                            esp.Tracer.Color = col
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

            if state.AimEnabled and (not ent.IsTeammate) and (dist3D <= state.AimMaxDistance) then
                local allowType = (state.AimTargetFilterIdx == 1)
                    or (state.AimTargetFilterIdx == 2 and not ent.IsBot)
                    or (state.AimTargetFilterIdx == 3 and ent.IsBot)
                local hasShield = state.IgnoreSpawnShield and CollectionService:HasTag(model, "SpawnShield")

                if allowType and not hasShield then
                    local tPart = resolveTargetPart(model, state.AimPartIdx)
                    if tPart then
                        local aimPos = tPart.Position
                        if state.PredictionEnabled then
                            local travel = math.clamp(dist3D / 650, 0.02, 0.35) * (state.PredictionFactor / 0.135)
                            aimPos += root.AssemblyLinearVelocity * travel
                        end
                        local sPos, onScreen = cam:WorldToViewportPoint(aimPos)
                        if onScreen and sPos.Z > 0 then
                            local sDist = (Vector2.new(sPos.X, sPos.Y) - screenCenter).Magnitude
                            if sDist <= bestScreenDist and isTargetVisible(cam.CFrame.Position, tPart, model) then
                                bestScreenDist = sDist
                                bestTargetPart = tPart
                                bestTargetModel = model
                            end
                        end
                    end
                end
            end
        end

        if not anyEspOn and next(espObjects) ~= nil then
            for model in pairs(espObjects) do removeEntityEsp(model) end
        end

        updateLootEsp(cam, myPos)
        updateFovVisual(screenCenter, bestTargetPart ~= nil)

        if state.AimEnabled and bestTargetPart and isAimInputActive() then
            local targetPos = bestTargetPart.Position
            if state.PredictionEnabled and bestTargetModel then
                local root = bestTargetModel:FindFirstChild("HumanoidRootPart") or bestTargetPart
                local dist3D = (targetPos - cam.CFrame.Position).Magnitude
                local travel = math.clamp(dist3D / 650, 0.02, 0.35) * (state.PredictionFactor / 0.135)
                targetPos += root.AssemblyLinearVelocity * travel
            end
            local desiredCF = CFrame.lookAt(cam.CFrame.Position, targetPos)
            local smooth = math.max(1, state.AimSmoothness)
            local alpha = (smooth <= 1) and 1 or math.clamp(1 - math.exp(-(60 / smooth) * dt), 0.04, 1)
            cam.CFrame = cam.CFrame:Lerp(desiredCF, alpha)
        end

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
                    local corrected = Vector3.new(curLook.X, lastCamLook.Y + (pitchDelta * 0.15), curLook.Z).Unit
                    cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + corrected)
                end
            end
            lastCamLook = cam.CFrame.LookVector
        else
            lastCamLook = nil
        end

        if state.TriggerbotEnabled and (os.clock() - lastTriggerTime) >= state.TriggerDelay then
            local cRay = cam:ViewportPointToRay(screenCenter.X, screenCenter.Y)
            local tParams = RaycastParams.new()
            tParams.FilterType = Enum.RaycastFilterType.Exclude
            tParams.FilterDescendantsInstances = myChar and { myChar } or {}
            local hit = Workspace:Raycast(cRay.Origin, cRay.Direction * state.AimMaxDistance, tParams)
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
    -- 6. MENU TAB DI JENDELA GAME TERPISAH
    -- ======================================================
    if ctx and ctx.CreateTab then
        local aimPage = ctx.CreateTab("Aim Combat", "🎯", 1)
        local _, aimBanner = ctx.AddInfoBanner(aimPage, "Dropzone Combat • Anti-Cheat Safe Mode")

        local function refreshAimBanner()
            if not aimBanner then return end
            local active = {}
            if state.AimEnabled then table.insert(active, "Aimbot (" .. TARGET_PARTS[state.AimPartIdx] .. ")") end
            if state.NoRecoilEnabled then table.insert(active, "No Recoil") end
            if state.TriggerbotEnabled then table.insert(active, "Triggerbot") end
            aimBanner.Text = (#active > 0) and ("Aktif: " .. table.concat(active, " • ")) or "Dropzone Combat • Anti-Cheat Safe Mode"
        end

        ctx.AddSectionHeader(aimPage, "Aimbot & Aim Assist")
        ctx.AddToggle(aimPage, "Aktifkan Aim Assist / Aimbot", "Kunci bidikan halus ke musuh dalam lingkaran FOV", false, function(v)
            state.AimEnabled = v
            refreshAimBanner()
        end)

        addCycleSelector(aimPage, "Mode Aktivasi Aim", "Klik untuk mengganti pemicu bidikan", function()
            return ACTIVATION_MODES[state.AimModeIdx]
        end, function(dir)
            state.AimModeIdx = ((state.AimModeIdx - 1 + dir) % #ACTIVATION_MODES) + 1
        end)

        addCycleSelector(aimPage, "Prioritas Target Aim", "Targetkan Pemain Asli, Bot AI, atau Keduanya", function()
            return TARGET_FILTERS[state.AimTargetFilterIdx]
        end, function(dir)
            state.AimTargetFilterIdx = ((state.AimTargetFilterIdx - 1 + dir) % #TARGET_FILTERS) + 1
        end)

        addCycleSelector(aimPage, "Bagian Tubuh Target", "Titik kunci bidikan pada model target", function()
            return TARGET_PARTS[state.AimPartIdx]
        end, function(dir)
            state.AimPartIdx = ((state.AimPartIdx - 1 + dir) % #TARGET_PARTS) + 1
            refreshAimBanner()
        end)

        if ctx.AddSlider then
            ctx.AddSlider(aimPage, "Kehalusan Bidikan (Smoothness)", 1, 20, state.AimSmoothness, "", function(val)
                state.AimSmoothness = val
            end)
            ctx.AddSlider(aimPage, "Jarak Maksimal Aimbot", 50, 600, state.AimMaxDistance, "m", function(val)
                state.AimMaxDistance = val
            end)
        end

        ctx.AddSectionHeader(aimPage, "Lingkaran FOV Aimbot")
        ctx.AddToggle(aimPage, "Tampilkan Lingkaran FOV", "Tampilkan area tangkap bidikan di tengah layar", true, function(v)
            state.FovVisible = v
        end)

        if ctx.AddSlider then
            ctx.AddSlider(aimPage, "Ukuran Radius FOV", 30, 420, state.FovRadius, " px", function(val)
                state.FovRadius = val
            end)
        end

        addCycleSelector(aimPage, "Warna Lingkaran FOV", "Ganti warna garis lingkaran bidik", function()
            return FOV_COLORS[state.FovColorIdx].Name
        end, function(dir)
            state.FovColorIdx = ((state.FovColorIdx - 1 + dir) % #FOV_COLORS) + 1
        end)

        ctx.AddSectionHeader(aimPage, "Filter & Kontrol Senjata")
        ctx.AddToggle(aimPage, "Wall Check (Cek Dinding)", "Hanya mengunci musuh yang terlihat langsung", true, function(v)
            state.WallCheck = v
        end)
        ctx.AddToggle(aimPage, "Team / Squad Check", "Abaikan rekan satu skuad agar tidak terkunci", true, function(v)
            state.TeamCheck = v
        end)
        ctx.AddToggle(aimPage, "Prediksi Gerak Proyektil", "Kompensasi arah lari target jarak jauh", true, function(v)
            state.PredictionEnabled = v
        end)
        ctx.AddToggle(aimPage, "No Recoil & No Spread", "Hilangkan hentakan senjata & perkecil sebaran peluru", false, function(v)
            state.NoRecoilEnabled = v
            applyNoRecoilPatch(v)
            refreshAimBanner()
        end)
        ctx.AddToggle(aimPage, "Triggerbot (Auto-Fire)", "Tembak otomatis saat crosshair tepat mengenai musuh", false, function(v)
            state.TriggerbotEnabled = v
            refreshAimBanner()
        end)

        -- TAB 2: ESP & BOT
        local espPage = ctx.CreateTab("ESP & Radar", "👁️", 2)
        local _, espBanner = ctx.AddInfoBanner(espPage, "Pemindai Live Entity (Bot AI & Pemain Asli)")

        local espTimer = 0
        trackConn(RunService.Heartbeat:Connect(function(dt)
            espTimer += dt
            if espTimer >= 1.0 and espBanner then
                espTimer = 0
                local bots, plrs = 0, 0
                for _, ent in ipairs(trackedEntities) do
                    if not ent.IsTeammate then
                        if ent.IsBot then bots += 1 else plrs += 1 end
                    end
                end
                espBanner.Text = string.format("Terdeteksi: %d Pemain Musuh • %d Bot AI", plrs, bots)
            end
        end))

        ctx.AddSectionHeader(espPage, "Deteksi Entitas Tempur")
        ctx.AddToggle(espPage, "ESP Bot AI (Oranye)", "Tampilkan posisi, kotak, HP, & Chams seluruh Bot AI", false, function(v)
            state.BotEspEnabled = v
        end)
        ctx.AddToggle(espPage, "ESP Pemain Asli (Merah)", "Tampilkan posisi, kotak, HP, & Chams pemain musuh", false, function(v)
            state.PlayerEspEnabled = v
        end)
        ctx.AddToggle(espPage, "ESP Loot, Crate & Kaos Kaki", "Tampilkan senjata lantai, peti suplai, & item event", false, function(v)
            state.LootEspEnabled = v
        end)

        ctx.AddSectionHeader(espPage, "Komponen Visual ESP")
        ctx.AddToggle(espPage, "Chams / Wallhack Glow", "Sorot siluet tubuh Bot & Pemain tembus dinding", true, function(v)
            state.EspChams = v
        end)
        ctx.AddToggle(espPage, "Kotak ESP (2D Box)", "Kotak pembatas di sekeliling target", true, function(v)
            state.EspBox = v
        end)
        ctx.AddToggle(espPage, "Bar HP (Health Bar)", "Indikator sisa darah target di samping kotak", true, function(v)
            state.EspHealth = v
        end)
        ctx.AddToggle(espPage, "Label Nama [BOT] & Jarak", "Tampilkan tag [BOT] / Nama Pemain beserta jarak meter", true, function(v)
            state.EspName = v
            state.EspDistance = v
        end)
        ctx.AddToggle(espPage, "Garis Tracer (Snaplines)", "Tarik garis dari bawah layar menuju setiap target", false, function(v)
            state.EspTracers = v
        end)
    end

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
            if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
            if fallbackFovGui then pcall(function() fallbackFovGui:Destroy() end) fallbackFovGui = nil end
            for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
        end)
    end
end
