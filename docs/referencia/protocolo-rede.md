---
tipo: referencia
status: vivo
area: protocolo
versao: "15.40"
---

# Protocolo e rede

## Login

Controlado por `modules/client_entergame/entergame.lua` (`EnterGame.doLogin`).

1. A versão é sempre a fixa (`g_game.getFixedClientVersion()`, hoje 1540); a tela de login não tem seletor. Se os assets faltam, `client_assets` oferece o download.
2. Escolha do caminho:

```lua
if clientVersion >= 1281 and G.port ~= 7171 then  -- HTTP
else                                              -- ProtocolLogin (TCP)
```

> A caixa "HTTP login" **não** decide o caminho; só escolhe HTTP ou HTTPS dentro do caminho HTTP. Com a porta 7171 o cliente sempre usa TCP.

### Caminho HTTP

- `EnterGame.tryHttpLogin` separa host, path e porta da URL (porta na URL sobrescreve a do campo).
- `net/httplogin.cpp` faz POST JSON `{email, password, stayloggedin, type:"login"}` (+ `token`).
- Resposta precisa ter `session` e `playdata.{worlds, characters}`.
- Mundo usa `externaladdressprotected` / `externalportprotected`.
- Porta 443 ou `https://` força HTTPS primeiro, com fallback para HTTP.

### Serviço de criação de conta e personagem (`Services.createAccount`)

POST JSON para o `accountCreationClientServices` oficial (no nosso `init.lua`: `Services.createAccount`,
`http://127.0.0.1:8000/api/accountcreation`, atendido por `AccountCreationController` do site). Corpos iguais aos do `client.exe` 15.40; tabela completa e respostas em
`docs/funcionalidades/login-e-conta/analise.md` (seção 2.3).

| Pedido | Corpo | Quem usa |
|---|---|---|
| Estado | `{"type":"getaccountcreationstatus"}` (chave minúscula) | Start Your Journey e Create a new Character (lista de mundos, `RecommendedWorld`, `IsCaptchaDeactivated`) |
| E-mail | `{"Type":"CheckEMail","EMail"}` | Start Your Journey |
| Senha | `{"Type":"checkpassword","Password1"}` (`ASSUMED(15.40)`: `Type` ou `type`) | Start Your Journey |
| Nome | `{"Type":"CheckCharacterName","CharacterName"}` | as duas janelas, 500 ms depois da última tecla |
| Sugerir | `{"Type":"GenerateCharacterName"}` | as duas janelas |
| Criar conta | `{"Type":"CreateAccountAndCharacter","ReCaptcha2Token","ReCaptcha3Token","EMail","Password","CharacterName","CharacterSex","SelectedWorld","ClientType":"Client","PersonalizedAdsAccepted","DistributionChannel":"Regular","OperatingSystem"}` | `createAccount.lua`; com `Success` entra com e-mail e senha digitados |
| Criar personagem | `{"Type":"createCharacter","SessionKey","CharacterName","CharacterSex","SelectedWorld","PlayTutorial","ClientType":"Client","NameIsGenerated","DistributionChannel":"Regular"}` | `createcharacter.lua`; `SessionKey` vem de `session.sessionkey` do login; depois refaz o login e seleciona o novo personagem |

Sem o serviço (URL vazia, erro ou resposta sem mundos) as janelas mostram "Sorry" com "This Service is currently not
available. Please try again later or use the website.". O Create a new Character, sem o serviço, usa os mundos do login
e confere o nome só no cliente.

### Caminho TCP

`modules/gamelib/protocollogin.lua`.

### Entrada no mundo

`characterlist.lua` → `g_game.loginWorld(...)` → `ProtocolGame::login` → `sendLoginPacket` (`protocolgamesend.cpp`). Um módulo pode anexar dados ao pacote implementando `getLoginExtendedData`.

### RSA

`g_game.chooseRsa(host)` em `modules/gamelib/game.lua`: chave CipSoft para `*.tibia.com` / `*.cipsoft.com`, chave OTServ para o resto.

## Versões

Versão única: `FIXED_CLIENT_VERSION` em `modules/gamelib/game.lua` (hoje **1540**), lida por `g_game.getFixedClientVersion()`; `supportedClients` tem só essa entrada. Regra, limpeza em andamento e troca de versão em `docs/referencia/versao-unica.md`. O C++ ainda guarda os ramos de versões antigas (limpeza por fases); `getClientProtocolVersion` (exceções 980–1002) é resto disso.

