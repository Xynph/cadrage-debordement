extends SceneTree
var app: Control
var sortie := OS.get_environment("CD_ARRIVEE_OUTPUT")
var moments := OS.get_environment("CD_ARRIVEE_MOMENTS")
func _initialize() -> void: call_deferred("run")
func settle(n := 10) -> void:
	for i in n: await process_frame
func attendre() -> void:
	var fin := Time.get_ticks_msec() + 300000
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or not app.queued_action.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)
func degager() -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach):
		app.coach.close()
		app.coach.visible = false
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func defauts(bloc: Control) -> Array:
	var sortie: Array = []
	var cadre := bloc.get_global_rect().grow(2.0)
	for n: Node in bloc.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() or l.get_minimum_size().y > l.size.y + 1.5: sortie.append("haut : " + l.text)
		elif l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append("coupé : " + l.text)
		if l.get_theme_font_size("font_size") < 12: sortie.append("petit : " + l.text)
		var boite := l.get_global_rect()
		if not cadre.encloses(boite): sortie.append("hors fiche : " + l.text)
		var parent := l.get_parent() as Control
		if parent is Panel and str(parent.name).begins_with("Arrivee") and not parent.get_global_rect().grow(2.0).encloses(boite): sortie.append("hors carte : " + l.text)
	return sortie


func ouvrir(mail: Dictionary, nom: String, v: Vector2i) -> void:
	root.size = v
	DisplayServer.window_set_size(v)
	await settle(12)
	degager()
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(10)
	app._render()
	await settle(30)
	degager()
	# Un dilemme du jour peut couvrir l'écran : masqué pour la photo seulement.
	for n: Node in root.find_children("*", "CanvasLayer", true, false): if n.visible and not n.find_children("*Dilem*", "", true, false).is_empty(): n.visible = false
	for n: Node in app.get_children(): if n is Control and n.visible and n.z_index >= 0: print("VRAI enfant ", n.name, " ", n.get_class()) if nom == "saison-promesse" else null
	await settle(14)
	await create_timer(1.2).timeout
	for passe in 2: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(sortie.path_join("arrivee-vrai-%s-%d.jpg" % [nom, v.y]), .93)
	var bloc := found("InboxArrivee")
	if bloc == null: print("FAIL sans fiche ", nom, " ", v.y)
	else:
		var x := defauts(bloc)
		print("VRAI capture ", nom, " ", v.y, " ", x)
		if not x.is_empty(): print("FAIL textes ", nom, " ", v.y, " ", x)
func mails() -> Array: return app.model.clubLife.clubMail.mails.filter(func(m: Dictionary): return str(m.type).begins_with("arrivee_"))
func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await settle(60)
	await attendre()
	for cas: String in ["ete-tout", "saison-tout", "ete-promesse", "saison-promesse", "saison-bilan"]:
		var f := moments.path_join(cas + ".json")
		if not FileAccess.file_exists(f):
			print("FAIL moment absent ", cas)
			continue
		app._command("import", {"text": FileAccess.get_file_as_string(f)})
		await attendre()
		print("VRAI charge ", cas, " ", app.bridge.last_response_ok, " ", app.last_error, " ", mails().size())
		for m: Dictionary in mails():
			var type := str(m.type).trim_prefix("arrivee_")
			if cas.ends_with("-promesse") != (type == "promesse") or (cas == "saison-bilan") != (type == "bilan"): continue
			var nom := ("" if cas.begins_with("ete") or type == "bilan" else "saison-") + type
			for v: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]: await ouvrir(m, nom, v)
			if type == "promesse":
				var choix := "domicile" if cas.begins_with("saison") else "rien"
				var b := found("InboxClubMailReply_" + choix) as Button
				if b == null:
					print("FAIL bouton ", choix)
					continue
				b.pressed.emit()
				await attendre()
				var apres: Dictionary = mails().filter(func(y: Dictionary): return y.id == m.id)[0]
				print("VRAI clic ", choix, " -> ", apres.get("status"), " ", apres.get("choice"), " ", app.last_error)
				if str(apres.get("choice")) != choix: print("FAIL clic sans effet")
				await ouvrir(apres, nom + "-donnee", Vector2i(1920, 1080))
	print("VRAI FIN")
	app.closing = true
	app.bridge.stop()
	quit(0)
