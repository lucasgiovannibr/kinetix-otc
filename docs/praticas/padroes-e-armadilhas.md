---
tipo: pratica
status: vivo
area: interface
versao: "15.40"
---

# Padrões, decisões de design e armadilhas

Consolidado das telas refeitas neste fork (histórico de 2026-11-29 e 2026-11-30), conferido no código.
Detalhes por tela ficam no [catálogo de módulos](../referencia/catalogo-modulos.md); aqui está o que vale para
qualquer módulo. Passo a passo: skill [otclient-modulo-janela](../skills/otclient-modulo-janela.md).

## Decisões de design

| Decisão | Onde se vê |
|---|---|
| A referência é o cliente oficial: layout medido em prints, imagens de `graphics_resources.rcc` | Store, Cyclopedia, Stash, Skills, Prey, inspect |
| Janelas novas usam OTUI com posições medidas; o HTML ficou onde já havia e dá menos controle | Quest Log, Blessings, inspect e Reporting saíram do HTML ou nunca entraram |
| Janela que precisa de precisão é OTUI com os componentes `Tibia*`; o HTML só onde já havia e não precisa de medida exata | janelas de atribuição da action bar (`game_actionbar/otui/assign.otui`), que saíram do HTML em 2026-12-12 |
| Mudança no C++ é a mais estreita possível, desligada por padrão, e o Lua funciona sem ela | `setSharpScaling`, `getSkillLevelPercentExact` |
| Pacote que o motor lê e descarta (ou lê diferente) é lido em Lua, sem recompilar | casas, personagem, bestiary, Team Finder |
| O servidor é a autoridade: a tela só marca o que ele confirmou e repete as regras dele para desativar botões | Prey, Store (`canAfford`), Charms |
| O que o servidor não implementa fica só como interface, desativado ou com aviso, e isso é documentado | Social, Report Statement, controles de Opções |
| O que não há como confirmar no oficial é escolha nossa e fica escrito como tal | catálogo ("é escolha nossa", "pedido do usuário") |

## Como um módulo refeito é organizado

- **Uma fonte de verdade e um redesenho.** Os eventos do servidor atualizam uma tabela de estado e uma
  função desenha a partir dela: `vips` + `redraw()` (`game_viplist/viplist.lua`), estado do slot +
  `renderSlot` (`game_prey/prey.lua`), `refresh()` (`game_imbuing/new_design/main.lua`).
- **Atualização frequente muda a linha existente.** Recriar a linha apaga o hover e faz o tooltip piscar
  (Kill Tracker: tempo e saldo).
- **Redesenho só quando chega pacote novo do item**, não a cada mudança de saldo: senão a escolha do
  usuário se perde (Prey: criatura escolhida e listas).
- **Depois de uma ação, conferir se o servidor reenvia.** Quando não reenvia, o cliente pede de novo
  (`reloadCurrentPage` na Store, `refreshBossSlots`, Search Locker 700 ms depois).
- **Rajadas viram um pedido só** (pacote 0xD9 no Bestiary, 300 ms).
- **Listas grandes** criam só as linhas visíveis (Search Locker).
- **Uma janela de cada tipo por vez**: a nova substitui a anterior (VIP, `openCountWindow`).

## Peças compartilhadas (usar antes de criar outra)

| Peça | Onde | Para quê |
|---|---|---|
| `blockInterfaceBehind(window)` | `game_interface/gameinterface.lua` | bloquear o resto sem `lock()`, que escurece os itens |
| `openCountWindow(options)` | idem | única janela de quantidade |
| `GameMenu` e `fitThingMenu` | `data/styles/20-popupmenus.otui`, `gameinterface.lua` | menus de clique direito |
| `StatusBarMenu` | `data/styles/20-popupmenus.otui` | menus da barra de status e da action bar |
| `displayGeneralBox` / `displayErrorBox` | `corelib` | confirmações e erros (ajustar fonte só na caixa criada, como `styleConfirmation` da Prey) |
| `openOverStore`, `showStoreMessage`, `openShortcut` | `game_store/game_store.lua` | janelas e atalhos da Store |
| Tooltip global | `corelib/ui/tooltip.lua` | não criar tooltip próprio; abre depois de 500 ms parado, acima do mouse, e some ao mexer ou clicar (`Tooltip.qml`); ajuda sem atraso: `tooltip-delay: 0`; texto cortado por `text-elide` vira dica sozinho |
| Arrasto do diálogo | `corelib/ui/uiwindow.lua` | `TibiaDialog` (e `Window`, `MainWindow`, `NewWindow`) só arrasta pela faixa de 17 px do título; conteúdo que precisa arrastar a janela não deve depender de clicar no meio dela |
| `TitledBox`, `RaisedBox`, `SunkenBox`, `DarkField`, `DitherCover` | `data/styles/15-boxes.otui` | cards e caixas (ver [13-design-visual](design-visual.md)) |
| `ItemsDatabase.setRarityItem` / `setTier` | `gamelib/items.lua` | moldura de raridade e tier de qualquer slot |
| `ItemsDatabase.getLootValue(id)` | `gamelib/items.lua` | valor de loot que decide a cor (ver "Colourised Loot Value" em `docs/praticas/design-visual.md`) |