## Enquadramento do pacote (`net/protocol.cpp`)

Envio: padding (>= 1405) → XTEA → sequência ou checksum → tamanho. Recebimento faz o inverso, com descompressão zlib quando há sequência de pacotes.

## Recebimento

`ProtocolGame::parseMessage` (`protocolgameparse.cpp`):

1. Chama primeiro o Lua: `onOpcode(opcode, msg)`. Se um módulo registrou o opcode, **o parser C++ é ignorado**.
2. Senão, `switch (opcode)` com os `parseXxx`. Vários opcodes mudam de significado conforme versão ou feature.

Constantes: `Proto::GameServerOpcodes` e `Proto::ClientOpcodes` em `protocolcodes.h`. Faixa reservada ao OTClient: 50 em diante (51–99 no servidor, 51–94 no cliente, com alguns já usados).

Atenção: um byte lido a mais ou a menos desalinha o resto do pacote. Confira o código do servidor ao mudar um parser.

## Opcodes customizados do OTClient (servidor → cliente)

| Opcode | Uso |
|---|---|
| 50 | extended opcode |
| 51 | alcance do mapa |
| 52 / 53 | anexar / remover efeito |
| 54 / 55 | shader de criatura / mapa |
| 56 | "digitando" |
| 60 / 61 | paperdoll |
| 67 | liga/desliga features |
| 75 | descrição de andar |
| 91 | Task Board |

## Extended opcode (forma mais simples de integrar com o servidor)

Texto ou JSON sem tocar em C++. O servidor precisa enviar o extended opcode `0` para liberar o envio do cliente. `0` e `2` (ping) são reservados.

```lua
-- receber
ProtocolGame.registerExtendedOpcode(100, function(protocol, opcode, buffer) end)
-- ou JSON, com partes S/P/E remontadas automaticamente
ProtocolGame.registerExtendedJSONOpcode(101, function(protocol, opcode, data) end)

-- enviar
local protocol = g_game.getProtocolGame()
protocol:sendExtendedOpcode(100, "texto")
protocol:sendExtendedJSONOpcode(101, { action = "x" })
```

Sempre fazer o `unregister` correspondente no `terminate`. Em módulos com `Controller`, `self:registerExtendedOpcode` já faz isso.

Em uso hoje (conferido em 2026-11-30):

| Código | Uso | Servidor |
|---|---|---|
| 0 / 2 | ativação / ping | protocolo |
| `ExtendedIds.Locale` | idioma (`client_locales`) | opcional |
| 201 | `game_shop` | script em `modules/game_shop/serverSIDE` |
| 215 | `mods/game_tasks` (não carregado) | `mods/game_tasks/serverSIDE` |
| 224 | ordenar container, só reserva quando o servidor não responde ao 0x75 (`game_containers/sorting.lua`) | `creaturescripts/others/container_sort.lua` (nosso) |
| 225 | Details do History da Store (`game_store.lua`) | `creaturescripts/others/store_history_details.lua` (nosso) |
| 226 | ofertas da página que aceitam Cosmetic Tokens, `"1,2,3"` (`game_store.lua`) | `libs/gamestore/senders.lua` (nosso) |

Patch para TFS: `tools/tfs_extendedopcode.patch`.

## Pacotes binários lidos em Lua

`ProtocolGame.registerOpcode` passa na frente do parser C++. Há um handler por opcode no cliente inteiro (registrar de novo é erro). O handler consome o pacote, a não ser que devolva `false` sem ter lido nada.

| Opcode | Conteúdo | Arquivo |
|---|---|---|
| 0x2C / 0x2D | Team Finder | `game_social/protocol.lua` |
| 195 / 199 | leilão e lista de casas | `game_cyclopedia/tab/house/house.lua` |
| 217 (0xD9) | estágio do bestiary mudou | `game_cyclopedia/tab/bestiary/bestiary.lua` |
| 218 | dados do personagem: tipos 3, 4, 5 e 11 (os demais voltam ao motor) | `game_cyclopedia/tab/character/character1410.lua` |

**`0xDA` tipos 13, 14 e 15 (Offence, Defence, Misc) no formato oficial 15.40, 2026-12-05.** Conferido no leitor do `client.exe` (`140665ab0`, `0xDA_CYCLOPEDIACHARACTERINFO.txt`). Cada `double` tem 5 bytes (`u8` precisão, `u32`). Em relação ao formato anterior, a 15.40 tem um `double` a mais nos grupos de forja, a fonte "Reward of the Month" (`charinfo_source_reward_month`; o enum do cliente lista ONSLAUGHT, RUSE, MOMENTUM, TRANSCENDENCE e AMPLIFICATION), e um sétimo valor no critical chance:

