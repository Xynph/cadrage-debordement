extends SceneTree
## Fil de « Continuer » (profil préparé par tests/godot-bilan-seance.cjs) : chaque séance faite porte son nom et le bilan du
## moteur, jamais « Séance terminée » ; rien de coupé en 1920×1080, 2560×1440 et 1280×720.
var app: Control
var controles := 0
var echecs := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs += 1
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	if app.timer: app.timer.stop()
	var jour := str(app.model.get("meta", {}).get("calendarToday", ""))
	var depart := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(jour + "T12:00:00") - 6 * 86400)
	var attendus := {}
	for s: Dictionary in app.model.get("calendarPlanning", {}).get("sessions", []):
		if str(s.date) >= depart and str(s.date) < jour: attendus[str(s.label)] = str(s.get("bilan", ""))
	verifier(attendus.values().any(func(t: String): return not t.is_empty()), "au moins un bilan du moteur")
	var fenetre: Control = app.continue_progress
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser()
		fenetre.begin({"date": depart, "model": app.model}, false)
		fenetre.finish({"to": jour, "stop": {"kind": "match", "label": "Jour de match", "detail": ""}}, app.model)
		await poser(20)
		var lignes: Array = fenetre.find_children("ContinueProgressSessionEvent*", "", true, false)
		if lignes.is_empty(): lignes = fenetre.find_children("*", "PanelContainer", true, false).filter(func(l: Node): return l.has_meta("seance"))
		verifier(lignes.size() >= attendus.size(), "séances dans le fil : %d" % lignes.size())
		var dits: Array = []
		for l: Node in lignes:
			var nom := l.find_child("ContinueProgressMessageSender", true, false) as Label
			var texte := l.find_child("ContinueProgressMessageTitle", true, false) as Label
			verifier(nom.text != "Séance terminée" and not nom.text.is_empty(), "nom de la séance")
			var bilan: String = attendus.get(nom.text, "")
			if not bilan.is_empty():
				verifier(texte.visible and texte.text == bilan, "bilan affiché : %s / %s" % [texte.text, bilan])
				verifier(texte.get_line_count() <= texte.get_visible_line_count(), "bilan entier : " + bilan)
				dits.append(nom.text + " : " + texte.text)
			verifier(texte.visible == not texte.text.is_empty(), "pas de ligne vide")
		if taille.x == 1920: print("BILAN-SEANCE ", dits)
		var dossier := OS.get_environment("CD_BILAN_CAPTURES")
		if not dossier.is_empty() and DisplayServer.get_name() != "headless":
			var premier: Array = lignes.filter(func(l: Node): return not str(attendus.get((l.find_child("ContinueProgressMessageSender", true, false) as Label).text, "")).is_empty())
			var defile: Node = lignes[0].get_parent()
			while defile != null and not defile is ScrollContainer: defile = defile.get_parent()
			if defile != null and not premier.is_empty(): (defile as ScrollContainer).ensure_control_visible(premier[0])
			await poser()
			root.get_texture().get_image().save_png(dossier.path_join("bilan-seance-%d.png" % taille.x))
		fenetre.dismiss()
	print("BILAN-SEANCE %d contrôles, %d échec" % [controles, echecs])
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs == 0 else 1)
