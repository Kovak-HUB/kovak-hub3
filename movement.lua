-- Kovak HUB v19 - movement
-- Movimento, utilidades e servidor. Tudo que muda estado global guarda o original e restaura.

local K = shared.Kovak
local S = {}
K.mods.movement = S

local RS = K.Services.RunService
local UIS = K.Services.UserInputService
local WS = K.Services.Workspace
local Lighting = K.Services.Lighting
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP

local conns = {}

local function disconnect(name)
    if conns[name] then
        conns[name]:Disconnect()
        conns[name] = nil
    end
end

local function hum()
    return K.getHum()
end

-- ===================== Valores simples =====================

-- Speed: o jogo reseta WalkSpeed depois de alguns segundos, então reaplicamos todo frame.
-- Modo CFrame (padrão): soma deslocamento na direção em que você anda; não depende de WalkSpeed.
function S.applySpeed()
    disconnect("speed")
    local h = hum()
    if not CFG.SpeedOn then
        if h then h.WalkSpeed = 16 end
        return
    end
    conns.speed = RS.Heartbeat:Connect(function(dt)
        local hh = hum()
        if not hh or hh.Health <= 0 then return end
        if CFG.SpeedCFrame then
            local root = K.getRoot()
            local md = hh.MoveDirection
            if root and md.Magnitude > 0.1 and hh.WalkSpeed > 0.5 then
                root.CFrame = root.CFrame + md.Unit * math.max(CFG.Speed - 16, 0) * dt
            end
        elseif hh.WalkSpeed ~= CFG.Speed then
            hh.WalkSpeed = CFG.Speed
        end
    end)
end

function S.applyJumpPower()
    disconnect("jump")
    local h = hum()
    if not CFG.JumpOn then
        if h then h.UseJumpPower = true h.JumpPower = 50 end
        return
    end
    conns.jump = RS.Heartbeat:Connect(function()
        local hh = hum()
        if hh and hh.JumpPower ~= CFG.JumpPower then
            hh.UseJumpPower = true
            hh.JumpPower = CFG.JumpPower
        end
    end)
end

function S.toggleInfJump(on)
    CFG.InfJump = on
    disconnect("infjump")
    if on then
        conns.infjump = UIS.JumpRequest:Connect(function()
            local h = hum()
            if h and CFG.InfJump then h:ChangeState(Enum.HumanoidStateType.Jumping) end
        end)
    end
end

-- Impede que o jogo te deixe lento (WalkSpeed abaixo do mínimo). Experimental: se o jogo
-- usar lentidão por outro mecanismo, não terá efeito.
function S.toggleNoSlow(on)
    CFG.NoSlow = on
    disconnect("noslow")
    if on then
        conns.noslow = RS.Heartbeat:Connect(function()
            local h = hum()
            if h and CFG.NoSlow and not CFG.SpeedOn and h.WalkSpeed < CFG.NoSlowSpeed then
                h.WalkSpeed = CFG.NoSlowSpeed
            end
        end)
    end
end

-- ===================== Fly =====================

local flyBV, flyBG

local function clearFlyObjects()
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
    local h = hum()
    if h then h.PlatformStand = false end
end

function S.stopFly()
    CFG.Fly = false
    disconnect("fly")
    clearFlyObjects()
end

