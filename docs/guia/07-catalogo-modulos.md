# Catálogo de módulos

## Bibliotecas e base

| Módulo | Função |
|---|---|
| `corelib` | utilitários e classes de UI em Lua |
| `gamelib` | classes e constantes do jogo, protocolo de login |
| `modulelib` | `Controller`, `EventController` |
| `startup` | janela principal (tamanho, posição) |
| `updater` | atualização do cliente (só com `Services.updater`) |

## Cliente (`client_*`)

| Módulo | Função |
|---|---|
| `client` | carrega os demais módulos de cliente |
| `client_assets` | download automático de assets por versão |
| `client_styles` | fontes e estilos |
| `client_locales` | idiomas |
| `client_topmenu` / `client_bottommenu` | barras superior e inferior |
| `client_background` | fundo da tela de login |
| `client_options` | opções e keybinds |
| `client_entergame` | login, lista de personagens, criação de conta |
| `client_serverlist` | servidores salvos |
| `client_terminal` | terminal Lua |
| `client_debug_info` | estatísticas de desempenho |

## Jogo (`game_*`)

| Área | Módulos |
|---|---|
| Base | `game_interface` (tela principal), `game_features` (flags por versão), `game_things` (carrega assets) |
| Movimento e input | `game_walk`, `game_joystick`, `game_shortcuts` (mobile), `game_hotkeys` |
| Personagem | `game_healthinfo`, `game_healthcircle`, `game_skills`, `game_inventory`, `game_mainpanel`, `game_outfit`, `game_playermount`, `game_spelllist`, `game_cooldown`, `game_actionbar`, `game_unjustifiedpoints`, `game_playerdeath` |
| Combate e criaturas | `game_battle`, `game_partylist`, `game_creatureinformation`, `game_analyser` |
| Comunicação | `game_console` (chat), `game_textmessage`, `game_textwindow`, `game_viplist`, `game_modaldialog`, `game_notifications` |
| Itens e comércio | `game_containers`, `game_npctrade`, `game_playertrade`, `game_market`, `game_stash`, `game_depotsearch`, `game_quickloot`, `game_lootsplitter`, `game_inspect`, `game_store` (loja oficial), `game_shop` (loja custom via extended opcode) |
| Sistemas modernos | `game_cyclopedia`, `game_prey`, `game_forge`, `game_imbuing`, `game_imbuementtracker`, `game_wheel` (Wheel of Destiny), `game_proficiency`, `game_taskboard`, `game_blessing`, `game_rewardwall`, `game_highscore`, `game_social`, `game_questlog`, `game_tutorial`, `game_compendium` |
| Visual | `game_minimap`, `game_shaders`, `game_attachedeffects`, `game_paperdolls` |
| Moderação e suporte | `game_bugreport`, `game_ruleviolation` |
| Desenvolvimento | `game_htmlsample`, `game_soundDebug`, `dev_otui` |

A ordem de carregamento do jogo está em `modules/game_interface/interface.otmod`.

### Stash (`game_stash`)

- Janela 788x544 (grade de 20 colunas, células de 34px). Abre quando o servidor manda a lista (opcode 0x29), que volta também depois de cada retirada: filtros e rolagem são mantidos.
- O resto da interface fica bloqueado por uma camada invisível (`blockInterfaceBehind`, em `game_interface`), não por `lock()`, que deixaria os itens escuros.
- Só a ordenação é salva entre sessões (`stashSortOrder`).
- Tooltip: "NPC Buy Value" é o maior `buyPrice` em ouro dos assets; "Market Average Value" vem do pacote de preços (0xCD), entregue em `g_game.onItemsPrice` (tier 0). O maior fica verde.
- Filtro "Sell to X": só itens que o NPC compra.
- Ao fechar Market, Cyclopedia ou Manage Containers abertos pelo Stash, ele reabre com os mesmos filtros (usa a última lista recebida).
- Há uma só janela de quantidade, `openCountWindow` em `game_interface` (estilo `CountWindow`): "Move Items" em todo arraste de pilha e no "Stow", "Retrieve Items" no clique em um item do Stash (o Stash fica escondido enquanto ela está aberta).
- No menu do item, container tem só "Stow container's content"; os demais, só "Stow".
- Listas (`StashComboBox`): linhas de 17px, opção atual destacada, texto longo cortado com "...". Categorias são as presentes no Stash. "Sell To Value" usa o preço do NPC escolhido ou, sem NPC, o melhor.
- O menu "Stow" só aparece (cliente 1410+) quando o servidor libera o Stash: no Canary, com o personagem no piso em frente ao depósito.
- Quem decide o que pode ser guardado é o servidor.

