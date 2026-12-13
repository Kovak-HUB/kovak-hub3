-- Kovak HUB v19 - arena
-- Anti-lag em níveis, hitbox (todos / só o mais próximo por botão), Hit Farm (fica longe e bate em todo mundo
-- com a hitbox gigante), trajetória (admin/executor), gravador mobile e punidores de combate.
-- Tudo é cliente. Nada aqui foi testado dentro do Roblox: cada função é independente e desliga em Parar tudo.

local K = shared.Kovak
local S = {}
K.mods.arena = S

local CFG = K.CFG
local Players = game:GetService("Players")
local RS = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local WS = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local LP = Players.LocalPlayer

local BTN_IMG = "rbxthumb://type=Asset&id=128008937859953&w=150&h=150"

local DEFAULTS = {
    A_AntiLag = false, A_AntiLagLevel = 2,
    A_HBAll = false, A_HBSize = 60, A_HBNearBtn = false, A_HBNearSize = 120, A_HBAuto = false,
    A_FarmHeight = 450, A_FarmHB = 1500, A_FarmM1 = true, A_FarmSkills = true, A_FarmGap = 0.12,
    A_FarmUltEvery = 4, A_FarmUltName = "", A_FarmHop = false, A_FarmHopMin = 20, A_FarmMinPlayers = 3,
    A_FarmResume = false,
    A_Whiff = false, A_PunishRange = 14, A_PunishDelay = 0.05,
    A_StunPunish = false, A_AntiUlt = false, A_AntiUltRange = 45, A_AntiUltBlock = true, A_UltIds = "",
    A_Trail = false, A_TrailSecs = 3, A_TrailAlways = false, A_EnemyPath = false,
}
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

local function myRoot() return K.getRoot() end
local function adminOk()
    local c = K.getUIClass()
    return c == "ADMIN" or c == "EXECUTOR"
end
local function faceTo(pos)
    local r = myRoot()
    if not r then return end
    local flat = Vector3.new(pos.X, r.Position.Y, pos.Z)
    if (flat - r.Position).Magnitude < 0.5 then return end
    r.CFrame = CFrame.lookAt(r.Position, flat)
end

-- ===================== HUD (botões arrastáveis, bons para celular) =====================
local hudGui
local function ensureHud()
    if hudGui and hudGui.Parent then return hudGui end
    hudGui = Instance.new("ScreenGui")
    hudGui.Name = "KovakArenaHUD"
    hudGui.ResetOnSpawn = false
    hudGui.DisplayOrder = 20
    hudGui.Parent = K.getGuiParent()
    return hudGui
end

local function corner(o, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 10)
    c.Parent = o
end

-- Botão redondo com imagem de fundo; arrasta com o dedo, toca para acionar.
local function mkBtn(name, text, pos, w, h, onTap, parent)
    local g = parent or ensureHud()
    local old = g:FindFirstChild(name)
    if old then old:Destroy() end
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.fromOffset(w, h)
    b.Position = pos
    b.Text = ""
    b.AutoButtonColor = false
    b.BackgroundColor3 = Color3.fromRGB(34, 22, 70)
    b.BackgroundTransparency = 0.1
    b.Active = true
    b.Parent = g
    corner(b, 14)
    local st = Instance.new("UIStroke")
    st.Color, st.Thickness = Color3.fromRGB(34, 211, 166), 1.5
    st.Parent = b
    local im = Instance.new("ImageLabel")
    im.Size = UDim2.fromScale(1, 1)
    im.BackgroundTransparency = 1
    im.Image = BTN_IMG
    im.ImageTransparency = 0.5
    im.ScaleType = Enum.ScaleType.Crop
    im.Parent = b
    corner(im, 14)
    local lb = Instance.new("TextLabel")
    lb.Size = UDim2.fromScale(1, 1)
    lb.BackgroundTransparency = 1
    lb.Font = Enum.Font.GothamBold
    lb.TextSize = 13
    lb.TextWrapped = true
    lb.TextColor3 = Color3.new(1, 1, 1)
    lb.TextStrokeTransparency = 0.4
    lb.Text = text
    lb.Parent = b

    local dragging, ds, sp, moved = false, nil, nil, false
    b.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging, ds, sp, moved = true, i.Position, b.Position, false
        end
    end)
    local c1 = UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
            local d = i.Position - ds
            if d.Magnitude > 10 then moved = true end
            if moved then b.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y) end
        end
    end)
    local c2 = UIS.InputEnded:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1) then
            dragging = false
            if not moved and onTap then task.spawn(onTap) end
        end
    end)
    b.Destroying:Connect(function() c1:Disconnect() c2:Disconnect() end)
    return b, lb
