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
| Tooltip global | `corelib/ui/tooltip.lua` | não criar tooltip próprio |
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
- Label com `text-wrap` e `text-auto-resize` na fonte `Verdana Bold-11-px-lowspace` fica 3px baixo e corta os
  descendentes (p, g, vírgula) da última linha. Ajustar a altura no Lua não basta, porque o motor refaz o
  auto-resize ao desenhar: desligar antes (`label:setTextAutoResize(false)`) e então
  `label:setHeight(label:getTextSize().height + 3)` (`fitText` em `game_charactertrade`).
- A borda direita (e a de baixo) de um widget é inclusiva: `anchors.right: outro.left` com `margin-right: 0`
  sobrepõe 1 px. Para encostar use `margin-right: 1`; um espaço de N px do QML oficial vira `margin-right: N+1`
  (botões do cabeçalho das mini windows, `layoutTitleButtons` em `game_containers`).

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
