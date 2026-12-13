extends SceneTree
## Barre du haut « le temps qui défile » (lot L2, maquette de Léo du 04/12/2026) dans le vrai jeu : bloc date (jour, adversaire
## et délai), pastille d'heure, bouton à trois états CONTINUER / TRAITEMENT / MESSAGES, bouton rouge d'action obligatoire
## toujours prioritaire, mode calme sans animation.
## CD_BARRE_CAPTURES=<dossier> : captures de la barre (CONTINUER, TRAITEMENT, MESSAGES ; 1280 et 2560), rendu fenêtré requis.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
	return not app.waiting

func command(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		check(false, "Commande acceptée · " + id)
		return false
	await wait_idle()
	check(app.bridge.last_response_ok, "Worker réel · " + id + " · " + app.last_error)
	return app.bridge.last_response_ok

func n(nom: String) -> Node:
	return app.find_child(nom, true, false)

func bouton() -> Button:
	return n("ImmersiveContinue") as Button

func libelle() -> String:
	return (bouton().get_node("ContinueLabel") as Label).text

func heure_texte() -> String:
	var l := n("BarreHeure") as Label
	return l.text if l != null else ""

func pastille_or() -> bool:
	var p := n("BarreHeurePastille") as Panel
	var l := n("BarreHeure") as Label
	if p == null or l == null: return false
	var style := p.get_theme_stylebox("panel") as StyleBoxFlat
	return style.border_color == Color(Charte.OR) and l.get_theme_color("font_color") == Color(Charte.OR)

func resynchroniser() -> void:
	app._update_live_bar()
	await settle(3)

## Simule « avance en cours » sans lancer le moteur (états de l'interface seulement).
func simuler_attente(oui: bool) -> void:
	app.waiting = oui
	app.last_command = "advance_until_event" if oui else app.last_command
	await resynchroniser()

func attente_obligatoire(nombre: int) -> void:
	var file: Array = []
	for index in nombre: file.append({"id": "club-meeting:test:%d" % index, "kind": "board", "reason": "x", "completed": false})
	app.model.clubLife.clubMeetings.scene = null
	app.model.clubLife.clubMeetings.queue = file
	await resynchroniser()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	app._navigate("Bureau")
	await settle()
	var horloge: Dictionary = app.model.get("meta", {}).get("horloge", {})
	check(str(horloge.get("date", "")) == "2026-07-13" and str(horloge.get("heure", "")).length() == 5, "Le moteur donne l'horloge du jour (%s)" % JSON.stringify(horloge))
	# 1. Repos : CONTINUER, date en capitales, adversaire et délai, heure du moteur sur la pastille grise.
	var b := bouton()
	check(b != null and libelle() == "CONTINUER", "Repos : libellé CONTINUER")
	check(heure_texte() == str(horloge.get("heure", "?")), "Repos : l'heure est celle du moteur (%s / %s)" % [heure_texte(), horloge.get("heure", "?")])
	var jour := n("BarreJour") as Label
	check(jour != null and jour.text == "LUN. 13 JUIL. 2026", "Repos : jour en capitales (« %s »)" % (jour.text if jour != null else "absent"))
	var prochain := n("BarreProchain") as Label
	check(prochain != null and prochain.text.contains(" · ") and n("BarreDelai") != null, "Repos : adversaire et délai (« %s »)" % (prochain.text if prochain != null else "absent"))
	var delai_l := n("BarreDelai") as Label
	if prochain != null and delai_l != null and jour != null:
		var fin_nom := prochain.position.x + prochain.size.x
		check(fin_nom <= delai_l.position.x + 1.0 and prochain.position.x >= jour.position.x - BarreTemps.DEBORD_NOM * C.density - 1.0, "Repos : adversaire sans chevauchement du délai (fin %.0f, délai %.0f)" % [fin_nom, delai_l.position.x])
		var police_nom: Font = prochain.get_theme_font("font")
		var largeur_nom := police_nom.get_string_size(prochain.text, HORIZONTAL_ALIGNMENT_LEFT, -1, prochain.get_theme_font_size("font_size")).x
		check(largeur_nom <= prochain.size.x + 1.0, "Repos : adversaire entier ou raccourci par mots, jamais coupé (« %s », %.0f / %.0f)" % [prochain.text, largeur_nom, prochain.size.x])
	check(not pastille_or() and b.get_node_or_null("ContinueSpinner") == null and b.get_node_or_null("ContinueMessages") == null, "Repos : pastille grise, ni rond ni pastille rouge")
	check((b.get_node("ContinuePlate") as Control).couleur == Color(Charte.OR), "Repos : bouton doré")
	var taille := b.size
	# 3. Mode calme : le rond ne tourne pas et l'heure ne défile pas.
	app._navigate("Bureau")
	await settle(3)
	app.user_preferences.data["reduced_motion"] = false
	await simuler_attente(true)
	var rond := bouton().get_node_or_null("ContinueSpinner") as Control
	check(rond != null and bool(rond.get("anime")), "Mouvement normal : le rond tourne")
	check(app.has_meta("barre_defilement"), "Mouvement normal : un défilement d'heure est lancé")
	# Pendant l'avance, le délai avant le match suit la date atteinte par la tranche (la fenêtre Traitement dit la même chose).
	var depart := str(app.model.meta.get("calendarToday", ""))
	var plus_3 := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(depart + "T12:00:00") + 3 * 86400)
	var attendu := str(BarreTemps.prochain(app.model, plus_3).get("delai", "?"))
	BarreTemps.sur_tranche(app, {"today": plus_3})
	var delai_tranche := app.find_child("BarreDelai", true, false) as Label
	check(delai_tranche != null and delai_tranche.text == attendu and attendu != str(BarreTemps.prochain(app.model).get("delai", "")), "Tranche : le délai suit la date atteinte (« %s » / « %s »)" % [delai_tranche.text if delai_tranche != null else "absent", attendu])
	await simuler_attente(false)
	app.user_preferences.data["reduced_motion"] = true
	await simuler_attente(true)
	rond = bouton().get_node_or_null("ContinueSpinner") as Control
	check(libelle() == "TRAITEMENT" and rond != null and not bool(rond.get("anime")), "Mode calme : le rond ne tourne pas")
	check(not app.has_meta("barre_defilement"), "Mode calme : aucun défilement d'heure")
	await simuler_attente(false)
	app.user_preferences.data["reduced_motion"] = false
	await resynchroniser()
	check(libelle() == "CONTINUER" and bouton().get_node_or_null("ContinueSpinner") == null, "Fin d'attente : retour à CONTINUER, rond retiré")
	# 4. Messages : deux courriers arrivés pendant l'avance, non lus.
	var messages: Array = app.Immersive.Reception._messages(app)
	check(messages.size() >= 2, "Au moins deux courriers en Réception pour l'essai (%d)" % messages.size())
	var connus := {}
	for index in range(2, messages.size()): connus[str(messages[index].id)] = true
	app.set_meta("barre_avance", connus)
	app.Immersive.Reception._state(app).marks.clear()
	await resynchroniser()
	var etat_messages: Button = bouton()
	check(libelle() == "MESSAGES", "Messages : libellé MESSAGES (« %s »)" % libelle())
	var compte := etat_messages.get_node_or_null("ContinueMessages") as Control
	var chiffre := compte.get_node_or_null("ContinueMessagesText") as Label if compte != null else null
	check(chiffre != null and chiffre.text == "2", "Messages : pastille rouge « 2 » (« %s »)" % (chiffre.text if chiffre != null else "absente"))
	check(compte != null and (compte as Control).get("couleur") == Color(Charte.PERTE), "Messages : pastille de la couleur « perte » (rouge réservé)")
	check((etat_messages.get_node("ContinuePlate") as Control).couleur == Color("f2cf6e"), "Messages : fond or clair f2cf6e")
	check(etat_messages.size == taille, "Messages : même taille de bouton")
	# Clic (signal pressed du bouton, comme la souris) : ouvre la Réception.
	etat_messages.pressed.emit()
	await settle(6)
	check(app.route == "Réception", "Messages : le clic ouvre la Réception (%s)" % app.route)
	check(libelle() == "CONTINUER" and not app.has_meta("barre_avance"), "Réception ouverte : retour à CONTINUER (« %s »)" % libelle())
	app._navigate("Bureau")
	await settle(4)
	check(libelle() == "CONTINUER", "Retour au Bureau : toujours CONTINUER")
	# Espace / Entrée (primary_action) : même effet que le clic (choix A du directeur, 04/12, « comme FM »), sans avancer.
	app.set_meta("barre_avance", connus)
	await resynchroniser()
	check(libelle() == "MESSAGES", "Avant Espace : MESSAGES")
	var jour_espace := str(app.model.meta.get("calendarToday", ""))
	app.primary_action()
	await settle(6)
	check(app.route == "Réception" and str(app.model.meta.get("calendarToday", "")) == jour_espace, "Messages : Espace ouvre la Réception sans avancer (%s)" % app.route)
	check(libelle() == "CONTINUER", "Après Espace sur MESSAGES : CONTINUER (« %s »)" % libelle())
	app._navigate("Bureau")
	await settle(4)
	# Un jour passé autrement que par Continuer (« Jour suivant », Ctrl+J) : le compte de l'avance précédente est oublié.
	app.set_meta("barre_avance", connus)
	app.set_meta("barre_avance_fin", "2000-01-01")
	await resynchroniser()
	check(libelle() == "CONTINUER" and not app.has_meta("barre_avance"), "Jour passé hors Continuer : plus de MESSAGES (« %s »)" % libelle())
	# Les courriers lus ne comptent plus : un seul reste non lu.
	app.set_meta("barre_avance", connus)
	var marques: Dictionary = app.Immersive.Reception._state(app).marks
	marques[str(messages[0].id)] = {"read": true}
	await resynchroniser()
	var un := bouton().get_node_or_null("ContinueMessages/ContinueMessagesText") as Label
	check(libelle() == "MESSAGES" and un != null and un.text == "1", "Un courrier lu ne compte plus (« %s »)" % (un.text if un != null else "?"))
	marques[str(messages[1].id)] = {"read": true}
	await resynchroniser()
	check(libelle() == "CONTINUER", "Plus aucun non lu de l'avance : CONTINUER")
	# 5. Le bouton rouge garde la priorité sur tout.
	app.set_meta("barre_avance", connus)
	marques.clear()
	await resynchroniser()
	check(libelle() == "MESSAGES", "Avant le rouge : MESSAGES")
	await attente_obligatoire(1)
	check(libelle() == "ACTION À FAIRE" and (bouton().get_node("ContinuePlate") as Control).couleur == Color(Charte.PERTE), "Rouge prioritaire sur MESSAGES")
	check(bouton().get_node_or_null("ContinueMessages") == null, "Rouge : aucune pastille MESSAGES")
	await simuler_attente(true)
	check(libelle() == "ACTION À FAIRE" and bouton().get_node_or_null("ContinueSpinner") == null, "Rouge prioritaire sur TRAITEMENT")
	await simuler_attente(false)
	app.model.clubLife.clubMeetings.queue = []
	app.remove_meta("barre_avance")
	await resynchroniser()
	check(libelle() == "CONTINUER" and (bouton().get_node("ContinuePlate") as Control).couleur == Color(Charte.OR), "Rouge traité : CONTINUER doré")
	# 5b. Match joué le jour même : l'horloge du moteur reste avant le match, la pastille montre au moins le coup d'envoi + 2 h.
	var temps = load("res://ui/barre_temps.gd")
	var apres := {"club": {"id": 7}, "meta": {"calendarToday": "2026-09-05", "horloge": {"date": "2026-09-05", "heure": "10:45"}},
		"calendar": [{"date": "2026-09-05", "played": true, "kickoffLocal": "15:00", "home": {"id": 7}, "away": {"id": 9}}]}
	check(temps.heure_du_modele(apres) == "17:00", "Match joué ce jour : au moins coup d'envoi + 2 h (%s)" % temps.heure_du_modele(apres))
	apres.meta.horloge.heure = "18:30"
	check(temps.heure_du_modele(apres) == "18:30", "Heure du moteur déjà plus tard : gardée (%s)" % temps.heure_du_modele(apres))
	apres.calendar[0].played = false
	apres.meta.horloge.heure = "10:45"
	check(temps.heure_du_modele(apres) == "10:45", "Match pas encore joué : heure du moteur (%s)" % temps.heure_du_modele(apres))
	check(temps.jour_de_date("2026-09-05") == "SAM. 5 SEPT. 2026" and temps.jour_de_date("2026-09-06") == "DIM. 6 SEPT. 2026", "Jour en capitales : jour court, date, mois court, année")
	# 6. Touche Espace inchangée : la pastille « Espace » reste affichée.
	var indice := bouton().get_node("ContinueHint") as Label
	check(indice.text == "Espace", "Pastille « Espace » conservée")
	var dossier := OS.get_environment("CD_BARRE_CAPTURES")
	if not dossier.is_empty(): await captures(dossier, connus)
	await traitement_reel()
	finish()