end

-- ===================== Anti-lag (3 níveis) =====================
local alOrig = setmetatable({}, {__mode = "k"})
local origQuality
local alLevel = 2
local function alSet(o, prop, v)
    local rec = alOrig[o]
    if not rec then rec = {} alOrig[o] = rec end
    if rec[prop] == nil then
        local ok, old = pcall(function() return o[prop] end)
        if ok then rec[prop] = old end
    end
    pcall(function() o[prop] = v end)
end

local function inCharacter(o)
    local m = o:FindFirstAncestorOfClass("Model")
    return m ~= nil and m:FindFirstChildOfClass("Humanoid") ~= nil
end

local function lagObj(o)
    if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Beam") or o:IsA("Smoke")
        or o:IsA("Fire") or o:IsA("Sparkles") then
        if LP.Character and o:IsDescendantOf(LP.Character) then return end
        alSet(o, "Enabled", false)
    elseif alLevel >= 3 then
        if o:IsA("Decal") or o:IsA("Texture") then
            if not inCharacter(o) then alSet(o, "Transparency", 1) end
        elseif o:IsA("BasePart") and not o:IsA("Terrain") and not inCharacter(o) then
            alSet(o, "Material", Enum.Material.SmoothPlastic)
            alSet(o, "Reflectance", 0)
            alSet(o, "CastShadow", false)
        end
    end
end

local function lagLight(o)
    if o:IsA("PostEffect") or o:IsA("SunRaysEffect") then
        alSet(o, "Enabled", false)
    elseif o:IsA("Atmosphere") then
        alSet(o, "Density", 0) alSet(o, "Haze", 0) alSet(o, "Glare", 0)
    elseif o:IsA("Sky") and alLevel >= 2 then
        alSet(o, "SunAngularSize", 0) alSet(o, "MoonAngularSize", 0)
    end
end

