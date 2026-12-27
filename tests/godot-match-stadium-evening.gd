extends SceneTree
## Aperçu autonome. J/S : jour/soirée. 1/2/3 : caméras TV, tactique, action.
## CD_STADIUM_PROOF : dossier absolu facultatif pour captures et mesures.

const Stadium = preload("res://match_stadium_evening.gd")
const View = preload("res://match_view.gd")
const SAMPLES := 120

var view: NativeMatchView
var kit: Stadium
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)


func fixture() -> Dictionary:
	var players: Array[Dictionary] = []
	for side in 2:
		for slot in 15:
			var featured := side == 0 and slot == 0
			players.append({
				"id": "%d-%d" % [side, slot], "side": side, "slot": slot, "featured": featured,
				"x": 51.0 if featured else 34.0 + side * 21.0 + (slot % 3) * 2.5,
				"y": 35.0 if featured else 7.0 + slot * 4.0,
			})
	return {
		"paused": true,
		"scene": {"kind": "carry", "possession": 0, "players": players, "ball": {"x": 51.0, "y": 35.0}},
		"teams": [{"color": "#a12f41"}, {"color": "#5a92bd"}],
	}


## Bord du terrain (27/12/2026) : modèles posés, places réglementaires, couleurs lisibles, vue et joueurs jamais gênés.
func bord_de_terrain() -> void:
	const Bord := preload("res://match_bord_terrain.gd")
	var bord := view._bord_terrain
	for piece: Array in [["Abri", 2], ["Vitre", 2], ["Siege", 24], ["Protection", 4], ["Bande", 4], ["Hampe", 13], ["Toile", 13], ["DrapeauTunnel/Hampe", 1], ["DrapeauTunnel/Toile", 1]]:
		var lot := bord.get_node_or_null(str(piece[0])) as MultiMeshInstance3D
		check(lot != null and lot.multimesh.instance_count == int(piece[1]) and lot.multimesh.mesh.get_surface_count() == 1, "pièce posée : " + str(piece[0]))
	var abri := (bord.get_node("Abri") as MultiMeshInstance3D).multimesh.mesh
	check(abri.get_aabb().size.distance_to(Bord.ABRI_TAILLE) < 0.02, "abri aux dimensions d'origine %s" % abri.get_aabb().size)
	check(abri.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR != 0, "teintes neutres de l'abri")
	# Règle 1 : 14 drapeaux de 1,20 m au moins ; protections à 0,50 m au plus du poteau.
	var drapeaux: Array[Vector3] = Bord.DRAPEAUX.duplicate()
	drapeaux.append(Bord.DRAPEAU_TUNNEL)
	check(drapeaux.size() == 14 and (bord.get_node("Hampe") as MultiMeshInstance3D).multimesh.mesh.get_aabb().size.y >= 1.2, "14 drapeaux réglementaires")
	for place in drapeaux:
		check((absf(place.z) == 35.0 and absf(place.x) in [50.0, 55.0]) or (absf(place.z) == 37.0 and absf(place.x) in [0.0, 28.0]), "drapeau à sa place %s" % place)
	check((bord.get_node("Protection") as MultiMeshInstance3D).multimesh.mesh.get_aabb().size.x * 0.5 <= 0.5, "protection réglementaire")
	# Couleur du club qui reçoit, lisible même blanche ou noire.
	var peinture := (bord.get_node("Siege") as MultiMeshInstance3D).material_override as StandardMaterial3D
	check(peinture.albedo_color.is_equal_approx(Bord.couleur_lisible(Color("#a12f41"))), "sièges à la couleur du club qui reçoit")
	for couleur: Color in [Color.WHITE, Color.BLACK, Color("0b1a3a"), Color("ffee00"), Color("a12f41")]:
		var clarte := Bord.couleur_lisible(couleur).get_luminance()
		check(clarte >= Bord.CLARTE_MIN - 0.001 and clarte <= Bord.CLARTE_MAX + 0.001, "couleur lisible %s" % couleur.to_html())
	# Caméras suivies : ni abri ni drapeau entre l'objectif et le ballon, où que soit le jeu.
	var obstacles: Array[AABB] = []
	for place in Bord.ABRIS:
		obstacles.append(AABB(place - Vector3(Bord.ABRI_TAILLE.x * 0.5, 0.0, Bord.ABRI_TAILLE.z * 0.5), Bord.ABRI_TAILLE))
	for place in drapeaux:
		if absf(place.z) == 37.0:
			obstacles.append(AABB(place - Vector3(0.1, 0.0, 0.1), Vector3(0.6, 1.5, 0.2)))
	var ballon := view._ball.position
	var masques: Array[String] = []
	for mode: String in ["tv", "action"]:
		view.set_camera(mode)
		for x in range(-54, 55, 6):
			for z in [-34.0, -20.0, 0.0, 20.0, 28.0, 34.0]:
				view._ball.position = Vector3(x, 1.0, z)
				view._fit_camera(0.0, true)
				for obstacle in obstacles:
					if obstacle.intersects_segment(view._camera.global_position, view._ball.position) != null:
						masques.append("%s %s" % [mode, view._ball.position])
	check(masques.is_empty(), "vue du ballon dégagée : " + str(masques.slice(0, 5)))
	view._ball.position = ballon
	view.set_camera("tv")
	# Sortie vers le tunnel : le drapeau de la ligne médiane est retiré, aucun joueur ne traverse le reste.
	for proche: bool in [false, true]:
		view.apply_frame(fixture())
		check((bord.get_node("DrapeauTunnel") as Node3D).visible, "drapeau du tunnel en place pendant le jeu")
		view.sortir_du_terrain(proche)
		check(not (bord.get_node("DrapeauTunnel") as Node3D).visible, "drapeau du tunnel retiré pendant la sortie")
		var touches := 0
		for pas in 1200:
			view._process(1.0 / 30.0)
			for entry: Dictionary in view._actors.values():
				var p: Vector3 = (entry.node as Node3D).position
				for place in Bord.DRAPEAUX:
					touches += 1 if Vector2(p.x - place.x, p.z - place.z).length() < 0.25 else 0
				for i in 2:
					touches += 1 if obstacles[i].grow(0.25).has_point(p + Vector3.UP) else 0
		check(touches == 0, "sortie sans traverser le bord de terrain (%d)" % touches)
	view.apply_frame(fixture())
	view._process(1.0)


