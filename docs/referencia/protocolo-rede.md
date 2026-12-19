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
2. O caminho é sempre o login web: `doLogin` chama `EnterGame.tryHttpLogin` (desde 2026-12-17, Fase 1 da auditoria, achado N-1). O ramo `ProtocolLogin` (TCP) e o teste `clientVersion >= 1281 and G.port ~= 7171` saíram; a porta 7171 só preenche o campo. `init.lua` tem uma entrada só em `Servers_init` (o site local), então a tela abre com `setUniqueServer`.

> A caixa "HTTP login" só escolhe HTTP ou HTTPS quando o endereço não tem esquema. `http://` força HTTP; `https://` ou a porta 443 força HTTPS.

### Caminho HTTP

- `EnterGame.tryHttpLogin` separa host, path e porta da URL (porta na URL sobrescreve a do campo).
- `net/httplogin.cpp` faz POST JSON com as chaves do `client.exe` 15.40 (desde a Fase 3, parte 2, 2026-12-18): o Lua
  monta o objeto (`EnterGame.buildLoginFields`, 8º argumento de `LoginHttp:httpLogin`) e o C++ (`buildLoginBody`) junta
  `email`, `password` e `type:"login"`. Chaves: `stayloggedin` (de `G.stayLogged`), `clienttype` "Client",
  `clientversion` "15.40", `operatingsystem`, `assetversion` e, quando há, `token`, `emailcode`, `emailcoderequest`,
  `deviceverificationcode`, `trusteddevicetoken`, `loginconfirmationtoken`, `loginconfirmationcoderequest`,
  `loginconfirmationmethod` e `loginconfirmationcode` (`clienttype`, `operatingsystem` e `assetversion` levam
  `ASSUMED(15.40)`). A chave `authenticatorToken` saiu (não é oficial). O log esconde os campos com "code" no nome.
- Com `errorCode` ≠ 0, o JSON inteiro da resposta vai ao 4º argumento de `EnterGame.loginFailed`; `LoginDialogs.classifyError`
  escolhe a janela (Two-Factor por autenticador ou e-mail com Resend, Device Verification, Login Confirmation). O cliente
  guarda só o `trusteddevicetoken` (cifrado, por servidor e e-mail). Detalhes: `docs/funcionalidades/login-e-conta/analise.md`, seção 4.4.
- Campos lidos da resposta, além dos de sempre: `ismale` e `tutorial` (personagem); `location`, `restrictedstore`,
  `anticheatprotection` (mundo); `isreturner`, `returnernotification`, `showrewardnews`, `loginemail` e
  `charactertradepayments` (sessão, abrem Welcome back! e Character Auction Won); status `frozen`. `istournamentworld`
  não existe no `client.exe` 15.40 e não é lido.
- Resposta precisa ter `session` e `playdata.{worlds, characters}`.
- Mundo usa `externaladdressprotected` / `externalportprotected`.
- HTTPS **sem** reenvio em HTTP aberto (o fallback saiu em 2026-12-17, achado 01-4). O certificado e o nome do servidor são verificados com o `cacert.pem`, procurado no workDir, na pasta do executável, no diretório atual e nos dados empacotados (no Android é copiado para o writeDir); se faltar, o log avisa `cacert.pem not found, HTTPS login cannot verify the server`. O site local `http://127.0.0.1:8000/api/login` segue em HTTP.
- A tarefa assíncrona guarda o próprio objeto (`self`, não `this`), e o Lua o mantém em `G.loginHttp` até a resposta do pedido certo (id crescente, `G.lastRequestId + 1`). `errorCode` pode vir inteiro, float ou texto numérico; outro valor usa o código padrão, e qualquer exceção na tarefa vira `EnterGame.loginFailed(id, 'Invalid response received from server (expected JSON).', -1)` (achados 01-1, 01-2, 01-27).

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

Não existe mais: a tela de login deixou de usá-lo em 2026-12-17 e `modules/gamelib/protocollogin.lua` foi para o backup na Fase 5 da auditoria (01-16, 2026-12-18), com o leitor do `0x11` UpdateNeeded, que a 15.40 não tem.

### Entrada no mundo

`characterlist.lua` → `g_game.loginWorld(...)` → `ProtocolGame::login` → `sendLoginPacket` (`protocolgamesend.cpp`). Um módulo pode anexar dados ao pacote implementando `getLoginExtendedData`.

### Identificação do OTClient (desde a Fase 3 da auditoria, 2026-12-18)

- O `0x0A` leva o SO **oficial** (`Game::getOs`): 5 no Windows e no Linux, 6 no Mac (`ASSUMED(15.40)`: o valor 4 do
  Linux muda o bloco RSA, que este cliente não escreve). O cliente não se apresenta mais como OTClient pelo SO 10 a 12.
- Depois do `0x17` (login aceito), o cliente manda uma vez o **hello** `0x32` opcode 0 com o texto `"OTCR"`
  (`ProtocolGame::sendOtcrHello`; extensão do projeto, um servidor oficial o ignora).
- O Canary (`ProtocolGame::parseExtendedOpcode`) responde com o `0x43` (features OTCR) e o `0x32` opcode 0 vazio, que
  libera o envio de extended opcodes; marca `isOTCR` e reenvia o que só o OTCR recebe das criaturas já na tela
  (`resendOTCRVisibleData`: `0x8E` com asas/aura/efeito/shader, `0x36`, `0x34` e o `0x37`). Até o `0x43` chegar, os
  dois lados usam o formato oficial 15.40.
- As features que o `0x43` liga valem só para a sessão (`Game::setServerFeature`). `resetGameStates`, no fim do jogo
  e antes de cada login, devolve o valor de antes (`restoreServerFeatures`). Sem isso, o segundo login lia o mapa
  (`0x64`, que chega antes do hello) com a string de shader do `GameItemShader` e quebrava com "InputMessage eof
  reached" (achado no teste em jogo de 2026-12-18).
- No Lua do Canary, `player:getClient().otcr` diz se é o OTClient (`Player.isUsingOtClient`, `taskboard/settings.lua`).
- O `0x0F` (início do jogo) chega **antes** da liberação: um `sendExtendedOpcode` feito no `onGameStart` (por exemplo
  o idioma do `client_locales`) fica numa fila (até 32) e sai quando o `0x32` opcode 0 chega.
- Espectador de livestream: o hello só liga o OTCR se o transmissor também for OTCR, porque os pacotes dele são
  repassados crus.

### RSA

`g_game.chooseRsa(host)` em `modules/gamelib/game.lua`: chave CipSoft para `*.tibia.com` / `*.cipsoft.com`, chave OTServ para o resto.

## Versões

