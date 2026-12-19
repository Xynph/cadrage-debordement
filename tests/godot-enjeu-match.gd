extends SceneTree
## « Enjeu du match » : captures des propositions (CD_ENJEU_VARIANTE = A, B ou C) sur l'avant-match, 3 tailles.
## Le modèle reçoit un enjeu d'exemple (Derby + série) ; CD_ENJEU_CAPTURES = dossier de sortie.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var captures := OS.get_environment("CD_ENJEU_CAPTURES")

func _initialize() -> void: call_deferred("run")

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(10)

func capture(nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(6)
	DirAccess.make_dir_recursive_absolute(captures)
	root.get_texture().get_image().save_png(captures.path_join(nom + ".png"))

func chk(ok: bool, message: String) -> void:
	if not ok: print("ENJEU_FAIL ", message)

func run() -> void:
	await taille(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var ok: bool = await Flow.command_wait(app, self, chk, "new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	if is_instance_valid(app.coach): app.coach.close()
	var pret: bool = await Flow.prepare_match_day(app, self, chk)
	print("ENJEU_PRET ", pret, " next=", app.model.get("next") is Dictionary)
	app.model["enjeu"] = {"adversaire": "ADV", "lieu": "Domicile", "etiquettes": [{"cle": "derby", "texte": "Derby"}, {"cle": "serie", "texte": "3 défaites d’affilée"}]}
	app._navigate("Match"); await settle(12)
	var variante := OS.get_environment("CD_ENJEU_VARIANTE")
	for t in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(t)
		await capture("variante-%s-%d" % [variante, t.x])
	print("ENJEU_MATCH ", ok, " ", variante)
	quit(0)
