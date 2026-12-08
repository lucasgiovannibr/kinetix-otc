---
tipo: roteiro-teste
status: vivo
area: combate-pvp
versao: "15.40"
---

# Combate e PvP: roteiro de teste em jogo (B1 caveiras e B6 tipos de mundo)

Planos: [caveiras.md](caveiras.md) seção 7 e [tipos-de-mundo.md](tipos-de-mundo.md) seção 6. Já feitas as correções
rápidas de [caveiras.md](caveiras.md) 7.1 (casos 4 a 8 já se aplicam com o Canary do fork); o resto do plano ainda não
foi implementado e este roteiro confere cada etapa quando ela for feita.

**Pré-requisitos**
- Canary local 15.40 (entrar com 1540), compilado do fork; servidor fechado ao trocar `worldType` no `config.lua`.
- Dois personagens (A e B) acima do `protectionLevel` (7 no config local), em contas diferentes, conectados ao mesmo tempo;
  um terceiro (C) para os testes de party e de vários atacantes.
- Para acelerar: `redSkullDuration`/`blackSkullDuration` não precisam ser reduzidos; os limites 3/5/10 podem ser
  baixados só durante o teste, anotando e voltando depois.

## 1. Comum (rodar em cada tipo com caveiras: Open e Retro Open)

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | A ataca B (sem marca) | Open: A fica com caveira branca para todos. Retro Open: só PZ e logout block, sem branca | |
| 2 | A paralisa B (Retro Open) | A fica com branca | |
| 3 | B revida A (que está de branca) | B não ganha marca; A vê B de amarela (no Retro, `ASSUMED(15.40)`) | |
| 3a | Retro Open: A (sem marca) ataca B (sem marca); B revida | B **não** vê A de amarela e A não vê B de amarela; A e B ficam com PZ block | |
| 3b | Retro Open: B foi morto por A; B ataca A | A vê B de amarela; B vê A de laranja (`ASSUMED(15.40)`) | |
| 3c | Retro Open: A, sem lutar, cria um fire field (ou magic wall) fora da PZ | A fica com PZ block e logout block; no Open, só logout block | |
| 4 | A mata B | Mensagem "Warning! The murder of B was not justified."; widget 0xB7: barra de 24 h sobe; B vê A de laranja por 7 dias | |
| 5 | Passar o mouse nas barras do widget | Textos oficiais ("UPs gained in 24h. %1 full kill left.") e cor pela regra verde/amarela/vermelha | |
| 6 | A chega ao limite de 24 h | A fica de vermelha; widget mostra os dias ("30 days") e a barra de preta | |
| 7 | A de vermelha mata mais até o dobro do limite | A fica de preta (45 dias); não consegue atacar não marcado nem usar magia de área sem alvo | |
| 8 | A de preta mata mais um | Tempo volta a 45 dias | |
| 8a | Open: A está de punho vermelho e ganha a preta | O botão volta para mão amarela na hora; ao relogar continua mão amarela | |
| 8b | A de preta, com alvo marcado, joga uma runa de área sobre o alvo e um jogador sem marca | O alvo leva dano; o sem marca não leva | |
| 8c | A de preta morre | Renasce no templo com 40 HP e 0 mana e perde todos os itens | |
| 9 | A, B e C em party (Retro Open) | Veem-se de verde; matar verde não é unjustified. No Open não aparece verde | |
| 10 | B mata A de laranja (vingança) | Kill justificado; laranja some | |

## 2. Por tipo de mundo

