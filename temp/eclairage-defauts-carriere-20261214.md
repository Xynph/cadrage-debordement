# Éclairage — défauts de carrière Monde (14/12/2026)

Sonde : club 29, graines 7, 4242, 99, **3 saisons chacune** (cadence hebdomadaire, `ouvrir({testVm,hebdomadaire,rapide})`,
sonde jetable hors dépôt). Machine cloud 4 cœurs, 3 graines en parallèle. Modèle : Sonnet 5.5.
Contrôles à chaque semaine : joueurs fantômes, doublons dans un club, joueur dans deux clubs, notes hors 1-100, effectif < 23,
solde non fini ou < -50 M, effectif du manager < 23, plus de 8 blessés ; exceptions `console.error` du moteur.

## Verdict global (vérifié)
- **Aucune exception**, aucun doublon, fantôme, joueur dans deux clubs, solde aberrant, note hors bornes, effectif IA < 23,
  sur 3 graines × 3 saisons (≈ 410 semaines-clubs contrôlées).
- Chaque saison s'est close (`phase = ended`, 46 semaines) ; soldes du club 29 : +2,47 → +3,0/3,3 M, croissance régulière.
- Limites de la sonde : matchs délégués, manager passif (aucune signature, aucun recrutement), mode « rapide » ; elle ne voit
  donc ni l'interface, ni les courriers, ni les arrêts de « Continuer ». Voir « Non couvert ».

## Constats (par valeur pour le joueur)

### 1. L'effectif du manager fond d'une saison à l'autre quand on ne recrute pas — VÉRIFIÉ (3/3 graines)
- Effectif en fin de saison 1 → 2 → 3 : graine 7 : 40 → 38 → 35 ; 4242 : 40 → 36 → 33 ; **99 : 40 → 37 → 28**.
- Reproduction : `ouvrirSaison({graine:99,saison:1,carriere:{club:29}})`, jouer 3 saisons avec `jouerLeMatch`/`finish_round`
  et `next_season`, lire `S.clubs[S.club].players.length` à la fin de chaque saison.
- Gravité : moyenne si le joueur laisse faire (départs en retraite/fin de contrat sans relève suffisante : 28 joueurs = risque
  de feuilles incomplètes en saison 4) ; sans objet pour un manager actif. Cause SUPPOSÉE : la relève (centre de formation,
  contrats expirés) ne compense pas les départs pour un club passif ; **non vérifié** (je n'ai pas ventilé départs/arrivées).
- Corrigeable en un chantier cadré : oui pour l'enquête (ventiler départs/arrivées par saison), le correctif dépend du résultat.
  Il faudrait au moins un courrier ou une alerte « effectif trop court » avant qu'il ne soit trop tard.

### 2. Les saisons 2 et 3 sont ~35 % plus longues à calculer que la saison 1 — VÉRIFIÉ (3/3 graines)
- Durée de la saison (s) : S1 ≈ 770-800 ; S2 ≈ 1040-1075 ; S3 ≈ 1065-1175 (graine 99 : 772 → 1037 → 1173).
- Pire « tour » (un match + semaine + règlements) : S1 27-31 s ; S2 33-42 s ; S3 38-52 s (graine 99 : 27,5 → 32,8 → 51,6 s).
- Deux sources possibles SUPPOSÉES, non départagées : (a) croissance de l'historique/état (95 sections de S à la fin de S1,
  103 ensuite : +8 sections qui apparaissent après la 1re clôture) ; (b) charge de calcul propre à l'année 2+ (historique
  des saisons, palmarès, transferts). Une carrière de 10 saisons risque de ralentir encore : à mesurer.
- Gravité côté joueur : attente de « Continuer » plus longue au fil des saisons (réelle seulement si le PC de Léo ne
  tient pas la charge ; ici machine cloud lente, chiffres absolus non transposables, **la dérive relative, si**).
- Corrigeable : oui, en chantier de mesure `--phases` de `scripts/carriere-chrono.cjs` (saison 1 vs 3, mêmes graines) ;
  contrôle d'identité avant/après obligatoire (CLAUDE.md).

### 3. Des semaines à ~20-30 s de calcul, toujours les mêmes (semaines 7 à 31) — VÉRIFIÉ
- 6 premières semaines lentes relevées par graine (seuil 20 s) : surtout semaines 18-26 (graines 7, 4242, 99) ;
  la sonde n'a gardé que les 6 premières alertes par graine, la liste est donc **tronquée**, pas exhaustive.
- Reproduction : même sonde, relever la durée de chaque tour et la semaine `S.worldMode.week`.
- Cause SUPPOSÉE (non vérifiée) : semaines de phases de poule/barrage où tous les clubs jouent plusieurs compétitions.
- Gravité : confort (attente), sauf si le tour dépasse le délai d'une interface. Corrigeable : oui, par `--phases`.

## Non couvert (à ne pas déduire « rien à signaler »)
- **Courriers** : `S.clubMail.mails` est resté vide (0 courrier en 3 saisons) dans ce mode rapide ; soit le mode rapide ne
  les génère pas, soit le courrier se déclenche seulement par l'interface. Aucun constat de doublon ni de courrier sans objet
  possible ici. À regarder avec le vrai Godot ou la CI de courrier.
- **Arrêts de « Continuer »** : le harnais règle les rendez-vous et décisions tout seul ; un arrêt en double ne se voit pas.
- **Blessés** : 0 blessé à chaque fin de saison (normal, la saison se clôt) ; pas de relevé du retour de blessure en cours
  de semaine (la sonde n'alertait qu'au-delà de 8 blessés : jamais déclenchée). Le chantier infirmerie récent (#1830) n'est
  donc ni confirmé ni infirmé ici.
- **Classements et compétitions** : seules les clés de `S.worldMode.leagues` ont été lues (`members, phase, champion,
  finalist, seeds`) ; aucun contrôle des points, barrages, montée/descente (pas de table de points dans cet état).
- **Mode complet** (sans `rapide`), carrière journalière (`advance_day`) et autres clubs que le 29 : non testés.

## Pistes proposées (à trier, non lancées)
1. Enquête effectif passif (constat 1) : ventiler départs/arrivées par saison, 3 graines ; 1 sonde, ~1 h en cloud.
2. Profil `--phases` S1 vs S3 (constats 2 et 3) : 2 graines × 3 saisons avec reprise de point (voir `carriere-reprise`).
3. Sonde « courriers et Continuer » en cadence journalière, hors mode rapide, pour les doublons de courrier.
