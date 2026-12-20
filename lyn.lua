local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local Camera = Workspace.CurrentCamera

local targetParent = (gethui and gethui()) or CoreGui
local oldGui = targetParent:FindFirstChild("LieuNhuYenGui_Pro")
if oldGui then oldGui:Destroy() end

local ScriptActive = true
local HitboxEnabled = false
local EspEnabled = false
local AutoFireEnabled = false
local SpinBotEnabled = false
local SpeedEnabled = false
local FlyEnabled = false
local AimSkillEnabled = false
local FixLagLevel = 0
local MenuVisible = true

local HitboxSquareSize = Vector3.new(20, 20, 20)
local NormalHeadSize = Vector3.new(2, 1, 1)
local NormalSpeed = 16
local CustomSpeed = 50
local SpinSpeed = 50
local FlySpeed = 50
local AimMaxDistance = 600
local AimPrediction = 0.13

local CachedAimPart = nil
local CachedAimPos = nil

local TOGGLE_HITBOX_KEY = Enum.KeyCode.G
local TOGGLE_ESP_KEY = Enum.KeyCode.H
local TOGGLE_AUTOFIRE_KEY = Enum.KeyCode.Quote
local TOGGLE_SPIN_KEY = Enum.KeyCode.K
local TOGGLE_SPEED_KEY = Enum.KeyCode.L
local TOGGLE_FLY_KEY = Enum.KeyCode.M
local TOGGLE_FIXLAG_KEY = Enum.KeyCode.N
local TOGGLE_AIMSKILL_KEY = Enum.KeyCode.V
local TOGGLE_GUI_KEY = Enum.KeyCode.Insert

pcall(function()
    for _, conn in ipairs(getconnections(LocalPlayer.Idled)) do
        conn:Disable()
    end
end)

local function isTarget(character)
    if not character or not character:IsA("Model") then return false end
    if LocalPlayer.Character and character == LocalPlayer.Character then return false end

    local player = Players:GetPlayerFromCharacter(character)
    if player then
        if player.Team and LocalPlayer.Team and player.Team == LocalPlayer.Team then
            return false
        end
    end

    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local head = character:FindFirstChild("Head") or character:FindFirstChild("head")

    if humanoid and head and humanoid.Health > 0 then
        return true
    end
    return false
end

local WallCheckParams = RaycastParams.new()
WallCheckParams.FilterType = Enum.RaycastFilterType.Exclude
WallCheckParams.IgnoreWater = true

local function hasLineOfSight(origin, targetPart, targetChar)
    local filter = {}
    if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
    if targetChar then table.insert(filter, targetChar) end
    WallCheckParams.FilterDescendantsInstances = filter

    local dir = targetPart.Position - origin
    local result = Workspace:Raycast(origin, dir, WallCheckParams)
    return result == nil
end

local function updateAimCache()
    if not ScriptActive or not AimSkillEnabled then
        CachedAimPart = nil
        CachedAimPos = nil
        return
    end

    local cam = Workspace.CurrentCamera
    if not cam then
        CachedAimPart = nil
        CachedAimPos = nil
        return
    end

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local origin = myRoot and (myRoot.Position + Vector3.new(0, 1.5, 0)) or cam.CFrame.Position
    local screenCenter = Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * 0.5)

    local bestPart = nil
    local bestScore = math.huge

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character and isTarget(plr.Character) then
            local targetPart = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChild("Head")
            if targetPart and targetPart:IsA("BasePart") then
                local dist3D = (targetPart.Position - origin).Magnitude
                if dist3D <= AimMaxDistance then
                    local screenPos, onScreen = cam:WorldToViewportPoint(targetPart.Position)
                    if onScreen and hasLineOfSight(origin, targetPart, plr.Character) then
                        local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                        if screenDist < bestScore then
                            bestScore = screenDist
                            bestPart = targetPart
                        end
                    end
                end
            end
        end
    end

    if bestPart then
        local vel = bestPart.AssemblyLinearVelocity or bestPart.Velocity or Vector3.new(0, 0, 0)
        CachedAimPart = bestPart
        CachedAimPos = bestPart.Position + (vel * AimPrediction)
    else
        CachedAimPart = nil
        CachedAimPos = nil
    end
