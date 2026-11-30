extends RefCounted
## Coque du jeu (main.gd) : changement d'écran (routes) et bouton
## principal « Continuer » (libellé, info-bulle, action, jour suivant).
## Fonctions statiques ; `m` est la coque (main.gd), qui garde l’état et les noms appelés de l’extérieur.
const CareerProgression = preload("res://ui/career_progression.gd")
const Immersive = preload("res://ui/immersive08/shell.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const ContinuerArrivee = preload("res://ui/continuer_arrivee.gd")

static func navigate(m: Control, target: String, remember_ui: bool, keep_subview: bool) -> void:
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
	if is_instance_valid(m.navigation_controller): m.navigation_controller.capture_current()
	if not keep_subview: forget_subpages(m, target)
	m.route = target
	for chapter: Dictionary in m.NAV_CHAPTERS:
		if target in chapter.routes: m.chapter_routes[chapter.label] = target
	ContinuerArrivee.marquer_vu(m, target)
	m._render(remember_ui)
	if is_instance_valid(m.soundscape): m.soundscape.refresh_visibility(m.route,m._match_visible())

## Referme les sous-pages mémorisées (fiche joueur, onglets, pages de Recrutement, Formation, Staff…) : le menu rouvre l'écran lui-même.
static func forget_subpages(m: Control, target: String) -> void:
	if target == "Effectif": m.set_meta("immersive08_full_player",false)
	# Fiche joueur d'une piste ou d'un Espoir : le menu rouvre l'écran lui-même.
	m.management_ui.erase("fiche_joueur")
	# Sous-page de la Composition (tireurs, espoir, renforts) : le menu rouvre l'écran lui-même.
	m.management_ui.erase("composition_page")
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
	m.management_ui.erase("charge_joueur")
	# Sous-page de l'avant-match (délégation, espoir) : refermée dès qu'on change d'écran.
	m.management_ui.erase("avant_page")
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

static func reset_reception(m: Control, selected: String) -> void:
	var inbox: Dictionary = Immersive.Reception._state(m)
	inbox.merge({"folder":0, "category":"Tous", "selected":selected, "oldest_first":false, "scroll":0, "activity_filter":"all", "expanded_threads":{}, "return_focus":false}, true)

## « Jour suivant » (petit bouton du bandeau, Ctrl+J) : un seul jour, mêmes priorités que « Continuer ».
static func next_day_available(m: Control) -> bool:
	if not m._has_career() or not m._live().is_empty(): return false
	if not Immersive.Selections.current_fixture(m.model).is_empty() or m.model.get("meta",{}).get("canAdvanceSeason",false): return false
	# Courrier obligatoire en attente : aucune avance (même d'un jour), le bouton rouge ouvre le courrier.
	if not ActionObligatoire.en_attente(m.model).is_empty(): return false
	var daily: Dictionary = m._daily_progression()
	return daily.has("command") and not bool(daily.get("disabled", false))

static func next_day_action(m: Control) -> void:
	if m.waiting: return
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
	# Courrier obligatoire en attente (match de sélection, rendez-vous, conférence…) : bouton rouge « ACTION À FAIRE », pas d'écran nommé.
	if not ActionObligatoire.en_attente(m.model).is_empty(): return ""
	if m.model.get("meta", {}).get("canAdvanceSeason", false): return "NOUVELLE SAISON"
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
	if not nom.is_empty(): return nom
	if m._live().is_empty() and Immersive.Selections.current_fixture(m.model).is_empty() and not m.model.get("meta", {}).get("canAdvanceSeason", false):
		var daily: Dictionary = m._daily_progression()
		if daily.has("tooltip") and not str(daily.tooltip).is_empty(): return str(daily.tooltip)
	return "Jour suivant : Ctrl+J"

## État en pastille courte (22 caractères au plus) quand rien ne nomme l'écran : « Moteur arrêté », « Avance indisponible ».
## Vide dès que le libellé nomme déjà l'écran (la pastille serait redondante). Ne dépend pas de l'état désactivé du bouton.
static func continue_block(m: Control) -> String:
	if m.connection_error and m.bridge.child_pid <= 0: return "Moteur arrêté"
	if not continue_name(m).is_empty(): return ""
	var daily: Dictionary = m._daily_progression()
	return str(daily.get("state", ""))

## Libellé du bouton principal : « CONTINUER » pour une avance ordinaire, le nom de l'écran obligatoire suivi de la flèche sinon.
static func primary_text(m: Control) -> String:
	if not ActionObligatoire.en_attente(m.model).is_empty(): return ACTION_A_FAIRE
	return CareerProgression.label_for(continue_name(m))

## Libellé du bouton ROUGE qui remplace Continuer tant qu'un courrier obligatoire attend (ui/action_obligatoire.gd).
const ACTION_A_FAIRE := "ACTION À FAIRE"

static func primary_action(m: Control) -> void:
	if m.waiting and (m.last_command != "tick" or not m.queued_action.is_empty()): return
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
	# Courrier obligatoire en attente : on l'ouvre (le plus ancien d'abord), aucune avance possible tant qu'il n'est pas traité.
	if ActionObligatoire.ouvrir(m, m.model): return
	if m.model.meta.get("canAdvanceSeason",false):
		m.confirm("Une nouvelle saison", "Les contrats arrivés à échéance sont réglés et les mouvements de division sont appliqués. Commencer la saison suivante ?", func(): m._command("next_season",{"confirmed":true}))
		return
	var daily: Dictionary = m._daily_progression()
	if not daily.is_empty():
		if daily.has("open"): m._open_reprise_decision()
		elif daily.has("route"): m._navigate(daily.route)
		elif daily.has("command"): m._command(daily.command, daily.payload)
		# Avance refusée par le calendrier : Continuer n'est jamais inerte, il ouvre le calendrier du jour.
		elif bool(daily.get("disabled", false)) and m.route != "Calendrier": Immersive._open_current_calendar(m)
		return
	if not SeasonPreparation.data(m.model.meta).is_empty(): m._command(SeasonPreparation.command(m.model.meta),{"fromWeek":int(m.model.meta.get("week",0))})
	elif m.model.get("next") == null: m._command("finish_round")
	else: m._navigate("Match" if m.route == "Préparation" else "Préparation")
