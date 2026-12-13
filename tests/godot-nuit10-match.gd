extends SceneTree
## Écran de match 2D (nuit du 10/12), vrai direct : arrêt sur blessure à 1920 et 1280 ; postes du banc entiers (deux lettres) ;
## lien vers la fiche = le (i) du jeu ; touches du match dans les réglages.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CAPTURES_NUIT10")
var carrieres := OS.get_environment("CD_NUIT10_CARRIERES")

func _initialize() -> void: call_deferred("run")


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("ECHEC : ", message)


func settle(frames: int = 8) -> void:
	for i in frames: await process_frame


func wait_command(limit_ms: int = 60000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	await settle(3)


func command(id: String, payload: Dictionary = {}) -> void:
	await wait_command()
	app._command(id, payload)
	await wait_command()


func until(condition: Callable, limit_ms: int) -> bool:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not condition.call() and Time.get_ticks_msec() < deadline: await process_frame
	return condition.call()


func vue() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null


func live() -> Dictionary:
	var l: Variant = app.model.get("live")
	return l if l is Dictionary else {}


func en_pause() -> bool:
	return bool(live().get("paused", false))


func regie() -> Node:
	var v := vue()
	return v.regie if is_instance_valid(v) else null


func vue_2d() -> bool:
	var r := regie()
	return r != null and r.etat == r.INTER and is_instance_valid(r.between) and r.between.is_visible_in_tree()


func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})


func reprendre_arret() -> void:
	var r := regie()
	if r == null or r.arret.is_empty() or app.waiting or not en_pause(): return
	var reprendre: Button = r.between.find_child("MatchBetweenStopResume", true, false)
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	await clic_a(reprendre.get_global_rect().get_center())
	await wait_command()


func pause(valeur: bool) -> void:
	if en_pause() != valeur: await command("pause", {"paused": valeur})


func taille(t: Vector2i, attente: int = 30) -> void:
	root.size = t
	root.content_scale_size = t
	await settle(attente)


func clic_a(p: Vector2) -> void:
	var bouge := InputEventMouseMotion.new()
	bouge.position = p
	bouge.global_position = p
	root.push_input(bouge, true)
	for presse: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = presse
		e.position = p
		e.global_position = p
		root.push_input(e, true)
	await settle(2)


func lancer(fichier: String) -> bool:
	Engine.time_scale = 1.0
	await command("import", {"text": FileAccess.get_file_as_string(carrieres.path_join(fichier))})
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (regie() == null or live().is_empty()):
		await causerie()
		await settle(2)
	if regie() == null:
		check(false, "le direct s'ouvre")
		return false
	await pause(false)
	if not await until(vue_2d, 240000):
		check(false, "écran 2D du direct")
		return false
	return true


func jouer_jusqua(m: int) -> void:
	var limite := Time.get_ticks_msec() + 300000
	Engine.time_scale = 8.0
	while Time.get_ticks_msec() < limite and int(live().get("minute", 0)) < m and not live().get("finished", false):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	await until(vue_2d, 120000)

func entre() -> Control:
	return regie().between

func noeud(nom: String) -> Control:
	return entre().find_child(nom, true, false) as Control

func capture(nom: String) -> void:
	if dossier.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func verifier_postes(largeur: int) -> void:
	var coupes: Array[String] = []
	var lus := 0
	var reserves: Array = live().get("reserves", [])
	for n in reserves.size():
		var ligne := noeud("MatchBetweenBench%d" % (16 + n))
		if ligne == null: continue
		var code: String = entre().poste_court(str(reserves[n].get("pos", "")))
		for l: Label in ligne.find_children("*", "Label", true, false):
			if l.text != code: continue
			lus += 1
			var voulu := l.get_theme_font("font").get_string_size(code, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			if voulu > l.size.x + 0.5: coupes.append("%s (%d px pour %d)" % [code, int(l.size.x), ceili(voulu)])
	check(lus == reserves.size() and lus >= 7, "%d : un poste lu par remplaçant (%d / %d)" % [largeur, lus, reserves.size()])
	check(coupes.is_empty(), "%d : postes du banc en entier %s" % [largeur, str(coupes)])

func blessure() -> Dictionary:
	var options: Array = []
	for j: Dictionary in live().get("reserves", []).slice(0, 7):
		options.append({"id": j.get("id"), "nom": j.get("name"), "poste": str(j.get("pos", "")), "energie": 97, "actuel": options.is_empty()})
	return {"cle": "nuit10-blessure", "raison": "blessure", "rouge": false, "pourNous": true, "horloge": "25′",
		"texte": "AFN · Blessure : Piers BICKERSTAFF doit quitter le terrain, Pete SLINGSBY le remplace au poste de troisième ligne.",
		"choix": {"type": "entrant", "options": options}}

func verifier_infos(largeur: int) -> void:
	var options: Array = entre().arret_options.get_children().filter(func(n: Node): return n is Button)
	check(options.size() == 7, "%d : sept remplaçants proposés (%d)" % [largeur, options.size()])
	var dessin := C.icon_texture("info", Charte.IVOIRE_2)
	var bons := 0
	for b: Button in options:
		var info := b.find_child("MatchBetweenStopInfo", false, false) as Button
		if info == null: continue
		var images := info.find_children("*", "TextureRect", false, false)
		var texte_cache := info.get_theme_color("font_color").a == 0.0 and info.get_theme_color("font_hover_color").a == 0.0 and info.get_theme_color("font_focus_color").a == 0.0
		if images.size() == 1 and (images[0] as TextureRect).texture == dessin and texte_cache and info.pressed.get_connections().size() > 0: bons += 1
	check(bons == options.size(), "%d : le (i) du jeu sur chaque remplaçant (%d / %d)" % [largeur, bons, options.size()])

func run() -> void:
	if not dossier.is_empty(): DirAccess.make_dir_recursive_absolute(dossier)
	await taille(Vector2i(1920, 1080), 2)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	if not await lancer("monde.json"):
		finir()
		return
	await jouer_jusqua(25)
	await wait_command()
	await pause(true)
	await settle(20)
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		entre().montrer_arret({})
		await taille(t)
		verifier_postes(t.x)
		await capture("banc-%d" % t.x)
		entre().montrer_arret(blessure())
		await settle(30)
		verifier_infos(t.x)
		await capture("arret-%d" % t.x)
	entre().montrer_arret({})
	await settle(10)
	await verifier_touches()
	finir()

## Réglages du match, onglet Touches : celles du direct (T, Espace = pause), plus celles de la carrière.
func verifier_touches() -> void:
	await taille(Vector2i(1920, 1080))
	var v := vue()
	v.ouvrir_reglages()
	await settle(15)
	var onglet := v.page.find_child("MatchReglagesOngletTouches", true, false) as Button
	check(onglet != null, "réglages du match ouverts, onglet Touches")
	if onglet == null: return
	onglet.pressed.emit()
	await settle(10)
	var textes: Array = v.page.find_child("MatchReglagesPanel", true, false).find_children("*", "Label", true, false).map(func(l: Label): return l.text)
	check(textes.has("T") and textes.has("Équipe") and textes.has("Pause / Reprendre"), "touches du match : T = Équipe, Espace = pause %s" % str(textes))
	check(not textes.has("1 à 9") and not textes.has("Continuer"), "plus de touches de la carrière en match %s" % str(textes))
	await capture("touches-1920")

func finir() -> void:
	Engine.time_scale = 1.0
	print("NUIT10_MATCH checks=%d failures=%d" % [checks, failures.size()])
	for f in failures: print("  - ", f)
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
