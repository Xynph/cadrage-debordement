# Renvois du manager : pourquoi si peu, et trois sévérités (29 décembre 2026)

Étude seule : aucune règle changée. Léo tranche la sévérité.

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
