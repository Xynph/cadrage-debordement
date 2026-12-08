# La liste européenne dans l’effectif natif

Le bouton **Préparer l’Europe** ouvre la page « Préparation Europe » (`ui/immersive08/europe_canvas.gd`) pour les clubs engagés en Champions Cup ou au Challenge européen. L’entrée n’existe que si `model.epcrPreparation` est un objet.

- Neuf colonnes par poste, un besoin conseillé par colonne (6, 3, 6, 7, 3, 3, 5, 5, 4 = 42) ; un clic inscrit ou retire un joueur, **Avis du staff** donne à un poste le choix de la proposition sans jamais toucher aux autres postes (faute de places, les meilleurs entrent, pastille « 42 max »), **Proposition du staff** à toute la liste (dix premières lignes au moins). Le 43e clic est refusé.
- Chaque carte montre le niveau et le potentiel estimés par le staff (une seule note) ; le bouton **i** (ou la touche I) ouvre la fiche.
- À l’ouverture : le brouillon en cours (il survit à la sortie de la page), sinon la liste validée, sinon la proposition du staff.
- **Valider la liste** envoie `epcr_validate` (`registeredIds`, `competitionId`). Une liste refusée n’est pas enregistrée, la raison tient dans la pastille à côté du bouton (« Rendez-vous en attente » tant qu’un rendez-vous obligatoire du club attend). Une modification remet la liste « à valider ».
- Aucun défilement à 1280×720, 1920×1080 et 2560×1440.

La liste ne change ni la composition ni les matchs. Voir [le contrat moteur](epcr-preparation-native.md).

## Vérification

`node --test tests/godot-epcr-preparation.cjs` (profil jetable, vrai worker). Captures : poser `CD_EUROPE_CAPTURES=<dossier>`.
