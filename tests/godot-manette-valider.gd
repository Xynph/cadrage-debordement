extends SceneTree
# Manette dans le vrai jeu (carrière Monde) : événements joypad réels. A = Entrée sur le bouton sélectionné, B = Échap,
# un appui = une seule touche rejouée, et rien quand l'écran d'attente du moteur prend les touches.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var entrees := 0
var echaps := 0

class Sonde extends Node:
	var haut: Object
	func _input(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or not k.pressed or k.echo: return
		if k.keycode == KEY_ENTER: haut.entrees += 1
		elif k.keycode == KEY_ESCAPE: haut.echaps += 1

func _initialize() -> void:
	call_deferred("run")
	create_timer(215.0).timeout.connect(func():
		printerr("FAIL: délai de 215 s dépassé")
		quit(1))

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 5) -> void:
	for frame in frames: await process_frame

func manette(index: int) -> void:
	for appui in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = index
		e.pressed = appui
		Input.parse_input_event(e)
		await process_frame
	await settle(3)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	until = Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var sonde := Sonde.new()
	sonde.haut = self
	root.add_child(sonde)
	app._navigate("Bureau")
	await settle()
	# A sur un bouton sélectionné = Entrée : le menu de gauche (2e entrée) ouvre son écran.
	var entrees_nav: Array = app.root_content.find_children("Nav_*", "Button", true, false)
	check(entrees_nav.size() >= 2, "menu de gauche présent")
	var cible: Button = entrees_nav[1]
	var nom_cible: String = cible.name
	var avant: String = app.route
	cible.grab_focus()
	await settle(2)
	# Référence : Entrée au clavier sur le même bouton sélectionné.
	var ke := InputEventKey.new()
	ke.keycode = KEY_ENTER
	ke.physical_keycode = KEY_ENTER
	for appui in [true, false]:
		ke.pressed = appui
		Input.parse_input_event(ke.duplicate())
		await process_frame
	await settle(10)
	var route_clavier: String = app.route
	print("MANETTE route avant=", avant, " apres Entrée=", route_clavier, " cible=", nom_cible)
	app._navigate("Bureau")
	await settle(5)
	cible = app.root_content.find_child(nom_cible, true, false) as Button
	cible.grab_focus()
	await settle(2)
	var e0 := entrees
	await manette(JOY_BUTTON_A)
	await settle(10)
	print("MANETTE apres A : route=", app.route, " focus=", app.get_viewport().gui_get_focus_owner(), " cible_valide=", is_instance_valid(cible))
	check(entrees - e0 == 1, "A = une seule touche Entrée (%d)" % (entrees - e0))
	check(app.route != avant, "A valide le bouton sélectionné (route %s)" % app.route)
	# B = Échap, une fois.
	var b0 := echaps
	await manette(JOY_BUTTON_B)
	check(echaps - b0 == 1, "B = une seule touche Échap (%d)" % (echaps - b0))
	# Attente du moteur : la touche est prise par le voile, aucune touche rejouée.
	app.waiting = true
	if is_instance_valid(app.command_wait_overlay) and app.command_wait_overlay.has_method("blocks_input") and app.command_wait_overlay.blocks_input():
		var e1 := entrees
		await manette(JOY_BUTTON_A)
		check(entrees == e1, "A ignoré pendant l'attente du moteur")
	app.waiting = false
	print("MANETTE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