function S.startFly()
    disconnect("fly")
    clearFlyObjects()
    CFG.Fly = true
    conns.fly = RS.RenderStepped:Connect(function()
        if not CFG.Fly then return end
        local root, hm, cam = K.getRoot(), hum(), WS.CurrentCamera
        if not root or not hm or not cam then return end
        if not flyBV or flyBV.Parent ~= root or not flyBG or flyBG.Parent ~= root then
            clearFlyObjects()
            flyBV = Instance.new("BodyVelocity")
            flyBV.MaxForce = Vector3.new(1e8, 1e8, 1e8)
            flyBV.Velocity = Vector3.zero
            flyBV.Parent = root
            flyBG = Instance.new("BodyGyro")
            flyBG.MaxTorque = Vector3.new(1e8, 1e8, 1e8)
            flyBG.P = 20000
            flyBG.Parent = root
        end
        hm.PlatformStand = true
        local cl = cam.CFrame:VectorToObjectSpace(hm.MoveDirection)
        local fw = -cl.Z
        local st = cl.X
        local tv = Vector3.zero
        if math.abs(fw) > 0.05 or math.abs(st) > 0.05 then
            tv = K.normalizeSafe(cam.CFrame.LookVector * fw + cam.CFrame.RightVector * st)
                * CFG.FlySpeed * math.min(hm.MoveDirection.Magnitude, 1)
        end
        flyBV.Velocity = flyBV.Velocity:Lerp(tv, 0.25)
        flyBG.CFrame = cam.CFrame
        -- o dash/golpes do jogo mexem na velocidade: reaplica por cima
        root.AssemblyLinearVelocity = flyBV.Velocity
    end)
end

-- ===================== Noclip =====================

local noclipSaved = {}

function S.toggleNoclip(on)
    CFG.Noclip = on
    disconnect("noclip")
    if on then
        conns.noclip = RS.Stepped:Connect(function()
            local char = LP.Character
            if not char or not CFG.Noclip then return end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    noclipSaved[p] = true
                    p.CanCollide = false
                end
            end
        end)
    else
        for p in pairs(noclipSaved) do
            if p.Parent then p.CanCollide = true end
            noclipSaved[p] = nil
        end
    end
end

-- ===================== Visual =====================

local lightSaved

function S.toggleFullbright(on)
    CFG.Fullbright = on
    disconnect("fullbright")
    if on then
        if not lightSaved then
            lightSaved = {
                Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime,
                FogEnd = Lighting.FogEnd, GlobalShadows = Lighting.GlobalShadows,
                Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
            }
        end
        conns.fullbright = RS.RenderStepped:Connect(function()
            if not CFG.Fullbright then return end
            Lighting.Brightness = 2
            Lighting.ClockTime = 14
            Lighting.FogEnd = 1e6
            Lighting.GlobalShadows = false
            Lighting.Ambient = Color3.new(1, 1, 1)
            Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        end)
    elseif lightSaved then
        for k, v in pairs(lightSaved) do Lighting[k] = v end
        lightSaved = nil
    end
end

local fpsSaved

