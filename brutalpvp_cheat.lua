if getgenv().BrutalPvP_Unload then
    pcall(getgenv().BrutalPvP_Unload)
end

local Library      = loadstring(game:HttpGet("https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/Library.lua"))()
local ThemeManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/addons/ThemeManager.lua"))()
local SaveManager  = loadstring(game:HttpGet("https://raw.githubusercontent.com/violin-suzutsuki/LinoriaLib/main/addons/SaveManager.lua"))()

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local Camera           = workspace.CurrentCamera

local cachedPlayers = Players:GetPlayers()
local LocalPlayer      = Players.LocalPlayer
local LocalMouse       = LocalPlayer:GetMouse()
local isMobile         = UserInputService.TouchEnabled and not UserInputService.MouseEnabled

local Config = {
    ESP = {
        Enabled      = true,
        BoxStyle     = "2D",
        Skeleton     = false,
        ChinaHat     = false,
        Tracers      = false,
        TracerPosition = "Bottom",
        Name         = true,
        Health       = true,
        HealthBar    = true,
        Distance     = true,
        TeamCheck    = false,
        MaxDistance  = 1200,
        BoxColor         = Color3.fromRGB(255, 255, 255),
        SkeletonColor    = Color3.fromRGB(255, 255, 255),
        ChinaHatColor    = Color3.fromRGB(255, 255, 0),
        TracerColor      = Color3.fromRGB(255, 255, 255),

        HitConfirmWindow = 1.0,
        HitSoundEnabled  = false,
        HitSoundName     = "Default",
        HitSoundVolume   = 0.8,

        HitNotifyEnabled  = false,
        KillNotifyEnabled = false,
        HitNumbersEnabled = false,
        HitNumberColor    = Color3.fromRGB(255, 50, 50),

        HitFXEnabled     = false,
        HitFXPreset      = "Custom",
        HitFXCustomId    = "",
        HitFXDuration    = 2,
        HitFXEmitCount   = 20,
        HitFXCooldown    = 0.1,

        HitChamsEnabled          = false,
        HitChamsColor            = Color3.fromRGB(0, 255, 255),
        HitChamsOutlineColor     = Color3.fromRGB(255, 255, 255),
        HitChamsFillTransparency = 0.3,
        HitChamsDuration         = 1.5,
        HitChamsCooldown         = 0.15,

        KillAuraEnabled   = false,
        KillAuraPreset    = "Custom",
        KillAuraCustomId  = "",
        KillAuraDuration  = 2.5,
        KillAuraEmitCount = 30,
        NameColor    = Color3.fromRGB(255, 255, 255),
        HealthColor  = Color3.fromRGB(0, 255, 0),
    },
    Aimbot = {
        Enabled       = false,

        CenterScreenAim = true,
        FOV           = 120,
        Smoothness    = 0,
        TargetPart    = "Head",
        ShowFOVCircle = true,
        CircleColor   = Color3.fromRGB(255, 255, 255),
        StickyAim     = true,
        VisibleCheck  = false,
        LookAtTarget  = false,
    },
    SilentAim = {

        Enabled      = false,
        TargetPart   = "Head",
        StickyAim    = true,
        VisibleCheck = false,
        FOV           = 400,
        Range         = 1000,

        Method        = "All",
        HitChance     = 100,
        Prediction    = 0,
        Smoothness    = 0,
        ShowFOVCircle = false,
        CircleColor   = Color3.fromRGB(255, 0, 0),
        TargetTracer      = false,
        TargetTracerColor = Color3.fromRGB(255, 0, 0),
        LookAtTarget      = false,

        StealthMode       = false,
        MagicBullet       = false,
        AutoShoot         = false,
    },
    Chams = {
        Enabled            = true,
        ThroughWalls       = true,
        FillColor          = Color3.fromRGB(255, 0, 0),
        FillTransparency   = 0.5,
        OutlineColor       = Color3.fromRGB(255, 255, 255),
        OutlineTransparency = 0,

        Style              = "Material",
        MaterialName       = "Neon",

        TextureId           = "",

        TexturePreset       = "Custom",

        SelfEnabled = false,
        SelfColor   = Color3.fromRGB(0, 170, 255),

        GunEnabled          = false,
        GunColor            = Color3.fromRGB(255, 170, 0),
        GunFillTransparency = 0.3,
        GunOutlineColor     = Color3.fromRGB(255, 255, 255),
    },
    Camera = {
        FOVEnabled = false,
        FOV        = 70,
    },
    Crosshair = {
        Enabled      = false,
        Length       = 10,
        Thickness    = 2,
        Gap          = 4,
        Color        = Color3.fromRGB(255, 255, 255),
        ShowLabel    = false,
        FollowMouse  = false,
        LockOnTarget = false,
    },

    CameraStretch = {
        Enabled = false,
        X = 1.0,
        Y = 1.0,
    },
    AntiAim = {
        Enabled = false,
        Mode    = "Spin",
        Speed   = 20,
        angle   = 0,
        flip    = false,

        DesyncRange    = 60,
        DesyncInterval = 0.15,

        PositionJitterEnabled  = true,
        PositionJitterStrength = 2,
        PositionJitterInterval = 0.05,
        lastJitterPick = 0,
        jitterOffset = nil,
    },
    Aura = {
        Enabled  = false,
        Preset   = "Custom",
        CustomId = "",
        SubPart  = "",
        Scale    = 1,
    },
    World = {
        Fullbright       = false,
        NoFog            = false,
        ClockTime        = 14,
        AtmosphereEnabled = false,
        AtmosphereDensity = 0.3,
        AtmosphereHaze    = 0,
        AtmosphereGlare   = 0,
        AtmosphereColor   = Color3.fromRGB(199, 199, 199),
        NoAtmosphere      = false,

        FogEnabled = false,
        FogColor   = Color3.fromRGB(192, 192, 192),
        FogStart   = 0,
        FogEnd     = 1000,

        SkyEnabled  = false,
        SkyPreset   = "Custom",
        SkyCustomId = "",
    },
    Movement = {
        SpeedEnabled  = false,
        Speed         = 50,
        FlightEnabled = false,
        FlightSpeed   = 80,
    },
    Emote = {
        Enabled = false,
        Id      = "",

        Loop  = true,
        Speed = 1,
    },
    Settings = {

        AutoLoadEnabled = false,
        AutoLoadPath    = "brutalpvp_cheat.lua",
    },
    TargetInfo = {
        Enabled = false,
    },
    Visuals = {

        HeadlessEnabled = false,
        KorbloxEnabled  = false,
        TrailEnabled       = false,
        TrailColor         = Color3.fromRGB(0, 170, 255),
        TrailLifetime      = 1,
        TrailWidth         = 1,
        FootTrailsEnabled  = false,
        FootTrailColor     = Color3.fromRGB(255, 255, 255),
        FootTrailLifetime  = 0.8,
        FootTrailWidth     = 1,
        OrbitTextEnabled = false,
        OrbitTextColor   = Color3.fromRGB(255, 255, 255),
        OrbitTextRadius  = 4,
        OrbitTextSpeed   = 90,
        OrbitTextHeight  = 3,
    },
}

local _adonisPassthrough = false

local espCache  = {}
local espFrameCounter = 0

local HIT_SOUNDS = {
    Default   = "rbxassetid://1347140027",
    Bell      = "rbxassetid://6534947240",
    Bubble    = "rbxassetid://6534947588",
    Pop       = "rbxassetid://198598793",
    Fatality  = "rbxassetid://6534947869",
    Bonk      = "rbxassetid://5766898159",
    Minecraft = "rbxassetid://4018616850",
    MarioCoin = "rbxassetid://142376088",
    CSGO      = "rbxassetid://7148814759",
    TF2Crit   = "rbxassetid://3813384897",
    Cod       = "rbxassetid://2544079044",
    Lazer     = "rbxassetid://3843228767",
    Neverlose = "rbxassetid://6534948092",
}

local hitSound = Instance.new("Sound")
hitSound.SoundId = HIT_SOUNDS.Default
hitSound.Volume = 0.8

hitSound.Parent = game:GetService("SoundService")
local aimHeld   = false
local fireHeld  = false
local fovCircle = nil
local aimStickyState    = { target = nil }
local silentStickyState  = { target = nil }
local autoShootState     = { target = nil }
local autoShootLastFire  = 0
local silentLockPos, silentLockPart = nil, nil
local champCache = {}
local originalFOV = Camera.FieldOfView

local Lighting = game:GetService("Lighting")
local originalLighting = {
    Brightness     = Lighting.Brightness,
    ClockTime      = Lighting.ClockTime,
    FogStart       = Lighting.FogStart,
    FogEnd         = Lighting.FogEnd,
    FogColor       = Lighting.FogColor,
    GlobalShadows  = Lighting.GlobalShadows,
    Ambient        = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
}
local removedAtmosphere = nil
local existingAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local originalAtmosphereProps = existingAtmosphere and {
    Density = existingAtmosphere.Density,
    Haze    = existingAtmosphere.Haze,
    Glare   = existingAtmosphere.Glare,
    Color   = existingAtmosphere.Color,
    Decay   = existingAtmosphere.Decay,
} or nil

local chamsFolder = Instance.new("Folder")
chamsFolder.Name = "BrutalPvP_Chams"
chamsFolder.Parent = workspace

local TEXTURE_PRESETS = {
    Chrome      = "16444709646",
    Hologram    = "98918805295980",
    CarbonFiber = "10224226658",
    WoodTexture = "9453042",
}

local InsertService = game:GetService("InsertService")

local resolvedCaches = { texture = {}, aura = {}, hitfx = {}, killaura = {} }

local function loadAssetModel(numId)
    local ok, model = pcall(function() return InsertService:LoadAsset(numId) end)
    if ok and model then return model end

    local ok2, objects = pcall(function() return game:GetObjects("rbxassetid://" .. numId) end)
    if ok2 and objects and objects[1] then return objects[1] end

    return nil
end

local function extractImageFrom(root)
    if root:IsA("Decal") or root:IsA("Texture") then return root.Texture end
    if root:IsA("MeshPart") and root.TextureID ~= "" then return root.TextureID end
    if root:IsA("SurfaceAppearance") and root.ColorMap ~= "" then return root.ColorMap end
    for _, inst in ipairs(root:GetDescendants()) do
        if inst:IsA("Decal") or inst:IsA("Texture") then
            return inst.Texture
        elseif inst:IsA("MeshPart") and inst.TextureID ~= "" then
            return inst.TextureID
        elseif inst:IsA("SurfaceAppearance") and inst.ColorMap ~= "" then
            return inst.ColorMap
        end
    end
    return nil
end

local function resolveTextureAsset(assetId)
    local numId = tonumber(assetId)
    if not numId then return nil, "not a number" end

    local model = loadAssetModel(numId)
    if not model then
        return nil, "neither InsertService:LoadAsset nor game:GetObjects worked on this executor"
    end

    local found = extractImageFrom(model)
    model:Destroy()
    if not found then
        return nil, "loaded fine, but no Decal/Texture/MeshPart/SurfaceAppearance image inside it"
    end
    return found
end

local function getResolvedTexture(assetId)
    if assetId == "" then return nil end
    if resolvedCaches.texture[assetId] ~= nil then
        return resolvedCaches.texture[assetId] or nil
    end

    local resolved, failReason = resolveTextureAsset(assetId)
    resolvedCaches.texture[assetId] = resolved or false
    if not resolved then
        warn("[BrutalPvP] couldn't resolve asset " .. tostring(assetId) .. " (" .. failReason .. "). "
            .. "Tried both InsertService:LoadAsset and game:GetObjects — if neither works on this executor, "
            .. "unwrapping a Model id into the image inside it isn't possible here, and the presets are Model "
            .. "ids that will not work for you. The real fix: open Roblox Studio, Toolbox > Marketplace > "
            .. "category 'Decals', find one, right-click it > Copy Asset ID. THAT id is a genuine raw "
            .. "Image/Decal and will work directly, no loader needed. Paste it into Custom Texture Asset Id.")
    end
    return resolved
end

local AURA_PRESETS = {
    VFXAuras     = "14628750884",
    DarknestAura = "80145706481445",
    WingsAura    = "90816193741219",
    TheAura      = "80960525975597",

    SungJinwooAura = "132742091119279",
    BlueFireVFX    = "125271789159415",
    RedAuraVFX     = "100673717160490",
    FourAurasPack  = "86060093923306",

    AuraVFX       = "10555730900",
    SaiyanAura    = "492701407",
    LightningAura = "258273428",
    AuraRNG       = "16667258916",
    MultiAuraPack = "712348549",
}
local activeAura = { holder = nil }
local auraLoadGen = 0

local function resolveAuraTemplate(assetId)
    local numId = tonumber(assetId)
    if not numId then return nil end
    return loadAssetModel(numId)
end

local HITFX_PRESETS = {
    Burst  = "580177403",
    Sparks = "1869447175",
    Gun    = "4474917276",
    Glitch = "8135625021",
}

local function isAlive(plr)
    local char = plr.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

local function sameTeam(plr)
    return Config.ESP.TeamCheck
        and plr.Team
        and LocalPlayer.Team
        and plr.Team == LocalPlayer.Team
end

local PART_SYNONYMS = {
    Torso = { "Torso", "UpperTorso" },
    Head  = { "Head" },
}

local function getPart(char, name)
    for _, candidate in ipairs(PART_SYNONYMS[name] or { name }) do
        local part = char:FindFirstChild(candidate)
        if part then return part end
    end
    return char:FindFirstChild("HumanoidRootPart")
end

local function screenDistance(p1, p2)
    return (Vector2.new(p1.X, p1.Y) - Vector2.new(p2.X, p2.Y)).Magnitude
end

local function getAimCenter()
    if Config.Aimbot.CenterScreenAim then
        local vp = Camera.ViewportSize
        return Vector2.new(vp.X / 2, vp.Y / 2)
    end
    return Vector2.new(LocalMouse.X, LocalMouse.Y)
end

local function getTracerOrigin()
    local vp = Camera.ViewportSize
    local pos = Config.ESP.TracerPosition
    if pos == "Top" then
        return Vector2.new(vp.X / 2, 0)
    elseif pos == "Middle" then
        return Vector2.new(vp.X / 2, vp.Y / 2)
    end
    return Vector2.new(vp.X / 2, vp.Y)
end

local function w2vp(worldPos)
    local sp, vis = Camera:WorldToViewportPoint(worldPos)
    return sp, vis
end

