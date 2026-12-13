---
tipo: roteiro-teste
status: vivo
area: boss
versao: "15.40"
---

# Roteiro de teste em jogo: Dificuldade de Boss (Boss Difficulty System)

**Resultado (2026-12-05):** o usuário relatou que os testes passaram (sem resultado por caso). O boss de teste foi desfeito em seguida (F14).

Criado em 2026-12-04, na Fase 8 do roadmap de `docs/funcionalidades/boss-difficulty/sistema.md`. Até aqui as Fases 1 a 6 foram testadas só
offline: o cliente com pacotes simulados (suíte `tests/lua/bossdifficulty`, 26/26) e o servidor com regras e janela
simulados em LuaJIT. O C++ da Fase 5 foi compilado e instalado, mas o servidor ainda não subiu com ele. Este roteiro
cobre o que só o servidor real prova. Regras, protocolo e o que é suposição: `docs/funcionalidades/boss-difficulty/sistema.md`.

## Boss de teste

Mimar Haffar, Maior Domus e Phosphorus não existem no Canary (Fase 7). Por isso o teste usa **The Pale Worm**, que
não usa o sistema no jogo oficial:

- `data-otservbr-global/scripts/quests/feaster_of_souls/actions_the_pale_worm_lever.lua`: `difficulty = true` (F14).
- `data-otservbr-global/scripts/quests/feaster_of_souls/boss_difficulty_test_pale_worm.lua`: dá à Pale Worm o título
  de entrada "Lamp Breaker" (nível 1) e o Ring of Souls (32621, chance 0,4%) como peça de pity (raceId 1881).

Alavanca em `33771, 31504, 14` (nível mínimo 250); as casas ficam em `33772..33775, 31503..31505, 14`. **Os dois
arquivos são só de teste: o último passo deste roteiro os desfaz.**

Regras de desbloqueio usadas nos casos: sem vitória o teto pessoal é 1; vencer o nível N libera até N+3; o teto do grupo
é o menor teto pessoal. Comando de GM para pular lutas: `/bossdifficulty <jogador>, the pale worm, <nível vencido>`
(ex.: `1` libera até 4).

## Preparação

1. Feche cliente e servidor.
2. **Backup do banco antes de subir** (a migração 62 cria a coluna `players.phosphorus_record`). Com o MySQL ligado:
   `mysqldump -u <usuário> -p <banco> > "D:\OT SERVER\backup\boss-difficulty-2026-12-04\banco-antes-migracao-62.sql"`.
3. Suba MySQL, site e `canary.exe`. No console, confira:
   - "Allowed client protocols: 15.40" e a migração 62 aplicada (db_version 62);
   - nenhum erro de Lua em `boss_difficulty`, `boss_lever`, `reward_chest`, `monster.lua`, `monstertype.lua` ou
     `boss_difficulty_test_pale_worm`.
4. OTClient reiniciado, entrar com **1540**. Dois personagens nível 250+ (A = líder, B = segundo), de preferência um
   druida (summon) e um com `utamo vita`. Personagens sem cooldown da Pale Worm (não há comando pronto para limpar).
5. Feche o servidor no fim de cada sessão pelo console e confira que salva e sai **sem dump** (correção do
   `thread_pool.hpp`, ainda não confirmada).

## Casos

### Janela e protocolo (Fase 6, Fase 1)

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 1 | A e B nas casas; A puxa a alavanca | Janela abre nos dois. A vê "Select Difficulty:", B vê "Selected Difficulty:" (só A pode mudar o nível) | |
| 2 | Conferir os nomes | Nome de A na casa de baixo, no centro; B em outra casa; casas vazias sem nome | |
| 3 | Sem vitórias: conferir o teto | Só os níveis 0 e 1 disponíveis | |
| 4 | GM: `/bossdifficulty A, the pale worm, 1` e `/bossdifficulty B, the pale worm, 1`; puxar de novo | Teto 4. Em A, mudar para 4 atualiza o nível na janela de B | |
| 5 | Só A com nível 1 vencido, B sem vitória | Teto do grupo 1, mesmo A tendo 4 | |
| 6 | B clica Cancel | Janela fecha para os dois (`ASSUMED(15.40)`) | |
| 7 | Abrir de novo; B sai do jogo (logout) | Janela de A fecha (F4) | |
| 8 | Abrir de novo; B sai da casa | Janela fecha para os dois | |
| 8b | Em A, usar os 4 botões do campo de nível, a rodinha do mouse e digitar | Ir ao mínimo/máximo, menos e mais (segurando repete) mudam o nível na janela de B; no teto, mais e ir ao máximo ficam apagados; em B aparece só o número, sem campo nem botões | |
| 9 | A escolhe 4 e clica Start | Luta começa no nível 4; mensagem no Server Log "...difficulty 4..." (texto e tipo `ASSUMED(15.30)`, P5) | |

