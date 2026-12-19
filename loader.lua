-- Phoneixe Loader: manual game selection; Jnkie key check and public GitHub scripts.
-- Source of Jnkie API contract: https://docs.jnkie.com/roblox-sdk/external-loader
-- The three game scripts are public in this repository; the UI key check cannot protect direct raw URLs.
-- Supplied by owner: provider name "lo", provider ID 34079, Jnkie user ID 1243048.
-- The provider ID is retained for reference and is not substituted for the SDK service name.
-- Enter only public service and script token information below. Never put private API keys here.
local SETTINGS = {
    service = "Phoenix X", -- Service name confirmed by the owner.
    identifier = "1243048",
    provider = "lo",
    providerId = 34079,
    getKeyUrl = "https://jnkie.com/get-key/phoenixs",
    sdkUrl = "https://jnkie.com/sdk/library.lua",
    rawBase = "https://raw.githubusercontent.com/menfood27-prog/loader/main/",
    scripts = {
        -- Place IDs: official Roblox game pages, observed 2026-12-20.
        -- Source: ProjectX_Chambered.lua
        { id = "chambered", title = "CHAMBERED", subtitle = "Project X", placeId = 89772838187511, path = "games/chambered.lua" },
        -- Source: ProjectX_v27.lua.txt
        { id = "lostfront", title = "THE LOST FRONT", subtitle = "Project X", placeId = 102871156420149, path = "games/lost_front.lua" },
        -- Source: SaladVisuals_Phoneixe.luau
        { id = "austerity", title = "AUSTERITY", subtitle = "Salad Visuals", placeId = 138857780930989, path = "games/austerity.lua" },
    },
}

-- Optional public Jnkie configuration supplied before launching.
local env = type(getgenv) == "function" and getgenv() or _G
local options = rawget(env, "PHONEIXE_LOADER_CONFIG")
if type(options) == "table" then
    if type(options.service) == "string" and options.service ~= "" then SETTINGS.service = options.service end
    if type(options.identifier) == "string" and options.identifier ~= "" then SETTINGS.identifier = options.identifier end
    if type(options.provider) == "string" and options.provider ~= "" then SETTINGS.provider = options.provider end
end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
while not player do
    task.wait()
    player = Players.LocalPlayer
end
local playerGui = player:WaitForChild("PlayerGui")
local existing = rawget(env, "PhoneixeLoader")
if type(existing) == "table" and type(existing.Stop) == "function" then pcall(existing.Stop) end

