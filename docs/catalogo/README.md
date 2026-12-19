# Páginas da documentação

A documentação é lida em páginas HTML. Abra [index.html](index.html) no navegador: ali estão as **fichas de tela** e
todos os **documentos** (funcionalidades, referência, práticas, projeto e skills), com busca e menu.

As páginas são **geradas**. Ninguém edita `.html` à mão: muda-se a fonte e roda-se o gerador.

| O que | Fonte (onde se edita) | Página gerada |
|---|---|---|
| Ficha de tela | `docs/catalogo/dados/<area>/<tela>.json` | `telas/<area>.html` |
| Documento de texto | o `.md` em `docs/<pasta>/...` | `doc/<pasta>/....html` |
| Captura de tela | print da suíte offline, recortado por `tools/capturas_catalogo.py` | `capturas/<area>/*.png` |
| Visual | `assets/catalogo.css` e `assets/catalogo.js` | (copiado ou ligado em cada página) |

Os `.md` continuam existindo só como **texto-fonte**: `CLAUDE.md`, `AGENTS.md` e as skills precisam ser `.md` porque
são carregados pelas ferramentas, e os outros são o que o gerador converte. Informação nova sobre uma tela vai na
ficha, não num `.md`.

## Pastas

```
docs/catalogo/
  index.html            início: números, telas, documentos por sistema, busca
  telas/<area>.html     fichas de uma área (GERADO)
  doc/...               um .html por documento, no mesmo caminho do .md (GERADO)
  dados/<area>/         _area.json e uma ficha .json por tela (FONTE)
  capturas/<area>/      capturas do nosso cliente (geradas pelo script de capturas)
  assets/               catalogo.css e catalogo.js (escritos à mão)
```

## Comandos

```powershell
python tools/gen_catalogo.py          # confere as fontes e grava todas as páginas
python tools/gen_catalogo.py --check  # só confere: fichas, arquivos citados e páginas em dia
python tools/capturas_catalogo.py     # atualiza as capturas com os prints do último teste
```

Precisam dos pacotes Python `markdown` e `Pillow` (`python -m pip install markdown Pillow`).

O gerador recusa ficha com arquivo, módulo, captura ou documento que não existe, e apaga a página de um documento que
deixou de existir. O início lista também os módulos de `modules/` e `mods/` que ainda não têm ficha.

## Publicação no GitHub Pages

O GitHub mostra `.html` como código, então as páginas também são publicadas em
<https://lucasgiovannibr.github.io/kinetix-otc/>. O workflow `.github/workflows/pages.yml` roda a cada push no `main`
que mexe em `docs/catalogo/` (ou à mão, em Actions → Docs Pages → Run workflow) e só existe para o fork
`lucasgiovannibr/kinetix-otc`.

O workflow **não gera** as páginas: publica as que estão commitadas. Por isso o gerador continua sendo rodado aqui
antes do commit. Ele chama `tools/publicar_catalogo.py`, que copia `docs/catalogo/` (sem `dados/`) e troca os links
que saem do catálogo: arquivo do repositório (`modules/...`, `src/...`) vira link para o GitHub, e imagem de fora é
copiada para `_fora/`. Para ver o site como ficará publicado:

```powershell
python tools/publicar_catalogo.py _site
```

A pasta `_site/` é só de conferência e não é versionada. No repositório, o Pages precisa estar com a origem
**GitHub Actions** (Settings → Pages → Source).

## Capturas: sempre as do último teste

As capturas são do **nosso** cliente, nunca do oficial nem de print enviado. Cada uma diz de onde vem:

```json
{ "arquivo": "capturas/login/select-character.png",
  "legenda": "Conta Free com Show Outfits marcado.",
  "origem": { "suite": "charlist", "arquivo": "wtest_char1.png", "recorte": [586, 288, 1334, 722] },
  "data": "2026-12-13" }
```

- `origem.suite` e `origem.arquivo`: a suíte offline e o print que ela grava com `g_app.doScreenshot` na pasta de
  configuração do cliente (`%APPDATA%\otcr\otclient\otclient`).
- `origem.recorte`: retângulo da janela dentro do print (esquerda, cima, direita, baixo), com o cliente em 1920x1009.
  Nos prints da suíte `catalogo` ele é dispensado: a suíte grava o retângulo de cada janela em
  `wtest_cat_rects.json` e o script o lê dali.
- `data`: preenchida pelo script; aparece embaixo da captura na página.

Fluxo depois de mudar uma tela:

```powershell
powershell -File tools\run_lua_tests.ps1 -Suite charlist
python tools/capturas_catalogo.py
python tools/gen_catalogo.py
```

A suíte `catalogo` (`tests/lua/catalogo`) só existe para as capturas: abre, em português e com dados simulados, as
telas que não têm print em outra suíte. Para uma tela nova, acrescente um `shot('nome', abrir, fechar)` nela e, na
ficha, a captura com `"origem": { "suite": "catalogo", "arquivo": "wtest_cat_nome.png" }`.

