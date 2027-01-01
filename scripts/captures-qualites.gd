extends SceneTree
## Captures des écrans qui montrent les qualités d'un joueur jamais observé (scripts/captures-qualites.cjs). Outil à la demande.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_QUALITES_OUTPUT")
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("QUALITES-ALERTE : ", message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(nom: String) -> bool:
	var b := noeud(nom) as BaseButton
	if b == null or b.disabled:
		print("QUALITES-ALERTE : bouton absent ou fermé ", nom)
		return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func echap() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e, true)
	await settle()

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	# Premiers pas masqués : le spot de Gabi assombrit l'écran photographié.
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func tailler(t: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	root.size = t
	await settle(12)

func petits(nom: String, racine: Node) -> void:
	var vus := {}
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is LineEdit): continue
		var texte := str(c.get("text")).strip_edges()
		if texte.is_empty(): continue
		var reel := c.get_theme_font_size("font_size") * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < 11.95: vus["%s « %s » %.1f" % [c.name, texte.left(30), reel]] = true
	if not vus.is_empty(): print("QUALITES-PETIT [", nom, " ", root.size, "] ", vus.keys().slice(0, 6))

func prendre(nom: String) -> void:
	gabi()
	await settle(14)
	petits(nom, root)
	if DisplayServer.get_name() == "headless": return
	# Rendu logiciel : seules les images enregistrées sont dessinées (deux fois : textes et polices de la page neuve).
	for passe in 2: RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .92) == OK: prises += 1

## `ouvrir` rejoué à chaque taille : aucune page gardée d'une taille à l'autre.
func planche(nom: String, ouvrir: Callable) -> void:
	for t: Vector2i in TAILLES:
		await tailler(t)
		await ouvrir.call()
		await attendre()
		await prendre(nom)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	gabi()
	var suffixe := "avant" if OS.get_environment("CD_HARNAIS_QUALITES_CACHEES") == "0" else "apres"
	var Pages: Script = load("res://ui/immersive08/recruitment_pages.gd")
	var vendeurs: Array = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", [])
	var pistes: Array = app.model.get("market", [])
	if vendeurs.is_empty() or pistes.is_empty():
		print("QUALITES-ALERTE : aucune piste")
		quit(1)
		return
	var vendeur := str(vendeurs[0].get("playerId", vendeurs[0].get("id", "")))
	var piste := str(pistes[0].id)
	var notre := str(app.model.squad[0].id)
	await planche("liste-" + suffixe, func():
		app.management_ui.market["immersive_tab"] = 1
		app._navigate("Recrutement"))
	await planche("dossier-" + suffixe, func():
		app._navigate("Recrutement")
		await attendre()
		if not Pages.ouvrir_dossier(app, "interclub", vendeur): print("QUALITES-ALERTE : dossier refusé"))
	await planche("dossier-qualites-" + suffixe, func():
		app._navigate("Recrutement")
		await attendre()
		Pages.ouvrir_dossier(app, "interclub", vendeur)
		await attendre()
		var onglets := app.find_child("ProspectProfileTabs", true, false) as TabContainer
		for i in onglets.get_tab_count() if onglets != null else 0:
			if onglets.get_tab_control(i).name == "Qualités": onglets.current_tab = i)
	await planche("fiche-" + suffixe, func(): app.navigation_controller.open_entity({"kind": "market", "id": piste}))
	await planche("rapport-" + suffixe, func():
		app._navigate("Recrutement")
		await attendre()
		Pages.ouvrir(app, "recruteur", {"player_id": piste}))
	await planche("comparateur-" + suffixe, func():
		app.management_ui.compare.assign([notre, vendeur])
		app._navigate(load("res://ui/immersive08/comparateur_canvas.gd").ROUTE))
	print("QUALITES : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)
