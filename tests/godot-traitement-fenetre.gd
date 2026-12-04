extends SceneTree
## Fenêtre TRAITEMENT de « Continuer » (lot L3 « le temps qui défile », maquette de Léo du 04/12/2026, choix A) dans le vrai
## jeu, worker réel, carrière Monde au 13/07/2026 : fenêtre posée sur l'écran pendant l'avance avec ses 4 zones (carte du
## jour, nouveaux messages, actualité, calendrier de 2 semaines), messages avec leur heure groupés par jour, croix =
## fenêtre fermée + barre en TRAITEMENT + arrêt au plus tôt (aucune journée après la fermeture), mode calme.
## CD_TRAITEMENT_CAPTURES=<dossier> : captures de la fenêtre en 1280×720 et 2560×1440 (rendu fenêtré requis).
const Flow = preload("helpers/contextual_flow.gd")
const Progression = preload("res://ui/career_progression.gd")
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

func n(parent: Node, nom: String) -> Control:
	return parent.find_child(nom, true, false) as Control

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func libelle() -> String:
	var b := app.find_child("ImmersiveContinue", true, false) as Button
	var l := b.get_node_or_null("ContinueLabel") as Label if b != null else null
	return l.text if l != null else ""

## Prépare le Bureau et clique sur Continuer.
func cliquer_continuer() -> bool:
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(3)
	var b := app.find_child("ImmersiveContinue", true, false) as Button
	# MESSAGES (courriers de la dernière avance non lus) : l'appui ouvre la Réception, puis retour au Bureau.
	if b != null and libelle() == "MESSAGES":
		b.pressed.emit()
		await settle(4)
		app._navigate("Bureau")
		await settle(3)
		b = app.find_child("ImmersiveContinue", true, false) as Button
	if b == null or b.disabled or libelle() != "CONTINUER": return false
	b.pressed.emit()
	await settle(2)
	return true

