extends SceneTree
## Courrier OBLIGATOIRE en attente (ui/action_obligatoire.gd) dans le vrai jeu : Continuer est remplacé, au même endroit et à la
## même taille, par le bouton ROUGE « ACTION À FAIRE » (enveloppe, pastille du nombre d'actions, « Espace » conservé) ; aucune
## avance n'est possible (clic, Espace, Ctrl+J, commandes d'avance) tant que l'action n'est pas faite ; Continuer revient dès
## que le courrier est traité. Accord de Léo via le directeur, 30/11/2026. Vitesse maximale, aucune attente en temps réel.
## CD_ACTION_CAPTURES=<dossier> : captures « après » de la barre avec le bouton rouge (Bureau, Réception, Effectif ; 1920 et 2560).
const Flow = preload("helpers/contextual_flow.gd")
const Action = preload("res://ui/action_obligatoire.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	return not app.waiting

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		check(false, "Commande acceptée · " + id)
		return false
	await wait_idle()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func bouton() -> Button:
	return app.find_child("ImmersiveContinue", true, false) as Button

func plaque() -> Control:
	return bouton().get_node_or_null("ContinuePlate") as Control

func touche(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await settle(2)

## Rendez-vous obligatoire en attente (file du moteur) : même forme que `clubLife.clubMeetings.queue`.
func attente(nombre: int) -> void:
	var file: Array = []
	for index in nombre: file.append({"id": "club-meeting:test:%d" % index, "kind": "board", "reason": "x", "completed": false})
	app.model.clubLife.clubMeetings.scene = null
	app.model.clubLife.clubMeetings.queue = file
	app._update_live_bar()
	await settle(3)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle()
	# 1. Rien en attente : Continuer doré, comme avant.
	var b := bouton()
	var taille_avant := b.size
	var position_avant := b.get_global_rect().position
	check(Action.en_attente(app.model).is_empty() and app.actions_obligatoires().is_empty(), "Aucun courrier obligatoire en attente au départ")
	check(app.primary_text() == "CONTINUER" and plaque().couleur == Color(Charte.OR) and b.get_node_or_null("ContinueMail") == null, "Départ : « CONTINUER » doré, sans enveloppe")
	# Conférence de presse obligatoire (30/11) : `clubLife.press.mandatoryMail` déclenche le bouton rouge, sans doublon avec le
	# rendez-vous d'arrivée, jamais en carrière de sélectionneur seul.
	var invitation := {"clubLife": {"press": {"mandatoryMail": {"id": "press-v1:1:9:102", "kind": "presse", "route": "Réception"}}}}
	var conference: Array = Action.en_attente(invitation)
	check(conference.size() == 1 and str(conference[0].type) == "conference" and str(conference[0].id) == "press-v1:1:9:102" and str(conference[0].ouvrir) == "conference" and Action.conference_en_attente(invitation), "Une invitation de conférence (mandatoryMail) déclenche le bouton rouge")
	var arrivee := {"clubLife": {"press": {"mandatoryMail": {"id": "press-v1:1:4:102"}}, "clubMeetings": {"scene": {"id": "club-meeting:1:4:102:2", "kind": "press"}}}}
	check(Action.en_attente(arrivee).size() == 1 and Action.conference_en_attente(arrivee), "La conférence d'arrivée n'est comptée qu'une fois")
	check(Action.en_attente({"clubLife": {"press": {"mandatoryMail": null}}}).is_empty() and not Action.conference_en_attente({"clubLife": {"press": {"mandatoryMail": null}}}), "Sans invitation, aucune conférence en attente")
	check(Action.en_attente({"international": {"role": "nation"}, "clubLife": invitation.clubLife}).is_empty(), "Jamais de conférence en carrière de sélectionneur seul")
	# 2. Un courrier obligatoire attend : bouton rouge, même place et même taille, « Espace » conservé, pas d'aplat doré.
	await attente(1)
	b = bouton()
	var etiquette := b.get_node_or_null("ContinueLabel") as Label
	var indice := b.get_node_or_null("ContinueHint") as Label
	check(app.primary_text() == "ACTION À FAIRE" and etiquette.text == "ACTION À FAIRE", "Le bouton dit « ACTION À FAIRE » (« %s »)" % etiquette.text)
	check(plaque().couleur == Color(Charte.PERTE) and plaque().couleur != Color(Charte.OR), "Aplat rouge « perte » de la charte, jamais le doré en même temps")
	check(b.size == taille_avant and b.get_global_rect().position == position_avant, "Même place et même taille que Continuer (%s / %s)" % [str(b.size), str(taille_avant)])
	check(indice != null and indice.text == "Espace", "La pastille « Espace » est conservée (« %s »)" % (indice.text if indice != null else "?"))
	check(b.get_node_or_null("ContinueMail") != null and b.get_node_or_null("ContinueAlert") != null and b.get_node_or_null("ContinueCount") == null, "Enveloppe et point d'exclamation, pas de pastille pour une seule action")
	check(not b.tooltip_text.contains("→") and b.tooltip_text == "Courrier", "Info-bulle : seulement « courrier » (« %s »)" % b.tooltip_text)
	check(etiquette.get_theme_font("font").get_string_size(etiquette.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etiquette.get_theme_font_size("font_size")).x <= etiquette.size.x + 1.0, "« ACTION À FAIRE » tient entier dans le bouton")
	check(not b.has_meta("pulsation"), "Aucune pulsation sous script de test (et jamais avec le mouvement réduit)")
	# Pied de page : « Espace Courrier » tant que le bouton est rouge ; les doublons de Continuer dans les écrans disparaissent.
	var pied := app.find_child("ImmersiveShortcuts", true, false) as Label
	check(pied == null or (pied.text.contains("Espace Courrier") and not pied.text.contains("Espace Continuer")), "Pied de page : « Espace Courrier » quand le bouton est rouge (« %s »)" % (pied.text if pied != null else "absent"))
	var doublons := 0
	for noeud: Node in app.find_children("*", "Button", true, false):
		var autre := noeud as Button
		if autre == null or autre == b: continue
		for connexion: Dictionary in autre.pressed.get_connections():
			if connexion.callable == Callable(app, "primary_action"):
				doublons += 1
				check(not autre.visible, "Doublon de Continuer masqué pendant l'action à faire : " + str(autre.name))
				break
	# 3. Aucune avance possible : clic, Espace, Ctrl+J, commandes d'avance, bouton « +1 j ».
	var identifiant: int = app.bridge._next_id
	var date_avant := str(app.model.meta.calendarToday)
	app.primary_action()
	await settle(3)
	check(app.bridge._next_id == identifiant and not app.waiting, "Clic : aucune commande d'avance envoyée")
	await touche(KEY_SPACE)
	check(app.bridge._next_id == identifiant and not app.waiting, "Espace : aucune avance")
	await touche(KEY_J, true)
	check(app.bridge._next_id == identifiant and not app.waiting, "Ctrl+J (jour suivant) : aucune avance")
	check(not app._command("advance_until_event", {"fromDate": date_avant}) and not app._command("advance_day", {"fromDate": date_avant}), "Les commandes d'avance sont refusées côté jeu")
	check(app.bridge._next_id == identifiant and not app.next_day_available(), "« Jour suivant » indisponible")
	check(str(app.model.meta.calendarToday) == date_avant, "La date n'a pas bougé (" + date_avant + ")")
	# 4. Plusieurs actions : pastille du nombre.
	await attente(2)
	b = bouton()
	var compte := b.get_node_or_null("ContinueCount") as Control
	var chiffre := compte.get_node_or_null("ContinueCountText") as Label if compte != null else null
	check(compte != null and chiffre != null and chiffre.text == "2", "Deux actions : pastille « 2 » (« %s »)" % (chiffre.text if chiffre != null else "absente"))
	check(Action.en_attente(app.model).size() == 2 and str(Action.en_attente(app.model)[0].id) == "club-meeting:test:0", "Le plus ancien d'abord")
	# 5. Captures « après » (optionnelles).
	var dossier := OS.get_environment("CD_ACTION_CAPTURES")
	if not dossier.is_empty(): await captures(dossier)
	# 6. Courrier traité : Continuer revient et avance.
	await attente(0)
	b = bouton()
	check(app.primary_text() == "CONTINUER" and plaque().couleur == Color(Charte.OR) and b.get_node_or_null("ContinueMail") == null and b.get_node_or_null("ContinueCount") == null, "Courrier traité : « CONTINUER » doré revenu, enveloppe retirée")
	var pied_normal := app.find_child("ImmersiveShortcuts", true, false) as Label
	check(pied_normal == null or pied_normal.text.contains("Espace Continuer"), "Pied de page : « Espace Continuer » revenu")
	identifiant = app.bridge._next_id
	app.primary_action()
	check(app.waiting or app.bridge._next_id > identifiant, "Continuer repart (commande d'avance envoyée)")
	await wait_idle()
	check(str(app.model.meta.calendarToday) > date_avant, "La date avance de nouveau (" + date_avant + " → " + str(app.model.meta.calendarToday) + ")")
	# 7. Un nouveau type d'action obligatoire se branche en une ligne : `TYPES` et sa branche de `_trouver`.
	check("conference" in Action.TYPES and "selection" in Action.TYPES and "rendez_vous" in Action.TYPES, "Types d'action obligatoire : rendez-vous, match de sélection, conférence (branchable)")
	finish()

func captures(dossier: String) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(6)
		for route: String in ["Bureau", "Réception", "Effectif"]:
			app._navigate(route)
			await settle(8)
			var image := root.get_texture().get_image()
			var fichier := "%s/action-obligatoire-%d-%s.png" % [dossier, taille.x, route.to_lower()]
			check(image != null and image.save_png(fichier) == OK, "Capture : " + fichier)
	root.size = Vector2i(1920, 1080)
	await settle(4)
	app._navigate("Bureau")
	await settle(4)

func finish() -> void:
	if failures.is_empty(): print("Action obligatoire Godot · %d contrôles réussis" % checks)
	else: printerr("Action obligatoire Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
