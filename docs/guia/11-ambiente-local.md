# Ambiente local e pendências

Atualizado em **2026-11-30**; cada seção tem a própria data. Confirme antes de confiar: isto muda.

## Estado atual (2026-11-30)

- Pasta: `D:\OT SERVER\CLIENTES\otclient`, branch `main`; `origin` é o fork do usuário e `upstream` o oficial.
- Commits e push só quando o usuário pede. `graphics_resources.rcc/` fica só local.
- Servidor: Canary em `D:\OT SERVER\CANARY SERVER\canary-main`, protocolo **15.40** (desde 2026-12-01; entrar com 1540). `init.lua`: `http://127.0.0.1:8000/api/login`, porta 7175, protocolo 1540. Build do Canary: **local** (seção "Compilar o servidor Canary neste computador"); o texto sobre GitHub Actions abaixo é histórico.
- `data/things/` tem `1511` e `1525`; `data/sounds/` tem `1511`, `1513` e `1525`.
- Executáveis anteriores em `backup-exe/<data>-<motivo>/`. Ao abrir, o cliente apaga outros `otclient*.exe` da mesma pasta, mantendo o mais novo (`ResourceManager::launchCorrect`).
- `bin/` contém extras do pacote oficial.

## Versão do servidor (2026-11-28)

O `canary.exe` em `canary-main` passou a ser compilado da própria pasta (protocolo **15.25**): entrar com a versão **1525**. O executável anterior (22/11) aceitava 1511 e está em `D:\OT SERVER\backup\social-team-finder-2026-11-28\exe-2026-11-22`. Com 1511 contra o servidor novo o cliente falha ao entrar (`Unhandled opcode 0x00 ... previous opcode: 0xE5`, `invalid packet size`). Com 1525 o login funcionou (testado pelo usuário). `data/things/1525` já existe.

## Mensagem do depot (servidor, 2026-11-29)

- A pedido do usuário, `canary-main/data/scripts/movements/special_tiles.lua` passou a dizer quantos itens e slots o depot usa. Cópia anterior em `D:/OT SERVER/backup/depot-message-2026-11-29/`.
- O limite mostrado é 2000, o que `DepotChest` aplica de fato; `premiumDepotLimit` do `config.lua` não é usado pelo servidor. O número do stash é `getStashCount()` (pilhas, não unidades).

## Ordenação de containers no servidor (2026-11-29, compilada e instalada)

- Alterados em `canary-main`: `src/items/containers/container.hpp/.cpp` (`Container::sortItems`), `src/lua/functions/items/container_functions.hpp/.cpp` (binding), `data/scripts/creaturescripts/player/login.lua` (registra `ContainerSort`) e o novo `data/scripts/creaturescripts/others/container_sort.lua`. Originais em `D:/OT SERVER/backup/container-sort-2026-11-29/`.
- O `canary.exe` não é compilado nesta máquina: vem do GitHub Actions no fork `lucasgiovannibr/canary` (público). Esta versão é o branch `container-sort` (sai do `social-team-finder`; o workflow `build-windows-teamfinder.yml` ganhou esse branch), artefato `canary-windows-cmake-release`. Instalada em 2026-11-29; o executável anterior (28/11) está em `D:/OT SERVER/backup/container-sort-2026-11-29/exe-2026-11-28/`. Subiu sem erros e `Container.sortItems` existe; a ordenação foi testada em jogo pelo usuário.

## Pendências a verificar

As antigas pendências 1 (servidor salvo no `config.otml` sobrepõe o `init.lua`) e 2 (faltavam os assets 1525) deixaram de impedir o login: o usuário entrou com 1525 em 2026-11-28. A regra continua valendo: com host salvo e mais de uma entrada em `Servers_init`, a tela de login mostra o salvo.

### 3. Imagens da loja

As imagens estão em `D:\OT SERVER\WEBSITE\public\images\store`, servidas na porta 8000. O `coinImagesURL` do Canary deve ser `http://127.0.0.1:8000/images/store/`, **não** `localhost`: o `php artisan serve` escuta só em IPv4, o cliente tenta `::1` primeiro e isso consome o timeout de 2 s ("Cannot connect ... Cancelled" no `otclient.log`). Trocado no `config.lua` em 2026-11-29 (vale após reiniciar o servidor; ainda não conferido no jogo).

### 4. Painel inferior do login (observado em 2026-11-28)

Store Mount, Event Schedule e Boosted vêm de `Services.status` (`init.lua`), hoje `http://127.0.0.1:8000/api/login`, atendido por `D:\OT SERVER\WEBSITE` (`ClientLoginController`).

- Corrigido no site em 2026-11-28: a resposta agora leva `Content-Length` (sem ele o `HTTP.post` falhava com `Cannot read http body`) e o corpo JSON é lido mesmo rotulado como formulário (sem isso vinha `UNSUPPORTED_REQUEST_TYPE`).
- Boosted na abertura: `entergame.lua` (`preloadAssets`) carrega os assets da versão mostrada na tela de login, se estiverem instalados; sem eles não há aviso e o download fica para o login. Testado em 2026-11-28 com duas entradas em `Servers_init` e 1511 salva: criatura e boss apareceram. Com uma entrada só (`setUniqueServer`) não foi testado; hoje a entrada local usa protocolo 1525, sem `data/things/1525`.
- Janela da esquerda (Random Hint, Store Mount etc.): como o cliente oficial, que baixa `hints.json` e sorteia um item (não existe `showoff` no original). Endereço em `Services.hints` (`init.lua`); `bottommenu.lua` (`refreshHint`) baixa na abertura e a cada volta à tela de login, e usa a última lista se o download falhar.
- Formato: `[{title, richText, displayAfter?, displayUntil?}]`; `richText` é uma tabela HTML com `<img>` e texto. As datas em segundos Unix são escolha nossa (o formato oficial das datas não foi confirmado). Texto UTF-8 é convertido para Latin-1.
- Site: `GET /hints.json` (`HintsController`) usa as notícias `type = hint` (`title`, `summary`, `image`, `published_at`, `expires_at`). Em 2026-11-28 a migração de `expires_at` foi aplicada e o banco local recebeu 116 dicas do `rocketaac` (`app/Controller/Api/Hints.php`), com 35 imagens em `public/images/hints/`. Para repetir: `php artisan hints:import` (lê `database/data/hints.json`, não duplica). São textos do jogo oficial: alguns citam CipSoft e Tibia.
- O `events.json` devolvido tinha eventos de 2024, então Active e Upcoming ficam vazios.
- Janela Event Schedule (refeita em 2026-11-28 a partir de prints do cliente oficial, 780x566): `calendar.otui` tem a moldura e `bottommenu.lua` (`buildCalendarBoard`, `fillDayCell`) monta a grade de 6 semanas começando na segunda. Eventos do mesmo dia: maior `displaypriority` em cima; com mais de 3, aparecem 2 e uma linha `+N more` com tooltip. Navega de 1 mês atrás até 11 à frente. Testada só com eventos simulados. O ícone de temporada segue `isseasonal` (regra do oficial não confirmada).

## Task Board refeito (2026-11-30)

- Testado só offline (dados simulados); falta conferir no servidor, em especial a Preferred List.
- Executável novo (`Game::bountyPreferredAction` aceita o slot 0). Anterior em `backup-exe/2026-11-30-before-preferred-slot/`.
- Imagens novas copiadas de `D:\OT SERVER\CLIENTES\Imagens Tibia 15.40` (fornecidas pelo usuário).
- **Pendente, Elite Bounty Tasks** (Winter Update 2026): o Canary 15.25 não tem a mecânica nem o campo no protocolo.
- Talisman, recusa de compra e janela Soulseals corrigidos; executável anterior em
  `backup-exe/2026-11-30-before-talisman-shop/`.
- Tecla de atalho da Task Board em Options > Keybinds ("Show/hide Task Board", sem tecla padrão).

### Regras do servidor ajustadas ao oficial (2026-11-30)

Em `canary-main/data/modules/scripts/taskboard/` (valem após reiniciar o servidor); originais em
`D:/OT SERVER/backup/taskboard-rules-2026-11-30/`. Os testes `tests/lua/test_taskboard_module.lua` (78) foram
ajustados às regras novas e passam.

- Reroll também abandona a tarefa ativa; tarefa concluída precisa ser resgatada antes.
- Trocar a dificuldade não muda a lista mostrada: vale no próximo reroll ou resgate. Personagem novo começa em Beginner.
- Abates: Beginner 50-110, Adept 80-190, Expert 150-310, Master 300-600 (listas já geradas não mudam).
- Talisman sem aprimoramento dá 2.5% (5% no bestiário).
- A janela Soulpit recebe as criaturas já dominadas (`catalog.getMasteredRaceIds`).

