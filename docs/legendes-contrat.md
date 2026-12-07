# Contrat moteur → écran Club > Histoire > Légendes (07/12/2026)

Maquettes retenues : `legendes/A` (XV de légende, Panthéon, « Bientôt les adieux ») et `legendes/adieux` (scène d'adieux).
Champ `model.legendesClub` (réponses qui passent par `attachPalmares`, carrière Monde, club du manager). Absent hors Monde,
sans club (sélectionneur seul) ou sans carrière.

```
legendesClub = {
  club: int, saison: "2032-33",
  compteurs: { pantheon:int, xvAvecToi:int, adieux:int },
  xv: [ { numero:1..15, poste:"Pilier gauche"|…, joueur: Legende|null,
          titulaire?: { id, nom, poste, nation, age, appearanceId?, appearanceBuild?, appearanceBankVersion? } } ],  // toujours 15, dans l'ordre des maillots
  pantheon: [Legende],
  adieux: [ Legende & { motif:"retraite"|"finContrat" } ],
  scenes: [ {
    cle: "adieux:2032-33:<id>",            // stable : l'écran note qu'il l'a montrée
    joueur: Legende & { motif },
    motif: "retraite"|"finContrat",
    rangMatchs: int|null,                  // rang du club au nombre de matchs (1 = recordman), légendes d'avant comprises
    saisons: [ { saison:"2027-28", matchs:int, essais:int, points:int|null, titre:bool } ],  // saisons avec toi
    match: { pour:int, contre:int, adversaire:{id:int, nom:string|null}|null, affluence:int|null, minutes:int|null }
  } ]
}
Legende = {
  id: string|null,            // identifiant du joueur du jeu ; null pour une légende d'avant sans joueur du jeu
  nom: string, poste: string|null, nation: "FRA"|…|null, age: int|null,
  appearanceId?, appearanceBuild?, appearanceBankVersion?,   // visage (même calcul que l'Effectif) si id et poste connus
  de: int|null, a: int|null, periode: "2021-2033"|"2021-"|null,  // années ; a = null : encore au club
  matchs: int|null, essais: int|null, points: int|null,       // pour le club, cumul d'avant compris
  titres: int|null,           // titres du club pendant ses saisons jouées avec toi ; null = légende d'avant seule
  capitaine: int,             // saisons comme capitaine (mémoire du club)
  avecToi: { matchs, essais, points|null, saisons:int|null } | null,
  etat: "avecToi"|"avant"     // rose : a joué pour le club pendant ta carrière ; gris : avant toi
}
```

## Sources

- Avant carrière : `native/engine/records-historiques.json` (légendes à noms inventés, chiffres recoupés). Champ absent =
  `null`, affiché « – » ; jamais inventé (titres d'avant carrière inconnus : `null`).
- Carrière : totaux pour le club (`clubLife.recordsClubReleve`), capitaines (`clubLife.memoireClub`), titres des saisons
  archivées (`club-palmares.cjs`, `fromArchives`), identité, effectif et fin de saison (`clubLife.memoireJoueurs`,
  `memoire-joueurs.cjs`). Un joueur du jeu déjà légende avant la carrière (même `id`) cumule ses chiffres, comme les records.
  Total d'avant inconnu (`null`) + carrière = `null` (la part `avecToi` reste connue).
- Noms présentés comme le reste du modèle (pack actif compris). Le Niveau n'apparaît pas ici.

## Règles (déterministes, `legendes-club.cjs`)

- **Panthéon** : toutes les légendes d'avant carrière du club ; un joueur de la carrière y entre dès qu'il atteint, pour le
  club (cumul d'avant compris), 100 matchs, ou 50 matchs et 2 titres, ou 1 000 points, ou 50 essais. Il y reste (retraité ou
  parti). Ordre : rose d'abord, puis titres, matchs, nom.
- **XV de légende** : candidats = tous les joueurs connus du club avec un poste et au moins un match (légendes d'avant,
  joueurs de la carrière). Score = matchs + 25 × titres (égalité : points, essais, nom). Chaque joueur, du meilleur score au
  plus faible, prend le premier maillot libre de son poste (pilier gauche 1, droit 3, pilier 1 ou 3, talonneur 2, deuxième
  ligne 4-5, troisième ligne 6-7, numéro 8 n° 8, demi de mêlée 9, ouvreur 10, ailiers 11-14, centres 12-13, arrière 15) ;
  puis les maillots restés libres sont donnés aux suivants par repli (pilier de l'autre côté, troisième ligne ↔ n° 8).
  Maillot sans candidat : `joueur: null`.
- **Titulaire du moment** (`titulaire`, seulement si `joueur: null`) : le joueur de la feuille à ce numéro ; sinon, à son
  poste (puis au poste de repli), celui qui a le plus de minutes cette saison, puis le meilleur Niveau. Pas déjà ailleurs
  dans le XV. Lecture seule ; ce n'est pas une légende (jamais compté).
- **Bientôt les adieux** : joueurs de l'effectif actuel dont la retraite est annoncée pour la fin de la saison (même calcul que
  la fiche : « Retraite prévue à l'issue de la saison ») ou dont le contrat s'achève cette saison sans prolongation ; seulement
  les **cadres** : au moins 80 matchs pour le club (cumul d'avant compris) ou 4 saisons enregistrées au club. Ordre : matchs.
- **Scène d'adieux** : une par cadre qui part, disponible **après le dernier match à domicile de la saison** (match joué au
  stade du club et plus aucune rencontre à domicile au calendrier). `match` = ce dernier match, `minutes` = minutes du joueur.
  Avant ce match : `scenes` vide.

## Point d'accroche proposé pour la scène

Plein écran ouvert par le **courrier** (comme la conférence de presse obligatoire) : le lendemain du dernier match à
domicile, un courrier « Les adieux de … » dans la Réception ; l'ouvrir montre la scène (boutons « Au Panthéon », « Saluer »).
En attendant ce courrier (chantier suivant : type de courrier `adieux` écrit sous la marque `memoireJoueurs`, sans hasard),
la scène s'ouvre depuis le bouton « Les adieux » de la ligne du cadre, quand `scenes` le contient ; l'écran garde `cle`
pour ne pas la remontrer.
