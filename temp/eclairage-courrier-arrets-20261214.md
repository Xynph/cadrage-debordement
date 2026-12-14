# Éclairage — courrier et arrêts de « Continuer » (14/12/2026)

Enquête jouée comme un joueur : carrière Monde, cadence **journalière**, courrier réel (le mode `rapide` /
hebdomadaire de la 1re enquête supprimait le courrier : c'est pour cela qu'il y était vide). Sondes jetables :
`temp/sonde-joueur.cjs`, `temp/sonde-saison.cjs` (poussées avec ce rapport). Modèle : Sonnet 5.5. Cloud 4 cœurs, 3 processus.

## Ce qui a été joué (vérifié)
| Sonde | Club | Politique | Arrêts | Durée |
| --- | --- | --- | --- | --- |
| a | 29 | passive (aucune réponse au courrier) | 255 | 32 min |
| b | 29 | active (1re réponse disponible à chaque courrier) | 327 | 52 min |
| c | 102 | active | 295 | 49 min |

Une saison complète chacune (17/08/2026 → 05/07/2027), « Continuer » seul, matchs délégués, presse tenue.

## Verdict : aucun défaut cadré à corriger (aucun correctif ni PR)
Vérifié sur les 3 saisons, contrôle à chaque arrêt et à chaque match :
- 0 exception, 0 refus de « Continuer », 0 blocage, 0 recul de date, jours annoncés = écart réel entre arrêts.
- 0 arrêt répété (même jour, même contenu), 0 courrier à trancher en double (même type, joueur, sujet), 0 courrier sans texte.
- Toutes les réponses au courrier acceptées (sondes actives), une fois le rendez-vous de presse du jour tenu
  (sinon refus avec message clair : « la conférence de presse t'attend en Réception » : voulu).
- Aucun blessé dans la feuille de match (blessure > 0 parmi les 15 titulaires) à aucun arrêt ni avant aucun match.
- Classements (poules/phase régulière/finale, toutes ligues) : joués = V+N+D, victoires = défaites, nuls pairs, ordre
  des rangs, fin de phase annoncée une fois. **Partiel** : points = 4V+2N+bonus et points marqués = encaissés ne sont
  vérifiés qu'en début de saison (point de reprise, semaine 3), pas en fin de phase (mes noms de champs étaient faux
  dans la sonde de saison : `pf`/`pa`, pas `pointsFor`).
- Feuille invalide le jour de match (club 102, 26/12) : annoncée la veille par l'arrêt « Effectif trop juste » (talonneur
  remplacé par un espoir du centre) : normal.

## Constats classés par valeur pour Léo (conception, pas de bug)
1. **Rythme de « Continuer » : le courrier fait 38 % (passif) à 50 % (actif) des arrêts.**
   Actif : 138 arrêts « action » par saison (≈ 3 par semaine), 15-16 jours à ≥ 4 arrêts d'affilée, jusqu'à 5 un
   lundi (presse + 3-4 courriers d'action, un arrêt chacun, règle du 18/11). Ex. 07/09/2026 (4), 07/12/2026 (5).
   Piste (**décision de Léo**) : regrouper les courriers d'action d'un même jour en un seul arrêt « Courrier (3) » qui
   ouvre le plus ancien, comme l'info. Ce n'est pas un défaut : la règle du courrier du 10/12 l'impose aujourd'hui.
2. **Courriers d'action encore « à trancher » à la clôture, sans réponse possible.** Sonde passive : « Un mot du
   président » (28/06) et « Mon temps de jeu » (01/07) arrivent juste avant la fin ; au 05/07 (`phase = ended`) toutes
   leurs réponses sont indisponibles (« Indisponible pendant un match ou après la saison »). Aucun blocage : la règle du
   courrier (`ui/regle_courrier.gd:exige_decision`) ignore un courrier sans réponse disponible, et ils sont classés
   à la saison suivante (délai 7 jours). Non vérifié dans Godot : le compte « en attente » (`attente`, pastille) compte
   encore ces 2 courriers tant qu'ils sont `nouveau`.
3. **Mêmes demandes qui reviennent** (sonde passive) : le médecin pour le même titulaire fatigué 5 fois en 3 mois
   (« veut jouer malgré une gêne » / « jouer ou pas ? », déclencheur `gene` : un par match, sur le titulaire le plus
   fatigué, aucune mémoire par joueur) ; « Un mot du président » 5 fois, « Point avec la présidence » 4 fois (≈ 8-10
   semaines). Voulu par les données ; à juger au ressenti.
4. **Contrats échus signalés seulement en routine.** À la clôture : 4 contrats échus (club 29), 8 (club 102). Seuls
   signaux : bulletin mensuel « contrats » (routine, jamais un arrêt) et, pour le top 10 sous contrat, un courrier
   d'agent « Prolongation » (1 seul en février côté club 29 passif). Un joueur passif perd donc ses cadres sans arrêt
   dédié. Non vérifié : « Contrats à traiter » et l'action obligatoire côté Godot (ni SDK ni pont Godot ici).
5. Volume : ~67 courriers en 23 jours (≈ 3 par jour) ; 41 sur 67 classés (7 jours sans réponse) à ce rythme.

## Non couvert (ne pas déduire « rien à signaler »)
- **Aucune vérification dans Godot** (SDK absent, pont MCP « godot » en dépassement de délai) : rendu de la Réception,
  pastilles, doublons visuels, ordre d'ouverture du courrier non lu.
- 1 saison, 2 clubs (29, 102), graine par défaut ; pas de 2e saison jouée en mode joueur (pas de passage `next_season`
  avec courrier en attente), pas d'autre club, pas de carrière avec presse obligatoire.
- Politique active naïve (1re réponse disponible) : n'explore pas les réponses qui ouvrent un écran (`ouvrir`).
- Blessés : contrôle de la feuille seulement ; pas de relevé du suivi (retour de blessure, point médical) hors courrier.
- Effectif qui fond (1re enquête, constat 1) : non repris ici ; effectif en fin de saison 1 : 40 (passif), 46 (actif),
  42 (club 102).

## Reproduire
`node temp/sonde-saison.cjs <club> <passif|actif> <sortie.jsonl> [graine]` (~30-50 min, une ligne JSON par arrêt,
`ANOM` pour chaque anomalie). Sonde courte : `node temp/sonde-joueur.cjs 29 40`.
