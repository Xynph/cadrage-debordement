extends SceneTree
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Regle = preload("res://main_navigation.gd")
var app: Control
var dir := OS.get_environment("OUT")
func _initialize() -> void: call_deferred("run")
func settle(n := 8) -> void:
	await create_timer(.3).timeout
	for i in n: await process_frame
	await RenderingServer.frame_post_draw
func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 200000
	var calm := 0
	while calm < 12 and Time.get_ticks_msec() < until:
		calm = 0 if app.waiting or not app.queued_action.is_empty() else calm + 1
		await process_frame
	app.timer.stop()
	await settle()
func shot(n: String) -> void:
	await settle(10)
	root.get_texture().get_image().save_png(dir.path_join("%s-%d.png" % [n, root.size.x]))
	print("SHOT ", n, " ", root.size)
func taille(v: Vector2i) -> void:
	root.size = v
	DisplayServer.window_set_size(v)
	await settle()
func planches(n: String, refaire: Callable) -> void:
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await taille(v)
		await refaire.call()
		await shot(n)
func overflow(n: String) -> void:
	var s := app.root_content.find_child("CreationCareerOptionsScroll", true, false) as ScrollContainer
	if s != null: print("SCROLL ", n, " ", root.size, " contenu=", (s.get_child(0) as Control).get_combined_minimum_size().y, " vue=", s.size.y)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await taille(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	while app.model.is_empty(): await process_frame
	app.timer.stop()
	Entry.begin_creation(app)
	await wait_engine()
	var e: Dictionary = Identite.etat(app)
	e.merge({"genre": "f", "prenom": "Camille", "nom": "Verdier", "visage": "manager-f07", "passe": "international", "poste": 1, "caractere": "franc", "club": 0}, true)
	e.visage = Identite.Visage.visages("f", Identite.Visage.tranche(Identite.age(e)))[0]
	app.management_ui[Entry.CREATION_STEP] = "carriere"
	app.management_ui[Entry.CREATION_SELECTION] = 0
	app._render()
	await wait_engine()
	var redraw := func() -> void:
		app._render()
		await wait_engine()
		overflow("etape2")
	await planches("etape2-decouvre", redraw)
	app.management_ui["creation_start"] = "veille"
	await planches("etape2-veille", redraw)
	app.management_ui["creation_start"] = "premiers-clubs"
	app._render()
	await wait_engine()
	var club: Dictionary = {}
	for c: Dictionary in app.pack_manager.creation_catalogue():
		if int(c.id) == 0: club = c
	Entry._create(app, club, "world-champ")
	await create_timer(2.5).timeout
	await shot("attente")
	var v := root.size
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		if app.waiting:
			await taille(t)
			app._render(false)
			await shot("attente")
	await wait_engine()
	await taille(Vector2i(1920, 1080))
	print("identite=", app.model.meta.get("identiteManager", {}).get("passe", "ABSENTE"))
	var scene := app.get_node_or_null("GabiVestiaire")
	print("vestiaire=", scene != null, " attente_restante=", app.get_node_or_null("CreationAttente") != null)
	if scene != null:
		print((scene.find_child("GabiVestiaireTexte", true, false) as Label).text)
		await planches("vestiaire", func() -> void: await settle())
		scene.queue_free()
		await taille(Vector2i(1920, 1080))
	Regle.open_press_conference(app)
	await wait_engine()
	var q := app.find_child("PressQuestion", true, false) as Label
	print("question=", q.text if q != null else "absente")
	if q != null:
		await planches("conference", func() -> void:
			await wait_engine()
			var l := app.find_child("PressQuestion", true, false) as Label
			print("lignes=", l.get_line_count(), " visibles=", l.get_visible_line_count(), " taille=", l.size))
	app.bridge.stop()
	quit(0)
