local ID = "CrewHealthDisplayLua"
local ModVersion = "1.1.0"

local PanelWidth = 286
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
local DefaultHealthTextMode = "auto"
local DefaultShowInjuredOnly = false
local DefaultMarkerMode = "crew"
local DefaultMarkerLabels = "name"
local DefaultHideNearbyMarkers = false
local DefaultMarkerColorMode = "health"
local DefaultMarkerScale = 0.5
local DefaultPanelOpacity = 190
local MinDisplayScale = 0.85
local MaxDisplayScale = 1.75
local DisplayScaleStep = 0.05
local MinRows = 3
local MaxRows = 24
local MinPanelOpacity = 80
local MaxPanelOpacity = 230
local MinMarkerScale = 0.35
local MaxMarkerScale = 1.1
local MarkerScaleStep = 0.05
local MarkerEdgeMargin = 26
local MarkerNearDistance = 150.0
local MarkerBaseWidth = 118
local MarkerBaseHeight = 34
local MarkerIconSize = 22
local MarkerCursorScale = 0.38
local MarkerCursorRotationOffset = math.rad(65.0)
local MarkerCustomArrowRotationOffset = math.pi * 0.5
local MarkerCustomArrowRelativePath = "Content/UI/crew_marker_arrow.png"
local ConfigDirPath = nil
local ConfigPath = nil

if SaveUtil ~= nil and SaveUtil.DefaultSaveFolder ~= nil then
    ConfigPath = SaveUtil.DefaultSaveFolder .. "/CrewHealthDisplayLua.json"
end

if ConfigPath == nil and Game ~= nil and Game.SaveFolder ~= nil then
    ConfigDirPath = Game.SaveFolder .. "/ModConfigs"
    ConfigPath = ConfigDirPath .. "/CrewHealthDisplayLua.json"
    if ToolBox ~= nil and ToolBox.CleanUpPath ~= nil then
        ConfigDirPath = ToolBox.CleanUpPath(ConfigDirPath)
        ConfigPath = ToolBox.CleanUpPath(ConfigPath)
    end
end

local displayScale = DefaultDisplayScale
local positionX = DefaultPositionX
local positionY = DefaultPositionY
local displayMode = DefaultDisplayMode
local sortMode = DefaultSortMode
local healthTextMode = DefaultHealthTextMode
local showInjuredOnly = DefaultShowInjuredOnly
local markerMode = DefaultMarkerMode
local markerLabels = DefaultMarkerLabels
local hideNearbyMarkers = DefaultHideNearbyMarkers
local markerColorMode = DefaultMarkerColorMode
local markerScale = DefaultMarkerScale
local maxRows = DefaultMaxRows
local panelOpacity = DefaultPanelOpacity

local hudRoot = nil
local panelRoot = nil
local markerWidgets = {}
local markerSprite = nil
local markerSpriteChecked = false
local markerSpriteIsCustom = false
local settingsBox = nil
local rebuildTimer = 0.0
local lastSignature = ""
local loggedFirstDraw = false
local updateFailed = false
local updateFailureLogged = false
local panelWidthCache = 0
local panelHeightCache = 0
local panelMarginCache = 0
local dragSaveTimer = 0.0
local dragPositionDirty = false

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

local function clampAndSnapMarkerScale(value)
    local clamped = clamp(value, MinMarkerScale, MaxMarkerScale)
    return math.floor((clamped / MarkerScaleStep) + 0.5) * MarkerScaleStep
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

local function getScreenSize()
    local attempts = {
        function()
            local rect = GUI.Canvas.RectTransform.Rect
            return rect.Width, rect.Height
        end,
        function()
            local rect = GUI.Canvas.Rect
            return rect.Width, rect.Height
        end,
        function()
            local size = Game.GameScreen.Frame.Rect.Size
            return size.X, size.Y
        end,
        function()
            return GameMain.GraphicsWidth, GameMain.GraphicsHeight
        end
    }

    for _, getter in ipairs(attempts) do
        local ok, width, height = pcall(getter)
        width = tonumber(width)
        height = tonumber(height)
        if ok and width ~= nil and height ~= nil and width > 0 and height > 0 then
            return width, height
        end
    end

    return 1600, 900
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

local function getControlledCharacter()
    local ok, controlled = pcall(function()
        return Character and Character.Controlled or nil
    end)
    if ok then return controlled end
    return nil
end

local function collectCharacters()
    local result = {}
    local seen = {}

    local function add(character)
        if character == nil or seen[character] then return end
        seen[character] = true
        table.insert(result, character)
    end

    add(getControlledCharacter())

    local okList, list = pcall(function()
        return Character and Character.CharacterList or nil
    end)
    if not okList or list == nil then return result end

    pcall(function()
        for _, character in pairs(list) do
            add(character)
        end
    end)

    pcall(function()
        for character in list do
            add(character)
        end
    end)

    return result
end

local function shouldDrawCharacter(character)
    if character == nil then return false end
    if not character.Enabled then return false end
    if character.Removed then return false end
    local controlled = getControlledCharacter()
    if controlled ~= nil and character.TeamID ~= controlled.TeamID then return false end
    if not character.IsHuman then return false end
    if character.Info == nil then return false end
    if character.CharacterHealth == nil then return false end
    if character.MaxHealth <= 0.0 then return false end
    return true
end

local function isPlayerCharacter(character)
    if character == nil then return false end
    local ok, value = pcall(function() return character.IsPlayer end)
    return ok and value == true
end

local function getCharacterJobIdentifier(character)
    if character == nil or character.Info == nil or character.Info.Job == nil then return "" end

    local attempts = {
        function() return character.Info.Job.Prefab.Identifier end,
        function() return character.Info.Job.Prefab.Identifier.Value end,
        function() return character.Info.Job.Identifier end,
        function() return character.Info.Job.Identifier.Value end
    }

    for _, getter in ipairs(attempts) do
        local ok, value = pcall(getter)
        if ok and value ~= nil then
            local id = tostring(value):lower()
            if id ~= "" then return id end
        end
    end

    return ""
end

