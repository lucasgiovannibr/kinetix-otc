---
tipo: funcionalidade
status: vivo
area: task-board
versao: "15.40"
---

# Task Board: mapa completo (cliente, protocolo, servidor)

Levantamento de 2026-12-03, só leitura do código; nada foi alterado nem testado em jogo. Detalhes de comportamento
continuam em `docs/referencia/catalogo-modulos.md` (seção Task Board) e `docs/funcionalidades/task-board/implementacao.md`; este arquivo diz **onde cada coisa
está e como se conecta**.

## 1. Peças e tamanho

| Camada | Arquivo | Linhas | Papel |
|---|---|---|---|
| Cliente Lua | `modules/game_taskboard/tasks.lua` | 540 | `TaskBoardController`: ciclo de vida, janela, abas, saldos, confirmações, canal Elite 227 |
| | `controller/tab_bounty.lua` | 429 | aba Bounty: cartões, talismãs, reroll, Elite, ações |
| | `controller/tab_weekly.lua` | 515 | aba Weekly: kill/delivery, barra, dificuldade, entrega ao vivo |
| | `controller/tab_shop.lua` | 321 | Hunting Task Shop + ofertas Elite montadas no cliente |
| | `controller/modal_preferred.lua` | 544 | Preferred List (lista virtual, 5 vagas, busca) |
| | `controller/modal_soulseal.lua` | 399 | janela Soulseals (Soulpit) |
| | `trackers/miniwindows_tracker.lua` | 548 | Kill Tracker (Prey + Bounty + Weekly) |
| | `const/*.lua` | 142 | ações, custos, imagens, dificuldades |
| | `template/taskboard.otui` (1446), `soulseals.otui` (309), `trackers/styles/kill_tracker.otui` (157) | | layout |
| Cliente C++ | `src/client/protocolgameparse.cpp` (~4587-5208) | | `parseTaskBoard{Bounty,Weekly,Shop}Data`, `parseTaskHuntingBasicData` (Soulseals), talismã calculado em C++ |
| | `protocolgamesend.cpp` 1776 (`sendTaskBoardAction`), 788 (`sendSoulSealsAction`) | | envio |
| | `game.cpp` 1885-2011 | | `bountyTaskAction`, `weeklyTaskAction`, `taskHuntingShop*`, `bountyPreferredAction`, `soulsealFightAction` |
| | `const.h` 395-451, `protocolcodes.h` (91, 95, 186/187) | | enums, opcodes |
| Servidor Canary | `data/modules/scripts/taskboard/` (`wire`, `actions`, `rules` 1541, `state` 625, `settings` 558, `catalog`, `soulpit`, `expansion`, `admin`, `diagnostics`, `lifecycle`) | | regras e pacotes |
| | `data/scripts/eventcallbacks/{player/on_kill_taskboard,player/on_login_complete_taskboard,creature/on_combat_taskboard}.lua`, `creaturescripts/others/taskboard_elite.lua`, `talkactions/god/manage_task_board.lua` | | abates, login, dano Elite, comandos GM |
| | `data/libs/gamestore/taskboard.lua`, `player_wheel.cpp`, `player.cpp`, `protocolgame.cpp` | | Store (Weekly expansion), Promotion Points da Roda, rede |
| Testes | `canary-main/tests/lua/test_taskboard_module.lua` (3596 linhas, 97 casos) | | só servidor, motor simulado |

No cliente **não há teste automatizado** do Task Board (o diretório `tests/` só tem `proficiency`); a verificação é por
módulo temporário `zz_tmp_shot` + `playRecord` (ver skill `otclient-testes-offline`).

## 2. Fluxo de dados

