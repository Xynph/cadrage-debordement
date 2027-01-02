extends RefCounted
## Réception, cartes d'action du courrier : réponses du club, ouvertures d'écrans liés (dont la salle de presse, depuis sa convocation) et choix de calendrier.
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const U = preload("res://ui/management_state.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")
const Doublon = preload("res://ui/immersive08/doublon_page.gd")
const Debut = preload("res://ui/immersive08/reception_debut.gd")
const Arrivee = preload("res://ui/immersive08/reception_arrivee.gd")

static func _action_rect(index: int, top: int) -> Rect2:
	var width := minf(520.0, (Canvas._reading_width() - 18) / 2.0)
	return Rect2(Canvas.PAD + index * (width + 18), top, width, Canvas._h(46))

static func _actions(card: Panel, app: Control, state: Dictionary, message: Dictionary, top: int) -> void:
	if message.has("press_invitation"):
		var invitation: Dictionary = message.press_invitation
		if state.get("press_opened") == invitation.id:
			var press: Dictionary = app.model.get("clubLife", {}).get("press", {})
			var conference: Dictionary = press.get("conference", {})
			var outcome: Variant = press.get("lastOutcome")
			var receipt: bool = invitation.status == "published" and outcome is Dictionary and outcome.get("invitationId") == invitation.id
			if invitation.status == "pending" or receipt:
				var caption := "Consulter le compte rendu" if receipt else "Ouvrir la conférence"
				var action := D.button(card,_action_rect(0,top),caption,Callable(Canvas, "_open_related").bind(app, message, app._open_press_invitation.bind(invitation.id)),true,"arrow",false,app.accent,"InboxOpenPressInvitation")
				var motif := str(conference.get("reason", ""))
				Ferme.si(action, not receipt and (not conference.get("available", false) or conference.get("invitationId") != invitation.id), "match" if not app._live().is_empty() else "deja_fait" if motif.contains("déjà") else "indisponible", motif)
				Ferme.occupe(action, app.waiting)
	elif message.has("scene_invitation"):
		var scene: Dictionary = message.scene_invitation
		var open := D.button(card,_action_rect(0,top),Canvas.scene_invitation_caption(scene),func():
			if is_instance_valid(app.contextual_director): app.contextual_director.open_invitation(str(scene.id)),true,"arrow",false,app.accent,"InboxOpenSceneInvitation")
		var blocking := Canvas._blocking(app)
		Ferme.si(open, not blocking.is_empty(), "ordre", "Disponible après " + app.contextual_director.meeting_label(blocking) + "." if not blocking.is_empty() else "")
		Ferme.occupe(open, app.waiting)
		# Tenir ou décliner : un entretien qui retient « Continuer » doit toujours avoir sa sortie.
		var decline := D.button(card,_action_rect(1,top),"Décliner",func():
			if is_instance_valid(app.contextual_director): app.contextual_director.command("scene_invitation_close", {"id":str(scene.id), "dismiss":true}),false,"",false,app.accent,"InboxDeclineSceneInvitation")
		Ferme.si(decline, not blocking.is_empty(), "ordre", "Disponible après " + app.contextual_director.meeting_label(blocking) + "." if not blocking.is_empty() else "")
		Ferme.occupe(decline, app.waiting)
	# Point de crise : ses actions sont dans sa fiche (reception_crise.gd), pas de bouton « Ouvrir ».
	elif message.get("club_mail") is Dictionary and str(message.club_mail.get("type", "")) in ["point_crise", "defaite_recit"]:
		pass
	# Première parole au président : les trois réponses en pied sont l'action, aucun écran à ouvrir.
	elif Arrivee.est(message.get("club_mail")) and Arrivee.bouton(message.club_mail).is_empty():
		pass
	elif message.has("club_mail"):
		var mail: Dictionary = message.club_mail
		var ecran := str(mail.get("ecran",""))
		var joueur := str(mail.get("joueur","")) if mail.get("joueur") is String else ""
		var affaire := str(mail.get("affaireId","")) if mail.get("affaireId") is String else ""
		var caption := ClubMail.caption(ecran, affaire)
		var ouverture := ClubMail.open_screen.bind(app, ecran, joueur, affaire)
		var indisponible := false
		if ecran == "fiche" and mail.get("type") == "precontrat_signe" and not joueur.is_empty():
			var effectif: Array = app.model.get("squad", [])
			if not effectif.any(func(p: Dictionary) -> bool: return str(p.get("id", "")) == joueur):
				var dossier: Dictionary = load("res://ui/prospect_profile.gd").projected_person(app, "interclub", joueur)
				var acheteur: Variant = mail.get("club")
				var employeur: Variant = dossier.get("clubId")
				var preteur: Variant = dossier.get("loanFromClubId")
				var club_actuel: Variant = app.model.get("club", {}).get("id")
				var prete_par_le_club: bool = preteur != null and club_actuel != null and int(preteur) == int(club_actuel)
				if employeur != null and (acheteur == null or int(employeur) == int(acheteur) or prete_par_le_club):
					ouverture = Callable(load("res://ui/dossier_adverse.gd"), "ouvrir").bind(app, joueur, str(dossier.name))
				else:
					caption = "Joueur parti du club"
					indisponible = true
		# Courrier d'adieux : la scène en un clic tant que la saison dure, ensuite les Légendes du club.
		if ecran == "adieux":
			var scene: Dictionary = load("res://ui/immersive08/histoire_adieux.gd").scene_de(app.model, joueur)
			caption = "Voir les Légendes" if scene.is_empty() else "Les adieux"
		# Arrivée dans un club : bouton au nom de l'écran ; la légende ouvre Club › Histoire › Légendes.
		if Arrivee.est(mail):
			caption = Arrivee.bouton(mail)
			if str(mail.type) == "arrivee_legende":
				ouverture = func():
					load("res://ui/immersive08/histoire_adieux.gd").viser_legendes(app)
					app._navigate("Club")
		# Poste proposé après un renvoi (renvoi-manager.cjs) : la fiche du club qui écrit.
		if str(mail.get("type", "")) == "renvoi_poste" and mail.get("club") != null:
			caption = "Voir le club"
			ouverture = func(): app.navigation_controller.open_entity({"kind":"club", "id":str(int(mail.club))})
		# Courrier de doublon : l’écran des absents et des relais.
		if ecran == "doublon":
			caption = "Préparer le doublon"
			ouverture = Callable(Doublon, "open").bind(app, "depart")
			indisponible = not Doublon.utile(app.model)
		# Tirage d'une coupe où le club est engagé (saison 2 et suivantes) : le courrier ouvre la cérémonie.
		var Tirage: Script = load("res://ui/immersive08/tirage_ceremonie.gd")
		var ceremonie: Dictionary = Tirage.pour_courrier(app.model, mail)
		if not ceremonie.is_empty():
			caption = "Voir le tirage"
			ouverture = Tirage.ouvrir.bind(app, str(ceremonie.id))
		var action := D.button(card,_action_rect(0,top),caption,Callable(Canvas, "_open_related").bind(app, message, ouverture),not ClubMail.awaiting(app.model, mail),"" if indisponible else "arrow",false,app.accent,"InboxTirageOpen" if not ceremonie.is_empty() else "InboxClubMailOpen")
		action.disabled = indisponible
		# Sans club : pas de lien vers un écran de club (fiche du club qui écrit, ancien club) ; la lettre reste lisible.
		var Roles: Script = load("res://ui/international_view.gd")
		if Roles.nation_only(app.model) and (str(mail.get("type", "")) == "renvoi_poste" or not Roles.navigation_allowed(app.model, str(message.get("route", "")))):
			action.visible = false
			action.queue_free()
		# Débuts d'un jeune parti du club : son Parcours n'est plus ouvrable, le lien disparaît (le courrier reste lisible).
		if str(mail.get("type", "")) == Debut.TYPE and not Debut.du_club(app, mail):
			action.visible = false
			action.queue_free()
		# Lettre de l'ancien coach : revoir l'enveloppe s'ouvrir (visible une fois la lettre posée, reception_enveloppe.gd).
		if str(mail.get("type", "")) == "arrivee_predecesseur" and mail.get("arrivee") is Dictionary:
			D.button(card,_action_rect(1,top),"Revoir l’ouverture",func():
				var enveloppe: Control = load("res://ui/immersive08/reception_enveloppe.gd").a_l_ecran(app)
				if enveloppe != null: enveloppe.rejouer(),false,"",true,app.accent,"InboxOpenEnveloppe")
		# Lot 5 : il demande à te voir -> « Le recevoir » ouvre l'entretien dans le panneau de droite (le moteur répond au courrier à
		# la fin). Absent si l'entretien n'est pas possible cette semaine : les réponses du courrier restent les seules.
		var entretien: Dictionary = load("res://ui/conversation_panneau.gd").courrier(app.model, str(mail.get("id", "")))
		if not entretien.is_empty():
			var recevoir := D.button(card,_action_rect(1,top),"Reprendre l’entretien" if entretien.get("reprise", false) else "Le recevoir",
				_recevoir.bind(app, str(entretien.get("playerId", "")), str(entretien.get("sujet", "")), str(mail.get("id", ""))),true,"people",false,app.accent,"InboxClubMailRecevoir")
			recevoir.disabled = app.waiting
			recevoir.tooltip_text = "Le recevoir en tête à tête"
	elif message.get("tirage") is Dictionary:
		var Tirage: Script = load("res://ui/immersive08/tirage_ceremonie.gd")
		D.button(card,_action_rect(0,top),"Voir le tirage",Callable(Canvas, "_open_related").bind(app, message, Tirage.ouvrir.bind(app, str(message.tirage.id))),true,"arrow",false,app.accent,"InboxTirageOpen")
	elif message.get("calendar_notice", {}).get("status") == "pending":
		var recalibrate := D.button(card,_action_rect(0,top),"Recaler la préparation",
			_choose_calendar_preparation.bind(app,card,message.id,"recalibrate"),true,"calendar",false,app.accent,"InboxRecalibratePreparation")
		var keep := D.button(card,_action_rect(1,top),"Conserver la préparation",
			_choose_calendar_preparation.bind(app,card,message.id,"keep"),false,"check",false,app.accent,"InboxKeepPreparation")
		recalibrate.disabled = app.waiting
		keep.disabled = app.waiting
	elif message.has("international_event"):
		var event: Dictionary = message.international_event
		var destination: String = event.get("action", "")
		if event.get("kind") == "international_host":
			var edition: Dictionary = app.Immersive.Selections.host_mail_edition(app.model, event)
			if not edition.is_empty():
				var caption: String = app.Immersive.Selections.host_mail_caption(edition)
				var open: Callable = app.Immersive.Selections.open_host.bind(app, edition)
				D.button(card,_action_rect(0,top),caption,Callable(Canvas, "_open_related").bind(app, message, open),true,"arrow",false,app.accent,"InboxOpenInternational")
		elif destination in ["international", "national_job"]:
			var caption := "Voir les offres de sélection" if destination == "national_job" else "Ouvrir les sélections"
			if _has_match_sheet(app, event): caption = "Préparer la feuille de match"
			elif _est_annonce(app, event): caption = "Voir la liste"
			elif _is_club_return(app, event): caption = "Voir le retour" if _retour_doublon(app) else "Voir l’effectif"
			D.button(card,_action_rect(0,top),caption,Callable(Canvas, "_open_related").bind(app, message, _open_international.bind(app,event)),true,"arrow",false,app.accent,"InboxOpenInternational")
	else:
		var caption := "Ouvrir · " + str(message.route)
		var open := Callable(app, "_navigate").bind(message.route)
		if message.get("season_expiry", false):
			var current := _current_expiry_roster(app.model)
			if not current.is_empty():
				caption = "Voir les échéances actuelles (%d)" % current.count
				open = _open_expiry_roster.bind(app, current.roster)
		D.button(card,_action_rect(0,top),caption,Callable(Canvas, "_open_related").bind(app, message, open),true,"arrow",false,app.accent,"InboxOpenMessageAction")
	# Écrans liés en pilules à contour : les réponses du courrier sont les tuiles en pied.
	for action in card.find_children("*", "Button", true, false):
		var id := str(action.name)
		if id.begins_with("InboxOpen") or id in ["InboxClubMailOpen", "InboxRecalibratePreparation", "InboxDeclineSceneInvitation"]:
			C.style_bouton_contour(action, 19)
			# 12 px réels à l'écran : le gabarit est ajusté au pied de page (échelle ≈ 0,977 à 1280 × 720).
			var gabarit: Control = app.root_content.get_node_or_null("ImmersiveLayout") if is_instance_valid(app.get("root_content")) else null
			var echelle: float = gabarit.scale.y if gabarit != null and gabarit.scale.y > 0.0 else 1.0
			action.add_theme_font_size_override("font_size", maxi(action.get_theme_font_size("font_size"), ceili(12.0 / echelle - .02)))
		# « Le recevoir » (lot 5) reste l'action principale du courrier, en aplat crème : le seul doré de l'écran est « Continuer ».
		elif id == "InboxClubMailRecevoir":
			C.style_bouton_contour(action, 19)
			for etat in ["normal", "hover", "pressed"]: (action.get_theme_stylebox(etat) as StyleBoxFlat).bg_color = C.IVORY if etat == "normal" else C.Charte.PAPIER_SURVOL if etat == "hover" else C.Charte.PAPIER_PRESSE
			for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: action.add_theme_color_override(cle, C.Charte.PANNEAU)
		elif id == "InboxKeepPreparation":
			C.style_bouton_lien(action, 19)
	_serrer(card)

