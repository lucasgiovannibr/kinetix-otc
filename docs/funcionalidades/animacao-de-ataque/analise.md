---
tipo: analise
status: em-andamento
area: animacao-de-ataque
versao: "15.40"
---

# Animação de ataque corpo a corpo: análise e plano

> **2026-12-15:** o cliente já lê o `0x93` tipo 3 e desenha o golpe oficial. O Canary local não o manda; sem ele, o golpe é
> deduzido do texto do dano. Ver [opcoes-interface](../opcoes-interface/analise.md), seção 14.

Feito em **2026-12-07**. **Só análise, nenhum código foi alterado.** Nada foi testado em jogo: tudo abaixo vem de leitura de código (cliente e Canary), dos dados 15.40 locais e de notícias oficiais.

## 1. Fontes
| Fonte | Versão | O que deu |
|---|---|---|
| Notícia oficial "A New Helping Hand" (08/10/2025), lida pelo espelho tibiaroute.com | 15.12 (anúncio) | O recurso existe: "animação opcional para armas corpo a corpo a cada auto-ataque" |
| Notícia oficial "A New Helping Hand II" (15/10/2025), mesmo espelho | 15.12 | A animação **depende da arma equipada**: espada, clava, machado, punho de duas mãos, punho dual-wield ou punho limpo. Lançamento em 21/10/2025 (Newhaven) |
| tibia.com direto | – | Não abre (403 do Cloudflare); a página da TibiaWiki (update 15.12.c7d92c) devolve 402. Os detalhes de interface, abaixo, **não foram confirmados** |
| `src/client/*` (este repositório) | 15.40 | Não existe nada parecido hoje (seção 4) |
| Canary `D:\OT SERVER\CANARY SERVER\canary-main` (só leitura) | 15.40 | O servidor só manda efeito de acerto por **raça do alvo**, nunca por arma (seção 3) |
| `data/things/1540/appearances-*.dat` x `data/things/1525` | 15.40 | O 15.40 tem 246 efeitos (maior id 353); 4 novos em relação ao 15.25: 343, 350, 351, 353 |

Atenção à versão: o recurso nasceu na 15.12, antes da 15.40. Não há nota de mudança nele depois, mas o comportamento exato na 15.40 é **provável, a confirmar**.

## 2. Como funciona no oficial (o que se sabe)
- É uma animação **desenhada na janela do jogo** a cada **auto-ataque** (o golpe normal contra o alvo marcado, sem magia).
- É **opcional**: há uma opção do cliente para ligar/desligar. **Confirmado no cliente oficial 15.40** (`D:/OT SERVER/PARSE-CLIENT/1540`): texto **"Show Melee Attack Animation"** com dica "Tick this box to enable animations for melee attacks against creatures" (em `bin/client.en.qm`), chave **`gameWindowShowAttackAnimation`**, **ligada por padrão** (`conf/clientoptions.json`). A chave aparece também no `client.exe` junto de `showAttackAnimation`. O nome do grupo/aba do menu onde fica ainda não foi lido da interface.
- A dica diz "contra criaturas": a animação é no ataque do jogador a criaturas (monstros/jogadores alvo); nada indica que se aplique a ataques de monstros.
- Seis variantes, escolhidas pelo que está nas mãos: espada, clava, machado, punho de duas mãos, punho dual-wield, punho limpo (sem arma).
- Não vale para arco, besta, varinha/cajado nem magia (a notícia diz só "armas corpo a corpo").
- Não confundir com os "Attack Effects" de Proficiência/Monk (efeitos visuais ligados a catalisadores e habilidades), que são outra coisa.

## 3. Como as peças existentes se comportam (achados de código)

### 3.1 Servidor Canary
- `Game::combatGetTypeInfo` (`src/game/game.cpp:8167`) escolhe o efeito de acerto de dano físico **pela raça do alvo**: sangue (`CONST_ME_DRAWBLOOD`=1), veneno, tinta/morto-vivo (`CONST_ME_HITAREA`=10), energia etc. Não olha a arma do atacante.
- `Game::sendEffects` (`game.cpp:9126`) envia esse efeito na posição do alvo com `addMagicEffect(..., attacker)`.
- Os efeitos `CONST_ME_SLASH`=216, `CONST_ME_BIG_SCRATCH`=215, `CONST_ME_BITE`=217 existem na tabela, mas `CONST_ME_SLASH` só é usado no **Chain System** (`combat.cpp:1387-1390`, espada e punho), com clava e machado usando outros efeitos. Isso é o ataque encadeado, não o auto-ataque.
- Resultado: o servidor atual **não tem** nenhuma noção de "animação de auto-ataque por arma".

