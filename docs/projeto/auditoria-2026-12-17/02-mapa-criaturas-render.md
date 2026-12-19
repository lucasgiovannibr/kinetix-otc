---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Mapa, criaturas, efeitos e renderização no mundo

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient e as fontes oficiais: os `.txt` de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, o decompilado em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado`, o QML em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml` e as imagens de `graphics_resources.rcc`. Também foi lido o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 02-7 | corrigido em 2026-12-17 (offline) | O id lido é guardado e passado ao `addCreatureIcon`; `setVocation` só com criatura válida. |
| 02-6 | corrigido em 2026-12-17 (offline) | `case` para 0x01, 0x02, 0x03, 0x04, 0x05, 0xAE, 0xBC, 0xC9, 0xE3 e 0xF7, consumindo os bytes oficiais (0xAE lê e descarta a string; 0xE3 chama `onCloseRewardWall`; 0xF7 chama `onMarketLeave`). O 0xC2 ficou fora (02-4, 02-N1). |
| 02-3 | corrigido em 2026-12-17 (offline) | Id de efeito ou míssil inválido só vai ao log e a leitura segue no próximo tipo; o código morto depois do `return` foi apagado. |
| 02-2 | corrigido em 2026-12-17 (offline) | 0x83: tipo 1 lê u8 e tipo 2 lê u16. |
| 02-4 | adiado: depende do Canary | Fora da Fase 1. O leitor do 0xC2 no formato oficial desalinharia com o Canary, que conta no u16 raças que depois pula (02-N1); corrigir o Canary primeiro (Fase 3). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 02-4 | adiado (Fase 3) | Decisão do usuário: o pódio de monstro (0xC2 e 0x9F) passou para a Fase 3. O Canary conta no u16 raças que depois pula (02-N1) e o leitor oficial desalinharia. |
| 02-5 | feito em 2026-12-18 (offline) | O visual do pódio lido no item (outfit com cores e addons, ou item mostrado; montaria; direção; visível) vira uma criatura interna (`Item::setPodiumVisual`) desenhada por cima do pódio no mapa, subindo pela elevação. `visible=false` esconde o sprite do pódio, também no pódio vazio (`ASSUMED(15.40)`); pódio só com montaria desenha a montaria (`ASSUMED(15.40)`). Bindings `Item:getPodiumOutfit` (o outfit como veio no pacote), `getPodiumDirection`, `isPodiumVisible`, `hasPodiumVisual` e `Thing:isPodium`. Bytes lidos iguais aos de antes. Posição sobre o pódio só se confere em jogo. |
| 02-8 | feito em 2026-12-18 (offline) | Opção "Scale Using Only Integral Multiples" (página Graphics, `scaleOnlyIntegralMultiples`). `getIntegralMapHeight` segue o `MapWindowPane.qml`: múltiplo inteiro de 352 sobre a área desenhada (sem a borda de 2 px), mínimo 176. A margem acrescentada (`integralExtraMargin`) é devolvida a cada recálculo e ao desligar. Testado com painel simulado; falta redimensionar em jogo. |
| 02-9 | feito em 2026-12-18 (offline) | Cada número vira um texto (sem somar); `Map::layoutAnimatedTexts` centra o 1º, põe os seguintes 2 px à direita e esconde o que passa de 48 px até um anterior sumir; subida de 20 px; texto preso ao retângulo do mapa e descartado se o campo não aparece. Bindings `AnimatedText:isVisible`/`getProgress` e sinal `g_map.onAddAnimatedText(text, pos)`. Não mudou: meio pixel de diferença no 1º número com largura ímpar. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 02-N1 | feito em 2026-12-18 (offline; Canary compilado) | Canary `sendPodiumDetails`: o u16 da lista conta só as raças que de fato grava. |
| 02-4 | feito em 2026-12-18 (offline; Canary compilado) | Leitor do 0xC2 (`parseConfigureCreaturePodium` → `g_game.onConfigureCreaturePodium`): visual, u16 (+0x38, raça escolhida, `ASSUMED(15.40)`; o Canary manda 0), bool de boss, u16 n × {u16 raça; com boss: string16 nome e visual}, posição, u16 item, u8 stackpos, bool pódio visível, bool criatura visível, u8 direção. O visual é lido como visual(1,1,1), `ASSUMED(15.40)` (o decompilado lê pela vtable +0xb0). Janela nova `game_creaturepodium` ("Customise Podium", 754x323, pelo `ConfigureCreaturePodiumDialog.qml`/`BossOutfitSelection.qml`); o Ok manda o 0x9F (`g_game.setCreaturePodium`). "Customise Podium" aparece em todo pódio (a lista `PODIUM_OF_RENOWN` saiu de `gameinterface.lua`). Suítes `fase3_protocolo` e `fase3_podio`. Falta: o Canary manda u16 0 no lugar da raça salva (`sendMonsterPodiumWindow`), então a janela abre sem a criatura atual marcada. |
| 02-1 | feito em 2026-12-18 (offline; Canary compilado) | Cada ícone de criatura traz um bool; na estrutura da criatura vem depois uma lista extra (u8 m × u8). O 0x8B tipo 14 lê a lista com o bool, sem a lista extra; o tipo 15 lê só a lista extra. O bool e a lista são lidos e não usados (significado `ASSUMED(15.40)`). O Canary grava o bool em cada ícone e o u8 0 da lista (`addCreatureIcon` com `withExtraList`). As suítes `fase2_render` e `hudmap` foram ajustadas ao formato novo. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 02-10 | parcial: feito em 2026-12-18 (offline) | Imagens `latency-low/-medium/-high` e `optimized-connection-stability` (15x15) copiadas do rcc para `data/images/latency/`; as antigas `low/medium/high_ping.png` saíram. Texto `latency_text` "%1 (%L2 ms)", também durante a medição ("Measuring lag... (0 ms)", valor `ASSUMED(15.40)`); a dica do ícone é o mesmo texto; limites 250/500 ms `ASSUMED(15.40)`. **Adiado:** a marca de estabilidade fica escondida (sem fonte do estado) e o FPS continua `%.2f fps` (oficial `%L1 fps`). |
| 02-11 | feito em 2026-12-18 (offline) | `SPEECH_BUBBLE_MAX_WIDTH` = (11 - 2) * 32 = 288 px em `src/client/statictext.cpp` (antes 275), citando `SpeechBubbleTemplate.qml`. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 02-15 | feito em 2026-12-18 (offline) | Saíram os ramos de `GameMapMovePosition` (com o 16-N1) e o código morto do `0xA0` (com o 11-10). `0x84` e `0x8B` com os nomes oficiais (`GameServerRemoveGraphicalEffect`, `GameServerCreatureUpdate`). O trecho do `parseMagicEffect` já tinha saído na Fase 1 (16-15). |