| Tipo | Grupos de `double` (15.40) | Antes |
|---|---|---|
| 13 Offence | critical chance 7, critical damage 6, life leech 5, mana leech 5, onslaught 5, cleave 1 | 6, 6, 5, 5, 4, 1 |
| 14 Defence | dodge 6; depois `u32`, `u16`, `double` (magic shield), `u16` reflect, `u16` armor, `u16` mantra, `u16` defesa, `u16` do equipamento, `u8` skill, `u16` shielding, `u16` wheel, 5 `double` (mitigation) e `u8 n {u8, u8 elemento, double}` (85 bytes mais 7 por resistência) | dodge 5 |
| 15 Misc | momentum 6, transcendence 5, amplification 4 | 5, 4, 3 |

O resto dos três pacotes não mudou. `ASSUMED(15.40)`: a posição do valor novo dentro de cada grupo (lido e enviado por último; desde 2026-12-05 o Canary manda ali o bônus temporário do calendário, 0 sem bônus ativo, e o cliente guarda em `onslaughtReward`, `dodgeReward`, `momentumReward`, `damageReflectionReward` e mostra a linha "from Reward of the Month"; na aba Misc da 15.40 o segundo e o terceiro grupos aparecem como Transcendence e Amplification) e o significado do sétimo valor do critical chance. O leitor do motor (`parseCyclopediaCharacterInfo`) segue esse formato com `getClientVersion() >= 1540`; versões antigas ficam como estavam (no tipo 14 antigo há um `u16` depois do wheel e um sexto `double` de mitigation, que a 15.40 não tem: era a causa do `InputMessage eof reached` de 143 bytes ao abrir Defence). Canary: `sendCyclopediaCharacterOffenceStats`, `DefenceStats`, `MiscStats` e `addCyclopediaCriticalSkill` em `protocolgame.cpp`. Teste: `tools\run_lua_tests.ps1 -Suite cyclopedia`. **Cliente e servidor precisam ser trocados juntos**: um executável novo com o outro antigo quebra as três abas.

### Daily Reward (fork do Canary, 2026-11-30)

`0xE4` é lido por `game_rewardwall`: `u8` dias; para cada dia, conta free e depois premium: `u8` 2 (resgate direto), `u8` quantidade de pacotes e, em cada um, `u8` tipo e os dados:

| Tipo | Dados | Recompensa |
|---|---|---|
| 1 | `u16` item, `string` nome, `u8` quantidade | item (temple teleport scroll) |
| 2 | `u8` | Prey Wildcards |
| 3 | `u16` minutos | XP Boost (formato antigo) |
| 4 | `u8` | Cosmetic Tokens |
| 5 | `u8` | Bounty Reroll Token (não é mais enviado desde 2026-12-01: o token diário é o do "Claim" da Task Board) |
| 6 | `u16` minutos, `u8` percentual | XP Boost |

Um tipo desconhecido é lido como `u8` e gera aviso no log (um tipo com outro formato desalinha o resto do pacote).

**15.40 (formato oficial, a partir de `getClientVersion() >= 1540`)**: o `0xE4` não tem o byte de modo (sempre "resgatar tudo") e os tipos são 1 item (`u16`, `string`, `u8`), 2 Prey Wildcards (`u8`), 3 XP Boost (`u16` minutos, `u16` percentual) e 4 Cosmetic Tokens (`u8`); o final é `u8 n {u32}` (ids dos bônus da área de descanso, sem texto) e `u16`. No `0xE2`, com a recompensa já pega, o servidor manda sempre o estado 1 e o `u16` dos tokens (mesmo 0). O pacote de resgate do cliente (`0xDA`: `u8`, `u8 n {u16, u8}`) já era igual. Canary: `data/modules/scripts/daily_reward/daily_reward.lua`; cliente: `game_rewardwall.lua` (`readOfficialRewardDay`). Clientes antigos continuam no formato acima.

**Conferido no `client.exe` oficial 15.40 (Ghidra, 2026-12-03; funções `14066c8d0`, `14066c730`, `14066c700`, `140686b10`, `1406f6030`):**

