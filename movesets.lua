-- Kovak HUB v19 - movesets
-- Movesets VISUAIS (Sukuna, Gojo, Saitama) com 3 habilidades + ULT e barra de ult.
-- O visual é local; o DANO vem de ações reais do jogo (M1/golpes/ult gravados na Calibração). Quem usa o hub (PREMIUM+) e liga "Ver VFX de
-- outros" vê os seus efeitos por mensagem (KOVAK_V19:MOVE:<set>_<n>:<sender>).
-- Botões na tela (funcionam no celular) + teclas Z X C V (PC).

local K = shared.Kovak
local S = {}
K.mods.movesets = S

local RS = K.Services.RunService
local WS = K.Services.Workspace
local UIS = K.Services.UserInputService
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local function c3(r, g, b) return Color3.fromRGB(r, g, b) end

S.SETS = {
    sukuna = {label = "Sukuna", color = c3(220, 30, 40), names = {"Corte", "Desmantelar", "Santuário Maligno"}},
    gojo = {label = "Gojo", color = c3(110, 130, 255), names = {"Azul", "Vermelho", "Roxo Oco"}},
    saitama = {label = "Saitama", color = c3(255, 230, 120), names = {"Soco Normal", "Socos em Série", "Soco Sério"}},
}
S.ORDER = {"sukuna", "gojo", "saitama"}
local COOLDOWN = {6, 9, 14}
local ULT_NEED = 100

local current = "sukuna"
local ultCharge = 0
local cd = {0, 0, 0}
local gui, barFill, ultBtn, skillBtns, titleLbl
local chargeConn, animConn, keyConn

-- ---------------------------------------------------------------- helpers visuais
local function part(parent, size, color, shape, mat)
    local p = Instance.new("Part")
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
    p.Size, p.Color = size, color
    p.Material = mat or Enum.Material.Neon
    if shape then p.Shape = shape end
    p.Parent = parent
    return p
end

local function tween(obj, t, props, style)
    local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function shake(power, seconds)
    local hum = K.getHum()
    if not hum then return end
    task.spawn(function()
        local t0 = os.clock()
        while os.clock() - t0 < seconds do
            hum.CameraOffset = Vector3.new((math.random() - 0.5) * power, (math.random() - 0.5) * power, 0)
            task.wait()
        end
        hum.CameraOffset = Vector3.zero
    end)
end

local function flash(color, seconds)
    if not gui then return end
    local f = Instance.new("Frame")
    f.Size = UDim2.fromScale(1, 1)
    f.BackgroundColor3 = color
    f.BackgroundTransparency = 0.25
    f.BorderSizePixel = 0
    f.ZIndex = 50
    f.Parent = gui
    tween(f, seconds, {BackgroundTransparency = 1})
    Debris:AddItem(f, seconds + 0.1)
end

local function ring(folder, cf, color, grow, t)
    local w = part(folder, Vector3.new(0.5, 4, 4), color, Enum.PartType.Cylinder)
    w.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
    w.Transparency = 0.2
    tween(w, t or 0.8, {Size = Vector3.new(0.5, grow, grow), Transparency = 1})
    Debris:AddItem(w, (t or 0.8) + 0.1)
end

local function slash(folder, origin, dir, len, color, width)
    local s = part(folder, Vector3.new(width or 0.3, width or 0.3, len), color)
    s.CFrame = CFrame.lookAt(origin + dir * len / 2, origin + dir * len)
    tween(s, 0.35, {Transparency = 1, Size = Vector3.new(0.05, 0.05, len * 1.2)})
    Debris:AddItem(s, 0.4)
end

-- ---------------------------------------------------------------- efeitos por moveset
local FX = {}

