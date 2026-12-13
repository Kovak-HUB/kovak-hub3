-- Kovak HUB v19 - sukuna
-- VFX dos cortes de M1 do EXECUTOR. Nenhuma animação customizada é tocada:
-- o EXECUTOR detecta o M1 do TSB e faz broadcast; cada cliente com o script cria
-- o VFX LOCALMENTE no personagem dele. Quem não tem o script não recebe nada.
--
-- Limitações: depende do canal de mensagens de utils (ver limitações lá) e o
-- remetente é identificado por K.DETECTED_TIERS (autodeclarado, forjável).
-- O "ângulo" por índice é aplicado como inclinação (roll) do plano do corte.

local K = shared.Kovak
local S = {}
K.mods.sukuna = S

local RS = K.Services.RunService
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP

local M1_IDS = {
    ["13532562418"] = 1, -- 1º M1
    ["13532600125"] = 2, -- 2º M1
    ["13532604085"] = 3, -- 3º M1
}
local ANGLES = {[1] = -35, [2] = 0, [3] = 35}
local SLASH_TEXTURE = "rbxassetid://258128463"
local SLASH_SOUND = "91610371064289"
local LIFETIME = 0.35
local DESTROY_AFTER = 0.55
local BROADCAST_GAP = 0.15

local animConn
local charConn
local lastBroadcast = 0
local registered = false
local broadcasting = false

function S.spawnSlashVFX(char, index)
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local tilt = ANGLES[index] or 0

    local anchor = Instance.new("Part")
    anchor.Name = "KovakSlash"
    anchor.Size = Vector3.new(0.2, 0.2, 0.2)
    anchor.Transparency = 1
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.Anchored = true
    anchor.CFrame = root.CFrame
    anchor.Parent = workspace

    local a0 = Instance.new("Attachment")
    a0.Position = Vector3.new(0, 1.4, 0)
    a0.Parent = anchor
    local a1 = Instance.new("Attachment")
    a1.Position = Vector3.new(0, -1.4, 0)
    a1.Parent = anchor

    local trail = Instance.new("Trail")
    trail.Attachment0 = a0
    trail.Attachment1 = a1
    trail.Color = ColorSequence.new(Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 0, 0))
    trail.Transparency = NumberSequence.new(0, 1)
    trail.LightEmission = 1
    trail.Lifetime = LIFETIME
    trail.Parent = anchor

    local emitter = K.createParticle(anchor, {
        Texture = SLASH_TEXTURE,
        Color = ColorSequence.new(Color3.fromRGB(255, 0, 0)),
        Lifetime = NumberRange.new(0.3, 0.5),
        Speed = NumberRange.new(6, 12),
        SpreadAngle = Vector2.new(360, 360),
        Size = NumberSequence.new(0.9, 0),
        LightEmission = 1,
        Rate = 0,
    })
    emitter:Emit(24)

    K.playSound(SLASH_SOUND, anchor, 1)

    local t0 = tick()
    local conn
    conn = RS.Heartbeat:Connect(function()
        local r = root.Parent and root or nil
        local t = (tick() - t0) / LIFETIME
        if not r or t >= 1 or not anchor.Parent then
            conn:Disconnect()
            return
        end
        anchor.CFrame = r.CFrame * CFrame.Angles(0, 0, math.rad(tilt))
            * CFrame.new(K.lerp(-4, 4, t), 0, -4)
    end)

    K.Services.Debris:AddItem(anchor, DESTROY_AFTER)
end

-- Handler de mensagem: só aceita remetente detectado como EXECUTOR
function S.handleSukunaMessage(sender, index)
    if not CFG.SukunaVFX then return end
    if K.DETECTED_TIERS[sender] ~= "EXECUTOR" then return end
    local i = tonumber(index)
    if not i or i < 1 or i > 3 then return end
    local plr = Players:FindFirstChild(sender)
    if not plr or not plr.Character then return end
    S.spawnSlashVFX(plr.Character, math.floor(i))
end

local function hookCharacter(char)
    if animConn then animConn:Disconnect() animConn = nil end
    task.spawn(function()
        local hum = char:WaitForChild("Humanoid", 10)
        if not hum then return end
        local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 10)
        if not animator then return end
        animConn = animator.AnimationPlayed:Connect(function(track)
            if not broadcasting then return end
            local id = K.animIdOf(track)
            local index = id and M1_IDS[id]
            if not index then return end
            local now = tick()
            if now - lastBroadcast < BROADCAST_GAP then return end
            lastBroadcast = now
            if CFG.SukunaVFX then S.spawnSlashVFX(char, index) end -- o remetente não recebe a própria mensagem
            K.broadcastMessage("SUKUNA:" .. index)
        end)
    end)
end

function S.startBroadcast()
    if not K.canUse("EXECUTOR") then return end
    S.stopBroadcast()
    broadcasting = true
    if LP.Character then hookCharacter(LP.Character) end
    charConn = LP.CharacterAdded:Connect(hookCharacter)
end

function S.stopBroadcast()
    broadcasting = false
    if animConn then animConn:Disconnect() animConn = nil end
    if charConn then charConn:Disconnect() charConn = nil end
end

-- Idempotente: pode ser chamado de novo depois que a key for validada
function S.init()
    if not registered then
        registered = true
        K.on("SUKUNA", S.handleSukunaMessage)
    end
    if K.canUse("EXECUTOR") and CFG.SukunaM1 then
        S.startBroadcast()
    end
end

function S.stopAll()
    S.stopBroadcast()
end

S.init()

return S
