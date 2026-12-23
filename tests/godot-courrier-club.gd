extends SceneTree
## Courrier du club (native/engine/club-mail.cjs, ui/club_mail.gd), Godot réel + worker réel, carrière Monde
## (world-champ) partie de la veille de la saison :
## - un jour de calendrier plus tard, des mails du club sont en Réception ; l'un appelle une réponse ;
## - le clic sur une réponse l'affiche tout de suite (décision optimiste), le moteur la confirme (meta.clubMailReply)
##   et le mail n'offre plus de réponse ; le bouton « Ouvrir » mène à l'écran concerné ;
## - arrêts informatifs de « Continuer » : veille -> Composition, rapport médical -> Effectif filtré sur les
##   blessés, courrier -> le mail sélectionné en Réception.
## - Réception façon FM (demande de Léo 16/11) en 2560×1440, 1920×1080, 1440×900 et 1280×720 : liste (1/3) à gauche
##   sur toute la hauteur, mail ouvert en grand (2/3), plus de cartes de courriers liés en bas à droite,
##   réponses visibles en bas du mail, aucun chevauchement ni texte qui déborde ; ouverture, lu/non lu, ordre de
##   la liste identique à l'ordre d'affichage (raccourci Espace « prochain non lu »).
## - Maquette B (choix de Léo du 08/12) : filtres et services en pastilles colorées au-dessus des deux colonnes (deux
##   rangées au plus), réponses d'un courrier à faire sur sa ligne (un clic envoie sans ouvrir le courrier), aucune flèche
##   d'effet, avis de Gabi tiré du moteur ;
##   plus de bande « Les invitations du club » (les invitations sont des messages de la liste, à faire), icône de service
##   à la place d'un même visage, pas de vide au-dessus des réponses du mail ouvert.
## - Direction A (maquette validée le 18/11) : liste groupée par jour, panneau « Concerné » affiché ou masqué, coupure de
##   presse, tableau de l'infirmerie, réponses sans effet annoncé, ordre du raccourci Espace.
## Captures (rendu graphique) : CD_COURRIER_CAPTURES=<dossier>.
## Imprime une ligne COURRIER {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const ClubMail = preload("res://ui/club_mail.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_COURRIER_CAPTURES")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const C = preload("res://ui/immersive08/components.gd")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	await wait_engine()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func button(name: String) -> Button:
	return app.root_content.find_child(name, true, false) as Button if is_instance_valid(app.root_content) else null

func run() -> void:
	root.size = Vector2i(1600, 900)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	check(app.model.get("club") is Dictionary, "Carrière Monde créée")
	await reply_and_open()
	await delegate_to_gabi()
	await info_stops()
	await reply_from_list()
	print("COURRIER ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

## Un jour plus tard : un mail qui appelle une réponse, réponse au clic, puis écran concerné.
func reply_and_open() -> void:
	var mail: Dictionary = {}
	for day in 4:
		for item: Dictionary in ClubMail.mails(app.model):
			if ClubMail.awaiting(app.model, item) and (item.reponses as Array).any(func(r: Dictionary) -> bool: return r.disponible):
				mail = item
		if not mail.is_empty(): break
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	check(not mail.is_empty(), "Un mail du club attend une réponse")
	if mail.is_empty(): return
	for size: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1280, 720)]: await reception_layout(mail, size)
	# Recette du 17/11 : le bilan de Gabi propose quatre réponses, coupées sur une seule rangée
	# (« Axer la semaine sur la conquêt »). Mêmes contrôles avec ses quatre libellés réels, au plus étroit.
	var original: Array = mail.reponses
	mail.reponses = [
		{"id":"conquete", "libelle":"Axer la semaine sur la conquête", "disponible":true, "effets":""},
		{"id":"defense", "libelle":"Axer sur la défense et la discipline", "disponible":true, "effets":""},
		{"id":"pied", "libelle":"Axer sur le jeu au pied", "disponible":true, "effets":""},
		{"id":"plan", "libelle":"Garder notre plan", "disponible":true, "effets":""},
	]
	await reception_layout(mail, Vector2i(1280, 720))
	mail.reponses = original
	await invitations_in_list(mail)
	await direction_a(mail)
	root.size = Vector2i(1600, 900)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle()
	var row: Node = app.root_content.find_child("InboxClubMail_" + str(mail.id).replace("-", "_"), true, false)
	check(row != null, "Mail rangé dans la Réception · " + str(mail.sujet))
	var option: Dictionary = (mail.reponses as Array).filter(func(r: Dictionary) -> bool: return r.disponible)[0]
	var reply := button("InboxClubMailReply_" + str(option.id))
	check(reply != null and not reply.disabled, "Bouton de réponse « " + str(option.libelle) + " »")
	if reply == null: return
	check(not str(reply.tooltip_text).is_empty() and arrows(reply).is_empty(), "Réponse en info-bulle, sans flèche d'effet")
	check(button("InboxClubMailSend") == null, "Aucun bouton « Envoyer » : le clic suffit (règle de Léo du 23/11/2026)")
	# Tuiles « remplies » (retouche de Léo du 23/11) : libellé à la taille du corps du message, effets et icône grands.
	var tile_label := reply.find_child("InboxReplyLabel", true, false) as Label
	check(tile_label != null and tile_label.get_theme_font_size("font_size") >= maxi(12, roundi(24 * C.density)), "Libellé de tuile à la taille du corps (%s px)" % (str(tile_label.get_theme_font_size("font_size")) if tile_label != null else "?"))
	for effect: Node in reply.find_children("InboxReplyEffect*", "Label", true, false): check((effect as Label).get_theme_font_size("font_size") >= maxi(12, roundi(20 * C.density)), "Effet de tuile lisible : " + (effect as Label).text)
	var tile_icon := reply.find_child("InboxReplyIcon", true, false) as Control
	check(tile_icon != null and tile_icon.size.y >= 70.0 * C.density, "Icône de tuile grande")
	var todo_before := int(button("InboxActivity_todo").text.get_slice(" ", 2)) if button("InboxActivity_todo") != null else -1
	var awaited: bool = Reception.Reading.status(Reception._messages(app).filter(func(m: Dictionary) -> bool: return str(m.id) == str(mail.id))[0], app.model).key == "todo"
	if awaited: check(row.find_child("InboxRowUrgence", true, false) != null and row.find_child("InboxRowRequired", true, false) == null, "Avant la réponse : icône d'urgence dans la liste (le liseré est réservé au courrier sélectionné, Léo 22/12/2026)")
	if awaited: check(row.find_children("InboxRowReply_*", "Button", true, false).is_empty(), "La ligne ne porte plus de bouton de réponse (demande de Léo, 19/12/2026) : la réponse est dans le panneau")
	reply.pressed.emit()
	await process_frame
	check(str(app.model.get("clubLife", {}).get("clubMail", {}).get("reponses", {}).get(str(mail.id), "")) == str(option.id), "Un clic envoie la réponse, affichée dès le clic")
	await wait_engine()
	var receipt: Variant = app.model.get("meta", {}).get("clubMailReply")
	check(receipt is Dictionary and receipt.get("choice") == option.id, "Réponse confirmée par le moteur")
	if app.route != "Réception":
		app._navigate("Réception", false)
		await settle()
	check(button("InboxClubMailReply_" + str(option.id)) == null, "Plus de réponse proposée une fois répondu")
	# Répondu : la ligne redevient normale (ni rouge ni « RÉPONSE REQUISE »), marque sobre « ✓ RÉPONDU », compteur À faire à jour.
	await answered_row(mail)
	var todo_after: Array = Reception._messages(app).filter(func(m: Dictionary) -> bool: return Reception.Reading.status(m, app.model).key == "todo").map(func(m: Dictionary) -> String: return str(m.id))
	check(not todo_after.has(str(mail.id)), "Répondu : le courrier sort des « À faire »")
	var attente_apres: int = Reception._messages(app).filter(func(m: Dictionary) -> bool: return Reception.Reading.status(m, app.model).key == "waiting").size()
	if awaited: check(button("InboxActivity_todo") != null and button("InboxActivity_todo").text == "À traiter %d" % (todo_after.size() + attente_apres), "Compteur « À traiter » mis à jour après la réponse (avant %d)" % todo_before)
	var done: Node = app.root_content.find_child("InboxReplyDone", true, false)
	check(done != null and done.find_child("InboxReplyDoneWho", true, false) != null and (done.find_child("InboxReplyDoneWho", true, false) as Label).text == "TA RÉPONSE", "Bande de la réponse donnée : « TA RÉPONSE »")
	var open := button("InboxClubMailOpen")
	check(open != null and str(open.text).begins_with("Ouvrir"), "Bouton vers l’écran concerné")
	if open == null: return
	var expected := ClubMail.route_of(str(mail.ecran))
	open.pressed.emit()
	await settle()
	# « Presse » ouvre l'onglet Revue de presse de Compétitions (accord de Léo via le directeur, 30/11) : l'écran affiché est Classements.
	if expected == "Presse": check(app.route == "Classements" and str(app.management_ui.get("competition", {}).get("tab", "")) == "revue", "Écran concerné ouvert : onglet Revue de presse de Compétitions (actuel : " + app.route + ")")
	elif str(mail.ecran) != "fiche": check(app.route == expected, "Écran concerné ouvert : " + expected + " (actuel : " + app.route + ")")