## Armadilhas

### Ciclo de vida e eventos

- **`Controller:registerOpcode` e `registerExtendedOpcode` só são desfeitos quando o módulo é
  descarregado**, não ao sair do jogo. Registrar dentro de `onGameStart` dá erro no segundo login
  ("already registered" / "Opcode is already taken"). Registre em `onInit`, ou desregistre antes de
  registrar (`unregisterOpcode` + `registerOpcode`, como em `house.lua` e `bestiary.lua`).
- **`self:registerEvents` chamado depois que o jogo já começou não conecta.** Os eventos são conectados
  uma vez, logo após `onInit` ou `onGameStart`. Registrado mais tarde, nunca dispara (aconteceu no mapa da
  Cyclopedia).
- **`onGameStart` do `Controller` roda adiado** (`addEvent`): um pacote do login pode chegar antes. Quem
  precisa dele escuta desde o `onInit` (preços de itens, Kill Tracker).
- **Um handler que devolve valor verdadeiro interrompe o sinal** (`signalcall`): os módulos conectados
  depois não recebem. Em evento compartilhado, `return` puro.
- **`ProtocolGame.registerOpcode` toma o opcode inteiro do motor.** Há um só handler por opcode no cliente;
  retornar `nil` consome o pacote e **só `false`** devolve ao C++ (e então sem ter lido nada). Se o mesmo
  formato é lido no C++, mudar nos dois lados.
- **Callbacks escritos no `.otui` só recebem `self`** (`function(self) ... end`). Para ter os outros
  argumentos, ligar em Lua.
- `scheduleEvent` guarda o callback em `event._callback`; com `g_dispatcher.scheduleEvent` direto, guarde a
  referência você mesmo.
- **`widget.id` devolve um método do `UIWidget` quando não há filho com esse id** (`unlock`, `lock`,
  `focus`, `show` etc.). Num widget que pode não ter o filho, usar `widget:getChildById('unlock')`
  (Preferred List do Task Board, 2026-12-01).

### Dados do jogo e do servidor

- **Textura carrega em segundo plano.** `ThingType`/`Item:getExactSize()` responde 0 antes; a criatura
  responde ao menos o tamanho do sprite (32) e **guarda esse valor**. Medir só depois de desenhar.
- **Nos assets 15.x os campos de mercado vêm zerados**: nível e vocação por `getMinimumLevel` /
  `getRestrictVocation`.
- **`LoadedPlayer` nunca é preenchido**: o id vem de `g_game.getLocalPlayer()`. Arquivo por personagem vai
  em `characterdata/<id>/`, lido no início do jogo e gravado após mudar e ao sair.
- **O servidor desconecta acima de 25 pacotes por segundo**: envios em lote precisam de ritmo
  (`game_containers/sorting.lua`: 18 a cada 2,1 s).
- **Pedido sem resposta precisa de prazo** (inspect 5 s; ordenação 1,2 s, depois faz no cliente).
- **O pacote que o motor descarta não dá erro nenhum**: antes de culpar a tela, conferir se o `switch` de
  `protocolgameparse.cpp` entrega o dado ao Lua e se o Canary trata o envio (0xF2 está comentado lá).

### Compatibilidade

- **Executável antigo + Lua novo** é uma situação real (o usuário troca o exe à mão). Função nova do C++ é
  testada antes de usar: `if creature.setSharpScaling then ... end`.
- Cada campo ou formato novo respeita a versão (`g_game.getClientVersion`) ou a `GameFeature`.
- O servidor do usuário é 15.25: testar com **1525**.

### Textos e arquivos

