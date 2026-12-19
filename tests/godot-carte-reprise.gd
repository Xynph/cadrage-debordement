extends SceneTree
## Carte de reprise de l'Accueil : lue sur le modèle déjà chargé (aucune lecture lourde), quelques lignes courtes, aucune phrase,
## un seul aplat doré (« Reprendre »), rien de coupé ni sous 11 px réels de 1280×720 à 2560×1440, profil intact après la lecture.
## Phase « reprise » : copie d'un profil réel (match joué par le vrai moteur). Phase « neuve » : rien à résumer.
## CD_REPRISE_ATTENDU=<json> ; CD_CARTE_CAPTURES=<dossier> ; CD_REPRISE_VARIANTE=lignes|pastilles|ruban.
const Charte = preload("res://ui/charte.gd")
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

func accueil() -> void:
	app.management_ui.erase("fiche_joueur")
	app._navigate("Accueil")
	await settle()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_CARTE_CAPTURES")
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [dossier, nom])

func carte() -> Control:
	return app.find_child("EntryResumeCard", true, false) as Control

func profil_octets() -> PackedByteArray:
	var base := OS.get_environment("CD_GODOT_DATA_DIR")
	for chemin: String in [base.path_join("donnees.json"), base.path_join("PrototypeGodot").path_join("donnees.json")]:
		if FileAccess.file_exists(chemin): return FileAccess.get_file_as_bytes(chemin)
	return PackedByteArray()

func textes() -> Array[String]:
	var liste: Array[String] = []
	if carte() == null: return liste
	for n: Node in carte().find_children("*", "Label", true, false): liste.append((n as Label).text)
	for n: Node in carte().find_children("*", "Button", true, false): liste.append((n as Button).text)
	return liste

