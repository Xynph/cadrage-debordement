extends SceneTree

# Sauvegarde principale abîmée, précédente intacte : l'accueil du vrai jeu propose de la reprendre, et le clic
# ramène la carrière. Le profil (carrière Monde, `donnees.json` coupé) est préparé par godot-sauvegarde-precedente.cjs.
var app: Control
var failures: Array[String] = []
var checks := 0
var error_messages: Array[String] = []

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("_run")

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func _wait(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	_check(not app.waiting, "La commande se termine")

## Carrière bloquée : la fenêtre propose la sauvegarde précédente, la confirmation dit les deux dates, le clic y ramène.
func _retour() -> void:
	var veille := str(app.model.meta.calendarToday)
	for essai in 3:
		app._command("advance_day", {"fromDate": veille})
		await _wait(90000)
		if app.model.get("meta", {}).get("annulation") is Dictionary: break
		await create_timer(5.0).timeout
	var precedente: Variant = app.model.get("meta", {}).get("annulation", {}).get("precedente")
	_check(precedente is Dictionary and str(app.model.meta.calendarToday) == veille, "Journée bloquée, sauvegarde précédente proposée (%s)" % str(error_messages))
	var bouton := app.find_child("RevenirSauvegardePrecedente", true, false) as Button
	_check(bouton != null, "Bouton « Revenir à la sauvegarde précédente »")
	if bouton == null or not precedente is Dictionary: return
	print("RETOUR ", (bouton.get_window() as AcceptDialog).dialog_text.replace("\n", " "))
	bouton.pressed.emit()
	for i in 5: await process_frame
	var confirmations := app.find_children("*", "ConfirmationDialog", true, false).filter(func(w: Window) -> bool: return w.visible)
	_check(confirmations.size() == 1 and str(app.model.meta.calendarToday) == veille, "Confirmation demandée avant de revenir")
	if confirmations.is_empty(): return
	var c := confirmations[0] as ConfirmationDialog
	print("CONFIRMATION ", c.dialog_text.replace("\n", " "))
	_check(c.dialog_text.contains(str(precedente.dit)) and c.dialog_text.contains(str(precedente.actuel)), "Dates de jeu dites")
	error_messages.clear()
	# Double clic : une seule reprise.
	c.get_ok_button().pressed.emit()
	if is_instance_valid(c): c.get_ok_button().pressed.emit()
	for i in 3: await process_frame
	await _wait(90000)
	_check(str(app.model.meta.calendarToday) == str(precedente.jour) and str(precedente.jour) < veille, "Partie reprise au %s (%s)" % [precedente.jour, app.model.meta.calendarToday])
	_check((app.bridge.career_slots.get("saved", []) as Array).size() == 1, "Partie quittée rangée dans « Mes carrières »")
	_check(app.route != "Accueil", "Le joueur arrive dans sa carrière (route %s)" % app.route)
	await _nom_avant_retour()

## « Mes carrières » : la partie quittée s'appelle « Avant retour · <club> », en entier à 1280 et 1920, même avec un nom très long.
func _nom_avant_retour() -> void:
	var rangees: Array = app.bridge.career_slots.get("saved", [])
	if rangees.is_empty(): return
	app.open_career_slots()
	await _wait(90000)
	for club: String in ["", "Union Sportive de Saint-Barthélemy-les-Deux-Rivières Rugby"]:
		if not club.is_empty():
			var liste: Dictionary = app.bridge.career_slots.duplicate(true)
			liste.saved[0]["club"] = club
			if liste.saved[0].get("apercu") is Dictionary and liste.saved[0].apercu.get("club") is Dictionary: liste.saved[0].apercu.club["name"] = club
			app.bridge.career_slots = liste
			app.bridge.career_slots_changed.emit(liste)
		for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			root.size = t
			app.size = Vector2(t)
			for i in 20: await process_frame
			var ligne := app.find_child("CareerSlotsOpen_*", true, false) as Button
			var nom := ligne.find_child("CareerSlotsName", true, false) as Label if ligne != null else null
			_check(nom != null, "Ligne de la partie quittée à %d" % t.x)
			if nom == null: continue
			print("NOM ", t.x, " ", nom.text)
			_check(nom.text.begins_with("AVANT RETOUR · ") and (club.is_empty() or nom.text.ends_with(club.to_upper())), "Nom de la partie quittée à %d : « %s »" % [t.x, nom.text])
			_check(nom.get_visible_line_count() >= nom.get_line_count() and nom.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "Nom entier à %d" % t.x)
			_check(ligne.get_global_rect().grow(1.0).encloses(nom.get_global_rect()), "Nom dans sa ligne à %d (%s, %s)" % [t.x, ligne.get_global_rect(), nom.get_global_rect()])
	var vue := app.get_node_or_null("CareerSlots")
	if vue != null: vue._fermer()
	for i in 5: await process_frame

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.bridge.command_failed.connect(func(message: String): error_messages.append(message))
	app.timer.stop()
	var deadline := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < deadline: await process_frame
	await _wait(30000)
	if OS.get_environment("CD_TEST_RETOUR") == "1":
		await _retour()
		await _fin()
		return
	var meta: Dictionary = app.model.get("meta", {})
	_check(app.model.get("club") == null and app.route == "Accueil", "Profil abîmé : accueil sans carrière (route %s)" % app.route)
	_check(meta.get("recoveryRequired", false), "Profil abîmé signalé")
	_check(meta.get("previousSave") is Dictionary, "Sauvegarde précédente annoncée par le moteur")
	var constat := app.root_content.find_child("EntryRecoveryReason", true, false) as Label
	var attendu_constat := OS.get_environment("CD_TEST_CONSTAT")
	_check(constat != null and constat.is_visible_in_tree() and constat.text == attendu_constat, "Constat de l'accueil : « %s », attendu « %s »" % [constat.text if constat != null else "", attendu_constat])
	await _captures()
	# Liens fermés pendant la récupération : chacun garde son nom (jamais deux « À récupérer » identiques).
	for lien: Array in [["EntryCareerSlots", "Mes carrières"], ["EntryImportCareer", "Importer une carrière"]]:
		var b := app.root_content.find_child(lien[0], true, false) as Button
		_check(b != null and b.disabled and b.text == lien[1], "%s fermé avec son nom : « %s »" % [lien[0], b.text if b != null else "absent"])
	var reprendre := app.root_content.find_child("EntryRestorePrevious", true, false) as Button
	var zero := app.root_content.find_child("EntryRecover", true, false) as Button
	_check(reprendre != null and reprendre.is_visible_in_tree() and not reprendre.disabled, "Lien de reprise visible et utilisable")
	_check(zero != null and zero.text == "Repartir de zéro", "Lien « Repartir de zéro » présent")
	if reprendre != null:
		print("LIEN ", reprendre.text)
		var motif := RegEx.create_from_string("^Reprendre la sauvegarde du \\d{2}/\\d{2} à \\d{1,2} h \\d{2}$")
		_check(motif.search(reprendre.text) != null, "Texte du lien : « %s »" % reprendre.text)
		reprendre.pressed.emit()
		for i in 3: await process_frame
		await _wait(60000)
		meta = app.model.get("meta", {})
		var club: Variant = app.model.get("club")
		_check(club is Dictionary, "La carrière est de retour après le clic")
		var attendu := OS.get_environment("CD_TEST_CLUB_ATTENDU")
		if club is Dictionary:
			print("CLUB ", club.get("name", ""))
			_check(attendu.is_empty() or str(club.get("name", "")) == attendu, "Club repris : « %s », attendu « %s »" % [club.get("name", ""), attendu])
		_check(not meta.get("recoveryRequired", true), "Plus de profil abîmé après la reprise")
		_check(not meta.get("previousSave") is Dictionary, "Plus de reprise proposée une fois la carrière revenue")
		# L'écran reconstruit remplace l'ancien à la fin de l'image.
		# L'ancien écran peut rester en mémoire le temps d'être libéré : ce qui compte est que le lien ne soit plus affiché.
		var reste: Button = null
		var fin_ecran := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < fin_ecran:
			await process_frame
			reste = app.root_content.find_child("EntryRestorePrevious", true, false) as Button
			if reste == null or reste.is_queued_for_deletion() or not reste.is_visible_in_tree(): break
		print("RESTE ", reste != null, " ", reste != null and reste.is_queued_for_deletion())
		_check(reste == null or reste.is_queued_for_deletion() or not reste.is_visible_in_tree(), "Lien de reprise plus affiché")
		print("ROUTE ", app.route)
		# Comme après une copie de sécurité reprise : le joueur arrive dans sa carrière, sans second clic.
		_check(app.route != "Accueil", "Le joueur arrive dans sa carrière (route %s)" % app.route)
	await _fin()

## Accueil avec la sauvegarde perdue, à 720p, 1080p et 1440p (seulement avec CD_SECOURS_CAPTURES, hors headless).
func _captures() -> void:
	var dossier := OS.get_environment("CD_SECOURS_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	var depart := root.size
	# Le jeu repasse en plein écran dès qu'on le réduit (_keep_filled_display) : suspendu le temps des captures.
	app.closing = true
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.mode = Window.MODE_WINDOWED
		root.size = t
		DisplayServer.window_set_size(t)
		app._render()
		for i in 10: await process_frame
		if is_instance_valid(app.coach): app.coach.close()
		for i in 30: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dossier.path_join("%s-%d.png" % [OS.get_environment("CD_SECOURS_NOM"), t.y]))
	root.size = depart
	app.closing = false

func _fin() -> void:
	_check(error_messages.is_empty(), "Aucune erreur du moteur : %s" % str(error_messages))
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	var close_deadline := Time.get_ticks_msec() + 5000
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < close_deadline: await process_frame
	_check(app.bridge.child_pid <= 0, "Moteur fermé")
	app.queue_free()
	for i in 3: await process_frame
	print(JSON.stringify({"passed": failures.is_empty(), "checks": checks, "failures": failures, "error_messages": error_messages}))
	quit(0 if failures.is_empty() else 1)
