# Soirée de fin de saison — 3 maquettes (1280×720, données inventées)
Même contenu partout : rang final, bilan V/N/D, forme, classement, trophées, meilleur joueur et révélation (une note chacun), objectifs du conseil, départs/arrivées du 1er juillet, saison suivante, « Continuer ». `apercu.png` = planche contact.
- **A. Le Carnet** (`A-carnet.html`) : papier ivoire, bloc « nuit » pour le rang géant ; lecture éditoriale, calme, tout d'un regard. Prolonge la v6 validée.
- **B. Soir de match** (`B-soir-de-match.html`) : habillage télé, diagonales, bandeau « Finaliste », chiffres énormes ; le plus spectaculaire, mais densité proche de la v4 rejetée.
- **C. Le Vestiaire** (`C-vestiaire.html`) : casiers au numéro de maillot pour les deux joueurs, tableau noir pour le rang, mots du coach sur papier ; le plus chaleureux et mémorable.
- **Recommandation : C pour la cérémonie, avec le classement net de A** (une seule chose crie : le casier du meilleur joueur). Perdu : le côté télé de B. Si Léo veut le plus sûr à construire : A.
- **Données (moteur)** : `native/engine/season-recap.cjs` fournit déjà rang/verdict, bilan, forme, classement, meilleur joueur, jeunes lancés, objectifs du conseil (atteints ou non), trophées, contrats, retraites, notes et citations ; `club-palmares.cjs` pour l'historique des titres.
- **Manque** : révélation = à dériver de `youth.launched` (le moteur ne la nomme pas) ; arrivées du 1er juillet (aucune liste avant le mercato) ; aperçu saison suivante (premier match, objectif du conseil, masse salariale) ; « premier trophée en 3 ans » et la série des 10 derniers matchs à calculer depuis l'historique.
- Rien n'est branché dans Godot ; polices de repli dans les captures (Barlow Condensed/DM Sans non installées ici).
