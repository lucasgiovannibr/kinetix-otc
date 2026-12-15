---
tipo: roteiro-teste
status: vivo
area: capturas-de-tela
versao: "15.40"
---

# Capturas de tela: roteiro de teste em jogo

Pré-requisitos: Canary 15.40 local, cliente com o `otclient.exe` compilado em 2026-12-14 ou depois (traz
`g_app.doScreenshotArea` e o backlog). Personagem com pouca vida para testar Low Health e um segundo personagem para
PvP. Análise: [analise.md](analise.md). A pasta das capturas é `%APPDATA%\otcr\otclient\otclient\screenshots`.

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Opções > Diversos > Capturas de Tela | Padrões: "Capturar só a janela do jogo" marcado, backlog e captura automática desmarcados, texto e eventos apagados | |
| 2 | Marcar "Ativar capturas de tela automáticas" | Texto e os 17 eventos ficam ativos | |
| 3 | Fechar e abrir o cliente | As marcações continuam iguais | |
| 4 | Ligar um atalho em Controles > Atalhos para "Misc.: Take Screenshot" e apertar | Arquivo `AAAA-MM-DD_hhmmsszzz_<nome>_Hotkey.png`, mensagem branca "A captura do evento Hotkey foi salva em '...'" e som | |
| 5 | Com "só a janela do jogo" marcado, abrir o PNG do passo 4 | Só o mapa, com nomes, barras e textos, sem cortes | |
| 6 | Desmarcar "só a janela do jogo" e repetir o atalho | O cliente inteiro | |
| 7 | Subir de nível (`/addexp` ou caçar) com Level Up marcado | `_LevelUp.png` | |
| 8 | Subir uma skill (treinar) com Skill Up marcado | `_SkillUp.png` | |
| 9 | Morrer para criatura com Death PvE marcado | `_DeathPvE.png` mostrando a morte | |
| 10 | Matar um boss de alavanca com Boss Defeated marcado | `_BossDefeated.png` | |
| 11 | Pegar o baú da Rapier Quest (Rookgaard) com Treasure Found marcado | `_TreasureFound.png` | |
| 12 | Ser atacado por outro jogador / morrer em PvP / matar um jogador | `_PlayerAttacking`, `_DeathPvP`, `_PlayerKill` (o servidor precisa mandar) | |
| 13 | Marcar um item no Drop Tracker e matar a criatura até cair | `_ValuableLoot.png` | |
| 14 | Com Impact Analyser já tendo um recorde, causar um dano maior | `_HighestDamageDealt.png` | |
| 15 | Descer a vida para 8% ou menos com Low Health marcado | Uma captura `_LowHealth.png`; outra só depois de sair da faixa e voltar | |
| 16 | Marcar o backlog, esperar 6 s e apertar o atalho | 6 arquivos `_Hotkey_1.png` ... `_Hotkey_6.png` (o último é o atual) | |
| 17 | Com o backlog marcado, conferir o FPS | Sem travadas fortes (o oficial avisa que pode engasgar) | |
| 18 | Botão "Abrir a pasta das capturas" | Abre a pasta `screenshots` | |
| 19 | Botão Resetar | Volta aos padrões do passo 1 | |
