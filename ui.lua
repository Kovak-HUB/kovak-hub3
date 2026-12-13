-- Kovak HUB v19 - ui
-- Interface WindUI com tema próprio, painel de key nativo do WindUI, HUD com FPS/ping/status
-- e abas: Início, Combate, Trashcan, Techs, Troll, Movimento, Visual, Executor,
-- Calibração, Conta, Discord. TODA seção usa K.canUseUI (exibição); as permissões reais
-- (troll, executor) são impostas nos módulos com K.canUse.
-- A API do WindUI usada aqui foi conferida contra o main.lua da release atual (nomes de
-- opções e métodos), mas não foi executada no Roblox.

local K = shared.Kovak
local mods = K.mods
local CFG = K.CFG
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RS = game:GetService("RunService")

if K.UI and K.UI.destroy then pcall(K.UI.destroy) end

local WINDUI_URL = "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
local okLoad, WindUI = pcall(function()
    return loadstring(game:HttpGet(WINDUI_URL))()
end)
if not okLoad or type(WindUI) ~= "table" then
    K.notify("Kovak HUB", "Falha ao carregar o WindUI: " .. tostring(WindUI), 8)
    K.log("WindUI não carregou: " .. tostring(WindUI))
    return
end
K.WindUI = WindUI

local function hex(h) return Color3.fromHex(h) end
local VIOLET, CYAN, GREEN = hex("#8b5cf6"), hex("#22d3ee"), hex("#22d3a6")

WindUI:AddTheme({
    Name = "Kovak",
    Accent = hex("#2a1b4d"),
    Dialog = hex("#171126"),
    Outline = hex("#c4b5fd"),
    Text = hex("#f5f2ff"),
    Placeholder = hex("#8f86ad"),
    Background = hex("#0e0a1a"),
    Button = hex("#7c3aed"),
    Icon = hex("#c4b5fd"),
    Toggle = GREEN,
    Slider = VIOLET,
    Checkbox = VIOLET,
    Primary = VIOLET,
    SliderIcon = hex("#a78bfa"),
    PanelBackground = hex("#ffffff"),
    PanelBackgroundTransparency = 0.95,
    LabelBackground = hex("#000000"),
    LabelBackgroundTransparency = 0.75,
    ElementBackground = hex("#1b1530"),
    ElementBackgroundTransparency = 0,
})

-- ===================== Janela (com painel de key do WindUI) =====================
-- CreateWindow bloqueia até a key ser validada. A key vale pela tabela K.CLASS_KEYS;
-- se já existe classe salva (KovakHUB_Key.txt), o painel nem aparece.

-- ===================== Primeira execução: key (obrigatória) + idioma =====================
-- Painel próprio (ScreenGui com fallback gethui -> CoreGui -> PlayerGui). A key fica salva
-- (KovakHUB_Key.txt) e só é pedida de novo se você sair da conta. O idioma é pedido depois,
-- com a opção "não perguntar novamente" (KovakHUB_Lang.txt / KovakHUB_LangSkip.txt).

local LANG = "pt"
local function T(pt, en) return LANG == "en" and en or pt end

local function safeGuiParent()
    local ok, hui = pcall(function() return gethui and gethui() end)
    if ok and hui then return hui end
    local okC = pcall(function() return game:GetService("CoreGui").Name end)
    if okC then return game:GetService("CoreGui") end
    return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local TweenService = game:GetService("TweenService")
local RunSvc = game:GetService("RunService")
local PURPLE, BLUE, PINK = Color3.fromRGB(139, 92, 246), Color3.fromRGB(59, 130, 246), Color3.fromRGB(236, 72, 153)

local function tween(o, t, props, style, dir)
    local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
    tw:Play()
    return tw
end

local function mk(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    if class == "TextButton" or class == "TextBox" then
        Instance.new("UICorner", o).CornerRadius = UDim.new(0, 10)
    end
    return o
end

-- Botão com animação de hover/press
local function animBtn(b, base, hover)
    b.AutoButtonColor = false
    b.BackgroundColor3 = base
    b.MouseEnter:Connect(function() tween(b, 0.12, {BackgroundColor3 = hover}) end)
    b.MouseLeave:Connect(function() tween(b, 0.18, {BackgroundColor3 = base}) end)
    b.MouseButton1Down:Connect(function() tween(b, 0.07, {BackgroundColor3 = hover:Lerp(Color3.new(0, 0, 0), 0.25)}) end)
    b.MouseButton1Up:Connect(function() tween(b, 0.15, {BackgroundColor3 = hover}) end)
end

-- Janela modal animada: fundo com partículas, borda com gradiente girando, "pop" na entrada.
-- build(box, close) monta o conteúdo; close() faz fade-out e destrói.
local function modal(build, w, h, chanText)
    local gui = Instance.new("ScreenGui")
    gui.Name = "KovakModal"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 1000
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = safeGuiParent()

    local dim = mk("Frame", gui, {Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 4, 14),
        BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true})
    tween(dim, 0.35, {BackgroundTransparency = 0.18})

    -- partículas subindo
    local rnd = Random.new()
    for i = 1, 16 do
        local size = rnd:NextInteger(3, 7)
        local p = mk("Frame", dim, {Size = UDim2.fromOffset(size, size), BorderSizePixel = 0,
            BackgroundColor3 = (i % 3 == 0) and BLUE or ((i % 3 == 1) and PURPLE or PINK),
            BackgroundTransparency = 0.55, Position = UDim2.fromScale(rnd:NextNumber(), rnd:NextNumber())})
        Instance.new("UICorner", p).CornerRadius = UDim.new(1, 0)
        task.spawn(function()
            while gui.Parent do
                local dur = rnd:NextNumber(6, 12)
                local x = rnd:NextNumber()
                p.Position = UDim2.fromScale(x, 1.05)
                local tw = tween(p, dur, {Position = UDim2.fromScale(x + rnd:NextNumber(-0.08, 0.08), -0.08)}, Enum.EasingStyle.Linear)
                tw.Completed:Wait()
            end
        end)
    end

    local box = mk("Frame", dim, {Size = UDim2.fromOffset(w or 360, h or 300), AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(21, 15, 36), BackgroundTransparency = 1})
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 16)
    local scale = Instance.new("UIScale", box)
    scale.Scale = 0.8
    local st = Instance.new("UIStroke", box)
    st.Thickness = 2.5
    st.Color = Color3.new(1, 1, 1)
    local grad = Instance.new("UIGradient", st)
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, PURPLE), ColorSequenceKeypoint.new(0.5, BLUE), ColorSequenceKeypoint.new(1, PINK)})
    local spin = RunSvc.Heartbeat:Connect(function(dt) grad.Rotation = (grad.Rotation + dt * 90) % 360 end)
    tween(box, 0.35, {BackgroundTransparency = 0.04})
    tween(scale, 0.45, {Scale = 1}, Enum.EasingStyle.Back)

    local closed = false
    local function close()
        if closed then return end
        closed = true
        spin:Disconnect()
        tween(scale, 0.25, {Scale = 0.9}, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
        tween(box, 0.25, {BackgroundTransparency = 1})
        tween(dim, 0.3, {BackgroundTransparency = 1})
        for _, d in ipairs(box:GetDescendants()) do
            pcall(function()
                if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then tween(d, 0.2, {TextTransparency = 1}) end
            end)
        end
        task.delay(0.35, function() gui:Destroy() end)
    end
    -- mascote "Kovak-chan" acima da janela, com balão de fala
    local chan = mk("ImageLabel", box, {Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(6, -70),
        BackgroundColor3 = Color3.fromRGB(34, 26, 58), Image = "rbxthumb://type=Asset&id=106130959455775&w=150&h=150",
        ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0})
    Instance.new("UICorner", chan).CornerRadius = UDim.new(1, 0)
    local cst = Instance.new("UIStroke", chan)
    cst.Thickness, cst.Color = 2.5, PURPLE
    local bubble = mk("TextLabel", box, {Size = UDim2.new(1, -86, 0, 44), Position = UDim2.fromOffset(78, -62),
        BackgroundColor3 = Color3.fromRGB(245, 240, 255), Font = Enum.Font.GothamBold, TextSize = 13, TextWrapped = true,
        TextColor3 = Color3.fromRGB(40, 28, 70), Text = chanText or "Kovak-chan (｡•̀ᴗ-)✧"})
    Instance.new("UICorner", bubble).CornerRadius = UDim.new(0, 12)
    task.spawn(function()
        while gui.Parent do
            tween(chan, 0.9, {Position = UDim2.fromOffset(6, -76)}, Enum.EasingStyle.Sine)
            task.wait(0.9)
            tween(chan, 0.9, {Position = UDim2.fromOffset(6, -70)}, Enum.EasingStyle.Sine)
            task.wait(0.9)
        end
    end)
    build(box, close)
    return gui
end

local function shake(box)
    local base = box.Position
    task.spawn(function()
        for _, dx in ipairs({10, -10, 7, -7, 3, 0}) do
            tween(box, 0.04, {Position = base + UDim2.fromOffset(dx, 0)})
            task.wait(0.045)
        end
        box.Position = base
    end)
end

local function askKey()
    local done = false
    modal(function(box, close)
        mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 14), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBlack, TextSize = 24, TextColor3 = Color3.fromRGB(245, 242, 255), Text = "KOVAK HUB"})
        local sub = mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 46), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = PURPLE, Text = "v" .. tostring(K.VERSION):gsub("^v", "")})
        mk("TextLabel", box, {Size = UDim2.new(1, -30, 0, 44), Position = UDim2.fromOffset(15, 72), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, TextColor3 = Color3.fromRGB(190, 180, 220),
            Text = "Cole sua key para entrar. A gente salva pra você não digitar de novo.\nPaste your key to enter. We'll remember it for next time."})
        local input = mk("TextBox", box, {Size = UDim2.new(1, -30, 0, 44), Position = UDim2.fromOffset(15, 124),
            BackgroundColor3 = Color3.fromRGB(34, 26, 58), Font = Enum.Font.GothamMedium, TextSize = 15, ClearTextOnFocus = false,
            TextColor3 = Color3.new(1, 1, 1), PlaceholderText = "KEY", PlaceholderColor3 = Color3.fromRGB(143, 134, 173), Text = ""})
        local istroke = Instance.new("UIStroke", input)
        istroke.Color, istroke.Thickness, istroke.Transparency = PURPLE, 1.5, 0.6
        input.Focused:Connect(function() tween(istroke, 0.15, {Transparency = 0}) end)
        input.FocusLost:Connect(function() tween(istroke, 0.2, {Transparency = 0.6}) end)
        local msg = mk("TextLabel", box, {Size = UDim2.new(1, -30, 0, 18), Position = UDim2.fromOffset(15, 174), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Color3.fromRGB(255, 120, 120), Text = ""})
        local go = mk("TextButton", box, {Size = UDim2.new(0.5, -20, 0, 42), Position = UDim2.fromOffset(15, 202),
            Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Color3.new(1, 1, 1), Text = "Entrar / Enter"})
        animBtn(go, Color3.fromRGB(124, 58, 237), Color3.fromRGB(147, 90, 250))
        local dc = mk("TextButton", box, {Size = UDim2.new(0.5, -20, 0, 42), Position = UDim2.new(0.5, 5, 0, 202),
            Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1, 1, 1), Text = "Discord"})
        animBtn(dc, Color3.fromRGB(70, 80, 200), Color3.fromRGB(95, 106, 230))
        mk("TextLabel", box, {Size = UDim2.new(1, -30, 0, 22), Position = UDim2.fromOffset(15, 258), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Color3.fromRGB(143, 134, 173), Text = K.DISCORD_INVITE})
        local busy = false
        local function submit()
            if busy then return end
            busy = true
            local class = K.setKey((((input.Text or ""):gsub("^%s+", "")):gsub("%s+$", "")))
            if class then
                tween(istroke, 0.2, {Color = Color3.fromRGB(34, 211, 166), Transparency = 0})
                msg.TextColor3 = Color3.fromRGB(34, 211, 166)
                msg.Text = "Acesso liberado: " .. class .. " / Access granted"
                task.delay(0.9, function() close() done = true end)
            else
                shake(box)
                tween(istroke, 0.15, {Color = Color3.fromRGB(255, 90, 90), Transparency = 0})
                msg.TextColor3 = Color3.fromRGB(255, 120, 120)
                msg.Text = "Key inválida / Invalid key"
                task.delay(0.8, function() tween(istroke, 0.3, {Color = PURPLE, Transparency = 0.6}) busy = false end)
            end
        end
        go.MouseButton1Click:Connect(submit)
        input.FocusLost:Connect(function(enter) if enter then submit() end end)
        dc.MouseButton1Click:Connect(function()
            if K.copyText(K.DISCORD_INVITE) then msg.TextColor3 = Color3.fromRGB(34, 211, 166) msg.Text = "Discord copiado / copied" end
        end)
    end, 360, 296, "Oi! Eu sou a Kovak-chan~ Cola tua key aqui (つ≧▽≦)つ")
    while not done do task.wait(0.1) end
end

local function askLang()
    local done = false
    local skip = false
    local chosen = LANG
    modal(function(box, close)
        local title = mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 14), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBlack, TextSize = 20, TextColor3 = Color3.fromRGB(245, 242, 255), Text = "Idioma / Language"})
        local hint = mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 44), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Color3.fromRGB(170, 160, 205), Text = "Escolha para continuar / Pick to continue"})
        local cards = {}
        local function card(code, big, name, x, accent)
            local b = mk("TextButton", box, {Size = UDim2.new(0.5, -22, 0, 96), Position = UDim2.new(x, x == 0 and 15 or 7, 0, 76),
                Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(34, 26, 58)})
            Instance.new("UICorner", b).CornerRadius = UDim.new(0, 12)
            local s = Instance.new("UIStroke", b)
            s.Color, s.Thickness, s.Transparency = accent, 2, 0.8
            mk("TextLabel", b, {Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 10), BackgroundTransparency = 1,
                Font = Enum.Font.GothamBlack, TextSize = 32, TextColor3 = accent, Text = big})
            mk("TextLabel", b, {Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 62), BackgroundTransparency = 1,
                Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.new(1, 1, 1), Text = name})
            cards[code] = {btn = b, stroke = s, accent = accent}
            return b
        end
        local function refresh()
            for code, c in pairs(cards) do
                local sel = code == chosen
                tween(c.stroke, 0.2, {Transparency = sel and 0 or 0.8})
                tween(c.btn, 0.2, {BackgroundColor3 = sel and Color3.fromRGB(52, 38, 90) or Color3.fromRGB(34, 26, 58)})
            end
            title.Text = chosen == "en" and "Choose your language" or "Escolha seu idioma"
            hint.Text = chosen == "en" and "Tap Continue to enter the hub" or "Toque em Continuar para entrar no hub"
        end
        card("pt", "PT", "Português", 0, PURPLE).MouseButton1Click:Connect(function() chosen = "pt" refresh() end)
        card("en", "EN", "English", 0.5, BLUE).MouseButton1Click:Connect(function() chosen = "en" refresh() end)

        -- interruptor animado "nunca mais perguntar"
        local row = mk("TextButton", box, {Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 184), Text = "",
            AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(34, 26, 58)})
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 10)
        mk("TextLabel", row, {Size = UDim2.new(1, -64, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
            TextColor3 = Color3.fromRGB(220, 210, 245), Text = "Nunca mais perguntar / Never ask again"})
        local track = mk("Frame", row, {Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -50, 0.5, -10),
            BackgroundColor3 = Color3.fromRGB(70, 60, 100), BorderSizePixel = 0})
        Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
        local knob = mk("Frame", track, {Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 2),
            BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0})
        Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
        row.MouseButton1Click:Connect(function()
            skip = not skip
            tween(knob, 0.18, {Position = skip and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2)}, Enum.EasingStyle.Back)
            tween(track, 0.18, {BackgroundColor3 = skip and Color3.fromRGB(34, 211, 166) or Color3.fromRGB(70, 60, 100)})
        end)

        local go = mk("TextButton", box, {Size = UDim2.new(1, -30, 0, 44), Position = UDim2.fromOffset(15, 232),
            Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), Text = "Continuar / Continue"})
        animBtn(go, Color3.fromRGB(124, 58, 237), Color3.fromRGB(147, 90, 250))
        go.MouseButton1Click:Connect(function()
            LANG = chosen
            pcall(writefile, "KovakHUB_Lang.txt", chosen)
            if skip then pcall(writefile, "KovakHUB_LangSkip.txt", "1") end
            close()
            done = true
        end)
        refresh()
    end, 360, 292, "Qual idioma você prefere? / Which language? (•◡•)")
    while not done do task.wait(0.1) end
end


local function askMode()
    local done = false
    local chosen = "normal"
    modal(function(box, close)
        mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 14), BackgroundTransparency = 1,
            Font = Enum.Font.GothamBlack, TextSize = 20, TextColor3 = Color3.fromRGB(245, 242, 255), Text = T("Escolha o modo", "Choose your mode")})
        mk("TextLabel", box, {Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 44), BackgroundTransparency = 1,
            Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Color3.fromRGB(170, 160, 205), Text = T("Dá para trocar depois na aba Conta", "You can change it later in the Account tab")})
        local opts = {
            {"lite", "LITE", T("Leve: menos funções, para celular/PC fraco", "Light: fewer features, for weak phones/PCs"), BLUE},
            {"normal", "NORMAL", T("Todas as funções padrão", "All standard features"), PURPLE},
            {"ultra", "ULTRA", T("Tudo + pacote extra de funções", "Everything + extra feature pack"), PINK},
        }
        local rows = {}
        local function refresh()
            for code, r in pairs(rows) do
                local sel = code == chosen
                tween(r.stroke, 0.2, {Transparency = sel and 0 or 0.8})
                tween(r.btn, 0.2, {BackgroundColor3 = sel and Color3.fromRGB(52, 38, 90) or Color3.fromRGB(34, 26, 58)})
            end
        end
        for i, o in ipairs(opts) do
            local b = mk("TextButton", box, {Size = UDim2.new(1, -30, 0, 54), Position = UDim2.fromOffset(15, 72 + (i - 1) * 62),
                Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(34, 26, 58)})
            local st = Instance.new("UIStroke", b)
            st.Color, st.Thickness, st.Transparency = o[4], 2, 0.8
            mk("TextLabel", b, {Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1,
                Font = Enum.Font.GothamBlack, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = o[4], Text = o[2]})
            mk("TextLabel", b, {Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(12, 30), BackgroundTransparency = 1,
                Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(200, 192, 225), Text = o[3]})
            rows[o[1]] = {btn = b, stroke = st}
            b.MouseButton1Click:Connect(function() chosen = o[1] refresh() end)
        end
        refresh()
        local go = mk("TextButton", box, {Size = UDim2.new(1, -30, 0, 44), Position = UDim2.fromOffset(15, 264),
            Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Color3.new(1, 1, 1), Text = T("Continuar", "Continue")})
        animBtn(go, Color3.fromRGB(124, 58, 237), Color3.fromRGB(147, 90, 250))
        go.MouseButton1Click:Connect(function()
            pcall(writefile, "KovakHUB_Mode.txt", chosen)
            close()
            done = true
        end)
    end, 360, 326, "Escolhe teu modo! Dá pra trocar depois (｡♥‿♥｡)")
    while not done do task.wait(0.1) end
    return chosen
end

if not K.KEY_CLASS then
    K.notify("Kovak HUB", "Cole sua key no painel / Paste your key in the panel", 6)
    askKey()
    if not K.KEY_CLASS then return end
