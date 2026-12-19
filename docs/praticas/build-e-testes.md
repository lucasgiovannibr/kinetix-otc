---
tipo: pratica
status: vivo
area: build
versao: "15.40"
---

# Build, testes e CI

Para mudanças só em Lua, OTUI, HTML ou imagens **não é preciso compilar**.

## Windows

Requisitos (`docs/building/`): Visual Studio 2026 com C++, vcpkg próprio com `VCPKG_ROOT` definido.

### CMake (presets)

Rodar no "Developer PowerShell" do Visual Studio:

```powershell
cmake --preset windows-release -DTOGGLE_BIN_FOLDER=ON -DOPTIONS_ENABLE_IPO=OFF
```

```powershell
cmake --build --preset windows-release
```

Com `TOGGLE_BIN_FOLDER=ON` o executável sai em `build/windows-release/bin/`. **Sem essa opção ele é gravado na raiz e substitui o `otclient.exe`.** As duas opções são as mesmas do CI. Outros presets: `windows-debug`, `windows-release-asan`, `windows-tests`, `windows-debug-msbuild`, `linux-*`, `macos-*`.

Nesta máquina use `tools/build_local.cmd` (ver `docs/projeto/ambiente-local.md`).

### Solução Visual Studio

`vc18/otclient.sln`, configurações `Debug`, `OpenGL`, `DirectX` (Win32 e x64).

### Atenção

Arquivos `.cpp`/`.h` novos precisam entrar em `src/CMakeLists.txt` **e** `vc18/otclient.vcxproj`. A build usa unity build e precompiled header: um `#include` esquecido pode passar localmente e quebrar em outra configuração.

## Outras plataformas

- Linux: `docs/building/ubuntu.md`, `debian.md`, `wsl-*.md`
- Android: `android/BUILDING.md`
- Web: `Dockerfile.browser`
- Docker: `Dockerfile`

### Problemas já vistos nesta máquina

- `LNK1235` (`otclient_core.lib` corrompida): apagar a lib e o `.obj` recém-gerado em `otclient-build/src` e compilar de novo.
- vcpkg mais novo que o `builtin-baseline` falha ao compilar `angle`.
- Instalar o executável só com o cliente fechado, guardando o anterior em `backup-exe/<data>-<motivo>/`.

## Conferir Lua sem abrir o cliente

O CI compila cada `.lua` de `data/`, `modules/` e `mods/` com LuaJIT. Localmente:

```powershell
& "D:\OT SERVER\CLIENTES\otclient-build\vcpkg_installed\x64-windows-static-release\tools\luajit\luajit.exe" -b "modules\game_store\game_store.lua" NUL
```

Telas são verificadas pelo teste offline com capturas (skill [otclient-testes-offline](../skills/otclient-testes-offline.md)).

## Testes (GoogleTest)

```powershell
cmake --preset windows-tests
```

```powershell
cmake --build --preset windows-tests
```

```powershell
ctest --test-dir build/windows-tests --output-on-failure
```

Cobertura atual é pequena (nada cobre as telas): `tests/map` (spectators), `tests/otml` (aliases), `tests/stdext` (codificação), `tests/ui` (nomes de estilo por dispositivo). 
### Testes de Lua (Proficiência)

`tests/lua/proficiency/zz_lua_tests.lua` roda dentro do próprio cliente (LuaJIT do motor), sem servidor nem jogador:

```powershell
powershell -File tools
un_lua_tests.ps1
```

O script copia o módulo de teste para `mods/zz_lua_tests`, abre e fecha o `otclient.exe`, lê as linhas `LUATEST PASS|FAIL`
no `otclient.log`, apaga o módulo e devolve código 0 (tudo passou) ou 1. 26 casos: a barra de etapas e as colunas da janela, custos de Shape e Refine, as 184
opções válidas, o mapa do X (augment, bestiary, gerais), valores lineares do rank 0 ao 10, nome, texto e ícone de cada
opção, selo de augment (helper, cartão do Shape e linha do Options) e a imagem oficial do destaque. Novo caso: uma
função `test('nome', function() ... end)` no arquivo. Ele já achou o Terra Burst (id 262) sem nome.

A linha `LUATEST SUMMARY` é escrita com `g_logger.warning`: o log só vai para o disco a partir de `warning`, e o cliente
fecha sem gravar o que ficou pendente. Com `info`, a suíte passa e o resumo some.