- `data/locales/pt.lua` (e `de`, `es`, `sv`) estão em **cp1252**, não UTF-8. Editores e ferramentas que
  regravam em UTF-8 estragam os acentos: editar preservando a codificação.
  `magicalArchives/descriptions.lua` também é cp1252.
- Texto UTF-8 vindo da web precisa virar Latin-1 antes de ir para a tela.
- Muitas telas reproduzem o oficial com textos **fixos em inglês**, sem `tr()` (Skills, chat, Search
  Locker); Prey e menus de clique direito usam `tr()` com português. Seguir o que o módulo já faz.
- Nome de fonte errado cai na fonte padrão em silêncio (só "Font ... not found" no log).

### Layout

- `next`, `prev`, `previous` e `parent` são palavras das âncoras: um widget com um desses ids faz o OTUI ancorar
  nele mesmo ("recursively anchored to itself", milhares de linhas no log e o cliente trava). Usar `nextButton`,
  `previousButton`.
- `MiniWindowContents` com `layout` que tem `fit-children: true` trava o cliente sem mensagem: a altura já vem
  presa pelas âncoras da mini janela, as duas regras brigam num relayout sem fim e o primeiro `poll()` nunca
  termina (a janela do cliente nem aparece). Usar `layout: verticalBox` sem `fit-children`, como `game_skills`
  e `game_viplist` (caso do `game_playerguide`, Fase 2 da auditoria 2026-12-17).
- Label com `text-wrap` e `text-auto-resize` na fonte `Verdana Bold-11-px-lowspace` fica 3px baixo e corta os
  descendentes (p, g, vírgula) da última linha. Ajustar a altura no Lua não basta, porque o motor refaz o
  auto-resize ao desenhar: desligar antes (`label:setTextAutoResize(false)`) e então
  `label:setHeight(label:getTextSize().height + 3)` (`fitText` em `game_charactertrade`).
- A borda direita (e a de baixo) de um widget é inclusiva: `anchors.right: outro.left` com `margin-right: 0`
  sobrepõe 1 px. Para encostar use `margin-right: 1`; um espaço de N px do QML oficial vira `margin-right: N+1`
  (botões do cabeçalho das mini windows, `layoutTitleButtons` em `game_containers`). Vale igual para
  `anchors.left: outro.right`: encostar é `margin-left: 1` (abas do `TibiaDialogTabBar`, `layoutTabs`).
  Exemplos da Fase 4: ícones da barra de cooldown com `margin-left: 4` para os 3 px do `CooldownBar.qml` (passo de
  25 em ícones de 22) e botões do seletor de analisadores com `margin-top: 3` para os 2 px de `marginNarrow`. Teste
  de espaçamento mede a posição (`b:getX() - a:getX()`), não a margem, que passa com o vão errado.
- Um estilo novo de nível zero colado **no meio** do bloco de outro estilo no `.otui` leva para si as linhas que
  vinham depois (estados, filhos): o `TibiaTableCellWarning` inserido dentro do `TibiaTableCell` tirou de todas as
  tabelas o separador de coluna e o estado apagado (Fase 4, pego pela suíte `market`). Pôr o estilo novo depois do
  fim do bloco anterior.
- `overflow: scroll` no HTML com moldura por imagem (`--image-source: 1pixel-down-frame`) põe a barra de rolagem por
  cima da borda: manter uma borda transparente de 1 px (`--border-width: 1`) junto com a imagem, ou a moldura num
  contêiner por fora com `padding: 1` (modal do servidor, NPC trade, Compendium). Ampliar os 4 cantos na captura.
- No HTML, `<button>Texto</button>` desenha o texto como nó filho sempre no alto do botão: o `html.css` usa
  `padding: 5 5` para centrá-lo nos 20 px; botão com texto próprio (`*text`) é centrado por `--text-align`.
- O texto de um widget é desenhado no retângulo inteiro: `padding` não o desloca (só desloca filhos e âncoras).
  Para recuar o texto use `text-offset`; se os estados do estilo também definem `text-offset`, reaplique a parte
  horizontal no `onStyleApply` (`UIDialogTab:applyTextShift`).
- `text-align: left` e `right` centralizam na vertical (`AlignLeftCenter`). Com margem em cima dada por `text-offset`,
  use `topleft`: senão o recuo soma ao centro e o texto encosta na borda de baixo (foi o erro do tooltip na Fase 4).
