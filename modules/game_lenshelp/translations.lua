-- Translations of the short lens help texts (client.en.qm 15.40 English as the key). cp1252 like data/locales.
-- The help texts in Portuguese are in lenshelp_texts_pt.lua; the other languages still show them in English.
LensHelpTranslations = {
    pt = {
        ["Activate client help"] = "Ativar a ajuda do cliente",
        -- not "Atalhos": that is "Hotkeys" in pt.lua, and the simple Options menu shows both buttons
        ["Shortcuts"] = "Botões de atalho",
    },
    es = {
        ["Activate client help"] = "Activar la ayuda del cliente",
        ["Shortcuts"] = "Accesos directos",
    },
}

-- merged into the locales the client already has (a new locale would lack its charset and number format)
function installLensHelpTranslations()
    local locales = modules.client_locales
    if not locales or not locales.getInstalledLocales then
        return
    end
    local installed = locales.getInstalledLocales()
    for name, translation in pairs(LensHelpTranslations) do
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
