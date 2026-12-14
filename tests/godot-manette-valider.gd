extends SceneTree
# Manette dans le vrai jeu (carrière Monde) : événements joypad réels. A = Entrée sur le bouton sélectionné, B = Échap,
# un appui = une seule touche rejouée, et rien quand l'écran d'attente du moteur prend les touches.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var entrees := 0
var echaps := 0
var relaches := 0

class Sonde extends Node:
	var haut: Object
	func vu(event: InputEvent) -> void:
		var k := event as InputEventKey
		if k == null or k.echo: return
		if not k.pressed:
			if k.keycode == KEY_ENTER: haut.relaches += 1
			return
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

func manette_seul(index: int, appui: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = appui
	Input.parse_input_event(e)
	await settle(3)

func fenetres_ouvertes() -> int:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible).size()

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
	# Compte à l'entrée de la fenêtre racine, qui voit aussi les touches destinées aux dialogues intégrés.
	var sonde := Sonde.new()
	sonde.haut = self
	root.window_input.connect(sonde.vu)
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
	# Menu de la carrière : B (Échap) l'ouvre au Bureau, B le referme.
	app._navigate("Bureau")
	await settle(5)
	var f0 := fenetres_ouvertes()
	# Comme au clavier, un premier Échap peut être pris par un autre élément du Bureau : au plus trois B pour l'ouvrir.
	for _essai in 3:
		await manette(JOY_BUTTON_B)
		await settle(10)
		if fenetres_ouvertes() > f0: break
	check(fenetres_ouvertes() > f0, "B ouvre le menu de la carrière au Bureau")
	await manette(JOY_BUTTON_B)
	await settle(10)
	check(fenetres_ouvertes() == f0, "B referme le menu de la carrière (%d fenêtre(s))" % fenetres_ouvertes())
	# Fenêtre de confirmation : A valide, B ferme sans valider.
	var valide := [0]
	app.confirm("Essai", "Texte", func() -> void: valide[0] += 1)
	await settle(5)
	check(fenetres_ouvertes() > f0, "confirmation ouverte")
	var e2 := entrees
	await manette(JOY_BUTTON_A)
	check(entrees - e2 == 1, "A = une seule Entrée avec un dialogue ouvert (%d)" % (entrees - e2))
	check(valide[0] == 1 and fenetres_ouvertes() == f0, "A valide la fenêtre de confirmation (%d, %d fenêtre(s))" % [valide[0], fenetres_ouvertes()])
	app.confirm("Essai", "Texte", func() -> void: valide[0] += 1)
	await settle(5)
	await manette(JOY_BUTTON_B)
	check(valide[0] == 1 and fenetres_ouvertes() == f0, "B ferme la confirmation sans valider (%d, %d fenêtre(s))" % [valide[0], fenetres_ouvertes()])
	# Liste déroulante : A l'ouvre, croix bas + A choisit, B la referme sans choisir.
	var liste := OptionButton.new()
	for nom in ["a", "b", "c"]: liste.add_item(nom)
	app.add_child(liste)
	liste.position = Vector2(40, 40)
	liste.grab_focus()
	await settle(3)
	var choix := [0]
	liste.item_selected.connect(func(_i: int) -> void: choix[0] += 1)
	await manette(JOY_BUTTON_A)
	check(liste.get_popup().visible, "A ouvre la liste déroulante")
	await manette(JOY_BUTTON_DPAD_DOWN)
	await manette(JOY_BUTTON_A)
	check(choix[0] == 1 and not liste.get_popup().visible, "croix bas + A choisit dans la liste (%d)" % choix[0])
	await manette(JOY_BUTTON_A)
	await manette(JOY_BUTTON_B)
	check(not liste.get_popup().visible and choix[0] == 1, "B referme la liste sans choisir")
	liste.queue_free()
	await settle(2)
	# Liste déroulante dans un dialogue : A l'ouvre, croix bas + A choisit, une seule fois.
	var dialogue := AcceptDialog.new()
	var liste2 := OptionButton.new()
	for nom in ["a", "b", "c"]: liste2.add_item(nom)
	dialogue.add_child(liste2)
	app.add_child(dialogue)
	dialogue.popup_centered(Vector2i(400, 200))
	await settle(5)
	liste2.grab_focus()
	await settle(3)
	var choix2 := [0]
	liste2.item_selected.connect(func(_i: int) -> void: choix2[0] += 1)
	var e3 := entrees
	await manette(JOY_BUTTON_A)
	check(liste2.get_popup().visible and entrees - e3 == 1, "A ouvre la liste d'un dialogue, une seule Entrée (%d)" % (entrees - e3))
	await manette(JOY_BUTTON_DPAD_DOWN)
	await manette(JOY_BUTTON_A)
	check(choix2[0] == 1 and not liste2.get_popup().visible, "croix bas + A choisit dans la liste d'un dialogue (%d)" % choix2[0])
	dialogue.queue_free()
	await settle(3)
	# Une attente commence pendant que A est tenu : le relâchement atteint quand même les contrôles.
	var r0 := relaches
	await manette_seul(JOY_BUTTON_A, true)
	if is_instance_valid(app.command_wait_overlay): app.command_wait_overlay.visible = true
	await manette_seul(JOY_BUTTON_A, false)
	check(relaches - r0 == 1, "relâchement d'Entrée livré malgré l'attente (%d)" % (relaches - r0))
	if is_instance_valid(app.command_wait_overlay): app.command_wait_overlay.visible = false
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
