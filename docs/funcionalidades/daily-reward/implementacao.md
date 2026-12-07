---
tipo: funcionalidade
status: vivo
area: daily-reward
versao: "15.40"
---

# Daily Reward e Reward Wall: notas de implementação

Seções extraídas de `projeto/ambiente-local.md` na reorganização de 2026-12-06 (texto original, sem alteração; cada seção mantém a data em que foi escrita).

## Reward Wall e Daily Reward novos (2026-11-30)

Janela refeita e regras do Winter Update 2026 em `canary-main`; originais em
`D:/OT SERVER/backup/daily-reward-2026-11-30/`. Testado só offline (janela com dados simulados; script do servidor
com o motor simulado).

- **Vale ao reiniciar o servidor (Lua)**: sete recompensas novas, resgate com um clique, Cosmetic Tokens
  (KV `daily-reward/cosmetic-tokens`), XP Boost
  diário com tempo próprio que soma com o da Store, regeneração de stamina e soul das áreas de descanso pela conta.
- **C++ compilado e instalado em 2026-11-30** (`container-sort`, commit `e3614d4`, Actions run 46547003606): chance
  de weapon proficiency XP em dobro, regeneração de HP/mana das áreas de descanso pela conta
  (`Player::getRestingAreaBonusLevel`) e o XP Boost diário na janela de skills. Executável anterior em
  `canary-main/backup-exe/2026-11-30-daily-reward/`. Servidor iniciado e testado em jogo em 2026-12-03 (roteiro `docs/funcionalidades/daily-reward/roteiro-teste.md`, sem erro relatado, sem detalhe por caso).
- O push não disparou o build (GitHub tinha desativado o Actions do fork); foi disparado à mão com
  `gh workflow run 434030199 --ref container-sort`.

