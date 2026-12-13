-- Kovak HUB v19 - combat
-- Cada feature: S.startX / S.stopX. Comandos saem por K.m1/K.block/K.dash/... (remotes
-- gravados na aba Calibração). Detecção de ataque inimigo: IDs aprendidos, palavras no
-- nome da animação ou heurística (animação não repetitiva de prioridade Action).
-- Todos os tempos e distâncias padrão são UNCALIBRATED.

local K = shared.Kovak
local S = {}
K.mods.combat = S

local RS = K.Services.RunService
local UIS = K.Services.UserInputService
local WS = K.Services.Workspace
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP

local ATTACK_WORDS = {"punch", "m1", "attack", "ultimate", "counter", "slash", "kick"}
local ACTION_PRIORITIES = {
    [Enum.AnimationPriority.Action] = true,
    [Enum.AnimationPriority.Action2] = true,
    [Enum.AnimationPriority.Action3] = true,
    [Enum.AnimationPriority.Action4] = true,
}

function S.isAttackTrack(track)
    if not track then return false end
    local id = K.animIdOf(track)
    if id and (K.ATTACK_ANIMS[id] or K.UPPERCUT_ANIMS[id]) then return true end
    local names = {}
    pcall(function() table.insert(names, tostring(track.Name):lower()) end)
    pcall(function() table.insert(names, tostring(track.Animation.Name):lower()) end)
    for _, nm in ipairs(names) do
        for _, w in ipairs(ATTACK_WORDS) do
            if nm:find(w, 1, true) then return true end
        end
    end
    local okP, prio = pcall(function() return track.Priority end)
    local okL, looped = pcall(function() return track.Looped end)
    if CFG.AttackHeuristic ~= false then
        if okP and okL and not looped and ACTION_PRIORITIES[prio] then return true end
    end
    -- detecção ampla: golpes que usam prioridade Movement/Core (skills de alguns personagens)
    if CFG.AttackBroad ~= false and okL and not looped then
        local okN, len = pcall(function() return track.Length end)
        if okN and len >= 0.25 and len <= 6 then
            for _, nm in ipairs(names) do
                for _, w in ipairs({"walk", "run", "idle", "jump", "fall", "climb", "swim", "land", "sit", "emote", "dance", "point", "wave", "cheer", "laugh"}) do
                    if nm:find(w, 1, true) then return false end
                end
            end
            if okP and (prio == Enum.AnimationPriority.Movement or prio == Enum.AnimationPriority.Core) then return true end
        end
    end
    return false
end

-- ===================== Observador de ataques inimigos =====================

local attackCbs = {}
local attackCbCount = 0
local watchEntries = {}
local playerAddedConn
local lastAttack = {}

local function onEnemyTrack(plr, track)
    if not S.isAttackTrack(track) then return end
    lastAttack[plr] = tick()
    local myRoot = K.getRoot()
    local root = K.getRoot(plr.Character)
    if not myRoot or not root then return end
    local toMe = myRoot.Position - root.Position
    local dist = toMe.Magnitude
    local facing = dist > 0.01 and (toMe.Unit:Dot(root.CFrame.LookVector) > 0.2)
    for _, cb in pairs(attackCbs) do
        pcall(cb, plr, track, dist, facing)
    end
end

local function hookPlayer(plr)
    if plr == LP or watchEntries[plr] then return end
    local entry = {}
    watchEntries[plr] = entry
    local function hookChar(char)
        if entry.track then entry.track:Disconnect() entry.track = nil end
        task.spawn(function()
            local hum = char:WaitForChild("Humanoid", 5)
            if not hum then return end
            local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5)
            if not animator then return end
            entry.track = animator.AnimationPlayed:Connect(function(t) onEnemyTrack(plr, t) end)
        end)
    end
    entry.char = plr.CharacterAdded:Connect(hookChar)
    if plr.Character then hookChar(plr.Character) end
end

local npcHooked = {}
local npcConns = {}
local function hookNpc(model)
    if npcHooked[model] or not model:IsA("Model") or Players:GetPlayerFromCharacter(model) or model == LP.Character then return end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    npcHooked[model] = true
    local fake = {Name = model.Name, Character = model}
    task.spawn(function()
        local an = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 3)
        if an then npcConns[#npcConns + 1] = an.AnimationPlayed:Connect(function(t) onEnemyTrack(fake, t) end) end
    end)