## 1. Resumo

Com o Canary local, o mapa e as criaturas funcionam. Foram conferidos campo a campo, e estão iguais ao oficial:
- a leitura do mapa (0x64 a 0x69, 0xBE e 0xBF);
- os pacotes 0x6A a 0x6D, a luz 0x82 e a remoção de efeito 0x84;
- os updates simples de criatura (0x8C, 0x8D, 0x8E, 0x8F, 0x90, 0x92, 0x93 e 0x95);
- os envios de andar, virar, parar, atacar, seguir, cancelar, olhar e usar em criatura.

Os problemas que importam:

- **Bytes fora do oficial, mas sem efeito hoje porque o Canary também não manda esses campos.** O bloco de ícones da criatura não lê o `bool` de cada ícone nem a lista extra (0x61/0x62 e 0x8B tipos 14 e 15). No 0x83, o tipo 2 (atraso) é lido como u8 em vez de u16.
- **Erros que podem quebrar a sessão já hoje:**
  - No 0x83, um id de efeito ou de míssil que não existe nos assets desalinha o resto da mensagem.
  - Um opcode sem tratamento (0x01, 0x02, 0x03, 0xBC e principalmente o 0xC2 do pódio, que o Canary manda) descarta todos os pacotes que vinham depois dele na mesma mensagem.
  - O `getCreature` derruba o cliente por ponteiro nulo quando a criatura "conhecida" não existe no cliente.
- **Faltam por inteiro:** a janela Configure Podium (0xC2 e 0x9F), o desenho do outfit em cima dos pódios do mapa e a opção "Scale Using Only Integral Multiples". Os números de dano também não seguem o modelo oficial (ficam empilhados em vez de lado a lado).