| # | `worldType` | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|---|
| 11 | `open-pvp` | Entrar no jogo | Botões do Expert Mode (pombo, mão, punho) visíveis; opção "Show PvP Frames" ativa | |
| 12 | `open-pvp` | Trocar para punho vermelho e relogar | Servidor guarda o modo e devolve em 0xA7 | |
| 13 | `open-pvp` | A, B e C atacam D até a morte | Até 5 com dano: cada um recebe um kill inteiro. Com 6 ou mais, a soma vale 5 kills e cada barra sobe menos que um kill | |
| 13a | `open-pvp` | A mata D; B só paralisa D antes | B recebe kill assistido: barra sobe metade de um kill (`ASSUMED(15.40)`) | |
| 13b | `open-pvp` | A mata D; C só cura A durante a luta | C recebe um quarto de kill, mesmo sem caveira | |
| 13c | `open-pvp` | D cercado nos 8 quadrados (B em pé num, magic wall de C noutro) e A mata D | B e C recebem metade de um kill cada; com um quadrado livre ninguém recebe | |
| 13d | `open-pvp` | Repetir 13a com A, B e D em guildas em guerra | Kill de guerra: nada para ninguém | |
| 13e | `open-pvp` | A e B em party; B ataca D (sem caveira). A, com Secure Mode desligado, usa "Join aggression of B" no menu de B | A entra na situação de B contra D: A recebe PZ lock e caveira branca, D vê a moldura de agressão de A (pacote 0x8E com o id de B) | |
| 13f | `open-pvp` | Repetir 13e com Secure Mode ligado e A em pombo | Recusado: "Turn secure mode off if you really want to attack unmarked players." (`ASSUMED(15.40)`); A sem PZ | |
| 13g | `open-pvp` | Repetir 13e com D atacando B primeiro (D com caveira branca) e Secure Mode ligado | Aceito: atacar D é justificado | |
| 13h | `open-pvp` | Menu de um jogador fora da party e da guild; menu de B em outro tipo de mundo | A opção "Join aggression of ..." não aparece | |
| 13i | `open-pvp` | A ataca B; C (fora da situação) olha | A vê moldura amarela em si e em B; B vê amarela em si e em A; C vê marrom em A e B | |
| 13j | `open-pvp` | A e C em party; B ataca A; D olha de fora | C vê laranja em B; D vê marrom em A e B | |
| 13k | `open-pvp` | Repetir 13i com A tendo um summon | O summon de A tem a mesma moldura de A para cada um que olha | |
| 13l | `open-pvp` | Com moldura visível, passar o mouse sobre A na battle list e tirar; depois desmarcar "Show PvP Frames" em Options > Game Window | A moldura volta depois do hover; com a opção desligada, nenhuma moldura aparece, e religando elas voltam | |
| 13m | qualquer | Olhar o emblema de guild (verde, vermelho, azul, membro) e o ícone de summon próprio e de outro | Iguais aos do cliente oficial (`images/creatures/hud/flags/guild.png`, `summon.png`) | |
| 13n | qualquer | A convida B; B entra; A passa a liderança; B revoga convite de C | Menu com "Invite B to party", "Join A's party", "Pass leadership to B", "Revoke C's party invitation" | |
| 13o | qualquer | Party de 4 knights com Shared XP ativo mata criatura de 1000 XP base (sem stamina extra) | Cada um recebe ceil(1000 × 1,20 / 4) = 300 | |
| 13p | qualquer | Party knight + druid (2 vocações) e depois knight + druid + paladin (3) | Bônus de 35% e de 70% | |
| 13q | qualquer | Mesma party mata criatura com menos de 20 XP base | Divisão sem bônus | |
| 13r | qualquer | Tentar sair da party e ligar Shared XP com battle sign | Recusado nos dois casos | |
| 13s | qualquer | Entrar na água de nado (chão 629 a 634 ou 4809 a 4814) envenenado, invisível (utana vid) e com stealth ring | Sai o veneno e a invisibilidade; aparece a roupa de nado | |
| 13t | qualquer | Na água: utana vid, utevo res ina, chameleon rune e pedir trade a alguém | Todos recusados com "Sorry, not possible." e efeito de poff nas magias | |
| 13u | qualquer | Em PZ, andar sobre outro jogador; tentar empurrar um jogador para fora da PZ; entrar em PZ com PZ block | Anda por cima; empurrão recusado; entrada recusada | |
| 13v | qualquer | Monk com Mantra (ver na Cyclopedia) leva dano de fogo, holy, death e life drain de criatura, e mana drain | Cada golpe reduz o valor do Mantra; dano físico e dano por condição (queimadura) não reduzem | |
| 13w | qualquer | Monk lança Swift Jab com arma de punho Energy, depois sem arma | Com arma: dano Energy; sem arma: dano Physical, cerca de metade; ataque normal sem arma não muda | |
| 13x | qualquer | Olhar a arma com Strike basic, intricate e powerful (look e janela de imbuement) | "crit hit damage by 5% / 15% / 40% and crit hit chance by 5%" | |
| 13y | qualquer | Com Powerful Vampirism (25%), acertar golpe de 101 numa criatura | Cura 26 (25,25 arredondado para cima) | |
| 13z | qualquer | Matar criatura com 10 de vida com golpe de 200 e Vampirism 25%; repetir com Prey de dano ativo nela | Cura 50 (o excesso conta); com Prey, o leech não sobe com o bônus | |
| 13za | qualquer | Paladino com perícia baixa (ex.: 20) atira flechas comuns num boneco a 1, 2, 4 e 6 sqm (100 tiros cada) | Acertos perto de 25%, 64%, 31% e 20% (fórmula de 2 mãos); antes dava ~91% em qualquer distância | |
| 13zb | qualquer | Repetir com spear e com sniper arrow | Spear: 21%, 56%, 28%, 19%; sniper: 28%, 69%, 32%, 20% | |
| 13zc | qualquer | Atacar uma criatura e clicar em Logout logo depois; esperar 60 s parado e tentar de novo | Primeiro: "You may not logout during or immediately after a fight!" e ícone de espadas; depois de 60 s sai | |
| 13zd | qualquer | Bater numa criatura e entrar no templo (PZ) logo em seguida; sair da PZ | O ícone de logout block some ao entrar e não volta ao sair | |
| 13ze | `open-pvp` ou `retro-open-pvp` | A ataca B (sem caveira) | A fica só com o ícone de PZ block (espadas vermelhas, sem as comuns); não entra em PZ nem sai do jogo por 60 s | |
| 13zf | `open-pvp` ou `retro-open-pvp` | B revida A (que atacou primeiro); A e B em party atacam juntos uma criatura | B tem logout block, mas entra em PZ; party não dá PZ block | |
| 13zg | `open-pvp` ou `retro-open-pvp` | A mata B que tem caveira branca (kill justificada) | A fica 15 min sem sair nem entrar em PZ; atacar algo no último minuto estende | |
| 13zh | `open-pvp` | Com Expert Mode, A recebe PZ block por uma situação de PvP do Expert Mode, sem ter atacado nem sido atacado | A não consegue sair do jogo enquanto o ícone de PZ block estiver ativo | |
| 13zi | qualquer | Knight lança Swift Foot (utito tempo) e ataca e lança magias com ele ativo | Ataques e magias funcionam; o dano causado cai 30% enquanto dura | |
| 13zj | qualquer | Sorcerer lança Lightning (exori amp vis) num alvo a 7 sqm com 3 monstros próximos | Acerta o alvo e salta para mais 2 a até 3 sqm, com a cruz de raio roxa (efeito 303) em cada alvo; dano maior que antes (poder 110) | |
| 13zk | qualquer | Knight lança Chivalrous Challenge com 6 monstros a até 7 sqm | Desafia até 4 monstros (salto 7) | |
| 13zl | qualquer | Sorcerer/Druid lança Strong e Ultimate Strike num alvo a 7 sqm | A magia sai (alcance 7, antes 3) | |
| 13zm | qualquer | Personagem com mod supremo 97 ou 105 (grau II) lança a magia | 1 alvo e 1 de alcance extra no salto; grau IV: 2 e 2 | |
| 13zn | qualquer | Monk lança Mystic Repulse; Druid usa runa Explosion | Dano maior (poder 85); Explosion atinge 3x3 (9 sqm) | |
| 13zo | `open-pvp` | Personagem sem todas as bênçãos morre | Janela de morte com os textos oficiais e o parágrafo da Death Redemption no fim; botões Store, Ok e Cancel; sem reconexão automática | |
| 13zp | `open-pvp` | Clica em Store na janela de morte, compra Death Redemption (260) | Entra no jogo, a Store abre em Blessings; depois da compra volta parte da XP e das skills, sem rates | |
| 13zq | `open-pvp` | Tenta comprar de novo, ou depois de 24 h, ou morre com as 7 bênçãos | Oferta desativada com motivo; janela de morte com o parágrafo geral da Store ("Click on Store to resume your journeys...") | |
| 13zr | `retro-hardcore` | Personagem sem bênçãos morre | Sem texto nem botão de Death Redemption; oferta desativada | |
| 14 | `retro-open-pvp` | Entrar no jogo | Sem botões do Expert Mode; bênçãos sem Twist of Fate | |
| 15 | `retro-open-pvp` | A (mais dano) e B (golpe final) e C (cura) matam D | A e B ganham 1 kill inteiro e PZ 15 min; C não ganha nada; quem só causou dano tem PZ 1 min | |
| 16 | `hardcore-pvp` | A mata B | Sem caveiras e sem widget subindo; atravessar jogador só em PZ | |
| 17 | `retro-hardcore-pvp` | A mata B de nível maior | A ganha XP pela fórmula de [tipos-de-mundo.md](tipos-de-mundo.md) 2.6; repetir 5 vezes reduz 10% a cada vez | |
| 18 | `optional-pvp` | A tenta atacar B | Não ataca; magic wall segura; campos não ferem jogador | |
| 19 | cada um | Lista de personagens no login | O mundo aparece com o tipo certo (`pvptype` 0 a 4 vindo do site) | |
