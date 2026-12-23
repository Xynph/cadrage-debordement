extends SceneTree
## Réception, direction A (choix de Léo du 05/12/2026), lot « liste de gauche », carrière Monde world-champ :
## 1) les courriers de sélection sont réunis en UNE ligne « Sélections · N » à drapeaux, rangée à la date du plus
##    récent d'entre eux ; un clic la déplie, un second la replie ;
## 2) chaque ligne porte une barre de la couleur de sa famille et l'expéditeur dans cette couleur.
## Imprime une ligne LISTEA {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Messages = preload("res://ui/immersive08/reception_messages.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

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

func reception() -> Variant: return app.Immersive.Reception

func selections() -> Array:
	return reception()._messages(app).filter(func(message: Dictionary): return message.has("international_event"))

func lignes() -> Array:
	return app.root_content.find_children("*", "Button", true, false).filter(func(node: Button): return node.has_meta("message_id") and node.is_visible_in_tree())

func run() -> void:
	root.size = Vector2i(2560, 1440)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	# Quelques jours : au moins deux courriers de sélection et d'autres courriers plus récents.
	for day in 10:
		if selections().size() >= 2 and day >= 3: break
		if app.model.get("meta", {}).get("calendarCadence", {}).get("matchReady", false):
			if not await Flow.play_to_result(app, self, check): break
		else:
			await command("advance_day", {"fromDate": app.model.meta.calendarToday})
		await Flow.settle_club_meetings(app, self, check)
	app._reset_reception()
	app._navigate("Réception", false)
	await settle()
	# Sélections et couleurs : vue « Tous ».
	reception()._state(app).activity_filter = "all"
	reception()._state(app).selected = ""
	app._render()
	await settle()
	await groupe_selections()
	await couleurs()
	reception()._state(app).activity_filter = "all"
	app._render()
	await settle()
	await repere_a_faire()
	await capture()
	await filtre_a_faire()
	finish()

## 1) Une ligne « Sélections · N » à drapeaux, à la date du plus récent.
func groupe_selections() -> void:
	var courriers := selections()
	check(courriers.size() >= 2, "Au moins deux courriers de sélection (%d)" % courriers.size())
	var groupe := app.root_content.find_child("InboxSelections", true, false) as Button
	check(groupe != null, "Une ligne « Sélections » dans la liste")
	if groupe == null: return
	check(app.root_content.find_children("InboxSelections*", "Button", true, false).filter(func(node: Node): return str(node.name) == "InboxSelections").size() == 1, "Une seule ligne « Sélections »")
	var texte := " ".join(groupe.find_children("*", "Label", true, false).map(func(label: Label): return label.text))
	check(("· %d" % courriers.size()) in texte, "Nombre de courriers sur la ligne (%s)" % texte)
	var drapeaux := groupe.find_children("SelectionsFlag*", "TextureRect", true, false)
	check(drapeaux.size() >= 1 and drapeaux.size() <= 4, "Drapeaux sur la ligne (%d)" % drapeaux.size())
	var ids := courriers.map(func(message: Dictionary): return str(message.id))
	check(not lignes().any(func(node: Button): return str(node.get_meta("message_id")) in ids), "Repliée : aucun courrier de sélection en ligne séparée")
	# Rangée à la date du plus récent : toutes les lignes au-dessus sont plus récentes que lui.
	var plus_recent: Dictionary = courriers[0]
	for message: Dictionary in courriers:
		if reception()._plus_recent(message, plus_recent): plus_recent = message
	var rows: Node = groupe.get_parent()
	var au_dessus := true
	for node: Node in rows.get_children():
		if node == groupe: break
		if node is Button and node.has_meta("message_id"):
			var id := str(node.get_meta("message_id"))
			for message: Dictionary in reception()._messages(app):
				if str(message.id) == id and not reception()._plus_recent(message, plus_recent): au_dessus = false
	check(au_dessus, "Ligne « Sélections » à la date de son courrier le plus récent")
	# Un clic déplie, un second replie.
	groupe.pressed.emit()
	await settle()
	var visibles := lignes().map(func(node: Button): return str(node.get_meta("message_id")))
	check(ids.all(func(id: String): return id in visibles), "Dépliée : chaque courrier de sélection visible")
	groupe = app.root_content.find_child("InboxSelections", true, false) as Button
	if groupe != null: groupe.pressed.emit()
	await settle()
	check(not lignes().any(func(node: Button): return str(node.get_meta("message_id")) in ids), "Repliée de nouveau")

