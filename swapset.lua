-- Kovak HUB v19 - swapset (motor de movesets próprio)
-- Como funciona (entendido do jeito que o jogo toca animações): quando o SEU personagem toca uma animação de golpe (gatilho),
-- o motor para essa animação, toca outra no lugar (começando no ponto que você escolher, na velocidade que escolher)
-- e, se quiser, solta efeitos locais: partículas coloridas nos braços, balão de texto, som, empurrão para frente.
-- Tudo é visual/cliente: o dano e o cooldown continuam sendo os do golpe original, o servidor não sabe da troca.
-- Regras são suas (editáveis na aba Movesets) e ficam salvas. Nada daqui foi testado dentro do Roblox.

local K = shared.Kovak
local S = {}
K.mods.swapset = S

local CFG = K.CFG
local Players = game:GetService("Players")
local RS = game:GetService("RunService")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local LP = Players.LocalPlayer

local DEFAULTS = {SW_On = false, SW_Rules = "", SW_Names = "", SW_Learn = false, SW_BackBtn = false, SW_BackDist = 3.2, SW_BackReturn = true}
for k, v in pairs(DEFAULTS) do if CFG[k] == nil then CFG[k] = v end end
pcall(K.loadConfig)

local conns = {}
local function bind(name, signal, fn)
    if conns[name] then conns[name]:Disconnect() end
    conns[name] = signal:Connect(fn)
end
local function unbind(name)
    if conns[name] then conns[name]:Disconnect() conns[name] = nil end
end

-- ===================== Regras =====================
S.COLOR_NAMES = {"nenhum", "azul", "vermelho", "roxo", "verde", "dourado", "branco"}
local COLORS = {
    azul = Color3.fromRGB(70, 130, 255), vermelho = Color3.fromRGB(235, 50, 60), roxo = Color3.fromRGB(160, 80, 255),
    verde = Color3.fromRGB(70, 230, 120), dourado = Color3.fromRGB(255, 205, 70), branco = Color3.fromRGB(245, 245, 255),
}

-- Modelos para começar (IDs que o hub já conhece do jogo; mude à vontade). Não confirmados no jogo.
S.PRESETS = {
    ["Modelo: M4 estilo Twisted"] = {trigger = "10469643643", replace = "13294471966", start = 0, speed = 1, color = "azul", text = "", killOthers = true},
    ["Modelo: M3 estilo queda"] = {trigger = "10469639222", replace = "13295919399", start = 0, speed = 1, color = "vermelho", text = "", killOthers = true},
    ["Modelo em branco"] = {trigger = "", replace = "", start = 0, speed = 1, color = "nenhum", text = "", killOthers = true},
}

local rules = {}
local function loadRules()
    local ok, t = pcall(function() return HttpService:JSONDecode(CFG.SW_Rules) end)
    rules = (ok and type(t) == "table") and t or {}
end
local function saveRules()
    local ok, js = pcall(function() return HttpService:JSONEncode(rules) end)
    if ok then CFG.SW_Rules = js pcall(K.saveConfig) end
end
loadRules()

local function clean(r)
    local out = {}
    out.name = tostring(r.name or "regra")
    out.trigger = tostring(r.trigger or ""):gsub("%D", "")
    out.replace = tostring(r.replace or ""):gsub("%D", "")
    out.start = tonumber(r.start) or 0
    out.speed = tonumber(r.speed) or 1
    out.dur = tonumber(r.dur) or 0
    out.text = tostring(r.text or "")
    out.color = COLORS[r.color] and r.color or "nenhum"
    out.sound = tostring(r.sound or ""):gsub("%D", "")
    out.push = tonumber(r.push) or 0
    out.pushDur = math.max(0.05, tonumber(r.pushDur) or 0.5)
    out.hold = tonumber(r.hold) or 0
    out.killOthers = r.killOthers ~= false
    out.on = r.on ~= false
    return out
end

function S.listNames()
    local l = {}
    for _, r in ipairs(rules) do l[#l + 1] = r.name end
    return l
end
function S.getRule(name)
    for _, r in ipairs(rules) do if r.name == name then return r end end
end
function S.addRule(r)
    local c = clean(r)
    if c.trigger == "" then return false, "informe o ID da animação gatilho" end
    if c.replace == "" and c.text == "" and c.color == "nenhum" and c.sound == "" and c.push == 0 then
        return false, "a regra não faz nada: coloque animação, texto, cor, som ou empurrão"
    end
    for i, old in ipairs(rules) do
        if old.name == c.name then rules[i] = c saveRules() return true end
    end
    rules[#rules + 1] = c
    saveRules()
    return true
end
function S.removeRule(name)
    for i, r in ipairs(rules) do
        if r.name == name then table.remove(rules, i) saveRules() return true end
    end
    return false
end
function S.setRuleOn(name, on)
    local r = S.getRule(name)
    if r then r.on = on saveRules() end
end

-- ===================== Efeitos locais (feitos por nós) =====================
local function arms(ch)
    return {ch:FindFirstChild("Left Arm") or ch:FindFirstChild("LeftHand"), ch:FindFirstChild("Right Arm") or ch:FindFirstChild("RightHand")}
end

local function burst(ch, color, secs)
    for _, a in ipairs(arms(ch)) do
        if a then
            local att = Instance.new("Attachment")
            att.Parent = a
            local pe = Instance.new("ParticleEmitter")
            pe.Color = ColorSequence.new(color)
            pe.LightEmission = 0.8
            pe.Rate = 70
            pe.Lifetime = NumberRange.new(0.3, 0.6)
            pe.Speed = NumberRange.new(2, 6)
            pe.SpreadAngle = Vector2.new(180, 180)
            pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0)})
            pe.Parent = att
            task.delay(secs, function() pe.Enabled = false end)
            Debris:AddItem(att, secs + 0.8)
        end
    end
