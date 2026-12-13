-- Kovak HUB v19 - extras
-- Assistentes de combate e ferramentas: Dash Assist, Camlock, Side Dodge, Target HUD, Radar,
-- Tracers, Damage Numbers, Streamer Mode, Auto Rejoin, Auto Taunt e botão de pânico.
-- Inspirado nas funções que os hubs de TSB anunciam (Camlock, Auto Dash, Loop Dash...). Nada
-- aqui usa dados de jogo inventados: o que depende do jogo usa os comandos gravados na Calibração.

local K = shared.Kovak
local S = {}
K.mods.extras = S

local RS = K.Services.RunService
local WS = K.Services.Workspace
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP
local GuiService = game:GetService("GuiService")
local TeleportService = K.Services.TeleportService or game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local function c3(r, g, b) return Color3.fromRGB(r, g, b) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- ====================================================================================
-- Câmera: um único BindToRenderStep resolve Camlock e o lock do Dash Assist
-- ====================================================================================
local CAM_NAME = "KovakCamLock"
local camBound = false
local camlockTarget
local assist = nil -- {untilT, look, orig, restoreUntil}

local function setCamLook(c, look, alpha)
    local pos = c.CFrame.Position
    local target = CFrame.lookAt(pos, pos + look)
    c.CFrame = alpha >= 1 and target or c.CFrame:Lerp(target, alpha)
end

local function camStep()
    local c = WS.CurrentCamera
    if not c then return end
    local now = os.clock()
    if assist then
        if now < assist.untilT then
            setCamLook(c, assist.look, 1)
            return
        elseif now < assist.restoreUntil then
            local f = 1 - (assist.restoreUntil - now) / 0.2
            setCamLook(c, assist.look:Lerp(assist.orig, f).Unit, 1)
            return
        else
            assist = nil
        end
    end
    if CFG.Camlock then
        local root = K.getRoot()
        if not root then return end
        local valid = false
        if camlockTarget and camlockTarget.char.Parent and camlockTarget.hum and camlockTarget.hum.Health > 0 then
            local r = K.getRoot(camlockTarget.char)
            valid = r and (r.Position - root.Position).Magnitude <= CFG.CamlockRange * 1.3
        end
        if not valid then camlockTarget = K.closestEnemy(CFG.CamlockRange) end
        if camlockTarget then
            local r = K.getRoot(camlockTarget.char)
            if r then
                local aim = r.Position + r.AssemblyLinearVelocity * (CFG.CamlockLead or 0)
                local pos = c.CFrame.Position
                local look = (aim - pos)
                if look.Magnitude > 0.5 then setCamLook(c, look.Unit, math.clamp(CFG.CamlockSmooth, 0.05, 1)) end
            end
        end
    end
end

local function ensureCam()
    if camBound then return end
    camBound = true
    RS:BindToRenderStep(CAM_NAME, Enum.RenderPriority.Camera.Value + 2, camStep)
end

local function releaseCamIfIdle()
    if camBound and not CFG.Camlock and not assist then
        pcall(function() RS:UnbindFromRenderStep(CAM_NAME) end)
        camBound = false
    end
end

function S.setCamlock(on)
    CFG.Camlock = on and true or false
    camlockTarget = nil
    if on then ensureCam() else releaseCamIfIdle() end
end

-- ====================================================================================
-- Dash Assist: ao detectar o dash do jogo, vira o personagem E a câmera (funciona com
-- shiftlock) para o inimigo mais próximo. Side dash: o lado do dash aponta para o inimigo.
-- ====================================================================================
local function rotateY(v, deg)
    return CFrame.fromAxisAngle(Vector3.yAxis, math.rad(deg)):VectorToWorldSpace(v)
end