FX.sukuna = {
    function(char, root, folder) -- Corte: 3 cortes em leque à frente
        local fwd = root.CFrame.LookVector
        for i = -1, 1 do
            local d = (CFrame.fromAxisAngle(Vector3.yAxis, i * 0.35) * CFrame.lookAt(Vector3.zero, fwd)).LookVector
            slash(folder, root.Position + Vector3.new(0, 1, 0) + d * 2, d, 22, c3(255, 40, 40), 0.35)
        end
        ring(folder, root.CFrame * CFrame.new(0, 0, -6), c3(255, 40, 40), 18, 0.5)
    end,
    function(char, root, folder) -- Desmantelar: chuva de cortes numa área
        for _ = 1, 26 do
            task.delay(math.random() * 0.5, function()
                local p = root.Position + root.CFrame.LookVector * 18 + Vector3.new((math.random() - 0.5) * 30, math.random() * 12, (math.random() - 0.5) * 30)
                local d = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
                slash(folder, p, d, 10 + math.random() * 10, math.random() < 0.5 and c3(255, 30, 30) or c3(20, 0, 0), 0.25)
            end)
        end
        shake(0.5, 0.6)
    end,
    function(char, root, folder) -- Santuário Maligno (ULT): domo escuro + cortes por 4s
        local dome = part(folder, Vector3.new(4, 4, 4), c3(30, 0, 5), Enum.PartType.Ball)
        dome.Position = root.Position
        dome.Transparency = 0.45
        tween(dome, 0.8, {Size = Vector3.new(90, 90, 90)})
        local light = Instance.new("PointLight", dome)
        light.Color, light.Range, light.Brightness = c3(255, 30, 30), 60, 4
        local shrine = part(folder, Vector3.new(8, 1, 8), c3(20, 0, 0), nil, Enum.Material.Slate)
        shrine.Position = root.Position + Vector3.new(0, 14, 0)
        shrine.Transparency = 0.1
        shake(0.8, 4)
        flash(c3(120, 0, 0), 0.6)
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 4 do
                for _ = 1, 4 do
                    local p = root.Position + Vector3.new((math.random() - 0.5) * 70, math.random() * 30, (math.random() - 0.5) * 70)
                    slash(folder, p, Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit, 18, c3(255, 20, 20), 0.3)
                end
                task.wait(0.07)
            end
            tween(dome, 0.6, {Transparency = 1})
            tween(shrine, 0.6, {Transparency = 1})
        end)
    end,
}

FX.gojo = {
    function(char, root, folder) -- Azul: esfera que puxa para o centro
        local orb = part(folder, Vector3.new(5, 5, 5), c3(60, 110, 255), Enum.PartType.Ball)
        orb.Position = root.Position + root.CFrame.LookVector * 16 + Vector3.new(0, 2, 0)
        local l = Instance.new("PointLight", orb) l.Color, l.Range, l.Brightness = c3(80, 130, 255), 40, 4
        task.spawn(function()
            local t0 = os.clock()
            while os.clock() - t0 < 1.6 do
                ring(folder, CFrame.new(orb.Position) * CFrame.Angles(math.random() * 3, math.random() * 3, 0), c3(120, 170, 255), 26, 0.45)
                task.wait(0.12)
            end
            tween(orb, 0.3, {Size = Vector3.new(0.5, 0.5, 0.5), Transparency = 1})
        end)
    end,
    function(char, root, folder) -- Vermelho: bola que dispara e explode
        local orb = part(folder, Vector3.new(4, 4, 4), c3(255, 40, 40), Enum.PartType.Ball)
        local dir = root.CFrame.LookVector
        orb.Position = root.Position + dir * 4 + Vector3.new(0, 2, 0)
        local target = orb.Position + dir * 55
        tween(orb, 0.35, {Position = target}, Enum.EasingStyle.Linear).Completed:Connect(function()
            tween(orb, 0.5, {Size = Vector3.new(34, 34, 34), Transparency = 1})
            ring(folder, CFrame.new(target), c3(255, 60, 60), 70, 0.7)
            shake(0.7, 0.5)
        end)
        Debris:AddItem(orb, 1.2)
    end,
    function(char, root, folder) -- Roxo Oco (ULT): azul + vermelho se fundem e varrem tudo à frente
        local fwd = root.CFrame.LookVector
        local base = root.Position + Vector3.new(0, 3, 0)
        local blue = part(folder, Vector3.new(6, 6, 6), c3(70, 120, 255), Enum.PartType.Ball)
        local red = part(folder, Vector3.new(6, 6, 6), c3(255, 50, 50), Enum.PartType.Ball)
        blue.Position, red.Position = base + root.CFrame.RightVector * 6 + fwd * 5, base - root.CFrame.RightVector * 6 + fwd * 5
        task.spawn(function()
            tween(blue, 0.7, {Position = base + fwd * 8})
            tween(red, 0.7, {Position = base + fwd * 8})
            task.wait(0.75)
            blue:Destroy() red:Destroy()
            local purple = part(folder, Vector3.new(26, 26, 26), c3(170, 60, 255), Enum.PartType.Ball)
            purple.Position = base + fwd * 8
            local l = Instance.new("PointLight", purple) l.Color, l.Range, l.Brightness = c3(180, 80, 255), 70, 6
            flash(c3(120, 40, 200), 0.5)
            shake(1, 1.4)
            local t0 = os.clock()
            while os.clock() - t0 < 1.3 do
                purple.Position = purple.Position + fwd * 3.2
                ring(folder, CFrame.new(purple.Position), c3(200, 120, 255), 60, 0.5)
                task.wait()
            end
            tween(purple, 0.5, {Size = Vector3.new(120, 120, 120), Transparency = 1})
            ring(folder, CFrame.new(purple.Position), c3(190, 90, 255), 200, 1)
        end)
    end,
}

