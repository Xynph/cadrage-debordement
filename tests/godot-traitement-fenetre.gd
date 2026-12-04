extends SceneTree
## Fenêtre TRAITEMENT de « Continuer » (lot L3 « le temps qui défile », maquette de Léo du 04/12/2026, choix A) dans le vrai
## jeu, worker réel, carrière Monde au 13/07/2026 : fenêtre posée sur l'écran pendant l'avance avec ses 4 zones (carte du
## jour, nouveaux messages, actualité, calendrier de 2 semaines), messages avec leur heure groupés par jour, croix =
## fenêtre fermée + barre en TRAITEMENT + arrêt au plus tôt (aucune journée après la fermeture), mode calme.
## CD_TRAITEMENT_CAPTURES=<dossier> : captures de la fenêtre en 1280×720 et 2560×1440 (rendu fenêtré requis).
const Flow = preload("helpers/contextual_flow.gd")
const Progression = preload("res://ui/career_progression.gd")
## Jeu réel, avec pour les captures : tranches d'un jour, et une tranche retenue (fenêtre et barre à jour, suite pas encore
## demandée au moteur) le temps d'observer la fenêtre en cours d'avance.
class AppTraitement extends "res://main.gd":
	var tranche_courte := false
	var retenir := false
	var retenue: Variant = null

	func _continue_payload(from_date: String) -> Dictionary:
		var payload := super._continue_payload(from_date)
		if tranche_courte: payload["budgetMs"] = 1
		return payload

	func _continue_progressed(progress: Dictionary) -> void:
		var messages: Array = progress.get("messages", []) if progress.get("messages") is Array else []
		if retenir and retenue == null and (messages.size() >= 2 or int(progress.get("days", 0)) >= 3):
			retenue = progress
			continue_progress.advance_to(progress)
			load("res://ui/barre_temps.gd").sur_tranche(self, progress)
			return
		super._continue_progressed(progress)

	func relacher() -> void:
		retenir = false
		var p: Variant = retenue
		retenue = null
		if p is Dictionary: super._continue_progressed(p)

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
	app.set_script(AppTraitement)
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	if is_instance_valid(app.coach): app.coach.close()
	var fenetre: Control = app.continue_progress
	# 0. Partie neuve, 1280 : Gabi (guide des premiers pas : bulle, flèche, anneau, voile) se retire pendant l'avance,
	# reste retiré tant que la fenêtre est ouverte, et revient à la croix d'arrivée sur le même pas.
	var dossier := OS.get_environment("CD_TRAITEMENT_CAPTURES")
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await create_timer(0.5).timeout
	await settle(3)
	var g = gabi()
	check(g != null and g.visible, "Gabi guide les premiers pas au Bureau")
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app.tranche_courte = true
	app.retenir = true
	check(await cliquer_continuer(), "Continuer avec Gabi à l'écran")
	while app.waiting and app.retenue == null: await process_frame
	await settle(8)
	check(app.retenue != null and fenetre.visible and fenetre.running, "Partie neuve : avance observée")
	check(g != null and not g.visible, "Gabi se retire pendant l'avance (bulle, flèche, anneau, voile)")
	await create_timer(0.5).timeout
	check(g != null and not g.visible, "Gabi ne revient pas pendant l'avance")
	capture(dossier, "gabi-avance-1280")
	app.relacher()
	await wait_idle()
	await settle(2)
	app.tranche_courte = false
	check(fenetre.visible and g != null and not g.visible, "Arrivée : Gabi reste retiré tant que la fenêtre est ouverte")
	(n(fenetre.card, "ContinueProgressClose") as Button).pressed.emit()
	await gabi_revient("la croix d'arrivée")
	capture(dossier, "gabi-apres-1280")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(4)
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
	var jour_carte := int(fenetre.sheet_day.text) if fenetre.sheet_day.text.is_valid_int() else 0
	check(date_carte == date_carte.to_upper() and not fenetre.sheet_weekday.text.is_empty() and not fenetre.sheet_month.text.is_empty() and jour_carte >= 1 and jour_carte <= 31, "Carte du jour : date en capitales (%s)" % date_carte)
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
	var une_debut := verifier_actu(fenetre, "Premier arrêt")
	verifier_nom(fenetre, "Premier arrêt")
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
	await gabi_revient("la croix pendant l'avance")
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
	if fenetre.visible: fenetre.dismiss()
	# 5. Échap pendant l'avance, puis Échap à l'arrivée : la fenêtre se ferme et Gabi revient sur le même pas.
	check(await cliquer_continuer(), "Continuer pour l'essai d'Échap")
	check(fenetre.visible and not gabi().visible, "Échap : Gabi retiré pendant l'avance")
	echap()
	await settle(2)
	check(not fenetre.visible and fenetre.stopping, "Échap pendant l'avance : fenêtre fermée, arrêt demandé")
	await gabi_revient("Échap pendant l'avance")
	await wait_idle()
	await settle(2)
	check(not fenetre.visible and gabi().visible, "Échap : à l'arrivée, ni fenêtre ni Gabi caché")
	check(await cliquer_continuer(), "Continuer pour l'Échap d'arrivée")
	await wait_idle()
	await settle(2)
	check(fenetre.visible and not gabi().visible, "Arrivée : fenêtre ouverte, Gabi retiré")
	echap()
	await settle(2)
	check(not fenetre.visible, "Échap à l'arrivée : fenêtre fermée")
	await gabi_revient("Échap à l'arrivée")
	await avance_tardive(OS.get_environment("CD_TRAITEMENT_CAPTURES"), une_debut)
	finish()