## Messages de la liste : [[jour, heure, titre], …] dans l'ordre affiché ; vérifie qu'un titre de jour précède chaque groupe.
func messages_affiches(fenetre: Control) -> Array:
	var liste := n(fenetre, "ContinueProgressMessagesList")
	var out: Array = []
	var jour := ""
	if liste == null: return out
	for c in liste.get_children():
		if c.is_queued_for_deletion(): continue
		if c is Label: jour = (c as Label).text
		elif c is PanelContainer:
			out.append([jour, (n(c, "ContinueProgressMessageHour") as Label).text, (n(c, "ContinueProgressMessageTitle") as Label).text])
	return out

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	if is_instance_valid(app.coach): app.coach.close()
	var fenetre: Control = app.continue_progress
	# 1. Pendant l'avance : fenêtre posée sur l'écran (pas plein cadre), quatre zones.
	check(await cliquer_continuer(), "Continuer disponible au Bureau")
	check(fenetre.visible and fenetre.running, "Fenêtre affichée dès le clic")
	var carte: Control = fenetre.card
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	var r := carte.get_global_rect()
	check(ecran.encloses(r) and r.size.x < ecran.size.x * 0.9 and r.size.y < ecran.size.y * 0.9, "Fenêtre posée sur l'écran : %s" % str(r))
	check(n(carte, "ContinueProgressKicker") != null and (n(carte, "ContinueProgressKicker") as Label).text == "TRAITEMENT", "Titre TRAITEMENT")
	var croix := n(carte, "ContinueProgressStop") as Button
	check(croix != null and croix.is_visible_in_tree() and croix.text == "✕", "Croix de fermeture")
	for zone: String in ["ContinueProgressSheet", "ContinueProgressMessages", "ContinueProgressNews", "ContinueProgressCalendar"]:
		var z := n(carte, zone)
		check(z != null and z.is_visible_in_tree() and r.grow(1.0).encloses(z.get_global_rect()), "Zone présente dans la fenêtre : " + zone)
	var date_carte := "%s %s %s" % [fenetre.sheet_weekday.text, fenetre.sheet_day.text, fenetre.sheet_month.text]
	check(date_carte.begins_with("LUN. 13 JUIL.") or fenetre.sheet_day.text.is_valid_int(), "Carte du jour : date en capitales (%s)" % date_carte)
	var adv := n(carte, "ContinueProgressNextOpponent") as Label
	check(adv != null and (adv.text.contains("(dom.)") or adv.text.contains("(ext.)")) and adv.text.contains(" · "), "Prochain match : adversaire (dom./ext.) · délai (%s)" % (adv.text if adv != null else "absent"))
	var grille := n(carte, "ContinueProgressCalendarGrid") as GridContainer
	var cases := grille.get_children().filter(func(c): return str(c.name).begins_with("ContinueProgressDay_")) if grille != null else []
	check(grille != null and grille.columns == 7 and cases.size() == 14, "Calendrier : 2 lignes de 7 jours (%d)" % cases.size())
	check(n(grille, "ContinueProgressMatch") != null or n(grille, "ContinueProgressSession") != null, "Calendrier : séances ou match")
	var actu_titre := n(carte, "ContinueProgressNewsTitle") as Label
	var image := n(carte, "ContinueProgressNewsImage") as TextureRect
	check(actu_titre != null and not actu_titre.text.is_empty() and image != null and image.texture != null, "Actualité illustrée : titre et image")
	for l: Label in carte.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and not l.text.is_empty():
			check(float(l.get_theme_font_size("font_size")) * carte.scale.y >= 11.99, "Texte lisible (%s, %.1f px)" % [l.name, l.get_theme_font_size("font_size") * carte.scale.y])
			for interdit: String in ["Le temps passe", "Passage au jour", "Échap :", "Plus long que prévu"]:
				check(not l.text.contains(interdit), "Aucune phrase explicative (%s : %s)" % [l.name, l.text])
	await wait_idle()
	await settle(2)
	check(fenetre.visible and not fenetre.running and not fenetre.title.text.is_empty(), "Arrivée : motif d'arrêt dans la fenêtre (%s)" % fenetre.title.text)
	check((n(carte, "ContinueProgressClose") as Button).is_visible_in_tree(), "Arrivée : croix pour fermer")
	# 2. Messages avec leur heure, groupés par jour (le plus récent d'abord) : Continuer jusqu'à ce que des courriers arrivent.
	var vus: Array = messages_affiches(fenetre)
	for essai in 8:
		if not vus.is_empty(): break
		fenetre.dismiss()
		if not await cliquer_continuer(): break
		await wait_idle()
		await settle(2)
		vus = messages_affiches(fenetre)
	check(not vus.is_empty(), "Nouveaux messages arrivés pendant l'avance")
	var heures_ok := true
	var groupes_ok := true
	for m: Array in vus:
		heures_ok = heures_ok and RegEx.create_from_string("^\\d\\d:\\d\\d$").search(str(m[1])) != null
		groupes_ok = groupes_ok and not str(m[0]).is_empty()
	check(heures_ok, "Chaque message porte son heure : " + str(vus))
	check(groupes_ok, "Chaque message est rangé sous un titre de jour : " + str(vus))
	var heures_moteur: Dictionary = app.model.get("meta", {}).get("horloge", {}).get("courriers", {})
	check(not heures_moteur.is_empty() and vus.all(func(m): return heures_moteur.values().has(str(m[1]))), "Heures du moteur (meta.horloge.courriers)")
	fenetre.dismiss()
	# 3. Croix pendant l'avance : fenêtre cachée, barre en TRAITEMENT, arrêt au plus tôt (aucun jour après la fermeture).
	var tranches: Array[String] = []
	var apres_fermeture: Array[String] = []
	var ferme := [false]
	var suivi := func(p: Dictionary):
		tranches.append(str(p.get("today", "")))
		if ferme[0]: apres_fermeture.append(str(p.get("today", "")))
	app.bridge.progressed.connect(suivi)
	var depart := today()
	check(await cliquer_continuer(), "Continuer pour l'essai de fermeture")
	depart = str(fenetre._from)
	croix = n(carte, "ContinueProgressStop") as Button
	croix.pressed.emit()
	ferme[0] = true
	await settle(2)
	check(not fenetre.visible and fenetre.stopping, "Croix : fenêtre fermée, arrêt demandé")
	check(app.waiting and libelle() == "TRAITEMENT", "Croix : le temps continue dans la barre (« %s »)" % libelle())
	await wait_idle()
	app.bridge.progressed.disconnect(suivi)
	var info: Dictionary = app.model.get("meta", {}).get("advanceUntilEvent", {})
	var dernier: String = tranches.back() if not tranches.is_empty() else depart
	check(apres_fermeture.size() <= 1, "Aucune tranche entamée après la fermeture : " + str(apres_fermeture))
	check(today() == dernier or str(info.get("stop", {}).get("kind", "")) != "arret", "Arrêt au plus tôt : arrivée le jour atteint à la fermeture (%s ; tranches %s)" % [today(), str(tranches)])
	check(not fenetre.visible, "Fenêtre fermée : elle ne revient pas à l'arrivée")
	# 4. Mode calme : rond immobile, messages sans fondu.
	app.user_preferences.data.reduced_motion = true
	check(await cliquer_continuer(), "Continuer en mode calme")
	check(fenetre.visible and not fenetre.bar.motion and not fenetre.bar.is_processing(), "Mode calme : le rond ne tourne pas")
	check(is_equal_approx(fenetre.modulate.a, 1.0), "Mode calme : fenêtre sans fondu")
	fenetre.advance_to({"today": fenetre._today, "days": 0, "messages": [{"id": "calme-1", "date": fenetre._today, "heure": "10:05", "categorie": "staff", "categorieLabel": "Staff", "expediteur": "Staff", "sujet": "Calme"}]})
	var lignes := n(carte, "ContinueProgressMessagesList").get_children().filter(func(c): return c is PanelContainer and not c.is_queued_for_deletion())
	check(not lignes.is_empty() and lignes.all(func(c): return is_equal_approx((c as Control).modulate.a, 1.0)), "Mode calme : messages sans glisser ni fondu")
	await wait_idle()
	app.user_preferences.data.reduced_motion = false
	var dossier := OS.get_environment("CD_TRAITEMENT_CAPTURES")
	if not dossier.is_empty(): await captures(dossier)
	finish()