end

local unpackFn = table.unpack or unpack

pcall(function()
    if hookmetamethod and getnamecallmethod and checkcaller then
        local oldNameCall
        oldNameCall = hookmetamethod(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if method == "Kick" or method == "kick" then
                return
            end

            if ScriptActive and AimSkillEnabled and CachedAimPart and CachedAimPos and not checkcaller() then
                if self == Workspace and (method == "Raycast" or method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist") then
                    local args = { ... }
                    if method == "Raycast" and typeof(args[1]) == "Vector3" and typeof(args[2]) == "Vector3" then
                        if args[2].Magnitude > 20 then
                            local origin = args[1]
                            local dir = CachedAimPos - origin
                            local length = math.max(args[2].Magnitude, dir.Magnitude + 10)
                            args[2] = dir.Unit * length
                            return oldNameCall(self, unpackFn(args))
                        end
                    elseif typeof(args[1]) == "Ray" and args[1].Direction.Magnitude > 20 then
                        local origin = args[1].Origin
                        local dir = CachedAimPos - origin
                        local length = math.max(args[1].Direction.Magnitude, dir.Magnitude + 10)
                        args[1] = Ray.new(origin, dir.Unit * length)
                        return oldNameCall(self, unpackFn(args))
                    end
                end
            end

            return oldNameCall(self, ...)
        end)
    end
end)

pcall(function()
    if hookmetamethod and checkcaller then
        local oldIndex
        oldIndex = hookmetamethod(game, "__index", function(self, key)
            if ScriptActive and AimSkillEnabled and CachedAimPart and CachedAimPos and not checkcaller() and self == Mouse then
                if key == "Hit" then
                    local cam = Workspace.CurrentCamera
                    local origin = cam and cam.CFrame.Position or (CachedAimPos - Vector3.new(0, 0, 1))
                    local dir = (CachedAimPos - origin).Unit
                    return CFrame.new(CachedAimPos, CachedAimPos + dir)
                elseif key == "Target" then
                    return CachedAimPart
                elseif key == "UnitRay" then
                    local cam = Workspace.CurrentCamera
                    local origin = cam and cam.CFrame.Position or CachedAimPos
                    return Ray.new(origin, (CachedAimPos - origin).Unit)
                elseif key == "X" or key == "Y" then
                    local cam = Workspace.CurrentCamera
                    if cam then
                        local sp = cam:WorldToScreenPoint(CachedAimPos)
                        return key == "X" and sp.X or sp.Y
                    end
                end
            end
            return oldIndex(self, key)
        end)
    end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "LieuNhuYenGui_Pro"
ScreenGui.ResetOnSpawn = false
if syn and syn.protect_gui then
    syn.protect_gui(ScreenGui)
    ScreenGui.Parent = CoreGui
elseif gethui then
    ScreenGui.Parent = gethui()
else
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 260, 0, 430)
MainFrame.Position = UDim2.new(0.5, -130, 0, 15)
MainFrame.BackgroundColor3 = Color3.fromRGB(255, 192, 203)
MainFrame.BackgroundTransparency = 0.15
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 12)
MainCorner.Parent = MainFrame

local UIStroke = Instance.new("UIStroke")
UIStroke.Color = Color3.fromRGB(255, 105, 180)
UIStroke.Thickness = 1.5
UIStroke.Transparency = 0.2
UIStroke.Parent = MainFrame

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(1, -40, 0, 24)
TitleLabel.Position = UDim2.new(0, 10, 0, 8)
TitleLabel.Text = "LIỄU NHƯ YÊN"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextSize = 13
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.BackgroundTransparency = 1
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.ZIndex = 2
TitleLabel.Parent = MainFrame