end
local function hookNpcs()
    local live = WS:FindFirstChild("Live")
    if not live then return end
    for _, m in ipairs(live:GetChildren()) do hookNpc(m) end
    npcConns[#npcConns + 1] = live.ChildAdded:Connect(function(m) task.wait(0.3) hookNpc(m) end)
end

local function registerAttackCb(name, fn)
    if attackCbs[name] == nil then attackCbCount = attackCbCount + 1 end
    attackCbs[name] = fn
    if attackCbCount == 1 then
        pcall(hookNpcs)
        for _, plr in ipairs(Players:GetPlayers()) do hookPlayer(plr) end
        playerAddedConn = Players.PlayerAdded:Connect(hookPlayer)
    end
end

local function unregisterAttackCb(name)
    if attackCbs[name] == nil then return end
    attackCbs[name] = nil
    attackCbCount = attackCbCount - 1
    if attackCbCount <= 0 then
        attackCbCount = 0
        if playerAddedConn then playerAddedConn:Disconnect() playerAddedConn = nil end
        for _, cn in ipairs(npcConns) do pcall(function() cn:Disconnect() end) end
        npcConns, npcHooked = {}, {}
        for plr, entry in pairs(watchEntries) do
            if entry.char then entry.char:Disconnect() end
            if entry.track then entry.track:Disconnect() end
            watchEntries[plr] = nil
        end
    end
end

-- ===================== Utilidades =====================

local function myRootHum()
    local char = LP.Character
    if not K.isAlive(char) then return nil end
    return K.getRoot(char), K.getHum(char)
end

local function faceHorizontal(root, targetPos)
    local flat = Vector3.new(targetPos.X - root.Position.X, 0, targetPos.Z - root.Position.Z)
    if flat.Magnitude < 0.05 then return end
    root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
end

local function hpFrac(hum)
    return hum.Health / math.max(hum.MaxHealth, 1)
end

local function hasForceField(char)
    return char:FindFirstChildOfClass("ForceField") ~= nil
end

local noclipSaved = {}
local function setCharNoclip(char, on)
    if not char then return end
    if on then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then
                noclipSaved[p] = true
                p.CanCollide = false
            end
        end
    else
        for p in pairs(noclipSaved) do
            if p.Parent then p.CanCollide = true end
            noclipSaved[p] = nil
        end
    end
end

-- ===================== Fábrica de features =====================
-- spec: flag (chave do CFG), step(dt), interval, onStart, onStop, attack(plr, track, dist, facing)

local features = {}
local STICK = {UnderEnemy = true, Underground = true, OrbitStrafe = true, TPBehind = true, Magnet = true, TopLay = true}

local function defineFeature(name, spec)
    local conn
    local active = false
    local acc = 0
    local stop

    local function start()
        if active then stop() end
        active = true
        acc = 0
        if STICK[name] then K.trackActions(true) end
        if spec.onStart then
            local ok, err = pcall(spec.onStart)
            if not ok then K.log("erro ao iniciar " .. name .. ": " .. tostring(err)) end
        end
        if spec.attack then
            registerAttackCb(name, function(plr, track, dist, facing)
                if CFG[spec.flag] then spec.attack(plr, track, dist, facing) end
            end)
        end
        if spec.step then
            conn = RS.Heartbeat:Connect(function(dt)
                if not CFG[spec.flag] then return end
                if STICK[name] and K.actionBusy() then return end
                acc = acc + dt
                if acc < (spec.interval or 0) then return end
                local d = acc
                acc = 0
                local ok, err = pcall(spec.step, d)
                if not ok then K.debugPrint(name, err) end
            end)
        end
    end

    stop = function()
        if conn then conn:Disconnect() conn = nil end
        if spec.attack then unregisterAttackCb(name) end
        if active and spec.onStop then pcall(spec.onStop) end
        if active and STICK[name] then K.trackActions(false) end
        active = false
    end

    S["start" .. name] = start
    S["stop" .. name] = stop
    features[name] = {stop = stop, flag = spec.flag}
end

-- ===================== Ataque básico =====================

defineFeature("KillAura", {
    flag = "KillAura", interval = 0.1,
    step = function()
        local root = myRootHum()
        if not root then return end
        local e = K.closestEnemy(CFG.AuraRange)
        if not e then return end
        faceHorizontal(root, e.root.Position)
        K.m1()
    end,
})

-- Aimbot de câmera. FOV = cone total em graus. Só atua com botão direito segurado se
-- AimRequireHold (no celular desligue essa opção).
defineFeature("Aimbot", {
    flag = "Aimbot",
    step = function()
        local cam = WS.CurrentCamera
        if not cam then return end
        if CFG.AimRequireHold and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then return end
        local camPos = cam.CFrame.Position
        local best, bestAngle
        for _, e in ipairs(K.getEnemiesInRange(CFG.AimRange)) do
            local aim = K.predictPosition(e.root, K.getPing() / 1000)
            local ang = K.angleBetween(cam.CFrame.LookVector, aim - camPos)
            if ang <= CFG.AimFOV / 2 and (not bestAngle or ang < bestAngle) then
                best, bestAngle = aim, ang
            end
        end
        if not best then return end
        local goal = K.lookAt(camPos, best)
        cam.CFrame = cam.CFrame:Lerp(goal, K.clamp(1 / math.max(CFG.AimSmooth, 1), 0.02, 1))
    end,
})

local comboCount = 0
local comboNext = 0

defineFeature("AutoCombo", {
    flag = "AutoCombo",
    onStart = function() comboCount = 0 comboNext = 0 end,
    step = function()
        local root = myRootHum()
        if not root then return end
        local e = K.closestEnemy(CFG.ComboRange)
        if not e then comboCount = 0 return end
        if tick() < comboNext then return end
        faceHorizontal(root, e.root.Position)
        K.m1()
        comboCount = comboCount + 1
        if comboCount >= 4 then
            comboCount = 0
            comboNext = tick() + CFG.ComboPause
        else
            comboNext = tick() + CFG.ComboGap
        end
    end,
})

-- Após o ataque inimigo terminar, castiga com M1
defineFeature("M1Punish", {
    flag = "M1Punish",
    attack = function(plr, track, dist)
        if dist > CFG.AuraRange + 6 then return end
        task.spawn(function()
            local t0 = tick()
            while track.IsPlaying and tick() - t0 < 3 do task.wait(0.03) end
            if not CFG.M1Punish then return end
            local root = K.getRoot(plr.Character)
            local mine = K.getRoot()
            if root and mine then faceHorizontal(mine, root.Position) end
            for _ = 1, CFG.PunishHits do
                if not CFG.M1Punish then break end
                K.m1()
                task.wait(0.12)
            end
        end)
    end,
})

-- ===================== Defesa =====================

local blockReleaseAt = 0
local blocking = false
local blockConn

-- Perfect Block: o jogo dá parry se o block sobe ~0.2s antes do golpe encostar (guias da comunidade).
-- Estimamos o instante do impacto (HitMoment, segundos desde o início da animação) e subimos o
-- block PerfectLead antes dele. Segura até BlockAfter depois e solta; BlockMaxHold evita ficar
-- com o block aberto (block break/grab). Valores padrão são estimativas: ajuste nos sliders.
local blockSince = 0
local blockToken = 0
local pendingPressAt = nil
local blockCooldownUntil = 0

local function releaseBlock()
    if blocking then
        blocking = false
        K.block(false)
        blockCooldownUntil = tick() + (CFG.BlockRegap or 0.12)
    end
end

local blockMaxCur = nil
local holdTrack = nil
K.blockSuppressUntil = 0
local function scheduleBlock(track, dist, facing, er)
    local reach = CFG.ParryRange
    if CFG.PredictiveBlock and er then
        local mine = K.getRoot()
        if mine then
            local toMe = (mine.Position - er.Position)
            if toMe.Magnitude > 0.1 then
                local closing = er.AssemblyLinearVelocity:Dot(toMe.Unit)
                reach = reach + math.clamp(closing * 0.25, 0, 10)
            end
        end
    end
    if dist > reach or not facing then return nil end
    local speed = track.Speed > 0 and track.Speed or 1
    local tth = math.max(0, ((CFG.HitMoment or 0.25) - track.TimePosition) / speed)
    local comp = CFG.PingComp and (K.getPing() / 2000) or 0
    return tth, math.max(0, tth - (CFG.PerfectLead or 0.2) - comp)
end

local projCands, projConn, projAdd, ownConn = {}, nil, nil, nil
local function startBlockAt(pressIn)
    if blocking then return end
    local pressAt = tick() + math.max(pressIn, blockCooldownUntil - tick())
    if pendingPressAt and pendingPressAt <= pressAt then return end
    pendingPressAt = pressAt
    blockToken = blockToken + 1
    local tk = blockToken
    task.delay(math.max(0, pressAt - tick()), function()
        if tk ~= blockToken or not CFG.AutoBlock or K.bfBusy then return end
        pendingPressAt = nil
        if tick() < K.blockSuppressUntil then return end
        if not blocking then
            blocking = true
            blockSince = tick()
            K.block(true)
        end
    end)
end

defineFeature("AutoBlock", {
    flag = "AutoBlock",
    onStart = function()
        blockConn = RS.Heartbeat:Connect(function()
            if not blocking then return end
            -- solta junto com o fim do ataque inimigo
            if holdTrack then
                local ok, playing = pcall(function() return holdTrack.IsPlaying end)
                if not ok or not playing then
                    holdTrack = nil
                    blockReleaseAt = math.min(blockReleaseAt, tick() + (CFG.BlockStopLag or 0.05))
                end
            end
            if tick() >= blockReleaseAt or tick() - blockSince > (blockMaxCur or CFG.BlockMaxHold or 1.3) then
                holdTrack = nil
                releaseBlock()
            end
        end)
        -- quando VOCÊ ataca/usa skill/dash, solta o block na hora e dá uma pausa (senão a skill não sai)
        K.setActionHandler("autoblock", function(id)
            if id == "Counter" then return end
            local pause = (id == "M1") and 0.25 or (CFG.OwnActionBlockPause or 0.5)
            K.blockSuppressUntil = tick() + pause
            blockToken = blockToken + 1
            pendingPressAt = nil
            if blocking then holdTrack = nil releaseBlock() end
        end)
        -- projéteis vindos de longe
        projCands = {}
        projAdd = WS.DescendantAdded:Connect(function(o)
            if CFG.ProjectileBlock == false or not o:IsA("BasePart") or o.Anchored then return end
            local m = o:FindFirstAncestorOfClass("Model")
            if m and m:FindFirstChildOfClass("Humanoid") then return end
            if #projCands < 60 then projCands[#projCands + 1] = {part = o, born = tick()} end
        end)
        local acc = 0
        projConn = RS.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc < 0.04 or #projCands == 0 then return end
            acc = 0
            local mine = K.getRoot()
            if not mine then return end
            for i = #projCands, 1, -1 do
                local c = projCands[i]
                local p = c.part
                if not p.Parent or tick() - c.born > 6 then
                    table.remove(projCands, i)
                else
                    local to = mine.Position - p.Position
                    local d = to.Magnitude
                    if d > 3 and d < 140 then
                        local closing = p.AssemblyLinearVelocity:Dot(to.Unit)
                        if closing > 28 then
                            local ttl = d / closing
                            if ttl <= (CFG.PerfectLead or 0.2) + 0.3 and tick() >= K.blockSuppressUntil and not K.bfBusy then
                                local rel = tick() + ttl + (CFG.BlockAfter or 0.3)
                                if rel > blockReleaseAt then blockReleaseAt = rel end
                                blockMaxCur = nil
                                startBlockAt(math.max(0, ttl - (CFG.PerfectLead or 0.2)))
                            end
                        end
                    end
                end
            end
        end)
    end,
    attack = function(plr, track, dist, facing)
        if K.bfBusy or tick() < K.blockSuppressUntil then return end
        local tth, pressIn
        local okLen, len = pcall(function() return track.Length end)
        local isLong = okLen and len >= (CFG.SkillAnimMin or 0.7)
        -- muito perto: qualquer golpe vira "segura enquanto toca" (skills coladas em você, de qualquer lado)
        if not isLong and dist <= (CFG.CloseHoldRange or 9) and okLen and len >= 0.3 then isLong = true end
        if isLong and CFG.SkillBlock ~= false and dist <= (CFG.SkillBlockRange or 60) and (facing or dist < 24) then
            -- golpe longo/habilidade: segura desde cedo e solta quando a animação acaba
            local speed = track.Speed > 0 and track.Speed or 1
            tth = math.max(0.12, (len - track.TimePosition) / speed)
            pressIn = 0.02
            blockMaxCur = CFG.SkillBlockHold or 4
            holdTrack = track
            local releaseAt = tick() + tth + (CFG.BlockStopLag or 0.05)
            if releaseAt > blockReleaseAt or not blocking then blockReleaseAt = releaseAt end
        else
            tth, pressIn = scheduleBlock(track, dist, facing, K.getRoot(plr.Character))
            if not tth and dist <= (CFG.ParryRange + 4) then
                -- golpes curtos/dash do outro lado: block imediato curto
                tth, pressIn = 0.18, 0
            end
            if not tth then return end
            blockMaxCur = nil
            local releaseAt = tick() + tth + (CFG.BlockAfter or 0.3)
            if releaseAt > blockReleaseAt then blockReleaseAt = releaseAt end
        end
        startBlockAt(pressIn)
    end,
    onStop = function()
        if blockConn then blockConn:Disconnect() blockConn = nil end
        if projConn then projConn:Disconnect() projConn = nil end
        if projAdd then projAdd:Disconnect() projAdd = nil end
        projCands = {}
        K.setActionHandler("autoblock", function() end)
        blockToken = blockToken + 1
        pendingPressAt = nil
        holdTrack = nil
        releaseBlock()
        pcall(K.restoreTouchUI)
    end,
})