func handle_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_J: kit.set_evening(false)
		KEY_S: kit.set_evening(true)
		KEY_1: view.set_camera("tv")
		KEY_2: view.set_camera("tactical")
		KEY_3: view.set_camera("action")
		KEY_ESCAPE: quit()


func run() -> void:
	var frame := fixture()
	view = View.new()
	root.add_child(view)
	view.set_process(false)
	view.apply_frame(frame)
	view._process(1.0)
	check(view._actors.size() == 30, "30 joueurs présents")
	bord_de_terrain()
	var original_actors := view._actors.keys()
	var original_ball := view._ball.position
	var environment := view.find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment
	var original_environment := environment.environment
	var original_sun := view._sun.light_energy
	kit = Stadium.new()
	kit.attach(view)
	kit.attach(view)
	check(kit.get_child_count() == 3, "installation idempotente")
	check(kit.get_node("Floodlights").get_child_count() == 4, "quatre projecteurs")
	kit.set_evening(true)
	check(kit.visible and view._sun.light_energy < original_sun, "activation soirée")
	check(environment.environment != original_environment, "environnement distinct")
	check(view._actors.keys() == original_actors and view._ball.position.is_equal_approx(original_ball),
		"présence et ballon stables")
	for spot: SpotLight3D in kit.get_node("Floodlights").get_children():
		check(spot.is_visible_in_tree() and not spot.shadow_enabled, "projecteur sans ombres")
	kit.set_evening(false)
	check(not kit.visible and is_equal_approx(view._sun.light_energy, original_sun), "retour jour")
	check(environment.environment == original_environment, "restauration environnement")
	print("MATCH_STADIUM_EVENING ", JSON.stringify({"players": view._actors.size(), "failures": failures}))
	if not failures.is_empty() or DisplayServer.get_name() == "headless":
		quit(0 if failures.is_empty() else 1)
		return
	root.title = "Rugby Legacy 27 · Stade · J jour / S soirée · 1 TV / 2 tactique / 3 action"
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	view.set_process(true)
	var proof := OS.get_environment("CD_STADIUM_PROOF")
	if proof.is_empty():
		root.window_input.connect(handle_input)
		return
	view.set_process(false)
	if not proof.is_absolute_path() or DirAccess.make_dir_recursive_absolute(proof) != OK:
		push_error("CD_STADIUM_PROOF doit désigner un dossier absolu accessible.")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var profiles: Array[Dictionary] = []
	for evening in [false, true]:
		kit.set_evening(evening)
		var label := "soiree" if evening else "jour"
		for camera in ["tv", "tactical", "action"]:
			view.set_camera(camera)
			view._process(1.0 / 60.0)
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(proof.path_join("%s-%s.png" % [label, camera])) != OK:
				push_error("Écriture de capture impossible.")
				quit(1)
				return
		view.set_camera("tactical")
		for warmup in 24:
			await RenderingServer.frame_post_draw
		var frame_ms: Array[float] = []
		var projection_ms: Array[float] = []
		var previous := Time.get_ticks_usec()
		for sample in SAMPLES:
			var before := Time.get_ticks_usec()
			view._process(1.0 / 60.0)
			projection_ms.append((Time.get_ticks_usec() - before) / 1000.0)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			frame_ms.append((now - previous) / 1000.0)
			previous = now
		frame_ms.sort()
		projection_ms.sort()
		profiles.append({
			"preset": label, "camera": "tactical", "quality": "balanced",
			"players": view._actors.size(), "samples": SAMPLES, "size": [root.size.x, root.size.y],
			"frame_ms_median": frame_ms[60], "frame_ms_p95": frame_ms[113],
			"projection_ms_median": projection_ms[60], "projection_ms_p95": projection_ms[113],
			"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		})
	var file := FileAccess.open(proof.path_join("stade-mesures.json"), FileAccess.WRITE)
	if file == null:
		push_error("Écriture du rapport impossible.")
		quit(1)
		return
	file.store_string(JSON.stringify({
		"adapter": RenderingServer.get_video_adapter_name(), "godot": Engine.get_version_info().string,
		"vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps, "profiles": profiles,
	}, "\t"))
	file.close()
	quit()