### Soulpit por Soulseals e catálogo da loja (2026-11-30)

Originais em `D:/OT SERVER/backup/soulpit-shop-2026-11-30/`. Valem após reiniciar o servidor.

- Usar o obelisco da Soulpit (32375, 31157, 8) abre a janela Soulseals (nível 8, a até 3 sqm, pit livre). A luta
  é a mesma das soul cores, solo, e dá Animus Mastery. `SoulPit.startEncounter` (em
  `data-otservbr-global/scripts/quests/soulpit/soulpit_fight.lua`) serve às duas entradas.
- Elegíveis: criaturas comuns e incomuns (`BestiaryOccurrence <= 1`) que têm soul core. Custo 10 a 60 pela
  dificuldade. 2 minutos para escolher. `config.soulpit.raceIds` preenchido restringe a lista.
- A janela do cliente lista todas as criaturas; o servidor recusa com mensagem as que não são elegíveis.
- Loja: crystal coin, Falconer e Beastmaster (base e addons), montarias Antelope, Black Stag e Rapid Boar, e o
  bônus de Promotion Points. Cadastro em `taskboard/settings.lua` (`shopOffers`).
- Testado com o motor simulado; falta testar a luta no jogo.

**Ainda pendente no servidor**: Elite, Platinum e chances progressivas (adiados pelo usuário, 15.40).

### Revisão da Task Board (2026-11-30)

- Corrigido: durante a escolha da dificuldade semanal a janela fica vazia, como no oficial; abrir pelo Kill Tracker
  não pede a mesma aba duas vezes; "Bounty/Weekly Task Completed" aparece como aviso (textos nossos).
- Abas: com a dificuldade semanal pendente, Bounty e Shop continuam abertas (o aviso é só da aba Weekly). É
  inferência a partir de fontes de terceiros e do print; não há confirmação oficial.
- Soulseals: a lista mostra só criaturas com item "<nome> soul core" nos assets. Raras e muito raras com soul core
  ainda aparecem (o cliente não tem a ocorrência) e o servidor as recusa.
- Removidos os três eventos que o cliente nunca emitia. Avisos: Bounty usa `icon-infobanner-unlock` com a criatura,
  Weekly usa `icon-infobanner-weeklytask`.
- Fonte `cipsoftFont-wide` (nova, derivada de `cipsoftFont-alpha`: 1px entre letras e "%" redesenhado) no botão de
  aprimorar o Talisman.

## Correções da auditoria (2026-12-01)

- Reward Wall, Task Board, Soulseals, Highscores e nome de criatura fiendish; testado só offline (dados simulados).
- Executável novo (Soulseals semanais só a partir da 15.21 e horário do reset semanal no Lua). Anterior em
  `backup-exe/2026-12-01-weekly-soulseals-reset/`. A leitura do pacote semanal não foi testada com pacote real.
- **Servidor corrigido no mesmo dia** (Lua, vale ao reiniciar; originais em
  `D:/OT SERVER/backup/audit-server-2026-12-01/`):
  - Daily Reward: o resgate grátis exige a Reward Wall aberta num shrine (`daily_reward_shrine.lua` passa a
    posição) há até 15 min e o jogador a até 2 sqm dele, no mesmo andar. O byte do cliente é ignorado; fora
    disso o resgate gasta 1 Instant Reward Access. Um novo pedido da janela perto do shrine continua sendo de
    shrine. Teste: `tests/lua/test_daily_reward_shrine.lua` (7).
  - Preferred List (`rules.assignPreference`): só criatura sorteável (estrelas de alguma dificuldade), vaga
    ocupada só muda limpando (paga) e a mesma raça não fica em dois lugares. Teste novo em
    `tests/lua/test_taskboard_module.lua` (97 passam).
  - Opcode 227 termina com o custo de limpar e a base do custo de desbloquear as vagas; o cliente usa esses
    valores (10 e 300 com servidor antigo).
  - Jokers necessários: nada a mudar. O Canary gasta os jokers dos dias perdidos no login
    (`DailyReward.init`), então na janela o número necessário é sempre 0.
- Não há Lua instalado nesta máquina: os testes do servidor rodaram no LuaJIT do OTClient, com um módulo
  temporário que carrega o arquivo de teste num ambiente próprio (caminhos relativos à raiz do `canary-main`).

## Reward Wall e Daily Reward novos (2026-11-30)

Janela refeita e regras do Winter Update 2026 em `canary-main`; originais em
`D:/OT SERVER/backup/daily-reward-2026-11-30/`. Testado só offline (janela com dados simulados; script do servidor
com o motor simulado).

- **Vale ao reiniciar o servidor (Lua)**: sete recompensas novas, resgate com um clique, Cosmetic Tokens
  (KV `daily-reward/cosmetic-tokens`), XP Boost
  diário com tempo próprio que soma com o da Store, regeneração de stamina e soul das áreas de descanso pela conta.
- **C++ compilado e instalado em 2026-11-30** (`container-sort`, commit `e3614d4`, Actions run 46547003606): chance
  de weapon proficiency XP em dobro, regeneração de HP/mana das áreas de descanso pela conta
  (`Player::getRestingAreaBonusLevel`) e o XP Boost diário na janela de skills. Executável anterior em
  `canary-main/backup-exe/2026-11-30-daily-reward/`. Servidor iniciado e testado em jogo em 2026-12-03 (roteiro `22-roteiro-teste-daily-reward.md`, sem erro relatado, sem detalhe por caso).
- O push não disparou o build (GitHub tinha desativado o Actions do fork); foi disparado à mão com
  `gh workflow run 434030199 --ref container-sort`.

## Cosmetic Tokens na Store (2026-11-30)

- Servidor (Lua, vale ao reiniciar); originais em `D:/OT SERVER/backup/cosmetic-store-2026-11-30/`. Categorias com
  `cosmeticTokens = true` no catálogo: Mounts, Outfits, Decorations, Furniture, Beds e Hireling Dresses (a escolha
  de incluir as quatro últimas é nossa). 1 token = 1 coin; com várias quantidades, só a menor aceita tokens (como
  no print do oficial). Teste: `tests/lua/test_gamestore_cosmetic_tokens.lua`.
- Cliente testado offline (dados simulados) e, em 2026-12-03, **em jogo com o Canary real**: o usuário seguiu o roteiro `docs/guia/21-roteiro-teste-cosmetic-tokens.md` e relatou que funcionou (sem detalhe por caso; valor de `store_history.coin_type` da compra e logs não foram enviados).
- **Fonte oficial (notícia da Winter Update 2026, texto colado pelo usuário em 2026-12-03; tibia.com, TibiaWiki e
  Fandom bloqueiam leitura automática):** Cosmetic Tokens são moeda especial para itens cosméticos da Store
  ("such as outfits, mounts or house decorations", lista não exaustiva); 1 token vale 1 Tibia Coin; são
  **ligados ao personagem**. Daily Reward: dia 1 = 2 (Free) / 4 (Premium) e dia 5 = 3 / 6; o servidor já usa
  esses valores (`daily_reward.lua`). A notícia não diz nada sobre o pacote de compra, o History nem quais
  categorias exatas aceitam tokens: continuam suposição.
- **Categorias (confirmado em 2026-12-03):** o resumo do Community Manager Mirade (post 39616073, 29/10/2026,
  fórum oficial, thread 5002657, só a página 1 do PDF em `D:\OT SERVER\TibiaWiki`) lista mounts, outfits, house
  decorations, furniture, beds e hireling dresses, exatamente as seis do nosso catálogo; 1 token = 1 Tibia Coin;
  character-bound. O resumo do tópico cita respostas oficiais de 29/10 sobre "buying with Cosmetic Tokens" e
  "categories"; o usuário colou as respostas oficiais das páginas 2 a 7 (Mirade, 2026-12-03): **o pagamento é
  inteiro em tokens ou inteiro em Tibia Coins, sem misturar** (ex.: outfit de 750 coins com 200 tokens não
  pode pagar 200 tokens + 550 coins); sem tokens retroativos; a streak não zera com o update. Continua sem
  fonte: só a menor quantidade aceitar tokens, e como o History mostra a compra. O manual da Store não diz quais
  categorias aceitam tokens.