FX.saitama = {
    function(char, root, folder) -- Soco Normal
        ring(folder, root.CFrame * CFrame.new(0, 0, -5) * CFrame.Angles(math.pi / 2, 0, 0), c3(255, 255, 255), 24, 0.45)
        slash(folder, root.Position + Vector3.new(0, 1, 0), root.CFrame.LookVector, 26, c3(255, 255, 255), 1.2)
    end,
    function(char, root, folder) -- Socos em série
        for i = 1, 9 do
            task.delay(i * 0.07, function()
                ring(folder, root.CFrame * CFrame.new((math.random() - 0.5) * 5, math.random() * 3, -4 - i) * CFrame.Angles(math.pi / 2, 0, 0), c3(255, 240, 200), 20, 0.4)
            end)
        end
        shake(0.4, 0.7)
    end,
    function(char, root, folder) -- Soco Sério (ULT): clarão + onda gigante
        flash(c3(255, 255, 255), 0.9)
        shake(1.2, 1.2)
        ring(folder, root.CFrame * CFrame.new(0, -2.5, 0), c3(255, 255, 255), 260, 1.2)
        ring(folder, root.CFrame * CFrame.new(0, 0, -10) * CFrame.Angles(math.pi / 2, 0, 0), c3(255, 255, 200), 140, 1)
        slash(folder, root.Position + Vector3.new(0, 1, 0), root.CFrame.LookVector, 160, c3(255, 255, 255), 6)
    end,
}

local function render(char, setId, n)
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local fx = FX[setId] and FX[setId][n]
    if not root or not fx then return end
    local folder = Instance.new("Folder")
    folder.Name = "KovakMoveFX"
    folder.Parent = WS
    Debris:AddItem(folder, 8)
    local ok, err = pcall(fx, char, root, folder)
    if not ok then K.log("moveset fx: " .. tostring(err)) end
end

-- ---------------------------------------------------------------- uso, ult e barra
local function updateBar()
    if not barFill then return end
    local f = math.clamp(ultCharge / ULT_NEED, 0, 1)
    tween(barFill, 0.15, {Size = UDim2.new(f, 0, 1, 0)})
    barFill.BackgroundColor3 = f >= 1 and c3(255, 230, 90) or S.SETS[current].color
    if ultBtn then
        ultBtn.Text = f >= 1 and ("ULT: " .. S.SETS[current].names[3]) or string.format("ULT %d%%", math.floor(f * 100))
    end
end

function S.addCharge(v)
    ultCharge = math.clamp(ultCharge + v, 0, ULT_NEED)
    updateBar()
end

-- Dano REAL: cada golpe do moveset vira ações do próprio jogo (M1, golpes 1-4, ult gravados na
-- Calibração). O efeito visual é só enfeite; quem causa o dano é o jogo, então ele registra de verdade.
local REAL = {
    sukuna = {
        {{"go"}, {"skill", 1}, {"m1", 2, 0.12}},
        {{"go"}, {"skill", 2}, {"wait", 0.25}, {"m1", 3, 0.1}},
        {{"go"}, {"ult"}, {"wait", 0.3}, {"m1", 12, 0.12}},
    },
    gojo = {
        {{"go"}, {"skill", 3}, {"m1", 1, 0}},
        {{"go"}, {"skill", 2}, {"m1", 2, 0.1}},
        {{"go"}, {"ult"}, {"m1", 8, 0.15}},
    },
    saitama = {
        {{"go"}, {"m1", 2, 0.1}},
        {{"go"}, {"m1", 10, 0.07}},
        {{"go"}, {"skill", 4}, {"ult"}, {"m1", 6, 0.1}},
    },
}

