extends SceneTree
## Fenêtre TRAITEMENT de « Continuer » (« horloge et fil en direct », maquette B choisie par Léo le 07/12/2026) dans le vrai
## jeu, worker réel, carrière Monde au 13/07/2026 : fenêtre posée sur l'écran pendant l'avance avec ses 4 zones (en-tête
## avec l'heure, semaine de 7 jours — option C du 08/12 —, prochain match, fil par jour), courriers avec leur heure, « Arrêter » et Espace (la fenêtre reste), croix =
## fenêtre fermée + barre en TRAITEMENT + arrêt au plus tôt (aucune journée après la fermeture), filtres, lignes
## cliquables, mode calme.
## CD_TRAITEMENT_CAPTURES=<dossier> : captures de la fenêtre en 1280×720, 1920×1080 et 2560×1440 (rendu fenêtré requis).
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

func wait_idle(limit_ms := 120000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	if app.waiting:
		check(false, "%s : avance encore en cours après %d s (commande %s, retenue %s)" % [etape_courante, limit_ms / 1000, app.last_command, str(app.retenue != null)])
		if app.retenue != null: app.relacher()
	app.timer.stop()
	await settle()
	return not app.waiting

## Section en cours (diagnostic des blocages : écrite dans l'échec de l'échéance globale).
var etape_courante := "démarrage"
var debut_ms := 0
func etape(nom: String) -> void:
	etape_courante = nom
	print("ETAPE %s · %.1f s" % [nom, (Time.get_ticks_msec() - debut_ms) / 1000.0])

## Attend la tranche retenue OU la fin de l'avance (fenêtre arrêtée et plus aucune commande), avec échéance : vrai si
## une tranche est retenue. `app.waiting` seul ne suffit pas : il retombe entre deux commandes du même clic.
func attendre_retenue(section: String, limit_ms := 60000) -> bool:
	var until := Time.get_ticks_msec() + limit_ms
	while app.retenue == null and (app.waiting or app.continue_progress.running) and Time.get_ticks_msec() < until: await process_frame
	if app.retenue == null and (app.waiting or app.continue_progress.running): check(false, "%s : ni tranche retenue ni fin d'avance en %d s" % [section, limit_ms / 1000])
	return app.retenue != null

## Continuer avec une tranche retenue (au moins deux courriers ou trois jours) pour observer la fenêtre pendant l'avance.
## Le monde décide de la longueur de l'avance : si elle s'arrête avant (courrier, rendez-vous), l'arrivée est refermée et
## l'on relance, au plus `essais` fois ; jamais de `retenir` laissé armé. Rend le résultat du premier clic sur Continuer.
func continuer_retenu(section: String, essais := 6) -> bool:
	var premier := false
	for essai in essais:
		app.retenir = true
		var clic := await cliquer_continuer()
		if essai == 0: premier = clic
		if not clic: break
		if await attendre_retenue(section): return premier
		app.retenir = false
		await wait_idle()
		await settle(2)
		if app.continue_progress.visible: app.continue_progress.dismiss()
		await settle(2)
	app.retenir = false
	return premier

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
	# Jour d'amical (lot D) : la barre propose la préparation du match, pas « Continuer ». « Jour suivant » le laisse au
	# staff, comme les autres parcours ; jamais le match officiel.
	if Flow.friendly_day(app.model):
		await Flow.pass_friendly(app, self, check)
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
		elif c is PanelContainer and not c.has_meta("seance"):
			out.append([jour, (n(c, "ContinueProgressMessageHour") as Label).text, (n(c, "ContinueProgressMessageTitle") as Label).text])
	return out

func run() -> void:
	root.size = Vector2i(1920, 1080)
	debut_ms = Time.get_ticks_msec()
	# Échéance globale sous la limite de la CI (300 s) : un blocage devient un échec qui nomme la section.
	create_timer(270.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 270 s, section « %s »" % etape_courante)
		finish())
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
	etape("0 partie neuve")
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
	check(await continuer_retenu("Partie neuve"), "Continuer avec Gabi à l'écran")
	await settle(8)
	check(app.retenue != null and fenetre.visible and fenetre.running, "Partie neuve : avance observée")
	check(g != null and not g.visible, "Gabi se retire pendant l'avance (bulle, flèche, anneau, voile)")
	await create_timer(0.5).timeout
	check(g != null and not g.visible, "Gabi ne revient pas pendant l'avance")
	check(sans_ligne_arret(fenetre), "Partie neuve, 1280 : pas de ligne « Arrêt prévu » pendant l'avance (« %s »)" % fenetre.detail.text)
	capture(dossier, "gabi-avance-1280")
	await taille_en_deux_ecrans(fenetre, "neuve-avance", dossier)
	app.relacher()
	await wait_idle()
	await settle(2)
	app.tranche_courte = false
	check(fenetre.visible and g != null and not g.visible, "Arrivée : Gabi reste retiré tant que la fenêtre est ouverte")
	verifier_motif(fenetre, "partie neuve")
	await taille_en_deux_ecrans(fenetre, "neuve-arrivee", dossier)
	(n(fenetre.card, "ContinueProgressClose") as Button).pressed.emit()
	await gabi_revient("la croix d'arrivée")
	capture(dossier, "gabi-apres-1280")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(4)
	# 1. Pendant l'avance : fenêtre posée sur l'écran (pas plein cadre), quatre zones.
	etape("1 avance")
	check(await cliquer_continuer(), "Continuer disponible au Bureau")
	check(fenetre.visible and fenetre.running, "Fenêtre affichée dès le clic")
	check(sans_ligne_arret(fenetre), "Nouveau départ : la ligne du motif d'arrêt est recachée (« %s »)" % fenetre.detail.text)
	var carte: Control = fenetre.card
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	var r := carte.get_global_rect()
	check(ecran.encloses(r) and r.size.x < ecran.size.x * 0.9 and r.size.y < ecran.size.y * 0.9, "Fenêtre posée sur l'écran : %s" % str(r))
	check(n(carte, "ContinueProgressKicker") != null and (n(carte, "ContinueProgressKicker") as Label).text == "TRAITEMENT", "Titre TRAITEMENT")
	var croix := n(carte, "ContinueProgressStop") as Button
	check(croix != null and croix.is_visible_in_tree() and croix.text == "✕", "Croix de fermeture")
	for zone: String in ["ContinueProgressSheet", "ContinueProgressMessages", "ContinueProgressHead", "ContinueProgressCalendar", "ContinueProgressCalendarLink", "ContinueProgressInboxLink", "ContinueProgressRange"]:
		var z := n(carte, zone)
		check(z != null and z.is_visible_in_tree() and r.grow(1.0).encloses(z.get_global_rect()), "Zone présente dans la fenêtre : " + zone)
	verifier_affiche(fenetre, "1920", 0.0)
	var grille := n(carte, "ContinueProgressCalendarGrid") as GridContainer
	var cases := grille.get_children().filter(func(c): return str(c.name).begins_with("ContinueProgressDay_")) if grille != null else []
	check(grille != null and grille.columns == 7 and cases.size() == 7, "Calendrier : la semaine, 7 jours (%d)" % cases.size())
	check((n(carte, "ContinueProgressWeek") as Label).text == "SEMAINE %d" % (int(app.model.meta.get("week", 0)) + 1), "Semaine du modèle en tête (%s)" % (n(carte, "ContinueProgressWeek") as Label).text)
	var gabi_chip := n(carte, "ContinueProgressGabiText") as Label
	check(not app.model.meta.has("morale") or (gabi_chip != null and gabi_chip.text == "GABI · MORAL DU GROUPE %d" % int(app.model.meta.morale)), "Chiffre de Gabi : moral du modèle")
	# La semaine montrée dit le programme du club : séance, match, amical ou repos sur chaque jour. Une semaine creuse
	# (20/07 : aucune séance avant l’été) se lit en « Repos » ; dès qu'une séance du modèle tombe dans la semaine sans
	# match ni amical, sa pastille est là.
	var dim: String = fenetre._shift(fenetre._grille_lundi, 6)
	var planning: Dictionary = app.model.get("calendarPlanning", {}) if app.model.get("calendarPlanning") is Dictionary else {}
	var seances_semaine: Array = (planning.get("sessions", []) as Array).filter(func(s: Variant) -> bool: return s is Dictionary and str(s.get("date", "")) >= fenetre._grille_lundi and str(s.get("date", "")) <= dim)
	var genres := ["Match", "Friendly", "Session", "Rest"].filter(func(g: String) -> bool: return n(grille, "ContinueProgress" + g) != null)
	check(not genres.is_empty(), "Calendrier : séances, match ou repos sur la semaine (%s)" % str(genres))
	check(seances_semaine.is_empty() or "Session" in genres or "Match" in genres or "Friendly" in genres, "Calendrier : les %d séances de la semaine sont montrées (%s)" % [seances_semaine.size(), str(genres)])
	verifier_horloge(fenetre, "Départ")
	var arreter := n(carte, "ContinueProgressHalt") as Button
	check(arreter != null and arreter.is_visible_in_tree() and (n(arreter, "ContinueProgressHaltText") as Label).text == "Arrêter" and (n(arreter, "ContinueProgressHaltKey") as Label).is_visible_in_tree(), "Bouton « Arrêter » avec sa touche Espace")
	for l: Label in carte.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and not l.text.is_empty():
			check(float(l.get_theme_font_size("font_size")) * carte.scale.y >= 11.99, "Texte lisible (%s, %.1f px)" % [l.name, l.get_theme_font_size("font_size") * carte.scale.y])
			for interdit: String in ["Le temps passe", "Passage au jour", "Échap :", "Plus long que prévu"]:
				check(not l.text.contains(interdit), "Aucune phrase explicative (%s : %s)" % [l.name, l.text])
	await wait_idle()
	await settle(2)
	check(fenetre.visible and not fenetre.running and not fenetre.title.text.is_empty(), "Arrivée : motif d'arrêt dans la fenêtre (%s)" % fenetre.title.text)
	verifier_motif(fenetre, "premier arrêt")
	check((n(carte, "ContinueProgressClose") as Button).is_visible_in_tree(), "Arrivée : croix pour fermer")
	var jour_debut := str(fenetre._today)
	verifier_horloge(fenetre, "Premier arrêt")
	verifier_nom(fenetre, "Premier arrêt")
	verifier_images(fenetre, "Premier arrêt")
	# 2. Messages avec leur heure, groupés par jour (le plus récent d'abord) : Continuer jusqu'à ce que des courriers arrivent.
	etape("2 messages")
	var vus: Array = messages_affiches(fenetre)
	for essai in 8:
		if not vus.is_empty(): break
		fenetre.dismiss()
		if not await cliquer_continuer(): break
		await wait_idle()
		await settle(2)
		verifier_motif(fenetre, "arrêt %d" % (essai + 2))
		vus = messages_affiches(fenetre)
	check(not vus.is_empty(), "Nouveaux messages arrivés pendant l'avance")
	verifier_images(fenetre, "Arrêt avec messages")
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
	etape("3 croix")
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
	# Lu tout de suite : une avance courte peut être finie avant le retour de Gabi (une demi-seconde).
	check(app.waiting and libelle() == "TRAITEMENT", "Croix : le temps continue dans la barre (« %s »)" % libelle())
	arrivee_avant_degagement = {}
	await gabi_revient("la croix pendant l'avance")
	await wait_idle()
	app.bridge.progressed.disconnect(suivi)
	# Jour atteint par l'avance : relevé avant qu'un amical soit passé pour retrouver Gabi (degager_gabi).
	var atteint: String = arrivee_avant_degagement.get("jour", today())
	var info: Dictionary = arrivee_avant_degagement.get("info", app.model.get("meta", {}).get("advanceUntilEvent", {}))
	var dernier: String = tranches.back() if not tranches.is_empty() else depart
	check(apres_fermeture.size() <= 1, "Aucune tranche entamée après la fermeture : " + str(apres_fermeture))
	check(atteint == dernier or str(info.get("stop", {}).get("kind", "")) != "arret", "Arrêt au plus tôt : arrivée le jour atteint à la fermeture (%s ; tranches %s)" % [atteint, str(tranches)])
	check(not fenetre.visible, "Fenêtre fermée : elle ne revient pas à l'arrivée")
	await reouverture(fenetre, OS.get_environment("CD_TRAITEMENT_CAPTURES"))
	# 4. Mode calme : rond immobile, messages sans fondu.
	etape("4 mode calme")
	app.user_preferences.data.reduced_motion = true
	check(await cliquer_continuer(), "Continuer en mode calme")
	check(fenetre.visible and not fenetre.bar.motion and not fenetre.bar.is_processing(), "Mode calme : le rond ne tourne pas")
	check(is_equal_approx(fenetre.modulate.a, 1.0), "Mode calme : fenêtre sans fondu")
	fenetre.advance_to({"today": fenetre._today, "days": 0, "messages": [{"id": "calme-1", "date": fenetre._today, "heure": "10:05", "categorie": "staff", "categorieLabel": "Staff", "expediteur": "Staff", "sujet": "Calme"}]})
	var lignes := n(carte, "ContinueProgressMessagesList").get_children().filter(func(c): return c is PanelContainer and not c.is_queued_for_deletion())
	check(not lignes.is_empty() and lignes.all(func(c): return is_equal_approx((c as Control).modulate.a, 1.0)), "Mode calme : messages sans glisser ni fondu")
	# Courrier médical (choix de Léo, 04/12) : un seul joueur concerné = son visage ; aucun joueur = le médecin.
	var effectif: Array = app.model.get("squad", [])
	var blesse: Dictionary = effectif[0] if not effectif.is_empty() and effectif[0] is Dictionary else {}
	fenetre.advance_to({"today": fenetre._today, "days": 0, "messages": [
		{"id": "med-un", "date": fenetre._today, "heure": "10:10", "categorie": "infirmerie", "categorieLabel": "Infirmerie", "expediteur": "Médecin du club", "sujet": "Point blessure", "joueur": str(blesse.get("id", ""))},
		{"id": "med-aucun", "date": fenetre._today, "heure": "10:12", "categorie": "infirmerie", "categorieLabel": "Infirmerie", "expediteur": "Médecin du club", "sujet": "Point infirmerie", "joueur": null}]})
	await settle(2)
	var un := avatar_de(carte, "Point blessure")
	var aucun := avatar_de(carte, "Point infirmerie")
	check(not blesse.is_empty() and un != null and str(un.get_meta("source", "")) == "joueur", "Courrier médical, un joueur : son visage (%s)" % (str(un.get_meta("source", "")) if un != null else "absent"))
	check(aucun != null and str(aucun.get_meta("fonction", "")) == "staff-medecin", "Courrier médical, aucun joueur : le médecin (%s)" % (str(aucun.get_meta("fonction", "")) if aucun != null else "absent"))
	await wait_idle()
	app.user_preferences.data.reduced_motion = false
	if fenetre.visible: fenetre.dismiss()
	# 5. Échap pendant l'avance, puis Échap à l'arrivée : la fenêtre se ferme et Gabi revient sur le même pas.
	etape("5 Échap")
	check(await cliquer_continuer(), "Continuer pour l'essai d'Échap")
	check(fenetre.visible and not gabi().visible, "Échap : Gabi retiré pendant l'avance")
	echap()
	await settle(2)
	check(not fenetre.visible and fenetre.stopping, "Échap pendant l'avance : fenêtre fermée, arrêt demandé")
	await gabi_revient("Échap pendant l'avance")
	await wait_idle()
	await settle(2)
	check(not fenetre.visible, "Échap : à l'arrivée, la fenêtre reste fermée")
	await degager_gabi("Échap pendant l'avance, à l'arrivée")
	check(not fenetre.visible and gabi().visible, "Échap : à l'arrivée, ni fenêtre ni Gabi caché · " + etat_gabi())
	check(await cliquer_continuer(), "Continuer pour l'Échap d'arrivée")
	await wait_idle()
	await settle(2)
	check(fenetre.visible and not gabi().visible, "Arrivée : fenêtre ouverte, Gabi retiré")
	verifier_motif(fenetre, "avant Échap")
	echap()
	await settle(2)
	check(not fenetre.visible, "Échap à l'arrivée : fenêtre fermée")
	await gabi_revient("Échap à l'arrivée")
	await avance_tardive(OS.get_environment("CD_TRAITEMENT_CAPTURES"), jour_debut)
	check(motifs_vus > 0, "Au moins une arrivée avec un motif d'arrêt affiché (%d)" % motifs_vus)
	await reception_medicale(OS.get_environment("CD_TRAITEMENT_CAPTURES"))
	await nom_long_et_blesse(OS.get_environment("CD_TRAITEMENT_CAPTURES"))
	await motif_courrier_synthetique()
	# Carrière neuve : l'essai d'arrêt et du fil a ses jours devant lui, sans décaler ceux des sections précédentes.
	await wait_idle()
	await command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	if is_instance_valid(app.coach): app.coach.close()
	await arreter_et_fil(OS.get_environment("CD_TRAITEMENT_CAPTURES"))
	finish()

## Horloge : jour atteint éclairé dans la semaine, mois en tête ; heure = celle de la barre du haut (même présentation).
func verifier_horloge(fenetre: Control, quand: String) -> void:
	var p: Dictionary = fenetre._parts(fenetre._today)
	var case := n(fenetre.card, "ContinueProgressDay_" + str(fenetre._today))
	var num: Label = n(case, "ContinueProgressDayNumber") as Label if case != null else null
	var jour: Label = n(case, "ContinueProgressDayName") as Label if case != null else null
	var mois := n(fenetre.card, "ContinueProgressClockMonth") as Label
	var barre_jour := n(fenetre.card, "ContinueProgressBar")
	check(num != null and num.is_visible_in_tree() and num.text == str(p.get("day", "?")) and bool(case.get_meta("courant", false)), "%s : jour atteint éclairé dans la semaine (%s)" % [quand, num.text if num != null else "absent"])
	check(barre_jour != null and case != null and case.is_ancestor_of(barre_jour), "%s : barre sur le jour en cours" % quand)
	check(jour != null and not jour.text.is_empty() and mois != null and not mois.text.is_empty(), "%s : jour et mois affichés" % quand)
	var heure := n(fenetre.card, "ContinueProgressClockHour") as Label
	var barre := app.find_child("BarreHeure", true, false) as Label
	check(heure != null and RegEx.create_from_string("^\\d\\d:\\d\\d$").search(heure.text) != null, "%s : heure dans la fenêtre (%s)" % [quand, heure.text if heure != null else "absent"])
	if not fenetre.running and barre != null: check(heure.text == barre.text, "%s : même heure que la barre du haut (%s / %s)" % [quand, heure.text, barre.text])

func lignes_fil(carte: Control) -> Array:
	return n(carte, "ContinueProgressMessagesList").get_children().filter(func(c): return c is PanelContainer and not c.is_queued_for_deletion())

func touche(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)
	var relache := ev.duplicate() as InputEventKey
	relache.pressed = false
	root.push_input(relache)

## Maquette B (07/12) : « Arrêter » et Espace arrêtent sans fermer la fenêtre ; les filtres trient le fil ; un clic sur
## une ligne ouvre le courrier en Réception, après arrêt si l'avance est en cours.
func arreter_et_fil(dossier: String) -> void:
	etape("arrêter et fil")
	var fenetre: Control = app.continue_progress
	var carte: Control = fenetre.card
	await wait_idle()
	if fenetre.visible: fenetre.dismiss()
	app.tranche_courte = true
	for mode: String in ["bouton", "Espace"]:
		check(await continuer_retenu("Arrêter (%s)" % mode), "Continuer pour « Arrêter » (%s)" % mode)
		await settle(4)
		if app.retenue == null: break
		var envoyees: int = app.bridge._next_id
		if mode == "bouton": (n(carte, "ContinueProgressHalt") as Button).pressed.emit()
		else:
			# Comme après un clic à la souris : « Continuer » reste ciblé, Espace arrête quand même.
			var barre := app.find_child("ImmersiveContinue", true, false) as Button
			if barre != null and not barre.disabled and barre.focus_mode != Control.FOCUS_NONE: barre.grab_focus()
			touche(KEY_SPACE)
		await settle(3)
		check(fenetre.visible and fenetre.running and fenetre.stopping and (n(carte, "ContinueProgressHalt") as Button).disabled, "%s : arrêt demandé, la fenêtre reste" % mode)
		check(app.bridge._next_id == envoyees, "%s : rien d'envoyé avant la tranche suivante" % mode)
		app.relacher()
		await wait_idle()
		await settle(2)
		var info: Dictionary = app.model.get("meta", {}).get("advanceUntilEvent", {})
		check(fenetre.visible and not fenetre.running and str(info.get("stop", {}).get("kind", "")) in ["arret", "info", "match", "decision", "rendez_vous"], "%s : arrivée montrée dans la fenêtre (%s)" % [mode, str(info.get("stop", {}).get("kind", ""))])
		check((n(carte, "ContinueProgressHaltText") as Label).text == "Fermer" and not (n(carte, "ContinueProgressHaltKey") as Label).is_visible_in_tree(), "%s : « Fermer » à l'arrivée, sans touche Espace" % mode)
		(n(carte, "ContinueProgressHalt") as Button).pressed.emit()
		await settle(2)
		check(not fenetre.visible, "%s : « Fermer » ferme la fenêtre" % mode)
	app.tranche_courte = false
	await wait_idle()
	# Filtres et lignes, à l'arrivée : fil posé avec un courrier réel de la boîte et un second service.
	var reel: Dictionary = {}
	# Une carrière neuve n'a pas encore de courrier : avancer jusqu'au premier.
	for essai in 12:
		var boite: Variant = app.model.get("clubLife", {}).get("clubMail")
		if boite is Dictionary and boite.get("mails") is Array and not boite.mails.is_empty():
			reel = boite.mails[0]
			break
		if not await cliquer_continuer(): break
		await wait_idle()
		await settle(2)
		if fenetre.visible: fenetre.dismiss()
	check(not reel.is_empty(), "Fil : un courrier réel dans la boîte (%s, bouton « %s »)" % [today(), libelle()])
	if reel.is_empty(): return
	# Un rendez-vous obligatoire en attente neutralise le clic sur une ligne (voulu) : le régler d'abord.
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle(3)
	var jour := today()
	var messages := [
		{"id": str(reel.id), "date": jour, "heure": "10:00", "categorie": str(reel.categorie), "categorieLabel": str(reel.categorieLabel), "expediteur": str(reel.expediteur), "sujet": str(reel.sujet)},
		{"id": "fil-presse", "date": jour, "heure": "09:30", "categorie": "presse" if str(reel.categorie) != "presse" else "direction", "expediteur": "Le quotidien régional", "sujet": "Brève"}]
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.advance_to({"today": jour, "days": 1, "messages": messages})
	fenetre.finish({"to": jour, "stop": {"kind": "info", "label": "À noter", "detail": "Deux courriers"}}, {})
	await settle(4)
	var tout := lignes_fil(carte).size()
	var filtres := n(carte, "ContinueProgressFilters").get_children().filter(func(c): return not c.is_queued_for_deletion())
	check(filtres.size() >= 2, "Fil : un filtre par service (%d)" % filtres.size())
	check((n(carte, "ContinueProgressNewCount").get_child(0) as Label).text == "2 NOUVEAUX", "Fil : nombre de courriers en tête")
	var cle: String = fenetre.service(messages[1])
	var filtre := n(carte, "ContinueProgressFilter_" + cle) as Button
	var present := filtre != null
	if present: filtre.pressed.emit()
	await settle(3)
	check(present and lignes_fil(carte).size() == 1, "Fil : un clic sur un filtre ne garde que son service (%d / %d)" % [lignes_fil(carte).size(), tout])
	capture(dossier, "traitement-filtre-1920")
	filtre = n(carte, "ContinueProgressFilter_" + cle) as Button
	if filtre != null: filtre.pressed.emit()
	await settle(3)
	check(lignes_fil(carte).size() == tout, "Fil : un second clic rend tout le fil")
	var ouvrir: Button = null
	for l in lignes_fil(carte):
		if (n(l, "ContinueProgressMessageTitle") as Label).text == str(reel.sujet): ouvrir = n(l, "ContinueProgressMessageOpen") as Button
	check(ouvrir != null, "Fil : ligne cliquable")
	if ouvrir != null: ouvrir.pressed.emit()
	await settle(6)
	var etat: Dictionary = load("res://ui/immersive08/reception_canvas.gd")._state(app)
	check(not fenetre.visible and app.route == "Réception" and str(etat.selected) == str(reel.id), "Fil : un clic ouvre le courrier en Réception (%s, %s)" % [app.route, str(etat.selected)])
	app._navigate("Bureau")
	await settle(3)
	# Pendant l'avance : le clic arrête, puis ouvre à l'arrivée.
	app.tranche_courte = true
	check(await continuer_retenu("Ligne pendant l'avance"), "Continuer pour le clic pendant l'avance (bouton « %s »)" % libelle())
	await settle(4)
	if app.retenue != null:
		fenetre.advance_to({"today": fenetre._today, "days": 0, "messages": [messages[0].merged({"date": fenetre._today}, true)]})
		await settle(3)
		ouvrir = null
		for l in lignes_fil(carte):
			if (n(l, "ContinueProgressMessageTitle") as Label).text == str(reel.sujet): ouvrir = n(l, "ContinueProgressMessageOpen") as Button
		if ouvrir != null: ouvrir.pressed.emit()
		await settle(2)
		check(ouvrir != null and fenetre.stopping, "Clic pendant l'avance : arrêt demandé")
		app.relacher()
		await wait_idle()
		await settle(6)
		check(not fenetre.visible and (app.route == "Réception" or app.contextual_director.active()), "Clic pendant l'avance : le courrier s'ouvre à l'arrivée (%s)" % app.route)
	app.tranche_courte = false
	app.retenir = false
	await wait_idle()
	if fenetre.visible: fenetre.dismiss()

## Blessure réelle posée dans le modèle (forme du moteur : injury, injuryType, injuryCause, injuryDate) et bulletin du
## médecin rédigé comme club-mail.json (type « blessure ») ; la fenêtre s'arrête sur ce courrier : visage du joueur en tête
## de « Nouveaux messages », rappel du motif retiré (option A de Léo, 04/12). Captures 1280 et 2560 ; puis nom long.
func nom_long_et_blesse(dossier: String) -> void:
	var fenetre: Control = app.continue_progress
	etape("nom long et blessé")
	await wait_idle()
	if fenetre.visible: fenetre.dismiss()
	var effectif: Array = app.model.get("squad", [])
	var p: Dictionary = {}
	for x: Variant in effectif:
		if x is Dictionary and int(x.get("injury", 0)) == 0: p = x; break
	var boite: Variant = app.model.get("clubLife", {}).get("clubMail")
	check(not p.is_empty() and boite is Dictionary and boite.get("mails") is Array, "Blessé : effectif et boîte du club")
	if p.is_empty() or not (boite is Dictionary and boite.get("mails") is Array): return
	var jour := today()
	var hier: String = fenetre._shift(jour, -1)
	var court := func(iso: String) -> String: return iso.substr(8, 2) + "/" + iso.substr(5, 2)
	p.injury = 3
	p.injuryType = "ischios"
	p.injuryCause = "entrainement"
	p.injuryDate = jour
	p.status = "Blessé"
	var nom := str(p.get("name", ""))
	var corps := "Coach, mauvaise nouvelle pour %s (%s). Il s'est blessé à l'entraînement, le %s. Diagnostic : lésion des ischio-jambiers. Il est indisponible 3 semaines, retour estimé vers le %s.\n\nMuscle à reconstruire : reprise progressive des courses. Revenir trop vite, c'est s'exposer à une rechute plus longue.\n\n À l'infirmerie en ce moment : %s (lésion des ischio-jambiers, 3 sem.)." % [nom, str(p.get("pos", "")), court.call(jour), court.call(fenetre._shift(jour, 21)), nom]
	var mail := {"id": "mail-990003", "type": "blessure", "date": jour, "categorie": "infirmerie", "categorieLabel": "Infirmerie",
		"expediteur": "Le médecin du club", "sujet": nom + " : Lésion des ischio-jambiers", "corps": corps, "joueur": str(p.get("id", "")),
		"status": "nouveau", "nature": "info", "ecran": "infirmerie", "reponses": []}
	(boite.mails as Array).append(mail)
	var meta: Dictionary = app.model.get("meta", {})
	if not meta.get("horloge") is Dictionary: meta.horloge = {}
	if not meta.horloge.get("courriers") is Dictionary: meta.horloge.courriers = {}
	meta.horloge.courriers["mail-990003"] = "09:40"
	meta.horloge.heure = "18:00"
	var stop := {"kind": "info", "type": "courrier", "label": "Courrier", "detail": "Le médecin du club : " + str(mail.sujet), "nature": "info", "ecran": "Réception", "mail": "mail-990003", "joueur": mail.joueur}
	fenetre.begin({"date": hier, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": stop}, app.model)
	fenetre._closing.stop()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(8)
		fenetre._closing.stop()
		var carte: Control = fenetre.card
		var visage := avatar_de(carte, str(mail.sujet))
		check(visage != null and visage.is_visible_in_tree() and str(visage.get_meta("source", "")) == "joueur", "%d : visage du blessé sur sa ligne (%s)" % [taille.x, str(visage.get_meta("source", "")) if visage != null else "absent"])
		verifier_tete_de_liste(fenetre, str(mail.sujet), "blessé %d" % taille.x)
		check(not fenetre.title.is_visible_in_tree() and not fenetre.detail.is_visible_in_tree(), "%d : motif « Courrier » retiré, le courrier est dans la liste (« %s » / « %s »)" % [taille.x, fenetre.title.text, fenetre.detail.text])
		rien_de_coupe(fenetre, "blessé %d" % taille.x)
		capture(dossier, "traitement-blesse-%d" % taille.x)
	# Nom long : adversaire et sujet entiers, sur deux lignes au plus.
	var G: Variant = load("res://ui/game_skin.gd")
	fenetre._adversaire.text = fenetre._nom_sur_deux_lignes("Mont-de-Marsan Landes XV", "MDM", fenetre._adversaire).to_upper()
	check(fenetre._adversaire.text == "MONT-DE-MARSAN LANDES XV", "Nom long : adversaire entier (%s)" % fenetre._adversaire.text)
	for ligne in lignes_fil(fenetre.card):
		var sujet := n(ligne, "ContinueProgressMessageTitle") as Label
		sujet.text = "Choc au sommet : Pau Béarn XV tient tête à Mont-de-Marsan Landes XV"
		break
	# Chapeau d'un match : accord au singulier (demande du directeur, 05/12), toujours vérifié dans Dans le monde.
	var DLM: Variant = load("res://ui/immersive08/dans_le_monde_actus.gd")
	var accord_ok: bool = DLM.has_method("compte") and DLM.compte(1, "essai", "essais") == "1 essai" and DLM.compte(1, "pénalité en mêlée", "pénalités en mêlée") == "1 pénalité en mêlée" and DLM.compte(3, "essai", "essais") == "3 essais"
	check(accord_ok, "Chapeau : « 1 essai », « 1 pénalité en mêlée », « 3 essais »")
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(8)
		fenetre._closing.stop()
		rien_de_coupe(fenetre, "nom long %d" % taille.x)
		capture(dossier, "traitement-nom-long-%d" % taille.x)
	fenetre.dismiss()
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(2)

## (b) Le courrier qui a arrêté l'avance est la première ligne de la liste, visible sans défiler.
func verifier_tete_de_liste(fenetre: Control, sujet: String, quand: String) -> void:
	var liste := n(fenetre.card, "ContinueProgressMessagesList")
	var defilement := liste.get_parent() as Control
	var premiere: Control = null
	for c in liste.get_children():
		if c is PanelContainer and not c.is_queued_for_deletion(): premiere = c; break
	var titre := n(premiere, "ContinueProgressMessageTitle") as Label if premiere != null else null
	check(titre != null and titre.text == sujet, "%s : courrier de l'arrêt en tête de liste (« %s »)" % [quand, titre.text if titre != null else "aucune ligne"])
	check(premiere != null and defilement.get_global_rect().grow(1.0).encloses(premiere.get_global_rect()) and (defilement as ScrollContainer).scroll_vertical == 0, "%s : courrier de l'arrêt visible sans défiler" % quand)

## Option A (Léo, 04/12) : arrêt sur un courrier de la liste → rappel retiré, courrier en tête même plus ancien que les
## autres du jour ; (a) motif gardé quand rien ne lui correspond dans la liste (match, courrier absent).
func motif_courrier_synthetique() -> void:
	etape("motif synthétique")
	var fenetre: Control = app.continue_progress
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	var jour := today()
	var hier: String = fenetre._shift(jour, -1)
	var messages: Array = []
	for i in 12:
		messages.append({"id": "syn-%02d" % i, "date": jour, "heure": "%02d:%02d" % [8 + i / 2, (i % 2) * 30], "categorie": "staff", "categorieLabel": "Staff", "expediteur": "Staff", "sujet": "Note %d" % i})
	var cas := [
		["courrier de la liste", {"kind": "info", "type": "courrier", "label": "Courrier", "detail": "Staff : Note 0", "mail": "syn-00"}, false],
		["courrier hors liste", {"kind": "info", "type": "courrier", "label": "Courrier", "detail": "Agent : Offre", "mail": "syn-99"}, true],
		["match", {"kind": "match", "label": "Jour de match", "detail": "Match contre Mont-de-Marsan Landes XV"}, true]]
	for c: Array in cas:
		fenetre.begin({"date": hier, "model": {}}, false)
		fenetre.advance_to({"today": jour, "days": 1, "messages": messages})
		fenetre.finish({"to": jour, "stop": c[1]}, {})
		fenetre._closing.stop()
		await settle(6)
		var visible: bool = fenetre.title.is_visible_in_tree() and fenetre.detail.is_visible_in_tree() and fenetre.detail.text == str(c[1].detail)
		check(visible == c[2], "Motif %s : %s (« %s » / « %s »)" % [c[0], "visible" if c[2] else "retiré", fenetre.title.text, fenetre.detail.text])
		if not c[2]: verifier_tete_de_liste(fenetre, "Note 0", "Motif " + str(c[0]))
	fenetre.dismiss()
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(2)

## 3 bis. Réouverture comme FM (décision de Léo, 04/12) : croix pendant l'avance → fenêtre cachée, barre TRAITEMENT ; clic
## sur TRAITEMENT → fenêtre visible, à jour, sans aucune commande envoyée au moteur (l'arrêt demandé le reste) ; la croix
## la referme sans rien envoyer ; rouverte, l'arrivée s'y affiche (motif, croix). Hors avance, le bouton reste CONTINUER.
func reouverture(fenetre: Control, dossier: String) -> void:
	etape("3 bis réouverture")
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(4)
	app.tranche_courte = true
	check(await continuer_retenu("Réouverture"), "Réouverture : Continuer")
	await settle(4)
	check(app.retenue != null and fenetre.running, "Réouverture : avance retenue en cours")
	# Sans avance en cours, la suite cliquerait CONTINUER / MESSAGES (nouvelle avance, Réception) : on s'arrête là.
	if app.retenue == null:
		app.tranche_courte = false
		await wait_idle()
		if fenetre.visible: fenetre.dismiss()
		root.size = Vector2i(1920, 1080)
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
		await settle(4)
		return
	var bouton := app.find_child("ImmersiveContinue", true, false) as Button
	(n(fenetre.card, "ContinueProgressStop") as Button).pressed.emit()
	await settle(3)
	check(not fenetre.visible and fenetre.stopping and app.waiting and libelle() == "TRAITEMENT", "Réouverture : croix → fenêtre cachée, barre TRAITEMENT (« %s »)" % libelle())
	var envoyees: int = app.bridge._next_id
	var date_cachee := str(fenetre._today)
	bouton.pressed.emit()
	await settle(4)
	check(fenetre.visible and fenetre.running, "Réouverture : clic sur TRAITEMENT → fenêtre visible")
	check(app.bridge._next_id == envoyees, "Réouverture : aucune commande envoyée au moteur (%d → %d)" % [envoyees, app.bridge._next_id])
	check(fenetre.stopping and app.waiting and app.last_command == Progression.CONTINUE_COMMAND, "Réouverture : l'arrêt demandé reste demandé, l'avance continue")
	check(str(fenetre._today) == date_cachee and (n(fenetre.card, "ContinueProgressStop") as Button).is_visible_in_tree(), "Réouverture : même fenêtre, à jour, avec sa croix")
	capture(dossier, "reouverte-avance-1280")
	# La croix la referme, toujours sans rien envoyer ; un second clic la rouvre.
	(n(fenetre.card, "ContinueProgressStop") as Button).pressed.emit()
	await settle(2)
	check(not fenetre.visible and app.bridge._next_id == envoyees, "Réouverture : la croix la referme sans commande")
	bouton.pressed.emit()
	await settle(2)
	check(fenetre.visible and app.bridge._next_id == envoyees, "Réouverture : second clic, fenêtre de retour sans commande")
	app.relacher()
	await wait_idle()
	await settle(2)
	app.tranche_courte = false
	check(fenetre.visible and not fenetre.running and not fenetre.title.text.is_empty(), "Réouverture : l'arrivée s'affiche dans la fenêtre (%s)" % fenetre.title.text)
	check((n(fenetre.card, "ContinueProgressClose") as Button).is_visible_in_tree(), "Réouverture : arrivée avec sa croix")
	# Avance arrêtée par le joueur : le titre suffit, aucune phrase qui le répète (règle de Léo, 04/12).
	var avance: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
	var arret: Variant = avance.get("stop") if avance is Dictionary else null
	check(arret is Dictionary and str(arret.get("kind", "")) == "arret" and not fenetre.detail.is_visible_in_tree(), "Avance arrêtée : titre seul, sans phrase (« %s » / « %s »)" % [fenetre.title.text, fenetre.detail.text])
	capture(dossier, "reouverte-arrivee-1280")
	(n(fenetre.card, "ContinueProgressClose") as Button).pressed.emit()
	await settle(3)
	check(not fenetre.visible and not app.waiting and (libelle() in ["CONTINUER", "MESSAGES"] or app.continue_name() != ""),"Réouverture : hors avance, le bouton reprend son rôle (« %s »)" % libelle())
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(4)

## Réception (choix de Léo, 04/12, même règle que la fenêtre) : courrier médical d'un seul joueur → son visage sur la ligne ;
## sans joueur → le médecin. Deux courriers de l'infirmerie posés dans le modèle (forme du moteur, club-mail.cjs).
func reception_medicale(dossier: String) -> void:
	etape("réception médicale")
	await wait_idle()
	# L'avance précédente peut finir sur un rendez-vous obligatoire du club, qui interdit la Réception : le régler d'abord.
	await Flow.settle_club_meetings(app, self, check)
	await wait_idle()
	check(not app.contextual_director.active(), "Réception : aucun rendez-vous obligatoire en attente")
	if app.continue_progress.visible: app.continue_progress.dismiss()
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	var effectif: Array = app.model.get("squad", [])
	var blesse: Dictionary = effectif[0] if not effectif.is_empty() and effectif[0] is Dictionary else {}
	var boite: Dictionary = app.model.get("clubLife", {}).get("clubMail", {})
	check(boite.get("mails") is Array and not blesse.is_empty(), "Réception : boîte du club et effectif")
	if not boite.get("mails") is Array: return
	var jour := today()
	var base := {"date": jour, "categorie": "infirmerie", "categorieLabel": "Infirmerie", "expediteur": "Le médecin du club", "status": "lu", "nature": "info", "ecran": "Effectif", "reponses": []}
	var un := base.duplicate()
	un.merge({"id": "mail-990001", "type": "blessure", "sujet": "Point blessure", "corps": "Bilan.", "joueur": str(blesse.get("id", ""))}, true)
	var aucun := base.duplicate()
	aucun.merge({"id": "mail-990002", "type": "infirmerie", "sujet": "Point infirmerie", "corps": "Bilan.", "joueur": null}, true)
	(boite.mails as Array).append(un)
	(boite.mails as Array).append(aucun)
	var etat: Dictionary = load("res://ui/immersive08/reception_canvas.gd")._state(app)
	etat.category = "Tous"
	etat.folder = 0
	etat.selected = "mail-990001"
	etat.activity_filter = "info"
	app._navigate("Réception")
	await settle(6)
	var ligne_un := ligne_reception("mail-990001")
	var ligne_aucun := ligne_reception("mail-990002")
	var visage := n(ligne_un, "InboxRowFace") if ligne_un != null else null
	var medecin := n(ligne_aucun, "InboxRowDoctor") if ligne_aucun != null else null
	check(not app.continue_progress.visible, "Réception : aucune fenêtre devant la liste")
	check(visage != null and visage.is_visible_in_tree() and str(visage.get_meta("joueur_id", "")) == str(blesse.get("id", "")), "Réception : courrier médical d'un joueur → son visage (%s)" % ("ligne absente" if ligne_un == null else str(visage)))
	check(medecin != null and medecin.is_visible_in_tree() and n(ligne_aucun, "InboxRowFace") == null, "Réception : courrier médical sans joueur → le médecin (%s)" % ("ligne absente" if ligne_aucun == null else str(medecin)))
	capture(dossier, "reception-medical-1280")
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await settle(2)

## Ligne de la liste de la Réception pour un courrier donné (méta message_id).
func ligne_reception(id: String) -> Control:
	for b: Node in app.root_content.find_children("*", "Button", true, false):
		if b.has_meta("message_id") and str(b.get_meta("message_id")) == id: return b as Control
	return null

## Prochain match : nom de l'adversaire sur deux lignes au plus, sinon mots retirés par la fin, sigle en dernier recours ;
## jamais coupé par « … ».
func verifier_nom(fenetre: Control, quand: String) -> void:
	var f: Dictionary = fenetre._prochain_match()
	# Un amical avant le match officiel prend la carte (#1665).
	var amical: Dictionary = fenetre._prochain_amical(f)
	if not amical.is_empty(): f = amical
	if f.is_empty() or not fenetre._sheet.is_visible_in_tree(): return
	var G = load("res://ui/game_skin.gd")
	var cote := "away" if fenetre._domicile(f) else "home"
	var club: Dictionary = f.get(cote, {}) if f.get(cote) is Dictionary else {}
	var nom: String = G.club_name(club).to_upper()
	var l := n(fenetre.card, "ContinueProgressOpponentName") as Label
	var texte := l.text if l != null else "absent"
	var regle: bool = texte == nom or nom.begins_with(texte + " ") or texte == str(G.club_abbr(club)).to_upper()
	check(l != null and l.is_visible_in_tree() and regle and l.get_line_count() <= 2 and not texte.ends_with("…"), "%s : nom de l'adversaire (%s / %s)" % [quand, texte, nom])

## Carte du prochain match : la grande date du jour n'y est pas (elle est dans l'horloge) ; deux blasons visibles, non vides
## (au moins `mini` px réels), celui du club qui reçoit à gauche ; délai du match.
func verifier_affiche(fenetre: Control, quand: String, mini: float) -> void:
	var sheet := n(fenetre.card, "ContinueProgressSheet")
	var p: Dictionary = fenetre._parts(fenetre._today)
	var grande := "%s %s" % [p.get("weekday", "?"), p.get("day", "?")]
	var labels: Array = []
	if sheet != null: labels = sheet.find_children("*", "Label", true, false)
	check(sheet != null and n(sheet, "ContinueProgressDate") == null and n(sheet, "ContinueProgressWeekday") == null and labels.all(func(l): return not (l as Label).text.contains(grande)), "%s : plus de grande date du jour sur la carte (%s)" % [quand, grande])
	var f: Dictionary = fenetre._prochain_match()
	check(not f.is_empty(), "%s : prochain match connu" % quand)
	if sheet == null or f.is_empty(): return
	var rs := sheet.get_global_rect()
	var gauche := -1.0
	for cote: String in ["Home", "Away"]:
		var b := n(sheet, "ContinueProgress%sCrest" % cote)
		var plein := b != null and (not b is TextureRect or (b as TextureRect).texture != null)
		var r := b.get_global_rect() if b != null else Rect2()
		check(plein and b.is_visible_in_tree() and rs.grow(1.0).encloses(r) and minf(r.size.x, r.size.y) >= mini, "%s : blason %s visible dans la carte (%s, %.0f px)" % [quand, cote, str(r), minf(r.size.x, r.size.y)])
		if cote == "Home": gauche = r.position.x
		else: check(gauche >= 0.0 and gauche < r.position.x, "%s : le club qui reçoit à gauche, le visiteur à droite" % quand)
	var delai := n(sheet, "ContinueProgressNextWhen") as Label
	check(delai != null and RegEx.create_from_string("^(J-\\d+|Jour J)$").search(delai.text) != null, "%s : délai du match (%s)" % [quand, delai.text if delai != null else "absent"])

## Fenêtre imagée : visage ou pictogramme sur chaque ligne du fil, trophée sur chaque pastille de match de la semaine (et
## pastille du prochain match s'il tombe dans cette semaine).
func verifier_images(fenetre: Control, quand: String) -> void:
	var carte: Control = fenetre.card
	var liste := n(carte, "ContinueProgressMessagesList")
	var sources: Array[String] = []
	var enfants: Array = []
	if liste != null: enfants = liste.get_children()
	for ligne: Node in enfants:
		if not ligne is PanelContainer or ligne.is_queued_for_deletion(): continue
		var av := n(ligne, "ContinueProgressMessageAvatar")
		var ok := av != null and av.is_visible_in_tree() and av.get_child_count() > 0 and not str(av.get_meta("source", "")).is_empty()
		if ok and av.get_child(0) is TextureRect: ok = (av.get_child(0) as TextureRect).texture != null
		var expe := n(ligne, "ContinueProgressMessageSender") as Label
		check(ok, "%s : image sur la ligne (%s)" % [quand, expe.text if expe != null else "?"])
		sources.append(str(av.get_meta("source", "")) if av != null else "absent")
	print("EXPEDITEURS %s : %s" % [quand, ", ".join(sources)])
	var grille := n(carte, "ContinueProgressCalendarGrid")
	var puces: Array = []
	if grille != null: puces = grille.find_children("ContinueProgressMatch", "", true, false)
	for puce: Node in puces:
		var b := n(puce, "ContinueProgressDayIcon") as TextureRect
		check(b != null and b.is_visible_in_tree() and b.texture != null and str(puce.get_meta("icone", "")) == "trophy", "%s : trophée sur la pastille de match" % quand)
	var f: Dictionary = fenetre._prochain_match()
	var d := str(f.get("date", "")).left(10)
	if not d.is_empty() and d >= fenetre._grille_lundi and d <= fenetre._shift(fenetre._grille_lundi, 6):
		check(not puces.is_empty(), "%s : pastille du prochain match dans la semaine (%s)" % [quand, d])

## Fin de parcours : Continuer jusqu'à deux semaines du prochain match, puis une avance réelle pendant laquelle la fenêtre
## est vérifiée (barre en TRAITEMENT, nom du prochain match, horloge) et capturée en 1280, 1920 et 2560.
func avance_tardive(dossier: String, jour_debut: String) -> void:
	etape("avance tardive")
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
	check(today() > jour_debut, "L'horloge a avancé entre deux arrêts éloignés (%s → %s)" % [jour_debut, today()])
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
		await attendre_retenue("Avance tardive")
		await settle(2)
		if app.retenue == null:
			app.retenir = false
			continue
		observee = true
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await settle(8)
			check(app.waiting and fenetre.visible and fenetre.running, "%d : fenêtre observée pendant l'avance" % taille.x)
			check(libelle() == "TRAITEMENT", "%d : la barre dit TRAITEMENT pendant l'avance (« %s »)" % [taille.x, libelle()])
			verifier_nom(fenetre, "%d" % taille.x)
			verifier_affiche(fenetre, "%d" % taille.x, 40.0)
			verifier_images(fenetre, "%d" % taille.x)
			# « Arrêt prévu : <date> » : une ligne courte, sans liste de motifs (pas de phrase explicative, refus de Léo).
			var arret: Label = fenetre.detail
			check(sans_ligne_arret(fenetre), "%d : pas de ligne « Arrêt prévu » pendant l'avance (« %s »)" % [taille.x, arret.text])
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
			if taille.x != 1920: mesurer_carte(fenetre, "avance")
			if not dossier.is_empty():
				var image := root.get_texture().get_image()
				var fichier := "%s/traitement-%d.png" % [dossier, taille.x]
				check(image != null and image.save_png(fichier) == OK, "Capture pendant l'avance : " + fichier)
		app.relacher()
		await wait_idle()
		await settle(2)
		# Arrivée : même fenêtre, plus petite, rien de coupé, en 2560 puis en 1280.
		if observee and fenetre.visible and not fenetre.running:
			for taille: Vector2i in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]:
				root.size = taille
				if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
				await settle(8)
				fenetre._closing.stop()
				if taille.x != 1920: mesurer_carte(fenetre, "arrivee")
				capture(dossier, "traitement-arrivee-%d" % taille.x)
		elif observee: check(false, "Arrivée de l'avance observée : fenêtre ouverte (%s)" % fenetre.title.text)
	check(observee, "Fenêtre observée pendant une avance")
	app.tranche_courte = false
	app.retenir = false
	root.size = Vector2i(1920, 1080)
	await settle(4)

## Taille de la maquette B (07/12) : carte affichée (taille × échelle) de 1180×660 à 1280×720 et de 1400×880 à
## l'échelle de l'écran à 2560×1440, centrée, et rien de coupé.
const CARTE_MAQUETTE := {1280: Vector2(1180, 660), 2560: Vector2(1867, 1173)}
## Mesure et capture en 1280 puis en 2560, retour en 1280.
func taille_en_deux_ecrans(fenetre: Control, quand: String, dossier: String) -> void:
	var tailles: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1280, 720)]
	for i in tailles.size():
		root.size = tailles[i]
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(tailles[i])
		await settle(8)
		if i == 2: return
		mesurer_carte(fenetre, quand)
		capture(dossier, "%s-%d" % [quand, tailles[i].x])

