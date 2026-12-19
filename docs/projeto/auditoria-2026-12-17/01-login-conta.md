---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria 2026-12-17: Login, conta, mundo e seleção de personagem

Só análise: nenhum código foi alterado. Os achados vêm da leitura do código do OTClient e do Canary local e da comparação com as fontes oficiais: pacotes em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540` e QML em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\recursos-exe-1540\qml`. Nada foi testado em jogo.

## Situação depois da Fase 1 (2026-12-18)

A Fase 1 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-17: compilada e testada **offline** (suítes `fase1_*` com pacotes simulados). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela abaixo, com a marca da Fase 1 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-1 | corrigido em 2026-12-17 (offline) | `httpLogin` captura `self` (e não `this`) na tarefa e nos `addEvent`; o Lua guarda o objeto em `G.loginHttp` até a resposta do próprio pedido. |
| 01-27 | corrigido em 2026-12-17 (offline) | `readErrorCode` aceita inteiro, float e texto numérico; qualquer exceção na tarefa vira `loginFailed(id, 'Invalid response...', -1)`. A parte C++ não tem cobertura offline. |
| 01-4 | corrigido em 2026-12-17 (offline) | Sem reenvio em HTTP aberto; certificado e hostname verificados com o `cacert.pem` procurado no workDir, na pasta do exe, no diretório atual e nos dados empacotados (aviso no log se faltar). `http://` força HTTP; `https://` ou porta 443 força HTTPS. Login HTTPS não testado. |
| N-1 | corrigido em 2026-12-17 (offline) | `init.lua` fica só com o login web local (`setUniqueServer`); `doLogin` sempre chama `tryHttpLogin`; o ramo ProtocolLogin e os testes `clientVersion >= 1281` saíram. |
| 01-2 | corrigido em 2026-12-17 (offline) | Feito junto, fora da tabela da Fase 1: o id do pedido é crescente (`G.lastRequestId + 1`). |
| 01-16 | parcial | O ramo ProtocolLogin/porta 7171 saiu do `entergame.lua`; `modules/gamelib/protocollogin.lua` (sem uso) e o 0x11 continuam (Fase 5). |

## Situação depois da Fase 2 (2026-12-18)

A Fase 2 do [roteiro da auditoria](README.md) (seção 5) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase2_*` com pacotes e jogador simulados, mais as suítes que já existiam). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. O achado continua na tabela de achados, com a marca da Fase 2 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-2 | refutado | Já corrigido na Fase 1: `entergame.lua` usa `G.lastRequestId` crescente; não há mais `math.random(1)` nem `randomseed` por login. |
| 01-3 | parcial: feito em 2026-12-18 (offline) | `previewState` vem do número `world.previewstate` do login web. O sufixo ", Preview" vai em `characterInfo.worldLabel` e **não** em `worldName`: o `worldName` é a 1ª linha que o cliente manda ao conectar, e o Canary a compara com `SERVER_NAME` (`parseProxyIdentification`). Falta a lista de personagens (`characterlist.lua`) mostrar `worldLabel`. |
| 01-11 | feito em 2026-12-18 (offline) | Remember Email grava só a conta. A senha só é gravada com Auto login (extra do projeto); a chave `password` do `g_settings` foi apagada e senhas antigas sem Auto login são limpas. Na revisão: `EnterGame.reloadCharacterList()` recarrega a lista com a senha do login, porque o campo agora fica vazio (criar personagem não quebra mais). |
| 01-12 | feito em 2026-12-18 (offline) | Painel Welcome (`LoginWelcomeDialog`, 260 px: Login / or / Create New Account, textos do `client.en.qm`). Aparece quando `Services.createAccount` existe e não há e-mail lembrado (gatilho `ASSUMED(15.40)`). Sem tradução de "Welcome" e "or". |
| 01-21 | feito em 2026-12-18 (offline) | Senha com `max-length: 29`; `safeDecrypt` única (`EnterGame.safeDecrypt`); `ServerList.load` passa `server.httpLogin`. |

## Situação depois da Fase 3, parte 1 (2026-12-18)

A primeira parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, escopo "protocolo + pendências" escolhido pelo usuário) foi aplicada em 2026-12-18, mudando juntos o cliente e o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`). O cliente foi compilado (`tools\build_local.cmd`) e testado **offline** (suítes `fase3_protocolo`, `fase3_podio`, `fase3_cyclopedia`, `fase3_hireling`, `fase3_magias`, `fase3_roda` e `fase3_opcoes`, com os bytes que o Canary novo grava, mais todas as anteriores, sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; os originais estão em `D:\OT SERVER\backup\auditoria-fase3-2026-12-18`. **Nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado ainda. Os sistemas grandes ficaram para a próxima rodada da Fase 3 (a parte 2, também de 2026-12-18; ver o README). O achado continua na tabela de achados, com a marca da Fase 3 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-5 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 01-6 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 01-7 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 01-13 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |
| 01-14 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2) | Ver "Situação depois da Fase 3, parte 2". |