### Depot (`game_containers` e `game_depotsearch`)

- O servidor marca o container do depot (byte "show search icon" do OpenContainer, `Container:hasDepotSearch()`). Nesses a barra tem só lupa, subir, minimizar e fechar (sem menu de ordenação e sem cadeado).
- Container travado (`isUnlocked() == false`: inbox, reward): ao arrastar algo sobre os itens, cursor `target-reject`, borda vermelha no slot e em volta da área; soltar não move nada. O item arrastado (\x60UIDragIcon\x60, global) é desenhado em 32px, 12px abaixo e à direita do cursor. O cadeado vale pelo estado do botão, não por \x60isDraggable\x60. Um `cycleEvent` de 30ms acompanha o arraste.
- Menu dos três riscos: 292x268, linhas de 19px. Nenhuma opção é desativada e os checkboxes são independentes. Com "Use Manual Sort Mode" (padrão do cliente, opção global) o título dos containers com menu fica `#c28400`. Containers do depot (pela lupa ou pelo nome) não têm menu nem cadeado. Escolher uma ordenação com "Sort Nested Containers" marcado pede confirmação (janela modal; "Do not show this dialog again!" grava `hideNestedSortWarning`). A ordenação (`sorting.lua`) pede ao servidor (extended opcode 224, "id:critério:desc:containersFirst:nested", resposta ok/denied/wait; no Canary, `Container::sortItems` e `data/scripts/creaturescripts/others/container_sort.lua`): ordena por qualquer critério, com o container cheio e as subbolsas (até 100). Sem resposta em 1,2s, o cliente move os itens de verdade, só no container clicado: o servidor põe o item movido no primeiro espaço, então a ordem é montada do fim para o começo, todos os movimentos enviados de uma vez (cada um com a posição que o item terá), no máximo 18 a cada 2,1s porque o servidor desconecta acima de 25 pacotes por segundo; se o resultado não bater, replaneja e reenvia o que faltou (3 tentativas). Precisa de um espaço livre (o servidor recusa mover com o container cheio), não ordena por peso (o cliente não conhece o peso) nem containers com mais de uma página, e ainda não entra nas subbolsas.
- O Locker não tem botão voltar (o servidor diz que ele tem pai, o cliente oficial não mostra). Nomes de containers do depot têm cada palavra em maiúscula.
- Título de todo container: Verdana Bold-11px, #909090, cortado pela largura livre até o primeiro botão.
- Medidas conferidas nos prints (valem para todo container): linha de 37px; menor janela 66px (84px com páginas; a barra de rolagem tem 39px no mínimo e vai de y 16 até 1px acima do separador); todas as linhas ocupam linhas×37+30 (+54 com páginas); itens com padding 5 em cima e 9 à esquerda. A janela reaproveitada (container aberto de dentro de outro) mantém a altura, mas nunca abaixo do mínimo do novo (`keepSmallestHeight`). O servidor reenvia o container inteiro ao receber itens (`sendBatchUpdateContainer`): com o mesmo nome e item, a altura e a rolagem são mantidas. Entrar e voltar na mesma janela também mantém a altura (descontado o rodapé de páginas), limitada ao conteúdo novo; só a opção `openMaximized` recalcula.
- A tela de resultado tem moldura e fundo escuro texturizado (`background_dark`) em volta dos itens até o rodapé (pedido do usuário; o oficial não tem) e esconde a marca de redimensionar.
- No Search Locker os textos ficam em inglês como no oficial, botões pequenos usam `cipsoftFont`, a lista rola por pixel com cursor fixo de 29px, e o botão de resultado desativado é uma imagem com o ícone sob o quadriculado.
- Armadilhas já encontradas aqui: um estilo derivado de `ComboBox` precisa dos quatro estilos de popup com o mesmo prefixo, senão a lista não abre; `UILabel` é phantom por padrão e não recebe clique.
- A lupa abre o "Search Locker" (`game_depotsearch`, 178x410, redimensionável para baixo). Envia: abrir 0x92, fechar 0x93, item 0x94, pai 0x95, retirar tudo 0x29. Recebe: lista 0x94, detalhe 0x99, fechar 0x9A (callbacks `g_game.onDepotSearchItems`, `onDepotSearchDetail`, `onDepotSearchClose`). O byte de tier só existe para itens com classificação.
- A lista fica vazia até escolher uma categoria ou digitar. "Show Locker only" sozinho não lista nada, só ativa os combos de classificação e tier. Itens sem estoque aparecem em cinza com 0. Só as linhas visíveis existem.
- Nível e vocação vêm de `getMinimumLevel`/`getRestrictVocation` (nos assets 15.x os campos de mercado vêm zerados).
- "Show search result" (só para item que está no locker) abre o resultado: nome, abas Depot, Stash e Inbox com o número de pilhas, "Retrieve Items" e botão voltar na barra. A pedido do usuário, "Retrieve Items" fica centralizado acima da área escura (que é só da listagem), com os itens em linhas de quatro (no oficial ele fica ao lado do primeiro item). O que o botão de recarregar faz (zera filtros e pede a lista) é escolha nossa.
- Janela em uso: borda branca de 2px e `grabKeyboard` na busca, porque os painéis laterais não aceitam foco e sem isso nada é digitado. Como os widgets consomem os próprios cliques, um `cycleEvent` de 30ms observa o mouse; clique fora, Esc ou Enter devolvem o teclado ao jogo. Para o cursor piscar, o foco é levado até o campo por todos os pais (\x60focusChild\x60) e desfeito depois.
- O servidor reenvia só o item que está na tela de resultado, nunca a lista. A janela pede de novo 700ms depois que a capacidade, o inventário ou um container aberto muda (guardar no depot ou stash); mover item do chão para um depot fechado não dispara, aí é o botão de recarregar.
- Servidor: só disponível no piso do depósito, com espera de 500 ms entre pedidos.

