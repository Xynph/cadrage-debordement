extends SceneTree
## « Les débuts d'un jeune » : Godot réel + worker réel, partie préparée par tests/godot-debuts-jeune.cjs. Le Courrier montre
## le bandeau doré du dernier moment (essai) tant que son courrier n'est pas lu ; un clic ouvre l'onglet Parcours de la
## fiche du jeune (rail de la saison avec les premières, tuiles) et lit le courrier. À 1280×720 et 1920×1080.
## CD_DEBUTS_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Parcours = preload("res://ui/immersive08/fiche_parcours.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const Debut = preload("res://ui/immersive08/reception_debut.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_DEBUTS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
func dans_fenetre(c: Control) -> bool:
	return Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(c.get_global_rect())

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var courriers: Array = app.model.clubLife.clubMail.mails.filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "debut_jeune")
	check(courriers.size() >= 2, "Courriers « débuts » reçus")
	var debuts: Array = app.model.clubLife.memoireJoueurs.debuts
	check(debuts.size() >= 3, "Journal des débuts dans le modèle")
	var joueur := str(debuts[0][0])
	if OS.get_environment("CD_DEBUTS_AUTRE_CLUB") == "1":
		# Le manager a changé de club avec ses courriers de débuts non lus : le jeune de l'ancien club n'a plus de bandeau,
		# ni de mention « Formé au club » ; son courrier reste dans la liste.
		# Modèle d'un autre club (la bascule réelle passe par la fin de saison) : autre nom, le jeune n'est plus ni dans
		# l'effectif ni au centre ; le courrier non lu reste dans la boîte.
		app.model.club = {"id": 29, "name": "Autre club"} if not app.model.club is Dictionary else app.model.club.merged({"id": 29, "name": "Autre club"}, true)
		var vrai_joueur: Dictionary = Commune.trouver(app, joueur).get("joueur", {}).duplicate(true)
		app.model.squad = app.model.squad.filter(func(x: Variant) -> bool: return str(x.get("id", "")) != joueur)
		if app.model.get("decisions", {}).get("development", {}).has("academy"):
			app.model.decisions.development.academy = app.model.decisions.development.academy.filter(func(x: Variant) -> bool: return str(x.get("id", "")) != joueur)
		check(Commune.trouver(app, joueur).is_empty(), "Le jeune de l'ancien club n'est ni dans l'effectif ni au centre")
		check(app.model.clubLife.clubMail.mails.any(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "debut_jeune"), "Le courrier de débuts reste dans la boîte")
		for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			await taille(t)
			Reception._state(app).marks.clear()
			app._reset_reception("")
			app._navigate("Réception")
			await settle(20)
			check(found("InboxDebutBandeau") == null, "%d : aucun bandeau d'un jeune de l'ancien club" % t.x)
			check(found("DebutDetails") == null and found("DebutNom") == null, "%d : aucune mention « Formé au club »" % t.x)
			check(found("InboxMessages") != null, "%d : le Courrier s'ouvre" % t.x)
			# Courrier de l'ancien jeune ouvert : « Ouvrir · Parcours du joueur » n'est plus proposé (il ne ferait rien).
			var mails_debuts: Array = app.model.clubLife.clubMail.mails.filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "debut_jeune")
			Reception._state(app).selected = str(mails_debuts[0].id)
			app._reset_reception(str(mails_debuts[0].id))
			app._navigate("Réception")
			await settle(20)
			check(found("InboxClubMailOpen") == null, "%d : pas de lien « Parcours du joueur » pour un jeune parti" % t.x)
		# Le nouveau club recrute ce jeune avant lecture du courrier : il n'y a pas été formé, le bandeau ne revient pas.
		app.model.squad.append(vrai_joueur)
		check(not Commune.trouver(app, joueur).is_empty(), "Le jeune recruté est dans l'effectif du nouveau club")
		for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			await taille(t)
			Reception._state(app).marks.clear()
			app._reset_reception("")
			app._navigate("Réception")
			await settle(20)
			check(found("InboxDebutBandeau") == null, "%d : jeune recruté, pas de bandeau « Formé au club »" % t.x)
		finish(); return
	check(Parcours.moments(app, joueur).size() == 3, "Trois premiers moments connus")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		app._reset_reception("")
		app._navigate("Réception")
		await settle(20)
		var bandeau := found("InboxDebutBandeau")
		check(bandeau != null and bandeau.is_visible_in_tree(), cle + " : bandeau au pied du Courrier")
		if bandeau == null: continue
		check(dans_fenetre(bandeau), cle + " : bandeau dans la fenêtre")
		var mot := found("DebutMoment") as Label
		check(mot != null and mot.text == "ESSAI", cle + " : le dernier moment est l'essai")
		check(found("DebutNom") != null and str((found("DebutNom") as Label).text).length() > 2, cle + " : nom du jeune")
		check(found("DebutPour") != null and (found("DebutPour") as Label).text == "17" and (found("DebutContre") as Label).text == "10", cle + " : score 17-10")
		var fiche_joueur: Dictionary = Commune.trouver(app, joueur).get("joueur", {})
		check(not fiche_joueur.is_empty() and (found("DebutNom") as Label).text == str(fiche_joueur.get("name", "?")), cle + " : le nom du jeune (pas un titre de moment)")
		for ennemi: String in ["DebutClubNous", "DebutClubEux", "DebutPour", "DebutContre"]:
			var autre := found(ennemi) as Label
			check(autre != null and not autre.get_global_rect().intersects((found("DebutNom") as Label).get_global_rect()), cle + " : « %s » ne chevauche pas le nom" % ennemi)
		var dernier: Control = null
		for k in 3:
			var p := found("DebutNiveau%d" % k)
			if p != null: dernier = p
		check(dernier != null and str(dernier.get_meta("lettre", "")) == Notation.texte_note(Notation.lettre_niveau(app.model, fiche_joueur, true)), cle + " : Niveau du bandeau = Niveau de la fiche")
		for etiquette: Label in bandeau.find_children("*", "Label", true, false):
			check(etiquette.tooltip_text.is_empty(), cle + " : aucune infobulle (%s)" % etiquette.text)
			check(etiquette.get_theme_font_size("font_size") >= 11, cle + " : texte ≥ 11 px (%s)" % etiquette.text)
		await capture("debuts-courrier-" + cle)
		var ouvrir := found("InboxDebutOuvrir") as Button
		check(ouvrir != null, cle + " : le bandeau est un bouton")
		if ouvrir == null: continue
		ouvrir.pressed.emit()
		await settle(30)
		check(int(app.management_ui.get("immersive_player_tab", -1)) == Parcours.ONGLET, cle + " : la fiche s'ouvre sur Parcours")
		check(found("FullPlayerTab7") != null and (found("FullPlayerTab7") as Button).text == "Parcours", cle + " : onglet Parcours")
		var rail := found("PlayerParcoursRail")
		check(rail != null and dans_fenetre(rail), cle + " : rail de la saison")
		for k in [1, 2, 3]: check(found("ParcoursPoint%d" % k) != null, cle + " : première %d sur le rail" % k)
		check(found("PlayerParcoursMatchs") != null and found("PlayerParcoursNiveau") == null, cle + " : tuiles (matchs, essais, minutes ; plus de Niveau)")
		for nom_label: Label in app.root_content.find_children("*", "Label", true, false):
			if nom_label.is_visible_in_tree() and not nom_label.text.is_empty() and rail != null and rail.is_ancestor_of(nom_label):
				check(nom_label.tooltip_text.is_empty(), cle + " : rail sans infobulle (%s)" % nom_label.text)
		await capture("debuts-parcours-" + cle)
		# Lu : le bandeau a disparu en revenant au Courrier.
		app._navigate("Réception")
		await settle(20)
		check(found("DebutMoment") == null or (found("DebutMoment") as Label).text != "ESSAI", cle + " : courrier de l'essai lu, le bandeau passe au moment suivant non lu")
		# Rendre le courrier non lu pour la taille suivante.
		Reception._state(app).marks.clear()
	# Aucun nom coupé : tous les noms de clubs du jeu et de joueurs connus, plus des noms longs, tiennent sur deux lignes au plus.
	var bac := Control.new()
	root.add_child(bac)
	var noms: Array[String] = ["Valence Romans Drôme Rugby", "Clermont-Ferrand Auvergne Rugby", "Mont-de-Marsan Landes Rugby Association", "Jean-Baptiste Saint-Exupéry de la Rochefoucauld-Montbel"]
	var catalogue: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/clubs.json"))
	if catalogue is Array: for c: Variant in catalogue: noms.append(str(c.get("name", "")))
	for liste: String in ["squad", "market"]:
		for p: Variant in app.model.get(liste, []): if p is Dictionary: noms.append(str(p.get("name", "")))
	var pires := 0
	for nom: String in noms:
		if nom.is_empty(): continue
		for cas: Array in [[68, 30, 540.0, 96.0], [36, 26, 330.0, -1.0]]:
			var etiquette := Debut.tenir(bac, 0.0, 200.0, nom, int(cas[0]), int(cas[1]), Color.WHITE, 600, float(cas[2]), float(cas[3]))
			var lignes := etiquette.get_line_count()
			if lignes > 2 or etiquette.get_visible_line_count() < lignes or etiquette.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and etiquette.get_theme_font("font").get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, etiquette.get_theme_font_size("font_size")).x > etiquette.size.x:
				pires += 1
				printerr("NOM COUPÉ : ", nom)
	check(pires == 0, "Aucun nom coupé sur %d noms (clubs et joueurs)" % noms.size())
	bac.queue_free()
	# Nom long sur deux lignes : jamais par-dessus le surtitre ni la ligne de détails (1280 et 1920).
	var vrai: Dictionary = Commune.trouver(app, joueur).get("joueur", {})
	var nom_vrai := str(vrai.get("name", ""))
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		for longueur: int in [14, 27, 32, 40, 58]:
			vrai.name = "Jean-Baptiste Saint-Exupéry de la Rochefoucauld-Montbel de Vaucouleurs".substr(0, longueur)
			var scene := Control.new()
			root.add_child(scene)
			var msg := {"id": "mail-essai", "club_mail": {"joueur": joueur, "debut": {"genre": 1, "poste": "Troisième ligne", "age": 18}}}
			var b3 := Debut.construire(scene, app, msg, Rect2(0, 0, 2248, Debut.HAUTEUR), func(): pass)
			await settle(3)
			var n3 := b3.find_child("DebutNom", true, false) as Label
			var s3 := b3.find_child("DebutSurtitre", true, false) as Label
			var d3 := b3.find_child("DebutDetails", true, false) as Label
			var lignes3 := n3.get_line_count()
			check(lignes3 <= 2 and n3.get_visible_line_count() == lignes3, "%d : nom de %d caractères entier (%d ligne(s))" % [t.x, longueur, lignes3])
			check(not n3.get_global_rect().intersects(s3.get_global_rect()), "%d : nom de %d caractères hors du surtitre" % [t.x, longueur])
			check(not n3.get_global_rect().intersects(d3.get_global_rect()), "%d : nom de %d caractères hors des détails" % [t.x, longueur])
			scene.queue_free()
			await settle(1)
	vrai.name = nom_vrai
	# Espoir appelé puis reparti au centre : plus dans l'effectif, mais le bandeau garde son nom et son Niveau, et le clic
	# ouvre sa fiche du centre sur l'onglet Parcours.
	var p_espoir: Dictionary = Commune.trouver(app, joueur).get("joueur", {})
	app.model.squad = app.model.squad.filter(func(x: Variant) -> bool: return str(x.get("id", "")) != joueur)
	if not app.model.has("decisions"): app.model.decisions = {}
	if not app.model.decisions.has("development"): app.model.decisions.development = {}
	var centre: Array = app.model.decisions.development.get("academy", [])
	centre.append(p_espoir)
	app.model.decisions.development.academy = centre
	Reception._state(app).marks.clear()
	app._navigate("Réception")
	await settle(20)
	var b2 := found("InboxDebutBandeau")
	check(b2 != null, "Espoir reparti : le bandeau reste")
	if b2 != null:
		check((found("DebutNom") as Label).text == str(p_espoir.get("name", "?")), "Espoir reparti : son nom")
		check(found("DebutNiveau0") != null, "Espoir reparti : son Niveau en lettres")
		(found("InboxDebutOuvrir") as Button).pressed.emit()
		await settle(30)
		check(int(app.management_ui.get("immersive_player_tab", -1)) == Parcours.ONGLET, "Espoir reparti : la fiche du centre s'ouvre sur Parcours")
		check(found("FullPlayerTab7") != null and found("PlayerParcoursRail") != null, "Espoir reparti : onglet et rail Parcours")
		check(str(app.management_ui.get("fiche_joueur", {}).get("source", "")) == "academy", "Espoir reparti : fiche du centre")
		var matchs_tuile := found("PlayerParcoursMatchs").find_child("Valeur", true, false) as Label
		var essais_tuile := found("PlayerParcoursEssais").find_child("Valeur", true, false) as Label
		var minutes_tuile := found("PlayerParcoursMinutes").find_child("Valeur", true, false) as Label
		var garde := {"matchs": 0, "essais": 0, "minutes": 0}
		for r: Array in app.model.clubLife.memoireJoueurs.totaux:
			if str(r[0]) == joueur: garde = {"matchs": int(r[2]), "essais": int(r[3]), "minutes": int(r[4])}
		check(int(garde.matchs) > 0 and int(garde.minutes) > 0, "Espoir reparti : le journal garde ses totaux")
		check(matchs_tuile != null and matchs_tuile.text == str(garde.matchs) and essais_tuile.text == str(garde.essais), "Espoir reparti : tuiles Matchs et Essais = journal (%s / %s)" % [matchs_tuile.text, essais_tuile.text])
		check(minutes_tuile != null and minutes_tuile.text.replace(" ", "").replace(" ", "") == str(garde.minutes), "Espoir reparti : tuile Minutes = journal (%s)" % minutes_tuile.text)
	# Histoire inconnue (carrière d'avant : pas de journal, Espoir au centre sans notes de match) : « — », jamais un 0.
	app.model.clubLife.memoireJoueurs.debuts = []
	app.model.clubLife.memoireJoueurs.totaux = []
	if app.model.clubLife.matchNotes.get("joueurs") is Dictionary: app.model.clubLife.matchNotes.joueurs.erase(joueur) # le projeté ne porte plus l'Espoir
	app.management_ui.immersive_player_tab = 0
	app._navigate("Formation")
	await settle(10)
	app.navigation_controller.open_entity({"kind": "academy", "id": joueur, "section": "parcours"})
	await settle(30)
	for cle: String in ["PlayerParcoursMatchs", "PlayerParcoursEssais", "PlayerParcoursMinutes"]:
		var carte := found(cle)
		var valeur := carte.find_child("Valeur", true, false) as Label if carte != null else null
		check(valeur != null and valeur.text == "—", "Histoire inconnue : « — » et non 0 (%s : %s)" % [cle, valeur.text if valeur != null else "absent"])
	finish()

func finish() -> void:
	print("DEBUTS JEUNE : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
