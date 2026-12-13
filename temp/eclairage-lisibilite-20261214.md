# Éclairage lisibilité — textes sous 11 px, coupés, débordants (1280×720)

Repérage seulement, aucune correction. Méthode : tour des écrans du vrai Godot 4.7.2 (copie locale de
`tools/ecrans-filmes/visite.gd`, hors dépôt) en 1280×720, carrière Monde de test (club 102, jour de match). Ajout : taille
réellement rendue = taille de police × échelle globale du nœud. 115 écrans visités sur ~150 ; le tour s'arrête sur une
erreur de l'outil (`visite.gd:1433`, « previously freed » : un nœud libéré pendant `stabiliser`), les ~35 derniers
écrans (presse, conférence, négociation fin de liste) et le direct du Match ne sont pas couverts.
« Coupé » = texte plus large que sa place ; je précise si les points de suspension sont posés (le tour ne le distingue pas).
Déjà gardé par des tests (ne pas refaire) : Bureau et Centre (≥ 12 px, `godot-bureau-c2`, `godot-centre-*`), Carrière
(`godot-carriere-mobilite`), Composition (`godot-composition.gd:832`, seuil 11,4 — trop bas, voir n° 1), coque
(`godot-coque-commune.gd:458`, ≥ 11,9 sur les étiquettes de la coque seulement).

Le plancher de 12 px est tenu par `Outils._fpx` dans la coque ; tout texte qui pose sa propre taille (`maxi(11, …)`,
`font_px`) lui échappe, puis l'échelle 0,977 de 720p le ramène à 10,7 px.

## Constats (classés par valeur pour le joueur)

1. **Code santé « RSQ / BLE » à 10,7 px, partout** — `native/godot/ui/pastilles_sante.gd:125`
   (`maxi(11, C.px(17))`). Valeur : 10,7 px réels sur chaque ligne de l'Effectif, de la Composition (25 pastilles par
   écran), des onglets Tactique et de la mini-fiche : l'info santé la plus lue du jeu est sous le seuil.
   Correctif : plancher `_fpx`-like (`ceili(12 / facteur_coque)`) au lieu de 11. Taille : petit.
2. **Seuil du test Composition trop bas** — `tests/godot-composition.gd:832` (`taille < 11.4`). Le test laisse passer
   10,7 px parce qu'il lit la taille déclarée, pas la taille rendue (échelle globale ignorée). Correctif : mesurer
   `font_size × get_global_transform_with_canvas().get_scale().y ≥ 11,9`, comme `godot-bureau-c2.gd:110`. Petit.
3. **Effectif · onglet Contrats : noms et postes tronqués** — `native/godot/ui/contract_review.gd:56` (cellule nom, 133 px
   à taille 18) et colonne poste (90 px) ; en-têtes « ÂGE ↕ » (33 px), « SALAIRE /SEM. ↕ » (77 px). Effet : « Piers
   BICKERSTAFF », « Blake OLLERENSHAW », « Deuxième ligne », « Pilier gauche », « Demi de mêlée » sortent de leur cellule
   (points de suspension posés, `contract_review_corps.gd:271`, mais le poste est une info clé). Correctif : élargir la
   colonne poste à ≥ 110 px (prise sur la colonne nom, ou sigle de poste) et raccourcir « SALAIRE /SEM. ». Moyen.
4. **Match · carte adversaire, « joueurs à surveiller »** — `native/godot/ui/immersive08/match_avant_adversaire.gd:23-40`
   (ligne HBox, nom + « demi de mêlée · titulaire probable »), 119–139 px de large. Effet : la précision « titulaire
   probable » est coupée sur chaque ligne ; en plus la phrase est redondante avec la pastille « Probable » du plan
   (ligne 199). Correctif : ne garder que le poste (retirer « titulaire probable » ligne 138). Petit.
