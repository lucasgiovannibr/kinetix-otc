---
tipo: projeto
status: ponto-no-tempo
area: canary
versao: "15.40"
---

# Histórico de alterações do Canary local

Registro datado do que foi alterado no servidor `canary-main`, em ordem de escrita. **Não editar**: o estado atual do ambiente está em `docs/projeto/ambiente-local.md` e o que falta em `docs/projeto/pendencias-1540.md`. Alterações por sistema estão em `docs/funcionalidades/<sistema>/implementacao.md`.

## Teste em jogo depois da Fase 4: recurso 0x58 (2026-12-18)

- `src/server/network/protocol/protocolgame.cpp` (`resourceBalanceUsesU32`): 0x58, 0x59 e 0x5A passam a ir em u32,
  como o `client.exe` 15.40 lê (14066c630). O Task Board (`taskboard/settings.lua`, `elitePoints = 0x58`) mandava u64,
  e o cliente ficava com 4 bytes sobrando ("Unhandled opcode 0x00 ... previous opcode: 0xEE").
- O 0xEE do Task Board é montado no Lua (`data/modules/scripts/taskboard/wire.lua`, `sendResource`), não no C++:
  o `elitePoints` (0x58) passou de `wide = true` (u64) para `false` (u32). Não precisa compilar; basta reiniciar o servidor.
- Backups: `D:/OT SERVER/backup/teste-fase4-2026-12-18/protocolgame.cpp` e `wire.lua`.
- Testado em jogo pelo usuário em 2026-12-18: sem erros de 0xEE nem de mapa no log, junto com a correção do cliente
  (features do 0x43 só na sessão, `docs/referencia/protocolo-rede.md`).

## Fase 3 da auditoria, parte 2: sistemas, banco e site (2026-12-18)

Mudado junto com o cliente para o Canary mandar e ler o **formato oficial 15.40** nos sistemas grandes (Store, amigos, mensagem da guild, Cyclopedia Map, Info Banners, quick loot) e para o site atender o login web oficial. Por decisão do usuário, esta rodada pôde mexer no banco (só por migração nova do Canary) e no site. Originais de cada arquivo editado, copiados antes da primeira edição, em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18\<mesmo caminho relativo à pasta do Canary>`; os do site em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18\WEBSITE\<caminho relativo>`. Fim de linha de cada arquivo preservado (LF). `config.lua`, chaves e `.env` não foram tocados; nada foi enviado a git. Canary compilado em `D:\canary-build\bin\canary.exe` (EXIT 0, sem warning C; `CLIENT_VERSION = 1540`); 22 `.lua` passaram no `luajit -bl`. Site: `php -l` e PHPUnit (54 testes, SQLite em memória). **Migrações não rodadas, servidor não subiu, nada testado em jogo**; o `canary.exe` da pasta do servidor ainda é o antigo (trocar junto com o `otclient.exe`, com backup em `backup-exe/`). Ids, motivos e roteiro de teste: `docs/projeto/auditoria-2026-12-17/README.md`, seção 5, "Resultado da Fase 3 (parte 2: sistemas)".

**Canary: arquivos alterados**