### 3.2 Protocolo
- O efeito chega no pacote `0x83` (graphical effects), um laço de subtipos: `1` delta, `2` delay, `3` efeito (u16 id + u8 fonte), `4/5` míssil, `6/7` som. `parseMagicEffect` em `src/client/protocolgameparse.cpp:1720` já implementa tudo isso.
- Estrutura do `0x83` no `pacotes 1540` está marcada **"revisar"** (laço sem contador identificado, queda entre casos). Não foi encontrado campo novo para animação de ataque nele, mas a conferência não é completa.
- O alvo atual vem do `0xA3` (UPDATETARGET) e o ataque sai pelo `0xA1`; o cliente guarda o alvo em `Game::m_attackingCreature` (`game.cpp:1663`, evento Lua `onAttackingCreatureChange`).

### 3.3 Cliente
- `Effect` (`src/client/effect.cpp`) desenha efeitos de mapa por id de `ThingCategoryEffect`, com opacidade por fonte (`ME_SOURCE_OWN/OTHER_PLAYER/MONSTER/BOSS`, opções de transparência em `modules/client_options/data_options.lua:1204+`).
- O tipo de arma já está disponível: `Item::getWeaponType()` e `ThingType::getWeaponType()` (`thingtype.cpp:474`) leem `weapon_type` do appearances (espada, machado, clava, punho, arco, besta, varinha, arremesso).
- **Não existe** hoje: detecção de "auto-ataque aconteceu", animação de ataque, opção "attack animation", ligação entre arma equipada e efeito. Busca por `attackAnimation`, `meleeEffect` etc. em `src`, `modules` e `docs` não achou nada.

## 4. Diferenças (nosso x oficial)
| Item | Oficial | Nosso hoje |
|---|---|---|
| Animação por arma no auto-ataque | Sim, 6 variantes | Não existe |
| Opção para ligar/desligar | Sim | Não existe |
| Efeito de acerto no alvo | (a confirmar se continua além da animação) | Só o de raça (sangue etc.), vindo do servidor |
| Quem dispara a animação | **Desconhecido** (cliente ou servidor) | – |

## 5. Pontos em aberto (antes de implementar)
1. **Respondido em 2026-12-15:** quem dispara é o servidor, pelo `0x93` tipo 3 (valores 1 a 6 = efeitos 304, 305, 306, 309, 307, 308; `FUN_1406e3940`). Ver [opcoes-interface](../opcoes-interface/analise.md), seção 7. Abaixo, as hipóteses de antes.
   **Quem dispara a animação.** Três hipóteses, nesta ordem de probabilidade:
   - **A. Cliente** desenha a partir do estado local: alvo marcado, em alcance, ritmo de ataque (`ASSUMED(15.40)`). Seria só Lua/C++ do cliente, sem mudar o servidor.
   - **B. Servidor** manda um efeito (`0x83` subtipo 3) na posição do alvo com id próprio por arma.
   - **C. Campo novo em outro pacote** (por exemplo no `0xA3`/`0xA1` ou em combate). Menos provável.
   Como separar: capturar o tráfego do cliente oficial atacando com e sem a opção ligada; se não aparecer `0x83` novo a cada golpe, é A. O decompilado em `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\decompilado` não tem a palavra "attack animation"; a opção deve estar em recurso QML/`client.en.qm`, que ainda não foi procurado por texto.
2. ~~Quais sprites~~ **resolvido**: efeitos 304 a 309 (seção 8). Falta confirmar 307 (punho de duas mãos).
3. ~~Nome e padrão da opção~~ **resolvido** (acima). Falta só a aba do menu e a ordem entre as opções vizinhas (`gameWindow*`).
4. **Dual-wield de punho** (monk): como o cliente identifica "duas armas de punho" (item da mão esquerda e da direita) e "punho de duas mãos" (`ITEM_CATEGORY_TWOHANDWEAPON` junto com `FIST`).
5. **Escala**: a animação aparece também quando **outros jogadores e monstros** atacam? A notícia só fala do auto-ataque do jogador; a pergunta do usuário cita "uma pessoa ou monstro" (a conferir no oficial).
6. **Efeito de hit do servidor + animação**: no oficial os dois convivem? (a conferir).