-- Parry: toque curto de block no momento do golpe
defineFeature("AutoParry", {
    flag = "AutoParry",
    attack = function(plr, track, dist, facing)
        if dist > CFG.ParryRange or not facing or not K.checkCooldown("parry") then return end
        K.addCooldown("parry", 0.5)
        task.delay(CFG.ParryDelay, function()
            if not CFG.AutoParry then return end
            K.block(true)
            task.wait(0.08)
            K.block(false)
        end)
    end,
})

defineFeature("AutoCounter", {
    flag = "AutoCounter",
    attack = function(plr, track, dist, facing)
        if dist > CFG.ParryRange or not facing or not K.checkCooldown("counter") then return end
        K.addCooldown("counter", 1)
        K.counter()
    end,
})

defineFeature("AutoEvade", {
    flag = "AutoEvade",
    attack = function(plr, track, dist, facing)
        if dist > CFG.ParryRange or not facing or not K.checkCooldown("evade") then return end
        K.addCooldown("evade", 0.8)
        K.dash("back")
    end,
})

-- Foge para uma plataforma no alto quando a vida cai e volta quando recupera (ou após 20s)
local escaping = false
local escapePlatform, escapeReturn, escapeStart
K.escaping = false

local function endEscape()
    if escapePlatform then escapePlatform:Destroy() escapePlatform = nil end
    escaping = false
    K.escaping = false
    escapeReturn = nil
end

defineFeature("AutoEscape", {
    flag = "AutoEscape", interval = 0.15,
    step = function()
        local root, hum = myRootHum()
        if not escaping then
            if not root then return end
            local frac = hpFrac(hum)
            if frac < CFG.EscapePct then
                escaping = true
                K.escaping = true
                escapeStart = tick()
                escapeReturn = root.CFrame
                escapePlatform = Instance.new("Part")
                escapePlatform.Name = "KovakEscape"
                escapePlatform.Size = Vector3.new(60, 2, 60)
                escapePlatform.Anchored = true
                escapePlatform.Transparency = 0.6
                escapePlatform.Position = Vector3.new(root.Position.X, root.Position.Y + 2500, root.Position.Z)
                escapePlatform.Parent = WS
                K.safeTeleport(escapePlatform.CFrame * CFrame.new(0, 4, 0))
                K.notify("Auto Escape", "Vida baixa: fugindo para a plataforma.", 3)
            end
            return
        end
        if not root then
            endEscape()
            return
        end
        if hpFrac(hum) >= CFG.EscapeBackPct or tick() - escapeStart > 20 then
            local back = escapeReturn
            endEscape()
            if back then K.safeTeleport(back) end
        end
    end,
    onStop = function()
        if escaping and escapeReturn then K.safeTeleport(escapeReturn) end
        endEscape()
    end,
})

-- ===================== Posicionamento / ofensiva avançada =====================

-- Hitbox: salva {Size, Transparency, CanCollide} e restaura
local hbSaved = {}

local function restoreHitbox(part)
    local s = hbSaved[part]
    if not s then return end
    if part.Parent then
        part.Size = s.Size
        part.Transparency = s.Transparency
        part.CanCollide = s.CanCollide
    end
    hbSaved[part] = nil
end

defineFeature("Hitbox", {
    flag = "Hitbox", interval = 0.1,
    step = function()
        local current = {}
        local size = Vector3.new(CFG.HitboxSize, CFG.HitboxSize, CFG.HitboxSize)
        for _, e in ipairs(K.getEnemiesInRange(CFG.HitboxRange)) do
            local part = e.root
            current[part] = true
            if not hbSaved[part] then
                hbSaved[part] = {Size = part.Size, Transparency = part.Transparency, CanCollide = part.CanCollide}
            end
            part.Size = size
            part.Transparency = CFG.HitboxTransparency
            part.CanCollide = false
        end
        for part in pairs(hbSaved) do
            if not current[part] then restoreHitbox(part) end
        end
    end,
    onStop = function()
        for part in pairs(hbSaved) do restoreHitbox(part) end
    end,
})

local ueBP, ueBG

local function clearUnderEnemy()
    if ueBP then ueBP:Destroy() ueBP = nil end
    if ueBG then ueBG:Destroy() ueBG = nil end
    setCharNoclip(LP.Character, false)
end

defineFeature("UnderEnemy", {
    flag = "UnderEnemy",
    step = function()
        local root = myRootHum()
        if not root then return end
        local e = K.closestEnemy(CFG.UnderEnemyRange)
        if not e then
            clearUnderEnemy()
            return
        end
        if not ueBP or ueBP.Parent ~= root then
            clearUnderEnemy()
            ueBP = Instance.new("BodyPosition")
            ueBP.MaxForce = Vector3.new(1e8, 1e8, 1e8)
            ueBP.P = 30000
            ueBP.D = 1500
            ueBP.Parent = root
            ueBG = Instance.new("BodyGyro")
            ueBG.MaxTorque = Vector3.new(1e8, 1e8, 1e8)
            ueBG.P = 30000
            ueBG.Parent = root
        end
        setCharNoclip(LP.Character, true)
        ueBP.Position = e.root.Position - Vector3.new(0, CFG.UnderEnemyDepth, 0)
        ueBG.CFrame = K.lookAt(root.Position, e.root.Position)
    end,
    onStop = clearUnderEnemy,
})

