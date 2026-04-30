local ID = "CrewHealthDisplayLua"
local ModVersion = "1.0.0"

local PanelWidth = 260
local Margin = 18
local Padding = 10
local HeaderHeight = 20
local RowHeight = 24
local BarHeight = 7
local CompactRowHeight = 18
local DetailedRowHeight = 32
local DefaultMaxRows = 18
local DefaultDisplayScale = 1.25
local DefaultPositionX = 1.0
local DefaultPositionY = 0.0
local DefaultDisplayMode = "normal"
local DefaultSortMode = "crew"
local DefaultShowInjuredOnly = false
local DefaultPanelOpacity = 174
local MinDisplayScale = 0.85
local MaxDisplayScale = 1.75
local DisplayScaleStep = 0.05
local MinRows = 3
local MaxRows = 24
local MinPanelOpacity = 80
local MaxPanelOpacity = 230
local ConfigPath = nil

if SaveUtil ~= nil and SaveUtil.DefaultSaveFolder ~= nil then
    ConfigPath = SaveUtil.DefaultSaveFolder .. "/CrewHealthDisplayLua.json"
end

local displayScale = DefaultDisplayScale
local positionX = DefaultPositionX
local positionY = DefaultPositionY
local displayMode = DefaultDisplayMode
local sortMode = DefaultSortMode
local showInjuredOnly = DefaultShowInjuredOnly
local maxRows = DefaultMaxRows
local panelOpacity = DefaultPanelOpacity

local panelRoot = nil
local settingsBox = nil
local rebuildTimer = 0.0
local lastSignature = ""
local loggedFirstDraw = false
local updateFailed = false
local updateFailureLogged = false

local function clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

local function scaleInt(value, scale)
    return math.max(1, math.floor(value * scale + 0.5))
end

local function clampAndSnapScale(value)
    local clamped = clamp(value, MinDisplayScale, MaxDisplayScale)
    return math.floor((clamped / DisplayScaleStep) + 0.5) * DisplayScaleStep
end

local function normalizeMode(value, fallback, allowed)
    local mode = string.lower(tostring(value or fallback))
    for _, allowedMode in ipairs(allowed) do
        if mode == allowedMode then return mode end
    end
    return fallback
end

local function parseBool(value, fallback)
    if type(value) == "boolean" then return value end
    local text = string.lower(tostring(value or ""))
    if text == "true" or text == "1" or text == "yes" or text == "on" then return true end
    if text == "false" or text == "0" or text == "no" or text == "off" then return false end
    return fallback
end

local function getOptionalBool(getter)
    local ok, value = pcall(getter)
    return ok and value == true
end