func mesurer_carte(fenetre: Control, quand: String) -> void:
	var carte: Control = fenetre.card
	var t := carte.size * carte.scale
	var cle := "%s-%d" % [quand, root.size.x]
	print("TAILLE_CARTE %s : %.0f x %.0f (dims %s, échelle %.3f, minimum %s)" % [cle, t.x, t.y, str(carte.size), carte.scale.x, str(carte.get_combined_minimum_size())])
	var attendu: Vector2 = CARTE_MAQUETTE.get(root.size.x, Vector2.ZERO)
	check(attendu != Vector2.ZERO and (t - attendu).abs().x <= 2.0 and (t - attendu).abs().y <= 2.0, "%s : taille de la maquette (%.0f x %.0f, attendu %.0f x %.0f)" % [cle, t.x, t.y, attendu.x, attendu.y])
	var centre := carte.position + t * 0.5
	check(centre.distance_to(Vector2(root.size) * 0.5) <= 2.0, "%s : fenêtre centrée (%s)" % [cle, str(centre)])
	rien_de_coupe(fenetre, cle)

## Rien de coupé : textes à retour à la ligne visibles en entier, textes à « … » entiers, tout dans la carte, cases du
## calendrier dans leur panneau.
func rien_de_coupe(fenetre: Control, cle: String) -> void:
	var carte: Control = fenetre.card
	var r := carte.get_global_rect().grow(1.0)
	var liste := n(carte, "ContinueProgressMessagesList")
	var defilement := liste.get_parent() as Control
	for l: Label in carte.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.is_queued_for_deletion(): continue
		if liste.is_ancestor_of(l) and not defilement.get_global_rect().encloses(l.get_global_rect()): continue
		check(r.encloses(l.get_global_rect()), "%s : %s dans la fenêtre" % [cle, l.name])
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			check(l.get_visible_line_count() >= l.get_line_count(), "%s : %s visible en entier (%d/%d lignes : %s)" % [cle, l.name, l.get_visible_line_count(), l.get_line_count(), l.text])
		elif l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			check(largeur <= l.size.x + 0.5, "%s : %s sans « … » (%.0f / %.0f px : %s)" % [cle, l.name, largeur, l.size.x, l.text])
	var cal := n(carte, "ContinueProgressCalendar")
	var rc := cal.get_global_rect().grow(1.0)
	for c: Node in n(carte, "ContinueProgressCalendarGrid").get_children():
		if c is Control and str(c.name).begins_with("ContinueProgressDay_"):
			var rcase := (c as Control).get_global_rect()
			check(rc.encloses(rcase), "%s : case %s dans le calendrier" % [cle, c.name])
			for e: Node in c.find_children("*", "Control", true, false):
				if (e as Control).is_visible_in_tree(): check(rcase.grow(1.0).encloses((e as Control).get_global_rect()), "%s : %s entier dans sa case %s" % [cle, e.name, c.name])

