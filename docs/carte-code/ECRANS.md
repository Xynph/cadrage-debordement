# Carte des écrans (chemins sous `native/godot/`)
Usage : 1. ce fichier ; 2. `node scripts/carte-code.cjs <fichier>` (func + lignes) ou `--cherche <motif>` ; 3. Read avec offset/limit sur la plage.
Numéros de ligne approximatifs (au 24/11/2026) : relancer carte-code.cjs avant de s'y fier.

## Navigation et coque
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Coque : état, noms publics (façades) | `main.gd` (NAV_CHAPTERS ~L59, variables ~L67) | façades d'une ligne vers les modules `main_*.gd` |
| Routes, historique | `main_navigation.gd` | `navigate` L9 (façade `main.gd` `_navigate`) |
| Rendu d'un écran, rail, en-tête | `main_rendu.gd` | `render_screen` L37, `build_sidebar` L271, `update_live_bar` L343 |
| Bouton principal « Continuer » (libellé fixe, état en pastille, jamais de destination) | `main_navigation.gd`, `ui/career_progression.gd` | `primary_text`, `continue_block`, `primary_action` |
| Courriers obligatoires : bouton rouge « ACTION À FAIRE » à la place de Continuer, avance bloquée (un type = une ligne dans `TYPES` + une branche de `_trouver`) | `ui/action_obligatoire.gd`, `ui/immersive08/shell_barre.gd` | `en_attente`, `ouvrir`, `_habiller_action` |
| Où arrive « Continuer » après une avance ordinaire (table des destinations, nouveautés, graine, mémoire) | `ui/continuer_arrivee.gd` | `DESTINATIONS`, `choisir`, `arrivee` (appelée par `main_moteur.gd` `receive`) |
| Commandes et réponses du moteur | `main_moteur.gd` | `receive` L23, `send_command` L161, `failed` L290, `live_tick` L354 |
| Panneau d'attente, ligne d'état | `main_etat.gd` | `command_wait_context` L109, `settled_status_text` L170 |
| Démarrage de la coque | `main_demarrage.gd` | `ready` L14 |
| Coque : fichier principal (consts, `render`, mise à l'échelle, choix de la page, fonds d'écran, passerelles publiques) ← ses morceaux ci-dessous | `ui/immersive08/shell.gd` | `render` L90, `_dedicated_page` L327, `fond_ecran` L486 |
| Coque : briques (aplat, pictogramme, bouton, étiquette, touche, plancher de texte) | `ui/immersive08/shell_outils.gd` | `_shell_button` L115, `_label` L140, `_picto` L170 |
| Coque : rail de gauche (en-tête du club, entrées, pied : Carrière, Réglages, sauvegarde) | `ui/immersive08/shell_rail.gd` | `_sidebar` L47, `_rail_header` L103, `_rail_dock` L234 |
| Coque : sauvegarde et barre haute (fil d'Ariane, recherche, date, Gabi, Continuer) | `ui/immersive08/shell_barre.gd` | `_topbar` L68, `date_caption` L216, `sync_continue` L394 |
| Coque : en-tête de page, onglets, pied de page, ligne d'état | `ui/immersive08/shell_entete.gd` | `_heading` L43, `onglet` L136, `_footer` L162 |
| Page par route | `ui/immersive08/shell.gd` | `_existing_page` L414 (match sur `app.route`) |
| Raccourcis clavier | `ui/navigation_controller.gd`, `ui/raccourcis_clavier.gd` | `handle_shortcut` |
| Menu pause, réglages | `ui/preferences_dialog.gd`, `main_dialogues.gd` | `pause_menu` L60, `confirm` L39, `file_selected` L96 |
| Recherche (Ctrl K) | `ui/immersive08/search_canvas.gd` | `build` L17 |
| Calendrier du mois | `ui/immersive08/training_mois.gd`, `calendar_agenda.gd` | `ouvrir` L75 |

## Bureau, réception
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Bureau (dessiné) | `ui/immersive08/office_canvas.gd` (fichier public : `build`, `_titree`, redéfinitions des statiques lus ailleurs : `noms_cliquables`, `message_ids`, `open_message`, `short_rows`…), `office.gd` | `build` L29 / `office.gd` L278 |
| · socle du Bureau | `ui/immersive08/office_socle.gd` (préloads, constantes, plaque, titre, liens, zones cliquables, pastilles, noms de joueurs cliquables, `short_rows`) | chaîne d'héritage socle ← affiche ← priorités et groupe ← rangée du bas ← canvas |
| · Affiche du prochain match | `ui/immersive08/office_affiche.gd` | `_fixture`, `_prochain`, `_face_a_face`, `_sans_prochain`, `_live_content`, `compte_a_rebours` |
| · Priorités, objectif, état du groupe | `ui/immersive08/office_priorites_groupe.gd` | `_priorities`, `_objectif`, `_group`, `_exemple_surveille`, `_blesses`, `objective_status` |
| · Classement court, courrier, prochains matchs | `ui/immersive08/office_rangee_basse.gd` | `_standings`, `_zone_legend`, `_journal`, `message_ids`, `_timeline`, `_dernier_resultat` (dernier score cliquable) |
| Gabi adjoint (bandeau, bulle, Bureau) : fichier public (contexte : moments clés, première visite, humeur, alertes ; `_process`, `refresh`) | `ui/immersive08/coach_canvas.gd` ← sa chaîne ci-dessous (`coach_guide.gd` ← socle ← bulle ← bandeau ← bureau ← canvas) | `consider_context` L20, `_process` L275 |
| Gabi : socle (consts, état, portraits, habillage des boutons, placement portrait/voile/bulle, fil de la remarque, indice, petites classes de dessin) | `ui/immersive08/coach_socle.gd` | `_maj_remarque` L249, `_layout_bulle` L324, `_position_libre` L403 |
| Gabi : bulle qui descend du bandeau (construction, affichage, fermeture, « Suivre le conseil ») | `ui/immersive08/coach_bulle.gd` | `_build_adjoint` L16, `_montrer` L87, `suivre_conseil` L200 |
| Gabi : bandeau du haut (pose, clic) et règles de parole (bulle ou indice) | `ui/immersive08/coach_bandeau.gd` | `installer_bandeau` L11, `_clic_bandeau` L151, `_dans_le_bandeau` L185 |
| Gabi : chez lui au Bureau (zone en pied, carnet, premiers pas) | `ui/immersive08/coach_bureau.gd` | `installer_bureau` L11, `carte_premiers_pas` L148 |
| Réception (courrier) : fichier principal (états, ordre des courriers, `build`, `heading`, consts) | `ui/immersive08/reception_canvas.gd` ← ses morceaux ci-dessous | `build` ~L470 |
| Réception : liste de gauche (filtres, jours, ligne d'un courrier) | `ui/immersive08/reception_liste.gd` | `_list_filters`, `_list`, `_row` |
| Réception : lettre ouverte (texte à liens, fil de lecture, mesures) | `ui/immersive08/reception_lettre.gd` | `_detail`, `_letter`, `entities` |
| Réception : coupure de presse et infirmerie | `ui/immersive08/reception_coupure_infirmerie.gd` | `_clipping`, `_infirmary`, `infirmary_rows` |
| Réception : panneau « Concerné » et pièces jointes | `ui/immersive08/reception_concerne.gd` | `_concerned_row`, `_attachments` |
| Réception : cartes d'action (réponses, ouvertures, convocation de presse ; lot 5 : bouton « Le recevoir » / « Reprendre l’entretien » d'un courrier où il demande à te voir, qui ouvre le panneau de conversation ; « Le recevoir tout de suite » du cadre et « S'expliquer en tête à tête » de la promesse rompue retirés des tuiles par `ui/club_mail.gd` `_sans_recevoir_ancien` (`TETE_A_TETE`) quand l'entretien est possible) | `ui/immersive08/reception_reponses.gd` | `_actions`, `_recevoir` |
| Réception : tuiles de réponse, statuts de lecture | `ui/immersive08/reception_messages.gd`, `reception_reading.gd` | `bande`, `status` |
| Réception : mémoire lu / favori / archivé entre deux lancements (fichier `reception-marques.json` du profil) | `ui/immersive08/reception_memoire.gd` | `recevoir`, `enregistrer`, `cle` |
| Réception : haut de la lettre (visage de l’expéditeur, pastille de famille, bandeau du joueur et ses faits, « À son poste ») | `ui/immersive08/reception_lettre_haut.gd` | `visage_expediteur`, `pastille_famille`, `bandeau_joueur`, `faits`, `a_son_poste` |
| Fenêtre TRAITEMENT de Continuer (horloge, 14 jours, fil des événements avec filtres, « Arrêter »/Espace, croix, réouverture par le bouton TRAITEMENT de la barre) | `ui/continue_progress.gd`, `ui/barre_temps.gd`, `main_navigation.gd`, `main_demarrage.gd` | `begin`, `advance_to`, `heure`, `arreter`, `request_stop`, `rouvrir`, `finish`, `service` ; `primary_action` ; `ouvrir_depuis_traitement` (clic sur une ligne du fil) |
| Visage d'un courrier (médical : joueur concerné ou médecin ; joueur qui signe), règle commune Réception, Bureau et fenêtre TRAITEMENT | `ui/immersive08/expediteur_courrier.gd` | `visage`, `poser` |
| Compte rendu de match (carte) | `ui/immersive08/compte_rendu_carte.gd` | `carte` L28 |
| Conférence de presse (plein écran obligatoire, ouverte seulement depuis son courrier) | `ui/contextual/press_room_view.gd`, `ui/immersive08/conference_presse.gd`, `compte_rendu_presse.gd` | `director.gd` `postmatch_press` / `main_navigation.gd` `open_press_invitation` |

## Équipe
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Effectif › Planificateur (maquette du 07/12 : XV sur le terrain, profondeur en visages ; poste choisi et 3 saisons à droite, petite fenêtre sous 1600 px) | `ui/immersive08/planificateur.gd` (données, entrée `construire`, saisons et totaux), `planificateur_terrain.gd` (terrain), `planificateur_poste.gd` (liste du poste, 3 saisons, fenêtre) ; en-tête resserré dans `squad_entete.gd` ; test `tests/godot-planificateur` | `construire`, `projection`, `ordre` |
| Effectif (liste) | `ui/immersive08/squad_canvas.gd` (fichier public : `build`, `_build`, redéfinitions des statiques lus ailleurs, pastilles de poste), `ui/socle/ecran_effectif.gd`, `panneaux_effectif.gd` | `build` L19 / L41 |
| · socle de l'Effectif | `ui/immersive08/squad_socle.gd` (constantes, état, outils de dessin, lecture et tri des joueurs en statiques : `primary_caption`, `sort_value`, `ordered_players`) | chaîne d'héritage socle ← filtres ← entête ← lignes ← tableau ← canvas |
| · Puces, recherche, menus | `ui/immersive08/squad_filtres.gd` | `_filtres`, `_appliquer_puce`, `_choix_menu` |
| · Titre, tuiles, onglets | `ui/immersive08/squad_entete.gd` | `_entete_page`, `_tuiles`, `_onglets` |
| · Ligne d'un joueur | `ui/immersive08/squad_lignes.gd` | `_row`, `_cellule_joueur`, `_statut` |
| · Tableau, tri, totaux | `ui/immersive08/squad_tableau.gd` | `_tableau`, `_colonnes`, `_refresh`, `_totaux` |
| Vues génériques Effectif / Composition / Recrutement, fenêtres de contrat et de comparaison | `ui/squad_views.gd` (fichier public : redéfinitions d'une ligne de `squad`, `lineup`, `preparation`, `market`, `contract`, `comparison`, `position_label`, `bleus_resume`, `quota_line`…) | chaîne d'héritage socle ← fiche ← liste ← composition ← marché ← squad_views |
| · socle des vues génériques | `ui/squad_views_socle.gd` (constantes, pagination, recherche, libellés de poste, `contract`, `comparison`) | `position_label`, `contract`, `_pagination` |
| · fiche joueur générique | `ui/squad_views_fiche.gd` | `_profile`, `_profile_overview`, `_profile_contexts` |
| · liste de l'Effectif générique | `ui/squad_views_liste.gd` | `squad`, `_squad_rows` |
| · Composition, Préparation, quotas | `ui/squad_views_composition.gd` | `lineup`, `preparation`, `bleus_resume`, `quota_line` |
| · Recrutement générique | `ui/squad_views_marche.gd` | `market`, `_market_rows` |
| Effectif, onglet Contrats : échéances, conseils du staff, fenêtre des joueurs d’une tranche | `ui/contract_review.gd` (fichier public : lignes de joueurs et redéfinitions d’une ligne des statiques lus par les tests et `squad_canvas`) | `build`, `_row`, `filtered`, `coverage` |
| · socle (constantes, variables, statiques : mois restants, tranches, filtre, tri, couverture, délégation) | `ui/contract_review_socle.gd` | `mois_restants`, `filtered`, `coverage` |
| · aides (tuiles, pastilles, fenêtre de joueurs, adaptation de la mise en page) | `ui/contract_review_aides.gd` | `_ouvrir_fenetre`, `_tile`, `_adapt` |
| · corps (construction de l’écran, rafraîchissement, bandeau haut) | `ui/contract_review_corps.gd` | `_build`, `_refresh`, `_haut` |
| Fiche joueur | `ui/immersive08/player_canvas.gd`, `fiche_page.gd`, `fiche_commune.gd`, `fiche_*.gd` | `build` L97 |
| Composition / tactique | `ui/immersive08/tactics_canvas.gd` + `tactics_*.gd` | `build` L51 |
| · Composition : panneau de droite « la feuille, comme FM » (onglets Feuille, Face-à-face, Doublures, Première ligne ; liste titulaires, remplaçants, hors groupe) | `ui/immersive08/tactics_liste.gd` ; terrain et maillots `tactics_vertical.gd`, candidats `tactics_candidats.gd`, face-à-face `tactics_impact.gd` | `build`, `colonnes`, `_remplir`, `_ligne` |
| Préparation (semaine) | `ui/immersive08/preparation_canvas.gd` (fichier public : `build`, `compact`, `ouvrir_sous_page`, en-tête, onglets, `_dossier`), `preparation_adversaire.gd`, `preparation_consignes.gd` | `build` L6, `compact` L15 |
| Préparation › Préparer la suite | `ui/manager_planning.gd` | `open`, `_scenario` |
| · socle de Préparation | `ui/immersive08/preparation_socle.gd` (constantes, état, marque, panneaux, boutons, zones, fiches club/joueur) | chaîne d'héritage socle ← dossier ← xv ← canvas |
| · Dossier : panneaux | `ui/immersive08/preparation_dossier.gd` (danger, rapport, à faire, forme, face-à-face) | `_rapport`, `_a_faire`, `_forme` |
| · Dossier : bas et sous-pages | `ui/immersive08/preparation_xv.gd` (à surveiller, leur XV probable, repères, conseils, planning, reprise) | `_surveiller`, `_xv_bande`, `_sous_reperes` |
| Préparation › Préparer la suite (rencontres, effectif futur, objectif) | `ui/manager_planning.gd` | `embed`, `_scenario` |
| Plan de jeu | `ui/immersive08/playbook_canvas.gd` | `build` L56 |
| Entraînement | `ui/immersive08/training_canvas.gd`, `training_*.gd` | `build` L56 |
| Vestiaire | `ui/immersive08/locker_canvas.gd` | `build` L20 |
| · Écran de conversation (panneau pleine hauteur à droite, forme F, scène obligatoire : fil de bulles, trois pilules à un clic, bilan en tendances, bouton Fermer ; « Continuer » devient « ACTION À FAIRE » tant qu'il n'est pas fini ; ouvert par la carte « Le recevoir » ou « Discuter » (lot 3 : sujets blessé, banc, en forme, normal, voulus par le manager) de Vestiaire › Entretiens) | `ui/conversation_panneau.gd` (fil, pilules, bilan, commandes `conversation_ouvrir` / `conversation_dire`, surveillance du modèle), `ui/conversation_fiche.gd` (bandeau, fiche, faits), `ui/conversation_ecran.gd` (calque qui avale souris et clavier) ; type `conversation` de `ui/action_obligatoire.gd` ; test `tests/godot-conversations-ecran` ; films `tools/ecrans-filmes/conversation.gd` | `carte`, `parler`, `discuter`, `ouvrir`, `rendre`, `en_attente` |
| · Conversation avec le staff (lot 4 : MÊME panneau de droite, cible `staff` ; fiche visage, NOM, Niveau en lettre, fonction, attitude, tempérament une fois découvert ; pilule « CONSEIL » appliquée par le moteur ; bilan « Attitude » + « Conseil suivi » ; ouvert par la carte « Discuter » de la fiche staff ou le courrier « Entretien avec le staff » de la Réception quand le membre peut être reçu, sinon l'ancien écran `ui/contextual/conversation_view.gd`) | `ui/conversation_panneau.gd` (`carte_staff`, `parler_staff`, `courante_staff`, `actuelle`, commandes `conversation_staff_ouvrir` / `conversation_staff_dire`), `ui/conversation_fiche.gd` (`fiche_staff`, `lettre_staff`, `membre_staff`), repli Réception `ui/contextual/director.gd` (`open_invitation`) ; type `conversation_staff` de `ui/action_obligatoire.gd` ; test `tests/godot-conversations-staff-ecran` ; film `scripts/conversation-filmee.ps1 -Staff adjoint,medical,preparateur` (`tools/ecrans-filmes/conversation.gd`, `filmer_staff`) | `carte_staff`, `parler_staff`, `fiche_staff` |
| · Courrier « il demande à te voir » (lot 5 : `temps_de_jeu`, `relance_temps_de_jeu`, `promesse_rompue` → sujet `temps_jeu` avec ouverture « il a écrit » ; `cadre_rdv` → sujet `cadre`, « MOT DES CADRES · IL A DEMANDÉ À TE VOIR ») : MÊME panneau, ouvert depuis la Réception ; le moteur répond au courrier à la fin (« Le recevoir » ; bonne fin du cadre ou de la promesse rompue : l'ancienne réponse en tête à tête et ses effets, `REPONSE_BONNE` de `conversations.cjs`) ; sans entretien possible (semaine déjà tenue, ancienne partie) les anciennes réponses seules | `ui/conversation_panneau.gd` (`courrier`, `parler(..., courrier)`), `ui/immersive08/reception_reponses.gd` (`_recevoir`), moteur `native/engine/conversations.cjs` (champ `courrier`, projection `courriers`) et `native/engine/club-mail.cjs` (réponse `entretien`, hors tuiles et hors délégation) ; test `tests/godot-conversations-ecran` (`reception_courrier`) ; film `scripts/conversation-filmee.ps1 -Courrier temps_jeu\|cadre` (`filmer_courrier`) | `courrier`, `parler`, `_recevoir` |
| · Réunion du groupe (lot 6 : MÊME panneau de droite, cible `groupe` ; ouverte par l'invitation « Réunion du groupe » de la Réception (`team_meeting`) quand le moteur la propose (`conversationsGroupe.reunions` : capitaine disponible, réunion de la semaine libre) ; le capitaine en fiche (« Capitaine »), bulles signées du nom de celui qui parle, voix discordante si un joueur est mécontent ; pilules étiquetées par la décision (RASSEMBLER, EXIGER, APAISER = l'ancien choix, appliqué par l'ancienne commande), deux échanges au plus ; bilan Décision, Moral, Cohésion, Humeur de la voix en tendances ; sinon l'ancien écran). Reste B : « Le recevoir » / « Discuter » au Vestiaire d'un joueur dont un courrier attend passe par ce courrier (`courrier_du_joueur`), répondu à la fin | `ui/conversation_panneau.gd` (`reunion_groupe`, `parler_groupe`, `courrier_du_joueur`, `_bilan`), `ui/conversation_fiche.gd`, `ui/contextual/director.gd` (`_invitation_groupe_panneau`), `ui/action_obligatoire.gd` et `ui/immersive08/office_priorites_groupe.gd` (« Réunion du groupe ») ; moteur `native/engine/conversations-groupe.cjs` (+ `conversations-groupe-repliques.json`, `teamChoice` exporté par `scene-invitations.cjs`) ; tests `tests/conversations-groupe.cjs`, `tests/godot-conversations-groupe-ecran` ; film `scripts/conversation-filmee.ps1 -Groupe consolider|repartir|rebond` (`filmer_groupe`) | `reunion_groupe`, `parler_groupe`, `courrier_du_joueur` |
| Comparateur | `ui/immersive08/comparateur_canvas.gd` | `build` L50 |

## Club et finances
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Club, staff, stratégie, travail du club | `ui/immersive08/club_canvas.gd` (fichier public : `build`, `_header`, `_overview`) ← chaîne d'héritage, du bas vers le haut : `club_socle.gd` (préchargements, constantes, coche, liens, bandeau) ← `club_conseil.gd` (bandeau, conseil, objectif, bilans) ← `club_installations.gd` (installations, À décider, vestiaire, stade) ← `club_staff.gd` (Staff, Direction) ← `club_histoire.gd` (Histoire, Territoire, Infrastructures), `club_pages.gd`, `staff_services.gd` | `build` L1 (club_canvas) |
| Point avec la direction (rendez-vous obligatoire, 07/12/2026) : discussion 2D avec les cinq dirigeants, moyens, feuille de la saison et grand « Continuer » ; plus de salle 3D | `ui/contextual/board_room_view.gd` (dessin, clics, commandes) ; `ui/contextual/board_discussion.gd` (pur : dirigeants, étapes, répliques, propositions, humeurs) ; petites fenêtres `ui/contextual/board_room_visuels.gd` ; noms des dirigeants : moteur `club-directions.cjs` `boardPeople` → `clubStrategy.board.people` | `update_frame`, `choisir`, `_bas`, `_bas_final` (vue) ; `etapes`, `noeud` (discussion) |
| Infirmerie (rendez-vous médical) | `ui/contextual/medical_room_view.gd` ; jauge à tendance du duel de reprise : `ui/jauge_tendance.gd` | `update_frame`, `_dossier`, `_duel_reprise`, `_choisir_reprise` |
| Staff · Mentorat des jeunes, Un mentor, un jeune | `ui/immersive08/club_pages.gd`, `ui/staff_career_view.gd` | `ouvrir`, `mentorat_page`, `mentor_page`, `apres_affectation` |
| Staff · fiche d'un membre (identité, Niveau en lettre, contrat, parcours, Prolonger / Libérer) et carte « Discuter » / « Reprendre l'entretien » (lot 4 : adjoint, médecin, préparateur, une fois par semaine ; absente sans `conversationsStaff`) | `ui/staff_view.gd` ; carte : `ui/conversation_panneau.gd` | `_profile`, `carte_staff` |
| Fiche d'un club | `ui/immersive08/club_sheet_canvas.gd` | `open` L54, `build` L68 |
| Devis de contrat du staff | `ui/staff_career_view.gd` | `contrat_page`, `contract_response` |
| Finances : fichier principal (onglets, accès depuis les autres écrans, verdict, `build`, consts) | `ui/immersive08/finance_canvas.gd` ← ses morceaux ci-dessous | `build` ~L163 |
| Finances : pièces graphiques communes (panneaux, textes, boutons, zones) | `ui/immersive08/finance_briques.gd` | `_panneau`, `_bouton`, `_zone` |
| Finances : tracés (courbe des mouvements, solde, pictogramme) | `ui/immersive08/finance_traces.gd` | `LedgerPlot`, `SoldePlot`, `Symbole` |
| Finances : colonne de verdict fixe (verdict, trésorerie, budget de transferts, marge, vigilances) | `ui/immersive08/finance_colonne.gd` | `_colonne`, `_verdict_panneau`, `_watch` |
| Finances : Synthèse (bandeau, listes) et courbe « Solde sur 12 mois » | `ui/immersive08/finance_synthese.gd`, `finance_solde.gd` | `construire`, `_solde`, `_fenetre_semaine` |
| Finances : Trésorerie (courbe, journal des flux, pagination) | `ui/immersive08/finance_journal.gd` | `_cash`, `_ledger`, `_chart` |
| Finances : Salaires, Transferts, Classement des clubs | `ui/immersive08/finance_listes.gd`, `finance_health.gd` | `_wages`, `_transfers`, `_clubs` |
| Finances : Budget (engagements, leviers, budget de saison, charges, échéances) | `ui/immersive08/finance_budget.gd` | `_budget`, `_season_budget`, `_allocation` |
| Carrière du manager | `ui/immersive08/career_canvas.gd` | `build` L14 |

## Recrutement, transferts
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Recrutement (marché) | `ui/immersive08/recruitment_canvas.gd` (fichier public : `build`, `_build`, `target_available`, `open_report`, redéfinitions des statiques lus ailleurs), `recruitment_pages.gd`, `rapport_recruteur.gd` | `build` L57 / L65 |
| Recherche ciblée (mission payante du recruteur) : profil recherché et résultats | `ui/immersive08/recherche_ciblee.gd` | `ouvrir`, `demander_plan`, `lancer`, `apres_reponse`, `_criteres`, `_liste` |
| · socle du Recrutement | `ui/immersive08/recruitment_socle.gd` (constantes, état, aides en statiques, actions de navigation, stub `_refresh`) | chaîne d'héritage socle ← entête ← filtres ← coût ← lignes ← tableau ← canvas |
| · Titre, tuiles, besoins, onglets | `ui/immersive08/recruitment_entete.gd` | `_header`, `_tuiles`, `_needs`, `_tabs`, `fenetre_courte` |
| · Filtres, pastilles de poste | `ui/immersive08/recruitment_filtres.gd` | `_filters`, `_choice`, `_pastilles_postes` |
| · Coût de l'offre, observation | `ui/immersive08/recruitment_cout.gd` | `_cout`, `_confirmer_observation`, `_observer` |
| · Ligne d'une piste | `ui/immersive08/recruitment_lignes.gd` | `_row`, `_cellule`, `_observation_text` |
| · Tableau, tri, rafraîchissement | `ui/immersive08/recruitment_tableau.gd` | `_table`, `_columns_for`, `_entetes`, `_filtered`, `_refresh`, `_input` |
| Fiche piste / Espoir / convoqué de la sélection (source `selection`, route Sélections ; `convoque` : données lues à l’affichage dans la fiche du club) | `ui/immersive08/fiche_page.gd` | `build` L19 |
| Négociation contrat, offres | `ui/contract_negotiation.gd`, `negociation_agent.gd`, `offre_guidee.gd`, `offre_visuelle.gd` | `open` L71 |
| Marché inter-clubs : page à lignes (filtres, tri, pré-contrat en clic direct) ; entrées `open` | `ui/immersive08/marche_entre_clubs.gd`, `ui/interclub_market_view.gd` | `construire`, `_lignes`, `_vue_precontrat` / `open` |
| Budget transferts | `ui/transfer_budget.gd` | — |
| Recrutement · source « Relève » du tableau (candidats du vivier, origine, besoins, suivis, vivier, renouvellement) | `ui/immersive08/recruitment_releve.gd` | `ouvrir`, `lignes`, `suivre`, `pastilles_vivier` |
| Recrutement : sous-pages plein écran (marché entre clubs, dossier, rapport du recruteur, et les écrans de transfert : affaires, Faire une offre, Réponse du club, Contrat avec l'agent, Accord, Offre reçue) ; ajouter une page = `PAGES`/`TITRES`/`build`/`cle` ; retour (lien et Échap) = `retour` selon `retour_page` (origine, fiche, page) | `ui/immersive08/recruitment_pages.gd` | `ouvrir` L37, `retour` L69, `build` L133 |
| Transferts « un écran par offre » : kit commun (bandeaux budget et joueur, frise, fil des échanges, paliers cliquables, pastilles) et pages `affaires`, `offre_club` (A1), `reponse_club` (A2), `contrat_agent` (A3), `accord` (A4), `offre_recue` (V1) | `ui/immersive08/transfert_kit.gd`, `transfert_affaires.gd`, `transfert_offre.gd`, `transfert_reponse.gd`, `transfert_contrat.gd`, `transfert_accord.gd`, `transfert_vente.gd` | `squelette`, `apres_reponse` (appelé par `main_moteur.gd`) |
| Rapport du recruteur, discussion avec l'agent (modèle de page construite en direct) | `ui/immersive08/rapport_recruteur.gd`, `ui/discussion_agent.gd` | `construire` L209 / `ouvrir` L100 |
| Courrier du club : bouton « Ouvrir » vers un écran (`ecran` : ventes, fiche, prolongation, affaire ; un courrier portant `affaireId` ouvre l'écran de l'affaire, jamais la liste des ventes) | `ui/club_mail.gd` (+ `native/engine/club-mail.json`, `club-mail.cjs`) | `prepare`, `open_screen`, `caption` |
| · A3 Contrat avec l'agent : agent (visage, nom), demande, grille durées × salaires à un clic, propositions n/3, réaction en trois mots, masse salariale ; rupture = état fermé | `ui/immersive08/transfert_contrat.gd` | `construire`, `_agent`, `_grille`, `_masse`, `_ferme` |
| · A4 Accord : récapitulatif de l'enjeu avant le clic « Signer », puis « Accord conclu » (▲/▼ réels) | `ui/immersive08/transfert_accord.gd` | `construire`, `_bandeau`, `_pied` |
| · V1 Offre reçue (vente, 3 étapes) : acheteur, montant, budget, effectif après, climat, période ; Accepter / Demander plus (+5/+10/+15 %) / Refuser ; états relevée, retirée, conclue | `ui/immersive08/transfert_vente.gd` | `construire`, `etat_de`, `_actions` |
| · Concurrence (rival dans l'affaire) : bandeau rival en lice (écusson, « RIVAL », Surenchérir léger / fort en clic direct, estimation du staff), « Se retirer », état fermé « Perdu », « En embuscade » du devis, ligne rival du fil ; utilisé par A2 et A3, statut `perdu` de la liste | `ui/immersive08/transfert_kit.gd` (+ `transfert_reponse.gd`, `transfert_contrat.gd`, `transfert_affaires.gd`) | `bandeau_rival`, `ferme_perdu`, `embuscade`, `rival_en_lice` ; test `tests/godot-transferts-rival` |
| · Aiguillage des entrées (joueur d'un autre club → « Faire une offre ») : `transfert_kit.approcher`, `candidat_interclub` ; appelé par le rapport du recruteur, la ligne du Recrutement, la discussion avec l'agent, `squad_views_socle.contract` et le marché entre clubs (`InterclubTransfertOffre`) | `ui/immersive08/transfert_kit.gd` | `approcher`, `ouvrir_affaire` |

## Formation
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Formation (développement) | `ui/immersive08/academy_canvas.gd` (fichier public : `build`, `oublier_page`, `_build`), `formation_pages.gd` | `build` L14 |
| · socle de la Formation | `ui/immersive08/academy_socle.gd` (constantes, état, courbe `Trend`, lecture des jeunes, outils statiques : `professional_progress`, `_option`) | chaîne d'héritage socle ← filtres ← entête ← décision ← tableau ← passerelles ← encadrement ← canvas |
| · filtres | `ui/immersive08/academy_filtres.gd` (recherche, puces, listes de filtre et de tri) | `_filters` |
| · entête et onglets | `ui/immersive08/academy_entete.gd` (titre, tuiles, onglets) | `_heading`, `_tabs` |
| · décision du jeune | `ui/immersive08/academy_decision.gd` (promotion, file « À décider », pied) | `_strip`, `_cartes` |
| · tableau des jeunes | `ui/immersive08/academy_tableau.gd` (colonnes, lignes, noms, drapeaux, courbes) | `_table`, `_draw_rows` |
| · onglet Passerelles | `ui/immersive08/academy_passerelles.gd` | `_pathways` |
| · onglet Encadrement | `ui/immersive08/academy_encadrement.gd` | `_staff_page` |
| Centre de formation | `ui/immersive08/centre_canvas.gd`, `centre_*.gd` | `build` L21 |
| Centre de formation, affichage compact (fenêtre sous 1280 × 720, parcours actifs) : fichier public (`build`, `_remplir`) ← sa chaîne ci-dessous | `ui/immersive08/centre_compact.gd` | `build` L13, `_remplir` L39 |
| Centre compact : socle (préchargements, consts, toile des petites fenêtres, petites pièces de dessin) | `ui/immersive08/centre_compact_socle.gd` | `_preparer`, `_fenetre`, `_zone` |
| Centre compact : pièces composées (pilule, panneau, jauges, blason), tuile, en-tête, onglets | `ui/immersive08/centre_compact_pieces.gd` | `_pilule` L7, `_panneau` L39, `_entete` L184, `_onglets` L210 |
| Centre compact : listes à lignes et chemin en étapes | `ui/immersive08/centre_compact_listes.gd` | `_liste` L10, `_chemin` L163 |
| Centre compact : onglet Centre (détection, centre, rencontres, équipe première) | `ui/immersive08/centre_compact_page_centre.gd` | `_centre` L6 |
| Centre compact : onglets Parcours et Centres | `ui/immersive08/centre_compact_parcours_centres.gd` | `_parcours` L7, `_centres` L73 |
| Centre compact : onglets Filières, Passerelle pro, Générations | `ui/immersive08/centre_compact_filieres_passerelle.gd` | `_filieres` L6, `_passerelle` L106, `_generations` L171 |
| Suivi des jeunes | `ui/academy_follow_up_view.gd` | — |

## Compétition
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Calendrier, classements | `ui/immersive08/competition_canvas.gd` (fichier public : `build`, en-tête, sous-pages rencontre et archives), `standings_zones.gd` | `build` L6 |
| · socle de Compétitions | `ui/immersive08/competition_socle.gd` (constantes, état, cibles `open_target`/`target_available`, outils partagés) | chaîne d'héritage socle ← classement ← calendrier ← colonne ← canvas |
| · Classements (tableau) | `ui/immersive08/competition_classement.gd` (tri, tableau, menu de compétition, zones, plaque) | `_classement` |
| · Calendrier, phases, stats | `ui/immersive08/competition_calendrier.gd` | `_calendar`, `_playoffs`, `_stats` |
| · Composant commun « compétition » (logo + nom dans la couleur de la source `meta.competitionIdentities`, pastille sombre, repli trophée neutre) ; source moteur `native/engine/competition-identities.cjs`, logos `art/competitions/<id>.png` | `ui/competition_tag.gd` (utilisé par le calendrier, l'en-tête et « Prochain rendez-vous » ; reste à brancher ailleurs : lot C2) | `build`, `identite`, `couleur`, `logo` |
| · Agenda hors Compétitions (fenêtres < 1920×1080, nationale/champ < 1280×720 ; sélectionneur sans club) | `ui/agenda_calendrier.gd` (appelé par `ClubViews.calendar` et `international_view.calendar` ; petite fenêtre du match) | `club`, `nation`, `_detail` |
| · Colonne de droite, bande du bas | `ui/immersive08/competition_colonne.gd` | `_colonne_droite`, `_bas_gauche` |
| · Revue de presse (onglet après « Dans le monde » ; remplace l'écran Presse, 30/11) | `ui/immersive08/revue_de_presse.gd` (feuille de journal, petites fenêtres article et journaliste), `revue_de_presse_donnees.gd` (numéro, archives, textes), `canvas_presse_trame_papier.gdshader` (trame des photos) | `construire`, `numero`, `archives` |
| Rivalités | `ui/immersive08/rivalry_canvas.gd` | `build` L35 |
| Europe | `ui/immersive08/europe_canvas.gd` | `build` L40 |
| Sélections / nationale | `ui/international_view.gd`, `ui/national_sheet.gd` | `build`, `calendar` |
| · Sélections › Feuille de match (écran Composition du club pour la sélection, relais `Relais`) | `ui/immersive08/tactics_nation.gd` (page dédiée : `shell._dedicated_page` → `TacticsNation.active` ; branche `Selection.nation(app)` dans `tactics_canvas.gd` et `tactics_vertical.gd`) | `build`, `modele`, `feuille_apres`, `entete`, `panneau` |
| · Sélections › Convocations (vue d'ensemble : cartes, frise, liste « Sélections » / « Mes convoqués ») | `ui/selections_vue.gd` ; groupes par sélection (bandeau drapeau, nom, nombre, dates, état) et compte des convoqués : `ui/selections_groupes.gd` | `apercu`, `_remplir` ; `compte`, `convoques`, `bandeau`, `remplir_convoques` |
| · Sélections › Disponibilités (joueurs groupés par sélection) | `ui/selections_visuel.gd` (bandeaux de `ui/selections_groupes.gd`) | `disponibilites`, `_lignes_dispo`, `_ligne_joueur` |
| · Sélections › Offres (postes de sélectionneur) | `ui/selections_visuel.gd` | `offres`, `_ligne_offre` |
| · Sélections › Compétitions › Rencontres (liste compacte, filtres, t.a.b.) | `ui/selections_rencontres.gd` (appelé par `international_view._editions`, mode 1 ; clic = `agenda_calendrier._detail`) | `vue`, `lignes`, `haut_entier` |

## Match
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Causerie de match (avant-match, mi-temps, débrief et fiche joueur) | `ui/contextual/locker_view.gd` | `update_frame`, `open_full_sheet`, `_note_de` |
| Match en direct (3D, HUD) | `ui/contextual/live_view.gd` (écran : `_ready`, `_process`, `update_frame`, clavier, tiroir, après-match) ← chaîne d'héritage, du bas vers le haut : `live_view_constantes.gd` (préchargements, constantes) ← `_widgets.gd` (bandeau incliné, marqueur, courbe des parts) ← `_etat.gd` (variables) ← `_outils.gd` (fonds, boutons, textes, états du bandeau, caméra) ← `_plaques.gd` (écussons, plaques, score montré) ← `_fenetres.gd` (fenêtres club, joueur, consignes) ← `_fenetres_fait.gd` (fait, match du multiplex) ← `_fenetres_stat.gd` (chiffre : barres, courbes, frise) ← `_journal.gd` (journal, noms liés) ← `_menu.gd` (menu Échap, pages relecture et réglages) ← `_bandeau.gd` (construction du bandeau, journal, tiroir, échelle), `match_view.gd` (état, `apply_frame`, façades), `match_vue_camera.gd` (caméra suivie), `match_vue_visee.gd` (bornes, poteaux, regroupement), `match_vue_joueurs.gd` (acteurs, animation, sortie), `match_vue_ballon.gd` (port, passe, trajectoire), `match_vue_stade.gd` (décor, public, ballon), autres `match_*.gd` (racine) | `_ready` L11 (live_view) ; vue `_ready` L171, `apply_frame` L427, `_process` L699 ; `_fit_camera` (caméra) L115, `animer_acteur` (joueurs) L214 |
| Avant-match | `ui/immersive08/match_avant.gd` (fichier public : `_construire`, `_verifications`, `overflows`) ; chaîne d'héritage `match_avant_socle.gd` (constantes, variables, outils de texte/date, `setup`, navigation, `refresh`) ← `match_avant_outils.gd` (pastilles, phrases et icônes météo, jauge arbitre, cadre des tuiles) ← `match_avant_bandeau.gd` (bandeau, coup d'envoi) ← `match_avant_affiche.gd` (fond, plaques, centre, classements, pied) ← `match_avant_verifications.gd` (feuille, conditions) ← `match_avant_adversaire.gd` (adversaire, mini-fiche, Gabi) ; + `avant_match_delegation.gd` (« Qui mène le match ? » : `decor`, `construire`), `avant_match_pages.gd` (feuille incomplète), `avant_match_bilan.gd`, `avant_match_terrain.gd` | `setup` (socle) L124, `_construire` (match_avant) L18 |
| Temps forts (régie) | `ui/contextual/match_temps_forts.gd` (point d'entrée : `setup`, API publique, `receive`, `_process`, entracte) ; chaîne d'héritage du bas vers le haut : `match_temps_forts_etat.gd` (constantes, variables) ← `_bandeau.gd` (bandeau des grands moments, consigne bonus) ← `_moments.gd` (essai, mi-temps, fin, ralenti, affichage) ← `_lecture.gd` (liaison, chorégraphie, plans, plaquage) | `setup` L7 |
| Gestes du match 3D (touche, ballon porté, essai) | `match_gestes.gd` (interface, recadrage) ← `match_gestes_essai.gd` (ballon porté, essai, après-essai) ← `match_gestes_placement.gd` (mise en place, touche, coupes) ← `match_gestes_corps.gd` (poses) ← `match_gestes_etat.gd` (constantes, état) : chaîne d'héritage | `observe` L56, `advance` L176, `pose` L320 |
| Entre-deux (2D) | `ui/contextual/match_between.gd` (écran : `_ready`, `_construire`, colonnes, `update_frame`) ← chaîne d’héritage, du bas vers le haut : `match_between_constantes.gd` (préchargements, constantes) ← `_widgets.gd` (Domination, Momentum, Jauge…) ← `_etat.gd` (signaux, variables, Compo, Cumul) ← `_outils.gd` (échelle, cases, boutons, textes) ← `_fiche.gd` (fiche joueur, état du terrain, phase, légende) ← `_joueurs.gd` (visages, noms, lignes) ← `_multiplex.gd` (écussons, cartes de match) ← `_journee.gd` (classement en direct, journée, météo, vue de droite) ← `_xv.gd` (Mon XV, banc, changements) ← `_fil.gd` (fil, chiffres, bonus, tableau FM) ← `_adjoint.gd` (Gabi, pourquoi, arrêts) ; `match_terrain_2d.gd` | `_ready` L18 |
| · Fenêtre Équipe (composition, consignes, rôles) | `ui/contextual/match_equipe.gd` (fichier public : `_ready`, `ouvrir`, `update_frame`, `_rafraichir`, `debordements`) ← chaîne d’héritage, du bas vers le haut : `match_equipe_socle.gd` (préchargements, constantes, état, accès au modèle, actions `remplacer`/`crier`/`choisir_role`) ← `_outils.gd` (échelle, cadres, textes, boutons, portraits, en-tête, pied) ← `_terrain.gd` (médaillons, terrain, glisser-déposer) ← `_composition.gd` (cris, banc, « Dans 10 minutes », conseil de Gabi) ← `_cartes.gd` (cartes de l’onglet Consignes : match, staff, plan de jeu, arbitre, adversaire) ← `_consignes.gd` (page des cinq axes) ← `_roles.gd` (onglet Rôles) | `ouvrir` L31 |
| Après-match | `ui/contextual/apres_match.gd` (fichier public : `_ready`, `update_frame`, `_reconstruire`, `_ajuster`, `_input`) ; chaîne d’héritage, du bas vers le haut : `apres_match_socle.gd` (préchargements, `Trace`, variables, lecture du modèle du direct, formats) ← `_outils.gd` (échelle, textes, fonds, liens, écussons, pastilles V/N/D) ← `_joueurs.gd` (noms liés, mini-fiche adverse) ← `_bandeau.gd` (bandeau vestiaire, score, lignes d’info) ← `_verdict.gd` (« Pourquoi », fil du score, Gabi, « Voir plus ») ← `_classement.gd` (classement, ta place, autres matchs, « Valider le résultat ») | `_ready` L3 |
| Consignes / banc / équipe en direct | `ui/contextual/match_consignes_fenetre.gd`, `match_banc_fm.gd`, `match_equipe.gd` | `ouvrir_fenetre_consignes` (live_view_fenetres L246) |
| Chef de scène (pièces, direct) | `ui/contextual/director.gd` | `open_room` L254 |
| Récap de la saison passée (scène de fin de saison, 7 écrans) | `ui/contextual/recap_saison_view.gd` (cadre : bandeau des étapes, pied, touches ← → Espace, signatures du staff, petites fenêtres) ; un fichier par écran `recap_saison_ecran_verdict.gd`, `_resultats.gd`, `_xv.gd`, `_joueurs.gd`, `_releve.gd`, `_finances.gd`, `_conseil.gd` (socle commun `recap_saison_ecran.gd`) ; outils `recap_saison_socle.gd` ← `recap_saison_outils.gd` (à la toise 2560 × 1440), `recap_saison_fenetres.gd` (petites fenêtres), `recap_saison_trace.gd` (courbes) ; données `model.seasonRecap` | `director.open_recap` (appelé par `main_navigation.primary_action` à l’arrêt de fin de saison), `_dessiner` (vue) |

## Hors coque
| Écran | Fichier(s) | Entrée |
|---|---|---|
| Accueil, création, packs | `ui/entry_screens.gd`, `ui/immersive08/entry_canvas.gd`, `creation_canvas.gd`, `ui/creation_lignes.gd` (liste des clubs, étape 2 Options de carrière), `ui/pack_views.gd` | `build`, `etape1`, `etape2` |
| · Dossier du club choisi en Monde | `ui/immersive08/creation_dossier_club.gd` (rangs, palmarès, photo, localisation) | `rangs`, `palmares`, `ajouter_photo`, `ajuster` |
| Création, écrans 1 Identité, 2 Visage, 3 Parcours du manager | `ui/immersive08/creation_identite.gd` (maquette A « Plein stade » : grille `Scene` de 120 × 63,5 unités sous la barre, stade voilé ; `PAGES`, `management_ui.creation_toi` ; Identité : genre, nom, pas de naissance, nations, écussons du club de cœur ; Visage : « Ma photo » + 8 visages du genre et de l'âge, « Au hasard » ; visage de la banque choisi : atelier `CreationFaceTools` à la place de la fiche (`CATEGORIES`, `GROUPES`, vignettes, un clic applique) ; Parcours : passé, terrain `CreationJersey_<n>`, escalier du diplôme, rugby, caractère ; à droite grand cadre (silhouette sans visage), nom, fiche de 8 lignes (`choix` : Identité et Visage seulement ce qui a été choisi, parcours présélectionné à son ouverture ; valeur trop longue sous son titre, jamais « … ») ; fil à pastilles dans `creation_canvas.gd` `_barre`/`_etape` et `creation_lignes.gd` `cadre2`), `ui/visage_manager.gd` (seul composant d'affichage du visage : banque ou photo, repli), `ui/visage_atelier.gd` (portrait composé des réglages ; calques `art/managers/atelier/*.atelier` fabriqués par `scripts/atelier-visages/construire.py`, défauts masqués dans `exclusions.json`), `ui/visage_manager_photo.gd` (photo importée : lecture, recadrage 512, `user://visages-manager/`), `ui/accord_manager.gd` (accords femme) ; moteur `native/engine/identite-manager.cjs` | `build`, `etat`, `borner`, `payload`, `texture`, `aller`, `suivant`, `precedent`, `_cadre`, `_atelier`, `regler`, `composer`, `_fiche`, `_terrain`, `_escalier`, `clubs_directs`, `disque`, `fenetre` |
| Championnats suivis et vitesse estimée | `ui/league_detail_view.gd` (jauge commune et fenêtre), `ui/creation_lignes.gd` (options de carrière), `ui/creation_options/leagues.gd` (pays et logos), `ui/preferences_dialog.gd` (Réglages) | `gauge`, `open`, `_bloc_championnats`, `_fill` |
| Intro, crédits | `intro/intro_sequence.gd`, `ui/credits_view.gd` | — |
