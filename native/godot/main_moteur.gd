extends RefCounted
## Coque du jeu (main.gd) : dialogue avec le moteur (commande envoyée, réponse reçue, refus, « Continuer » par
## tranches, affichage anticipé d'une décision, horloge du direct d'origine).
## Fonctions statiques ; `m` est la coque (main.gd), qui garde l’état et les noms appelés de l’extérieur.
const Amicaux = preload("res://ui/amicaux.gd")
const CeSoirPage = preload("res://ui/immersive08/ce_soir_page.gd")
const G = preload("res://ui/game_skin.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const CareerProgression = preload("res://ui/career_progression.gd")
const FeuilleMatch = preload("res://ui/feuille_match.gd")
const Optimistic = preload("res://ui/optimistic_decisions.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const ScreenRefresh = preload("res://ui/screen_refresh.gd")
const PortraitWarmup = preload("res://ui/portrait_warmup.gd")
const Immersive = preload("res://ui/immersive08/shell.gd")
const SeasonPreparation = preload("res://ui/immersive08/season_preparation.gd")
const RegleCourrier = preload("res://ui/regle_courrier.gd")
const SquadViews = preload("res://ui/squad_views.gd")
const Rythme = preload("res://match_rythme.gd")
const Etat = preload("res://main_etat.gd")
const MainNavigation = preload("res://main_navigation.gd")
const MainDialogues = preload("res://main_dialogues.gd")
const ContinuerArrivee = preload("res://ui/continuer_arrivee.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const TacticsRoles = preload("res://ui/immersive08/tactics_roles.gd")
const ROLE_QUEUE_REFUSAL := "role_queue_refusal"
const CAREER_REPLACEMENTS := ["new_career", "import", "recover_profile", "restore_checkpoint", "restore_previous"]
const FicheClub = preload("res://ui/immersive08/club_sheet_canvas.gd")
const AccueilPages = preload("res://ui/immersive08/accueil_pages.gd")
const ManagerPlanning = preload("res://ui/manager_planning.gd")
## « Continuer » : tranche de calcul du moteur entre deux mises à jour du panneau (date qui défile, « Arrêter »).
const CONTINUE_SLICE_MS := 700
## Commandes de lecture pure (aucun changement d'état de carrière).
const READ_ONLY_COMMANDS := ["prets_sheet", "prets_entrants_sheet", "base_joueurs", "effectif_juillet", "club_sheet", "succes_carriere", "match_sheet", "national_edition", "national_xv", "national_groupe", "competition_stats", "measure_checkpoint"]

## Réponse du moteur, après la pose éventuelle du panneau d'entrée dans le direct (main.gd, _receive_model).
static func receive(m: Control, value: Dictionary, live_opening: bool) -> void:
	var receive_us := Time.get_ticks_usec()
	# Planificateur › « Après le 1er juillet » : sa projection n'est valable que tant qu'aucune commande n'a changé la carrière
	# (délégation du directeur sportif, choix du récap, prolongation, vente…). Seule une lecture pure la garde, réussie ou non : une lecture en
	# échec ne doit pas effacer la marque de demande (sinon la page redemande en boucle au lieu d'offrir « Réessayer »).
	if not m.last_command in READ_ONLY_COMMANDS:
		m.remove_meta("plan_juillet")
		m.remove_meta("plan_juillet_demande")
	# Une lecture moteur sans changement d'état (fiche club) ne périme pas les lecteurs suspendus.
	if is_instance_valid(m.navigation_controller) and not (m.bridge.last_response_ok and m.last_command in READ_ONLY_COMMANDS): m.navigation_controller.invalidate_readers()
	if m._startup_trace and not m._startup_model_seen:
		m._startup_model_seen = true
		m._trace_startup("model.first")
	# A queued action can replace last_command below; keep this response's identity.
	var received_command: String = m.last_command
	var response_ok: bool = m.bridge.last_response_ok
	var retour_creation: bool = response_ok and received_command == "pack_select" and m.pending_route == "Création" and AccueilPages.depuis_creation(m)
	# Carrière remplacée (création, import, sauvegarde ouverte, autre identité) : interface de carrière remise à zéro.
	# `career_reopened` vaut aussi vrai quand le moteur repart sans carrière (« Nouvelle carrière ») ; la sauvegarde
	# ouverte avec un club (`last_response_reopened`) en est un cas particulier.
	var sauvegarde_ouverte: bool = (response_ok and received_command == "career_slots"
		and m.bridge.last_response_reopened and value.get("club") is Dictionary)
	var career_changed: bool = sauvegarde_ouverte or (response_ok and (received_command in CAREER_REPLACEMENTS
		or (received_command == "career_slots" and bool(m.bridge.career_reopened))
		or (m._has_career() and value.get("club") is Dictionary and SquadViews.U.career_identity(m.model) != SquadViews.U.career_identity(value))))
	var reset_career_ui: bool = career_changed
	# « Précédemment » (ligne du Bureau) : armée à chaque reprise d'une carrière existante (ouverture du jeu, sauvegarde ouverte,
	# import, retour à un point de reprise), jamais reportée d'une carrière à l'autre ; elle part dès qu'on avance (voir
	# `surveiller`, appelé plus bas, et continue_payload). Pur affichage : rien n'est écrit dans la carrière.
	var ligne_precedemment: Script = load("res://ui/immersive08/office_precedemment.gd")
	if career_changed: ligne_precedemment.armer(m, false)
	if response_ok and value.get("club") is Dictionary and (sauvegarde_ouverte or received_command in ["import", "restore_checkpoint"] or (received_command == "snapshot" and not m._reconnexion_en_cours and not m.has_meta("precedemment_demarre"))):
		if received_command == "snapshot": m.set_meta("precedemment_demarre", true)
		ligne_precedemment.armer(m, true, str(value.get("meta", {}).get("calendarToday", "")))
	# Alerte « Effectif au 1er juillet » montrée dans l'ancienne carrière : sa confirmation ne doit jamais suivre dans une autre
	# (création, import, chargement d'une sauvegarde, autre identité).
	if career_changed and is_instance_valid(m.continue_progress): m.continue_progress.alerte_vue_palier = -1
	if not career_changed:
		if received_command == "scout_mission": load("res://ui/immersive08/recherche_ciblee.gd").apres_reponse(m, response_ok, value)
		if response_ok and received_command == "snapshot" and value.get("club") is Dictionary and m.has_meta("recherche_ciblee_envoi"):
			load("res://ui/immersive08/recherche_ciblee.gd").apres_relance(m, value)
		if m.has_meta("staff_contract_observer"):
			load("res://ui/staff_career_view.gd").contract_response(m, received_command, response_ok, value)
	var route_before: String = m.route
	var model_before: Dictionary = m.model
	var reception_id := ""
	if received_command == CareerProgression.CONTINUE_COMMAND and is_instance_valid(m.continue_progress):
		if response_ok and value.get("meta", {}).get("advanceUntilEvent") is Dictionary:
			# Imprévu : la fenêtre d'avance cède tout de suite la place à celle de l'imprévu (ui/imprevu_fenetre.gd).
			var arret: Variant = value.meta.advanceUntilEvent.get("stop")
			if arret is Dictionary and str(arret.get("kind", "")) in ["imprevu", "dilemme"]: m.continue_progress.dismiss()
			else: m.continue_progress.finish(value.meta.advanceUntilEvent, value)
		else: m.continue_progress.dismiss()
	if received_command == CareerProgression.CONTINUE_COMMAND and m._decision_due(value, response_ok): m.call_deferred("_open_reprise_decision")
	if response_ok and (received_command in ["advance_day", CareerProgression.CONTINUE_COMMAND, "preseason_advance", "finish_round", "next_season", "national_play_match"] or SeasonPreparation.is_advance(received_command)):
		reception_id = Immersive.Reception.new_priority(m.model, value)
	# Keep one uninterrupted wait when the player's action follows an automatic tick
	# or a light decision: the queued command keeps the same panel.
	# Entrée dans le direct : le panneau reste affiché jusqu'à la fin de la construction de la scène (retiré plus bas).
	if not live_opening and (not response_ok or m.queued_action.is_empty() or not (received_command == "tick" or Etat.shows_wait_panel(str(m.queued_action.get("command", ""))))):
		m.command_wait_overlay.dismiss()
	SquadViews.U.remember(m)
	# « Ce soir » : le direct se ferme avec la fin de match, ses notes sont gardées pour l'écran du soir.
	if response_ok and received_command == "finish_round" and model_before.get("live") is Dictionary and model_before.live.get("direct") is Dictionary and model_before.live.direct.get("notes") is Dictionary:
		m.set_meta("ce_soir_notes", model_before.live.direct.notes.duplicate(true))
	m.model = value
	# Autre carrière : la mémoire de « Continuer » ne la suit pas (réouverture à l'identique : conservée).
	# Moteur reparti sans carrière (« Nouvelle carrière ») : rien n'est encore remplacé, la création peut être annulée.
	var sans_carriere_ouverte: bool = received_command == "career_slots" and not value.get("club") is Dictionary
	if reset_career_ui and not sans_carriere_ouverte and value.get("meta", {}).get("careerReloadUnchanged", false) != true:
		ContinuerArrivee.reinitialiser(m)
	m.optimistic_edits = []
	# Décisions mises en file dans la carrière quittée (désignations, réponse de courrier…) : jamais envoyées à la nouvelle.
	if career_changed:
		m.set_meta("generation_carriere", int(m.get_meta("generation_carriere", 0)) + 1)
		m.queued_action.clear()
		if m.has_meta("club_mail_reply_navigation"): m.remove_meta("club_mail_reply_navigation")
		# Panneau d'attente laissé par une action de l'ancienne carrière (sauvegarde, avance) mise en file puis abandonnée.
		if not live_opening: m.command_wait_overlay.dismiss()
	# Le pont émet ensuite command_failed pour ce refus accompagné d'un modèle confirmé.
	if not response_ok and not m.queued_action.is_empty(): m.set_meta(ROLE_QUEUE_REFUSAL, true)
	# Décision suivante déjà en file et déjà affichée : elle reste affichée jusqu'à sa propre réponse.
	if response_ok and m.queued_action.get("optimistic") is Array: m.model = Optimistic.apply(m.model, m.queued_action.optimistic)
	load("res://ui/immersive08/office_precedemment.gd").surveiller(m)
	if m.model.get("meta", {}).has("seasonStartYear"): SeasonLabel.start_year = int(m.model.meta.seasonStartYear)
	# Écrans de transfert : l'affaire change d'étape, la page suit (rien ne s'affiche ici, le rendu qui suit la lit).
	if response_ok and (received_command.begins_with("affaire_") or received_command in ["transfer_budget_extension", "sale_answer"]): load("res://ui/immersive08/transfert_kit.gd").apres_reponse(m, received_command, response_ok)
	var pret_actualise: bool = response_ok and received_command == "academy_loan" and load("res://ui/immersive08/formation_pages.gd").apres_pret(m)
	if response_ok and received_command == "academy_intake_confirm": m.management_ui.erase("academy_intake_draft")
	if received_command == "manager_plan_scenario": ManagerPlanning.solder_hypothese(m, response_ok)
	if m.decision_feedback != null: m.decision_feedback.complete(received_command, response_ok, value)
	if not m.preferences_loaded and not str(m.model.get("meta", {}).get("dataDir", "")).is_empty():
		m.preferences_loaded = true
		m.user_preferences.load_profile(str(m.model.meta.dataDir))
		if m.soundscape_ready: m.sound_profile_loaded = m.soundscape.load_profile(str(m.model.meta.dataDir))
		m._apply_user_preferences()
	SquadViews.U.sync(m, reset_career_ui)
	# Marques de la Réception (lu, favori, archivé) gardées entre deux lancements : ui/immersive08/reception_memoire.gd.
	if received_command != "tick": Immersive.Reception.Memoire.recevoir(m, received_command, response_ok)
	if response_ok and received_command == CareerProgression.CONTINUE_COMMAND and is_instance_valid(m.continue_progress) and m.continue_progress.visible:
		m.continue_progress.ajouter_recus(load("res://ui/barre_temps.gd").messages_recus(m))
	if reset_career_ui:
		if str(m.queued_action.get("command", "")) in ["scout_mission", "staff_renew", "staff_hire", "staff_employment_renew", "staff_employment_hire"]:
			m.queued_action.clear()
		if is_instance_valid(m.navigation_controller): m.navigation_controller.reset()
		FicheClub.invalidate(m)
		for key in ["press_draft_context", "press_draft_choices", "press_sujets", "press_mail_origin", "recherche_ciblee_brouillons", "recherche_ciblee_envoi", "staff_contract_observer"]:
			if m.has_meta(key): m.remove_meta(key)
	elif response_ok and (received_command == "finish_round" or (_result_confirmed(value) and not _result_confirmed(model_before))):
		FicheClub.invalidate(m)
	elif response_ok and received_command == "academy_loan":
		var loans: Array = value.get("clubLife", {}).get("academyPathways", {}).get("loans", [])
		var loan: Dictionary = loans.back() if not loans.is_empty() else {}
		FicheClub.invalidate(m, [int(loan.from), int(loan.to)] if loan.has("from") and loan.has("to") else [])
	if m.model.get("meta", {}).get("catalogue") is Array:
		m.catalogue = m.model.meta.catalogue.duplicate(true)
	# Les panneaux du direct peuvent survivre à la panne ; leurs commandes appartenaient à l’ancien moteur.
	if received_command == "snapshot" and m._reconnexion_en_cours:
		m._reconnexion_en_cours = false
		if response_ok and is_instance_valid(m.contextual_director): m.contextual_director.oublier_demandes_match()
	m.waiting = false
	if SeasonPreparation.is_advance(received_command): SeasonPreparation.show_pending(m, false)
	if m.bridge.child_pid > 0 and not m.bridge._stopping: m.connection_error = false
	if m._has_career():
		m.accent = Color("106d43") if Immersive.Selections.nation_only(m.model) else Color(G.identity(m.model.club).get("color", "#d43e47"))
	if not m.export_path.is_empty() and not m._write_export():
		if live_opening: m.command_wait_overlay.dismiss()
		if is_instance_valid(m.soundscape): m.soundscape.observe_model(m.model,m.route,received_command,m._match_visible(),response_ok)
		return
	if m.bridge.last_response_ok and received_command != "competition_editor_preview": m.last_error = ""
	if response_ok:
		var arrivee: Dictionary = {}
		# Raison de l'arrivée de ce clic, remise à jour à TOUS les arrêts (obligatoire, imposée, libre) ; candidats du tirage effacés.
		if received_command == CareerProgression.CONTINUE_COMMAND:
			m.set_meta(ContinuerArrivee.META_RAISON, ContinuerArrivee.raison(value, reception_id))
			m.set_meta(ContinuerArrivee.META_CANDIDATS, [])
		if m.pending_route.is_empty() and received_command == CareerProgression.CONTINUE_COMMAND: arrivee = ContinuerArrivee.arrivee(m, model_before, value, reception_id)
		if not m.pending_route.is_empty(): m.route = m.pending_route
		m.pending_route = ""
		# Avance ordinaire terminée de « Continuer » : écran choisi parmi ceux où il y a du neuf (ui/continuer_arrivee.gd).
		if not arrivee.is_empty():
			if bool(arrivee.get("oublier", true)): MainNavigation.arrive_at(m, str(arrivee.route))
			else: m.route = str(arrivee.route)
		elif m._has_career() and (received_command in ["new_career", "next_season", "finish_round", "restore_checkpoint", "restore_previous"] or not reception_id.is_empty()):
			m._reset_reception(reception_id)
			if m.has_meta("press_mail_origin"): m.remove_meta("press_mail_origin")
			m.route = "Réception"
		# Arrêt « À noter » de « Continuer » (façon FM) : tous les éléments du jour sont en Réception, le plus récent en tête.
		elif received_command == CareerProgression.CONTINUE_COMMAND and m._stop_kind(m.model) == "a_noter":
			m._reset_reception()
			m.route = "Réception"
		# Arrêt informatif (veille, rapport médical, mi-saison, marché, recruteur, courrier du club) : l'écran utile
		# s'ouvre directement (ui/club_mail.gd), comme dans Football Manager.
		elif received_command == CareerProgression.CONTINUE_COMMAND and m._stop_kind(m.model) == "info":
			var info_route := ClubMail.stop_route(m, m.model.meta.advanceUntilEvent.stop)
			if not info_route.is_empty(): m.route = info_route
		# Jour de match, feuille à faire : l'arrêt du moteur désigne la Composition, on y arrive tout de suite (un clic, pas
		# un jour passé sur place puis un second appui).
		elif received_command == CareerProgression.CONTINUE_COMMAND and m._stop_kind(m.model) == "match" and str(m.model.meta.advanceUntilEvent.stop.get("ecran", "")) == "Composition" and FeuilleMatch.incomplete(m.model.meta):
			MainNavigation.arrive_at(m, "Composition")
		# Mémoire de « Continuer » : le dernier écran où il a mené (tirage varié ou écran imposé par le moteur).
		if received_command == CareerProgression.CONTINUE_COMMAND and arrivee.is_empty() and m.route != route_before:
			ContinuerArrivee.memoriser_destination(m, m.route)
			if m.route != ContinuerArrivee.BUREAU: m.set_meta(ContinuerArrivee.META_SERIE_BUREAU, 0)
	if m.bridge.last_response_ok and m.last_command in ["new_career","next_season","import","restore_checkpoint"] and m._has_career():
		m.table_division = str(m.model.meta.get("leagueId", "elite"))
	# Une blessure à la séance peut laisser la feuille à compléter sans ouvrir le match.
	if response_ok and received_command == "begin_match" and m._live().is_empty() and FeuilleMatch.incomplete(m.model.meta):
		if m.queued_action.get("command") == "delegate":
			m.queued_action.clear()
			m.command_wait_overlay.dismiss()
		MainNavigation.arrive_at(m, "Composition")
	if response_ok and received_command == "match_talk_continue" and m._live().is_empty():
		m.route = "Réception"
	# Amical validé (ni résultat officiel ni presse) : retour au Bureau.
	if response_ok and received_command in ["finish_round", "match_talk_continue"] and m._live().is_empty() and model_before.get("live") is Dictionary and Amicaux.est(model_before.get("next")):
		MainNavigation.arrive_at(m, "Bureau")
	# « Ce soir » : après un match officiel fini, le moment du soir (Gabi, joueurs, prochain adversaire, arrêt doux) avant la Réception.
	elif response_ok and received_command == "finish_round" and m._has_career() and m._live().is_empty() and model_before.get("live") is Dictionary and not CeSoirPage.donnees(m).is_empty():
		MainNavigation.arrive_at(m, "Ce soir")
	var mentorat_affecte: bool = response_ok and received_command == "staff_mentor_assign" and load("res://ui/immersive08/club_pages.gd").apres_affectation(m)
	var contextual_handled: bool = is_instance_valid(m.contextual_director) and m.contextual_director.sync(received_command, response_ok)
	if contextual_handled:
		pass
	elif retour_creation:
		AccueilPages.fermer(m)
	elif m.last_command == "tick" and m.route not in ["Accueil", "Création"]:
		m._update_live_bar()
		if m.route == "Bureau": Immersive.Office.update_live_card(m)
		if is_instance_valid(m.match_screen): m.match_screen.update_frame(m.model)
	else:
		# Le passage de l'avant-match (hors coque) au direct (dans la coque), ou l'inverse, redessine tout l'écran.
		var coque_change: bool = m.route == "Match" and Immersive.avant_match_hors_coque(m) != bool(m.get_meta("hors_coque", false))
		if m.route == "Match" and is_instance_valid(m.match_screen) and not coque_change:
			m._update_live_bar()
			m._update_header_date()
			m.match_screen.update_frame(m.model)
		# Changement d'écran, de boîte de réception, de carrière ou avance du calendrier : toujours le rendu complet.
		else: m._refresh_after_response(response_ok, reset_career_ui or mentorat_affecte or coque_change or pret_actualise or m.route != route_before or not reception_id.is_empty() or received_command in ["next_season", "finish_round", "advance_day", CareerProgression.CONTINUE_COMMAND] or SeasonPreparation.is_advance(received_command))
	if response_ok and received_command == "epcr_validate": Immersive.EuropePage.recevoir_modele(value, m)
	if m.bridge.last_response_ok:
		if is_instance_valid(m.status):
			m.status.text = m._status_line_text()
			m.status.add_theme_color_override("font_color",Color("f1b6a9") if m._status_has_error() else G.MUTED)
			m._refit_status()
		if is_instance_valid(m.root_content) and m.decision_feedback != null:
			var feedback_button: Button = m.root_content.find_child("DecisionFeedbackButton", true, false)
			if feedback_button != null: m.decision_feedback.refresh_control(feedback_button)
		# Prolongation envoyée depuis la discussion (fenêtre ContractOffer restée ouverte) : la réponse est dans son fil.
		var discussion_ouverte: bool = m.last_command == "extend_contract" and m.get_node_or_null("ContractOffer") != null
		if m.last_command in ["recruit","extend_contract"] and not discussion_ouverte and m.model.get("meta",{}).get("negotiation") is Dictionary:
			var offer: Dictionary = m.model.meta.negotiation
			m.notice("La réponse du joueur", str(offer.get("message","La négociation est enregistrée.")))
		if m.last_command=="promote_cover" and m.model.meta.get("coverage") is Dictionary:
			m.notice("Renforts signés",str(m.model.meta.coverage.get("message","La feuille a été complétée.")))
		if m.last_command=="recover_profile" and not str(m.model.meta.get("recoveryBackup","")).is_empty():
			m.notice("Le profil d'origine est conservé","Copie de sécurité :\n"+str(m.model.meta.recoveryBackup)+"\n\nTu peux maintenant créer ou importer une carrière.")
	# Réponse à un mail du club qui mène à un écran (négocier, prolonger, préserver un joueur).
	if response_ok and received_command == "club_mail_reply": ClubMail.after_reply(m)
	# Ligne « ✓ Sauvegardé <date> » du pied du rail (succès comme échec d'écriture).
	if is_instance_valid(m.root_content): Immersive.refresh_save_line(m)
	m.call_deferred("_refresh_coach")
	if is_instance_valid(m.soundscape): m.soundscape.observe_model(m.model,m.route,received_command,m._match_visible(),response_ok)
	# Portraits de l'effectif fabriqués en tâche de fond, interface au repos : la 1re Composition ou le
	# 1er Effectif n'a plus à les décoder d'un bloc (ui/portrait_warmup.gd). Rien pendant le direct.
	if response_ok and received_command != "tick": PortraitWarmup.schedule(m)
	m._record_timing(received_command, receive_us)
	if live_opening: m.command_wait_overlay.dismiss()
	if response_ok: _send_queued_action(m)
	if response_ok and received_command != "tick": Immersive.Reception.Memoire.envoyer_etoiles(m)
	# Fiche cliquée pendant cette requête (navigation_controller.open_entity) : ouverte maintenant que la page est à jour.
	if is_instance_valid(m.navigation_controller): m.navigation_controller.call_deferred("reprendre_differee")

static func _send_queued_action(m: Control) -> void:
	if m.closing or m.waiting or m.queued_action.is_empty(): return
	var next: Dictionary = m.queued_action.duplicate(true)
	m.queued_action.clear()
	# « Confier la fin » resté en file derrière une minute qui a fini le match : plus rien à confier, jamais envoyé.
	if next.command == "delegate" and m.model.get("live") is Dictionary and bool(m.model.live.get("finished", false)):
		m.command_wait_overlay.dismiss()
		return
	var suite_roles: Array = next.get("suite_roles", [])
	if not suite_roles.is_empty():
		m.queued_action = suite_roles.pop_front()
		if not suite_roles.is_empty(): m.queued_action["suite_roles"] = suite_roles
	if next.command == "set_tactics" and next.payload.has("roles"):
		var tactics: Dictionary = m.model.get("tactics", {})
		for key: String in ["attack", "defense"]:
			if tactics.has(key): next.payload[key] = tactics[key]
	if next.has("mail_navigation_revision"): m.set_meta("club_mail_reply_navigation", next.mail_navigation_revision)
	m.set_meta("envoi_de_file", true)
	m._command(next.command, next.payload, next.get("target_route", ""))
	m.remove_meta("envoi_de_file")

static func _roles_after_refusal(model: Dictionary, queued: Dictionary) -> Array[Dictionary]:
	var roles := TacticsRoles.view(model)
	var valid: Array[Dictionary] = []
	if not roles.get("editable", false): return valid
	var role_ids: Array = roles.get("roles", []).map(func(role: Dictionary) -> Variant: return role.get("id"))
	var player_ids: Array = model.get("squad", []).map(func(player: Dictionary) -> Variant: return player.get("id"))
	var actions: Array = [queued]
	actions.append_array(queued.get("suite_roles", []))
	for action: Dictionary in actions:
		var changes: Variant = action.get("payload", {}).get("roles")
		if action.get("command") != "set_tactics" or not changes is Dictionary or changes.is_empty(): continue
		var applicable := true
		for role: Variant in changes:
			var player: Variant = changes[role]
			if role not in role_ids or (player != null and player not in player_ids):
				applicable = false
				break
		if applicable:
			valid.append({"command":action.command, "payload":action.payload, "target_route":action.get("target_route", "")})
	return valid

static func _result_confirmed(model: Dictionary) -> bool:
	var cadence: Variant = model.get("meta", {}).get("calendarCadence")
	return cadence is Dictionary and cadence.get("resultConfirmed", false) == true

static func record_timing(m: Control, command: String, receive_us: int) -> void:
	if not m._timing_trace: return
	var now := Time.get_ticks_usec()
	var bridge_timing: Dictionary = m.bridge.last_timing
	var entry := {"command": command, "rafraichissement": m.last_refresh, "rendu_ms": (now - receive_us) / 1000.0, "moteur_ms": bridge_timing.get("moteur_ms", 0.0), "analyse_ms": bridge_timing.get("analyse_ms", 0.0), "composition_ms": bridge_timing.get("composition_ms", 0.0), "sections": bridge_timing.get("sections", []).size(), "file_ms": bridge_timing.get("file_ms", 0.0), "octets": bridge_timing.get("octets", 0), "total_ms": (now - m._command_sent_us) / 1000.0 if m._command_sent_us > 0 else 0.0, "route": m.route}
	m._command_sent_us = 0
	m.timing_log.append(entry)
	print("CD_TIMING ", JSON.stringify(entry))

## Décision de la préparation attendue (arrêt ou refus de « Continuer », reprise.cjs) : « La reprise » s'ouvre
## d'elle-même, comme une décision en attente dans Football Manager.
static func decision_due(value: Dictionary, ok: bool) -> bool:
	var advance: Variant = value.get("meta", {}).get("advanceUntilEvent")
	if ok and advance is Dictionary and advance.get("stop") is Dictionary and str(advance.stop.get("kind", "")) == "decision": return true
	return not ok and not (value.get("clubLife", {}).get("reprise", {}).get("due", []) as Array).is_empty()

## Réponse à une demande discrète (consignes « Express » du direct) : le modèle suit, sans toucher à l'attente, à la
## commande en cours ni à la file. Une décision du joueur déjà affichée d'avance reste affichée.
static func recevoir_discret(m: Control, erreur: String) -> void:
	if m.closing or m.bridge.model.is_empty(): return
	# Refus du moteur : le message habituel (la pastille s'éteint avec le modèle).
	if not erreur.is_empty(): refuse_action(m, erreur)
	var value: Dictionary = m.bridge.model
	if not m.optimistic_edits.is_empty(): value = Optimistic.apply(value, m.optimistic_edits)
	if m.queued_action.get("optimistic") is Array: value = Optimistic.apply(value, m.queued_action.optimistic)
	m.model = value
	if is_instance_valid(m.match_screen): m.match_screen.update_frame(m.model)

static func send_command(m: Control, command: String, payload: Dictionary, target_route: String) -> bool:
	if m.closing: return false
	# Consigne réglée à la main : l'envoi « Express » encore à faire sur cet axe est retiré (l'ordre des clics fait foi).
	# Au clic seulement : un ordre repris dans la file a déjà été compté, le recompter effacerait un choix plus récent.
	var express: Variant = m.management_ui.get("match_express")
	if express is Dictionary and not m.has_meta("envoi_de_file"):
		load("res://ui/contextual/match_consignes_express.gd").action_du_joueur(express, command, payload)
	if m.connection_error or m.bridge.child_pid <= 0 or m.bridge._stopping:
		if command == "league_benchmark": m.management_ui.erase("league_benchmark_requested")
		return false
	# Courrier non lu ou à trancher : aucune avance du temps, quel que soit le chemin ; le courrier s'ouvre à la place.
	if (command in ["advance_until_event", "advance_day", "preseason_advance", "next_season"] or SeasonPreparation.is_advance(command)) \
			and (RegleCourrier.ouvrir_plus_ancien(m) or ActionObligatoire.ouvrir(m, m.model)): return false
	# Étoiles et enveloppe ouverte dites au moteur avant que le temps passe : l'avance part aussitôt après (file d'une action).
	if (command in ["advance_until_event", "advance_day", "preseason_advance", "next_season"] or SeasonPreparation.is_advance(command)) \
			and not m.waiting and m.queued_action.is_empty() and Immersive.Reception.Memoire.envoyer_etoiles(m, true):
		m.queued_action = {"command": command, "payload": payload.duplicate(true), "target_route": target_route}
		return true
	# Les avances de préparation (jusqu'à 4 semaines) s'arrêtent aussi à l'arrivée d'un courrier.
	if SeasonPreparation.is_advance(command) and RegleCourrier.active(): payload = payload.merged({"courrier": true})
	if m.waiting:
		if command == "tick": return false
		# Chaque désignation doit parvenir au moteur dans l'ordre des clics.
		if command == "set_tactics" and payload.has("roles") and m.last_command != "snapshot" and not Etat.shows_wait_panel(m.last_command):
			var role_action := {"command":command, "payload":payload.duplicate(true), "target_route":target_route}
			if m.queued_action.is_empty(): m.queued_action = role_action
			else:
				var suite_roles: Array = m.queued_action.get("suite_roles", [])
				suite_roles.append(role_action)
				m.queued_action["suite_roles"] = suite_roles
			return true
		# Le même formulaire reste ouvert jusqu'à la réponse, y compris si l'affectation est encore en file.
		if command == "staff_mentor_assign" and (m.last_command == command or m.queued_action.get("command", "") == command): return false
		# Bascule ou sélection simple : affichée tout de suite, envoyée après la réponse en cours. Une nouvelle
		# valeur pour le même réglage remplace celle en file (sa charge utile est lue sur le modèle déjà retouché).
		var early := Optimistic.edits(command, payload, m.model)
		if not early.is_empty() and m.last_command not in ["snapshot", "tick"] and not Etat.shows_wait_panel(m.last_command) and (m.queued_action.is_empty() or (not m.queued_action.has("suite_roles") and str(m.queued_action.get("command", "")) == command and m.queued_action.get("optimistic") is Array and Optimistic.same_paths(m.queued_action.optimistic, early))):
			m.queued_action = {"command":command, "payload":payload.duplicate(true), "target_route":target_route, "optimistic":early}
			m.model = Optimistic.apply(m.model, early)
			m.call_deferred("_render_optimistic", early)
			return true
		# Après un tick ou une décision légère, la décision suivante attend son tour.
		# La même décision répétée n’attend pas : sa charge utile a été lue sur le
		# modèle d’avant la réponse en cours et écraserait celle-ci (ex. set_tactics).
		if (m.last_command == "tick" or (not Etat.shows_wait_panel(m.last_command) and command != m.last_command)) and m.last_command != "snapshot" and m.queued_action.is_empty():
			m.queued_action = {"command":command,"payload":payload.duplicate(true),"target_route":target_route}
			m._present_command_wait(command)
			return true
		if m.last_command == "snapshot": return false
		var active_command := str(m.queued_action.get("command", m.last_command))
		if not m.command_wait_overlay.visible or command != active_command:
			m._refuse_action("Une décision est déjà en cours. Cette nouvelle action n'a pas été retenue ; réessaie après sa réponse.")
		return false
	# La fiche d'un club est une lecture moteur sans changement d'état : les lecteurs suspendus
	# (rencontre ouverte avant la fiche, etc.) restent valides et le retour arrière les restitue.
	if is_instance_valid(m.navigation_controller) and command not in READ_ONLY_COMMANDS: m.navigation_controller.invalidate_readers()
	m.waiting = true
	m.last_command = command
	if m._timing_trace: m._command_sent_us = Time.get_ticks_usec()
	m.pending_route = target_route
	if SeasonPreparation.is_advance(command): SeasonPreparation.show_pending(m, true)
	var edits := Optimistic.edits(command, payload, m.model)
	var shown := not edits.is_empty() and Optimistic.applied(m.model, edits)
	# Avant toute retouche : la décision se mesure par rapport au modèle confirmé.
	if m.decision_feedback != null: m.decision_feedback.begin(command, payload, m.bridge.model if shown and not m.bridge.model.is_empty() else m.model)
	m.optimistic_edits = edits
	if not edits.is_empty() and not shown:
		m.model = Optimistic.apply(m.model, edits)
		m.call_deferred("_render_optimistic", edits)
	if command == CareerProgression.CONTINUE_COMMAND:
		payload = m._continue_payload(str(payload.get("fromDate", "")))
		m.continue_progress.begin(m._continue_context(), not m.user_preferences.data.reduced_motion)
	# Match confié au staff : le premier panneau d'attente est déjà celui de la simulation, sans « coup d'envoi ».
	else: m._present_command_wait("delegate" if command == "begin_match" and bool(payload.get("delegated", false)) else command)
	m.bridge.send(command, payload)
	return m.waiting

## Affichage anticipé d'une décision (ou retour au modèle confirmé après un refus) : l'écran en cours est redessiné
## sans attendre le moteur. Les scènes contextuelles et le match gardent leur propre rafraîchissement.
## `edits` : retouches affichées ; l'écran n'est pas redessiné s'il ne lit aucune de leurs sections (ScreenRefresh),
## et reste alors construit hors attente, ce qui permet aussi de le garder à la confirmation.
static func render_optimistic(m: Control, edits: Array) -> void:
	if m.closing or not m._has_career() or m.route in ["Accueil", "Création", "Match"]: return
	if is_instance_valid(m.contextual_director) and m.contextual_director.active(): return
	if m.refresh_by_screen and not edits.is_empty() and m._screen_current() and not ScreenRefresh.concerns(m.route, ScreenRefresh.edit_ids(edits)):
		m.last_refresh = ScreenRefresh.NONE
		return
	m._render(false)

## Vrai si l'écran affiché est celui du dernier rendu complet noté, pour la même route et le même jour.
static func screen_current(m: Control) -> bool:
	if m._screen_stamp.is_empty() or not is_instance_valid(m.root_content): return false
	var now: Dictionary = m._screen_state()
	return m._screen_stamp.content == now.content and m._screen_stamp.route == now.route and m._screen_stamp.day == now.day

static func screen_state(m: Control) -> Dictionary:
	return ScreenRefresh.stamp(m.root_content.get_instance_id() if is_instance_valid(m.root_content) else 0, m.route, m.waiting, m.model, m.last_error, m.connection_error, m._status_has_error(), m._storage_has_error())

## Après une réponse acceptée : rendu complet, sauf si l'écran affiché ne lit aucune section changée
## (table ui/screen_refresh.json) et a été construit dans le même état (hors attente, même jour, même erreur). Les
## éléments vivants hors de l'écran (bandeau du direct, date, état, Gabi) sont mis à jour dans les deux cas.
static func refresh_after_response(m: Control, response_ok: bool, force_full: bool) -> void:
	m.last_refresh = ScreenRefresh.FULL
	if m.refresh_by_screen and response_ok and not force_full and m._has_career():
		m.last_refresh = ScreenRefresh.plan(m.route, m._screen_stamp, m._screen_state(), m.bridge.last_changes, m.bridge.last_full_model)
	if m.last_refresh == ScreenRefresh.FULL:
		# « Ton club » (création) : l'aperçu reçu ne refait que sa colonne, une frappe en cours n'est pas perdue.
		if response_ok and m.last_command == "club_preview" and load("res://ui/immersive08/creation_club_identite.gd").recevoir_apercu(m): return
		# Lecture de fond (fiche du club adverse, demandée à la 1re ouverture de la Préparation) arrivée pendant un
		# clic : redessiner supprimerait le bouton enfoncé et le clic serait perdu. Même chose pour l'estimation de la
		# vitesse à la création (hors READ_ONLY_COMMANDS : les lecteurs suspendus restent périmés comme avant).
		if m.pointer_held and (m.last_command in READ_ONLY_COMMANDS or m.last_command in ["league_benchmark", "club_preview", "start_challenges"]): render_on_release(m)
		else: m._render(false)
		return
	m._update_live_bar()
	m._update_header_date()

## Rendu complet reporté au relâchement de la souris ; abandonné si le clic a déjà reconstruit l'écran. La fiche ou
## l'estimation reçue est mise en cache tout de suite : la réponse suivante la retire du modèle. Après une estimation,
## le rendu attend aussi la fin de la commande lancée par le clic (« Création en cours… » reste tel quel).
static func render_on_release(m: Control) -> void:
	Immersive.ClubSheet.cached(m, -1)
	load("res://ui/league_detail_view.gd").benchmark(m)
	# Aperçu du club et défis de départ (création) : gardés tout de suite, la réponse suivante les retire du modèle.
	var apercu: Variant = m.model.get("meta", {}).get("clubPreview") if m.model.get("meta") is Dictionary else null
	if apercu is Dictionary: load("res://ui/creation_options/kit.gd").preview(m, int(apercu.get("club", -1)))
	load("res://ui/creation_options/defis.gd").liste(m)
	var estimation: bool = m.last_command == "league_benchmark"
	var shown: int = m.root_content.get_instance_id() if is_instance_valid(m.root_content) else 0
	var tree := m.get_tree()
	while is_instance_valid(m) and not m.closing and (m.pointer_held or (estimation and m.waiting)): await tree.process_frame
	if is_instance_valid(m) and not m.closing and is_instance_valid(m.root_content) and m.root_content.get_instance_id() == shown: m._render(false)

## « Continuer » : tranches partielles (le moteur répond au bout de CONTINUE_SLICE_MS avec la date atteinte),
## arrêts réglés dans les préférences. Les arrêts obligatoires (match, rendez-vous, presse) ne se règlent pas.
static func continue_payload(m: Control, from_date: String) -> Dictionary:
	load("res://ui/immersive08/office_precedemment.gd").armer(m, false)
	var stops := CareerProgression.continue_stops(m.user_preferences.data)
	# L'avance de plusieurs jours s'arrête au jour où un courrier arrive (ui/regle_courrier.gd).
	if RegleCourrier.active(): stops.courrier = true
	# Complet et Équilibré, tout est lu et tranché : ce qui a été lu en Réception ne redemande pas un appui sur place (continuer.cjs).
	if stops.get("rythme", "") != "express" and RegleCourrier.active() and RegleCourrier.compte(m) == 0 and RegleCourrier.decisions(m.model).is_empty(): stops.dejaLu = true
	# Alerte « Effectif au 1er juillet » réellement montrée par la dernière arrivée : le moteur la marque vue (jamais avant).
	var vue: int = int(m.continue_progress.alerte_vue_palier) if is_instance_valid(m.continue_progress) else -1
	if vue >= 0: stops.alerteVue = vue
	return {"fromDate": from_date, "budgetMs": CONTINUE_SLICE_MS, "partial": true, "stops": stops}

static func continue_context(m: Control) -> Dictionary:
	var meta: Dictionary = m.model.get("meta", {}) if m.model.get("meta") is Dictionary else {}
	var next: Variant = m.model.get("next")
	var info := {}
	if next is Dictionary and str(next.get("date", "")).length() >= 10:
		var club_id: Variant = m.model.get("club", {}).get("id") if m.model.get("club") is Dictionary else null
		var home: Dictionary = next.get("home", {}) if next.get("home") is Dictionary else {}
		var away: Dictionary = next.get("away", {}) if next.get("away") is Dictionary else {}
		var opponent: Dictionary = away if home.get("id") == club_id else home
		info = {"date": str(next.date).substr(0, 10), "opponent": str(opponent.get("name", ""))}
	return {"date": str(meta.get("calendarToday", "")), "accent": m.accent, "next": info if not info.is_empty() else null, "notes": m._command_wait_context("continue").notes, "note_seed": Time.get_ticks_msec() / 4600, "model": m.model}

## Tranche reçue : la date défile ; on demande la suite, ou l'arrêt si le joueur l'a demandé (les jours passés
## sont alors écrits par le moteur avant sa réponse).
static func continue_progressed(m: Control, progress: Dictionary) -> void:
	if not m.waiting or m.last_command != CareerProgression.CONTINUE_COMMAND or m.closing: return
	m.continue_progress.advance_to(progress)
	BarreTemps.sur_tranche(m, progress)
	var parts := str(progress.get("today", "")).split("-")
	if is_instance_valid(m.header_date) and parts.size() == 3 and int(parts[1]) in range(1, 13):
		m.header_date.text = "%s %s %s" % [parts[2], ["JANV.","FÉVR.","MARS","AVR.","MAI","JUIN","JUIL.","AOÛT","SEPT.","OCT.","NOV.","DÉC."][int(parts[1])-1], parts[0]]
	var today := str(progress.get("today", ""))
	if m.continue_progress.stopping: m.bridge.send(CareerProgression.CONTINUE_COMMAND, {"fromDate": today, "stop": true})
	else: m.bridge.send(CareerProgression.CONTINUE_COMMAND, m._continue_payload(today))

## Vrai si ce modèle ouvre l’écran du match en direct (scène 3D) : rencontre en cours, aucune causerie au
## vestiaire, direct pas encore affiché. Après le coup d’envoi ou la causerie d’avant-match.
static func opens_live_view(m: Control, value: Dictionary) -> bool:
	var live: Variant = value.get("live")
	if not live is Dictionary or live.is_empty(): return false
	if is_instance_valid(m.contextual_director) and m.contextual_director.active() and m.contextual_director.kind == "live": return false
	var talks: Variant = value.get("clubLife", {}).get("matchTalks", {}) if value.get("clubLife") is Dictionary else {}
	return not (talks is Dictionary and talks.get("scene") is Dictionary)

static func refuse_action(m: Control, message: String) -> void:
	# A local refusal must not complete or discard the actual in-flight action.
	if is_instance_valid(m.soundscape): m.soundscape.notify_error()
	m.set_meta("refus_acquitte", false)
	m.last_error = message
	if is_instance_valid(m.status):
		m.status.text = "ACTION NON EFFECTUÉE · " + message
		m.status.add_theme_color_override("font_color", Color("f1b6a9"))
	if not (is_instance_valid(m.contextual_director) and m.contextual_director.active()):
		var acquitter := func(): m.set_meta("refus_acquitte", true)
		MainDialogues.notice(m, "Ta décision n'a pas été appliquée", message, acquitter)

static func failed(m: Control, message: String) -> void:
	ManagerPlanning.solder_hypothese(m, false)
	var model_refusal := m.has_meta(ROLE_QUEUE_REFUSAL)
	if model_refusal: m.remove_meta(ROLE_QUEUE_REFUSAL)
	var connection_lost: bool = m.bridge.child_pid <= 0 or m.bridge._stopping
	# Moteur déjà signalé arrêté : une seconde annonce de la même coupure ne refait rien.
	if connection_lost and m.connection_error: return
	var scout_pending := m.has_meta("recherche_ciblee_envoi")
	if scout_pending and (m.last_command == "scout_mission" or m.queued_action.get("command", "") == "scout_mission"):
		if connection_lost and m.last_command == "scout_mission":
			load("res://ui/immersive08/recherche_ciblee.gd").interrompre(m)
		else: load("res://ui/immersive08/recherche_ciblee.gd").apres_reponse(m, false)
	var staff_contract_abandoned := m.has_meta("staff_contract_observer")
	if staff_contract_abandoned: load("res://ui/staff_career_view.gd").contract_response(m, m.last_command, false, m.model, connection_lost)
	var decision_unknown := connection_lost and (m.has_meta("recherche_ciblee_envoi") or m.has_meta("staff_contract_observer"))
	if m.last_command == "club_mail_reply" and m.has_meta("club_mail_reply_navigation"): m.remove_meta("club_mail_reply_navigation")
	m.command_wait_overlay.dismiss()
	if is_instance_valid(m.continue_progress): m.continue_progress.dismiss()
	if is_instance_valid(m.soundscape): m.soundscape.notify_error()
	if m.decision_feedback != null: m.decision_feedback.complete(m.last_command, false, m.model)
	m.waiting = false
	if m.last_command == "epcr_validate": Immersive.EuropePage.recevoir_echec(message, m)
	# Requête refusée : une fiche cliquée pendant l'attente n'est pas ouverte après coup.
	if is_instance_valid(m.navigation_controller): m.navigation_controller._differee = []
	if SeasonPreparation.is_advance(m.last_command): SeasonPreparation.show_pending(m, false)
	var anticipated: bool = not m.optimistic_edits.is_empty() or m.queued_action.get("optimistic") is Array
	var reverted: Array = m.optimistic_edits.duplicate()
	if m.queued_action.get("optimistic") is Array: reverted.append_array(m.queued_action.optimistic)
	var queued: Dictionary = m.queued_action.duplicate() if model_refusal else {}
	m.queued_action.clear()
	m.pending_route = ""
	m.connection_error = connection_lost
	if connection_lost: m._reconnexion_en_cours = false
	# Décision affichée d'avance puis refusée (ou moteur arrêté avant sa réponse) : retour au modèle confirmé.
	m.optimistic_edits = []
	if anticipated and not m.bridge.model.is_empty() and not is_same(m.model, m.bridge.model):
		m.model = m.bridge.model
		m.call_deferred("_render_optimistic", reverted)
	if not queued.is_empty() and not m.connection_error and not m.model.get("meta", {}).get("saveError", false):
		var roles := _roles_after_refusal(m.model, queued)
		if not roles.is_empty():
			m.queued_action = roles.pop_front()
			if not roles.is_empty(): m.queued_action["suite_roles"] = roles
			_send_queued_action.call_deferred(m)
	var epcr_dialog := m.find_child("EpcrPreparationDialog", true, false) if m.last_command == "epcr_validate" else null
	var editor_dialog := m.get_node_or_null("CompetitionEditorDialog") if m.last_command == "competition_editor_preview" else null
	var market_dialog := m.get_node_or_null("InterclubMarket") if m.last_command in ["interclub_negotiate", "interclub_auction", "transfer_budget_extension"] else null
	# A consultation refusal belongs to its report, never to the career decision
	# status. Liste européenne refusée par les règles : sa raison est une pastille de la page.
	if (m.last_command == "competition_editor_preview" or m.last_command == "epcr_validate" and not m.model.get("meta", {}).get("saveError", false)) and not m.connection_error:
		if is_instance_valid(m.status):
			m.status.text = m._status_line_text()
			m.status.add_theme_color_override("font_color",Color("f1b6a9") if m._status_has_error() else G.MUTED)
			m._refit_status()
		return
	m.set_meta("refus_acquitte", false)
	m.last_error = "" if decision_unknown else message
	if staff_contract_abandoned and m.route == "Staff" and load("res://ui/immersive08/club_pages.gd").actuelle(m) == "contrat":
		m._render(false)
	if scout_pending and m.route == "Recrutement": m._render(false)
	if is_instance_valid(m.status):
		m.status.text = "Moteur arrêté" if decision_unknown else "ACTION NON EFFECTUÉE · " + message
		m.status.add_theme_color_override("font_color", Color("f1b6a9"))
	if m.connection_error or m.last_command == "tick": m.timer.stop()
	# Moteur arrêté : le bouton principal devient « Relancer » (primary_action), la carrière reprend de sa sauvegarde.
	var relancer_en_match: bool = m.connection_error and m.match_in_progress()
	var deja_ouvert := message.begins_with("Le jeu est déjà ouvert")
	if m.connection_error and not deja_ouvert:
		if is_instance_valid(m.primary_button): m._update_live_bar()
		message += "\n\nLe moteur du jeu s’est arrêté. Clique sur « Relancer »%s : la carrière reprend à sa dernière sauvegarde." % ("" if relancer_en_match else " (bouton principal)")
	# The immersive scene owns its visible error panel; a second modal would
	# survive a successful retry and obscure the resumed match.
	if is_instance_valid(m.contextual_director) and m.contextual_director.active() and not m.connection_error: return
	# Transport failures remain globally visible, but keep this local draft too.
	if epcr_dialog != null or editor_dialog != null or market_dialog != null: return
	# A failed annotation must leave its editor and unsaved draft alive. The
	# notebook listens to the same failure signal and presents the local refusal.
	if m.last_command in ["coach_note_save","coach_note_remove"] and m.get_node_or_null("CoachNotebook") != null: return
	m._clear_dialogs()
	var d := AcceptDialog.new()
	m._prepare_dialog(d, 590)
	d.title = "Jeu déjà ouvert" if deja_ouvert else "Moteur arrêté" if decision_unknown else "Ta décision n'a pas été appliquée"
	d.dialog_text = message
	d.get_ok_button().text = "COMPRIS"
	# Filet anti-blocage : actions annulées ou journée rejouée par le moteur (meta.annulation, worker.cjs) ; il donne le titre et le texte.
	var annulation: Variant = m.model.get("meta", {}).get("annulation")
	if annulation is Dictionary and annulation.get("erreur") == message:
		d.title = str(annulation.titre)
		d.dialog_text = str(annulation.texte)
		# Ligne du bas : la première phrase suffit, la fenêtre dit le reste.
		m.last_error = str(annulation.texte).get_slice("\n\n", 0)
		if is_instance_valid(m.status): m.status.text = "ACTION NON EFFECTUÉE · " + m.last_error
		if annulation.get("precedente") is Dictionary: _proposer_precedente(m, d, annulation.precedente)
	if relancer_en_match:
		d.get_ok_button().text = "Relancer"
		d.confirmed.connect(m.reconnect)
		d.canceled.connect(d.queue_free)
	MainDialogues.PetiteConfirmation.habiller(d, m, true)
	m.add_child(d)
	if is_instance_valid(m.navigation_controller): d.visibility_changed.connect(m.navigation_controller._refresh_controls)
	preload("res://ui/immersive08/dialogs.gd").show_scaled(d, Vector2i(590, 180))
	d.confirmed.connect(d.queue_free)
	var acquitter := func(): m.set_meta("refus_acquitte", true)
	d.confirmed.connect(acquitter)
	d.canceled.connect(acquitter)
	if m.route == "Accueil" or not m._has_career(): m._render()

## Carrière bloquée (journée toujours refusée) : retour à la sauvegarde précédente de la même carrière, après confirmation. La partie
## en cours est rangée dans « Mes carrières » (native/engine/career-slots.cjs, `previous`).
static func _proposer_precedente(m: Control, d: AcceptDialog, precedente: Dictionary) -> void:
	var bouton := d.add_button("Revenir à la sauvegarde précédente", false)
	bouton.name = "RevenirSauvegardePrecedente"
	bouton.pressed.connect(func():
		m.set_meta("refus_acquitte", true)
		d.hide()
		m.confirm("Revenir à la sauvegarde précédente ?", "Tu reprends ta partie au %s.\n\nTa partie actuelle, au %s, est rangée dans « Mes carrières ». Tu pourras la rouvrir : rien n’est effacé." % [str(precedente.dit), str(precedente.actuel)], func():
			m._command("restore_previous", {"confirmed": true, "repere": str(precedente.repere), "jour": str(precedente.jour), "apercu": load("res://ui/career_slots_view.gd").apercu(m.model)}), true))

static func reconnect(m: Control) -> void:
	if m.closing or m.waiting or m.bridge.child_pid > 0: return
	m.connection_error = false
	m._reconnexion_en_cours = true
	m.waiting = true
	m.last_command = "snapshot"
	m._present_startup_wait()
	m.bridge.start(m._profile_path())
	if m.bridge.child_pid > 0 and not m.connection_error: m.timer.start()

static func live_tick(m: Control) -> void:
	if m.waiting or m.closing or m.connection_error: return
	if m._match_visible() and is_instance_valid(m.match_screen.stage) and m.match_screen.stage.is_presenting_extended_pass():
		return
	# Match en temps forts (mode de base ; repli CD_MATCH_TEMPS_FORTS=0) : la régie de la vue demande elle-même chaque minute.
	if is_instance_valid(m.match_screen) and m.match_screen.has_method("temps_forts_actifs") and m.match_screen.temps_forts_actifs(): return
	var live: Dictionary = m._live()
	if live.is_empty() or live.get("paused",false) or live.get("finished",false):
		m._rythme_ecoule = 0.0
		return
	# Rythme : le fait montré reste à l'écran selon son type (essai, mêlée, course…), divisé par la
	# cadence choisie (×4, ×12) ; rien ne part avant qu'il ait été joué.
	var scene: Dictionary = live.get("scene") if live.get("scene") is Dictionary else {}
	var cle := str(scene.get("key", "")) + "|" + str((live.get("events", []) as Array).size())
	if cle != m._rythme_cle:
		m._rythme_cle = cle
		m._rythme_ecoule = 0.0
		m._rythme_place = 0.0
	m._rythme_ecoule += m.timer.wait_time
	var suite := Rythme.prochain(str(scene.get("kind", "")), m.tick_steps)
	if m._rythme_ecoule < float(suite.secondes): return
	# À ×1, les joueurs proches du ballon finissent d'abord leur déplacement (avec une échéance).
	if m.tick_steps == 1 and m._rythme_place < Rythme.ECHEANCE_PLACE and m._match_visible() and is_instance_valid(m.match_screen.stage) and m.match_screen.stage.has_method("deplacement_restant") and m.match_screen.stage.deplacement_restant() > 0.05:
		m._rythme_place += m.timer.wait_time
		return
	m._rythme_ecoule = 0.0
	m._command("tick",{"steps":int(suite.pas)})
