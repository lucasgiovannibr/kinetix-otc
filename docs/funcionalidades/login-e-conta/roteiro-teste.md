---
tipo: roteiro-teste
status: vivo
area: login
versao: "15.40"
---

# Login, conta e personagens: roteiro de teste em jogo

Criado em 2026-12-07. Até aqui as janelas Select Character, Create a new Character e Start Your Journey foram
testadas só offline, com conta, personagens e serviço de criação simulados (suíte `tests/lua/charlist`, 29 de 29, em
inglês e português):

```powershell
powershell -File tools\run_lua_tests.ps1 -Suite charlist
```

Este roteiro cobre o que só o site e o servidor reais provam. Pedidos, textos e diferenças:
[analise.md](analise.md); formato dos pedidos: `docs/referencia/protocolo-rede.md` (seção Serviço de criação de conta).

Pré-requisitos:

- Site rodando (`php artisan serve` em `D:\OT SERVER\WEBSITE`, porta 8000), com a rota `/api/accountcreation`, e
  `Services.createAccount` no `init.lua` (já ligados em 2026-12-07). Antes de jogar, conferir o serviço com
  `powershell -File tools\run_lua_tests.ps1 -Suite accountservice` (só leitura, não cria nada).
- Para o caso 18, desligar com `OT_ACCOUNT_CREATION=false` no `.env` do site.
- Conta com pelo menos 3 personagens, um deles oculto, e o login HTTP do site.

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Entrar com a conta | Janela "Select Character" 745x430, botões Create Character e Manage Account no topo | |
| 2 | Conferir colunas | Character, Status, Level, Vocation, World; mundo com o tipo de PvP embaixo | |
| 3 | Passar o mouse num personagem e clicar no alfinete | Personagem vai para o topo; o alfinete fica visível | |
| 4 | Desmarcar "Show Hidden Characters" | Somem os ocultos; marcar de novo volta | |
| 5 | Desmarcar "Show Outfits" | Linhas baixas, sem outfit | |
| 6 | Digitar as primeiras letras de um nome com a lista em foco | Seleção pula para o personagem | |
| 7 | Conta Free | "Free Account" e os três benefícios Premium; "... and many more!" abre a Store/site | |
| 8 | Manage Account | Abre o site de gerenciamento de conta (ou avisa que não está configurado) | |
| 9 | Create Character | Janela "Create a new Character" com mundos do serviço, recomendado primeiro com "(Recommended)" | |
| 10 | Digitar "joao" | X vermelho com o motivo num balão embaixo do campo (primeira letra maiúscula) | |
| 11 | Digitar um nome já usado | X vermelho com a mensagem do site no balão | |
| 12 | Suggest Name | Nome sugerido entra e fica com ✓ | |
| 13 | Filtrar por região sem o mundo escolhido | "Please select a game world." e Create Character desativado | |
| 14 | Criar o personagem | Janela fecha, a lista volta com o novo personagem selecionado | |
| 15 | Entrar com o novo personagem | Entra no mundo escolhido, sexo certo | |
| 16 | No login, Create New Account | "Start Your Journey" com o mundo recomendado e sem o aviso do reCAPTCHA | |
| 17 | Preencher com Caps Lock ligado; senhas diferentes; e-mail sem "@" | "Capslock is active!", "The two passwords do not match!", e-mail com X | |
| 18 | Desligar o serviço (URL vazia ou site fora) e clicar Create New Account | "Sorry": "This Service is currently not available. Please try again later or use the website." | |
| 19 | Change World, escolher outro, Ok | Linha "Recommended World" mostra o mundo e a região escolhidos; Back mantém o anterior | |
| 20 | Start Playing | Conta criada; o cliente entra com o e-mail e a senha e mostra a lista com o personagem | |
| 21 | No site, Minha conta: "Ocultar" num personagem e "Tornar principal" em outro; entrar de novo no cliente | O oculto só aparece com "Show Hidden Characters"; o principal tem a marca de Main Character | |
| 22 | Pegar a recompensa diária, sair (para o Canary salvar) e entrar de novo | Ícone de recompensa pega no personagem; os outros com recompensa disponível | |
| 23 | Conferir a coluna World | Tipo de PvP igual ao `worldType` do `config.lua` (hoje `pvp` = Retro Open PvP) | |
| 24 | Abrir o cliente (janela de login) | Título "Journey Onwards", "Email:", "Remember Email" com o `?` de aviso; em português "Continuar a Jornada", "E-mail:", "Lembrar e-mail" | |
| 25 | Clicar "Forgot password and/or email" | Abre a página de recuperar conta do site (`/recover`) | |
| 26 | No login e no Start Your Journey, clicar nos campos com o mouse e andar com Tab e Shift+Tab | O cursor anda só entre os campos; cada balão some quando o campo perde o foco | |
| 27 | Start Your Journey: clicar num dos olhos da senha | As duas senhas aparecem ou somem juntas | |
| 28 | Select Character: setas para cima e para baixo, clicar nos cabeçalhos, fixar um personagem | A escolha anda, a ordem muda e vira no segundo clique, o fixado vai para o topo | |
| 29 | Marcar e desmarcar Show Outfits com personagens que têm outfit | A coluna do outfit entra e sai; o personagem escolhido continua escolhido | |
