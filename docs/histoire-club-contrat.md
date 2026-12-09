# Contrat moteur → écran Club > Histoire (07/12/2026)

Champ `model.histoireClub` (réponse `snapshot` et toutes les réponses qui passent par
`attachPalmares`, carrière Monde et hors Monde). Absent si aucune carrière ou aucun club.

```
histoireClub = {
  compteurs: { titres:int, finales:int, saisons:int, meilleurRang:int|null, recordAffluence:int|null },
  coupes: [ { id:string, nom:string, etat:"titre"|"finale"|"aucune", saison:string|null, nombre:int } ],
  saisons: [ {
    saison:"2026-27",
    division:{ id:string, nom:string, court:string },
    rang:int|null, nbClubs:int|null,
    titre:bool, finale:bool, enCours:bool, terminee?:true,
    objectif:"atteint"|"moyen"|"rate"|null,
    bilan:{ v:int, n:int, d:int }|null,
    capitaine:{ id:string, nom:string }|null,
    marqueur:{ id:string, nom:string, points:int }|null,   // id joueur = chaîne (ex. "lnr:1441")
    affluence:int|null
  } ]
}
```

Règles :
- `compteurs.titres` / `finales` : mêmes totaux que `club.palmares` (palmarès d'avant carrière compris).
- `compteurs.saisons` : nombre de saisons passées connues de la frise (avant carrière + archivées), sans la saison
  en cours, même au-delà des 10 affichées.
- `compteurs.meilleurRang` : plus petit rang de championnat parmi ces saisons passées, null si aucun rang connu.
- `saisons[].finale` : finale PERDUE (jamais vrai avec `titre`). `titre` : champion de ce championnat.
- Saisons d'avant carrière (club-history.json) : seulement les années où le club a un rang, un titre ou une finale de
  championnat ; une année de coupe gagnée ou en finale sans fait de championnat a sa ligne au nom de la coupe. Elles
  peuvent être espacées (ex. 2008-09 puis 2025-26). `nbClubs` y vaut toujours null.
- Saison close avant le passage à la suivante : `enCours:false`, `terminee:true` ; son rang, son titre et ses finales
  comptent déjà au palmarès et au meilleur rang (pas encore dans le compteur des saisons archivées).
- `bilan` : tous les matchs officiels (championnat, phases finales, coupes, barrages) ; la carte « parcours » ne montre
  que le classement du championnat.
- `rang` de la saison en cours : null tant qu'aucun match du championnat n'est joué.
- `division.court` : nom court du jeu (identité), sinon le nom complet.
- `objectif` : verdict des objectifs de la direction déjà archivés (tous tenus = atteint, aucun = rate, sinon moyen) ;
  null pour la saison en cours et les saisons sans objectif évalué.
- `capitaine` : joueur le plus souvent signataire du courrier du capitaine dans la saison (le jeu ne note pas de
  capitaine par match) ; sans courrier, le premier au mental parmi les joueurs alignés, à défaut de l'effectif. Même
  règle pour la saison en cours.
- `compteurs.recordAffluence` : plus forte affluence d'un match à domicile enregistrée, null si rien d'enregistré.
- `coupes` : au plus 5. `nombre` = titres dans cette compétition ; `etat` = "titre" si au moins un titre,
  "finale" si au moins une finale sans titre, sinon "aucune" ; `saison` = dernière saison du titre (ou de la finale).
- `saisons` : ordre chronologique, 10 plus récentes au plus, la dernière peut être la saison en cours (`enCours:true`,
  rang provisoire). Toute donnée non conservée vaut `null` (jamais inventée) : bilan, capitaine, marqueur,
  affluence et objectif ne sont enregistrés que depuis le 07/12/2026 (saisons plus anciennes = null).
- Pour la saison en cours, `bilan` / `marqueur` / `affluence` sont les cumuls provisoires s'ils existent.
- `affluence` = moyenne des matchs à domicile de la saison (entier).
- Noms : ceux du jeu (identité fictive), jamais de prose de `club-history.json`.