Uma correção ao relatório do auditor: ele disse que o 0xC2 do Canary tem layout diferente do oficial. Não tem. A ordem dos campos é a mesma: visual, u16, bool, lista, posição, item, stackpos, bool, bool, direção. O que o Canary tem é um defeito próprio na contagem da lista (achado novo 02-N1).

Números da verificação: **19 confirmados** (16 erros, faltas ou divergências, mais 3 testes pendentes ou suposições que procedem), **0 refutados** (só 1 detalhe corrigido no 02-4), **3 incertos** e **1 novo**.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x01 KEYFRAMEBEGIN / 0x02 KEYFRAMEEND (s->c) | falta | sem `case`; cai no `default` de `src/client/protocolgameparse.cpp:647` | O `default` descarta o resto da mensagem. O Canary não manda. |
| 0x03 CREATUREDATA (s->c) | falta | `src/client/protocolcodes.h:47` (marcado "Unused"), sem `case` | É a estrutura criatura(0x61) sem o u16 de prefixo. Dá para reaproveitar `getCreature(msg, 0x61)`. |
| 0x64 FULLMAP | completo | `src/client/protocolgameparse.cpp:1323`, 3475, 3499, 3515 | Tiles, saltos e coisas batem. Os ícones de criatura dentro dele têm a divergência 02-1. |
| 0x65 a 0x68 (linhas do mapa) | completo | `src/client/protocolgameparse.cpp:1346-1384` | Sem posição, como no oficial. O ramo `GameMapMovePosition` é resto de versão antiga (02-15). |
| 0x69 FIELDDATA | completo | `src/client/protocolgameparse.cpp:1386` | |
| 0x6A CREATEONMAP | completo | `src/client/protocolgameparse.cpp:1392` | O `.txt` mostra u8 stackpos + coisa. A posição não aparece no `.txt` (02-19). |
| 0x6B CHANGEONMAP / 0x6C DELETEONMAP | completo | `src/client/protocolgameparse.cpp:1401`, 1422, `getMappedThing` | |
| 0x6D MOVECREATURE | completo | `src/client/protocolgameparse.cpp:1434` | Origem conferida. O destino não foi transcrito no `.txt` (02-19). |
| 0x82 AMBIENTE | completo | `src/client/protocolgameparse.cpp:1747` | |
| 0x83 GRAPHICALEFFECTS | com erro | `src/client/protocolgameparse.cpp:1761-1851` | Tipo 2 lido como u8 (02-2). Id inválido desalinha a mensagem (02-3). Atraso e delta são ignorados. |
| 0x84 REMOVEGRAPHICALEFFECT | completo | `src/client/protocolgameparse.cpp:1853` | O enum chama `GameServerTextEffect`, nome enganoso (02-15). |
| 0x8B CREATUREUPDATE | parcial | `src/client/protocolgameparse.cpp:2137-2172` | Tipo 14 sem o `bool` por ícone. O tipo 15 não existe (02-1). |
| 0x8C, 0x8D, 0x8E, 0x8F, 0x90, 0x92, 0x95 | completo | `src/client/protocolgameparse.cpp:2174-2265`, 3451 | Conferidos por amostragem: 0x8D, 0x8F e 0x95 batem com o `.txt`. |
| 0x93 CREATUREMARKS | completo | `src/client/protocolgameparse.cpp:3413-3449` | Bytes iguais. O tipo 0 tem comportamento extra (02-17). |
| 0xBE / 0xBF (troca de andar) | completo | `src/client/protocolgameparse.cpp:2778`, 2802 | |
| 0xC2 CONFIGURECREATUREPODIUM (s->c) | falta | sem `case` | O Canary manda. Ver 02-4, 02-6 e 02-N1. |
| 0xA7 SETTACTICS (s->c) | verificar | `src/client/protocolgameparse.cpp:2514` | O `.txt` só tem o opcode (02-20). |
| 0xB5 SNAPBACK | completo | `src/client/protocolgameparse.cpp:2766` | |
| 0xBC STOP (s->c) | falta | sem enum nem `case` | O `.txt` só tem o opcode (02-6). |
| 0x64 GOPATH (c->s) | completo | `src/client/protocolgamesend.cpp:147` | u8 n + n x u8, como o `.txt`. A tabela de direções segue o Canary. |
| 0x65 a 0x6D, 0x6F a 0x72 (andar, parar e virar) | completo | `src/client/protocolgamesend.cpp:188-277` | Só o opcode. |
| 0x73 TELEPORT (c->s) | verificar | `src/client/protocolgamesend.cpp:279` | Só para GM. O `.txt` oficial não tem campos. |
| 0xA0 SETTACTICS (c->s) | verificar | `src/client/protocolgamesend.cpp:618-634` | 3 bytes, como o Canary. Tem código morto (02-15, 02-20). |
| 0xA1 ATTACK / 0xA2 FOLLOW / 0xBE CANCEL | completo | `src/client/protocolgamesend.cpp:636`, 645, 762 | |
| 0x84 USEONCREATURE / 0x8D LOOKATCREATURE / 0xCB BROWSEFIELD | completo | `src/client/protocolgamesend.cpp:447`, 534, 1010 | |
| 0x9F SETCREATUREPODIUMCONFIGURATION (c->s) | falta | não existe | O oficial manda u32 raça, (posição), u16 item, u8 stackpos, u8 direção, bool, bool. O Canary lê nessa ordem. |
| Estrutura criatura (0x61/0x62/0x63) | com erro | `src/client/protocolgameparse.cpp:3649-3875`, 2093-2111 | Falta o `bool` por ícone e a lista extra (02-1). Crash por ponteiro nulo (02-7). |
| Estrutura item | parcial | `src/client/protocolgameparse.cpp:3877-3970` | `if`s independentes e ordem expira/desgaste trocada (02-12). Visual do pódio descartado (02-5). |
| ConfigureCreaturePodiumDialog.qml | falta | não existe módulo | 02-4 |
| MapWindowPane.qml (escala) | parcial | `modules/client_options/styles/graphics/graphics.otui:50` | O Antialiasing existe. A escala só por múltiplos inteiros falta (02-8). |
| gamewindow.qml / GamewindowSplitView.qml | verificar | `modules/game_interface` | Só a parte do mapa foi vista. O layout do split ainda falta comparar. |
| CreatureHUD.qml / HitpointsManaArcHud.qml | parcial | `modules/game_healthcircle`, `src/client/creature.cpp` | Coberto pela [análise do HUD](../../funcionalidades/hud/analise.md). Testado só offline. |
| SpeechBubbleTemplate.qml | parcial | `src/client/statictext.cpp:157` | 02-11 |
| NumericalEffectsTemplate.qml | parcial | `src/client/animatedtext.cpp`, `src/client/map.cpp:233-271` | 02-9 |
| Tibia2DRenderedText / TibiaCachedOutlineText | verificar | `data/fonts`, CachedText | 02-22 |
| FpsLatencyIndicator.qml | parcial | `modules/client_topmenu/topmenu.lua:280-300` | 02-10 |
| ScalableObjectDisplay / renderizadores de outfit e raça | completo | `src/client/uiitem.cpp`, `src/client/uicreature.cpp` | Não foram conferidos o tier, o item de deco kit e o "mystery object". |
| textureatlasviewer.qml | falta | não existe | Ferramenta de depuração (02-21). |
| Animação de ataque (0x93 tipo 3) | parcial | `modules/game_attackanimation/attackanimation.lua` | 02-18 |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 02-3 | erro | 0x83: id de efeito ou míssil inválido desalinha o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `pacotes 1540\servidor_para_cliente\mapa_criaturas\0x83_GRAPHICALEFFECTS.txt` (laço até o tipo 0) | `src/client/protocolgameparse.cpp:1779-1782` (`return`), 1800-1804 (`continue`) | alta | P | não |
| 02-6 | erro | Opcode sem tratamento (0x01, 0x02, 0x03, 0xBC, 0xC2) descarta o resto da mensagem **[Fase 1: corrigido em 2026-12-17 (offline)]** | `dados-protocolo\opcodes_servidor_para_cliente.csv` (linhas 1, 2, 3, 188, 194) | `src/client/protocolgameparse.cpp:647-666` | alta | P | não |
| 02-7 | erro | Ponteiro nulo em `getCreature`: criatura conhecida que não existe, ou tipo inválido **[Fase 1: corrigido em 2026-12-17 (offline)]** | `decompilado\addr_1406571a0.c` (lê para um objeto mensagem, sem depender da criatura) | `src/client/protocolgameparse.cpp:3660-3663`, 3710, 3738, 3763 | alta | P | não |
| 02-1 | divergente | Ícones de criatura sem o `bool` por ícone e sem a lista extra; 0x8B tipo 15 ausente **[Fase 3: feito]** | `0x8B_CREATUREUPDATE.txt` (casos 0xe e 0xf), `0x03_CREATUREDATA.txt`, `decompilado\addr_1406571a0.c:146-175` (vtable +0x88 por ícone; laço u8 extra) | `src/client/protocolgameparse.cpp:2093-2111`, 3738, 2137-2172 | alta | M | sim |
| 02-4 | falta | Janela Configure Podium, 0xC2 recebido e 0x9F enviado **[Fase 1: adiado, depende do Canary]** **[Fase 2: adiado para a Fase 3]** **[Fase 3: feito]** | `qml\ConfigureCreaturePodiumDialog.qml`; `0xC2_CONFIGURECREATUREPODIUM.txt`; `cliente_para_servidor\mapa_criaturas\0x9F_SETCREATUREPODIUMCONFIGURATION.txt` | nenhum módulo; sem `case` 0xC2; sem envio 0x9F | alta | G | não (o Canary já manda e trata) |
| 02-2 | erro | 0x83 tipo 2 (atraso) lido como u8; o oficial lê u16 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x83_GRAPHICALEFFECTS.txt`: caso 1 lê u8, caso 2 lê u16 | `src/client/protocolgameparse.cpp:1767-1771`; o próprio `src/client/const.h:703` diz u16 | média | P | não |
| 02-5 | existe sem uso | Visual do pódio lido e descartado: pódios aparecem vazios **[Fase 2: feito em 2026-12-18 (offline)]** | `0x64_FULLMAP.txt`, ramo `item_podio` | `src/client/protocolgameparse.cpp:3919-3940` | média | M | não |
| 02-8 | falta | "Scale Using Only Integral Multiples" é só rótulo inativo **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\OptionsPageGraphics.qml:125-134`; `qml\MapWindowPane.qml:26`, 82 | `modules/client_options/styles/graphics/graphics.otui:50-51` (`UnavailableCheck`) | média | M | não |
| 02-9 | divergente | Números de dano e cura empilhados e somados, em vez de lado a lado **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\NumericalEffectsTemplate.qml:7-86` | `src/client/map.cpp:233-271`; `src/client/animatedtext.cpp:51`, 82-95 | média | M | não |
| 02-13 | teste pendente | HUD testado só offline | `qml\CreatureHUD.qml` | [análise do HUD](../../funcionalidades/hud/analise.md) | média | P | não |
| 02-10 | divergente | Indicador de FPS e latência com imagens e textos que não são os oficiais **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `graphics_resources.rcc\images\latency\latency-{low,medium,high}.png` (15x15), `optimized-connection-stability.png`; `qml\FpsLatencyIndicator.qml:22-59` (`latency_text`) | `data/images/ui/{low,medium,high}_ping.png` (17x17, outro MD5); `modules/client_topmenu/topmenu.lua:289-298` | baixa | P | não |
| 02-11 | divergente | Balão de fala quebra a linha em 275 px; o oficial usa (11-2)x32 = 288 px **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\SpeechBubbleTemplate.qml:15`; `qml\TibiaStyle.qml:293-295` | `src/client/statictext.cpp:157` | baixa | P | não |
| 02-12 | divergente | Atributos do item lidos em `if`s independentes, com ordem expira/desgaste trocada | `decompilado\asm_140656be0.asm` (cada ramo termina em RET: linhas 43, 114, 195, 222, 268, 337); `0x64_FULLMAP.txt` | `src/client/protocolgameparse.cpp:3894-3962` | baixa | P | não |
| 02-15 | melhoria | Restos de versão antiga, código morto e enums com nome errado **[Fase 5: feito em 2026-12-18 (offline)]** | csv: 0x84 é REMOVEGRAPHICALEFFECT, 0x8B é CREATUREUPDATE | `src/client/protocolgameparse.cpp:1348`, 1358, 1368, 1378, 2782, 2806, 1836-1850; `src/client/protocolgamesend.cpp:626-633`; `src/client/protocolcodes.h:134`, 141 | baixa | P | não |
| 02-16 | melhoria | `game_walk` registra um `onGameStart` que é nulo | — | `modules/game_walk/walk.lua:297-302` (módulo sandboxed; não existe função `onGameStart` nele) | baixa | P | não |
| 02-17 | divergente | 0x93 tipo 0 limpa as molduras; o leitor oficial não produz nada para o tipo 0 | `decompilado\addr_14065fc40.c` (retorna se não for 1, 2 ou 3) | `src/client/protocolgameparse.cpp:3431-3435` | baixa | P | não |
| 02-14 | teste pendente | Modo HD testado só offline (recurso do projeto) | — | [análise do Modo HD](../../funcionalidades/modo-hd/analise.md) | baixa | P | não |
| 02-18 | suposição | Golpe corpo a corpo deduzido do texto "due to your" quando falta o 0x93 tipo 3 | FUN_1406e3940 (citado no módulo) | `modules/game_attackanimation/attackanimation.lua:106` | baixa | M | sim |
| 02-21 | falta | Visualizador do atlas de texturas (só depuração) | `qml\textureatlasviewer.qml` | não existe | baixa | M | não |
| 02-N1 (NOVO) | erro | Canary: a contagem da lista do 0xC2 inclui raças que depois são puladas **[Fase 3: feito]** | o oficial lê exatamente n entradas (`0xC2_CONFIGURECREATUREPODIUM.txt`) | Canary `src/server/network/protocol/protocolgame.cpp:11719-11725` (u16 com o tamanho total, depois `continue` se `!mType`) | média | P | sim |