local function goTo(e)
    local root = K.getRoot()
    if not root or not e or not e.root or not e.root.Parent then return false end
    local look = e.root.CFrame.LookVector
    local fl = Vector3.new(look.X, 0, look.Z)
    fl = fl.Magnitude > 0.1 and fl.Unit or Vector3.new(0, 0, -1)
    local pos = e.root.Position - fl * 3.2
    pos = Vector3.new(pos.X, e.root.Position.Y, pos.Z)
    root.CFrame = CFrame.lookAt(pos, Vector3.new(e.root.Position.X, pos.Y, e.root.Position.Z))
    root.AssemblyLinearVelocity = Vector3.zero
    return true
end

local function realMove(set, n)
    local plan = REAL[set] and REAL[set][n]
    if not plan or not CFG.MoveReal then return end
    local e = K.closestEnemy(CFG.MoveRange or 60)
    if not e then return end
    task.spawn(function()
        K.actionBusyUntil = tick() + 2
        for _, st in ipairs(plan) do
            local kind = st[1]
            if kind == "go" then goTo(e)
            elseif kind == "skill" then K.skill(st[2])
            elseif kind == "ult" then K.ult()
            elseif kind == "wait" then task.wait(st[2])
            elseif kind == "m1" then
                for _ = 1, st[2] do
                    local root = K.getRoot()
                    if root and e.root.Parent and (root.Position - e.root.Position).Magnitude > 5 then goTo(e) end
                    K.m1()
                    if st[3] and st[3] > 0 then task.wait(st[3]) end
                end
            end
        end
    end)
end

function S.use(n)
    if n == 3 and ultCharge < ULT_NEED then
        K.notify("Movesets", string.format("Ult carregando: %d%%", math.floor(ultCharge)), 2)
        return
    end
    if n < 3 and tick() < cd[n] then return end
    if n < 3 then cd[n] = tick() + COOLDOWN[n] else ultCharge = 0 updateBar() end
    render(LP.Character, current, n)
    realMove(current, n)
    K.broadcastMessage("MOVE:" .. current .. "_" .. n)
end

local function handleRemote(sender, data)
    if not CFG.SukunaVFX then return end
    local setId, n = tostring(data):match("^(%a+)_(%d)$")
    n = tonumber(n)
    local plr = Players:FindFirstChild(sender)
    if setId and n and plr and plr.Character then render(plr.Character, setId, n) end
end
K.on("MOVE", handleRemote)

-- ---------------------------------------------------------------- interface (botões na tela)
local function refreshLabels()
    local set = S.SETS[current]
    if titleLbl then titleLbl.Text = set.label end
    for i, b in ipairs(skillBtns or {}) do
        b.Text = set.names[i]
        b.BackgroundColor3 = c3(30, 22, 52)
    end
    updateBar()
end

function S.setMoveset(id)
    if S.SETS[id] then
        current = id
        ultCharge = 0
        refreshLabels()
    end
end