local SKELETON_BONES_R15 = {
    {"Head","UpperTorso"},{"UpperTorso","LowerTorso"},
    {"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},
    {"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},
    {"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},
    {"LeftLowerLeg","LeftFoot"},
    {"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},
    {"RightLowerLeg","RightFoot"},
}
local SKELETON_BONES_R6 = {
    {"Head","Torso"},
    {"Torso","Left Arm"},
    {"Torso","Right Arm"},
    {"Torso","Left Leg"},
    {"Torso","Right Leg"},
}

local function getSkeletonBones(char)
    if char:FindFirstChild("UpperTorso") then return SKELETON_BONES_R15 end
    return SKELETON_BONES_R6
end

local function getHeadAndFeet(char, hum)
    local head = char:FindFirstChild("HitboxHead") or char:FindFirstChild("Head")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not (head and hrp and hum) then return nil end
    local top = head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.1, 0)
    local bottom = hrp.Position - Vector3.new(0, hum.HipHeight, 0)
    return top, bottom
end

local BOX3D_CORNERS = {
    {-1,-1,-1},{1,-1,-1},{1,-1,1},{-1,-1,1},
    {-1,1,-1},{1,1,-1},{1,1,1},{-1,1,1},
}
local BOX3D_EDGES = {
    {1,2},{2,3},{3,4},{4,1},
    {5,6},{6,7},{7,8},{8,5},
    {1,5},{2,6},{3,7},{4,8},
}

local CHINAHAT_SIDES       = 6
local CHINAHAT_BASE_RADIUS = 0.55
local CHINAHAT_BASE_HEIGHT = 0.35
local CHINAHAT_CONE_HEIGHT = 0.5
local CHINAHAT_BASE_OFFSETS = {}
for i = 1, CHINAHAT_SIDES do
    local angle = (i - 1) / CHINAHAT_SIDES * (2 * math.pi)
    CHINAHAT_BASE_OFFSETS[i] = Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local ESP_FONT = (Drawing.Fonts and Drawing.Fonts.Plex) or 2

local function newDrawingSet()
    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Filled = false
    box.Visible = false

    local name = Drawing.new("Text")
    name.Size = 14
    name.Center = true
    name.Outline = true
    name.Font = ESP_FONT
    name.Visible = false

    local hp = Drawing.new("Text")
    hp.Size = 13
    hp.Center = true
    hp.Outline = true
    hp.Font = ESP_FONT
    hp.Visible = false

    local dist = Drawing.new("Text")
    dist.Size = 13
    dist.Center = true
    dist.Outline = true
    dist.Font = ESP_FONT
    dist.Visible = false

    local hpBarBg = Drawing.new("Square")
    hpBarBg.Filled = true
    hpBarBg.Color = Color3.fromRGB(0, 0, 0)
    hpBarBg.Transparency = 0.5
    hpBarBg.Visible = false

    local hpBar = Drawing.new("Square")
    hpBar.Filled = true
    hpBar.Visible = false

    return { box = box, name = name, hp = hp, dist = dist, hpBarBg = hpBarBg, hpBar = hpBar }
end

local DRAWING_KEYS = { box = true, name = true, hp = true, dist = true, tracer = true, hpBarBg = true, hpBar = true }
local LINE_ARRAY_KEYS = { box3d = true, skel = true, chinaHat = true }

local function ensureBox3D(set)
    if not set.box3d then
        local lines = {}
        for i = 1, #BOX3D_EDGES do
            local l = Drawing.new("Line")
            l.Thickness = 1
            l.Visible = false
            lines[i] = l
        end
        set.box3d = lines
    end
    return set.box3d
end

local function ensureSkel(set)
    if not set.skel then
        local lines = {}
        for i = 1, #SKELETON_BONES_R15 do
            local l = Drawing.new("Line")
            l.Thickness = 1
            l.Visible = false
            lines[i] = l
        end
        set.skel = lines
    end
    return set.skel
end

local function ensureChinaHat(set)
    if not set.chinaHat then
        local lines = {}
        for i = 1, CHINAHAT_SIDES * 2 do
            local l = Drawing.new("Line")
            l.Thickness = 1
            l.Visible = false
            lines[i] = l
        end
        set.chinaHat = lines
    end
    return set.chinaHat
end

local function destroyDrawingSet(set)
    for key, d in pairs(set) do
        if LINE_ARRAY_KEYS[key] then
            for _, line in ipairs(d) do pcall(function() line:Remove() end) end
        elseif DRAWING_KEYS[key] then
            pcall(function() d:Remove() end)
        end
    end
end

local function hideSet(set)
    for key, d in pairs(set) do
        if LINE_ARRAY_KEYS[key] then
            for _, line in ipairs(d) do line.Visible = false end
        elseif DRAWING_KEYS[key] then
            d.Visible = false
        end
    end
end

local function playHitSound()
    hitSound.SoundId = HIT_SOUNDS[Config.ESP.HitSoundName] or HIT_SOUNDS.Default
    hitSound.Volume = Config.ESP.HitSoundVolume
    hitSound:Play()
end

local lastHitFXTime = 0

local function spawnHitFX(worldPos)
    if not (Config.ESP.HitFXEnabled and Config.ESP.HitFXCustomId ~= "") then return end

    local now = tick()
    if now - lastHitFXTime < Config.ESP.HitFXCooldown then return end
    lastHitFXTime = now

    local assetId = Config.ESP.HitFXCustomId
    local template = resolvedCaches.hitfx[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.hitfx[assetId] = template
        if not template then
            warn("[BrutalPvP] couldn't load hit effect asset " .. tostring(assetId) .. " (tried InsertService:LoadAsset and game:GetObjects)")
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local hasPart = clone:IsA("BasePart") or clone:FindFirstChildWhichIsA("BasePart", true)
    if not hasPart then
        clone:Destroy()
        return
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then
            inst.Anchored = true
            inst.CanCollide = false
            inst.CanQuery = false
            inst.CanTouch = false
        end
    end
    if clone:IsA("BasePart") then
        clone.Anchored = true
        clone.CanCollide = false
        clone.CanQuery = false
        clone.CanTouch = false
    end

    clone.Parent = chamsFolder
    if clone:IsA("Model") then
        clone:PivotTo(CFrame.new(worldPos))
    else
        clone.CFrame = CFrame.new(worldPos)
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("ParticleEmitter") then
            pcall(function() inst:Emit(Config.ESP.HitFXEmitCount) end)
        end
    end

    task.delay(Config.ESP.HitFXDuration, function()
        pcall(function() clone:Destroy() end)
    end)
end

local hitNumberState = { pool = {}, active = {} }

local function spawnHitNumber(screenPos, amount)
    if not Config.ESP.HitNumbersEnabled then return end
    local label = table.remove(hitNumberState.pool) or Drawing.new("Text")
    label.Text = "-" .. tostring(math.floor(amount + 0.5))
    label.Size = 18
    label.Center = true
    label.Outline = true
    label.Font = ESP_FONT
    label.Color = Config.ESP.HitNumberColor
    label.Transparency = 0
    label.Position = screenPos
    label.Visible = true
    table.insert(hitNumberState.active, { label = label, born = tick(), origin = screenPos })
end

local function updateHitNumbers()
    local now = tick()
    local duration = 0.7
    for i = #hitNumberState.active, 1, -1 do
        local fx = hitNumberState.active[i]
        local age = now - fx.born
        if age >= duration then
            fx.label.Visible = false
            table.insert(hitNumberState.pool, fx.label)
            table.remove(hitNumberState.active, i)
        else
            local t = age / duration
            fx.label.Position = Vector2.new(fx.origin.X, fx.origin.Y - t * 30)
            fx.label.Transparency = t
        end
    end
end

local function spawnKillAura(worldPos)
    if not (Config.ESP.KillAuraEnabled and Config.ESP.KillAuraCustomId ~= "") then return end

    local assetId = Config.ESP.KillAuraCustomId
    local template = resolvedCaches.killaura[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.killaura[assetId] = template
        if not template then
            warn("[BrutalPvP] couldn't load kill aura asset " .. tostring(assetId) .. " (tried InsertService:LoadAsset and game:GetObjects)")
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local subChildren = {}
    for _, child in ipairs(clone:GetChildren()) do
        if child:IsA("Model") or child:IsA("Folder") then
            table.insert(subChildren, child)
        end
    end
    if #subChildren > 1 then
        for i = 2, #subChildren do subChildren[i]:Destroy() end
    end

    local hasPart = clone:IsA("BasePart") or clone:FindFirstChildWhichIsA("BasePart", true)
    if not hasPart then
        clone:Destroy()
        return
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then
            inst.Anchored = true
            inst.CanCollide = false
            inst.CanQuery = false
            inst.CanTouch = false
            inst.Transparency = 1
        end
    end
    if clone:IsA("BasePart") then
        clone.Anchored = true
        clone.CanCollide = false
        clone.CanQuery = false
        clone.CanTouch = false
        clone.Transparency = 1
    end

    clone.Parent = chamsFolder
    if clone:IsA("Model") then
        clone:PivotTo(CFrame.new(worldPos))
    else
        clone.CFrame = CFrame.new(worldPos)
    end

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("ParticleEmitter") then
            pcall(function() inst:Emit(Config.ESP.KillAuraEmitCount) end)
        end
    end

    task.delay(Config.ESP.KillAuraDuration, function()
        pcall(function() clone:Destroy() end)
    end)
end

local lastHitChamsTime = 0

local function spawnHitChams(char)
    if not Config.ESP.HitChamsEnabled then return end
    if not (char and char.Parent) then return end

    local now = tick()
    if now - lastHitChamsTime < Config.ESP.HitChamsCooldown then return end
    lastHitChamsTime = now

    local holder = Instance.new("Model")
    local clonedAny = false
    for _, inst in ipairs(char:GetDescendants()) do
        if inst:IsA("BasePart") then
            local ok, partClone = pcall(function() return inst:Clone() end)
            if ok and partClone then
                partClone.Anchored = true
                partClone.CanCollide = false
                partClone.CanQuery = false
                partClone.CanTouch = false
                partClone.Massless = true
                partClone.Parent = holder
                clonedAny = true
            end
        end
    end
    if not clonedAny then
        holder:Destroy()
        return
    end

    holder.Parent = chamsFolder

    local highlight = Instance.new("Highlight")
    highlight.Adornee = holder
    highlight.FillColor = Config.ESP.HitChamsColor
    highlight.FillTransparency = 1
    highlight.OutlineColor = Config.ESP.HitChamsOutlineColor
    highlight.OutlineTransparency = 1
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Parent = chamsFolder

    local duration = Config.ESP.HitChamsDuration
    local fadeInTime = math.min(0.15, duration * 0.3)
    local fadeOutTime = duration - fadeInTime

    pcall(function()
        TweenService:Create(highlight, TweenInfo.new(fadeInTime, Enum.EasingStyle.Linear), {
            FillTransparency = Config.ESP.HitChamsFillTransparency,
            OutlineTransparency = 0,
        }):Play()
    end)

    local partOriginalTransparency = {}
    for _, inst in ipairs(holder:GetChildren()) do
        if inst:IsA("BasePart") then
            partOriginalTransparency[inst] = inst.Transparency
        end
    end

    task.delay(fadeInTime, function()
        pcall(function()
            TweenService:Create(highlight, TweenInfo.new(fadeOutTime, Enum.EasingStyle.Linear), {
                FillTransparency = 1,
                OutlineTransparency = 1,
            }):Play()
        end)
        for inst in pairs(partOriginalTransparency) do
            if inst.Parent then
                pcall(function()
                    TweenService:Create(inst, TweenInfo.new(fadeOutTime, Enum.EasingStyle.Linear), {
                        Transparency = 1,
                    }):Play()
                end)
            end
        end
    end)

    task.delay(duration, function()
        pcall(function() highlight:Destroy() end)
        pcall(function() holder:Destroy() end)
    end)
end

local hitConfirmHealth = {}

local function updateHitConfirm()
    if not (Config.ESP.HitSoundEnabled or Config.ESP.HitFXEnabled or Config.ESP.HitChamsEnabled
        or Config.ESP.HitNotifyEnabled or Config.ESP.KillNotifyEnabled or Config.ESP.HitNumbersEnabled
        or Config.ESP.KillAuraEnabled) then
        return
    end

    for _, plr in ipairs(cachedPlayers) do
        if plr ~= LocalPlayer and not sameTeam(plr) then
            local char = plr.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum then
                local lastHealth = hitConfirmHealth[plr]

                if lastHealth and hum.Health < lastHealth
                    and (tick() - lastFireTime) <= Config.ESP.HitConfirmWindow then
                    local hitPart = getPart(char, Config.Aimbot.TargetPart)
                    local isKill = hum.Health <= 0

                    if Config.ESP.HitSoundEnabled then
                        playHitSound()
                    end
                    if Config.ESP.HitFXEnabled and hitPart then
                        spawnHitFX(hitPart.Position)
                    end
                    if Config.ESP.HitChamsEnabled then
                        spawnHitChams(char)
                    end
                    if Config.ESP.HitNumbersEnabled and hitPart then
                        local sp, vis = w2vp(hitPart.Position)
                        if vis then
                            spawnHitNumber(Vector2.new(sp.X, sp.Y), lastHealth - hum.Health)
                        end
                    end

                    if isKill and Config.ESP.KillNotifyEnabled then
                        pcall(function() Library:Notify(plr.Name .. " got tapped by tnd.lol", 3) end)
                    elseif not isKill and Config.ESP.HitNotifyEnabled then
                        local tool = char:FindFirstChildOfClass("Tool")
                        pcall(function()
                            Library:Notify(plr.Name .. " has been hit by " .. (tool and tool.Name or "something"), 2)
                        end)
                    end
                end

                if Config.ESP.KillAuraEnabled and lastHealth and lastHealth > 0 and hum.Health <= 0 then
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    if hrp then spawnKillAura(hrp.Position) end
                end

                hitConfirmHealth[plr] = hum.Health
            else
                hitConfirmHealth[plr] = nil
            end
        end
    end

    for plr in pairs(hitConfirmHealth) do
        if not plr.Parent then hitConfirmHealth[plr] = nil end
    end
end

local function updateESPFor(plr, skelDue, myPos)
    if plr == LocalPlayer then
        if espCache[plr] then destroyDrawingSet(espCache[plr]); espCache[plr] = nil end
        return
    end

    if not isAlive(plr) or sameTeam(plr) then
        local set = espCache[plr]
        if set then

            hideSet(set)
        end
        return
    end

    local char = plr.Character
    local root = char:FindFirstChild("HumanoidRootPart")
    local hum  = char:FindFirstChildOfClass("Humanoid")
    if not root or not hum then
        if espCache[plr] then hideSet(espCache[plr]) end
        return
    end

    local dist = (myPos - root.Position).Magnitude
    if dist > Config.ESP.MaxDistance then
        if espCache[plr] then hideSet(espCache[plr]) end
        return
    end

    local headTop, feetBottom = getHeadAndFeet(char, hum)
    if not headTop then
        if espCache[plr] then hideSet(espCache[plr]) end
        return
    end

    local topSP, onScreenTop = w2vp(headTop)
    local botSP, onScreenBot = w2vp(feetBottom)
    if not (onScreenTop or onScreenBot) or topSP.Z < 0 then
        if espCache[plr] then hideSet(espCache[plr]) end
        return
    end

    local top, bottom = topSP, botSP
    if top.Y > bottom.Y then top, bottom = bottom, top end
    local height = bottom.Y - top.Y
    if height < 4 then
        if espCache[plr] then hideSet(espCache[plr]) end
        return
    end

    local bodyCenter = (headTop + feetBottom) / 2
    local halfHeight = (headTop - feetBottom).Magnitude / 2

    if not espCache[plr] then espCache[plr] = newDrawingSet() end
    local set = espCache[plr]

    local width = math.max(height * 0.45, 8)
    local cx = (top.X + bottom.X) / 2
    local cy = top.Y

    set.box.Color = Config.ESP.BoxColor
    set.name.Color = Config.ESP.NameColor
    set.hp.Color = Config.ESP.HealthColor
    set.dist.Color = Config.ESP.NameColor

    if Config.ESP.BoxStyle == "3D" then
        set.box.Visible = false

        local rawCFrame, rawSize = char:GetBoundingBox()
        local halfWidth, halfDepth = rawSize.X / 2, rawSize.Z / 2
        local boxCFrame = CFrame.new(bodyCenter) * (rawCFrame - rawCFrame.Position)
        local lines = ensureBox3D(set)
        local corners, anyVisible = {}, false
        for i, m in ipairs(BOX3D_CORNERS) do
            local worldCorner = (boxCFrame * CFrame.new(m[1] * halfWidth, m[2] * halfHeight, m[3] * halfDepth)).Position
            local sp, vis = w2vp(worldCorner)
            corners[i] = sp
            anyVisible = anyVisible or vis
        end
        for i, edge in ipairs(BOX3D_EDGES) do
            local a, b = corners[edge[1]], corners[edge[2]]
            local line = lines[i]
            if anyVisible then
                line.From = Vector2.new(a.X, a.Y)
                line.To = Vector2.new(b.X, b.Y)
                line.Color = Config.ESP.BoxColor
                line.Visible = true
            else
                line.Visible = false
            end
        end
    else
        if set.box3d then for _, l in ipairs(set.box3d) do l.Visible = false end end

        if Config.ESP.BoxStyle == "Filled" then
            set.box.Filled = true
            set.box.Transparency = 0.45
            set.box.Size = Vector2.new(width, height)
            set.box.Position = Vector2.new(cx - width / 2, cy)
            set.box.Visible = true
        elseif Config.ESP.BoxStyle == "2D" then
            set.box.Filled = false
            set.box.Size = Vector2.new(width, height)
            set.box.Position = Vector2.new(cx - width / 2, cy)
            set.box.Visible = true
        else
            set.box.Visible = false
        end
    end

    if Config.ESP.Skeleton then

        if skelDue or not set.skel then
            local lines = ensureSkel(set)
            local bones = getSkeletonBones(char)
            for i, pair in ipairs(bones) do
                local pa = char:FindFirstChild(pair[1])
                local pb = char:FindFirstChild(pair[2])
                local line = lines[i]
                if pa and pb then
                    local spA, visA = w2vp(pa.Position)
                    local spB, visB = w2vp(pb.Position)
                    if visA or visB then
                        line.From = Vector2.new(spA.X, spA.Y)
                        line.To = Vector2.new(spB.X, spB.Y)
                        line.Color = Config.ESP.SkeletonColor
                        line.Visible = true
                    else
                        line.Visible = false
                    end
                else
                    line.Visible = false
                end
            end
            for i = #bones + 1, #lines do
                lines[i].Visible = false
            end
        end
    elseif set.skel then
        for _, l in ipairs(set.skel) do l.Visible = false end
    end

    if Config.ESP.ChinaHat then

        local lines = ensureChinaHat(set)
        local headPart = char:FindFirstChild("Head")
        local headPos = headPart and headPart.Position or (bodyCenter + Vector3.new(0, halfHeight, 0))
        local baseCenter = headPos + Vector3.new(0, CHINAHAT_BASE_HEIGHT, 0)
        local apexWorld = headPos + Vector3.new(0, CHINAHAT_BASE_HEIGHT + CHINAHAT_CONE_HEIGHT, 0)
        local apexScreen, apexVis = w2vp(apexWorld)

        local baseScreens, anyBaseVisible = {}, false
        for i = 1, CHINAHAT_SIDES do
            local worldPt = baseCenter + CHINAHAT_BASE_OFFSETS[i] * CHINAHAT_BASE_RADIUS
            local sp, vis = w2vp(worldPt)
            baseScreens[i] = sp
            anyBaseVisible = anyBaseVisible or vis
        end

        if apexVis or anyBaseVisible then
            for i = 1, CHINAHAT_SIDES do
                local base = baseScreens[i]
                local nextBase = baseScreens[(i % CHINAHAT_SIDES) + 1]

                local rib = lines[i]
                rib.From = Vector2.new(base.X, base.Y)
                rib.To = Vector2.new(apexScreen.X, apexScreen.Y)
                rib.Color = Config.ESP.ChinaHatColor
                rib.Visible = true

                local edge = lines[CHINAHAT_SIDES + i]
                edge.From = Vector2.new(base.X, base.Y)
                edge.To = Vector2.new(nextBase.X, nextBase.Y)
                edge.Color = Config.ESP.ChinaHatColor
                edge.Visible = true
            end
        else
            for _, l in ipairs(lines) do l.Visible = false end
        end
    elseif set.chinaHat then
        for _, l in ipairs(set.chinaHat) do l.Visible = false end
    end

    if Config.ESP.Tracers then
        if not set.tracer then
            local line = Drawing.new("Line")
            line.Thickness = 1
            line.Visible = false
            set.tracer = line
        end
        set.tracer.From = getTracerOrigin()
        set.tracer.To = Vector2.new(cx, cy + height)
        set.tracer.Color = Config.ESP.TracerColor
        set.tracer.Visible = true
    elseif set.tracer then
        set.tracer.Visible = false
    end

    if Config.ESP.HealthBar then
        local hpPct  = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
        local barW   = math.max(math.floor(width * 0.12), 3)
        local barX   = cx - width / 2 - barW - 2
        local barH   = height * hpPct
        local barY   = cy + (height - barH)
        local r      = math.floor(255 * math.min(1, 2 - hpPct * 2))
        local g      = math.floor(255 * math.min(1, hpPct * 2))
        set.hpBarBg.Size     = Vector2.new(barW, height)
        set.hpBarBg.Position = Vector2.new(barX, cy)
        set.hpBarBg.Visible  = true
        set.hpBar.Size       = Vector2.new(barW, math.max(barH, 1))
        set.hpBar.Position   = Vector2.new(barX, barY)
        set.hpBar.Color      = Color3.fromRGB(r, g, 0)
        set.hpBar.Visible    = true
    else
        set.hpBarBg.Visible = false
        set.hpBar.Visible   = false
    end

    local textScale = math.clamp(height / 200, 0.05, 1.3)
    local gap       = 4 * textScale
    local nameSize  = math.max(7, math.floor(14 * textScale))
    local hpSize    = math.max(7, math.floor(13 * textScale))

    if Config.ESP.Name then
        set.name.Text = plr.Name
        set.name.Size = nameSize
        set.name.Position = Vector2.new(cx, cy - (nameSize + gap))
        set.name.Visible = true
    else
        set.name.Visible = false
    end

    if Config.ESP.Health then
        set.hp.Text = math.floor(hum.Health) .. " / " .. math.floor(hum.MaxHealth)
        set.hp.Size = hpSize
        set.hp.Position = Vector2.new(cx, cy + height + gap)
        set.hp.Visible = true
    else
        set.hp.Visible = false
    end

    if Config.ESP.Distance then
        set.dist.Text = math.floor(dist) .. "m"
        set.dist.Size = hpSize
        set.dist.Position = Vector2.new(cx, cy + height + gap + hpSize + gap)
        set.dist.Visible = true
    else
        set.dist.Visible = false
    end
end

local function updateESP()
    if not Config.ESP.Enabled then
        for _, set in pairs(espCache) do hideSet(set) end
        return
    end

    espFrameCounter = espFrameCounter + 1
    local skelDue = (espFrameCounter % 2 == 0)

    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local myPos = myRoot and myRoot.Position or Camera.CFrame.Position

    for _, plr in ipairs(cachedPlayers) do

        pcall(updateESPFor, plr, skelDue, myPos)
    end

    for plr, set in pairs(espCache) do
        if not plr.Parent then
            destroyDrawingSet(set)
            espCache[plr] = nil
        end
    end
end

local function clearChamsFor(plr)
    local entry = champCache[plr]
    if not entry then return end

    if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
    if entry.gunHighlight then pcall(function() entry.gunHighlight:Destroy() end) end

    for part, mat in pairs(entry.originals) do
        if part.Parent then pcall(function() part.Material = mat end) end
    end

    for _, appearance in pairs(entry.decals) do
        pcall(function() appearance:Destroy() end)
    end

    for part, sa in pairs(entry.surfaceAppearances) do
        if sa and part.Parent then
            pcall(function() sa.Parent = part end)
        end
    end

    champCache[plr] = nil
end

local function stripSurfaceAppearance(part, entry)

    if entry.strippedParts[part] then return end
    entry.strippedParts[part] = true
    local sa = part:FindFirstChildOfClass("SurfaceAppearance")
    if sa then
        entry.surfaceAppearances[part] = sa
        sa.Parent = nil
    end
end

local function applyChamSkin(part, entry, resolvedMaterial)
    if Config.Chams.Style == "Material" then
        stripSurfaceAppearance(part, entry)
        if entry.originals[part] == nil then
            entry.originals[part] = part.Material
        end
        if resolvedMaterial then part.Material = resolvedMaterial end

    elseif Config.Chams.Style == "Texture" and Config.Chams.TextureId ~= "" then
        stripSurfaceAppearance(part, entry)
        if entry.originals[part] == nil then
            entry.originals[part] = part.Material
        end

        local texture = getResolvedTexture(Config.Chams.TextureId) or ("rbxassetid://" .. Config.Chams.TextureId)
        local appearance = entry.decals[part]
        if not appearance then
            appearance = Instance.new("SurfaceAppearance")
            appearance.Parent = part
            entry.decals[part] = appearance
        end
        appearance.ColorMap = texture
        appearance.AlphaMode = Enum.AlphaMode.Overlay
    end
end

local function updateGunChams(char, entry)
    if not Config.Chams.GunEnabled then
        if entry.gunHighlight then entry.gunHighlight.Enabled = false end
        return
    end
    if not entry.gunHighlight then
        entry.gunHighlight = Instance.new("Highlight")
        entry.gunHighlight.Parent = chamsFolder
    end
    entry.gunHighlight.Adornee = char:FindFirstChildOfClass("Tool")
    entry.gunHighlight.Enabled = true
    entry.gunHighlight.FillColor = Config.Chams.GunColor
    entry.gunHighlight.FillTransparency = Config.Chams.GunFillTransparency
    entry.gunHighlight.OutlineColor = Config.Chams.GunOutlineColor
    entry.gunHighlight.OutlineTransparency = 0
    entry.gunHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
end

local function applyChamsVisuals(char, entry, fillColor)
    entry.highlight.Adornee = char
    entry.highlight.FillColor = fillColor

    entry.highlight.FillTransparency = (Config.Chams.Style == "Color") and Config.Chams.FillTransparency or 1
    entry.highlight.OutlineColor = Config.Chams.OutlineColor
    entry.highlight.OutlineTransparency = Config.Chams.OutlineTransparency
    entry.highlight.DepthMode = Config.Chams.ThroughWalls
        and Enum.HighlightDepthMode.AlwaysOnTop
        or Enum.HighlightDepthMode.Occluded

    if Config.Chams.Style ~= "Material" then
        for part, mat in pairs(entry.originals) do
            if part.Parent then pcall(function() part.Material = mat end) end
        end
        entry.originals = {}
    end
    if Config.Chams.Style ~= "Texture" then
        for _, appearance in pairs(entry.decals) do
            pcall(function() appearance:Destroy() end)
        end
        entry.decals = {}
    end

    if Config.Chams.Style == "Color" then
        for part, sa in pairs(entry.surfaceAppearances) do
            if sa and part.Parent then
                pcall(function() sa.Parent = part end)
            end
        end
        entry.surfaceAppearances = {}
        entry.strippedParts = {}
    else

        local now = tick()
        if not entry.parts or now - (entry.partsRefreshedAt or 0) >= 1 then
            entry.partsRefreshedAt = now
            local parts = {}
            for _, inst in ipairs(char:GetDescendants()) do
                if inst:IsA("BasePart") then table.insert(parts, inst) end
            end
            entry.parts = parts
        end

        local resolvedMaterial = nil
        if Config.Chams.Style == "Material" then
            local ok, mat = pcall(function() return Enum.Material[Config.Chams.MaterialName] end)
            resolvedMaterial = ok and mat or nil
        end

        for _, part in ipairs(entry.parts) do
            if part.Parent then
                applyChamSkin(part, entry, resolvedMaterial)
            end
        end
    end

    updateGunChams(char, entry)
end

local function updateChamsFor(plr)
    if plr == LocalPlayer or not isAlive(plr) or sameTeam(plr) then
        clearChamsFor(plr)
        return
    end

    local char = plr.Character
    local entry = champCache[plr]
    if not entry then
        entry = { highlight = Instance.new("Highlight"), originals = {}, decals = {}, surfaceAppearances = {}, strippedParts = {} }
        entry.highlight.Parent = chamsFolder
        champCache[plr] = entry
    end

    applyChamsVisuals(char, entry, Config.Chams.FillColor)
end

local selfChamEntry = nil
local function clearSelfChams()
    local entry = selfChamEntry
    if not entry then return end
    selfChamEntry = nil

    if entry.highlight then pcall(function() entry.highlight:Destroy() end) end
    if entry.gunHighlight then pcall(function() entry.gunHighlight:Destroy() end) end
    for part, mat in pairs(entry.originals) do
        if part.Parent then pcall(function() part.Material = mat end) end
    end
    for _, appearance in pairs(entry.decals) do
        pcall(function() appearance:Destroy() end)
    end
    for part, sa in pairs(entry.surfaceAppearances) do
        if sa and part.Parent then
            pcall(function() sa.Parent = part end)
        end
    end
end

local function updateSelfChams()
    local char = Config.Chams.SelfEnabled and LocalPlayer.Character
    if not char then
        clearSelfChams()
        return
    end

    if not selfChamEntry then
        selfChamEntry = { highlight = Instance.new("Highlight"), originals = {}, decals = {}, surfaceAppearances = {}, strippedParts = {} }
        selfChamEntry.highlight.Parent = chamsFolder
    end

    applyChamsVisuals(char, selfChamEntry, Config.Chams.SelfColor)
end

local function updateChams()

    updateSelfChams()

    if not Config.Chams.Enabled then
        for plr in pairs(champCache) do clearChamsFor(plr) end
        return
    end

    for _, plr in ipairs(cachedPlayers) do
        updateChamsFor(plr)
    end

    for plr in pairs(champCache) do
        if not plr.Parent then clearChamsFor(plr) end
    end
end

local chamsCharConns = {}
local function hookChamsCharacterReset(plr)
    if plr == LocalPlayer or chamsCharConns[plr] then return end
    chamsCharConns[plr] = plr.CharacterAdded:Connect(function(char)
        if champCache[plr] then clearChamsFor(plr) end

        task.spawn(function()
            local hum = char:WaitForChild("Humanoid", 5)
            if hum and char.Parent then
                hum.Died:Connect(function()
                    if sameTeam(plr) then return end
                    if Config.ESP.KillAuraEnabled then
                        local hrp = char:FindFirstChild("HumanoidRootPart")
                        if hrp then spawnKillAura(hrp.Position) end
                    end
                    if Config.ESP.KillNotifyEnabled then
                        pcall(function() Library:Notify(plr.Name .. " got tapped by tnd.lol", 3) end)
                    end
                end)
            end
        end)
    end)
end

for _, plr in ipairs(Players:GetPlayers()) do
    hookChamsCharacterReset(plr)
end
local chamsPlayerAddedConn = Players.PlayerAdded:Connect(hookChamsCharacterReset)

Players.PlayerAdded:Connect(function(plr)
    table.insert(cachedPlayers, plr)
end)
Players.PlayerRemoving:Connect(function(plr)
    for i = #cachedPlayers, 1, -1 do
        if cachedPlayers[i] == plr then table.remove(cachedPlayers, i) break end
    end
end)

local selfCharAddedConn = LocalPlayer.CharacterAdded:Connect(function()
    clearSelfChams()
end)

local visibilityRaycastParams = RaycastParams.new()
visibilityRaycastParams.FilterType = Enum.RaycastFilterType.Exclude

local function isTargetVisible(originPos, targetPos, targetChar)
    local myChar = LocalPlayer.Character
    visibilityRaycastParams.FilterDescendantsInstances = myChar and { myChar } or {}

    local result = workspace:Raycast(originPos, targetPos - originPos, visibilityRaycastParams)
    if not result then return true end
    return targetChar ~= nil and result.Instance:IsDescendantOf(targetChar)
end

local function getClosestTarget(fovLimit, partName, requireVisible, center)
    local best, bestDist, bestPos, bestPart = nil, math.huge, nil, nil
    center = center or getAimCenter()
    local eyePos = Camera.CFrame.Position

    for _, plr in ipairs(cachedPlayers) do
        local skip = plr == LocalPlayer or not isAlive(plr) or sameTeam(plr)

        local part = nil
        if not skip then
            local char = plr.Character
            part = char and getPart(char, partName)
            skip = part == nil
        end

        if not skip then
            local screenPos, onScreen = w2vp(part.Position)
            if onScreen and screenPos.Z >= 0 then
                local d = screenDistance(Vector2.new(screenPos.X, screenPos.Y), center)
                if d <= fovLimit and d < bestDist then
                    if not requireVisible or isTargetVisible(eyePos, part.Position, plr.Character) then
                        best, bestDist, bestPos, bestPart = plr, d, part.Position, part
                    end
                end
            end
        end
    end

    return best, bestPos, bestPart
end

local function pickOrKeepTarget(state, fovLimit, partName, stickyEnabled, requireVisible, center)
    if not stickyEnabled then
        state.target = nil
        return getClosestTarget(fovLimit, partName, requireVisible, center)
    end

    if state.target then
        local plr = state.target
        local stillValid = plr.Parent and isAlive(plr) and not sameTeam(plr)
        local part = stillValid and plr.Character and getPart(plr.Character, partName)

        if part then
            local screenPos, onScreen = w2vp(part.Position)

            if onScreen and screenPos.Z >= 0 then
                if not requireVisible or isTargetVisible(Camera.CFrame.Position, part.Position, plr.Character) then
                    return plr, part.Position, part
                end
            end
        end

        state.target = nil
    end

    local best, bestPos, bestPart = getClosestTarget(fovLimit, partName, requireVisible, center)
    state.target = best
    return best, bestPos, bestPart
end

local TI = { frame = nil, image = nil, nameLabel = nil, healthLabel = nil, visibleLabel = nil, cachedUserId = nil }

local function ensureTargetInfoPanel()
    if TI.frame then return end

    TI.frame = Library:Create('Frame', {
        Size = UDim2.fromOffset(220, 70),
        Position = UDim2.new(0.5, -110, 1, -110),
        BackgroundColor3 = Library.MainColor,
        BorderSizePixel = 0,
        Visible = false,
        Parent = Library.ScreenGui,
    })
    Library:Create('UICorner', { CornerRadius = UDim.new(0, 4), Parent = TI.frame })
    local frameStroke = Library:Create('UIStroke', { Color = Library.OutlineColor, Thickness = 1, Parent = TI.frame })

    TI.image = Library:Create('ImageLabel', {
        Size = UDim2.fromOffset(60, 60),
        Position = UDim2.fromOffset(5, 5),
        BackgroundColor3 = Library.BackgroundColor,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Image = "",
        Parent = TI.frame,
    })
    Library:Create('UICorner', { CornerRadius = UDim.new(0, 4), Parent = TI.image })

    pcall(function() Library:AddToRegistry(TI.frame, { BackgroundColor3 = 'MainColor' }, true) end)
    pcall(function() Library:AddToRegistry(TI.image, { BackgroundColor3 = 'BackgroundColor' }, true) end)
    pcall(function() Library:AddToRegistry(frameStroke, { Color = 'OutlineColor' }, true) end)

    TI.nameLabel = Library:CreateLabel({
        Size = UDim2.new(1, -75, 0, 20),
        Position = UDim2.fromOffset(70, 6),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 15,
        Parent = TI.frame,
    }, true)

    TI.healthLabel = Library:CreateLabel({
        Size = UDim2.new(1, -75, 0, 18),
        Position = UDim2.fromOffset(70, 28),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 13,
        Parent = TI.frame,
    }, true)

    TI.visibleLabel = Library:CreateLabel({
        Size = UDim2.new(1, -75, 0, 18),
        Position = UDim2.fromOffset(70, 48),
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 13,
        Parent = TI.frame,
    }, true)
end

local function updateTargetInfoPanel()
    if not Config.TargetInfo.Enabled then
        if TI.frame then TI.frame.Visible = false end
        return
    end

    local plr, pos, part = getClosestTarget(math.huge, Config.Aimbot.TargetPart, false)
    if not (plr and pos) then
        if TI.frame then TI.frame.Visible = false end
        TI.cachedUserId = nil
        return
    end

    ensureTargetInfoPanel()
    TI.frame.Visible = true

    local char = plr.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    TI.nameLabel.Text = plr.Name
    TI.healthLabel.Text = hum
        and ("HP: " .. math.floor(hum.Health) .. " / " .. math.floor(hum.MaxHealth))
        or "HP: ?"

    local visible = isTargetVisible(Camera.CFrame.Position, pos, char)
    TI.visibleLabel.Text = visible and "Visible" or "Not Visible"
    TI.visibleLabel.TextColor3 = visible and Color3.fromRGB(80, 220, 120) or Color3.fromRGB(220, 70, 70)

    if TI.cachedUserId ~= plr.UserId then
        TI.cachedUserId = plr.UserId
        local userId = plr.UserId
        task.spawn(function()
            local ok, content = pcall(function()
                return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
            end)
            if ok and content and TI.cachedUserId == userId then
                TI.image.Image = content
            end
        end)
    end
end

local lastFireTime = 0

local function registerShotAttempt()
    lastFireTime = tick()
end

local function updateCameraFOV()
    if Config.Camera.FOVEnabled then
        Camera.FieldOfView = Config.Camera.FOV
    end
end

local function updateCameraStretch()
    if not Config.CameraStretch.Enabled then return end
    Camera.CFrame = Camera.CFrame * CFrame.new(
        0, 0, 0,
        Config.CameraStretch.X, 0, 0,
        0, Config.CameraStretch.Y, 0,
        0, 0, 1
    )
end

local SKY_PRESETS = {
    Sunset           = "5186800496",
    Night            = "15803128405",
    Space            = "136402262",
    Winter           = "9515174277",
    ClassicRobloxSky = "339406852",
    GhostlyNight     = "248432391",
    GalaxySkybox     = "9016402918",
    HDSpace          = "1121496997",
    NightAlt         = "741300412",
    SunsetAlt        = "97016238",
}
local resolvedSkyCache = {}

local originalSky = Lighting:FindFirstChildOfClass("Sky")
local customSkyInstance = nil

local function clearCustomSky()
    if customSkyInstance then
        pcall(function() customSkyInstance:Destroy() end)
        customSkyInstance = nil
    end
    if originalSky and not originalSky.Parent then
        pcall(function() originalSky.Parent = Lighting end)
    end
end

local function applyCustomSky()
    clearCustomSky()
    if not (Config.World.SkyEnabled and Config.World.SkyCustomId ~= "") then return end

    local assetId = Config.World.SkyCustomId
    local template = resolvedSkyCache[assetId]
    if template == nil then
        local numId = tonumber(assetId)
        template = (numId and loadAssetModel(numId)) or false
        if template then

            template = template:IsA("Sky") and template or template:FindFirstChildWhichIsA("Sky", true)
        end
        resolvedSkyCache[assetId] = template or false
        if not template then
            warn("[BrutalPvP] couldn't load sky asset " .. tostring(assetId)
                .. " — tried InsertService:LoadAsset and game:GetObjects, and found no Sky instance either way.")
        end
    end
    if not template then return end

    local clone = template:Clone()
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then inst:Destroy() end
    end
    if originalSky then originalSky.Parent = nil end
    clone.Parent = Lighting
    customSkyInstance = clone
end

local function updateWorld()
    local W = Config.World

    if W.Fullbright then
        Lighting.Brightness = 2
        Lighting.ClockTime = W.ClockTime
        Lighting.GlobalShadows = false
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    end

    if W.NoFog then
        Lighting.FogStart = 100000
        Lighting.FogEnd = 100000
    elseif W.FogEnabled then
        Lighting.FogColor = W.FogColor
        Lighting.FogStart = W.FogStart
        Lighting.FogEnd = W.FogEnd
    end

    if W.NoAtmosphere then
        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if atm then
            removedAtmosphere = atm
            atm.Parent = nil
        end
    elseif removedAtmosphere then
        removedAtmosphere.Parent = Lighting
        removedAtmosphere = nil
    end

    if W.AtmosphereEnabled then
        local atm = Lighting:FindFirstChildOfClass("Atmosphere")
        if not atm then
            atm = Instance.new("Atmosphere")
            atm.Parent = Lighting
        end
        atm.Density = W.AtmosphereDensity
        atm.Haze = W.AtmosphereHaze
        atm.Glare = W.AtmosphereGlare
        atm.Color = W.AtmosphereColor
    end
end

local function restoreFullbright()
    Lighting.Brightness = originalLighting.Brightness
    Lighting.ClockTime = originalLighting.ClockTime
    Lighting.GlobalShadows = originalLighting.GlobalShadows
    Lighting.Ambient = originalLighting.Ambient
    Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient
end

local function restoreFog()
    Lighting.FogStart = originalLighting.FogStart
    Lighting.FogEnd = originalLighting.FogEnd
    Lighting.FogColor = originalLighting.FogColor
end

local function restoreWorld()
    restoreFullbright()
    restoreFog()
    clearCustomSky()
    local atm = Lighting:FindFirstChildOfClass("Atmosphere")
    if atm then
        if originalAtmosphereProps then
            atm.Density = originalAtmosphereProps.Density
            atm.Haze = originalAtmosphereProps.Haze
            atm.Glare = originalAtmosphereProps.Glare
            atm.Color = originalAtmosphereProps.Color
            atm.Decay = originalAtmosphereProps.Decay
        else
            atm:Destroy()
        end
    end
    if removedAtmosphere then
        removedAtmosphere.Parent = Lighting
        removedAtmosphere = nil
    end
end

local function updateAntiAim()
    if not Config.AntiAim.Enabled then return end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local AA = Config.AntiAim
    if AA.Mode ~= "Desync" and AA.jitterOffset then

        AA.jitterOffset = nil
    end
    if AA.Mode ~= "Reverse" then
        AA.lastReverseLook = nil
    end
    if AA.Mode == "Spin" then
        AA.angle = (AA.angle + AA.Speed) % 360
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, math.rad(AA.angle), 0)
    elseif AA.Mode == "Jitter" then
        AA.flip = not AA.flip
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, AA.flip and math.rad(90) or math.rad(-90), 0)
    elseif AA.Mode == "FakeDown" then
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(math.rad(-85), 0, 0)
    elseif AA.Mode == "Desync" then

        local now = tick()
        if now - (AA.lastDesyncPick or 0) >= AA.DesyncInterval then
            AA.lastDesyncPick = now
            AA.desyncOffset = math.rad((math.random() * 2 - 1) * AA.DesyncRange)
        end
        local _, camYaw = Camera.CFrame:ToEulerAnglesYXZ()
        hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, camYaw + (AA.desyncOffset or 0), 0)

        if AA.PositionJitterEnabled then
            if AA.jitterOffset then
                hrp.CFrame = hrp.CFrame - AA.jitterOffset
                AA.jitterOffset = nil
            end
            if now - (AA.lastJitterPick or 0) >= AA.PositionJitterInterval then
                AA.lastJitterPick = now
                local s = AA.PositionJitterStrength
                AA.jitterOffset = Vector3.new((math.random() * 2 - 1) * s, 0, (math.random() * 2 - 1) * s)
                hrp.CFrame = hrp.CFrame + AA.jitterOffset
            end
        end
    elseif AA.Mode == "Reverse" then

        local cf = Camera.CFrame
        local moveDir = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir = moveDir + cf.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir = moveDir - cf.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir = moveDir - cf.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir = moveDir + cf.RightVector end
        moveDir = Vector3.new(moveDir.X, 0, moveDir.Z)

        if moveDir.Magnitude > 0.05 then
            AA.lastReverseLook = -moveDir.Unit
        end
        if AA.lastReverseLook then
            hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + AA.lastReverseLook)
        end
    end
end

local originalWalkSpeed = nil
local flightVelocity = nil

local function updateSpeed()
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if Config.Movement.SpeedEnabled then
        if originalWalkSpeed == nil then originalWalkSpeed = hum.WalkSpeed end
        hum.WalkSpeed = Config.Movement.Speed
    elseif originalWalkSpeed ~= nil then
        hum.WalkSpeed = originalWalkSpeed
        originalWalkSpeed = nil
    end
end

local function clearFlight()
    if flightVelocity then
        pcall(function() flightVelocity:Destroy() end)
        flightVelocity = nil
    end
end

local function updateFlight()
    if not Config.Movement.FlightEnabled then
        clearFlight()
        return
    end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then
        clearFlight()
        return
    end

    if not flightVelocity or flightVelocity.Parent ~= hrp then
        clearFlight()
        flightVelocity = Instance.new("BodyVelocity")
        flightVelocity.MaxForce = Vector3.new(1, 1, 1) * math.huge
        flightVelocity.Velocity = Vector3.zero
        flightVelocity.Parent = hrp
    end

    local dir = Vector3.zero
    local cf = Camera.CFrame
    if UserInputService:IsKeyDown(Enum.KeyCode.W) then dir = dir + cf.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.S) then dir = dir - cf.LookVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.A) then dir = dir - cf.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.D) then dir = dir + cf.RightVector end
    if UserInputService:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
    if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end

    flightVelocity.Velocity = (dir.Magnitude > 0) and (dir.Unit * Config.Movement.FlightSpeed) or Vector3.zero