local function onDash(kind)
    if not CFG.DashAssist or K.voidTrapActive then return end
    local side = (kind == "left" or kind == "right")
    if side and not CFG.DashAssistSide then return end
    if kind == "front" and not CFG.DashAssistFront then return end
    if not side and kind ~= "front" then return end
    local root = K.getRoot()
    local e = root and K.closestEnemy(CFG.DashAssistRange)
    if not root or not e then return end
    local dir = flat(e.root.Position - root.Position)
    if dir.Magnitude < 0.5 then return end
    dir = dir.Unit
    local face = dir
    if side then
        local a = 90 - (CFG.DashAssistAngle or 0)
        face = rotateY(dir, kind == "left" and -a or a)
    end
    root.CFrame = CFrame.lookAt(root.Position, root.Position + face)
    local c = WS.CurrentCamera
    if c then
        local orig = c.CFrame.LookVector
        local y = orig.Y
        local look = (face * math.sqrt(math.max(1 - y * y, 0.01)) + Vector3.new(0, y, 0)).Unit
        local t = CFG.DashAssistTime or 0.4
        assist = {look = look, orig = orig, untilT = os.clock() + t, restoreUntil = os.clock() + t + 0.2}
        ensureCam()
    end
    K.setStatus("Dash Assist: " .. kind .. " -> " .. e.player.Name)
end

-- Vira personagem e câmera para um inimigo por alguns segundos (usado pelo power.lua)
function S.aimAt(e, seconds)
    local root = K.getRoot()
    if not root or not e or not e.root then return end
    local dir = flat(e.root.Position - root.Position)
    if dir.Magnitude < 0.5 then return end
    dir = dir.Unit
    root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
    local c = WS.CurrentCamera
    if c then
        local orig = c.CFrame.LookVector
        local y = orig.Y
        local look = (dir * math.sqrt(math.max(1 - y * y, 0.01)) + Vector3.new(0, y, 0)).Unit
        assist = {look = look, orig = orig, untilT = os.clock() + (seconds or 0.3), restoreUntil = os.clock() + (seconds or 0.3) + 0.2}
        ensureCam()
    end
end

function S.setDashAssist(on)
    CFG.DashAssist = on and true or false
    if on then
        for _, id in ipairs({"Dash", "DashLeft", "DashRight"}) do
            if not K.hasSlot(id) then K.needSlot(id) end
        end
        K.enableDashHook(onDash)
    else
        K.dashHook = nil
        assist = nil
        releaseCamIfIdle()
    end
end

-- ====================================================================================
-- Side Dodge: ao ser atacado, dá side dash (alterna esquerda/direita)
-- ====================================================================================
local sideLast = 0
local sideFlip = false
local sideOn = false

function S.setSideDodge(on)
    CFG.SideDodge = on and true or false
    local cb = K.mods.combat
    if not cb or not cb.registerAttackCb then return end
    if on and not sideOn then
        sideOn = true
        if not K.hasSlot("DashLeft") and not K.hasSlot("DashRight") then K.needSlot("DashLeft") end
        cb.registerAttackCb("SideDodge", function(plr, track, dist, facing)
            if not CFG.SideDodge or not facing or dist > CFG.ParryRange then return end
            if tick() - sideLast < (CFG.SideDodgeGap or 3.5) then return end
            sideLast = tick()
            local speed = track.Speed > 0 and track.Speed or 1
            local tth = math.max(0, ((CFG.HitMoment or 0.25) - track.TimePosition) / speed)
            task.delay(math.max(0, tth - 0.1), function()
                if not CFG.SideDodge then return end
                sideFlip = not sideFlip
                K.dash(sideFlip and "left" or "right")
            end)
        end)
    elseif not on and sideOn then
        sideOn = false
        cb.unregisterAttackCb("SideDodge")
    end
end

-- ====================================================================================
-- HUDs
-- ====================================================================================
local gui
local function ensureGui()
    if gui and gui.Parent then return gui end
    gui = Instance.new("ScreenGui")
    gui.Name = "KovakExtras"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 8
    gui.IgnoreGuiInset = true
    gui.Parent = K.getGuiParent()
    return gui
end

local function box(parent, props)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    for k, v in pairs(props) do f[k] = v end
    f.Parent = parent
    return f
end

local function label(parent, props)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.GothamBold
    l.TextColor3 = c3(245, 242, 255)
    for k, v in pairs(props) do l[k] = v end
    l.Parent = parent
    return l
end

-- ---- Target HUD (alvo mais próximo, HP, distância, combo e dano)
local thud, thudConn
local combo, comboAt, dmgTotal, lastHp, lastTarget = 0, 0, 0, nil, nil
local dpsLog = {}

