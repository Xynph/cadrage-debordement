extends SceneTree
## Captures des écrans qui montrent les attributs d'un joueur jamais observé (scripts/captures-attributs-visibles.cjs). Outil à la demande.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_VISIBLES_OUTPUT")
var prises := 0

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("VISIBLES-ALERTE : ", message)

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
		print("VISIBLES-ALERTE : bouton absent ou fermé ", nom)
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
	if not vus.is_empty(): print("VISIBLES-PETIT [", nom, " ", root.size, "] ", vus.keys().slice(0, 6))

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
	var flou := OS.get_environment("CD_VISIBLES_MODE") == "fourchette"
	var veille := OS.get_environment("CD_VISIBLES_MODE") == "veille"
	var creation := {"mode": "world-champ", "club": 102, "start": "veille" if veille else "premiers-clubs"}
	if flou: creation.qualites = "fourchette"
	await Flow.command_wait(app, self, dire, "new_career", creation)
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	gabi()
	if veille:
		await avant_match()
		return
	var prefixe := "visibles-fourchette-" if flou else "visibles-"
	var Pages: Script = load("res://ui/immersive08/recruitment_pages.gd")
	var vendeurs: Array = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", [])
	var pistes: Array = app.model.get("market", [])
	var releve: Array = app.model.get("clubLife", {}).get("regenScouting", {}).get("candidates", [])
	if vendeurs.is_empty() or pistes.is_empty() or releve.is_empty():
		print("VISIBLES-ALERTE : aucune piste")
		quit(1)
		return
	var vendeur := str(vendeurs[0].get("playerId", vendeurs[0].get("id", "")))
	var piste := str(pistes[0].id)
	var jeune := str(releve[0].get("playerId", releve[0].get("id", "")))
	var notre := str(app.model.squad[0].id)
	await planche(prefixe + "liste", func():
		app.management_ui.market["immersive_tab"] = 1
		app._navigate("Recrutement"))
	await planche(prefixe + "fiche", func(): app.navigation_controller.open_entity({"kind": "market", "id": piste}))
	controler("fiche", "PlayerDetailedAttribute_*", flou)
	await planche(prefixe + "dossier", func(): await dossier(Pages, "interclub", vendeur, ""))
	controler("dossier", "ProspectAttribute_*", flou)
	await planche(prefixe + "releve", func(): await dossier(Pages, "regen-candidates", jeune, ""))
	controler("relève", "ProspectAttribute_*", flou)
	await planche(prefixe + "releve-observation", func(): await dossier(Pages, "regen-candidates", jeune, "Observation"))
	await planche(prefixe + "releve-qualites", func(): await dossier(Pages, "regen-candidates", jeune, "Qualités"))
	await planche(prefixe + "rapport", func():
		app._navigate("Recrutement")
		await attendre()
		Pages.ouvrir(app, "recruteur", {"player_id": piste}))
	await planche(prefixe + "comparateur", func():
		app.management_ui.compare.assign([notre, vendeur])
		app._navigate(load("res://ui/immersive08/comparateur_canvas.gd").ROUTE))
	await planche(prefixe + "survol", func():
		app._navigate("Recrutement")
		await attendre()
		if load("res://ui/carte_joueur_survol.gd").montrer(app, piste, "market", app.root_content) == null: print("VISIBLES-ALERTE : carte refusée"))
	print("VISIBLES : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

## Avant-match : mini-fiche d'un adversaire à surveiller, ouverte comme le joueur, par le (i) à droite de son nom.
func avant_match() -> void:
	await planche("visibles-adversaire", func():
		app._navigate("Bureau")
		await attendre()
		app._navigate("Match")
		await attendre()
		for info: Node in app.find_children("CarteJoueurInfo_adverse_*", "", true, false):
			if not (info as Control).is_visible_in_tree(): continue
			(info as Control).mouse_entered.emit()
			await create_timer(.8).timeout
			break
		if app.find_children("MiniFicheAttribut_*", "Label", true, false).size() != 36: print("VISIBLES-ALERTE : mini-fiche adverse sans ses 36 attributs"))
	print("VISIBLES : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func dossier(pages: Script, source: String, id: String, onglet: String) -> void:
	app._navigate("Recrutement")
	await attendre()
	if not pages.ouvrir_dossier(app, source, id): print("VISIBLES-ALERTE : dossier refusé ", source)
	await attendre()
	var onglets := app.find_child("ProspectProfileTabs", true, false) as TabContainer
	for i in onglets.get_tab_count() if onglets != null else 0:
		if onglets.get_tab_control(i).name == onglet: onglets.current_tab = i

## Les 36 attributs sont écrits en chiffres, ou en fourchettes avec l'option : jamais « ? » ni « — ».
func controler(nom: String, motif: String, flou: bool) -> void:
	var valeurs := app.find_children(motif, "Label", true, false)
	var justes := valeurs.filter(func(l: Label) -> bool: return l.text.contains("-") if flou else l.text.is_valid_int())
	if valeurs.size() != 36 or justes.size() != 36: print("VISIBLES-ALERTE : ", nom, " ", justes.size(), " attributs sur ", valeurs.size())