Versão única: `FIXED_CLIENT_VERSION` em `modules/gamelib/game.lua` (hoje **1540**), lida por `g_game.getFixedClientVersion()`; `supportedClients` tem só essa entrada. Regra, limpeza em andamento e troca de versão em `docs/referencia/versao-unica.md`. O C++ ainda guarda os ramos de versões antigas (limpeza por fases); `getClientProtocolVersion` (exceções 980–1002) é resto disso.

## Enquadramento do pacote (`net/protocol.cpp`)

Envio: padding (>= 1405) → XTEA → sequência ou checksum → tamanho. Recebimento faz o inverso, com descompressão zlib quando há sequência de pacotes.

## Recebimento

`ProtocolGame::parseMessage` (`protocolgameparse.cpp`):

1. Chama primeiro o Lua: `onOpcode(opcode, msg)`. Se um módulo registrou o opcode e o leitor dele não devolve `false`, **o parser C++ é ignorado** (acesso direto em `opcodeCallbacks[opcode]`, sem percorrer a tabela, desde a Fase 5 da auditoria).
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

Texto ou JSON sem tocar em C++. O servidor precisa enviar o extended opcode `0` para liberar o envio do cliente (o Canary o manda em resposta ao hello `"OTCR"`; o que for enviado antes fica numa fila). `0` e `2` (ping) são reservados.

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
| 224 | ordenar container, só reserva quando o servidor não responde ao 0x75 (`game_containers/sorting.lua`) | `creaturescripts/others/container_sort.lua` (nosso) |
| 225 | ~~Details do History da Store~~: **removido** na Fase 3, parte 2 (2026-12-18); o Details usa o 0xC9/0xCB oficiais | `store_history_details.lua` ficou como stub sem efeito |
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

**15.40 (formato oficial, o único que o cliente lê)**: o `0xE4` não tem o byte de modo (sempre "resgatar tudo") e os tipos são 1 item (`u16`, `string`, `u8`), 2 Prey Wildcards (`u8`), 3 XP Boost (`u16` minutos, `u16` percentual) e 4 Cosmetic Tokens (`u8`); o final é `u8 n {u32}` (ids dos bônus da área de descanso, sem texto) e `u16`. No `0xE2`, com a recompensa já pega, o servidor manda sempre o estado 1 e o `u16` dos tokens (mesmo 0). O pacote de resgate do cliente (`0xDA`: `u8`, `u8 n {u16, u8}`) já era igual. Canary: `data/modules/scripts/daily_reward/daily_reward.lua`; cliente: `game_rewardwall.lua` (`onDailyRewardPacket`, com `readRewardDay` para cada dia). O formato acima é o anterior à 15.40: o leitor C++ dele (`parseDailyReward`) saiu na Fase 5 da auditoria (10-4).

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
- **Leitura no cliente desde 2026-12-17** (Fase 1 da auditoria, 10-10): `open` (cabeçalho) e `hasTimer` lidos com `!= 0`, `needsConfirmation` (1º `bool` do dia) com `== 1`, como em `140676940`; a quantidade da recompensa é lida como s32.
- **Não decifrado**: o valor de cada estado do `u8` do dia; a ligação de `isCurrentDay`/`isElided` com os dois `bool`. **Não feito**: a montaria (NPC Desmond Cheers) e o aviso de teto de Prey Wildcards no cliente.

### Character Auction: `0x76` / `0x80` (conferido no `client.exe`, 2026-12-06)

Lidos e enviados em C++ (`parseCharacterTradeConfiguration`, `sendCharacterTradeConfigurationAction`). Layout,
eventos `g_game.onCharacterTrade*` e funções `g_game.*CharacterTrade*` em `docs/funcionalidades/character-auction/plano.md` (seções 3 e
fase 3). Teste offline: `tools\run_lua_tests.ps1 -Suite charactertrade`.

### Weekly Tasks (Task Board)

O quadro semanal termina com `u32` Soulseals da semana só para clientes a partir da 15.21 (Canary `usesWeeklySoulsealsTail`); o cliente lê esse campo só com `getClientVersion() >= 1521`. O horário do reset (`u32`, unix) vai ao Lua como `resetTimestamp`.

Os tipos 4 e 6 só vão para o OTClient (`client.otcr`, ver "Identificação do OTClient"). O saldo de Cosmetic Tokens usa o recurso 22 do pacote `0xEE` (`ResourceTypes.COSMETIC_TOKENS`, `u64`) antes da 15.40. **Desde 2026-12-05, para `>= 1540`**, o Canary manda o recurso `0x59` com 32 bits (id que o `client.exe` lê como `s32` e guarda no storage da Reward Wall; `ASSUMED(15.40)` que seja o de Cosmetic Tokens) e o C++ do cliente (`parseResourceBalance`) o guarda como `RESOURCE_COSMETIC_TOKENS`, então os módulos Lua não mudam. **Servidor e executável do cliente têm de ser trocados juntos**: um `otclient.exe` anterior leria o `0x59` como `u64` e desalinharia o pacote.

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

`parseCreatureData`: tipo 0 criatura completa; 11 mana em % (`Creature:setManaPercent`, evento `onManaPercentChange`); 12 mostrar ou esconder o status do membro (evento `onPartyShowStatusChange`); 13 vocação (evento `onCreatureVocationChange`); 14 ícones (u8 n × {u8 ícone, u8 categoria, u16 valor, bool}); 15 só a lista extra (u8 m × u8). Até 2026-11-28 os tipos 11 e 12 eram lidos como vocação. Desde a Fase 3 da auditoria (2026-12-18), cada ícone traz o bool e, na estrutura da criatura (0x61/0x6A e 0x8B tipo 0), vem depois a lista extra u8 m × u8 (`addCreatureIcon` com `withExtraList`); o bool e a lista são lidos e não usados (`ASSUMED(15.40)`). O Canary grava os dois.

## Team Finder (0x2C e 0x2D)

Tratado em Lua com `ProtocolGame.registerOpcode` (`modules/game_social/protocol.lua`), sem C++. 0x2C = próprio time (ações 0 pedir, 1 retirar, 2 status de um membro, 3 publicar); 0x2D = lista de times (0 pedir, 1 pedir para entrar, 2 sair). O servidor não responde ao retirar.

0x2D S→C (`0x2D_TEAMFINDERTEAMMEMBER.txt`, desde 2026-12-17): o 1º byte é um `bool` "lista excedida"; se for diferente de 0, o pacote acaba aí (o cliente mostra o aviso e mantém a lista da tela). Só com 0 vêm o `u16` e a lista. O Canary sempre manda 0.