function S.setAntiLag(on, level)
    CFG.A_AntiLag = on
    if level then CFG.A_AntiLagLevel = level end
    alLevel = CFG.A_AntiLagLevel or 2
    unbind("al_ws") unbind("al_lt") unbind("al_tr")
    -- sempre restaura antes de reaplicar (troca de nível)
    for o, props in pairs(alOrig) do
        if o and o.Parent then
            for p, v in pairs(props) do pcall(function() o[p] = v end) end
        end
        alOrig[o] = nil
    end
    if origQuality then
        pcall(function() settings().Rendering.QualityLevel = origQuality end)
        origQuality = nil
    end
    if not on then return end

    for _, o in ipairs(Lighting:GetDescendants()) do lagLight(o) end
    bind("al_lt", Lighting.DescendantAdded, function(o) task.defer(lagLight, o) end)
    if alLevel >= 2 then
        alSet(Lighting, "GlobalShadows", false)
        alSet(Lighting, "FogEnd", 9e9)
        pcall(function()
            origQuality = settings().Rendering.QualityLevel
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
    end
    local terrain = WS:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, c in ipairs(terrain:GetChildren()) do
            if c:IsA("Clouds") then alSet(c, "Enabled", false) end
        end
        bind("al_tr", terrain.ChildAdded, function(c)
            if c:IsA("Clouds") then alSet(c, "Enabled", false) end
        end)
        if alLevel >= 2 then
            alSet(terrain, "WaterWaveSize", 0)
            alSet(terrain, "WaterReflectance", 0)
        end
    end
    local token = {}
    S._alToken = token
    task.spawn(function()
        local n = 0
        for _, o in ipairs(WS:GetDescendants()) do
            if S._alToken ~= token or not CFG.A_AntiLag then return end
            lagObj(o)
            n = n + 1
            if n % 300 == 0 then task.wait() end
        end
    end)
    bind("al_ws", WS.DescendantAdded, function(o) task.defer(lagObj, o) end)
end

-- ===================== Hitbox =====================
local hbOrig = setmetatable({}, {__mode = "k"})
local nearTarget

local function hbApply(root, size)
    if not root or root.Anchored then return end
    if not hbOrig[root] then hbOrig[root] = {root.Size, root.Transparency, root.Material, root.CanCollide} end
    size = math.clamp(size, 2, 2048)
    root.Size = Vector3.new(size, size, size)
    root.Transparency = 0.9
    root.Material = Enum.Material.Neon
    root.CanCollide = false
end
local function hbRestoreRoot(root)
    local o = hbOrig[root]
    if o and root.Parent then
        pcall(function()
            root.Size, root.Transparency, root.Material, root.CanCollide = o[1], o[2], o[3], o[4]
        end)
    end
    hbOrig[root] = nil
end
local function hbRestoreAll()
    for r in pairs(hbOrig) do hbRestoreRoot(r) end
end

local function rootOf(plr)
    local ch = plr.Character
    return ch and ch:FindFirstChild("HumanoidRootPart"), ch and ch:FindFirstChildOfClass("Humanoid")
end

local function pickNearest()
    local me = myRoot()
    if not me then return nil end
    local best, bd
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP then
            local r, h = rootOf(p)
            if r and h and h.Health > 0 then
                local d = (r.Position - me.Position).Magnitude
                if not bd or d < bd then best, bd = p, d end
            end
        end
    end
    return best
end

local farm = {on = false}
local hbBtnLabel

local function hbLabel()
    if not hbBtnLabel then return end
    if nearTarget then
        hbBtnLabel.Text = "HITBOX\n" .. string.sub(nearTarget.DisplayName ~= "" and nearTarget.DisplayName or nearTarget.Name, 1, 10)
    else
        hbBtnLabel.Text = "HITBOX\nOFF"
    end
end

local function setNear(p)
    local old = nearTarget
    nearTarget = p
    if old and old ~= p then
        local r = rootOf(old)
        if r then hbRestoreRoot(r) end
    end
    hbLabel()
end

function S.hbPress()
    if nearTarget then
        setNear(nil)
    else
        local p = pickNearest()
        if p then setNear(p) else K.notify("Hitbox", "Ninguém por perto.", 2) end
    end
end

local hbAcc = 0
local function hbEnsureLoop()
    if conns.hb then return end
    conns.hb = RS.Heartbeat:Connect(function(dt)
        hbAcc = hbAcc + dt
        if hbAcc < 0.2 then return end
        hbAcc = 0
        local allSize
        if farm.on then allSize = CFG.A_FarmHB elseif CFG.A_HBAll then allSize = CFG.A_HBSize end
        if allSize then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP then
                    local r, h = rootOf(p)
                    if r and h and h.Health > 0 then hbApply(r, allSize) end
                end
            end
        end
        if nearTarget then
            local r, h = rootOf(nearTarget)
            if not r or not h or h.Health <= 0 or not nearTarget.Parent then
                local nxt = CFG.A_HBAuto and pickNearest() or nil
                setNear(nxt)
            else
                if CFG.A_HBAuto then
                    local p = pickNearest()
                    if p and p ~= nearTarget then setNear(p) r = rootOf(p) end
                end
                if r then hbApply(r, CFG.A_HBNearSize) end
            end
        end
        if not allSize and not nearTarget then
            hbRestoreAll()
            unbind("hb")
        end
    end)
end

function S.setHBAll(on)
    CFG.A_HBAll = on
    if on then hbEnsureLoop() elseif not farm.on and not nearTarget then hbRestoreAll() unbind("hb") end
end

S.mkBtn = mkBtn

function S.setHBButton(on)
    CFG.A_HBNearBtn = on
    if not on then
        setNear(nil)
        hbBtnLabel = nil
        if hudGui then
            local b = hudGui:FindFirstChild("KovakHBBtn")
            if b then b:Destroy() end
        end
        if not farm.on and not CFG.A_HBAll then hbRestoreAll() unbind("hb") end
        return
    end
    hbEnsureLoop()
    local _, lb = mkBtn("KovakHBBtn", "HITBOX\nOFF", UDim2.new(1, -100, 0.5, -90), 82, 82, function()
        S.hbPress()
        hbEnsureLoop()
    end)
    hbBtnLabel = lb
    hbLabel()
end

-- ===================== Punidores / defesa extra =====================
local function cbApi() return K.mods.combat end

local ULT_IDS = {["12447707844"] = true, ["12342141464"] = true, ["12772543293"] = true}
local function isUltId(id)
    if ULT_IDS[id] then return true end
    for w in tostring(CFG.A_UltIds or ""):gmatch("%d+") do if w == id then return true end end
    return false
end

function S.setAntiUlt(on)
    CFG.A_AntiUlt = on
    local cb = cbApi()
    if not cb or not cb.registerAttackCb then return end
    if not on then cb.unregisterAttackCb("A_AntiUlt") return end
    cb.registerAttackCb("A_AntiUlt", function(plr, track, dist)
        if not CFG.A_AntiUlt or dist > CFG.A_AntiUltRange then return end
        local id = K.animIdOf(track)
        if not id or not isUltId(id) then return end
        K.dash("back")
        if CFG.A_AntiUltBlock then
            K.block(true)
            task.delay(1.2, function() K.block(false) end)
        end
    end)
end

function S.setWhiff(on)
    CFG.A_Whiff = on
    local cb = cbApi()
    if not cb or not cb.registerAttackCb then return end
    if not on then cb.unregisterAttackCb("A_Whiff") return end
    cb.registerAttackCb("A_Whiff", function(plr, track, dist)
        if not CFG.A_Whiff or dist > CFG.A_PunishRange then return end
        local okLen, len = pcall(function() return track.Length end)
        if not okLen or len < 0.6 then return end -- só golpes mais lentos; M1 rápido não conta
        local c
        c = track.Stopped:Connect(function()
            if c then c:Disconnect() end
            task.delay(CFG.A_PunishDelay, function()
                if not CFG.A_Whiff then return end
                local er = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                local r = myRoot()
                if not er or not r or (er.Position - r.Position).Magnitude > CFG.A_PunishRange + 4 then return end
                faceTo(er.Position)
                K.m1()
            end)
        end)
        task.delay(10, function() if c then c:Disconnect() end end)
    end)
end

local STUN_MARKS = {"Stunned", "Freeze", "ComboStun"}
function S.setStunPunish(on)
    CFG.A_StunPunish = on
    unbind("stunp")
    if not on then return end
    local last, acc = 0, 0
    bind("stunp", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.15 then return end
        acc = 0
        local me = myRoot()
        if not me or tick() - last < 0.35 then return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character then
                local er = p.Character:FindFirstChild("HumanoidRootPart")
                if er and (er.Position - me.Position).Magnitude <= CFG.A_PunishRange then
                    for _, m in ipairs(STUN_MARKS) do
                        if p.Character:FindFirstChild(m) then
                            last = tick()
                            faceTo(er.Position)
                            K.m1()
                            return
                        end
                    end
                end
            end
        end
    end)
end

-- ===================== Trajetória (admin / executor) =====================
local pathFolder
local function folder()
    if not pathFolder or not pathFolder.Parent then
        pathFolder = Instance.new("Folder")
        pathFolder.Name = "KovakPath"
        pathFolder.Parent = WS
    end
    return pathFolder
end

function S.drawSeg(a, b, color, secs, thick)
    local d = (b - a).Magnitude
    if d < 0.05 then return end
    local f = folder()
    local kids = f:GetChildren()
    if #kids > 500 then for i = 1, 50 do if kids[i] then kids[i]:Destroy() end end end
    local p = Instance.new("Part")
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
    p.Material = Enum.Material.Neon
    p.Color = color or Color3.fromRGB(34, 211, 166)
    thick = thick or 0.18
    p.Size = Vector3.new(thick, thick, d)
    p.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -d / 2)
    p.Transparency = 0.1
    p.Parent = f
    Debris:AddItem(p, secs or 3)
