---
tipo: roteiro-teste
status: vivo
area: locker
versao: "15.40"
---

# Locker e Search Locker: roteiro de teste em jogo

Canary local 15.40, um personagem e um GM. Análise e números dos casos: [analise](analise.md).
**Use o `canary.exe` e o `otclient.exe` de 2026-12-15 ou mais novos**: com um anterior, os passos 10 a 12 apagam conteúdo e atributos. Mesmo com o novo,
comece com itens sem valor. Anote sempre a posição do personagem.

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Pisar em frente ao locker e abrir | Depot Chest, Stash, Inbox, Market; lupa, minimizar e fechar | |
| 2 | Mouse na lupa | "Search for items stored in your depot, stash and your inbox" | |
| 3 | Locker em 33793,32753,4 (piso 31501) | Lupa aparece (L1) | |
| 4 | Reiniciar o servidor; primeiro a pisar em 32352,32226,7 | Lupa aparece (L2) | |
| 5 | GM em ghost pisa e sai; outro jogador pisa e abre | Lupa aparece (L3) | |
| 6 | Abrir o locker na diagonal, fora do piso | Lupa aparece e funciona (L4) | |
| 7 | Abrir no piso, andar 1 sqm e clicar na lupa | Se ainda há locker ao lado, abre a busca; se não, o Locker fecha (L5) | |
| 8 | Deslogar em frente ao locker, logar e abrir | Lupa aparece | |
| 9 | Afastar-se com a busca aberta | Locker e busca fecham | |
| 10 | Guardar mochila com 1 gold; buscar a mochila; ver o botão | Desligado, "Containers cannot be retrieved" (C1) | |
| 11 | Guardar anel usado em parte; retirar pela busca | Mantém o tempo restante (S1) | |
| 12 | Guardar item com imbuement; retirar pela busca | Mantém o imbuement (S1) | |
| 12a | Retirar anel com o dedo livre | Vai para a mochila, não é equipado | |
| 12b | Retirar mais do que cabe na mochila | Entra o que cabe, o resto fica no depot e aparece o aviso | |
| 13 | Escolher categoria e digitar; depois o contrário | Um limpa o outro (C2) | |
| 14 | No campo: setas, Enter, Esc | Muda o item, mostra o resultado, devolve o foco (C3) | |
| 15 | Altura ao abrir, ao esticar e ao encolher | 369, 411 e 302 (C4) | |
| 15a | Marcar Level, digitar e clicar em recarregar | Filtros e texto ficam (C8) | |
| 15b | Ao lado do locker: clique direito em item do Market > Show in Market | Abre o Market no item (C12) | |
| 15c | O mesmo longe do locker | A opção não aparece | |
| 16 | Arrastar item do resultado para a mochila | Sai do depot e o resultado atualiza | |
| 17 | Arrastar item da mochila para o resultado | Contorno vermelho, nada entra | |
| 18 | Clique direito no resultado > "Open item's container" | Abre a caixa certa | |
| 19 | Usar um item com tier pelo resultado | Resultado continua no mesmo tier (S3) | |
| 20 | Stash com mais de 65.535 de um item | Quantidade não dá a volta (S4) | |
| 21 | Pisar em frente ao locker com conta Free e com Premium | "available slots" 2000 e 15000 (S6) | |
| 22 | Com `freeDepotLimit = 5` no `config.lua` e conta Free: guardar 6 itens em caixas diferentes, sem relogar | O 6º é recusado | |
| 23 | Com o depot cheio: mover item de uma caixa para outra e retirar | Funciona | |