static func _est_action(n: Node) -> bool:
	return str(n.name).begins_with("InboxOpen") or str(n.name) in ["InboxClubMailOpen", "InboxClubMailRecevoir", "InboxTirageOpen", "InboxRecalibratePreparation", "InboxKeepPreparation", "InboxDeclineSceneInvitation"]

## Chaque action à la largeur de son libellé, côte à côte.
static func _serrer(card: Panel, depart: float = Canvas.PAD) -> void:
	var actions: Array = card.get_children().filter(func(n: Node) -> bool: return n is Button and _est_action(n))
	actions.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	var x := float(C.px(depart))
	for action: Button in actions:
		var texte := action.get_theme_font("font").get_string_size(action.text, HORIZONTAL_ALIGNMENT_LEFT, -1, action.get_theme_font_size("font_size")).x
		action.alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.size.x = maxf(C.px(240), texte + C.px(96 if action.icon != null else 64))
		action.position.x = x
		x += action.size.x + C.px(14)

## Courrier court : actions plus hautes et plus lisibles, la première est l'action principale.
const HAUTEUR_BREVE := 68.0
static func agrandir(card: Panel, hauteur: float) -> void:
	var premiere := true
	for action: Node in card.get_children():
		if not action is Button or not _est_action(action): continue
		var bouton := action as Button
		if premiere:
			# Seul doré du courrier, avec « Continuer » (accord de Léo du 01/01/2027).
			C.style_bouton_ivoire_plein(bouton, 24)
			bouton.set_meta("principal_dore", true)
		else: bouton.add_theme_font_size_override("font_size", maxi(bouton.get_theme_font_size("font_size"), C.px(24)))
		bouton.size.y = C.px(hauteur)
		premiere = false
	_serrer(card, Canvas.PAD + 6.0)