Suíte `bugreport` (`-Suite bugreport`, 27 casos): o id da fala lido pelo C++ no `0xAA`, o `0x81` do Report Text
abrindo a janela, os bytes do `0xF2` (Report Statement, Report Name, Report Bot/Macro, Report Text) e a janela Edit
Text com o botão "Report Text". No fim grava a captura `wtest_textwindow.png` na pasta de dados do cliente. Os títulos são
comparados com `tr()`, porque o cliente de teste pode estar em português.
Ela também confere um **envio feito no C++** (`0x9D`): `ProtocolGame:setTestCapture(true)` guarda o que as funções
de envio escrevem em vez de mandar à conexão e `takeTestSent()` devolve os bytes.

Suíte `cyclopedia` (`-Suite cyclopedia`, 5 casos): o leitor C++ do `0xDA` tipos 13, 14 e 15 (Offence, Defence, Misc)
no formato oficial 15.40, com `ProtocolGame:parseTestBuffer`; cada pacote é seguido de outro para acusar byte a mais
ou a menos. Para testar um executável ainda não instalado: `-Exe "..\otclient-build\bin\otclient.exe"`.

Suíte `targetselection` (`-Suite targetselection`, 15 casos): a mira que espera o clique (`TargetSelection`): botão que
escolhe, cancelar, Esc, sair do jogo, o que cada posição escolhe e cada tela que pede um alvo.

Suíte `analyser` (`-Suite analyser`, 8 casos): textos e cores das janelas do `game_analyser` (líder, fora da party,
saldo positivo e negativo, títulos, item rastreado, barra de XP) e o Boss Cooldowns com `0xBD` pelo leitor C++
(`TibiaBossCooldownRow`: ordem, cores, corte do nome, clique no verbete, lista vazia com o texto oficial).

Suíte `console` (`-Suite console`, 22 casos): para onde vai cada modo do `0xB4` e do `0xAA` (aba e tela, com os filtros
ligados e desligados), privadas, entradas e saídas de canal, linhas refeitas ao mudar hora e nível, botão "M" e Ctrl+M;
opções da Janela do Jogo (cada uma esconde só as suas mensagens da tela) e o fechamento da faixa de eventos.

Suíte `market` (`-Suite market`, 9 casos): categorias (ordem, escolhida, busca, reabertura), lista de itens (sem item no
Locker a 50%, escolhida que acompanha a rolagem, fundo da lista) e os textos de Details e Statistics. Sem jogador
simulado os filtros recusam todos os itens: a suíte troca `checkSortMarketOptions`.

Suíte `wheel` (`-Suite wheel`, 12 casos): textos da Roda acesos e apagados, magia com augment e suas dicas, presets (abrir a
aba não perde mudanças, escolher, apagar, barra de rolagem), custos do Gem Atelier e grau aceso no Fragment Workshop. O
jogador é simulado na própria suíte.

Suíte `cyclopediaui` (`-Suite cyclopediaui`, 17 casos): telas da Cyclopedia (linha escolhida, preço sem saldo, casa em
leilão, cores de Character Stats, Defence, PvP Kills, Achievements, Item Summary e Titles, Boss Slots) e as peças comuns:
botão de limpar a busca, `TibiaListRow`, corte do título de um bloco e `TibiaCurrencyView` em janela escondida. O
`onGameStart` de um Controller só termina num evento seguinte: a suíte espera 600 ms antes de abrir a janela.

Suíte `hud` (`-Suite hud`, 14 casos): condições especiais com `0xA2` e `0xA9` simulados (filtro único do mapa e da barra,
ordem, ícone de cada nível, textos traduzidos) e as caixas da lista na página HUD.

Suíte `hudmap` (`-Suite hudmap`, 27 casos): voo da magia nova, molduras, realce do alvo, brilho de loot, golpe e HUD sobre as criaturas com uma sessão simulada (`playRecord`), que desenha o mapa
de verdade; caixas das duas colunas, arcos, Resetar, Ctrl+N e capturas `wtest_hudmap_*.png`.

Suíte `bossdifficulty` (`-Suite bossdifficulty`, 26 casos): pacotes 0x2F e 0xC2 simulados, número fixo para quem não é líder,
Enter, colunas dos valores, animações só com a janela aberta e a barra de rolagem que só aparece quando precisa.