```
Servidor 0x5B (janela 0 bounty / 1 weekly / 2 shop)  ->  parseTaskBoard*Data (C++)
   -> g_game.onBountyTaskData / onBountyPreferredData / onWeeklyTaskData / onTaskHuntingShopData  (mapas string->u32)
   -> TaskBoardController:onBountyServerData / onPreferredServerData / onWeeklyServerData / onShopData
   -> guarda estado em self.* e chama render*  (os pacotes só mudam estado)
Servidor 0xEE (recursos): BOUNTY_POINTS 86 | SOULSEALS 87 | ELITE_BOUNTY_POINTS 88 (0x58) | TASK_HUNTING -> onResourceBalance
Servidor 0xBA (Soulpit): lista de raças dominadas -> onSoulsealsData -> janela Soulseals abre sozinha
Cliente 0x5F: g_game.bountyTaskAction / weeklyTaskAction / taskHuntingShopPurchase / bountyPreferredAction / bountyTalismanUpgrade
Cliente 0xBA: g_game.soulsealFightAction(raceId)
Servidor 0x75 evento 11 / 12: "tarefa terminou" (bounty / weekly criatura específica)
```

Ações do cliente (0x5F), idênticas nos dois lados: 0 abrir bounty, 1 abrir weekly, 2 dificuldade (`u8` + `bool Elite` na 15.40),
3 reroll, 4 claim diário, 5 selecionar, 6 resgatar, 7 melhorar talismã, 8 entregar item, 9 dificuldade semanal,
10 abrir shop, 11 comprar (índice), 12 destravar vaga (sem valor na 15.40), 13/14 limpar preferida/evitada, 15/16 atribuir.
Os nomes Lua (`BOUNTY_ACTION_*`) são traduzidos em `Game::bountyTaskAction`; conferir a tradução ao mexer em qualquer um.

**Gatilhos de abertura:** o botão do painel (`modules.game_mainpanel.addToggleButton`, ordem 1006), a tecla "Show/hide
Task Board" (sem padrão), clique numa linha do Kill Tracker e o atalho de Store da expansão semanal. Cada `selectTab`
**pede o quadro de novo ao servidor** (bounty 4, weekly 2, shop `taskHuntingShopRequest`). No login, 1 s depois, pede
bounty e weekly uma vez para acender o botão.

## 3. Estado do controller (resumo)

`activeTab, bountyTasks, talismans, bountyDifficulty, rerollPoints, claimDailyAvailable, eliteData, weeklyMonsters/Items/Hdr,
weeklyDifficultyPending, weeklyDifficulties, shopItems, eliteOfferIds, pendingPurchase, allAvailableMonsters` + saldos.
`resetSessionState` zera tudo no `onGameEnd`. A janela é **destruída ao fechar** (`hide` -> `destroyWindow`) e recriada em
`show`; por isso todo `render*` começa com `getPanel(...)` ou `self.ui` e sai se a janela não existe.

## 4. Dois protocolos Elite convivendo

- Cliente < 15.40: Elite vai pelo extended opcode **227** (texto `state|...`), pedidos `toggle|0/1` e `buy|nome`.
- Cliente >= 15.40 (`getClientVersion() >= 1540`): Elite vai dentro de 0x5B/0x5F e o recurso 0x58; ofertas Elite são
  os tipos 5/6/7 da shop. `usesOfficialElite()` escolhia o caminho; foi removida em 2026-12-05 junto com o opcode 227 (cliente de versão única); `officialEliteData()` cria o estado a partir do pacote.
- Registro de tarefa do 0x5B bounty (15.40), significado lido do modelo da lista no `client.exe` oficial (papéis QML
  `rewardDust`, `isEscalated`, `isBestiaryCompleted`, `rewardElitePoints`; Ghidra `addr_1405c2ba0.c`, 2026-12-03):
  `u8 índice, u16 raça, u16 kills totais, u32 XP, u32 XP Elite, u16 bounty points, u16 kills atuais, u8 estado,
  u8 marcador, bool elite, u16 Elite points, bool isEscalated, bool isBestiaryCompleted, u16 dust`. Antes o cliente
  lia o 2º `u32` como dust e ignorava os três últimos campos; agora o 2º `u32` vira o XP mostrado quando a tarefa é Elite
  e o `u16` final é o dust (só premium). A ordem vem do dump do 0x5B e dos offsets do modelo; **a ligação campo a campo
  segue `ASSUMED(15.40)` até conferir em jogo** (função que converte a mensagem no modelo não foi localizada: chamada virtual).
  O Canary (`wire.lua`) envia no mesmo formato.