end

function S.drawPoint(pos, color, secs)
    local p = Instance.new("Part")
    p.Shape = Enum.PartType.Ball
    p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
    p.Material = Enum.Material.Neon
    p.Color = color or Color3.fromRGB(255, 255, 255)
    p.Size = Vector3.new(0.7, 0.7, 0.7)
    p.Position = pos
    p.Parent = folder()
    Debris:AddItem(p, secs or 3)
end

function S.drawPath(points, color, secs)
    if not adminOk() then return end
    for i = 1, #points do
        if i < #points then S.drawSeg(points[i], points[i + 1], color, secs, 0.25) end
        S.drawPoint(points[i], color, secs)
    end
end

function S.clearPaths()
    if pathFolder then pathFolder:ClearAllChildren() end
end

function S.setTrail(on)
    CFG.A_Trail = on
    unbind("trail")
    if not on then return end
    if not adminOk() then K.notify("Trajetória", "Só para admin/executor.", 3) end
    local last, acc = nil, 0
    bind("trail", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.03 then return end
        acc = 0
        if not adminOk() then return end
        local tl = K.mods.techlib
        local running = tl and tl.isRunning and tl.isRunning()
        local r = myRoot()
        if r and (running or CFG.A_TrailAlways) then
            if last then S.drawSeg(last, r.Position, Color3.fromRGB(255, 120, 200), CFG.A_TrailSecs, 0.22) end
            last = r.Position
        else
            last = nil
        end
    end)
