-- Kovak HUB v19 - techlib (Biblioteca de Techs)
-- Motor de sequências: cada tech é um PROGRAMA de texto editável (passos separados por vírgula).
-- Os programas padrão são APROXIMAÇÕES não confirmadas: ajuste tempos/ângulos, ou use os
-- gravadores da Calibração. Nada aqui foi testado no Roblox.
--
-- Passos: m1 | m1xN | s1..s4 (s0 = pular) | ult | counter | block+ | block- | jump
--   dash | dashL | dashR | dashB | dashS (lado = param Lado)
--   w:<seg> | hw+ | hw- (segurar frente) | sl+ | sl- (Shift Lock emulado)
--   flick:<graus>:<seg>:<passos>:<linear|curve> | pitch:<graus>:<seg> | cam0 (corrige câmera)
--   face | turn:<graus> | behind | back:<studs> | stick+ | stick- | air:<seg>
-- Variáveis: {d1} {d2} {sens} {steps} {yaw} {yawT} {curve} {up} {up2}

local K = shared.Kovak
local S = {}
K.mods.techlib = S

local CFG = K.CFG
local RS = K.Services.RunService
local UIS = K.Services.UserInputService
local WS = K.Services.Workspace
local Players = K.Services.Players
local LP = K.LP

K.TechLib = K.TechLib or {}      -- [nome] = {prog=, p={...}, fav=, hotkey=}
K.TechLog = K.TechLog or {}      -- histórico

-- ===================== Definições =====================
-- p padrão: d1,d2 (s), sens (x), steps, yaw (graus), curve ("curve"/"linear"), up (0-4), up2, dir ("R"/"L"), turns
local DEF = {}
local ORDER = {}
local function def(name, cat, status, desc, prog, p, extra)
    local d = {name = name, cat = cat, status = status, desc = desc, prog = prog,
        p = {d1 = 0.12, d2 = 0.1, sens = 1, steps = 6, yaw = 150, curve = "curve", up = 0, up2 = 0, dir = "R", turns = 1}}
    for k, v in pairs(p or {}) do d.p[k] = v end
    for k, v in pairs(extra or {}) do d[k] = v end
    DEF[name] = d
    table.insert(ORDER, name)
end
local U, DT, MR, GH, MA, SA, OT, EX = "Universal", "Dash Techs", "M1 Reset", "Garou/Hero Hunter", "Martial Artist", "Saitama", "Outros", "Experimental"
local NC, EXP, PAR = "não confirmada", "experimental", "parcial"

def("Oreo Dash", DT, EXP, "Dash curvo para alcançar inimigo no ar. Segura frente, dash e gira a câmera em passos.",
    "s{up},w:{d1},hw+,dash,w:{d2},flick:{yaw}:0.28:{steps}:{curve},hw-,cam0", {up = 1, yaw = 150})
def("King Dash", DT, NC, "Extensor de combo após 2 hits (sequência interna desconhecida; edite).",
    "w:{d1},dash,w:{d2},m1", {}, {trigger = "m1:2"})
def("Supa Dash", DT, EXP, "Uppercut + dash colando no alvo (versão Supa).",
    "s{up},w:{d1},dash,stick+,w:0.35,stick-", {up = 1, d1 = 0.2})
def("Draconic Supa", DT, NC, "Variante Draconic: vira ~45° e solta o golpe com frente segurada.",
    "face,turn:{yaw},hw+,s{up},w:{d1},hw-", {yaw = 45, up = 2, d1 = 0.15})
def("Twisted", DT, EXP, "Após o 4º M1: pequeno passo atrás opcional e dash frontal (atinge quando o inimigo começa a cair).",
    "w:{d1},back:5,w:0.06,dash", {d1 = 0.25}, {trigger = "m1:4"})
def("Instant Twisted", DT, EXP, "M1 inicial, flick, dash, contra-flick. Preset Boomy/Flick via parâmetros.",
    "m1,flick:{yaw}:0.12:{steps}:{curve},dash,w:{d2},flick:-{yaw}:0.12:{steps}:{curve},cam0", {yaw = 90, steps = 4})
def("Instant Twisted Boomy", DT, NC, "Preset Boomy do Instant Twisted (flick mais curto, linear).",
    "m1,flick:{yaw}:0.08:{steps}:linear,dash,w:{d2},flick:-{yaw}:0.08:{steps}:linear,cam0", {yaw = 60, steps = 3})
def("Uppercut Dash", DT, EXP, "Mini-uppercut e dash curvo para frente.",
    "s{up},w:{d1},dash,flick:{yaw}:0.2:{steps}:{curve},cam0", {up = 1, yaw = 60})
def("Uppercut Flick", DT, EXP, "Uppercut seguido de flick de câmera e dash.",
    "s{up},w:{d1},flick:{yaw}:0.1:{steps}:linear,dash,cam0", {up = 1, yaw = 120})
def("Uppercut Jump", DT, EXP, "3 M1, pulo e uppercut.", "m1x3,w:{d1},jump,w:0.12,s{up}", {up = 1, d1 = 0.15})
def("Uppercut Flick 2", DT, NC, "Segunda versão do flick: duplo giro curto.",
    "s{up},w:{d1},flick:{yaw}:0.1:{steps}:linear,dash,w:{d2},flick:-{yaw}:0.1:{steps}:linear,cam0", {up = 1, yaw = 90})
def("Uppercut Shove", DT, NC, "Uppercut com empurrão (M1 após o golpe).", "s{up},w:{d1},m1", {up = 1})
def("Kiba Float", EX, NC, "Flutuação do Kiba (editável; sequência desconhecida).", "air:0.6,w:0.1,dash,w:0.2,m1", {})
def("Humbled Twisted", DT, EXP, "Flick segmentado de câmera (linear) após 4 M1 e dash; correção no fim.",
    "m1x4,w:{d1},dash,flick:{yaw}:0.3:{steps}:linear,cam0", {yaw = 180, steps = 8, d1 = 0.25})
def("Instant Lee Linear", DT, EXP, "Dash Q, leve ajuste vertical, flick horizontal linear, correção.",
    "dash,pitch:12:0.05,flick:{yaw}:0.2:{steps}:linear,cam0", {yaw = 140})
def("Instant Lee Curved", DT, EXP, "Igual ao Linear, porém com curva ease-out.",
    "dash,pitch:12:0.05,flick:{yaw}:0.2:{steps}:curve,cam0", {yaw = 140})
def("Instant Lethal C-Dash", DT, NC, "Modo C-Dash do Instant Lethal.", "dash,w:{d2},flick:{yaw}:0.15:{steps}:linear,m1,cam0", {yaw = 90})
def("Instant Lethal Shiftlock", DT, NC, "Modo Shift Lock do Instant Lethal.", "sl+,dash,w:{d2},flick:{yaw}:0.15:{steps}:linear,m1,sl-,cam0", {yaw = 90})
def("Instant Lethal Multi-Turn", DT, NC, "Modo Multi-Turn (vários giros).", "dash,flick:{yawT}:0.3:{steps}:linear,m1,cam0", {yaw = 180, turns = 2, steps = 8})
def("True M1 Reset", MR, EXP, "M1 + dash lateral + flick 180° opcional + dash frontal.",
    "m1,dashS,w:{d1},flick:180:0.12:3:linear,dash,cam0", {d1 = 0.1})
