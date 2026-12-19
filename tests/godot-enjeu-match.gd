extends SceneTree
## « Enjeu du match » (variante A, choix de Léo du 19/12/2026) dans le vrai Godot : avant-match, carrière Monde.
## - enjeu à deux étiquettes : deux pastilles (symbole + mot) sous le titre de la rencontre, entières à l'écran ;
## - une étiquette : une pastille ; aucun enjeu : aucun bloc ;
## - 2560×1440, 1920×1080 et 1280×720. Captures si CD_ENJEU_CAPTURES (hors headless).
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_ENJEU_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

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

func pastilles() -> Array:
	var rangee := app.find_child("MatchEnjeu", true, false)
	return rangee.get_children() if rangee != null else []

func run() -> void:
	await taille(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière Monde créée")
	if is_instance_valid(app.coach): app.coach.close()
	await Flow.prepare_match_day(app, self, func(_ok: bool, _m: String): pass)
	var etats := {
		"plein": {"etiquettes": [{"cle": "derby", "texte": "Derby"}, {"cle": "maintien", "texte": "Maintien en jeu"}], "niveau": 3},
		"normal": {"etiquettes": [{"cle": "serie", "texte": "4 victoires d’affilée"}], "niveau": 1},
		"vide": {},
	}
	var attendu := {"plein": 2, "normal": 1, "vide": 0}
	for etat in etats:
		if etats[etat].is_empty(): app.model.erase("enjeu")
		else: app.model["enjeu"] = etats[etat]
		app._navigate("Match"); await settle(12)
		for t: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
			await taille(t)
			var liste := pastilles()
			check(liste.size() == attendu[etat], "%s %d×%d : %d pastille(s) attendue(s), %d trouvée(s)" % [etat, t.x, t.y, attendu[etat], liste.size()])
			for p: Control in liste:
				check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(p.get_global_rect()), "%s %d×%d : pastille entière à l'écran" % [etat, t.x, t.y])
			if etat == "plein" and liste.size() == 2:
				check(not liste[0].get_global_rect().intersects(liste[1].get_global_rect()), "%d×%d : pastilles sans chevauchement" % [t.x, t.y])
			await capture("enjeu-%s-%d" % [etat, t.x])
	print("ENJEU_MATCH ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