Corrigido no Canary local em 2026-11-28 (`protocolgame.cpp`; original em `D:\OT SERVER\backup\social-team-finder-2026-11-28`; exige recompilar o servidor): `sendLeaderTeamFinder` escrevia a contagem por cima do primeiro membro, e `parseMemberFinderWindow` procurava o time de quem pedia em vez do líder. Desde a Fase 3 da auditoria (2026-12-18) o 0x2C vem sem o u8 a mais, dos dois lados: u8 reset e, sem reset, o time, u16 n e n membros {u32 id, string16 nome, u16 nível, u8 vocação, u8 estado}, com o líder primeiro (`ASSUMED(15.40)`); o Canary (`sendLeaderTeamFinder`) procura o líder antes de montar o pacote e grava o u16 no fim. No 0x2D o Canary (`sendTeamFinderList`) reserva o u16 e o grava no fim com o número de times enviados, pulando time sem líder.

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
- **0xD0 S→C**: 1º u16 = missão, 2º u16 = linha da quest, nos modos 0 e 1 (`FUN_1406af5a0`). O primeiro campo é `bool` testado com `!= 0` (lista completa); qualquer outro valor é entrada única (cliente corrigido em 2026-12-17, antes era `switch` em 0 e 1).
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

Os outros tipos do `0x83` (desde 2026-12-17, `0x83_GRAPHICALEFFECTS.txt`): tipo 1 = atraso `u8`, tipo 2 = atraso `u16` (antes lido como `u8`). Um id de efeito ou de míssil inválido só vai ao log; a leitura segue no próximo tipo (antes `return`/`continue` desalinhava a mensagem).

## Morte (0x28 servidor → cliente)

- `0x28` + tipo (u8); se o tipo é 0 (morte comum), + redução por luta injusta (u8, 100 = sem redução); por fim um `bool` (u8): Death Redemption disponível.
- O cliente passa os três valores a `g_game.onDeath(deathType, penalty, canUseDeathRedemption)`; a janela de `game_playerdeath` usa os textos oficiais
  `death_dialog_*` e, com o `bool` ligado, troca o parágrafo da Store por `death_dialog_store_button_subsequent_blessing`. No Canary, `Player::canUseDeathRedemption` decide (última morte, 24 h, fora do Retro Hardcore).

## Stash (0x28 cliente → servidor, 0x29 servidor → cliente)

