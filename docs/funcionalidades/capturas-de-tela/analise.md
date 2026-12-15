---
tipo: analise
status: em-andamento
area: capturas-de-tela
versao: "15.40"
---

# Capturas de tela: análise e correções

Feito em 2026-12-14. Há código alterado (Lua, OTUI e C++). Testado **offline** com pacotes `0x75` simulados e
arquivos PNG reais (suíte `screenshots`); **não testado em jogo** (ver [roteiro-teste.md](roteiro-teste.md)).

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/OptionsPageScreenshots.qml` | 15.40 | montagem da página: 2 linhas, moldura com 17 eventos em 2 colunas (8 + 9), botão da pasta e Reset |
| `PARSE-CLIENT/1540/bin/client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | todos os textos (`optionsmenu_*screenshot*`, `screenshot_saved`, `label_gameactionidentifier_TakeScreenshot`) |
| `PARSE-CLIENT/1540/conf/clientoptions.json` | 15.40 | chaves e padrões das 20 opções |
| `client.exe`, `FUN_140569a20` (`decompilado/str_screenshot_saved.c`) | 15.40 | nome do arquivo, mensagem, som `0xad5` (2773) |
| `client.exe`, função dos nomes de evento (`decompilado/str_Hotkey.c`) | 15.40 | códigos internos e nomes dos eventos; backlog grava os quadros guardados e a captura atual por último |
| `pacotes 1540/servidor_para_cliente/outros/0x75_GAMEEVENT.txt` e `decompilado/addr_1406717b0.c` | 15.40 | layout do `0x75` (GameEvent) |
| Canary `ProtocolGame::sendTakeScreenshot` (só para ver o que o servidor local manda) | 15.40 | tipo 1 com subtipos 1..8, tipos 2/4/5/6 |

## 2. Como funciona no oficial

Página **Misc. > Screenshots** das Opções:

1. **Only Capture Game Window** (`screnshotsOnlyGameWindow`, padrão **ligado**; a chave oficial tem o erro "scren").
2. **Keep Backlog of the Screenshots of the Last 5 Seconds** (`screenshotsUseBacklog`, padrão desligado): o cliente
   tira uma captura por segundo e guarda as 5 últimas; a cada captura (automática ou pelo atalho) grava também essas 5.
3. Moldura com "i" (texto de ajuda com a lista de eventos), **Enable Auto Screenshots**
   (`screenshotsAutoScreenshotsEnabled`, padrão desligado), o texto "Select all events…" e 17 eventos. Texto e eventos
   ficam **desativados** enquanto a captura automática está desmarcada (`enabled: autoScreenshotsEnabled.checked`).
4. **Open Screenshot Folder** (largura `buttonWidthWidest`) à esquerda embaixo e **Reset** à direita.

Eventos (ordem do QML, chave `screenshots<Chave>Enabled`, padrão do `clientoptions.json`, nome no arquivo):

