---
tipo: roteiro-teste
status: vivo
area: hud
versao: "15.40"
---

# HUD: roteiro de teste em jogo

Pré-requisitos: Canary 15.40 local, um mago (escudo de magia), um monge (harmonia) e um segundo personagem.
Enquanto as correções da [análise](analise.md) não forem feitas, os passos com um código **E** devem falhar, menos os
marcados "feito", já corrigidos e testados só offline.

| # | Passo | Esperado | Erro | Resultado (data, quem) |
|---|---|---|---|---|
| 1 | Desmarcar "HUD do seu personagem" | Some tudo do personagem; as outras criaturas continuam | E3, feito | |
| 2 | Desmarcar "Mostrar nome" nas outras criaturas | O seu nome continua | E4, feito | |
| 3 | Desligar só a vida do personagem | A barra de mana continua | E5, feito | |
| 4 | Desligar "Mostrar marcas" nas outras criaturas | Somem caveira, party e guild dos outros | E3, feito | |
| 5 | Desligar "Mostrar ícones de NPC" perto de um comerciante | O ícone some e o nome fica | E3, feito | |
| 6 | Mago com escudo de magia | Linha fina entre a vida e a mana | feito | |
| 7 | Ligar os arcos e trocar o tamanho | Pequeno, padrão e grande | E3, feito | |
| 8 | Mover Distância e Opacidade | Arcos e lista de condições acompanham; opacidade para em 20 % | E13, E14, feito | |
| 9 | Mago com escudo: desligar o arco de vida | O arco do escudo continua | E6, feito | |
| 10 | Monge: trocar harmonia entre vida e mana | A harmonia muda de lado | E3, E16, feito | |
| 11 | Ficar envenenado com "Na barra" desmarcado para Poisoned | O ícone não aparece na barra | E1, feito | |
| 12 | Desmarcar a caixa geral "Na barra" | A barra fica sem ícones | E1, feito | |
| 13 | Subir uma condição na lista com duas ativas | A ordem muda no HUD e na barra | E1, feito | |
| 14 | Atacar outro jogador | Só o bloqueio de PZ aparece, sem o de logout | E9, feito | |
| 15 | Receber Powerless | O ícone é o rosto de boca fechada | E2, feito | |
| 16 | Monge em party com virtude ativa | Ícone da virtude na barra e no HUD | E2, feito | |
| 17 | Entrar em uma área de descanso | Resting Area aparece, se marcada | E7, feito | |
| 18 | Ficar com mais de 6 condições | 6 ícones e reticências no fim da lista do mapa | feito, corte em 6 a confirmar | |
| 19 | Mudar tudo e apertar Resetar | Todas as opções da página voltam ao padrão | E8, feito | |
| 20 | Fechar e abrir o cliente | Marcas, ordem e sliders iguais | | |
| 21 | Passar o mouse nos ícones da barra e nas linhas da lista | Textos em português, sem corte | E17, E18, E19, feito | |
| 22 | Mago com escudo de magia novo | Um ícone só, na barra e no mapa | E11, feito | |
| 23 | Ficar com fome e comer | O ícone entra e sai sem mexer nos outros | | |
| 24 | Ganhar uma mácula nos covis de Bakragore | Ícone do nível e penalidades no texto | E7, feito | |
| 25 | Sair da área de descanso e relogar fora dela | O ícone não fica preso | E7, feito | |
| 26 | Desmarcar "Mostrar barras" | Somem vida, mana e harmonia do seu nome; os arcos continuam | E3, feito | |
| 27 | Desmarcar "HUD do seu personagem" com condições ativas | Arcos e lista de condições do mapa somem; a barra continua | feito | |
| 28 | Apertar Ctrl+N quatro vezes | Sem nomes, sem nada, só nomes, tudo; o seu personagem acompanha | feito | |
| 29 | Andar com várias criaturas na borda da tela | Nomes e barras sem piscar nem sumir | feito | |
| 30 | Perder e recuperar vida e mana com os arcos ligados | O arco desce e sobe, e o da vida muda de cor com o nome | feito | |
| 31 | Arcos grandes com distância de 100 % | Nada sai do mapa e as condições não ficam por baixo do arco | feito | |
| 32 | Mudar o tamanho da janela e o modo de visão (Ctrl+.) | Arcos e condições acompanham o mapa | feito | |
| 33 | Comparar a altura dos arcos com o cliente oficial | Centro dos arcos na altura do corpo do personagem | a confirmar | |
| 34 | Abrir o cliente depois da atualização | Arcos, condições e barras continuam ligados como você deixou | E12, feito | |
| 35 | Clicar no mapa em cima da lista de condições | O personagem anda; a lista não segura o clique | feito | |
| 36 | Clicar em uma linha da tabela e usar Up, Down, Page Up e Page Down | A escolha anda e a lista rola junto; o personagem não se mexe | feito | |