## Situação depois da Fase 3, parte 2 (2026-12-18)

A segunda parte da Fase 3 do [roteiro da auditoria](README.md) (seção 5, "sistemas grandes", 2026-12-18) mudou juntos o cliente, o Canary local (`D:\OT SERVER\meu-server\canary\canary-main`) e, quando preciso, o site (`D:\OT SERVER\WEBSITE`) e o banco (migrações 66 e 67 do Canary, **ainda não rodadas**). O cliente foi compilado e testado **offline** (suítes `fase3b_par`, `fase3b_store`, `fase3b_amigos`, `fase3b_mapa`, `fase3b_login` e `fase3b_eventos`, com os bytes que o Canary novo grava, mais as 69 suítes anteriores, todas sem falha). O Canary foi **compilado** (`D:\canary-build\bin\canary.exe`, protocolo 15.40), sem subir; o site passou no `php -l` e no PHPUnit. Originais em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18`. **Nada foi testado em jogo**, e os executáveis novos ainda não foram instalados. Roteiro de teste em jogo: "Resultado da Fase 3 (parte 2: sistemas)" no [README](README.md).

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-5 | feito em 2026-12-18 (offline; Canary compilado) | O pedido do login web leva as chaves oficiais do `client.exe`: `stayloggedin` (de `G.stayLogged`; antes sempre `true`), `clienttype` "Client", `clientversion` "15.40", `operatingsystem`, `assetversion` e, quando há, `token`, `emailcode`, `emailcoderequest`, `deviceverificationcode`, `trusteddevicetoken` e as chaves `loginconfirmation*`. O Lua monta o objeto (`EnterGame.buildLoginFields`) e o C++ (`buildLoginBody`, `httplogin.cpp`) junta e-mail, senha e `type`; saiu a chave `authenticatorToken`, que não é oficial. Com `errorCode` ≠ 0, o JSON inteiro vai ao 4º argumento de `EnterGame.loginFailed`. `clienttype`, `operatingsystem` e `assetversion` levam `ASSUMED(15.40)`. Site: `ClientLoginController` aceita as chaves novas sem recusar quem não as manda; `stayloggedin` faz o `sessionkey` valer 7 dias (`ot.client.session_ttl_stay_logged`). |
| 01-6 | feito em 2026-12-18 (offline; Canary compilado) | O cliente lê `ismale` e `tutorial` do personagem; `location`, `restrictedstore` e `anticheatprotection` do mundo; `isreturner`, `showrewardnews`, `loginemail`, `returnernotification` e `charactertradepayments` da sessão; o status `frozen` é tratado e `premiumuntil` ausente não quebra mais o login. `istournamentworld` **não** existe no `client.exe` 15.40 (procurado em ASCII e UTF-16): saiu do cliente e do site. O site manda `restrictedstore=false`, `session.loginemail`, `session.charactertradepayments` e `frozen` para conta congelada só na economia (banimento continua `suspended`). |
| 01-7 | feito em 2026-12-18 (offline; Canary compilado) | O `0x0A` leva o SO oficial (5 Windows e Linux, 6 Mac, `ASSUMED(15.40)`); o cliente não se apresenta mais pelo SO 10 a 12. Depois do `0x17` manda uma vez o hello `0x32` opcode 0 "OTCR"; o Canary responde `0x43` + `0x32` opcode 0, marca `client.otcr` e reenvia o visual OTCR das criaturas já na tela (`resendOTCRVisibleData`). Extended opcodes mandados antes da liberação (o idioma no `onGameStart`) esperam numa fila de até 32. `setCustomOs(-1)` não vira mais 65535 (`OsTypes.None = 0`). No Canary, `Player.isUsingOtClient`, `isUsingOTCR`, `BD.isWindowClient`, o calendário, o Daily Reward e o Task Board (`api.isOtClient`) passaram a `client.otcr`; espectador de livestream só liga o OTCR se o transmissor for OTCR. Ficou: `modules/gamelib/protocollogin.lua` (sem uso, 01-16) ainda chama `g_game.getOs`. |
| 01-13 | feito em 2026-12-18 (offline; Canary compilado) | Janelas novas pelos QML oficiais (`logindialogs.lua`/`.otui`, textos do `client.en.qm`): Two-Factor Authentication, Two-Factor Email Code Authentication (com Resend), Device Verification Code Required e Login Confirmation (Primary Email, Secondary Email, SMS), com a caixa Trusted Device. O cliente guarda só o `trusteddevicetoken`, cifrado, por servidor e e-mail; a senha nunca. Banco: migração 67 (`account_trusted_devices`). Site: `TrustedDevices`, `Models/TrustedDevice` (30 dias), `TwoFactor::hasPendingEmailCode`; os aparelhos confiáveis são esquecidos ao ligar ou desligar a 2FA e ao trocar ou recuperar a senha. `LoginDetector::needsDeviceVerification` fica desligado por padrão (`OT_DEVICE_VERIFICATION`). **O site não pede Login Confirmation**: a regra de quando pedir não está em fonte oficial (o cliente já trata a resposta). `ASSUMED(15.40)`: `errorCode` 6, a marca `deviceverification`, `session.trusteddevicetoken` e a chave `sms`. |
| 01-14 | parcial: feito em 2026-12-18 (offline; Canary compilado) | **Main Character Change**: janela pelo `MainCharacterChangeDialog.qml` (0xE1 tipo 4, ver 07-6), oferta nova no Canary ("Main Character Change", id 65005, 250 coins, `ASSUMED(15.40)`) que grava `character_options.main`. **About**: o botão Info da página Help abre a janela do `AboutDialog.qml` (TibiaMainDialog 250 px) com os dados deste cliente, sem o copyright da CipSoft nem as licenças do Qt. **Crash Report**: módulo novo `client_crashreport` mostra o Error Report (`CrashReportDialog.qml`) quando o `crashreport.log` cresceu e grava `crashreport-<data>.txt` na pasta de gravação. **Adiado:** o envio do relatório (o oficial manda a tibia.com; o site local não tem rota). As últimas mensagens de log da sessão que caiu se perdem (o log é recriado a cada abertura). |

## Situação depois da Fase 4 (2026-12-18)

A Fase 4 do [roteiro da auditoria](README.md) (seção 5, "visual e design system", só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase4_*` com jogador e pacotes simulados, mais as anteriores, e capturas antes e depois de cada tela). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Roteiro em jogo: "Resultado da Fase 4" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 4 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-17 | parcial: feito em 2026-12-18 (offline) | Janela mínima e inicial de 1020 x 650 (`clientMinWidth`/`clientMinHeight` do `TibiaStyle.qml`); fundo só com a imagem (saíram o `UIParticles` e o laço de efeitos); texto da build em `TibiaTextWhite`. **Adiado:** a caixa "Please Wait" / "Loading game files" do `clientwindow.qml`: os arquivos do jogo são lidos de uma vez pelo `game_things`, sem desenhar a tela no meio; pede carga assíncrona. |
| 01-18 | feito em 2026-12-18 (offline) | O `default_info` virou um item só: título "Hint" (`hint_area_title`) e o texto `default_hint` do `client.en.qm`; saíram a dica com o link do github do mehah e a imagem `randomhint.png`. Tradução pt em `data/locales/pt.lua`. |

