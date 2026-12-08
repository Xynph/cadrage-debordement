extends SceneTree
## Contrat du staff « fil de discussion » (profil préparé par tests/godot-staff-negociation.cjs, vrai moteur) : embauche à
## plusieurs tours, accord, prolongation, rupture ; à 1280, 1920 et 2560 sans défilement ni texte coupé.
var app: Control
var sortie := OS.get_environment("CD_STAFF_NEGO_OUTPUT")
var embauche := OS.get_environment("CD_STAFF_NEGO_EMBAUCHE")
var prolonge := OS.get_environment("CD_STAFF_NEGO_PROLONGE")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void:
	# Garde : une erreur de script interrompt le scénario sans fermer le jeu.
	create_timer(420.0).timeout.connect(func(): quit(2))
	call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty() or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(12)
	# Le clic suivant du scénario n'est pas la suite d'un double clic.
	await create_timer(0.7).timeout

func trouver(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func clic(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
		await process_frame
	await poser(4)

func cliquer(nom: String) -> void:
	print("clic ", nom)
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	await clic(bouton.get_global_rect().get_center())

## Deux clics au même endroit sans laisser le moteur répondre : une seule décision, aucune fenêtre de refus.
func double_clic(nom: String) -> void:
	print("double clic ", nom)
	var bouton := trouver(nom) as BaseButton
	verifier(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "commande disponible : " + nom)
	if bouton == null or bouton.disabled: return
	var point := bouton.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion, true)
	await process_frame
	for appuye in [true, false, true, false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appuye
		root.push_input(e, true)
	await attendre_moteur()
	verifier(not app.has_meta("refus_acquitte"), "double clic sur %s sans « Ta décision n'a pas été appliquée » : %s" % [nom, str(app.last_error)])
	if app.has_meta("refus_acquitte"): app.remove_meta("refus_acquitte")

func texte(nom: String) -> String:
	var l := trouver(nom) as Label
	return l.text if l != null else ""

func dossier(id: String) -> Dictionary:
	return app.model.get("clubLife", {}).get("staffNegociation", {}).get("dossiers", {}).get(id, {})

func ouvrir(id: String, renouvellement: bool) -> void:
	load("res://ui/immersive08/club_pages.gd").ouvrir(app, "contrat", {"staff_id": id, "renew": renouvellement})
	await poser(20)

## La page tient dans la fenêtre, sans défilement, aucun texte coupé, aucune commande l'une sur l'autre.
func mise_en_page(taille: Vector2i, nom_capture: String) -> void:
	print("page ", nom_capture, " ", taille.x)
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(6)
	app._render(false)
	await poser(30)
	var suffixe := " (%s à %d)" % [nom_capture, taille.x]
	var page := trouver("StaffNego")
	verifier(page != null, "fil rendu" + suffixe)
	if page == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(taille)).grow(1.0)
	var noeud: Node = page
	while noeud != null and noeud != app:
		if noeud is ScrollContainer:
			var s := noeud as ScrollContainer
			verifier(not s.get_v_scroll_bar().visible and not s.get_h_scroll_bar().visible, "aucun défilement" + suffixe)
		noeud = noeud.get_parent()
	verifier(page.find_children("*", "ScrollContainer", true, false).is_empty(), "aucune zone à défilement" + suffixe)
	for bloc in ["StaffNegoBandeau", "StaffNegoFil", "StaffNegoCout", "StaffNegoAvis", "StaffNegoAutres"]:
		var c := trouver(bloc)
		if c == null and bloc == "StaffNegoAvis" and nom_capture in ["embauche-signee", "prolongation-rompue"]: continue
		verifier(c != null and ecran.encloses(c.get_global_rect()), "%s dans la fenêtre%s : %s" % [bloc, suffixe, str(c.get_global_rect()) if c != null else "absent"])
		if c == null: continue
		for enfant: Node in c.find_children("*", "Control", true, false):
			var e := enfant as Control
			if not e.is_visible_in_tree() or not (e is Button or e is Label or e is Panel): continue
			verifier(c.get_global_rect().grow(2.0).encloses(e.get_global_rect()), "%s sort de %s%s : %s / %s" % [e.name, bloc, suffixe, str(e.get_global_rect()), str(c.get_global_rect())])
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		verifier(l.size.x + 1.0 >= voulu, "texte entier%s : « %s » (%d / %d)" % [suffixe, l.text, int(l.size.x), int(voulu)])
	# Chaque commande de ta réplique tient dans sa carte.
	var replique := trouver("StaffNegoReplique")
	if replique != null:
		for b: Button in replique.find_children("*", "Button", true, false):
			verifier(replique.get_global_rect().grow(1.0).encloses(b.get_global_rect()), "%s sort de ta réplique%s : %s / %s" % [b.name, suffixe, str(b.get_global_rect()), str(replique.get_global_rect())])
	var boutons: Array = page.find_children("StaffNego*", "Button", true, false).filter(func(b: Control): return b.is_visible_in_tree())
	for i in boutons.size():
		for j in range(i + 1, boutons.size()):
			var a: Control = boutons[i]
			var b: Control = boutons[j]
			verifier(not a.get_global_rect().grow(-1.0).intersects(b.get_global_rect().grow(-1.0)), "commandes superposées%s : %s / %s" % [suffixe, a.name, b.name])
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(40)
		verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [nom_capture, taille.x, taille.y])) == OK, "capture" + suffixe)

