extends SceneTree
## Une seule note, jamais deux (décision de Léo du 04/12/2026 : « c'est pas grave si le staff connait mal le joueur c'est
## normal »). Carrière Monde réelle en qualités « En fourchette » (staff qui connaît mal nos joueurs les premières
## semaines), préparée par tests/godot-une-seule-note.cjs, vrai moteur, vrai Godot :
##  - Effectif, Composition, fiche joueur, mini-fiche, carte joueur, recherche ciblée (joueurs d'autres clubs observés par nos recruteurs) :
##    aucune pastille en deux moitiés, aucune note « B/B+ » (méta ou texte), des lettres bien présentes ;
##  - même lettre partout : pour chaque joueur, la lettre du résumé (tris, textes) = celle de la pastille du Niveau,
##    Potentiel jamais sous le Niveau montré ;
##  - tris sur la lettre affichée : la valeur de tri d'un Niveau ou d'un Potentiel est un rang de lettre entier.
const C = preload("res://ui/immersive08/components.gd")
var Notation: Script = load("res://ui/notation_staff.gd")
var Carte: Script = load("res://ui/carte_joueur_survol.gd")
var MiniFiche: Script = load("res://ui/immersive08/mini_fiche.gd")
var app: Control
var echecs: Array[String] = []
var controles := 0
var double_re := RegEx.create_from_string("^[A-ES][+-]?\\s*/\\s*[A-ES][+-]?$")
## Captures (affichage graphique seulement, CD_NOTE_OUTPUT) : écrans principaux à 1280 × 720 et 2560 × 1440.
var sortie := OS.get_environment("CD_NOTE_OUTPUT")

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre(commande: String) -> void:
	await poser(2)
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, commande + " : réponse du vrai moteur " + str(app.last_error))
	if app.timer: app.timer.stop()
	await poser(10)

## Aucune note double dans `racine` : ni pastille en deux moitiés (méta « incertaine »), ni méta ou texte « B/B+ ».
func sans_double(racine: Node, ecran: String) -> void:
	var lettres := 0
	var doubles: Array[String] = []
	for n: Node in [racine] + racine.find_children("*", "", true, false):
		if not n is CanvasItem or not (n as CanvasItem).is_visible_in_tree(): continue
		if n.has_meta("incertaine"): doubles.append("%s (pastille en deux moitiés « %s »)" % [n.name, str(n.get_meta("lettre", ""))])
		if n.has_meta("lettre"):
			var l := str(n.get_meta("lettre", ""))
			if l in Notation.LETTRES: lettres += 1
			elif double_re.search(l) != null: doubles.append("%s (« %s »)" % [n.name, l])
		if n is Label and double_re.search((n as Label).text.strip_edges()) != null: doubles.append("%s (texte « %s »)" % [n.name, (n as Label).text])
	verifier(lettres > 0, "%s : des notes en lettre à l'écran" % ecran)
	verifier(doubles.is_empty(), "%s : %d note(s) double(s), jamais deux notes : %s" % [ecran, doubles.size(), ", ".join(doubles.slice(0, 6))])
	print("NOTE_UNIQUE %s : %d lettres, %d doubles" % [ecran, lettres, doubles.size()])

## Joueurs des autres clubs que le staff a observés (knowledge.stage « observed » ou « deep »), où qu'ils soient dans
## le modèle (marché, rapports, listes), une fois chacun.
func observes_de_loin(v: Variant, vus: Dictionary) -> Array:
	var trouves: Array = []
	if v is Dictionary:
		var k: Variant = v.get("knowledge")
		if k is Dictionary and str(k.get("stage", "")) in ["observed", "deep"] and v.get("id") != null and not vus.has(str(v.id)):
			vus[str(v.id)] = true
			trouves.append(v)
		for x: Variant in (v as Dictionary).values(): trouves.append_array(observes_de_loin(x, vus))
	elif v is Array:
		for x: Variant in v: trouves.append_array(observes_de_loin(x, vus))
	return trouves

func capture(nom: String, v: Vector2i) -> void:
	await poser(12)
	await RenderingServer.frame_post_draw
	var chemin := sortie.path_join("%s-%dx%d.png" % [nom, v.x, v.y])
	root.get_texture().get_image().save_png(chemin)
	print("NOTE_UNIQUE_CAPTURE ", chemin)