Suíte `rewardwall` (`-Suite rewardwall`, 18 casos): pacotes `0xE4` e `0xE2` simulados, dia como barra ou botão, textos de cada
estado, os cinco estados da sequência, jokers insuficientes, caixas de confirmação (trocadas por uma falsa), tabela do
History e os leitores C++ com bytes reais.

Suíte `options` (`-Suite options`, 43 casos): a confirmação do Reset em cada página, as 17 páginas das Opções abertas e medidas (altura, texto cortado, texto sob o
slider), atraso do teclado por faixa, volume em "off", Reset, condições especiais, janelas de preset e de tecla, Control
Buttons e Screenshots com o jogo simulado. As capturas saem na língua configurada (`wtest_opt_<língua>_<página>.png`).

Suíte `proficiencyui` (`-Suite proficiencyui`, 23 casos): as quatro janelas da Proficiência medidas contra o QML, motivos do
Modify, Ok/Apply/Reset e Close/Cancel, Shape (hover, sem saldo, rank máximo, trava de 1 s), Reshape (Keep, Replace, duas
ofertas) e a tabela de opções, com jogador e pacotes simulados. As regras dos perks ficam na suíte `proficiency`.

Suíte `actionbar` (`-Suite actionbar`, 35 casos): Auto-Insert New Spells, botões das barras (um estilo, margem das laterais), dica do cadeado nos
dois estados, os três painéis de multi-ação (tamanho, posição e ordem do QML; espaços sem imagem de apertado) e as janelas de atribuição: largura e título
oficiais, Ok/Apply só com algo escolhido, busca e filtro de magias aprendidas, Target Options gravadas, opções de um
objeto, Edit Hotkey com tecla já usada, barra travada. Mapeamentos só na memória (`ApiJson.saveData` trocado): nada vai
para o `clientoptions.json`. Capturas `wtest_ab_<língua>_<tela>.png`.

Suíte `charlist` (`-Suite charlist`, 40 casos): telas antes do jogo com conta e serviço de contas falsos: Select Character
(colunas, ordem, fixados, busca), Create a new Character, Start Your Journey (balões, regras da senha, pedidos oficiais),
erros, fila de espera, login (alinhamento, Tab, servidor único) e token, com capturas em inglês e português. A
`accountservice` (4 casos) repete as conferências contra o site local e precisa dele ligado; não cria conta.

Suíte `outfitwindow` (`-Suite outfitwindow`, 18 casos): Customise Character aberta com listas simuladas: ordem da lista, Ok
fechado para o que não é possuído, addons lembrados, Mount e Show Outfit, familiar, filtros, cores, presets, Copy e Paste com
o texto do cliente oficial e a caminhada da prévia; cores da montaria e familiar, com os pacotes 0xC8 e 0xD3 em bytes reais no C++. Não grava o `outfit.json` nem mexe na área de transferência.

Suíte `storeui` (`-Suite storeui`, 17 casos): Store fora da lista e da confirmação (que têm `storelist` e `storeconfirm`):
menu, busca a partir de 3 letras, saldo de tokens, History (valores, cores, moedas, páginas, corte do texto), textos da
descrição, sexo do hireling, janelas de presente e de nomes, baú da compra concluída e prova de outfit.

Suíte `graph` (`-Suite graph`, 20 casos): o gráfico `TibiaGraph` (números, medidas, escala, linha, séries) e os cinco
analisadores que o usam (nomes, reset, valores da sessão, menu, DPS no mesmo instante do golpe).

Suíte `gauge` (`-Suite gauge`, 17 casos): o medidor `TibiaGauge` (conta do desvio, posição do ponteiro, linha do alvo,
espelho, dica) e os quatro analisadores que o usam.

Suíte `colorgrid` (`-Suite colorgrid`, 7 casos): `TibiaColorSelectionGrid` (medida, cor escolhida, limites, apertar e arrastar,
linha incompleta) e as janelas Outfit e Try Hireling Dress, sem gravar o `outfit.json` do usuário.

Suíte `progressbar` (`-Suite progressbar`, 10 casos): o `TibiaProgressBarSegmented`, o arredondamento do preenchimento, `TibiaProgressBarOrangeToGreen` (medida, cor por valor, vazia), a cor fixa
das outras barras, os dois painéis da Roda e a barra de tempo do Imbuing.

