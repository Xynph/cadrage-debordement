extends SceneTree
const Flow = preload("../tests/helpers/contextual_flow.gd")
const Petite = "res://ui/petite_fenetre.gd"
var app: Control
var sortie := OS.get_environment("CD_BM_OUTPUT")
var partie := OS.get_environment("CD_BM_PARTIE")
var prises := 0

func _initialize() -> void: call_deferred("run")
func dire(ok: bool, message: String) -> void:
	if not ok: print("BM-ALERTE : ", message)
func settle(n := 12) -> void:
	for i in n: await process_frame
func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 10 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle()
func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()
func taille(t: Vector2i) -> void:
	DisplayServer.window_set_size(t)
	root.size = t
	root.content_scale_size = t
	await settle(30)
func prendre(nom: String) -> void:
	load("res://ui/portrait_loader.gd").flush()
	await settle(8)
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .93) == OK:
		prises += 1
		print("BM prise ", nom, " ", root.size)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	for s: Signal in [root.size_changed, root.focus_entered]:
		if app.has_method("_keep_filled_display") and s.is_connected(app._keep_filled_display): s.disconnect(app._keep_filled_display)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if partie == "direct": await direct()
	else: await apres()
	print("BM : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

# --- direct -------------------------------------------------------------------
func commande(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	var fin := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < fin: await process_frame
	await settle(3)
func surface() -> Control:
	return app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "live" else null
func live() -> Dictionary: return app.model.get("live", {}) if app.model.get("live") is Dictionary else {}
func jusqua(condition: Callable, limite: int) -> bool:
	var fin := Time.get_ticks_msec() + limite
	while not condition.call() and Time.get_ticks_msec() < fin: await process_frame
	return condition.call()
func vue_2d() -> bool:
	var v := surface()
	return v != null and v.regie != null and v.regie.etat == v.regie.INTER and v.regie.between.is_visible_in_tree() and v.regie.between._journee_montree()
func reprendre_arret() -> void:
	var v := surface()
	if not is_instance_valid(v) or v.regie == null or v.regie.arret.is_empty() or app.waiting or not bool(live().get("paused", false)): return
	var b: Button = v.regie.between.find_child("MatchBetweenStopResume", true, false)
	if b == null or not b.is_visible_in_tree() or b.disabled: return
	b.pressed.emit()
	await settle(6)
func causerie() -> void:
	var scene: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if scene is Dictionary and not app.waiting: await commande("match_talk_continue", {"key": scene.key, "phase": scene.phase, "skip": true})
func fermer() -> void:
	load(Petite).fermer_derniere(self)
	await settle(8)
	if not bool(live().get("paused", false)): await commande("pause", {"paused": true})
func direct() -> void:
	await commande("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_BM_MONDE"))})
	gabi()
	await commande("begin_match")
	var fin := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < fin and (surface() == null or surface().regie == null):
		await causerie()
		await settle(2)
	if live().get("paused", false): await commande("pause", {"paused": false})
	Engine.time_scale = 16.0
	await taille(Vector2i(960, 540))
	fin = Time.get_ticks_msec() + 700000
	while Time.get_ticks_msec() < fin and int(live().get("minute", 0)) < 34 and not live().get("finished", false):
		await causerie()
		await reprendre_arret()
		await settle(2)
	Engine.time_scale = 1.0
	await jusqua(vue_2d, 240000)
	await commande("pause", {"paused": true})
	dire(await jusqua(vue_2d, 60000), "écran 2D en pause")
	print("BM minute ", live().get("minute"))
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await taille(t)
		await settle(20)
		gabi()
		var v := surface()
		var between: Control = v.regie.between
		await prendre("beau4-direct-ecran")
		var plus: MenuButton = between.plus
		plus.show_popup()
		await settle(12)
		await prendre("beau4-plus-ouvert")
		plus.get_popup().hide()
		await settle(6)
		var j: Dictionary = between.journee_vue if between.journee_vue is Dictionary else {}
		var nous := int(live().get("direct", {}).get("camp", 0))
		v.ouvrir_fiche_club(nous)
		await prendre("beau4-club-nous")
		await fermer()
		v.ouvrir_fiche_club(1 - nous)
		await prendre("beau4-club-adverse")
		await fermer()
		var matchs: Array = j.get("matchs", [])
		if not matchs.is_empty():
			v.ouvrir_fiche_club_id(int(matchs[0].home.id))
			await prendre("beau4-club-autre")
			await fermer()
			for k in mini(2, matchs.size()):
				v.ouvrir_fenetre_match(matchs[k])
				await prendre("beau4-match-autre%d" % k)
				await fermer()
		var reperes: Array = v._montre().get("direct", {}).get("reperes", [])
		var vus := {}
		for r: Dictionary in reperes:
			var cle := "%s-%s" % [r.get("kind"), "nous" if int(r.get("equipe", -1)) == nous else "eux"]
			if vus.has(cle): continue
			vus[cle] = true
			v.ouvrir_fenetre_fait(int(r.i))
			await prendre("beau4-fait-" + cle)
			await fermer()
		v.ouvrir_fenetre_joueur(str(live().lineup[9].id))
		await prendre("beau4-joueur-titulaire")
		await fermer()