end

function S.setEnemyPath(on)
    CFG.A_EnemyPath = on
    unbind("epath")
    if not on then return end
    local acc = 0
    bind("epath", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.12 then return end
        acc = 0
        if not adminOk() then return end
        local p = pickNearest()
        local r = p and rootOf(p)
        if not r then return end
        local v = r.AssemblyLinearVelocity
        local prev = r.Position
        for i = 1, 5 do
            local nxt = r.Position + v * (i * 0.12)
            S.drawSeg(prev, nxt, Color3.fromRGB(255, 80, 80), 0.2, 0.2)
            prev = nxt
        end
    end)
end

-- ===================== Painel do gravador (celular) =====================
local recGui
function S.recHud(on)
    if recGui then recGui:Destroy() recGui = nil end
    if not on then return end
    local tl = K.mods.techlib
    if not tl then return end
    recGui = Instance.new("ScreenGui")
    recGui.Name = "KovakRecHUD"
    recGui.ResetOnSpawn = false
    recGui.DisplayOrder = 25
    recGui.Parent = K.getGuiParent()
    local box = Instance.new("Frame")
    box.Size = UDim2.fromOffset(250, 214)
    box.Position = UDim2.new(0, 12, 0.5, -107)
    box.BackgroundColor3 = Color3.fromRGB(16, 12, 28)
    box.BackgroundTransparency = 0.08
    box.Active = true
    box.Draggable = true
    box.Parent = recGui
    corner(box, 12)
    local st = Instance.new("UIStroke")
    st.Color, st.Thickness = Color3.fromRGB(255, 80, 120), 2
    st.Parent = box
    local cur = Instance.new("TextLabel")
    cur.Size = UDim2.new(1, -16, 0, 34)
    cur.Position = UDim2.fromOffset(8, 4)
    cur.BackgroundTransparency = 1
    cur.Font = Enum.Font.Gotham
    cur.TextSize = 11
    cur.TextWrapped = true
    cur.TextXAlignment = Enum.TextXAlignment.Left
    cur.TextYAlignment = Enum.TextYAlignment.Top
    cur.TextColor3 = Color3.fromRGB(230, 225, 255)
    cur.Text = "● REC"
    cur.Parent = box

    local function btn(x, y, w, text, color, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(w, 30)
        b.Position = UDim2.fromOffset(x, y)
        b.BackgroundColor3 = color
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = text
        b.Parent = box
        corner(b, 8)
        b.MouseButton1Click:Connect(function() pcall(fn) end)
        return b
    end
    local base, warn = Color3.fromRGB(70, 44, 140), Color3.fromRGB(190, 60, 80)
    local steps = {
        {"M1", "m1"}, {"S1", "s1"}, {"S2", "s2"}, {"S3", "s3"}, {"S4", "s4"},
        {"ULT", "ult"}, {"CTR", "counter"}, {"DASH", "dash"}, {"◄", "dashL"}, {"►", "dashR"}, {"▼", "dashB"},
    }
    for i, s in ipairs(steps) do
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        btn(8 + col * 60, 42 + row * 34, 56, s[1], base, function() tl.recAdd(s[2]) end)
    end
    btn(8 + 3 * 60, 42 + 2 * 34, 56, "+0.2s", Color3.fromRGB(40, 100, 120), function() tl.recWait(0.2) end)
    btn(8, 42 + 3 * 34 + 4, 70, "Desfazer", Color3.fromRGB(90, 90, 120), function() tl.recUndo() end)
    btn(84, 42 + 3 * 34 + 4, 70, "+0.5s", Color3.fromRGB(40, 100, 120), function() tl.recWait(0.5) end)
    btn(160, 42 + 3 * 34 + 4, 82, "PARAR", warn, function()
        local prog = tl.recStop()
        S.recHud(false)
        K.notify("TechLib", "Gravado: " .. (prog ~= "" and prog or "(vazio)"), 6)
        if S.onRecStopped then pcall(S.onRecStopped, prog) end
    end)
    task.spawn(function()
        local g = recGui
        while g and g.Parent do
            local c = tl.recCurrent()
            cur.Text = "● REC  " .. (c ~= "" and c or "(faça a sequência ou toque nos botões)")
            task.wait(0.25)
        end
    end)
end

-- ===================== Hit Farm (fica longe, hitbox gigante) =====================
local farmGui

local function hookDeaths()
    farm.conns = farm.conns or {}
    local function onChar(p, ch)
        local h = ch:WaitForChild("Humanoid", 5)
        if not h then return end
        local c = h.Died:Connect(function()
            if farm.on and p ~= LP then farm.deaths = farm.deaths + 1 end
        end)
        farm.conns[#farm.conns + 1] = c
    end
    local function hook(p)
        if p.Character then task.spawn(onChar, p, p.Character) end
        farm.conns[#farm.conns + 1] = p.CharacterAdded:Connect(function(ch) onChar(p, ch) end)
    end
    for _, p in ipairs(Players:GetPlayers()) do hook(p) end
    farm.conns[#farm.conns + 1] = Players.PlayerAdded:Connect(hook)
end

local function gameKills()
    local ls = LP:FindFirstChild("leaderstats")
    if not ls then return nil end
    for _, v in ipairs(ls:GetChildren()) do
        if v:IsA("ValueBase") and v.Name:lower():find("kill") then return v.Value end
    end
    return nil
end

function S.farmHop()
    CFG.A_FarmResume = true
    pcall(K.saveConfig)
    local ul = K.mods.ultra
    if ul and ul.setAutoReexec then pcall(ul.setAutoReexec, true)
    elseif typeof(queue_on_teleport) == "function" and shared.KovakBaseUrl then
        pcall(queue_on_teleport, 'loadstring(game:HttpGet("' .. shared.KovakBaseUrl .. 'loader.lua"))()')
    end
    local mv = K.mods.movement
    if mv and mv.serverHop then mv.serverHop("cheio") else K.notify("Hit Farm", "Server hop indisponível.", 4) end
end

function S.farmStop(back)
    if not farm.on then return end
    farm.on = false
    farm.token = (farm.token or 0) + 1
    for _, c in ipairs(farm.conns or {}) do pcall(function() c:Disconnect() end) end
    unbind("farmloop")
    if farmGui then farmGui:Destroy() farmGui = nil end
    if farm.plat then farm.plat:Destroy() farm.plat = nil end
    if not CFG.A_HBAll and not nearTarget then hbRestoreAll() unbind("hb") end
    if back then
        CFG.A_FarmResume = false
        pcall(K.saveConfig)
        local r = myRoot()
        if r and farm.ret then r.CFrame = farm.ret end
    end
    pcall(K.restoreTouchUI)
end

function S.farmStart()
    if farm.on then return end
    local r = myRoot()
    if not r then K.notify("Hit Farm", "Personagem não encontrado.", 3) return end
    local token = (farm.token or 0) + 1
    farm = {on = true, token = token, t0 = os.clock(), deaths = 0, ultTries = 0, paused = false,
        ret = r.CFrame, lastUlt = 0, kills0 = gameKills(), plat = nil, conns = {}}
    local center = r.Position + Vector3.new(0, CFG.A_FarmHeight, 0)
    local plat = Instance.new("Part")
    plat.Name = "KovakFarmPlat"
    plat.Anchored = true
    plat.Size = Vector3.new(60, 2, 60)
    plat.Position = center
    plat.Material = Enum.Material.Neon
    plat.Color = Color3.fromRGB(110, 70, 220)
    plat.Transparency = 0.4
    plat.Parent = WS
    farm.plat = plat
    farm.spot = center + Vector3.new(0, 4, 0)
    r.CFrame = CFrame.new(farm.spot)
    hookDeaths()
    hbEnsureLoop()

    -- volta para a plataforma se cair/for empurrado; refaz após morrer
    farm.conns[#farm.conns + 1] = LP.CharacterAdded:Connect(function()
        task.wait(1)
        local nr = myRoot()
        if farm.on and nr and farm.plat then nr.CFrame = CFrame.new(farm.spot) end
    end)
    local acc, hopAcc = 0, 0
    bind("farmloop", RS.Heartbeat, function(dt)
        acc = acc + dt
        if acc < 0.2 then return end
        hopAcc = hopAcc + acc
        acc = 0
        local nr = myRoot()
        if not nr or not farm.on then return end
        if (nr.Position - farm.spot).Magnitude > 25 then
            nr.AssemblyLinearVelocity = Vector3.zero
            nr.CFrame = CFrame.new(farm.spot)
        end
        local p = pickNearest()
        local er = p and rootOf(p)
        farm.target = p and p.Name or nil
        if er and not farm.paused then faceTo(er.Position) end
        if CFG.A_FarmHop and hopAcc >= 1 and not farm.hopping then
            hopAcc = 0
            local mins = (os.clock() - farm.t0) / 60
            if mins >= CFG.A_FarmHopMin or (#Players:GetPlayers() - 1) < CFG.A_FarmMinPlayers then
                farm.hopping = true
                S.farmHop()
            end
        end
    end)

    task.spawn(function()
        local i = 0
        while farm.on and farm.token == token do
            if not farm.paused then
                if CFG.A_FarmM1 then pcall(K.m1) end
                i = i + 1
                if CFG.A_FarmSkills and i % 6 == 0 then pcall(K.skill, (math.floor(i / 6) % 4) + 1) end
                if os.clock() - farm.lastUlt >= CFG.A_FarmUltEvery then
                    farm.lastUlt = os.clock()
                    farm.ultTries = farm.ultTries + 1
                    local nm = CFG.A_FarmUltName
                    local used = false
                    if nm and nm ~= "" then used = K.useTool(nm) end
                    if not used then pcall(K.ult) end
                end
            end
            task.wait(math.max(0.05, CFG.A_FarmGap))
        end
    end)

    -- painel
    farmGui = Instance.new("ScreenGui")
    farmGui.Name = "KovakHitFarm"
    farmGui.ResetOnSpawn = false
    farmGui.DisplayOrder = 30
    farmGui.Parent = K.getGuiParent()
    local box = Instance.new("Frame")
    box.Size = UDim2.fromOffset(260, 270)
    box.Position = UDim2.fromOffset(12, 70)
    box.BackgroundColor3 = Color3.fromRGB(16, 12, 28)
    box.BackgroundTransparency = 0.08
    box.Active = true
    box.Draggable = true
    box.Parent = farmGui
    corner(box, 12)
    local st = Instance.new("UIStroke")
    st.Color, st.Thickness = Color3.fromRGB(34, 211, 166), 2
    st.Parent = box
    local function label(y, size, bold)
        local l = Instance.new("TextLabel")
        l.Size = UDim2.new(1, -20, 0, size + 4)
        l.Position = UDim2.fromOffset(10, y)
        l.BackgroundTransparency = 1
        l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
        l.TextSize = size
        l.TextColor3 = Color3.fromRGB(245, 242, 255)
        l.TextXAlignment = Enum.TextXAlignment.Left
        l.TextTruncate = Enum.TextTruncate.AtEnd
        l.Parent = box
        return l
    end
    local title = label(8, 16, true)
    title.Text = "Kovak • Hit Farm"
    title.TextColor3 = Color3.fromRGB(34, 211, 166)
    local lines = {}
    for i = 1, 7 do lines[i] = label(34 + (i - 1) * 22, 13, false) end
    local function button(x, y, w, text, color, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(w, 32)
        b.Position = UDim2.fromOffset(x, y)
        b.BackgroundColor3 = color
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = text
        b.Parent = box
        corner(b, 8)
        b.MouseButton1Click:Connect(function() pcall(fn, b) end)
        return b
    end
    button(10, 196, 115, "Pausar", Color3.fromRGB(124, 58, 237), function(b)
        farm.paused = not farm.paused
        b.Text = farm.paused and "Retomar" or "Pausar"
    end)
    button(135, 196, 115, "Server hop", Color3.fromRGB(40, 100, 120), function() farm.hopping = true S.farmHop() end)
    button(10, 232, 240, "Parar e voltar", Color3.fromRGB(190, 60, 80), function() S.farmStop(true) end)

    local function fmt(sec)
        sec = math.floor(sec)
        return string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
    end
    task.spawn(function()
        while farm.on and farm.token == token and farmGui do
            local gk = gameKills()
            lines[1].Text = "Tempo: " .. fmt(os.clock() - farm.t0)
            lines[2].Text = "Mortes vistas: " .. farm.deaths
            lines[3].Text = "Kills (jogo): " .. ((gk and farm.kills0) and (gk - farm.kills0) or "-")
            lines[4].Text = "Jogadores no servidor: " .. (#Players:GetPlayers() - 1)
            lines[5].Text = "Alvo mais perto: " .. (farm.target or "-")
            lines[6].Text = "Tentativas de ult: " .. farm.ultTries
            lines[7].Text = "Hitbox: " .. math.floor(CFG.A_FarmHB) .. " · altura " .. math.floor(CFG.A_FarmHeight) .. (farm.paused and "  [PAUSADO]" or "")
            task.wait(0.4)
        end
    end)
end

function S.farmIsOn() return farm.on end

-- retoma o farm depois de um server hop
if CFG.A_FarmResume then
    CFG.A_FarmResume = false
    pcall(K.saveConfig)
    task.delay(10, function() pcall(S.farmStart) end)
end

-- ===================== Registro para a UI =====================
-- {grupo, cfg, título pt, título en, setter, descrição}
S.FEATURES = {
    {"Hitbox", "A_HBAll", "Hitbox em todos", "Hitbox on everyone", S.setHBAll, "Aumenta o HumanoidRootPart de todos os jogadores (tamanho abaixo)."},
    {"Hitbox", "A_HBNearBtn", "Botão HITBOX (mais próximo)", "HITBOX button (nearest)", S.setHBButton, "Mostra um botão arrastável: toque para escolher o mais próximo e aplicar a hitbox só nele; toque de novo para soltar."},
    {"Hitbox", "A_HBAuto", "Botão: trocar sempre pro mais perto", "Button: always retarget nearest", function(v) CFG.A_HBAuto = v end, "Com o botão ligado, a hitbox acompanha quem estiver mais perto."},
    {"Desempenho", "A_AntiLag", "Anti-lag", "Anti-lag", function(v) S.setAntiLag(v) end, "Nível no controle abaixo: 1 partículas/efeitos, 2 + sombras/qualidade mínima, 3 + materiais simples e decals."},
    {"Combate", "A_Whiff", "Punir golpe que errou", "Whiff punish", S.setWhiff, "Quando o ataque lento de um inimigo perto termina, você mira e dá M1 no recovery."},
    {"Combate", "A_StunPunish", "Punir inimigo atordoado", "Punish stunned enemy", S.setStunPunish, "Se o inimigo perto tiver Stunned/Freeze/ComboStun, mira e ataca."},
    {"Defesa", "A_AntiUlt", "Fugir de ult inimiga", "Dodge enemy ult", S.setAntiUlt, "Ao ver a animação de ult de alguém perto: dash para trás e block curto."},
    {"Trajetória", "A_Trail", "Rastro da sua tech", "Tech trail", S.setTrail, "Desenha o caminho do seu personagem enquanto uma tech roda (admin/executor)."},
    {"Trajetória", "A_EnemyPath", "Trajetória prevista do inimigo", "Predicted enemy path", S.setEnemyPath, "Linha vermelha com a previsão do movimento do inimigo mais perto (admin/executor)."},
}
S.SLIDERS = {
    {"A_HBSize", "Tamanho da hitbox (todos)", "Hitbox size (all)", 4, 400, 2},
    {"A_HBNearSize", "Tamanho da hitbox (botão)", "Hitbox size (button)", 4, 2000, 10},
    {"A_FarmHeight", "Hit Farm: altura da plataforma", "Hit Farm: platform height", 50, 900, 10},
    {"A_FarmHB", "Hit Farm: tamanho da hitbox", "Hit Farm: hitbox size", 200, 2048, 16},
    {"A_FarmGap", "Hit Farm: intervalo de M1 (s)", "Hit Farm: M1 gap (s)", 0.05, 0.5, 0.01},
    {"A_FarmUltEvery", "Hit Farm: tentar ult a cada (s)", "Hit Farm: try ult every (s)", 1, 15, 0.5},
    {"A_FarmHopMin", "Hit Farm: trocar de servidor após (min)", "Hit Farm: hop after (min)", 5, 90, 1},
    {"A_FarmMinPlayers", "Hit Farm: mínimo de inimigos no servidor", "Hit Farm: min enemies in server", 1, 20, 1},
    {"A_PunishRange", "Alcance do punidor", "Punisher range", 6, 30, 1},
    {"A_AntiUltRange", "Alcance de fuga da ult", "Ult dodge range", 15, 100, 1},
    {"A_TrailSecs", "Duração do rastro (s)", "Trail time (s)", 1, 10, 0.5},
}

function S.reapply()
    for _, f in ipairs(S.FEATURES) do
        if CFG[f[2]] then pcall(f[5], true) end
    end
end

function S.stopAll()
    if farm.on then S.farmStop(true) end
    for _, f in ipairs(S.FEATURES) do pcall(f[5], false) end
    S.recHud(false)
    S.clearPaths()
    for n in pairs(conns) do unbind(n) end
    hbRestoreAll()
    pcall(K.restoreTouchUI)
end