-- Underground: desce com BodyPosition; void desligado enquanto ativo
local ugBP, ugReturn, ugVoidOff = nil, nil, false

local ugNoclipPrev, ugOcc = nil, nil
local function ugPrepare()
    local mv = K.mods.movement
    ugNoclipPrev = CFG.Noclip and true or false
    if mv and not ugNoclipPrev then mv.toggleNoclip(true) end
    ugOcc = LP.DevCameraOcclusionMode
    pcall(function() LP.DevCameraOcclusionMode = Enum.DevCameraOcclusionMode.Invisicam end)
end
local function ugRestore()
    local mv = K.mods.movement
    if mv and ugNoclipPrev == false then mv.toggleNoclip(false) end
    ugNoclipPrev = nil
    if ugOcc then pcall(function() LP.DevCameraOcclusionMode = ugOcc end) ugOcc = nil end
end

defineFeature("Underground", {
    flag = "Underground",
    onStart = function()
        local root = myRootHum()
        if not root then return end
        ugPrepare()
        ugReturn = root.CFrame
        K.disableVoid()
        ugVoidOff = true
        ugBP = Instance.new("BodyPosition")
        ugBP.MaxForce = Vector3.new(1e8, 1e8, 1e8)
        ugBP.P = 20000
        ugBP.D = 1500
        ugBP.Position = root.Position - Vector3.new(0, CFG.UndergroundDepth, 0)
        ugBP.Parent = root
    end,
    step = function()
        local root = myRootHum()
        if not root or not ugBP or ugBP.Parent ~= root or not ugReturn then return end
        local baseY = ugReturn.Position.Y - CFG.UndergroundDepth
        ugBP.Position = Vector3.new(root.Position.X, baseY, root.Position.Z)
        setCharNoclip(LP.Character, true)
    end,
    onStop = function()
        if ugBP then ugBP:Destroy() ugBP = nil end
        ugRestore()
        setCharNoclip(LP.Character, false)
        local root = K.getRoot()
        if root and ugReturn then
            K.safeTeleport(CFrame.new(root.Position.X, ugReturn.Position.Y + 3, root.Position.Z))
        end
        if ugVoidOff then
            ugVoidOff = false
            K.enableVoid()
        end
        ugReturn = nil
    end,
})

-- Auto Kill: escolhe o alvo (menor vida, ou o mais perto), fica atrás dele e ataca; ao morrer, troca de alvo
local killTarget
local killNext = 0

defineFeature("AutoKill", {
    flag = "AutoKill", interval = 0.1,
    onStart = function() killTarget = nil killNext = 0 end,
    step = function()
        if K.escaping then return end
        local root = myRootHum()
        if not root then return end
        if killTarget and (not killTarget.Parent or not K.isAlive(killTarget.Character)) then killTarget = nil end
        if not killTarget then
            local best
            for _, e in ipairs(K.getEnemiesInRange(CFG.KillRange)) do
                if not hasForceField(e.char) then
                    if CFG.KillLowestHp then
                        if not best or e.hum.Health < best.hum.Health then best = e end
                    elseif not best then
                        best = e
                    end
                end
            end
            killTarget = best and best.player or nil
            if not killTarget then K.setStatus("Auto Kill: sem alvo") return end
        end
        local tRoot = K.getRoot(killTarget.Character)
        local tHum = K.getHum(killTarget.Character)
        if not tRoot or not tHum then killTarget = nil return end
        local dist = (tRoot.Position - root.Position).Magnitude
        if dist > CFG.KillBehind + 2.5 then
            K.safeTeleport(CFrame.lookAt((tRoot.CFrame * CFrame.new(0, 0, CFG.KillBehind)).Position, tRoot.Position))
        else
            faceHorizontal(root, tRoot.Position)
        end
        K.setStatus(string.format("Auto Kill: %s (%d%%)", killTarget.Name, math.floor(hpFrac(tHum) * 100)))
        if tick() >= killNext then
            K.m1()
            killNext = tick() + CFG.ComboGap
        end
    end,
    onStop = function()
        killTarget = nil
        K.setStatus("")
    end,
})

-- Ultimate: tenta usar quando há inimigo perto; o servidor ignora se não estiver pronta
defineFeature("AutoUlt", {
    flag = "AutoUlt", interval = 0.5,
    step = function()
        if not K.checkCooldown("ult") then return end
        if not K.closestEnemy(CFG.AutoUltRange) then return end
        K.addCooldown("ult", 3)
        K.ult()
    end,
})

-- ===================== ESP (nome, vida, distância) =====================
-- Billboard + Highlight por inimigo, só no seu cliente. Vida em gradiente; vermelho forte
-- enquanto o inimigo está atacando.

local espObjs = {}

local function destroyEsp(char)
    local o = espObjs[char]
    if not o then return end
    if o.gui then o.gui:Destroy() end
    if o.hl then o.hl:Destroy() end
    espObjs[char] = nil
end

defineFeature("ESP", {
    flag = "ESP", interval = 0.1,
    attack = function() end, -- mantém o observador de ataques ativo (para o destaque)
    step = function()
        local seen = {}
        for _, e in ipairs(K.getEnemiesInRange(CFG.ESPRange)) do
            local char = e.char
            seen[char] = true
            local o = espObjs[char]
            if not o or not o.gui.Parent then
                destroyEsp(char)
                local gui = Instance.new("BillboardGui")
                gui.Name = "KovakESP"
                gui.Size = UDim2.fromOffset(190, 36)
                gui.StudsOffset = Vector3.new(0, 3.6, 0)
                gui.AlwaysOnTop = true
                gui.Adornee = e.root
                gui.Parent = K.getGuiParent()
                local label = K.createLabel(gui, {
                    Size = UDim2.fromScale(1, 1), TextSize = 13,
                    Font = Enum.Font.GothamBold, TextStrokeTransparency = 0.4,
                })
                local hl = Instance.new("Highlight")
                hl.Name = "KovakESPHighlight"
                hl.FillTransparency = 0.8
                hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                hl.Adornee = char
                hl.Parent = char
                o = {gui = gui, label = label, hl = hl}
                espObjs[char] = o
            end
            local frac = K.clamp(hpFrac(e.hum), 0, 1)
            local attacking = tick() - (lastAttack[e.player] or 0) < 0.6
            local color = attacking and Color3.fromRGB(255, 40, 40)
                or Color3.fromRGB(255, 70, 70):Lerp(Color3.fromRGB(80, 255, 120), frac)
            o.label.Text = string.format("%s  %d%%  %dm", e.player.Name, math.floor(frac * 100), math.floor(e.dist))
            o.label.TextColor3 = color
            o.hl.FillColor = color
            o.hl.OutlineColor = color
        end
        for char in pairs(espObjs) do
            if not seen[char] then destroyEsp(char) end
        end
    end,
    onStop = function()
        for char in pairs(espObjs) do destroyEsp(char) end
    end,
})

-- ===================== Auto Trashcan =====================
-- Loop: acha um alvo com vida abaixo de TrashHpPct, pega uma lixeira (socando-a, como o jogo
-- descreve), teleporta para TrashBehind studs atrás do alvo, joga (M1) e repete até o alvo
-- morrer; depois procura outro alvo.
--
-- NÃO VERIFICADO no jogo: o nome das lixeiras (padrão genérico até você registrar uma),
-- como detectar que você está segurando uma, e a mira do arremesso. Calibre pela aba Trashcan.

local TRASH_WORDS = {"trash", "garbage", "dumpster"}