function S.setTargetHUD(on)
    CFG.TargetHUD = on and true or false
    if thudConn then thudConn:Disconnect() thudConn = nil end
    if thud then thud:Destroy() thud = nil end
    if not on then return end
    local g = ensureGui()
    thud = box(g, {Size = UDim2.fromOffset(220, 92), AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0, 8), BackgroundColor3 = c3(16, 12, 28), BackgroundTransparency = 0.2})
    Instance.new("UICorner", thud).CornerRadius = UDim.new(0, 10)
    local st = Instance.new("UIStroke", thud)
    st.Color, st.Thickness = c3(139, 92, 246), 1.5
    local nameL = label(thud, {Size = UDim2.new(1, -12, 0, 18), Position = UDim2.fromOffset(8, 4), TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left, Text = "-"})
    local back = box(thud, {Size = UDim2.new(1, -16, 0, 12), Position = UDim2.fromOffset(8, 26), BackgroundColor3 = c3(40, 30, 60)})
    Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
    local fill = box(back, {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = c3(34, 211, 166)})
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
    local info = label(thud, {Size = UDim2.new(1, -12, 0, 16), Position = UDim2.fromOffset(8, 44), TextSize = 12,
        Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, Text = ""})
    local comboL = label(thud, {Size = UDim2.new(1, -12, 0, 24), Position = UDim2.fromOffset(8, 62), TextSize = 17,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = c3(255, 220, 90), Text = ""})
    local acc = 0
    thudConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.1 then return end
        acc = 0
        local e = (CFG.Camlock and camlockTarget and camlockTarget.hum and camlockTarget.hum.Health > 0 and camlockTarget) or K.closestEnemy(80)
        if not e or not e.hum or e.hum.Health <= 0 then
            nameL.Text = "-"
            fill.Size = UDim2.new(0, 0, 1, 0)
            info.Text = ""
            lastHp, lastTarget = nil, nil
            if os.clock() - comboAt > 2.5 then combo = 0 end
            comboL.Text = combo > 1 and (combo .. " HITS") or ""
            return
        end
        local hp, mx = e.hum.Health, math.max(e.hum.MaxHealth, 1)
        if lastTarget == e.char and lastHp and hp < lastHp - 0.01 then
            local d = lastHp - hp
            dmgTotal = dmgTotal + d
            table.insert(dpsLog, {t = os.clock(), d = d})
            if os.clock() - comboAt < 2.5 then combo = combo + 1 else combo = 1 end
            comboAt = os.clock()
        end
        lastHp, lastTarget = hp, e.char
        if os.clock() - comboAt > 2.5 then combo = 0 end
        while dpsLog[1] and os.clock() - dpsLog[1].t > 5 do table.remove(dpsLog, 1) end
        local dps = 0
        for _, x in ipairs(dpsLog) do dps = dps + x.d end
        dps = dps / 5
        local f = math.clamp(hp / mx, 0, 1)
        nameL.Text = e.player.Name .. (e.dummy and " (dummy)" or "")
        fill.Size = UDim2.new(f, 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromHSV(0.33 * f, 0.8, 0.95)
        info.Text = string.format("%d / %d HP • %d studs • DPS %.0f • total %.0f", math.floor(hp), math.floor(mx), math.floor(e.dist), dps, dmgTotal)
        comboL.Text = combo > 1 and (combo .. " HITS") or ""
    end)
end

-- ---- Radar (inimigos ao redor, orientado pela câmera)
local radar, radarConn
local radarDots = {}