static func _art_fade(parent: Node, area: Rect2, horizontal: bool = true) -> GradientTexture2D:
	var fade := Control.new()
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fade)
	D.place(fade,area)
	var overlay := C.veil(fade,horizontal)
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return overlay.texture as GradientTexture2D

## « Le recevoir » d'un courrier (lot 5) : le même panneau de droite que le Vestiaire, sur le sujet du courrier.
static func _recevoir(app: Control, joueur: String, sujet: String, mail_id: String) -> void:
	if app.waiting or joueur.is_empty() or sujet.is_empty(): return
	load("res://ui/conversation_panneau.gd").parler(app, joueur, sujet, mail_id)

## Réponse à un mail du club (identifiant de réponse, ou « deleguer » : Gabi répond à ta place), envoyée dès le clic.
static func _reply_club_mail(app: Control, mail_id: String, choice: String) -> void:
	# Depuis la file « À faire » : on y reste et le courrier suivant s'ouvre (comme un clic sur sa ligne).
	var state: Dictionary = Canvas._state(app)
	var file: bool = state.folder == 0 and state.activity_filter == "todo"
	var suivant: Dictionary = Canvas.suivant_a_faire(app, mail_id) if file else {}
	var liste: ScrollContainer = app.root_content.find_child("InboxMessageScroll", true, false)
	var defilement: int = liste.scroll_vertical if liste != null else int(state.scroll)
	if not ClubMail.reply(app, mail_id, choice) or not file: return
	state.scroll = defilement
	state.selected = str(suivant.get("id", ""))
	state.press_opened = state.selected if suivant.has("press_invitation") else ""
	# Sélection faite par la file elle-même : l'accusé « ouvrir » du courrier traité reste valable.
	state.selection_apres_reponse = {"mail":mail_id, "selected":state.selected}
	if suivant.is_empty(): return
	state.expanded_threads[Canvas.Reading.thread_key(suivant)] = true
	Canvas._mark_members(state, suivant, "read", true)