local CloseButton = Instance.new("TextButton")
CloseButton.Size = UDim2.new(0, 24, 0, 24)
CloseButton.Position = UDim2.new(1, -28, 0, 8)
CloseButton.Text = "X"
CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseButton.TextSize = 12
CloseButton.Font = Enum.Font.GothamBold
CloseButton.BackgroundColor3 = Color3.fromRGB(231, 76, 60)
CloseButton.BackgroundTransparency = 0.2
CloseButton.BorderSizePixel = 0
CloseButton.ZIndex = 3
CloseButton.Parent = MainFrame

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 6)
CloseCorner.Parent = CloseButton

local function createRowButton(text, yPos)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0, 240, 0, 30)
    button.Position = UDim2.new(0, 10, 0, yPos)
    button.Text = text
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.TextSize = 12
    button.Font = Enum.Font.GothamBold
    button.BackgroundColor3 = Color3.fromRGB(219, 112, 147)
    button.BackgroundTransparency = 0.3
    button.BorderSizePixel = 0
    button.AutoButtonColor = true
    button.ZIndex = 2
    button.Parent = MainFrame

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 182, 193)
    stroke.Transparency = 0.4
    stroke.Parent = button

    return button
end

local HitboxButton = createRowButton("Hitbox [G]", 38)
local EspButton = createRowButton("ESP [H]", 72)
local AutoFireButton = createRowButton("Auto Fire [']", 106)
local SpinButton = createRowButton("SpinBot [K]", 140)
local SpeedButton = createRowButton("Speed [L]", 174)
local FlyButton = createRowButton("Fly + Noclip [M]", 208)
local AimSkillButton = createRowButton("Aim Skill [V]", 242)
local FixLagButton = createRowButton("Fix Lag: Off [N]", 276)

local SpeedDisplayLabel = Instance.new("TextLabel")
SpeedDisplayLabel.Size = UDim2.new(1, -20, 0, 18)
SpeedDisplayLabel.Position = UDim2.new(0, 10, 0, 313)
SpeedDisplayLabel.Text = "Walk Speed: 50"
SpeedDisplayLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
SpeedDisplayLabel.TextSize = 11
SpeedDisplayLabel.Font = Enum.Font.GothamBold
SpeedDisplayLabel.BackgroundTransparency = 1
SpeedDisplayLabel.TextXAlignment = Enum.TextXAlignment.Center
SpeedDisplayLabel.ZIndex = 2
SpeedDisplayLabel.Parent = MainFrame

local SpeedDownButton = createRowButton("Speed -", 333)
SpeedDownButton.Size = UDim2.new(0, 116, 0, 26)

local SpeedUpButton = createRowButton("Speed +", 333)
SpeedUpButton.Size = UDim2.new(0, 116, 0, 26)
SpeedUpButton.Position = UDim2.new(0, 134, 0, 333)

local FlySpeedDisplayLabel = Instance.new("TextLabel")
FlySpeedDisplayLabel.Size = UDim2.new(1, -20, 0, 18)
FlySpeedDisplayLabel.Position = UDim2.new(0, 10, 0, 365)
FlySpeedDisplayLabel.Text = "Fly Speed: 50"
FlySpeedDisplayLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
FlySpeedDisplayLabel.TextSize = 11
FlySpeedDisplayLabel.Font = Enum.Font.GothamBold
FlySpeedDisplayLabel.BackgroundTransparency = 1
FlySpeedDisplayLabel.TextXAlignment = Enum.TextXAlignment.Center
FlySpeedDisplayLabel.ZIndex = 2
FlySpeedDisplayLabel.Parent = MainFrame

local FlySpeedDownButton = createRowButton("Fly Speed -", 385)
FlySpeedDownButton.Size = UDim2.new(0, 116, 0, 26)