### VIP (`game_viplist`)

A tabela `vips` de `viplist.lua` é a única fonte do que aparece: os eventos `onAddVip`, `onVipStateChange` e `onVipGroupChange` atualizam a tabela e `redraw()` refaz a lista (plana ou por grupos). Ordenação "status / type / name" é cumulativa (o último critério escolhido vale primeiro; empate fica na ordem de chegada) e é salva em `VipList` junto de "ocultar offline" e "mostrar grupos".

Cores do nome: verde online, vermelho offline, laranja pendente, roxo treinando (`VipState.Training = 3`) e branco por 1 segundo logo após entrar. Menus: o do botão do cabeçalho e o da área vazia são iguais; "Add new group" aparece enquanto o servidor informar vaga para mais grupos (regra oficial: 20 VIPs e só os 3 grupos padrão na conta free; 100 VIPs e mais 5 grupos próprios na premium); "Edit/Remove group", no menu do título de um grupo criado pelo jogador. "Report Name" só avisa que não está disponível (o Canary não trata o pacote `0xF2`). Janelas: `addvip.otui` (adicionar VIP, criar e renomear grupo) e `editvip.otui` (altura `299 + 15 x grupos`; 259 sem `GameVipGroups`). O cabeçalho não tem botão de trava, e uma trava salva antes é removida.

## Mods (`mods/`)

| Mod | Função | Carregado |
|---|---|---|
| `client_mods` | carregador | sim |
| `client_profiles` | perfis de configuração | sim |
| `client_textedit` | janela de edição de texto | sim |
| `game_bot` | bot (OTCv8); configs `vBot_4.8` e `cavebot_1.3` | sim |
| `game_buttons` | janela de botões | sim |
| `game_itemselector` | seletor de itens | sim |
| `game_tasks` | tasks via extended JSON opcode 215 | não está em `load-later` |