def("Head First M1 Reset", MR, NC, "Variante Head First do M1 Reset.", "m1,w:{d1},dashS,w:{d1},dash,m1", {d1 = 0.1})
def("LoopDash Standard", DT, EXP, "Dash em loop com giro de 360°.", "dash,flick:360:0.3:{steps}:linear,dash,cam0", {steps = 8})
def("LoopDash Oreo", DT, NC, "LoopDash com 180°.", "dash,flick:180:0.2:{steps}:{curve},dash,cam0", {})
def("LoopDash Nax", DT, NC, "LoopDash com 270°.", "dash,flick:270:0.25:{steps}:linear,dash,cam0", {steps = 8})
def("LoopDash Multi-Turn", DT, NC, "LoopDash de vários giros.", "dash,flick:{yawT}:0.5:{steps}:linear,dash,cam0", {yaw = 360, turns = 2, steps = 12})
def("Micro Dash", DT, EXP, "Dash lateral cancelado por uma skill (M1 sozinho não cancela).", "dashS,w:{d1},s{up}", {up = 1, d1 = 0.08})
def("Micro Dash Counter", DT, NC, "Micro Dash cancelado pelo Counter.", "dashS,w:{d1},counter", {d1 = 0.08})
for n = 1, 4 do
    def("Backdash Cancel " .. n, DT, EXP, "Dash para trás cancelado pela skill " .. n .. ".", "dashB,w:{d1},s{up}", {up = n, d1 = 0.1})
end
def("Backdash Cancel Aerial", DT, EXP, "Pula, dash para trás e cancela com skill (aéreo).", "jump,w:0.05,dashB,w:{d1},s{up}", {up = 1, d1 = 0.1})
def("ShiftLockLoop", OT, NC, "Alterna Shift Lock enquanto gira.", "sl+,flick:360:0.4:{steps}:linear,sl-,cam0", {steps = 8})

-- biblioteca expandida (aproximações; marque como confirmada só após testar)
local function ex(name, cat, desc, prog, p) def(name, cat, NC, desc, prog, p) end
ex("Surf Tech", U, "Deslizar sobre o inimigo (aprox.).", "dash,stick+,w:0.4,stick-", {})
ex("Kyoto", OT, "Combo estilo Kyoto (aprox.).", "m1x2,s{up},w:{d1},dash", {up = 1})
ex("Lethal Dash Extender", DT, "Estende combo com dash lateral.", "dashS,w:{d1},dash,m1", {})
ex("Whirlwind Flick-Dash", DT, "Whirlwind + flick + dash.", "s{up},w:{d1},flick:{yaw}:0.12:{steps}:linear,dash,cam0", {up = 2, yaw = 90})
ex("Headwalk", OT, "Ficar sobre a cabeça do alvo.", "behind,air:0.5", {})
ex("Wall Extend", OT, "Extensão perto de parede (aprox.).", "dash,w:{d2},jump,w:0.1,dash", {})
ex("True Downslam", MR, "Downslam verdadeiro (aprox.).", "jump,w:0.2,s{up}", {up = 3})
ex("Upside Down Ragdoll", EX, "Ragdoll de cabeça para baixo (aprox.).", "jump,w:0.1,s{up},w:{d1},s{up2}", {up = 2, up2 = 3})
ex("Stun Negation", OT, "Cancela stun com dash.", "block+,w:0.1,block-,dash", {})
ex("Delayed M1s", MR, "M1 com atraso entre golpes.", "m1,w:0.35,m1,w:0.35,m1", {})
ex("M1 Shove", OT, "Empurrão após M1.", "m1,w:{d1},dash", {})
ex("Ground Punch", OT, "Soco no chão (aprox.).", "jump,w:0.25,s{up}", {up = 2})
ex("DMG Chip", OT, "Dano residual com M1 rápidos.", "m1x6", {})
ex("Shove Upper Extender", DT, "Estende o uppercut com empurrão.", "s{up},w:{d1},m1,w:{d1},dash", {up = 1})
ex("Whirlwind Kick", OT, "Whirlwind Kick (aprox.).", "s{up},w:{d1},m1", {up = 2})
ex("Whirlwind Stop", OT, "Para o whirlwind com block.", "s{up},w:{d1},block+,w:0.1,block-", {up = 2})
ex("Bullet Dash", DT, "Dash rápido seguido de skill.", "dash,w:{d2},s{up}", {up = 1})
ex("Dripz Dash", DT, "Dash com giro curto.", "dash,flick:{yaw}:0.15:{steps}:{curve},cam0", {yaw = 45})
ex("Kakyo Tech", OT, "Kakyo (aprox.).", "dashS,w:{d1},m1x2", {})
ex("Boomy Tech", DT, "Boomy (aprox.).", "m1,flick:{yaw}:0.08:{steps}:linear,dash,cam0", {yaw = 60})
ex("Wasp", EX, "Wasp (não confirmada).", "dashS,w:{d1},dashS,w:{d1},m1", {})
ex("Supa Splitting Strike", DT, "Supa com Splitting Strike.", "s{up},w:{d1},dash,w:{d2},s{up2}", {up = 1, up2 = 2})
ex("Rocksupa", DT, "Rocksupa (aprox.).", "s{up},w:{d1},dash,w:{d2},s{up2}", {up = 3, up2 = 1})
ex("Draconic Uppercut Reset", MR, "Reset do uppercut Draconic.", "s{up},w:{d1},dashB,w:{d1},s{up}", {up = 1})
ex("Rocket Missile", GH, "Garou/Hero Hunter: míssil (aprox.).", "s{up},w:{d1},s{up2}", {up = 1, up2 = 2})
ex("Air Doom", MA, "Martial Artist: combo aéreo (aprox.).", "jump,w:0.2,s{up},w:{d1},s{up2}", {up = 1, up2 = 2})
ex("Wall Combo Bug", EX, "Bug de combo na parede (aprox.).", "m1x3,w:{d1},dash,w:{d2},m1x2", {})
ex("Heavens Rhythm", SA, "Saitama: ritmo de golpes (aprox.).", "m1,w:0.2,s{up},w:0.2,m1", {up = 1})
-- Spin Dash: tira o Shift Lock, dá o dash, gira o personagem (simula o flick) e vai no alvo
def("Spin Dash (ShiftLock Off)", DT, EXP, "Tira o Shift Lock, dash, gira o personagem 360° (sem mexer a câmera), mira no alvo e religa o Shift Lock.",
    "slx,dash,w:{d1},spin:{yaw}:0.22:{steps},face,w:{d2},slr", {yaw = 360, steps = 8, d1 = 0.05, d2 = 0.05})
def("Spin Dash Aéreo", DT, EXP, "Shift Lock off, pula, dash no ar, gira 360° e cai no alvo; religa o Shift Lock.",
    "slx,jump,w:0.08,dash,w:{d1},spin:{yaw}:0.25:{steps},face,home+:60,w:{d2},home-,slr", {yaw = 360, steps = 8, d1 = 0.05, d2 = 0.2})