# --- après-match --------------------------------------------------------------
func vue_apres() -> Control:
	var v := surface()
	var a: Variant = v.get("apres_match") if v != null else null
	return a if a is Control and is_instance_valid(a) and a.is_visible_in_tree() else null
func tailles_apres(nom: String, modele: Dictionary = {}) -> void:
	for t: Vector2i in [Vector2i(1920, 1080), Vector2i(1440, 900), Vector2i(1280, 720)]:
		await taille(t)
		var a := vue_apres()
		if a == null: print("BM-ALERTE après-match absent"); return
		if not modele.is_empty(): a.update_frame(modele)
		await settle(20)
		for n: Node in a.find_children("*", "Control", true, false):
			if (n is BaseButton or n is Label or n is PanelContainer) and n.is_visible_in_tree() and n.size.x > 1 and not Rect2(Vector2.ZERO, Vector2(t)).grow(1).encloses(n.get_global_rect()): print("BM-ALERTE hors écran ", t, " ", n.name, n.get_global_rect())
		var b := a.find_child("ApresMatchBandeau", true, false) as Control
		var s := a.find_child("ApresMatchValider", true, false) as Control
		print("BM bandeau ", t, " ", b.size, " valider ", s.get_global_rect(), " lignes ", a.find_children("ApresMatchLigne*", "PanelContainer", true, false).size())
		await prendre(nom)
	await taille(Vector2i(1920, 1080))
func apres() -> void:
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	gabi()
	var vus := {}
	for i in 9:
		if vus.has("victoire") and vus.has("defaite"): break
		if not await Flow.prepare_match_day(app, self, dire): break
		var semaine := int(app.model.get("meta", {}).get("week", -1))
		if not await Flow.command_wait(app, self, dire, "auto_lineup"): break
		if not await Flow.command_wait(app, self, dire, "begin_match"): break
		await Flow._skip_scene_talk(app, self, dire)
		if not await Flow.command_wait(app, self, dire, "delegate"): break
		await Flow._skip_scene_talk(app, self, dire)
		await attendre()
		await jusqua(func(): return vue_apres() != null, 60000)
		gabi()
		var a := vue_apres()
		var issue: String = a.issue() if a != null else "inconnu"
		print("BM match ", i, " ", issue)
		if a != null and not vus.has(issue):
			vus[issue] = true
			await tailles_apres("beau4-apres-" + issue)
			if not vus.has("nul"):
				vus["nul"] = true
				var m: Dictionary = app.model.duplicate(true)
				m.live.score = [20, 20]
				m.live.decision = null
				m.live.direct.pourquoi.issue = "nul"
				m.live.direct.recit = {"titre": {"cle": "nul", "texte": "Personne n’a voulu lâcher"}}
				await tailles_apres("beau4-apres-nul", m)
		if not await Flow.command_wait(app, self, dire, "finish_round"): break
		await Flow._skip_scene_talk(app, self, dire)
		await attendre()
		if not await Flow.finish_match_week(app, self, dire, semaine): break