## 6. Plano de etapas
- [x] **E1a Opção** achada (chave, texto, padrão). Nosso cliente **não tem** a chave `gameWindowShowAttackAnimation` em lugar nenhum.
- [x] **E1b Sprites** identificadas: efeitos **304 a 309** do `appearances` (seção 8). Disparo (cliente x servidor) ainda pendente.
- [ ] **E1 Descoberta (sem código)**: capturar pacotes do cliente oficial atacando com cada arma, ligar/desligar a opção; abrir o `appearances` 15.40 e listar os efeitos 343, 350, 351, 353 e 215-217; achar o texto da opção em `client.en.qm`.
- [ ] **E2 Mapeamento arma → variante** em Lua: tabela `weaponType`/mãos → `sword|club|axe|fist2h|fistDual|fistBare`. Sem `if` de versão (cliente de versão única).
- [ ] **E3 Disparo**: conforme a hipótese confirmada em E1. Se for A, usar `onAttackingCreatureChange` mais um temporizador de ataque; se for B, nenhum código novo além do `0x83` que já funciona, só garantir os ids.
- [ ] **E4 Opção** no `modules/client_options/data_options.lua` (padrão do oficial), com `GameFeature` **só** se a opção ligar/desligar a coisa (`src/client/const.h` e `modules/gamelib/const.lua`, mesmo número) e, se tocar C++, `meta.lua`.
- [ ] **E5 Servidor (só se B)**: no Canary, escolher o efeito por arma no auto-ataque (hoje só há o de raça), com build local e conferência de versão antes de trocar o `canary.exe`.
- [ ] **E6 Teste**: offline com jogador e alvo simulados (skill `otclient-testes-offline`) e depois em jogo com cada uma das 6 armas, opção ligada e desligada; registrar o que foi testado e onde.

## Implementação no cliente (2026-12-07)

| Peça | Onde |
|---|---|
| Opção "Show Melee Attack Animation" (`showAttackAnimation`, ligada por padrão) | `client_options`: `gamewindow.otui`, `data_options.lua` (a caixa já existia desativada) |
| Arma na mão → efeito 304 a 309 | `modules/game_attackanimation/attackanimation.lua` |
| Padrão 3x3 pela direção atacante → alvo | `Effect::setPatternDirection` (`effect.h`/`effect.cpp`) |
| Punho de duas mãos (307) x dual (308) | flag oficial `dual_wielding` do `appearances` (`ThingType::isDualWielding`) |

- **Correção do mapeamento:** todas as 37 armas de punho ocupam as duas mãos; quem separa 307 de 308 é a flag `dual_wielding`. Isso confirma o 307 pelos dados (staff, jo staff = 307; sai, monk fists = 308). `pair of iron fists` (17828) e `traditional sai` (10389) não têm a flag no `appearances` e caem no 307, embora o `items.xml` do Canary marque o 17828 como `dualwielding`.
- **Disparo provisório** `ASSUMED(15.40)`: mensagem de dano "due to your" contendo o nome do alvo atacado, alvo adjacente, no máximo uma vez a cada 1500 ms. Limitações: golpe errado ou bloqueado não anima; magia em alvo adjacente também anima; só o próprio jogador.
- A convenção do padrão (`x = dx+1`, `y = dy+1`) foi deduzida pela posição do desenho nas sprites; **falta ver em jogo**.
- **Testado offline** (jogador, alvo e mensagem simulados): mapeamento das armas, filtro da mensagem, intervalo, opção ligada e desligada, alvo distante. **Não testado:** o desenho no mapa (só aparece com o jogo conectado) e o jogo real.
- **Testado em jogo** em 2026-12-08 pelo usuário: funcionou. Não ficou registrado quais armas e direções foram conferidas; o disparo continua provisório.

