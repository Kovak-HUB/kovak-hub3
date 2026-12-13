-- Kovak HUB v19 - preview
-- Tab "Premium Preview" (só para FREE) e popup de função bloqueada. Usa o Popup do próprio
-- WindUI (o painel de key também é do WindUI), então não depende de GUIs próprias.

local K = shared.Kovak
local S = {}
K.mods.preview = S

-- ui.lua define S.onRedeem para abrir a aba Conta
S.onRedeem = nil

S.LOCKED_FEATURES = {
    {name = "Auto Trashcan", desc = "Pega lixeiras, teleporta atrás de quem está com pouca vida e joga, em loop.", tier = "PREMIUM"},
    {name = "Techs gravadas", desc = "Grave suas techs uma vez e execute com um toque.", tier = "PREMIUM"},
    {name = "Hitbox Expander", desc = "Aumenta a hitbox dos inimigos próximos.", tier = "PREMIUM"},
    {name = "Underground / Under Enemy", desc = "Posicionamento abaixo do mapa e do inimigo.", tier = "PREMIUM"},
    {name = "Troll (alvos FREE)", desc = "Fling, orbit e mais contra jogadores de classe menor.", tier = "PREMIUM"},
    {name = "M1 Punish", desc = "Castiga com M1 logo depois do ataque inimigo.", tier = "VIP"},
    {name = "Auto Ult", desc = "Usa a ultimate quando há inimigo perto.", tier = "VIP"},
    {name = "Auto Kill", desc = "Escolhe o alvo, fica atrás e ataca até morrer; troca de alvo.", tier = "ADMIN"},
    {name = "Aba Executor", desc = "Animações próprias, aura, trail, invisibilidade e cortes Sukuna.", tier = "EXECUTOR"},
}

local function copyDiscord()
    if not K.DISCORD_INVITE then return end
    if K.copyText(K.DISCORD_INVITE) then
        K.notify("Kovak", "Discord copiado.", 3)
    else
        K.notify("Kovak", "Seu executor não tem setclipboard. Link: " .. K.DISCORD_INVITE, 8)
    end
end

function S.showLockedPopup(featureName, requiredTier, windui)
    local ok = pcall(function()
        windui:Popup({
            Title = featureName,
            Icon = "lock",
            Content = "Disponível a partir da classe " .. requiredTier .. ".\nDiscord: " .. tostring(K.DISCORD_INVITE),
            Buttons = {
                {Title = "Copiar Discord", Icon = "copy", Variant = "Primary", Callback = copyDiscord},
                {Title = "Resgatar key", Icon = "key-round", Variant = "Secondary", Callback = function()
                    if S.onRedeem then S.onRedeem() end
                end},
                {Title = "Fechar", Variant = "Tertiary"},
            },
        })
    end)
    if not ok then
        K.notify(featureName, "Disponível a partir da classe " .. requiredTier .. ". Discord: " .. tostring(K.DISCORD_INVITE), 8)
    end
end

-- Só existe para FREE. Retorna a tab ou nil.
function S.createPreviewTab(window, windui)
    if K.getUIClass() ~= "FREE" then return nil end
    local tab = window:Tab({Title = "Premium Preview", Icon = "star"})
    for _, tier in ipairs({"PREMIUM", "VIP", "ADMIN", "EXECUTOR"}) do
        local sec = tab:Section({Title = "Classe " .. tier, Opened = tier == "PREMIUM"})
        for _, feat in ipairs(S.LOCKED_FEATURES) do
            if feat.tier == tier then
                sec:Button({
                    Title = feat.name, Desc = feat.desc, Icon = "lock",
                    Callback = function() S.showLockedPopup(feat.name, feat.tier, windui) end,
                })
            end
        end
    end
    return tab
end

function S.stopAll() end

return S
