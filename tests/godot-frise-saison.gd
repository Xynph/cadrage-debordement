extends SceneTree
## Frise de la saison (bandeau du Bureau, maquette B de Léo du 14/12/2026) : présente en début de carrière avec « Premiers pas »
## dessous, présente aussi sans eux, une pastille par journée avec sa lettre V / N / D, 42 px réels au moins, rien de coupé ni de
## hors de l'écran à 1280 × 720 et 1920 × 1080, un clic ouvre le Calendrier. Vraie interface, vrai moteur, carrière Monde.
## CD_FRISE_CAPTURES=<dossier> : écrit les captures ; CD_FRISE_MODELE=<json> : modèle de mi-saison joué par le moteur Node.
const Charte = preload("res://ui/charte.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080)]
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
	var dossier := OS.get_environment("CD_FRISE_CAPTURES")
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [dossier, nom])

func controles(nom: String, premiers_pas: bool) -> void:
	await bureau()
	var f: Variant = app.model.get("frise")
	var journal := page().find_child("OfficeJournal", true, false) as Control if page() != null else null
	print("FRISE_POS ", nom, " journal_y=", snappedf(journal.get_global_rect().position.y, .1) if journal != null else -1.0, " hauteur=", snappedf(journal.get_global_rect().size.y, .1) if journal != null else -1.0)
	print("FRISE ", nom, " frise=", f is Dictionary, " page=", page() != null, " bandeau=", page() != null and page().find_child("OfficeFrise", true, false) != null)
	check(f is Dictionary, "%s : le modèle porte la frise" % nom)
	check(page() != null, "%s : Bureau affiché" % nom)
	if not f is Dictionary or page() == null: return
	var bandeau := page().find_child("OfficeFrise", true, false) as Control
	check(bandeau != null, "%s : bandeau présent" % nom)
	if bandeau == null: return
	var rect := bandeau.get_global_rect()
	check(rect.size.y >= 41.0, "%s : bandeau de 42 px réels au moins (%.1f)" % [nom, rect.size.y])
	check(bandeau.position.y < 2.0, "%s : bandeau tout en haut de la page (%.1f)" % [nom, bandeau.position.y])
	check((page().find_child("GabiPremiersPasCarte", true, false) != null) == premiers_pas, "%s : « Premiers pas » %s" % [nom, "dessous" if premiers_pas else "absents"])
	var pastilles := bandeau.find_children("OfficeFriseJournee*", "Panel", true, false)
	check(pastilles.size() == f.journees.size(), "%s : une pastille par journée (%d / %d)" % [nom, pastilles.size(), f.journees.size()])
	var etats := {"V": 0, "N": 0, "D": 0}
	for j: Dictionary in f.journees:
		if etats.has(str(j.etat)): etats[str(j.etat)] += 1
	var lettres := {"V": 0, "N": 0, "D": 0}
	for l: Node in bandeau.find_children("*", "Label", true, false):
		var t := (l as Label).text
		if lettres.has(t): lettres[t] += 1
	check(lettres == etats, "%s : la lettre V / N / D est écrite sur chaque pastille jouée %s / %s" % [nom, lettres, etats])
	check(f.phases.size() == bandeau.find_children("OfficeFrisePhase*", "Panel", true, false).size(), "%s : une pastille par phase finale" % nom)
	# Aucun texte de pastille rétréci : même corps que « 1er juillet · N contrats » (25 unités de la maquette).
	var reference := 0
	for l: Node in bandeau.find_children("*", "Label", true, false):
		if (l as Label).text.begins_with("1er juillet"): reference = (l as Label).get_theme_font_size("font_size")
	var libelles_phases: Array[String] = []
	for p: Dictionary in f.phases: libelles_phases.append(str(p.libelle))
	for l: Node in bandeau.find_children("*", "Label", true, false):
		var t := (l as Label).text
		var pastille_texte := t in libelles_phases or (t.contains(" · ") and l.name != "OfficeFriseProchain" and not t.begins_with("1er juillet") and not t.begins_with("Mercato"))
		if pastille_texte and reference > 0: check((l as Label).get_theme_font_size("font_size") == reference, "%s : texte de pastille non rétréci « %s » (%d / %d)" % [nom, t, (l as Label).get_theme_font_size("font_size"), reference])
	# La pastille de la coupe est placée dans l'ordre du temps parmi les phases de la ligue.
	var coupe_p := bandeau.find_child("OfficeFriseCoupe", true, false) as Control
	if coupe_p != null and f.get("autre") is Dictionary:
		for i in f.phases.size():
			var phase_p := bandeau.find_child("OfficeFrisePhase%d" % i, true, false) as Control
			var date_phase := str(f.phases[i].get("date", ""))
			if phase_p == null or date_phase.is_empty(): continue
			check((phase_p.position.x > coupe_p.position.x) == (date_phase > str(f.autre.get("date", ""))), "%s : « %s » (%s) et la coupe (%s) dans l'ordre du temps" % [nom, f.phases[i].libelle, date_phase, f.autre.get("date", "")])
	var a_venir := 0
	for j: Dictionary in f.journees:
		if str(j.etat) in ["avenir", "prochain"]: a_venir += 1
	var numeros := 0
	for l: Node in bandeau.find_children("*", "Label", true, false):
		if (l as Label).text.strip_edges().is_valid_int(): numeros += 1
	check(numeros == a_venir, "%s : les numéros des journées à venir sont écrits (%d / %d)" % [nom, numeros, a_venir])
	var plus_etroite := 1e9
	for l: Node in bandeau.find_children("OfficeFriseJournee*", "Panel", true, false): plus_etroite = minf(plus_etroite, (l as Control).get_global_rect().size.x)
	check(f.journees.is_empty() or plus_etroite >= 12.0, "%s : pastilles de journée de 12 px réels au moins (%.1f)" % [nom, plus_etroite])
	var code := RegEx.create_from_string("^[a-z][a-z0-9-]*$")
	for l: Node in bandeau.find_children("*", "Label", true, false):
		var t := (l as Label).text.strip_edges()
		check(t.is_empty() or code.search(t) == null, "%s : aucun code interne à l'écran (« %s »)" % [nom, t])
	var cernees := 0
	for n: Node in bandeau.find_children("OfficeFrise*", "Panel", true, false):
		if str(n.get_meta("etat", "")) == "prochain": cernees += 1
	check(cernees == (0 if bool(f.get("amical", false)) else 1) or f.prochain == null, "%s : un prochain match cerné, aucun tant qu'un amical reste à jouer (%d)" % [nom, cernees])
	if f.prochain is Dictionary and not bool(f.prochain.get("enLigue", true)):
		check(bandeau.find_child("OfficeFriseCoupe", true, false) != null, "%s : semaine de coupe, pastille de la coupe présente" % nom)
	check(bandeau.find_child("OfficeFriseContrats", true, false) != null, "%s : repère « 1er juillet · N contrats »" % nom)
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	check(vue.encloses(rect), "%s : bandeau dans la zone du Bureau" % nom)
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : la page tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	var coupes: Array[String] = []
	for n: Node in bandeau.find_children("*", "Label", true, false):
		var l := n as Label
		if l.text.strip_edges().is_empty(): continue
		var px := l.get_theme_font_size("font_size") * l.get_global_transform_with_canvas().get_scale().y
		if px < 11.9: coupes.append("« %s » %.1f px" % [l.text, px])
		if not rect.grow(1.0).encloses(l.get_global_rect()): coupes.append("« %s » hors du bandeau %s / %s" % [l.text, l.get_global_rect(), rect])
		var police: Font = l.get_theme_font("font")
		if police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.0: coupes.append("« %s » coupé" % l.text)
	check(coupes.is_empty(), "%s : textes de 12 px réels au moins, rien de coupé %s" % [nom, str(coupes.slice(0, 5))])
	for b: Node in bandeau.find_children("*", "Button", true, false):
		check((b as Button).tooltip_text.is_empty(), "%s : pas de bulle au survol" % nom)