| Arquivo | O que mudou e por quê |
|---|---|
| `src/server/network/protocol/protocolgame.cpp` | **Identificação (01-7):** `sendClientLoginPreamble` não decide mais pelo SO; `parseExtendedOpcode` trata o opcode 0 "OTCR" uma vez (liga `isOTC`/`isOTCR`, manda `sendOTCRFeatures` 0x43 e `sendExtendedOpcodeEnable` 0x32) e chama `resendOTCRVisibleData` (0x8E, 0x36, 0x34 e 0x37 das criaturas conhecidas); o ramo do espectador de livestream trata o mesmo hello, só ligando o OTCR se o transmissor for OTCR; `sendDisableLoginMusic` (0x85) vai também ao OTClient. **0x9B/0x9C (05-5):** `case 0x9B` novo e `parseEditGuildMessage` ligados ao `Game`; `sendEditGuildMessage` (0xAE). **0x75 (14-15):** `sendGameEvent` para os tipos 3 e 7 a 16; em `sendTakeScreenshot`, tipo 5, o `CipbiaSkills_t` vira o id do fio oficial (1 magic, 2 sword, 3 club, 4 axe, 5 fist, 6 distance, 7 shielding, 8 fishing; id desconhecido não manda nada). **0x8F (13-14):** comentários `ASSUMED(15.40)` na variante 2 (o comentário da variante 1 diz "só o campo clicado", mas o `game.cpp` saqueia o campo do jogador e os vizinhos). **0x96 (12-13):** comentário `ASSUMED(15.40)` no byte de mira do `parseSay` |
| `src/server/network/protocol/protocolgame.hpp` | declarações de `sendEditGuildMessage`, `sendGameEvent`, `resendOTCRVisibleData` e `isOTCRClient` |
| `src/game/game.cpp`, `game.hpp` | `playerRequestEditGuildMessage` e `playerEditGuildMessage` (líder ou vice-líder, rank ≥ 2, `ASSUMED(15.40)`; corta em 255; grava e reenvia o motd) (05-5). Quick loot: a variante 1 agenda `playerLootNearby` por evento (a trava do jogador não é reentrante), e `playerLootNearby` conta o limite `QUICK_LOOT_MAX_CORPSES` por campo (13-14) |
| `src/creatures/players/player.cpp`, `player.hpp` | `Player::sendGameEvent` e o envio da mensagem da guild |
| `src/creatures/creatures_definitions.hpp` | enums `GameEvent_t` e `GameEventCosmetic_t` (14-15) |
| `src/lua/functions/core/game/lua_enums.cpp` | registro desses enums no Lua |
| `src/lua/functions/creatures/player/player_functions.cpp` | `player:sendGameEvent(type, ...)`; banner automático só quando a coisa é nova em `addOutfit`, `addOutfitAddon`, `addMount`, `addTitle` e `learnSpell` (não no carregamento, para não disparar no login); campo `otcr` em `getClient()` |
| `src/io/ioguild.cpp`, `ioguild.hpp` | `IOGuild::loadGuild` lê a coluna `motd` (que já existia); `IOGuild::saveGuildMotd` (com `escapeString`) |
| `data/libs/functions/player.lua` | `Player.isUsingOtClient` e `isUsingOTCR` por `client.otcr` |
| `data/libs/systems/boss_difficulty_window.lua` | `BD.isWindowClient` por `client.otcr` |
| `data/modules/scripts/anniversary_calendar/anniversary_calendar.lua`, `data/modules/scripts/daily_reward/daily_reward.lua` | teste do OTClient por `client.otcr` |
| `data/modules/scripts/taskboard/settings.lua` | `api.isOtClient` = `client ~= nil and client.otcr == true` (antes SO 10 a 12) |
| `data/scripts/creaturescripts/player/guild_motd.lua` | só o comentário: o Canary já lê e grava a coluna; o script fica para pegar mudança feita pelo site com a guilda carregada |
| `data/libs/gamestore/senders.lua` | `sendRequestPurchaseData` no layout oficial do 0xE1 (tipos 2, 4 e 6); `sendTransactionDetails` (0xCB forma 0); 0xDB da troca de nome do hireling; resposta 0xEA |
| `data/libs/gamestore/parsers.lua` | `parseGetTransactionDetails` (0xC9), `parseGetOfferDescription` (0xE8), `parseStoreEvent` (0xE9, formato pelo tipo do diálogo pendente), `parseSetHirelingName` (0xEC); 0xC9, 0xE9 e 0xEC fora do `isUIExhausted` |
| `data/libs/gamestore/purchases.lua` | World Transfer (`processWorldTransferPurchase`, lista de mundos vazia, nunca cobra), Main Character Change (`processMainCharacterChangePurchase`, `concludeMainCharacterChange` grava `character_options.main`), troca de nome do hireling comprada pelo Buy; `askName` responde 0xE0 quando o modal é cancelado ou o hireling está fora da lâmpada |
| `data/libs/gamestore/helpers.lua` | `helpers.isPaidOnAnswer` e compra pendente |
| `data/libs/gamestore/constants.lua` | `GameStore.StoreEvents`, tipos de diálogo e `getPendingDialogType` (2 World Transfer, 4 Main Character, 6 texto) |
| `data/modules/modules.xml` | recvbytes 201 (0xC9), 232 (0xE8), 233 (0xE9) e 236 (0xEC) para `gamestore/gamestore.lua`. 129 (amigos) e 219 (Cyclopedia Map) registrados na instalação |
| `data/modules/scripts/gamestore/catalog/extras_extras_services.lua` | ofertas "Character World Transfer" (id 65004, 750 coins) e "Main Character Change" (id 65005, 250 coins), preços `ASSUMED(15.40)` |
| `data/scripts/creaturescripts/others/store_history_details.lua` | virou stub sem efeito (o extended opcode 225 saiu); continua porque `login.lua:175` ainda registra `StoreHistoryDetails` |
| `data/libs/systems/load.lua` | `dofile` da lib `friends.lua` |