local function getJobUIColor(character)
    if character == nil or character.Info == nil or character.Info.Job == nil then return nil end

    local ok, color = pcall(function()
        return character.Info.Job.Prefab.UIColor
    end)
    if ok and color ~= nil then return color end

    local jobId = getCharacterJobIdentifier(character)
    if jobId == "captain" then return Color(166, 186, 214) end
    if jobId == "engineer" then return Color(224, 184, 110) end
    if jobId == "mechanic" then return Color(128, 219, 230) end
    if jobId == "securityofficer" then return Color(145, 122, 110) end
    if jobId == "medicaldoctor" then return Color(207, 79, 48) end
    if jobId == "assistant" then return Color(222, 232, 218) end

    return Color(180, 218, 204)
end

local function getMarkerColor(character, snapshot)
    local ratio = snapshot ~= nil and snapshot.HealthRatio or 1.0
    local isDead = character ~= nil and character.IsDead == true

    if markerColorMode == "job" or markerColorMode == "type" then
        if isDead then return Color.Gray end
        if ratio <= 0.25 then return Color(255, 120, 82) end
        if ratio <= 0.55 then return Color(255, 214, 96) end
        return getJobUIColor(character)
    end

    return getHealthColor(ratio, isDead)
end

local function getCharacterWorldPosition(character)
    local attempts = {
        function() return character.WorldPosition end,
        function() return character.SimPosition end,
        function() return character.Position end
    }

    for _, getter in ipairs(attempts) do
        local ok, value = pcall(getter)
        if ok and value ~= nil and value.X ~= nil and value.Y ~= nil then
            return value
        end
    end

    return nil
end

local function getCurrentCamera()
    local attempts = {
        function() return GameMain.GameScreen and GameMain.GameScreen.Cam or nil end,
        function() return Game and Game.GameScreen and Game.GameScreen.Cam or nil end
    }

    for _, getter in ipairs(attempts) do
        local ok, camera = pcall(getter)
        if ok and camera ~= nil then return camera end
    end

    return nil
end

local function worldToScreen(position)
    local camera = getCurrentCamera()
    if camera == nil or position == nil then return nil end

    local attempts = {
        function() return camera.WorldToScreen(position) end,
        function() return camera.WorldToScreen(Vector2(position.X, position.Y)) end,
        function() return camera.WorldToScreen(position.X, position.Y) end,
        function() return camera.TransformWorldToScreen(position) end,
        function() return camera.TransformWorldToScreen(Vector2(position.X, position.Y)) end
    }

    for _, getter in ipairs(attempts) do
        local ok, screenPosition = pcall(getter)
        if ok and screenPosition ~= nil and screenPosition.X ~= nil and screenPosition.Y ~= nil then
            return screenPosition
        end
    end

    return nil
end

local function getDistanceSquared(left, right)
    if left == nil or right == nil then return nil end
    local dx = (left.X or 0.0) - (right.X or 0.0)
    local dy = (left.Y or 0.0) - (right.Y or 0.0)
    return dx * dx + dy * dy
end

local function getScreenAngle(dx, dy)
    if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then return 0.0 end
    if math.atan2 ~= nil then return math.atan2(dy, dx) end
    if dx == 0 then
        return dy >= 0 and math.pi * 0.5 or -math.pi * 0.5
    end

    local angle = math.atan(dy / dx)
    if dx < 0 then
        angle = angle + math.pi
    end
    return angle
end

local function getDirectionGlyph(dx, dy)
    if math.abs(dx) >= math.abs(dy) then
        return dx >= 0 and ">" or "<"
    end
    return dy >= 0 and "v" or "^"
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
    local controlled = getControlledCharacter()
    for _, character in ipairs(collectCharacters()) do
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
            if a.Character == controlled then return true end
            if b.Character == controlled then return false end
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

local function getMarkerCharacters()
    if markerMode == "off" then return {} end

    local result = {}
    local controlled = getControlledCharacter()
    local controlledPosition = getCharacterWorldPosition(controlled)
    local nearDistanceSquared = MarkerNearDistance * MarkerNearDistance

    for _, character in ipairs(collectCharacters()) do
        if shouldDrawCharacter(character) and character ~= controlled then
            local include = markerMode == "crew" or (markerMode == "players" and isPlayerCharacter(character))
            if include then
                local position = getCharacterWorldPosition(character)
                local distanceSquared = getDistanceSquared(position, controlledPosition)
                if not hideNearbyMarkers or distanceSquared == nil or distanceSquared > nearDistanceSquared then
                    table.insert(result, character)
                end
            end
        end
    end

    return result
end

local function getPanelPosition(panelWidth, panelHeight, margin)
    local screenWidth, screenHeight = getScreenSize()
    screenWidth = math.max(1, screenWidth)
    screenHeight = math.max(1, screenHeight)
    local minX = panelWidth >= screenWidth and 0 or math.max(0, margin)
    local minY = panelHeight >= screenHeight and 0 or math.max(0, margin)
    local maxX = math.max(minX, screenWidth - panelWidth - margin)
    local maxY = math.max(minY, screenHeight - panelHeight - margin)
    local x = math.floor(minX + (maxX - minX) * positionX + 0.5)
    local y = math.floor(minY + (maxY - minY) * positionY + 0.5)
    return Point(clamp(x, minX, maxX), clamp(y, minY, maxY))
end

local function updatePositionFromPanelOffset(panelWidth, panelHeight, margin, offset)
    if offset == nil then return false end

    local screenWidth, screenHeight = getScreenSize()
    screenWidth = math.max(1, screenWidth)
    screenHeight = math.max(1, screenHeight)

    local minX = panelWidth >= screenWidth and 0 or math.max(0, margin)
    local minY = panelHeight >= screenHeight and 0 or math.max(0, margin)
    local maxX = math.max(minX, screenWidth - panelWidth - margin)
    local maxY = math.max(minY, screenHeight - panelHeight - margin)

    local offsetX = tonumber(offset.X) or minX
    local offsetY = tonumber(offset.Y) or minY
    local newX = maxX == minX and 0.0 or clamp((offsetX - minX) / (maxX - minX), 0.0, 1.0)
    local newY = maxY == minY and 0.0 or clamp((offsetY - minY) / (maxY - minY), 0.0, 1.0)
    local changed = math.abs(newX - positionX) > 0.001 or math.abs(newY - positionY) > 0.001

    positionX = newX
    positionY = newY
    return changed
end