Conferido em 2026-12-02 contra a função oficial `FUN_140687890` (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado\funcoes\140687890.c`) e contra o Canary (`parseStashWithdraw`):

- `0x28` + ação (u8). Ações 0 (guardar item), 1 (guardar conteúdo do container) e 2 (guardar pilha): posição, id (u16), stackpos (u8); só a ação 0 acrescenta a **quantidade em 1 byte (u8)**. Ação 3 (retirar): id (u16), quantidade (u32), stackpos (u8).
- Até 2026-12-02 `sendStashStow` mandava a quantidade da ação 0 em 4 bytes; o Canary lê 1, então os 3 bytes restantes eram lidos como outro pacote. Agora vai `min(count, 255)` em 1 byte.
- `0x29`: u16 quantidade de entradas, depois `{u16 id, u32 quantidade}`. Não há mais "free slots" em 1410+.

## Fase 1 da auditoria: layouts corrigidos no cliente (2026-12-17)

Corrigidos para o formato do `client.exe` 15.40 (`pacotes 1540`, `.txt` e decompilado), compilados e testados **offline** (suítes `fase1_leitura` e `fase1_envio`); **nada testado em jogo**. Ids e motivos em `docs/projeto/auditoria-2026-12-17/README.md`, seção 5. Onde o Canary local usa outro formato, o cliente não mudou ou mantém a leitura do Canary, e isso está anotado.

**Servidor → cliente**

| Pacote | Layout lido agora | Observação |
|---|---|---|
| `0x01`, `0x02`, `0xBC`, `0xC9` | só o opcode | antes caíam no `default` e descartavam o resto da mensagem; `0xBC` sem efeito (`ASSUMED(15.40)`) |
| `0x03` | uma criatura (`getCreature`, tipo `UnknownCreature`) | |
| `0x04` SESSIONDUMPSTART | u32, u16, 3 × double (u8 precisão + u32) | |
| `0x05` SESSIONDUMPMARKER | u8; se 0, bool | |
| `0xAE` EDITGUILDMESSAGE | string16 (desde a Fase 3, parte 2: → `g_game.onEditGuildMessage(text)`, abre a edição) | |
| `0xE3` CLOSEREWARDWALL | só o opcode → `g_game.onCloseRewardWall` | |
| `0xF7` MARKETLEAVE | só o opcode → `g_game.onMarketLeave` | |
| `0x83` | tipo 1: u8 atraso; tipo 2: u16 atraso | id inválido não interrompe a leitura |
| `0xFB` | sem os 2 bytes que o cliente lia no fim | |
| `0xF2` | só `bool` → `g_game.onStoreBalanceUpdating(updating)` | o `0xDF` seguinte grava os saldos 90/91/92 e chama `onParseStoreGetCoin(coins, transferíveis)` |
| `0xFC` produto | bundle = u16 n × {string16 nome, Visual}; Visual tipo 0 a 4 (`readStoreVisual`) | o Lua recebe `bundle` = lista `{name, type, icon | id | sex/maleOutfitId/femaleOutfitId, head/body/legs/feet}` |
| `0xFC` Home | bundle igual ao do produto; banner = string16 imagem, u8 tipo; 1 e 3: u8 valor; 2: string16 + string16; 4: u32 oferta; 5: string16; e 2 u8 no fim | o resto da oferta da Home segue o layout do Canary (o oficial usa o dos produtos; Fase 3). Sentido dos tipos 1, 2, 3 e 5 `ASSUMED(15.40)` |
| `0xEE` | recursos 0x3C, 0x50, 0x58 e 0x5A em 4 bytes | 0x5A é lido e descartado (o id 0x5A guarda os Tibia Coins do `0xDF`; `ASSUMED(15.40)`) |
| `0xC8` | visual(1,1,0) (looktype 0 sem `lookTypeEx`), u16 montaria, 4 cores, [wings/auras só com a feature], u16 familiar, listas; modo: 0 montaria aleatória; 3 u32; 4/5 u16 n × {u16, u16}; 5 também posição (`ASSUMED(15.40)`), u16 item, u8 stackpos, bool, bool, u8 direção → `g_game.onOutfitWindowMode` | o ramo do formato do Canary saiu na Fase 3 (ver a seção da Fase 3): o Canary manda o oficial e o bloco OTCR só depois do fim |
| `0x7B` | contador u16 | |
| `0xA0` | não zera mais a capacidade total | os 3 u16 do fim passaram a ser lidos na Fase 3 |
| `0x76` (item) | u8 n × {string16, item, u8 n × u16, u8 n × {string16, string16}} | só a primeira entrada vai ao `processItemDetail` |
| `0x2B` | sem o intervalo mínimo de 1 s | |
| `0x87` | fusão: u8 n × {u16 id, u8 tier só se o item é classificado, u16 count} | o fim oficial é u8; o cliente segue lendo u16 de dust como o Canary (adiado na Fase 3: o u8 +0x58 tem significado desconhecido, auditoria 09-19) |
| `0x8A` | tier dos itens e do bônus 4 a 8 só com item classificado | |
| `0xEB` | u8 tipo, bool (scrolls vazios); tipo 1: item, tier se classificado, slots, lista; tipo 2: bool, bool; depois, para todo tipo: u16 n imbuements e u32 n {u16, u16} | o tipo 0 chama `onOpenImbuementWindow(emptyScrolls, imbuements, itens)` |
| `0x5B` | subtipo desconhecido: aviso e pula o resto, sem exceção | |
| `0xD0` | `bool != 0` = lista completa | |
| `0xED` | código 0x5A: + u8; código 0x50: + u32; o extra vai como 3º argumento de `onServerError` | significado `ASSUMED(15.40)` |
| `0x1A` | `canReportBugs = (byte == 0)` | |
| `0xF5` | contador de 4 bytes soma `(b1 & 0x3F) << 24` | `readPackedCount1500` |
| `0xAA` | posição nos modos 1, 2, 3, 9, 10, 0x24, 0x25, 0x34, 0x35; u16 canal em 7, 8, 0x0E; nada nos outros | decide pelo byte bruto |
| `0xB4` | modo inválido: lê a string, avisa e não mostra | só a tabela de modos da 15.40 |
| `0xF9` | o tipo, o item e o tier vão a `onMarketBrowse(intOffers, nameOffers, requestType, itemId, itemTier)` | as ofertas do tipo 3 recebem o tier da busca |
| `0xDA` | tipo 5: u16, u16, u16 n × {u16, u32, bool; se bool: string16, string16, u8}; tipo 6: o u32 é lido mesmo com item desconhecido; tipo 8: n × {string16, u8}; tipo 10: bool e, só se ≠ 0, bool, bool, string16 e lista; tipo 11: u8 id em cada título | os tipos 5 e 11 são leitores de reserva (o Lua lê primeiro) |
| `0xC3` | u32, u8 ação, u8 resultado e o bool só com ação 1 e resultado 0 | leitor C++ de reserva |
| `0x5E` | u8 id, u8 tipo; tipo 0: u32, u32, bool `canDecay` → `onPassiveData(current, max, canDecay, abilityId)`; tipo 1: u8, u8 → `onPassiveDataExtra(abilityId, a, b)` | tipo 1 `ASSUMED(15.40)` |
| `0x5A` | ver a seção do calendário | |
| `0x2D` | ver Team Finder | |

**Cliente → servidor**

| Pacote | Layout enviado agora | Observação |
|---|---|---|
| `0x2B` PARTYHUNTANALYSER | u8 ação; ação 1: + u8 tipo de preço (0 Market, 1 Leader, `ASSUMED(15.40)`); ação 2: u16 n + n × {u16 item, u64 preço} | antes a lista só saía com ação 3. O Canary lê a lista e, desde a Fase 3, o u8 da ação 1 (`Party::setAnalyzerPriceType`) |
| `0xEF` Gift (Store) | string16 nome, u32 coins | antes u16 |
| `0xC0` OPENEXALTATIONHISTORY | u16 0 (campo +0x18, `ASSUMED(15.40)`), u8 página (+0x1c) | |
| `0xBF` EXALTATIONACTION | os bools de core só na fusão sem Convergence | a ordem dos campos na Convergence e na transferência continua a do Canary (u8, u16, u8, u16); o oficial grava bool, u8 tier, u16 item (Fase 3) |
| `0xED` REQUESTRESOURCEBALANCE | + u8 tipo: 0x0A no Prey, 0x46 na Forge portátil | valores `ASSUMED(15.40)`; o Canary manda todos os saldos para qualquer valor fora de 0x56/0x57 |
| `0xD2` | + u8 0 (janela do próprio personagem, `ASSUMED(15.40)`) | o Canary ignora o byte |
| `0x5F` ação 11 | u16 índice (antes u8 + u8) | mesmos bytes para índices até 255 |
| `0xF3` | u8 n (sempre, mesmo 0) + n × {u16 item, u8 data = subType} | data `ASSUMED(15.40)`; sem chamador |
| `0x8F` QUICKLOOT | variante 2: só o u8; variantes 0 e 1: posição, u16 item, u8 stackpos | o oficial grava a posição (`140686d00.c`, objeto `TWorldMapCoordinate`; o `.txt` não a transcreve), como o Canary lê: conferido na Fase 3 |
| `0xAB`, `0xAC` | + u16 0 depois do nome (`ASSUMED(15.40)`) | |
| `0xCA` (Exiva Options) | o Apply manda só os nomes acrescentados e removidos em relação à última lista recebida | forma do diff `ASSUMED(15.40)` |
| `0x90` ações do Quick Loot | coluna Loot = ação 2, coluna Obtain = ação 6 | sentido `ASSUMED(15.40)` (Canary `parseLootContainer`) |

Saíram `g_game.refreshContainer` e `g_game.debugReport`: usavam 0xCA e 0xE8, que na 15.40 são Exiva e pedido de descrição da Store.

## Fase 2 da auditoria: pacotes novos e campos que passaram ao Lua (2026-12-18)

Compilados e testados **offline** (suítes `fase2_protocolo`, `fase2_outfit_dialogos`, `fase2_progresso`, `fase2_social_combate` e `fase2_interface`); **nada testado em jogo**. Ids e motivos em `docs/projeto/auditoria-2026-12-17/README.md`, seção 5 ("Resultado da Fase 2"). Fontes: os `.txt` de `pacotes 1540` citados na tabela.

**Servidor → cliente**

| Pacote | Layout lido agora | Observação |
|---|---|---|
| `0xB0` OUTFITMEMORIAL (`servidor_para_cliente\jogador\0xB0_OUTFITMEMORIAL.txt`) | 3 × u32 (preços do Golden Outfit); 3 × {u16 n, n × string16} (donos); 6 × u16 (preços do Royal Costume, Silver e Gold Tokens); 3 × {u16 n, n × string16} → `g_game.onOutfitMemorial(goldenPrices, goldenOwners, tokenPrices, tokenOwners)` | antes caía no `default`. Janela no módulo `game_outfitmemorial`; ordem base/um addon/completo dentro de cada grupo `ASSUMED(15.40)`. O Canary local não manda o 0xB0 |
| `0xAF` XPCHANGED (`outros\0xAF_XPCHANGED.txt`) | s64 bruto, s64 final → `g_game.onUpdateExperience(raw, final)` | Raw XP Gain e XP Gain dos analisadores. O Canary manda os dois na mesma ordem (perda: 0, -exp) |
| `0x7A` NPCOFFER (`comercio_npc_players\0x7A_NPCOFFER.txt`) | bytes iguais; a moeda (u16) e o nome (string16) agora vão ao Lua: `onOpenNpcTrade(items, currency, currencyName)` | o Canary manda o nome vazio; o Lua usa Gold Coin ou o nome do item |
| `0x5F` SKILLWHEEL (`skill_wheel_proficiencia\0x5F_SKILLWHEEL.txt`) | bytes iguais; `onDestinyWheelVessels` ganhou os argumentos 13 a 15: pontos por scroll (lista de pares `{itemId, pontos}`), quest do Monk (bool) e pontos do Hunting Task Shop (u16) | desde a Fase 3 o Canary põe no u16 só os pontos comprados com Hunting Task Points |
| item pódio (`getItem`: mapa, containers, inventário) | bytes iguais; o visual do pódio (outfit ou item mostrado, montaria com 4 cores, direção, visível) não é mais descartado: vira a criatura desenhada sobre o pódio no mapa | bindings `Item:getPodiumOutfit`, `getPodiumDirection`, `isPodiumVisible`, `hasPodiumVisual`, `Thing:isPodium` |
| `0xED` SHOWRESULTDIALOG (`outros\0xED_SHOWRESULTDIALOG.txt`) | igual à Fase 1 | a mensagem sem dono abre a caixa "Message" do módulo `game_resultdialog` |
| `0xC2` CONFIGURECREATUREPODIUM | sem leitor na Fase 2 | leitor feito na Fase 3 (ver a seção seguinte) |

**Cliente → servidor**

| Pacote | Layout enviado | Observação |
|---|---|---|
| `0xEE` GREET (`cliente_para_servidor\comercio_npc_players\0xEE_GREET.txt`) | u32 id da criatura | `g_game.npcGreet(creature)`; o menu Talk e o clique em NPC usam o GREET no lugar de "hi" pelo `0x96`. O Canary lê em `parseGreet` |
| `0x86` CONFIGURE_SHOW_OFF_SOCKET (`outros\0x86_CONFIGURE_SHOW_OFF_SOCKET.txt`) | posição (`ASSUMED(15.40)`: o `.txt` não a transcreve), u16 item, u8 stackpos | `g_game.configureShowOffSocket(item)`; o Canary responde 0xC8 modo 5 no Podium of Renown e 0xC2 nos outros pódios |
| `0xD3` SETOUTFIT tipo 2 (`jogador\0xD3_SETOUTFIT.txt`) | u8 2, u16 looktype, 4 cores, u8 addons, posição (`ASSUMED(15.40)`), u16 item, u8 stackpos, u16 montaria, 4 cores da montaria, u8 direção (0 a 3), u8 visível; sem o bloco OTCR | `g_game.changePodiumOutfit(outfit, pos, itemId, stackpos, direção, visível)`; outfit desligado vai com looktype e addons 0 (cores mantidas); a ordem bate com o Canary (`protocolgame.cpp`, tipo 2). O tipo 0 não mudou; o tipo 1 (hireling) entrou na Fase 3 |
| `0xFF` GATHER_ALL (`outros\0xFF_GATHER_ALL.txt`) | posição (`ASSUMED(15.40)`), u16 item, u8 stackpos | `g_game.rewardChestCollect(item)`, opção "Collect all" da Reward Chest (19250, `ASSUMED(15.40)`) |
| `0x60` TRACKIMBUEMENTS | bool false ao fechar o Imbuement Tracker pelo X | antes só o botão mandava |
| `0xF5` tipo 3 (Market) | o "Show in Market" do Stash e da Task Board manda o pedido e espera o 0xF6 | antes abriam o Market localmente com `onMarketEnter({},0,0,0)` |

Constantes novas em `protocolcodes.h` e `modules/gamelib/protocol.lua`: `ClientConfigureShowOffSocket` = 0x86, `ClientGreet` = 0xEE, `ClientGatherAll` = 0xFF; o `case` 0xB0 (`GameServerOutfitMemorial`) entrou no `switch`. Sinal novo para testes e mods: `g_map.onAddAnimatedText(text, pos)` a cada número de dano (com `AnimatedText:isVisible` e `getProgress`).

## Fase 3 da auditoria, parte 1: os dois lados no formato oficial (2026-12-18)

Cliente e Canary local mudaram juntos, para o formato do `client.exe` 15.40 (`pacotes 1540`, `.txt` e decompilado). O Canary também aceita o cliente oficial, então ele passou a mandar e ler o **formato oficial**; as extensões do OTClient (feature 118, `GameWingsAurasEffectsShader`) só ficaram onde não mudam o layout oficial. Cliente compilado e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_opcoes`); Canary **compilado**, sem subir; **nada testado em jogo**. Ids e motivos em `docs/projeto/auditoria-2026-12-17/README.md`, seção 5 ("Resultado da Fase 3 (parte 1: protocolo)"); arquivos do Canary em `docs/projeto/historico-canary.md`. As notas de "formato do Canary diferente" das seções das Fases 1 e 2 sobre estes pacotes deixaram de valer.