O bot permite automação no cliente. Se o servidor não aceita bot, remova `game_bot` do `load-later` em `mods/client_mods/mods.otmod`.

`game_questlog`: janela em `styles/questlog_window.otui` (783x536, antes era HTML); lista, painéis e Quest Tracker em `styles/game_questlog.otui`. O tracker guarda `{missionId, missão, descrição, questId, quest}` em `/settings/questtracking.json`.

`game_imbuementtracker`: janelinha "Imbuements" (itens equipados com os slots e o tempo restante). Cabeçalho só com menu, minimizar e fechar; os filtros ficam num `PopupMenu` padrão (`addCheckBox`). Ordem fixa: cabeça, armadura, mãos, pés e mochila. Tooltips: nome do item e, no slot ativo, nome do imbuement e "Time remaining".

`game_imbuing`: janela "Imbuement Shrine". `imbuing.lua` escolhe o desenho: `new_design/` (15.10+, e também as telas de escolha e de scroll) ou `old_design/`. No novo, tudo está em `main.lua` + `t_imbui.otui` (698px de largura; altura 390 sem item, 530 com item, 667 no scroll), recalculado por `refresh()` a cada clique, pacote ou mudança de saldo. Sem Premium, "Imbue Scroll", "Intricate" e "Powerful" ficam azuis e desativados. Ícones: faixa oficial `imbuement-icons.png` (posição = `imageId`), na ordem de `ICON_ORDER`. O servidor (Canary) não envia o trecho "Lasts for ... while fighting/equipped"; o cliente acrescenta. Na tela de scroll os botões de qualidade só aparecem se o servidor mandar mais de um nível.

`game_highscore`: janela de 700x566 com posições absolutas (`game_highscore.otui`). As linhas ficam em `data` (filho direto da janela, 20 linhas de 16px) e as divisórias das colunas são desenhadas por cima; ícones de paginação em `game_highscore/images/` (os "-disabled" para botão desativado). Célula que não cabe é cortada com "..." e ganha tooltip. Só Vocation e Category vão ao servidor. O pedido de "Show Own Rank" não leva página (`ProtocolGame::sendHighscoreInfo`).

`game_forge` (Exaltation Forge, HTML): as caixas de valor com ícone são os widgets de `forge_values.otui` (`<ForgeDustValue *text="self:forgeValue(valor, tipo)">`); o motor HTML não alinha texto e ícone depois que o valor muda e a cor herdada do CSS sobrescreve `*color`, por isso o próprio widget posiciona o ícone e recebe a cor junto do valor. Largura e altura de cada tag também precisam estar no CSS. Barra de rolagem de lista com `*if` fica para trás: envolva a lista num contêiner com o `*if`. Medidas conferidas por sobreposição com a referência (janela 500px). As imagens das abas (`images/*Button.png`, normal em cima e selecionada embaixo, 36px) foram recortadas dos prints de referência; a de Fusion tem 118px. O segundo painel usa `.transfer-select-lower` (a altura desenhada vem de `--image-size`, não de `height`); `images/forge-empty.png` é a prévia sem item escolhido, também recortada da referência. O motor também ignora margem nas tags próprias (use um `div` espaçador) e trata a barra de rolagem como vizinha da lista dentro de um `flex` (cada lista da Fusion e da Transfer tem sua caixa, `.transfer-list-box`; a moldura de 1px é por borda CSS, não por imagem, para a barra ficar dentro dela). `forgeValue` marca as duas cores para o custo mudar de cor quando o saldo muda. A dupla de dust do limite é o widget `ForgeDustPair`: item ampliado só fica nítido com o tamanho exato de 64x64. Botão desativado na Conversion é só o quadriculado (`.forge-dither`), sem opacidade.

