-- ProjectX_Chambered.lua
-- Aim assist / ESP / team check hub for CHAMBERED. Built for phone first, works on PC too.
--
-- Conservative Luau on purpose (no type annotations, no compound operators, no if-expressions),
-- so it also compiles on older mobile executors.
--
-- NOT verified in the real game (needs one real run): how CHAMBERED exposes teams, how its guns fire,
-- and what its anti-cheat does. Use the TEAM tab "Probe" button to see what the game exposes.

local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- If startup fails, show the reason on screen (phones often have no console).
local function reportBootError(message)
    warn("[ProjectX] failed to start: " .. tostring(message))
    pcall(function()
        local gui = Instance.new("ScreenGui")
        gui.Name = "ProjectXError"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 2000
        gui.Parent = playerGui
        local box = Instance.new("TextButton")
        box.AnchorPoint = Vector2.new(0.5, 0)
        box.Position = UDim2.new(0.5, 0, 0, 16)
        box.Size = UDim2.new(0.9, 0, 0, 170)
        box.BackgroundColor3 = Color3.fromRGB(60, 20, 24)
        box.BorderSizePixel = 0
        box.AutoButtonColor = false
        box.Font = Enum.Font.Code
        box.TextSize = 12
        box.TextColor3 = Color3.fromRGB(255, 200, 200)
        box.TextWrapped = true
        box.TextXAlignment = Enum.TextXAlignment.Left
        box.TextYAlignment = Enum.TextYAlignment.Top
        box.Text = "Project x failed to start (tap to close):\n" .. string.sub(tostring(message), 1, 700)
        box.Parent = gui
        box.Activated:Connect(function()
            gui:Destroy()
        end)
    end)
end