local function ensureHudRoot()
    if hudRoot == nil then
        hudRoot = GUI.Frame(GUI.RectTransform(Vector2(1, 1)), nil)
        hudRoot.Color = Color(0, 0, 0, 0)
        hudRoot.CanBeFocused = false
    end

    return hudRoot
end

local function removePanel()
    if hudRoot ~= nil then
        GUI.RemoveFromUpdateList(hudRoot, true)
        hudRoot.RectTransform.Parent = nil
        hudRoot = nil
    end

    if panelRoot ~= nil then
        panelRoot.RectTransform.Parent = nil
        panelRoot = nil
    end

    markerWidgets = {}
    panelWidthCache = 0
    panelHeightCache = 0
    panelMarginCache = 0
    dragSaveTimer = 0.0
end

local function addPanelToGuiUpdateList()
    if hudRoot ~= nil then
        hudRoot.AddToGUIUpdateList()
    end
    if settingsBox ~= nil then
        settingsBox.AddToGUIUpdateList(false, 20)
    end
end

local function getCharacterListCount()
    return #collectCharacters()
end

local function saveConfig()
    if ConfigPath == nil or File == nil or json == nil then return end

    local ok, err = pcall(function()
        if ConfigDirPath ~= nil and File.CreateDirectory ~= nil then
            File.CreateDirectory(ConfigDirPath)
        end
        local data = {
            DisplayScale = displayScale,
            PositionX = positionX,
            PositionY = positionY,
            DisplayMode = displayMode,
            SortMode = sortMode,
            HealthTextMode = healthTextMode,
            ShowInjuredOnly = showInjuredOnly,
            MarkerMode = markerMode,
            MarkerLabels = markerLabels,
            HideNearbyMarkers = hideNearbyMarkers,
            MarkerColorMode = markerColorMode,
            MarkerScale = markerScale,
            MaxRows = maxRows,
            PanelOpacity = panelOpacity
        }
        File.Write(ConfigPath, json.serialize(data))
    end)
    if not ok then
        print("[CrewHealthDisplay] Failed to save config. " .. tostring(err))
    end
end

local function syncDraggedPanelPosition(deltaTime)
    if panelRoot == nil or panelWidthCache <= 0 or panelHeightCache <= 0 then return end

    local changed = updatePositionFromPanelOffset(
        panelWidthCache,
        panelHeightCache,
        panelMarginCache,
        panelRoot.RectTransform.AbsoluteOffset)

    if changed then
        dragPositionDirty = true
    end

    if dragPositionDirty then
        dragSaveTimer = dragSaveTimer + (deltaTime or 0.0)
        if dragSaveTimer >= 0.35 then
            dragSaveTimer = 0.0
            dragPositionDirty = false
            saveConfig()
        end
    else
        dragSaveTimer = 0.0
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
        if data.HealthTextMode ~= nil then healthTextMode = normalizeMode(data.HealthTextMode, DefaultHealthTextMode, { "auto", "value", "percent" }) end
        if data.ShowInjuredOnly ~= nil then showInjuredOnly = parseBool(data.ShowInjuredOnly, DefaultShowInjuredOnly) end
        if data.MarkerMode ~= nil then markerMode = normalizeMode(data.MarkerMode, DefaultMarkerMode, { "off", "players", "crew" }) end
        if data.MarkerLabels ~= nil then markerLabels = normalizeMode(data.MarkerLabels, DefaultMarkerLabels, { "off", "name" }) end
        if data.HideNearbyMarkers ~= nil then hideNearbyMarkers = parseBool(data.HideNearbyMarkers, DefaultHideNearbyMarkers) end
        if data.MarkerColorMode ~= nil then markerColorMode = normalizeMode(data.MarkerColorMode, DefaultMarkerColorMode, { "health", "job", "type" }) end
        if markerColorMode == "type" then markerColorMode = "job" end
        if data.MarkerScale ~= nil then markerScale = clampAndSnapMarkerScale(tonumber(data.MarkerScale) or DefaultMarkerScale) end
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
        healthTextMode = DefaultHealthTextMode
        showInjuredOnly = DefaultShowInjuredOnly
        markerMode = DefaultMarkerMode
        markerLabels = DefaultMarkerLabels
        hideNearbyMarkers = DefaultHideNearbyMarkers
        markerColorMode = DefaultMarkerColorMode
        markerScale = DefaultMarkerScale
        maxRows = DefaultMaxRows
        panelOpacity = DefaultPanelOpacity
    end
end

local function setForceUpperCaseNo(component)
    if component == nil or ForceUpperCase == nil or ForceUpperCase.No == nil then return end
    pcall(function()
        component.ForceUpperCase = ForceUpperCase.No
    end)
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
    setForceUpperCaseNo(textBlock)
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

local function normalizePath(path)
    local value = tostring(path or ""):gsub("\\", "/")
    return value:gsub("/+$", "")
end

local function fileExists(path)
    path = normalizePath(path)
    if path == "" then return false end

    local ok, exists = pcall(function()
        return File ~= nil and File.Exists ~= nil and File.Exists(path)
    end)
    if ok and exists == true then return true end

    local okOpen, handle = pcall(function()
        if io == nil or io.open == nil then return nil end
        return io.open(path, "rb")
    end)
    if okOpen and handle ~= nil then
        pcall(function() handle:close() end)
        return true
    end

    return false
end

local function getPackageDirectory()
    local detectedPath = ""

    pcall(function()
        if ContentPackageManager == nil or ContentPackageManager.EnabledPackages == nil then return end
        for package in ContentPackageManager.EnabledPackages.All do
            local name = ""
            local ugcId = ""
            local dir = ""
            pcall(function() name = tostring(package.Name or package.name or "") end)
            pcall(function() ugcId = tostring(package.UgcId or package.SteamWorkshopId or "") end)
            pcall(function() dir = normalizePath(package.Dir) end)
            if dir ~= "" and (name == "Crew Vitals HUD" or name == "Crew HP - Lua Port" or ugcId == "3717078074") then
                detectedPath = dir
                return
            end
        end
    end)

    if detectedPath ~= "" then return detectedPath end

    local candidates = {
        "LocalMods/Crew HP - Lua Port",
        "LocalMods/Crew Vitals HUD",
        "WorkshopMods/Installed/3717078074"
    }
    for _, path in ipairs(candidates) do
        if fileExists(path .. "/" .. MarkerCustomArrowRelativePath) then return path end
    end

    return ""