func captures(joueur: String) -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = v
		DisplayServer.window_set_size(v)
		await poser(12)
		app._navigate("Effectif")
		await capture("effectif", v)
		app._navigate("Composition")
		await capture("composition", v)
		app.navigation_controller.open_entity({"kind": "player", "id": joueur})
		await capture("fiche-joueur", v)
		await ouvrir_recherche()
		await capture("recherche-ciblee-observes", v)

func ouvrir_recherche() -> void:
	load("res://ui/immersive08/recherche_ciblee.gd").demander(app, "Centre")
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement")
	await poser(24)

## Même lettre partout, tris sur la lettre : pour tous nos joueurs et ceux de l'autre club affiché.
func coherence(joueurs: Array, notre: bool, groupe: String, minimum := 10) -> void:
	var vus := 0
	var ecarts: Array[String] = []
	for p: Variant in joueurs:
		if not p is Dictionary: continue
		var ln: Dictionary = Notation.lettre_niveau(app.model, p, notre)
		if int(ln.bas) < 0: continue
		vus += 1
		var r: Dictionary = Notation.resume(app.model, p, notre)
		if int(ln.bas) != int(ln.haut): ecarts.append("%s : deux lettres %s" % [str(p.get("name", "")), Notation.texte_note(ln)])
		if int(r.niveau) != int(ln.bas): ecarts.append("%s : résumé %s ≠ pastille %s" % [str(p.get("name", "")), Notation.texte_lettre(int(r.niveau)), Notation.texte_note(ln)])
		if int(r.potentiel) >= 0 and int(r.potentiel) < int(r.niveau): ecarts.append("%s : Potentiel %s sous le Niveau %s" % [str(p.get("name", "")), Notation.texte_lettre(int(r.potentiel)), Notation.texte_lettre(int(r.niveau))])
		for champ: String in ["rating", "potential"]:
			var t: Variant = Notation.tri_champ(p, champ, notre, app.model)
			if t != null and absf(float(t) - roundf(float(t))) > 0.001: ecarts.append("%s : tri %s sur un demi-rang %.1f" % [str(p.get("name", "")), champ, float(t)])
	verifier(vus >= minimum, "%s : notes connues pour au moins %d joueurs (%d)" % [groupe, minimum, vus])
	verifier(ecarts.is_empty(), "%s : même lettre partout, tri sur la lettre (%d écarts) : %s" % [groupe, ecarts.size(), " ; ".join(ecarts.slice(0, 6))])

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(Vector2i(1920, 1080))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre("ouverture")
	if is_instance_valid(app.coach): app.coach.close()
	var joueur := str((app.model.squad as Array)[0].id)
	coherence(app.model.squad, true, "Notre effectif")
	app._navigate("Effectif")
	await poser(16)
	sans_double(app.root_content, "Effectif")
	app._navigate("Composition")
	await poser(16)
	sans_double(app.root_content, "Composition")
	var ancre := app.root_content.find_child("TacticsPitch", true, false) as Control
	if ancre == null: ancre = app.root_content
	var carte: Control = Carte.montrer(app, joueur, "squad", ancre)
	await poser(4)
	if carte != null: sans_double(carte, "Carte joueur")
	Carte.cacher(app)
	var mini: Control = MiniFiche.montrer(app, joueur, "squad", ancre)
	await poser(4)
	if mini != null: sans_double(mini, "Mini-fiche")
	MiniFiche.cacher(app)
	await poser(2)
	app.navigation_controller.open_entity({"kind": "player", "id": joueur})
	await poser(16)
	sans_double(app.root_content, "Fiche joueur")
	# Joueurs des autres clubs observés de loin par nos recruteurs (mission lancée par le .cjs) : lettre unique partout,
	# et leur liste à l'écran sans note double.
	var observes := observes_de_loin(app.model, {})
	coherence(observes, false, "Joueurs observés de loin (%d)" % observes.size(), 3)
	# Leur liste à l'écran : la recherche ciblée du Recrutement, au poste cherché par nos recruteurs (centre).
	await ouvrir_recherche()
	var recherche := app.find_child("RechercheTerrain", true, false) as Control
	verifier(recherche != null and recherche.is_visible_in_tree(), "recherche ciblée ouverte")
	# Fenêtre de la recherche (terrain, critères, liste des pistes) : fond parent du terrain.
	if recherche != null: sans_double(recherche.get_parent(), "Recherche ciblée (joueurs observés)")
	if sortie != "" and DisplayServer.get_name() != "headless": await captures(joueur)
	print("NOTE_UNIQUE_RAPPORT ", JSON.stringify({"controles": controles, "echecs": echecs}))
	quit(0 if echecs.is_empty() else 1)
