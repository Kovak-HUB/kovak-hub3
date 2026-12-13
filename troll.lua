-- Kovak HUB v19 - troll
-- Só ações que afetam o outro jogador de verdade. Removidos os efeitos locais (explodir,
-- bring, freeze, rainbow, spinbot, jumpscare, lixeira local): só você via, não agregavam.
-- Toda ação exige canTroll(target): sua classe real ESTRITAMENTE maior que a classe detectada
-- do alvo (K.DETECTED_TIERS[target.Name], senão FREE).
--
-- Fling/orbit/sentar usam o SEU personagem; o efeito no alvo depende da física do jogo
-- (não confirmado). O Auto Trashcan fica no módulo de combate.

local K = shared.Kovak
local S = {}
K.mods.troll = S

local RS = K.Services.RunService
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP

local function noPerm(action)
    K.notify("Troll", "Sem permissão para " .. action .. ": o alvo tem classe igual ou superior.", 4)
    return false
end

function S.canTroll(target)
    if typeof(target) ~= "Instance" then return false end
    local myTier = K.KEY_CLASS or "FREE"
    local targetTier = K.DETECTED_TIERS[target.Name] or "FREE" -- .Name, nunca o objeto
    local myLevel = K.ClassOrder[myTier] or 0
    local targetLevel = K.ClassOrder[targetTier] or 0
    return myLevel > targetLevel -- ESTRITO
end

function S.getTrollablePlayers()
    local out = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and S.canTroll(plr) then
            table.insert(out, plr)
        end
    end
    return out
end

local function targetRoot(target)
    return target and K.getRoot(target.Character)
end

local active = true -- false interrompe qualquer loop em andamento
local cleanups = {}
local loopFlingTarget

local function track(key, fn)
    if cleanups[key] then pcall(cleanups[key]) end
    cleanups[key] = fn
end

local function untrack(key)
    if cleanups[key] then
        local fn = cleanups[key]
        cleanups[key] = nil
        pcall(fn)
    end
end

-- ===================== Fling =====================
-- mode "side": empurra na direção do olhar do alvo; "up": lança para cima.
-- Bloqueia até terminar; chame dentro de task.spawn.

local function flingOnce(target, mode, duration)
    local mine, tr = K.getRoot(), targetRoot(target)
    if not mine or not tr then return false end
    local home = mine.CFrame
    local power = CFG.FlingPower
    local parts = {}
    for _, p in ipairs(LP.Character:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then
            parts[p] = true
            p.CanCollide = false
        end
    end
    K.disableVoid()
    local t0 = tick()
    local conn = RS.Heartbeat:Connect(function()
        local r, t = K.getRoot(), targetRoot(target)
        if not r or not t then return end
        r.CFrame = t.CFrame
        r.AssemblyAngularVelocity = Vector3.new(0, power, 0)
        if mode == "up" then
            r.AssemblyLinearVelocity = Vector3.new(0, power, 0)
        else
            r.AssemblyLinearVelocity = t.CFrame.LookVector * power
        end
    end)
    track("fling", function()
        conn:Disconnect()
    end)
    while active and cleanups["fling"] and tick() - t0 < duration and K.isAlive(target.Character) do
        task.wait(0.05)
    end
    untrack("fling")
    for p in pairs(parts) do
        if p.Parent then p.CanCollide = true end
    end
    local r = K.getRoot()
    if r then
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
        r.CFrame = home
    end
    K.enableVoid()
    return true
end

function S.flingPlayer(target)
    if not S.canTroll(target) then return noPerm("fling") end
    task.spawn(flingOnce, target, "side", 1.4)
    return true
end

function S.flingUp(target)
    if not S.canTroll(target) then return noPerm("lançar para cima") end
    task.spawn(flingOnce, target, "up", 1.4)
    return true
end

-- Repete o fling no alvo até você parar, ele morrer, sair ou deixar de ser permitido
function S.loopFling(target, on)
    if not on then
        loopFlingTarget = nil
        return true
    end
    if not S.canTroll(target) then return noPerm("loop fling") end
    loopFlingTarget = target
    task.spawn(function()
        while active and loopFlingTarget == target and target.Parent
            and K.isAlive(target.Character) and S.canTroll(target) do
            flingOnce(target, "side", 1.2)
            task.wait(0.4)
        end
        if loopFlingTarget == target then loopFlingTarget = nil end
    end)
    return true
end

function S.flingAll()
    local list = S.getTrollablePlayers()
    if #list == 0 then
        K.notify("Troll", "Nenhum alvo permitido no servidor.", 4)
        return false
    end
    task.spawn(function()
        for _, plr in ipairs(list) do
            if not active then break end
            if plr.Parent and K.isAlive(plr.Character) and S.canTroll(plr) then
                K.setStatus("Fling All: " .. plr.Name)
                flingOnce(plr, "side", 1.2)
                task.wait(0.3)
            end
        end
        K.setStatus("")
    end)
    return true
end

-- ===================== Orbitar / sentar =====================

function S.orbitPlayer(target, on)
    if on == false then untrack("orbit") return true end
    if not S.canTroll(target) then return noPerm("orbit") end
    local angle = 0
    local conn = RS.Heartbeat:Connect(function(dt)
        local mine, tr = K.getRoot(), targetRoot(target)
        if not mine or not tr then untrack("orbit") return end
        angle = angle + dt * CFG.OrbitSpeed
        local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * CFG.OrbitRadius
        mine.CFrame = K.lookAt(tr.Position + offset, tr.Position)
        mine.AssemblyLinearVelocity = Vector3.zero
    end)
    track("orbit", function() conn:Disconnect() end)
    return true
end

function S.sitOnHead(target, on)
    if on == false then untrack("sit") return true end
    if not S.canTroll(target) then return noPerm("sentar na cabeça") end
    local head = target.Character and target.Character:FindFirstChild("Head")
    local mine = K.getRoot()
    if not head or not mine then return false end
    K.safeTeleport(head.CFrame * CFrame.new(0, 2, 0))
    local weld = Instance.new("Weld")
    weld.Part0 = head
    weld.Part1 = mine
    weld.C0 = CFrame.new(0, 2, 0)
    weld.Parent = head
    track("sit", function() weld:Destroy() end)
    return true
end

function S.stopAll()
    active = false
    loopFlingTarget = nil
    for key in pairs(cleanups) do untrack(key) end
    task.defer(function() active = true end)
end

return S
