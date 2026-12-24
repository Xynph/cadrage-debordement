extends SceneTree
# Navigation au clavier et à la souris : Ctrl+Tab / Ctrl+Maj+Tab = onglet voisin, boutons latéraux = historique.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")
	# Garde-fou : une erreur de script dans run() laisserait la scène tourner sans fin (le test n'avait alors que le
	# délai de 240 s du processus) ; on échoue vite, avec un message.
	create_timer(150.0).timeout.connect(func():
		printerr("FAIL: délai de 150 s dépassé (suite interrompue)")
		quit(1))

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 5) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func key(code: int, ctrl := false, shift := false, alt := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.alt_pressed = alt
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await settle()

func finish() -> void:
	print("RACCOURCIS-ONGLETS: %d vérifications, %d échecs" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func clic_souris(bouton: int) -> void:
	for bas in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = bouton
		e.pressed = bas
		e.position = Vector2(300, 300)
		e.global_position = e.position
		Input.parse_input_event(e)
		await process_frame
	await settle()

## Rangée de trois onglets (même fabrique que les écrans) ; rend l'index actif via la méta « onglet_actif ».
func poser_onglets() -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.name = "RangeeEssai"
	app.root_content.add_child(rangee)
	var boutons: Array[Button] = []
	for k in 3:
		var b := preload("res://ui/immersive08/shell_entete.gd").onglet("T%d" % k, k == 0, func(): pass)
		b.name = "EssaiOnglet_%d" % k
		rangee.add_child(b)
		boutons.append(b)
	for k in 3:
		boutons[k].pressed.connect(func():
			for j in 3: boutons[j].set_meta("onglet_actif", j == k))
	return rangee

func actif_index(rangee: Node) -> int:
	for k in rangee.get_child_count():
		if rangee.get_child(k).get_meta("onglet_actif"): return k
	return -1

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	if is_instance_valid(app.coach) and app.coach.profile != null:
		preload("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	app._navigate("Bureau")
	await settle()
	check(app.get_node_or_null("RaccourcisClavier") != null, "Gestionnaire de raccourcis installé")
	check(RaccourcisClavier_table_ok(), "Ctrl Tab dans la table (aide F1)")

	# Onglets : Ctrl+Tab avance, Ctrl+Maj+Tab recule, tour complet.
	var rangee := poser_onglets()
	await settle()
	check(actif_index(rangee) == 0, "Départ : premier onglet")
	await key(KEY_TAB, true)
	check(actif_index(rangee) == 1, "Ctrl+Tab : onglet suivant (" + str(actif_index(rangee)) + ")")
	await key(KEY_TAB, true)
	await key(KEY_TAB, true)
	check(actif_index(rangee) == 0, "Ctrl+Tab : retour au premier après le dernier (" + str(actif_index(rangee)) + ")")
	await key(KEY_TAB, true, true)
	check(actif_index(rangee) == 2, "Ctrl+Maj+Tab : onglet précédent (" + str(actif_index(rangee)) + ")")
	await key(KEY_PAGEUP, true)
	check(actif_index(rangee) == 1, "Ctrl+PgUp : onglet précédent (" + str(actif_index(rangee)) + ")")
	await key(KEY_PAGEDOWN, true)
	check(actif_index(rangee) == 2, "Ctrl+PgDn : onglet suivant (" + str(actif_index(rangee)) + ")")
	await key(KEY_TAB)
	check(actif_index(rangee) == 2, "Tab seul : l'onglet ne change pas")

	# Champ de saisie : muet.
	var champ := LineEdit.new()
	app.add_child(champ)
	champ.grab_focus()
	await settle(2)
	await key(KEY_TAB, true)
	check(actif_index(rangee) == 2, "Champ de saisie : Ctrl+Tab ne change pas d'onglet")
	champ.queue_free()
	app.get_viewport().gui_release_focus()
	await settle(2)

	# Dialogue ouvert : muet.
	app.notice("Essai", "Fenêtre ouverte")
	await settle()
	await key(KEY_TAB, true)
	check(actif_index(rangee) == 2, "Dialogue ouvert : Ctrl+Tab muet")
	await key(KEY_ESCAPE)
	await settle()
	rangee.queue_free()
	await settle()

	# Écrans réels qui gèrent déjà Ctrl+Tab (Effectif, Finances) : un seul onglet par frappe, pas de double saut.
	app._navigate("Effectif")
	await settle()
	var lecture: Dictionary = app.management_ui.roster
	var avant := int(lecture.get("immersive_tab", 0))
	await key(KEY_TAB, true)
	var apres := int(app.management_ui.roster.get("immersive_tab", 0))
	var pas := posmod(apres - avant, 5)
	check(pas == 1, "Effectif : Ctrl+Tab saute un seul onglet (%d → %d)" % [avant, apres])
	app._navigate("Finances")
	await settle()
	var cles := ["summary", "cash", "wages", "transfers", "budget", "clubs"]
	var f0 := cles.find(str(app.management_ui.get("immersive08_finance_tab", "summary")))
	await key(KEY_TAB, true)
	await settle(3)
	var f1 := cles.find(str(app.management_ui.get("immersive08_finance_tab", "summary")))
	check(f1 == posmod(f0 + 1, cles.size()) or (f0 + 1 < cles.size() and f1 == f0 + 1), "Finances : Ctrl+Tab saute un seul onglet (%d → %d)" % [f0, f1])
	await key(KEY_TAB, true, true)
	await settle(3)
	var f2 := cles.find(str(app.management_ui.get("immersive08_finance_tab", "summary")))
	check(f2 == f0, "Finances : Ctrl+Maj+Tab revient d'un onglet (%d → %d)" % [f1, f2])

	# Boutons latéraux : historique Alt+←/→.
	app._navigate("Bureau")
	await settle()
	app._navigate("Effectif")
	await settle()
	app._navigate("Réception")
	await settle()
	await clic_souris(MOUSE_BUTTON_XBUTTON1)
	check(app.route == "Effectif", "Bouton latéral précédent : Effectif (" + app.route + ")")
	await clic_souris(MOUSE_BUTTON_XBUTTON1)
	check(app.route == "Bureau", "Bouton latéral précédent : Bureau (" + app.route + ")")
	await clic_souris(MOUSE_BUTTON_XBUTTON2)
	check(app.route == "Effectif", "Bouton latéral suivant : Effectif (" + app.route + ")")
	app.notice("Essai", "Fenêtre ouverte")
	await settle()
	await clic_souris(MOUSE_BUTTON_XBUTTON2)
	check(app.route == "Effectif", "Dialogue ouvert : bouton latéral muet (" + app.route + ")")
	await key(KEY_ESCAPE)
	finish()

func RaccourcisClavier_table_ok() -> bool:
	return Array(load("res://ui/raccourcis_clavier.gd").lignes_aide()).any(func(l: String): return l.begins_with("Ctrl Tab"))