`game_spelllist`: janelinha lateral (busca, lista, detalhes e "Show More"). "Show More" e o menu do botão direito na linha ("Show in Magical Archive") chamam `modules.game_cyclopedia.openMagicalArchive(nome)`. O texto do botão é a imagem `images/ui/spells/show-more` (recortada da referência). Os textos comuns (grupo, vocações, corte com "...") estão em `gamelib/spells.lua`. As linhas são arrastáveis: um ícone segue o mouse e, ao soltar num botão da action bar, grava as palavras da magia nele (`highlightSpellDrop`, `dropSpell`, `clearSpellDropHighlight` em `game_actionbar/logics/ActionButtonLogic.lua`; barra travada não aceita). A fórmula longa do detalhe usa uma segunda linha.

Magical Archive (`game_cyclopedia/tab/magicalArchives/`): layout em `magicalArchives.otui` e estilos em `magicalArchives_styles.otui`. A lista e a descrição não têm cor de fundo (aparece a textura da janela); os ícones de vocação e premium do cabeçalho têm tooltip. "Assign Spell to Action Bar" usa `assignSpellToFreeButton` (primeiro botão livre). `SpellInfo` não tem `basePower`, `scalesWith` nem `magicType`: preenchendo esses campos eles aparecem na tela. O texto da aba Additional vem de `descriptions.lua` (`SpellDescriptions[nome]`, arquivo em cp1252, fornecido pelo usuário em partes); magia sem entrada fica com o quadro vazio. A área "Combat Stats" mostra um preview animado (`preview.lua`): piso, o conjurador (sempre o outfit Citizen com as cores da referência, não o do personagem), o training dummy (item 5787) como alvo, projétil e efeito. Os dados vêm de `previewdata.lua`, gerado a partir dos scripts de magia do servidor (`luajit tools/gen_spell_preview.lua <pasta do canary> modules/game_cyclopedia/tab/magicalArchives/previewdata.lua`; rode de novo quando as magias mudarem). Regras de montagem: tiles sempre de 32px com uma volta livre (o que não couber é cortado pela moldura); só magia lançada em uma criatura mostra o dummy, na distância do alcance (máximo e padrão 7); waves e runas de área não têm alvo; runas de campo/parede deixam o item no chão (variantes amarelas 2131/2134/2135, magic wall, wild growth), sem efeito, e usam o projétil 5; o efeito toca junto com o voo do projétil. Magia sem entrada (Find Person, Find Fiend, Levitate, familiares, avatares) fica sem preview. Efeitos e projéteis maiores que um tile dependem de `UIEffect` e `UIMissile` desenharem no tamanho completo do sprite (`src/client/uieffect.cpp` e `uimissile.cpp`); um executável anterior a 2026-11-27 os recorta (raio da Rage of the Skies, espada do Whirlwind Throw).

Abas do topo da Cyclopedia: estilo `CyclopediaTab` (`game_cyclopedia.otui`) com ícones oficiais em `images/tabs/`; nome e ícone de cada uma ficam na tabela `TABS` de `game_cyclopedia.lua`.

TextEdit dentro de janelinha (`MiniWindow` não é focável): use `auto-focus: none` no contêiner e religue a cadeia de foco no `onMousePress` (ver busca em `spelllist.lua`), senão o clique não leva o teclado ao campo.

`game_prey`: janela 696x563 em `prey.otui`; `prey.lua` guarda o estado de cada slot (`inactive`, `selection`, `list`, `active`, `locked`) e redesenha com `renderSlot`. Os textos do quadro de baixo seguem o mouse (`setHelp`/`showHelp`; `` vira o ícone de wildcard). Imagens oficiais em `data/images/game/prey/official/`. O mini rastreador não mudou.

`game_proficiency`: janela 998x570 com posições absolutas em `proficiency.otui`. "Modify" aparece desativado (o cliente não tem essa ação no protocolo); o custo (250) e o saldo de dust no rodapé são preenchidos por `updateDustFields`. As setas do perk clicado são criadas por `markPerk` no painel da coluna (filho fora do retângulo do pai não é desenhado).