local function main()
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local TweenService = game:GetService("TweenService")
    local HttpService = game:GetService("HttpService")
    local localPlayer = player

    -- running it twice replaces the old copy instead of stacking two
    local store = (getgenv and getgenv()) or shared
    if store and store.ProjectXChamberedUnload then
        pcall(store.ProjectXChamberedUnload)
    end

    ----------------------------------------------------------------------------------------
    -- CONFIG (everything game-specific lives here)
    ----------------------------------------------------------------------------------------
    local CONFIG = {
        title = "CHAMBERED",
        saveFolder = "ProjectX",
        -- Place IDs this profile is meant for. If the Duels place has another id, add it here
        -- (the id is shown in the MORE tab and in the TEAM probe).
        places = {[89772838187511] = "CHAMBERED"},
        -- attributes tried (on the player, then on the character) when team mode is Auto
        teamAttributeNames = {"Team", "team", "TeamName", "TeamId", "Squad"},
        maxHighlights = 30, -- Roblox draws at most ~31 Highlight objects at once
    }
    local PROFILE = CONFIG.places[game.PlaceId]

    local DEFAULTS = {
        aimEnabled = true,
        aimMode = "Hold",
        aimKey = "MouseButton2",
        aimPart = "Head",
        aimStrength = 35,
        fov = 140,
        fovOrigin = "Center",
        showFov = true,
        maxDistance = 600,
        wallCheck = true,
        sticky = true,
        projectileSpeed = 0,
        reactionMs = 0,
        triggerEnabled = false,
        triggerRadius = 14,
        triggerDelayMs = 40,
        autoFire = false,
        fireDelayMs = 60,
        fireMethod = "Auto",
        espEnabled = true,
        espHighlight = true,
        espFill = false,
        espName = true,
        espDistance = true,
        espMaxDistance = 800,
        espColor = "Purple",
        espHideTeam = true,
        tracers = false,
        teamMode = "Auto",
        teamAttribute = "Team",
        ignoreForceField = true,
        ignoreFriends = false,
        menuKey = "RightShift",
        showButtons = UserInputService.TouchEnabled,
        buttonSize = 100,
        aimBtnX = 0.9, aimBtnY = 0.56,
        menuBtnX = 0.9, menuBtnY = 0.38,
    }

    local LIMITS = {
        aimStrength = {1, 100}, fov = {30, 600}, maxDistance = {0, 3000}, projectileSpeed = {0, 1500},
        reactionMs = {0, 400}, triggerRadius = {4, 60}, triggerDelayMs = {0, 300}, fireDelayMs = {20, 500},
        espMaxDistance = {50, 3000}, buttonSize = {70, 160},
        aimBtnX = {0, 1}, aimBtnY = {0, 1}, menuBtnX = {0, 1}, menuBtnY = {0, 1},
    }

    local OPTIONS = {
        aimMode = {"Hold", "Toggle", "Always"},
        aimPart = {"Head", "Chest", "Body", "Random", "Closest"},
        aimKey = {"MouseButton2", "LeftShift", "E", "Q", "F", "X", "V"},
        fovOrigin = {"Center", "Mouse"},
        teamMode = {"Auto", "Off", "Team", "TeamColor", "Attribute"},
        espColor = {"Purple", "Cyan", "Red", "Green", "Gold", "White", "Rainbow"},
        menuKey = {"RightShift", "Insert", "F2", "F4", "Delete", "RightControl"},
        fireMethod = {"Auto", "Tool", "Mouse", "Virtual"},
    }

    local COLORS = {
        background = Color3.fromRGB(13, 13, 16),
        surface = Color3.fromRGB(22, 22, 27),
        surfaceLight = Color3.fromRGB(35, 35, 42),
        border = Color3.fromRGB(53, 53, 62),
        text = Color3.fromRGB(242, 242, 245),
        muted = Color3.fromRGB(145, 145, 155),
        green = Color3.fromRGB(83, 220, 124),
        red = Color3.fromRGB(226, 83, 97),
        gold = Color3.fromRGB(255, 206, 84),
        teal = Color3.fromRGB(45, 93, 82),
        dark = Color3.fromRGB(10, 10, 12),
    }

    local ESP_COLORS = {
        Purple = Color3.fromRGB(138, 43, 226),
        Cyan = Color3.fromRGB(0, 255, 255),
        Red = Color3.fromRGB(255, 70, 70),
        Green = Color3.fromRGB(83, 220, 124),
        Gold = Color3.fromRGB(255, 206, 84),
        White = Color3.fromRGB(255, 255, 255),
    }

    ----------------------------------------------------------------------------------------
    -- helpers
    ----------------------------------------------------------------------------------------
    local connections = {} -- everything we connect, so Unload can disconnect it
    local function track(connection)
        connections[#connections + 1] = connection
        return connection
    end

    local function clamp(value, low, high)
        if value < low then
            return low
        end
        if value > high then
            return high
        end
        return value
    end

    local function new(className, props, parent)
        local inst = Instance.new(className)
        for key, value in pairs(props) do
            inst[key] = value
        end
        if props.BorderSizePixel == nil and (className == "Frame" or className == "TextLabel" or className == "TextButton" or className == "TextBox" or className == "ScrollingFrame") then
            inst.BorderSizePixel = 0
        end
        if parent then
            inst.Parent = parent
        end
        return inst
    end

    local function round(inst, radius)
        new("UICorner", {CornerRadius = UDim.new(0, radius)}, inst)
    end

    local function pill(inst)
        new("UICorner", {CornerRadius = UDim.new(1, 0)}, inst)
    end

    local function indexOf(list, value)
        for i, v in ipairs(list) do
            if v == value then
                return i
            end
        end
        return nil
    end

    -- PlayerGui first (works on phones), then gethui()/CoreGui
    local function attach(gui)
        local ok = pcall(function()
            gui.Parent = playerGui
        end)
        if not ok or gui.Parent == nil then
            pcall(function()
                gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
            end)
        end
    end

    ----------------------------------------------------------------------------------------
    -- settings (saved to the executor workspace when writefile exists)
    ----------------------------------------------------------------------------------------
    local SAVE_FILE = CONFIG.saveFolder .. "/settings_" .. tostring(game.PlaceId) .. ".json"
    local S = {}
    for key, value in pairs(DEFAULTS) do
        S[key] = value
    end

    local function sanitize(key, value)
        local default = DEFAULTS[key]
        if type(value) ~= type(default) then
            return default
        end
        if type(value) == "number" and LIMITS[key] then
            return clamp(value, LIMITS[key][1], LIMITS[key][2])
        end
        if type(value) == "string" and OPTIONS[key] and not indexOf(OPTIONS[key], value) then
            return default
        end
        return value
    end

    if readfile then
        local ok, raw = pcall(readfile, SAVE_FILE)
        if ok and type(raw) == "string" and #raw > 1 then
            local decodedOk, decoded = pcall(function()
                return HttpService:JSONDecode(raw)
            end)
            if decodedOk and type(decoded) == "table" then
                for key in pairs(DEFAULTS) do
                    if decoded[key] ~= nil then
                        S[key] = sanitize(key, decoded[key])
                    end
                end
            end
        end
    end

    local saveToken = 0
    local function saveSoon()
        saveToken = saveToken + 1
        local mine = saveToken
        task.delay(0.6, function()
            if mine ~= saveToken or not writefile then
                return
            end
            pcall(function()
                if isfolder and makefolder and not isfolder(CONFIG.saveFolder) then
                    makefolder(CONFIG.saveFolder)
                end
                writefile(SAVE_FILE, HttpService:JSONEncode(S))
            end)
        end)
    end

    local refreshers = {} -- UI rows register here so bulk changes (presets/reset) can redraw them
    local function refreshAll()
        for _, refresh in ipairs(refreshers) do
            refresh()
        end
    end

    local function setSetting(key, value)
        S[key] = sanitize(key, value)
        saveSoon()
    end

    ----------------------------------------------------------------------------------------
    -- team logic
    ----------------------------------------------------------------------------------------
    -- A team key is comparable: nil means "no team information". Two players are teammates only
    -- when BOTH have a key and the keys are equal. (nil == nil must NOT count as teammates, which is
    -- exactly what breaks naive checks in free-for-all places.)
    local function attributeKey(p, name)
        local value = p:GetAttribute(name)
        if value == nil and p.Character then
            value = p.Character:GetAttribute(name)
        end
        if value == nil then
            return nil
        end
        return "attr:" .. name .. ":" .. tostring(value)
    end

    local function teamKey(p)
        local mode = S.teamMode
        if mode == "Off" then
            return nil
        end
        if mode == "Team" or mode == "Auto" then
            if p.Team ~= nil then
                return p.Team
            end
        end
        if mode == "TeamColor" then
            if p.Team ~= nil then
                return "color:" .. tostring(p.TeamColor)
            end
            return nil
        end
        if mode == "Attribute" then
            return attributeKey(p, S.teamAttribute)
        end
        if mode == "Auto" then
            for _, name in ipairs(CONFIG.teamAttributeNames) do
                local key = attributeKey(p, name)
                if key ~= nil then
                    return key
                end
            end
        end
        return nil
    end

    local function isTeammate(p)
        if S.teamMode == "Off" then
            return false
        end
        local mine = teamKey(localPlayer)
        local theirs = teamKey(p)
        if mine == nil or theirs == nil then
            return false
        end
        return mine == theirs
    end

    -- friends are looked up in the background (the call yields), never inside the render loop
    local friendCache = {}
    local function cacheFriend(p)
        task.spawn(function()
            local ok, result = pcall(function()
                return localPlayer:IsFriendsWith(p.UserId)
            end)
            friendCache[p.UserId] = ok and result == true
        end)
    end

    -- returns the character when `p` is a valid enemy right now
    local function enemyCharacter(p)
        if p == localPlayer then
            return nil
        end
        local char = p.Character
        if not char then
            return nil
        end
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if not humanoid or humanoid.Health <= 0 then
            return nil
        end
        if S.ignoreForceField and char:FindFirstChildOfClass("ForceField") then
            return nil
        end
        if S.ignoreFriends and friendCache[p.UserId] then
            return nil
        end
        if isTeammate(p) then
            return nil
        end
        return char
    end

    ----------------------------------------------------------------------------------------
    -- targeting
    ----------------------------------------------------------------------------------------
    local PART_ORDER = {
        Head = {"Head"},
        Chest = {"UpperTorso", "Torso", "HumanoidRootPart"},
        Body = {"HumanoidRootPart", "UpperTorso", "Torso"},
    }
    local RANDOM_KINDS = {"Head", "Chest", "Body"}

    local function findPart(char, kind)
        local names = PART_ORDER[kind] or PART_ORDER.Head
        for _, name in ipairs(names) do
            local part = char:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                return part
            end
        end
        return char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
    end

    local function getCamera()
        return workspace.CurrentCamera
    end

    local function screenOrigin(cam)
        if S.fovOrigin == "Mouse" and UserInputService.MouseEnabled then
            return UserInputService:GetMouseLocation()
        end
        local size = cam.ViewportSize
        return Vector2.new(size.X / 2, size.Y / 2)
    end

    local function project(cam, position)
        local point, onScreen = cam:WorldToViewportPoint(position)
        return Vector2.new(point.X, point.Y), onScreen, point.Z
    end

    -- ray from the camera to the part; transparent / non-collidable things do not block
    local function isVisible(cam, part, char)
        local origin = cam.CFrame.Position
        local ignore = {}
        if localPlayer.Character then
            ignore[#ignore + 1] = localPlayer.Character
        end
        local direction = part.Position - origin
        for _ = 1, 4 do
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = ignore
            local hit = workspace:Raycast(origin, direction, params)
            if not hit or not hit.Instance then
                return true
            end
            if hit.Instance:IsDescendantOf(char) then
                return true
            end
            if hit.Instance.Transparency >= 0.9 or hit.Instance.CanCollide == false then
                ignore[#ignore + 1] = hit.Instance
            else
                return false
            end
        end
        return false
    end

    -- all enemies whose aim point is inside `radius` pixels of `origin`, nearest first
    local function scanTargets(cam, origin, radius, kindOverride)
        local list = {}
        local camPos = cam.CFrame.Position
        local kind = kindOverride or S.aimPart
        for _, p in ipairs(Players:GetPlayers()) do
            local char = enemyCharacter(p)
            if char then
                local bestPart, bestScreen = nil, nil
                local kinds = {kind}
                if kind == "Closest" or kind == "Random" then
                    kinds = RANDOM_KINDS
                end
                for _, k in ipairs(kinds) do
                    local part = findPart(char, k)
                    if part then
                        local screen, onScreen = project(cam, part.Position)
                        if onScreen then
                            local distance = (screen - origin).Magnitude
                            if bestScreen == nil or distance < bestScreen then
                                bestPart, bestScreen = part, distance
                            end
                        end
                    end
                end
                if bestPart and bestScreen <= radius then
                    local dist3 = (bestPart.Position - camPos).Magnitude
                    if S.maxDistance <= 0 or dist3 <= S.maxDistance then
                        list[#list + 1] = {player = p, char = char, part = bestPart, screen = bestScreen, dist = dist3}
                    end
                end
            end
        end
        table.sort(list, function(a, b)
            return a.screen < b.screen
        end)
        return list
    end

    local lock = {player = nil, char = nil, part = nil, kind = nil, since = 0}
    local function clearLock()
        lock.player, lock.char, lock.part, lock.kind = nil, nil, nil, nil
    end

    local function lockedPart(char)
        local kind = lock.kind
        if S.aimPart == "Random" and kind then
            return findPart(char, kind)
        end
        return nil
    end

    local function pickTarget(cam, origin, now)
        -- keep the current target while it stays valid (sticky)
        if S.sticky and lock.player then
            local char = enemyCharacter(lock.player)
            if char then
                local part = lockedPart(char)
                if not part then
                    local list = scanTargets(cam, origin, S.fov * 1.35)
                    for _, entry in ipairs(list) do
                        if entry.player == lock.player then
                            part = entry.part
                        end
                    end
                end
                if part then
                    local screen, onScreen = project(cam, part.Position)
                    if onScreen and (screen - origin).Magnitude <= S.fov * 1.35 and (not S.wallCheck or isVisible(cam, part, char)) then
                        lock.char, lock.part = char, part
                        return lock
                    end
                end
            end
            clearLock()
        end
        local list = scanTargets(cam, origin, S.fov)
        local checks = 0
        for _, entry in ipairs(list) do
            if checks >= 4 then
                break
            end
            checks = checks + 1
            if not S.wallCheck or isVisible(cam, entry.part, entry.char) then
                lock.player, lock.char, lock.part = entry.player, entry.char, entry.part
                lock.since = now
                if S.aimPart == "Random" then
                    lock.kind = RANDOM_KINDS[math.random(1, #RANDOM_KINDS)]
                    lock.part = findPart(entry.char, lock.kind) or entry.part
                else
                    lock.kind = nil
                end
                return lock
            end
        end
        return nil
    end

    ----------------------------------------------------------------------------------------
    -- aiming and firing
    ----------------------------------------------------------------------------------------
    local function lookAt(from, to)
        if CFrame.lookAt then
            return CFrame.lookAt(from, to)
        end
        return CFrame.new(from, to)
    end

    local function aimAt(cam, part, dt)
        local position = part.Position
        if S.projectileSpeed > 0 then
            local distance = (position - cam.CFrame.Position).Magnitude
            position = position + part.AssemblyLinearVelocity * (distance / S.projectileSpeed)
        end
        local goal = lookAt(cam.CFrame.Position, position)
        local strength = clamp(S.aimStrength, 1, 100) / 100
        local base = strength * strength
        if base < 0.004 then
            base = 0.004
        end
        local alpha = 1 - (1 - base) ^ (clamp(dt, 0, 0.1) * 60)
        if S.aimStrength >= 100 then
            alpha = 1
        end
        cam.CFrame = cam.CFrame:Lerp(goal, alpha)
    end

    local fireCount = 0
    local lastFire = 0
    local function fireOnce()
        fireCount = fireCount + 1
        task.spawn(function()
            local method = S.fireMethod
            local char = localPlayer.Character
            if method == "Auto" or method == "Tool" then
                local tool = char and char:FindFirstChildOfClass("Tool")
                if tool then
                    if pcall(function()
                        tool:Activate()
                    end) then
                        return
                    end
                end
                if method == "Tool" then
                    return
                end
            end
            if method == "Auto" or method == "Mouse" then
                if mouse1press and mouse1release then
                    pcall(function()
                        mouse1press()
                        task.wait(0.01)
                        mouse1release()
                    end)
                    return
                elseif mouse1click then
                    pcall(mouse1click)
                    return
                end
                if method == "Mouse" then
                    return
                end
            end
            pcall(function()
                local vim = game:GetService("VirtualInputManager")
                local size = workspace.CurrentCamera.ViewportSize
                vim:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, true, game, 0)
                vim:SendMouseButtonEvent(size.X / 2, size.Y / 2, 0, false, game, 0)
            end)
        end)
    end

    local function tryFire(now)
        if now - lastFire >= S.fireDelayMs / 1000 then
            lastFire = now
            fireOnce()
        end
    end

    -- aim state
    local aim = {keyHeld = false, buttonHeld = false, toggled = false, active = false}
    local function aimActive()
        if not S.aimEnabled then
            return false
        end
        if S.aimMode == "Always" then
            return true
        end
        if S.aimMode == "Toggle" then
            return aim.toggled
        end
        return aim.keyHeld or aim.buttonHeld
    end

    local fovFrame, fovStroke, aimButton -- created in the UI section
    local triggerSince = nil

    local function onRender(dt)
        local cam = getCamera()
        if not cam then
            return
        end
        local now = os.clock()
        local origin = screenOrigin(cam)
        local active = aimActive()
        aim.active = active

        -- FOV circle
        if fovFrame then
            local radius = S.fov
            fovFrame.Visible = S.showFov and S.aimEnabled
            fovFrame.Size = UDim2.fromOffset(radius * 2, radius * 2)
            fovFrame.Position = UDim2.fromOffset(origin.X, origin.Y)
            fovStroke.Color = (active and lock.player) and COLORS.red or (active and COLORS.green or COLORS.muted)
        end

        local target = nil
        if active then
            target = pickTarget(cam, origin, now)
        else
            clearLock()
        end
        if target then
            if now - target.since >= S.reactionMs / 1000 then
                aimAt(cam, target.part, dt)
                if S.autoFire then
                    tryFire(now)
                end
            end
        end

        -- trigger: fire when an enemy is right under the crosshair (does not need aiming)
        if S.triggerEnabled then
            local found = nil
            local list = scanTargets(cam, origin, S.triggerRadius)
            for _, entry in ipairs(list) do
                if not S.wallCheck or isVisible(cam, entry.part, entry.char) then
                    found = entry
                    break
                end
            end
            if found then
                triggerSince = triggerSince or now
                if now - triggerSince >= S.triggerDelayMs / 1000 then
                    tryFire(now)
                end
            else
                triggerSince = nil
            end
        else
            triggerSince = nil
        end
    end

    ----------------------------------------------------------------------------------------
    -- ESP (Highlight + billboard: no Drawing API needed, so it works on phones)
    ----------------------------------------------------------------------------------------
    local espFolder = new("Folder", {Name = "PXESP"})
    do
        local ok = pcall(function()
            espFolder.Parent = (gethui and gethui()) or game:GetService("CoreGui")
        end)
        if not ok or espFolder.Parent == nil then
            espFolder.Parent = playerGui
        end
    end

    local espEntries = {} -- [player] = {char, highlight, gui, label, line}
    local drawingLines = {}

    local function espColorValue()
        if S.espColor == "Rainbow" then
            return Color3.fromHSV((os.clock() % 3) / 3, 1, 1)
        end
        return ESP_COLORS[S.espColor] or ESP_COLORS.Purple
    end

    local function espRemove(p)
        local entry = espEntries[p]
        if entry then
            if entry.highlight then
                entry.highlight:Destroy()
            end
            if entry.gui then
                entry.gui:Destroy()
            end
            espEntries[p] = nil
        end
        local line = drawingLines[p]
        if line then
            pcall(function()
                line:Remove()
            end)
            drawingLines[p] = nil
        end
    end

    local function espCreate(p, char)
        local entry = {char = char}
        local head = char:FindFirstChild("Head") or char:FindFirstChildWhichIsA("BasePart")
        entry.highlight = new("Highlight", {
            Name = "PXHighlight",
            Adornee = char,
            DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
            FillTransparency = 1,
            OutlineTransparency = 0,
        }, espFolder)
        if head then
            entry.gui = new("BillboardGui", {
                Name = "PXLabel",
                Adornee = head,
                AlwaysOnTop = true,
                Size = UDim2.new(0, 140, 0, 34),
                StudsOffset = Vector3.new(0, 2.4, 0),
                LightInfluence = 0,
            }, espFolder)
            entry.label = new("TextLabel", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 1, 0),
                Font = Enum.Font.GothamBold,
                TextSize = 13,
                TextStrokeTransparency = 0.4,
                Text = "",
                TextColor3 = COLORS.text,
            }, entry.gui)
        end
        espEntries[p] = entry
        return entry
    end

    local espAccumulator = 0
    local function espStep(dt)
        espAccumulator = espAccumulator + dt
        if espAccumulator < 0.1 then
            return
        end
        espAccumulator = 0
        local cam = getCamera()
        if not cam then
            return
        end
        local camPos = cam.CFrame.Position
        local color = espColorValue()
        local wanted = {}
        if S.espEnabled then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= localPlayer and p.Character then
                    local char = p.Character
                    local humanoid = char:FindFirstChildOfClass("Humanoid")
                    local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
                    if humanoid and humanoid.Health > 0 and root then
                        local hide = S.espHideTeam and isTeammate(p)
                        local distance = (root.Position - camPos).Magnitude
                        if not hide and distance <= S.espMaxDistance then
                            wanted[#wanted + 1] = {player = p, char = char, distance = distance}
                        end
                    end
                end
            end
            table.sort(wanted, function(a, b)
                return a.distance < b.distance
            end)
        end
        local keep = {}
        for i, item in ipairs(wanted) do
            if i <= CONFIG.maxHighlights then
                keep[item.player] = true
                local entry = espEntries[item.player]
                if entry and entry.char ~= item.char then
                    espRemove(item.player)
                    entry = nil
                end
                if not entry then
                    entry = espCreate(item.player, item.char)
                end
                entry.highlight.Enabled = S.espHighlight
                entry.highlight.OutlineColor = color
                entry.highlight.FillColor = color
                entry.highlight.FillTransparency = S.espFill and 0.6 or 1
                if entry.label then
                    local text = ""
                    if S.espName then
                        text = item.player.DisplayName ~= "" and item.player.DisplayName or item.player.Name
                    end
                    if S.espDistance then
                        text = text .. (text ~= "" and "  " or "") .. "[" .. tostring(math.floor(item.distance)) .. "m]"
                    end
                    entry.label.Text = text
                    entry.label.TextColor3 = color
                    entry.gui.Enabled = text ~= ""
                end
            end
        end
        for p in pairs(espEntries) do
            if not keep[p] then
                espRemove(p)
            end
        end
    end

    -- tracers need the Drawing API (many phone executors do not have it, so this is optional)
    local function tracerStep()
        if not Drawing or not S.tracers or not S.espEnabled then
            for p in pairs(drawingLines) do
                local line = drawingLines[p]
                pcall(function()
                    line.Visible = false
                end)
            end
            return
        end
        local cam = getCamera()
        if not cam then
            return
        end
        local size = cam.ViewportSize
        local color = espColorValue()
        for p, entry in pairs(espEntries) do
            local root = entry.char and (entry.char:FindFirstChild("HumanoidRootPart") or entry.char:FindFirstChild("Head"))
            if root then
                local line = drawingLines[p]
                if not line then
                    local ok, created = pcall(function()
                        return Drawing.new("Line")
                    end)
                    if ok then
                        line = created
                        drawingLines[p] = line
                    end
                end
                if line then
                    local screen, onScreen = project(cam, root.Position)
                    line.Visible = onScreen
                    line.From = Vector2.new(size.X / 2, size.Y)
                    line.To = screen
                    line.Color = color
                    line.Thickness = 1.5
                end
            end
        end
    end

    local function watchPlayer(p)
        if p ~= localPlayer then
            cacheFriend(p)
        end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        watchPlayer(p)
    end
    track(Players.PlayerAdded:Connect(watchPlayer))
    track(Players.PlayerRemoving:Connect(function(p)
        espRemove(p)
        friendCache[p.UserId] = nil
        if lock.player == p then
            clearLock()
        end
    end))

    ----------------------------------------------------------------------------------------
    -- UI
    ----------------------------------------------------------------------------------------
    local menuGui = new("ScreenGui", {
        Name = "ProjectXMenu", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    attach(menuGui)
    local locale
    do
        local ok, value = pcall(function()
            local source = game:HttpGet("https://raw.githubusercontent.com/menfood27-prog/loader/main/games/locale.lua")
            local factory = assert(loadstring(source, "@PhoneixeLocale"))()
            return factory({menuGui})
        end)
        if ok then locale = value else warn("[ProjectX] Language module unavailable: " .. tostring(value)) end
    end
    local hudGui = new("ScreenGui", {
        Name = "ProjectXHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    attach(hudGui)

    local viewportSize = function()
        local cam = getCamera()
        if cam then
            return cam.ViewportSize
        end
        return Vector2.new(1280, 720)
    end

    local function isPhone()
        local vp = viewportSize()
        return vp.X <= 700 or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled)
    end

    local LAYOUT = {
        pc = {width = 460, height = 560, fitX = 0.8, fitY = 0.86, maxScale = 1.3},
        phonePortrait = {width = 340, height = 480, fitX = 0.94, fitY = 0.78},
        phoneLandscape = {width = 520, height = 290, fitX = 0.9, fitY = 0.9},
    }

    local window = new("Frame", {
        Name = "PXWindow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(460, 560), BackgroundColor3 = COLORS.background, ClipsDescendants = true,
        Visible = false,
    }, menuGui)
    round(window, 12)
    new("UIStroke", {Color = COLORS.border, Thickness = 1}, window)
    local uiScale = new("UIScale", {Scale = 1}, window)

    local header = new("Frame", {Name = "Header", Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1}, window)
    new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -150, 0, 22),
        Font = Enum.Font.GothamBold, Text = "Project x  -  " .. CONFIG.title, TextColor3 = COLORS.text, TextSize = 17,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    local subtitle = new("TextLabel", {
        BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 31), Size = UDim2.new(1, -150, 0, 16),
        Font = Enum.Font.Gotham, Text = "", TextColor3 = COLORS.muted, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, header)
    local closeButton = new("TextButton", {
        AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(34, 34),
        BackgroundColor3 = COLORS.surfaceLight, AutoButtonColor = false, Font = Enum.Font.GothamBold, Text = "X",
        TextColor3 = COLORS.red, TextSize = 14,
    }, header)
    round(closeButton, 9)
    if locale then
        local languageButton = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -54, 0, 10), Size = UDim2.fromOffset(70, 34),
            BackgroundColor3 = COLORS.surfaceLight, AutoButtonColor = false, Font = Enum.Font.GothamBold,
            Text = "EN / RU", TextColor3 = COLORS.text, TextSize = 11,
        }, header)
        round(languageButton, 9)
        locale.onChange(function(value) languageButton.Text = value .. " / " .. (value == "EN" and "RU" or "EN") end)
        track(languageButton.Activated:Connect(function() locale.set(locale.get() == "EN" and "RU" or "EN") end))
    end
    new("Frame", {Position = UDim2.fromOffset(14, 55), Size = UDim2.new(1, -28, 0, 1), BackgroundColor3 = COLORS.surfaceLight}, window)

    local function updateSubtitle()
        if PROFILE then
            subtitle.Text = "Profile: " .. PROFILE .. "  |  PlaceId " .. tostring(game.PlaceId)
        else
            subtitle.Text = "Generic profile  |  PlaceId " .. tostring(game.PlaceId) .. " (not listed)"
        end
    end
    updateSubtitle()

    -- tabs
    local tabHolder = new("Frame", {
        Position = UDim2.fromOffset(12, 64), Size = UDim2.new(1, -24, 0, 34), BackgroundColor3 = COLORS.surface,
    }, window)
    round(tabHolder, 9)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 3),
    }, tabHolder)
    new("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2)}, tabHolder)

    local pages, tabButtons = {}, {}
    local TAB_NAMES = {"AIM", "ESP", "TEAM", "MORE"}

    for index, name in ipairs(TAB_NAMES) do
        local button = new("TextButton", {
            Name = name .. "Tab", LayoutOrder = index, Size = UDim2.new(1 / #TAB_NAMES, -2, 1, 0),
            BackgroundColor3 = COLORS.green, BackgroundTransparency = 1, AutoButtonColor = false,
            Font = Enum.Font.GothamBold, Text = name, TextColor3 = COLORS.muted, TextSize = 11,
        }, tabHolder)
        round(button, 7)
        tabButtons[name] = button
        local page = new("ScrollingFrame", {
            Name = name .. "Page", Position = UDim2.fromOffset(12, 106), Size = UDim2.new(1, -24, 1, -116),
            BackgroundTransparency = 1, ScrollBarThickness = 3, ScrollBarImageColor3 = Color3.fromRGB(75, 75, 83),
            AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
            Visible = false,
        }, window)
        new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8)}, page)
        new("UIPadding", {PaddingBottom = UDim.new(0, 12), PaddingRight = UDim.new(0, 6)}, page)
        pages[name] = page
    end

    local function showTab(name)
        for _, tabName in ipairs(TAB_NAMES) do
            local on = tabName == name
            pages[tabName].Visible = on
            tabButtons[tabName].BackgroundTransparency = on and 0 or 1
            tabButtons[tabName].TextColor3 = on and COLORS.dark or COLORS.muted
        end
    end
    for _, name in ipairs(TAB_NAMES) do
        track(tabButtons[name].Activated:Connect(function()
            showTab(name)
        end))
    end

    -- toast (short message at the top)
    local toastLabel = new("TextLabel", {
        Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.new(0, 300, 0, 34),
        BackgroundColor3 = COLORS.surface, Font = Enum.Font.GothamBold, TextSize = 12, Text = "", TextColor3 = COLORS.text,
        Visible = false, ZIndex = 5,
    }, hudGui)
    round(toastLabel, 10)
    new("UIStroke", {Color = COLORS.green, Thickness = 1.2}, toastLabel)
    local toastToken = 0
    local function toast(text)
        toastToken = toastToken + 1
        local mine = toastToken
        toastLabel.Text = text
        toastLabel.Visible = true
        task.delay(2.6, function()
            if toastToken == mine then
                toastLabel.Visible = false
            end
        end)
    end

    -- rows ----------------------------------------------------------------------------------
    local sliderDragging = nil
    local function rowFrame(page, order)
        local row = new("Frame", {
            LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = COLORS.surface,
        }, page)
        round(row, 9)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12),
        }, row)
        return row
    end

    local function textBlock(parent, label, hint, rightGap)
        local block = new("Frame", {
            Size = UDim2.new(1, -rightGap, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        }, parent)
        new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2)}, block)
        new("TextLabel", {
            LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
            Text = label, TextColor3 = COLORS.text, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        }, block)
        if hint and hint ~= "" then
            new("TextLabel", {
                LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
                Font = Enum.Font.Gotham, Text = hint, TextColor3 = COLORS.muted, TextSize = 10, TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
            }, block)
        end
        return block
    end

    local function addHeader(page, order, text)
        new("TextLabel", {
            LayoutOrder = order, Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
            Text = text, TextColor3 = COLORS.muted, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        }, page)
    end

    local function addNote(page, order, text)
        return new("TextLabel", {
            LayoutOrder = order, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, Text = text, TextColor3 = COLORS.muted, TextSize = 10, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
        }, page)
    end

    local function addToggle(page, order, def)
        local row = rowFrame(page, order)
        textBlock(row, def.label, def.hint, 60)
        local trackButton = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(46, 26),
            BackgroundColor3 = COLORS.surfaceLight, AutoButtonColor = false, Text = "",
        }, row)
        pill(trackButton)
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 3, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = COLORS.muted,
        }, trackButton)
        pill(knob)
        local function render()
            local on = S[def.key] == true
            trackButton.BackgroundColor3 = on and COLORS.green or COLORS.surfaceLight
            knob.BackgroundColor3 = on and COLORS.dark or COLORS.muted
            knob.Position = UDim2.new(0, on and 23 or 3, 0.5, 0)
        end
        render()
        refreshers[#refreshers + 1] = render
        track(trackButton.Activated:Connect(function()
            setSetting(def.key, not S[def.key])
            render()
            if def.onChange then
                def.onChange(S[def.key])
            end
        end))
    end

    local function addCycle(page, order, def)
        local row = rowFrame(page, order)
        textBlock(row, def.label, def.hint, 130)
        local button = new("TextButton", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(122, 28),
            BackgroundColor3 = COLORS.surfaceLight, AutoButtonColor = false, Font = Enum.Font.GothamBold, Text = "",
            TextColor3 = COLORS.green, TextSize = 11,
        }, row)
        round(button, 8)
        local function render()
            button.Text = tostring(S[def.key])
        end
        render()
        refreshers[#refreshers + 1] = render
        track(button.Activated:Connect(function()
            local list = OPTIONS[def.key]
            local index = indexOf(list, S[def.key]) or 0
            setSetting(def.key, list[(index % #list) + 1])
            render()
            if def.onChange then
                def.onChange(S[def.key])
            end
        end))
    end

    local function addSlider(page, order, def)
        local limits = LIMITS[def.key]
        local row = rowFrame(page, order)
        new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6)}, row)
        local top = new("Frame", {LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, row)
        textBlock(top, def.label, def.hint, 70)
        local valueLabel = new("TextLabel", {
            AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(66, 18), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, Text = "", TextColor3 = COLORS.green, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
        }, top)
        local trackButton = new("TextButton", {
            LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
        }, row)
        local bar = new("Frame", {
            AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = COLORS.surfaceLight,
        }, trackButton)
        pill(bar)
        local fill = new("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = COLORS.green}, bar)
        pill(fill)
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = COLORS.text,
        }, trackButton)
        pill(knob)
        local function render()
            local value = S[def.key]
            local fraction = (value - limits[1]) / (limits[2] - limits[1])
            fill.Size = UDim2.new(fraction, 0, 1, 0)
            knob.Position = UDim2.new(fraction, 0, 0.5, 0)
            local text = tostring(value)
            if def.zeroText and value == 0 then
                text = def.zeroText
            elseif def.suffix then
                text = text .. def.suffix
            end
            valueLabel.Text = text
        end
        render()
        refreshers[#refreshers + 1] = render
        local function setFromX(x)
            local width = trackButton.AbsoluteSize.X
            if width <= 0 then
                return
            end
            local fraction = clamp((x - trackButton.AbsolutePosition.X) / width, 0, 1)
            local step = def.step or 1
            local value = limits[1] + fraction * (limits[2] - limits[1])
            value = math.floor(value / step + 0.5) * step
            setSetting(def.key, value)
            render()
            if def.onChange then
                def.onChange(S[def.key])
            end
        end
        track(trackButton.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                sliderDragging = {setFromX = setFromX, page = page}
                page.ScrollingEnabled = false
                setFromX(input.Position.X)
            end
        end))
    end

    local function addButtons(page, order, def)
        local row = rowFrame(page, order)
        if def.label then
            new("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8)}, row)
            local top = new("Frame", {LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1}, row)
            textBlock(top, def.label, def.hint, 0)
        end
        local holder = new("Frame", {
            LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
        }, row)
        new("UIGridLayout", {
            SortOrder = Enum.SortOrder.LayoutOrder, CellSize = UDim2.new(1 / #def.buttons, -6, 0, 34), CellPadding = UDim2.fromOffset(8, 8),
        }, holder)
        for index, spec in ipairs(def.buttons) do
            local cell = new("Frame", {LayoutOrder = index, BackgroundTransparency = 1}, holder)
            local button = new("TextButton", {
                Size = UDim2.fromScale(1, 1), BackgroundColor3 = spec.color or COLORS.surfaceLight, AutoButtonColor = false,
                Font = Enum.Font.GothamBold, Text = spec.text, TextColor3 = COLORS.text, TextSize = 11,
            }, cell)
            round(button, 8)
            track(button.Activated:Connect(function()
                spec.onClick(button)
            end))
        end
    end

    -- slider drag (shared input handlers)
    track(UserInputService.InputChanged:Connect(function(input)
        if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            sliderDragging.setFromX(input.Position.X)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if sliderDragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            sliderDragging.page.ScrollingEnabled = true
            sliderDragging = nil
        end
    end))

    -- presets
    local PRESETS = {
        Soft = {aimStrength = 18, fov = 90, sticky = true, wallCheck = true, reactionMs = 120, aimPart = "Chest"},
        Medium = {aimStrength = 40, fov = 140, sticky = true, wallCheck = true, reactionMs = 40, aimPart = "Head"},
        Hard = {aimStrength = 85, fov = 220, sticky = true, wallCheck = true, reactionMs = 0, aimPart = "Head"},
    }
    local function applyPreset(name)
        for key, value in pairs(PRESETS[name]) do
            setSetting(key, value)
        end
        refreshAll()
        toast("Preset: " .. name)
    end

    -- team probe: shows what the game exposes so the team rule can be set correctly
    local probeLabel
    local function describePlayer(p, tag)
        local parts = {tag .. " " .. p.Name}
        local teamName = "none"
        if p.Team ~= nil then
            teamName = tostring(p.Team.Name)
        end
        parts[#parts + 1] = "Team=" .. teamName
        local attributes = {}
        for name, value in pairs(p:GetAttributes()) do
            attributes[#attributes + 1] = name .. "=" .. tostring(value)
        end
        if p.Character then
            for name, value in pairs(p.Character:GetAttributes()) do
                attributes[#attributes + 1] = "char." .. name .. "=" .. tostring(value)
            end
        end
        table.sort(attributes)
        if #attributes > 0 then
            parts[#parts + 1] = "attrs{" .. table.concat(attributes, ", ", 1, math.min(#attributes, 6)) .. "}"
        else
            parts[#parts + 1] = "attrs{}"
        end
        return table.concat(parts, "  ")
    end

    local function probeText()
        local lines = {}
        lines[#lines + 1] = "PlaceId " .. tostring(game.PlaceId) .. "  GameId " .. tostring(game.GameId)
        lines[#lines + 1] = "Profile: " .. (PROFILE or "generic (PlaceId not in CONFIG.places)")
        lines[#lines + 1] = "Team mode: " .. S.teamMode
        lines[#lines + 1] = describePlayer(localPlayer, "you")
        local shown = 0
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= localPlayer and shown < 4 then
                shown = shown + 1
                local verdict = enemyCharacter(p) and "ENEMY" or "skipped"
                lines[#lines + 1] = describePlayer(p, verdict)
            end
        end
        if shown == 0 then
            lines[#lines + 1] = "(no other players in the server right now)"
        end
        return table.concat(lines, "\n")
    end

    -- pages ---------------------------------------------------------------------------------
    local order = 0
    local function nextOrder()
        order = order + 1
        return order
    end

    local aimPage = pages.AIM
    addButtons(aimPage, nextOrder(), {label = "Presets", hint = "One tap sets strength, FOV, part and delay together.", buttons = {
        {text = "SOFT", onClick = function() applyPreset("Soft") end},
        {text = "MEDIUM", onClick = function() applyPreset("Medium") end},
        {text = "HARD", onClick = function() applyPreset("Hard") end},
    }})
    addHeader(aimPage, nextOrder(), "AIM ASSIST")
    addToggle(aimPage, nextOrder(), {key = "aimEnabled", label = "Aim assist", hint = "Master switch. With mode Hold it only works while the AIM button / key is held."})
    addCycle(aimPage, nextOrder(), {key = "aimMode", label = "Aim mode", hint = "Hold: while pressed. Toggle: tap on/off. Always: no button needed."})
    addCycle(aimPage, nextOrder(), {key = "aimPart", label = "Aim part", hint = "Random picks a new part for every new lock."})
    addSlider(aimPage, nextOrder(), {key = "aimStrength", label = "Aim strength", hint = "Low = smooth pull, 100 = instant snap.", suffix = "%"})
    addSlider(aimPage, nextOrder(), {key = "fov", label = "FOV radius", hint = "Circle around the screen centre. Only targets inside it are used.", suffix = " px", step = 5})
    addToggle(aimPage, nextOrder(), {key = "showFov", label = "Show FOV circle"})
    addCycle(aimPage, nextOrder(), {key = "fovOrigin", label = "FOV centre", hint = "Center = middle of the screen (phone). Mouse = cursor (PC)."})
    addSlider(aimPage, nextOrder(), {key = "maxDistance", label = "Max distance", suffix = " st", step = 25, zeroText = "no limit"})
    addToggle(aimPage, nextOrder(), {key = "wallCheck", label = "Wall check", hint = "Ignore targets behind solid walls."})
    addToggle(aimPage, nextOrder(), {key = "sticky", label = "Sticky target", hint = "Keep the same target until it leaves the circle or dies."})
    addSlider(aimPage, nextOrder(), {key = "projectileSpeed", label = "Bullet speed (lead)", hint = "0 = off. Set the gun's projectile speed to lead moving targets.", suffix = " st/s", step = 25, zeroText = "off"})
    addSlider(aimPage, nextOrder(), {key = "reactionMs", label = "Reaction delay", hint = "Wait before pulling onto a new target.", suffix = " ms", step = 10})
    addCycle(aimPage, nextOrder(), {key = "aimKey", label = "Aim key (PC)", hint = "Hold this key / mouse button to aim."})
    addHeader(aimPage, nextOrder(), "FIRING")
    addToggle(aimPage, nextOrder(), {key = "triggerEnabled", label = "Trigger bot", hint = "Fires when an enemy is right under the crosshair."})
    addSlider(aimPage, nextOrder(), {key = "triggerRadius", label = "Trigger radius", suffix = " px"})
    addSlider(aimPage, nextOrder(), {key = "triggerDelayMs", label = "Trigger delay", suffix = " ms", step = 10})
    addToggle(aimPage, nextOrder(), {key = "autoFire", label = "Auto fire", hint = "Fires while aim is locked on a target."})
    addSlider(aimPage, nextOrder(), {key = "fireDelayMs", label = "Fire interval", suffix = " ms", step = 10})
    addCycle(aimPage, nextOrder(), {key = "fireMethod", label = "Fire method", hint = "Auto tries Tool, then executor mouse, then virtual click. Change it if shots do not fire."})

    local espPage = pages.ESP
    addToggle(espPage, nextOrder(), {key = "espEnabled", label = "ESP", hint = "Outline + name + distance through walls (no Drawing API needed)."})
    addToggle(espPage, nextOrder(), {key = "espHighlight", label = "Outline"})
    addToggle(espPage, nextOrder(), {key = "espFill", label = "Fill body"})
    addToggle(espPage, nextOrder(), {key = "espName", label = "Names"})
    addToggle(espPage, nextOrder(), {key = "espDistance", label = "Distance"})
    addSlider(espPage, nextOrder(), {key = "espMaxDistance", label = "ESP distance", suffix = " st", step = 25})
    addCycle(espPage, nextOrder(), {key = "espColor", label = "ESP colour"})
    addToggle(espPage, nextOrder(), {key = "tracers", label = "Tracers", hint = Drawing and "Lines from the bottom of the screen." or "Needs the Drawing API, which this executor does not have."})

    local teamPage = pages.TEAM
    addNote(teamPage, nextOrder(), PROFILE and (PROFILE .. " is described as a free-for-all arena. If the game really has no teams, everyone counts as an enemy and Auto does nothing.") or "This place is not in the profile list, so generic rules are used. Add the PlaceId to CONFIG.places.")
    addCycle(teamPage, nextOrder(), {key = "teamMode", label = "Team check", hint = "Auto: Roblox Team, then common attributes. Off: everyone is an enemy."})
    addToggle(teamPage, nextOrder(), {key = "espHideTeam", label = "Hide teammates in ESP"})
    addToggle(teamPage, nextOrder(), {key = "ignoreForceField", label = "Skip spawn-protected", hint = "Ignores players that have a ForceField."})
    addToggle(teamPage, nextOrder(), {key = "ignoreFriends", label = "Skip Roblox friends"})
    addButtons(teamPage, nextOrder(), {label = "Probe", hint = "Shows what the game exposes (teams, attributes) so the rule can be set right.", buttons = {
        {text = "RUN PROBE", color = COLORS.teal, onClick = function()
            local text = probeText()
            print("[ProjectX probe]\n" .. text)
            probeLabel.Text = text
            toast("Probe done")
        end},
        {text = "COPY", onClick = function()
            if setclipboard then
                pcall(setclipboard, probeText())
                toast("Copied")
            else
                toast("No clipboard in this executor")
            end
        end},
    }})
    probeLabel = addNote(teamPage, nextOrder(), "Tap RUN PROBE.")
    probeLabel.Font = Enum.Font.Code

    local morePage = pages.MORE
    addToggle(morePage, nextOrder(), {key = "showButtons", label = "On-screen buttons", hint = "AIM and MENU buttons. Drag them to move.", onChange = function() end})
    addSlider(morePage, nextOrder(), {key = "buttonSize", label = "Button size", suffix = " %", step = 5})
    addCycle(morePage, nextOrder(), {key = "menuKey", label = "Menu key (PC)"})
    addButtons(morePage, nextOrder(), {buttons = {
        {text = "RESET BUTTONS", onClick = function()
            for _, key in ipairs({"aimBtnX", "aimBtnY", "menuBtnX", "menuBtnY"}) do
                setSetting(key, DEFAULTS[key])
            end
            toast("Buttons reset")
        end},
        {text = "RESET ALL", color = Color3.fromRGB(103, 54, 67), onClick = function()
            for key, value in pairs(DEFAULTS) do
                S[key] = value
            end
            saveSoon()
            refreshAll()
            toast("Settings reset")
        end},
    }})
    addNote(morePage, nextOrder(), "PlaceId " .. tostring(game.PlaceId) .. "  |  files: " .. ((writefile and readfile) and "settings are saved" or "this executor cannot save files"))
    local unloadHolder = nextOrder()

    -- HUD: FOV circle + floating buttons -------------------------------------------------------
    fovFrame = new("Frame", {
        Name = "FovCircle", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(280, 280), BackgroundTransparency = 1, Visible = false,
    }, hudGui)
    pill(fovFrame)
    fovStroke = new("UIStroke", {Color = COLORS.muted, Thickness = 1.5, Transparency = 0.15}, fovFrame)

    local function makeFloating(name, text, size, xKey, yKey, handlers)
        local button = new("TextButton", {
            Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(S[xKey], S[yKey]),
            Size = UDim2.fromOffset(size, size), BackgroundColor3 = COLORS.surface, AutoButtonColor = false,
            Font = Enum.Font.GothamBold, Text = text, TextColor3 = COLORS.text, TextSize = 12, ZIndex = 4,
        }, hudGui)
        pill(button)
        new("UIStroke", {Color = COLORS.green, Thickness = 1.5, Transparency = 0.2}, button)
        local state = {down = false, moved = false, startPos = nil, startUdim = nil, size = size}
        track(button.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                state.down, state.moved = true, false
                state.startPos = Vector2.new(input.Position.X, input.Position.Y)
                state.startUdim = button.Position
                if handlers.onPress then
                    handlers.onPress()
                end
                track(input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End and state.down then
                        state.down = false
                        if handlers.onRelease then
                            handlers.onRelease(state.moved)
                        end
                        if state.moved then
                            local vp = viewportSize()
                            local abs = button.AbsolutePosition
                            local sz = button.AbsoluteSize
                            setSetting(xKey, clamp((abs.X + sz.X / 2) / vp.X, 0.03, 0.97))
                            setSetting(yKey, clamp((abs.Y + sz.Y / 2) / vp.Y, 0.05, 0.95))
                        elseif handlers.onTap then
                            handlers.onTap()
                        end
                    end
                end))
            end
        end))
        track(UserInputService.InputChanged:Connect(function(input)
            if state.down and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = Vector2.new(input.Position.X, input.Position.Y) - state.startPos
                if state.moved or delta.Magnitude > 8 then
                    if not state.moved then
                        state.moved = true
                        if handlers.onDragStart then
                            handlers.onDragStart()
                        end
                    end
                    button.Position = UDim2.new(state.startUdim.X.Scale, state.startUdim.X.Offset + delta.X, state.startUdim.Y.Scale, state.startUdim.Y.Offset + delta.Y)
                end
            end
        end))
        return button, state
    end

    local menuOpen = false
    local function setMenuOpen(open)
        menuOpen = open
        window.Visible = open
    end

    aimButton = makeFloating("AimButton", "AIM", 64, "aimBtnX", "aimBtnY", {
        onPress = function()
            if S.aimMode == "Hold" then
                aim.buttonHeld = true
            end
        end,
        onDragStart = function()
            aim.buttonHeld = false
        end,
        onRelease = function()
            aim.buttonHeld = false
        end,
        onTap = function()
            if S.aimMode == "Toggle" then
                aim.toggled = not aim.toggled
            elseif S.aimMode == "Always" then
                setSetting("aimEnabled", not S.aimEnabled)
                refreshAll()
            end
        end,
    })
    local menuButton = makeFloating("MenuButton", "MENU", 48, "menuBtnX", "menuBtnY", {
        onTap = function()
            setMenuOpen(not menuOpen)
        end,
    })

    local function layoutHud()
        local scale = clamp(S.buttonSize / 100, 0.7, 1.6)
        aimButton.Size = UDim2.fromOffset(64 * scale, 64 * scale)
        menuButton.Size = UDim2.fromOffset(48 * scale, 48 * scale)
        aimButton.Visible = S.showButtons
        menuButton.Visible = S.showButtons
    end
    refreshers[#refreshers + 1] = layoutHud
    layoutHud()
    -- re-apply when the toggles change
    local function watchHud()
        layoutHud()
    end

    -- window layout: fit the screen (UIScale) and pick a design size ----------------------------
    local function configureLayout()
        local vp = viewportSize()
        local phone = isPhone()
        local preset = LAYOUT.pc
        if phone then
            preset = (vp.Y > vp.X) and LAYOUT.phonePortrait or LAYOUT.phoneLandscape
        end
        local maxScale = preset.maxScale
        if phone then
            maxScale = clamp(math.min(vp.X, vp.Y) / 430, 1, 1.3)
        end
        local scale = math.min(maxScale, vp.X * preset.fitX / preset.width, vp.Y * preset.fitY / preset.height)
        uiScale.Scale = math.max(scale, 0.5)
        window.Size = UDim2.fromOffset(preset.width, preset.height)
        layoutHud()
    end
    configureLayout()
    local camera0 = getCamera()
    if camera0 then
        track(camera0:GetPropertyChangedSignal("ViewportSize"):Connect(configureLayout))
    end

    -- window drag (header)
    local drag = {down = false, start = Vector2.new(0, 0), origin = window.Position}
    track(header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            drag.down = true
            drag.start = Vector2.new(input.Position.X, input.Position.Y)
            drag.origin = window.Position
            track(input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    drag.down = false
                end
            end))
        end
    end))
    track(UserInputService.InputChanged:Connect(function(input)
        if drag.down and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = Vector2.new(input.Position.X, input.Position.Y) - drag.start
            local vp = viewportSize()
            window.Position = UDim2.new(
                drag.origin.X.Scale, clamp(drag.origin.X.Offset + delta.X, -vp.X / 2 + 60, vp.X / 2 - 60),
                drag.origin.Y.Scale, clamp(drag.origin.Y.Offset + delta.Y, -vp.Y / 2 + 30, vp.Y / 2 - 40)
            )
        end
    end))
    track(closeButton.Activated:Connect(function()
        setMenuOpen(false)
    end))

    -- Unload
    local unloaded = false
    local function unload()
        if unloaded then
            return
        end
        unloaded = true
        if locale then locale.stop() end
        pcall(function()
            RunService:UnbindFromRenderStep("ProjectXAim")
        end)
        for _, connection in ipairs(connections) do
            pcall(function()
                connection:Disconnect()
            end)
        end
        for p in pairs(espEntries) do
            espRemove(p)
        end
        for p in pairs(drawingLines) do
            espRemove(p)
        end
        espFolder:Destroy()
        menuGui:Destroy()
        hudGui:Destroy()
        if store then
            store.ProjectXChamberedUnload = nil
        end
    end
    if store then
        store.ProjectXChamberedUnload = unload
    end

    addButtons(morePage, unloadHolder, {buttons = {
        {text = "UNLOAD (remove everything)", color = Color3.fromRGB(103, 54, 67), onClick = function()
            unload()
        end},
    }})

    ----------------------------------------------------------------------------------------
    -- input
    ----------------------------------------------------------------------------------------
    local function aimKeyMatches(input)
        if S.aimKey == "MouseButton2" then
            return input.UserInputType == Enum.UserInputType.MouseButton2
        end
        return input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode.Name == S.aimKey
    end

    track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
        if aimKeyMatches(input) then
            if S.aimMode == "Toggle" then
                aim.toggled = not aim.toggled
            else
                aim.keyHeld = true
            end
        end
        if input.UserInputType == Enum.UserInputType.Keyboard and not gameProcessed and not UserInputService:GetFocusedTextBox() then
            if input.KeyCode.Name == S.menuKey then
                setMenuOpen(not menuOpen)
            end
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if aimKeyMatches(input) then
            aim.keyHeld = false
        end
    end))

    ----------------------------------------------------------------------------------------
    -- main loop
    ----------------------------------------------------------------------------------------
    local bound = pcall(function()
        RunService:BindToRenderStep("ProjectXAim", Enum.RenderPriority.Camera.Value + 1, function(dt)
            local ok, err = pcall(onRender, dt)
            if not ok then
                warn("[ProjectX] aim loop: " .. tostring(err))
            end
        end)
    end)
    if not bound then
        track(RunService.RenderStepped:Connect(function(dt)
            local ok, err = pcall(onRender, dt)
            if not ok then
                warn("[ProjectX] aim loop: " .. tostring(err))
            end
        end))
    end
    track(RunService.Heartbeat:Connect(function(dt)
        local ok, err = pcall(function()
            espStep(dt)
            tracerStep()
            layoutHud()
        end)
        if not ok then
            warn("[ProjectX] esp loop: " .. tostring(err))
        end
    end))

    showTab("AIM")
    setMenuOpen(not isPhone())
    toast(isPhone() and "Project x ready: tap MENU" or ("Project x ready: " .. S.menuKey .. " opens the menu"))
    if not PROFILE then
        warn("[ProjectX] PlaceId " .. tostring(game.PlaceId) .. " is not in CONFIG.places; generic rules in use")
    end
end

local bootOk, bootError = xpcall(main, function(err)
    if debug and debug.traceback then
        return debug.traceback(tostring(err), 2)
    end
    return tostring(err)
end)
if not bootOk then
    reportBootError(bootError)
end
return bootOk, bootError