## Image de l'expéditeur de la ligne de message dont le sujet est donné.
func avatar_de(carte: Control, sujet: String) -> Control:
	for l: Label in carte.find_children("ContinueProgressMessageTitle", "Label", true, false):
		if l.text != sujet or l.is_queued_for_deletion(): continue
		var ligne: Node = l
		while ligne != null and ligne.find_child("ContinueProgressMessageAvatar", true, false) == null: ligne = ligne.get_parent()
		return ligne.find_child("ContinueProgressMessageAvatar", true, false) as Control if ligne != null else null
	return null

## Pendant l'avance, plus de ligne « Arrêt prévu : … » (refus de Léo, 04/12) : la ligne du motif n'est pas à l'écran.
func sans_ligne_arret(fenetre: Control) -> bool:
	return not fenetre.detail.is_visible_in_tree()

## Une fois arrêté : le motif de l'arrêt donné par le moteur (meta.advanceUntilEvent.stop.detail), quand il y en a un,
## est écrit et VISIBLE dans la fenêtre.
var motifs_vus := 0
func verifier_motif(fenetre: Control, quand: String) -> void:
	var info: Variant = app.model.get("meta", {}).get("advanceUntilEvent")
	var stop: Variant = info.get("stop") if info is Dictionary else null
	var motif := str(stop.get("detail", "")) if stop is Dictionary and stop.get("detail") != null else ""
	if motif.is_empty() or not fenetre.visible: return
	# Option A (Léo, 04/12) : arrêt sur un courrier déjà dans « Nouveaux messages » → le rappel est retiré, le courrier
	# est en tête de la liste.
	var mail_arret := str(stop.get("mail", "")) if str(stop.get("type", "")) == "courrier" else ""
	if not mail_arret.is_empty() and fenetre._courriers.has(mail_arret):
		check(not fenetre.title.is_visible_in_tree() and not fenetre.detail.is_visible_in_tree(), "Arrivée (%s) : courrier de l'arrêt dans la liste, rappel retiré (« %s »)" % [quand, motif])
		verifier_tete_de_liste(fenetre, str(fenetre._courriers[mail_arret].get("sujet", "")), "Arrivée (%s)" % quand)
		motifs_vus += 1
		return
	var ok: bool = fenetre.detail.is_visible_in_tree() and fenetre.detail.text == motif and fenetre.detail.get_visible_line_count() >= fenetre.detail.get_line_count()
	check(ok, "Arrivée (%s) : motif de l'arrêt visible en entier (« %s » / « %s »)" % [quand, fenetre.detail.text, motif])
	if ok: motifs_vus += 1

