extends SceneTree
# Amicaux du club à l'écran (lots 2 et 3, 07/12/2026), carrière Monde réelle : calendrier (liste, « Calendrier du club »,
# prochain rendez-vous), affiche du Bureau et fenêtre TRAITEMENT avec l'adversaire figé, puis le résultat une fois joué.
# Pas encore jouables : ni préparation, ni feuille, ni dossier adverse.
# CD_AMICAUX_CAPTURES=<dossier> (et un rendu graphique) : captures à 1280x720 et 2560x1440.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("AMICAUX À L'ÉCRAN : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func today() -> String:
	return str(app.model.meta.calendarToday)

func resolution(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle(10)

func degager() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	# Le guide de Gabi (premiers pas) assombrit l'écran : on le retire pour lire et photographier la page.
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()
	if guidage != null: guidage.queue_free()
	await settle(4)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_AMICAUX_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture : " + nom)

func vivant(parent: Node, motif: String) -> Control:
	for n: Node in parent.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

func textes(parent: Node) -> String:
	var out := PackedStringArray()
	if parent == null: return ""
	for l: Label in parent.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and not l.is_queued_for_deletion(): out.append(l.text)
	return " | ".join(out)

func adversaire(f: Dictionary) -> String:
	var domicile: bool = f.home.id == app.model.club.id
	return str(load("res://ui/game_skin.gd").club_name(f.away if domicile else f.home))

func lignes(parent: Node) -> Array:
	return parent.find_children("CalendarFixture_amical*", "Button", true, false).filter(func(n: Node): return not n.is_queued_for_deletion())

## Fenêtre sous 1280x720 : le calendrier est l'agenda par mois (agenda_calendrier.gd).
func ecran_agenda(cle: String, joues: int) -> void:
	var amicaux: Array = app.model.get("amicaux", [])
	var rangs: Array = app.find_children("AgendaLigne_amical*", "Button", true, false).filter(func(n: Node): return not n.is_queued_for_deletion())
	check(rangs.size() == 3, "%s : trois amicaux dans l'agenda (%d)" % [cle, rangs.size()])
	for i in mini(rangs.size(), amicaux.size()):
		var texte := textes(rangs[i])
		check(texte.contains(adversaire(amicaux[i])) and texte.contains("%d/3 · Match amical" % (i + 1)), "%s : ligne %d (%s)" % [cle, i + 1, texte])
		check(bool(rangs[i].get_meta("joue")) == (i < joues), "%s : amical %d, joué ou à venir" % [cle, i + 1])

func ecran_calendrier(cle: String, joues: int, prochain: Dictionary) -> void:
	app._navigate("Calendrier")
	await settle(12)
	await degager()
	if root.size.x < 1280:
		ecran_agenda(cle, joues)
		return
	var liste := vivant(app, "CalendarScroll")
	check(liste != null, cle + " : calendrier ouvert")
	if liste == null: return
	var rangs := lignes(liste)
	check(rangs.size() == 3, "%s : trois amicaux dans la liste (%d)" % [cle, rangs.size()])
	var amicaux: Array = app.model.get("amicaux", [])
	for i in mini(rangs.size(), amicaux.size()):
		var texte := textes(rangs[i])
		check(texte.contains(adversaire(amicaux[i])) and texte.contains("Match amical") and texte.contains("Amical · %d/3" % (i + 1)), "%s : ligne %d (%s)" % [cle, i + 1, texte])
		if i < joues:
			var s: Array = amicaux[i].score
			var nous := 0 if amicaux[i].home.id == app.model.club.id else 1
			check(texte.contains("%d – %d" % [int(s[nous]), int(s[1 - nous])]), "%s : résultat de l'amical %d (%s)" % [cle, i + 1, texte])
		else: check(texte.contains("À jouer"), "%s : amical %d à venir" % [cle, i + 1])
	check(vivant(app, "CalendarMiniMonth") != null, cle + " : mini calendrier du mois")
	var rdv := vivant(app, "CompetitionNextFixture")
	var texte := textes(rdv)
	check(texte.contains(adversaire(prochain)) and texte.contains("Match amical · %d/3" % (joues + 1)), "%s : prochain rendez-vous (%s)" % [cle, texte])
	check(vivant(app, "CompetitionPrepareMatch") == null and vivant(app, "CompetitionOpponentFile") == null, cle + " : ni préparation ni dossier adverse")
	check(app.find_children("CalendarDate_amical*", "", true, false).filter(func(n: Node): return not n.is_queued_for_deletion()).is_empty(), cle + " : dates des amicaux sans lien")
	check(vivant(app, "CompetitionFriendlyAdvance") != null, cle + " : Continuer")

func ecran_bureau(cle: String, rang: int, prochain: Dictionary) -> void:
	app._navigate("Bureau")
	await settle(12)
	await degager()
	# Bureau C2 (08/12/2026) : l'affiche devient le bloc « Prochain adversaire » ; la ligne date porte « Match amical N/3 ».
	var legende := vivant(app, "OfficeFixtureDate") as Label
	check(legende != null and legende.text.begins_with("Match amical %d/3" % rang), "%s : bloc du prochain adversaire (%s)" % [cle, legende.text if legende != null else "absent"])
	if legende == null: return
	var carte := vivant(app, "OfficeFixture") as Control
	check(carte != null and textes(carte).contains(adversaire(prochain)), "%s : adversaire dans le bloc (%s)" % [cle, textes(carte) if carte != null else ""])
	if carte == null: return
	check(vivant(app, "OfficeNextDate") == null, cle + " : date de l'amical sans lien")
	# Ni avant-match, ni dossier adverse, ni forme pour un amical (ex-OfficeSelectionAction : la composition reste la porte du XV).
	for nom: String in ["OfficePreparationAction", "OfficeOpponentFileAction", "OfficeOpponentForm"]:
		check(vivant(app, nom) == null, "%s : pas de bouton %s" % [cle, nom])
	var cadre := carte.get_global_rect().grow(1.0)
	for l: Label in carte.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and not l.is_queued_for_deletion() and not l.text.is_empty():
			check(cadre.encloses(l.get_global_rect()), "%s : « %s » dans l'affiche" % [cle, l.text])
	# Le même prochain match partout (25/12/2026) : calendrier du Bureau, titre du XV, barre du haut, et la même heure.
	var calendrier := vivant(app, "OfficeCalendar") as Control
	check(calendrier != null and textes(calendrier).contains(adversaire(prochain)), "%s : l'amical dans le calendrier du Bureau (%s)" % [cle, textes(calendrier) if calendrier != null else "absent"])
	var suite: Dictionary = load("res://ui/barre_temps.gd").prochain(app.model)
	check(str(suite.get("adversaire", "")) == adversaire(prochain), "%s : la barre du haut annonce l'amical (%s)" % [cle, suite.get("adversaire", "")])
	var titre: String = load("res://ui/immersive08/office_bureau_terrain.gd").titre_xv(app.model)
	var proche: bool = load("res://ui/rebours_match.gd").jours(today(), str(prochain.date)) < 7
	check(titre.contains(str(prochain.date).substr(8, 2) + "/" + str(prochain.date).substr(5, 2)) != proche, "%s : au-delà d'une semaine, le XV porte la date (%s)" % [cle, titre])

func traitement(cle: String, prochain: Dictionary, suivants: int) -> void:
	app._navigate("Bureau")
	await settle(6)
	await degager()
	var fenetre: Control = app.continue_progress
	fenetre.begin({"date": today(), "model": app.model}, false)
	fenetre.finish({"to": today(), "stop": {"kind": "a_noter", "label": "À noter", "detail": "Semaine de préparation"}}, app.model)
	fenetre._closing.stop()
	await settle(10)
	var affiche := vivant(fenetre.card, "ContinueProgressIdleMatch")
	var texte := textes(affiche)
	check(texte.contains(adversaire(prochain).to_upper()) and texte.contains("AMICAL · "), "%s : prochain amical dans Traitement (%s)" % [cle, texte])
	var carte_gauche: Control = fenetre._sheet
	check(textes(carte_gauche).replace("
", " ").contains(adversaire(prochain).get_slice(" ", 0).to_upper()), "%s : carte du prochain match = l'amical (%s)" % [cle, textes(carte_gauche)])
	var rangs: Array = fenetre.card.find_children("ContinueProgressIdleFriendly*", "PanelContainer", true, false).filter(func(n: Node): return not n.is_queued_for_deletion())
	var amicaux: Array = app.model.get("amicaux", []).filter(func(f: Dictionary): return not f.played and f.date != prochain.date)
	check(rangs.size() == amicaux.size() or rangs.size() < amicaux.size(), "%s : aucun amical joué listé « à venir » (%d)" % [cle, rangs.size()])
	check(rangs.size() >= mini(suivants, 1), "%s : amicaux suivants listés (%d)" % [cle, rangs.size()])
	for i in mini(rangs.size(), amicaux.size()):
		check(textes(rangs[i]).contains(adversaire(amicaux[i]).to_upper()), "%s : adversaire de l'amical suivant (%s)" % [cle, textes(rangs[i])])

func controler(cle: String, joues: int) -> void:
	var amicaux: Array = app.model.get("amicaux", [])
	check(amicaux.size() == 3, "%s : trois amicaux publiés (%d)" % [cle, amicaux.size()])
	if amicaux.size() != 3: return
	var prochain: Dictionary = amicaux[joues]
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await resolution(taille)
		var suffixe := "%s-%d" % [cle, taille.x]
		await ecran_calendrier(suffixe, joues, prochain)
		await capture("calendrier-" + suffixe)
		await ecran_bureau(suffixe, joues + 1, prochain)
		await capture("bureau-" + suffixe)
		await traitement(suffixe, prochain, 2 - joues)
		await capture("traitement-" + suffixe)
		app.continue_progress.dismiss()
		await settle(4)

func run() -> void:
	create_timer(420.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 420 s")
		finish())
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 9, "start": "premiers-clubs"})
	await wait_idle()
	check(not app.model.has("amicaux"), "Programme pas encore arrêté : aucun amical montré")
	await Flow.settle_club_meetings(app, self, check)
	app._command("reprise_decide", {"decision": "amicaux", "option": "equilibre"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	await controler("avant", 0)
	var amicaux: Array = app.model.get("amicaux", [])
	if amicaux.size() == 3:
		var date := str(amicaux[0].date)
		for essai in 60:
			# L'amical attend son jour : « Jour suivant » ce jour-là le confie au staff.
			if today() > date: break
			var r: Variant = app.model.get("clubLife", {}).get("reprise")
			if r is Dictionary:
				for d: Dictionary in r.get("decisions", []):
					if bool(d.get("pending", false)):
						app._command("reprise_decide", {"decision": d.key, "option": "staff"})
						await wait_idle()
			await Flow.settle_club_meetings(app, self, check)
			if not app._command("advance_day", {"fromDate": today()}): break
			await wait_idle()
		await Flow.settle_club_meetings(app, self, check)
		check(today() >= date and bool(app.model.amicaux[0].played), "Premier amical disputé (%s)" % today())
		if bool(app.model.amicaux[0].played): await controler("apres", 1)
	finish()