func traitement_reel() -> void:
	app._navigate("Bureau")
	await settle(3)
	var b := bouton()
	var taille := b.size
	var heure_depart := heure_texte()
	b.pressed.emit()
	await settle(2)
	check(app.waiting, "L'avance est en cours après le clic")
	check(libelle() == "TRAITEMENT" and b.get_node_or_null("ContinueSpinner") != null, "Traitement : libellé et rond (« %s »)" % libelle())
	check(pastille_or(), "Traitement : pastille d'heure dorée")
	check(b.size == taille, "Traitement : même taille de bouton")
	check(app.has_meta("barre_defilement"), "Traitement : l'heure défile (animation de présentation)")
	await wait_idle()
	var nouvelle: Dictionary = app.model.get("meta", {}).get("horloge", {})
	check(not pastille_or() and heure_texte() == str(nouvelle.get("heure", "?")), "Arrêt : la pastille reprend l'heure du moteur (%s / %s ; départ %s)" % [heure_texte(), nouvelle.get("heure", "?"), heure_depart])
	check(libelle() != "TRAITEMENT" and bouton().get_node_or_null("ContinueSpinner") == null, "Arrêt : plus de TRAITEMENT (« %s »)" % libelle())

func capturer(dossier: String, taille: Vector2i, etat: String) -> void:
	await settle(6)
	var image := root.get_texture().get_image()
	var barre := app.find_child("ImmersiveTopbar", true, false) as Control
	var fichier := "%s/barre-%s-%d" % [dossier, etat, taille.x]
	check(image != null and image.save_png(fichier + "-ecran.png") == OK, "Capture : " + fichier + "-ecran.png")
	if image != null and barre != null:
		var zone := Rect2i(barre.get_global_rect()).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		check(image.get_region(zone).save_png(fichier + "-barre.png") == OK, "Capture : " + fichier + "-barre.png")