Backup feito sem mudança: `data/libs/gamestore/player.lua`, `store.lua`, `data/modules/scripts/gamestore/init.lua` e `catalog/house_hirelings.lua`. `friends.lua` e `cyclopedia_map.lua` têm backup da versão de antes da revisão (foram criados nesta rodada).

**Canary: arquivos novos**

| Arquivo | Para quê |
|---|---|
| `data/libs/systems/friends.lua` | `FriendSystem`: consultas, regras e envio do 0x74 (todos os tipos); principal pelo `character_options.main` do site (ou o de maior nível entre os visíveis); badges do `kv_store`; visibilidade pela configuração do dono (05-1) |
| `data/modules/scripts/friends/friends.lua` | `onRecvbyte` 129 → `FriendSystem.parseAction` (ordem dos bytes do `client.exe`) |
| `data/libs/systems/cyclopedia_map.lua` | um gravador por subtipo do 0xDD (1 a 11); exploração por jogador no KV (`cyclopedia-map`: `completed`, `exploring`, `points`); 7 pontos por subárea, achado a 1 sqm; não manda nada a cliente < 1200 (08-12) |
| `data/modules/scripts/cyclopedia_map/cyclopedia_map.lua` | `onRecvbyte` 219 (0xDB nas 3 formas; a doação é lida e não tem efeito) |
| `data/modules/scripts/cyclopedia_map/areas_data.lua` | 28 áreas e 445 subáreas (212 com retângulo de imagem), gerado do `map-*.dat` oficial por `tests/lua/fase3b_mapa/gerar_areas_canary.py` |
| `data/scripts/creaturescripts/player/cyclopedia_map.lua` | login (subtipos 1, 11 e 5), think (subtipo 10 ao trocar de subárea) e logout |

**Banco: migrações novas** (`data-otservbr-global/migrations/`, só `CREATE TABLE IF NOT EXISTS`, sem `DROP`, `DELETE` ou `TRUNCATE`; **não rodadas**; `schema.sql` continua no `db_version` 65, sem estas tabelas)

| Migração | Tabelas e colunas |
|---|---|
| `66.lua` (amigos, 05-1) | `account_friends`, `account_friend_invites`, `account_friend_blacklist`, `account_friend_settings` e `account_badge_visibility`, com chave estrangeira para `accounts` (`ON DELETE CASCADE`) |
| `67.lua` (Trusted Device, 01-13) | `account_trusted_devices`: `id`, `account_id` (FK `accounts`, `ON DELETE CASCADE`), `token_hash` (SHA-256, único), `created_at`, `expires_at`, `last_used_at` |