end

do
    local savedLang, skipAsk = nil, false
    pcall(function() savedLang = isfile("KovakHUB_Lang.txt") and readfile("KovakHUB_Lang.txt") or nil end)
    pcall(function() skipAsk = isfile("KovakHUB_LangSkip.txt") end)
    if savedLang == "en" or savedLang == "pt" then LANG = savedLang end
    if not (skipAsk and savedLang) then askLang() end
end

local MODE = "normal"
do
    local saved
    pcall(function() saved = isfile("KovakHUB_Mode.txt") and readfile("KovakHUB_Mode.txt") or nil end)
    if saved == "lite" or saved == "normal" or saved == "ultra" then MODE = saved else MODE = askMode() end
end
K.MODE = MODE
local BG_IDS = {lite = "89696692377381", normal = "106130959455775", ultra = "128008937859953"}

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(800, 450)
local width = math.clamp(vp.X - 60, 380, 640)
local height = math.clamp(vp.Y - 70, 260, 470)
local sidebar = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and 150 or 190

local Window = WindUI:CreateWindow({
    Title = "Kovak HUB",
    Icon = "crown",
    Author = "The Strongest Battlegrounds • " .. K.VERSION,
    Folder = "KovakHUB",
    Background = "rbxthumb://type=Asset&id=" .. BG_IDS[MODE] .. "&w=768&h=432",
    BackgroundImageTransparency = 0.78,
    Size = UDim2.fromOffset(width, height),
    Theme = "Kovak",
    Transparent = true,
    SideBarWidth = sidebar,
    ScrollBarEnabled = true,
    User = {Enabled = true, Anonymous = false},
    OpenButton = {
        Title = "Kovak",
        Icon = "crown",
        CornerRadius = UDim.new(1, 0),
        StrokeThickness = 2,
        Draggable = true,
        OnlyMobile = false,
        Enabled = true,
        Color = ColorSequence.new(VIOLET, CYAN),
    },
})
if not Window then
    K.log("WindUI não criou a janela (já existe uma aberta?).")
    return
end

pcall(function() Window:SetToggleKey(Enum.KeyCode.RightShift) end)
pcall(function() Window:Tag({Title = K.VERSION, Color = VIOLET}) end)

-- Agora que a classe é conhecida: liga o broadcast do Sukuna (EXECUTOR) e anuncia o tier
if mods.sukuna and mods.sukuna.init then mods.sukuna.init() end
K.broadcastTier()

-- ===================== Utilidades =====================

local statusHandlers = {}
local slotHandlers = {}
local animHandlers = {}
local emoteHandlers = {}
local hudConn
local hudGui
local uiToggles = {}
local startFarm

local function copyDiscord()
    if K.copyText(K.DISCORD_INVITE) then
        K.notify("Kovak", "Discord copiado.", 3)
    else
        K.notify("Kovak", "Sem setclipboard no executor. Link: " .. K.DISCORD_INVITE, 8)
    end
end

local function callModule(mod, fnName, ...)
    local f = mod and mod[fnName]
    if f then
        local ok, err = pcall(f, ...)
        if not ok then K.log(fnName .. ": " .. tostring(err)) end
    else
        K.log("função ausente: " .. tostring(fnName))
    end
end

local function addToggle(section, title, cfgKey, mod, name, desc, icon)
    local t = section:Toggle({
        Title = title, Desc = desc, Icon = icon, Value = false,
        Callback = function(v)
            CFG[cfgKey] = v
            if v then callModule(mod, "start" .. name) else callModule(mod, "stop" .. name) end
        end,
    })
    uiToggles[cfgKey] = t
    return t
end

-- Toggle com função própria fn(v)
local function plainToggle(section, title, cfgKey, fn, desc, icon, default)
    local t = section:Toggle({
        Title = title, Desc = desc, Icon = icon, Value = default or false,
        Callback = function(v)
            if cfgKey then CFG[cfgKey] = v end
            local ok, err = pcall(fn, v)
            if not ok then K.log(title .. ": " .. tostring(err)) end
        end,
    })
    if cfgKey then uiToggles[cfgKey] = t end
    return t
end

local function addSlider(section, title, cfgKey, min, max, step, apply)
    section:Slider({
        Title = title, Step = step,
        Value = {Min = min, Max = max, Default = CFG[cfgKey]},
        Callback = function(v)
            CFG[cfgKey] = v
            if apply then apply() end
        end,
    })
end

local function addPctSlider(section, title, cfgKey, minPct, maxPct)
    section:Slider({
        Title = title, Step = 1,
        Value = {Min = minPct, Max = maxPct, Default = math.floor(CFG[cfgKey] * 100 + 0.5)},
        Callback = function(v) CFG[cfgKey] = v / 100 end,
    })
end

local function setDesc(obj, text)
    pcall(function() obj:SetDesc(text) end)
end

local function lockedSection(tab, title, tierLabel)
    local sec = tab:Section({Title = "🔒 " .. title .. " bloqueado", Opened = true})
    sec:Paragraph({Title = "Disponível em " .. tierLabel, Desc = "Entre no Discord: " .. K.DISCORD_INVITE})
    sec:Button({Title = "Copiar Discord", Icon = "copy", Callback = copyDiscord})
    return sec
end

local function playerNames()
    local out = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= K.LP then table.insert(out, p.Name) end
    end
    if #out == 0 then out = {"(ninguém)"} end
    return out
end

local function confirm(title, content, onYes)
    local ok = pcall(function()
        Window:Dialog({
            Title = title, Content = content,
            Buttons = {
                {Title = "Confirmar", Variant = "Primary", Callback = onYes},
                {Title = "Cancelar", Variant = "Tertiary"},
            },
        })
    end)
    if not ok then onYes() end
end

local stopEverything
stopEverything = function()
    for _, name in ipairs({"combat", "movement", "techs", "techlib", "ultra", "troll", "executor", "sukuna", "movesets", "emotes", "extras", "power", "shield", "arena", "swapset"}) do
        local m = mods[name]
        if m and m.stopAll then pcall(m.stopAll) end
    end
    for _, t in pairs(uiToggles) do
        pcall(function() t:Set(false) end)
    end
    K.setStatus("")
    K.notify("Kovak", "Tudo parado.", 3)
end
K.stopEverything = stopEverything
K.notify("Kovak HUB", "Modo " .. K.PLATFORM .. " ativado automaticamente.", 4)

-- ===================== Modo Farm (painel de estatísticas) =====================

local farmGui, farmConn
local farmPaused = false
local farmKind
local FARMS = {
    trash = {flag = "AutoTrash", title = {"Modo Farm Trashcan", "Trashcan Farm Mode"}, thrown = {"Lixeiras jogadas: ", "Cans thrown: "}},
    kill = {flag = "AutoFarm", title = {"Modo Auto Farm", "Auto Farm Mode"}, thrown = {"Golpes: ", "Swings: "}},
}

local function farmApi(kind)
    local cb = mods.combat
    if kind == "trash" then
        return cb.startAutoTrash, cb.stopAutoTrash, cb.getTrashStats, cb.resetTrashStats
    end
    return cb.startAutoFarm, cb.stopAutoFarm, cb.getFarmStats, cb.resetFarmStats
end

local function stopFarm(backToHub)
    if farmConn then farmConn:Disconnect() farmConn = nil end
    if farmGui then farmGui:Destroy() farmGui = nil end
    farmPaused = false
    if backToHub and farmKind then
        local def = FARMS[farmKind]
        local _, stop = farmApi(farmKind)
        CFG[def.flag] = false
        pcall(stop)
        pcall(function() uiToggles[def.flag]:Set(false) end)
        pcall(function() Window:Open() end)
    end
    farmKind = nil
end

