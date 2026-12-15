---
tipo: roteiro-teste
status: vivo
area: opcoes-interface
versao: "15.40"
---

# Console, Janela do Jogo e Barras de Ação: roteiro de teste em jogo

Pré-requisitos: Canary 15.40 local, dois personagens e um monstro. Enquanto as correções da [análise](analise.md) não forem
feitas, os passos com um código **E** devem falhar. As etapas 1 a 6 já foram feitas:
nenhum passo deve falhar.

| # | Passo | Esperado | Erro | Resultado (data, quem) |
|---|---|---|---|---|
| 1 | Desmarcar a tecla e os parâmetros das barras, sair e entrar | Continuam escondidos | E1 | |
| 2 | Desmarcar a dica do botão e passar o mouse | Nenhuma dica | E2 | |
| 3 | Clicar em limpar a Barra 1 e depois em Cancelar | A barra continua cheia | E3 | |
| 4 | Limpar a Barra 1 e clicar em Ok | A barra esvazia e as teclas ficam | E3 | |
| 5 | Desmarcar "Mostrar mensagens" e examinar um item | Nada na tela; o texto sai no console | E4 | |
| 6 | Com ela desmarcada, atacar um monstro | Os números de dano continuam | E5 | |
| 7 | Receber privada com "Abrir abas novas" desligada e ligada | Local Chat; depois, aba própria | E6 | |
| 8 | Usar uma poção | "Aaaah..." sobre o personagem | E8 | |
| 9 | Usar uma magia | "Nome casts:" em amarelo no mapa e a fala no Local Chat | E13 | |
| 10 | Subir até o nível de uma magia nova, ou aprender uma com um NPC | Ela voa até o primeiro botão livre e fica com moldura dourada até o mouse passar | E11 | |
| 11 | Desmarcar a hora | "Segundos" fica apagado; a hora some das linhas antigas | E15, E17 | |
| 12 | Mudar tudo no Console, clicar em Resetar e Ok | Todas voltam ao padrão | E16 | |
| 13 | Receber um aviso de guild; depois entrar e sair de uma party | Guild: no canal dela. Party: Server Log (o Canary manda o canal 0) | E12 | |
| 14 | Matar um monstro com loot | O corpo brilha; para de brilhar com a opção desligada | E10 | |
| 15 | Trocar "Marcar o alvo" nas quatro opções | Moldura e realce seguem a escolha | E10 | |
| 16 | Desligar as duas opções de recarga com uma magia recarregando | A contagem some | | |
| 17 | Desmarcar "Todos" de um lado, fechar e abrir o cliente, marcar de novo | As mesmas barras de antes voltam | E19 | |
| 18 | Num canal, clicar no botão "M" ou usar Ctrl+M e examinar um item | O texto do Server Log aparece também no canal; de novo, para | E20 | |
| 19 | Com o canal da guild aberto, falar no Local Chat | A fala sai no Local Chat, não na guild | E13 | |
| 20 | Tomar dano com Show Status Messages desligada e ligada | Só ligada sai no Server Log, também a perda de mana | E14 | |
| 21 | Desmarcar "Mostrar magias" e usar uma magia; pedir a outro personagem que use uma | Some só a sua no mapa; as duas saem no Local Chat | E10 | |
| 22 | Desmarcar "Mostrar magias dos outros" e repetir | Some só a do outro | E10 | |
| 23 | Desmarcar os sons das poções e usar uma poção | Nada sobre o personagem | E10 | |
| 24 | Desmarcar os avisos de atalho e usar uma poção pela barra | Nada na tela; o aviso sai no Server Log | E10 | |
| 25 | Desmarcar a criatura bônus e entrar de novo | Nada na tela; as linhas saem no Server Log | E10 | |
| 26 | Subir um skill e, com a faixa aberta, desligar o banner e clicar em Apply | A faixa fecha | E21 | |
| 27 | Mudar as escalas em Interface e clicar em Resetar | Voltam a 1x | | |
| 28 | Desmarcar "Mostrar efeitos de texto" e atacar | Sem números; as falas continuam | E5 | |
| 29 | Ser atacado por um monstro com "Mostrar molduras de combate" ligada e desligada | Moldura por 1 s; desligada, nada | E10 | |
| 30 | Atacar um monstro e depois seguir um jogador, com "Moldura e realce" | Vermelho no atacado, verde no seguido, pulsando | E10 | |
| 31 | Passar o mouse sobre o alvo na Battle List | A moldura fica mais clara | | |
| 32 | Atacar corpo a corpo com espada, clava, machado e sem arma | Um golpe por acerto (o Canary não manda o `0x93` tipo 3: ainda é o deduzido) | E9 | |
| 33 | Tirar essa magia da barra, sair e entrar | Ela não volta sozinha | E11 | |
| 34 | Repetir o passo 10 com a barra 1 de baixo bloqueada | Vai para a próxima barra à vista | E11 | |
| 35 | Repetir com "Inserir magias novas automaticamente" desmarcada | Nada entra | E11 | |
| 36 | Mudar uma opção, clicar em Resetar e depois em Cancelar (ou Esc) | Abre a caixa "Resetar opções"; nada muda | E23 | |
| 37 | Repetir e clicar em Ok (ou Enter) | A página volta ao padrão e as Opções continuam abertas | E23 | |
| 38 | Resetar na página de Atalhos, em cada uma das três listas | Pergunta antes; só a lista aberta muda | E23 | |