local FlySpeedUpButton = createRowButton("Fly Speed +", 385)
FlySpeedUpButton.Size = UDim2.new(0, 116, 0, 26)
FlySpeedUpButton.Position = UDim2.new(0, 134, 0, 385)

local dragging, dragStart, startPos
local connections = {}

table.insert(connections, MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position

        local endConn
        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                if endConn then endConn:Disconnect() end
            end
        end)
    end
end))

table.insert(connections, UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end))

local ON_COLOR = Color3.fromRGB(46, 204, 113)
local OFF_COLOR = Color3.fromRGB(231, 76, 60)
local FIXLAG_COLORS = {
    [0] = OFF_COLOR,
    [1] = Color3.fromRGB(241, 196, 15),
    [2] = Color3.fromRGB(230, 126, 34),
    [3] = ON_COLOR,
}
local FIXLAG_LABELS = {
    [0] = "Fix Lag: Off [N]",
    [1] = "Fix Lag: Lv1 Pixel [N]",
    [2] = "Fix Lag: Lv2 -70% [N]",
    [3] = "Fix Lag: Lv3 100% [N]",
}

local function updateUI()
    HitboxButton.BackgroundColor3 = HitboxEnabled and ON_COLOR or OFF_COLOR
    EspButton.BackgroundColor3 = EspEnabled and ON_COLOR or OFF_COLOR
    AutoFireButton.BackgroundColor3 = AutoFireEnabled and ON_COLOR or OFF_COLOR
    SpinButton.BackgroundColor3 = SpinBotEnabled and ON_COLOR or OFF_COLOR
    SpeedButton.BackgroundColor3 = SpeedEnabled and ON_COLOR or OFF_COLOR
    FlyButton.BackgroundColor3 = FlyEnabled and ON_COLOR or OFF_COLOR
    AimSkillButton.BackgroundColor3 = AimSkillEnabled and ON_COLOR or OFF_COLOR
    FixLagButton.BackgroundColor3 = FIXLAG_COLORS[FixLagLevel] or OFF_COLOR
    FixLagButton.Text = FIXLAG_LABELS[FixLagLevel] or "Fix Lag: Off [N]"
    SpeedDisplayLabel.Text = "Walk Speed: " .. tostring(CustomSpeed)
    FlySpeedDisplayLabel.Text = "Fly Speed: " .. tostring(FlySpeed)
end

local SavedInstances = {}
local SavedLighting = {}
local SavedTerrain = {}
local LightingCaptured = false

local function saveProp(obj, prop, val)
    SavedInstances[obj] = SavedInstances[obj] or {}
    if SavedInstances[obj][prop] == nil then
        SavedInstances[obj][prop] = val
    end
end

local function isCharacterDescendant(obj)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and obj:IsDescendantOf(plr.Character) then
            return true
        end
    end
    return false
end

local function captureEnvironmentOnce()
    if LightingCaptured then return end
    LightingCaptured = true

    SavedLighting.GlobalShadows = Lighting.GlobalShadows
    SavedLighting.EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale
    SavedLighting.EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        SavedTerrain.WaterWaveSize = terrain.WaterWaveSize
        SavedTerrain.WaterWaveSpeed = terrain.WaterWaveSpeed
        SavedTerrain.WaterReflectance = terrain.WaterReflectance
        SavedTerrain.WaterTransparency = terrain.WaterTransparency
    end
end

