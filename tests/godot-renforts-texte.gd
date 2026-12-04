extends SceneTree
## Renforts d'urgence : texte de la sous-page de la Composition selon le réglage de feuille (moteur Node réel).
const SousPages = preload("res://ui/immersive08/tactics_sous_pages.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_RENFORTS_TEXTE_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	for i in 30: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	for mode: String in ["historique", "manuel", "vides", "staff"]:
		app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RENFORTS_DOSSIER").path_join(mode + ".json"))}); await wait_model()
		check(str(app.model.meta.get("feuilleMode", "historique")) == mode, "Réglage de feuille « %s » chargé" % mode)
		SousPages.ouvrir(app, "renforts")
		for i in 10: await process_frame
		var detail := app.root_content.find_child("LineupCoverDetail", true, false) as Label
		check(detail != null, "%s : sous-page « Renforts d’urgence » ouverte (écran %s, sous-page « %s », devis %s, Composition valide %s)" % [mode, app.route, str(app.management_ui.get("composition_page", "")), str(app.model.get("selection", {}).get("coverage", {}).get("slots", [])), str(app.model.get("selection", {}).get("valid", false))])
		if detail == null: continue
		var texte := detail.text
		print("TEXTE ", mode, " | ", texte.replace("\n", " / "))
		check(texte.begins_with("Le club signera "), "%s : la signature reste annoncée" % mode)
		check("Salaires supplémentaires de " in texte, "%s : les salaires restent annoncés" % mode)
		var place := "de la feuille." in texte
		if mode == "manuel": check(not place and not "la place" in texte and not "les places" in texte, "manuel : aucune place promise (%s)" % texte)
		else: check(place, "%s : les places de la feuille restent annoncées (%s)" % [mode, texte])
		await capture("renforts-%s-1920x1080.png" % mode)
		SousPages.fermer(app)
		for i in 5: await process_frame
	print("RENFORTS_TEXTE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
