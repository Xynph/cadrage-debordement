extends SceneTree
## Script jetable (revue des écrans, agent E) : Créer mon club, packs, après-match gagné et perdu, La reprise.
const Flow = preload("../tests/helpers/contextual_flow.gd")
var app: Control
var sortie := OS.get_environment("CD_REVUEE_OUTPUT")
var partie := OS.get_environment("CD_REVUEE_PARTIE")
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("REVUE-ALERTE : ", message)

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

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(nom: String) -> bool:
	var b := noeud(nom) as BaseButton
	if b == null or b.disabled:
		print("REVUE-ALERTE : bouton absent ou fermé ", nom)
		return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func prendre(nom: String) -> void:
	gabi()
	await create_timer(1.2).timeout
	await settle()
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_jpg(sortie.path_join(nom + ".jpg"), .92) == OK:
		prises += 1
		print("REVUE prise ", nom, " route=", app.route)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if partie == "creation": await creation()
	elif partie == "resultats": await resultats()
	elif partie == "reprise": await reprise()
	print("REVUE : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func creation() -> void:
	var Entry: Script = load("res://ui/entry_screens.gd")
	var Porte: Script = load("res://ui/immersive08/creation_porte.gd")
	var Club: Script = load("res://ui/immersive08/creation_club.gd")
	Entry.begin_creation(app)
	await settle()
	await attendre()
	app._render()
	await prendre("creation-1-club")
	# Porte « Créer mon club »
	for n: Node in app.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and (b.text.to_lower().contains("mon club") or str(b.name).contains("Porte")):
			print("REVUE porte ", b.name, " « ", b.text, " »")
	for n: Node in app.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and b.text.to_lower().contains("créer mon club"):
			b.pressed.emit()
			break
	await attendre()
	await prendre("creation-porte-mon-club")
	var teams: Array = app.pack_manager.creation_catalogue()
	var Kit: GDScript = load("res://ui/creation_options/kit.gd")
	var selected: Dictionary = Kit.club_by_id(app, 102)
	if selected.is_empty() and not teams.is_empty(): selected = teams[0]
	Porte.dessiner(app, {"selected": selected})
	await attendre()
	await prendre("monclub-identite")
	for onglet: String in ["blason", "maillots"]:
		await appuyer("ClubCreeOnglet_" + onglet)
		await prendre("monclub-" + onglet)
		await appuyer("ClubCreeAuHasard")
		await prendre("monclub-" + onglet + "-hasard")
	app.management_ui.erase(Entry.CREATION_STEP)
	app._render()
	await attendre()
	app.pack_manager.open("creation")
	await attendre()
	await prendre("packs-creation")

func resultats() -> void:
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	gabi()
	var vus := {}
	for i in 8:
		if vus.size() >= 2 and i >= 3: break
		if not await Flow.prepare_match_day(app, self, dire): break
		var semaine := int(app.model.get("meta", {}).get("week", -1))
		if not await Flow.command_wait(app, self, dire, "auto_lineup"): break
		if not await Flow.command_wait(app, self, dire, "begin_match"): break
		await Flow._skip_scene_talk(app, self, dire)
		if not await Flow.command_wait(app, self, dire, "delegate"): break
		await Flow._skip_scene_talk(app, self, dire)
		await attendre()
		var live: Variant = app.model.get("live")
		var issue := "inconnu"
		if live is Dictionary:
			var score: Array = live.get("score", [0, 0])
			var camp := (live.get("pair", []) as Array).find(app.model.get("club", {}).get("id"))
			if camp >= 0: issue = "nul" if score[0] == score[1] else ("victoire" if score[camp] > score[1 - camp] else "defaite")
		await settle(90)
		if not vus.has(issue):
			vus[issue] = true
			await prendre("apres-match-" + issue)
		print("REVUE match ", i, " ", issue)
		if live is Dictionary:
			if not await Flow.command_wait(app, self, dire, "finish_round"): break
			await Flow._skip_scene_talk(app, self, dire)
		await attendre()
		if i == 0 or issue == "defaite": await prendre("apres-validation-%d-%s" % [i, issue])
		if not await Flow.finish_match_week(app, self, dire, semaine): break

func reprise() -> void:
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	app._navigate("Préparation")
	await attendre()
	await prendre("preparation")
	await appuyer("PreparationReprise")
	for onglet: String in ["date", "amicaux", "stage"]:
		await appuyer("RepriseOnglet_" + onglet)
		await prendre("reprise-" + onglet)