**Site (`D:\OT SERVER\WEBSITE`)**: o site não cria tabelas (usa as das migrações); sem `composer`, `npm` ou `artisan migrate`.

| Arquivo | O que mudou e por quê |
|---|---|
| `app/Http/Controllers/Api/ClientLoginController.php` | lê as chaves oficiais do pedido sem recusar quem não as manda e grava o cliente no `account_event`; `stayloggedin` faz o `sessionkey` valer `session_ttl_stay_logged`; 2FA por e-mail com `haspendingcode`, `showresendbutton`, `emailcoderequestsuccessful` e `emailcoderequest`; Trusted Device; device verification; manda `restrictedstore`, `session.loginemail`, `session.charactertradepayments` (leilões em status 2 que a conta venceu), `isreturner`/`returnernotification` e status `frozen`; `istournamentworld` saiu (não existe no `client.exe`) (01-5, 01-6, 01-13, 07-15, 10-9) |
| `app/Support/TwoFactor.php` | `hasPendingEmailCode`; `enable` e `disable` esquecem os aparelhos confiáveis |
| `app/Support/LoginDetector.php` | `needsDeviceVerification`, desligado por padrão (`OT_DEVICE_VERIFICATION`) |
| `app/Http/Controllers/AccountSecurityController.php`, `app/Http/Controllers/Auth/PasswordResetController.php` | trocar ou recuperar a senha chama `TrustedDevices::forgetAll` |
| `config/ot.php` | `session_ttl_stay_logged` (7 dias), `OT_DEVICE_VERIFICATION`, `OT_RETURNER_INACTIVE_DAYS` |
| `tests/Feature/ClientLoginTest.php` | 7 testes novos (chaves 15.40, `stayloggedin`, 2FA por e-mail, Trusted Device, device verification, leilão pendente, returner); a tabela `account_trusted_devices` é criada no próprio teste |
| novos: `app/Support/TrustedDevices.php`, `app/Models/TrustedDevice.php`, `app/Support/Returner.php` | token do aparelho confiável (30 dias; nada quebra sem a tabela); regra de returner pelo último login (desligada até `OT_RETURNER_INACTIVE_DAYS`) |

`D:\OT SERVER\WEBSITE\docs\guildas.md` (documento do site) foi atualizado (o jogo agora lê e grava `guilds.motd`).

**Feito na instalação (2026-12-18):** bytes 129 e 219 no `modules.xml`, 0xE8 liberado em `shouldDispatchRecvbyteModuleForProfile`, Canary recompilado e instalado (backup em `backup-exe/2026-12-18-fase3b/`), dump do banco e migrações 66 e 67 aplicadas (`db_version` 67).

**Falta (mudança de código não feita):** o 11 em `CyclopediaMapData_t` (`src/enums/player_cyclopedia.hpp`); as tabelas das migrações 66 e 67 no `schema.sql`; tirar `registerEvent("StoreHistoryDetails")` de `login.lua:175` e então o stub; corrigir o comentário da variante 1 do `parseQuickLoot`.

## Fase 3 da auditoria, parte 1: protocolo 15.40 oficial (2026-12-18)