func date_article(a: Dictionary) -> String:
	var r: Dictionary = a.get("resultat", {}) if a.get("resultat") is Dictionary else {}
	return str(r.get("date", a.get("date", ""))).left(10)

## Une de l'actualité : la plus récente des articles datés à la date atteinte ; dates disponibles imprimées (preuve).
func verifier_actu(fenetre: Control, quand: String) -> Dictionary:
	var A = load("res://ui/immersive08/dans_le_monde_actus.gd")
	var page: Dictionary = A.page(app.model)
	var dates: Array[String] = []
	var plus_recente := ""
	for a: Dictionary in page.get("tous", []):
		var d: String = date_article(a)
		dates.append(d)
		if d.length() == 10 and d <= today() and d > plus_recente: plus_recente = d
	print("ACTUS %s (%s) : dates disponibles %s" % [quand, today(), ",".join(dates)])
	var montre: Dictionary = fenetre._actu_article
	if not plus_recente.is_empty():
		check(date_article(montre) == plus_recente, "%s : actualité la plus récente (%s ; montrée %s)" % [quand, plus_recente, date_article(montre)])
	return montre

## Prochain match de la carte : nom entier s'il tient, sinon mots retirés par la fin, sigle seulement si rien ne tient.
func verifier_nom(fenetre: Control, quand: String) -> void:
	var l: Label = fenetre._next_opp
	var f: Dictionary = fenetre._prochain_match()
	if f.is_empty() or not l.is_visible_in_tree(): return
	var G = load("res://ui/game_skin.gd")
	var adv: Dictionary = f.get("away", {}) if fenetre._domicile(f) else f.get("home", {})
	var nom: String = G.club_name(adv)
	var sigle: String = G.club_abbr(adv)
	var police := l.get_theme_font("font")
	var px := l.get_theme_font_size("font_size")
	var largeur := l.size.x
	var texte := l.text
	var tient := func(t: String) -> bool: return police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= largeur
	check(tient.call(texte) and not texte.ends_with("…"), "%s : prochain match entier dans la carte (%s)" % [quand, texte])
	var premier: String = nom.split(" ", false)[0]
	var avec_premier := texte.replace("● " + sigle + " ", "● " + premier + " ")
	if texte.contains("● " + sigle + " (") and sigle != premier:
		check(not tient.call(avec_premier), "%s : sigle seulement si aucun mot du nom ne tient (%s)" % [quand, texte])
	var entier := "● " + nom + texte.substr(texte.find(" ("))
	check(texte == entier or not tient.call(entier), "%s : nom entier quand il tient (%s / %s)" % [quand, texte, nom])