function S.show(on)
    if gui then gui:Destroy() gui = nil end
    if chargeConn then chargeConn:Disconnect() chargeConn = nil end
    if animConn then animConn:Disconnect() animConn = nil end
    if keyConn then keyConn:Disconnect() keyConn = nil end
    CFG.Movesets = on and true or false
    if not on then return end
    gui = Instance.new("ScreenGui")
    gui.Name = "KovakMovesets"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 20
    gui.Parent = K.getGuiParent()

    local panel = Instance.new("Frame")
    panel.Size = UDim2.fromOffset(230, 190)
    panel.Position = UDim2.new(1, -240, 1, -250)
    panel.BackgroundColor3 = c3(16, 12, 28)
    panel.BackgroundTransparency = 0.15
    panel.Parent = gui
    Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke", panel)
    st.Color, st.Thickness = c3(139, 92, 246), 1.5

    titleLbl = Instance.new("TextLabel")
    titleLbl.Size = UDim2.new(1, -16, 0, 22)
    titleLbl.Position = UDim2.fromOffset(8, 4)
    titleLbl.BackgroundTransparency = 1
    titleLbl.Font = Enum.Font.GothamBold
    titleLbl.TextSize = 15
    titleLbl.TextColor3 = c3(245, 242, 255)
    titleLbl.TextXAlignment = Enum.TextXAlignment.Left
    titleLbl.Parent = panel

    local nextBtn = Instance.new("TextButton")
    nextBtn.Size = UDim2.fromOffset(60, 20)
    nextBtn.Position = UDim2.new(1, -66, 0, 5)
    nextBtn.BackgroundColor3 = c3(60, 40, 110)
    nextBtn.Text = "trocar"
    nextBtn.Font = Enum.Font.Gotham
    nextBtn.TextSize = 12
    nextBtn.TextColor3 = c3(230, 220, 255)
    nextBtn.Parent = panel
    Instance.new("UICorner", nextBtn).CornerRadius = UDim.new(0, 6)
    nextBtn.MouseButton1Click:Connect(function()
        local i = table.find(S.ORDER, current) or 1
        S.setMoveset(S.ORDER[i % #S.ORDER + 1])
    end)

    skillBtns = {}
    for i = 1, 2 do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(104, 40)
        b.Position = UDim2.fromOffset(8 + (i - 1) * 112, 32)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.TextColor3 = c3(245, 242, 255)
        b.TextWrapped = true
        b.Parent = panel
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(function() S.use(i) end)
        skillBtns[i] = b
    end

    local barBack = Instance.new("Frame")
    barBack.Size = UDim2.new(1, -16, 0, 16)
    barBack.Position = UDim2.fromOffset(8, 84)
    barBack.BackgroundColor3 = c3(30, 24, 50)
    barBack.Parent = panel
    Instance.new("UICorner", barBack).CornerRadius = UDim.new(1, 0)
    barFill = Instance.new("Frame")
    barFill.Size = UDim2.new(0, 0, 1, 0)
    barFill.BackgroundColor3 = S.SETS[current].color
    barFill.BorderSizePixel = 0
    barFill.Parent = barBack
    Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

    ultBtn = Instance.new("TextButton")
    ultBtn.Size = UDim2.new(1, -16, 0, 56)
    ultBtn.Position = UDim2.fromOffset(8, 112)
    ultBtn.BackgroundColor3 = c3(90, 40, 170)
    ultBtn.Font = Enum.Font.GothamBlack
    ultBtn.TextSize = 15
    ultBtn.TextColor3 = c3(255, 255, 255)
    ultBtn.TextWrapped = true
    ultBtn.Parent = panel
    Instance.new("UICorner", ultBtn).CornerRadius = UDim.new(0, 10)
    ultBtn.MouseButton1Click:Connect(function() S.use(3) end)

    refreshLabels()

    -- carga da barra: tempo + ataques seus (animações de ataque aprendidas) + dash/ult usados
    chargeConn = RS.Heartbeat:Connect(function(dt)
        if ultCharge < ULT_NEED then S.addCharge(dt * (CFG.UltChargeRate or 3)) end
    end)
    local function hookChar(char)
        if animConn then animConn:Disconnect() animConn = nil end
        local hum = char:WaitForChild("Humanoid", 10)
        local animator = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 10))
        if not animator then return end
        animConn = animator.AnimationPlayed:Connect(function(track)
            local id = K.animIdOf(track)
            if id and K.ATTACK_ANIMS[id] then S.addCharge(CFG.UltChargePerHit or 4) end
        end)
    end
    if LP.Character then task.spawn(hookChar, LP.Character) end

    keyConn = UIS.InputBegan:Connect(function(input, gp)
        if gp then return end
        local k = input.KeyCode
        if k == Enum.KeyCode.Z then S.use(1)
        elseif k == Enum.KeyCode.X then S.use(2)
        elseif k == Enum.KeyCode.V then S.use(3) end
    end)
end

function S.stopAll()
    S.show(false)
end

return S