| Coluna | Texto | Chave | Padrão | Nome no arquivo | Quem dispara |
|---|---|---|---|---|---|
| 1 | Level Up | LevelUp | sim | LevelUp | `0x75` tipo 4 |
| 1 | Skill Up | SkillUp | sim | SkillUp | `0x75` tipo 5 |
| 1 | Achievement | Achievement | sim | Achievement | `0x75` tipo 2 |
| 1 | Bestiary Entry Unlocked | BestiaryPartly | não | BestiaryEntryUnlocked | `0x75` tipo 6, passo 1–3 |
| 1 | Bestiary Entry Completed | BestiaryFull | não | BestiaryEntryCompleted | `0x75` tipo 6, passo 4 `ASSUMED(15.40)` |
| 1 | Treasure Found | RewardChest | não | TreasureFound | `0x75` tipo 1, subtipo 7 |
| 1 | Valuable Loot | TrackedLoot | não | ValuableLoot | cliente: loot marcado no Drop Tracker |
| 1 | Boss Defeated | BossKill | não | BossDefeated | `0x75` tipo 1, subtipo 1 |
| 2 | Death PvE | DeathPvE | sim | DeathPvE | `0x75` tipo 1, subtipo 2 |
| 2 | Death PvP | DeathPvP | **sim** | DeathPvP | `0x75` tipo 1, subtipo 3 |
| 2 | Player Kill | PlayerKillFull | não | PlayerKill | `0x75` tipo 1, subtipo 5 |
| 2 | Player Kill Assist | PlayerKillAssist | não | PlayerKillAssist | `0x75` tipo 1, subtipo 4 |
| 2 | Player Attacking | PvPAttack | não | PlayerAttacking | `0x75` tipo 1, subtipo 6 |
| 2 | Highest Damage Dealt | NewMaxDamage | não | HighestDamageDealt | cliente: recorde do Impact Analyser |
| 2 | Highest Healing Done | NewMaxHealing | não | HighestHealingDone | cliente: recorde do Impact Analyser |
| 2 | Low Health | LowHitPoints | não | LowHealth | cliente: vida entra no vermelho-escuro |
| 2 | Gift of Life Triggered | GiftOfLife | sim | GiftOfLife | `0x75` tipo 1, subtipo 8 |

Atalho manual: **Misc.: Take Screenshot** (nome `Hotkey` no arquivo), sem tecla padrão no `clientoptions.json`.

Arquivo: pasta `screenshots`, nome `yyyy-MM-dd_hhmmsszzz%1%2%3.png` com `%1 = _<personagem>`, `%2 = _<evento>` e, quando
o backlog grava mais de uma imagem, `%3 = _<n>` (1 = a mais antiga; a atual é a última). Exemplo:
`2026-12-14_153012345_Tester_LevelUp.png`. Depois de gravar, mensagem de status
"Screenshot for event %1 has been saved to location '%2'." (evento pelo nome interno, pasta com separadores do sistema)
e som de interface 2773 (`ACTION_SCREENSHOT`). O PNG oficial leva os campos de texto "Creation Time" e "Software"
(não reproduzido).

## 3. Protocolo

`0x75` servidor → cliente (GameEvent desde a 15.13; antes era um byte de tipo de captura):

| Tipo (u8) | Campos | Uso para captura |
|---|---|---|
| 1 simples | u8 subtipo | 1 boss, 2 morte PvE, 3 morte PvP, 4 assistência, 5 kill, 6 atacado, 7 tesouro, 8 Gift of Life; 9+ não são captura |
| 2 conquista | string nome | Achievement |
| 3 título | string | — |
| 4 nível | u16 nível | Level Up |
| 5 skill | u8 skill, u16 nível | Skill Up |
| 6 bestiário | u16 raça, u8 passo | Bestiary Entry Unlocked/Completed |
| 7 bosstiário | u16 raça, u8 passo | — |
| 8..13 | ver `parseClientEvent` | — |
| 14 Echo Warden | u16 raça, u32 Charm Points | — (só banner) |
| 15 subárea liberada | u16 id da subárea | — (só banner) |
| 16 área liberada | u16 id da área | — (só banner) |

Os tipos 14–16 vêm do leitor oficial (`FUN_1406717b0`: casos `0xe`, `0xf`, `0x10`) e das fábricas de mensagem que ele
chama (`GameEventTypeLeaderMonsterKilled`, `GameEventTypeSubAreaUnlocked`, `GameEventTypeAreaUnlocked`). Textos e ícones
em `InfoBannerWrapper.qml` e `InfoBannerIcon.qml`.

## 4. Diferenças encontradas (nosso x oficial) e o que foi feito