## Calque du guide des premiers pas (ui/immersive08/gabi_guidage.gd).
func gabi() -> Control:
	return app.get_node_or_null("GabiGuidage") as Control

## Pas attendu d'après le modèle : celui que le joueur avait, aucun validé ni perdu par la fenêtre.
func pas_attendu() -> String:
	var pp: GDScript = load("res://guide/gabi_premiers_pas.gd")
	return str(pp.courant(pp.objectifs(app.model, app.coach.profile.data)).get("cle", ""))

## Arrivée relevée avant le premier geste de degager_gabi ({} : rien eu à dégager).
var arrivee_avant_degagement: Dictionary = {}

## Le monde étant tiré au hasard et l'arrêt demandé tombant plus ou moins tôt, une avance peut finir sur ce qui passe
## avant Gabi : un rendez-vous obligatoire du club, ou un jour de match (« premiers pas » s'effacent). Elle doit alors
## être cachée ; le test s'en acquitte comme le joueur (rendez-vous réglé, amical laissé au staff). Rien pendant l'avance.
func degager_gabi(quand: String) -> void:
	for essai in 4:
		if app.waiting: return
		# Gabi se relit toutes les 0,3 s : l'arrivée peut dater d'un instant.
		await create_timer(0.5).timeout
		await settle(3)
		var rendez_vous: bool = app.contextual_director.active()
		if not rendez_vous and not Flow.friendly_day(app.model): return
		print("%s : %s à passer avant les contrôles de Gabi (%s)" % [quand, "rendez-vous du club" if rendez_vous else "jour d'amical", today()])
		if arrivee_avant_degagement.is_empty(): arrivee_avant_degagement = {"jour": today(), "info": app.model.get("meta", {}).get("advanceUntilEvent", {})}
		if rendez_vous:
			check(not gabi().visible, "%s : le rendez-vous du club passe avant Gabi" % quand)
			await Flow.settle_club_meetings(app, self, check)
		else:
			check(not gabi().visible, "%s : jour d'amical, Gabi s'efface · %s" % [quand, etat_gabi()])
			await Flow.pass_friendly(app, self, check)