Mudado em `D:\OT SERVER\meu-server\canary\canary-main` junto com o cliente, para o Canary mandar e ler o **formato oficial 15.40** (ele também aceita o cliente oficial). Originais de cada arquivo, copiados antes da primeira edição, em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18\<mesmo caminho relativo>`. Fim de linha de cada arquivo preservado (todos em LF, menos `player_wheel.hpp`, em CRLF). `config.lua`, chaves e banco não foram tocados; nada foi enviado a git. Compilado em `D:\canary-build\bin\canary.exe` (RelWithDebInfo, sem warning C; `CLIENT_VERSION = 1540`); os `.lua` passaram no `luajit -bl`. **Não subiu e não foi testado em jogo**; o `canary.exe` da pasta do servidor ainda é o antigo (trocar com backup em `backup-exe/`). Ids, motivos e roteiro de teste: `docs/projeto/auditoria-2026-12-17/README.md`, seção 5, "Resultado da Fase 3 (parte 1: protocolo)".

| Arquivo | O que mudou e por quê |
|---|---|
| `src/server/network/protocol/protocolgame.cpp` | **0xC2** `sendPodiumDetails` conta só as raças que grava (02-N1). **0xC8** no layout oficial em `sendOutfitWindow` e `sendPodiumWindow` (sem `lookTypeEx`; montaria e 4 cores sempre, mesmo com `LookMount` 0; bloco OTCR da feature 118 só depois do fim oficial) (03-2, 03-22, 03-27). **Ícones** com o bool por ícone e o u8 0 da lista extra (`addCreatureIcon` com `withExtraList`) (02-1, 11-34). **0xA3** com o 2º u32 (0) no perfil 15.40 (11-2). **0xA0** com os 3 u16 do fim no perfil 15.40 (03-6). **0xCC** tipo 1 com o u32 (0) entre o valor e o elemento (13-1). **0x2B** `parsePartyAnalyzerAction` lê o u8 da ação 1 e chama `Party::setAnalyzerPriceType` (13-3). **0x2C** `sendLeaderTeamFinder` procura o líder antes, grava o u16 no fim com o líder primeiro e sem o u8 a mais (11-N1, 11-3). **0x2D** `sendTeamFinderList` reserva o u16 e grava no fim o número de times enviados, pula time sem líder, laço com `itt.first` (11-26). **0xD7** com o bool e os blocos por nível (loot limitado a 255), elementos s16 e lista de locais (08-1, 08-2). **0xD6** com o bool e, com progresso, a ocorrência e mais um u8 (08-3). **0xD8** lista final {u16, bool 1, bool 0} no lugar do u32 (08-10). **0xDA** tipo 1: nível de magia especializado em `int16` e posição do buffer restaurada depois de regravar o contador (08-6). **0xB1** `parseHighscores` lê o 3º u8 (08-5). **0xE4** `parseSendBuyCharmRune` (charm só se ação ≠ 3, raça só na ação 1) (08-11). **0xE6** `parseBugReport` lê as duas strings do Typo (14-4). **0x2E** `parseSetClientOptions`: só um comentário `ASSUMED(15.40)` (13-4). **0xF8** ramo 15.40 sem cortar o total de venda em `UINT32_MAX` (06-8). **0xD3** `parseSetOutfit` só passa o pacote ao módulo Lua do hireling quando o tipo (lido sem avançar) é 1: fechar a janela do hireling com Close não engole mais a troca de roupa seguinte do personagem |
| `src/server/network/protocol/protocolgame.hpp` | assinatura de `addCreatureIcon` com `withExtraList` (02-1) |
| `src/creatures/players/grouping/party.cpp`, `party.hpp` | novo `Party::setAnalyzerPriceType` (1 = Leader, senão Market, `ASSUMED(15.40)`), que recarrega os preços e atualiza o analyzer (13-3) |
| `src/creatures/players/components/wheel/player_wheel.cpp`, `player_wheel.hpp` | **0x5F**: o u16 depois do bool da quest do Monk leva só os pontos comprados com Hunting Task Points (`getHuntingTaskShopPoints()`, KV `task-board`/`wheel`); a conta do multiplicador foi separada em `getTaskBoardPromotionPoints(scope)`; `getExtraPoints` soma `wheel` e `elite-wheel`, e o Elite Bounty fica fora do u16 (`ASSUMED(15.40)`). O bônus da quest continua só nos pontos extras (09-9) |
| `data/libs/systems/hireling.lua` | `Player:sendHirelingOutfitWindow` no 0xC8 oficial, modo 3 com o u32 `hireling:getId()` (`ASSUMED(15.40)`), bloco OTCR só no fim (03-8) |
| `data/scripts/talkactions/god/protocol_probe.lua` | a sonda `update-target` manda os 2 u32 do 0xA3 (11-2) |
| `data/scripts/spells/conjuring/conjure_bolt.lua`, `conjure_piercing_bolt.lua`, `conjure_poisoned_arrow.lua`, `conjure_power_bolt.lua`, `conjure_royal_star.lua`, `conjure_sniper_arrow.lua`, `data/scripts/spells/support/mentor_other.lua` | `spell:register()` virou comentário (`-- spell:register()`): as 7 magias não estão no `spells.json` 15.40, não vão no 0xA4 e não podem ser aprendidas; nenhum arquivo apagado (12-2) |
| `data-otservbr-global/npc/enpa_rudra.lua` | saiu a oferta de Mentor Other (keyword e `learnSpell`) e o nome dela nas listas de magias de suporte e do nível 150 (12-2) |

Não mudou: `data/modules/scripts/hirelings/hireling_module.lua` (a marca `HIRELING_OUTFIT_CHANGING` continua depois de um Close, sem efeito, porque só o tipo 1 chega ao módulo). Ficou: `sendMonsterPodiumWindow` manda u16 0 no lugar da raça salva do pódio.

## Containers: pacote 0x75 (2026-12-09)

- `parseContainerAction` trata o 0x75 oficial: ação 0 ordena (`Game::playerSortContainer`), ação 1 move para os containers de Obtain (`Game::playerMoveContainerContentToObtain`). Originais em `D:\OT SERVER\backup\containers-0x75-2026-12-09\`; mesma mudança em `D:\canary-fork\canary` (sem commit).
- `canary.exe` compilado e instalado no mesmo dia (protocolo 1540); anterior em `backup-exe/2026-12-09-containers-0x75/`. Não testado em jogo. Detalhes: `docs/funcionalidades/containers/analise.md`.

## Canary 15.40 (2026-12-01): primeira rodada, depois compilada

> Atualização de 2026-12-06: o Canary foi compilado localmente e roda em 1540 (`CLIENT_VERSION = 1540`, `canary.exe` de 2026-12-06 em `canary-main`). O texto abaixo descreve o que foi mudado nessa primeira rodada, quando ainda não estava compilado.

- Mudado em `D:\OT SERVER\CANARY SERVER\canary-main` (originais em `D:/OT SERVER/backup/canary-1540-wheel-2026-12-01/`): `CLIENT_VERSION` 1540 (o servidor passa a recusar 1525), Roda com 8 encaixes por qualidade, Reshape (`0xE7` ação 2), pacotes `0x5F` e `0x62` no formato 15.40, perks das fatias e augments por vocação como no planner oficial, Roda em qualquer protection zone. `data/items/appearances.dat` é o da 1540; `proficiencies.json` era o da 1525 (trocado em 2026-12-02, ver `docs/funcionalidades/proficiencia/implementacao.md`).
- O build local passou a existir em 2026-12-01 (`D:\canary-build-compilar.cmd`); antes o executável vinha do GitHub Actions no fork `lucasgiovannibr/canary`.

## Versão do servidor 15.25 (2026-11-28, histórico)

O `canary.exe` em `canary-main` passou a ser compilado da própria pasta (protocolo **15.25**): entrar com a versão **1525**. O executável anterior (22/11) aceitava 1511 e está em `D:\OT SERVER\backup\social-team-finder-2026-11-28\exe-2026-11-22`. Com 1511 contra o servidor novo o cliente falha ao entrar (`Unhandled opcode 0x00 ... previous opcode: 0xE5`, `invalid packet size`). Com 1525 o login funcionou (testado pelo usuário). `data/things/1525` já existe.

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
