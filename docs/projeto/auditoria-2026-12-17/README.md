---
tipo: analise
status: ponto-no-tempo
area: auditoria-1540
versao: "15.40"
---

# Auditoria completa 2026-12-17: o que falta no OTClient 15.40

Quando foi escrita, só análise: nenhum código foi alterado. **Atualização 2026-12-18:** as Fases 1 e 2 do roteiro (seção 5), as duas partes da Fase 3 (protocolo e pendências; sistemas, cliente e Canary juntos) a Fase 4 (visual e design system, só cliente) e a Fase 5 (otimizações e limpeza, mais as traduções da Fase 4, só cliente) foram aplicadas; a situação de cada id está nas tabelas das fases, em "Resultado da Fase 1" a "Resultado da Fase 5" e nas seções "Situação depois da Fase N" de cada documento de área. Tudo foi conferido lendo o código do OTClient (e do Canary local, quando o assunto é o servidor) e as fontes oficiais: os pacotes tirados do `client.exe` (`D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540`, `.txt`, `.json` e decompilado), o QML extraído (`...\recursos-exe-1540\qml`) e os textos do `client.en.qm`. **Nada foi testado em jogo.**

Cada área tem seu documento, com cobertura item a item, tabela de achados (id, tipo, evidência oficial, evidência no OTClient, severidade, esforço, se depende do servidor), incertos, refutados e testes pendentes. Este índice junta tudo e propõe a ordem de correção.

## 1. Números gerais

**Verificação dos achados:** 366 confirmados, 0 refutados, 39 incertos e 23 achados novos, encontrados na própria verificação. Nenhum achado dos auditores caiu. Alguns tiveram a severidade, a linha citada ou um detalhe corrigido, e isso está anotado em cada documento.

**Achados nas tabelas** (377 linhas, contando os novos, os testes pendentes e as suposições que procedem):

| Tipo | Qtd. | | Severidade | Qtd. |
|---|---|---|---|---|
| Divergente do oficial | 108 | | Alta | 37 |
| Erro | 83 | | Média | 144 |
| Falta | 76 | | Baixa | 196 |
| Existe, mas não é usado | 33 | | | |
| Melhoria | 32 | | | |
| Otimização | 21 | | | |
| Teste pendente | 12 | | | |
| Suposição sem marcador ou a confirmar | 9 | | | |
| Outros (nota, verificar) | 3 | | | |

Mais 8 lacunas (L-1 a L-8) em [17-lacunas](17-lacunas.md).

**Cobertura dos pacotes oficiais** (linhas de pacote nas tabelas de cobertura; uma linha pode juntar vários opcodes, como "0x65 a 0x68", e alguns opcodes aparecem em duas áreas, como 0xC2 e 0x2B):

| Estado | Linhas |
|---|---|
| Completo (bytes iguais ao oficial) | 175 |
| Parcial (lê certo, mas descarta ou não usa parte) | 36 |
| Com erro (bytes ou sentido errados) | 51 |
| Falta (sem leitor ou sem envio) | 40 |
| Existe, mas não é usado | 14 |
| Verificar (fonte oficial incompleta) | 20 |

Telas (QML) nas mesmas tabelas: 76 completas, 121 parciais, 18 com erro, 30 faltando, 7 sem uso e 26 a verificar.

## 2. Áreas

Colunas: C = confirmados, I = incertos, N = novos; A/M/B = achados de severidade alta, média e baixa; pacotes = completos / parciais / com erro / faltando.

| Área | C | I | N | A/M/B | Pacotes | Estado em uma frase |
|---|---|---|---|---|---|---|
| [01 Login, conta, mundo e personagem](01-login-conta.md) | 22 | 1 | 1 | 1/8/14 | 9/2/1/1 | Pacotes binários certos. O login web pode fechar o cliente (memória liberada, exceção na thread) e reenvia a senha em HTTP. Faltam Welcome, Login Confirmation, 2FA por e-mail, About e Crash Report. |
| [02 Mapa, criaturas e renderização](02-mapa-criaturas-render.md) | 19 | 3 | 1 | 5/6/9 | 16/1/1/5 | Mapa e movimento batem. O 0x83 desalinha com id inválido, há crash por ponteiro nulo em `getCreature`, opcode sem `case` descarta a mensagem e o pódio de monstro (0xC2/0x9F) não existe. |
| [03 Jogador: status, outfit, bênçãos, inspeção](03-jogador-status-outfit.md) | 26 | 0 | 1 | 3/12/12 | 14/3/6/1 | 0xEE lê u64 onde o oficial tem s32, o 0xC8 de pódio desalinha e o Outfit Memorial (0xB0) não tem leitor. Blessings com textos e ícones próprios; PremiumPanel não existe. |
| [04 Containers, Stash, Locker, Quick Loot](04-containers-depot.md) | 23 | 6 | 1 | 1/7/15 | 14/3/3/0 | Containers e Locker estão perto do oficial. O Manage Containers abre a coluna trocada, o 0xF3 sai com layout errado e o Quick Loot não tem Quivers, Fist nem o "Loot" de um item. |
| [05 Chat, NPC, troca, VIP e amigos](05-chat-npc-social.md) | 21 | 1 | 1 | 2/8/11 | 12/2/5/6 | Console e NPC estão bem. O sistema de amigos e a mensagem da guild não têm protocolo, o 0xCA do Exiva perde nomes, GREET não é enviado e 0xAB/0xAC saem sem o u16. |
| [06 Market](06-market.md) | 20 | 1 | 3 | 3/8/12 | 7/1/1/2 | Janela refeita pelo QML e bytes certos, mas o estado das respostas falha: My Offers apaga a oferta, a lista vazia deixa dados velhos e o tier do 0xF9 é ignorado. O 0xF7 do servidor não tem `case`. |
| [07 Store, Character Auction, coins, Hireling](07-store-auction.md) | 29 | 1 | 1 | 6/9/12 | 8/1/6/6 | Fluxo completo, protocolo frágil: 0xFB e 0xF2 leem bytes a mais e, com o Canary, o saldo de coins nunca é gravado. Faltam Transaction Details oficial, nome de hireling e World Transfer. |
| [08 Cyclopedia, Bestiary, Highscores, mapa](08-cyclopedia-bestiary.md) | 28 | 2 | 1 | 4/15/9 | 18/8/9/1 | Funciona porque o Canary manda o mesmo layout que o cliente lê, mas 0xD6, 0xD7, 0xD8, 0xB1, 0xDA e 0xE4 diferem do oficial. O Cyclopedia Map não tem exploração nem raids (0xDD/0xDB). |
| [09 Forge, Imbuement, Roda, Proficiência](09-forge-imbue-roda-proficiencia.md) | 23 | 2 | 2 | 3/8/10 | 18/2/5/0 | 0x86 e 0x87 da Forge no formato antigo, 0xC0 sem o u16 (o histórico não pagina). A Roda de outro jogador não tem título nem trava. |
| [10 Prey, Task Board, Quest Log, Daily Reward, Calendário](10-prey-tasks-quests-recompensas.md) | 20 | 1 | 2 | 0/5/17 | 16/1/1/1 | Bytes quase todos certos. O 0xE3 não tem leitor, o 0xED sai sem o u8 e o Quest Log perde ocultar e fixar. Prey sem documento nem teste em jogo. |
| [11 Party, Team Finder, Battle List, PvP](11-party-combate-pvp.md) | 26 | 5 | 2 | 4/14/10 | 13/2/3/1 | 0x2B, 0xA3 e 0x2C diferentes do oficial (cliente e Canary), os botões de PvP não seguem o 0xA7 e faltam tooltips e atalhos de combate. Há erros de pacote no Canary. |
| [12 Barras de ação, magias, cooldowns, mira](12-actionbar-magias-hotkeys.md) | 17 | 1 | 3 | 0/7/11 | 3/2/2/0 | Bytes certos. O 0x5E e o 0x9F são mal usados, a Spell List tem 7 magias que não existem e nomes de grupo crus, e o byte de mira do TALK está sem `ASSUMED`. |
| [13 Opções, som, capturas, analisadores](13-opcoes-som-analisadores.md) | 23 | 1 | 1 | 3/11/10 | 5/1/3/1 | Páginas novas bem feitas, mas faltam Basic e Help, o Cancel não desfaz e o Clear Cache apaga tudo. O 0xAF é descartado (Raw XP = XP) e o 0xCC está no formato antigo. |
| [14 Diálogos, avisos, tutorial, denúncias](14-outros-dialogos-tutorial.md) | 24 | 3 | 0 | 1/9/14 | 12/3/2/6 | Falta a janela genérica do 0xED (mensagens se perdem). Também faltam Customise Podium, GATHER_ALL, Player Guide, Lens Help e partes do tutorial. A modal e os Info Banners diferem do oficial. |
| [15 Design system e componentes](15-design-system-componentes.md) | 20 | 6 | 2 | 0/8/14 | (sem pacotes) | Tokens e cerca de 70 componentes `Tibia*` certos. Tooltip, arrasto de diálogo, menu de contexto, rolagem e checkbox ainda diferem; não há elide por largura; 111 `Label` antigos. |
| [16 Motor, código geral, otimizações](16-motor-codigo-otimizacao.md) | 25 | 5 | 1 | 1/9/16 | 8/4/3/9 | Opcode desconhecido descarta a mensagem e 0xC2, 0xF7, 0xC9, 0xE3 e 0xBC não têm leitor. Bindings 0xCA/0xE8 com o sentido antigo, timers e AutoStat gastam à toa, sobram restos de versão. |
| [17 Lacunas entre áreas](17-lacunas.md) | 8 lacunas | 4 verificar | | | 2/0/0/0 | Só 0xA9 e 0x8C ficaram sem área (os dois completos). Faltam o destaque do botão da Store, o Escape no login e o pulso do Calendário. |

## 3. Erros que desalinham o protocolo

Bytes ou opcodes que não batem com o oficial. "Hoje" quer dizer com o Canary local.

### 3.1 Servidor para cliente: o cliente lê errado

| Id | Pacote | O quê | Hoje |
|---|---|---|---|
| [02-6](02-mapa-criaturas-render.md), [16-6](16-motor-codigo-otimizacao.md), [16-7](16-motor-codigo-otimizacao.md) | vários | Opcode sem `case` cai no `default`, que descarta o resto da mensagem. Sem leitor: 0x01, 0x02, 0x03, 0x04, 0x05, 0xAE, 0xBC, 0xC2, 0xC9, 0xE3, 0xF7 ([05-2](05-chat-npc-social.md), [10-1](10-prey-tasks-quests-recompensas.md), [11-5](11-party-combate-pvp.md), [14-10](14-outros-dialogos-tutorial.md), [06-5](06-market.md)). | **corrigido em 2026-12-17 (offline)**, menos o 0xC2 (ver a linha seguinte) |
| [02-4](02-mapa-criaturas-render.md), [16-1](16-motor-codigo-otimizacao.md) | 0xC2 | Pódio de monstro sem leitor nem janela; o 0x9F também não é enviado. | **feito em 2026-12-18 (offline; Canary compilado)**: leitor do 0xC2, janela Configure Podium (`game_creaturepodium`) e envio do 0x9F; Canary com a contagem certa (02-N1) |
| [02-3](02-mapa-criaturas-render.md), [02-2](02-mapa-criaturas-render.md), [13-6](13-opcoes-som-analisadores.md) | 0x83 | Id de efeito ou míssil inválido desalinha (`continue` e `return`); o tipo 2 é lido como u8, o oficial lê u16. | **corrigido em 2026-12-17 (offline)** |
| [02-7](02-mapa-criaturas-render.md) | 0x61/0x62/0x63 | Ponteiro nulo em `getCreature`: o cliente fecha. | **corrigido em 2026-12-17 (offline)** |
| [02-1](02-mapa-criaturas-render.md), [11-34](11-party-combate-pvp.md) | criatura, 0x8B | Falta o `bool` por ícone e a lista extra; o tipo 15 do 0x8B não existe. | **feito em 2026-12-18 (offline; Canary compilado)**: bool por ícone, lista extra e tipo 15, dos dois lados |
| [03-1](03-jogador-status-outfit.md) | 0xEE | Recursos 0x3C, 0x50, 0x58 e 0x5A lidos como u64; no oficial são s32. | **corrigido em 2026-12-17 (offline)** (0x5A lido e descartado, `ASSUMED(15.40)`) |
| [03-2](03-jogador-status-outfit.md), [03-22](03-jogador-status-outfit.md), [03-27](03-jogador-status-outfit.md) | 0xC8 | Só o modo 0 é lido; o modo 5 (pódio) desalinha; `getOutfit` lê u16 a mais com looktype 0. | **corrigido em 2026-12-17 (offline)** no formato oficial; o Canary passou ao oficial na Fase 3 (bloco OTCR da feature 118 só depois do fim oficial) e o cliente perdeu o ramo do formato do Canary: **feito em 2026-12-18 (offline; Canary compilado)** |
| [03-3](03-jogador-status-outfit.md) | 0xB0 | Outfit Memorial sem leitor. | **quebra** (o Canary envia) |
| [03-4](03-jogador-status-outfit.md), [05-7](05-chat-npc-social.md) | 0x7B | Contador u16 guardado em `uint8_t`. | **corrigido em 2026-12-17 (offline)** |
| [03-5](03-jogador-status-outfit.md) | 0xA0 | `setTotalCapacity(0)` a cada atualização. | **corrigido em 2026-12-17 (offline)** |
| [03-6](03-jogador-status-outfit.md) | 0xA0 | 3 u16 finais do oficial não lidos. | **feito em 2026-12-18 (offline; Canary compilado)**: o cliente lê e o Canary grava |
| [03-9](03-jogador-status-outfit.md), [08-25](08-cyclopedia-bestiary.md) | 0x76 | Contador do ramo de item tratado como constante 1. | **corrigido em 2026-12-17 (offline)** (contador) |
| [04-27](04-containers-depot.md) | 0xF5 | Quantidade de 4 bytes perde os bits altos. | **corrigido em 2026-12-17 (offline)** |
| [05-8](05-chat-npc-social.md), [05-17](05-chat-npc-social.md) | 0xAA, 0xB4 | Posição no modo 12 e canal no modo 6; modos sem mapa lançam exceção. | **corrigido em 2026-12-17 (offline)** |
| [07-1](07-store-auction.md) | 0xFB | Lê 2 bytes a mais (engole o 0xF2 00 seguinte). | **corrigido em 2026-12-17 (offline)** |
| [07-2](07-store-auction.md), [07-31](07-store-auction.md) | 0xF2 | Lê o 0xDF inteiro: o saldo de coins nunca é gravado (Store, Gift, Auction, `TibiaCurrencyView`). | **corrigido em 2026-12-17 (offline)** |
| [07-3](07-store-auction.md), [07-4](07-store-auction.md), [07-5](07-store-auction.md) | 0xFC | Home com layout próprio; bundle lido como str,u8,u16 em vez de {str, Visual}; banners só no tipo 4. | bundle e banners **corrigidos em 2026-12-17 (offline)**; layout da Home adiado: depende do Canary |
| [07-6](07-store-auction.md) | 0xE1 | Lê só o cabeçalho; tipos 2, 4 e 6 desalinham. | **feito em 2026-12-18 (offline; Canary compilado)** (Fase 3, parte 2): lido inteiro; o Canary grava os tipos 2, 4 e 6 no layout oficial |
| [08-1](08-cyclopedia-bestiary.md), [08-2](08-cyclopedia-bestiary.md) | 0xD7 | Falta o bool; bloco de loot condicional; locais em lista; elementos s16. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [08-3](08-cyclopedia-bestiary.md) | 0xD6 | Falta um bool e um u8 por criatura. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [08-4](08-cyclopedia-bestiary.md) | 0xB1 | Listas de mundos e tipos de mundo lidas como valores fixos. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [08-6](08-cyclopedia-bestiary.md), [08-7](08-cyclopedia-bestiary.md), [08-8](08-cyclopedia-bestiary.md), [08-9](08-cyclopedia-bestiary.md) | 0xDA | Tipo 1 sem 3 u16; tipo 10 sem a condição do bool; tipo 8 (hireling) sem a string; tipo 6 com `continue` sem ler o resto. | tipos 6, 8 e 10 **corrigidos em 2026-12-17 (offline)**; tipo 1 (08-6) **feito em 2026-12-18 (offline; Canary compilado)** |
| [08-10](08-cyclopedia-bestiary.md) | 0xD8 | Lista final lida como u32 em vez de u16,bool,bool,[u8]. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [08-12](08-cyclopedia-bestiary.md) | 0xDD | Subtipos 1 a 9 e 0xB lançam exceção; 0xDB não existe. | **feito em 2026-12-18 (offline; Canary compilado)** (Fase 3, parte 2): subtipos 1 a 11 lidos em Lua e 0xDB nas 3 formas; para chegar ao Lua do Canary falta registrar o byte 219 no `modules.xml` |
| [08-17](08-cyclopedia-bestiary.md) | 0xC3, 0xDA | Leitores C++ de reserva errados (0xC3, 0xDA tipos 5 e 11). | **corrigido em 2026-12-17 (offline)** |
| [09-1](09-forge-imbue-roda-proficiencia.md), [09-2](09-forge-imbue-roda-proficiencia.md), [09-3](09-forge-imbue-roda-proficiencia.md) | 0x86, 0x87 | 0x86 lê cerca de 15 bytes que o oficial não tem; 0x87 termina em u16 (oficial u8); lista de fusão com 1 item fixo. | lista de fusão (09-3) **corrigida em 2026-12-17 (offline)**; 0x86 e fim do 0x87 **adiados** na Fase 3 (o u8 +0x58 tem significado desconhecido, 09-19; o Canary manda ali dados que a janela usa) |
| [09-6](09-forge-imbue-roda-proficiencia.md) | 0xEB | Tipo 0 com campos errados; tipo maior que 2 não consome o pacote. | **corrigido em 2026-12-17 (offline)** |
| [N2 (09)](09-forge-imbue-roda-proficiencia.md) | 0x8A | Tier lido sempre; no oficial só com item classificado. | **corrigido em 2026-12-17 (offline)** |
| [10-10](10-prey-tasks-quests-recompensas.md) | 0x5A | Bools com `==1` e s32 lido como u32. | **corrigido em 2026-12-17 (offline)** (`needsConfirmation` segue `==1`, como o oficial) |
| [10-17](10-prey-tasks-quests-recompensas.md) | 0x5B | Subtipo desconhecido lança exceção. | **corrigido em 2026-12-17 (offline)** |
| [N-1 (10)](10-prey-tasks-quests-recompensas.md) | 0xD0 | `switch` 0/1 no bool; valor 2 desalinha (oficial `!=0`). | **corrigido em 2026-12-17 (offline)** |
| [11-2](11-party-combate-pvp.md), [16-2](16-motor-codigo-otimizacao.md) | 0xA3 | Oficial 2 u32; cliente e Canary 1. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [11-3](11-party-combate-pvp.md), [11-4](11-party-combate-pvp.md) | 0x2C, 0x2D | u8 de contagem a mais (cliente e Canary); 0x2D lê a contagem mesmo com o 1º byte diferente de 0. | 0x2D (11-4) **corrigido em 2026-12-17 (offline)**; 0x2C **feito em 2026-12-18 (offline; Canary compilado)** |
| [13-1](13-opcoes-som-analisadores.md) | 0xCC | Tipo 1 sem o u32 extra. | **feito em 2026-12-18 (offline; Canary compilado)** |
| [14-1](14-outros-dialogos-tutorial.md) | 0xED | Não lê o u8 extra (tipo 0x5A) nem o u32 extra (tipo 0x50). | **corrigido em 2026-12-17 (offline)** |
| [14-3](14-outros-dialogos-tutorial.md) | 0x1A | Sentido invertido (o Canary manda 0x00 = permitido). | **corrigido em 2026-12-17 (offline)** |