## Situação depois da Fase 5 (2026-12-18)

A Fase 5 do [roteiro da auditoria](README.md) (seção 5, "otimizações e limpeza", mais as traduções da Fase 4; só cliente) foi aplicada em 2026-12-18: compilada (`tools\build_local.cmd`) e testada **offline** (suítes `fase5_*` e as anteriores). **Nada foi testado em jogo**, e o `otclient.exe` novo ainda não foi instalado na raiz. Arquivo sem uso foi movido para `D:\OT SERVER\backup\fase5-2026-12-18` (listas `LISTA-*.md`). Roteiro em jogo: "Resultado da Fase 5" no [README](README.md). O achado continua na tabela de achados, com a marca da Fase 5 na coluna "O quê".

| Id | Situação | O que mudou ou o motivo |
|---|---|---|
| 01-16 | feito em 2026-12-18 (offline) | Saíram o 0x11 (`parseUpdateNeeded`, `processUpdateNeeded`, `onGameUpdateNeeded` do `characterlist.lua`) e o `modules/gamelib/protocollogin.lua` (no backup). A 7171 do `entergame.lua` já tinha saído na Fase 1. |
| 01-22 | feito em 2026-12-18 (offline) | `login-e-conta/analise.md`: "Connect Using DDoS Protection" existe só como texto no `client.en.qm`, sem tela no QML extraído; fica fora. |
| 16-12 (entrada) | parcial: feito em 2026-12-18 (offline) | Confirmado o estado 2 do Daily Reward na lista de personagens (ordem do enum `DailyRewardState` no `client.exe`, `TibiaDailyRewardStatus.qml` e `client.en.qm`). Os do login, criar conta, criar personagem e escolha de mundo ficam: pedem tráfego oficial. |