local function applyFixLagToObject(obj, level)
    if level <= 0 or not obj or not obj.Parent then return end
    if obj:IsDescendantOf(ScreenGui) then return end

    if level >= 1 then
        if obj:IsA("Texture") or obj:IsA("Decal") then
            saveProp(obj, "Transparency", obj.Transparency)
            obj.Transparency = 1
        elseif obj:IsA("SurfaceAppearance") then
            if obj.Parent then
                saveProp(obj, "Parent", obj.Parent)
                obj.Parent = nil
            end
        elseif obj:IsA("BasePart") then
            saveProp(obj, "Material", obj.Material)
            obj.Material = Enum.Material.SmoothPlastic
        end
    end

    if level >= 2 then
        if obj:IsA("ParticleEmitter") then
            saveProp(obj, "Rate", obj.Rate)
            obj.Rate = obj.Rate * 0.3
            saveProp(obj, "Enabled", obj.Enabled)
            if math.random() < 0.7 then
                obj.Enabled = false
            end
        elseif obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
            saveProp(obj, "Enabled", obj.Enabled)
            if math.random() < 0.7 then
                obj.Enabled = false
            end
        elseif obj:IsA("PostEffect") then
            saveProp(obj, "Enabled", obj.Enabled)
            obj.Enabled = false
        end
    end

    if level >= 3 then
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam")
            or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles")
            or obj:IsA("Explosion") or obj:IsA("Highlight") then
            if obj.Name ~= "LieuHighlight" then
                if obj:IsA("ParticleEmitter") then
                    saveProp(obj, "Rate", obj.Rate)
                    obj.Rate = 0
                end
                if obj:IsA("Explosion") then
                    obj.Visible = false
                elseif obj.Enabled ~= nil then
                    saveProp(obj, "Enabled", obj.Enabled)
                    obj.Enabled = false
                end
            end
        elseif obj:IsA("PointLight") or obj:IsA("SpotLight") or obj:IsA("SurfaceLight") then
            saveProp(obj, "Enabled", obj.Enabled)
            obj.Enabled = false
        elseif not isCharacterDescendant(obj) and (obj:IsA("SpecialMesh") or obj:IsA("UnionOperation")) then
            if obj:GetAttribute("LieuHiddenVFX") == nil and (obj.Name:lower():find("vfx") or obj.Name:lower():find("effect")) then
                saveProp(obj, "Transparency", obj.Transparency)
                obj.Transparency = 1
                obj:SetAttribute("LieuHiddenVFX", true)
            end
        end
    end
end

local function restoreFixLag()
    for obj, props in pairs(SavedInstances) do
        if obj and obj.Parent ~= nil or props.Parent ~= nil then
            pcall(function()
                if props.Parent ~= nil then obj.Parent = props.Parent end
                if props.Transparency ~= nil then obj.Transparency = props.Transparency end
                if props.Material ~= nil then obj.Material = props.Material end
                if props.Rate ~= nil then obj.Rate = props.Rate end
                if props.Enabled ~= nil then obj.Enabled = props.Enabled end
                if obj:GetAttribute("LieuHiddenVFX") then
                    obj:SetAttribute("LieuHiddenVFX", nil)
                end
            end)
        end
    end
    table.clear(SavedInstances)

    if LightingCaptured then
        pcall(function()
            Lighting.GlobalShadows = SavedLighting.GlobalShadows
            Lighting.EnvironmentSpecularScale = SavedLighting.EnvironmentSpecularScale
            Lighting.EnvironmentDiffuseScale = SavedLighting.EnvironmentDiffuseScale
        end)
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain and SavedTerrain.WaterWaveSize ~= nil then
            pcall(function()
                terrain.WaterWaveSize = SavedTerrain.WaterWaveSize
                terrain.WaterWaveSpeed = SavedTerrain.WaterWaveSpeed
                terrain.WaterReflectance = SavedTerrain.WaterReflectance
                terrain.WaterTransparency = SavedTerrain.WaterTransparency
            end)
        end
    end
end

local function applyFixLagPass(level)
    if level <= 0 then
        restoreFixLag()
        return
    end

    captureEnvironmentOnce()
    pcall(function()
        Lighting.GlobalShadows = false
        if level >= 2 then
            Lighting.EnvironmentSpecularScale = 0
            Lighting.EnvironmentDiffuseScale = 0
        end
        local terrain = Workspace:FindFirstChildOfClass("Terrain")
        if terrain and level >= 1 then
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 1
        end
    end)

    for _, obj in ipairs(Workspace:GetDescendants()) do
        applyFixLagToObject(obj, level)
    end
    for _, obj in ipairs(Lighting:GetDescendants()) do
        applyFixLagToObject(obj, level)
    end