### 3.2 Cliente para servidor: o cliente envia errado

| Id | Pacote | O quê |
|---|---|---|
| [11-1](11-party-combate-pvp.md), [13-2](13-opcoes-som-analisadores.md), [13-3](13-opcoes-som-analisadores.md) | 0x2B | Lista de preços só com `action == 3` (o oficial e o Canary usam 2); ação 1 sem o u8. O preço por item nunca chega. Cliente **corrigido em 2026-12-17 (offline)**: lista com a ação 2 e u8 na ação 1. Canary **feito em 2026-12-18 (offline; Canary compilado)**: lê o u8 (`Party::setAnalyzerPriceType`). |
| [09-4](09-forge-imbue-roda-proficiencia.md) | 0xC0 | Só u8; o oficial e o Canary esperam u16 + u8. O histórico da Forge não pagina. **Corrigido em 2026-12-17 (offline)** (u16 0 `ASSUMED(15.40)` + u8 página). |
| [09-5](09-forge-imbue-roda-proficiencia.md) | 0xBF | Bools de core enviados na Convergence e na transferência. Bools retirados em 2026-12-17 (offline); a ordem dos campos ficou adiada: depende do Canary. |
| [10-2](10-prey-tasks-quests-recompensas.md), [16-3](16-motor-codigo-otimizacao.md) | 0xED | Sai sem o u8 obrigatório (tipo de recurso). **Corrigido em 2026-12-17 (offline)** (valor do u8 `ASSUMED(15.40)`). |
| [10-3](10-prey-tasks-quests-recompensas.md) | 0x5F | Ação 11 grava u8+u8 em vez de u16. **Corrigido em 2026-12-17 (offline)**. |
| [03-7](03-jogador-status-outfit.md) | 0xD2 | Sem o byte de tipo. **Corrigido em 2026-12-17 (offline)** (u8 0, `ASSUMED(15.40)`). |
| [03-10](03-jogador-status-outfit.md), [08-26](08-cyclopedia-bestiary.md) | 0xCE | u32 sempre (oficial só nos tipos 1 a 5). **feito em 2026-12-18 (offline; Canary compilado)** (inspecionar outro jogador adiado). |
| [04-1](04-containers-depot.md) | 0x90 | Ação 3 sem o byte de categoria (o Canary lê igual). **Refutado na Fase 3:** no decompilado (`140687160.c`) a ação 3 pula a categoria; cliente e Canary já batem. |
| [04-2](04-containers-depot.md) | 0xF3 | Layout errado e sem chamador; o 0xF4 nunca chega. Layout **corrigido em 2026-12-17 (offline)**; ainda sem chamador nem tela do 0xF4. |
| [04-7](04-containers-depot.md) | 0x8F | Variante 2 manda a posição a mais. Variante 2 **corrigida em 2026-12-17 (offline)**. A posição nas variantes 0 e 1: **refutado na Fase 3**, o oficial grava a posição (`140686d00.c`, objeto `TWorldMapCoordinate`); cliente e Canary já batem. |
| [05-12](05-chat-npc-social.md) | 0xAB, 0xAC | Falta o u16 depois do nome. **Corrigido em 2026-12-17 (offline)** (u16 0, `ASSUMED(15.40)`). |
| [07-11](07-store-auction.md) | Gift | Quantidade de coins truncada em u16. **Corrigido em 2026-12-17 (offline)**. |
| [08-5](08-cyclopedia-bestiary.md) | 0xB1 | 2 u8 depois do mundo; o oficial manda 3. **feito em 2026-12-18 (offline; Canary compilado)** (o 3º u8 vai 0, `ASSUMED(15.40)`). |
| [08-11](08-cyclopedia-bestiary.md) | 0xE4 | Sempre 4 bytes; "Reset all" manda charm -58. **feito em 2026-12-18 (offline; Canary compilado)**. |
| [14-4](14-outros-dialogos-tutorial.md) | 0xE6 | Typo sem as duas strings; limite 1000 em vez de 1024. **feito em 2026-12-18 (offline; Canary compilado)** (as duas strings do Typo vão vazias, `ASSUMED(15.40)`). |
| [16-4](16-motor-codigo-otimizacao.md), [04-23](04-containers-depot.md), [05-16](05-chat-npc-social.md), [07-10](07-store-auction.md) | 0xCA, 0xE8 | `refreshContainer` e `debugReport` usam opcodes que na 15.40 são Exiva e pedido de descrição da Store. **Corrigido em 2026-12-17 (offline)**: funções e bindings apagados. |
| [01-7](01-login-conta.md), [01-8](01-login-conta.md) | 0x0A | SO 10/11/12 liga no Canary o 0x43 e campos fora do oficial; texto de versão "1540" e preview fixo em 0. 01-7 **feito em 2026-12-18 (offline; Canary compilado)** (Fase 3, parte 2): SO oficial (5 ou 6, `ASSUMED(15.40)`) e, depois do 0x17, o hello `0x32` opcode 0 "OTCR", que liga o OTCR no Canary. 01-8 continua. |

### 3.3 Erros de pacote no Canary

| Id | Pacote | O quê |
|---|---|---|
| [02-N1](02-mapa-criaturas-render.md) | 0xC2 | O u16 da lista conta raças que depois são puladas. **feito em 2026-12-18 (offline; Canary compilado)**. |
| [11-26](11-party-combate-pvp.md), [11-N1](11-party-combate-pvp.md) | Team Finder | `return` no meio do pacote e contagem com o GUID do líder. **feito em 2026-12-18 (offline; Canary compilado)**. |
| [14-15](14-outros-dialogos-tutorial.md) | 0x75 tipo 5 | Id da skill gravado como `CipbiaSkills_t` (sword 8, fishing 13…); o oficial lê 1 a 8 (`1406717b0`). Achado na revisão da Fase 3, parte 2: **feito em 2026-12-18 (offline; Canary compilado)** (`sendTakeScreenshot` converte para o id do fio). |
| [06-8](06-market.md) | 0xF8/0xF9 | Uma estatística agregada só; total de venda cortado em uint32. Corte do total **feito em 2026-12-18 (offline; Canary compilado)**; vários registros adiado (sem fonte do que cada registro representa). |

## 4. Funcionalidades inteiras que faltam

| Funcionalidade | Ids | Depende do Canary? |
|---|---|---|
| Pódio de monstro (Configure Podium, 0xC2/0x9F) | [02-4](02-mapa-criaturas-render.md), [16-1](16-motor-codigo-otimizacao.md) | não (já envia) |
| Customise Podium (0x86 C→S) e modos de pódio, hireling e Character Info da janela de outfit | [14-6](14-outros-dialogos-tutorial.md), [03-8](03-jogador-status-outfit.md) | não |
| Outfit Memorial (0xB0) | [03-3](03-jogador-status-outfit.md) | não (já envia) |
| PremiumPanel (0x9E) | [03-14](03-jogador-status-outfit.md) | não |
| Sistema de amigos (0x74/0x81, abas Social) | [05-1](05-chat-npc-social.md) | sim; **feito em 2026-12-18 (offline; Canary compilado)** |
| Mensagem da guild (0x9B, 0xAE, 0x9C) | [05-5](05-chat-npc-social.md) | sim; **feito em 2026-12-18 (offline; Canary compilado)** |
| Transaction Details oficial (0xC9/0xCB) | [07-7](07-store-auction.md), [06-12](06-market.md) | sim; **feito em 2026-12-18 (offline; Canary compilado)** (o Canary manda só a forma 0) |
| Troca de nome do hireling (0xDB/0xEC), Character World Transfer, aviso de pagamento pendente do Auction, 0xE8/0xE9 | [07-9](07-store-auction.md), [07-14](07-store-auction.md), [07-15](07-store-auction.md), [07-10](07-store-auction.md) | sim; **feito em 2026-12-18 (offline; Canary compilado)** (resposta ao 0xE8 bloqueada no C++ do Canary; World Transfer com lista de mundos vazia) |
| Cyclopedia Map: exploração, doações, raids, pontos de interesse (0xDD 1-9/0xB, 0xDB) | [08-12](08-cyclopedia-bestiary.md) | sim; **parcial: feito em 2026-12-18 (offline; Canary compilado)** (exploração e pontos de interesse; doação sem efeito; raids, passagens e criaturas sem dados; falta o byte 219 no `modules.xml`) |
| Janela genérica do 0xED (mensagens da Reward Chest, imbuement) | [14-2](14-outros-dialogos-tutorial.md) | não |
| GATHER_ALL da Reward Chest (0xFF) | [14-7](14-outros-dialogos-tutorial.md) | não |
| 0x2E SETCLIENTOPTIONS (C→S) | [13-4](13-opcoes-som-analisadores.md) | sim |
| 0xD1 MARKETSTATISTICS (C→S) e leitor do 0xF7 MARKETLEAVE | [06-10](06-market.md), [06-5](06-market.md) | 0xD1 sim |
| Opções: página Basic, Show Advanced Options e página Help com os botões oficiais | [13-9](13-opcoes-som-analisadores.md), [13-10](13-opcoes-som-analisadores.md) | não |
| Player Guide, Lens Help, dicas 7-10 e 13 do tutorial, páginas animadas e overlays do tutorial | [14-16](14-outros-dialogos-tutorial.md), [14-17](14-outros-dialogos-tutorial.md), [14-20](14-outros-dialogos-tutorial.md), [14-21](14-outros-dialogos-tutorial.md), [14-22](14-outros-dialogos-tutorial.md) | não |
| Diálogos Nagging, Survey, Important Balancing, ShowImage, Returner Reward | [14-23](14-outros-dialogos-tutorial.md), [10-9](10-prey-tasks-quests-recompensas.md) | sim; Returner Reward **feito em 2026-12-18 (offline; Canary compilado)** (desligado até haver regra); 14-23 adiado (sem fonte do gatilho) |
| Login: Welcome, Login Confirmation, 2FA por e-mail/Trusted Device, Main Character Change, About, Crash Report | [01-12](01-login-conta.md), [01-13](01-login-conta.md), [01-14](01-login-conta.md) | em parte; Welcome feito na Fase 2; o resto **feito em 2026-12-18 (offline; Canary compilado)** (Crash Report gravado só no cliente) |
| Spellbook (ShowSpellBookDialog) | [12-7](12-actionbar-magias-hotkeys.md) | sim; **feito em 2026-12-18 (offline; Canary compilado)** (o Canary já mandava) |
| Forge em modo só leitura | [09-7](09-forge-imbue-roda-proficiencia.md) | sim |
| Quick Loot: Quivers, Fist e "Loot" de um item (0x8F variante 0) | [04-5](04-containers-depot.md), [04-6](04-containers-depot.md) | não |
| Aviso "Capacity exceeded" e marcador de container de Loot no slot | [04-17](04-containers-depot.md), [04-18](04-containers-depot.md) | não |
| GREET 0xEE ao falar com NPC; menu Exiva no VIP e atalhos | [05-3](05-chat-npc-social.md), [05-9](05-chat-npc-social.md) | não |
| Atalhos oficiais de combate, PvP e Battle List; "Set as primary" e limite de listas | [11-33](11-party-combate-pvp.md), [11-15](11-party-combate-pvp.md) | não |
| Escala por múltiplos inteiros do mapa; música segurada em combate | [02-8](02-mapa-criaturas-render.md), [13-24](13-opcoes-som-analisadores.md) | não |
| Elide por largura com dica de texto cortado; componentes sem equivalente (Frame3Pixel, BreathingHighlight, TimePicker etc.) | [15-5](15-design-system-componentes.md), [15-13](15-design-system-componentes.md) | não |
| Destaque do botão da Store, Escape na tela de login, pulso do dia de evento no Calendário | [L-1, L-4, L-5](17-lacunas.md) | não |

### Existe, mas não é usado

- **Lido e descartado:**
  - 0xAF (Raw XP igual ao XP com bônus, [13-5](13-opcoes-som-analisadores.md));
  - visual do pódio no item, por isso pódios aparecem vazios ([02-5](02-mapa-criaturas-render.md));
  - moeda do 0x7A ([05-6](05-chat-npc-social.md));
  - 0x98 SHOWGAMENEWS ([14-5](14-outros-dialogos-tutorial.md));
  - 0x61, 0xE6 e 0xC6 da Cyclopedia ([08-14](08-cyclopedia-bestiary.md), [08-15](08-cyclopedia-bestiary.md), [08-16](08-cyclopedia-bestiary.md));
  - pontos do 0x5F ([09-9](09-forge-imbue-roda-proficiencia.md));
  - 0xC5 tipo 0 ([09-12](09-forge-imbue-roda-proficiencia.md));
  - preços de tier do 0xCD e o campo "dia" das estatísticas ([06-15](06-market.md), [06-14](06-market.md));
  - participantes do 0xAC/0xB2 ([05-18](05-chat-npc-social.md));
  - bools finais do 0x6E ([04-25](04-containers-depot.md));
  - 0x0B ([01-9](01-login-conta.md));
  - 0x9D, 0x63 e campos de virtues, premium e store boost ([03-19](03-jogador-status-outfit.md), [16-24](16-motor-codigo-otimizacao.md)).
