# Como manter a documentação

**A documentação é lida em páginas HTML**: abra `docs/catalogo/index.html`. As páginas são geradas por
`python tools/gen_catalogo.py` a partir das fichas de tela (JSON) e dos `.md` desta pasta, que ficam só como texto-fonte.
Depois de mudar qualquer documento ou ficha, rode o gerador. Detalhes: [catalogo/README.md](catalogo/README.md).

## Onde cada coisa vai

| Pergunta | Pasta |
|---|---|
| Descreve como o cliente **é** (código, protocolo, módulos)? | `referencia/` |
| Ensina **como trabalhar** (build, receita, padrão de tela)? | `praticas/` |
| É sobre **um sistema do jogo** (Store, Roda, Task Board...)? | `funcionalidades/<sistema>/` |
| É sobre o **estado do projeto** (pendências, ambiente, auditoria)? | `projeto/` |
| É a ficha de **uma tela** (controles, regras, estado)? | `catalogo/dados/<area>/` (JSON; o HTML é gerado) |
| É regra ou checklist para agente? | `skills/` (e `python tools/sync_skills.py`) |

Nomes de arquivo: minúsculas, sem número de ordem, sem data (a data fica dentro do texto). O significado vem da pasta e do papel
do arquivo: `mapa`, `sistema`, `analise`, `plano`, `implementacao`, `roteiro-teste`.

## Cabeçalho obrigatório

```yaml
---
tipo: referencia | pratica | funcionalidade | analise | roteiro-teste | projeto
status: vivo | em-andamento | ponto-no-tempo
area: nome-curto-do-sistema
versao: "15.40"
---
```

| status | Significa | O que fazer |
|---|---|---|
| `vivo` | Deve refletir o código de hoje | Atualizar na mesma tarefa que muda o código |
| `em-andamento` | Plano ou análise com etapas abertas | Marcar etapa feita; ao terminar, passar para `vivo` ou `ponto-no-tempo` |
| `ponto-no-tempo` | Foto de uma data (auditoria, levantamento) | **Não editar**; no topo, apontar o documento `vivo` que o substituiu |

A data da última alteração não fica no cabeçalho (apodrece): `python tools/check_docs.py` lê do Git.

## Regras

1. Mudou código descrito num documento? Atualize o documento **na mesma tarefa**.
2. Cada fato mora em **um** lugar. Em outros, aponte com link; não copie.
3. Toda afirmação que depende de pacote, imagem ou regra de jogo diz a fonte e a versão (ver `skills/otclient-verificacoes-obrigatorias.md`).
4. Diga como foi testado: em jogo, offline com pacotes simulados, ou só sintaxe.
5. Documento novo entra no índice de `README.md` (o verificador reclama de órfão).
6. Notas de implementação de uma funcionalidade vão em `funcionalidades/<sistema>/implementacao.md`, não em `projeto/`.
7. Ao concluir um plano, deixe o arquivo como `vivo` (resumo do que ficou) e mova o histórico de etapas para o fim.

## Verificação

```powershell
python tools/check_docs.py            # links quebrados, cabeçalho, órfãos, status
python tools/check_docs.py --idade    # lista docs 'vivo' sem alteração há mais de 30 dias
python tools/sync_skills.py --check   # skills em sincronia com .claude/skills
python tools/gen_catalogo.py --check  # fichas de tela, arquivos citados e páginas HTML em dia (docs/catalogo/README.md)
```

## Modelos

Copie de `_modelos/` ao criar um documento novo.