## 7. Achados da etapa E1 (2026-12-07)
- Opção oficial: `gameWindowShowAttackAnimation` (padrão `true`); mesma família de `gameWindow*` do `clientoptions.json`. Em `client.exe` também aparecem `showAttackAnimation` (propriedade do jogo na interface QML) e `createTutorialAttackAni…`/`resetTutorialAttackAni…`, que são do **tutorial novo** (ensina o ataque), não da animação em si.
- As imagens da animação **não estão** no `graphics_resources.rcc` (nenhum arquivo com attack/melee/slash além de cursor e ícones de monstro). Logo são efeitos do `appearances` (ou sprites do catálogo), coerente com a hipótese de efeito de mapa.
- Estrutura dos efeitos candidatos no `appearances` 15.40 (um grupo de quadros, padrão 1x1x1): 215=7 sprites, 216=6, 217=10, **343=16, 350=22, 351=8, 353=11**. Os quatro novos são maiores que os antigos, mas **só olhando os quadros dá para saber qual é qual**; isso exige renderizar as sprites (módulo `zz_tmp_shot`, skill `otclient-testes-offline`) e ainda não foi feito.
- Ainda **não** se sabe se o disparo é cliente (A) ou servidor (B): ver seção 5.1. A existência de uma opção **do cliente** que liga/desliga reforça A ou, no mínimo, que o cliente decide se mostra.

## 8. Sprites identificadas (2026-12-07)
As sprites foram extraídas direto dos arquivos de folha do 15.40 (`catalog-content.json` + `sprites-*.bmp.lzma`, mesmo decodificador de `spriteappearances.cpp`) e vistas uma a uma. Imagem: ![efeitos 304-309](efeitos-304-309.png) (uma fase, 9 padrões por linha).

| Efeito | Desenho | Variante da notícia (na mesma ordem) |
|---|---|---|
| **304** | lâmina branca girando | espada |
| **305** | maça azul-escura | clava |
| **306** | machado de lâmina branca | machado |
| **307** | haste marrom com pontas curvas | punho de duas mãos (a confirmar: pode ser a arma de duas mãos do Monk) |
| **308** | duas armas de punho prateadas | punho dual-wield |
| **309** | mão fechada, cor de pele | punho limpo |

- **Mesma estrutura nos seis:** 5 fases e padrão **3x3** (45 sprites). O quadrado do centro é **vazio**: são as **8 direções** ao redor do alvo (o golpe vem do lado do atacante). Duração por fase: 100, 100, 50, 50, 150 ms = **450 ms**, uma volta só (`loop_count` 1). Cada um tem 3 caixas de limite por direção.
- A ordem 304..309 é a mesma da lista da notícia (espada, clava, machado, punho 2 mãos, punho dual, punho limpo), o que reforça o mapeamento. No Canary `CONST_ME_EFFECT_304`..`309` existem só como "sem nome" (`utils_definitions.hpp`), isto é, o servidor atual conhece os ids mas não os usa.
- Ids vizinhos 310 a 317 parecem pequenos objetos (verde, roxo, laranja, cinza) de outro uso; não analisados.
- Os ids novos 343, 350, 351 e 353 **não** têm relação: faíscas, dragão de fogo, osso e chicote de fogo (provavelmente magias/eventos).
- **Problema para o nosso `Effect`:** `src/client/effect.cpp` escolhe o padrão X/Y pela **posição do tile** (`m_position % pattern`), não pela direção do golpe. Com padrão 3x3 isso mostraria uma direção aleatória. Será preciso um modo "padrão por direção" (do atacante para o alvo) para esses seis ids, em C++ (`Effect`) ou criando o efeito com o padrão já definido.
- Candidatos antigos rejeitados: 73/171 (riscos brancos, de magia), 216 corte azul, 215 arranhão, 217 mordida (usados em ataques de monstros e no Chain System).

## 9. Como foi testado
Nada em jogo e nada compilado. Opção e padrão: leitura de `client.en.qm`, `client.exe` (strings) e `clientoptions.json` do cliente oficial, sem executar nada. As sprites 304-309 foram renderizadas em Python (Pillow) a partir dos arquivos oficiais e olhadas a olho; o cliente não foi aberto. Os números de efeitos novos (343, 350, 351, 353) vieram de uma leitura binária dos dois `appearances` (15.25 e 15.40) com um script de fio protobuf; não foi aberta nenhuma sprite ainda.
