# UX Spec : Presse

Décisions de Léo du 19/11/2026 intégrées : densité « Football Manager » (corps ~13 px, tableaux 12-13 px, en-têtes 11-12 px, jamais sous 11 px à 1080p ; lignes de tableau 24-26 px ; échelle d'interface 90/100/115/130 %) ; règle unique d'Échap (ferme la fenêtre, sinon retour de fiche/sous-écran, sinon menu pause) et bouton « Menu » visible dans la coque.

> **Décision du créateur 29/11/2026** : plus de conférence de presse. L'écran Presse garde Journal, Historique et Portraits (lecture) ; les interviews arrivent par le courrier de la Réception. Tout ce que ce document dit de l'onglet Conférence, des invitations, de la salle de presse, des questions/réponses, de la bascule « Conférences ordinaires » et de « Préparer la conférence » est **retiré** (conservé ci-dessous pour mémoire, marqué « Retiré le 29/11/2026 »).
>
> **Statut** : En conception (brouillon autonome, rigueur `minimal`)
> **Auteur** : ux-designer (CCGS)
> **Dernière mise à jour** : 19/11/2026
> **Phase du parcours** : 1.2 Semaine type (après un match), 1.4 Fin de saison
> **Identifiant** : `PressCanvas` (`ui/immersive08/press_canvas.gd`, nœud `CarnetPresse`)
> **Plateforme** : PC Windows, souris + clavier, 1280×720 à 2560×1440
> **Palier d'accessibilité** : Standard
> **Entrées liées** : `player-journey.md` (écran 06), `interaction-patterns.md` (N2, E1, E2, F3, F8), `accessibility-requirements.md` (T1, C1, D6, K1, M6, S2)
> **Écrans liés** : `05-reception.md`, Classements, Calendrier, Rivalités, Après-match
> **Sans style visuel** : couleurs et polices relèvent du directeur artistique.

## 1. But

- **Joueur** : lire ce que la presse écrit de son club ; relire les déclarations déjà conservées.
- **Jeu** : conserver et montrer en lecture l'historique et les portraits déjà enregistrés (plus de saisie de réponses).
- **Émotion visée** : se sentir regardé ; aucune alarme gratuite.

## 2. Ce qu'il doit voir en 5 secondes

1. **Principal** : le journal du jour (titres).
2. **Secondaires (2)** : les indicateurs de relation à la presse (Médias, Supporters, Pression) ; la mémoire des échanges (déclarations conservées).
3. **Le reste** : historique, portraits et relations (lecture).

> Retiré le 29/11/2026 : l'état « Conférence ouverte / Aucune conférence prévue » et le bouton « Préparer la conférence » (ancien point principal), ainsi que le réglage « Conférences ordinaires ».

## 3. Navigation

```
Rail > Presse (entrée à confirmer à l'écran ; accès aussi depuis Bureau)
  └── PRESSE  <-- cet écran
        ├── Onglet Journal (défaut)
        ├── Onglet Historique (déclarations archivées, lecture)
        └── Onglet Portraits (journalistes et relations, lecture)
```

Onglets : les trois sont dans l'écran (motif N2 : un seul jeu d'onglets). Sorties : Échap ferme d'abord la fenêtre ou la fiche ouverte ; sinon menu pause, comme sur tout écran racine (règle unique décidée par Léo le 19/11/2026, alignée sur 04 et 05 ; bouton « Menu » de la coque en plus) ; Alt ← revient à l'écran précédent.