- **Protocolo 15.40 (2026-12-03):** o byte novo do `0xFC` de compra é o campo `buyWithCosmeticTokens` (nome
  achado em `client.exe` oficial; ordem u32 id, bool, u8 tipo confere com `protocolgamesend.cpp` e `parsers.lua`).
  Home: cliente e servidor usam o mesmo formato próprio (oferta única com o byte de tokens depois do estado, e
  os dois `u32` da promoção), então o OTClient 15.40 fica consistente; só o cliente oficial divergiria. O bool
  no fim de cada sub-oferta é, com alta probabilidade, "esta quantidade aceita tokens": o `TQmlStoreOffer` oficial
  (metadados do `client.exe`) tem as propriedades `quantities`, `cosmeticTokenQuantities`, `canBeBought` e
  `oneOrMoreQuantitiesDisabled`, ou seja, a decisão é por quantidade; o próprio byte não tem nome, e o
  consumidor do campo não foi seguido no Ghidra. A janela de confirmação oficial tem a propriedade
  `buyWithCosmeticTokens`, então a escolha de pagar com tokens também acontece na confirmação. O enum oficial de moeda da Store inclui
  `STORE_CURRENCY_COSMETIC_TOKENS`, o que sugere que o History oficial também carrega tokens. **Valores
  lidos da tabela `{ponteiro, tamanho, valor}` do `client.exe` (offset de arquivo 31992272, 24 bytes por
  entrada): TIBIA_COINS 0, TRUSTED_TIBIA_COINS 1, TOURNAMENT_COINS 2, COSMETIC_TOKENS 3.** Por isso o
  `coin_type` do token no History passou de 2 para 3 (cliente `COSMETIC_TOKEN_COIN_TYPE` e servidor
  `GameStore.CosmeticTokens.HistoryCoinType`, original em `D:\OT SERVER\backup\cosmetic-history-cointype-2026-12-03\`).
  Linhas antigas gravadas com 2 ficam com ícone de moeda comum; para corrigir (não rodei, banco não tocado):
  `UPDATE store_history SET coin_type = 3 WHERE coin_type = 2;`. Vale ao reiniciar o servidor.
- **Regra da menor quantidade (confirmada pelo usuário em 2026-12-03):** só a menor quantidade de cada produto aceita
  tokens; é o que o servidor faz (`gamestore.lua`).
- **Telas e estados (2026-12-03, teste offline com jogador e pacotes simulados, 1540):** o saldo de tokens fica
  sempre visível a 6 px à esquerda do History (a partir da 15.40, `initTokenBox`; antes só depois da lista de
  ofertas); preço em coins, "or" e preço em tokens, cada um com o seu botão Buy; o botão de tokens desativa e o
  preço fica vermelho quando o saldo não cobre; produto configurável (nome, sexo) não ganha botão de token;
  clique no botão de token chama `buyStoreOffer(id, 100)`; a linha do History com `coin_type` 3 usa o ícone do
  token. Falta testar em jogo (compra real, pacote `0xFC` com o byte, resposta do servidor).
- **History (2026-12-03):** o manual oficial descreve o History só como transações de Tibia Coins (verde soma,
  vermelho subtrai), também no site; não descreve linha de token. Mantemos a linha com o ícone do token
  (`coin_type` 2) como suposição nossa, sem o nome do personagem (o History é da conta, o saldo é do personagem).
- A compra entra no History da conta com o ícone do token. Não há confirmação de como o oficial registra.

## Casks e revalidação da compra (2026-12-03)

- Servidor (Lua, vale ao reiniciar; originais em `D:/OT SERVER/backup/store-casks-2026-12-03/`):
  - Casks: a categoria `Casks` (`catalog/consumables_casks.lua`) tem `transferableOnly = true`; `gamestore.lua` marca cada
    oferta e `canPayForOffer`/`makeCoinTransaction` (`player.lua`) cobram só as coins transferíveis, nunca as normais. Alerta:
    "You don't have enough transferable coins.". O cliente já seguia essa regra (nome termina em "Cask").
  - Revalidação: `parseBuyStoreOffer` (`parsers.lua`) chama `canBuyOffer` também na compra com coins (antes só com tokens), então um
    pacote forjado não compra produto indisponível, já possuído ou desativado; o aviso é o motivo do `canBuyOffer`.
- Testes: `tests/lua/test_gamestore_purchase_rules.lua` (novo; casks com coins normais recusados e sem cobrança, com
  transferíveis comprados, oferta não-cask ainda usa coins normais, montaria já possuída recusada, oferta desativada
  recusada). Os demais testes da Store do servidor também passam (bootstrap, entregas, tokens, banners, task board).
  `test_gamestore_cosmetic_tokens.lua` foi corrigido (jogador simulado sem `getClient` desde a 15.40 e `coin_type` 3).
  Rodados no LuaJIT do OTClient com módulo temporário. **Falta ver em jogo** (comprar um cask só com coins normais e
  com transferíveis; tentar comprar algo já possuído).

## Destino dos banners da Home (2026-12-03)

- Servidor (Lua, vale ao reiniciar; originais em `D:/OT SERVER/backup/store-banners-2026-12-03/`): `HomeBanners.offers`
  em `data/modules/scripts/gamestore/gamestore.lua` (nome do produto na mesma posição de `images`: "Full Armoured
  Archer Outfit" e "Podium of Tenacity") e `sendHomePage` em `data/libs/gamestore/senders.lua` manda o id da oferta no
  banner tipo 4 (0 se o nome não existir). O cliente não mudou: `openBanner` pede a oferta e a Store abre a categoria
  com ela focada.
- Teste: `tests/lua/test_gamestore_home_banners.lua` (catálogo real: cada banner resolve para uma oferta e uma
  categoria). Rodado no LuaJIT do OTClient com módulo temporário. **Falta ver em jogo** (clicar nos dois banners).

## Perguntas em aberto

- ~~Quais versões de cliente precisam ser suportadas?~~ Decidido em 2026-12-05: só a versão em desenvolvimento (hoje 1540), ver `29-versao-unica.md`.
- Quais plataformas serão distribuídas?

## Ambiente de compilação (funcionando em 2026-11-25)

Compilar:

```powershell
& "D:\OT SERVER\CLIENTES\otclient\tools\build_local.cmd"
```

A saída é `D:\OT SERVER\CLIENTES\otclient-build\bin\otclient.exe`. Para usar na raiz, fazer backup do atual e copiar `otclient.exe` e `otclient.pdb`.

- Visual Studio 2026 (18.12, MSVC 14.52) com ATL e idioma inglês.
- `D:\vcpkg` fixado no commit `builtin-baseline` do `vcpkg.json`. Com o vcpkg mais novo, a biblioteca `angle` falha (Python 3.15). Ao atualizar o baseline, fazer `git checkout` do novo commit e `bootstrap-vcpkg.bat`.
- Build em `D:\OT SERVER\CLIENTES\otclient-build` (escolha do usuário; compilou apesar dos espaços no caminho, com as bibliotecas vindo do cache do vcpkg). O projeto exige que `vcpkg_installed` fique dentro da pasta de build. Recompilar as bibliotecas do zero nesse caminho não foi testado.
- `VCPKG_ROOT` não está gravado no sistema; o script define.
- Primeira compilação das bibliotecas: 23 min.
- O executável novo abriu e fechou sem erros no log. O usuário entrou no jogo e confirmou os cursores animando (2026-11-25).

## Details do History (2026-11-29)

Código enviado ao fork (`container-sort`, commit `fa1fea9`) e já copiado para a pasta local do Canary.
O `canary.exe` do build (Actions, run 46323467564) foi instalado em 2026-11-29; o anterior está em
`canary-main\backup-exe\2026-11-29-history-details\`. Falta iniciar o servidor (a migration 60 cria
`store_history_market`) e testar uma venda real. Só vendas de coins feitas depois disso aparecem no
History com Details.

## Pendências da Store (2026-11-29)

Character Auction e destino do clique nos banners da Home: ver a seção "Pendente" de `docs/analise-store.md`.

## Customise Character refeita (2026-11-29)

- Layout em `modules/game_outfit/outfitwindow.otui` (752x534), o mesmo da janela "Try On" da Store;
  `data/styles/40-outfitwindow.otui` ficou só com os estilos usados por outras telas.
- Figuras novas: `data/images/ui/outfits/floor-stone.png` (montada com os pisos de
  `tryhireling-floor.png`, recortados de print do cliente oficial; o piso não existe em
  `graphics_resources.rcc`). O "i" é o oficial `show-gui-help-grey` (hoje em `data/images/icons/`).
- "Random Mount" exigiu C++: `g_game.onOutfitWindowMountState(mounted, randomMount)` e
  `g_game.changeOutfit(outfit, randomMount)`. Executável anterior em `backup-exe/2026-11-29-before-random-mount/`.
- Com "Mount" desmarcado o cliente envia montaria 0, porque o servidor monta sempre que recebe uma.
- Testado só offline (dados simulados).
- Presets: lista de uma coluna (218x100); "New" não marca o preset; Rename, Save e Delete só com um marcado;
  com "Preset" escolhido as cores ficam fechadas. No "Ok", partes não possuídas de um preset ficam de fora.
- Wings, aura, efeitos e shader não existem no oficial: só aparecem quando o servidor envia. Estilo criado
  dentro de painel com `layout` não pode ter `anchors` (o cliente aplica o estilo pela metade).

## Menus de clique direito e janela de inspect (2026-11-30)

- Refeitos pelos prints (próprio personagem, jogador, NPC, monstro e Inspect Character); detalhes em
  `06-interface.md`. Textos novos traduzidos em `data/locales/pt.lua` (Latin-1).
- Testado só offline (dados simulados). Falta conferir no servidor: o relatório de coordenada (vai para
  `data/reports/bugs/<nome>/report.txt`) e a resposta do inspect do próprio personagem.
- O servidor manda o nome do outfit sem os addons e só mostra o cônjuge se ele existir.
- Layout da janela de inspect refeito em OTUI. Exigiu C++: `UICreature:setSharpScaling` (padrão desligado,
  as outras telas não mudam). Executável anterior em `backup-exe/2026-11-30-before-sharp-creature/`.
- **Resolvido em 2026-12-06 (ver seção Report Statement).** Antes: Report Name e Report Bot/Macro só eram gravados depois de reativar, em
  `src/server/network/protocol/protocolgame.cpp`, a linha comentada `// case 0xF2: parseRuleViolationReport(msg); break;`
  e recompilar o Canary. Até lá o envio é descartado sem mensagem. O arquivo vai para `data/reports/players/`
  (conferir se a pasta existe). Report Coordinate e Ctrl+Z já são aceitos.

## Report Statement (2026-12-06)

"Report Statement" no menu de botão direito de uma fala de outro jogador (console) abre a mesma janela de três passos
do Report Name, em `modules/game_bugreport/report.lua` (`showStatementReport(nome, texto, id)`).

- **Pacote** `0xF2 RULEVIOLATIONREPORT` (conferido em `pacotes 1540`): `u8 tipo, u8 motivo, string nome, string
  comentário`, `string tradução` se tipo != 2 (bot), `u32 id da fala` se tipo 1 (statement; os tipos 3 e 4 também levam
  o `u32`). Tipos: 0 nome, 1 statement, 2 bot, 3 nome de hireling, 4 texto.
- **Id da fala**: é o `u32` que abre o `0xAA TALK`. O C++ já o lia e descartava; agora `Game::processTalk` o entrega
  como 7º argumento de `g_game.onTalk`, e o console guarda `{ id, text }` em `label.statement` de cada linha. O Canary
  manda id só em `sendCreatureSay`/`sendToChannel` de jogador; onde ele manda 0, o report segue com 0.
- **`0x9D GETTEXTFORREPORT` não é do Report Statement.** O decompilado (`funcoes/140684860.c`) grava posição, `u16` e
  `u8`: é o endereço de um objeto do mapa. Serve ao "Report Text" (texto escrito por jogador em item), descrito na
  seção seguinte.
- **Textos**: títulos, motivos e explicações são os do cliente oficial (`bin/client.en.qm`, chaves
  `*_reason_caption` e `*_statement_example`; "Add details on the statement report.", "Statement:").
- **Motivos conferidos no `client.exe` (2026-12-06):** `FUN_1406b0410(tipo)` devolve, para cada tipo, a lista de
  `{ legenda, explicação, código }`. Ordem e códigos do cliente são os dela: nome e hireling 11 motivos (códigos 0, 2,
  3, 4), statement 27 (5 a 20), bot 1 (13), texto 22. Os códigos são os mesmos do `RuleViolationReasons_t` do Canary.
  A lista de statement tinha duas trocas de ordem (religious antes de off-topic; applicable law antes de Tibia Service
  Agreement), corrigidas. A extração está em `ghidra-scripts` (`consultar.ps1 addr:1406b0410`). **Sem referência:** o
  layout do resumo (caixa "Statement:" acima da tradução) não tem print. As explicações dos motivos de **nome** aqui
  são resumidas; as do oficial (`*_name_example`) são longas e trazem exemplos de nomes.
- **Desvio do oficial, de propósito:** o comentário enviado leva `[motivo]` na frente (vários motivos dividem um
  código) e `[statement: texto]` no fim, porque o Canary não guarda o que foi dito.
- **Servidor (2026-12-06):** o `case 0xF2` foi reativado em `src/server/network/protocol/protocolgame.cpp` do Canary
  (estava comentado; original em `D:\OT SERVER\backup\report-0xF2-2026-12-06\`). Vale para Report Name, Statement e
  Bot/Macro. O servidor grava em `data/reports/players/<quem>-<alvo>-<tipo>.txt` e responde com uma mensagem. Build local
  instalada no mesmo dia; `canary.exe` e `.pdb` anteriores em `backup-exe/2026-12-06-report-0xF2/` (pasta do servidor).
- **Testado:** offline, suíte `bugreport` (8 casos: id da fala pelo leitor C++ do `0xAA`, janela, e os bytes do
  `0xF2` para statement, nome e bot) e as outras seis suítes. **Em jogo (2026-12-06, pelo usuário):** o report
  funcionou com o `otclient.exe` e o `canary.exe` novos.

## Report Text (2026-12-06)

"Report Text" no menu de botão direito de um item em que jogador escreve (quadro-negro, carta, livro, etc.). A janela
é a mesma de três passos do Report Statement (`modules/game_bugreport/report.lua`, `showTextReport(autor, texto, id)`).

- **Fluxo, conferido no `client.exe` 15.40 (Ghidra):** o menu só mostra a opção em item com a flag `reportable` dos
  appearances (campo 47 do proto; 96 itens na 15.40). O clique manda `0x9D GETTEXTFORREPORT`; a janela só abre quando
  o servidor responde `0x81 TEXTFORREPORT`. O envio final é o `0xF2` com **tipo 4** (`FUN_140483050`: a ação `0x9c`
  abre o diálogo com tipo 4; `0x9b`, hireling, com tipo 3).
- **Dois caminhos no oficial.** (1) Menu do objeto: `0x9D` → `0x81`, descrito abaixo. (2) Botão "Report Text" da
  janela Edit Text/Show Text (`0x96`), que é o caminho comum para carta e livro: aparece quando o item é
  `reportable`, o texto não está vazio e há autor (`FUN_1403c8040`), e o clique abre o report direto com o autor, o
  texto e o `u32 id` da janela do `0x96`, sem novo pedido ao servidor (`FUN_140160300`, caso 7).
- **Janela Edit Text** (`modules/game_textwindow`, refeita em 2026-12-06 pelo print oficial): 313x444, caixa de texto
  281x309 em (16, 77), separador em y=397, botões de 20 px em y=408 ("Report Text" 64 px à esquerda, "Ok" e "Cancel"
  de 43 px à direita), item em (16, 32) e frase em (59, 29). Frases oficiais (`client.en.qm`, chaves `edit_text_*`):
  "You read the following, written by %1 on %2." / "...written by %1." / "You read the following." / "It is
  currently empty." (editável) / "It is empty.", mais "You can enter new text." em outra linha quando editável. O
  Canary manda a data como `2026-12-06 04:08:15.0000000`; o cliente mostra no formato oficial (`06. Dec 2026`).
  **Editável** segue o oficial (`FUN_1403c8040`): item com flag `write` sempre; com `write once` só enquanto o texto
  está vazio (na estrutura do tipo de objeto do cliente as flags ficam em sequência: multiuse, write, write once,
  reportable, wrap, unwrap). Guarda local: limite 0 vindo do servidor deixa só leitura. Na 15.40 todo item `write`
  também é `reportable`. O `bool` do `0x96` depois do autor é **`RecentlyTraded`** (assinatura de
  `TEditTextController::showEditTextDialog`: EditIdentifier, Text, MaximumTextLength, pAppearanceInstance,
  TextAuthor, RecentlyTraded, TextDate): o autor é um personagem transferido de conta nos últimos 30 dias.
- **Avisos da janela Edit Text (feito em 2026-12-06):** o `EditTextDialog.qml` do oficial tem dois, entre a frase e a
  caixa de texto (ordem tirada das strings do QML no `client.exe`: `descriptionText`, `phishingWarning`,
  `recentlyTradedWarning`, `editTextArea`). (1) **Phishing** (`showPhishingWarning`, a flag que estava sem nome):
  ligado quando o item é a *stamped letter* dos ids especiais do `appearances.dat`
  (`special_meaning_appearance_ids.stamped_letter_id` = 3506 na 15.40) e há autor; imagem
  `warning-triangle.png` (32x32) e texto "Beware of hacking! Do not follow any links in this letter!"
  (`edit_phishing_warning`, estilo `MessageCritical`). (2) **Personagem negociado** (`showRecentlyTradedWarning` =
  byte `RecentlyTraded` do `0x96`): imagem `show-gui-help-orange.png` (12x12) e texto "Traded character: ..."
  (`edit_recently_traded_warning`, estilo `MessageWarning`). No cliente: `g_things.getStampedLetterId()`, sétimo
  argumento `recentlyTraded` em `g_game.onEditText`. Imagens oficiais do rcc (`data/images/skin/`). O Canary manda
  sempre 0 no byte, e isso está certo: o Canary não tem transferência de personagem entre contas (nem Char
  Bazaar), então nenhum autor é "negociado". Só faz sentido ligar o byte se um dia o servidor ganhar essa função.
- **Layout e cores da janela Edit Text (conferidos em 2026-12-06, lidos do QML compilado dentro do `client.exe`):**
  o topo é uma coluna com **10 px** entre os blocos (`TibiaStyle.marginUnrelated` = 2 x `marginRelated`, que é 5):
  linha do item (32x32) com a frase, aviso de phishing, aviso de personagem negociado e a caixa de texto. Dentro de
  cada linha também são 10 px entre a imagem e o texto. Cada linha tem a altura do seu texto (13 px por linha,
  `defaultTextLineHeight`) e no mínimo 32 px, com as partes centralizadas. No aviso de personagem negociado a imagem
  12x12 fica centralizada numa caixa 32x32, então os três textos começam no mesmo x. Cores: `MessageCritical` =
  `red2` = **`#D33C3C`** e `MessageWarning` = `orange1` = **`#FF9854`** (tabela `textColors` do `TibiaStyle`). A
  coluna começa em y=28 e a caixa de texto termina em y=386; com frase de três linhas dá o item em y=32 e a caixa em
  y=77, como no print oficial; com frase de até duas linhas a caixa sobe para y=70. No Edit List o oficial mostra
  `edit-list-logo.png` no lugar do item (feito). Tudo em `placeRows` de `textwindow.lua`. Outros valores do
  `TibiaStyle` lidos ali: botão 43x20, linha de título 17, moldura 4, margem do conteúdo à moldura 12.
  Leitor das unidades QML (`qv4cdata`) usado para isso:
  `D:\OT SERVER\PARSE-CLIENT\ghidra-scripts\qml_unidade.py`.
- **`0x9D`** (`FUN_140684860`): posição, `u16` id do item, `u8` índice na pilha; o mesmo endereço do look.
  `g_game.requestTextForReport(thing)` → `ProtocolGame::sendGetTextForReport`.
- **`0x81`** (`FUN_140674fc0` lê, `FUN_140566af0` usa): `u32 id`, `string texto`, `string nome de quem escreveu`. A
  ordem das duas strings foi conferida no assembly (a primeira vira o texto, a segunda o nome).
  `ProtocolGame::parseTextForReport` → `g_game.onTextForReport(id, texto, autor)`.
- **`0xF2` tipo 4:** nome = quem escreveu, comentário, tradução e o `u32 id` recebido no `0x81`.
- **Thing:** a flag ficou em `ThingFlagAttrReportable`; `Thing:isReportable()` e `ItemType:isReportable()` no Lua.
- **Textos oficiais** (`client.en.qm`): "Report Text", "Add details on the text report.", "Text:", "Please verify
  your Text report...".
- **Motivos do texto (conferido):** lista própria de 22, a do statement sem os cinco de chat (repetição, texto sem
  sentido, off-topic, idioma, informação falsa à CipSoft), mesma ordem, códigos e explicações.
- **Comentário igual ao oficial (2026-12-06):** o `0xF2` leva só o que o jogador digitou. As etiquetas `[motivo]`,
  `[statement: ...]` e `[text: ...]` que o cliente juntava saíram: o motivo já vai no byte do pacote e a fala ou o
  texto o servidor acha pelo `u32 id` (ver "Prova no servidor" abaixo).
- **Explicações em português (2026-12-06):** `explain()` em `report.lua` passa cada frase da explicação por `tr()`;
  as 42 frases estão no fim de `data/locales/pt.lua` (tradução própria: o oficial só existe em inglês). As listas
  de nomes de exemplo ficam como o oficial escreve. O resto da janela (títulos dos passos, nomes dos motivos)
  continua em inglês.
- **Espera entre reports (conferido e feito):** depois de um report enviado, o oficial recusa abrir outro de qualquer
  tipo por 10 minutos (`FUN_1404836d0`, `secsTo < 600`) com "Report failed. Please wait a few minutes before you
  report again as your previous report is currently still processed." (`new_report_too_soon_error`). O oficial cria
  a mensagem com o modo `0x1e`, que no tratador de mensagens anda junto do `0x11` (login): é a mensagem de
  **status** (branca embaixo da tela e no console; `MESSAGE_STATUS = 30`). Aqui sai por `displayStatusMessage` e a
  espera zera ao sair do jogo (`resetReportWait`).
- **Motivos de nome (conferido e feito):** 11, na ordem e com os códigos do `FUN_1406b0410` (0 nos seis ofensivos, 2
  nos três de propaganda, 3 religião/política, 4 apoio a violação). As explicações agora são as oficiais inteiras
  (`client.en.qm`, chaves `*_name_example`, com os exemplos "Illegal"/"Legal").
- **Report Name de hireling (feito, tipo 3):** o menu oficial de criatura (`FUN_1407090a0`) oferece "Report Name"
  (`context_report_hireling_name`) no hireling e cria `TGameActionReportHireling` (ação `0x9b`) com o nome e o id da
  criatura; a janela e os 11 motivos são os de nome e o `0xF2` vai com tipo 3 e o `u32` id da criatura no fim.
  `showHirelingReport(nome, idDaCriatura)` em `report.lua`; opção no menu em `gameinterface.lua`.
  **Como reconhecer o hireling (conferido em 2026-12-06):** pelo byte "balão"/ícone de NPC do registro de criatura
  (`0x61`/`0x62`, depois do tipo e da vocação) igual a **7** (`NpcIconHireling`, o `SPEECHBUBBLE_HIRELING` do
  Canary). O oficial converte esse byte ao aplicar o registro na criatura (`FUN_1406e3160`): 1→1, 2→2, 5→3, 7→4 e
  qualquer outro valor→0; o menu (`FUN_1407090a0`) testa o valor interno 4, ou seja, o 7 do pacote. 
- **Ícones de NPC iguais ao oficial (feito em 2026-12-06):** o cliente oficial 15.40 só conhece quatro balões: 1
  conversa, 2 comércio, 5 viajante e 7 hireling; a folha oficial `images/creatures/hud/flags/npc-categories.png`
  (72x18) tem só esses quatro. Qualquer outro valor vira "sem ícone", inclusive 3 (quest) e 4 (quest+comércio) que
  o Canary ainda manda para alguns NPCs. O leitor C++ do registro de criatura agora faz a mesma conversão
  (`protocolgameparse.cpp`; enum `Otc::CreatureIcons` com os quatro valores), `getIconImagePath` só conhece os
  quatro, as imagens `icon_quest.png` e `icon_tradequest.png` (não oficiais) saíram e `icon_chat.png` passou a ser
  o quadro oficial da folha (o antigo era de um tema antigo; os outros três já eram idênticos à folha). O botão de
  chat do modo de tela estendida usa o mesmo arquivo. Efeito em jogo: NPC que o Canary marca como quest fica sem
  balão, como no oficial. Servidor não alterado.
- **Servidor (Canary, 2026-12-06):** `parseGetTextForReport` passou a responder o `0x81` quando o item tem texto e
  autor (atributos `TEXT` e `WRITER`); sem autor responde "There is no text written by a player to report.". O `u32 id` enviado é o id da lista de provas (ver "Prova no servidor"); antes era a data do texto. `parseRuleViolationReport` lê a tradução em todo tipo menos bot e o `u32` nos tipos 1, 3 e 4;
  `REPORT_TYPE_HIRELING = 3` e `REPORT_TYPE_TEXT = 4` entraram no enum e no Lua. Originais em
  `D:\OT SERVER\backup\report-text-2026-12-06\`. O report cai no mesmo arquivo
  `data/reports/players/<quem>-<autor>-4.txt`.
- **Prova no servidor (Canary, 2026-12-06; `canary.exe` trocado no mesmo dia, o anterior em `backup-exe/2026-12-06-report-evidencia/` na pasta do servidor; **em jogo (2026-12-06, pelo usuário):** Report Text gravou a linha `Text:` e o comentário sem etiquetas; Report Statement ainda não visto com o exe novo):** em
  `protocolgame.cpp` há uma lista em memória das últimas 20000 falas e textos (`rememberReportedWords` /
  `findReportedWords`: id, autor, palavras). O id da fala do `0xAA` e o id do `0x81` saem do mesmo contador, no
  lugar dos três contadores separados e da data usada como id. No `0xF2` o servidor procura o id (e confere o
  autor); no tipo 4 vindo da janela Edit Text usa o texto do item aberto. O que achou vai como sétimo argumento
  de `Player:onReportRuleViolation` (`reportedText`) e `data/events/scripts/player.lua` grava a linha
  `Statement:` ou `Text:` no arquivo do report ("(not found on the server)" quando não acha, por exemplo depois de
  reiniciar o servidor). Originais em `D:\OT SERVER\backup\report-evidencia-2026-12-06\`; build em
  `D:\canary-build\bin\canary.exe`.
- **Testado:** offline, suíte `bugreport` (27 casos: o registro de criatura do `0x6A` pelo leitor C++ com cada byte
  de ícone de NPC (1, 2, 5 e 7 ficam, os outros viram 0), o comentário sem etiquetas, a explicação traduzida, o `0x81` pelo leitor C++ abrindo a janela, os bytes do `0xF2`
  tipos 3 e 4, resposta sem texto ou sem autor, a flag `reportable` nos appearances, a janela Edit Text (frases,
  data, botão visível ou não, report pelo botão com o id da janela, Show Text, Edit List, editável pelas flags,
  avisos de phishing e de personagem negociado, byte `RecentlyTraded` do `0x96` pelo leitor C++), ordem dos motivos,
  explicação oficial dos motivos de nome, espera de 10 minutos e os **bytes do `0x9D`** capturados do envio C++;
  mais uma captura da janela) e as outras seis suítes. Envio C++ em teste: `protocol:setTestCapture(true)`, chamar
  a função de envio e ler `protocol:takeTestSent()`. **Só offline (ainda não vistos em jogo):** avisos da janela,
  Report Name de hireling, mensagem de espera no canal de status e a opção "Report Text" do menu do item. **Em jogo (2026-12-06, pelo usuário):** o report de
  texto funcionou com o `otclient.exe` e o `canary.exe` novos (`canary.exe` anterior em
  `backup-exe/2026-12-06-report-text/`, na pasta do servidor).

## Revisão das telas de menus, inspect, denúncias e trade (2026-11-30)

- Corrigidos: pedido de inspect sem resposta expira em 5s; bug report em protocolo até 10.00 usa `g_game.reportBug`;
  `uitextedit.lua` não falha mais quando o widget é destruído antes do evento da barra de rolagem.
- Sem print de referência: trade com contraproposta, inspect de item avulso, menu no Classic Controls.
- Ainda em inglês no cliente em português: janela de inspect, parte das janelas de denúncia e o aviso do trade.
- Report Statement (chat) continua só com aviso; o Canary aceitaria (`REPORT_TYPE_STATEMENT`) junto com o 0xF2.

## Revisão da Cyclopedia (2026-11-30)

- Correções no cliente (Items, Bestiary, Charms, Bosstiary, Boss Slots, Map, Magical Archive) testadas só offline, com dados simulados.
- Pontos do servidor Canary encontrados e **não alterados**:
  - Remover boss do slot desconta o gold sem checar o saldo (`Game::playerBosstiarySlot`).
  - O teto do Animus Mastery compara 4.0 com o multiplicador (~1.02), então nunca limita (`AnimusMastery::getExperienceMultiplier`).
  - Atribuir charm maior a criatura sem bestiary completo é recusado sem mensagem (o cliente agora nem oferece).
- O pacote 0xD9 (estágio do bestiary mudou) agora atualiza a aba aberta (Bestiary ou Charms); testado só com o pacote simulado.

## Protocolo 15.40 da Roda (2026-12-01)

- Executável novo com a leitura e o envio 15.40 da Roda e do Gem Atelier (só `>= 1540`); anterior em
  `backup-exe/2026-12-01-before-wheel-1540/`. Detalhes e pendências em `docs/analise-update-1540.md`.
- Testar pacotes sem servidor: `g_game.playRecord('arquivo.cam')` lê `records/` (linhas `< ms hex`). A partir da
  1405 o primeiro pacote começa com um byte de padding. Sem os assets da versão, o `game_things` volta a versão
  para 0.
- `data/things/1540` e `data/sounds/1540` carregam (versão na lista do `gamelib`, `staticdata` novo no C++).
  O servidor ainda é 15.25: continuar entrando com 1525.
- 2026-12-01: `game_wheel` é só 15.40. Com o servidor 15.25 (versão 1525) **a Roda do Destino não abre** até o
  Canary passar para 15.40. A versão anterior está no git (HEAD).

## Canary 15.40 (2026-12-01, ainda não compilado)

- Mudado só em `D:\OT SERVER\CANARY SERVER\canary-main` (originais em `D:/OT SERVER/backup/canary-1540-wheel-2026-12-01/`):
  `CLIENT_VERSION` 1540 (o servidor passa a recusar 1525), Roda com 8 encaixes por qualidade, Reshape (`0xE7` ação 2),
  pacotes `0x5F` e `0x62` no formato 15.40, perks das fatias e augments por vocação como no planner oficial, Roda
  em qualquer protection zone. `data/items/appearances.dat` é o da 1540; `proficiencies.json` continua o da 1525.
- **Não foi compilado nem testado**: o build é no fork (`lucasgiovannibr/canary`, branch `container-sort`). Ao enviar, a
  base do fork conferiu com os arquivos locais (fora o fim de linha).
- Até trocar o `canary.exe`, entrar com **1525** e manter `init.lua` em 1525. Depois do novo executável, `init.lua`
  (`protocol = 1540`) e a versão 1540 na tela de login.
  Thousand Fist Blows não existem como magia), mods supremos novos, `proficiencies.json` 1540, Daily Reward oficial,
  Task Board Elite/Platinum no protocolo, Store com Cosmetic Tokens no formato oficial.


### Magias novas da 15.40 no cliente

Ethereal Barrage, Divine Barrage, Shield Slam, Death Echo, Thousand Fist Blows e Forked Thorns (ids oficiais desde 2026-12-05: 303, 302, 316, 310, 301 e 318; antes 298–303) estão em `modules/gamelib/spells.lua`. Os ícones oficiais foram **acrescentados** no fim das folhas `spell-icons-32x32.png` e `spell-icons-20x20.png` (tiles 187–192), sem trocar a folha: a folha oficial da 15.40 reordenou os tiles a partir do 109 e trocá-la obrigaria a refazer todos os `clientId`. Os mesmos ícones entraram nas folhas `icons-9.png` e `icons-9-off.png` do `game_proficiency` (tiles de 64 px na linha 192, a partir de x=320) e em `SpellAugmentIcons`. Forked Glacier (id 304, `exevo fur frigo`, ícone tile 193 e offset `704 192`) cadastrada do mesmo jeito; o script do Canary é `forked_glacier.lua`.

### Magias e efeitos da 15.40: estado e pendências

- Magias registradas (cliente `spells.lua` + Canary `data/scripts/spells`): ids oficiais 300–319 desde 2026-12-05 (antes 298–314; tabela em `26-roteiro-mira-e-icones.md`, seção 4.3). As folhas `spell-icons-*` passaram a ser os arquivos oficiais inteiros e o `clientId` é o `iconIndex` oficial. Ataque: Ethereal Barrage, Divine Barrage, Shield Slam, Death Echo, Thousand Fist Blows, Forked Thorns, Forked Glacier, Lesser Mystic Repulse, Shield Bash. Stances (só alternam o estado em `_G.ActiveStances`; o efeito no combate falta): Master of Decay/Flames/Thunder, Elemental Synthesis, Shared Conservation, Divine Defiance, Aura of Sapped Strength, Aura of Exposed Weakness. Ícones acrescentados nas folhas de 32 e 20 px (tiles 187–203).
- Efeitos: todos os ids do assets 1540 (até 353) têm `CONST_ME_*` no Canary (`utils_definitions.hpp`); os sem nome são `CONST_ME_EFFECT_<id>`. Precisa compilar o Canary para valer.
- A lista completa de pendências está na memória `pendencias-1540`.

### Modos de mira das magias (15.40)

- Regra do jogo (wiki, Vocation Adjustments 2026): magias com posição podem ser lançadas **com crosshair** (clique no mapa), **na posição do cursor** ou **nos pés do alvo** (nos do jogador, sem alvo). Só o Death Echo usa isso hoje; o Thousand Fist Blows não tem modos de mira, só atinge o alvo e a área ao redor (alcance não confirmado, deixei 1).
- Cliente: módulo `modules/game_spellaim` troca `g_game.talk` e, para as palavras de `AIMED_SPELLS`, descobre a posição pelo modo (a opção global **Spell aim mode** foi removida em 2026-12-02: o modo agora é escolhido por botão em Target Options; sem escolha, crosshair) e a envia por extended opcode **228** (`x,y,z,palavras`) antes de falar a magia. O crosshair usa `startSpellAim`/`finishSpellAim` em `game_interface/gameinterface.lua` (clique esquerdo escolhe, qualquer outro clique cancela).
- Servidor (Canary): `data/scripts/creaturescripts/others/spell_aim.lua` guarda a posição (vale 1,5 s, no máximo 7 sqm e no mesmo andar) e o `death_echo.lua` a consome com `SpellAim.consume`. O evento `SpellAim` é registrado no `login.lua`.
- Para uma magia nova com mira: acrescentar as palavras em `AIMED_SPELLS` (cliente) e chamar `SpellAim.consume(player, palavras)` no script.
- **Mira no TALK (15.40, implementado 2026-12-02)**: o cliente 1540 não usa mais o opcode 228. `g_game.talkAimed(palavras, opção, posição)` (`Game::talkAimed`, `sendTalk`) fecha o `TALK` (0x96) com o byte da opção (0 facing, 1 crosshair, 2 cursor, 3 alvo) e, só para 1 e 2, a posição (x u16, y u16, z u8). A opção é por botão: na janela Assign Spell o bloco **Target Options** (rádios; "None" nas magias sem mira) grava `aimOption` no `ApiJson` (`actionsetting.aimOption`) e em `button.cache.aimOption`/`multiActions`. `game_spellaim.castSpell(palavras, opção)` envia; magias de direção (17) oferecem facing/cursor/alvo, as de posição (Death Echo, Divine Grenade) crosshair/cursor/pés do alvo. Clientes antigos continuam no opcode 228. Canary: `parseSay` lê o byte e `Player:getSpellAim()`; `spells.cpp` aplica a direção (`getAimedDirection`); `spell_aim.lua` usa o aim do talk antes do opcode. Originais em `D:\OT SERVER\backup\spellaim-talk-2026-12-02\`. **Testado**: janela offline (en e pt) e, em 2026-12-02, **em jogo** com o Canary recompilado (`backup-exe/2026-12-02-spellaim-talk/` guarda o exe anterior): funcionou. **Não testado**: captura do tráfego do cliente oficial. `ASSUMED(15.40)`: sentido das opções 3/4 e qual valor é "facing".
- Testado offline (lógica dos três modos, cancelamento e o caminho de soltar o mouse do crosshair, com o tile simulado). Falta testar com o mapa real e o servidor.
- Opções oficiais (2026-12-05, **offline**): os valores do byte são o enum `ESpellCastOptionalTargetType` do `client.exe` (0 None, 1 Crosshair, 2 AtMousePosition, 3 AtTargetOrSelf, 4 OnYourself). Magias de posição (Death Echo, Divine Grenade, Thousand Fist Blows, Divine Barrage, Ethereal Barrage) têm quatro opções; no Canary as três últimas usam `SpellAim.areaPosition` (`spell_aim.lua`). Detalhes em `26-roteiro-mira-e-icones.md`.
- Crosshair (2026-12-05, **offline**): `getSpellAimPosition` decide a posição do clique (tile do mapa, criatura da entrada da battle list, ou cancela em qualquer outro widget) e `cancelSpellAim` solta a mira ao sair do jogo. Achados e roteiro: `26-roteiro-mira-e-icones.md`.

### Efeitos das stances (Canary)

`data/scripts/eventcallbacks/creature/on_combat_stances.lua` aplica o efeito das 8 stances no callback `creatureOnCombat` (depois que o crítico já foi sorteado, por isso os críticos do Master of Thunder e do Master of Decay são aproximações): Masters (bônus do elemento e conversão da próxima magia, janela de 150 ms), Elemental Synthesis e Divine Defiance (ML extra como fração do dano), Shared Conservation (+10% de cura própria e cura de 30% em outro membro da party, com o contexto marcado em `heal_friend.lua` e `nature's_embrace.lua`), Auras (condições de -10% de dano causado e +8% de dano recebido nos monstros atingidos). O desvio de 12% da Divine Defiance é o evento `StanceDodge` e a limpeza no logout é o `StanceLogout` (ambos registrados no `login.lua`). Testar em jogo.

### Regras das stances (exclusividade, recarga e magias removidas)

Regra da wiki: só uma stance ativa por vez, exceto o sorcerer (uma elemental e uma crippling), e todas dividem o grupo de recarga "stance". `StanceGroup.toggle` (em `on_combat_stances.lua`) cuida disso para as 8 stances novas: confere a recarga compartilhada (a da stance lançada), desliga as outras do mesmo conjunto e alterna a stance (a Divine Defiance também tira o buff do Sharpshooter). Expose Weakness e Sap Strength foram tirados de `data/scripts` (cópias em `backup-removed-spells/` do Canary) e da lista do cliente, porque as Auras os substituem. Blood Rage, Protector, Sharpshooter e as Virtues ainda são as magias antigas, não entram no conjunto.

### Tabelas de augments da Roda (Canary, 15.40)

`initialize{Druid,Knight,Paladin,Sorcerer,Monk}Spells` em `src/io/io_wheel.cpp` seguem o planner oficial (mesmos valores de `modules/game_wheel/classes/perks.lua`): um nome com `|` registra várias magias com o mesmo augment (Focus Spells = Hell's Core e Rage of the Skies; Special Spells = Lightning, Strong Energy Strike e Strong Flame Strike; Forked Spells = Forked Thorns e Forked Glacier). O segundo augment do Shield Slam (-25% de dano do próximo ataque automático, 75% no total) está em `shield_slam.lua`. Sem campo nos dados: +1 de alcance do Flurry of Blows. O aviso "Sap Strength could not be found" some com a troca.

### Compilar o servidor Canary neste computador

Testado em 2026-12-01: o Canary compila localmente, sem GitHub Actions. Ferramentas: Visual Studio 2026 Community (já traz MSVC 14.52, CMake e Ninja) e vcpkg completo em `D:\vcpkg` (não precisa de `VCPKG_ROOT` permanente: o script define só para a sessão).

1. Rode `D:\canary-build-compilar.cmd` (ou, em um terminal com `vcvars64.bat`, `VCPKG_ROOT=D:\vcpkg`, `cmake --preset windows-release -B D:\canary-build -DTOGGLE_BIN_FOLDER=ON` e `cmake --build D:\canary-build --config RelWithDebInfo`).
2. A 1ª vez baixa e compila as dependências (30 a 60 min); as seguintes só recompilam o que mudou.
3. O resultado fica em `D:\canary-build\bin\canary.exe`. **Sem `-DTOGGLE_BIN_FOLDER=ON` o CMake grava o `canary.exe` na pasta do servidor** e falha se o servidor estiver rodando (LNK1104).
4. Para usar: feche o servidor e copie o `canary.exe` (e o `.pdb`) para `D:\OT SERVER\CANARY SERVER\canary-main`. Guarde o antigo em `backup-exe`.

Espaço usado: `D:\canary-build` ~2,1 GB e `D:\vcpkg` ~3 GB. Para liberar, apague `D:\canary-build` (regenerável).

### Cyclopedia Offence/Defence/Misc no formato oficial (2026-12-05)

`canary-main/src/server/network/protocol/protocolgame.cpp` passou a enviar o `0xDA` tipos 13, 14 e 15 como o oficial 15.40 (um `double` a mais por grupo de forja e no critical chance, sempre 0; ver `04-protocolo-rede.md`). Original em `D:\OT SERVER\backup\cyclopedia-0xDA-2026-12-05\`. Em 2026-12-05 o calendário (Reward of the Month) foi completado no servidor: `data/modules/scripts/anniversary_calendar/anniversary_calendar.lua` (reescrito), `data/scripts/globalevents/anniversary_calendar_buff.lua` (novo, conta o tempo do bônus), `data/libs/functions/player.lua` (loot), `data/modules/scripts/taskboard/rules.lua` (XP de bounty) e, em C++, `player.cpp/.hpp` (`getRewardMonthBonus`, `getAmplificationPercent`), `combat.cpp`, `weapon_proficiency.cpp` e `protocolgame.cpp`; originais em `D:\OT SERVER\backup\reward-month-2026-12-05\`. **Os dois executáveis entram juntos** (um novo com o outro antigo quebra as três abas): `canary.exe` (com `.pdb`) e `otclient.exe` instalados em 2026-12-05; os anteriores estão em `backup-exe\2026-12-05-cyclopedia-0xDA\` de cada pasta. Testado em jogo pelo usuário em 2026-12-05: as três abas funcionaram.

### Augments de proficiência sem arma (2026-12-05)

`WeaponProficiency::getActiveAugments` (`src/creatures/players/components/weapon_proficiency.cpp`) registrava "Invalid weapon ID: 0" no console sempre que a página de estatísticas da Cyclopedia era aberta por um personagem sem arma (visto em jogo com o GOD). Sem arma é estado normal: a função agora devolve a lista vazia sem registrar erro; o pacote não muda. As outras funções do arquivo com a mesma mensagem não foram tocadas. Original em `D:\OT SERVER\backup\proficiency-augments-sem-arma-2026-12-05\`. **Compilado e instalado em 2026-12-05** (`D:\canary-build-compilar.cmd`; `canary.exe` e `.pdb` anteriores em `backup-exe/2026-12-05-augments-sem-arma/` na pasta do servidor; protocolo 15.40 nos dois). Falta subir o servidor e conferir no log que o erro não aparece mais.

### Stances antigas (Blood Rage, Protector, Sharpshooter)

Na 15.25 viraram stances (nível 20, sem duração): Blood Rage (+30% sword/axe/club, +15% de dano recebido), Protector (+30% shielding, -15% de dano causado e recebido) e Sharpshooter (+40% distance fighting, palavras `utori con`, mana 250). São condições permanentes de atributos, o estado vem da própria condição, e `StanceGroup.toggle` (`on_combat_stances.lua`) cuida da exclusividade (Blood Rage ou Protector; Sharpshooter ou Divine Defiance) e da recarga. A condição é removida no logout. As Virtues dos monks já eram stances no Canary (condição permanente + `setVirtue`).

### Proficiências 1540 no Canary (2026-12-02)

`data/items/proficiencies.json` do Canary agora é o arquivo oficial da 1540 (444 proficiências, 24 novas: armas Moonsilver 474-496 e Rat Claws 499; a Amber 2H Fist mudou). Ajustes feitos no nosso arquivo: os 22 perks do tipo 32 receberam `Value: 0` (o `registerPerks` lê `Value` sempre) e os ids de magia das proficiências novas foram trocados pelos dos nossos scripts (os do oficial são outros: 316 Shield Slam, 301 Thousand Fist Blows, 302/303 os Barrages, 310 Death Echo, 318 Forked). Os tipos 32 (`ElementId, MissileId, Multiplier, Probability`) e 33 (`Value`) são novos e o Canary não os aplica. Sem itens Moonsilver/Rat Claws no `items.xml` as proficiências novas não valem para ninguém. Original da 1525 em `canary-main/backup-exe/2026-12-02-proficiencies/`.

### Itens Moonsilver no Canary (2026-12-02)

36 entradas novas no fim de `data/items/items.xml` (ids de `appearances.dat` 1540; números da TibiaWiki): armas Moonsilver e Stellar (53207-53228), elmos (53229-53233, nível 800), botas e calças Corrupted Moonsilver (55131, 55132, 55228-55230, nível 700), Rat Claws (55433), Snowball with Ice Shards (53855), Ice Shard (54128) e Moonsilver Crystals (54267). O `proficiencyId` de cada arma vem do `appearances.dat`, então as proficiências do `proficiencies.json` 1540 passam a valer nelas (menos os perks 32 e 33, ainda sem ação no C++). Para testar: reiniciar o Canary e `/i moonsilver axe`. O backup do `items.xml` original está em `canary-main/backup-exe/2026-12-02-proficiencies/`.

### Craft do Stellar Moonsilver (2026-12-02)

NPC `Wayland Smythers` (`data-otservbr-global/npc/wayland_smythers.lua`, spawn no templo de Thais em `otservbr-npc.xml`): "craft" + nome da arma (epee, claymore, axe, chopper, crusher, mace, channeler, sceptre, katar, bow, crossbow) + "yes"; troca 1 `auric moon sigil` (id 54480) e 3 armas do mesmo tipo (Soul, Sanguine e Moonsilver) pela Stellar. O tier das armas não é conferido. O sigil cai do Phosphorus (Final) no jogo; aqui só por `/i auric moon sigil`. A Make Believe Quest não existe (mapa novo). Testar: reiniciar o Canary, `/i` dos itens e falar com o NPC.

## Promoção na Store (preço antigo e prazo)

Desde 2026-12-03 o painel do produto (`chooseOffert` em `modules/game_store/game_store.lua`) mostra, sob o preço em coins de uma oferta com `state == STATE_SALE`, as linhas "Before: <basePrice>" (só se for maior que o preço) e "Ends in <tempo>" (`validUntil` em segundos desde 1970, que o servidor envia como `os.stime() + dias * 86400`; formato `Nd`, `Nh` ou `Nm`; some se já passou). Widget `StoreSaleLabel` em `game_store.otui`. O botão de token não recebe essas linhas. Fonte oficial: o client.exe tem os ids `store_offer_state_sale`, `store_offer_sale_short/description`, `store_offer_sale_timed_day/hour/minutes` e a cor `storeColorSale`; os textos em inglês e a cor vermelha `#d33c3c` são `ASSUMED(15.40)`. Testado só offline (pacotes simulados); a lista de produtos continua só com o selo.

## Indicador no botão Store (pacote 0x19)

O servidor envia `0x19` (u8 sale, u8 new) no login a clientes 1540 ou mais (script `data/scripts/creaturescripts/player/store_button_indicators.lua`, só Lua, vale ao reiniciar). Sale = alguma oferta em `STATE_SALE` ainda válida (mesma regra do dia do mês das páginas); new = alguma oferta em `STATE_NEW`. Como o catálogo marca ofertas novas sem prazo, o selo "new" fica aceso enquanto houver alguma. No cliente, `parseStoreButtonIndicators` (C++, precisa do `otclient.exe` recompilado) chama `g_game.onStoreButtonIndicators`, e `modules/game_mainpanel/mainpanel.lua` mostra/esconde `flagNew` e `flagSale` sobre o botão; ao sair do jogo somem. Imagens e posição dos selos no botão: `ASSUMED(15.40)`.

## Grupos, popularidade e novidade na Store

- **Layout 15.40 conferido** em `pacotes 1540/servidor_para_cliente/store/0xFC_STOREOFFERS.txt`: o cabeçalho tem u8 + lista de strings (o menu "Show All") e cada produto termina em u8 tryOn, **string16**, u16, u32, bool, u16. O campo que o OTClient lia como `collection` (u16) é na verdade uma string; vazia tem os mesmos 2 bytes do u16 0. Que essa string seja o nome do grupo do produto é `ASSUMED(15.40)` (combina com o menu do cabeçalho).
- Cliente: para 1540 o C++ lê `offer.collectionName` (string; 1311 a 1539 continuam com o u16 `collection`). `game_store.lua` filtra pelo grupo escolhido em "Show All" e ordena "Most Popular First" por `popularityScore` (empate: ordem do catálogo); "Newest First" já usava `stateNewUntil`. Precisa do `otclient.exe` recompilado.
- Servidor (só Lua, vale ao reiniciar): `store.lua` tem `getPopularityScore(name)` (lê `store_history` com `coin_amount < 0`, soma as linhas "Nome (detalhe)", teto u16, cache de 10 min) e `getNewUntil(offer)`; `senders.lua` (`sendShowStoreOffers`) envia os grupos no cabeçalho e, por produto, grupo/popularidade/novidade. Para criar um grupo, ponha `group = "Nome"` nas ofertas do catálogo; nada foi inventado.
- Testes: `tests/lua/test_gamestore_popularity_groups.lua` (decodifica a página inteira no layout oficial). Backup dos originais em `D:\OT SERVER\backup\store-popularity-groups-2026-12-03\`.

## Compras de coins no Market no History

`Game::playerAcceptMarketOffer` (`src/game/game.cpp`, função `recordMarketCoinTransaction`) agora grava no `store_history` a linha de **compra** de coins (coin_type 1, valor positivo, descrição "Purchased via the Market", `ASSUMED(15.40)`: o texto oficial não foi encontrado) e os dados em `store_history_market`, para o comprador, nas duas direções da oferta (aceitar oferta de compra ou de venda). A venda segue como antes ("Transferred via the Market", valor negativo). `senders.lua` marca as duas descrições com o botão Details; o pedido de detalhes (opcode 225) usa a mesma tabela. Compilado com `D:\canary-build-compilar.cmd` (sem instalar). Original em `D:\OT SERVER\backup\market-history-purchases-2026-12-03\game.cpp`. Sem o `canary.exe` novo, compras não aparecem no History.