- **Código sem uso:**
  - `needLearn` da barra de ação, com o 0x2E e os deltas do 0x60 sem chegar à barra ([12-5](12-actionbar-magias-hotkeys.md));
  - `inspectCharacter` sem chamador ([08-26](08-cyclopedia-bestiary.md));
  - Prey Tracker nunca mostrado e o rótulo dele que sobra no painel ([10-7](10-prey-tasks-quests-recompensas.md), [N-2 (10)](10-prey-tasks-quests-recompensas.md));
  - Expert do painel encolhido ([11-7](11-party-combate-pvp.md));
  - botão URL da Roda ([09-11](09-forge-imbue-roda-proficiencia.md));
  - 0xFD da Store ([07-17](07-store-auction.md));
  - `text-overflow-length` do motor ([NOVO-2 (15)](15-design-system-componentes.md)).
- **Carregado à toa:**
  - `game_shop`, que manda o extended opcode 201 ([07-16](07-store-auction.md));
  - `game_shortcuts` ([12-15](12-actionbar-magias-hotkeys.md));
  - `game_paperdolls` ([03-20](03-jogador-status-outfit.md));
  - `mods/game_tasks` ([10-15](10-prey-tasks-quests-recompensas.md));
  - log a cada pacote em `onInspectionState` ([03-18](03-jogador-status-outfit.md));
  - cerca de 25 estilos antigos ([15-9](15-design-system-componentes.md));
  - GameFeatures sem leitura ([16-14](16-motor-codigo-otimizacao.md));
  - `shadermanager.cpp` órfão ([16-21](16-motor-codigo-otimizacao.md)).

## 5. Roteiro priorizado

Esforço: P = pequeno (horas), M = médio (um dia), G = grande (vários dias). Cada fase deve terminar com a suíte offline e um roteiro curto em jogo.

### Fase 1: erros de protocolo e quebras (só cliente)

| Id | O quê | Esf. | Área | Situação (2026-12-18) |
|---|---|---|---|---|
| 02-7 | Proteger `getCreature` contra ponteiro nulo | P | 02 | corrigido em 2026-12-17 (offline) |
| 01-1, 01-27 | Login web: `this` cru na tarefa e exceção na thread do pool | P | 01 | corrigido em 2026-12-17 (offline); a parte C++ do 01-27 só se confere em jogo |
| 01-4, N-1 | Sem reenvio em HTTP aberto; primeira execução cai no login web | P | 01 | corrigido em 2026-12-17 (offline); login HTTPS (cacert.pem) sem teste |
| 02-6, 16-6 | `case` para 0x01-0x05, 0xAE, 0xBC, 0xC9, 0xE3, 0xF7 (consumir os bytes oficiais) | P | 02/16 | corrigido em 2026-12-17 (offline); o 0xC2 ficou fora (adiado: depende do Canary, 02-N1) |
| 02-3, 02-2 | 0x83: id inválido sem desalinhar; tipo 2 em u16 | P | 02 | corrigido em 2026-12-17 (offline) |
| 07-1, 07-2, 07-31 | 0xFB sem os 2 bytes; 0xF2 só com o bool; saldo de coins volta | P | 07 | corrigido em 2026-12-17 (offline); Store precisa de novo teste em jogo |
| 03-1 | 0xEE: s32 para 0x3C, 0x50, 0x58, 0x5A | P | 03 | corrigido em 2026-12-17 (offline) (0x5A lido e descartado, `ASSUMED(15.40)`) |
| 03-2, 03-22, 03-27 | 0xC8 modo 5 e `getOutfit` com looktype 0 | M | 03 | parcial: formato oficial corrigido em 2026-12-17 (offline); com a feature OTCR 118 lê o formato do Canary (adiado: depende do Canary) |
| 03-4, 05-7, 03-5 | 0x7B em u16; 0xA0 sem zerar a capacidade | P | 03/05 | corrigido em 2026-12-17 (offline); 03-6 (3 u16 do 0xA0) adiado: depende do Canary |
| 11-1, 13-2 | 0x2B: preços com `action == 2` e u8 da ação 1 | P | 11/13 | corrigido em 2026-12-17 (offline) no cliente; o Canary ainda ignora o u8 da ação 1 (adiado) |
| 09-4, 09-3, 09-6, 09-5 | 0xC0 u16+u8; lista de fusão; 0xEB; bools do 0xBF | P | 09 | 09-4, 09-3, 09-6 corrigido em 2026-12-17 (offline); 09-5 parcial (bools retirados; ordem dos campos adiada: depende do Canary) |
| 10-2, 16-3 | 0xED com o u8 de tipo | P | 10/16 | corrigido em 2026-12-17 (offline) (valores do u8 `ASSUMED(15.40)`) |
| 14-1, 14-3 | 0xED S→C com os campos extras; 0x1A no sentido certo | P | 14 | corrigido em 2026-12-17 (offline) |
| 04-4, 04-2, 04-7, 04-27 | Manage Containers (colunas); 0xF3; 0x8F var. 2; 0xF5 | P | 04 | corrigido em 2026-12-17 (offline); posição do 0x8F nas variantes 0/1 adiada: depende do Canary |
| 05-4, 05-12, 05-8, 05-17 | 0xCA do Exiva; u16 do 0xAB/0xAC; 0xAA; modos sem mapa | P | 05 | corrigido em 2026-12-17 (offline) |
| 06-1, 06-2, 06-3, 06-4, 06-6, 06-13, NOVO-3 | Estado das respostas do Market | P | 06 | corrigido em 2026-12-17 (offline); `onMarketReadOffer` ainda recebe tier 0 no tipo 3 |
| 07-4, 07-5, 07-11 | Bundle {str, Visual}; banners; Gift em u32 | M | 07 | corrigido em 2026-12-17 (offline) (legenda do bundle e clique dos banners 1/2/3/5 `ASSUMED(15.40)`) |
| 08-7, 08-8, 08-9, 08-17, 08-18 | 0xDA tipos 6, 8, 10; leitores de reserva; handlers não desregistrados | P | 08 | corrigido em 2026-12-17 (offline) |
| 10-10, 10-17, N-1 (10), N2 (09), 03-9 | 0x5A, 0x5B, 0xD0, 0x8A, 0x76 | P | 10/09/03 | corrigido em 2026-12-17 (offline) (no 10-10, `needsConfirmation` segue `==1`, como o oficial) |
| 03-7, 10-3, 16-4 | 0xD2 com tipo; 0x5F ação 11 em u16; tirar os bindings 0xCA/0xE8 antigos | P | 03/10/16 | corrigido em 2026-12-17 (offline) |
| 11-4, 11-6, 11-17, 11-20, 13-7 | 0x2D; Expert e botões PvP; `onResize` empilhado; cooldown de 1 s do 0x2B | P | 11/13 | corrigido em 2026-12-17 (offline) |
| 12-1, 12-4, 12-20 | 0x5E (id e `canDecay`); 0x9F por id; estado do cooldown | P | 12 | corrigido em 2026-12-17 (offline) (tipo 1 do 0x5E `ASSUMED(15.40)`) |
| 13-11, 13-12, 15-3 | Clear Cache com confirmação; Reset de Misc; spinbox `setText(nil)` | P | 13/15 | corrigido em 2026-12-17 (offline) (frases novas do Clear Cache sem tradução) |

#### Resultado da Fase 1 (2026-12-18)

- **Como foi testado:** o cliente foi compilado (`tools\build_local.cmd`, saída em `..\otclient-build\bin\otclient.exe`) e rodaram as suítes offline novas, com pacotes simulados por `ProtocolGame:parseTestBuffer`: `fase1_leitura` (43 casos), `fase1_envio` (7), `fase1_login` (12), `fase1_store_market` (20), `fase1_interface` (20) e `fase1_actionbar_opcoes` (19), todas sem falha. As 48 suítes que já existiam também passaram (a `hudmap` passa os 27 casos, mas o script marca TIMEOUT porque ela leva uns 90 s). **Nada foi testado em jogo**, e o exe novo **não** foi copiado para a raiz.
- **Sem cobertura offline:** os bytes enviados pelo cliente (0x2B, 0xEF, 0xC0, 0xBF, 0xED, 0xD2, 0x5F, 0xF3, 0x8F, 0xAB/0xAC; a suíte `fase1_envio` só confere a API), a parte C++ do login web (01-27, fim do reenvio em HTTP, `cacert.pem`), o ramo Emscripten e o `onTeamList` com lista excedida.
- **Adiados por dependerem do Canary (Fase 3):**
  - 0xC2, leitura do pódio de monstro (02-4, 16-1): a contagem do Canary inclui raças que ele pula (02-N1);
  - 0xC8 com a feature OTCR 118 (03-2, 03-22, 03-27): o Canary manda `lookTypeEx` com looktype 0, o bloco wing/aura/effect/shader antes das cores quando a montaria é 0 e o pódio sem o bloco. O cliente lê esse formato só com a feature ligada e só no modo 0; com ela desligada, lê o oficial;
  - 0xBF na Convergence e na transferência (09-5): o oficial grava bool, u8 tier e u16 item; o Canary lê u16, u8, u16;
  - 0x2B ação 1 (11-1, 13-3): o cliente manda o u8; o Canary ainda só alterna o tipo;
  - 0xA0, os 3 u16 finais (03-6);
  - 0x8F, posição nas variantes 0 e 1 (04-7);
  - Home do 0xFC no layout dos produtos (07-3).
- **Refutado em parte:** no 10-10, o `needsConfirmation` do 0x5A é lido com `== 1` no `client.exe` (140676940.c); só `open`, `isToday` e `hasTimer` usam `!= 0`.
- **Achados novos durante a correção, não mexidos:** o 0x87 oficial termina em u8 e o cliente lê u16 de dust (com o 09-2, Fase 3); `onMarketReadOffer` recebe tier 0 nas buscas do tipo 3 (o tier é gravado depois da leitura); `m_lastPartyAnalyzerCall` ficou sem uso; `Proto::ClientRefreshContainer` (0xCA) deveria se chamar `ClientExivaRestrictions`; `modules/gamelib/protocollogin.lua` ficou sem uso (01-16); as frases novas do Clear Cache não estão em `data/locales`.
- **Em jogo, depois de instalar o exe:** janela de outfit com e sem montaria, outfit de hireling e pódio (0xC8 com o Canary); saldo de coins e compra na Store; Market (cancelar, aceitar, My Offers, History); Party Hunt Analyser (preço Market/Leader); histórico da Forge com várias páginas; Prey e Forge portátil (0xED); Quick Loot (colunas Loot e Obtain); Exiva Options; calendário; botões de PvP; login no site local (`setUniqueServer`).

### Fase 2: funcionalidades que faltam e não dependem do servidor

| Id | O quê | Esf. | Área | Situação (2026-12-18) |
|---|---|---|---|---|
| 02-4, 16-1, 02-5 | Pódio de monstro (0xC2/0x9F) e visual do pódio no mapa | G | 02/16 | 02-5 feito em 2026-12-18 (offline); 02-4 e 16-1 movidos para a Fase 3 (decisão do usuário: o Canary conta raças que pula, 02-N1) |
| 03-3 | Outfit Memorial (0xB0) | M | 03 | feito em 2026-12-18 (offline) |
| 14-2 | Janela genérica do 0xED | P | 14 | feito em 2026-12-18 (offline) |
| 14-6, 03-8 | Customise Podium (0x86) e modos de pódio, hireling e Character Info | G | 14/03 | parcial: 0x86, 0xD3 tipo 2 e janela Customise Podium feitos em 2026-12-18 (offline); a opção só aparece no Podium of Renown até o cliente ler o 0xC2; hireling (0xD3 tipo 1) e Character Info adiados: depende do Canary |
| 14-7 | GATHER_ALL (0xFF) | M | 14 | feito em 2026-12-18 (offline) |
| 13-5 | Usar o 0xAF no Raw XP | P | 13 | feito em 2026-12-18 (offline) |
| 04-5, 04-6, 04-17, 04-18 | Quick Loot completo; aviso de capacidade; marcador no slot | M | 04 | feito em 2026-12-18 (offline) |
| 05-3, 05-6, 05-9 | GREET; moeda do NPC; Exiva no VIP | M | 05 | feito em 2026-12-18 (offline) |
| 10-5, 10-1 | Quest Log mantém ocultar/fixar; 0xE3 fecha a Reward Wall (o leitor C++ entrou na Fase 1; falta conferir a janela) | M | 10 | 10-5 feito em 2026-12-18 (offline); 10-1 conferido, nada a corrigir (teste offline) |
| 09-8, 09-9, 09-10, 09-15 | Roda de outro jogador; pontos do 0x5F; hotCopy; 0x60 false | M | 09 | feito em 2026-12-18 (offline); no 09-9, o u16 do Hunting Task Shop adiado: depende do Canary (ele põe ali o bônus do Monk) |
| 08-20, 08-21, 08-22 | Aba Map sem recarregar o minimapa; Boss Slots; Highscores | M | 08 | 08-20 e 08-21 feitos em 2026-12-18 (offline); 08-22 parcial (Lua feito; leitor C++ do 0xB1 adiado: depende do Canary) |
| 11-33, 11-15, 11-19, 11-23 | Atalhos de combate; listas da Battle List; Party List; faixa do shared XP | M | 11 | feito em 2026-12-18 (offline) (limite de 5 listas `ASSUMED(15.40)`) |
| 12-2, 12-3, 12-9, 12-12 | Spell List só com as magias 15.40; nomes de grupo; runas; botões visíveis | P | 12 | 12-3, 12-9 e 12-12 feitos em 2026-12-18 (offline); 12-2 adiado: depende do Canary (ele ainda registra as 7 magias) |
| 13-9, 13-10, 13-18 | Página Basic, Help e Cancel que desfaz | G | 13 | feito em 2026-12-18 (offline) |
| 14-16, 14-17, 14-20, 14-21, 14-22 | Player Guide, Lens Help, tutorial | G | 14 | feito em 2026-12-18 (offline) (módulos `game_playerguide` e `game_lenshelp`; gatilho do popup de Dawnport e entradas do Player Guide sem fonte) |
| 01-2, 01-3, 01-11, 01-12, 01-21 | requestId (feito na Fase 1), Preview, Remember Email sem senha, Welcome, limite de 29 | P | 01 | 01-11, 01-12 e 01-21 feitos em 2026-12-18 (offline); 01-3 parcial (a lista de personagens ainda mostra `worldName`); 01-2 refutado (já feito na Fase 1) |
| 02-8, 02-9 | Escala inteira; números de dano lado a lado | M | 02 | feito em 2026-12-18 (offline) |
| L-4, L-1, L-5, L-3 | Escape no login; destaque da Store; pulso do Calendário; origens dos valores de combate | M | 17 | L-1, L-4 e L-5 feitos em 2026-12-18 (offline); L-3 adiado (pacote das linhas de origem não confirmado) |
| 06-7 | Stash e Task Board sem abrir o Market localmente | P | 06 | feito em 2026-12-18 (offline) |

#### Resultado da Fase 2 (2026-12-18)

- **Como foi testado:** o cliente foi compilado (`tools\build_local.cmd`, saída em `..\otclient-build\bin\otclient.exe`) e rodaram as suítes offline novas, com pacotes e jogador simulados: `fase2_protocolo` (18 casos), `fase2_render` (6), `fase2_interface` (23), `fase2_outfit_dialogos` (16), `fase2_social_combate` (15), `fase2_progresso` (18), `fase2_magias` (12), `fase2_opcoes` (28), `fase2_login_ajustes` (20) e `fase2_tutorial` (27), todas sem falha. As suítes da Fase 1 e as que já existiam também passaram (`fase2_render` e `hudmap` passam, mas o script marca TIMEOUT porque o cliente não fecha sozinho depois do `playRecord`, como antes). **Nada foi testado em jogo**, e o exe novo **não** foi copiado para a raiz.
- **O que entrou:**
  - protocolo: leitor do 0xB0 (Outfit Memorial); envios novos 0x86 (Customise Podium), 0xEE (GREET), 0xFF (GATHER_ALL) e 0xD3 tipo 2 (roupa do pódio); 0xAF, 0x7A e 0x5F passam ao Lua os campos que antes eram descartados; visual do pódio desenhado no mapa;
  - números de dano lado a lado (02-9) e escala inteira do mapa (02-8);
  - módulos novos `game_outfitmemorial`, `game_resultdialog` (caixa do 0xED), `game_playerguide` e `game_lenshelp`; janela de outfit no modo pódio; tutorial (dicas 7-10, 13, 14, popup de Dawnport, marcadores);
  - Opções: página Basic, "Show Advanced Options", página Help oficial, Cancel que desfaz;
  - login: Welcome, Remember Email sem senha, limite de 29, Escape; barra inferior com o pulso do Calendário; destaque do botão Store;
  - Quick Loot (Quivers, Fist, "Loot"), aviso de capacidade, marcador no slot, moeda do NPC, Exiva no VIP, Battle List principal e limite, Party List com Premium, shared XP, atalhos de combate, Raw XP, Quest Log, Roda de outro jogador, Boss Slots, Highscores, nomes de grupo de magia, runas do Monk, botões visíveis da action bar, Stash e Task Board pelo servidor.
