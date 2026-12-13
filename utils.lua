-- Kovak HUB v19 - utils
-- Base compartilhada: serviços, CFG, classes, helpers, mensagens e calibração.
--
-- Nenhum remote, ID de animação ou nome de objeto do TSB está embutido aqui:
-- tudo isso é gravado por você dentro do jogo (aba Calibração) e salvo em
-- KovakHUB_Config.json. Sem gravar, as funções usam teclas virtuais (só PC).

local previous = shared.Kovak
if type(previous) == "table" and type(previous.destroyAll) == "function" then
    pcall(previous.destroyAll)
end

local K = {}
K.VERSION = "v19"
K.BASE_URL = shared.KovakBaseUrl or "https://raw.githubusercontent.com/ShadowTheTrueAura/kovak-hub/main/"
K.mods = {}
K._conns = {}

local function svc(name)
    local ok, s = pcall(game.GetService, game, name)
    if ok then return s end
    return nil
end

K.Services = {
    Players = svc("Players"),
    RunService = svc("RunService"),
    Workspace = svc("Workspace"),
    UserInputService = svc("UserInputService"),
    Lighting = svc("Lighting"),
    TweenService = svc("TweenService"),
    VirtualUser = svc("VirtualUser"),
    VirtualInputManager = svc("VirtualInputManager"),
    StarterGui = svc("StarterGui"),
    TeleportService = svc("TeleportService"),
    GuiService = svc("GuiService"),
    CoreGui = svc("CoreGui"),
    ReplicatedStorage = svc("ReplicatedStorage"),
    HttpService = svc("HttpService"),
    SoundService = svc("SoundService"),
    ContentProvider = svc("ContentProvider"),
    Debris = svc("Debris"),
    TextChatService = svc("TextChatService"),
}

local Players = K.Services.Players
local RS = K.Services.RunService
local WS = K.Services.Workspace
local UIS = K.Services.UserInputService
K.IS_MOBILE = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and true or false
K.PLATFORM = K.IS_MOBILE and "Mobile" or "PC"
local VIM = K.Services.VirtualInputManager
local RepStorage = K.Services.ReplicatedStorage
local LP = Players.LocalPlayer
K.LP = LP

-- ===================== Classes =====================

K.ClassOrder = {FREE = 1, PREMIUM = 2, VIP = 3, ADMIN = 4, EXECUTOR = 5}
K.ClassColors = {
    FREE = Color3.fromRGB(120, 120, 140),
    PREMIUM = Color3.fromRGB(180, 100, 255),
    VIP = Color3.fromRGB(255, 200, 50),
    ADMIN = Color3.fromRGB(255, 80, 80),
    EXECUTOR = Color3.fromRGB(0, 255, 200),
}
K.KEY_CLASS = nil
K.SIMULATED_CLASS = nil
K.CLASS_KEYS = {
    ["Luffy777"] = "EXECUTOR",
    ["Luffy123"] = "ADMIN",
    ["KovakHUBpremium1979"] = "PREMIUM",
    ["ElHero"] = "FREE",
    ["test2026"] = "VIP",
}
K.KEY_FILE = "KovakHUB_Key.txt"
K.SIMULATE_FILE = "KovakHUB_Simulate.txt"
K.CONFIG_FILE = "KovakHUB_Config.json"
K.DETECTED_TIERS = {}

function K.canUse(required)
    return (K.ClassOrder[K.KEY_CLASS] or 0) >= (K.ClassOrder[required] or 99)
end

function K.getUIClass()
    return K.SIMULATED_CLASS or K.KEY_CLASS
end

function K.canUseUI(required)
    return (K.ClassOrder[K.getUIClass()] or 0) >= (K.ClassOrder[required] or 99)
end

-- ===================== Dados aprendidos no jogo =====================

K.DISCORD_INVITE = "https://discord.gg/324ZRneWac"
K.ATTACK_ANIMS = {}    -- {["<animId>"] = true}: ataques aprendidos
K.UPPERCUT_ANIMS = {["10503381238"] = true, ["13379003796"] = true}  -- uppercut (dispara a auto-tech); some/adicione na Calibração
K.Slots = {}           -- [id] = {calls = {{args = {n = N, ...}, dt = segundos}}, partial = bool}
K.TRASH = {name = nil} -- Instance.Name da lixeira, registrado na aba Calibração
K.status = ""
K.RECORD_REMOTE = "Communicate"

K.SLOT_DEFS = {
    {id = "M1", label = "M1 (soco)", seconds = 5, hint = "Dê UM soco normal"},
    {id = "Block", label = "Block", seconds = 6, hint = "Segure o block por 1s e solte"},
    {id = "Counter", label = "Counter", seconds = 5, hint = "Use o counter"},
    {id = "Dash", label = "Dash para frente", seconds = 5, hint = "Dê um dash para frente"},
    {id = "DashBack", label = "Dash para trás", seconds = 5, hint = "Dê um dash para trás (opcional)"},
    {id = "DashLeft", label = "Dash esquerda", seconds = 5, hint = "Dê um dash para a esquerda (opcional)"},
    {id = "DashRight", label = "Dash direita", seconds = 5, hint = "Dê um dash para a direita (opcional)"},
    {id = "Ult", label = "Ultimate", seconds = 6, hint = "Ative a ultimate (precisa estar pronta)"},
    {id = "Skill1", label = "Golpe 1", seconds = 5, hint = "Use o golpe 1"},
    {id = "Skill2", label = "Golpe 2", seconds = 5, hint = "Use o golpe 2"},
    {id = "Skill3", label = "Golpe 3", seconds = 5, hint = "Use o golpe 3"},
    {id = "Skill4", label = "Golpe 4", seconds = 5, hint = "Use o golpe 4"},
}

-- Teclas de PC, só como último recurso quando um comando não foi gravado.
-- Padrão ASSUMIDO do TSB, não confirmado. No celular teclas virtuais costumam não chegar ao jogo.
K.KEYS = {
    Block = Enum.KeyCode.F, Dash = Enum.KeyCode.Q, Ult = Enum.KeyCode.G,
    Skill1 = Enum.KeyCode.One, Skill2 = Enum.KeyCode.Two,
    Skill3 = Enum.KeyCode.Three, Skill4 = Enum.KeyCode.Four,
}

-- ===================== CFG =====================

