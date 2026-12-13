-- Kovak HUB v19 - loader
-- CONFIGURE AQUI: usuário, repo e branch onde VOCÊ subiu os 10 arquivos.
-- Se o usuário do GitHub for outro, todos os módulos dão 404 até corrigir isto.
local GITHUB_USER = "ShadowTheTrueAura"
local GITHUB_REPO = "kovak-hub"
local GITHUB_BRANCH = "main"

local BASE_URL = "https://raw.githubusercontent.com/" .. GITHUB_USER .. "/" .. GITHUB_REPO
    .. "/" .. GITHUB_BRANCH .. "/"
shared.KovakBaseUrl = BASE_URL -- utils.lua e o recarregamento da UI leem daqui

-- Ordem crítica: cada módulo depende dos anteriores
local MODULES = {
    "utils", "combat", "movement", "techs", "techlib", "troll",
    "executor", "sukuna", "movesets", "emotes", "extras", "power", "shield", "ultra", "arena", "swapset", "preview", "ui",
}

local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local function getGuiParent()
    local ok, hui = pcall(function()
        return gethui and gethui()
    end)
    if ok and hui then return hui end
    local okCore = pcall(function() return CoreGui.Name end)
    if okCore then return CoreGui end
    return Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- Não depende de SetCore (falha silenciosa em vários executores)
local function showErrorGui(failed)
    local gui = Instance.new("ScreenGui")
    gui.Name = "KovakLoaderError"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 999
    gui.Parent = getGuiParent()

    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromOffset(460, 40 + #failed * 36 + 52)
    frame.Position = UDim2.new(0.5, -230, 0.3, 0)
    frame.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
    frame.BorderSizePixel = 0
    frame.Parent = gui
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -16, 0, 32)
    title.Position = UDim2.fromOffset(8, 4)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.TextColor3 = Color3.fromRGB(255, 80, 80)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "Kovak HUB: falha ao carregar módulos"
    title.Parent = frame

    for i, f in ipairs(failed) do
        local row = Instance.new("TextLabel")
        row.Size = UDim2.new(1, -16, 0, 32)
        row.Position = UDim2.fromOffset(8, 36 + (i - 1) * 36)
        row.BackgroundTransparency = 1
        row.Font = Enum.Font.Gotham
        row.TextSize = 13
        row.TextColor3 = Color3.fromRGB(230, 230, 235)
        row.TextXAlignment = Enum.TextXAlignment.Left
        row.TextWrapped = true
        row.Text = f.name .. ": " .. tostring(f.err)
        row.Parent = frame
    end

    local close = Instance.new("TextButton")
    close.Size = UDim2.fromOffset(100, 30)
    close.Position = UDim2.new(1, -108, 1, -38)
    close.BackgroundColor3 = Color3.fromRGB(255, 80, 80)
    close.Font = Enum.Font.GothamBold
    close.TextSize = 13
    close.TextColor3 = Color3.new(1, 1, 1)
    close.Text = "Fechar"
    close.Parent = frame
    Instance.new("UICorner", close).CornerRadius = UDim.new(0, 6)
    close.MouseButton1Click:Connect(function() gui:Destroy() end)
end

local loaded = {}
local failed = {}

for _, name in ipairs(MODULES) do
    local url = BASE_URL .. name .. ".lua"
    local okGet, src
    for attempt = 1, 2 do
        okGet, src = pcall(function() return game:HttpGet(url) end)
        if okGet and type(src) == "string" and #src > 0 and not src:match("^%s*404") then break end
        if attempt == 1 then task.wait(0.5) end
    end

    if not okGet or type(src) ~= "string" or #src == 0 then
        table.insert(failed, {name = name, err = "HttpGet falhou em " .. url .. " -> " .. tostring(src)})
    elseif src:match("^%s*404") then
        table.insert(failed, {name = name, err = "404 em " .. url .. " (confira usuário/repo/branch no topo do loader)"})
    else
        local fn, compileErr = loadstring(src, "=" .. name)
        if not fn then
            table.insert(failed, {name = name, err = "loadstring: " .. tostring(compileErr)})
        else
            if name == "ui" then
                -- a UI bloqueia no painel de key: roda em outra thread
                loaded[name] = true
                task.spawn(function()
                    local okUi, errUi = pcall(fn)
                    if not okUi then showErrorGui({{name = "ui", err = "execução: " .. tostring(errUi)}}) end
                end)
            else
                local okRun, result = pcall(fn)
                if okRun then
                    loaded[name] = result
                else
                    table.insert(failed, {name = name, err = "execução: " .. tostring(result)})
                end
            end
        end
    end

    -- utils é base de tudo: sem ele não adianta seguir
    if name == "utils" and not loaded.utils then break end
end

if shared.Kovak then
    shared.Kovak.modules = loaded
end

if #failed > 0 then
    showErrorGui(failed)
end
