---
tipo: funcionalidade
status: vivo
area: denuncias
versao: "15.40"
---

# Menus de clique, inspect e denúncias: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Menus de clique direito e janela de inspect (2026-11-30)

- Refeitos pelos prints (próprio personagem, jogador, NPC, monstro e Inspect Character); detalhes em
  `docs/referencia/interface.md`. Textos novos traduzidos em `data/locales/pt.lua` (Latin-1).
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