- **Revisão depois da implementação (corrigido antes de fechar):** a assinatura de `g_game.changePodiumOutfit` não batia com a janela (o Ok do pódio não enviaria nada); a escala inteira não devolvia a margem e não descontava a borda; textos de dano de campos fora da tela iam para a borda do mapa; "Customise Podium" em pódio de monstro faria o Canary responder 0xC2 (que o cliente ainda pula); os pontos dos scrolls da Roda saíam 0; recarregar a lista de personagens depois de criar um saía com senha vazia; o Reset All e o Cancel mexiam em painéis laterais e no perfil; a busca da lupa confundia o "capacity" do Skills com o do inventário.
- **Adiados por dependerem do Canary (Fase 3):**
  - pódio de monstro (02-4, 16-1): movido da Fase 2 para a Fase 3 por decisão do usuário; até lá o "Customise Podium" aparece só no Podium of Renown (35973/35974);
  - 03-8: hireling (0xD3 tipo 1) e Character Info; só o modo pódio entrou;
  - 12-2: as 7 magias fora do `spells.json` 15.40 continuam no cliente, porque o Canary ainda as registra e manda o 0xA4 com esses ids;
  - 09-9: no u16 do Hunting Task Shop do 0x5F o Canary mandava o bônus da quest do Monk (**corrigido na Fase 3**: agora só os pontos comprados com Hunting Task Points);
  - 08-22: leitor C++ do 0xB1 (sem dados, listas de mundos e de tipos, bool da coluna de título).
- **Adiado sem depender do Canary:** L-3 (não se sabe de que pacote vêm as linhas de origem dos valores de combate). **Refutado:** 01-2, já feito na Fase 1.
- **Sobras e achados novos, não mexidos:** 01-3 falta a lista de personagens mostrar `worldLabel`; `ThingType::m_lensHelp` é `uint8_t` e corta os ids 1000..1112 da lupa; `luafunctions.cpp`: `Thing:hasExpireStop` e `hasWearout` ligados a `isAmmo`; margem do 1º botão da action bar; Clear Cache ficou na página Help numa moldura do projeto; padrão de "Show Advanced Options" ligado (`ASSUMED(15.40)`); gatilhos sem fonte: destaque da Store (`isNew` do 0x19), popup de Dawnport, Welcome, aviso de capacidade; textos novos sem tradução em `data/locales` (Podium, Memorial, Message, Basic/Help, Exiva, Battle List, Welcome, grupos de magia e outros); imagens antigas `hint_07..10_arrivalmain<voc>.jpg` sem uso; gerador do `lenshelp_texts.lua` não encontrado em `tools/`.
- **Em jogo, depois de instalar o exe:** pódio no mapa (posição, direção, Show Floor) e Customise Podium no Podium of Renown (0x86, 0xC8 modo 5, 0xD3 tipo 2); números de dano em sequência rápida; escala inteira redimensionando a janela; GREET em NPC; "Loot" e "Collect all"; moeda especial de NPC; Exiva no VIP em Optional PvP; listas da Battle List e Party List com e sem Premium; Raw XP nos analisadores; Roda de outro jogador e tooltip de pontos; Boss Slots; Highscores; Opções (Basic, Help, Cancel); login (Welcome, Remember Email, criar personagem e voltar à lista); Player Guide no level up; lupa.

### Fase 3: depende do Canary (cliente e servidor juntos)

Por decisão do usuário a Fase 3 foi dividida: a **parte 1** ("protocolo + pendências", 2026-12-18) cuidou dos erros de pacote e das pendências das Fases 1 e 2; os sistemas grandes entraram na **parte 2** ("sistemas", 2026-12-18), que também mexeu no banco (migrações 66 e 67 do Canary) e no site.

| Id | O quê | Esf. | Área | Situação (2026-12-18) |
|---|---|---|---|---|
| 02-N1, 11-26, 11-N1 | Erros de pacote no Canary (0xC2, Team Finder) | P | 02/11 | feito em 2026-12-18 (offline; Canary compilado) |
| 02-1, 11-34 | Ícones de criatura no formato oficial (bool, lista, tipo 15) | M | 02/11 | feito em 2026-12-18 (offline; Canary compilado) |
| 11-2, 16-2, 11-3, 13-1, 13-3 | 0xA3 com 2 u32; 0x2C sem o u8 extra; 0xCC tipo 1; 0x2B ação 1 | P | 11/13 | feito em 2026-12-18 (offline; Canary compilado); o 11-1 ficou completo com o 13-3 |
| 08-1, 08-2, 08-3, 08-4, 08-5, 08-6, 08-10, 08-11 | Bestiary, Charms e Highscores no layout oficial | M | 08 | feito em 2026-12-18 (offline; Canary compilado) |
| 09-1, 09-2, 09-7 | 0x86/0x87 da Forge no 15.40; modo só leitura | M | 09 | adiado: o u8 +0x58 do fim do 0x86 e do 0x87 tem significado desconhecido (09-19) e o Canary manda nos campos extras dados que a janela usa (custos e limite de dust), sem fonte oficial de onde vêm; falta o Ghidra (`ExaltationForgeDialogController`). Vale também para o achado novo da Fase 1 (fim do 0x87 em u8) |
| 03-6, 03-10, 04-1 | 0xA0 com os 3 u16; 0xCE e inspeção de outro jogador; 0x90 com categoria | M | 03/04 | 03-6 feito em 2026-12-18 (offline; Canary compilado); 03-10 parcial (bytes do 0xCE feitos; inspecionar outro jogador adiado: sistema sem regras confirmadas); 04-1 refutado (o oficial pula a categoria na ação 3, `140687160.c`) |
| 07-6, 07-7, 07-8, 06-12 | 0xE1 completo; Transaction Details oficial | G | 07/06 | feito em 2026-12-18 (offline; Canary compilado) (parte 2); 07-8 parcial: o Canary manda só a forma 0 do 0xCB |
| 07-9, 07-10, 07-14, 07-15 | Nome do hireling, 0xE8/0xE9, World Transfer, pagamento pendente | G | 07 | feito em 2026-12-18 (offline; Canary compilado) (parte 2); 07-10 parcial: o C++ do Canary não deixa o 0xE8 chegar ao Lua; 07-14 com lista de mundos vazia (servidor de um mundo) |
| 05-1, 05-5 | Amigos; mensagem da guild | G | 05 | feito em 2026-12-18 (offline; Canary compilado) (parte 2) |
| 08-12 | Cyclopedia Map completo | G | 08 | parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2); doação sem efeito e raids, passagens, criaturas e Bestiary sem dados |
| 06-8, 06-10 | Oferta duvidosa; 0xD1 | M | 06 | 06-8 parcial (total de venda sem corte em uint32 feito; vários registros adiado, sem fonte do que cada um representa); 06-10 adiado (função do 0xD1 não achada no `client.exe`) |
| 13-4, 13-14, 14-15, 14-4 | 0x2E; Quick Loot Nearby Corpses; Info Banners; Typo do 0xE6 | M | 13/14 | 13-4 e 14-4 feitos em 2026-12-18 (offline; Canary compilado); 13-14 feito em 2026-12-18 (offline; Canary compilado) (parte 2); 14-15 parcial: feito em 2026-12-18 (offline; Canary compilado) (parte 2), sem envio no Canary para líder, área, quest, bounty, weekly, bosstiary e proficiência |
| 01-5, 01-6, 01-7, 01-13, 01-14 | Chaves e campos do login web; deixar de se identificar como OTClient; janelas de conta | M | 01 | feito em 2026-12-18 (offline; Canary compilado) (parte 2), com o site; 01-14: envio do Crash Report adiado (fica gravado no cliente); Login Confirmation não é pedida pelo site (regra sem fonte) |
| 10-9, 14-23, 12-7, 12-13 | Returner Reward, diálogos do servidor, Spellbook, `ASSUMED` da mira | M | 10/14/12 | 10-9, 12-7 e 12-13 feito em 2026-12-18 (offline; Canary compilado) (parte 2); 14-23 adiado (gatilho do servidor não achado no `client.exe`) |
| 03-2, 03-27, 03-8 (Canary) | Adiado na Fase 1: com a feature OTCR 118 o Canary manda o 0xC8 noutro formato (`lookTypeEx` com looktype 0; wing/aura/effect/shader antes das cores quando a montaria é 0; pódio sem o bloco OTCR). O cliente lê o formato do Canary quando a feature está ligada e o oficial quando está desligada; o Canary deve passar ao formato oficial | M | 03 | feito em 2026-12-18 (offline; Canary compilado): os dois lados no oficial, bloco OTCR só depois do fim oficial; o ramo de dois formatos saiu do cliente (03-22 junto) |
| 04-7 (posição) | Adiado na Fase 1: o 0x8F oficial não grava a posição nas variantes 0 e 1, mas o Canary lê `getPosition` em `parseQuickLoot`; o cliente segue mandando a posição | P | 04 | refutado: o oficial grava a posição (`140686d00.c`, objeto `TWorldMapCoordinate`); cliente e Canary já batem |
| 02-4, 16-1 | Pódio de monstro: leitor do 0xC2, janela Configure Podium e envio do 0x9F. Movido da Fase 2 por decisão do usuário: o Canary conta no u16 raças que depois pula (02-N1) e o leitor oficial desalinharia. Depois disso, tirar a lista `PODIUM_OF_RENOWN` do menu "Customise Podium" (`gameinterface.lua`) | G | 02/16 | feito em 2026-12-18 (offline; Canary compilado); `PODIUM_OF_RENOWN` apagada (o 14-6 também ficou completo) |
| 03-8 (hireling, Character Info), 08-22 (C++) | Adiados na Fase 2: 0xD3 tipo 1 (o Canary lê o u32 e descarta; hireling no layout OTCR) e modo Character Info; leitor do 0xB1 (sem dados, lista de mundos e de tipos, bool da coluna de título) | M | 03/08 | hireling e 08-22 feitos em 2026-12-18 (offline; Canary compilado); Character Info adiado (não se sabe qual pedido abre o modo nem qual modo do 0xC8 responde) |
| 12-2, 09-9 (u16), L-3 | Adiados na Fase 2: tirar do Canary as 7 magias fora do `spells.json` 15.40 e depois do cliente; o Canary mandava o bônus do Monk no u16 do Hunting Task Shop do 0x5F; achar o pacote das linhas de origem dos valores de combate | P | 12/09/17 | 12-2 e 09-9 feitos em 2026-12-18 (offline; Canary compilado); L-3 adiado (pacote não confirmado) |
| Achados novos da Fase 1 | `m_lastPartyAnalyzerCall` sem uso; `Proto::ClientRefreshContainer` (0xCA) com nome antigo; fim do 0x87 em u8 | P | 16/09 | os dois primeiros feitos em 2026-12-18 (offline); fim do 0x87 adiado com o 09-2 |
| 09-5, 07-3 | Adiados na Fase 1: ordem do 0xBF na Convergence e na transferência; Home do 0xFC | P | 09/07 | pendente: não entraram nem na parte 1 nem na parte 2 |

#### Resultado da Fase 3 (parte 1: protocolo, 2026-12-18)

- **Como foi testado:**
  - **cliente:** compilado (`tools\build_local.cmd`, sem erro nem warning C, saída em `..\otclient-build\bin\otclient.exe`); rodaram as suítes offline novas, com os bytes que o Canary novo grava e o sentinela 0xEF depois de cada pacote: `fase3_protocolo` (38 casos), `fase3_podio` (11), `fase3_cyclopedia` (15), `fase3_hireling` (7), `fase3_magias` (6), `fase3_roda` (4) e `fase3_opcoes` (12), todas sem falha. As 64 suítes anteriores (Fases 1 e 2 e as antigas) também passaram, rodadas uma a uma; `fase1_leitura`, `fase2_render`, `hudmap`, `fase2_magias`, `fase2_interface` e `fase2_progresso` foram ajustadas ao formato novo (ícones com bool e lista extra, 0xC8 oficial, 7 magias fora, pódio em todo pódio, 5 tipos de mundo nos Highscores);
  - **Canary:** compilado (`D:\canary-build-compilar.cmd`, RelWithDebInfo, sem warning C) em `D:\canary-build\bin\canary.exe` (protocolo 15.40, `CLIENT_VERSION = 1540` em `src/core.hpp`); os `.lua` alterados passaram no `luajit -bl`. **Não subiu**;
  - **nada foi testado em jogo**, e nenhum dos dois executáveis novos foi instalado (o `canary.exe` e o `otclient.exe` serão trocados com backup em `backup-exe/` e conferência do protocolo).
- **Feito, nos dois lados:**
  - 0xC2 e 0x9F: leitor e envio novos, janela `game_creaturepodium` ("Customise Podium", `ConfigureCreaturePodiumDialog.qml`), "Customise Podium" em todo pódio; Canary conta só as raças que grava (02-N1, 02-4, 16-1, 14-6);
  - 0xC8 no layout oficial (visual(1,1,0) sem `lookTypeEx`; montaria e 4 cores sempre; bloco OTCR da feature 118 só depois do fim oficial, em todos os modos), no jogador, no pódio (modo 5) e no hireling (modo 3); 0xD3 tipo 1 e janela "Customise Hireling" (03-2, 03-22, 03-27, 03-8 hireling);
  - ícones de criatura com o bool e a lista extra; 0x8B tipos 14 e 15 (02-1, 11-34);
  - 0xA3 com 2 u32 (11-2, 16-2); 0xA0 com os 3 u16 (03-6); 0xCC tipo 1 com o u32 (13-1); 0x2B ação 1 lida pelo Canary (13-3, 11-1);
  - Team Finder: 0x2C sem o u8 a mais e com o líder primeiro, 0x2D com a contagem certa (11-3, 11-N1, 11-26);
  - Cyclopedia: 0xD7, 0xD6, 0xD8, 0xDA tipo 1, 0xE4 e 0xB1 (os dois sentidos) no layout oficial, com as telas de Bestiary, Charms e Highscores (08-1 a 08-6, 08-10, 08-11, 08-22);
  - 0xCE com o u32 só nas abas 1 a 5 (03-10, 08-26); 0xE6 com a categoria escolhida e as duas strings do Typo (14-4); 0x2E e a caixa "Allow All to Inspect Me" (13-4);
  - 7 magias fora do `spells.json` 15.40 tiradas do Canary e do cliente (12-2); u16 do Hunting Task Shop do 0x5F com os pontos da loja (09-9); total de venda do 0xF8 sem corte em uint32 (06-8, parte);
  - limpeza: `m_lastPartyAnalyzerCall` saiu; 0xCA chama-se `ClientExivaRestrictions`; `GameServerConfigureCreaturePodium` = 194.
- **Revisão depois da implementação (corrigido antes de fechar):** a lista do bestiário no pódio não mostrava o visual (o motor manda um Outfit vazio, não `nil`); o Ok do pódio contava visual de item (o QML só conta o looktype); `sendPodiumWindow` do Canary gravava só o u16 com montaria 0; a sonda `update-target` mandava 1 u32 no 0xA3; a 0xD3 ia ao módulo do hireling com qualquer tipo, e fechar a janela do hireling com Close engolia a troca de roupa seguinte do personagem (agora `parseSetOutfit` só passa o tipo 1); o NPC Enpa Rudra oferecia Mentor Other; sobravam prévias das 7 magias no Magical Archives; Highscores sem tipos de mundo com o Canary (que manda a lista vazia), caixas sem efeito no pedido e "No highscores available." com status 0; barra de "gets healed" com largura negativa; testes que passavam com qualquer valor (padrão do 13-4, bytes reais do 0x2E, visual das células do pódio).
- **Adiado:**
  - 09-1, 09-2 e o fim do 0x87 em u8, 09-7: dependem do 09-19 (u8 +0x58 de significado desconhecido) e de saber de onde o oficial tira custos, chances e limite de dust;
  - 03-8 Character Info e "Try Hireling Dress": sem fonte de qual pedido abre esses modos;
  - 03-10, inspecionar outro jogador: sistema sem regras confirmadas;
  - 06-8, vários registros de estatística; 06-10 (0xD1);
  - L-3: pacote das linhas de origem não confirmado.
