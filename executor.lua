-- Kovak HUB v19 - executor
-- Animações próprias, aura, trail, invis real. Gating real: K.canUse("EXECUTOR").
-- Animator: o do próprio Humanoid (criado se faltar) para que a animação replique.

local K = shared.Kovak
local S = {}
K.mods.executor = S

local RS = K.Services.RunService
local CFG = K.CFG
local LP = K.LP
local COLOR = K.ClassColors.EXECUTOR

local animTracks = {}
local animConn
local auraOn, trailOn, invisOn = false, false, false

local function requireExecutor()
    if K.canUse("EXECUTOR") then return true end
    K.notify("Executor", "Recurso exclusivo da classe EXECUTOR.", 4)
    return false
end

local function getAnimator()
    local hum = K.getHum()
    if not hum then return nil end
    local animator = hum:FindFirstChildOfClass("Animator")
    if not animator then
        animator = Instance.new("Animator")
        animator.Parent = hum
    end
    return animator
end

function S.playAnim(id, priority)
    local animator = getAnimator()
    if not animator then return nil end
    local anim = Instance.new("Animation")
    anim.AnimationId = tostring(id)
    local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
    if not ok or not track then return nil end
    track.Priority = priority or Enum.AnimationPriority.Action
    track.Looped = true
    track:Play()
    return track
end

local function stopTrack(name)
    local t = animTracks[name]
    if t then
        pcall(function() t:Stop() end)
        animTracks[name] = nil
    end
end

local function ensureTrack(name, id)
    local t = animTracks[name]
    if not t or not t.IsPlaying then
        stopTrack(name)
        animTracks[name] = S.playAnim(id, Enum.AnimationPriority.Action)
    end
end

function S.startExecutorAnims()
    if not requireExecutor() then return end
    S.stopExecutorAnims()
    animConn = RS.Heartbeat:Connect(function()
        local hum = K.getHum()
        if not hum or hum.Health <= 0 then return end
        local moving = hum.MoveDirection.Magnitude > 0.5
        if CFG.Fly and moving then
            stopTrack("walk")
            stopTrack("idle")
            ensureTrack("fly", CFG.FlyId)
        elseif moving then
            stopTrack("fly")
            stopTrack("idle")
            ensureTrack("walk", CFG.WalkId)
        else
            stopTrack("fly")
            stopTrack("walk")
            ensureTrack("idle", CFG.IdleId)
        end
    end)
end

function S.stopExecutorAnims()
    if animConn then animConn:Disconnect() animConn = nil end
    for name in pairs(animTracks) do stopTrack(name) end
end

function S.setWalkId(id) CFG.WalkId = tostring(id) stopTrack("walk") end
function S.setFlyId(id) CFG.FlyId = tostring(id) stopTrack("fly") end
function S.setIdleId(id) CFG.IdleId = tostring(id) stopTrack("idle") end

-- ===================== Auras =====================
-- Visual LOCAL (só você vê), mas o estilo é anunciado por mensagem: quem usa o hub e liga
-- "Ver VFX de outros" vê a sua aura no seu personagem. Partes anchored locais, sem colisão.

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = K.Services.Players
local WS = K.Services.Workspace

local function c3(r, g, b) return Color3.fromRGB(r, g, b) end

S.AURAS = {
    {id = "destruicao", label = "Destruição"},
    {id = "gelo", label = "Gelo absoluto"},
    {id = "raio", label = "Tempestade de raios"},
    {id = "divina", label = "Divina"},
    {id = "sombra", label = "Sombra do abismo"},
    {id = "sangue", label = "Sangue"},
    {id = "galaxia", label = "Galáxia"},
}

