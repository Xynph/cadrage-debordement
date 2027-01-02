extends "captures-enveloppe.gd"
## Film AVEC le son : Godot enregistre lui-même image et mixage (--write-movie), la musique coupée pour entendre les gestes.
func images(n: int) -> void:
	for i in n:
		await process_frame
		n_image += 1

func run() -> void:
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
	var s: Node = app.soundscape
	s.preferences.data.music_on = false
	s.apply_preferences()
	s.geste_joue.connect(func(id: String): print("SON ", id, " image ", n_image))
	await taille(Vector2i(1920, 1080))
	var e: Control
	# Le film : vrai clic, vrai temps.
	refermer(mail)
	e = await ouvrir(mail)
	await settle(20)
	print("DEBUT ", Engine.get_process_frames(), " volume ", s.preferences.data)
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
	await images(22)
	for i in 24:
		var x := (i + 1) / 24.0
		viser(depart.lerp(but, 1.0 - pow(1.0 - x, 3.0)))
		await images(1)
	await images(14)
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
		await images(1)
	await images(125)
	print("FILM FIN ", Engine.get_process_frames(), " ", n_image, " etat ", e.etat)
	app.closing = true
	app.bridge.stop()
	quit(0)