static func _open_international(app: Control, event: Dictionary) -> void:
	if _is_club_return(app, event):
		if _retour_doublon(app): Doublon.open(app, "retour")
		else: app._navigate("Effectif")
		return
	app.management_ui.international_section = "offers" if event.action == "national_job" else "callups"
	if _has_match_sheet(app, event): app.management_ui.international_section = "sheet"
	if event.get("offerExpired", false) or (event.action == "national_job" and str(event.get("nation", "")).is_empty()):
		app.management_ui.international_nation = ""
		app.management_ui.international_cible = ""
		var lecture: Dictionary = app.management_ui.get("international", {})
		lecture.navigation_id = ""
		app.management_ui.international = lecture
	else:
		app.management_ui.international_nation = str(event.get("nation", ""))
	app._navigate("Sélections")
	if _est_annonce(app, event): load("res://ui/selections_echange.gd").ouvrir(app)

## Courrier de la liste annoncée encore ouverte (avant le premier jour du rassemblement).
static func _est_annonce(app: Control, event: Dictionary) -> bool:
	var liste: Dictionary = load("res://ui/selections_echange.gd").annonce(app.model.get("international", {}))
	return not liste.is_empty() and str(event.get("id", "")) == "annonce/%s/%s/%s" % [liste.competitionId, liste.nation, liste["from"]]

