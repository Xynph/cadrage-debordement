extends Node
const S = preload("res://ui/contextual/skin.gd")
const Charte = preload("res://ui/charte.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Ferme = preload("res://ui/ferme.gd")
const Locker = preload("res://ui/contextual/locker_view.gd")
const Live = preload("res://ui/contextual/live_view.gd")
const Conversation = preload("res://ui/contextual/conversation_view.gd")
const Training = preload("res://ui/contextual/training_view.gd")
const GrandMoment = preload("res://ui/contextual/grand_moment_memoire.gd")
var app: Control
var overlay: Control
var view: Control
var error_label: Label
var reconnect_button: Button
var kind := ""
var scene_key := ""
var training_open := false
var _waiting := false
var _shell_visible := true
var _coach_visible := true

func setup(owner: Control) -> void:
	app = owner
	name = "ContextualDirector"
	set_process_input(true)
	set_process(true)

func active() -> bool:
	return is_instance_valid(overlay)

func match_immersed() -> bool:
	if app == null: return false
	return not _talk().is_empty() or (not _live().is_empty() and not en_consultation())

## Après-match (ui/contextual/apres_match.gd) : match fini, résultat pas encore validé, le manager consulte un autre
## écran (fiche d'un club, d'un joueur, levier du « Pourquoi », classement, calendrier). La scène du match se ferme ;
## « Continuer » de la coque (ou Espace, ou Précédent) ramène à l'après-match par la route « Match ».
var consultation := false
## Rencontre dont l'après-match a déjà été montré (live_view.cle_apres_match) : au retour d'une consultation, il
## revient aussitôt, sans attendre que la régie rejoue la fin du match.
var apres_match_vu := ""
var atelier_apres_validation: Dictionary = {}

func en_consultation() -> bool:
	return consultation and bool(_live().get("finished", false))

## Ouvre `cible` (navigation_controller.open_entity) depuis l'après-match ; rien pendant une attente du moteur.
func consulter(cible: Dictionary) -> bool:
	if app == null or app.waiting or not bool(_live().get("finished", false)) or not _talk().is_empty(): return false
	consultation = true
	_close()
	# Fiche d'un club sur un onglet donné (XV type pour un joueur adverse) : open_entity garde l'onglet du même club.
	if str(cible.get("kind", "")) == "club" and cible.has("onglet"):
		app.management_ui.club_sheet = {"id":int(float(str(cible.get("id", -1)))), "tab":int(cible.onglet), "sort":"fam", "descending":false}
	var ouvert := false
	if is_instance_valid(app.navigation_controller): ouvert = app.navigation_controller.open_entity(cible)
	if not ouvert or app.route == "Match":
		consultation = false
		app.route = "Match"
		sync()
	return ouvert

## Retour à l'après-match depuis un écran consulté.
func revenir_apres_match() -> void:
	if not en_consultation(): return
	app._navigate("Match")

## Le verrou du match reste en place jusqu’à la validation explicite du résultat.
func valider_avant_atelier(cible: Dictionary) -> void:
	if not en_consultation() or app.waiting or cible.is_empty(): return
	if app._command("finish_round"): atelier_apres_validation = cible.duplicate()

func _ouvrir_atelier_apres_validation(cible: Dictionary) -> void:
	if not is_instance_valid(app) or app.waiting or active_meeting() or not _live().is_empty(): return
	load("res://ui/immersive08/training_mois.gd").ouvrir_atelier(app, cible)

## Scène obligatoire ouverte (rendez-vous du club, salle de presse ouverte depuis son courrier, ou récap de la saison
## passée : ui/contextual/recap_saison_view.gd, dont on ne sort que par « Nouvelle saison → ») : on n'en sort pas en
## changeant d'écran, seulement par son « Continuer » une fois l'action finie.
## Un compte rendu rouvert depuis son courrier déjà traité reste une simple consultation : on en sort librement.
func active_meeting() -> bool:
	if not _meeting().is_empty() or recap_ouvert() or passage_open or kind == "moment": return true
	var press := postmatch_press()
	return not press.is_empty() and str(app.get_meta("press_compte_rendu", "")) != str(press.get("invitationId", ""))

## Récap de la saison passée (drapeau client, comme l'entraînement) : ouvert par « Continuer » à l'arrêt de fin de
## saison (main_navigation.primary_action), refermé dès que la nouvelle saison commence.
var recap_open := false

func recap_ouvert() -> bool:
	return active() and kind == "recap"

func _recap_disponible() -> bool:
	return app != null and bool(app.model.get("meta", {}).get("canAdvanceSeason", false)) and app.model.get("seasonRecap") is Dictionary

## Ouvre le récap ; faux si rien à montrer (vieux moteur sans `seasonRecap`) : l'appelant confirme alors directement.
func open_recap() -> bool:
	if app == null or not _recap_disponible() or match_immersed() or not _meeting().is_empty(): return false
	recap_open = true
	return sync()

## Passage à la saison suivante (choix 54 de Léo, 07/12/2026) : « Nouvelle saison » se maintient (recap_saison_view.gd),
## plus de boîte « Confirmer ». Avant l'envoi, la photo du récap (contrats arrivés à échéance, club, saison) est gardée ;
## la réponse du moteur ouvre l'écran plein « Saison 2027-2028 » (passage_saison_view.gd), qui la compare au nouvel
## effectif. `passage_avant` non vide = commande partie : un second appel ne fait rien (jamais deux passages).
var passage_avant: Dictionary = {}
var passage_open := false

func passage_en_cours() -> bool:
	return not passage_avant.is_empty() or passage_open

## Appelé une fois le bouton maintenu jusqu'au bout : envoie next_season (confirmé) une seule fois.
func nouvelle_saison() -> void:
	if app == null or app.waiting or passage_en_cours() or not _recap_disponible(): return
	var recap: Dictionary = app.model.get("seasonRecap")
	passage_avant = {"contracts": (recap.get("contracts") as Array).duplicate(true) if recap.get("contracts") is Array else [],
		"club": recap.get("club", {}) if recap.get("club") is Dictionary else {},
		"retraites": (recap.get("retraites") as Array).duplicate(true) if recap.get("retraites") is Array else [],
		"clubId": app.model.get("club", {}).get("id", "") if app.model.get("club") is Dictionary else "",
		"season": int(app.model.get("meta", {}).get("season", recap.get("season", 0)))}
	if not app._command("next_season", {"confirmed":true}): passage_avant = {}
	_refresh_controls()

## Fermeture de l'écran de passage (« passer », Espace, ou fin de la barre) : retour au jeu, sans commande.
func fermer_passage() -> void:
	if not passage_open: return
	passage_open = false
	passage_avant = {}
	if not sync(): app._render(false)

## Grand moment du club (titre, montée, finale : grand_moment_view.gd) : joué une fois le jour où il arrive, avant les
## rendez-vous et le récap ; revu depuis Club › Histoire › Souvenirs (`revoir_moment`). Aucune commande du moteur n'en part.
var moment: Dictionary = {}

func revoir_moment(fiche: Dictionary) -> void:
	if app == null or fiche.is_empty() or match_immersed() or active(): return
	moment = fiche.duplicate()
	moment.relecture = true
	sync()

## L'écran souvenir est atteint : le moment a été vu.
func moment_vu() -> void:
	if not moment.is_empty() and not bool(moment.get("relecture", false)): GrandMoment.noter(app, moment)

func fermer_moment() -> void:
	if moment.is_empty(): return
	moment_vu()
	moment = {}
	if not sync(): app._render(false)

func _meeting() -> Dictionary:
	var club_life: Dictionary = app.model.get("clubLife", {})
	var value: Variant = club_life.get("clubMeetings", {}).get("scene")
	if not value is Dictionary: return {}
	if value.get("kind") != "press": return value
	# The appointment remains mandatory in the worker. Only its mail opens the room.
	var origin := str(app.get_meta("press_mail_origin", ""))
	if origin.is_empty(): return {}
	var press: Dictionary = club_life.get("press", {})
	if value.get("completed", false):
		var outcome: Variant = press.get("lastOutcome")
		return value if outcome is Dictionary and outcome.get("invitationId") == origin and outcome.get("context") == value.get("context") else {}
	return value if press.get("context") == value.get("context") and press.get("conference", {}).get("invitationId") == origin else {}

## Conférence convoquée par courrier (décision de Léo, 30/11/2026) : écran obligatoire en plein écran, ouvert
## seulement depuis son courrier (bouton du courrier ou « Continuer » arrêté dessus), quel que soit le créneau
## (rentrée, affiche, après-match, recrue…) ; la conférence d'arrivée garde son rendez-vous du club (_meeting).
## Vide sinon. `postmatch` : créneau d'après-match. `completed` : réponses publiées, la salle attend « Continuer ».
func postmatch_press() -> Dictionary:
	var origin := str(app.get_meta("press_mail_origin", ""))
	if origin.is_empty(): return {}
	var press: Dictionary = app.model.get("clubLife", {}).get("press", {})
	var context: Variant = press.get("context")
	var conference: Dictionary = press.get("conference", {})
	if conference.get("available", false) and conference.get("invitationId") == origin:
		return {"postmatch":context is Dictionary and context.get("slot") == "apres", "invited":true, "completed":false, "invitationId":origin}
	# Réponses publiées : la salle ouverte depuis ce courrier garde son compte rendu jusqu'à « Continuer » ; un courrier
	# déjà traité rouvre le compte rendu seulement par son bouton (« Consulter le compte rendu »).
	var outcome: Variant = press.get("lastOutcome")
	var room_open := kind == "press" and scene_key.begins_with("press:courrier:")
	if outcome is Dictionary and outcome.get("invitationId") == origin and (room_open or str(app.get_meta("press_compte_rendu", "")) == origin):
		return {"postmatch":outcome.get("context", {}).get("slot") == "apres", "invited":true, "completed":true, "invitationId":origin}
	return {}

## Rendez-vous du club obligatoire qui bloque les autres actions (en cours ou premier de la file), vide sinon.
func blocking_meeting() -> Dictionary:
	var meetings: Dictionary = app.model.get("clubLife", {}).get("clubMeetings", {})
	var scene: Variant = meetings.get("scene")
	if scene is Dictionary: return scene
	var queue: Array = meetings.get("queue", [])
	return queue[0] if not queue.is_empty() and queue[0] is Dictionary else {}

## Nom d'un rendez-vous du club pour le joueur : « la conférence de presse », « le point médical »…
static func meeting_label(meeting: Dictionary) -> String:
	match str(meeting.get("kind", "")):
		"press": return "la conférence de presse"
		"medical": return "le point médical"
		"board": return "le rendez-vous avec la direction"
	return "le rendez-vous du club"

func _talk() -> Dictionary:
	var value: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	return value if value is Dictionary else {}

func _live() -> Dictionary:
	var value: Variant = app.model.get("live")
	return value if value is Dictionary else {}

func oublier_demandes_match() -> void:
	if view is Live: view.oublier_demandes_panneaux()

## Match confié au staff avant le coup d'envoi (begin_match puis delegate) : entre les deux, ni causerie ni direct ;
## l'écran et son panneau d'attente restent jusqu'au résultat. La délégation en cours de match garde sa scène.
func _delegation_avant_match() -> bool:
	return not active() and (str(app.queued_action.get("command", "")) == "delegate" or (app.waiting and str(app.last_command) == "delegate"))

func sync(_received_command: String = "", _response_ok: bool = true) -> bool:
	if app == null: return false
	if _response_ok and _delegation_avant_match(): return true
	if _received_command == "finish_round" and not atelier_apres_validation.is_empty():
		var cible := atelier_apres_validation
		atelier_apres_validation = {}
		if _response_ok: _ouvrir_atelier_apres_validation.call_deferred(cible)
	# Réponse au passage de saison : réussi, l'écran de passage s'ouvre ; refusé, le récap reste et le bouton se remaintient.
	if _received_command == "next_season" and not passage_avant.is_empty() and not passage_open:
		if _response_ok and not bool(app.model.get("meta", {}).get("canAdvanceSeason", false)): passage_open = true
		else: passage_avant = {}
	var next := ""
	var key := ""
	var data: Dictionary = {}
	var talk := _talk()
	var live := _live()
	var invitation: Variant = app.model.get("clubLife", {}).get("sceneInvitations", {}).get("active")
	# Consultation terminée : retour à l'après-match (route « Match »), résultat validé ou match disparu.
	if consultation and (live.is_empty() or not bool(live.get("finished", false)) or not talk.is_empty() or app.route == "Match"): consultation = false
	if consultation: live = {}
	if _live().is_empty(): apres_match_vu = ""
	# Match en temps forts : le dernier temps fort de la période se regarde avant la
	# causerie ou le débrief. La régie rappelle `sync` quand il est fini.
	if not talk.is_empty() and kind == "live" and active() and not live.is_empty() and view.has_method("retient_la_causerie") and view.retient_la_causerie(live):
		talk = {}
	if not talk.is_empty():
		next = "locker"
		data = talk
		key = str(talk.get("key", "")) + ":" + str(talk.get("phase", ""))
	elif not live.is_empty():
		next = "live"
		key = "live"
	elif passage_open:
		next = "passage"
		key = "passage"
		data = passage_avant
	elif not moment.is_empty() or not GrandMoment.attend(app).is_empty():
		if moment.is_empty():
			moment = GrandMoment.attend(app)
		next = "moment"
		data = moment
		key = "moment:" + str(moment.get("cle", ""))
	elif invitation is Dictionary:
		next = "conversation"
		data = invitation
		key = str(invitation.get("id", ""))
	elif not _meeting().is_empty():
		var meeting := _meeting()
		next = str(meeting.get("kind", ""))
		data = meeting.duplicate(true)
		data["meetingId"] = meeting.get("id")
		key = next + ":" + str(meeting.get("id", ""))
	elif recap_open and _recap_disponible():
		next = "recap"
		key = "recap"
	elif not postmatch_press().is_empty():
		next = "press"
		data = postmatch_press()
		key = "press:courrier:" + str(data.get("invitationId", ""))
	elif training_open and app.model.get("club") is Dictionary:
		next = "training"
		key = "training"
	if next != "recap": recap_open = false
	if next.is_empty():
		_close()
		return false
	if next in ["press", "medical", "board", "conversation"]: training_open = false
	if next in ["locker", "live"]:
		training_open = false
		app.route = "Match"
	if next != kind or key != scene_key or not active(): _open(next, key, data)
	if is_instance_valid(app.root_content): app.root_content.hide()
	if is_instance_valid(app.coach): app.coach.hide()
	if next == "live":
		app.match_screen = view
		view.update_frame(app.model)
		if not live.get("paused", false) and not live.get("finished", false):
			if app.timer.is_stopped(): app.timer.start()
		else: app.timer.stop()
	else:
		app.timer.stop()
		view.update_frame(app.model, data)
	_refresh_controls()
	return true

func render_if_needed() -> bool:
	return sync()

func _open(value: String, key: String, data: Dictionary) -> void:
	if not active():
		_shell_visible = is_instance_valid(app.root_content) and app.root_content.visible
		_coach_visible = is_instance_valid(app.coach) and app.coach.visible
	_close(false)
	kind = value
	scene_key = key
	overlay = Control.new()
	overlay.name = "ContextualImmersion"
	overlay.z_index = 100
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	S.full(overlay)
	app.add_child(overlay)
	match kind:
		"locker": view = Locker.new()
		"live": view = Live.new()
		"conversation": view = Conversation.new()
		"training": view = Training.new()
		"press": view = load("res://ui/contextual/press_room_view.gd").new()
		"medical": view = load("res://ui/contextual/medical_room_view.gd").new()
		"board": view = load("res://ui/contextual/board_room_view.gd").new()
		"recap": view = load("res://ui/contextual/recap_saison_view.gd").new()
		"passage": view = load("res://ui/contextual/passage_saison_view.gd").new()
		"moment": view = load("res://ui/contextual/grand_moment_view.gd").new()
	view.director = self
	S.full(view)
	overlay.add_child(view)
	var error_panel := PanelContainer.new()
	error_panel.name = "ContextualActionError"
	error_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	error_panel.offset_left = -420
	error_panel.offset_right = 420
	error_panel.offset_top = 3
	error_panel.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.PANNEAU_3, Charte.RAYON_CARTE, 10), Charte.RAYON_CARTE))
	overlay.add_child(error_panel)
	error_label = S.wrap("", 14, S.TEXT)
	error_panel.add_child(error_label)
	if kind in ["live", "locker"] and app.has_method("reconnect"):
		reconnect_button = Button.new()
		reconnect_button.name = "ContextualReconnect"
		reconnect_button.text = "Relancer le moteur"
		reconnect_button.flat = true
		reconnect_button.pressed.connect(app.reconnect)
		reconnect_button.hide()
		error_panel.add_child(reconnect_button)
	if kind == "live": app.match_screen = view
	elif is_instance_valid(app.match_screen) and app.match_screen != view: app.match_screen = null
	_waiting = not bool(app.waiting)

