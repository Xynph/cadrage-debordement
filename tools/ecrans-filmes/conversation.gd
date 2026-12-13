extends SceneTree
## Écran de conversation (lot 2) filmé dans le VRAI jeu : importe la carrière préparée par preparer-conversation.cjs (un joueur a
## demandé à voir le manager), ouvre Vestiaire › Entretiens, clique « Le recevoir », puis clique de vraies pilules (vrai moteur)
## jusqu'à la fin ; captures du panneau au milieu de l'échange et à la fin, à chaque taille demandée, et vérifications dans le
## jeu même (avance bloquée, bilan en tendances, bouton Fermer). Le profil est jetable (CD_GODOT_DATA_DIR obligatoire).
##
##   godot --path native/godot --rendering-driver opengl3 --audio-driver Dummy --windowed --script tools/ecrans-filmes/conversation.gd -- \
##     --sortie <dossier> --export <carriere.json> [--tailles 2560x1440,1280x720] [--choix 0,1,0,0] [--staff …] [--courrier temps_jeu|cadre] [--groupe 1]
##
## Point d'entrée : scripts/conversation-filmee.ps1 (bureau séparé, son coupé). Chaque taille réimporte la carrière : l'entretien
## d'un joueur est unique par semaine.
var app: Control
var verifs := 0
var echecs: Array[String] = []
## Lot 5 : tailles où le pied de page était visible avant la scène, caché pendant et revenu après (au moins une exigée).
var pied_verifie := 0

func _initialize() -> void: call_deferred("run")

func verifier(ok: bool, message: String) -> void:
	verifs += 1
	print("CONVERSATION_FILMEE ", "ok " if ok else "ECHEC ", message)
	if not ok: echecs.append(message)

func profil() -> String:
	var dossier := OS.get_environment("CD_GODOT_DATA_DIR").strip_edges()
	if dossier.replace("\\", "/").trim_suffix("/").get_file() != "PrototypeGodot": dossier = dossier.path_join("PrototypeGodot")
	return dossier

func stabiliser() -> void:
	await create_timer(0.15).timeout
	for k in 8: await process_frame
	var limite := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	for k in 4: await process_frame