Cyclopedia "Items" (`game_cyclopedia/tab/items/`): layout em `items.otui` e estilos em `items_styles.otui`. `ItemsDatabase.setRarityItem` lê um número como id de item; para pintar a moldura de um preço use `setValueRarity` (`items.lua`). "Skip when Quick Selling" fica abaixo de "Track drops". "Average Market Price" usa o `getMeanPrice` do item.

Cyclopedia "Bestiary" (`game_cyclopedia/tab/bestiary/`): posições absolutas em `bestiary.otui`; cartões, slots de charm, rastreador e menu em `cyclopedia_widgets.otui`. Os três segmentos de progresso (um por estágio) são desenhados por `SetBestiaryProgress`, usado na tela da criatura e no Bestiary Tracker. Os segmentos ficam verdes quando o último estágio é atingido. Os quadrados de charm mostram o charm atribuído à criatura (`Cyclopedia.getAssignedCharms`, em `charms.lua`, com os dados guardados por `loadCharms`); "Assign Charm" fica desativado (a atribuição é feita na aba Charms). Os itens do loot usam `images/bestiary/loot-frames.png` (brilho cinza ou da raridade) em vez de `setRarityItem`. No Tracker, o tamanho do ícone vem de `fitTrackerCreature`, que mede a criatura só depois de ela ter sido desenhada: chamar `getExactSize()` antes de a textura carregar responde 32 e guarda esse valor. Os campos do rodapé são comuns a todas as abas.

Cyclopedia "Charms" (`game_cyclopedia/tab/charms/`): para 1410+ o layout (posições absolutas) está em `charms1410.otui` e os estilos (`CharmCard`, `CharmIconBox`, `CharmPriceBox`...) no fim de `cyclopedia_widgets.otui`; versões antigas usam `charms.otui`. O protocolo 1410+ não manda nome nem descrição: os textos por nível estão em `tierDescriptions` (`charms.lua`) e os custos na tabela `charms`. "Nível > 0" quer dizer desbloqueado; `asignedStatus` com `raceId` quer dizer atribuído. O botão azul abre a Store (`modules.game_mainpanel.toggleStore`). Cuidado com descrições longas: a quebra de linha do motor pode subestimar a largura e cortar o fim da linha.

Cyclopedia "Map" (`game_cyclopedia/tab/map/`): barra lateral com três painéis dobráveis (`MapPanel`) em `map.otui`. Nomes de áreas, NPCs e casas vêm dos assets (`mapdata.lua` decodifica `map-*.dat` e `staticdata-*.dat`); a área atual é estimada pelo retângulo das imagens de subárea mais o rótulo mais próximo. Os widgets são criados só em volta da câmera (`refreshAssetWidgets`). Cada `subarea-*.bmp.lzma` é uma máscara (1 pixel por tile): `submask.lua` descompacta o LZMA em Lua, usa a máscara para saber a subárea clicada (`Cyclopedia.selectSubarea`) e grava um PNG na pasta de escrita, desenhado em amarelo sobre o mapa, com a opacidade subindo e descendo em ritmo constante. O mapa da Cyclopedia não move o personagem (`autowalk = false`, inclusive nas marcas). Com zoom negativo aparecem os nomes das áreas (Dawnport em cinza); a partir do zoom 0, os das subáreas. Abaixo do solo aparece só o que já está no minimapa explorado (`/minimap.otmm`). No subsolo os dois modos de visão e o "Level Separator" ficam desativados (a escolha é mantida); toda troca de andar passa pelo `onCameraPositionChange`. O estado real das casas não é consultado: todas mostram o ícone e o texto de alugada. Subáreas de andares sem imagem não são clicáveis. A cor do nome segue o estado de exploração (`SUBAREA_COLORS`: branco não iniciada, rosa em andamento, verde completa, cinza indisponível); o protocolo não manda esse estado, então só muda por `Cyclopedia.setSubareaState`. O quadro "Subarea" abre ao clicar numa região e mostra "-" e botões desativados em progresso, taxa de respawn, doação e pontos de interesse (sem dados do servidor). `showMap` salva o minimapa em `/minimap.otmm`: em teste fora do jogo, desative `g_minimap.saveOtmm`.

