---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---
# Auditoria 2026-12-17: Opções, som, capturas de tela e analisadores (Hunting/Loot/Impact/Kill/Party Hunt)

Só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient, os pacotes oficiais (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`), o QML extraído do client.exe 15.40 (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`), os textos de `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-2 | corrigido em 2026-12-17 (offline) | 0x2B C→S: lista de preços com a ação 2 (u16 n + {u16, u64}). |
| 13-3 | parcial | O u8 da ação 1 já sai; o Canary ainda não o lê (adiado: depende do Canary, Fase 3). |
| 13-7 | corrigido em 2026-12-17 (offline) | 0x2B S→C sem o cooldown de 1 s. |
| 13-11 | corrigido em 2026-12-17 (offline) | Clear Cache pede confirmação (Yes/No) antes de apagar e reiniciar. As frases novas não têm tradução em `data/locales`. |
| 13-12 | corrigido em 2026-12-17 (offline) | O Reset da página Misc volta as 5 opções; `stayLoggedInByDefault` volta ao valor do início da sessão. |
| 13-6 | corrigido em 2026-12-17 (offline) | Feito com o 02-2/02-3 (0x83). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-5 | feito em 2026-12-18 (offline) | 0xAF (s64 bruto, s64 final) chega ao Lua por `onUpdateExperience(raw, final)`; Raw XP Gain e XP Gain somados separados nos analisadores Hunting e XP; a divisão pelo multiplicador saiu. |
| 13-9 | feito em 2026-12-18 (offline) | Página Basic (Gameplay, Interface, Graphics, Sound) como o `OptionsPageBasic.qml` e caixa "Show Advanced Options" com o menu simples (Options, Hotkeys, Shortcuts, Help). Padrão da caixa ligado, `ASSUMED(15.40)`. Shortcuts abre o Control Buttons; `openOptionsCategory` não grava a troca de menu. |
| 13-10 | feito em 2026-12-18 (offline) | Help como o `OptionsPageHelp.qml`: Client Help (desativado), Compendium, Rule Violations, Manual, FAQ, Info, Export/Import, Reset All. Sem seletor de arquivo, o Export/Import usa pastas fixas em `backup/` e reinicia o cliente. Clear Cache ficou numa moldura marcada como do projeto. |
| 13-18 | feito em 2026-12-18 (offline) | Cancel (e Escape) desfaz o que mudou desde a abertura ou o último Apply; Ok grava e fecha; Enter não faz nada, como o QML. Ficam fora do Cancel e do Reset All os estados que não são opção (`profile`, painéis laterais, `openMaximized`, `rightJoystick`) e o que os diálogos de hotkey gravam direto. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-1 | feito em 2026-12-18 (offline; Canary compilado) | 0xCC tipo 1: u32 entre o valor e o elemento, gravado pelo Canary como 0; o cliente o passa como 5º argumento de `onImpactTracker` (significado `ASSUMED(15.40)`). |
| 13-3 | feito em 2026-12-18 (offline; Canary compilado) | Canary `parsePartyAnalyzerAction`: a ação 1 (PRICETYPE) lê o u8 e chama o novo `Party::setAnalyzerPriceType` (1 Leader, senão Market, `ASSUMED(15.40)`), recarrega os preços e atualiza o analyzer. |
| 13-4 | feito em 2026-12-18 (offline; Canary compilado) | 0x2E SETCLIENTOPTIONS: envio novo (`sendClientOption`: u8 id da opção, bool), `g_game.sendClientOption` e a constante `ClientSetClientOptions`. A caixa "Allow All to Inspect Me" funciona nas páginas Gameplay e Basic (padrão desmarcado, `ASSUMED(15.40)`), manda (0, valor) ao mudar online e é reenviada a cada entrada no jogo (`ASSUMED(15.40)`: id 0 é esta opção). O Canary só ganhou um comentário (`parseSetClientOptions` já lia e descartava os 2 bytes). Suítes `fase3_protocolo` e `fase3_opcoes` (bytes 2E 00 01 e 2E 00 00). |
| 13-14 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-14 | feito em 2026-12-18 (offline; Canary compilado) | "Quick Loot Nearby Corpses" virou caixa ativa (`quickLootAllCorpsesInArea`) nas páginas Gameplay e Basic, com a ajuda oficial, padrão desmarcado (`ASSUMED(15.40)`) e no Reset; saíram Dash Walk e Show Spell Preview Tooltips (Smart Walk ficou, opção do projeto). O quick loot pelo mouse num corpo manda a variante 1 com a caixa ligada e 0 com ela desligada; o atalho "Loot: Quick Loot Nearby Corpses" continua com a variante 2 (só o u8, como o `.txt` permite; `ASSUMED(15.40)`). Canary: a variante 1, depois de andar até o alvo, agenda `playerLootNearby` (campo do jogador e os 8 vizinhos, limite `QUICK_LOOT_MAX_CORPSES` por campo, regra do `client.en.qm`). O comentário do `parseQuickLoot` (`protocolgame.cpp:2727-2730`) ficou desatualizado: diz que a variante 1 pega só o campo clicado. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-19 | feito em 2026-12-18 (offline) | Seletor com `AnalyticsSelectorButton < TibiaButton` (textos `cyclopedia_open_*`, passo de 22 px), altura 229; sem Premium o botão do Hunt Analyser vira o azul com `cyclopedia-hunting-session-premium.png` do rcc e a dica `premium_only`, sem abrir o analisador (clique `ASSUMED(15.40)`). |
| 13-20 | feito em 2026-12-18 (offline) | Título "Hunt Analyser" (`huntinganalyser_caption`). |
| 13-N1 | feito em 2026-12-18 (offline) | Slider de 10 a 200 com "Frame Rate Limit:" e a ajuda oficial; "No Frame Rate Limit" virou a opção `noFrameLimit` (marcada desativa o slider). Migração: 501 ou valor <= 0 salvo vira a caixa marcada; outro valor salvo desmarca e fica entre 10 e 200. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 13-21 | feito em 2026-12-18 (offline) | `ControllerAnalyser:stopEvent` e `stopAnalyserEvents` cancelam os 5 eventos no fim do jogo e no `terminate`; a função vazia de 5 s saiu. Na revisão: a Party Hunt tenta de novo quando o escudo do jogador chega antes da posição. |
| 13-22 | feito em 2026-12-18 (offline) | `client_debug_info` e `game_soundDebug` não carregam mais para o jogador; carregados à mão, os timers só rodam com a janela aberta. |

## 1. Resumo

As páginas de Opções que já foram refeitas (Console, Game Window, Action Bars, HUD, Screenshots, Sound, Battle Sounds e UI Sounds) estão de acordo com o QML, mas só foram testadas offline. Ainda faltam no menu de Opções:

- o modo básico: a página Basic e a caixa "Show Advanced Options";
- os botões oficiais da página Help;
- várias caixas: Big Mouse Cursor, Quick Loot Nearby Corpses, Allow All to Inspect Me, Optimise Connection, Quick Login e Alternate Font Renderer.

Há também páginas com controles que não existem na 15.40. O Cancel não desfaz nada, e o Reset da página Misc fica incompleto.

Nos pacotes, 0x85, 0x75, 0xCE, 0xCF, 0xD1 e 0x2B (servidor→cliente) estão com os bytes certos. Com erro ou diferentes do oficial:

- 0xCC tipo 1: falta um u32;
- 0x2B cliente→servidor: a action 2 vai sem a lista, e a action 1 vai sem o u8;
- 0x83 tipo 2: lido como u8, quando o oficial usa u16;
- 0xAF: o pacote é lido e descartado, por isso "Raw XP" sai igual ao XP com bônus.

Os analisadores funcionam com o Canary, mas o seletor não segue o oficial (botões-imagem, sem a regra Premium), e há eventos que nunca são cancelados.

Números da verificação:

| Confirmados | Refutados | Incertos | Novos |
|---|---|---|---|
| 23 | 0 | 1 (13-8) | 1 (13-N1) |

Os itens de melhoria, teste pendente e verificação (13-25 a 13-30) procedem. Três detalhes do auditor foram corrigidos:

- **Help:** não existe "Info" no OTC. Além disso, o primeiro botão oficial é "Client Help", e "Compendium" (`news_dialog_caption`) só aparece em jogo.
- **Graphics:** deixou de ser "verificar". O slider existe, mas com faixa errada; virou o achado novo 13-N1.
- **13-21:** o `partyMemberCheckEvent` é cancelado no `terminate()`. O problema real são os 4 eventos de `ControllerAnalyser` e o de `PartyHuntAnalyser`.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x2E SETCLIENTOPTIONS (cliente→servidor) | falta | sem opcode em `src/client/protocolcodes.h` nem envio | O Canary lê 2 bytes e descarta (`protocolgame.cpp:3346`). Ligação com "Allow All to Inspect Me" ainda não confirmada |
| 0x85 SOUNDTRIGGER | completo | `src/client/protocolgameparse.cpp:1874-1887` | u8 tipo; 0, 1 e 2 leem u16; outros terminam. Igual ao oficial |
| 0x83 GRAPHICALEFFECTS (partes de som 6/7) | com erro | `src/client/protocolgameparse.cpp:1761-1850` | Sons 6 e 7 certos. O tipo 2 lê u8 (o oficial lê u16), e há saídas no meio do laço (13-6) |
| 0x75 GAMEEVENT | completo | `src/client/protocolgameparse.cpp:6498-6590` | Conferido pelo auditor tipo a tipo; não reconferido aqui |
| 0xCC IMPACTTRACKING | com erro | `src/client/protocolgameparse.cpp:5051-5067` | O tipo 1 não lê o u32 extra (13-1) |
| 0xCE ITEMWASTED | completo | `src/client/protocolgameparse.cpp:5096-5102` | u16, igual |
| 0xCF ITEMLOOTED | completo | `src/client/protocolgameparse.cpp:5104-5111` | objeto + string |
| 0xD1 KILLTRACKING | completo | `src/client/protocolgameparse.cpp:2997-3012` | string, visual, u8 n, n objetos |
| 0x2B PARTYHUNTANALYSER (servidor→cliente) | parcial | `src/client/protocolgameparse.cpp:4743-4785` | Bytes iguais, mas o pacote é descartado durante um cooldown de 1 s (13-7) |
| 0x2B PARTYHUNTANALYSER (cliente→servidor) | com erro | `src/client/protocolgamesend.cpp:709-725` | 13-2 e 13-3 |
| 0xAF XPCHANGED | existe sem uso | `src/client/protocolgameparse.cpp:4551-4555` | Lido e descartado (13-5) |
| OptionsMenuDialog | parcial | `modules/client_options/options.otui:213-338`, `options.lua:57-125` | Sem modo básico; tem "Recordings" e rodapé extra; Cancel não desfaz nada |
| OptionsPageBasic | falta | sem página | 13-9 |
| OptionsPageActionBars | completo | `modules/client_options/styles/interface/actionbars.otui` | Só offline |
| OptionsPageConsole | completo | `styles/interface/console.otui` | Só offline |
| OptionsPageGameWindow | completo | `styles/interface/gamewindow.otui` | Só offline; o 0x93 tipo 3 depende do servidor |
| OptionsPageHud | completo | `styles/interface/HUD.otui` | Só offline |
| OptionsPageButtonBar | parcial | `modules/game_mainpanel/mainpanel.lua:380` | Chama-se "Control Buttons"; o oficial é "Shortcuts" |
| OptionsPageInterface | parcial | `styles/interface/interface.otui` | Falta Big Mouse Cursor; Expiry On Unused indisponível |
| OptionsPageGraphics | parcial | `styles/graphics/graphics.otui:70-91`, `data_options.lua:413-427` | Slider de 10 a 501 em vez de 10 a 200 (13-N1) |
| OptionsPageEffects | parcial | `styles/graphics/effects.otui` | Clouds & Indoor desativado; grupos Aura, Mount Trail e Shader fora do oficial |
| OptionsPageControls | completo | `styles/controls/general.otui` | Textos conferem (conferido pelo auditor) |
| OptionsPageHotkeys | verificar | `styles/controls/keybinds.otui` | Não auditado em detalhe |
| OptionsPageGameplay | parcial | `styles/misc/gameplay.otui` | Allow Inspect e Quick Loot Nearby indisponíveis; Dash Walk e Spell Preview são extras |
| OptionsPageMisc | parcial | `styles/misc/misc.otui` | 3 opções faltam; o Reset cobre só 1 de 5 |
| OptionsPageScreenshots | completo | `modules/game_notifications/controllers/screenshot.lua` | Só offline |
| OptionsPageHelp | falta | `styles/misc/help.otui` | Nenhum botão oficial (Wiki, Clear Cache e Change language são do projeto) |
| OptionsPageSound / BattleSounds / UISounds | parcial / completo / completo | `styles/sound/*.otui` | Falta segurar a música em combate |
| TibiaOptionsPage (Reset) | completo | `options.otui:116-123` | O Reset de Misc está incompleto (13-12) |
| AnalyticsSelectorWidget | parcial | `modules/game_analyser/analyser.otui:19-160` | Botões-imagem, sem regra Premium |
| HuntingSessionWidget | com erro | `modules/game_analyser/styles/hunting.otui` | Título "Hunting Analyser" e Raw XP errado |
| LootAndWasteWidget | verificar | `styles/loot.otui`, `supply.otui` | Textos e ajuda não conferidos |
| LootTrackingWidget | verificar | `styles/droptracker.otui` | "tracked since", hora do drop e Track New não conferidos |
| ImpactWidget | parcial | `styles/impact.otui` | Depende do 0xCC tipo 1 |
| DamageInputWidget | completo | `styles/input.otui` | Sem teste em jogo |
| KillTrackerWidget | completo | `modules/game_taskboard/trackers/miniwindows_tracker.lua` | A ficha marca "diferenca" |
| TibiaGraph | completo | `data/styles/components/graph.otui` | |
| Party Hunt Analyser | parcial | `classes/PartyHuntAnalyser.lua` | O preço por item nunca é enviado |
| game_lootsplitter (do projeto) | com erro | `modules/game_lootsplitter/lootsplitter.lua` | Janela órfã a cada recarga (13-23) |
| game_soundDebug / client_debug_info | existe sem uso | `modules/game_interface/interface.otmod:48`, `modules/client/client.otmod:21` | Botões na barra superior e eventos periódicos |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 13-1 | divergente | 0xCC tipo 1 sem o u32 extra **[Fase 3: feito]** | `pacotes 1540\servidor_para_cliente\outros\0xCC_IMPACTTRACKING.txt` (tipo 1: u32 +0x2c, u8 +0x30) | `src/client/protocolgameparse.cpp:5051-5067`; Canary `protocolgame.cpp:10761-10782` | alta | P | sim |
| 13-2 | erro | 0x2B C→S: lista de preços só vai com action 3; o oficial e o Canary usam 2 **[Fase 1: corrigido em 2026-12-17 (offline)]** | `pacotes 1540\cliente_para_servidor\party_team\0x2B_PARTYHUNTANALYSER.txt` | `src/client/protocolgamesend.cpp:715-722`; `src/client/game.cpp:1178-1186`; `src/client/const.h:1089` | alta | M | não |
| 13-5 | existe sem uso | 0xAF descartado: Raw XP igual ao XP **[Fase 2: feito em 2026-12-18 (offline)]** | `...\servidor_para_cliente\outros\0xAF_XPCHANGED.txt` (s64, s64); `client.en.qm` `huntinganalyser_base_xpgain`="Raw XP Gain" | `src/client/protocolgameparse.cpp:4551-4555`; `modules/game_analyser/analyser.lua:403-430` | alta | P | não |
| 13-3 | divergente | 0x2B C→S action 1 sem o u8 **[Fase 1: parcial, ver a seção Situação]** **[Fase 3: feito]** | `0x2B_PARTYHUNTANALYSER.txt` (se r1 == 1: u8 +0x2c) | `src/client/game.cpp:1169-1176`; Canary `protocolgame.cpp:4144-4148` | média | P | sim |
| 13-4 | falta | 0x2E SETCLIENTOPTIONS C→S não existe **[Fase 3: feito]** | `...\cliente_para_servidor\outros\0x2E_SETCLIENTOPTIONS.txt` | sem opcode; `modules/client_options/styles/misc/gameplay.otui:5-6` | média | M | sim |
| 13-6 | erro | 0x83: tipo 2 lido como u8; efeito ou míssil inválido desalinha o pacote **[Fase 1: corrigido em 2026-12-17 (offline)]** | `...\mapa_criaturas\0x83_GRAPHICALEFFECTS.txt` (caso 2: u16) | `src/client/protocolgameparse.cpp:1767-1771`, `1781-1784`, `1803-1806`, `1838-1850` | média | P | não |
| 13-7 | erro | 0x2B S→C descartado por um cooldown de 1 s **[Fase 1: corrigido em 2026-12-17 (offline)]** | `0x2B_PARTYHUNTANALYSER.txt` (servidor, sem limite) | `src/client/protocolgameparse.cpp:4745-4785`; `src/client/protocolgame.h:496` | média | P | não |
| 13-9 | falta | Página Basic e "Show Advanced Options" **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\OptionsMenuDialog.qml:79-117, 266-276`; `qml\OptionsPageBasic.qml` | `modules/client_options/options.lua:57-125` | média | M | não |
| 13-10 | falta | Help sem nenhum botão oficial **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\OptionsPageHelp.qml` (Client Help, Compendium só em jogo, Rule Violations, Manual, FAQ, Info, Export All, Export Minimap, Import, Reset All) | `modules/client_options/styles/misc/help.otui` | média | G | não |
| 13-11 | erro | "Clear Cache" apaga tudo e reinicia sem confirmação **[Fase 1: corrigido em 2026-12-17 (offline)]** | `qml\OptionsPageHelp.qml:308-324` (Reset All, com tooltip) | `modules/client_options/styles/misc/help.otui:18-28` | média | P | não |
| 13-12 | erro | Reset de Misc restaura só `confirmStorePurchases` **[Fase 1: corrigido em 2026-12-17 (offline)]** | `qml\OptionsPageMisc.qml:16-80` | `modules/client_options/styles/misc/misc.otui:50` | média | P | não |
| 13-14 | falta | Gameplay: Quick Loot Nearby Corpses indisponível; extras que não são da 15.40 **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `qml\OptionsPageGameplay.qml:45-46` | `modules/client_options/styles/misc/gameplay.otui:9-20` | média | M | sim |
| 13-18 | divergente | Cancel não desfaz; tudo vale na hora **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\OptionsMenuDialog.qml:20-36` | `modules/client_options/options.otui:300-322`; `options.lua:659, 769-783` | média | G | não |
| 13-19 | divergente | Seletor com botões-imagem, sem a regra Premium **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\AnalyticsSelectorWidget.qml`; `client.en.qm` `cyclopedia_hunting_analyser_premium_only` | `modules/game_analyser/analyser.otui:19-160` (TibiaImageButton); nenhum `isPremium` no módulo | média | M | não |
| 13-13 | falta | Misc sem Optimise Connection, Quick Login e Alternate Font Renderer | `qml\OptionsPageMisc.qml:83-113` | `modules/client_options/styles/misc/misc.otui:25-30` | baixa | M | não |
| 13-15 | divergente | Effects: Clouds & Indoor desativado; grupos Aura, Mount Trail e Shader fora do QML | `qml\OptionsPageEffects.qml` (nenhuma ocorrência de aura, trail ou shader) | `modules/client_options/styles/graphics/effects.otui:28, 110-170` | baixa | M | não |
| 13-16 | falta | Interface sem Big Mouse Cursor; Expiry On Unused indisponível | `qml\OptionsPageInterface.qml:60, 190` | `modules/client_options/styles/interface/interface.otui:85` | baixa | M | não |
| 13-17 | divergente | "Recordings", "Control Buttons" e rodapé diferentes | `qml\OptionsMenuDialog.qml:138, 260-298`; `client.en.qm` `optionsmenu_button_bar`="Shortcuts" | `modules/client_options/options.lua:112`; `options.otui:338`; `modules/game_mainpanel/mainpanel.lua:380` | baixa | P | não |
| 13-20 | divergente | Título "Hunting Analyser" no lugar de "Hunt Analyser" **[Fase 4: feito em 2026-12-18 (offline)]** | `client.en.qm` `huntinganalyser_caption`="Hunt Analyser" | `modules/game_analyser/styles/hunting.otui:3, 6` | baixa | P | não |
| 13-21 | otimização | 4 eventos de ControllerAnalyser e 1 de PartyHunt nunca cancelados; `checkPartyMembersChange` vazio a cada 5 s **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `modules/game_analyser/classes/Controller.lua:43-105`; `classes/PartyHuntAnalyser.lua:424-429`; `analyser.lua:188-192, 300-318, 573-576` | baixa | P | não |
| 13-22 | otimização | debug_info a 50 Hz e soundDebug a cada 250 ms, mesmo escondidos; botões na barra superior **[Fase 5: feito em 2026-12-18 (offline)]** | n/a | `modules/client_debug_info/debug_info.lua:25, 120-135`; `modules/game_soundDebug/sounddebug.lua:487, 1091-1092` | baixa | P | não |
| 13-23 | erro | game_lootsplitter não destrói `advancedOptions` | n/a | `modules/game_lootsplitter/lootsplitter.lua:5-17` | baixa | P | não |
| 13-24 | falta | Música não é segurada em combate | client.exe (`musicVolumeWithBattlesign`) | `docs/funcionalidades/som/analise.md` §6 | baixa | M | não |
| 13-N1 | divergente (NOVO) | Frame Rate Limit vai de 10 a 501 (501 = desligado) e se desativa pelo próprio valor; o oficial vai de 10 a 200 e só é desativado pela caixa "No Frame Rate Limit" **[Fase 4: feito em 2026-12-18 (offline)]** | `qml\OptionsPageGraphics.qml:204-216` (min 10, max 200, `enabled: !noFpsLimitEnabled.checked`) | `modules/client_options/styles/graphics/graphics.otui:76-79`; `modules/client_options/data_options.lua:413-427` | baixa | P | não |

Os caminhos `qml\...` ficam em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\`, e os `.txt` em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\`.

**13-1 (0xCC tipo 1).** O client.exe lê, nesta ordem: u8 tipo, u32 valor, e no tipo 1 mais um u32 (campo +0x2c) e o u8 do elemento. O OTC lê só o u8 depois do valor, e o Canary manda exatamente isso. Por isso funciona hoje com o Canary, mas com um servidor no formato oficial perderia 4 bytes por pacote. Correção sugerida: ler o u32 extra no OTC e escrevê-lo no Canary (`sendUpdateImpactTracker`) na mesma mudança, com `ASSUMED(15.40)` no campo, porque o significado ainda não foi identificado.

**13-2 (0x2B cliente→servidor, preço por item).** `sendPartyAnalyzerAction` só grava `u16 n` e os pares `(u16 item, u64 preço)` quando `action == 3`, mas `PARTYANALYZERACTION_PRICEVALUE` vale 2 tanto no OTC (`const.h:1089`) quanto no Canary (`utils_definitions.hpp:570`). Com isso, `sendPartyAnalyzerPriceValue` manda só o byte 2, e o Canary (`protocolgame.cpp:4149-4158`) tenta ler um u16 que não veio. Nenhum código Lua chama o envio de preço com lista: só `sendPartyAnalyzerReset` e `sendPartyAnalyzerPriceType` são usados (`PartyHuntAnalyser.lua:464-467`). Correção sugerida: trocar a condição para `action == 2`, ligar uma função com lista ao Lua (atualizando `meta.lua`) e montar a lista na tela de preços do líder.

**13-5 (0xAF e Raw XP).** `parseExperienceTracker` lê os dois s64 (XP base e XP final) e não chama nada. `onUpdateExperience` está vazio, e `onExperienceChange` soma o mesmo ganho em `addRawXPGain` e em `addXpGain`. Por isso o Hunt Analyser e o XP Analyser mostram "Raw XP Gain" igual ao XP com bônus. Correção sugerida: chamar `g_game.onUpdateExperience(raw, final)` no parser e usar o valor raw nesse callback, deixando `onExperienceChange` só para o total.

## 4. Incertos (o que falta para confirmar)

- **13-8:** Party Hunt reinicia a sessão quando o pacote vem sem nomes (`modules/game_analyser/classes/PartyHuntAnalyser.lua:279-315`). O código confirma o comportamento: se a lista de nomes vier vazia, o jogador estiver na party e tiver chegado dado nos últimos 10 s, chama `reset()`. Com o Canary isso não aparece, porque ele sempre manda os nomes. Para confirmar o defeito, falta saber se o servidor oficial manda os nomes só quando mudam (o bool r11 do pacote sugere que sim). Isso exige uma captura de tráfego do oficial ou mais leitura do decompilado.
- **Parte do 13-4:** a ausência do 0x2E está confirmada. Ainda não está confirmado que ele carrega a opção "Allow All to Inspect Me": falta ver no Ghidra o chamador (140680b60) e qual campo vai no bool.

## 5. Refutados

Nenhum achado foi refutado. Correções de detalhe:

- **Help (cobertura):** o auditor escreveu "exceto Info", mas o OTC não tem Info. O primeiro botão oficial é "Client Help", e "Compendium" só aparece com o jogo aberto.
- **13-21:** o `partyMemberCheckEvent` é cancelado em `terminate()` (`analyser.lua:239-242`). Ele só é inútil, porque a função está vazia. Os que nunca são cancelados são os de `ControllerAnalyser` e o de `PartyHuntAnalyser`.
- **OptionsPageGraphics:** saiu de "verificar". O slider existe, mas com a faixa errada (13-N1).

## 6. Testes pendentes em jogo

- **Som (13-26):** 0x83 partes 6 e 7, 0x85 e as 3 páginas. Seguir `docs/funcionalidades/som/roteiro-teste.md`.
- **Capturas de tela (13-27):** 0x75, backlog de 5 s e nome do arquivo. Seguir `docs/funcionalidades/capturas-de-tela/roteiro-teste.md`.
- **Console, Game Window, Action Bars e Reset (13-28):** seguir `docs/funcionalidades/opcoes-interface/roteiro-teste.md`. O golpe do 0x93 tipo 3 depende do servidor.
- **HUD (13-29):** seguir `docs/funcionalidades/hud/roteiro-teste.md`.
- **Analisadores (ainda sem roteiro, 13-25):** hunt curta com o Canary, conferindo:
  - Raw XP comparado com XP (deve diferir com bônus ativo, depois de 13-5);
  - Impact (dano e cura);
  - Input (dano recebido com nome do atacante);
  - Supply/Loot (0xCE e 0xCF);
  - Drop Tracker e Kill Tracker (0xD1);
  - Party Hunt com dois personagens: reset pelo líder, troca do tipo de preço e atualização logo depois de uma mudança de membros (por causa de 13-7).
- **Ainda a conferir campo a campo (13-30):** as 3 listas e o reset conjunto em Hotkeys, o gauge e a ajuda em Loot/Supply, e no Drop Tracker "tracked since", a hora do drop e "Track New Item".