- **Refutado:** 04-1 (a ação 3 do 0x90 pula a categoria no oficial) e 04-7 (o 0x8F oficial grava a posição nas variantes 0 e 1).
- **Suposições novas (`ASSUMED(15.40)`):** visual do 0xC2 como visual(1,1,1) e u16 +0x38 como raça escolhida; u32 do 0xC8 modo 3 e do 0xD3 tipo 1 como id do hireling; bool e lista extra dos ícones; os 3 u16 do 0xA0 e do 0xDA tipo 1; 2º u32 do 0xA3; u32 do 0xCC tipo 1; bools e u8 do 0xD6/0xD7/0xD8; s8 do 0xB1 como BattlEye escolhido, lista de tipos de mundo como os marcados e u8 do pedido como máscara de bits; 3º u8 do pedido 0xB1; strings vazias do Typo; id 0 do 0x2E como "Allow All to Inspect Me", padrão desmarcado e reenvio a cada entrada; 0 Market e 1 Leader no 0x2B; primeiro membro do 0x2C como líder; Elite Bounty fora do u16 do 0x5F.
- **Sobras, não mexidas:**
  - o Canary manda u16 0 no lugar da raça salva do pódio (`sendMonsterPodiumWindow`): a janela abre sem a criatura atual marcada;
  - `modules/gamelib/protocol.lua` ainda usa os nomes `ClientRefreshContainer` e `ClientInspectionCharacter` (valores 202 e 206 iguais) — corrigido na parte 2 (07-10);
  - o 0xC8 modo 4 (Character Info) é lido, mas o Canary não o envia: sem teste com bytes do Canary;
  - a marca `HIRELING_OUTFIT_CHANGING` do Canary continua depois de um Close (sem efeito: só um tipo 1 a usa);
  - a célula da lista do pódio repete a estrutura de `OutfitCell` (falta virar componente do design system);
  - textos do pódio e do hireling sem tradução em `data/locales`; nos Highscores o botão "Show Own Rank" sai cortado e alguns cabeçalhos não mudam com o idioma (defeitos anteriores);
  - o combo BattlEye dos Highscores mantém só "All Game Worlds" (sem fonte do valor de cada nome);
  - 09-9: nenhum teste automático prova a mudança do Canary (o layout do 0x5F não mudou).
- **Em jogo, depois de instalar os dois executáveis (o que olhar no cliente e no log do Canary):**
  - **login e mapa:** entrar com 1540; no log do Canary nenhum `Unhandled opcode`/`invalid packet size`, e no cliente nenhum "unhandled opcode" ou "packet has not been fully parsed"; criaturas com ícones (monstros de Bosstiary, membros da party) aparecem e se movem sem desalinhar;
  - **janela de outfit:** abrir com e sem montaria, com a feature OTCR ligada (wings, auras, effects, shaders nas listas) e trocar a roupa; Podium of Renown (0xC8 modo 5) com e sem montaria gravada;
  - **pódio de monstro:** "Customise Podium" no Podium of Tenacity (bestiário: visuais na lista, filtro, setas, Show Floor) e no Podium of Vigour (boss); Ok grava e o pódio no mapa mostra a criatura e a direção; no log do Canary, nenhum erro no `parseSetMonsterPodium`;
  - **hireling:** abrir a roupa do hireling ("Customise Hireling"), trocar e confirmar; abrir de novo e fechar com Close, depois trocar a própria roupa (tem de mudar);
  - **combate:** atacar e perder o alvo (0xA3); Impact Analyser com cura e dano (0xCC); Party Hunt Analyser trocando Market/Leader (no log, nada de erro do `parsePartyAnalyzerAction`); barra de mana shield do 0xA0;
  - **Team Finder:** com 2 personagens, publicar um time, pedir para entrar, aceitar e ver as duas janelas (0x2C do líder com o líder primeiro, 0x2D com a contagem certa);
  - **Cyclopedia:** Bestiary de criaturas nos estágios 0 a 3 (estrelas, loot, charm, elementos negativos, vários locais), visão geral de uma classe, Charms (desbloquear, atribuir, remover, Reset all), Highscores (mundos, 5 tipos, vocação, categoria, Show Own Rank, página sem dados), Character Info > General Stats (nível de magia especializado);
  - **Opções:** marcar e desmarcar "Allow All to Inspect Me" online (o Canary só descarta o 0x2E: conferir que não há erro no log);
  - **Bug report:** mandar Map e Typo (no log do Canary o relatório chega com a categoria certa);
  - **magias:** Spell List sem as 7 magias; NPC Enpa Rudra: "spells", "level" e "150" sem Mentor Other; no log do Canary nenhum `Spell "mentor other" not found`;
  - **Roda:** Monk com a quest Shrines of Insight e sem pontos comprados mostra só "Path of Insight" no tooltip; depois de comprar pontos no Task Board, a linha do Hunting Task Shop;
  - **Market:** estatística de venda de item caro (total acima de 4 294 967 295 não volta a 0).

#### Resultado da Fase 3 (parte 2: sistemas, 2026-12-18)

