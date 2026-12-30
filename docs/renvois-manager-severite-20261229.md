# Renvois du manager : pourquoi si peu, et trois sévérités (29 décembre 2026)

**Décision de Léo, 29/12/2026 : équilibrée.** Écrite dans le jeu (`jugement()` de `native/engine/renvoi-manager.cjs`, seuils `finSaison` de
`renvoi-manager.json`, marque de création `jugementSaison`) ; voir « La règle écrite » en fin de document. Le reste est l'étude d'origine.

## Recommandation

**Équilibrée** : garder les règles en cours de saison et ajouter un jugement après la dernière journée. Le manager est renvoyé
s'il finit **4 places ou plus sous l'objectif** et que la confiance est **sous 40**. La lettre de mi-saison reste comme décidée
le 25/12 : un avertissement, sans renvoi de plus.

| Option | Ce qui change | Saisons ratées (7) | Moyennes (8) | Réussies (15) |
| --- | --- | --- | --- | --- |
| Aujourd'hui | rien | 2 | 0 | 0 |
| Clémente | en fin de saison : 6 places de retard et confiance sous 40 | 3 | 0 | 0 |
| **Équilibrée** | en fin de saison : 4 places de retard et confiance sous 40 | **6** | **0** | **0** |
| Dure | en fin de saison : 2 places et confiance sous 50 ; en saison : ultimatum sous 42 (au lieu de 35) | 7 | 2 | 1 |

Chiffres = managers renvoyés. Ratée : 3 places ou plus sous l'objectif ; moyenne : 1 ou 2 ; réussie : objectif tenu.
Ce sont des ordres de grandeur sur 30 saisons, pas des probabilités.

## Pourquoi personne (ou presque) n'est renvoyé

1. **La moitié de la confiance ne dépend pas des résultats.** Caisse, formation, supporters et avis sur le jeu apportent
   25 à 36 points à eux seuls (caisse notée 80 à 90 sur 100). L'ultimatum n'arrive que sous 35 : il faut presque tout perdre.
   Exemple mesuré : 14e sur 16 pour un objectif de 6e, note des résultats 12 sur 100 en moyenne, confiance jamais sous 36 avant
   la fin de saison. Aucun ultimatum, aucun renvoi.
2. **La sanction la plus lourde tombe trop tard.** L'objectif raté (−16) est jugé après la dernière journée, quand le conseil ne
   peut plus renvoyer (il lui faut 3 matchs restants). L'été suivant, ultimatum et lettres repartent de zéro. Le même manager
   finissait à 22 de confiance, et restait.
3. **La chaîne est longue et s'interrompt facilement.** Dix semaines de protection, avertissement, nouveau bilan, ultimatum de
   six semaines (une fois par saison), levé dès 40 de confiance, plus deux sursis possibles. Le renvoi immédiat (sous 15) est
   hors d'atteinte avec le point 1.
4. **Les vraies saisons catastrophiques sont rares dans les carrières simulées.** Le manager de test délègue tout et ses clubs
   tiennent le plus souvent leur objectif.

Le renvoi n'est pas impossible : le manager d'un club dernier dès les premières journées a été renvoyé à la semaine 17
(1 cas sur 12 saisons de ce jour), et 1 sur 18 au bilan du 27/12. Le relevé sur 19 saisons à zéro renvoi (`claude/c29-longue`) n'a pas été poussé :
ses saisons n'ont pas pu être relues ici.

## Pourquoi ne pas simplement durcir les seuils

Testé seul (avertissement et retour à 50, ultimatum sous 42, renvoi immédiat sous 20) : le manager de Clermont est renvoyé à la semaine 24 alors que son équipe **finit à
l'objectif** (6e, confiance 60). Il n'ajoute qu'un renvoi sur les deux saisons ratées du jour (l'autre manager était déjà renvoyé avec les règles actuelles). Un creux d'automne ne doit pas coûter le poste ; le classement final, lui, ne se discute pas.

## Ce que demanderait l'option retenue