func trois_tailles(nom: String) -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await mise_en_page(taille, nom)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.timer.stop()
	await attendre_moteur()
	print("moteur prêt ", app.route)
	if OS.get_environment("CD_STAFF_NEGO_PAUVRE") == "1":
		await club_pauvre()
		finir()
		return

	# Embauche : ouverture, offre, contre-offre, milieu, accord.
	await ouvrir(embauche, false)
	verifier(trouver("StaffNego") != null, "le fil remplace le devis")
	verifier(texte("StaffNegoTour") == "Tour 1", "premier tour : " + texte("StaffNegoTour"))
	await trois_tailles("embauche-ouverture")
	var avant := int(trouver("StaffNego_salaire").get_meta("valeur"))
	await cliquer("StaffNego_salaire_moins")
	await poser(10)
	verifier(trouver("StaffNego_salaire") != null and int(trouver("StaffNego_salaire").get_meta("valeur")) < avant, "montant libre abaissé")
	await cliquer("StaffNego_salaire_valeur")
	var saisie := trouver("StaffNego_salaire_saisie") as LineEdit
	verifier(saisie != null, "saisie du montant")
	if saisie != null:
		var voulu := avant - 7
		saisie.text_submitted.emit(str(roundi(float(voulu) * preload("res://ui/salary_display.gd").factor())))
		await poser(10)
		verifier(int(trouver("StaffNego_salaire").get_meta("valeur")) == voulu, "montant au clavier à l’euro près")
	await double_clic("StaffNegoSend")
	var d := dossier(embauche)
	verifier(int(d.get("offres", 0)) == 1, "une seule offre envoyée : %d" % int(d.get("offres", 0)))
	verifier(str(d.get("statut", "")) == "ouvert" and str(d.get("fil", [{}]).back().get("type", "")) == "contre", "contre-offre reçue : " + str(d.get("statut", "")))
	verifier(texte("StaffNegoTour") == "Tour 2", "deuxième tour")
	await double_clic("StaffNegoSplit")
	d = dossier(embauche)
	verifier(int(d.get("offres", 0)) == 2, "couper la poire en deux compte comme une offre")
	await trois_tailles("embauche-tours")
	if str(d.get("statut", "")) == "ouvert":
		await double_clic("StaffNegoAccept")
		d = dossier(embauche)
	verifier(str(d.get("statut", "")) == "accord", "accord signé : " + str(d.get("statut", "")))
	verifier(texte("StaffNegoAccord") == "Signé" and trouver("StaffNegoSend") == null, "page signée sans nouvelle offre")
	var recrute := false
	for team: Dictionary in app.model.clubLife.staffCareer.teams:
		if int(team.id) == int(app.model.club.id): recrute = team.members.any(func(p: Dictionary): return str(p.id) == embauche)
	verifier(recrute, "le candidat est au club")
	await mise_en_page(Vector2i(1920, 1080), "embauche-signee")

	# Prolongation d'un membre en poste puis rupture.
	await ouvrir(prolonge, true)
	await cliquer("StaffNego_salaire_moins")
	await cliquer("StaffNegoSend")
	await attendre_moteur()
	await trois_tailles("prolongation")
	if str(dossier(prolonge).get("statut", "")) == "ouvert":
		await double_clic("StaffNegoBreak")
		verifier(str(dossier(prolonge).get("statut", "")) == "rompu" and texte("StaffNegoAccord") == "Rompu", "rupture en un clic")
		await mise_en_page(Vector2i(1280, 720), "prolongation-rompue")
	await cliquer("ClubRetour")
	verifier(trouver("StaffNego") == null, "retour au staff")

	finir()

## Sa demande est hors de portée : « Reconduire » au coût actuel, en un clic, sans débit.
func club_pauvre() -> void:
	await ouvrir(prolonge, true)
	var v: Dictionary = app.model.clubLife.staffNegociation
	var caisse := int(v.tresorerie)
	verifier(caisse < 50000, "club sans réserve : %d" % caisse)
	verifier(trouver("StaffNegoRenew") != null and trouver("StaffNegoSplit") == null, "la reconduction remplace le milieu")
	verifier(trouver("StaffNegoAccept") != null and (trouver("StaffNegoAccept") as BaseButton).disabled, "sa demande reste hors de portée")
	await trois_tailles("reconduction")
	await double_clic("StaffNegoRenew")
	var d := dossier(prolonge)
	verifier(str(d.get("statut", "")) == "accord" and int(d.get("offres", 0)) == 1, "reconduit en une offre : " + str(d.get("statut", "")))
	verifier(int(app.model.clubLife.staffNegociation.tresorerie) == caisse, "aucun débit")

func finir() -> void:
	print("STAFF_NEGO " + JSON.stringify({"controls": controles, "failures": echecs}))
	app._close(0 if echecs.is_empty() else 1)