- `0xE4` é a mensagem protobuf `DailyReward`: lista de dias (cada um com dois `DailyRewardSet`, free e premium), lista de `RewardStreakBonusEntry` e um `u16` final. **Corrigido em 2026-12-05 (`TDailyRewardStorage`):** os `u32` são a tabela do Reward Streak Bonus (percentual de XP de proficiência em dobro por tamanho de streak, lida como `lista[min(streak, n) - 1]`) e o `u16` final é o reward streak atual (mesmo campo que o último `u16` do `0xE2`). **Ajustado em 2026-12-05 (Lua):** o Canary manda 7 valores (1 a 7, `ASSUMED(15.40)` por nível) e o streak; o cliente lê a tabela e a usa no texto. Ver `docs/funcionalidades/daily-reward/analise.md` §2.1.
- `0xE2`: estado 1 lê `u16` e `u16`; estado 2 lê `u32`, `u16` e `u16`; qualquer outro estado lê só o `u16` final. Confere byte a byte com o que o Canary envia. O `u16` do estado são os **jokers necessários** (o saldo é o recurso `0x15`); desde 2026-12-05 o Canary manda 0 ali para `>= 1540` e o cliente lê assim (confirmado em 2026-12-12: `FUN_140486930` usa o campo no texto dos jokers). Estados da sequência: 0 coletado, 1 expirado, 2 correndo, 3 pausado, 4 nunca coletou; **o Canary manda 1 depois de coletado, quando o oficial é 0** (um cliente oficial mostraria "expired"; o nosso trata como coletado). O `parseOpenRewardWall` do cliente segue essa estrutura oficial para `>= 1540` desde 2026-12-05.
- `0xA9` (`GameserverMessageRestingAreaState`) tem **um único `bool`**. O `0xDE` usa o mesmo leitor. O Canary manda `u8, u8, string` (formato antigo) e o OTClient lê assim; para um cliente oficial isso desalinharia o pacote.
  **Ajustado em 2026-12-03:** com `getClientVersion() >= 1540` / `clientVersion >= 1540` o Canary (`sendRestingStatus`) manda só o `bool` e o cliente (`parseRestingAreaState`) lê só ele; o texto do ícone é montado em `game_rewardwall.lua` (`getRestingAreaText`: Premium todos os bônus, Free HP e mana). Formatos antigos inalterados. Executáveis instalados com backup em `backup-exe/2026-12-03-resting-a9/` (cliente e servidor).
- `0xDA`: `bool`, `u8` (quantidade de itens escolhidos, sempre 0 hoje) e, por item, `u16` e `u8`. O `bool` é o inverso do primeiro `bool` do último `0xE2` (**resolvido em 2026-12-05**): 0 = shrine, 1 = Instant Reward Access, como o OTClient já envia (o Canary ignora o byte e decide pela posição).
- Análise completa, nomes dos campos do `0xE2`, recurso `0x59`, destaque do botão pelo `0xDE` e textos oficiais: `docs/funcionalidades/daily-reward/analise.md`.
- O cliente oficial tem as imagens `icon-rewardarrow-loop-active/inactive` (seta do dia 7 de volta ao dia 1), que o nosso ainda não usa.

### Calendário de aniversário: `0x5A` / `0x5E` (conferido no `client.exe`, 2026-12-03)

Nome oficial: `REWARDMONTHDIALOG` / `REWARDMONTHCLAIM` (`TRewardMonthProtocolMessageHandler`, modelo QML `TRewardMonthListModel`, papéis `caption`, `claimType`, `claimEndTimestamp`, `isCurrentDay`, `rewardInformation`, `rewardTooltip`, `isElided`). Funções Ghidra: `140676940` (leitura), `140567270` (conversão para o modelo), `140484a40` (clique em Claim). O que o decompilado mostra, e que **difere do que o fork assumia**:

