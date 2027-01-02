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
  cadres: [Legende],          // 2 au plus : l'effectif au plus grand nombre de matchs pour le club
  scenes: [ {
    cle: "adieux:2032-33:<id>",            // stable : l'écran note qu'il l'a montrée
    joueur: Legende & { motif },
    motif: "retraite"|"finContrat",
    rangMatchs: int|null,                  // rang du club au nombre de matchs (1 = recordman), légendes d'avant comprises
    saisons: [ { saison:"2027-28", matchs:int, essais:int, points:int|null, titre:bool } ],  // saisons avec toi
    match: { pour:int, contre:int, adversaire:{id:int, nom:string|null}|null, affluence:int|null, minutes:int|null }
           | null,                         // joueur non aligné à ce match
    hommage?: {                            // retraite d'un joueur marquant seulement (ci-dessous)
      tour: int,                           // fait tourner photo du stade, voix et phrase de fin
      ouverture: [string, string], plaque: {de, a, avecToi:bool}|null,
      souvenirs: [ { genre, saison:"2027-28"|null, titre, detail, match?:{pour,contre,adversaire}|null, matchs?, nombre?, semaines?, annee? } ],  // 2 ou 3
      mot: { voix, sujet, phrases:[string, string] }
    }
  } ]
}
Legende = {
  id: string|null,            // identifiant du joueur du jeu ; null pour une légende d'avant sans joueur du jeu
  nom: string, poste: string|null, nation: "FRA"|…|null, age: int|null,
  appearanceId?, appearanceBuild?, appearanceBankVersion?,   // visage (même calcul que l'Effectif) si id et poste connus
  de: int|null, a: int|null,  // années
  periode: "2021-2033"|"2021-"|"jusqu’en 2033"|"2021"|null,  // « 2021- » : encore au club (effectif ou prêté)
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

- **Seuil de légende** (`LEGENDE_MATCHS` = 50) : un joueur de la carrière n'entre au XV de légende ou au Panthéon qu'à partir
  de 50 matchs officiels pour le club (total connu, matchs d'avant carrière compris). Les légendes d'avant carrière (données)
  restent sans condition.
- **Période** : se ferme dès que le joueur quitte le club, même en pleine saison (un prêt ne la ferme pas, ni le retour au centre d'un jeune appelé). Seul le connu est
  écrit : arrivée inconnue « jusqu’en 2033 » ; départ inconnu hors effectif « 2021 » ; jamais de tiret orphelin.
- **Les cadres** : montrés à la place de « Bientôt les adieux » quand personne n'est sur le départ.
- **Panthéon** : toutes les légendes d'avant carrière du club ; un joueur de la carrière y entre dès qu'il atteint, pour le
  club (cumul d'avant compris), au moins 50 matchs et : 100 matchs, ou 2 titres, ou 1 000 points, ou 50 essais. Il y reste (retraité ou
  parti). Ordre : rose d'abord, puis titres, matchs, nom.
- **XV de légende** : candidats = les joueurs avec un poste : légendes d'avant (au moins un match connu) et joueurs de la
  carrière au seuil de légende. Score = matchs + 25 × titres (égalité : points, essais, nom). Chaque joueur, du meilleur score au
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
  stade du club et plus aucune rencontre à domicile au calendrier). `match` = ce dernier match, `minutes` = minutes du joueur ;
  non aligné : `match: null` (aucun bloc à l'écran).
  Avant ce match : `scenes` vide.

- **Retraite d'un joueur marquant** (02/01/2027, `hommage-retraite.cjs`, seuils et textes dans `hommage-retraite.json`). Lecture seule :
  ni écriture, ni tirage.
  - Quand : plus aucun match possible pour le club cette saison (`memoireJoueurs.finClub` : tout est joué, le tour où il s'est arrêté
    est complet, les barrages entre divisions sont fixés) et retraite annoncée, donc définitive (`definitives`). Avant : scène d'adieux.
  - Qui : au moins 2 saisons jouées avec toi, un poids d'au moins 60 (matchs avec toi + 15 si tu l'as fait capitaine, 20 par titre gagné
    ensemble, 10 pour une première titularisation donnée), au moins 2 souvenirs, 2 joueurs par saison au plus.
  - Souvenirs : `debut` (journal des débuts d'un jeune du club), `titre` et `montee` (s'il a joué 35 % des matchs de l'année), `capitaine`
    (désigné par toi cette saison, et présent), `record` (encore à lui, total du jour), `selection`, `blessure` (12 semaines et un
    retour), `recrue` (première arrivée, sous tes ordres ; jamais un joueur déjà là ou revenu), `prolongation`, `points`, `essais`,
    `fidelite` (totaux absents si le manager avait déjà quitté ce club).
  - Plaque : ses années au club si l'arrivée est connue, sinon « avec toi » ; rien s'il est parti puis revenu.
  - Voix : tourne avec le nombre de retraités d'avant ; la même à chaque ouverture. Ni deux voix de suite, sauf exactement un multiple de
    cinq retraités sans scène entre deux.
  - **Ce que le jeu ne garde pas** (donc jamais écrit) : les matchs des saisons passées joueur par joueur, la première titularisation
    d'un joueur qui n'est pas un jeune du club, le capitaine désigné des saisons passées, le numéro le plus porté.
  - Écran : `ui/immersive08/hommage_retraite.gd`, ouvert à la place de la scène d'adieux (courrier, ou « Les adieux » de cette page
    jusqu'à la fin de la saison) ; « Ses chiffres » rouvre celle-ci.

## Courrier d'adieux (`club-mail.cjs`, type `adieux`)

Dès le dernier match à domicile joué (plus aucun au calendrier) ; pour une retraite, quand la saison du club est finie et la retraite
annoncée (marque `adieuxRetraite`) ; un courrier « Les adieux de … » par cadre qui part (même
règle que « Bientôt les adieux », `cadresPartants`), écrit dans la boîte, hors quotas, sans hasard ; lignes de journal sans
la marque `adieuxCourrier` : rien. Son bouton « Les adieux » ouvre la scène en un clic ; la saison passée, il mène à
Club › Histoire › Légendes. Un cadre prolongé après l'annonce : courrier de la saison non montré.
La scène s'ouvre aussi depuis le bouton « Les adieux » de la ligne du cadre, quand `scenes` le contient.