startFarm = function(kind)
    if not true then return end
    stopFarm(false)
    farmKind = kind
    local def = FARMS[kind]
    local start, stop, stats, reset = farmApi(kind)
    reset()
    CFG[def.flag] = true
    start()
    pcall(function() Window:Close() end)

    farmGui = Instance.new("ScreenGui")
    farmGui.Name = "KovakFarm"
    farmGui.ResetOnSpawn = false
    farmGui.DisplayOrder = 30
    farmGui.Parent = K.getGuiParent()
    local box = Instance.new("Frame")
    box.Size = UDim2.fromOffset(250, 250)
    box.Position = UDim2.fromOffset(12, 70)
    box.BackgroundColor3 = Color3.fromRGB(16, 12, 28)
    box.BackgroundTransparency = 0.1
    box.Active = true
    box.Draggable = true
    box.Parent = farmGui
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke", box)
    st.Color, st.Thickness = Color3.fromRGB(34, 211, 166), 2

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
    title.Text = "Kovak • " .. T(def.title[1], def.title[2])
    title.TextColor3 = Color3.fromRGB(34, 211, 166)
    local lines = {}
    for i = 1, 7 do lines[i] = label(34 + (i - 1) * 22, 13, false) end
    local statusLbl = label(34 + 7 * 22, 11, false)
    statusLbl.TextColor3 = Color3.fromRGB(170, 160, 200)

    local function button(x, w, text, color, fn)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(w, 34)
        b.Position = UDim2.new(0, x, 1, -42)
        b.BackgroundColor3 = color
        b.Font = Enum.Font.GothamBold
        b.TextSize = 13
        b.TextColor3 = Color3.new(1, 1, 1)
        b.Text = text
        b.Parent = box
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
        b.MouseButton1Click:Connect(fn)
        return b
    end
    local pauseBtn
    pauseBtn = button(10, 110, T("Pausar", "Pause"), Color3.fromRGB(124, 58, 237), function()
        farmPaused = not farmPaused
        if farmPaused then
            CFG[def.flag] = false
            pcall(stop)
            pauseBtn.Text = T("Retomar", "Resume")
        else
            CFG[def.flag] = true
            start()
            pauseBtn.Text = T("Pausar", "Pause")
        end
    end)
    button(130, 110, T("Voltar ao script", "Back to script"), Color3.fromRGB(190, 60, 80), function() stopFarm(true) end)

    local function fmt(sec)
        sec = math.floor(sec)
        return string.format("%02d:%02d:%02d", math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
    end
    local acc, active = 0, 0
    farmConn = RS.Heartbeat:Connect(function(dt)
        acc = acc + dt
        if not farmPaused then active = active + dt end
        if acc < 0.4 then return end
        acc = 0
        local s2 = stats()
        local pct = s2.throws > 0 and math.floor(s2.hits / s2.throws * 100) or 0
        local perHour = active > 5 and math.floor(s2.kills / active * 3600) or 0
        lines[1].Text = T("Tempo ativo: ", "Uptime: ") .. fmt(active)
        lines[2].Text = "Kills: " .. s2.kills
        lines[3].Text = T("Alvos escolhidos: ", "Targets picked: ") .. s2.targets
        lines[4].Text = T(def.thrown[1], def.thrown[2]) .. s2.throws
        lines[5].Text = T("Acertos: ", "Hits: ") .. s2.hits .. " (" .. pct .. "%)"
        lines[6].Text = T("Kills por hora: ", "Kills per hour: ") .. perHour
        lines[7].Text = T("Alvo atual: ", "Current target: ") .. (s2.target or "-")
        statusLbl.Text = farmPaused and T("Pausado", "Paused") or (K.status ~= "" and K.status or "...")
    end)
end


local NULL
NULL = setmetatable({}, {__index = function() return NULL end, __call = function() return NULL end})
local LITE_SKIP = {Arena = true, Trash = true, Techs = true, Emotes = true, Assist = true, Power = true, MoveSets = true, Troll = true, Vis = true, Exec = true}
local function mkTab(key, props)
    if MODE == "lite" and LITE_SKIP[key] then return NULL end
    return Window:Tab(props)
end

-- ===================== HUD (classe, FPS, ping, status) =====================

hudGui = Instance.new("ScreenGui")
hudGui.Name = "KovakHUD"
hudGui.ResetOnSpawn = false
hudGui.Parent = K.getGuiParent()

local hudClassLabel, hudStatsLabel, hudStatusLabel, hudFrame
do
    local class = K.getUIClass()
    local color = K.ClassColors[class] or Color3.new(1, 1, 1)
    local frame = K.createFrame(hudGui, {
        Size = UDim2.fromOffset(280, 66),
        Position = UDim2.new(1, -290, 0, 10),
        BackgroundColor3 = Color3.fromRGB(16, 12, 28),
        BackgroundTransparency = 0.15,
    })
    hudFrame = frame
    frame.Visible = CFG.ShowHUD ~= false
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = 1.5
    stroke.Parent = frame
    local text = "Kovak • " .. tostring(class)
    if K.SIMULATED_CLASS then text = text .. " (preview)" end
    local avatar = Instance.new("ImageLabel")
    avatar.Size = UDim2.fromOffset(50, 50)
    avatar.Position = UDim2.fromOffset(8, 8)
    avatar.BackgroundColor3 = Color3.fromRGB(30, 22, 52)
    avatar.BorderSizePixel = 0
    avatar.Parent = frame
    Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
    local avStroke = Instance.new("UIStroke")
    avStroke.Color = color
    avStroke.Thickness = 2
    avStroke.Parent = avatar
    task.spawn(function()
        local okT, img = pcall(function()
            return Players:GetUserThumbnailAsync(K.LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if okT and img then avatar.Image = img end
    end)
    hudClassLabel = K.createLabel(frame, {
        Size = UDim2.new(1, -70, 0, 20), Position = UDim2.fromOffset(66, 4), Text = K.LP.DisplayName .. " • " .. tostring(class) .. (K.SIMULATED_CLASS and " (preview)" or ""),
        Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = color,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    })
    hudStatsLabel = K.createLabel(frame, {
        Size = UDim2.new(1, -70, 0, 14), Position = UDim2.fromOffset(66, 25), Text = "",
        TextSize = 11, TextColor3 = Color3.fromRGB(170, 160, 200),
        TextXAlignment = Enum.TextXAlignment.Left,
    })
    hudStatusLabel = K.createLabel(frame, {
        Size = UDim2.new(1, -70, 0, 16), Position = UDim2.fromOffset(66, 42), Text = "pronto",
        TextSize = 12, TextColor3 = Color3.fromRGB(34, 211, 166),
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    })
end

local hudAcc = 0
hudConn = RS.Heartbeat:Connect(function(dt)
    hudAcc = hudAcc + dt
    if hudAcc < 0.5 then return end
    hudAcc = 0
    hudStatsLabel.Text = string.format("%d FPS • %d ms", math.floor(K.getFPS()), math.floor(K.getPing()))
end)

local function onStatus(text)
    hudStatusLabel.Text = (text ~= "" and text) or "pronto"
end
K.on("STATUS", onStatus)
table.insert(statusHandlers, onStatus)

-- ===================== Início =====================

local Home = Window:Tab({Title = T("Início", "Home"), Icon = "house"})
do
    local hs = Home:Section({Title = "Painel", Opened = true})
    hs:Toggle({Title = T("Mostrar cartão (nome/classe) na tela", "Show on-screen card (name/class)"), Default = CFG.ShowHUD ~= false, Callback = function(v)
        CFG.ShowHUD = v and true or false
        if hudFrame then hudFrame.Visible = CFG.ShowHUD end
    end})
    hs:Paragraph({
        Title = "Classe: " .. tostring(K.getUIClass()),
        Desc = "Bem-vindo, " .. K.LP.DisplayName .. ". Comece pela aba Calibração: grave M1, Block e Dash uma vez, e as funções passam a funcionar também no celular.",
    })
    hs:Button({Title = T("Restaurar botões do jogo", "Restore game buttons"), Icon = "refresh-cw", Callback = function()
        K.restoreTouchUI() K.notify("Hub", T("Botões restaurados.", "Buttons restored."), 3)
    end})
    local statusPara = hs:Paragraph({Title = "Status ao vivo", Desc = "Tudo parado."})
    local function homeStatus(text)
        setDesc(statusPara, (text ~= "" and text) or "Tudo parado.")
    end
    K.on("STATUS", homeStatus)
    table.insert(statusHandlers, homeStatus)

    local act = Home:Section({Title = "Ações rápidas", Opened = true})
    act:Button({Title = "Parar tudo", Icon = "circle-stop", Callback = stopEverything})
    act:Button({Title = "Salvar configurações", Icon = "save", Callback = function()
        K.notify("Kovak", K.saveConfig() and "Config salva." or "Falha ao salvar (writefile).", 3)
    end})
    act:Button({Title = "Copiar Discord", Icon = "copy", Callback = copyDiscord})
    local share = Home:Section({Title = T("Compartilhar configuração", "Share configuration"), Opened = false})
    share:Paragraph({
        Title = T("Como funciona", "How it works"),
        Desc = T("Exportar copia um código KOVAK1:... com seus ajustes, golpes gravados, câmeras das techs, emotes e waypoints. A sua key NÃO vai junto. Quem receber cola em Importar.",
            "Export copies a KOVAK1:... code with your settings, recorded moves, tech cameras, emotes and waypoints. Your key is NOT included. The receiver pastes it in Import."),
    })
    share:Button({Title = T("Exportar (copiar código)", "Export (copy code)"), Icon = "copy", Callback = function()
        local code = K.exportConfigCode()
        if not code then K.notify("Kovak", "Falha ao gerar o código.", 4) return end
        if K.copyText(code) then
            K.notify("Kovak", T("Código copiado (", "Code copied (") .. #code .. " chars)", 4)
        else
            pcall(writefile, "KovakHUB_Share.txt", code)
            K.notify("Kovak", "Sem setclipboard: código salvo em KovakHUB_Share.txt", 6)
        end
    end})
    local pasted = ""
    share:Input({Title = T("Colar código para importar", "Paste code to import"), Placeholder = "KOVAK1:...",
        Callback = function(v) pasted = tostring(v or "") end})
    share:Button({Title = T("Importar configuração", "Import configuration"), Icon = "download", Callback = function()
        confirm(T("Importar configuração", "Import configuration"),
            T("Isto substitui seus ajustes e gravações atuais pelos do código. Continuar?", "This replaces your current settings and recordings with the code's. Continue?"),
            function()
                local ok, err = K.importConfigCode(pasted)
                if ok then
                    K.notify("Kovak", T("Importado. Recarregando a interface...", "Imported. Reloading the interface..."), 4)
                    task.delay(0.6, function() if K.reloadUI then K.reloadUI() end end)
                else
                    K.notify("Kovak", tostring(err), 5)
                end
            end)
    end})
    act:Button({Title = "O que falta calibrar? (console)", Icon = "info", Callback = function() K.reportUnset() end})
end

-- ===================== Combate =====================

local Combat = Window:Tab({Title = T("Combate", "Combat"), Icon = "swords"})
do
    local cb = mods.combat

    local def = Combat:Section({Title = "Defesa", Opened = true})
    addToggle(def, "Auto Block", "AutoBlock", cb, "AutoBlock", "Segura o block quando um inimigo de frente ataca", "shield")
    addToggle(def, "Auto Parry", "AutoParry", cb, "AutoParry", "Toque curto de block no golpe")
    addToggle(def, "Auto Counter", "AutoCounter", cb, "AutoCounter", "Usa o counter gravado")
    addToggle(def, "Auto Evade", "AutoEvade", cb, "AutoEvade", "Dash para trás ao ser atacado")
    addToggle(def, "Auto Escape", "AutoEscape", cb, "AutoEscape", "Foge para uma plataforma com vida baixa", "heart-pulse")
    addSlider(def, "Alcance de reação", "ParryRange", 6, 40, 1)
    plainToggle(def, "Block preditivo (soma a velocidade do inimigo)", "PredictiveBlock", function() end,
        "Aumenta o alcance quando o inimigo vem correndo na sua direção", "radar", CFG.PredictiveBlock)
    addSlider(def, "Momento do impacto na animação (s)", "HitMoment", 0.05, 0.8, 0.01)
    addSlider(def, "Antecedência do block (s) — perfect block ~0.2", "PerfectLead", 0.05, 0.4, 0.01)
    addSlider(def, "Segurar depois do golpe (s)", "BlockAfter", 0.1, 0.8, 0.05)
    addSlider(def, "Máximo com block aberto (s)", "BlockMaxHold", 0.4, 3, 0.1)
    addToggle(def, "Auto Ragdoll Cancel", "AutoRagdollCancel", cb, "AutoRagdollCancel", "Dash ~0.1s antes de tocar o chão quando você é lançado (precisa do Dash gravado)", "tornado")
    addPctSlider(def, "Fugir abaixo de (% de vida)", "EscapePct", 5, 60)
    plainToggle(def, "Heurística de ataque", "AttackHeuristic", function() end,
        "Detecta ataques sem calibrar (animação de ação não repetitiva). Pode dar falso positivo.", "radar", CFG.AttackHeuristic)

    local free = Combat:Section({Title = "Treino e utilidades (FREE)", Opened = true})
    plainToggle(free, "Alvejar dummies (bonecos de treino)", "TargetDummies", function() end,
        "Faz Kill Aura, Supa Tech, Auto Kill, ESP etc. enxergarem os dummies, para você testar", "bot", CFG.TargetDummies)
    plainToggle(free, "Olhar para o inimigo mais próximo", "FaceNearest", function(v) mods.movement.toggleFaceNearest(v) end,
        "Vira seu personagem para o alvo (30 studs)", "locate-fixed")

    addToggle(free, "Anti-Stun", "AntiStun", cb, "AntiStun", "Tira o PlatformStand/ragdoll quando o jogo te trava", "shield")
    addToggle(free, "Orbit Strafe (circular o inimigo)", "OrbitStrafe", cb, "OrbitStrafe", "Gira em volta do inimigo mais próximo olhando para ele", "rotate-cw")
    addSlider(free, "Raio do strafe", "StrafeRadius", 3, 20, 1)
    addSlider(free, "Velocidade do strafe", "StrafeSpeed", 0.5, 8, 0.1)
    addToggle(free, "TP Behind (teleporta atrás do inimigo)", "TPBehind", cb, "TPBehind", "Repete a cada alguns segundos", "navigation")
    addSlider(free, "Intervalo do TP Behind (s)", "TPBehindGap", 0.2, 4, 0.1)

    local atk = Combat:Section({Title = "Ataque", Opened = false})
    addToggle(atk, "Kill Aura", "KillAura", cb, "KillAura", "Ataca o inimigo mais próximo", "flame")
    addSlider(atk, "Alcance da aura", "AuraRange", 4, 40, 1)
    addToggle(atk, "Auto Combo", "AutoCombo", cb, "AutoCombo", nil, "hand-fist")
    addToggle(atk, "Aimbot de câmera", "Aimbot", cb, "Aimbot", "Trava a câmera no inimigo dentro do FOV", "crosshair")
    plainToggle(atk, "Exigir botão direito (PC)", "AimRequireHold", function() end, "Desligue no celular", nil, CFG.AimRequireHold)
    addSlider(atk, "FOV do aimbot", "AimFOV", 10, 180, 1)
    addSlider(atk, "Suavização", "AimSmooth", 1, 20, 1)

    if true then
        local v = Combat:Section({Title = "VIP+", Opened = false})
        addToggle(v, "M1 Punish", "M1Punish", cb, "M1Punish", "M1 logo após o ataque inimigo acabar", "zap")
        addToggle(v, "Auto Ult", "AutoUlt", cb, "AutoUlt", "Tenta a ultimate com inimigo perto (grave a Ultimate)", "sparkles")
        addToggle(v, "Auto Skills (rodízio dos golpes gravados)", "AutoSkills", cb, "AutoSkills", "Usa Golpe 1-4 gravados no inimigo mais próximo", "swords")
        addSlider(v, "Intervalo por golpe (s)", "SkillGap", 0.5, 10, 0.1)
        addToggle(v, "Magnet (colado atrás do inimigo)", "Magnet", cb, "Magnet", "Acompanha cada movimento do alvo", "magnet")
        addSlider(v, "Distância do magnet", "MagnetDist", 2, 10, 0.5)
    else
        lockedSection(Combat, "M1 Punish e Auto Ult", "VIP+")
    end

    if true then
        local p = Combat:Section({Title = "PREMIUM+", Opened = false})
        addToggle(p, "Hitbox", "Hitbox", cb, "Hitbox", "Expande a hitbox dos inimigos", "scan-eye")
        addSlider(p, "Tamanho da hitbox", "HitboxSize", 4, 40, 1)
        addToggle(p, "Underground", "Underground", cb, "Underground", "Desativa o void enquanto ativo")
        addToggle(p, "Under Enemy", "UnderEnemy", cb, "UnderEnemy")
        addToggle(p, "Auto Black Flash", "AutoBlackFlash", cb, "AutoBlackFlash",
            "Parry perfeito no M1 inimigo, depois 2 M1 seguidos (Critical -> Black Flash, janela de 4s)", "zap")
        addSlider(p, "Intervalo entre os 2 M1 (s)", "BFGap", 0.1, 0.8, 0.02)
        local af = Combat:Section({Title = "Auto Farm (PREMIUM+)", Opened = true})
        af:Paragraph({Title = "O que faz", Desc = "Escolhe alvo (dummy e/ou jogador), vai atrás dele, bate sem parar, usa seus golpes gravados e troca ao matar. Combine com Auto Block e Auto Escape."})
        addToggle(af, "Auto Farm", "AutoFarm", cb, "AutoFarm", nil, "bot")
        plainToggle(af, "Alvejar dummies", "FarmDummies", function() end, nil, nil, CFG.FarmDummies)
        plainToggle(af, "Alvejar jogadores", "FarmPlayers", function() end, nil, nil, CFG.FarmPlayers)
        plainToggle(af, "Priorizar menor vida", "FarmLowest", function() end, nil, nil, CFG.FarmLowest)
        plainToggle(af, "Usar golpes gravados", "FarmSkills", function() end, nil, nil, CFG.FarmSkills)
        addSlider(af, "Intervalo entre M1 (s)", "FarmGap", 0.1, 0.8, 0.02)
        addSlider(af, "Distância atrás do alvo", "FarmBehind", 2, 8, 0.5)
        af:Button({Title = T("Abrir Modo Farm (painel)", "Open Farm Mode (panel)"), Icon = "play", Callback = function() startFarm("kill") end})
        addToggle(p, "Top Lay (deitado em cima do inimigo)", "TopLay", cb, "TopLay", "Fica de bruços sobre a cabeça do alvo, rosto virado para ele", "ghost")
        addSlider(p, "Altura sobre o alvo", "TopHeight", 1.5, 8, 0.1)

        local vt = Combat:Section({Title = "Void Trap (PREMIUM+)", Opened = true})
        vt:Paragraph({
            Title = "Para golpes que prendem/puxam o inimigo",
            Desc = "Detecta seu personagem (Garou: golpes 2 e 3; Atomic Samurai: golpe 2) e, ao usar o golpe, leva você e o inimigo preso para perto do void. Quando ele é solto, você volta e ele cai. Os nomes dos golpes são suposições: se não detectar, marque os golpes abaixo ou grave-os na Calibração.",
        })
        local detPara = vt:Paragraph({Title = "Personagem detectado", Desc = "Toque em Detectar (precisa estar com os golpes na hotbar)."})
        vt:Button({Title = "Detectar personagem", Icon = "scan-eye", Callback = function()
            local id, label = cb.detectCharacter()
            setDesc(detPara, label and (label .. " (dispara nos golpes " .. table.concat(cb.CHAR_PROFILES[id].slots, ", ") .. ")") or "Não identificado: escolha abaixo ou marque os golpes manualmente.")
        end})
        vt:Dropdown({
            Title = "Personagem", Values = {"auto", "garou", "atomic", "tatsumaki"}, Value = CFG.VoidChar,
            Callback = function(v) CFG.VoidChar = v end,
        })
        plainToggle(vt, "Void Trap automático", "VoidTrap", function(v)
            if v then cb.startVoidTrap() else cb.stopVoidTrap() end
        end, nil, "skull")
        for n = 1, 4 do
            plainToggle(vt, "Disparar no Golpe " .. n, "VoidSkill" .. n, function() end, nil, nil, CFG["VoidSkill" .. n])
        end
        addSlider(vt, "Atraso até o golpe prender (s)", "VoidDelay", 0, 1.5, 0.05)
        addSlider(vt, "Tempo máximo no void (s)", "VoidHold", 1, 10, 0.1)
        addSlider(vt, "Espera para o golpe prender (s)", "VoidGrab", 0.3, 3, 0.1)
        addSlider(vt, "Altura sobre o fundo do void (studs)", "VoidMargin", 8, 80, 1)
        vt:Button({Title = "Void Trap agora (manual)", Icon = "zap", Callback = function()
            if not cb.voidTrapNow() then K.notify("Void Trap", "Já em andamento ou sem personagem.", 3) end
        end})
    else
        lockedSection(Combat, "Hitbox, Underground e Under Enemy", "PREMIUM+")
    end

    if K.canUseUI("ADMIN") then
        local a = Combat:Section({Title = "ADMIN+", Opened = false})
        addToggle(a, "Auto Kill", "AutoKill", cb, "AutoKill", "Alvo de menos vida, fica atrás e ataca; troca ao matar", "skull")
        addSlider(a, "Alcance de busca", "KillRange", 50, 1000, 10)
        addSlider(a, "Distância atrás do alvo", "KillBehind", 2, 10, 1)
        plainToggle(a, "Priorizar menor vida", "KillLowestHp", function() end, nil, nil, CFG.KillLowestHp)
    else
        lockedSection(Combat, "Auto Kill", "ADMIN+")
    end
end

-- ===================== Trashcan =====================

local TrashTab = mkTab("Trash", {Title = "Trashcan", Icon = "trash-2"})
if true then
    local cb = mods.combat
    local ts = TrashTab:Section({Title = "Auto Trashcan (PREMIUM+)", Opened = true})
    ts:Paragraph({
        Title = "Como funciona",
        Desc = "Acha um alvo com pouca vida, pega uma lixeira (socando), teleporta para trás dele, joga e repete até ele morrer. Depois escolhe outro alvo. Antes de usar: grave M1 e registre a lixeira abaixo.",
    })
    addToggle(ts, "Ativar Auto Trashcan", "AutoTrash", cb, "AutoTrash", nil, "trash-2")
    local trashStatus = ts:Paragraph({Title = "Status", Desc = "Parado."})
    local function trashStatusHandler(text)
        setDesc(trashStatus, (text ~= "" and text) or "Parado.")
    end
    K.on("STATUS", trashStatusHandler)
    table.insert(statusHandlers, trashStatusHandler)

    local tune = TrashTab:Section({Title = "Ajustes", Opened = true})
    addPctSlider(tune, "Atacar quem tem menos de (% de vida)", "TrashHpPct", 5, 100)
    plainToggle(tune, "Qualquer alvo (ignorar limite de vida)", "TrashAny", function() end, nil, nil, CFG.TrashAny)
    addSlider(tune, "Distância atrás do alvo (studs)", "TrashBehind", 2, 12, 1)
    addSlider(tune, "Antecipação da mira (s)", "TrashLead", 0, 0.4, 0.01)
    addSlider(tune, "Intervalo entre socos (s)", "TrashPunchGap", 0.1, 0.8, 0.05)
    addSlider(tune, "Espera após jogar (s)", "TrashThrowGap", 0.3, 2, 0.05)
    plainToggle(tune, "Assumir que peguei após socar", "TrashAssumeHold", function() end,
        "Ligue se o hub não conseguir confirmar que você está segurando a lixeira", nil, CFG.TrashAssumeHold)

    local farm = TrashTab:Section({Title = T("Modo Farm", "Farm Mode"), Opened = true})
    farm:Paragraph({
        Title = T("Painel de farm", "Farm panel"),
        Desc = T("Esconde o hub e abre um painel com tempo ativo, kills, lançamentos, acertos e kills/hora. O botão Voltar traz o script normal.",
            "Hides the hub and opens a panel with uptime, kills, throws, hits and kills/hour. The Back button brings the normal script back."),
    })
    farm:Button({Title = T("Iniciar Modo Farm", "Start Farm Mode"), Icon = "play", Callback = function() startFarm("trash") end})

    local reg = TrashTab:Section({Title = "Lixeiras do mapa", Opened = true})
    local countPara = reg:Paragraph({
        Title = "Registro",
        Desc = K.TRASH.name and ("Registrada: " .. K.TRASH.name) or "Nenhuma registrada: usando busca genérica por nome (trash/garbage/dumpster).",
    })
    reg:Button({Title = "Contar lixeiras no mapa", Icon = "locate-fixed", Callback = function()
        task.spawn(function()
            local n = cb.trashCount()
            setDesc(countPara, n .. " lixeira(s) encontrada(s) com o nome atual.")
            K.notify("Trashcan", n .. " lixeira(s) encontrada(s).", 4)
        end)
    end})
    local picked
    local candDrop = reg:Dropdown({
        Title = "Objetos perto de você", Values = {"(escaneie perto de uma lixeira)"},
        Callback = function(v) picked = v end,
    })
    reg:Button({Title = "Escanear perto de mim", Icon = "scan-eye", Callback = function()
        local list = cb.trashCandidates()
        local names = {}
        for _, c in ipairs(list) do
            table.insert(names, c.name)
        end
        if #names == 0 then names = {"(nada perto)"} end
        pcall(function() candDrop:Refresh(names) end)
        K.notify("Trashcan", #list .. " objeto(s) perto. Escolha a lixeira na lista.", 5)
    end})
    reg:Button({Title = "Registrar o selecionado como lixeira", Icon = "check", Callback = function()
        if not picked or picked:sub(1, 1) == "(" then
            K.notify("Trashcan", "Escaneie e escolha um objeto primeiro.", 4)
            return
        end
        task.spawn(function()
            local n = cb.useTrashName(picked)
            setDesc(countPara, "Registrada: " .. picked .. " (" .. n .. " no mapa)")
            K.notify("Trashcan", picked .. " registrada: " .. n .. " no mapa.", 5)
        end)
    end})
    reg:Button({Title = "Limpar registro", Icon = "undo", Callback = function()
        cb.clearTrashName()
        setDesc(countPara, "Nenhuma registrada: usando busca genérica por nome.")
    end})
else
    lockedSection(TrashTab, "Auto Trashcan", "PREMIUM+")
end

-- ===================== Techs =====================

local TechTab = mkTab("Techs", {Title = "Techs", Icon = "zap"})
if true then
    local tc = mods.techs
    local sel = tc.PRESETS[1]
    local ts = TechTab:Section({Title = "Techs gravadas (PREMIUM+)", Opened = true})
    ts:Paragraph({
        Title = "Como usar",
        Desc = "Escolha a tech, toque em Gravar, e faça a tech inteira no jogo dentro de 8 segundos. Depois toque em Executar. Cada tech fica salva na sua config.",
    })
    local techStatus = ts:Paragraph({Title = "Tech selecionada", Desc = sel .. ": " .. tc.status(sel)})
    local function refreshTech()
        setDesc(techStatus, sel .. ": " .. tc.status(sel))
    end
    ts:Dropdown({
        Title = "Tech", Values = tc.PRESETS, Value = sel,
        Callback = function(v)
            sel = v
            refreshTech()
        end,
    })
    ts:Button({Title = "Executar", Icon = "play", Callback = function() tc.play(sel) end})
    ts:Button({Title = "Gravar", Icon = "video", Callback = function() tc.record(sel) end})
    ts:Button({Title = "Cancelar execução", Icon = "circle-stop", Callback = function() tc.cancel() end})
    ts:Button({Title = "Apagar gravação", Icon = "trash-2", Callback = function()
        tc.clear(sel)
        refreshTech()
    end})
    local techHandler = function() refreshTech() end
    K.on("SLOT_CHANGED", techHandler)
    table.insert(slotHandlers, techHandler)

    local guide = TechTab:Section({Title = "Guia das techs (wiki da comunidade)", Opened = false})
    guide:Paragraph({Title = "Twisted", Desc = "Acerte os 4 M1, ande um pouco para trás e dê dash para frente antes do alvo cair no chão. Grave exatamente isso."})
    guide:Paragraph({Title = "Supa (Martial Artist)", Desc = "Uppercut do dragão a ~45 graus andando para o inimigo. Depois: Earth Splitting Strike a 3/4 da altura do pulo, com a câmera virada para o dragão."})
    guide:Paragraph({Title = "Oreo, K1MG, King, Kiba", Desc = "Não achei passos confiáveis e escritos dessas techs. Faça você mesmo uma vez com a gravação (8s): o hub repete idêntico depois."})
    local cfgSec = TechTab:Section({Title = "Ajustes", Opened = false})
    local supa = TechTab:Section({Title = "Supa Tech automática", Opened = true})
    plainToggle(supa, "Supa Tech (dash colado após uppercut)", nil, function(v)
        if v then tc.startSupaTech() else tc.stopSupaTech() end
    end, "Ao fazer seu uppercut, dá dash sozinho e fica colado no inimigo. Precisa: uppercut aprendido + Dash gravado na Calibração.", "tornado")
    supa:Slider({Title = T("Espera pós-uppercut (s)", "Wait after uppercut (s)"), Step = 0.02, Value = {Min = 0, Max = 0.6, Default = CFG.SupaDelay}, Callback = function(v) CFG.SupaDelay = v end})
    supa:Slider({Title = "Duração (s)", Step = 0.05, Value = {Min = 0.2, Max = 2, Default = CFG.SupaTime}, Callback = function(v) CFG.SupaTime = v end})
    supa:Slider({Title = "Intervalo entre dashes (s)", Step = 0.01, Value = {Min = 0.05, Max = 0.6, Default = CFG.SupaGap}, Callback = function(v) CFG.SupaGap = v end})
    supa:Slider({Title = "Distância para colar (studs)", Step = 0.5, Value = {Min = 2, Max = 8, Default = CFG.SupaStick}, Callback = function(v) CFG.SupaStick = v end})
    local bd = TechTab:Section({Title = T("Tech Builder (desenhe sua tech)", "Tech Builder (draw your tech)"), Opened = true})
    bd:Paragraph({
        Title = T("Como usar", "How to use"),
        Desc = T("Monte a tech em passos, na ordem: dash, esperar, colar no inimigo, ficar no ar, câmera (olhar inimigo / girar), M1, golpe, ult... Depois toque em Executar. Salve com um nome para reutilizar. Dash, M1, golpes e ult usam os comandos gravados na Calibração.",
            "Build the tech in ordered steps: dash, wait, stick to enemy, stay in the air, camera (face enemy / spin), M1, skill, ult... then tap Run. Save with a name to reuse. Dash, M1, skills and ult use the commands recorded in Calibration."),
    })
    local cur = {}
    local STEPS = {
        {"Dash frente", {t = "dash", dir = "fwd"}}, {"Dash esquerda", {t = "dash", dir = "left"}},
        {"Dash direita", {t = "dash", dir = "right"}}, {"Dash trás", {t = "dash", dir = "back"}},
        {"Esperar", {t = "wait"}}, {"Colar no inimigo", {t = "stick", on = true}}, {"Soltar do inimigo", {t = "stick", on = false}},
        {"Ficar no ar", {t = "air"}}, {"Câmera: olhar inimigo", {t = "cam", mode = "face"}},
        {"Câmera: girar 360", {t = "cam", mode = "spin", deg = 360}}, {"Câmera: soltar", {t = "cam", mode = "release"}},
        {"M1", {t = "m1"}}, {"Golpe 1", {t = "skill", n = 1}}, {"Golpe 2", {t = "skill", n = 2}},
        {"Golpe 3", {t = "skill", n = 3}}, {"Golpe 4", {t = "skill", n = 4}}, {"Ult", {t = "ult"}},
        {"TP atrás do inimigo", {t = "behind"}}, {"Block ligar", {t = "block", on = true}}, {"Block desligar", {t = "block", on = false}},
    }
    local stepNames, stepByName = {}, {}
    for _, s in ipairs(STEPS) do table.insert(stepNames, s[1]) stepByName[s[1]] = s[2] end
    local pickName, pickVal = STEPS[1][1], 0.3
    local listPara
    local function copyStep(s) local o = {} for k, v in pairs(s) do o[k] = v end return o end
    local function refreshList()
        local lines = {}
        for i, s in ipairs(cur) do lines[#lines + 1] = i .. ". " .. tc.describeStep(s) end
        if listPara then pcall(function() listPara:SetDesc(#lines > 0 and table.concat(lines, "\n") or T("(vazio)", "(empty)")) end) end
    end
    bd:Dropdown({Title = T("Tipo de passo", "Step type"), Values = stepNames, Value = pickName, Callback = function(v) pickName = v end})
    bd:Slider({Title = T("Valor (segundos de espera / ar / câmera)", "Value (seconds of wait / air / camera)"), Step = 0.05,
        Value = {Min = 0.05, Max = 2, Default = 0.3}, Callback = function(v) pickVal = v end})
    bd:Button({Title = T("Adicionar passo", "Add step"), Icon = "plus", Callback = function()
        local s = copyStep(stepByName[pickName] or {t = "wait"})
        if s.t == "wait" or s.t == "air" or s.t == "cam" then s.s = pickVal end
        table.insert(cur, s)
        refreshList()
    end})
    bd:Button({Title = T("Modelo: dash colado", "Template: stuck dash"), Icon = "wand-sparkles", Callback = function()
        cur = {{t = "stick", on = true}, {t = "dash", dir = "fwd"}, {t = "wait", s = 0.3}, {t = "stick", on = false}}
        refreshList()
    end})
    bd:Button({Title = T("Modelo: dash no ar com câmera", "Template: air dash with camera"), Icon = "wand-sparkles", Callback = function()
        cur = {{t = "air", s = 0.6}, {t = "cam", mode = "face", s = 0.6}, {t = "dash", dir = "fwd"}, {t = "wait", s = 0.3}, {t = "cam", mode = "release"}}
        refreshList()
    end})
    bd:Button({Title = T("Remover último", "Remove last"), Icon = "undo-2", Callback = function() table.remove(cur) refreshList() end})
    bd:Button({Title = T("Limpar", "Clear"), Icon = "trash-2", Callback = function() cur = {} refreshList() end})
    bd:Button({Title = T("Executar", "Run"), Icon = "play", Callback = function() tc.runBuild(cur) end})
    listPara = bd:Paragraph({Title = T("Passos", "Steps"), Desc = T("(vazio)", "(empty)")})
    local saveName = ""
    bd:Input({Title = T("Nome para salvar", "Name to save"), Placeholder = "ex: MinhaTech", Callback = function(v) saveName = tostring(v or "") end})
    local loadDrop
    local function buildNames()
        local out = {}
        for n in pairs(K.Builds or {}) do table.insert(out, n) end
        table.sort(out)
        if #out == 0 then out = {"(nenhuma)"} end
        return out
    end
    bd:Button({Title = T("Salvar tech", "Save tech"), Icon = "save", Callback = function()
        if saveName == "" or #cur == 0 then K.notify("Builder", "Dê um nome e adicione passos.", 4) return end
        K.Builds = K.Builds or {}
        K.Builds[saveName] = {}
        for i, s in ipairs(cur) do K.Builds[saveName][i] = copyStep(s) end
        K.saveConfig()
        pcall(function() loadDrop:Refresh(buildNames()) end)
        K.notify("Builder", "Tech '" .. saveName .. "' salva.", 3)
    end})
    local loadSel
    loadDrop = bd:Dropdown({Title = T("Techs salvas", "Saved techs"), Values = buildNames(), Callback = function(v) loadSel = v end})
    bd:Button({Title = T("Carregar", "Load"), Icon = "folder-open", Callback = function()
        local b = loadSel and K.Builds and K.Builds[loadSel]
        if not b then return end
        cur = {}
        for i, s in ipairs(b) do cur[i] = copyStep(s) end
        refreshList()
    end})

    cfgSec:Slider({Title = "Multiplicador de delay", Step = 0.05,
        Value = {Min = 0.1, Max = 3, Default = CFG.TechDelayMul},
        Callback = function(v) CFG.TechDelayMul = v end})
    plainToggle(cfgSec, "Auto-tech no uppercut (Oreo)", nil, function(v)
        if v then tc.startAutoUppercutTech("Oreo") else tc.stopAutoUppercutTech() end
    end, "Requer aprender o uppercut na aba Calibração e gravar a tech Oreo", "repeat")
    cfgSec:Slider({Title = "Atraso da auto-tech (s)", Step = 0.01,
        Value = {Min = 0, Max = 1, Default = CFG.OreoStart},
        Callback = function(v) CFG.OreoStart = v end})
else
    lockedSection(TechTab, "Techs", "PREMIUM+")
end

-- ===================== Tech Lib =====================

local TLTab = Window:Tab({Title = "Tech Lib", Icon = "library"})
if mods.techlib then
    local tl = mods.techlib
    pcall(tl.syncCustom)
    local sel = tl.ORDER[1]
    local loading = false
    local cat = "Todas"
    local ctl = {}
    local info
    local function names()
        local out = {}
        for _, n in ipairs(tl.byCategory(cat)) do table.insert(out, n) end
        return out
    end
    local function describe()
        local d = tl.DEF[sel]
        local ok, bad = tl.stats()
        setDesc(info, sel .. " [" .. d.status .. "] · " .. d.cat .. "\n" .. d.desc ..
            "\nGatilho: " .. tl.getTrigger(sel) .. " · Sucesso " .. ok .. " / Falha " .. bad)
    end
    local function loadSel()
        loading = true
        local p = tl.getP(sel)
        pcall(function() ctl.d1:Set(p.d1) end)
        pcall(function() ctl.d2:Set(p.d2) end)
        pcall(function() ctl.sens:Set(p.sens) end)
        pcall(function() ctl.steps:Set(p.steps) end)
        pcall(function() ctl.yaw:Set(p.yaw) end)
        pcall(function() ctl.turns:Set(p.turns) end)
        pcall(function() ctl.up:Set(p.up) end)
        pcall(function() ctl.up2:Set(p.up2) end)
        pcall(function() ctl.dir:Select(p.dir == "L" and "Esquerda" or "Direita") end)
        pcall(function() ctl.curve:Select(p.curve == "linear" and "Linear" or "Curva") end)
        pcall(function() ctl.prog:Set(tl.getProg(sel)) end)
        pcall(function() ctl.hot:Set(tl.getHotkey(sel) or "") end)
        loading = false
        describe()
    end
    local function setP(k) return function(v) if not loading then tl.setP(sel, k, v) end end end

    local sec = TLTab:Section({Title = T("Biblioteca de techs", "Tech library"), Opened = true})
    info = sec:Paragraph({Title = T("Tech selecionada", "Selected tech"), Desc = "-"})
    sec:Paragraph({Title = T("Aviso", "Note"), Desc = T(
        "Os programas são aproximações editáveis (não confirmadas). Ajuste os tempos e use os gravadores da Calibração se preferir. Não testado no Roblox.",
        "Programs are editable approximations (unconfirmed). Tune timings or use the Calibration recorders. Not tested in Roblox.")})
    sec:Dropdown({Title = T("Categoria", "Category"), Values = tl.CATS, Value = "Todas", Callback = function(v)
        cat = v
        local l = names()
        pcall(function() ctl.pick:Refresh(l) end)
        if l[1] then sel = l[1]; pcall(function() ctl.pick:Select(sel) end); loadSel() end
    end})
    sec:Input({Title = T("Buscar", "Search"), Placeholder = "oreo, twisted, backdash...", Callback = function(v)
        local l = tl.search(v)
        if #l > 0 then pcall(function() ctl.pick:Refresh(l) end); sel = l[1]; pcall(function() ctl.pick:Select(sel) end); loadSel() end
    end})
    ctl.pick = sec:Dropdown({Title = "Tech", Values = names(), Value = sel, Callback = function(v) sel = v loadSel() end})
    sec:Button({Title = T("Executar", "Run"), Icon = "play", Callback = function()
        local ok, err = tl.run(sel)
        if not ok then K.notify("TechLib", tostring(err), 3) end
    end})
    sec:Button({Title = T("Testar no dummy/alvo", "Test on dummy/target"), Icon = "crosshair", Callback = function() tl.test(sel) end})
    sec:Button({Title = T("CANCELAR (emergência)", "CANCEL (emergency)"), Icon = "circle-stop", Callback = tl.cancel})
    sec:Button({Title = T("Marcar sucesso", "Mark success"), Icon = "check", Callback = function() tl.mark(sel, true) describe() end})
    sec:Button({Title = T("Marcar falha", "Mark failure"), Icon = "x", Callback = function() tl.mark(sel, false) describe() end})
    sec:Toggle({Title = T("Favorita", "Favorite"), Default = false, Callback = function(v) if not loading then tl.setFav(sel, v) end end})
    local histPara = sec:Paragraph({Title = T("Histórico", "History"), Desc = "-"})
    sec:Button({Title = T("Atualizar histórico", "Refresh history"), Icon = "refresh-cw", Callback = function()
        local h = tl.history()
        setDesc(histPara, #h > 0 and table.concat(h, "\n") or "-")
        describe()
    end})

    local par = TLTab:Section({Title = T("Parâmetros da tech", "Tech parameters"), Opened = true})
    local function sl(key, title, mn, mx, st)
        ctl[key] = par:Slider({Title = title, Step = st, Value = {Min = mn, Max = mx, Default = mn}, Callback = setP(key)})
    end
    sl("d1", T("Atraso antes (s)", "Delay before (s)"), 0, 1, 0.01)
    sl("d2", T("Atraso depois (s)", "Delay after (s)"), 0, 1, 0.01)
    sl("sens", T("Sensibilidade da câmera (x)", "Camera sensitivity (x)"), 0.2, 3, 0.05)
    sl("steps", T("Passos do flick", "Flick steps"), 1, 24, 1)
    sl("yaw", T("Ângulo do flick (graus)", "Flick angle (deg)"), 0, 360, 5)
    sl("turns", T("Giros (multi-turn)", "Turns (multi-turn)"), 1, 4, 1)
    sl("up", T("Skill principal (0 = nenhuma)", "Main skill (0 = none)"), 0, 4, 1)
    sl("up2", T("Skill secundária (0 = nenhuma)", "Second skill (0 = none)"), 0, 4, 1)
    ctl.dir = par:Dropdown({Title = T("Direção", "Direction"), Values = {"Direita", "Esquerda"}, Value = "Direita", Callback = function(v)
        if not loading then tl.setP(sel, "dir", v == "Esquerda" and "L" or "R") end
    end})
    ctl.curve = par:Dropdown({Title = T("Câmera", "Camera"), Values = {"Curva", "Linear"}, Value = "Curva", Callback = function(v)
        if not loading then tl.setP(sel, "curve", v == "Linear" and "linear" or "curve") end
    end})
    ctl.prog = par:Input({Title = T("Programa (editável)", "Program (editable)"), Placeholder = "w:0.1,dash,...", Callback = function(v)
        if not loading and tostring(v or "") ~= "" then tl.setProg(sel, tostring(v)) end
    end})
    ctl.hot = par:Input({Title = T("Tecla (só PC, ex: G)", "Hotkey (PC only, e.g. G)"), Placeholder = "G", Callback = function(v)
        if not loading then tl.setHotkey(sel, tostring(v or ""):upper()) end
    end})
    par:Dropdown({Title = T("Gatilho (celular e PC)", "Trigger (mobile & PC)"), Values = {"manual", "m1:2", "m1:3", "m1:4", "uppercut", "anim:13294471966", "anim:10479335397|13380255751", "anim:10491993682"}, Value = "manual", Callback = function(v)
        if not loading then tl.setTrigger(sel, v == "manual" and "" or v) end
    end})
    par:Button({Title = T("Restaurar padrão", "Reset to default"), Icon = "undo-2", Callback = function() tl.reset(sel) loadSel() end})

    local au = TLTab:Section({Title = T("Execução automática", "Auto trigger"), Opened = true})
    au:Toggle({Title = T("Auto técnica (usa o gatilho da tech selecionada)", "Auto tech (uses selected tech trigger)"), Default = false, Callback = function(v)
        tl.setAuto(v, sel)
    end})
    au:Button({Title = T("Usar tech selecionada no auto", "Use selected tech for auto"), Icon = "target", Callback = function() tl.setActive(sel) end})
    local sx = TLTab:Section({Title = T("Shift Lock e giro", "Shift Lock & spin"), Opened = true})
    sx:Paragraph({Title = "Spin Dash", Desc = T(
        "Tira o Shift Lock, dá o dash, gira o personagem e religa. Use as techs 'Spin Dash'. Passos novos: slx (Shift Lock off), slr (volta), spin:graus:seg:passos, home+:vel / home- (guiar até o alvo).",
        "Turns Shift Lock off, dashes, spins the character, turns it back on. Use the 'Spin Dash' techs. New steps: slx, slr, spin:deg:sec:steps, home+:speed / home-.")})
    sx:Toggle({Title = T("Face Lock (olhar o inimigo mais próximo)", "Face Lock (face nearest enemy)"), Default = false, Callback = function(v) tl.setFaceLock(v) end})
    sx:Button({Title = T("Shift Lock OFF agora", "Shift Lock OFF now"), Icon = "x", Callback = function() tl.forceShiftlock("off") end})
    sx:Button({Title = T("Shift Lock ON agora", "Shift Lock ON now"), Icon = "check", Callback = function() tl.forceShiftlock("on") end})
    sx:Button({Title = T("Shift Lock padrão do jogo", "Game default Shift Lock"), Icon = "undo-2", Callback = function() tl.forceShiftlock("game") end})
    task.defer(loadSel)
end



-- ===================== Golpes pela ferramenta (Console Move) =====================
do
    local gs = TLTab:Section({Title = T("Entrada direta e golpes por nome", "Direct input & moves by name"), Opened = false})
    gs:Paragraph({Title = T("Para que serve", "What it does"), Desc = T(
        "Entrada direta: M1, block e dash saem pelo canal do próprio personagem (funciona no celular sem teclado). Golpes por nome usam a ferramenta do golpe, sem depender da tecla.",
        "Direct input: M1, block and dash go through your character's channel (works on mobile). Moves by name use the move tool, no key needed.")})
    gs:Toggle({Title = T("Entrada direta (M1/Block/Dash)", "Direct input (M1/Block/Dash)"), Default = CFG.DirectInput ~= false, Callback = function(v)
        CFG.DirectInput = v CFG.DirectDash = v
    end})
    gs:Toggle({Title = T("Skills 1-4 pela ordem das ferramentas", "Skills 1-4 by tool order"), Default = CFG.SkillByTool == true, Callback = function(v) CFG.SkillByTool = v end})
    local picked
    local dd = gs:Dropdown({Title = T("Suas ferramentas/golpes", "Your tools/moves"), Values = K.toolList(), Callback = function(v) picked = v end})
    gs:Button({Title = T("Atualizar lista", "Refresh"), Icon = "refresh-cw", Callback = function() pcall(function() dd:Refresh(K.toolList()) end) end})
    gs:Button({Title = T("Usar golpe selecionado", "Use selected move"), Icon = "play", Callback = function()
        if picked and K.useTool(picked) then K.notify("Golpe", picked, 2) else K.notify("Golpe", T("Escolha um golpe da lista.", "Pick a move."), 3) end
    end})
end

-- ===================== Criar techs próprias =====================
if mods.techlib then
    local tl = mods.techlib
    local csec = TLTab:Section({Title = T("Criar minha tech", "Create my tech"), Opened = false})
    local cname, cprog, ctrig = "", "", "manual"
    local cprogBox
    csec:Paragraph({Title = T("Como funciona", "How it works"), Desc = T(
        "1) Toque em Gravar e faça a sequência (M1, skills, dash, counter) como no jogo - os tempos entre as ações são gravados. 2) Toque em Parar. 3) Dê um nome e salve. Dá para editar o programa na caixa (passos: m1, s1-s4, dash, dashL, dashR, w:0.1, xcz, spin, flick...).",
        "1) Tap Record and perform the sequence (M1, skills, dash, counter) in-game - the real delays are recorded. 2) Tap Stop. 3) Name and save it. You can edit the program in the box.")})
    csec:Button({Title = T("Gravar", "Record"), Callback = function()
        tl.recStart()
        if mods.arena then
            mods.arena.onRecStopped = function(p) cprog = p pcall(function() cprogBox:Set(p) end) end
            pcall(mods.arena.recHud, true)
        end
        K.notify("TechLib", T("Gravando... faça a sequência (ou use o painel de botões) e toque em Parar.", "Recording... do the sequence (or use the button panel) then tap Stop."), 4)
    end})
    csec:Button({Title = T("Parar gravação", "Stop recording"), Callback = function()
        cprog = tl.recStop()
        if mods.arena then pcall(mods.arena.recHud, false) end
        pcall(function() cprogBox:Set(cprog) end)
        K.notify("TechLib", T("Gravado: ", "Recorded: ") .. (cprog ~= "" and cprog or "(vazio)"), 5)
    end})
    cprogBox = csec:Input({Title = T("Programa (editável)", "Program (editable)"), Placeholder = "m1,w:0.1,dash,s2", Callback = function(v) cprog = v end})
    csec:Input({Title = T("Nome da tech", "Tech name"), Placeholder = "Minha tech 1", Callback = function(v) cname = v end})
    csec:Dropdown({Title = T("Gatilho", "Trigger"), Values = {"manual", "m1:3", "m1:4", "uppercut", "anim:13294471966", "anim:10503381238"}, Value = "manual", Callback = function(v) ctrig = v end})
    csec:Button({Title = T("Salvar tech", "Save tech"), Callback = function()
        local ok, err = tl.createCustom(cname, cprog, ctrig ~= "manual" and ctrig or "")
        if ok then
            pcall(K.saveConfig)
            K.notify("TechLib", T("Salva em 'Minhas techs'. Reabra a aba para ver na lista.", "Saved in 'Minhas techs'. Re-open the tab to see it."), 5)
        else K.notify("TechLib", tostring(err), 5) end
    end})
    csec:Button({Title = T("Testar programa agora", "Test program now"), Callback = function()
        local ok = tl.createCustom("__teste", cprog, "")
        if ok then tl.run("__teste") task.delay(8, function() tl.deleteCustom("__teste") end) end
    end})
    if K.getUIClass() == "ADMIN" or K.getUIClass() == "EXECUTOR" then
        csec:Button({Title = T("Prévia da trajetória do programa", "Preview program trajectory"), Icon = "route", Callback = function()
            local ok = tl.createCustom("__prev", cprog, "")
            if not ok then return end
            local okP, info = tl.previewPath("__prev")
            tl.deleteCustom("__prev")
            K.notify("Trajetória", okP and (T("Linha azul por ", "Blue line for ") .. tostring(info) .. T(" deslocamentos (estimativa).", " moves (estimate).")) or tostring(info), 5)
        end})
    end
    csec:Button({Title = T("Apagar tech própria (nome acima)", "Delete own tech (name above)"), Callback = function()
        K.notify("TechLib", tl.deleteCustom(cname) and "Apagada." or "Nenhuma tech própria com esse nome.", 4)
        pcall(K.saveConfig)
    end})
end

-- ===================== Emotes =====================

local EmoteTab = mkTab("Emotes", {Title = "Emotes", Icon = "sparkles"})
do
    local em = mods.emotes
    local sel, candSel
    local lib = EmoteTab:Section({Title = T("Biblioteca de emotes", "Emote library"), Opened = true})
    lib:Paragraph({
        Title = T("Todos os emotes, mesmo sem ter", "All emotes, even if you don't own them"),
        Desc = T("A animação toca no seu personagem e os outros jogadores veem. Para ter os IDs: ligue Espionar (copia os emotes que os outros usam) ou digite um ID.",
            "The animation plays on your character and other players see it. To get IDs: enable Spy (copies emotes others use) or type an ID."),
    })
    local dd = lib:Dropdown({
        Title = "Emote", Values = (#K.Emotes > 0) and em.list() or {"(vazio)"},
        Callback = function(v) sel = v end,
    })
    local function refreshLib()
        local names = em.list()
        if #names == 0 then names = {"(vazio)"} end
        pcall(function() dd:Refresh(names) end)
    end
    lib:Button({Title = T("Tocar", "Play"), Icon = "play", Callback = function()
        if not sel or sel == "(vazio)" then K.notify("Emotes", "Escolha um emote.", 3) return end
        if not em.play(sel) then K.notify("Emotes", "Não deu para tocar.", 3) end
    end})
    lib:Button({Title = T("Parar emote", "Stop emote"), Icon = "circle-stop", Callback = function() em.stop() end})
    lib:Button({Title = T("Apagar da biblioteca", "Delete from library"), Icon = "trash-2", Callback = function()
        if sel then em.remove(sel) end
    end})
    plainToggle(lib, T("Repetir (loop)", "Loop"), "EmoteLoop", function() end, nil, "repeat", CFG.EmoteLoop)
    plainToggle(lib, T("Parar ao andar", "Stop when moving"), "EmoteStopOnMove", function() end, nil, nil, CFG.EmoteStopOnMove)
    local defDD = lib:Dropdown({Title = T("Emotes padrão do Roblox", "Default Roblox emotes"), Values = em.DEFAULT,
        Callback = function(v) em.play(v) end})

    local add = EmoteTab:Section({Title = T("Adicionar por ID", "Add by ID"), Opened = false})
    local nm, idv = "", ""
    add:Input({Title = T("Nome", "Name"), Callback = function(v) nm = tostring(v or "") end})
    add:Input({Title = "ID", Callback = function(v) idv = tostring(v or "") end})
    add:Button({Title = T("Salvar emote", "Save emote"), Icon = "save", Callback = function()
        if em.add(nm, idv) then K.notify("Emotes", "Salvo.", 3) else K.notify("Emotes", "ID inválido ou já existe.", 3) end
    end})
    add:Button({Title = T("Testar o ID", "Test the ID"), Icon = "play", Callback = function() em.playId(idv:match("%d+")) end})

    local spy = EmoteTab:Section({Title = T("Espionar e coletar", "Spy and collect"), Opened = true})
    plainToggle(spy, T("Espionar emotes dos outros", "Spy on others' emotes"), "EmoteSpy", function(v)
        if v then em.startSpy() else em.stopSpy() end
    end, T("Lista as animações de ação que os outros tocam", "Lists action animations others play"), "eye")
    plainToggle(spy, T("Auto-coletar (salva sozinho o que parece emote)", "Auto-collect (saves what looks like an emote)"), "EmoteAutoClaim",
        function() end, T("Salva na biblioteca animações com nome emote/dance/taunt...", "Saves animations named emote/dance/taunt..."), "download", CFG.EmoteAutoClaim)
    spy:Button({Title = T("Aprender os meus emotes (10s)", "Learn my emotes (10s)"), Icon = "brain", Callback = function() em.learnMine(10) end})
    local cdd = spy:Dropdown({Title = T("Candidatos coletados", "Collected candidates"), Values = {"(vazio)"}, Callback = function(v) candSel = v end})
    spy:Button({Title = T("Atualizar candidatos", "Refresh candidates"), Icon = "refresh-cw", Callback = function()
        local l = em.candidateList()
        if #l == 0 then l = {"(vazio)"} end
        pcall(function() cdd:Refresh(l) end)
    end})
    spy:Button({Title = T("Testar candidato", "Preview candidate"), Icon = "play", Callback = function()
        local id = candSel and candSel:match("^(%d+)")
        if id then em.playId(id) end
    end})
    spy:Button({Title = T("Salvar candidato na biblioteca", "Save candidate to library"), Icon = "save", Callback = function()
        local id = candSel and candSel:match("^(%d+)")
        if not id then return end
        local c = em.candidates[id]
        em.add(c and c.name or nil, id)
    end})
    local emH = function() refreshLib() end
    K.on("EMOTES_CHANGED", emH)
    table.insert(emoteHandlers, emH)
end

-- ===================== Assist (extras.lua) =====================

local AssistTab = mkTab("Assist", {Title = T("Assistentes", "Assists"), Icon = "navigation"})
do
    local ex = mods.extras
    local dash = AssistTab:Section({Title = "Dash Assist", Opened = true})
    dash:Paragraph({
        Title = T("Como funciona", "How it works"),
        Desc = T("Quando VOCÊ dá um dash, o hub vira o personagem e a câmera para o inimigo mais próximo (funciona com shiftlock). No side dash, o lado do dash aponta para o inimigo; no dash normal, você vai de frente nele. Precisa gravar Dash, Dash Esquerda e Dash Direita na Calibração para o hub reconhecer qual você usou.",
            "When YOU dash, the hub turns your character and camera to the nearest enemy (works with shiftlock). On a side dash the dash side points at the enemy; on a front dash you go straight at them. Record Dash, Dash Left and Dash Right in Calibration so the hub can tell which one you used."),
    })
    plainToggle(dash, "Dash Assist", "DashAssist", function(v) ex.setDashAssist(v) end, nil, "navigation")
    plainToggle(dash, T("Assistir side dash", "Assist side dash"), "DashAssistSide", function() end, nil, nil, CFG.DashAssistSide)
    plainToggle(dash, T("Assistir dash normal (frente)", "Assist front dash"), "DashAssistFront", function() end, nil, nil, CFG.DashAssistFront)
    addSlider(dash, T("Alcance do lock-on", "Lock-on range"), "DashAssistRange", 10, 120, 1)
    addSlider(dash, T("Ângulo do side dash (0 = direto no inimigo)", "Side dash angle (0 = straight at enemy)"), "DashAssistAngle", 0, 80, 1)
    addSlider(dash, T("Duração do lock (s)", "Lock duration (s)"), "DashAssistTime", 0.15, 1, 0.05)

    local cam = AssistTab:Section({Title = "Camlock", Opened = true})
    plainToggle(cam, "Camlock", "Camlock", function(v) ex.setCamlock(v) end,
        T("Trava a câmera no inimigo mais próximo e mantém nele; funciona com shiftlock", "Locks the camera onto the nearest enemy and sticks to it; works with shiftlock"), "locate-fixed")
    addSlider(cam, T("Alcance", "Range"), "CamlockRange", 15, 200, 1)
    addSlider(cam, T("Suavização (1 = instantâneo)", "Smoothing (1 = instant)"), "CamlockSmooth", 0.05, 1, 0.05)
    addSlider(cam, T("Antecipação da mira (s)", "Aim lead (s)"), "CamlockLead", 0, 0.3, 0.01)

    local hud = AssistTab:Section({Title = "HUDs", Opened = true})
    plainToggle(hud, "Target HUD", "TargetHUD", function(v) ex.setTargetHUD(v) end, T("Vida, distância, DPS, dano total e combo do alvo", "Target HP, distance, DPS, total damage and combo"), "crosshair")
    plainToggle(hud, "Radar", "Radar", function(v) ex.setRadar(v) end, T("Mini-mapa com inimigos (dummies em amarelo)", "Minimap with enemies (dummies in yellow)"), "radar")
    addSlider(hud, T("Alcance do radar", "Radar range"), "RadarRange", 40, 400, 5)
    plainToggle(hud, "Tracers", "Tracers", function(v) ex.setTracers(v) end, T("Linhas até cada inimigo", "Lines to every enemy"), "eye")
    plainToggle(hud, T("Números de dano", "Damage numbers"), "DamageNumbers", function(v) ex.setDamageNumbers(v) end, nil, "flame")

    local tools = AssistTab:Section({Title = T("Ferramentas", "Tools"), Opened = false})
    plainToggle(tools, T("Modo streamer (esconde nomes)", "Streamer mode (hide names)"), "Streamer", function(v) ex.setStreamer(v) end, nil, "eye-off")
    plainToggle(tools, "Auto Rejoin", "AutoRejoin", function(v) ex.setAutoRejoin(v) end, T("Volta ao jogo sozinho se você cair", "Rejoins automatically if you disconnect"), "refresh-cw")
    plainToggle(tools, T("Botão de pânico na tela", "On-screen panic button"), "PanicButton", function(v) ex.setPanicButton(v) end,
        T("Para tudo e te leva para a zona segura com um toque", "Stops everything and sends you to the safe zone in one tap"), "shield")

    if true then
        local sd = AssistTab:Section({Title = "PREMIUM+", Opened = true})
        plainToggle(sd, "Side Dodge", "SideDodge", function(v) ex.setSideDodge(v) end,
            T("Dá side dash (alterna os lados) ao ser atacado. Precisa de Dash Esquerda/Direita gravados.", "Side dashes (alternating sides) when attacked. Needs Dash Left/Right recorded."), "wind")
        addSlider(sd, T("Intervalo mínimo (s)", "Minimum gap (s)"), "SideDodgeGap", 1, 8, 0.1)
    else
        lockedSection(AssistTab, "Side Dodge", "PREMIUM+")
    end
    if true then
        local tn = AssistTab:Section({Title = "VIP+", Opened = true})
        plainToggle(tn, "Auto Taunt", "AutoTaunt", function(v) ex.setAutoTaunt(v) end,
            T("Toca um emote da sua biblioteca quando um inimigo perto de você morre", "Plays an emote from your library when a nearby enemy dies"), "message-circle")
    else
        lockedSection(AssistTab, "Auto Taunt", "VIP+")
    end
end

-- ===================== Poder (power.lua) =====================

local PowerTab = mkTab("Power", {Title = T("Poder", "Power"), Icon = "zap"})
do
    local pw = mods.power
    local LP = Players.LocalPlayer
    local function setList(keys)
        for _, k in ipairs(keys) do
            local t = uiToggles[k]
            if t then pcall(function() t:Set(true) end) end
        end
    end
    local pre = PowerTab:Section({Title = T("Presets (1 toque)", "Presets (1 tap)"), Opened = true})
    pre:Paragraph({
        Title = T("O que fazem", "What they do"),
        Desc = T("Ligam vários recursos de uma vez (só os que sua classe pode usar). Para desligar, use Parar tudo no Início.",
            "Turn several features on at once (only those your class can use). Use Stop everything on Home to turn off."),
    })
    pre:Button({Title = T("Duelo", "Duel"), Icon = "swords", Callback = function()
        setList({"AutoBlock", "AutoBlackFlash", "M1Magnet", "SkillAssist", "DashBoost", "NoKnockback", "PingComp", "DashAssist", "Camlock"})
    end})
    pre:Button({Title = T("Defesa total", "Full defense"), Icon = "shield", Callback = function()
        setList({"AutoBlock", "BlinkDodge", "FaceAttacker", "NoKnockback", "PingComp", "AutoRagdollCancel", "AntiStun"})
    end})
    pre:Button({Title = T("Caçador", "Hunter"), Icon = "crosshair", Callback = function()
        setList({"KillSteal", "M1Magnet", "PunishTP", "AutoBlock", "NoKnockback"})
    end})

    local off = PowerTab:Section({Title = T("Assistentes de ataque", "Attack assists"), Opened = true})
    off:Paragraph({
        Title = T("Importante", "Important"),
        Desc = T("Estes recursos agem na hora em que VOCÊ usa M1, golpe, ult ou dash. Para o hub reconhecer cada ação, grave-as antes na Calibração (M1, Golpe 1-4, Ult, Dash...). Exigem executor com hookmetamethod.",
            "These act the moment YOU use M1, a skill, ult or dash. Record each action first in Calibration (M1, Skill 1-4, Ult, Dash...). Need an executor with hookmetamethod."),
    })
    if true then
        plainToggle(off, "Skill Assist", "SkillAssist", function(v) pw.setSkillAssist(v) end,
            T("Seus golpes 1-4 viram e travam a câmera no inimigo mais próximo", "Skills 1-4 turn you and lock the camera onto the nearest enemy"), "target")
        plainToggle(off, "Ult Assist", "UltAssist", function(v) pw.setUltAssist(v) end,
            T("A ult mira no inimigo mais próximo (trava mais longa)", "Ult aims at the nearest enemy (longer lock)"), "sparkles")
        plainToggle(off, T("Aproximar ao usar golpe", "Close in on skill"), "AssistClose", function() end,
            T("Se o inimigo estiver longe, teleporta para perto antes do golpe", "If the enemy is far, teleports next to them before the skill"), "move")
        addSlider(off, T("Alcance dos assistentes", "Assist range"), "AssistRange", 10, 120, 1)
        plainToggle(off, "M1 Magnet", "M1Magnet", function(v) pw.setM1Magnet(v) end,
            T("Seu M1 nunca erra: cola atrás do inimigo e mira", "Your M1 never misses: snaps behind the enemy and aims"), "magnet")
        addSlider(off, T("Alcance do M1 Magnet", "M1 Magnet range"), "M1MagnetRange", 5, 40, 1)
        plainToggle(off, "Dash Boost", "DashBoost", function(v) pw.setDashBoost(v) end,
            T("Seus dashes vão mais longe (frente, lado e trás)", "Your dashes travel further (front, side, back)"), "chevrons-right")
        addSlider(off, T("Extra dash frente (studs)", "Front dash extra (studs)"), "DashBoostFront", 0, 30, 1)
        addSlider(off, T("Extra dash lado (studs)", "Side dash extra (studs)"), "DashBoostSide", 0, 30, 1)
        addSlider(off, T("Extra dash trás (studs)", "Back dash extra (studs)"), "DashBoostBack", 0, 30, 1)
        plainToggle(off, "Air Combo Lock", "AirLock", function(v) pw.setAirLock(v) end,
            T("Se você e o inimigo estão no ar, acompanha a altura dele", "When you and the enemy are airborne, follows his height"), "feather")
    else
        lockedSection(PowerTab, T("Assistentes de ataque", "Attack assists"), "PREMIUM+")
    end
    plainToggle(off, "M1 Spam", "M1Spam", function(v) pw.setM1Spam(v) end,
        T("M1 em velocidade máxima", "M1 at max speed"), "mouse-pointer-click")
    plainToggle(off, T("M1 Spam só perto de inimigo", "M1 Spam only near enemy"), "M1SpamNear", function() end, nil, nil, CFG.M1SpamNear)
    addSlider(off, T("Intervalo do M1 Spam (s)", "M1 Spam gap (s)"), "M1SpamGap", 0.03, 0.3, 0.01)

    if mods.ultra then
        local ul = mods.ultra
        local nd = PowerTab:Section({Title = T("Dash sem cooldown e anti-status", "No dash cooldown & anti-status"), Opened = true})
        for _, f in ipairs(ul.FEATURES) do
            if f[1] == "Status" then
                plainToggle(nd, T(f[3], f[4]), f[2], function(v) f[5](v) end, f[6], nil, CFG[f[2]])
            end
        end
    end

    local mob = PowerTab:Section({Title = T("Mobile / PC (automático)", "Mobile / PC (automatic)"), Opened = true})
    mob:Paragraph({
        Title = T("Dispositivo detectado: ", "Detected device: ") .. K.PLATFORM,
        Desc = K.IS_MOBILE
            and T("Modo celular: botão flutuante de Camera TP (arraste e toque), dash infinito pelo botão real do jogo, sem teclas.", "Mobile mode: floating Camera TP button (drag and tap), infinite dash through the game's real button, no keys.")
            or T("Modo PC: Camera TP na tecla T, dash infinito pela tecla Q com A/D, teclas Z/X/V nos movesets.", "PC mode: Camera TP on the T key, infinite dash on Q with A/D, Z/X/V keys for movesets."),
    })
    plainToggle(mob, "Camera TP", "CamTP", function(v) pw.setCamTP(v) end,
        K.IS_MOBILE and T("Botão flutuante com a imagem do hub: toque e você teleporta para onde a câmera olha", "Floating button with the hub image: tap to teleport where the camera looks")
            or T("Aperte T para teleportar para onde a câmera olha", "Press T to teleport where the camera looks"), "locate-fixed")
    addSlider(mob, T("Alcance do Camera TP", "Camera TP range"), "CamTPRange", 50, 800, 10)

    if true then
        local adv = PowerTab:Section({Title = T("Combos e invisibilidade", "Combos and invisibility"), Opened = true})
        plainToggle(adv, "Slam Lay", "SlamLay", function(v) pw.setSlamLay(v) end,
            T("Depois do seu golpe, se o inimigo cai no chão você deita em cima dele (rosto na cabeça), dá dash e, quando o dash pega, volta ao normal. Precisa do Dash gravado.",
                "After your hit, if the enemy drops to the ground you lie on top of him (face on his head), dash, and when the dash connects you return to normal. Needs Dash recorded."), "layers")
        addSlider(adv, T("Atraso até o dash (s)", "Delay before dash (s)"), "SlamDashDelay", 0.02, 0.5, 0.01)
        plainToggle(adv, "Instant Twisted", "InstantTwisted", function(v) pw.setInstantTwisted(v) end,
            T("Depois de 4 M1 seguidos espera um instante e dá dash para frente sozinho. Precisa do Dash gravado.",
                "After 4 straight M1s waits a moment and dashes forward by itself. Needs Dash recorded."), "zap")
        addSlider(adv, T("M1 seguidos para disparar", "M1s in a row to trigger"), "TwistedHits", 2, 8, 1)
        addSlider(adv, T("Espera antes do dash (s) - original: 0.36 celular / 0.53 mouse", "Wait before dash (s) - original: 0.36 mobile / 0.53 mouse"), "TwistedDelay", 0.05, 1, 0.01)
        addSlider(adv, T("Janela entre M1 (s)", "Window between M1s (s)"), "TwistedWindow", 0.5, 3, 0.1)
        adv:Paragraph({
            Title = "Sky Ghost (experimental)",
            Desc = T("Seu personagem real fica no alto; você vê um fantasma transparente embaixo (só você) e a câmera fica lá embaixo. Ao usar M1/golpe/ult o personagem desce na hora, o comando é enviado já embaixo (acerta de verdade, sem hitbox maior) e ele sobe de novo. Grave M1 e os golpes na Calibração. Não testado no jogo: depende de como o servidor valida a posição.",
                "Your real character stays high up; you see a transparent ghost below (only you) and the camera stays down there. On M1/skill/ult the character drops instantly, the command is sent while it is down (real hit, no bigger hitbox) and it goes back up. Record M1 and skills in Calibration. Untested in game: depends on how the server validates position."),
        })
        plainToggle(adv, "Sky Ghost", "SkyGhost", function(v) pw.setSkyGhost(v) end, nil, "ghost")
        addSlider(adv, T("Altura (studs)", "Height (studs)"), "SkyHeight", 20, 150, 5)
        addSlider(adv, T("Tempo embaixo após o golpe (s)", "Time down after hit (s)"), "SkyHold", 0.15, 1, 0.05)
    end

    local def = PowerTab:Section({Title = T("Defesa", "Defense"), Opened = true})
    plainToggle(def, T("Bloquear habilidades inimigas (golpes longos)", "Block enemy skills (long moves)"), "SkillBlock", function() end,
        T("Para golpes/habilidades longos, segura o block do início ao fim da animação", "For long moves/skills, holds block from start to end of the animation"), "shield-alert", CFG.SkillBlock)
    addSlider(def, T("Alcance para bloquear habilidades", "Skill block range"), "SkillBlockRange", 12, 60, 1)
    addSlider(def, T("Pausa dos TPs ao usar golpe (s)", "TP pause when using a move (s)"), "ActionPause", 0.1, 1.2, 0.05)
    plainToggle(def, T("Compensar ping no Perfect Block", "Ping compensation (Perfect Block)"), "PingComp", function() end,
        T("Aperta o block mais cedo pela metade do seu ping", "Presses block earlier by half your ping"), "wifi")
    plainToggle(def, "Always Block", "AlwaysBlock", function(v) pw.setAlwaysBlock(v) end,
        T("Mantém o block aberto perto de inimigos (reabre entre ciclos)", "Keeps block up near enemies (reopens between cycles)"), "shield-check")
    addSlider(def, T("Alcance do Always Block", "Always Block range"), "AlwaysBlockRange", 8, 80, 1)
    plainToggle(def, "No Knockback", "NoKnockback", function(v) pw.setNoKnockback(v) end,
        T("Corta a velocidade quando você é lançado/ragdoll", "Cuts your velocity when launched/ragdolled"), "anchor")
    plainToggle(def, "Auto Face Attacker", "FaceAttacker", function(v) pw.setFaceAttacker(v) end,
        T("Vira para quem está te atacando", "Turns to whoever is attacking you"), "refresh-cw")
    if true then
        plainToggle(def, "Blink Dodge", "BlinkDodge", function(v) pw.setBlinkDodge(v) end,
            T("Teleporta de lado no instante do golpe inimigo (sem dash)", "Teleports sideways at the instant of the enemy hit (no dash)"), "zap")
        addSlider(def, T("Distância do blink (studs)", "Blink distance (studs)"), "BlinkDist", 4, 16, 1)
        addSlider(def, T("Intervalo mínimo do blink (s)", "Blink minimum gap (s)"), "BlinkGap", 0.3, 3, 0.1)
        plainToggle(def, "Punish TP", "PunishTP", function(v) pw.setPunishTP(v) end,
            T("Quando o golpe do inimigo termina, vai atrás dele e dá 3 M1", "When the enemy attack ends, goes behind him and hits 3x M1"), "swords")
    end

    if true then
        local ag = PowerTab:Section({Title = T("Agressivo (PREMIUM+)", "Aggressive (PREMIUM+)"), Opened = true})
        plainToggle(ag, "Hit & Run", "HitAndRun", function(v) pw.setHitAndRun(v) end,
            T("Aparece atrás, M1, dash para trás e repete. Precisa do Dash gravado.", "Appears behind, M1, dashes back and repeats. Needs Dash recorded."), "repeat")
        addSlider(ag, T("Espera após o M1 (s)", "Wait after M1 (s)"), "HitRunHit", 0.1, 0.8, 0.02)
        addSlider(ag, T("Espera após o dash (s)", "Wait after dash (s)"), "HitRunBack", 0.2, 2, 0.05)
        plainToggle(ag, "Fling Aura", "FlingAura", function(v) pw.setFlingAura(v) end,
            T("Arremessa quem chegar perto (só alvos de classe menor que a sua)", "Flings anyone who gets close (only targets of a lower class)"), "tornado")
        addSlider(ag, T("Alcance do Fling Aura", "Fling Aura range"), "FlingAuraRange", 6, 40, 1)
        local sel
        local function names()
            local out = {}
            for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then table.insert(out, p.Name) end end
            if #out == 0 then out = {"(ninguém)"} end
            return out
        end
        local dd = ag:Dropdown({Title = T("Jogador para Loop TP", "Player for Loop TP"), Values = names(),
            Callback = function(v) sel = v end})
        ag:Button({Title = T("Atualizar lista", "Refresh list"), Icon = "refresh-cw", Callback = function()
            pcall(function() dd:Refresh(names()) end)
        end})
        local front = false
        ag:Toggle({Title = T("Loop TP pela frente (padrão: atrás)", "Loop TP in front (default: behind)"), Value = false,
            Callback = function(v) front = v end})
        local ltp = ag:Toggle({Title = "Loop TP", Value = false, Desc = T("Fica colado no jogador escolhido", "Stays glued to the chosen player"),
            Callback = function(v)
                CFG.LoopTP = v
                if v and not sel then K.notify("Loop TP", T("Escolha um jogador.", "Pick a player."), 3) end
                pw.loopTP(sel, front and "front" or "behind", v and sel ~= nil)
            end})
        uiToggles.LoopTP = ltp
    end
    if true then
        local ks = PowerTab:Section({Title = "VIP+", Opened = true})
        plainToggle(ks, "Kill Steal", "KillSteal", function(v) pw.setKillSteal(v) end,
            T("Vai terminar jogadores com pouca vida, em qualquer lugar do mapa", "Goes to finish low-HP players anywhere on the map"), "skull")
        addSlider(ks, T("Vida máxima do alvo (%)", "Max target HP (%)"), "KillStealPct", 0.05, 0.6, 0.01)
    end

    local ut = PowerTab:Section({Title = T("Utilidades", "Utilities"), Opened = true})
    plainToggle(ut, "Air Walk", "AirWalk", function(v) pw.setAirWalk(v) end,
        T("Plataforma invisível sob seus pés (local)", "Invisible platform under your feet (local)"), "cloud")
    ut:Button({Title = T("Air Walk: subir", "Air Walk: up"), Icon = "arrow-up", Callback = function() pw.airWalkShift(4) end})
    ut:Button({Title = T("Air Walk: descer", "Air Walk: down"), Icon = "arrow-down", Callback = function() pw.airWalkShift(-4) end})
    plainToggle(ut, T("Gravidade lunar", "Moon gravity"), "MoonGravity", function(v) pw.setMoonGravity(v) end,
        T("Reduz a gravidade (local)", "Lowers gravity (local)"), "moon")
    addSlider(ut, T("Valor da gravidade", "Gravity value"), "GravityValue", 20, 190, 1, function()
        if CFG.MoonGravity then pw.setMoonGravity(true) end
    end)
    plainToggle(ut, T("Painel de botões (celular)", "Button pad (mobile)"), "Pad", function(v) pw.setPad(v) end,
        T("Painel arrastável com M1, Block, Dash, golpes, ult e suas techs gravadas", "Draggable pad with M1, Block, Dash, skills, ult and your recorded techs"), "layout-grid")

    local more = PowerTab:Section({Title = T("Mais ferramentas", "More tools"), Opened = false})
    do
        local msel
        local function pnames()
            local out = {}
            for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then table.insert(out, p.Name) end end
            table.sort(out)
            if #out == 0 then out = {"(ninguém)"} end
            return out
        end
        local pd = more:Dropdown({Title = T("Jogador", "Player"), Values = pnames(), Callback = function(v) msel = v end})
        more:Button({Title = T("Atualizar lista", "Refresh list"), Icon = "refresh-cw", Callback = function()
            pcall(function() pd:Refresh(pnames()) end)
        end})
        more:Button({Title = T("Assistir jogador", "Spectate player"), Icon = "eye", Callback = function() pw.spectate(msel) end})
        more:Button({Title = T("Parar de assistir", "Stop spectating"), Icon = "eye-off", Callback = function() pw.spectate(nil) end})
        plainToggle(more, T("Seguir jogador (andando)", "Follow player (walking)"), "Follow", function(v)
            if v and not msel then K.notify("Seguir", T("Escolha um jogador.", "Pick a player."), 3) end
            pw.follow(msel, v and msel ~= nil)
        end, nil, "footprints")
        plainToggle(more, T("HUD de kills/mortes", "Kills/deaths HUD"), "StatsHUD", function(v) pw.setStatsHUD(v) end,
            T("Conta mortes de inimigos perto de você e suas mortes", "Counts enemy deaths near you and your own deaths"), "chart-column")
        more:Button({Title = "Server Hop", Icon = "shuffle", Callback = function() pw.serverHop() end})
        more:Button({Title = "Rejoin", Icon = "refresh-cw", Callback = function() pw.rejoin() end})
    end

    local wl = PowerTab:Section({Title = "Whitelist", Opened = false})
    wl:Paragraph({
        Title = T("Amigos protegidos", "Protected friends"),
        Desc = T("Quem estiver na lista nunca é alvo de nenhum recurso de combate do hub (auto farm, kill, magnet...). Separe nomes por vírgula.",
            "Anyone on the list is never targeted by any combat feature of the hub (auto farm, kill, magnet...). Separate names with commas."),
    })
    wl:Input({Title = T("Nomes", "Names"), Value = CFG.WhitelistCsv or "", Placeholder = "amigo1, amigo2",
        Callback = function(v) CFG.WhitelistCsv = tostring(v or "") end})
    plainToggle(wl, T("Proteger meus amigos do Roblox", "Protect my Roblox friends"), "WhitelistFriends", function() end, nil, "users", CFG.WhitelistFriends)
end

-- ===================== Proteção (shield.lua) =====================

local ShieldTab = Window:Tab({Title = T("Proteção", "Shield"), Icon = "shield"})
do
    local sh = mods.shield
    local s1 = ShieldTab:Section({Title = T("Proteções do cliente", "Client protections"), Opened = true})
    s1:Paragraph({
        Title = T("Importante", "Important"),
        Desc = T("Essas proteções reduzem o que o jogo consegue ver ou fazer com você, mas não são garantia contra detecção.",
            "These protections reduce what the game can see or do to you, but they are not a guarantee against detection."),
    })
    plainToggle(s1, "Anti-Kick", "AntiKick", function(v) sh.setAntiKick(v) end,
        T("Bloqueia o kick vindo do jogo (precisa de hookmetamethod)", "Blocks game-side kicks (needs hookmetamethod)"), "shield-off", CFG.AntiKick)
    plainToggle(s1, T("Nomes aleatórios nas janelas", "Random window names"), "RandomNames", function(v) sh.setRandomNames(v) end,
        T("Troca os nomes das janelas do hub por texto aleatório", "Replaces hub window names with random text"), "shuffle", CFG.RandomNames)
    local s2 = ShieldTab:Section({Title = "Staff", Opened = true})
    plainToggle(s2, T("Alerta de staff", "Staff alert"), "StaffAlert", function(v) sh.setStaffAlert(v) end,
        T("Avisa quando entra alguém com rank alto no grupo do jogo ou com nome da sua lista", "Warns when someone with a high group rank or a name on your list joins"), "bell")
    plainToggle(s2, T("Trocar de servidor ao detectar staff", "Server hop on staff"), "StaffLeave", function() end, nil, "log-out", CFG.StaffLeave)
    s2:Input({Title = T("Nomes de staff conhecidos", "Known staff names"), Value = CFG.StaffNames or "", Placeholder = "nome1, nome2",
        Callback = function(v) CFG.StaffNames = tostring(v or "") end})
    addSlider(s2, T("Rank mínimo no grupo", "Minimum group rank"), "StaffRank", 2, 255, 1)
    local s3 = ShieldTab:Section({Title = T("Extras", "Extras"), Opened = true})
    plainToggle(s3, T("Som de kill", "Kill sound"), "KillSound", function(v) sh.setKillSound(v) end,
        T("Toca um som quando um inimigo morre perto de você", "Plays a sound when an enemy dies near you"), "volume-2")
end

-- ===================== Movesets =====================

local MoveSetTab = mkTab("MoveSets", {Title = "Movesets", Icon = "wand-sparkles"})
if true then
    local ms = mods.movesets
    local sec = MoveSetTab:Section({Title = "Movesets (visual) + barra de ult", Opened = true})
    sec:Paragraph({
        Title = T("Como funciona", "How it works"),
        Desc = T("Abre botões na tela com 2 habilidades e uma ULT que carrega com o tempo e com seus ataques. Os efeitos são visuais (sem dano). Quem usa o hub e liga Ver VFX de outros vê seus efeitos. Teclas no PC: Z, X e V.",
            "Shows on-screen buttons with 2 skills and an ULT that charges over time and with your attacks. Effects are visual (no damage). Hub users with Show others' VFX enabled see your effects. PC keys: Z, X and V."),
    })
    local names, byLabel = {}, {}
    for _, id in ipairs(ms.ORDER) do
        table.insert(names, ms.SETS[id].label)
        byLabel[ms.SETS[id].label] = id
    end
    sec:Dropdown({Title = "Moveset", Values = names, Value = ms.SETS.sukuna.label,
        Callback = function(v) ms.setMoveset(byLabel[v]) end})
    plainToggle(sec, T("Mostrar botões e barra de ult", "Show buttons and ult bar"), "Movesets", function(v) ms.show(v) end, nil, "wand-sparkles")
    addSlider(sec, T("Carga da ult por segundo", "Ult charge per second"), "UltChargeRate", 0, 15, 0.5)
    addSlider(sec, T("Carga por ataque seu", "Charge per attack of yours"), "UltChargePerHit", 0, 20, 1)
    sec:Button({Title = T("Encher a ult agora", "Fill ult now"), Icon = "zap", Callback = function() ms.addCharge(100) end})
else
    lockedSection(MoveSetTab, "Movesets", "PREMIUM+")
end


-- ===================== Arena (hitbox, Hit Farm, anti-lag, punidores, trajetória) =====================
local ArenaTab = mkTab("Arena", {Title = T("Hitbox e Farm", "Hitbox & Farm"), Icon = "crosshair"})
if mods.arena then
    local ar = mods.arena
    local groups, order = {}, {}
    for _, f in ipairs(ar.FEATURES) do
        local g = f[1]
        if not (g == "Trajetória" and not (K.getUIClass() == "ADMIN" or K.getUIClass() == "EXECUTOR")) then
            if not groups[g] then groups[g] = {} table.insert(order, g) end
            table.insert(groups[g], f)
        end
    end
    local fs = ArenaTab:Section({Title = "Hit Farm (Suiryu / qualquer personagem)", Opened = true})
    fs:Paragraph({
        Title = T("Como funciona", "How it works"),
        Desc = T("Teleporta você para uma plataforma bem alta, dá a hitbox gigante em todo mundo e fica dando M1/skills; tenta a ult de tempos em tempos (o servidor ignora se não estiver pronta). Mostra tempo, mortes vistas e permite trocar de servidor. A hitbox máxima do Roblox é 2048 studs, então o alcance é de uns 1000 studs; se o servidor usa streaming, quem está longe nem existe no seu cliente. Não testado no jogo.",
            "Teleports you to a high platform, gives everyone a giant hitbox and spams M1/skills; tries the ult every few seconds (server ignores it if not ready). Shows time, deaths seen and lets you hop servers. Roblox max part size is 2048 studs so reach is about 1000 studs; with streaming enabled far players do not exist on your client. Untested in-game."),
    })
    fs:Input({Title = T("Nome da ferramenta da ult (opcional)", "Ult tool name (optional)"), Placeholder = "ex.: nome exato do golpe", Callback = function(v) CFG.A_FarmUltName = tostring(v or "") end})
    plainToggle(fs, T("Trocar de servidor automaticamente", "Auto server hop"), "A_FarmHop", function() end, T("Troca após o tempo definido ou se tiver poucos inimigos e retoma o farm sozinho.", "Hops after the set time or when few enemies and resumes the farm."), nil, CFG.A_FarmHop)
    plainToggle(fs, T("Usar M1", "Use M1"), "A_FarmM1", function() end, nil, nil, CFG.A_FarmM1)
    plainToggle(fs, T("Usar skills 1-4", "Use skills 1-4"), "A_FarmSkills", function() end, nil, nil, CFG.A_FarmSkills)
    fs:Button({Title = T("Iniciar Hit Farm", "Start Hit Farm"), Icon = "play", Callback = function()
        pcall(function() Window:Close() end)
        ar.farmStart()
    end})
    fs:Button({Title = T("Parar Hit Farm", "Stop Hit Farm"), Icon = "square", Callback = function() ar.farmStop(true) end})
    for _, g in ipairs(order) do
        local sec = ArenaTab:Section({Title = g, Opened = true})
        for _, f in ipairs(groups[g]) do
            plainToggle(sec, T(f[3], f[4]), f[2], function(v) f[5](v) end, f[6], nil, CFG[f[2]])
        end
        if g == "Desempenho" then
            sec:Dropdown({Title = T("Nível do anti-lag", "Anti-lag level"), Values = {"1", "2", "3"}, Value = tostring(CFG.A_AntiLagLevel or 2),
                Callback = function(v)
                    CFG.A_AntiLagLevel = tonumber(v) or 2
                    if CFG.A_AntiLag then ar.setAntiLag(true) end
                end})
        end
    end
    local sl = ArenaTab:Section({Title = T("Ajustes", "Tuning"), Opened = false})
    for _, d in ipairs(ar.SLIDERS) do addSlider(sl, T(d[2], d[3]), d[1], d[4], d[5], d[6]) end
    sl:Input({Title = T("IDs extras de animação de ult inimiga (separe por vírgula)", "Extra enemy ult anim IDs (comma separated)"), Placeholder = "123456, 789012", Callback = function(v) CFG.A_UltIds = tostring(v or "") end})
    if K.getUIClass() == "ADMIN" or K.getUIClass() == "EXECUTOR" then
        sl:Button({Title = T("Limpar linhas de trajetória", "Clear trajectory lines"), Icon = "eraser", Callback = ar.clearPaths})
        plainToggle(sl, T("Rastro sempre (não só durante techs)", "Always trail (not only during techs)"), "A_TrailAlways", function() end, nil, nil, CFG.A_TrailAlways)
    end
    task.defer(function() pcall(ar.reapply) end)
end

-- ===================== Motor de movesets próprio =====================
if MoveSetTab ~= NULL and mods.swapset then
    local sw = mods.swapset
    local ss = MoveSetTab:Section({Title = T("Meu moveset (troca de animações)", "My moveset (animation swap)"), Opened = false})
    ss:Paragraph({
        Title = T("Como funciona", "How it works"),
        Desc = T("Você cria regras: quando SEU personagem tocar a animação-gatilho, o motor para ela e toca outra no lugar (a partir do tempo e velocidade que escolher), com efeitos locais opcionais: partículas nos braços, texto, som e empurrão. É só visual para você: dano e cooldown continuam os do golpe original. Use o 'Modo aprender' para descobrir o ID da animação de cada golpe e cole em Gatilho. O ID da animação nova precisa ser de uma animação pública que o jogo consiga carregar.",
            "Create rules: when YOUR character plays the trigger animation, the engine stops it and plays another in its place (from the time and speed you pick), with optional local effects: arm particles, text, sound and push. It is visual for you only: damage and cooldown stay those of the original move. Use Learn mode to find each move's animation ID and paste it in Trigger. The new animation ID must be a public animation the game can load."),
    })
    for _, f in ipairs(sw.FEATURES) do
        plainToggle(ss, T(f[2], f[3]), f[1], function(v) f[4](v) end, f[5], nil, CFG[f[1]])
    end
    local form = {name = "minha regra", trigger = "", replace = "", start = 0, speed = 1, dur = 0, text = "", color = "nenhum", sound = "", push = 0, pushDur = 0.5, hold = 0, killOthers = true}
    local inputs = {}
    local function num(k) return function(v) form[k] = tonumber(v) or 0 end end
    local function field(key, title, ph, numeric)
        inputs[key] = ss:Input({Title = title, Placeholder = ph, Callback = numeric and num(key) or function(v) form[key] = tostring(v or "") end})
    end
    field("name", T("Nome da regra", "Rule name"), "minha regra")
    field("trigger", T("Gatilho: ID da animação original", "Trigger: original animation ID"), "10469643643")
    field("replace", T("ID da animação nova (opcional)", "New animation ID (optional)"), "13294471966")
    field("start", T("Começar em (segundos)", "Start at (seconds)"), "0", true)
    field("speed", T("Velocidade", "Speed"), "1", true)
    field("dur", T("Parar após (s, 0 = até o fim)", "Stop after (s, 0 = natural end)"), "0", true)
    field("text", T("Texto sobre a cabeça (opcional)", "Overhead text (optional)"), "")
    field("sound", T("ID de som (opcional)", "Sound ID (optional)"), "")
    field("push", T("Empurrão para frente (studs)", "Forward push (studs)"), "0", true)
    field("pushDur", T("Duração do empurrão (s)", "Push duration (s)"), "0.5", true)
    field("hold", T("Ficar parado (s)", "Stand still (s)"), "0", true)
    ss:Dropdown({Title = T("Cor das partículas", "Particle color"), Values = sw.COLOR_NAMES, Value = "nenhum", Callback = function(v) form.color = v end})
    plainToggle(ss, T("Parar as outras animações de ação", "Stop other action animations"), nil, function(v) form.killOthers = v end, nil, nil, true)
    ss:Button({Title = T("Usar último ID visto como gatilho", "Use last seen ID as trigger"), Icon = "target", Callback = function()
        local id = sw.lastLearned()
        if not id then K.notify("Moveset", T("Ligue o modo aprender e dê um golpe.", "Enable learn mode and attack."), 4) return end
        form.trigger = id
        pcall(function() inputs.trigger:Set(id) end)
        K.notify("Moveset", T("Gatilho: ", "Trigger: ") .. id, 3)
    end})
    local presetNames = {}
    for n in pairs(sw.PRESETS) do presetNames[#presetNames + 1] = n end
    table.sort(presetNames)
    ss:Dropdown({Title = T("Carregar modelo no formulário", "Load template into form"), Values = presetNames, Callback = function(v)
        local pr = sw.PRESETS[v]
        if not pr then return end
        for k, val in pairs(pr) do form[k] = val end
        for k, box in pairs(inputs) do pcall(function() box:Set(tostring(form[k] or "")) end) end
        K.notify("Moveset", T("Modelo carregado (confira antes de salvar).", "Template loaded (review before saving)."), 4)
    end})
    ss:Button({Title = T("Salvar regra", "Save rule"), Icon = "save", Callback = function()
        local ok, err = sw.addRule(form)
        K.notify("Moveset", ok and T("Regra salva.", "Rule saved.") or tostring(err), 4)
    end})
    ss:Button({Title = T("Listar regras", "List rules"), Icon = "list", Callback = function()
        local l = sw.listNames()
        K.notify("Regras", #l > 0 and table.concat(l, ", ") or T("Nenhuma.", "None."), 6)
    end})
    ss:Button({Title = T("Apagar regra (nome acima)", "Delete rule (name above)"), Icon = "trash-2", Callback = function()
        K.notify("Moveset", sw.removeRule(form.name) and T("Apagada.", "Deleted.") or T("Não achei essa regra.", "Rule not found."), 3)
    end})
    local nm = sw.getNames()
    local hn = MoveSetTab:Section({Title = T("Nomes na hotbar (1-4)", "Hotbar names (1-4)"), Opened = false})
    local newNames = {nm[1] or "", nm[2] or "", nm[3] or "", nm[4] or ""}
    for i = 1, 4 do
        hn:Input({Title = T("Nome do slot ", "Slot name ") .. i, Placeholder = newNames[i] ~= "" and newNames[i] or "", Callback = function(v) newNames[i] = tostring(v or "") end})
    end
    hn:Button({Title = T("Aplicar nomes", "Apply names"), Icon = "check", Callback = function() sw.setNames(newNames) end})
    task.defer(function() pcall(sw.reapply) end)
end

-- ===================== Troll =====================

local TrollTab = mkTab("Troll", {Title = "Troll", Icon = "skull"})
if K.canUseUI("PREMIUM") then
    local tr = mods.troll
    local selected
    local TS = TrollTab:Section({Title = "Alvo (PREMIUM+)", Opened = true})
    local function trollNames()
        local out = {}
        for _, p in ipairs(tr.getTrollablePlayers()) do table.insert(out, p.Name) end
        table.sort(out)
        if #out == 0 then out = {"(nenhum alvo permitido)"} end
        return out
    end
    local lastKey = ""
    local dropdown = TS:Dropdown({
        Title = "Jogador", Values = trollNames(),
        Callback = function(v) selected = Players:FindFirstChild(v) end,
    })
    local function refreshTargets(force)
        local names = trollNames()
        local key = table.concat(names, "|")
        if key == lastKey and not force then return end
        lastKey = key
        pcall(function() dropdown:Refresh(names) end)
        if selected and not table.find(names, selected.Name) then selected = nil end
    end
    lastKey = table.concat(trollNames(), "|")
    TS:Button({Title = "Atualizar lista", Icon = "refresh-cw", Callback = function() refreshTargets(true) end})
    Players.PlayerAdded:Connect(function() task.delay(1, refreshTargets) end)
    Players.PlayerRemoving:Connect(function() task.delay(0.3, refreshTargets) end)
    task.spawn(function()
        while Window and task.wait(5) do refreshTargets() end
    end)
    TS:Paragraph({
        Title = "Quem aparece aqui",
        Desc = "Só jogadores de classe estritamente menor que a sua (detectada por mensagem; sem detecção = FREE).",
    })

    local act = TrollTab:Section({Title = "Ações", Opened = true})
    local function need(fn)
        return function()
            if not selected then K.notify("Troll", "Selecione um alvo.", 3) return end
            fn(selected)
        end
    end
    act:Button({Title = "Fling", Icon = "tornado", Callback = need(tr.flingPlayer)})
    act:Button({Title = "Lançar para cima", Icon = "rocket", Callback = need(tr.flingUp)})
    plainToggle(act, "Loop fling", nil, function(v)
        if not selected then K.notify("Troll", "Selecione um alvo.", 3) return end
        tr.loopFling(selected, v)
    end, "Repete o fling até o alvo morrer ou sair", "repeat")
    act:Button({Title = "Fling em todos os permitidos", Icon = "wind", Callback = function() tr.flingAll() end})
    plainToggle(act, "Orbitar o alvo", nil, function(v)
        if not selected then K.notify("Troll", "Selecione um alvo.", 3) return end
        tr.orbitPlayer(selected, v)
    end, nil, "rotate-cw")
    plainToggle(act, "Sentar na cabeça", nil, function(v)
        if not selected then K.notify("Troll", "Selecione um alvo.", 3) return end
        tr.sitOnHead(selected, v)
    end, nil, "arrow-up")
    act:Button({Title = "Observar o alvo", Icon = "eye", Callback = need(function(p)
        if not mods.movement.spectate(p) then K.notify("Troll", "Alvo sem personagem.", 3) end
    end)})
    act:Button({Title = "Parar de observar", Icon = "undo", Callback = function() mods.movement.stopSpectate() end})
    act:Button({Title = "Teleportar até o alvo", Icon = "map-pin", Callback = need(mods.movement.tpToPlayer)})
    act:Button({Title = "Parar tudo (troll)", Icon = "circle-stop", Callback = function() tr.stopAll() end})
else
    lockedSection(TrollTab, "Troll", "PREMIUM+")
end

pcall(function() Window:Divider() end)

-- ===================== Movimento =====================

local MoveTab = Window:Tab({Title = T("Movimento", "Movement"), Icon = "wind"})
do
    local mv = mods.movement
    local sec = MoveTab:Section({Title = "Movimento", Opened = true})
    plainToggle(sec, "Speed", "SpeedOn", function() mv.applySpeed() end, nil, "zap")
    addSlider(sec, "Velocidade", "Speed", 16, 200, 1)
    plainToggle(sec, "Speed por CFrame (não reseta)", "SpeedCFrame", function() if CFG.SpeedOn then mv.applySpeed() end end,
        "O jogo reseta o WalkSpeed; este modo soma deslocamento por frame. Desligue para usar WalkSpeed direto.", nil, CFG.SpeedCFrame)
    plainToggle(sec, "Jump Power", "JumpOn", function() mv.applyJumpPower() end)
    addSlider(sec, "Força do pulo", "JumpPower", 50, 300, 1, function() if CFG.JumpOn then mv.applyJumpPower() end end)
    plainToggle(sec, "Fly", "Fly", function(v) if v then mv.startFly() else mv.stopFly() end end, nil, "wind")
    addSlider(sec, "Velocidade do fly", "FlySpeed", 10, 300, 1)
    plainToggle(sec, "Noclip", "Noclip", function(v) mv.toggleNoclip(v) end)
    plainToggle(sec, "Pulo infinito", "InfJump", function(v) mv.toggleInfJump(v) end)
    plainToggle(sec, "No Slow (experimental)", "NoSlow", function(v) mv.toggleNoSlow(v) end,
        "Impede o jogo de reduzir sua velocidade de andar")

    local prot = MoveTab:Section({Title = "Proteção", Opened = false})
    plainToggle(prot, "Anti-AFK", "AntiAFK", function(v) mv.toggleAntiAFK(v) end, nil, "shield")
    plainToggle(prot, "Anti Fling (limites não calibrados)", "AntiFling", function(v) mv.toggleAntiFling(v) end)
    plainToggle(prot, "AFK safe zone", "AFKSafeZone", function(v) mv.toggleAFKSafeZone(v) end,
        "Leva você a uma plataforma no alto e volta ao desligar")

    local fx = MoveTab:Section({Title = "Extras (FREE)", Opened = true})
    plainToggle(fx, "Anti-Void (volta ao último chão seguro)", "AntiVoid", function(v) mv.toggleAntiVoid(v) end, nil, "shield")
    plainToggle(fx, "Girar (spin)", "Spin", function(v) mv.toggleSpin(v) end, nil, "rotate-cw")
    addSlider(fx, "Velocidade do giro", "SpinSpeed", 1, 40, 1)
    plainToggle(fx, "Zoom da câmera ilimitado", "MaxZoom", function(v) mv.toggleMaxZoom(v) end)

    local tp = MoveTab:Section({Title = "Teleporte", Opened = false})
    tp:Button({Title = "TP para onde a câmera mira", Icon = "map-pin", Callback = function()
        if not mv.tpToAim() then K.notify("TP", "Nada na mira.", 3) end
    end})
    plainToggle(tp, "Click TP (Ctrl + clique, só PC)", "ClickTP", function(v) mv.toggleClickTP(v) end)
    local wpName = "ponto1"
    tp:Input({Title = "Nome do waypoint", Value = wpName, Callback = function(v) wpName = v end})
    tp:Button({Title = "Salvar waypoint aqui", Icon = "check", Callback = function()
        if K.saveWaypoint(wpName) then K.notify("Waypoint", "Salvo: " .. wpName, 3) end
    end})
    tp:Button({Title = "Ir ao waypoint", Callback = function()
        if not K.teleportWaypoint(wpName) then K.notify("Waypoint", "Não existe: " .. wpName, 3) end
    end})
    tp:Button({Title = "Apagar waypoint", Icon = "trash-2", Callback = function() K.deleteWaypoint(wpName) end})

    local srv = MoveTab:Section({Title = "Servidor", Opened = false})
    srv:Button({Title = "Rejoin (mesmo servidor)", Icon = "refresh-cw", Callback = function() mv.rejoin() end})
    srv:Button({Title = "Server hop: mais cheio", Icon = "users", Callback = function() mv.serverHop("cheio") end})
    srv:Button({Title = "Server hop: mais vazio", Icon = "server", Callback = function() mv.serverHop("vazio") end})
end

-- ===================== Visual =====================

local VisTab = mkTab("Vis", {Title = "Visual", Icon = "eye"})
do
    local mv, cb = mods.movement, mods.combat
    local es = VisTab:Section({Title = "ESP", Opened = true})
    addToggle(es, "ESP (nome, vida, distância)", "ESP", cb, "ESP", "Fica vermelho forte quando o inimigo ataca", "eye")
    addSlider(es, "Alcance do ESP", "ESPRange", 50, 2000, 10)

    local cs = VisTab:Section({Title = "Câmera e luz", Opened = true})
    plainToggle(cs, "Campo de visão (FOV)", "FOVOn", function(v) mv.toggleFOV(v) end)
    addSlider(cs, "Valor do FOV", "FOV", 30, 120, 1)
    plainToggle(cs, "Fullbright", "Fullbright", function(v) mv.toggleFullbright(v) end)
    plainToggle(cs, "FPS boost", "FPSBoost", function(v) mv.toggleFPSBoost(v) end, "Reduz qualidade e partículas")
    plainToggle(cs, "Antilag", "Antilag", function(v) mv.toggleAntilag(v) end)

    local wx = VisTab:Section({Title = "Mundo (FREE)", Opened = true})
    plainToggle(wx, "Raio-X (paredes transparentes)", "Xray", function(v) mv.toggleXray(v) end, nil, "scan-eye")
    plainToggle(wx, "Sem neblina", "NoFog", function(v) mv.toggleNoFog(v) end)
    plainToggle(wx, "Sem efeitos (blur, bloom, cor)", "NoEffects", function(v) mv.toggleNoEffects(v) end)
    plainToggle(wx, "Controlar a hora do dia", "ClockOn", function(v) mv.toggleClock(v) end, nil, "star")
    addSlider(wx, "Hora (0-24)", "ClockTime", 0, 24, 0.5)

    local th = VisTab:Section({Title = "Aparência do hub", Opened = true})
    th:Dropdown({
        Title = "Tema", Values = {"Kovak", "Dark", "Rose", "Indigo", "Sky", "Violet", "Amber", "Plant"},
        Value = "Kovak",
        Callback = function(v) pcall(function() WindUI:SetTheme(v) end) end,
    })
    plainToggle(th, "Janela transparente", nil, function(v)
        pcall(function() Window:ToggleTransparency(v) end)
    end, nil, "palette", true)
end

-- ===================== Executor =====================

local ExecTab = mkTab("Exec", {Title = "Executor", Icon = "crown"})
if K.canUseUI("EXECUTOR") then
    local ex = mods.executor
    local es = ExecTab:Section({Title = "Executor", Opened = true})
    plainToggle(es, "Animações próprias", nil, function(v)
        if v then ex.startExecutorAnims() else ex.stopExecutorAnims() end
    end, nil, "wind")
    es:Input({Title = "Walk ID", Value = CFG.WalkId, Callback = function(v) ex.setWalkId(v) end})
    es:Input({Title = "Fly ID", Value = CFG.FlyId, Callback = function(v) ex.setFlyId(v) end})
    es:Input({Title = "Idle ID", Value = CFG.IdleId, Callback = function(v) ex.setIdleId(v) end})
    local auraNames, auraIds = {}, {}
    for _, a in ipairs(ex.AURAS) do
        table.insert(auraNames, a.label)
        auraIds[a.label] = a.id
    end
    es:Dropdown({
        Title = "Estilo da aura", Values = auraNames, Value = ex.AURAS[1].label,
        Callback = function(v) ex.setAuraStyle(auraIds[v]) end,
    })
    plainToggle(es, "Aura (outros com o hub também veem)", nil, function(v) ex.createAura(v) end,
        "Partículas, anéis, rochas, raios e ondas de choque que vazam para fora do corpo", "sparkles")
    local sx = ExecTab:Section({Title = "Surreal", Opened = true})
    plainToggle(sx, "Modo Deus (fly + speed + aura + clones)", nil, function(v) ex.godMode(v) end, nil, "crown")
    plainToggle(sx, "Clones de sombra", "Clones", function(v) ex.startClones(v) end, "Rastro de imagens ao correr", "ghost")
    plainToggle(sx, "Chuva de meteoros (visual)", "Meteors", function(v) ex.startMeteors(v) end, "Só você vê", "flame")
    plainToggle(sx, "Corpo arco-íris (visual)", "Rainbow", function(v) ex.startRainbow(v) end, "Só você vê", "palette")
    plainToggle(es, "Trail", nil, function(v) ex.createTrail(v) end)
    plainToggle(es, "Invisibilidade (só no seu cliente)", nil, function(v) ex.startRealInvis(v) end, "Esconde seu corpo na SUA tela. O Roblox não deixa o cliente se esconder dos outros jogadores.", "eye-off")
    es:Button({Title = "ESP permanente", Icon = "eye", Callback = function() ex.enablePermanentInstinct() end})
    plainToggle(es, "Cortes Sukuna nos M1", "SukunaM1", function(v)
        if v then mods.sukuna.startBroadcast() else mods.sukuna.stopBroadcast() end
    end, "Quem tem o hub vê os cortes no seu personagem", "flame", CFG.SukunaM1)
    plainToggle(es, "Ver VFX de outros", "SukunaVFX", function() end, nil, nil, CFG.SukunaVFX)
else
    lockedSection(ExecTab, "Executor", "EXECUTOR")
end

pcall(function() Window:Divider() end)

-- ===================== Calibração =====================

local CalTab = Window:Tab({Title = T("Calibração", "Calibration"), Icon = "sliders-horizontal"})
do
    local intro = CalTab:Section({Title = "Ensine o hub a jogar no seu celular", Opened = true})
    intro:Paragraph({
        Title = "Como funciona",
        Desc = "Toque em Gravar e faça a ação no jogo dentro do tempo. O hub guarda exatamente o que o jogo envia ao servidor e reproduz depois. Isso faz Block, Counter, Dash, M1 e Techs funcionarem no celular, sem teclado.",
    })
    if not K.CAN_RECORD then
        intro:Paragraph({
            Title = "⚠ Executor sem suporte",
            Desc = "Seu executor não expõe hookmetamethod/getnamecallmethod, então não consigo gravar. As funções só usarão teclado (PC).",
        })
    end

    local rs = CalTab:Section({Title = "Comandos", Opened = true})
    local slotButtons = {}
    local function slotDesc(def)
        local s = K.Slots[def.id]
        local state = K.hasSlot(def.id) and ("✅ gravado (" .. #s.calls .. ")") or "❌ não gravado"
        return state .. " • " .. def.hint
    end
    for _, def in ipairs(K.SLOT_DEFS) do
        slotButtons[def.id] = rs:Button({
            Title = "Gravar: " .. def.label, Desc = slotDesc(def), Icon = "video",
            Callback = function() K.recordSlot(def.id) end,
        })
    end
    local function onSlotChanged(id)
        for _, def in ipairs(K.SLOT_DEFS) do
            if def.id == id and slotButtons[id] then setDesc(slotButtons[id], slotDesc(def)) end
        end
    end
    K.on("SLOT_CHANGED", onSlotChanged)
    table.insert(slotHandlers, onSlotChanged)

    local an = CalTab:Section({Title = "Animações de ataque", Opened = false})
    local animPara = an:Paragraph({
        Title = "Aprendidas",
        Desc = K.countSet(K.ATTACK_ANIMS) .. " de ataque • " .. K.countSet(K.UPPERCUT_ANIMS) .. " de uppercut",
    })
    local function onAnims()
        setDesc(animPara, K.countSet(K.ATTACK_ANIMS) .. " de ataque • " .. K.countSet(K.UPPERCUT_ANIMS) .. " de uppercut")
    end
    K.on("ANIMS_CHANGED", onAnims)
    table.insert(animHandlers, onAnims)
    an:Paragraph({
        Title = "Para que serve",
        Desc = "O hub passa a reconhecer esses ataques nos inimigos (mesmo personagem = mesmas animações). Faça SÓ os ataques durante a janela, sem andar ou dar dash.",
    })
    an:Button({Title = "Aprender meus ataques (8s)", Icon = "brain", Callback = function() K.learnAnimations("attack", 8) end})
    an:Button({Title = "Aprender meu uppercut (5s)", Icon = "arrow-up", Callback = function() K.learnAnimations("uppercut", 5) end})
    an:Button({Title = "Esquecer ataques aprendidos", Icon = "trash-2", Callback = function() K.clearLearned("attack") end})
    an:Button({Title = "Esquecer uppercut aprendido", Icon = "trash-2", Callback = function() K.clearLearned("uppercut") end})

    local dg = CalTab:Section({Title = "Diagnóstico", Opened = false})
    dg:Button({Title = "Relatório no console", Icon = "list-checks", Callback = function() K.reportUnset() end})
    dg:Button({Title = "Salvar calibração", Icon = "save", Callback = function()
        K.notify("Kovak", K.saveConfig() and "Salvo." or "Falha ao salvar (writefile).", 3)
    end})
    dg:Button({Title = "Apagar TODA a calibração", Icon = "trash-2", Callback = function()
        confirm("Apagar calibração", "Remove comandos gravados, techs, animações e a lixeira registrada.", function()
            for id in pairs(K.Slots) do K.Slots[id] = nil end
            for id in pairs(K.ATTACK_ANIMS) do K.ATTACK_ANIMS[id] = nil end
            for id in pairs(K.UPPERCUT_ANIMS) do K.UPPERCUT_ANIMS[id] = nil end
            K.TRASH.name = nil
            K.saveConfig()
            K.fire("SLOT_CHANGED", "*")
            K.fire("ANIMS_CHANGED", "attack")
            K.notify("Kovak", "Calibração apagada.", 4)
            for _, def in ipairs(K.SLOT_DEFS) do onSlotChanged(def.id) end
        end)
    end})
end

-- ===================== Conta =====================

local reloadUI
-- ===================== Ultra =====================

local UltraTab = (MODE == "ultra") and Window:Tab({Title = "Ultra", Icon = "rocket"}) or NULL
if MODE == "ultra" and mods.ultra then
    local ul = mods.ultra
    local groups, order = {}, {}
    for _, f in ipairs(ul.FEATURES) do
        if not groups[f[1]] then groups[f[1]] = {} table.insert(order, f[1]) end
        table.insert(groups[f[1]], f)
    end
    for _, g in ipairs(order) do
        local sec = UltraTab:Section({Title = g, Opened = true})
        for _, f in ipairs(groups[g]) do
            plainToggle(sec, T(f[3], f[4]), f[2], function(v) f[5](v) end, f[6], nil, CFG[f[2]])
        end
    end
    local sl = UltraTab:Section({Title = T("Ajustes", "Tuning"), Opened = true})
    for _, d in ipairs(ul.SLIDERS) do
        addSlider(sl, T(d[2], d[3]), d[1], d[4], d[5], d[6])
    end
    sl:Slider({Title = "FPS cap (0 = padrão)", Step = 5, Value = {Min = 0, Max = 240, Default = CFG.U_FPSCap or 0}, Callback = function(v) ul.setFPSCap(v) end})
    local tools = UltraTab:Section({Title = T("Ferramentas", "Tools"), Opened = true})
    tools:Input({Title = T("Alt farm: nome da conta principal", "Alt farm: main account name"), Placeholder = "Usuario", Callback = function(v) CFG.U_AltMain = tostring(v or "") end})
    tools:Input({Title = T("Alt farm: nomes das alts (vírgula)", "Alt farm: alt names (comma)"), Placeholder = "alt1, alt2", Callback = function(v) CFG.U_AltNames = tostring(v or "") end})
    tools:Button({Title = T("Copiar IDs de animação registrados", "Copy logged animation IDs"), Icon = "copy", Callback = ul.copyAnimLog})
    tools:Button({Title = T("Salvar local", "Save spot"), Icon = "map-pin", Callback = ul.saveSpot})
    tools:Button({Title = T("Voltar ao local salvo", "Go to saved spot"), Icon = "navigation", Callback = ul.goSpot})
    tools:Button({Title = T("Trocar para servidor vazio", "Hop to a small server"), Icon = "server", Callback = ul.hopSmall})
    local prof = ""
    tools:Input({Title = T("Nome do perfil", "Profile name"), Placeholder = "pvp1", Callback = function(v) prof = tostring(v or "") end})
    tools:Button({Title = T("Salvar perfil", "Save profile"), Icon = "save", Callback = function() ul.saveProfile(prof) end})
    tools:Button({Title = T("Carregar perfil", "Load profile"), Icon = "download", Callback = function() ul.loadProfile(prof) end})
    tools:Button({Title = T("Listar perfis", "List profiles"), Icon = "list", Callback = function()
        local l = ul.listProfiles()
        K.notify("Perfis", #l > 0 and table.concat(l, ", ") or T("Nenhum perfil.", "No profiles."), 6)
    end})
    task.defer(function() pcall(ul.reapply) end)
end

-- ===================== Perfil + Copy Avatar =====================
local ProfTab = Window:Tab({Title = T("Perfil", "Profile"), Icon = "user-round"})
do
    local PL = K.Services.Players
    local me = K.LP
    local ps = ProfTab:Section({Title = T("Seu perfil", "Your profile"), Opened = true})
    local head = ps:Paragraph({
        Title = me.DisplayName .. "  (@" .. me.Name .. ")",
        Desc = "...",
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. me.UserId .. "&w=150&h=150",
        ImageSize = 72,
    })
    local function executorName()
        local ok, n, v = pcall(function() return identifyexecutor() end)
        if ok and n then return tostring(n) .. (v and (" " .. tostring(v)) or "") end
        return T("desconhecido", "unknown")
    end
    local function killsText()
        local out = {}
        local ls = me:FindFirstChild("leaderstats")
        if ls then
            for _, v in ipairs(ls:GetChildren()) do
                if v:IsA("ValueBase") then out[#out + 1] = v.Name .. ": " .. tostring(v.Value) end
            end
        end
        return #out > 0 and table.concat(out, " · ") or T("sem leaderstats neste servidor", "no leaderstats here")
    end
    local function refresh()
        local ping = 0
        pcall(function() ping = math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()) end)
        local hum = K.getHum()
        local lines = {
            T("Classe: ", "Class: ") .. tostring(K.getUIClass()) .. " · " .. T("Modo: ", "Mode: ") .. string.upper(MODE or "normal"),
            T("Executor: ", "Executor: ") .. executorName() .. " · " .. (K.IS_MOBILE and T("Celular", "Mobile") or "PC"),
            "UserId: " .. me.UserId .. " · " .. T("Conta: ", "Account: ") .. me.AccountAge .. T(" dias", " days"),
            T("Stats do jogo: ", "Game stats: ") .. killsText(),
            T("Vida: ", "Health: ") .. (hum and (math.floor(hum.Health) .. "/" .. math.floor(hum.MaxHealth)) or "-"),
            T("Servidor: ", "Server: ") .. #PL:GetPlayers() .. " " .. T("jogadores", "players") .. " · Ping " .. ping .. "ms",
            "PlaceId: " .. game.PlaceId,
        }
        setDesc(head, table.concat(lines, "\n"))
    end
    refresh()
    ps:Button({Title = T("Atualizar informações", "Refresh info"), Icon = "refresh-cw", Callback = refresh})
    ps:Button({Title = T("Copiar meu UserId", "Copy my UserId"), Icon = "copy", Callback = function()
        K.copyText(tostring(me.UserId)) K.notify("Perfil", "UserId copiado.", 3)
    end})

    local av = ProfTab:Section({Title = T("Copiar avatar", "Copy avatar"), Opened = true})
    av:Paragraph({Title = T("Como funciona", "How it works"), Desc = T(
        "Aplica a aparência de outro jogador no SEU personagem (visual no seu cliente; pode resetar ao morrer). Escolha pela lista, pelo mais próximo ou pelo nome de qualquer conta do Roblox.",
        "Applies another player's look to YOUR character (client visual; may reset on respawn). Pick from the list, nearest, or any Roblox username.")})
    local function applyUserId(uid, label)
        local hum = K.getHum()
        if not hum then K.notify("Avatar", "Sem personagem.", 3) return end
        local ok, err = pcall(function()
            local d = PL:GetHumanoidDescriptionFromUserId(uid)
            hum:ApplyDescription(d)
        end)
        K.notify("Avatar", ok and (T("Copiado: ", "Copied: ") .. label) or (T("Falhou: ", "Failed: ") .. tostring(err)), 5)
    end
    local function plist()
        local l = {}
        for _, p in ipairs(PL:GetPlayers()) do if p ~= me then l[#l + 1] = p.Name end end
        table.sort(l)
        return l
    end
    local picked
    local dd = av:Dropdown({Title = T("Jogadores do servidor", "Server players"), Values = plist(), Callback = function(v) picked = v end})
    av:Button({Title = T("Atualizar lista", "Refresh list"), Icon = "refresh-cw", Callback = function()
        pcall(function() dd:Refresh(plist()) end)
    end})
    av:Button({Title = T("Copiar avatar do selecionado", "Copy selected avatar"), Icon = "copy", Callback = function()
        local p = picked and PL:FindFirstChild(picked)
        if p then applyUserId(p.UserId, p.Name) else K.notify("Avatar", T("Escolha um jogador.", "Pick a player."), 3) end
    end})
    av:Button({Title = T("Copiar do mais próximo", "Copy nearest"), Icon = "users", Callback = function()
        local e = K.closestEnemy(80)
        local p = e and e.player
        if p and p.UserId then applyUserId(p.UserId, p.Name) else K.notify("Avatar", T("Ninguém (jogador) por perto.", "No player nearby."), 3) end
    end})
    av:Input({Title = T("Pelo nome (qualquer conta Roblox)", "By username (any Roblox account)"), Placeholder = "Roblox", Callback = function(v)
        if not v or v == "" then return end
        local ok, uid = pcall(function() return PL:GetUserIdFromNameAsync(v) end)
        if ok and uid then applyUserId(uid, v) else K.notify("Avatar", T("Nome não encontrado.", "Name not found."), 4) end
    end})
    av:Button({Title = T("Voltar ao meu avatar", "Restore my avatar"), Icon = "undo-2", Callback = function() applyUserId(me.UserId, me.Name) end})
end

local AccTab = Window:Tab({Title = T("Conta", "Account"), Icon = "key-round"})
do
    local ms = AccTab:Section({Title = T("Modo do hub", "Hub mode"), Opened = true})
    ms:Paragraph({Title = T("Modo atual: ", "Current mode: ") .. string.upper(MODE),
        Desc = T("Lite = leve; Normal = padrão; Ultra = tudo + pacote extra. Trocar exige executar o loader de novo.", "Lite = light; Normal = default; Ultra = everything + extra pack. Switching needs re-running the loader.")})
    for _, m in ipairs({"lite", "normal", "ultra"}) do
        ms:Button({Title = T("Mudar para ", "Switch to ") .. string.upper(m), Icon = "refresh-cw", Callback = function()
            pcall(writefile, "KovakHUB_Mode.txt", m)
            K.notify("Modo", T("Salvo: ", "Saved: ") .. m .. T(". Execute o loader de novo.", ". Run the loader again."), 6)
        end})
    end
    local as = AccTab:Section({Title = "Sua classe", Opened = true})
    as:Paragraph({
        Title = tostring(K.KEY_CLASS),
        Desc = "Para subir de classe, cole uma nova key abaixo. Quem não tem key pode pedir no Discord.",
    })
    local pending = ""
    as:Input({Title = "Nova key", Placeholder = "cole aqui", Callback = function(v) pending = tostring(v or "") end})
    as:Button({Title = "Resgatar key", Icon = "check", Callback = function()
        local class = K.setKey(pending)
        if class then
            K.notify("Kovak", "Classe atual: " .. class .. ". Recarregando a interface...", 4)
            K.broadcastTier()
            if mods.sukuna and mods.sukuna.init then mods.sukuna.init() end
            task.delay(0.5, function() if reloadUI then reloadUI() end end)
        else
            K.notify("Kovak", "Key inválida.", 4)
        end
    end})
    as:Button({Title = "Idioma: Português", Icon = "globe", Callback = function()
        pcall(writefile, "KovakHUB_Lang.txt", "pt")
        K.notify("Kovak", "Idioma salvo. Reabra o hub para aplicar.", 4)
    end})
    as:Button({Title = "Language: English", Icon = "globe", Callback = function()
        pcall(writefile, "KovakHUB_Lang.txt", "en")
        K.notify("Kovak", "Language saved. Reopen the hub to apply.", 4)
    end})
    as:Button({Title = "Perguntar o idioma de novo na próxima vez", Icon = "refresh-cw", Callback = function()
        pcall(function() if isfile("KovakHUB_LangSkip.txt") then delfile("KovakHUB_LangSkip.txt") end end)
        K.notify("Kovak", "Vou perguntar o idioma na próxima execução.", 4)
    end})
    as:Button({Title = "Sair da conta (apagar key salva)", Icon = "log-out", Callback = function()
        confirm("Sair da conta", "A key salva será apagada. Na próxima execução o painel de key aparece de novo.", function()
            pcall(writefile, K.KEY_FILE, "")
            K.notify("Kovak", "Key apagada. Execute o hub de novo.", 5)
        end)
    end})
end

-- ===================== Discord =====================

local DiscordTab = Window:Tab({Title = "Discord", Icon = "message-circle"})
do
    local ds = DiscordTab:Section({Title = "Comunidade", Opened = true})
    ds:Paragraph({Title = "Entre no Discord", Desc = K.DISCORD_INVITE})
    ds:Button({Title = "Copiar convite", Icon = "copy", Callback = copyDiscord})
end

-- ===================== Preview (FREE) =====================

if K.getUIClass() == "FREE" then
    if MODE ~= "lite" then mods.preview.createPreviewTab(Window, WindUI) end
end

-- ===================== Class Preview (só EXECUTOR real) =====================

local function destroyUI()
    for _, h in ipairs(statusHandlers) do K.off("STATUS", h) end
    for _, h in ipairs(slotHandlers) do K.off("SLOT_CHANGED", h) end
    for _, h in ipairs(animHandlers) do K.off("ANIMS_CHANGED", h) end
    for _, h in ipairs(emoteHandlers) do K.off("EMOTES_CHANGED", h) end
    emoteHandlers = {}
    statusHandlers, slotHandlers, animHandlers = {}, {}, {}
    if hudConn then hudConn:Disconnect() hudConn = nil end
    pcall(function() Window:Destroy() end)
    pcall(function() hudGui:Destroy() end)
    K.WindUI = nil
    K.UI = nil
end

reloadUI = function()
    local src
    local ok = pcall(function() src = game:HttpGet(K.BASE_URL .. "ui.lua") end)
    if not ok or type(src) ~= "string" or #src == 0 then
        K.notify("Kovak", "Falha ao baixar ui.lua para recarregar.", 5)
        return
    end
    destroyUI()
    task.defer(function()
        local fn, err = loadstring(src, "=ui")
        if fn then
            local okRun, runErr = pcall(fn)
            if not okRun then K.log("reload ui: " .. tostring(runErr)) end
        else
            K.log("reload ui: " .. tostring(err))
        end
    end)
end
K.reloadUI = reloadUI
K.UI = {destroy = destroyUI}

mods.preview.onRedeem = function()
    pcall(function() Window:SelectTab(1) end)
    K.notify("Kovak", "Abra a aba Conta e cole sua key.", 5)
end

if K.KEY_CLASS == "EXECUTOR" then
    local PrevTab = Window:Tab({Title = "Class Preview", Icon = "palette"})
    local ps = PrevTab:Section({Title = "Simular classe (só visual)", Opened = true})
    ps:Paragraph({Title = "Aviso", Desc = "Muda apenas o que a UI mostra. Permissões reais continuam as da sua key."})
    local choice = K.getUIClass()
    ps:Dropdown({
        Title = "Classe", Values = {"FREE", "PREMIUM", "VIP", "ADMIN", "EXECUTOR"}, Value = choice,
        Callback = function(v) choice = v end,
    })
    ps:Button({Title = "Aplicar", Icon = "check", Callback = function()
        if choice == "EXECUTOR" then
            pcall(writefile, K.SIMULATE_FILE, "")
            K.SIMULATED_CLASS = nil
        else
            pcall(writefile, K.SIMULATE_FILE, choice)
            K.SIMULATED_CLASS = choice
        end
        reloadUI()
    end})
    ps:Button({Title = "Resetar", Icon = "undo", Callback = function()
        pcall(writefile, K.SIMULATE_FILE, "")
        K.SIMULATED_CLASS = nil
        reloadUI()
    end})
end

-- ===================== Boas-vindas (só na primeira vez) =====================

local welcomed = false
pcall(function() welcomed = isfile("KovakHUB_Welcome.txt") end)
if not welcomed then
    pcall(function() writefile("KovakHUB_Welcome.txt", "1") end)
    pcall(function()
        WindUI:Popup({
            Title = "Kovak HUB " .. K.VERSION,
            Icon = "crown",
            Content = "Classe: " .. tostring(K.getUIClass()) .. "\nPrimeiro passo: aba Calibração.\nDiscord: " .. K.DISCORD_INVITE,
            Buttons = {
                {Title = "Copiar Discord", Icon = "copy", Variant = "Primary", Callback = copyDiscord},
                {Title = "Entendi", Variant = "Tertiary"},
            },
        })
    end)
end

K.notify("Kovak HUB", "Carregado como " .. tostring(K.getUIClass()), 4)