- Cabeçalho: `bool` (abrir a janela), `u8` resgatados, `u8` mínimo para a montaria, `u8` dias. Confere.
- **A data de cada dia não vem no pacote**: o cliente tem os títulos fixos "December 01" a "January 09" (40) e usa o índice. Os dois bytes que o fork chamava de "dia" e "mês" são, no oficial, **dois `bool`** (o primeiro lido como `== 1`, o segundo como `!= 0`); no clique em Claim o primeiro decide se o cliente pede uma confirmação antes de resgatar.
- Cada dia: `u8 n` recompensas, o `u8` de estado (passa por uma tabela e um valor desconhecido lança "unhandled enum value"), os dois `bool` e `bool` + `u32` segundos (o `u32` vira `claimEndTimestamp` = agora + segundos).
- Cada recompensa: `s32` quantidade, **`u8` = caractere da unidade** (`%` = formata como porcentagem, `x` = "x " antes do texto), `string` = texto do tooltip, **`u8` = tipo** (0 a 13; tabela de tipo para ícone da folha `rewardmonth/icons-reward-month.png`, 16 ícones). O fork manda o tipo no primeiro `u8` e `0` no último: troca de posição em relação ao oficial.
- No clique, para a recompensa de tipo mapeado 2, o cliente soma o saldo atual com a quantidade e, se passar do teto, mostra um aviso em vez de resgatar (sugere um recurso com limite, por exemplo Hunting Task Points; **não confirmado**).
- `0xE5`/`0x5E`: o `0x5E` é um `u8` (índice do dia).
- **Ajustado em 2026-12-03 (Lua, vale ao reiniciar o servidor e o cliente; sem recompilar):** o Canary (`anniversary_calendar.lua`) manda unidade, texto e tipo na ordem oficial e os dois `bool` (confirmação sempre 0; "hoje" = dia que pode ser resgatado agora); o cliente (`anniversary.lua`) lê nessa ordem, monta o título do dia pelo índice a partir de 1 de dezembro de 2026 e formata como porcentagem quando a unidade é `%`. Os números de tipo continuam os nossos (1 a 6), `ASSUMED(15.40)`. Teste offline: `tests/lua/anniversary` (`powershell -File tools\run_lua_tests.ps1 -Suite anniversary`, 6 passam, pacote simulado que confere o tipo de cada leitura). Falta teste em jogo com o Canary real.
- **Tipos oficiais (enum lido no `client.exe`, 2026-12-05):** 0 Bounty Points, 1 Cosmetic Tokens, 2 Prey Wildcards, 3 Weapon Proficiency XP, 4 Hunting Task Points, 5 Presents from Santa Claus, 6 Bonus Loot, 7 Extra Bestiary Progress Chance, 8 Bounty Task XP, 9 Transcendence, 10 Onslaught, 11 Ruse, 12 Momentum, 13 Amplification. O tipo 2 do aviso de teto é Prey Wildcards.
- **Porcentagem em décimos:** o cliente oficial divide a quantidade por 10.0 (`140567270`) quando a unidade é `%`: 35 = 3.5%, 1000 = 100%. Servidor e cliente seguem isso desde 2026-12-05.
- **Completado em 2026-12-05 (Canary Lua + C++, cliente Lua + C++):** tipos oficiais, os 38 dias, dias com várias recompensas (combo de forja e último dia), bônus temporários de 2 h contados só com o sinal de batalha (loot, bestiário, XP de proficiência, XP de bounty, Transcendence, Onslaught, Ruse, Momentum, Amplification), primeiro `bool` do dia = 1 quando resgatar trocaria um bônus ativo (o cliente pergunta antes de mandar o `0x5E`), +1% de XP por resgate com teto de 30% até o server save de 2027-01-15, dia virando no server save. Teste offline: suíte `anniversary`, 8 passam. **Jogo em 2026-12-05** pelo usuário (funcionou, sem detalhe por caso).
- `ASSUMED(15.40)` (fonte única: tibia.gg; tibia.com e as wikis recusaram a leitura automática): a lista e os valores dos 38 dias, o bônus novo substituir o antigo (o `client.exe` tem o texto "bonusoverwrite"; o tibia.gg diz que não acumulam), o bônus de bestiário como chance de a morte contar em dobro, a Amplification do calendário também valer sobre os bônus do próprio calendário, o texto da janela de confirmação e o ícone de cada tipo na folha `icons-reward-month.png`.
- **Quando o servidor manda `open = 1`** (regra do usuário, 2026-12-05): em todo login enquanto houver dia disponível sem resgate; com tudo resgatado, só volta a abrir quando o próximo dia destravar. Em jogo em 2026-12-05.
- **Não decifrado**: o valor de cada estado do `u8` do dia; a ligação de `isCurrentDay`/`isElided` com os dois `bool`. **Não feito**: a montaria (NPC Desmond Cheers) e o aviso de teto de Prey Wildcards no cliente.

### Character Auction: `0x76` / `0x80` (conferido no `client.exe`, 2026-12-06)

Lidos e enviados em C++ (`parseCharacterTradeConfiguration`, `sendCharacterTradeConfigurationAction`). Layout,
eventos `g_game.onCharacterTrade*` e funções `g_game.*CharacterTrade*` em `docs/funcionalidades/character-auction/plano.md` (seções 3 e
fase 3). Teste offline: `tools\run_lua_tests.ps1 -Suite charactertrade`.