local state = { alive = true, busy = false, generation = 0, selected = 1, verifiedKey = nil, connections = {} }
local SAVE_DIR, SAVE_FILE = "Phoneixe_Loader", "Phoneixe_Loader/remember.json"
local color = {
    base = Color3.fromRGB(11, 12, 21), panel = Color3.fromRGB(20, 20, 34),
    card = Color3.fromRGB(29, 28, 45), line = Color3.fromRGB(70, 65, 92),
    text = Color3.fromRGB(246, 244, 255), muted = Color3.fromRGB(163, 159, 186),
    accent = Color3.fromRGB(190, 151, 255), green = Color3.fromRGB(111, 226, 177),
    red = Color3.fromRGB(255, 139, 151),
}
local function keep(connection)
    state.connections[#state.connections + 1] = connection
    return connection
end
local function create(class, properties, parent)
    local obj = Instance.new(class)
    for key, value in pairs(properties or {}) do obj[key] = value end
    if parent then obj.Parent = parent end
    return obj
end
local function round(obj, radius) create("UICorner", { CornerRadius = UDim.new(0, radius) }, obj) end
local function stroke(obj, tint, transparency)
    return create("UIStroke", {
        Color = tint, Transparency = transparency or 0, Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, obj)
end
local function text(parent, value, size, tint)
    return create("TextLabel", {
        BackgroundTransparency = 1, Text = value, Font = Enum.Font.Gotham,
        TextSize = size, TextColor3 = tint, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
end
local function button(parent, caption, fill)
    local obj = create("TextButton", {
        Text = caption, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = color.text, BackgroundColor3 = fill, BorderSizePixel = 0,
        AutoButtonColor = true,
    }, parent)
    round(obj, 8)
    return obj
end
local function findEntry(id)
    for index, entry in ipairs(SETTINGS.scripts) do if entry.id == id then return index end end
    return nil
end
local function readRemembered()
    if type(readfile) ~= "function" then return nil end
    local ok, value = pcall(function() return HttpService:JSONDecode(readfile(SAVE_FILE)) end)
    if not ok or type(value) ~= "table" or value.version ~= 1 then return nil end
    if type(value.key) ~= "string" or #value.key < 1 or #value.key > 1024 then return nil end
    if type(value.selected) ~= "string" or not findEntry(value.selected) then return nil end
    return value
end
local function saveRemembered(key, id)
    if type(writefile) ~= "function" or type(isfolder) ~= "function" or type(makefolder) ~= "function" then
        return false
    end
    local ok = pcall(function()
        if not isfolder(SAVE_DIR) then makefolder(SAVE_DIR) end
        writefile(SAVE_FILE, HttpService:JSONEncode({ version = 1, key = key, selected = id }))
    end)
    return ok
end
local remembered = readRemembered()
if remembered then state.selected = findEntry(remembered.selected) or 1 end

local gui = create("ScreenGui", {
    Name = "PhoneixeLoader", ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 990, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)
pcall(function() gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
local dim = create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.42, BorderSizePixel = 0 }, gui)
local window = create("Frame", {
    AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(780, 470), BackgroundColor3 = color.base, BorderSizePixel = 0,
    Active = true, ClipsDescendants = true,
}, gui)
round(window, 16); stroke(window, color.line, 0.12)
create("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(255, 235, 255), Color3.fromRGB(205, 210, 245)),
    Rotation = 100,
}, window)
local header = create("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, Active = true }, window)
local brandMark = create("Frame", {
    Position = UDim2.fromOffset(17, 14), Size = UDim2.fromOffset(30, 30),
    BackgroundColor3 = color.accent, BorderSizePixel = 0,
}, header)
round(brandMark, 9)
local brandLetter = text(brandMark, "P", 17, color.base)
brandLetter.Font, brandLetter.TextXAlignment = Enum.Font.GothamBold, Enum.TextXAlignment.Center
brandLetter.Size = UDim2.fromScale(1, 1)
local brand = text(header, "PHONEIXE", 17, color.text)
brand.Font, brand.Position, brand.Size = Enum.Font.GothamBold, UDim2.fromOffset(56, 10), UDim2.new(1, -120, 0, 22)
local tagline = text(header, "SELECT  /  CONNECT  /  PLAY", 10, color.muted)
tagline.Position, tagline.Size = UDim2.fromOffset(57, 33), UDim2.new(1, -115, 0, 14)
local close = button(header, "×", color.card)
close.AnchorPoint, close.Position, close.Size, close.TextSize = Vector2.new(1, 0), UDim2.new(1, -14, 0, 12), UDim2.fromOffset(34, 34), 22
local divider = create("Frame", { Position = UDim2.fromOffset(0, 57), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundColor3 = color.line, BackgroundTransparency = 0.5 }, window)
local body = create("ScrollingFrame", {
    Position = UDim2.fromOffset(14, 68), Size = UDim2.new(1, -28, 1, -82), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), ClipsDescendants = true,
}, window)
local cards = create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.58, -8, 1, 0) }, body)
local listHeading = text(cards, "ВЫБЕРИ ИГРУ", 11, color.muted)
listHeading.Font, listHeading.Size = Enum.Font.GothamBold, UDim2.new(1, 0, 0, 20)
local listHint = text(cards, "03  /  PLACES", 10, color.accent)
listHint.TextXAlignment, listHint.Size = Enum.TextXAlignment.Right, UDim2.new(1, -6, 0, 20)
local cardList = create("ScrollingFrame", {
    Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 1, -26), BackgroundTransparency = 1,
    BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.fromOffset(0, 306),
}, cards)
local listLayout = create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cardList)
local cardWidgets = {}
for index, entry in ipairs(SETTINGS.scripts) do
    local card = create("TextButton", {
        Text = "", AutoButtonColor = false, BackgroundColor3 = color.card, BorderSizePixel = 0,
        Size = UDim2.new(1, -6, 0, 94), LayoutOrder = index, ClipsDescendants = true,
    }, cardList)
    round(card, 12)
    local outline = stroke(card, color.line, 0.35)
    local marker = create("Frame", {
        Position = UDim2.fromOffset(0, 17), Size = UDim2.fromOffset(3, 60),
        BackgroundColor3 = color.accent, BorderSizePixel = 0, Visible = false,
    }, card)
    round(marker, 2)
    local pic = create("ImageLabel", {
        Position = UDim2.fromOffset(7, 7), Size = UDim2.fromOffset(142, 80), BackgroundColor3 = color.panel,
        BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop,
        Image = string.format("rbxthumb://type=GameThumbnail&id=%.0f&w=384&h=216", entry.placeId),
    }, card)
    round(pic, 7)
    local name = text(card, entry.title, 14, color.text)
    name.Font, name.Position, name.Size = Enum.Font.GothamBold, UDim2.fromOffset(160, 15), UDim2.new(1, -176, 0, 20)
    local sub = text(card, entry.subtitle, 11, color.muted)
    sub.Position, sub.Size = UDim2.fromOffset(160, 39), UDim2.new(1, -176, 0, 18)
    local selected = text(card, "ВЫБРАНО", 10, color.accent)
    selected.Font, selected.Position, selected.Size = Enum.Font.GothamBold, UDim2.fromOffset(160, 64), UDim2.new(1, -176, 0, 14)
    cardWidgets[index] = { frame = card, outline = outline, marker = marker, pic = pic, name = name, sub = sub, selected = selected }