**Servidor → cliente**

| Pacote | Layout (cliente e Canary) | Observação |
|---|---|---|
| `0xC2` CONFIGURECREATUREPODIUM (`mapa_criaturas\0xC2_CONFIGURECREATUREPODIUM.txt`, `140663a60`) | visual da criatura no pódio; u16 (+0x38); bool boss; u16 n × {u16 raça; com boss: string16 nome, visual}; posição; u16 item; u8 stackpos; bool pódio visível; bool criatura visível; u8 direção → `g_game.onConfigureCreaturePodium(outfit, chosenRace, isBoss, entries, pos, itemId, stackpos, podiumVisible, creatureVisible, direction)` | visual lido como visual(1,1,1) (u16 item quando o looktype é 0), `ASSUMED(15.40)`; o u16 +0x38 como raça escolhida (`currentRaceID` do QML), `ASSUMED(15.40)` (o Canary manda 0). O Canary (`sendPodiumDetails`) conta só as raças que grava. Janela no módulo `game_creaturepodium` |
| `0xC8` OUTFIT (`jogador\0xC8_OUTFIT.txt`, `1406577c0`/`140663560`) | visual(1,1,0): u16 looktype e, se ≠ 0, 4 cores e addons (sem `lookTypeEx`); u16 montaria e 4 cores **sempre**; u16 familiar; listas de outfits, montarias e familiares; u8 modo; bool montado; modo 0: bool montaria aleatória; 3: u32; 4 e 5: u16 n × {u16, u16}; 5: posição, u16 item, u8 stackpos, bool, bool, u8 direção. Com a feature 118, **depois** do fim oficial e em todos os modos: u16 wing, u16 aura, u16 effect, string16 shader e as listas de wings, auras, effects e shaders (u8 n × {u16, string16}) | o caminho de dois formatos da Fase 1 saiu do cliente. Canary: `sendOutfitWindow` (modo 0), `sendPodiumWindow` (modo 5, montaria e cores mesmo com `LookMount` 0) e `hireling.lua` (modo 3, u32 = id do hireling, `ASSUMED(15.40)`) |
| criatura (0x61/0x6A, 0x8B tipo 0) e `0x8B` tipos 14 e 15 | ícones u8 n × {u8, u8, u16, bool}; na criatura, depois, u8 m × u8; tipo 14 sem a lista extra; tipo 15 só a lista extra | ver "Dados de criaturas da party" |
| `0xA3` UPDATETARGET (`outros\0xA3_UPDATETARGET.txt`) | u32 sequência, u32 | o 2º u32 é lido e descartado (`ASSUMED(15.40)`); o Canary grava 0 no perfil 15.40 (a sonda de GM `update-target` também) |
| `0xA0` PLAYERSTATS | … u32 mana shield total e, no fim, 3 × u16 | significado `ASSUMED(15.40)`; o Canary os grava no perfil 15.40 |
| `0xCC` IMPACTTRACKING tipo 1 (`outros\0xCC_IMPACTTRACKING.txt`) | u32 valor, u32, u8 elemento | o u32 do meio vai como 5º argumento de `onImpactTracker` (`ASSUMED(15.40)`); o Canary grava 0 |
| `0x2C` TEAMFINDERLEADER | ver Team Finder | sem o u8 a mais |
| `0xD6` BESTIARYOVERVIEW (`1406650d0`) | por criatura: u16 raça, bool, u8 progresso; com progresso: u8 ocorrência, u8; u16 Animus Mastery | o bool e o 2º u8 vão como `flag` e `extra` (`ASSUMED(15.40)`) |
| `0xD7` BESTIARYMONSTERDATA (`1406652e0`) | u16 raça, string16 classe, u8 nível, u16, u16, u32 kills, 3 × u16, **bool**; nível ≥ 1: u8 dificuldade, u8 ocorrência, u8 n loot × {u16 item, u8, u8; item ≠ 0: string16, u8}; nível ≥ 2: u16 charm, u8, u8, u32 vida, u32 XP, u16 velocidade, u16 armadura, double mitigação; nível ≥ 3: u8 n × {u8 elemento, **s16**}, **u16 n × string16** locais | o C++ passa `locations` e `location` (unida); no Canary o loot ficou limitado a 255 |
| `0xD8` BESTIARYCHARMSDATA | … lista final u16 n × {u16 raça, bool, bool; se o 2º bool: u8} | antes u32 por entrada; o cliente guarda `finishedMonsterEntries` e mantém `finishedMonsters` |
| `0xDA` tipo 1 (General Stats, `140665ab0`) | perícias por u8 n × {u8 id, u16 nível, u16 base, u16 loyalty, u16 %} (id 1 = nível de magia); u8 n × {u8 elemento, s16 nível de magia especializado}; 3 × u16 no fim | os 3 u16 vão como 4º argumento de `onParseCyclopediaCharacterGeneralStats` (`ASSUMED(15.40)`); no Canary o especializado passou a `int16` |
| `0xB1` HIGHSCORES | u8 status (≠ 0: `onProcessHighscoresNoData` e fim); u8 n × string16 mundos, string16 mundo escolhido; u8 n × u8 tipos de mundo; s8; u8 n × {s32 vocação, string16}, s32 escolhida; u8 n × {u8, string16} categorias, u8 escolhida; u16 página, u16 total; u8 n × {u32 posição, string16 nome, string16 título, u8 vocação, string16 mundo, u16 nível, bool jogador, u64 pontos}; s8; bool coluna Loyalty Title; u8; u32 atualização | s8 após os tipos = BattlEye escolhido e lista de tipos = tipos marcados, `ASSUMED(15.40)`; o Canary manda a lista de tipos vazia, e a tela mostra sempre os 5 |
| `0xF8` MARKETDETAIL | sem mudança de layout | no ramo 15.40 do Canary o total de venda não é mais cortado em `UINT32_MAX` |