## État de Gabi et de ce qui peut la retenir (diagnostic des échecs).
func etat_gabi() -> String:
	var g = gabi()
	var c: Control = app.coach
	return "gabi=%s spot_levé=%s remise=%s premiers_pas=%s aide=%s rendez_vous=%s fenêtre=%s écran=%s jour=%s" % [g != null and g.visible, g != null and g.spot_leve, g != null and g.remis(), c.premiers_pas_visibles(), c.expanded, app.contextual_director.kind, app.continue_progress.visible, app.route, today()]

func gabi_revient(quand: String) -> void:
	await create_timer(0.5).timeout
	await settle(3)
	await degager_gabi(quand)
	var g = gabi()
	var cle := str(g.courant.get("cle", "")) if g != null else "absent"
	check(g != null and g.visible and not g.spot_leve and cle == pas_attendu() and not cle.is_empty(), "Gabi revient après %s, sur le même pas (%s / %s) · %s" % [quand, cle, pas_attendu(), etat_gabi()])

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

var fini := false
func finish() -> void:
	if fini: return
	fini = true
	etape("fin")
	if failures.is_empty(): print("Fenêtre Traitement Godot · %d contrôles réussis" % checks)
	else: printerr("Fenêtre Traitement Godot · %d échec(s) sur %d" % [failures.size(), checks])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