- A `<window>` do HTML começa o conteúdo a 36 px do topo (`data/styles/custom.css`); o oficial e o `TibiaDialog` do
  design system começam a 29. Janela HTML refeita pelo QML leva `padding-top: 29px` no CSS dela (Forge). Não
  compense com margem negativa nem com `<div>` em volta do componente: quando um componente não encaixa, o ajuste
  vai na janela ou no próprio componente, nunca numa cópia dele.
- **Bordas sempre visíveis.** Quase tudo tem moldura (1 px nos componentes, 2 px nos painéis) e o conteúdo nunca
  pode cobri-la. Nos componentes a moldura é o `padding` (`TibiaDialogTabBar`, `TibiaTableView`: `padding: 1`), então o
  conteúdo já nasce para dentro; o que quebra isso é a tela zerar o padding ou pôr um filho com `anchors.fill` sem
  margem. Em toda tela nova ou alterada, amplie os quatro cantos de cada moldura na captura (8x) e confira as quatro
  linhas; no teste, verifique que o primeiro filho começa `padding` px para dentro (suíte `forge`).
- Componente usado como tag numa página HTML (`<TibiaTableView>`, não um estilo derivado nem `<div class>`) mantém o
  que o seu estilo OTUI define: o motor não deixa a regra universal do `html.css` zerar padding, tamanho ou cor de um
  componente (corrigido em 2026-12-13; antes era preciso uma lista no `custom.css`). O tamanho dado no CSS da página
  inclui o padding do componente, como no OTUI (barra de abas: `width: 468px; height: 36px`). Se a página define o
  padding do componente, vale o comportamento do HTML: o padding soma ao tamanho.
- Componente com filhos próprios (título, moldura por cima) usado como tag HTML com conteúdo dentro: o filho do
  componente fica fora do fluxo da página e só obedece às próprias âncoras (corrigido no motor em 2026-12-13; antes
  empurrava o conteúdo e o estilo precisava de `position: absolute` no filho, que ficou em `frame.otui`). Na página,
  a tag leva `display: block` quando deve ocupar a linha toda, e tamanho no CSS. Componente usado como tag é
  `inline-block` por padrão (antes `inline`, que ignorava margem de cima e de baixo). Trocar `<div class="x">` pela tag do componente mantendo a classe é o caminho:
  o CSS da classe continua valendo e só as linhas de imagem saem.
- Componente usado como tag mantém também a **margem** do estilo OTUI (ex.: `TibiaDialogHeaderDragon` tem
  `margin-top: -97`, feita para janela OTUI): se a página posiciona o componente por `top`/`left`, zere a margem no CSS.
  Ao corrigir um defeito do motor, procure valores da página que o compensavam (na Forge, posições absolutas acertadas
  com o offset dobrado) e meça de novo contra o QML.
- Linha de texto centralizada com valores e ícones ("730 [dust] a 750 [dust]"): valores com `fit-width: true`
  (`TibiaCurrencyView` da largura do texto e do ícone) dentro de um bloco `text-align: center`. O espaço entre as peças
  vai na margem esquerda da peça seguinte: o motor centraliza a linha pela largura e pela margem esquerda de cada peça.
- CSS de módulo aceita os tokens do design system: `color: $text-negative;`, `font: $font-default;`. Não escreva cor
  nem fonte por extenso.
- Painel com conteúdo: confira as quatro distâncias contra o QML (22 em cima com título, 5 nas outras) e ponha no teste;
  no HTML a margem de cima e de baixo funciona entre blocos e componentes (corrigido em 2026-12-13); duas margens que
  se tocam ficam com a maior, como no navegador. Em elemento inline (`span`, `label`, texto) ela não conta, como no
  CSS. Comportamento de layout duvidoso se reproduz na página da suíte `htmlmotor` antes de contornar.
- No HTML, `*text` não dispara `onTextChange`: componente que posiciona algo ao lado do texto refaz a conta num
  `setText` próprio (`UICurrencyView:setText`). O tamanho do texto novo já vale logo depois de `setText` (corrigido no
  motor em 2026-12-13; antes só no quadro seguinte).
- No HTML, peças em linha que somam exatamente a largura do pai podem quebrar para a linha de baixo em jogo: deixe
  folga (botão de forja: 50 + 28 + 42 em 128). Texto e ícone lado a lado se separam quando o texto muda: use um
  widget só (`ForgeValue` e derivados em `forge_values.otui`).
- Botão marcável no HTML: `<button *checked="...">` usa as imagens padrão (afundado quando marcado); não troque
  `image-clip` por código.