local function inAnyCharacter(inst)
    local cur = inst
    while cur and cur ~= WS do
        if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then return true end
        cur = cur.Parent
    end
    return false
end

local function matchesTrash(inst)
    local n = inst.Name
    if K.TRASH.name then return n == K.TRASH.name end
    local l = n:lower()
    for _, w in ipairs(TRASH_WORDS) do
        if l:find(w, 1, true) then return true end
    end
    return false
end

local trashCache = {t = -100, list = {}}

local function refreshTrash(force)
    if not force and tick() - trashCache.t < 6 then return trashCache.list end
    local list, counted = {}, {}
    local n = 0
    for _, d in ipairs(WS:GetDescendants()) do
        n = n + 1
        if n % 3000 == 0 then task.wait() end
        if (d:IsA("Model") or d:IsA("BasePart")) and matchesTrash(d) and not inAnyCharacter(d) then
            local skip = false
            local a = d.Parent
            while a and a ~= WS do
                if counted[a] then skip = true break end
                a = a.Parent
            end
            if not skip then
                counted[d] = true
                table.insert(list, d)
            end
        end
    end
    trashCache = {t = tick(), list = list}
    return list
end

local function canPosition(can)
    if can:IsA("Model") then
        local ok, cf = pcall(function() return can:GetPivot() end)
        if ok then return cf.Position end
    elseif can:IsA("BasePart") then
        return can.Position
    end
    return nil
end

function S.findTrashcans(force)
    return refreshTrash(force)
end

function S.trashCount()
    return #refreshTrash(true)
end

-- Objetos perto de você (nome, distância) para você escolher qual é a lixeira
function S.trashCandidates()
    local root = K.getRoot()
    if not root then return {} end
    local params = OverlapParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LP.Character}
    local parts = WS:GetPartBoundsInRadius(root.Position, 16, params)
    local best = {}
    for _, p in ipairs(parts) do
        if p.Size.Magnitude <= 25 and p ~= WS.Terrain and not inAnyCharacter(p) then
            local obj = p
            local m = p:FindFirstAncestorOfClass("Model")
            if m and not Players:GetPlayerFromCharacter(m) and m:GetExtentsSize().Magnitude <= 25 then obj = m end
            local d = (p.Position - root.Position).Magnitude
            local cur = best[obj.Name]
            if not cur or d < cur.dist then best[obj.Name] = {name = obj.Name, dist = d, class = obj.ClassName} end
        end
    end
    local list = {}
    for _, v in pairs(best) do table.insert(list, v) end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

function S.useTrashName(name)
    if type(name) ~= "string" or name == "" then return 0 end
    K.TRASH.name = name
    K.saveConfig()
    return S.trashCount()
end

function S.clearTrashName()
    K.TRASH.name = nil
    K.saveConfig()
    trashCache = {t = -100, list = {}}
end

local function holdingTrash()
    local char = LP.Character
    if not char then return false end
    for _, d in ipairs(char:GetDescendants()) do
        if (d:IsA("Model") or d:IsA("BasePart") or d:IsA("Tool")) and matchesTrash(d) then return true end
    end
    return false
end

local trashRun = 0
local trashTarget
local trashHeld = false
local trashKills = 0
local trashBlacklist = {}
local trashWarned = false

local trashThrows, trashHits, trashTargets, trashStart = 0, 0, 0, os.clock()
function S.getTrashKills() return trashKills end
function S.getTrashStats()
    return {kills = trashKills, throws = trashThrows, hits = trashHits, targets = trashTargets,
        seconds = os.clock() - trashStart, target = trashTarget and trashTarget.Name or nil}
end
function S.resetTrashStats()
    trashKills, trashThrows, trashHits, trashTargets, trashStart = 0, 0, 0, 0, os.clock()
end

local function pickTrashTarget()
    local best, bestFrac
    for _, e in ipairs(K.getEnemiesInRange(nil)) do
        local f = hpFrac(e.hum)
        if not hasForceField(e.char) and (CFG.TrashAny or f < CFG.TrashHpPct) then
            if not bestFrac or f < bestFrac then best, bestFrac = e.player, f end
        end
    end
    return best
end

local function nearestFreeCan(fromPos)
    local best, bestDist
    for _, can in ipairs(refreshTrash(false)) do
        if can.Parent and (trashBlacklist[can] or 0) < tick() then
            local pos = canPosition(can)
            if pos then
                local d = (pos - fromPos).Magnitude
                if not bestDist or d < bestDist then best, bestDist = can, d end
            end
        end
    end
    return best
end

local function trashCycle(token)
    local root = K.getRoot()
    if not K.isAlive(LP.Character) or not root then
        K.setStatus("Trashcan: aguardando respawn")
        task.wait(0.5)
        return
    end
    if K.escaping then task.wait(0.3) return end

    -- 1) alvo
    if trashTarget then
        local ch = trashTarget.Character
        local hm = ch and K.getHum(ch)
        if not trashTarget.Parent then
            trashTarget = nil
        elseif hm and hm.Health <= 0 then
            trashKills = trashKills + 1
            K.notify("Auto Trashcan", "Alvo eliminado (" .. trashKills .. "). Procurando outro...", 3)
            trashTarget = nil
            task.wait(0.8)
            return
        elseif not hm or not K.getRoot(ch) then
            trashTarget = nil
        end
    end
    if not trashTarget then
        trashTarget = pickTrashTarget()
        if trashTarget then trashTargets = trashTargets + 1 end
        if not trashTarget then
            K.setStatus(string.format("Trashcan: ninguém abaixo de %d%% de vida", math.floor(CFG.TrashHpPct * 100)))
            task.wait(0.4)
            return
        end
    end
    local tChar = trashTarget.Character
    local tRoot, tHum = K.getRoot(tChar), K.getHum(tChar)
    if not tRoot or not tHum then trashTarget = nil return end

    -- 2) pegar uma lixeira
    if not (trashHeld or holdingTrash()) then
        local can = nearestFreeCan(root.Position)
        if not can then
            K.setStatus("Trashcan: nenhuma lixeira encontrada (registre uma na aba Trashcan)")
            if not trashWarned then
                trashWarned = true
                K.notify("Auto Trashcan", "Nenhuma lixeira encontrada. Fique perto de uma e registre na aba Trashcan.", 7)
            end
            task.wait(1)
            return
        end
        local cpos = canPosition(can)
        local stand = cpos + Vector3.new(2.5, 1.5, 0)
        K.setStatus(string.format("Trashcan: pegando lixeira (alvo %s %d%%)", trashTarget.Name, math.floor(hpFrac(tHum) * 100)))
        K.safeTeleport(CFrame.lookAt(stand, Vector3.new(cpos.X, stand.Y, cpos.Z)))
        task.wait(0.12)
        local got = false
        for i = 1, 4 do
            if token ~= trashRun or not CFG.AutoTrash then return end
            K.m1()
            task.wait(CFG.TrashPunchGap)
            local gone = (not can.Parent) or (canPosition(can) and (canPosition(can) - cpos).Magnitude > 6)
            if holdingTrash() or gone or (CFG.TrashAssumeHold and i >= 2) then
                got = true
                break
            end
        end
        if got then
            trashHeld = true
            trashBlacklist[can] = tick() + 30
        else
            trashBlacklist[can] = tick() + 15
            K.setStatus("Trashcan: não consegui confirmar que peguei; tentando outra")
        end
        return
    end

    -- 3) teleportar atrás do alvo, mirar com antecipação (lead) e jogar
    K.setStatus(string.format("Trashcan: jogando em %s (%d%%) | kills %d", trashTarget.Name, math.floor(hpFrac(tHum) * 100), trashKills))
    local cam = WS.CurrentCamera
    local hpBefore = hpFrac(tHum)
    local t0 = os.clock()
    local fired = false
    -- O servidor só vê a sua posição/direção nova depois do ping: espera esse tempo antes de jogar
    -- (senão a lixeira sai da posição antiga e passa direto pelo alvo) e mira com antecipação do ping.
    local ping = math.clamp(K.getPing() / 1000, 0.02, 0.5)
    local settle = math.max(CFG.TrashSettle or 0.14, ping * 1.4 + 0.08)
    local total = settle + 0.25 + ping
    while os.clock() - t0 < total do
        if token ~= trashRun or not CFG.AutoTrash then K.aimOverride = nil return end
        local r = K.getRoot()
        tRoot = K.getRoot(tChar)
        if not r or not tRoot or tHum.Health <= 0 then break end
        local vel = tRoot.AssemblyLinearVelocity
        local lead = (CFG.TrashLead or 0.12) + ping
        local center = tRoot.Position + Vector3.new(0, 0.5, 0)
        local aimPos = center + Vector3.new(vel.X, 0, vel.Z) * lead
        local look = tRoot.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
        local behindPos = tRoot.Position - flat.Unit * math.max(CFG.TrashBehind, 3)
        r.CFrame = CFrame.lookAt(behindPos, Vector3.new(aimPos.X, behindPos.Y, aimPos.Z))
        r.AssemblyLinearVelocity = Vector3.zero
        if cam then cam.CFrame = CFrame.lookAt(cam.CFrame.Position, aimPos) end
        K.aimOverride = aimPos
        if not fired and os.clock() - t0 >= settle then
            fired = true
            K.m1()
            trashThrows = trashThrows + 1
            trashHeld = false
        end
        task.wait()
    end
    K.aimOverride = nil
    task.wait(CFG.TrashThrowGap)
    local hm2 = K.getHum(tChar)
    if hm2 and hpFrac(hm2) < hpBefore - 0.001 then trashHits = trashHits + 1 end
