---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Design system: componentes base Tibia*, cores, fontes, molduras e janelas

Este documento é só análise: nenhum código foi alterado. A conferência foi feita lendo o código do OTClient e os QML oficiais extraídos do client.exe 15.40 (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`) e as imagens do `graphics_resources.rcc`. Nada foi testado em jogo. A área não tem pacotes de rede: é só interface.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 15-3 | corrigido em 2026-12-17 (offline) | SpinBox sem formatação: texto inválido volta ao anterior; com foco, número acima do máximo é recusado (como o `IntValidator`) e abaixo do mínimo espera 250 ms ou a perda de foco. |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 15-1 | feito em 2026-12-18 (offline) | Tooltip pelo `Tooltip.qml`: 500 ms com o mouse parado (`&tooltip-delay`), acima do ponto e puxado para caber, some ao mexer e ao apertar, quebra em 442 px; estilos `TibiaTooltip`/`TibiaTooltipBox`; `TibiaGuiHelp` com atraso 0; texto cortado sem dica própria vira dica. |
| 15-2 | parcial: feito em 2026-12-18 (offline) | `TibiaDialog` marca `&dragByHeader` e só arrasta pela faixa de 17 px (`UIWindow:canDragFrom`); `WindowHigh` desliga. Tokens `&dialog-max-width` 1000 e `&dialog-max-height` 630 e o corte por `&limitToDialogMax` prontos, **não ligados** no `TibiaDialog`: o Market (1000 x 645) seria cortado. |
| 15-4 | parcial: feito em 2026-12-18 (offline) | Telas oficiais migradas por grupos (lista no "Resultado da Fase 4" do README). **Adiados:** a base `Label`/`FlatLabel`/`GameLabel` de `10-labels.otui` (muda de uma vez as telas não migradas), módulos de desenvolvimento e `mods/` (`game_bot` com 163 `Label`), `game_shop` (loja de OTServ). |
| 15-5 | parcial: feito em 2026-12-18 (offline) | Elide por largura no motor (`text-elide`, `setTextElide`/`isTextElide`/`isTextElided`), ligado em `TibiaButton`, `TibiaTableCell` e na variante `TibiaTextElide`; `getTextSize` mede o texto inteiro. **Ficou:** o `TibiaText` base (346 usos a conferir com captura). |
| 15-6 | feito em 2026-12-18 (offline) | `TibiaContextMenuEntry`/`CheckEntry` de 16 px com `entry-spacing` 3 no `PopupMenu` (padding 4); `TibiaContextMenuShortcut` e `TibiaContextMenuSeparator`; saíram as alturas 18 a 21 dos menus antigos; separadores próprios dos menus trocados pelo componente. |
| NOVO-1 | feito em 2026-12-18 (offline) | Sem o mínimo de 190: largura = recuo + texto + 40 + atalho + 2 + moldura (`UIPopupMenu:getEntryWidth`). |
| 15-7 | feito em 2026-12-18 (offline) | Sem passo da tela, a barra que move uma área anda 20 px na roda e na seta (`&scrollbar-step`, `UIScrollArea.usePixelStep`). |
| 15-8 | feito em 2026-12-18 (offline) | `setOptionEnabled`, `setOptionTooltip`, `setPopupMaxHeight`; lista acima de 400 px (`&combobox-popup-max-height`) rola; a roda pula as desativadas; com `menu-scroll` vale a altura da tela, limitada ao máximo. |
| 15-12 | refutado em parte; adiado em parte | As tiras `checkbox.png` e `checkboxcircle.png` são pixel a pixel as imagens oficiais de `skin/classic` (conferido com PIL) e os componentes já usam um quadro por estado. As imagens não oficiais sem uso em `data/images/ui` ficam para a Fase 5 (com 15-9 a 15-11). |
| 15-16 | feito em 2026-12-18 (offline) | `html.css`: texto `$text-dialog`; `button` com `padding: 5 5`, mínimo 43 x 20, `--text-align` centralizado e `$button-text`; `input` de 16 px e desativado em `$text-disabled`; checkbox e radio de 12 x 12; link em `$font-default` (sublinhado pendente: falta a fonte). |
| 15-17 | feito em 2026-12-18 (offline) | `design-visual.md`: o padrão é `TibiaDialog`/`TibiaMainDialog` (`NewMainWindow` é o legado); paddings e listas corrigidos; `DarkField` com `$frame-sunken-dark`/`-light`, `$font-default` e `$text-dialog`. |
| 15-18 | parcial: feito em 2026-12-18 (offline) | Hex trocados por tokens nas telas migradas e nos estilos globais (`10-windows`, `30-messageboxes`, `10-progressbars`, `15-boxes`); tokens novos `$frame-sunken-dark`/`-light` e `&list-selection-overlay`. **Ficam:** hex sem token oficial (com comentário) e as cores de dados em Lua (`game_wheel`, `game_healthcircle`, `gamelib`, `corelib`), numa rodada própria. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 15-9 | parcial: feito em 2026-12-18 (offline) | 31 estilos sem uso apagados e `20-tables.otui` no backup. Ficam `WindowHigh`, `ActionAssignWindow` e `ProgressRect` (a suíte `fase4_componentes_base` os testa) e `TabBarQtVertical*` (citados em `custom.css`). |
| 15-10 | feito em 2026-12-18 (offline) | A cópia repetida dos cinco estilos de `30-statsbar.otui` saiu; ficou a que já valia. |
| 15-11 | parcial: feito em 2026-12-18 (offline) | Tokens duplicados fora; `0-vars.otui` com 5 variáveis; `global_alias_test.otui` no backup; criados os tokens que a Fase 4 deixou em aberto (cooldown, Lens Help, tutorial, Dawnport e XP Analyser). Ainda sem token: `searchDelay` e as fontes tight e infoBanner. |
| 15-12 | parcial: feito em 2026-12-18 (offline) | 64 imagens sem uso e 2 arquivos de partículas no backup. Ficaram as de nome montado em código (`button-store-storexp-*`, `slider-button*`, `container-browse-*` e outras). |

## 1. Resumo

O design system está bem adiantado. A paleta e os `textColors` do `TibiaStyle.qml` estão completos e com os valores certos em `data/styles/0-tokens.otui`. Cerca de 70 componentes `Tibia*` existem com o nome e as imagens oficiais. Molduras, separadores, barras, tabelas, abas, combo, spinbox, slider e diálogo já são herdados também pelos nomes antigos.

O que falta está concentrado em quatro pontos:

- **Comportamento dos componentes base**: o tooltip aparece na hora e segue o mouse; o diálogo arrasta por qualquer ponto; o spinbox corrige o valor a cada tecla e tem um `setText(nil)`; a barra de rolagem anda 1 px por clique e por giro da roda.
- **Estilos antigos de OTServ ainda em uso**: `Label` (111 usos em modules) com fonte `verdana-11px-antialised` e cor `#dfdfdf`; menus de contexto com alturas e atalho fora do `ContextMenuTemplate`; o `html.css` contradiz os componentes nas telas HTML.
- **Componentes oficiais que não existem**: moldura de 3 px vazada, `DialogHeaderCrest`, `TibiaMouseShield`, `TibiaBreathingHighlight`, `TibiaTimePicker` e outros, além de elide (`...`) por largura com dica.
- **Limpeza**: cerca de 25 estilos sem uso, bloco duplicado em `30-statsbar.otui`, tokens declarados duas vezes, arquivo de teste carregado no cliente e imagens que não vêm do rcc.

Números da verificação: **20 confirmados** (dois com correção de detalhe), **0 refutados**, **6 incertos** (itens de cobertura e um subponto do tooltip), **2 novos**.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| TibiaStyle (tokens) | parcial | `data/styles/0-tokens.otui` | Paleta e textColors certos. Faltam tooltipDelay 500, searchDelay 250, scrollBarMinHeight 38, dialogMaxWidth/Height (1000/630), fontes tight/link/infoBanner e outros. 5 tokens declarados duas vezes (15-11). |
| TibiaDialog | parcial | `data/styles/components/dialog.otui:12-35`; `modules/corelib/ui/uiwindow.lua:35-55` | Moldura, título, recuo 29/16, Enter/Esc iguais. Arrasta por qualquer ponto; sem limite de tamanho, flagCaption, X com mouse shield, redimensionar (15-2). |
| TibiaDialogFrameWithCaption | completo | `data/styles/components/dialog.otui:12-27` | Parte do TibiaDialog. |
| TibiaDialogTabBar | completo | `data/styles/components/tabbar.otui`; `modules/corelib/ui/uidialogtabbar.lua` | Testado só offline. |
| DialogHeaderDragon | completo | `data/styles/components/dialog.otui` (TibiaDialogHeaderDragon) | |
| DialogHeaderCrest | falta | imagem usada à mão em `modules/game_lootsplitter/lootsplitter.otui:11`, `modules/game_tutorial/template/world_awaits.otui:15` | 15-13. |
| TibiaButton | parcial | `data/styles/components/button.otui:16-44` | Ícone não desce ao apertar, um som só, sem elide (15-19, 15-5). |
| TibiaIconButton / TibiaIconSelectionButton / TibiaAutorepeatIconButton | completo | `data/styles/components/iconbutton.otui`, `iconselectionbutton.otui` | |
| TibiaCheckBox / TibiaRadioButton | parcial | `data/styles/components/checkbox.otui:11`, `radiobutton.otui:12` | Usam tiras montadas (`checkbox.png`, `checkboxcircle.png`) em vez dos PNGs de `skin/classic` (15-12). |
| TibiaComboBox | parcial | `modules/corelib/ui/uicombobox.lua` | Sem item desativado, dica por item e limite de 400 px (15-8). |
| TibiaSlider / StyledSlider / MenuSlider | completo | `data/styles/components/slider.otui`, `menuslider.otui` | |
| TibiaSliderNonLinear | parcial | `modules/game_npctrade/controllers/npc_trader.lua` | Só dentro da tela de NPC. |
| TibiaSpinBox / TibiaIntField | com erro | `modules/corelib/ui/uispinbox.lua:76-155` | 15-3. Não há IntField solto. |
| TibiaTextField | parcial | `data/styles/components/textfield.otui:12-36` | Sem menu de botão direito (15-14). |
| TibiaTextSearchField | parcial | `data/styles/components/textfield.otui:43-70` | Sem atraso de 250 ms nem limite de 255 (15-15). |
| TibiaTextArea | completo | `data/styles/components/textfield.otui` | |
| TibiaTextInput | falta | — | Uso pequeno (lista branca/negra). |
| TibiaTextEdit | verificar | só citado em `modules/game_store/style/ui.otui:1` | Não conferido. |
| TibiaText / TibiaTextBase | parcial | `data/styles/components/text.otui` | Cores certas; sem elide por largura nem dica de texto cortado (15-5). |
| TibiaClickableLink | completo | `data/styles/components/text.otui` | |
| TibiaScrollBar | parcial | `modules/corelib/ui/uiscrollbar.lua:170` | Passo padrão 1 px; sem cornerFiller (15-7). |
| TibiaScrollView | completo | `data/styles/components/scrollview.otui`; `modules/corelib/ui/uiscrollarea.lua` | |
| TibiaTabBar / TibiaTabButton | completo | `data/styles/components/tabbar.otui` | |
| TibiaTabCaption | parcial | `modules/game_console/console.otui` | Só no console. |
| TibiaTableView | completo | `data/styles/components/tableview.otui`; `modules/corelib/ui/uitableview.lua` | Algumas tabelas ainda feitas à mão. |
| Molduras 1PixelDown / 2PixelUpFilled / WithCaption / 3PixelFilled / 4Pixel | completo | `data/styles/components/frame.otui:10-114` | |
| TibiaFrame3Pixel (vazada) / TibiaFrame8Pic | falta | só `TibiaFrame3PixelFilled` (`frame.otui:105`) | 15-13. |
| TibiaPanelWithCaption / Panel2PixelUpFilledWithCaption | completo | `frame.otui:171-210` | |
| Separadores, SunkenRectangle, SunkenPillLabel | completo | `frame.otui:36, 116-165`; `text.otui` | |
| Barras de progresso (Tibia/Double/OrangeToGreen/Segmented/Slim) | completo | `data/styles/components/progressbar.otui` | |
| TibiaProgressBarWrapAround, ProgressBarWithSplits, ArcProgressBar | parcial | `data/styles/30-statsbar.otui`, `modules/game_anniversary`, `modules/game_healthcircle` | Feitos dentro de uma tela, não como componente. |
| SlimProgressbarRotated | verificar | `data/styles/30-statsbar.otui` | Não conferido. |
| TibiaGauge | completo | `data/styles/components/gauge.otui` | |
| Tooltip / TooltipBase | com erro | `modules/corelib/ui/tooltip.lua` | 15-1. |
| TooltipTemplate | completo | `data/styles/components/tooltiptemplate.otui` | |
| ContextMenuTemplate | parcial | `data/styles/components/contextmenu.otui`; `data/styles/20-popupmenus.otui`; `modules/corelib/ui/uipopupmenu.lua` | 15-6 e NOVO-1. |
| MenuWithSubMenu | verificar | `modules/client_options/options.otui` | Área das Opções. |
| TibiaMenuOptionCheckBox | completo | `data/styles/components/menuoptioncheckbox.otui` | Usa a tira montada como ícone (15-12). |
| TibiaColorButton / ColorSelectionGrid / DatePicker / ClampSelection / DisabledOverlay / RectangleHighlight | completo | `data/styles/components/` | ClampSelection em `frame.otui:271`. |
| TibiaTimePicker, TibiaMouseShield, TibiaBreathingHighlight, TibiaRadiusedSemiTranspartentRectangle | falta | — | 15-13. |
| GoldenHighlightTibiaTextDecorator, DynamicallyLoadedMultiImage, TibiaClickableText | falta | — | Nenhum QML os usa; prioridade baixa. |
| TibiaSplitView, AreaCaptionTemplate | verificar | — | Talvez criados pelo C++ do oficial. |
| TibiaSidebarPanel / TibiaSidebarWidget / TibiaKeyValueRowLayout | completo | `data/styles/components/sidebarpanel.otui`, `sidebarwidget.otui`, `keyvaluerow.otui` | |
| InfoBanner | completo | `modules/game_notifications/controllers/infobanner.lua` | Sem a fonte infoBannerCaptionFont. |
| Estilos antigos | parcial | `data/styles/10-*.otui`, `20-*.otui`, `30-statsbar.otui` | 15-4, 15-9, 15-10. |
| Imagens fora do rcc | parcial | `data/images`, `modules/*/images` | 15-12. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 15-1 | divergente | Tooltip aparece na hora, segue o mouse abaixo e à direita, não some ao clicar, cores escritas no arquivo **[Fase 4: feito em 2026-12-18 (offline)]** | `Tooltip.qml` l.12-18 (delayInMs 500, hideOnPositionChange), l.21-29 (fica acima do ponto), l.42 (some ao apertar); `TibiaStyle.qml` l.189-194, 411 | `modules/corelib/ui/tooltip.lua:5-10, 24-47, 89-111, 196-219` | média | M | não |
| 15-2 | divergente | Diálogo arrasta por qualquer área vazia, não só pela faixa de 17 px; sem limite 1000x630 **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `TibiaDialog.qml` l.266-285 (mouseAreaDrag com height dialogHeaderLineHeight); `TibiaStyle.qml` l.241-254 | `modules/corelib/ui/uiwindow.lua:35-55` | média | P | não |
| 15-3 | erro | Spinbox: `self:setText(number)` com `number` nil e correção a cada tecla **[Fase 1: corrigido em 2026-12-17 (offline)]** | `TibiaIntField.qml` (timer searchDelay 250, selectAll ao focar) | `modules/corelib/ui/uispinbox.lua:6-7, 130-151` (l.141) | média | P | não |
| 15-4 | divergente | `Label`, `FlatLabel`, `GameLabel` com fonte e cor de OTServ; 111 usos de `Label` em modules **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `TibiaTextBase.qml` (defaultTextFont); `TibiaStyle.qml` white5 #C0C0C0, grey3 #707070 | `data/styles/10-labels.otui:1-23`; `data/styles/0-vars.otui:2,15-16` | média | M | não |
| 15-5 | falta | Sem elide por largura e sem dica quando o texto é cortado **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `TibiaTextBase.qml` l.14; `TibiaText.qml` l.23 | `src/framework/ui/uiwidgettext.cpp:226-232` (só corte por número de caracteres) | média | M | não |
| 15-6 | divergente | Menu de contexto: linha de 21/20/19 px, realce sem vão, atalho em fonte de OTServ **[Fase 4: feito em 2026-12-18 (offline)]** | `ContextMenuTemplate.qml` l.9-44; `TibiaStyle.qml` l.183-185 | `data/styles/20-popupmenus.otui:2-89`; `data/styles/components/contextmenu.otui:13-40` | média | M | não |
| 15-12 | divergente | Tiras de checkbox/radio montadas em vez dos PNGs oficiais; imagens sem uso e não oficiais em `data/images/ui` **[Fase 4: refutado em parte; adiado em parte]** **[Fase 5: parcial]** | rcc `images/skin/classic/checkbox-*.png`, `radiobutton-*.png` | `data/styles/components/checkbox.otui:11`, `radiobutton.otui:12`, `contextmenu.otui:35`, `menuoptioncheckbox.otui:17` | média | M | não |
| 15-20 | teste_pendente | Migrações do design system testadas só offline | — | `docs/projeto/auditoria-design-system-2026-12-12.md` §3 | média | M | sim |
| 15-7 | divergente | Barra de rolagem anda 1 px por clique de seta e por giro da roda quando a tela não define o passo **[Fase 4: feito em 2026-12-18 (offline)]** | `TibiaScrollBar.qml` l.12-16 (stepSize 20 px) | `modules/corelib/ui/uiscrollbar.lua:170, 345-360`; `modules/corelib/ui/uiscrollarea.lua:257-292` | baixa | P | não |
| 15-8 | falta | ComboBox sem item desativado, sem dica por item, sem limite de 400 px **[Fase 4: feito em 2026-12-18 (offline)]** | `TibiaComboBox.qml` l.11-16 | `modules/corelib/ui/uicombobox.lua:11, 129-140` | baixa | P | não |
| 15-9 | existe_nao_usado | Cerca de 25 estilos antigos sem uso **[Fase 5: parcial]** | — | `data/styles/10-buttons.otui`, `10-labels.otui`, `10-progressbars.otui`, `10-windows.otui`, `20-tabbars.otui`, `20-tables.otui`, `20-popupmenus.otui` | baixa | P | não |
| 15-10 | otimizacao | Cinco estilos definidos duas vezes em `30-statsbar.otui` **[Fase 5: feito em 2026-12-18 (offline)]** | — | `data/styles/30-statsbar.otui:1-195` e `860-1052` | baixa | P | não |
| 15-11 | melhoria | Tokens duplicados, tokens oficiais faltando, `0-vars.otui` e `global_alias_test.otui` carregados **[Fase 5: parcial]** | `TibiaStyle.qml` l.189-254, 411 | `data/styles/0-tokens.otui:141-150, 229-231, 310-312`; `modules/client_styles/styles.lua:3, 29` | baixa | P | não |
| 15-13 | falta | Componentes oficiais sem equivalente (Frame3Pixel, DialogHeaderCrest, MouseShield, BreathingHighlight, TimePicker, RadiusedSemiTranspartentRectangle, TextInput) | QMLs de mesmo nome | sem arquivo em `data/styles/components/` | baixa | M | não |
| 15-14 | divergente | Campo de texto sem menu de botão direito (copiar, colar) | `TibiaTextField.qml` (MouseArea RightButton) | `modules/corelib/ui/uitextedit.lua`; `src/framework/ui/uitextedit.cpp` (nenhum RightButton) | baixa | M | não |
| 15-15 | melhoria | Campo de busca sem atraso de 250 ms nem limite de 255 | `TibiaTextSearchField.qml`; `TibiaStyle.qml` l.230 | `data/styles/components/textfield.otui:43-70` | baixa | P | não |
| 15-16 | divergente | `html.css` contradiz o design system (cor white, padding do botão, input de 20, link azul, radio como checkbox) **[Fase 4: feito em 2026-12-18 (offline)]** | `TibiaStyle.qml` textColors.Dialog, textFieldHeight 16; `TibiaRadioButton.qml` | `data/styles/html.css:2-60, 304-306`; `src/framework/html/htmlmanager.cpp:320-345` | baixa | M | não |
| 15-17 | erro | Guia `design-visual.md` manda usar NewMainWindow e chama MainWindow de legado; DarkField com cores escritas **[Fase 4: feito em 2026-12-18 (offline)]** | — | `docs/praticas/design-visual.md:25, 62`; `data/styles/10-windows.otui:1-12`; `data/styles/15-boxes.otui:16-28` | baixa | P | não |
| 15-18 | melhoria | Migração das telas incompleta (440 cores hex em .otui de modules) **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `TibiaStyle.qml` defaultTextFont, textColors | `docs/projeto/auditoria-design-system-2026-12-12.md` §10; `data/styles/10-progressbars.otui:1-13` | baixa | G | não |
| 15-19 | divergente | Ícone do TibiaButton não desce ao apertar; um som só; TibiaImageButton desce 2 px em y | `TibiaButton.qml` l.68-75, l.98-104 | `data/styles/components/button.otui:26-32, 101-108` | baixa | M | não |
| NOVO-1 | divergente | Menu de contexto com largura mínima de 190 px **[Fase 4: feito em 2026-12-18 (offline)]** | `ContextMenuTemplate.qml` l.13, 64-102 (largura = maior entrada + margens, sem mínimo fixo) | `modules/corelib/ui/uipopupmenu.lua:123` (`math.max(190, ...)`) | baixa | P | não |
| NOVO-2 | existe_nao_usado | O motor já tem corte com `...` por número de caracteres, usado só numa tela | — | `src/framework/ui/uiwidgettext.cpp:210-232, 363-366`; único uso em `modules/client_serverlist/serverlist.otui:26` | baixa | P | não |

Correções de detalhe feitas na verificação:

- **15-5**: o auditor disse que o motor não tem elide. Tem um corte simples: `text-overflow-length` e `text-overflow-character` cortam pelo número de caracteres e põem `...`. Não serve como elide oficial, que corta pela largura em pixels. O achado continua valendo.
- **15-9**: `PopupScrollMenuButton`, `PopupScrollMenuSeparator` e o estilo `PopupScrollMenu` não têm uso (o combo usa `TibiaComboBoxPopupScrollMenu`). Mas `PopupScrollMenuShortcutLabel` é usado por `UIPopupMenu:addText` (`modules/corelib/ui/uipopupmenu.lua:131`): não apagar esse. `Table`/`TableRow` também não têm uso (a tabela nova usa `TibiaTableRow`), mas a classe Lua `UITable` segue em uso.
- **15-12**: a linha do contextmenu é a 35 (não 34). O `TibiaMenuOptionCheckBox` usa a tira como `icon-source` (l.17), não como `image-source`.
- **15-1**: o texto simples oficial também quebra linha: sem `maxWidth`, o limite é a largura da janela. A fonte do OTClient (`Verdana Bold-11px-new`) talvez seja escolhida de propósito pela linha de 13 px (ver Incertos).
- **15-4**: `game_shop` tem 8 usos de `Label` (o auditor disse 7).

### Detalhe dos achados de severidade média

**15-1 Tooltip.** No oficial, o tooltip espera 500 ms parado, aparece acima do ponto do mouse (y menos a altura), se ajusta para caber na janela, some quando o mouse se mexe ou um botão é apertado, e volta depois do atraso. No OTClient, `g_tooltip.display` mostra na hora (fadeIn de 100 ms) e `moveToolTip` acompanha o mouse 11 px abaixo e à direita. As cores e a margem estão escritas em `tooltip.lua:5-10`, enquanto os tokens `$tooltip-*` (`0-tokens.otui:266-269`) não são lidos. Correção: um timer de 500 ms em `onWidgetHoverChange`, posição acima do cursor, esconder em `onMousePress`, ler os tokens e quebrar o texto em `tooltip-restricted-width` quando o widget pedir.

**15-2 Arrastar o diálogo.** `UIWindow:onDragEnter` aceita arrastar a partir de qualquer ponto da janela que não esteja coberto por um filho. Correção: em `onDragEnter`, aceitar só quando `mousePos.y - self:getY()` for menor que `$dialog-header-line-height` (17), nos diálogos `TibiaDialog`. Os limites de 1000x630 e o X com mouse shield podem ficar para depois.

**15-3 Spinbox.** Em `uispinbox.lua:141`, fora do modo formatado, um texto que não vira número (por exemplo `12,`, já que a vírgula é aceita) chama `self:setText(number)` com `number` nil. Além disso, cada tecla corrige na hora: com mínimo 10, digitar `1` vira `10` antes de chegar a `15`. Correção: trocar por `self:setText(oldText)`, aceitar texto vazio ou fora dos limites enquanto o campo tem foco e corrigir só após 250 ms ou ao perder o foco, como o `TibiaIntField`.

**15-4 Label antigo.** A base `Label` usa `$var-font` (verdana-11px-antialised) e `$var-text-color` (#dfdfdf). O texto oficial é Verdana 11 negrito #C0C0C0 (desativado #707070). Toda tela que usa `Label` sem fonte e cor próprias sai com o visual de OTServ. Correção: apontar `Label` para `$font-default` e `$text-dialog` (com `$disabled` em `$text-disabled`) e conferir as telas afetadas com captura, ou migrar as telas para `TibiaText`.

**15-5 Elide.** O motor só corta por número de caracteres. Para igualar o oficial, falta um modo de corte pela largura (no C++ de `uiwidgettext.cpp`, usando a largura medida pela fonte), com o texto inteiro como dica quando cortado. Depois, ligar esse modo em `TibiaText`, `TibiaButton` e nas células de tabela.

**15-6 Menu de contexto.** `PopupMenuButton` declara `height: 18` e `size: 0 21` (vale 21); `GameMenuButton` usa 20 e `StatusBarMenuButton` 19. O oficial usa linha de 16 px com 3 px entre linhas e realce só nos 16 px. O atalho (`PopupMenuShortcutLabel`) herda `Label` em verdana-11px-antialised, sem contorno. Correção: uma altura única no componente (16 + espaço), atalho com `$font-outline` e a cor da entrada, separador com 3 px abaixo.

**15-12 Imagens.** Os componentes de checkbox, radio e entrada marcável do menu usam tiras montadas pelo projeto, enquanto o rcc tem os seis PNGs de `skin/classic` (`checkbox-unchecked`, `-checked`, `-checked-disabled` e os de radiobutton). Correção: usar as imagens oficiais por estado (`$checked`, `$disabled`), apagar as tiras quando nada mais as usar e listar as imagens de `data/images/ui` sem referência para remoção.

**15-20 Teste em jogo.** Todo o trabalho do design system (componentes, migrações, 37 suítes) foi testado offline com capturas. Falta passar o roteiro do §3 de `docs/projeto/auditoria-design-system-2026-12-12.md` em jogo.

## 4. Incertos (o que falta para confirmar)

- **Fonte do tooltip (subponto de 15-1)**: o oficial usa `defaultTextFont` com linhas de 13 px. O OTClient usa `Verdana Bold-11px-new`, que pode ser a mesma fonte com linha de 13 px. Falta comparar as duas fontes em captura.
- **TibiaTextEdit**: só citado em `modules/game_store/style/ui.otui:1`; falta ler o QML (12 linhas) e decidir se precisa de componente.
- **SlimProgressbarRotated**: falta comparar com as barras verticais de `data/styles/30-statsbar.otui`.
- **TibiaSplitView e AreaCaptionTemplate**: nenhum QML os usa pelo nome. Falta procurar no decompilado do client.exe se o C++ os cria (janela do jogo, nome da área ao entrar).
- **MenuWithSubMenu**: citado só nas Opções; conferir na auditoria das Opções.
- **Filtro de caracteres do campo de texto (15-14)**: o oficial troca caractere fora de Latin-1 por `?`. Falta ler o C++ do `UITextEdit` para saber se o OTClient faz algo parecido.

## 5. Refutados

Nenhum. Todos os achados do auditor foram confirmados no código e nos QML (dois com correção de detalhe, descrita na seção 3).

## 6. Testes pendentes em jogo

- Tooltip: tempo até aparecer, posição, sumir ao clicar e ao mover o mouse (depois da correção de 15-1).
- Arrastar diálogos só pelo título; diálogo não sai da tela.
- Spinbox (NPC trade, Market, Stash): digitar valores abaixo do mínimo e acima do máximo, apagar tudo, digitar vírgula.
- Rolagem por clique de seta e pela roda em listas sem `scroll-bar-step` declarado.
- Menu de contexto do mapa, do inventário e da barra de status: altura das linhas, atalho, largura mínima.
- Checkbox e radio com as imagens oficiais: marcado, desmarcado, desativado, letras g/p/y no texto de 12 px.
- Telas HTML (Forge, NPC trade, Compendium, modal dialog, tutorial): cor do texto, botão pressionado, campo desativado, links, radio.
- Roteiro completo do §3 de `docs/projeto/auditoria-design-system-2026-12-12.md`.