- **Confirmado no cliente oficial em 2026-12-03** (enum `EShopRewardType`, textos `client.en.qm`, papéis QML, ramos do leitor 0x5B):
  - Shop: enum `0 Object, 1 Mount, 2 Outfit, 3 Bed, 4 PromotionPoint, 5 ElitePromotionPoint, 6 WeeklyTasksTalisman,
    7 RerollTokenLimit`. No leitor, os tipos 4 a 7 não trazem título/descrição (o cliente usa as chaves
    `taskboard_shop_offer_*`); 4 e 5 trazem `u16` de compras. Os tipos 5/6/7 estão certos.
  - Cabeçalho do bounty: o `bool` após a dificuldade é o **Elite ligado** (`setElite`/`isElite` do controller).
  - `u8` final: **limite de Reroll Tokens** (texto oficial: 10, sobe para 20 com o upgrade da loja Elite).
  - Recurso 0x58: está entre os casos `s32` do 0xEE (0x56 a 0x5A) e o storage de moedas emite
    `bountyPoints`, `soulSeals`, `eliteBountyPoints` nessa ordem (86, 87, 88); alta confiança, sem chamada direta achada.
  - Ação 2 do 0x5F (`u8` + `bool`) = trocar a dificuldade: `u8` dificuldade e `bool` **Elite** (controller
    `setBountyTaskDifficulty` + `setElite`). É o que `sendTaskBoardAction` já envia.
  - Preferred List: o preço **não vem no pacote** (slot é só `bool destravado, u16, u16`); os papéis `unlockCost` e
    `clearCost` são calculados no cliente. Fonte: TibiaQA (12/2025): destravar 300/600/900/1.200 e limpar 10 Bounty Points, como já usamos.
    O modelo oficial `TBountyTasksPreferredMonsterListModel` tem **um único** `clearCost` (não por criatura).
  - Mudar a dificuldade: o texto oficial diz que só vale para a **próxima** tarefa; nenhuma fonte oficial diz que a lista é
    apagada, e o cliente 15.40 não tem nenhuma ligação entre `preferredSlotData` e a dificuldade.
- **Ainda sem confirmação**: o `bool` de cada kill task semanal (nenhum papel o nomeia; provável "concluída") e a ligação
  campo a campo do registro do bounty (ordem do pacote + offsets do modelo, sem a função conversora).
- **Descartado (não implementar)**: a wiki `wiki.iglaots.net` descreve o **servidor privado Igła OTS (15.20)**, não o Tibia
  oficial. Suas regras "Auto Preferred" (reroll automático até sair uma preferida), "Clear grátis para preferida de 1-2
  estrelas" e "Clear exige 10 pontos" **não existem no cliente oficial 15.40** (nenhuma string `auto preferred`, e o
  `clearCost` é único). Não foram implementadas; só vale com fonte oficial.

## 5. Regras do servidor que o cliente espelha (e que podem divergir)

- Pontos semanais (25/50/100/110 por abate, 75 por entrega), multiplicadores `{1,2,3,5,8}` nos limiares `{0,4,8,12,16}`:
  duplicados em `const_tab_weekly.lua` (usados só no tooltip). Se o servidor mudar, o tooltip mente.
- Degraus do talismã (nível máx. 355, bônus em centésimos): **calculados em C++** (`getTaskBoardTalismanBonusHundredths`)
  em paralelo a `rules.lua`; o valor mostrado vem do cliente, não do servidor.
- Custos da Preferred List: cliente usa 10 (limpar) e 300 x (N-1) (desbloquear) na 15.40; o servidor tem os dois em
  `config.bounty.preferenceClearCost` / `preferenceUnlockBaseCost`. Se o servidor mudar, o cliente 15.40 não vê.
- Faixa de criaturas da Preferred List (estrelas 2 a 5), peso 5x e "nunca sai": regra de `rules.lua`; o filtro do cliente
  usa `category` do Bestiary.