local AURA_DEFS = {
    destruicao = {c1 = c3(255, 60, 20), c2 = c3(60, 0, 0), scale = 3.2, rings = 3, rocks = 14, bolts = 0.09,
        shock = 1.1, rockMat = Enum.Material.Basalt, rockColor = c3(40, 25, 25), light = 60},
    gelo = {c1 = c3(170, 235, 255), c2 = c3(255, 255, 255), scale = 1.6, rings = 2, rocks = 10, bolts = 0,
        shock = 2, rockMat = Enum.Material.Ice, rockColor = c3(180, 230, 255), light = 30},
    raio = {c1 = c3(255, 240, 90), c2 = c3(110, 160, 255), scale = 1.8, rings = 2, rocks = 0, bolts = 0.05,
        shock = 1.5, light = 45},
    divina = {c1 = c3(255, 225, 120), c2 = c3(255, 255, 255), scale = 2, rings = 3, rocks = 6, bolts = 0,
        shock = 2.2, rockMat = Enum.Material.Neon, rockColor = c3(255, 235, 150), light = 40, halo = true},
    sombra = {c1 = c3(140, 0, 220), c2 = c3(10, 0, 20), scale = 2.8, rings = 2, rocks = 8, bolts = 0.2,
        shock = 1.6, rockMat = Enum.Material.Slate, rockColor = c3(25, 10, 40), light = 35},
    sangue = {c1 = c3(200, 0, 20), c2 = c3(40, 0, 5), scale = 2.2, rings = 2, rocks = 8, bolts = 0.3,
        shock = 1.8, rockMat = Enum.Material.Neon, rockColor = c3(160, 0, 15), light = 35},
    galaxia = {c1 = c3(150, 90, 255), c2 = c3(60, 230, 255), scale = 2.4, rings = 3, rocks = 22, bolts = 0,
        shock = 1.4, rockMat = Enum.Material.Neon, rockColor = c3(190, 150, 255), light = 40, small = true},
}

local TEX = {
    fire = "rbxasset://textures/particles/fire_main.dds",
    smoke = "rbxasset://textures/particles/smoke_main.dds",
    spark = "rbxasset://textures/particles/sparkles_main.dds",
}

local function ghostPart(parent, size, color, material, shape)
    local p = Instance.new("Part")
    p.Anchored = true
    p.CanCollide = false
    p.CanQuery = false
    p.CanTouch = false
    p.CastShadow = false
    p.Size = size
    p.Color = color
    p.Material = material or Enum.Material.Neon
    if shape then p.Shape = shape end
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end

local function emitter(att, tex, def, o)
    local e = Instance.new("ParticleEmitter")
    e.Texture = tex
    e.Rate = o.rate
    e.Lifetime = NumberRange.new(o.life[1], o.life[2])
    e.Speed = NumberRange.new(o.speed[1], o.speed[2])
    e.SpreadAngle = Vector2.new(o.spread or 180, o.spread or 180)
    e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, o.size), NumberSequenceKeypoint.new(1, o.size * (o.grow or 0))})
    e.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, o.t0 or 0.2), NumberSequenceKeypoint.new(1, 1)})
    e.Color = ColorSequence.new(o.c1 or def.c1, o.c2 or def.c2)
    e.LightEmission = o.emit or 1
    e.Acceleration = o.accel or Vector3.new(0, 8, 0)
    e.Rotation = NumberRange.new(0, 360)
    e.RotSpeed = NumberRange.new(-120, 120)
    e.LockedToPart = false
    e.Parent = att
    return e
end