static func _retour_doublon(app: Control) -> bool:
	return not (Doublon.donnees(app.model).get("retours", []) as Array).is_empty()

static func _is_club_return(app: Control, event: Dictionary) -> bool:
	return event.get("kind") == "international_return" and not app.Immersive.Selections.nation_only(app.model)

static func _has_match_sheet(app: Control, event: Dictionary) -> bool:
	var fixture: Dictionary = app.Immersive.Selections.current_fixture(app.model)
	return not fixture.is_empty() and event.id == "match-day/" + str(fixture.id) and not app.Immersive.Selections.Sheet.slots(app.model.international).is_empty()

static func _current_expiry_roster(model: Dictionary) -> Dictionary:
	var expiring: Variant = model.get("decisions", {}).get("recruitment", {}).get("expiring")
	if not expiring is Array: return {}
	var roster := U.defaults()
	roster.contract = "Fin de saison"
	roster.sort = "Échéance"
	roster.immersive_tab = 2
	var season := int(model.get("meta", {}).get("season", 1))
	var displayed := U.players(model.get("squad", []), roster, season)
	var displayed_ids := displayed.map(func(player: Dictionary): return str(player.id))
	var expiring_ids: Array = expiring.map(func(player: Dictionary): return str(player.id))
	displayed_ids.sort()
	expiring_ids.sort()
	# Le filtre inclut aussi les contrats antérieurs que certaines sauvegardes conservent.
	if displayed_ids != expiring_ids: return {}
	return {"roster":roster, "count":displayed_ids.size()}

static func _open_expiry_roster(app: Control, roster: Dictionary) -> void:
	app.management_ui.roster = roster
	app.management_ui.profile_scroll = 0
	app.roster_filter = roster.family
	app.roster_sort = roster.sort
	app.selected_player = ""
	app._navigate("Effectif", false)

static func _choose_calendar_preparation(app: Control, card: Panel, id: String, choice: String) -> void:
	if app._command("calendar_mail_decide",{"id":id, "choice":choice}):
		for name in ["InboxRecalibratePreparation", "InboxKeepPreparation"]:
			var action := card.get_node_or_null(name) as Button
			if action != null: action.disabled = true