## 1. Resumo

Os pacotes binários de entrada no jogo estão certos. Conferi com o `.txt` oficial os pacotes 0x0A LOGIN, 0x17, 0x16, 0x14 e 0x1F, e os campos e tipos batem. Os problemas estão em três lugares:

- **Login web (HTTP/JSON).** Há dois defeitos que podem fechar o cliente:
  - uso de memória já liberada na tarefa assíncrona;
  - exceção não tratada quando o JSON traz `errorCode` que não é número.

  Há também falhas menores:
  - o `requestId` é sempre 1;
  - quando o HTTPS falha, o cliente tenta de novo em HTTP aberto;
  - o certificado não é verificado;
  - faltam chaves do pedido oficial;
  - vários campos da resposta são ignorados.
- **Identificação como OTClient (SO 10/11/12).** Isso faz o Canary ligar extensões fora do protocolo oficial (opcode 0x43 e campos extras).
- **Janelas oficiais ausentes.** Faltam Welcome, Login Confirmation, 2FA por e-mail, Main Character Change, About e Crash Report.

Também sobram ramos de versão antiga: login binário pela porta 7171 e opcode 0x11.

Números da verificação:

- **22 confirmados**: um deles com detalhe corrigido (01-7) e outro promovido de "verificar" para confirmado (01-27).
- **0 refutados.**
- **1 incerto**: 01-19.
- **4 itens de teste ou suposição**, que procedem.
- **1 achado novo**: N-1.

## 2. Cobertura

| Item oficial | Estado | OTClient | Nota |
|---|---|---|---|
| 0x0A LOGIN (cliente → servidor) | parcial | `src/client/protocolgamesend.cpp:59-113` | Ordem e tipos batem com o ramo `r1 != 4` do `.txt`. Divergências: SO 10/11/12; texto de versão "1540"; u8 de preview fixo em 0; dado Lua extra opcional dentro do RSA. |
| 0x0B SECONDARYLOGIN (cliente → servidor) | falta | (não existe) | O Canary também não usa. |
| 0x0F ENTERWORLD | completo | `src/client/protocolgamesend.cpp:115-120` | Só o opcode. |
| 0x14 QUITGAME | completo | `src/client/protocolgamesend.cpp:122-127` | Só o opcode. |
| 0x0A PENDINGSTATEENTERED (servidor → cliente) | completo | `src/client/protocolgameparse.cpp:87-89, 785-789` | |
| 0x0B READYFORSECONDARYCONNECTION | existe sem uso | `src/client/protocolgameparse.cpp:1215-1219` | Lê a string16 e a descarta. |
| 0x0F WORLDENTERED | completo | `src/client/protocolgameparse.cpp:791-799` | |
| 0x14 LOGINERROR | completo | `src/client/protocolgameparse.cpp:1237-1244` | O u8 só é lido se houver bytes, porque o Canary manda o pacote sem ele. O título "Sorry" está certo. |
| 0x15 LOGINADVICE | completo | `src/client/protocolgameparse.cpp:1246-1250`; `modules/game_interface/gameinterface.lua:408-410` | |
| 0x16 LOGINWAIT | completo | `src/client/protocolgameparse.cpp:1252-1258`; `modules/client_entergame/characterlist.lua:502-512` | string16 + u8, conferido. |
| 0x17 LOGINSUCCESS | completo | `src/client/protocolgameparse.cpp:711-746` | u32, u16, 3 doubles, 2 bools, string16, u16 e u8, conferido com o `.txt`. |
| 0x18 SESSIONENDINFORMATION | parcial | `src/client/protocolgameparse.cpp:1260-1264`; `modules/client_entergame/characterlist.lua:524-527` | O motivo é ignorado. |
| 0x1F LOGINCHALLENGE | completo | `src/client/protocolgameparse.cpp:1269-1277` | Funciona, mas o pulo fixo de 1 byte depende do enquadramento do Canary. |
| 0x11 UpdateNeeded | com erro | `src/client/protocolcodes.h:52`; `src/client/protocolgameparse.cpp:99-101` | Não existe na lista oficial. |
| Login web (HTTP/JSON) | com erro | `src/framework/net/httplogin.cpp:220-498`; `modules/client_entergame/entergame.lua:625-799` | Ver os achados 01-1 a 01-6 e 01-27. |
| Criação de conta e de personagem (web) | completo | `modules/client_entergame/createAccount.lua`, `modules/client_entergame/createcharacter.lua` | Chaves oficiais; ainda há suposições ASSUMED(15.40) abertas. |
| Tela de login (`gamewindow.qml` loginMask) | parcial | `modules/client_entergame/entergame.otui`, `entergame.lua` | Senha sem o limite de 29 caracteres. Extras: Auto login, Server/Port/HTTP. Remember Email também grava a senha. |
| Painel Welcome (`showCreateAccountOption`) | falta | (não existe) | `gamewindow.qml:464-530` |
| Barra inferior (Hint, Calendário, Boosted) | parcial | `modules/client_bottommenu/bottommenu.lua:26-40` | A dica não é a oficial. |
| `CharacterSelection.qml` | completo | `characterlist.otui/.lua` | Só testado offline. |
| `WorldSelection.qml` | completo | `worldselection.lua/.otui` | |
| `CreateAccountDialog.qml` | parcial | `createAccount.lua/.otui` | Sem o estágio RecaptchaV2. |
| `CreateCharacterDialog.qml` | parcial | `createcharacter.lua/.otui` | Play Tutorial fixo em "No". |
| `VocationSelectionPopup.qml` | verificar | `modules/game_tutorial/` | Ver na auditoria do tutorial. |
| `TwoFactorTextEnterDialog.qml` | parcial | `entergame.lua:994-1034` | Só o token do app. |
| `LoginConfirmationCodeEnterDialog.qml` | falta | (não existe) | |
| `CloudflareChallengeDialog.qml` | falta | (não existe) | Não se aplica: exige navegador embutido. |
| `massloginwidget.qml` | falta | (não existe) | Ferramenta interna da CipSoft; não se aplica. |
| `NewsDialog.qml` (Compendium) | verificar | `modules/game_compendium/` | Ver em outra área. |
| `WaitDialog.qml` | completo | `waitinglist.otui`; `characterlist.lua:438-512` | |
| `AboutDialog.qml` | falta | (não existe) | |
| `CrashReportDialog.qml` | falta | Só o crash handler em C++ | |
| `MainCharacterChangeDialog.qml` | falta | (não existe) | |
| `clientwindow.qml` | parcial | `modules/startup/startup.lua:16`, `modules/client_background/` | Altura mínima 644 em vez de 650; sem a caixa "Please Wait". |
| Lista de servidores (`client_serverlist`, `Servers_init`) | verificar | `modules/client_serverlist/serverlist.lua`, `init.lua:68-95` | Não existe no oficial. Ver N-1. |