end
local keyPanel = create("Frame", { BackgroundColor3 = color.panel, BorderSizePixel = 0 }, body)
round(keyPanel, 12); stroke(keyPanel, color.line, 0.3)
create("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(255, 230, 255), Color3.fromRGB(205, 210, 245)),
    Rotation = 105,
}, keyPanel)
local keyTitle = text(keyPanel, "ДОСТУП", 16, color.text)
keyTitle.Font, keyTitle.Position, keyTitle.Size = Enum.Font.GothamBold, UDim2.fromOffset(17, 16), UDim2.new(1, -34, 0, 22)
local keyHint = text(keyPanel, "Получи ключ и активируй его для выбранной игры.", 11, color.muted)
keyHint.Position, keyHint.Size, keyHint.TextWrapped, keyHint.TextTruncate = UDim2.fromOffset(17, 42), UDim2.new(1, -34, 0, 34), true, Enum.TextTruncate.None
keyHint.TextYAlignment = Enum.TextYAlignment.Top
local keyBox = create("TextBox", {
    Position = UDim2.fromOffset(17, 84), Size = UDim2.new(1, -34, 0, 38),
    BackgroundColor3 = color.base, BorderSizePixel = 0, TextColor3 = color.text,
    PlaceholderColor3 = color.muted, PlaceholderText = "Вставь ключ Jnkie", Text = "",
    Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false,
}, keyPanel)
round(keyBox, 8); stroke(keyBox, color.line, 0.2)
local getKey = button(keyPanel, "ПОЛУЧИТЬ КЛЮЧ", color.card)
getKey.Position, getKey.Size = UDim2.fromOffset(17, 132), UDim2.new(1, -34, 0, 34)
local activate = button(keyPanel, "АКТИВИРОВАТЬ", color.accent)
activate.Position, activate.Size, activate.TextColor3 = UDim2.fromOffset(17, 174), UDim2.new(1, -34, 0, 36), color.base
create("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(213, 184, 255), Color3.fromRGB(157, 118, 244)),
}, activate)
local launch = button(keyPanel, "ЗАПУСТИТЬ", color.card)
launch.Position, launch.Size = UDim2.fromOffset(17, 218), UDim2.new(1, -34, 0, 36)
local status = text(keyPanel, "Выбери игру и введи ключ.", 11, color.muted)
status.Position, status.Size, status.TextWrapped, status.TextTruncate = UDim2.fromOffset(17, 264), UDim2.new(1, -34, 0, 45), true, Enum.TextTruncate.None
status.TextYAlignment = Enum.TextYAlignment.Top
local linkBox = create("TextBox", {
    Position = UDim2.fromOffset(17, 313), Size = UDim2.new(1, -34, 0, 31),
    BackgroundColor3 = color.base, BorderSizePixel = 0, Text = SETTINGS.getKeyUrl,
    TextColor3 = color.text, Font = Enum.Font.Code, TextSize = 10,
    ClearTextOnFocus = false, TextEditable = false, Visible = false,
}, keyPanel)
round(linkBox, 6)
local forget = button(keyPanel, "ЗАБЫТЬ КЛЮЧ", color.card)
forget.Position, forget.Size = UDim2.fromOffset(17, 350), UDim2.new(1, -34, 0, 32)
local storageNote = text(keyPanel, "Проверенный ключ сохраняется на устройстве.", 10, color.muted)
storageNote.Position, storageNote.Size, storageNote.TextWrapped, storageNote.TextTruncate = UDim2.fromOffset(17, 390), UDim2.new(1, -34, 0, 32), true, Enum.TextTruncate.None
storageNote.TextYAlignment = Enum.TextYAlignment.Top

