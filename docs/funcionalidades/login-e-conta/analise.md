---
tipo: analise
status: em-andamento
area: login
versao: "15.40"
---

# Login, conta e personagens: análise e plano

Feito em 2026-12-07. A análise não mudou código; as etapas C1–C4 do cliente foram feitas depois, no mesmo dia (ver
seção 5). Nada foi testado em jogo: só offline, com o serviço simulado (suíte `tests/lua/charlist`, 40 de 40 em 2026-12-12). Roteiro
em jogo: [roteiro-teste.md](roteiro-teste.md). Cobre as janelas que vêm antes do jogo: login, Start Your Journey (criar conta + personagem), seleção de
mundo, Select Character, Create a new Character, esperas, erros e dois fatores.

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` (arquivo de tradução do Qt) | 15.40 | Todos os textos oficiais por chave (seção 7). Lido com um parser do formato `.qm` |
| Unidades QML compiladas dentro do `client.exe` (`ghidra-scripts\qml_unidade.py`) | 15.40 | Estrutura das janelas: `CreateAccountDialog.qml` (0x1d1a130), `CreateCharacterDialog.qml` (0x1d332b0), `WorldSelection` (0x1d396a0), seleção de personagem (0x1749cc0), dois fatores (0x1cc3fd0), outfit da lista (0x1a583a0) |
| Ghidra (`consultar-string.ps1`): `str_CreateAccountAndCharacter.c`, `str_NameIsGenerated.c`, `str_CheckCharacterName.c`, `str_getaccountcreationstatus.c` em `dados-protocolo\decompilado\` | 15.40 | Corpo JSON exato dos pedidos de criar conta e criar personagem |
| Textos soltos do `client.exe` (endereços 0x1592xxx e 0x1fb5xxx) | 15.40 | URLs dos serviços e chaves do JSON de login |
| `dados-protocolo\login.md` e `pacotes 1540\...\login\` | 15.40 | Pacotes binários 0x0A, 0x14–0x17, 0x1F, 0x0F |
| `graphics_resources.rcc` (pasta `Imagens Tibia 15.40\rcc\...\images\`) | 15.40 | Imagens oficiais das janelas (seção 2.6) |
| Prints do usuário (6 imagens, 2026-12-07) | 15.40 | Layout visual de Start Your Journey (vazio e preenchido), seleção de mundo, Select Character (com e sem outfits) e Create a new Character |
| [tibia.com, manual: Accounts](https://www.tibia.com/gameguides/?subtopic=manual&section=accounts) e [manual: Starting](https://www.tibia.com/gameguides/?subtopic=manual&section=starting) | página atual, regra antiga | Nome do personagem: até 29 letras, sem números nem caracteres especiais. Data da regra não informada: tratar como provável |
| [tibia.com, notícia 716](https://tibia.com/news/?id=716&subtopic=newsarchive) | antiga | Nomes com mais de 3 palavras e com hífen deixaram de ser aceitos. Confirmar se ainda vale |
| [Fórum tibia.com (2023)](https://www.tibia.com/forum/?action=thread&postid=39413460) | 13.x | A janela de criar conta abre sozinha só após instalação nova; fechada, não abre de novo |

Não há print da **janela de login** (email/senha). O layout dela fica pendente (seção 6).

## 2. Como funciona no oficial

### 2.1 Serviços web (texto no `client.exe`)

| Chave | URL oficial | Nosso equivalente |
|---|---|---|
| `loginWebService` | `/clientservices/loginservice.php` | `Services.status` = `http://127.0.0.1:8000/api/login` (site Laravel) |
| `accountCreationClientServices` | `/clientservices/accountcreationclientservices.php` | **não existe no site**; `Services.createAccount` está comentado em `init.lua` |
| `accountCreationClientServicesRecaptchaV2Content` / `V3Content` | `/clientservices/recaptcha_v2_content.php` / `_v3_` | não se aplica (sem reCAPTCHA) |
| `createAccountUrl` | `/account/?subtopic=createaccount` | `/register` do site |

### 2.2 Login (`type: "login"`)

Pedido (chaves no `client.exe`): `type`, `email`, `password`, `stayloggedin`, `token` (autenticador), `emailcode`,
`deviceverificationcode`, `trusteddevicetoken`, `clienttype`, `clientversion`, `operatingsystem`, `assetversion`.
Nosso `httplogin.cpp` manda só `email`, `password`, `stayloggedin=true`, `type` e `token`.

Resposta:

- `session`: `sessionkey`, `lastlogintime`, `ispremium`, `premiumuntil`, `status` (`active`, `frozen`, `suspended`),
  `returnernotification`, `showrewardnews`, `isreturner`, `fpstracking`, `optiontracking`, `recoverysetupcomplete`,
  `loginemail`, `charactertradepayments`, `invitationtoken`/`invitationtext`/`endtimestamp`.
- `playdata.worlds[]`: `id`, `name`, `externaladdressprotected/unprotected`, `externalportprotected/unprotected`,
  `location`, `pvptype`, `previewstate`, `anticheatprotection`, `restrictedstore`. (`istournamentworld` não existe no
  client.exe 15.40: procurado em ASCII e UTF-16; não é lido nem mandado.)
- `playdata.characters[]`: `worldid`, `name`, `level`, `vocation`, `ismale`, `tutorial`, `ishidden`, `ismaincharacter`,
  `dailyrewardstate`, `outfitid`, `headcolor`, `torsocolor`, `legscolor`, `detailcolor`, `addonsflags`.
- Erro: `errorCode`, `errorMessage`; dois fatores e confirmação de login usam `haspendingcode`, `showresendbutton`,
  `primaryemail`, `secondaryemail`, `emailcoderequest`, `loginconfirmationmethod` etc.