Suíte `calendarday` (`-Suite calendarday`, 19 casos): `TibiaCalendarDay` e `TibiaCalendar` (cores, estados, eventos que
cabem, marcadores, grade do mês) e o Event Schedule (ordem, dicas, setas, colunas do login antes e depois do server save).

Suíte `iconselection` (`-Suite iconselection`, 12 casos): `TibiaIconSelectionButton` (estados, posição do ícone, grupo) e
as três telas que o usam: "Edit Mark" do minimapa, "Edit VIP" e filtro de marcas do mapa da Cyclopedia.

Suíte `minimaprose` (`-Suite minimaprose`, 11 casos): `TibiaMinimapRose` (direções, centro, céu sem falha em todas as
horas, hora do jogo) e os três mapas que a usam (distância de cada clique e volta ao centro).

Suíte `maplayers` (`-Suite maplayers`, 15 casos): `TibiaMapLayersSlider` (clique, arrasto, roda, faixa, sem mapa), medidas
do painel do minimapa, botões de zoom e os três mapas, com a faixa de andares de todas as casas dos assets.

Suíte `forge` (`-Suite forge`, 38 casos): janela da Exaltation Forge (botão de forja e quadriculado, ícones de ajuda, barra de abas e rodapé dentro da moldura, texto
das abas sem passar pelo ícone, textos oficiais de hover, resultado e histórico, tradução), com capturas
`wtest_forge_*.png` em português e inglês.

Suíte `minijanelas` (`-Suite minijanelas`, 25 casos): `0xD0` do Quest Tracker enviado byte a byte como o oficial (sem byte
sobrando), `0x5D` do Imbuement Tracker pelo leitor C++ com o slot 0 vazio (moldura `1pixel-up-frame`, "Empty slot") e o 1
imbuído, as células `TibiaImbuementInfoCell` (cores, dica, 3 células), as linhas `TibiaQuestTrackerRow` do Quest Tracker
(separador, cores, completa, corte, destaque, pin), as linhas `TibiaTrackerRow` do Kill Tracker (dicas oficiais, green1,
Weekly expirada em red2), o Bestiary/Bosstiary Tracker com `0xB9` pelo leitor C++ (`TibiaCreatureTrackerRow`: 3 etapas de
14 px com 1 px, abates no meio, dicas por etapa, cooldown do modo Bosstiary, `Stop tracking`), as linhas `TibiaSpellListRow`
da Spell List (destaque, cores, setas, clique direito no menu de filtros, sombreado de não poder lançar), o menu de filtros
oficial da Spell List (16 itens, opções salvas com os nomes do `client.exe`) com `0x2E` e `0x60` pelo leitor C++, as linhas
`TibiaSkillEntry` do Skills (cores dos tokens, piscar, recuos, clique na barra; captura `wtest_minijanelas_skills.png`), as linhas
`TibiaBattleListEntry`/`TibiaBattleListEntryParty` com criaturas simuladas (22/26 px, cores do nome, molduras empilhadas,
ícones à direita, faixas de vida, mana, fora do alcance; captura `wtest_minijanelas_battlerows.png`), botão da lista secundária da Battle (12×12, cinza com Premium, azul sem), botões do cabeçalho de 10 mini janelas
(quais aparecem e a posição de cada um, `header-buttons`), "Show More" da Spell List com texto, e o limite de missões no Quest
Log (caixa desativada com o "i", missão rastreada ativa, uma vaga reativa). Guarda e devolve `/settings/questtracking.json`.

Suíte `htmlmotor` (`-Suite htmlmotor`, 15 casos): página HTML mínima (`zz_lua_tests_page.html`) que confere o layout
do motor contra o que um navegador faz: margens verticais entre blocos e componentes, junção de margens, posição
absoluta (também depois de medida de novo) e filho próprio de componente fora do fluxo. Uma suíte pode trazer páginas `zz_lua_tests*.html`: o
`run_lua_tests.ps1` as copia para `modules/zz_lua_tests` (pasta sem `.otmod`, lida por `g_html.load`) e apaga no fim.

Suíte `itemgrid` (`-Suite itemgrid`, 16 casos): `TibiaItemSelectionGrid` (medidas, borda, clique, rolagem, tier, quantidade,
estrelas) e as quatro grades da Forge com lista simulada do servidor.