func fermer_aide() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func appliquer_taille(taille: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = taille
	DisplayServer.window_set_size(taille)
	await create_timer(0.3).timeout
	await stabiliser()

func image_stable() -> Image:
	var precedente: Image = null
	for essai in 8:
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		if image != null and precedente != null and image.get_data() == precedente.get_data(): return image
		if image != null: precedente = image
		await create_timer(0.25).timeout
	return precedente

func capturer(sortie: String, nom: String, taille: Vector2i) -> void:
	fermer_aide()
	await stabiliser()
	var image := await image_stable()
	var fichier := "%s-%d.png" % [nom, taille.x]
	if image == null or image.save_png(sortie.path_join(fichier)) != OK: verifier(false, "capture " + fichier)
	else: print("CONVERSATION_FILMEE capture ", fichier, " ", image.get_size())

func importer(export: String) -> bool:
	if not app._command("import", {"text": FileAccess.get_file_as_string(export)}): return false
	var limite := Time.get_ticks_msec() + 180000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	if not app._has_career(): return false
	if app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") is Dictionary:
		var salles = load("res://qa_runner.gd")
		await salles.settle_club_meetings(app, self, func(_ok: bool, _message: String): pass)
		if app.timer.is_stopped(): app.timer.start()
	await stabiliser()
	return true

func panneau() -> Control:
	return app.get_node_or_null("ConversationEcran") as Control

## Pied de page des raccourcis (« Espace Continuer · ... ») : le nœud du vrai jeu, ou à défaut le Label dont le texte est celui de la table.
func pied_raccourcis() -> Control:
	var pied := app.find_child("ImmersiveShortcuts", true, false) as Control
	if pied != null: return pied
	var attendu: String = load("res://ui/raccourcis_clavier.gd").pied_de_page()
	for n: Node in app.find_children("*", "Label", true, false):
		if (n as Label).text == attendu: return n as Control
	return null

func phrases_libres() -> Array:
	var p := panneau()
	if p == null: return []
	return p.find_children("ConversationPhrase_*", "Button", true, false).filter(func(b: Variant): return not (b as Button).disabled)

## Lot 4 (--staff adjoint,medical,preparateur : un ou plusieurs rôles) : fiche du membre du staff avec sa carte « Discuter », puis le même panneau
## jusqu'à la fin, en suivant son conseil dès qu'il est proposé (sinon la conclusion) ; captures fiche, ouverture, milieu, fin.
func filmer_staff(o: Dictionary, taille: Vector2i, role: String) -> void:
	var donnees: Variant = app.model.get("clubLife", {}).get("conversationsStaff")
	var discussions: Array = donnees.get("discussions", []) if donnees is Dictionary else []
	var choisies := discussions.filter(func(d: Variant): return d is Dictionary and str(d.get("role", "")) == role)
	verifier(not choisies.is_empty(), "un membre du staff (%s) peut être reçu (%d discussion)" % [role, discussions.size()])
	if choisies.is_empty(): return
	var d: Dictionary = choisies[0]
	var Fiche = load("res://ui/conversation_fiche.gd")
	var membre: Dictionary = Fiche.membre_staff(app.model, str(d.get("staffId", "")))
	if membre.is_empty(): membre = Fiche.membre_staff(app.model, str(d.get("sourceId", "")))
	verifier(not membre.is_empty(), "membre du staff trouvé dans le modèle")
	if membre.is_empty(): return
	app.navigation_controller.open_entity({"kind": "staff", "id": str(membre.get("id", ""))})
	await stabiliser()
	fermer_aide()
	var jour: String = str(app.model.get("meta", {}).get("calendarToday", ""))
	var carte := app.find_child("ConversationStaffOuvrir", true, false) as Button
	verifier(carte != null and not carte.disabled, "carte « Discuter » sur la fiche du staff")
	if carte == null: return
	await capturer(o.sortie, "staff-%s-fiche" % role, taille)
	# Le pied de page n'est affiché que si la largeur le permet (absent en 1920 sur cette fiche) : on retrouve après Fermer l'état d'avant.
	var pied_avant := pied_raccourcis()
	var visible_avant := pied_avant != null and pied_avant.is_visible_in_tree()
	carte.pressed.emit()
	await stabiliser()
	verifier(panneau() != null, "le panneau de droite est ouvert")
	verifier(app.primary_text() == "ACTION À FAIRE", "Continuer devient « ACTION À FAIRE » pendant l'entretien (%s)" % app.primary_text())
	var pied := pied_raccourcis()
	verifier(pied != null, "pied de page des raccourcis trouvé dans le vrai jeu")
	verifier(pied != null and not pied.is_visible_in_tree(), "pied de page des raccourcis caché pendant la scène")
	verifier(phrases_libres().size() >= 2, "pilules de réponse (%d)" % phrases_libres().size())
	await capturer(o.sortie, "staff-%s-ouverture" % role, taille)
	var tour := 0
	var milieu := false
	var courante := func() -> Dictionary:
		var c: Variant = app.model.get("clubLife", {}).get("conversationsStaff", {}).get("courante")
		return c if c is Dictionary else {}
	while panneau() != null and not bool(courante.call().get("fini", false)) and tour < 8:
		var libres := phrases_libres()
		if libres.is_empty(): break
		if tour == 1 and not milieu:
			milieu = true
			await capturer(o.sortie, "staff-%s-milieu" % role, taille)
			app.primary_action()
			await stabiliser()
			verifier(str(app.model.get("meta", {}).get("calendarToday", "")) == jour, "Continuer n'avance pas pendant l'entretien")
			libres = phrases_libres()
		var rang := 0 if tour == 0 else mini(1, libres.size() - 1)
		if tour >= 1:
			for k in libres.size():
				var etiquette := (libres[k] as Button).get_parent().find_child("ConversationPhraseNature", true, false) as Label
				if etiquette != null and (etiquette.text.ends_with("CONCLURE") or etiquette.text.ends_with("TRANCHER")) and rang == mini(1, libres.size() - 1): rang = k
		(libres[rang] as Button).pressed.emit()
		await stabiliser()
		tour += 1
	var fin: Dictionary = courante.call()
	verifier(bool(fin.get("fini", false)), "l'entretien va jusqu'à sa fin (%s, suivi %s, après %d échanges)" % [str(fin.get("issue", "")), str(fin.get("suivi", false)), tour])
	verifier(app.actions_obligatoires().is_empty(), "l'avance est rendue à la fin")
	if panneau() == null: return
	var texte := ""
	for l: Node in panneau().find_children("*", "Label", true, false): texte += (l as Label).text + " | "
	print("CONVERSATION_FILMEE textes fin staff : ", texte)
	verifier(panneau().find_child("ConversationFermer", true, false) != null and panneau().find_child("ConversationTendance", true, false) != null, "bilan en tendances et bouton Fermer")
	verifier(RegEx.create_from_string("[+−]\\s?\\d|point|%").search(texte) == null, "aucun chiffre d'effet à l'écran")
	var note := panneau().find_child("ConversationNote", true, false)
	verifier(note != null and not str(note.get_meta("lettre", "")).is_valid_int(), "Niveau du staff en lettre")
	await capturer(o.sortie, "staff-%s-fin" % role, taille)
	(panneau().find_child("ConversationFermer", true, false) as Button).pressed.emit()
	await stabiliser()
	verifier(panneau() == null, "Fermer ferme le panneau")
	pied = pied_raccourcis()
	verifier(pied != null and pied.is_visible_in_tree() == visible_avant, "pied de page revenu comme avant la scène (%s)" % ("visible" if visible_avant else "masqué par la largeur"))
	verifier(not visible_avant or pied.is_visible_in_tree(), "pied de page revenu")

## Lot 5 (--courrier temps_jeu|cadre) : la Réception sur le courrier où il demande à te voir, bouton « Le recevoir », le même panneau
## jusqu'à la fin, puis la Réception après (courrier répondu « Le recevoir », ou « Le recevoir tout de suite » sur une bonne fin du
## cadre). Captures réception, ouverture, milieu, fin, après.
## Pied de page des raccourcis : trouvé à chaque taille, caché pendant, revenu comme avant ; s'il est masqué par la largeur
## (1920 sur la Réception), il doit l'être aussi après, et au moins une taille doit le montrer visible avant et après (sinon échec).
func filmer_courrier(o: Dictionary, taille: Vector2i) -> void:
	var sujet := "cadre" if str(o.courrier) == "cadre" else "temps_jeu"
	var courriers: Array = app.model.get("clubLife", {}).get("conversations", {}).get("courriers", [])
	var choisis := courriers.filter(func(d: Variant): return d is Dictionary and str(d.get("sujet", "")) == sujet)
	verifier(not choisis.is_empty(), "un courrier « %s » peut être reçu (%d courrier)" % [sujet, courriers.size()])
	if choisis.is_empty(): return
	var mail_id := str(choisis[0].mailId)
	app._reset_reception(mail_id)
	app._navigate("Réception", false)
	await stabiliser()
	fermer_aide()
	var jour: String = str(app.model.get("meta", {}).get("calendarToday", ""))
	var bouton := app.find_child("InboxClubMailRecevoir", true, false) as Button
	verifier(bouton != null and not bouton.disabled and bouton.text == "Le recevoir", "bouton « Le recevoir » du courrier")
	if sujet == "cadre":
		verifier(app.find_child("InboxClubMailReply_recevoir", true, false) == null and app.find_child("InboxClubMailReply_groupe", true, false) != null, "« Le recevoir tout de suite » remplacé, autres réponses présentes")
	else:
		verifier(app.find_child("InboxClubMailReply_promettre", true, false) != null, "anciennes réponses présentes")
	if bouton == null: return
	await capturer(o.sortie, "courrier-%s-reception" % sujet, taille)
	var pied_avant := pied_raccourcis()
	var visible_avant := pied_avant != null and pied_avant.is_visible_in_tree()
	verifier(pied_avant != null, "pied de page des raccourcis trouvé avant la scène (%s)" % ("visible" if visible_avant else "masqué par la largeur"))
	bouton.pressed.emit()
	await stabiliser()
	verifier(panneau() != null, "le panneau de droite est ouvert")
	verifier(app.primary_text() == "ACTION À FAIRE", "Continuer devient « ACTION À FAIRE » pendant l'entretien (%s)" % app.primary_text())
	var pied := pied_raccourcis()
	verifier(pied != null and not pied.is_visible_in_tree(), "pied de page des raccourcis caché pendant la scène")
	var pastille := panneau().find_child("ConversationSujet", true, false) if panneau() != null else null
	var mots := ""
	if pastille != null:
		for l: Node in pastille.find_children("*", "Label", true, false): mots += (l as Label).text
	verifier(mots.contains("IL A DEMANDÉ À TE VOIR"), "pastille « IL A DEMANDÉ À TE VOIR » (%s)" % mots)
	verifier(phrases_libres().size() >= 2, "pilules de réponse (%d)" % phrases_libres().size())
	await capturer(o.sortie, "courrier-%s-ouverture" % sujet, taille)
	var tour := 0
	var milieu := false
	var courante := func() -> Dictionary:
		var c: Variant = app.model.get("clubLife", {}).get("conversations", {}).get("courante")
		return c if c is Dictionary else {}
	while panneau() != null and not bool(courante.call().get("fini", false)) and tour < 6:
		var libres := phrases_libres()
		if libres.is_empty(): break
		if tour == 1 and not milieu:
			milieu = true
			await capturer(o.sortie, "courrier-%s-milieu" % sujet, taille)
			app.primary_action()
			await stabiliser()
			verifier(str(app.model.get("meta", {}).get("calendarToday", "")) == jour, "Continuer n'avance pas pendant l'entretien")
			libres = phrases_libres()
		var rang := 0
		if tour >= 2:
			for k in libres.size():
				var etiquette := (libres[k] as Button).get_parent().find_child("ConversationPhraseNature", true, false) as Label
				if etiquette != null and etiquette.text.ends_with("CONCLURE"): rang = k
		(libres[rang] as Button).pressed.emit()
		await stabiliser()
		tour += 1
	var fin: Dictionary = courante.call()
	verifier(bool(fin.get("fini", false)) and str(fin.get("courrier", "")) == mail_id, "l'entretien va jusqu'à sa fin (%s après %d échanges)" % [str(fin.get("issue", "")), tour])
	verifier(app.actions_obligatoires().is_empty(), "l'avance est rendue à la fin")
	# Bonne fin du cadre : l'ancienne réponse « Le recevoir tout de suite » (ses effets) ; sinon « Le recevoir ».
	var bonne := sujet == "cadre" and str(fin.get("issue", "")) != "rupture" and str(fin.get("bilan", {}).get("satisfaction", "")).begins_with("▲")
	var attendu := "recevoir" if bonne else "entretien"
	var libelle := "Le recevoir tout de suite" if bonne else "Le recevoir"
	var repondu := false
	for m: Variant in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if m is Dictionary and str(m.get("id", "")) == mail_id: repondu = str(m.get("status", "")) == "repondu" and str(m.get("choice", "")) == attendu
	verifier(repondu, "courrier répondu « %s » à la fin (%s)" % [libelle, str(fin.get("bilan", {}).get("satisfaction", ""))])
	if panneau() == null: return
	var texte := ""
	for l: Node in panneau().find_children("*", "Label", true, false): texte += (l as Label).text + " | "
	print("CONVERSATION_FILMEE textes fin courrier : ", texte)
	verifier(panneau().find_child("ConversationFermer", true, false) != null and panneau().find_child("ConversationTendance", true, false) != null, "bilan en tendances et bouton Fermer")
	verifier(RegEx.create_from_string("[+−]\\s?\\d|point|%").search(texte) == null, "aucun chiffre d'effet à l'écran")
	var note := panneau().find_child("ConversationNote", true, false)
	verifier(note != null and not str(note.get_meta("lettre", "")).is_valid_int(), "Niveau en lettre")
	await capturer(o.sortie, "courrier-%s-fin" % sujet, taille)
	(panneau().find_child("ConversationFermer", true, false) as Button).pressed.emit()
	await stabiliser()
	verifier(panneau() == null, "Fermer ferme le panneau")
	pied = pied_raccourcis()
	verifier(pied != null and pied.is_visible_in_tree() == visible_avant, "pied de page revenu comme avant la scène (%s)" % ("visible" if visible_avant else "masqué par la largeur"))
	if visible_avant and pied != null and pied.is_visible_in_tree(): pied_verifie += 1
	app._reset_reception(mail_id)
	app._navigate("Réception", false)
	await stabiliser()
	fermer_aide()
	verifier(app.find_child("InboxClubMailRecevoir", true, false) == null, "après : plus de bouton « Le recevoir »")
	var faite := app.find_child("InboxReplyDoneLabel", true, false) as Label
	verifier(faite != null and faite.text == libelle, "après : réponse « %s » (%s)" % [libelle, faite.text if faite != null else "absente"])
	await capturer(o.sortie, "courrier-%s-reception-apres" % sujet, taille)

## Lot 6 (--groupe) : la Réception sur l'invitation « Réunion du groupe », le bouton d'ouverture tient la réunion dans le même
## panneau (capitaine en fiche, voix discordante signée de son nom), décision au premier clic (rang de --choix), deux échanges au
## plus, bilan Moral / Cohésion en tendances. Captures réception, ouverture, milieu, fin.
func filmer_groupe(o: Dictionary, taille: Vector2i) -> void:
	var donnees: Variant = app.model.get("clubLife", {}).get("conversationsGroupe")
	var reunions: Array = donnees.get("reunions", []) if donnees is Dictionary else []
	verifier(not reunions.is_empty(), "une réunion du groupe peut se tenir dans le panneau (%d)" % reunions.size())
	if reunions.is_empty(): return
	var invitation := str(reunions[0].invitation)
	app._reset_reception("invitation:" + invitation)
	app._navigate("Réception", false)
	await stabiliser()
	fermer_aide()
	var jour: String = str(app.model.get("meta", {}).get("calendarToday", ""))
	var bouton := app.find_child("InboxOpenSceneInvitation", true, false) as Button
	verifier(bouton != null and not bouton.disabled, "bouton d'ouverture de la réunion en Réception")
	if bouton == null: return
	await capturer(o.sortie, "groupe-reception", taille)
	var pied_avant := pied_raccourcis()
	var visible_avant := pied_avant != null and pied_avant.is_visible_in_tree()
	bouton.pressed.emit()
	await stabiliser()
	verifier(panneau() != null, "le panneau de droite est ouvert")
	verifier(not app.contextual_director.active(), "l'ancien écran de réunion ne s'ouvre pas")
	verifier(app.primary_text() == "ACTION À FAIRE", "Continuer devient « ACTION À FAIRE » pendant la réunion (%s)" % app.primary_text())
	var pied := pied_raccourcis()
	verifier(pied == null or not pied.is_visible_in_tree(), "pied de page des raccourcis caché pendant la scène")
	var mots := ""
	var pastille := panneau().find_child("ConversationSujet", true, false) if panneau() != null else null
	if pastille != null:
		for l: Node in pastille.find_children("*", "Label", true, false): mots += (l as Label).text
	verifier(mots.contains("RÉUNION DU GROUPE"), "pastille « RÉUNION DU GROUPE » (%s)" % mots)
	verifier(phrases_libres().size() == 3, "trois décisions (%d)" % phrases_libres().size())
	await capturer(o.sortie, "groupe-ouverture", taille)
	var courante := func() -> Dictionary:
		var c: Variant = app.model.get("clubLife", {}).get("conversationsGroupe", {}).get("courante")
		return c if c is Dictionary else {}
	var rang := clampi(int(str(o.choix).split(",", false)[0]) if not str(o.choix).is_empty() else 0, 0, 2)
	var tour := 0
	while panneau() != null and not bool(courante.call().get("fini", false)) and tour < 3:
		var libres := phrases_libres()
		if libres.is_empty(): break
		if tour == 1:
			await capturer(o.sortie, "groupe-milieu", taille)
			app.primary_action()
			await stabiliser()
			verifier(str(app.model.get("meta", {}).get("calendarToday", "")) == jour, "Continuer n'avance pas pendant la réunion")
			libres = phrases_libres()
		(libres[clampi(rang if tour == 0 else 0, 0, libres.size() - 1)] as Button).pressed.emit()
		await stabiliser()
		tour += 1
	var fin: Dictionary = courante.call()
	verifier(bool(fin.get("fini", false)) and tour <= 2, "la réunion va jusqu'à sa fin en deux échanges au plus (%d)" % tour)
	verifier(not str(fin.get("decision", "")).is_empty(), "décision prise : %s" % str(fin.get("decision", "")))
	verifier(app.actions_obligatoires().is_empty(), "l'avance est rendue à la fin")
	var tenue := false
	for e: Variant in app.model.get("clubLife", {}).get("sceneInvitations", {}).get("invitations", []):
		if e is Dictionary and str(e.get("id", "")) == invitation: tenue = str(e.get("status", "")) != "pending"
	verifier(tenue, "l'invitation est traitée comme avec l'ancien écran")
	if panneau() == null: return
	var texte := ""
	for l: Node in panneau().find_children("*", "Label", true, false): texte += (l as Label).text + " | "
	print("CONVERSATION_FILMEE textes fin groupe : ", texte)
	for nom: String in ["ConversationFermer", "ConversationDecision", "ConversationTendanceMoral", "ConversationTendanceCohesion"]:
		verifier(panneau().find_child(nom, true, false) != null, "fin : " + nom)
	verifier(RegEx.create_from_string("[+−]\\s?\\d|point|%").search(texte) == null, "aucun chiffre d'effet à l'écran")
	await capturer(o.sortie, "groupe-fin", taille)
	(panneau().find_child("ConversationFermer", true, false) as Button).pressed.emit()
	await stabiliser()
	verifier(panneau() == null, "Fermer ferme le panneau")
	pied = pied_raccourcis()
	verifier(pied == null or pied.is_visible_in_tree() == visible_avant, "pied de page revenu comme avant la scène")

func run() -> void:
	var o := {"sortie": "", "export": "", "tailles": [Vector2i(2560, 1440), Vector2i(1280, 720)], "choix": "0,1,0,0", "discuter": "", "staff": "", "courrier": "", "groupe": false}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size() - 1:
		match args[i]:
			"--sortie": o.sortie = args[i + 1]
			"--export": o.export = args[i + 1]
			"--choix": o.choix = args[i + 1]
			"--discuter": o.discuter = args[i + 1]
			"--staff": o.staff = args[i + 1]
			"--courrier": o.courrier = args[i + 1]
			"--groupe": o.groupe = args[i + 1] == "1"
			"--tailles":
				o.tailles = []
				for t in args[i + 1].split(","):
					var xy := t.to_lower().split("x")
					if xy.size() == 2: o.tailles.append(Vector2i(int(xy[0]), int(xy[1])))
		i += 2
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or DisplayServer.get_name() == "headless" or not FileAccess.file_exists(o.export):
		printerr("CONVERSATION_FILMEE erreur : CD_GODOT_DATA_DIR, affichage réel et --export attendus.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(o.sortie)
	for bus in AudioServer.bus_count: AudioServer.set_bus_mute(bus, true)
	DirAccess.make_dir_recursive_absolute(profil())
	var reglages := FileAccess.open(profil().path_join("interface.json"), FileAccess.WRITE)
	reglages.store_string(JSON.stringify({"version": 1, "volume": 0, "reduced_motion": false, "quality": "balanced", "camera": "tv"}, "  "))
	reglages.close()
	Engine.max_fps = 30
	app = load("res://main.tscn").instantiate()
	app.closing = true
	root.add_child(app)
	for signal_fenetre: Signal in [root.size_changed, root.focus_entered]:
		if signal_fenetre.is_connected(app._keep_filled_display): signal_fenetre.disconnect(app._keep_filled_display)
	await process_frame
	app.closing = false
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	var rangs := str(o.choix).split(",", false)
	for taille: Vector2i in o.tailles:
		if not await importer(o.export):
			printerr("CONVERSATION_FILMEE erreur : import impossible ", app.last_error)
			quit(2)
			return
		await appliquer_taille(taille)
		if not str(o.staff).is_empty():
			# Un rôle par import : une discussion par membre et par semaine, et l'entretien d'un membre bloque les autres.
			var roles := str(o.staff).split(",", false)
			for r in roles.size():
				if r > 0:
					if not await importer(o.export):
						printerr("CONVERSATION_FILMEE erreur : import impossible ", app.last_error)
						quit(2)
						return
					await appliquer_taille(taille)
				await filmer_staff(o, taille, roles[r].strip_edges())
			continue
		if not str(o.courrier).is_empty():
			await filmer_courrier(o, taille)
			continue
		if o.groupe:
			await filmer_groupe(o, taille)
			continue
		# --discuter <sujet> : lot 3, la carte « Discuter » (le manager fait venir un joueur dont la situation donne ce sujet).
		var sujets: Array = app.model.get("clubLife", {}).get("conversations", {}).get("sujets", [])
		var prefixe := ""
		if not str(o.discuter).is_empty():
			sujets = app.model.get("clubLife", {}).get("conversations", {}).get("discussions", []).filter(func(s: Variant): return s is Dictionary and str(s.get("sujet", "")) == str(o.discuter))
			prefixe = "discuter-"
		verifier(sujets.size() >= 1, "un joueur a demandé à voir le manager, ou peut être fait venir (%d sujet)" % sujets.size())
		if sujets.is_empty(): continue
		var joueur := str(sujets[0].playerId)
		app.management_ui["immersive08_locker_tab"] = "people"
		app.management_ui["relationships"] = {"playerId": joueur}
		app._navigate("Vestiaire")
		await stabiliser()
		fermer_aide()
		var jour: String = str(app.model.get("meta", {}).get("calendarToday", ""))
		var carte := app.find_child("DiscussionOuvrir" if not prefixe.is_empty() else "ConversationOuvrir", true, false) as Button
		verifier(carte != null and not carte.disabled, "carte « Le recevoir » ou « Discuter » du Vestiaire")
		if carte == null: continue
		await capturer(o.sortie, prefixe + "vestiaire-entretiens", taille)
		carte.pressed.emit()
		await stabiliser()
		verifier(panneau() != null, "le panneau de droite est ouvert")
		verifier(app.primary_text() == "ACTION À FAIRE", "Continuer devient « ACTION À FAIRE » pendant l'entretien (%s)" % app.primary_text())
		# Trois pilules sur la première réplique.
		verifier(phrases_libres().size() >= 2, "pilules de réponse (%d)" % phrases_libres().size())
		await capturer(o.sortie, prefixe + "conversation-ouverture", taille)
		var tour := 0
		var milieu := false
		while panneau() != null and not bool(app.model.clubLife.conversations.courante.get("fini", false)) and tour < 6:
			var libres := phrases_libres()
			if libres.is_empty(): break
			# Au 2e échange on s'arrête pour la capture « milieu », pilules visibles.
			if tour == 2 and not milieu:
				milieu = true
				await capturer(o.sortie, prefixe + "conversation-milieu", taille)
				app.primary_action()
				await stabiliser()
				verifier(str(app.model.get("meta", {}).get("calendarToday", "")) == jour, "Continuer n'avance pas pendant l'entretien")
				verifier(panneau() != null, "le panneau reste ouvert")
				libres = phrases_libres()
			var rang := clampi(int(rangs[tour]) if tour < rangs.size() else 0, 0, libres.size() - 1)
			# À partir du 3e échange, la conclusion si elle est proposée.
			if tour >= 2:
				for k in libres.size():
					if str(libres[k].name).begins_with("ConversationPhrase_") and (libres[k] as Button).tooltip_text.length() > 0 and libres[k].get_parent().find_child("ConversationPhraseNature", true, false) != null:
						if (libres[k].get_parent().find_child("ConversationPhraseNature", true, false) as Label).text.ends_with("CONCLURE"): rang = k
			(libres[rang] as Button).pressed.emit()
			await stabiliser()
			tour += 1
		var courante: Dictionary = app.model.clubLife.conversations.courante if app.model.clubLife.conversations.courante is Dictionary else {}
		verifier(bool(courante.get("fini", false)), "l'entretien va jusqu'à sa fin (%s après %d échanges)" % [str(courante.get("issue", "")), tour])
		verifier(app.actions_obligatoires().is_empty(), "l'avance est rendue à la fin")
		var texte := ""
		for l: Node in panneau().find_children("*", "Label", true, false): texte += (l as Label).text + " | "
		print("CONVERSATION_FILMEE textes fin : ", texte)
		verifier(panneau().find_child("ConversationFermer", true, false) != null and panneau().find_child("ConversationTendance", true, false) != null, "bilan en tendances et bouton Fermer")
		verifier(RegEx.create_from_string("[+−]\\s?\\d|point").search(texte) == null, "aucun chiffre d'effet à l'écran")
		await capturer(o.sortie, prefixe + "conversation-fin", taille)
		(panneau().find_child("ConversationFermer", true, false) as Button).pressed.emit()
		await stabiliser()
		verifier(panneau() == null, "Fermer ferme le panneau")
	if not str(o.courrier).is_empty(): verifier(pied_verifie > 0, "pied de page vu visible, caché pendant la scène puis revenu à au moins une taille (%d)" % pied_verifie)
	print("CONVERSATION_FILMEE_FIN verifs=%d echecs=%d" % [verifs, echecs.size()])
	app.closing = true
	app.bridge.stop()
	for k in 10: await process_frame
	quit(0 if echecs.is_empty() else 3)
