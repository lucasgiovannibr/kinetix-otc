# Como manter a documentação

## Onde cada coisa vai

| Pergunta | Pasta |
|---|---|
| Descreve como o cliente **é** (código, protocolo, módulos)? | `referencia/` |
| Ensina **como trabalhar** (build, receita, padrão de tela)? | `praticas/` |
| É sobre **um sistema do jogo** (Store, Roda, Task Board...)? | `funcionalidades/<sistema>/` |
| É sobre o **estado do projeto** (pendências, ambiente, auditoria)? | `projeto/` |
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
```

## Modelos

Copie de `_modelos/` ao criar um documento novo.