end

defineFeature("AutoTrash", {
    flag = "AutoTrash",
    onStart = function()
        trashRun = trashRun + 1
        local token = trashRun
        trashTarget, trashHeld, trashWarned = nil, false, false
        trashStart = trashStart or os.clock()
        task.spawn(function()
            while CFG.AutoTrash and token == trashRun do
                local ok, err = pcall(trashCycle, token)
                if not ok then
                    K.debugPrint("trash", err)
                    task.wait(0.5)
                end
                task.wait(0.03)
            end
        end)
    end,
    onStop = function()
        trashRun = trashRun + 1
        trashTarget, trashHeld = nil, false
        K.setStatus("")
    end,
})

-- ===================== Parar tudo =====================

-- ===================== Utilidades de combate (todas as classes) =====================

-- Anti-Stun (leve): só tira PlatformStand e sai de Ragdoll/FallingDown. Não mexe na velocidade.
defineFeature("AntiStun", {
    flag = "AntiStun",
    interval = 0.1,
    step = function()
        local h = K.getHum()
        if not h or h.Health <= 0 then return end
        if h.PlatformStand then h.PlatformStand = false end
        local st = h:GetState()
        if st == Enum.HumanoidStateType.Ragdoll or st == Enum.HumanoidStateType.FallingDown then
            h:ChangeState(Enum.HumanoidStateType.Running)
        end
    end,
})

-- Orbit Strafe (FREE): gira em volta do inimigo mais próximo olhando para ele (circle strafe)
local strafeAngle = 0
defineFeature("OrbitStrafe", {
    flag = "OrbitStrafe",
    step = function(dt)
        local root = K.getRoot()
        local e = root and K.closestEnemy(CFG.StrafeRange or 40)
        if not root or not e then return end
        strafeAngle = strafeAngle + dt * (CFG.StrafeSpeed or 2.5)
        local c = e.root.Position
        local r = CFG.StrafeRadius or 7
        local pos = Vector3.new(c.X + math.cos(strafeAngle) * r, root.Position.Y, c.Z + math.sin(strafeAngle) * r)
        root.CFrame = CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z))
        root.AssemblyLinearVelocity = Vector3.zero
    end,
})

-- TP Behind (FREE): teleporta para trás do inimigo mais próximo a cada TPBehindGap segundos
defineFeature("TPBehind", {
    flag = "TPBehind",
    interval = 0.1,
    step = function()
        local root = K.getRoot()
        local e = root and K.closestEnemy(CFG.TPBehindRange or 60)
        if not root or not e then return end
        local look = e.root.CFrame.LookVector
        local pos = e.root.Position - Vector3.new(look.X, 0, look.Z).Unit * (CFG.TPBehindDist or 3)
        pos = Vector3.new(pos.X, e.root.Position.Y, pos.Z)
        root.CFrame = CFrame.lookAt(pos, Vector3.new(e.root.Position.X, pos.Y, e.root.Position.Z))
        root.AssemblyLinearVelocity = Vector3.zero
        task.wait(CFG.TPBehindGap or 1.2)
    end,
})

-- Magnet (VIP+): fica colado atrás do inimigo e acompanha cada movimento dele
defineFeature("Magnet", {
    flag = "Magnet",
    step = function()
        local root = K.getRoot()
        local e = root and K.closestEnemy(CFG.MagnetRange or 80)
        if not root or not e then return end
        local look = e.root.CFrame.LookVector
        local pos = e.root.Position - Vector3.new(look.X, 0, look.Z).Unit * (CFG.MagnetDist or 3.5)
        pos = Vector3.new(pos.X, e.root.Position.Y, pos.Z)
        root.CFrame = CFrame.lookAt(pos, Vector3.new(e.root.Position.X, pos.Y, e.root.Position.Z))
        root.AssemblyLinearVelocity = Vector3.zero
    end,
})

-- Top Lay (PREMIUM+): fica em cima do inimigo, DEITADO de bruços, com o rosto virado para a cabeça dele
defineFeature("TopLay", {
    flag = "TopLay",
    onStart = function() K.disableVoid() end,
    onStop = function() K.enableVoid() end,
    step = function()
        local root = K.getRoot()
        local e = root and K.closestEnemy(CFG.TopRange or 80)
        if not root or not e then return end
        local head = e.char:FindFirstChild("Head")
        local hp = head and head.Position or (e.root.Position + Vector3.new(0, 1.5, 0))
        local above = hp + Vector3.new(0, CFG.TopHeight or 3.2, 0)
        -- corpo horizontal, rosto olhando para baixo (para a cabeça do alvo)
        local yaw = CFrame.lookAt(above, Vector3.new(hp.X, above.Y, hp.Z) + Vector3.new(0.001, 0, 0))
        root.CFrame = yaw * CFrame.Angles(-math.pi / 2, 0, 0)
        root.AssemblyLinearVelocity = Vector3.zero
    end,
})

-- ===================== Black Flash / Ragdoll Cancel / Skills / Farm =====================