func captures(dossier: String, connus: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		app._navigate("Bureau")
		await settle(8)
		var nom := app.find_child("BarreProchain", true, false) as Label
		var recherche := app.find_child("ImmersiveSearch", true, false) as Control
		check(nom != null and nom.text.contains(" · "), "%d : adversaire visible (« %s »)" % [taille.x, nom.text if nom != null else "absent"])
		if nom != null and recherche != null:
			check(nom.get_global_rect().position.x >= recherche.get_global_rect().end.x, "%d : adversaire à droite de la recherche" % taille.x)
		var bande := app.find_child("ImmersiveTopbar", true, false) as Control
		var haut := INF
		var bas := -INF
		for cle in ["BarreJour", "BarreProchain", "BarreDelai"]:
			var l := app.find_child(cle, true, false) as Label
			if l == null or bande == null: continue
			var r := l.get_global_rect()
			haut = minf(haut, r.position.y)
			bas = maxf(bas, r.end.y)
			check(r.position.y >= bande.get_global_rect().position.y and r.end.y <= bande.get_global_rect().end.y, "%d : %s tout entier dans la barre (%.0f-%.0f / %.0f-%.0f)" % [taille.x, cle, r.position.y, r.end.y, bande.get_global_rect().position.y, bande.get_global_rect().end.y])
		var l_jour := app.find_child("BarreJour", true, false) as Label
		var l_nom := app.find_child("BarreProchain", true, false) as Label
		if l_jour != null and l_nom != null:
			var chevauche := l_jour.get_global_rect().end.y - l_nom.get_global_rect().position.y
			check(chevauche <= l_nom.size.y / 3.0, "%d : deux lignes lisibles, pas superposées (%.0f px de recouvrement)" % [taille.x, chevauche])
		if bande != null and haut < INF:
			var marge_haut := haut - bande.get_global_rect().position.y
			var marge_bas := bande.get_global_rect().end.y - bas
			check(absf(marge_haut - marge_bas) <= 3.0, "%d : bloc date centré en hauteur (marges %.0f / %.0f)" % [taille.x, marge_haut, marge_bas])
		await capturer(dossier, taille, "continuer")
		# Traitement : l'écran d'avance est masqué pour montrer la barre.
		await simuler_attente(true)
		if is_instance_valid(app.continue_progress): app.continue_progress.hide()
		await capturer(dossier, taille, "traitement")
		await simuler_attente(false)
		app.set_meta("barre_avance", connus)
		app.Immersive.Reception._state(app).marks.clear()
		await resynchroniser()
		await capturer(dossier, taille, "messages")
		app.remove_meta("barre_avance")
		await resynchroniser()
	root.size = Vector2i(1920, 1080)
	await settle(4)

func finish() -> void:
	if failures.is_empty(): print("Barre du temps Godot · %d contrôles réussis" % checks)
	else: printerr("Barre du temps Godot · %d échec(s) sur %d" % [failures.size(), checks])
	quit(0 if failures.is_empty() else 1)
