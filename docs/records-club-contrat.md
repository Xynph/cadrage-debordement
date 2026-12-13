# Contrat moteur → écran Club > Histoire > Records (07/12/2026)

Maquette retenue : C (tableau « Record | À ton arrivée | Aujourd'hui | Qui s'en approche »).
Champ `model.recordsClub` (réponses qui passent par `attachPalmares`, carrière Monde). Absent hors Monde ou sans carrière.

```
recordsClub = {
  type: "club"|"selection",
  club: int            // type "club" : index du club du Monde
  nation: "FRA"        // type "selection" : code de la sélection
  saison: "2028-29",   // saison en cours
  compteurs: { tombes:int, aPortee:int },
  libelleTombes: "1 tombé avec toi",  // accordé (pluriel à partir de 2)
  records: [ {
    id: "matchs"|"essais"|"points"|"pointsSaison"|"essaisSaison"
       |"largeVictoire"|"affluence"|"pointsMarques"|"victoires"|"moinsEncaisses"|"affluenceMoyenne",
    groupe: "joueurs"|"equipe",
    arrivee:    Tenant|null,   // record connu avant la carrière
    aujourdhui: Tenant|null,   // record actuel
    etat: "avecToi"|"avant"|null,  // rose / gris / aucun record connu
    tombe: bool,               // record d'avant carrière battu (ou prolongé par son tenant) avec toi
    approche: { id, nom, valeur, periode?, ecart:int, ratio:0..1, aPortee:bool } | null
  } ]   // toujours 11 lignes, dans l'ordre ci-dessus
}
Tenant = { id:string|null, nom:string|null, valeur:int, periode:string|null,
           poste?:string|null,                       // records de joueurs d'avant carrière
           pour?:int, contre?:int, adversaire?:{id:int|string, nom:string|null}|null }  // largeVictoire
```

Règles :
- Avant carrière : `native/engine/records-historiques.json` (chiffres recoupés, noms inventés ; copie contrôlée par
  `controle.cjs` du dépôt privé, jamais de correspondance ni d'URL). Seuls `matchs`, `essais`, `points` (carrière au
  club), `largeVictoire` et `affluence` (un match) y existent ; les records « en une saison », moins encaissés et
  affluence moyenne ont `arrivee: null`.
- Carrière : mémoire du club (`S.memoireClub`, saisons passées) et saison en cours (`records-club-etat.cjs`,
  `clubLife.recordsClubReleve`). Lecture seule, aucun tirage : rejeu identique.
- Cumul : un joueur du jeu connu avant la carrière (même `id` dans un record ou une légende) ajoute ses chiffres de
  carrière pour le club à son total d'avant. Sinon il part de ses seuls chiffres de carrière (rien d'inventé).
  Points d'une saison inconnus (anciennes notes) : total de points inconnu, joueur ignoré pour les points.
- Sans record vérifié (matchs, essais, points) : `arrivee` reste null ; la plus haute marque connue d'avant la carrière
  (légendes, retraités compris) figure dans `aujourdhui` dès l'arrivée, `etat` "avant" tant que son détenteur la garde ;
  "avecToi" seulement si un total de carrière la dépasse strictement. Aucun total connu : null.
- `valeur` : `largeVictoire` = écart (`pour − contre`) ; égalité d'écart départagée par le plus de points marqués.
  Un record n'est battu que strictement.
- `periode` : avant carrière, texte de la donnée (`"1999-2013"`, `"2019-"`, année civile `"2011"` pour une victoire ou
  une affluence) ; carrière, saison `"2027-28"` ou, pour un total de joueur, `"2015-"` / `"2015-2029"` (année d'arrivée
  connue de la légende ou du record, sinon première saison de carrière pour un joueur inconnu avant ; null pour un joueur
  d'avant carrière sans année connue ; fin vide s'il a joué la saison en cours non terminée).
- `approche` : joueurs (matchs, essais, points) = meilleur joueur de l'effectif actuel hors tenant ; records de saison
  (joueurs, points marqués, victoires) = saison en cours si elle ne détient pas le record ; sinon null.
  `ratio` = valeur / record ; `aPortee` = ratio ≥ 0,8. `moinsEncaisses` et `affluenceMoyenne` ne comptent que les
  saisons terminées et n'ont pas d'`approche`.
- `compteurs.tombes` = lignes `tombe` ; `compteurs.aPortee` = lignes dont `approche.aPortee`.
- Sélection nationale (sélectionneur sans club) : le jeu ne garde pas de chiffres de sélection ; records d'avant
  carrière seuls (`etat` "avant", aucune `approche`). Rôle double club + sélection : records du club.
- Noms : présentés comme le reste du modèle (pack actif compris).
- Coût : le relevé parcourt la mémoire du club à chaque réponse ; l'assemblage n'est refait que si le relevé change.

## Pack actif

Un pack d'identités peut porter la rubrique facultative `records` (même condition que `boards`) :
`records: { noms: [ { de: "<nom présent dans records-historiques.json>", vers: "<nom affiché>" } ] }`.
`de` doit être un nom de record ou de légende du fichier (clubs et sélections), sans doublon ; `vers` : texte brut,
80 caractères au plus ; 4000 entrées au plus ; tout autre champ est refusé. Les noms sont appliqués à l'affichage
(`recordsClub`, légendes, « approche »), jamais écrits dans la sauvegarde. Sans la rubrique, rien ne change.
Exemple d'essai : `{ "de": "Émile DELMAS", "vers": "Alpha TESTEUR" }`.
