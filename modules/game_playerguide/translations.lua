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
        ["Congratulations!\n\nMilestone unlocked:"] = "Parabéns!\n\nMarco alcançado:",
        ["Managing your riches"] = "Cuidando das suas riquezas",
        ["Your journey has just begun!"] = "Sua jornada só está começando!",
        ["Adventure awaits!"] = "A aventura espera por você!",
    },
    es = {
        ["Player Guide"] = "Guía del jugador",
        ["Open Player Guide widget"] = "Abrir la Guía del jugador",
        ["Close Player Guide widget"] = "Cerrar la Guía del jugador",
        ["Newly available spells:"] = "Hechizos disponibles:",
        ["New learnable spells:"] = "Hechizos por aprender:",
        ["Recently unlocked:"] = "Desbloqueado hace poco:",
        ["Other unlocks:"] = "Otros desbloqueos:",
        ["Congratulations!\n\nMilestone unlocked:"] = "¡Felicidades!\n\nHito alcanzado:",
        ["Managing your riches"] = "Cuidando tus riquezas",
        ["Your journey has just begun!"] = "¡Tu viaje acaba de empezar!",
        ["Adventure awaits!"] = "¡La aventura te espera!",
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