end

local emoteTrack = nil

local function stopEmote()
    if emoteTrack then
        pcall(function() emoteTrack:Stop(0) end)
        pcall(function() emoteTrack:Destroy() end)
    end
    emoteTrack = nil
end

local function resolveEmoteAnimation(id)
    local animation = nil

    local okModel, model = pcall(function() return InsertService:LoadAsset(tonumber(id)) end)
    if okModel and model then
        local found = model:FindFirstChildWhichIsA("Animation", true)
        if found then
            animation = Instance.new("Animation")
            animation.AnimationId = found.AnimationId
        end
        pcall(function() model:Destroy() end)
    end

    if not animation then
        local okObjs, objs = pcall(function() return game:GetObjects("rbxassetid://" .. tostring(id)) end)
        if okObjs and objs then
            for _, obj in ipairs(objs) do
                if obj:IsA("Animation") then
                    animation = obj
                    break
                end
                local found = obj:FindFirstChildWhichIsA("Animation", true)
                if found then
                    animation = Instance.new("Animation")
                    animation.AnimationId = found.AnimationId
                    break
                end
            end
        end
    end

    if not animation then
        animation = Instance.new("Animation")
        animation.AnimationId = "rbxassetid://" .. tostring(id)
    end

    return animation
end

local function loadEmote()
    stopEmote()
    if not (Config.Emote.Enabled and Config.Emote.Id ~= "") then return end

    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    local animator = hum:FindFirstChildOfClass("Animator")
    if not animator then
        local ok
        ok, animator = pcall(function() return hum:WaitForChild("Animator", 2) end)
        if not ok then animator = nil end
    end
    if not animator then return end

    local animation = resolveEmoteAnimation(Config.Emote.Id)

    local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
    if not (ok and track) then
        warn("[BrutalPvP] couldn't load emote animation " .. tostring(Config.Emote.Id))
        pcall(function() Library:Notify("Emote: couldn't load animation " .. tostring(Config.Emote.Id), 3) end)
        return
    end

    pcall(function() track.Priority = Enum.AnimationPriority.Action4 end)
    track.Looped = Config.Emote.Loop
    local okPlay = pcall(function() track:Play(0.1) end)
    if not okPlay then
        warn("[BrutalPvP] couldn't play emote animation " .. tostring(Config.Emote.Id))
        pcall(function() Library:Notify("Emote: couldn't play animation " .. tostring(Config.Emote.Id), 3) end)
        return
    end
    pcall(function() track:AdjustSpeed(Config.Emote.Speed) end)
    emoteTrack = track
    pcall(function() Library:Notify("Emote loaded (" .. tostring(Config.Emote.Id) .. ")", 2) end)