end

local function bubble(ch, text, color)
    local head = ch:FindFirstChild("Head")
    if not head or text == "" then return end
    local bb = Instance.new("BillboardGui")
    bb.Size = UDim2.fromOffset(220, 40)
    bb.StudsOffset = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true
    bb.Parent = head
    local l = Instance.new("TextLabel")
    l.Size = UDim2.fromScale(1, 1)
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.GothamBlack
    l.TextSize = 20
    l.TextColor3 = color or Color3.new(1, 1, 1)
    l.TextStrokeTransparency = 0.3
    l.Text = text
    l.Parent = bb
    task.delay(1.2, function()
        for i = 1, 10 do
            if not l.Parent then return end
            l.TextTransparency = i / 10
            l.TextStrokeTransparency = 0.3 + i * 0.07
            task.wait(0.03)
        end
        bb:Destroy()
    end)
    Debris:AddItem(bb, 2.5)
end

local function playSound(ch, id)
    if id == "" then return end
    local s = Instance.new("Sound")
    s.SoundId = "rbxassetid://" .. id
    s.Volume = 1
    s.Parent = ch:FindFirstChild("Head") or K.getRoot()
    s:Play()
    Debris:AddItem(s, 10)
end

local function pushFwd(root, studs, dur)
    task.spawn(function()
        local t = 0
        while t < dur do
            local dt = RS.Heartbeat:Wait()
            t = t + dt
            if not root.Parent then return end
            root.CFrame = root.CFrame + root.CFrame.LookVector * (studs * dt / dur)
        end
    end)
end

local function holdStill(root, secs)
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bv.Velocity = Vector3.zero
    bv.Parent = root
    Debris:AddItem(bv, secs)
end

-- ===================== Motor =====================
local lastId
function S.lastLearned() return lastId end

local function apply(rule, orig)
    local ch = LP.Character
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    local root = K.getRoot()
    if not h or not root then return end
    pcall(function() orig:Stop(0) end)
    if rule.killOthers then
        for _, t in ipairs(h:GetPlayingAnimationTracks()) do
            if t ~= orig and t.Priority ~= Enum.AnimationPriority.Core and t.Priority.Value >= 2 then
                pcall(function() t:Stop(0) end)
            end
        end
    end
    if rule.replace ~= "" then
        local an = Instance.new("Animation")
        an.Name = "KovakSwap"
        an.AnimationId = "rbxassetid://" .. rule.replace
        local loader = h:FindFirstChildOfClass("Animator") or h
        local ok, tr = pcall(function() return loader:LoadAnimation(an) end)
        if ok and tr then
            tr.Priority = Enum.AnimationPriority.Action4
            tr:Play(0.05, 1, 0)
            tr.TimePosition = math.max(0, rule.start)
            tr:AdjustSpeed(rule.speed)
            if rule.dur > 0 then task.delay(rule.dur, function() pcall(function() tr:Stop(0.1) end) end) end
        else
            K.notify("Moveset", "Não consegui carregar a animação " .. rule.replace, 3)
        end
    end
    local col = COLORS[rule.color]
    if col then burst(ch, col, 1.5) end
    bubble(ch, rule.text, col)
    playSound(ch, rule.sound)
    if rule.push ~= 0 then pushFwd(root, rule.push, rule.pushDur) end
    if rule.hold > 0 then holdStill(root, rule.hold) end
end

local function hook(c)
    local h = c:WaitForChild("Humanoid", 5)
    if not h then return end
    bind("sw_anim", h.AnimationPlayed, function(track)
        local okA, an = pcall(function() return track.Animation end)
        if okA and an and an.Name == "KovakSwap" then return end
        local id = K.animIdOf(track)
        if not id then return end
        if CFG.SW_Learn and id ~= lastId then
            lastId = id
            local okL, len = pcall(function() return track.Length end)
            K.notify("Animação " .. id, "duração " .. (okL and string.format("%.2f", len) or "?") .. "s", 2)
        end
        for _, r in ipairs(rules) do
            if r.on ~= false and r.trigger == id then
                task.spawn(apply, r, track)
                break
            end
        end
    end)
