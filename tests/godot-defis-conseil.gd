extends SceneTree
## Défi du conseil (tuiles chiffres, choix de Léo du 19/12/2026) : Bureau et Club › Vue d'ensemble (ligne dans « Objectifs de la saison »). Défi posé sur un modèle de mi-saison joué par le moteur Node (CD_DEFI_MODELE).
## Contrôles : rien de coupé ni hors écran, textes de 12 px réels au moins, la page du Bureau tient sans défiler, pas de bulle.
const Charte = preload("res://ui/charte.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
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

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

func bureau() -> void:
	app.management_ui.erase("fiche_joueur")
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_DEFI_CAPTURES")
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [dossier, nom])


## Vrais défis produits par le moteur (tests/helpers/defis-conseil-vrais.cjs), un par genre : { genre: entrée du projet, … }.
var vrais: Dictionary = {}

## Pose un défi réel : « en-cours:<genre> » (un des six genres), « tenu » (un redressement tenu puis le classement proposé) ou « plein ».
func poser_defi(etat: String) -> void:
	var vie: Dictionary = app.model.get("clubLife", {})
	var saison := {"proposes": 2, "tenus": 1, "manques": 0}
	if etat.begins_with("en-cours:"):
		vie["defisConseil"] = {"actif": [vrais[etat.get_slice(":", 1)]], "clos": [], "saison": {"proposes": 1, "tenus": 0, "manques": 0}}
	else:
		var tenu: Dictionary = (vrais["redressement"] as Dictionary).duplicate(true)
		tenu["etat"] = "tenu"
		tenu.erase("tuiles")
		tenu["echeance"] = int((vrais["classement"] as Dictionary).get("debut", 0)) - 1
		vie["defisConseil"] = {"actif": [vrais["classement"]], "clos": [tenu], "saison": saison}
	app.model["clubLife"] = vie

func verifier(nom: String, racine: Control) -> void:
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	var coupes: Array[String] = []
	for nd: Node in racine.find_children("*", "Label", true, false):
		var l := nd as Label
		if l.text.strip_edges().is_empty() or not l.is_visible_in_tree(): continue
		var px := l.get_theme_font_size("font_size") * l.get_global_transform_with_canvas().get_scale().y
		if px < 11.9: coupes.append("« %s » %.1f px" % [l.text, px])
		var police: Font = l.get_theme_font("font")
		if police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.0 and l.name.begins_with("OfficeDefi"): coupes.append("« %s » coupé" % l.text)
	check(coupes.is_empty(), "%s : textes lisibles et entiers %s" % [nom, str(coupes.slice(0, 5))])
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : la page tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	for b: Node in racine.find_children("OfficeDefi*", "Button", true, false):
		check((b as Button).tooltip_text.is_empty(), "%s : pas de bulle au survol" % nom)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	check(app._command("new_career", {"club": 0, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	var chemin := OS.get_environment("CD_DEFI_MODELE")
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	check(lu is Dictionary, "Modèle de mi-saison lu")
	if not lu is Dictionary:
		quit(1)
		return
	var lu_vrais: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_DEFI_VRAIS")))
	check(lu_vrais is Dictionary and (lu_vrais as Dictionary).size() == 6, "Six vrais défis du moteur lus")
	if not lu_vrais is Dictionary:
		quit(1)
		return
	vrais = lu_vrais
	app.model = lu
	await ContextualFlow.settle_club_meetings(app, self, check)
	load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	for etat: String in ["en-cours:redressement", "en-cours:derby", "en-cours:infirmerie", "en-cours:tresorerie", "en-cours:jeunes", "en-cours:classement", "tenu", "vide"]:
		app.model = (lu as Dictionary).duplicate(true)
		if etat != "vide": poser_defi(etat)
		else: app.model.clubLife["defisConseil"] = {"actif": [], "clos": [], "saison": {"proposes": 0, "tenus": 0, "manques": 0}}
		for taille: Vector2i in TAILLES:
			root.size = taille
			await settle()
			var nom := "%s-%dx%d" % [etat.replace(":", "-"), taille.x, taille.y]
			await bureau()
			print("DEFI ", nom, " defi=", app.find_child("OfficeDefi", true, false) != null)
			# À 720 p le classement garde toute la ligue : le bandeau s'efface (le défi reste au Club › Conseil, vérifié plus bas).
			var petite := taille.y < 1000
			check(petite or (app.find_child("OfficeDefi", true, false) != null) == (etat != "vide"), "%s : carte du défi présente sauf sans défi" % nom)
			if etat == "vide": check(app.find_child("OfficeDefi", true, false) == null, "%s : aucune carte sans défi" % nom)
			verifier(nom, app.body_scroll)
			if etat.begins_with("en-cours:") and not petite:
				for k in 3:
					var val := app.find_child("OfficeDefiValeur%d" % k, true, false) as Label
					check(val != null and not val.text.is_empty(), "%s : tuile %d renseignée" % [nom, k])
					if val != null: check(val.size.x >= val.get_theme_font("font").get_string_size(val.text, HORIZONTAL_ALIGNMENT_LEFT, -1, val.get_theme_font_size("font_size")).x - 1.0, "%s : tuile %d « %s » entière" % [nom, k, val.text])
			await capture(nom)
			if etat != "vide" and etat != "tenu":
				app.management_ui.erase("club_page")
				app.management_ui["immersive08_club_tab"] = "overview"
				app._navigate("Club")
				await settle()
				await capture("conseil-%s-%dx%d" % [etat.replace(":", "-"), taille.x, taille.y])
	print("DEFI CONSEIL : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
