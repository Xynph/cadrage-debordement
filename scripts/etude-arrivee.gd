extends SceneTree
## Étude jetable : relevé de la Réception aux moments préparés par scripts/etude-arrivee.cjs, puis captures.
var app: Control
var sortie := OS.get_environment("CD_ARRIVEE_OUTPUT")
var moments := OS.get_environment("CD_ARRIVEE_MOMENTS")
var prises := 0

func _initialize() -> void: call_deferred("run")

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func degager() -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach):
		app.coach.close()
		if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func prendre(nom: String) -> void:
	degager()
	await settle(14)
	await create_timer(0.8).timeout
	for passe in 2: RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .93) == OK: prises += 1

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await settle(60)
	await attendre()
	var fichiers := Array(DirAccess.get_files_at(moments))
	fichiers.sort()
	for f: String in fichiers:
		app._command("import", {"text": FileAccess.get_file_as_string(moments.path_join(f))})
		await attendre()
		print("ARRIVEE charge ", f, " ", app.bridge.last_response_ok, " ", app.last_error)
		var nom := f.get_basename()
		degager()
		app._navigate("Réception", false)
		await settle(20)
		var Canvas: Script = load("res://ui/immersive08/reception_canvas.gd")
		var liste: Array = []
		for m: Dictionary in Canvas._messages(app):
			liste.append({"jour": Canvas._day(m), "heure": m.get("heure", m.get("hour", "")), "de": Canvas._sender(app, m), "objet": m.get("subject", Canvas._subject(str(m.get("text", "")))), "texte": m.get("text", ""),
				"cat": m.get("category", ""), "type": m.club_mail.get("type", "") if m.get("club_mail") is Dictionary else "", "statut": m.club_mail.get("status", "") if m.get("club_mail") is Dictionary else ""})
		var w := FileAccess.open(sortie.path_join("reception-" + nom + ".json"), FileAccess.WRITE)
		w.store_string(JSON.stringify(liste, " "))
		w.close()
		if nom.ends_with("-j0"):
			var brut := JSON.stringify(app.model)
			for i in ceili(brut.length() / 300000.0):
				w = FileAccess.open(sortie.path_join("modele-%s-%03d.txt" % [nom, i]), FileAccess.WRITE)
				w.store_string(brut.substr(i * 300000, 300000))
				w.close()
		await prendre("reception-" + nom)
	print("ARRIVEE : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
