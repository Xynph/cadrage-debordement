# Alerte précoce « Effectif au 1er juillet » — 3 maquettes (14/12/2026)
Maquettes HTML 1280×720 (contrôlées aussi à 1920×1080), données inventées, aucun code de jeu. Aperçu : `apercu.png`.
- **A** (`A-arret-continuer.html`) : arrêt « Continuer » dédié, comme « Effectif trop juste » : 38 → 31, les 7 partants, postes en trou, espoirs prêts.
- **B** (`B-bandeau-bureau.html`) : bandeau en tête du Bureau, jamais bloquant ; « Plus tard » le replie.
- **C** (`C-colonne-effectif.html`) : onglet « Après le 1er juillet » dans l'Effectif (colonne Reste / Part, « Prolonger » sur la ligne).
**Recommandation : A pour l'alerte, C pour la suite.** A seul sait arrêter un manager qui avance sans lire ; B se rate (Bureau non ouvert) ; C est l'outil de travail mais pas une alerte. « Voir l'effectif projeté » (A) ouvre C : une seule source d'information.
**Quand** : 1re alerte 6 semaines avant le 1er juillet (mi-mai : retraites connues depuis janvier, fenêtre des mutations ouverte), rappel 2 semaines avant, **seulement s'il reste un trou** (poste sous le seuil) ; rien si l'effectif prévu tient.
**Sans harceler** : une fois par palier, jamais deux jours de suite ; « Plus tard » fait taire jusqu'au rappel ; muette si la liste n'a pas changé depuis la dernière vue ; seuil réglable dans les données (ex. effectif prévu < 33).
**Données** — existe : `contractEnd`, prolongation en négociation (`renewal.negotiation`), ventes en attente, espoirs du centre (`ui/immersive08/planificateur.gd` `projection(model, 1)`, par poste), retraites annoncées dès janvier (`dev.annonceRetraite`, `calAnnoncesRetraite`), pré-contrats signés au départ ; arrêts de « Continuer » par type (`continuer-arrets.json`, `action_obligatoire.gd`).
**Manque** : total projeté au 1er juillet et trous par poste calculés côté moteur à la date de l'alerte ; la projection du Planificateur ignore `retireAge` (ne retire pas les retraites non annoncées) ; aucun type d'arrêt « effectif projeté » (déclencheur hebdomadaire, palier, mémoire du « Plus tard ») ; « espoir prêt » = règle du Planificateur à réutiliser.
Notes en lettres, aucun chiffre caché ni phrase explicative ; ▲ trou, ◆ juste, ● couvert (forme + couleur).