end

local function loadSpriteFromPath(path)
    path = normalizePath(path)
    if path == "" or not fileExists(path) then return nil end

    local ok, sprite = pcall(function()
        return Sprite(path, nil, Vector2(0.5, 0.5), 0.0)
    end)
    if ok and sprite ~= nil then return sprite end

    return nil
end

local function getMarkerSprite()
    if markerSpriteChecked then return markerSprite end
    markerSpriteChecked = true

    local modPath = getPackageDirectory()
    if modPath ~= "" then
        local customSprite = loadSpriteFromPath(modPath .. "/" .. MarkerCustomArrowRelativePath)
        if customSprite ~= nil then
            markerSprite = customSprite
            markerSpriteIsCustom = true
            return markerSprite
        end
    end

    local ok, sprite = pcall(function()
        return GUI.Style.CursorSprite[GUI.CursorState.Default]
    end)

    if ok and sprite ~= nil then
        markerSprite = sprite
    end

    return markerSprite
end

local function setWidgetVisible(widget, visible)
    if widget == nil or widget.Root == nil then return end
    pcall(function() widget.Root.Visible = visible end)
end

local function createMarkerWidget(index)
    local root = GUI.Frame(GUI.RectTransform(Point(MarkerBaseWidth, MarkerBaseHeight), ensureHudRoot().RectTransform, GUI.Anchor.TopLeft), nil)
    root.Color = Color(0, 0, 0, 0)
    root.CanBeFocused = false

    local sprite = getMarkerSprite()
    local icon = nil
    local iconIsSprite = false
    if sprite ~= nil then
        local ok, image = pcall(function()
            return GUI.Image(GUI.RectTransform(Point(MarkerIconSize, MarkerIconSize), root.RectTransform, GUI.Anchor.TopLeft), sprite, true)
        end)
        if ok and image ~= nil then
            icon = image
            iconIsSprite = true
            icon.RectTransform.AbsoluteOffset = Point(0, 4)
            pcall(function() icon.Scale = markerScale end)
        end
    end

    if icon == nil then
        icon = GUI.TextBlock(
            GUI.RectTransform(Point(MarkerIconSize, MarkerIconSize), root.RectTransform, GUI.Anchor.TopLeft),
            ">",
            nil,
            getFont(1.0),
            GUI.Alignment.Center,
            false)
        icon.RectTransform.AbsoluteOffset = Point(0, 4)
        setForceUpperCaseNo(icon)
    end

    local label = GUI.TextBlock(
        GUI.RectTransform(Point(MarkerBaseWidth - MarkerIconSize - 4, 18), root.RectTransform, GUI.Anchor.TopLeft),
        "",
        nil,
        getFont(0.95),
        GUI.Alignment.CenterLeft,
        false)
    label.RectTransform.AbsoluteOffset = Point(MarkerIconSize + 4, 4)
    pcall(function() label.OutlineColor = Color(0, 0, 0, 210) end)
    setForceUpperCaseNo(label)

    local healthLine = GUI.Frame(GUI.RectTransform(Point(MarkerBaseWidth - MarkerIconSize - 8, 4), root.RectTransform, GUI.Anchor.TopLeft), nil)
    healthLine.RectTransform.AbsoluteOffset = Point(MarkerIconSize + 4, 24)
    healthLine.Color = Color(64, 224, 208, 220)
    healthLine.CanBeFocused = false

    local widget = {
        Root = root,
        Icon = icon,
        IconIsSprite = iconIsSprite,
        Label = label,
        HealthLine = healthLine
    }
    markerWidgets[index] = widget
    return widget
end

local function updateMarkers(characters)
    local screenWidth, screenHeight = getScreenSize()
    local width = markerLabels == "off" and MarkerIconSize or MarkerBaseWidth
    local height = MarkerBaseHeight
    local margin = MarkerEdgeMargin

    if markerMode == "off" or characters == nil or #characters <= 0 then
        for _, widget in ipairs(markerWidgets) do
            setWidgetVisible(widget, false)
        end
        return
    end

    ensureHudRoot()
    local originScreen = worldToScreen(getCharacterWorldPosition(getControlledCharacter()))
    if originScreen == nil then
        originScreen = { X = screenWidth * 0.5, Y = screenHeight * 0.5 }
    end

    for index, character in ipairs(characters) do
        local widget = markerWidgets[index] or createMarkerWidget(index)
        local worldPosition = getCharacterWorldPosition(character)
        local screenPosition = worldToScreen(worldPosition)
        if screenPosition == nil then
            setWidgetVisible(widget, false)
        else
            local snapshot = getHealthSnapshot(character)
            local color = getMarkerColor(character, snapshot)
            local x = math.floor((screenPosition.X or 0) - (width / 2) + 0.5)
            local y = math.floor((screenPosition.Y or 0) - 56 + 0.5)
            local maxX = math.max(margin, screenWidth - width - margin)
            local maxY = math.max(margin, screenHeight - height - margin)
            x = clamp(x, margin, maxX)
            y = clamp(y, margin, maxY)
            local dx = (originScreen.X or screenWidth * 0.5) - (screenPosition.X or 0.0)
            local dy = (originScreen.Y or screenHeight * 0.5) - (screenPosition.Y or 0.0)
            local angle = getScreenAngle(dx, dy)

            widget.Root.RectTransform.AbsoluteOffset = Point(x, y)
            pcall(function() widget.Root.Visible = true end)
            pcall(function() widget.Icon.Color = color end)
            pcall(function() widget.Icon.TextColor = color end)
            if widget.IconIsSprite then
                pcall(function() widget.Icon.Scale = markerScale end)
                local rotationOffset = markerSpriteIsCustom and MarkerCustomArrowRotationOffset or MarkerCursorRotationOffset
                pcall(function() widget.Icon.Rotation = angle + rotationOffset end)
            else
                widget.Icon.Text = getDirectionGlyph(dx, dy)
            end
            pcall(function() widget.HealthLine.Color = color end)

            if markerLabels == "off" then
                widget.Label.Text = ""
                pcall(function() widget.Label.Visible = false end)
                pcall(function() widget.HealthLine.Visible = false end)
            else
                widget.Label.Text = truncateToWidth(getCharacterName(character), MarkerBaseWidth - MarkerIconSize - 8, 0.95)
                widget.Label.TextColor = color
                pcall(function() widget.Label.Visible = true end)
                pcall(function() widget.HealthLine.Visible = true end)
            end
        end
    end

    for index = #characters + 1, #markerWidgets do
        setWidgetVisible(markerWidgets[index], false)
    end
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
    if settingsBox ~= nil then
        GUI.RemoveFromUpdateList(settingsBox, true)
        settingsBox.RectTransform.Parent = nil
        settingsBox = nil
    end