| # | Achado | Situação |
|---|---|---|
| 1 | **Nenhuma captura automática funcionava**: o handler `onScreenShot(type)` recebia o jogador no lugar do tipo (os eventos de `LocalPlayer` chegam como `(player, ...)`). | corrigido |
| 2 | Mesmo com o tipo certo, a tabela Lua usava a numeração antiga (`Screenshot_t`: 1 = Achievement…) e o `0x75` 15.40 manda subtipos 1..8 (1 = boss): cada evento tiraria a captura de outro. | corrigido |
| 3 | Level Up, Skill Up, Achievement e Bestiary chegam por `g_game.onClientEvent` (só o banner usava). | ligados |
| 4 | Valuable Loot, Highest Damage, Highest Healing e Low Health não tinham gatilho no cliente. | ligados (Drop Tracker, Impact Analyser, `onHealthChange`) |
| 5 | Atalho **Misc.: Take Screenshot** não existia. | criado (sem tecla padrão) |
| 6 | "Keep Backlog…" era linha indisponível. | implementado (C++ guarda 5 quadros, 1 por segundo) |
| 7 | Padrões errados: Death PvP e Only Capture Game Window vinham desligados; Reset desligava Only Capture. | corrigido |
| 8 | Opções gravadas só ao sair do jogo, com chaves genéricas (`LevelUp`, `enableScreenshots`…). | grava na hora, chaves oficiais, migração das antigas |
| 9 | Texto e eventos não ficavam desativados com a captura automática desmarcada. | corrigido |
| 10 | Captura "só janela do jogo" lia o framebuffer do mapa com deslocamentos fixos (`x/3`, `y/1.5`): saía cortada/deslocada e sem nomes, barras e textos. | refeito: recorta da tela o retângulo do mapa |
| 11 | Duas capturas no mesmo instante (ex.: nível e skill): a segunda cancelava a primeira (evento agendado com o mesmo nome). | corrigido |
| 12 | Pasta `auto_screenshots` e nome `<nome><nível>_<Evento>_<data>.png`. | pasta `screenshots` e nome oficial (pasta antiga não é apagada) |
| 13 | Mensagem própria ("Screenshot has been saved to…") sem o evento. | texto oficial, modo de status; som 2773 |
| 14 | Texto de ajuda com "reached a threshold" e "all- time". | texto oficial |
| 15 | `parseClientEvent` não lia os tipos 14–16 que o oficial lê: se o servidor mandasse, o resto do pacote era lido errado. | lidos (Echo Warden, subárea, área) com banner oficial |

## 5. Etapas

- [x] Levantar QML, textos, padrões, nome do arquivo, mensagem e som no oficial.
- [x] Corrigir os gatilhos (servidor e cliente) e a tabela de eventos.
- [x] Refazer a página (backlog ativo, desativar eventos, padrões, gravação imediata).
- [x] C++: `g_app.doScreenshotArea`, `captureScreenshotBacklog`, `clearScreenshotBacklog`, `saveScreenshotWithBacklog`,
      `g_sounds.playUiSoundById`; `doMapScreenshot` passa a recortar o retângulo do mapa.
- [x] Suíte offline `screenshots`.
- [ ] Teste em jogo ([roteiro-teste.md](roteiro-teste.md)).
- [x] Tipos 14–16 do `0x75` no `parseClientEvent` (Echo Warden, subárea e área liberada) e seus banners.

## 6. Pontos em aberto

- `ASSUMED(15.40)`: passo 4 do bestiário = entrada completa; vermelho-escuro = 8% ou menos (faixa de
  `Creature::setHealthPercent`); recorde do Impact Analyser só conta quando já havia recorde (o primeiro golpe depois de
  zerar não dispara).
- Milissegundos do nome vêm de `g_clock.realMillis() % 1000` (o Lua não tem a hora com milissegundos); servem para
  separar capturas no mesmo segundo.
- Onde o oficial mostra a mensagem: ele usa o modo de mensagem interno `0x1e`; aqui foi para o modo de status (branco
  embaixo do mapa e no Server Log), a confirmar com print.