function S.toggleFPSBoost(on)
    CFG.FPSBoost = on
    if on and not fpsSaved then
        fpsSaved = {
            Quality = nil, GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd,
            Particles = {},
        }
        pcall(function()
            fpsSaved.Quality = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 1e6
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("ParticleEmitter") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
                if d.Enabled then
                    fpsSaved.Particles[d] = true
                    d.Enabled = false
                end
            end
        end
    elseif not on and fpsSaved then
        pcall(function()
            if fpsSaved.Quality then settings().Rendering.QualityLevel = fpsSaved.Quality end
        end)
        Lighting.GlobalShadows = fpsSaved.GlobalShadows
        Lighting.FogEnd = fpsSaved.FogEnd
        for d in pairs(fpsSaved.Particles) do
            if d.Parent then d.Enabled = true end
        end
        fpsSaved = nil
    end
end

local lagSaved

function S.toggleAntilag(on)
    CFG.Antilag = on
    if on and not lagSaved then
        lagSaved = {}
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("Decal") or d:IsA("Texture") then
                if d.Transparency < 1 then
                    lagSaved[d] = d.Transparency
                    d.Transparency = 1
                end
            elseif d:IsA("BasePart") and d.Reflectance > 0 then
                lagSaved[d] = {Reflectance = d.Reflectance}
                d.Reflectance = 0
            end
        end
    elseif not on and lagSaved then
        for d, v in pairs(lagSaved) do
            if d.Parent then
                if type(v) == "number" then d.Transparency = v else d.Reflectance = v.Reflectance end
            end
        end
        lagSaved = nil
    end
end

local fovOriginal

function S.toggleFOV(on)
    CFG.FOVOn = on
    disconnect("fov")
    local cam = WS.CurrentCamera
    if on then
        if cam and not fovOriginal then fovOriginal = cam.FieldOfView end
        conns.fov = RS.RenderStepped:Connect(function()
            local c = WS.CurrentCamera
            if c and CFG.FOVOn then c.FieldOfView = CFG.FOV end
        end)
    else
        if cam and fovOriginal then cam.FieldOfView = fovOriginal end
        fovOriginal = nil
    end
end

-- ===================== Teleportes =====================

function S.tpToPlayer(plr)
    local root = plr and K.getRoot(plr.Character)
    if not root then return false end
    return K.safeTeleport(root.CFrame * CFrame.new(0, 0, 4))
end

-- Teleporta para onde o centro da câmera está mirando (funciona no celular)
function S.tpToAim()
    local res = K.raycastFromCamera(1000)
    if not res then return false end
    return K.safeTeleport(res.Position + Vector3.new(0, 3, 0))
end

-- Ctrl + clique teleporta ao ponto clicado (só PC; no celular use tpToAim)
function S.toggleClickTP(on)
    CFG.ClickTP = on
    disconnect("clicktp")
    if on then
        conns.clicktp = UIS.InputBegan:Connect(function(input, processed)
            if processed or not CFG.ClickTP then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1
                and UIS:IsKeyDown(Enum.KeyCode.LeftControl) then
                local hit = LP:GetMouse().Hit
                if hit then K.safeTeleport(hit.Position + Vector3.new(0, 3, 0)) end
            end
        end)
    end
end

function S.saveWaypoint(name) return K.saveWaypoint(name) end
function S.teleportWaypoint(name) return K.teleportWaypoint(name) end
function S.listWaypoints() return K.listWaypoints() end
function S.deleteWaypoint(name) return K.deleteWaypoint(name) end

-- Plataforma própria no alto do mapa (não depende de coordenadas do jogo)
local afkPlatform, afkReturn

function S.toggleAFKSafeZone(on)
    CFG.AFKSafeZone = on
    if on then
        local root = K.getRoot()
        if not root or afkPlatform then return end
        afkReturn = root.CFrame
        afkPlatform = Instance.new("Part")
        afkPlatform.Name = "KovakAFKPlatform"
        afkPlatform.Size = Vector3.new(60, 2, 60)
        afkPlatform.Anchored = true
        afkPlatform.Transparency = 0.6
        afkPlatform.Position = Vector3.new(root.Position.X, root.Position.Y + 3000, root.Position.Z)
        afkPlatform.Parent = WS
        K.safeTeleport(afkPlatform.CFrame * CFrame.new(0, 4, 0))
    else
        if afkReturn then K.safeTeleport(afkReturn) end
        if afkPlatform then afkPlatform:Destroy() end
        afkPlatform, afkReturn = nil, nil
    end
end

-- ===================== Proteção / utilidades =====================

-- Anti-AFK: simula clique quando o Roblox dispara Idled
function S.toggleAntiAFK(on)
    CFG.AntiAFK = on
    disconnect("antiafk")
    if on then
        conns.antiafk = LP.Idled:Connect(function()
            pcall(function()
                local vu = K.Services.VirtualUser
                vu:CaptureController()
                vu:ClickButton2(Vector2.new(0, 0))
            end)
        end)
    end
end

-- Zera giro/velocidade absurdos no seu personagem. Limites UNCALIBRATED: se travar
-- dash ou habilidade do jogo, aumente os números.
function S.toggleAntiFling(on)
    CFG.AntiFling = on
    disconnect("antifling")
    if on then
        conns.antifling = RS.Heartbeat:Connect(function()
            local root = K.getRoot()
            if not root or CFG.Fly then return end
            if root.AssemblyAngularVelocity.Magnitude > 60
                or root.AssemblyLinearVelocity.Magnitude > 300 then
                root.AssemblyAngularVelocity = Vector3.zero
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end)
    end
end

function S.spectate(plr)
    local cam = WS.CurrentCamera
    local hm = plr and plr.Character and K.getHum(plr.Character)
    if not cam or not hm then return false end
    cam.CameraSubject = hm
    return true
end

function S.stopSpectate()
    local cam = WS.CurrentCamera
    local mine = hum()
    if cam and mine then cam.CameraSubject = mine end
end

-- ===================== Servidor =====================

function S.rejoin()
    local TS = K.Services.TeleportService
    local ok, err = pcall(function()
        if #Players:GetPlayers() <= 1 then
            TS:Teleport(game.PlaceId, LP)
        else
            TS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
        end
    end)
    if not ok then K.notify("Kovak", "Rejoin falhou: " .. tostring(err), 5) end
    return ok
end

-- mode "cheio": servidor mais populoso com vaga; "vazio": o menos populoso.
-- Usa a API pública de servidores do Roblox; não testado no seu executor.
function S.serverHop(mode)
    task.spawn(function()
        local order = (mode == "vazio") and "Asc" or "Desc"
        local ok, res = pcall(function()
            local url = "https://games.roblox.com/v1/games/" .. game.PlaceId
                .. "/servers/Public?sortOrder=" .. order .. "&limit=100"
            return K.Services.HttpService:JSONDecode(game:HttpGet(url))
        end)
        if not ok or type(res) ~= "table" or type(res.data) ~= "table" then
            K.notify("Server hop", "Falha ao listar servidores.", 5)
            return
        end
        local best
        for _, srv in ipairs(res.data) do
            if srv.id ~= game.JobId and type(srv.playing) == "number" and type(srv.maxPlayers) == "number"
                and srv.playing < srv.maxPlayers - 1 then
                best = srv
                break
            end
        end
        if not best then
            K.notify("Server hop", "Nenhum servidor disponível.", 5)
            return
        end
        K.notify("Server hop", "Indo para um servidor com " .. best.playing .. " jogadores...", 4)
        local okT, err = pcall(function()
            K.Services.TeleportService:TeleportToPlaceInstance(game.PlaceId, best.id, LP)
        end)
        if not okT then K.notify("Server hop", "Falhou: " .. tostring(err), 5) end
    end)
end

-- ===================== Extras (FREE) =====================

local xraySaved = {}
local fogSaved
local zoomSaved
local effSaved = {}
local lastSafe

local function loop(name, fn)
    disconnect(name)
    conns[name] = RS.Heartbeat:Connect(fn)
end

function S.toggleXray(on)
    CFG.Xray = on
    if on then
        task.spawn(function()
            local n = 0
            for _, d in ipairs(WS:GetDescendants()) do
                if not CFG.Xray then return end
                if d:IsA("BasePart") and not Players:GetPlayerFromCharacter(d.Parent) and not (LP.Character and d:IsDescendantOf(LP.Character)) then
                    if d.Transparency < 0.9 and not d.Parent:FindFirstChildOfClass("Humanoid") then
                        xraySaved[d] = true
                        d.LocalTransparencyModifier = 0.75
                    end
                end
                n = n + 1
                if n % 400 == 0 then task.wait() end
            end
        end)
    else
        for d in pairs(xraySaved) do
            pcall(function() d.LocalTransparencyModifier = 0 end)
            xraySaved[d] = nil
        end
    end
end

function S.toggleNoFog(on)
    CFG.NoFog = on
    if on then
        fogSaved = fogSaved or {Lighting.FogEnd, Lighting.FogStart}
        Lighting.FogEnd = 1e9
        for _, a in ipairs(Lighting:GetChildren()) do
            if a:IsA("Atmosphere") then effSaved[a] = a.Density a.Density = 0 end
        end
    elseif fogSaved then
        Lighting.FogEnd, Lighting.FogStart = fogSaved[1], fogSaved[2]
        fogSaved = nil
        for a, d in pairs(effSaved) do
            if typeof(a) == "Instance" and a:IsA("Atmosphere") then a.Density = d effSaved[a] = nil end
        end
    end
end

function S.toggleClock(on)
    CFG.ClockOn = on
    if on then
        loop("clock", function() Lighting.ClockTime = CFG.ClockTime end)
    else
        disconnect("clock")
    end
end

function S.toggleMaxZoom(on)
    CFG.MaxZoom = on
    if on then
        zoomSaved = zoomSaved or LP.CameraMaxZoomDistance
        LP.CameraMaxZoomDistance = 10000
    elseif zoomSaved then
        LP.CameraMaxZoomDistance = zoomSaved
        zoomSaved = nil
    end
end

function S.toggleSpin(on)
    CFG.Spin = on
    if on then
        loop("spin", function(dt)
            local root = K.getRoot()
            if root then root.CFrame = root.CFrame * CFrame.Angles(0, math.rad(CFG.SpinSpeed * 36 * dt), 0) end
        end)
    else
        disconnect("spin")
    end
end

function S.toggleAntiVoid(on)
    CFG.AntiVoid = on
    if on then
        loop("antivoid", function()
            local root, h = K.getRoot(), K.getHum()
            if not root or not h then return end
            local floorY = WS.FallenPartsDestroyHeight
            if h.FloorMaterial ~= Enum.Material.Air and root.Position.Y > floorY + 120 then
                lastSafe = root.CFrame
            elseif root.Position.Y < floorY + 60 and lastSafe and not K.voidTrapActive then
                root.AssemblyLinearVelocity = Vector3.zero
                root.CFrame = lastSafe + Vector3.new(0, 4, 0)
            end
        end)
    else
        disconnect("antivoid")
    end
end

function S.toggleNoEffects(on)
    CFG.NoEffects = on
    local function each(fn)
        for _, root in ipairs({Lighting, workspace.CurrentCamera}) do
            if root then
                for _, e in ipairs(root:GetChildren()) do fn(e) end
            end
        end
    end
    if on then
        each(function(e)
            if e:IsA("BlurEffect") or e:IsA("ColorCorrectionEffect") or e:IsA("BloomEffect")
                or e:IsA("SunRaysEffect") or e:IsA("DepthOfFieldEffect") then
                effSaved[e] = e.Enabled
                e.Enabled = false
            end
        end)
    else
        for e, was in pairs(effSaved) do
            if typeof(e) == "Instance" and e:IsA("PostEffect") or (typeof(e) == "Instance" and e:IsA("DepthOfFieldEffect")) then
                pcall(function() e.Enabled = was end)
                effSaved[e] = nil
            end
        end
    end
end

function S.toggleFaceNearest(on)
    CFG.FaceNearest = on
    if on then
        loop("facenearest", function()
            local root = K.getRoot()
            local e = root and K.closestEnemy(30)
            if root and e then
                local p = Vector3.new(e.root.Position.X, root.Position.Y, e.root.Position.Z)
                if (p - root.Position).Magnitude > 0.5 then
                    root.CFrame = CFrame.lookAt(root.Position, p)
                end
            end
        end)
    else
        disconnect("facenearest")
    end
end

-- ===================== Parar tudo / respawn =====================

function S.stopAll()
    CFG.SpeedOn = false
    S.applySpeed()
    CFG.JumpOn = false
    S.applyJumpPower()
    S.toggleInfJump(false)
    S.stopFly()
    S.toggleNoclip(false)
    S.toggleFullbright(false)
    S.toggleFPSBoost(false)
    S.toggleAntilag(false)
    S.toggleFOV(false)
    S.toggleNoSlow(false)
    S.toggleAntiFling(false)
    S.toggleAntiAFK(false)
    S.toggleClickTP(false)
    S.stopSpectate()
    S.toggleXray(false) S.toggleNoFog(false) S.toggleClock(false) S.toggleMaxZoom(false)
    S.toggleSpin(false) S.toggleAntiVoid(false) S.toggleNoEffects(false) S.toggleFaceNearest(false)
    if CFG.AFKSafeZone then S.toggleAFKSafeZone(false) end
end

table.insert(K._conns, LP.CharacterAdded:Connect(function()
    K.waitForCharacter(10)
    task.wait(0.5)
    if CFG.Fly then S.startFly() end
    if CFG.SpeedOn then S.applySpeed() end
    if CFG.JumpOn then S.applyJumpPower() end
    if CFG.InfJump then S.toggleInfJump(true) end
    if CFG.Fly then S.startFly() end
    if CFG.Noclip then S.toggleNoclip(true) end
end))

return S
