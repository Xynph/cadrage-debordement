extends SceneTree
## Banc de finisseurs dans le vrai jeu (maquette B) : Tactique › Finisseurs (plans, minute, condition, « Me demander »,
## cliquer un finisseur puis sa cible), en match la bulle de Gabi et la fenêtre « Banc » (lancer, +5', ✕), après le match
## la page « Les finisseurs ». Tailles 1920x1080 et 1280x720. CD_CAPTURES_FINISSEURS=<dossier> reçoit les images.
## Chaque attente porte sur un état, jamais sur une durée de jeu.
const GRAND := Vector2i(1920, 1080)
const PETIT := Vector2i(1280, 720)
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CAPTURES_FINISSEURS")
var carrieres := OS.get_environment("CD_FINISSEURS_CARRIERES")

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

func capture(nom: String) -> void:
	await settle(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func taille(t: Vector2i) -> void:
	root.size = t
	root.content_scale_size = t
	await settle(30)

func noeud(nom: String) -> Control:
	return root.find_child(nom, true, false) as Control

## Le contrôle existe, se voit, et tient dans la fenêtre (sans défilement).
func dans_ecran(nom: String, message: String) -> void:
	var c := noeud(nom)
	var r := Rect2() if c == null else c.get_global_rect()
	check(c != null and c.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).grow(1).encloses(r),
		"%s : « %s » à l'écran (%s dans %s)" % [message, nom, str(r), str(root.content_scale_size)])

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

func clic(nom: String) -> void:
	var b := noeud(nom) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "« %s » cliquable" % nom)
	if b != null: await clic_a(b.get_global_rect().get_center())
	await wait_command()
	await settle(8)

func prepa() -> Dictionary:
	var d: Variant = app.model.get("clubLife", {}).get("finisseurs")
	return d if d is Dictionary else {}

func live() -> Dictionary:
	var l: Variant = app.model.get("live")
	return l if l is Dictionary else {}

func banc_direct() -> Dictionary:
	var d: Variant = live().get("finisseurs")
	return d if d is Dictionary else {}

func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null

func regie() -> Node:
	var v := surface()
	return v.regie if is_instance_valid(v) else null

func between() -> Control:
	var r := regie()
	return r.between if r != null and is_instance_valid(r.between) else null

func vagues() -> Node:
	var b := between()
	return b.get_node_or_null("MatchVagues") if b != null else null

func vue_2d() -> bool:
	var r := regie()
	return r != null and r.etat == r.INTER and between() != null and between().is_visible_in_tree() and vagues() != null

func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and str(scene.get("phase", "")) != "post" and not app.waiting:
		await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})

func reprendre_arret() -> void:
	var r := regie()
	if r == null or r.arret.is_empty() or app.waiting or not bool(live().get("paused", false)): return
	var reprendre: Button = r.between.find_child("MatchBetweenStopResume", true, false)
	if reprendre == null or not reprendre.is_visible_in_tree() or reprendre.disabled: return
	await clic_a(reprendre.get_global_rect().get_center())
	await wait_command()

func pause(valeur: bool) -> void:
	if not live().is_empty() and not bool(live().get("finished", false)) and bool(live().get("paused", false)) != valeur:
		await command("pause", {"paused": valeur})

## Fait défiler le match à toute vitesse jusqu'à l'état demandé.
func jouer(jusque: Callable, limite_ms: int) -> bool:
	var limite := Time.get_ticks_msec() + limite_ms
	Engine.time_scale = 16.0
	while Time.get_ticks_msec() < limite and not jusque.call() and not bool(live().get("finished", false)):
		await causerie()
		await pause(false)
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	return jusque.call()

# ------------------------------------------------------------------ Tactique

func tactique() -> void:
	app._navigate("Composition")
	await settle(10)
	await clic("TacticsTab5")
	await settle(20)
	await capture("tactique-ouverture")
	check(not prepa().is_empty(), "plan de finisseurs projeté avant le match")
	if prepa().is_empty(): return
	for t: Vector2i in [Vector2i(2560, 1440), GRAND, PETIT]:
		await taille(t)
		# La densité se fixe à la construction de la page (shell.render) : reconstruire comme à l'ouverture à cette taille.
		app._render()
		await settle(20)
		for nom: String in ["FinisseursPelouse","FinisseursVague0", "FinisseursVague2", "FinisseursCompte", "FinisseursStaff", "FinisseursDemander", "FinisseursPlan_devant"]:
			dans_ecran(nom, "Tactique %d" % t.x)
		var bar: VScrollBar = (app.body_scroll as ScrollContainer).get_v_scroll_bar()
		check(bar.max_value <= bar.page + 1, "Tactique %d : sans défilement (%s / %s)" % [t.x, str(bar.max_value), str(bar.page)])
		await capture("tactique-%d" % t.x)
	await taille(GRAND)
	check(noeud("FinisseursBanc") == null, "aucun choix 6+2 ou 7+1")
	var minute: int = int(prepa().plans.base[0].minute)
	await clic("FinisseursMinutePlus0")
	check(int(prepa().plans.base[0].minute) == minute + 1, "▶ avance la vague d'une minute")
	await clic("FinisseursQuand1_bout")
	check(str(prepa().plans.base[1].quand) == "bout", "condition « à bout »")
	await clic("FinisseursPlan_mene")
	await capture("tactique-mene-1920")
	await clic("FinisseursMinutePlus0")
	check(bool(prepa().definis.mene) and int(prepa().plans.mene[0].minute) == int(prepa().plans.base[0].minute) + 1, "le plan « mené » se règle à part")
	await clic("FinisseursPlan_base")
	# Retirer un finisseur de sa vague : clic dessus, puis « Hors vagues ».
	var ligne: Dictionary = prepa().plans.base[2].lignes[0]
	var places := func() -> int:
		var n := 0
		for w: Dictionary in prepa().plans.base: n += (w.lignes as Array).size()
		return n
	var avant: int = places.call()
	await clic("FinisseursLigne2_%02d" % (int(ligne.slot) + 1))
	await clic("FinisseursHorsVagues")
	check(places.call() == avant - 1, "un finisseur retiré de la vague (%d puis %d)" % [avant, places.call()])
	await capture("tactique-hors-vague-1920")
	await clic("FinisseursStaff")
	check(not bool(prepa().personnel) and places.call() == avant, "proposition du staff rendue")
	await clic("FinisseursDemander")
	check(bool(prepa().demander), "« Me demander » enregistré")

