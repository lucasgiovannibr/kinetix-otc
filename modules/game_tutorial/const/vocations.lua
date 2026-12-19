TutorialVocations = {
    {
        id = "knight",
        vocationId = VocationsClient.Knight,
        name = "Knight",
        role = "Resilient Melee Fighter",
        specialties = "Sword, Axe and Club",
        spells = { 21, 19 },
        gear = { 34155, 3344, 39157, 3419, 28715, 44621 }
    },
    {
        id = "sorcerer",
        vocationId = VocationsClient.Sorcerer,
        name = "Sorcerer",
        role = "Destructive Magic User",
        specialties = "Fire, Energy and\nDeath Magic",
        spells = { 102, 41 },
        gear = { 3071, 39162, 20090, 31582, 8039, 3155 }
    },
    {
        id = "druid",
        vocationId = VocationsClient.Druid,
        name = "Druid",
        role = "Supportive Magic User",
        specialties = "Ice, Earth and\nHealing Magic",
        spells = { 46, 150 },
        gear = { 8084, 34091, 39154, 36671, 31578, 3165 }
    },
    {
        id = "paladin",
        vocationId = VocationsClient.Paladin,
        name = "Paladin",
        role = "Ranged All-Rounder",
        specialties = "Bows, Crossbows and\nHoly Magic",
        spells = { 38, 152 },
        gear = { 47371, 8023, 36666, 39149, 32628, 35901 }
    },
    {
        id = "monk",
        vocationId = VocationsClient.Monk,
        name = "Monk",
        role = "Melee All-Rounder",
        specialties = "Fist Fighting and\nHealing Magic",
        spells = { 172, 166 },
        gear = { 50161, 50170, 50239, 50274, 50260, 50184 }
    }
}

-- 0xDC hint ids, 15.40 (client.exe FUN_1404f5220, TTutorialHintDialogController)
tutorialStep = {
    alternativeControls = 1,
    chooseVocation = 2,
    combatBasicKnight = 3,
    combatBasicPaladin = 4,
    combatBasicSorcerer = 5,
    combatBasicDruid = 6,
    arrivalInThais = 7, -- 7 to 10: the same "Arrival in Thais" dialog (hint_07_arrivalmain)
    combatBasicMonk = 11,
    welcomeToTibia = 13, -- "Welcome to Tibia" banner, Newhaven backdrop, "Journey on" and the world map
    welcomeToTheMainContinent = 13,
    theWorldAwaits = 14 -- "The world awaits" backdrop and "Start"
}