end

local function updateEmote()
    if not (Config.Emote.Enabled and Config.Emote.Id ~= "" and Config.Emote.Loop) then return end
    if emoteTrack and not emoteTrack.IsPlaying then
        pcall(function() emoteTrack:Play(0.1) end)
        pcall(function() emoteTrack:AdjustSpeed(Config.Emote.Speed) end)
    end
end

local emoteCharAddedConn = LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    loadEmote()
end)

local KORBLOX_HEADLESS_IDS = { Head = "134082579", LeftLeg = "139607673", RightLeg = "139607718" }
local selfCosmetics = { desc = nil, charKey = nil }

local function applySelfCosmetics()
    if not (Config.Visuals.HeadlessEnabled or Config.Visuals.KorbloxEnabled) then

        if selfCosmetics.charKey and selfCosmetics.desc then
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and char == selfCosmetics.charKey then
                pcall(function() hum:ApplyDescription(selfCosmetics.desc) end)
            end
        end
        return
    end

    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hum then return end

    if selfCosmetics.charKey ~= char then
        local ok, desc = pcall(function() return hum:GetAppliedDescription() end)
        if not (ok and desc) then return end
        if selfCosmetics.desc then pcall(function() selfCosmetics.desc:Destroy() end) end
        selfCosmetics.desc = desc
        selfCosmetics.charKey = char
    end

    local okClone, working = pcall(function() return selfCosmetics.desc:Clone() end)
    if not (okClone and working) then return end

    if Config.Visuals.HeadlessEnabled then working.Head = KORBLOX_HEADLESS_IDS.Head end
    if Config.Visuals.KorbloxEnabled then
        working.LeftLeg = KORBLOX_HEADLESS_IDS.LeftLeg
        working.RightLeg = KORBLOX_HEADLESS_IDS.RightLeg
    end

    for _ = 1, 3 do
        pcall(function() hum:ApplyDescription(working) end)
    end
    pcall(function() working:Destroy() end)
end

local selfCosmeticsCharConn = LocalPlayer.CharacterAdded:Connect(function()
    selfCosmetics.charKey = nil
    task.wait(0.5)
    applySelfCosmetics()
end)

local function destroyTrailSet(set)
    for _, entry in ipairs(set) do
        pcall(function() entry.trail:Destroy() end)
        pcall(function() entry.att0:Destroy() end)
        pcall(function() entry.att1:Destroy() end)
    end
end

local trailState = { main = {}, feet = {} }

local function updateTrails()

    local function makeTrailOn(part, offset, color, lifetime, widthScale)
        local att0 = Instance.new("Attachment")
        att0.Name = "BrutalPvP_TrailAtt0"
        att0.Position = offset
        att0.Parent = part

        local att1 = Instance.new("Attachment")
        att1.Name = "BrutalPvP_TrailAtt1"
        att1.Position = -offset
        att1.Parent = part

        local trail = Instance.new("Trail")
        trail.Attachment0 = att0
        trail.Attachment1 = att1
        trail.Lifetime = lifetime
        trail.MinLength = 0
        trail.FaceCamera = true
        trail.Color = ColorSequence.new(color)

        trail.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(1, 1),
        })
        trail.WidthScale = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(1, 0.15),
        })
        trail.Parent = part

        return { trail = trail, att0 = att0, att1 = att1, part = part }
    end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if not (Config.Visuals.TrailEnabled and hrp) then
        if #trailState.main > 0 then destroyTrailSet(trailState.main); trailState.main = {} end
    elseif #trailState.main == 0 or trailState.main[1].part ~= hrp then
        destroyTrailSet(trailState.main)
        trailState.main = { makeTrailOn(hrp, Vector3.new(0, 1.2, 0), Config.Visuals.TrailColor, Config.Visuals.TrailLifetime, Config.Visuals.TrailWidth) }
    else
        trailState.main[1].trail.Color = ColorSequence.new(Config.Visuals.TrailColor)
        trailState.main[1].trail.Lifetime = Config.Visuals.TrailLifetime
    end

    if not (Config.Visuals.FootTrailsEnabled and char) then
        if #trailState.feet > 0 then destroyTrailSet(trailState.feet); trailState.feet = {} end
        return
    end

    local leftFoot = char:FindFirstChild("LeftFoot") or char:FindFirstChild("Left Leg")
    local rightFoot = char:FindFirstChild("RightFoot") or char:FindFirstChild("Right Leg")
    if not (leftFoot and rightFoot) then
        if #trailState.feet > 0 then destroyTrailSet(trailState.feet); trailState.feet = {} end
        return
    end

    if #trailState.feet == 0 or trailState.feet[1].part ~= leftFoot then
        destroyTrailSet(trailState.feet)
        trailState.feet = {
            makeTrailOn(leftFoot, Vector3.new(0.3, -0.4, 0), Config.Visuals.FootTrailColor, Config.Visuals.FootTrailLifetime, Config.Visuals.FootTrailWidth * 0.4),
            makeTrailOn(rightFoot, Vector3.new(0.3, -0.4, 0), Config.Visuals.FootTrailColor, Config.Visuals.FootTrailLifetime, Config.Visuals.FootTrailWidth * 0.4),
        }
    else
        for _, entry in ipairs(trailState.feet) do
            entry.trail.Color = ColorSequence.new(Config.Visuals.FootTrailColor)
            entry.trail.Lifetime = Config.Visuals.FootTrailLifetime
        end
    end
end

local orbitTextState = { part = nil, labels = nil, angle = 0 }

local function destroyOrbitText()
    if orbitTextState.part then pcall(function() orbitTextState.part:Destroy() end) end
    orbitTextState.part, orbitTextState.labels = nil, nil
end

local function updateOrbitText()
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")

    if not (Config.Visuals.OrbitTextEnabled and hrp) then
        if orbitTextState.part then destroyOrbitText() end
        return
    end

    if not orbitTextState.part then

        local part = Instance.new("Part")
        part.Name = "BrutalPvP_OrbitText"
        part.Size = Vector3.new(4, 1.4, 1.1)
        part.Transparency = 0
        part.Material = Enum.Material.Neon
        part.Color = Color3.fromRGB(10, 10, 10)
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.Parent = chamsFolder

        local labels = {}
        for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
            local gui = Instance.new("SurfaceGui")
            gui.Face = face
            gui.CanvasSize = Vector2.new(400, 140)
            gui.AlwaysOnTop = true
            gui.Parent = part

            local label = Instance.new("TextLabel")
            label.BackgroundTransparency = 1
            label.Size = UDim2.fromScale(1, 1)
            label.Font = Enum.Font.GothamBlack
            label.TextScaled = true
            label.Text = "tnd.lol"
            label.TextStrokeTransparency = 0
            label.Parent = gui

            table.insert(labels, label)
        end

        orbitTextState.part = part
        orbitTextState.labels = labels
    end

    for _, label in ipairs(orbitTextState.labels) do
        label.TextColor3 = Config.Visuals.OrbitTextColor
    end

    orbitTextState.angle = (orbitTextState.angle + Config.Visuals.OrbitTextSpeed / 60) % 360
    local rad = math.rad(orbitTextState.angle)
    local radius = Config.Visuals.OrbitTextRadius
    local offset = Vector3.new(math.cos(rad) * radius, Config.Visuals.OrbitTextHeight, math.sin(rad) * radius)
    local position = hrp.Position + offset

    orbitTextState.part.CFrame = CFrame.new(position, position + Vector3.new(offset.X, 0, offset.Z))
end

local function detachAura()
    if activeAura.holder then
        pcall(function() activeAura.holder:Destroy() end)
    end
    activeAura.holder = nil
    activeAura.root = nil
    activeAura.offsets = nil
end

