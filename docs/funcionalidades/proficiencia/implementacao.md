---
tipo: funcionalidade
status: vivo
area: proficiencia
versao: "15.40"
---

# Proficiência e itens Moonsilver: notas de implementação (Canary)

Seções movidas de `docs/projeto/ambiente-local.md` em 2026-12-06 (texto original, cada seção com a data em que foi escrita).

## Augments de proficiência sem arma (2026-12-05)

`WeaponProficiency::getActiveAugments` (`src/creatures/players/components/weapon_proficiency.cpp`) registrava "Invalid weapon ID: 0" no console sempre que a página de estatísticas da Cyclopedia era aberta por um personagem sem arma (visto em jogo com o GOD). Sem arma é estado normal: a função agora devolve a lista vazia sem registrar erro; o pacote não muda. As outras funções do arquivo com a mesma mensagem não foram tocadas. Original em `D:\OT SERVER\backup\proficiency-augments-sem-arma-2026-12-05\`. **Compilado e instalado em 2026-12-05** (`D:\canary-build-compilar.cmd`; `canary.exe` e `.pdb` anteriores em `backup-exe/2026-12-05-augments-sem-arma/` na pasta do servidor; protocolo 15.40 nos dois). Falta subir o servidor e conferir no log que o erro não aparece mais.

## Proficiências 1540 no Canary (2026-12-02)

`data/items/proficiencies.json` do Canary agora é o arquivo oficial da 1540 (444 proficiências, 24 novas: armas Moonsilver 474-496 e Rat Claws 499; a Amber 2H Fist mudou). Ajustes feitos no nosso arquivo: os 22 perks do tipo 32 receberam `Value: 0` (o `registerPerks` lê `Value` sempre) e os ids de magia das proficiências novas foram trocados pelos dos nossos scripts (os do oficial são outros: 316 Shield Slam, 301 Thousand Fist Blows, 302/303 os Barrages, 310 Death Echo, 318 Forked). Os tipos 32 (`ElementId, MissileId, Multiplier, Probability`) e 33 (`Value`) são novos e o Canary não os aplica. Sem itens Moonsilver/Rat Claws no `items.xml` as proficiências novas não valem para ninguém. Original da 1525 em `canary-main/backup-exe/2026-12-02-proficiencies/`.

## Itens Moonsilver no Canary (2026-12-02)

36 entradas novas no fim de `data/items/items.xml` (ids de `appearances.dat` 1540; números da TibiaWiki): armas Moonsilver e Stellar (53207-53228), elmos (53229-53233, nível 800), botas e calças Corrupted Moonsilver (55131, 55132, 55228-55230, nível 700), Rat Claws (55433), Snowball with Ice Shards (53855), Ice Shard (54128) e Moonsilver Crystals (54267). O `proficiencyId` de cada arma vem do `appearances.dat`, então as proficiências do `proficiencies.json` 1540 passam a valer nelas (menos os perks 32 e 33, ainda sem ação no C++). Para testar: reiniciar o Canary e `/i moonsilver axe`. O backup do `items.xml` original está em `canary-main/backup-exe/2026-12-02-proficiencies/`.

## Craft do Stellar Moonsilver (2026-12-02)

NPC `Wayland Smythers` (`data-otservbr-global/npc/wayland_smythers.lua`, spawn no templo de Thais em `otservbr-npc.xml`): "craft" + nome da arma (epee, claymore, axe, chopper, crusher, mace, channeler, sceptre, katar, bow, crossbow) + "yes"; troca 1 `auric moon sigil` (id 54480) e 3 armas do mesmo tipo (Soul, Sanguine e Moonsilver) pela Stellar. O tier das armas não é conferido. O sigil cai do Phosphorus (Final) no jogo; aqui só por `/i auric moon sigil`. A Make Believe Quest não existe (mapa novo). Testar: reiniciar o Canary, `/i` dos itens e falar com o NPC.