-- Constrói a aura em `char`; devolve função de limpeza
local function buildAura(char, id)
    local def = AURA_DEFS[id]
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not def or not root then return function() end end
    local s = def.scale
    local folder = Instance.new("Folder")
    folder.Name = "KovakAura"
    folder.Parent = WS
    local att = Instance.new("Attachment")
    att.Name = "KovakAuraAtt"
    att.Parent = root

    emitter(att, TEX.fire, def, {rate = 60 * s, life = {0.8, 1.8}, speed = {6 * s, 22 * s}, size = 2.2 * s, grow = 0.2})
    emitter(att, TEX.smoke, def, {rate = 18 * s, life = {1.5, 3}, speed = {2, 10 * s}, size = 5 * s, grow = 2.4,
        t0 = 0.55, emit = 0.25, c1 = def.c2, c2 = def.c2, accel = Vector3.new(0, 4, 0)})
    emitter(att, TEX.spark, def, {rate = 40 * s, life = {1, 2.2}, speed = {20 * s, 55 * s}, size = def.small and 1 or 1.6,
        grow = 0.1, c1 = def.c2, c2 = def.c1, accel = Vector3.new(0, -4, 0)})

    local light = Instance.new("PointLight")
    light.Color = def.c1
    light.Range = def.light
    light.Brightness = 3
    light.Parent = root

    local rings = {}
    for i = 1, def.rings do
        local d = 4 + i * 2.5 * s
        local r = ghostPart(folder, Vector3.new(0.25, d, d), def.c1, Enum.Material.Neon, Enum.PartType.Cylinder)
        r.Transparency = 0.35 + i * 0.1
        rings[i] = {part = r, y = (i - 2) * 1.8, speed = (i % 2 == 0 and 1 or -1) * (1.5 + i), tilt = (i - 1) * 0.35}
    end
    local rocks = {}
    for i = 1, def.rocks do
        local sz = (0.5 + math.random() * 1.4) * (s > 2 and 1.6 or 1)
        local p = ghostPart(folder, Vector3.new(sz, sz * (0.6 + math.random()), sz), def.rockColor, def.rockMat, Enum.PartType.Block)
        rocks[i] = {part = p, a = math.random() * 6.28, r = (5 + math.random() * 7) * (s > 2 and 1.3 or 1),
            h = -2 + math.random() * 6, sp = (0.6 + math.random()) * (math.random() < 0.5 and -1 or 1), ph = math.random() * 6.28,
            rot = Vector3.new(math.random(), math.random(), math.random())}
    end
    local halo
    if def.halo then
        halo = ghostPart(folder, Vector3.new(0.2, 3.5, 3.5), def.c2, Enum.Material.Neon, Enum.PartType.Cylinder)
    end

    local t = 0
    local boltT, shockT = 0, 0
    local conn
    conn = RS.Heartbeat:Connect(function(dt)
        if not root.Parent then return end
        t = t + dt
        local base = root.CFrame
        for _, r in ipairs(rings) do
            r.part.CFrame = base * CFrame.new(0, r.y, 0) * CFrame.Angles(r.tilt, t * r.speed, 0) * CFrame.Angles(0, 0, math.pi / 2)
        end
        for _, k in ipairs(rocks) do
            k.a = k.a + dt * k.sp
            local y = k.h + math.sin(t * 2 + k.ph) * 1.2
            k.part.CFrame = base * CFrame.new(math.cos(k.a) * k.r, y, math.sin(k.a) * k.r)
                * CFrame.Angles(t * k.rot.X * 3, t * k.rot.Y * 3, t * k.rot.Z * 3)
        end
        if halo then halo.CFrame = base * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, t * 2, math.pi / 2) end
        if def.bolts > 0 then
            boltT = boltT + dt
            if boltT >= def.bolts then
                boltT = 0
                local dir = Vector3.new(math.random() - 0.5, math.random() * 0.8 - 0.2, math.random() - 0.5).Unit
                local len = (6 + math.random() * 14) * s * 0.6
                local b = ghostPart(folder, Vector3.new(0.18, 0.18, len), math.random() < 0.5 and def.c1 or c3(255, 255, 255))
                b.CFrame = CFrame.lookAt(base.Position + dir * len / 2, base.Position + dir * len)
                Debris:AddItem(b, 0.12)
            end
        end
        shockT = shockT + dt
        if shockT >= def.shock then
            shockT = 0
            local w = ghostPart(folder, Vector3.new(0.4, 4, 4), def.c1, Enum.Material.Neon, Enum.PartType.Cylinder)
            w.Transparency = 0.3
            w.CFrame = base * CFrame.new(0, -2.8, 0) * CFrame.Angles(0, 0, math.pi / 2)
            local grow = 70 * s * 0.6
            TweenService:Create(w, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Size = Vector3.new(0.4, grow, grow), Transparency = 1}):Play()
            Debris:AddItem(w, 1.2)
        end
    end)

    return function()
        if conn then conn:Disconnect() end
        pcall(function() folder:Destroy() end)
        pcall(function() att:Destroy() end)
        pcall(function() light:Destroy() end)
    end
end

local ownCleanup
local remoteAuras = {} -- [Player.Name] = {cleanup, id}

function S.setAuraStyle(id)
    if AURA_DEFS[id] then
        CFG.AuraStyle = id
        if auraOn then S.createAura(true) end
    end
end