### Textos da janela (Fase 3)

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 10 | Nível 0 | Contras (ícone vermelho): "No Boss Loot." e "No Bosstiary Progress."; prós (verde): "All characters and their summons receive 50% less damage." | |
| 11 | Nível 1 sem o título | Prós: "Title 'Lamp Breaker' unlocked." | |
| 12 | Nível 4 | Contras: +30% de dano e +15% de HP; prós: "6% more loot." e o título (se ainda não tiver) | |
| 13 | Depois de ganhar o título (caso 21), nível 4 | A linha do título some (F9) | |
| 14 | "Current Bad Luck Drop Bonus" | 0% antes de qualquer vitória | |

### Combate (Fase 2)

Compare sempre com o mesmo ataque no nível 1 (o nível 1 não muda nada).

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 15 | Nível 4: anotar o dano dos ataques do boss | Cerca de 30% maior que no nível 1 | |
| 16 | Nível 4 com `utamo vita` | Dano na mana também cerca de 30% maior | |
| 17 | Nível 4, druida com summon | Summon recebe mais dano | |
| 18 | Nível 4: vida do boss e de monstro que surge na sala | HP 15% maior (olhar no Look/barra); monstro novo também, uma vez só | |
| 19 | Nível 0 | Dano do boss pela metade | |
| 20 | Qualquer nível: cura e dano entre jogadores | Não mudam | |

### Recompensas (Fases 4 e 5)

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 21 | Vencer no nível 1 ou mais | Título "Lamp Breaker" em Cyclopedia > Character > Titles; teto sobe para nível vencido + 3 | |
| 22 | Vencer sem Ring of Souls e reabrir a janela | "Current Bad Luck Drop Bonus" 25% (`ASSUMED(15.30)`, P3) | |
| 23 | Vencer com Ring of Souls | Bônus volta a 0% | |
| 24 | Vencer no nível 0 | Baú de recompensa vazio; nenhuma kill nova na Bosstiary (Cyclopedia > Bosstiary, The Pale Worm) | |
| 25 | Vencer no nível 1 ou mais | Kill soma na Bosstiary | |
| 26 | Cyclopedia > Highscores | Categoria "Phosphorus Record" aparece, coluna "Score", sem erro (todos com 0: não há Phosphorus) | |
| 27 | Cliente sem a janela (cliente oficial) | Alavanca segue o fluxo antigo; `!difficulty the pale worm, 1` escolhe o nível | |

### Cooldown (extensão nossa, A1)

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 28 | Puxar com B em cooldown | Casa de B com borda vermelha, Start desativado com tooltip; Start não inicia | |

## Depois dos testes (fecha o F14)

1. Fechar o servidor.
2. Apagar `data-otservbr-global/scripts/quests/feaster_of_souls/boss_difficulty_test_pale_worm.lua`.
3. Tirar a linha `difficulty = true, -- TESTE ...` de `actions_the_pale_worm_lever.lua` (original sem ela em
   `D:\OT SERVER\backup\boss-difficulty-2026-12-04\`).
4. Subir o servidor e confirmar que a alavanca da Pale Worm volta ao fluxo antigo (sem janela).
5. Anotar os resultados aqui e em `docs/funcionalidades/boss-difficulty/sistema.md` (F14 feito) e `docs/projeto/pendencias-1540.md`.

## Fase 7: bosses sem sala (2026-12-05)

**Resultado (2026-12-05):** o usuário relatou que os testes passaram (sem resultado por caso).

Os 4 bosses existem só como monstros (sem a sala oficial, sem alavanca e sem janela). Reinicie o servidor e confira no
console que os 4 arquivos (`monster/quests/make_believe/*.lua` e `monster/quests/banners_return/banners_nemesis.lua`)
carregam sem erro. Valores com `ASSUMED`: ver a tabela da Fase 7 em `docs/funcionalidades/boss-difficulty/sistema.md`.

| # | Passo | Esperado | Resultado |
|---|---|---|---|
| 29 | GM: `/m Mimar Haffar`, `/m Maior Domus`, `/m Phosphorus`, `/m Banner's Nemesis` | Cada um aparece com a roupa oficial (do `staticdata`) e o nome certo; nenhum erro no console | |
| 30 | Look e barra de vida | Mimar Haffar 460.000; os outros com a vida `ASSUMED` | |
| 31 | Lutar alguns segundos com cada | Ataques e efeitos aparecem (Phosphorus: Holy Strike, Ice Spear, Fire Wave, beams, Paralyze Ring); Maior Domus grita "KISS MY HAMMER!" | |
| 32 | Matar e abrir o baú de recompensa | Sem Scraps of a Radiant Attire, Cloud in a Bottle e auric moon sigil (morto fora da janela = nível 1) | |
| 33 | Cyclopedia > Bosstiary | Os 4 bosses aparecem com a imagem certa | |
| 34 | Itens novos: `/i 54640`, `/i 54651`, `/i 54268` (54269, 54270) | Nome, imagem e peso certos (scraps 0,30 oz empilhável; cloud 0,45 oz) | |