K.CFG = {
    -- Movimento
    Speed = 16, SpeedOn = false, JumpPower = 50, JumpOn = false,
    Fly = false, FlySpeed = 60, Noclip = false, InfJump = false,
    Fullbright = false, FPSBoost = false, Antilag = false, AFKSafeZone = false,
    AntiAFK = false, DirectDash = true, DirectInput = true, SkillByTool = false, ShowHUD = true, FaceLock = false, FaceLockRange = 40, ClickTP = false, FOVOn = false, FOV = 70,
    AntiFling = false, NoSlow = false, NoSlowSpeed = 16,
    -- Defesa
    AutoBlock = false, AutoParry = false, AutoCounter = false, AutoEvade = false,
    SkillAssist = false, UltAssist = false, AssistRange = 40, AssistClose = false,
    M1Magnet = false, M1MagnetRange = 14, DashBoost = false, DashBoostFront = 8, DashBoostSide = 8, DashBoostBack = 8,
    BlinkDodge = false, BlinkGap = 0.8, BlinkDist = 9, PunishTP = false, PunishRange = 30, FaceAttacker = false,
    M1Spam = false, M1SpamGap = 0.07, M1SpamNear = true, AlwaysBlock = false, AlwaysBlockRange = 30,
    NoKnockback = false, KnockbackLimit = 25, AirLock = false, HitAndRun = false, HitRunHit = 0.22, HitRunBack = 0.6,
    KillSteal = false, KillStealPct = 0.25, KillStealRange = 250, FlingAura = false, FlingAuraRange = 15,
    LoopTP = false, LoopTPDist = 3, AirWalk = false, MoonGravity = false, GravityValue = 60, Pad = false,
    InfSideDash = false, InfDashDist = 14, InfDashTime = 0.18, InfDashGap = 0.12, InfDashFace = true, InfDashRange = 60,
    InfDashPad = true, InfDashAuto = false, InfDashAutoGap = 0.35, InfDashClean = true,
    Follow = false, StatsHUD = false, StatsRange = 30,
    PingComp = false, WhitelistCsv = "", WhitelistFriends = false,
    ParryRange = 14, ParryDelay = 0.05, BlockHold = 0.45, AttackHeuristic = true,
    AutoEscape = false, EscapePct = 0.3, EscapeBackPct = 0.8,
    -- Ataque
    KillAura = false, AuraRange = 12,
    Aimbot = false, AimRange = 80, AimFOV = 90, AimSmooth = 4, AimRequireHold = true,
    AutoCombo = false, ComboRange = 10, ComboGap = 0.22, ComboPause = 0.7,
    M1Punish = false, PunishHits = 3,
    AutoUlt = false, AutoUltRange = 30,
    Hitbox = false, HitboxSize = 12, HitboxRange = 40, HitboxTransparency = 0.7,
    UnderEnemy = false, UnderEnemyDepth = 6, UnderEnemyRange = 60,
    Underground = false, UndergroundDepth = 20,
    AutoKill = false, KillRange = 500, KillBehind = 4, KillLowestHp = true,
    -- Auto Trashcan
    AutoTrash = false, TrashHpPct = 0.4, TrashAny = false, TrashBehind = 6, TrashSettle = 0.14,
    TrashPunchGap = 0.25, TrashThrowGap = 0.7, TrashAssumeHold = false,
    -- Visual
    ESP = false, ESPRange = 500,
    -- Troll
    FlingPower = 50000, OrbitRadius = 8, OrbitSpeed = 3,
    -- Techs
    AntiKick = true, RandomNames = true, StaffAlert = false, StaffLeave = false, StaffRank = 100, StaffNames = "", KillSound = false,
    MoveReal = true, MoveRange = 60,
    ActionPause = 0.55, SupaDelay = 0.2, SkillBlock = true, SkillBlockRange = 60, SkillAnimMin = 0.7, SkillBlockHold = 4,
    InstantTwisted = false, TwistedHits = 4, TwistedWindow = 1.5, TwistedDelay = 0.36,
    SlamLay = false, SlamDashDelay = 0.1, SlamMax = 0.9, CamTP = false, CamTPRange = 400, SkyGhost = false, SkyHeight = 60, SkyHold = 0.35,
    TechDelayMul = 1, OreoStart = 0.1,
    AntiStun = false, OrbitStrafe = false, StrafeRadius = 7, StrafeSpeed = 2.5, StrafeRange = 40,
    TPBehind = false, TPBehindGap = 1.2, TPBehindDist = 3, TPBehindRange = 60,
    Magnet = false, MagnetDist = 3.5, MagnetRange = 80,
    TopLay = false, TopHeight = 3.2, TopRange = 80,
    -- Assistentes
    DashAssist = false, DashAssistFront = true, DashAssistSide = true, DashAssistRange = 45,
    DashAssistAngle = 0, DashAssistTime = 0.4,
    Camlock = false, CamlockRange = 70, CamlockSmooth = 0.35, CamlockLead = 0.06,
    SideDodge = false, SideDodgeGap = 3.5,
    TargetHUD = false, Radar = false, RadarRange = 120, Tracers = false, DamageNumbers = false,
    AutoRejoin = false, AutoTaunt = false, Streamer = false, PanicButton = false,
    -- Defesa avançada / Black Flash / Farm
    HitMoment = 0.25, PerfectLead = 0.2, BlockAfter = 0.3, BlockRegap = 0.12, BlockMaxHold = 1.3, PredictiveBlock = true,
    AutoBlackFlash = false, BFGap = 0.1, BFAfterHit = 0.03,
    AutoRagdollCancel = false, RagdollLead = 0.12,
    EmoteLoop = false, EmoteStopOnMove = true, EmoteAutoClaim = false, EmoteSpy = false,
    AutoSkills = false, SkillGap = 3, SkillRange = 25,
    AutoSkill1 = true, AutoSkill2 = true, AutoSkill3 = true, AutoSkill4 = true,
    AutoFarm = false, FarmDummies = true, FarmPlayers = true, FarmLowest = false,
    FarmGap = 0.24, FarmBehind = 3, FarmSkills = true, FarmRange = 400,
    SpeedCFrame = true,
    -- Void Trap
    VoidTrap = false, VoidHold = 4, VoidGrab = 1.2, VoidChar = "auto", TrashLead = 0.12, VoidDelay = 0.35, VoidMargin = 25, VoidReturnDelay = 0.1,
    VoidSkill1 = false, VoidSkill2 = true, VoidSkill3 = false, VoidSkill4 = false,
    -- Alvos
    TargetDummies = true,
    -- Extras free
    Xray = false, NoFog = false, ClockOn = false, ClockTime = 14, MaxZoom = false,
    Spin = false, SpinSpeed = 10, AntiVoid = false, NoEffects = false, FaceNearest = false,
    Movesets = false, UltChargeRate = 3, UltChargePerHit = 4,
    -- Auras / executor extras
    AuraStyle = "destruicao", Clones = false, Meteors = false, Rainbow = false,
    SupaTime = 0.8, SupaGap = 0.15, SupaRange = 25, SupaStick = 3.5,
    -- Executor
    SukunaM1 = true, SukunaVFX = true,
    WalkId = "rbxassetid://656117400",
    FlyId = "rbxassetid://616006778",
    IdleId = "rbxassetid://616006778",
}

-- ===================== Debug / log / notify =====================

local debugOn = false
local logBuffer = {}

