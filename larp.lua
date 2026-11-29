local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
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
local equipped, favourites, instances, pending = {}, {}, {}, {}
local hiddenMeshes = type(preferences.hiddenMeshes) == "table" and preferences.hiddenMeshes or {}
local meshOriginal = setmetatable({}, {__mode="k"})
local function restoreList(source, target, limit)
    if type(source) ~= "table" then return end
    for _, item in ipairs(source) do
        if #target >= limit then break end
        if type(item) == "table" and tonumber(item.id) and type(item.name) == "string" then
            table.insert(target, {id=tonumber(item.id), name=item.name})
        end
    end
end
restoreList(preferences.equipped, equipped, 16)
restoreList(preferences.favourites, favourites, 1000)
local function savePreferences()
    local data = {korblox=korblox, headless=headless, equipped=equipped, favourites=favourites, hiddenMeshes=hiddenMeshes}
    env.LarpPreferences = data
    if type(writefile) == "function" then
        pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(data)) end)
    end
end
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
local MarketplaceService = game:GetService("MarketplaceService")
local verified = {}
local function indexOf(list, id)
    for i, item in ipairs(list) do if item.id == id then return i end end
end
local function verify(id)
    if verified[id] then return verified[id] end
    local ok, info = pcall(function() return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset) end)
    if not ok or not info or not info.Creator then return nil end
    local creator = info.Creator
    if tonumber(creator.CreatorTargetId or creator.Id) ~= 1 or not tostring(creator.CreatorType):match("User$") then return nil end
    -- Accept modern collectible metadata as well as legacy limited and off-sale flags.
    if not (info.IsLimited or info.IsLimitedUnique or info.IsForSale ~= true or info.CollectibleItemId) then return nil end
    local allowed = {[8]=true,[41]=true,[42]=true,[43]=true,[44]=true,[45]=true,[46]=true,[47]=true}
    if not allowed[info.AssetTypeId] then return nil end
    verified[id] = {id=id,name=info.Name}
    return verified[id]
end
local templates={}
local function clearItems()
    for _, item in pairs(instances) do item:Destroy() end
    table.clear(instances)
    table.clear(pending)
end
local function applyMeshVisibility(id)
    local accessory=instances[id]
    if not accessory then return end
    local hidden=hiddenMeshes[tostring(id)] == true
    for _, obj in ipairs(accessory:GetDescendants()) do
        if obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture") then
            if hidden then
                if meshOriginal[obj]==nil then meshOriginal[obj]=obj.Transparency end
                obj.Transparency=1
            elseif meshOriginal[obj]~=nil then
                obj.Transparency=meshOriginal[obj]
                meshOriginal[obj]=nil
            end
        end
    end