### Detalhes dos achados de severidade alta

**02-3. Efeito ou míssil inválido no 0x83.**
- No tipo 3, quando o id de efeito é inválido, o código faz `continue`. Isso pula a leitura do próximo tipo, que fica no fim do laço. O laço então trata os bytes seguintes de novo como "tipo 3": lê u16+u8 até desalinhar ou estourar a mensagem.
- Nos tipos 4 e 5, quando o míssil é inválido, o código faz `return`. Os bytes que sobram do 0x83 são lidos como opcodes.

Basta faltar um efeito nos assets para estragar todos os pacotes seguintes. **Correção:** em vez de `continue`/`return`, só pular a criação do efeito e seguir para `effectType = msg->getU8()`. Apagar também o bloco morto depois do `return` (linhas 1838-1850).

**02-6. Opcode sem tratamento.** O `default` de `parseMessage` faz `skipBytes(unreadSize)`. O Canary junta vários pacotes num mesmo buffer (`writeToOutputBuffer`), então um 0xC2 pode levar embora um 0x6B, um 0x8C e outros que vieram depois dele. **Correção:**
- criar o `case` dos opcodes oficiais;
- 0x03: ler com `getCreature(msg, Proto::UnknownCreature)`;
- 0x01 e 0x02: só o opcode;
- 0xBC: só o opcode; o efeito no cliente (parar o andar automático) fica a confirmar;
- 0xC2: ler a estrutura inteira, mesmo antes de existir a janela (ver 02-4).