**Cliente → servidor**

| Pacote | Layout enviado | Observação |
|---|---|---|
| `0x9F` SETCREATUREPODIUMCONFIGURATION (`mapa_criaturas\0x9F_SETCREATUREPODIUMCONFIGURATION.txt`, `1406856c0`) | u32 raça, posição, u16 item, u8 stackpos, u8 direção, bool pódio visível, bool criatura visível | `g_game.setCreaturePodium(raceId, pos, itemId, stackpos, direction, podiumVisible, creatureVisible)`; posição `ASSUMED(15.40)` (o Canary a lê) |
| `0xD3` SETOUTFIT tipo 1 (`jogador\0xD3_SETOUTFIT.txt`, `140685340`) | u8 1, u16 looktype, 4 cores, u8 addons, u32 | `g_game.changeHirelingOutfit(outfit, hirelingId)`; u32 = id do hireling do 0xC8 modo 3, `ASSUMED(15.40)`. No Canary, `parseSetOutfit` só passa a 0xD3 ao módulo Lua do hireling quando o tipo é 1 |
| `0x2E` SETCLIENTOPTIONS (`outros\0x2E_SETCLIENTOPTIONS.txt`, `140688e60`) | u8 id da opção, bool | `g_game.sendClientOption(id, valor)`; id 0 = "Allow All to Inspect Me", `ASSUMED(15.40)`; o Canary lê e descarta |
| `0xCE` INSPECTPLAYER (`cyclopedia\0xCE_INSPECTPLAYER.txt`) | u8 aba; u32 só nas abas 1 a 5 | constante renomeada para `ClientInspectPlayer` |
| `0xE4` MONSTERBONUSEFFECTACTION (`140685c20`) | u8 ação; ação ≠ 3: u8 charm; ação 1: u16 raça | `g_game.BuyCharmRune(action, charmId, raceId)`; "Reset all" = (3, 0, 0). O Canary lê do mesmo jeito |
| `0xB1` REQUESTHIGHSCORE (`140687dc0`) | u8 ação, u8 categoria, u32 vocação, string16 mundo, u8 tipo de mundo, **u8 0**, u8 BattlEye, [ação 0: u16 página], u8 linhas | o 3º u8 é `ASSUMED(15.40)`; o u8 de tipo de mundo virou máscara de bits dos tipos marcados (`ASSUMED(15.40)`); o Canary lê os dois e os descarta |
| `0xE6` BUGREPORT (`1406865a0`) | u8 categoria, string16 texto; 0 Map: posição; 1 Typo: string16, string16 | gravado pelo `game_bugreport` em Lua (saíram o `sendBugReport` em C++ e `g_game.reportBug`); as strings do Typo vão vazias, `ASSUMED(15.40)`; limite de 1024 caracteres. O Canary (`parseBugReport`) lê as duas strings |
| `0x2B` ação 1 | sem mudança no cliente | o Canary lê o u8 (0 Market, 1 Leader, `ASSUMED(15.40)`) |
| `0x90` ação 3, `0x8F` variantes 0 e 1 | sem mudança | conferido no decompilado (`140687160.c`, `140686d00.c`): o 0x90 ação 3 pula a categoria e o 0x8F grava a posição, como o cliente e o Canary já faziam |

