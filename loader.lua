-- Phoneixe Loader: keyless manual selection of public game scripts.
local SETTINGS = {
    rawBase = "https://raw.githubusercontent.com/menfood27-prog/loader/main/",
    scripts = {
        -- Place IDs: official Roblox game pages, observed 2026-12-20.
        -- Source: ProjectX_Chambered.lua
        { id = "chambered", title = "CHAMBERED", subtitle = "Project X", placeId = 89772838187511, path = "games/chambered.lua" },
        -- Source: ProjectX_v27.lua.txt
        { id = "lostfront", title = "THE LOST FRONT", subtitle = "Project X", placeId = 102871156420149, path = "games/lost_front.lua" },
        -- Source: SaladVisuals_Phoneixe.luau
        { id = "austerity", title = "AUSTERITY", subtitle = "Phoneixe", placeId = 138857780930989, path = "games/austerity.lua" },
    },
}

local env = type(getgenv) == "function" and getgenv() or _G

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
while not player do
    task.wait()
    player = Players.LocalPlayer
end
local playerGui = player:WaitForChild("PlayerGui")
local existing = rawget(env, "PhoneixeLoader")
if type(existing) == "table" and type(existing.Stop) == "function" then pcall(existing.Stop) end

local state = { alive = true, busy = false, generation = 0, selected = 1, connections = {} }
local SAVE_DIR = "Phoneixe_Loader"
local LANGUAGE_FILE = "Phoneixe_Loader/language.txt"
local function validLanguage(value)
    return value == "RU" or value == "EN"
end
local initialLanguage = rawget(env, "PHONEIXE_LANGUAGE")
if not validLanguage(initialLanguage) and type(readfile) == "function" then
    local ok, saved = pcall(readfile, LANGUAGE_FILE)
    if ok and type(saved) == "string" then initialLanguage = saved:match("^%s*(.-)%s*$") end
end
state.language = validLanguage(initialLanguage) and initialLanguage or "RU"
env.PHONEIXE_LANGUAGE = state.language
local languageBus = rawget(env, "PHONEIXE_LOCALE_BUS")
if type(languageBus) ~= "table" or type(languageBus.handlers) ~= "table" then
    languageBus = { handlers = {} }
    env.PHONEIXE_LOCALE_BUS = languageBus
end
local function saveLanguage(language)
    env.PHONEIXE_LANGUAGE = language
    local saved = false
    if type(writefile) == "function" and type(isfolder) == "function" and type(makefolder) == "function" then
        saved = pcall(function()
            if not isfolder(SAVE_DIR) then makefolder(SAVE_DIR) end
            writefile(LANGUAGE_FILE, language)
        end)
    end
    for handler in pairs(languageBus.handlers) do pcall(handler, language) end
    return saved