def("Spin Dash Teleguiado", DT, NC, "Dash com giro e velocidade guiada até o inimigo (homing).",
    "slx,dash,home+:70,spin:{yaw}:0.2:{steps},w:{d2},home-,face,slr", {yaw = 360, steps = 8, d2 = 0.25})
def("Spin Dash Duplo", DT, NC, "Dois giros de 360° com dash entre eles.",
    "slx,dash,spin:{yaw}:0.2:{steps},face,dash,spin:{yaw}:0.2:{steps},face,slr", {yaw = 360, steps = 8})
def("Spin Dash Lateral", DT, NC, "Dash lateral + giro e dash frontal no alvo.",
    "slx,dashS,w:{d1},spin:{yaw}:0.18:{steps},face,dash,slr", {yaw = 360, steps = 6, d1 = 0.05})
def("Supa Tech V2 (stick)", DT, EXP, "Após o uppercut: dash, trava o personagem e cola deitado nas costas do alvo por ~0,2s.",
    "w:0.3,dash,w:0.2,supa:{d2}", {d2 = 0.2}, {trigger = "uppercut"})
def("Loop Dash V4", DT, EXP, "Após o uppercut: pulo, dash, espiral fechando no alvo, cancela ao colar e dá 3 dashes extras.",
    "w:{d1},lj:55,dash,loopdash:{yaw}:1.5,w:0.3,dash,w:0.15,dash,w:0.15,dash", {d1 = 0.23, yaw = 15}, {trigger = "uppercut"})
def("XCZ Tech", DT, NC, "Skill 4, dash, vira 180° e skill 1 (sequência do XCZ). Dispara após 4 M1.",
    "s4,w:0.15,hw+,dash,w:0.04,turn:180,hw-,w:0.05,s1", {}, {trigger = "m1:4"})
def("Auto Twisted (animação)", DT, NC, "Quando a animação do Twisted toca: espera 0,23s, dá um passo atrás e dash.",
    "w:{d1},back:3,dash", {d1 = 0.23}, {trigger = "anim:13294471966"})
def("Instant Twisted V3", DT, EXP, "Na animação do Twisted: mira com previsão de ping, recua suave 6 studs, atravessa jogadores, dash e giro em 4 etapas.",
    "aimp,ncl+:10,tback:{back}:0.22,w:{d1},dash,twist:{a2}:{a3}:{a4}:{gap},ncl-", {back = 6, d1 = 0.02, a2 = 85, a3 = -179, a4 = 70, gap = 0.08}, {trigger = "anim:13294471966"})
def("XCZ Tech (lethal)", DT, EXP, "Na animação do golpe: espera 0,318s, pula, dash direto e gira o personagem até o alvo (sem câmera). Cancela ao colar.",
    "w:{d1},xcz:{d2}:{up}:{sens}:{steps}", {d1 = 0.318, d2 = 0.228, up = 0.376, sens = 55, steps = 12, up2 = 57}, {trigger = "anim:10503381238"})
def("XCZ Tech (botão)", DT, EXP, "Mesma lógica, mas manual (botão/hotkey): pula e dash na hora, sem esperar animação.",
    "xcz:{d2}:{up}:{sens}:{steps}", {d2 = 0.228, up = 0.376, sens = 55, steps = 12, up2 = 57})
def("Kitty Tech", DT, EXP, "Após o uppercut: dash e orbita o alvo olhando para ele por 0,5s.",
    "w:0.07,dash,kitty:{d2}:3:1:0.6", {d2 = 0.5}, {trigger = "anim:10503381238|13379003796"})
def("Kiba Tech", DT, EXP, "Após o uppercut (0,32s): dash e fica deitado 85° sobre o alvo por 0,5s.",
    "w:{d1},dash,kiba:{d2}:85:14", {d1 = 0.32, d2 = 0.5}, {trigger = "anim:10503381238|13379003796"})
def("Kyoto Combo", DT, EXP, "Skill 1, depois deslize lateral de 20 studs em 0,15s e skill 2.",
    "s1,w:{d1},kyoto:20:{d2}", {d1 = 0.1, d2 = 0.15})
def("M1 Reset (deslize + dash)", MR, EXP, "Deslize lateral rápido com a animação do side dash e dash no fim, para resetar o M1.",
    "sideburst:{up}:{d1},dash", {up = 150, d1 = 0.2})
def("Auto Kyoto (animação)", DT, EXP, "Quando toca a animação 12273188754: espera 1,6s, usa a skill 2 e avança 22 studs.",
    "w:1.6,s2,fwdtp:22", {}, {trigger = "anim:12273188754"})
def("Solitude (TP + ímã)", DT, NC, "Após a animação do golpe: teleporta em cima do alvo, zera o dash e puxa por 0,2s.",
    "w:{d1},solitude:{d2}", {d1 = 0.29, d2 = 0.2}, {trigger = "anim:10479335397|13380255751"})
def("Pós-dash (anim 10491993682)", EX, NC, "Gatilho pela animação que pode ser a do dash (não confirmada).",
    "w:{d1},m1", {d1 = 0.1}, {trigger = "anim:10491993682"})
S.ORDER, S.DEF = ORDER, DEF

-- ===================== Estado =====================
local running, runToken = false, 0
local holdFwd, offYaw, offPitch, camConn, driveConn = false, 0, 0, nil, nil
local prevRot, prevAutoRot, stickOn = nil, nil, false
local stickConn

local function entry(name)
    local e = K.TechLib[name]
    if not e then e = {} K.TechLib[name] = e end
    return e
end
function S.getProg(name) local e = K.TechLib[name]; return (e and e.prog) or (DEF[name] and DEF[name].prog) or "" end
function S.getP(name)
    local d = DEF[name]; local out = {}
    if d then for k, v in pairs(d.p) do out[k] = v end end
    local e = K.TechLib[name]
    if e and e.p then for k, v in pairs(e.p) do out[k] = v end end
    return out
end
function S.setProg(name, s) entry(name).prog = s end
function S.setP(name, k, v) local e = entry(name); e.p = e.p or {}; e.p[k] = v end
function S.reset(name) K.TechLib[name] = nil end
function S.isFav(name) local e = K.TechLib[name]; return e and e.fav or false end
function S.setFav(name, v) entry(name).fav = v and true or nil end
function S.getHotkey(name) local e = K.TechLib[name]; return e and e.hotkey end
function S.setHotkey(name, k) entry(name).hotkey = (k and k ~= "") and k or nil end

local function logResult(name, ok, note)
    table.insert(K.TechLog, 1, {n = name, ok = ok, t = os.date("%H:%M:%S"), note = note})
    while #K.TechLog > 30 do table.remove(K.TechLog) end
end
function S.history()
    local out = {}
    for i, r in ipairs(K.TechLog) do out[i] = (r.ok and "✔ " or "✘ ") .. r.t .. " " .. r.n .. (r.note and (" (" .. r.note .. ")") or "") end
    return out
end
function S.stats()
    local ok, bad = 0, 0
    for _, r in ipairs(K.TechLog) do if r.ok then ok = ok + 1 else bad = bad + 1 end end
    return ok, bad
end