# ------------------------------------------------------------------ Match

func match_en_direct() -> bool:
	await command("begin_match")
	var limite := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < limite and (regie() == null or live().is_empty()):
		await causerie()
		await settle(2)
	check(not banc_direct().is_empty(), "banc de finisseurs en direct")
	await pause(false)
	check(await until(vue_2d, 240000), "écran 2D avec le bouton « Banc »")
	if not vue_2d(): return false
	check(await jouer(func() -> bool: return banc_direct().get("propose") != null and vue_2d(), 600000), "le staff demande avant la vague")
	if banc_direct().get("propose") == null: return false
	await pause(true)
	await settle(20)
	for t: Vector2i in [GRAND, PETIT]:
		await taille(t)
		dans_ecran("MatchVaguesBouton", "direct %d" % t.x)
		await capture("match-gabi-%d" % t.x)
	await taille(GRAND)
	await clic("MatchVaguesBouton")
	check(vagues().ouverte(), "la fenêtre des vagues s'ouvre")
	check(bool(live().get("paused", false)), "match en pause fenêtre ouverte")
	var i: int = int(banc_direct().propose)
	for t: Vector2i in [GRAND, PETIT]:
		await taille(t)
		for nom: String in ["MatchVaguesFenetre", "MatchVaguesLancer_%d" % i, "MatchVaguesCarte_2", "MatchVaguesFermer"]:
			dans_ecran(nom, "fenêtre %d" % t.x)
		await capture("match-vagues-%d" % t.x)
	await taille(GRAND)
	await clic("MatchVaguesAnnuler_2")
	check(str(banc_direct().vagues[2].etat) == "annulee", "✕ annule la vague 3")
	await clic("MatchVaguesLancer_%d" % i)
	check(str(banc_direct().vagues[i].etat) in ["file", "faite"], "« Lancer maintenant » : %s" % str(banc_direct().vagues[i].etat))
	if vagues() != null and vagues().ouverte(): vagues().fermer()
	await command("finisseurs_direct", {"action": "demander", "valeur": false})
	await command("finisseurs_direct", {"action": "lancer", "vague": 2})
	check(await jouer(func() -> bool: return str(banc_direct().vagues[i].etat) == "faite" and int(live().get("minute", 0)) >= 66 and vue_2d(), 600000), "la vague est entrée à l'arrêt de jeu")
	await pause(true)
	await settle(10)
	if vagues() != null and vue_2d():
		await clic("MatchVaguesBouton")
		for t: Vector2i in [GRAND, PETIT]:
			await taille(t)
			dans_ecran("MatchVaguesDepuis", "depuis la vague %d" % t.x)
			await capture("match-depuis-%d" % t.x)
		await taille(GRAND)
		vagues().fermer()
		await settle(6)
	return true

func apres_match() -> void:
	await jouer(func() -> bool: return bool(live().get("finished", false)), 900000)
	check(bool(live().get("finished", false)), "match terminé")
	# La fin se montre encore (dernier temps fort, causerie d'après-match) avant l'écran d'après-match : on passe les
	# causeries comme un joueur (godot-apres-match-jeu.gd).
	var lien := func() -> bool: return noeud("ApresFinisseursLien") != null and noeud("ApresFinisseursLien").is_visible_in_tree()
	var limite := Time.get_ticks_msec() + 240000
	Engine.time_scale = 16.0
	while Time.get_ticks_msec() < limite and not lien.call():
		var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
		if scene is Dictionary and not app.waiting: await command("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
		await settle(6)
	Engine.time_scale = 1.0
	check(lien.call(), "lien « Les finisseurs » après le match (écran %s, %d entrés)" % [str(noeud("ApresMatchVerdict") != null), (banc_direct().get("entres", []) as Array).size()])
	if not lien.call(): return
	(noeud("ApresFinisseursLien") as Button).pressed.emit()
	await settle(30)
	for t: Vector2i in [GRAND, PETIT]:
		await taille(t)
		for nom: String in ["ApresFinisseursScore", "ApresFinisseursTranches", "ApresFinisseursTableau", "ApresFinisseursRetour"]:
			dans_ecran(nom, "après-match %d" % t.x)
		await capture("apres-%d" % t.x)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	root.size = GRAND
	root.content_scale_size = GRAND
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await command("import", {"text": FileAccess.get_file_as_string(carrieres.path_join("monde.json"))})
	await settle(20)
	await tactique()
	print("FINISSEURS tactique %d s" % (Time.get_ticks_msec() / 1000))
	if await match_en_direct():
		print("FINISSEURS direct %d s" % (Time.get_ticks_msec() / 1000))
		await apres_match()
	print("FINISSEURS %d vérifications, %d échecs" % [checks, failures.size()])
	for f: String in failures: print("  - ", f)
	quit(0 if failures.is_empty() else 1)
