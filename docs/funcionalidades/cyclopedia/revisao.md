---
tipo: analise
status: ponto-no-tempo
area: cyclopedia
versao: "15.40"
---

# Cyclopedia: revisão das telas

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Revisão da Cyclopedia (2026-11-30)

- Correções no cliente (Items, Bestiary, Charms, Bosstiary, Boss Slots, Map, Magical Archive) testadas só offline, com dados simulados.
- Pontos do servidor Canary encontrados e **não alterados**:
  - Remover boss do slot desconta o gold sem checar o saldo (`Game::playerBosstiarySlot`).
  - O teto do Animus Mastery compara 4.0 com o multiplicador (~1.02), então nunca limita (`AnimusMastery::getExperienceMultiplier`).
  - Atribuir charm maior a criatura sem bestiary completo é recusado sem mensagem (o cliente agora nem oferece).
- O pacote 0xD9 (estágio do bestiary mudou) agora atualiza a aba aberta (Bestiary ou Charms); testado só com o pacote simulado.

## Cyclopedia Offence/Defence/Misc no formato oficial (2026-12-05)

`canary-main/src/server/network/protocol/protocolgame.cpp` passou a enviar o `0xDA` tipos 13, 14 e 15 como o oficial 15.40 (um `double` a mais por grupo de forja e no critical chance, sempre 0; ver `docs/referencia/protocolo-rede.md`). Original em `D:\OT SERVER\backup\cyclopedia-0xDA-2026-12-05\`. Em 2026-12-05 o calendário (Reward of the Month) foi completado no servidor: `data/modules/scripts/anniversary_calendar/anniversary_calendar.lua` (reescrito), `data/scripts/globalevents/anniversary_calendar_buff.lua` (novo, conta o tempo do bônus), `data/libs/functions/player.lua` (loot), `data/modules/scripts/taskboard/rules.lua` (XP de bounty) e, em C++, `player.cpp/.hpp` (`getRewardMonthBonus`, `getAmplificationPercent`), `combat.cpp`, `weapon_proficiency.cpp` e `protocolgame.cpp`; originais em `D:\OT SERVER\backup\reward-month-2026-12-05\`. **Os dois executáveis entram juntos** (um novo com o outro antigo quebra as três abas): `canary.exe` (com `.pdb`) e `otclient.exe` instalados em 2026-12-05; os anteriores estão em `backup-exe\2026-12-05-cyclopedia-0xDA\` de cada pasta. Testado em jogo pelo usuário em 2026-12-05: as três abas funcionaram.

## Textos e cores no design system (2026-12-12)

As nove abas passaram para os componentes `Tibia*` e tokens, conferidas com os QMLs oficiais. Testado só offline (suíte
`cyclopediaui` e capturas de antes e depois). O que mudou de aparência em Character, pelas regras de `CharacterInfoDialog.qml` e
`SkillWidgetEntry.qml`:

- conta premium em verde; conta offline na cor normal (era vermelha);
- velocidade e skills abaixo do valor base em laranja (eram vermelhas, e a velocidade não mudava de cor);
- redução de dano igual a zero em verde, como as positivas; só a negativa é laranja;
- PvP Kills: "Justified" verde, "Unjustified" vermelho, "Guild War" laranja;
- Titles: o título em uso fica laranja na lista; sem título em uso, o "-" fica apagado.

O verde de "auctioned" nas casas é `ASSUMED(15.40)`: o texto chega pronto do executável e a cor não foi achada nele.
