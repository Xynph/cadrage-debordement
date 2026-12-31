extends SceneTree
## Composition (profil préparé par tests/godot-avis-staff.cjs) : bandeau « Avis du staff » avec au moins une
## ligne, repère « ! » sur le poste contesté. Capture 1920×1080 en affichage graphique.
var app: Control
var sortie := OS.get_environment("CD_AVIS_OUTPUT")
var poste := int(OS.get_environment("CD_AVIS_POSTE"))
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	app._navigate("Composition"); await poser(20)
	var onglet := app.find_child("TacticsVue_face", true, false) as Button
	verifier(onglet != null, "onglet Face-à-face")
	if onglet != null: onglet.pressed.emit(); await poser(20) # l'avis du staff y est (maquette A, 07/12/2026)
	var bandeau := app.find_child("TacticsStaffAdvice", true, false)
	verifier(bandeau != null, "bandeau de l'avis du staff")
	var lignes: Array = []
	if bandeau != null:
		for i in 4:
			# Bulle de Gabi (Composition du 19/11) : chaque conseil est un bloc dont les noms ouvrent la fiche.
			var l := bandeau.find_child("TacticsStaffAdvice%d" % i, true, false) as Control
			if l == null: break
			verifier(l.tooltip_text.begins_with("Ton "), "texte complet au tutoiement : « %s »" % l.tooltip_text)
			verifier(not l.find_children("*Nom*", "Button", true, false).is_empty(), "noms du conseil cliquables")
			lignes.append(str(l.get_meta("court", "")))
	verifier(not lignes.is_empty(), "au moins un conseil affiché")
	verifier(app.find_child("TacticsStaffAdviceMark%02d" % (poste + 1), true, false) != null, "repère sur le poste contesté")
	await poser(14)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join("composition-avis-staff.png")) == OK, "capture")
	var raisons := await raisons_de_la_feuille()
	print("AVIS ", JSON.stringify({"controles": controles, "failures": echecs, "lignes": lignes, "raisons": raisons}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

## Feuille : chaque raison écrite est l'une de celles du moteur pour la place, jamais sur la place que le manager a
## changée contre l'avis du staff. Captures 1920×1080, 2560×1440 et 1280×720.
func raisons_de_la_feuille() -> Dictionary:
	var vues := {}
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		app._render(); await poser(10)
		var onglet := app.find_child("TacticsVue_feuille", true, false) as Button
		if onglet != null: onglet.pressed.emit(); await poser(20)
		var places: Array = app.model.get("selection", {}).get("slots", [])
		var mots: Array = []
		for place: Dictionary in places:
			var n := int(place.slot) + 1
			var tag := app.find_child("TacticsStaffReason%02d" % n, true, false) as Control
			if tag == null: continue
			var mot := (tag.get_child(0) as Label).text
			mots.append("%d %s" % [n, mot])
			var admis: Array = (place.get("raisons", {}) as Dictionary).values()
			for dits: Array in (place.get("raisonsMots", {}) as Dictionary).values(): admis.append_array(dits.slice(0, 2))
			verifier(mot in admis, "raison du moteur au n° %d : %s" % [n, mot])
			verifier(n != poste + 1, "aucune raison sur le choix du manager")
		verifier(not mots.is_empty(), "au moins une raison écrite à %d de large" % taille.x)
		vues[str(taille.x)] = mots
		await poser(14)
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			verifier(root.get_texture().get_image().save_png(sortie.path_join("composition-raisons-staff-%d.png" % taille.x)) == OK, "capture")
	return vues