### 2.3 Start Your Journey (criar conta + personagem)

Uma janela com três estados (`accountCreationStage`): **FillForm**, **SelectWorld** e **RecaptchaV2**.

**FillForm** (prints 1 e 2):

- Faixa de cima: `bannerleft.png` + emblema de conta + emblema de mundo + `bannerright.png`. Cada emblema troca entre
  válido/inválido conforme os dados (`banneraccountdata{valid,invalid}`, `bannercharacterdata{…}`, `banneralldata{…}`).
- Painel **Create Your Account**: Email, Password (botão olho `icon-viewers.png`, texto de força ao lado), Repeat
  Password (olho), caixa de termos (texto com 3 links), caixa opcional de anúncios personalizados (link "More info").
  Cada linha tem ícone `icon-yes.png`/`icon-no.png` à direita.
- Ao focar a senha aparece o balão **Password Requirements** com 5 critérios (print 2): 10-29 characters, No invalid
  characters, At least one lower case letter (a-z), At least one upper case letter (A-Z), At least one number (0-9).
  Força: `very weak` (0 e 1), `weak`, `medium`, `strong`; a cor vem do servidor (`PasswordStrengthColor`).
- Avisos: e-mail inválido ("You have not entered a valid email address."), senhas diferentes ("The two passwords do not
  match!"), Caps Lock (`caps_lock_warning`). A validação é atrasada (`textAsyncValidationDealy`) por timers.
- Painel **Create Your Character**: Character Name (+ **Suggest Name**), Character Sex (male/female),
  Recommended World: `<nome> (<região>)` (+ **Change World**).
- Rodapé: **Already Registered** (volta ao login) e **Start Playing** (botão verde `button_startplaying_idle.png`
  com animação de brilho em 10 quadros enquanto processa). Abaixo, o texto do reCAPTCHA (só quando há reCAPTCHA).

**SelectWorld** (print 3): os painéis de conta e personagem somem e entra **Select a Game World to Play on**:
filtros World Location e PvP Type (combos), lista de mundos (coluna única, nome) e painel de detalhes com o nome do
mundo como título: Players Online, PvP Type (ⓘ), World Location, Creation Date (formato `MMM yyyy`), BattlEye Status
(`Protected since <MMM yyyy>.` ou `Initially Protected`, ⓘ), Premium Only (`true`/`false`, ⓘ), Transfer Type (ⓘ).
Sem seleção: "Please select a game world.". O mundo recomendado leva o sufixo `(Recommended)`. Botões **Back**,
**Reset** e **Ok**.

Pedidos (todos para `accountCreationClientServices`, `application/json`):

| Pedido | Corpo exato (do `client.exe`) | Resposta (campos vistos) |
|---|---|---|
| Abrir | `{"type":"getaccountcreationstatus"}` (chave minúscula) | `RecommendedWorld`, `IsCaptchaDeactivated`, `Worlds[]` (`Name`, `Region`, `PlayersOnline`, `PvPType` texto, `CreationDate`, `PremiumOnly`, `BattlEyeInitiallyActive`, `BattlEyeActivationTimestamp`, `TransferType`) |
| E-mail | `{"Type":"CheckEMail","EMail":…}` | `IsValid`, `EMail`, `errorCode`, `errorMessage` |
| Senha | `type checkpassword`, `Password1` (`ASSUMED(15.40)`: chave `Type` ou `type`) | `PasswordValid`, `PasswordStrength` 0–4, `PasswordStrengthColor`, `PasswordRequirements{PasswordLength, InvalidCharacters, HasLowerCase, HasUpperCase, HasNumber}` |
| Nome | `{"Type":"CheckCharacterName","CharacterName":…}` | `IsAvailable`, `CharacterName`, `errorCode`, `errorMessage` |
| Sugerir | `{"Type":"GenerateCharacterName"}` | `GeneratedName` |
| Criar | `{"Type":"CreateAccountAndCharacter","ReCaptcha2Token","ReCaptcha3Token","EMail","Password","CharacterName","CharacterSex":"male"/"female","SelectedWorld","ClientType":"Client","PersonalizedAdsAccepted","DistributionChannel":"Regular"/"Epic","OperatingSystem"}` | `Success`, `IsRecaptcha2Requested`, `errorCode`, `errorMessage` |

Se o serviço estiver fechado: "This Service is currently not available. Please try again later or use the website."
Após `Success`, o cliente entra com e-mail e senha digitados (`ASSUMED(15.40)`: não visto no código, deduzido do
fluxo; confirmar).

### 2.4 Select Character (prints 4 e 6)

- Título **Select Character**. No topo à direita: **Create Character** e **Manage Account**.
- Tabela com cabeçalho ordenável: (outfit) | **Character** ▲ | **Status** | **Level** | **Vocation** | **World**.
  World em duas linhas: nome e `(Open PvP)`. Com **Show Outfits** a linha fica alta e mostra o outfit
  (`unknownoutfit.png` + tooltip quando o cliente ainda não tem o outfit); sem, a linha fica baixa.
- Character: nome, botão de pino `icon-pin.png` (tooltips "Pin this character…" / "Remove pin…") e `maincharacter.png`
  (o "M" verde, tooltip "Main Character").
- Status: ícone de Daily Reward (`icon-dailyreward{ready,done,deactivated}.png`) e `icon-status-hidden.png` (olho,
  tooltip "Hidden").
- Digitar letras procura o personagem pelo começo do nome. Duplo clique entra.
- **Account Status:** ícone + `Free Account` / `Premium Account` / `Gratis Premium Account` / `%1 days left` /
  `Account frozen` / `Account suspended`; botão verde **Get Premium**.
- Aviso "You need to complete the recovery setup process!" quando `recoverysetupcomplete` é falso.
- **Premium Benefits include:** 3 benefícios com ícone (`premium-icons-32x32.png`) e texto, sorteados da lista de
  `premium_*` (seção 7), e o link **... and many more!**.
- Rodapé: **Show Hidden Characters**, **Show Outfits**, **Ok**, **Cancel**.
- "Connect Using DDoS Protection": texto presente no `client.en.qm` (5 ocorrências, chaves
  `characterselection_use_ddos_protection`, `..._tooltip` e `..._disabled_tooltip`), mas sem tela no QML extraído
  (`recursos-exe-1540/qml`: nenhum `ddos`, nem em `CharacterSelection.qml`) e fora dos prints; fica fora (auditoria
  01-22, conferido em 2026-12-18).

### 2.5 Create a new Character (print 5)

Aberta pelo botão **Create Character** da lista. Painel **Choose Name and Sex**: Character Name (+ Suggest Name),
Character Sex, **Play Tutorial: Yes/No**, cada um com ícone de validação. Abaixo, o mesmo painel **Select a Game World
to Play on** (componente `WorldSelection`) com o recomendado no topo e `Ustebra (Recommended)` no título. Botões
**Cancel** e **Create Character**.

Pedido: `{"Type":"createCharacter","SessionKey","CharacterName","CharacterSex","SelectedWorld","PlayTutorial",
"ClientType":"Client","NameIsGenerated","DistributionChannel"}`. `NameIsGenerated` diz se o nome veio do Suggest Name.
Endpoint `ASSUMED(15.40)`: o mesmo `accountCreationClientServices`. Resposta e recarga da lista `ASSUMED(15.40)`.

### 2.6 Diálogos ao redor

| Situação | Título | Texto |
|---|---|---|
| Carregando lista | Connecting | Your character list is being loaded. Please wait. |
| Entrando no mundo | Connecting | Connecting to the game world. Please wait. |
| Fila (0x16 LOGINWAIT) | Please wait | texto do servidor + "Trying to reconnect in %1." |
| Erro (0x14 LOGINERROR) | Sorry | texto do servidor |
| Aviso (0x15 LOGINADVICE) | For Your Information | texto do servidor |
| Falha web | — | Login failed. Tibia might currently be down for maintenance. Please try again later. |
| Conexão | Connection failed / Connection lost | Cannot connect… / The connection to the game server was lost. |
| Dois fatores (app) | Two-Factor Authentication | Please enter a new, valid token: + "Trusted Device" |
| Dois fatores (e-mail) | Two-Factor Email Code Authentication | Please enter the most recent code you received by email: + **Resend** |
| Confirmação de login | Login Confirmation | Due to prolonged inactivity, please confirm your login… |
| Aparelho novo | Device Verification Code Required | Suspicious activity has been detected… |

Imagens oficiais: todas existem no `graphics_resources.rcc` (pasta `images/`). Já estão no cliente: banners,
`icon-yes/no`, `icon-viewers`, `maincharacter`, `icon-dailyreward*`, `premium-icons-32x32`. **Faltam** (copiar do rcc):
`button_startplaying_idle.png`, `icon-pin.png`, `icon-status-hidden.png`, `unknownoutfit.png`.

## 3. Protocolo binário (servidor de jogo)

Já funciona com o Canary e não muda neste trabalho: LOGINCHALLENGE 0x1F, LOGIN 0x0A (bloco RSA com `sessionkey` e nome
do personagem), LOGINSUCCESS 0x17, LOGINERROR 0x14, LOGINADVICE 0x15, LOGINWAIT 0x16, WORLDENTERED 0x0F e
PENDINGSTATEENTERED 0x0A. Layout em `dados-protocolo\login.md`. Criar conta e criar personagem são **só web**.

## 4. Diferenças (nosso x oficial)

### 4.1 Site (`D:\OT SERVER\WEBSITE`, `ClientLoginController`)

1. Não existe o serviço de criação (`getaccountcreationstatus`, `CheckEMail`, `checkpassword`, `CheckCharacterName`,
   `GenerateCharacterName`, `CreateAccountAndCharacter`, `createCharacter`).
2. Login: `ishidden`, `ismaincharacter`, `dailyrewardstate`, `tutorial` e `lastlogintime` vão fixos; `status` sempre
   `active` (nunca `frozen`/`suspended`); `pvptype` fixo 0; um mundo só (`worldid` 0).
3. Regras divergentes: o `/register` aceita senha de 8–64 sem critérios; o oficial pede 10–29 com minúscula,
   maiúscula e número. O site cria conta com **nome de conta**; o oficial só com e-mail.

### 4.2 Cliente

| # | Onde | Diferença |
|---|---|---|
| 1 | `createAccount.lua` | Pedidos com nomes e chaves diferentes do oficial (`type` minúsculo, `checkemail`, `Email` em vez de `EMail`, falta `SelectedWorld`, `ClientType`, `PersonalizedAdsAccepted`, `DistributionChannel`, `OperatingSystem`) |
| 2 | `createAccount.lua` | Sem estado de processando no Start Playing (animação), sem aviso de Caps Lock, sem "passwords do not match", sem tratar `IsCaptchaDeactivated`/serviço fechado |
| 3 | `entergame.otui` | Botão Create New Account só aparece com um servidor e `Services.createAccount` definido (hoje comentado: o botão nunca aparece) |
| 4 | `entergame.otui` | Textos fora do oficial: "Acc Name:" (oficial "Email:"), "Remember password" (oficial "Remember Email" com aviso do `clientoptions.json`), "Stay logged during session" (não existe no oficial). Server/Port/Auto login/HTTP login são de desenvolvimento. **Textos corrigidos em C6** |
| 5 | `characterlist.otui` | Título "Character List" (oficial "Select Character"); **faltam Create Character e Manage Account**; "Show Outfit" (oficial "Show Outfits") |
| 6 | `characterlist.otui` | Benefícios Premium fixos e com texto trocado ("Imbue items with stronger effect" sem o "s"; texto e ícone não combinam); oficial sorteia 3 da lista |
| 7 | `characterlist.lua` | Não mostra `Account frozen`/`suspended`/`Gratis Premium`/`%1 days left`; sem aviso de recovery setup; sem busca por digitação (conferir) |
| 8 | `characterlist.otui` | Ícones com nomes próprios (`hidden`, `pin`) em vez dos oficiais `icon-status-hidden`, `icon-pin`; falta `unknownoutfit` |
| 9 | — | **Não existe** a janela Create a new Character |
| 10 | `httplogin.cpp` | Não envia `clienttype`, `clientversion`, `operatingsystem`, `assetversion`; `stayloggedin` sempre verdadeiro |
| 11 | `entergame.lua` | Janela de token própria; falta a do código por e-mail (Resend) e Trusted Device. Baixa prioridade: o site não tem 2FA |
| 12 | Diálogos | Títulos de espera/erro a conferir contra a tabela 2.6 (Sorry, For Your Information, Connecting) |

### 4.3 Transporte do login (Fase 1 da auditoria, 2026-12-17)

Feito e testado só offline (suíte `fase1_login`, 12 casos; a parte C++ não tem cobertura offline). Achados 01-1, 01-2, 01-4, 01-27 e N-1 de `docs/projeto/auditoria-2026-12-17/01-login-conta.md`.

- A tela entra sempre pelo login web (`EnterGame.tryHttpLogin`); o caminho `ProtocolLogin` (TCP) saiu do `entergame.lua`. `init.lua` tem só a entrada do site local, e a tela abre com `setUniqueServer`.
- Sem reenvio da senha em HTTP aberto quando o HTTPS falha. O certificado e o nome do servidor são verificados com o `cacert.pem` (procurado no workDir, na pasta do exe, no diretório atual e nos dados empacotados). `http://` força HTTP, `https://` ou porta 443 força HTTPS; sem esquema, vale a caixa HTTP. O site local (`http://127.0.0.1:8000/api/login`) segue em HTTP.
- A tarefa assíncrona guarda o próprio objeto (`self`), o Lua o mantém em `G.loginHttp` até a resposta, e o id do pedido é crescente. Um `errorCode` que não é inteiro não fecha mais o cliente: resposta inválida vira o texto oficial de falha de login.
- Falta conferir em jogo: login no site local com `setUniqueServer` e, num servidor HTTPS, a verificação do certificado.

### 4.4 Login web completo (Fase 3, parte 2 da auditoria, 2026-12-18)

Achados 01-5, 01-6, 01-13, 01-14 (Crash Report), 07-15 e 10-9 de `docs/projeto/auditoria-2026-12-17/`. Só escrito:
nada foi compilado nem rodado (nem a suíte offline `fase3b_login`, nem o `php artisan test`); falta compilar o
cliente, rodar as duas suítes e testar em jogo.

**Pedido (01-5).** `LoginHttp:httpLogin` recebe no 8º argumento um objeto JSON com as chaves do client.exe
(`EnterGame.buildLoginFields`): `stayloggedin` (de `G.stayLogged`, antes sempre `true`), `clienttype` (`Client`),
`clientversion` (`15.40`), `operatingsystem`, `assetversion`, e quando houver `token`, `emailcode`, `emailcoderequest`,
`deviceverificationcode`, `trusteddevicetoken` e as chaves `loginconfirmation*`. O C++ (`buildLoginBody`) junta
`email`, `password` e `type` e tira o `authenticatorToken`, que não é oficial. Os valores de `clienttype`,
`operatingsystem` e `assetversion` são `ASSUMED(15.40)` (o client.exe só mostra as chaves). Os campos com `code` no
nome saem escondidos no log. Um erro com `errorCode` diferente de 0 chega ao Lua inteiro, como JSON, no 4º argumento
de `EnterGame.loginFailed`.

**Resposta (01-6).** O cliente lê `ismale`, `tutorial`, `location`, `restrictedstore`,
`anticheatprotection`, `isreturner`, `showrewardnews`, `loginemail`; `status` `frozen` passa a vir do site (conta
congelada só na economia). `premiumuntil` ausente não quebra mais o login.

**Dois fatores, aparelho novo e confirmação (01-13).** Janelas novas em `logindialogs.otui/.lua`, pelos QMLs, com os
textos do `client.en.qm`:

| Resposta de erro | Janela |
|---|---|
| `errorCode` 6 | Two-Factor Authentication (só dígitos, até 9) |
| `errorCode` 6 com `haspendingcode`/`showresendbutton` | Two-Factor Email Code Authentication, com Resend (`emailcoderequest`) e a resposta oficial do reenvio |
| `errorCode` 6 com `deviceverification` (`ASSUMED(15.40)`) | Device Verification Code Required (sem Trusted Device) |
| `primaryemail` ou `loginconfirmationtoken` | Login Confirmation (Primary Email, Secondary Email, SMS; Ok só com código pendente) |

Trusted Device: o site devolve `session.trusteddevicetoken` (`ASSUMED(15.40)`) depois de um código certo; o cliente
o guarda (cifrado, por servidor e e-mail, em `trustedDevices` do `config.otml`) só com a caixa marcada ou depois do
código de aparelho novo, e o manda nos logins seguintes. A senha nunca é guardada por isso.

**Depois da lista (07-15, 10-9).** `LoginDialogs.showAfterLogin` abre Welcome back! (`returnernotification`) e depois
Character Auction Won (`charactertradepayments`). Marcar "Remind Me Later" (chave `donotremindagain`) silencia aquela
mesma lista; um leilão novo mostra de novo (`ASSUMED(15.40)`).

**Error Report (01-14).** Módulo `client_crashreport`: quando o `crashreport.log` do motor cresce desde a última
abertura, mostra o `CrashReportDialog.qml`. O relatório fica em `crashreport-<data>.txt` na pasta de gravação (o
oficial envia à CipSoft; aqui não há serviço).

**Site e Canary.** Migração `67.lua` do Canary cria `account_trusted_devices` (hash SHA-256 do token, validade de 30
dias, FK para `accounts`). No site: `ClientLoginController` (chaves novas, `stayloggedin` alonga o sessionkey para
`OT_SESSION_TTL_STAY_LOGGED`, 7 dias por padrão), `TwoFactor::hasPendingEmailCode`, `TrustedDevices`,
`Models/TrustedDevice`, `LoginDetector::needsDeviceVerification` (desligado: `OT_DEVICE_VERIFICATION`) e `Returner`
(desligado até `OT_RETURNER_INACTIVE_DAYS`). Testes novos em `tests/Feature/ClientLoginTest.php` (7).

**Em aberto.** Quando o oficial pede Login Confirmation e Device Verification (só há os textos); prazo do returner;
formato da data do Character Auction Won; o código do erro do segundo fator. A suíte `fase1_login` confere o 8º
argumento como `''` e precisa passar a esperar o JSON.

### 4.5 Tela inicial e barra de cima (Fase 4 da auditoria, 2026-12-18)

Achados 01-17, 01-18, 02-10 e o lote de entrada do 15-4/15-18. Testado offline: a suíte `fase4_inicio_e_topo`
rodou em 2026-12-18 com 14 casos, sem falha, e há capturas depois (tela inicial, barra de cima, lista de servidores). Nada em jogo. Ficha: `docs/catalogo/dados/login/tela-inicial.json`.

- Janela mínima e inicial 1020x650 (`TibiaStyle.qml` `clientMinWidth`/`clientMinHeight`; era 644).
- O fundo mostra só a imagem (`clientwindow.qml`): saíram as partículas e o laço que trocava o efeito a cada 5 s.
- Dica padrão oficial: título "Hint" (`hint_area_title`) e "The best way to stay informed about Tibia is to check the
  latest news on www.tibia.com regularly." (`default_hint`); saiu a dica do painel Boosted com o link da wiki do
  OTClient e a imagem `randomhint.png`.
- Latência (`FpsLatencyIndicator.qml`): ícones oficiais `images/latency/latency-low|medium|high.png` (15x15, do rcc)
  e textos `latency_text` "%1 (%L2 ms)" com "Low lag", "Medium lag", "High lag"; sem resposta, "Measuring lag..." com o
  ícone alto. A dica do ícone é o mesmo texto. Texto e FPS em `TibiaCachedOutlineText` "Default" (`$font-outline`,
  `$text-default`). Limites 250/500 ms mantidos (`ASSUMED(15.40)`). Saíram `data/images/ui/{low,medium,high}_ping.png`.
- Textos de Label antigo trocados por `TibiaText` (barra de cima, Boosted, Server List, New Server, idioma) e cores
  soltas por tokens; títulos da barra de baixo em `TibiaTextCaption` (Verdana negrito `#909090`).
- Adiado: a caixa "Please Wait" / "Loading game files" do `clientwindow.qml` (o cliente carrega os arquivos de uma vez,
  sem desenhar a tela no meio) e a marca `optimized-connection-stability` (existe escondida, sem gatilho conhecido).

## 5. Etapas (marcar [x] ao fazer)

**Site (pré-requisito das janelas novas)**

- [x] S1. Rota `POST /api/accountcreation` (feita só em `/api/`, sem o caminho `.php`) com os 7 tipos da tabela
  2.3, aceitando `Type` e `type`. Regras: e-mail único e válido; senha 10–29 com minúscula, maiúscula, número e sem
  caractere inválido; nome até 29 letras, só letras e espaço, no máximo 3 palavras, primeira maiúscula, único.
- [x] S2. Gerador de nome (`GenerateCharacterName`) e `Worlds` lido da config (um mundo hoje), com `RecommendedWorld`.
- [x] S3. `createCharacter` validando `SessionKey` em `account_sessions`. O `/register` não cria personagem: o molde é
  o "Rook Sample" do `schema.sql` (nível, vida, skills, cidade), com outfit de cidadão 128/136 conforme o sexo.
- [x] S4. Login: preencher `ishidden`, `ismaincharacter`, `dailyrewardstate`, `lastlogintime`, `status`, `pvptype`
  reais a partir do banco do Canary (feito em 2026-12-07; ver "Login com dados reais" abaixo).

**Cliente**

- [x] C1. Copiar do rcc as 4 imagens que faltam (seção 2.6).
- [x] C2. Select Character: título, Create Character, Manage Account (abre `Services.websites`), Show Outfits, ícones
  oficiais, textos de status da conta, aviso de recovery, benefícios sorteados com textos oficiais, busca por digitação.
- [x] C3. Create a new Character: janela nova seguindo o print 5, com o componente de seleção de mundo compartilhado
  com o Start Your Journey; ao criar, recarrega a lista e seleciona o novo personagem.
- [x] C4. Start Your Journey: pedidos iguais ao oficial, estados FillForm/SelectWorld, Caps Lock, senhas diferentes,
  processando com animação, serviço fechado, reCAPTCHA escondido quando `IsCaptchaDeactivated`.
- [x] C5. Ligar `Services.createAccount` no `init.lua` e mostrar o botão Create New Account.
- [x] C6. Janela de login com os textos oficiais (só textos; o layout depende do print, seção 6).
- [x] C7. Diálogos de espera/erro com títulos e textos da tabela 2.6.
- [x] C6b. Layout da janela de login e das outras quatro janelas pelos QMLs (2026-12-12).
- [x] C8. Guia: atualizar `docs/referencia/protocolo-rede.md` (serviço de criação) e criar `roteiro-teste.md`.

Ordem sugerida: S1–S3 → C1 → C2 → C3 → C4/C5 → S4 → C7 → C6 → C8.

**Janelas refeitas pelos QMLs (2026-12-12)**, testadas offline (suíte `charlist`), não testadas em jogo

Fontes: `gamewindow.qml` (`loginMask`), `CharacterSelection.qml`, `CreateCharacterDialog.qml`, `CreateAccountDialog.qml`,
`WorldSelection.qml`, `TwoFactorTextEnterDialog.qml` e as medidas do `TibiaStyle.qml`. O que está abaixo, de
2026-12-07, vale onde esta lista não diz outra coisa.

- **Login** (`entergame.otui`): largura 280 e altura pelo conteúdo. Campos alinhados e de mesma largura, `i` vermelho
  no e-mail sem `@`, olho com dica, balão do Caps Lock embaixo da senha. Servidor, porta, HTTP e Stay Logged In ficam
  num grupo (`serverOptions`) que some com um servidor só (`EnterGame.setUniqueServer`); não há mais altura calculada
  no Lua. "Auto login" fica (não é oficial).
- **Token** (dois fatores): usa `displayInputBox` (360 de largura). Faltam "Trusted Device" e o código por e-mail: o
  site não tem 2FA.
- **Select Character**: `TibiaTableView` com as colunas do QML (outfit 66, Status 55, Level 50, Vocation 115,
  World 200; linhas de 66 ou 29). Clicar no cabeçalho do outfit ordena por nome. Os fixados vêm primeiro em todas as
  colunas e nas duas ordens, Level inclusive, e empate vai pelo nome sempre em ordem crescente (comparação do client.exe,
  `TCharacterSelectionController`, conferida em 2026-12-13). Dica em cada estado da
  recompensa diária; `dailyrewardstate` 2 = desativada foi
  confirmado em 2026-12-18 (enum `DailyRewardState` do `client.exe`). "Auto Reconnect" (não oficial) virou
  caixa de marcar. A busca por digitação zera em 250 ms (`searchDelay`; eram 1000).
- **Create a new Character** e **Start Your Journey**: largura 510, linhas em `accountform.otui` (rótulo 144, campo
  180), mesmo `WorldSelectionPanel`. O motivo de um campo recusado sai num balão embaixo dele enquanto tem o foco; o
  oficial não pinta o texto do campo, e as cores antigas saíram. Os dois olhos da senha mudam juntos. A caixa opcional
  de anúncios existe e vai em `PersonalizedAdsAccepted`. O atraso da validação (500 ms, `textAsyncValidationDealy`)
  está confirmado no `TibiaStyle.qml`.
- **Links (2026-12-13)**: termos, "(More info)" dos anúncios e aviso do reCAPTCHA usam os textos oficiais com os
  `<a href>` (componente `TibiaLinkText`): link em branco sublinhado, abre no navegador e não marca a caixa.
- **Caps Lock (2026-12-13)**: no Windows, no Linux (X11, `XkbGetIndicatorState`) e no macOS (`NSEvent`) o cliente lê
  a tecla (`g_platform.isCapsLockOn`) e o balão aparece ao entrar no campo de senha; no Android e no navegador continua
  deduzido da última letra. Linux e macOS não foram compilados nem testados (só há build Windows neste PC).
- **Diferença que fica**: o estado RecaptchaV2 não existe (o oficial abre o desafio do Google num navegador embutido,
  Qt WebEngine, que o cliente não tem).
- **Foco e Tab**: com um campo por linha, `isFocused()` é sempre verdadeiro. Use `isActive()`, e de `entergame.lua`
  `focusField`, `watchFocus` e `bindTabOrder`.

**Como ficou o cliente (2026-12-07)**

- C2: `characterlist.otui/.lua` refeitos pelo print 6 (745x430, fonte `Verdana Bold-11px`). Benefícios Premium:
  três fixos (o oficial sorteia; a ligação texto → ícone de `premium-icons-32x32` é nossa). Caixas de marcar e
  coluna Status crescem/encurtam para caber o português. O botão Auto reconnect **não é oficial** (mantido do OTClient).
- C3: `createcharacter.otui/.lua` (508x390, print 5) e o painel compartilhado `worldselection.otui/.lua`.
  Play Tutorial fica em "No" e desativado: o tutorial oficial roda gravações dentro do cliente, que não temos.
- C4: `createAccount.lua/.otui` com os pedidos oficiais, estado SelectWorld usando o mesmo `WorldSelectionPanel`
  (Back, Reset, Ok), aviso "Capslock is active!" (lido da tecla no Windows, Linux e macOS desde
  2026-12-13; no Android e no navegador, deduzido da última letra), "The two passwords do not match!", Start Playing desativado enquanto processa (o brilho de 10 quadros não
  está no rcc: usa `button_startplaying_idle`), "Sorry" com o texto de serviço fechado, aviso do reCAPTCHA escondido
  quando `IsCaptchaDeactivated` não é `false`. (A caixa opcional de anúncios entrou em 2026-12-12.)
  O estado RecaptchaV2 não existe: se o site pedir, aparece o erro de serviço.
- C5: `Services.createAccount = "http://127.0.0.1:8000/api/accountcreation"` no `init.lua`. O botão Create New
  Account aparece sempre que o serviço está configurado (antes só com um único servidor em `Servers_init`).
- C7 (2026-12-07): títulos e textos oficiais do `client.en.qm` nos diálogos de `entergame.lua`,
  `characterlist.lua` e `waitinglist.otui`:

  | Situação | Antes | Agora |
  |---|---|---|
  | Entrando (lista) | Please wait / Connecting to login server... | Connecting / Your character list is being loaded. Please wait. |
  | Entrando no mundo | Please wait / Connecting to game server... | Connecting / Connecting to the game world. Please wait. |
  | Erro do login e erro `0x14` | Login Error | Sorry (texto do servidor) |
  | Serviço web sem resposta (`HTTP …`, sem JSON, sem conexão) | Login Error + texto técnico | Sorry / Login failed. Tibia might currently be down for maintenance. Please try again later. (o motivo técnico vai para o log) |
  | Falha ao conectar no jogo | Connection Error + texto do OTClient | Connection failed / Cannot connect to the game server. Error: %s. The game server is offline. |
  | Conexão caiu | Connection Error | Connection lost / The connection to the game server was lost. Error: %s. Please try again later. |
  | Fila `0x16` | Waiting List / Trying to reconnect in %s seconds. | Please wait / Trying to reconnect in %s. (até 60 s em segundos, depois em minutos; botão Abort; janela pelo `WaitDialog.qml` desde 2026-12-12) |
  | Aviso `0x15` | For Your Information | igual (já era oficial) |

  Diferença que fica: o texto oficial de "Connection failed" termina mandando ver www.tibia.com e o FAQ; essas linhas
  foram tiradas porque não valem para este servidor. Dois fatores, Login Confirmation e Device Verification não
  foram feitos (o site não tem 2FA). Teste: suíte `charlist` (27 de 27, 5 casos de diálogo).
- C6 (2026-12-07): textos oficiais do `client.en.qm` em `entergame.otui`, em inglês e português:

  | Antes | Agora (chave oficial) |
  |---|---|
  | Enter Game | Journey Onwards (`journey_onwards_caption`) |
  | Acc Name: | Email: (`email_address`) |
  | Remember password + tooltip | Remember Email (`remember_email`), com o aviso do `?` |
  | Stay logged during session | Stay Logged In for Session, com a ajuda oficial no tooltip (`optionsmenu_stay_logged_in`) |
  | Forgot password and/or email abria `Services.websites` | abre `Services.recoverAccount` (página `/recover` do site), com `websites` de reserva |

  A função `updateLabelText` de `entergame.lua` (trocava os textos por versão) saiu: os textos ficam só no `.otui`.
  `init.lua` ganhou `recoverAccount` e `manageAccount` (Manage Account do Select Character abre `/account`).
  Diferença que fica: o aviso oficial do Remember Email cita `clientoptions.json`; aqui cita `config.otml`, onde este
  cliente grava o e-mail. Server, Port, Auto login e HTTP login continuam (uso de desenvolvimento, ponto 4 da
  seção 6). O layout foi refeito em 2026-12-12, pelo QML. Teste: suíte `charlist` (29 de 29, com a janela criada
  em inglês e em português; capturas `wtest_login_en.png` e `wtest_login_pt.png`).

**Como ficou o site (2026-12-07)**, `D:\OT SERVER\WEBSITE` (sem git; backup dos arquivos mudados em
`D:\OT SERVER\backup-website\2026-12-07`):

- `app/Http/Controllers/Api/AccountCreationController.php`, rota em `routes/api.php` (`throttle:180,1`, porque o
  cliente confere nome e e-mail enquanto se digita), opções em `config/ot.php` (`account_creation`: ligar/desligar,
  personagem molde, máximo de personagens 20, região, tipo de PvP e data de criação do mundo).
- Textos de erro com código oficial visto (59 e-mail inválido, 99 primeira letra) seguem o oficial; os outros textos
  e códigos são nossos. A força da senha (0–4) e as cores de 1 a 4 são nossas.
- A conta nova ganha um `name` aleatório (prefixo do e-mail + 6 dígitos), porque o Canary exige `name` único; o
  login aceita o e-mail.
- Testes: `php artisan test` (10 testes novos em `tests/Feature/AccountCreationTest.php`, 32 de 32 no total) e a suíte
  do cliente `tests/lua/accountservice` contra o site local, só com pedidos de leitura (4 de 4). Nenhuma conta foi
  criada no banco real.

**Login com dados reais (S4, 2026-12-07)**, `ClientLoginController` do site:

| Campo | De onde vem |
|---|---|
| `ishidden`, `ismaincharacter` | O Canary não guarda: tabela do site `character_options` (`player_id`, `account_id`, `hidden`, `main`), mudada na página **Minha conta** ("Ocultar"/"Mostrar", "Tornar principal"; um principal por conta) |
| `dailyrewardstate` | Mesma regra do `DailyReward.isRewardTaken` do Canary: storage do jogador 13412 igual ao global `14110` (último server save) → 0 (já pegou), senão 1. O OTClient lê 0 como pega (`characterlist.lua`). O Canary só grava storages ao salvar o jogador: personagem online pode aparecer atrasado |
| `lastlogintime` | Maior `players.lastlogin` da conta (o Canary não tem o último login da conta) |
| `status` | `suspended` com banimento ativo em `account_bans` (`expires_at` 0 = permanente ou ainda no futuro), como o `IOBan` do Canary; senão `active`. `frozen` não existe no Canary |
| `pvptype` | `worldType` do `config.lua` (`OT_CANARY_CONFIG` no `.env` do site): `expert-pvp` 0 Open, `retro-pvp`/`pvp` 3 Retro Open, `no-pvp` 1 Optional, `pvp-enforced` 2 Hardcore. `OT_WORLD_PVP_TYPE` (texto) força outro valor. O serviço de criação usa o mesmo valor em texto |

Testes: `tests/Feature/ClientLoginRealDataTest.php` (6), 38 de 38 no total. A tabela foi criada no banco local com
`php artisan migrate` (só ela estava pendente). Backup dos arquivos mudados: `D:\OT SERVER\backup-website\2026-12-07-s4`.

## 6. Pontos em aberto

1. Print oficial da janela de login (o layout já segue o QML; serve para conferir) e dos diálogos Connecting e Sorry.
2. Resposta do `createCharacter` e o que o cliente faz depois (recarrega a lista? entra direto?): `ASSUMED(15.40)`.
3. **Play Tutorial**: no 15.40 o tutorial roda no próprio cliente a partir de gravações (`TSessiondumpPlayer`), não no
   servidor. Proposta: mostrar a opção desativada em "No" até haver tutorial.
4. Server/Port/Auto login/HTTP login: mantidos na tela de login por enquanto (uso de desenvolvimento, C6); somem com um
   servidor só no `init.lua`, que é o caso desde 2026-12-17 (`setUniqueServer`, seção 4.3).
5. Conta por nome x por e-mail: o oficial só usa e-mail; o site aceita os dois. Decidir se o cliente só mostra
   "Email:".
6. Regras de nome: a de 3 palavras e a de hífen vêm de notícia antiga; confirmar na 15.40 antes de fechar S1.
7. DDoS Protection: fica fora (só há o texto no `.qm`, sem tela no QML extraído; seção 2.4). Dois fatores, aparelho novo e Login Confirmation foram escritos em 2026-12-18 (seção 4.4).

## 7. Textos oficiais (chave → texto), `client.en.qm`

Criar conta: `create_account_dialog_caption` Start Your Journey · `create_account_caption` Create Your Account ·
`email_address` Email: · `password` Password: · `repeat_password` Repeat Password: ·
`create_account_dialog_password_show_tooltip` Show Password · `…_hide_tooltip` Hide Password ·
`create_account_dialog_password_rules` Password Requirements · critérios: `passwordlength` 10-29 characters,
`invalidcharacters` No invalid characters, `haslowercase` At least one lower case letter (a-z), `hasuppercase` At least
one upper case letter (A-Z), `hasnumber` At least one number (0-9) · força 0–4: very weak, very weak, weak, medium,
strong · `create_account_dialog_passwords_differ_warning` The two passwords do not match! ·
`email_address_gui_help_text` You have not entered a valid email address. · termos: "I agree to the Tibia Service
Agreement, Tibia Rules and Tibia Privacy Policy." · anúncios: "Optional: I agree to the use of my data for personalized
advertising (More info)." · `create_account_dialog_create_character_caption` Create Your Character · Character Name: ·
Suggest Name · Character Sex: · male / female · Recommended World: · Change World · Already Registered · Start Playing ·
`create_account_dialog_error_account_creation_disabled` This Service is currently not available. Please try again later
or use the website.

Mundo: Select a Game World to Play on · World Location: · PvP Type: · Players Online: · Creation Date: · BattleEye
Status: · Premium Only: · Transfer Type: · Protected since %1. · Initially Protected (o print 5 mostra assim; a chave `create_account_dialog_initiallly_protected` tem "Initiallly"
com três "l" e parece não ser a usada) ·
Please select a game world. · (Recommended) · Back · Reset · Ok · ajudas de PvP: Optional "Characters can only be
attacked if both sides agree", Open "Killing other characters is possible, but restricted", Hardcore "Killing other
characters is not restricted at all", Retro Open/Hardcore = os mesmos + " (old PvP rules)" · BattlEye: "You can only
move to a game world initially protected by BattlEye if your character also comes from a game world that has been
protected since its release." · Premium: "This game world is for Premium players only." · Transfer: Standard/Blocked
(texto longo em `create_account_dialog_transfer_types_help`).

Criar personagem: Create a new Character · Choose Name and Sex · Play Tutorial: · yes / no · Create Character.

Lista: Select Character · Create Character · Manage Account · World · Account Status: · Free Account · Premium Account ·
Gratis Premium Account · %1 day left / %1 days left · Account frozen · Account suspended · Get Premium · Premium Benefits
include: · ... and many more! · Show Hidden Characters · Show Outfits · Hidden · Main Character · Pin this character to
have it always shown at the top of the list. · Remove pin from this character. · Outfit display not available. Log in
with this character to see the outfit next time you start the client. · You need to complete the recovery setup process!

Benefícios Premium (`premium_*`): Cast all powerful spells · Create and lead powerful guilds · No level cap while
training your skills offline · Tame mounts to travel faster · Imbue items with stronger effects · Wear Premium outfits ·
Own and decorate houses · Access Premium areas · Get stronger with a promotion · 50% XP boost for 3 hours every day ·
Add up to 100 players to your VIP list · Create Market offers · Use two prey slots for free · Invite friends to private
chats · Lose 30% less on death with a promotion · Get better daily rewards · Store up to 15,000 items in your depot ·
Fight in PvP and PvE arenas · Use advanced analytics features · Solve exclusive quests for the best rewards · Get a
skill bonus through loyalty · Use up to 6 charms at the same time · Earn addons to spice up outfits · Use mighty summons
· Be the first on new game worlds · Benefit of priority login · Use the Wheel of Destiny to greatly increase your power!
· Find teammates for your hunts and quests using the handy Team Finder (e outros na chave `premium_`).

Login: Login · Create New Account · Forgot password and/or email · Remember Email · "Be aware that your email address
will be stored in your configuration file "clientoptions.json" if you activate this option."

Para extrair de novo: `python -I "D:\OT SERVER\PARSE-CLIENT\ghidra-scripts\qm_textos.py"
"D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm" saida.txt` (uma linha `|chave|texto|` por texto).