end

function S.setEngine(on)
    CFG.SW_On = on
    unbind("sw_anim") unbind("sw_char") unbind("sw_names")
    if not on and not CFG.SW_Learn then return end
    if LP.Character then task.spawn(hook, LP.Character) end
    bind("sw_char", LP.CharacterAdded, function(c) task.wait(0.5) hook(c) end)
end

function S.setLearn(on)
    CFG.SW_Learn = on
    if on then
        if LP.Character then task.spawn(hook, LP.Character) end
        bind("sw_char", LP.CharacterAdded, function(c) task.wait(0.5) hook(c) end)
    elseif not CFG.SW_On then
        unbind("sw_anim") unbind("sw_char")
    end
end

-- ===================== Nomes da hotbar =====================
local function names()
    local out = {}
    for w in (tostring(CFG.SW_Names or "") .. "|"):gmatch("([^|]*)|") do out[#out + 1] = w end
    return out
end
function S.getNames() return names() end
function S.setNames(list)
    local t = {}
    for i = 1, 4 do t[i] = tostring(list[i] or ""):gsub("|", "") end
    CFG.SW_Names = table.concat(t, "|")
    pcall(K.saveConfig)
    S.applyNames()
end
function S.applyNames()
    local pg = LP:FindFirstChildOfClass("PlayerGui")
    local hot = pg and pg:FindFirstChild("Hotbar")
    hot = hot and hot:FindFirstChild("Backpack")
    hot = hot and hot:FindFirstChild("Hotbar")
    if not hot then return false end
    local nm = names()
    for i = 1, 4 do
        if nm[i] and nm[i] ~= "" then
            local slot = hot:FindFirstChild(tostring(i))
            local base = slot and slot:FindFirstChild("Base")
            local tn = base and base:FindFirstChild("ToolName")
            if tn then tn.Text = nm[i] end
        end
    end
    return true
end
local nameAcc = 0
RS.Heartbeat:Connect(function(dt)
    nameAcc = nameAcc + dt
    if nameAcc < 1 then return end
    nameAcc = 0
    if CFG.SW_Names and CFG.SW_Names:gsub("|", "") ~= "" then pcall(S.applyNames) end
end)

-- ===================== Botão: golpe pelas costas =====================
local function nearestRoot()
    local me = K.getRoot()
    if not me then return nil end
    local best, bd
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local r = p.Character:FindFirstChild("HumanoidRootPart")
            local h = p.Character:FindFirstChildOfClass("Humanoid")
            if r and h and h.Health > 0 then
                local d = (r.Position - me.Position).Magnitude
                if not bd or d < bd then best, bd = r, d end
            end
        end
    end
    return best
end

function S.backstab()
    local me, er = K.getRoot(), nearestRoot()
    if not me or not er then return end
    local home = me.CFrame
    local spot = (er.CFrame * CFrame.new(0, 0, CFG.SW_BackDist or 3.2)).Position
    me.CFrame = CFrame.lookAt(spot, Vector3.new(er.Position.X, spot.Y, er.Position.Z))
    task.wait(0.05)
    if not K.useTool("Normal Punch") then K.m1() end
    if CFG.SW_BackReturn then
        task.delay(0.45, function()
            local m = K.getRoot()
            if m then m.CFrame = home end
        end)
    end
end

function S.setBackBtn(on)
    CFG.SW_BackBtn = on
    local ar = K.mods.arena
    if not ar or not ar.mkBtn then return end
    if not on then
        local g = K.getGuiParent():FindFirstChild("KovakArenaHUD")
        local b = g and g:FindFirstChild("KovakBackBtn")
        if b then b:Destroy() end
        return
    end
    ar.mkBtn("KovakBackBtn", "PELAS\nCOSTAS", UDim2.new(1, -100, 0.5, 6), 82, 62, function() S.backstab() end)
end

-- ===================== Registro para a UI =====================
S.FEATURES = {
    {"SW_On", "Motor de troca de animações", "Animation swap engine", S.setEngine, "Liga as regras criadas abaixo (gatilho → animação nova + efeitos)."},
    {"SW_Learn", "Modo aprender (mostra IDs ao golpear)", "Learn mode (shows IDs on attack)", S.setLearn, "Cada animação nova que você tocar aparece numa notificação; use 'usar último ID'."},
    {"SW_BackBtn", "Botão: golpe pelas costas", "Button: backstab", S.setBackBtn, "Teleporta atrás do mais próximo, golpeia e volta."},
}

function S.reapply()
    if CFG.SW_On then S.setEngine(true) end
    if CFG.SW_Learn then S.setLearn(true) end
    if CFG.SW_BackBtn then S.setBackBtn(true) end
end

function S.stopAll()
    S.setEngine(false)
    S.setLearn(false)
    S.setBackBtn(false)
    for n in pairs(conns) do unbind(n) end
end