Por decisão do usuário, esta parte pôde mudar também o banco (só por migração nova do Canary, sem `DROP`, `DELETE` ou `TRUNCATE`) e o site (`D:\OT SERVER\WEBSITE`). Originais de tudo o que foi editado no Canary e no site em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18\<caminho relativo>` (site em `...\WEBSITE\<caminho relativo>`); lista arquivo por arquivo em [historico-canary.md](../historico-canary.md).

- **Como foi testado:**
  - **cliente:** compilado (`tools\build_local.cmd`, EXIT 0, saída em `..\otclient-build\bin\otclient.exe`, não copiado para a raiz); suítes offline novas, com os bytes que o Canary novo grava e o sentinela 0xEF: `fase3b_par` (21 casos), `fase3b_store` (21), `fase3b_amigos` (18), `fase3b_mapa` (15), `fase3b_login` (18) e `fase3b_eventos` (25), todas sem falha; as 69 suítes anteriores (Fases 1, 2 e 3 parte 1 e as antigas) também passaram, rodadas uma a uma no exe novo;
  - **Canary:** compilado (`D:\canary-build-compilar.cmd`, EXIT 0, sem warning C) em `D:\canary-build\bin\canary.exe` (protocolo 15.40, `CLIENT_VERSION = 1540`); 22 `.lua` alterados ou novos, migrações 66 e 67 incluídas, passaram no `luajit -bl`. **Não subiu**;
  - **banco:** migrações `data-otservbr-global/migrations/66.lua` e `67.lua` escritas (só `CREATE TABLE IF NOT EXISTS`, chaves estrangeiras com `ON DELETE CASCADE`), **não rodadas**; o `schema.sql` continua no `db_version` 65 e sem as tabelas novas (uma instalação nova as cria pelas migrações);
  - **site:** `php -l` sem erro nos 10 PHP alterados ou novos; PHPUnit filtrado (ClientLogin, TwoFactor, AccountRequirement, SuspiciousLogin, PasswordReset, AccountSecurity) com SQLite em memória: 54 testes, 318 asserções, todos passaram; nada de `artisan migrate`, `composer` ou `npm`;
  - **nada foi testado em jogo**, e nenhum executável novo foi instalado. Cliente e Canary precisam ser trocados **juntos**: o 0xE9 (u32 só nos diálogos tipos 2 e 6), o id de skill do 0x75 tipo 5 e o hello "OTCR" mudaram dos dois lados.
- **Feito:**
  - **protocolo e identificação** (01-7, 07-10, 12-13): o `0x0A` leva o SO oficial (5 Windows e Linux, 6 Mac, `ASSUMED(15.40)`) e, depois do `0x17`, o cliente manda uma vez o hello `0x32` opcode 0 "OTCR"; o Canary responde `0x43` + `0x32` opcode 0, marca `client.otcr` (Lua: `Player.isUsingOtClient`, Task Board, calendário, Daily Reward) e reenvia o visual OTCR das criaturas já na tela; extended opcodes mandados antes da liberação esperam numa fila (até 32); espectador de livestream só liga o OTCR se o transmissor for OTCR. Constantes `ClientGetOfferDescription` (0xE8), `ClientStoreEvent` (0xE9), `ClientExivaRestrictions` (0xCA) e `ClientInspectPlayer` (0xCE) no C++ e no `protocol.lua`. Byte de mira do 0x96 com `ASSUMED(15.40)` nos dois lados (escritor oficial não achado);
  - **Store** (07-6, 07-7, 07-8, 06-12, 07-9, 07-10, 07-14, 01-14): 0xE1 lido inteiro (tipos 2, 4 e 6) e gravado pelo Canary no layout oficial; Transaction Details pelo 0xC9/0xCB (`MarketCoinTransactionDetails.qml`, duas formas; o extended opcode 225 saiu); Hireling Name Change pelo 0xDB/0xEC, cobrado só depois do nome válido; 0xE9 condicionado ao tipo do diálogo, como no `140686700`; 0xE8 enviado uma vez por oferta sem descrição; Character World Transfer em 2 passos (oferta 65004, 750 coins) e Main Character Change (oferta 65005, 250 coins, grava `character_options.main`); ficha nova `store/dialogos-de-compra`;
  - **amigos** (05-1): 0x74 de todos os tipos e 0x81 de todas as ações, com os números das tabelas de enum protobuf do `client.exe`; abas Friend List, Invitations, Search, Badges e Friends Config; Canary `FriendSystem` (`data/libs/systems/friends.lua`) e módulo recvbyte 129; migração 66 (5 tabelas `account_friend*` e `account_badge_visibility`); ficha nova `social/amigos`;
  - **mensagem da guild** (05-5): 0x9B → 0xAE → 0x9C; líder ou vice-líder edita (`ASSUMED(15.40)`), 255 caracteres, grava `guilds.motd` (o Canary passou a ler a coluna em `IOGuild::loadGuild`);
  - **Cyclopedia Map** (08-12): 0xDD subtipos 1 a 11 (o decompilado mostrou a posição nos subtipos 0, 2, 5 e 6 e o subtipo 10), 0xDB nas 3 formas; estado de exploração na tela (cores, progresso, Start Discovering, Reset Points of Interest, passagens, área atual, doação com confirmação); Canary com exploração por jogador no KV (sem migração), 7 pontos por subárea achados a 1 sqm (`ASSUMED(15.40)`) e 445 subáreas geradas do `map-*.dat`; ficha nova `cyclopedia/mapa`;
  - **login web e conta** (01-5, 01-6, 01-13, 01-14, 07-15, 10-9): chaves oficiais no pedido (`stayloggedin` de verdade, `clienttype`, `clientversion`, `operatingsystem`, `assetversion`, códigos e `trusteddevicetoken`), campos novos da resposta, status `frozen`; janelas Two-Factor (autenticador e e-mail com Resend), Device Verification, Login Confirmation e Trusted Device (migração 67, `account_trusted_devices`; o site esquece os aparelhos ao ligar ou desligar a 2FA e ao trocar ou recuperar a senha); Character Auction Won (`session.charactertradepayments` dos leilões em status 2); Welcome back! (desligado até `OT_RETURNER_INACTIVE_DAYS`); Error Report (`client_crashreport`, grava no cliente); About pelo `AboutDialog.qml`; fichas novas `login/login-confirmation`, `welcome-back`, `character-auction-won`, `error-report` e `dois-fatores` refeita;
  - **eventos e diálogos** (14-15, 13-14, 12-7): Info Banners pelo `InfoBannerWrapper.qml` (outfit, addon, montaria, skill pelo id do fio oficial 1 a 8, magia desbloqueada, fila de até 5 sem repetidos) e `ProtocolGame::sendGameEvent` no Canary, com envio automático em `addOutfit`, `addOutfitAddon`, `addMount`, `addTitle` e `learnSpell`; caixa "Quick Loot Nearby Corpses" nas páginas Gameplay e Basic, variante 1 ou 0 no quick loot pelo mouse, e o Canary saqueia o campo do jogador e os 8 vizinhos na variante 1; Spellbook (`ShowSpellBookDialog`) para spellbooks só de leitura.
- **Revisão depois da implementação (corrigido antes de compilar):** os 24 problemas da revisão eram reais e foram corrigidos: extended opcode do `onGameStart` perdido antes da liberação (fila); espectador de livestream sem OTCR; `api.isOtClient` do Task Board ainda pelo SO; visual OTCR perdido no login (`resendOTCRVisibleData`); comentário do `guild_motd.lua`; 0xE9 com u32 em todo evento 0 e 3 (cliente, Canary, teste e ficha); 0xC9/0xE9/0xEC caindo no exhaust sem resposta; hireling com modal sem resposta da Store; principal oculto na lista de amigos e atividade de personagens ocultos na busca; `ASSUMED` do byte de addons; busca sem atualizar depois de Invite ou Blacklist; subárea anterior presa em "em andamento" depois de começar outra; `istournamentworld` (não existe no `client.exe`) tirado do cliente, do site e dos testes; Trusted Devices não esquecidos ao ligar a 2FA ou trocar a senha; `crashReportSeenSize` sem salvar; **id de skill do 0x75 tipo 5 diferente do oficial no Canary** (grave: Sword aparecia como Fishing); `ASSUMED` do bounty; fila dos banners sem limite.
- **Adiado:**
  - 14-23 (Nagging, Survey, Important Balancing, ShowImage): não foi achado qual pacote ou evento do servidor dispara as ações internas do `client.exe` (`SHOW_NAGGING_DIALOG`, `OPEN_URL_SURVEY`, `handleShowImageDialogGameAction`); os casos 4, 0xB, 0xC e 0xF do 0x75 podem ser isso, sem confirmação; falta o Ghidra nessas funções;
  - 01-14, envio do Crash Report: o oficial manda a tibia.com; aqui o relatório fica em `crashreport-<data>.txt` (o site não tem rota);
  - Login Confirmation pedida pelo site, Device Verification e Returner ligados por padrão: sem regra oficial de quando pedir (o cliente já trata as respostas);
  - fora desta rodada e sem fonte nova: 09-1, 09-2, 09-7, 06-8 (estatísticas), 06-10, 03-8 Character Info, 03-10 e L-3; 07-3 e 09-5 não entraram em nenhuma das partes.
- **Refutado:** nada.
- **Suposições novas (`ASSUMED(15.40)`):** SO 5/6 no `0x0A` e o hello "OTCR" (extensão do projeto); bool depois do id no 0xE1, ordem das 5 condições e dos tipos de PvP, diálogo do tipo 6; significado dos eventos 0 a 3 do 0xE9 e a escolha do personagem no tipo 4 (evento 1 com nome ou evento 2 com u8); dois u32 do 0xDB; moeda 1 = Tibia Coins e valores em módulo no 0xCB; preços das ofertas 65004 e 65005; u32 final da entrada de amigo, bool do convite, addons e item do visual, padrões de Friends Config, grupo inicial de quem convidou; regra de quem edita a mensagem da guild e o limite de 255; sentido dos campos do 0xDD, 7 pontos por subárea e achado a 1 sqm; `clienttype`, `operatingsystem`, `assetversion`, `errorCode` 6, `deviceverification`, `session.trusteddevicetoken`, chave `sms`; formatos do aviso de pagamento; ordem dos kinds do cosmético e u16 do bounty como raça; padrão desmarcado de "Quick Loot Nearby Corpses" e a variante 2 do atalho; ids de spellbook.
- **Feito na instalação (2026-12-18):** os bytes 129 (amigos) e 219 (Cyclopedia Map) foram registrados no `data/modules/modules.xml` do Canary, e o 0xE8 deixou de ser segurado em `shouldDispatchRecvbyteModuleForProfile` (o módulo `gamestore` responde com 0xEA). Canary recompilado; `otclient.exe` e `canary.exe` instalados com backup (`backup-exe/2026-12-18-before-fase3b/` e `canary-main/backup-exe/2026-12-18-fase3b/`); dump do banco antes das migrações em `D:\OT SERVER\backup\auditoria-fase3b-2026-12-18\otservbr-global-antes-migracao-66-67.sql`; o servidor subiu sem erro e as migrações 66 e 67 rodaram (`db_version` 67, 6 tabelas novas). Nada testado em jogo ainda.
- **Sobras, não mexidas:**
  - Canary: `schema.sql` sem as tabelas das migrações 66 e 67 (`db_version` 65); `login.lua:175` ainda registra `StoreHistoryDetails` (por isso `store_history_details.lua` virou stub); `CyclopediaMapData_t` sem o 11; o comentário do `parseQuickLoot` (`protocolgame.cpp:2727-2730`) diz que a variante 1 pega só o campo clicado, mas `Game::playerQuickLoot` agenda `playerLootNearby` (campo do jogador e vizinhos); forma 1 do 0xCB nunca enviada; lista de mundos do World Transfer vazia; doação do mapa sem efeito, e raids, passagens, criaturas, Bestiary e bônus de velocidade sem quem os mande; título do personagem vazio no 0x74; ação 14 (SETCHARACTERTITLE) sem reenviar o 0xDA; banners de líder (14), área (15/16), quest, bounty, weekly, bosstiary e proficiência sem chamada; títulos automáticos sem banner;
  - cliente: o ramo `GameMinimapRemove` do `parseAutomapFlag` lê um byte a mais no subtipo 0; `game_cyclopedia.lua` não chama `Cyclopedia.unregisterMapPackets()` nem desfaz o `connect` do `onGameStart`/`onGameEnd`; raids, criaturas e Bestiary do mapa são lidos mas não aparecem; a tela de detalhes do amigo (`characterInfoDialog`) não foi feita; `protocollogin.lua` (sem uso) ainda chama `g_game.getOs`; Promotion Unlocked sem banner (tipo do 0x75 desconhecido); textos novos sem tradução em `data/locales`; o log da sessão que caiu não entra no Error Report (o `otclient.log` é recriado a cada abertura); o Cyclopedia Map ficou sem captura (abrir o mapa offline exige sessão);
  - livestream: entre a chegada do espectador e o hello dele, um pacote OTCR do transmissor ainda pode chegar cru; com espectador no cliente oficial e transmissor OTCR o desalinhamento continua;
  - `01-login-conta.md` ainda cita `istournamentworld` na correção do 01-6 (registro histórico, com nota).
- **Em jogo, depois de registrar os bytes 129 e 219, fazer o dump do banco, instalar os dois executáveis (com backup em `backup-exe/` e conferência do protocolo 15.40) e subir o servidor:**
  - **banco:** no log do Canary, as migrações 66 e 67 rodam sem erro; conferir que existem `account_friends`, `account_friend_invites`, `account_friend_blacklist`, `account_friend_settings`, `account_badge_visibility` e `account_trusted_devices`, e que `server_config.db_version` passou a 67;
  - **login web (cliente e site):** entrar com 1540 com e sem "Stay logged in" (no `account_event` do site o cliente aparece; o `sessionkey` dura 7 dias só com a caixa); conta com autenticador (só dígitos), conta com 2FA por e-mail (Resend, código errado, código certo com Trusted Device marcado, e o login seguinte sem pedir código); ligar e desligar a 2FA no site e trocar a senha: o aparelho confiável deixa de valer; conta congelada só na economia entra com aviso; leilão vencido aguardando pagamento abre "Character Auction Won" depois da lista, e "Remind Me Later" silencia até um leilão novo;
  - **identificação:** no log do Canary nenhum `Unhandled opcode`/`invalid packet size`; o idioma do `client_locales` chega (fila do extended opcode); wings, auras e shaders das criaturas já na tela aparecem logo no login; Task Board reconhece o OTClient; com o cliente oficial 15.40, o login continua sem o 0x43;
  - **Store:** Details de uma linha do histórico (Loading Data → dados; clicar logo depois de trocar a página não fica preso); comprar "Main Character Change" (escolher, Buy Now; `character_options.main` muda no banco e o site mostra o principal novo; Cancel não cobra), "Character World Transfer" (condições reais, Next desligado sem mundos, nada cobrado) e a troca de nome do hireling (com um e com dois hirelings, nome inválido, cancelar o modal: a janela "Processing" sempre fecha); no log, nenhum erro em `parseStoreEvent`, `parseSetHirelingName` ou `parseGetTransactionDetails`;
  - **amigos (2 contas):** buscar a outra conta, convidar, aceitar como Friend, trocar para Close Friend e Contact, Unfriend, Blacklist e Remove from Blacklist; Friends Config gravada (`account_friend_settings`) e respeitada na busca; Badges com Display; personagem oculto no site não aparece nem revela atividade;
  - **mensagem da guild:** como líder, "Edit guild message" na aba da guild, gravar, ver a mensagem no canal e em `guilds.motd`; como membro comum, a edição é recusada; mudar o MOTD pelo site e relogar;
  - **Cyclopedia Map:** cores das subáreas, Start Discovering, achar os 7 pontos andando (subárea completa em verde), começar outra subárea (a anterior volta a branco), Reset Points of Interest, área atual ao andar, passagens com filtro; Donate pede confirmação e não tira ouro;
  - **eventos:** subir skill (o banner mostra a skill certa: Sword, Club, Axe, Distance, Shielding, Fishing), ganhar outfit, addon, montaria, título e magia nova (um banner cada), Attack Stopped, Capacity Limit repetido não enfileira duplicatas;
  - **Quick Loot:** com "Quick Loot Nearby Corpses" ligado, o clique num corpo saqueia o campo do personagem e os vizinhos; desligado, só o corpo de cima; o atalho de área continua;
  - **diálogos:** ler um spellbook (janela Spellbook, Magical Archive abre a Cyclopedia); Options > Help > Info (About); forçar uma queda do cliente e, na abertura seguinte, o Error Report aparece e grava `crashreport-<data>.txt`.

### Fase 4: visual e design system

Por decisão do usuário a Fase 4 entrou inteira, só no cliente, com a migração 15-4/15-18 feita por grupos de telas disjuntos ("Tudo, migração por partes"). O Canary e o site não foram tocados.

| Id | O quê | Esf. | Área | Situação (2026-12-18) |
|---|---|---|---|---|
| 15-1, 15-2 | Tooltip (500 ms, acima do cursor); arrasto só pelo título | M | 15 | 15-1 feito em 2026-12-18 (offline); 15-2 parcial: arrasto só pela faixa de 17 px feito; o limite 1000 x 630 está pronto (`&limitToDialogMax`), mas não foi ligado no `TibiaDialog` porque cortaria o Market (1000 x 645) |
| 15-4, 15-18 | `Label` antigos e cores hex nas telas | G | 15 | parcial: telas oficiais migradas em 9 grupos (lista em "Resultado da Fase 4"); adiados a base `Label`/`FlatLabel`/`GameLabel` de `10-labels.otui`, os módulos de desenvolvimento e `mods/`, o `game_shop` (loja de OTServ) e as cores de dados em Lua (Roda, `healthcircle`, `gamelib`, `corelib`); ficam em hex as cores sem token oficial, com comentário |
| 15-5, 15-6, NOVO-1 (15), 15-7, 15-8, 15-12 | Elide, menu de contexto, rolagem, ComboBox, checkbox/radio oficiais | M | 15 | 15-6, NOVO-1, 15-7 e 15-8 feitos em 2026-12-18 (offline); 15-5 parcial (`text-elide` no motor e em `TibiaButton`, `TibiaTableCell` e `TibiaTextElide`; o `TibiaText` base ficou sem, 346 usos a conferir com captura); 15-12 refutado na parte do checkbox/radio (as tiras são pixel a pixel as imagens oficiais de `skin/classic`) e adiado na parte das imagens sem uso (Fase 5, junto com 15-9 a 15-11) |
| 15-16, 15-17 | `html.css` e o guia `design-visual.md` alinhados ao design system | M | 15 | feito em 2026-12-18 (offline); o link do HTML ficou sem sublinhado (não há `Verdana Bold-11px` sublinhada em `data/fonts`) |
| 10-8 | Ícone Promotion Point Elite montado com as imagens do rcc (hoje recortado de print) | P | 10 | feito em 2026-12-18 (offline) |
| 02-10, 02-11 | Ícones oficiais de latência (15x15); balão em 288 px | P | 02 | 02-11 feito em 2026-12-18 (offline); 02-10 parcial: ícones e texto oficiais feitos; a marca `optimized-connection-stability` está pronta e escondida (sem fonte para o estado) e o texto do FPS continua `%.2f fps` |
| 03-12, 03-13, 03-17, 03-21 | Blessings, Inspect e Skills com textos e imagens oficiais | M | 03 | 03-12 e 03-17 feitos em 2026-12-18 (offline); 03-13 parcial (o botão da Store abre a categoria Blessings, não a oferta da bênção); 03-21 parcial (faltam as linhas do XP Gain Rate que dependem dos 3 u16 finais do 0xA0, lidos e descartados no C++) |
| 04-8, 04-12, 04-16, 04-19 | Manage Containers, Stash, janela de quantidade, tooltips | M | 04 | feito em 2026-12-18 (offline) |
| 05-10, 05-25, 05-11, 05-14, 05-15 | Exiva 450 px, troca, console com 1000 linhas, menu VIP | M | 05 | 05-10, 05-25 e 05-14 feitos em 2026-12-18 (offline); 05-15 feito e refutado em parte ("Add new group" já é o texto oficial do menu; o "Add VIP group (...)" é o título do diálogo); 05-11 parcial (textos e dicas feitos; casas de 37 px adiadas até haver print oficial da troca) |
| 06-11, 11-8, 11-13, 11-14, 11-16, 11-24 | Market, controles de combate, Battle List, Team Finder | M | 06/11 | 06-11, 11-8, 11-13, 11-14 e 11-24 feitos em 2026-12-18 (offline); 11-16 parcial (alturas e botão de filtros feitos; o brilho de fiendish, líder e minion pede um estado novo no `TibiaBattleListEntry`) |
| 12-6, 12-19, 13-19, 13-20, 13-N1 | Barra de cooldown; seletor de analisadores; Frame Rate Limit | M | 12/13 | 12-6, 13-19, 13-20 e 13-N1 feitos em 2026-12-18 (offline); 12-19 refutado (já estava certo: `cooldown.otui:127` tem "Ultimate Strikes") |
| 14-12, 14-14, 14-18, 14-19, 01-17, 01-18 | Modal, Info Banners, sidebar e tooltips; janela e dica do login | M | 14/01 | 14-12, 14-18, 14-19 e 01-18 feitos em 2026-12-18 (offline); 14-14 refutado (feito na Fase 3, parte 2); 01-17 parcial (1020 x 650 e fundo sem partículas feitos; a caixa "Please Wait" pede carga assíncrona dos arquivos do jogo) |

#### Resultado da Fase 4 (2026-12-18)

- **Como foi testado:**
  - compilado (`tools\build_local.cmd`, sem erro; saída em `..\otclient-build\bin\otclient.exe`, **não** copiado para a raiz, que continua com o exe anterior). Tocaram o C++ só o 15-5 (elide em `uiwidget.h`, `uiwidgettext.cpp`, `uiwidget.cpp`, bindings `setTextElide`/`isTextElide`/`isTextElided` em `luafunctions.cpp` e `meta.lua`) e o 02-11 (`statictext.cpp`);
  - suítes offline novas, uma por grupo, todas sem falha no exe novo: `fase4_componentes_base` (26 casos), `fase4_inicio_e_topo` (14), `fase4_jogador_status` (16), `fase4_interface_inventario_depot` (33), `fase4_console_social_opcoes` (29), `fase4_battle_social_market` (22), `fase4_dialogos_e_barra` (34), `fase4_analisadores_cooldown_barras` (16), `fase4_tarefas_recompensas` (31) e `fase4_loja_cyclopedia_outros` (14);
  - as suítes anteriores foram rodadas de novo no exe novo e passaram, menos a `fase2_render` (5/1 numa rodada, 6/0 em outra: o caso "02-9 texts on the tile" oscila desde antes da Fase 4). `bugreport`, `fase3_protocolo`, `hudmap` e `fase2_render` passam os casos, mas o script marca TIMEOUT porque o cliente não fecha sozinho depois do `parseTestBuffer`/`playRecord` (já acontecia);
  - capturas antes e depois de cada grupo pelo módulo temporário de captura (jogador e pacotes simulados), com os 4 cantos ampliados nas molduras mexidas (modal, NPC trade, Compendium, Exiva, botões, lista de servidores, histórico de Blessings, tabelas do Market); as do catálogo foram atualizadas por `tools/capturas_catalogo.py`;
  - **nada foi testado em jogo**.
- **Feito, por grupo:**
  - **componentes base** (15-1, 15-2, 15-5, 15-6, NOVO-1, 15-7, 15-8, 15-16, 15-17, 02-11): tooltip pelo `Tooltip.qml` (estilos `TibiaTooltip`/`TibiaTooltipBox`, tokens `&tooltip-delay` 500 e `&tooltip-font`; `TibiaGuiHelp` com atraso 0); `TibiaDialog` arrasta só pela faixa de 17 px (`&dragByHeader`; `WindowHigh` desliga); `text-elide` no motor; menu de contexto com linhas de 16 + 3 (`entry-spacing`), `TibiaContextMenuShortcut`, `TibiaContextMenuSeparator` e largura sem o mínimo de 190; passo de 20 px nas áreas de rolagem (`&scrollbar-step`); combo com opção desativada, dica por opção e lista de até 400 px (`&combobox-popup-max-height`); `html.css` pelo design system; `DarkField` pelos tokens novos `$frame-sunken-dark`/`-light`; `ActionAssignWindow`, caixas de mensagem e `ProgressRect` pelos tokens; balão de fala em 288 px; estilo novo `TibiaTableCellWarning`;
  - **início e topo** (01-17, 01-18, 02-10): janela de 1020 x 650 e fundo só com a imagem; dica "Hint" oficial; ícones de latência do rcc (15x15) e texto `latency_text`;
  - **jogador** (03-12, 03-13, 03-17, 03-21): Blessings (textos do `.qm`, quadros do rcc, dither, botão Store, histórico em `TibiaTableView`), Inspect (largura 482, dicas, botão de copiar do rcc), Skills (dicas de stamina e XP Gain Rate, botão XP Boost do rcc);
  - **interface, inventário e depot** (04-8, 04-12, 04-16, 04-19, 11-8, 14-18): Manage Containers com confirmação e dicas, "Weapons: Axes", janela de quantidade do `SelectObjectAmountDialog.qml`, botão do Store inbox, dicas dos controles de combate e Expert desativado, setas da sidebar com as imagens do rcc;
  - **console, social e opções** (05-10, 05-25, 05-11, 05-14, 05-15, 13-N1): Exiva de 450 px com 2200 caracteres por caixa, troca com "wait for partner" e dicas, console com 1000 linhas (migração única do valor salvo), títulos do VIP, Frame Rate Limit de 10 a 200 com "No Frame Rate Limit" separado (migração do 501 e de valores salvos);
  - **Battle, social e Market** (06-11, 11-13, 11-14, 11-16, 11-24): Class/Tier ativos só quando valem, dicas Show/Hide, menu do clique direito sem itens inventados, alturas da Battle List, Team Finder com os textos oficiais;
  - **diálogos e barra** (14-12, 14-19): modal pelo `ServerModalDialog.qml` (3 a 10 linhas de 16 px, sem hover vermelho), dicas abrir/fechar da barra de botões;
  - **analisadores, cooldown e barras** (12-6, 13-19, 13-20): barra de cooldown pelo `CooldownBar.qml` (moldura do rcc, sombra 0.7, barra de 2 px, relógio único), seletor de analisadores com `TibiaButton` e a regra Premium, "Hunt Analyser";
  - **tarefas e recompensas** (10-8): ícone Elite montado com as imagens do rcc;
  - **migração 15-4/15-18** (ids mantidos, cada tela com captura antes e depois): ver a lista abaixo.
- **Módulos migrados (15-4/15-18):** `client_topmenu`, `client_bottommenu`, `client_serverlist`, `client_locales`, `client_background`; `game_blessing`, `game_inspect`, `game_skills`, `game_healthinfo`, `game_playerdeath`; `game_inventory`, `game_containers` (`container.otui`), `game_stash`, `game_depotsearch`, `game_quickloot`, `game_interface` (`gameinterface.otui`, janela de quantidade); `game_console` (console, diálogos de canal, Exiva), `game_viplist`, `game_playertrade`, `client_options` (tabela de atalhos); `game_battle`, `game_partylist` (dicas), `game_social`, `game_market` (cores de oferta duvidosa); `game_notifications` (Info Banner), `game_textwindow`, `game_npctrade`, `game_compendium`, `game_tutorial`, `game_lenshelp`, `game_modaldialog`; `game_cooldown`, `game_analyser`, `game_spelllist`, `game_actionbar` (`actionbutton.otui`), `game_hotkeys` (Hotkeys manager); `game_taskboard`, `game_prey`, `game_imbuing` (novo design), `game_anniversary`, `game_rewardwall`, `game_questlog`; `game_charactertrade`, `game_store` (`game_store.lua`, `purchasedata.lua`, Try Hireling), `game_bugreport`, `game_highscore`, `game_lootsplitter`; e nos estilos globais `10-windows.otui` (`ActionAssignWindow`, `RulesWindow`), `30-messageboxes.otui`, `10-progressbars.otui` (`ProgressRect`), `15-boxes.otui` (`DarkField`) e `20-popupmenus.otui`.
- **Ficaram para depois (15-4/15-18):** a base `Label`/`FlatLabel`/`GameLabel` de `data/styles/10-labels.otui` e a fonte do texto da caixa de mensagem (mudariam de uma vez todas as telas ainda não migradas; fazer depois com capturas gerais); `mods/game_bot` (163 `Label`, 98 hex no `.otui`, 116 no Lua), `mods/game_tasks`, `mods/game_itemselector`, `mods/client_textedit`, `modules/game_soundDebug`, `dev_otui`, `game_htmlsample`, `game_shaders`, `client_debug_info`, `client_terminal`, `updater` e `game_joystick` (fora das telas oficiais); `game_shop` (loja de OTServ pelo extended opcode 201, sem tela oficial); cores de dados em Lua (`game_wheel` 471, `game_healthcircle` 18, `gamelib` 27, `corelib` 24); `containers.lua` e `widgets/statsbar.lua` (hex no Lua); Cyclopedia (`character1410`, `house`, `map`, `utils.lua`) e `wheelMenu.otui` (hex sem valor oficial); `game_shortcuts` (sobreposição do modo mobile, sem tela oficial).
- **Hex que ficou de propósito, com comentário:** cores sem token oficial nem valor no `TibiaStyle` (bordas da action bar `#292929`/`#747474` em `gameinterface.otui`, `#00000099` da placa da build, `#272727` e chanfros do Task Board/Prey/Imbuing, azul do Premium no Imbuing, cores medidas do Calendário e da Weekly, `#373737` do Character Auction, `#ffe1b5` do Info Banner, `#35210d` da Reward Wall e as linhas do popup de Dawnport, que são literais do QML; fundos do tutorial e do Lens Help, que pedem tokens novos `&lenshelp-background`, `&lenshelp-border`, `&tutorial-background`; cores de barras `red`/`green`/`#4444ff` e `#008000` do XP Analyser).
- **Revisão depois da implementação (corrigido antes de fechar):** a revisão de cada grupo achou problemas em todos; os reais foram corrigidos: altura do combo com `menu-scroll` (Character Trade, Depot Search); `VipPopupMenuButton` com 19 px fixos; separadores dos menus de contexto com a margem antiga (Battle, containers, party, Skills, Cyclopedia); endereço longo da Server List por cima do protocolo (agora `TibiaTextElide`); texto da latência durante a medição; soltar item sobre o ícone de ping; histórico de Blessings sem dica e perdendo o vermelho ao escolher a linha (`TibiaTableCellWarning`); `BlessPremiumButton` herdando `TibiaPremiumStateButton`; texto do Stop branco (a `cipsoftFont-wide` não vem pintada); mensagem da janela de quantidade com 169 px; Quick Loot e Search Locker herdando `TibiaListRow` e o X desativado com `TibiaDisabledOverlay` em vez da imagem não oficial; destaque do Stash pela regra do `StashDialog.qml`; **migração do Frame Rate Limit apagava o limite salvo** (grave); medidas da Exiva (5 e 17); rodapé da Exiva e botões HTML com o texto no alto; barras de rolagem cobrindo a moldura do modal, do NPC trade e do Compendium (borda transparente de 1 px); textos dos botões do NPC trade; botão do tutorial 108 x 20; espaçamento do cooldown (passo 25) e do seletor de analisadores (passo 22) pela regra de âncora do OTUI; seleção do Hotkeys manager (token novo `&list-selection-overlay`); Class/Tier ativos depois de limpar a busca do Market; dicas da Party List; ícones dos filtros da Battle deslocados como o `TibiaButton.qml`; busca do Social (2 letras e `TibiaDisabledOverlay`); Character Trade (Confirm desativado em cinza, preço inválido em red1, notificações em Dialog); Bug Report em `$text-error`; Highscores com `TibiaVerticalSeparator`; testes que passavam também com o código antigo. Depois das capturas, mais três regressões do próprio ajuste foram achadas e corrigidas: `TibiaTableCellWarning` inserido no meio do `TibiaTableCell` (as tabelas perderam o separador e o estado apagado), botões HTML com `padding 0 5` (texto colado em cima; voltou a `5 5`) e as linhas do modal cobrindo a moldura (`--padding 1`).
- **Recusado na revisão:** `#F4F4F4` no texto dos botões verdes do tutorial (a `cipsoftFont` já vem pintada; tingir escureceria); "linhas do modal invertidas" (não era defeito: a primeira linha já saía `#484848`; só o texto do resumo estava errado); o Confirm sobre 13 px do Select no tutorial (mesma posição do `VocationSelectionPopup.qml`).
- **Adiado:**
  - 15-4 base `Label` e os módulos acima (ver "Ficaram para depois");
  - 15-2, limite 1000 x 630 ligado no `TibiaDialog`: falta conferir a altura oficial do Market (hoje 645);
  - 15-5, `text-elide` no `TibiaText` base: 346 usos para conferir com captura;
  - 15-12, imagens não oficiais sem uso em `data/images/ui` (vai com 15-9 a 15-11, Fase 5);
  - 11-16, brilho de fiendish, líder e minion no `TibiaBattleListEntry`;
  - 05-11, casas de 37 px da troca (sem print oficial);
  - 01-17, caixa "Please Wait" (carga assíncrona em `game_things` ou no C++);
  - 02-10, marca `optimized-connection-stability` (sem fonte do estado) e `%L1 fps`;
  - 03-13, abrir a Store direto na oferta da bênção; 03-21, linhas do XP Gain Rate pelos 3 u16 finais do 0xA0;
  - traduções dos textos novos em `data/locales` (só os do início e topo entraram em `pt.lua`; Open Channel, Report, Exiva, troca, VIP, Frame Rate, combate, sidebar, Manage Containers e outros saem em inglês);
  - tokens que faltam: `&margin-cooldown-bar`, `&cooldown-bar-height`, `&cooldown-bar-icon-overlay-opacity`, `&lenshelp-background`, `&lenshelp-border`, `&tutorial-background` e o verde `#008000` do XP Analyser.