end
local function equipItem(item)
    local id = item.id
    if instances[id] or pending[id] or not alive then return false end
    local token = {}
    pending[id] = token
    local current = character
    local function valid()
        return alive and character == current and pending[id] == token and indexOf(equipped,id) ~= nil
    end
    local accessory
    local ok = pcall(function()
        if not verify(id) or not valid() then return end
        if templates[id] then accessory=templates[id]:Clone() else
        local objects = game:GetObjects("rbxassetid://" .. id)
        for _, root in ipairs(objects) do
            local candidate = root:IsA("Accessory") and root or root:FindFirstChildWhichIsA("Accessory",true)
            if candidate and not accessory then accessory = candidate:Clone() end
            root:Destroy()
        end
        if accessory and alive then templates[id]=accessory:Clone() end
        end
        if not accessory or not valid() then return end
        local handle = accessory:FindFirstChild("Handle")
        if not handle or not handle:IsA("BasePart") then return end
        for _, obj in ipairs(accessory:GetDescendants()) do
            if obj:IsA("LuaSourceContainer") then obj:Destroy()
            elseif obj:IsA("BasePart") then
                obj.Anchored=false obj.CanCollide=false obj.CanTouch=false obj.CanQuery=false obj.Massless=true
            end
        end
        local target, source
        for _, att in ipairs(handle:GetChildren()) do
            if att:IsA("Attachment") then
                for _, part in ipairs(current:GetChildren()) do
                    if part:IsA("BasePart") then
                        local match=part:FindFirstChild(att.Name)
                        if match and match:IsA("Attachment") then target=match source=att break end
                    end
                end
            end
            if target then break end
        end
        local part=target and target.Parent or current:FindFirstChild("Head")
        if not part then return end
        local c0=target and target.CFrame or CFrame.new(0,part.Size.Y/2,0)
        local c1=source and source.CFrame or accessory.AttachmentPoint
        local old=handle:FindFirstChild("AccessoryWeld")
        if old then old:Destroy() end
        handle.CFrame=part.CFrame*c0*c1:Inverse()
        local weld=Instance.new("Weld")
        weld.Name="AccessoryWeld" weld.Part0=part weld.Part1=handle weld.C0=c0 weld.C1=c1 weld.Parent=handle
        accessory.Name="CosmeticUI_Item_"..id
        accessory.Parent=current
        instances[id]=accessory
        applyMeshVisibility(id)
        local clips = {}
        local name = string.lower(item.name or "")
        local maximum = string.find(name,"witch",1,true) and 15 or 20
        for _, obj in ipairs(accessory:GetDescendants()) do
            if obj:IsA("Sound") and obj.SoundId ~= "" then
                if obj.Looped then
                    pcall(function() obj:Play() end)
                else
                    table.insert(clips,obj)
                end
            end
        end
        if #clips>0 then
            task.spawn(function()
                while alive and instances[id]==accessory and accessory.Parent do
                    local clip=clips[math.random(1,#clips)]
                    pcall(function()
                        for _, other in ipairs(clips) do
                            if other.Parent then other:Stop() end
                        end
                        if clip.Parent then clip.TimePosition=0 clip:Play() end
                    end)
                    task.wait(math.random(5,maximum))
                    while alive and instances[id]==accessory and clip.Parent and clip.Playing do
                        task.wait(0.5)
                    end
                end
            end)
        end
    end)
    if pending[id]==token then pending[id]=nil end
    if accessory and instances[id]~=accessory then accessory:Destroy() end
    return ok and instances[id]~=nil
end
local function applyItems()
    for _, item in ipairs(table.clone(equipped)) do
        if alive then equipItem(item) task.wait(0.1) end
    end
end
gui = Instance.new("ScreenGui")
gui.Name = "CosmeticUI"
gui.ResetOnSpawn = false
gui.Enabled = not autoHidden
gui.Parent = playerGui
local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(360, 178)
frame.Position = UDim2.new(0.5, -180, 0.5, -89)
frame.BackgroundColor3 = Color3.fromRGB(17, 17, 17)
frame.BorderSizePixel = 0
frame.Active = true
frame.ClipsDescendants = true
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
    toggle.Position = UDim2.fromOffset(308, y + 4)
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
local headlessRow = createToggle("headless", 82, function(value) headless = value savePreferences() applyHeadless() end)
local function button(parent, title, x,y,w,h)
    local b=Instance.new("TextButton")
    b.Text=title b.Font=Enum.Font.Gotham b.TextSize=11
    b.TextColor3=Color3.fromRGB(210,210,210)
    b.BackgroundColor3=Color3.fromRGB(35,35,35)
    b.Position=UDim2.fromOffset(x,y) b.Size=UDim2.fromOffset(w,h)
    b.AutoButtonColor=false b.Parent=parent round(b,6)
    return b
end
local catalogueOpen=false
local catalogueButton=button(frame,"catalogue",16,126,328,36)
local back=button(frame,"< back",16,10,58,24)
local search=Instance.new("TextBox")
search.Position=UDim2.fromOffset(16,46) search.Size=UDim2.fromOffset(328,30)
search.BackgroundColor3=Color3.fromRGB(30,30,30)
search.TextColor3=Color3.fromRGB(230,230,230)
search.PlaceholderText="search accessories..."
search.PlaceholderColor3=Color3.fromRGB(125,125,125)
search.Text="" search.TextSize=12 search.Font=Enum.Font.Gotham
search.ClearTextOnFocus=false search.Parent=frame round(search,6)
local tabs={button(frame,"search",16,84,104,28),button(frame,"favourites",128,84,104,28),button(frame,"equipped",240,84,104,28)}
local status=label("",16,185,208,20,10,Color3.fromRGB(150,150,150))
local scroll=Instance.new("ScrollingFrame")
scroll.Position=UDim2.fromOffset(16,136) scroll.Size=UDim2.fromOffset(328,288)
scroll.BackgroundTransparency=1 scroll.BorderSizePixel=0 scroll.ScrollBarThickness=3
scroll.CanvasSize=UDim2.new() scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
scroll.Parent=frame
local layout=Instance.new("UIListLayout") layout.Padding=UDim.new(0,4) layout.Parent=scroll
local mode=0
local results={}
local searchCache={}
local knownItems={}
local generation=0
local message=""
local focused=false
local searchTimer=0
local render
render=function()
    for _, child in ipairs(scroll:GetChildren()) do if child~=layout then child:Destroy() end end
    for i,b in ipairs(tabs) do b.BackgroundColor3=i==mode and Color3.fromRGB(65,65,65) or Color3.fromRGB(35,35,35) end
    local open = catalogueOpen
    scroll.Visible=open
    frame.Size=UDim2.fromOffset(360,open and 440 or 178)
    
    status.Position=UDim2.fromOffset(16,112)
    status.Visible=open
    search.Visible=open
    back.Visible=open
    catalogueButton.Visible=not open
    header.Text=open and "catalogue" or "appearance"
    header.Position=UDim2.fromOffset(open and 88 or 16,10)
    header.Size=UDim2.fromOffset(open and 256 or 328,24)
    for _, row in ipairs({korbloxRow,headlessRow}) do row.label.Visible=not open row.button.Visible=not open end
    for _, b in ipairs(tabs) do b.Visible=open end
    status.Text=tostring(#equipped).."/16 equipped"..(message~="" and " | "..message or "")
    if not open then return end
    local list=mode==1 and results or mode==2 and favourites or equipped
    for _, item in ipairs(list) do
        local row=Instance.new("Frame") row.Size=UDim2.new(1,-5,0,56)
        row.BackgroundColor3=Color3.fromRGB(25,25,25) row.Parent=scroll round(row,6)
        local image=Instance.new("ImageLabel") image.Size=UDim2.fromOffset(48,48)
        image.Position=UDim2.fromOffset(3,3) image.BackgroundTransparency=1
        image.Image="rbxthumb://type=Asset&id="..item.id.."&w=150&h=150" image.Parent=row
        local name=Instance.new("TextLabel") name.BackgroundTransparency=1
        name.Position=UDim2.fromOffset(58,2) name.Size=UDim2.fromOffset(135,52)
        name.Text=item.name name.TextWrapped=true name.TextSize=12 name.Font=Enum.Font.Gotham
        name.TextColor3=Color3.fromRGB(220,220,220) name.TextXAlignment=Enum.TextXAlignment.Left name.Parent=row
        local fav=button(row,indexOf(favourites,item.id) and "★" or "☆",198,8,36,40)
        local hide=button(row,"",239,8,36,40)
        hide.BackgroundColor3=hiddenMeshes[tostring(item.id)] and Color3.fromRGB(75,75,75) or Color3.fromRGB(35,35,35)
        hide.Activated:Connect(function()
            local key=tostring(item.id)
            hiddenMeshes[key]=not hiddenMeshes[key] or nil
            applyMeshVisibility(item.id)
            savePreferences() render()
        end)
        local eq=button(row,indexOf(equipped,item.id) and "−" or "+",280,8,36,40)
        local function hover(b,color)
            b.TextSize=22
            local normal=b.TextColor3
            b.MouseEnter:Connect(function() b.TextColor3=color end)
            b.MouseLeave:Connect(function() b.TextColor3=normal end)
        end
        hover(fav,Color3.fromRGB(255,215,70))
        hover(eq,Color3.fromRGB(75,235,125))
        local function eyePart(w,h,x,y,radius)
            local p=Instance.new("Frame")
            p.Size=UDim2.fromOffset(w,h) p.Position=UDim2.fromOffset(x,y)
            p.BackgroundColor3=Color3.fromRGB(210,210,210) p.BorderSizePixel=0
            p.Parent=hide round(p,radius) return p
        end
        local outline=eyePart(22,14,7,13,9)
        outline.BackgroundTransparency=1
        local edge=Instance.new("UIStroke") edge.Color=Color3.fromRGB(210,210,210) edge.Thickness=1.5 edge.Parent=outline
        eyePart(6,6,15,17,3)
        if hiddenMeshes[tostring(item.id)] then
            local slash=eyePart(26,2,5,19,1) slash.Rotation=-45
        end
        fav.Activated:Connect(function()
            local i=indexOf(favourites,item.id)
            if i then table.remove(favourites,i) else table.insert(favourites,item) end
            savePreferences() render()
        end)
        eq.Activated:Connect(function()
            local i=indexOf(equipped,item.id)
            if i then
                table.remove(equipped,i) pending[item.id]=nil
                if instances[item.id] then instances[item.id]:Destroy() instances[item.id]=nil end
                message="" savePreferences() render()
            elseif #equipped<16 then
                table.insert(equipped,item) message="loading..." savePreferences() render()
                task.spawn(function()
                    local success=equipItem(item)
                    if not alive then return end
                    message=success and "" or "asset unavailable"
                    render()
                end)
            else message="limit reached" render() end
        end)
    end
end
local function runSearch()
    generation+=1
    local g=generation
    mode=1 results={} message="searching..." render()
    local query=search.Text
    if not catalogueOpen or not query:match("%S") then mode=1 message="" render() return end
    local key=string.lower(query)
    local aliases={ghostdeeri="Ghosdeeri",shedletseker="Shedletsekkar",shedletsekkar="Shedletsekkar"}
    query=aliases[key] or query
    local direct=tonumber(query) or tonumber(query:match("catalog/(%d+)"))
    if string.lower(query)=="ghostly pumpkin head" then direct=84271337813105 end
    if direct then
        task.spawn(function()
            local item=verify(direct)
            if alive and g==generation then results=item and {item} or {} message=item and "" or "asset unavailable" render() end
        end)
        return
    end
    if searchCache[key] then results=table.clone(searchCache[key]) message="" render() return end
    for _, item in pairs(knownItems) do if string.find(string.lower(item.name),key,1,true) then table.insert(results,item) end end
    render()
    task.spawn(function()
        local ok, err=pcall(function()
            local params=CatalogSearchParams.new()
            params.SearchKeyword=query
            params.CreatorName="Roblox"
            pcall(function() params.CreatorType=Enum.CreatorType.User end)
            params.AssetTypes={Enum.AvatarAssetType.Hat,Enum.AvatarAssetType.HairAccessory,Enum.AvatarAssetType.FaceAccessory,Enum.AvatarAssetType.NeckAccessory,Enum.AvatarAssetType.ShoulderAccessory,Enum.AvatarAssetType.FrontAccessory,Enum.AvatarAssetType.BackAccessory,Enum.AvatarAssetType.WaistAccessory}
            -- Include both collectibles and off-sale accessories.
            params.IncludeOffSale=true
            local pages=game:GetService("AvatarEditorService"):SearchCatalog(params)
            local pageCount=0
            repeat
                pageCount+=1
                for _, entry in ipairs(pages:GetCurrentPage()) do
                    if not alive or g~=generation then return end
                    local id=tonumber(entry.Id)
                    local item=id and verify(id)
                    task.wait()
                    if item then knownItems[id]=item end
                    if item and not indexOf(results,id) then table.insert(results,item) end
                end
                if not alive or g~=generation then return end
                if mode==1 then render() end
                if pages.IsFinished or pageCount>=10 or #results>=30 then break end
                pages:AdvanceToNextPageAsync()
            until false
        end)
        if alive and g==generation then
            if ok then searchCache[key]=table.clone(results) end
            message=ok and (#results==0 and "no matches" or "") or "search unavailable"
            render()
        end
    end)
end
for i,b in ipairs(tabs) do connect(b.Activated,function()
    if i==1 then mode=1 message="" render() search:CaptureFocus() return end
    generation+=1 mode=i message="" render()
end) end
connect(search.Focused,function() focused=true if search.Text:match("%S") then runSearch() end end)
connect(search:GetPropertyChangedSignal("Text"),function()
    searchTimer+=1 generation+=1
    local token=searchTimer
    if not focused then return end
    task.delay(0.12,function()
        if alive and focused and token==searchTimer then runSearch() end
    end)
end)
connect(search.FocusLost,function() focused=false end)
connect(catalogueButton.Activated,function() catalogueOpen=true mode=1 message="" render() end)
connect(back.Activated,function() catalogueOpen=false generation+=1 searchTimer+=1 focused=false search:ReleaseFocus() message="" render() end)
render()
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
task.spawn(function()
    while alive do
        applyHiddenAccessory()
        task.wait(0.5)
    end
end)
connect(player.CharacterAdded, function(newCharacter)
    if not alive then return end
    clearKorblox()
    restore("Headless")
    restoreAccessories()
    clearItems()
    character = newCharacter
    saved = {}
    character:WaitForChild("Head", 10)
    character:WaitForChild("Right Leg", 5)
    task.wait(0.5)
    if not alive or character ~= newCharacter then return end
    applyKorblox()
    applyHeadless()
    task.spawn(applyItems)
    applyHiddenAccessory()
end)
local function cleanup()
    if not alive then return end
    alive = false
    clearItems()
    for _, template in pairs(templates) do template:Destroy() end
    table.clear(templates)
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
korbloxRow.set(korblox, false)
headlessRow.set(headless, false)
task.spawn(function()
    if alive then applyKorblox() end
    if alive then applyHeadless() end
    if alive then applyItems() end
end)
task.spawn(function()
    identifyAccessory()
    if alive then applyHiddenAccessory() end
end)
