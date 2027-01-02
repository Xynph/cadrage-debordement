extends "../tests/godot-courrier-arrivee.gd"
## Une lettre par voix, une lettre de retour et la plus longue (branche de captures seulement). Textes : CD_LETTRES (captures-lettre.cjs).
const Lettre = preload("res://ui/immersive08/reception_arrivee_groupe.gd")

func prendre(nom: String) -> void:
	if is_instance_valid(app.coach): app.coach.visible = false
	await settle(20)
	await create_timer(1.5).timeout
	for passe in 2: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(captures.path_join("lettre-%s-%d.png" % [nom, root.size.y]))
	print("CAPTURE ", nom, " ", root.size)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 100, "start": "veille"}), "Carrière créée")
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	var bruts: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../../tests/fixtures/courriers-arrivee.json")))
	var x: Dictionary = (bruts.map(placer) as Array).filter(func(m: Dictionary): return m.type == "arrivee_predecesseur")[0]
	var joueur := Arrivee._joueur(app, x.arrivee.joueur.joueur)
	var adv := "Vienne Rhône Rugby"
	var lettres: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_LETTRES")))
	var stade: Dictionary = {"nom": app.model.club.get("stadium"), "places": 9000}
	for v: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(v)
		for l: Dictionary in lettres:
			var y := x.duplicate(true)
			var longue: bool = l.nom == "longue"
			var nom := "Christophe-Alexandre Vaea-Tuipulotu" if longue else Lettre._entier(joueur)
			var club := "Saint-Germain-en-Laye Rugby Club" if longue else adv
			var blocs: Array = l.blocs.map(func(t: String): return t.replace("§NOM", nom).replace("§ADV", club))
			y.arrivee = {"voix": l.voix, "auteur": l.signature, "mot": blocs[0], "blocs": blocs, "joueur": {"joueur": "inconnu" if longue else str(joueur.id), "nom": nom}, "match": {"club": x.arrivee.match.club, "nom": club, "date": "2026-09-11"}, "stade": stade}
			y.sujet = "Une lettre dans ton tiroir"
			y.expediteur = "Ton prédécesseur"
			await controler(y, "%s %d" % [l.nom, v.y])
			await prendre(l.nom)
	print("COURRIER_ARRIVEE %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