-- ===================== Câmera / giro =====================
local function startCamera()
    if camConn then return end
    camConn = RS.RenderStepped:Connect(function()
        local cam = WS.CurrentCamera
        local root = K.getRoot()
        if not cam or not root then return end
        if offYaw ~= 0 or offPitch ~= 0 then
            local p = root.Position
            cam.CFrame = CFrame.new(p) * CFrame.Angles(0, -math.rad(offYaw), 0) * CFrame.new(-p) * cam.CFrame
                * CFrame.Angles(math.rad(offPitch), 0, 0)
        end
    end)
    driveConn = RS.Heartbeat:Connect(function()
        if holdFwd then
            local hum = K.getHum()
            if hum then pcall(function() hum:Move(Vector3.new(0, 0, -1), true) end) end
        end
    end)
end
local function stopCamera()
    offYaw, offPitch, holdFwd = 0, 0, false
    if camConn then camConn:Disconnect() camConn = nil end
    if driveConn then driveConn:Disconnect() driveConn = nil end
end

local slConn, slPrevAuto
local rotBusy = false
-- Shift Lock emulado: AutoRotate desligado + personagem sempre olhando para onde a câmera olha.
-- (tenta também a opção nativa RotationType; funciona mesmo quando o jogo não expõe o Shift Lock)
local function setShiftLock(on, off)
    if slConn then slConn:Disconnect() slConn = nil end
    local h = K.getHum()
    local ok, gs = pcall(function() return UserSettings():GetService("UserGameSettings") end)
    if on then
        if h then
            if slPrevAuto == nil then slPrevAuto = h.AutoRotate end
            h.AutoRotate = false
        end
        if ok and gs then
            if prevRot == nil then prevRot = gs.RotationType end
            pcall(function() gs.RotationType = Enum.RotationType.CameraRelative end)
        end
        slConn = RS.RenderStepped:Connect(function()
            if rotBusy then return end
            local r, cam = K.getRoot(), WS.CurrentCamera
            if not r or not cam then return end
            local look = cam.CFrame.LookVector
            local flat = Vector3.new(look.X, 0, look.Z)
            if flat.Magnitude > 0.01 then r.CFrame = CFrame.lookAt(r.Position, r.Position + flat) end
        end)
    elseif off then
        if h then
            if slPrevAuto == nil then slPrevAuto = h.AutoRotate end
            h.AutoRotate = true
        end
        if ok and gs then
            if prevRot == nil then prevRot = gs.RotationType end
            pcall(function() gs.RotationType = Enum.RotationType.MovementRelative end)
        end
    else
        if h and slPrevAuto ~= nil then h.AutoRotate = slPrevAuto end
        slPrevAuto = nil
        if ok and gs and prevRot ~= nil then pcall(function() gs.RotationType = prevRot end) end
        prevRot = nil
    end
end

local function rotateRoot(deg)
    local root = K.getRoot()
    if root then root.CFrame = root.CFrame * CFrame.Angles(0, -math.rad(deg), 0) end
end

local function flick(deg, time, steps, mode, token)
    steps = math.max(1, math.floor(steps))
    local w, sum = {}, 0
    for i = 1, steps do
        w[i] = (mode == "curve") and (steps - i + 1) or 1
        sum = sum + w[i]
    end
    local hum = K.getHum()
    if hum then prevAutoRot = hum.AutoRotate; hum.AutoRotate = false end
    rotBusy = true
    for i = 1, steps do
        if token ~= runToken then break end
        local d = deg * w[i] / sum
        offYaw = offYaw + d
        rotateRoot(d)
        task.wait(time / steps)
    end
    rotBusy = false
    if hum and prevAutoRot ~= nil then hum.AutoRotate = prevAutoRot; prevAutoRot = nil end
end

-- ===================== Execução =====================
local function subst(prog, p)
    local sign = (p.dir == "L") and -1 or 1
    local yaw = (p.yaw or 0) * (p.sens or 1) * sign
    local map = {
        d1 = p.d1, d2 = p.d2, sens = p.sens, steps = p.steps, yaw = yaw,
        yawT = yaw * (p.turns or 1), curve = p.curve, up = p.up, up2 = p.up2,
        dummy = 0, back = p.back, a2 = p.a2, a3 = p.a3, a4 = p.a4, gap = p.gap,
    }
    return (prog:gsub("{(%w+)}", function(k)
        local v = map[k]
        if v == nil then return "0" end
        return tostring(v)
    end))
end

local function stickLoop(on)
    if stickConn then stickConn:Disconnect() stickConn = nil end
    stickOn = on
    if not on then return end
    stickConn = RS.Heartbeat:Connect(function()
        local root, e = K.getRoot(), K.closestEnemy(40)
        local er = e and K.getRoot(e)
        if root and er then
            local want = er.Position - (er.Position - root.Position).Unit * 3
            root.CFrame = CFrame.new(Vector3.new(want.X, root.Position.Y, want.Z), Vector3.new(er.Position.X, root.Position.Y, er.Position.Z))
        end
    end)
end