- **Refutado:** 12-19 (já certo), 14-14 (feito na Fase 3, parte 2), 15-12 na parte do checkbox/radio (tiras idênticas às imagens oficiais), 06-11 na parte dos controles (já herdavam os componentes), 05-15 em parte (o texto do menu já era o oficial).
- **Suposições novas (`ASSUMED(15.40)`):** limites 250/500 ms da latência e o valor 0 mostrado durante a medição; ordem das condições e significado dos dois u8 da penalidade do 0x9B; ordem dos quadros do ícone de bênção; `colorMessage != 0` como linha perdida; limites de 40 h e 14 h da stamina; azul do objeto na tabela de atalhos; ordem do menu da Battle List e a entrada direta no time do Team Finder; tier máximo por classe no Market (n até n, classe 4 e "All" até 10); clique do botão Premium do seletor de analisadores (só a dica).
- **Sobras, não mexidas:** `data/particles/background_particles.otps`, `data/images/inventory/purse.png`, `data/images/ui/topstats_button_panel.png`, `data/images/game/analyzer/*Button.png` e `modules/game_shop` sem uso ou fora do oficial; estilos `ThickProgressBar`, `HealthBar` e `ManaBar` apontam para imagens que não existem (já era assim); `npc_trader.lua` com 3 hex no Lua; `docs/referencia/interface.md` sobre `<button>` (revisto nesta fase); janela "Add to VIP list" e estados do Stash sem captura; a janela da Exiva continua com altura fixa de 480; o tooltip do botão de postura escolhido não aparece (o projeto o desativa).
- **O que falta:** instalar o exe novo na raiz (fechar o cliente, backup em `backup-exe/`, conferir o protocolo 15.40) e o roteiro em jogo abaixo; depois, a base `Label` e os módulos adiados, e as traduções.
- **Em jogo, depois de instalar o exe:**
  - **tooltips:** passar o mouse num botão e esperar: a dica abre depois de meio segundo, acima do mouse e sem sair da janela; mexer o mouse ou clicar a esconde; o `?` das Opções abre na hora;
  - **diálogos:** arrastar uma janela pelo título (arrasta) e pelo meio (não arrasta); botão com texto longo termina em "..." e mostra o texto inteiro na dica;
  - **menus de contexto:** clique direito no mapa, num item, na Battle List e no VIP: linhas de 16 px com 3 px de vão, atalhos alinhados, separadores, largura pela maior entrada;
  - **rolagem e combos:** roda do mouse numa lista longa anda 20 px; combo de horas do Character Trade abre com 160 px; opção desativada num combo;
  - **início:** janela mínima 1020 x 650, dica "Hint", ícone de latência e o texto "Low lag (N ms)" com a dica; soltar um item no canto superior esquerdo do mapa;
  - **jogador:** Blessings com e sem carga (botão Store abre a categoria), com e sem Premium, histórico com linha vermelha escolhida e desmarcada; Inspect de item e de personagem (copiar); dicas de stamina e XP Gain Rate e o botão XP Boost;
  - **inventário e depot:** Manage Containers (limpar pede confirmação; dicas), janela de quantidade (Shift, Ctrl, PageUp, dígitos), Stow/Stash/Depot Search, botão do Store inbox, Expert fora do Open PvP, setas da sidebar (ativas e desativadas, com a dica);
  - **console e social:** Exiva (2200 caracteres, cada caixa pela sua marca, botões dentro da moldura), troca entre 2 personagens (Accept, "wait for partner", dicas), console com mais de 100 linhas, novo grupo VIP com o número restante, Frame Rate Limit marcado e desmarcado (o valor salvo antes da Fase 4 continua);
  - **Battle e Market:** dicas Show/Hide dos filtros (também na Party List), clique direito na Battle List, altura mínima com e sem filtros; Market: Class/Tier ao trocar de categoria, buscar e limpar a busca; Team Finder com 2 personagens;
  - **diálogos e barra:** janela modal do servidor com 2, 3 e 12 escolhas; dicas abrir/fechar da barra de botões; NPC trade, Compendium e tutorial (Select/Confirm);
  - **barras:** cooldown de magia de grupo e avulsa (moldura, sombra, barra de 2 px, passo de 25 px), seletor de analisadores sem e com Premium, "Hunt Analyser";
  - **tarefas e loja:** Task Board (ofertas Promotion Point e Elite), Prey, Imbuing, Calendário (dias resgatados, disponível, bloqueado e hover), Quest Log (alfinete), Character Auction (Confirm desativado cinza, preço inválido), Bug Report, Highscores, Loot Splitter, Try Hireling.

### Fase 5: otimizações e limpeza

Por decisão do usuário entraram as 9 linhas da tabela e as traduções pendentes da Fase 4, só no cliente (Canary e site só para leitura). Arquivo sem uso foi **movido para backup**, não apagado. A base `Label`, a migração de `game_bot` e `game_shop` e os módulos de desenvolvimento ficaram fora.

| Id | O quê | Esf. | Área | Situação (2026-12-18) |
|---|---|---|---|---|
| 06-9, NOVO-1 (06) | Market sem refazer a lista a cada 0xF6 | M | 06 | feito em 2026-12-18 (offline) |
| 16-10, 16-11, 16-18 | AutoStat, `pairs` no `onOpcode`, `drawFloor` | M | 16 | 16-10 e 16-11 feitos em 2026-12-18 (offline); 16-18 parcial: saiu o vetor por andar, ganho de FPS não medido; o laço de criaturas foi adiado (já filtra por `isInRange`, e mudá-lo alteraria a ordem de desenho) |
| 04-21, 16-17, 04-20, 16-16, 04-10 | Timer de 30 ms; `connect` com `clean()`; 0xC0 que reenvia 0x91 | P | 04/16 | feito em 2026-12-18 (offline) |
| 08-19, 08-29, 13-21, 13-22, 14-27, 11-18, 12-10 | Polling do 0xED, eventos sem cancelar, debug a 50 Hz, Battle List, buscas lineares | P | 08/13/14/11/12 | feito em 2026-12-18 (offline), menos o 08-19, parcial: o cliente parou de pedir a cada segundo, mas o Canary ainda não manda o 0xEE quando o dinheiro muda (adiado: depende do Canary) |
| 02-15, 16-N1, 01-16, 16-13, 11-10, 11-35, 06-16, 05-17 | Restos de versão (GameMapMovePosition, porta 7171, 0x11, fight mode, `getClientVersion`) | M | vários | feito em 2026-12-18 (offline); 05-17 refutado (feito na Fase 1); `thingtype.cpp` e `thingtypemanager.cpp` ficam de propósito ([versao-unica.md](../../referencia/versao-unica.md)) |
| 09-13, 10-4, 16-15, 16-19, 16-21, 15-9, 15-10, 15-11 | Código e estilos mortos; `meta.lua` | P | vários | feito em 2026-12-18 (offline); 15-9 parcial (ficam `WindowHigh`, `ActionAssignWindow`, `ProgressRect` e `TabBarQtVertical*`); 15-11 parcial (faltam tokens oficiais que nenhuma tela pediu, como `searchDelay` e as fontes tight e infoBanner); 16-15 refutado (feito na Fase 1) |
| 07-16, 12-15, 03-20, 10-15, 16-20, 12-8 | Módulos carregados à toa; janela legada Ctrl+K | P | vários | 07-16, 03-20 e 10-15 feitos em 2026-12-18 (offline); 16-20 parcial (`client_mods` segue carregando `game_bot`); 12-15 refutado (custo só de ler o script; o modo mobile usa); 12-8 adiado (perderia atalhos gravados; pede decisão) |
| 16-12, 06-20, 10-13, 11-25, 07-25 | Revisar os 81 `ASSUMED(15.40)` e as suposições sem marcador | G | 16 | parcial: 7 suposições confirmadas e 2 marcadores novos (11-25, 07-25) em 2026-12-18; as outras ficam sem prova |
| 07-26, 10-20, 01-22, 06-5, 09-20 | Documentação desatualizada e fichas que faltam no catálogo | P | vários | 07-26 e 01-22 feitos em 2026-12-18; 10-20 e 09-20 parciais (9 fichas novas, sem capturas); 06-5 refutado (feito na Fase 1) |
| 15-12, traduções (sobras da Fase 4) | Imagens sem uso; textos que saíam em inglês no pt | M | 15/vários | 15-12 parcial em 2026-12-18 (offline): 64 imagens no backup, as de nome montado em código ficaram. Traduções parciais: toda chave literal de `tr()` tem português; faltam os textos que não passam por `tr()` literal (ver "Traduções" abaixo) |

#### Resultado da Fase 5 (2026-12-18)

- **Fechamento (2026-12-18, 19:45):** depois do relatório, as janelas "Open Channel" e da lista de ignorados, as abas Friend List e Invitations do Social, a duração do Imbuing e os textos de busca passaram a sair em português, e a Store aceita categoria sem ícone (antes `game_store.lua:1578` concatenava nil). As 99 suítes de `tests/lua` passaram. Na segunda rodada, depois das últimas traduções, 96 passaram direto e 3 só ao repetir, sem mudar código: `accountservice` (site lento), `hudmap` (TIMEOUT conhecido) e `proficiencyui` (falhou 4 vezes antes de passar; causa provável: mouse real parado sobre o botão Refine). O exe novo foi instalado na raiz; o anterior está em `backup-exe/2026-12-18-before-fase5/`. Ainda **não testado em jogo**.
- **Como foi testado:**
  - compilado (`tools\build_local.cmd`, sem erro; saída em `..\otclient-build\bin\otclient.exe`, instalado na raiz no fechamento). Tocaram o C++ só os grupos de protocolo e do motor;
  - 12 suítes offline novas, todas sem falha no exe novo: `fase5_cpp_protocolo` (18 casos), `fase5_cpp_motor` (10), `fase5_mercado` (8), `fase5_containers_loot` (14), `fase5_cyclopedia_analisadores_topo` (20), `fase5_battle_party_magias` (14), `fase5_modulos_carregados` (8), `fase5_estilos_imagens` (18), `fase5_traducoes` (6), `fase5_documentacao` (11), `fase5_assumed_entrada_interface` (9) e `fase5_assumed_sistemas_loja` (7);
  - as suítes anteriores foram rodadas de novo e passaram, **menos a `accountservice` (2/2 na última rodada)**: depende do site local (127.0.0.1:8000), passou 4/0 às 18:44 e depois falhou por tempo de resposta acima de 3 s. A causa não foi provada; rodar de novo com o site em pé. `cyclopediaui` e `storeui` foram ajustadas porque esperavam texto em inglês;
  - capturas antes e depois; a do motor (7 criaturas andando entre os andares 7 e 6, modo normal e com transparência) saiu igual nos dois exes. FPS igual nos dois (cerca de 217, perto do limite de quadros), então **nenhum ganho de FPS foi medido**;
  - **nada foi testado em jogo**.
