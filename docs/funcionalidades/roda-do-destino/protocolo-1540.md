---
tipo: funcionalidade
status: vivo
area: roda
versao: "15.40"
---

# Roda do Destino: protocolo 15.40 no cliente

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Protocolo 15.40 da Roda (2026-12-01)

- Executável novo com a leitura e o envio 15.40 da Roda e do Gem Atelier (só `>= 1540`); anterior em
  `backup-exe/2026-12-01-before-wheel-1540/`. Detalhes e pendências em `docs/projeto/analise-update-1540.md`.
- Testar pacotes sem servidor: `g_game.playRecord('arquivo.cam')` lê `records/` (linhas `< ms hex`). A partir da
  1405 o primeiro pacote começa com um byte de padding. Sem os assets da versão, o `game_things` volta a versão
  para 0.
- `data/things/1540` e `data/sounds/1540` carregam (versão na lista do `gamelib`, `staticdata` novo no C++).
  O servidor ainda é 15.25: continuar entrando com 1525.
- 2026-12-01: `game_wheel` é só 15.40. Com o servidor 15.25 (versão 1525) **a Roda do Destino não abre** até o
  Canary passar para 15.40. A versão anterior está no git (HEAD).

## Tabelas de augments da Roda (Canary, 15.40)

`initialize{Druid,Knight,Paladin,Sorcerer,Monk}Spells` em `src/io/io_wheel.cpp` seguem o planner oficial (mesmos valores de `modules/game_wheel/classes/perks.lua`): um nome com `|` registra várias magias com o mesmo augment (Focus Spells = Hell's Core e Rage of the Skies; Special Spells = Lightning, Strong Energy Strike e Strong Flame Strike; Forked Spells = Forked Thorns e Forked Glacier). O segundo augment do Shield Slam (-25% de dano do próximo ataque automático, 75% no total) está em `shield_slam.lua`. Sem campo nos dados: +1 de alcance do Flurry of Blows. O aviso "Sap Strength could not be found" some com a troca.

