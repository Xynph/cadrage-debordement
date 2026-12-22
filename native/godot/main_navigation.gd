extends RefCounted
## Coque du jeu (main.gd) : changement d'écran (routes), salle de presse ouverte depuis son courrier et bouton
## principal « Continuer » (libellé, info-bulle, action, jour suivant).
## Fonctions statiques ; `m` est la coque (main.gd), qui garde l’état et les noms appelés de l’extérieur.
const CareerProgression = preload("res://ui/career_progression.gd")
const Immersive = preload("res://ui/immersive08/shell.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const RegleCourrier = preload("res://ui/regle_courrier.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const ConfirmationStaff = preload("res://ui/immersive08/confirmation_staff.gd")
const ContinuerArrivee = preload("res://ui/continuer_arrivee.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")
const ManagementState = preload("res://ui/management_state.gd")

## `menu` : clic sur une entrée du rail (touches 1 à 9 comprises) : la catégorie s'ouvre sur sa vue générale (reset_categorie),
## sans rien garder de la visite précédente hors tris. Les liens ciblés appellent `navigate` sans `menu`.
static func navigate(m: Control, target: String, remember_ui: bool, keep_subview: bool, menu := false) -> void:
	if is_instance_valid(m.contextual_director) and m.contextual_director.active_meeting():
		m.contextual_director.render_if_needed()
		return
	if is_instance_valid(m.contextual_director) and m.contextual_director.match_immersed() and target != "Match":
		m.contextual_director.render_if_needed()
		return
	if target == "Sélections" and not m.model.get("international") is Dictionary: return
	if not Immersive.Selections.navigation_allowed(m.model, target): return
	# Une petite fenêtre de Sélections ne survit à aucun changement d'écran ni d'onglet (touches 1 à 9 comprises).
	load("res://ui/selections_visuel.gd")._fermer_fenetre(m)
	if is_instance_valid(m.navigation_controller):
		m.navigation_controller.nouvelle_navigation()
		m.navigation_controller.capture_current()
	# La salle de presse ne s'ouvre que depuis son courrier (open_press_invitation) : changer d'écran oublie l'origine.
	for key in ["press_mail_origin", "press_compte_rendu"]:
		if m.has_meta(key): m.remove_meta(key)
	if not keep_subview: forget_subpages(m, target)
	if menu:
		reset_categorie(m, target)
		# Rendu sans `U.remember` : il réécrirait défilement et focus de l'ancienne page dans l'état remis à zéro.
		remember_ui = false
	m.route = target
	for chapter: Dictionary in m.NAV_CHAPTERS:
		if target in chapter.routes: m.chapter_routes[chapter.label] = target
	ContinuerArrivee.marquer_vu(m, target)
	m._render(remember_ui)
	if is_instance_valid(m.soundscape): m.soundscape.refresh_visibility(m.route,m._match_visible())

## Referme les sous-pages mémorisées (fiche joueur, onglets, pages de Recrutement, Formation, Staff…) : le menu rouvre l'écran lui-même.
static func forget_subpages(m: Control, target: String) -> void:
	if target == "Effectif": m.set_meta("immersive08_full_player",false)
	# Filtre « une sélection » des Disponibilités : il ne vit que pour l'arrivée depuis sa fiche (preparer_lecture).
	if not m.management_ui.erase("international_arrivee") and m.management_ui.has("selections_dispo"):
		load("res://ui/selections_visuel.gd").filtrer_nation(m, "")
	# Fiche joueur d'une piste ou d'un Espoir : le menu rouvre l'écran lui-même.
	m.management_ui.erase("fiche_joueur")
	# Sous-page de la Composition (tireurs, espoir, renforts) : le menu rouvre l'écran lui-même.
	m.management_ui.erase("composition_page")
	# Cérémonie du tirage (sous-page de la Réception, ouverte depuis son courrier).
	m.management_ui.erase("tirage")
	# Onglet de la Tactique (Consignes, Phases arrêtées, Entraînement) : le menu rouvre la Composition.
	m.management_ui.erase("tactique_onglet")
	# Sous-page de Classements (rencontre, archives) : le menu rouvre l'écran lui-même.
	m.management_ui.erase("competition_page")
	# Sous-page du Recrutement (relève, entre clubs, offres, missions, négociation, rapport) : le menu rouvre l'écran lui-même.
	if m.management_ui.has("recrutement_page"): load("res://ui/immersive08/recruitment_canvas.gd").oublier_page(m)
	# Sous-page de la Formation (suivi des jeunes, revue d'effectif) : le menu rouvre l'écran lui-même.
	if m.management_ui.has("formation_page"): load("res://ui/immersive08/formation_pages.gd").oublier(m)
	# Sous-page du Staff (contrat, mentorat, engagements) : refermée en changeant d'écran.
	m.management_ui.erase("club_page")
	m.management_ui.erase("retour_mentorat")
	m.management_ui.erase("retour_suivi")
	m.management_ui.erase("charge_joueur")
	# Sous-page de l'avant-match (délégation, espoir) : refermée dès qu'on change d'écran.
	m.management_ui.erase("avant_page")
	# Réception : les courriers lus sous « Non lus » quittent la liste dès qu’on change d’écran.
	if m.management_ui.get("reception") is Dictionary: m.management_ui.reception.garder_non_lus = {}
	if m.management_ui.get("preparation") is Dictionary: m.management_ui.preparation.sub = ""
	if target == "Préparation" and m.management_ui.get("preparation", {}).get("tab", 0) == 2:
		m.management_ui.preparation.tab = 0

## Arrivée d'« Continuer » à la fin d'une avance ordinaire (ui/continuer_arrivee.gd) : même état que `navigate`, sans rendu
## (le rendu complet suit la réponse du moteur).
static func arrive_at(m: Control, target: String) -> void:
	forget_subpages(m, target)
	m.route = target
	for chapter: Dictionary in m.NAV_CHAPTERS:
		if target in chapter.routes: m.chapter_routes[chapter.label] = target

## Vue générale d'une catégorie du rail (clic menu) : onglets, sous-vues, fiche, filtres, recherches, pages et défilements
## remis à zéro ; les tris du joueur restent. Les brouillons de saisie (transfert, négociation, coupe continentale) ne sont pas touchés.
static func reset_categorie(m: Control, target: String) -> void:
	var ui: Dictionary = m.management_ui
	var categorie := ""
	for entree: Array in Immersive.RAIL_SECTIONS + [["Sélections", "Sélections", ["Sélections"]]]:
		if target == entree[1] or target in entree[2]:
			categorie = entree[0]
			break
	match categorie:
		"Bureau":
			ui.profile_scroll = 0
		"Réception":
			var plus_ancien: bool = bool(Immersive.Reception._state(m).get("oldest_first", false))
			reset_reception(m, "")
			Immersive.Reception._state(m).oldest_first = plus_ancien
		"Effectif":
			ui.roster = _liste_neuve(ui.get("roster"))
			m.roster_filter = "Tous"
			ui.immersive_player_tab = 0
			ui.profile_scroll = 0
			ui.erase("player_section")
			ui.erase("profile_tab")
			m.set_meta("immersive08_full_player", false)
			m.selected_player = ""
		"Tactique":
			for cle in ["playbook_tab", "preparation", "tactics_reading", "tactique_entrainement_filtre"]: ui.erase(cle)
			if ui.get("candidates_reading") is Dictionary:
				ui.candidates_reading.merge({"hors_feuille": false, "recherche": ""}, true)
			if ui.get("immersive_training") is Dictionary:
				var tri: Variant = ui.immersive_training.get("intensite_tri")
				ui.immersive_training = {} if tri == null else {"intensite_tri": tri}
		"Recrutement":
			ui.market = _liste_neuve(ui.get("market"))
			for cle in ["market_tab", "recherche_ciblee", "marche_entre_clubs"]: ui.erase(cle)
		"Club":
			for cle in ["immersive08_club_tab", "club_tab", "immersive08_strategy_tab", "immersive08_support_tab", "staff", "club_sheet"]: ui.erase(cle)
		"Finances":
			for cle in ui.keys():
				if str(cle).begins_with("immersive08_finance_page_"): ui.erase(cle)
			for cle in ["immersive08_finance_tab", "immersive08_finance_ledger_selection", "immersive08_finance_wages_due", "finance_wage_scroll"]: ui.erase(cle)
		"Compétitions":
			if ui.get("competition") is Dictionary:
				ui.competition.erase("tab")
				ui.competition.erase("calendar_filter")
			m.table_division = str(m.model.get("meta", {}).get("leagueId", m.table_division))
			for cle in ui.keys():
				if str(cle).begins_with("standings_pool_"): ui.erase(cle)
			for cle in ["CalendarPagination", "revue", "rivalry"]: ui.erase(cle)
		"Formation":
			var ancien: Dictionary = ui.get("immersive_academy", {}) if ui.get("immersive_academy") is Dictionary else {}
			ui.immersive_academy = {}
			for cle in ["club", "table_sort", "table_descending"]:
				if ancien.has(cle): ui.immersive_academy[cle] = ancien[cle]
			for cle in ["immersive_centre", "academy_follow_up"]: ui.erase(cle)
			ui.immersive_player_tab = 0
			m.set_meta("immersive08_full_player", false)
		"Sélections":
			for cle in ["international_section", "international_cible", "international_editions", "international_nation"]: ui.erase(cle)
			if ui.get("international") is Dictionary: ui.international.navigation_id = ""
			if ui.has("selections_dispo"): load("res://ui/selections_visuel.gd").filtrer_nation(m, "")

## Liste (Effectif, Marché) à ses valeurs de départ, tri et sens du tri gardés.
static func _liste_neuve(ancienne: Variant) -> Dictionary:
	var neuve: Dictionary = ManagementState.defaults()
	if ancienne is Dictionary:
		neuve.sort = ancienne.get("sort", neuve.sort)
		neuve.descending = ancienne.get("descending", neuve.descending)
	return neuve

static func reset_reception(m: Control, selected: String) -> void:
	var inbox: Dictionary = Immersive.Reception._state(m)
	inbox.merge({"folder":0, "category":"Tous", "selected":selected, "oldest_first":false, "scroll":0, "press_opened":"", "activity_filter":"all", "expanded_threads":{}, "return_focus":false, "garder_non_lus":{}, "recherche":"", "recherche_ouverte":false}, true)

## « Continuer » arrêté sur la conférence obligatoire (et le rendez-vous de presse bloquant en Réception) : passe par son
## courrier, sélectionné et lu en Réception, qui ouvre la salle de presse. Sans conférence ouverte : la Réception.
static func open_press_conference(m: Control) -> void:
	var id: String = m._pending_press_invitation()
	if id.is_empty():
		m._show_press_inbox()
		return
	# Le refus « Rendez-vous du club : … » demandait justement cette conférence : il ne reste pas affiché dans la salle.
	if str(m.last_error).begins_with("Rendez-vous du club"): m.last_error = ""
	ActionObligatoire.ouvrir_courrier(m, id, true)
	m._open_press_invitation(id)

static func open_press_invitation(m: Control, id: String) -> void:
	var inbox: Dictionary = m.management_ui.get("reception", {})
	if m.route != "Réception" or m.waiting or inbox.get("selected") != id or inbox.get("press_opened") != id: return
	var press: Dictionary = m.model.get("clubLife", {}).get("press", {})
	var conference: Dictionary = press.get("conference", {})
	var outcome: Variant = press.get("lastOutcome")
	var active: bool = conference.get("available", false) and conference.get("invitationId") == id
	if not active and not (outcome is Dictionary and outcome.get("invitationId") == id): return
	# Conférence obligatoire (30/11/2026) : la salle de presse s'ouvre en plein écran par-dessus la Réception, depuis
	# ce seul courrier ; l'écran Presse reste en lecture.
	m.set_meta("press_mail_origin", id)
	if not active: m.set_meta("press_compte_rendu", id)
	if is_instance_valid(m.contextual_director): m.contextual_director.sync()

## « Jour suivant » (petit bouton du bandeau, Ctrl+J) : un seul jour, mêmes priorités que « Continuer ».
static func next_day_available(m: Control) -> bool:
	if not m._has_career() or not m._live().is_empty(): return false
	if not Immersive.Selections.current_fixture(m.model).is_empty() or m.model.get("meta",{}).get("canAdvanceSeason",false): return false
	# Courrier obligatoire en attente : aucune avance (même d'un jour), le bouton rouge ouvre le courrier.
	if not ActionObligatoire.en_attente(m.model).is_empty(): return false
	var fixture: Variant = null if Immersive.Selections.nation_only(m.model) else m.model.get("next")
	return not CareerProgression.next_day(m.model.get("meta", {}), fixture).is_empty()

## Salle de presse ouverte (plein écran obligatoire) : ni « Continuer » ni « Jour suivant » n'agissent, même appelés
## directement par le code ; on en sort seulement par son « Continuer » une fois le compte rendu affiché.
static func press_room_open(m: Control) -> bool:
	return is_instance_valid(m.contextual_director) and m.contextual_director.active() and m.contextual_director.kind == "press"

static func next_day_action(m: Control) -> void:
	if m.waiting or press_room_open(m): return
	if not m.next_day_available():
		m.primary_action()
		return
	var fixture: Variant = null if Immersive.Selections.nation_only(m.model) else m.model.get("next")
	var step := CareerProgression.next_day(m.model.get("meta", {}), fixture)
	if not step.is_empty(): m._command(step.command, step.payload)

static func daily_progression(m: Control) -> Dictionary:
	var fixture: Variant = null if Immersive.Selections.nation_only(m.model) else m.model.get("next")
	return CareerProgression.daily(m.model.get("meta", {}), fixture, m.route)

## Nom de l'écran OBLIGATOIRE où mène le prochain clic de Continuer, avec son nom dans le jeu (décision de Léo via le directeur,
## 30/11/2026), ou "" pour une avance ordinaire (destination variée et cachée) et pour le moteur arrêté (relance, pas un écran).
static func continue_name(m: Control) -> String:
	if m.connection_error and m.bridge.child_pid <= 0: return ""
	var live: Dictionary = m._live()
	if not live.is_empty(): return "APRÈS-MATCH" if live.get("finished", false) else "DIRECT"
	if RegleCourrier.compte(m) > 0: return ""
	# Courrier obligatoire en attente (match de sélection, rendez-vous, conférence…) : bouton rouge « ACTION À FAIRE », pas d'écran nommé.
	if not ActionObligatoire.en_attente(m.model).is_empty(): return ""
	if m.model.get("meta", {}).get("canAdvanceSeason", false): return "NOUVELLE SAISON"
	if match_au_staff(m): return "SIMULER"
	var daily: Dictionary = m._daily_progression()
	if not daily.is_empty(): return str(daily.get("nom", ""))
	if not SeasonPreparation.data(m.model.get("meta", {})).is_empty(): return ""
	if m.model.get("next") == null: return ""
	return "AVANT-MATCH" if m.route == "Préparation" else "PRÉPARATION"

## Info-bulle du bouton principal : pour une avance ordinaire, jamais de destination ni de « prochain arrêt » ; pour un arrêt
## obligatoire, le nom de l'écran ; pour une avance refusée, la raison du calendrier.
static func primary_tooltip(m: Control) -> String:
	if m.connection_error and m.bridge.child_pid <= 0: return "Moteur arrêté : un clic le relance, la carrière reprend à sa dernière sauvegarde."
	if not ActionObligatoire.en_attente(m.model).is_empty(): return "Courrier"
	var nom := CareerProgression.tooltip_for(continue_name(m))
	if nom == "Composition": return str(m._daily_progression().get("tooltip", nom))
	if not nom.is_empty(): return nom
	if m._live().is_empty() and Immersive.Selections.current_fixture(m.model).is_empty() and not m.model.get("meta", {}).get("canAdvanceSeason", false):
		var daily: Dictionary = m._daily_progression()
		if daily.has("tooltip") and not str(daily.tooltip).is_empty(): return str(daily.tooltip)
	return "Jour suivant : Ctrl+J"

## État en pastille courte (22 caractères au plus) quand rien ne nomme l'écran : « Moteur arrêté », « Avance indisponible ».
## Vide dès que le libellé nomme déjà l'écran (la pastille serait redondante). Ne dépend pas de l'état désactivé du bouton.
static func continue_block(m: Control) -> String:
	if m.connection_error and m.bridge.child_pid <= 0: return "Moteur arrêté"
	if not continue_name(m).is_empty() or RegleCourrier.compte(m) > 0: return ""
	var daily: Dictionary = m._daily_progression()
	return str(daily.get("state", ""))

## Libellé du bouton principal : « CONTINUER » pour une avance ordinaire, le nom de l'écran obligatoire suivi de la flèche sinon.
static func primary_text(m: Control) -> String:
	if RegleCourrier.compte(m) > 0: return "MESSAGES"
	if not ActionObligatoire.en_attente(m.model).is_empty(): return ACTION_A_FAIRE
	return CareerProgression.label_for(continue_name(m))

## Le prochain clic de Continuer lancerait le match du jour, confié au staff.
static func match_au_staff(m: Control) -> bool:
	if Immersive.Selections.nation_only(m.model) or not ConfirmationStaff.attend(m): return false
	var daily: Dictionary = m._daily_progression()
	if daily.is_empty(): return SeasonPreparation.data(m.model.get("meta", {})).is_empty()
	return str(daily.get("route", "")) in ["Préparation", "Match"]

## Libellé du bouton ROUGE qui remplace Continuer tant qu'un courrier obligatoire attend (ui/action_obligatoire.gd).
const ACTION_A_FAIRE := "ACTION À FAIRE"

static func primary_action(m: Control) -> void:
	# TRAITEMENT (avance de Continuer, fenêtre fermée par sa croix) : le clic rouvre la fenêtre, rien n'est envoyé au moteur.
	var traitement: Variant = m.get("continue_progress")
	if is_instance_valid(traitement) and traitement.rouvrir(): return
	if m.waiting and (m.last_command != "tick" or not m.queued_action.is_empty()): return
	if press_room_open(m): return
	# Moteur arrêté (processus tué, mémoire saturée…) : « Continuer » le relance au lieu de rouvrir en boucle
	# l'écran de l'événement en attente, dont aucune décision ne pourrait être enregistrée.
	if m.connection_error and m.bridge.child_pid <= 0:
		m.reconnect()
		return
	if not m._live().is_empty():
		# Après-match consulté depuis un autre écran : Continuer ramène à l'après-match (le résultat s'y valide).
		if m._live().get("finished",false) and is_instance_valid(m.contextual_director) and m.contextual_director.en_consultation(): m.contextual_director.revenir_apres_match()
		elif m._live().get("finished",false): m._command("finish_round")
		else: m._navigate("Match")
		return
	# Courrier non lu : le plus ancien d'abord, un par appui, sans avancer le temps (ui/regle_courrier.gd).
	if RegleCourrier.ouvrir_plus_ancien(m): return
	# Courrier obligatoire en attente : on l'ouvre (le plus ancien d'abord), aucune avance possible tant qu'il n'est pas traité.
	if ActionObligatoire.ouvrir(m, m.model): return
	# MESSAGES (le temps qui défile) : l'appui ouvre la Réception ; l'appui suivant avance (CONTINUER).
	if BarreTemps.clic_messages(m): return
	if m.model.meta.get("canAdvanceSeason",false):
		if not (is_instance_valid(m.contextual_director) and m.contextual_director.open_recap()): confirmer_nouvelle_saison(m)
		return
	# Jour de match confié au staff : la confirmation, sur place (« Non » ne change rien, « Oui » mène au résultat).
	if match_au_staff(m):
		ConfirmationStaff.ouvrir(m)
		return
	var daily: Dictionary = m._daily_progression()
	if not daily.is_empty():
		if daily.has("open"):
			# « La reprise » déjà ouverte : rien de neuf à ouvrir, le choix attendu s'allume (ui/signe_decision.gd).
			var preparation: Variant = m.management_ui.get("preparation")
			var deja: bool = m.route == "Préparation" and preparation is Dictionary and str(preparation.get("sub", "")) == "reprise"
			m._open_reprise_decision()
			if deja: load("res://ui/signe_decision.gd").signaler_plus_tard(m, "RepriseDecisionOptions_*")
		# Feuille de la sélection à compléter (double poste) : l'onglet Feuille de match de Sélections.
		elif daily.has("entity"): m.navigation_controller.open_entity(daily.entity)
		elif daily.has("route"):
			# Feuille incomplète alors qu'on est déjà sur la composition : le bouton ouvre la place à remplir, jamais inerte.
			if daily.route == "Composition" and m.route == "Composition": load("res://ui/immersive08/tactics_canvas.gd").montrer_la_place(m)
			else: m._navigate(daily.route)
		elif daily.has("command"):
			# Avance de Continuer : la barre note les courriers déjà là et passe en TRAITEMENT (ui/barre_temps.gd).
			var avance: bool = str(daily.command) == CareerProgression.CONTINUE_COMMAND and not m.waiting
			if avance: BarreTemps.debut_avance(m)
			m._command(daily.command, daily.payload)
			if avance: Immersive.sync_continue(m)
		# Avance refusée par le calendrier : Continuer n'est jamais inerte, il ouvre le calendrier du jour.
		elif bool(daily.get("disabled", false)) and m.route != "Calendrier": Immersive._open_current_calendar(m)
		return
	if not SeasonPreparation.data(m.model.meta).is_empty(): m._command(SeasonPreparation.command(m.model.meta),{"fromWeek":int(m.model.meta.get("week",0))})
	elif m.model.get("next") == null: m._command("finish_round")
	else: m._navigate("Match" if m.route == "Préparation" else "Préparation")

## Confirmation de la nouvelle saison : après le récap de la saison passée (« Nouvelle saison → », director.gd), ou
## directement quand le moteur ne fournit pas de récap.
static func confirmer_nouvelle_saison(m: Control) -> void:
	m.confirm("Une nouvelle saison", "Les contrats arrivés à échéance sont réglés et les mouvements de division sont appliqués. Commencer la saison suivante ?", func(): m._command("next_season",{"confirmed":true}))