func par_tailles(nom: String, premiers_pas: bool) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		var etiquette := "%s %dx%d" % [nom, taille.x, taille.y]
		await controles(etiquette, premiers_pas)
		await capture("%s-%dx%d" % [nom.replace(" ", "-"), taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	await settle()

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
	await ContextualFlow.settle_club_meetings(app, self, check)
	await bureau()
	check(app.coach.premiers_pas_visibles(), "Début de carrière : « Premiers pas » encore là")
	await par_tailles("debut-premiers-pas", true)
	# Les premiers pas faits (ou masqués) : le bandeau reste, au même endroit.
	var reel: Dictionary = app.model
	load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	await bureau()
	if not app.coach.premiers_pas_visibles(): await par_tailles("debut-sans-premiers-pas", false)
	# Mi-saison : modèle joué par le moteur Node (CD_FRISE_MODELE), posé sur l'interface.
	for variable: String in ["CD_FRISE_MODELE", "CD_FRISE_MODELE_TARD", "CD_FRISE_MODELE_COUPE"]:
		var chemin := OS.get_environment(variable)
		if chemin.is_empty() or not FileAccess.file_exists(chemin): continue
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if lu is Dictionary:
			app.model = lu
			await par_tailles({"CD_FRISE_MODELE": "mi-saison", "CD_FRISE_MODELE_TARD": "fin-de-saison-30-journees-un-nul", "CD_FRISE_MODELE_COUPE": "semaine-de-coupe"}[variable], false)
		app.model = reel
	# Tous les tours de coupe et de phases hors ligue, sur la ligue à 30 journées (pire cas), pour les deux coupes.
	var tard := OS.get_environment("CD_FRISE_MODELE_TARD")
	if not tard.is_empty() and FileAccess.file_exists(tard):
		var base: Variant = JSON.parse_string(FileAccess.get_file_as_string(tard))
		if base is Dictionary:
			for competition: String in ["champions", "challenge", "access"]:
				for tour: Array in [["", "2027-06-05"], ["J1", "2026-10-18"], ["J4", "2027-01-20"], ["Huitième", "2027-04-03"], ["Quart", "2027-04-10"], ["Demi", "2027-05-01"], ["Finale", "2027-05-22"], ["Petite finale", "2027-06-20"], ["Barrage", "2027-06-05"], ["Maintien", "2027-06-05"], ["Accession", "2027-06-06"]]:
					var copie: Dictionary = base.duplicate(true)
					for j: Dictionary in copie.frise.journees:
						if str(j.etat) == "prochain": j.etat = "avenir"
					copie.frise.prochain.enLigue = false
					copie.frise.prochain.competitionId = competition
					copie.frise.amical = false
					copie.frise.autre = {"competitionId": competition, "libelle": tour[0], "court": tour[0], "date": tour[1], "memeLigue": competition == "elite"}
					app.model = copie
					for taille: Vector2i in TAILLES:
						root.size = taille
						await settle()
						await controles("tour %s %s %dx%d" % [competition, tour[0], taille.x, taille.y], false)
						if competition == "access" and str(tour[0]).is_empty():
							var textes_pastille: Array[String] = []
							for l: Node in page().find_child("OfficeFrise", true, false).find_children("*", "Label", true, false): textes_pastille.append((l as Label).text)
							check("Barrage d’accession" in textes_pastille, "barrage d'accession nommé en entier, sans « Barrage » court (%s)" % str(textes_pastille.slice(-6)))
			root.size = Vector2i(1920, 1080)
			app.model = reel
			await settle()
	print("FRISE SAISON : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)