Suíte `autorepeat` (`-Suite autorepeat`, 25 casos): `TibiaAutorepeatIconButton` e `g_mouse.bindAutoRepeat` (tempos, teclas,
parar ao soltar, sair ou desativar) e quem usa: slider, barra de rolagem, spin box, pontos da Roda e setas das barras de ação.

Suíte `storeconfirm` (`-Suite storeconfirm`, 16 casos): janela "Confirmation of Purchase" aberta pelo botão Buy da Store com
produtos simulados (medidas, quantidades, New/Sale/Time, moedas, tokens, nome longo, Buy/Cancel/Enter/Esc, português).

Suíte `storelist` (`-Suite storelist`, 11 casos): cartões das listas e da Home e painel de compra da Store (faixas, cores, preço
riscado, tooltips, Free, falta de saldo, botão azul/cinza). Os dados são tabelas Lua: a leitura do pacote 0xFC não é testada.

Suíte `storedeeplink` (`-Suite storedeeplink`, 18 casos): leitor C++ do `0xA8` (destino do botão da Store) com bytes reais de
cada tipo (0 a 5 e um desconhecido) e dois seguidos, sempre com um `0x19` depois para pegar byte lido a mais ou a menos; e o
clique no botão Store (`game_store.toggle`) com os pedidos de `g_game` trocados por falsos: o pedido de cada destino, a Home
sem destino ou com tipo 0, o destino mantido no clique seguinte e esquecido no fim do jogo.

Suítes da Fase 1 da auditoria 2026-12-17 (`docs/projeto/auditoria-2026-12-17/README.md`, seção 5):
`fase1_leitura` (43 casos: cada pacote corrigido passa por `ProtocolGame:parseTestBuffer` seguido de um `0xEF` de controle,
que só chega certo se o leitor consumiu os bytes exatos; inclui o `0xC8` com a feature OTCR 118 no formato do Canary),
`fase1_envio` (7 casos: só a API dos envios; os bytes ficam para o teste em jogo com o log do Canary), `fase1_login` (12
casos: login web, `setUniqueServer`, id do pedido, HTTP/HTTPS pelo esquema; sem cobertura da parte C++), `fase1_store_market`
(20 casos: respostas do Market, bundle e banners da Store), `fase1_interface` (20 casos: 0x2D, Expert e PvP, Battle List,
Exiva, Quick Loot, Cyclopedia, 0x5A) e `fase1_actionbar_opcoes` (19 casos: 0x5E, 0x9F, cooldowns, Clear Cache, Reset de Misc,
SpinBox). Alguns casos dependem do executável compilado com as mudanças da Fase 1.

Suíte `houses` (`-Suite houses`, 27 casos): `TibiaKeyValueRowLayout`, `TibiaDatePicker`, `ServerTime` e a aba Houses da
Cyclopedia com uma lista simulada (detalhes de cada estado, as sete telas de ação, o código e a data enviados, avisos dos
campos e textos de resultado). A leitura dos pacotes 195 e 199 não é testada.

Suítes `fase5_*` (12, Fase 5 da auditoria, 2026-12-18): `cpp_protocolo`, `cpp_motor`, `mercado`, `containers_loot`,
`cyclopedia_analisadores_topo`, `battle_party_magias`, `modulos_carregados`, `estilos_imagens`, `traducoes`,
`documentacao`, `assumed_entrada_interface` e `assumed_sistemas_loja`. Conferem também o que **não** pode voltar (módulo,
estilo e marcador removidos): mudou um `ASSUMED(15.40)` desses módulos, ajuste a contagem na suíte. A
`accountservice` precisa do site local em `127.0.0.1:8000` respondendo em menos de 3 s.

## CI (`.github/workflows/`)

- Build para Windows, Linux, macOS, Android, Web e Docker
- Sintaxe Lua: `luajit -b` em todos os `.lua` de `data/`, `modules/`, `mods/`
- reviewdog: cppcheck, luacheck, xmllint (`.reviewdog.yml`)
- `pages.yml` (só no fork `lucasgiovannibr/kinetix-otc`): publica `docs/catalogo/` no GitHub Pages; ver
  `docs/catalogo/README.md`

## Estilo

- `.editorconfig`: 4 espaços em C++ e Lua; OTML/OTUI com 2.
- C++20 (MSVC); GCC/Clang usam C++23.
- Nomes: classes `PascalCase`, métodos `camelCase`, membros `m_`, globais `g_`, ponteiros `XxxPtr`.