## « Déléguer à Gabi » (choix de Léo du 23/11/2026) : un clic, Gabi répond à ta place avec une des réponses du mail
## (celle que le moteur annonce dans `adjoint`), affichée dès le clic, confirmée par le moteur, puis « GABI A RÉPONDU ».
func delegate_to_gabi() -> void:
	var mail: Dictionary = {}
	for day in 4:
		for item: Dictionary in ClubMail.mails(app.model):
			if ClubMail.awaiting(app.model, item) and item.get("adjoint") is String: mail = item
		if not mail.is_empty(): break
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	check(not mail.is_empty(), "Un mail du club que Gabi peut traiter")
	if mail.is_empty(): return
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle()
	var delegate := button("InboxClubMailDelegate")
	check(delegate != null and not delegate.disabled, "Tuile « Déléguer à Gabi »")
	if delegate == null: return
	var expected := str(mail.adjoint)
	delegate.pressed.emit()
	await process_frame
	var box: Dictionary = app.model.get("clubLife", {}).get("clubMail", {})
	check(str(box.get("reponses", {}).get(str(mail.id), "")) == expected and box.get("delegues", {}).get(str(mail.id), false) == true, "Réponse de Gabi affichée dès le clic : " + expected)
	await wait_engine()
	var receipt: Variant = app.model.get("meta", {}).get("clubMailReply")
	check(receipt is Dictionary and receipt.get("choice") == expected and receipt.get("delegue") == true, "Le moteur applique la réponse de Gabi")
	if app.route != "Réception":
		app._navigate("Réception", false)
		await settle()
	var who := app.root_content.find_child("InboxReplyDoneWho", true, false) as Label
	check(who != null and who.text == "GABI A RÉPONDU", "Bande « GABI A RÉPONDU »")
	var label := app.root_content.find_child("InboxReplyDoneLabel", true, false) as Label
	var libelle := ""
	for option: Dictionary in mail.reponses:
		if str(option.id) == expected: libelle = str(option.libelle)
	check(label != null and label.text == libelle, "Réponse de Gabi écrite : " + libelle)
	var ouvert_gabi: String = str(Reception._state(app).selected)
	await filtre("InboxFolder0")
	var row: Node = app.root_content.find_child("InboxClubMail_" + str(mail.id).replace("-", "_"), true, false)
	check(row != null and not str(row.get_meta("message_text", "")).contains("Gabi a répondu : " + libelle), "La lettre ne répète pas la réponse de Gabi déjà dite par la bande du bas")
	await retour_decisions(ouvert_gabi)
	check(button("InboxClubMailDelegate") == null, "Plus de délégation une fois répondu")
	await answered_row(mail)

## Flèches d'effet écrites sur un contrôle (textes et info-bulles de tout son contenu) : il ne doit y en avoir aucune.
func arrows(control: Control) -> Array:
	var texts: Array = [control.tooltip_text]
	for item: Node in control.find_children("*", "Control", true, false):
		texts.append((item as Control).tooltip_text)
		if item is Label or item is Button: texts.append(str(item.get("text")))
	return texts.filter(func(text: String) -> bool: return text.contains("▲") or text.contains("▼"))

## Ligne allégée (19/12/2026) : plus de réponse dans la liste ; un clic ouvre le courrier, la réponse se donne dans le panneau
## (une commande, courrier lu, ligne sans rouge).
func reply_from_list() -> void:
	# Carrière neuve : les jours avancés plus haut s'arrêtent sur une rencontre à jouer.
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	var mail: Dictionary = {}
	var option: Dictionary = {}
	for day in 8:
		for item: Dictionary in ClubMail.mails(app.model):
			if not ClubMail.awaiting(app.model, item) or str(item.get("categorie", "")) == "meteo": continue
			for choice: Dictionary in item.reponses:
				if choice.disponible and not choice.get("ouvrir", false):
					mail = item
					option = choice
		if not mail.is_empty(): break
		await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	check(not mail.is_empty(), "Un courrier à réponse directe pour la liste")
	if mail.is_empty(): return
	var id := str(mail.id)
	app._reset_reception()
	app._navigate("Réception", false)
	await settle()
	var others: Array = Reception._messages(app).filter(func(m: Dictionary) -> bool: return str(m.id) != id and not m.has("press_invitation"))
	check(not others.is_empty(), "Un autre courrier à garder ouvert")
	if others.is_empty(): return
	var opened := str(others[0].id)
	var state: Dictionary = app.management_ui.reception
	state.selected = opened
	state.expanded_threads[Reception.Reading.thread_key(others[0])] = true
	state.marks.erase(id)
	app._render()
	await settle()
	opened = str(state.selected)
	check(opened != id, "Le courrier répondu n'est pas celui qui est ouvert")
	var line := app.root_content.find_child("InboxClubMail_" + id.replace("-", "_"), true, false) as Button
	check(line != null and line.find_children("InboxRowReply_*", "Button", true, false).is_empty() and line.find_child("InboxTodoTag", true, false) == null and line.find_child("InboxRowUrgence", true, false) != null, "La ligne n'a ni bouton ni étiquette, seulement l'icône d'urgence")
	if line == null: return
	line.pressed.emit()
	await settle(8)
	check(str(state.selected) == id, "Un clic sur la ligne ouvre le courrier dans le panneau")
	var tile := app.root_content.find_child("InboxClubMailReply_" + str(option.id), true, false) as Button
	check(tile != null and not tile.disabled, "La réponse attendue est dans le panneau : " + str(option.libelle))
	check((app.root_content.find_child("InboxClubMailDelegate", true, false) != null) == (mail.get("adjoint") is String), "« Déléguer à Gabi » dans le panneau seulement s'il accepte la délégation")
	if tile == null or tile.disabled: return
	var sequence: int = app.bridge._next_id
	tile.pressed.emit()
	await wait_engine()
	check(str(app.model.get("clubLife", {}).get("clubMail", {}).get("reponses", {}).get(id, "")) == str(option.id), "Un clic sur la réponse du panneau l'envoie, sans confirmation")
	check(state.marks.get(id, {}).get("read", false), "Répondu : lu")
	check(app.bridge._next_id == sequence + 1 and app.route == "Réception", "Une seule commande, on reste en Réception")
	var receipt: Variant = app.model.get("meta", {}).get("clubMailReply")
	check(receipt is Dictionary and receipt.get("id") == id and receipt.get("choice") == option.id, "Réponse confirmée par le moteur")
	await answered_row(mail)

