---
tipo: funcionalidade
status: vivo
area: stash
versao: "15.40"
---

# Stash, depot e ordenação de containers: notas de implementação (Canary)

Seções movidas de `docs/projeto/ambiente-local.md` em 2026-12-06 (texto original, cada seção com a data em que foi escrita).

## Mensagem do depot (servidor, 2026-11-29)

- A pedido do usuário, `canary-main/data/scripts/movements/special_tiles.lua` passou a dizer quantos itens e slots o depot usa. Cópia anterior em `D:/OT SERVER/backup/depot-message-2026-11-29/`.
- O limite mostrado é 2000, o que `DepotChest` aplica de fato; `premiumDepotLimit` do `config.lua` não é usado pelo servidor. O número do stash é `getStashCount()` (pilhas, não unidades).

## Ordenação de containers no servidor (2026-11-29, compilada e instalada)

- Alterados em `canary-main`: `src/items/containers/container.hpp/.cpp` (`Container::sortItems`), `src/lua/functions/items/container_functions.hpp/.cpp` (binding), `data/scripts/creaturescripts/player/login.lua` (registra `ContainerSort`) e o novo `data/scripts/creaturescripts/others/container_sort.lua`. Originais em `D:/OT SERVER/backup/container-sort-2026-11-29/`.
- O `canary.exe` não é compilado nesta máquina: vem do GitHub Actions no fork `lucasgiovannibr/canary` (público). Esta versão é o branch `container-sort` (sai do `social-team-finder`; o workflow `build-windows-teamfinder.yml` ganhou esse branch), artefato `canary-windows-cmake-release`. Instalada em 2026-11-29; o executável anterior (28/11) está em `D:/OT SERVER/backup/container-sort-2026-11-29/exe-2026-11-28/`. Subiu sem erros e `Container.sortItems` existe; a ordenação foi testada em jogo pelo usuário.