func _close(restore: bool = true) -> void:
	var was_active := active()
	if is_instance_valid(view) and app.match_screen == view: app.match_screen = null
	if is_instance_valid(overlay):
		app.remove_child(overlay)
		overlay.queue_free()
	overlay = null
	view = null
	error_label = null
	reconnect_button = null
	kind = ""
	scene_key = ""
	if restore and was_active:
		if is_instance_valid(app.root_content): app.root_content.visible = _shell_visible
		if is_instance_valid(app.coach): app.coach.visible = _coach_visible

func command(command_name: String, payload: Dictionary = {}) -> void:
	if app.waiting and not _ordre_retenu_pendant_attente(command_name): return
	app._command(command_name, payload)
	_refresh_controls()

## « Confier la fin » cliqué pendant qu'une minute du direct (ou une décision légère) attend le moteur : l'ordre n'est pas jeté, la
## coque le met en file (une seule place) et l'envoie dès la réponse ; jamais deux fois, jamais le match une fois fini.
func _ordre_retenu_pendant_attente(command_name: String) -> bool:
	if command_name != "delegate" or kind != "live" or not app.queued_action.is_empty(): return false
	# Attente d'une décision légère du direct (minute, pause, changement…) : la coque sait la mettre en file. Pas derrière
	# un chargement à panneau d'attente ni un autre « Confier la fin ».
	var attente := str(app.last_command)
	if attente in ["delegate", "snapshot"] or load("res://main_etat.gd").shows_wait_panel(attente): return false
	return not _live().is_empty() and not bool(_live().get("finished", false))