Entrées : Bureau, rail (entrée « Presse » de la coque ; emplacement exact à confirmer à l'écran). Les interviews de presse (article, rumeur, critique, une de derby) arrivent comme courriers de la Réception, sans écran dédié.

> Retiré le 29/11/2026 : l'entrée par le courrier de presse (« Ouvrir la conférence », « Revenir au courrier »), l'entrée depuis l'Après-match et l'onglet Conférence.

## 4. Wireframe 1280×720 (onglet Journal)

```
+------+-------------------------------------------------------------------------------------+
|rail  | <- ->  [Rechercher...]                                    [19 SEPT. 2026] [Continuer]|
|      +-------------------------------------------------------------------------------------+
|      | LA VOIX DU CLUB · Troisième Mi-Temps.   Alder Fen XV · Saison 2026-2027 · Semaine 5 |
|      | Médias 35/100 ▮▮▯  Supporters 41/100 ▮▮▯  Pression 6/100 ▮▯▯                       |
|      | [● Journal] [Historique] [Portraits]                                                |
|      +--------------------------------------------------+---------------------------------+
|      | LE JOURNAL SPORTIF         [Division v]          | MÉMOIRE DES ÉCHANGES            |
|      | {faits du terrain}  titre du jour                |  15 déclarations · 4 journalistes|
|      |  Les résultats conservés                         | [Historique] [Portraits]        |
|      |  résumé du dernier tour (2 lignes)               |                                 |
|      |  Aucun résultat : « Le premier coup d'envoi      |                                 |
|      |  ouvrira le journal. »                           |                                 |
|      |                                                  |                                 |
|      |  Classement : [voir Classements ->]              |                                 |
+------+--------------------------------------------------+---------------------------------+
| Sauvegarde auto · dernière 19/09           Espace Suite · 1-9 · Échap Menu · Ctrl F · F1   |
+-----------------------------------------------------------------------------------------------+
```

## 5. Blocs de contenu et données exactes

| Bloc | Contenu | Source |
|---|---|---|
| Titre | « LA VOIX DU CLUB », « Troisième Mi-Temps. », club · saison · semaine | carrière |
| Indicateurs | **Médias**, **Supporters**, **Pression** : `n / 100` avec barre, mot de seuil (« faible », « sous tension ») | `mediaTrust`, supporters, `boardPressure` |
| Onglets | Journal, Historique, Portraits | existants |
| Journal | sélecteur de division ; un titre du jour (« Les faits du terrain ») ; « Les résultats conservés » ; titres de presse | `press_view` |
| Mémoire des échanges | « n déclaration(s) conservée(s) », « n journaliste(s) », textes d'aide (lecture des données déjà enregistrées) | `history`, `people` |

> Retiré le 29/11/2026 : les blocs « Salle de presse » (état de la conférence, questions à préparer, brouillon, bouton « Préparer la conférence ») et « Politique » (« Conférences ordinaires » : « Y aller » / « Envoyer l'adjoint »).

## 6. Actions et raccourcis

| Entrée | Effet |
|---|---|
| Onglets : Tab + flèches ← →, Entrée | changent d'onglet (**ajouter** : Ctrl+Tab ou chiffres 1-3 quand le focus est dans la zone) |
| Espace, 1-9, Ctrl K/F, F1 | globaux (N5) |
| Échap | revient en arrière (menu pause sur écran racine) |

> Retiré le 29/11/2026 : « Préparer la conférence », les réponses de conférence (cinq tons, brouillon, « Publier mes réponses »), « Laisser Gabi répondre », le réglage « Y aller » / « Envoyer l'adjoint » et la confirmation du brouillon perdu à Échap.

### Contenu des onglets (relevé dans `press_view.gd`)

> Retiré le 29/11/2026 : l'onglet **Conférence** (« Retour de la dernière conférence », blocs « QUESTION 01 »…, réponses, « Publier mes réponses », « Laisser Gabi répondre »).

- **Historique** : une entrée par déclaration déjà conservée (conférences passées), la plus récente d'abord (saison, semaine, club, journaliste, question, réponse), en lecture seule ; vide : « Tu n'as encore publié aucune conférence. » (à reformuler, plus aucune conférence n'est tenue) ; anciennes entrées sans texte : « …non conservé ».
- **Portraits** (nom interne « Relations », `press_people_view.gd`) : phrase d'intro (« Tes relations avec les journalistes te suivent… ») ; liste de journalistes (badge, nom, titre de presse), détail du journaliste choisi : style d'entretien, spécialités, relation `± n / 100` avec libellé et nombre d'échanges, explication de l'échelle (−100 à +100), « Les trois derniers échanges » (saison, semaine, club, ton, variation) ; vide : « Aucun journaliste disponible. » ; sans échange : « Aucun échange individuel conservé… ». La relation doit s'écrire en mot **et** en nombre (pas de couleur seule, D6).

## 7. États

| État | Déclencheur | Comportement |
|---|---|---|
| Journal vide (début de saison) | aucun match | « Aucun résultat enregistré. Le premier coup d'envoi ouvrira le journal. » (conserver) |
| Journal indisponible | pas de carrière | « Journal indisponible : crée une carrière pour l'ouvrir. » (formulation du code à revoir) |
| Indicateur bas / haut | seuils | repère de seuil + mot (D6) |
| Attente moteur | `app.waiting` | bouton « … » avec raison |
| Erreur | commande refusée | avis qui dit quoi faire |

> Retiré le 29/11/2026 : les états « Conférence ouverte », « Conférence indisponible », « Brouillon » et « Conférence tenue ».

## 8. Accessibilité

- **Texte** : corps ~13 px, titres de journal ≥ 13 px, classement/tableau 12-13 px (T1) ; pas de troncature d'un titre de presse (T5).
- **Contraste** : texte sur la grande photo du bandeau : aplat derrière le titre et les indicateurs (C5).
- **Couleur** : indicateurs avec chiffre `n / 100` + mot de seuil + barre (D1, D6).
- **Clavier** : ordre : rail, onglets, panneau principal, mémoire (K1) ; focus d'arrivée sur le premier titre (K8). (Retiré le 29/11/2026 : salle de presse, réglage, focus sur « Préparer la conférence ».)
- **Mouvement** : aucun défilement automatique du journal (M6).
- **Gabi** : conseil de presse en texte, pas seulement audio (S2).
- **Cognitif** : 3 indicateurs au lieu de 5 ; 3 onglets.
- **Cibles** : onglets ≥ 28 px de haut (K6).

## 9. Ce qu'on retire ou déplace par rapport à l'écran actuel

| Élément actuel | Décision | Raison |
|---|---|---|
| Indicateurs **Moral** et **Direction** (confiance du conseil) dans l'en-tête | **Déplacer** vers le Bureau (déjà présents) | ce ne sont pas des signaux de presse |
| Grande photo d'un homme en veste (bandeau) | **Réduire** ; garder en fond derrière un aplat | décorative ; prend 25 % de la hauteur ; contraste du titre |
| « Classement actuel » à 13 lignes dans le Journal | **Retirer**, remplacer par un lien « Voir le classement » | doublon de Classements, noie les titres |
| Liens « Classements », « Calendrier », « Rivalités » dans l'en-tête | **Retirer** | navigation du rail (Compétitions) |
| Panneau « Mémoire des échanges » à côté de « La salle de presse » | **Fusionner** dans la salle de presse sur deux lignes | deux cartes pour un même sujet |
| Visage de Gabi tronqué dans la barre haute (« lers BICKERSTAFF (66) et Blake OLLERE ») | **Retirer sur cet écran** | texte coupé, noms réels apparents à vérifier |

> Retiré le 29/11/2026 (lignes devenues sans objet avec la fin de la conférence) : déplacement du réglage « Conférences ordinaires », photos de « La salle de presse », reformulation de « Conférence indisponible ».

Déviation aux motifs : N2 (un seul jeu d'onglets avec raccourci), F3 (valeur numérique + seuil), F8 (vide avec explication de la suite).

## 10. Critères d'acceptation

- [ ] 3 indicateurs seulement ; chacun avec `n / 100` et un mot de seuil.
- [ ] Aucun classement complet dans le Journal ; lien « Voir le classement ».
- [ ] Navigation entre onglets au clavier ; l'onglet actif porte un état sélectionné.
- [ ] Aucun texte < 12 px ; contraste du titre sur photo ≥ 4,5:1.
- [ ] Journal vide au début de saison affiche son message sans carte vide.

## 11. Questions ouvertes

| Question | Propriétaire | Statut |
|---|---|---|
| Contenu des onglets Historique et Portraits relevé dans le code (§6) ; rendu à capturer | ux-designer | relevé, capture à faire |
| Échap sur écran racine (Presse comprise) : menu pause ou rien ? | Léo | **Résolue le 19/11/2026** : menu pause, plus bouton « Menu » dans la coque |
| Les captures nomment des journalistes et joueurs apparemment réels : pack actif ? | Léo / data | à vérifier |

> Retiré le 29/11/2026 : questions sur le circuit d'ouverture de la conférence, la publication en deux temps, l'échéance d'une conférence et le coût de « Envoyer l'adjoint » (sans objet).

## 12. Compléments de revue (ux-review, 19/11/2026)

### Événements émis
| Action du joueur | Événement / commande |
|---|---|
| Changer d'onglet, Division, Voir le classement | état d'interface ou navigation : aucun événement moteur |

> Retiré le 29/11/2026 : les commandes `press_conference`, `press_delegate` et `press_policy` (publier, laisser Gabi répondre, Y aller / Envoyer l'adjoint) et le brouillon `press_draft_choices`.

### Transitions et animations
- Changement d'onglet : contenu remplacé sans animation (instantané) ; fondu de 0,12 s au plus, instantané sous « Mouvement réduit » (M1) ou « Transitions : Aucune » (M2).
- Aucun défilement automatique (M6).

### Contrôle d'entrée (souris + clavier ; manette hors périmètre)
- [x] Onglets, réponses, boutons atteignables au clavier (Tab, flèches, Entrée, Espace) ; ordre de focus défini (§8).
- [x] Tout faisable à la souris ; onglets et boutons ≥ 28 px.
- [x] Aucun glisser ; aucune limite de temps.

### Localisation (français seul ; limites pour +40 %)
| Élément | Max. actuel | Prévoir |
|---|---|---|
| Onglet | 10 caractères (« Historique ») | 14 |
| Libellé d'indicateur | 10 caractères (« Supporters ») | 14 |
| Titre de presse | 2 lignes de 60 caractères | 3 lignes |

> Retiré le 29/11/2026 : limites du texte de question, du libellé de réponse, du bouton « Préparer la conférence » et de « Envoyer l'adjoint ».

### Critères supplémentaires
- [ ] L'écran Presse est affiché ≤ 500 ms après navigation.
- [ ] Rendu vérifié à 1280×720, 1920×1080, 2560×1440 et 21:9, y compris à 130 % de taille de texte.

## 13. Intégration de la direction artistique (étape 3, 19/11/2026)

> Retiré le 29/11/2026 : dans ce paragraphe, tout ce qui touche à la conférence (barre « conférence tenue », « La salle de presse », réglage des conférences ordinaires, onglet Conférence, « Préparer la conférence », « Publier mes réponses », choix de réponse en place, salle de presse contextuelle). Restent valables : « Ton image », mémoire des échanges, onglets Journal / Historique / Portraits, coupure de journal, liens, boutons `style_bouton_lien`.

Choix de Léo : **variante 3 · Synthèse à gauche**. Emprunts : la **barre pleine largeur de la variante 2** (état « conférence tenue » : titre, variations Moral / Direction / Médias / Supporters / Pression avant → après, « Consulter le compte rendu ») ; la **pression en verdict à trois paliers** (CALME / SOUS TENSION / TEMPÊTE : mot + symbole + barre segmentée + chiffre, jamais la couleur seule).

- Colonne de gauche : « Ton image » (Médias, Supporters : `n / 100` + mot + barre ; Pression : verdict) ; « La salle de presse » (état, questions / brouillon, un seul bouton ivoire plein, mémoire des échanges, réglage des conférences ordinaires avec coche) ; en état « conférence tenue », la salle de presse laisse sa place à la barre et la colonne ne garde que la mémoire et le réglage.
- Droite : onglets Journal / Conférence / Historique / Portraits (même jeu d'onglets, contenu monté à la demande), sélecteur de division sur l'onglet Journal (menu déroulant, seule exception).
- Journal : coupure de journal ivoire (document `papier`) dérivée du vrai résultat choisi (score, compétition, phase, rang au classement) ; tableau des résultats (24 px) ; indisponibilités ; « Voir le classement ». Aucun titre de presse inventé : la rubrique « Ce qu'on dit du club » de la maquette est omise faute de donnée.
- Liens : club → fiche club ; joueur → fiche complète, mini-fiche au survol ; journaliste → ses Portraits ; score → la coupure ; déclaration / échange → son détail dans Historique ; question/réponse → choix en place (cases à cocher + coche écrite).
- Aucune petite fenêtre : choix de réponse en place, détails en sous-vue de l'onglet. La salle de presse contextuelle (`ui/contextual/press_room_view.gd`) est inchangée.
- Boutons : `style_bouton_lien` (actions secondaires), `style_bouton_ivoire_plein` (« Préparer la conférence » ; « Publier mes réponses » le remplace dans l'onglet Conférence). Aucun or.