function S.setRadar(on)
    CFG.Radar = on and true or false
    if radarConn then radarConn:Disconnect() radarConn = nil end
    if radar then radar:Destroy() radar = nil end
    radarDots = {}
    if not on then return end
    local g = ensureGui()
    local size = 130
    radar = box(g, {Size = UDim2.fromOffset(size, size), Position = UDim2.new(0, 10, 1, -size - 70),
        BackgroundColor3 = c3(16, 12, 28), BackgroundTransparency = 0.25})
    Instance.new("UICorner", radar).CornerRadius = UDim.new(1, 0)
    local st = Instance.new("UIStroke", radar)
    st.Color, st.Thickness = c3(34, 211, 166), 1.5
    local me = box(radar, {Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = c3(120, 200, 255)})
    Instance.new("UICorner", me).CornerRadius = UDim.new(1, 0)
    local acc = 0
    radarConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.08 then return end
        acc = 0
        local root, cam = K.getRoot(), WS.CurrentCamera
        if not root or not cam then return end
        local range = CFG.RadarRange or 120
        local list = K.getEnemiesInRange(range)
        local fwd = flat(cam.CFrame.LookVector)
        if fwd.Magnitude < 0.01 then return end
        fwd = fwd.Unit
        local right = Vector3.new(-fwd.Z, 0, fwd.X) * -1
        for i, e in ipairs(list) do
            if i > 24 then break end
            local d = radarDots[i]
            if not d then
                d = box(radar, {Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0.5, 0.5)})
                Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
                radarDots[i] = d
            end
            local rel = flat(e.root.Position - root.Position)
            local x = rel:Dot(Vector3.new(fwd.Z, 0, -fwd.X)) / range
            local y = -rel:Dot(fwd) / range
            local len = math.sqrt(x * x + y * y)
            if len > 1 then x, y = x / len, y / len end
            d.Position = UDim2.fromScale(0.5 + x * 0.47, 0.5 + y * 0.47)
            d.BackgroundColor3 = e.dummy and c3(255, 200, 60) or c3(255, 70, 70)
            d.Visible = true
        end
        for i = #list + 1, #radarDots do radarDots[i].Visible = false end
    end)
end

-- ---- Tracers (linhas do centro de baixo da tela até cada inimigo)
local tracerConn
local tracerLines = {}

function S.setTracers(on)
    CFG.Tracers = on and true or false
    if tracerConn then tracerConn:Disconnect() tracerConn = nil end
    for _, l in ipairs(tracerLines) do l:Destroy() end
    tracerLines = {}
    if not on then return end
    local g = ensureGui()
    tracerConn = RS.RenderStepped:Connect(function()
        local cam = WS.CurrentCamera
        local root = K.getRoot()
        if not cam or not root then return end
        local vp = cam.ViewportSize
        local origin = Vector2.new(vp.X / 2, vp.Y)
        local list = K.getEnemiesInRange(CFG.ESPRange or 500)
        for i, e in ipairs(list) do
            if i > 24 then break end
            local l = tracerLines[i]
            if not l then
                l = box(g, {AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = c3(255, 70, 70)})
                tracerLines[i] = l
            end
            local p, onScreen = cam:WorldToViewportPoint(e.root.Position)
            if onScreen and p.Z > 0 then
                local target = Vector2.new(p.X, p.Y)
                local delta = target - origin
                l.Size = UDim2.fromOffset(delta.Magnitude, 2)
                l.Position = UDim2.fromOffset((origin.X + target.X) / 2, (origin.Y + target.Y) / 2)
                l.Rotation = math.deg(math.atan2(delta.Y, delta.X))
                l.BackgroundColor3 = e.dummy and c3(255, 200, 60) or c3(255, 70, 70)
                l.Visible = true
            else
                l.Visible = false
            end
        end
        for i = #list + 1, #tracerLines do tracerLines[i].Visible = false end
    end)
end

-- ---- Damage Numbers (números flutuantes quando o HP do alvo cai)
local dmgConn
local dmgLast = {}

local function floatNumber(char, amount)
    local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    if not head then return end
    local bb = Instance.new("BillboardGui")
    bb.Adornee = head
    bb.Size = UDim2.fromOffset(90, 30)
    bb.StudsOffset = Vector3.new((math.random() - 0.5) * 2, 2.5, 0)
    bb.AlwaysOnTop = true
    bb.Parent = ensureGui()
    local l = label(bb, {Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "-" .. math.floor(amount + 0.5),
        TextColor3 = amount >= 20 and c3(255, 220, 60) or c3(255, 90, 90)})
    TweenService:Create(bb, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {StudsOffset = bb.StudsOffset + Vector3.new(0, 3, 0)}):Play()
    TweenService:Create(l, TweenInfo.new(0.8), {TextTransparency = 1}):Play()
    game:GetService("Debris"):AddItem(bb, 0.9)
end