## 3. Achados confirmados

| Id | Tipo | O quê | Evidência oficial | Evidência OTClient | Sev. | Esforço | Servidor? |
|---|---|---|---|---|---|---|---|
| 01-1 | erro | LoginHttp usa `this` cru na tarefa assíncrona: pode usar memória já liberada **[Fase 1: corrigido em 2026-12-17 (offline)]** | n/a (robustez) | `src/framework/net/httplogin.cpp:225-277`; `modules/client_entergame/entergame.lua:685-686`; `src/framework/luafunctions.cpp:210-212` | alta | P | não |
| 01-27 | erro | `errorCode` que não é inteiro lança exceção na thread do pool e fecha o cliente **[Fase 1: corrigido em 2026-12-17 (offline)]** | n/a | `src/framework/net/httplogin.cpp:476-479`; `src/framework/util/BS_thread_pool.hpp:937` | média | P | sim (gatilho) |
| 01-4 | erro | Se o HTTPS falha, a senha é reenviada em HTTP aberto; o certificado não é verificado **[Fase 1: corrigido em 2026-12-17 (offline)]** | O oficial usa só HTTPS | `src/framework/net/httplogin.cpp:228-234, 383-385` | média | P | não |
| 01-2 | erro | `requestId = math.random(1)` vale sempre 1, e `randomseed` é refeito a cada login **[Fase 1: corrigido em 2026-12-17 (offline)]** **[Fase 2: refutado, já feito na Fase 1]** | n/a | `modules/client_entergame/entergame.lua:682-683` | média | P | não |
| 01-11 | divergente | "Remember Email" grava também a senha (cifra reversível) **[Fase 2: feito em 2026-12-18 (offline)]** | `gamewindow.qml` (`remember_email`) | `modules/client_entergame/entergame.lua:169-180, 312-331` | média | P | não |
| 01-5 | divergente | O pedido de login web não leva `clienttype`, `clientversion`, `operatingsystem` e `assetversion`; `stayloggedin` vai sempre `true` **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `docs/funcionalidades/login-e-conta/analise.md` 2.2 (chaves do client.exe) | `src/framework/net/httplogin.cpp:387-397, 432-441` | média | P | sim |
| 01-6 | falta | Campos da resposta ignorados: `tutorial`, `isreturner`, `charactertradepayments`, `showrewardnews`, `location`, `ismale` etc. **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `analise.md` 2.2 | `modules/client_entergame/entergame.lua:725-786` | média | M | sim |
| 01-7 | divergente | SO 10/11/12 liga no Canary o 0x43, `isOTCR` e campos extras **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `0x0A_LOGIN.txt` r1; lista oficial sem 0x43 | `src/client/game.cpp:1752-1764`; `src/client/const.h:27-33`; `src/client/protocolgameparse.cpp:6662-6674` | média | M | sim |
| 01-3 | erro | `previewState` lido de `world.previewstate` (campo que não existe): o sufixo ", Preview" nunca aparece **[Fase 2: parcial, feito em 2026-12-18 (offline)]** | `analise.md` 2.2 (`previewstate`) | `modules/client_entergame/entergame.lua:731, 755, 196` | baixa | P | não |
| 01-8 | divergente | 0x0A envia o texto de versão "1540" e o u8 de preview fixo em 0 | `0x0A_LOGIN.txt` r4/r6 | `src/client/protocolgamesend.cpp:69-73` | baixa | P | não |
| 01-9 | existe sem uso | 0x0B é lido e descartado; o 0x0B SECONDARYLOGIN não existe | `0x0B_READYFORSECONDARYCONNECTION.txt`, `0x0B_SECONDARYLOGIN.txt` | `src/client/protocolgameparse.cpp:1215-1219` | baixa | G | sim |
| 01-10 | falta | 0x18: o motivo é ignorado | `0x18_SESSIONENDINFORMATION.txt` (u8) | `modules/client_entergame/characterlist.lua:524-527` | baixa | M | não |
| 01-12 | falta | Não há o painel Welcome (Login / or / Create Account) **[Fase 2: feito em 2026-12-18 (offline)]** | `gamewindow.qml:464-530` | `modules/client_entergame/entergame.otui` | baixa | P | não |
| 01-13 | falta | Não há Login Confirmation nem 2FA por e-mail ou Trusted Device **[Fase 3, parte 2: feito em 2026-12-18 (offline; Canary compilado)]** | `LoginConfirmationCodeEnterDialog.qml`, `TwoFactorTextEnterDialog.qml` | `modules/client_entergame/entergame.lua:110-131, 994-1034` | baixa | M | sim |
| 01-14 | falta | Faltam Main Character Change, About e Crash Report **[Fase 3, parte 2: parcial: feito em 2026-12-18 (offline; Canary compilado)]** | `MainCharacterChangeDialog.qml`, `AboutDialog.qml`, `CrashReportDialog.qml` | grep sem resultado em `modules` | baixa | M | sim |
| 01-15 | divergente | Sem o estágio RecaptchaV2; Play Tutorial fixo em "No" | `CreateAccountDialog.qml`, `CreateCharacterDialog.qml` | `createAccount.lua:3`; `createcharacter.lua:198-201` | baixa | G | sim |
| 01-16 | melhoria | Restos de versão antiga: `clientVersion >= 1281`, porta 7171 com ProtocolLogin, 0x11 UpdateNeeded **[Fase 1: parcial, ver a seção Situação]** **[Fase 5: feito em 2026-12-18 (offline)]** | Lista oficial sem 0x11; `docs/referencia/versao-unica.md` | `modules/client_entergame/entergame.lua:822, 841-880`; `modules/client_assets/client_assets.lua:1477`; `src/client/protocolcodes.h:52` | baixa | M | não |
| 01-17 | divergente | Janela: mínimo 1020x644 (oficial 1020x650), sem a caixa "Please Wait" e com partículas no fundo **[Fase 4: parcial: feito em 2026-12-18 (offline)]** | `TibiaStyle.qml:241-242`; `clientwindow.qml` | `modules/startup/startup.lua:16`; `modules/client_background/background.lua` | baixa | P | não |
| 01-18 | divergente | A dica da tela inicial é um texto próprio com link para a wiki do mehah **[Fase 4: feito em 2026-12-18 (offline)]** | `gamewindow.qml` (`hint_area_title`, `default_hint`) | `modules/client_bottommenu/bottommenu.lua:28-38` | baixa | P | não |
| 01-20 | melhoria | `skipBytes(1)` fixo no 0x1F; o loadBox é recriado à toa; o `assert` do RSA some no build Release | `0x1F_LOGINCHALLENGE.txt` (só u32 e u8) | `src/client/protocolgameparse.cpp:1269-1277`; `src/client/protocolgamesend.cpp:99-101`; `entergame.lua:706-718` | baixa | P | não |
| 01-21 | melhoria | Senha sem limite de 29 caracteres; `safeDecrypt` duplicada; `ServerList.load` usa a global `httpLogin`, que não existe **[Fase 2: feito em 2026-12-18 (offline)]** | `TibiaStyle.qml:244` (`passwordLength: 29`) | `modules/client_entergame/entergame.otui:53-58`; `modules/client_serverlist/serverlist.lua:3, 48-51` | baixa | P | não |
| 01-22 | divergente | `analise.md` cita "Connect Using DDoS Protection", que não existe em `CharacterSelection.qml` **[Fase 5: feito em 2026-12-18 (offline)]** | grep "ddos" em `CharacterSelection.qml`: nada | `docs/funcionalidades/login-e-conta/analise.md:121` | baixa | P | não |
| N-1 | erro (NOVO) | Na primeira execução, a porta padrão 7171 e o exemplo `ip.net` do `Servers_init` levam ao login binário (ProtocolLogin), que não existe na 15.40 **[Fase 1: corrigido em 2026-12-17 (offline)]** | 15.40 só tem login web | `modules/client_entergame/entergame.lua:290-292, 337-345, 841`; `init.lua:68-95` | média | P | não |

