extends SceneTree
## Transitions de l'Effectif (ui/immersive08/mouvement_effectif.gd) dans le vrai jeu, en 1920 × 1080 : durée comptée en
## images (pas fixe de 60/s), clic en plein mouvement, « Mouvement réduit ». Voir le .cjs pour les captures.
const Mouvement = preload("res://ui/immersive08/mouvement_effectif.gd")
const Douce = preload("res://ui/fenetre_douce.gd")
const EntreePage = preload("res://ui/entree_page.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_TRANSITIONS_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)

func settle(frames: int = 12) -> void:
	for i in frames: await process_frame

func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	var limite := Time.get_ticks_msec() + 90000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	await settle(3)

func page() -> Control: return app.find_child("CarnetSquad", true, false) as Control
func noeud(nom: String) -> Control: return page().find_child(nom, true, false) as Control
func onglet() -> int: return int(app.management_ui.roster.get("immersive_tab", 0))
func mouvements() -> Array: return [] if page() == null else page().get_children().filter(func(n: Node): return str(n.name).begins_with("Mouvement") and not n.is_queued_for_deletion())
func menu() -> PopupMenu: return (noeud("RosterMoreFilters") as MenuButton).get_popup()
func milieu(c: Control) -> Vector2: return c.get_global_transform_with_canvas() * (c.size / 2.0)

func souris(point: Vector2, appui: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	e.pressed = appui
	e.position = point
	e.global_position = point
	root.push_input(e)

func bouger(point: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = point
	e.global_position = point
	root.push_input(e)

## Clic complet dans la même image ; rend le temps de traitement en ms.
func clic(point: Vector2) -> float:
	var t := Time.get_ticks_usec()
	bouger(point)
	souris(point, true)
	souris(point, false)
	return (Time.get_ticks_usec() - t) / 1000.0

func arriver() -> void:
	app._navigate("Effectif")
	# Lancé avec --script, le jeu pose la page sans son entrée ordinaire : elle est rejouée ici, par le même code.
	app.set_meta(EntreePage.META_ROUTE, "Bureau")
	var corps: Control = app.body
	EntreePage.animer(app, corps.get_child(0) if corps.get_child_count() == 1 else corps, "Effectif", true)

func aller(i: int) -> void:
	if onglet() != i: clic(milieu(noeud("RosterTab%d" % i)))
	await settle(40)

func filmer(nom: String, action: Callable, nombre: int, avec: bool) -> void:
	Mouvement.forcer = avec
	Douce.forcer = avec
	await settle(30)
	var images: Array[Image] = []
	for i in nombre:
		if i == 4: action.call()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		images.append(image)
		await process_frame
	var dossier := captures.path_join("%s-%s" % [nom, "apres" if avec else "avant"])
	DirAccess.make_dir_recursive_absolute(dossier)
	for i in images.size(): images[i].save_png(dossier.path_join("%03d.png" % i))

func run() -> void:
	var taille := Vector2i(1920, 1080)
	root.size = taille
	root.content_scale_size = taille
	DisplayServer.window_set_size(taille)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_TRANSITIONS_DOSSIER").path_join("monde.json"))})
	app._navigate("Effectif")
	await settle(40)
	check(page() != null and noeud("RosterMoreFilters") != null and noeud("PanneauJaugeRemplie_morale") != null, "Effectif posé : onglets, jauges du groupe, menu")
	check(mouvements().is_empty(), "Suite lancée avec --script : aucun mouvement sans demande")
	if captures.is_empty(): await verifier()
	else: await films()
	print("TRANSITIONS %d controles, %d echec" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func films() -> void:
	var points := {}
	# Un passage d'avance : la bulle d'accueil de Gabi est passée, les deux films partent du même écran.
	await aller(2)
	for avec: bool in [false, true]:
		Mouvement.forcer = false
		await aller(0)
		app._navigate("Bureau")
		await filmer("jauge", arriver, 40, avec)
		points.menu = milieu(noeud("RosterMoreFilters"))
		var j := noeud("PanneauEffectif_groupe").get_global_rect()
		points.groupe = j.position
		points.groupe_taille = j.size
		await filmer("menu", func(): clic(points.menu), 26, avec)
		check(menu().visible, "Menu ouvert")
		menu().hide()
	var f := FileAccess.open(captures.path_join("points.json"), FileAccess.WRITE)
	var sortie := {}
	for k: String in points: sortie[k] = [points[k].x, points[k].y]
	f.store_string(JSON.stringify(sortie))
	f.close()

func verifier() -> void:
	Mouvement.forcer = true
	Douce.forcer = true

	# --- Onglet : net, sans mouvement (transition prévue plus tard).
	await aller(0)
	await settle(30)
	clic(milieu(noeud("RosterTab2")))
	check(onglet() == 2 and mouvements().is_empty(), "Onglet : changement net")
	await settle(30)

	# --- Durées, en images de 1/60 s.
	await aller(0)
	for i in 3:
		app._navigate("Bureau")
		await settle(20)
		arriver()
		var barre := noeud("PanneauJaugeRemplie_morale")
		var pleine: float = app.get_meta(Mouvement.META_VUE).jauges["PanneauJaugeRemplie_morale"]
		var depart := barre.size.x
		check(depart < pleine * .5, "Jauge : part de zéro")
		var images := 0
		var opaque := false
		for n in 240:
			if mouvements().is_empty(): break
			await process_frame
			if barre.size.x > depart + .01:
				if images == 0: opaque = (barre.get_parent() as Control).modulate.a >= .5
				images += 1
		var ms := images * 1000.0 / 60.0
		print("MESURE ", JSON.stringify({"mouvement": "jauge", "ms": ms, "images": images}))
		check(opaque and ms >= 150 and ms <= 250, "Jauge : panneau visible, 150 à 250 ms (%.0f)" % ms)
		check(is_equal_approx(barre.size.x, pleine), "Jauge : finit à sa valeur")
		await settle(40)
	for i in 3:
		await settle(30)
		clic(milieu(noeud("RosterMoreFilters")))
		var images := 0
		while Douce.etat(menu()) == &"entree" and images < 240:
			await process_frame
			images += 1
		var ms := images * 1000.0 / 60.0
		print("MESURE ", JSON.stringify({"mouvement": "menu", "ms": ms, "images": images}))
		check(menu().visible and ms >= 130 and ms <= 250, "Menu : fondu court (%.0f)" % ms)
		menu().hide()

	# --- Nouvelle valeur : de l'ancienne à la nouvelle ; même valeur : rien.
	app._render(false)
	check(mouvements().is_empty(), "Rafraîchissement sans changement : rien ne bouge")
	await settle()
	var avant := noeud("PanneauJaugeRemplie_morale").size.x
	var vue_jauges: Dictionary = app.get_meta(Mouvement.META_VUE).jauges
	vue_jauges["PanneauJaugeRemplie_morale"] = avant * .6
	app._render(false)
	check(mouvements().size() == 1 and is_equal_approx(noeud("PanneauJaugeRemplie_morale").size.x, avant * .6), "Valeur changée : la jauge part de l'ancienne valeur")
	await settle(30)
	check(is_equal_approx(noeud("PanneauJaugeRemplie_morale").size.x, avant), "Valeur changée : la jauge finit à la nouvelle")

	# --- Clic en plein remplissage.
	app._navigate("Bureau")
	await settle(20)
	arriver()
	await settle(5)
	check(not mouvements().is_empty(), "Le remplissage est en cours")
	souris(milieu(noeud("PanneauJauge_morale")), true)
	check(mouvements().is_empty(), "L'appui termine le mouvement tout de suite")
	souris(milieu(noeud("PanneauJauge_morale")), false)
	check(app.route == "Vestiaire", "Clic sur le contenu en plein mouvement : il agit (%s)" % app.route)
	await settle(30)
	arriver()
	await settle(5)
	check(not mouvements().is_empty(), "La jauge se remplit encore")
	clic(milieu(noeud("RosterTab2")))
	check(onglet() == 2, "Clic pendant le remplissage : l'onglet change dans l'image même")
	await settle(30)
	await aller(0)
	# Menu : place de « Disponibles » cherchée menu posé, puis cliquée pendant le fondu.
	var point := Vector2.ZERO
	for y in range(28, 90, 6):
		clic(milieu(noeud("RosterMoreFilters")))
		await settle(30)
		var p := Vector2(menu().position) + Vector2(menu().size.x / 2.0, y)
		clic(p)
		await settle()
		if str(app.management_ui.roster.available) == "Disponibles":
			point = p
			break
		menu().hide()
	check(point != Vector2.ZERO, "« Disponibles » trouvé dans le menu")
	app.management_ui.roster.available = "Tous"
	app._render(false)
	if point == Vector2.ZERO: return
	menu().hide()
	await settle(30)
	clic(milieu(noeud("RosterMoreFilters")))
	await settle(5)
	check(Douce.etat(menu()) == &"entree", "Le menu s'ouvre encore")
	clic(point)
	check(str(app.management_ui.roster.available) == "Disponibles", "Choix cliqué pendant l'ouverture : pris dans l'image même")
	await settle(5)
	check(not menu().visible and Douce.etat(menu()) == &"", "Menu refermé, sans reste")
	clic(milieu(noeud("RosterMoreFilters")))
	await settle(40)
	var opaque := true
	for n: Node in menu().find_children("*", "CanvasItem", true, false) + menu().get_children(true):
		if n is CanvasItem: opaque = opaque and is_equal_approx(n.modulate.a, 1.0)
	check(opaque, "Menu rouvert : opaque à la fin")
	menu().hide()

	# --- Mouvement réduit.
	app.user_preferences.data["reduced_motion"] = true
	await aller(0)
	app._navigate("Bureau")
	await settle()
	app._navigate("Effectif")
	check(mouvements().is_empty(), "Mouvement réduit : jauges pleines d'emblée")
	await settle()
	clic(milieu(noeud("RosterMoreFilters")))
	check(menu().visible and Douce.etat(menu()) == &"", "Mouvement réduit : menu net")
	menu().hide()