**02-7. Ponteiro nulo em `getCreature`.** O caso acontece em dois momentos:
- no ramo da criatura "conhecida" (0x62), quando `getCreatureById` falha;
- no ramo 0x61, quando o tipo é inválido.

Nos dois, `creature` fica nulo e a linha 3738 chama `creature->getId()`. Para jogador, a linha 3763 chama `creature->setVocation`. O resultado é crash. **Correção:** passar o id lido para `addCreatureIcon` (guardar o id numa variável antes) e proteger o `setVocation` com `if (creature)`.

**02-1. Ícones de criatura.** O oficial lê cada ícone assim: u8 ícone, u8 categoria, u16 valor e `bool`. Depois lê u8 n e n x u8. No 0x8B, o tipo 0xe tem os 4 campos e o tipo 0xf tem a lista extra. O Canary (`protocolgame.cpp:4843-4850`) ainda manda só 3 campos e não manda a lista. Por isso o cliente funciona hoje, mas fica fora do formato oficial. **Correção:** mudar o cliente e o servidor juntos, nesta ordem:
1. Ajustar o Canary.
2. Ler o `bool` e a lista no `addCreatureIcon`.
3. Criar o `case 15` no `parseCreatureData`.

O significado do `bool` e da lista ainda é desconhecido. Marcar com `ASSUMED(15.40)`.

