# Recette en jeu — fin de saison, amical, reprise, presse (15/12/2026)

Outil : `tests/recette-fin-saison.gd` (modes `soiree`, `direct`, `coupure` puis `reprise`, `presse` ; variables `CD_RECETTE_*`, voir `tests/recette-club-saison.gd`).
États de départ fabriqués par le moteur Node (saison réelle matchs délégués, export à la soirée ; amical du club 9 au 01/08/2026).

## Joué dans le vrai jeu (1920×1080, 2560×1440, 1280×720)
- Soirée de fin de saison, club hors des phases finales (Penmar Tides, 8e) : 7 pages, « Nouvelle saison » (maintien d'Espace).
- Soirée après phases finales (Alder Fen 6e, quart–demi–finale perdue en finale ; Kingsey Forge 4e) : idem.
- Amical (Castres, 01/08/2026) : avant-match, direct, remplacement, bilan, validation, courrier.
- Coupure brutale à la 12e minute puis relance : le jeu reprend la veille du coup d'envoi (même jour, feuille valide, pas de direct), et le coup d'envoi repart de la minute 0.
- Conférence de presse : obligatoire par courrier (« Rendez-vous obligatoire » dans le traitement de la semaine), aucun accès libre, réponses publiées au courrier.

## Corrigé
- Soirée : « ÉLIMINÉ » pour un club hors des phases finales → « NON QUALIFIÉ » (choix de Léo du 14/12) ; citation « Éliminés, il faudra viser plus haut » → « Non qualifiés… ».

## Restant (non corrigé)
- Avant-match : le conseil météo (« Grand vent : le staff prévient… ») est tronqué en 2 lignes avec « … » à 1920×1080 (phrase de 147 signes ; infobulle au survol qui la porte en entier, contraire à la règle « ni bulle au survol »).
- Courrier après amical : le bilan « Match amical 1/3 » arrive sous l'étiquette « Médical » (expéditeur « Service médical ») et le score n'y figure pas.
- Page « Conseil » de la soirée : verdict « Fragile » pour une confiance de 64/100 avec tous les objectifs tenus (seuil à confirmer).
- Scène de la conférence de presse elle-même : non captée (l'outil atteint l'invitation et répond par commande, la scène plein écran n'a pas été photographiée).
- « Éliminé » après un match à élimination perdu avant la finale (barrage, quart) : non joué (les deux clubs de test ont atteint la finale ou raté la qualification) ; le mot dépend du tour (BARRAGISTE, QUART DE FINALISTE…).
- Négociations / offres vues depuis un match joué : non couvert (pas d'offre reçue après l'amical ; chantiers mercato/transferts en cours ailleurs).