function S.createAura(on)
    if not requireExecutor() then return end
    auraOn = on ~= false
    if ownCleanup then pcall(ownCleanup) ownCleanup = nil end
    if auraOn and LP.Character then
        ownCleanup = buildAura(LP.Character, CFG.AuraStyle)
        K.broadcastMessage("AURA:" .. CFG.AuraStyle)
    elseif not auraOn then
        K.broadcastMessage("AURA:off")
    end
end

local function handleAuraMessage(sender, data)
    if not CFG.SukunaVFX then return end
    if K.DETECTED_TIERS[sender] ~= "EXECUTOR" then return end
    local old = remoteAuras[sender]
    if old then pcall(old.cleanup) remoteAuras[sender] = nil end
    local plr = Players:FindFirstChild(sender)
    if data ~= "off" and AURA_DEFS[data] and plr and plr.Character then
        remoteAuras[sender] = {cleanup = buildAura(plr.Character, data), id = data}
    end
end
K.on("AURA", handleAuraMessage)

-- ===================== Extras surreais =====================

local cloneConn, meteorConn, rainbowConn
local rainbowSaved = {}

function S.startClones(on)
    if not requireExecutor() then return end
    if cloneConn then cloneConn:Disconnect() cloneConn = nil end
    CFG.Clones = on and true or false
    if not on then return end
    local acc = 0
    cloneConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.07 then return end
        acc = 0
        local char, root = LP.Character, K.getRoot()
        if not char or not root or root.AssemblyLinearVelocity.Magnitude < 8 then return end
        local folder = Instance.new("Folder")
        folder.Parent = WS
        for _, p in ipairs(char:GetChildren()) do
            if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" and p.Transparency < 1 then
                local g = ghostPart(folder, p.Size, COLOR, Enum.Material.Neon)
                g.CFrame = p.CFrame
                g.Transparency = 0.4
                TweenService:Create(g, TweenInfo.new(0.55), {Transparency = 1}):Play()
            end
        end
        Debris:AddItem(folder, 0.6)
    end)
end

function S.startMeteors(on)
    if not requireExecutor() then return end
    if meteorConn then meteorConn:Disconnect() meteorConn = nil end
    CFG.Meteors = on and true or false
    if not on then return end
    local acc = 0
    meteorConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.22 then return end
        acc = 0
        local root = K.getRoot()
        if not root then return end
        local ang, rad = math.random() * 6.28, 10 + math.random() * 45
        local ground = root.Position + Vector3.new(math.cos(ang) * rad, -3, math.sin(ang) * rad)
        local ray = WS:Raycast(ground + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0))
        if ray then ground = ray.Position end
        local m = ghostPart(WS, Vector3.new(4, 4, 4), c3(255, 110, 20), Enum.Material.Neon, Enum.PartType.Ball)
        m.Position = ground + Vector3.new(math.random() * 20 - 10, 90, math.random() * 20 - 10)
        local tw = TweenService:Create(m, TweenInfo.new(0.55, Enum.EasingStyle.Linear), {Position = ground})
        tw:Play()
        tw.Completed:Connect(function()
            m.Size = Vector3.new(4, 4, 4)
            local fl = Instance.new("PointLight", m)
            fl.Range = 40 fl.Brightness = 6 fl.Color = c3(255, 140, 40)
            TweenService:Create(m, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Size = Vector3.new(26, 26, 26), Transparency = 1}):Play()
            Debris:AddItem(m, 0.5)
        end)
    end)
end

function S.startRainbow(on)
    if not requireExecutor() then return end
    if rainbowConn then rainbowConn:Disconnect() rainbowConn = nil end
    CFG.Rainbow = on and true or false
    if on then
        rainbowConn = RS.Heartbeat:Connect(function()
            local char = LP.Character
            if not char then return end
            local col = Color3.fromHSV((tick() * 0.35) % 1, 1, 1)
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                    if not rainbowSaved[p] then rainbowSaved[p] = {p.Color, p.Material} end
                    p.Color = col
                    p.Material = Enum.Material.Neon
                end
            end
        end)
    else
        for p, s in pairs(rainbowSaved) do
            pcall(function() p.Color, p.Material = s[1], s[2] end)
            rainbowSaved[p] = nil
        end
    end
end