local function attachAura()

    auraLoadGen = auraLoadGen + 1
    local myGen = auraLoadGen

    detachAura()
    if not (Config.Aura.Enabled and Config.Aura.CustomId ~= "") then return end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    local assetId = Config.Aura.CustomId
    local template = resolvedCaches.aura[assetId]
    if template == nil then
        template = resolveAuraTemplate(assetId) or false
        resolvedCaches.aura[assetId] = template
        if not template then
            warn("[BrutalPvP] couldn't load aura asset " .. tostring(assetId)
                .. " — tried both InsertService:LoadAsset and game:GetObjects, neither worked on this executor. "
                .. "Unlike textures there's no fallback that makes sense (a Model id can't be used directly as "
                .. "a VFX effect), so if both of those are blocked here, auras genuinely can't run on this "
                .. "executor — nothing below the engine level left to route around.")
        end
    end
    if not template then return end

    local clone = template:Clone()

    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("Script") or inst:IsA("LocalScript") then
            inst:Destroy()
        end
    end

    local subChildren = {}
    for _, child in ipairs(clone:GetChildren()) do
        if child:IsA("Model") or child:IsA("Folder") then
            table.insert(subChildren, child)
        end
    end
    if #subChildren > 1 then
        local names = {}
        for _, c in ipairs(subChildren) do table.insert(names, c.Name) end

        if Options and Options.AuraSubPart then
            pcall(function() Options.AuraSubPart:SetValues(names) end)
        end

        print(("[BrutalPvP] this aura pack bundles %d variants: %s — pick one from the Sub-Part dropdown"):format(
            #names, table.concat(names, ", ")))

        local chosen = nil
        for _, c in ipairs(subChildren) do
            if c.Name == Config.Aura.SubPart then chosen = c end
        end
        chosen = chosen or subChildren[1]
        for _, c in ipairs(subChildren) do
            if c ~= chosen then c:Destroy() end
        end
    end

    clone.Parent = chamsFolder

    local root = clone:IsA("BasePart") and clone or clone:FindFirstChildWhichIsA("BasePart", true)
    if not root then
        clone:Destroy()
        return
    end

    local parts = {}
    for _, inst in ipairs(clone:GetDescendants()) do
        if inst:IsA("BasePart") then table.insert(parts, inst) end
    end
    if clone:IsA("BasePart") then table.insert(parts, clone) end

    for _, part in ipairs(parts) do
        part.Anchored = (part == root)
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.Massless = true
        part.Transparency = 1
    end

    local offsets = {}
    local originalSizes = {}
    for _, part in ipairs(parts) do
        originalSizes[part] = part.Size
        if part ~= root then
            offsets[part] = root.CFrame:ToObjectSpace(part.CFrame)
        end
    end

    root.CFrame = hrp.CFrame
    for part, offset in pairs(offsets) do
        part.CFrame = root.CFrame * offset
    end

    if myGen ~= auraLoadGen then

        pcall(function() clone:Destroy() end)
        return
    end

    activeAura.holder = clone
    activeAura.root = root
    activeAura.offsets = offsets
    activeAura.originalSizes = originalSizes
end

local function updateAuraFollow()
    local root = activeAura.root
    if not (root and root.Parent) then

        if Config.Aura.Enabled and Config.Aura.CustomId ~= "" then
            attachAura()
        end
        return
    end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    root.CFrame = hrp.CFrame
    root.CanCollide = false
    root.CanTouch = false
    root.CanQuery = false
    root.Massless = true
    if activeAura.originalSizes and activeAura.originalSizes[root] then
        root.Size = activeAura.originalSizes[root] * Config.Aura.Scale
    end

    if activeAura.offsets then
        local scale = Config.Aura.Scale
        for part, offset in pairs(activeAura.offsets) do
            if part.Parent then

                local scaledOffset = CFrame.new(offset.Position * scale) * (offset - offset.Position)
                part.CFrame = root.CFrame * scaledOffset
                part.CanCollide = false
                part.CanTouch = false
                part.CanQuery = false
                part.Massless = true
                local origSize = activeAura.originalSizes and activeAura.originalSizes[part]
                if origSize then part.Size = origSize * scale end
            end
        end
    end
end

local auraCharConn = LocalPlayer.CharacterAdded:Connect(function()
    task.wait(0.5)
    attachAura()
end)

local _acSkipCounter = 0

local function updateAimbot()

    if not (Config.Aimbot.Enabled and (aimHeld or Config.Aimbot.LookAtTarget)) then
        aimStickyState.target = nil
        return
    end

    local _, targetPos = pickOrKeepTarget(aimStickyState, Config.Aimbot.FOV, Config.Aimbot.TargetPart, Config.Aimbot.StickyAim, Config.Aimbot.VisibleCheck)
    if not targetPos then return end

    local currentCFrame = Camera.CFrame
    local toTarget = (targetPos - currentCFrame.Position).Unit
    local currentLook = currentCFrame.LookVector

    local angleDeg = math.deg(math.acos(math.clamp(currentLook:Dot(toTarget), -1, 1)))
    if angleDeg < 2 then return end

    _acSkipCounter = _acSkipCounter + 1
    if _acSkipCounter % (math.random(3, 5)) == 0 then return end

    local desiredCFrame = CFrame.new(currentCFrame.Position, targetPos)

    local MAX_DEG = 1.5
    local function cappedMove(lerp)
        local moved = currentCFrame:Lerp(desiredCFrame, lerp)
        local movedLook = moved.LookVector
        local actualDeg = math.deg(math.acos(math.clamp(currentLook:Dot(movedLook), -1, 1)))
        if actualDeg > MAX_DEG then
            local cappedLerp = lerp * (MAX_DEG / actualDeg)
            return currentCFrame:Lerp(desiredCFrame, cappedLerp)
        end
        return moved
    end

    if Config.Aimbot.Smoothness <= 0 then

        Camera.CFrame = cappedMove(1)
    else

        local lerpFactor = 1 - math.min(Config.Aimbot.Smoothness, 0.95)
        Camera.CFrame = cappedMove(lerpFactor)
    end
end

local silentFovCircle = nil
local targetTracer = nil

local function setupFovCircle()
    fovCircle = Drawing.new("Circle")
    fovCircle.Thickness = 1
    fovCircle.NumSides = 48
    fovCircle.Filled = false
    fovCircle.Transparency = 0.5
    fovCircle.Visible = false

    silentFovCircle = Drawing.new("Circle")
    silentFovCircle.Thickness = 1
    silentFovCircle.NumSides = 48
    silentFovCircle.Filled = false
    silentFovCircle.Transparency = 0.5
    silentFovCircle.Visible = false

    targetTracer = Drawing.new("Line")
    targetTracer.Thickness = 1
    targetTracer.Visible = false
end

local function updateFovCircle()

    if not (fovCircle and Config.Aimbot.ShowFOVCircle and aimHeld) then
        if fovCircle then fovCircle.Visible = false end
        return
    end
    fovCircle.Radius = Config.Aimbot.FOV
    fovCircle.Position = getAimCenter()
    fovCircle.Color = Config.Aimbot.CircleColor
    fovCircle.Visible = true
end

local function updateSilentFovCircle()
    if not (silentFovCircle and Config.SilentAim.ShowFOVCircle and fireHeld) then
        if silentFovCircle then silentFovCircle.Visible = false end
        return
    end
    silentFovCircle.Radius = Config.SilentAim.FOV

    silentFovCircle.Position = Vector2.new(LocalMouse.X, LocalMouse.Y)
    silentFovCircle.Color = Config.SilentAim.CircleColor
    silentFovCircle.Visible = true
end

local function updateTargetTracer()
    if not (targetTracer and Config.SilentAim.TargetTracer and silentLockPos) then
        if targetTracer then targetTracer.Visible = false end
        return
    end
    local screenPos, visible = w2vp(silentLockPos)
    if not visible then
        targetTracer.Visible = false
        return
    end
    targetTracer.From = Vector2.new(LocalMouse.X, LocalMouse.Y)
    targetTracer.To = Vector2.new(screenPos.X, screenPos.Y)
    targetTracer.Color = Config.SilentAim.TargetTracerColor
    targetTracer.Visible = true
end

local crosshairLines = {}
local crosshairLabel = nil

local function setupCrosshair()
    for _, key in ipairs({ "top", "bottom", "left", "right" }) do
        local l = Drawing.new("Line")
        l.Thickness = 1
        l.Visible = false
        crosshairLines[key] = l
    end
    crosshairLabel = Drawing.new("Text")
    crosshairLabel.Text = "tnd.lol"
    crosshairLabel.Size = 14
    crosshairLabel.Center = true
    crosshairLabel.Outline = true
    crosshairLabel.Font = ESP_FONT
    crosshairLabel.Visible = false
end

local function getCrosshairPos()
    if Config.Crosshair.LockOnTarget then
        if Config.SilentAim.Enabled and fireHeld and silentLockPos then
            local sp, vis = w2vp(silentLockPos)
            if vis then return Vector2.new(sp.X, sp.Y) end
        end
        if Config.Aimbot.Enabled and aimHeld and aimStickyState.target then
            local tChar = aimStickyState.target.Character
            local part = tChar and getPart(tChar, Config.Aimbot.TargetPart)
            if part then
                local sp, vis = w2vp(part.Position)
                if vis then return Vector2.new(sp.X, sp.Y) end
            end
        end

        local _, pos = getClosestTarget(150, Config.Aimbot.TargetPart, false)
        if pos then
            local sp, vis = w2vp(pos)
            if vis then return Vector2.new(sp.X, sp.Y) end
        end
    end

    if Config.Crosshair.FollowMouse then
        return getAimCenter()
    end

    local vp = Camera.ViewportSize
    return Vector2.new(vp.X / 2, vp.Y / 2)
end

local function updateCrosshair()
    if not Config.Crosshair.Enabled then
        for _, l in pairs(crosshairLines) do l.Visible = false end
        if crosshairLabel then crosshairLabel.Visible = false end
        return
    end

    local center = getCrosshairPos()
    local gap, len = Config.Crosshair.Gap, Config.Crosshair.Length
    local color, thickness = Config.Crosshair.Color, Config.Crosshair.Thickness

    crosshairLines.top.From, crosshairLines.top.To =
        Vector2.new(center.X, center.Y - gap - len), Vector2.new(center.X, center.Y - gap)
    crosshairLines.bottom.From, crosshairLines.bottom.To =
        Vector2.new(center.X, center.Y + gap), Vector2.new(center.X, center.Y + gap + len)
    crosshairLines.left.From, crosshairLines.left.To =
        Vector2.new(center.X - gap - len, center.Y), Vector2.new(center.X - gap, center.Y)
    crosshairLines.right.From, crosshairLines.right.To =
        Vector2.new(center.X + gap, center.Y), Vector2.new(center.X + gap + len, center.Y)

    for _, l in pairs(crosshairLines) do
        l.Color = color
        l.Thickness = thickness
        l.Visible = true
    end

    if Config.Crosshair.ShowLabel then
        crosshairLabel.Position = Vector2.new(center.X, center.Y + gap + len + 10)
        crosshairLabel.Color = color
        crosshairLabel.Visible = true
    else
        crosshairLabel.Visible = false
    end
end

local function updateSilentAim()
    if not (Config.SilentAim.Enabled and fireHeld) then
        silentLockPos, silentLockPart = nil, nil
        return
    end

    local mouseCenter = Vector2.new(LocalMouse.X, LocalMouse.Y)
    local _, pos, part = pickOrKeepTarget(
        silentStickyState, Config.SilentAim.FOV, Config.SilentAim.TargetPart,
        Config.SilentAim.StickyAim, Config.SilentAim.VisibleCheck, mouseCenter
    )

    if pos then
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hrp and (pos - hrp.Position).Magnitude > Config.SilentAim.Range then
            pos, part = nil, nil
        end
    end
    silentLockPos, silentLockPart = pos, part

    if Config.SilentAim.LookAtTarget and silentLockPos then
        Camera.CFrame = CFrame.new(Camera.CFrame.Position, silentLockPos)
    end
end

local function silentAimFinalDirection(origin, realDir, realMagnitude)
    if math.random() * 100 > Config.SilentAim.HitChance then
        return nil
    end

    local aimPoint = silentLockPos
    if Config.SilentAim.Prediction > 0 and silentLockPart then
        local ok, vel = pcall(function() return silentLockPart.AssemblyLinearVelocity end)
        if ok and vel then
            aimPoint = aimPoint + vel * Config.SilentAim.Prediction
        end
    end

    local toTarget = aimPoint - origin
    if toTarget.Magnitude <= 0 then return nil end
    local idealDir = toTarget.Unit

    local blend = math.clamp(Config.SilentAim.Smoothness / 100, 0, 1)
    local finalDir = (blend > 0) and realDir:Lerp(idealDir, 1 - blend) or idealDir
    return finalDir.Unit * realMagnitude
end

local function methodActive(name)

    if Config.SilentAim.StealthMode then
        return name == "MouseHit"
    end
    local m = Config.SilentAim.Method
    return m == "All" or m == name
end

local oldMouseIndex
local mouseHookOk = (not Config.SilentAim.StealthMode) and pcall(function()
    oldMouseIndex = hookmetamethod(LocalMouse, "__index", newcclosure(function(self, key)
        if _adonisPassthrough then return oldMouseIndex(self, key) end
        if Config.SilentAim.Enabled and fireHeld and silentLockPos and methodActive("MouseHit") and not checkcaller() then
            if key == "Hit" then
                if math.random() * 100 <= Config.SilentAim.HitChance then
                    local aimPoint = silentLockPos
                    if Config.SilentAim.Prediction > 0 and silentLockPart then
                        local ok, vel = pcall(function() return silentLockPart.AssemblyLinearVelocity end)
                        if ok and vel then aimPoint = aimPoint + vel * Config.SilentAim.Prediction end
                    end
                    return CFrame.new(aimPoint)
                end
            elseif key == "Target" and silentLockPart then
                return silentLockPart
            end
        end
        return oldMouseIndex(self, key)
    end))
end)
if mouseHookOk and oldMouseIndex then
    print("[BrutalPvP] Silent Aim: MouseHit method installed OK")
else
    warn("[BrutalPvP] Silent Aim: MouseHit method FAILED to install — this executor may not support hooking this instance")
end

local LEGACY_RAY_METHODS = {
    FindPartOnRay = true,
    FindPartOnRayWithIgnoreList = true,
    FindPartOnRayWithWhitelist = true,
}

local function tryMagicBulletRewrite(args)
    local okHit, hit = pcall(function() return LocalMouse.Hit end)
    if not (okHit and hit) then return false end
    local mouseHit = hit.Position

    local aimPoint = silentLockPos
    if Config.SilentAim.Prediction > 0 and silentLockPart then
        local okVel, vel = pcall(function() return silentLockPart.AssemblyLinearVelocity end)
        if okVel and vel then aimPoint = aimPoint + vel * Config.SilentAim.Prediction end
    end

    local magicMode = Config.SilentAim.MagicBullet and aimPoint
    local rewrote = false
    for i, v in ipairs(args) do
        if typeof(v) == "Vector3" then
            local nearMouse = (v - mouseHit).Magnitude <= 4
            local nearLock  = magicMode and (v - aimPoint).Magnitude <= 24
            if nearMouse or nearLock then
                args[i] = aimPoint
                rewrote = true
            end
        end
    end
    return rewrote
end

local oldNamecall
local namecallOk = (not Config.SilentAim.StealthMode) and pcall(function()
    oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)

        if _adonisPassthrough then return oldNamecall(self, ...) end

        if checkcaller() then
            return oldNamecall(self, ...)
        end
        if typeof(self) ~= "Instance" then
            return oldNamecall(self, ...)
        end

        local method = getnamecallmethod()

        if method == "TakeDamage" and self:IsA("Humanoid")
            and (Config.ESP.HitSoundEnabled or Config.ESP.HitFXEnabled or Config.ESP.HitChamsEnabled
                or Config.ESP.HitNotifyEnabled or Config.ESP.HitNumbersEnabled)
            then
            local amount = ...
            if typeof(amount) == "number" and amount > 0
                and (tick() - lastFireTime) <= Config.ESP.HitConfirmWindow then
                local char = self.Parent
                local plr = char and Players:GetPlayerFromCharacter(char)
                if plr and plr ~= LocalPlayer and not sameTeam(plr) then
                    local hitPart = getPart(char, Config.Aimbot.TargetPart)
                    if Config.ESP.HitSoundEnabled then playHitSound() end
                    if Config.ESP.HitFXEnabled and hitPart then spawnHitFX(hitPart.Position) end
                    if Config.ESP.HitChamsEnabled then spawnHitChams(char) end
                    if Config.ESP.HitNumbersEnabled and hitPart then
                        local sp, vis = w2vp(hitPart.Position)
                        if vis then spawnHitNumber(Vector2.new(sp.X, sp.Y), amount) end
                    end
                    if Config.ESP.HitNotifyEnabled then
                        local tool = char:FindFirstChildOfClass("Tool")
                        pcall(function()
                            Library:Notify(plr.Name .. " has been hit by " .. (tool and tool.Name or "something"), 2)
                        end)
                    end
                end
            end
        end

        if Config.SilentAim.Enabled and fireHeld and silentLockPos then
            if self == workspace then
                if method == "Raycast" and methodActive("Raycast") then
                    local args = { ... }
                    local origin, direction = args[1], args[2]
                    if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then

                        local camPos = Camera.CFrame.Position
                        local originOk = (origin - camPos).Magnitude <= 20
                        if originOk then
                            local newDir = silentAimFinalDirection(origin, direction.Unit, direction.Magnitude)
                            if newDir then
                                args[2] = newDir
                                return oldNamecall(self, unpack(args))
                            end
                        end
                    end
                elseif LEGACY_RAY_METHODS[method] and methodActive("FindPartOnRay") then
                    local args = { ... }
                    local ray = args[1]
                    if typeof(ray) == "Ray" then
                        local camPos = Camera.CFrame.Position
                        local originOk = (ray.Origin - camPos).Magnitude <= 20
                        if originOk then
                            local newDir = silentAimFinalDirection(ray.Origin, ray.Direction.Unit, ray.Direction.Magnitude)
                            if newDir then
                                args[1] = Ray.new(ray.Origin, newDir)
                                return oldNamecall(self, unpack(args))
                            end
                        end
                    end
                end
            elseif method == "FireServer" then
                local doRemoteArgs = Config.SilentAim.Method == "RemoteArgs"
                local doMagicBullet = Config.SilentAim.MagicBullet and Config.SilentAim.Enabled and fireHeld and silentLockPos
                if doRemoteArgs or doMagicBullet then
                    if math.random() * 100 <= Config.SilentAim.HitChance then
                        local args = { ... }
                        if tryMagicBulletRewrite(args) then
                            return oldNamecall(self, unpack(args))
                        end
                    end
                end
            end
        end

        return oldNamecall(self, ...)
    end))
end)
if namecallOk and oldNamecall then
    print("[BrutalPvP] Silent Aim: Raycast/FindPartOnRay/RemoteArgs methods + TakeDamage hit-confirm installed OK")
else
    warn("[BrutalPvP] Silent Aim: Raycast/FindPartOnRay/RemoteArgs methods + TakeDamage hit-confirm FAILED to install — this executor may not support hooking game.__namecall")
end

task.defer(function()
    local RS = game:GetService("ReplicatedStorage")
    local adonisRE = RS:FindFirstChild("d03682d6-7f03-4979-ab13-597331a85d9d")
    if not adonisRE then

        adonisRE = RS:WaitForChild("d03682d6-7f03-4979-ab13-597331a85d9d", 10)
    end
    if not adonisRE then
        warn("[BrutalPvP] Adonis passthrough: GUID RemoteEvent not found — skipping wrap")
        return
    end
    local ok, conns = pcall(getconnections, adonisRE.OnClientEvent)
    if not ok or not conns or not conns[1] then
        warn("[BrutalPvP] Adonis passthrough: could not get connections — skipping wrap")
        return
    end
    local origFn = conns[1].Function
    conns[1]:Disconnect()
    adonisRE.OnClientEvent:Connect(function(...)
        _adonisPassthrough = true
        pcall(origFn, ...)
        _adonisPassthrough = false
    end)
    print("[BrutalPvP] Adonis passthrough: OnClientEvent wrapped OK")
end)

if Config.SilentAim.StealthMode then
    local origRC
    local rcOk = pcall(function()
        origRC = hookfunction(workspace.Raycast, function(self, origin, direction, params)
            if Config.SilentAim.Enabled and fireHeld and silentLockPos then
                if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                    local camPos = Camera.CFrame.Position
                    if (origin - camPos).Magnitude <= 20 then
                        local newDir = silentAimFinalDirection(origin, direction.Unit, direction.Magnitude)
                        if newDir then direction = newDir end
                    end
                end
            end
            return origRC(self, origin, direction, params)
        end)
    end)
    if rcOk then
        print("[BrutalPvP] StealthMode: hookfunction Raycast OK")
    else
        warn("[BrutalPvP] StealthMode: hookfunction Raycast failed — executor may not support C-func hooking")
    end

    local origFPOR
    pcall(function()
        origFPOR = hookfunction(workspace.FindPartOnRay, function(self, ray, ...)
            if Config.SilentAim.Enabled and fireHeld and silentLockPos then
                if typeof(ray) == "Ray" then
                    local camPos = Camera.CFrame.Position
                    if (ray.Origin - camPos).Magnitude <= 20 then
                        local newDir = silentAimFinalDirection(ray.Origin, ray.Direction.Unit, ray.Direction.Magnitude)
                        if newDir then ray = Ray.new(ray.Origin, newDir) end
                    end
                end
            end
            return origFPOR(self, ray, ...)
        end)
    end)
end

