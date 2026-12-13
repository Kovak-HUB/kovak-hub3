-- Kovak HUB v19 - techs
-- Techs são sequências de remotes GRAVADAS por você: toque em Gravar, faça a tech no jogo
-- dentro do tempo, e o hub guarda exatamente o que o jogo enviou (com os intervalos).
-- Executar reproduz a sequência. Nada aqui inventa a sequência de uma tech.
-- Limite: o que não passa pelo remote "Communicate" (segurar tecla de direção, mira de
-- câmera) não é gravado.

local K = shared.Kovak
local S = {}
K.mods.techs = S

local CFG = K.CFG
local RS = K.Services.RunService
local WS = K.Services.Workspace

S.PRESETS = {
    "Oreo", "King", "Supa", "Twisted", "Uppercut", "Kiba", "Humbled",
    "InstantLee", "InstantLethal", "TrueM1Reset", "LoopDash", "Micro",
    "Backdash", "ShiftLockLoop", "Custom1", "Custom2", "Custom3", "Custom4",
}

local RECORD_SECONDS = 8
local running = false
local autoHandler

local function slotId(name)
    return "tech:" .. name
end

function S.has(name)
    return K.hasSlot(slotId(name))
end

function S.status(name)
    local s = K.Slots[slotId(name)]
    if not s or #s.calls == 0 then return "❌ não gravada" end
    local total = 0
    for _, c in ipairs(s.calls) do total = total + (c.dt or 0) end
    local txt = string.format("✅ %d chamada(s), %.2fs", #s.calls, total)
    if s.partial then txt = txt .. " (parcial)" end
    return txt
end

function S.record(name)
    return K.recordSlot(slotId(name), "Tech " .. name, "Faça a tech inteira, do começo ao fim", RECORD_SECONDS)
end

function S.clear(name)
    K.clearSlot(slotId(name))
end

function S.play(name)
    if running then return false end
    local s = K.Slots[slotId(name)]
    if not s or #s.calls == 0 then
        K.notify("Techs", name .. ": grave primeiro (botão Gravar).", 5)
        return false
    end
    running = true
    K.seqCancel = false
    task.spawn(function()
        if s.cam then K.playCam(s.cam, CFG.TechDelayMul) end
        local ok, err = pcall(K.replay, s.calls, 1, #s.calls, true)
        if not ok then K.log("tech " .. name .. ": " .. tostring(err)) end
        running = false
    end)
    return true
end

function S.cancel()
    K.seqCancel = true
end

function S.isRunning()
    return running
end

-- Auto-tech: quando você faz um uppercut (animação aprendida na aba Calibração),
-- executa a tech escolhida depois de OreoStart segundos.
function S.startAutoUppercutTech(techName)
    S.stopAutoUppercutTech()
    techName = techName or "Oreo"
    if K.countSet(K.UPPERCUT_ANIMS) == 0 then
        K.notify("Techs", "Aprenda a animação do uppercut na aba Calibração, senão a auto-tech nunca dispara.", 7)
    end
    autoHandler = function()
        K.techWait(CFG.OreoStart)
        S.play(techName)
    end
    K.on("UPPERCUT", autoHandler)
end

function S.stopAutoUppercutTech()
    if autoHandler then
        K.off("UPPERCUT", autoHandler)
        autoHandler = nil
    end
end

-- Supa Tech automática: ao detectar o SEU uppercut (animação aprendida na Calibração),
-- dá dash para o inimigo mais próximo e te mantém colado nele por SupaTime segundos
-- (o dash gravado em "Dash" é repetido a cada SupaGap).
local supaHandler
local supaBusy = false

function S.startSupaTech()
    S.stopSupaTech()
    if K.countSet(K.UPPERCUT_ANIMS) == 0 then
        K.notify("Techs", "Aprenda seu uppercut na aba Calibração, senão a Supa Tech nunca dispara.", 7)
    end
    if not K.hasSlot("Dash") then K.needSlot("Dash") end
    supaHandler = function()
        if supaBusy then return end
        supaBusy = true
        task.spawn(function()
            task.wait(CFG.SupaDelay or 0.2) -- espera o uppercut ACERTAR antes do dash
            local t0 = os.clock()
            local lastDash = 0
            while supaBusy and os.clock() - t0 < (CFG.SupaTime or 0.8) do
                local root = K.getRoot()
                local e = K.closestEnemy(CFG.SupaRange or 25)
                if not root or not e then break end
                local flat = Vector3.new(e.root.Position.X, root.Position.Y, e.root.Position.Z)
                if (flat - root.Position).Magnitude > (CFG.SupaStick or 3.5) then
                    root.CFrame = CFrame.lookAt(root.Position, flat)
                    if os.clock() - lastDash >= (CFG.SupaGap or 0.15) then
                        lastDash = os.clock()
                        K.dash("fwd")
                    end
                    -- cola: aproxima um pouco por frame
                    root.CFrame = root.CFrame + (flat - root.Position).Unit * 1.2
                else
                    root.CFrame = CFrame.lookAt(root.Position, flat)
                end
                task.wait()
            end
            supaBusy = false
        end)
    end
    K.on("UPPERCUT", supaHandler)
end

function S.stopSupaTech()
    supaBusy = false
    if supaHandler then
        K.off("UPPERCUT", supaHandler)
        supaHandler = nil
    end
end

function S.stopAll()
    S.stopSupaTech()
    S.cancel()
    S.stopAutoUppercutTech()
    K.cancelRecording()
    running = false
end

-- ===================== Tech Builder (você "desenha" a tech em passos) =====================
-- Passos: {t="dash",dir=fwd|left|right|back} {t="wait",s} {t="stick",on} {t="air",s}
-- {t="cam",mode=face|spin|release,s,deg} {t="m1"} {t="skill",n} {t="ult"} {t="behind"} {t="block",on}
local buildRunning = false

function S.buildRunning() return buildRunning end

function S.describeStep(st)
    local t = st.t
    if t == "dash" then return "Dash " .. ({fwd = "frente", left = "esquerda", right = "direita", back = "trás"})[st.dir or "fwd"] end
    if t == "wait" then return string.format("Esperar %.2fs", st.s or 0.2) end
    if t == "stick" then return st.on and "Colar no inimigo" or "Soltar do inimigo" end
    if t == "air" then return string.format("Ficar no ar %.2fs", st.s or 0.5) end
    if t == "cam" then
        if st.mode == "face" then return string.format("Câmera: olhar inimigo %.2fs", st.s or 0.4) end
        if st.mode == "spin" then return string.format("Câmera: girar %d° em %.2fs", st.deg or 360, st.s or 0.4) end
        return "Câmera: soltar"
    end
    if t == "m1" then return "M1" end
    if t == "skill" then return "Golpe " .. tostring(st.n or 1) end
    if t == "ult" then return "Ult" end
    if t == "behind" then return "TP atrás do inimigo" end
    if t == "block" then return st.on and "Block ligado" or "Block desligado" end
    return tostring(t)
end

function S.runBuild(steps)
    if buildRunning then return false end
    if type(steps) ~= "table" or #steps == 0 then K.notify("Builder", "Adicione passos primeiro.", 4) return false end
    buildRunning = true
    K.seqCancel = false
    task.spawn(function()
        local st = {stick = false, airUntil = 0, airY = 0, cam = nil}
        local enemy, enemyT = nil, 0
        local function getEnemy()
            if not enemy or not enemy.char.Parent or tick() - enemyT > 0.25 then
                enemy = K.closestEnemy(80)
                enemyT = tick()
            end
            return enemy
        end
        local conn = RS.Heartbeat:Connect(function()
            local root = K.getRoot()
            if not root then return end
            if st.stick then
                local e = getEnemy()
                if e then
                    local look = e.root.CFrame.LookVector
                    local fl = Vector3.new(look.X, 0, look.Z)
                    fl = fl.Magnitude > 0.1 and fl.Unit or Vector3.new(0, 0, -1)
                    local pos = e.root.Position - fl * 3.2
                    pos = Vector3.new(pos.X, e.root.Position.Y, pos.Z)
                    root.CFrame = CFrame.lookAt(pos, Vector3.new(e.root.Position.X, pos.Y, e.root.Position.Z))
                end
            end
            if os.clock() < st.airUntil then
                local p = root.Position
                root.CFrame = CFrame.new(p.X, st.airY, p.Z) * (root.CFrame - p)
                local v = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(v.X, 0, v.Z)
            end
        end)
        local camName = "KovakBuildCam"
        RS:BindToRenderStep(camName, Enum.RenderPriority.Camera.Value + 2, function()
            local c, cm = WS.CurrentCamera, st.cam
            if not c or not cm then return end
            local now = os.clock()
            if now > cm.untilT then st.cam = nil return end
            local focus = c.Focus.Position
            local dist = math.max((c.CFrame.Position - focus).Magnitude, 0.5)
            if cm.mode == "face" then
                local e = getEnemy()
                if e then c.CFrame = CFrame.lookAt(focus - (e.root.Position - focus).Unit * dist, focus) end
            elseif cm.mode == "spin" then
                local f = math.clamp((now - cm.t0) / cm.s, 0, 1)
                local ang = math.rad(cm.deg) * f
                local base = cm.look
                local rot = CFrame.fromAxisAngle(Vector3.yAxis, ang):VectorToWorldSpace(base)
                c.CFrame = CFrame.lookAt(focus - rot * dist, focus)
            end
        end)
        for _, s in ipairs(steps) do
            if K.seqCancel then break end
            local t = s.t
            if t == "dash" then K.dash(s.dir or "fwd")
            elseif t == "wait" then
                local t0 = os.clock()
                while os.clock() - t0 < (s.s or 0.2) * (CFG.TechDelayMul or 1) and not K.seqCancel do RS.Heartbeat:Wait() end
            elseif t == "stick" then st.stick = s.on and true or false
            elseif t == "air" then
                local r = K.getRoot()
                if r then st.airY = r.Position.Y st.airUntil = os.clock() + (s.s or 0.5) end
            elseif t == "cam" then
                local c = WS.CurrentCamera
                if s.mode == "release" or not c then st.cam = nil
                else
                    st.cam = {mode = s.mode, s = math.max(s.s or 0.4, 0.05), deg = s.deg or 360, t0 = os.clock(),
                        untilT = os.clock() + math.max(s.s or 0.4, 0.05) + (s.mode == "spin" and 0.02 or 0), look = c.CFrame.LookVector}
                    if s.mode == "face" then st.cam.untilT = os.clock() + (s.s or 0.4) end
                end
            elseif t == "m1" then K.m1()
            elseif t == "skill" then K.skill(s.n or 1)
            elseif t == "ult" then K.ult()
            elseif t == "behind" then
                local r, e = K.getRoot(), getEnemy()
                if r and e then
                    local look = e.root.CFrame.LookVector
                    local fl = Vector3.new(look.X, 0, look.Z)
                    fl = fl.Magnitude > 0.1 and fl.Unit or Vector3.new(0, 0, -1)
                    local pos = e.root.Position - fl * 3
                    r.CFrame = CFrame.lookAt(pos, Vector3.new(e.root.Position.X, pos.Y, e.root.Position.Z))
                end
            elseif t == "block" then K.block(s.on and true or false) end
            if t ~= "wait" then RS.Heartbeat:Wait() end
        end
        task.wait(0.15)
        conn:Disconnect()
        pcall(function() RS:UnbindFromRenderStep(camName) end)
        buildRunning = false
    end)
    return true
end

return S