local function setStatus(message, tint)
    if state.alive then status.Text, status.TextColor3 = message, tint or color.muted end
end
local function refresh()
    for index, card in ipairs(cardWidgets) do
        local selected = index == state.selected
        card.outline.Color = selected and color.accent or color.line
        card.outline.Transparency = selected and 0.05 or 0.4
        card.frame.BackgroundColor3 = selected and Color3.fromRGB(40, 35, 57) or color.card
        card.marker.Visible = selected
        card.selected.Visible = selected
    end
    launch.Text = state.busy and "ПОДОЖДИ..." or ("ЗАПУСТИТЬ  /  " .. SETTINGS.scripts[state.selected].title)
end
local function layout()
    if not state.alive then return end
    local cam = workspace.CurrentCamera
    local size = cam and cam.ViewportSize or Vector2.new(800, 600)
    local w, h = math.min(800, math.max(1, size.X - 20)), math.min(490, math.max(1, size.Y - 20))
    window.Size = UDim2.fromOffset(w, h)
    local thumbWidth = w < 360 and 90 or 142
    local textX = thumbWidth + 18
    for _, card in ipairs(cardWidgets) do
        card.pic.Size = UDim2.fromOffset(thumbWidth, 80)
        card.name.Position, card.name.Size = UDim2.fromOffset(textX, 15), UDim2.new(1, -textX - 10, 0, 20)
        card.sub.Position, card.sub.Size = UDim2.fromOffset(textX, 39), UDim2.new(1, -textX - 10, 0, 18)
        card.selected.Position, card.selected.Size = UDim2.fromOffset(textX, 64), UDim2.new(1, -textX - 10, 0, 14)
    end
    local bodyHeight = math.max(1, h - 82)
    if w >= 590 then
        cards.Position, cards.Size = UDim2.fromOffset(0, 0), UDim2.new(0.58, -6, 0, bodyHeight)
        keyPanel.Position, keyPanel.Size = UDim2.new(0.58, 6, 0, 0), UDim2.new(0.42, -6, 0, math.max(bodyHeight, 430))
        body.CanvasSize = UDim2.fromOffset(0, math.max(bodyHeight, 430))
    else
        cards.Position, cards.Size = UDim2.fromOffset(0, 0), UDim2.new(1, -4, 0, 340)
        keyPanel.Position, keyPanel.Size = UDim2.fromOffset(0, 350), UDim2.new(1, -4, 0, 430)
        body.CanvasSize = UDim2.fromOffset(0, 790)
    end
end