function K.log(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    local line = table.concat(parts, " ")
    table.insert(logBuffer, line)
    if #logBuffer > 200 then table.remove(logBuffer, 1) end
    print("[Kovak] " .. line)
end

function K.debugPrint(...)
    if debugOn then K.log("[dbg]", ...) end
end

function K.setDebug(on)
    debugOn = on and true or false
end

function K.notify(title, text, duration)
    duration = duration or 4
    if K.WindUI then
        local ok = pcall(function()
            K.WindUI:Notify({Title = tostring(title), Content = tostring(text), Duration = duration})
        end)
        if ok then return end
    end
    local ok = pcall(function()
        K.Services.StarterGui:SetCore("SendNotification", {
            Title = tostring(title), Text = tostring(text), Duration = duration,
        })
    end)
    if not ok then K.log(title, text) end
end

-- ===================== Matemática =====================

function K.clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

function K.round(v, dec)
    local m = 10 ^ (dec or 0)
    return math.floor(v * m + 0.5) / m
end

function K.lerp(a, b, t)
    return a + (b - a) * t
end

function K.lerpVec(a, b, t)
    return a:Lerp(b, t)
end

function K.distance(a, b)
    return (a - b).Magnitude
end

function K.normalizeSafe(v)
    if v.Magnitude < 1e-6 then return Vector3.zero end
    return v.Unit
end

local fpsValue = 60
local fpsConn = RS.Heartbeat:Connect(function(dt)
    if dt > 0 then fpsValue = fpsValue + ((1 / dt) - fpsValue) * 0.1 end
end)
table.insert(K._conns, fpsConn)

function K.getFPS()
    return fpsValue
end

function K.getPing()
    local ok, v = pcall(function()
        return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(v) == "number" then return v end
    return 0
end

-- Ângulo em graus entre dois vetores
function K.angleBetween(a, b)
    if a.Magnitude < 1e-6 or b.Magnitude < 1e-6 then return 0 end
    return math.deg(math.acos(K.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

-- Eixos: Y para cima, forward = -Z (convenção Roblox). yaw/pitch em graus.
function K.vectorFromAngle(yawDeg, pitchDeg)
    local y, p = math.rad(yawDeg), math.rad(pitchDeg)
    return Vector3.new(math.sin(y) * math.cos(p), math.sin(p), -math.cos(y) * math.cos(p))
end

function K.randomVector(mag)
    local v = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
    return K.normalizeSafe(v) * (mag or 1)
end

function K.rotateVector(v, axis, deg)
    return CFrame.fromAxisAngle(K.normalizeSafe(axis), math.rad(deg)):VectorToWorldSpace(v)
end

function K.vectorToCFrame(pos, look)
    if look.Magnitude < 1e-6 then return CFrame.new(pos) end
    return CFrame.lookAt(pos, pos + look)
end

function K.cframeToVector(cf)
    return cf.Position, cf.LookVector
end

function K.lookAt(from, to)
    if (to - from).Magnitude < 1e-4 then return CFrame.new(from) end
    return CFrame.lookAt(from, to)
end

function K.noise(x, y, z)
    return math.noise(x or 0, y or 0, z or 0)
end

-- Retorna valor suavizado em [0,1]
function K.smoothNoise(t, freq)
    return (math.noise(t * (freq or 1), 0, 0) + 1) / 2
end

-- ===================== Personagem / inimigos =====================

function K.getRoot(char)
    char = char or LP.Character
    return char and char:FindFirstChild("HumanoidRootPart") or nil
end

function K.getHRP(plr)
    plr = plr or LP
    return K.getRoot(plr.Character)
end

function K.getHum(char)
    char = char or LP.Character
    return char and char:FindFirstChildOfClass("Humanoid") or nil
end

function K.isAlive(char)
    local hum = K.getHum(char)
    return hum ~= nil and hum.Health > 0 and K.getRoot(char) ~= nil
end

local function enemyInfo(plr, origin)
    local char = plr.Character
    if not K.isAlive(char) then return nil end
    local root = K.getRoot(char)
    local pos = root.Position
    if pos.X ~= pos.X or pos.Y ~= pos.Y or pos.Z ~= pos.Z then return nil end
    return {
        player = plr, char = char, root = root, hum = K.getHum(char),
        dist = (pos - origin).Magnitude,
    }
end

-- Dummies (bonecos de treino): qualquer Humanoid fora de jogadores, para testar techs
local dummyCache, dummyT, dummyWrap = {}, 0, {}
local function scanDummies()
    if tick() - dummyT < 2 then return dummyCache end
    dummyT = tick()
    local out = {}
    for _, h in ipairs(WS:GetDescendants()) do
        if h:IsA("Humanoid") and h.Health > 0 then
            local m = h.Parent
            if m and m:IsA("Model") and m ~= LP.Character
                and not Players:GetPlayerFromCharacter(m) and m:FindFirstChild("HumanoidRootPart") then
                table.insert(out, m)
            end
        end
    end
    dummyCache = out
    return out
end

local function dummyInfo(model, origin)
    if not K.isAlive(model) then return nil end
    local root = K.getRoot(model)
    if not root then return nil end
    local pseudo = dummyWrap[model]
    if not pseudo then
        pseudo = {Name = model.Name, DisplayName = model.Name, UserId = 0, Character = model, IsDummy = true}
        dummyWrap[model] = pseudo
    end
    return {player = pseudo, char = model, root = root, hum = K.getHum(model), dist = (root.Position - origin).Magnitude, dummy = true}
end

local wlCache, wlCsv = {}, nil
local friendCache = {}
function K.isWhitelisted(plr)
    local csv = K.CFG.WhitelistCsv or ""
    if csv ~= wlCsv then
        wlCsv = csv
        wlCache = {}
        for name in string.gmatch(csv, "[^,;%s]+") do wlCache[string.lower(name)] = true end
    end
    if wlCache[string.lower(plr.Name)] or wlCache[string.lower(plr.DisplayName)] then return true end
    if K.CFG.WhitelistFriends then
        local v = friendCache[plr.UserId]
        if v == nil then
            local ok, r = pcall(function() return LP:IsFriendsWith(plr.UserId) end)
            v = ok and r or false
            friendCache[plr.UserId] = v
        end
        return v
    end
    return false
end

function K.getEnemiesInRange(range, origin)
    local myRoot = K.getRoot()
    if not myRoot then return {} end
    origin = origin or myRoot.Position
    local list = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and not K.isWhitelisted(plr) then
            local info = enemyInfo(plr, origin)
            if info and info.dist <= (range or math.huge) then table.insert(list, info) end
        end
    end
    if K.CFG.TargetDummies ~= false then
        for _, m in ipairs(scanDummies()) do
            local info = dummyInfo(m, origin)
            if info and info.dist <= (range or math.huge) then table.insert(list, info) end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    return list
end

function K.closestEnemy(range)
    return K.getEnemiesInRange(range)[1]
end

function K.getLowestHpEnemy(range)
    local best
    for _, e in ipairs(K.getEnemiesInRange(range)) do
        if not best or e.hum.Health < best.hum.Health then best = e end
    end
    return best
end

function K.getHighestHpEnemy(range)
    local best
    for _, e in ipairs(K.getEnemiesInRange(range)) do
        if not best or e.hum.Health > best.hum.Health then best = e end
    end
    return best
end

function K.getFarthestEnemy(range)
    local list = K.getEnemiesInRange(range)
    return list[#list]
end

-- minDot: cosseno mínimo entre o forward do jogador e a direção ao alvo
function K.getEnemiesInDirection(range, minDot)
    local myRoot = K.getRoot()
    if not myRoot then return {} end
    local out = {}
    for _, e in ipairs(K.getEnemiesInRange(range)) do
        local dir = K.normalizeSafe(e.root.Position - myRoot.Position)
        if dir:Dot(myRoot.CFrame.LookVector) >= (minDot or 0.5) then table.insert(out, e) end
    end
    return out
end

-- ===================== Input =====================
-- Comandos do jogo (M1, block, dash...) saem pelo RemoteEvent "Communicate"
-- com os argumentos GRAVADOS por você. Sem gravação, cai em teclas virtuais.

K.suppressM1Until = 0
K.seqCancel = false

local DIR_KEYS = {
    fwd = Enum.KeyCode.W, back = Enum.KeyCode.S,
    left = Enum.KeyCode.A, right = Enum.KeyCode.D,
}
local DASH_SLOT = {fwd = "Dash", back = "DashBack", left = "DashLeft", right = "DashRight"}
local warnedSlots = {}

function K.keyDown(kc)
    if not kc then return end
    pcall(VIM.SendKeyEvent, VIM, true, kc, false, game)
end

function K.keyUp(kc)
    if not kc then return end
    pcall(VIM.SendKeyEvent, VIM, false, kc, false, game)
end

function K.key(kc, hold)
    if not kc then return end
    K.keyDown(kc)
    if hold and hold > 0 then task.wait(hold) end
    K.keyUp(kc)
end

local function screenCenter()
    local cam = WS.CurrentCamera
    if cam then return cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2 end
    return 400, 300
end

-- Procura "Communicate" no personagem primeiro, depois no ReplicatedStorage
function K.getDashRemote()
    local char = LP.Character
    local r = char and char:FindFirstChild(K.RECORD_REMOTE)
    if r and r:IsA("RemoteEvent") then return r end
    r = RepStorage:FindFirstChild(K.RECORD_REMOTE, true)
    if r and r:IsA("RemoteEvent") then return r end
    return nil
end

function K.hasSlot(id)
    local s = K.Slots[id]
    return s ~= nil and s.calls ~= nil and #s.calls > 0
end

-- Instâncias gravadas (ex.: a Tool do golpe) ficam inválidas depois de respawn/troca de personagem:
-- procura a equivalente pelo nome/classe no personagem atual e na mochila.
local function liveInstance(v)
    if v.Parent ~= nil and v:IsDescendantOf(game) then return v end
    local char, bp = LP.Character, LP:FindFirstChildOfClass("Backpack")
    for _, holder in ipairs({char, bp}) do
        if holder then
            local f = holder:FindFirstChild(v.Name)
            if f and f.ClassName == v.ClassName then return f end
        end
    end
    return v
end

local function remapArg(v, depth)
    local tv = typeof(v)
    if tv == "Instance" then return liveInstance(v) end
    -- mira ao vivo (usada no arremesso da lixeira): troca posições gravadas pela posição do alvo
    if K.aimOverride then
        if tv == "Vector3" then return K.aimOverride end
        if tv == "CFrame" then
            local r = K.getRoot()
            if r then return CFrame.lookAt(r.Position, K.aimOverride) end
        end
    end
    if tv == "table" and depth < 5 then
        local out = {}
        for k, x in pairs(v) do out[k] = remapArg(x, depth + 1) end
        return out
    end
    return v
end

local function fireArgs(args)
    local r = K.getDashRemote()
    if not r then return false end
    local n = args.n or #args
    local mapped = {}
    for i = 1, n do mapped[i] = remapArg(args[i], 0) end
    local ok, err = pcall(function()
        r:FireServer(table.unpack(mapped, 1, n))
    end)
    if not ok then K.debugPrint("fireArgs", err) end
    return ok
end

-- Reproduz chamadas gravadas respeitando os intervalos originais.
-- Usa tempo ABSOLUTO (não soma esperas), então o erro de cada espera não se acumula.
function K.replay(calls, i0, i1, cancelable)
    i0 = i0 or 1
    i1 = i1 or #calls
    local mul = cancelable and (K.CFG.TechDelayMul or 1) or 1
    local t0, acc = os.clock(), 0
    for i = i0, i1 do
        local c = calls[i]
        if cancelable and K.seqCancel then return false end
        if i > i0 then acc = acc + (c.dt or 0) * mul end
        while os.clock() - t0 < acc do
            if cancelable and K.seqCancel then return false end
            RS.Heartbeat:Wait()
        end
        fireArgs(c.args)
    end
    return true
end

function K.fireSlot(id)
    local s = K.Slots[id]
    if not s or not s.calls or #s.calls == 0 then return false end
    if #s.calls == 1 then return fireArgs(s.calls[1].args) end
    task.spawn(K.replay, s.calls, 1, #s.calls, false)
    return true
end

function K.needSlot(id)
    if warnedSlots[id] then return end
    warnedSlots[id] = true
    K.notify("Calibração", "Grave \"" .. id .. "\" na aba Calibração. Sem isso a função só funciona com teclado (PC).", 7)
end

-- Entradas diretas pelo Communicate do personagem (formatos do próprio jogo): funcionam no celular sem teclado
local function ownComm()
    local char = LP.Character
    local rem = char and char:FindFirstChild("Communicate")
    if rem and rem:IsA("RemoteEvent") then return rem end
end
function K.directM1()
    if K.CFG.DirectInput == false then return false end
    local rem = ownComm()
    if not rem then return false end
    return (pcall(function()
        rem:FireServer({Mobile = true, Goal = "LeftClick"})
        task.delay(0.05, function() pcall(function() rem:FireServer({Mobile = true, Goal = "LeftClickRelease"}) end) end)
    end))
end
function K.directBlock(on)
    if K.CFG.DirectInput == false then return false end
    local rem = ownComm()
    if not rem then return false end
    return (pcall(function()
        rem:FireServer({Goal = on and "KeyPress" or "KeyRelease", Key = Enum.KeyCode.F})
    end))
end
-- Usa um golpe direto pela ferramenta (Console Move), pelo nome exato
function K.useTool(name)
    local rem = ownComm()
    if not rem then return false end
    local tool = LP.Backpack:FindFirstChild(name) or (LP.Character and LP.Character:FindFirstChild(name))
    if not tool then return false end
    return (pcall(function() rem:FireServer({Tool = tool, Goal = "Console Move"}) end))
end
function K.toolList()
    local out = {}
    for _, t in ipairs(LP.Backpack:GetChildren()) do if t:IsA("Tool") then out[#out + 1] = t.Name end end
    if LP.Character then for _, t in ipairs(LP.Character:GetChildren()) do if t:IsA("Tool") then out[#out + 1] = t.Name end end end
    return out
end
local COUNTER_TOOLS = {"Split Second Counter", "Prey's Peril", "Death Counter"}
function K.m1()
    if tick() < K.suppressM1Until then return end
    if K.directM1() then return end
    if K.fireSlot("M1") then return end
    if not UIS.KeyboardEnabled then K.needSlot("M1") end
    local x, y = screenCenter()
    pcall(VIM.SendMouseButtonEvent, VIM, x, y, 0, true, game, 0)
    pcall(VIM.SendMouseButtonEvent, VIM, x, y, 0, false, game, 0)
end

local m1Held = false
function K.holdM1(on)
    local x, y = screenCenter()
    if on and not m1Held then
        m1Held = true
        pcall(VIM.SendMouseButtonEvent, VIM, x, y, 0, true, game, 0)
    elseif not on and m1Held then
        m1Held = false
        pcall(VIM.SendMouseButtonEvent, VIM, x, y, 0, false, game, 0)
    end
end

-- Block: primeira chamada gravada = apertar, última = soltar
function K.block(on)
    if K.directBlock(on) then return end
    local s = K.Slots.Block
    if s and s.calls and #s.calls > 0 then
        if on then
            fireArgs(s.calls[1].args)
        elseif #s.calls > 1 then
            fireArgs(s.calls[#s.calls].args)
        end
        return
    end
    if not UIS.KeyboardEnabled then K.needSlot("Block") end
    if on then K.keyDown(K.KEYS.Block) else K.keyUp(K.KEYS.Block) end
end

-- Dash direto pelo Communicate do próprio personagem (não exige gravar o dash)
local DIRECT_KEY = {fwd = Enum.KeyCode.W, back = Enum.KeyCode.S, left = Enum.KeyCode.A, right = Enum.KeyCode.D}
function K.directDash(dir)
    if K.CFG.DirectDash == false then return false end
    local char = LP.Character
    local rem = char and char:FindFirstChild("Communicate")
    if not rem or not rem:IsA("RemoteEvent") then return false end
    local ok = pcall(function()
        rem:FireServer({Dash = DIRECT_KEY[dir] or Enum.KeyCode.W, Key = Enum.KeyCode.Q, Goal = "KeyPress"})
    end)
    return ok
end

function K.dash(dir)
    dir = dir or "fwd"
    local id = DASH_SLOT[dir] or "Dash"
    if K.directDash(dir) then return end
    if K.fireSlot(id) then return end
    if id ~= "Dash" and K.fireSlot("Dash") then return end
    local dk = DIR_KEYS[dir]
    if dk then K.keyDown(dk) end
    K.key(K.KEYS.Dash)
    if dk then task.delay(0.06, function() K.keyUp(dk) end) end
end
K.fireQ = K.dash

function K.counter()
    for _, n in ipairs(COUNTER_TOOLS) do if K.useTool(n) then return end end
    if not K.fireSlot("Counter") then K.needSlot("Counter") end
end

function K.ult()
    if K.fireSlot("Ult") then return end
    K.key(K.KEYS.Ult)
end

function K.skill(n)
    local id = "Skill" .. tostring(n)
    if K.CFG.SkillByTool then
        local tools = {}
        for _, t in ipairs(LP.Backpack:GetChildren()) do if t:IsA("Tool") then tools[#tools + 1] = t.Name end end
        if tools[n] and K.useTool(tools[n]) then return end
    end
    if K.fireSlot(id) then return end
    K.key(K.KEYS[id])
end

function K.jump()
    local hum = K.getHum()
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end

function K.techWait(t)
    task.wait((t or 0) * (K.CFG.TechDelayMul or 1))
end

-- ===================== Gravador de remotes =====================
-- Instala um hook em __namecall e guarda o que o PRÓPRIO JOGO envia ao
-- "Communicate" enquanto você faz a ação. Requer hookmetamethod no executor.

K.CAN_RECORD = (typeof(hookmetamethod) == "function") and (typeof(getnamecallmethod) == "function")

local recState = nil
local hookInstalled = false
local watchOut = false
local skillWired = false

local function copyArg(v, depth)
    if type(v) == "table" then
        if depth > 5 then return nil end
        local out = {}
        for k, x in pairs(v) do
            local tk = type(k)
            if tk == "string" or tk == "number" then out[k] = copyArg(x, depth + 1) end
        end
        return out
    end
    return v
end

local function installHook()
    if hookInstalled then return true end
    if not K.CAN_RECORD then return false end
    local old
    local function handler(self, ...)
        local method = getnamecallmethod()
        if K.dashHook and method == "FireServer" and typeof(self) == "Instance"
            and self.Name == K.RECORD_REMOTE and not (checkcaller and checkcaller()) then
            local packed = table.pack(...)
            local copy = {n = packed.n}
            for i = 1, packed.n do copy[i] = copyArg(packed[i], 0) end
            local kind = K.classifyDash and K.classifyDash(copy)
            if kind then pcall(K.dashHook, kind) end
        end
        if K.actionHook and method == "FireServer" and typeof(self) == "Instance"
            and self.Name == K.RECORD_REMOTE and not (checkcaller and checkcaller()) then
            local packed = table.pack(...)
            local copy = {n = packed.n}
            for i = 1, packed.n do copy[i] = copyArg(packed[i], 0) end
            local kind = K.classifyAction and K.classifyAction(copy)
            if kind then
                pcall(K.actionHook, kind)
                -- Sky Ghost: adia o envio do comando até o personagem descer (o servidor vê a posição)
                local okD, d = false, nil
                if K.actionDelay then okD, d = pcall(K.actionDelay, kind) end
                if okD and type(d) == "number" and d > 0 then
                    task.delay(d, function()
                        pcall(function() self.FireServer(self, table.unpack(packed, 1, packed.n)) end)
                    end)
                    return
                end
            end
        end
        if watchOut and method == "FireServer" and typeof(self) == "Instance"
            and self.Name == K.RECORD_REMOTE and not (checkcaller and checkcaller()) then
            local packed = table.pack(...)
            local copy = {n = packed.n}
            for i = 1, packed.n do copy[i] = copyArg(packed[i], 0) end
            task.defer(function() K.fire("REMOTE_OUT", copy) end)
        end
        local rs = recState
        if rs and method == "FireServer" and typeof(self) == "Instance"
            and not (checkcaller and checkcaller()) then
            local nm = self.Name
            if nm == K.RECORD_REMOTE then
                local packed = table.pack(...)
                local copy = {n = packed.n}
                for i = 1, packed.n do copy[i] = copyArg(packed[i], 0) end
                local now = tick()
                rs.firstAt = rs.firstAt or now
                table.insert(rs.calls, {args = copy, dt = rs.last and math.min(now - rs.last, 2) or 0})
                rs.last = now
            else
                rs.seen[nm] = true
            end
        end
        return old(self, ...)
    end
    local fn = handler
    if newcclosure then
        local okW, wrapped = pcall(newcclosure, handler)
        if okW and wrapped then fn = wrapped end
    end
    local ok, res = pcall(hookmetamethod, game, "__namecall", fn)
    if ok and res then
        old = res
        hookInstalled = true
    end
    return hookInstalled
end

-- Vigia o que o JOGO envia ao servidor (sem gravar). Dispara "REMOTE_OUT" e "SKILL_USED".
local function sameArgs(a, b)
    if not a or not b or a.n ~= b.n then return false end
    for i = 1, a.n do
        local x, y = a[i], b[i]
        local tx = typeof(x)
        if tx ~= typeof(y) then return false end
        if tx == "table" then
            for k, v in pairs(x) do
                local tv = typeof(v)
                if tv ~= "table" and tv ~= "Instance" and tv ~= "Vector3" and tv ~= "CFrame" and y[k] ~= v then
                    return false
                end
            end
        elseif tx ~= "Instance" and tx ~= "Vector3" and tx ~= "CFrame" and x ~= y then
            return false
        end
    end
    return true
end

-- Classifica uma chamada de dash do JOGO pelos comandos gravados na Calibração
-- (DashLeft, DashRight, DashBack e por último Dash). Retorna "left"/"right"/"back"/"front" ou nil.
function K.classifyDash(args)
    for _, p in ipairs({{"DashLeft", "left"}, {"DashRight", "right"}, {"DashBack", "back"}, {"Dash", "front"}}) do
        local slot = K.Slots[p[1]]
        if slot and slot.calls and slot.calls[1] and sameArgs(args, slot.calls[1].args) then return p[2] end
    end
    return nil
end

-- Classifica qualquer ação do JOGO pelos comandos gravados na Calibração.
function K.classifyAction(args)
    for _, id in ipairs({"Ult", "Skill1", "Skill2", "Skill3", "Skill4", "Counter",
        "DashLeft", "DashRight", "DashBack", "Dash", "M1"}) do
        local slot = K.Slots[id]
        if slot and slot.calls and slot.calls[1] and sameArgs(args, slot.calls[1].args) then return id end
    end
    return nil
end

local actionHandlers = {}
local function actionDispatch(id)
    for _, f in pairs(actionHandlers) do pcall(f, id) end
end

-- Vários módulos podem ouvir as ações do jogo (M1, golpes, ult, dash) pelo mesmo hook.
function K.setActionHandler(name, fn)
    actionHandlers[name] = fn
    if next(actionHandlers) then
        if not K.actionHook then
            K.actionHook = actionDispatch
            if not installHook() then
                K.actionHook = nil
                return false
            end
        end
    else
        K.actionHook = nil
    end
    return true
end

-- Pausa recursos de "colar no inimigo" enquanto você usa golpe/ult/dash (senão o TP impede o ataque).
K.actionBusyUntil = 0
local trackCount, trackAnimConn = 0, nil
function K.actionBusy() return tick() < K.actionBusyUntil end
function K.trackActions(on)
    trackCount = math.max(0, trackCount + (on and 1 or -1))
    if trackCount == 1 and on then
        K.setActionHandler("busy", function(id)
            if id == "M1" then return end
            K.actionBusyUntil = math.max(K.actionBusyUntil, tick() + (K.CFG.ActionPause or 0.55))
        end)
        -- sem hook (ou no PC): pelas animações longas de ação do SEU personagem
        local function watchChar(char)
            if trackAnimConn then trackAnimConn:Disconnect() trackAnimConn = nil end
            local hum = char and char:WaitForChild("Humanoid", 5)
            local an = hum and (hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 5))
            if an then
                trackAnimConn = an.AnimationPlayed:Connect(function(tr)
                    local okL, len = pcall(function() return tr.Length end)
                    local okP, looped = pcall(function() return tr.Looped end)
                    if okL and okP and not looped and len >= 0.5 then
                        K.actionBusyUntil = math.max(K.actionBusyUntil, tick() + math.min(len, 1.0) * 0.8)
                    end
                end)
            end
        end
        task.spawn(watchChar, LP.Character)
        K.trackCharConn = LP.CharacterAdded:Connect(function(c) task.spawn(watchChar, c) end)
    elseif trackCount == 0 then
        K.setActionHandler("busy", nil)
        if trackAnimConn then trackAnimConn:Disconnect() trackAnimConn = nil end
        if K.trackCharConn then K.trackCharConn:Disconnect() K.trackCharConn = nil end
    end
end

-- Handler chamado SINCRONAMENTE antes do envio de qualquer ação reconhecida.
function K.enableActionHook(fn)
    return K.setActionHandler("legacy", fn)
end

function K._oldEnableActionHook(fn)
    K.actionHook = fn
    if fn then
        if not installHook() then
            K.notify("Power", "Executor sem hookmetamethod: assistentes por ação indisponíveis.", 6)
            K.actionHook = nil
            return false
        end
    end
    return true
end

-- Registra uma função chamada SINCRONAMENTE (antes do envio) quando o jogo dá um dash.
function K.enableDashHook(fn)
    K.dashHook = fn
    if fn then
        if not installHook() then
            K.notify("Dash Assist", "Executor sem hookmetamethod: não dá para interceptar o dash.", 6)
            K.dashHook = nil
            return false
        end
    end
    return true
end

function K.watchSkills(on)
    watchOut = on and true or false
    if on then
        if not installHook() then
            K.notify("Skills", "Executor sem hookmetamethod: use o botão manual.", 6)
            watchOut = false
            return false
        end
        if not skillWired then
            skillWired = true
            K.on("REMOTE_OUT", function(args)
                for n = 1, 4 do
                    local id = "Skill" .. n
                    local slot = K.Slots[id]
                    if slot and slot.calls and slot.calls[1] and sameArgs(args, slot.calls[1].args) then
                        K.fire("SKILL_USED", id, n)
                        break
                    end
                end
            end)
        end
    end
    return true
end

function K.startRecording(seconds, onDone)
    if recState then
        K.notify("Calibração", "Já existe uma gravação em andamento.", 3)
        return false
    end
    if not K.CAN_RECORD then
        K.notify("Calibração", "Seu executor não tem hookmetamethod/getnamecallmethod: não dá para gravar.", 8)
        return false
    end
    if not installHook() then
        K.notify("Calibração", "Falha ao instalar o hook de remotes.", 6)
        return false
    end
    local rs = {calls = {}, last = nil, seen = {}, t0 = tick()}
    recState = rs
    task.delay(seconds, function()
        if recState ~= rs then return end
        recState = nil
        if onDone then onDone(rs.calls, rs.seen, rs) end
    end)
    return true
end

function K.cancelRecording()
    recState = nil
end

local function hasSpatial(v, depth)
    local t = typeof(v)
    if t == "Vector3" or t == "CFrame" then return true end
    if t == "table" and depth < 5 then
        for _, x in pairs(v) do
            if hasSpatial(x, depth + 1) then return true end
        end
    end
    return false
end

function K.callsHaveSpatial(calls)
    for _, c in ipairs(calls) do
        if hasSpatial(c.args, 0) then return true end
    end
    return false
end

function K.recordSlot(id, label, hint, seconds)
    local def
    for _, d in ipairs(K.SLOT_DEFS) do
        if d.id == id then def = d break end
    end
    label = label or (def and def.label) or id
    hint = hint or (def and def.hint) or "Faça a ação"
    seconds = seconds or (def and def.seconds) or 6
    local camSamples, camConn
    local isTech = tostring(id):sub(1, 5) == "tech:"
    local started = K.startRecording(seconds, function(calls, seen, rs)
        if camConn then camConn:Disconnect() camConn = nil end
        if #calls == 0 then
            local names = {}
            for nm in pairs(seen) do table.insert(names, nm) end
            local extra = #names > 0 and (" Outros remotes vistos: " .. table.concat(names, ", ") .. ".") or ""
            K.notify("Calibração", "Nada capturado para " .. label .. ". Faça a ação logo depois de tocar em Gravar." .. extra, 9)
            K.fire("SLOT_RESULT", id, false)
            return
        end
        local slot = {calls = calls}
        if isTech and camSamples and #camSamples > 1 then
            local off = (rs and rs.firstAt and rs.t0) and (rs.firstAt - rs.t0) or 0
            local out = {}
            for _, s in ipairs(camSamples) do
                if s.t - off >= -0.6 then
                    table.insert(out, {t = math.floor((s.t - off) * 1000) / 1000, x = s.x, y = s.y, z = s.z})
                end
            end
            if #out > 1 then slot.cam = out end
        end
        K.Slots[id] = slot
        K.saveConfig()
        local warn = K.callsHaveSpatial(calls) and " Atenção: o comando carrega posição/direção gravada." or ""
        K.notify("Calibração", label .. " gravado (" .. #calls .. " chamada(s))." .. warn, 6)
        K.fire("SLOT_CHANGED", id)
    end)
    if started and isTech then
        camSamples = {}
        local t0, acc = tick(), 0
        camConn = RS.Heartbeat:Connect(function(dt)
            acc = acc + dt
            if acc < 0.05 then return end
            acc = 0
            local cam = WS.CurrentCamera
            if cam then
                local l = cam.CFrame.LookVector
                table.insert(camSamples, {t = tick() - t0, x = math.floor(l.X * 1e4) / 1e4, y = math.floor(l.Y * 1e4) / 1e4, z = math.floor(l.Z * 1e4) / 1e4})
            end
        end)
    end
    if started then
        K.notify("Gravando: " .. label, hint .. ". Você tem " .. seconds .. "s. AGORA!", seconds)
    end
    return started
end

-- Reproduz a câmera gravada (direção do olhar) em paralelo à tech. Gira em volta do foco.
function K.playCam(cam, mul)
    if not cam or #cam < 2 then return end
    mul = (mul and mul > 0) and mul or 1
    local name = "KovakCam"
    pcall(function() RS:UnbindFromRenderStep(name) end)
    local start = os.clock()
    local idx = 1
    RS:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
        local c = WS.CurrentCamera
        local t = (os.clock() - start) / mul
        if not c or K.seqCancel or t > cam[#cam].t + 0.1 then
            pcall(function() RS:UnbindFromRenderStep(name) end)
            return
        end
        while idx < #cam - 1 and cam[idx + 1].t < t do idx = idx + 1 end
        local a, b = cam[idx], cam[idx + 1]
        local span = b.t - a.t
        local f = span > 0 and math.clamp((t - a.t) / span, 0, 1) or 0
        local look = Vector3.new(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f, a.z + (b.z - a.z) * f)
        if look.Magnitude < 0.01 then return end
        look = look.Unit
        local focus = c.Focus.Position
        local dist = math.max((c.CFrame.Position - focus).Magnitude, 0.5)
        c.CFrame = CFrame.lookAt(focus - look * dist, focus)
    end)
end

function K.clearSlot(id)
    K.Slots[id] = nil
    K.saveConfig()
    K.fire("SLOT_CHANGED", id)
end

-- ===================== Hooks de animação =====================

function K.animIdOf(track)
    local ok, id = pcall(function() return track.Animation.AnimationId end)
    if not ok or type(id) ~= "string" then return nil end
    return id:match("%d+")
end

local learnState = nil
local animConn
function K.hookAnimations(char)
    if animConn then animConn:Disconnect() animConn = nil end
    char = char or LP.Character
    if not char then return end
    task.spawn(function()
        local hum = char:WaitForChild("Humanoid", 10)
        if not hum then return end
        local animator = hum:FindFirstChildOfClass("Animator") or hum:WaitForChild("Animator", 10)
        if not animator then return end
        animConn = animator.AnimationPlayed:Connect(function(track)
            local id = K.animIdOf(track)
            if not id then return end
            if learnState and not track.Looped then learnState.found[id] = true end
            if K.UPPERCUT_ANIMS[id] then
                K.didUppercut = tick()
                K.fire("UPPERCUT", id)
            end
        end)
    end)
end

function K.initAnimHook()
    table.insert(K._conns, LP.CharacterAdded:Connect(function(c) K.hookAnimations(c) end))
    if LP.Character then K.hookAnimations(LP.Character) end
end

-- Aprende IDs das animações NÃO repetitivas que o SEU personagem toca durante a janela.
-- kind: "attack" (qualquer ataque) ou "uppercut".
function K.learnAnimations(kind, seconds, onDone)
    if learnState then return false end
    local target = (kind == "uppercut") and K.UPPERCUT_ANIMS or K.ATTACK_ANIMS
    local st = {found = {}}
    learnState = st
    K.notify("Aprendendo animações", "Faça SÓ o ataque agora (" .. seconds .. "s).", seconds)
    task.delay(seconds, function()
        learnState = nil
        local n = 0
        for id in pairs(st.found) do
            if not target[id] then
                target[id] = true
                n = n + 1
            end
        end
        if n > 0 then K.saveConfig() end
        K.notify("Calibração", n .. " animação(ões) nova(s) aprendida(s).", 5)
        K.fire("ANIMS_CHANGED", kind)
        if onDone then onDone(n) end
    end)
    return true
end

function K.clearLearned(kind)
    local target = (kind == "uppercut") and K.UPPERCUT_ANIMS or K.ATTACK_ANIMS
    for id in pairs(target) do target[id] = nil end
    K.saveConfig()
    K.fire("ANIMS_CHANGED", kind)
end

function K.countSet(set)
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    return n
end

-- ===================== Config / waypoints =====================

K.Waypoints = {}
K.Emotes = {}
K.Builds = {}

-- Serialização: EnumItem/Vector3/CFrame/tabelas viram tabelas JSON com tag __t.
-- Instances e outros tipos não são persistidos (marcam o comando como parcial).
local function serValue(v, depth)
    depth = depth or 0
    local t = typeof(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
    if t == "EnumItem" then return {__t = "enum", e = tostring(v.EnumType), n = v.Name} end
    if t == "Vector3" then return {__t = "v3", c = {v.X, v.Y, v.Z}} end
    if t == "Vector2" then return {__t = "v2", c = {v.X, v.Y}} end
    if t == "CFrame" then return {__t = "cf", c = {v:GetComponents()}} end
    if t == "table" and depth < 6 then
        local entries = {}
        for k, x in pairs(v) do
            local tk = type(k)
            if tk == "string" or tk == "number" then
                table.insert(entries, {k = k, v = serValue(x, depth + 1)})
            end
        end
        return {__t = "tbl", e = entries}
    end
    return {__t = "x"}
end

local partialFlag = false

local function deserValue(v)
    if type(v) ~= "table" then return v end
    local t = v.__t
    if t == "enum" then
        local ok, item = pcall(function() return Enum[v.e][v.n] end)
        if ok and item then return item end
        partialFlag = true
        return nil
    elseif t == "v3" then
        return Vector3.new(v.c[1], v.c[2], v.c[3])
    elseif t == "v2" then
        return Vector2.new(v.c[1], v.c[2])
    elseif t == "cf" then
        return CFrame.new(table.unpack(v.c))
    elseif t == "tbl" then
        local out = {}
        for _, ent in ipairs(v.e or {}) do out[ent.k] = deserValue(ent.v) end
        return out
    end
    partialFlag = true
    return nil
end

local function setToList(set)
    local out = {}
    for id in pairs(set) do table.insert(out, id) end
    table.sort(out)
    return out
end

function K.buildConfigData()
    local slots = {}
    for id, s in pairs(K.Slots) do
        local calls = {}
        for _, c in ipairs(s.calls) do
            table.insert(calls, {dt = c.dt or 0, args = serValue(c.args)})
        end
        slots[id] = calls
    end
    local cams = {}
    for id, s in pairs(K.Slots) do
        if s.cam then cams[id] = s.cam end
    end
    local data = {
        Cams = cams, Emotes = K.Emotes or {}, Builds = K.Builds or {}, TechLib = K.TechLib or {},
        Settings = {}, Waypoints = K.Waypoints, Slots = slots,
        Attack = setToList(K.ATTACK_ANIMS), Uppercut = setToList(K.UPPERCUT_ANIMS),
        Trash = K.TRASH.name or "",
    }
    for k, v in pairs(K.CFG) do
        -- só números/strings persistem; toggles sempre iniciam desligados
        if type(v) == "number" or type(v) == "string" then data.Settings[k] = v end
    end
    return data
end

function K.saveConfig()
    local data = K.buildConfigData()
    local ok, json = pcall(function() return K.Services.HttpService:JSONEncode(data) end)
    if not ok then
        K.log("saveConfig: " .. tostring(json))
        return false
    end
    return (pcall(writefile, K.CONFIG_FILE, json))
end

function K.loadConfig()
    local okF, exists = pcall(isfile, K.CONFIG_FILE)
    if not okF or not exists then return false end
    local okR, raw = pcall(readfile, K.CONFIG_FILE)
    if not okR then return false end
    local okD, data = pcall(function() return K.Services.HttpService:JSONDecode(raw) end)
    if not okD or type(data) ~= "table" then return false end
    return K.applyConfigData(data)
end

function K.applyConfigData(data)
    for k, v in pairs(data.Settings or {}) do
        if type(K.CFG[k]) == type(v) then K.CFG[k] = v end
    end
    if type(data.Waypoints) == "table" then K.Waypoints = data.Waypoints end
    for id, calls in pairs(data.Slots or {}) do
        partialFlag = false
        local list = {}
        for _, c in ipairs(calls) do
            local args = deserValue(c.args)
            if type(args) == "table" then
                args.n = tonumber(args.n) or #args
                table.insert(list, {args = args, dt = tonumber(c.dt) or 0})
            end
        end
        if #list > 0 then K.Slots[id] = {calls = list, partial = partialFlag} end
    end
    for id, cam in pairs(data.Cams or {}) do
        if K.Slots[id] and type(cam) == "table" then K.Slots[id].cam = cam end
    end
    if type(data.Emotes) == "table" then K.Emotes = data.Emotes end
    if type(data.Builds) == "table" then K.Builds = data.Builds end
    if type(data.TechLib) == "table" then K.TechLib = data.TechLib end
    for _, id in ipairs(data.Attack or {}) do K.ATTACK_ANIMS[tostring(id)] = true end
    for _, id in ipairs(data.Uppercut or {}) do K.UPPERCUT_ANIMS[tostring(id)] = true end
    if type(data.Trash) == "string" and data.Trash ~= "" then K.TRASH.name = data.Trash end
    return true
end

-- ===================== Compartilhar configuração =====================
-- Código "KOVAK1:<base64 do JSON>" com ajustes, golpes gravados (Calibração), câmeras das techs,
-- animações aprendidas, emotes, waypoints e nome da lixeira. NUNCA inclui a sua key.

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function b64enc(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1, c2, c3, c4 = math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64
        table.insert(out, B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
            .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "="))
    end
    return table.concat(out)
end

local function b64dec(s)
    s = s:gsub("[^%w%+/=]", "")
    local out = {}
    for i = 1, #s, 4 do
        local n, pad = 0, 0
        for j = 0, 3 do
            local ch = s:sub(i + j, i + j)
            local v = (ch == "=" or ch == "") and 0 or ((B64:find(ch, 1, true) or 1) - 1)
            if ch == "=" or ch == "" then pad = pad + 1 end
            n = n * 64 + v
        end
        local a, b, c = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
        local chunk = string.char(a, b, c)
        table.insert(out, chunk:sub(1, 3 - pad))
    end
    return table.concat(out)
end

function K.exportConfigCode()
    local data = K.buildConfigData()
    local ok, json = pcall(function() return K.Services.HttpService:JSONEncode(data) end)
    if not ok then return nil end
    return "KOVAK1:" .. b64enc(json)
end

function K.importConfigCode(code)
    if type(code) ~= "string" then return false, "código vazio" end
    code = code:gsub("%s+", "")
    if code:sub(1, 7) ~= "KOVAK1:" then return false, "código inválido (precisa começar com KOVAK1:)" end
    local okD, data = pcall(function()
        return K.Services.HttpService:JSONDecode(b64dec(code:sub(8)))
    end)
    if not okD or type(data) ~= "table" then return false, "código corrompido" end
    K.applyConfigData(data)
    K.saveConfig()
    return true
end

function K.saveWaypoint(name)
    local root = K.getRoot()
    if not root or type(name) ~= "string" or name == "" then return false end
    local p = root.Position
    K.Waypoints[name] = {x = p.X, y = p.Y, z = p.Z}
    K.saveConfig()
    return true
end

function K.teleportWaypoint(name)
    local w = K.Waypoints[name]
    if not w then return false end
    K.safeTeleport(CFrame.new(w.x, w.y, w.z))
    return true
end

function K.listWaypoints()
    local names = {}
    for n in pairs(K.Waypoints) do table.insert(names, n) end
    table.sort(names)
    return names
end

function K.deleteWaypoint(name)
    if K.Waypoints[name] == nil then return false end
    K.Waypoints[name] = nil
    K.saveConfig()
    return true
end

-- ===================== Void (FallenPartsDestroyHeight) =====================

local voidRefs = 0
local voidOriginal = nil

local function setVoidHeight(v)
    local ok = pcall(function() WS.FallenPartsDestroyHeight = v end)
    if not ok and sethiddenproperty then
        pcall(sethiddenproperty, WS, "FallenPartsDestroyHeight", v)
    end
end

function K.disableVoid()
    if voidRefs == 0 then
        local ok, cur = pcall(function() return WS.FallenPartsDestroyHeight end)
        voidOriginal = ok and cur or nil
    end
    voidRefs = voidRefs + 1
    setVoidHeight(-1e9)
end

function K.enableVoid()
    voidRefs = math.max(0, voidRefs - 1)
    if voidRefs == 0 and voidOriginal ~= nil then
        setVoidHeight(voidOriginal)
        voidOriginal = nil
    end
end

function K.safeTeleport(target)
    local root = K.getRoot()
    if not root then return false end
    local cf = target
    if typeof(target) == "Vector3" then cf = CFrame.new(target) end
    if typeof(cf) ~= "CFrame" then return false end
    K.disableVoid()
    root.CFrame = cf
    root.AssemblyLinearVelocity = Vector3.zero
    task.delay(0.3, K.enableVoid)
    return true
end

function K.waitForCharacter(timeout)
    local t0 = tick()
    while tick() - t0 < (timeout or 10) do
        local c = LP.Character
        if c and c:FindFirstChild("HumanoidRootPart") and c:FindFirstChildOfClass("Humanoid") then return c end
        task.wait(0.1)
    end
    return nil
end

-- ===================== Mensagens =====================
-- Limitações (conhecidas):
--  * Roblox vai restringir leitura de chat de outros jogadores em 2027
--    (PlatformIntegratedChat); o canal de chat legado pode parar de funcionar.
--  * Se todos os canais de escuta falharem, DETECTED_TIERS fica vazio e o troll
--    trata todos como FREE.
--  * Depende do jogo retransmitir o FireServer via RemoteEvent ou do chat legado.
--  * O TIER é autodeclarado pelo remetente: qualquer cliente pode forjar a mensagem.

local handlers = {}
local lastSeen = {}
local listening = false
local hookedRemotes = {}

function K.on(kind, fn)
    handlers[kind] = handlers[kind] or {}
    table.insert(handlers[kind], fn)
end

function K.off(kind, fn)
    local list = handlers[kind]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == fn then table.remove(list, i) end
    end
end

function K.fire(kind, ...)
    local list = handlers[kind]
    if not list then return end
    for _, fn in ipairs({table.unpack(list)}) do
        local ok, err = pcall(fn, ...)
        if not ok then K.debugPrint("handler", kind, err) end
    end
end

-- payload = "TIPO:DADOS"
function K.broadcastMessage(payload)
    local msg = "KOVAK_V19:" .. payload .. ":" .. LP.Name
    local remote = K.getDashRemote()
    if remote then pcall(remote.FireServer, remote, msg) end
    pcall(function()
        local ev = RepStorage:FindFirstChild("DefaultChatSystemChatEvents")
        local say = ev and ev:FindFirstChild("SayMessageRequest")
        if say then say:FireServer("/e " .. msg, "All") end
    end)
end

function K.broadcastTier()
    if not K.KEY_CLASS then return end
    K.broadcastMessage("TIER:" .. K.KEY_CLASS)
end

function K.parseMessage(msg)
    if type(msg) ~= "string" then return end
    msg = msg:gsub("^/e%s+", "")
    local kind, data, sender = msg:match("^KOVAK_V1[89]:(%w+):(.+):([%w_]+)$")
    if not kind or sender == LP.Name then return end
    local now = tick()
    if lastSeen[msg] and now - lastSeen[msg] < 0.1 then return end -- mesmo msg por vários canais
    lastSeen[msg] = now
    if kind == "TIER" then
        if K.ClassOrder[data] then K.DETECTED_TIERS[sender] = data end
    elseif kind == "SUKUNA" then
        K.fire("SUKUNA", sender, data)
    elseif kind == "MOVE" then
        K.fire("MOVE", sender, data)
    elseif kind == "AURA" then
        K.fire("AURA", sender, data)
    end
end

local function parseArgs(...)
    for _, a in ipairs({...}) do
        if type(a) == "string" then K.parseMessage(a) end
    end
end

local function hookRemote(r)
    if hookedRemotes[r] or not r:IsA("RemoteEvent") then return end
    hookedRemotes[r] = true
    local ok, conn = pcall(function() return r.OnClientEvent:Connect(parseArgs) end)
    if ok then table.insert(K._conns, conn) end
end

local function hookChatted(plr)
    local ok, conn = pcall(function()
        return plr.Chatted:Connect(function(m) K.parseMessage(m) end)
    end)
    if ok then table.insert(K._conns, conn) end
end

function K.startMessageListener()
    if listening then return end
    listening = true
    -- 1) remote "Communicate" do personagem (recria a cada respawn)
    local function hookDash()
        local r = K.getDashRemote()
        if r then hookRemote(r) end
    end
    hookDash()
    table.insert(K._conns, LP.CharacterAdded:Connect(function()
        task.wait(1)
        hookDash()
    end))
    -- 2) todos os RemoteEvent do ReplicatedStorage
    local n = 0
    for _, d in ipairs(RepStorage:GetDescendants()) do
        n = n + 1
        if n > 400 then break end
        if d:IsA("RemoteEvent") then hookRemote(d) end
    end
    table.insert(K._conns, RepStorage.DescendantAdded:Connect(function(d)
        if d:IsA("RemoteEvent") then hookRemote(d) end
    end))
    -- 3) chat legado
    for _, plr in ipairs(Players:GetPlayers()) do hookChatted(plr) end
    table.insert(K._conns, Players.PlayerAdded:Connect(function(plr)
        hookChatted(plr)
        task.delay(3, K.broadcastTier) -- apresenta a classe ao novo jogador
    end))
    -- 4) TextChatService
    pcall(function()
        local tcs = K.Services.TextChatService
        table.insert(K._conns, tcs.MessageReceived:Connect(function(m)
            K.parseMessage(m.Text)
        end))
    end)
end

local tierBroadcastOn = false
function K.startTierBroadcast()
    if tierBroadcastOn then return end
    tierBroadcastOn = true
    task.spawn(function()
        while tierBroadcastOn do
            K.broadcastTier()
            task.wait(10)
        end
    end)
end

-- ===================== Cooldowns =====================

local cooldowns = {}

function K.addCooldown(name, seconds)
    cooldowns[name] = tick() + seconds
end

-- true se PRONTO (fora de cooldown)
function K.checkCooldown(name)
    return tick() >= (cooldowns[name] or 0)
end

function K.removeCooldown(name)
    cooldowns[name] = nil
end

function K.getCooldownRemaining(name)
    return math.max(0, (cooldowns[name] or 0) - tick())
end

-- ===================== Prioridade de alvo =====================

local priorities = {}

function K.setPriority(plr, level)
    priorities[plr.Name] = level
end

function K.getPriority(plr)
    return priorities[plr.Name] or 0
end

function K.getPriorityTarget(range)
    local best
    for _, e in ipairs(K.getEnemiesInRange(range)) do
        if not best or K.getPriority(e.player) > K.getPriority(best.player) then best = e end
    end
    return best
end

-- ===================== Predição / raycast =====================

function K.predictPosition(root, t)
    return root.Position + root.AssemblyLinearVelocity * (t or 0)
end

function K.raycastFromCamera(dist, ignore)
    local cam = WS.CurrentCamera
    if not cam then return nil end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore or {LP.Character}
    return WS:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * (dist or 500), params)
end

function K.raycastToTarget(from, to, ignore)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore or {LP.Character}
    return WS:Raycast(from, to - from, params)
end

-- ===================== Som / partículas / highlight =====================

function K.playSound(id, parent, volume)
    local s = Instance.new("Sound")
    s.SoundId = tostring(id):find("rbxassetid") and tostring(id) or ("rbxassetid://" .. tostring(id))
    s.Volume = volume or 1
    s.Parent = parent or K.Services.SoundService
    s:Play()
    K.Services.Debris:AddItem(s, 10)
    return s
end

function K.createParticle(parent, props)
    local p = Instance.new("ParticleEmitter")
    for k, v in pairs(props or {}) do pcall(function() p[k] = v end) end
    p.Parent = parent
    return p
end

function K.removeParticle(p)
    if p and p.Parent then p:Destroy() end
end

local highlights = setmetatable({}, {__mode = "k"})

function K.createHighlight(char, fill, outline)
    if not char then return nil end
    local h = highlights[char]
    if not h or not h.Parent then
        h = Instance.new("Highlight")
        h.Name = "KovakHighlight"
        h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Adornee = char
        h.Parent = char
        highlights[char] = h
    end
    h.FillColor = fill or Color3.new(1, 1, 1)
    h.OutlineColor = outline or fill or Color3.new(1, 1, 1)
    return h
end

function K.removeHighlight(char)
    local h = highlights[char]
    if h then h:Destroy() end
    highlights[char] = nil
end

-- ===================== Helpers de UI (Instance pura) =====================

local function applyProps(inst, props)
    for k, v in pairs(props or {}) do pcall(function() inst[k] = v end) end
end

function K.createFrame(parent, props)
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    applyProps(f, props)
    f.Parent = parent
    return f
end

function K.createLabel(parent, props)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Font = Enum.Font.Gotham
    l.TextSize = 14
    l.TextColor3 = Color3.new(1, 1, 1)
    applyProps(l, props)
    l.Parent = parent
    return l
end

function K.createButton(parent, props)
    local b = Instance.new("TextButton")
    b.BorderSizePixel = 0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 14
    b.TextColor3 = Color3.new(1, 1, 1)
    b.AutoButtonColor = true
    applyProps(b, props)
    b.Parent = parent
    return b
end

function K.createImage(parent, props)
    local i = Instance.new("ImageLabel")
    i.BackgroundTransparency = 1
    applyProps(i, props)
    i.Parent = parent
    return i
end

-- Garante que os botões de toque do jogo continuem visíveis (após techs / auto block)
function K.restoreTouchUI()
    pcall(function()
        local pg = LP:FindFirstChildOfClass("PlayerGui")
        local tg = pg and pg:FindFirstChild("TouchGui")
        if tg then tg.Enabled = true end
        local sg = K.Services.StarterGui
        sg:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, true)
        local cam = workspace.CurrentCamera
        if cam and cam.CameraType == Enum.CameraType.Scriptable then cam.CameraType = Enum.CameraType.Custom end
    end)
end

function K.getGuiParent()
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then return hui end
    local okC = pcall(function() return K.Services.CoreGui.Name end)
    if okC then return K.Services.CoreGui end
    return LP:WaitForChild("PlayerGui")
end

function K.copyText(text)
    local fn = setclipboard or toclipboard
    if not fn then return false end
    return (pcall(fn, text))
end

-- ===================== Contadores / fila =====================

local counters = {}
local queues = {}

function K.incrementCounter(name, by)
    counters[name] = (counters[name] or 0) + (by or 1)
    return counters[name]
end

function K.getCounter(name)
    return counters[name] or 0
end

function K.resetCounter(name)
    counters[name] = 0
end

function K.enqueue(name, item)
    queues[name] = queues[name] or {}
    table.insert(queues[name], item)
end

function K.dequeue(name)
    local q = queues[name]
    if not q or #q == 0 then return nil end
    return table.remove(q, 1)
end

function K.queueSize(name)
    return queues[name] and #queues[name] or 0
end

-- ===================== Chave de classe =====================

function K.setKey(key)
    if type(key) ~= "string" then return nil end
    key = key:gsub("^%s+", ""):gsub("%s+$", "")
    local class = K.CLASS_KEYS[key]
    if not class then return nil end
    K.KEY_CLASS = class
    pcall(writefile, K.KEY_FILE, key)
    return class
end

function K.loadKey()
    local okF, exists = pcall(isfile, K.KEY_FILE)
    if okF and exists then
        local okR, raw = pcall(readfile, K.KEY_FILE)
        if okR and type(raw) == "string" then
            raw = raw:gsub("^%s+", ""):gsub("%s+$", "")
            K.KEY_CLASS = K.CLASS_KEYS[raw]
        end
    end
    -- simulação só vale para EXECUTOR real e só afeta a UI
    if K.KEY_CLASS == "EXECUTOR" then
        local okS, ex = pcall(isfile, K.SIMULATE_FILE)
        if okS and ex then
            local okR, raw = pcall(readfile, K.SIMULATE_FILE)
            raw = okR and type(raw) == "string" and raw:gsub("%s+", "") or ""
            if K.ClassOrder[raw] and raw ~= "EXECUTOR" then K.SIMULATED_CLASS = raw end
        end
    end
end

-- ===================== Status / relatório / limpeza =====================

function K.setStatus(text)
    text = tostring(text or "")
    if K.status == text then return end
    K.status = text
    K.fire("STATUS", text)
end

function K.reportUnset()
    local missing = {}
    for _, d in ipairs(K.SLOT_DEFS) do
        if not K.hasSlot(d.id) then table.insert(missing, d.label) end
    end
    K.log("Não gravados: " .. (#missing > 0 and table.concat(missing, ", ") or "nenhum")
        .. " | ataques aprendidos: " .. K.countSet(K.ATTACK_ANIMS)
        .. " | lixeira: " .. tostring(K.TRASH.name or "não registrada"))
    return missing
end

function K.destroyAll()
    for _, mod in pairs(K.mods) do
        if type(mod) == "table" and type(mod.stopAll) == "function" then pcall(mod.stopAll) end
    end
    if K.UI and K.UI.destroy then pcall(K.UI.destroy) end
    tierBroadcastOn = false
    K.cancelRecording()
    for _, c in ipairs(K._conns) do pcall(function() c:Disconnect() end) end
    K._conns = {}
    K.holdM1(false)
end

-- ===================== Init =====================
-- Ordem: carregar chave/config, hooks, listener PRIMEIRO, broadcast DEPOIS.

if not UIS.KeyboardEnabled then
    -- Mobile: as teclas (block, dash, skills) e o M1 são enviados por VirtualInputManager,
    -- que muitos executores mobile ignoram. Não há como confirmar sem testar no jogo.
    K.log("Teclado não detectado (mobile?): input virtual pode não chegar ao jogo.")
end

K.loadKey()
K.loadConfig()
K.initAnimHook()
K.startMessageListener()
K.startTierBroadcast()
shared.Kovak = K
return K
