-- N E X O R A
-- v2.0

local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local vim

pcall(function()
    vim = game:GetService("VirtualInputManager")
end)

local config = {
    version = "2.0",

    logo = "https://i.pinimg.com/736x/74/1b/ff/741bff9e1ab70f0a9ab99f34afbe17dd.jpg",
    logoFile = "nexora_741bff9e.jpg",

    intro = true,
    animations = true,

    maxTargets = 24,
    defaultDelay = 0.5,

    width = 510,
    height = 490,
}

local palette = {
    black = Color3.fromRGB(0, 0, 0),
    background = Color3.fromRGB(8, 8, 8),
    surface = Color3.fromRGB(13, 13, 13),
    elevated = Color3.fromRGB(21, 21, 21),
    hover = Color3.fromRGB(29, 29, 29),

    line = Color3.fromRGB(35, 35, 35),
    border = Color3.fromRGB(48, 48, 48),

    white = Color3.fromRGB(239, 239, 239),
    silver = Color3.fromRGB(184, 184, 184),
    muted = Color3.fromRGB(124, 124, 124),
    dim = Color3.fromRGB(83, 83, 83),
}

local font = Enum.Font.Gotham
local medium = Enum.Font.GothamMedium
local bold = Enum.Font.GothamBold
local mono = Enum.Font.Code

local previous = playerGui:FindFirstChild("NexoraUI")

if previous then
    local shutdown = previous:FindFirstChild("Shutdown")

    if shutdown and shutdown:IsA("BindableEvent") then
        shutdown:Fire()
    end

    previous:Destroy()
end

local alive = true
local running = false
local selecting = false
local minimized = false
local sequential = false
local lowPower = false
local ready = false

local targets = {}
local connections = {}
local activeTweens = {}
local graphicBackup = {}

local total = 0
local errors = 0
local limit = 0

local sequence = 1
local cursor = 1
local nextSequence = 0

local fps = 0
local cps = 0
local currentPage = 1

local logoAsset = nil
local logoObjects = {}

