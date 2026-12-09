extends SceneTree
## Bulle de Gabi (spontanée ou ouverte à la main) et bouton rouge « ACTION À FAIRE » : la bulle ne recouvre jamais le bouton de
## Continuer, sur plusieurs écrans et à 2560x1440, 1920x1080 et 1280x720. Mesure sur les rectangles du vrai jeu (carrière du monde).
## Cas relevé par le contrôle du 30/11/2026 : bulle spontanée « GABI · CONTRATS » posée sur la moitié basse du bouton, écran Calendrier, 2560.
const Flow = preload("helpers/contextual_flow.gd")
const ECRANS := ["Bureau", "Calendrier", "Réception", "Sélections", "Effectif", "Finances"]
const TAILLES := [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]
const TAILLE_REDIMENSIONNEE := Vector2i(1280, 900)
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func attente(nombre: int) -> void:
	var file: Array = []
	for index in nombre: file.append({"id": "club-meeting:test:%d" % index, "kind": "board", "reason": "x", "completed": false})
	app.model.clubLife.clubMeetings.scene = null
	app.model.clubLife.clubMeetings.queue = file
	app._update_live_bar()
	await settle(3)

func bouton() -> Button:
	return app.find_child("ImmersiveContinue", true, false) as Button

func redimensionner(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)