func open_invitation(id: String) -> void:
	if match_immersed(): return
	# Le fil (10/12/2026) : tout entretien individuel demandé par la Réception (joueur ou staff, prise de fonctions comprise)
	# se tient dans le fil de conversation ; l'ancien écran (sans décor) ne reste qu'en repli.
	if not app.waiting and load("res://ui/conversation_panneau.gd").parler_invitation(app, id): return
	if not app.waiting and _invitation_staff_panneau(id): return
	# Lot 6 : la réunion du groupe se tient dans le même panneau quand c'est possible (capitaine disponible, réunion de la
	# semaine libre, partie récente : conversationsGroupe.reunions) ; sinon l'ancien écran, inchangé.
	if not app.waiting and _invitation_groupe_panneau(id): return
	command("scene_invitation_open", {"id":id})

func _invitation_groupe_panneau(id: String) -> bool:
	var Panneau = load("res://ui/conversation_panneau.gd")
	if Panneau.reunion_groupe(app.model, id).is_empty(): return false
	Panneau.parler_groupe(app, id)
	return true

func _invitation_staff_panneau(id: String) -> bool:
	var Panneau = load("res://ui/conversation_panneau.gd")
	if Panneau.donnees_staff(app.model).is_empty(): return false
	for e: Variant in app.model.get("clubLife", {}).get("sceneInvitations", {}).get("invitations", []):
		if not (e is Dictionary) or str(e.get("id", "")) != id or str(e.get("kind", "")) != "private_staff": continue
		var d: Dictionary = Panneau.discussion_staff(app.model, {"staffId": str(e.get("participantId", "")), "sourceId": str(e.get("participantSourceId", ""))})
		if d.is_empty(): return false
		# Le sujet doit coller à l'invitation : charge (load) -> forme du groupe ; travail du staff -> adjoint (groupe). Sinon l'ancien écran.
		var attendu := {"load": "forme", "staff_alignment": "groupe"}.get(str(e.get("topic", "")), "") as String
		if attendu.is_empty() or str(d.get("sujet", "")) != attendu: return false
		Panneau.parler_staff(app, str(d.get("staffId", "")), str(d.get("sujet", "")), str(d.get("role", "")), id)
		return true
	return false

