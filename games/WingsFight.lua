--[[
    ==========================================================
    PAPMA KEUH MODULE — WINGS FIGHT (PLACE ID: 88661816960259)
    Fitur:
    1. Auto Shoot    : Pure Front Auto-Shoot (tanpa Auto-Aim).
                       Siapa pun musuh yang terdeteksi di depan
                       (jarak dekat maupun jauh) otomatis ditembak
                       tanpa tekan tombol API & kena bagian mana saja.
    2. Airplanes ESP : Nama Player aktif (biru) & Bot (BOT) (oranye)
                       beserta jarak meter (m).
    ==========================================================
]]

return function(ctx)
    local Players = game:GetService("Players")
    local RunService = game:GetService("RunService")
    local Workspace = game:GetService("Workspace")
    local UserInputService = game:GetService("UserInputService")
    local GuiService = game:GetService("GuiService")
    local CoreGui = game:GetService("CoreGui")

    local player = ctx.Player or Players.LocalPlayer

    local state = {
        AutoShootEnabled = false,
        EspEnabled = true,
    }

    local COLOR_PLAYER_BLUE = Color3.fromRGB(30, 175, 255)
    local COLOR_BOT_ORANGE  = Color3.fromRGB(255, 170, 35)
    local STUDS_TO_METERS   = 0.28

    -- Koridor deteksi musuh di depan pesawat (berfungsi dari jarak sangat dekat hingga jauh)
    local FRONT_MIN_DOT       = 0.80  -- ~36 derajat di depan moncong pesawat
    local CLOSE_RANGE_STUDS   = 260   -- ~72 meter: deteksi super responsif saat berpapasan dekat
    local MAX_SHOOT_STUDS     = 4500  -- ~1.260 meter jarak tembak maksimal

    local inArenaStreak = 0
    local isFiringActive = false
    local activeFireObj = nil
    local activeTouchPos = nil
    local lastMaintainTime = 0

    -- State bersama untuk registrasi hit bagian pesawat mana saja saat menembak musuh di depan
    local sharedEnv = (getgenv and getgenv()) or _G
    sharedEnv._PK_WF_State = state
    sharedEnv._PK_WF_FrontEnemy = nil
    sharedEnv._PK_WF_InArena = false
    sharedEnv._PK_WF_Firing = false

    -- ======================================================
    -- DETEKSI TOMBOL "API" (MOBILE) & STATE SENJATA LOKAL
    -- ======================================================
    local cachedFireObj = nil
    local cachedGunTables = {}
    local lastGcScanTime = 0

    local FIRE_WORDS = {
        ["api"] = true, ["fire"] = true, ["shoot"] = true,
        ["tembak"] = true, ["attack"] = true, ["gun"] = true, ["primary"] = true,
    }

    local EXCLUDED_WORDS = {
        "touchcontrolframe", "thumbstick", "dynamicthumbstick",
        "topbar", "papmakeuh", "roket", "rocket", "missile",
        "muat", "reload", "fight", "battle", "bertarung",
        "play", "start", "match", "hangar", "close", "exit",
        "leave", "menu", "setting", "shop", "buy", "chat",
        "map", "camera", "zoom", "jump", "brake", "throttle",
        "steer", "pause", "respawn", "task", "skor", "score"
    }

    local function containsExcludedWord(str)
        local low = str:lower()
        for _, bad in ipairs(EXCLUDED_WORDS) do
            if low:find(bad, 1, true) then
                return true
            end
        end
        return false
    end

    local function isInsideExcludedTree(inst)
        local cur = inst.Parent
        while cur and cur ~= game do
            if containsExcludedWord(cur.Name) then
                return true
            end
            cur = cur.Parent
        end
        return false
    end

    local function gatherGuiTexts(guiObj)
        local texts = { guiObj.Name:lower() }
        if (guiObj:IsA("TextButton") or guiObj:IsA("TextLabel")) and type(guiObj.Text) == "string" then
            table.insert(texts, guiObj.Text:lower())
        end
        for _, desc in ipairs(guiObj:GetDescendants()) do
            if (desc:IsA("TextLabel") or desc:IsA("TextButton")) and type(desc.Text) == "string" then
                table.insert(texts, desc.Text:lower())
            end
        end
        local parent = guiObj.Parent
        if parent and not parent:IsA("ScreenGui") and not parent:IsA("PlayerGui") then
            table.insert(texts, parent.Name:lower())
            for _, sib in ipairs(parent:GetChildren()) do
                if (sib:IsA("TextLabel") or sib:IsA("TextButton")) and type(sib.Text) == "string" then
                    table.insert(texts, sib.Text:lower())
                end
            end
        end
        return table.concat(texts, " ")
    end

    local function isGuiActuallyVisible(guiObj)
        local cur = guiObj
        while cur and cur ~= game do
            if cur:IsA("GuiObject") and not cur.Visible then
                return false
            elseif cur:IsA("ScreenGui") and not cur.Enabled then
                return false
            end
            cur = cur.Parent
        end
        return true
    end

    local function findFireGuiInTree(rootInst, vp)
        if not rootInst then return nil, 0 end
        local bestObj = nil
        local bestScore = 0

        for _, desc in ipairs(rootInst:GetDescendants()) do
            if desc:IsA("GuiObject") and isGuiActuallyVisible(desc) then
                local isInteractiveType = desc:IsA("ImageButton")
                    or desc:IsA("TextButton")
                    or desc:IsA("ImageLabel")
                    or desc:IsA("Frame")

                if isInteractiveType then
                    local sz = desc.AbsoluteSize
                    if sz.X >= 38 and sz.Y >= 38 and sz.X <= 220 and sz.Y <= 220 and not isInsideExcludedTree(desc) then
                        local combined = gatherGuiTexts(desc)
                        if not containsExcludedWord(combined) then
                            local center = desc.AbsolutePosition + (sz * 0.5)
                            -- Tombol API merah selalu berada di area kanan bawah layar
                            if center.X >= vp.X * 0.76 and center.Y >= vp.Y * 0.60 then
                                local score = 20
                                if desc:IsA("ImageButton") or desc:IsA("TextButton") then
                                    score += 25
                                end
                                for word in combined:gmatch("%a+") do
                                    if FIRE_WORDS[word] then
                                        score += 70
                                    end
                                end
                                -- Posisi paling pojok kanan bawah dengan ukuran tombol besar
                                if center.X >= vp.X * 0.84 and center.Y >= vp.Y * 0.72 then
                                    score += 30
                                end
                                if sz.X >= 58 and sz.Y >= 58 then
                                    score += 15
                                end

                                if score > bestScore then
                                    bestScore = score
                                    bestObj = desc
                                end
                            end
                        end
                    end
                end
            end
        end

        return bestObj, bestScore
    end

    local function getMobileFireGui()
        if cachedFireObj and cachedFireObj.Parent and isGuiActuallyVisible(cachedFireObj) then
            return cachedFireObj
        end
        cachedFireObj = nil

        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)

        local pg = player:FindFirstChildOfClass("PlayerGui")
        local pgObj, pgScore = findFireGuiInTree(pg, vp)

        local caGui = CoreGui:FindFirstChild("ContextActionGui")
        local caObj, caScore = findFireGuiInTree(caGui, vp)

        local chosen = (caScore > pgScore) and caObj or pgObj
        local topScore = math.max(pgScore, caScore)

        if chosen and topScore >= 45 then
            cachedFireObj = chosen
            return chosen
        end
        return nil
    end

    local function getScreenCenterOfGui(guiObj)
        local sg = guiObj:FindFirstAncestorOfClass("ScreenGui")
        local inset = (sg and not sg.IgnoreGuiInset) and GuiService:GetGuiInset() or Vector2.zero
        local cx = math.floor(guiObj.AbsolutePosition.X + (guiObj.AbsoluteSize.X * 0.5) + inset.X)
        local cy = math.floor(guiObj.AbsolutePosition.Y + (guiObj.AbsoluteSize.Y * 0.5) + inset.Y)
        return cx, cy
    end

    -- Pemindai tabel senjata lokal di memori (untuk eksekutor yang memblokir VirtualInputManager)
    local GUN_FIRE_BOOL_KEYS = {
        "IsFiring", "Firing", "Shooting", "IsShooting", "isFiring", "firing", "shooting",
        "TriggerDown", "FireHeld", "PrimaryFiring", "GunFiring", "MouseDown", "ButtonDown"
    }
    local GUN_CONTEXT_KEYS = {
        "Ammo", "MaxAmmo", "FireRate", "RPM", "Overheat", "Heat",
        "BulletSpeed", "Spread", "Reloading", "Cooldown", "Gun", "Weapon", "Damage"
    }

    local function refreshGunStateTables()
        local now = os.clock()
        if (now - lastGcScanTime) < 3.0 and #cachedGunTables > 0 then
            return
        end
        lastGcScanTime = now

        if type(getgc) ~= "function" then
            return
        end

        local found = {}
        local ok, gcList = pcall(getgc, true)
        if not ok or type(gcList) ~= "table" then
            return
        end

        local checked = 0
        for _, obj in ipairs(gcList) do
            if type(obj) == "table" then
                checked += 1
                if checked > 10000 then
                    break
                end

                local fireKeyFound = nil
                for _, fk in ipairs(GUN_FIRE_BOOL_KEYS) do
                    if type(rawget(obj, fk)) == "boolean" then
                        fireKeyFound = fk
                        break
                    end
                end

                if fireKeyFound then
                    local hasGunContext = false
                    for _, ck in ipairs(GUN_CONTEXT_KEYS) do
                        if rawget(obj, ck) ~= nil then
                            hasGunContext = true
                            break
                        end
                    end
                    if hasGunContext then
                        table.insert(found, { tbl = obj, key = fireKeyFound })
                    end
                end
            end
        end

        if #found > 0 then
            cachedGunTables = found
        end
    end

    local function setLocalGunFiringState(shouldFire, localPlane)
        for i = #cachedGunTables, 1, -1 do
            local entry = cachedGunTables[i]
            if type(entry.tbl) == "table" and type(rawget(entry.tbl, entry.key)) == "boolean" then
                pcall(function()
                    entry.tbl[entry.key] = shouldFire
                end)
            else
                table.remove(cachedGunTables, i)
            end
        end

        local targets = { localPlane, player.Character }
        for _, rootInst in ipairs(targets) do
            if rootInst and rootInst.Parent then
                for _, key in ipairs(GUN_FIRE_BOOL_KEYS) do
                    if type(rootInst:GetAttribute(key)) == "boolean" then
                        pcall(function() rootInst:SetAttribute(key, shouldFire) end)
                    end
                    local valObj = rootInst:FindFirstChild(key, true)
                    if valObj and valObj:IsA("BoolValue") then
                        pcall(function() valObj.Value = shouldFire end)
                    end
                end
            end
        end
    end

    local function fireConnections(signal, ...)
        local args = { ... }
        if type(getconnections) == "function" then
            local ok, conns = pcall(getconnections, signal)
            if ok and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    pcall(function() conn:Fire(table.unpack(args)) end)
                    if conn.Function then
                        pcall(conn.Function, table.unpack(args))
                    end
                end
            end
        end
        if type(firesignal) == "function" then
            pcall(firesignal, signal, table.unpack(args))
        end
    end

    local function triggerGuiPress(guiObj, tx, ty)
        if not guiObj or not guiObj.Parent then return end
        local targets = { guiObj }
        if guiObj.Parent and guiObj.Parent:IsA("GuiObject") then
            table.insert(targets, guiObj.Parent)
        end
        for _, child in ipairs(guiObj:GetChildren()) do
            if child:IsA("GuiButton") then
                table.insert(targets, child)
            end
        end

        local touchInput = {
            UserInputType = Enum.UserInputType.Touch,
            UserInputState = Enum.UserInputState.Begin,
            Position = Vector3.new(tx, ty, 0),
            Delta = Vector3.zero,
            KeyCode = Enum.KeyCode.Unknown,
        }

        for _, obj in ipairs(targets) do
            fireConnections(obj.InputBegan, touchInput)
            if obj:IsA("GuiButton") then
                fireConnections(obj.MouseButton1Down, tx, ty)
                fireConnections(obj.Activated)
            end
        end
    end

    local function triggerGuiRelease(guiObj, tx, ty)
        if not guiObj or not guiObj.Parent then return end
        local targets = { guiObj }
        if guiObj.Parent and guiObj.Parent:IsA("GuiObject") then
            table.insert(targets, guiObj.Parent)
        end
        for _, child in ipairs(guiObj:GetChildren()) do
            if child:IsA("GuiButton") then
                table.insert(targets, child)
            end
        end

        local touchEnd = {
            UserInputType = Enum.UserInputType.Touch,
            UserInputState = Enum.UserInputState.End,
            Position = Vector3.new(tx, ty, 0),
            Delta = Vector3.zero,
            KeyCode = Enum.KeyCode.Unknown,
        }

        for _, obj in ipairs(targets) do
            fireConnections(obj.InputEnded, touchEnd)
            if obj:IsA("GuiButton") then
                fireConnections(obj.MouseButton1Up, tx, ty)
            end
        end
    end

    local function startFrontAutoShoot(localPlane)
        local now = os.clock()
        local fireGui = getMobileFireGui()
        local cam = Workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)

        local tx, ty
        if fireGui then
            tx, ty = getScreenCenterOfGui(fireGui)
        else
            tx = math.floor(vp.X * 0.91)
            ty = math.floor(vp.Y * 0.85)
        end

        refreshGunStateTables()
        setLocalGunFiringState(true, localPlane)

        if not isFiringActive then
            isFiringActive = true
            activeFireObj = fireGui
            activeTouchPos = Vector2.new(tx, ty)
            lastMaintainTime = now

            if fireGui then
                triggerGuiPress(fireGui, tx, ty)
            end

            -- Gunakan pointer ID 1 agar tidak memutus analog kiri (pointer ID 0) di Android
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendTouchEvent(1, Enum.UserInputState.Begin.Value, tx, ty)
            end)

            if not UserInputService.TouchEnabled and type(mouse1press) == "function" then
                pcall(mouse1press)
            end

            local char = player.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            if tool then
                pcall(function() tool:Activate() end)
            end
            return
        end

        -- Jaga tembakan tetap aktif selama musuh masih terdeteksi di depan
        if (now - lastMaintainTime) >= 0.20 then
            lastMaintainTime = now
            if fireGui and fireGui:IsA("GuiButton") then
                fireConnections(fireGui.Activated)
            end
            local char = player.Character
            local tool = char and char:FindFirstChildOfClass("Tool")
            if tool then
                pcall(function() tool:Activate() end)
            end
        end
    end

    local function stopFrontAutoShoot(localPlane)
        setLocalGunFiringState(false, localPlane)

        if not isFiringActive and not activeFireObj and not activeTouchPos then
            return
        end
        isFiringActive = false

        local obj = activeFireObj
        local pos = activeTouchPos
        activeFireObj = nil
        activeTouchPos = nil

        local tx = pos and pos.X or 0
        local ty = pos and pos.Y or 0

        if obj then
            triggerGuiRelease(obj, tx, ty)
        end

        if pos then
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                vim:SendTouchEvent(1, Enum.UserInputState.End.Value, tx, ty)
            end)
        end

        if type(mouse1release) == "function" then
            pcall(mouse1release)
        end
    end

    -- ======================================================
    -- PEMETAAN PESAWAT LOKAL (3RD-PERSON CAMERA) & ARENA
    -- ======================================================
    local AIRCRAFT_PART_HINTS = {
        "fuselage", "propeller", "wing", "leftwing", "rightwing",
        "tail", "engine", "cockpit", "hitbox", "body", "main", "nose"
    }

    local IGNORED_FOLDER_NAMES = {
        terrain = true, camera = true, map = true, islands = true,
        rocks = true, clouds = true, effects = true, debris = true,
        bullets = true, projectiles = true, particles = true, lobby = true
    }

    local function getTopModel(inst)
        if not inst then return nil end
        local current = inst:IsA("Model") and inst or inst:FindFirstAncestorOfClass("Model")
        while current and current.Parent and current.Parent ~= Workspace do
            if current.Parent:IsA("Folder") and IGNORED_FOLDER_NAMES[current.Parent.Name:lower()] then
                break
            end
            local upper = current.Parent:FindFirstAncestorOfClass("Model")
            if upper then
                current = upper
            else
                break
            end
        end
        return current
    end

    local function getModelMainPart(model)
        if not model or not model.Parent then
            return nil
        end
        if model.PrimaryPart and model.PrimaryPart.Parent then
            return model.PrimaryPart
        end
        local preferred = { "Engine", "Fuselage", "Hitbox", "Body", "Main", "Cockpit", "HumanoidRootPart", "Seat", "VehicleSeat" }
        for _, pName in ipairs(preferred) do
            local found = model:FindFirstChild(pName, true)
            if found and found:IsA("BasePart") then
                return found
            end
        end
        return model:FindFirstChildWhichIsA("BasePart", true)
    end

    local function getAnyHittablePart(model, fallbackRoot)
        if not model or not model.Parent then
            return fallbackRoot
        end
        local parts = {}
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("BasePart") and desc.CanQuery ~= false and desc.Transparency < 1 then
                table.insert(parts, desc)
            end
        end
        if #parts > 0 then
            return parts[math.random(1, #parts)]
        end
        return fallbackRoot
    end

    local function hasAircraftStructure(model)
        if not model or not model:IsA("Model") then
            return false
        end

        if model:FindFirstChildWhichIsA("VehicleSeat", true) or model:FindFirstChildWhichIsA("Seat", true) then
            return true
        end

        local lowerModelName = model.Name:lower()
        if lowerModelName:find("bot", 1, true)
            or lowerModelName:find("plane", 1, true)
            or lowerModelName:find("aircraft", 1, true)
            or lowerModelName:find("fighter", 1, true)
            or lowerModelName:find("bomber", 1, true)
        then
            return true
        end

        if model:GetAttribute("IsBot") ~= nil
            or model:GetAttribute("Health") ~= nil
            or model:GetAttribute("HP") ~= nil
            or model:GetAttribute("MaxHealth") ~= nil
            or model:GetAttribute("Owner") ~= nil
            or model:GetAttribute("Pilot") ~= nil
        then
            return true
        end

        local matchedParts = 0
        local hasUnanchoredPart = false
        for _, desc in ipairs(model:GetDescendants()) do
            if desc:IsA("BasePart") then
                if not desc.Anchored then
                    hasUnanchoredPart = true
                end
                local pName = desc.Name:lower()
                for _, hint in ipairs(AIRCRAFT_PART_HINTS) do
                    if pName:find(hint, 1, true) then
                        matchedParts += 1
                        break
                    end
                end
                if matchedParts >= 2 and hasUnanchoredPart then
                    return true
                end
            end
        end

        return false
    end

    local function getModelOwnerPlayer(model)
        if not model then return nil end

        for _, plr in ipairs(Players:GetPlayers()) do
            if model.Name == plr.Name or model.Name == plr.DisplayName or model.Name == tostring(plr.UserId) then
                return plr
            end
        end

        local attrKeys = { "Owner", "Pilot", "Player", "Driver", "UserId", "OwnerId" }
        for _, key in ipairs(attrKeys) do
            local val = model:GetAttribute(key)
            if val ~= nil then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if val == plr.Name or val == plr.DisplayName or tostring(val) == tostring(plr.UserId) then
                        return plr
                    end
                end
            end
        end

        local valKeys = { "Owner", "Pilot", "Player", "Driver" }
        for _, key in ipairs(valKeys) do
            local obj = model:FindFirstChild(key, true)
            if obj then
                if obj:IsA("ObjectValue") and obj.Value then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if obj.Value == plr or (plr.Character and obj.Value == plr.Character) then
                            return plr
                        end
                    end
                elseif obj:IsA("StringValue") and #obj.Value > 0 then
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if obj.Value == plr.Name or obj.Value == plr.DisplayName then
                            return plr
                        end
                    end
                end
            end
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character and plr.Character:IsDescendantOf(model) then
                return plr
            end
        end

        return nil
    end

    local function resolveLocalAircraft()
        local char = player.Character
        local charRoot = char and char:FindFirstChild("HumanoidRootPart")

        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum.SeatPart then
                local m = getTopModel(hum.SeatPart)
                if m and m ~= char then
                    return m
                end
            end

            local parentModel = getTopModel(char.Parent)
            if parentModel and parentModel ~= char then
                return parentModel
            end

            if charRoot then
                local okConn, connected = pcall(function()
                    return charRoot:GetConnectedParts(true)
                end)
                if okConn and type(connected) == "table" then
                    for _, part in ipairs(connected) do
                        if part and not part:IsDescendantOf(char) then
                            local m = getTopModel(part)
                            if m and m ~= char then
                                return m
                            end
                        end
                    end
                end
            end
        end

        local cam = Workspace.CurrentCamera
        if cam and cam.CameraSubject then
            local subj = cam.CameraSubject
            if not (char and subj:IsDescendantOf(char)) then
                local m = getTopModel(subj)
                if m and m ~= char then
                    return m
                end
            end
        end

        -- Khusus Wings Fight (3rd-Person Scriptable Camera): pesawat sendiri selalu berada
        -- tepat di depan kamera pada jarak dekat (8 - 115 studs)
        if cam then
            local camPos = cam.CFrame.Position
            local camLook = cam.CFrame.LookVector
            local bestPlane = nil
            local bestCamDist = 115

            for _, child in ipairs(Workspace:GetDescendants()) do
                if child:IsA("Model") and child ~= char and hasAircraftStructure(child) then
                    local topM = getTopModel(child) or child
                    local root = getModelMainPart(topM)
                    if root and root.Parent then
                        local toModel = root.Position - camPos
                        local d = toModel.Magnitude
                        if d >= 6 and d < bestCamDist and toModel.Unit:Dot(camLook) > 0.70 then
                            bestCamDist = d
                            bestPlane = topM
                        end
                    end
                end
            end

            if bestPlane then
                return bestPlane
            end
        end

        return nil
    end

    local function isTrulyInCombatArena(localPlane)
        if not localPlane or not localPlane.Parent then
            return false
        end
        local root = getModelMainPart(localPlane)
        if not root or not root.Parent then
            return false
        end
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            return false
        end
        -- Di arena pertempuran: pesawat sedang melaju, atau pemain duduk di kokpit, atau tombol API terlihat
        local isFlyingFast = root.AssemblyLinearVelocity.Magnitude > 10
        local isSeated = (hum ~= nil and hum.SeatPart ~= nil)
        local hasFireHud = (getMobileFireGui() ~= nil)
        return isFlyingFast or isSeated or hasFireHud
    end

    local function isPlaneAlive(model, ownerPlr)
        if not model or not model.Parent then
            return false
        end

        local attrHp = model:GetAttribute("Health") or model:GetAttribute("HP")
        if type(attrHp) == "number" and attrHp <= 0 then
            return false
        end

        local valHp = model:FindFirstChild("Health", true) or model:FindFirstChild("HP", true)
        if valHp and (valHp:IsA("NumberValue") or valHp:IsA("IntValue")) and valHp.Value <= 0 then
            return false
        end

        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then
            return false
        end

        if ownerPlr and ownerPlr.Character then
            local pHum = ownerPlr.Character:FindFirstChildOfClass("Humanoid")
            if pHum and pHum.Health <= 0 then
                return false
            end
        end

        return true
    end

    local function formatBotName(rawName)
        local clean = tostring(rawName or "BOT"):match("^%s*(.-)%s*$")
        if clean == "" or clean:lower() == "bot" or clean:lower() == "ai" then
            return "BOT"
        end
        clean = clean:gsub("%s*%([Bb][Oo][Tt]%)%s*$", "")
        return clean .. " (BOT)"
    end

    local function collectAirplanes()
        local results = {}
        local visitedModels = {}
        local characterModels = {}

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr.Character then
                characterModels[plr.Character] = true
            end
        end

        local cam = Workspace.CurrentCamera
        local camPos = cam and cam.CFrame.Position or nil
        local camLook = cam and cam.CFrame.LookVector or nil
        local charRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
        local localPlane = resolveLocalAircraft()

        local function inspectModel(model)
            if not model or visitedModels[model] or characterModels[model] or model == localPlane then
                return
            end
            visitedModels[model] = true

            local root = getModelMainPart(model)
            if not root or not root.Parent then
                return
            end

            local ownerPlr = getModelOwnerPlayer(model)

            if ownerPlr == player then
                localPlane = model
                return
            end
            if charRoot and (root.Position - charRoot.Position).Magnitude < 30 then
                localPlane = model
                return
            end
            -- Jangan pernah menganggap pesawat sendiri tepat di depan kamera sebagai musuh
            if not ownerPlr and camPos and camLook then
                local toRoot = root.Position - camPos
                if toRoot.Magnitude < 95 and toRoot.Unit:Dot(camLook) > 0.72 then
                    if not localPlane then
                        localPlane = model
                    end
                    return
                end
            end

            if not ownerPlr and not hasAircraftStructure(model) then
                return
            end

            if not isPlaneAlive(model, ownerPlr) then
                return
            end

            if ownerPlr then
                local sameTeam = (player.Team ~= nil)
                    and (ownerPlr.Team ~= nil)
                    and (ownerPlr.Team == player.Team)

                local displayName = (ownerPlr.DisplayName and #ownerPlr.DisplayName > 0)
                    and ownerPlr.DisplayName
                    or ownerPlr.Name

                table.insert(results, {
                    Key = "PLR_" .. tostring(ownerPlr.UserId),
                    DisplayName = displayName,
                    Owner = ownerPlr,
                    IsBot = false,
                    SameTeam = sameTeam,
                    Model = model,
                    Root = root,
                })
            else
                local botTeam = model:GetAttribute("Team")
                local sameTeam = (player.Team ~= nil)
                    and (botTeam ~= nil)
                    and (tostring(botTeam) == tostring(player.Team.Name))

                table.insert(results, {
                    Key = "BOT_" .. tostring(model:GetDebugId()),
                    DisplayName = formatBotName(model.Name),
                    Owner = nil,
                    IsBot = true,
                    SameTeam = sameTeam,
                    Model = model,
                    Root = root,
                })
            end
        end

        local function scanContainer(container, depth)
            if not container or depth > 3 then
                return
            end
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("Model") then
                    inspectModel(child)
                elseif child:IsA("Folder") and not IGNORED_FOLDER_NAMES[child.Name:lower()] then
                    scanContainer(child, depth + 1)
                end
            end
        end

        scanContainer(Workspace, 1)
        return results, localPlane
    end

    -- ======================================================
    -- JAMINAN PELURU MENGENAI BAGIAN MANA SAJA MUSUH DI DEPAN
    -- (Hanya aktif saat musuh SUDAH terdeteksi di depan pesawat)
    -- ======================================================
    if not sharedEnv._PK_WF_BulletAssuranceInstalled then
        sharedEnv._PK_WF_BulletAssuranceInstalled = true
        pcall(function()
            if type(hookmetamethod) == "function" and type(getnamecallmethod) == "function" then
                local oldNamecall
                oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                    local method = getnamecallmethod()
                    local st = sharedEnv._PK_WF_State
                    local frontEnemy = sharedEnv._PK_WF_FrontEnemy
                    local inArena = sharedEnv._PK_WF_InArena
                    local firing = sharedEnv._PK_WF_Firing

                    if not checkcaller() and st and st.AutoShootEnabled and inArena and firing and frontEnemy and self == Workspace then
                        if method == "Raycast" then
                            local origin, direction, rayParams = ...
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 1 then
                                local hitPart = getAnyHittablePart(frontEnemy.Model, frontEnemy.Root)
                                if hitPart and hitPart.Parent then
                                    local toPart = hitPart.Position - origin
                                    if toPart.Magnitude > 0.5 then
                                        local rayDir = toPart.Unit * math.max(direction.Magnitude, toPart.Magnitude + 30)
                                        return oldNamecall(self, origin, rayDir, rayParams)
                                    end
                                end
                            end
                        elseif method == "Spherecast" then
                            local origin, radius, direction, rayParams = ...
                            if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and direction.Magnitude > 1 then
                                local hitPart = getAnyHittablePart(frontEnemy.Model, frontEnemy.Root)
                                if hitPart and hitPart.Parent then
                                    local toPart = hitPart.Position - origin
                                    if toPart.Magnitude > 0.5 then
                                        local rayDir = toPart.Unit * math.max(direction.Magnitude, toPart.Magnitude + 30)
                                        return oldNamecall(self, origin, radius, rayDir, rayParams)
                                    end
                                end
                            end
                        end
                    end

                    return oldNamecall(self, ...)
                end)
            end
        end)
    end

    -- ======================================================
    -- ANTARMUKA TAB MENU
    -- ======================================================
    local page = ctx.CreateTab("Wings Fight", "✈️", 10)

    local _, statusBannerLbl = ctx.AddInfoBanner(
        page,
        "Wings Fight • Pure Front Auto-Shoot (Jarak Dekat & Jauh) Siap.",
        ctx.Theme.AccentDark,
        ctx.Theme.Accent
    )

    ctx.AddSectionHeader(page, "Wings Fight")

    ctx.AddToggle(page, "Auto Shoot", "Otomatis menembak siapa pun di depan pesawat (tanpa tombol API)", false, function(v)
        state.AutoShootEnabled = v
        sharedEnv._PK_WF_State = state
        if not v then
            inArenaStreak = 0
            sharedEnv._PK_WF_InArena = false
            sharedEnv._PK_WF_FrontEnemy = nil
            sharedEnv._PK_WF_Firing = false
            stopFrontAutoShoot(nil)
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.Accent
                statusBannerLbl.Text = "Auto Shoot: Nonaktif • Airplanes ESP berjalan."
            end
        end
    end)

    ctx.AddToggle(page, "Airplanes ESP", "Tampilkan nama Player (biru) & Bot (BOT) beserta jarak (m)", true, function(v)
        state.EspEnabled = v
    end)

    -- ======================================================
    -- SISTEM AIRPLANES ESP (NAMA + JARAK METER + HIGHLIGHT)
    -- ======================================================
    local espFolder = Instance.new("Folder")
    espFolder.Name = "PK_WingsFight_AirplanesESP"
    local okEsp = pcall(function() espFolder.Parent = CoreGui end)
    if not okEsp or not espFolder.Parent then
        espFolder.Parent = player:WaitForChild("PlayerGui")
    end

    local espCache = {}

    local function removeEspItem(key)
        local item = espCache[key]
        if item then
            if item.Billboard then pcall(function() item.Billboard:Destroy() end) end
            if item.Highlight then pcall(function() item.Highlight:Destroy() end) end
            espCache[key] = nil
        end
    end

    local function updateAirplanesEsp(planes, localPlane)
        if not state.EspEnabled then
            for key in pairs(espCache) do
                removeEspItem(key)
            end
            return
        end

        local cam = Workspace.CurrentCamera
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position)
            or (cam and cam.CFrame.Position)
            or Vector3.zero

        local activeKeys = {}

        for _, unit in ipairs(planes) do
            if unit.Root and unit.Root.Parent and unit.Model and unit.Model.Parent then
                activeKeys[unit.Key] = true
                local item = espCache[unit.Key]

                if not item then
                    local bb = Instance.new("BillboardGui")
                    bb.Name = unit.Key .. "_Billboard"
                    bb.AlwaysOnTop = true
                    bb.MaxDistance = math.huge
                    bb.Size = UDim2.new(0, 200, 0, 32)
                    bb.StudsOffset = Vector3.new(0, 6.5, 0)
                    bb.ResetOnSpawn = false
                    bb.Parent = espFolder

                    local nameLbl = Instance.new("TextLabel", bb)
                    nameLbl.Name = "NameText"
                    nameLbl.Position = UDim2.new(0, 0, 0, 0)
                    nameLbl.Size = UDim2.new(1, 0, 0, 16)
                    nameLbl.BackgroundTransparency = 1
                    nameLbl.Font = Enum.Font.GothamBlack
                    nameLbl.TextSize = 12
                    nameLbl.TextStrokeTransparency = 0
                    nameLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)

                    local distLbl = Instance.new("TextLabel", bb)
                    distLbl.Name = "DistText"
                    distLbl.Position = UDim2.new(0, 0, 0, 15)
                    distLbl.Size = UDim2.new(1, 0, 0, 15)
                    distLbl.BackgroundTransparency = 1
                    distLbl.Font = Enum.Font.GothamBold
                    distLbl.TextSize = 11
                    distLbl.TextStrokeTransparency = 0
                    distLbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)

                    local hl = Instance.new("Highlight")
                    hl.Name = unit.Key .. "_Highlight"
                    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                    hl.FillTransparency = 0.72
                    hl.OutlineTransparency = 0.05
                    hl.Parent = espFolder

                    item = {
                        Billboard = bb,
                        NameLabel = nameLbl,
                        DistLabel = distLbl,
                        Highlight = hl,
                    }
                    espCache[unit.Key] = item
                end

                local color = unit.IsBot and COLOR_BOT_ORANGE or COLOR_PLAYER_BLUE
                local studsDist = (unit.Root.Position - originPos).Magnitude
                local metersDist = math.floor((studsDist * STUDS_TO_METERS) + 0.5)

                item.Billboard.Adornee = unit.Root
                item.NameLabel.Text = unit.DisplayName
                item.NameLabel.TextColor3 = color
                item.DistLabel.Text = tostring(metersDist) .. " m"
                item.DistLabel.TextColor3 = color

                item.Highlight.Enabled = true
                item.Highlight.Adornee = unit.Model
                item.Highlight.FillColor = color
                item.Highlight.OutlineColor = color
            end
        end

        for key in pairs(espCache) do
            if not activeKeys[key] then
                removeEspItem(key)
            end
        end
    end

    -- ======================================================
    -- DETEKSI MUSUH DI DEPAN PESAWAT (TERMASUK JARAK SANGAT DEKAT)
    -- ======================================================
    local function findEnemyInFront(planes, localPlane, cam)
        local localRoot = localPlane and getModelMainPart(localPlane) or nil
        local originPos = (localRoot and localRoot.Position) or cam.CFrame.Position
        local camPos = cam.CFrame.Position
        local camForward = cam.CFrame.LookVector
        local planeForward = localRoot and localRoot.CFrame.LookVector or camForward

        local vp = cam.ViewportSize
        local screenCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
        local maxReticleRadius = math.min(vp.X, vp.Y) * 0.34

        local bestEnemy = nil
        local bestDist = math.huge

        for _, unit in ipairs(planes) do
            if not unit.SameTeam and unit.Model ~= localPlane and unit.Root and unit.Root.Parent then
                -- Cek titik pusat dan bagian terdekat (sayap/ekor/hidung) agar jarak dekat tetap terdeteksi
                local checkPositions = { unit.Root.Position }
                local okBox, boxCFrame = pcall(function() return unit.Model:GetBoundingBox() end)
                if okBox and boxCFrame then
                    table.insert(checkPositions, boxCFrame.Position)
                end

                local matchedEnemy = false
                local closestDist = math.huge

                for _, targetPos in ipairs(checkPositions) do
                    local dist = (targetPos - originPos).Magnitude
                    if dist >= 1 and dist <= MAX_SHOOT_STUDS then
                        closestDist = math.min(closestDist, dist)
                        local dirFromCam = (targetPos - camPos).Unit
                        local dirFromPlane = (targetPos - originPos).Unit
                        local dotCam = dirFromCam:Dot(camForward)
                        local dotPlane = dirFromPlane:Dot(planeForward)

                        local screenPos, onScreen = cam:WorldToViewportPoint(targetPos)
                        local radialPx = onScreen
                            and (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                            or math.huge

                        -- Pada jarak sangat dekat (< 72 m), perluas toleransi sudut di depan moncong pesawat
                        local minDotRequired = (dist <= CLOSE_RANGE_STUDS) and 0.65 or FRONT_MIN_DOT
                        local maxRadiusRequired = (dist <= CLOSE_RANGE_STUDS) and (maxReticleRadius * 1.35) or maxReticleRadius

                        local isInFront = (dotCam >= minDotRequired or dotPlane >= minDotRequired)
                            or (onScreen and screenPos.Z > 0 and radialPx <= maxRadiusRequired)

                        if isInFront then
                            matchedEnemy = true
                        end
                    end
                end

                if matchedEnemy and closestDist < bestDist then
                    bestDist = closestDist
                    bestEnemy = unit
                end
            end
        end

        return bestEnemy, bestDist
    end

    -- ======================================================
    -- LOOP UTAMA: AIRPLANES ESP & PURE FRONT AUTO-SHOOT
    -- ======================================================
    local espTimer = 0

    ctx.TrackConnection(RunService.Heartbeat:Connect(function(dt)
        local planes, localPlane = collectAirplanes()

        espTimer += dt
        if espTimer >= 0.08 then
            espTimer = 0
            updateAirplanesEsp(planes, localPlane)
        end

        if not state.AutoShootEnabled then
            inArenaStreak = 0
            sharedEnv._PK_WF_InArena = false
            sharedEnv._PK_WF_FrontEnemy = nil
            sharedEnv._PK_WF_Firing = false
            stopFrontAutoShoot(localPlane)
            return
        end

        if not isTrulyInCombatArena(localPlane) then
            inArenaStreak = 0
            sharedEnv._PK_WF_InArena = false
            sharedEnv._PK_WF_FrontEnemy = nil
            sharedEnv._PK_WF_Firing = false
            stopFrontAutoShoot(localPlane)
            if statusBannerLbl then
                statusBannerLbl.TextColor3 = ctx.Theme.TextMuted
                statusBannerLbl.Text = "Menunggu pesawat masuk arena..."
            end
            return
        end

        inArenaStreak = math.min(inArenaStreak + 1, 1000)
        if inArenaStreak < 6 then
            sharedEnv._PK_WF_InArena = false
            sharedEnv._PK_WF_FrontEnemy = nil
            sharedEnv._PK_WF_Firing = false
            stopFrontAutoShoot(localPlane)
            return
        end

        sharedEnv._PK_WF_InArena = true

        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end

        local frontEnemy, distStuds = findEnemyInFront(planes, localPlane, cam)
        sharedEnv._PK_WF_FrontEnemy = frontEnemy

        if not frontEnemy then
            sharedEnv._PK_WF_Firing = false
            stopFrontAutoShoot(localPlane)
            if statusBannerLbl then
                local hasBtn = (getMobileFireGui() ~= nil)
                statusBannerLbl.TextColor3 = ctx.Theme.Warning
                statusBannerLbl.Text = hasBtn
                    and "Pesawat: OK • Tombol API: OK • Menunggu musuh di depan..."
                    or "Pesawat: OK • Siap menembak musuh di depan..."
            end
            return
        end

        sharedEnv._PK_WF_Firing = true
        local meters = math.floor((distStuds * STUDS_TO_METERS) + 0.5)
        if statusBannerLbl then
            statusBannerLbl.TextColor3 = ctx.Theme.Success
            statusBannerLbl.Text = string.format(
                "MENEMBAK DEPAN: %s (%d m) • Auto Shoot Aktif",
                frontEnemy.DisplayName,
                meters
            )
        end

        startFrontAutoShoot(localPlane)
    end))

    ctx.RegisterCleanup(function()
        state.AutoShootEnabled = false
        state.EspEnabled = false
        inArenaStreak = 0
        sharedEnv._PK_WF_State = state
        sharedEnv._PK_WF_InArena = false
        sharedEnv._PK_WF_FrontEnemy = nil
        sharedEnv._PK_WF_Firing = false
        stopFrontAutoShoot(nil)
        for key in pairs(espCache) do
            removeEspItem(key)
        end
        if espFolder and espFolder.Parent then
            pcall(function() espFolder:Destroy() end)
        end
    end)
end