end

local function cycleFixLag()
    FixLagLevel = (FixLagLevel + 1) % 4
    updateUI()
    applyFixLagPass(FixLagLevel)
end

table.insert(connections, Workspace.DescendantAdded:Connect(function(obj)
    if not ScriptActive or FixLagLevel <= 0 then return end
    task.defer(function()
        if ScriptActive and FixLagLevel > 0 then
            applyFixLagToObject(obj, FixLagLevel)
        end
    end)
end))

local OriginalHeadProps = {}

local function applyHitbox(character)
    local head = character:FindFirstChild("Head") or character:FindFirstChild("head")
    if head and head:IsA("BasePart") then
        if not OriginalHeadProps[head] then
            OriginalHeadProps[head] = {
                Size = head.Size,
                Transparency = head.Transparency,
                BrickColor = head.BrickColor,
                Material = head.Material,
                CanCollide = head.CanCollide,
                Massless = head.Massless
            }
        end
        head.Massless = true
        head.CanCollide = false
        if head.Size ~= HitboxSquareSize then
            head.Size = HitboxSquareSize
            head.Transparency = 0.7
            head.BrickColor = BrickColor.new("Really red")
            head.Material = Enum.Material.Neon
        end
    end
end

local function resetHitbox(character)
    local head = character:FindFirstChild("Head") or character:FindFirstChild("head")
    if head and head:IsA("BasePart") then
        local orig = OriginalHeadProps[head]
        if orig then
            head.Size = orig.Size
            head.Transparency = orig.Transparency
            head.BrickColor = orig.BrickColor
            head.Material = orig.Material
            head.CanCollide = orig.CanCollide
            head.Massless = orig.Massless
            OriginalHeadProps[head] = nil
        elseif head.Size == HitboxSquareSize then
            head.Size = NormalHeadSize
            head.Transparency = 0
            head.Material = Enum.Material.SmoothPlastic
            head.CanCollide = true
            head.Massless = false
        end
    end
end

local function applyEsp(character)
    if not character:FindFirstChild("LieuHighlight") then
        local highlight = Instance.new("Highlight")
        highlight.Name = "LieuHighlight"
        highlight.Adornee = character
        highlight.FillTransparency = 1
        highlight.OutlineColor = Color3.fromRGB(0, 255, 0)
        highlight.OutlineTransparency = 0
        highlight.Parent = character
    end
end

local function removeEsp(character)
    local highlight = character:FindFirstChild("LieuHighlight")
    if highlight then highlight:Destroy() end
end

local function forEachModel(callback)
    for _, obj in ipairs(Workspace:GetDescendants()) do
        if obj:IsA("Model") then
            callback(obj)
        end
    end
end

local bv, bg
local SavedCharCollide = {}

local function restoreNoclip(char)
    for part, origCollide in pairs(SavedCharCollide) do
        if part and part.Parent then
            part.CanCollide = origCollide
        end
    end
    table.clear(SavedCharCollide)
    if char then
        local root = char:FindFirstChild("HumanoidRootPart")
        if root then root.CanCollide = true end
        local head = char:FindFirstChild("Head")
        if head then head.CanCollide = true end
        local torso = char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
        if torso then torso.CanCollide = true end
    end
end

local function setupFlyForces(char)
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end

    if bv then bv:Destroy() bv = nil end
    if bg then bg:Destroy() bg = nil end

    hum.PlatformStand = true
    bv = Instance.new("BodyVelocity")
    bv.Name = "LieuFlyVelocity"
    bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bv.Velocity = Vector3.new(0, 0, 0)
    bv.Parent = root

    bg = Instance.new("BodyGyro")
    bg.Name = "LieuFlyGyro"
    bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
    bg.CFrame = root.CFrame
    bg.Parent = root
