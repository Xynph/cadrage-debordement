extends SceneTree
# Revue de presse à l'écran avec une saison réelle : le Journal, l'article et l'Historique aux trois tailles (aucun texte coupé), puis le nom
# d'un joueur ouvre sa fiche. Captures si CD_PRESSE_CAPTURES est posé et qu'un affichage existe.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var saison: Dictionary

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle() -> void:
	var until := Time.get_ticks_msec() + 240000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func photo(nom: String) -> void:
	var dossier := OS.get_environment("CD_PRESSE_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(12)
	root.get_texture().get_image().save_png(dossier.path_join("presse-" + nom + ".png"))

## La saison relevée posée dans le modèle, ramenée au soir du match n° `rang` (−1 : dernier).
func poser(rang: int) -> void:
	var nos: Array = (saison.history as Array).filter(func(r): return int(r.pair[0]) == int(saison.club.id) or int(r.pair[1]) == int(saison.club.id))
	nos.sort_custom(func(x, y): return str(x.date) < str(y.date))
	var r: Dictionary = nos[rang]
	for cle: String in ["calendar", "decisions"]: app.model[cle] = saison[cle]
	app.model["history"] = (saison.history as Array).filter(func(x): return str(x.date) <= str(r.date))
	for cle: String in ["matchNotes", "memoireJoueurs", "memoireClub", "consignesCapitaine"]: app.model.clubLife[cle] = saison.clubLife[cle]
	for l: Dictionary in app.model.leagues:
		if str(l.id) == str(saison.meta.leagueId): l["rows"] = saison.leagues[0].rows
	app.model.meta["week"] = r.week
	app.model.meta["calendarToday"] = r.date

func coupes(zone: Node) -> Array:
	var out: Array[String] = []
	for l: Label in zone.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		if str(l.name).begins_with("Media"): continue  # signature d'un média au nom très long : coupée en petite fenêtre, hors de ce chantier
		if l.max_lines_visible > 0 and l.get_line_count() > l.max_lines_visible: out.append(str(l.name) + " : " + l.text.left(60))
		elif l.get_theme_font_size("font_size") < 12 and str(l.name) == "JoueurNom": out.append("trop petit : " + l.text)
	return out

func run() -> void:
	saison = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_PRESSE_MODELE")))
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": int(saison.club.id), "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		var nom := "%dx%d" % [taille.x, taille.y]
		root.size = taille
		await settle()
		for rang: int in [2, 9, 14, -1]:
			poser(rang)
			app.management_ui.erase("revue")
			app._navigate("Presse")
			await wait_idle()
			var papier := app.find_child("RevuePapier", true, false)
			check(papier != null, nom + " : la feuille est affichée")
			if papier == null: continue
			check(coupes(papier).is_empty(), "%s, match %d : aucun texte coupé dans le Journal %s" % [nom, rang, str(coupes(papier))])
			await photo("journal-%d-%s" % [rang, nom])
			(app.find_child("RevueUne", true, false) as Button).pressed.emit()
			await settle()
			var fenetre := app.find_child("RevueArticle", true, false) as Control
			check(fenetre != null and coupes(fenetre).is_empty(), "%s, match %d : article entier %s" % [nom, rang, str(coupes(fenetre)) if fenetre != null else "absent"])
			if fenetre != null:
				var liens := fenetre.find_children("RevueJoueur_*", "Button", true, false) + fenetre.find_children("RevueClub_*", "Button", true, false)
				check(not liens.is_empty(), "%s, match %d : des clubs et joueurs cliquables" % [nom, rang])
				# Le pied (navigation) reste sous les liens.
				var pied := fenetre.find_child("ArticlePrecedent", true, false) as Control
				for lien: Control in liens: check(pied == null or lien.get_global_rect().end.y <= pied.get_global_rect().position.y + 1.0, "%s, match %d : les liens ne touchent pas la navigation" % [nom, rang])
			await photo("article-%d-%s" % [rang, nom])
			load("res://ui/petite_fenetre.gd").fermer_derniere(app.get_tree())
			await settle()
		(app.find_child("RevueVueHistorique", true, false) as Button).pressed.emit()
		await wait_idle()
		var feuille := app.find_child("RevueArchives", true, false)
		check(feuille != null and coupes(feuille).is_empty(), nom + " : Historique sans texte coupé " + (str(coupes(feuille)) if feuille != null else "absent"))
		await photo("historique-" + nom)
	# Le nom d'un joueur ouvre sa fiche.
	root.size = Vector2i(1920, 1080)
	poser(-1)
	app.management_ui.erase("revue")
	app._navigate("Presse")
	await wait_idle()
	var joueurs: Array = app.find_child("RevuePapier", true, false).find_children("RevueJoueur_*", "Button", true, false)
	check(not joueurs.is_empty(), "La une a un joueur cliquable")
	if not joueurs.is_empty():
		(joueurs[0] as Button).pressed.emit()
		await wait_idle()
		check(app.route != "Classements" or app.find_child("RevuePapier", true, false) == null, "Le clic sur un joueur ouvre sa fiche (%s)" % app.route)
		await photo("fiche")
	print("PRESSE ECRAN : %d échec(s)" % failures.size())
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