### Weekly Tasks (Task Board)

O quadro semanal termina com `u32` Soulseals da semana só para clientes a partir da 15.21 (Canary `usesWeeklySoulsealsTail`); o cliente lê esse campo só com `getClientVersion() >= 1521`. O horário do reset (`u32`, unix) vai ao Lua como `resetTimestamp`.

Os tipos 4 e 6 só vão para o OTClient (`client.os` 10 a 12). O saldo de Cosmetic Tokens usa o recurso 22 do pacote `0xEE` (`ResourceTypes.COSMETIC_TOKENS`, `u64`) antes da 15.40. **Desde 2026-12-05, para `>= 1540`**, o Canary manda o recurso `0x59` com 32 bits (id que o `client.exe` lê como `s32` e guarda no storage da Reward Wall; `ASSUMED(15.40)` que seja o de Cosmetic Tokens) e o C++ do cliente (`parseResourceBalance`) o guarda como `RESOURCE_COSMETIC_TOKENS`, então os módulos Lua não mudam. **Servidor e executável do cliente têm de ser trocados juntos**: um `otclient.exe` anterior leria o `0x59` como `u64` e desalinharia o pacote.

## Features de protocolo

`Otc::GameFeature` (`const.h`) controla variações do formato. Ligadas em `modules/game_features/features.lua`, numa lista fixa (`FIXED_FEATURES`, sem blocos de versão; o Lua não checa mais as features dessa lista, só o C++); o servidor pode sobrescrever pelo opcode 67. Não criar feature nova para diferença de versão.

```lua
g_game.enableFeature(GameAllowPreWalk)
if g_game.getFeature(GameTaskboard) then ... end
```

## Outros recursos de rede

- `HTTP.get/post/download/ws*` em `modules/corelib/http.lua` sobre `g_http`.
- Gravação e reprodução de sessão (`.cam`): ver `records/README.md`.
- `g_proxy`: conexões por proxy.
- `g_game.ping`, `g_game.changeMapAwareRange`.

## Dados de criaturas da party (opcode 0x8B)

`parseCreatureData`: tipo 0 criatura completa; 11 mana em % (`Creature:setManaPercent`, evento `onManaPercentChange`); 12 mostrar ou esconder o status do membro (evento `onPartyShowStatusChange`); 13 vocação (evento `onCreatureVocationChange`); 14 ícones. Até 2026-11-28 os tipos 11 e 12 eram lidos como vocação.

## Team Finder (0x2C e 0x2D)

Tratado em Lua com `ProtocolGame.registerOpcode` (`modules/game_social/protocol.lua`), sem C++. 0x2C = próprio time (ações 0 pedir, 1 retirar, 2 status de um membro, 3 publicar); 0x2D = lista de times (0 pedir, 1 pedir para entrar, 2 sair). O servidor não responde ao retirar.

Corrigido no Canary local em 2026-11-28 (`protocolgame.cpp`; original em `D:\OT SERVER\backup\social-team-finder-2026-11-28`; exige recompilar o servidor): `sendLeaderTeamFinder` escrevia a contagem por cima do primeiro membro, e `parseMemberFinderWindow` procurava o time de quem pedia em vez do líder. O cliente ainda lê o formato antigo (nele o primeiro membro fica sem id).

Acrescentado no Canary local em 2026-11-28 (compilado no fork `lucasgiovannibr/canary`, branch `social-team-finder`, workflow `build-windows-teamfinder.yml`, e instalado no mesmo dia; subiu sem erros, Team Finder não testado em jogo; originais em `D:\OT SERVER\backup\social-team-finder-2026-11-28\antes-dos-tres`):

- Canal de chat do time (`Chat::createTeamChannel`, ids 10000+): criado ao publicar; entram o líder e quem está convidado ou aceito; sai quem é rejeitado ou desiste; fecha junto com o anúncio.
- O anúncio expira 30 minutos depois do horário marcado ("Immediately": depois da primeira publicação). O servidor manda 0x2C com o byte 1, que também passou a ser enviado ao retirar.
- O líder recebe 0x2C sem pedir quando alguém pede para entrar ou desiste.
- Ignore List: ela só existe no cliente, então quem rejeita é o cliente do líder (`rejectIgnored` em `game_social/tab_assemble.lua`), usando `game_console`.

## Tipo de criatura (opcode 0x95)