-- Auto Black Flash. Mecânica (guias da comunidade, não verificada por mim no jogo):
-- 1) parry (perfect block) num M1 inimigo; 2) seu PRÓXIMO M1 vira Critical Hit e abre 4s;
-- 3) outro M1 dentro dessa janela vira Black Flash (6x de dano), se você não estiver ragdolled.
local bfLast = 0
defineFeature("AutoBlackFlash", {
    flag = "AutoBlackFlash",
    onStart = function()
        K.setActionHandler("blackflash", function(id)
            K.blockSuppressUntil = math.max(K.blockSuppressUntil or 0, tick() + ((id == "M1") and 0.6 or 0.9))
        end)
    end,
    attack = function(plr, track, dist, facing)
        if K.bfBusy or tick() - bfLast < (CFG.BFCooldown or 4) then return end
        -- não interfere enquanto VOCÊ está atacando/em combo
        if tick() < K.blockSuppressUntil or (K.actionBusy and K.actionBusy()) then return end
        local okLen, len = pcall(function() return track.Length end)
        if okLen and len >= (CFG.SkillAnimMin or 0.7) then return end -- só M1 curto
        local er = K.getRoot(plr.Character)
        local tth, pressIn = scheduleBlock(track, dist, facing, er)
        if not tth and dist <= 10 then tth, pressIn = 0.2, 0 end
        if not tth or not er then return end
        K.bfBusy = true
        bfLast = tick()
        K.setStatus("Black Flash: perfect block em " .. plr.Name)
        task.spawn(function()
            local ok, err = pcall(function()
                task.wait(pressIn)
                if not CFG.AutoBlackFlash or tick() < K.blockSuppressUntil then return end
                K.block(true)
                task.wait((tth - pressIn) + (CFG.BFAfterHit or 0.12))
                K.block(false)
                local mine = K.getRoot()
                local h = K.getHum()
                if not mine or not h or h.Health <= 0 then return end
                for _ = 1, 2 do
                    mine = K.getRoot()
                    er = K.getRoot(plr.Character)
                    if not mine or not er or not CFG.AutoBlackFlash then return end
                    -- sem teleporte: só vira para o inimigo se ele estiver ao alcance
                    if (mine.Position - er.Position).Magnitude > 9 then return end
                    faceHorizontal(mine, er.Position)
                    K.m1()
                    task.wait(CFG.BFGap or 0.3)
                end
            end)
            if not ok then K.log("blackflash: " .. tostring(err)) end
            K.bfBusy = false
            K.setStatus("")
        end)
    end,
    onStop = function()
        K.setActionHandler("blackflash", function() end)
        if K.bfBusy then K.block(false) end
        K.bfBusy = false
    end,
})

-- Auto Ragdoll Cancel: dash ~0.1s antes de tocar o chão enquanto está ragdolled/lançado.
local rcLast = 0
defineFeature("AutoRagdollCancel", {
    flag = "AutoRagdollCancel",
    step = function()
        local root, h = K.getRoot(), K.getHum()
        if not root or not h or h.Health <= 0 or tick() - rcLast < 1.2 then return end
        local st = h:GetState()
        local down = h.PlatformStand or st == Enum.HumanoidStateType.Ragdoll
            or st == Enum.HumanoidStateType.FallingDown or st == Enum.HumanoidStateType.Physics
        if not down then return end
        local vy = root.AssemblyLinearVelocity.Y
        if vy > -8 then return end
        local params = RaycastParams.new()
        params.FilterDescendantsInstances = {LP.Character}
        params.FilterType = Enum.RaycastFilterType.Exclude
        local hit = WS:Raycast(root.Position, Vector3.new(0, -60, 0), params)
        if not hit then return end
        local t = (root.Position.Y - hit.Position.Y - 2.5) / -vy
        if t <= (CFG.RagdollLead or 0.12) then
            rcLast = tick()
            K.dash("fwd")
        end
    end,
})

-- Auto Skills: usa os golpes gravados (Calibração) no inimigo mais próximo, em rodízio.
local skillCd = {0, 0, 0, 0}
local skillIdx = 0
local function fireNextSkill(range)
    local root = K.getRoot()
    local e = root and K.closestEnemy(range)
    if not root or not e then return false end
    for _ = 1, 4 do
        skillIdx = skillIdx % 4 + 1
        if CFG["AutoSkill" .. skillIdx] and K.hasSlot("Skill" .. skillIdx) and tick() >= skillCd[skillIdx] then
            faceHorizontal(root, e.root.Position)
            K.skill(skillIdx)
            skillCd[skillIdx] = tick() + (CFG.SkillGap or 3)
            return true
        end
    end
    return false
end

defineFeature("AutoSkills", {
    flag = "AutoSkills",
    interval = 0.25,
    step = function()
        if K.escaping then return end
        fireNextSkill(CFG.SkillRange or 25)
    end,
})

-- Auto Farm (kill farm): pega o alvo (jogador e/ou dummy), vai atrás dele, bate sem parar,
-- usa os golpes gravados e troca de alvo quando ele morre. Estatísticas no Modo Farm.
local farmTarget, farmLastHp
local farmKills, farmSwings, farmHits, farmTargets, farmStart = 0, 0, 0, 0, os.clock()
local farmNextM1 = 0
local farmNextSkill = 0

function S.getFarmStats()
    return {kills = farmKills, throws = farmSwings, hits = farmHits, targets = farmTargets,
        seconds = os.clock() - farmStart, target = farmTarget and farmTarget.player.Name or nil}
end
function S.resetFarmStats()
    farmKills, farmSwings, farmHits, farmTargets, farmStart = 0, 0, 0, 0, os.clock()
end

local function pickFarmTarget()
    local best, bestScore
    for _, e in ipairs(K.getEnemiesInRange(CFG.FarmRange or 400)) do
        local ok = (e.dummy and CFG.FarmDummies) or ((not e.dummy) and CFG.FarmPlayers)
        if ok and e.hum and e.hum.Health > 0 and not e.char:FindFirstChildOfClass("ForceField") then
            local score = e.dist
            if CFG.FarmLowest and e.hum.MaxHealth > 0 then
                score = (e.hum.Health / e.hum.MaxHealth) * 1000 + e.dist * 0.01
            end
            if not bestScore or score < bestScore then best, bestScore = e, score end
        end
    end
    return best
end

defineFeature("AutoFarm", {
    flag = "AutoFarm",
    onStart = function()
        farmTarget, farmLastHp = nil, nil
    end,
    step = function()
        if K.escaping then return end
        local root = K.getRoot()
        if not root or not K.isAlive(LP.Character) then return end
        if farmTarget then
            local hm = farmTarget.hum
            if not farmTarget.char.Parent or not hm or hm.Health <= 0 then
                if hm and hm.Health <= 0 then farmKills = farmKills + 1 end
                farmTarget = nil
            end
        end
        if not farmTarget then
            farmTarget = pickFarmTarget()
            if not farmTarget then K.setStatus("Farm: sem alvo") return end
            farmTargets = farmTargets + 1
            farmLastHp = farmTarget.hum.Health
        end
        local troot = K.getRoot(farmTarget.char)
        if not troot then farmTarget = nil return end
        local look = troot.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
        local pos = troot.Position - flat.Unit * (CFG.FarmBehind or 3)
        root.CFrame = CFrame.lookAt(pos, Vector3.new(troot.Position.X, pos.Y, troot.Position.Z))
        root.AssemblyLinearVelocity = Vector3.zero
        K.setStatus(string.format("Farm: %s (%d%%) | kills %d", farmTarget.player.Name,
            math.floor(100 * farmTarget.hum.Health / math.max(farmTarget.hum.MaxHealth, 1)), farmKills))
        local hp = farmTarget.hum.Health
        if farmLastHp and hp < farmLastHp - 0.01 then farmHits = farmHits + 1 end
        farmLastHp = hp
        if tick() >= farmNextM1 then
            farmNextM1 = tick() + (CFG.FarmGap or 0.24)
            K.m1()
            farmSwings = farmSwings + 1
        end
        if CFG.FarmSkills and tick() >= farmNextSkill then
            farmNextSkill = tick() + 0.6
            fireNextSkill(30)
        end
    end,
    onStop = function()
        farmTarget = nil
        K.setStatus("")
    end,
})

-- ===================== Void Trap =====================
-- Golpes que prendem/puxam o inimigo: ao lançar o golpe, você vai para perto do void
-- (FallenPartsDestroyHeight + margem) e SEGUE escrevendo sua posição lá (sem anchored), então
-- o inimigo preso a você é arrastado junto. Quando ele é solto (se afasta ou cai abaixo de você)
-- ou o tempo máximo acaba, você volta ao ponto original e ele continua caindo.
-- Gatilhos: (1) personagem detectado + golpe que prende; (2) Golpe N gravado marcado manualmente.
-- AS LISTAS ABAIXO SÃO SUPOSIÇÕES de nomes/slots (não verificadas no jogo).

