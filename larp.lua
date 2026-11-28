local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local env = getgenv and getgenv() or _G
local SESSION_KEY = "CosmeticUI_Session"
local HttpService = game:GetService("HttpService")
local SETTINGS_FILE = "larp_settings.json"
local autoHidden = env.LarpAutoHidden == true
env.LarpAutoHidden = nil
local preferences = type(env.LarpPreferences) == "table" and env.LarpPreferences or {}
if type(readfile) == "function" then
    pcall(function()
        local decoded = HttpService:JSONDecode(readfile(SETTINGS_FILE))
        if type(decoded) == "table" then preferences = decoded end
    end)
end
if type(env[SESSION_KEY]) == "function" then
    pcall(env[SESSION_KEY])
    env[SESSION_KEY] = nil
end
local oldGui = playerGui:FindFirstChild("CosmeticUI")
if oldGui then oldGui:Destroy() end
RunService:UnbindFromRenderStep("CosmeticUI_Headless")
RunService:UnbindFromRenderStep("CosmeticUI_HiddenAccessory")
local character = player.Character or player.CharacterAdded:Wait()
local korblox, headless, alive = false, false, true
local saved, connections, korbloxObjects, hiddenParts, accessoryNames = {}, {}, {}, {}, {}
local KORBLOX_ASSET = "rbxassetid://139607718"
local TARGET_ASSET_ID = 122679841619004
local korbloxTemplate, gui
local hornsEnabled = false
local hornsTemplate, hornsInstance
local hornsGeneration = 0
local hornColour = nil
local function savePreferences()
    local data = {korblox = korblox, headless = headless, horns = hornsEnabled, colour = hornColour or ""}
    env.LarpPreferences = data
    if type(writefile) == "function" then
        pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(data)) end)
    end