Constantes em `protocolcodes.h`: `GameServerConfigureCreaturePodium` = 194 (0xC2), `ClientSetClientOptions` = 0x2E, `ClientExivaRestrictions` = 202 (0xCA, antes `ClientRefreshContainer`), `ClientInspectPlayer` = 206 (0xCE, antes `ClientInspectionCharacter`). `modules/gamelib/protocol.lua` passou aos nomes novos na parte 2 (07-10). Adiados: 0x86/0x87 da Forge (o u8 +0x58 do fim tem significado desconhecido; o Canary manda ali dados que a janela usa) e o 0xD1.

## Fase 3 da auditoria, parte 2: sistemas (2026-12-18)

Cliente, Canary local, banco (migrações 66 e 67, não rodadas) e site mudaram juntos, para o formato do `client.exe` 15.40 (`pacotes 1540`, `.txt`, decompilado e tabelas de enum protobuf). O Canary manda e lê o **formato oficial**. Cliente compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login`, `fase3b_eventos`); Canary **compilado**, sem subir; **nada testado em jogo**. Ids e motivos em `docs/projeto/auditoria-2026-12-17/README.md`, seção 5 ("Resultado da Fase 3 (parte 2: sistemas)"); arquivos do Canary e do site em `docs/projeto/historico-canary.md`. Identificação do OTClient (SO oficial e hello "OTCR"): seção "Identificação do OTClient", no começo deste guia.

**Servidor → cliente**

| Pacote | Layout (cliente e Canary) | Observação |
|---|---|---|
| `0xE1` REQUESTPURCHASEDATA (`store\0xE1_REQUESTPURCHASEDATA.txt`, `14066f4e0`) | u32 oferta, bool, u8 tipo; tipo 2: bool express, u8 n × {string16 mundo, bool premium, bool travado, u8 PvP}, 5 bools de condição; tipo 4: u8 n × {string16 nome, string16 mundo, string16 vocação, u16 nível}; tipo 6: string16 | → `g_game.onRequestPurchaseData(offerId, flag, type, dados)` (tabela por tipo). Tipo 2 abre Character World Transfer, 4 Main Character Change, 6 o texto com Buy Now. `ASSUMED(15.40)`: o bool depois do id, a ordem das condições (guild leader, casa, red skull, black skull, leilões de coins) e dos tipos de PvP. Canary: `sendRequestPurchaseData` (`gamestore/senders.lua`) |
| `0xCB` TRANSACTIONDETAILS (`store\0xCB_TRANSACTIONDETAILS.txt`) | u32 id, u8 forma; 0: u32 data, string16 descrição, string16 personagem, s32 coins, u64 preço unitário, s64 ouro; 1: string16 personagem, u32 total, u32 vendidas, u32 no Market, u64 preço unitário, u64 ouro recebido, u16 n × {u32 data, string16 descrição, u8 moeda, s64 saldo} | lido em Lua (`purchasedata.lua`; s32, u64 e s64 com dois u32); 0xCB de outro id é ignorado; um 0xE0 com a janela em espera a fecha. Moeda 1 = Tibia Coins, `ASSUMED(15.40)`. O Canary manda só a forma 0 (`sendTransactionDetails`) |
| `0xDB` HIRELING_NAMECHANGE (`store\0xDB_HIRELING_NAMECHANGE.txt`) | u32, u32 | oferta e hireling, `ASSUMED(15.40)`; abre "Hireling Name Change" |
| `0x74` FRIENDSYSTEMDATA (`amigos_vip\0x74_FRIENDSYSTEMDATA.txt`, `140670500`) | u8 tipo (0 ERROR, 1 FRIENDINVITE_NOTICE, 2 FRIENDLIST, 3 INVITELIST, 4 BLACKLIST, 5 ACCOUNTSEARCH, 6 BADGELIST, 7 FRIENDSHIP_NOTICE, 8 SETTINGS); 0: u8 erro (0 NO_MAINCHARACTER, 1 OTHER, 2 ACCOUNT_SEARCH_NO_RESULTS), string16 só no 1; 2: u16 n × {u32 conta, u32 personagem, string16 nome, string16 título, string16 vocação, string16 mundo, u16 nível, visual, u8 grupo, u32}; 3: u16 n × {bool, u32 conta, string16 principal, string16 título, string16 convidado por, u32 data}; 4: u16 n × {u32 conta, string16 principal, u32 data}; 5: u32 conta, bool, bool, bool mostra conta; se mostra: bool online, u32 último login, bool premium, string16 título de lealdade, u8 n × {u32 badge, string16}; depois u8 n × {u32 personagem, string16 nome, bool principal, string16 título, string16 vocação, string16 mundo, u16 nível, bool online, visual}; 6: u8 n × {u32 badge, string16 nome, string16 descrição, bool desbloqueado, bool exibido}; 8: u8 n × {u8 grupo, bool character info, bool account info, bool inspect} | lido em Lua (`game_social/protocol.lua`, `readFriendSystemData`). Visual: u16 looktype; ≠ 0: 4 cores e u8 addons; 0: u16 item (addons e item `ASSUMED(15.40)`: o `.txt` dá visual(1, ?, ?)). `ASSUMED(15.40)`: o u32 final da entrada (início da amizade), o bool do convite (1 = recebido), os nomes dos bools do tipo 5. Grupos: 0 NOFRIEND, 1 CONTACT, 2 FRIEND, 3 CLOSEFRIEND. Canary: `data/libs/systems/friends.lua` |
| `0xAE` EDITGUILDMESSAGE (`140662060`) | string16 | → `g_game.onEditGuildMessage(text)`; o Canary manda em resposta ao 0x9B (`sendEditGuildMessage`, texto = motd) |
| `0xDD` CYCLOPEDIAMAPDATA (`cyclopedia\0xDD_CYCLOPEDIAMAPDATA.txt`, `1406693f0`) | u8 subtipo; 0: posição, u8 ícone, string16 (marca do minimapa); 1: u16 n × {u16 área, u8, u8 %}, u16 n × u16 subáreas completas, u16 n × u16 subáreas sem descoberta; 2: posição, u8; 3 e 4: u16 área ou subárea, u8 raids iminentes; 5: u16 subárea, bool completa, u8 total de pontos, u8 n × {posição, u8}; 6: posição, u8 n × u16 subáreas; 7: u8 n × {u16 subárea, u8 n × {u16 raça, bool, u8 ocorrência}}; 8: u16 raça, bool; 9: u64 meta, u8 n × {u16 área, bool, u64 doado}; 10: u16 área atual; 11: u16 subárea em descoberta | o `.txt` não mostra a posição dos subtipos 0, 2, 5 e 6 nem o subtipo 10: vieram do decompilado. Subtipos 1 a 11 lidos em Lua (`tab/map/map.lua`, `Cyclopedia.readMapData`); o 0 e um subtipo desconhecido voltam ao C++ (`parseAutomapFlag`, que ainda lê um byte a mais com `GameMinimapRemove`). O sentido de cada campo é `ASSUMED(15.40)`. Canary: `data/libs/systems/cyclopedia_map.lua`, só para cliente ≥ 1200 |
| `0x75` GAMEEVENT (`1406717b0`) | u8 tipo; 1: u8; 2 e 3: string16; 4: u16; 5: u8 skill + u16; 6 e 7: u16 + u8; 8: string16 + u8; 9: u16 + string16 + u8 (0 a 3); 10: u16 + string16; 11 e 12: u16; 13: s32; 14: u16 + s32; 15 e 16: u16 | o leitor do cliente já batia (13 e 14 passaram a s32 nos comentários). O u8 do tipo 5 é o id do fio oficial (1 magic, 2 sword, 3 club, 4 axe, 5 fist, 6 distance, 7 shielding, 8 fishing): o Canary gravava o `CipbiaSkills_t` (sword 8, fishing 13…) e agora converte. Kinds do tipo 9: 0 outfit, 1 addon 1, 2 addon 2, 3 montaria (`ASSUMED(15.40)`); u16 do tipo 11 como raça (`ASSUMED(15.40)`). Canary: `ProtocolGame::sendGameEvent` (tipos 3 e 7 a 16) e `player:sendGameEvent(type, ...)` |

**Cliente → servidor**

| Pacote | Layout enviado | Observação |
|---|---|---|
| `0x0A` LOGIN | SO oficial: 5 Windows e Linux, 6 Mac | `ASSUMED(15.40)`; o 4 do Linux muda o bloco RSA. Enum do C++ e `OsTypes` do Lua passaram a 0/4/5/6; `OsTypes.None = 0` (antes `setCustomOs(-1)` ia como 65535) |
| `0x32` extended opcode 0 | string16 "OTCR", uma vez depois do `0x17` | hello do projeto (`sendOtcrHello`); o Canary responde `0x43` + `0x32` opcode 0 e marca `client.otcr` |
| `0xC9` GETTRANSACTIONDETAILS | u32 id | Details do histórico; o Canary (`parseGetTransactionDetails`, recvbyte 201) consulta `store_history` e `store_history_market` |
| `0xE8` GETOFFERDESCRIPTION | u32 oferta | uma vez por oferta sem descrição e por sessão; antes o 0xE8 era o "debug report" antigo. No Canary o módulo `gamestore` responde com 0xEA |
| `0xE9` STOREEVENT (`140686700`) | u8 evento; 0: u32 oferta **só no diálogo tipo 2**; 1: string16 (mundo ou personagem); 2: u8; 3: u32 **só no diálogo tipo 6** | o que segue o evento depende do tipo do diálogo aberto (`*(diálogo+0x28)`); `sendStoreEvent(event, value, dialogType)`. Significado dos eventos e a escolha do personagem no tipo 4 (evento 1 com nome, como aqui, ou evento 2 com u8) `ASSUMED(15.40)`. O Canary (`parseStoreEvent`) decide pelo diálogo pendente e só cobra na resposta |
| `0xEC` SETHIRELINGNAME | string16 nome, u32, u32 | os dois u32 do 0xDB; o Canary (`parseSetHirelingName`, recvbyte 236) confere e só então cobra |
| `0x81` FRIENDSYSTEMACTION (`140685d20`) | u8 ação (0 LOADFRIENDLIST … 16 CHANGESETTING); 3, 5, 6, 7, 8, 9: u32 conta; 4 e 10: u32 conta + u8 grupo; 11: string16 nome; 13: u32 badge + bool; 14: u8 título; 16: u8 grupo + 3 bools | `sendFriendAction` (`game_social/protocol.lua`). Canary: módulo recvbyte 129 (`friends/friends.lua`), registrado no `modules.xml` |
| `0x9B` GUILDMESSAGE | só o opcode | "Edit guild message" na aba da guild; o Canary responde 0xAE (líder ou vice-líder, `ASSUMED(15.40)`) |
| `0x9C` EDITGUILDMESSAGE | string16 (até 255) | o Canary grava `guilds.motd` e reenvia o motd ao canal |
| `0xDB` CYCLOPEDIAMAPACTION (`140687a10`) | u8 ação; 0: u16 subárea (Start Discovering); 1: u16 área + u32 ouro (doação); 2: u16 subárea (Reset Points of Interest) | nomes das ações 0 e 2 `ASSUMED(15.40)`. Canary: módulo recvbyte 219 (`cyclopedia_map/cyclopedia_map.lua`), registrado no `modules.xml`; a doação não tem efeito |
| `0x8F` QUICKLOOT | sem mudança de layout | o quick loot pelo mouse manda a variante 1 com "Quick Loot Nearby Corpses" ligado e 0 com ele desligado; o atalho continua com a variante 2 (só o u8, `ASSUMED(15.40)`). No Canary a variante 1, depois de andar até o alvo, saqueia o campo do jogador e os 8 vizinhos (`playerLootNearby`, limite por campo) |
| `0x96` TALK | sem mudança | u8 de mira e posição das opções 1 e 2 com `ASSUMED(15.40)` nos dois lados: o escritor oficial não está no decompilado (só o montador protobuf `FUN_14071e170`) |

Constantes novas em `protocolcodes.h` e `modules/gamelib/protocol.lua`: `ClientGetOfferDescription` = 232 (0xE8, antes `ClientDebugReport`), `ClientStoreEvent` = 233 (0xE9); no Lua também `ClientExivaRestrictions` (0xCA) e `ClientInspectPlayer` (0xCE). As notas "formato do Canary diferente" que valiam para o 0xE1 e para o Details por extended opcode deixaram de valer.
