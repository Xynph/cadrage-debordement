extends SceneTree
## Effectif : la rangée de filtres (recherche, puces, menu Poste, « Filtres & tri ») ne se chevauche pas.
var app: Control
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	# Sous rendu logiciel, une requête du moteur tient la navigation en attente : on attend le moteur libre (30 s au plus).
	if is_instance_valid(app):
		var libre := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < libre: await process_frame
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	await poser(10)

func rangee() -> Array:
	var noms: Array = ["RosterSearch", "RosterPosition", "RosterMoreFilters"]
	for chip: Node in app.root_content.find_children("RosterChip_*", "Control", true, false): noms.append(chip.name)
	var sortie: Array = []
	for nom: String in noms:
		var c := app.root_content.find_child(nom, true, false) as Control
		if c != null and c.is_visible_in_tree(): sortie.append([nom, c.get_global_rect()])
	return sortie

func executer() -> void:
	root.size = Vector2i(1366, 768)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	for valeur: Vector2i in [Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = valeur
		await create_timer(.3).timeout
		app._navigate("Effectif"); await poser(10); await attendre_moteur()
		app._render(false); await attendre_moteur()
		var cas := "%dx%d" % [valeur.x, valeur.y]
		var elements := rangee()
		verifier(elements.size() >= 9, "%s : recherche, six puces, Poste et Filtres présents (%d)" % [cas, elements.size()])
		for i in elements.size():
			var a: Rect2 = elements[i][1]
			verifier(a.end.x <= float(valeur.x) + 1.0 and a.position.x >= -1.0, "%s : %s dans la fenêtre %s" % [cas, elements[i][0], a])
			for j in range(i + 1, elements.size()):
				var b: Rect2 = elements[j][1]
				verifier(not a.grow(-1.0).intersects(b.grow(-1.0)), "%s : %s chevauche %s (%s / %s)" % [cas, elements[i][0], elements[j][0], a, b])
	print("EFFECTIF1366 ", JSON.stringify({"checks": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
