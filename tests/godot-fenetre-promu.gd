extends SceneTree
## Été de la montée du club du manager (profil préparé par tests/godot-fenetre-promu.cjs, vrai moteur) : courrier du directeur
## sportif, date de fin au Recrutement et au marché entre clubs, offre avec arrivée immédiate, achats confiés dans Staff ›
## Responsabilités ; textes entiers à 1280×720 et 1920×1080.
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_PROMU_OUTPUT")
var attendu: Dictionary = JSON.parse_string(OS.get_environment("CD_PROMU_ATTENDU"))
var echecs: Array[String] = []
var textes: Array[String] = []
var controles := 0

func _initialize() -> void:
	create_timer(420.0).timeout.connect(func(): quit(2))
	call_deferred("executer")

func verifier(ok: bool, message: String) -> bool:
	controles += 1
	if not ok: echecs.append(message)
	return ok

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du moteur : " + str(app.last_error))
	await poser(12)

func trouver(nom: String) -> Control:
	for c: Node in app.find_children(nom, "Control", true, false):
		if (c as Control).is_visible_in_tree() and not c.is_queued_for_deletion(): return c as Control
	return null

## Ouvre l'écran à chaque taille ; chaque bloc nommé est là, dans la fenêtre, avec le texte voulu écrit en entier.
func ecran(capture: String, ouvrir: Callable, blocs: Dictionary) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser(6)
		await ouvrir.call()
		await attendre_moteur()
		await poser(24)
		var suffixe := " (%s à %d)" % [capture, taille.x]
		for nom: String in blocs:
			var c := trouver(nom)
			if not verifier(c != null, nom + " affiché" + suffixe): continue
			var labels: Array = [c] if c is Label else c.find_children("*", "Label", true, false)
			var vu := ""
			for l: Label in labels:
				vu += l.text + " | "
				if l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF or not l.is_visible_in_tree(): continue
				var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
				verifier(l.get_theme_font_size("font_size") >= 12, "texte lisible%s : « %s »" % [suffixe, l.text])
			textes.append("%s%s : %s" % [nom, suffixe, vu])
			verifier(str(blocs[nom]).is_empty() or vu.contains(str(blocs[nom])), "%s dit « %s »%s : %s" % [nom, blocs[nom], suffixe, vu])
			verifier(Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0).encloses(c.get_global_rect()), "%s dans la fenêtre%s" % [nom, suffixe])
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			await poser(40)
			verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [capture, taille.x, taille.y])) == OK, "capture" + suffixe)

func ouvrir_responsabilites() -> void:
	app._navigate("Staff")
	await poser(16)
	await attendre_moteur()
	var onglet := trouver("StaffVue_responsabilites") as BaseButton
	if verifier(onglet != null, "onglet Responsabilités"): onglet.pressed.emit()

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
	var date := str(attendu.date)
	await ecran("1-courrier", func(): load("res://ui/action_obligatoire.gd").ouvrir_courrier(app, str(attendu.mail)), {})
	var corps := ""
	for n: Node in app.find_children("*", "Control", true, false):
		if n is Label: corps += (n as Label).text + "\n"
		elif n is RichTextLabel: corps += (n as RichTextLabel).get_parsed_text() + "\n"
	verifier(corps.contains(str(attendu.jusqua)) and corps.contains("Budget de transferts"), "courrier lu : date de fin et budget")
	verifier(not corps.contains("{") and not corps.contains("null"), "courrier sans variable vide")
	await ecran("2-recrutement", func(): app._navigate("Recrutement"), {"BaseMarcheClubs": "Jusqu’au " + date})
	await ecran("3-marche", func(): Pages.ouvrir(app, "interclub"), {"InterclubWindow": "Achats ouverts jusqu’au " + date})
	await ecran("4-offre", func(): T.ouvrir(app, "offre_club", {"player_id": str(attendu.joueur), "seller_id": int(attendu.vendeur)}), {})
	var immediate := app.find_children("*", "Label", true, false).any(func(l: Label): return l.is_visible_in_tree() and l.text == "Arrivée immédiate")
	verifier(immediate, "offre : arrivée immédiate")
	var periode := app.find_children("*", "Label", true, false).filter(func(l: Label): return l.is_visible_in_tree()).map(func(l: Label): return l.text)
	verifier("Ouverts" in periode and ("jusqu’au " + date) in periode and not "Fermés" in periode, "offre : transferts ouverts jusqu’à la date")
	await ecran("5-responsabilites", ouvrir_responsabilites, {})
	await poser(20)
	var taches: Array = load("res://ui/immersive08/staff_responsabilites.gd").taches(app)
	var cles: Array = taches.map(func(t: Dictionary): return t.cle)
	verifier("achats" in cles, "« Achats après la montée » proposé : " + str(cles))
	var choix := trouver("RespChoix_achats")
	verifier(choix != null, "ligne « Achats après la montée » à l'écran")
	var filtre := trouver("RespFiltre_recrutement") as BaseButton
	if filtre != null:
		filtre.pressed.emit()
		await poser(30)
		choix = trouver("RespChoix_achats")
	if DisplayServer.get_name() != "headless" and not sortie.is_empty(): root.get_texture().get_image().save_png(sortie.path_join("6-achats-confies-avant.png"))
	if choix != null:
		for b: Node in choix.find_children("Resp_*", "Button", true, false):
			if (b as Button).text == "Staff": (b as Button).pressed.emit()
		await attendre_moteur()
		verifier(app.model.get("clubLife", {}).get("interclubMarket", {}).get("window", {}).get("promoted", {}).get("delegated", false) == true, "un clic confie les achats")
	print("FENETRE_PROMU " + JSON.stringify({"controls": controles, "failures": echecs, "textes": textes}))
	app._close(0 if echecs.is_empty() else 1)