**02-4. Configure Podium.** Faltam o módulo da janela, o leitor do 0xC2 e o envio do 0x9F.
- **A janela oficial** tem 754 px de largura e estes elementos:
  - caixas Show Boss e Show Podium;
  - prévia de 332x246 com os botões `button-rotate-{left,right}` e a opção Show Floor;
  - filtro de busca e lista de 244x190;
  - OK desativado quando nada é mostrado.
- **Correção do relatório:** o 0xC2 do Canary segue a mesma ordem do oficial. O u16 "lista desconhecida" corresponde ao u16 do oficial e a lista de raças é u16 n x (u16 [+ string16 + visual quando é boss]). O 0x9F é lido pelo Canary na ordem oficial.
- **Antes de implementar:** corrigir o 02-N1 no servidor.

## 4. Incertos (o que falta para confirmar)

- **02-19. Posições que não aparecem nos `.txt` oficiais** (0x6A, destino do 0x6D, 0x83, 0x84, 0x9F e 0x84 c->s). O OTClient e o Canary usam posição nesses pacotes, e a leitura deve passar por uma função auxiliar. Para fechar, falta extrair do `client.exe` as funções 14065dd40, 14065ebf0, 14065d3b0 e 14065da50: elas não estão em `dados-protocolo\decompilado`.
- **02-20. Campos do SETTACTICS** (0xA7 s->c e 0xA0 c->s). O tradutor só registrou o opcode. O OTClient usa 3 bytes (chase, safe, pvp), como o Canary. Falta extrair a função oficial.
- **02-22. Fonte e contorno dos textos no mapa.** O oficial usa `/fonts/Verdana10px.fnt` com contorno em cache (`qml\Tibia2DRenderedText.qml:5`). Falta comparar com uma captura do oficial a largura dos glifos e a espessura do contorno das fontes `.otfont`.
- O auditor também disse, sem achado próprio, que o oficial guarda a vocação como `valor % 10` e o OTClient guarda o valor cru. Isso não foi conferido nesta verificação.

