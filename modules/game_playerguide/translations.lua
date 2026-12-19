-- Translations of the Player Guide texts (client.en.qm 15.40 English as the key). cp1252 like data/locales.
-- Kept short: the titles are one line in the 176 px sidebar widget.
PlayerGuideTranslations = {
    pt = {
        ["Player Guide"] = "Guia do jogador",
        ["Open Player Guide widget"] = "Abrir o Guia do jogador",
        ["Close Player Guide widget"] = "Fechar o Guia do jogador",
        ["Newly available spells:"] = "Magias disponíveis:",
        ["New learnable spells:"] = "Magias para aprender:",
        ["Recently unlocked:"] = "Desbloqueado há pouco:",
        ["Other unlocks:"] = "Outros desbloqueios:",
    },
    es = {
        ["Player Guide"] = "Guía del jugador",
        ["Open Player Guide widget"] = "Abrir la Guía del jugador",
        ["Close Player Guide widget"] = "Cerrar la Guía del jugador",
        ["Newly available spells:"] = "Hechizos disponibles:",
        ["New learnable spells:"] = "Hechizos por aprender:",
        ["Recently unlocked:"] = "Desbloqueado hace poco:",
        ["Other unlocks:"] = "Otros desbloqueos:",
    },
}

-- merged into the locales the client already has (a new locale would lack its charset and number format)
function installPlayerGuideTranslations()
    local locales = modules.client_locales
    if not locales or not locales.getInstalledLocales then
        return
    end
    local installed = locales.getInstalledLocales()
    for name, translation in pairs(PlayerGuideTranslations) do
        local locale = installed[name]
        if locale and locale.translation then
            for text, translated in pairs(translation) do
                if locale.translation[text] == nil then
                    locale.translation[text] = translated
                end
            end
        end
    end
end