`parseCreatureType`: id (u32), tipo (u8) e, em 1281+ quando o tipo é summon (3), o id do dono (u32); se o dono não é o jogador local, vira `CreatureTypeSummonOther`. Até 2026-11-28 o id do dono não era lido.

## Magias liberadas e alteradas (0x2E e 0x60; conferido em 2026-12-13)

- **0x2E UNLOCKEDSPELLS** (S→C, `FUN_14065e1d0`): `u16 n` + `n × u16` id da magia. Lido em `parseUnlockedSpells`
  (`protocolgameparse.cpp`) → `g_game.onUnlockedSpells(ids)` → `Spells.setUnlockedSpells` (filtro "Learnt Spells" da
  Spell List). O Canary envia em `ProtocolGame::sendUnlockedSpells`, logo depois do 0x9F e ao aprender ou esquecer
  uma magia. **Diferença:** no oficial o pacote traz só as magias recém-aprendidas (`FUN_1406e40d0` trata cada id como
  novo); o Canary manda a lista inteira, sem olhar o nível. O Auto-Insert New Spells
  (`game_actionbar/logics/AutoInsertSpells.lua`) compara as listas. O mesmo número 0x2E no sentido C→S é outro pacote (opções do cliente).
- **0x60 SPELLDATAMODIFICATION** (S→C, `FUN_14066cea0`): `u16 n` + `n × {u16 id, u8 tipo, s32 valor}`. Tipo
  conferido em `FUN_1406d27e0` (2026-12-14): 0 = custo de mana, 1 = cooldown (ms), 2 = cooldown do grupo primário,
  3 = do secundário; o valor é um delta com sinal somado à base e cada pacote troca a tabela inteira. Lido em `parseSpellDataModification` → `g_game.onSpellDataModification` →
  `Spells.setModifications`. O Canary ainda não envia. O 0x60 C→S é outro pacote (Imbuement Tracker).
- Detalhes e ficha: `docs/funcionalidades/mini-janelas/spells-imbuements.md`.

## Outros achados das mini janelas (conferidos em 2026-12-14)

- **0xA1 PLAYERSKILLS**: depois das skills vem `u8 n × {u8 elemento, s16}` (`CharacterInfoMagicSkillBoost`), o nível
  mágico especializado por elemento (0 físico, 1 fogo, 2 terra, 3 energia, 4 gelo, 5 sagrado, 6 morte, 7 cura...).
  Cliente: `parsePlayerSkills` → `g_game.onSpecializedMagicLevels`; Canary: `AddPlayerSkills` manda a lista.
- **0xD0 S→C**: 1º u16 = missão, 2º u16 = linha da quest, nos modos 0 e 1 (`FUN_1406af5a0`).
- **Estados de VIP**: 4 = online e 5 = offline (`vipwidget.qml`).

## Containers (0x6E, 0x75, 0x78, 0xCC; conferido em 2026-12-09)

- `0x6E`: depois dos itens vêm a categoria atual do Store inbox (u8), as categorias (`u8 n` + `{u8 id, string}`), `bool` movível e `bool` segurado pelo jogador; ficam em `Container` (`getStoreInboxCategory`, `getStoreInboxCategories`, `isMovable`, `isHeldByPlayer`).
- Byte de container do item: **máscara**; bit 1 → u32 Loot, bit 2 → u32 contador, bit 8 → u32 Obtain, nessa ordem; bit 4 só destaca.
- `0x75` (cliente): cid, ação; 0 = ordenar (critério u8 0–7, bool containers primeiro, bool aninhados); 1 = mover para Obtain (bool aninhados).
- `0xCC`: cid, índice u16, categoria do Store inbox u8 (a atual ao paginar).
- `0x78`: termina com um `bool` a mais (vai 0, `ASSUMED(15.40)`).
- Detalhes e diferenças: [containers/analise](../funcionalidades/containers/analise.md).

## Store: destino do botão (0xA8 servidor → cliente; conferido em 2026-12-17)

Layout oficial (`servidor_para_cliente/store/0xA8_SETSTOREBUTTONDEEPLINK`, função 140661190): u8 tipo; tipo 1 → u8;
tipo 2 → string, string; tipo 3 → u8; tipo 4 → u32; tipo 5 → string; tipos 0 e outros → nada; depois u8 e u8.

- É o mesmo destino que o cliente manda no `0xFB` (`sendRequestStoreOffers` e vizinhos): 0 Home, 1 Premium Boost,
  2 categoria e subcategoria, 3 Useful Things, 4 oferta (id), 5 busca; os dois u8 finais são ordenação e tipo de serviço.
  Os nomes vêm dessa comparação (`ASSUMED(15.40)` no leitor); o leitor oficial só dá os bytes.