function S.setDamageNumbers(on)
    CFG.DamageNumbers = on and true or false
    if dmgConn then dmgConn:Disconnect() dmgConn = nil end
    dmgLast = {}
    if not on then return end
    local acc = 0
    dmgConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.1 then return end
        acc = 0
        local seen = {}
        for _, e in ipairs(K.getEnemiesInRange(80)) do
            local hum = e.hum
            if hum then
                seen[hum] = true
                local last = dmgLast[hum]
                if last and hum.Health < last - 0.5 then floatNumber(e.char, last - hum.Health) end
                dmgLast[hum] = hum.Health
            end
        end
        for h in pairs(dmgLast) do
            if not seen[h] then dmgLast[h] = nil end
        end
    end)
end

-- ====================================================================================
-- Streamer Mode, Auto Rejoin, Auto Taunt, Pânico
-- ====================================================================================
local streamerConn
function S.setStreamer(on)
    CFG.Streamer = on and true or false
    if streamerConn then streamerConn:Disconnect() streamerConn = nil end
    local function apply(hide)
        for _, p in ipairs(Players:GetPlayers()) do
            local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
            if h then
                h.DisplayDistanceType = hide and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
            end
        end
    end
    apply(on)
    if on then
        local acc = 0
        streamerConn = RS.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc > 2 then acc = 0 apply(true) end
        end)
    end
end

local rejoinConn
function S.setAutoRejoin(on)
    CFG.AutoRejoin = on and true or false
    if rejoinConn then rejoinConn:Disconnect() rejoinConn = nil end
    if not on then return end
    rejoinConn = GuiService.ErrorMessageChanged:Connect(function(msg)
        if not CFG.AutoRejoin or not msg or msg == "" then return end
        K.notify("Auto Rejoin", "Desconectado. Voltando ao jogo em 3s...", 4)
        task.wait(3)
        pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    end)
end

local tauntConn
local tauntSeen = {}
function S.setAutoTaunt(on)
    CFG.AutoTaunt = on and true or false
    if tauntConn then tauntConn:Disconnect() tauntConn = nil end
    tauntSeen = {}
    if not on then return end
    local acc = 0
    tauntConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if acc < 0.2 then return end
        acc = 0
        local near = {}
        for _, e in ipairs(K.getEnemiesInRange(30)) do
            if e.hum then
                near[e.hum] = true
                if not tauntSeen[e.hum] then
                    tauntSeen[e.hum] = true
                    e.hum.Died:Connect(function()
                        if not CFG.AutoTaunt then return end
                        task.wait(0.5)
                        local em = K.mods.emotes
                        if not em then return end
                        if #K.Emotes > 0 then
                            em.play(K.Emotes[math.random(#K.Emotes)].name)
                        else
                            em.play("laugh")
                        end
                    end)
                end
            end
        end
    end)
end

local panicGui
function S.setPanicButton(on)
    CFG.PanicButton = on and true or false
    if panicGui then panicGui:Destroy() panicGui = nil end
    if not on then return end
    panicGui = Instance.new("TextButton")
    panicGui.Size = UDim2.fromOffset(46, 46)
    panicGui.Position = UDim2.new(0, 10, 0.5, -23)
    panicGui.BackgroundColor3 = c3(200, 40, 60)
    panicGui.Text = "!"
    panicGui.Font = Enum.Font.GothamBlack
    panicGui.TextSize = 24
    panicGui.TextColor3 = Color3.new(1, 1, 1)
    panicGui.Parent = ensureGui()
    Instance.new("UICorner", panicGui).CornerRadius = UDim.new(1, 0)
    panicGui.MouseButton1Click:Connect(function()
        if K.stopEverything then K.stopEverything() end
        local mv = K.mods.movement
        if mv and mv.toggleAFKSafeZone then pcall(mv.toggleAFKSafeZone, true) end
        K.notify("Kovak", "PÂNICO: tudo parado e você foi para a zona segura.", 5)
    end)
end

function S.stopAll()
    S.setCamlock(false)
    S.setDashAssist(false)
    S.setSideDodge(false)
    S.setTargetHUD(false)
    S.setRadar(false)
    S.setTracers(false)
    S.setDamageNumbers(false)
    S.setStreamer(false)
    S.setAutoRejoin(false)
    S.setAutoTaunt(false)
    S.setPanicButton(false)
    if gui then gui:Destroy() gui = nil end
end

return S