end

local function openSettingsBox()
    if settingsBox ~= nil then
        closeSettingsBox()
        return
    end

    local pendingScale = displayScale
    local pendingMode = displayMode
    local pendingSort = sortMode
    local pendingHealthTextMode = healthTextMode
    local pendingShowInjuredOnly = showInjuredOnly
    local pendingMarkerMode = markerMode
    local pendingMarkerLabels = markerLabels
    local pendingHideNearbyMarkers = hideNearbyMarkers
    local pendingMarkerColorMode = markerColorMode
    local pendingMarkerScale = markerScale
    local pendingMaxRows = maxRows
    local pendingOpacity = panelOpacity

    settingsBox = GUI.Frame(GUI.RectTransform(Vector2(1, 1)), nil)
    settingsBox.Color = Color(0, 0, 0, 0)
    settingsBox.CanBeFocused = false

    local panelWidth = 486
    local panelHeight = 548
    local panel = GUI.Frame(GUI.RectTransform(Point(panelWidth, panelHeight), settingsBox.RectTransform, GUI.Anchor.Center), "InnerFrameDark")
    panel.Color = Color(10, 18, 16, 226)
    panel.CanBeFocused = false

    local function setButtonText(button, text)
        if button ~= nil then
            button.Text = text
        end
    end

    local livePreview = nil

    local function addButton(rect, text, tooltip, onClick)
        local button = GUI.Button(
            GUI.RectTransform(rect.Size, panel.RectTransform, GUI.Anchor.TopLeft),
            text,
            GUI.Alignment.Center,
            "GUIButtonSmall")
        button.RectTransform.AbsoluteOffset = Point(rect.X, rect.Y)
        setForceUpperCaseNo(button)
        button.ToolTip = tooltip or text
        button.OnClicked = function()
            if onClick ~= nil then onClick(button) end
            return true
        end
        return button
    end

    local function addChoiceButtons(options, selectedGetter, selectedSetter, x, y, width, height, tooltipPrefix)
        local buttons = {}
        local count = #options
        local gap = 5
        local itemWidth = math.floor((width - gap * (count - 1)) / count)

        local function refresh()
            local selected = selectedGetter()
            for _, item in ipairs(buttons) do
                local label = item.Label
                if item.Value == selected then
                    item.Button.Text = "[" .. label .. "]"
                    pcall(function() item.Button.Color = Color(56, 86, 80, 220) end)
                else
                    item.Button.Text = label
                    pcall(function() item.Button.Color = Color.White end)
                end
            end
        end

        for index, option in ipairs(options) do
            local buttonX = x + (index - 1) * (itemWidth + gap)
            local optionValue = option[1]
            local optionLabel = option[2]
            local button = addButton(Rectangle(buttonX, y, itemWidth, height), optionLabel, tooltipPrefix .. ": " .. optionLabel, function()
                selectedSetter(optionValue)
                refresh()
                if livePreview ~= nil then livePreview() end
            end)
            table.insert(buttons, { Button = button, Value = optionValue, Label = optionLabel })
        end

        refresh()
    end

    local function addInput(rect, text)
        local input = GUI.TextBox(
            GUI.RectTransform(rect.Size, panel.RectTransform, GUI.Anchor.TopLeft),
            text,
            nil,
            getFont(0.95),
            GUI.Alignment.Center,
            false)
        input.RectTransform.AbsoluteOffset = Point(rect.X, rect.Y)
        return input
    end

    local xInput = nil
    local yInput = nil

    livePreview = function()
        displayScale = pendingScale
        positionX = applySettingsInput(xInput, positionX, 0.0, 1.0, false)
        positionY = applySettingsInput(yInput, positionY, 0.0, 1.0, false)
        displayMode = pendingMode
        sortMode = pendingSort
        healthTextMode = pendingHealthTextMode
        showInjuredOnly = pendingShowInjuredOnly
        markerMode = pendingMarkerMode
        markerLabels = pendingMarkerLabels
        hideNearbyMarkers = pendingHideNearbyMarkers
        markerColorMode = pendingMarkerColorMode
        markerScale = pendingMarkerScale
        maxRows = pendingMaxRows
        panelOpacity = pendingOpacity
        saveConfig()
        lastSignature = ""
        removePanel()
    end

    local function applyAndClose()
        livePreview()
        closeSettingsBox()
    end

    addText(panel, Rectangle(18, 14, panelWidth - 36, 22), "Crew Health Display", Color.White, 1.05, GUI.Alignment.Center)

    addText(panel, Rectangle(24, 50, 100, 18), "Scale", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local scaleValueButton
    addButton(Rectangle(148, 46, 44, 22), "-", "Reduce HUD scale", function()
        pendingScale = clampAndSnapScale(pendingScale - DisplayScaleStep)
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
        livePreview()
    end)
    scaleValueButton = addButton(Rectangle(198, 46, 90, 22), string.format("%.2fx", pendingScale), "Current HUD scale", function()
        pendingScale = DefaultDisplayScale
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
        livePreview()
    end)
    addButton(Rectangle(294, 46, 44, 22), "+", "Increase HUD scale", function()
        pendingScale = clampAndSnapScale(pendingScale + DisplayScaleStep)
        setButtonText(scaleValueButton, string.format("%.2fx", pendingScale))
        livePreview()
    end)

    addText(panel, Rectangle(24, 82, 86, 18), "Opacity", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local opacityValueButton
    addButton(Rectangle(148, 78, 44, 22), "-", "Reduce panel opacity", function()
        pendingOpacity = math.floor(clamp(pendingOpacity - 10, MinPanelOpacity, MaxPanelOpacity) + 0.5)
        setButtonText(opacityValueButton, tostring(pendingOpacity))
        livePreview()
    end)
    opacityValueButton = addButton(Rectangle(198, 78, 90, 22), tostring(pendingOpacity), "Current panel opacity", function()
        pendingOpacity = DefaultPanelOpacity
        setButtonText(opacityValueButton, tostring(pendingOpacity))
        livePreview()
    end)
    addButton(Rectangle(294, 78, 44, 22), "+", "Increase panel opacity", function()
        pendingOpacity = math.floor(clamp(pendingOpacity + 10, MinPanelOpacity, MaxPanelOpacity) + 0.5)
        setButtonText(opacityValueButton, tostring(pendingOpacity))
        livePreview()
    end)

    addText(panel, Rectangle(24, 118, 140, 18), "Position", Color.White, 0.95, GUI.Alignment.CenterLeft)
    addButton(Rectangle(148, 114, 74, 22), "Top Left", "Top-left corner", function() xInput.Text = "0.000"; yInput.Text = "0.000"; livePreview() end)
    addButton(Rectangle(228, 114, 74, 22), "Top Right", "Top-right corner", function() xInput.Text = "1.000"; yInput.Text = "0.000"; livePreview() end)
    addButton(Rectangle(308, 114, 74, 22), "Bot Left", "Bottom-left corner", function() xInput.Text = "0.000"; yInput.Text = "1.000"; livePreview() end)
    addButton(Rectangle(388, 114, 74, 22), "Bot Right", "Bottom-right corner", function() xInput.Text = "1.000"; yInput.Text = "1.000"; livePreview() end)
    addText(panel, Rectangle(24, 150, 112, 18), "Fine X", Color.White, 0.9, GUI.Alignment.CenterLeft)
    xInput = addInput(Rectangle(148, 146, 82, 22), string.format("%.3f", positionX))
    addText(panel, Rectangle(250, 150, 112, 18), "Fine Y", Color.White, 0.9, GUI.Alignment.CenterLeft)
    yInput = addInput(Rectangle(344, 146, 82, 22), string.format("%.3f", positionY))

    addText(panel, Rectangle(24, 190, 90, 18), "Mode", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "compact", "Compact" }, { "normal", "Normal" }, { "detailed", "Detail" } }, function() return pendingMode end, function(value) pendingMode = value end, 148, 186, 278, 22, "HUD mode")

    addText(panel, Rectangle(24, 224, 90, 18), "Sort", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "crew", "Crew" }, { "lowest", "Lowest" }, { "name", "Name" }, { "controlled", "You" } }, function() return pendingSort end, function(value) pendingSort = value end, 148, 220, 278, 22, "Crew sort")

    addText(panel, Rectangle(24, 258, 90, 18), "Health Text", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "auto", "Auto" }, { "value", "Value" }, { "percent", "Percent" } }, function() return pendingHealthTextMode end, function(value) pendingHealthTextMode = value end, 148, 254, 278, 22, "Health text")

    addText(panel, Rectangle(24, 292, 60, 18), "Injured", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local injuredButton
    injuredButton = addButton(Rectangle(88, 288, 58, 22), pendingShowInjuredOnly and "on" or "off", "Toggle injured-only display", function()
        pendingShowInjuredOnly = not pendingShowInjuredOnly
        setButtonText(injuredButton, pendingShowInjuredOnly and "on" or "off")
        livePreview()
    end)
    addText(panel, Rectangle(176, 292, 48, 18), "Rows", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local rowsValueButton
    addButton(Rectangle(224, 288, 34, 22), "-", "Show fewer rows", function()
        pendingMaxRows = math.floor(clamp(pendingMaxRows - 1, MinRows, MaxRows) + 0.5)
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
        livePreview()
    end)
    rowsValueButton = addButton(Rectangle(264, 288, 42, 22), tostring(pendingMaxRows), "Current maximum visible rows", function()
        pendingMaxRows = DefaultMaxRows
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
        livePreview()
    end)
    addButton(Rectangle(312, 288, 34, 22), "+", "Show more rows", function()
        pendingMaxRows = math.floor(clamp(pendingMaxRows + 1, MinRows, MaxRows) + 0.5)
        setButtonText(rowsValueButton, tostring(pendingMaxRows))
        livePreview()
    end)

    addText(panel, Rectangle(24, 326, 90, 18), "Markers", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "off", "Off" }, { "players", "Players" }, { "crew", "Crew" } }, function() return pendingMarkerMode end, function(value) pendingMarkerMode = value end, 148, 322, 278, 22, "Crew markers")

    addText(panel, Rectangle(24, 360, 90, 18), "Marker Labels", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "off", "Off" }, { "name", "Name" } }, function() return pendingMarkerLabels end, function(value) pendingMarkerLabels = value end, 148, 356, 184, 22, "Marker labels")

    addText(panel, Rectangle(24, 394, 90, 18), "Color Mode", Color.White, 0.9, GUI.Alignment.CenterLeft)
    addChoiceButtons({ { "health", "Health" }, { "job", "Job" } }, function() return pendingMarkerColorMode end, function(value) pendingMarkerColorMode = value end, 148, 390, 184, 22, "HUD and marker color")

    addText(panel, Rectangle(24, 428, 90, 18), "Marker Size", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local markerScaleValueButton
    addButton(Rectangle(148, 424, 44, 22), "-", "Reduce marker size", function()
        pendingMarkerScale = clampAndSnapMarkerScale(pendingMarkerScale - MarkerScaleStep)
        setButtonText(markerScaleValueButton, string.format("%.2fx", pendingMarkerScale))
        livePreview()
    end)
    markerScaleValueButton = addButton(Rectangle(198, 424, 90, 22), string.format("%.2fx", pendingMarkerScale), "Current marker size", function()
        pendingMarkerScale = DefaultMarkerScale
        setButtonText(markerScaleValueButton, string.format("%.2fx", pendingMarkerScale))
        livePreview()
    end)
    addButton(Rectangle(294, 424, 44, 22), "+", "Increase marker size", function()
        pendingMarkerScale = clampAndSnapMarkerScale(pendingMarkerScale + MarkerScaleStep)
        setButtonText(markerScaleValueButton, string.format("%.2fx", pendingMarkerScale))
        livePreview()
    end)

    addText(panel, Rectangle(24, 462, 90, 18), "Nearby", Color.White, 0.9, GUI.Alignment.CenterLeft)
    local nearbyButton
    nearbyButton = addButton(Rectangle(148, 458, 82, 22), pendingHideNearbyMarkers and "Hidden" or "Shown", "Hide markers for nearby crew", function()
        pendingHideNearbyMarkers = not pendingHideNearbyMarkers
        setButtonText(nearbyButton, pendingHideNearbyMarkers and "Hidden" or "Shown")
        livePreview()
    end)

    addButton(Rectangle(104, 498, 88, 24), "Done", "Save typed values and close settings", applyAndClose)
    addButton(Rectangle(200, 498, 88, 24), "Reset", "Reset HUD settings", function()
        displayScale = DefaultDisplayScale
        positionX = DefaultPositionX
        positionY = DefaultPositionY
        displayMode = DefaultDisplayMode
        sortMode = DefaultSortMode
        healthTextMode = DefaultHealthTextMode
        showInjuredOnly = DefaultShowInjuredOnly
        markerMode = DefaultMarkerMode
        markerLabels = DefaultMarkerLabels
        hideNearbyMarkers = DefaultHideNearbyMarkers
        markerColorMode = DefaultMarkerColorMode
        markerScale = DefaultMarkerScale
        maxRows = DefaultMaxRows
        panelOpacity = DefaultPanelOpacity
        saveConfig()
        lastSignature = ""
        removePanel()
        closeSettingsBox()
    end)
    addButton(Rectangle(296, 498, 88, 24), "Close", "Close settings", closeSettingsBox)

    settingsBox.AddToGUIUpdateList(false, 20)
end

local function buildSignature(characters)
    local parts = {
        tostring(select(1, getScreenSize())),
        tostring(select(2, getScreenSize())),
        string.format("%.2f", displayScale),
        string.format("%.3f", positionX),
        string.format("%.3f", positionY),
        displayMode,
        sortMode,
        healthTextMode,
        tostring(showInjuredOnly),
        markerMode,
        markerLabels,
        tostring(hideNearbyMarkers),
        markerColorMode,
        string.format("%.2f", markerScale),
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
    local panelWidth = scaleInt(PanelWidth + (displayMode == "detailed" and 54 or displayMode == "compact" and -26 or 0), scale)
    local margin = scaleInt(Margin, scale)
    local padding = scaleInt(Padding, scale)
    local headerHeight = scaleInt(HeaderHeight, scale)
    local rowHeight = scaleInt(displayMode == "compact" and CompactRowHeight or displayMode == "detailed" and DetailedRowHeight or RowHeight, scale)
    local barHeight = math.max(4, scaleInt(BarHeight, scale))
    local settingsButtonWidth = scaleInt(38, scale)
    local settingsButtonHeight = scaleInt(17, scale)
    local visibleRows = math.max(#characters, 1)
    local panelHeight = padding * 2 + headerHeight + scaleInt(2, scale) + visibleRows * rowHeight
    local panelPos = getPanelPosition(panelWidth, panelHeight, margin)
    panelWidthCache = panelWidth
    panelHeightCache = panelHeight
    panelMarginCache = margin

    ensureHudRoot()

    panelRoot = GUI.Frame(GUI.RectTransform(Point(panelWidth, panelHeight), hudRoot.RectTransform, GUI.Anchor.TopLeft), "InnerFrameDark")
    panelRoot.RectTransform.AbsoluteOffset = panelPos
    panelRoot.Color = Color(8, 16, 18, panelOpacity)
    panelRoot.CanBeFocused = false

    local title = "Crew Health"
    if showInjuredOnly then title = title .. " - Injured" end
    addRect(panelRoot, Rectangle(0, 0, panelWidth, padding + headerHeight + scaleInt(2, scale)), Color(6, 24, 28, math.min(230, panelOpacity + 32)))
    addRect(panelRoot, Rectangle(0, 0, scaleInt(3, scale), panelHeight), Color(64, 224, 208, 176))
    addText(panelRoot, Rectangle(padding, padding - scale, panelWidth - padding * 2 - settingsButtonWidth - scaleInt(8, scale), headerHeight), title, Color(230, 255, 250), scale, GUI.Alignment.CenterLeft)

    local dragHandleWidth = math.max(1, panelWidth - padding * 2 - settingsButtonWidth - scaleInt(10, scale))
    local dragHandle = GUI.DragHandle(
        GUI.RectTransform(Point(dragHandleWidth, padding + headerHeight + scaleInt(2, scale)), panelRoot.RectTransform, GUI.Anchor.TopLeft),
        panelRoot.RectTransform,
        nil)
    dragHandle.RectTransform.AbsoluteOffset = Point(0, 0)
    dragHandle.ToolTip = "Drag to move"

    local settingsButton = GUI.Button(
        GUI.RectTransform(Point(settingsButtonWidth, settingsButtonHeight), panelRoot.RectTransform, GUI.Anchor.TopLeft),
        "SET",
        GUI.Alignment.Center,
        "GUIButtonSmall")
    settingsButton.RectTransform.AbsoluteOffset = Point(panelWidth - padding - settingsButtonWidth, math.max(2, math.floor(padding / 2)))
    setForceUpperCaseNo(settingsButton)
    settingsButton.ToolTip = "Crew Health Display Settings"
    settingsButton.OnClicked = function()
        openSettingsBox()
        return true
    end

    if #characters <= 0 then
        local count = getCharacterListCount()
        addText(panelRoot, Rectangle(padding, padding + headerHeight + scaleInt(2, scale), panelWidth - padding * 2, rowHeight), "No drawable crew (" .. tostring(count) .. " chars)", Color.LightGray, scale, GUI.Alignment.CenterLeft)
        addPanelToGuiUpdateList()
        return
    end

    for index, target in ipairs(characters) do
        local y = padding + headerHeight + scaleInt(2, scale) + (index - 1) * rowHeight
        local rowWidth = panelWidth - padding * 2
        local snapshot = getHealthSnapshot(target)
        local maxHealth = snapshot.MaxHealth
        local health = snapshot.Health
        local healthRatio = snapshot.HealthRatio
        local downedRatio = snapshot.DownedRatio
        local isDowned = snapshot.IsDowned

        local controlled = getControlledCharacter()
        local rowColor = index % 2 == 0 and Color(12, 28, 30, 72) or Color(10, 22, 24, 48)
        if target == controlled then rowColor = Color(14, 50, 54, 118) end
        if target.IsDead then
            rowColor = Color(95, 10, 10, 209)
        elseif isDowned then
            rowColor = Color(80, 24, 18, 140)
        elseif snapshot.IsInjured then
            rowColor = Color(38, 34, 18, 92)
        end
        addRect(panelRoot, Rectangle(padding - scaleInt(4, scale), y - 1, rowWidth + scaleInt(8, scale), rowHeight - 1), rowColor)
        if target == controlled then
            addRect(panelRoot, Rectangle(padding - scaleInt(4, scale), y - 1, scaleInt(2, scale), rowHeight - 1), Color(64, 224, 208, 212))
        end

        local healthText
        if target.IsDead then
            healthText = "DEAD"
        elseif isDowned then
            healthText = "DOWN " .. tostring(math.ceil(downedRatio * 100.0)) .. "%"
        elseif healthTextMode == "percent" then
            healthText = tostring(math.ceil(healthRatio * 100.0)) .. "%"
        elseif healthTextMode == "value" then
            healthText = tostring(math.ceil(health))
        elseif displayMode == "compact" then
            healthText = tostring(math.ceil(health))
        else
            healthText = tostring(math.ceil(health)) .. "/" .. tostring(math.ceil(maxHealth))
        end

        local healthTextSize = measureText(healthText, scale)
        local healthLabelWidth = math.max(scaleInt(58, scale), math.floor(healthTextSize.X + 0.5) + scaleInt(8, scale))
        local nameWidth = math.max(scaleInt(62, scale), rowWidth - healthLabelWidth - scaleInt(10, scale))
        local name = truncateToWidth(getCharacterName(target), nameWidth, scale)
        local textColor = target == controlled and Color(94, 244, 232) or Color(238, 250, 246)
        if isDowned then textColor = Color(255, 155, 155) end
        if target.IsDead then textColor = Color.White end
        addText(panelRoot, Rectangle(padding, y, nameWidth, rowHeight), name, textColor, scale, GUI.Alignment.TopLeft)

        local healthColor = getMarkerColor(target, snapshot)
        local healthX = padding + rowWidth - healthLabelWidth
        if target.IsDead then
            addRect(panelRoot, Rectangle(healthX, y, healthLabelWidth, scaleInt(16, scale)), Color(190, 20, 20))
        else
            addRect(panelRoot, Rectangle(healthX, y, healthLabelWidth, scaleInt(16, scale)), Color(0, 0, 0, 72))
        end
        addText(panelRoot, Rectangle(healthX + scaleInt(4, scale), y, healthLabelWidth - scaleInt(8, scale), rowHeight), healthText, target.IsDead and Color.White or isDowned and Color(255, 82, 82) or healthColor, scale, GUI.Alignment.TopLeft)

        local barY = y + scaleInt(17, scale)
        addRect(panelRoot, Rectangle(padding, barY, rowWidth, barHeight), Color(0, 0, 0, 184))
        local fillRatio = isDowned and downedRatio or healthRatio
        local fillWidth = math.floor((rowWidth - 2) * fillRatio)
        if fillWidth > 0 then
            addRect(panelRoot, Rectangle(padding + 1, barY + 1, fillWidth, barHeight - 2), isDowned and Color(230, 45, 45, 230) or healthColor)
        end

        if displayMode == "detailed" then
            local detailText = sortMode .. " sort"
            if target == controlled then detailText = detailText .. " - controlled" end
            if snapshot.IsInjured and not target.IsDead and not isDowned then detailText = detailText .. " - injured" end
            addText(panelRoot, Rectangle(padding, y + scaleInt(20, scale), rowWidth, scaleInt(12, scale)), detailText, Color.LightGray, math.max(0.85, scale * 0.86), GUI.Alignment.TopLeft)
        end
    end

    addPanelToGuiUpdateList()
end

local function updatePanel(deltaTime)
    local disableHud = getOptionalBool(function() return GUI.DisableHUD end)
    local inputBlockingMenuOpen = getOptionalBool(function() return GUI.InputBlockingMenuOpen end)
    if disableHud or inputBlockingMenuOpen then
        removePanel()
        return
    end

    local characterCount = getCharacterListCount()
    if Character == nil or characterCount <= 0 then
        removePanel()
        return
    end

    local markerCharacters = getMarkerCharacters()
    syncDraggedPanelPosition(deltaTime)

    rebuildTimer = rebuildTimer - (deltaTime or 0.0)
    if rebuildTimer > 0.0 and panelRoot ~= nil then
        updateMarkers(markerCharacters)
        addPanelToGuiUpdateList()
        return
    end
    rebuildTimer = 0.15

    local characters = getDrawableCharacters()
    local signature = buildSignature(characters)
    if signature ~= lastSignature or panelRoot == nil then
        lastSignature = signature
        rebuildPanel(characters)
        updateMarkers(markerCharacters)
    elseif panelRoot ~= nil then
        updateMarkers(markerCharacters)
        addPanelToGuiUpdateList()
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

Hook.Patch("Barotrauma.GameScreen", "AddToGUIUpdateList", function()
    if not updateFailed then
        local ok, err = pcall(updatePanel, 0.0)
        if not ok then
            updateFailed = true
            if not updateFailureLogged then
                updateFailureLogged = true
                print("[CrewHealthDisplay] HUD update disabled after GUI hook error. " .. tostring(err))
            end
            removePanel()
        elseif not loggedFirstDraw and panelRoot ~= nil then
            loggedFirstDraw = true
            print("[CrewHealthDisplay] Lua HUD loaded.")
        end
    end
    addPanelToGuiUpdateList()
end)

Hook.Add("roundEnd", ID .. ".RoundEnd", function()
    removePanel()
    closeSettingsBox()
    lastSignature = ""
end)

print("[CrewHealthDisplay] Lua script initialized.")
print("[CrewHealthDisplay] Version " .. ModVersion .. ".")