local function updateHeldKeys()
    local aimOpt, fireOpt, hitConfirmOpt = Options.AimbotKey, Options.SilentKey, Options.HitConfirmKey

    local gpAim  = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2)
    local gpFire = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)

    local newAimHeld = isMobile or gpAim or (aimOpt and aimOpt:GetState() or false)
    if newAimHeld ~= aimHeld then
        aimHeld = newAimHeld
        if not aimHeld then aimStickyState.target = nil end
    end

    local newFireHeld = isMobile or gpFire or (fireOpt and fireOpt:GetState() or false)
    if newFireHeld ~= fireHeld then
        fireHeld = newFireHeld
        if not fireHeld then
            silentStickyState.target = nil
        end
    end

    if fireHeld or (hitConfirmOpt and hitConfirmOpt:GetState()) then
        registerShotAttempt()
    end
end

local function armTeleportReinject()
    if not Config.Settings.AutoLoadEnabled then return end

    if not queue_on_teleport then
        warn("[BrutalPvP] Auto Load: this executor doesn't expose queue_on_teleport.")
        pcall(function() Library:Notify("Auto Load: your executor doesn't support queue_on_teleport", 4) end)
        return
    end

    local path = Config.Settings.AutoLoadPath
    if not (path and path ~= "") then
        pcall(function() Library:Notify("Auto Load: set a script file path first", 3) end)
        return
    end

    if not (isfile and readfile) then
        warn("[BrutalPvP] Auto Load: this executor doesn't expose isfile/readfile.")
        pcall(function() Library:Notify("Auto Load: your executor doesn't support isfile/readfile", 4) end)
        return
    end

    if not isfile(path) then
        warn("[BrutalPvP] Auto Load: no file at \"" .. tostring(path) .. "\"")
        pcall(function() Library:Notify("Auto Load: no file found at \"" .. tostring(path) .. "\" (path is relative to your executor's workspace, not a Windows path)", 5) end)
        return
    end

    local ok, source = pcall(readfile, path)
    if not (ok and source and source ~= "") then
        warn("[BrutalPvP] Auto Load: couldn't read \"" .. tostring(path) .. "\"")
        pcall(function() Library:Notify("Auto Load: couldn't read the file at \"" .. tostring(path) .. "\"", 4) end)
        return
    end

    local okQueue = pcall(queue_on_teleport, source)
    if not okQueue then
        warn("[BrutalPvP] Auto Load: queue_on_teleport threw for \"" .. tostring(path) .. "\"")
        pcall(function() Library:Notify("Auto Load: queue_on_teleport failed", 4) end)
        return
    end

    pcall(function() Library:Notify("Auto Load armed (" .. tostring(path) .. ")", 2) end)
end

local TELEPORT_SNAPSHOT_NAME = "_TeleportSnapshot"
local lastTeleportSnapshotAt = 0

local function teleportSnapshotPath()
    return SaveManager.Folder .. "/settings/" .. TELEPORT_SNAPSHOT_NAME .. ".json"
end

local function updateTeleportSnapshot()
    if not (Config.Settings.AutoLoadEnabled and queue_on_teleport) then return end
    local now = tick()
    if now - lastTeleportSnapshotAt < 3 then return end
    lastTeleportSnapshotAt = now
    pcall(function() SaveManager:Save(TELEPORT_SNAPSHOT_NAME) end)
end

local Window = Library:CreateWindow({
    Title = "TND Client",
    Center = true,
    AutoShow = true,
    TabPadding = 8,
    MenuFadeTime = 0.2,
})

if isMobile then
    task.defer(function()
        local libGui = rawget(Library, "GUI") or rawget(Library, "Gui")
        if libGui then
            for _, child in ipairs(libGui:GetChildren()) do
                if child:IsA("Frame") then
                    local existing = child:FindFirstChildOfClass("UIScale")
                    local s = existing or Instance.new("UIScale")
                    s.Scale = 0.62
                    if not existing then s.Parent = child end
                    break
                end
            end
        end

        UserInputService.TouchStarted:Connect(function(touch, processed)
            if processed then return end
            local gui = game:GetService("Players").LocalPlayer.PlayerGui
            local objs = game:GetService("CoreGui"):GetGuiObjectsAtPosition(touch.Position.X, touch.Position.Y)
            for _, obj in ipairs(objs) do
                if obj:IsA("GuiButton") then
                    obj:FireButton1Down()
                elseif obj:IsA("TextBox") then
                    obj:CaptureFocus()
                end
            end
        end)

        UserInputService.TouchEnded:Connect(function(touch, processed)
            if processed then return end
            local objs = game:GetService("CoreGui"):GetGuiObjectsAtPosition(touch.Position.X, touch.Position.Y)
            for _, obj in ipairs(objs) do
                if obj:IsA("GuiButton") then
                    obj:FireButton1Up()
                end
            end
        end)
    end)
end

local Tabs = {
    Visuals  = Window:AddTab("Visuals"),
    Combat   = Window:AddTab("Combat"),
    Movement = Window:AddTab("Movement"),
    Misc     = Window:AddTab("Misc"),
    World    = Window:AddTab("World"),
    Config   = Window:AddTab("Config"),
}

local ESPBox = Tabs.Visuals:AddLeftGroupbox("ESP")

ESPBox:AddToggle("ESPEnabled", {
    Text = "Enable ESP", Default = Config.ESP.Enabled,
    Callback = function(v) Config.ESP.Enabled = v end,
})
ESPBox:AddDropdown("ESPBoxStyle", {
    Values = { "None", "2D", "Filled", "3D" }, Default = 2,
    Text = "Box Style",
    Callback = function(v) Config.ESP.BoxStyle = v end,
})
ESPBox:AddToggle("ESPSkeleton", {
    Text = "Skeleton", Default = Config.ESP.Skeleton,
    Callback = function(v) Config.ESP.Skeleton = v end,
})
ESPBox:AddLabel("Skeleton Color"):AddColorPicker("ESPSkeletonColor", {
    Default = Config.ESP.SkeletonColor, Title = "Skeleton Color",
    Callback = function(v) Config.ESP.SkeletonColor = v end,
})
ESPBox:AddToggle("ESPChinaHat", {
    Text = "China Hat", Default = Config.ESP.ChinaHat,
    Callback = function(v) Config.ESP.ChinaHat = v end,
})
ESPBox:AddLabel("China Hat Color"):AddColorPicker("ESPChinaHatColor", {
    Default = Config.ESP.ChinaHatColor, Title = "China Hat Color",
    Callback = function(v) Config.ESP.ChinaHatColor = v end,
})
ESPBox:AddToggle("ESPTracers", {
    Text = "Tracers", Default = Config.ESP.Tracers,
    Callback = function(v) Config.ESP.Tracers = v end,
})
ESPBox:AddLabel("Tracer Color"):AddColorPicker("ESPTracerColor", {
    Default = Config.ESP.TracerColor, Title = "Tracer Color",
    Callback = function(v) Config.ESP.TracerColor = v end,
})
ESPBox:AddDropdown("ESPTracerPosition", {
    Values = { "Top", "Middle", "Bottom" }, Default = 3,
    Text = "Tracer Position",
    Callback = function(v) Config.ESP.TracerPosition = v end,
})
ESPBox:AddSlider("ESPHitConfirmWindow", {
    Text = "Hit Confirm Window (sec)", Default = Config.ESP.HitConfirmWindow,
    Min = 0.1, Max = 2, Rounding = 2, Compact = false,
    Callback = function(v) Config.ESP.HitConfirmWindow = v end,
})

ESPBox:AddLabel("Hit Confirm Fire Key"):AddKeyPicker("HitConfirmKey", {
    Default = "MB1", Mode = "Hold", Text = "Hit Confirm Fire Key",
})
ESPBox:AddToggle("ESPHitSound", {
    Text = "Hit Sound", Default = Config.ESP.HitSoundEnabled,
    Callback = function(v) Config.ESP.HitSoundEnabled = v end,
})
ESPBox:AddDropdown("ESPHitSoundName", {
    Values = { "Default", "Bell", "Bubble", "Pop", "Fatality", "Bonk", "Minecraft", "MarioCoin", "CSGO", "TF2Crit", "Cod", "Lazer", "Neverlose" },
    Default = 1, Text = "Hit Sound Type",
    Callback = function(v) Config.ESP.HitSoundName = v end,
})
ESPBox:AddSlider("ESPHitSoundVolume", {
    Text = "Hit Sound Volume", Default = Config.ESP.HitSoundVolume,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.ESP.HitSoundVolume = v end,
})
ESPBox:AddToggle("ESPHitNotify", {
    Text = "Hit Notifications", Default = Config.ESP.HitNotifyEnabled,
    Callback = function(v) Config.ESP.HitNotifyEnabled = v end,
})
ESPBox:AddToggle("ESPKillNotify", {
    Text = "Kill Notifications", Default = Config.ESP.KillNotifyEnabled,
    Callback = function(v) Config.ESP.KillNotifyEnabled = v end,
})
ESPBox:AddToggle("ESPHitNumbers", {
    Text = "Hit Numbers", Default = Config.ESP.HitNumbersEnabled,
    Callback = function(v) Config.ESP.HitNumbersEnabled = v end,
})
ESPBox:AddLabel("Hit Number Color"):AddColorPicker("ESPHitNumberColor", {
    Default = Config.ESP.HitNumberColor, Title = "Hit Number Color",
    Callback = function(v) Config.ESP.HitNumberColor = v end,
})
ESPBox:AddToggle("ESPHitFX", {
    Text = "Hit FX (Real VFX)", Default = Config.ESP.HitFXEnabled,
    Callback = function(v) Config.ESP.HitFXEnabled = v end,
})
ESPBox:AddDropdown("ESPHitFXPreset", {
    Values = { "Custom", "Burst", "Sparks", "Gun", "Glitch" }, Default = 1,
    Text = "Hit FX Preset",
    Callback = function(v)
        Config.ESP.HitFXPreset = v
        if v ~= "Custom" then
            Config.ESP.HitFXCustomId = HITFX_PRESETS[v]
            if Options.ESPHitFXCustomId then Options.ESPHitFXCustomId:SetValue(HITFX_PRESETS[v]) end
        end
    end,
})
ESPBox:AddInput("ESPHitFXCustomId", {
    Text = "Custom Hit FX Asset Id", Default = Config.ESP.HitFXCustomId,
    Numeric = true,
    Callback = function(v)
        Config.ESP.HitFXCustomId = v
        Config.ESP.HitFXPreset = "Custom"
    end,
})
ESPBox:AddSlider("ESPHitFXDuration", {
    Text = "Hit FX Duration", Default = Config.ESP.HitFXDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = false,
    Callback = function(v) Config.ESP.HitFXDuration = v end,
})
ESPBox:AddSlider("ESPHitFXEmitCount", {
    Text = "Hit FX Particle Count", Default = Config.ESP.HitFXEmitCount,
    Min = 1, Max = 100, Rounding = 0, Compact = false,
    Callback = function(v) Config.ESP.HitFXEmitCount = v end,
})
ESPBox:AddToggle("ESPHitChams", {
    Text = "Hit Chams (freeze + fade on hit)", Default = Config.ESP.HitChamsEnabled,
    Callback = function(v) Config.ESP.HitChamsEnabled = v end,
})
ESPBox:AddLabel("Hit Chams Fill Color"):AddColorPicker("ESPHitChamsColor", {
    Default = Config.ESP.HitChamsColor, Title = "Hit Chams Fill Color",
    Callback = function(v) Config.ESP.HitChamsColor = v end,
})
ESPBox:AddSlider("ESPHitChamsFillTransparency", {
    Text = "Hit Chams Fill Transparency", Default = Config.ESP.HitChamsFillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.ESP.HitChamsFillTransparency = v end,
})
ESPBox:AddLabel("Hit Chams Outline Color"):AddColorPicker("ESPHitChamsOutlineColor", {
    Default = Config.ESP.HitChamsOutlineColor, Title = "Hit Chams Outline Color",
    Callback = function(v) Config.ESP.HitChamsOutlineColor = v end,
})
ESPBox:AddSlider("ESPHitChamsDuration", {
    Text = "Hit Chams Fade Duration", Default = Config.ESP.HitChamsDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = false,
    Callback = function(v) Config.ESP.HitChamsDuration = v end,
})
ESPBox:AddToggle("ESPKillAura", {
    Text = "Kill Aura (plays on their death)", Default = Config.ESP.KillAuraEnabled,
    Callback = function(v) Config.ESP.KillAuraEnabled = v end,
})
ESPBox:AddDropdown("ESPKillAuraPreset", {
    Values = { "Custom", "VFXAuras", "DarknestAura", "WingsAura", "TheAura", "SungJinwooAura", "BlueFireVFX", "RedAuraVFX", "FourAurasPack", "AuraVFX", "SaiyanAura", "LightningAura", "AuraRNG", "MultiAuraPack" }, Default = 1,
    Text = "Kill Aura Preset",
    Callback = function(v)
        Config.ESP.KillAuraPreset = v
        if v ~= "Custom" then
            Config.ESP.KillAuraCustomId = AURA_PRESETS[v]
            if Options.ESPKillAuraCustomId then Options.ESPKillAuraCustomId:SetValue(AURA_PRESETS[v]) end
        end
    end,
})
ESPBox:AddInput("ESPKillAuraCustomId", {
    Text = "Custom Kill Aura Asset Id", Default = Config.ESP.KillAuraCustomId,
    Numeric = true,
    Callback = function(v)
        Config.ESP.KillAuraCustomId = v
        Config.ESP.KillAuraPreset = "Custom"
    end,
})
ESPBox:AddSlider("ESPKillAuraDuration", {
    Text = "Kill Aura Duration", Default = Config.ESP.KillAuraDuration,
    Min = 0.5, Max = 10, Rounding = 1, Compact = false,
    Callback = function(v) Config.ESP.KillAuraDuration = v end,
})
ESPBox:AddSlider("ESPKillAuraEmitCount", {
    Text = "Kill Aura Particle Count", Default = Config.ESP.KillAuraEmitCount,
    Min = 1, Max = 100, Rounding = 0, Compact = false,
    Callback = function(v) Config.ESP.KillAuraEmitCount = v end,
})
ESPBox:AddToggle("ESPName", {
    Text = "Names", Default = Config.ESP.Name,
    Callback = function(v) Config.ESP.Name = v end,
})
ESPBox:AddToggle("ESPHealth", {
    Text = "Health", Default = Config.ESP.Health,
    Callback = function(v) Config.ESP.Health = v end,
})
ESPBox:AddToggle("ESPHealthBar", {
    Text = "Health Bar", Default = Config.ESP.HealthBar,
    Callback = function(v) Config.ESP.HealthBar = v end,
})
ESPBox:AddToggle("ESPDistance", {
    Text = "Distance", Default = Config.ESP.Distance,
    Callback = function(v) Config.ESP.Distance = v end,
})
ESPBox:AddToggle("ESPTeamCheck", {
    Text = "Skip Teammates", Default = Config.ESP.TeamCheck,
    Callback = function(v) Config.ESP.TeamCheck = v end,
})
ESPBox:AddSlider("ESPMaxDistance", {
    Text = "Max Distance", Default = Config.ESP.MaxDistance,
    Min = 100, Max = 5000, Rounding = 0, Compact = false,
    Callback = function(v) Config.ESP.MaxDistance = v end,
})
ESPBox:AddLabel("Box Color"):AddColorPicker("ESPBoxColor", {
    Default = Config.ESP.BoxColor, Title = "Box Color",
    Callback = function(v) Config.ESP.BoxColor = v end,
})
ESPBox:AddLabel("Name/Distance Color"):AddColorPicker("ESPNameColor", {
    Default = Config.ESP.NameColor, Title = "Name/Distance Color",
    Callback = function(v) Config.ESP.NameColor = v end,
})
ESPBox:AddLabel("Health Color"):AddColorPicker("ESPHealthColor", {
    Default = Config.ESP.HealthColor, Title = "Health Color",
    Callback = function(v) Config.ESP.HealthColor = v end,
})

local ChamsBox = Tabs.Visuals:AddRightGroupbox("Chams")

ChamsBox:AddToggle("ChamsEnabled", {
    Text = "Enable Chams", Default = Config.Chams.Enabled,
    Callback = function(v) Config.Chams.Enabled = v end,
})
ChamsBox:AddToggle("ChamsThroughWalls", {
    Text = "Show Through Walls", Default = Config.Chams.ThroughWalls,
    Callback = function(v) Config.Chams.ThroughWalls = v end,
})
ChamsBox:AddDropdown("ChamsStyle", {
    Values = { "Color", "Material", "Texture" }, Default = 2,
    Text = "Skin Style",
    Callback = function(v) Config.Chams.Style = v end,
})
ChamsBox:AddDropdown("ChamsMaterial", {

    Values = { "Neon", "Glass", "Foil", "Metal", "SmoothPlastic", "Ice", "ForceField",
               "Marble", "Granite", "DiamondPlate", "CorrodedMetal" }, Default = 1,
    Text = "Material (Style = Material)",
    Callback = function(v) Config.Chams.MaterialName = v end,
})
ChamsBox:AddDropdown("ChamsTexturePreset", {
    Values = { "Custom", "Chrome", "Hologram", "CarbonFiber", "WoodTexture" }, Default = 1,
    Text = "Texture Preset (Style = Texture)",
    Callback = function(v)
        Config.Chams.TexturePreset = v
        if v ~= "Custom" then
            Config.Chams.TextureId = TEXTURE_PRESETS[v]
            if Options.ChamsTextureId then Options.ChamsTextureId:SetValue(TEXTURE_PRESETS[v]) end
        end
    end,
})
ChamsBox:AddInput("ChamsTextureId", {
    Text = "Custom Texture Asset Id", Default = Config.Chams.TextureId,
    Numeric = true,
    Callback = function(v)
        Config.Chams.TextureId = v
        Config.Chams.TexturePreset = "Custom"
    end,
})
ChamsBox:AddLabel("Fill Color"):AddColorPicker("ChamsFillColor", {
    Default = Config.Chams.FillColor, Title = "Fill Color",
    Callback = function(v) Config.Chams.FillColor = v end,
})
ChamsBox:AddSlider("ChamsFillTransparency", {
    Text = "Fill Transparency", Default = Config.Chams.FillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.Chams.FillTransparency = v end,
})
ChamsBox:AddLabel("Outline Color"):AddColorPicker("ChamsOutlineColor", {
    Default = Config.Chams.OutlineColor, Title = "Outline Color",
    Callback = function(v) Config.Chams.OutlineColor = v end,
})
ChamsBox:AddSlider("ChamsOutlineTransparency", {
    Text = "Outline Transparency", Default = Config.Chams.OutlineTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.Chams.OutlineTransparency = v end,
})
ChamsBox:AddToggle("ChamsSelfEnabled", {
    Text = "Self Chams", Default = Config.Chams.SelfEnabled,
    Callback = function(v) Config.Chams.SelfEnabled = v end,
})
ChamsBox:AddLabel("Self Chams Color"):AddColorPicker("ChamsSelfColor", {
    Default = Config.Chams.SelfColor, Title = "Self Chams Color",
    Callback = function(v) Config.Chams.SelfColor = v end,
})
ChamsBox:AddToggle("ChamsGunEnabled", {
    Text = "Gun Chams", Default = Config.Chams.GunEnabled,
    Callback = function(v) Config.Chams.GunEnabled = v end,
})
ChamsBox:AddLabel("Gun Chams Color"):AddColorPicker("ChamsGunColor", {
    Default = Config.Chams.GunColor, Title = "Gun Chams Color",
    Callback = function(v) Config.Chams.GunColor = v end,
})
ChamsBox:AddSlider("ChamsGunFillTransparency", {
    Text = "Gun Fill Transparency", Default = Config.Chams.GunFillTransparency,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.Chams.GunFillTransparency = v end,
})
ChamsBox:AddLabel("Gun Outline Color"):AddColorPicker("ChamsGunOutlineColor", {
    Default = Config.Chams.GunOutlineColor, Title = "Gun Outline Color",
    Callback = function(v) Config.Chams.GunOutlineColor = v end,
})