- **Feito, por grupo:**
  - **protocolo (C++)** (NOVO-1, 16-10, 16-11, 16-N1, 02-15, 01-16, 16-13, 11-10, 06-16, 09-13, 10-4, 16-19): 0xCD sem criar `Item`; `AutoStat` só monta texto com as estatísticas ligadas; opcode Lua por acesso direto; saíram os ramos de `GameMapMovePosition`, o 0x11, o `ProtocolLogin`, o modo de luta, os leitores antigos do 0x5F e do 0xE4 e `sendApplyWheelPoints`; features 31, 50 e 136 fora, sem renumerar; nomes oficiais de 0x84 e 0x8B; `meta.lua` com 411 declarações novas. Os bytes lidos e enviados da 15.40 não mudaram;
  - **motor** (16-18, 16-21): `drawFloor` reaproveita o vetor; `shadermanager.cpp` órfão e `format.h` fora;
  - **Market** (06-9, 06-16): lista montada uma vez por sessão, contagem do depot por índice, constantes mortas fora;
  - **containers e Quick Loot** (04-21, 16-17, 04-20, 16-16, 04-10): timer só com container aberto; 0xC0 não manda nada de volta; a janela fecha no fim do jogo;
  - **Cyclopedia, analisadores e topo** (08-19, 08-29, 13-21, 14-27): saldo pedido ao abrir e depois de mudança de capacidade ou do Bestiary, no máximo um por segundo; eventos cancelados;
  - **Battle, Party e magias** (11-18, 12-10): uma reordenação 100 ms depois do passo; ciclo da Party List só em party e visível; índice de magias;
  - **módulos** (07-16, 03-20, 10-15, 16-20, 13-22): três módulos no backup; `client_debug_info`, `game_soundDebug` e `dev_otui` só pelo terminal (`g_modules.ensureModuleLoaded('<nome>')`);
  - **estilos e imagens** (15-9 a 15-12): 31 estilos, 64 imagens e 2 partículas sem uso fora; tokens que a Fase 4 pediu criados;
  - **loja e interface** (16-12, 11-35): título do pacote da Store "This package contains:" (antes "Bundle Contents:"); a legenda da Skills esmaece de `#F7F7F7` a `#C0C0C0` em 5 voltas de 1500 ms (antes 5 piscadas de 150 ms); cache único do Team Finder. São mudanças visíveis, para igualar ao oficial;
  - **documentação** (07-26, 10-20, 09-20, 01-22): áreas novas no catálogo (Forja e Imbuement, Roda, Recompensas).
- **Arquivos movidos:** 126, em `D:\OT SERVER\backup\fase5-2026-12-18`, com o mesmo caminho do repositório; motivo e prova nos `LISTA-<grupo>.md` de lá. Para voltar um, copiar de volta (módulo: devolver também a linha no `interface.otmod`).
  - `LISTA-modulos_carregados.md`: `modules/game_shop`, `modules/game_paperdolls`, `mods/game_tasks` (56 arquivos);
  - `LISTA-estilos_imagens.md`: 64 imagens (52 de `data/images/ui`, 10 de `game/analyzer`, `purse.png`, `topstats_button_panel.png`), `20-tables.otui`, `global_alias_test.otui` e 2 `.otps`;
  - `LISTA-cpp_protocolo.md`: `modules/gamelib/protocollogin.lua`; `LISTA-cpp_motor.md`: `src/client/shadermanager.cpp`;
  - as outras 8 listas registram que nada foi movido; algumas trazem o código apagado dentro dos arquivos.
- **`ASSUMED(15.40)` confirmados (o marcador virou comentário com a fonte):**
  - estado 2 do Daily Reward na lista de personagens = desativado (enum `DailyRewardState` do `client.exe`, `TibiaDailyRewardStatus.qml`, `client.en.qm`);
  - destaque da legenda da Skills (`SkillWidgetEntry.qml` l.92-98);
  - mana azul `#0000FF` na Party List (`BattleListEntry.qml` l.23, `battlelist.qml` l.282-283);
  - nomes Charm Points e Minor Charm Echoes (`client.en.qm`);
  - título "Message" do aviso do servidor (`TibiaMessageDialog.qml`);
  - as 5 strings do 0x2F da dificuldade de boss são os nomes dos jogadores (`BossDifficultySelectionDialog.qml`);
  - legenda do pacote da Store (`store_offer_bundle_contents` no `client.en.qm`).
- **`ASSUMED(15.40)` que ficaram:** 250 linhas em `src`, `modules` e `mods` (eram 81 quando a auditoria foi escrita; as Fases 1 a 4 acrescentaram a diferença). O Lua/OTUI foi revisado, menos `gamelib/const.lua` e `game_inventory/inventory.lua`; do C++, só o 0x5B (10-13) e o 0x80 (07-25): **os outros marcadores de `src/` não foram conferidos função por função no decompilado**. Motivos dos que ficam:
  - o `.txt` do pacote dá só tipo e offset, sem o significado (maioria do C++, Cyclopedia Map, 0x74, 0xCB, Quick Loot);
  - o valor é calculado no C++ do oficial e a função não está no decompilado (menus de contexto, limites de latência, Battle List, Market, Houses, Opções);
  - pedem tráfego oficial: login, Daily Reward, Calendário e mira;
  - medida visual sem print oficial (NPC, Proficiência, Gem Atelier, barra de status).
- **Traduções:** 886 entradas novas em `data/locales/pt.lua` (cp1252 mantido), com nomes próprios em inglês como no resto do arquivo; 108 linhas `text:` de 13 `.otui` viraram `!text: tr(...)`, porque o motor não traduz `text:`. `python tests/lua/fase5_traducoes/inventario.py` acha 0 chaves literais faltando. **Continuam em inglês no pt:**
  - textos que chegam ao `tr()` por variável, que o inventário não vê;
  - cabeçalhos e linhas de status da Cyclopedia Character;
  - nomes das ações na lista de atalhos;
  - es, de, pl e sv (cerca de 2077 chaves cada) ficaram fora: o escopo era o pt.
- **Revisão depois da implementação (corrigido antes de fechar):** 0xCD com id fora da faixa enchia o log; `isUsingProtobuf` dava verdadeiro sem assets; a Cyclopedia deixava de atualizar Charm Points ao completar uma entrada do Bestiary e podia pedir o saldo duas vezes por segundo; o 0xC0 ainda devolvia 0x90; a confirmação de limpar a lista de loot sobrevivia à saída do jogo; "Show in Market" pendente passava para a sessão seguinte; a Party List reaberta fora de party mostrava linhas antigas; o atalho de ataque usava a ordem antiga logo depois do passo; erro de âncora em `PopupScrollMenuShortcutLabel`; o esmaecimento da Skills não voltava ao branco a cada volta; "Analisador de Caça" e "Esconder" unificados; testes que passavam também com o código antigo. Não mudado: a maiúscula em "Mostrar Jogadores" (o inglês oficial também usa).
- **Adiado:**
  - 12-8, janela Ctrl+K: migrar antes os atalhos gravados (decisão do usuário);
  - 08-19, envio do 0xEE pelo Canary quando o dinheiro muda;
  - 16-18, laço de `drawCreatureInformation`; 16-20, `game_bot` e os outros mods;
  - 15-4, base `Label`, `game_bot` e módulos de desenvolvimento;
  - 15-9, `WindowHigh`, `ActionAssignWindow`, `ProgressRect` (a suíte `fase4_componentes_base` os testa) e `TabBarQtVertical*` (`custom.css`).
- **Refutado:** 12-15; 05-17, 16-15 e 06-5 (feitos na Fase 1).
- **Defeitos vistos e não corrigidos (já existiam):** `uicreaturebutton.lua:261`, `GameMenu:addCheckBox` sem o estilo `GameMenuCheckBox` (ninguém chama), aviso "highscoresWindow destroyed two times", rótulos longos do Spell List em português cortados à esquerda (visível na captura da ficha), comentário de `dev_otui.lua` que ainda cita `global_alias_test.otui`, declaração `class ProtocolLogin` sem uso em `src/client/declarations.h`.
- **O que falta:** o roteiro abaixo, em jogo; capturas das 9 fichas novas; o resto das traduções.
- **Em jogo, depois de instalar o exe:**
  - **entrada:** abrir o cliente, entrar, sair e entrar com outro personagem; o log não pode ter "Unhandled opcode" nem "Invalid thing type";
  - **mapa:** andar nas 4 direções, subir e descer andar, área com muitas criaturas (com e sem transparência);
  - **combate:** trocar perseguir, seguro e modo PvP, com e sem Expert; a troca vale no servidor;
  - **Market:** criar, aceitar e cancelar várias ofertas seguidas (lista e quantidades certas, sem travar); fechar, relogar e abrir; "Show in Market"; Tibia Coins;
  - **containers:** abrir vários, arrastar item (destino marcado), fechar todos e abrir de novo; sair do jogo com containers abertos;
  - **Quick Loot:** Skipped e Accepted, fallback ligado, relogar (as escolhas continuam); sair com a janela e com a confirmação de limpar abertas;
  - **Cyclopedia:** saldos ao abrir e depois de gastar ou receber dinheiro com ela aberta (pode só mudar ao reabrir); Charm Points ao completar uma criatura; Boss Slots com trocas rápidas;
  - **Battle e Party:** lista por distância ao andar; "Attack First Target" logo depois de um passo; party com 2 personagens, sair dela, esconder e reabrir a janela;
  - **magias:** cooldown nas barras, em multi action e com parâmetro (`exiva "nome`);
  - **analisadores:** caçar, sair e entrar (zerados e contando de novo); Party Hunt;
  - **Roda, Daily Reward e Task Board:** abrir, aplicar pontos, resgatar o dia, kill tasks semanais;
  - **Skills e Store:** legenda esmaecendo ao subir um valor; produto de pacote com "This package contains:" ("Este pacote contém:" em português);
  - **módulos:** sem botões de debug na barra de cima; visual dos personagens normal;
  - **português:** menus de contexto, Report, Exiva, VIP, troca, Opções, Cyclopedia, analisadores e Manage Containers sem texto cortado.

## 6. Testes em jogo pendentes

Quase tudo das últimas semanas foi testado só offline. Em resumo:

- **Antes de corrigir** (para confirmar o defeito):
  - pódio de monstro (0xC2) e Podium of Renown (0xC8 modo 5);
  - saldo de coins na Store;
  - recursos 0x3C/0x50 (0xEE);
  - Outfit Memorial;
  - Reward Chest e imbuement (0xED);
  - histórico da Forge com várias páginas.
- **Roteiros prontos, nunca rodados em jogo:**
  - login e conta;
  - HUD, Modo HD, som, capturas de tela e opções de interface;
  - containers, Locker e Stash;
  - janela de NPC;
  - Market;
  - Combate e PvP (Tibiadrome incluído), com 2 ou 3 personagens.
- **Sem roteiro:**
  - Quick Loot, Prey, Exiva, VIP, troca entre jogadores;
  - analisadores, Team Finder, Cyclopedia (todas as abas e marcas do minimapa);
  - Forge, Proficiência, Imbuing e Roda de outro jogador.
- **Fase 3, parte 1:** roteiro em "Resultado da Fase 3 (parte 1: protocolo)" (seção 5), com o cliente e o Canary novos instalados juntos.
- **Fase 3, parte 2:** roteiro em "Resultado da Fase 3 (parte 2: sistemas)" (seção 5): cliente, log do Canary, banco (migrações 66 e 67) e site.
- **Fase 5:** roteiro em "Resultado da Fase 5" (seção 5).
- **Depois de cada fase:**
  - as telas da versão única ([16-29](16-motor-codigo-otimizacao.md));
  - as migrações do design system ([15-20](15-design-system-componentes.md), [auditoria do design system](../auditoria-design-system-2026-12-12.md));
  - as suposições `ASSUMED(15.40)` de login, Daily Reward, Calendário e mira, que pedem captura de tráfego oficial.

## 7. O que a auditoria mostrou desatualizado em `pendencias-1540.md`

Em [pendencias-1540.md](../pendencias-1540.md) (pontos corrigidos naquele arquivo em 2026-12-18, junto com o registro da Fase 1):

**Marcado como feito ou "nada a fazer", mas com defeito:**

- **Store, "`0xE1` conferido: nada a fazer".** O 0xE1 lê só o cabeçalho, e os tipos 2, 4 e 6 desalinham ([07-6](07-store-auction.md)).
- **Store "testada em jogo" (Cosmetic Tokens).** Com o Canary, o 0xFB engole o 0xF2 e o 0xF2 engole o 0xDF, então o saldo de coins nunca é gravado ([07-1, 07-2, 07-31](07-store-auction.md)). Precisa de novo teste depois da correção.
- **Daily Reward: "restam só as suposições".** Falta o leitor do 0xE3 ([10-1](10-prey-tasks-quests-recompensas.md)), o 0xED sai sem o u8 ([10-2](10-prey-tasks-quests-recompensas.md)) e o leitor C++ do 0xE4 está no formato antigo ([10-4](10-prey-tasks-quests-recompensas.md)).
- **Calendário: "0x5A conferido".** O leitor ainda testa os bools com `==1` e lê o s32 como u32 ([10-10](10-prey-tasks-quests-recompensas.md)).
- **Mira no TALK: "falta capturar o tráfego para tirar o `ASSUMED(15.40)`".** O byte de mira não tem o marcador no código ([12-13](12-actionbar-magias-hotkeys.md)).
- **Combate e PvP, B3: "Expert Mode lido do 0xA0 e enviado no 0xA7".** Os botões de PvP não seguem o 0xA7 nem o login, e desligar o Expert não volta ao pombo ([11-6](11-party-combate-pvp.md)). B4: a faixa do shared XP usa outra fórmula ([11-23](11-party-combate-pvp.md)).
- **Cyclopedia, "0xDA alinhado ao oficial".** Só os tipos 13 a 15. Os tipos 1, 6, 8 e 10 e os leitores de reserva 5 e 11 ainda diferem ([08-6 a 08-9, 08-17](08-cyclopedia-bestiary.md)).
- **Task Board: campos do 0x5B conferidos.** Um subtipo desconhecido ainda lança exceção ([10-17](10-prey-tasks-quests-recompensas.md)).

**Marcado como pendente, mas já feito:**

- **"Character Auction fica para depois (grande)".** O módulo `game_charactertrade` existe e lê o 0x80 e o 0x76, testado offline. O que falta agora são o World Transfer e o aviso de pagamento pendente ([07-14, 07-15, 07-27](07-store-auction.md)).

**O arquivo está parado em 2026-12-08.** Ficaram de fora as entregas de 2026-12-09 a 2026-12-17:

- containers 15.40;
- design system `Tibia*` e telas refeitas pelo QML (login, Store, Outfit, Forge, Proficiência, barras de ação, Reward Wall, Boss Difficulty);
- páginas das Opções (Console, Game Window, Action Bars, HUD, som, capturas de tela);
- Modo HD;
- mini janelas;
- Search Locker;
- Market;
- deeplink 0xA8 da Store.

Também não aparece nenhum dos erros de protocolo da seção 3.

**Outros documentos desatualizados:**

- [market/analise.md](../../funcionalidades/market/analise.md), linha 73: diz que o 0xF7 do servidor é tratado, e não é ([06-5](06-market.md), [16-5](16-motor-codigo-otimizacao.md)).
- [login-e-conta/analise.md](../../funcionalidades/login-e-conta/analise.md), linha 121: cita "Connect Using DDoS Protection", que não existe no QML ([01-22](01-login-conta.md)).
- [store/analise.md](../../funcionalidades/store/analise.md) e [character-auction/plano.md](../../funcionalidades/character-auction/plano.md) ([07-26](07-store-auction.md)).
- [daily-reward/analise.md](../../funcionalidades/daily-reward/analise.md) ([10-20](10-prey-tasks-quests-recompensas.md)).
- [design-visual.md](../../praticas/design-visual.md): manda usar NewMainWindow e chama MainWindow de legado ([15-17](15-design-system-componentes.md)).
- Fontes oficiais que estão erradas ou incompletas:
  - o `.txt` do 0x86 tem só a tabela de classes ([N1 (09)](09-forge-imbue-roda-proficiencia.md));
  - o `.txt` do 0xE2 está errado, e vale o decompilado ([10-21](10-prey-tasks-quests-recompensas.md));
  - o dump do 0x9F está em "revisar" ([12-21](12-actionbar-magias-hotkeys.md)).