## 5. Refutados

Nenhum achado foi refutado por inteiro. Um detalhe foi corrigido:
- 02-4: a frase "o layout do 0xC2 no Canary não é igual ao oficial" está errada. A ordem dos campos bate (ver o detalhe acima). O defeito real do servidor é o 02-N1.

## 6. Testes pendentes em jogo

1. **0xC2 do pódio:** usar um Podium of Vigour ou de Tenacity e confirmar no log que aparece "Unhandled opcode 0xC2". Depois, ver se o mapa ou a vida ficam errados até o próximo FULLMAP (02-6).
2. **Pódios no mapa:** depois do 02-5, colocar um boss num pódio e conferir o desenho e a direção.
3. **0x83:** depois da correção, mandar pelo servidor um efeito com id que não existe seguido de outro efeito válido. Os dois pacotes seguintes devem continuar chegando (02-3).
4. **Criatura conhecida que falta no cliente:** forçar um 0x62 de uma criatura removida no cliente. Hoje o esperado é crash (02-7).
5. **HUD e Modo HD:** seguir o [roteiro do HUD](../../funcionalidades/hud/roteiro-teste.md) e o [roteiro do Modo HD](../../funcionalidades/modo-hd/roteiro-teste.md) (02-13, 02-14).
6. **Animação de ataque:** anotar a arma, a direção e o alvo em cada golpe, incluindo magia em alvo vizinho e texto traduzido (02-18).
7. **Números de dano:** vários danos no mesmo campo em sequência rápida. Comparar com captura do oficial: lado a lado e com corte em 48 px (02-9).
8. **Balão de fala:** uma frase longa de NPC. Comparar onde a linha quebra (02-11).