local function loadSdk()
    if type(loadstring) ~= "function" then return nil, "Исполнитель не поддерживает loadstring." end
    local ok, sdk = pcall(function()
        local bodyText = game:HttpGet(SETTINGS.sdkUrl)
        assert(type(bodyText) == "string" and #bodyText > 0 and #bodyText <= 4 * 1024 * 1024, "invalid SDK response")
        local chunk, err = loadstring(bodyText, "@JnkieSDK")
        assert(chunk, err)
        return chunk()
    end)
    if not ok or type(sdk) ~= "table" or type(sdk.check_key) ~= "function" then
        return nil, "SDK Jnkie недоступен. Проверь интернет и исполнитель."
    end
    sdk.identifier, sdk.provider, sdk.service = SETTINGS.identifier, SETTINGS.provider, SETTINGS.service
    return sdk
end
local function asyncOperation(label, timeoutCanRelease, worker, done)
    if not state.alive or state.busy then return end
    state.busy, state.generation = true, state.generation + 1
    local generation = state.generation
    local function current() return state.alive and state.generation == generation end
    setStatus(label); refresh()
    task.spawn(function()
        local ok, a, b = pcall(worker, current)
        if not current() then return end
        state.busy = false
        if not ok then done(false, "Не удалось выполнить запрос. Попробуй ещё раз.") else done(a, b) end
        refresh()
    end)
    task.delay(20, function()
        if not current() or not state.busy then return end
        if timeoutCanRelease then
            state.generation, state.busy = state.generation + 1, false
            setStatus("Нет ответа от Jnkie. Попробуй ещё раз.", color.red)
            refresh()
        else
            setStatus("Загрузка ещё выполняется; ожидаем ответ Jnkie.", color.muted)
        end
    end)
end
local function configuredService()
    return type(SETTINGS.service) == "string" and SETTINGS.service:match("%S") ~= nil
end
local function startScript()
    if not state.verifiedKey then setStatus("Сначала активируй ключ.", color.red); return end
    if type(loadstring) ~= "function" then setStatus("Исполнитель не поддерживает loadstring.", color.red); return end
    local entry = SETTINGS.scripts[state.selected]
    local url = SETTINGS.rawBase .. entry.path
    asyncOperation("Загружаем " .. entry.title .. "...", false, function(current)
        local ok, source = pcall(function() return game:HttpGet(url) end)
        if not ok or type(source) ~= "string" or #source == 0 or #source > 20 * 1024 * 1024 then
            return false, "Не удалось получить файл игры с GitHub."
        end
        if not current() then return false, "Запуск отменён." end
        local chunk, err = loadstring(source, "@" .. entry.path)
        if not chunk then return false, "Ошибка синтаксиса файла игры: " .. tostring(err) end
        if not current() then return false, "Запуск отменён." end
        local ran, runError = pcall(chunk)
        if not ran then return false, "Ошибка запуска файла игры: " .. tostring(runError) end
        return true
    end, function(ok, message)
        if ok then
            setStatus("Код игры запущен. Проверь меню в игре.", color.green)
        else
            setStatus(message or "Не удалось запустить скрипт.", color.red)
        end
    end)
end
local function verifyKey(key, autoStart)
    if not configuredService() then setStatus("Название сервиса Jnkie ещё не настроено.", color.red); return end
    key = type(key) == "string" and key:match("^%s*(.-)%s*$") or ""
    if #key == 0 or #key > 1024 then setStatus("Введи корректный ключ.", color.red); return end
    state.verifiedKey = nil
    asyncOperation("Проверяем ключ...", true, function(current)
        local sdk, err = loadSdk()
        if not sdk then return false, err end
        if not current() then return false, "Проверка отменена." end
        local result = sdk.check_key(key)
        if type(result) ~= "table" then return false, "Некорректный ответ Jnkie." end
        if result.valid ~= true then return false, "Ключ не подтверждён Jnkie." end
        return true
    end, function(ok, message)
        if not ok then setStatus(message or "Ключ не подтверждён.", color.red); return end
        local currentKey = type(keyBox.Text) == "string" and keyBox.Text:match("^%s*(.-)%s*$") or ""
        if currentKey ~= key then
            setStatus("Ключ изменён во время проверки. Активируй новый ключ.", color.red)
            return
        end
        state.verifiedKey = key
        local saved = saveRemembered(key, SETTINGS.scripts[state.selected].id)
        setStatus(saved and "Ключ подтверждён и сохранён." or "Ключ подтверждён; сохранение недоступно.", color.green)
        if autoStart then task.defer(function() if state.alive then startScript() end end) end
    end)
end
for index, card in ipairs(cardWidgets) do
    keep(card.frame.Activated:Connect(function()
        if state.busy then return end
        state.selected = index
        if state.verifiedKey then
            saveRemembered(state.verifiedKey, SETTINGS.scripts[index].id)
            setStatus("Выбрана игра. Ключ подтверждён.", color.green)
        else
            setStatus("Выбрана игра. Введи ключ.")
        end
        refresh()
    end))
end
keep(getKey.Activated:Connect(function()
    local copy = setclipboard or toclipboard or (clipboard and clipboard.set)
    if type(copy) == "function" and pcall(copy, SETTINGS.getKeyUrl) then
        linkBox.Visible = false
        setStatus("Ссылка получения ключа скопирована.", color.green)
    else
        linkBox.Visible = true
        setStatus("Скопируй ссылку из поля ниже.")
    end
end))
keep(activate.Activated:Connect(function() verifyKey(keyBox.Text, false) end))
keep(launch.Activated:Connect(startScript))
keep(forget.Activated:Connect(function()
    if state.busy then setStatus("Дождись завершения текущего запроса."); return end
    state.verifiedKey = nil
    keyBox.Text = ""
    local removed, confirmed = false, false
    if type(isfile) == "function" then
        local ok, exists = pcall(isfile, SAVE_FILE)
        if ok and not exists then removed, confirmed = true, true end
    end
    if not removed and type(delfile) == "function" then removed = pcall(delfile, SAVE_FILE) end
    if removed and not confirmed and type(isfile) == "function" then
        local ok, exists = pcall(isfile, SAVE_FILE)
        confirmed = ok and not exists
        if ok and exists then removed = false end
    end
    if confirmed then
        setStatus("Сохранённый ключ удалён.")
    elseif removed then
        setStatus("Запрос на удаление ключа выполнен; проверить файл не удалось.")
    else
        setStatus("Ключ очищен из памяти. Не удалось удалить локальный файл.", color.red)
    end
end))
keep(keyBox:GetPropertyChangedSignal("Text"):Connect(function()
    if state.verifiedKey and keyBox.Text ~= state.verifiedKey then
        state.verifiedKey = nil
        setStatus("Ключ изменён. Активируй его снова.")
    end
end))
local drag
keep(header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        drag = { input = input, start = input.Position, position = window.Position }
    end
end))
keep(UIS.InputChanged:Connect(function(input)
    if not drag then return end
    local same = input == drag.input or (drag.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
    if not same then return end
    local delta = input.Position - drag.start
    window.Position = UDim2.new(drag.position.X.Scale, drag.position.X.Offset + delta.X, drag.position.Y.Scale, drag.position.Y.Offset + delta.Y)
end))
keep(UIS.InputEnded:Connect(function(input) if drag and input == drag.input then drag = nil end end))
keep(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
local controller = {}
function controller.Stop()
    if not state.alive then return end
    state.alive, state.generation = false, state.generation + 1
    for _, connection in ipairs(state.connections) do pcall(function() connection:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    if rawget(env, "PhoneixeLoader") == controller then env.PhoneixeLoader = nil end
end
env.PhoneixeLoader = controller
keep(close.Activated:Connect(controller.Stop))
layout(); refresh()
local bootstrapKey = rawget(env, "PHONEIXE_BOOTSTRAP_KEY")
env.PHONEIXE_BOOTSTRAP_KEY = nil
if remembered then
    keyBox.Text = remembered.key
    task.defer(function() if state.alive then verifyKey(remembered.key, true) end end)
elseif type(bootstrapKey) == "string" and #bootstrapKey > 0 and #bootstrapKey <= 1024 then
    keyBox.Text = bootstrapKey
    task.defer(function() if state.alive then verifyKey(bootstrapKey, false) end end)
end

