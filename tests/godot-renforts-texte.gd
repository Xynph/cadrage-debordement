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

## Devis à salaires différents (un montant par recrue), posé sur le modèle affiché : en « manuel », aucun numéro de
## place ; le survol du lien « Renforts » de la Composition ne les annonce pas non plus.
func salaires_differents(mode: String) -> void:
	var devis: Dictionary = app.model.selection.coverage
	# Un import ne renvoie pas une section inchangée : le devis réel est remis en place à la fin.
	var reel := devis.duplicate(true)
	devis.merge({"slots": [1, 17], "places": 6, "weeklySalary": null, "totalWeeklySalary": 2000, "contracts": [
		{"id": "a", "slot": 1, "salary": 1700, "joker": false}, {"id": "b", "slot": 17, "salary": 300, "joker": false}]}, true)
	SousPages.ouvrir(app, "renforts")
	for i in 10: await process_frame
	var detail := app.root_content.find_child("LineupCoverDetail", true, false) as Label
	var texte := "" if detail == null else detail.text
	print("TEXTE_DIFFERENTS ", mode, " | ", texte.replace("
", " / "))
	check("Salaires supplémentaires de " in texte and " (" in texte and ", " in texte.get_slice(" (", 1), "%s : un montant par recrue (%s)" % [mode, texte])
	if mode == "manuel": check(not "n°" in texte, "manuel : aucun numéro de place devant les montants (%s)" % texte)
	else: check("(n°1 · " in texte and ", n°17 · " in texte, "%s : chaque montant garde sa place (%s)" % [mode, texte])
	SousPages.fermer(app)
	for i in 10: await process_frame
	var lien := app.root_content.find_child("LineupCover", true, false) as Button
	var survol := "" if lien == null else lien.tooltip_text
	var attendu := "Voir les salaires avant de signer." if mode == "manuel" else "Voir les places et les salaires avant de signer."
	check(survol == attendu, "%s : survol du lien « Renforts » (%s)" % [mode, survol])
	devis.clear()
	devis.merge(reel)

func apres_signature() -> void:
	app._command("auto_lineup", {}); await wait_model()
	Cover.sign(app, app.model.selection.coverage); await wait_model()
	for i in 60: await process_frame
	await capture("staff-apres-signature.png")
	app._navigate("Composition")
	for i in 90: await process_frame
	await capture("staff-composition.png")

const Cover = preload("res://ui/lineup_cover.gd")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	for mode: String in ["historique", "manuel", "vides", "staff"]:
		app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_RENFORTS_DOSSIER").path_join(mode + ".json"))}); await wait_model()
		check(str(app.model.meta.get("feuilleMode", "historique")) == mode, "Réglage de feuille « %s » chargé" % mode)
		SousPages.ouvrir(app, "renforts")
		for i in 10: await process_frame
		var detail := app.root_content.find_child("LineupCoverDetail", true, false) as Label
		check(detail != null, "%s : sous-page « Renforts d’urgence » ouverte" % mode)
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
		await salaires_differents(mode)
	await apres_signature()
	print("RENFORTS_TEXTE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
