extends "../tests/godot-enveloppe-lettre.gd"
## Film et images de l'enveloppe (branche de captures seulement). Images rendues à pas fixe (--fixed-fps 30).
var sortie := OS.get_environment("CD_ENVELOPPE_CAPTURES")
var curseur: Polygon2D
var n_image := 0

func image(nom: String) -> void:
	await settle(3)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(sortie.path_join(nom + ".jpg"), .94)
	print("CAPTURE ", nom)

func viser(ou: Vector2) -> void:
	curseur.position = ou
	var mvt := InputEventMouseMotion.new()
	mvt.position = ou
	mvt.global_position = ou
	root.push_input(mvt)

func filmer(n: int) -> void:
	for i in n:
		await process_frame
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg(sortie.path_join("film/%04d.jpg" % n_image), .95)
		n_image += 1

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = v
	DisplayServer.window_set_size(v)
	await settle(20)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie.path_join("film"))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	while app.model.is_empty(): await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 100, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
		app.coach.visible = false
	Enveloppe.forcer = true
	var mail := lettre()
	if mail.is_empty():
		print("FAIL sans lettre"); quit(1); return
	print("LETTRE ", JSON.stringify(mail))
	print("ATTENTE ", Regle.non_lus(app).map(func(m: Dictionary): return str(m.get("subject", ""))))
	await taille(Vector2i(1280, 720))
	refermer(mail)
	var e := await ouvrir(mail)
	await image("fermee-720")
	e.ouvrir(); e.terminer()
	await image("posee-720")
	# Plus longue lettre, noms longs.
	var D_: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../engine/courrier-arrivee.json")))
	var k := 0
	for voix: String in D_.lettre.voix:
		var v: Dictionary = D_.lettre.voix[voix]
		for l: Dictionary in v.lettres + [v.retour]:
			k += 1
			if OS.get_environment("CD_ENVELOPPE_TOUTES").is_empty() and not k in [1, 3, 4, 7, 9, 13, 18, 22]: continue
			var y := mail.duplicate(true)
			y.id = "mail-%d" % (990100 + k)
			var nom := "Christophe-Alexandre Vaea-Tuipulotu"
			var club := "Saint-Germain-en-Laye Rugby Club"
			var re := RegEx.create_from_string("\\[([^|\\]]*)\\|([^\\]]*)\\]")
			var blocs: Array = l.blocs.map(func(b: Variant): return re.sub(str(b if b is String else b.texte), "$1", true).replace("{nom}", nom).replace("{club}", str(app.model.club.name)).replace("{adv}", club).replace("{date}", "mercredi 30 septembre"))
			y.arrivee.merge({"voix": voix, "auteur": v.signature, "mot": blocs[0], "blocs": blocs, "joueur": {"joueur": "inconnu", "nom": nom}, "match": {"club": 90, "nom": club, "date": "2026-09-30"}}, true)
			app.model.clubLife.clubMail.mails.append(y)
			Memoire.ouvrir_enveloppe(app, y)
			await ouvrir(y)
			await image("longue-%02d-%s-720" % [k, voix])
			var d := defauts(found("InboxArrivee"))
			if not d.is_empty(): print("FAIL textes ", k, d)
			app.model.clubLife.clubMail.mails.erase(y)
	await taille(Vector2i(1920, 1080))
	refermer(mail)
	e = await ouvrir(mail)
	await image("fermee-1080")
	e._leve = 1.0; e._peindre(0.0); e.set_process(false)
	await image("survol-1080")
	e._lancer(0.0); e.set_process(false)
	await settle(3)
	for t: float in [.12, .24, .32, .40, .50, .60, .80, .92, 1.00, 1.05, 1.10, 1.15, 1.20, 1.25, 1.30, 1.40, 1.46, 1.56, 1.64, 1.80, 2.20]:
		e.temps = t
		e._peindre(t)
		await image("t-%.2f" % t)
	e._finir()
	await image("posee-1080")
	# Le film : vrai clic, vrai temps.
	refermer(mail)
	e = await ouvrir(mail)
	curseur = Polygon2D.new()
	curseur.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 30), Vector2(7, 24), Vector2(12, 35), Vector2(17, 33), Vector2(12, 22), Vector2(21, 22)])
	curseur.color = Color.WHITE
	curseur.z_index = 4000
	var bord := Line2D.new()
	bord.points = curseur.polygon
	bord.closed = true
	bord.width = 2.0
	bord.default_color = Color.BLACK
	curseur.add_child(bord)
	root.add_child(curseur)
	var but: Vector2 = e._ouvrir.get_global_transform_with_canvas() * (e._ouvrir.size * Vector2(.62, .62))
	var depart := but + Vector2(620, 330)
	curseur.position = depart
	await filmer(22)
	for i in 24:
		var x := (i + 1) / 24.0
		viser(depart.lerp(but, 1.0 - pow(1.0 - x, 3.0)))
		await filmer(1)
	await filmer(14)
	for appui in [true, false]:
		var c := InputEventMouseButton.new()
		c.button_index = MOUSE_BUTTON_LEFT
		c.pressed = appui
		c.position = but
		c.global_position = but
		root.push_input(c)
	print("CLIC image ", n_image, " etat ", e.etat)
	for i in 30:
		curseur.modulate.a = 1.0 - clampf((i - 8) / 14.0, 0.0, 1.0)
		await filmer(1)
	await filmer(100)
	print("FILM FIN ", n_image, " etat ", e.etat)
	app.closing = true
	app.bridge.stop()
	quit(0)
