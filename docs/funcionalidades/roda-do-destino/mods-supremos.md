---
tipo: referencia
status: vivo
area: roda
versao: "15.40"
---

# Mods supremos de gema 15.40: tabela oficial (extraída do client.exe)

Gerado em 2026-12-03 a partir de `PARSE-CLIENT/1540/bin/client.exe` (tabela estática `DAT_142749dc0`, montada em `FUN_140094840`;
ids válidos em `FUN_140e88650`). Só os mods do **tipo augment de magia** estão aqui (90 de 114 ids); os gerais (0 a 3: Dodge, Crítico, Life
Leech, Mana Leech) e os de Revelation Mastery (5, 21 a 23, 39 a 41, 56 a 58, 73 a 75, 91 a 93) não entram nesta tabela.
Ids de magia entre parênteses são os **oficiais**; o remapeamento para o Canary é o de `docs/projeto/auditoria-1540.md` (316→300, 301→302, 302→298, 303→299,
310→301, 318→303). O id oficial 317 (Druid) não está no remapeamento: **provável Forked Glacier (304), suposição**.

Tipos: dano/crítico/cura em %, valores dos graus **I, II, III, IV** (multiplicadores 1, 1,1, 1,2 e 1,5 sobre o grau I). Recarga é em segundos
e igual em todos os graus (o grau só aumenta a chance de Momentum). Os tipos "efeito 10" e "efeito 5" vêm sempre juntos (Divine Dazzle id 25,
Chivalrous Challenge id 97, Lightning id 105). Leitura adotada em 2026-12-08: pelo enum `Augment_t` do cliente, 10 é alcance e 5 é alvos extras
("Jumps to +%1 additional targets"); por grau, alcance [0,1,2,2] e alvos [1,1,1,2], com o limite oficial de alcance 10. No Canary os três mods
usam `setChainEffectsBonus` (`wheel_gems.cpp`), somados em `Player:getWheelSpellAdditionalTarget/Range` nas magias; o id 25 deixou de ser recarga.
`ASSUMED(15.40)`: a correspondência 10 = alcance não foi vista em jogo oficial.