## Ligne d'un courrier répondu : sans liseré rouge ni icône d'urgence ; « TA RÉPONSE » / « GABI A RÉPONDU » se lit dans le panneau.
## Retour à « Tous », le courrier qui était ouvert le reste.
func retour_decisions(ouvert: String) -> void:
	await filtre("InboxFolder0")
	if not ouvert.is_empty():
		Reception._state(app).selected = ouvert
		app._render()
		await settle(6)

func answered_row(mail: Dictionary) -> void:
	# Un courrier répondu reste dans « Tous ».
	var ouvert: String = str(Reception._state(app).selected)
	await filtre("InboxFolder0")
	var line: Node = app.root_content.find_child("InboxClubMail_" + str(mail.id).replace("-", "_"), true, false)
	check(line != null, "Courrier répondu toujours dans la liste")
	if line == null:
		await retour_decisions(ouvert)
		return
	check(line.find_child("InboxRowRequired", true, false) == null and line.find_child("InboxRowRequiredRule", true, false) == null and line.find_child("InboxRowUrgence", true, false) == null, "Répondu : plus de rouge ni d'icône d'urgence")
	await retour_decisions(ouvert)


## Non-régression (18/11) : « Lésion des ischio-jambiers » coupé dans le tableau de l'infirmerie et le panneau « Concerné ».
## Aux deux résolutions, aucun libellé de blessure n'est coupé : retour à la ligne actif, ni clip ni ellipse, taille minimale ≤ taille allouée.
func injury_name_fits() -> void:
	var longest := "Lésion des ischio-jambiers"
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
		app._render()
		await settle(10)
		app._render()
		await settle(8)
		var tag := " · %dx%d" % [size.x, size.y]
		var cells: Array = []
		for row: Node in app.root_content.find_children("InboxInfirmaryRow_*", "", true, false):
			for cell: Node in row.get_children():
				if cell is Label and (cell as Label).text.contains(longest): cells.append(cell)
		check(not cells.is_empty(), "Libellé de blessure le plus long présent dans le tableau" + tag)
		var availability := node("InboxConcernedAvailability") as Label
		check(availability != null and availability.text.contains(longest), "Libellé de blessure le plus long présent dans « Concerné »" + tag)
		if availability != null: cells.append(availability)
		for cell: Label in cells:
			var needed := cell.get_minimum_size()
			check(not cell.clip_text and cell.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "Blessure sans clip ni ellipse : " + cell.text + tag)
			check(cell.autowrap_mode != TextServer.AUTOWRAP_OFF or needed.x <= cell.size.x + 1.0, "Blessure : retour à la ligne actif ou largeur suffisante : " + cell.text + tag)
			check(needed.y <= cell.size.y + 1.0 and needed.x <= cell.size.x + 1.0, "Blessure entièrement visible (min %s, alloué %s) : %s%s" % [needed, cell.size, cell.text, tag])
			var lines := cell.get_line_count()
			check(lines * cell.get_line_height() <= cell.size.y + 1.0, "Hauteur de ligne qui suit (%d lignes) : %s%s" % [lines, cell.text, tag])
		# Tableau : une ligne par joueur de l'infirmerie, en-tête figé au-dessus des lignes, première ligne visible.
		var rows: Array = app.root_content.find_children("InboxInfirmaryRow_*", "", true, false)
		check(rows.size() == Reception.infirmary_rows(app.model).size() and rows.size() > 0, "Toutes les lignes de l'infirmerie présentes (%d)%s" % [rows.size(), tag])
		var scroller := node("InboxInfirmaryScroll") as ScrollContainer
		check(scroller != null and not rows.is_empty() and scroller.get_global_rect().grow(1.0).encloses((rows[0] as Control).get_global_rect()), "Première ligne de l'infirmerie visible" + tag)
		if scroller != null and node("InboxInfirmary") != null:
			var header := (node("InboxInfirmary") as Control).get_child(1) as Control
			check(header.get_global_rect().end.y <= scroller.get_global_rect().position.y + 1.0, "En-tête du tableau figé au-dessus des lignes" + tag)
			check(scroller.get_v_scroll_bar().max_value <= scroller.get_v_scroll_bar().page + 2.0 or scroller.size.y >= Reception.INFIRMARY_MAX_ROWS * C.density - 2.0, "Lignes toutes visibles ou défilement sous l'en-tête figé" + tag)
		# Cartes de réponse : ni clip ni ellipse, texte entier dans la carte.
		for reply: Node in app.root_content.find_children("InboxClubMailReply_*", "Button", true, false):
			var box := (reply as Control).get_global_rect()
			for part: Node in reply.find_children("*", "Label", true, false):
				var part_label := part as Label
				check(not part_label.clip_text and part_label.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS and part_label.max_lines_visible < 0, "Carte de réponse sans clip ni ellipse : " + part_label.text + tag)
				check(part_label.get_minimum_size().y <= part_label.size.y + 1.0 and part_label.get_global_rect().end.y <= box.end.y + 1.0, "Texte de carte entièrement dans la carte : " + part_label.text + tag)

## Arrêts informatifs : écran utile préparé pour la réponse de « Continuer ».
func info_stops() -> void:
	check(ClubMail.stop_route(app, {"kind":"info", "type":"veille", "ecran":"Composition"}) == "Composition", "Veille de match : composition")
	check(ClubMail.stop_route(app, {"kind":"info", "type":"medical", "ecran":"infirmerie"}) == "Effectif", "Rapport médical : effectif")
	check(str(app.management_ui.get("roster", {}).get("available", "")) == "Blessés", "Rapport médical : filtre des blessés")
	check(ClubMail.stop_route(app, {"kind":"info", "type":"mi_saison", "ecran":"Classements"}) == "Classements", "Mi-saison : classement")
	check(ClubMail.stop_route(app, {"kind":"info", "type":"mercato", "ecran":"Recrutement"}) == "Recrutement", "Marché : recrutement")
	var mails := ClubMail.mails(app.model)
	if not mails.is_empty():
		check(ClubMail.stop_route(app, {"kind":"info", "type":"courrier", "ecran":"Réception", "mail":str(mails[0].id)}) == "Réception", "Courrier : Réception")
		check(str(app.management_ui.reception.selected) == str(mails[0].id), "Courrier : le mail est sélectionné")
		# Arrêt d'info du jour qui range plusieurs courriers (18/11/2026) : Réception sur le plus important.
		var ids: Array = mails.map(func(m: Dictionary) -> String: return str(m.id))
		check(ClubMail.stop_route(app, {"kind":"info", "type":"groupe", "ecran":"Réception", "mail":ids[-1], "mails":ids}) == "Réception", "Arrêt d'info groupé : Réception")
		check(str(app.management_ui.reception.selected) == str(ids[-1]), "Arrêt d'info groupé : le plus important sélectionné")
	# Le plus important du jour en tête de la Réception : réponse attendue avant info, info avant routine.
	var action := {"id":"mail-1", "club_mail":{"importance":2988}}
	var info := {"id":"mail-3", "club_mail":{"importance":1970}}
	var routine := {"id":"mail-2", "club_mail":{"importance":992}}
	check(Reception._arrival(action) > Reception._arrival(info) and Reception._arrival(info) > Reception._arrival(routine), "Réception : le plus important du jour en tête")

func node(name: String) -> Control:
	return app.root_content.find_child(name, true, false) as Control if is_instance_valid(app.root_content) else null

## Texte lu dans le mail ouvert : corps du mail, ou colonnes de la coupure de presse.
func reading_text() -> String:
	var text := node("InboxMessageText")
	if text is RichTextLabel: return (text as RichTextLabel).get_parsed_text()
	if text is Label: return (text as Label).text
	var clipping := node("InboxPressClipping")
	if clipping == null: return ""
	return " ".join(PackedStringArray(clipping.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)))

