-- Kovak HUB v19 - shield
-- Proteções do lado do cliente: Anti-Kick, nomes aleatórios nas janelas do hub, alerta de staff
-- (por rank de grupo, se o jogo for de um grupo) e sons de kill.
-- Nenhuma proteção é garantia contra detecção: elas só reduzem o que o jogo consegue ver/fazer.

local K = shared.Kovak
local S = {}
K.mods.shield = S

local Players = K.Services.Players
local RS = K.Services.RunService
local CFG = K.CFG
local LP = K.LP

-- ---------------------------------------------------------------- Anti-Kick
local kickHooked = false
function S.setAntiKick(on)
    CFG.AntiKick = on and true or false
    if on and not kickHooked then
        if typeof(hookmetamethod) ~= "function" or typeof(getnamecallmethod) ~= "function" then
            K.notify("Anti-Kick", "Executor sem hookmetamethod: indisponível.", 5)
            CFG.AntiKick = false
            return false
        end
        kickHooked = true
        local old
        old = hookmetamethod(game, "__namecall", function(self, ...)
            if CFG.AntiKick and self == LP and string.lower(tostring(getnamecallmethod())) == "kick"
                and not (checkcaller and checkcaller()) then
                K.log("Anti-Kick: kick bloqueado pelo jogo.")
                return
            end
            return old(self, ...)
        end)
        pcall(function()
            if typeof(hookfunction) == "function" then
                local origKick
                origKick = hookfunction(LP.Kick, function(self, ...)
                    if CFG.AntiKick and self == LP then return end
                    return origKick(self, ...)
                end)
            end
        end)
    end
    return true
end

-- ---------------------------------------------------------------- nomes aleatórios
local function randName()
    local chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
    local t = {}
    for i = 1, math.random(8, 14) do
        local k = math.random(1, #chars)
        t[i] = chars:sub(k, k)
    end
    return table.concat(t)
end

local renamed = {}
local function scrub(parent)
    for _, g in ipairs(parent:GetChildren()) do
        if g:IsA("ScreenGui") and not renamed[g] and (g.Name:sub(1, 5) == "Kovak" or g.Name == "WindUI") then
            renamed[g] = true
            pcall(function() g.Name = randName() end)
        end
    end
end

local scrubConns = {}
function S.setRandomNames(on)
    CFG.RandomNames = on and true or false
    for _, c in ipairs(scrubConns) do c:Disconnect() end
    scrubConns = {}
    if not on then return end
    local parents = {}
    pcall(function() if typeof(gethui) == "function" then table.insert(parents, gethui()) end end)
    pcall(function() table.insert(parents, game:GetService("CoreGui")) end)
    pcall(function() table.insert(parents, LP:FindFirstChildOfClass("PlayerGui")) end)
    for _, p in ipairs(parents) do
        if p then
            scrub(p)
            table.insert(scrubConns, p.ChildAdded:Connect(function() task.delay(0.2, function() scrub(p) end) end))
        end
    end
end

-- ---------------------------------------------------------------- alerta de staff
-- Só funciona se o jogo pertence a um GRUPO: quem tem rank acima do mais baixo conta como possível staff.
local staffSeen = {}
local staffConn
local function checkStaff(plr)
    if plr == LP or staffSeen[plr] then return end
    staffSeen[plr] = true
    task.spawn(function()
        local isStaff = false
        local names = string.lower(CFG.StaffNames or "")
        for n in string.gmatch(names, "[^,;%s]+") do
            if string.lower(plr.Name) == n or string.lower(plr.DisplayName) == n then isStaff = true end
        end
        if not isStaff and game.CreatorType == Enum.CreatorType.Group then
            local ok, rank = pcall(function() return plr:GetRankInGroup(game.CreatorId) end)
            if ok and rank and rank >= (CFG.StaffRank or 100) then isStaff = true end
        end
        if isStaff and CFG.StaffAlert then
            K.notify("STAFF NO SERVIDOR", plr.Name .. " parece ser staff.", 10)
            if CFG.StaffLeave then
                if K.mods.power then pcall(K.mods.power.serverHop) end
            end
        end
    end)
end

function S.setStaffAlert(on)
    CFG.StaffAlert = on and true or false
    if staffConn then staffConn:Disconnect() staffConn = nil end
    staffSeen = {}
    if not on then return end
    for _, p in ipairs(Players:GetPlayers()) do checkStaff(p) end
    staffConn = Players.PlayerAdded:Connect(checkStaff)
end

-- ---------------------------------------------------------------- som de kill
local killConns = {}
local function watchKill(plr)
    if plr == LP then return end
    local function onChar(char)
        local h = char:WaitForChild("Humanoid", 5)
        if not h then return end
        h.Died:Connect(function()
            if not CFG.KillSound then return end
            local my, r = K.getRoot(), K.getRoot(char)
            if my and r and (my.Position - r.Position).Magnitude <= 30 then
                local s = Instance.new("Sound")
                s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
                s.Volume = 1
                s.Parent = workspace
                s:Play()
                game:GetService("Debris"):AddItem(s, 2)
            end
        end)
    end
    if plr.Character then task.spawn(onChar, plr.Character) end
    table.insert(killConns, plr.CharacterAdded:Connect(onChar))
end

function S.setKillSound(on)
    CFG.KillSound = on and true or false
    for _, c in ipairs(killConns) do c:Disconnect() end
    killConns = {}
    if not on then return end
    for _, p in ipairs(Players:GetPlayers()) do watchKill(p) end
    table.insert(killConns, Players.PlayerAdded:Connect(watchKill))
end

function S.stopAll()
    S.setStaffAlert(false)
    S.setKillSound(false)
end

-- Anti-Kick ligado por padrão quando o executor permite
task.defer(function()
    if CFG.AntiKick ~= false then S.setAntiKick(true) end
    task.delay(4, function() if CFG.RandomNames then S.setRandomNames(true) end end)
end)

return S