| Id | Vocação | Magia | Efeito | Valores (graus I, II, III, IV) |
|---|---|---|---|---|
| 9 | Knight | ?261 | crítico extra % | 12, 13.2, 14.4, 18 |
| 10 | Knight | Fierce Berserk | dano base % | 5, 5.5, 6, 7.5 |
| 11 | Knight | Fierce Berserk | crítico extra % | 10, 11, 12, 15 |
| 12 | Knight | Berserk | dano base % | 5, 5.5, 6, 7.5 |
| 13 | Knight | Berserk | crítico extra % | 12, 13.2, 14.4, 18 |
| 14 | Knight | Front Sweep | dano base % | 7, 7.7, 8.4, 10.5 |
| 15 | Knight | Front Sweep | crítico extra % | 14, 15.4, 16.8, 21 |
| 16 | Knight | Groundshaker | dano base % | 8, 8.8, 9.6, 12 |
| 17 | Knight | Groundshaker | crítico extra % | 16, 17.6, 19.2, 24 |
| 18 | Knight | Annihilation | dano base % | 12, 13.2, 14.4, 18 |
| 19 | Knight | Annihilation | crítico extra % | 24, 26.4, 28.8, 36 |
| 20 | Knight | Fair Wound Cleansing | cura base % | 10, 11, 12, 15 |
| 24 | Paladin | Avatar of Light | recarga (s) | -900, -900, -900, -900 |
| 25 | Paladin | Divine Dazzle | efeito 10 | efeito 10: [0, 1.0, 2.0, 2.0]; efeito 5: [1.0, 1.0, 1.0, 2.0] |
| 26 | Paladin | Divine Grenade | dano base % | 6, 6.6, 7.2, 9 |
| 27 | Paladin | Divine Grenade | crítico extra % | 12, 13.2, 14.4, 18 |
| 28 | Paladin | Divine Caldera | dano base % | 5, 5.5, 6, 7.5 |
| 29 | Paladin | Divine Caldera | crítico extra % | 10, 11, 12, 15 |
| 30 | Paladin | Divine Missile | dano base % | 8, 8.8, 9.6, 12 |
| 31 | Paladin | Divine Missile | crítico extra % | 16, 17.6, 19.2, 24 |
| 32 | Paladin | Ethereal Spear | dano base % | 10, 11, 12, 15 |
| 33 | Paladin | Ethereal Spear | crítico extra % | 20, 22, 24, 30 |
| 34 | Paladin | Strong Ethereal Spear | dano base % | 8, 8.8, 9.6, 12 |
| 35 | Paladin | Strong Ethereal Spear | crítico extra % | 12, 13.2, 14.4, 18 |
| 36 | Paladin | Divine Empowerment | recarga (s) | -6, -6, -6, -6 |
| 37 | Paladin | Divine Grenade | recarga (s) | -2, -2, -2, -2 |
| 38 | Paladin | Salvation | cura base % | 6, 6.6, 7.2, 9 |
| 42 | Sorcerer | Avatar of Storm | recarga (s) | -900, -900, -900, -900 |
| 43 | Sorcerer | Energy Wave | recarga (s) | -1, -1, -1, -1 |
| 44 | Sorcerer | Great Death Beam | dano base % | 6, 6.6, 7.2, 9 |
| 45 | Sorcerer | Great Death Beam | crítico extra % | 12, 13.2, 14.4, 18 |
| 46 | Sorcerer | ?24 | dano base % | 6, 6.6, 7.2, 9 |
| 47 | Sorcerer | ?24 | crítico extra % | 12, 13.2, 14.4, 18 |
| 48 | Sorcerer | Energy Wave | dano base % | 5, 5.5, 6, 7.5 |
| 49 | Sorcerer | Energy Wave | crítico extra % | 12, 13.2, 14.4, 18 |
| 50 | Sorcerer | Great Fire Wave | dano base % | 5, 5.5, 6, 7.5 |
| 51 | Sorcerer | Great Fire Wave | crítico extra % | 10, 11, 12, 15 |
| 52 | Sorcerer | Rage of the Skies | dano base % | 8, 8.8, 9.6, 12 |
| 53 | Sorcerer | Rage of the Skies | crítico extra % | 12, 13.2, 14.4, 18 |
| 54 | Sorcerer | Great Energy Beam | dano base % | 6, 6.6, 7.2, 9 |
| 55 | Sorcerer | Great Energy Beam | crítico extra % | 12, 13.2, 14.4, 18 |
| 59 | Druid | Avatar of Nature | recarga (s) | -900, -900, -900, -900 |
| 60 | Druid | ?242 | recarga (s) | -10, -10, -10, -10 |
| 61 | Druid | Ice Burst | dano base % | 7, 7.7, 8.4, 10.5 |
| 62 | Druid | Ice Burst | crítico extra % | 14, 15.4, 16.8, 21 |
| 63 | Druid | Terra Burst | dano base % | 7, 7.7, 8.4, 10.5 |
| 64 | Druid | Terra Burst | crítico extra % | 14, 15.4, 16.8, 21 |
| 65 | Druid | Eternal Winter | dano base % | 8, 8.8, 9.6, 12 |
| 66 | Druid | Eternal Winter | crítico extra % | 12, 13.2, 14.4, 18 |
| 67 | Druid | Terra Wave | dano base % | 5, 5.5, 6, 7.5 |
| 68 | Druid | Terra Wave | crítico extra % | 12, 13.2, 14.4, 18 |
| 69 | Druid | Strong Ice Wave | dano base % | 8, 8.8, 9.6, 12 |
| 70 | Druid | Strong Ice Wave | crítico extra % | 15, 16.5, 18, 22.5 |
| 71 | Druid | Heal Friend | cura base % | 5, 5.5, 6, 7.5 |
| 72 | Druid | Mass Healing | cura base % | 5, 5.5, 6, 7.5 |
| 76 | Monk | Avatar of Balance | recarga (s) | -900, -900, -900, -900 |
| 77 | Monk | Spirit Mend | cura base % | 6, 6.6, 7.2, 9 |
| 78 | Monk | Spiritual Outburst | dano base % | 5, 5.5, 6, 7.5 |
| 79 | Monk | Spiritual Outburst | crítico extra % | 10, 11, 12, 15 |
| 80 | Monk | Forceful Uppercut | dano base % | 10, 11, 12, 15 |
| 81 | Monk | Forceful Uppercut | crítico extra % | 20, 22, 24, 30 |
| 82 | Monk | Flurry of Blows | dano base % | 7, 7.7, 8.4, 10.5 |
| 83 | Monk | Flurry of Blows | crítico extra % | 14, 15.4, 16.8, 21 |
| 84 | Monk | Greater Flurry of Blows | dano base % | 5, 5.5, 6, 7.5 |
| 85 | Monk | Greater Flurry of Blows | crítico extra % | 10, 11, 12, 15 |
| 86 | Monk | Sweeping Takedown | dano base % | 5, 5.5, 6, 7.5 |
| 87 | Monk | Sweeping Takedown | crítico extra % | 10, 11, 12, 15 |
| 88 | Monk | Focus Serenity | recarga (s) | -150, -150, -150, -150 |
| 89 | Monk | Focus Harmony | recarga (s) | -30, -30, -30, -30 |
| 90 | Monk | Mass Spirit Mend | cura base % | 5, 5.5, 6, 7.5 |
| 94 | Knight | Shield Slam (id oficial 316) | dano base % | 10, 11, 12, 15 |
| 95 | Knight | Shield Slam (id oficial 316) | crítico extra % | 15, 16.5, 18, 22.5 |
| 96 | Knight | Intense Wound Cleansing | cura base % | 20, 22, 24, 30 |
| 97 | Knight | Chivalrous Challenge | efeito 10 | efeito 10: [0, 1.0, 2.0, 2.0]; efeito 5: [1.0, 1.0, 1.0, 2.0] |
| 98 | Paladin | Ethereal Barrage (id oficial 302) | dano base % | 8, 8.8, 9.6, 12 |
| 99 | Paladin | Ethereal Barrage (id oficial 302) | crítico extra % | 15, 16.5, 18, 22.5 |
| 100 | Paladin | Divine Barrage (id oficial 303) | dano base % | 5, 5.5, 6, 7.5 |
| 101 | Paladin | Divine Barrage (id oficial 303) | crítico extra % | 10, 11, 12, 15 |
| 102 | Sorcerer | Death Echo (id oficial 310) | dano base % | 5, 5.5, 6, 7.5 |
| 103 | Sorcerer | Death Echo (id oficial 310) | crítico extra % | 10, 11, 12, 15 |
| 104 | Sorcerer | Lightning | dano base % | 10, 11, 12, 15 |
| 105 | Sorcerer | Lightning | efeito 10 | efeito 10: [0, 1.0, 2.0, 2.0]; efeito 5: [1.0, 1.0, 1.0, 2.0] |
| 106 | Druid | ?317 | dano base % | 6, 6.6, 7.2, 9 |
| 107 | Druid | ?317 | crítico extra % | 12, 13.2, 14.4, 18 |
| 108 | Druid | Forked Thorns (id oficial 318) | dano base % | 6, 6.6, 7.2, 9 |
| 109 | Druid | Forked Thorns (id oficial 318) | crítico extra % | 12, 13.2, 14.4, 18 |
| 110 | Monk | Chained Penance | dano base % | 5, 5.5, 6, 7.5 |
| 111 | Monk | Chained Penance | crítico extra % | 12, 13.2, 14.4, 18 |
| 112 | Monk | Thousand Fist Blows (id oficial 301) | dano base % | 5, 5.5, 6, 7.5 |
| 113 | Monk | Thousand Fist Blows (id oficial 301) | crítico extra % | 12, 13.2, 14.4, 18 |