func rows() -> Array:
	var list := node("InboxMessageRows")
	return [] if list == null else list.get_children().filter(func(item: Node) -> bool: return item.has_meta("message_id"))

func expand_threads() -> void:
	for attempt in 24:
		var list := node("InboxMessageRows")
		if list == null: return
		var closed: Array = list.get_children().filter(func(item: Node) -> bool: return item.has_meta("thread_key") and item is Button and item.text.begins_with("▸"))
		if closed.is_empty(): return
		closed[0].pressed.emit()
		await settle()

## Part de la hauteur du mail ouvert laissée vide sous son dernier élément peint (rappel Espace exclu,
## conteneurs de mise en page exclus : ils s'étirent sans rien dessiner).
func mail_void(detail: Control) -> float:
	if detail == null: return 1.0
	var area := detail.get_global_rect()
	var lowest := area.position.y
	for item: Node in detail.find_children("*", "Control", true, false):
		var control := item as Control
		if not control.is_visible_in_tree() or control.size.y <= 0 or str(control.name) == "InboxSpaceHint" or control is Container: continue
		lowest = maxf(lowest, minf(control.get_global_rect().end.y, area.end.y))
	return maxf(0.0, area.end.y - lowest) / maxf(1.0, area.size.y)

## Disposition façon Football Manager, ouverture d'un mail, lu/non lu, ordre de la liste.
func reception_layout(mail: Dictionary, size: Vector2i) -> void:
	var tag := "%dx%d" % [size.x, size.y]
	root.size = size
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(8)
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(capture_dir)
		check(root.get_texture().get_image().save_png(capture_dir.path_join("reception-" + tag + ".png")) == OK, "Capture " + tag)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	var list := node("InboxMessages")
	var detail := node("InboxDetail")
	check(list != null and detail != null, "Liste et mail ouvert présents · " + tag)
	if list == null or detail == null: return
	var l := list.get_global_rect()
	var d := detail.get_global_rect()
	check(screen.encloses(l.grow(-1)) and screen.encloses(d.grow(-1)), "Liste et mail dans la fenêtre · " + tag + " " + str(l) + " " + str(d))
	check(l.end.x <= d.position.x, "Liste à gauche du mail · " + tag)
	check(absf(l.position.y - d.position.y) < 2.0 and d.size.y <= l.size.y + 2.0, "Mail aligné en haut de la liste, sans la dépasser · " + tag)
	var useful := d.end.x - l.position.x
	check(d.size.x >= .6 * useful, "Mail ouvert ≥ 60 %% de la largeur utile · %s (%.0f / %.0f)" % [tag, d.size.x, useful])
	check(l.size.x <= .36 * useful and l.size.x >= .30 * useful, "Liste à un tiers · %s (%.0f / %.0f)" % [tag, l.size.x, useful])
	for gone in ["InboxContext", "InboxCategoryChart", "InboxFolders", "InboxActivityFilters", "ContextualInvitations", "InboxCategory0", "InboxActivity_all", "InboxSubject"]:
		check(node(gone) == null, "Plus de bloc séparé « " + gone + " » · " + tag)
	check(app.root_content.find_children("InboxRelated_*", "", true, false).is_empty(), "Plus de cartes de courriers en bas à droite · " + tag)
	# Trois vues seulement, la recherche et les archives (Léo, 22/12/2026 : « beaucoup moins de catégories »), sur une rangée en
	# tête de la liste. Plus d'onglet par service, « À savoir », « En attente » ni « Favoris ».
	for gone in ["InboxFolder2", "InboxActivity_info", "InboxActivity_waiting", "BandeauFiltres", "InboxDebutBandeau"]:
		check(node(gone) == null, "Plus de « " + gone + " » · " + tag)
	check(app.root_content.find_children("InboxService_*", "", true, false).is_empty(), "Plus d'onglet par service · " + tag)
	var chips: Array[Button] = []
	var lines := {}
	for name: String in ["InboxFolder0", "InboxFolder1", "InboxActivity_todo", "InboxRechercheBouton", "InboxFolder3"]:
		var chip := node(name) as Button
		check(chip != null and l.grow(1).encloses(chip.get_global_rect()), "Vue en tête de la liste · " + name + " · " + tag)
		if chip == null: continue
		chips.append(chip)
		lines[roundi(chip.get_global_rect().position.y)] = true
		check(chip.size.x + .5 >= chip.get_theme_font("font").get_string_size(chip.text, HORIZONTAL_ALIGNMENT_LEFT, -1, chip.get_theme_font_size("font_size")).x, "Vue entière · " + chip.text + " · " + tag)
	check(lines.size() == 1, "Vues sur une seule rangée · " + tag + " (" + str(lines.size()) + ")")
	for i in chips.size():
		for j in range(i + 1, chips.size()):
			check(not chips[i].get_global_rect().grow(-1).intersects(chips[j].get_global_rect().grow(-1)), "Vues sans recouvrement · %s / %s · %s" % [chips[i].name, chips[j].name, tag])
	check(node("InboxSort") == null and list.find_child("InboxMarkAllRead", true, false) == null, "Pas de tri ni de « Tout marquer comme lu » dans la liste (le lien est en haut à droite de l'écran) · " + tag)
	check(node("InboxMarkAllRead") != null, "Lien « Tout marquer comme lu → » présent en haut à droite · " + tag)
	# Lignes allégées (19/12/2026) : ni bouton ni étiquette dans la ligne ; l'icône d'urgence est dedans.
	var urgences := 0
	for row: Button in rows():
		check(row.find_children("*", "Button", true, false).is_empty() or row.has_meta("thread_key"), "Aucun bouton dans une ligne de courrier · " + tag)
		var urgence := row.find_child("InboxRowUrgence", true, false) as Control
		if urgence != null:
			urgences += 1
			check(row.get_global_rect().grow(1).encloses(urgence.get_global_rect()), "Icône d'urgence dans sa ligne · " + tag)
	check(urgences > 0, "Au moins un courrier porte son icône d'urgence · " + tag)
	# Le mail ouvert : texte lisible, réponses visibles en bas du mail, aucun chevauchement.
	var text := node("InboxMessageText")
	check(reading_text().contains(str(mail.get("corps", "")).split("\n")[0].left(30)), "Le mail sélectionné est ouvert · " + tag)
	if text != null:
		var size_name := "normal_font_size" if text is RichTextLabel else "font_size"
		check(text.get_theme_font_size(size_name) >= maxi(12, roundi(20 * C.density)), "Texte du lettre lisible (%d px) · %s" % [text.get_theme_font_size(size_name), tag])
		var scroll := node("InboxReadingScroll") as ScrollContainer
		# Courrier « tableau » (10/12/2026) : sur une décision de joueur, la carte et la comparaison tiennent sans défiler, le
		# texte suit dessous ; sans tableau, le mail tient entier.
		var tableau := node("InboxSamePosition")
		if scroll != null and tableau != null: check(scroll.get_global_rect().grow(1).encloses(tableau.get_global_rect()), "Carte et comparaison visibles sans défiler · %s · %s %s" % [tag, scroll.get_global_rect(), tableau.get_global_rect()])
		elif scroll != null: check(not scroll.get_v_scroll_bar().visible, "Pas de défilement inutile du mail · %s · dépasse de %.0f px" % [tag, scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page])
		var letter := node("InboxLetter") as PanelContainer
		check(letter != null and (letter.get_theme_stylebox("panel") as StyleBoxFlat).bg_color != C.Charte.PAPIER and app.root_content.find_children("InboxLetter", "", true, false).size() == 1, "Un seul courrier ouvert, sans feuille crème · " + tag)
	var actions: Array = detail.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	var replies: Array = actions.filter(func(b: Button) -> bool: return str(b.name).begins_with("InboxClubMailReply_"))
	check(not replies.is_empty(), "Réponses du courrier affichées · " + tag)
	for reply: Button in replies:
		check(d.encloses(reply.get_global_rect()), "Réponse dans le mail · " + str(reply.name) + " · " + tag)
		check(reply.size.x >= reply.get_theme_font("font").get_string_size(reply.text, HORIZONTAL_ALIGNMENT_LEFT, -1, reply.get_theme_font_size("font_size")).x * .98, "Libellé de réponse entier · " + reply.text + " · " + tag)
		check(reply.size.y >= 24.0, "Bouton de réponse lisible (%.0f px) · %s" % [reply.size.y, tag])
	# Pas de vide : les actions sont collées sous le contenu (texte, pièces liées) et le pied tient dans la carte. La bande
	# « RÉPONSE REQUISE » est posée au bas du mail (choix de Léo du 23/11/2026) : hors de ce contrôle.
	var pied: Array = actions.filter(func(b: Button) -> bool: return not str(b.get_path()).contains("InboxReplyBand"))
	if not pied.is_empty():
		var first_top := 100000.0
		var last_bottom := 0.0
		for action: Button in pied:
			first_top = minf(first_top, action.get_global_rect().position.y)
			last_bottom = maxf(last_bottom, action.get_global_rect().end.y)
		var content_bottom := d.position.y
		for item: Control in detail.find_children("*", "Control", true, false):
			if not item.is_visible_in_tree() or item is Panel or item is TextureRect or item is Button or item.get_parent() is ScrollContainer: continue
			if item.get_global_rect().position.y < first_top - 1.0 and (item is Label or item is ScrollContainer): content_bottom = maxf(content_bottom, item.get_global_rect().end.y)
		for item: Button in detail.find_children("*", "Button", true, false):
			if item.is_visible_in_tree() and item.get_global_rect().end.y < first_top - 1.0: content_bottom = maxf(content_bottom, item.get_global_rect().end.y)
		var gap := first_top - content_bottom
		check(gap <= .25 * d.size.y, "Pas de vide entre le contenu du mail et ses actions · %s (%.0f px sur %.0f)" % [tag, gap, d.size.y])
	# Les réponses viennent juste sous le contenu (demande de Léo, 18/11) : pas de grand vide au-dessus de « TA RÉPONSE ».
	var reading := node("InboxReadingScroll")
	var heading := node("InboxReplyHeading")
	if reading != null and heading != null:
		var hole := heading.get_global_rect().position.y - reading.get_global_rect().end.y
		check(hole <= .08 * d.size.y, "Réponses juste sous le contenu · %s (%.0f px sur %.0f)" % [tag, hole, d.size.y])
	for i in actions.size():
		check(d.encloses(actions[i].get_global_rect().grow(-1)), "Action dans le mail · " + str(actions[i].name) + " · " + tag)
		for j in range(i + 1, actions.size()):
			var a: Rect2 = actions[i].get_global_rect().grow(-1)
			var b: Rect2 = actions[j].get_global_rect().grow(-1)
			if a.intersects(b) and not actions[i].is_ancestor_of(actions[j]) and not actions[j].is_ancestor_of(actions[i]):
				check(false, "Chevauchement %s / %s · %s" % [actions[i].name, actions[j].name, tag])
	# Titre affirmé et mail complété (demande du 19/11) : « Réception. » à la taille des autres pages,
	# et pas de vide > 30 % de la hauteur sous le contenu du mail ouvert.
	var page_title := node("InboxPageTitle") as Label
	check(page_title != null and page_title.is_visible_in_tree() and page_title.get_theme_font_size("font_size") >= maxi(12, roundi(40 * C.density)), "Titre « Réception. » affirmé · " + tag)
	check(mail_void(detail) <= .30, "Mail sans vide > 30 %% sous son contenu · %s (%d %%)" % [tag, roundi(mail_void(detail) * 100)])
	# Un visage seulement pour une personne identifiée ; les expéditeurs de service n'en ont pas (la couleur de la famille suffit).
	var portraits := 0
	for row: Button in rows():
		var message: Array = Reception._messages(app).filter(func(item: Dictionary) -> bool: return str(item.id) == str(row.get_meta("message_id")))
		if message.is_empty(): continue
		if row.find_child("InboxRowFace", true, false) != null or row.find_child("InboxRowDoctor", true, false) != null:
			portraits += 1
			check(not Reception._sender_player(app, message[0]).is_empty() or row.find_child("InboxRowDoctor", true, false) != null, "Visage réservé à une personne identifiée · " + str(row.name) + " · " + tag)
		# La catégorie n'a plus d'onglet : chaque ligne la porte en étiquette, entière.
		var mot := row.find_child("InboxRowTagLabel", true, false) as Label
		check(mot != null and mot.text == Reception._service(message[0]) and mot.size.x + 1.0 >= mot.get_theme_font("font").get_string_size(mot.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mot.get_theme_font_size("font_size")).x, "Étiquette du service sur la ligne · " + str(row.name) + " · " + tag)
	# Ordre de la liste = ordre d'affichage (le raccourci Espace ouvre le premier non lu de cette liste).
	await expand_threads()
	var ids: Array = rows().map(func(row: Button) -> String: return str(row.get_meta("message_id")))
	check(ids == display_order() and not ids.is_empty(), "Liste dans l'ordre d'affichage · " + tag)
	# Ouvrir un autre mail : il passe lu ; « Marquer non lu » le remet en non lu.
	var others: Array = rows().filter(func(row: Button) -> bool: return str(row.get_meta("message_id")) != str(mail.id))
	if others.is_empty(): return
	var other: Button = others[0]
	var other_id := str(other.get_meta("message_id"))
	var state: Dictionary = app.management_ui.reception
	state.marks.erase(other_id)
	app._render(); await settle()
	other = node(Reception._row_id(Reception._messages(app).filter(func(item: Dictionary) -> bool: return str(item.id) == other_id)[0])) as Button
	check(other != null and other.find_child("UnreadDot", true, false) != null, "Non lu mis en évidence · " + tag)
	if other == null: return
	var other_text := str(other.get_meta("message_text"))
	other.pressed.emit()
	await settle()
	check(state.marks.get(other_id, {}).get("read", false), "Ouvert = lu · " + tag)
	check(reading_text() == other_text or reading_text().contains(str(Reception._messages(app).filter(func(item: Dictionary) -> bool: return str(item.id) == other_id)[0].get("club_mail", {}).get("corps", "")).split("\n")[0].left(30)), "Le mail cliqué s'ouvre en grand · " + tag)
	var toggle := node("InboxToggleRead") as Button
	check(toggle != null, "Marquer non lu proposé · " + tag)
	if toggle != null:
		toggle.pressed.emit(); await settle()
		check(not state.marks.get(other_id, {}).get("read", false), "Marqué non lu · " + tag)