local function listen(signal, callback)
    local connection = signal:Connect(callback)

    connections[#connections + 1] = connection

    return connection
end

local function new(class, parent, properties)
    local object = Instance.new(class)

    for property, value in pairs(properties or {}) do
        object[property] = value
    end

    object.Parent = parent

    return object
end

local function round(object, radius)
    return new("UICorner", object, {
        CornerRadius = UDim.new(0, radius or 5)
    })
end

local function outline(object, color)
    return new("UIStroke", object, {
        Color = color or palette.line,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    })
end

local function tween(object, duration, properties)
    if not alive or not object.Parent then
        return
    end

    local previousTween = activeTweens[object]

    if previousTween then
        previousTween:Cancel()
    end

    if lowPower or not config.animations then
        for key, value in pairs(properties) do
            object[key] = value
        end

        return
    end

    local animation = TweenService:Create(
        object,
        TweenInfo.new(
            duration,
            Enum.EasingStyle.Quart,
            Enum.EasingDirection.Out
        ),
        properties
    )

    activeTweens[object] = animation

    animation.Completed:Once(function()
        if activeTweens[object] == animation then
            activeTweens[object] = nil
        end
    end)

    animation:Play()
end

local function frame(parent, x, y, w, h, color)
    return new("Frame", parent, {
        Size = UDim2.fromOffset(w, h),
        Position = UDim2.fromOffset(x, y),

        BackgroundColor3 = color or palette.surface,
        BorderSizePixel = 0
    })
end

local function text(parent, value, x, y, w, h, size, color, face)
    return new("TextLabel", parent, {
        Size = UDim2.fromOffset(w, h),
        Position = UDim2.fromOffset(x, y),

        BackgroundTransparency = 1,

        Font = face or font,
        Text = value,
        TextSize = size or 13,
        TextColor3 = color or palette.white,

        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })
end

local function line(parent, y, x, width)
    return frame(
        parent,
        x or 0,
        y,
        width or config.width,
        1,
        palette.line
    )
end

local function button(parent, value, x, y, w, h, background)
    local object = new("TextButton", parent, {
        Size = UDim2.fromOffset(w, h),
        Position = UDim2.fromOffset(x, y),

        BackgroundColor3 = background or palette.surface,
        BackgroundTransparency = background and 0 or 1,

        BorderSizePixel = 0,

        Text = value,
        TextColor3 = palette.silver,
        TextSize = 13,

        Font = medium,
        AutoButtonColor = false
    })

    if background then
        round(object, 5)
    end

    return object
end

local function hover(object, normal, over)
    object.MouseEnter:Connect(function()
        tween(object, 0.12, {
            TextColor3 = over or palette.white
        })
    end)

    object.MouseLeave:Connect(function()
        tween(object, 0.12, {
            TextColor3 = normal or palette.muted
        })
    end)
end

local function field(parent, value, x, y, w, h)
    local object = new("TextBox", parent, {
        Size = UDim2.fromOffset(w, h),
        Position = UDim2.fromOffset(x, y),

        BackgroundColor3 = palette.surface,
        BorderSizePixel = 0,

        Font = mono,
        TextSize = 14,
        TextColor3 = palette.white,

        Text = tostring(value),
        ClearTextOnFocus = false
    })

    round(object, 4)

    local border = outline(object, palette.line)

    object.Focused:Connect(function()
        tween(border, 0.15, {
            Color = palette.muted
        })
    end)

    object.FocusLost:Connect(function()
        tween(border, 0.15, {
            Color = palette.line
        })
    end)

    return object
end

local function number(value, fallback, minimum, maximum)
    local cleaned = tostring(value):gsub(",", ".")
    local result = tonumber(cleaned)

    if not result or result ~= result then
        return fallback
    end

    if math.abs(result) == math.huge then
        return fallback
    end

    return math.clamp(result, minimum, maximum)
end

local function setText(object, value)
    if object.Text ~= value then
        object.Text = value
    end
end

-- Изображение хранится отдельно от интерфейса.
-- Повторно скачивать его при каждом запуске не нужно.

local function fetchLogo()
    local environment = getfenv()

    local getAsset =
        environment.getcustomasset
        or environment.getsynasset

    local saveFile = environment.writefile
    local fileExists = environment.isfile

    if type(getAsset) ~= "function" then
        return nil
    end

    if type(fileExists) == "function" then
        local exists, result = pcall(
            fileExists,
            config.logoFile
        )

        if exists and result then
            local ok, asset = pcall(
                getAsset,
                config.logoFile
            )

            if ok and asset then
                return asset
            end
        end
    end

    if type(saveFile) ~= "function" then
        return nil
    end

    local ok, data = pcall(function()
        return game:HttpGet(config.logo)
    end)

    if not ok or type(data) ~= "string" then
        return nil
    end

    if #data < 100 or #data > 5 * 1024 * 1024 then
        return nil
    end

    -- Проверяем, что получено JPEG-изображение.

    if data:sub(1, 3) ~= "\255\216\255" then
        return nil
    end

    local saved = pcall(
        saveFile,
        config.logoFile,
        data
    )

    if not saved then
        return nil
    end

    local loaded, asset = pcall(
        getAsset,
        config.logoFile
    )

    if loaded then
        return asset
    end

    return nil
end

local function logo(parent, x, y, size)
    local image = new("ImageLabel", parent, {
        Size = UDim2.fromOffset(size, size),
        Position = UDim2.fromOffset(x, y),

        BackgroundTransparency = 1,

        Image = logoAsset or "",
        ImageColor3 = Color3.new(1, 1, 1),

        ScaleType = Enum.ScaleType.Fit,

        Visible = logoAsset ~= nil
    })

    logoObjects[#logoObjects + 1] = image

    return image
end

local screen = new("ScreenGui", playerGui, {
    Name = "NexoraUI",

    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999999,

    ZIndexBehavior = Enum.ZIndexBehavior.Sibling
})

local shutdown = new("BindableEvent", screen, {
    Name = "Shutdown"
})

local window = frame(
    screen,
    0, 0,
    config.width,
    config.height,
    palette.background
)

window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Visible = false
window.ClipsDescendants = true
window.ZIndex = 5

round(window, 10)
outline(window, palette.border)

local scale = new("UIScale", window, {
    Scale = 1
})

local normalScale = 1

local function resizeWindow()
    local camera = workspace.CurrentCamera

    if not camera then
        return
    end

    local viewport = camera.ViewportSize

    normalScale = math.max(
        0.1,
        math.min(
            1,
            (viewport.X - 20) / config.width,
            (viewport.Y - 20) / config.height
        )
    )

    scale.Scale = normalScale

    if window.Visible then
        window.Position = UDim2.fromScale(0.5, 0.5)
    end
end

resizeWindow()

local cameraConnection

local function bindCamera()
    if cameraConnection then
        cameraConnection:Disconnect()
    end

    local camera = workspace.CurrentCamera

    if camera then
        cameraConnection = camera:GetPropertyChangedSignal(
            "ViewportSize"
        ):Connect(resizeWindow)
    end

    resizeWindow()
end

bindCamera()

listen(
    workspace:GetPropertyChangedSignal("CurrentCamera"),
    bindCamera
)

-- Верхняя часть окна

local header = frame(
    window,
    0, 0,
    510, 80,
    palette.black
)

local headerLogo = logo(header, 10, 4, 72)

local brand = text(
    header,
    "N E X O R A",
    90, 20,
    200, 26,
    19,
    palette.white,
    bold
)

local version = text(
    header,
    "v" .. config.version,
    91, 45,
    100, 16,
    12,
    palette.muted,
    mono
)

local minimize = button(
    header,
    "—",
    425, 21,
    32, 34
)

minimize.TextSize = 17
minimize.TextColor3 = palette.muted

hover(minimize)

local close = button(
    header,
    "×",
    464, 21,
    32, 34
)

close.TextSize = 23
close.TextColor3 = palette.muted

hover(close)

line(window, 80)

-- Вкладки

local tabs = frame(
    window,
    0, 81,
    510, 46,
    palette.background
)

local tabNames = {
    "Кнопки",
    "Производительность",
    "Настройки"
}

local tabPositions = { 20, 118, 333 }
local tabWidths = { 72, 188, 104 }

local tabButtons = {}
local pages = {}

for index, name in ipairs(tabNames) do
    local tab = button(
        tabs,
        name,
        tabPositions[index], 0,
        tabWidths[index], 45
    )

    tab.TextSize = 13

    tab.TextXAlignment = Enum.TextXAlignment.Left

    tab.TextColor3 = index == 1
        and palette.white
        or palette.muted

    tabButtons[index] = tab

    local page = frame(
        window,
        20, 140,
        470, 302,
        palette.background
    )

    page.BackgroundTransparency = 1
    page.Visible = index == 1

    pages[index] = page
end

line(window, 127)

local underline = frame(
    tabs,
    20, 44,
    55, 2,
    palette.white
)

local underlineWidths = {
    55, 158, 82
}

local function selectPage(index)
    if currentPage == index then
        return
    end

    currentPage = index

    for i, page in ipairs(pages) do
        page.Visible = i == index

        tween(tabButtons[i], 0.16, {
            TextColor3 = i == index
                and palette.white
                or palette.muted
        })
    end

    tween(underline, 0.23, {
        Position = UDim2.fromOffset(
            tabPositions[index],
            44
        ),

        Size = UDim2.fromOffset(
            underlineWidths[index],
            2
        )
    })

    local page = pages[index]

    if config.animations and not lowPower then
        page.Position = UDim2.fromOffset(20, 145)

        tween(page, 0.18, {
            Position = UDim2.fromOffset(20, 140)
        })
    end
end

for index, tab in ipairs(tabButtons) do
    local id = index

    tab.Activated:Connect(function()
        selectPage(id)
    end)
end

-- Нижняя строка состояния

line(window, 451)

local indicator = frame(
    window,
    20, 468,
    6, 6,
    palette.dim
)

round(indicator, 99)

local statusLabel = text(
    window,
    "Остановлен",
    35, 456,
    210, 29,
    11,
    palette.muted
)

local counterLabel = text(
    window,
    "0",
    244, 456,
    85, 29,
    12,
    palette.silver,
    mono
)

counterLabel.TextXAlignment = Enum.TextXAlignment.Right

local cpsLabel = text(
    window,
    "0 CPS",
    334, 456,
    75, 29,
    12,
    palette.silver,
    mono
)

cpsLabel.TextXAlignment = Enum.TextXAlignment.Right

local fpsLabel = text(
    window,
    "-- FPS",
    412, 456,
    78, 29,
    12,
    palette.silver,
    mono
)

fpsLabel.TextXAlignment = Enum.TextXAlignment.Right

local messageUntil = 0

local function message(value, duration)
    if not alive then
        return
    end

    statusLabel.Text = value

    messageUntil = os.clock() + (duration or 2.5)
end

-- Перетаскивание окна

local function draggable(handle, object)
    local dragging = false
    local inputObject
    local origin
    local start
    local wasMoved = false

    listen(handle.InputBegan, function(input)
        local kind = input.UserInputType

        if kind ~= Enum.UserInputType.MouseButton1
            and kind ~= Enum.UserInputType.Touch then
            return
        end

        dragging = true
        wasMoved = false

        inputObject = input
        origin = input.Position
        start = object.Position
    end)

    listen(Input.InputChanged, function(input)
        if not dragging or not inputObject then
            return
        end

        local mouse =
            inputObject.UserInputType ==
                Enum.UserInputType.MouseButton1
            and input.UserInputType ==
                Enum.UserInputType.MouseMovement

        local touch =
            inputObject.UserInputType ==
                Enum.UserInputType.Touch
            and input == inputObject

        if not mouse and not touch then
            return
        end

        local camera = workspace.CurrentCamera

        if not camera then
            return
        end

        local delta = input.Position - origin

        if delta.Magnitude > 5 then
            wasMoved = true
        end

        local viewport = camera.ViewportSize
        local size = object.AbsoluteSize
        local anchor = object.AnchorPoint

        local x = start.X.Scale * viewport.X
            + start.X.Offset
            + delta.X

        local y = start.Y.Scale * viewport.Y
            + start.Y.Offset
            + delta.Y

        local minX = size.X * anchor.X
        local minY = size.Y * anchor.Y

        x = math.clamp(
            x,
            minX,
            math.max(
                minX,
                viewport.X - size.X + minX
            )
        )

        y = math.clamp(
            y,
            minY,
            math.max(
                minY,
                viewport.Y - size.Y + minY
            )
        )

        object.Position = UDim2.fromOffset(x, y)
    end)

    listen(Input.InputEnded, function(input)
        if input == inputObject then
            dragging = false
            inputObject = nil
        end
    end)

    return function()
        return wasMoved
    end
end

draggable(header, window)

-- Свёрнутое меню

local floating = button(
    screen,
    "N E X O R A",
    16, 180,
    108, 46,
    palette.black
)

floating.Visible = false
floating.TextSize = 10
floating.TextColor3 = palette.white
floating.ZIndex = 8

outline(floating, palette.border)

local floatingLogo = logo(
    floating,
    2, 2,
    42
)

local floatingMoved = draggable(floating, floating)

local floatingState = frame(
    floating,
    3, 42,
    40, 2,
    palette.white
)

floatingState.Visible = false

local windowRevision = 0

local function showWindow(value)
    if not ready or selecting then
        return
    end

    minimized = not value

    windowRevision += 1

    local revision = windowRevision

    if value then
        floating.Visible = false
        window.Visible = true

        if config.animations and not lowPower then
            scale.Scale = normalScale * 0.975
        end

        tween(scale, 0.2, {
            Scale = normalScale
        })
    else
        floating.Visible = true

        tween(scale, 0.14, {
            Scale = normalScale * 0.975
        })

        if lowPower or not config.animations then
            window.Visible = false
        else
            task.delay(0.14, function()
                if alive
                    and minimized
                    and revision == windowRevision then

                    window.Visible = false
                end
            end)
        end
    end
end

minimize.Activated:Connect(function()
    showWindow(false)
end)

floating.Activated:Connect(function()
    if not floatingMoved() then
        showWindow(true)
    end
end)

-- Небольшие переключатели без дополнительных эффектов

local function switch(parent, x, y, initial, callback)
    local track = button(
        parent,
        "",
        x, y,
        36, 20,
        initial and palette.white or palette.hover
    )

    round(track, 99)

    local knob = frame(
        track,
        initial and 19 or 3,
        3,
        14, 14,
        initial and palette.black or palette.muted
    )

    round(knob, 99)

    local state = initial

    local function set(value, silent)
        state = value

        tween(track, 0.14, {
            BackgroundColor3 = value
                and palette.white
                or palette.hover
        })

        tween(knob, 0.15, {
            Position = UDim2.fromOffset(
                value and 19 or 3,
                3
            ),

            BackgroundColor3 = value
                and palette.black
                or palette.muted
        })

        if not silent and callback then
            callback(value)
        end
    end

    track.Activated:Connect(function()
        set(not state)
    end)

    return {
        set = set,

        get = function()
            return state
        end
    }
end

-- Список кнопок

local clickPage = pages[1]

local countLabel = text(
    clickPage,
    "Выбранные кнопки",
    0, 0,
    290, 30,
    14,
    palette.white,
    medium
)

local addButton = button(
    clickPage,
    "+ Добавить",
    344, 0,
    126, 30,
    palette.elevated
)

addButton.TextColor3 = palette.white

outline(addButton, palette.line)

local list = new("ScrollingFrame", clickPage, {
    Position = UDim2.fromOffset(0, 44),
    Size = UDim2.fromOffset(470, 162),

    BackgroundTransparency = 1,
    BorderSizePixel = 0,

    ScrollBarThickness = 2,
    ScrollBarImageColor3 = palette.dim,

    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    CanvasSize = UDim2.new(),

    ScrollingDirection = Enum.ScrollingDirection.Y
})

new("UIListLayout", list, {
    SortOrder = Enum.SortOrder.LayoutOrder
})

line(clickPage, 39, 0, 470)
line(clickPage, 210, 0, 470)

local emptyTitle = text(
    clickPage,
    "Пока нет кнопок",
    0, 90,
    470, 25,
    14,
    palette.silver,
    medium
)

emptyTitle.TextXAlignment = Enum.TextXAlignment.Center

local emptyHint = text(
    clickPage,
    "Нажмите «Добавить» и выберите кнопку на экране.",
    0, 117,
    470, 24,
    12,
    palette.muted
)

emptyHint.TextXAlignment = Enum.TextXAlignment.Center

local modeButton = button(
    clickPage,
    "Параллельно",
    0, 215,
    220, 33
)

modeButton.TextXAlignment = Enum.TextXAlignment.Left
modeButton.TextColor3 = palette.silver

local clearButton = button(
    clickPage,
    "Очистить список",
    305, 215,
    165, 33
)

clearButton.TextXAlignment = Enum.TextXAlignment.Right
clearButton.TextColor3 = palette.muted

hover(clearButton)

local startButton = button(
    clickPage,
    "Запустить",
    0, 254,
    470, 44,
    palette.white
)

startButton.TextColor3 = palette.black
startButton.TextSize = 14
startButton.Font = medium

local startBorder = outline(
    startButton,
    palette.white
)

local function setRunning(value)
    if value then
        if #targets == 0 then
            message("Сначала добавьте кнопку")
            return
        end

        local enabled = false

        for _, target in ipairs(targets) do
            if target.enabled then
                enabled = true
                break
            end
        end

        if not enabled then
            message("Все кнопки отключены")
            return
        end

        if limit > 0 and total >= limit then
            message("Достигнут лимит нажатий")
            return
        end

        local now = os.clock()

        for _, target in ipairs(targets) do
            target.nextClick = now
            target.nextSearch = 0
        end

        sequence = 1
        cursor = 1
        nextSequence = now
    end

    running = value
    messageUntil = 0

    floatingState.Visible = value

    startButton.Text = value
        and "Остановить"
        or "Запустить"

    tween(startButton, 0.17, {
        BackgroundColor3 = value
            and palette.elevated
            or palette.white,

        TextColor3 = value
            and palette.white
            or palette.black
    })

    tween(startBorder, 0.17, {
        Color = value
            and palette.dim
            or palette.white
    })

    indicator.BackgroundColor3 = value
        and palette.white
        or palette.dim

    statusLabel.Text = value
        and "Работает"
        or "Остановлен"
end

startButton.Activated:Connect(function()
    setRunning(not running)
end)

local function updateList()
    local count = #targets

    emptyTitle.Visible = count == 0
    emptyHint.Visible = count == 0

    countLabel.Text = count > 0
        and ("Выбранные кнопки  /  " .. count)
        or "Выбранные кнопки"

    for index, target in ipairs(targets) do
        target.row.LayoutOrder = index

        target.index.Text = string.format(
            "%02d",
            index
        )
    end
end

local function removeTarget(target)
    local index = table.find(targets, target)

    if not index then
        return
    end

    target.row:Destroy()

    table.remove(targets, index)

    cursor = 1
    sequence = 1

    if #targets == 0 then
        setRunning(false)
    end

    updateList()
end

local function makeRow(target)
    local row = frame(
        list,
        0, 0,
        464, 54,
        palette.background
    )

    row.BackgroundTransparency = 1

    target.row = row

    target.index = text(
        row,
        "01",
        0, 0,
        32, 53,
        13,
        palette.dim,
        mono
    )

    target.title = text(
        row,
        target.name,
        36, 5,
        229, 23,
        13,
        palette.white,
        medium
    )

    target.info = text(
        row,
        "Готова",
        36, 27,
        229, 18,
        11,
        palette.muted
    )

    local delayBox = field(
        row,
        target.delay,
        275, 12,
        65, 29
    )

    target.field = delayBox

    text(
        row,
        "с",
        346, 12,
        16, 29,
        12,
        palette.muted
    )

    target.toggle = switch(
        row,
        377, 17,
        true,

        function(value)
            target.enabled = value

            target.nextClick = os.clock()

            target.title.TextColor3 = value
                and palette.white
                or palette.dim

            target.info.Text = value
                and "Готова"
                or "Отключено"
        end
    )

    local remove = button(
        row,
        "×",
        430, 10,
        30, 33
    )

    remove.TextSize = 19
    remove.TextColor3 = palette.dim

    hover(remove, palette.dim)

    remove.Activated:Connect(function()
        removeTarget(target)
    end)

    delayBox.FocusLost:Connect(function()
        target.delay = number(
            delayBox.Text,
            target.delay,
            0.01,
            3600
        )

        target.nextClick = os.clock() + target.delay

        delayBox.Text = tostring(target.delay)
    end)

    line(row, 53, 0, 464)
end

-- Поиск по пути вместо перебора всего PlayerGui

local function getPath(object)
    local path = {}

    while object and object ~= playerGui do
        table.insert(path, 1, {
            name = object.Name,
            class = object.ClassName
        })

        object = object.Parent
    end

    return path
end

local function resolve(path)
    local current = playerGui

    for _, part in ipairs(path) do
        current = current:FindFirstChild(part.name)

        if not current or current.ClassName ~= part.class then
            return nil
        end
    end

    if current:IsA("GuiButton")
        and not current:IsDescendantOf(screen) then

        return current
    end

    return nil
end

local function visible(object)
    if not object or not object.Parent then
        return false
    end

    if not object:IsDescendantOf(playerGui) then
        return false
    end

    local size = object.AbsoluteSize

    if size.X < 2 or size.Y < 2 then
        return false
    end

    local current = object

    while current and current ~= playerGui do
        if current:IsA("GuiObject") then
            if not current.Visible then
                return false
            end

        elseif current:IsA("ScreenGui") then
            if not current.Enabled then
                return false
            end
        end

        current = current.Parent
    end

    return true
end

local function findTarget(target, now)
    local object = target.object

    if object
        and object.Parent
        and object:IsDescendantOf(playerGui) then

        return visible(object) and object or nil
    end

    if now < target.nextSearch then
        return nil
    end

    target.nextSearch = now + (
        lowPower and 1.5 or 0.75
    )

    target.object = resolve(target.path)

    if visible(target.object) then
        return target.object
    end

    return nil
end

local function addTarget(object)
    if #targets >= config.maxTargets then
        message("Достигнут лимит кнопок")
        return
    end

    for _, target in ipairs(targets) do
        if target.object == object then
            message("Кнопка уже добавлена")
            return
        end
    end

    local name = object.Name

    if object:IsA("TextButton") and object.Text ~= "" then
        name = object.ContentText
    end

    local target = {
        object = object,
        path = getPath(object),

        name = name,
        delay = config.defaultDelay,

        enabled = true,
        waiting = false,

        clicks = 0,
        nextClick = os.clock(),
        nextSearch = 0
    }

    targets[#targets + 1] = target

    makeRow(target)
    updateList()

    message("Кнопка добавлена", 1.5)
end

-- Выбор объекта на экране

local selectionLayer = button(
    screen,
    "",
    0, 0,
    1, 1
)

selectionLayer.Size = UDim2.fromScale(1, 1)
selectionLayer.Visible = false
selectionLayer.Active = true
selectionLayer.ZIndex = 20

local highlight = frame(
    screen,
    0, 0,
    0, 0,
    palette.white
)

highlight.Visible = false
highlight.BackgroundTransparency = 0.93
highlight.ZIndex = 21

round(highlight, 4)
outline(highlight, palette.white)

local selectionBar = frame(
    screen,
    0, 0,
    300, 42,
    palette.black
)

selectionBar.AnchorPoint = Vector2.new(0.5, 0)
selectionBar.Position = UDim2.new(0.5, 0, 0, 15)
selectionBar.Visible = false
selectionBar.ZIndex = 22

round(selectionBar, 7)
outline(selectionBar, palette.border)

text(
    selectionBar,
    "Выберите кнопку",
    15, 0,
    185, 42,
    13,
    palette.white,
    medium
)

local cancelButton = button(
    selectionBar,
    "Отмена",
    210, 4,
    78, 34
)

cancelButton.TextColor3 = palette.muted

hover(cancelButton)

local function cancelSelection()
    selecting = false

    selectionLayer.Visible = false
    selectionBar.Visible = false
    highlight.Visible = false

    window.Visible = not minimized
    floating.Visible = minimized
end

local function beginSelection()
    if #targets >= config.maxTargets then
        message("Лимит: " .. config.maxTargets)
        return
    end

    if running then
        setRunning(false)
    end

    selecting = true

    window.Visible = false
    floating.Visible = false

    selectionLayer.Visible = true
    selectionBar.Visible = true
end

local function buttonAt(x, y)
    local objects = playerGui:GetGuiObjectsAtPosition(x, y)

    for _, object in ipairs(objects) do
        if not object:IsDescendantOf(screen) then
            local current = object

            while current and current ~= playerGui do
                if current:IsA("GuiButton")
                    and visible(current) then

                    return current
                end

                current = current.Parent
            end
        end
    end

    return nil
end

local function center(object)
    local position = object.AbsolutePosition
    local size = object.AbsoluteSize

    local x = position.X + size.X / 2
    local y = position.Y + size.Y / 2

    local root = object:FindFirstAncestorOfClass("ScreenGui")

    if root and not root.IgnoreGuiInset then
        local inset = GuiService:GetGuiInset()

        x += inset.X
        y += inset.Y
    end

    return math.round(x), math.round(y)
end

selectionLayer.Activated:Connect(function(input)
    if not selecting then
        return
    end

    local position

    if input and input.UserInputType == Enum.UserInputType.Touch then
        position = input.Position
    else
        position = Input:GetMouseLocation()
    end

    local object = buttonAt(position.X, position.Y)

    if object then
        cancelSelection()
        addTarget(object)
    end
end)

local lastSelectionUpdate = 0

listen(Input.InputChanged, function(input)
    if not selecting or lowPower then
        return
    end

    if input.UserInputType ~= Enum.UserInputType.MouseMovement
        and input.UserInputType ~= Enum.UserInputType.Touch then

        return
    end

    local now = os.clock()

    if now - lastSelectionUpdate < 0.035 then
        return
    end

    lastSelectionUpdate = now

    local position = input.Position
    local object = buttonAt(position.X, position.Y)

    if not object then
        highlight.Visible = false
        return
    end

    local x, y = center(object)
    local size = object.AbsoluteSize

    highlight.Position = UDim2.fromOffset(
        x - size.X / 2,
        y - size.Y / 2
    )

    highlight.Size = UDim2.fromOffset(size.X, size.Y)
    highlight.Visible = true
end)

addButton.Activated:Connect(beginSelection)
cancelButton.Activated:Connect(cancelSelection)

local clearUntil = 0

clearButton.Activated:Connect(function()
    if #targets == 0 then
        return
    end

    local now = os.clock()

    if now > clearUntil then
        clearUntil = now + 2.5

        clearButton.Text = "Подтвердить"

        task.delay(2.6, function()
            if alive and os.clock() > clearUntil then
                clearButton.Text = "Очистить список"
            end
        end)

        return
    end

    setRunning(false)

    for _, target in ipairs(targets) do
        target.row:Destroy()
    end

    table.clear(targets)

    clearUntil = 0

    clearButton.Text = "Очистить список"

    updateList()
end)

modeButton.Activated:Connect(function()
    sequential = not sequential

    sequence = 1
    nextSequence = os.clock()

    modeButton.Text = sequential
        and "По очереди"
        or "Параллельно"
end)

-- Настройки интерфейса и производительности

local performance = pages[2]
local settings = pages[3]

local function option(parent, y, title, description, initial, callback)
    text(
        parent,
        title,
        0, y,
        386, 24,
        13,
        palette.white,
        medium
    )

    text(
        parent,
        description,
        0, y + 22,
        390, 20,
        11,
        palette.muted
    )

    local control = switch(
        parent,
        431, y + 11,
        initial,
        callback
    )

    line(parent, y + 49, 0, 470)

    return control
end

local function backup(object, property, value)
    local properties = graphicBackup[object]

    if not properties then
        properties = {}
        graphicBackup[object] = properties
    end

    if properties[property] == nil then
        local ok, original = pcall(function()
            return object[property]
        end)

        if not ok then
            return
        end

        properties[property] = original
    end

    pcall(function()
        object[property] = value
    end)
end

local function restoreGraphics()
    for object, properties in pairs(graphicBackup) do
        if object.Parent then
            for property, value in pairs(properties) do
                pcall(function()
                    object[property] = value
                end)
            end
        end
    end

    table.clear(graphicBackup)
end

local function reduceGraphics()
    backup(Lighting, "GlobalShadows", false)

    local function disableEffects(parent)
        if not parent then
            return
        end

        for _, object in ipairs(parent:GetChildren()) do
            if object:IsA("PostEffect") then
                backup(object, "Enabled", false)
            end
        end
    end

    disableEffects(Lighting)
    disableEffects(workspace.CurrentCamera)
end

local largeFPS = text(
    performance,
    "-- FPS",
    0, 0,
    180, 39,
    26,
    palette.white,
    mono
)

local memory = text(
    performance,
    "-- MB",
    200, 0,
    270, 39,
    14,
    palette.muted,
    mono
)

memory.TextXAlignment = Enum.TextXAlignment.Right

line(performance, 47, 0, 470)

local graphicsToggle = option(
    performance,
    58,
    "Упростить графику",
    "Отключает тени и эффекты постобработки.",
    false,

    function(value)
        if value then
            reduceGraphics()
        else
            restoreGraphics()
        end
    end
)

local animationToggle
local lowPowerToggle

animationToggle = option(
    performance,
    118,
    "Анимации",
    "Плавные переходы между элементами меню.",
    config.animations,

    function(value)
        if lowPower and value then
            animationToggle.set(false, true)

            message("Отключите экономный режим")

            return
        end

        config.animations = value
    end
)

lowPowerToggle = option(
    performance,
    178,
    "Экономный режим",
    "Реже обновляет интерфейс и отключает анимации.",
    false,

    function(value)
        lowPower = value

        if value then
            config.animations = false

            animationToggle.set(false, true)

            graphicsToggle.set(true, true)
            reduceGraphics()
        end
    end
)

local restoreButton = button(
    performance,
    "Восстановить настройки",
    0, 251,
    470, 43,
    palette.elevated
)

restoreButton.TextColor3 = palette.white

outline(restoreButton, palette.line)

restoreButton.Activated:Connect(function()
    lowPower = false
    config.animations = true

    graphicsToggle.set(false, true)
    animationToggle.set(true, true)
    lowPowerToggle.set(false, true)

    restoreGraphics()

    message("Настройки восстановлены")
end)

-- Общие настройки

local function settingField(y, title, hint, value)
    text(
        settings,
        title,
        0, y,
        330, 24,
        13,
        palette.white,
        medium
    )

    text(
        settings,
        hint,
        0, y + 22,
        330, 20,
        11,
        palette.muted
    )

    line(settings, y + 50, 0, 470)

    return field(
        settings,
        value,
        369, y + 6,
        100, 32
    )
end

local defaultField = settingField(
    0,
    "Задержка по умолчанию",
    "Применяется к новым кнопкам. В секундах.",
    config.defaultDelay
)

local limitField = settingField(
    61,
    "Лимит нажатий",
    "Оставьте 0 для работы без ограничения.",
    0
)

defaultField.FocusLost:Connect(function()
    config.defaultDelay = number(
        defaultField.Text,
        config.defaultDelay,
        0.01,
        3600
    )

    defaultField.Text = tostring(config.defaultDelay)
end)

limitField.FocusLost:Connect(function()
    limit = math.floor(
        number(limitField.Text, limit, 0, 100000000)
    )

    limitField.Text = tostring(limit)

    if limit > 0 and total >= limit then
        setRunning(false)
        message("Достигнут лимит")
    end
end)

local applyDelay = button(
    settings,
    "Применить задержку ко всем кнопкам",
    0, 125,
    470, 35,
    palette.elevated
)

local resetStats = button(
    settings,
    "Сбросить статистику",
    0, 169,
    470, 35,
    palette.elevated
)

local unloadButton = button(
    settings,
    "Завершить работу",
    0, 254,
    470, 40,
    palette.surface
)

outline(unloadButton, palette.border)

local keyHint = text(
    settings,
    "F6 — запуск     F8 — стоп     RightShift — меню",
    0, 212,
    470, 29,
    11,
    palette.muted
)

keyHint.TextXAlignment = Enum.TextXAlignment.Center

applyDelay.Activated:Connect(function()
    config.defaultDelay = number(
        defaultField.Text,
        config.defaultDelay,
        0.01,
        3600
    )

    defaultField.Text = tostring(config.defaultDelay)

    for _, target in ipairs(targets) do
        target.delay = config.defaultDelay

        target.field.Text = tostring(target.delay)
        target.nextClick = os.clock() + target.delay
    end

    message("Задержка применена")
end)

local lastTotal = 0
local cpsTime = os.clock()

resetStats.Activated:Connect(function()
    total = 0
    errors = 0
    cps = 0

    lastTotal = 0
    cpsTime = os.clock()

    for _, target in ipairs(targets) do
        target.clicks = 0
    end

    counterLabel.Text = "0"
    cpsLabel.Text = "0 CPS"

    message("Статистика сброшена")
end)

-- Отправка нажатий

local inputUnavailable = false

local function click(object)
    local action = object:FindFirstChild("NexoraAction")

    if action and action:IsA("BindableEvent") then
        local ok = pcall(function()
            action:Fire()
        end)

        return ok, false
    end

    if inputUnavailable or not vim then
        return false, true
    end

    local x, y = center(object)

    local camera = workspace.CurrentCamera

    if not camera then
        return false, false
    end

    local viewport = camera.ViewportSize

    if x < 0 or y < 0
        or x >= viewport.X
        or y >= viewport.Y then

        return false, false
    end

    local hit = false

    for _, item in ipairs(
        playerGui:GetGuiObjectsAtPosition(x, y)
    ) do
        if item:IsDescendantOf(screen) then
            if item == window
                or item:IsDescendantOf(window)
                or item == floating
                or item:IsDescendantOf(floating) then

                return false, false
            end

        elseif item == object
            or item:IsDescendantOf(object) then

            hit = true
            break

        elseif item:IsA("GuiButton") and item.Active then
            return false, false
        end
    end

    if not hit then
        return false, false
    end

    local ok = pcall(function()
        vim:SendMouseButtonEvent(
            x, y, 0, true, game, 1
        )

        vim:SendMouseButtonEvent(
            x, y, 0, false, game, 1
        )
    end)

    if not ok then
        inputUnavailable = true
    end

    return ok, not ok
end

local function processTarget(target, now)
    if not target.enabled then
        return
    end

    local object = findTarget(target, now)

    if not object then
        target.waiting = true
        target.nextClick = now + 0.5

        return
    end

    local success, unavailable = click(object)

    if success then
        total += 1

        target.clicks += 1
        target.waiting = false

        target.nextClick = now + target.delay
    else
        errors += 1

        target.waiting = true
        target.nextClick = now + 0.5

        if unavailable then
            setRunning(false)
            message("Ввод недоступен", 5)
        end
    end

    if limit > 0 and total >= limit then
        setRunning(false)
        message("Достигнут лимит")
    end
end

local function schedule(now)
    local count = #targets

    if count == 0 then
        return
    end

    if sequential then
        if now < nextSequence then
            return
        end

        for _ = 1, count do
            if sequence > count then
                sequence = 1
            end

            local target = targets[sequence]

            sequence += 1

            if target and target.enabled
                and now >= target.nextClick then

                processTarget(target, now)

                nextSequence = now + target.delay

                return
            end
        end

        nextSequence = now + 0.05

        return
    end

    local budget = lowPower and 2 or 4
    local checked = 0
    local processed = 0

    while checked < count
        and processed < budget
        and running do

        if cursor > count then
            cursor = 1
        end

        local target = targets[cursor]

        cursor += 1
        checked += 1

        if target
            and target.enabled
            and now >= target.nextClick then

            processTarget(target, now)

            processed += 1
        end
    end
end

-- Статистика не обновляется после каждого нажатия.

local lastUpdate = 0
local elapsed = 0
local frames = 0

local function updateInterface(now)
    if not window.Visible or minimized or selecting then
        return
    end

    setText(counterLabel, tostring(total))

    setText(
        cpsLabel,
        string.format("%.1f CPS", cps)
    )

    setText(fpsLabel, tostring(fps) .. " FPS")

    if now >= messageUntil then
        setText(
            statusLabel,
            running and "Работает" or "Остановлен"
        )
    end

    if currentPage == 1 then
        for _, target in ipairs(targets) do
            local description

            if not target.enabled then
                description = "Отключено"

            elseif running and target.waiting then
                description = "Ожидание кнопки"

            elseif target.clicks > 0 then
                description = "Нажатий: " .. target.clicks

            else
                description = "Готова"
            end

            setText(target.info, description)
        end

    elseif currentPage == 2 then
        setText(largeFPS, tostring(fps) .. " FPS")

        local ok, usage = pcall(function()
            return Stats:GetTotalMemoryUsageMb()
        end)

        if ok then
            setText(
                memory,
                string.format(
                    "%.0f MB / память клиента",
                    usage
                )
            )
        end
    end
end

listen(RunService.Heartbeat, function(dt)
    if not alive or not ready then
        return
    end

    local now = os.clock()

    if running and not selecting then
        schedule(now)
    end

    frames += 1
    elapsed += dt

    if elapsed >= 1 then
        fps = math.floor(frames / elapsed + 0.5)

        frames = 0
        elapsed = 0
    end

    if now - cpsTime >= 1 then
        cps = math.max(
            0,
            (total - lastTotal) / (now - cpsTime)
        )

        lastTotal = total
        cpsTime = now
    end

    local interval = lowPower and 1.25 or 0.35

    if now - lastUpdate >= interval then
        lastUpdate = now

        updateInterface(now)
    end
end)

-- Горячие клавиши

listen(Input.InputBegan, function(input, processed)
    if not ready then
        return
    end

    local key = input.KeyCode

    if key == Enum.KeyCode.F8 then
        if selecting then
            cancelSelection()
        end

        setRunning(false)

        return
    end

    if selecting and key == Enum.KeyCode.Escape then
        cancelSelection()

        return
    end

    if processed or Input:GetFocusedTextBox() then
        return
    end

    if key == Enum.KeyCode.F6 and not selecting then
        setRunning(not running)

    elseif key == Enum.KeyCode.RightShift
        and not selecting then

        showWindow(minimized)
    end
end)

close.Activated:Connect(function()
    setRunning(false)
    showWindow(false)
end)

-- Освобождение ресурсов

local function unload()
    if not alive then
        return
    end

    alive = false
    running = false
    selecting = false

    windowRevision += 1

    for _, connection in ipairs(connections) do
        connection:Disconnect()
    end

    if cameraConnection then
        cameraConnection:Disconnect()
    end

    for _, animation in pairs(activeTweens) do
        animation:Cancel()
    end

    table.clear(activeTweens)
    table.clear(connections)
    table.clear(targets)
    table.clear(logoObjects)

    restoreGraphics()

    if screen.Parent then
        screen:Destroy()
    end
end

listen(shutdown.Event, unload)

unloadButton.Activated:Connect(unload)

screen.Destroying:Connect(function()
    if alive then
        unload()
    end
end)

-- Загрузка оригинального логотипа

local logoFinished = false

task.spawn(function()
    local ok, asset = pcall(fetchLogo)

    if not alive then
        return
    end

    if ok and asset then
        logoAsset = asset

        for _, image in ipairs(logoObjects) do
            if image.Parent then
                image.Image = asset
                image.Visible = true
            end
        end

        floating.Size = UDim2.fromOffset(46, 46)
        floating.Text = ""

        brand.Position = UDim2.fromOffset(90, 20)
        version.Position = UDim2.fromOffset(91, 45)

    else
        -- Не подменяем логотип случайной буквой.
        -- Если фотография недоступна, оставляем название.

        brand.Position = UDim2.fromOffset(22, 20)
        version.Position = UDim2.fromOffset(23, 45)
    end

    logoFinished = true
end)

-- Вступительная анимация

local function intro()
    if not config.intro then
        ready = true
        showWindow(true)

        return
    end

    local backdrop = frame(
        screen,
        0, 0,
        1, 1,
        palette.black
    )

    backdrop.Size = UDim2.fromScale(1, 1)
    backdrop.BackgroundTransparency = 1
    backdrop.ZIndex = 50
    backdrop.Active = true

    local holder = frame(
        backdrop,
        0, 0,
        260, 245,
        palette.black
    )

    holder.AnchorPoint = Vector2.new(0.5, 0.5)
    holder.Position = UDim2.fromScale(0.5, 0.5)
    holder.BackgroundTransparency = 1

    local introLogo = logo(
        holder,
        30, 0,
        200
    )

    introLogo.ImageTransparency = 1

    local introName = text(
        holder,
        "N E X O R A",
        0, 207,
        260, 30,
        19,
        palette.white,
        medium
    )

    introName.TextXAlignment =
        Enum.TextXAlignment.Center

    introName.TextTransparency = 1

    local introScale = new("UIScale", holder, {
        Scale = 0.94
    })

    tween(backdrop, 0.28, {
        BackgroundTransparency = 0
    })

    local timeout = os.clock() + 1.8

    while alive
        and not logoFinished
        and os.clock() < timeout do

        task.wait(0.05)
    end

    if not alive then
        return
    end

    if not logoAsset then
        introName.Position = UDim2.fromOffset(0, 105)
    end

    tween(introScale, 0.85, {
        Scale = 1
    })

    tween(introLogo, 0.75, {
        ImageTransparency = 0
    })

    task.wait(0.35)

    if not alive then
        return
    end

    tween(introName, 0.55, {
        TextTransparency = 0
    })

    task.wait(0.85)

    if not alive then
        return
    end

    tween(introLogo, 0.35, {
        ImageTransparency = 1
    })

    tween(introName, 0.3, {
        TextTransparency = 1
    })

    task.wait(0.25)

    if not alive then
        return
    end

    ready = true

    window.Visible = true
    scale.Scale = normalScale * 0.975

    tween(scale, 0.32, {
        Scale = normalScale
    })

    tween(backdrop, 0.38, {
        BackgroundTransparency = 1
    })

    task.wait(0.4)

    if alive then
        backdrop:Destroy()
    end
end

updateList()

task.spawn(intro)