local function cycleOption(current, options)
    for index, option in ipairs(options) do
        if current == option then
            return options[(index % #options) + 1]
        end
    end
    return options[1]
end

local function getFont(scale)
    if scale >= 1.15 then
        return GUI.Style.Fonts[Identifier("SubHeadingFont")]
    end
    return GUI.Style.Fonts[Identifier("SmallFont")]
end

local function measureText(text, scale)
    return getFont(scale).MeasureString(text)
end

local function truncateToWidth(text, maxWidth, scale)
    if text == nil or text == "" then return "" end
    if measureText(text, scale).X <= maxWidth then return text end

    local suffix = "..."
    for length = string.len(text) - 1, 1, -1 do
        local candidate = string.sub(text, 1, length) .. suffix
        if measureText(candidate, scale).X <= maxWidth then
            return candidate
        end
    end
    return suffix
end

local function getHealthColor(ratio, isDead)
    if isDead then return Color.Gray end
    if ratio <= 0.25 then return Color(245, 160, 64) end
    if ratio <= 0.55 then return Color(235, 210, 82) end
    return Color(95, 210, 126)
end

local function shouldDrawCharacter(character)
    if character == nil then return false end
    if not character.Enabled then return false end
    if character.Removed then return false end
    if Character.Controlled ~= nil and character.TeamID ~= Character.Controlled.TeamID then return false end
    if not character.IsHuman then return false end
    if character.Info == nil then return false end
    if character.CharacterHealth == nil then return false end
    if character.MaxHealth <= 0.0 then return false end
    return true
end

local function getHealthSnapshot(character)
    local maxHealth = math.max(character.MaxHealth, 1.0)
    local rawHealth = character.Health or 0.0
    local health = clamp(rawHealth, 0.0, maxHealth)
    local healthRatio = clamp(health / maxHealth, 0.0, 1.0)
    local minVitality = math.min(character.CharacterHealth.MinVitality, -1.0)
    local downedRatio = clamp((rawHealth - minVitality) / -minVitality, 0.0, 1.0)
    local isDowned = (not character.IsDead) and rawHealth <= 0.0
    local isInjured = character.IsDead or isDowned or healthRatio < 0.995
    return {
        MaxHealth = maxHealth,
        RawHealth = rawHealth,
        Health = health,
        HealthRatio = healthRatio,
        DownedRatio = downedRatio,
        IsDowned = isDowned,
        IsInjured = isInjured
    }
end

local function getCharacterName(character)
    local name = ""
    if character.Info ~= nil and character.Info.DisplayName ~= nil then
        name = tostring(character.Info.DisplayName)
    end
    if name == "" or name == "nil" then
        name = tostring(character.Name or "")
    end
    return name
end

local function getDrawableCharacters()
    local candidates = {}
    local order = 0
    for character in Character.CharacterList do
        if shouldDrawCharacter(character) then
            local snapshot = getHealthSnapshot(character)
            if not showInjuredOnly or snapshot.IsInjured then
                order = order + 1
                table.insert(candidates, {
                    Character = character,
                    Snapshot = snapshot,
                    Order = order
                })
            end
        end
    end

    if sortMode == "lowest" then
        table.sort(candidates, function(a, b)
            if a.Character.IsDead ~= b.Character.IsDead then return a.Character.IsDead end
            if a.Snapshot.IsDowned ~= b.Snapshot.IsDowned then return a.Snapshot.IsDowned end
            if a.Snapshot.HealthRatio ~= b.Snapshot.HealthRatio then return a.Snapshot.HealthRatio < b.Snapshot.HealthRatio end
            return a.Order < b.Order
        end)
    elseif sortMode == "name" then
        table.sort(candidates, function(a, b)
            local left = string.lower(getCharacterName(a.Character))
            local right = string.lower(getCharacterName(b.Character))
            if left ~= right then return left < right end
            return a.Order < b.Order
        end)
    elseif sortMode == "controlled" then
        table.sort(candidates, function(a, b)
            if a.Character == Character.Controlled then return true end
            if b.Character == Character.Controlled then return false end
            return a.Order < b.Order
        end)
    end

    local result = {}
    for _, entry in ipairs(candidates) do
        table.insert(result, entry.Character)
        if #result >= maxRows then break end
    end
    return result
end

local function getPanelPosition(panelWidth, panelHeight, margin)
    local screenWidth = math.max(1, GameMain.GraphicsWidth)
    local screenHeight = math.max(1, GameMain.GraphicsHeight)
    local minX = math.max(0, margin)
    local minY = math.max(0, margin)
    local maxX = math.max(minX, screenWidth - panelWidth - margin)
    local maxY = math.max(minY, screenHeight - panelHeight - margin)
    local x = math.floor(minX + (maxX - minX) * positionX + 0.5)
    local y = math.floor(minY + (maxY - minY) * positionY + 0.5)
    return Point(clamp(x, minX, maxX), clamp(y, minY, maxY))
end

local function removePanel()
    if panelRoot ~= nil then
        GUI.RemoveFromUpdateList(panelRoot, true)
        panelRoot.RectTransform.Parent = nil
        panelRoot = nil
    end
end

local function saveConfig()
    if ConfigPath == nil or File == nil or json == nil then return end

    local ok, err = pcall(function()
        local data = {
            DisplayScale = displayScale,
            PositionX = positionX,
            PositionY = positionY,
            DisplayMode = displayMode,
            SortMode = sortMode,
            ShowInjuredOnly = showInjuredOnly,
            MaxRows = maxRows,
            PanelOpacity = panelOpacity
        }
        File.Write(ConfigPath, json.serialize(data))
    end)
    if not ok then
        print("[CrewHealthDisplay] Failed to save config. " .. tostring(err))
    end
end

local function loadConfig()
    if ConfigPath == nil or File == nil or json == nil then
        print("[CrewHealthDisplay] Config persistence unavailable; using defaults.")
        return
    end

    local ok, err = pcall(function()
        if not File.Exists(ConfigPath) then return end
        local data = json.parse(File.Read(ConfigPath))
        if data == nil then return end
        if data.DisplayScale ~= nil then displayScale = clampAndSnapScale(tonumber(data.DisplayScale) or DefaultDisplayScale) end
        if data.PositionX ~= nil then positionX = clamp(tonumber(data.PositionX) or DefaultPositionX, 0.0, 1.0) end
        if data.PositionY ~= nil then positionY = clamp(tonumber(data.PositionY) or DefaultPositionY, 0.0, 1.0) end
        if data.DisplayMode ~= nil then displayMode = normalizeMode(data.DisplayMode, DefaultDisplayMode, { "compact", "normal", "detailed" }) end
        if data.SortMode ~= nil then sortMode = normalizeMode(data.SortMode, DefaultSortMode, { "crew", "lowest", "name", "controlled" }) end
        if data.ShowInjuredOnly ~= nil then showInjuredOnly = parseBool(data.ShowInjuredOnly, DefaultShowInjuredOnly) end
        if data.MaxRows ~= nil then maxRows = math.floor(clamp(tonumber(data.MaxRows) or DefaultMaxRows, MinRows, MaxRows) + 0.5) end
        if data.PanelOpacity ~= nil then panelOpacity = math.floor(clamp(tonumber(data.PanelOpacity) or DefaultPanelOpacity, MinPanelOpacity, MaxPanelOpacity) + 0.5) end
    end)
    if not ok then
        print("[CrewHealthDisplay] Failed to load config; using defaults. " .. tostring(err))
        displayScale = DefaultDisplayScale
        positionX = DefaultPositionX
        positionY = DefaultPositionY
        displayMode = DefaultDisplayMode
        sortMode = DefaultSortMode
        showInjuredOnly = DefaultShowInjuredOnly
        maxRows = DefaultMaxRows
        panelOpacity = DefaultPanelOpacity
    end
end

local function addText(parent, rect, text, color, scale, alignment)
    local textBlock = GUI.TextBlock(
        GUI.RectTransform(rect.Size, parent.RectTransform, GUI.Anchor.TopLeft),
        text or "",
        nil,
        getFont(scale),
        alignment or GUI.Alignment.CenterLeft,
        false)
    textBlock.RectTransform.AbsoluteOffset = Point(rect.X, rect.Y)
    textBlock.TextColor = color or Color.White
    textBlock.ForceUpperCase = ForceUpperCase.No
    textBlock.CanBeFocused = false
    return textBlock
end

local function addRect(parent, rect, color)
    local frame = GUI.Frame(GUI.RectTransform(rect.Size, parent.RectTransform, GUI.Anchor.TopLeft), nil)
    frame.RectTransform.AbsoluteOffset = Point(rect.X, rect.Y)
    frame.Color = color
    frame.CanBeFocused = false
    return frame
end

local function applySettingsInput(textBox, fallback, minValue, maxValue, snap)
    if textBox == nil then return fallback end
    local value = tonumber(tostring(textBox.Text))
    if value == nil then return fallback end
    value = clamp(value, minValue, maxValue)
    if snap then value = clampAndSnapScale(value) end
    return value
end

local function closeSettingsBox()
    if settingsBox ~= nil and not settingsBox.Closed then
        settingsBox.Close()
    end
    settingsBox = nil
end

local function openSettingsBox()
    if settingsBox ~= nil and not settingsBox.Closed then
        closeSettingsBox()
        return
    end

    settingsBox = GUI.MessageBox(
        "Crew Health Display",
        "",
        { "Apply", "Reset", "Close" },
        Vector2(0.34, 0.58),
        Point(560, 560))

    if settingsBox == nil or settingsBox.Content == nil then return end
    settingsBox.DrawOnTop = true
    settingsBox.Draggable = true

    local root = GUI.LayoutGroup(
        GUI.RectTransform(Vector2(1.0, 0.86), settingsBox.Content.RectTransform),
        false,
        GUI.Anchor.CenterLeft)
    root.Stretch = true
    root.RelativeSpacing = 0.035

    local pendingScale = displayScale
    local pendingMode = displayMode
    local pendingSort = sortMode
    local pendingShowInjuredOnly = showInjuredOnly
    local pendingMaxRows = maxRows
    local pendingOpacity = panelOpacity

    local function setButtonText(button, text)
        if button ~= nil then
            button.Text = text
        end
    end

    local function addSmallButton(parent, width, text, tooltip, onClick)
        local button = GUI.Button(
            GUI.RectTransform(Vector2(width, 0.92), parent.RectTransform),
            text,
            GUI.Alignment.Center,
            "GUIButtonSmall")
        button.ForceUpperCase = ForceUpperCase.No
        button.ToolTip = tooltip or text
        button.OnClicked = function()
            if onClick ~= nil then onClick(button) end
            return true
        end
        return button
    end

    GUI.TextBlock(GUI.RectTransform(Vector2(1.0, 0.16), root.RectTransform), "Size", nil, GUI.Style.Fonts[Identifier("SubHeadingFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No

    local scaleRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.20), root.RectTransform), true, GUI.Anchor.CenterLeft)
    scaleRow.Stretch = true
    scaleRow.RelativeSpacing = 0.04
    GUI.TextBlock(GUI.RectTransform(Vector2(0.30, 1.0), scaleRow.RectTransform), "Scale", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    local scaleValueButton
    addSmallButton(scaleRow, 0.16, "-", "Reduce HUD scale", function()
        pendingScale = clampAndSnapScale(pendingScale - DisplayScaleStep)
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
    end)
    scaleValueButton = addSmallButton(scaleRow, 0.28, string.format("%.2fx", pendingScale), "Current HUD scale", function()
        pendingScale = DefaultDisplayScale
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
    end)
    addSmallButton(scaleRow, 0.16, "+", "Increase HUD scale", function()
        pendingScale = clampAndSnapScale(pendingScale + DisplayScaleStep)
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
    end)

    GUI.TextBlock(GUI.RectTransform(Vector2(1.0, 0.16), root.RectTransform), "Position", nil, GUI.Style.Fonts[Identifier("SubHeadingFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No

    local xRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.20), root.RectTransform), true, GUI.Anchor.CenterLeft)
    xRow.Stretch = true
    xRow.RelativeSpacing = 0.04
    GUI.TextBlock(GUI.RectTransform(Vector2(0.45, 1.0), xRow.RectTransform), "X (0 left, 1 right)", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    local xInput = GUI.TextBox(GUI.RectTransform(Vector2(0.32, 0.92), xRow.RectTransform), string.format("%.3f", positionX), nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.Center, false)

    local yRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.20), root.RectTransform), true, GUI.Anchor.CenterLeft)
    yRow.Stretch = true
    yRow.RelativeSpacing = 0.04
    GUI.TextBlock(GUI.RectTransform(Vector2(0.45, 1.0), yRow.RectTransform), "Y (0 top, 1 bottom)", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    local yInput = GUI.TextBox(GUI.RectTransform(Vector2(0.32, 0.92), yRow.RectTransform), string.format("%.3f", positionY), nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.Center, false)

    local anchorRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.18), root.RectTransform), true, GUI.Anchor.CenterLeft)
    anchorRow.Stretch = true
    anchorRow.RelativeSpacing = 0.035
    GUI.TextBlock(GUI.RectTransform(Vector2(0.22, 1.0), anchorRow.RectTransform), "Anchor", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    addSmallButton(anchorRow, 0.17, "TL", "Top-left corner", function() xInput.Text = "0.000"; yInput.Text = "0.000" end)
    addSmallButton(anchorRow, 0.17, "TR", "Top-right corner", function() xInput.Text = "1.000"; yInput.Text = "0.000" end)
    addSmallButton(anchorRow, 0.17, "BL", "Bottom-left corner", function() xInput.Text = "0.000"; yInput.Text = "1.000" end)
    addSmallButton(anchorRow, 0.17, "BR", "Bottom-right corner", function() xInput.Text = "1.000"; yInput.Text = "1.000" end)

    local opacityRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.18), root.RectTransform), true, GUI.Anchor.CenterLeft)
    opacityRow.Stretch = true
    opacityRow.RelativeSpacing = 0.04
    GUI.TextBlock(GUI.RectTransform(Vector2(0.30, 1.0), opacityRow.RectTransform), "Opacity", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    local opacityValueButton
    addSmallButton(opacityRow, 0.16, "-", "Reduce panel opacity", function()
        pendingOpacity = math.floor(clamp(pendingOpacity - 10, MinPanelOpacity, MaxPanelOpacity) + 0.5)
        setButtonText(opacityValueButton, tostring(pendingOpacity))
    end)
    opacityValueButton = addSmallButton(opacityRow, 0.28, tostring(pendingOpacity), "Current panel opacity", function()
        pendingOpacity = DefaultPanelOpacity
        setButtonText(opacityValueButton, tostring(pendingOpacity))
    end)
    addSmallButton(opacityRow, 0.16, "+", "Increase panel opacity", function()
        pendingOpacity = math.floor(clamp(pendingOpacity + 10, MinPanelOpacity, MaxPanelOpacity) + 0.5)
        setButtonText(opacityValueButton, tostring(pendingOpacity))
    end)

    local behaviorRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.20), root.RectTransform), true, GUI.Anchor.CenterLeft)
    behaviorRow.Stretch = true
    behaviorRow.RelativeSpacing = 0.04
    local modeButton
    GUI.TextBlock(GUI.RectTransform(Vector2(0.22, 1.0), behaviorRow.RectTransform), "Mode", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    modeButton = addSmallButton(behaviorRow, 0.28, pendingMode, "Cycle HUD display mode", function()
        pendingMode = cycleOption(pendingMode, { "compact", "normal", "detailed" })
        setButtonText(modeButton, pendingMode)
    end)
    local sortButton
    GUI.TextBlock(GUI.RectTransform(Vector2(0.17, 1.0), behaviorRow.RectTransform), "Sort", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    sortButton = addSmallButton(behaviorRow, 0.27, pendingSort, "Cycle crew sorting", function()
        pendingSort = cycleOption(pendingSort, { "crew", "lowest", "name", "controlled" })
        setButtonText(sortButton, pendingSort)
    end)

    local filterRow = GUI.LayoutGroup(GUI.RectTransform(Vector2(1.0, 0.20), root.RectTransform), true, GUI.Anchor.CenterLeft)
    filterRow.Stretch = true
    filterRow.RelativeSpacing = 0.04
    local injuredButton
    GUI.TextBlock(GUI.RectTransform(Vector2(0.26, 1.0), filterRow.RectTransform), "Injured", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    injuredButton = addSmallButton(filterRow, 0.20, pendingShowInjuredOnly and "on" or "off", "Toggle injured-only display", function()
        pendingShowInjuredOnly = not pendingShowInjuredOnly
        setButtonText(injuredButton, pendingShowInjuredOnly and "on" or "off")
    end)
    GUI.TextBlock(GUI.RectTransform(Vector2(0.15, 1.0), filterRow.RectTransform), "Rows", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, false).ForceUpperCase = ForceUpperCase.No
    local rowsValueButton
    addSmallButton(filterRow, 0.12, "-", "Show fewer rows", function()
        pendingMaxRows = math.floor(clamp(pendingMaxRows - 1, MinRows, MaxRows) + 0.5)
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
    end)
    rowsValueButton = addSmallButton(filterRow, 0.14, tostring(pendingMaxRows), "Current maximum visible rows", function()
        pendingMaxRows = DefaultMaxRows
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
    end)
    addSmallButton(filterRow, 0.12, "+", "Show more rows", function()
        pendingMaxRows = math.floor(clamp(pendingMaxRows + 1, MinRows, MaxRows) + 0.5)
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
    end)

    local hint = GUI.TextBlock(GUI.RectTransform(Vector2(1.0, 0.18), root.RectTransform), "Use buttons to cycle options. X/Y still accept precise normalized positions.", nil, GUI.Style.Fonts[Identifier("SmallFont")], GUI.Alignment.CenterLeft, true)
    hint.TextColor = Color.LightGray
    hint.ForceUpperCase = ForceUpperCase.No

    settingsBox.Buttons[0].OnClicked = function()
        displayScale = pendingScale
        positionX = applySettingsInput(xInput, positionX, 0.0, 1.0, false)
        positionY = applySettingsInput(yInput, positionY, 0.0, 1.0, false)
        displayMode = pendingMode
        sortMode = pendingSort
        showInjuredOnly = pendingShowInjuredOnly
        maxRows = pendingMaxRows
        panelOpacity = pendingOpacity
        saveConfig()
        lastSignature = ""
        removePanel()
        closeSettingsBox()
        return true
    end

    settingsBox.Buttons[1].OnClicked = function()
        displayScale = DefaultDisplayScale
        positionX = DefaultPositionX
        positionY = DefaultPositionY
        displayMode = DefaultDisplayMode
        sortMode = DefaultSortMode
        showInjuredOnly = DefaultShowInjuredOnly
        maxRows = DefaultMaxRows
        panelOpacity = DefaultPanelOpacity
        saveConfig()
        lastSignature = ""
        removePanel()
        closeSettingsBox()
        return true
    end

    settingsBox.Buttons[2].OnClicked = function()
        closeSettingsBox()
        return true
    end
end

local function buildSignature(characters)
    local parts = {
        tostring(GameMain.GraphicsWidth),
        tostring(GameMain.GraphicsHeight),
        string.format("%.2f", displayScale),
        string.format("%.3f", positionX),
        string.format("%.3f", positionY),
        displayMode,
        sortMode,
        tostring(showInjuredOnly),
        tostring(maxRows),
        tostring(panelOpacity),
        tostring(#characters)
    }

    for _, character in ipairs(characters) do
        local rawHealth = character.Health or 0.0
        table.insert(parts, getCharacterName(character))
        table.insert(parts, tostring(math.floor(rawHealth + 0.5)))
        table.insert(parts, tostring(math.floor((character.MaxHealth or 0.0) + 0.5)))
        table.insert(parts, tostring(character.IsDead))
    end

    return table.concat(parts, "|")
end

local function rebuildPanel(characters)
    removePanel()

    local scale = displayScale
    local panelWidth = scaleInt(PanelWidth + (displayMode == "detailed" and 48 or displayMode == "compact" and -34 or 0), scale)
    local margin = scaleInt(Margin, scale)
    local padding = scaleInt(Padding, scale)
    local headerHeight = scaleInt(HeaderHeight, scale)
    local rowHeight = scaleInt(displayMode == "compact" and CompactRowHeight or displayMode == "detailed" and DetailedRowHeight or RowHeight, scale)
    local barHeight = math.max(4, scaleInt(BarHeight, scale))
    local settingsButtonWidth = scaleInt(38, scale)
    local settingsButtonHeight = scaleInt(17, scale)
    local visibleRows = math.max(#characters, 1)
    local panelHeight = padding * 2 + headerHeight + visibleRows * rowHeight
    local panelPos = getPanelPosition(panelWidth, panelHeight, margin)

    panelRoot = GUI.Frame(GUI.RectTransform(Point(panelWidth, panelHeight), GUI.Canvas.Instance, GUI.Anchor.TopLeft), nil)
    panelRoot.RectTransform.AbsoluteOffset = panelPos
    panelRoot.Color = Color(0, 0, 0, panelOpacity)
    panelRoot.CanBeFocused = false

    local title = "Crew Health"
    if showInjuredOnly then title = title .. " - Injured" end
    addText(panelRoot, Rectangle(padding, padding - scale, panelWidth - padding * 2 - settingsButtonWidth - scaleInt(8, scale), headerHeight), title, Color.White, scale, GUI.Alignment.CenterLeft)

    local settingsButton = GUI.Button(
        GUI.RectTransform(Point(settingsButtonWidth, settingsButtonHeight), panelRoot.RectTransform, GUI.Anchor.TopLeft),
        "SET",
        GUI.Alignment.Center,
        "GUIButtonSmall")
    settingsButton.RectTransform.AbsoluteOffset = Point(panelWidth - padding - settingsButtonWidth, math.max(2, math.floor(padding / 2)))
    settingsButton.ForceUpperCase = ForceUpperCase.No
    settingsButton.ToolTip = "Crew Health Display Settings"
    settingsButton.OnClicked = function()
        openSettingsBox()
        return true
    end

    if #characters <= 0 then
        local count = Character.CharacterList ~= nil and Character.CharacterList.Count or 0
        addText(panelRoot, Rectangle(padding, padding + headerHeight, panelWidth - padding * 2, rowHeight), "No drawable crew (" .. tostring(count) .. " chars)", Color.LightGray, scale, GUI.Alignment.CenterLeft)
        panelRoot.AddToGUIUpdateList(false, 1)
        return
    end

    for index, target in ipairs(characters) do
        local y = padding + headerHeight + (index - 1) * rowHeight
        local rowWidth = panelWidth - padding * 2
        local snapshot = getHealthSnapshot(target)
        local maxHealth = snapshot.MaxHealth
        local health = snapshot.Health
        local healthRatio = snapshot.HealthRatio
        local downedRatio = snapshot.DownedRatio
        local isDowned = snapshot.IsDowned

        if target.IsDead then
            addRect(panelRoot, Rectangle(padding - scaleInt(4, scale), y - 1, rowWidth + scaleInt(8, scale), rowHeight - 1), Color(95, 10, 10, 209))
        elseif isDowned then
            addRect(panelRoot, Rectangle(padding - scaleInt(4, scale), y - 1, rowWidth + scaleInt(8, scale), rowHeight - 1), Color(80, 24, 18, 140))
        end

        local healthText
        if target.IsDead then
            healthText = "DEAD"
        elseif isDowned then
            healthText = "DOWN " .. tostring(math.ceil(downedRatio * 100.0)) .. "%"
        elseif displayMode == "compact" then
            healthText = tostring(math.ceil(health))
        else
            healthText = tostring(math.ceil(health)) .. "/" .. tostring(math.ceil(maxHealth))
        end

        local healthTextSize = measureText(healthText, scale)
        local healthLabelWidth = math.floor(healthTextSize.X + 0.5) + scaleInt(8, scale)
        local nameWidth = rowWidth - healthLabelWidth - scaleInt(8, scale)
        local name = truncateToWidth(getCharacterName(target), nameWidth, scale)
        local textColor = target == Character.Controlled and Color.Cyan or Color.White
        if isDowned then textColor = Color(255, 155, 155) end
        if target.IsDead then textColor = Color.White end
        addText(panelRoot, Rectangle(padding, y, nameWidth, rowHeight), name, textColor, scale, GUI.Alignment.TopLeft)

        local healthColor = getHealthColor(healthRatio, target.IsDead)
        local healthX = padding + rowWidth - math.floor(healthTextSize.X + 0.5)
        if target.IsDead then
            addRect(panelRoot, Rectangle(healthX - scaleInt(4, scale), y, math.floor(healthTextSize.X + 0.5) + scaleInt(8, scale), scaleInt(16, scale)), Color(190, 20, 20))
        end
        addText(panelRoot, Rectangle(healthX, y, math.floor(healthTextSize.X + 0.5) + 2, rowHeight), healthText, target.IsDead and Color.White or isDowned and Color(255, 82, 82) or healthColor, scale, GUI.Alignment.TopLeft)

        local barY = y + scaleInt(17, scale)
        addRect(panelRoot, Rectangle(padding, barY, rowWidth, barHeight), Color(0, 0, 0, 191))
        local fillRatio = isDowned and downedRatio or healthRatio
        local fillWidth = math.floor((rowWidth - 2) * fillRatio)
        if fillWidth > 0 then
            addRect(panelRoot, Rectangle(padding + 1, barY + 1, fillWidth, barHeight - 2), isDowned and Color(230, 45, 45, 230) or healthColor)
        end

        if displayMode == "detailed" then
            local detailText = sortMode .. " sort"
            if target == Character.Controlled then detailText = detailText .. " - controlled" end
            if snapshot.IsInjured and not target.IsDead and not isDowned then detailText = detailText .. " - injured" end
            addText(panelRoot, Rectangle(padding, y + scaleInt(20, scale), rowWidth, scaleInt(12, scale)), detailText, Color.LightGray, math.max(0.85, scale * 0.86), GUI.Alignment.TopLeft)
        end
    end

    panelRoot.AddToGUIUpdateList(false, 1)
end

local function updatePanel(deltaTime)
    local disableHud = getOptionalBool(function() return GUI.DisableHUD end)
    local inputBlockingMenuOpen = getOptionalBool(function() return GUI.InputBlockingMenuOpen end)
    if GameMain == nil or GameMain.GameSession == nil or disableHud or inputBlockingMenuOpen then
        removePanel()
        return
    end

    if Character == nil or Character.CharacterList == nil or Character.CharacterList.Count == 0 then
        removePanel()
        return
    end

    rebuildTimer = rebuildTimer - (deltaTime or 0.0)
    if rebuildTimer > 0.0 and panelRoot ~= nil then
        panelRoot.AddToGUIUpdateList(false, 1)
        return
    end
    rebuildTimer = 0.15

    local characters = getDrawableCharacters()
    local signature = buildSignature(characters)
    if signature ~= lastSignature or panelRoot == nil then
        lastSignature = signature
        rebuildPanel(characters)
    elseif panelRoot ~= nil then
        panelRoot.AddToGUIUpdateList(false, 1)
    end
end

loadConfig()

Hook.Add("think", ID .. ".Update", function(deltaTime)
    if updateFailed then return end

    local ok, err = pcall(updatePanel, deltaTime)
    if not ok then
        updateFailed = true
        if not updateFailureLogged then
            updateFailureLogged = true
            print("[CrewHealthDisplay] HUD update disabled after error. " .. tostring(err))
        end
        removePanel()
    elseif not loggedFirstDraw and panelRoot ~= nil then
        loggedFirstDraw = true
        print("[CrewHealthDisplay] Lua HUD loaded.")
    end
end)

Hook.Add("roundEnd", ID .. ".RoundEnd", function()
    removePanel()
    closeSettingsBox()
    lastSignature = ""
end)

print("[CrewHealthDisplay] Lua script initialized.")
print("[CrewHealthDisplay] Version " .. ModVersion .. ".")
