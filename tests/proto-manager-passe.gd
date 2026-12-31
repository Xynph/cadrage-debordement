extends SceneTree
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Visage = preload("res://ui/visage_manager.gd")
var app: Control
var rates := 0

func _initialize() -> void: call_deferred("run")

func pause(n: int) -> void:
	for i in n: await process_frame

func controle(nom: String) -> void:
	var fen := root.get_visible_rect().grow(1)
	for c: Control in app.root_content.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button): continue
		var r := c.get_global_rect()
		if not fen.encloses(r): rates += 1; print("HORS ", nom, " ", c.name, " ", r, " ", c.get("text"))
		var pan: Node = c.get_parent()
		while pan != null and not (pan is PanelContainer and str(pan.name).begins_with("Creation")): pan = pan.get_parent()
		if pan != null and not (pan as Control).get_global_rect().grow(1).encloses(r): rates += 1; print("DEBORDE ", nom, " ", r, " ", c.get("text"))
		if c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_combined_minimum_size().x > c.size.x + 1: rates += 1; print("COUPE ", nom, " ", c.get("text"))
	for id in ["CreationSheetFields", "CreationProtoEffets", "CreationProtoFiche", "CreationProtoSuite"]:
		var n := app.root_content.find_child(id, true, false) as Control
		if n != null: print("PANNEAU ", nom, " ", id, " ", n.get_global_rect(), " min ", n.get_combined_minimum_size())

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	Entry.begin_creation(app, true)
	await pause(30)
	while app.waiting: await process_frame
	var e: Dictionary = Identite.etat(app)
	e.prenom = "Bastien"
	e.nom = "Orvalle"
	e.visage = Visage.visages("h", Visage.tranche(Identite.age(e)))[2]
	e.passe = "pro"; e.poste = 5; e.maillot = 9; e.rugby = "large"; e.caractere = "franc"
	var clubs: Array = Identite.clubs_directs(Identite._clubs(app), e)
	e.club = int(clubs[1].id)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		DisplayServer.window_set_size(taille)
		await create_timer(.4).timeout
		for p: String in ["parcours", "personnage"]:
			Identite.aller(app, p)
			await pause(30)
			await RenderingServer.frame_post_draw
			var nom := "%s-%d" % ["choix" if p == "parcours" else "fiche", taille.y]
			controle(nom)
			root.get_texture().get_image().save_jpg(OS.get_environment("CD_SORTIE").path_join(nom + ".jpg"), .92)
	print("RATES ", rates)
	quit(0)