Correções aos detalhes do auditor:

- **01-7.** O auditor disse que a string de shader de item vai "sem condição". No Canary, `protocolgame.cpp:~792-794`, ela vai com a condição `isOTCR`, mas sem conferir se a feature `GameItemShader` (101) está ligada. Hoje a lista `OTCRFeatures` do `config.lua` (linhas 693-702) liga a 101, e o OTC lê a string. Se alguém tirar a 101 dessa lista, o servidor continua mandando a string, o OTC deixa de lê-la e os pacotes de item se desalinham.
- **01-21.** `ServerList.load` é chamado em `serverlist.lua:34`. A global `httpLogin` vale `nil`, e por isso todo servidor carregado fica com HTTP = false.
- **01-27.** Foi promovido de "verificar" para confirmado. O worker do BS::thread_pool 4.1 chama `task()` sem try/catch (`BS_thread_pool.hpp:937`). Uma exceção que escapa da tarefa derruba o processo (`std::terminate`).

### Detalhe dos achados mais graves

**01-1 (alta).** `LoginHttp::httpLogin` agenda a tarefa no `g_asyncDispatcher` capturando `[this]` e, depois, outra no `g_dispatcher`, também com `[this]`. Nenhuma delas guarda o `shared_ptr`. No Lua, o objeto é local (`local http = LoginHttp.create()`) e fica sem referência assim que `tryHttpLogin` retorna. Se o coletor de lixo rodar antes da resposta (servidor lento, ou HTTPS que dá timeout e cai no HTTP), a tarefa grava em `errorMessage`, `session` e `characters` de um objeto já liberado. Ela lê até o próprio `cancelled`, que é membro do objeto. `cancel()` existe (`httplogin.h:54`), mas não está exposto ao Lua.

