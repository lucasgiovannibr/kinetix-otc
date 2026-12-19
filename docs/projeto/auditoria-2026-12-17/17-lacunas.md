---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: lacunas entre áreas

Este documento é só análise: nenhum código foi alterado. Ele confere se as áreas 01 a 16 cobriram tudo o que o
cliente oficial 15.40 tem: as 397 telas e componentes QML de
`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`, os opcodes dos dois sentidos de
`opcodes_servidor_para_cliente.csv` e `opcodes_cliente_para_servidor.csv` (a matriz de opcodes tem os mesmos
códigos que os dois `.csv`) e os comportamentos que aparecem no QML sem tela nem pacote próprio (teclas e
animações). Cada lacuna foi auditada aqui, lendo o `.txt`/`.json` oficial de `pacotes 1540` ou o QML e
procurando o equivalente em `src/` e `modules/`. Nada foi testado em jogo nem offline.

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| L-1 | feito em 2026-12-18 (offline) | Animação de destaque do botão Store (`button-store-animation.png` do rcc, sequência do `ButtonHighlightAnimation.qml`). O gatilho oficial não foi achado: ligado ao `isNew` do 0x19, `ASSUMED(15.40)`. |
| L-3 | adiado | Não confirmado de que pacote vêm as linhas de origem (`statBlockData.sources`): o 0xA1 oficial não as traz e o Skills não pede o 0xDA. Conferir no `client.exe` antes; se for o 0xDA, ver o que o Canary manda (Fase 3). |
| L-4 | feito em 2026-12-18 (offline) | Escape na tela de login apaga a senha, e o e-mail quando Remember Email está desmarcado (`EnterGame.clearLoginMask`). |
| L-5 | feito em 2026-12-18 (offline) | Borda pulsante nas colunas Active/Upcoming do Calendário (2 s para cada lado, 10 vezes, cor de #00000000 a branco) quando há evento novo hoje (`ASSUMED(15.40)`). Feito no módulo, porque o design system não tem `TibiaBreathingHighlight`. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| L-3 | adiado | O pacote das linhas de origem não foi achado: o 0xA1 não as traz; o 0xDA tipo 0xd tem listas {string16, double} que parecem origens, mas falta ligar no `client.exe` o `widgetController.offenceStats/defenceStats` (`skillswidget.qml`) ao leitor `140665ab0`. Só entra com o pacote confirmado. |

## 1. Resumo

- **Método.** Para cada QML e cada nome de opcode, procurei o nome nas listas de itens das 16 áreas e no texto
  dos 16 documentos. Os itens cobertos por faixa ("0x65-0x6D GO*", "0xDC-0xDF VIP", "0xA3-0xA8 party",
  "BountyTask*", "WeeklyTask*", "StatusBar*", "CharacterTradeDialog e auxiliares") contam como cobertos.
- **Opcodes.** Só **2** ficaram sem área: **0xA9 RESTINGAREASTATE** (s→c) e **0x8C LOOK** (c→s). O 0x8C escapou
  porque só o 0x8D LOOKATCREATURE foi listado, e o 0xA9 porque a área 10 listou o Daily Reward sem as áreas de
  descanso (a área 11 tratou só o 0xA9 DISBANDPARTY, do outro sentido). Os dois estão **completos**.
- **Telas.** 115 QML não aparecem com o nome no texto de nenhum documento. Destes, cerca de 80 estão nas listas
  das áreas por outro nome ou por faixa, ou são peças internas de uma tela já auditada. Sobraram **17 lacunas**
  de fato, auditadas na seção 3. As que importam:
  - **falta:** a animação de destaque do botão da Store (`ButtonHighlightAnimation`); o Escape na tela de login
    (`clearLoginMask`); as partes animadas do tutorial (já contadas em 14-21 e 14-22).
  - **parcial:** as linhas de origem dos valores de combate (`CharacterCombatStatBlock`: "from", "against",
    "for") nas Skills e na Cyclopedia; o destaque pulsante do dia de evento no Calendário do login.
  - **completo, sem citação em nenhuma área:** presets de outfit, estilos da barra de status, seção
    Mostrar/Ocultar barras de ação, barras segmentada e laranja-verde, Unjustified Points, componente de texto
    genérico.
- **Comportamentos sem tela nem pacote.** Tab e Shift+Tab nas barras de abas: **completo** em 5 das 7 janelas
  (as outras 2 não existem). Enter e Escape padrão em todo `TibiaDialog`, setas nos sliders e na tabela de
  White/Blacklist: **verificar**.

Números: **2** opcodes e **17** grupos de telas ou comportamentos auditados. Resultado: **2 falta, 2 parcial,
9 completo, 4 verificar**, e mais 1 falta que já estava contada em outra área.

## 2. Cobertura dos opcodes sem área

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0xA9 RESTINGAREASTATE (s→c): `bool` | completo | `src/client/protocolgameparse.cpp:5041-5049`; `modules/game_healthcircle/statusiconbar.lua:632-633`; `modules/game_rewardwall/game_rewardwall.lua:774`; `modules/gamelib/specialconditions.lua:85` | Lê 1 byte, como o oficial (`pacotes 1540\servidor_para_cliente\outros\0xA9_RESTINGAREASTATE.txt`). O Lua testa `zone == 1`; o oficial lê `bool`, então um valor diferente de 0 e 1 daria resultado diferente (mesmo caso do N-1 da área 10; o Canary só manda 0 ou 1). O C++ ainda passa `state = 0` e `message = ""` fixos ao Lua, restos do formato antigo (L-2). |
| 0x8C LOOK (c→s): posição, `u16`, `u8` | completo | `src/client/protocolgamesend.cpp:513-521` | O `.txt` oficial (`cliente_para_servidor\outros\0x8C_LOOK.txt`, função `140684860`) mostra só `u16` e `u8` porque a posição é gravada por uma função auxiliar. É a mesma função do 0x9D GETTEXTFORREPORT, que o OTClient já monta igual (`protocolgamesend.cpp:523`). |

Os outros opcodes que a busca pelo nome não achou nos documentos estão cobertos por faixa: 0x66 a 0x68 (área 02,
"0x65-0x68"), 0x6F a 0x72 e 0x7C a 0x7F s→c (áreas 04 e 05), 0x8C a 0x95 s→c (área 02, linha 49), 0xBE/0xBF
(02), 0xD2 a 0xD4 (05), 0xDE (10), os GO*/ROTATE* (02 e 11), 0x77 a 0x80, 0x82 a 0x95 e 0x97 a 0x9E c→s (04 e
05), 0xA3 a 0xAC (05 e 11), 0xAE a 0xBA (08), 0xCC (04), 0xDA a 0xDF (05 e 10), 0xE3 e 0xE5 (08).

## 3. Cobertura das telas e componentes sem área

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| `ButtonHighlightAnimation.qml` no `StoreButton.qml:32-36` (Store) e no `VocationSelectionPopup.qml:450-455` | falta | `modules/game_mainpanel/mainpanel.lua:400-407` (só os selos New/Sale do 0x19) | O botão da Store pisca 3 vezes, com 5 s de pausa, quando `storeButtonController.highlighted` está ligado. Os quadros vêm do provedor `image://store-button-animation/0..9`. Não há nada parecido no OTClient (nenhuma ocorrência de `store-button-animation`). Falta descobrir o gatilho do `highlighted` e onde ficam os quadros no `.rcc` (L-1). |
| `CharacterCombatStatBlock.qml` (Skills `skillswidget.qml:110-152`; Cyclopedia `CharacterInfoDialog.qml:477-513`) | parcial | `modules/game_skills/skills.lua:32-36, 206, 1448-1454` | O OTClient mostra o total de cada valor de combate. O oficial mostra também as linhas de origem: `charinfo_statblock_from`, `_against` e `_for` ("+x% de ..."), com `alwaysShowSources`. Nenhuma ocorrência de origem ou de `statblock` em `modules/`. Falta conferir se o pacote (0xA1 ou 0xDA tipo de combate) já traz as origens (L-3). |
| Escape na tela de login (`gamewindow.qml:140-143` e `:93-99`, `clearLoginMask`) | falta | `modules/client_entergame/entergame.otui:14` (só `@onEnter`) | No oficial, Escape apaga a senha, e o e-mail também quando "lembrar e-mail" está desligado. O OTClient não trata Escape nessa tela (L-4). |
| Calendário do painel de login (`gamewindow.qml:814-880`: `TibiaCalendarDayCaption` e `TibiaCalendarDay` com eventos atuais e próximos, mais o `TibiaBreathingHighlight` de `newEventToday`) | parcial | `modules/client_bottommenu/bottommenu.lua:42-60, 418-452` | Atuais e próximos existem (`activeScheduleEvent:setDay({ today = true ... })`). Não há destaque pulsante quando um evento começa hoje: nenhuma ocorrência de `breath`/`newEventToday` (L-5). A área 01 marcou a barra inferior como parcial só pela dica. |
| `TutorialWorldmapCombat.qml`, `TutorialWorldmapLoot.qml`, `TutorialMouseCursorAnimation.qml`, `TutorialOverlayMouseFilterTemplate.qml`, `TutorialOverlayMouseTrailAnimation.qml` | falta (já contado) | inexistente em `modules/game_tutorial` | São as peças das páginas animadas e dos overlays que a área 14 já registrou (14-21 e 14-22). Nada novo a abrir. |
| Presets de outfit: `OutfitPresetSelection.qml`, `OutfitPreviewPanel.qml`, `OutfitDialogLayout.qml` | completo | `modules/game_outfit/outfit.lua:1, 13, 19, 26, 437-460`; `outfitwindow.otui:1, 69, 144, 161` | Salvar, renomear, apagar e aplicar preset, célula escura para preset com peça que o jogador não tem (`outfit_preset_outfits_unavailable_tooltip`). A área 03 não citou os presets. O `OutfitPreviewPanel` também é usado pelo `ConfigureCreaturePodiumDialog`, que falta (áreas 02 e 03). Sem teste em jogo (verificar). |
| Estilos da barra de status: `StatusBarHealthMana*.qml` (Large, Default, Compact, Parallel, Sides), `StatusBarLeft/Right.qml`, `StatusBarSkill*.qml`, `TibiaProgressBarDoubleBars.qml` | completo | `modules/game_interface/widgets/statsbar.lua:20-69, 177, 242-291`; `modules/game_interface/widgets/verticalstatsbar.lua` | Os 4 estilos do `StatusBar.qml:81-132` existem, com as mesmas alturas por estilo, e a versão lateral existe. A área 03 deixou como "verificar" e mandou ver os documentos de HUD (`docs/funcionalidades/hud/analise.md`). |
| `OptionsPageActionBarsShowHideSection.qml` (usado em Action Bars e em Basic) | completo | `modules/client_options/data_options.lua:955-969, 1027`; `modules/client_options/styles/interface/actionbars.otui` | "All" mais as barras 1 a 3 de baixo, da esquerda e da direita. Conferir em jogo o estado `Disabled` das caixas de cada barra quando "All" está desmarcado (`OptionsPageActionBarsShowHideSection.qml:33`). |
| `GenericEnterTextDialog.qml` (pedido de texto aberto pelo C++, com `intOnly`, `maxInputLength` e `dialogWidth`) | completo por equivalente | `modules/corelib/ui/uiinputbox.lua:133-145` (`displayTextInputBox`, `displayNumberInputBox`, `displayInputBox`) | O oficial não abre esse diálogo por QML; quem chama é o motor. O OTClient tem o equivalente genérico. Falta conferir o visual contra o QML (94 linhas). |
| `TibiaProgressBarSegmented.qml` (Weapon Proficiency) e `TibiaProgressBarOrangeToGreen.qml` (Roda do Destino) | completo | `modules/game_proficiency/proficiency.lua:1750-1775, 1854`; `modules/game_wheel/classes/wheelclass.lua:845`; `data/styles/components/progressbar.otui` | Imagens oficiais `progressbar-green-large` e `progressbar-orange-large` em `data/images/bars/`. |
| `TibiaUnjustifiedPointsProgressBar.qml` e `TibiaUnjustifiedPointsSkull.qml` | completo | `modules/corelib/ui/uitibiaunjustifiedpoints.lua`; `data/styles/components/unjustifiedpoints.otui`; `data/images/ui/unjustified-points-*` | Mesmas texturas verde, amarela e vermelha e o mesmo "dent" da caveira. |
| `TibiaScrollBarHandle.qml`, `TibiaTiledImage.qml`, `Optimized1PixelBorderImage.qml`, `TibiaDirectionContainer.qml`, `TibiaTableViewRowDelegate.qml`, `TibiaCachedOutlineTextBase.qml`, `TibiaFrame4Pic.qml`, `TibiaFrame1PixelDownWithGuiHelp.qml` | completo por equivalente | `data/styles/components/scrollbar.otui`; `data/styles/components/frame.otui:10-210` | São peças internas. O motor do OTClient já tem o equivalente (imagem repetida, `image-border`, texto com contorno). As molduras e os painéis com título foram conferidos na área 15 (linhas 54 e 56). |
| `InfoBannerAnimation.qml` | completo | `modules/game_notifications/controllers/infobanner.lua` | A área 14 (linha 68) diz que tempos e animação estão iguais; as falhas são só de textos e tipos (14-14, 14-15). |
| `ImpactView.qml` | parcial (já contado) | `modules/game_analyser/styles/impact.otui` | Peça do ImpactWidget; depende do 0xCC tipo 1 (área 13, 13-1). |
| `InspectPlayerLayout.qml` | parcial (já contado) | `modules/game_inspect/` | Peça do InspectPlayerDialog e da Cyclopedia; ver 03-17 (tamanho e rótulos) e "só o próprio personagem". |
| `CharacterTradeItemPicker`, `CharacterTradeHighlightPicker`, `CharacterTradeAuctionEndDateTimePicker`, `CharacterTradeCharacterOverview`, `CharacterTradeNotifications`, `CharacterTradeHintText`, `CharacterTradeEnums` | completo | `modules/game_charactertrade/charactertrade.lua:6, 15-21, 37-44, 97-192` | A área 07 (linha 78) cobriu como "CharacterTradeDialog e auxiliares": parcial, só testado offline. Destaques (máximo 5), condições, textos de ajuda e fim do leilão existem. |
| `TibiaWhiteBlacklistTableView.qml` (setas para cima e para baixo, `:135-143`) | verificar | `modules/game_console/communicationwindow.otui` | A área 05 deu a janela como completa. Não conferi se as setas movem a seleção na lista. |

Peças que só pareciam lacunas, mas estão cobertas:

- `spelllistwidget.qml` é o mesmo arquivo que `SpellListSidebarWidget.qml` (263 linhas, iguais), auditado na área 12.
- `DeliveryTask*`, `MonsterKillTask*`, `WeeklyTasks*Panel`, `BountyTask*`, `PreferredMonsterSlot*` e
  `TaskRingPanelSection` entram em "BountyTask* / PreferredList / WeeklyTask*" e "TaskRingPanel" da área 10.
- `BossSlotNotActive`, `ConfiguredBossSlot`, `SelectBossView`, `BossTrackingWidget`, `BosstiaryUnlockProgress`,
  `CreatureUnlockProgress`, `MonsterSelectionPanel`, `SoulSealsDialog`, `HighscoreColumnContent`,
  `TibiaHouseActionButton`, `MagicalArchive*`, `MinimapPanel`, `MinimapMarker`, `TibiaMinimapRose`,
  `TibiaMapLayersSlider` e `EditMinimapMarkerDialog` estão na lista da área 08. O documento 08 fala deles em
  grupos ("Boss Slots", "Minimap") e não por nome de arquivo.
- `SkillWheelCorner`, `SkillWheelTileInformation`, `SkillWheelLargePerkInformation`,
  `ExaltationForgeConversionPanel`, `ExaltationForgeTransferPage`, `WeaponProficiencyReshapeDialog` e
  `WeaponProficiencyShapeOptionsDialog` estão na área 09; `ActionBarMultiActionExpandable` e
  `HorizontalActionBarContainer` na 12; `OptionsPageBattleSounds` e `OptionsPageUISounds` na 13; `TutorialEnums`
  na 14; os componentes `Tibia*` de base na 15; `OutfitAppearanceInstanceRenderer` e
  `RaceAppearanceInstanceRenderer` na 02.

## 4. Comportamentos do oficial sem tela nem pacote próprio

| Comportamento (evidência no QML) | Estado | OTClient | Nota |
|---|---|---|---|
| Tab e Shift+Tab trocam de aba, com som de botão (`TibiaDialogTabBar.qml:56-73`), desligados quando a página precisa do Tab (`needsTabNavigation`) | completo | `modules/corelib/ui/uidialogtabbar.lua:126`; usado em `game_cyclopedia`, `game_forge`, `game_social`, `game_taskboard`, `game_wheel` | O oficial usa a barra em 7 janelas. As outras duas, `NewsDialog` e `OutfitMemorialDialog`, não existem no OTClient (áreas 14 e 03). Conferir o som e o caso `needsTabNavigation` (campos de texto da Casa, `game_cyclopedia/tab/house/house.lua:1038`). |
| Enter e Escape padrão em todo `TibiaDialog` (`TibiaDialog.qml:246-250`: `defaultReturnAction`, `defaultCancelAction`) | verificar | `@onEnter` e `@onEscape` janela a janela (exemplo: `client_entergame/characterlist.otui:105-106`) | O oficial dá isso a todo diálogo pela base. No OTClient depende de cada `.otui`. Falta uma varredura das janelas sem `@onEscape` (L-6). |
| Escape na máscara de login (`gamewindow.qml:140-143`) | falta | `client_entergame/entergame.otui:14` | Ver L-4. |
| Setas esquerda e direita mudam o valor do slider (`TibiaSlider.qml:76-81`) | verificar | `modules/corelib/ui/uiscrollbar.lua` | Não achei tratamento de teclas na barra; conferir se o slider de volume e os das Opções respondem às setas. |
| Destaque pulsante do botão da Store (`StoreButton.qml:32-36`) | falta | — | Ver L-1. |

## 5. Achados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| L-1 | falta | Botão da Store sem a animação de destaque (3 piscadas, pausa de 5 s, quadros `store-button-animation/0..9`) **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\StoreButton.qml:7-8, 32-36`; `qml\ButtonHighlightAnimation.qml:7-50` | `modules/game_mainpanel/mainpanel.lua:400-407` | baixa | M | talvez (gatilho do `highlighted`) |
| L-3 | falta (verificar pacote) | Valores de combate sem as linhas de origem ("from", "against", "for") **[Fase 2: adiado]** **[Fase 3: adiado]** | `qml\CharacterCombatStatBlock.qml:16-19, 60-88`; `qml\skillswidget.qml:110-152`; `qml\CharacterInfoDialog.qml:477-513` | `modules/game_skills/skills.lua:32-36, 206, 1448-1454` | média | M | talvez |
| L-4 | falta | Escape na tela de login não limpa a senha nem o e-mail **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\gamewindow.qml:93-99, 140-143` | `modules/client_entergame/entergame.otui:14` | baixa | P | não |
| L-5 | falta | Calendário do login sem o destaque pulsante de "evento novo hoje" **[Fase 2: feito em 2026-12-18 (offline)]** | `qml\gamewindow.qml:877-879` (`TibiaBreathingHighlight`, `newEventToday`) | `modules/client_bottommenu/bottommenu.lua:42-60` | baixa | P | não |
| L-6 | verificar | Enter e Escape padrão não garantidos em todas as janelas | `qml\TibiaDialog.qml:246-250` | `.otui` dos módulos, janela a janela | baixa | M | não |
| L-2 | melhoria | 0xA9: o C++ passa `state = 0` e `message = ""` fixos ao Lua, e o Lua testa `== 1` em vez de `!= 0` | `servidor_para_cliente\outros\0xA9_RESTINGAREASTATE.txt` (`bool`) | `src/client/protocolgameparse.cpp:5041-5049`; `modules/game_healthcircle/statusiconbar.lua:632-633` | baixa | P | não |
| L-7 | verificar | Setas do teclado no slider e na tabela de White/Blacklist | `qml\TibiaSlider.qml:76-81`; `qml\TibiaWhiteBlacklistTableView.qml:135-143` | `modules/corelib/ui/uiscrollbar.lua`; `modules/game_console/communicationwindow.otui` | baixa | P | não |
| L-8 | teste pendente | Presets de outfit, seção Mostrar/Ocultar barras de ação e `GenericEnterTextDialog` existem, mas nenhuma área os conferiu nem testou | `qml\OutfitPresetSelection.qml`; `qml\OptionsPageActionBarsShowHideSection.qml:33`; `qml\GenericEnterTextDialog.qml:16-58` | `modules/game_outfit/outfit.lua:437-460`; `modules/client_options/data_options.lua:955-1027`; `modules/corelib/ui/uiinputbox.lua:133-145` | baixa | P | não |

## 6. Ordem sugerida

1. L-4 e L-2: pequenos, só Lua e uma limpeza de C++.
2. L-3: primeiro conferir no decompilado se o 0xA1 ou o 0xDA traz as origens; depois montar as linhas nas
   Skills e na Cyclopedia.
3. L-1 e L-5: achar os quadros da animação no `graphics_resources.rcc` (nunca recortar de print) e o gatilho do
   `highlighted`; o pulso do calendário pode reaproveitar o `TibiaBreathingHighlight` do design system
   (área 15).
4. L-6, L-7 e L-8: varredura de teclas por janela e um teste offline de presets e da seção Mostrar/Ocultar.
