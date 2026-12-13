extends SceneTree
## Voir godot-responsabilites.cjs. Godot réel + worker réel, carrière Monde. Imprime RESPONSABILITES {checks, failures}.
const TAILLES := [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
var app: Control
var Resp: GDScript
var Choix: GDScript
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.4).timeout
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func capture(id: String) -> void:
	var dossier := OS.get_environment("CD_RESP_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	var calque := app.get_node_or_null(str(load("res://ui/immersive08/gabi_guidage.gd").NOM)) as Control
	if calque != null:
		calque.process_mode = Node.PROCESS_MODE_DISABLED
		calque.visible = false
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%dx%d.png" % [id, root.size.x, root.size.y]))

func taille_ecran(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	app._navigate("Bureau"); await settle(12)

func tache(cle: String) -> Dictionary:
	for t: Dictionary in Resp.taches(app):
		if t.cle == cle: return t
	return {}

func cliquer(nom: String) -> void:
	var bouton := noeud(nom) as Button
	check(bouton != null and not bouton.disabled, "Bouton %s cliquable" % nom)
	if bouton == null or bouton.disabled: return
	bouton.pressed.emit()
	await wait_engine()
	await settle(10)
	check(str(app.last_error).is_empty(), "%s accepté (%s)" % [nom, app.last_error])

## Panneaux à l'écran, choix et personne d'une ligne sans chevauchement, libellés entiers.
func tient(taille: Vector2i) -> void:
	var cadre := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for nom in ["RespQuiFaitQuoi", "RespListe", "RespReprendre", "StaffVue_responsabilites", "StaffVue_services", "StaffVue_tous", "RespFiltre_tout", "RespFiltre_club"]:
		var bloc := noeud(nom)
		check(bloc != null and bloc.is_visible_in_tree() and cadre.grow(1.0).encloses(bloc.get_global_rect()), "%s : %s à l'écran" % [taille, nom])
	check(not app.body_scroll.get_v_scroll_bar().visible, "%s : la page ne défile pas, seule la liste" % taille)
	var liste := noeud("RespListe").get_global_rect()
	for t: Dictionary in Resp.taches(app):
		var choix := noeud("RespChoix_" + str(t.cle))
		var avec := noeud("RespAvec_" + str(t.cle))
		check(choix != null and avec != null, "%s : ligne %s présente" % [taille, t.cle])
		if choix == null or avec == null: continue
		var a := choix.get_global_rect()
		check(a.end.x <= avec.get_global_rect().position.x + 1.0, "%s : %s, le choix ne couvre pas la personne" % [taille, t.cle])
		check(a.position.x >= liste.position.x and avec.get_global_rect().end.x <= liste.end.x + 1.0, "%s : %s dans le panneau" % [taille, t.cle])
		for b: Button in choix.find_children("Resp_*", "Button", true, false):
			var largeur := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			check(largeur <= b.size.x + 1.0, "%s : libellé « %s » entier" % [taille, b.text])
	var consigne := noeud("RespConsigne")
	if consigne != null:
		check(consigne.get_global_rect().position.x >= noeud("RespChoix_contratsJoueurs").get_global_rect().end.x, "%s : consigne après le choix" % taille)
		check(consigne.get_global_rect().end.x <= noeud("RespAvec_contratsJoueurs").get_global_rect().position.x + 1.0, "%s : consigne avant la personne" % taille)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	Resp = load("res://ui/immersive08/staff_responsabilites.gd")
	Choix = load("res://ui/choix_match.gd")
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 29, "start": "veille"}), "Carrière créée")
	await wait_engine()
	# La conférence d'arrivée refuse tout réglage tant qu'elle attend : on la tient d'abord.
	var Rooms: GDScript = load(get_script().resource_path.get_base_dir().path_join("helpers/contextual_flow.gd"))
	if not await Rooms.settle_club_meetings(app, self, check):
		finir()
		return
	await wait_engine()
	app._navigate("Staff"); await settle(16); await wait_engine()
	await cliquer("StaffVue_responsabilites")
	check(noeud("RespListe") != null, "Onglet Responsabilités ouvert")
	if noeud("RespListe") == null:
		finir()
		return
	var cles: Array = Resp.taches(app).map(func(t: Dictionary): return t.cle)
	for cle in ["officiels", "feuille", "briefing", "consignes", "finisseurs", "seances", "training", "individuel", "charges", "medical", "courrier", "ete", "jeunes", "contratsJoueurs", "contratsStaff", "offres", "ventes", "prets"]:
		check(cle in cles, "Tâche proposée : %s (%s)" % [cle, cles])
	# Une carrière où l'on n'a rien touché : seuls les réglages déjà en place sont au staff.
	var confiees: Array = Resp.taches(app).filter(func(t: Dictionary): return t.delegue).map(func(t: Dictionary): return t.cle)
	confiees.sort()
	var attendues: Array = ["contratsJoueurs", "contratsStaff", "finisseurs"]
	if tache("feuille").delegue: attendues.append("feuille")
	attendues.sort()
	check(confiees == attendues, "Au départ, rien de nouveau n'est confié (%s)" % [confiees])
	check((noeud("RespCompteStaff") as Label).text == str(confiees.size()), "Compteur du staff")

	for taille: Vector2i in TAILLES:
		await taille_ecran(taille)
		app._navigate("Staff"); await settle(16); await wait_engine()
		tient(taille)
		await capture("responsabilites-depart")

	# Chaque ligne : un clic confie, le jeu l'enregistre ; un second clic ne change rien.
	for cle: String in cles:
		var t := tache(cle)
		if t.is_empty() or t.bloque: continue
		var cible := "staff"
		if str(t.valeur) == "staff": cible = "manuel" if cle == "feuille" and t.choix.size() == 3 else "moi"
		await cliquer("Resp_%s_%s" % [cle, cible])
		check(str(tache(cle).get("valeur", "")) == cible, "%s : « %s » enregistré (%s)" % [cle, cible, app.model.get("error", "")])
		if cible != "staff":
			await cliquer("Resp_%s_staff" % cle)
			check(str(tache(cle).get("valeur", "")) == "staff", "%s : rendu au staff" % cle)
		await cliquer("Resp_%s_staff" % cle)
		check(str(tache(cle).get("valeur", "")) == "staff", "%s : second clic sans effet" % cle)
	check(Choix.qui(app) == "staff", "« Matchs officiels » présélectionne la barre")
	var consigne := noeud("RespConsigne") as OptionButton
	check(consigne != null and not consigne.disabled, "Consigne réglable quand le directeur s'en charge")
	if consigne != null:
		consigne.select(2)
		consigne.item_selected.emit(2)
		await wait_engine()
		check(str(tache("contratsJoueurs").get("consigne", "")) == "jeunes", "Consigne enregistrée")

	for taille: Vector2i in TAILLES:
		await taille_ecran(taille)
		app._navigate("Staff"); await settle(16); await wait_engine()
		tient(taille)
		await capture("responsabilites-staff")
		var defile := noeud("RespTaches") as ScrollContainer
		defile.scroll_vertical = 100000
		await settle(10)
		await capture("responsabilites-bas")
		defile.scroll_vertical = 0
		await settle(6)

	# La personne : la fiche ouvre le menu des visages, un clic désigne, « Le staff choisit » revient au réglage d'avant.
	for cle: String in ["officiels", "feuille", "consignes", "seances", "training", "individuel", "charges", "briefing"]:
		check((tache(cle).get("candidats", []) as Array).size() > 1 and noeud("RespQui_" + cle) != null, "Menu des visages : %s" % cle)
	check(noeud("RespQui_courrier") == null and noeud("RespQui_finisseurs") == null and noeud("RespQui_medical") == null, "Pas de menu là où la personne ne change rien")
	check(noeud("RespNiveau_charges") == null, "Pas de lettre tant que le niveau ne compte pas")
	for taille: Vector2i in TAILLES:
		await taille_ecran(taille)
		app._navigate("Staff"); await settle(16); await wait_engine()
		await cliquer("RespQui_charges")
		var panneau := noeud("RespQuiFenetrePanneau")
		check(panneau != null and Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0).encloses(panneau.get_global_rect()), "%s : menu des visages à l'écran" % taille)
		await capture("responsabilites-visages")
		await cliquer("RespQuiFenetreFermer")
		check(noeud("RespQuiFenetrePanneau") == null, "%s : menu refermé" % taille)
	var autre := str((tache("charges").candidats as Array)[-1].id)
	await cliquer("RespQui_charges")
	await cliquer(("RespPersonne_" + autre).validate_node_name())
	check(str(tache("charges").get("choisi", "")) == autre and str((tache("charges").avec as Dictionary).get("id", "")) == autre, "Personne désignée")
	check(noeud("RespNiveau_charges") != null, "La lettre apparaît : son niveau compte")
	await capture("responsabilites-personne")
	await cliquer("RespQui_charges")
	await cliquer("RespPersonne_staff")
	check(str(tache("charges").get("choisi", "")).is_empty(), "Retour au choix du staff")

	# Filtre par famille.
	await cliquer("RespFiltre_semaine")
	check(noeud("RespTache_seances") != null and noeud("RespTache_officiels") == null, "Filtre « La semaine »")
	await capture("responsabilites-filtre")
	await cliquer("RespFiltre_tout")

	# Recrutement : les trois lignes et la consigne des offres.
	await cliquer("RespFiltre_recrutement")
	check(noeud("RespTache_offres") != null and noeud("RespTache_ventes") != null and noeud("RespTache_prets") != null and noeud("RespTache_seances") == null, "Filtre « Recrutement »")
	var offres := noeud("RespConsigneOffres") as OptionButton
	check(offres != null and not offres.disabled, "Consigne des offres réglable")
	if offres != null:
		offres.select(1)
		offres.item_selected.emit(1)
		await wait_engine()
		check(str(tache("offres").get("consigne", "")) == "tout", "Consigne des offres enregistrée")
	for taille: Vector2i in TAILLES:
		await taille_ecran(taille)
		app._navigate("Staff"); await settle(16); await wait_engine()
		check(noeud("RespConsigneOffres").get_global_rect().position.x >= noeud("RespChoix_offres").get_global_rect().end.x and noeud("RespConsigneOffres").get_global_rect().end.x <= noeud("RespAvec_offres").get_global_rect().position.x + 1.0, "%s : consigne des offres à sa place" % taille)
		await capture("responsabilites-recrutement")
	await cliquer("RespFiltre_tout")

	# Tout reprendre.
	await cliquer("RespReprendre")
	var restantes: Array = Resp.taches(app).filter(func(t: Dictionary): return t.delegue).map(func(t: Dictionary): return t.cle)
	check(restantes.is_empty(), "Tout reprendre (%s)" % [restantes])
	check((noeud("RespCompteStaff") as Label).text == "0", "Compteur remis à zéro")
	check(Choix.qui(app) == "moi", "Matchs officiels repris aussi")

	# Le lien de la barre « Qui mène le match ? » ouvre l'onglet.
	app.management_ui.erase("staff_services_vue")
	app._navigate("Préparation"); await settle(16); await wait_engine()
	var lien := noeud("QuiMeneReglages") as Button
	check(lien != null, "Lien « Réglages du staff » sur la barre")
	await capture("preparation-lien")
	if lien != null:
		lien.pressed.emit()
		await settle(20); await wait_engine()
		check(app.route == "Staff" and noeud("RespListe") != null, "Le lien ouvre les Responsabilités")
	finir()

func finir() -> void:
	print("RESPONSABILITES ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