Correção: capturar `self = static_self_cast<LoginHttp>()` nas duas lambdas, ou guardar o objeto em `G.loginHttp`. Também expor `cancel` ao Lua e chamá-lo no Cancel do loadBox.

**01-27 (média).** Se o site mandar `errorCode` como texto ou `null`, `responseJson["errorCode"].get<int>()` lança `type_error` fora de try. Como a tarefa roda na thread do pool, o cliente fecha. O gatilho depende do servidor web, mas o efeito é um fechamento sem mensagem.

Correção: usar `value("errorCode", 0)` com `is_number_integer()`, ou envolver o parse em try.

**01-4 (média).** Com a caixa HTTP desmarcada, a falha do HTTPS (ou um status diferente de 200) repete o pedido em HTTP aberto, no mesmo host e na mesma porta, com e-mail, senha e token. Além disso, `enable_server_certificate_verification(false)` e `enable_server_hostname_verification(false)` deixam o HTTPS aberto a interceptação.

Correção: só cair no HTTP quando a caixa estiver marcada, e ligar a verificação usando o `cacert.pem` que já é carregado.

**01-2 (média).** `math.random(1)` devolve sempre 1. Uma resposta atrasada de um pedido cancelado é aceita pelo pedido seguinte, que pode abrir a lista ou o erro de outra tentativa. Além disso, `math.randomseed(os.time())` reinicia o gerador global a cada login.

Correção: usar um contador crescente.