end
local hornOriginal = {}
local function connect(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(connections, connection)
    return connection
end
local function restore(key)
    for object, properties in pairs(saved[key] or {}) do
        for property, value in pairs(properties) do
            pcall(function() object[property] = value end)
        end
    end
    saved[key] = {}
end
local function change(key, object, property, value)
    saved[key] = saved[key] or {}
    saved[key][object] = saved[key][object] or {}
    if saved[key][object][property] == nil then
        saved[key][object][property] = object[property]
    end
    object[property] = value
end
local function loadKorblox()
    if korbloxTemplate then return korbloxTemplate end
    local success, objects = pcall(function() return game:GetObjects(KORBLOX_ASSET) end)
    if not success or not objects then return nil end
    for _, root in ipairs(objects) do
        local candidates = {root}
        for _, object in ipairs(root:GetDescendants()) do table.insert(candidates, object) end
        if alive and not korbloxTemplate then
            for _, object in ipairs(candidates) do
                if object:IsA("CharacterMesh") or object:IsA("MeshPart") or object:IsA("SpecialMesh") then
                    korbloxTemplate = object:Clone()
                    break
                end
            end
        end
        root:Destroy()
    end
    return korbloxTemplate
end
local function clearKorblox()
    for _, object in ipairs(korbloxObjects) do pcall(function() object:Destroy() end) end
    table.clear(korbloxObjects)
    restore("Korblox")
end
local function applyKorblox()
    clearKorblox()
    if not alive or not korblox then return end
    local currentCharacter = character
    local leg = currentCharacter:FindFirstChild("Right Leg")
    if not leg then return end
    local oldMesh = leg:FindFirstChild("KorbloxMesh")
    if oldMesh then oldMesh:Destroy() end
    local template = loadKorblox()
    if not template then warn("Unable to load Korblox asset.") return end
    if not alive or not korblox or character ~= currentCharacter or not leg.Parent then return end
    if template:IsA("CharacterMesh") then
        for _, object in ipairs(character:GetChildren()) do
            if object:IsA("CharacterMesh") and object.BodyPart == Enum.BodyPart.RightLeg then
                change("Korblox", object, "Parent", nil)
            end
        end
        local mesh = template:Clone()
        mesh.Name = "KorbloxMesh"
        mesh.BodyPart = Enum.BodyPart.RightLeg
        mesh.Parent = character
        table.insert(korbloxObjects, mesh)
    elseif template:IsA("MeshPart") then
        local mesh = template:Clone()
        mesh.Name = "KorbloxMesh"
        mesh.Anchored = false
        mesh.CanCollide = false
        mesh.CanTouch = false
        mesh.CanQuery = false
        mesh.Massless = true
        mesh.CastShadow = false
        mesh.Transparency = 0
        mesh.LocalTransparencyModifier = 0
        mesh.CFrame = leg.CFrame * CFrame.new(0, (leg.Size.Y - mesh.Size.Y) / 2 + 0.22, 0)
        mesh.Parent = character
        local weld = Instance.new("WeldConstraint")
        weld.Part0 = leg
        weld.Part1 = mesh
        weld.Parent = mesh
        change("Korblox", leg, "Transparency", 1)
        table.insert(korbloxObjects, mesh)
    elseif template:IsA("SpecialMesh") then
        local mesh = template:Clone()
        mesh.Name = "KorbloxMesh"
        mesh.Offset = mesh.Offset + Vector3.new(0, 0.22, 0)
        mesh.Parent = leg
        table.insert(korbloxObjects, mesh)
    end
end
local function enforceHeadless()
    if not alive or not headless then return end
    local head = character:FindFirstChild("Head")
    if not head then return end
    change("Headless", head, "Transparency", 1)
    change("Headless", head, "LocalTransparencyModifier", 1)
    for _, object in ipairs(head:GetDescendants()) do
        if object:IsA("Decal") or object:IsA("Texture") then change("Headless", object, "Transparency", 1) end
    end
end
local function applyHeadless()
    restore("Headless")
    if headless then enforceHeadless() end
end
local function identifyAccessory()
    local success, objects = pcall(function() return game:GetObjects("rbxassetid://" .. TARGET_ASSET_ID) end)
    if not success or not objects then return end
    for _, root in ipairs(objects) do
        if root:IsA("Accessory") then accessoryNames[root.Name] = true end
        for _, object in ipairs(root:GetDescendants()) do
            if object:IsA("Accessory") then accessoryNames[object.Name] = true end
        end
        root:Destroy()
    end
end
local function isTargetAccessory(accessory)
    if not accessory:IsA("Accessory") then return false end
    if accessoryNames[accessory.Name] then return true end
    local success, assetId = pcall(function() return accessory.SourceAssetId end)
    return success and assetId == TARGET_ASSET_ID
end
local function hideAccessory(accessory)
    if not isTargetAccessory(accessory) then return end
    for _, object in ipairs(accessory:GetDescendants()) do
        if object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam") or object:IsA("Fire") or object:IsA("Smoke") or object:IsA("Sparkles") or object:IsA("Light") then
            if hiddenParts[object] == nil then
                hiddenParts[object] = {Enabled = object.Enabled}
            end
            if object.Enabled then
                object.Enabled = false
                if object:IsA("ParticleEmitter") or object:IsA("Trail") then object:Clear() end
            end
        elseif object:IsA("BasePart") or object:IsA("Decal") or object:IsA("Texture") then
            if hiddenParts[object] == nil then
                hiddenParts[object] = {Transparency = object.Transparency}
                if object:IsA("BasePart") then hiddenParts[object].LocalTransparencyModifier = object.LocalTransparencyModifier end
            end
            object.Transparency = 1
            if object:IsA("BasePart") then object.LocalTransparencyModifier = 1 end
        end
    end
end
local function restoreAccessories()
    for object, properties in pairs(hiddenParts) do
        if object.Parent then
            for property, value in pairs(properties) do pcall(function() object[property] = value end) end
        end
    end
    table.clear(hiddenParts)
end
local function applyHiddenAccessory()
    if not alive or not character then return end
    for _, accessory in ipairs(character:GetChildren()) do hideAccessory(accessory) end
end
local function applyHornColour()
    if not hornsInstance then return end
    for _, object in ipairs(hornsInstance:GetDescendants()) do
        local props
        if object:IsA("MeshPart") then
            props = {"Color", "TextureID"}
        elseif object:IsA("BasePart") then
            props = {"Color"}
        elseif object:IsA("SpecialMesh") then
            props = {"TextureId", "VertexColor"}
        elseif object:IsA("SurfaceAppearance") then
            props = {"Parent"}
        elseif object:IsA("Decal") or object:IsA("Texture") then
            props = {"Transparency"}
        end
        if props and not hornOriginal[object] then
            hornOriginal[object] = {}
            for _, prop in ipairs(props) do hornOriginal[object][prop] = object[prop] end
        end
    end
    for object, props in pairs(hornOriginal) do
        for prop, value in pairs(props) do object[prop] = value end
        if hornColour then
            local colour = hornColour == "black" and Color3.fromRGB(0,0,0) or Color3.fromRGB(255,255,255)
            if object:IsA("MeshPart") then
                object.TextureID = ""
                object.Color = colour
            elseif object:IsA("BasePart") then
                object.Color = colour
            elseif object:IsA("SpecialMesh") then
                object.TextureId = ""
                object.VertexColor = Vector3.new(1,1,1)
            elseif object:IsA("SurfaceAppearance") then
                object.Parent = nil
            elseif object:IsA("Decal") or object:IsA("Texture") then
                object.Transparency = 1
            end
        end
    end
end

local function clearHorns()
    for object, props in pairs(hornOriginal) do
        if object:IsA("SurfaceAppearance") and not object.Parent then
            object:Destroy()
        end
    end
    table.clear(hornOriginal)
    hornsGeneration += 1
    if hornsInstance then
        hornsInstance:Destroy()
        hornsInstance = nil
    end
end

local function applyHorns()
    clearHorns()
    if not alive or not hornsEnabled then return end
    local generation = hornsGeneration
    local currentCharacter = character
    local head = currentCharacter:FindFirstChild("Head")
    if not head then return end

    if not hornsTemplate then
        local ok, objects = pcall(function()
            return game:GetObjects("rbxassetid://1744060292")
        end)
        if not ok or not objects then
            warn("Unable to load poisoned horns.")
            return
        end
        for _, root in ipairs(objects) do
            local accessory = root:IsA("Accessory") and root or root:FindFirstChildWhichIsA("Accessory", true)
            if accessory and alive and not hornsTemplate then
                hornsTemplate = accessory:Clone()
            end
            root:Destroy()
        end
    end

    if not alive or not hornsEnabled or generation ~= hornsGeneration or character ~= currentCharacter then return end
    if not hornsTemplate then warn("Poisoned horns accessory unavailable.") return end

    local accessory = hornsTemplate:Clone()
    local handle = accessory:FindFirstChild("Handle")
    if not handle or not handle:IsA("BasePart") then accessory:Destroy() return end
    for _, object in ipairs(accessory:GetDescendants()) do
        if object:IsA("BasePart") then
            object.Anchored = false
            object.CanCollide = false
            object.CanTouch = false
            object.CanQuery = false
            object.Massless = true
        end
    end
    local source, target
    for _, attachment in ipairs(handle:GetChildren()) do
        if attachment:IsA("Attachment") then
            local match = head:FindFirstChild(attachment.Name)
            if match and match:IsA("Attachment") then
                source, target = attachment, match
                break
            end
        end
    end
    local c0 = target and target.CFrame or CFrame.new(0, head.Size.Y / 2, 0)
    local c1 = source and source.CFrame or accessory.AttachmentPoint
    local existing = handle:FindFirstChild("AccessoryWeld")
    if existing then existing:Destroy() end
    handle.CFrame = head.CFrame * c0 * c1:Inverse()
    local weld = Instance.new("Weld")
    weld.Name = "AccessoryWeld"
    weld.Part0 = head
    weld.Part1 = handle
    weld.C0 = c0
    weld.C1 = c1
    weld.Parent = handle
    accessory.Name = "CosmeticUI_PoisonedHorns"
    accessory.Parent = currentCharacter
    hornsInstance = accessory
    applyHornColour()
end

gui = Instance.new("ScreenGui")
gui.Name = "CosmeticUI"
gui.ResetOnSpawn = false
gui.Enabled = not autoHidden
gui.Parent = playerGui
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(240, 156)
frame.Position = UDim2.new(0.5, -120, 0.5, -78)
frame.BackgroundColor3 = Color3.fromRGB(17, 17, 17)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui
local function round(object, radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = object
end
round(frame, 8)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(45, 45, 45)
stroke.Thickness = 1
stroke.Parent = frame
local function label(text, x, y, width, height, size, color)
    local object = Instance.new("TextLabel")
    object.BackgroundTransparency = 1
    object.Position = UDim2.fromOffset(x, y)
    object.Size = UDim2.fromOffset(width, height)
    object.Font = Enum.Font.Gotham
    object.Text = text
    object.TextSize = size
    object.TextColor3 = color
    object.TextXAlignment = Enum.TextXAlignment.Left
    object.Parent = frame
    return object
end
local header = label("appearance", 16, 10, 208, 24, 15, Color3.fromRGB(240, 240, 240))
header.Active = true
local function createToggle(name, y, callback)
    local rowLabel = label(name, 16, y, 150, 28, 13, Color3.fromRGB(210, 210, 210))
    local enabled = false
    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.fromOffset(36, 20)
    toggle.Position = UDim2.fromOffset(188, y + 4)
    toggle.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    toggle.Text = ""
    toggle.AutoButtonColor = false
    toggle.Parent = frame
    round(toggle, 10)
    local knob = Instance.new("Frame")
    knob.Size = UDim2.fromOffset(14, 14)
    knob.Position = UDim2.fromOffset(3, 3)
    knob.BackgroundColor3 = Color3.fromRGB(150, 150, 150)
    knob.Parent = toggle
    round(knob, 7)
    local function setEnabled(value, notify)
        enabled = value
        toggle.BackgroundColor3 = enabled and Color3.fromRGB(210, 210, 210) or Color3.fromRGB(45, 45, 45)
        knob.BackgroundColor3 = enabled and Color3.fromRGB(25, 25, 25) or Color3.fromRGB(150, 150, 150)
        knob.Position = UDim2.fromOffset(enabled and 19 or 3, 3)
        if notify then callback(enabled) end
    end
    connect(toggle.Activated, function()
        if alive then setEnabled(not enabled, true) end
    end)
    return {label = rowLabel, button = toggle, set = setEnabled}
end
local korbloxRow = createToggle("korblox", 46, function(value) korblox = value savePreferences() applyKorblox() end)
local hornsRow = createToggle("poisoned horns", 82, function(value) hornsEnabled = value savePreferences() applyHorns() end)
local headlessRow = createToggle("headless", 118, function(value) headless = value savePreferences() applyHeadless() end)
local blackRow, whiteRow
blackRow = createToggle("black", 118, function(value)
    if value then
        whiteRow.set(false, false)
        hornColour = "black"
    else
        hornColour = nil
    end
    savePreferences()
    applyHornColour()
end)
whiteRow = createToggle("white", 150, function(value)
    if value then
        blackRow.set(false, false)
        hornColour = "white"
    else
        hornColour = nil
    end
    savePreferences()
    applyHornColour()
end)
local arrow = Instance.new("TextButton")
arrow.Size = UDim2.fromOffset(24, 24)
arrow.Position = UDim2.fromOffset(156, 84)
arrow.BackgroundTransparency = 1
arrow.TextColor3 = Color3.fromRGB(150,150,150)
arrow.Font = Enum.Font.Gotham
arrow.TextSize = 14
arrow.Text = ""
arrow.ZIndex = 5
local chevron = Instance.new("Frame")
chevron.Size = UDim2.fromOffset(8, 8)
chevron.Position = UDim2.new(0.5, -4, 0.5, -6)
chevron.BackgroundTransparency = 1
chevron.ZIndex = 6
chevron.Parent = arrow
for _, angle in ipairs({45, -45}) do
    local line = Instance.new("Frame")
    line.Size = UDim2.fromOffset(7, 2)
    line.Position = UDim2.fromOffset(angle == 45 and -2 or 3, 5)
    line.Rotation = angle
    line.BorderSizePixel = 0
    line.BackgroundColor3 = Color3.fromRGB(210,210,210)
    line.ZIndex = 7
    line.Parent = chevron
end
arrow.AutoButtonColor = false
arrow.Parent = frame
local expanded = false
local function layoutColours()
    chevron.Rotation = expanded and 180 or 0
    frame.Size = UDim2.fromOffset(240, expanded and 220 or 156)
    for _, row in ipairs({blackRow, whiteRow}) do
        row.label.Visible = expanded
        row.button.Visible = expanded
    end
    blackRow.label.Position = UDim2.fromOffset(30,118)
    whiteRow.label.Position = UDim2.fromOffset(30,150)
    headlessRow.label.Position = UDim2.fromOffset(16,expanded and 182 or 118)
    headlessRow.button.Position = UDim2.fromOffset(188,expanded and 186 or 122)
end
connect(arrow.Activated, function()
    expanded = not expanded
    layoutColours()
end)
layoutColours()
local dragging = false
local dragStart, startPosition
connect(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position
    end
end)
connect(UIS.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
    end
end)
connect(UIS.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)
connect(UIS.InputBegan, function(input, processed)
    if processed or not alive then return end
    if input.KeyCode == Enum.KeyCode.LeftBracket then
        gui.Enabled = not gui.Enabled
        dragging = false
    end
end)
RunService:BindToRenderStep("CosmeticUI_Headless", Enum.RenderPriority.Camera.Value + 1, function() enforceHeadless() end)
RunService:BindToRenderStep("CosmeticUI_HiddenAccessory", Enum.RenderPriority.Camera.Value + 2, function() applyHiddenAccessory() end)
connect(player.CharacterAdded, function(newCharacter)
    if not alive then return end
    clearKorblox()
    restore("Headless")
    restoreAccessories()
    clearHorns()
    character = newCharacter
    saved = {}
    character:WaitForChild("Head", 10)
    character:WaitForChild("Right Leg", 5)
    task.wait(0.5)
    if not alive or character ~= newCharacter then return end
    applyKorblox()
    applyHeadless()
    applyHorns()
    applyHiddenAccessory()
end)
local function cleanup()
    if not alive then return end
    alive = false
    hornsEnabled = false
    clearHorns()
    if hornsTemplate then hornsTemplate:Destroy() hornsTemplate = nil end
    korblox = false
    headless = false
    dragging = false
    RunService:UnbindFromRenderStep("CosmeticUI_Headless")
    RunService:UnbindFromRenderStep("CosmeticUI_HiddenAccessory")
    for _, connection in ipairs(connections) do connection:Disconnect() end
    table.clear(connections)
    clearKorblox()
    restore("Headless")
    restoreAccessories()
    if korbloxTemplate then korbloxTemplate:Destroy() korbloxTemplate = nil end
    if env[SESSION_KEY] == cleanup then env[SESSION_KEY] = nil end
    if gui and gui.Parent then gui:Destroy() end
end
env[SESSION_KEY] = cleanup
connect(gui.Destroying, cleanup)
local queued = false
connect(player.OnTeleport, function(state)
    if state == Enum.TeleportState.Failed then queued = false return end
    if state ~= Enum.TeleportState.Started or queued or not alive then return end
    local queue = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
    if type(queue) ~= "function" then return end
    savePreferences()
    local snapshot = HttpService:JSONEncode(env.LarpPreferences)
    local code = string.format([[
        if not game:IsLoaded() then game.Loaded:Wait() end
        if game.PlaceId ~= %d and (%d == 0 or game.GameId ~= %d) then return end
        local env = getgenv and getgenv() or _G
        env.LarpAutoHidden = true
        env.LarpPreferences = game:GetService("HttpService"):JSONDecode(%q)
        loadstring(game:HttpGet("https://raw.githubusercontent.com/bIoodling/blood/main/larp.lua?t=" .. tostring(os.time()), true))()
    ]], game.PlaceId, game.GameId, game.GameId, snapshot)
    queued = pcall(queue, code)
end)
korblox = preferences.korblox == true
headless = preferences.headless == true
hornsEnabled = preferences.horns == true
hornColour = (preferences.colour == "black" or preferences.colour == "white") and preferences.colour or nil
korbloxRow.set(korblox, false)
headlessRow.set(headless, false)
hornsRow.set(hornsEnabled, false)
blackRow.set(hornColour == "black", false)
whiteRow.set(hornColour == "white", false)
task.spawn(function()
    if alive then applyKorblox() end
    if alive then applyHeadless() end
    if alive then applyHorns() end
end)
task.spawn(function()
    identifyAccessory()
    if alive then applyHiddenAccessory() end
end)
