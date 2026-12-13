-- Kovak HUB v19 - emotes
-- Biblioteca de emotes por ID de animação. Animações tocadas no SEU Animator replicam para os
-- outros jogadores, então quem está perto vê o emote mesmo que você não o tenha comprado.
-- Como conseguir os IDs sem digitar:
--   * "Espionar emotes": registra as animações de ação que OUTROS jogadores tocam (emotes deles);
--   * "Aprender os meus": registra as animações que o SEU personagem toca quando você usa emotes.
-- Auto-coletar salva sozinho como emote tudo que parecer emote (nome com emote/dance/taunt...).
-- Limite honesto: não existe como "resgatar" emotes no servidor do jogo; isto é uma biblioteca local.

local K = shared.Kovak
local S = {}
K.mods.emotes = S

local RS = K.Services.RunService
local Players = K.Services.Players
local CFG = K.CFG
local LP = K.LP

S.DEFAULT = {"wave", "point", "dance", "dance2", "dance3", "laugh", "cheer"}
S.candidates = {} -- [id] = {count = n, name = "..."}

local current
local moveConn
local spyEntries = {}
local selfConn
local selfLearning = false
local EMOTE_WORDS = {"emote", "dance", "taunt", "pose", "wave", "sit", "laugh", "cheer", "flex", "salute"}

local function hasId(id)
    for _, e in ipairs(K.Emotes) do
        if e.id == id then return true end
    end
    return false
end

local function animator()
    local h = K.getHum()
    if not h then return nil end
    return h:FindFirstChildOfClass("Animator") or Instance.new("Animator", h)
end

function S.list()
    local names = {}
    for _, e in ipairs(K.Emotes) do table.insert(names, e.name) end
    return names
end

function S.add(name, id)
    id = tostring(id or ""):match("%d+")
    if not id then return false end
    name = (name and name ~= "") and name or ("emote " .. id)
    if hasId(id) then return false end
    table.insert(K.Emotes, {name = name, id = id})
    K.saveConfig()
    K.fire("EMOTES_CHANGED")
    return true
end

function S.remove(name)
    for i, e in ipairs(K.Emotes) do
        if e.name == name then
            table.remove(K.Emotes, i)
            K.saveConfig()
            K.fire("EMOTES_CHANGED")
            return true
        end
    end
    return false
end

function S.stop()
    if current then
        pcall(function() current:Stop(0.15) end)
        current = nil
    end
    if moveConn then moveConn:Disconnect() moveConn = nil end
end

function S.playId(id)
    S.stop()
    local an = animator()
    if not an then return nil end
    local anim = Instance.new("Animation")
    anim.AnimationId = "rbxassetid://" .. tostring(id)
    local ok, track = pcall(function() return an:LoadAnimation(anim) end)
    if not ok or not track then
        K.notify("Emotes", "Não consegui carregar a animação " .. tostring(id), 4)
        return nil
    end
    track.Priority = Enum.AnimationPriority.Action4
    track.Looped = CFG.EmoteLoop and true or false
    track:Play(0.15)
    current = track
    moveConn = RS.Heartbeat:Connect(function()
        local h = K.getHum()
        if not current or not current.IsPlaying then S.stop() return end
        if CFG.EmoteStopOnMove and h and h.MoveDirection.Magnitude > 0.5 then S.stop() end
    end)
    return track
end

function S.play(name)
    for _, e in ipairs(K.Emotes) do
        if e.name == name then return S.playId(e.id) end
    end
    -- emotes padrão do Roblox (dependem do Animate do jogo)
    local h = K.getHum()
    if h then
        local ok = pcall(function() return h:PlayEmote(name) end)
        if ok then return true end
    end
    return nil
end

-- ---------------------------------------------------------------- coleta de IDs
local function looksLikeEmote(track, id)
    local nm = (track.Name or ""):lower()
    local an = ""
    pcall(function() an = (track.Animation.Name or ""):lower() end)
    for _, w in ipairs(EMOTE_WORDS) do
        if nm:find(w, 1, true) or an:find(w, 1, true) then return true end
    end
    return false
end

local function record(track, who)
    local id = K.animIdOf(track)
    if not id or K.ATTACK_ANIMS[id] or K.UPPERCUT_ANIMS[id] then return end
    local p = track.Priority
    if p == Enum.AnimationPriority.Core or p == Enum.AnimationPriority.Idle or p == Enum.AnimationPriority.Movement then return end
    local c = S.candidates[id]
    if not c then
        c = {count = 0, name = (track.Name ~= "" and track.Name) or ("anim " .. id), who = who}
        S.candidates[id] = c
        K.fire("EMOTE_CANDIDATE", id)
    end
    c.count = c.count + 1
    if CFG.EmoteAutoClaim and looksLikeEmote(track, id) and not hasId(id) then
        S.add(c.name, id)
        K.notify("Emotes", "Emote coletado: " .. c.name, 3)
    end
end

local function hookPlayer(plr)
    if plr == LP or spyEntries[plr] then return end
    local entry = {}
    spyEntries[plr] = entry
    local function hookChar(char)
        if entry.track then entry.track:Disconnect() entry.track = nil end
        task.spawn(function()
            local hum = char:WaitForChild("Humanoid", 5)
            local an = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5))
            if an then entry.track = an.AnimationPlayed:Connect(function(t) record(t, plr.Name) end) end
        end)
    end
    entry.char = plr.CharacterAdded:Connect(hookChar)
    if plr.Character then hookChar(plr.Character) end
end

local addedConn
function S.startSpy()
    S.stopSpy()
    CFG.EmoteSpy = true
    for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
    addedConn = Players.PlayerAdded:Connect(hookPlayer)
end

function S.stopSpy()
    CFG.EmoteSpy = false
    if addedConn then addedConn:Disconnect() addedConn = nil end
    for plr, e in pairs(spyEntries) do
        if e.char then e.char:Disconnect() end
        if e.track then e.track:Disconnect() end
        spyEntries[plr] = nil
    end
end

-- Aprender os meus: registra o que o seu próprio personagem toca durante `seconds`
function S.learnMine(seconds)
    if selfLearning then return false end
    local h = K.getHum()
    local an = h and h:FindFirstChildOfClass("Animator")
    if not an then return false end
    selfLearning = true
    K.notify("Emotes", "Use seus emotes agora (" .. seconds .. "s).", seconds)
    selfConn = an.AnimationPlayed:Connect(function(t) record(t, "eu") end)
    task.delay(seconds, function()
        if selfConn then selfConn:Disconnect() selfConn = nil end
        selfLearning = false
        K.notify("Emotes", "Fim. Veja os candidatos na aba Emotes.", 4)
    end)
    return true
end

function S.candidateList()
    local out = {}
    for id, c in pairs(S.candidates) do
        table.insert(out, string.format("%s | %s (%dx, %s)", id, c.name, c.count, c.who or "?"))
    end
    table.sort(out)
    return out
end

function S.stopAll()
    S.stop()
    S.stopSpy()
end

return S