end

local function cleanupFlyForces(char)
    if bv then bv:Destroy() bv = nil end
    if bg then bg:Destroy() bg = nil end
    restoreNoclip(char)
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
        end
    end
end

local function toggleFly()
    FlyEnabled = not FlyEnabled
    updateUI()
    local char = LocalPlayer.Character
    if FlyEnabled then
        setupFlyForces(char)
    else
        cleanupFlyForces(char)
    end
end

table.insert(connections, LocalPlayer.CharacterAdded:Connect(function(newChar)
    table.clear(SavedCharCollide)
    local hum = newChar:WaitForChild("Humanoid", 5)
    local root = newChar:WaitForChild("HumanoidRootPart", 5)
    if not hum or not root then return end

    NormalSpeed = hum.WalkSpeed
    if SpeedEnabled then
        hum.WalkSpeed = CustomSpeed
    end
    if SpinBotEnabled then
        hum.AutoRotate = false
    end
    if FlyEnabled then
        setupFlyForces(newChar)
    end
end))

local function toggleHitbox()
    HitboxEnabled = not HitboxEnabled
    updateUI()
    if not HitboxEnabled then
        forEachModel(resetHitbox)
    end
end

local function toggleEsp()
    EspEnabled = not EspEnabled
    updateUI()
    if not EspEnabled then
        forEachModel(removeEsp)
    end
end

local function toggleAutoFire()
    AutoFireEnabled = not AutoFireEnabled
    updateUI()
end

local function toggleSpinBot()
    SpinBotEnabled = not SpinBotEnabled
    updateUI()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.AutoRotate = not SpinBotEnabled
        end
    end
end

local function toggleSpeed()
    SpeedEnabled = not SpeedEnabled
    updateUI()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            if SpeedEnabled and hum.WalkSpeed ~= CustomSpeed then
                NormalSpeed = hum.WalkSpeed
            end
            hum.WalkSpeed = SpeedEnabled and CustomSpeed or NormalSpeed
        end
    end
end

local function toggleAimSkill()
    AimSkillEnabled = not AimSkillEnabled
    if not AimSkillEnabled then
        CachedAimPart = nil
        CachedAimPos = nil
    end
    updateUI()
end

HitboxButton.Activated:Connect(toggleHitbox)
EspButton.Activated:Connect(toggleEsp)
AutoFireButton.Activated:Connect(toggleAutoFire)
SpinButton.Activated:Connect(toggleSpinBot)
SpeedButton.Activated:Connect(toggleSpeed)
FlyButton.Activated:Connect(toggleFly)
AimSkillButton.Activated:Connect(toggleAimSkill)
FixLagButton.Activated:Connect(cycleFixLag)

SpeedUpButton.Activated:Connect(function()
    CustomSpeed = CustomSpeed + 10
    updateUI()
end)

SpeedDownButton.Activated:Connect(function()
    if CustomSpeed > 10 then
        CustomSpeed = CustomSpeed - 10
        updateUI()
    end
end)

FlySpeedUpButton.Activated:Connect(function()
    FlySpeed = FlySpeed + 10
    updateUI()
end)

FlySpeedDownButton.Activated:Connect(function()
    if FlySpeed > 10 then
        FlySpeed = FlySpeed - 10
        updateUI()
    end
end)

local function unloadScript()
    ScriptActive = false
    HitboxEnabled = false
    EspEnabled = false
    AutoFireEnabled = false
    SpinBotEnabled = false
    SpeedEnabled = false
    FlyEnabled = false
    AimSkillEnabled = false
    FixLagLevel = 0
    CachedAimPart = nil
    CachedAimPos = nil

    restoreFixLag()
    cleanupFlyForces(LocalPlayer.Character)
    forEachModel(function(obj)
        resetHitbox(obj)
        removeEsp(obj)
    end)

    if LocalPlayer.Character then
        local hum = LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = NormalSpeed
            hum.AutoRotate = true
            hum.PlatformStand = false
        end
    end

    for _, conn in ipairs(connections) do
        if conn then conn:Disconnect() end
    end
    table.clear(connections)

    ScreenGui:Destroy()
