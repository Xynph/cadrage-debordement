# Diriger sans intervenir, et le premier match de la carrière (29 décembre 2026)

Audit du 28/12, match P3 (« je dirige » sans rien toucher ferait 8 points de moins que le staff) et P4 (premier match :
déroute plus d'une fois sur deux). Remesuré sur `47e0070f8`, donc après #2111 (préparation « défense » au départ).

**Résultat : aucun des deux défauts n'existe aujourd'hui ; le moteur n'est pas modifié.**

## Méthode

Huit carrières Monde neuves (clubs 9, 20, 29 ×2, 44, 102 ×2, 110 ; six clubs, quatre championnats), 1re et 3e journées. Même feuille, même
coup d'envoi, mêmes graines : seul change qui mène le match. « Ordinateur » = la même affiche jouée entre deux clubs de
l'ordinateur. Outil : `scripts/mesure-direct-passif.cjs`. Erreurs : un écart type de la moyenne ; elles portent sur les
rejeux de ces seize affiches, pas sur toutes les affiches possibles.

## P3 : diriger sans intervenir

| Comparaison appariée | Paires | Écart moyen de score |
| --- | ---: | ---: |
| Confier au staff − diriger passif, lot 1 | 384 | +1,7 ± 0,9 |
| Confier au staff − diriger passif, lot 2 | 768 | +0,7 ± 0,6 |
| Idem, par les vraies commandes de l'interface | 112 | +1,9 ± 1,3 |
| Ordinateur − diriger passif | 768 | −0,6 ± 0,7 |
| Causeries du staff seules − passif | 384 | +0,7 ± 0,6 |
| Consignes et banc du staff seuls − passif | 384 | +0,6 ± 0,8 |

Le staff rapporte au plus un point ou deux. L'audit comparait 23 et 16 matchs non appariés : son écart de 8 points
(± 4) était surtout du hasard. Le banc du joueur passif tourne déjà seul (plan de finisseurs), avec 8 changements.

## P4 : le premier match

| 1re journée, 384 matchs par ligne | Écart | Victoires | Défaites de 24+ |
| --- | ---: | ---: | ---: |
| Diriger passif | −3,5 ± 0,8 | 42 % | 13 % |
| Confié au staff | −2,8 ± 0,8 | 41 % | 11 % |
| Ordinateur | −4,3 ± 0,8 | 39 % | 12 % |
| Diriger passif, sans la préparation de #2111 | −4,6 ± 0,8 | 40 % | 13 % |

- 13 % de déroutes, pour 16 % dans la 2e division anglaise toutes journées confondues (audit).
- L'écart négatif vient du terrain : sept des huit premières journées se jouent à l'extérieur. C'est le calendrier de ces
  clubs ; dans chaque championnat, la moitié des équipes commence à domicile.
- La fréquence dépend de l'affiche : de 0 à 33 %. La plus dure (club 29, graine 7) l'est autant pour l'ordinateur (33 %).
- Club 102, graine 4242 (la carrière de l'audit) : 15 % en passif, 19 % à l'ordinateur sur 48 matchs. Ses 8 déroutes sur 14
  ne se retrouvent pas.

## Garde

`tests/direct-passif-equilibre.cjs` rejoue 120 fois le premier match du club 102 : il échoue si le joueur passif perd
6 points ou plus face au staff ou à l'ordinateur, ou si les déroutes atteignent 35 %.

## Limites

- Le joueur qui intervient bien, ou mal, n'est pas mesuré.
- Les causeries passées sont un choix du joueur : leur petit gain reste la récompense de les faire.