Cyclopedia "Houses" (`game_cyclopedia/tab/house/`): o motor lê o pacote da lista de casas (199) e descarta; por isso `house.lua` registra em Lua os opcodes 199 e 195 (mesmo formato de `ProtocolGame::parseCyclopediaHouseList`; se mudar no C++, mude também aqui). Pedidos usam `g_game.sendCyclopediaHouseAuction`. Dados fixos e planta de cada casa vêm de `staticdata-*.dat` e `staticmapdata-*.dat` (`housedata.lua`; pisos por andar, coluna a coluna, com contagem de pisos vazios). A prévia é um `UIMinimap` com um `UIItem` por item da planta. `getTileRect` do motor devolve um retângulo 32 vezes maior que o piso: ancore pelo centro. Em teste fora do jogo, chame `g_game.setProtocolVersion` junto com `setClientVersion`, senão desenhar itens derruba o cliente. Datas aparecem em CET/CEST. A prévia é arrastável, move pela rosa dos ventos e nunca anda (`autowalk = false`; widgets `phantom` também recebem clique e roda, por isso o bloqueio é explícito). O céu das rosas (Map e Houses) segue o horário do jogo com `Cyclopedia.followWorldTime`, que lê `modules.game_minimap.getDayTime()`. Os códigos de bloqueio do lance (`bidBlockers`) são o `BidErrorMessage` do Canary; o botão desativado não recebe hover, por isso o tooltip fica num widget por cima. O servidor não avisa depósitos: a Cyclopedia pede os saldos (`Cyclopedia.requestBalances`, que usa `g_game.preyRequest`, opcode 0xED) a cada troca de aba e no "Refresh".

Cyclopedia "Character" (`game_cyclopedia/tab/character/`): em 1410+ a tela é `character1410.otui` + `character1410.lua`, que embrulham as funções `Cyclopedia.*` antigas (versões anteriores seguem em `character.lua`). O motor descarta conquistas e lê os títulos com outro layout, por isso o opcode 218 é lido em Lua para mortes, PvP, conquistas e títulos; os demais tipos voltam ao motor (`readCharacterInfo` devolve `false`, aceito por `ProtocolGame:onOpcode`). Textos e nota das conquistas não secretas vêm da tabela `ACHIEVEMENTS` (`utils.lua`). Trocar o título pela janela não existe (o cliente não tem essa ação). A lixeira do título atual é só visual. Na inspeção, um botão alterna equipamento/outfit e o outro abre a Wheel of Destiny (`modules.game_wheel.toggle()`).

Cyclopedia "Bosstiary" e "Boss Slots" (`tab/bosstiary/`, `tab/boss_slots/`): barras, valor e estrelas dos dois saem de `Cyclopedia.setBossProgress` (imagens `images/boss/stars_<cor>_<n>.png`); as barras ficam verdes ao atingir o Mastery. Com a janela da Cyclopedia aberta, o saldo é pedido ao servidor a cada segundo (`Cyclopedia.watchBalances`), porque ele não é enviado ao pegar gold. O cartão não tem caixa "Track": o rastreamento é pelo clique direito no cartão. A janela "Boss Cooldowns" fica em `game_analyser` (`classes/BossCooldown.lua`, `styles/boss.otui`).

"Manage Containers" (`game_quickloot`): `QuickLoot.updatePremium` trata conta free/premium (canto de premium nas categorias além de "Unassigned", painel "Get Premium"); a busca filtra a lista de itens ignorados/aceitos. `premium-corner.png` e `remove-disabled.png` foram recortados do print de referência.

"Blessings" (`game_blessing`): janela em `blessing.otui` + `blessing.lua` (não usa mais HTML); o botão "History" troca para o histórico. Abre pelo inventário e pelo ícone de bênção em Cyclopedia → Character → Misc. Stats. Enquanto está aberta, a Cyclopedia fica escondida e volta na mesma aba ao fechar. No pacote, `data.premium` é "está promovido" e `data.promotion` é a redução da promoção.

