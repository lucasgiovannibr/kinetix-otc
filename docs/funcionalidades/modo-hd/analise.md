---
tipo: analise
status: em-andamento
area: modo-hd
versao: "15.40"
---

# Modo HD: análise e implementação

Feito em 2026-12-15. Implementado com a opção A (contornos); a B (cores) foi feita e retirada; C++, Lua e OTUI alterados. Testado
**offline** no cliente, sobre um trecho de Thais (mapa do Canary, sprites 15.40); **não testado em jogo** (ver
[roteiro-teste.md](roteiro-teste.md)).

O Modo HD é recurso **do projeto**: a `OptionsPageGraphics.qml` oficial só tem o Antialiasing (None, Antialiasing,
Smooth Retro). A caixa fica em Opções > Gráficos, ao lado do Antialiasing, desligada por padrão.

## 1. Por que a imagem de hoje parece borrada ou serrilhada

O mapa é desenhado em tamanho original, 32 px por quadrado, e só depois esticado para a janela (2,2x a 2,5x numa tela
Full HD). Quem decide a qualidade é esse esticão (`src/client/mapview.cpp`, `src/framework/graphics/framebuffer.cpp`):

| Modo | Como estica | Resultado |
|---|---|---|
| None | pixel mais próximo | nítido, com degraus |
| Antialiasing | média dos vizinhos | liso, porém borrado |
| Smooth Retro | desenha em 2x e faz a média | meio-termo |

## 2. Opções

| Opção | Ganho | Custo | Parecer |
|---|---|---|---|
| **A. Filtro de contorno para pixel art** no esticão (família xBR) | contornos e diagonais lisos, sem borrar | passo na placa de vídeo, pouca mudança no C++ | **recomendada** |
| **B. Ajuste de cores** no mesmo filtro | mais vida e contraste | quase zero | retirada: ficou chamativa |
| C. Ampliar cada sprite ao carregar | parecido com A | 4 a 16 vezes mais memória de textura; emendas entre sprites ampliadas em separado | não vale: A chega ao mesmo lugar |
| D. Sprites refeitas por IA | a única que cria detalhe novo | ver abaixo | projeto à parte |
| E. Luz mais suave, sombras, brilho em magias | clima, sobretudo à noite | médio, C++ | segunda etapa, se quiser |

Sobre a D: são 5.172 folhas de 384x384 (cerca de 3 GB descompactadas; 12 GB em 2x e 49 GB em 4x). As animações podem
tremer, porque cada quadro é recriado separado, e o pacote seria arte da CipSoft modificada para distribuir.
Relatos no OTLand citam imperfeições ao juntar sprites ampliadas uma a uma e que só ampliar não cria detalhe.

## 3. Filtro e medidas

O filtro (`modules/game_shaders/shaders/fragment/hdmode.frag`, escrito do zero, sem código de terceiros) amplia os
pixels com borda nítida e suaviza só os contornos de contraste forte. **As cores das sprites não mudam.**

A primeira versão misturava cores parecidas e aumentava saturação e contraste. O usuário achou agressiva, borrada e com
o vermelho do demon chamativo demais (2026-12-15); as duas coisas saíram. Não trazê-las de volta sem pedido.

| Constante | Valor | Efeito |
|---|---|---|
| `EDGE_MIN` | 0.25 | contraste mínimo para suavizar um contorno; abaixo dele a textura fica intacta |
| `STRENGTH` | 0.6 | 0 = pixel quadrado, 1 = contorno todo liso |

![Zoom](comparacao-zoom.png)

![Tela](comparacao-tela.png)

| Modo (medido no protótipo da primeira versão, RTX 4070 SUPER, mapa 15x11, sem limite de FPS) | FPS | Tempo por quadro |
|---|---|---|
| Antialiasing | 13.172 | 0,08 ms |
| Smooth Retro | 13.085 | 0,08 ms |
| HD contornos | 3.047 | 0,33 ms |
| HD contornos + cores | 3.030 | 0,33 ms |
| Só cores | 13.061 | 0,08 ms |

O custo é de cerca de 0,25 ms por quadro nesta placa (a 60 FPS há 16,6 ms disponíveis). Em vídeo integrado **não foi
medido**; o filtro calcula 4 amostras por pixel e pode cair para 1 se precisar.

O filtro não muda nomes, barras de vida, textos, inventário e janelas, desenhados fora do mapa.
Ele não cria detalhe que a sprite não tem.

## 4. Como está feito

| Arquivo | Papel |
|---|---|
| `src/client/mapview.cpp` | `setHDMode`, carga do filtro, aplicação ao esticar o mapa (`registerEvents`, `drawHDTexture`) |
| `src/framework/graphics/framebuffer.*` | `setNextDrawTexture`: desenha uma cópia ampliada no lugar da textura do mapa |
| `modules/game_shaders/shaders/fragment/hdmode.frag` | o filtro |
| `modules/client_options/data_options.lua` | opção `hdMode` |

- O filtro é lido uma vez por sessão: mudança no `.frag` vale ao reabrir o cliente, sem recompilar.
- Com o HD ligado o mapa é desenhado em escala 1, mesmo com Smooth Retro escolhido, e a lista de Antialiasing apaga.
- Com efeito de mapa (neve, chuva, névoa), o HD gera antes uma cópia de 1 a 4 vezes o tamanho e o efeito roda sobre ela.
- Com zoom em que o mapa não é ampliado, o filtro não age.
- A luz é desenhada depois do filtro e não muda.

Testado offline por capturas: ligar e desligar, Smooth Retro, neve, 7x5, 55x41, noite e câmera deslizando 1 px por vez.
A suíte `options` confere caixa, mapa, lista e Resetar.

### Piscada preta ao trocar de modo (corrigida em 2026-12-15)

Trocar HD, Antialiasing ou zoom recriava a textura do mapa vazia, e ela ia à tela preta até o próximo redesenho. Agora
`FrameBuffer::setSmooth` só troca o filtro da textura, e o tamanho novo (`DrawPool::setNextFramebufferSize`) entra junto
com os objetos desenhados para ele. Teste de 200 trocas rápidas com 1.600 capturas: 404 pretas antes, nenhuma depois.

## 5. Pontos em aberto

- Conferir em jogo: andar, água, magias, cavernas e andares transparentes.
- Medir numa placa de vídeo fraca; se pesar, reduzir de 4 para 1 amostra por pixel em `main()` do filtro.
- Efeito de mapa junto com HD faz um passo a mais; custo não medido.
- Opções D e E da seção 2 não foram feitas.

## 6. Fontes

| Fonte | O que deu |
|---|---|
| `OptionsPageGraphics.qml` (cliente oficial 15.40) | não há Modo HD no oficial |
| [TibiaQA](https://www.tibiaqa.com/15433/what-are-the-difference-between-none-smooth-retro-and-antialiasing) | diferença entre os três modos oficiais |
| [MMPX](https://about.roblox.com/publications/mmpx-style-preserving-pixel-art-magnification), [tutorial do xBR](https://forums.libretro.com/t/xbr-algorithm-tutorial/123/294) | filtros que ampliam pixel art preservando o estilo |
| [OTLand: 64x64 no OTCv8](https://otland.net/threads/how-to-use-upscaled-sprites-64x64-or-bigger-in-otcv8.288544/), [sprites 128x128 por IA](https://otland.net/threads/128x128-ai-enhanced-sprites.288077/) | limites da ampliação e da IA (experiência de terceiros, não regra oficial) |