local CrosshairBox = Tabs.Visuals:AddRightGroupbox("Crosshair")
CrosshairBox:AddToggle("CrosshairEnabled", {
    Text = "Enable Crosshair", Default = Config.Crosshair.Enabled,
    Callback = function(v) Config.Crosshair.Enabled = v end,
})
CrosshairBox:AddSlider("CrosshairLength", {
    Text = "Length", Default = Config.Crosshair.Length,
    Min = 2, Max = 40, Rounding = 0, Compact = false,
    Callback = function(v) Config.Crosshair.Length = v end,
})
CrosshairBox:AddSlider("CrosshairThickness", {
    Text = "Size (Thickness)", Default = Config.Crosshair.Thickness,
    Min = 1, Max = 8, Rounding = 0, Compact = false,
    Callback = function(v) Config.Crosshair.Thickness = v end,
})
CrosshairBox:AddSlider("CrosshairGap", {
    Text = "Gap", Default = Config.Crosshair.Gap,
    Min = 0, Max = 30, Rounding = 0, Compact = false,
    Callback = function(v) Config.Crosshair.Gap = v end,
})
CrosshairBox:AddLabel("Crosshair Color"):AddColorPicker("CrosshairColor", {
    Default = Config.Crosshair.Color, Title = "Crosshair Color",
    Callback = function(v) Config.Crosshair.Color = v end,
})
CrosshairBox:AddToggle("CrosshairShowLabel", {
    Text = "Show \"tnd.lol\" Label", Default = Config.Crosshair.ShowLabel,
    Callback = function(v) Config.Crosshair.ShowLabel = v end,
})
CrosshairBox:AddToggle("CrosshairFollowMouse", {
    Text = "Follow Mouse", Default = Config.Crosshair.FollowMouse,
    Callback = function(v) Config.Crosshair.FollowMouse = v end,
})
CrosshairBox:AddToggle("CrosshairLockOnTarget", {
    Text = "Lock Crosshair Onto Target", Default = Config.Crosshair.LockOnTarget,
    Callback = function(v) Config.Crosshair.LockOnTarget = v end,
})

local CameraBox = Tabs.Visuals:AddLeftGroupbox("Camera")
CameraBox:AddToggle("CameraFOVEnabled", {
    Text = "Override FOV", Default = Config.Camera.FOVEnabled,
    Callback = function(v)
        Config.Camera.FOVEnabled = v
        Camera.FieldOfView = v and Config.Camera.FOV or originalFOV
    end,
})
CameraBox:AddSlider("CameraFOV", {
    Text = "Field of View", Default = Config.Camera.FOV,
    Min = 1, Max = 120, Rounding = 0, Compact = false,
    Callback = function(v)
        Config.Camera.FOV = v
        if Config.Camera.FOVEnabled then Camera.FieldOfView = v end
    end,
})
local ARBox = Tabs.Visuals:AddLeftGroupbox("Aspect Ratio")
ARBox:AddToggle("AREnabled", {
    Text = "Enable Stretch", Default = Config.CameraStretch.Enabled,
    Callback = function(v) Config.CameraStretch.Enabled = v end,
})
ARBox:AddSlider("ARX", {
    Text = "X Scale", Default = Config.CameraStretch.X * 100,
    Min = 10, Max = 200, Rounding = 0, Suffix = "%",
    Callback = function(v) Config.CameraStretch.X = v / 100 end,
})
ARBox:AddSlider("ARY", {
    Text = "Y Scale", Default = Config.CameraStretch.Y * 100,
    Min = 10, Max = 200, Rounding = 0, Suffix = "%",
    Callback = function(v) Config.CameraStretch.Y = v / 100 end,
})
local AuraBox = Tabs.Visuals:AddRightGroupbox("Aura")
AuraBox:AddToggle("AuraEnabled", {
    Text = "Enable Aura", Default = Config.Aura.Enabled,
    Callback = function(v) Config.Aura.Enabled = v; attachAura() end,
})
AuraBox:AddDropdown("AuraPreset", {
    Values = { "Custom", "VFXAuras", "DarknestAura", "WingsAura", "TheAura", "SungJinwooAura", "BlueFireVFX", "RedAuraVFX", "FourAurasPack", "AuraVFX", "SaiyanAura", "LightningAura", "AuraRNG", "MultiAuraPack" }, Default = 1,
    Text = "Aura Preset",
    Callback = function(v)
        Config.Aura.Preset = v
        if v ~= "Custom" then
            Config.Aura.CustomId = AURA_PRESETS[v]
            if Options.AuraCustomId then Options.AuraCustomId:SetValue(AURA_PRESETS[v]) end
        end
        attachAura()
    end,
})
AuraBox:AddInput("AuraCustomId", {
    Text = "Custom Aura Asset Id", Default = Config.Aura.CustomId,
    Numeric = true,
    Callback = function(v)
        Config.Aura.CustomId = v
        Config.Aura.Preset = "Custom"
        attachAura()
    end,
})
AuraBox:AddDropdown("AuraSubPart", {
    Values = { "(auto)" }, Default = 1,
    Text = "Aura Sub-Part (if pack has multiple)",
    Callback = function(v)
        Config.Aura.SubPart = (v ~= "(auto)") and v or ""
        attachAura()
    end,
})
AuraBox:AddSlider("AuraScale", {
    Text = "Aura Size", Default = Config.Aura.Scale,
    Min = 0.25, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v) Config.Aura.Scale = v end,
})

local SelfCosmeticsBox = Tabs.Visuals:AddLeftGroupbox("Self Cosmetics")
SelfCosmeticsBox:AddToggle("VisualsHeadless", {
    Text = "Headless (client-sided)", Default = Config.Visuals.HeadlessEnabled,
    Callback = function(v) Config.Visuals.HeadlessEnabled = v; applySelfCosmetics() end,
})
SelfCosmeticsBox:AddToggle("VisualsKorblox", {
    Text = "Korblox Legs (client-sided)", Default = Config.Visuals.KorbloxEnabled,
    Callback = function(v) Config.Visuals.KorbloxEnabled = v; applySelfCosmetics() end,
})

local TrailsBox = Tabs.Visuals:AddRightGroupbox("Trails")
TrailsBox:AddToggle("VisualsTrail", {
    Text = "Movement Trail", Default = Config.Visuals.TrailEnabled,
    Callback = function(v) Config.Visuals.TrailEnabled = v end,
})
TrailsBox:AddLabel("Trail Color"):AddColorPicker("VisualsTrailColor", {
    Default = Config.Visuals.TrailColor, Title = "Trail Color",
    Callback = function(v) Config.Visuals.TrailColor = v end,
})
TrailsBox:AddSlider("VisualsTrailLifetime", {
    Text = "Trail Length (seconds)", Default = Config.Visuals.TrailLifetime,
    Min = 0.2, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v) Config.Visuals.TrailLifetime = v end,
})
TrailsBox:AddSlider("VisualsTrailWidth", {
    Text = "Trail Width", Default = Config.Visuals.TrailWidth,
    Min = 0.25, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v) Config.Visuals.TrailWidth = v end,
})
TrailsBox:AddToggle("VisualsFootTrails", {
    Text = "Foot Trails", Default = Config.Visuals.FootTrailsEnabled,
    Callback = function(v) Config.Visuals.FootTrailsEnabled = v end,
})
TrailsBox:AddLabel("Foot Trail Color"):AddColorPicker("VisualsFootTrailColor", {
    Default = Config.Visuals.FootTrailColor, Title = "Foot Trail Color",
    Callback = function(v) Config.Visuals.FootTrailColor = v end,
})
TrailsBox:AddSlider("VisualsFootTrailLifetime", {
    Text = "Foot Trail Length (seconds)", Default = Config.Visuals.FootTrailLifetime,
    Min = 0.2, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v) Config.Visuals.FootTrailLifetime = v end,
})
TrailsBox:AddSlider("VisualsFootTrailWidth", {
    Text = "Foot Trail Width", Default = Config.Visuals.FootTrailWidth,
    Min = 0.25, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v) Config.Visuals.FootTrailWidth = v end,
})

local OrbitTextBox = Tabs.Visuals:AddLeftGroupbox("Orbit Text")
OrbitTextBox:AddToggle("VisualsOrbitText", {
    Text = "Enable Orbit Text (tnd.lol)", Default = Config.Visuals.OrbitTextEnabled,
    Callback = function(v) Config.Visuals.OrbitTextEnabled = v end,
})
OrbitTextBox:AddLabel("Text Color"):AddColorPicker("VisualsOrbitTextColor", {
    Default = Config.Visuals.OrbitTextColor, Title = "Text Color",
    Callback = function(v) Config.Visuals.OrbitTextColor = v end,
})
OrbitTextBox:AddSlider("VisualsOrbitTextRadius", {
    Text = "Orbit Radius", Default = Config.Visuals.OrbitTextRadius,
    Min = 1, Max = 12, Rounding = 1, Compact = false,
    Callback = function(v) Config.Visuals.OrbitTextRadius = v end,
})
OrbitTextBox:AddSlider("VisualsOrbitTextSpeed", {
    Text = "Orbit Speed", Default = Config.Visuals.OrbitTextSpeed,
    Min = 10, Max = 360, Rounding = 0, Compact = false,
    Callback = function(v) Config.Visuals.OrbitTextSpeed = v end,
})
OrbitTextBox:AddSlider("VisualsOrbitTextHeight", {
    Text = "Orbit Height", Default = Config.Visuals.OrbitTextHeight,
    Min = -3, Max = 10, Rounding = 1, Compact = false,
    Callback = function(v) Config.Visuals.OrbitTextHeight = v end,
})

local AimbotBox = Tabs.Combat:AddLeftGroupbox("Aimbot")

AimbotBox:AddToggle("AimbotEnabled", {
    Text = "Enable Aimbot", Default = Config.Aimbot.Enabled,
    Callback = function(v) Config.Aimbot.Enabled = v end,
})
AimbotBox:AddToggle("AimbotCenterScreenAim", {
    Text = "Aim Off Screen-Center (not mouse cursor)", Default = Config.Aimbot.CenterScreenAim,
    Callback = function(v) Config.Aimbot.CenterScreenAim = v end,
})

AimbotBox:AddLabel("Aimbot Key"):AddKeyPicker("AimbotKey", {
    Default = "MB2", Mode = "Hold", Text = "Aimbot Key",
})
AimbotBox:AddToggle("AimbotStickyAim", {
    Text = "Sticky Aim", Default = Config.Aimbot.StickyAim,
    Callback = function(v) Config.Aimbot.StickyAim = v; aimStickyState.target = nil end,
})
AimbotBox:AddSlider("AimbotFOV", {
    Text = "FOV Radius", Default = Config.Aimbot.FOV,
    Min = 10, Max = 500, Rounding = 0, Compact = false,
    Callback = function(v) Config.Aimbot.FOV = v end,
})
AimbotBox:AddSlider("AimbotSmoothness", {
    Text = "Smoothness (0 = Hard Lock)", Default = Config.Aimbot.Smoothness,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.Aimbot.Smoothness = v end,
})
AimbotBox:AddDropdown("AimbotTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso" }, Default = 1,
    Text = "Target Part",
    Callback = function(v) Config.Aimbot.TargetPart = v end,
})
AimbotBox:AddToggle("AimbotShowFOV", {
    Text = "Show FOV Circle", Default = Config.Aimbot.ShowFOVCircle,
    Callback = function(v) Config.Aimbot.ShowFOVCircle = v end,
})
AimbotBox:AddLabel("FOV Circle Color"):AddColorPicker("AimbotCircleColor", {
    Default = Config.Aimbot.CircleColor, Title = "FOV Circle Color",
    Callback = function(v) Config.Aimbot.CircleColor = v end,
})
AimbotBox:AddToggle("AimbotVisibleCheck", {
    Text = "Visible Check", Default = Config.Aimbot.VisibleCheck,
    Callback = function(v) Config.Aimbot.VisibleCheck = v end,
})
AimbotBox:AddToggle("AimbotLookAtTarget", {
    Text = "Force Look At Target (no key needed)", Default = Config.Aimbot.LookAtTarget,
    Callback = function(v) Config.Aimbot.LookAtTarget = v end,
})

local AntiAimBox = Tabs.Combat:AddLeftGroupbox("Anti-Aim")
AntiAimBox:AddToggle("AAEnabled", {
    Text = "Enable Anti-Aim", Default = Config.AntiAim.Enabled,
    Callback = function(v) Config.AntiAim.Enabled = v end,
})
AntiAimBox:AddDropdown("AAMode", {
    Values = { "Spin", "Jitter", "FakeDown", "Desync", "Reverse" }, Default = 1,
    Text = "Mode",
    Callback = function(v) Config.AntiAim.Mode = v end,
})
AntiAimBox:AddSlider("AASpeed", {
    Text = "Spin Speed", Default = Config.AntiAim.Speed,
    Min = 1, Max = 60, Rounding = 0, Compact = false,
    Callback = function(v) Config.AntiAim.Speed = v end,
})
AntiAimBox:AddSlider("AADesyncRange", {
    Text = "Desync Range (deg)", Default = Config.AntiAim.DesyncRange,
    Min = 10, Max = 170, Rounding = 0, Compact = false,
    Callback = function(v) Config.AntiAim.DesyncRange = v end,
})
AntiAimBox:AddSlider("AADesyncInterval", {
    Text = "Desync Interval (sec)", Default = Config.AntiAim.DesyncInterval,
    Min = 0.05, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.AntiAim.DesyncInterval = v end,
})
AntiAimBox:AddToggle("AAPositionJitter", {
    Text = "Desync Position Jitter", Default = Config.AntiAim.PositionJitterEnabled,
    Callback = function(v) Config.AntiAim.PositionJitterEnabled = v end,
})
AntiAimBox:AddSlider("AAPositionJitterStrength", {
    Text = "Position Jitter Strength (studs)", Default = Config.AntiAim.PositionJitterStrength,
    Min = 0.5, Max = 8, Rounding = 1, Compact = false,
    Callback = function(v) Config.AntiAim.PositionJitterStrength = v end,
})
AntiAimBox:AddSlider("AAPositionJitterInterval", {
    Text = "Position Jitter Interval (sec)", Default = Config.AntiAim.PositionJitterInterval,
    Min = 0.02, Max = 0.5, Rounding = 2, Compact = false,
    Callback = function(v) Config.AntiAim.PositionJitterInterval = v end,
})
local SilentBox = Tabs.Combat:AddRightGroupbox("Silent Aim")

SilentBox:AddToggle("SilentEnabled", {
    Text = "Enable Silent Aim", Default = Config.SilentAim.Enabled,
    Callback = function(v) Config.SilentAim.Enabled = v end,
})
SilentBox:AddToggle("SilentStealthMode", {

    Text = "Stealth Mode (no __namecall, re-exec to apply)", Default = Config.SilentAim.StealthMode,
    Callback = function(v) Config.SilentAim.StealthMode = v end,
})
SilentBox:AddToggle("SilentMagicBullet", {
    Text = "Magic Bullet (redirect FireServer hit to head)",
    Default = Config.SilentAim.MagicBullet,
    Callback = function(v) Config.SilentAim.MagicBullet = v end,
})
SilentBox:AddToggle("SilentAutoShoot", {
    Text = "Auto Shoot (fires when target visible, no mouse click)",
    Default = Config.SilentAim.AutoShoot,
    Callback = function(v) Config.SilentAim.AutoShoot = v end,
})