## Os 20 mods novos (ids 94 a 113)

Quatro por vocação, na ordem Knight, Paladin, Sorcerer, Druid, Monk (ordem **confirmada** pelas magias de cada bloco):
Knight: Shield Slam dano e crítico, Intense Wound Cleansing cura, Chivalrous Challenge efeitos 10 e 5.
Paladin: Ethereal Barrage dano e crítico, Divine Barrage dano e crítico.
Sorcerer: Death Echo dano e crítico, Lightning dano, Lightning efeitos 10 e 5.
Druid: Forked Glacier (suposto, id oficial 317) dano e crítico, Forked Thorns dano e crítico.
Monk: Chained Penance dano e crítico, Thousand Fist Blows dano e crítico.

## Valores que o Canary e o cliente têm diferentes do oficial (15.40 rebalanceou)

| Id | Mod | Cliente/Canary atual (grau I) | Oficial 15.40 (grau I) |
|---|---|---|---|
| 11 | Fierce Berserk, crítico | 8 | 10 |
| 14 | Front Sweep, dano | 8 | 7 |
| 15 | Front Sweep, crítico | 12 | 14 |
| 16 | Groundshaker, dano | 6,5 | 8 |
| 17 | Groundshaker, crítico | 12 | 16 |
| 19 | Annihilation, crítico | 15 | 24 |
| 29 | Divine Caldera, crítico | 8 | 10 |
| 31 | Divine Missile, crítico | 12 | 16 |
| 33 | Ethereal Spear, crítico | 15 | 20 |
| 44 | Great Death Beam, dano | 10 | 6 |
| 45 | Great Death Beam, crítico | 15 | 12 |
| 46 | Hell's Core, dano | 8 | 6 |
| 51 | Great Fire Wave, crítico | 8 | 10 |
| 54 | Great Energy Beam, dano | 10 | 6 |
| 55 | Great Energy Beam, crítico | 15 | 12 |
| 62 | Ice Burst, crítico | 12 | 14 |
| 64 | Terra Burst, crítico | 12 | 14 |
| 79 | Spiritual Outburst, crítico | 8 | 10 |
| 81 | Forceful Uppercut, crítico | 8 | 20 |
| 82 | Flurry of Blows, dano | 6,5 | 7 |
| 83 | Flurry of Blows, crítico | 8 | 14 |
| 85 | Greater Flurry of Blows, crítico | 8 | 10 |
| 87 | Sweeping Takedown, crítico | 8 | 10 |

Os 23 valores foram corrigidos no cliente e no Canary em 2026-12-03 (o Canary já tinha os mesmos valores do cliente). Ids 61/62 são Ice Burst e 63/64 Terra Burst (conferido pelos ids de magia 262/263).
A fonte oficial (o executável 15.40) é mais confiável que o planner antigo de onde saíram os valores atuais.