## Ordre d'affichage de la boîte (dossier « Tous ») : priorités épinglées, puis jours (plus récents d'abord), fils
## regroupés. C'est aussi l'ordre de `next_unread` (raccourci Espace, #765).
## Ordre de la liste « Tous » (vue par défaut) : décisions et informations (22/12/2026).
func display_order() -> Array:
	return display_order_tout()

## Ordre complet (décisions et informations) d'après le moteur.
func display_order_tout() -> Array:
	return Reception.display_order(app).map(func(m: Dictionary) -> String: return str(m.id))

## Appuie sur un onglet de la rangée de filtres (« Tous » = InboxFolder0, « À traiter » = InboxActivity_todo).
func filtre(nom: String) -> void:
	var chip := button(nom)
	check(chip != null, "Onglet présent : " + nom)
	if chip != null: chip.pressed.emit()
	await settle(8)

## Les invitations du club sont des messages de la liste (catégorie Club, à faire), sans bande ni bouton blanc au-dessus de la boîte.
## Fixture d'interface contrôlée : le produit lit la projection du moteur, ici on y ajoute une invitation en attente.
func invitations_in_list(mail: Dictionary) -> void:
	var original: Dictionary = app.model.duplicate(true)
	var scenes: Dictionary = app.model.get("clubLife", {}).get("sceneInvitations", {})
	var entries: Array = scenes.get("invitations", []).duplicate(true)
	entries.append({"id":"qa-invitation", "title":"Entretien avec le staff", "reason":"Le nouveau manager prend ses fonctions : faire connaissance.", "status":"pending", "available":true})
	if not app.model.has("clubLife"): app.model.clubLife = {}
	if not app.model.clubLife.has("sceneInvitations"): app.model.clubLife.sceneInvitations = {}
	app.model.clubLife.sceneInvitations.invitations = entries
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(8)
	check(node("ContextualInvitations") == null, "Aucune bande d'invitations au-dessus de la boîte")
	var found: Array = Reception._messages(app).filter(func(item: Dictionary) -> bool: return item.has("scene_invitation") and item.id == "invitation:qa-invitation")
	check(found.size() == 1 and found[0].category == "Club", "Invitation du club : message de catégorie Club")
	if found.size() == 1: check(Reception.Reading.status(found[0], app.model).key == "todo", "Invitation du club : à faire")
	await expand_threads()
	var row := node("InboxSceneInvitation_qa_invitation") as Button
	check(row != null and row.get_parent() == node("InboxMessageRows"), "Invitation rangée dans la liste")
	if row != null:
		row.pressed.emit()
		await settle()
		var open := node("InboxOpenSceneInvitation") as Button
		check(open != null and not open.disabled and str(open.text).begins_with("Ouvrir"), "Invitation ouverte : bouton pour y répondre")
		if open != null:
			check(open.text == "Ouvrir l’entretien", "Entretien : bouton « Ouvrir l’entretien » (%s)" % open.text)
			check(open.text != open.text.to_upper(), "Entretien : libellé en casse normale, pas en capitales")
			check(open.has_theme_stylebox_override("normal") and open.get_theme_stylebox("normal") is StyleBoxFlat and (open.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.a == 0.0 and (open.get_theme_stylebox("normal") as StyleBoxFlat).border_color == C.Charte.FILET and open.get_theme_color("font_color") == C.Charte.IVOIRE, "Entretien : action principale en pilule à contour, texte ivoire (charte finale : le seul aplat doré reste Continuer), pas au style par défaut")
			var detail := node("InboxDetail") as Control
			check(detail != null and detail.get_global_rect().grow(1.0).encloses(open.get_global_rect()), "Entretien : bouton dans la colonne du message")
		check(Reception.scene_invitation_caption({"title":"Moment au club"}) == "Ouvrir l’invitation", "Autres invitations : « Ouvrir l’invitation »")
		# Les colonnes (liste, message, concerné) ne se recouvrent pas : aucune bande ne passe au-dessus d'elles.
		var colonnes: Array = ["InboxMessages", "InboxDetail", "InboxConcerne"].map(func(id: String): return node(id)).filter(func(c): return c is Control and (c as Control).is_visible_in_tree())
		check(colonnes.size() >= 2, "Réception : liste et message affichés")
		for i in colonnes.size():
			for j in range(i + 1, colonnes.size()):
				check(not (colonnes[i] as Control).get_global_rect().grow(-1.0).intersects((colonnes[j] as Control).get_global_rect().grow(-1.0)), "Réception : colonnes %s et %s sans chevauchement" % [colonnes[i].name, colonnes[j].name])
		check(app.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "OUVRIR").is_empty(), "Aucun bouton « OUVRIR » hors palette")
	var ids: Array = rows().map(func(item: Button) -> String: return str(item.get_meta("message_id")))
	check(ids == display_order() and ids.has("invitation:qa-invitation"), "Invitations dans l'ordre d'affichage (Espace = prochain non lu)")
	var marks: Dictionary = app.management_ui.reception.marks
	for item: Dictionary in Reception._messages(app): marks[item.id] = {"read":true}
	marks.erase("invitation:qa-invitation")
	check(str(Reception.next_unread(app).get("id", "")) == "invitation:qa-invitation", "Espace ouvre l'invitation non lue")
	app.model = original
	app._reset_reception(str(mail.id))