end
local english = {
 ["ВЫБЕРИ ИГРУ"] = "SELECT A GAME", ["ВЫБРАНО"] = "SELECTED", ["ВЫБРАННАЯ ИГРА"] = "SELECTED GAME", ["БЕЗ КЛЮЧА"] = "NO KEY REQUIRED",
 ["Выбери игру и нажми «Запустить»."] = "Select a game and press Launch.", ["Выбрана игра. Нажми «Запустить»."] = "Game selected. Press Launch.",
 ["ЗАПУСТИТЬ  /  "] = "LAUNCH  /  ", ["ПОДОЖДИ..."] = "PLEASE WAIT...", ["Исполнитель не поддерживает loadstring."] = "Your executor does not support loadstring.",
 ["Не удалось выполнить запрос. Попробуй ещё раз."] = "The request failed. Please try again.", ["Загрузка ещё выполняется; ожидаем ответ."] = "Still loading; waiting for a response.",
 ["Загружаем "] = "Loading ", ["Не удалось получить файл игры с GitHub."] = "Could not download the game file from GitHub.", ["Запуск отменён."] = "Launch cancelled.",
 ["Ошибка синтаксиса файла игры: "] = "Game script syntax error: ", ["Ошибка запуска файла игры: "] = "Game script error: ",
 ["Код игры запущен. Проверь меню в игре."] = "Game script started. Check the in-game menu.", ["Не удалось запустить скрипт."] = "Could not start the script.",
}
local prefixes = { "Загружаем ", "Ошибка синтаксиса файла игры: ", "Ошибка запуска файла игры: " }
local function translate(message)
    if state.language ~= "EN" or type(message) ~= "string" then return message end
    if english[message] then return english[message] end
    for _, prefix in ipairs(prefixes) do
        if message:sub(1, #prefix) == prefix then return english[prefix] .. message:sub(#prefix + 1) end
    end
    return message
end
local color = {
    base = Color3.fromRGB(6, 6, 8), panel = Color3.fromRGB(15, 15, 18),
    card = Color3.fromRGB(22, 22, 26), line = Color3.fromRGB(52, 52, 64),
    text = Color3.fromRGB(240, 240, 245), muted = Color3.fromRGB(150, 150, 162),
    accent = Color3.fromRGB(240, 240, 245), green = Color3.fromRGB(111, 226, 177),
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
round(window, 9); stroke(window, color.line, 0.12)
create("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(216, 216, 224)),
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
brand.Font, brand.Position, brand.Size = Enum.Font.GothamBold, UDim2.fromOffset(56, 10), UDim2.new(1, -186, 0, 22)
local tagline = text(header, "SELECT  /  CONNECT  /  PLAY", 10, color.muted)
tagline.Position, tagline.Size = UDim2.fromOffset(57, 33), UDim2.new(1, -186, 0, 14)
local close = button(header, "×", color.card)
close.AnchorPoint, close.Position, close.Size, close.TextSize = Vector2.new(1, 0), UDim2.new(1, -14, 0, 12), UDim2.fromOffset(34, 34), 22
local languageButton = button(header, "RU / EN", color.card)
languageButton.AnchorPoint, languageButton.Position, languageButton.Size = Vector2.new(1, 0), UDim2.new(1, -54, 0, 12), UDim2.fromOffset(62, 34)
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
    round(card, 7)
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
local detailsPanel = create("Frame", { BackgroundColor3 = color.panel, BorderSizePixel = 0 }, body)
round(detailsPanel, 7); stroke(detailsPanel, color.line, 0.3)
create("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255,255,255), Color3.fromRGB(216,216,224)), Rotation = 105 }, detailsPanel)
local detailHeading = text(detailsPanel, "ВЫБРАННАЯ ИГРА", 11, color.muted)
detailHeading.Font, detailHeading.Position, detailHeading.Size = Enum.Font.GothamBold, UDim2.fromOffset(17,15), UDim2.new(1,-34,0,20)
local detailImage = create("ImageLabel", { Position = UDim2.fromOffset(17,43), Size = UDim2.new(1,-34,0,120), BackgroundColor3 = color.base, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop }, detailsPanel)
round(detailImage, 7)
local detailName = text(detailsPanel, "", 17, color.text)
detailName.Font, detailName.Position, detailName.Size = Enum.Font.GothamBold, UDim2.fromOffset(17,176), UDim2.new(1,-34,0,23)
local detailSub = text(detailsPanel, "", 11, color.muted)
detailSub.Position, detailSub.Size = UDim2.fromOffset(17,201), UDim2.new(1,-34,0,18)
local noKey = text(detailsPanel, "БЕЗ КЛЮЧА", 10, color.green)
noKey.Font, noKey.Position, noKey.Size = Enum.Font.GothamBold, UDim2.fromOffset(17,228), UDim2.new(1,-34,0,15)
local launch = button(detailsPanel, "ЗАПУСТИТЬ", color.accent)
launch.Position, launch.Size, launch.TextColor3 = UDim2.fromOffset(17,255), UDim2.new(1,-34,0,42), color.base
local status = text(detailsPanel, "Выбери игру и нажми «Запустить».", 11, color.muted)
status.Position, status.Size, status.TextWrapped, status.TextTruncate = UDim2.fromOffset(17,308), UDim2.new(1,-34,0,48), true, Enum.TextTruncate.None
status.TextYAlignment = Enum.TextYAlignment.Top

local function setStatus(message, tint)
    state.statusMessage = message
    if state.alive then status.Text, status.TextColor3 = translate(message), tint or color.muted end
end
local function refresh()
    for index, card in ipairs(cardWidgets) do
        local selected = index == state.selected
        card.outline.Color = selected and color.accent or color.line
        card.outline.Transparency = selected and 0.05 or 0.4
        card.frame.BackgroundColor3 = selected and Color3.fromRGB(34, 34, 40) or color.card
        card.marker.Visible = selected
        card.selected.Visible = selected
    end
    local entry = SETTINGS.scripts[state.selected]
    detailName.Text, detailSub.Text = entry.title, entry.subtitle
    detailImage.Image = string.format("rbxthumb://type=GameThumbnail&id=%.0f&w=384&h=216", entry.placeId)
    launch.Text = state.busy and translate("ПОДОЖДИ...") or (translate("ЗАПУСТИТЬ  /  ") .. entry.title)
end
local function applyLanguage()
    languageButton.Text = state.language .. "  /  " .. (state.language == "RU" and "EN" or "RU")
    listHeading.Text, detailHeading.Text = translate("ВЫБЕРИ ИГРУ"), translate("ВЫБРАННАЯ ИГРА")
    noKey.Text = translate("БЕЗ КЛЮЧА")
    tagline.Text = state.language == "RU" and "ВЫБОР  /  ЗАПУСК  /  ИГРА" or "SELECT  /  LAUNCH  /  PLAY"
    for _, card in ipairs(cardWidgets) do card.selected.Text = translate("ВЫБРАНО") end
    status.Text = translate(state.statusMessage or "Выбери игру и нажми «Запустить».")
    refresh()
end
local function syncLanguage(language)
    if state.alive and validLanguage(language) then state.language = language; applyLanguage() end
end
languageBus.handlers[syncLanguage] = true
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
        detailsPanel.Position, detailsPanel.Size = UDim2.new(0.58, 6, 0, 0), UDim2.new(0.42, -6, 0, math.max(bodyHeight, 370))
        body.CanvasSize = UDim2.fromOffset(0, math.max(bodyHeight, 370))
    else
        cards.Position, cards.Size = UDim2.fromOffset(0, 0), UDim2.new(1, -4, 0, 340)
        detailsPanel.Position, detailsPanel.Size = UDim2.fromOffset(0, 350), UDim2.new(1, -4, 0, 370)
        body.CanvasSize = UDim2.fromOffset(0, 720)
    end
end

local function asyncOperation(label, worker, done)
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
        setStatus("Загрузка ещё выполняется; ожидаем ответ.", color.muted)
    end)
end
local function startScript()
    if type(loadstring) ~= "function" then setStatus("Исполнитель не поддерживает loadstring.", color.red); return end
    local entry = SETTINGS.scripts[state.selected]
    local url = SETTINGS.rawBase .. entry.path
    asyncOperation("Загружаем " .. entry.title .. "...", function(current)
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
for index, card in ipairs(cardWidgets) do
    keep(card.frame.Activated:Connect(function()
        if state.busy then return end
        state.selected = index
        setStatus("Выбрана игра. Нажми «Запустить».")
        refresh()
    end))
end
keep(launch.Activated:Connect(startScript))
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
    languageBus.handlers[syncLanguage] = nil
    for _, connection in ipairs(state.connections) do pcall(function() connection:Disconnect() end) end
    pcall(function() gui:Destroy() end)
    if rawget(env, "PhoneixeLoader") == controller then env.PhoneixeLoader = nil end
end
env.PhoneixeLoader = controller
keep(close.Activated:Connect(controller.Stop))
keep(languageButton.Activated:Connect(function()
    saveLanguage(state.language == "RU" and "EN" or "RU")
end))
layout(); applyLanguage()
