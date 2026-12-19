-- Translations of the tutorial texts (client.en.qm 15.40 English as the key). cp1252 like data/locales.
-- Merged into the locales the client already has (the tables of client_locales.getInstalledLocales()).
TutorialTranslations = {
    pt = {
        ["Arrival in Thais"] = "Chegada a Thais",
        ["Combat"] = "Combate",
        ["Loot and Gold"] = "Saque e ouro",
        ["Click"] = "Clique",
        ["Drag"] = "Arraste",
        ["Drop"] = "Solte",
        ["1st Click"] = "1º clique",
        ["2nd Click"] = "2º clique",
        ["Resilient Melee Fighter\n\nSword, Axe and Club"] = "Lutador corpo a corpo resistente\n\nEspada, machado e clava",
        ["Destructive Magic User\n\nFire, Energy and\nDeath Magic"] = "Mago destrutivo\n\nMagias de fogo, energia\ne morte",
        ["Supportive Magic User\n\nIce, Earth and\nHealing Magic"] = "Mago de suporte\n\nMagias de gelo, terra\ne cura",
        ["Ranged All-Rounder\n\nBows, Crossbows and\nHoly Magic"] = "Versátil à distância\n\nArcos, bestas e\nmagia sagrada",
        ["Melee All-Rounder\n\nFist Fighting and\nHealing Magic"] = "Versátil corpo a corpo\n\nLuta com punhos e\nmagia de cura",
        ["- Click once to attack an enemy\n- Press a hotkey or an action button to cast your spells"] = "- Clique uma vez para atacar um inimigo\n- Use um atalho ou um botão de ação para lançar suas magias",
        ["- Use healing spells to keep your health up\n- Use potions when your health is low"] = "- Use magias de cura para manter a vida alta\n- Use poções quando a vida estiver baixa",
        ["- Gain experience points to level up\n- Level-ups replenish health and mana"] = "- Ganhe pontos de experiência para subir de nível\n- Subir de nível recupera vida e mana",
        ["- You can use quickloot (Alt + left-click) to quickly loot everything from a corpse\n- Your capacity and backpack slots limit the amount of loot your character can carry"] = "- Use o saque rápido (Alt + clique esquerdo) para pegar tudo de um corpo\n- A capacidade e os espaços da mochila limitam quanto saque o personagem carrega",
        ["- Each vendor has their own list of items they sell and buy"] = "- Cada vendedor tem a sua lista de itens que vende e compra",
        ["- Talk to a bank NPC to deposit your precious gold\n- Even if you have no gold in your inventory, you can still buy from NPCs"] = "- Fale com um NPC do banco para depositar o seu ouro\n- Mesmo sem ouro no inventário, você ainda pode comprar de NPCs",
    },
    es = {
        ["Arrival in Thais"] = "Llegada a Thais",
        ["Combat"] = "Combate",
        ["Loot and Gold"] = "Botín y oro",
        ["Click"] = "Clic",
        ["Drag"] = "Arrastrar",
        ["Drop"] = "Soltar",
        ["1st Click"] = "1.er clic",
        ["2nd Click"] = "2.º clic",
        ["Journey on"] = "Continuar el viaje",
        ["Alternative Controls"] = "Controles alternativos",
        ["Combat Basics"] = "Nociones básicas de combate",
        ["Start"] = "Empezar",
        ["Next"] = "Siguiente",
        ["Back"] = "Atrás",
        ["Vocations"] = "Vocaciones",
    },
}

function installTutorialTranslations()
    local locales = modules.client_locales
    if not locales or not locales.getInstalledLocales then
        return
    end
    local installed = locales.getInstalledLocales()
    for name, translation in pairs(TutorialTranslations) do
        -- only into a locale that exists: a new one would lack its charset and number format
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