## Bulle visible de Gabi et bouton de Continuer ne se recouvrent pas (rectangles globaux, mesurés après l'animation).
func mesure(tag: String, bulle_attendue: bool = false, animation_finie: bool = false) -> void:
	var b := bouton()
	var coach: Variant = app.coach
	if b == null or not is_instance_valid(coach): check(false, tag + " : bouton ou Gabi absent"); return
	var bulle := coach.get("_bulle") as Control
	if not is_instance_valid(bulle) or not bulle.is_visible_in_tree():
		if bulle_attendue: check(false, tag + " : la bulle demandée est absente ou masquée")
		return
	if animation_finie:
		var animation := coach.get("_bulle_tween") as Tween
		# Les premières images ont déjà été contrôlées. Achever les 0,18 s de descente sans attendre le temps réel.
		if animation != null and animation.is_running(): animation.custom_step(0.18)
		var opacite := bulle.self_modulate.a
		var calque := bulle as CanvasItem
		while calque != null:
			opacite *= calque.modulate.a
			calque = calque.get_parent() as CanvasItem
		var fond := bulle.get_theme_stylebox("panel") as StyleBoxFlat
		check(is_equal_approx(opacite, 1.0) and fond != null and is_equal_approx(fond.bg_color.a, 1.0), tag + " : la bulle est opaque en fin d'animation")
		check(fond != null and fond.draw_center, tag + " : le fond de la bulle est dessiné")
	var rb := b.get_global_rect()
	var r := bulle.get_global_rect()
	check(r.has_area() and rb.has_area(), tag + " : bulle et bouton ont une surface mesurable")
	check(not r.intersects(rb), "%s : la bulle %s ne recouvre pas le bouton %s" % [tag, str(r), str(rb)])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await attente(1)
	check(app.primary_text() == "ACTION À FAIRE", "Le bouton rouge est affiché (« %s »)" % app.primary_text())
	var dossier := OS.get_environment("CD_BULLE_CAPTURES")
	for taille: Vector2i in TAILLES:
		redimensionner(taille)
		await settle(10)
		for route: String in ECRANS:
			# Bulle spontanée : message de contexte comme à l'arrivée sur un écran, avec le même chemin que Gabi (_montrer).
			if is_instance_valid(app.coach): app.coach.fermer_bulle()
			app._navigate(route)
			await settle(40)
			mesure("%d %s (arrivée)" % [taille.x, route])
			# Premiers pas au Bureau (08/12) : Gabi en grand, sa scène est la seule à parler et range la petite bulle.
			# Sa bulle crème ne recouvre pas non plus le bouton ; « Plus tard » la range pour la suite du contrôle.
			var guidage := app.get_node_or_null("GabiGuidage")
			if route == "Bureau" and guidage != null and bool(guidage.get("grand")):
				var scene := guidage.get("scene") as Control
				var rs: Rect2 = scene.get_global_transform() * (scene.get("bulle") as Rect2)
				var rb := bouton().get_global_rect() if bouton() != null else Rect2()
				check(rs.has_area() and rb.has_area() and not rs.intersects(rb), "%d Bureau (Gabi en grand) : la bulle %s ne recouvre pas le bouton %s" % [taille.x, str(rs), str(rb)])
				guidage.remettre_a_plus_tard()
				await settle(4)
				check(not bool(guidage.get("grand")), "%d Bureau : « Plus tard » range Gabi en grand" % taille.x)
			var peut_ouvrir: bool = is_instance_valid(app.coach) and app.coach.has_method("_montrer")
			check(peut_ouvrir, "%d %s : Gabi permet d'ouvrir la bulle" % [taille.x, route])
			if peut_ouvrir:
				app.coach._montrer({"genre": "contexte", "titre": "GABI · CONTRATS", "texte": "Coach, des contrats arrivent à échéance : on en parle avant la fin du mois ?", "categorie": "mise_en_garde", "action": {"libelle": "Ouvrir l'effectif", "route": "Effectif"}})
				for frame in 3:
					await settle(2)
					mesure("%d %s (spontanée, image %d)" % [taille.x, route, frame], true)
				await settle(40)
				mesure("%d %s (spontanée, après l'animation)" % [taille.x, route], true, true)
				if not dossier.is_empty() and route in ["Calendrier", "Réception", "Sélections"]:
					await settle(8)
					root.get_texture().get_image().save_png("%s/%d-%s-spontanee.png" % [dossier, taille.x, route.to_lower()])
				# Redimensionnement bulle ouverte : elle se replace, toujours hors du bouton.
				var bulle_avant := app.coach.get("_bulle") as Control
				var taille_avant := app.size
				redimensionner(TAILLE_REDIMENSIONNEE)
				await settle(4)
				check(root.size == TAILLE_REDIMENSIONNEE and app.size != taille_avant, "%d %s : la fenêtre et la surface du jeu ont changé de taille" % [taille.x, route])
				check(is_instance_valid(bulle_avant) and app.coach.get("_bulle") == bulle_avant, "%d %s : la même bulle a traversé le redimensionnement" % [taille.x, route])
				mesure("%d %s (spontanée, replacée)" % [taille.x, route], true, true)
				app.coach.fermer_bulle()
				redimensionner(taille)
				# Bulle ouverte à la main (« Ton avis, Gabi ? »).
				app.coach._montrer({"genre": "menu", "titre": "TON AVIS, GABI ?", "texte": "Coach, le match arrive : la liste doit partir aujourd'hui, regardons-la ensemble avant d'avancer.", "categorie": "question"})
				await settle(40)
				mesure("%d %s (manuelle)" % [taille.x, route], true, true)
				app.coach.fermer_bulle()
				# Bulle haute (texte long, détail déplié) : même sur petite fenêtre, jamais sous le plancher de la barre du haut, donc jamais sur le bouton.
				var long_texte := "Coach, plusieurs dossiers se cumulent cette semaine : des contrats arrivent à échéance, la liste du match doit partir aujourd'hui, un titulaire est fatigué et la jauge de forme du groupe baisse. Regardons tout cela ensemble avant d'avancer, dossier par dossier, pour ne rien laisser au hasard."
				app.coach._montrer({"genre": "contexte", "titre": "GABI · CONTRATS", "texte": (long_texte + " ").repeat(7), "categorie": "mise_en_garde", "action": {"libelle": "Ouvrir l'effectif", "route": "Effectif"}})
				await settle(40)
				mesure("%d %s (bulle haute)" % [taille.x, route], true, true)
				var haute := app.coach.get("_bulle") as Control
				var b := bouton()
				if is_instance_valid(haute) and haute.is_visible_in_tree() and b != null:
					var rc := b.get_global_rect()
					var rh := haute.get_global_rect()
					check(rh.position.y >= rc.end.y - 0.5 or not rh.intersects(rc), "%d %s (bulle haute) : la bulle reste sous le bouton ou à côté" % [taille.x, route])
				app.coach.fermer_bulle()
	await attente(0)
	if failures.is_empty(): print("Bulle et bouton rouge Godot · %d contrôles réussis" % checks)
	else: printerr("Bulle et bouton rouge Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