## Repère « à faire » : un courrier de sélection qui attend une décision (jour de match de la sélection, seul cas
## « à faire » des sélections), injecté dans l'état affiché seulement : « ! À FAIRE 1 · JOUR DE MATCH » sur la ligne
## repliée, distinct de la pastille des non-lus ; le courrier ouvert n'est jamais caché sous la ligne repliée.
func repere_a_faire() -> void:
	var international: Dictionary = app.model.get("international", {})
	var nation := str(selections()[0].international_event.get("nation", "")) if not selections().is_empty() else ""
	international.mail.append({"id":"match-day/qa-liste", "kind":"international_match", "title":"Jour de match de ta sélection",
		"body":"La rencontre de ta sélection attend ta décision.", "date":app.model.meta.calendarToday, "action":"international", "nation":nation})
	international.currentManagedFixture = {"id":"qa-liste"}
	app._render()
	await settle()
	var groupe := app.root_content.find_child("InboxSelections", true, false) as Button
	check(groupe != null and int(groupe.get_meta("todo_count", -1)) == 1, "Ligne « Sélections » : 1 réponse attendue")
	var repere := groupe.find_child("InboxSelectionsTodo", true, false) if groupe != null else null
	var texte := " ".join(repere.find_children("*", "Label", true, false).map(func(label: Label): return label.text)) if repere != null else ""
	check("À FAIRE 1" in texte and "JOUR DE MATCH" in texte, "Repère « à faire » avec l'échéance (%s)" % texte)
	var pastille := groupe.find_child("InboxSelectionsUnread", true, false) if groupe != null else null
	check(pastille != null and repere != pastille, "Non-lus sur une pastille à part")
	# Repliée à la main puis courrier de sélection ouvert (Espace, réponse suivante) : la ligne s'ouvre d'elle-même.
	var etat: Dictionary = reception()._state(app)
	etat.expanded_threads[reception().CLE_SELECTIONS] = false
	etat.selected = "international:match-day/qa-liste"
	app._render()
	await settle()
	check("international:match-day/qa-liste" in lignes().map(func(node: Button): return str(node.get_meta("message_id"))), "Courrier ouvert visible même si la ligne était repliée")
	etat.selected = ""
	app._render()
	await settle()

## Repère « à faire » de la ligne, puis filtre « À faire » : chaque courrier à faire sur sa propre ligne, rien de réuni.
func filtre_a_faire() -> void:
	var Reading: Variant = load("res://ui/immersive08/reception_reading.gd")
	var groupe := app.root_content.find_child("InboxSelections", true, false) as Button
	var attendus: int = selections().filter(func(message: Dictionary): return Reading.status(message, app.model).key == "todo").size()
	check(groupe != null and int(groupe.get_meta("todo_count", -1)) == attendus, "Ligne « Sélections » : réponses attendues (%d)" % attendus)
	# Vue « À traiter ».
	reception()._state(app).activity_filter = "todo"
	app._render()
	await settle()
	check(app.root_content.find_child("InboxSelections", true, false) == null, "« À faire » : aucune ligne réunie")
	var visibles := lignes().map(func(node: Button): return str(node.get_meta("message_id")))
	var a_faire: Array = reception()._messages(app).filter(func(message: Dictionary): return Reading.status(message, app.model).key == "todo")
	check(a_faire.all(func(message: Dictionary): return str(message.id) in visibles), "« À faire » : chaque courrier à faire sur sa ligne (%d)" % a_faire.size())
	var tous := app.root_content.find_child("InboxFolder0", true, false) as Button
	if tous != null: tous.pressed.emit()
	await settle()

## 2) Service du courrier sur sa ligne (Léo, 22/12/2026, « beaucoup moins de catégories », variante B) : le mot du service,
## en gris de la charte (ivoire 2 ou 3), jamais dans la couleur de sa famille ; non lu : point clair à gauche de l'objet.
func couleurs() -> void:
	var charte = load("res://ui/charte.gd")
	var vues := 0
	var justes := 0
	var familles_colorees := 0
	for row: Button in lignes():
		var id := str(row.get_meta("message_id"))
		var message := {}
		for item: Dictionary in reception()._messages(app):
			if str(item.id) == id: message = item
		if message.is_empty(): continue
		vues += 1
		var teinte: Color = Messages.couleur(reception()._service(message))
		if not teinte.is_equal_approx(charte.IVOIRE_2) and not teinte.is_equal_approx(charte.IVOIRE_3): familles_colorees += 1
		var mot := row.find_child("InboxRowTagLabel", true, false) as Label
		var affichee: Color = mot.get_theme_color("font_color") if mot != null else Color.BLACK
		var gris_ok: bool = mot != null and (affichee.is_equal_approx(charte.IVOIRE_2) or affichee.is_equal_approx(charte.IVOIRE_3))
		var mot_ok: bool = mot != null and mot.text == reception()._service(message)
		var point := row.find_child("UnreadDot", true, false) as Control
		var objet := row.find_child("InboxRowSubject", true, false) as Control
		var point_ok: bool = point == null or (objet != null and point.get_global_rect().end.x <= objet.get_global_rect().position.x)
		if gris_ok and mot_ok and point_ok: justes += 1
		elif justes == vues - 1: printerr("service : ", id, " ", mot.text if mot != null else "absent", " attendu ", reception()._service(message), " couleur ", affichee, " point à gauche ", point_ok)
	check(vues >= 4, "Plusieurs lignes contrôlées (%d)" % vues)
	check(familles_colorees > 0, "Le contrôle porte sur des services dont la famille a une couleur (%d)" % familles_colorees)
	check(justes == vues, "Service : le mot, en gris, sans couleur de famille ; point non lu à gauche de l'objet (%d/%d)" % [justes, vues])

## Capture facultative (CD_RECEPTION_CAPTURE = dossier, avec CD_RECEPTION_GRAPHICS=1) : liste repliée puis dépliée.
func capture() -> void:
	var dossier := OS.get_environment("CD_RECEPTION_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	for nom: String in ["liste-selections-repliee", "liste-selections-depliee"]:
		await settle(10)
		var defilement := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
		var ligne := app.root_content.find_child("InboxSelections", true, false) as Control
		if defilement != null and ligne != null: defilement.scroll_vertical = maxi(0, int(ligne.position.y) - 40)
		await settle(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))
		var groupe := app.root_content.find_child("InboxSelections", true, false) as Button
		if groupe != null: groupe.pressed.emit()

func finish() -> void:
	print("LISTEA ", JSON.stringify({"checks": checks, "failures": failures}))
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