## Fin de parcours : Continuer jusqu'à deux semaines du prochain match, puis une avance réelle pendant laquelle la fenêtre
## est vérifiée (barre en TRAITEMENT, nom du prochain match, une de l'actualité) et capturée en 1280 et 2560.
func avance_tardive(dossier: String, une_debut: Dictionary) -> void:
	var fenetre: Control = app.continue_progress
	for essai in 14:
		await Flow.settle_club_meetings(app, self, check)
		fenetre.dismiss()
		fenetre._model = app.model
		fenetre._today = today()
		var f: Dictionary = fenetre._prochain_match()
		if f.is_empty() or fenetre._day_number(str(f.date).left(10)) - fenetre._day_number(today()) <= 12: break
		if not await cliquer_continuer(): break
		await wait_idle()
	await settle(2)
	var une_fin := verifier_actu(fenetre, "Arrêt tardif")
	check(str(une_fin.get("titre", "")) != str(une_debut.get("titre", "")), "La une a changé entre deux arrêts éloignés (%s → %s)" % [une_debut.get("titre", ""), une_fin.get("titre", "")])
	fenetre.dismiss()
	if not dossier.is_empty(): DirAccess.make_dir_recursive_absolute(dossier)
	# Avance par tranches d'un jour ; une tranche est retenue (au moins deux courriers ou trois jours) pour observer la
	# fenêtre pendant l'avance, puis relâchée.
	app.tranche_courte = true
	var observee := false
	for essai in 6:
		if observee: break
		app.retenir = true
		root.size = Vector2i(1280, 720)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		if not await cliquer_continuer(): break
		while app.waiting and app.retenue == null: await process_frame
		if app.retenue == null:
			app.retenir = false
			continue
		observee = true
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await settle(8)
			check(app.waiting and fenetre.visible and fenetre.running, "%d : fenêtre observée pendant l'avance" % taille.x)
			check(libelle() == "TRAITEMENT", "%d : la barre dit TRAITEMENT pendant l'avance (« %s »)" % [taille.x, libelle()])
			verifier_nom(fenetre, "%d" % taille.x)
			# « Arrêt prévu : <date> » : une ligne courte, sans liste de motifs (pas de phrase explicative, refus de Léo).
			var arret: Label = fenetre.detail
			check(not arret.visible or (arret.text.begins_with("Arrêt prévu : ") and not arret.text.contains("élément à noter") and arret.text.count(",") == 0 and arret.get_line_count() == 1), "%d : « Arrêt prévu » sur une ligne courte (« %s »)" % [taille.x, arret.text])
			var carte: Control = fenetre.card
			var r := carte.get_global_rect()
			check(Rect2(Vector2.ZERO, Vector2(taille)).encloses(r), "%d : fenêtre entière à l'écran %s" % [taille.x, str(r)])
			var liste := n(carte, "ContinueProgressMessagesList")
			var defilement := liste.get_parent() as Control
			for l: Label in carte.find_children("*", "Label", true, false):
				if not l.is_visible_in_tree() or l.text.is_empty(): continue
				if liste.is_ancestor_of(l) and not defilement.get_global_rect().intersects(l.get_global_rect()): continue
				if not liste.is_ancestor_of(l): check(r.grow(1.0).encloses(l.get_global_rect()), "%d : %s dans la fenêtre" % [taille.x, l.name])
				check(float(l.get_theme_font_size("font_size")) * carte.scale.y >= 11.99, "%d : %s lisible" % [taille.x, l.name])
			if not dossier.is_empty():
				var image := root.get_texture().get_image()
				var fichier := "%s/traitement-%d.png" % [dossier, taille.x]
				check(image != null and image.save_png(fichier) == OK, "Capture pendant l'avance : " + fichier)
		app.relacher()
		await wait_idle()
	check(observee, "Fenêtre observée pendant une avance")
	app.tranche_courte = false
	app.retenir = false
	root.size = Vector2i(1920, 1080)
	await settle(4)

## Calque du guide des premiers pas (ui/immersive08/gabi_guidage.gd).
func gabi() -> Control:
	return app.get_node_or_null("GabiGuidage") as Control

## Pas attendu d'après le modèle : celui que le joueur avait, aucun validé ni perdu par la fenêtre.
func pas_attendu() -> String:
	var pp: GDScript = load("res://guide/gabi_premiers_pas.gd")
	return str(pp.courant(pp.objectifs(app.model, app.coach.profile.data)).get("cle", ""))

func gabi_revient(quand: String) -> void:
	await create_timer(0.5).timeout
	await settle(3)
	var g = gabi()
	var cle := str(g.courant.get("cle", "")) if g != null else "absent"
	check(g != null and g.visible and not g.spot_leve and cle == pas_attendu() and not cle.is_empty(), "Gabi revient après %s, sur le même pas (%s / %s)" % [quand, cle, pas_attendu()])

func echap() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	root.push_input(ev)
	var relache := ev.duplicate() as InputEventKey
	relache.pressed = false
	root.push_input(relache)

func capture(dossier: String, nom: String) -> void:
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	var image := root.get_texture().get_image()
	var fichier := "%s/%s.png" % [dossier, nom]
	check(image != null and image.save_png(fichier) == OK, "Capture : " + fichier)

func finish() -> void:
	if failures.is_empty(): print("Fenêtre Traitement Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre Traitement Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