- Limite de Reroll Token: 10, ou 20 com a melhoria Elite (`REROLL_TOKEN_CAP` é só o padrão).
- Dificuldade semanal liberada por nível: 8/30/150/400 (`WEEKLY_DIFFICULTIES`; o servidor manda o máximo liberado).

## 6. Achados da leitura (candidatos a trabalho; nada confirmado em jogo)

Ordem aproximada de risco. "Verificar" = suspeita de leitura, não bug provado.

1. **Estado 3 do bounty nunca enviado pelo servidor?** O cliente interpreta `0 disponível, 1 ativa, 2 resgatável, 3
   resgatada` (`isCompleted = estado == 3`), mas o servidor usa `taskState {notSelected 0, selected 1, completed 2}`.
   Com estado 2 o cliente marca `isActive` e calcula `canClaim` por abates; "Completed" só aparece se o servidor mandar 3.
   Verificar o que `rules.claimBounty` faz com a tarefa depois do resgate e o que o cliente mostra.
2. **Ofertas Elite da shop desenhadas sem o servidor ter mandado**: `eliteShopItems()` sempre lista as 3 ofertas quando
   há shop; em 15.40 sem os tipos 5/6/7 o botão Buy fica habilitado com preço 0 e `sendEliteRequest` ignora em silêncio
   (`eliteOfferIds` vazio). Pouco provável no Canary do fork, real em outro servidor.
3. **`officialEliteData()` guarda `eliteData` fora do ciclo**: `resetSessionState` zera `eliteData`, mas
   `eliteOfferIds` só é resetado ao receber a shop; entre personagens a tabela antiga sobrevive até o primeiro 0x5B shop.
4. **`onBountyPreferredData` é chamado a cada pacote bounty** com `getAllMonsterRaceIds()` (todas as raças). Barato,
   mas refaz `rebuildAvailableMonsters`? Verificar custo ao abrir a aba repetidas vezes (cada `selectTab` pede de novo).
5. **Duas fontes do saldo de Elite Points**: recurso 0x58 (`getResourceBalance`) e `eliteData.points` (canal 227). Em
   15.40 `onBountyServerData` relê do jogador a cada pacote; se o recurso 0x58 chegar depois, o valor só atualiza via
   `onResourceBalance` (cobre). Ok, mas sem teste com servidor real.
6. **Reroll Token "reservado"**: `rewardReroll = 1` fixo no C++ ("servidor não expõe"). Tarefa Elite/Platinum pode dar
   mais; o cartão sempre mostra 1.
7. **Weekly: tarefa "Any Creature" só existe se total/atual > 0**; semana recém-sorteada com 0 pode esconder o cartão.
   Verificar com o servidor (ele sempre manda `required > 0` quando há tarefa).
8. **Entrega**: `unknown1/unknown2` descartados. Se forem parte do `itemId` (u32) funciona só até 65535; itens novos da
   15.40 acima disso quebrariam. Conferir com o pacote oficial (`pacotes 1540`).
9. **Pagamento da shop sem resposta**: recusa é detectada por temporizador de 1,5 s e saldo (heurística). Se o saldo for
   0 e `purchase.balance > 0` falso, nunca avisa.
10. **Tracker** depende de `TaskBoardController` global (`openTaskBoard`) e de `Tracker.reset` no `onGameEnd`; ok, só anotado.
11. Sem teste automatizado no cliente; só o servidor tem. Todo o 15.40 do Task Board foi testado **offline** (pacotes
    gerados pelo código do servidor + `playRecord`).

## 6b. Resultado da conferência de 2026-12-03 (sem servidor real)

- **Testes do servidor** (`luajit tests/lua/test_taskboard_module.lua` e os dois da Store): 97 + 1 + 4 passam.
- **Teste do cliente** (novo, `tests/lua/taskboard/`, `powershell -File tools\run_lua_tests.ps1 -Suite taskboard`): 25 passam. Cobre bounty
  (3 cartões, selecionar, resgatar, tarefa com 0 abates, Elite 15.40, talismã), weekly (cartões, entrega, dificuldade pendente, tempo
  restante), shop (ofertas Elite pelo índice do pacote, saldo) e os achados 2 e 3. Os pacotes são tabelas no formato que o C++ entrega
  ao Lua: **prova o Lua, não o parser C++ nem o servidor**.
