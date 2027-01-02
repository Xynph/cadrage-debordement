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
		if "visible" in app.coach: app.coach.visible = false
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
	fichiers = fichiers.filter(func(n: String): return n.ends_with(".json"))
	fichiers.sort()
	for f: String in fichiers:
		app._command("import", {"text": FileAccess.get_file_as_string(moments.path_join(f))})
		await attendre()
		print("ARRIVEE charge ", f, " ", app.bridge.last_response_ok, " ", app.last_error)
		var nom := f.get_basename()
		degager()
		app._navigate("Réception", false)
		await settle(20)
		var mails: Array = JSON.parse_string(FileAccess.get_file_as_string(moments.path_join(nom + ".mails")))
		if not app.model.meta.get("identiteManager") is Dictionary: app.model.meta["identiteManager"] = {"visage": {"type": "banque", "id": "manager-h12"}}
		var ete: Dictionary = {}
		for brut: Dictionary in mails:
			if brut.type == "arrivee_saison": ete = brut.duplicate(true)
		if not ete.is_empty():
			ete.arrivee.merge({"voisins": [], "passee": {"nom": "Deuxième division française", "rang": 11, "clubs": 14, "titre": false}}, true)
			ete["cas"] = "saison-ete"
			mails.append(ete)
		for brut: Dictionary in mails:
			var boite: Dictionary = app.model.clubLife.clubMail if app.model.clubLife.get("clubMail") is Dictionary else {}
			if not boite.get("mails") is Array: boite["mails"] = []
			app.model.clubLife.clubMail = boite
			var mail := {"id": "mail-" + str(brut.get("cas", brut.type)), "categorieLabel": "Club", "corps": "", "arret": false, "nature": "info", "importance": 90, "status": "info", "choice": null, "reponses": [], "delegue": false, "reponse": null, "adjoint": null, "joueur": null}
			mail.merge(brut, true)
			boite.mails.push_front(mail)
			for v: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(2560, 1440)]:
				root.size = v
				DisplayServer.window_set_size(v)
				await settle(12)
				app._reset_reception(str(mail.id))
				app._navigate("Réception", false)
				await settle(10)
				app._render()
				await settle(30)
				await prendre("arrivee-%s" % str(brut.get("cas", str(brut.type).trim_prefix("arrivee_"))))
	print("ARRIVEE : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
