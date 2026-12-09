---
tipo: projeto
status: ponto-no-tempo
area: canary
versao: "15.40"
---

# Histórico de alterações do Canary local

Registro datado do que foi alterado no servidor `canary-main`, em ordem de escrita. **Não editar**: o estado atual do ambiente está em `docs/projeto/ambiente-local.md` e o que falta em `docs/projeto/pendencias-1540.md`. Alterações por sistema estão em `docs/funcionalidades/<sistema>/implementacao.md`.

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