end

CloseButton.Activated:Connect(unloadScript)

table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.KeyCode == TOGGLE_HITBOX_KEY then toggleHitbox()
    elseif input.KeyCode == TOGGLE_ESP_KEY then toggleEsp()
    elseif input.KeyCode == TOGGLE_AUTOFIRE_KEY then toggleAutoFire()
    elseif input.KeyCode == TOGGLE_SPIN_KEY then toggleSpinBot()
    elseif input.KeyCode == TOGGLE_SPEED_KEY then toggleSpeed()
    elseif input.KeyCode == TOGGLE_FLY_KEY then toggleFly()
    elseif input.KeyCode == TOGGLE_AIMSKILL_KEY then toggleAimSkill()
    elseif input.KeyCode == TOGGLE_FIXLAG_KEY then cycleFixLag()
    elseif input.KeyCode == TOGGLE_GUI_KEY then
        MenuVisible = not MenuVisible
        MainFrame.Visible = MenuVisible
    end
end))

updateUI()

task.spawn(function()
    while ScriptActive do
        if HitboxEnabled or EspEnabled then
            forEachModel(function(obj)
                if isTarget(obj) then
                    if HitboxEnabled then applyHitbox(obj) end
                    if EspEnabled then applyEsp(obj) end
                end
            end)
        end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while ScriptActive do
        if AutoFireEnabled then
            local targetPart = Mouse.Target
            if targetPart then
                local characterModel = targetPart:FindFirstAncestorOfClass("Model")
                if characterModel and isTarget(characterModel) then
                    if mouse1press and mouse1release then
                        mouse1press()
                        task.wait(0.05)
                        mouse1release()
                    end
                end
            end
        end
        task.wait(0.05)
    end
end)

table.insert(connections, RunService.Stepped:Connect(function()
    if not ScriptActive or not FlyEnabled then return end
    local char = LocalPlayer.Character
    if not char then return end

    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if SavedCharCollide[part] == nil then
                SavedCharCollide[part] = part.CanCollide
            end
            if part.CanCollide then
                part.CanCollide = false
            end
        end
    end
end))

table.insert(connections, RunService.RenderStepped:Connect(function(dt)
    if not ScriptActive then return end
    Camera = Workspace.CurrentCamera
    updateAimCache()

    local char = LocalPlayer.Character
    if not char then return end

    local root = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")

    if hum then
        if SpinBotEnabled then
            hum.AutoRotate = false
        end

        if SpeedEnabled and hum.WalkSpeed ~= CustomSpeed then
            hum.WalkSpeed = CustomSpeed
        end
    end

    if SpinBotEnabled and root then
        root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(SpinSpeed * dt * 60), 0)
    end

    if FlyEnabled and root and Camera then
        if not bv or not bv.Parent or not bg or not bg.Parent then
            setupFlyForces(char)
        end

        if bg and bv then
            bg.CFrame = Camera.CFrame
            local moveDir = Vector3.new(0, 0, 0)

            if UserInputService:IsKeyDown(Enum.KeyCode.W) then
                moveDir = moveDir + Camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.S) then
                moveDir = moveDir - Camera.CFrame.LookVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.A) then
                moveDir = moveDir - Camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.D) then
                moveDir = moveDir + Camera.CFrame.RightVector
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
                moveDir = moveDir + Vector3.new(0, 1, 0)
            end
            if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
                moveDir = moveDir - Vector3.new(0, 1, 0)
            end

            if moveDir.Magnitude > 0 then
                moveDir = moveDir.Unit
            end

            bv.Velocity = moveDir * FlySpeed
        end
    end
end))
