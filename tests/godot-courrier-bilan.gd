extends SceneTree
## Courrier « Bilan du championnat » en fiche : la fiche remplace la lettre, quinze joueurs au XV, rien de coupé aux
## trois tailles. CD_BILAN_CAPTURES=<dossier> : captures bilan-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
const POSTES := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_BILAN_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control

func club(c: Dictionary) -> Dictionary:
	return {"id": int(c.get("id", 0)), "nom": str(c.get("name", "")), "abbr": str(c.get("abbr", "XV")), "couleur": str(c.get("color", "#71322f"))}

func courrier() -> Dictionary:
	var lignes: Array = []
	for l: Dictionary in app.model.get("leagues", []):
		if (l.get("rows", []) as Array).any(func(r: Dictionary): return int(r.get("id", -1)) == int(app.model.club.id)): lignes = l.rows
	var effectif: Array = app.model.get("squad", [])
	var xv: Array = []
	for i in 15:
		var j: Dictionary = effectif[i]
		var c: Dictionary = club(app.model.club) if i % 4 == 0 else club(lignes[i % lignes.size()])
		xv.append({"n": POSTES[i], "id": str(j.id), "nom": str(j.name), "club": c, "note": 7.9 - i * 0.05, "matchs": 22})
	var bilan := {"saison": 1, "ligue": "Championnat", "champion": club(lignes[0]), "finaliste": club(lignes[1]),
		"nous": {"rang": 3, "clubs": lignes.size(), "points": 82, "attaque": 2, "defense": 5, "joueursXv": 4},
		"meilleurs": xv.slice(0, 3), "marqueur": {"id": str(effectif[10].id), "nom": str(effectif[10].name), "club": club(app.model.club), "essais": 17}, "xv": xv}
	return {"id": "mail-999", "type": "bilan_championnat", "date": app.model.meta.calendarToday, "categorie": "competition", "categorieLabel": "Compétitions",
		"expediteur": "Le service communication", "sujet": "Bilan du championnat", "corps": "Champion", "arret": false, "nature": "info", "importance": 1,
		"ecran": "Classements", "joueur": null, "club": null, "affaireId": null, "status": "info", "choice": null, "resultat": null, "reponses": [],
		"delegue": false, "reponse": null, "bilan": bilan}

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(8)

func ouvrir() -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	app._reset_reception("club-mail:mail-999")
	app._navigate("Réception", false)
	await settle(10)
	app._render()
	await settle(14)

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	until = Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	app.model.clubLife.clubMail.mails.push_front(courrier())
	for v: Vector2i in TAILLES:
		await taille(v)
		await ouvrir()
		var bloc := found("InboxBilan")
		check(bloc != null, "%d : la fiche remplace la lettre" % v.x)
		if bloc == null: continue
		check(found("InboxLetter") == null, "%d : plus de lettre rédigée" % v.x)
		check(found("BilanChampionNom") != null, "%d : champion nommé" % v.x)
		for n: int in POSTES: check(found("BilanXv%d" % n) != null, "%d : numéro %d du XV" % [v.x, n])
		check(found("BilanXvOuvrir1") != null, "%d : joueur du XV cliquable" % v.x)
		var defile := found("InboxReadingScroll") as ScrollContainer
		check(bloc.size.x <= defile.size.x + 1.5, "%d : fiche dans la largeur" % v.x)
		check(coupes(bloc).is_empty(), "%d : aucun texte coupé %s" % [v.x, coupes(bloc)])
		if not captures.is_empty():
			await settle(20)
			await create_timer(1.5).timeout
			root.get_texture().get_image().save_png(captures.path_join("bilan-%d.png" % v.x))
			print("CAPTURE bilan ", v)
	print("COURRIER_BILAN %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