- `text:`, `tooltip:` e `placeholder:` sem `!` no `.otui` **não são traduzidos** pelo motor: escrever
  `!text: tr('...')`. O mesmo vale para `setText('...')` no Lua. `python tests/lua/fase5_traducoes/inventario.py`
  lista as chaves literais de `tr()` sem entrada em `pt.lua` (não vê `tr(variavel)` nem texto sem `tr()`).
- Timer (`cycleEvent`, `scheduleEvent` que se reagenda) só roda enquanto serve: nasce ao abrir a janela ou o
  container, para ao esconder, no fim do jogo e no `terminate`; muitos eventos seguidos viram **um** pedido ou
  redesenho agendado (modelos: `containers.lua` `startDropMarker`, `battle.lua` `scheduleDistanceResort`,
  `game_cyclopedia.lua` `scheduleBalanceRefresh`). Dado do servidor aplicado na tela não pode disparar o envio do
  clique do usuário (modelo: `QuickLoot.applyFilterUi`).
- `tr()` sempre passa o texto por `string.format`: `%` literal vira `%%` na chave e na tradução.
- **Todo tooltip sai traduzido**, mesmo onde o texto do painel fica em inglês como no oficial (nomes próprios de
  magias, perks, charms e moedas continuam em inglês). Frase com número é **uma chave só**
  (`tr('%s XP for next level', n)`), nunca pedaços somados com `..`.
- Na Roda, o tooltip passa por `setPerkTooltip` (`game_wheel/classes/perks.lua`), que traduz o texto ou cada pedaço
  colorido e já escapa o `%`; a chave no `pt.lua` leva `%%` e mantém os espaços e quebras das pontas do pedaço.
- Os textos dos **painéis** da Roda (perks, encaixes, resumo, Gem Atelier, Fragment Workshop) também saem traduzidos, por
  `wheelText` (mesmo arquivo), **só na hora de desenhar**: as tabelas continuam em inglês porque a lógica agrupa e compara
  por esse texto. Opção de combo traduzida é comparada por `data`, e a busca aceita o texto em português e em inglês.
- Nome de atalho novo (`Keybind.new(categoria, ação, ...)`) é escrito em **inglês**, porque é a chave gravada no arquivo do
  usuário; a lista das Opções (`keybins.lua`) traduz só ao mostrar e busca nos dois idiomas. Criou um atalho: acrescente a
  categoria e a ação ao `pt.lua` (a suíte `options` acusa as que faltam).
- Na aba Character da Cyclopedia (`character1410.lua`) os textos fixos também passam por `tr` ao desenhar. Continuam como
  vêm do servidor ou dos dados do jogo: nomes e descrições de títulos e conquistas, mortes, itens, magias e vocações.
  Rótulo ao lado de um campo fica ancorado no campo (`anchors.right`), para uma tradução mais longa não ser coberta.
- Texto guardado em tabela e traduzido com `tr(variavel)` não aparece no inventário: incluir a tabela no teste
  `tooltip tables have a pt entry` da suíte `fase5_traducoes`.

Ver [06-interface](../referencia/interface.md), [13-design-visual](design-visual.md) e a skill
[otclient-otui-html-limitacoes](../skills/otclient-otui-html-limitacoes.md).

## O que não fazer

- Não alterar o servidor Canary sem o usuário pedir.
- Não commitar nem fazer push sem pedido; nunca enviar nada ao repositório oficial (`upstream`).
- Não versionar `graphics_resources.rcc/`.
- Não relaxar as regras de assets do `AGENTS.md`.
- Não sobrescrever `otclient.exe` sem guardar cópia em `backup-exe/<data>-<motivo>/` (na raiz, o cliente
  apaga outros `otclient*.exe` da mesma pasta).
- Não dizer que algo foi testado com o servidor quando o teste usou dados simulados.
- **Forge, botão "Increase Dust Limit" pedia dois cliques**: o botão continha o widget OTUI `ForgeDustPair` (dois
  `UIItem` filhos, não HTML); o motor perdia o clique e o `onclick` só rodava no clique seguinte. Os dois montes
  de dust agora são `<UIItem>` de HTML no próprio botão. Os botões de converter dust e slivers estavam certos.
- **Forge, limite de dust de outro personagem**: o `forgeData` do login chega na mesma mensagem do `onGameStart` e o
  `Controller` só conecta os eventos no ciclo seguinte, então era perdido, e os dados do personagem anterior não eram
  zerados. Agora o `forgeData` é registrado no `onInit` e `onGameEnd` chama `resetCharacterData`.