- **Preferred List e Soulseals** (mesmo teste, agora 53 casos): vagas 1 a 5, só a próxima vaga travada destrava (custo 300 x (N-1), ou o valor do
  canal 227), Assign/Clear com a vaga contada de 0, confirmação antes de limpar (custo 10) e de destravar, criaturas usadas saem da lista,
  seleção solta quando a criatura some, saldo ligando/desligando botões; Soulseals abre sozinha, ordena as dominadas por último, busca,
  seleção, "sem Soulseals suficientes", pergunta antes de lutar, envio da raça e fechamento, lista nova sem filtros, lista vazia.
- **Defeito achado e corrigido (Soulseals):** o filtro de categoria estava deslocado em 1. As raças reais têm categoria 0 a 5 (1.298 raças:
  0=459, 1=64, 2=173, 3=310, 4=222, 5=70) e o menu tem "All" na posição 1; o código comparava `categoria == opção - 1`, então "Harmless" mostrava
  as Trivial e "Challenging" ficava vazio. Agora `opção - 2` (`modal_soulseal.lua`, `filterSoulseals`).
- **Ainda sem prova:** o filtro de "criaturas sorteáveis" da Preferred List (categoria 2 a 5) e a lista de soul cores dependem dos nomes reais
  das raças e itens; o teste usa nomes de teste. Conferir em jogo (linhas 19 e 41 do roteiro).
- **Pesquisa dos dois itens que faltavam (2026-12-03):** dados reais do cliente 15.40 (1.298 raças com categoria, 840 nomes de "soul core") contra
  o catálogo do Canary (746 monstros) e fontes web (tibia.gg: Task Board, atualizada 29/11/2026, e Soul Cores/Soulpit, 17/02/2026; as páginas do
  fandom responderam 402 e não foram lidas).
  - **Preferred List (categoria 2 a 5): regra confirmada.** Beginner = Easy (2); Adept = 2-3; Expert = 3-4; Master = 4-5; a tibia.gg lista 153/450/507/292
    criaturas por faixa, e o Canary (só por estrelas, sem filtro de ocorrência) dá 154/451/477/233: bate onde o datapack tem a criatura. A
    diferença (30 Expert, 59 Master) são criaturas novas que o Canary não tem; por isso o cliente lista 91 criaturas sorteáveis que o servidor
    recusa (`isRollableRace`). O cliente não tem como saber quais faltam no servidor; solução é completar o datapack.
  - **Estrelas do servidor corrigidas:** 12 criaturas tinham `Stars` diferente da categoria oficial 15.40 (Dragolisk, Mega Dragon, Wardragon 5 para 4;
    Rorc 3 para 2; Gingerbread Man, Cream Blob, Fruit Drop, Sugar Cube, Sugar Cube Worker, Truffle, Truffle Cook, Chocolate Blob 1 para 0). Isso
    mudava o custo no Soulpit e o sorteio. Originais em `D:/OT SERVER/backup/taskboard-stars-2026-12-03/`; vale ao reiniciar o servidor (sem teste em jogo).
  - **Soulseals: custo e elegibilidade.** A tibia.gg confirma custo 10 a 60 por dificuldade (Harmless 10 ... Challenging 60 = `(categoria+1)*10`) e
    que o Soulseal enfrenta criatura **comum ou incomum**, sem soul core (regra desde a 15.21). O Canary aplica `ocorrência <= 1` e exige o nome na lista de
    soul cores. O cliente não conhece a ocorrência, então mostra 845 criaturas contra 671 que o servidor aceita: 174 sobram (46 raras, 28 muito raras
    e 100 que o Canary não tem). A janela continua lista completa e o servidor recusa com mensagem; não há dado no cliente para filtrar melhor.
    Não confirmado: se a janela oficial esconde as raras (a fonte não diz).
  - **Soul cores:** 840 nomes `<criatura> soul core` nos itens do cliente; o Canary usa os mesmos mais 10 variações (cavalos, borboletas, nomades).