func open_training() -> void:
	if active_meeting(): return
	if match_immersed() or not app.model.get("club") is Dictionary or app.model.get("meta", {}).get("phase") == "ended": return
	training_open = true
	sync()

func open_room(room_kind: String, _data: Dictionary = {}) -> void:
	# Only the current persisted appointment may open a mandatory room.
	if not app.waiting and str(_meeting().get("kind", "")) == room_kind: sync()

func close_room() -> void:
	var postmatch := postmatch_press() if _meeting().is_empty() else {}
	if not postmatch.is_empty():
		if app.waiting or not postmatch.get("completed", false): return
		app.remove_meta("press_mail_origin")
		if app.has_meta("press_compte_rendu"): app.remove_meta("press_compte_rendu")
		_close()
		app.route = "Réception"
		app._render(false)
		return
	var meeting := _meeting()
	if app.waiting or not meeting.get("completed", false): return
	# Rendez-vous de presse rangé : son courrier ne rouvre pas la salle derrière lui.
	if meeting.get("kind") == "press":
		for key in ["press_mail_origin", "press_compte_rendu"]:
			if app.has_meta(key): app.remove_meta(key)
	command("club_meeting_continue", {"meetingId":meeting.get("id")})

func close_training() -> void:
	if app.waiting: return
	training_open = false
	_close()
	app._render(false)