## Fenêtre ouverte sur le Bureau avec les courriers réels de la carrière (heures du moteur), actualité et calendrier.
func captures(dossier: String) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var fenetre: Control = app.continue_progress
	await Flow.settle_club_meetings(app, self, check)
	fenetre.dismiss()
	app._navigate("Bureau")
	await settle(4)
	# Calendrier de la capture : Continuer jusqu'à moins d'une semaine du prochain match (séances et match visibles).
	for essai in 12:
		fenetre._model = app.model
		fenetre._today = today()
		var f: Dictionary = fenetre._prochain_match()
		if f.is_empty() or fenetre._day_number(str(f.date).left(10)) - fenetre._day_number(today()) <= 6: break
		if not await cliquer_continuer(): break
		await wait_idle()
		fenetre.dismiss()
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(4)
	var heures: Dictionary = app.model.get("meta", {}).get("horloge", {}).get("courriers", {})
	var courriers: Array = []
	for m: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []).slice(0, 8):
		courriers.append({"id": m.id, "date": m.date, "heure": str(heures.get(m.id, "")), "categorie": m.get("categorie", ""), "categorieLabel": m.get("categorieLabel", ""), "expediteur": m.get("expediteur", ""), "sujet": m.get("sujet", "")})
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(6)
		var ctx: Dictionary = app._continue_context()
		ctx.date = str(courriers.back().date) if not courriers.is_empty() else today()
		fenetre.begin(ctx, false)
		fenetre.advance_to({"today": today(), "days": 3, "messages": courriers})
		await settle(8)
		var carte: Control = fenetre.card
		var r := carte.get_global_rect()
		check(Rect2(Vector2.ZERO, Vector2(taille)).encloses(r), "%d : fenêtre entière à l'écran %s" % [taille.x, str(r)])
		var liste := n(carte, "ContinueProgressMessagesList")
		var defilement := liste.get_parent() as Control
		check(r.grow(1.0).encloses(defilement.get_global_rect()), "%d : liste des messages dans la fenêtre" % taille.x)
		for l: Label in carte.find_children("*", "Label", true, false):
			if not l.is_visible_in_tree() or l.text.is_empty(): continue
			# Messages : la liste défile, seuls ceux de la partie visible comptent.
			if liste.is_ancestor_of(l) and not defilement.get_global_rect().intersects(l.get_global_rect()): continue
			if not liste.is_ancestor_of(l): check(r.grow(1.0).encloses(l.get_global_rect()), "%d : %s dans la fenêtre" % [taille.x, l.name])
			if l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(largeur <= l.size.x + 1.0, "%d : %s non coupé (%s)" % [taille.x, l.name, l.text])
			check(float(l.get_theme_font_size("font_size")) * carte.scale.y >= 11.99, "%d : %s lisible" % [taille.x, l.name])
		var image := root.get_texture().get_image()
		var fichier := "%s/traitement-%d.png" % [dossier, taille.x]
		check(image != null and image.save_png(fichier) == OK, "Capture : " + fichier)
		fenetre.dismiss()
	root.size = Vector2i(1920, 1080)
	await settle(4)

func finish() -> void:
	if failures.is_empty(): print("Fenêtre Traitement Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre Traitement Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