Les seuils en saison sont des réglages (`native/engine/renvoi-manager.json`). Le jugement de fin de saison n'existe pas : c'est
une petite règle neuve (réunion après la dernière journée, lettre, manager sans club pour l'été), avec sa marque de journal
pour ne pas toucher les carrières en cours. Protection des dix premières semaines et « objectif tenu = pas de renvoi » restent.
À décider aussi : un club promu puis relégué (Valence, 14e pour 12e, confiance 28) reste en poste en équilibrée et part en dure.

## Mesures et limites

- 12 saisons Monde jouées ce jour jour par jour avec les règles de la vraie partie (`scripts/mesure-equilibre-saisons.cjs`,
  `--recrute`, une saison, seul le championnat du club suivi en détail), sur main `8c3aeb5`. Clubs 0, 6, 10, 11, 14, 16, 18, 29 ;
  graines 7, 99, 4242.
- `scripts/rejeu-renvois.cjs` rejoue les réunions du lundi avec chaque sévérité. Avec les réglages actuels, il retombe sur
  l'étape relevée dans le jeu chaque semaine (aucun écart). Après un premier renvoi, la suite n'est pas rejouée.
- Les 18 autres saisons viennent de `docs/bilan-trois-saisons-20261227.md` : on n'en connaît que la place et la confiance
  finales, donc seul le jugement de fin de saison y est appliqué. Elles sont antérieures au sursis du 28/12.
- Le manager de test ne répond à rien et ne demande aucun sursis : un joueur attentif sera moins souvent renvoyé.
- La seconde saison (confiance héritée) n'est pas mesurée ce jour ; elle l'est pour les 18 saisons reprises.

## La règle écrite (30 décembre 2026)

- Quand la saison se ferme, objectif du président déjà compté dans la confiance, le conseil se réunit une fois. 4 places ou plus sous
  l'objectif et confiance sous 40 : renvoyé, avec une lettre qui donne la place, l'objectif, le retard et la confiance.
- Objectif tenu (champion compris), arrivée depuis moins de dix semaines ou conseil en « Détente » : jamais.
- Le verdict tombe avec le dernier résultat : une réponse à la presse donnée ensuite peut bouger la confiance, pas le verdict.
- Club promu : même règle. Un promu à qui on demande la 12e place sur 14 ne peut pas finir 4 places plus bas : il ne risque rien ici.
- Seules les carrières créées avec la règle la suivent (`S.renvoi.finSaison`) ; elle suit le manager dans son club suivant.
- Le manager renvoyé ne voit pas le récap de fin de saison (déjà le cas de tout manager sans club).

### Le joueur est-il prévenu ? Pas assez (proposé, pas ajouté)

- Aucune lettre ne dit que la place finale peut coûter le poste. Celle de la mi-saison dit même « Tu gardes notre confiance ».
- L'objectif raté retire 16 points d'un coup, après le dernier match : à 55 de confiance affichée la veille, le manager peut être renvoyé.
- Dans le bilan du 27/12, Toulouse (graine 4242, saison 1) finit 6e pour la 1re place à 21 de confiance sans étape d'avertissement.
- Proposition : une lettre du président cinq journées avant la fin quand le club est à 4 places ou plus de l'objectif et que la confiance est
  sous 56 (40 + 16) : « Si on finit là, le conseil changera d'entraîneur », avec la place à atteindre.

### Contrôle

- Les 17 saisons du bilan du 27/12 jugées par la vraie règle (`tests/jugement-saison.cjs`) : 3 ratées renvoyées sur 4 (la dernière finit à
  44 de confiance), 0 moyenne sur 5, 0 réussie sur 8. Avec la saison déjà close par un renvoi en cours et les 12 de l'étude : 6 sur 7, 0 sur 8, 0 sur 15.
- 5 saisons entières rejouées avec la règle active (clubs 0, 0, 6, 14, 16 ; graines 4242, 99, 99, 7, 7) : le jeu et `scripts/rejeu-renvois.cjs`
  donnent le même verdict 5 fois sur 5. Trois réussies, personne renvoyé. Deux ratées : Clermont, renvoyé semaine 24 par l'ultimatum
  existant ; Béziers, 9e pour 6e à 43 de confiance, reste. Aucune de ces cinq saisons n'a donc fini par le nouveau verdict : il est
  prouvé sur des fins de saison préparées, pas encore sur une saison jouée de bout en bout.
- Relevés des 12 saisons de l'étude non gardés : son total n'a pas été refait en entier.