local function step(tok, p, token)
    local name, a, b, c, d = tok:match("^([^:]+):?([^:]*):?([^:]*):?([^:]*):?([^:]*)$")
    name = name or tok
    local n = tonumber(tok)
    if n then task.wait(n) return end
    local mx = name:match("^m1x(%d+)$")
    if mx then for _ = 1, tonumber(mx) do if token ~= runToken then return end K.m1() task.wait(0.22) end return end
    local sk = name:match("^s(%d)$")
    if sk then local k = tonumber(sk); if k >= 1 and k <= 4 then K.skill(k) end return end
    if name == "m1" then K.m1()
    elseif name == "ult" then K.ult()
    elseif name == "counter" then K.counter()
    elseif name == "block+" then K.block(true)
    elseif name == "block-" then K.block(false)
    elseif name == "jump" then K.jump()
    elseif name == "dash" then K.dash("fwd")
    elseif name == "dashL" then K.dash("left")
    elseif name == "dashR" then K.dash("right")
    elseif name == "dashB" then K.dash("back")
    elseif name == "dashS" then K.dash(p.dir == "L" and "left" or "right")
    elseif name == "w" then task.wait((tonumber(a) or 0) * (K.CFG.TechDelayMul or 1))
    elseif name == "hw+" then holdFwd = true
    elseif name == "hw-" then holdFwd = false; local h = K.getHum(); if h then pcall(function() h:Move(Vector3.zero, true) end) end
    elseif name == "sl+" then setShiftLock(true)
    elseif name == "sl-" or name == "slr" then setShiftLock(false)
    elseif name == "slx" then setShiftLock(false, true)
    elseif name == "spin" then
        -- gira SÓ o personagem (câmera parada), ideal com Shift Lock desligado
        local deg, time, st = tonumber(a) or 360, tonumber(b) or 0.25, math.max(1, math.floor(tonumber(c) or 8))
        deg = deg * (p.sens or 1) * ((p.dir == "L") and -1 or 1)
        local hum = K.getHum()
        if hum then prevAutoRot = hum.AutoRotate; hum.AutoRotate = false end
        rotBusy = true
        for _ = 1, st do
            if token ~= runToken then break end
            rotateRoot(deg / st)
            task.wait(time / st)
        end
        rotBusy = false
        if hum and prevAutoRot ~= nil then hum.AutoRotate = prevAutoRot; prevAutoRot = nil end
    elseif name == "lj" then
        local r = K.getRoot()
        if r then local v = r.AssemblyLinearVelocity; r.AssemblyLinearVelocity = Vector3.new(v.X, tonumber(a) or 55, v.Z) end
    elseif name == "solitude" then
        local r, e = K.getRoot(), K.closestEnemy(25)
        local er = e and K.getRoot(e)
        if r and er then
            r.CFrame = CFrame.new(er.Position + Vector3.new(0, 2, 0))
            for _, d in ipairs(r:GetChildren()) do
                if d:IsA("BodyVelocity") or d:IsA("LinearVelocity") then pcall(function() d:Destroy() end) end
            end
            r.AssemblyLinearVelocity = Vector3.zero
            local t0, dur = tick(), tonumber(a) or 0.2
            while tick() - t0 < dur and token == runToken do
                er = K.getRoot(e.char)
                if not er or not r.Parent then break end
                local dir = Vector3.new(er.Position.X, r.Position.Y, er.Position.Z) - r.Position
                if dir.Magnitude > 1 then
                    local v = r.AssemblyLinearVelocity:Lerp(dir.Unit * 50, 0.65)
                    r.AssemblyLinearVelocity = Vector3.new(v.X * 0.85, r.AssemblyLinearVelocity.Y, v.Z * 0.85)
                end
                RS.Heartbeat:Wait()
            end
        end
    elseif name == "xcz" then
        -- pulo + dash direto + giro do personagem até o alvo (sem mexer na câmera)
        local r, h = K.getRoot(), K.getHum()
        local e = K.closestEnemy(tonumber(d) ~= nil and tonumber(d) > 0 and tonumber(d) or 12)
        local tr = e and K.getRoot(e.char)
        if r and h and tr then
            local jump = (p.up2 and p.up2 > 0 and p.up2) or 57
            local ping = 0.05
            pcall(function() ping = game:GetService("Stats"):GetTotalPing() / 1000 end)
            ping = math.clamp(ping, 0, 0.35)
            local flickDelay = math.max(0, (tonumber(a) or 0.228) - ping / 2)
            local cancelAt = tonumber(b) or 0.376
            local smooth = math.clamp((1000 - (tonumber(c) or 55)) / 1000, 0.01, 1)
            local v = r.AssemblyLinearVelocity
            r.AssemblyLinearVelocity = Vector3.new(v.X, jump, v.Z)
            task.wait(0)
            K.dash("fwd")
            h.AutoRotate = false
            rotBusy = true
            local t0 = tick()
            while token == runToken and r.Parent and tr.Parent do
                local dt = RS.Heartbeat:Wait()
                local el = tick() - t0
                local tp = tr.Position
                if el >= flickDelay then
                    local goal = CFrame.lookAt(r.Position, Vector3.new(tp.X, r.Position.Y, tp.Z))
                    r.CFrame = r.CFrame:Lerp(goal, 1 - (1 - smooth) ^ (dt * 60))
                end
                local hd = (Vector2.new(r.Position.X, r.Position.Z) - Vector2.new(tp.X, tp.Z)).Magnitude
                if (el > cancelAt and hd < 2.2) or el > 1.5 then break end
            end
            for _, o in ipairs(r:GetChildren()) do
                if o:IsA("BodyVelocity") or o:IsA("LinearVelocity") or o:IsA("BodyAngularVelocity") then pcall(function() o:Destroy() end) end
            end
            rotBusy = false
            h.AutoRotate = true
        end
    elseif name == "mv" then
        -- usa um golpe pelo nome exato da ferramenta
        local nm = tok:match("^mv:(.+)$")
        if nm then K.useTool(nm) end
    elseif name == "kitty" then
        -- orbita o alvo (raio/altura) olhando para ele, por <dur> segundos
        local r, h = K.getRoot(), K.getHum()
        local e = K.closestEnemy(14)
        local tr = e and K.getRoot(e.char)
        if r and h and tr then
            local dur, rad, hgt, spin = tonumber(a) or 0.5, tonumber(b) or 3, tonumber(c) or 1, tonumber(d) or 0.6
            h.AutoRotate = false
            rotBusy = true
            local t0 = tick()
            while token == runToken and r.Parent and tr.Parent and tick() - t0 < dur do
                local el = tick() - t0
                local ang = math.rad(360) * (el / spin)
                local c0 = tr.Position + Vector3.new(0, hgt, 0)
                local pos = c0 + Vector3.new(math.cos(ang) * rad, 0, math.sin(ang) * rad)
                r.CFrame = CFrame.new(pos, tr.Position)
                r.AssemblyLinearVelocity = Vector3.zero
                RS.Heartbeat:Wait()
            end
            rotBusy = false
            h.AutoRotate = true
        end
    elseif name == "kiba" then
        -- cola no alvo deitado (pitch graus) por <dur> segundos
        local r, h = K.getRoot(), K.getHum()
        local e = K.closestEnemy(tonumber(c) or 14)
        local tr = e and K.getRoot(e.char)
        if r and h and tr then
            local dur, pitch = tonumber(a) or 0.5, tonumber(b) or 85
            h.AutoRotate = false
            rotBusy = true
            local t0 = tick()
            while token == runToken and r.Parent and tr.Parent and tick() - t0 < dur do
                r.CFrame = tr.CFrame * CFrame.Angles(math.rad(pitch), 0, 0)
                r.AssemblyLinearVelocity = Vector3.zero
                RS.Heartbeat:Wait()
            end
            local look = r.CFrame.LookVector
            r.CFrame = CFrame.new(r.Position, r.Position + Vector3.new(look.X, 0, look.Z))
            rotBusy = false
            h.AutoRotate = true
        end
    elseif name == "kyoto" then
        -- animação local de deslize, salto lateral de <dist> studs em <dur> s e skill 2
        local r, h = K.getRoot(), K.getHum()
        if r and h then
            local dist, dur = tonumber(a) or 20, tonumber(b) or 0.15
            pcall(function()
                local an = Instance.new("Animation")
                an.AnimationId = "rbxassetid://10480793962"
                h:LoadAnimation(an):Play()
            end)
            h.AutoRotate = false
            local look = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
            if look.Magnitude < 0.01 then look = Vector3.new(0, 0, 1) end
            look = look.Unit
            local right = Vector3.new(r.CFrame.RightVector.X, 0, r.CFrame.RightVector.Z).Unit
            local goalPos = r.Position + look * dist
            local goal = CFrame.new(goalPos, goalPos + right)
            local start, t0 = r.CFrame, tick()
            while token == runToken and r.Parent do
                local k = math.min(1, (tick() - t0) / math.max(dur, 0.05))
                r.CFrame = start:Lerp(goal, k)
                if k >= 1 then break end
                RS.Heartbeat:Wait()
            end
            K.skill(2)
            task.delay(0.25, function() if h.Parent then h.AutoRotate = true end end)
        end
    elseif name == "fwdtp" then
        local r = K.getRoot()
        if r then
            local lk = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
            if lk.Magnitude > 0.01 then r.CFrame = r.CFrame + lk.Unit * (tonumber(a) or 22) end
        end
    elseif name == "sideburst" then
        -- deslize lateral com a animação de side dash: velocidade <força> por <dur> s, depois dash (M1 reset)
        local r, h = K.getRoot(), K.getHum()
        if r and h then
            local force, dur = tonumber(a) or 150, tonumber(b) or 0.2
            pcall(function()
                local an = Instance.new("Animation")
                an.AnimationId = "rbxassetid://10480793962"
                h:LoadAnimation(an):Play()
            end)
            local t0 = tick()
            while token == runToken and r.Parent and tick() - t0 < dur do
                r.AssemblyLinearVelocity = r.CFrame.RightVector * force
                RS.Heartbeat:Wait()
            end
            r.AssemblyLinearVelocity = Vector3.zero
        end
    elseif name == "aimp" then
        local r, e = K.getRoot(), K.closestEnemy(60)
        local er = e and K.getRoot(e.char)
        if r and er then
            local ping = 0
            pcall(function() ping = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() / 1000 end)
            local pos = er.Position + er.AssemblyLinearVelocity * math.clamp(ping, 0, 0.2)
            r.CFrame = CFrame.new(r.Position, Vector3.new(pos.X, r.Position.Y, pos.Z))
        end
    elseif name == "tback" then
        local r = K.getRoot()
        if r then
            local dist, dur = tonumber(a) or 6, math.max(0.03, tonumber(b) or 0.22)
            local start = r.CFrame
            local goal = start * CFrame.new(0, 0, dist)
            local t0 = tick()
            while token == runToken do
                local k = math.min(1, (tick() - t0) / dur)
                k = 1 - (1 - k) ^ 3
                if not r.Parent then break end
                r.CFrame = start:Lerp(goal, k)
                if k >= 1 then break end
                RS.Heartbeat:Wait()
            end
        end
    elseif name == "ncl+" or name == "ncl-" then
        S.ncl = S.ncl or {}
        if name == "ncl+" then
            local r = K.getRoot()
            for _, pl in ipairs(game:GetService("Players"):GetPlayers()) do
                local c = pl.Character
                local cr = c and c:FindFirstChild("HumanoidRootPart")
                if c and pl ~= game.Players.LocalPlayer and r and cr and (cr.Position - r.Position).Magnitude < (tonumber(a) or 10) then
                    for _, part in ipairs(c:GetDescendants()) do
                        if part:IsA("BasePart") and part.CanCollide then
                            part.CanCollide = false
                            S.ncl[#S.ncl + 1] = part
                        end
                    end
                end
            end
        else
            for _, part in ipairs(S.ncl) do pcall(function() part.CanCollide = true end) end
            S.ncl = {}
        end
    elseif name == "twist" then
        -- gira o personagem em 4 etapas (0, a, b, c graus) com intervalo fixo
        local r = K.getRoot()
        local h = K.getHum()
        if r then
            local angs = {0, tonumber(a) or 85, tonumber(b) or -179, tonumber(c) or 70}
            local gap = tonumber(d) or 0.08
            if h then h.AutoRotate = false end
            rotBusy = true
            local base = r.CFrame
            for _, ang in ipairs(angs) do
                if token ~= runToken then break end
                if r.Parent then r.CFrame = CFrame.new(r.Position) * (base - base.Position) * CFrame.Angles(0, math.rad(ang), 0) end
                task.wait(gap)
            end
            rotBusy = false
            if h then h.AutoRotate = true end
        end
    elseif name == "supa" then S.supaStick(tonumber(a) or 0.2, token)
    elseif name == "loopdash" then S.loopDash(tonumber(a) or 15, tonumber(b) or 1.5, token)
    elseif name == "home+" then S.homing(tonumber(a) or 70)
    elseif name == "home-" then S.homing(nil)
    elseif name == "flick" then flick(tonumber(a) or 0, tonumber(b) or 0.2, tonumber(c) or 4, d ~= "" and d or "linear", token)
    elseif name == "pitch" then
        offPitch = tonumber(a) or 0
        task.wait(tonumber(b) or 0.05)
    elseif name == "cam0" then offYaw, offPitch = 0, 0
    elseif name == "face" then
        local root, e = K.getRoot(), K.closestEnemy(80)
        local er = e and K.getRoot(e)
        if root and er then root.CFrame = CFrame.lookAt(root.Position, Vector3.new(er.Position.X, root.Position.Y, er.Position.Z)) end
    elseif name == "turn" then rotateRoot(tonumber(a) or 0)
    elseif name == "behind" then
        local root, e = K.getRoot(), K.closestEnemy(80)
        local er = e and K.getRoot(e)
        if root and er then root.CFrame = er.CFrame * CFrame.new(0, 0, 4) end
    elseif name == "back" then
        local root = K.getRoot()
        if root then root.CFrame = root.CFrame * CFrame.new(0, 0, tonumber(a) or 4) end
    elseif name == "stick+" then stickLoop(true)
    elseif name == "stick-" then stickLoop(false)
    elseif name == "air" then
        local root = K.getRoot()
        if root then
            local t0 = tick()
            local y = root.Position.Y + 6
            while tick() - t0 < (tonumber(a) or 0.5) and token == runToken do
                local v = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = Vector3.new(v.X, math.clamp((y - root.Position.Y) * 8, -30, 30), v.Z)
                task.wait()
            end
        end
    else
        error("passo desconhecido: " .. tostring(tok))
    end
end

-- Supa Stick: cola nas costas do alvo, deitado (60°), por alguns instantes
function S.supaStick(dur, token)
    local root, e = K.getRoot(), K.closestEnemy(30)
    local er = e and K.getRoot(e)
    local h = K.getHum()
    if not root or not er or not h then return end
    local saved = {h.WalkSpeed, h.JumpPower, h.PlatformStand, h.AutoRotate}
    h.WalkSpeed, h.JumpPower, h.PlatformStand, h.AutoRotate = 0, 0, true, false
    for _, d in ipairs(K.getRoot().Parent:GetDescendants()) do
        local c = d.ClassName
        if c == "BodyVelocity" or c == "BodyPosition" or c == "BodyGyro" or c == "LinearVelocity" or c == "AlignPosition" then pcall(function() d:Destroy() end) end
    end
    pcall(function() h:ChangeState(Enum.HumanoidStateType.Physics) end)
    local t0 = tick()
    while tick() - t0 < dur and token == runToken do
        er = K.getRoot(e.char)
        if not er or not root.Parent then break end
        root.AssemblyLinearVelocity = Vector3.zero
        root.CFrame = CFrame.new(er.Position - er.CFrame.LookVector * 0.3) * CFrame.Angles(math.rad(60), 0, 0)
        RS.Heartbeat:Wait()
    end
    pcall(function() h:ChangeState(Enum.HumanoidStateType.GettingUp) end)
    h.WalkSpeed, h.JumpPower, h.PlatformStand, h.AutoRotate = saved[1], saved[2], saved[3], saved[4]
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
end

-- Loop Dash: gira em espiral fechando em volta do alvo até chegar perto (cancela ao colar)
function S.loopDash(radius, maxT, token)
    local root, e = K.getRoot(), K.closestEnemy(40)
    local er = e and K.getRoot(e)
    local h = K.getHum()
    if not root or not er or not h then return end
    local prevAuto = h.AutoRotate
    h.AutoRotate = false
    rotBusy = true
    local fwd = (er.Position - root.Position)
    fwd = Vector3.new(fwd.X, 0, fwd.Z)
    fwd = fwd.Magnitude > 0.1 and fwd.Unit or Vector3.new(0, 0, -1)
    local side = Vector3.new(-fwd.Z, 0, fwd.X)
    local t0 = tick()
    -- noclip temporário dos outros (colisão), como o dash atravessa o alvo
    local conn = RS.Stepped:Connect(function()
        for _, plr in ipairs(Players:GetPlayers()) do
            local c = plr ~= LP and plr.Character
            if c then for _, p in ipairs(c:GetChildren()) do if p:IsA("BasePart") then p.CanCollide = false end end end
        end
    end)
    while token == runToken do
        local el = tick() - t0
        er = K.getRoot(e.char)
        if not er or not root.Parent or el > maxT then break end
        local ang = (el / 0.45) * (math.pi / 1.5)
        local rad = radius * (1 - math.clamp(el / 0.45, 0, 1))
        local aim = er.Position + (side * math.cos(ang) + fwd * math.sin(ang)) * rad
        root.CFrame = CFrame.lookAt(root.Position, Vector3.new(aim.X, root.Position.Y, aim.Z))
        local dxz = Vector2.new(root.Position.X - er.Position.X, root.Position.Z - er.Position.Z).Magnitude
        if el > 0.4 and dxz < 2.2 then break end
        RS.Heartbeat:Wait()
    end
    conn:Disconnect()
    rotBusy = false
    h.AutoRotate = prevAuto
    root.AssemblyAngularVelocity = Vector3.zero
end

local homeConn
function S.homing(speed)
    if homeConn then homeConn:Disconnect() homeConn = nil end
    if not speed then return end
    homeConn = RS.Heartbeat:Connect(function()
        local root, e = K.getRoot(), K.closestEnemy(120)
        local er = e and K.getRoot(e)
        if root and er then
            local dir = er.Position - root.Position
            if dir.Magnitude > 3.5 then
                local v = root.AssemblyLinearVelocity
                root.AssemblyLinearVelocity = dir.Unit * speed + Vector3.new(0, v.Y * 0.2, 0)
            end
        end
    end)
end

-- Face Lock: mantém o personagem olhando o inimigo mais próximo (útil com Shift Lock desligado)
local flConn
function S.setFaceLock(on)
    CFG.FaceLock = on and true or false
    if flConn then flConn:Disconnect() flConn = nil end
    if not on then return end
    flConn = RS.Heartbeat:Connect(function()
        if running then return end
        local root, e = K.getRoot(), K.closestEnemy(CFG.FaceLockRange or 40)
        local er = e and K.getRoot(e)
        if root and er then
            local look = Vector3.new(er.Position.X, root.Position.Y, er.Position.Z)
            if (look - root.Position).Magnitude > 1 then root.CFrame = CFrame.lookAt(root.Position, look) end
        end
    end)
end

-- Shift Lock forçado: "off" / "on" / "game" (volta ao normal)
function S.forceShiftlock(mode)
    if mode == "off" then setShiftLock(false, true)
    elseif mode == "on" then setShiftLock(true)
    else setShiftLock(false) end
end

function S.cancel()
    S.homing(nil)
    rotBusy = false
    runToken = runToken + 1
    K.seqCancel = true
    stickLoop(false)
    setShiftLock(false)
    local h = K.getHum()
    if h then pcall(function() h:Move(Vector3.zero, true) end); if prevAutoRot ~= nil then h.AutoRotate = prevAutoRot prevAutoRot = nil end end
    pcall(K.block, false)
    stopCamera()
    running = false
    K.setStatus("")
    task.delay(0.1, function() K.seqCancel = false end)
end

function S.run(name, opts)
    local d = DEF[name]
    if not d then return false, "tech desconhecida" end
    if running then return false, "já executando" end
    local p = S.getP(name)
    local prog = subst(S.getProg(name), p)
    runToken = runToken + 1
    local token = runToken
    running = true
    K.seqCancel = false
    startCamera()
    K.setStatus("Executando: " .. name)
    task.spawn(function()
        local ok, err = pcall(function()
            for tok in prog:gmatch("[^,]+") do
                tok = tok:gsub("^%s+", ""):gsub("%s+$", "")
                if tok ~= "" then
                    if token ~= runToken then return end
                    step(tok, p, token)
                end
            end
        end)
        if token == runToken then
            stickLoop(false); setShiftLock(false); stopCamera()
            local h = K.getHum()
            if h then pcall(function() h:Move(Vector3.zero, true) end) end
            running = false
            K.setStatus("")
            pcall(K.restoreTouchUI)
        end
        if not ok then
            logResult(name, false, tostring(err))
            K.notify("TechLib", name .. ": " .. tostring(err), 5)
        elseif opts and opts.silent then
            -- sem registro até o usuário marcar sucesso/falha
        end
    end)
    return true
end

function S.mark(name, ok) logResult(name, ok, "manual") end
function S.isRunning() return running end

function S.test(name)
    local e = K.closestEnemy(60)
    if not e then K.notify("TechLib", "Nenhum alvo/dummy por perto.", 4) return false end
    return S.run(name)
end

-- ===================== Gatilhos =====================
local active, m1Count, m1Last = nil, 0, 0
local trigOn = false
local function onAction(id)
    if not active or running or id ~= "M1" then return end
    local trig = DEF[active] and (K.TechLib[active] and K.TechLib[active].trigger or DEF[active].trigger)
    local n = trig and tonumber(trig:match("^m1:(%d+)$"))
    if not n then return end
    if tick() - m1Last > (CFG.TwistedWindow or 1.5) then m1Count = 0 end
    m1Last = tick()
    m1Count = m1Count + 1
    if m1Count >= n then m1Count = 0; S.run(active) end
end
local function onUppercut()
    if not active or running then return end
    local trig = DEF[active] and (K.TechLib[active] and K.TechLib[active].trigger or DEF[active].trigger)
    if trig == "uppercut" then S.run(active) end
end
local animConn, animChar, animLast = nil, nil, 0
local function onOwnAnim(track)
    if not active or running or tick() - animLast < 0.5 then return end
    local trig = DEF[active] and (K.TechLib[active] and K.TechLib[active].trigger or DEF[active].trigger)
    local ids = trig and trig:match("^anim:(.+)$")
    if not ids then return end
    local id = K.animIdOf(track)
    if not id then return end
    for want in ids:gmatch("[^|]+") do
        if want == id then animLast = tick() S.run(active) return end
    end
end
local function bindOwnAnim()
    if animConn then animConn:Disconnect() animConn = nil end
    local h = K.getHum()
    if h then animConn = h.AnimationPlayed:Connect(onOwnAnim) end
end

function S.setTrigger(name, v) entry(name).trigger = (v ~= "" and v) or nil end
function S.getTrigger(name) local e = K.TechLib[name]; return (e and e.trigger) or (DEF[name] and DEF[name].trigger) or "manual" end

function S.setAuto(on, name)
    active = name or active
    if on and not trigOn then
        trigOn = true
        K.setActionHandler("techlib", onAction)
        K.on("UPPERCUT", onUppercut)
        bindOwnAnim()
        animChar = LP.CharacterAdded:Connect(function() task.wait(1) bindOwnAnim() end)
    elseif not on and trigOn then
        trigOn = false
        K.setActionHandler("techlib", function() end)
        K.off("UPPERCUT", onUppercut)
        if animConn then animConn:Disconnect() animConn = nil end
        if animChar then animChar:Disconnect() animChar = nil end
    end
end
function S.setActive(name) active = name; m1Count = 0 end

-- Teclas (PC): hotkey por tech + cancelar de emergência (X)
local keyConn
function S.start()
    if keyConn then return end
    keyConn = UIS.InputBegan:Connect(function(i, gp)
        if gp or i.UserInputType ~= Enum.UserInputType.Keyboard then return end
        if i.KeyCode == Enum.KeyCode.X and running then S.cancel() return end
        for name, e in pairs(K.TechLib) do
            if e.hotkey and Enum.KeyCode[e.hotkey] == i.KeyCode then S.run(name) return end
        end
    end)
end
S.start()

function S.search(q)
    q = tostring(q or ""):lower()
    local out = {}
    for _, n in ipairs(ORDER) do
        if q == "" or n:lower():find(q, 1, true) or DEF[n].cat:lower():find(q, 1, true) then table.insert(out, n) end
    end
    return out
end
function S.byCategory(cat)
    local out = {}
    for _, n in ipairs(ORDER) do if cat == "Todas" or DEF[n].cat == cat then table.insert(out, n) end end
    return out
end
S.CATS = {"Todas", U, DT, MR, GH, MA, SA, OT, EX}

-- ===================== Techs próprias (criar / gravar / salvar) =====================
S.CUSTOM_CAT = "Minhas techs"
table.insert(S.CATS, S.CUSTOM_CAT)

function S.syncCustom()
    for name, e in pairs(K.TechLib) do
        if type(e) == "table" and e.custom and e.prog and not DEF[name] then
            def(name, S.CUSTOM_CAT, "própria", e.desc or "Tech criada por você.", e.prog, e.p or {}, {trigger = e.trigger, custom = true})
        end
    end
end

function S.createCustom(name, prog, trigger)
    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false, "dê um nome" end
    if DEF[name] and not DEF[name].custom then return false, "nome já usado por uma tech padrão" end
    local e = entry(name)
    e.custom, e.prog, e.trigger = true, prog, (trigger ~= "" and trigger) or nil
    e.desc = "Tech criada por você."
    if DEF[name] then DEF[name].prog = prog; DEF[name].trigger = e.trigger
    else def(name, S.CUSTOM_CAT, "própria", e.desc, prog, e.p or {}, {trigger = e.trigger, custom = true}) end
    return true
end

function S.deleteCustom(name)
    local d = DEF[name]
    if not d or not d.custom then return false end
    DEF[name] = nil
    for i, n in ipairs(ORDER) do if n == name then table.remove(ORDER, i) break end end
    K.TechLib[name] = nil
    return true
end

-- Gravador: cada ação sua (M1, skills, dash, counter, ult, block) vira um passo, com as esperas reais
local rec = {on = false, steps = {}, last = 0}
local REC_MAP = {M1 = "m1", Skill1 = "s1", Skill2 = "s2", Skill3 = "s3", Skill4 = "s4", Ult = "ult", Counter = "counter",
    Dash = "dash", DashLeft = "dashL", DashRight = "dashR", DashBack = "dashB"}
local function recPush(st)
    local now = tick()
    if #rec.steps > 0 then
        local gap = math.floor((now - rec.last) * 100 + 0.5) / 100
        if gap >= 0.02 then rec.steps[#rec.steps + 1] = "w:" .. gap end
    end
    rec.steps[#rec.steps + 1] = st
    rec.last = now
end
function S.recStart()
    rec.on, rec.steps, rec.last = true, {}, tick()
    K.setActionHandler("techrec", function(id)
        local st = REC_MAP[id]
        if not st or not rec.on then return end
        recPush(st)
    end)
end
-- Entrada manual (painel de gravação do celular)
function S.recAdd(st) if rec.on and st and st ~= "" then recPush(st) end end
function S.recWait(sec)
    if not rec.on then return end
    rec.steps[#rec.steps + 1] = "w:" .. tostring(sec)
    rec.last = tick()
end
function S.recUndo()
    if not rec.on or #rec.steps == 0 then return end
    table.remove(rec.steps)
    if #rec.steps > 0 and tostring(rec.steps[#rec.steps]):sub(1, 2) == "w:" then table.remove(rec.steps) end
    rec.last = tick()
end
function S.recStop()
    rec.on = false
    K.setActionHandler("techrec", function() end)
    return table.concat(rec.steps, ",")
end
function S.recIsOn() return rec.on end
function S.recCurrent() return table.concat(rec.steps, ",") end

pcall(S.syncCustom)


-- Prévia da trajetória (admin/executor): estima, passo a passo, para onde a tech te leva
function S.previewPath(name)
    local ar = K.mods.arena
    if not ar then return false, "módulo arena ausente" end
    local c = K.getUIClass()
    if c ~= "ADMIN" and c ~= "EXECUTOR" then return false, "só admin/executor" end
    local r = K.getRoot()
    if not r then return false, "sem personagem" end
    local prog = subst(S.getProg(name), S.getP(name))
    local cf = r.CFrame
    local pos = cf.Position
    local pts = {pos}
    local function go(v) pos = pos + v pts[#pts + 1] = pos end
    for tok in prog:gmatch("[^,]+") do
        tok = tok:gsub("^%s+", ""):gsub("%s+$", "")
        local parts = {}
        for w in tok:gmatch("[^:]+") do parts[#parts + 1] = w end
        local op = parts[1]
        local n1, n2 = tonumber(parts[2]), tonumber(parts[3])
        if op == "dash" then go(cf.LookVector * 22)
        elseif op == "dashL" then go(-cf.RightVector * 22)
        elseif op == "dashR" then go(cf.RightVector * 22)
        elseif op == "dashB" then go(-cf.LookVector * 22)
        elseif op == "tback" then go(-cf.LookVector * (n1 or 6))
        elseif op == "fwdtp" then go(cf.LookVector * (n1 or 8))
        elseif op == "sideburst" then go(cf.RightVector * ((n1 or 60) * (n2 or 0.2) * 0.8))
        elseif op == "kyoto" then go(cf.RightVector * (n1 or 8))
        end
    end
    if #pts < 2 then return false, "essa tech não tem passos de deslocamento" end
    ar.drawPath(pts, Color3.fromRGB(80, 200, 255), 6)
    return true, #pts - 1
end

function S.stopAll()
    S.setAuto(false)
    S.setFaceLock(false)
    S.homing(nil)
    if running then S.cancel() end
end