func _process(_delta: float) -> void:
	if not active(): return
	# Coach refresh is deferred by the shell and must never cover these scenes.
	if is_instance_valid(app.coach): app.coach.hide()
	if is_instance_valid(app.root_content): app.root_content.hide()
	if _waiting != bool(app.waiting): _refresh_controls()
	if is_instance_valid(error_label):
		error_label.text = str(app.last_error)
		if is_instance_valid(reconnect_button):
			reconnect_button.visible = app.connection_error and not app.closing
			error_label.visible = not reconnect_button.visible
		error_label.get_parent().visible = not error_label.text.is_empty() or (is_instance_valid(reconnect_button) and reconnect_button.visible)

func _refresh_controls() -> void:
	if not active(): return
	_waiting = bool(app.waiting)
	# Une salle qui envoie encore sa décision (conférence relancée seule) garde ses actions grisées entre deux envois.
	var sending: bool = is_instance_valid(view) and view.has_method("envoi_en_cours") and view.envoi_en_cours()
	for control in overlay.find_children("*", "BaseButton", true, false):
		if control.has_meta("contextual_enabled"):
			# La pause du direct reste cliquable pendant une réponse du moteur (clic mémorisé par la vue).
			var occupe := (_waiting or sending) and not control.has_meta("toujours_cliquable")
			control.disabled = occupe or not bool(control.get_meta("contextual_enabled"))