SilentBox:AddLabel("Fire Key"):AddKeyPicker("SilentKey", {
    Default = "MB1", Mode = "Hold", Text = "Fire Key",
})
SilentBox:AddToggle("SilentStickyAim", {
    Text = "Sticky Aim", Default = Config.SilentAim.StickyAim,
    Callback = function(v) Config.SilentAim.StickyAim = v; silentStickyState.target = nil end,
})
SilentBox:AddDropdown("SilentTargetPart", {
    Values = { "Head", "HumanoidRootPart", "Torso" }, Default = 1,
    Text = "Target Part",
    Callback = function(v) Config.SilentAim.TargetPart = v end,
})
SilentBox:AddDropdown("SilentMethod", {

    Values = { "All", "Raycast", "FindPartOnRay", "MouseHit", "RemoteArgs" }, Default = 1,
    Text = "Method",
    Callback = function(v) Config.SilentAim.Method = v end,
})
SilentBox:AddSlider("SilentRange", {
    Text = "Range (studs)", Default = Config.SilentAim.Range,
    Min = 50, Max = 3000, Rounding = 0, Compact = false,
    Callback = function(v) Config.SilentAim.Range = v end,
})
SilentBox:AddSlider("SilentHitChance", {
    Text = "Hit Chance (%)", Default = Config.SilentAim.HitChance,
    Min = 0, Max = 100, Rounding = 0, Compact = false,
    Callback = function(v) Config.SilentAim.HitChance = v end,
})
SilentBox:AddSlider("SilentPrediction", {
    Text = "Prediction (sec)", Default = Config.SilentAim.Prediction,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.SilentAim.Prediction = v end,
})
SilentBox:AddSlider("SilentSmoothness", {
    Text = "Smoothness", Default = Config.SilentAim.Smoothness,
    Min = 0, Max = 100, Rounding = 0, Compact = false,
    Callback = function(v) Config.SilentAim.Smoothness = v end,
})
SilentBox:AddToggle("SilentVisibleCheck", {
    Text = "Visible Check", Default = Config.SilentAim.VisibleCheck,
    Callback = function(v) Config.SilentAim.VisibleCheck = v end,
})
SilentBox:AddToggle("SilentLookAtTarget", {
    Text = "Also Look At Target (breaks the 'invisible' part)", Default = Config.SilentAim.LookAtTarget,
    Callback = function(v) Config.SilentAim.LookAtTarget = v end,
})
SilentBox:AddSlider("SilentFOV", {
    Text = "FOV Radius", Default = Config.SilentAim.FOV,
    Min = 10, Max = 1000, Rounding = 0, Compact = false,
    Callback = function(v) Config.SilentAim.FOV = v end,
})
SilentBox:AddToggle("SilentShowFOV", {
    Text = "Show FOV Circle", Default = Config.SilentAim.ShowFOVCircle,
    Callback = function(v) Config.SilentAim.ShowFOVCircle = v end,
})
SilentBox:AddLabel("FOV Circle Color"):AddColorPicker("SilentCircleColor", {
    Default = Config.SilentAim.CircleColor, Title = "FOV Circle Color",
    Callback = function(v) Config.SilentAim.CircleColor = v end,
})
SilentBox:AddToggle("SilentTargetTracer", {
    Text = "Target Tracer", Default = Config.SilentAim.TargetTracer,
    Callback = function(v) Config.SilentAim.TargetTracer = v end,
})
SilentBox:AddLabel("Tracer Color"):AddColorPicker("SilentTargetTracerColor", {
    Default = Config.SilentAim.TargetTracerColor, Title = "Tracer Color",
    Callback = function(v) Config.SilentAim.TargetTracerColor = v end,
})

local EmoteBox = Tabs.Misc:AddLeftGroupbox("Emote")
EmoteBox:AddToggle("EmoteEnabled", {
    Text = "Enable Emote", Default = Config.Emote.Enabled,
    Callback = function(v) Config.Emote.Enabled = v; loadEmote() end,
})
EmoteBox:AddInput("EmoteId", {
    Text = "Emote Animation Id", Default = Config.Emote.Id,
    Numeric = true,
    Callback = function(v) Config.Emote.Id = v; loadEmote() end,
})
EmoteBox:AddToggle("EmoteLoop", {
    Text = "Loop Emote (stays on while moving)", Default = Config.Emote.Loop,
    Callback = function(v) Config.Emote.Loop = v; loadEmote() end,
})
EmoteBox:AddSlider("EmoteSpeed", {
    Text = "Emote Speed", Default = Config.Emote.Speed,
    Min = 0.1, Max = 3, Rounding = 2, Compact = false,
    Callback = function(v)
        Config.Emote.Speed = v
        if emoteTrack then pcall(function() emoteTrack:AdjustSpeed(v) end) end
    end,
})

local TargetInfoBox = Tabs.Misc:AddRightGroupbox("Target Info")
TargetInfoBox:AddToggle("TargetInfoEnabled", {
    Text = "Enable Target Info Panel", Default = Config.TargetInfo.Enabled,
    Callback = function(v) Config.TargetInfo.Enabled = v end,
})

local MovementBox = Tabs.Movement:AddLeftGroupbox("Movement")
MovementBox:AddToggle("MovementSpeedEnabled", {
    Text = "Speed Hack", Default = Config.Movement.SpeedEnabled,
    Callback = function(v) Config.Movement.SpeedEnabled = v end,
})
MovementBox:AddSlider("MovementSpeed", {
    Text = "Walk Speed", Default = Config.Movement.Speed,
    Min = 16, Max = 200, Rounding = 0, Compact = false,
    Callback = function(v) Config.Movement.Speed = v end,
})
MovementBox:AddToggle("MovementFlightEnabled", {
    Text = "Flight (WASD + Space/Ctrl)", Default = Config.Movement.FlightEnabled,
    Callback = function(v) Config.Movement.FlightEnabled = v end,
})
MovementBox:AddSlider("MovementFlightSpeed", {
    Text = "Flight Speed", Default = Config.Movement.FlightSpeed,
    Min = 20, Max = 300, Rounding = 0, Compact = false,
    Callback = function(v) Config.Movement.FlightSpeed = v end,
})

local WorldBox = Tabs.World:AddLeftGroupbox("World")
WorldBox:AddToggle("WorldFullbright", {
    Text = "Fullbright", Default = Config.World.Fullbright,
    Callback = function(v)
        Config.World.Fullbright = v
        if not v then restoreFullbright() end
    end,
})
WorldBox:AddSlider("WorldClockTime", {
    Text = "Time of Day", Default = Config.World.ClockTime,
    Min = 0, Max = 24, Rounding = 1, Compact = false,
    Callback = function(v) Config.World.ClockTime = v end,
})
WorldBox:AddToggle("WorldNoFog", {
    Text = "No Fog", Default = Config.World.NoFog,
    Callback = function(v)
        Config.World.NoFog = v
        if not v then restoreFog() end
    end,
})
WorldBox:AddToggle("WorldNoAtmosphere", {
    Text = "No Atmosphere", Default = Config.World.NoAtmosphere,
    Callback = function(v) Config.World.NoAtmosphere = v end,
})

local AtmosphereBox = Tabs.World:AddRightGroupbox("Atmosphere")
AtmosphereBox:AddToggle("AtmosphereEnabled", {
    Text = "Enable Custom Atmosphere", Default = Config.World.AtmosphereEnabled,
    Callback = function(v)
        Config.World.AtmosphereEnabled = v
        if not v then
            local atm = Lighting:FindFirstChildOfClass("Atmosphere")
            if atm then
                if originalAtmosphereProps then
                    atm.Density = originalAtmosphereProps.Density
                    atm.Haze = originalAtmosphereProps.Haze
                    atm.Glare = originalAtmosphereProps.Glare
                    atm.Color = originalAtmosphereProps.Color
                    atm.Decay = originalAtmosphereProps.Decay
                else
                    atm:Destroy()
                end
            end
        end
    end,
})
AtmosphereBox:AddSlider("AtmosphereDensity", {
    Text = "Density", Default = Config.World.AtmosphereDensity,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.World.AtmosphereDensity = v end,
})
AtmosphereBox:AddSlider("AtmosphereHaze", {
    Text = "Haze", Default = Config.World.AtmosphereHaze,
    Min = 0, Max = 10, Rounding = 1, Compact = false,
    Callback = function(v) Config.World.AtmosphereHaze = v end,
})
AtmosphereBox:AddSlider("AtmosphereGlare", {
    Text = "Glare", Default = Config.World.AtmosphereGlare,
    Min = 0, Max = 1, Rounding = 2, Compact = false,
    Callback = function(v) Config.World.AtmosphereGlare = v end,
})
AtmosphereBox:AddLabel("Atmosphere Color"):AddColorPicker("AtmosphereColor", {
    Default = Config.World.AtmosphereColor, Title = "Atmosphere Color",
    Callback = function(v) Config.World.AtmosphereColor = v end,
})

local FogBox = Tabs.World:AddLeftGroupbox("Fog Changer")
FogBox:AddToggle("FogEnabled", {
    Text = "Enable Custom Fog", Default = Config.World.FogEnabled,
    Callback = function(v)
        Config.World.FogEnabled = v
        if not v then restoreFog() end
    end,
})
FogBox:AddLabel("Fog Color"):AddColorPicker("FogColor", {
    Default = Config.World.FogColor, Title = "Fog Color",
    Callback = function(v) Config.World.FogColor = v end,
})
FogBox:AddSlider("FogStart", {
    Text = "Fog Start", Default = Config.World.FogStart,
    Min = 0, Max = 2000, Rounding = 0, Compact = false,
    Callback = function(v) Config.World.FogStart = v end,
})
FogBox:AddSlider("FogEnd", {
    Text = "Fog End", Default = Config.World.FogEnd,
    Min = 10, Max = 5000, Rounding = 0, Compact = false,
    Callback = function(v) Config.World.FogEnd = v end,
})

local SkyBox = Tabs.World:AddRightGroupbox("Sky")
SkyBox:AddToggle("SkyEnabled", {
    Text = "Enable Custom Sky", Default = Config.World.SkyEnabled,
    Callback = function(v)
        Config.World.SkyEnabled = v
        applyCustomSky()
    end,
})
SkyBox:AddDropdown("SkyPreset", {
    Values = { "Custom", "Sunset", "Night", "Space", "Winter", "ClassicRobloxSky", "GhostlyNight", "GalaxySkybox", "HDSpace", "NightAlt", "SunsetAlt" }, Default = 1,
    Text = "Sky Preset",
    Callback = function(v)
        Config.World.SkyPreset = v
        if v ~= "Custom" then
            Config.World.SkyCustomId = SKY_PRESETS[v]
            if Options.SkyCustomId then Options.SkyCustomId:SetValue(SKY_PRESETS[v]) end
        end
        applyCustomSky()
    end,
})
SkyBox:AddInput("SkyCustomId", {
    Text = "Custom Sky Asset Id", Default = Config.World.SkyCustomId,
    Numeric = true,
    Callback = function(v)
        Config.World.SkyCustomId = v
        Config.World.SkyPreset = "Custom"
        applyCustomSky()
    end,
})

local MenuBox = Tabs.Config:AddLeftGroupbox("Menu")
MenuBox:AddButton({
    Text = "Unload",
    Func = function() getgenv().BrutalPvP_Unload() end,
})

local AutoLoadBox = Tabs.Config:AddRightGroupbox("Auto Load")
AutoLoadBox:AddToggle("SettingsAutoLoad", {
    Text = "Auto Load on Teleport", Default = Config.Settings.AutoLoadEnabled,
    Callback = function(v) Config.Settings.AutoLoadEnabled = v; armTeleportReinject() end,
})
AutoLoadBox:AddInput("SettingsAutoLoadPath", {
    Text = "Script File Path", Default = Config.Settings.AutoLoadPath,
    Callback = function(v) Config.Settings.AutoLoadPath = v; armTeleportReinject() end,
})

SaveManager:SetLibrary(Library)
ThemeManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetFolder("BrutalPvP")
ThemeManager:SetFolder("BrutalPvP")
SaveManager:BuildConfigSection(Tabs.Config)

ThemeManager.BuiltInThemes["Black & White"] = { 9, {
    FontColor       = "ffffff",
    MainColor       = "0d0d0d",
    AccentColor     = "e6e6e6",
    BackgroundColor = "000000",
    OutlineColor    = "2e2e2e",
} }

ThemeManager:ApplyToTab(Tabs.Config)

pcall(function() Options.ThemeManager_ThemeList:SetValue("Black & White") end)

SaveManager:LoadAutoloadConfig()

if isfile and isfile(teleportSnapshotPath()) then
    pcall(function() SaveManager:Load(TELEPORT_SNAPSHOT_NAME) end)
    pcall(function() delfile(teleportSnapshotPath()) end)
end

Library:SetWatermarkVisibility(false)

local mobileGui
if isMobile then
    pcall(function()
        mobileGui = Instance.new("ScreenGui")
        mobileGui.Name = "BrutalPvP_MobileUI"
        mobileGui.ResetOnSpawn = false
        mobileGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        mobileGui.Parent = game:GetService("CoreGui")

        local vp = workspace.CurrentCamera.ViewportSize

        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(0, 56, 0, 56)
        btn.Position = UDim2.new(0, 12, 0, vp.Y / 2 - 28)
        btn.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
        btn.BackgroundTransparency = 0.15
        btn.BorderSizePixel = 0
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        btn.Text = "TND"
        btn.Font = Enum.Font.GothamBold
        btn.TextSize = 11
        btn.AutoButtonColor = false
        btn.Parent = mobileGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = btn

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(90, 90, 90)
        stroke.Thickness = 1
        stroke.Parent = btn

        local dragging = false
        local dragStartTouch, dragStartPos

        btn.TouchLongPress:Connect(function(touches, state)
            if state == Enum.UserInputState.Begin then
                dragging = true
                dragStartTouch = touches[1].Position
                dragStartPos = btn.Position
            elseif state == Enum.UserInputState.End then
                dragging = false
            end
        end)

        UserInputService.TouchMoved:Connect(function(touch)
            if dragging then
                local vp2 = workspace.CurrentCamera.ViewportSize
                local delta = touch.Position - dragStartTouch
                btn.Position = UDim2.new(
                    0, math.clamp(dragStartPos.X.Offset + delta.X, 0, vp2.X - 56),
                    0, math.clamp(dragStartPos.Y.Offset + delta.Y, 0, vp2.Y - 56)
                )
            end
        end)

        btn.MouseButton1Click:Connect(function()
            if not dragging then
                pcall(function() Library:ToggleUI() end)
            end
        end)
    end)
end

armTeleportReinject()

setupFovCircle()
setupCrosshair()

local ANTIAIM_STEP_NAME = "BrutalPvP_AntiAim"

local safeStepWarnedAt = {}
local function safeStep(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        local now = tick()
        if now - (safeStepWarnedAt[name] or 0) >= 2 then
            safeStepWarnedAt[name] = now
            warn("[BrutalPvP] " .. name .. "() errored this frame (further repeats suppressed for 2s): " .. tostring(err))
        end
    end
end

local function updateAutoShoot()
    if not (Config.SilentAim.AutoShoot and Config.SilentAim.Enabled) then return end
    if Library and Library.Toggled then return end

    local mouseCenter = Vector2.new(LocalMouse.X, LocalMouse.Y)
    local _, pos, part = pickOrKeepTarget(
        autoShootState, Config.SilentAim.FOV, Config.SilentAim.TargetPart,
        Config.SilentAim.StickyAim, true, mouseCenter
    )

    if not pos then return end

    local now = tick()
    if now - autoShootLastFire < 0.1 then return end
    autoShootLastFire = now

    silentLockPos  = pos
    silentLockPart = part
    fireHeld       = true

    local char = LocalPlayer.Character
    local tool = char and char:FindFirstChildOfClass("Tool")
    if tool then
        pcall(function() tool:Activate() end)
    end
end

local _renderFrame = 0
local mainRenderConn = RunService.RenderStepped:Connect(function()
    _renderFrame = _renderFrame + 1
    Camera = workspace.CurrentCamera

    safeStep("updateHeldKeys", updateHeldKeys)
    safeStep("updateCameraFOV", updateCameraFOV)
    safeStep("updateAimbot", updateAimbot)
    safeStep("updateSilentAim", updateSilentAim)
    safeStep("updateAutoShoot", updateAutoShoot)
    safeStep("updateFlight", updateFlight)
    safeStep("updateCameraStretch", updateCameraStretch)

    if _renderFrame % 2 == 0 then
        safeStep("updateESP", updateESP)
        safeStep("updateHitConfirm", updateHitConfirm)
        safeStep("updateHitNumbers", updateHitNumbers)
        safeStep("updateChams", updateChams)
        safeStep("updateFovCircle", updateFovCircle)
        safeStep("updateSilentFovCircle", updateSilentFovCircle)
        safeStep("updateTargetTracer", updateTargetTracer)
        safeStep("updateCrosshair", updateCrosshair)
        safeStep("updateTargetInfoPanel", updateTargetInfoPanel)
        safeStep("updateOrbitText", updateOrbitText)
        safeStep("updateSpeed", updateSpeed)
        safeStep("updateTrails", updateTrails)
    end

    if _renderFrame % 4 == 0 then
        safeStep("updateAuraFollow", updateAuraFollow)
        safeStep("updateWorld", updateWorld)
        safeStep("updateEmote", updateEmote)
        safeStep("updateTeleportSnapshot", updateTeleportSnapshot)
    end
end)

RunService:BindToRenderStep(ANTIAIM_STEP_NAME, Enum.RenderPriority.Character.Value, function()
    safeStep("updateAntiAim", updateAntiAim)
end)

attachAura()

local function Unload()
    for _, set in pairs(espCache) do destroyDrawingSet(set) end
    espCache = {}
    pcall(function() if TI.frame then TI.frame:Destroy() end end)
    for _, fx in ipairs(hitNumberState.active) do pcall(function() fx.label:Remove() end) end
    for _, label in ipairs(hitNumberState.pool) do pcall(function() label:Remove() end) end
    hitNumberState.active, hitNumberState.pool = {}, {}
    destroyTrailSet(trailState.main)
    destroyTrailSet(trailState.feet)
    destroyOrbitText()
    pcall(function() selfCosmeticsCharConn:Disconnect() end)
    if selfCosmetics.charKey and selfCosmetics.desc then
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and char == selfCosmetics.charKey then
            pcall(function() hum:ApplyDescription(selfCosmetics.desc) end)
        end
    end
    for plr in pairs(champCache) do clearChamsFor(plr) end
    clearSelfChams()
    pcall(function() chamsFolder:Destroy() end)
    pcall(function() chamsPlayerAddedConn:Disconnect() end)
    pcall(function() selfCharAddedConn:Disconnect() end)
    for _, conn in pairs(chamsCharConns) do pcall(function() conn:Disconnect() end) end
    detachAura()
    pcall(function() auraCharConn:Disconnect() end)
    Camera.FieldOfView = originalFOV
    Config.SilentAim.Enabled = false
    if oldMouseIndex then
        pcall(function() hookmetamethod(LocalMouse, "__index", oldMouseIndex) end)
    end
    if oldNamecall then
        pcall(function() hookmetamethod(game, "__namecall", oldNamecall) end)
    end
    Config.Movement.FlightEnabled = false
    clearFlight()
    if originalWalkSpeed ~= nil then
        local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum.WalkSpeed = originalWalkSpeed end) end
        originalWalkSpeed = nil
    end
    pcall(function() hitSound:Destroy() end)
    restoreWorld()
    if fovCircle then fovCircle:Remove() end
    if silentFovCircle then silentFovCircle:Remove() end
    if targetTracer then targetTracer:Remove() end
    for _, l in pairs(crosshairLines) do pcall(function() l:Remove() end) end
    if crosshairLabel then pcall(function() crosshairLabel:Remove() end) end
    pcall(function() mainRenderConn:Disconnect() end)
    pcall(function() RunService:UnbindFromRenderStep(ANTIAIM_STEP_NAME) end)
    pcall(function() Library:Unload() end)
    pcall(function() if mobileGui then mobileGui:Destroy() end end)
end

getgenv().BrutalPvP_Unload = Unload