func controles(nom: String) -> void:
	await accueil()
	var c := carte()
	check(c != null, "%s : la carte est affichée" % nom)
	if c == null: return
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	check(fenetre.encloses(c.get_global_rect()), "%s : carte entière dans l'écran %s / %s" % [nom, c.get_global_rect(), fenetre])
	var reprendre := app.find_child("EntryResume", true, false) as Control
	check(reprendre != null and fenetre.encloses(reprendre.get_global_rect()), "%s : « Reprendre » entier et visible" % nom)
	check(reprendre != null and not c.get_global_rect().intersects(reprendre.get_global_rect().grow(-2.0)), "%s : la carte ne recouvre pas « Reprendre »" % nom)
	var defauts: Array[String] = []
	for n: Node in c.find_children("*", "Label", true, false):
		var t := n as Label
		if t.text.strip_edges().is_empty(): continue
		var px := t.get_theme_font_size("font_size") * t.get_global_transform_with_canvas().get_scale().y
		if px < 10.9: defauts.append("« %s » %.1f px" % [t.text, px])
		if not c.get_global_rect().grow(1.0).encloses(t.get_global_rect()): defauts.append("« %s » hors de la carte" % t.text)
	for n: Node in c.find_children("*", "Button", true, false):
		var b := n as Button
		var police: Font = b.get_theme_font("font")
		var px := b.get_theme_font_size("font_size") * b.get_global_transform_with_canvas().get_scale().y
		if px < 10.9: defauts.append("« %s » %.1f px" % [b.text, px])
		for ligne_texte: String in b.text.split("\n"):
			if police.get_string_size(ligne_texte, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x > b.size.x + 1.0: defauts.append("« %s » coupé" % ligne_texte)
		check(b.tooltip_text.is_empty(), "%s : pas de bulle au survol" % nom)
	check(defauts.is_empty(), "%s : rien de coupé ni sous 11 px %s" % [nom, str(defauts.slice(0, 5))])
	# Un seul aplat doré par écran : « Reprendre » ; la carte n'en porte aucun.
	for n: Node in c.find_children("*", "Panel", true, false):
		var sb := (n as Panel).get_theme_stylebox("panel")
		if sb is StyleBoxFlat: check(not (sb as StyleBoxFlat).bg_color.is_equal_approx(Charte.OR), "%s : aucun aplat doré dans la carte" % nom)
	var cadre := c as PanelContainer
	check((cadre.get_theme_stylebox("panel") as StyleBoxFlat).bg_color != Charte.OR, "%s : fond de carte non doré" % nom)

func par_tailles(nom: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await controles("%s %dx%d" % [nom, taille.x, taille.y])
		await capture("carte-%s-%s-%dx%d" % [OS.get_environment("CD_REPRISE_VARIANTE"), nom, taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	await settle()

func ouvrir_app() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED

func fin() -> void:
	print("CARTE-REPRISE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	await ouvrir_app()
	if OS.get_environment("CD_CARTE_PHASE") == "reprise": await reprise()
	else: await neuve()
	await fin()

## Carrière neuve : aucun match joué, aucun courrier à traiter => pas de carte vide ; si seulement des échéances, jamais de « null ».
func neuve() -> void:
	check(app._command("new_career", {"club": 29, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	var r := Carte.resume(app)
	check(r.dernier.is_empty(), "Carrière neuve : pas de dernier match")
	await accueil()
	var tous := " | ".join(textes())
	print("CARTE-REPRISE neuve : ", tous)
	check(not "null" in tous.to_lower() and not "nan" in tous.to_lower(), "Carrière neuve : aucune donnée absente écrite")
	check(not "DERNIER MATCH" in tous, "Carrière neuve : pas de ligne « dernier match »")

func reprise() -> void:
	var attendu: Variant = JSON.parse_string(OS.get_environment("CD_REPRISE_ATTENDU"))
	check(attendu is Dictionary, "Dernier résultat attendu fourni")
	if not attendu is Dictionary: return
	check(app._has_career(), "La carrière existante est reprise")
	var avant := profil_octets()
	check(avant.size() > 0, "Profil copié lisible")
	# Lecture du résumé : cadrée, chronométrée, sur le modèle déjà chargé.
	var debut := Time.get_ticks_usec()
	var r := Carte.resume(app)
	var mesure := (Time.get_ticks_usec() - debut) / 1000.0
	print("CARTE-REPRISE lecture du résumé : %.2f ms" % mesure)
	check(mesure < 50.0, "Lecture du résumé sous 50 ms (%.2f ms)" % mesure)
	check(str(r.dernier.get("adversaire")) == str(attendu.adversaire) and str(r.dernier.get("score")) == str(attendu.score), "Dernier match = match joué (%s / %s)" % [str(r.dernier), str(attendu)])
	check(not r.prochain.is_empty() and not str(r.prochain.adversaire).is_empty(), "Prochain match nommé (%s)" % str(r.prochain))
	var ouvert: bool = int(app.model.club.get("rank", 0)) > 0 and load("res://ui/immersive08/projection.gd").standings_open(app.model.club)
	check(r.classement.is_empty() != ouvert, "Classement lu quand le classement est ouvert, absent sinon (%s)" % str(r.classement))
	var n := Carte.attente_texte(r.attente)
	check(not "null" in n.to_lower(), "Compteurs sans valeur absente (« %s »)" % n)
	# Aucun champ de défi tant que le modèle n'en porte pas ; avec le champ optionnel, la ligne apparaît.
	check(r.defi.is_empty(), "Sans défi du conseil dans le modèle : pas de ligne défi")
	var avec: Dictionary = app.model.duplicate(true)
	avec.meta["defiConseil"] = {"titre": "Défi A", "avancement": "2 sur 3"}
	var sauve: Dictionary = app.model
	app.model = avec
	check(Carte.resume(app).defi.get("titre") == "Défi A", "Défi du conseil : champ optionnel lu quand présent")
	app.model = sauve
	await par_tailles("reprise")
	var tous := " | ".join(textes())
	print("CARTE-REPRISE reprise : ", tous)
	check(str(attendu.adversaire) in tous and str(attendu.score) in tous, "La carte porte le dernier match (« %s »)" % tous)
	check(not RegEx.create_from_string("\\b(semi|final|league|pool|quarter)\\b").search(tous), "Aucun identifiant brut (« %s »)" % tous)
	# Rien d'écrit : le profil est identique octet pour octet après lecture et affichage.
	check(profil_octets() == avant, "Profil identique après la lecture (carrière non modifiée)")