func _input(event: InputEvent) -> void:
	if not active() or not event is InputEventKey or not event.pressed: return
	var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if (event.ctrl_pressed and code == KEY_K) or (event.alt_pressed and code in [KEY_LEFT, KEY_RIGHT]) or code in [KEY_F1, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		# Une petite fenêtre ouverte (joueur du vestiaire…) : Échap la ferme et ne fait rien d'autre.
		if code == KEY_ESCAPE and not event.echo and PetiteFenetre.fermer_derniere(get_tree()): return
		# Direct : Échap met en pause et ouvre le menu du match (live_view.gd le traite d'ordinaire avant).
		if code == KEY_ESCAPE and kind == "live" and is_instance_valid(view) and view.has_method("echap") and not event.echo: view.echap()

const Components = preload("res://ui/immersive08/components.gd")

func install_entrypoints() -> void:
	if active() or not is_instance_valid(app.root_content): return
	if app.route == "Préparation":
		var parent: Node = app.root_content.find_child("PreparationEntrainement", true, false)
		if parent == null and app.management_ui.get("preparation", {}).get("tab", 0) == 2:
			parent = app.body
		if parent != null and parent.find_child("ContextualObserveTraining", true, false) == null:
			_add_training_entry(parent)
	elif app.route == "Travail du club":
		if is_instance_valid(app.body) and app.body.find_child("ContextualObserveTraining", true, false) == null: _add_training_entry(app.body)

func _add_training_entry(parent: Node) -> void:
	# Style de bouton du jeu (contour or, comme « Préparer le match »), plus le bouton blanc pleine largeur du thème Godot.
	# Fond sombre quel que soit l'accent du club (une couleur claire donnait un bouton presque blanc), contour or.
	var button := Components.button("VOIR L’ENTRAÎNEMENT", open_training, false, app.accent)
	var normal := (button.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	normal.border_color = Components.GOLD
	button.add_theme_stylebox_override("normal", normal)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size.x = Components.px(300)
	button.name = "ContextualObserveTraining"
	Ferme.si(button, not _live().is_empty() or app.model.get("meta", {}).get("phase") == "ended", "match" if not _live().is_empty() else "saison_finie")
	# Page riche (gabarit fixe, Travail du club) : le bouton se pose dans le coin haut droit du gabarit, sur la
	# photo d'en-tête, au lieu de pousser toute la page vers le bas (le panneau de droite se mettait à défiler).
	var canvas := _fixed_canvas(parent)
	if canvas != null:
		button.custom_minimum_size.y = maxi(32, Components.px(46))
		canvas.add_child(button)
		var width := maxf(button.custom_minimum_size.x, button.get_combined_minimum_size().x)
		var height := maxf(button.custom_minimum_size.y, button.get_combined_minimum_size().y)
		var margin := float(Components.px(24))
		button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		button.offset_left = -width - margin
		button.offset_right = -margin
		button.offset_top = Components.px(18)
		button.offset_bottom = button.offset_top + height
		return
	parent.add_child(button)
	parent.move_child(button, 0)
	_contain_entry_content(parent, button)

## Gabarit fixe de la page riche (Control simple, hors conteneur) posé seul dans le corps du Travail du club.
func _fixed_canvas(parent: Node) -> Control:
	if parent != app.body or app.route != "Travail du club": return null
	var pages := parent.get_children().filter(func(node: Node): return node is Control and not node.is_queued_for_deletion())
	if pages.size() != 1: return null
	var page: Control = pages[0]
	if page is Container: return null
	return page

func _contain_entry_content(parent: Node, entry: Control) -> void:
	if parent != app.body: return
	for inner: ScrollContainer in parent.find_children("*", "ScrollContainer", true, false):
		inner.mouse_force_pass_scroll_events = false
		inner.mouse_filter = Control.MOUSE_FILTER_STOP
	# Full-height career pages were sized before these entrypoints were added.
	# Give the page the remaining space while keeping the new actions visible.
	var scroll := ScrollContainer.new()
	scroll.name = "ContextualPageWorkspace"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	S.G.fill(scroll, true)
	var content := S.G.v(0)
	S.G.fill(content, true)
	for child in parent.get_children():
		if child == entry: continue
		parent.remove_child(child)
		content.add_child(child)
	parent.add_child(scroll)
	scroll.add_child(content)