local CHAR_PROFILES = {
    garou = {label = "Garou", slots = {2, 3},
        kw = {"flowing water", "whirlwind", "hunter's grasp", "hunters grasp", "prey's peril", "raging fist", "angry bomb", "water stream"},
        grab = {"whirlwind", "grasp", "raging"}},
    atomic = {label = "Atomic Samurai", slots = {2},
        kw = {"atomic slash", "sunrise slash", "fencing stance", "focus slash", "atmos", "quick slice", "sun blade"},
        grab = {"atomic slash", "atmos"}},
    tatsumaki = {label = "Tatsumaki", slots = {1, 2, 4},
        kw = {"psychic crush", "telekinesis", "psychic storm", "gravity core"},
        grab = {"crush", "telekinesis", "gravity"}},
}
S.CHAR_PROFILES = CHAR_PROFILES

local function toolNames()
    local out = {}
    for _, holder in ipairs({LP:FindFirstChildOfClass("Backpack"), LP.Character}) do
        if holder then
            for _, t in ipairs(holder:GetChildren()) do
                if t:IsA("Tool") then table.insert(out, {tool = t, name = t.Name:lower()}) end
            end
        end
    end
    return out
end

function S.detectCharacter()
    local names = toolNames()
    local best, bestScore
    for id, p in pairs(CHAR_PROFILES) do
        local score = 0
        for _, e in ipairs(names) do
            for _, k in ipairs(p.kw) do
                if e.name:find(k, 1, true) then score = score + 1 break end
            end
        end
        if score > 0 and (not bestScore or score > bestScore) then best, bestScore = id, score end
    end
    return best, best and CHAR_PROFILES[best].label or nil
end

local function activeProfile()
    local id = CFG.VoidChar
    if not id or id == "auto" then id = S.detectCharacter() end
    return id and CHAR_PROFILES[id], id
end

local vtBusy = false
local vtHandlers = {}
local vtLast = 0

function S.voidTrapNow()
    if vtBusy then return false end
    local root = K.getRoot()
    local hum = K.getHum()
    if not root or not hum or hum.Health <= 0 then return false end
    vtBusy = true
    K.voidTrapActive = true
    local origin = root.CFrame
    local victimInfo = K.closestEnemy(40)
    local victim = victimInfo and victimInfo.root
    local y = WS.FallenPartsDestroyHeight + (CFG.VoidMargin or 25)
    K.setStatus("Void Trap: indo para o void" .. (victimInfo and (" com " .. victimInfo.player.Name) or ""))
    task.spawn(function()
        local ok, err = pcall(function()
            local vpos = Vector3.new(origin.X, y, origin.Z)
            local rot = origin - origin.Position
            local t0 = os.clock()
            local grabbed = false
            local maxHold = CFG.VoidHold or 4
            local graceUntil = t0 + (CFG.VoidGrab or 1.2)
            while os.clock() - t0 < maxHold and vtBusy do
                local r = K.getRoot()
                local h = K.getHum()
                if not r or not h or h.Health <= 0 then break end
                r.CFrame = CFrame.new(vpos) * rot
                r.AssemblyLinearVelocity = Vector3.zero
                if victim and victim.Parent then
                    local d = (victim.Position - r.Position).Magnitude
                    if d < 20 then grabbed = true end
                    if grabbed and (d > 28 or victim.Position.Y < r.Position.Y - 8) then break end
                    if not grabbed and os.clock() > graceUntil then break end
                else
                    if os.clock() > graceUntil then break end
                end
                task.wait()
            end
            task.wait(CFG.VoidReturnDelay or 0.1)
            local r = K.getRoot()
            if r then
                r.AssemblyLinearVelocity = Vector3.zero
                r.CFrame = origin
            end
        end)
        if not ok then K.log("voidTrap: " .. tostring(err)) end
        vtBusy = false
        K.voidTrapActive = false
        K.setStatus("")
    end)
    return true
end

local function triggerVoid(why)
    if not CFG.VoidTrap or vtBusy or tick() - vtLast < 1.2 then return end
    vtLast = tick()
    task.delay(CFG.VoidDelay or 0.35, function()
        if CFG.VoidTrap then S.voidTrapNow() end
    end)
    K.debugPrint("voidTrap", why)
end

local function slotIsGrab(n)
    local p = activeProfile()
    if p then
        for _, s in ipairs(p.slots) do
            if s == n then return true end
        end
    end
    return CFG["VoidSkill" .. tostring(n)] == true
end

local function toolIsGrab(name)
    name = name:lower()
    local p = activeProfile()
    if p then
        for _, k in ipairs(p.grab) do
            if name:find(k, 1, true) then return true end
        end
    end
    return false
end

local keyMap = {[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4}

function S.startVoidTrap()
    S.stopVoidTrap()
    CFG.VoidTrap = true
    -- 1) golpes gravados na Calibração (funciona no celular, precisa de hookmetamethod)
    K.watchSkills(true)
    local h1 = function(id, n)
        if slotIsGrab(n) then triggerVoid("skill " .. n) end
    end
    K.on("SKILL_USED", h1)
    table.insert(vtHandlers, function() K.off("SKILL_USED", h1) end)
    -- 2) tools da hotbar: Activated/Equipped em tools cujo nome indica golpe que prende
    local toolConns = {}
    local function hookTool(t)
        if not t:IsA("Tool") or toolConns[t] then return end
        local c1 = t.Activated:Connect(function() if toolIsGrab(t.Name) then triggerVoid("tool " .. t.Name) end end)
        local c2 = t.Equipped:Connect(function() if toolIsGrab(t.Name) then triggerVoid("equip " .. t.Name) end end)
        toolConns[t] = {c1, c2}
    end
    local function hookHolder(holder)
        if not holder then return end
        for _, t in ipairs(holder:GetChildren()) do hookTool(t) end
        local c = holder.ChildAdded:Connect(hookTool)
        table.insert(vtHandlers, function() c:Disconnect() end)
    end
    hookHolder(LP:FindFirstChildOfClass("Backpack"))
    hookHolder(LP.Character)
    local cc = LP.CharacterAdded:Connect(function(ch) task.wait(1) hookHolder(ch) hookHolder(LP:FindFirstChildOfClass("Backpack")) end)
    table.insert(vtHandlers, function() cc:Disconnect() end)
    table.insert(vtHandlers, function()
        for _, list in pairs(toolConns) do for _, c in ipairs(list) do c:Disconnect() end end
    end)
    -- 3) teclas 1-4 (PC)
    local ic = UIS.InputBegan:Connect(function(input)
        local n = keyMap[input.KeyCode]
        if n and slotIsGrab(n) then triggerVoid("tecla " .. n) end
    end)
    table.insert(vtHandlers, function() ic:Disconnect() end)
    local p, id = activeProfile()
    K.notify("Void Trap", p and ("Personagem: " .. p.label .. " — dispara nos golpes " .. table.concat(p.slots, ", ") .. ".")
        or "Personagem não identificado: marque os golpes manualmente ou escolha o personagem.", 6)
end

function S.stopVoidTrap()
    CFG.VoidTrap = false
    vtBusy = false
    for _, f in ipairs(vtHandlers) do pcall(f) end
    vtHandlers = {}
end

function S.stopAll()
    S.stopVoidTrap()
    for _, f in pairs(features) do
        CFG[f.flag] = false
        pcall(f.stop)
    end
    K.holdM1(false)
    K.suppressM1Until = 0
    K.setStatus("")
end

S.registerAttackCb = registerAttackCb
S.unregisterAttackCb = unregisterAttackCb

return S
