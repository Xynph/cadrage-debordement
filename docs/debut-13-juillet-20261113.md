# Début de carrière Monde : lundi 13 juillet 2026

Décision de Léo (13/11/2026) : une carrière Monde commence avec la **reprise des premiers clubs,
le lundi 13 juillet 2026**, et non plus le lundi 17 août 2026.

## Ce qui change

- `new_career` (mode `world-champ`, rôle club) crée `S.preseason = {version:1, today:'2026-07-13'}`
  (module `native/engine/avant-saison.cjs`, domaine `preseason`).
- Pendant l'avant-saison, `meta.calendarToday` vaut la date de l'avant-saison,
  `meta.calendarCadence` = `{matchReady:false, canAdvance:true, preseason:true}`,
  `meta.preseason` = `{today, opening}` et `meta.roundLabel` = « Avant-saison ».
- `advance_day` avance d'un jour ; `preseason_advance` (`until` : `semaine` ou `saison`) avance
  d'une semaine ou jusqu'à l'ouverture. Dans Godot, le bouton principal devient « Semaine suivante »
  pendant l'avant-saison (rien ne s'y joue encore).
- À l'ouverture (17 août 2026), `S.preseason` disparaît : le calendrier jour par jour du moteur
  reprend exactement comme avant.

## Pourquoi les calendriers ne sont pas décalés

Les semaines du moteur (`S.round`, `fixture.week`), les rencontres et leurs dates réelles ne
bougent pas : l'avant-saison est **devant** la semaine 0. Rien ne s'y simule (aucun tirage, aucune
écriture hors de `S.preseason`). Toute commande qui fait avancer le calendrier du moteur
(`finish_round`, `begin_match`, `train`, `next_season`, préparations sans match) ouvre d'abord
la semaine 0 : un outil ou un test qui enchaîne `new_career` puis `finish_round` obtient
exactement les mêmes séquences qu'avant (vérifié par `tests/world-debut-13-juillet.cjs`, état
complet identique). **Aucune séquence figée n'est donc régénérée** ; seule la date affichée à la
création change (13/07 au lieu de 17/08).

Les rôles de sélection gardent leur agenda international existant, qui part de l'ouverture du
calendrier, sauf la « Sélection seule » (lot A du 06/12/2026, voir ci-dessous).

## Calendrier des sélections en avant-saison (06/12/2026)

Décision de Léo : un sélectionneur sans club JOUE les matchs d'été.

- Marqueur `S.preseason.calendrierInternational`, écrit par `new_career` seul :
  - `'avant-saison'` (« Sélection seule ») : la partie commence le 13/07, la carrière internationale est
    tirée à cette date (les rencontres d'avant le 13/07 en historique, celles du 13/07 au 16/08 jouées
    normalement, avec apparitions et classement) et suit ensuite le jour du jeu ;
  - `'ouverture'` (club créé depuis le lot B du 07/12/2026) : sélections datées du 17/08 pendant l'avant-saison, comme avant ;
  - absent (carrières d'avant, double poste, sélectionneur seul créé avec un départ `start` choisi par l'API) : sélections
    datées du 17/08 (ou de la date de départ), comme avant le lot A (aucun changement de séquence).
- Avances : `advance_day`, « Continuer » et `preseason_advance` font avancer les sélections avant la date du jeu ;
  le jour du match de la sélection dirigée, pas de jour suivant avant de l'avoir joué (feuille confiable au staff).
  L'ouverture du calendrier (jour du 17/08, ou commande qui l'ouvre) rejoint d'abord le 17/08.
- Preuve de rejeu : sauvegardes écrites par main en pleine avant-saison (club, club puis sélection,
  sélection seule), journal compris, rechargées et prolongées sur la branche : états identiques. Lot B : en plus, club écrit
  par main en pleine avant-saison puis nommé sélectionneur seul après rechargement, et club avancé au 15/07 par main puis
  prolongé : états identiques (sauvegardes sans marqueur : ancien chemin).
- Nomination en plein été (lot B, 07/12/2026) : un manager de club (`'ouverture'`) qui prend une sélection seule
  (`national_take_job`, rôle `nation`) avant le 17/08, sélections encore à l'ouverture, sans apparition, classement
  ni mandat antérieur : poste et offre validés sur le tableau du jour, carrière internationale retirée au jour du jeu
  (`initial(jour, graine)` : les rencontres d'avant ce jour, 04/07 et 11/07, identiques à celles de la création), mandat
  de club et nomination datés du jour, courriers postérieurs retirés (liste des postes et offres redatées du jour),
  rassemblements du jour ouverts, marqueur passé à `'avant-saison'` ; les matchs suivants (18/07…) se jouent.
  Double poste, poste pris le 17/08 ou après, carrières sans marqueur : rien ne change.
- Tests : `tests/selectionneur-seul-ete-creation.cjs`, `tests/selectionneur-ete-anciennes.cjs`,
  `tests/selectionneur-seul-ete-nomination.cjs`.

## Séances pendant l'été vécu (22/12/2026)

> Depuis le 25/12/2026, une carrière neuve (ou à sa prochaine « Nouvelle saison ») s'entraîne dès la reprise du club :
> [pre-saison-programme-20261225.md](pre-saison-programme-20261225.md). Ce qui suit vaut pour les parties d'avant.

Constat rejoué sur une carrière Monde neuve (départ « Reprise des premiers clubs ») : le 14/07, « Effectuer la séance »
(`train`) ouvrait le calendrier au 17/08. Programme des amicaux (dû le 27/07) et stage (dû le 03/08) confiés au staff,
amical du 15/08 joué par le staff, cinq semaines sautées. Par ailleurs aucune séance d'été n'est simulée : condition,
fatigue et progression ne bougent pas du 13/07 au premier amical.

- Été vécu = avant-saison en cours **et** `S.reprise` (carrière créée par l'écran, été des saisons suivantes) :
  `CDPreseason.seancesSuspendues(S)`. La commande `train` y est refusée, rien ne bouge ; `clubSupport.training` porte
  `available:false` et `ete:{reprise:<jour de l'ouverture>}` ; `clubLife.weekProgram` ne montre plus de séance.
- Écrans (`ui/seance_ete.gd`) : la salle d'entraînement, la toile de l'entraînement et l'ancien onglet de préparation
  ne proposent ni séance ni charge ; un mot, « Séances dès le 17 août ».
- Carrière sans reprise (outils, tests hérités : `new_career` sans `start`) : `train` ouvre le calendrier, comme avant.
- Marque de journal `seanceEte` (lignes `train` seulement) : une ligne sans elle se rejoue comme avant.
- Tests : `tests/avant-saison-seance.cjs`, `tests/godot-seance-ete.cjs`.
- Reste hors lot : les autres commandes qui ouvrent le calendrier (`finish_round`, `next_season`, préparations sans
  match) gardent leur comportement ; faire compter les séances d'été est un chantier à part (préparation physique).

## 1re journée de l'Élite 2026-2027

Calendrier LNR du dépôt (`native/engine/lnr-calendar-2026-27.json`, PDF officiel Top 14
2026-2027) : **samedi 5 septembre 2026** (J1, ex. rencontre 11819), comme dans le moteur.
Les 27-28 août correspondent à la 1re journée de l'Accession (Pro D2) dans ce fichier ;
le moteur Monde génère pour l'Accession un calendrier qui commence le 5 septembre (écart connu,
hors de ce changement).
