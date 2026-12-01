# Ambiente local e pendências

Atualizado em **2026-11-30**; cada seção tem a própria data. Confirme antes de confiar: isto muda.

## Estado atual (2026-11-30)

- Pasta: `D:\OT SERVER\CLIENTES\otclient`, branch `main`; `origin` é o fork do usuário e `upstream` o oficial.
- Commits e push só quando o usuário pede. `graphics_resources.rcc/` fica só local.
- Servidor: Canary em `D:\OT SERVER\CANARY SERVER\canary-main`, protocolo **15.25**. `init.lua`: `http://127.0.0.1:8000/api/login`, porta 7175, protocolo 1525.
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
  `canary-main/backup-exe/2026-11-30-daily-reward/`. Servidor ainda não iniciado com ele.
- O push não disparou o build (GitHub tinha desativado o Actions do fork); foi disparado à mão com
  `gh workflow run 434030199 --ref container-sort`.

## Cosmetic Tokens na Store (2026-11-30)

- Servidor (Lua, vale ao reiniciar); originais em `D:/OT SERVER/backup/cosmetic-store-2026-11-30/`. Categorias com
  `cosmeticTokens = true` no catálogo: Mounts, Outfits, Decorations, Furniture, Beds e Hireling Dresses (a escolha
  de incluir as quatro últimas é nossa). 1 token = 1 coin; com várias quantidades, só a menor aceita tokens (como
  no print do oficial). Teste: `tests/lua/test_gamestore_cosmetic_tokens.lua`.
- Cliente testado só offline (dados simulados); falta comprar no servidor real.
- A compra entra no History da conta com o ícone do token. Não há confirmação de como o oficial registra.

## Perguntas em aberto

- Quais versões de cliente precisam ser suportadas além da 1525?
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
- **Pendente no servidor:** Report Name e Report Bot/Macro só são gravados depois de reativar, em
  `src/server/network/protocol/protocolgame.cpp`, a linha comentada `// case 0xF2: parseRuleViolationReport(msg); break;`
  e recompilar o Canary. Até lá o envio é descartado sem mensagem. O arquivo vai para `data/reports/players/`
  (conferir se a pasta existe). Report Coordinate e Ctrl+Z já são aceitos.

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