Se a janela mudou de tamanho ou de lugar, ajuste o `recorte`. Tela sem print na suíte: acrescente um
`g_app.doScreenshot` no teste dela e a `origem` na ficha.

## Campos da ficha

| Campo | Obrigatório | Conteúdo |
|---|---|---|
| `id`, `nome`, `ordem` | sim | id igual ao nome do arquivo; nome como aparece na tela |
| `tipo` | sim | `janela`, `dialogo`, `componente` ou `painel` |
| `estado` | sim | `igual` (conferida, sem diferença conhecida), `diferenca` (exige a lista `diferencas`), `pendente` (não conferida com o oficial) |
| `testado` | sim | `em-jogo`, `offline`, `sintaxe` ou `nao` |
| `resumo`, `modulo`, `arquivos[]` | sim | `arquivos`: `caminho` (do repositório) e `papel` |
| `abre`, `medidas` | não | como abre e fecha; tamanho e colunas |
| `oficial` | não | `qml[]` (fontes do QML oficial) e `nota` |
| `capturas[]` | não | `arquivo`, `legenda`, `origem`, `data` (ver acima) |
| `controles[]` | não | `id`, `componente`, `texto`, `regra`; `"nosso": true` para o que não existe no oficial |
| `regras[]`, `estados[]` | não | `estados`: `nome` e `efeito` |
| `rede[]` | não | `tipo` (HTTP, Binário), `nome` (pedido ou opcode), `uso` |
| `pacotes[]` | não | bytes tirados do oficial, nos dois sentidos (ver abaixo) |
| `config[]` | não | `chave`, `onde` (arquivo), `guarda` |
| `diferencas[]`, `testes[]`, `docs[]` | não | `docs`: `caminho` do `.md` e `assunto` (a página aponta para o HTML dele) |

No `_area.json`: `nome`, `ordem`, `resumo`, `fluxo[]` e `sistema` (a pasta de `docs/funcionalidades/` a que a área
pertence; liga as telas ao cartão do sistema no início). Nos textos, `` `x` `` vira código e `**x**` vira negrito.

## Pacotes: bytes do oficial, nos dois sentidos

Todo layout tirado do cliente oficial entra na ficha da tela que o usa, no campo `pacotes`, na ordem do fio:

```json
{ "sentido": "servidor-cliente", "opcode": "0x16", "nome": "LOGINWAIT", "funcao": "0x140660180",
  "fonte": "pacotes 1540/servidor_para_cliente/login/0x16_LOGINWAIT.txt",
  "uso": "Personagem na fila.",
  "campos": [ { "tipo": "u8", "nome": "opcode `0x16`", "origem": "codigo" },
              { "tipo": "string", "nome": "mensagem", "origem": "provavel" },
              { "tipo": "u8", "nome": "segundos até tentar de novo", "origem": "provavel" } ],
  "nota": "Mesma função leitora do LOGINERROR.",
  "nosso": { "arquivo": "src/client/protocolgameparse.cpp", "funcao": "parseLoginWait" } }
```

- `sentido`: `servidor-cliente`, `cliente-servidor`, `cliente-web` ou `web-cliente`.
- `fonte` (obrigatória): arquivo dentro de `D:\OT SERVER\PARSE-CLIENT\dados-protocolo`. O gerador confere que existe.
- `campos[]`: `tipo` (`u8`, `u16`, `u32`, `u64`, `bool`, `string`, `double`, `bytes`), `nome` e `origem`:
  `codigo` (lido no `client.exe`), `provavel` (significado deduzido) ou `assumido` (`ASSUMED(15.40)`). A coluna de
  bytes sai do tipo; `bytes` no campo troca o valor.
- `corpo`: para pedido web, o JSON exato no lugar de `campos`.
- `nosso`: onde o nosso cliente lê ou grava o pacote.

Nunca preencher com dado de OT server: só com o que está nos pacotes 15.40 ou no `client.exe`.

## Regras

1. Mudou uma tela? Atualize a ficha e as capturas na mesma tarefa e rode o gerador.
2. Mudou um documento? Rode o gerador.
3. Suposição de pacote continua com `ASSUMED(15.40)`; texto que vem do servidor é marcado como tal, nunca como oficial.
4. Tela nova sem conferência com o oficial entra como `pendente`, não como `igual`.

## Áreas feitas

| Área | Fichas | Módulo |
|---|---|---|
| [Forja e Imbuement](telas/forja-imbuement.html) | 1 | `modules/game_imbuing` |
| [Roda e Proficiência](telas/roda.html) | 4 | `modules/game_wheel`, `modules/game_proficiency` |
| [Recompensas](telas/recompensas.html) | 4 | `modules/game_prey`, `game_taskboard`, `game_questlog`, `game_rewardwall` |
| [Login e conta](telas/login.html) | 17 | `modules/client_entergame` (e o aviso `0x15` em `modules/game_interface`) |
