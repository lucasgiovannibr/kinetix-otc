---
tipo: analise
status: em-andamento
area: som
versao: "15.40"
---

# Som: análise e correções

Feito em 2026-12-14. Há código alterado (Lua, OTUI e C++). Testado **offline** com pacotes `0x83` e `0x85` simulados e
sons reais (suíte `sounds`, 39 testes); **não testado em jogo** (ver [roteiro-teste.md](roteiro-teste.md)).

## 1. Fontes

| Fonte | Versão | O que deu |
|---|---|---|
| `recursos-exe-1540/qml/OptionsPageSound.qml`, `OptionsPageBattleSounds.qml`, `OptionsPageUISounds.qml` | 15.40 | montagem das 3 páginas e o que desativa o quê |
| `TibiaMenuSlider.qml`, `gamewindow.qml`, `TibiaButton.qml`, `StorePurchaseSuccessDialog.qml` | 15.40 | texto do slider, botão Mute Anthem, sons de apertar e soltar, baú da Store |
| `client.en.qm` | 15.40 | todos os textos |
| `client.exe`: `FUN_1400f9420` (padrões), `FUN_140575780` (filtro), `FUN_140575fd0` (canal do chat), `FUN_1406c9d90` (0x83), `FUN_140581c10` (0x85), seção `[SOUND]` embutida | 15.40 | regras abaixo |
| `data/sounds/1540/sounds-*.dat` | 15.40 | 857 arquivos, 598 efeitos, 92 ambientes, 9 ambientes de objeto, 26 músicas |
| [Version 13 Updates](https://tibia.fandom.com/wiki/Version_13_Updates), [TibiaQA](https://tibiaqa.com/31500/how-does-sound-work-in-tibia) | 13 (provável) | contexto da estreia do som; nada usado como regra |

## 2. As três páginas no oficial

Todo volume vai de 0 a 100, com o texto "Master Volume: 100 %" e, no zero, "Master Volume: 0 % (off)". Padrões:
**tudo em 100, menos a música, em 50**; todas as caixas marcadas; dispositivo "(auto-select)".

| Página | Controle | Regra |
|---|---|---|
| Sound | Sound Device | troca a saída; a página inteira fica desativada se o motor de som não iniciou |
| Sound | Master Volume | multiplica todos. Em 0 desativa o resto da página e mostra o aviso nas outras duas |
| Sound | Music Volume + Anthem | Anthem só vale com a música acima de 0 |
| Sound | Ambience Volume | ambiente do lugar e dos objetos |
| Sound | Item Volume + Food and Beverages, Move Item | caixas desativadas com o volume em 0 |
| Sound | Event Volume | level, conquista, captura de tela |
| Battle Sounds | Own Battle Sounds, Other Players | Spells (Attack, Healing, Support) e Weapons |
| Battle Sounds | Creatures | Creature Noises, Death, Attacks and Spells |
| UI Sounds | UI Volume | UI interactions, Join/leave Party, VIP login/logout, Console Messages com 9 caixas |

As caixas sob **Spells** e **Console Messages** ficam só desativadas quando a de cima é desmarcada: a marca continua.

## 3. Qual opção vale para cada som

O banco dá um tipo a cada som e o servidor diz a origem. Volume final = opção × volume geral.

| Tipo do som | Volume | Caixas |
|---|---|---|
| 1 ataque, 2 cura, 3 suporte | Own / Other Players, pela origem | Spells **e** a caixa do tipo |
| 19 magia genérica | Own / Other Players | Spells e qualquer uma das três |
| 4 arma | Own / Other Players | Weapons |
| 1 a 4 e 19 vindos de criatura | Creatures | Attacks and Spells |
| 1 a 4 e 19 globais | só o geral | nenhuma |
| 5 ruído, 6 morte, 7 ataque de criatura | Creatures | Creature Noises, Death, Attacks and Spells |
| 8 ambiente | Ambience | nenhuma |
| 9 comida, 10 mover item | Item | Food and Beverages, Move Item |
| 11 evento | Event | nenhuma |
| 12 interface | UI | UI interactions |
| 13 mensagem privada no Local Chat | UI | Console Messages e Private Messages in Local Chat |
| 14 mensagem de chat | UI | Console Messages e a caixa do canal |
| 15 party, 16 VIP, 17 raid, 18 sistema | UI | só a própria caixa |

Caixa do canal, pelo id: menor que 10 Global; 10 a 9999 Private Messages; 10000 a 19999 Guild; 20000 a 29999 Team
Finder; 30000 a 65533 Party. O Canary abre guild e party com os ids 0 e 1, tratados à parte. Canal silenciado (menu
"Mute") não toca.

## 4. Como cada som toca

- **Distância (`0x83`)**: 100 − 10 × (maior distância em x ou y + 3 × andares) por cento. A 10 passos, silêncio.
- **Variação**: o banco dá uma faixa de volume e de tom, sorteada a cada vez.
- **Repetição**: o mesmo efeito vindo de várias posições no mesmo lote toca uma vez, no volume mais alto. Sem tempo de
  espera entre um e outro, no máximo 64 sons juntos e sem efeito esquerda/direita.
- **Ambiente do lugar (`0x85` tipo 0)**: som contínuo com fade de 1 s e efeitos soltos com intervalo ±50%.
- **Ambiente de objeto**: o arquivo muda com a quantidade de objetos; 10% a menos por passo, fade de 0,5 s.
- **Música (`0x85` tipo 1)**: três tipos no banco: comum, imediata (22 e 25) e título (7, o hino). Imediata e hino entram
  já, com fade de 2 s. A comum espera de 10 a 120 s depois do hino e de 120 a 600 s entre músicas, e não repete antes de
  600 a 1200 s (imediata: 60 a 180 s).
- **Sons que o cliente dispara**: apertar (2774) e soltar (2775) botão; abrir janela ou mini janela (2785); chat (2782 e
  2783); baú da Store (2780, 2781); Quest Tracker (2854, 2855); captura de tela (2773). Party, raid, sistema, level e VIP
  vêm do servidor.

## 5. O que estava errado e foi corrigido

| # | Antes | Agora |
|---|---|---|
| 1 | `0x85` lido e jogado fora: sem música nem ambiente do lugar | os 3 tipos funcionam (`soundmanager_triggers.cpp`) |
| 2 | Nenhum som de chat tocava; as caixas de canal não faziam nada | canal, privada, privada no Local Chat e NPC tocam pela caixa certa |
| 3 | Desmarcar Spells ou Console Messages gravava as caixas filhas como desmarcadas e as perdia ao reiniciar | só desativa; um ajuste único recupera quem já tinha perdido |
| 4 | A caixa Spells não era lida pelo motor | lida |
| 5 | Party dependia da caixa "Party" do chat; chat e privada no Local Chat trocados | tabela da seção 3 |
| 6 | Mudar um volume só valia para o próximo som em parte dos canais | o slider alcança o que está tocando |
| 7 | Espera de 1 s entre sons iguais, distância até 8 e esquerda/direita | regras da seção 4 |
| 8 | Sem variação de tom; volume sempre no máximo da faixa | sorteio do banco |
| 9 | Volume em 1% era tratado como mudo | 1% vale |
| 10 | "UI interactions" desligava o canal inteiro (chat, party e VIP junto) | só os sons de interface |
| 11 | Padrões: geral 25, música 100 | geral 100, música 50 |
| 12 | Texto "100%" e "off" | "100 %" e "0 % (off)" |
| 13 | Botão tocava só no clique | toca ao apertar e ao soltar |
| 14 | Clicar dentro de uma mini janela tocava o som de abrir | toca ao abrir |
| 15 | Diálogo criado já visível não tocava | toca |
| 16 | Som da captura de tela usava o volume da interface | usa Event Volume |
| 17 | Botão da barra de login mutava tudo | "Mute Anthem" oficial, com os 3 estados; o mudo geral continua no atalho "Sound: Mute/unmute" |
| 18 | Hino num arquivo à parte | música título do banco (mesmo arquivo); cópia removida |
| 19 | Som pedido por id podia tocar outro arquivo (26 ids repetidos entre arquivos e efeitos) | o id é sempre de efeito |

## 6. Suposições e diferenças

- `ASSUMED(15.40)`: no `0x83` tipo 7, o enum 1 toca 250 ms depois. O valor de 250 ms existe no `client.exe`, mas o uso
  não foi localizado.
- `ASSUMED(15.40)`: a mensagem do próprio personagem não toca. O oficial consulta uma lista de nomes cujo conteúdo não foi
  identificado. Fala ao redor do personagem (Local Chat) também não toca.
- O oficial segura a música comum durante o combate conforme `musicVolumeWithBattlesign`; o valor padrão não foi
  encontrado, então **não foi feito**.
- O oficial tem um Master Volume também na página Basic, que o nosso cliente não tem.
- O som 2784 (enviar mensagem) existe no banco, mas não foi achado nada que o toque no oficial.
- Em português, "Attack" aparece como "Atacar", porque o texto é o mesmo do menu de atacar.

## 7. O que depende do servidor

O Canary local tem as funções de `0x83` e `0x85`, mas não foi achado envio de som para party, raid, mensagem do sistema
nem level. Essas caixas estão prontas e só vão tocar quando o servidor mandar.

## 8. Testes

`powershell -File tools\run_lua_tests.ps1 -Suite sounds`: padrões, canal e caixa de cada tipo, `0x83` (distância, andar,
repetição, atraso), `0x85` (ambiente, música, efeito), ambiente de objeto, hino, botão Mute Anthem, sons do chat, janela,
textos e estados das 3 páginas. Toca de verdade, a 1% de volume.