**01-11 (média).** O oficial guarda só o e-mail. O OTC grava conta e senha com `g_crypt.encrypt` em `g_settings` e na lista de servidores. A cifra depende só da máquina, então pode ser desfeita por quem tem acesso ao PC.

Correção: guardar só o e-mail. A senha fica apenas para o Auto login, que não é oficial, e com aviso.

**01-5, 01-6 (média, dependem do servidor).** Correção: acrescentar ao pedido as chaves oficiais e mandar `stayloggedin` a partir de `G.stayLogged`. Na resposta, ler pelo menos estes campos:

- `tutorial` e `ismale`, do personagem;
- `charactertradepayments`, que abre o diálogo do Character Auction;
- `isreturner` e `showrewardnews`, da sessão;
- `restrictedstore` e `istournamentworld`, do mundo (na Fase 3, parte 2, viu-se que `istournamentworld` não existe no `client.exe` 15.40; só `restrictedstore` foi feito).

Antes, conferir o que o site local manda.

**01-7 (média, depende do servidor).** Decisão de projeto. Uma opção é ficar com o protocolo oficial puro: SO oficial, sem 0x43 e sem campos extras. Isso exige também ajustar o Canary, porque `operatingSystem <= CLIENTOS_OTCLIENT_MAC` define o checksum por sequência (`protocolgame.cpp:1286`). A outra opção é manter as extensões e documentar cada campo extra e a lista de features de que ele depende.

**N-1 (média, NOVO).** Na primeira execução, sem `host` e `port` salvos, a porta padrão é 7171 (`entergame.lua:290-292`). O `Servers_init` tem duas entradas, e o servidor padrão vem de `next(Servers_init)`, cuja ordem não é definida. Se sair o exemplo `ip.net` (porta 7171, `httpLogin = false`), `doLogin` usa o `ProtocolLogin` binário, que não existe na 15.40.

Correção: remover o exemplo `ip.net`, fixar a porta padrão do login web e apagar o ramo 7171/ProtocolLogin (junto com 01-16).

## 4. Incertos (o que falta para confirmar)

- **01-19: um segundo 0x16 abre outra janela de espera sem fechar a primeira.** O código de `onLoginWait` (`modules/client_entergame/characterlist.lua:502-512`) de fato não confere se já existe uma janela. Mas o Canary manda um 0x16 e desconecta, e o novo login só sai depois que `resendWait` destrói a janela. O cenário exige dois 0x16 na mesma conexão. Falta saber se o servidor oficial faz isso. Para proteger, basta destruir a janela e os eventos anteriores no início de `onLoginWait`.
- **01-8 (parte oficial).** Falta saber qual é exatamente o texto de versão (r4) e o valor de r6 no oficial. Precisa de captura de tráfego real ou de seguir a função `addr_140653ff0`.
- **01-9 e 01-10.** Falta saber o que o oficial faz com a segunda conexão e qual mensagem mostra para cada motivo do 0x18. As funções `addr_14066d840`, `addr_140684230` e quem lê o campo `+0x18` ainda não foram decompiladas.
- **`data/images/background.png` é o `title.jpg` do rcc?** Falta comparar pixel a pixel.

## 5. Refutados

Nenhum achado foi refutado. O único detalhe errado, a string de shader enviada "sem condição", foi corrigido na seção 3 (01-7).

## 6. Testes pendentes em jogo

- **01-23.** Roteiro completo de `docs/funcionalidades/login-e-conta/roteiro-teste.md` com o site e o Canary: Login, Select Character, Create Character e Start Your Journey. Até agora só a suíte offline `charlist` foi rodada.
- **01-24.** Fila 0x16 (WaitDialog e reenvio), erro 0x14 "Sorry" e aviso 0x15 com o servidor real.
- **01-25.** Aviso de Caps Lock no Linux e no macOS: não foi compilado nem testado.
- **01-26.** Suposições ASSUMED(15.40) abertas:
  - `Type`/`type` do checkpassword;
  - valores de `OperatingSystem`;
  - login automático depois de criar conta;
  - serviço fechado;
  - resposta do createCharacter;
  - `dailyrewardstate 2`;
  - texto de mundo sem BattlEye.

  Confirmar com o Ghidra ou com tráfego real.
- **Depois de corrigir 01-1, 01-2 e 01-27:**
  - login com o servidor web lento (Cancel e nova tentativa);
  - resposta com `errorCode` em texto;
  - HTTPS indisponível com a caixa HTTP desmarcada.
- **Depois de corrigir N-1 e 01-16:** primeira execução com `config.otml` vazio deve cair no login web.