## Direction A (maquette « Bureau du manager », 18/11/2026) : liste groupée par jour, panneau « Concerné » affiché ou
## masqué, coupure de presse, tableau de l'infirmerie construit des blessures réelles, ordre du raccourci Espace.
## Fixture d'interface contrôlée : deux mails du club ajoutés à la projection (presse aujourd'hui, médical hier).
func direction_a(mail: Dictionary) -> void:
	var original: Dictionary = app.model.duplicate(true)
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	var today := str(app.model.meta.calendarToday)
	var yesterday := Reception._shift(today, -1)
	var squad: Array = app.model.squad
	check(squad.size() >= 2, "Effectif réel pour la direction A")
	if squad.size() < 2: return
	var star: Dictionary = squad[0]
	var hurt: Dictionary = squad[1]
	hurt.injury = 3
	hurt.injuryType = "ischios"
	hurt.injuryCause = "match"
	var doubtful: Dictionary = squad[2] if squad.size() > 2 else {}
	if not doubtful.is_empty():
		doubtful.injury = 0
		doubtful.condition = 50
	var press := {"id":"mail-990001", "type":"rumeur", "categorie":"presse", "date":today, "expediteur":"Le quotidien régional",
		"sujet":"Rumeur : " + str(star.name) + " courtisé", "status":"nouveau", "ecran":"Presse", "joueur":str(star.id), "arret":false,
		"corps":"Selon nos informations, deux clubs se renseignent sur le joueur.\n\nLe dossier pèse lourd dans un effectif qui peut difficilement se passer d'un titulaire.\n\nOn publie demain. Un démenti rassurera les tribunes.",
		"adjoint":"laisser", "reponses":[{"id":"dementir", "libelle":"Démentir fermement", "effets":"Supporters +2 · Moral −1", "disponible":true, "raison":""},
			{"id":"laisser", "libelle":"Laisser dire", "effets":"Médias +1 · Coût 1 000 €", "disponible":true, "raison":""}]}
	var rivals: Array = []
	for division: Dictionary in app.model.get("leagues", []):
		for row: Dictionary in division.get("rows", []):
			if str(row.get("id")) != str(app.model.club.get("id")): rivals.append(row)
	if not rivals.is_empty(): press.club = int(rivals[0].id)
	var rival_name := str(rivals[0].get("name", "Toulouse Capitole XV")) if not rivals.is_empty() else "Toulouse Capitole XV"
	# Bulletin du médecin tel que le moteur le rédige (type « blessure » de club-mail.json).
	var medical := {"id":"mail-990002", "type":"blessure", "categorie":"infirmerie", "date":yesterday, "expediteur":"Le médecin du club",
		"sujet":str(hurt.name) + " : Lésion des ischio-jambiers", "status":"nouveau", "ecran":"infirmerie", "arret":false, "joueur":str(hurt.id),
		"corps":"Coach, mauvaise nouvelle pour " + str(hurt.name) + " (" + str(hurt.pos) + "). Il est sorti touché sur le terrain de " + rival_name + " (24-17, le " + yesterday.substr(8, 2) + "/" + yesterday.substr(5, 2) + "). Diagnostic : lésion des ischio-jambiers. Il est indisponible 3 semaines.\n\nMuscle à reconstruire : reprise progressive des courses. Revenir trop vite, c'est s'exposer à une rechute plus longue.\n\nIl manquera le prochain match : prévois son remplaçant dans la composition.",
		"reponses":[{"id":"progressif", "libelle":"Le ménager à son retour", "effets":"Risque de rechute −8 (4 %) · Charge individuelle : charge allégée", "disponible":true, "raison":""},
			{"id":"repos", "libelle":"Le laisser au repos complet", "effets":"Risque de rechute −12 (0 %) · Retour retardé au " + Reception._shift(today, 28).substr(8, 2) + "/" + Reception._shift(today, 28).substr(5, 2) + " · Satisfaction −1 · Charge individuelle : repos", "disponible":true, "raison":""},
			{"id":"presser", "libelle":"Le relancer vite dans le groupe", "effets":"Risque de rechute +15 (27 %) · Retour avancé au " + Reception._shift(today, 14).substr(8, 2) + "/" + Reception._shift(today, 14).substr(5, 2) + " · Satisfaction +2 · Charge individuelle : séance collective", "disponible":true, "raison":""}]}
	if not app.model.clubLife.has("clubMail") or not app.model.clubLife.clubMail is Dictionary: app.model.clubLife.clubMail = {"mails":[], "reponses":{}}
	var box: Dictionary = app.model.clubLife.clubMail
	var same_a := {"id":"mail-990003", "type":"kine_bilan", "categorie":"infirmerie", "date":yesterday, "expediteur":"Le kiné du club",
		"sujet":"Point des soins", "status":"info", "ecran":"infirmerie", "arret":false, "corps":"Soins de routine.", "reponses":[]}
	var same_b := same_a.duplicate(true)
	same_b.id = "mail-990004"
	var weather := {"id":"mail-990005", "type":"meteo", "categorie":"meteo", "date":today, "expediteur":"L'intendant", "sujet":"Bulletin météo : vent fort",
		"status":"nouveau", "ecran":"Composition", "arret":true, "corps":"Vent fort annoncé.", "reponses":[{"id":"rien", "libelle":"Rien à changer", "effets":"", "disponible":true, "raison":""}]}
	box.mails = [weather, same_b, same_a, press, medical] + (box.get("mails", []) as Array)
	app._reset_reception("mail-990001")
	app._navigate("Réception", false)
	await settle(8)
	# Groupement par jour : en-têtes datés (« Mer 13 mars »), « Aujourd'hui » puis « Hier » à droite, chaque mail sous son jour.
	var list := node("InboxMessageRows")
	var headings: Array = [] if list == null else list.get_children().filter(func(n: Node) -> bool: return str(n.name).begins_with("InboxDay_"))
	var titles: Array = headings.map(func(n: Node) -> String: return (n.find_child("InboxDayRelatif", true, false) as Label).text if n.find_child("InboxDayRelatif", true, false) != null else "")
	var dates: Array = headings.map(func(n: Node) -> String: return (n.find_child("InboxDayLabel", true, false) as Label).text)
	var date_seule := RegEx.create_from_string("^(Lun|Mar|Mer|Jeu|Ven|Sam|Dim) [0-9]{1,2} [a-zéû]+( [0-9]{4})?$|^Plus tôt$")
	check(not dates.is_empty() and dates.all(func(d: String) -> bool: return date_seule.search(d) != null), "En-têtes de jour datés : " + str(dates))
	check(titles.has("Aujourd'hui") and titles.has("Hier"), "Mails groupés par jour : " + str(titles))
	if list != null and titles.has("Aujourd'hui") and titles.has("Hier"):
		var position := func(id: String) -> int:
			for child in list.get_children():
				if child.has_meta("message_id") and str(child.get_meta("message_id")) == id: return child.get_index()
			return -1
		var today_at: int = headings[titles.find("Aujourd'hui")].get_index()
		var yesterday_at: int = headings[titles.find("Hier")].get_index()
		check(today_at < position.call("mail-990001") and position.call("mail-990001") < yesterday_at, "Mail du jour sous « AUJOURD'HUI »")
		check(yesterday_at < position.call("mail-990002"), "Mail de la veille sous « HIER »")
	var press_row := node("InboxClubMail_mail_990001")
	check(press_row != null and press_row.find_child("InboxRowUrgence", true, false) != null, "Icône d'urgence sur un mail qui attend une réponse")
	# Informations : dans « Tous », avec le reste (22/12/2026).
	await filtre("InboxFolder0")
	# Courriers identiques consécutifs : une ligne « ×2 », ouverte sur le plus récent ; l'autre n'a pas de ligne.
	var twin := node("InboxClubMail_mail_990004")
	check(twin != null and twin.find_child("InboxRowCount", true, false) != null and int(twin.get_meta("message_count", 1)) == 2, "Deux courriers identiques réunis en une ligne ×2")
	check(node("InboxClubMail_mail_990003") == null, "Le doublon plus ancien n'a pas sa propre ligne")
	check(not display_order().has("mail-990003"), "Espace ne vise pas le doublon réuni")
	# Météo : sa catégorie et son icône, jamais « URGENT ».
	var weather_message: Array = Reception._messages(app).filter(func(item: Dictionary) -> bool: return str(item.id) == "mail-990005")
	check(not weather_message.is_empty() and weather_message[0].category == "Météo" and Reception.Reading.status(weather_message[0], app.model).key == "info", "Bulletin météo : catégorie Météo, information seulement")
	var weather_row := node("InboxClubMail_mail_990005")
	check(weather_row == null or weather_row.find_child("InboxRowUrgence", true, false) == null, "Pas d'icône d'urgence sur la météo")
	await retour_decisions("mail-990001")
	press_row = node("InboxClubMail_mail_990001")
	check(press_row != null and press_row.find_child("InboxRowHour", true, false) != null, "Heure de réception affichée")
	# Gabarit presse : coupure de journal ; l'en-tête ne répète pas le nom du journal.
	var sender := node("InboxSenderName") as Label
	check(sender != null and sender.text == "Presse", "En-tête du mail de presse : « Presse », sans le nom du journal (" + (sender.text if sender != null else "?") + ")")
	check(node("InboxPressClipping") != null, "Mail de presse rendu en coupure de journal")
	var media := node("InboxPressMedia") as Label
	check(media != null and media.text == "Le quotidien régional", "Nom du média en tête de la coupure")
	check(node("InboxPressHeadline") != null and node("InboxPressLead") != null and node("InboxPressRubrique") != null, "Grand titre, chapeau et rubrique")
	var columns := node("InboxPressColumns")
	check(columns != null and columns.find_children("InboxPressColumn*", "Label", true, false).size() == 2, "Texte de presse sur deux colonnes")
	var photo := node("InboxPressPhoto") as TextureRect
	check(photo == null or photo.texture != null, "Pas de cadre photo vide")
	# Panneau Concerné affiché : joueur lié et échéance.
	check(node("InboxConcerne") == null, "Plus de panneau fixe « Concerné » à droite")
	var who := node("InboxConcernedName") as Button
	check(who != null and who.text == str(star.name) and who.has_meta("carte_joueur") and not who.find_children("CarteJoueurInfo_*", "Control", true, false).is_empty(), "Joueur lié : nom en lien, carte au survol du bouton (i)")
	check(node("InboxDeadline") != null, "Échéance écrite dans la lettre (mot « À FAIRE »)")
	check(star.get("marketValue") is int or star.get("marketValue") is float, "Valeur du joueur projetée par le moteur")
	if not rivals.is_empty(): check(node("InboxConcernedClub") != null, "Club lié : carte cliquable vers sa fiche")
	var reading_box := node("InboxReadingScroll")
	var reply_heading := node("InboxReplyHeading")
	if reading_box != null and reply_heading != null and node("InboxDetail") != null:
		check(reply_heading.get_global_rect().position.y - reading_box.get_global_rect().end.y <= .08 * node("InboxDetail").size.y, "Coupure de presse : réponses juste dessous")
	# Réponses : aucun effet annoncé (ni flèche ni sens), seul un montant ; avis de Gabi sur la réponse du moteur.
	var reply := node("InboxClubMailReply_dementir")
	var advised := node("InboxClubMailReply_laisser")
	var effects: Array = [] if reply == null else reply.find_children("InboxReplyEffect*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(reply != null and effects.is_empty() and arrows(reply).is_empty() and not reply.tooltip_text.contains("Supporters") and not reply.tooltip_text.contains("Moral"), "Réponse sans effet annoncé : " + str(effects))
	var money: Array = [] if advised == null else advised.find_children("InboxReplyEffect*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(money == ["Coût 1 000 €"] and arrows(advised).is_empty(), "Le montant reste, sans flèche : " + str(money))
	check(advised != null and advised.find_child("InboxReplyAdvice", true, false) != null and reply != null and reply.find_child("InboxReplyAdvice", true, false) == null, "Avis de Gabi sur la seule réponse qu'il donnerait")
	check(reply != null and node("InboxClubMailDelegate") != null, "Réponses et « Déléguer à Gabi » dans le panneau du courrier de presse")
	var press_line := node("InboxClubMail_mail_990001")
	check(press_line != null and press_line.find_children("InboxRowReply_*", "Button", true, false).is_empty(), "Aucun bouton de réponse sur la ligne du courrier de presse")
	check(node("InboxReplyBandTitle") != null and node("InboxSpaceHint") == null, "Bande « RÉPONSE REQUISE », sans rappel Espace (Espace = Continuer dans toute la coque)")
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		check(root.get_texture().get_image().save_png(capture_dir.path_join("reception-presse-1920x1080.png")) == OK, "Capture presse")
	# Courrier sans élément lié : panneau masqué et mail élargi.
	app.management_ui.reception.selected = "mail-990004"
	app._render()
	await settle(8)
	check(node("InboxConcernedName") == null, "Rangée « Concerné » masquée sans élément lié")
	# Mail court (« Soins de routine. ») : l'expéditeur est en en-tête, « Non lu suivant » reste en pied.
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(size)
		app._render()
		await settle(10)
		var context := node("InboxMailContext")
		check(context != null and context.is_visible_in_tree() and node("InboxMailContextNext") != null, "Pied du courrier : courrier non lu suivant · %dx%d" % [size.x, size.y])
		check(context == null or node("InboxDetail").get_global_rect().grow(1).encloses(context.get_global_rect()), "Pied dans le courrier · %dx%d" % [size.x, size.y])
		check(node("InboxMailContext_0") == null and node("InboxSenderName") != null and (node("InboxSenderName") as Label).text == "Le kiné du club", "Expéditeur en en-tête, plus de pied « Expéditeur / Reçu / État » · %dx%d" % [size.x, size.y])
		check(mail_void(node("InboxDetail")) <= .30, "Mail court sans vide > 30 %% · %dx%d (%d %%)" % [size.x, size.y, roundi(mail_void(node("InboxDetail")) * 100)])
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app._render()
	await settle(8)
	# Bulletin médical : tableau complet de l'infirmerie (blessé avec son type, incertain), joueur cité, réponses.
	app.management_ui.reception.selected = "mail-990002"
	app._render()
	await settle(8)
	check(node("InboxInfirmary") != null, "Tableau de l'infirmerie dans le mail médical")
	var forfeit := false
	var uncertain := false
	for row: Node in app.root_content.find_children("InboxInfirmaryRow_*", "", true, false):
		var status := row.find_child("InboxInfirmaryStatus", true, false) as Label
		var labels: String = " ".join(PackedStringArray(row.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)))
		if str(row.get_meta("player_id")) == str(hurt.id) and status != null and status.text == "Forfait" and status.get_theme_color("font_color") == C.Charte.PERTE and labels.contains("ischio"): forfeit = true
		if not doubtful.is_empty() and str(row.get_meta("player_id")) == str(doubtful.id) and status != null and status.text == "Incertain": uncertain = true
	check(forfeit, "Joueur blessé : type de blessure et forfait en rouge, d'après les blessures de la partie")
	if not doubtful.is_empty(): check(uncertain, "Joueur à condition basse : incertain dans le tableau")
	var cited := node("InboxConcernedName") as Button
	check(cited != null and cited.text == str(hurt.name), "Rangée « Concerné » du joueur blessé")
	check(node("InboxClubMailReply_progressif") != null and node("InboxClubMailReply_repos") != null, "Réponses du médecin proposées")
	# Bulletin médical : les cartes ne disent ni le sens ni la nature des effets, et sans avis du moteur aucun avis.
	for id: String in ["progressif", "repos", "presser"]:
		var card := node("InboxClubMailReply_" + id)
		check(card != null and card.find_children("InboxReplyEffect*", "Label", true, false).is_empty() and arrows(card).is_empty() and card.find_child("InboxReplyAdvice", true, false) == null, "Carte médicale sans effet annoncé ni avis inventé · " + id)
		if card != null:
			var said: String = " ".join(PackedStringArray(card.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))) + " " + (card as Control).tooltip_text
			check(not said.contains("Risque") and not said.contains("Retour retardé") and not said.contains("Retour avancé") and not said.contains("Satisfaction"), "Carte médicale : aucun effet nommé · " + said)
	# Jamais l'effet exact avant d'agir : ni chiffre signé, ni pourcentage, ni date sur les cartes de réponse (les montants en € restent).
	var signe := RegEx.create_from_string("[+−-]\\d|\\d\\s?%|\\d{1,2}/\\d{1,2}")
	var chiffres_cartes := ""
	for id: String in ["progressif", "repos", "presser"]:
		var carte := node("InboxClubMailReply_" + id)
		if carte == null: continue
		chiffres_cartes += " ".join(PackedStringArray(carte.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))) + " " + (carte as Control).tooltip_text + " "
	check(not chiffres_cartes.strip_edges().is_empty() and signe.search(chiffres_cartes) == null, "Cartes de réponse médicales : aucun effet chiffré avant d'agir : " + chiffres_cartes)
	check(node("InboxReadingScroll") == null or not str((node("InboxReadingScroll") as Control).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)).contains("nos adversaires"), "Bulletin : l'adversaire est nommé")
	await injury_name_fits()
	if not capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		check(root.get_texture().get_image().save_png(capture_dir.path_join("reception-medical-1920x1080.png")) == OK, "Capture médical")
		root.size = Vector2i(1280, 720)
		DisplayServer.window_set_size(root.size)
		app._render()
		await settle(10)
		app._render()
		await settle(8)
		check(root.get_texture().get_image().save_png(capture_dir.path_join("reception-medical-1280x720.png")) == OK, "Capture médical 1280")
		root.size = Vector2i(1920, 1080)
		DisplayServer.window_set_size(root.size)
		app._render()
		await settle(8)
	# Espace : prochain non lu dans l'ordre de la liste affichée.
	var marks: Dictionary = app.management_ui.reception.marks
	for item: Dictionary in Reception._messages(app): marks[item.id] = {"read":true}
	marks.erase("mail-990001")
	marks.erase("mail-990002")
	app._render()
	await settle()
	await expand_threads()
	var shown: Array = rows().map(func(row: Button) -> String: return str(row.get_meta("message_id")))
	check(shown == display_order(), "Liste = ordre d'affichage (jours compris)")
	var first_unread := ""
	for id: String in shown:
		if not marks.get(id, {}).get("read", false):
			first_unread = id
			break
	check(first_unread == "mail-990001" and str(Reception.next_unread(app).get("id", "")) == first_unread, "Espace : premier non lu de la liste (" + first_unread + ")")
	check(Reception.open_next_unread(app) and str(app.management_ui.reception.selected) == "mail-990001", "Espace ouvre le mail du jour")
	await settle()
	check(str(Reception.next_unread(app).get("id", "")) == "mail-990002", "Espace suivant : le mail de la veille")
	app.model = original
	app._reset_reception(str(mail.id))