-- Modo Deus (visual + mobilidade): fly, speed, noclip e aura de destruição de uma vez
function S.godMode(on)
    if not requireExecutor() then return end
    local mv = K.mods.movement
    if on then
        CFG.AuraStyle = "destruicao"
        S.createAura(true)
        S.startClones(true)
        CFG.SpeedOn, CFG.Speed = true, 90
        if mv then
            mv.applySpeed()
            CFG.Fly = true
            mv.startFly()
        end
    else
        S.createAura(false)
        S.startClones(false)
        CFG.SpeedOn = false
        if mv then
            mv.applySpeed()
            CFG.Fly = false
            mv.stopFly()
        end
    end
end

local trailObjects = {}

local function clearTrail()
    for _, o in ipairs(trailObjects) do o:Destroy() end
    trailObjects = {}
end

function S.createTrail(on)
    if not requireExecutor() then return end
    trailOn = on ~= false
    clearTrail()
    if not trailOn then return end
    local root = K.getRoot()
    if not root then return end
    local a0 = Instance.new("Attachment")
    a0.Position = Vector3.new(0, 1.2, 0)
    a0.Parent = root
    local a1 = Instance.new("Attachment")
    a1.Position = Vector3.new(0, -1.2, 0)
    a1.Parent = root
    local trail = Instance.new("Trail")
    trail.Attachment0 = a0
    trail.Attachment1 = a1
    trail.Color = ColorSequence.new(COLOR, Color3.new(0, 0, 0))
    trail.Transparency = NumberSequence.new(0.1, 1)
    trail.LightEmission = 1
    trail.Lifetime = 0.5
    trail.Parent = root
    trailObjects = {a0, a1, trail}
end

-- ===================== Invis real =====================
-- Esconde para todos os clientes só o que replica da sua posse (Transparency etc.).

local invisSaved = {}

function S.startRealInvis(on)
    if not requireExecutor() then return end
    local char = LP.Character
    if not char then return end
    invisOn = on and true or false
    if invisOn then
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("BasePart") then
                if not invisSaved[d] then
                    invisSaved[d] = {
                        Transparency = d.Transparency, CanCollide = d.CanCollide,
                        CanQuery = d.CanQuery, CanTouch = d.CanTouch,
                    }
                end
                d.Transparency = 1
                d.CanCollide = false
                d.CanQuery = false
                d.CanTouch = false
            elseif d:IsA("Decal") then
                if not invisSaved[d] then invisSaved[d] = {Transparency = d.Transparency} end
                d.Transparency = 1
            end
        end
        local hum = K.getHum()
        if hum then
            invisSaved.__display = hum.DisplayDistanceType
            hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
        end
        local h = K.createHighlight(char, Color3.new(0, 0, 0), Color3.new(0, 0, 0))
        if h then
            h.FillTransparency = 1
            h.OutlineTransparency = 1
        end
    else
        for d, s in pairs(invisSaved) do
            if d == "__display" then
                local hum = K.getHum()
                if hum then hum.DisplayDistanceType = s end
            elseif d.Parent then
                for k, v in pairs(s) do d[k] = v end
            end
            invisSaved[d] = nil
        end
        K.removeHighlight(char)
    end
end

function S.enablePermanentInstinct()
    if not requireExecutor() then return end
    CFG.ESP = true
    local combat = K.mods.combat
    if combat then combat.startESP() end
end

-- ===================== Respawn =====================

local respawnConn

function S.initRespawn()
    if respawnConn then respawnConn:Disconnect() end
    respawnConn = LP.CharacterAdded:Connect(function()
        K.waitForCharacter(10)
        task.wait(0.5)
        invisSaved = {}
        if auraOn then S.createAura(true) end
        if trailOn then S.createTrail(true) end
        if invisOn then S.startRealInvis(true) end
    end)
    table.insert(K._conns, respawnConn)
end

function S.stopAll()
    S.stopExecutorAnims()
    if invisOn then S.startRealInvis(false) end
    auraOn = false
    if ownCleanup then pcall(ownCleanup) ownCleanup = nil end
    S.startClones(false) S.startMeteors(false) S.startRainbow(false)
    for name, r in pairs(remoteAuras) do pcall(r.cleanup) remoteAuras[name] = nil end
    clearTrail()
    trailOn = false
end

S.initRespawn()

return S
