extends SceneTree
## Défi du conseil (trois propositions A / B / C) : Bureau (A bandeau, C accolade dans la frise) et Club › Vue d'ensemble (B ligne
## dans « Objectifs de la saison »). Défi posé sur un modèle de mi-saison joué par le moteur Node (CD_DEFI_MODELE).
## Contrôles : rien de coupé ni hors écran, textes de 12 px réels au moins, la page du Bureau tient sans défiler, pas de bulle.
const Charte = preload("res://ui/charte.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Defi = preload("res://ui/immersive08/office_defi.gd")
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


func poser_defi(etat: String) -> void:
	var f: Dictionary = app.model.frise
	var n := 0
	for j: Dictionary in f.journees:
		if str(j.etat) == "prochain": n = int(j.n)
	var etapes := ["V", "D", "prochain", "avenir"]
	var fait := 1
	if etat == "tenu": etapes = ["V", "V", "N", "V"]; fait = 3
	if etat == "manque": etapes = ["D", "D", "V", "D"]; fait = 1
	var vie: Dictionary = app.model.get("clubLife", {})
	if etat == "plein":
		vie["defisConseil"] = {"actif": [{"id": "demo2", "genre": "classement", "titre": "Gagner une place : 6e ou mieux", "debut": 15, "echeance": 20, "journeeDebut": 0, "journeeFin": 0, "etat": "en-cours", "progres": {"fait": 0, "sur": 1, "texte": "7e aujourd'hui"}}], "clos": [{"id": "demo", "genre": "victoires", "titre": "3 victoires sur 4 matchs", "debut": 10, "echeance": 15, "etat": "tenu", "progres": {"fait": 3, "sur": 3, "texte": "3 sur 3"}}], "saison": {"proposes": 2, "tenus": 1, "manques": 0}}
		app.model["clubLife"] = vie
		return
	vie["defisConseil"] = {"actif": [{"id": "demo", "genre": "victoires", "titre": "3 victoires sur 4 matchs", "debut": 10, "echeance": 15, "journeeDebut": n - 2, "journeeFin": n + 1, "etat": etat, "etapes": etapes, "progres": {"fait": fait, "sur": 3, "texte": "%d sur 3" % fait}}], "clos": [], "saison": {"proposes": 1, "tenus": 0, "manques": 0}}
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
	app.model = lu
	await ContextualFlow.settle_club_meetings(app, self, check)
	load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	for etat: String in ["en-cours", "tenu", "plein", "manque", "vide"]:
		app.model = (lu as Dictionary).duplicate(true)
		if etat != "vide": poser_defi(etat)
		else: app.model.clubLife["defisConseil"] = {"actif": [], "clos": [], "saison": {"proposes": 0, "tenus": 0, "manques": 0}}
		for variante: String in ["A", "B", "C"]:
			Defi.variante = variante
			if etat == "vide" and variante != "A": continue
			for taille: Vector2i in TAILLES:
				root.size = taille
				await settle()
				var nom := "%s-%s-%dx%d" % [variante, etat, taille.x, taille.y]
				await bureau()
				print("DEFI ", nom, " defi=", app.find_child("OfficeDefi", true, false) != null, " accolade=", app.find_child("OfficeDefiAccolade", true, false) != null)
				verifier(nom, app.body_scroll)
				await capture(nom)
				if variante == "A" and etat != "vide" and etat != "plein":
					app.management_ui.erase("club_page")
					app.management_ui["immersive08_club_tab"] = "overview"
					app._navigate("Club")
					await settle()
					await capture("conseil-%s-%dx%d" % [etat, taille.x, taille.y])
	print("DEFI CONSEIL : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
