---
tipo: roteiro-teste
status: vivo
area: som
versao: "15.40"
---

# Som: roteiro de teste em jogo

Pré-requisitos: Canary 15.40 local e o `otclient.exe` compilado em 2026-12-15 ou depois. Um segundo personagem ajuda nos
testes de chat e de outros jogadores. Se algo não tocar, o módulo `game_soundDebug` mostra o que chegou e com que volume. Ele não carrega para o jogador: antes, rode no terminal `g_modules.ensureModuleLoaded('game_soundDebug')` (o botão "Sound Debug" e o atalho Ctrl+Alt+S só existem depois disso).
Análise: [analise.md](analise.md).

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Entrar no cliente com o som ligado | O hino toca na tela de login | |
| 2 | Botão da nota musical na barra de cima do login | Silencia só o hino; fica afundado e a dica vira "Ativar hino" | |
| 3 | Pôr o volume da música em 0 | O botão do hino fica apagado e a dica explica o motivo | |
| 4 | Entrar no jogo | O hino some aos poucos, em cerca de 2 s | |
| 5 | Opções > Som > Resetar | Tudo em 100 %, música em 50 %, caixas marcadas | |
| 6 | Mover o volume geral com um som tocando | O som muda na hora; em 0 aparece "0 % (desligado)" e o resto da página apaga | |
| 7 | Com o geral em 0, abrir Sons de Batalha e Sons da Interface | Aviso laranja e tudo apagado | |
| 8 | Desmarcar "Magias", fechar e abrir o cliente, marcar de novo | Atacar, Cura e Suporte continuam marcadas | |
| 9 | Lançar magia de ataque, cura e suporte; desmarcar uma de cada vez | Só a desmarcada fica muda | |
| 10 | Bater com arma, com "Armas" marcada e desmarcada | Toca / não toca | |
| 11 | Ficar perto e longe de outro jogador caçando | O volume cai com a distância; a 10 passos some | |
| 12 | Lutar com vários monstros iguais | Sem som dobrado nem estouro | |
| 13 | Comer e mover itens, testando as duas caixas | Cada caixa controla o seu | |
| 14 | Andar perto de fogo, água ou fonte | O som do objeto cresce ao chegar perto | |
| 15 | Receber mensagem em canal, guild, party e privada | Toca; desmarcando a caixa do canal, para | |
| 16 | Receber privada sem aba aberta (com "abrir nova aba" desligado) | Outro som, da caixa "Mensagens privadas no Local Chat" | |
| 17 | Silenciar uma aba pelo menu dela | Essa aba não toca mais | |
| 18 | Falar com um NPC | Toca com a caixa NPCs marcada | |
| 19 | VIP entrar e sair | Um som só em cada caso | |
| 20 | Apertar e soltar um botão devagar | Um som em cada movimento | |
| 21 | Abrir mini janela e janela comum | Um som ao abrir; clicar dentro não toca | |
| 22 | Comprar algo na Store | O baú chacoalha e depois abre, com som | |
| 23 | Adicionar e remover missão no Quest Tracker | Um som em cada caso | |
| 24 | Trocar o dispositivo de saída | O som passa para ele | |
| 25 | Se o servidor mandar `0x85` (ambiente e música) | Ambiente contínuo e música; id 0 para | |