5. **Mini-fiche joueur (survol de l'Effectif) : qualités et familles coupées** — `native/godot/ui/immersive08/mini_fiche.gd`
   (nœuds `MiniFicheAttributFamille0-3`, étiquettes de qualités de 72 px). Effet : « Passe après contact », « Maniement du
   ballon », « Nettoyage de ruck », « Technique de mêlée », « Soutien en touche » et les quatre titres de famille
   (« BALLON ET JEU AU PIED »…) dépassent 72–75 px. À confirmer : points de suspension non vérifiés. Règle de Léo (pas de
   bulle au survol) : vérifier que cette mini-fiche est bien celle en place fixe, pas une bulle. Correctif : colonnes
   de 4 → 3 ou libellés courts de la banque de qualités. Moyen.
6. **Comparateur / radar : noms de joueurs coupés** — `native/godot/ui/immersive08/comparateur_canvas.gd:227-231` (bouton de
   choix 93 px, points de suspension posés). « Alasdair MCCULLOCH · Numéro 8 » : le poste (qui distingue deux
   homonymes de poste) disparaît. Correctif : largeur du sélecteur ≥ 150 px ou poste sur une 2ᵉ ligne. Petit.
7. **Entraînement : bouton « Recopier la semaine d'avant » coupé** — `native/godot/ui/immersive08/training_calendrier.gd:213`
   (texte à deux lignes `\n` dans un bouton de hauteur fixe, détecté sur Semaine et Mois). Effet : la 2ᵉ ligne
   « semaine d'avant » est rognée. Correctif : texte court « Recopier la semaine » sur une ligne ou bouton plus haut. Petit.
8. **Sélections : noms de compétitions internationales coupés** — `native/godot/ui/selections_vue.gd:615` (liens de la
   frise, 161 px) : « Coupe des Nations émergentes », « Championnat des Hémisphères ». Un correctif sur le même écran
   existe déjà (PR #1828, nom sous 11 px) mais la largeur reste courte. Correctif : libellé court en données
   (« Nations émergentes ») ou deux lignes. Petit.
9. **Classements · archives et « Dans le monde »** — `native/godot/ui/immersive08/competition_archives.gd:563` et
   `competition_classement.gd:167` (menu de division 176 px : « Accession anglaise · ma compétition ») ;
   `native/godot/ui/immersive08/dans_le_monde.gd:311` (« Bordeaux Estuaire Rugby », « Colomiers Aussonnelle XV » dans
   104 px). Correctif : nom court du club (champ existant) dans les colonnes étroites. Petit.
10. **Fiche joueur · progression et Tactique** — `ProgressionCourbeCarte` (« Technique de mêlée », 105 px, fiche joueur),
    `tactics_onglets.gd:438` (`TacticsTabFormeNom`, « B. Ollerenshaw » dans 73 px, onglet Entraînement), Fiche club
    `ClubSheetPalmaresDetail` (palmarès sur une ligne). Mêmes causes : colonne trop étroite pour les noms longs.
    Correctif : élargir ou abréger à la source. Petit à moyen.

## Pas coupé mais à noter
- Poignée « ⋮⋮ » de la tactique Finisseurs (10 px de large) : faux positif, rien à faire.
- Négociation : `PlayerSaleReason` (phrase de 333 px coupée) : phrase explicative, à supprimer plutôt qu'à agrandir
  (règle « pas de phrase explicative à l'écran »).

## Reste à faire (non couvert)
- Direct du Match (Godot 3D) et les ~35 derniers écrans du tour (presse, conférence, négociation).
- Corriger `visite.gd` : ligne 1433 (nœud libéré) et ajouter la mesure de taille rendue au rapport (ce que j'ai fait
  dans une copie hors dépôt) — petit chantier outil, utile pour garder ce contrôle en continu.

Mesure : textes sous 10,95 px — 25 pastilles santé par écran (Composition, Tactique), 8 en mini-fiche et flèches
d'effectif, 7 sur l'Effectif : tous à 10,7 px, tous de la même cause (n° 1). Aucun autre texte sous 11 px sur les
115 écrans visités.

Réglage utilisé : Sonnet 5.5. Suite conseillée : Sonnet 5.5 `medium` pour n° 1, 2, 4, 6, 7 (un seul lot) ; Opus 5.5
`medium` pour n° 3 et 5 (mise en page de colonnes).