`game_store` (Store, OTUI, 780x537): as imagens de produto, de categoria e os banners vêm **somente** do endereço que o servidor envia no login (`coinImagesURL` no `config.lua` dele), em `13/<nome>`, `64/<nome>` e no caminho do banner; se o download falhar, aparece a imagem de erro. Em `images/` ficam só as figuras da interface (o ícone de transferir coins foi recortado de um print). A descrição usa as fontes `store-description` e `store-description-italic` (linhas de 13px; a itálica é gerada inclinando a Verdana Bold). Produtos que são itens do jogo usam `UIItem:setCenterContent(true)`: só a área desenhada, centralizada e sem esticar (1x na lista, 2x no painel de detalhes). Janelas: `style/confirmpurchase.otui` (a opção "Do not show this dialog again!" desliga, só com "Yes", a opção `confirmStorePurchases` de Opções > Misc. > Gameplay, que volta a ligar a pergunta) e `style/transferpoints.otui` (Gift Tibia Coins). `listCategory` e os ids das categorias são usados por `game_market`. A busca responde como a categoria `Search`: o menu ganha a entrada "Search Results" (id `SearchResults`), que some ao escolher outra categoria.

Cyclopedia, aba Houses: "Own Houses" pede ao servidor a lista com cidade vazia e mostra casas e guildhalls juntas; a escolha "Houses and Flats / Guildhalls" fica desativada ali e vale só para as listas por cidade.

`game_partylist` (Party List): janelinha aberta pelo botão do painel principal (atalho "Show/hide party list", sem tecla padrão). Lista os membros da party, **incluindo o próprio personagem** (escudos amarelos e azuis; convites não contam), com escudo, vida e mana, e os summons deles (criaturas do tipo summon; monstros comuns só aparecem na Battle List). Membros e summons continuam na lista fora da tela; um summon que some no meio da tela (morreu ou foi dispensado) sai. A linha é um `UICreatureButton`, então runas funcionam clicando nela. Reaproveita de `game_battle` os botões de filtro, os itens do menu de ordenação e a janela "Edit Name". Preferências na chave `PartyList` do `config.otml`; começa fechada para personagem novo. Mana e status vêm do pacote 0x8B (tipos 11, 12 e 13; ver `04-protocolo-rede.md`), o que exige um executável de 2026-11-28 ou mais novo. Testada só com criaturas simuladas.

`game_battle` (Battle List): cabeçalho com nova lista, menu, filtros, minimizar e fechar (sem cadeado). Filtros em duas linhas de 7; `BattleIcon` fica afundado enquanto mostra o grupo e em relevo quando escondido (vale também para a Party List). `applyFilterPanel` decide o layout com filtros visíveis, ocultos ou janela minimizada. Lista secundária é recurso premium: em conta free o botão fica azul (`data/images/game/battle/button-secondary-premium.png`, recortado de um print), o tooltip e o menu mostram "(Premium feature)" e o clique não faz nada.

`game_social` (janela "Social", 750x540, botão "Open Social dialog" no painel principal; versão 1250+): sete abas montadas em Lua (`tab_*.lua`), posições medidas em prints (2026-11-28). **Funciona com o servidor:** Join Team e Assemble Team (Team Finder, `protocol.lua`) e a lista de badges desbloqueados (`requestCharacterInfo` Badges). **Só interface, o Canary não implementa:** Friend List, Invitations, Search, Friends Config e "Display Badge" (os dois últimos valem enquanto o personagem está logado; as listas podem ser preenchidas por `setFriends` e `setInvitations`). Bosses e quests vêm de `staticdata-*.dat` e as áreas de caça de `map-*.dat` (só as de tipo 2; tipo 1 são as regiões), lidos em Lua (`data.lua`). Formatos conferidos em capturas oficiais de 2020: "Thu 08:30", "600-820", "All Vocations". Máscara de vocações do time: `2^id` (1 knight, 2 paladin, 3 sorcerer, 4 druid, 5 monk), convenção nossa. Descrições dos badges (menos as de idade da conta) são texto nosso. Testada só com pacotes simulados.