- **Achado 1 resolvido (não é defeito):** `rules.claimBounty` gera a lista nova ao resgatar, então o estado 3 nunca precisa existir; a
  tarefa concluída chega como estado 2 e o cliente mostra "Claim Reward".
- **Achado 2 corrigido** (`tab_shop.lua`): na 15.40 as ofertas Elite só são desenhadas se o servidor as listou (tipos 5/6/7).
- **Achado 3 corrigido** (`tasks.lua`): `resetSessionState` limpa `eliteOfferIds`.
- **Achado 8 descartado:** o dump oficial do `0x5B` weekly lê `u8, u32 itemId, u32, u32, u8` por entrega; o cliente lê `u16 + 2 bytes`,
  equivalente para ids abaixo de 65536 (todos os itens atuais).
- **Conferido contra o dump oficial** (`pacotes 1540/.../0x5B_TASKBOARD.txt` e `0x5F`): ordem e tamanho dos campos do bounty (14 campos
  por criatura, cabeçalho `u8 u8 u8 bool`, 4 talismãs `u16 bool u16`, preferred, `u8` final), do weekly (kill com `bool`, entrega, cauda) e
  da shop (tipos 4 a 7 sem texto, `u16` nos tipos 4 e 5) batem com o `parseTaskBoard*` e com o `wire.lua` do Canary.

## 7. O que falta confirmar em jogo (lista de teste)

1. Entrar com 1540: bounty (3 cartões, selecionar, reroll com e sem tarefa ativa, resgatar, claim diário).
2. Elite ligado/desligado antes e depois do reroll; marcador prata/ouro/platina e caveira.
3. Talismã: os 4 caminhos, saldo e botão desabilitado sem pontos.
4. Preferred List: vaga principal, destravar 2 a 5, atribuir/limpar preferida e evitada, recusa do servidor.
5. Weekly: escolha de dificuldade, kill, entrega com confirmação, entrega ao vivo ao mover item, reset, "Unlock permanently".
6. Shop: item, montaria, outfit (cores do personagem), Promotion Points, ofertas Elite, compra recusada.
7. Soulseals: abrir pelo obelisco, filtro, luta, recusa de criatura não elegível.
8. Kill Tracker: Prey, Bounty, Weekly (Expired/Inactive) e clique abrindo a aba certa.
9. Botão do painel aceso (recompensa pendente / weekly concluída) e apagando ao abrir.
10. Highscores categorias 15 e 16.

## 8. Regras para mexer

- Cliente Lua/OTUI não exige recompilar; mudar `parseTaskBoard*` exige `tools\build_local.cmd` e backup em `backup-exe/`.
- O módulo é `sandboxed`: callbacks do `.otui` não enxergam o controller; ligar em Lua.
- Todo texto novo passa por `tr()` e ganha chave em `data/locales/pt.lua` (cp1252).
- Mudou formato de pacote: atualizar `wire.lua` do Canary, o C++ do cliente, `docs/referencia/protocolo-rede.md` e este arquivo juntos;
  campo suposto leva `ASSUMED(15.40)`.
- Imagens só do `graphics_resources.rcc` oficial. A oferta "Bonus Promotion Point (Elite Tasks)" é montada como no
  `TaskboardShopOffer.qml` (`elitePromotionPointComponent`): `icon_tasksystem_promotionpoint` (32x32) com
  `icon-difficulty` (28x30) no canto superior direito (filho `eliteMark` do `TaskBoardPreview`); o recorte de print
  `icon-promotionpoint-elite` foi apagado (Fase 4, item 10-8).
- Cores só por token ou estado no `.otui`: linhas das listas (Preferred List, Soulseals) usam `setOn` (linha par) e
  `setChecked` (escolhida) com as cores da tabela (`$tableview-*`); a contagem da Weekly fica verde por `setOn`.
