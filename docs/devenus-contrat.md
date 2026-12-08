# Contrat moteur → écran Club > Histoire > Anciens et recrues (07/12/2026)

Maquette retenue : `que-sont-ils-devenus/C` (saison par saison : arrivés, partis et où ils sont, solde des transferts,
pastilles bonne pioche / correct / raté / regretté). Champ `model.devenusClub` (réponses qui passent par `attachPalmares`,
carrière Monde, club du manager). Absent hors Monde, sans club ou sans carrière.

```
devenusClub = {
  club: int, saison: "2032-33",
  debut: "2026-27"|null,      // première saison enregistrée (avant : rien de connu, jamais inventé)
  compteurs: { arrives, partis, bonnePioche, correct, rate, regrette },
  saisons: [ {                // de `debut` à la saison en cours, la plus récente d'abord
    saison: "2032-33", enCours: bool,
    solde: int|null,          // ventes − achats connus (€) ; null si aucun montant connu cette saison
    arrives: [ Joueur & {
      semaine:int, montant:int|null, origine:"transfert"|"libre"|"formation"|null,
      niveauArrivee:int|null,  // Niveau à son arrivée (joueur du club : connu comme dans l'Effectif)
      niveau:int|null,         // aujourd'hui s'il est encore au club, sinon à son départ
      auClub:bool, tempsJeu:int|null,  // % des minutes du club depuis son arrivée (saison en cours comprise)
      verdict:"bonnePioche"|"correct"|"rate"|null } ],
    partis: [ Joueur & {
      semaine:int, montant:int|null, motif:"vente"|"finContrat"|"retraite"|"depart",
      niveauDepart:int|null, destinationDepart:int|null,   // club rejoint au départ
      ou: { club:{id:int, nom:string|null}|null, libre:bool, retraite:bool, revenu:bool },  // aujourd'hui
      niveauActuel: { valeur:int, estime:bool }|null,
      verdict:"regrette"|"bonnePioche"|"rate"|"correct"|null } ]
  } ]
}
Joueur = { id, nom, poste|null, age|null, appearanceId?, appearanceBuild?, appearanceBankVersion?, nationCode? }
```

## Données enregistrées (S.memoireJoueurs, `native/engine/memoire-joueurs.cjs`)

- Depuis ce lot seulement (marque de journal `memoireJoueurs`) : identité de chaque joueur passé par l'effectif (nom, poste,
  âge, visage, nation d'un pack), arrivées et départs (saison, semaine, montant, Niveau au moment du mouvement, origine ou
  motif, club rejoint), effectif de chaque saison terminée (minutes pour le club, Niveau de fin de saison) et matchs du club.
  Un joueur retraité ou supprimé du Monde reste lisible par sa fiche.
- Passages temporaires, jamais des mouvements : jeune du centre appelé pour un match, joueur prêté par le club (il reste au
  club : `auClub`), joueur prêté au club, sélections nationales. Les jokers du manager sont de vraies signatures.
- « Retraite » : seulement quand le jeu la dit (liste des retraités, ou âge de la retraite atteint au passage de saison).
  Un joueur disparu du Monde sans retraite : `ou` sans club, ni libre ni retraite (« – »), Niveau `null`.
- Écran : un joueur encore dans le jeu ouvre sa fiche (effectif, marché, ou dossier d'un joueur d'un autre club).
- Relevés : après chaque commande qui peut toucher les clubs, et au passage de saison (départs de l'intersaison — retraites,
  fins de contrat — rattachés à la saison qui s'achève). Premier relevé ou changement de club du manager : point de départ,
  aucun mouvement inventé.
- Montants réels : écritures du grand livre du club (« Indemnité de transfert », « Libération anticipée », « Vente »,
  « Vente décidée par le président », annulations comprises) rattachées au mouvement du joueur du même nom ; recrue avec
  seulement une « Signature » ou une « Prime de pré-contrat » : libre (0) ; jeune du centre : formation (0) ; fin de contrat :
  0 ; sinon `null` (« – »).
- Taille : ≈ 70 ko après 20 saisons (état réaliste de 285 joueurs, 480 mouvements, 20 effectifs ; `tests/devenus-club.cjs`).
- Rejeu : ligne de journal sans la marque = rien d'écrit ; aucun hasard ; champ facultatif (absent = écran vide).

## Règles (déterministes, `devenus-club.cjs`)

- **Temps de jeu** : minutes jouées pour le club ÷ (matchs du club × 80), des saisons de son arrivée à son départ (ou
  aujourd'hui), saison en cours comprise ; `null` si aucun match du club.
- **Verdict d'une recrue** (seulement après au moins une saison terminée au club, ou son départ ; sinon `null`) : temps de
  jeu ≥ 70 % = bonne pioche ; < 25 % = raté ; sinon correct.
- **Verdict d'un départ** (retraité : `null`) : regretté si son Niveau connu aujourd'hui est au moins le 15e Niveau de
  l'effectif actuel (le joueur entrerait dans le XV) et qu'il n'est pas revenu ; sinon, vendu avec indemnité : bonne pioche,
  raté s'il a été vendu moins cher qu'acheté ; parti sans indemnité : raté s'il avait coûté une indemnité, sinon correct.
- **Niveau** (même connaissance que l'Effectif) : nos joueurs, Niveau du jeu ; joueur d'un autre club : estimation du staff
  seulement (milieu de sa dernière fourchette observée, `estime:true`), jamais observé = `null` ; retraité : `null`.
  Aucun chiffre caché n'est révélé, ni par la valeur ni par le verdict.
- Noms présentés comme le reste du modèle (pack actif compris).