- Cliente: `parseSetStoreDeepLink` → `g_game.onStoreDeepLink(tipo, número, texto, subtexto, ordenação, serviço)`
  (número = u8 ou u32 do tipo; textos vazios quando o tipo não os traz). `game_store` guarda o destino e o botão Store
  (`toggle`) abre a Store nele pelo `openShortcut`; tipo 0, desconhecido ou sem dado abre a Home. `ASSUMED(15.40)`: o
  destino vale até outro `0xA8` ou o fim do jogo (no oficial fica no `storeButtonController` em C++, fora do QML).
  Premium Boost e Useful Things saem com ordenação 0 e serviço 1 fixos (`addStoreRequestTail`).
- Antes de 2026-12-17 o leitor lia só um u8 e desalinhava os pacotes seguintes.
- Servidor: `data/scripts/creaturescripts/player/store_button_indicators.lua` manda o `0xA8` no login, logo depois do `0x19` (cliente >= 1540): `STORE_DEEPLINK` no topo fixa o destino; sem ele vai a primeira oferta em promoção, senão a primeira nova (tipo 4 com o id); sem nenhuma, nada é enviado e o botão abre a Home. Os dois u8 finais vão 0 (`ASSUMED(15.40)`). É script Lua: não precisa recompilar, só reiniciar o servidor. Conferido offline: o script rodou no cliente com `NetworkMessage` falso e os bytes passaram pelo leitor (2026-12-17). Testado em jogo em 2026-12-17 (Canary local, cliente desta build): no login chegou `0xA8` tipo 4, oferta 45097, e o botão Store pediu essa oferta e abriu Cosmetics › Outfits com a Full Armoured Archer Outfit (nova) escolhida.
- Suíte offline `storedeeplink` (todos os tipos, com um `0x19` depois para pegar byte a mais ou a menos, e o pedido
  que o botão Store manda para cada destino).

## Som (0x83 tipos 6 e 7, 0x85; conferido no `client.exe` em 2026-12-14)

| Pacote | Campos | O que faz |
|---|---|---|
| `0x83` tipo 6 | u8 origem (0 global, 1 própria, 2 outros jogadores, 3 criaturas), u16 efeito | som na posição do pacote |
| `0x83` tipo 7 | u8 enum, u8 origem, u16 efeito | segundo som. `ASSUMED(15.40)`: enum 1 toca 250 ms depois (`distanceAttackImpactDelay`) |
| `0x85` | u8 tipo, u16 id | 0 ambiente do lugar, 1 música do lugar, 2 efeito sem posição. Nos tipos 0 e 1 o id 0 para |

Regras de volume, distância e música: [som/analise.md](../funcionalidades/som/analise.md).

## Morte (0x28 servidor → cliente)

- `0x28` + tipo (u8); se o tipo é 0 (morte comum), + redução por luta injusta (u8, 100 = sem redução); por fim um `bool` (u8): Death Redemption disponível.
- O cliente passa os três valores a `g_game.onDeath(deathType, penalty, canUseDeathRedemption)`; a janela de `game_playerdeath` usa os textos oficiais
  `death_dialog_*` e, com o `bool` ligado, troca o parágrafo da Store por `death_dialog_store_button_subsequent_blessing`. No Canary, `Player::canUseDeathRedemption` decide (última morte, 24 h, fora do Retro Hardcore).

## Stash (0x28 cliente → servidor, 0x29 servidor → cliente)

Conferido em 2026-12-02 contra a função oficial `FUN_140687890` (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes\140687890.c`) e contra o Canary (`parseStashWithdraw`):

- `0x28` + ação (u8). Ações 0 (guardar item), 1 (guardar conteúdo do container) e 2 (guardar pilha): posição, id (u16), stackpos (u8); só a ação 0 acrescenta a **quantidade em 1 byte (u8)**. Ação 3 (retirar): id (u16), quantidade (u32), stackpos (u8).
- Até 2026-12-02 `sendStashStow` mandava a quantidade da ação 0 em 4 bytes; o Canary lê 1, então os 3 bytes restantes eram lidos como outro pacote. Agora vai `min(count, 255)` em 1 byte.
- `0x29`: u16 quantidade de entradas, depois `{u16 id, u32 quantidade}`. Não há mais "free slots" em 1410+.
