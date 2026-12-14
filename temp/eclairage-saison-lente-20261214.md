# Éclairage — saisons 2 et 3 plus lentes (14/12/2026)

Enquête sur le constat 2 et 3 de `temp/eclairage-defauts-carriere-20261214.md` (branche `claude/eclairage-carriere-20261214`).
Aucun correctif : la cause est établie et chiffrée, mais le remède touche la mécanique de projection (voir « Options »).
Modèle : Sonnet 5.5. Machine cloud 4 cœurs, 3 graines en parallèle, Monde, club 29, cadence hebdomadaire, mode rapide.

## Verdict (VÉRIFIÉ, 3 graines : 7, 4242, 99)
**La saison 2 est plus lente parce que le marché des joueurs libres passe d'environ 80 joueurs (saison 1) à environ 970
(début de saison 2), puis ~1 230 (début de saison 3).** À chaque commande, la projection pour l'interface recalcule la
ligne de chaque joueur du marché (demande salariale, annonce de l'agent, clauses, rôles promis, attributs) : ≈ 0,42 s par
projection en saison 2 contre ≈ 0,03 s en saison 1.
Ce n'est ni une boucle quadratique, ni une structure qui grossit sans fin : la saison 3 ne gagne que ~5 % de plus que la 2.

## Mesures
Sonde jetable `temp/sonde-saison-lente-20261214.cjs` (durée de chaque tour, phases du moteur `timing`, tailles JSON des
sections de S) ; profil CPU `node --cpu-prof` de la saison 1 et de la saison 2 de chaque graine (point de reprise du
début de saison 2, `ouvrirSaison`). Les durées sont celles avec profileur actif (≈ +15 % par rapport à la sonde du
premier rapport).

| Graine | S1 (s) | S2 (s) | écart |
| --- | --- | --- | --- |
| 7 | 934 | 1 200 | +28 % |
| 4242 | 941 | 1 233 | +31 % |
| 99 | 911 | 1 208 | +33 % |

Ventilation de la graine 7 (s, somme sur la saison ; les 3 graines sont à ±3 %) :

| Phase du moteur | S1 | S2 | écart |
| --- | --- | --- | --- |
| projection (total) | 520 | 754 | +234 |
| · modèle de l'interface (`p.model`, contient le marché) | 80 | 223 | **+143** |
| · vie du club (`p.clubLife`, demandes, négociations) | 318 | 390 | +72 |
| · versions des sections (`p.versions`) | 37 | 49 | +12 |
| commande (calcul du jeu) | 310 | 346 | +36 |
| validation de la sauvegarde | 74 | 95 | +21 |

Les 355 commandes d'une saison (≈ 7-9 par tour avec match : coup d'envoi, causerie, délégation, `finish_round`, presse,
réunions, protocole médical) renvoient chacune un modèle complet.

### Preuve de la cause (micro-mesure, point de reprise de la saison 2, graine 7, 3 snapshots moyennés)
| Marché | Réponse `snapshot` (ms) | dont `p.model` | dont `p.clubLife` |
| --- | --- | --- | --- |
| 971 joueurs (réel) | 609 | 443 | 91 |
| 80 joueurs (niveau saison 1) | 219 | 92 | 69 |
| vide | 190 | 63 | 66 |

Marché de 971 → 80 joueurs : −390 ms par projection. 355 commandes × ≈ 0,42 s ≈ **150 s** = l'écart `p.model` ; les
~70 s de `p.clubLife` viennent des mêmes calculs (demande/annonce de l'agent des libres appelés depuis les domaines).
Soit ≈ 220 s sur les ≈ 300 s d'écart (≈ 75 %). Le reste : état plus gros de 9 Mo (22 → 32 Mo au début de S2 : clubs +2 Mo,
aiRoster +1,2 Mo, `economy` et `market` +1,9 Mo chacun, `history` +1,8 Mo en fin de S1) → validation de sauvegarde (+21 s),
versions (+12 s), ramasse-miettes (+32 s).

### Profil CPU (graine 7, temps inclusif, S1 → S2, s)
`negoDemandeLibre`/`annonceLibre` 10 → 69 ; `affairesDemandeLibre` 8 → 48 ; `roleContratRoles` 6 → 37 ;
`clausesPreparer`/`clausesOffre` 6 → 33 ; `nativePlayerAttributes` 3 → 19 ; `askingWage` (4 sites) 45/40/37/33 → 108/77/59/53 ;
`nativeModel` 37 → 158 ; ramasse-miettes 70 → 102. Tous sont appelés par ligne du marché (`model.cjs` ~l. 95-106 :
`S.market.map(...)`) et par les domaines de la vie du club.

