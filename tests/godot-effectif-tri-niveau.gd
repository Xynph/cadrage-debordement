extends SceneTree
# Effectif (écran de série) : un clic sur l'en-tête « Niveau » range du plus haut au plus bas niveau MONTRÉ (lettre de la
# colonne), le clic suivant inverse, à lettre égale l'ordre est celui des noms. Carrière Monde réelle, plusieurs clubs
# et un effectif entamé par des semaines de jeu (blessés, fourchettes du staff).
const Flow = preload("helpers/contextual_flow.gd")
const Notation = preload("res://ui/notation_staff.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 6) -> void:
	if is_instance_valid(app):
		var limite := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("EFFECTIF TRI NIVEAU : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func page() -> Control:
	return app.find_child("CarnetSquad", true, false)

## Lignes de joueurs dans l'ordre d'affichage, avec la lettre réellement dessinée dans la colonne Niveau.
func lignes() -> Array:
	var sortie: Array = []
	var rangees: Array = page().rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id"))
	rangees.sort_custom(func(a: Control, b: Control): return a.position.y < b.position.y)
	for rangee: Control in rangees:
		var pastille := rangee.find_child("RosterLevel", true, false)
		var lettre := str(pastille.get_meta("lettre", "?")) if pastille != null else "?"
		var nom := ""
		for joueur: Dictionary in app.model.squad:
			if str(joueur.get("id", "")) == str(rangee.get_meta("player_id")): nom = str(joueur.get("name", ""))
		sortie.append({"id": str(rangee.get_meta("player_id")), "lettre": lettre, "rang": Notation.LETTRES.find(lettre.split("/")[0]), "nom": nom})
	return sortie

func verifier_ordre(contexte: String, liste: Array, decroissant: bool) -> void:
	check(liste.size() >= 15, "%s : effectif lu (%d lignes)" % [contexte, liste.size()])
	var faux: Array[String] = []
	for i in range(1, liste.size()):
		var a: Dictionary = liste[i - 1]
		var b: Dictionary = liste[i]
		var ra := int(a.rang)
		var rb := int(b.rang)
		# Lettre inconnue (« ? », rang -1) : toujours en bas.
		if ra < 0 or rb < 0:
			if ra < 0 and rb >= 0: faux.append("inconnu avant %s (%s)" % [b.nom, b.lettre])
			continue
		if ra != rb:
			if (ra > rb) != decroissant: faux.append("%s (%s) avant %s (%s)" % [a.nom, a.lettre, b.nom, b.lettre])
		elif not Notation.nom_avant({"name": a.nom, "id": a.id}, {"name": b.nom, "id": b.id}):
			faux.append("égalité %s : %s avant %s" % [a.lettre, a.nom, b.nom])
	check(faux.is_empty(), "%s : ordre fidèle à la colonne (%d écarts) : %s" % [contexte, faux.size(), " ; ".join(faux.slice(0, 4))])

func cliquer_niveau() -> void:
	var bouton := app.find_child("Sort_Niveau", true, false) as Button
	check(bouton != null, "En-tête Niveau présent")
	if bouton == null: return
	bouton.pressed.emit()
	await settle(8)

func lire_club(club: int, semaines: int) -> void:
	app._command("new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	for i in semaines:
		app._command("advance_day", {})
		await wait_idle()
		await Flow.settle_club_meetings(app, self, check)
	app._navigate("Effectif")
	await settle(12)
	if page() == null:
		check(false, "Club %d : écran Effectif construit" % club)
		return
	# Départ : tri par défaut (Poste) ; premier clic sur Niveau = décroissant, second = croissant, troisième = décroissant.
	await cliquer_niveau()
	verifier_ordre("Club %d, 1er clic" % club, lignes(), true)
	await cliquer_niveau()
	verifier_ordre("Club %d, 2e clic" % club, lignes(), false)
	await cliquer_niveau()
	verifier_ordre("Club %d, 3e clic" % club, lignes(), true)
	# Retour à l'écran après un autre écran : le tri mémorisé reste fidèle.
	app._navigate("Bureau")
	await settle(8)
	app._navigate("Effectif")
	await settle(12)
	verifier_ordre("Club %d, retour sur l'écran" % club, lignes(), bool(app.management_ui.roster.get("descending", true)))

func tuile_puis_en_tete() -> void:
	app._navigate("Effectif")
	await settle(12)
	var tuile := app.find_child("EffectifTuileNiveau", true, false) as Button
	check(tuile != null, "Tuile Niveau présente")
	if tuile != null:
		tuile.pressed.emit()
		await settle(12)
		verifier_ordre("Tuile Niveau", lignes(), true)
		await cliquer_niveau()
		print("TUILE puis en-tête : descending=", app.management_ui.roster.get("descending"))
		verifier_ordre("Tuile puis en-tête", lignes(), bool(app.management_ui.roster.get("descending", true)))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	for club in [102, 5, 29, 60, 77]:
		await lire_club(club, 0)
	await lire_club(29, 40)
	await tuile_puis_en_tete()
	finish()