### Pourquoi le marché grossit
`S.market` et `S.economy.freeAgents` sont le même tableau (1 226 entrées à la saison 3, 2,4 Mo chacun, ~1,1 à 3,5 Ko par
joueur). Début de S2 : 971 joueurs de 18-24 ans (571 de 21-23 ans), notes 50-60 pour 904 d'entre eux, sortis des
centres de formation (« origin: academy »). De S2 à S3 : 454 restent (tous 23 ans, sauf quelques-uns), 517 sortent
(41 signent dans un club), 772 arrivent : **le stock se renouvelle avec la limite d'âge, il ne grossit pas sans borne** (≈ +25 % de S2 à S3,
à confirmer sur 10 saisons ; non vérifié). Sur le marché de saison 1, le tableau est presque vide (≈ 80 joueurs).

### Les « semaines lentes » (constat 3 du premier rapport) : même cause, pas une semaine particulière
Durée moyenne d'un tour (graine 7, s) : S1 tours 0-9 : 16 ; 10-19 : 21 ; 20-29 : 23 ; 30-39 : 24 ; 40-46 : 14 ;
S2 : 23 ; 28 ; 30 ; 29 ; 22. Un tour **avec match du manager** coûte 24 s (S1) / 32 s (S2) contre 13 s / 17 s sans match :
il enchaîne ≈ 8-9 commandes (7 sans match → 3-4 en fin de saison), chacune avec sa projection complète (≈ 1,4 s en S1, ≈ 2 s en S2).
Les semaines 18-26 sont les plus chargées en matchs du manager (9 tours sur 10), pas des phases de poule en soi.
Cause « poules/barrages » du premier rapport : non retenue.

## Options (aucune appliquée)
1. **Mémoire des lignes du marché entre projections** (recommandée) : conserver la ligne de chaque joueur libre d'une
   projection à l'autre, avec une clé = ses entrées réelles (jour, trésorerie/places/budget du club, direct, négociation du
   joueur…). Gain attendu : ≈ −150 s (−12 %) à −220 s (−18 %) par saison 2+. Risque : une clé incomplète donne un écran
   périmé ; le contrôle d'identité ne le voit pas si le harnais ne lit pas le marché, donc il faut aussi `CD_VERIFIER_PROJECTION=1`
   (projection recalculée et comparée) sur une saison. Gros chantier (`model.cjs`, `native-systems.cjs`, `state-versions.cjs`).
2. **Marché paresseux** : ne projeter les lignes du marché que si l'écran Recrutement/Recherche les demande (commande dédiée),
   renvoyer le compte seul sinon. Gain maximal (≈ −220 s), mais change le contrat de projection : à coordonner avec l'interface Godot
   (tous les écrans qui lisent `model.market`). Pas de changement de la suite de la carrière.
3. **Réduire le stock** (règle de jeu) : ~900 joueurs de 21-23 ans notés 50-60 que personne ne signe encombrent le marché ;
   un départ plus précoce (ou une pré-sélection avant projection) réduit tout, y compris la sauvegarde. **Change la suite
   de la carrière** (hasard consommé, effectifs) : décision de Léo, non faisable sans régénérer les témoins.
4. Réduire le nombre de projections complètes par tour (causerie, presse, réunions renvoient aujourd'hui tout le modèle) :
   gain transversal (~−30 %), mais change l'interface.
5. `history` (1,8 Mo en fin de S1), `economy`, `market` sont des sections « légères » (resérialisées à chaque projection) :
   les passer en sections suivies (`HEAVY` + `UNTOUCHED`, `state-versions.cjs`) donne ≈ −12 s/saison (`p.versions`), faible.

Recommandation : 1 (ou 2 si l'interface le permet), en un chantier dédié avec identité sur 2 graines × 2 saisons
(`scripts/carriere-chrono.cjs --sortie`, puis `--comparer` : la projection ne doit pas changer la carrière) et
`CD_VERIFIER_PROJECTION=1` sur une saison complète. Valeur pour le joueur : « Continuer » −12 à −18 % en saison 2+ ; peu urgent,
la dérive est un palier (S1 → S2), pas une dérive continue.

## Non vérifié
- Les 3 graines ont la même forme ; seule la graine 7 a été profilée en détail (4242 et 99 : phases seules).
- Aucune saison 4+ : le plateau du marché reste à confirmer (la saison 3 a été jouée, non profilée).
- Aucune mesure sur le PC de Léo ni dans le vrai Godot : chiffres absolus non transposables, le **rapport S2/S1** l'est.
- Gain des options : estimations par la micro-mesure, aucun correctif écrit ni identité exécutée.
- Mode complet (sans `rapide`) : non mesuré.

## Reproduire
`CD_REPRISES=<dossier> node --cpu-prof temp/sonde-saison-lente-20261214.cjs --graine 7 --saison 1 --tailles --garder --sortie s1.json`
puis `--saison 2` (point de reprise écrit par `--garder`). Micro-mesure : saison 2 ouverte par `ouvrirSaison`,
`snapshot` ×4 avec `S.market.length` réduit dans la VM.
